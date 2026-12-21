package com.dan.ordx.bearbeitung;

import com.dan.ordx.Befund;
import com.dan.ordx.Meldung;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Wasserzeichen aus Text oder Bild (Stufe 5b, Entscheidungen 2 bis 7): Ersatz
 * fuer ORDImage.applyWatermark und ORD_IMAGE.applyWatermark.
 *
 * Eigenschaften wie in Oracles Tabelle D-2 ("name=wert", je Eintrag der
 * ORD_STR_LIST eine Zeile): font_name (Arial), font_style (PLAIN, BOLD,
 * ITALIC), font_size (30), text_color (blue) oder text_color_red/green/blue
 * (nur zu dritt), position (middlecenter) oder position_x/position_y (nur zu
 * zweit), transparency (0.5; 0 = unsichtbar, 1 = deckend), width und height
 * (Rahmen; beim Bild die Groesse). Unbekannte oder ungueltige Eigenschaften
 * werden ignoriert, es gilt die Vorgabe; das steht im logging (englisch wie
 * bei Oracle) und als Hinweis ORDX-0615.
 *
 * Gerechnet wird nur mit ganzen Zahlen, damit die OJVM dieselben Pixel liefert
 * wie jede andere JVM: Striche als Kapseln, je Pixel 4 x 4 Proben in 1/16
 * Pixel, Deckkraft in 1/256.
 */
final class Wasserzeichen {

    static final String[] POSITIONEN = {
        "topleft", "topcenter", "topright", "middleleft", "middlecenter", "middleright", "bottomleft",
        "bottomcenter", "bottomright"
    };

    private static final String[] NAMEN = {
        "font_name", "font_style", "font_size", "text_color", "text_color_red", "text_color_green",
        "text_color_blue", "position", "position_x", "position_y", "transparency", "width", "height"
    };

    /** Groesste Schrift in Pixel pro Geviert (darueber wird gekappt). */
    static final int MAX_SCHRIFT = 1000;
    /** Groesste Zahl fuer Lage und Rahmen. */
    private static final int MAX_ZAHL = 1000000;

    // Feineinheiten: 1/80 Hershey-Einheit; Neigung ITALIC 17/80 (tan 12 Grad = 0,2126)
    private static final int FEIN = 80;
    private static final int NEIGUNG = 17;
    /** Geviert der Schrift in Hershey-Einheiten (Versalhoehe 21 = 0,7 Geviert). */
    private static final int GEVIERT = 30;

    final boolean istText;
    final String text;
    final Rasterbild bild;

    // wirksame Eigenschaften
    String fontName = "Arial";
    String fontStyle = "PLAIN";
    int fontSize = 30;
    int farbe = 0x0000FF;
    String farbText = "blue";
    String position = "middlecenter";
    int posX = -1;
    int posY = -1;
    int deckkraft = 128;
    String transparenz = "0.5";
    int breite = -1;
    int hoehe = -1;

    private final List<String> logging = new ArrayList<String>();
    private final List<Befund> hinweise = new ArrayList<Befund>();

    private Wasserzeichen(String text, Rasterbild bild) {
        this.istText = text != null;
        this.text = text;
        this.bild = bild;
    }

    static Wasserzeichen text(String text, String eigenschaften) throws Bearbeitungsfehler {
        if (text == null || text.length() == 0) {
            throw new Bearbeitungsfehler(Meldung.WASSERZEICHEN_FEHLT, "der Text ist leer");
        }
        Wasserzeichen w = new Wasserzeichen(text, null);
        w.eigenschaften(eigenschaften);
        return w;
    }

    static Wasserzeichen bild(Rasterbild bild, String eigenschaften) {
        Wasserzeichen w = new Wasserzeichen(null, bild);
        w.eigenschaften(eigenschaften);
        return w;
    }

    String logging() {
        StringBuilder s = new StringBuilder();
        for (String l : logging) {
            s.append(s.length() > 0 ? " " : "").append(l);
        }
        return s.toString();
    }

    List<Befund> hinweise() {
        return hinweise;
    }

