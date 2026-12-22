package com.dan.ordx.text;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Text aus HTML, XML und GPX (ab 0.7.1). Ein eigener, nachsichtiger Leser
 * statt SAX: So liefert auch ein Dokument Text, das nicht wohlgeformt ist, und
 * jede Java-Umgebung liefert denselben.
 *
 * HTML  title, Text, alt von Bildern; ohne script, style, template, Kommentare
 *       und meta. Blockelemente beginnen eine Zeile, Zellen einen Tabulator,
 *       alles andere trennt nicht (&lt;b&gt;Leucht&lt;/b&gt;turm ist ein Wort).
 * XML   der Inhalt aller Elemente, je Element eine Zeile, und die Attribute,
 *       die ein Wort ab vier Buchstaben enthalten (name="Helgoland"), ausser
 *       Verweisen, Kennungen und Namensraeumen.
 * GPX   nur Inhalte mit zwei Buchstaben hintereinander (Namen, Beschreibungen,
 *       Schlagworte); Hoehen, Zeiten und alle Attribute sind Messwerte.
 */
final class Markuptext {

    static final int HTML = 0;
    static final int XML = 1;
    static final int GPX = 2;

    private static final String BLOCK = " address article aside blockquote body br caption center dd details dialog dir "
        + "div dl dt fieldset figcaption figure footer form frame h1 h2 h3 h4 h5 h6 head header hr html legend li main "
        + "menu nav noscript ol optgroup option p pre section select summary table tbody textarea tfoot thead title tr "
        + "ul ";
    private static final String ZELLE = " td th ";
    private static final String OHNE_TEXT = " script style template ";
    private static final String KEIN_TEXTATTRIBUT = " id idref ref href src class style true false ";
    private static final Pattern EIGENE = Pattern.compile("<!ENTITY\\s+([A-Za-z_][\\w.-]*)\\s+(?:\"([^\"]*)\"|'([^']*)')\\s*>");
    private static final int MAX_VERWEIS = 32;

    private final String s;
    private final int n;
    private final int modus;
    private final Textfluss aus = new Textfluss();
    private final StringBuilder knoten = new StringBuilder();
    private final Map<String, String> eigene = new HashMap<String, String>();
    private int pre;

    private Markuptext(String s, int modus) {
        this.s = s;
        this.n = s.length();
        this.modus = modus;
    }

    static String lesen(String s, int modus) {
        Markuptext m = new Markuptext(s, modus);
        m.lauf();
        return m.aus.toString();
    }

    private void lauf() {
        int i = 0;
        while (i < n) {
            char c = s.charAt(i);
            if (c == '<') {
                int j = markup(i);
                if (j > i) {
                    i = j;
                    continue;
                }
            } else if (c == '&') {
                int semikolon = s.indexOf(';', i + 1);
                if (semikolon > i + 1 && semikolon - i <= MAX_VERWEIS) {
                    String z = verweis(s.substring(i + 1, semikolon), true);
                    if (z != null) {
                        knoten.append(z);
                        i = semikolon + 1;
                        continue;
                    }
                }
            }
            knoten.append(c);
            i++;
        }
        knotenEnde();
    }

    /** Verarbeitet, was bei i mit "&lt;" beginnt; liefert die Stelle danach oder i, wenn es Text ist. */
    private int markup(int i) {
        if (s.startsWith("<!--", i)) {
            return nach("-->", i + 4);
        }
        if (s.startsWith("<![CDATA[", i)) {
            int ende = s.indexOf("]]>", i + 9);
            knoten.append(s, i + 9, ende < 0 ? n : ende);
            return ende < 0 ? n : ende + 3;
        }
        if (s.startsWith("<!", i)) {
            return doctype(i);
        }
        if (s.startsWith("<?", i)) {
            return nach(modus == HTML ? ">" : "?>", i + 2);
        }
        int p = i + 1;
        boolean schluss = p < n && s.charAt(p) == '/';
        if (schluss) {
            p++;
        }
        if (p >= n || !(Character.isLetter(s.charAt(p)) || s.charAt(p) == '_')) {
            return i;
        }
        int a = p;
        while (p < n && !leer(s.charAt(p)) && s.charAt(p) != '>' && s.charAt(p) != '/') {
            p++;
        }
        String name = s.substring(a, p);
        if (modus == HTML) {
            name = name.toLowerCase(Locale.ROOT);
        }
        vorElement(name, schluss);
        boolean leeresElement = false;
        while (p < n && s.charAt(p) != '>') {
            char c = s.charAt(p);
            if (leer(c) || c == '/') {
                leeresElement = c == '/';
                p++;
                continue;
            }
            leeresElement = false;
            int an = p;
            while (p < n && !leer(s.charAt(p)) && s.charAt(p) != '=' && s.charAt(p) != '>' && s.charAt(p) != '/') {
                p++;
            }
            String attribut = s.substring(an, p);
            int q = p;
            while (q < n && leer(s.charAt(q))) {
                q++;
            }
            String wert = null;
            if (q < n && s.charAt(q) == '=') {
                q++;
                while (q < n && leer(s.charAt(q))) {
                    q++;
                }
                if (q < n && (s.charAt(q) == '"' || s.charAt(q) == '\'')) {
                    int ende = s.indexOf(s.charAt(q), q + 1);
                    wert = s.substring(q + 1, ende < 0 ? n : ende);
                    q = ende < 0 ? n : ende + 1;
                } else {
                    int w = q;
                    while (q < n && !leer(s.charAt(q)) && s.charAt(q) != '>') {
                        q++;
                    }
                    wert = s.substring(w, q);
                }
                p = q;
            } else if (p == an) {
                p++;                 // ein einzelnes Zeichen, das kein Name ist
            }
            if (wert != null && !schluss) {
                attribut(name, attribut, wert);
            }
        }
        p = Math.min(n, p + 1);
        if (modus == HTML) {
            if (!schluss && !leeresElement && in(OHNE_TEXT, name)) {
                return ueberspringen(name, p);
            }
            if (name.equals("pre")) {
                pre = Math.max(0, pre + (schluss ? -1 : 1));
            }
        }
        return p;
    }

