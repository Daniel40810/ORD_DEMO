package com.dan.orddemo.generator.format;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;

/**
 * Formate, die Java 8 nicht schreibt und der Generator selbst erzeugt:
 * TIFF (unkomprimiert, PackBits, Graustufen), Netpbm (PBM, PGM, PPM, PNM),
 * Truevision TGA (roh, RLE) und Sun Raster (roh, RLE).
 */
final class RohSchreiber {

    static final String KENNUNG = "Kuestenarchiv ORD_DEMO";

    private RohSchreiber() {
    }

    // ------------------------------------------------------------------- TIFF

    private static final int TIFF_BREITE = 256;
    private static final int TIFF_HOEHE = 257;
    private static final int TIFF_BITS = 258;
    private static final int TIFF_KOMPRESSION = 259;
    private static final int TIFF_FARBMODELL = 262;
    private static final int TIFF_BESCHREIBUNG = 270;
    private static final int TIFF_STREIFEN_OFFSET = 273;
    private static final int TIFF_KANAELE = 277;
    private static final int TIFF_ZEILEN_JE_STREIFEN = 278;
    private static final int TIFF_STREIFEN_BYTES = 279;
    private static final int TIFF_X_AUFLOESUNG = 282;
    private static final int TIFF_Y_AUFLOESUNG = 283;
    private static final int TIFF_PLANAR = 284;
    private static final int TIFF_EINHEIT = 296;
    private static final int TIFF_SOFTWARE = 305;
    private static final int TIFF_DATUM = 306;

    /**
     * Baseline-TIFF, Little Endian ("II"), ein Streifen.
     *
     * @param grau     8-Bit-Graustufen statt 24-Bit-RGB
     * @param packbits Zeilenweise PackBits-Kompression (32773)
     */
    static byte[] tiff(BufferedImage bild, BildMetadaten m, boolean grau, boolean packbits) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int kanaele = grau ? 1 : 3;