    /** Wirksame Eigenschaften in fester Reihenfolge (fuer Ergebnis und Sollwerte). */
    String kanonisch() {
        StringBuilder s = new StringBuilder();
        if (istText) {
            s.append("font_name=").append(fontName).append(" font_style=").append(fontStyle)
                    .append(" font_size=").append(fontSize).append(" text_color=").append(farbText).append(' ');
        }
        if (posX >= 0) {
            s.append("position_x=").append(posX).append(" position_y=").append(posY);
        } else {
            s.append("position=").append(position);
        }
        s.append(" transparency=").append(transparenz);
        if (breite > 0) {
            s.append(" width=").append(breite);
        }
        if (hoehe > 0) {
            s.append(" height=").append(hoehe);
        }
        return s.toString();
    }

    /** Name der Strichschrift, die font_name ersetzt. */
    String schrift() {
        int s = schriftArt();
        String n = s == Strichschrift.SERIFEN ? "Hershey Roman Complex" : "Hershey Roman Simplex";
        return feste() ? n + ", feste Laufweite" : n;
    }

    private int schriftArt() {
        String n = fontName.toLowerCase(Locale.ROOT);
        if (n.contains("times") || n.contains("serif") && !n.contains("sans") || n.contains("georgia")
                || n.contains("garamond") || n.contains("book") || n.contains("roman")) {
            return Strichschrift.SERIFEN;
        }
        return Strichschrift.SERIFENLOS;
    }

    private boolean feste() {
        String n = fontName.toLowerCase(Locale.ROOT);
        return n.contains("courier") || n.contains("mono") || n.contains("consol");
    }

    // ------------------------------------------------------ Eigenschaften

    private void eigenschaften(String liste) {
        String[] rgb = new String[3];
        String px = null;
        String py = null;
        if (liste == null) {
            return;
        }
        for (String zeile : liste.split("\n")) {
            String z = zeile.trim();
            if (z.length() == 0) {
                continue;
            }
            int gleich = z.indexOf('=');
            String name = (gleich < 0 ? z : z.substring(0, gleich)).trim().toLowerCase(Locale.ROOT);
            String wert = gleich < 0 ? "" : z.substring(gleich + 1).trim();
            boolean bekannt = false;
            for (String n : NAMEN) {
                bekannt |= n.equals(name);
            }
            if (!bekannt) {
                warnung("WARNING: unknown watermark property " + name + " ignored.",
                        name + " gibt es nicht");
                continue;
            }
            if (!istText && (name.startsWith("font_") || name.startsWith("text_color"))) {
                warnung("WARNING: watermark property " + name + " does not apply to image watermarks and is ignored.",
                        name + " gilt nur fuer Text");
                continue;
            }
            if (name.equals("font_name")) {
                if (wert.length() == 0) {
                    ungueltig(name, wert, "Arial");
                } else {
                    fontName = wert;
                }
            } else if (name.equals("font_style")) {
                String s = wert.toUpperCase(Locale.ROOT);
                if (s.equals("PLAIN") || s.equals("BOLD") || s.equals("ITALIC")) {
                    fontStyle = s;
                } else {
                    ungueltig(name, wert, "PLAIN");
                }
            } else if (name.equals("font_size")) {
                int v = ganz(wert, 1);
                if (v < 0) {
                    ungueltig(name, wert, "30");
                } else if (v > MAX_SCHRIFT) {
                    fontSize = MAX_SCHRIFT;
                    warnung("WARNING: font_size " + wert + " is too large, " + MAX_SCHRIFT + " used.",
                            "font_size=" + wert + " (hoechstens " + MAX_SCHRIFT + ")");
                } else {
                    fontSize = v;
                }
            } else if (name.equals("text_color")) {
                int i = farbIndex(wert);
                if (i < 0) {
                    ungueltig(name, wert, "blue");
                } else {
                    farbe = Befehl.FARBWERTE[i];
                    farbText = Befehl.FARBNAMEN[i];
                }
            } else if (name.startsWith("text_color_")) {
                int i = name.endsWith("red") ? 0 : name.endsWith("green") ? 1 : 2;
                int v = ganz(wert, 0);
                if (v < 0 || v > 255) {
                    ungueltig(name, wert, "text_color");
                } else {
                    rgb[i] = String.valueOf(v);
                }
            } else if (name.equals("position")) {
                String s = wert.toLowerCase(Locale.ROOT);
                boolean ok = false;
                for (String p : POSITIONEN) {
                    ok |= p.equals(s);
                }
                if (ok) {
                    position = s;
                } else {
                    ungueltig(name, wert, "middlecenter");
                }
            } else if (name.equals("position_x") || name.equals("position_y")) {
                int v = ganz(wert, 0);
                if (v < 0) {
                    ungueltig(name, wert, "position");
                } else if (name.endsWith("x")) {
                    px = String.valueOf(v);
                } else {
                    py = String.valueOf(v);
                }
            } else if (name.equals("transparency")) {
                BigDecimal t = zahl(wert);
                if (t == null || t.compareTo(BigDecimal.ZERO) < 0 || t.compareTo(BigDecimal.ONE) > 0) {
                    ungueltig(name, wert, "0.5");
                } else {
                    deckkraft = t.multiply(BigDecimal.valueOf(256)).setScale(0, BigDecimal.ROUND_HALF_UP).intValue();
                    transparenz = t.compareTo(BigDecimal.ZERO) == 0 ? "0" : t.stripTrailingZeros().toPlainString();
                }
            } else {
                int v = ganz(wert, 1);
                if (v < 0) {
                    ungueltig(name, wert, istText ? "Textgroesse" : "Bildgroesse");
                } else if (name.equals("width")) {
                    breite = v;
                } else {
                    hoehe = v;
                }
            }
        }
        if (px != null && py != null) {
            posX = Integer.parseInt(px);
            posY = Integer.parseInt(py);
        } else if (px != null || py != null) {
            warnung("WARNING: position_x and position_y must be specified together, position used.",
                    "position_x und position_y nur zu zweit");
        }
        if (rgb[0] != null && rgb[1] != null && rgb[2] != null) {
            farbe = Integer.parseInt(rgb[0]) << 16 | Integer.parseInt(rgb[1]) << 8 | Integer.parseInt(rgb[2]);
            farbText = rgb[0] + " " + rgb[1] + " " + rgb[2];
        } else if (rgb[0] != null || rgb[1] != null || rgb[2] != null) {
            warnung("WARNING: text_color_red, text_color_green and text_color_blue must be specified together, "
                    + "text_color used.", "text_color_red/green/blue nur zu dritt");
        }
    }

