package com.dan.ordx.metadaten;

import com.dan.ordx.Format;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Quelle;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * Sucht die Metadaten-Bloecke einer Bilddatei (ab 0.7.0):
 * <ul>
 * <li>JPEG: APP1 "Exif" (EXIF), APP1 mit dem Namensraum von XMP, APP13
 * "Photoshop 3.0" (IPTC in Ressource 0x0404; mehrere APP13 hintereinander)</li>
 * <li>TIFF: das erste Verzeichnis selbst (EXIF mit TiffIfd), Tag 700 (XMP),
 * 33723 (IPTC) oder 34377 (Photoshop-Ressourcen)</li>
 * <li>PNG: eXIf (EXIF), iTXt mit dem Schluessel XML:com.adobe.xmp (XMP, auch
 * komprimiert)</li>
 * <li>GIF: Anwendungserweiterung "XMP DataXMP" (XMP)</li>
 * </ul>
 * Kaputte Bloecke kommen als Text in fehler (Befund ORDX-0210), der Rest wird
 * weiter gelesen.
 */
final class Fundstellen {

    static final byte[] EXIF_KOPF = {'E', 'x', 'i', 'f', 0, 0};
    static final byte[] XMP_KOPF = "http://ns.adobe.com/xap/1.0/\0".getBytes(StandardCharsets.ISO_8859_1);
    static final byte[] PS_KOPF = "Photoshop 3.0\0".getBytes(StandardCharsets.ISO_8859_1);
    static final String PNG_XMP = "XML:com.adobe.xmp";
    static final byte[] GIF_XMP = "XMP DataXMP".getBytes(StandardCharsets.ISO_8859_1);

    /** Was gefunden wurde. */
    static final class Roh {
        TiffStruktur exif;
        TiffStruktur.Verzeichnis exif0;
        boolean exifIstDatei;
        byte[] iim;
        byte[] xmp;
        final List<String> fehler = new ArrayList<String>();

        boolean leer() {
            return exif0 == null && iim == null && xmp == null;
        }

        /** "EXIF, IPTC, XMP" - was da ist. */
        String arten() {
            StringBuilder sb = new StringBuilder();
            if (exif0 != null) {
                sb.append("EXIF");
            }
            if (iim != null) {
                sb.append(sb.length() > 0 ? ", " : "").append("IPTC");
            }
            if (xmp != null) {
                sb.append(sb.length() > 0 ? ", " : "").append("XMP");
            }
            return sb.toString();
        }
    }

    private Fundstellen() {
    }

    static Roh lesen(Quelle q, Format f) throws IOException {
        Roh r = new Roh();
        if (f == Format.JFIF) {
            jpeg(q, r);
        } else if (f == Format.TIFF) {
            tiff(q, r);
        } else if (f == Format.PNGF) {
            png(q, r);
        } else if (f == Format.GIFF) {
            gif(q, r);
        }
        return r;
    }

    // ------------------------------------------------------------------ JPEG

    private static void jpeg(Quelle q, Roh r) throws IOException {
        long n = q.laenge();
        long p = 2;
        ByteArrayOutputStream ps = null;
        while (p + 4 <= n) {
            byte[] k = q.bytes(p, 4);
            if ((k[0] & 0xFF) != 0xFF) {
                r.fehler.add("JPEG: kein Marker bei " + p);
                break;
            }
            int m = k[1] & 0xFF;
            if (m == 0xFF) {
                p++;
                continue;
            }
            if (m == 0xD9 || m == 0xDA) {
                break;
            }
            if (m == 0x01 || (m >= 0xD0 && m <= 0xD7)) {
                p += 2;
                continue;
            }
            int len = ((k[2] & 0xFF) << 8) | (k[3] & 0xFF);
            if (len < 2 || p + 2 + len > n) {
                r.fehler.add("JPEG: Segment " + Integer.toHexString(m).toUpperCase() + " bei " + p
                             + " reicht ueber das Ende");
                break;
            }
            if (m == 0xE1 || m == 0xED) {
                byte[] d = q.bytes(p + 4, len - 2);
                if (m == 0xE1 && beginnt(d, EXIF_KOPF) && r.exif0 == null) {
                    exifBlock(new ByteQuelle(d), EXIF_KOPF.length, d.length - EXIF_KOPF.length, r, "JPEG APP1");
                } else if (m == 0xE1 && beginnt(d, XMP_KOPF) && r.xmp == null) {
                    r.xmp = teil(d, XMP_KOPF.length);
                } else if (m == 0xED && beginnt(d, PS_KOPF)) {
                    if (ps == null) {
                        ps = new ByteArrayOutputStream();
                    }
                    ps.write(d, PS_KOPF.length, d.length - PS_KOPF.length);
                }
            }
            p += 2 + len;
        }
        if (ps != null) {
            ressourcen(ps.toByteArray(), r, "JPEG APP13");
        }
    }

