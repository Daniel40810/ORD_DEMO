package com.dan.ordx.bearbeitung;

import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Ein Befehl der Process-Sprache von Oracle Multimedia (ORDImage.process,
 * processCopy), gelesen und geprueft (Plan Stufe 5, Entscheidungen 3 und 4).
 *
 * Schreibweise wie bei Oracle: Operatoren "name=wert", Gross- und
 * Kleinschreibung egal, getrennt durch Leerzeichen oder Komma; Werte mit
 * mehreren Zahlen durch Leerzeichen getrennt; Gleitkommazahlen wahlweise in
 * Anfuehrungszeichen ("2.0"). flip, mirror, nometadata und tiled stehen ohne
 * Wert. Gelesen wird streng: ein unbekannter Operator, ein falscher Wert, ein
 * doppelter Operator oder zwei Skalierungen sind Fehler (ORDX-0601 bis 0605).
 *
 * kanonisch() schreibt den Befehl in fester Reihenfolge mit den Namen von
 * Oracle und ORDX-Kennungen fuer Formate (so steht er in KA_ABLEITUNG).
 */
public final class Befehl {

    /** Operatoren in der Schreibweise von Oracle (Reihenfolge der kanonischen Form). */
    static final String[] NAMEN = {
        "fileFormat", "page", "cut", "scale", "xScale", "yScale", "fixedScale", "maxScale", "rotate", "mirror",
        "flip", "gamma", "contrast", "sharpen", "transparencyFillColor", "contentFormat", "quantize",
        "compressionFormat", "compressionQuality", "tiled", "scanlineOrder", "nometadata",
        "channelOrder", "pixelOrder", "inputChannels"
    };

    /** Operatoren ohne Wert. */
    private static final String[] OHNE_WERT = {"flip", "mirror", "nometadata", "tiled"};

    /** Benannte Farben (transparencyFillColor). */
    static final String[] FARBNAMEN = {
        "black", "blue", "cyan", "dark_gray", "gray", "green", "light_gray", "magenta", "orange", "pink", "red",
        "white", "yellow"
    };
    static final int[] FARBWERTE = {
        0x000000, 0x0000FF, 0x00FFFF, 0xA9A9A9, 0x808080, 0x00FF00, 0xD3D3D3, 0xFF00FF, 0xFF8000, 0xFFC0CB, 0xFF0000,
        0xFFFFFF, 0xFFFF00
    };

    /** Benannte Qualitaeten in Oracles Reihenfolge und ihre JPEG-Qualitaet bei ORDX. */
    static final String[] QUALITAETEN = {"MAXCOMPRATIO", "HIGHCOMP", "MEDCOMP", "LOWCOMP", "MAXINTEGRITY"};
    static final int[] QUALITAETSWERTE = {10, 30, 50, 75, 95};

    // ------------------------------------------------------------ Werte

    Format fileFormat;
    int page = -1;
    int[] cut;
    double scale;
    double xScale;
    double yScale;
    int[] fixedScale;
    int[] maxScale;
    boolean mitRotate;
    double rotate;
    boolean mirror;
    boolean flip;
    double[] gamma;
    /** contrast in Prozent (1 oder 3 Werte) ... */
    double[] contrastProzent;
    /** ... oder mit Grenzen (2 oder 6 Werte). */
    int[] contrastGrenzen;
    int sharpenKern = -1;
    double sharpenVerstaerkung;
    /** transparencyFillColor als 0xRRGGBB oder -1. */
    int fuellfarbe = -1;
    Inhaltsziel contentFormat;
    /** ERRORDIFFUSION, ORDEREDDITHER, THRESHOLD, MEDIANCUT oder null. */
    String quantize;
    int quantizeWert = -1;
    String compressionFormat;
    /** JPEG-Qualitaet 0 ... 100 oder -1; benannt in qualitaetName. */
    int qualitaet = -1;
    String qualitaetName;
    boolean tiled;
    /** NORMAL (von oben) oder INVERSE (von unten), nur BMPF; null = Vorgabe. */
    String scanlineOrder;
    boolean nometadata;

    private Befehl() {
    }

    // ---------------------------------------------------------- Abfragen

    /** Zielformat oder null (Format der Quelle). */
    public Format zielformat() {
        return fileFormat;
    }

    /** Seite (page) oder 0. */
    public int seite() {
        return page < 0 ? 0 : page;
    }

    /** Gibt es eine Skalierung? */
    boolean skaliert() {
        return scale > 0 || xScale > 0 || yScale > 0 || fixedScale != null || maxScale != null;
    }