    private void ungueltig(String name, String wert, String vorgabe) {
        warnung("WARNING: invalid value for watermark property " + name + ", default used.",
                name + "=" + wert + " (es gilt " + vorgabe + ")");
    }

    private void warnung(String englisch, String deutsch) {
        logging.add(englisch);
        hinweise.add(new Befund(Meldung.WASSERZEICHEN_EIGENSCHAFT, deutsch));
    }

    /** Ganze Zahl ab min bis MAX_ZAHL, sonst -1. */
    private static int ganz(String s, int min) {
        if (!s.matches("[0-9]{1,7}")) {
            return -1;
        }
        int v = Integer.parseInt(s);
        return v < min || v > MAX_ZAHL ? -1 : v;
    }

    private static BigDecimal zahl(String s) {
        return s.matches("[0-9]{0,6}(\\.[0-9]{1,9})?") && s.length() > 0 && !s.equals(".") ? new BigDecimal(s)
                : null;
    }

    private static int farbIndex(String s) {
        for (int i = 0; i < Befehl.FARBNAMEN.length; i++) {
            if (Befehl.FARBNAMEN[i].equalsIgnoreCase(s)) {
                return i;
            }
        }
        return -1;
    }

    // ------------------------------------------------------------- Lage

    /** Linke obere Ecke des Rahmens fw x fh im Bild w x h. */
    private int[] lage(int w, int h, int fw, int fh) {
        if (posX >= 0) {
            return new int[] {posX, posY};
        }
        int i = 4;
        for (int k = 0; k < POSITIONEN.length; k++) {
            if (POSITIONEN[k].equals(position)) {
                i = k;
            }
        }
        int sp = i % 3;
        int ze = i / 3;
        int x = sp == 0 ? 0 : sp == 1 ? Math.floorDiv(w - fw, 2) : w - fw;
        int y = ze == 0 ? 0 : ze == 1 ? Math.floorDiv(h - fh, 2) : h - fh;
        return new int[] {x, y};
    }

    // ------------------------------------------------------- Auftragen

