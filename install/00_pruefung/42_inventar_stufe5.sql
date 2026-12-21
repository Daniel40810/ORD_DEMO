-- ===========================================================================
-- ORD_DEMO - Stufe 5a / Inventar: Bilder schreiben und rechnen in der OJVM
--
-- Grundlage fuer den Bau der Bildwerkstatt (Plan Stufe 5, Entscheidungen 2, 6
-- und 8). Legt eine Java-Testklasse im Schema ORD_DEMO an, ruft sie auf und
-- entfernt sie wieder. ORDX bleibt unberuehrt, SYS ist nicht noetig.
--
--   UMGEBUNG  Java-Version, Speichergrenzen der OJVM (OracleRuntime)
--   SCHREIBEN ImageIO-Schreiber: JPEG (Qualitaet, progressiv, Grau),
--             PNG (RGBA, Grau, Grau+Alpha, Palette mit tRNS, Adam7, 1/2/4 Bit),
--             GIF (Palette mit transparentem Index, Zeilensprung, aus RGB),
--             BMP (24/8/4/1 Bit, RLE8, RLE4, von oben), WBMP, Deflater;
--             jeweils zurueckgelesen und mit dem Original verglichen
--   RECHNEN   Laufzeit eigener Pixelschleifen (je drei Laeufe): Flaechen-
--             mittel, Drehung bilinear, Fehlerdiffusion, Faltung 3x3
--   SCHRIFT   Schriften der OJVM (nur zur Kenntnis, Entscheidung 10 A setzt
--             auf eine eingebaute Strichschrift)
--   SPEICHER  zuletzt: groesstes int-Feld bis 64 Mio. Pixel (256 MB)
--   ARCHIV    Bildgroessen im geladenen Archiv
--
-- Status: OK / FEHLER fuer Pflichtpunkte, INFO fuer Beobachtungen.
--
-- Aufruf als ORD_DEMO, aus dem Repo-Verzeichnis:
--   sqlplus ord_demo@pdborcl
--   @install/00_pruefung/42_inventar_stufe5.sql
-- Protokoll: doc/pruefung/stufe5a_inventar.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET TIMING OFF
SET LINESIZE 220
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe5a_inventar.txt

PROMPT
PROMPT ORD_DEMO - Inventar Stufe 5a
PROMPT ============================
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

PROMPT
PROMPT === 1 Testklasse anlegen (der erste Kompilerlauf kann dauern) ===
CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED "com/dan/orddemo/Inventar5" AS
package com.dan.orddemo;

import java.awt.GraphicsEnvironment;
import java.awt.Transparency;
import java.awt.color.ColorSpace;
import java.awt.image.BufferedImage;
import java.awt.image.ComponentColorModel;
import java.awt.image.DataBuffer;
import java.awt.image.IndexColorModel;
import java.awt.image.Raster;
import java.awt.image.WritableRaster;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.lang.reflect.Method;
import java.util.Iterator;
import java.util.zip.Deflater;
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageTypeSpecifier;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.MemoryCacheImageOutputStream;

/**
 * Inventar Stufe 5 (ORD_DEMO): was die OJVM zum Schreiben und Rechnen von
 * Bildern hergibt. Wird von install/00_pruefung/42_inventar_stufe5.sql
 * angelegt, aufgerufen und wieder entfernt.
 *
 * lauf(id) liefert "STATUS|Text" mit STATUS = OK, FEHLER oder INFO.
 */
public class Inventar5 {

    private static final String[] FORMATE = {"jpeg", "png", "gif", "bmp", "wbmp"};

    public static String lauf(String id) {
        try {
            ImageIO.setUseCache(false);
            if ("U1".equals(id)) {
                return umgebung();
            }
            if ("U2".equals(id)) {
                return speichergrenzen();
            }
            if ("U3".equals(id)) {
                return speicherprobe();
            }
            if ("S1".equals(id)) {
                return schreiberListe();
            }
            if ("S2".equals(id)) {
                return jpegQualitaet();
            }
            if ("S3".equals(id)) {
                return jpegProgressiv();
            }
            if ("S4".equals(id)) {
                return jpegGrau();
            }
            if ("S5".equals(id)) {
                return pngRgba();
            }
            if ("S6".equals(id)) {
                return pngGrau();
            }
            if ("S7".equals(id)) {
                return pngPalette();
            }
            if ("S8".equals(id)) {
                return pngAdam7();
            }
            if ("S9".equals(id)) {
                return pngKleineTiefe();
            }
            if ("S10".equals(id)) {
                return gifPalette(false);
            }
            if ("S11".equals(id)) {
                return gifPalette(true);
            }
            if ("S12".equals(id)) {
                return gifAusRgb();
            }
            if ("S13".equals(id)) {
                return bmpArten();
            }
            if ("S14".equals(id)) {
                return bmpRle();
            }
            if ("S15".equals(id)) {
                return bmpObenUnten();
            }
            if ("S16".equals(id)) {
                return wbmp();
            }
            if ("S17".equals(id)) {
                return deflater();
            }
            if ("R1".equals(id)) {
                return zeiten(1);
            }
            if ("R2".equals(id)) {
                return zeiten(2);
            }
            if ("R3".equals(id)) {
                return zeiten(3);
            }
            if ("R4".equals(id)) {
                return zeiten(4);
            }
            if ("F1".equals(id)) {
                return schriften();
            }
            return "FEHLER|unbekannte Probe " + id;
        } catch (Throwable t) {
            return "FEHLER|" + t;
        }
    }

    // ------------------------------------------------------------ Umgebung

    private static String umgebung() {
        StringBuilder sb = new StringBuilder();
        sb.append("java.version=").append(System.getProperty("java.version"));
        sb.append("; java.vm.name=").append(System.getProperty("java.vm.name"));
        sb.append("; headless=").append(System.getProperty("java.awt.headless"));
        sb.append("; os.name=").append(System.getProperty("os.name"));
        sb.append("; os.arch=").append(System.getProperty("os.arch"));
        sb.append("; prozessoren=").append(Runtime.getRuntime().availableProcessors());
        sb.append("; imageio_cache=").append(ImageIO.getUseCache());
        return "OK|" + sb;
    }

