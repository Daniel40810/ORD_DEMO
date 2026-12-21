package com.dan.ordx.merkmal;

import com.dan.ordx.Befund;
import com.dan.ordx.Meldung;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import java.util.ArrayList;
import java.util.List;

/**
 * Die vier Merkmale eines Bildes nach SQL/MM Still Image (ab 0.6.0), so wie
 * sie in SI_StillImage stehen: Durchschnittsfarbe, Farbhistogramm, Farbe nach
 * Position, Textur. Jedes darf fehlen (null).
 *
 * Alle Zahlen sind ganz: Farben als 0xRRGGBB, Anteile und Texturwerte in
 * Zehntausendsteln (100 Prozent = 1000000). So steht in den Objekten der
 * Datenbank genau das, womit gerechnet wird, und die OJVM kommt auf dieselben
 * Werte wie jede andere JVM.
 *
 * Als Text (text(), lesen()) gehen die Merkmale zwischen PL/SQL und Java hin
 * und her: vier Teile mit | dazwischen, leer = fehlt,
 *   RRGGBB | RRGGBB:12.3456 RRGGBB:... | RRGGBB ... (hoechstens neun) |
 *   Grobheit Kontrast Gerichtetheit Richtung Kanten
 */
public final class Merkmale {

    /** Ganze Zahl fuer 1 Prozent bzw. 1 Punkt. */
    public static final int EINHEIT = 10000;
    /** 100 Prozent. */
    public static final int GANZ = 100 * EINHEIT;
    /** Hoechstens so viele Farben im Histogramm (SI_MaxHistogramLength). */
    public static final int MAX_FARBEN = 100;
    /** Felder der Farbe nach Position (SI_NumberSections). */
    public static final int FELDER = 9;
    /** Texturwerte (SI_MaxTextureLength). */
    public static final int TEXTURWERTE = 5;

    static final int GROBHEIT = 0;
    static final int KONTRAST = 1;
    static final int GERICHTET = 2;
    /** Richtung der Linien in Grad, 0 = waagerecht, 90 = senkrecht, gegen den Uhrzeiger, unter 180. */
    static final int RICHTUNG = 3;
    static final int KANTEN = 4;

    /** Durchschnittsfarbe 0xRRGGBB, -1 = fehlt. */
    int farbe = -1;
    /** Farben des Histogramms, der groesste Anteil zuerst; null = fehlt. */
    int[] farben;
    /** Anteile dazu in Zehntausendstel Prozent. */
    int[] anteile;
    /** Haeufigste Farbe je Feld, zeilenweise von oben links; null = fehlt. */
    int[] positionen;
    /** Texturwerte in Zehntausendsteln; null = fehlt. */
    int[] textur;

    Merkmale() {
    }

    public boolean mitFarbe() {
        return farbe >= 0;
    }

    public boolean mitHistogramm() {
        return farben != null;
    }

    public boolean mitPositionen() {
        return positionen != null;
    }

    public boolean mitTextur() {
        return textur != null;
    }

    /** Durchschnittsfarbe 0xRRGGBB oder -1. */
    public int farbe() {
        return farbe;
    }

    public int[] farben() {
        return farben == null ? null : farben.clone();
    }

    /** Anteile in Zehntausendstel Prozent (1000000 = 100 Prozent). */
    public int[] anteile() {
        return anteile == null ? null : anteile.clone();
    }

    public int[] positionen() {
        return positionen == null ? null : positionen.clone();
    }

    /** Grobheit, Kontrast, Gerichtetheit, Richtung, Kanten in Zehntausendsteln. */
    public int[] textur() {
        return textur == null ? null : textur.clone();
    }

    // ---------------------------------------------------------------- Text

    /** Die vier Teile mit | dazwischen. */
    public String text() {
        return farbtext() + "|" + histogrammtext() + "|" + positionstext() + "|" + texturtext();
    }

    public String farbtext() {
        return farbe < 0 ? "" : hex(farbe);
    }