    Rasterbild auftragen(Rasterbild r) throws Bearbeitungsfehler {
        int[] z = r.argb.clone();
        if (istText) {
            textAuftragen(r.breite, r.hoehe, z);
        } else {
            bildAuftragen(r.breite, r.hoehe, z);
        }
        return r.mit(r.breite, r.hoehe, z);
    }

    /** Mischt einen Pixel mit Farbe c und Deckkraft a (0 bis 256). */
    private static int mischen(int p, int c, int a) {
        int b = 256 - a;
        int pa = p >>> 24;
        int r = (((p >> 16) & 0xFF) * b + ((c >> 16) & 0xFF) * a + 128) >> 8;
        int g = (((p >> 8) & 0xFF) * b + ((c >> 8) & 0xFF) * a + 128) >> 8;
        int bl = ((p & 0xFF) * b + (c & 0xFF) * a + 128) >> 8;
        int al = pa + (((255 - pa) * a + 128) >> 8);
        return al << 24 | r << 16 | g << 8 | bl;
    }

    // ---------------------------------------------------------- Bild

    private void bildAuftragen(int w, int h, int[] z) throws Bearbeitungsfehler {
        int w0 = bild.breite;
        int h0 = bild.hoehe;
        int bw = w0;
        int bh = h0;
        if (breite > 0 && hoehe > 0) {
            bw = breite;
            bh = hoehe;
        } else if (breite > 0) {
            bw = breite;
            bh = (int) Math.max(1, ((long) breite * h0 * 2 + w0) / (2L * w0));
        } else if (hoehe > 0) {
            bh = hoehe;
            bw = (int) Math.max(1, ((long) hoehe * w0 * 2 + h0) / (2L * h0));
        }
        int[] q = bild.argb;
        if (bw != w0 || bh != h0) {
            Bildoperationen.grenze(bw, bh, "das Wasserzeichenbild");
            q = bw >= w0 && bh >= h0 ? Bildoperationen.abtasten(bild, bw, bh) : Bildoperationen.mitteln(bild, bw, bh);
        }
        int[] o = lage(w, h, bw, bh);
        int x0 = Math.max(0, o[0]);
        int y0 = Math.max(0, o[1]);
        int x1 = (int) Math.min(w, (long) o[0] + bw);
        int y1 = (int) Math.min(h, (long) o[1] + bh);
        if (x0 > o[0] || y0 > o[1] || x1 < (long) o[0] + bw || y1 < (long) o[1] + bh) {
            logging.add("WARNING: watermark image is clipped.");
            hinweise.add(new Befund(Meldung.WASSERZEICHEN_ABGESCHNITTEN, bw + " x " + bh + " Pixel bei " + o[0] + ", "
                    + o[1] + " im Bild mit " + w + " x " + h + " Pixeln"));
        }
        for (int y = y0; y < y1; y++) {
            int qz = (y - o[1]) * bw - o[0];
            for (int x = x0; x < x1; x++) {
                int p = q[qz + x];
                int a = (p >>> 24) * deckkraft / 255;
                if (a > 0) {
                    z[y * w + x] = mischen(z[y * w + x], p & 0xFFFFFF, a);
                }
            }
        }
    }

    // ---------------------------------------------------------- Text

    /** Feineinheiten in 1/16 Pixel (gerundet). */
    private long f16(long f) {
        return Math.floorDiv(2L * f * fontSize + 150, 300);
    }

    /** Feineinheiten in ganzen Pixeln (aufgerundet). */
    private int fPx(long f) {
        return (int) Math.floorDiv(f * fontSize + 2399, 2400);
    }

    private long vorschub(int schrift, char c) {
        if (feste()) {
            return 20L * FEIN;
        }
        int[][] g = Strichschrift.glyphe(schrift, c);
        return (long) (g[0][1] - g[0][0]) * FEIN;
    }

    private long breite(int schrift, String s) {
        long f = 0;
        for (int i = 0; i < s.length(); i++) {
            f += vorschub(schrift, s.charAt(i));
        }
        return f;
    }