    private static void exifBlock(Quelle q, long basis, long laenge, Roh r, String wo) throws IOException {
        try {
            TiffStruktur t = TiffStruktur.oeffnen(q, basis, laenge);
            r.exif0 = t.lesen(t.erstes);
            r.exif = t;
        } catch (Metadatenfehler e) {
            r.fehler.add("EXIF (" + wo + "): " + e.getMessage());
        }
    }

    private static void ressourcen(byte[] d, Roh r, String wo) {
        try {
            r.iim = Iptc.ausRessourcen(d, 0);
        } catch (Metadatenfehler e) {
            r.fehler.add("IPTC (" + wo + "): " + e.getMessage());
        }
    }

    // ------------------------------------------------------------------ TIFF

    private static void tiff(Quelle q, Roh r) throws IOException {
        TiffStruktur t;
        TiffStruktur.Verzeichnis v;
        try {
            t = TiffStruktur.oeffnen(q, 0, q.laenge());
            v = t.lesen(t.erstes);
        } catch (Metadatenfehler e) {
            r.fehler.add("TIFF: " + e.getMessage());
            return;
        }
        r.exif = t;
        r.exif0 = v;
        r.exifIstDatei = true;
        TiffStruktur.Feld x = v.feld(TiffStruktur.XMP);
        if (x != null) {
            if (x.wert != null && (x.typ == 1 || x.typ == 7 || x.typ == 2)) {
                r.xmp = x.wert;
            } else {
                r.fehler.add("TIFF: Tag 700 (XMP) mit Typ " + x.typ + " oder zu gross");
            }
        }
        TiffStruktur.Feld i = v.feld(TiffStruktur.IPTC);
        if (i != null) {
            if (i.wert != null) {
                r.iim = i.wert;
            } else {
                r.fehler.add("TIFF: Tag 33723 (IPTC) ohne lesbaren Wert");
            }
        } else {
            TiffStruktur.Feld ps = v.feld(TiffStruktur.PHOTOSHOP);
            if (ps != null && ps.wert != null) {
                ressourcen(ps.wert, r, "TIFF Tag 34377");
            }
        }
    }

    // ------------------------------------------------------------------- PNG

    private static void png(Quelle q, Roh r) throws IOException {
        long n = q.laenge();
        long p = 8;
        while (p + 8 <= n) {
            byte[] k = q.bytes(p, 8);
            long len = TiffStruktur.u32(k, 0, true);
            String typ = new String(k, 4, 4, StandardCharsets.ISO_8859_1);
            if (p + 12 + len > n) {
                r.fehler.add("PNG: Block " + typ + " bei " + p + " reicht ueber das Ende");
                break;
            }
            if (typ.equals("IEND")) {
                break;
            }
            if (typ.equals("eXIf") && r.exif0 == null) {
                if (len > TiffStruktur.GRENZE_WERT * 16L) {
                    r.fehler.add("PNG: eXIf zu gross");
                } else {
                    byte[] d = q.bytes(p + 8, (int) len);
                    exifBlock(new ByteQuelle(d), 0, d.length, r, "PNG eXIf");
                }
            } else if (typ.equals("iTXt") && r.xmp == null && len >= PNG_XMP.length() + 5
                       && len < Integer.MAX_VALUE) {
                byte[] kopf = q.bytes(p + 8, PNG_XMP.length() + 1);
                if (new String(kopf, StandardCharsets.ISO_8859_1).equals(PNG_XMP + "\0")) {
                    try {
                        r.xmp = itxt(q.bytes(p + 8, (int) len));
                    } catch (Metadatenfehler e) {
                        r.fehler.add("XMP (PNG iTXt): " + e.getMessage());
                    }
                }
            }
            p += 12 + len;
        }
    }

    /** Text eines iTXt-Blocks: Schluessel, Kompression, Methode, Sprache, Uebersetzung, Text. */
    static byte[] itxt(byte[] d) throws Metadatenfehler {
        int p = PNG_XMP.length() + 1;
        int komprimiert = d[p] & 0xFF;
        int methode = d[p + 1] & 0xFF;
        p += 2;
        for (int z = 0; z < 2; z++) {
            while (p < d.length && d[p] != 0) {
                p++;
            }
            if (p >= d.length) {
                throw new Metadatenfehler("iTXt ohne Ende von Sprache oder Uebersetzung");
            }
            p++;
        }
        byte[] text = teil(d, p);
        if (komprimiert == 0) {
            return text;
        }
        if (methode != 0) {
            throw new Metadatenfehler("iTXt mit Kompressionsmethode " + methode);
        }
        Inflater inf = new Inflater();
        try {
            inf.setInput(text);
            ByteArrayOutputStream o = new ByteArrayOutputStream(text.length * 4);
            byte[] puffer = new byte[8192];
            while (!inf.finished()) {
                int k = inf.inflate(puffer);
                if (k == 0 && (inf.needsInput() || inf.needsDictionary())) {
                    throw new Metadatenfehler("iTXt: komprimierter Text abgeschnitten");
                }
                o.write(puffer, 0, k);
                if (o.size() > TiffStruktur.GRENZE_WERT * 16) {
                    throw new Metadatenfehler("iTXt: entpackt ueber 16 MB");
                }
            }
            return o.toByteArray();
        } catch (DataFormatException e) {
            throw new Metadatenfehler("iTXt: " + e.getMessage());
        } finally {
            inf.end();
        }
    }