    private static String speichergrenzen() throws Exception {
        StringBuilder sb = new StringBuilder();
        Runtime r = Runtime.getRuntime();
        sb.append("Runtime.max=").append(mb(r.maxMemory()));
        sb.append("; total=").append(mb(r.totalMemory()));
        sb.append("; frei=").append(mb(r.freeMemory()));
        String[] namen = {"getMaxMemorySize", "getMaxRunspaceSize", "getJavaPoolSize",
            "getSessionSize", "getNewspaceSize", "getSessionGCThreshold"};
        try {
            Class<?> c = Class.forName("oracle.aurora.vm.OracleRuntime");
            for (String n : namen) {
                try {
                    Method m = c.getMethod(n);
                    Object v = m.invoke(null);
                    sb.append("; ").append(n.substring(3)).append('=');
                    if (v instanceof Number) {
                        sb.append(mb(((Number) v).longValue()));
                    } else {
                        sb.append(v);
                    }
                } catch (NoSuchMethodException e) {
                    sb.append("; ").append(n.substring(3)).append("=fehlt");
                }
            }
        } catch (ClassNotFoundException e) {
            sb.append("; OracleRuntime nicht vorhanden (ausserhalb der DB)");
        }
        return "INFO|" + sb;
    }

    private static String mb(long b) {
        if (b < 0 || b == Long.MAX_VALUE) {
            return String.valueOf(b);
        }
        return (b / (1024 * 1024)) + " MB";
    }

    /** Ein Feld nach dem anderen, dann zwei des groessten zugleich. */
    private static String speicherprobe() {
        int[] mpx = {4, 16, 32, 48, 64};
        StringBuilder sb = new StringBuilder();
        int groesste = 0;
        for (int m : mpx) {
            long t0 = System.nanoTime();
            try {
                int[] feld = new int[m * 1000 * 1000];
                feld[feld.length - 1] = 1;
                feld[0] = feld[feld.length - 1];
                groesste = m;
                sb.append(m).append(" Mpx (").append(m * 4).append(" MB) ok, ")
                        .append(ms(t0)).append(" ms; ");
                feld = null;
            } catch (OutOfMemoryError e) {
                sb.append(m).append(" Mpx: OutOfMemoryError; ");
                break;
            }
            System.gc();
        }
        if (groesste > 0) {
            try {
                int[] a = new int[groesste * 1000 * 1000];
                int[] b = new int[groesste * 1000 * 1000];
                a[0] = 1;
                b[0] = a[0];
                sb.append("zwei zugleich je ").append(groesste).append(" Mpx ok");
            } catch (OutOfMemoryError e) {
                sb.append("zwei zugleich je ").append(groesste).append(" Mpx: OutOfMemoryError");
            }
            System.gc();
        }
        sb.append("; danach frei=").append(mb(Runtime.getRuntime().freeMemory()));
        return (groesste >= 16 ? "OK|" : "FEHLER|") + "groesstes Feld " + groesste + " Mpx; " + sb;
    }

    // ------------------------------------------------------------ Schreiber

    private static String schreiberListe() {
        StringBuilder sb = new StringBuilder();
        sb.append("Formatnamen: ");
        String[] alle = ImageIO.getWriterFormatNames();
        java.util.TreeSet<String> s = new java.util.TreeSet<String>();
        for (String a : alle) {
            s.add(a.toLowerCase());
        }
        sb.append(s);
        boolean alleDa = true;
        for (String f : FORMATE) {
            Iterator<ImageWriter> it = ImageIO.getImageWritersByFormatName(f);
            sb.append("; ").append(f).append('=');
            if (!it.hasNext()) {
                sb.append("fehlt");
                alleDa = false;
                continue;
            }
            ImageWriter w = it.next();
            ImageWriteParam p = w.getDefaultWriteParam();
            sb.append(w.getClass().getSimpleName());
            sb.append(" progressiv=").append(p.canWriteProgressive());
            sb.append(" komprimiert=").append(p.canWriteCompressed());
            if (p.canWriteCompressed()) {
                String[] typen = p.getCompressionTypes();
                if (typen != null) {
                    sb.append(" typen=");
                    for (int i = 0; i < typen.length; i++) {
                        sb.append(i == 0 ? "" : "/").append(typen[i]);
                    }
                }
            }
            sb.append(" param=").append(p.getClass().getSimpleName());
            w.dispose();
        }
        return (alleDa ? "OK|" : "FEHLER|") + sb;
    }

    private static String jpegQualitaet() throws Exception {
        int w = 1280;
        int h = 720;
        BufferedImage b = rgb(testbild(w, h), w, h, false);
        StringBuilder sb = new StringBuilder();
        float[] qs = {0.25f, 0.50f, 0.75f, 0.95f};
        boolean ok = true;
        for (float q : qs) {
            long t0 = System.nanoTime();
            byte[] d = schreiben(b, "jpeg", q, false, null);
            long t1 = ms(t0);
            BufferedImage z = lesen(d);
            ok &= z != null && z.getWidth() == w && z.getHeight() == h;
            sb.append("q=").append(q).append(": ").append(d.length).append(" Byte, ")
                    .append(t1).append(" ms, Abw=").append(abweichung(b, z)).append("; ");
        }
        return (ok ? "OK|" : "FEHLER|") + sb + "(mittlere Abweichung je Kanal)";
    }

    private static String jpegProgressiv() throws Exception {
        int w = 640;
        int h = 480;
        BufferedImage b = rgb(testbild(w, h), w, h, false);
        byte[] d = schreiben(b, "jpeg", 0.75f, true, null);
        BufferedImage z = lesen(d);
        boolean sof2 = false;
        for (int i = 0; i + 1 < d.length; i++) {
            if ((d[i] & 0xFF) == 0xFF && (d[i + 1] & 0xFF) == 0xC2) {
                sof2 = true;
                break;
            }
        }
        boolean ok = z != null && z.getWidth() == w && sof2;
        return (ok ? "OK|" : "FEHLER|") + d.length + " Byte, SOF2=" + sof2 + ", Abw=" + abweichung(b, z);
    }

    private static String jpegGrau() throws Exception {
        int w = 640;
        int h = 480;
        BufferedImage g = grau(testbild(w, h), w, h);
        byte[] d = schreiben(g, "jpeg", 0.75f, false, null);
        BufferedImage z = lesen(d);
        int baender = z == null ? -1 : z.getRaster().getNumBands();
        int komponenten = sofKomponenten(d);
        boolean ok = z != null && komponenten == 1;
        return (ok ? "OK|" : "FEHLER|") + d.length + " Byte, Komponenten im SOF=" + komponenten
                + ", gelesen Baender=" + baender + ", typ=" + (z == null ? -1 : z.getType());
    }

