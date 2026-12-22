package com.dan.orddemo.generator.dokument;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Kleiner PDF-1.4-Schreiber ohne fremde Bibliothek: A4-Seiten mit Text in den
 * Standardschriften Helvetica und Helvetica-Bold (WinAnsiEncoding), Linien,
 * Flaechen und JPEG-Bildern (DCTDecode). Infoverzeichnis und optional XMP.
 * Alle Stroeme sind unkomprimiert - so sind die Bytes auf jedem Rechner gleich
 * (zlib kann je nach Java-Installation anders packen).
 */
final class PdfSchreiber {

    static final double BREITE = 595.28;
    static final double HOEHE = 841.89;
    static final double RAND = 62;

    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset WINANSI = Charset.forName("windows-1252");
    private static final Charset LATIN1 = Charset.forName("ISO-8859-1");

    /** Breiten der Helvetica (AFM, 1/1000 em) fuer die Zeichen 32..126. */
    private static final int[] HELVETICA = {
        278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278,
        556, 556, 556, 556, 556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556,
        1015, 667, 667, 722, 722, 667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778,
        667, 778, 722, 667, 611, 722, 667, 944, 667, 667, 611, 278, 278, 278, 469, 556,
        333, 556, 556, 500, 556, 556, 278, 556, 556, 222, 222, 500, 222, 833, 556, 556,
        556, 556, 333, 500, 278, 556, 500, 722, 500, 500, 500, 334, 260, 334, 584
    };

    private final List<byte[]> seitenInhalt = new ArrayList<byte[]>();
    private final List<byte[]> bilder = new ArrayList<byte[]>();
    private final List<int[]> bildMasse = new ArrayList<int[]>();
    private StringBuilder seite;
    /** Alles, was text() auf die Seiten setzt, in dieser Folge (Nachtrag 7c). */
    private final StringBuilder gesetzt = new StringBuilder();

    // ------------------------------------------------------------- Seiten

    void neueSeite() {
        if (seite != null) {
            seitenInhalt.add(seite.toString().getBytes(LATIN1));
        }
        seite = new StringBuilder(8192);
    }

    /** Text an fester Stelle (y von unten). fett: Helvetica-Bold. */
    void text(double x, double y, double groesse, boolean fett, String text) {
        gesetzt.append(text).append('\n');
        seite.append("BT /").append(fett ? "F2" : "F1").append(' ').append(z(groesse)).append(" Tf ")
             .append(z(x)).append(' ').append(z(y)).append(" Td (").append(pdfText(text)).append(") Tj ET\n");
    }

    /** Der Text aller Seiten in der Folge des Inhaltsstroms (Nachtrag 7c). */
    String gesetzterText() {
        return gesetzt.toString();
    }

    void farbe(double r, double g, double b) {
        seite.append(z(r)).append(' ').append(z(g)).append(' ').append(z(b)).append(" rg ")
             .append(z(r)).append(' ').append(z(g)).append(' ').append(z(b)).append(" RG\n");
    }

    void linie(double x0, double y0, double x1, double y1, double staerke) {
        seite.append(z(staerke)).append(" w ").append(z(x0)).append(' ').append(z(y0)).append(" m ")
             .append(z(x1)).append(' ').append(z(y1)).append(" l S\n");
    }

    void rechteck(double x, double y, double w, double h) {
        seite.append(z(x)).append(' ').append(z(y)).append(' ').append(z(w)).append(' ').append(z(h))
             .append(" re f\n");
    }

    /** Bindet ein JPEG ein und zeichnet es in das Rechteck (x, y von unten). */
    void bild(byte[] jpeg, int pixelBreite, int pixelHoehe, double x, double y, double w, double h) {
        bilder.add(jpeg);
        bildMasse.add(new int[] {pixelBreite, pixelHoehe});
        seite.append("q ").append(z(w)).append(" 0 0 ").append(z(h)).append(' ').append(z(x)).append(' ')
             .append(z(y)).append(" cm /Im").append(bilder.size()).append(" Do Q\n");
    }