    private void textAuftragen(int w, int h, int[] z) {
        int schrift = schriftArt();
        boolean fett = fontStyle.equals("BOLD");
        boolean kursiv = fontStyle.equals("ITALIC");

        // Zeichen pruefen
        StringBuilder t = new StringBuilder();
        StringBuilder ersetzt = new StringBuilder();
        StringBuilder gesehen = new StringBuilder();
        String roh = text.replace("\r\n", "\n").replace('\r', '\n').replace('\t', ' ');
        for (int i = 0; i < roh.length(); i++) {
            char c = roh.charAt(i);
            if (c == '\n' || Strichschrift.hat(c)) {
                t.append(c);
            } else {
                t.append('?');
                if (gesehen.indexOf(String.valueOf(c)) < 0 && gesehen.length() < 10) {
                    gesehen.append(c);
                    ersetzt.append(c < 128 ? String.valueOf(c) : String.format(Locale.ROOT, "U+%04X", (int) c))
                            .append(' ');
                }
            }
        }
        if (ersetzt.length() > 0) {
            logging.add("WARNING: characters without glyph replaced by '?'.");
            hinweise.add(new Befund(Meldung.ZEICHEN_ERSETZT, ersetzt.toString().trim()));
        }

        // Strichstaerke (Radius in 1/16 Pixel) und Raender
        int prozent = schrift == Strichschrift.SERIFEN ? (fett ? 72 : 40) : (fett ? 112 : 64);
        long radius = Math.max(fett ? 12 : 8, (long) fontSize * prozent / 100);
        // Ueberhang der Glyphen ueber Vorschub und Zeile (Neigung, Umlautpunkte, Klammern)
        long ueberLinks = 0;
        long ueberRechts = 0;
        long ueberOben = 0;
        long ueberUnten = 0;
        for (int i = 0; i < t.length(); i++) {
            char c = t.charAt(i);
            if (c == '\n') {
                continue;
            }
            int[][] g = Strichschrift.glyphe(schrift, c);
            long a = vorschub(schrift, c);
            for (int k = 1; k < g.length; k++) {
                for (int j = 0; j < g[k].length; j += 2) {
                    long xf = xFein(g, g[k][j], g[k][j + 1], kursiv);
                    ueberLinks = Math.max(ueberLinks, -xf);
                    ueberRechts = Math.max(ueberRechts, xf - a);
                    ueberOben = Math.max(ueberOben, (long) FEIN * (Strichschrift.OBEN - g[k][j + 1]));
                    ueberUnten = Math.max(ueberUnten, (long) FEIN * (g[k][j + 1] - Strichschrift.ZEILE / 2));
                }
            }
        }
        int randLinks = (int) ((radius + f16(ueberLinks) + 15) / 16);
        int randRechts = (int) ((radius + f16(ueberRechts) + 15) / 16);
        int randOben = (int) ((radius + f16(ueberOben) + 15) / 16);
        int randUnten = (int) ((radius + f16(ueberUnten) + 15) / 16);
        int zeilenhoehe = fPx((long) Strichschrift.ZEILE * FEIN);

        // Zeilen: Absaetze, mit width Umbruch an Wortgrenzen
        List<String> zeilen = new ArrayList<String>();
        long verfuegbar = breite > 0 ? Math.max(1, breite - randLinks - randRechts) : Long.MAX_VALUE;
        for (String absatz : t.toString().split("\n", -1)) {
            umbrechen(schrift, absatz, verfuegbar, zeilen);
        }
        long textBreite = 0;
        for (String s : zeilen) {
            textBreite = Math.max(textBreite, fPx(breite(schrift, s)));
        }
        int fw = breite > 0 ? breite : (int) Math.min(MAX_ZAHL, randLinks + textBreite + randRechts);
        int fh = hoehe > 0 ? hoehe
                : (int) Math.min(MAX_ZAHL, (long) randOben + randUnten + (long) zeilen.size() * zeilenhoehe);
        boolean gekuerzt = false;
        String grund = null;
        int passen = Math.min(zeilen.size(), Math.max(0, fh - randOben - randUnten) / Math.max(1, zeilenhoehe));
        if (passen < zeilen.size()) {
            gekuerzt = true;
            grund = (zeilen.size() - passen) + " von " + zeilen.size() + " Zeilen passen nicht in den Rahmen ("
                    + fw + " x " + fh + " Pixel)";
        }
        int[] o = lage(w, h, fw, fh);

        // sichtbarer Bereich: Rahmen und Bild
        long sx0 = Math.max(0, o[0]);
        long sy0 = Math.max(0, o[1]);
        long sx1 = Math.min(w, (long) o[0] + fw);
        long sy1 = Math.min(h, (long) o[1] + fh);

        // Striche sammeln (Endpunkte in 1/16 Pixel) und Tintenflaeche bestimmen
        List<long[]> striche = new ArrayList<long[]>();
        long[] tinte = {Long.MAX_VALUE, Long.MAX_VALUE, Long.MIN_VALUE, Long.MIN_VALUE};
        for (int zi = 0; zi < passen; zi++) {
            String s = zeilen.get(zi);
            long stift = 0;
            long oben16 = ((long) o[1] + randOben + (long) zi * zeilenhoehe) * 16;
            long links16 = ((long) o[0] + randLinks) * 16;
            for (int i = 0; i < s.length(); i++) {
                char c = s.charAt(i);
                int[][] g = Strichschrift.glyphe(schrift, c);
                for (int k = 1; k < g.length; k++) {
                    int[] st = g[k];
                    long[] p = new long[st.length];
                    for (int j = 0; j < st.length; j += 2) {
                        int y = st[j + 1];
                        p[j] = links16 + f16(stift + xFein(g, st[j], y, kursiv));
                        p[j + 1] = oben16 + f16((long) FEIN * (y - Strichschrift.OBEN));
                        tinte[0] = Math.min(tinte[0], p[j] - radius);
                        tinte[1] = Math.min(tinte[1], p[j + 1] - radius);
                        tinte[2] = Math.max(tinte[2], p[j] + radius);
                        tinte[3] = Math.max(tinte[3], p[j + 1] + radius);
                    }
                    striche.add(p);
                }
                stift += vorschub(schrift, c);
            }
        }
        if (striche.isEmpty()) {
            melden(gekuerzt, grund);
            return;
        }
        long tx0 = Math.floorDiv(tinte[0], 16);
        long ty0 = Math.floorDiv(tinte[1], 16);
        long tx1 = Math.floorDiv(tinte[2], 16) + 1;
        long ty1 = Math.floorDiv(tinte[3], 16) + 1;
        if (tx0 < sx0 || ty0 < sy0 || tx1 > sx1 || ty1 > sy1) {
            // Tinte ausserhalb des Bildes oder des Rahmens: abgeschnitten
            boolean ausserhalbBild = tx0 < 0 || ty0 < 0 || tx1 > w || ty1 > h;
            if (!gekuerzt || ausserhalbBild) {
                gekuerzt = true;
                grund = ausserhalbBild ? "der Text ragt ueber den Bildrand (" + w + " x " + h + " Pixel)"
                        : "der Text ragt ueber den Rahmen (" + fw + " x " + fh + " Pixel)";
            }
        }
        // Zeichenflaeche: Tinte im sichtbaren Bereich
        int bx0 = (int) Math.max(tx0, sx0);
        int by0 = (int) Math.max(ty0, sy0);
        int bx1 = (int) Math.min(tx1, sx1);
        int by1 = (int) Math.min(ty1, sy1);
        if (bx1 > bx0 && by1 > by0) {
            int mw = bx1 - bx0;
            int mh = by1 - by0;
            char[] maske = new char[mw * mh];
            long r2 = radius * radius;
            for (long[] p : striche) {
                if (p.length == 2) {
                    zeichnen(p[0], p[1], p[0], p[1], radius, r2, maske, bx0, by0, mw, mh);
                }
                for (int j = 0; j + 3 < p.length; j += 2) {
                    zeichnen(p[j], p[j + 1], p[j + 2], p[j + 3], radius, r2, maske, bx0, by0, mw, mh);
                }
            }
            for (int y = 0; y < mh; y++) {
                for (int x = 0; x < mw; x++) {
                    int m = maske[y * mw + x];
                    if (m != 0) {
                        int a = Integer.bitCount(m) * deckkraft / 16;
                        int i = (by0 + y) * w + bx0 + x;
                        z[i] = mischen(z[i], farbe, a);
                    }
                }
            }
        }
        melden(gekuerzt, grund);
    }

