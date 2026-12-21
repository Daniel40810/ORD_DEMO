package com.dan.ordx.ton;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * AU (Sun/NeXT, Big-Endian): 24-Byte-Kopf (Datenversatz, Datenlaenge,
 * Kodierung, Abtastrate, Kanaele), dahinter die Anmerkung bis zum
 * Datenversatz. Eine Datenlaenge 0xFFFFFFFF heisst "bis zum Dateiende".
 *
 * Kennungen (Oracles Tabelle der AU-Kodierungen, encoding = compressionType):
 * UNSPECIFIED, MULAW, LINEAR (8/16/24/32 Bit), FLOAT, DOUBLE, FRAGMENTED,
 * NESTED, DSP_CORE, DSP_DATA, UNKNOWN, DISPLAY, MULAW_SQUELCH, EMPHASIZED,
 * COMPRESSED, COMPRESSED_EMPHASIZED, DSP_COMMANDS, DSP_COMMANDS_SAMPLES,
 * ADPCM_G721, ADPCM_G722, ADPCM_G723_3, ADPCM_G723_5, ALAW.
 *
 * Die Anmerkung: Zeilen schluessel=wert (wie FFmpeg sie schreibt) oder freier
 * Text; Zeichensatz nach Feldtext (Vorgabe US-ASCII).
 */
final class AuLeser {

    static final String QUELLE = "AU-ANMERKUNG";

    /** Index = Kodierungsnummer 0 ... 27. */
    private static final String[] KENNUNG = {"UNSPECIFIED", "MULAW", "LINEAR", "LINEAR", "LINEAR", "LINEAR",
        "FLOAT", "DOUBLE", "FRAGMENTED", "NESTED", "DSP_CORE", "DSP_DATA", "DSP_DATA", "DSP_DATA", "DSP_DATA",
        "UNKNOWN", "DISPLAY", "MULAW_SQUELCH", "EMPHASIZED", "COMPRESSED", "COMPRESSED_EMPHASIZED",
        "DSP_COMMANDS", "DSP_COMMANDS_SAMPLES", "ADPCM_G721", "ADPCM_G722", "ADPCM_G723_3", "ADPCM_G723_5",
        "ALAW"};
    /** Bit je Wert, 0 = veraenderlich oder unbekannt. */
    private static final int[] BITS = {0, 8, 8, 16, 24, 32, 32, 64, 0, 0, 0, 8, 16, 24, 32, 0, 0, 8, 16, 16, 16,
        0, 0, 4, 8, 3, 5, 8};
    private static final String[][] NAMEN = {
        {"title", "titel"}, {"artist", "kuenstler"}, {"album", "album"}, {"comment", "kommentar"},
        {"date", "datum"}, {"location", "ort"}, {"latitude", "breite"}, {"longitude", "laenge"},
        {"keywords", "schlagworte"}, {"copyright", "rechte"}, {"encoder", "software"}, {"genre", "genre"}
    };

    private AuLeser() {
    }

