package com.dan.ordx.ton;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * WAV (RIFF/WAVE, Little-Endian): fmt (auch WAVE_FORMAT_EXTENSIBLE), fact,
 * LIST/INFO, data. Bloecke ungerader Laenge mit Fuellbyte; ein fehlendes
 * Fuellbyte wird toleriert (Hinweis).
 *
 * Java Sound meldet ein abgeschnittenes WAV nicht (Stufe 2c, F08) - ORDX
 * vergleicht die Laenge im data-Kopf mit den vorhandenen Byte.
 */
final class WavLeser {

    private static final long OFFEN = 0xFFFFFFFFL;

    private WavLeser() {
    }

    static void lesen(Tonkontext k) throws IOException, Tonfehler {
        Leser l = k.leser().littleEndian();
        if (k.n < 12) {
            throw new Tonfehler(Meldung.TON_KOPF, "RIFF-Kopf unvollstaendig (" + k.n + " Byte)").bei(0);
        }
        l.setzen(4);
        long riffEnde = 8 + l.u32();
        long ende = Math.min(riffEnde, k.n);
        k.block(0, "RIFF WAVE", 0, riffEnde, 12, "RIFF-Container, " + (riffEnde - 8) + " Byte");
        long fmtPos = -1;
        long factPos = -1;

        WaveFormat wf = null;
        Long fact = null;
        long datenStart = -1;
        long datenKopf = 0;
        boolean datenOffen = false;
        long pos = 12;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                if (wf != null && datenStart >= 0) {
                    k.befundBei(pos, Meldung.TON_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos + " (uebergangen)");
                    break;
                }
                throw new Tonfehler(Meldung.TON_STRUKTUR, "keine Blockkennung an Stelle " + pos).bei(pos);
            }
            if (k.beobachtet()) {
                blockMelden(k, id, pos, len);
            }
            if (id.equals("data")) {
                datenStart = daten;
                datenKopf = len;
                if (len == OFFEN || len == 0 && k.n > daten) {
                    datenOffen = true;
                    datenKopf = k.n - daten;
                    k.befundBei(pos + 4, Meldung.TON_KOPF_ABWEICHUNG, "data-Laenge " + len
                                + " (offen), Daten bis zum Dateiende");
                }
                if (daten + datenKopf >= ende) {
                    break;
                }
            } else if (daten + len > k.n) {
                if (id.equals("fmt ")) {
                    throw new Tonfehler(Meldung.TON_KOPF, "fmt-Block reicht ueber das Dateiende").bei(pos);
                }
                k.befundBei(pos, Meldung.TON_METADATEN, "Block '" + id.trim() + "' reicht ueber das Dateiende");
                break;
            } else if (id.equals("fmt ")) {
                fmtPos = pos;
                try {
                    wf = WaveFormat.lesen(k.q.bytes(daten, (int) len));
                } catch (IllegalArgumentException x) {
                    throw new Tonfehler(Meldung.TON_KOPF, x.getMessage()).bei(daten);
                }
            } else if (id.equals("fact") && len >= 4) {
                factPos = pos;
                l.setzen(daten);
                fact = l.u32();
            } else if (id.equals("LIST") && len >= 4) {
                byte[] b = k.q.bytes(daten, (int) Math.min(len, 1 << 20));
                String typ = new String(b, 0, 4, java.nio.charset.StandardCharsets.ISO_8859_1);
                if (typ.equals("INFO")) {
                    RiffInfo.bloecke(k.e, b, 4, daten, 2);
                    RiffInfo.Info info = RiffInfo.lesen(b, 4, k.e);
                    if (info.felder > 0) {
                        k.metadaten = RiffInfo.QUELLE;
                        k.zeichensatz = info.zeichensatz;
                    }
                    if (info.problem != null) {
                        k.befundBei(daten, Meldung.TON_METADATEN, info.problem);
                    }
                }
            } else if ((id.equals("id3 ") || id.equals("ID3 ")) && k.metadaten == null) {
                k.metadaten = "ID3";
            }
            pos = k.naechster(daten, len, ende, id);
        }

        if (wf == null) {
            throw new Tonfehler(Meldung.TON_KOPF, "fmt-Block fehlt");
        }
        k.kopfGelesen = true;
        k.kanaele = wf.kanaele;
        k.abtastrate = wf.abtastrate;
        k.bits = wf.bitsAngabe();
        k.kodierung = wf.kodierung();
        k.kompression = wf.kompression();
        if (wf.kanaele <= 0 || wf.abtastrate <= 0 || wf.blockAlign <= 0) {
            throw new Tonfehler(Meldung.TON_KOPF, "Kanaele " + wf.kanaele + ", Abtastrate " + wf.abtastrate
                                + ", Blockgroesse " + wf.blockAlign).bei(fmtPos);
        }
        if (datenStart < 0) {
            throw new Tonfehler(Meldung.TON_FEHLT, "data-Block fehlt");
        }

        long vorhanden = Math.min(datenKopf, k.n - datenStart);
        if (vorhanden < datenKopf) {
            k.befundBei(k.n, Meldung.TON_KUERZER, "data nennt " + datenKopf + " Byte, vorhanden sind " + vorhanden);
        } else if (!datenOffen && riffEnde > k.n) {
            k.befundBei(4, Meldung.TON_KOPF_ABWEICHUNG, "RIFF-Laenge zeigt " + (riffEnde - k.n)
                     + " Byte ueber das Dateiende");
        }
        if (riffEnde < k.n && !datenOffen) {
            k.rest(riffEnde);
        }

        if (wf.festeGroesse()) {
            k.einzelwerte = vorhanden / wf.blockAlign;
            if (vorhanden % wf.blockAlign != 0) {
                k.befundBei(datenStart + vorhanden - vorhanden % wf.blockAlign, Meldung.TON_KOPF_ABWEICHUNG,
                            "letzter Block unvollstaendig (" + vorhanden % wf.blockAlign + " von " + wf.blockAlign
                            + " Byte)");
            }
            if (fact != null && fact != k.einzelwerte && vorhanden == datenKopf) {
                k.befundBei(factPos, Meldung.TON_KOPF_ABWEICHUNG, "fact nennt " + fact + " Werte, data enthaelt "
                         + k.einzelwerte);
            }
        } else if (fact != null && vorhanden == datenKopf) {
            k.einzelwerte = fact;
        } else if (wf.werteJeBlock > 0) {
            k.einzelwerte = vorhanden / wf.blockAlign * wf.werteJeBlock;
        }

        k.datenStart = datenStart;
        k.datenLaenge = vorhanden;
        k.darstellung = wf.darstellung();
        k.dekodieren();
    }

    /** Meldet einen Block des RIFF-Containers (Ebene 1) mit kurzem Text. */
    private static void blockMelden(Tonkontext k, String id, long pos, long len) throws IOException {
        String text;
        String kennung = id;
        if (id.equals("fmt ")) {
            String t;
            try {
                WaveFormat w = WaveFormat.lesen(k.q.bytes(pos + 8, (int) Math.min(len, Math.max(0, k.n - pos - 8))));
                t = "Format " + w.kompression() + ", " + w.kanaele + " Kanal/Kan\u00e4le, " + w.abtastrate + " Hz, "
                    + w.bits + " Bit, Blockgr\u00f6\u00dfe " + w.blockAlign;
            } catch (RuntimeException x) {
                t = "Format (nicht lesbar)";
            }
            text = t;
        } else if (id.equals("data")) {
            text = "Tondaten, " + len + " Byte";
        } else if (id.equals("fact")) {
            text = "Zahl der Werte";
        } else if (id.equals("LIST") && len >= 4 && pos + 12 <= k.n) {
            String typ = new String(k.q.bytes(pos + 8, 4), java.nio.charset.StandardCharsets.ISO_8859_1);
            kennung = "LIST " + typ;
            text = typ.equals("INFO") ? "Metadaten (RIFF-INFO)" : "Liste";
        } else if (id.equals("id3 ") || id.equals("ID3 ")) {
            text = "ID3-Metadaten";
        } else if (id.equals("cue ")) {
            text = "Marken";
        } else if (id.equals("smpl")) {
            text = "Sampler-Angaben";
        } else if (id.equals("bext")) {
            text = "Broadcast-Wave-Kopf";
        } else {
            text = "Zusatzblock";
        }
        k.block(1, kennung.trim(), pos, 8 + len, id.equals("LIST") ? 12 : 8, text);
    }
}
