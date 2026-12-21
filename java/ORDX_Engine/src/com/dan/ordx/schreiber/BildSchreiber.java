package com.dan.ordx.schreiber;

import com.dan.ordx.Format;
import java.io.IOException;

/**
 * Einstieg der Bildschreiber (ab 0.5.0): ORDX schreibt jedes Bildformat, das
 * es liest. JFIF, PNGF, GIFF und WBMP ueber ImageIO, BMP, TIFF, Netpbm, TGA
 * und Sun Raster mit eigenen Schreibern (Java 8 hat fuer TIFF, Netpbm, TGA
 * und Sun Raster keine, und das RLE4 von ImageIO ist fehlerhaft).
 *
 * Welche Inhaltsformate ein Format aufnimmt, entscheidet die Werkstatt
 * (Inhaltsziel); hier steht, welche Kompressionsformate es gibt.
 * Bewusst if statt switch ueber das Format (README Regel 4).
 */
public final class BildSchreiber {

    private BildSchreiber() {
    }

    /** Schreibt ORDX dieses Format? */
    public static boolean schreibbar(Format f) {
        return f != null && f.art() == com.dan.ordx.Art.BILD;
    }

    /**
     * Kompressionsformate (Kennungen nach Oracle Multimedia), die ORDX fuer
     * dieses Dateiformat schreibt; das erste ist die Vorgabe.
     */
    public static String[] kompressionen(Format f) {
        if (f == Format.JFIF) {
            return new String[] {"JPEG", "JPEG-PROGRESSIVE"};
        }
        if (f == Format.PNGF) {
            return new String[] {"DEFLATE", "DEFLATE-ADAM7"};
        }
        if (f == Format.GIFF) {
            return new String[] {"GIFLZW", "GIFLZW-INTERLACED"};
        }
        if (f == Format.BMPF) {
            return new String[] {"NONE", "BMPRLE"};
        }
        if (f == Format.TIFF) {
            return new String[] {"NONE", "PACKBITS", "LZW", "LZWHDIFF", "DEFLATE"};
        }
        if (f == Format.PBMF || f == Format.PGMF || f == Format.PPMF || f == Format.PNMF) {
            return new String[] {"RAW", "ASCII"};
        }
        if (f == Format.TGAF) {
            return new String[] {"NONE", "TARGARLE"};
        }
        if (f == Format.RASF) {
            return new String[] {"NONE", "SUNRLE"};
        }
        return new String[] {"NONE"};
    }

    /** Gehoert das Kompressionsformat zum Dateiformat? */
    public static boolean passt(Format f, String kompression) {
        for (String k : kompressionen(f)) {
            if (k.equals(kompression)) {
                return true;
            }
        }
        return false;
    }

    public static byte[] schreiben(Ausgabebild a, Format f, Schreiboptionen o) throws IOException {
        if (f == Format.JFIF) {
            return ImageIoSchreiber.schreiben(a, "jpeg", o);
        }
        if (f == Format.PNGF) {
            return ImageIoSchreiber.schreiben(a, "png", o);
        }
        if (f == Format.GIFF) {
            return ImageIoSchreiber.schreiben(a, "gif", o);
        }
        if (f == Format.BMPF) {
            return BmpSchreiber.schreiben(a, o.kompression.equals("BMPRLE"), o.vonOben);
        }
        if (f == Format.WBMP) {
            return ImageIoSchreiber.schreiben(a, "wbmp", o);
        }
        if (f == Format.TIFF) {
            return TiffSchreiber.schreiben(a, o);
        }
        if (f == Format.PBMF || f == Format.PGMF || f == Format.PPMF || f == Format.PNMF) {
            return NetpbmSchreiber.schreiben(a, o.kompression.equals("ASCII"));
        }
        if (f == Format.TGAF) {
            return TgaSchreiber.schreiben(a, o.kompression.equals("TARGARLE"));
        }
        if (f == Format.RASF) {
            return RasSchreiber.schreiben(a, o.kompression.equals("SUNRLE"));
        }
        throw new IOException("Format " + f + " schreibt ORDX nicht");
    }
}
