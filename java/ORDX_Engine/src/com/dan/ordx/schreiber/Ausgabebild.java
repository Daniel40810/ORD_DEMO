package com.dan.ordx.schreiber;

/**
 * Ein Bild fertig zum Schreiben: Inhaltsart, Proben und gegebenenfalls die
 * Palette. Die Bildwerkstatt bestimmt das Inhaltsformat und reduziert die
 * Farben; die Schreiber setzen nur noch um, was hier steht.
 *
 * <pre>
 *   art    Proben je Pixel (je 1 Byte)        Inhaltsformat (ORDX-Kennung)
 *   MONO   1: 0 = schwarz, 1 = weiss          1BITMONOCHROME
 *   GRAU   1: Grauwert                        8BITGRAYSCALE
 *   GRAUA  2: Grauwert, Alpha                 16BITGRAYSCALEA
 *   RGB    3: R, G, B                         24BITRGB
 *   RGBA   4: R, G, B, A                      32BITRGBA
 *   LUT    1: Index in die Palette            {bits}BITLUT(RGB|GRAY)[T|A]
 * </pre>
 * Die Palette hat hoechstens 2^bits Eintraege (ARGB); transparent ist der
 * Index der transparenten Farbe (LUT mit T) oder -1.
 */
public final class Ausgabebild {

    public static final int MONO = 1;
    public static final int GRAU = 2;
    public static final int GRAUA = 3;
    public static final int RGB = 4;
    public static final int RGBA = 5;
    public static final int LUT = 6;

    public final int breite;
    public final int hoehe;
    public final int art;
    /** Bit je Index bei LUT (1, 2, 4, 8); sonst 8 (MONO: 1). */
    public final int bits;
    public final byte[] proben;
    public final int[] palette;
    public final int transparent;

    public Ausgabebild(int breite, int hoehe, int art, int bits, byte[] proben, int[] palette, int transparent) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.art = art;
        this.bits = bits;
        this.proben = proben;
        this.palette = palette;
        this.transparent = transparent;
    }

    /** Proben je Pixel. */
    public int kanaele() {
        if (art == GRAUA) {
            return 2;
        }
        if (art == RGB) {
            return 3;
        }
        return art == RGBA ? 4 : 1;
    }

    /** Hat die Palette Alphawerte unter 255 (LUT mit A oder T)? */
    public boolean paletteMitAlpha() {
        if (palette == null) {
            return false;
        }
        for (int c : palette) {
            if (c >>> 24 != 255) {
                return true;
            }
        }
        return false;
    }

    /** Sind alle Palettenfarben grau? */
    public boolean paletteGrau() {
        if (palette == null) {
            return false;
        }
        for (int c : palette) {
            int r = (c >> 16) & 0xFF;
            if (r != ((c >> 8) & 0xFF) || r != (c & 0xFF)) {
                return false;
            }
        }
        return true;
    }

    /** Farbe eines Pixels als ARGB, so wie ein Leser sie zurueckliefern soll. */
    public int argb(int i) {
        int k = kanaele();
        int p = i * k;
        if (art == MONO) {
            return proben[p] != 0 ? 0xFFFFFFFF : 0xFF000000;
        }
        if (art == GRAU) {
            int g = proben[p] & 0xFF;
            return 0xFF000000 | g << 16 | g << 8 | g;
        }
        if (art == GRAUA) {
            int g = proben[p] & 0xFF;
            return (proben[p + 1] & 0xFF) << 24 | g << 16 | g << 8 | g;
        }
        if (art == RGB) {
            return 0xFF000000 | (proben[p] & 0xFF) << 16 | (proben[p + 1] & 0xFF) << 8 | (proben[p + 2] & 0xFF);
        }
        if (art == RGBA) {
            return (proben[p + 3] & 0xFF) << 24 | (proben[p] & 0xFF) << 16 | (proben[p + 1] & 0xFF) << 8
                    | (proben[p + 2] & 0xFF);
        }
        int idx = proben[p] & 0xFF;
        return idx < palette.length ? palette[idx] : 0xFF000000;
    }

    /** Palette auf 2^bits Eintraege aufgefuellt (schwarz, deckend). */
    public int[] volle(int anzahlBits) {
        int n = 1 << anzahlBits;
        int[] v = new int[n];
        for (int i = 0; i < n; i++) {
            v[i] = palette != null && i < palette.length ? palette[i] : 0xFF000000;
        }
        return v;
    }
}