    static void lesen(Tonkontext k) throws IOException, Tonfehler {
        Leser l = k.leser().bigEndian();
        if (k.n < 24) {
            throw new Tonfehler(Meldung.TON_KOPF, "AU-Kopf unvollstaendig (" + k.n + " von 24 Byte)").bei(0);
        }
        l.setzen(4);
        long versatz = l.u32();
        long groesse = l.u32();
        long kodierung = l.u32();
        long rate = l.u32();
        long kanaele = l.u32();
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 24, 4, ".snd: Daten ab " + versatz + ", " + (groesse == 0xFFFFFFFFL ? "L\u00e4nge offen"
                    : groesse + " Byte") + ", Kodierung " + kodierung + ", " + rate + " Hz, " + kanaele + " Kanal/Kan\u00e4le");
            if (versatz > 24) {
                k.block(0, "Anmerkung", 24, Math.min(versatz, k.n) - 24, 0, "Text zwischen Kopf und Daten");
            }
        }
        if (versatz < 24) {
            throw new Tonfehler(Meldung.TON_KOPF, "Datenversatz " + versatz + " kleiner als der Kopf (24 Byte)").bei(4);
        }
        if (versatz > k.n) {
            throw new Tonfehler(Meldung.TON_STRUKTUR, "Datenversatz " + versatz + " liegt hinter dem Dateiende ("
                                + k.n + " Byte)").bei(4);
        }
        int nr = kodierung <= 27 ? (int) kodierung : -1;
        k.kompression = nr >= 0 ? KENNUNG[nr] : "UNKNOWN";
        k.kodierung = nr == 1 ? "ULAW" : nr == 27 ? "ALAW" : nr >= 2 && nr <= 5 ? "PCM_SIGNED"
            : nr == 6 || nr == 7 ? "PCM_FLOAT" : null;
        int bits = nr >= 0 ? BITS[nr] : 0;
        k.bits = bits > 0 ? Integer.valueOf(bits) : null;
        k.abtastrate = rate;
        k.kanaele = (int) kanaele;
        k.kopfGelesen = true;

        anmerkung(k, (int) (versatz - 24));

        if (rate == 0 || kanaele == 0 || kanaele > 65535) {
            throw new Tonfehler(Meldung.TON_KOPF, "Abtastrate " + rate + ", Kanaele " + kanaele).bei(16);
        }
        long vorhanden = k.n - versatz;
        if (k.beobachtet()) {
            k.block(0, "Tondaten", versatz, groesse == 0xFFFFFFFFL ? vorhanden : groesse, 0,
                    (groesse == 0xFFFFFFFFL ? vorhanden : groesse) + " Byte");
        }
        if (groesse != 0xFFFFFFFFL) {
            if (groesse > vorhanden) {
                k.befundBei(k.n, Meldung.TON_KUERZER, "Kopf nennt " + groesse + " Byte Tondaten, vorhanden sind "
                            + vorhanden);
            } else {
                if (groesse < vorhanden) {
                    k.rest(versatz + groesse);
                }
                vorhanden = groesse;
            }
        }
        int darstellung = nr == 1 ? Abtastwerte.ULAW : nr == 27 ? Abtastwerte.ALAW : nr == 2 ? Abtastwerte.S8
            : nr == 3 ? Abtastwerte.S16BE : nr == 4 ? Abtastwerte.S24BE : nr == 5 ? Abtastwerte.S32BE
            : nr == 6 ? Abtastwerte.F32BE : nr == 7 ? Abtastwerte.F64BE : Abtastwerte.KEINE;
        int bytesJeWert = darstellung != Abtastwerte.KEINE ? Abtastwerte.bytes(darstellung)
            : nr >= 11 && nr <= 14 ? nr - 10 : 0;
        if (bytesJeWert > 0) {
            k.einzelwerte = vorhanden / (bytesJeWert * kanaele);
        }
        if (nr < 0) {
            throw new Tonfehler(Meldung.TON_VARIANTE, "Kodierung " + kodierung).bei(12);
        }
        k.datenStart = versatz;
        k.datenLaenge = vorhanden;
        k.darstellung = darstellung;
        k.dekodieren();
    }

    private static String name(String schluessel) {
        for (String[] n : NAMEN) {
            if (n[0].equalsIgnoreCase(schluessel)) {
                return n[1];
            }
        }
        return null;
    }

    /** Anmerkung zwischen Kopf und Daten: schluessel=wert je Zeile oder freier Text. */
    private static void anmerkung(Tonkontext k, int laenge) throws IOException {
        if (laenge <= 0) {
            return;
        }
        byte[] b = k.q.bytes(24, Math.min(laenge, 1 << 20));
        int ende = b.length;
        while (ende > 0 && b[ende - 1] == 0) {
            ende--;
        }
        if (ende == 0) {
            return;
        }
        byte[] t = java.util.Arrays.copyOf(b, ende);
        k.texte.add(t);
        String zs = Feldtext.erkennen(k.texte, "US-ASCII");
        String text = Feldtext.dekodieren(t, 0, t.length, zs);
        k.metadaten = QUELLE;
        k.zeichensatz = zs;
        boolean paare = false;
        for (String zeile : text.split("\n")) {
            int p = zeile.indexOf('=');
            if (p > 0) {
                paare = true;
                String s = zeile.substring(0, p).trim();
                k.e.metadatum(QUELLE, s, name(s), zeile.substring(p + 1).trim());
            }
        }
        if (!paare) {
            k.e.metadatum(QUELLE, "info", "kommentar", text.trim());
        }
    }
}