    /** Abtasten statt Mitteln bei Qualitaet MAXCOMPRATIO oder HIGHCOMP (wie Oracle). */
    boolean grobeQualitaet() {
        return "MAXCOMPRATIO".equals(qualitaetName) || "HIGHCOMP".equals(qualitaetName);
    }

    /** JPEG-Qualitaet 0 ... 1 fuer ImageIO; ohne Angabe LOWCOMP (0.75). */
    float jpegQualitaet() {
        return (qualitaet < 0 ? 75 : qualitaet) / 100f;
    }

    // ------------------------------------------------------------- lesen

    /** Liest einen Befehl; null oder leer ist erlaubt (keine Operatoren). */
    public static Befehl lesen(String text) throws Bearbeitungsfehler {
        Befehl b = new Befehl();
        List<String> t = zerlegen(text == null ? "" : text);
        boolean[] gesehen = new boolean[NAMEN.length];
        int i = 0;
        while (i < t.size()) {
            String wort = t.get(i);
            if (wort.equals("=")) {
                throw new Bearbeitungsfehler(Meldung.BEFEHL_UNGUELTIG, "'=' ohne Operator davor");
            }
            int nr = nummer(wort);
            if (nr < 0) {
                throw new Bearbeitungsfehler(Meldung.OPERATOR_UNBEKANNT, wort);
            }
            String name = NAMEN[nr];
            if (gesehen[nr]) {
                throw new Bearbeitungsfehler(Meldung.BEFEHL_UNGUELTIG, name + " steht zweimal im Befehl");
            }
            gesehen[nr] = true;
            i++;
            List<String> werte = new ArrayList<String>();
            if (i < t.size() && t.get(i).equals("=")) {
                i++;
                while (i < t.size() && !t.get(i).equals("=")
                        && !(i + 1 < t.size() && t.get(i + 1).equals("="))
                        && !ohneWert(t.get(i))) {
                    werte.add(t.get(i));
                    i++;
                }
                if (werte.isEmpty()) {
                    throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "Wert fehlt");
                }
            } else if (!ohneWert(name)) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "Wert fehlt ('" + name + "=...')");
            }
            b.setzen(name, werte);
        }
        b.pruefen();
        return b;
    }

    /** Woerter, '=' und Texte in Anfuehrungszeichen; Leerzeichen und Komma trennen. */
    private static List<String> zerlegen(String s) throws Bearbeitungsfehler {
        List<String> t = new ArrayList<String>();
        int i = 0;
        while (i < s.length()) {
            char c = s.charAt(i);
            if (Character.isWhitespace(c) || c == ',') {
                i++;
            } else if (c == '=') {
                t.add("=");
                i++;
            } else if (c == '"') {
                int e = s.indexOf('"', i + 1);
                if (e < 0) {
                    throw new Bearbeitungsfehler(Meldung.BEFEHL_UNGUELTIG, "Anfuehrungszeichen ohne Ende");
                }
                t.add(s.substring(i + 1, e).trim());
                i = e + 1;
            } else {
                int e = i;
                while (e < s.length() && !Character.isWhitespace(s.charAt(e)) && s.charAt(e) != ','
                        && s.charAt(e) != '=' && s.charAt(e) != '"') {
                    e++;
                }
                t.add(s.substring(i, e));
                i = e;
            }
        }
        return t;
    }

    private static int nummer(String wort) {
        for (int i = 0; i < NAMEN.length; i++) {
            if (NAMEN[i].equalsIgnoreCase(wort)) {
                return i;
            }
        }
        return -1;
    }

    private static boolean ohneWert(String wort) {
        for (String o : OHNE_WERT) {
            if (o.equalsIgnoreCase(wort)) {
                return true;
            }
        }
        return false;
    }

    private void setzen(String name, List<String> w) throws Bearbeitungsfehler {
        if (ohneWert(name)) {
            if (!w.isEmpty()) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "steht ohne Wert");
            }
            if (name.equals("flip")) {
                flip = true;
            } else if (name.equals("mirror")) {
                mirror = true;
            } else if (name.equals("nometadata")) {
                nometadata = true;
            } else {
                tiled = true;
            }
            return;
        }
        if (name.equals("fileFormat")) {
            anzahl(name, w, 1);
            fileFormat = format(w.get(0));
        } else if (name.equals("page")) {
            anzahl(name, w, 1);
            page = ganz(name, w.get(0), 0, 65534);
        } else if (name.equals("cut")) {
            anzahl(name, w, 4);
            cut = new int[] {ganz(name, w.get(0), 0, Integer.MAX_VALUE), ganz(name, w.get(1), 0, Integer.MAX_VALUE),
                ganz(name, w.get(2), 1, Integer.MAX_VALUE), ganz(name, w.get(3), 1, Integer.MAX_VALUE)};
        } else if (name.equals("scale")) {
            anzahl(name, w, 1);
            scale = positiv(name, w.get(0));
        } else if (name.equals("xScale")) {
            anzahl(name, w, 1);
            xScale = positiv(name, w.get(0));
        } else if (name.equals("yScale")) {
            anzahl(name, w, 1);
            yScale = positiv(name, w.get(0));
        } else if (name.equals("fixedScale")) {
            anzahl(name, w, 2);
            fixedScale = new int[] {ganz(name, w.get(0), 1, 65535), ganz(name, w.get(1), 1, 65535)};
        } else if (name.equals("maxScale")) {
            anzahl(name, w, 2);
            maxScale = new int[] {ganz(name, w.get(0), 1, 65535), ganz(name, w.get(1), 1, 65535)};
        } else if (name.equals("rotate")) {
            anzahl(name, w, 1);
            rotate = zahl(name, w.get(0));
            mitRotate = true;
        } else if (name.equals("gamma")) {
            if (w.size() != 1 && w.size() != 3) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "1 oder 3 Werte erwartet, " + w.size()
                        + " gefunden");
            }
            gamma = new double[w.size()];
            for (int i = 0; i < w.size(); i++) {
                gamma[i] = positiv(name, w.get(i));
            }
        } else if (name.equals("contrast")) {
            contrast(w);
        } else if (name.equals("sharpen")) {
            anzahl(name, w, 2);
            sharpenKern = ganz(name, w.get(0), 0, 2);
            sharpenVerstaerkung = positiv(name, w.get(1));
        } else if (name.equals("transparencyFillColor")) {
            fuellfarbe(w);
        } else if (name.equals("contentFormat")) {
            anzahl(name, w, 1);
            contentFormat = Inhaltsziel.ausBefehl(w.get(0));
        } else if (name.equals("quantize")) {
            quantize(w);
        } else if (name.equals("compressionFormat")) {
            anzahl(name, w, 1);
            compressionFormat = kompression(w.get(0));
        } else if (name.equals("compressionQuality")) {
            anzahl(name, w, 1);
            qualitaet(w.get(0));
        } else if (name.equals("scanlineOrder")) {
            anzahl(name, w, 1);
            String v = w.get(0).toUpperCase(Locale.ROOT);
            if (!v.equals("NORMAL") && !v.equals("INVERSE")) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, w.get(0) + " (normal oder inverse)");
            }
            scanlineOrder = v;
        } else {
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, name
                    + " gibt es nur bei Raw Pixel (RPIX), das ORDX nicht liest und nicht schreibt");
        }
    }

    private void contrast(List<String> w) throws Bearbeitungsfehler {
        int n = w.size();
        if (n == 1 || n == 3) {
            contrastProzent = new double[n];
            for (int i = 0; i < n; i++) {
                double p = zahl("contrast", w.get(i));
                if (p <= 0 || p > 100) {
                    throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contrast", w.get(i) + " (Prozent ueber 0 bis 100)");
                }
                contrastProzent[i] = p;
            }
        } else if (n == 2 || n == 6) {
            contrastGrenzen = new int[n];
            for (int i = 0; i < n; i++) {
                contrastGrenzen[i] = ganz("contrast", w.get(i), 0, 255);
            }
            for (int i = 0; i < n; i += 2) {
                if (contrastGrenzen[i] >= contrastGrenzen[i + 1]) {
                    throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contrast", "untere Grenze "
                            + contrastGrenzen[i] + " nicht kleiner als obere " + contrastGrenzen[i + 1]);
                }
            }
        } else {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contrast",
                    "1 oder 3 Prozentwerte oder 2 oder 6 Grenzen erwartet, " + n + " gefunden");
        }
    }

    private void fuellfarbe(List<String> w) throws Bearbeitungsfehler {
        if (w.size() == 1) {
            for (int i = 0; i < FARBNAMEN.length; i++) {
                if (FARBNAMEN[i].equalsIgnoreCase(w.get(0))) {
                    fuellfarbe = FARBWERTE[i];
                    return;
                }
            }
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "transparencyFillColor", w.get(0));
        }
        anzahl("transparencyFillColor", w, 3);
        fuellfarbe = ganz("transparencyFillColor", w.get(0), 0, 255) << 16
                | ganz("transparencyFillColor", w.get(1), 0, 255) << 8 | ganz("transparencyFillColor", w.get(2), 0, 255);
    }

    private void quantize(List<String> w) throws Bearbeitungsfehler {
        String q = w.get(0).toUpperCase(Locale.ROOT);
        if (q.equals("ERRORDIFFUSION") || q.equals("ORDEREDDITHER")) {
            anzahl("quantize", w, 1);
        } else if (q.equals("THRESHOLD")) {
            anzahl("quantize", w, 2);
            quantizeWert = ganz("quantize", w.get(1), 0, 256);
        } else if (q.equals("MEDIANCUT")) {
            if (w.size() > 2) {
                anzahl("quantize", w, 2);
            }
            quantizeWert = w.size() == 2 ? ganz("quantize", w.get(1), 1, 1000000) : 1;
        } else {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "quantize",
                    w.get(0) + " (errordiffusion, ordereddither, threshold n, mediancut [n])");
        }
        quantize = q;
    }

    private void qualitaet(String v) throws Bearbeitungsfehler {
        String u = v.toUpperCase(Locale.ROOT);
        for (int i = 0; i < QUALITAETEN.length; i++) {
            if (QUALITAETEN[i].equals(u)) {
                qualitaetName = u;
                qualitaet = QUALITAETSWERTE[i];
                return;
            }
        }
        qualitaet = ganz("compressionQuality", v, 0, 100);
    }

    /** Dateiformat: Kennung nach Oracle (JFIF, PNGF ...) oder ueblicher Name (JPEG, PNG ...). */
    static Format format(String v) throws Bearbeitungsfehler {
        String u = v.toUpperCase(Locale.ROOT);
        String[] fremd = {"CALS", "FPIX", "PCXF", "PICT", "RPIX"};
        for (String f : fremd) {
            if (f.equals(u)) {
                throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "fileFormat=" + u
                        + " (ORDX schreibt BMPF, GIFF, JFIF, PBMF, PGMF, PNGF, PNMF, PPMF, RASF, TGAF, TIFF, WBMP)");
            }
        }
        String[][] namen = {
            {"JPEG", "JFIF"}, {"JPG", "JFIF"}, {"PNG", "PNGF"}, {"GIF", "GIFF"}, {"BMP", "BMPF"}, {"TIF", "TIFF"},
            {"PBM", "PBMF"}, {"PGM", "PGMF"}, {"PPM", "PPMF"}, {"PNM", "PNMF"}, {"TGA", "TGAF"}, {"RAS", "RASF"},
            {"SUN", "RASF"}
        };
        for (String[] n : namen) {
            if (n[0].equals(u)) {
                u = n[1];
            }
        }
        for (Format f : Format.values()) {
            if (f.art() == com.dan.ordx.Art.BILD && f.name().equals(u)) {
                return f;
            }
        }
        throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "fileFormat", v);
    }

    private static String kompression(String v) throws Bearbeitungsfehler {
        String u = v.toUpperCase(Locale.ROOT);
        String[] alle = {"NONE", "JPEG", "JPEG-PROGRESSIVE", "DEFLATE", "DEFLATE-ADAM7", "GIFLZW",
            "GIFLZW-INTERLACED", "BMPRLE", "SUNRLE", "TARGARLE", "LZW", "LZWHDIFF", "PACKBITS", "ASCII", "RAW"};
        for (String k : alle) {
            if (k.equals(u)) {
                return u;
            }
        }
        if (u.equals("FAX3") || u.equals("FAX4") || u.equals("HUFFMAN3")) {
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "compressionFormat=" + u
                    + " (CCITT schreibt ORDX nicht)");
        }
        throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "compressionFormat", v);
    }

    private static void anzahl(String name, List<String> w, int n) throws Bearbeitungsfehler {
        if (w.size() != n) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, n + (n == 1 ? " Wert" : " Werte")
                    + " erwartet, " + w.size() + " gefunden");
        }
    }

    private static int ganz(String name, String v, int min, int max) throws Bearbeitungsfehler {
        if (!v.matches("[+-]?\\d{1,10}")) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (ganze Zahl erwartet)");
        }
        long z = Long.parseLong(v);
        if (z < min || z > max) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (erlaubt " + min + " bis "
                    + (max == Integer.MAX_VALUE ? "..." : String.valueOf(max)) + ")");
        }
        return (int) z;
    }

    private static double zahl(String name, String v) throws Bearbeitungsfehler {
        if (!v.matches("[+-]?(\\d{1,9}(\\.\\d{0,9})?|\\.\\d{1,9})")) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (Zahl erwartet)");
        }
        return Double.parseDouble(v);
    }

    private static double positiv(String name, String v) throws Bearbeitungsfehler {
        double d = zahl(name, v);
        if (d <= 0) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (muss groesser als 0 sein)");
        }
        return d;
    }

    /** Pruefungen, die nicht vom Bild abhaengen. */
    private void pruefen() throws Bearbeitungsfehler {
        int skalierungen = (scale > 0 ? 1 : 0) + (xScale > 0 || yScale > 0 ? 1 : 0) + (fixedScale != null ? 1 : 0)
                + (maxScale != null ? 1 : 0);
        if (skalierungen > 1) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "nur eine Skalierung (scale, xScale/yScale, fixedScale oder maxScale)");
        }
        if (quantize != null && quantize.equals("THRESHOLD") && contentFormat != null
                && contentFormat.art != com.dan.ordx.schreiber.Ausgabebild.MONO) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "quantize=threshold gilt nur fuer contentFormat=monochrome");
        }
    }

    // ---------------------------------------------------- kanonische Form

    /** Der Befehl in fester Reihenfolge, Namen wie bei Oracle, Formate als ORDX-Kennung. */
    public String kanonisch() {
        StringBuilder sb = new StringBuilder();
        if (fileFormat != null) {
            teil(sb, "fileFormat=" + fileFormat.name());
        }
        if (page >= 0) {
            teil(sb, "page=" + page);
        }
        if (cut != null) {
            teil(sb, "cut=" + cut[0] + " " + cut[1] + " " + cut[2] + " " + cut[3]);
        }
        if (scale > 0) {
            teil(sb, "scale=" + text(scale));
        }
        if (xScale > 0) {
            teil(sb, "xScale=" + text(xScale));
        }
        if (yScale > 0) {
            teil(sb, "yScale=" + text(yScale));
        }
        if (fixedScale != null) {
            teil(sb, "fixedScale=" + fixedScale[0] + " " + fixedScale[1]);
        }
        if (maxScale != null) {
            teil(sb, "maxScale=" + maxScale[0] + " " + maxScale[1]);
        }
        if (mitRotate) {
            teil(sb, "rotate=" + text(rotate));
        }
        if (mirror) {
            teil(sb, "mirror");
        }
        if (flip) {
            teil(sb, "flip");
        }
        if (gamma != null) {
            teil(sb, "gamma=" + texte(gamma));
        }
        if (contrastProzent != null) {
            teil(sb, "contrast=" + texte(contrastProzent));
        }
        if (contrastGrenzen != null) {
            StringBuilder c = new StringBuilder("contrast=");
            for (int i = 0; i < contrastGrenzen.length; i++) {
                c.append(i == 0 ? "" : " ").append(contrastGrenzen[i]);
            }
            teil(sb, c.toString());
        }
        if (sharpenKern >= 0) {
            teil(sb, "sharpen=" + sharpenKern + " " + text(sharpenVerstaerkung));
        }
        if (fuellfarbe >= 0) {
            teil(sb, "transparencyFillColor=" + ((fuellfarbe >> 16) & 0xFF) + " " + ((fuellfarbe >> 8) & 0xFF) + " "
                    + (fuellfarbe & 0xFF));
        }
        if (contentFormat != null) {
            teil(sb, "contentFormat=" + contentFormat.kennung());
        }
        if (quantize != null) {
            teil(sb, "quantize=" + quantize + (quantize.equals("THRESHOLD") || quantize.equals("MEDIANCUT")
                    ? " " + quantizeWert : ""));
        }
        if (compressionFormat != null) {
            teil(sb, "compressionFormat=" + compressionFormat);
        }
        if (qualitaet >= 0) {
            teil(sb, "compressionQuality=" + (qualitaetName != null ? qualitaetName : String.valueOf(qualitaet)));
        }
        if (tiled) {
            teil(sb, "tiled");
        }
        if (scanlineOrder != null) {
            teil(sb, "scanlineOrder=" + scanlineOrder);
        }
        if (nometadata) {
            teil(sb, "nometadata");
        }
        return sb.toString();
    }

    private static void teil(StringBuilder sb, String s) {
        if (sb.length() > 0) {
            sb.append(' ');
        }
        sb.append(s);
    }

    /** Zahl ohne Exponent und ohne Nullen am Ende (1.5, 2, 0.25). */
    static String text(double d) {
        BigDecimal b = new BigDecimal(Double.toString(d)).stripTrailingZeros();
        return b.scale() < 0 ? b.setScale(0).toPlainString() : b.toPlainString();
    }

    private static String texte(double[] d) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < d.length; i++) {
            sb.append(i == 0 ? "" : " ").append(text(d[i]));
        }
        return sb.toString();
    }

    @Override
    public String toString() {
        return kanonisch();
    }
}
