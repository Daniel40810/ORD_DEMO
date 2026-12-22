package com.dan.orddemo.generator.format;

import java.awt.image.BufferedImage;
import java.io.IOException;
import java.nio.charset.Charset;
import java.util.ArrayList;
import java.util.List;

import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;

import com.dan.orddemo.generator.Pruefformat;

/**
 * Pruefbilder des Nachtrags 7a: Metadaten, die das Archiv nicht hat - IPTC in
 * JPEG und TIFF, XMP in GIF und TIFF, XMP in UTF-16 und an der Grenze des
 * JPEG-Segments, EXIF im PNG-Block eXIf, kaputte Bloecke. Jedes Bild bringt
 * seine Sollwerte mit (Metadatensoll): was getMetadata nach Oracles Schemata
 * liefern muss.
 */
final class Metadatenbilder {

    private static final Charset UTF16BE = Charset.forName("UTF-16BE");

    /** Kennung des XMP-APP1-Segments samt Null. */
    private static final byte[] XMP_KOPF = (Xmp.JPEG_KENNUNG + "\0").getBytes(Puffer.ASCII);

    /** Groesstes XMP-Paket in einem APP1-Segment: 65535 - 2 (Laenge) - 29 (Kennung). */
    static final int XMP_GROESSTES = 0xFFFF - 2 - XMP_KOPF.length;

    private Metadatenbilder() {
    }

    static PruefbildSchreiber.Pruefbild kodiere(Pruefformat f, BufferedImage bild, BildMetadaten m)
            throws IOException {
        switch (f) {
            case JPEG_EXIF_IPTC_XMP:    return jpegExifIptcXmp(bild, m);
            case JPEG_IPTC_LATIN1:      return jpegIptcLatin1(bild, m);
            case TIFF_IPTC_XMP:         return tiffIptcXmp(bild, m);
            case GIF_XMP:               return gifXmp(bild, m, false);
            case JPEG_XMP_UTF16:        return jpegXmpUtf16(bild, m);
            case JPEG_XMP_GRENZE:       return jpegXmpGrenze(bild, m);
            case JPEG_METADATEN_KAPUTT: return jpegKaputt(bild, m);
            case PNG_EXIF_XMP:          return pngExifXmp(bild, m);
            case GIF_XMP_KAPUTT:        return gifXmp(bild, m, true);
            default:
                throw new IOException("kein Pruefbild des Nachtrags 7a: " + f);
        }
    }

    // ------------------------------------------------------------------ JPEG

    /** JPEG von ImageIO mit den Segmenten hinter SOI und JFIF-APP0. */
    private static byte[] jpeg(BufferedImage bild, int[] marker, byte[][] nutzdaten) throws IOException {
        byte[] roh = PruefbildSchreiber.jpeg(bild, false);
        if ((roh[0] & 0xFF) != 0xFF || (roh[1] & 0xFF) != 0xD8) {
            throw new IOException("JPEG ohne SOI");
        }
        int pos = 2;
        if ((roh[2] & 0xFF) == 0xFF && (roh[3] & 0xFF) == 0xE0) {
            pos = 4 + (((roh[4] & 0xFF) << 8) | (roh[5] & 0xFF));
        }
        int summe = roh.length;
        for (byte[] n : nutzdaten) {
            summe += n.length + 4;
        }
        Puffer out = new Puffer(true, summe);
        out.bytes(roh, 0, pos);
        for (int i = 0; i < marker.length; i++) {
            if (nutzdaten[i].length + 2 > 0xFFFF) {
                throw new IOException("Segment zu gross: " + nutzdaten[i].length);
            }
            out.u8(0xFF).u8(marker[i]).u16(nutzdaten[i].length + 2).bytes(nutzdaten[i]);
        }
        out.bytes(roh, pos, roh.length - pos);
        return out.toByteArray();
    }

    private static byte[] xmpApp1(byte[] paket) {
        byte[] d = new byte[XMP_KOPF.length + paket.length];
        System.arraycopy(XMP_KOPF, 0, d, 0, XMP_KOPF.length);
        System.arraycopy(paket, 0, d, XMP_KOPF.length, paket.length);
        return d;
    }

    private static byte[] app13(byte[] ressourcen) {
        byte[] kopf = "Photoshop 3.0\0".getBytes(Puffer.ASCII);
        byte[] d = new byte[kopf.length + ressourcen.length];
        System.arraycopy(kopf, 0, d, 0, kopf.length);
        System.arraycopy(ressourcen, 0, d, kopf.length, ressourcen.length);
        return d;
    }