    /** Breite eines Textes in Punkt (Helvetica; fuer fett etwas breiter angenommen). */
    static double breite(String text, double groesse, boolean fett) {
        double summe = 0;
        for (int i = 0; i < text.length(); i++) {
            char c = text.charAt(i);
            int w;
            if (c >= 32 && c <= 126) {
                w = HELVETICA[c - 32];
            } else if (c == '\u00c4') {
                w = 667;
            } else if (c == '\u00d6') {
                w = 778;
            } else if (c == '\u00dc') {
                w = 722;
            } else if (c == '\u00df') {
                w = 611;
            } else if (c == '\u00b0') {
                w = 400;
            } else if (c == '\u2022') {
                w = 350;
            } else {
                w = 556;
            }
            summe += w;
        }
        return summe * groesse / 1000.0 * (fett ? 1.08 : 1.0);
    }

    /** Bricht einen Absatz in Zeilen der Hoechstbreite um. */
    static List<String> umbrechen(String absatz, double groesse, double maxBreite) {
        List<String> zeilen = new ArrayList<String>();
        StringBuilder zeile = new StringBuilder();
        for (String wort : absatz.split(" ")) {
            String probe = zeile.length() == 0 ? wort : zeile + " " + wort;
            if (zeile.length() > 0 && breite(probe, groesse, false) > maxBreite) {
                zeilen.add(zeile.toString());
                zeile = new StringBuilder(wort);
            } else {
                zeile = new StringBuilder(probe);
            }
        }
        if (zeile.length() > 0) {
            zeilen.add(zeile.toString());
        }
        return zeilen;
    }

    // -------------------------------------------------------- Zusammenbau

    /**
     * @param info Schluessel/Wert-Paare des Infoverzeichnisses (Title, Author, ...)
     * @param xmp  XMP-Paket oder null
     */
    byte[] fertig(String[][] info, String xmp) {
        neueSeite();
        int n = seitenInhalt.size();
        // Objektnummern: 1 Katalog, 2 Seitenbaum, 3 F1, 4 F2, 5 Info, 6 XMP, dann je Bild 1, je Seite 2
        int ersteBild = 7;
        int ersteSeite = ersteBild + bilder.size();
        int anzahl = ersteSeite + 2 * n;          // naechste freie Nummer
        List<byte[]> objekte = new ArrayList<byte[]>();

        StringBuilder katalog = new StringBuilder("<< /Type /Catalog /Pages 2 0 R");
        if (xmp != null) {
            katalog.append(" /Metadata 6 0 R");
        }
        katalog.append(" >>");
        objekte.add(ascii(katalog.toString()));

        StringBuilder kids = new StringBuilder("<< /Type /Pages /Kids [");
        for (int i = 0; i < n; i++) {
            kids.append(i > 0 ? " " : "").append(ersteSeite + 2 * i).append(" 0 R");
        }
        kids.append("] /Count ").append(n).append(" >>");
        objekte.add(ascii(kids.toString()));
        objekte.add(ascii("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>"));
        objekte.add(ascii("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold /Encoding /WinAnsiEncoding >>"));

        StringBuilder inf = new StringBuilder("<<");
        for (String[] e : info) {
            inf.append(" /").append(e[0]).append(" (").append(pdfText(e[1])).append(')');
        }
        inf.append(" >>");
        objekte.add(inf.toString().getBytes(LATIN1));

        if (xmp != null) {
            byte[] x = xmp.getBytes(Charset.forName("UTF-8"));
            objekte.add(strom("<< /Type /Metadata /Subtype /XML /Length " + x.length + " >>", x));
        } else {
            objekte.add(ascii("null"));
        }

        for (int i = 0; i < bilder.size(); i++) {
            byte[] b = bilder.get(i);
            int[] m = bildMasse.get(i);
            objekte.add(strom("<< /Type /XObject /Subtype /Image /Width " + m[0] + " /Height " + m[1]
                              + " /ColorSpace /DeviceRGB /BitsPerComponent 8 /Filter /DCTDecode /Length "
                              + b.length + " >>", b));
        }

        for (int i = 0; i < n; i++) {
            StringBuilder xo = new StringBuilder();
            for (int k = 0; k < bilder.size(); k++) {
                xo.append(" /Im").append(k + 1).append(' ').append(ersteBild + k).append(" 0 R");
            }
            String seitenObjekt = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 " + z(BREITE) + " " + z(HOEHE) + "]"
                + " /Resources << /Font << /F1 3 0 R /F2 4 0 R >>"
                + (bilder.isEmpty() ? "" : " /XObject <<" + xo + " >>")
                + " /ProcSet [/PDF /Text /ImageC] >> /Contents " + (ersteSeite + 2 * i + 1) + " 0 R >>";
            objekte.add(ascii(seitenObjekt));
            byte[] inhalt = seitenInhalt.get(i);
            objekte.add(strom("<< /Length " + inhalt.length + " >>", inhalt));
        }
        if (objekte.size() != anzahl - 1) {
            throw new IllegalStateException("Objektzaehlung stimmt nicht");
        }

