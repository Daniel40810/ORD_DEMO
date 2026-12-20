package com.dan.ordx;

import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.PufferQuelle;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Map;

/**
 * Grenzfaelle der Erkennung, die das Kuestenarchiv nicht abdeckt.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 */
public final class ErkennungsFaelle {

    private static int ok;
    private static int fehler;

    public static void main(String[] args) throws IOException {
        // Text ohne Namen, mit BOM, mit unbekannter Endung
        fall("Text ohne Namen", txt("Moin\nWatt\n"), null, "TXT", "OK", "zeichensatz=US-ASCII", "zeilenende=LF");
        fall("UTF-8 mit BOM, CRLF", cat(b(0xEF, 0xBB, 0xBF), txt("K\u00fcste\r\nDeich\r\n")), "x.txt",
                "TXT", "OK", "zeichensatz=UTF-8", "bom=true", "zeilenende=CRLF");
        fall("UTF-16LE mit BOM", cat(b(0xFF, 0xFE), "Hallo\nWelt\n".getBytes(StandardCharsets.UTF_16LE)),
                "x.txt", "TXT", "OK", "zeichensatz=UTF-16LE", "bom=true");
        fall("windows-1252 (Anfuehrung 0x84/0x93)", cat(txt("Er sagte "), b(0x84), txt("Moin"), b(0x93), txt("\n")),
                "x.txt", "TXT", "OK", "zeichensatz=windows-1252");
        fall("ISO-8859-1 (Umlaut 0xFC)", cat(txt("K"), b(0xFC), txt("ste\n")), "x.csv", "CSV", "OK",
                "zeichensatz=ISO-8859-1");
        fall("Zeilenende gemischt", txt("a\nb\r\nc\n"), "x.txt", "TXT", "OK", "zeilenende=GEMISCHT");
        fall("Text mit unbekannter Endung", txt("# Liesmich\n"), "README.md", "TXT", "WARNUNG");
        fall("Text ohne Endung", txt("Notiz\n"), "NOTIZ", "TXT", "WARNUNG");
        fall("Text mit Endung .jpg", txt("kein Bild\n"), "bild.jpg", null, "FEHLER", "mime=text/plain");
        fall("Binaer mit .txt", b(0, 1, 2, 3, 0, 0, 0x10, 0x11), "x.txt", null, "FEHLER");

        // XML-Familie und HTML
        fall("XML ohne Deklaration, Endung xml", txt("<daten><a/></daten>"), "x.xml", "XML", "OK", "zeichensatz=UTF-8");
        fall("GPX mit Namensraum-Praefix", txt("<?xml version=\"1.0\"?>\n<!-- Spur -->\n<g:gpx xmlns:g=\"x\"/>"),
                "x.xml", "GPX", "OK");
        fall("XHTML", txt("<?xml version=\"1.0\" encoding=\"UTF-8\"?><!DOCTYPE html [ <!ENTITY a \"b\"> ]><html/>"),
                "x.xhtml", "HTML", "OK");
        fall("HTML in .txt", txt("<!DOCTYPE html><html><body>x</body></html>"), "seite.txt", "HTML", "WARNUNG");
        fall("HTML erklaert UTF-8, Inhalt Latin-1",
                cat(txt("<html><head><meta charset=\"utf-8\"></head><body>K"), b(0xFC), txt("ste</body></html>")),
                "x.html", "HTML", "WARNUNG", "zeichensatz=UTF-8");
        fall("XML erklaert ISO-8859-1", cat(txt("<?xml version=\"1.0\" encoding=\"iso-8859-1\"?><a>"), b(0xE4),
                txt("</a>")), "x.xml", "XML", "OK", "zeichensatz=ISO-8859-1");
        fall("SVG ist XML-Dokument", txt("<svg xmlns=\"http://www.w3.org/2000/svg\"/>"), "x.svg", "XML", "WARNUNG");
        fall("RTF ohne ansicpg", txt("{\\rtf1\\ansi Moin}"), "x.rtf", "RTF", "OK", "zeichensatz=windows-1252");

        // binaere Formate und Fremdformate
        // seit 3b liest ORDX die Struktur: gueltige Kleinstbilder statt Signatur-Stummel
        fall("PNG ohne Namen", PNG_1X1, null, "PNGF", "OK");
        fall("JPEG mit .jpeg", jpeg1x1(), "x.JPEG", "JFIF", "OK");
        fall("PNG-Stummel (nur Signatur)", b(0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A, 0, 0), null, "PNGF", "FEHLER");
        fall("Netpbm P5 mit .ppm", txt("P5\n2 2\n255\nabcd"), "x.ppm", "PGMF", "WARNUNG");
        fall("Netpbm P1 mit .pnm", txt("P1\n2 2\n0 1\n1 0\n"), "x.pnm", "PNMF", "OK");
        fall("MP3 mit ID3", txt("ID3\u0003\u0000xxxxxxxx"), "lied.mp3", null, "FEHLER", "erkannt=MP3");
        fall("ZIP", b('P', 'K', 3, 4, 0, 0, 0, 0), "x.docx", null, "FEHLER");
        // seit 3c liest ORDX Ton und Film: Stummel aus Kopf und Signatur sind erkannt, aber beschaedigt
        fall("MP4 (ftyp isom), ohne moov", cat(b(0, 0, 0, 0x18), txt("ftypisom"), b(0, 0, 2, 0), txt("isommp41")),
                "x.mp4", "MP4", "FEHLER", "art=VIDEO", "fehlernummer=20704");
        fall("M4A (ftyp M4A), ohne moov", cat(b(0, 0, 0, 0x18), txt("ftypM4A "), b(0, 0, 2, 0), txt("M4A isom")),
                "x.m4a", "MP4", "FEHLER", "art=AUDIO", "mime=audio/mp4");
        fall("3GP bleibt nicht unterstuetzt", cat(b(0, 0, 0, 0x14), txt("ftyp3gp4"), b(0, 0, 2, 0), txt("3gp4")),
                "x.3gp", null, "FEHLER", "erkannt=3GP");
        fall("QuickTime ohne ftyp, moov abgeschnitten", cat(b(0, 0, 0, 0x10), txt("moov"), b(0, 0, 0, 8),
                txt("mvhd")), "x.mov", "MOOV", "FEHLER");
        fall("WebP", cat(txt("RIFF"), b(0x10, 0, 0, 0), txt("WEBPVP8 ")), "x.webp", null, "FEHLER", "erkannt=WebP");
        fall("AIFC ohne COMM", cat(txt("FORM"), b(0, 0, 0, 0x10), txt("AIFCFVER")), "x.aifc", "AIFC", "FEHLER",
                "fehlernummer=20704");
        fall("WAV 8 kHz, 2 Abtastwerte", wav(), "x.wav", "WAVE", "OK", "kompression=MS_PCM", "einzelwerte=2",
                "dauer_ms=0");
        fall("TGA ohne Fusszeile, Endung .tga", b(0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 2, 0, 24, 0,
                1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12), "x.tga", "TGAF", "OK");
        fall("TGA-Kopf ohne Endung bleibt unbekannt", b(0, 0, 2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 2, 0, 2, 0, 24, 0,
                1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12), "x.bin", null, "FEHLER");
        fall("WBMP 8x2", b(0, 0, 8, 2, 0xFF, 0x00), "x.wbmp", "WBMP", "OK");
        fall("PDF erst nach Vorlauf", txt("Vorlauf\n%PDF-1.4\n"), "x.pdf", null, "FEHLER");
        fall("Leer ohne Namen", new byte[0], null, null, "FEHLER");

        // erwartete Art
        artFall("PNG als BILD erwartet", PNG_1X1, "BILD", "OK");
        artFall("WAV als BILD erwartet", cat(txt("RIFF"), b(4, 0, 0, 0), txt("WAVE")), "BILD", "FEHLER");
        artFall("WAV als DOKUMENT erwartet", wav(), "DOKUMENT", "OK");
        artFall("WAV als AUDIO erwartet", wav(), "AUDIO", "OK");

        // Pufferquelle: Bloecke kleiner als der Kopf
        byte[] gross = new byte[300000];
        System.arraycopy(b(0xFF, 0xD8, 0xFF), 0, gross, 0, 3);
        Quelle pq = new PufferQuelle(new ByteQuelle(gross), 1000, 4);
        Ergebnis e = Ordx.analysieren(pq, "x.jpg", Optionen.aus("pruefsumme=ja; tiefe=struktur"));
        pruefe("PufferQuelle 1-KB-Bloecke, Pruefsumme", "JFIF".equals(name(e.format())) && e.wert("sha256") != null,
                e.alsJson());

        // JSON ist reines ASCII
        e = Ordx.analysieren(new ByteQuelle(txt("<html>\u00fc</html>")), "x\u00e4.html");
        String j = e.alsJson();
        boolean ascii = true;
        for (char c : j.toCharArray()) {
            ascii &= c < 0x80;
        }
        pruefe("JSON reines ASCII", ascii, j);

        System.out.println("----------------------------------------");
        System.out.println("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler);
        System.exit(fehler == 0 ? 0 : 1);
    }

    private static void fall(String titel, byte[] daten, String name, String format, String status,
            String... werte) {
        Ergebnis e = Ordx.analysieren(new ByteQuelle(daten), name);
        Map<String, Object> m = e.alsMap();
        boolean gut = eq(format, m.get("format")) && status.equals(m.get("status"));
        for (String w : werte) {
            int p = w.indexOf('=');
            gut &= String.valueOf(m.get(w.substring(0, p))).equals(w.substring(p + 1));
        }
        pruefe(titel, gut, e.alsJson());
    }

    private static void artFall(String titel, byte[] daten, String art, String status) {
        Ergebnis e = Ordx.analysieren(new ByteQuelle(daten), null, Optionen.aus("art=" + art));
        pruefe(titel, status.equals(e.status().name()), e.alsJson());
    }

    private static void pruefe(String titel, boolean gut, String info) {
        if (gut) {
            ok++;
            System.out.println("OK      " + titel);
        } else {
            fehler++;
            System.out.println("FEHLER  " + titel + "\n        " + info);
        }
    }

    private static boolean eq(Object a, Object b) {
        return a == null ? b == null : a.equals(b);
    }

    private static String name(Format f) {
        return f == null ? null : f.name();
    }

    /** Kleinstes gueltiges PNG: 1 x 1 Pixel, Graustufen 8 Bit. */
    private static final byte[] PNG_1X1 = b(
            0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A,
            0, 0, 0, 13, 'I', 'H', 'D', 'R', 0, 0, 0, 1, 0, 0, 0, 1, 8, 0, 0, 0, 0, 0x3A, 0x7E, 0x9B, 0x55,
            0, 0, 0, 10, 'I', 'D', 'A', 'T', 0x78, 0x9C, 0x63, 0x60, 0, 0, 0, 2, 0, 1, 0x48, 0xAF, 0xA4, 0x71,
            0, 0, 0, 0, 'I', 'E', 'N', 'D', 0xAE, 0x42, 0x60, 0x82);

    /** Kleinstes WAV: PCM 16 Bit mono, 8000 Hz, zwei Abtastwerte. */
    private static byte[] wav() {
        return cat(txt("RIFF"), b(40, 0, 0, 0), txt("WAVEfmt "), b(16, 0, 0, 0, 1, 0, 1, 0, 0x40, 0x1F, 0, 0,
                0x80, 0x3E, 0, 0, 2, 0, 16, 0), txt("data"), b(4, 0, 0, 0, 1, 0, 0xFF, 0xFF));
    }

    /** Kleinstes JPEG ueber ImageIO (1 x 1 Pixel). */
    private static byte[] jpeg1x1() throws IOException {
        java.awt.image.BufferedImage b = new java.awt.image.BufferedImage(1, 1,
                java.awt.image.BufferedImage.TYPE_INT_RGB);
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        javax.imageio.ImageIO.write(b, "jpeg", out);
        return out.toByteArray();
    }

    private static byte[] txt(String s) {
        return s.getBytes(StandardCharsets.UTF_8);
    }

    private static byte[] b(int... w) {
        byte[] r = new byte[w.length];
        for (int i = 0; i < w.length; i++) {
            r[i] = (byte) w[i];
        }
        return r;
    }

    private static byte[] cat(byte[]... teile) {
        int n = 0;
        for (byte[] t : teile) {
            n += t.length;
        }
        byte[] r = new byte[n];
        int p = 0;
        for (byte[] t : teile) {
            System.arraycopy(t, 0, r, p, t.length);
            p += t.length;
        }
        return r;
    }
}
