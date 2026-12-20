package com.dan.ordx.bild;

/**
 * Kennungen des Inhaltsformats (ORDImage.contentFormat) nach dem Schema von
 * Oracle Multimedia: Bittiefe je Pixel, dann die Art.
 *
 * <pre>
 *   1BITMONOCHROME          schwarz/weiss (auch 1-Bit-Palette aus Schwarz und Weiss)
 *   {n}BITGRAYSCALE         Graustufen, n Bit           {n}BITGRAYSCALEA  mit Alpha
 *   {n}BITRGB               Farbe direkt, n = 3 x Kanal {n}BITRGBA        mit Alpha
 *   {n}BITCMYK              CMYK
 *   {n}BITLUTRGB, LUTGRAY   Palette mit n Bit je Index; T = eine transparente
 *                           Farbe (nur 0 oder 255), A = Alphawerte je Eintrag
 * </pre>
 * n zaehlt den ganzen Pixel: 24BITRGB, 32BITRGBA, 48BITRGB, 16BITGRAYSCALEA.
 */
final class Inhalt {

    static final int KEINE_TRANSPARENZ = 0;
    static final int TRANSPARENTE_FARBE = 1;
    static final int ALPHA = 2;

    private Inhalt() {
    }

    static String grau(int bits) {
        return bits == 1 ? "1BITMONOCHROME" : bits + "BITGRAYSCALE";
    }

    static String grauAlpha(int bitsGesamt) {
        return bitsGesamt + "BITGRAYSCALEA";
    }

    static String rgb(int bitsGesamt) {
        return bitsGesamt + "BITRGB";
    }

    static String rgba(int bitsGesamt) {
        return bitsGesamt + "BITRGBA";
    }

    static String cmyk(int bitsGesamt) {
        return bitsGesamt + "BITCMYK";
    }

    /**
     * Palette.
     *
     * @param bits    Bit je Index
     * @param palette Farben als 0xRRGGBB (null, wenn unbekannt)
     * @param anzahl  benutzte Eintraege
     */
    static String lut(int bits, int[] palette, int anzahl, int transparenz) {
        if (palette != null && bits == 1 && anzahl == 2 && transparenz == KEINE_TRANSPARENZ
                && ((palette[0] & 0xFFFFFF) == 0 && (palette[1] & 0xFFFFFF) == 0xFFFFFF
                    || (palette[0] & 0xFFFFFF) == 0xFFFFFF && (palette[1] & 0xFFFFFF) == 0)) {
            return "1BITMONOCHROME";
        }
        boolean grau = palette != null && anzahl > 0;
        for (int i = 0; grau && i < anzahl && i < palette.length; i++) {
            int r = (palette[i] >> 16) & 0xFF;
            int g = (palette[i] >> 8) & 0xFF;
            int b = palette[i] & 0xFF;
            grau = r == g && g == b;
        }
        String s = bits + (grau ? "BITLUTGRAY" : "BITLUTRGB");
        if (transparenz == TRANSPARENTE_FARBE) {
            return s + "T";
        }
        return transparenz == ALPHA ? s + "A" : s;
    }

    /** Bits, die ein Hoechstwert braucht (255 -> 8, 15 -> 4, 65535 -> 16). */
    static int bitsFuer(int hoechstwert) {
        return 32 - Integer.numberOfLeadingZeros(Math.max(1, hoechstwert));
    }

    /**
     * Ein Abtastwert mit beliebiger Tiefe als 8-Bit-Wert: 8 Bit unveraendert,
     * mehr als 8 Bit die oberen 8 Bit, weniger gerundet auf 0..255 gestreckt.
     */
    static int achtBit(int v, int bits) {
        if (bits == 8) {
            return v & 0xFF;
        }
        if (bits > 8) {
            return (v >>> (bits - 8)) & 0xFF;
        }
        int max = (1 << bits) - 1;
        return (v * 255 + max / 2) / max;
    }

    /** Wert mit Hoechstwert (Netpbm) als 8-Bit-Wert: 255 unveraendert, 65535 obere 8 Bit, sonst gerundet. */
    static int achtBitMax(int v, int max) {
        if (max == 255) {
            return v;
        }
        if (max == 65535) {
            return v >>> 8;
        }
        return (int) (((long) v * 255 + max / 2) / max);
    }
}
