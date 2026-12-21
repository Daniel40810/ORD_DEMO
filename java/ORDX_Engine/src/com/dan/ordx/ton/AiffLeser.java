package com.dan.ordx.ton;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.Locale;

/**
 * AIFF und AIFF-C (IFF, Big-Endian): COMM (Kanaele, Tonrahmen, Bit,
 * Abtastrate als 80-Bit-Gleitkommazahl; bei AIFC zusaetzlich die
 * Kompression), SSND (Versatz, Blockgroesse, Daten), Textbloecke NAME, AUTH,
 * "(c) ", ANNO und COMT.
 *
 * Bloecke ungerader Laenge haben ein Fuellbyte, das nicht zur Laenge zaehlt
 * (Spezifikation). Java Sound ueberspringt es nicht (Stufe 2b, F07) - ORDX
 * schon; ein fehlendes Fuellbyte wird toleriert (Hinweis).
 *
 * Kennungen (Oracles Tabelle der AIFF/AIFC-Kompressionen): unkomprimiert TWOS,
 * sonst der FourCC aus COMM grossgeschrieben (SOWT, FL32, ULAW, ACE2, MAC3 ...).
 */
final class AiffLeser {

    static final String QUELLE = "AIFF-TEXT";

    private AiffLeser() {
    }

    /** 80-Bit-Gleitkommazahl (IEEE 754 extended, Big-Endian). */
    static double extended(byte[] b) {
        int exp = ((b[0] & 0x7F) << 8) | (b[1] & 0xFF);
        long mant = 0;
        for (int i = 2; i < 10; i++) {
            mant = (mant << 8) | (b[i] & 0xFF);
        }
        if (exp == 0 && mant == 0) {
            return 0;
        }
        double m = (double) (mant >>> 1) * 2.0 + (mant & 1);
        double v = Math.scalb(m, exp - 16383 - 63);
        return (b[0] & 0x80) != 0 ? -v : v;
    }