    /** x eines Glyphenpunkts in Feineinheiten ab dem Stift (feste Laufweite: Glyphe mittig in 20 Einheiten). */
    private long xFein(int[][] g, int x, int y, boolean kursiv) {
        long xf = feste() ? (2L * FEIN * x - (long) FEIN * (g[0][0] + g[0][1])) / 2 + 10L * FEIN
                : (long) FEIN * (x - g[0][0]);
        if (kursiv) {
            xf += (long) NEIGUNG * (Strichschrift.GRUNDLINIE - y);
        }
        return xf;
    }

    private void melden(boolean gekuerzt, String grund) {
        if (gekuerzt) {
            logging.add("WARNING: text is too long and truncated.");
            hinweise.add(new Befund(Meldung.TEXT_GEKUERZT, grund));
        }
    }

    /** Umbruch an Leerzeichen; ein Wort, das allein nicht passt, wird zwischen Zeichen getrennt. */
    private void umbrechen(int schrift, String absatz, long verfuegbar, List<String> zeilen) {
        if (verfuegbar == Long.MAX_VALUE || fPx(breite(schrift, absatz)) <= verfuegbar) {
            zeilen.add(absatz);
            return;
        }
        String[] woerter = absatz.split(" ", -1);
        StringBuilder z = new StringBuilder();
        for (String wort : woerter) {
            String probe = z.length() == 0 ? wort : z + " " + wort;
            if (fPx(breite(schrift, probe)) <= verfuegbar) {
                z.setLength(0);
                z.append(probe);
                continue;
            }
            if (z.length() > 0) {
                zeilen.add(z.toString());
                z.setLength(0);
            }
            // Wort allein zu breit: zwischen Zeichen trennen
            String rest = wort;
            while (rest.length() > 0 && fPx(breite(schrift, rest)) > verfuegbar) {
                int n = 1;
                while (n < rest.length() && fPx(breite(schrift, rest.substring(0, n + 1))) <= verfuegbar) {
                    n++;
                }
                zeilen.add(rest.substring(0, n));
                rest = rest.substring(n);
            }
            z.append(rest);
        }
        zeilen.add(z.toString());
    }

