package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * Sun Raster: Typ 0/1 roh (BGR), 2 RLE (0x80-Laeufe), 3 roh (RGB); 1, 8, 24,
 * 32 Bit; RGB-Farbtabelle; Zeilen auf 16 Bit aufgefuellt. STRUKTUR: Kopf,
 * Farbtabelle, Datenlaenge bzw. RLE bis zum letzten Byte. Dekoder in ORDX.
 * Ohne Farbtabelle ist bei 1 Bit eine gesetzte 1 schwarz.
 */
final class SunLeser {

    private SunLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().bigEndian();
        l.setzen(4);
        long w = l.u32();
        long h = l.u32();
        int tiefe = (int) l.u32();
        long laenge = l.u32();
        int typ = (int) l.u32();
        int tabTyp = (int) l.u32();
        long tabLaenge = l.u32();
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 32, 4, w + " \u00d7 " + h + ", " + tiefe + " Bit, Typ " + typ + ", Farbtabelle "
                    + tabTyp + " (" + tabLaenge + " Byte)");
            if (tabLaenge > 0) {
                k.block(0, "Farbtabelle", 32, tabLaenge, 0, tabLaenge / 3 + " Farben (erst alle Rot, dann Gr\u00fcn, Blau)");
            }
        }
        if (typ == 4 || typ == 5 || typ == 0xFFFF) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "Sun-Raster-Typ " + typ).bei(20);
        }
        if (typ > 5 || tiefe != 1 && tiefe != 8 && tiefe != 24 && tiefe != 32 || tabTyp > 2) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Typ " + typ + ", " + tiefe + " Bit, Farbtabelle " + tabTyp)
                .bei(12);
        }
        k.masse(w, h);
        int[] palette = null;
        if (tabTyp == 1 && tabLaenge > 0) {
            if (tabLaenge % 3 != 0 || tabLaenge > 3 * 256) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Farbtabelle mit " + tabLaenge + " Byte").bei(28);
            }
            int n = (int) (tabLaenge / 3);
            byte[] t = k.bytes(32, (int) tabLaenge);
            palette = new int[n];
            for (int i = 0; i < n; i++) {
                palette[i] = ((t[i] & 0xFF) << 16) | ((t[n + i] & 0xFF) << 8) | (t[2 * n + i] & 0xFF);
            }
        }
        if (tiefe <= 8) {
            k.inhalt(palette != null ? Inhalt.lut(tiefe, palette, palette.length, Inhalt.KEINE_TRANSPARENZ)
                    : Inhalt.grau(tiefe));
        } else {
            k.inhalt(Inhalt.rgb(tiefe));
        }
        k.kompression(typ == 2 ? "SUNRLE" : "NONE");
        k.einzelbilder(1);

        long zeile = ((w * tiefe + 15) / 16) * 2;
        long noetig = zeile * h;
        long start = 32 + tabLaenge;
        if (noetig > Integer.MAX_VALUE - 8) {
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, w + " x " + h + " Pixel").bei(4);
        }
        byte[] roh = null;
        if (typ == 2) {
            long[] ende = new long[1];
            roh = rle(k, start, (int) noetig, k.pixelGewuenscht() && k.voll, ende);
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, ende[0] - start, 0, "RLE (Fluchtzeichen 80), " + noetig
                        + " Byte entpackt");
            }
            if (laenge != 0 && laenge != ende[0] - start) {
                k.befundBei(16, Meldung.KOPF_ABWEICHUNG, "Datenlaenge im Kopf " + laenge + ", RLE-Daten "
                            + (ende[0] - start));
            }
            k.restPruefen(ende[0]);
        } else {
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, noetig, 0, h + " Zeilen zu " + zeile + " Byte");
            }
            if (start + noetig > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, h, noetig,
                        Math.max(0, k.n - start))).bei(k.n);
            }
            k.restPruefen(start + noetig);
        }

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            if (roh == null) {
                roh = k.bytes(start, (int) noetig);
            }
            int bw = (int) w;
            byte[] z = new byte[bw * 4];
            k.pixelBeginn();
            for (int y = 0; y < h; y++) {
                int b = (int) (y * zeile);
                for (int x = 0; x < bw; x++) {
                    int r;
                    int g;
                    int bl;
                    if (tiefe == 1 || tiefe == 8) {
                        int v = tiefe == 8 ? roh[b + x] & 0xFF : (roh[b + (x >> 3)] >> (7 - (x & 7))) & 1;
                        int c;
                        if (palette != null) {
                            c = v < palette.length ? palette[v] : 0;
                        } else if (tiefe == 1) {
                            c = v == 1 ? 0 : 0xFFFFFF;
                        } else {
                            c = (v << 16) | (v << 8) | v;
                        }
                        r = (c >> 16) & 0xFF;
                        g = (c >> 8) & 0xFF;
                        bl = c & 0xFF;
                    } else {
                        int o = b + x * (tiefe / 8) + (tiefe == 32 ? 1 : 0);
                        if (typ == 3) {
                            r = roh[o] & 0xFF;
                            g = roh[o + 1] & 0xFF;
                            bl = roh[o + 2] & 0xFF;
                        } else {
                            bl = roh[o] & 0xFF;
                            g = roh[o + 1] & 0xFF;
                            r = roh[o + 2] & 0xFF;
                        }
                    }
                    z[4 * x] = (byte) r;
                    z[4 * x + 1] = (byte) g;
                    z[4 * x + 2] = (byte) bl;
                    z[4 * x + 3] = (byte) 255;
                }
                k.pixelZeile(z, z.length);
            }
            k.pixelEnde();
            k.imDekoder = false;
        }
    }

    /** Sun-RLE entpacken bzw. nur durchlaufen: 80 n v = (n+1) mal v, 80 00 = ein 80. */
    private static byte[] rle(Bildkontext k, long start, int noetig, boolean behalten, long[] ende)
            throws IOException, Bildfehler {
        byte[] d = k.q.bytes(start, (int) Math.min(k.n - start, Integer.MAX_VALUE - 8));
        byte[] aus = behalten ? new byte[noetig] : null;
        int p = 0;
        int o = 0;
        while (o < noetig) {
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden").bei(k.n);
            }
            int c = d[p++] & 0xFF;
            if (c != 0x80) {
                if (aus != null) {
                    aus[o] = (byte) c;
                }
                o++;
                continue;
            }
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden").bei(k.n);
            }
            int n = d[p++] & 0xFF;
            if (n == 0) {
                if (aus != null) {
                    aus[o] = (byte) 0x80;
                }
                o++;
                continue;
            }
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden").bei(k.n);
            }
            byte v = d[p++];
            int anzahl = Math.min(n + 1, noetig - o);
            if (aus != null) {
                for (int i = 0; i < anzahl; i++) {
                    aus[o + i] = v;
                }
            }
            o += anzahl;
        }
        ende[0] = start + p;
        return aus;
    }
}
