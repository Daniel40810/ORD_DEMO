package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.IOException;

/**
 * Windows-/OS2-Bitmap. STRUKTUR: Dateikopf, Infokopf (12 bis 124 Byte),
 * Palette, Bitmasken, Lage der Bilddaten; unkomprimiert muss die Datenlaenge
 * zu Breite, Hoehe und Zeilenauffuellung passen, RLE4/RLE8 wird bis zur
 * Endmarke (00 01) durchlaufen. Negative Hoehe = Zeilen von oben.
 * VOLL: ImageIO, Pixel-Pruefsumme.
 */
final class BmpLeser {

    private static final int BI_RGB = 0;
    private static final int BI_RLE8 = 1;
    private static final int BI_RLE4 = 2;
    private static final int BI_BITFIELDS = 3;
    private static final int BI_JPEG = 4;
    private static final int BI_PNG = 5;
    private static final int BI_ALPHABITFIELDS = 6;

    private BmpLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().littleEndian();
        l.setzen(2);
        long dateiGroesse = l.u32();
        l.u16();
        l.u16();
        long datenStart = l.u32();
        long kopf = l.u32();
        long w;
        long h;
        int ebenen;
        int bpp;
        int kompr = BI_RGB;
        long farbenBenutzt = 0;
        int eintrag = 4;
        long alphaMaske = 0;
        if (kopf == 12) {
            w = l.u16();
            h = (short) l.u16();
            ebenen = l.u16();
            bpp = l.u16();
            eintrag = 3;
        } else if (kopf == 16 || kopf == 40 || kopf == 52 || kopf == 56 || kopf == 64 || kopf == 108 || kopf == 124) {
            w = l.s32();
            h = l.s32();
            ebenen = l.u16();
            bpp = l.u16();
            if (kopf > 16) {
                kompr = (int) l.u32();
                l.u32();                       // Bildgroesse
                l.u32();
                l.u32();                       // Aufloesung
                farbenBenutzt = l.u32();
                l.u32();
            }
            if (kopf >= 56 && kopf != 64) {
                l.setzen(14 + 40 + 12);
                alphaMaske = l.u32();
            } else if (kopf == 40 && kompr == BI_ALPHABITFIELDS) {
                l.setzen(14 + 40 + 12);
                alphaMaske = l.u32();
            }
        } else {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "BMP-Infokopf mit " + kopf + " Byte").bei(14);
        }
        boolean obenNachUnten = h < 0;
        long hoehe = Math.abs(h);
        if (k.beobachtet()) {
            k.block(0, "Dateikopf", 0, 14, 2, "BITMAPFILEHEADER: Gr\u00f6\u00dfe " + dateiGroesse + ", Bilddaten ab "
                    + datenStart);
            k.block(0, "Infokopf", 14, kopf, 0, kopfName(kopf) + ": " + w + " \u00d7 " + h + ", " + bpp
                    + " Bit, Kompression " + kompr);
        }
        k.masse(w, hoehe);
        if (ebenen != 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, ebenen + " Ebenen (erlaubt ist 1)").bei(14);
        }
        if (bpp != 1 && bpp != 2 && bpp != 4 && bpp != 8 && bpp != 16 && bpp != 24 && bpp != 32) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, bpp + " Bit je Pixel").bei(14);
        }
        boolean kompOk = kompr == BI_RGB
                || kompr == BI_RLE8 && bpp == 8 || kompr == BI_RLE4 && bpp == 4
                || (kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS) && (bpp == 16 || bpp == 32)
                || kompr == BI_JPEG || kompr == BI_PNG;
        if (!kompOk) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Kompression " + kompr + " bei " + bpp + " Bit je Pixel")
                .bei(14);
        }
        if (k.beobachtet() && kopf == 40 && (kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS)) {
            k.block(0, "Bitmasken", 14 + 40, kompr == BI_BITFIELDS ? 12 : 16, 0, "Farbmasken R, G, B"
                    + (kompr == BI_ALPHABITFIELDS ? ", A" : ""));
        }

        int[] palette = null;
        int anzahl = 0;
        if (bpp <= 8) {
            anzahl = (int) (farbenBenutzt > 0 && farbenBenutzt <= (1 << bpp) ? farbenBenutzt : 1 << bpp);
            long pal = 14 + kopf + (kopf == 40 && kompr == BI_BITFIELDS ? 12 : 0)
                    + (kopf == 40 && kompr == BI_ALPHABITFIELDS ? 16 : 0);
            long verfuegbar = (datenStart - pal) / eintrag;
            if (verfuegbar < anzahl) {
                if (verfuegbar < 1) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "keine Palette vor den Bilddaten").bei(pal);
                }
                k.befundBei(pal, Meldung.KOPF_ABWEICHUNG, "Palette mit " + verfuegbar + " statt " + anzahl
                            + " Eintraegen");
                anzahl = (int) verfuegbar;
            }
            if (k.beobachtet()) {
                k.block(0, "Palette", pal, (long) anzahl * eintrag, 0, anzahl + " Farben zu je " + eintrag + " Byte");
            }
            byte[] p = k.bytes(pal, anzahl * eintrag);
            palette = new int[anzahl];
            for (int i = 0; i < anzahl; i++) {
                int o = i * eintrag;
                palette[i] = ((p[o + 2] & 0xFF) << 16) | ((p[o + 1] & 0xFF) << 8) | (p[o] & 0xFF);
            }
        }

        if (bpp <= 8) {
            k.inhalt(Inhalt.lut(bpp, palette, anzahl, Inhalt.KEINE_TRANSPARENZ));
        } else if (bpp == 16) {
            k.inhalt(Inhalt.rgb(16));
        } else if (bpp == 24) {
            k.inhalt(Inhalt.rgb(24));
        } else {
            k.inhalt(alphaMaske != 0 ? Inhalt.rgba(32) : Inhalt.rgb(32));
        }
        if (kompr == BI_RLE8 || kompr == BI_RLE4) {
            k.kompression("BMPRLE");
        } else if (kompr == BI_JPEG) {
            k.kompression("JPEG");
        } else if (kompr == BI_PNG) {
            k.kompression("DEFLATE");
        } else {
            k.kompression("NONE");
        }
        k.einzelbilder(1);

        if (datenStart > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Bilddaten beginnen hinter dem Dateiende (Byte "
                    + datenStart + ")").bei(10);
        }
        long vorhanden = k.n - datenStart;
        if (kompr == BI_RGB || kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS) {
            long zeile = ((w * bpp + 31) / 32) * 4;
            long noetig = zeile * hoehe;
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", datenStart, noetig, 0, hoehe + " Zeilen zu " + zeile + " Byte, "
                        + (obenNachUnten ? "von oben" : "von unten"));
            }
            if (vorhanden < noetig) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, hoehe, noetig, vorhanden))
                    .bei(k.n);
            }
            k.restPruefen(datenStart + noetig);
        } else if (kompr == BI_RLE8 || kompr == BI_RLE4) {
            if (obenNachUnten) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "RLE mit Zeilen von oben (negative Hoehe)").bei(14);
            }
            long ende;
            try {
                ende = rle(k, datenStart, kompr == BI_RLE4);
            } catch (Bildfehler x) {
                if (k.beobachtet()) {
                    k.block(0, "Bilddaten", datenStart, k.n - datenStart, 0, "RLE ohne Bildende");
                }
                throw x;
            }
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", datenStart, ende - datenStart, 0, "RLE bis zum Bildende (00 01)");
            }
            k.restPruefen(ende);
        } else if (k.beobachtet()) {
            k.block(0, "Bilddaten", datenStart, k.n - datenStart, 0, kompr == BI_JPEG ? "eingebettetes JPEG"
                    : "eingebettetes PNG");
        }
        if (dateiGroesse != k.n) {
            k.befundBei(2, Meldung.KOPF_ABWEICHUNG, "Dateigroesse im Kopf " + dateiGroesse + ", tatsaechlich " + k.n);
        }

        if (k.voll && k.dekodierbar()) {
            if (kompr == BI_JPEG || kompr == BI_PNG) {
                k.befund(Meldung.NICHT_DEKODIERT, "BMP mit eingebettetem " + (kompr == BI_JPEG ? "JPEG" : "PNG"));
                return;
            }
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "bmp", 1);
            if (b != null) {
                ImageIoDekoder.massePruefen(k, b, k.breite(), k.hoehe());
                if (k.pixelGewuenscht()) {
                    Pixelwandler.zeilen(b, k, null);
                }
            }
            k.imDekoder = false;
        }
    }

    /** RLE8/RLE4 bis zur Endmarke 00 01 durchlaufen; liefert das Ende der Daten. */
    private static long rle(Bildkontext k, long start, boolean vier) throws IOException, Bildfehler {
        long n = Math.min(k.n - start, 256L * 1024 * 1024);
        byte[] d = k.q.bytes(start, (int) n);
        int p = 0;
        while (p + 2 <= d.length) {
            int a = d[p] & 0xFF;
            int c = d[p + 1] & 0xFF;
            p += 2;
            if (a > 0) {
                continue;               // Lauf: a Pixel mit dem Wert c
            }
            if (c == 0) {
                continue;               // Zeilenende
            }
            if (c == 1) {
                return start + p;       // Bildende
            }
            if (c == 2) {
                p += 2;                 // Versatz dx, dy
                continue;
            }
            int bytes = vier ? (c + 1) / 2 : c;   // absolute Pixel, auf 16 Bit aufgefuellt
            p += bytes + (bytes & 1);
        }
        throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "RLE-Bildende (00 01)").bei(k.n);
    }

    private static String kopfName(long kopf) {
        return kopf == 12 ? "BITMAPCOREHEADER" : kopf == 40 ? "BITMAPINFOHEADER" : kopf == 108 ? "BITMAPV4HEADER"
            : kopf == 124 ? "BITMAPV5HEADER" : kopf == 16 || kopf == 64 ? "OS/2-Kopf" : "Infokopf " + kopf + " Byte";
    }
}
