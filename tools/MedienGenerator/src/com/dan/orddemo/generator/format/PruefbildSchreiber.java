package com.dan.orddemo.generator.format;

import java.awt.image.BufferedImage;
import java.awt.image.IndexColorModel;
import java.awt.image.WritableRaster;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.zip.CRC32;
import java.util.zip.Deflater;

import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.plugins.bmp.BMPImageWriteParam;
import javax.imageio.stream.ImageOutputStream;

import com.dan.orddemo.generator.Pruefformat;

/**
 * Schreibt die Pruefbilder (Nachtrag 3b) und rechnet ihre Pixel-Pruefsumme
 * aus genau den Werten, die in der Datei stehen.
 *
 * ImageIO schreibt, was Java von Haus aus kann (JPEG, PNG mit Zeilensprung
 * und RGBA, GIF, BMP, WBMP). Was ImageIO nicht kann - PNG mit 16 Bit und mit
 * tRNS-Palette, TIFF, Netpbm als Text, TGA, Sun Raster mit Palette - schreibt
 * diese Klasse selbst. Wo ImageIO Farben waehlt (Palette, Bitmuster), wird
 * die Datei zur Kontrolle zurueckgelesen und mit der Erwartung verglichen.
 */
public final class PruefbildSchreiber {

    /** Daten, Pixel-Pruefsumme (null bei JPEG) und Sollwerte der Metadaten (Nachtrag 7a). */
    public static final class Pruefbild {
        public final byte[] daten;
        public final String pixelSha256;
        public final Metadatensoll metadaten;

        Pruefbild(byte[] daten, String pixelSha256) {
            this(daten, pixelSha256, new Metadatensoll());
        }

        Pruefbild(byte[] daten, String pixelSha256, Metadatensoll metadaten) {
            this.daten = daten;
            this.pixelSha256 = pixelSha256;
            this.metadaten = metadaten;
        }
    }

    private static final String KENNUNG = RohSchreiber.KENNUNG;

    private PruefbildSchreiber() {
    }

    public static Pruefbild kodiere(Pruefformat f, BufferedImage bild, BildMetadaten m) throws IOException {
        if ("7a".equals(f.getNachtrag())) {
            return Metadatenbilder.kodiere(f, bild, m);
        }
        Pruefbild p = kodiere3b(f, bild, m);
        return new Pruefbild(p.daten, p.pixelSha256, metadaten3b(f, m, bild.getWidth(), bild.getHeight()));
    }

    /**
     * Sollwerte der Metadaten (Nachtrag 7a) fuer die Pruefbilder aus 3b: nur
     * die TIFF tragen welche - das erste Verzeichnis ist bei Oracle das EXIF.
     * LZW (5), Deflate (8), 8,8,8,8, 16 und BlackIsZero (1) laesst Oracles
     * Schema nicht zu.
     */
    private static Metadatensoll metadaten3b(Pruefformat f, BildMetadaten m, int w, int h) {
        Metadatensoll s = new Metadatensoll();
        switch (f) {
            case TIFF_LZW:
                return s.dokumente("exif")
                        .feld("exif", "ImageWidth", Integer.toString(w))
                        .feld("exif", "ImageLength", Integer.toString(h))
                        .feld("exif", "BitsPerSample", "8,8,8")
                        .feld("exif", "PhotometricInterpretation", "RGB")
                        .feld("exif", "ImageDescription", "Pruefbild " + KENNUNG)
                        .feld("exif", "Software", Exif.SOFTWARE)
                        .ausgelassen("Compression");
            case TIFF_MEHRSEITIG:
                return s.dokumente("xmp", "exif").xmpFelder(m)
                        .feld("exif", "ImageWidth", Integer.toString(w))
                        .feld("exif", "PhotometricInterpretation", "RGB")
                        .feld("exif", "ImageDescription", "Pruefbild " + KENNUNG)
                        .feld("exif", "DateTimeOriginal", m.getAufnahmeIso())
                        .feld("exif", "PixelXDimension", Integer.toString(w))
                        .gpsFelder(m)
                        .ausgelassen("BitsPerSample", "Compression");
            case TIFF_16BIT_GRAU:
                return s.dokumente("exif")
                        .feld("exif", "ImageWidth", Integer.toString(w))
                        .feld("exif", "Compression", "uncompressed")
                        .feld("exif", "ImageDescription", "Pruefbild " + KENNUNG)
                        .feld("exif", "Software", Exif.SOFTWARE)
                        .ausgelassen("BitsPerSample", "PhotometricInterpretation");
            default:
                return s;
        }
    }