    /** Datum JJJJMMTT und Zeit hhmmss aus der EXIF-Zeit "JJJJ:MM:TT hh:mm:ss". */
    private static String iimDatum(BildMetadaten m) {
        return m.getAufnahmeExif().substring(0, 10).replace(":", "");
    }

    private static String iimZeit(BildMetadaten m) {
        return m.getAufnahmeExif().substring(11).replace(":", "");
    }

    private static String xsdDatum(BildMetadaten m) {
        return m.getAufnahmeIso().substring(0, 10);
    }

    /** P43: EXIF, IPTC in UTF-8 (1:90) mit Beschriftung in langer Laengenangabe, XMP. */
    private static PruefbildSchreiber.Pruefbild jpegExifIptcXmp(BufferedImage bild, BildMetadaten m)
            throws IOException {
        Iim iim = new Iim(true)
            .text(5, m.getTitel())
            .text(10, "5");
        for (String s : m.getSchlagworte()) {
            iim.text(25, s);
        }
        iim.text(26, "DEU-SH")
           .text(27, "Westk\u00fcste Schleswig-Holstein")
           .text(55, iimDatum(m))
           .text(60, iimZeit(m))
           .text(80, "K\u00fcstenarchiv ORD_DEMO")
           .text(85, "Generator")
           .text(90, m.getGemeinde())
           .text(95, "Schleswig-Holstein")
           .text(100, "DEU")
           .text(101, "Deutschland")
           .text(105, m.getTitel())
           .text(110, "K\u00fcstenarchiv ORD_DEMO")
           .text(116, "frei, synthetisch erzeugt")
           .text(120, m.getBeschreibung(), true);
        byte[] d = jpeg(bild, new int[] {0xE1, 0xE1, 0xED},
                        new byte[][] {Exif.app1(m, bild.getWidth(), bild.getHeight()),
                                      xmpApp1(Xmp.paket(m).getBytes(Puffer.UTF8)),
                                      app13(Iim.ressource(iim.bytes()))});
        Metadatensoll s = new Metadatensoll().dokumente("xmp", "exif", "iptc")
            .xmpFelder(m)
            .exifJpegFelder(m, bild.getWidth(), bild.getHeight())
            .feld("iptc", "recordVersion", "4")
            .feld("iptc", "objectName", m.getTitel())
            .feld("iptc", "urgency", "5");
        for (int i = 0; i < m.getSchlagworte().size(); i++) {
            s.feld("iptc", "keyword", i + 1, m.getSchlagworte().get(i));
        }
        s.feld("iptc", "code", "DEU-SH")
         .feld("iptc", "name", "Westk\u00fcste Schleswig-Holstein")
         .feld("iptc", "dateCreated", xsdDatum(m))
         .feld("iptc", "timeCreated", iimZeit(m))
         .feld("iptc", "author", "K\u00fcstenarchiv ORD_DEMO")
         .feld("iptc", "authorTitle", "Generator")
         .feld("iptc", "city", m.getGemeinde())
         .feld("iptc", "provinceState", "Schleswig-Holstein")
         .feld("iptc", "country", "DEU")                         // 2:100 heisst bei Oracle country
         .feld("iptc", "location", "Deutschland")                // 2:101 heisst bei Oracle location
         .feld("iptc", "headline", m.getTitel())
         .feld("iptc", "credit", "K\u00fcstenarchiv ORD_DEMO")
         .feld("iptc", "copyright", "frei, synthetisch erzeugt")
         .feld("iptc", "caption", m.getBeschreibung());
        return new PruefbildSchreiber.Pruefbild(d, null, s);
    }

