package com.dan.ordx.schreiber;

/**
 * Truevision TGA 2.0 mit Fusszeile, Ursprung oben links: Typ 1/9 Farbtabelle
 * (8 Bit Index, Eintraege BGR 24 Bit), 2/10 Echtfarbe (BGR 24 Bit, BGRA 32
 * Bit mit 8 Alpha-Bits), 3/11 Grau (8 Bit, mit Alpha 16 Bit). RLE (TARGARLE)
 * mit Paketen, die nicht ueber das Zeilenende reichen.
 */
final class TgaSchreiber {

    private TgaSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean rle) {
        int w = a.breite;
        int h = a.hoehe;
        boolean lut = a.art == Ausgabebild.LUT;
        boolean grau = a.art == Ausgabebild.GRAU || a.art == Ausgabebild.GRAUA;
        int typ = (lut ? 1 : grau ? 3 : 2) + (rle ? 8 : 0);
        int bpp = a.art == Ausgabebild.RGBA ? 4 : a.art == Ausgabebild.RGB ? 3 : a.art == Ausgabebild.GRAUA ? 2 : 1;
        int alphaBits = a.art == Ausgabebild.RGBA || a.art == Ausgabebild.GRAUA ? 8 : 0;
        int[] pal = lut ? a.palette : null;
        Ausgabepuffer p = new Ausgabepuffer(w * h * bpp + 1024, false);
        p.u8(0).u8(lut ? 1 : 0).u8(typ);
        p.u16(0).u16(lut ? pal.length : 0).u8(lut ? 24 : 0);
        p.u16(0).u16(0).u16(w).u16(h).u8(8 * bpp).u8(alphaBits | 0x20);
        if (lut) {
            for (int c : pal) {
                p.u8(c).u8(c >> 8).u8(c >> 16);
            }
        }
        byte[] zeile = new byte[w * bpp];
        int k = a.kanaele();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int q = (y * w + x) * k;
                int z = x * bpp;
                if (a.art == Ausgabebild.RGB || a.art == Ausgabebild.RGBA) {
                    zeile[z] = a.proben[q + 2];
                    zeile[z + 1] = a.proben[q + 1];
                    zeile[z + 2] = a.proben[q];
                    if (bpp == 4) {
                        zeile[z + 3] = a.proben[q + 3];
                    }
                } else if (a.art == Ausgabebild.GRAUA) {
                    zeile[z] = a.proben[q];
                    zeile[z + 1] = a.proben[q + 1];
                } else {
                    zeile[z] = a.proben[q];
                }
            }
            if (rle) {
                rleZeile(zeile, w, bpp, p);
            } else {
                p.bytes(zeile);
            }
        }
        p.u32(0).u32(0).text("TRUEVISION-XFILE.").u8(0);
        return p.fertig();
    }

    /** RLE-Pakete einer Zeile: Lauf ab 2 gleichen Pixeln, sonst woertlich, je hoechstens 128. */
    private static void rleZeile(byte[] z, int w, int bpp, Ausgabepuffer p) {
        int i = 0;
        while (i < w) {
            int lauf = 1;
            while (i + lauf < w && lauf < 128 && gleich(z, i, i + lauf, bpp)) {
                lauf++;
            }
            if (lauf >= 2) {
                p.u8(0x80 | (lauf - 1)).bytes(z, i * bpp, bpp);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < w && k - i < 128 && !(k + 1 < w && gleich(z, k, k + 1, bpp))) {
                k++;
            }
            if (k == i) {
                k = i + 1;
            }
            p.u8(k - i - 1).bytes(z, i * bpp, (k - i) * bpp);
            i = k;
        }
    }

    private static boolean gleich(byte[] z, int a, int b, int bpp) {
        for (int i = 0; i < bpp; i++) {
            if (z[a * bpp + i] != z[b * bpp + i]) {
                return false;
            }
        }
        return true;
    }
}