        Out out = new Out();
        out.ascii("%PDF-1.4\n");
        out.raw(new byte[] {'%', (byte) 0xE2, (byte) 0xE3, (byte) 0xCF, (byte) 0xD3, '\n'});
        long[] versatz = new long[anzahl];
        for (int i = 0; i < objekte.size(); i++) {
            versatz[i + 1] = out.size();
            out.ascii((i + 1) + " 0 obj\n");
            out.raw(objekte.get(i));
            out.ascii("\nendobj\n");
        }
        long xref = out.size();
        out.ascii("xref\n0 " + anzahl + "\n0000000000 65535 f \n");
        for (int i = 1; i < anzahl; i++) {
            out.ascii(String.format(Locale.ROOT, "%010d 00000 n \n", versatz[i]));
        }
        String id = kennung(out.toByteArray());
        out.ascii("trailer\n<< /Size " + anzahl + " /Root 1 0 R /Info 5 0 R /ID [<" + id + "> <" + id + ">] >>\n");
        out.ascii("startxref\n" + xref + "\n%%EOF\n");
        return out.toByteArray();
    }

    // ------------------------------------------------------------ Hilfen

    /** Text als PDF-String-Inhalt in WinAnsi, mit Escapes fuer Klammern und Backslash. */
    static String pdfText(String s) {
        byte[] b = s.getBytes(WINANSI);
        StringBuilder sb = new StringBuilder(b.length + 8);
        for (byte x : b) {
            int c = x & 0xFF;
            if (c == '(' || c == ')' || c == '\\') {
                sb.append('\\').append((char) c);
            } else if (c < 32) {
                sb.append(String.format(Locale.ROOT, "\\%03o", c));
            } else {
                sb.append((char) c);             // spaeter als ISO-8859-1 ausgegeben = dasselbe Byte
            }
        }
        return sb.toString();
    }

    private static String z(double v) {
        String s = String.format(Locale.ROOT, "%.2f", v);
        if (s.contains(".")) {
            s = s.replaceAll("0+$", "").replaceAll("\\.$", "");
        }
        return s;
    }

    private static byte[] ascii(String s) {
        return s.getBytes(ASCII);
    }

    private static byte[] strom(String kopf, byte[] daten) {
        Out o = new Out();
        o.ascii(kopf);
        o.ascii("\nstream\n");
        o.raw(daten);
        o.ascii("\nendstream");
        return o.toByteArray();
    }

    private static String kennung(byte[] inhalt) {
        try {
            byte[] d = MessageDigest.getInstance("SHA-256").digest(inhalt);
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < 16; i++) {
                sb.append(String.format(Locale.ROOT, "%02X", d[i] & 0xFF));
            }
            return sb.toString();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static final class Out extends ByteArrayOutputStream {
        void ascii(String s) {
            raw(s.getBytes(ASCII));
        }

        void raw(byte[] b) {
            write(b, 0, b.length);
        }
    }
}