    private static String pngRgba() throws Exception {
        int w = 640;
        int h = 480;
        BufferedImage b = rgb(testbild(w, h), w, h, true);
        long t0 = System.nanoTime();
        byte[] d = schreiben(b, "png", -1, false, null);
        long t1 = ms(t0);
        BufferedImage z = lesen(d);
        boolean gleich = gleichRgb(b, z);
        return (gleich ? "OK|" : "FEHLER|") + d.length + " Byte, " + t1 + " ms, Farbtyp="
                + pngFarbtyp(d) + ", pixelgleich=" + gleich;
    }

    private static String pngGrau() throws Exception {
        int w = 640;
        int h = 480;
        int[] px = testbild(w, h);
        BufferedImage g = grau(px, w, h);
        byte[] d = schreiben(g, "png", -1, false, null);
        BufferedImage z = lesen(d);
        boolean gleich = gleichProben(g, z);
        // Grau mit Alpha: zwei Baender
        ColorSpace cs = ColorSpace.getInstance(ColorSpace.CS_GRAY);
        ComponentColorModel cm = new ComponentColorModel(cs, true, false,
                Transparency.TRANSLUCENT, DataBuffer.TYPE_BYTE);
        WritableRaster r = cm.createCompatibleWritableRaster(w, h);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int p = px[y * w + x];
                r.setSample(x, y, 0, (p >> 8) & 0xFF);
                r.setSample(x, y, 1, (x * 255) / (w - 1));
            }
        }
        BufferedImage ga = new BufferedImage(cm, r, false, null);
        byte[] d2 = schreiben(ga, "png", -1, false, null);
        BufferedImage z2 = lesen(d2);
        boolean gleich2 = gleichProben(ga, z2);
        boolean ok = gleich && gleich2;
        return (ok ? "OK|" : "FEHLER|") + "Grau: " + d.length + " Byte, Farbtyp=" + pngFarbtyp(d)
                + ", gleich=" + gleich + "; Grau+Alpha: " + d2.length + " Byte, Farbtyp="
                + pngFarbtyp(d2) + ", gleich=" + gleich2;
    }

    private static String pngPalette() throws Exception {
        int w = 320;
        int h = 240;
        IndexColorModel cm = palette(256, true);
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, cm);
        WritableRaster r = b.getRaster();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                r.setSample(x, y, 0, (x + y * 3) & 0xFF);
            }
        }
        byte[] d = schreiben(b, "png", -1, false, null);
        BufferedImage z = lesen(d);
        boolean gleich = gleichRgb(b, z);
        boolean trns = enthaelt(d, "tRNS");
        boolean ok = gleich && trns && pngFarbtyp(d) == 3;
        return (ok ? "OK|" : "FEHLER|") + d.length + " Byte, Farbtyp=" + pngFarbtyp(d) + ", tRNS="
                + trns + ", gelesen typ=" + (z == null ? -1 : z.getType()) + ", farbgleich=" + gleich;
    }

    private static String pngAdam7() throws Exception {
        int w = 333;
        int h = 251;
        BufferedImage b = rgb(testbild(w, h), w, h, true);
        byte[] d = schreiben(b, "png", -1, true, null);
        BufferedImage z = lesen(d);
        int interlace = d.length > 28 ? d[28] : -1;
        boolean gleich = gleichRgb(b, z);
        boolean ok = gleich && interlace == 1;
        return (ok ? "OK|" : "FEHLER|") + d.length + " Byte, Interlace-Byte=" + interlace
                + ", pixelgleich=" + gleich;
    }

    private static String pngKleineTiefe() throws Exception {
        StringBuilder sb = new StringBuilder();
        boolean ok = true;
        int[] tiefen = {1, 2, 4};
        for (int t : tiefen) {
            int w = 97;
            int h = 61;
            int n = 1 << t;
            IndexColorModel cm = palette(n, false, t);
            BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY, cm);
            WritableRaster r = b.getRaster();
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    r.setSample(x, y, 0, (x / 3 + y) % n);
                }
            }
            byte[] d = schreiben(b, "png", -1, false, null);
            BufferedImage z = lesen(d);
            int tiefe = d.length > 24 ? d[24] : -1;
            boolean gleich = gleichRgb(b, z);
            ok &= gleich && tiefe == t;
            sb.append(t).append(" Bit: ").append(d.length).append(" Byte, Tiefe im IHDR=")
                    .append(tiefe).append(", gleich=").append(gleich).append("; ");
        }
        return (ok ? "OK|" : "FEHLER|") + sb;
    }

    private static String gifPalette(boolean zeilensprung) throws Exception {
        int w = 320;
        int h = 240;
        IndexColorModel cm = paletteMitTransparenz(256, 7);
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, cm);
        WritableRaster r = b.getRaster();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                r.setSample(x, y, 0, (x * 7 + y) & 0xFF);
            }
        }
        byte[] d = schreiben(b, "gif", -1, zeilensprung, null);
        BufferedImage z = lesen(d);
        boolean gleich = gleichRgb(b, z);
        int bild = gifBildbeschreibung(d);
        boolean il = bild >= 0 && (d[bild + 9] & 0x40) != 0;
        boolean trans = gifTransparenz(d);
        boolean ok = gleich && il == zeilensprung && trans;
        return (ok ? "OK|" : "FEHLER|") + d.length + " Byte, Zeilensprung=" + il
                + ", transparenter Index=" + trans + ", farbgleich=" + gleich;
    }

    private static String gifAusRgb() throws Exception {
        int w = 320;
        int h = 240;
        BufferedImage b = rgb(testbild(w, h), w, h, false);
        byte[] d = schreiben(b, "gif", -1, false, null);
        BufferedImage z = lesen(d);
        return "INFO|ImageIO quantisiert selbst: " + d.length + " Byte, gelesen typ="
                + (z == null ? -1 : z.getType()) + ", Farben=" + farben(z) + ", Abw=" + abweichung(b, z);
    }

    private static String bmpArten() throws Exception {
        StringBuilder sb = new StringBuilder();
        boolean ok = true;
        int w = 101;
        int h = 67;
        BufferedImage b24 = rgb(testbild(w, h), w, h, false);
        byte[] d = schreiben(b24, "bmp", -1, false, null);
        boolean g = gleichRgb(b24, lesen(d));
        ok &= g;
        sb.append("24 Bit: ").append(d.length).append(" Byte, gleich=").append(g).append("; ");
        int[] tiefen = {1, 4, 8};
        for (int t : tiefen) {
            int n = 1 << t;
            IndexColorModel cm = palette(n, false, t);
            BufferedImage b = t == 8
                    ? new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, cm)
                    : new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY, cm);
            WritableRaster r = b.getRaster();
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    r.setSample(x, y, 0, (x + 2 * y) % n);
                }
            }
            byte[] dd = schreiben(b, "bmp", -1, false, null);
            int bpp = dd.length > 29 ? ((dd[28] & 0xFF) | ((dd[29] & 0xFF) << 8)) : -1;
            boolean gg = gleichRgb(b, lesen(dd));
            ok &= gg && bpp == t;
            sb.append(t).append(" Bit: ").append(dd.length).append(" Byte, biBitCount=").append(bpp)
                    .append(", gleich=").append(gg).append("; ");
        }
        BufferedImage b32 = rgb(testbild(w, h), w, h, true);
        try {
            byte[] dd = schreiben(b32, "bmp", -1, false, null);
            int bpp = dd.length > 29 ? ((dd[28] & 0xFF) | ((dd[29] & 0xFF) << 8)) : -1;
            sb.append("ARGB: ").append(dd.length).append(" Byte, biBitCount=").append(bpp)
                    .append(", alpha gelesen=").append(lesen(dd) != null && lesen(dd).getColorModel().hasAlpha());
        } catch (Exception e) {
            sb.append("ARGB: ").append(e);
        }
        return (ok ? "OK|" : "FEHLER|") + sb;
    }

    private static String bmpRle() throws Exception {
        StringBuilder sb = new StringBuilder();
        boolean ok = true;
        int w = 160;
        int h = 90;
        int[] tiefen = {4, 8};
        for (int t : tiefen) {
            int n = 1 << t;
            IndexColorModel cm = palette(n, false, t);
            BufferedImage b = t == 8
                    ? new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, cm)
                    : new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY, cm);
            WritableRaster r = b.getRaster();
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    r.setSample(x, y, 0, ((x / 10) + (y / 15)) % n);
                }
            }
            String typ = t == 8 ? "BI_RLE8" : "BI_RLE4";
            try {
                byte[] d = schreiben(b, "bmp", -1, false, typ);
                int comp = d.length > 33 ? (d[30] & 0xFF) : -1;
                boolean g = gleichRgb(b, lesen(d));
                ok &= g && comp == (t == 8 ? 1 : 2);
                sb.append(typ).append(": ").append(d.length).append(" Byte, biCompression=").append(comp)
                        .append(", gleich=").append(g).append("; ");
            } catch (Exception e) {
                ok = false;
                sb.append(typ).append(": ").append(e).append("; ");
            }
        }
        return (ok ? "OK|" : "FEHLER|") + sb;
    }

    private static String bmpObenUnten() throws Exception {
        int w = 101;
        int h = 67;
        BufferedImage b = rgb(testbild(w, h), w, h, false);
        ImageWriter wr = ImageIO.getImageWritersByFormatName("bmp").next();
        ImageWriteParam p = wr.getDefaultWriteParam();
        Method m = p.getClass().getMethod("setTopDown", boolean.class);
        m.invoke(p, Boolean.TRUE);
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        MemoryCacheImageOutputStream out = new MemoryCacheImageOutputStream(bos);
        wr.setOutput(out);
        wr.write(null, new IIOImage(b, null, null), p);
        out.close();
        wr.dispose();
        byte[] d = bos.toByteArray();
        int hoehe = (d[22] & 0xFF) | ((d[23] & 0xFF) << 8) | ((d[24] & 0xFF) << 16) | (d[25] << 24);
        boolean g = gleichRgb(b, lesen(d));
        boolean ok = g && hoehe == -h;
        return (ok ? "OK|" : "FEHLER|") + d.length + " Byte, biHeight=" + hoehe + ", gleich=" + g;
    }

    private static String wbmp() throws Exception {
        int w = 123;
        int h = 45;
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY);
        WritableRaster r = b.getRaster();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                r.setSample(x, y, 0, ((x * x + y * 3) / 7) & 1);
            }
        }
        byte[] d = schreiben(b, "wbmp", -1, false, null);
        boolean g = gleichRgb(b, lesen(d));
        return (g ? "OK|" : "FEHLER|") + d.length + " Byte, gleich=" + g;
    }

    private static String deflater() {
        int w = 1280;
        int h = 720;
        int[] px = testbild(w, h);
        byte[] roh = new byte[w * h * 3];
        for (int i = 0; i < px.length; i++) {
            roh[i * 3] = (byte) (px[i] >> 16);
            roh[i * 3 + 1] = (byte) (px[i] >> 8);
            roh[i * 3 + 2] = (byte) px[i];
        }
        StringBuilder sb = new StringBuilder();
        int[] stufen = {1, 6, 9};
        for (int s : stufen) {
            long t0 = System.nanoTime();
            Deflater d = new Deflater(s);
            d.setInput(roh);
            d.finish();
            byte[] puffer = new byte[65536];
            long summe = 0;
            while (!d.finished()) {
                summe += d.deflate(puffer);
            }
            d.end();
            sb.append("Stufe ").append(s).append(": ").append(roh.length).append(" -> ").append(summe)
                    .append(" Byte, ").append(ms(t0)).append(" ms; ");
        }
        return "OK|" + sb;
    }

    // ------------------------------------------------------------ Rechenzeit

    private static String zeiten(int art) {
        StringBuilder sb = new StringBuilder();
        long summe = 0;
        for (int lauf = 1; lauf <= 3; lauf++) {
            long t0 = System.nanoTime();
            long pruef;
            if (art == 1) {
                pruef = flaechenmittel(1920, 1080, 160, 90) + flaechenmittel(1920, 1080, 1280, 720);
            } else if (art == 2) {
                pruef = drehen(1280, 720, 17.0);
            } else if (art == 3) {
                pruef = fehlerdiffusion(640, 480);
            } else {
                pruef = faltung(1280, 720);
            }
            long t = ms(t0);
            summe += pruef;
            sb.append("Lauf ").append(lauf).append(": ").append(t).append(" ms; ");
        }
        String was;
        if (art == 1) {
            was = "1920x1080 -> 160x90 und -> 1280x720 (Flaechenmittel)";
        } else if (art == 2) {
            was = "1280x720 um 17 Grad (bilinear)";
        } else if (art == 3) {
            was = "640x480 Fehlerdiffusion auf 256 Farben";
        } else {
            was = "1280x720 Faltung 3x3";
        }
        return "OK|" + was + ": " + sb + "Pruefwert " + (summe & 0xFFFF);
    }

    private static long flaechenmittel(int w, int h, int zw, int zh) {
        int[] q = testbild(w, h);
        int[] z = new int[zw * zh];
        long zx = w;
        long zy = h;
        for (int y = 0; y < zh; y++) {
            long y0 = (long) y * zy;
            long y1 = y0 + zy;
            for (int x = 0; x < zw; x++) {
                long x0 = (long) x * zx;
                long x1 = x0 + zx;
                long r = 0;
                long g = 0;
                long b = 0;
                long gew = 0;
                for (long sy = y0 / zh; sy * zh < y1; sy++) {
                    long oy = Math.min(y1, (sy + 1) * zh) - Math.max(y0, sy * zh);
                    if (oy <= 0) {
                        continue;
                    }
                    for (long sx = x0 / zw; sx * zw < x1; sx++) {
                        long ox = Math.min(x1, (sx + 1) * zw) - Math.max(x0, sx * zw);
                        if (ox <= 0) {
                            continue;
                        }
                        long f = ox * oy;
                        int p = q[(int) sy * w + (int) sx];
                        r += f * ((p >> 16) & 0xFF);
                        g += f * ((p >> 8) & 0xFF);
                        b += f * (p & 0xFF);
                        gew += f;
                    }
                }
                z[y * zw + x] = (int) ((r + gew / 2) / gew) << 16 | (int) ((g + gew / 2) / gew) << 8
                        | (int) ((b + gew / 2) / gew);
            }
        }
        long s = 0;
        for (int v : z) {
            s += v;
        }
        return s;
    }

    private static long drehen(int w, int h, double grad) {
        int[] q = testbild(w, h);
        double a = Math.toRadians(grad);
        double cos = Math.cos(a);
        double sin = Math.sin(a);
        int zw = (int) Math.ceil(Math.abs(w * cos) + Math.abs(h * sin));
        int zh = (int) Math.ceil(Math.abs(w * sin) + Math.abs(h * cos));
        int[] z = new int[zw * zh];
        double cx = w / 2.0;
        double cy = h / 2.0;
        double zcx = zw / 2.0;
        double zcy = zh / 2.0;
        for (int y = 0; y < zh; y++) {
            for (int x = 0; x < zw; x++) {
                double dx = x + 0.5 - zcx;
                double dy = y + 0.5 - zcy;
                double sx = cos * dx + sin * dy + cx - 0.5;
                double sy = -sin * dx + cos * dy + cy - 0.5;
                int ix = (int) Math.floor(sx);
                int iy = (int) Math.floor(sy);
                if (ix < 0 || iy < 0 || ix + 1 >= w || iy + 1 >= h) {
                    continue;
                }
                int fx = (int) ((sx - ix) * 256);
                int fy = (int) ((sy - iy) * 256);
                int p00 = q[iy * w + ix];
                int p10 = q[iy * w + ix + 1];
                int p01 = q[(iy + 1) * w + ix];
                int p11 = q[(iy + 1) * w + ix + 1];
                int v = 0;
                for (int k = 0; k < 24; k += 8) {
                    int c00 = (p00 >> k) & 0xFF;
                    int c10 = (p10 >> k) & 0xFF;
                    int c01 = (p01 >> k) & 0xFF;
                    int c11 = (p11 >> k) & 0xFF;
                    int o = c00 * (256 - fx) + c10 * fx;
                    int u = c01 * (256 - fx) + c11 * fx;
                    int c = (o * (256 - fy) + u * fy + 32768) >> 16;
                    v |= c << k;
                }
                z[y * zw + x] = v;
            }
        }
        long s = 0;
        for (int v : z) {
            s += v;
        }
        return s;
    }

    private static long fehlerdiffusion(int w, int h) {
        int[] q = testbild(w, h);
        int[] pal = new int[256];
        for (int i = 0; i < 256; i++) {
            int r = (i >> 5) & 7;
            int g = (i >> 2) & 7;
            int b = i & 3;
            pal[i] = (r * 255 / 7) << 16 | (g * 255 / 7) << 8 | (b * 255 / 3);
        }
        int[] fr = new int[(w + 2) * 2];
        int[] fg = new int[(w + 2) * 2];
        int[] fb = new int[(w + 2) * 2];
        byte[] z = new byte[w * h];
        for (int y = 0; y < h; y++) {
            int a = (y & 1) * (w + 2);
            int n = ((y + 1) & 1) * (w + 2);
            for (int i = 0; i < w + 2; i++) {
                fr[n + i] = 0;
                fg[n + i] = 0;
                fb[n + i] = 0;
            }
            for (int x = 0; x < w; x++) {
                int p = q[y * w + x];
                int r = klemme(((p >> 16) & 0xFF) + fr[a + x + 1] / 16);
                int g = klemme(((p >> 8) & 0xFF) + fg[a + x + 1] / 16);
                int b = klemme((p & 0xFF) + fb[a + x + 1] / 16);
                int best = 0;
                int bestD = Integer.MAX_VALUE;
                for (int i = 0; i < 256; i++) {
                    int c = pal[i];
                    int dr = r - ((c >> 16) & 0xFF);
                    int dg = g - ((c >> 8) & 0xFF);
                    int db = b - (c & 0xFF);
                    int d = dr * dr + dg * dg + db * db;
                    if (d < bestD) {
                        bestD = d;
                        best = i;
                    }
                }
                z[y * w + x] = (byte) best;
                int c = pal[best];
                int er = r - ((c >> 16) & 0xFF);
                int eg = g - ((c >> 8) & 0xFF);
                int eb = b - (c & 0xFF);
                fr[a + x + 2] += er * 7;
                fg[a + x + 2] += eg * 7;
                fb[a + x + 2] += eb * 7;
                fr[n + x] += er * 3;
                fg[n + x] += eg * 3;
                fb[n + x] += eb * 3;
                fr[n + x + 1] += er * 5;
                fg[n + x + 1] += eg * 5;
                fb[n + x + 1] += eb * 5;
                fr[n + x + 2] += er;
                fg[n + x + 2] += eg;
                fb[n + x + 2] += eb;
            }
        }
        long s = 0;
        for (byte v : z) {
            s += v & 0xFF;
        }
        return s;
    }

    private static long faltung(int w, int h) {
        int[] q = testbild(w, h);
        int[] z = new int[w * h];
        int[] k = {0, -1, 0, -1, 5, -1, 0, -1, 0};
        for (int y = 1; y < h - 1; y++) {
            for (int x = 1; x < w - 1; x++) {
                int v = 0;
                for (int s = 0; s < 24; s += 8) {
                    int sum = 0;
                    int i = 0;
                    for (int dy = -1; dy <= 1; dy++) {
                        for (int dx = -1; dx <= 1; dx++) {
                            sum += k[i++] * ((q[(y + dy) * w + x + dx] >> s) & 0xFF);
                        }
                    }
                    v |= klemme(sum) << s;
                }
                z[y * w + x] = v;
            }
        }
        long s = 0;
        for (int v : z) {
            s += v;
        }
        return s;
    }

    private static int klemme(int v) {
        return v < 0 ? 0 : (v > 255 ? 255 : v);
    }

    // ------------------------------------------------------------ Schriften

    private static String schriften() {
        StringBuilder sb = new StringBuilder();
        try {
            String[] f = GraphicsEnvironment.getLocalGraphicsEnvironment().getAvailableFontFamilyNames();
            sb.append(f.length).append(" Familien");
            for (int i = 0; i < f.length && i < 12; i++) {
                sb.append(i == 0 ? ": " : ", ").append(f[i]);
            }
        } catch (Throwable t) {
            sb.append("Liste: ").append(t);
        }
        try {
            BufferedImage b = new BufferedImage(200, 40, BufferedImage.TYPE_INT_RGB);
            java.awt.Graphics2D g = b.createGraphics();
            g.setFont(new java.awt.Font("SansSerif", java.awt.Font.PLAIN, 24));
            g.drawString("Moin", 5, 30);
            g.dispose();
            int gesetzt = 0;
            for (int y = 0; y < 40; y++) {
                for (int x = 0; x < 200; x++) {
                    if ((b.getRGB(x, y) & 0xFFFFFF) != 0) {
                        gesetzt++;
                    }
                }
            }
            sb.append("; drawString SansSerif: ").append(gesetzt).append(" Pixel gesetzt");
        } catch (Throwable t) {
            sb.append("; drawString: ").append(t);
        }
        return "INFO|" + sb;
    }

    // ------------------------------------------------------------ Hilfen

    /** Verlauf mit Kreisen und Rauschen, ARGB, deterministisch. */
    static int[] testbild(int w, int h) {
        int[] px = new int[w * h];
        long s = 12345;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                s = s * 6364136223846793005L + 1442695040888963407L;
                int rausch = (int) ((s >>> 59) & 15) - 8;
                int r = (x * 255) / Math.max(1, w - 1);
                int g = (y * 255) / Math.max(1, h - 1);
                int b = ((x + y) * 255) / Math.max(1, w + h - 2);
                int dx = x - w / 3;
                int dy = y - h / 2;
                if (dx * dx + dy * dy < (h / 4) * (h / 4)) {
                    r = 230;
                    g = 60;
                    b = 40;
                }
                dx = x - (2 * w) / 3;
                if (dx * dx + dy * dy < (h / 5) * (h / 5)) {
                    r = 20;
                    g = 90;
                    b = 200;
                }
                int a = 64 + ((x + y) * 191) / Math.max(1, w + h - 2);
                px[y * w + x] = a << 24 | klemme(r + rausch) << 16 | klemme(g + rausch) << 8 | klemme(b + rausch);
            }
        }
        return px;
    }

    private static BufferedImage rgb(int[] px, int w, int h, boolean alpha) {
        BufferedImage b = new BufferedImage(w, h, alpha ? BufferedImage.TYPE_INT_ARGB : BufferedImage.TYPE_INT_RGB);
        b.setRGB(0, 0, w, h, px, 0, w);
        return b;
    }

    private static BufferedImage grau(int[] px, int w, int h) {
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_GRAY);
        WritableRaster r = b.getRaster();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                r.setSample(x, y, 0, (px[y * w + x] >> 8) & 0xFF);
            }
        }
        return b;
    }

    private static IndexColorModel palette(int n, boolean alpha) {
        return palette(n, alpha, 8);
    }

    private static IndexColorModel palette(int n, boolean alpha, int bits) {
        byte[] r = new byte[n];
        byte[] g = new byte[n];
        byte[] b = new byte[n];
        byte[] a = new byte[n];
        for (int i = 0; i < n; i++) {
            r[i] = (byte) ((i * 37) & 0xFF);
            g[i] = (byte) ((i * 91 + 17) & 0xFF);
            b[i] = (byte) ((255 - i * 13) & 0xFF);
            a[i] = (byte) (alpha ? (i % 5 == 0 ? 0 : (i % 3 == 0 ? 128 : 255)) : 255);
        }
        return alpha ? new IndexColorModel(bits, n, r, g, b, a) : new IndexColorModel(bits, n, r, g, b);
    }

    private static IndexColorModel paletteMitTransparenz(int n, int trans) {
        byte[] r = new byte[n];
        byte[] g = new byte[n];
        byte[] b = new byte[n];
        for (int i = 0; i < n; i++) {
            r[i] = (byte) ((i * 37) & 0xFF);
            g[i] = (byte) ((i * 91 + 17) & 0xFF);
            b[i] = (byte) ((255 - i * 13) & 0xFF);
        }
        return new IndexColorModel(8, n, r, g, b, trans);
    }

    private static byte[] schreiben(BufferedImage b, String format, float qualitaet, boolean progressiv,
            String kompression) throws Exception {
        ImageWriter w = ImageIO.getImageWritersByFormatName(format).next();
        ImageWriteParam p = w.getDefaultWriteParam();
        if (qualitaet >= 0 || kompression != null) {
            p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
            if (kompression != null) {
                p.setCompressionType(kompression);
            } else if (p.getCompressionTypes() != null && p.getCompressionType() == null) {
                p.setCompressionType(p.getCompressionTypes()[0]);
            }
            if (qualitaet >= 0) {
                p.setCompressionQuality(qualitaet);
            }
        }
        if (progressiv) {
            p.setProgressiveMode(ImageWriteParam.MODE_DEFAULT);
        } else if (p.canWriteProgressive()) {
            p.setProgressiveMode(ImageWriteParam.MODE_DISABLED);
        }
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        MemoryCacheImageOutputStream out = new MemoryCacheImageOutputStream(bos);
        w.setOutput(out);
        w.write(null, new IIOImage(b, null, null), p);
        out.close();
        w.dispose();
        return bos.toByteArray();
    }

    private static BufferedImage lesen(byte[] d) throws Exception {
        return ImageIO.read(new ByteArrayInputStream(d));
    }

    private static boolean gleichRgb(BufferedImage a, BufferedImage b) {
        if (a == null || b == null || a.getWidth() != b.getWidth() || a.getHeight() != b.getHeight()) {
            return false;
        }
        for (int y = 0; y < a.getHeight(); y++) {
            for (int x = 0; x < a.getWidth(); x++) {
                int p = a.getRGB(x, y);
                int q = b.getRGB(x, y);
                if (p != q && !((p >>> 24) == 0 && (q >>> 24) == 0)) {
                    return false;
                }
            }
        }
        return true;
    }

    private static boolean gleichProben(BufferedImage a, BufferedImage b) {
        if (a == null || b == null || a.getWidth() != b.getWidth() || a.getHeight() != b.getHeight()) {
            return false;
        }
        Raster ra = a.getRaster();
        Raster rb = b.getRaster();
        if (ra.getNumBands() != rb.getNumBands()) {
            return false;
        }
        for (int k = 0; k < ra.getNumBands(); k++) {
            int[] pa = ra.getSamples(0, 0, a.getWidth(), a.getHeight(), k, (int[]) null);
            int[] pb = rb.getSamples(0, 0, a.getWidth(), a.getHeight(), k, (int[]) null);
            if (!java.util.Arrays.equals(pa, pb)) {
                return false;
            }
        }
        return true;
    }

    private static String abweichung(BufferedImage a, BufferedImage b) {
        if (a == null || b == null) {
            return "-";
        }
        long s = 0;
        long n = 0;
        for (int y = 0; y < a.getHeight(); y++) {
            for (int x = 0; x < a.getWidth(); x++) {
                int p = a.getRGB(x, y);
                int q = b.getRGB(x, y);
                for (int k = 0; k < 24; k += 8) {
                    s += Math.abs(((p >> k) & 0xFF) - ((q >> k) & 0xFF));
                    n++;
                }
            }
        }
        return String.valueOf(Math.round(s * 100.0 / n) / 100.0);
    }

    private static int farben(BufferedImage b) {
        if (b == null) {
            return -1;
        }
        java.util.HashSet<Integer> s = new java.util.HashSet<Integer>();
        for (int y = 0; y < b.getHeight(); y++) {
            for (int x = 0; x < b.getWidth(); x++) {
                s.add(b.getRGB(x, y));
            }
        }
        return s.size();
    }

    private static int pngFarbtyp(byte[] d) {
        return d.length > 25 ? d[25] : -1;
    }

    private static boolean enthaelt(byte[] d, String kennung) {
        byte[] k = kennung.getBytes();
        for (int i = 0; i + k.length <= d.length; i++) {
            boolean ja = true;
            for (int j = 0; j < k.length && ja; j++) {
                ja = d[i + j] == k[j];
            }
            if (ja) {
                return true;
            }
        }
        return false;
    }

    private static int sofKomponenten(byte[] d) {
        for (int i = 2; i + 9 < d.length; i++) {
            if ((d[i] & 0xFF) == 0xFF) {
                int m = d[i + 1] & 0xFF;
                if (m == 0xC0 || m == 0xC1 || m == 0xC2) {
                    return d[i + 9] & 0xFF;
                }
            }
        }
        return -1;
    }

    /** Versatz der ersten Bildbeschreibung (0x2C), -1 wenn keine. */
    private static int gifBildbeschreibung(byte[] d) {
        int i = 13;
        int lsd = d[10] & 0xFF;
        if ((lsd & 0x80) != 0) {
            i += 3 * (1 << ((lsd & 7) + 1));
        }
        while (i < d.length) {
            int b = d[i] & 0xFF;
            if (b == 0x2C) {
                return i;
            }
            if (b == 0x21) {
                i += 2;
                while (i < d.length && (d[i] & 0xFF) != 0) {
                    i += (d[i] & 0xFF) + 1;
                }
                i++;
            } else {
                return -1;
            }
        }
        return -1;
    }

    private static boolean gifTransparenz(byte[] d) {
        for (int i = 13; i + 3 < d.length; i++) {
            if ((d[i] & 0xFF) == 0x21 && (d[i + 1] & 0xFF) == 0xF9 && (d[i + 2] & 0xFF) == 4) {
                return (d[i + 3] & 1) != 0;
            }
        }
        return false;
    }

    private static long ms(long t0) {
        return (System.nanoTime() - t0) / 1000000L;
    }

    /** Aufruf ausserhalb der Datenbank zum Vergleich. */
    public static void main(String[] args) {
        String[] ids = {"U1", "U2", "S1", "S2", "S3", "S4", "S5", "S6", "S7", "S8", "S9", "S10", "S11",
            "S12", "S13", "S14", "S15", "S16", "S17", "R1", "R2", "R3", "R4", "F1", "U3"};
        for (String id : ids) {
            System.out.println(id + "  " + lauf(id));
        }
    }
}
/