    /**
     * P44: nur IPTC, ISO-8859-1 ohne 1:90, zwei Autoren (der zweite ohne
     * Titel), Dringlichkeit 1 und ein Datum mit Monat 13 - beide laesst
     * Oracles Schema nicht zu. Die Ressource ist auf zwei APP13-Segmente
     * verteilt, mitten in der Beschriftung.
     */
    private static PruefbildSchreiber.Pruefbild jpegIptcLatin1(BufferedImage bild, BildMetadaten m)
            throws IOException {
        String beschriftung = "Gr\u00fc\u00dfe aus " + m.getGemeinde() + ": M\u00f6wen \u00fcber dem Watt, "
                              + "Kutter im Hafen, Sch\u00e4fchenwolken.";
        Iim iim = new Iim(false)
            .text(5, m.getTitel())
            .text(10, "1")
            .text(25, "M\u00f6wen")
            .text(25, "K\u00fcste")
            .text(62, "20261301")
            .text(80, "J\u00fcrgen B\u00e4cker")
            .text(85, "Fotograf")
            .text(80, "S\u00f6ren \u00d6hlers")
            .text(90, m.getGemeinde())
            .text(120, beschriftung);
        byte[] r = Iim.ressource(iim.bytes());
        int teil = r.length - 30;                                   // Schnitt in der Beschriftung
        byte[] r1 = new byte[teil];
        byte[] r2 = new byte[r.length - teil];
        System.arraycopy(r, 0, r1, 0, teil);
        System.arraycopy(r, teil, r2, 0, r2.length);
        byte[] d = jpeg(bild, new int[] {0xED, 0xED}, new byte[][] {app13(r1), app13(r2)});
        Metadatensoll s = new Metadatensoll().dokumente("iptc")
            .feld("iptc", "objectName", m.getTitel())
            .feld("iptc", "keyword", 1, "M\u00f6wen")
            .feld("iptc", "keyword", 2, "K\u00fcste")
            .feld("iptc", "author", 1, "J\u00fcrgen B\u00e4cker")
            .feld("iptc", "authorTitle", 1, "Fotograf")
            .feld("iptc", "author", 2, "S\u00f6ren \u00d6hlers")
            .feld("iptc", "city", m.getGemeinde())
            .feld("iptc", "caption", beschriftung)
            .ausgelassen("urgency", "digitalCreationDate");
        return new PruefbildSchreiber.Pruefbild(d, null, s);
    }

    /** P47: XMP in UTF-16BE (das Paket beginnt mit 00 3C, die BOM steht in begin). */
    private static PruefbildSchreiber.Pruefbild jpegXmpUtf16(BufferedImage bild, BildMetadaten m)
            throws IOException {
        byte[] d = jpeg(bild, new int[] {0xE1}, new byte[][] {xmpApp1(Xmp.paket(m).getBytes(UTF16BE))});
        return new PruefbildSchreiber.Pruefbild(d, null, new Metadatensoll().dokumente("xmp").xmpFelder(m));
    }

    /**
     * P48: XMP-Paket von genau 65504 Byte - das groesste, das in ein
     * APP1-Segment passt. Den Platz fuellt der Leerraum vor dem Ende des
     * Pakets, wie ihn die XMP-Spezifikation zum Nachtragen vorsieht.
     */
    private static PruefbildSchreiber.Pruefbild jpegXmpGrenze(BufferedImage bild, BildMetadaten m)
            throws IOException {
        String p = Xmp.paket(m);
        String ende = "<?xpacket end=\"w\"?>";
        String kopf = p.substring(0, p.length() - ende.length());
        int fehlt = XMP_GROESSTES - (kopf + ende).getBytes(Puffer.UTF8).length;
        StringBuilder sb = new StringBuilder(kopf);
        while (fehlt > 0) {
            int n = Math.min(100, fehlt - 1);
            for (int i = 0; i < n; i++) {
                sb.append(' ');
            }
            sb.append('\n');
            fehlt -= n + 1;
        }
        byte[] paket = sb.append(ende).toString().getBytes(Puffer.UTF8);
        if (paket.length != XMP_GROESSTES) {
            throw new IOException("XMP an der Grenze: " + paket.length + " statt " + XMP_GROESSTES);
        }
        byte[] d = jpeg(bild, new int[] {0xE1}, new byte[][] {xmpApp1(paket)});
        return new PruefbildSchreiber.Pruefbild(d, null, new Metadatensoll().dokumente("xmp").xmpFelder(m));
    }