    /** Kapsel von (ax, ay) bis (bx, by) mit Radius r (1/16 Pixel) in die Maske (je Pixel 4 x 4 Proben). */
    private static void zeichnen(long ax, long ay, long bx, long by, long r, long r2, char[] maske, int mx0, int my0,
                                 int mw, int mh) {
        long x0 = Math.max(mx0, Math.floorDiv(Math.min(ax, bx) - r, 16));
        long y0 = Math.max(my0, Math.floorDiv(Math.min(ay, by) - r, 16));
        long x1 = Math.min(mx0 + mw - 1, Math.floorDiv(Math.max(ax, bx) + r, 16));
        long y1 = Math.min(my0 + mh - 1, Math.floorDiv(Math.max(ay, by) + r, 16));
        long dx = bx - ax;
        long dy = by - ay;
        long laenge2 = dx * dx + dy * dy;
        for (long py = y0; py <= y1; py++) {
            for (long px = x0; px <= x1; px++) {
                int idx = (int) ((py - my0) * mw + (px - mx0));
                int m = maske[idx];
                if (m == 0xFFFF) {
                    continue;
                }
                for (int j = 0; j < 4; j++) {
                    long qy = py * 16 + 2 + 4 * j;
                    for (int i = 0; i < 4; i++) {
                        int bit = 1 << (j * 4 + i);
                        if ((m & bit) != 0) {
                            continue;
                        }
                        long qx = px * 16 + 2 + 4 * i;
                        long apx = qx - ax;
                        long apy = qy - ay;
                        long skalar = apx * dx + apy * dy;
                        boolean drin;
                        if (laenge2 == 0 || skalar <= 0) {
                            drin = apx * apx + apy * apy <= r2;
                        } else if (skalar >= laenge2) {
                            long bpx = qx - bx;
                            long bpy = qy - by;
                            drin = bpx * bpx + bpy * bpy <= r2;
                        } else {
                            long kreuz = apx * dy - apy * dx;
                            drin = kreuz * kreuz <= r2 * laenge2;
                        }
                        if (drin) {
                            m |= bit;
                        }
                    }
                }
                maske[idx] = (char) m;
            }
        }
    }
}