    static void lesen(Tonkontext k) throws IOException, Tonfehler {
        Leser l = k.leser().bigEndian();
        if (k.n < 12) {
            throw new Tonfehler(Meldung.TON_KOPF, "FORM-Kopf unvollstaendig (" + k.n + " Byte)").bei(0);
        }
        l.setzen(4);
        long formEnde = 8 + l.u32();
        boolean aifc = l.kennung().equals("AIFC");
        long ende = Math.min(formEnde, k.n);
        k.block(0, aifc ? "FORM AIFC" : "FORM AIFF", 0, formEnde, 12, "IFF-Container, " + (formEnde - 8) + " Byte");
        long commPos = -1;

        boolean comm = false;
        long rahmen = 0;
        int bits = 0;
        String fourcc = "NONE";
        long ssndStart = -1;
        long ssndLaenge = 0;
        long ssndKopf = 0;
        long pos = 12;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                if (comm && ssndStart >= 0) {
                    k.befundBei(pos, Meldung.TON_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos + " (uebergangen)");
                    break;
                }
                throw new Tonfehler(Meldung.TON_STRUKTUR, "keine Blockkennung an Stelle " + pos).bei(pos);
            }
            if (k.beobachtet()) {
                blockMelden(k, id, pos, len);
            }
            if (id.equals("SSND")) {
                if (len < 8 || daten + 8 > k.n) {
                    throw new Tonfehler(Meldung.TON_STRUKTUR, "SSND-Kopf unvollstaendig").bei(pos);
                }
                l.setzen(daten);
                long versatz = l.u32();
                l.u32();
                ssndStart = daten + 8 + versatz;
                ssndKopf = len - 8 - versatz;
                ssndLaenge = Math.max(0, Math.min(ssndKopf, k.n - ssndStart));
                if (daten + len >= ende) {
                    break;
                }
            } else if (daten + len > k.n) {
                if (id.equals("COMM")) {
                    throw new Tonfehler(Meldung.TON_KOPF, "COMM-Block reicht ueber das Dateiende").bei(pos);
                }
                k.befundBei(pos, Meldung.TON_METADATEN, "Block '" + id.trim() + "' reicht ueber das Dateiende");
                break;
            } else if (id.equals("COMM")) {
                commPos = pos;
                if (len < 18) {
                    throw new Tonfehler(Meldung.TON_KOPF, "COMM-Block hat nur " + len + " Byte").bei(pos);
                }
                l.setzen(daten);
                k.kanaele = l.u16();
                rahmen = l.u32();
                bits = l.u16();
                double rate = extended(l.bytes(10));
                k.abtastrate = Math.round(rate);
                if (aifc && len >= 22) {
                    fourcc = l.kennung();
                }
                comm = true;
                k.kopfGelesen = true;
                if (Math.abs(rate - Math.rint(rate)) > 1e-9) {
                    k.befundBei(daten + 8, Meldung.TON_KOPF_ABWEICHUNG, String.format(Locale.ROOT,
                             "Abtastrate %.4f Hz, als %d Hz gefuehrt", rate, k.abtastrate));
                }
            } else if (id.equals("NAME") || id.equals("AUTH") || id.equals("(c) ") || id.equals("ANNO")) {
                text(k, id, k.q.bytes(daten, (int) Math.min(len, 1 << 16)));
            } else if (id.equals("COMT")) {
                kommentare(k, k.q.bytes(daten, (int) Math.min(len, 1 << 16)), daten);
            }
            pos = k.naechster(daten, len, ende, id);
        }

        if (!comm) {
            throw new Tonfehler(Meldung.TON_KOPF, "COMM-Block fehlt");
        }
        metadatenAbschliessen(k);
        int kanaele = k.kanaele;
        if (kanaele <= 0 || k.abtastrate <= 0) {
            throw new Tonfehler(Meldung.TON_KOPF, "Kanaele " + kanaele + ", Abtastrate " + k.abtastrate).bei(commPos);
        }

        // Kompression und Darstellung
        String f = fourcc.toLowerCase(Locale.ROOT);
        int bytesJeWert = (bits + 7) / 8;
        int darstellung = Abtastwerte.KEINE;
        if (!aifc || f.equals("none") || f.equals("twos")) {
            k.kompression = "TWOS";
            k.kodierung = "PCM_SIGNED";
            darstellung = bytesJeWert == 1 ? Abtastwerte.S8 : bytesJeWert == 2 ? Abtastwerte.S16BE
                : bytesJeWert == 3 ? Abtastwerte.S24BE : bytesJeWert == 4 ? Abtastwerte.S32BE : Abtastwerte.KEINE;
        } else {
            k.kompression = fourcc.toUpperCase(Locale.ROOT);
            if (f.equals("sowt")) {
                k.kodierung = "PCM_SIGNED";
                darstellung = bytesJeWert == 2 ? Abtastwerte.S16LE : bytesJeWert == 3 ? Abtastwerte.S24LE
                    : bytesJeWert == 4 ? Abtastwerte.S32LE : bytesJeWert == 1 ? Abtastwerte.S8 : Abtastwerte.KEINE;
            } else if (f.equals("raw ")) {
                k.kodierung = "PCM_UNSIGNED";
                darstellung = Abtastwerte.U8;
                bytesJeWert = 1;
            } else if (f.equals("fl32")) {
                k.kodierung = "PCM_FLOAT";
                darstellung = Abtastwerte.F32BE;
                bytesJeWert = 4;
            } else if (f.equals("fl64")) {
                k.kodierung = "PCM_FLOAT";
                darstellung = Abtastwerte.F64BE;
                bytesJeWert = 8;
            } else if (f.equals("in24")) {
                k.kodierung = "PCM_SIGNED";
                darstellung = Abtastwerte.S24BE;
                bytesJeWert = 3;
            } else if (f.equals("in32")) {
                k.kodierung = "PCM_SIGNED";
                darstellung = Abtastwerte.S32BE;
                bytesJeWert = 4;
            } else if (f.equals("ulaw")) {
                k.kodierung = "ULAW";
                darstellung = Abtastwerte.ULAW;
                bytesJeWert = 1;
                bits = 8;
            } else if (f.equals("alaw")) {
                k.kodierung = "ALAW";
                darstellung = Abtastwerte.ALAW;
                bytesJeWert = 1;
                bits = 8;
            } else {
                bytesJeWert = 0;
            }
        }
        k.bits = bits;

        if (ssndStart < 0) {
            if (rahmen > 0) {
                throw new Tonfehler(Meldung.TON_FEHLT, "SSND-Block fehlt, COMM nennt " + rahmen + " Tonrahmen");
            }
            k.einzelwerte = 0L;
            return;
        }
        if (formEnde < k.n) {
            k.rest(formEnde);
        }
        if (bytesJeWert > 0) {
            long rahmenBytes = (long) bytesJeWert * kanaele;
            long erwartet = rahmen * rahmenBytes;
            if (ssndLaenge < erwartet) {
                k.befundBei(k.n, Meldung.TON_KUERZER, "COMM nennt " + rahmen + " Tonrahmen (" + erwartet
                         + " Byte), vorhanden sind " + ssndLaenge + " Byte");
                k.einzelwerte = ssndLaenge / rahmenBytes;
            } else {
                k.einzelwerte = rahmen;
                if (ssndKopf > erwartet + 3) {
                    k.befundBei(ssndStart + erwartet, Meldung.TON_KOPF_ABWEICHUNG, "SSND enthaelt "
                                + (ssndKopf - erwartet) + " Byte mehr als die Tonrahmen");
                }
            }
            k.datenLaenge = Math.min(ssndLaenge, erwartet);
        } else {
            k.einzelwerte = rahmen;
            k.datenLaenge = ssndLaenge;
            k.ohneDekoder = "Kompression " + k.kompression + " hat keinen Dekoder in ORDX";
        }
        if (formEnde > k.n && ssndLaenge >= ssndKopf) {
            k.befundBei(4, Meldung.TON_KOPF_ABWEICHUNG, "FORM-Laenge zeigt " + (formEnde - k.n)
                     + " Byte ueber das Dateiende");
        }
        k.datenStart = ssndStart;
        k.darstellung = darstellung;
        k.dekodieren();
    }

    /** Meldet einen Block des IFF-Containers (Ebene 1) mit kurzem Text. */
    private static void blockMelden(Tonkontext k, String id, long pos, long len) throws IOException {
        String text;
        if (id.equals("COMM") && len >= 18 && pos + 26 <= k.n) {
            byte[] c = k.q.bytes(pos + 8, 18);
            double rate = extended(java.util.Arrays.copyOfRange(c, 8, 18));
            text = "Kopf: " + (((c[0] & 0xFF) << 8) | (c[1] & 0xFF)) + " Kanal/Kan\u00e4le, "
                + ((c[2] & 0xFFL) << 24 | (c[3] & 0xFFL) << 16 | (c[4] & 0xFFL) << 8 | (c[5] & 0xFFL)) + " Tonrahmen, "
                + (((c[6] & 0xFF) << 8) | (c[7] & 0xFF)) + " Bit, "
                + String.format(Locale.ROOT, "%.0f", rate) + " Hz";
        } else if (id.equals("SSND")) {
            text = "Tondaten, " + Math.max(0, len - 8) + " Byte nach Versatz und Blockgr\u00f6\u00dfe";
        } else if (id.equals("FVER")) {
            text = "AIFC-Version";
        } else if (id.equals("NAME") || id.equals("AUTH") || id.equals("(c) ") || id.equals("ANNO")) {
            byte[] t = k.q.bytes(pos + 8, (int) Math.min(len, 60));
            text = (id.equals("NAME") ? "Titel" : id.equals("AUTH") ? "Autor" : id.equals("ANNO") ? "Anmerkung"
                : "Rechte") + ": " + new String(t, java.nio.charset.StandardCharsets.ISO_8859_1).trim();
        } else if (id.equals("COMT")) {
            text = "Kommentare";
        } else if (id.equals("MARK")) {
            text = "Marken";
        } else if (id.equals("INST")) {
            text = "Instrument";
        } else if (id.equals("APPL")) {
            text = "Anwendungsdaten";
        } else if (id.equals("ID3 ")) {
            text = "ID3-Metadaten";
        } else {
            text = "Zusatzblock";
        }
        k.block(1, id.trim(), pos, 8 + len, 8, text);
    }

    private static String name(String id) {
        if (id.equals("NAME")) {
            return "titel";
        }
        if (id.equals("AUTH")) {
            return "kuenstler";
        }
        if (id.equals("(c) ")) {
            return "rechte";
        }
        return "kommentar";
    }

    private static void text(Tonkontext k, String id, byte[] b) {
        k.texte.add(b);
        k.textfelder.add(new Object[] {id.trim(), name(id), b});
    }

    /** COMT: Anzahl, dann je Kommentar Zeitstempel, Marke, Laenge, Text (auf gerade Laenge aufgefuellt). */
    private static void kommentare(Tonkontext k, byte[] b, long basis) {
        if (b.length < 2) {
            return;
        }
        int anzahl = ((b[0] & 0xFF) << 8) | (b[1] & 0xFF);
        int p = 2;
        for (int i = 0; i < anzahl && p + 8 <= b.length; i++) {
            int len = ((b[p + 6] & 0xFF) << 8) | (b[p + 7] & 0xFF);
            p += 8;
            if (p + len > b.length) {
                k.befundBei(basis + p - 8, Meldung.TON_METADATEN, "COMT-Eintrag reicht ueber das Blockende");
                return;
            }
            text(k, "COMT", java.util.Arrays.copyOfRange(b, p, p + len));
            p += len + (len & 1);
        }
    }

    /** Textbloecke eintragen, sobald der Zeichensatz aller Texte feststeht. */
    private static void metadatenAbschliessen(Tonkontext k) {
        if (k.texte.isEmpty()) {
            return;
        }
        String zs = Feldtext.erkennen(k.texte, "US-ASCII");
        k.metadaten = QUELLE;
        k.zeichensatz = zs;
        for (Object[] f : k.textfelder) {
            byte[] b = (byte[]) f[2];
            String t = Feldtext.dekodieren(b, 0, b.length, zs);
            if (!t.isEmpty()) {
                k.e.metadatum(QUELLE, (String) f[0], (String) f[1], t);
            }
        }
    }
}