    /**
     * P49: EXIF mit gueltigem TIFF-Kopf, dessen erstes Verzeichnis hinter dem
     * Blockende laege; IPTC, dessen Beschriftung 4000 Byte verspricht und 26
     * liefert; XMP heil. Lesbar bleibt nur das XMP.
     */
    private static PruefbildSchreiber.Pruefbild jpegKaputt(BufferedImage bild, BildMetadaten m) throws IOException {
        Puffer exif = new Puffer(true, 64);
        exif.ascii("Exif").u8(0).u8(0).ascii("MM").u16(42).u32(0x00100000L);
        for (int i = 0; i < 18; i++) {
            exif.u8(0);
        }
        Iim iim = new Iim(false)
            .text(5, "Kaputtes IPTC")
            .abgeschnitten(120, "Diese Beschriftung bricht ", 4000);
        byte[] d = jpeg(bild, new int[] {0xE1, 0xE1, 0xED},
                        new byte[][] {exif.toByteArray(), xmpApp1(Xmp.paket(m).getBytes(Puffer.UTF8)),
                                      app13(Iim.ressource(iim.bytes()))});
        Metadatensoll s = new Metadatensoll().dokumente("xmp").xmpFelder(m).kaputt("EXIF", "IPTC");
        return new PruefbildSchreiber.Pruefbild(d, null, s);
    }

    // ------------------------------------------------------------------ TIFF