        ByteArrayOutputStream pixel = new ByteArrayOutputStream(w * h * kanaele);
        byte[] zeile = new byte[w * kanaele];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                if (grau) {
                    zeile[x] = (byte) helligkeit(rgb);
                } else {
                    zeile[3 * x] = (byte) (rgb >> 16);
                    zeile[3 * x + 1] = (byte) (rgb >> 8);
                    zeile[3 * x + 2] = (byte) rgb;
                }
            }
            byte[] z = packbits ? packBits(zeile) : zeile;
            pixel.write(z, 0, z.length);
        }
        byte[] daten = pixel.toByteArray();

        Ifd ifd = new Ifd()
            .lang(TIFF_BREITE, w)
            .lang(TIFF_HOEHE, h)
            .kurz(TIFF_KOMPRESSION, packbits ? 32773 : 1)
            .kurz(TIFF_FARBMODELL, grau ? 1 : 2)
            .ascii(TIFF_BESCHREIBUNG, Exif.ascii(m.getTitel()))
            .lang(TIFF_STREIFEN_OFFSET, 0)
            .kurz(TIFF_KANAELE, kanaele)
            .lang(TIFF_ZEILEN_JE_STREIFEN, h)
            .lang(TIFF_STREIFEN_BYTES, daten.length)
            .rational(TIFF_X_AUFLOESUNG, 72, 1)
            .rational(TIFF_Y_AUFLOESUNG, 72, 1)
            .kurz(TIFF_PLANAR, 1)
            .kurz(TIFF_EINHEIT, 2)
            .ascii(TIFF_SOFTWARE, Exif.SOFTWARE)
            .ascii(TIFF_DATUM, m.getAufnahmeExif());
        if (grau) {
            ifd.kurz(TIFF_BITS, 8);
        } else {
            ifd.kurz(TIFF_BITS, 8, 8, 8);
        }

        long offIfd = 8;
        long offDaten = offIfd + ifd.gesamtGroesse();
        ifd.setzeLang(TIFF_STREIFEN_OFFSET, offDaten);

        Puffer p = new Puffer(false, (int) offDaten + daten.length);
        p.ascii("II").u16(42).u32(offIfd);
        ifd.schreibe(p, offIfd, 0, false);
        p.bytes(daten);
        return p.toByteArray();
    }

    /** PackBits nach TIFF 6.0 / Apple: Laufwerte und Literalbloecke je hoechstens 128. */
    static byte[] packBits(byte[] ein) {
        ByteArrayOutputStream aus = new ByteArrayOutputStream(ein.length + ein.length / 64 + 2);
        int i = 0;
        int n = ein.length;
        while (i < n) {
            int lauf = 1;
            while (i + lauf < n && lauf < 128 && ein[i + lauf] == ein[i]) {
                lauf++;
            }
            if (lauf >= 2) {
                aus.write(1 - lauf);          // -(lauf-1)
                aus.write(ein[i]);
                i += lauf;
            } else {
                int start = i;
                int literal = 0;
                while (i < n && literal < 128) {
                    if (i + 1 < n && ein[i] == ein[i + 1]) {
                        break;
                    }
                    i++;
                    literal++;
                }
                aus.write(literal - 1);
                aus.write(ein, start, literal);
            }
        }
        return aus.toByteArray();
    }

    // ----------------------------------------------------------------- Netpbm

    /** P4: 1 Bit je Pixel, 1 = schwarz; Graustufen per geordnetem Dithering (Bayer 8x8). */
    static byte[] pbm(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        Puffer p = new Puffer(true, w * h / 8 + 64);
        p.ascii("P4\n# " + KENNUNG + "\n" + w + " " + h + "\n");
        int zeilenBytes = (w + 7) / 8;
        for (int y = 0; y < h; y++) {
            byte[] zeile = new byte[zeilenBytes];
            for (int x = 0; x < w; x++) {
                if (pbmSchwarz(bild.getRGB(x, y), x, y)) {
                    zeile[x >> 3] |= (byte) (0x80 >>> (x & 7));
                }
            }
            p.bytes(zeile);
        }
        return p.toByteArray();
    }

    /** Ein Pixel wird im PBM schwarz (Bit 1): geordnetes Dithering mit Bayer 8x8. */
    static boolean pbmSchwarz(int rgb, int x, int y) {
        int schwelle = (BAYER[y & 7][x & 7] * 255 + 128) / 64;
        return helligkeit(rgb) < schwelle;
    }

    /** P5: 8-Bit-Graustufen. */
    static byte[] pgm(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        Puffer p = new Puffer(true, w * h + 64);
        p.ascii("P5\n# " + KENNUNG + "\n" + w + " " + h + "\n255\n");
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                p.u8(helligkeit(bild.getRGB(x, y)));
            }
        }
        return p.toByteArray();
    }

    /** P6: 24-Bit-RGB (auch fuer .pnm). */
    static byte[] ppm(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        Puffer p = new Puffer(true, w * h * 3 + 64);
        p.ascii("P6\n# " + KENNUNG + "\n" + w + " " + h + "\n255\n");
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                p.u8(rgb >> 16).u8(rgb >> 8).u8(rgb);
            }
        }
        return p.toByteArray();
    }

    private static final int[][] BAYER = {
        {0, 32, 8, 40, 2, 34, 10, 42},
        {48, 16, 56, 24, 50, 18, 58, 26},
        {12, 44, 4, 36, 14, 46, 6, 38},
        {60, 28, 52, 20, 62, 30, 54, 22},
        {3, 35, 11, 43, 1, 33, 9, 41},
        {51, 19, 59, 27, 49, 17, 57, 25},
        {15, 47, 7, 39, 13, 45, 5, 37},
        {63, 31, 55, 23, 61, 29, 53, 21}
    };

    // -------------------------------------------------------------------- TGA

    /** Truevision TGA 2.0, 24 Bit, Ursprung oben links; Typ 2 (roh) oder 10 (RLE). */
    static byte[] tga(BufferedImage bild, boolean rle) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        byte[] id = KENNUNG.getBytes(Puffer.ASCII);
        Puffer p = new Puffer(false, w * h * 3 + 64);
        p.u8(id.length)          // Laenge Bildkennung
         .u8(0)                  // keine Farbtabelle
         .u8(rle ? 10 : 2)       // Bildtyp
         .u16(0).u16(0).u8(0)    // Farbtabelle: Start, Laenge, Tiefe
         .u16(0).u16(0)          // Ursprung x, y
         .u16(w).u16(h)
         .u8(24)                 // Bits je Pixel
         .u8(0x20)               // Bit 5: Ursprung oben
         .bytes(id);

        byte[] zeile = new byte[w * 3];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                zeile[3 * x] = (byte) rgb;            // B
                zeile[3 * x + 1] = (byte) (rgb >> 8); // G
                zeile[3 * x + 2] = (byte) (rgb >> 16);// R
            }
            if (rle) {
                tgaRleZeile(p, zeile, w);
            } else {
                p.bytes(zeile);
            }
        }
        // TGA-2.0-Fuss: keine Erweiterungen, Signatur
        p.u32(0).u32(0).ascii("TRUEVISION-XFILE.").u8(0);
        return p.toByteArray();
    }

    /** RLE-Pakete je Zeile, Pixel zu 3 Byte, hoechstens 128 Pixel je Paket. */
    private static void tgaRleZeile(Puffer p, byte[] z, int w) {
        int i = 0;
        while (i < w) {
            int lauf = 1;
            while (i + lauf < w && lauf < 128 && gleich(z, i, i + lauf)) {
                lauf++;
            }
            if (lauf >= 2) {
                p.u8(0x80 | (lauf - 1)).bytes(z, 3 * i, 3);
                i += lauf;
            } else {
                int start = i;
                int literal = 0;
                while (i < w && literal < 128) {
                    if (i + 1 < w && gleich(z, i, i + 1)) {
                        break;
                    }
                    i++;
                    literal++;
                }
                p.u8(literal - 1).bytes(z, 3 * start, 3 * literal);
            }
        }
    }

    private static boolean gleich(byte[] z, int a, int b) {
        return z[3 * a] == z[3 * b] && z[3 * a + 1] == z[3 * b + 1] && z[3 * a + 2] == z[3 * b + 2];
    }

    // ------------------------------------------------------------- Sun Raster

    /** Sun Raster, 24 Bit; Typ 1 (RT_STANDARD, Pixel als BGR) oder Typ 2 (RT_BYTE_ENCODED). */
    static byte[] sunRaster(BufferedImage bild, boolean rle) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int zeilenBytes = w * 3;
        int auffuellen = zeilenBytes & 1;        // Zeilen auf 16 Bit auffuellen
        ByteArrayOutputStream roh = new ByteArrayOutputStream((zeilenBytes + auffuellen) * h);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                roh.write(rgb);          // B
                roh.write(rgb >> 8);     // G
                roh.write(rgb >> 16);    // R
            }
            if (auffuellen == 1) {
                roh.write(0);
            }
        }
        byte[] daten = rle ? sunRle(roh.toByteArray()) : roh.toByteArray();

        Puffer p = new Puffer(true, daten.length + 32);
        p.u32(0x59A66A95L)       // Kennung
         .u32(w).u32(h).u32(24)
         .u32(daten.length)
         .u32(rle ? 2 : 1)       // Typ
         .u32(0).u32(0)          // keine Farbtabelle
         .bytes(daten);
        return p.toByteArray();
    }

    /** Sun-RLE: 0x80 n v = (n+1) mal v; 0x80 0x00 = ein einzelnes 0x80. */
    static byte[] sunRle(byte[] ein) {
        ByteArrayOutputStream aus = new ByteArrayOutputStream(ein.length);
        int i = 0;
        while (i < ein.length) {
            int v = ein[i] & 0xFF;
            int lauf = 1;
            while (i + lauf < ein.length && lauf < 256 && (ein[i + lauf] & 0xFF) == v) {
                lauf++;
            }
            if (lauf >= 3 || (v == 0x80 && lauf >= 2)) {
                aus.write(0x80);
                aus.write(lauf - 1);
                aus.write(v);
            } else if (v == 0x80) {
                aus.write(0x80);
                aus.write(0);
            } else {
                for (int k = 0; k < lauf; k++) {
                    aus.write(v);
                }
            }
            i += lauf;
        }
        return aus.toByteArray();
    }

    // ------------------------------------------------------------- allgemein

    /** Helligkeit nach ITU-R BT.601. */
    static int helligkeit(int rgb) {
        int r = (rgb >> 16) & 0xFF;
        int g = (rgb >> 8) & 0xFF;
        int b = rgb & 0xFF;
        return (r * 299 + g * 587 + b * 114 + 500) / 1000;
    }
}