COLUMN name FORMAT A30
COLUMN zeile FORMAT 9999
COLUMN text FORMAT A150 WORD_WRAPPED
SELECT name, line AS zeile, text
  FROM user_errors
 WHERE name = 'com/dan/orddemo/Inventar5'
 ORDER BY sequence;

CREATE OR REPLACE FUNCTION inventar5_lauf(p_id VARCHAR2) RETURN VARCHAR2
AS LANGUAGE JAVA NAME 'com.dan.orddemo.Inventar5.lauf(java.lang.String) return java.lang.String';
/

PROMPT
PROMPT === 2 Proben ===
DECLARE
  l_ok   PLS_INTEGER := 0;
  l_fehl PLS_INTEGER := 0;
  l_info PLS_INTEGER := 0;
  l_t0   TIMESTAMP := SYSTIMESTAMP;

  -- Text in Stuecken an "; " umbrechen
  PROCEDURE ausgeben(p_kopf VARCHAR2, p_text VARCHAR2) IS
    l_rest  VARCHAR2(32767) := p_text;
    l_zeile VARCHAR2(32767) := p_kopf;
    l_teil  VARCHAR2(32767);
    l_pos   PLS_INTEGER;
  BEGIN
    WHILE l_rest IS NOT NULL LOOP
      l_pos := INSTR(l_rest, '; ');
      IF l_pos = 0 THEN
        l_teil := l_rest;
        l_rest := NULL;
      ELSE
        l_teil := SUBSTR(l_rest, 1, l_pos);
        l_rest := SUBSTR(l_rest, l_pos + 2);
      END IF;
      IF LENGTH(l_zeile) + LENGTH(l_teil) > 200 AND LENGTH(l_zeile) > 64 THEN
        DBMS_OUTPUT.PUT_LINE(l_zeile);
        l_zeile := RPAD(' ', 64);
      END IF;
      l_zeile := l_zeile || l_teil || ' ';
      WHILE LENGTH(l_zeile) > 210 LOOP
        DBMS_OUTPUT.PUT_LINE(SUBSTR(l_zeile, 1, 210));
        l_zeile := RPAD(' ', 64) || SUBSTR(l_zeile, 211);
      END LOOP;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(RTRIM(l_zeile));
  END ausgeben;

  -- p_ok: TRUE = OK, FALSE = FEHLER, NULL = INFO
  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_text VARCHAR2) IS
    l_status VARCHAR2(10) := CASE WHEN p_ok THEN 'OK' WHEN NOT p_ok THEN 'FEHLER' ELSE 'INFO' END;
  BEGIN
    IF p_ok THEN
      l_ok := l_ok + 1;
    ELSIF NOT p_ok THEN
      l_fehl := l_fehl + 1;
    ELSE
      l_info := l_info + 1;
    END IF;
    ausgeben(RPAD(p_bereich, 10) || RPAD(p_test, 46) || RPAD(l_status, 8),
             NVL(REPLACE(p_text, CHR(10), ' '), '-'));
  END melde;

  PROCEDURE probe(p_bereich VARCHAR2, p_id VARCHAR2, p_test VARCHAR2) IS
    l_r      VARCHAR2(32767);
    l_status VARCHAR2(10);
  BEGIN
    l_r := inventar5_lauf(p_id);
    l_status := SUBSTR(l_r, 1, INSTR(l_r, '|') - 1);
    melde(p_bereich, p_test,
          CASE l_status WHEN 'OK' THEN TRUE WHEN 'FEHLER' THEN FALSE ELSE NULL END,
          SUBSTR(l_r, INSTR(l_r, '|') + 1));
  EXCEPTION
    WHEN OTHERS THEN
      melde(p_bereich, p_test, FALSE, SQLERRM);
  END probe;
BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('BEREICH', 10) || RPAD('TEST', 46) || RPAD('STATUS', 8) || 'MELDUNG');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 120, '-'));
  probe('UMGEBUNG',  'U1',  'Java-Umgebung');
  probe('UMGEBUNG',  'U2',  'Speichergrenzen der OJVM');
  probe('SCHREIBEN', 'S1',  'ImageIO-Schreiber und Parameter');
  probe('SCHREIBEN', 'S2',  'JPEG 1280x720, Qualitaet 0.25 bis 0.95');
  probe('SCHREIBEN', 'S3',  'JPEG progressiv');
  probe('SCHREIBEN', 'S4',  'JPEG Grau (eine Komponente)');
  probe('SCHREIBEN', 'S5',  'PNG RGBA, pixelgleich zurueck');
  probe('SCHREIBEN', 'S6',  'PNG Grau und Grau+Alpha');
  probe('SCHREIBEN', 'S7',  'PNG Palette mit Alpha (tRNS)');
  probe('SCHREIBEN', 'S8',  'PNG Adam7 (progressiv)');
  probe('SCHREIBEN', 'S9',  'PNG Palette 1, 2 und 4 Bit');
  probe('SCHREIBEN', 'S10', 'GIF Palette, transparenter Index');
  probe('SCHREIBEN', 'S11', 'GIF mit Zeilensprung');
  probe('SCHREIBEN', 'S12', 'GIF aus RGB (ImageIO quantisiert)');
  probe('SCHREIBEN', 'S13', 'BMP 24, 8, 4, 1 Bit und ARGB');
  probe('SCHREIBEN', 'S14', 'BMP RLE4 und RLE8');
  probe('SCHREIBEN', 'S15', 'BMP von oben (topDown)');
  probe('SCHREIBEN', 'S16', 'WBMP');
  probe('SCHREIBEN', 'S17', 'Deflater (java.util.zip) 2,7 MB');
  probe('RECHNEN',   'R1',  'Flaechenmittel');
  probe('RECHNEN',   'R2',  'Drehung bilinear');
  probe('RECHNEN',   'R3',  'Fehlerdiffusion');
  probe('RECHNEN',   'R4',  'Faltung 3x3');
  probe('RECHNEN',   'R1',  'Flaechenmittel, 2. Aufruf');
  probe('SCHRIFT',   'F1',  'Schriften der OJVM');
  probe('SPEICHER',  'U3',  'Speicherprobe bis 64 Mio. Pixel');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 120, '-'));
  DBMS_OUTPUT.PUT_LINE('Proben: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info || '   Dauer: ' ||
                       ROUND(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) +
                             60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 1) || ' s' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Inventar bestanden' END);