    /**
     * P45: TIFF (Little-Endian, unkomprimiert) mit IPTC unter Tag 33723 als
     * LONG (die IIM-Bytes stehen roh, mit Nullen auf volle 4 Byte), XMP unter
     * Tag 700 und einem EXIF-Verzeichnis.
     */
    private static PruefbildSchreiber.Pruefbild tiffIptcXmp(BufferedImage bild, BildMetadaten m) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        byte[] roh = new byte[w * h * 3];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                int i = (y * w + x) * 3;
                roh[i] = (byte) (rgb >> 16);
                roh[i + 1] = (byte) (rgb >> 8);
                roh[i + 2] = (byte) rgb;
            }
        }
        List<byte[]> st = new ArrayList<byte[]>();
        st.add(roh);
        PruefbildSchreiber.Seite s = PruefbildSchreiber.seite(w, h, new int[] {8, 8, 8}, 1, 2, h, st);
        byte[] iim = new Iim(false)
            .text(5, m.getTitel())
            .text(25, m.getSchlagworte().get(0))
            .text(90, m.getGemeinde())
            .text(120, m.getBeschreibung())
            .bytes();
        byte[] iim4 = new byte[(iim.length + 3) & ~3];
        System.arraycopy(iim, 0, iim4, 0, iim.length);
        s.ifd.ascii(306, m.getAufnahmeExif())
             .ascii(315, "Kuestenarchiv ORD_DEMO")
             .bytes(700, Ifd.BYTE, Xmp.paket(m).getBytes(Puffer.UTF8))
             .roh(33723, Ifd.LONG, iim4)
             .lang(34665, 0);
        s.exif = new Ifd()
            .bytes(36864, Ifd.UNDEFINED, "0232".getBytes(Puffer.ASCII))
            .ascii(36867, m.getAufnahmeExif())
            .lang(40962, w)
            .lang(40963, h);
        List<PruefbildSchreiber.Seite> seiten = new ArrayList<PruefbildSchreiber.Seite>();
        seiten.add(s);
        Metadatensoll soll = new Metadatensoll().dokumente("xmp", "exif", "iptc")
            .xmpFelder(m)
            .feld("exif", "ImageWidth", Integer.toString(w))
            .feld("exif", "BitsPerSample", "8,8,8")
            .feld("exif", "Compression", "uncompressed")
            .feld("exif", "ImageDescription", "Pruefbild " + RohSchreiber.KENNUNG)
            .feld("exif", "DateTime", m.getAufnahmeIso())
            .feld("exif", "Artist", "Kuestenarchiv ORD_DEMO")
            .feld("exif", "DateTimeOriginal", m.getAufnahmeIso())
            .feld("exif", "PixelXDimension", Integer.toString(w))
            .feld("iptc", "objectName", m.getTitel())
            .feld("iptc", "keyword", m.getSchlagworte().get(0))
            .feld("iptc", "city", m.getGemeinde())
            .feld("iptc", "caption", m.getBeschreibung());
        return new PruefbildSchreiber.Pruefbild(PruefbildSchreiber.tiff(false, seiten),
                                                PixelSumme.sha256(PruefbildSchreiber.argb(bild)), soll);
    }

    // ------------------------------------------------------------------- PNG

    /** P50: PNG (RGB, Filter im Wechsel) mit eXIf (Big-Endian) und komprimiertem iTXt-XMP. */
    private static PruefbildSchreiber.Pruefbild pngExifXmp(BufferedImage bild, BildMetadaten m) {
        int w = bild.getWidth();
        int h = bild.getHeight();
        byte[][] zeilen = new byte[h][w * 3];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = bild.getRGB(x, y);
                zeilen[y][3 * x] = (byte) (rgb >> 16);
                zeilen[y][3 * x + 1] = (byte) (rgb >> 8);
                zeilen[y][3 * x + 2] = (byte) rgb;
            }
        }
        byte[] app1 = Exif.app1(m, w, h);
        byte[] exif = new byte[app1.length - 6];                       // ohne "Exif\0\0"
        System.arraycopy(app1, 6, exif, 0, exif.length);
        byte[] xmp = PruefbildSchreiber.zlib(Xmp.paket(m).getBytes(Puffer.UTF8));
        Puffer itxt = new Puffer(true, xmp.length + 32);
        itxt.ascii(Xmp.PNG_SCHLUESSEL).u8(0).u8(1).u8(0).u8(0).u8(0).bytes(xmp);   // komprimiert, Methode 0
        List<Object[]> zusatz = new ArrayList<Object[]>();
        zusatz.add(new Object[] {"eXIf", exif});
        zusatz.add(new Object[] {"iTXt", itxt.toByteArray()});
        byte[] d = PruefbildSchreiber.png(w, h, 8, 2, zeilen, null, null, 3, zusatz);
        Metadatensoll s = new Metadatensoll().dokumente("xmp", "exif").xmpFelder(m).exifJpegFelder(m, w, h);
        return new PruefbildSchreiber.Pruefbild(d, PixelSumme.sha256(PruefbildSchreiber.argb(bild)), s);
    }

    // ------------------------------------------------------------------- GIF

    /**
     * P46 und P51: GIF ohne Zeilensprung mit Wuerfelpalette; hinter Kopf und
     * globaler Farbtabelle die Anwendungserweiterung "XMP DataXMP": das Paket
     * roh (UTF-8), dann der "magische Anhang" 01 FF FE ... 01 00 und der
     * Blockschluss 00 - so ueberspringt ein GIF-Leser das Paket als
     * Unterbloecke. Kaputt: ein schliessendes Element fehlt, ohne GPS.
     */
    private static PruefbildSchreiber.Pruefbild gifXmp(BufferedImage bild, BildMetadaten m, boolean kaputt)
            throws IOException {
        int w = bild.getWidth();
        int h = bild.getHeight();
        int[] idx = PruefbildSchreiber.indizes(bild);
        BufferedImage b = PruefbildSchreiber.palettenBild(w, h, idx, PruefbildSchreiber.wuerfelModell(-1));
        ImageWriter wr = PruefbildSchreiber.writer("gif");
        ImageWriteParam p = wr.getDefaultWriteParam();
        p.setProgressiveMode(ImageWriteParam.MODE_DISABLED);
        byte[] g = PruefbildSchreiber.imageIo("gif", b, p, wr);

        String paket = Xmp.paket(m);
        if (kaputt) {
            paket = paket.replace("</dc:title>", "");
            StringBuilder ohneGps = new StringBuilder();
            for (String z : paket.split("\n", -1)) {
                if (!z.contains("GPS")) {
                    ohneGps.append(ohneGps.length() > 0 ? "\n" : "").append(z);
                }
            }
            paket = ohneGps.toString();
        }
        byte[] x = paket.getBytes(Puffer.UTF8);
        Puffer erw = new Puffer(false, x.length + 300);
        erw.u8(0x21).u8(0xFF).u8(11).ascii("XMP DataXMP").bytes(x);
        erw.u8(0x01);
        for (int v = 0xFF; v >= 0; v--) {
            erw.u8(v);
        }
        erw.u8(0x00);

        int pos = 13;
        if ((g[10] & 0x80) != 0) {
            pos += 3 << ((g[10] & 7) + 1);
        }
        Puffer out = new Puffer(false, g.length + x.length + 300);
        out.bytes(g, 0, pos).bytes(erw.toByteArray()).bytes(g, pos, g.length - pos);
        byte[] d = out.toByteArray();
        int[] erwartet = PruefbildSchreiber.argbAusPalette(idx, -1);
        PruefbildSchreiber.kontrolle("GIF mit XMP", erwartet, PixelSumme.erstesBildGelesen(d, "gif"));
        Metadatensoll s = kaputt ? new Metadatensoll().kaputt("XMP")
                                 : new Metadatensoll().dokumente("xmp").xmpFelder(m);
        return new PruefbildSchreiber.Pruefbild(d, PixelSumme.sha256(erwartet), s);
    }
}