    private static Pruefbild kodiere3b(Pruefformat f, BufferedImage bild, BildMetadaten m) throws IOException {
        switch (f) {
            case JPEG_PROGRESSIV:  return new Pruefbild(jpeg(bild, true), null);
            case JPEG_GRAU:        return new Pruefbild(jpeg(grau(bild), false), null);
            case PNG_ZEILENSPRUNG: return pngZeilensprung(bild);
            case PNG_16BIT:        return png16(bild);
            case PNG_PALETTE:      return pngPalette(bild);
            case PNG_RGBA:         return pngRgba(bild);
            case GIF_TRANSPARENZ:  return gifTransparenz(bild);
            case BMP_PALETTE:      return bmpPalette(bild, false);
            case BMP_RLE8:         return bmpPalette(bild, true);
            case BMP_OBEN_UNTEN:   return bmpObenUnten(bild);
            case TIFF_LZW:         return tiffLzw(bild);
            case TIFF_MEHRSEITIG:  return tiffMehrseitig(bild, m);
            case TIFF_16BIT_GRAU:  return tiff16Grau(bild);
            case PBM_TEXT:         return pbmText(bild);
            case PGM_TEXT:         return pgmText(bild);
            case PPM_TEXT:         return ppmText(bild);
            case WBMP:             return wbmp(bild);
            case TGA_GRAU:         return tgaGrau(bild);
            case TGA_PALETTE_RLE:  return tgaPaletteRle(bild);
            case RAS_PALETTE:      return rasPalette(bild);
            default:
                throw new IOException("Pruefformat nicht unterstuetzt: " + f);
        }
    }

    // ------------------------------------------------------------- Palette

    /** 6x6x6-Farbwuerfel (216 Farben), Rest bis 256 schwarz. */
    private static final int[] WUERFEL = new int[256];

    static {
        for (int i = 0; i < 216; i++) {
            int r = (i / 36) * 51;
            int g = ((i / 6) % 6) * 51;
            int b = (i % 6) * 51;
            WUERFEL[i] = (r << 16) | (g << 8) | b;
        }
    }

    /** Index der naechsten Wuerfelfarbe. */
    private static int wuerfelIndex(int rgb) {
        int r = (((rgb >> 16) & 0xFF) * 5 + 127) / 255;
        int g = (((rgb >> 8) & 0xFF) * 5 + 127) / 255;
        int b = ((rgb & 0xFF) * 5 + 127) / 255;
        return r * 36 + g * 6 + b;
    }