    /** Beginn oder Ende eines Elements: was davor stand, ist ein fertiges Stueck Text. */
    private void vorElement(String name, boolean schluss) {
        knotenEnde();
        if (modus != HTML || in(BLOCK, name)) {
            aus.leer(Textfluss.ZEILE);
        } else if (in(ZELLE, name)) {
            aus.leer(Textfluss.TABULATOR);
        }
    }

    private void knotenEnde() {
        if (knoten.length() == 0) {
            return;
        }
        String t = knoten.toString();
        knoten.setLength(0);
        if (modus == GPX && buchstaben(t) < 2) {
            return;
        }
        if (pre > 0) {
            aus.zeilen(t);
        } else {
            aus.text(t);
        }
    }

    private void attribut(String element, String name, String wert) {
        if (modus == HTML) {
            if (name.equalsIgnoreCase("alt") && (element.equals("img") || element.equals("area")
                                                 || element.equals("input"))) {
                aus.leer(Textfluss.LEERZEICHEN);
                aus.text(aufloesen(wert));
                aus.leer(Textfluss.LEERZEICHEN);
            }
            return;
        }
        if (modus == GPX || name.startsWith("xml") || name.startsWith("xsi:")
                || in(KEIN_TEXTATTRIBUT, name.toLowerCase(Locale.ROOT)) || wert.contains("://")
                || wert.startsWith("urn:") || in(KEIN_TEXTATTRIBUT, wert)) {
            return;
        }
        String t = aufloesen(wert);
        if (buchstaben(t) >= 4) {
            aus.leer(Textfluss.ZEILE);
            aus.text(t);
            aus.leer(Textfluss.ZEILE);
        }
    }

    /** Laengste Folge von Buchstaben. */
    private static int buchstaben(String t) {
        int lang = 0;
        int jetzt = 0;
        for (int i = 0; i < t.length(); i++) {
            jetzt = Character.isLetter(t.charAt(i)) ? jetzt + 1 : 0;
            lang = Math.max(lang, jetzt);
        }
        return lang;
    }

    /** Zeichenverweise in einem Attribut. */
    private String aufloesen(String t) {
        if (t.indexOf('&') < 0) {
            return t;
        }
        StringBuilder sb = new StringBuilder(t.length());
        int i = 0;
        while (i < t.length()) {
            char c = t.charAt(i);
            if (c == '&') {
                int semikolon = t.indexOf(';', i + 1);
                String z = semikolon > i + 1 && semikolon - i <= MAX_VERWEIS
                    ? verweis(t.substring(i + 1, semikolon), true) : null;
                if (z != null) {
                    sb.append(z);
                    i = semikolon + 1;
                    continue;
                }
            }
            sb.append(c);
            i++;
        }
        return sb.toString();
    }

    /** Eigene Entitaeten des Dokuments nur eine Ebene tief: so bleibt der Text endlich. */
    private String verweis(String name, boolean mitEigenen) {
        if (mitEigenen && eigene.containsKey(name)) {
            return eigene.get(name);
        }
        return Entitaeten.zeichen(name);
    }

    /** DOCTYPE mit seinem inneren Teil; merkt sich dessen einfache Entitaeten. */
    private int doctype(int i) {
        int p = i + 2;
        char ende = 0;
        int tiefe = 0;
        while (p < n) {
            char c = s.charAt(p);
            if (ende != 0) {
                if (c == ende) {
                    ende = 0;
                }
            } else if (s.startsWith("<!--", p)) {
                p = nach("-->", p + 4);
                continue;
            } else if (c == '"' || c == '\'') {
                ende = c;
            } else if (c == '[') {
                tiefe++;
            } else if (c == ']') {
                tiefe--;
            } else if (c == '>' && tiefe <= 0) {
                p++;
                break;
            }
            p++;
        }
        if (modus != HTML) {
            Matcher m = EIGENE.matcher(s.substring(i, Math.min(p, n)));
            while (m.find()) {
                String roh = m.group(2) != null ? m.group(2) : m.group(3);
                if (!eigene.containsKey(m.group(1)) && roh.indexOf('<') < 0) {
                    eigene.put(m.group(1), aufloesen(roh));
                }
            }
        }
        return Math.min(p, n);
    }

    /** Hinter das Schlusselement von script, style oder template. */
    private int ueberspringen(String name, int p) {
        String ende = "</" + name;
        for (int i = p; i <= n - ende.length(); i++) {
            if (s.charAt(i) == '<' && s.regionMatches(true, i, ende, 0, ende.length())) {
                return nach(">", i);
            }
        }
        return n;
    }

    private int nach(String t, int ab) {
        int i = s.indexOf(t, Math.min(ab, n));
        return i < 0 ? n : i + t.length();
    }

    private static boolean leer(char c) {
        return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == '\f';
    }

    private static boolean in(String liste, String name) {
        return !name.isEmpty() && name.indexOf(' ') < 0 && liste.contains(" " + name + " ");
    }
}
