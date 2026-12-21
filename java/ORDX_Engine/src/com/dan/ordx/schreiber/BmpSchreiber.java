package com.dan.ordx.schreiber;

/**
 * Windows-BMP mit BITMAPINFOHEADER (40 Byte): 1, 4 und 8 Bit mit Palette,
 * 24 Bit BGR; Zeilen auf 4 Byte aufgefuellt, von unten nach oben (Vorgabe)
 * oder von oben (negative Hoehe, scanlineOrder=normal). BMPRLE = RLE8 bzw.
 * RLE4 (immer von unten), jede Zeile mit 00 00, danach das Bildende 00 01;
 * RLE4 mit geraden absoluten Laeufen. Beides fuer den BMP-Leser von Java 8,
 * mit dem die OJVM dekodiert (Teil 98, Probe W11, 21.12.2026).
 *
 * Eigener Schreiber statt ImageIO: dessen RLE4 ist bei unruhigen Bildern
 * fehlerhaft (gelesen mit ImageIO selbst wichen 58243 von 63133 Pixeln ab).
 */
final class BmpSchreiber {

    private BmpSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean rle, boolean vonOben) {
        int w = a.breite;
        int h = a.hoehe;
        int bits = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.LUT ? a.bits : 24;
        int[] pal = a.art == Ausgabebild.MONO ? new int[] {0xFF000000, 0xFFFFFFFF}
                : a.art == Ausgabebild.LUT ? a.palette : null;
        int farben = pal == null ? 0 : pal.length;
        int zeile = ((w * bits + 31) / 32) * 4;
        int kompr = rle ? (bits == 8 ? 1 : 2) : 0;

        Ausgabepuffer d = new Ausgabepuffer(zeile * h + 64, false);
        byte[] z = new byte[zeile];
        for (int i = 0; i < h; i++) {
            int y = vonOben && !rle ? i : h - 1 - i;
            if (rle) {
                if (bits == 8) {
                    rle8(a.proben, y * w, w, d);
                } else {
                    rle4(a.proben, y * w, w, d);
                }
                // jede Zeile mit 00 00, danach das Bildende 00 01: der BMP-Leser
                // von Java 8 (OJVM) uebernimmt eine Zeile nur mit 00 00
                d.u8(0).u8(0);
            } else {
                java.util.Arrays.fill(z, (byte) 0);
                packen(a, y, bits, z);
                d.bytes(z);
            }
        }
        if (rle) {
            d.u8(0).u8(1);
        }
        byte[] daten = d.fertig();

        int start = 14 + 40 + 4 * farben;
        Ausgabepuffer p = new Ausgabepuffer(start + daten.length, false);
        p.text("BM").u32(start + daten.length).u16(0).u16(0).u32(start);
        p.u32(40).u32(w).u32(vonOben && !rle ? -h : h).u16(1).u16(bits).u32(kompr).u32(daten.length);
        p.u32(2835).u32(2835).u32(farben).u32(0);
        for (int i = 0; i < farben; i++) {
            int c = pal[i];
            p.u8(c).u8(c >> 8).u8(c >> 16).u8(0);
        }
        p.bytes(daten);
        return p.fertig();
    }

    private static void packen(Ausgabebild a, int y, int bits, byte[] z) {
        int w = a.breite;
        if (bits == 24) {
            for (int x = 0; x < w; x++) {
                int q = (y * w + x) * 3;
                z[3 * x] = a.proben[q + 2];
                z[3 * x + 1] = a.proben[q + 1];
                z[3 * x + 2] = a.proben[q];
            }
            return;
        }
        if (bits == 8) {
            System.arraycopy(a.proben, y * w, z, 0, w);
            return;
        }
        for (int x = 0; x < w; x++) {
            int v = a.proben[y * w + x] & 0xFF;
            int bit = x * bits;
            z[bit >> 3] |= (byte) (v << (8 - bits - (bit & 7)));
        }
    }

    /** RLE8 einer Zeile: Laeufe ab 2 gleichen Pixeln, sonst absolut (ab 3 Pixeln, auf 16 Bit aufgefuellt). */
    private static void rle8(byte[] q, int s, int w, Ausgabepuffer d) {
        int i = 0;
        while (i < w) {
            int lauf = 1;
            while (i + lauf < w && lauf < 255 && q[s + i + lauf] == q[s + i]) {
                lauf++;
            }
            if (lauf >= 2) {
                d.u8(lauf).u8(q[s + i]);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < w && k - i < 255 && !(k + 1 < w && q[s + k] == q[s + k + 1])) {
                k++;
            }
            int n = k - i;
            if (n < 3) {
                for (int j = i; j < k; j++) {
                    d.u8(1).u8(q[s + j]);
                }
            } else {
                d.u8(0).u8(n).bytes(q, s + i, n);
                if ((n & 1) != 0) {
                    d.u8(0);
                }
            }
            i = k;
        }
    }

    /**
     * RLE4 einer Zeile: Lauf = n Pixel abwechselnd aus den beiden Haelften
     * eines Bytes; gleiche Pixel als Lauf, sonst absolut mit einer geraden
     * Pixelzahl ab 4 (Bytezahl auf 16 Bit aufgefuellt), Reste von 1 bis 3
     * Pixeln als kurze Laeufe. Gerade, weil der BMP-Leser von Java 8 (OJVM)
     * das Fuellbyte nach einem ungeraden absoluten Lauf falsch berechnet.
     */
    private static void rle4(byte[] q, int s, int w, Ausgabepuffer d) {
        int i = 0;
        while (i < w) {
            int v = q[s + i] & 0x0F;
            int lauf = 1;
            while (i + lauf < w && lauf < 255 && (q[s + i + lauf] & 0x0F) == v) {
                lauf++;
            }
            if (lauf >= 3) {
                d.u8(lauf).u8(v << 4 | v);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < w && k - i < 252 && !(k + 2 < w && q[s + k] == q[s + k + 1] && q[s + k] == q[s + k + 2])) {
                k++;
            }
            int n = k - i;
            int m = n >= 4 ? n & ~1 : 0;
            if (m > 0) {
                d.u8(0).u8(m);
                int bytes = m / 2;
                for (int j = 0; j < bytes; j++) {
                    d.u8((q[s + i + 2 * j] & 0x0F) << 4 | (q[s + i + 2 * j + 1] & 0x0F));
                }
                if ((bytes & 1) != 0) {
                    d.u8(0);
                }
            }
            for (int j = i + m; j < k; j += 2) {
                int a = q[s + j] & 0x0F;
                int b = j + 1 < k ? q[s + j + 1] & 0x0F : 0;
                d.u8(j + 1 < k ? 2 : 1).u8(a << 4 | b);
            }
            i = k;
        }
    }
}
