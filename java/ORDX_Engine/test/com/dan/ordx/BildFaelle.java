package com.dan.ordx;

import com.dan.ordx.quelle.ByteQuelle;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Arrays;
import java.util.zip.CRC32;
import javax.imageio.ImageIO;

/**
 * Grenzfaelle der Bildleser (Stufe 3b), die weder das Archiv noch die
 * Pruefbilder abdecken: Strukturfehler, Endmarken, abgeschnittene Daten,
 * Hinweise. Die Bilder entstehen hier im Speicher.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 */
public final class BildFaelle {

    private static int ok;
    private static int fehler;

    public static void main(String[] args) throws IOException {
        BufferedImage bild = new BufferedImage(40, 30, BufferedImage.TYPE_INT_RGB);
        for (int y = 0; y < 30; y++) {
            for (int x = 0; x < 40; x++) {
                bild.setRGB(x, y, (x * 6) << 16 | (y * 8) << 8 | (x * y) & 0xFF);
            }
        }
        byte[] png = imageIo(bild, "png");
        byte[] jpg = imageIo(bild, "jpeg");
        byte[] gif = imageIo(bild, "gif");
        byte[] bmp = imageIo(bild, "bmp");

        // ------------------------------------------------------------- PNG
        fall("PNG gueltig", png, "a.png", "struktur", "OK", null, "breite=40", "hoehe=30", "kompression=DEFLATE");
        byte[] p = png.clone();
        p[20] ^= 1;
        fall("PNG: CRC im IHDR falsch", p, "a.png", "struktur", "FEHLER", "ORDX-0203");
        fall("PNG ohne IEND", Arrays.copyOf(png, png.length - 12), "a.png", "struktur", "FEHLER", "ORDX-0202");
        fall("PNG mit Daten nach IEND", cat(png, txt("Rest")), "a.png", "struktur", "OK", "ORDX-0209");
        fall("PNG mit unbekanntem kritischem Block", einfuegen(png, 33, block("ABCD", new byte[3])), "a.png",
                "struktur", "FEHLER", "ORDX-0212");
        fall("PNG: IDAT unterbrochen", pngIdatGeteilt(png), "a.png", "struktur", "FEHLER", "ORDX-0206");
        byte[] null0 = png.clone();
        null0[16] = 0; null0[17] = 0; null0[18] = 0; null0[19] = 0;
        fall("PNG mit Breite 0", mitIhdrCrc(null0), "a.png", "struktur", "FEHLER", "ORDX-0205");

        // ------------------------------------------------------------ JPEG
        fall("JPEG gueltig, voll", jpg, "a.jpg", "voll", "OK", null, "inhaltsformat=24BITRGB", "kompression=JPEG");
        fall("JPEG ohne EOI (Struktur)", Arrays.copyOf(jpg, jpg.length - 2), "a.jpg", "struktur", "FEHLER", "ORDX-0202");
        fall("JPEG ohne EOI (voll)", Arrays.copyOf(jpg, jpg.length - 10), "a.jpg", "voll", "FEHLER", "ORDX-0202");
        fall("JPEG im Kopf abgeschnitten", Arrays.copyOf(jpg, 200), "a.jpg", "struktur", "FEHLER", "ORDX-0204");
        fall("JPEG mit Daten nach EOI", cat(jpg, new byte[100]), "a.jpg", "struktur", "OK", "ORDX-0209");
        fall("JPEG: Scan ohne SOF", b(0xFF, 0xD8, 0xFF, 0xDA, 0, 2, 0xFF, 0xD9), "a.jpg", "struktur", "FEHLER",
                "ORDX-0206");
        byte[] kaputt = jpg.clone();
        for (int i = kaputt.length / 2; i < kaputt.length / 2 + 40; i++) {
            kaputt[i] = (byte) 0xFF;
        }
        fall("JPEG mit zerstoerten Daten (voll)", kaputt, "a.jpg", "voll", null, null);

        // ------------------------------------------------------------- GIF
        fall("GIF gueltig, voll", gif, "a.gif", "voll", "OK", null, "kompression=GIFLZW-INTERLACED");
        fall("GIF ohne Trailer", Arrays.copyOf(gif, gif.length - 1), "a.gif", "struktur", "FEHLER", "ORDX-0202");
        fall("GIF nur Kopf ohne Farbtabelle", b('G', 'I', 'F', '8', '9', 'a', 10, 0, 10, 0, 0, 0, 0), "a.gif",
                "struktur", "FEHLER", "ORDX-0204");
        byte[] g = Arrays.copyOf(gif, gif.length);
        g[g.length - 1] = 0x42;
        fall("GIF mit unbekanntem Block", g, "a.gif", "struktur", "FEHLER", "ORDX-0206");

        // ------------------------------------------------------------- BMP
        fall("BMP gueltig, voll", bmp, "a.bmp", "voll", "OK", null, "inhaltsformat=24BITRGB");
        fall("BMP abgeschnitten", Arrays.copyOf(bmp, bmp.length - 50), "a.bmp", "struktur", "FEHLER", "ORDX-0204");
        byte[] w0 = bmp.clone();
        w0[18] = 0;
        w0[19] = 0;
        fall("BMP mit Breite 0", w0, "a.bmp", "struktur", "FEHLER", "ORDX-0205");
        fall("BMP RLE8 ohne Bildende", bmpRle(false), "a.bmp", "struktur", "FEHLER", "ORDX-0202");
        fall("BMP RLE8 gueltig, voll", bmpRle(true), "a.bmp", "voll", "OK", null, "kompression=BMPRLE",
                "inhaltsformat=8BITLUTGRAY");

        // ------------------------------------------------------------ TIFF
        fall("TIFF gueltig, voll", tiff(false, false, false), "a.tif", "voll", "OK", null,
                "inhaltsformat=8BITGRAYSCALE");
        fall("TIFF: Verzeichniskette im Kreis", tiff(true, false, false), "a.tif", "struktur", "FEHLER", "ORDX-0206");
        fall("TIFF: Streifen hinter dem Ende", tiff(false, true, false), "a.tif", "struktur", "FEHLER", "ORDX-0204");
        fall("TIFF mit Kacheln (voll: Warnung)", tiff(false, false, true), "a.tif", "voll", "WARNUNG", "ORDX-0207");

        // ------------------------------------------------------- TGA, Sun
        fall("TGA roh abgeschnitten", tga(false, 40), "a.tga", "struktur", "FEHLER", "ORDX-0204");
        fall("TGA RLE abgeschnitten", tga(true, 5), "a.tga", "struktur", "FEHLER", "ORDX-0204");
        fall("TGA RLE gueltig, voll", tga(true, 0), "a.tga", "voll", "OK", null, "kompression=TARGARLE");
        fall("Sun Raster RLE abgeschnitten", sun(true), "a.ras", "struktur", "FEHLER", "ORDX-0204");

        // ---------------------------------------------------------- Netpbm
        fall("PGM Text: Wert ueber Hoechstwert", txt("P2\n2 1\n15\n3 16\n"), "a.pgm", "struktur", "FEHLER",
                "ORDX-0206");
        fall("PGM Text: Werte fehlen", txt("P2\n2 2\n15\n3 4 5\n"), "a.pgm", "struktur", "FEHLER", "ORDX-0204");
        fall("PGM binaer abgeschnitten", cat(txt("P5\n4 4\n255\n"), new byte[10]), "a.pgm", "struktur", "FEHLER",
                "ORDX-0204");
        byte[] p6 = cat(txt("P6\n2 1\n255\n"), b(1, 2, 3, 4, 5, 6));
        fall("PPM mit zwei Bildern", cat(p6, p6), "a.ppm", "struktur", "OK", null, "einzelbilder=2");
        fall("PGM Text, Hoechstwert 15, voll", txt("P2\n# Kommentar\n2 1\n15\n0 15\n"), "a.pgm", "voll", "OK", null,
                "inhaltsformat=4BITGRAYSCALE", "kompression=ASCII", "pixel_bytes=8");

        System.out.println("----------------------------------------");
        System.out.println("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler);
        if (fehler > 0) {
            System.exit(1);
        }
    }

    /**
     * Prueft Status und einen erwarteten Befund-Code; status null = beliebig,
     * aber kein interner Fehler und keine Ausnahme.
     */
    private static void fall(String titel, byte[] daten, String name, String tiefe, String status, String code,
                             String... werte) throws IOException {
        Ergebnis e = Ordx.analysieren(new ByteQuelle(daten), name, Optionen.aus("tiefe=" + tiefe));
        boolean gut = status == null || status.equals(e.status().name());
        boolean codeDa = code == null;
        for (Befund b : e.befunde()) {
            codeDa |= b.code().equals(code);
            gut &= b.meldung() != Meldung.INTERN;
        }
        gut &= codeDa;
        for (String w : werte) {
            int p = w.indexOf('=');
            Object ist = e.wert(w.substring(0, p));
            gut &= ist != null && ist.toString().equals(w.substring(p + 1));
        }
        if (gut) {
            ok++;
            System.out.println("OK      " + titel);
        } else {
            fehler++;
            System.out.println("FEHLER  " + titel);
            System.out.println("        " + e.alsJson());
        }
    }

    // ------------------------------------------------------------- Bauteile

    private static byte[] imageIo(BufferedImage b, String format) throws IOException {
        ByteArrayOutputStream out = new ByteArrayOutputStream();
        ImageIO.write(b, format, out);
        return out.toByteArray();
    }

    private static byte[] block(String typ, byte[] daten) {
        byte[] t = typ.getBytes(StandardCharsets.US_ASCII);
        CRC32 crc = new CRC32();
        crc.update(t);
        crc.update(daten);
        return cat(be32(daten.length), t, daten, be32(crc.getValue()));
    }

    /** Nach dem ersten IDAT einen tEXt einschieben und ein zweites IDAT anhaengen. */
    private static byte[] pngIdatGeteilt(byte[] png) {
        int pos = 8;
        while (true) {
            int laenge = (int) u32(png, pos);
            String typ = new String(png, pos + 4, 4, StandardCharsets.US_ASCII);
            if (typ.equals("IDAT")) {
                int ende = pos + 12 + laenge;
                return cat(Arrays.copyOf(png, ende), block("tEXt", txt("x\0y")), block("IDAT", new byte[0]),
                        Arrays.copyOfRange(png, ende, png.length));
            }
            pos += 12 + laenge;
        }
    }

    private static byte[] mitIhdrCrc(byte[] png) {
        CRC32 crc = new CRC32();
        crc.update(png, 12, 17);
        byte[] c = be32(crc.getValue());
        byte[] p = png.clone();
        System.arraycopy(c, 0, p, 29, 4);
        return p;
    }

    /** BMP 4 x 2, 8 Bit Graupalette, RLE8; mit oder ohne Bildende-Marke. */
    private static byte[] bmpRle(boolean mitEnde) {
        byte[] daten = mitEnde ? b(4, 10, 0, 0, 2, 20, 2, 30, 0, 1) : b(4, 10, 0, 0, 2, 20, 2, 30);
        byte[] palette = new byte[256 * 4];
        for (int i = 0; i < 256; i++) {
            palette[4 * i] = (byte) i;
            palette[4 * i + 1] = (byte) i;
            palette[4 * i + 2] = (byte) i;
        }
        int off = 14 + 40 + palette.length;
        byte[] kopf = cat(b('B', 'M'), le32(off + daten.length), le32(0), le32(off),
                le32(40), le32(4), le32(2), le16(1), le16(8), le32(1), le32(daten.length), le32(2835), le32(2835),
                le32(256), le32(0));
        return cat(kopf, palette, daten);
    }

    /**
     * TIFF II, 4 x 4 Pixel, 8 Bit Graustufen, ein Streifen.
     * kreis: naechstes Verzeichnis zeigt auf sich selbst; kurz: Streifen
     * reicht hinter das Ende; kacheln: TileWidth/TileOffsets statt Streifen.
     */
    private static byte[] tiff(boolean kreis, boolean kurz, boolean kacheln) {
        int eintraege = kacheln ? 9 : 8;
        int ifd = 8;
        int daten = ifd + 2 + 12 * eintraege + 4;
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        write(o, b('I', 'I', 42, 0));
        write(o, le32(ifd));
        write(o, le16(eintraege));
        write(o, eintrag(256, 3, 1, 4));
        write(o, eintrag(257, 3, 1, 4));
        write(o, eintrag(258, 3, 1, 8));
        write(o, eintrag(259, 3, 1, 1));
        write(o, eintrag(262, 3, 1, 1));
        if (kacheln) {
            write(o, eintrag(322, 3, 1, 16));
            write(o, eintrag(323, 3, 1, 16));
            write(o, eintrag(324, 4, 1, daten));
            write(o, eintrag(325, 4, 1, 256));
        } else {
            write(o, eintrag(273, 4, 1, daten));
            write(o, eintrag(277, 3, 1, 1));
            write(o, eintrag(279, 4, 1, kurz ? 100 : 16));
        }
        write(o, le32(kreis ? ifd : 0));
        byte[] pixel = new byte[kacheln ? 256 : 16];
        for (int i = 0; i < pixel.length; i++) {
            pixel[i] = (byte) (i * 16);
        }
        write(o, pixel);
        return o.toByteArray();
    }

    private static byte[] eintrag(int tag, int typ, int anzahl, int wert) {
        return cat(le16(tag), le16(typ), le32(anzahl), typ == 3 ? cat(le16(wert), le16(0)) : le32(wert));
    }

    /** TGA 8 x 2, 24 Bit; rle: ein Lauf je Zeile. weniger: so viele Byte fehlen am Ende. */
    private static byte[] tga(boolean rle, int weniger) {
        byte[] kopf = b(0, 0, rle ? 10 : 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 8, 0, 2, 0, 24, 0x20);
        byte[] daten = rle ? b(0x87, 1, 2, 3, 0x87, 4, 5, 6) : new byte[8 * 2 * 3];
        byte[] t = cat(kopf, daten);
        return Arrays.copyOf(t, t.length - weniger);
    }

    /** Sun Raster 8 x 2, 8 Bit grau, RLE; der zweite Lauf fehlt. */
    private static byte[] sun(boolean rle) {
        byte[] daten = b(0x80, 7, 9);
        return cat(be32(0x59A66A95L), be32(8), be32(2), be32(8), be32(daten.length), be32(rle ? 2 : 1), be32(0),
                be32(0), daten);
    }

    private static byte[] einfuegen(byte[] a, int pos, byte[] neu) {
        return cat(Arrays.copyOf(a, pos), neu, Arrays.copyOfRange(a, pos, a.length));
    }

    private static void write(ByteArrayOutputStream o, byte[] b) {
        o.write(b, 0, b.length);
    }

    private static long u32(byte[] b, int p) {
        return (b[p] & 0xFFL) << 24 | (b[p + 1] & 0xFFL) << 16 | (b[p + 2] & 0xFFL) << 8 | (b[p + 3] & 0xFFL);
    }

    private static byte[] be32(long v) {
        return b((int) (v >> 24), (int) (v >> 16), (int) (v >> 8), (int) v);
    }

    private static byte[] le32(long v) {
        return b((int) v, (int) (v >> 8), (int) (v >> 16), (int) (v >> 24));
    }

    private static byte[] le16(int v) {
        return b(v, v >> 8);
    }

    private static byte[] txt(String s) {
        return s.getBytes(StandardCharsets.ISO_8859_1);
    }

    private static byte[] b(int... w) {
        byte[] r = new byte[w.length];
        for (int i = 0; i < w.length; i++) {
            r[i] = (byte) w[i];
        }
        return r;
    }

    private static byte[] cat(byte[]... teile) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (byte[] t : teile) {
            o.write(t, 0, t.length);
        }
        return o.toByteArray();
    }
}