END;
/

PROMPT
PROMPT === 3 Archiv: Bildgroessen (leer, wenn das Archiv nicht geladen ist) ===
COLUMN quelle  FORMAT A10
COLUMN format  FORMAT A8
COLUMN anzahl  FORMAT 999
COLUMN breite  FORMAT 99999
COLUMN hoehe   FORMAT 99999
COLUMN mpx     FORMAT 990.99
SELECT 'KA_BILD' AS quelle, b.bild.fileFormat AS format, COUNT(*) AS anzahl,
       MAX(b.bild.width) AS breite, MAX(b.bild.height) AS hoehe,
       ROUND(MAX(b.bild.width * b.bild.height) / 1e6, 2) AS mpx
  FROM ka_bild b
 GROUP BY b.bild.fileFormat
UNION ALL
SELECT 'KA_VIDEO', v.standbild.fileFormat, COUNT(*),
       MAX(v.standbild.width), MAX(v.standbild.height),
       ROUND(MAX(v.standbild.width * v.standbild.height) / 1e6, 2)
  FROM ka_video v
 WHERE v.standbild IS NOT NULL
 GROUP BY v.standbild.fileFormat
 ORDER BY 1, 2;

PROMPT
PROMPT === 4 Aufraeumen ===
PROMPT     Erst die Java-Sitzung beenden: eine Klasse, die in der Sitzung geladen
PROMPT     ist, laesst sich nicht entfernen (ORA-29553, erster Lauf am 21.12.2026).
DROP FUNCTION inventar5_lauf;
SELECT DBMS_JAVA.ENDSESSION_AND_RELATED_STATE AS java_sitzung FROM dual;
DROP JAVA SOURCE "com/dan/orddemo/Inventar5";
SELECT COUNT(*) AS java_reste
  FROM user_objects
 WHERE object_name LIKE 'com/dan/orddemo/%';

SPOOL OFF