    static int[] indizes(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] idx = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                idx[y * w + x] = wuerfelIndex(bild.getRGB(x, y));
            }
        }
        return idx;
    }

    static IndexColorModel wuerfelModell(int transparent) {
        byte[] r = new byte[256];
        byte[] g = new byte[256];
        byte[] b = new byte[256];
        for (int i = 0; i < 256; i++) {
            r[i] = (byte) (WUERFEL[i] >> 16);
            g[i] = (byte) (WUERFEL[i] >> 8);
            b[i] = (byte) WUERFEL[i];
        }
        return transparent < 0 ? new IndexColorModel(8, 256, r, g, b)
                               : new IndexColorModel(8, 256, r, g, b, transparent);
    }

    static BufferedImage palettenBild(int w, int h, int[] idx, IndexColorModel icm) {
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, icm);
        WritableRaster ra = b.getRaster();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                ra.setSample(x, y, 0, idx[y * w + x]);
            }
        }
        return b;
    }

    static int[] argbAusPalette(int[] idx, int transparent) {
        int[] argb = new int[idx.length];
        for (int i = 0; i < idx.length; i++) {
            int a = idx[i] == transparent ? 0 : 0xFF;
            argb[i] = (a << 24) | WUERFEL[idx[i]];
        }
        return argb;
    }

    private static BufferedImage grau(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        BufferedImage g = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_GRAY);
        WritableRaster ra = g.getRaster();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                ra.setSample(x, y, 0, RohSchreiber.helligkeit(bild.getRGB(x, y)));
            }
        }
        return g;
    }

    static int[] argb(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] a = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                a[y * w + x] = 0xFF000000 | bild.getRGB(x, y);
            }
        }
        return a;
    }

    private static int[] grauArgb(BufferedImage bild) {
        int[] a = argb(bild);
        for (int i = 0; i < a.length; i++) {
            int g = RohSchreiber.helligkeit(a[i]);
            a[i] = 0xFF000000 | (g << 16) | (g << 8) | g;
        }
        return a;
    }

    /** Vergleicht zurueckgelesene Pixel mit der Erwartung; wirft bei Abweichung. */
    static void kontrolle(String was, int[] erwartet, int[] gelesen) throws IOException {
        if (erwartet.length != gelesen.length) {
            throw new IOException(was + ": Groesse weicht ab");
        }
        for (int i = 0; i < erwartet.length; i++) {
            if (erwartet[i] != gelesen[i]) {
                throw new IOException(String.format("%s: Pixel %d gelesen %08x, erwartet %08x",
                                                    was, i, gelesen[i], erwartet[i]));
            }
        }
    }

    // ----------------------------------------------------------------- ImageIO

    static byte[] imageIo(String format, BufferedImage bild, ImageWriteParam p, ImageWriter w)
            throws IOException {
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        ImageOutputStream ios = ImageIO.createImageOutputStream(bos);
        try {
            w.setOutput(ios);
            w.write(null, new IIOImage(bild, null, null), p);
        } finally {
            ios.close();
            w.dispose();
        }
        return bos.toByteArray();
    }

    static ImageWriter writer(String format) throws IOException {
        java.util.Iterator<ImageWriter> it = ImageIO.getImageWritersByFormatName(format);
        if (!it.hasNext()) {
            throw new IOException("Kein ImageIO-Schreiber fuer " + format);
        }
        return it.next();
    }

    static byte[] jpeg(BufferedImage bild, boolean progressiv) throws IOException {
        ImageWriter w = writer("jpeg");
        ImageWriteParam p = w.getDefaultWriteParam();
        p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
        p.setCompressionQuality(0.85f);
        if (progressiv) {
            p.setProgressiveMode(ImageWriteParam.MODE_DEFAULT);
        }
        return imageIo("jpeg", bild, p, w);
    }

    private static Pruefbild pngZeilensprung(BufferedImage bild) throws IOException {
        ImageWriter w = writer("png");
        ImageWriteParam p = w.getDefaultWriteParam();
        p.setProgressiveMode(ImageWriteParam.MODE_DEFAULT);
        byte[] d = imageIo("png", bild, p, w);
        if ((d[28] & 0xFF) != 1) {
            throw new IOException("PNG ohne Zeilensprung geschrieben");
        }
        return new Pruefbild(d, PixelSumme.sha256(argb(bild)));
    }

    private static Pruefbild pngRgba(BufferedImage bild) throws IOException {
        int w = bild.getWidth();
        int h = bild.getHeight();
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_INT_ARGB);
        int[] a = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int alpha = (x * 255 + (w - 1) / 2) / (w - 1);
                int v = (alpha << 24) | (bild.getRGB(x, y) & 0xFFFFFF);
                b.setRGB(x, y, v);
                a[y * w + x] = v;
            }
        }
        byte[] d = imageIo("png", b, null, writer("png"));
        if ((d[25] & 0xFF) != 6) {
            throw new IOException("PNG nicht als RGBA geschrieben");
        }
        return new Pruefbild(d, PixelSumme.sha256(a));
    }

    private static Pruefbild gifTransparenz(BufferedImage bild) throws IOException {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int transparent = 255;
        int[] idx = indizes(bild);
        for (int i = 0; i < 12 * w; i++) {
            idx[i] = transparent;           // die oberen 12 Zeilen durchsichtig
        }
        BufferedImage b = palettenBild(w, h, idx, wuerfelModell(transparent));
        ImageWriter wr = writer("gif");
        ImageWriteParam p = wr.getDefaultWriteParam();
        p.setProgressiveMode(ImageWriteParam.MODE_DISABLED);
        byte[] d = imageIo("gif", b, p, wr);
        int[] erwartet = argbAusPalette(idx, transparent);
        kontrolle("GIF", erwartet, PixelSumme.erstesBildGelesen(d, "gif"));
        return new Pruefbild(d, PixelSumme.sha256(erwartet));
    }

    private static Pruefbild bmpPalette(BufferedImage bild, boolean rle) throws IOException {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] idx = indizes(bild);
        BufferedImage b = palettenBild(w, h, idx, wuerfelModell(-1));
        ImageWriter wr = writer("bmp");
        BMPImageWriteParam p = (BMPImageWriteParam) wr.getDefaultWriteParam();
        if (rle) {
            p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
            p.setCompressionType("BI_RLE8");
        }
        byte[] d = imageIo("bmp", b, p, wr);
        if (Puffer.le32(d, 30) != (rle ? 1 : 0) || Puffer.le16(d, 28) != 8) {
            throw new IOException("BMP nicht wie erwartet geschrieben");
        }
        int[] erwartet = argbAusPalette(idx, -1);
        kontrolle("BMP", erwartet, PixelSumme.erstesBildGelesen(d, "bmp"));
        return new Pruefbild(d, PixelSumme.sha256(erwartet));
    }

    private static Pruefbild bmpObenUnten(BufferedImage bild) throws IOException {
        ImageWriter wr = writer("bmp");
        BMPImageWriteParam p = (BMPImageWriteParam) wr.getDefaultWriteParam();
        p.setTopDown(true);
        byte[] d = imageIo("bmp", bild, p, wr);
        if (Puffer.le32(d, 22) >= 0 || Puffer.le16(d, 28) != 24) {
            throw new IOException("BMP nicht von oben nach unten geschrieben");
        }
        return new Pruefbild(d, PixelSumme.sha256(argb(bild)));
    }

    private static Pruefbild wbmp(BufferedImage bild) throws IOException {
        int w = bild.getWidth();
        int h = bild.getHeight();
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY);
        int[] a = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                boolean weiss = RohSchreiber.helligkeit(bild.getRGB(x, y)) >= 128;
                b.getRaster().setSample(x, y, 0, weiss ? 1 : 0);
                a[y * w + x] = weiss ? 0xFFFFFFFF : 0xFF000000;
            }
        }
        byte[] d = imageIo("wbmp", b, null, writer("wbmp"));
        // WBMP: 1 = weiss; Kopf 0, 0, Breite, Hoehe (je ein Byte bei < 128)
        int zeile = (w + 7) / 8;
        if (d.length != 4 + zeile * h) {
            throw new IOException("WBMP unerwartet lang: " + d.length);
        }
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int bit = (d[4 + y * zeile + (x >> 3)] >> (7 - (x & 7))) & 1;
                if ((bit == 1) != (a[y * w + x] == 0xFFFFFFFF)) {
                    throw new IOException("WBMP: Bit bei " + x + "," + y + " passt nicht");
                }
            }
        }
        return new Pruefbild(d, PixelSumme.sha256(a));
    }

    // --------------------------------------------------------------- PNG selbst

    private static final byte[] PNG_SIGNATUR = {(byte) 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A};

    static void pngBlock(Puffer out, String typ, byte[] daten) {
        byte[] t = typ.getBytes(Puffer.ASCII);
        CRC32 crc = new CRC32();
        crc.update(t);
        crc.update(daten);
        out.u32(daten.length).bytes(t).bytes(daten).u32(crc.getValue());
    }

    /**
     * PNG aus fertigen Zeilen (ohne Filterbyte). Filter je Zeile im Wechsel
     * 0 bis 4, damit ein Leser alle fuenf Filter rueckrechnen muss; IDAT in
     * Bloecken zu 8 KB.
     */
    private static byte[] png(int w, int h, int tiefe, int farbtyp, byte[][] zeilen, byte[] plte, byte[] trns,
                              int bpp) {
        return png(w, h, tiefe, farbtyp, zeilen, plte, trns, bpp, null);
    }

    /** Wie oben; zusatz: Bloecke (Typ, Daten) vor dem ersten IDAT (Nachtrag 7a: eXIf, iTXt). */
    static byte[] png(int w, int h, int tiefe, int farbtyp, byte[][] zeilen, byte[] plte, byte[] trns,
                      int bpp, List<Object[]> zusatz) {
        ByteArrayOutputStream roh = new ByteArrayOutputStream();
        byte[] vorher = new byte[zeilen[0].length];
        for (int y = 0; y < h; y++) {
            int filter = y % 5;
            roh.write(filter);
            byte[] z = zeilen[y];
            byte[] f = new byte[z.length];
            for (int i = 0; i < z.length; i++) {
                int links = i >= bpp ? z[i - bpp] & 0xFF : 0;
                int oben = vorher[i] & 0xFF;
                int obenLinks = i >= bpp ? vorher[i - bpp] & 0xFF : 0;
                int v = z[i] & 0xFF;
                switch (filter) {
                    case 1: v -= links; break;
                    case 2: v -= oben; break;
                    case 3: v -= (links + oben) >> 1; break;
                    case 4: v -= paeth(links, oben, obenLinks); break;
                    default: break;
                }
                f[i] = (byte) v;
            }
            roh.write(f, 0, f.length);
            vorher = z;
        }
        byte[] gepackt = zlib(roh.toByteArray());

        Puffer out = new Puffer(true, gepackt.length + 1024);
        out.bytes(PNG_SIGNATUR);
        Puffer ihdr = new Puffer(true, 13);
        ihdr.u32(w).u32(h).u8(tiefe).u8(farbtyp).u8(0).u8(0).u8(0);
        pngBlock(out, "IHDR", ihdr.toByteArray());
        if (plte != null) {
            pngBlock(out, "PLTE", plte);
        }
        if (trns != null) {
            pngBlock(out, "tRNS", trns);
        }
        if (zusatz != null) {
            for (Object[] z : zusatz) {
                pngBlock(out, (String) z[0], (byte[]) z[1]);
            }
        }
        for (int p = 0; p < gepackt.length; p += 8192) {
            int n = Math.min(8192, gepackt.length - p);
            byte[] teil = new byte[n];
            System.arraycopy(gepackt, p, teil, 0, n);
            pngBlock(out, "IDAT", teil);
        }
        pngBlock(out, "IEND", new byte[0]);
        return out.toByteArray();
    }

    private static int paeth(int a, int b, int c) {
        int p = a + b - c;
        int pa = Math.abs(p - a);
        int pb = Math.abs(p - b);
        int pc = Math.abs(p - c);
        if (pa <= pb && pa <= pc) {
            return a;
        }
        return pb <= pc ? b : c;
    }

    static byte[] zlib(byte[] daten) {
        Deflater d = new Deflater(Deflater.DEFAULT_COMPRESSION);
        try {
            d.setInput(daten);
            d.finish();
            ByteArrayOutputStream out = new ByteArrayOutputStream(daten.length / 2 + 64);
            byte[] b = new byte[16384];
            while (!d.finished()) {
                int n = d.deflate(b);
                out.write(b, 0, n);
            }
            return out.toByteArray();
        } finally {
            d.end();
        }
    }

    /** 16 Bit je Kanal; das untere Byte ist ein Muster, damit nur die oberen 8 Bit zaehlen. */
    private static Pruefbild png16(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        byte[][] zeilen = new byte[h][w * 6];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                for (int k = 0; k < 3; k++) {
                    int v = (rgb >> (16 - 8 * k)) & 0xFF;
                    zeilen[y][6 * x + 2 * k] = (byte) v;
                    zeilen[y][6 * x + 2 * k + 1] = (byte) (x * 31 + y * 17 + k * 7);
                }
            }
        }
        byte[] d = png(w, h, 16, 2, zeilen, null, null, 6);
        return new Pruefbild(d, PixelSumme.sha256(argb(bild)));
    }

    /** Palette (Farbwuerfel, 216 Eintraege); tRNS nur fuer die ersten 108 mit 0, 160 und 255. */
    private static Pruefbild pngPalette(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] idx = indizes(bild);
        byte[] plte = new byte[216 * 3];
        for (int i = 0; i < 216; i++) {
            plte[3 * i] = (byte) (WUERFEL[i] >> 16);
            plte[3 * i + 1] = (byte) (WUERFEL[i] >> 8);
            plte[3 * i + 2] = (byte) WUERFEL[i];
        }
        byte[] trns = new byte[108];
        int[] alpha = new int[256];
        for (int i = 0; i < 256; i++) {
            alpha[i] = 255;
        }
        for (int i = 0; i < trns.length; i++) {
            alpha[i] = i % 3 == 0 ? 0 : i % 3 == 1 ? 160 : 255;
            trns[i] = (byte) alpha[i];
        }
        byte[][] zeilen = new byte[h][w];
        int[] erwartet = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int i = idx[y * w + x];
                zeilen[y][x] = (byte) i;
                erwartet[y * w + x] = (alpha[i] << 24) | WUERFEL[i];
            }
        }
        byte[] d = png(w, h, 8, 3, zeilen, plte, trns, 1);
        return new Pruefbild(d, PixelSumme.sha256(erwartet));
    }

    // -------------------------------------------------------------------- TIFF

    private static final int T_BREITE = 256;
    private static final int T_HOEHE = 257;
    private static final int T_BITS = 258;
    private static final int T_KOMPRESSION = 259;
    private static final int T_FARBMODELL = 262;
    private static final int T_BESCHREIBUNG = 270;
    private static final int T_STREIFEN = 273;
    private static final int T_KANAELE = 277;
    private static final int T_ZEILEN = 278;
    private static final int T_STREIFEN_BYTES = 279;
    private static final int T_PLANAR = 284;
    private static final int T_SOFTWARE = 305;
    private static final int T_PRAEDIKTOR = 317;
    private static final int T_FARBTABELLE = 320;
    private static final int T_ZUSATZKANAL = 338;
    private static final int T_XMP = 700;
    private static final int T_EXIF = 34665;
    private static final int T_GPS = 34853;

    /** Eine TIFF-Seite: Verzeichnis, Unterverzeichnisse (EXIF, GPS) und Streifen. */
    static final class Seite {
        final Ifd ifd;
        final List<byte[]> streifen = new ArrayList<byte[]>();
        Ifd exif;
        Ifd gps;

        Seite(Ifd ifd) {
            this.ifd = ifd;
        }
    }

    /** Neue Seite mit Grundangaben; Streifen-Zeiger werden beim Layout gesetzt. */
    static Seite seite(int w, int h, int[] bits, int kompression, int farbmodell, int zeilen,
                               List<byte[]> streifen) {
        Ifd ifd = new Ifd()
            .lang(T_BREITE, w)
            .lang(T_HOEHE, h)
            .kurz(T_BITS, bits)
            .kurz(T_KOMPRESSION, kompression)
            .kurz(T_FARBMODELL, farbmodell)
            .ascii(T_BESCHREIBUNG, "Pruefbild " + KENNUNG)
            .lang(T_STREIFEN, new long[streifen.size()])
            .kurz(T_KANAELE, bits.length)
            .lang(T_ZEILEN, zeilen)
            .kurz(T_PLANAR, 1)
            .ascii(T_SOFTWARE, Exif.SOFTWARE);
        long[] laengen = new long[streifen.size()];
        for (int i = 0; i < laengen.length; i++) {
            laengen[i] = streifen.get(i).length;
        }
        ifd.lang(T_STREIFEN_BYTES, laengen);
        Seite s = new Seite(ifd);
        s.streifen.addAll(streifen);
        return s;
    }

    /** Setzt die Zeiger und schreibt alle Seiten als verkettete Verzeichnisse. */
    static byte[] tiff(boolean bigEndian, List<Seite> seiten) {
        long pos = 8;
        long[] ifdOff = new long[seiten.size()];
        for (int i = 0; i < seiten.size(); i++) {
            Seite s = seiten.get(i);
            ifdOff[i] = pos;
            pos += s.ifd.gesamtGroesse();
            if (s.exif != null) {
                s.ifd.setzeLang(T_EXIF, pos);
                pos += s.exif.gesamtGroesse();
            }
            if (s.gps != null) {
                s.ifd.setzeLang(T_GPS, pos);
                pos += s.gps.gesamtGroesse();
            }
            long[] off = new long[s.streifen.size()];
            for (int k = 0; k < off.length; k++) {
                off[k] = pos;
                int n = s.streifen.get(k).length;
                pos += n + (n & 1);
            }
            s.ifd.setzeLang(T_STREIFEN, off);
        }
        Puffer p = new Puffer(bigEndian, (int) pos);
        p.ascii(bigEndian ? "MM" : "II").u16(42).u32(8);
        for (int i = 0; i < seiten.size(); i++) {
            Seite s = seiten.get(i);
            long naechstes = i + 1 < seiten.size() ? ifdOff[i + 1] : 0;
            s.ifd.schreibe(p, ifdOff[i], naechstes, bigEndian);
            if (s.exif != null) {
                s.exif.schreibe(p, p.groesse(), 0, bigEndian);
            }
            if (s.gps != null) {
                s.gps.schreibe(p, p.groesse(), 0, bigEndian);
            }
            for (byte[] st : s.streifen) {
                p.bytes(st);
                if ((st.length & 1) == 1) {
                    p.u8(0);
                }
            }
        }
        return p.toByteArray();
    }

    /** RGB, LZW mit horizontalem Praediktor, Streifen zu 16 Zeilen. */
    private static Pruefbild tiffLzw(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int zps = 16;
        List<byte[]> streifen = new ArrayList<byte[]>();
        for (int y0 = 0; y0 < h; y0 += zps) {
            int n = Math.min(zps, h - y0);
            byte[] roh = new byte[n * w * 3];
            for (int y = 0; y < n; y++) {
                int basis = y * w * 3;
                for (int x = 0; x < w; x++) {
                    int rgb = bild.getRGB(x, y0 + y);
                    roh[basis + 3 * x] = (byte) (rgb >> 16);
                    roh[basis + 3 * x + 1] = (byte) (rgb >> 8);
                    roh[basis + 3 * x + 2] = (byte) rgb;
                }
                for (int i = w * 3 - 1; i >= 3; i--) {       // Praediktor 2: Differenz zum linken Nachbarn
                    roh[basis + i] = (byte) (roh[basis + i] - roh[basis + i - 3]);
                }
            }
            streifen.add(lzw(roh));
        }
        Seite s = seite(w, h, new int[] {8, 8, 8}, 5, 2, zps, streifen);
        s.ifd.kurz(T_PRAEDIKTOR, 2);
        List<Seite> seiten = new ArrayList<Seite>();
        seiten.add(s);
        return new Pruefbild(tiff(false, seiten), PixelSumme.sha256(argb(bild)));
    }

    /**
     * Zwei Seiten, Big-Endian: Seite 1 RGBA (Alpha von oben nach unten
     * abnehmend), Deflate, mit EXIF-, GPS-Verzeichnis und XMP; Seite 2 halb so
     * gross mit 4-Bit-Palette und PackBits. Die Pixel-Pruefsumme gilt Seite 1.
     */
    private static Pruefbild tiffMehrseitig(BufferedImage bild, BildMetadaten m) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        byte[] roh = new byte[w * h * 4];
        int[] erwartet = new int[w * h];
        for (int y = 0; y < h; y++) {
            int alpha = 255 - (y * 255 + (h - 1) / 2) / (h - 1);
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                int i = (y * w + x) * 4;
                roh[i] = (byte) (rgb >> 16);
                roh[i + 1] = (byte) (rgb >> 8);
                roh[i + 2] = (byte) rgb;
                roh[i + 3] = (byte) alpha;
                erwartet[y * w + x] = (alpha << 24) | (rgb & 0xFFFFFF);
            }
        }
        List<byte[]> st1 = new ArrayList<byte[]>();
        st1.add(zlib(roh));
        Seite s1 = seite(w, h, new int[] {8, 8, 8, 8}, 8, 2, h, st1);
        s1.ifd.kurz(T_ZUSATZKANAL, 2)                        // nicht vormultipliziertes Alpha
              .bytes(T_XMP, Ifd.BYTE, Xmp.paket(m).getBytes(Puffer.UTF8))
              .lang(T_EXIF, 0)
              .lang(T_GPS, 0);
        s1.exif = new Ifd()
            .bytes(36864, Ifd.UNDEFINED, "0232".getBytes(Puffer.ASCII))
            .ascii(36867, m.getAufnahmeExif())
            .lang(40962, w)
            .lang(40963, h);
        s1.gps = new Ifd()
            .bytes(0, Ifd.BYTE, new byte[] {2, 3, 0, 0})
            .ascii(1, m.getBreite() >= 0 ? "N" : "S")
            .rational(2, Exif.gradMinSek(Math.abs(m.getBreite())))
            .ascii(3, m.getLaenge() >= 0 ? "E" : "W")
            .rational(4, Exif.gradMinSek(Math.abs(m.getLaenge())))
            .ascii(18, "WGS-84");

        // Seite 2: halbe Groesse, 16 Farben (Blautoene nach Helligkeit), PackBits je Zeile
        int w2 = w / 2;
        int h2 = h / 2;
        int zeile = (w2 * 4 + 7) / 8;
        ByteArrayOutputStream d2 = new ByteArrayOutputStream();
        for (int y = 0; y < h2; y++) {
            byte[] z = new byte[zeile];
            for (int x = 0; x < w2; x++) {
                int i = RohSchreiber.helligkeit(bild.getRGB(2 * x, 2 * y)) >> 4;
                z[x >> 1] |= (byte) ((x & 1) == 0 ? i << 4 : i);
            }
            byte[] p = RohSchreiber.packBits(z);
            d2.write(p, 0, p.length);
        }
        List<byte[]> st2 = new ArrayList<byte[]>();
        st2.add(d2.toByteArray());
        Seite s2 = seite(w2, h2, new int[] {4}, 32773, 3, h2, st2);
        int[] tabelle = new int[48];
        for (int i = 0; i < 16; i++) {
            tabelle[i] = (i * 12) * 257;                   // Rot
            tabelle[16 + i] = (i * 14) * 257;              // Gruen
            tabelle[32 + i] = Math.min(255, 60 + i * 13) * 257;   // Blau
        }
        s2.ifd.kurz(T_FARBTABELLE, tabelle);

        List<Seite> seiten = new ArrayList<Seite>();
        seiten.add(s1);
        seiten.add(s2);
        return new Pruefbild(tiff(true, seiten), PixelSumme.sha256(erwartet));
    }

    /** 16-Bit-Graustufen, Little-Endian; unteres Byte als Muster. */
    private static Pruefbild tiff16Grau(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        byte[] roh = new byte[w * h * 2];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int g = RohSchreiber.helligkeit(bild.getRGB(x, y));
                int i = (y * w + x) * 2;
                roh[i] = (byte) (x * 13 + y * 7);           // niederwertiges Byte zuerst (II)
                roh[i + 1] = (byte) g;
            }
        }
        List<byte[]> st = new ArrayList<byte[]>();
        st.add(roh);
        List<Seite> seiten = new ArrayList<Seite>();
        seiten.add(seite(w, h, new int[] {16}, 1, 1, h, st));
        return new Pruefbild(tiff(false, seiten), PixelSumme.sha256(grauArgb(bild)));
    }

    /**
     * LZW nach TIFF 6.0: Codes ab 9 Bit, hoechstwertiges Bit zuerst, ClearCode
     * am Anfang, EndOfInformation am Ende. Die Codebreite waechst wie bei
     * libtiff, sobald der naechste freie Code 512, 1024 bzw. 2048 erreicht;
     * der Leser liegt einen Eintrag zurueck und wechselt dadurch bei 511,
     * 1023 und 2047 ("early change"). Bei 4094 Eintraegen folgt ClearCode.
     */
    static byte[] lzw(byte[] ein) {
        LzwBits out = new LzwBits();
        Map<Integer, Integer> tabelle = new HashMap<Integer, Integer>();
        int breite = 9;
        int naechster = 258;
        out.schreibe(256, breite);
        if (ein.length == 0) {
            out.schreibe(257, breite);
            return out.fertig();
        }
        int w = ein[0] & 0xFF;
        for (int i = 1; i < ein.length; i++) {
            int k = ein[i] & 0xFF;
            Integer code = tabelle.get((w << 8) | k);
            if (code != null) {
                w = code;
                continue;
            }
            out.schreibe(w, breite);
            tabelle.put((w << 8) | k, naechster++);
            if (naechster == 4094) {
                out.schreibe(256, breite);
                tabelle.clear();
                naechster = 258;
                breite = 9;
            } else if (naechster > (1 << breite) - 1) {
                breite++;
            }
            w = k;
        }
        out.schreibe(w, breite);
        naechster++;                    // der Leser legt auch fuer den letzten Code einen Eintrag an
        if (naechster == 4094) {
            out.schreibe(256, breite);
            breite = 9;
        } else if (naechster > (1 << breite) - 1) {
            breite++;
        }
        out.schreibe(257, breite);
        return out.fertig();
    }

    private static final class LzwBits {
        private final ByteArrayOutputStream out = new ByteArrayOutputStream();
        private long puffer;
        private int bits;

        void schreibe(int code, int breite) {
            puffer = (puffer << breite) | code;
            bits += breite;
            while (bits >= 8) {
                out.write((int) (puffer >> (bits - 8)) & 0xFF);
                bits -= 8;
            }
        }

        byte[] fertig() {
            if (bits > 0) {
                out.write((int) (puffer << (8 - bits)) & 0xFF);
                bits = 0;
            }
            return out.toByteArray();
        }
    }

    // ------------------------------------------------------------ Netpbm Text

    private static Pruefbild pbmText(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        StringBuilder sb = new StringBuilder("P1\n# " + KENNUNG + " - Pruefbild\n" + w + " " + h + "\n");
        int[] a = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                boolean schwarz = RohSchreiber.pbmSchwarz(bild.getRGB(x, y), x, y);
                sb.append(schwarz ? '1' : '0');          // ohne Trenner: in P1 erlaubt
                if (x % 32 == 31 || x == w - 1) {
                    sb.append('\n');
                }
                a[y * w + x] = schwarz ? 0xFF000000 : 0xFFFFFFFF;
            }
        }
        return new Pruefbild(sb.toString().getBytes(Puffer.ASCII), PixelSumme.sha256(a));
    }

    private static Pruefbild pgmText(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int max = 15;
        StringBuilder sb = new StringBuilder("P2\n# " + KENNUNG + " - Pruefbild\n" + w + " " + h + "\n" + max + "\n");
        int[] a = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int v = (RohSchreiber.helligkeit(bild.getRGB(x, y)) * max + 127) / 255;
                sb.append(v).append(x % 16 == 15 || x == w - 1 ? '\n' : ' ');
                int g = (v * 255 + max / 2) / max;
                a[y * w + x] = 0xFF000000 | (g << 16) | (g << 8) | g;
            }
        }
        return new Pruefbild(sb.toString().getBytes(Puffer.ASCII), PixelSumme.sha256(a));
    }

    private static Pruefbild ppmText(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        StringBuilder sb = new StringBuilder("P3\n# " + KENNUNG + " - Pruefbild\n" + w + " " + h + "\n255\n");
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                sb.append((rgb >> 16) & 0xFF).append(' ').append((rgb >> 8) & 0xFF).append(' ')
                  .append(rgb & 0xFF).append(x % 5 == 4 || x == w - 1 ? '\n' : ' ');
            }
        }
        return new Pruefbild(sb.toString().getBytes(Puffer.ASCII), PixelSumme.sha256(argb(bild)));
    }

    // --------------------------------------------------------------------- TGA

    /** Typ 3, 8-Bit-Graustufen, Ursprung unten links, ohne Fusszeile. */
    private static Pruefbild tgaGrau(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        Puffer p = new Puffer(false, w * h + 32);
        p.u8(0).u8(0).u8(3).u16(0).u16(0).u8(0).u16(0).u16(0).u16(w).u16(h).u8(8).u8(0x00);
        for (int y = h - 1; y >= 0; y--) {
            for (int x = 0; x < w; x++) {
                p.u8(RohSchreiber.helligkeit(bild.getRGB(x, y)));
            }
        }
        return new Pruefbild(p.toByteArray(), PixelSumme.sha256(grauArgb(bild)));
    }

    /** Typ 9: Farbtabelle (Wuerfel, 216 Eintraege BGR), RLE je Zeile, Ursprung oben links, TGA 2.0. */
    private static Pruefbild tgaPaletteRle(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] idx = indizes(bild);
        byte[] id = KENNUNG.getBytes(Puffer.ASCII);
        Puffer p = new Puffer(false, w * h + 1024);
        p.u8(id.length).u8(1).u8(9).u16(0).u16(216).u8(24).u16(0).u16(0).u16(w).u16(h).u8(8).u8(0x20)
         .bytes(id);
        for (int i = 0; i < 216; i++) {
            p.u8(WUERFEL[i]).u8(WUERFEL[i] >> 8).u8(WUERFEL[i] >> 16);
        }
        for (int y = 0; y < h; y++) {
            int x = 0;
            while (x < w) {
                int v = idx[y * w + x];
                int lauf = 1;
                while (x + lauf < w && lauf < 128 && idx[y * w + x + lauf] == v) {
                    lauf++;
                }
                if (lauf >= 2) {
                    p.u8(0x80 | (lauf - 1)).u8(v);
                    x += lauf;
                } else {
                    int start = x;
                    int n = 0;
                    while (x < w && n < 128 && !(x + 1 < w && idx[y * w + x] == idx[y * w + x + 1])) {
                        x++;
                        n++;
                    }
                    p.u8(n - 1);
                    for (int k = start; k < start + n; k++) {
                        p.u8(idx[y * w + k]);
                    }
                }
            }
        }
        p.u32(0).u32(0).ascii("TRUEVISION-XFILE.").u8(0);
        return new Pruefbild(p.toByteArray(), PixelSumme.sha256(argbAusPalette(idx, -1)));
    }

    // -------------------------------------------------------------- Sun Raster

    /** 8 Bit mit RGB-Farbtabelle (256 Eintraege), Zeilen auf 16 Bit aufgefuellt. */
    private static Pruefbild rasPalette(BufferedImage bild) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] idx = indizes(bild);
        int zeile = ((w * 8 + 15) / 16) * 2;
        Puffer p = new Puffer(true, zeile * h + 32 + 768);
        p.u32(0x59A66A95L).u32(w).u32(h).u32(8).u32((long) zeile * h).u32(1).u32(1).u32(768);
        for (int k = 0; k < 3; k++) {
            for (int i = 0; i < 256; i++) {
                p.u8(WUERFEL[i] >> (16 - 8 * k));
            }
        }
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < zeile; x++) {
                p.u8(x < w ? idx[y * w + x] : 0);
            }
        }
        return new Pruefbild(p.toByteArray(), PixelSumme.sha256(argbAusPalette(idx, -1)));
    }
}
