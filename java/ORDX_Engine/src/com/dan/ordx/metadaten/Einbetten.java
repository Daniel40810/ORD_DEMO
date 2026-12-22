package com.dan.ordx.metadaten;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.zip.CRC32;

/**
 * Setzt Metadaten-Bloecke in eine fertige Datei (ab 0.7.0) - beim Schreiben
 * von XMP (putMetadata) und beim Mitnehmen in process. Alles andere in der
 * Datei bleibt Byte fuer Byte.
 * <ul>
 * <li>JPEG: neue Segmente hinter APP0 und einem vorhandenen APP1 "Exif":
 * APP1 EXIF, APP1 XMP, APP13 mit IPTC</li>
 * <li>PNG: eXIf und iTXt (XML:com.adobe.xmp, unkomprimiert) vor dem ersten IDAT</li>
 * <li>GIF: Anwendungserweiterung "XMP DataXMP" mit dem Anhang von 258 Byte
 * hinter der globalen Farbtabelle</li>
 * <li>TIFF: neues erstes Verzeichnis am Ende der Datei (alle Eintraege des
 * alten und die neuen), Kopf zeigt darauf</li>
 * </ul>
 * Mit xmpErsetzen faellt vorhandenes XMP weg.
 */
final class Einbetten {

    private Einbetten() {
    }

    // ------------------------------------------------------------------ JPEG

