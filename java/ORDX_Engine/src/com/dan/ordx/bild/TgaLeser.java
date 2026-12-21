package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * Truevision TGA (1.0 und 2.0 mit Fusszeile). Typen 1/2/3 roh, 9/10/11 RLE;
 * Farbtabelle, Ursprung (oben/unten, links/rechts), Alpha-Bits. STRUKTUR:
 * Kopf, Farbtabelle, Datenlaenge bzw. RLE-Pakete bis zum letzten Pixel.
 * Dekoder in ORDX selbst; 15/16 Bit gestreckt, Alpha nur mit Alpha-Bits.
 */
final class TgaLeser {

    private static final int FUSS = 26;

    private TgaLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().littleEndian();
        int idLaenge = l.u8();
        int tabelleTyp = l.u8();
        int typ = l.u8();
        int tabStart = l.u16();
        int tabLaenge = l.u16();
        int tabTiefe = l.u8();
        l.u16();
        l.u16();
        int w = l.u16();
        int h = l.u16();
        int tiefe = l.u8();
        int beschreibung = l.u8();
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 18, 0, "Typ " + typ + ", " + w + " \u00d7 " + h + ", " + tiefe + " Bit"
                    + (tabelleTyp == 1 ? ", Farbtabelle " + tabLaenge + " \u00d7 " + tabTiefe + " Bit" : ""));
            if (idLaenge > 0) {
                byte[] id = k.q.bytes(18, Math.min(idLaenge, 60));
                k.block(0, "Bildkennung", 18, idLaenge, 0, JpegLeser.lesbar(id, 0, id.length));
            }
        }
        if (typ == 32 || typ == 33) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "TGA-Typ " + typ + " (Huffman/Delta)").bei(2);
        }
        boolean farbtabelle = typ == 1 || typ == 9;
        boolean grau = typ == 3 || typ == 11;
        boolean rle = typ >= 9;
        if (!(farbtabelle || grau || typ == 2 || typ == 10) || tabelleTyp > 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "TGA-Typ " + typ + " mit Farbtabellentyp " + tabelleTyp)
                .bei(1);
        }
        boolean tiefeOk = farbtabelle ? tiefe == 8 || tiefe == 16
                : grau ? tiefe == 8 || tiefe == 16 : tiefe == 15 || tiefe == 16 || tiefe == 24 || tiefe == 32;
        if (!tiefeOk || farbtabelle && (tabelleTyp != 1 || tabLaenge == 0)) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "TGA-Typ " + typ + " mit " + tiefe + " Bit je Pixel").bei(16);
        }
        k.masse(w, h);
        int alphaBits = beschreibung & 0x0F;

        long ende = k.n;
        boolean fuss = false;
        if (k.n >= 18 + FUSS) {
            byte[] f = k.q.bytes(k.n - FUSS, FUSS);
            if (new String(f, 8, 18, "ISO-8859-1").equals("TRUEVISION-XFILE.\0")) {
                fuss = true;
                long erw = Metadaten.u32(f, 0, false);
                long ent = Metadaten.u32(f, 4, false);
                ende = k.n - FUSS;
                if (erw > 0 && erw < ende) {
                    ende = erw;
                }
                if (ent > 0 && ent < ende) {
                    ende = ent;
                }
            }
        }

        int eintrag = (tabTiefe + 7) / 8;
        long tabPos = 18 + idLaenge;
        int[] palette = null;
        if (tabelleTyp == 1) {
            if (tabTiefe != 15 && tabTiefe != 16 && tabTiefe != 24 && tabTiefe != 32) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Farbtabelle mit " + tabTiefe + " Bit").bei(7);
            }
            if (k.beobachtet()) {
                k.block(0, "Farbtabelle", tabPos, (long) tabLaenge * eintrag, 0, tabLaenge + " Farben zu " + tabTiefe
                        + " Bit");
            }
            byte[] t = k.bytes(tabPos, tabLaenge * eintrag);
            palette = new int[tabLaenge];
            for (int i = 0; i < tabLaenge; i++) {
                palette[i] = farbe(t, i * eintrag, tabTiefe, alphaBits);
            }
        }
        long start = tabPos + (long) tabLaenge * (tabelleTyp == 1 ? eintrag : 0);
        int bpp = (tiefe + 7) / 8;

        if (farbtabelle) {
            int[] rgb = new int[palette.length];
            for (int i = 0; i < rgb.length; i++) {
                rgb[i] = palette[i] & 0xFFFFFF;
            }
            k.inhalt(Inhalt.lut(tiefe, rgb, rgb.length, Inhalt.KEINE_TRANSPARENZ));
        } else if (grau) {
            k.inhalt(tiefe == 8 ? Inhalt.grau(8) : Inhalt.grauAlpha(16));
        } else if (tiefe == 32) {
            k.inhalt(alphaBits == 8 ? Inhalt.rgba(32) : Inhalt.rgb(32));
        } else {
            k.inhalt(Inhalt.rgb(tiefe == 24 ? 24 : 16));
        }
        k.kompression(rle ? "TARGARLE" : "NONE");
        k.einzelbilder(1);

        long pixel = (long) w * h;
        long datenEnde;
        if (k.beobachtet() && fuss) {
            byte[] f = k.bytes(k.n - FUSS, FUSS);
            long erw = Metadaten.u32(f, 0, false);
            long ent = Metadaten.u32(f, 4, false);
            k.block(0, "Fu\u00df", k.n - FUSS, FUSS, 0, "TRUEVISION-XFILE, Erweiterung bei " + erw
                    + ", Entwicklerverzeichnis bei " + ent);
            if (erw > 0 && erw + 2 <= k.n - FUSS) {
                int el = Metadaten.u16(k.bytes(erw, 2), 0, false);
                k.block(0, "Erweiterung", erw, Math.min(el, k.n - FUSS - erw), 0, "Erweiterungsbereich (" + el + " Byte)");
            }
            if (ent > 0 && ent + 2 <= k.n - FUSS) {
                int anzahl = Metadaten.u16(k.bytes(ent, 2), 0, false);
                k.block(0, "Entwickler", ent, 2 + 10L * anzahl, 0, "Entwicklerverzeichnis mit " + anzahl + " Eintr\u00e4gen");
            }
        }
        if (!rle) {
            datenEnde = start + pixel * bpp;
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, pixel * bpp, 0, "unkomprimiert, " + pixel + " Pixel zu " + bpp + " Byte");
            }
            if (datenEnde > ende) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, h, pixel * bpp,
                        Math.max(0, ende - start))).bei(ende);
            }
        } else {
            try {
                datenEnde = rleDurchlaufen(k, start, ende, pixel, bpp, null);
            } catch (Bildfehler x) {
                if (k.beobachtet()) {
                    k.block(0, "Bilddaten", start, ende - start, 0, "RLE, unvollst\u00e4ndig");
                }
                throw x;
            }
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, datenEnde - start, 0, "RLE, " + pixel + " Pixel");
            }
        }
        if (!fuss) {
            k.restPruefen(datenEnde);
        }

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            int[] bild = new int[(int) pixel];
            if (rle) {
                rleDurchlaufen(k, start, ende, pixel, bpp, new Wandler(bild, tiefe, grau, palette, tabStart, alphaBits));
            } else {
                Wandler wa = new Wandler(bild, tiefe, grau, palette, tabStart, alphaBits);
                byte[] d = k.bytes(start, (int) (pixel * bpp));
                for (int i = 0; i < pixel; i++) {
                    wa.pixel(d, i * bpp);
                }
            }
            boolean oben = (beschreibung & 0x20) != 0;
            boolean rechts = (beschreibung & 0x10) != 0;
            byte[] z = new byte[w * 4];
            k.pixelBeginn();
            for (int y = 0; y < h; y++) {
                int zeile = oben ? y : h - 1 - y;
                for (int x = 0; x < w; x++) {
                    int c = bild[zeile * w + (rechts ? w - 1 - x : x)];
                    z[4 * x] = (byte) (c >> 16);
                    z[4 * x + 1] = (byte) (c >> 8);
                    z[4 * x + 2] = (byte) c;
                    z[4 * x + 3] = (byte) (c >>> 24);
                }
                k.pixelZeile(z, z.length);
            }
            k.pixelEnde();
            k.imDekoder = false;
        }
    }

    /** ARGB aus einem Tabelleneintrag oder Pixel mit 15, 16, 24 oder 32 Bit (BGR[A]). */
    static int farbe(byte[] d, int o, int tiefe, int alphaBits) {
        if (tiefe == 24) {
            return 0xFF000000 | ((d[o + 2] & 0xFF) << 16) | ((d[o + 1] & 0xFF) << 8) | (d[o] & 0xFF);
        }
        if (tiefe == 32) {
            int a = alphaBits == 8 ? d[o + 3] & 0xFF : 255;
            return (a << 24) | ((d[o + 2] & 0xFF) << 16) | ((d[o + 1] & 0xFF) << 8) | (d[o] & 0xFF);
        }
        int v = (d[o] & 0xFF) | ((d[o + 1] & 0xFF) << 8);
        int r = Inhalt.achtBit((v >> 10) & 31, 5);
        int g = Inhalt.achtBit((v >> 5) & 31, 5);
        int b = Inhalt.achtBit(v & 31, 5);
        int a = tiefe == 16 && alphaBits >= 1 ? ((v & 0x8000) != 0 ? 255 : 0) : 255;
        return (a << 24) | (r << 16) | (g << 8) | b;
    }

    /** Setzt Pixel der Reihe nach in ein ARGB-Feld (Dateireihenfolge). */
    static final class Wandler {
        private final int[] bild;
        private final int tiefe;
        private final boolean grau;
        private final int[] palette;
        private final int tabStart;
        private final int alphaBits;
        private int i;

        Wandler(int[] bild, int tiefe, boolean grau, int[] palette, int tabStart, int alphaBits) {
            this.bild = bild;
            this.tiefe = tiefe;
            this.grau = grau;
            this.palette = palette;
            this.tabStart = tabStart;
            this.alphaBits = alphaBits;
        }

        void pixel(byte[] d, int o) {
            if (i >= bild.length) {
                return;
            }
            int c;
            if (palette != null) {
                int idx = (tiefe == 8 ? d[o] & 0xFF : (d[o] & 0xFF) | ((d[o + 1] & 0xFF) << 8)) - tabStart;
                if (idx < 0 || idx >= palette.length) {
                    throw new IllegalArgumentException("Farbindex " + (idx + tabStart) + " ausserhalb der Tabelle");
                }
                c = palette[idx];
            } else if (grau) {
                int g = d[o] & 0xFF;
                int a = tiefe == 16 ? d[o + 1] & 0xFF : 255;
                c = (a << 24) | (g << 16) | (g << 8) | g;
            } else {
                c = farbe(d, o, tiefe, alphaBits);
            }
            bild[i++] = c;
        }
    }

    /**
     * RLE-Pakete bis zum letzten Pixel durchlaufen (Kopfbyte: Bit 7 = Lauf,
     * Bits 0-6 = Anzahl - 1). Liefert das Ende der Daten.
     */
    private static long rleDurchlaufen(Bildkontext k, long start, long ende, long pixel, int bpp, Wandler wa)
            throws IOException, Bildfehler {
        long verfuegbar = Math.max(0, ende - start);
        byte[] d = k.q.bytes(start, (int) Math.min(verfuegbar, Integer.MAX_VALUE - 8));
        int p = 0;
        long gezaehlt = 0;
        while (gezaehlt < pixel) {
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden").bei(ende);
            }
            int kopf = d[p++] & 0xFF;
            int anzahl = (kopf & 0x7F) + 1;
            if ((kopf & 0x80) != 0) {
                if (p + bpp > d.length) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden").bei(ende);
                }
                if (wa != null) {
                    for (int i = 0; i < anzahl; i++) {
                        wa.pixel(d, p);
                    }
                }
                p += bpp;
            } else {
                if (p + anzahl * bpp > d.length) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden").bei(ende);
                }
                if (wa != null) {
                    for (int i = 0; i < anzahl; i++) {
                        wa.pixel(d, p + i * bpp);
                    }
                }
                p += anzahl * bpp;
            }
            gezaehlt += anzahl;
        }
        return start + p;
    }
}