    public String histogrammtext() {
        if (farben == null) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < farben.length; i++) {
            b.append(i > 0 ? " " : "").append(hex(farben[i])).append(':').append(zahl(anteile[i]));
        }
        return b.toString();
    }

    public String positionstext() {
        if (positionen == null) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < positionen.length; i++) {
            b.append(i > 0 ? " " : "").append(hex(positionen[i]));
        }
        return b.toString();
    }

    public String texturtext() {
        if (textur == null) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < textur.length; i++) {
            b.append(i > 0 ? " " : "").append(zahl(textur[i]));
        }
        return b.toString();
    }

    /** Liest die Form von text(); mit ORDX-0701, wenn etwas nicht stimmt. */
    public static Merkmale lesen(String text) throws Bearbeitungsfehler {
        Merkmale m = new Merkmale();
        if (text == null) {
            return m;
        }
        List<String> teile = teile(text, '|');
        if (teile.size() != 4) {
            throw fehler("vier Teile mit | erwartet, " + teile.size() + " gefunden");
        }
        String f = teile.get(0).trim();
        if (!f.isEmpty()) {
            m.farbe = farbe(f);
        }
        List<String> h = worte(teile.get(1));
        if (!h.isEmpty()) {
            if (h.size() > MAX_FARBEN) {
                throw fehler("Histogramm mit " + h.size() + " Farben (hoechstens " + MAX_FARBEN + ")");
            }
            m.farben = new int[h.size()];
            m.anteile = new int[h.size()];
            for (int i = 0; i < h.size(); i++) {
                int k = h.get(i).indexOf(':');
                if (k < 0) {
                    throw fehler("Farbe:Anteil erwartet, nicht " + h.get(i));
                }
                m.farben[i] = farbe(h.get(i).substring(0, k));
                m.anteile[i] = zahl(h.get(i).substring(k + 1));
            }
        }
        List<String> p = worte(teile.get(2));
        if (!p.isEmpty()) {
            if (p.size() > FELDER) {
                throw fehler(p.size() + " Positionsfarben (hoechstens " + FELDER + ")");
            }
            m.positionen = new int[p.size()];
            for (int i = 0; i < p.size(); i++) {
                m.positionen[i] = farbe(p.get(i));
            }
        }
        List<String> t = worte(teile.get(3));
        if (!t.isEmpty()) {
            if (t.size() != TEXTURWERTE) {
                throw fehler(t.size() + " Texturwerte (" + TEXTURWERTE + " erwartet)");
            }
            m.textur = new int[TEXTURWERTE];
            for (int i = 0; i < TEXTURWERTE; i++) {
                m.textur[i] = zahl(t.get(i));
            }
            if (m.textur[RICHTUNG] >= 180 * EINHEIT) {
                m.textur[RICHTUNG] = m.textur[RICHTUNG] % (180 * EINHEIT);
            }
        }
        return m;
    }

    private static Bearbeitungsfehler fehler(String text) {
        return new Bearbeitungsfehler(new Befund(Meldung.MERKMAL_UNGUELTIG, text));
    }

    private static List<String> teile(String s, char trenner) {
        List<String> l = new ArrayList<String>();
        int von = 0;
        for (int i = 0; i <= s.length(); i++) {
            if (i == s.length() || s.charAt(i) == trenner) {
                l.add(s.substring(von, i));
                von = i + 1;
            }
        }
        return l;
    }

    private static List<String> worte(String s) {
        List<String> l = new ArrayList<String>();
        for (String w : teile(s, ' ')) {
            if (!w.isEmpty()) {
                l.add(w);
            }
        }
        return l;
    }

    private static int farbe(String s) throws Bearbeitungsfehler {
        if (s.length() == 6) {
            int f = 0;
            for (int i = 0; i < 6; i++) {
                int z = Character.digit(s.charAt(i), 16);
                if (z < 0) {
                    f = -1;
                    break;
                }
                f = f << 4 | z;
            }
            if (f >= 0) {
                return f;
            }
        }
        throw fehler("Farbe als sechs Hexziffern erwartet, nicht " + s);
    }

    /** Dezimalzahl ab 0 mit Punkt, auf vier Stellen gerundet. */
    private static int zahl(String s) throws Bearbeitungsfehler {
        long g = 0;
        int stellen = -1;
        boolean ziffer = false;
        boolean auf = false;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '.' && stellen < 0) {
                stellen = 0;
            } else if (c >= '0' && c <= '9') {
                ziffer = true;
                if (stellen < 4) {
                    g = 10 * g + (c - '0');
                    if (stellen >= 0) {
                        stellen++;
                    }
                } else if (stellen == 4) {
                    auf = c >= '5';
                    stellen++;
                }
                if (g > 1000000000L) {
                    throw fehler("Zahl zu gross: " + s);
                }
            } else {
                throw fehler("Zahl ab 0 erwartet, nicht " + s);
            }
        }
        if (!ziffer) {
            throw fehler("Zahl ab 0 erwartet, nicht " + s);
        }
        for (int i = Math.max(0, stellen); i < 4; i++) {
            g *= 10;
        }
        g += auf ? 1 : 0;
        if (g > 1000 * (long) EINHEIT) {
            throw fehler("Zahl zu gross: " + s);
        }
        return (int) g;
    }

    /** Zehntausendstel als Dezimalzahl mit Punkt, ohne Nullen am Ende. */
    static String zahl(long v) {
        String s = String.valueOf(v / EINHEIT);
        int rest = (int) (v % EINHEIT);
        if (rest == 0) {
            return s;
        }
        String n = String.valueOf(EINHEIT + rest).substring(1);
        int e = 4;
        while (n.charAt(e - 1) == '0') {
            e--;
        }
        return s + "." + n.substring(0, e);
    }

    static String hex(int rgb) {
        String s = Integer.toHexString(0x1000000 | rgb & 0xFFFFFF);
        return s.substring(1).toUpperCase(java.util.Locale.ROOT);
    }
}