    static byte[] jpeg(byte[] d, byte[] exif, byte[] iim, byte[] xmp, boolean xmpErsetzen) throws Metadatenfehler {
        if (d.length < 4 || (d[0] & 0xFF) != 0xFF || (d[1] & 0xFF) != 0xD8) {
            throw new Metadatenfehler("JPEG ohne SOI");
        }
        ByteArrayOutputStream kopf = new ByteArrayOutputStream();
        ByteArrayOutputStream rest = new ByteArrayOutputStream(d.length);
        kopf.write(d, 0, 2);
        int p = 2;
        boolean amAnfang = true;
        while (p + 4 <= d.length) {
            int m = d[p + 1] & 0xFF;
            if ((d[p] & 0xFF) != 0xFF) {
                throw new Metadatenfehler("JPEG: kein Marker bei " + p);
            }
            if (m == 0xDA || m == 0xD9) {
                break;
            }
            if (m == 0x01 || (m >= 0xD0 && m <= 0xD7) || m == 0xFF) {
                (amAnfang ? kopf : rest).write(d, p, m == 0xFF ? 1 : 2);
                p += m == 0xFF ? 1 : 2;
                continue;
            }
            int len = ((d[p + 2] & 0xFF) << 8) | (d[p + 3] & 0xFF);
            if (p + 2 + len > d.length) {
                throw new Metadatenfehler("JPEG: Segment bei " + p + " reicht ueber das Ende");
            }
            boolean istExif = m == 0xE1 && beginntBei(d, p + 4, Fundstellen.EXIF_KOPF);
            boolean istXmp = m == 0xE1 && beginntBei(d, p + 4, Fundstellen.XMP_KOPF);
            amAnfang = amAnfang && (m == 0xE0 || istExif);
            if (!(istXmp && xmpErsetzen)) {
                (amAnfang ? kopf : rest).write(d, p, 2 + len);
            }
            p += 2 + len;
        }
        rest.write(d, p, d.length - p);
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length + 4096);
        byte[] k = kopf.toByteArray();
        o.write(k, 0, k.length);
        if (exif != null) {
            segment(o, 0xE1, Fundstellen.EXIF_KOPF, exif);
        }
        if (xmp != null) {
            segment(o, 0xE1, Fundstellen.XMP_KOPF, xmp);
        }
        if (iim != null) {
            segment(o, 0xED, Fundstellen.PS_KOPF, ressource(iim));
        }
        byte[] r = rest.toByteArray();
        o.write(r, 0, r.length);
        return o.toByteArray();
    }

    /** Groesste Nutzlast eines JPEG-Segments hinter seinem Kopf. */
    static int jpegPlatz(byte[] kopf) {
        return 65535 - 2 - kopf.length;
    }

    private static void segment(ByteArrayOutputStream o, int marker, byte[] kopf, byte[] daten)
            throws Metadatenfehler {
        int len = 2 + kopf.length + daten.length;
        if (len > 65535) {
            throw new Metadatenfehler("JPEG-Segment mit " + len + " Byte");
        }
        o.write(0xFF);
        o.write(marker);
        o.write(len >> 8);
        o.write(len & 0xFF);
        o.write(kopf, 0, kopf.length);
        o.write(daten, 0, daten.length);
    }

    /** Photoshop-Ressource 0x0404 (IPTC) ohne Namen. */
    static byte[] ressource(byte[] iim) {
        ByteArrayOutputStream o = new ByteArrayOutputStream(iim.length + 14);
        o.write('8');
        o.write('B');
        o.write('I');
        o.write('M');
        o.write(0x04);
        o.write(0x04);
        o.write(0);
        o.write(0);
        byte[] n = IfdSchreiber.lang(iim.length, true);
        o.write(n, 0, 4);
        o.write(iim, 0, iim.length);
        if ((iim.length & 1) != 0) {
            o.write(0);
        }
        return o.toByteArray();
    }

    // ------------------------------------------------------------------- PNG

    static byte[] png(byte[] d, byte[] exif, byte[] xmpUtf8, boolean xmpErsetzen) throws Metadatenfehler {
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length + 4096);
        o.write(d, 0, 8);
        int p = 8;
        boolean eingefuegt = false;
        while (p + 12 <= d.length) {
            long len = TiffStruktur.u32(d, p, true);
            String typ = new String(d, p + 4, 4, StandardCharsets.ISO_8859_1);
            if (p + 12 + len > d.length) {
                throw new Metadatenfehler("PNG: Block " + typ + " reicht ueber das Ende");
            }
            if (!eingefuegt && (typ.equals("IDAT") || typ.equals("IEND"))) {
                if (exif != null) {
                    block(o, "eXIf", exif);
                }
                if (xmpUtf8 != null) {
                    ByteArrayOutputStream t = new ByteArrayOutputStream(xmpUtf8.length + 32);
                    byte[] s = (Fundstellen.PNG_XMP + "\0").getBytes(StandardCharsets.ISO_8859_1);
                    t.write(s, 0, s.length);
                    t.write(0);
                    t.write(0);
                    t.write(0);
                    t.write(0);
                    t.write(xmpUtf8, 0, xmpUtf8.length);
                    block(o, "iTXt", t.toByteArray());
                }
                eingefuegt = true;
            }
            boolean altesXmp = typ.equals("iTXt") && xmpErsetzen && len > Fundstellen.PNG_XMP.length()
                               && new String(d, p + 8, Fundstellen.PNG_XMP.length() + 1, StandardCharsets.ISO_8859_1)
                                       .equals(Fundstellen.PNG_XMP + "\0");
            if (!altesXmp) {
                o.write(d, p, (int) (12 + len));
            }
            p += (int) (12 + len);
            if (typ.equals("IEND")) {
                break;
            }
        }
        if (!eingefuegt) {
            throw new Metadatenfehler("PNG ohne IDAT und IEND");
        }
        return o.toByteArray();
    }

    private static void block(ByteArrayOutputStream o, String typ, byte[] daten) {
        byte[] t = typ.getBytes(StandardCharsets.ISO_8859_1);
        o.write(IfdSchreiber.lang(daten.length, true), 0, 4);
        o.write(t, 0, 4);
        o.write(daten, 0, daten.length);
        CRC32 c = new CRC32();
        c.update(t);
        c.update(daten);
        o.write(IfdSchreiber.lang(c.getValue(), true), 0, 4);
    }

    // ------------------------------------------------------------------- GIF

    static byte[] gif(byte[] d, byte[] xmpUtf8, boolean xmpErsetzen) throws Metadatenfehler {
        if (d.length < 13) {
            throw new Metadatenfehler("GIF zu kurz");
        }
        int p = 13;
        if ((d[10] & 0x80) != 0) {
            p += 3 << ((d[10] & 7) + 1);
        }
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length + xmpUtf8.length + 300);
        o.write(d, 0, p);
        o.write(0x21);
        o.write(0xFF);
        o.write(11);
        o.write(Fundstellen.GIF_XMP, 0, 11);
        o.write(xmpUtf8, 0, xmpUtf8.length);
        o.write(1);
        for (int i = 255; i >= 0; i--) {
            o.write(i);
        }
        o.write(0);
        // der Rest; vorhandenes XMP faellt bei xmpErsetzen weg
        while (p < d.length) {
            int b = d[p] & 0xFF;
            int start = p;
            if (b == 0x21) {
                boolean xmp = p + 14 <= d.length && (d[p + 1] & 0xFF) == 0xFF && d[p + 2] == 11
                              && beginntBei(d, p + 3, Fundstellen.GIF_XMP);
                int ende = ende(d, xmp ? p + 14 : p + 2);
                if (ende < 0) {
                    throw new Metadatenfehler("GIF: Erweiterung bei " + p + " reicht ueber das Ende");
                }
                p = ende;
                if (xmp && xmpErsetzen) {
                    continue;
                }
            } else if (b == 0x2C) {
                if (p + 10 > d.length) {
                    throw new Metadatenfehler("GIF: Bildbeschreibung abgeschnitten");
                }
                int s = p + 10;
                if ((d[p + 9] & 0x80) != 0) {
                    s += 3 << ((d[p + 9] & 7) + 1);
                }
                int ende = ende(d, s + 1);
                if (ende < 0) {
                    throw new Metadatenfehler("GIF: Bilddaten reichen ueber das Ende");
                }
                p = ende;
            } else {
                p = d.length;
            }
            o.write(d, start, p - start);
        }
        return o.toByteArray();
    }

    private static int ende(byte[] d, int p) {
        while (p < d.length) {
            int len = d[p] & 0xFF;
            p += 1 + len;
            if (len == 0) {
                return p;
            }
        }
        return -1;
    }

    // ------------------------------------------------------------------ TIFF

    /**
     * Neues erstes Verzeichnis am Ende: die Eintraege des alten (ausser denen
     * mit den Tags von neu) und neu.
     */
    static byte[] tiff(byte[] d, List<IfdSchreiber.Eintrag> neu) throws Metadatenfehler {
        if (d.length < 8 || !((d[0] == 'I' && d[1] == 'I') || (d[0] == 'M' && d[1] == 'M'))) {
            throw new Metadatenfehler("TIFF ohne Kopf");
        }
        boolean be = d[0] == 'M';
        long ifd = TiffStruktur.u32(d, 4, be);
        if (ifd < 8 || ifd + 2 > d.length) {
            throw new Metadatenfehler("TIFF: erstes Verzeichnis ausserhalb der Datei");
        }
        int n = TiffStruktur.u16(d, (int) ifd, be);
        if (ifd + 2 + 12L * n + 4 > d.length) {
            throw new Metadatenfehler("TIFF: erstes Verzeichnis reicht ueber das Ende");
        }
        IfdSchreiber.Knoten k = new IfdSchreiber.Knoten();
        List<Integer> ersetzt = new ArrayList<Integer>();
        for (IfdSchreiber.Eintrag e : neu) {
            ersetzt.add(e.tag);
        }
        for (int i = 0; i < n; i++) {
            int q = (int) ifd + 2 + 12 * i;
            int tag = TiffStruktur.u16(d, q, be);
            if (ersetzt.contains(tag)) {
                continue;
            }
            byte[] roh = new byte[4];
            System.arraycopy(d, q + 8, roh, 0, 4);
            k.eintraege.add(IfdSchreiber.Eintrag.roh(tag, TiffStruktur.u16(d, q + 2, be),
                                                     TiffStruktur.u32(d, q + 4, be), roh));
        }
        k.eintraege.addAll(neu);
        k.naechstes = TiffStruktur.u32(d, (int) ifd + 2 + 12 * n, be);
        long basis = (d.length + 1) & ~1L;
        byte[] r = IfdSchreiber.region(k, be, basis);
        byte[] o = new byte[(int) basis + r.length];
        System.arraycopy(d, 0, o, 0, d.length);
        System.arraycopy(r, 0, o, (int) basis, r.length);
        IfdSchreiber.u32(o, 4, basis, be);
        return o;
    }

    /** Byte-Reihenfolge einer TIFF-Datei. */
    static boolean tiffBe(byte[] d) {
        return d.length > 1 && d[0] == 'M';
    }

    private static boolean beginntBei(byte[] d, int p, byte[] kopf) {
        if (p + kopf.length > d.length) {
            return false;
        }
        for (int i = 0; i < kopf.length; i++) {
            if (d[p + i] != kopf[i]) {
                return false;
            }
        }
        return true;
    }
}