    // ------------------------------------------------------------------- GIF

    private static void gif(Quelle q, Roh r) throws IOException {
        long n = q.laenge();
        byte[] k = q.bytes(0, 13);
        if (k.length < 13) {
            return;
        }
        long p = 13;
        if ((k[10] & 0x80) != 0) {
            p += 3L << ((k[10] & 7) + 1);
        }
        while (p < n) {
            int b = q.bytes(p, 1)[0] & 0xFF;
            if (b == 0x3B) {
                break;
            }
            if (b == 0x21) {
                byte[] e = q.bytes(p + 1, 13);
                if (e.length < 2) {
                    r.fehler.add("GIF: Erweiterung bei " + p + " abgeschnitten");
                    return;
                }
                long start = p + 2;
                if ((e[0] & 0xFF) == 0xFF && (e[1] & 0xFF) == 11 && e.length >= 13
                    && beginnt(teil(e, 2), GIF_XMP) && r.xmp == null) {
                    long daten = p + 14;
                    long ende = unterbloecke(q, daten, n);
                    if (ende < 0) {
                        r.fehler.add("GIF: XMP-Erweiterung reicht ueber das Ende");
                        return;
                    }
                    r.xmp = gifXmp(q.bytes(daten, (int) Math.min(Integer.MAX_VALUE, ende - 1 - daten)));
                    p = ende;
                    continue;
                }
                long ende = unterbloecke(q, start, n);
                if (ende < 0) {
                    r.fehler.add("GIF: Erweiterung bei " + p + " reicht ueber das Ende");
                    return;
                }
                p = ende;
            } else if (b == 0x2C) {
                byte[] d = q.bytes(p, 10);
                if (d.length < 10) {
                    return;
                }
                long s = p + 10;
                if ((d[9] & 0x80) != 0) {
                    s += 3L << ((d[9] & 7) + 1);
                }
                long ende = unterbloecke(q, s + 1, n);
                if (ende < 0) {
                    return;
                }
                p = ende;
            } else {
                return;
            }
        }
    }

    /** Ende einer Folge von Unterbloecken (hinter dem Null-Block); -1 = ueber das Ende. */
    static long unterbloecke(Quelle q, long p, long n) throws IOException {
        while (p < n) {
            int len = q.bytes(p, 1)[0] & 0xFF;
            p += 1 + len;
            if (len == 0) {
                return p;
            }
        }
        return -1;
    }

    /** XMP in GIF: der Text bis zum Ende von xpacket end, sonst ohne den Anhang von 257 Byte. */
    static byte[] gifXmp(byte[] roh) {
        byte[] ende = "<?xpacket end=".getBytes(StandardCharsets.ISO_8859_1);
        int i = suchen(roh, ende, 0);
        if (i >= 0) {
            int j = suchen(roh, new byte[] {'?', '>'}, i);
            if (j >= 0) {
                byte[] d = new byte[j + 2];
                System.arraycopy(roh, 0, d, 0, d.length);
                return d;
            }
        }
        int n = Math.max(0, roh.length - 257);
        byte[] d = new byte[n];
        System.arraycopy(roh, 0, d, 0, n);
        return d;
    }

    // ------------------------------------------------------------- Hilfen

    static boolean beginnt(byte[] d, byte[] kopf) {
        if (d.length < kopf.length) {
            return false;
        }
        for (int i = 0; i < kopf.length; i++) {
            if (d[i] != kopf[i]) {
                return false;
            }
        }
        return true;
    }

    static byte[] teil(byte[] d, int ab) {
        byte[] t = new byte[Math.max(0, d.length - ab)];
        System.arraycopy(d, ab, t, 0, t.length);
        return t;
    }

    static int suchen(byte[] d, byte[] m, int ab) {
        aussen:
        for (int i = ab; i <= d.length - m.length; i++) {
            for (int k = 0; k < m.length; k++) {
                if (d[i + k] != m[k]) {
                    continue aussen;
                }
            }
            return i;
        }
        return -1;
    }
}
