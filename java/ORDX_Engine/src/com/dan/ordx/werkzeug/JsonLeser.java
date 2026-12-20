package com.dan.ordx.werkzeug;

import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Kleiner JSON-Leser fuer das Manifest (Werkzeug, nicht Teil der Engine in der DB).
 * Ergebnis: Map, List, String, Long, Double, Boolean oder null.
 */
public final class JsonLeser {

    private final String s;
    private int i;

    private JsonLeser(String s) {
        this.s = s;
    }

    public static Object lesen(String text) {
        JsonLeser l = new JsonLeser(text);
        l.leer();
        Object w = l.wert();
        l.leer();
        if (l.i != l.s.length()) {
            throw l.fehler("Text nach dem Ende");
        }
        return w;
    }

    private Object wert() {
        leer();
        if (i >= s.length()) {
            throw fehler("unerwartetes Ende");
        }
        char c = s.charAt(i);
        switch (c) {
            case '{':
                return objekt();
            case '[':
                return liste();
            case '"':
                return text();
            case 't':
                wort("true");
                return Boolean.TRUE;
            case 'f':
                wort("false");
                return Boolean.FALSE;
            case 'n':
                wort("null");
                return null;
            default:
                return zahl();
        }
    }

    private Map<String, Object> objekt() {
        Map<String, Object> m = new LinkedHashMap<>();
        i++;
        leer();
        if (s.charAt(i) == '}') {
            i++;
            return m;
        }
        while (true) {
            leer();
            String k = text();
            leer();
            erwarte(':');
            m.put(k, wert());
            leer();
            if (s.charAt(i) == ',') {
                i++;
            } else {
                erwarte('}');
                return m;
            }
        }
    }

    private List<Object> liste() {
        List<Object> l = new ArrayList<>();
        i++;
        leer();
        if (s.charAt(i) == ']') {
            i++;
            return l;
        }
        while (true) {
            l.add(wert());
            leer();
            if (s.charAt(i) == ',') {
                i++;
            } else {
                erwarte(']');
                return l;
            }
        }
    }

    private String text() {
        erwarte('"');
        StringBuilder sb = new StringBuilder();
        while (true) {
            char c = s.charAt(i++);
            if (c == '"') {
                return sb.toString();
            }
            if (c != '\\') {
                sb.append(c);
                continue;
            }
            char e = s.charAt(i++);
            switch (e) {
                case 'n':
                    sb.append('\n');
                    break;
                case 'r':
                    sb.append('\r');
                    break;
                case 't':
                    sb.append('\t');
                    break;
                case 'b':
                    sb.append('\b');
                    break;
                case 'f':
                    sb.append('\f');
                    break;
                case 'u':
                    sb.append((char) Integer.parseInt(s.substring(i, i + 4), 16));
                    i += 4;
                    break;
                default:
                    sb.append(e);
            }
        }
    }

    private Object zahl() {
        int a = i;
        while (i < s.length() && "+-0123456789.eE".indexOf(s.charAt(i)) >= 0) {
            i++;
        }
        String z = s.substring(a, i);
        if (z.isEmpty()) {
            throw fehler("Wert erwartet");
        }
        if (z.indexOf('.') >= 0 || z.indexOf('e') >= 0 || z.indexOf('E') >= 0) {
            return Double.valueOf(z);
        }
        return Long.valueOf(z);
    }

    private void wort(String w) {
        if (!s.startsWith(w, i)) {
            throw fehler(w + " erwartet");
        }
        i += w.length();
    }

    private void erwarte(char c) {
        if (i >= s.length() || s.charAt(i) != c) {
            throw fehler("'" + c + "' erwartet");
        }
        i++;
    }

    private void leer() {
        while (i < s.length() && Character.isWhitespace(s.charAt(i))) {
            i++;
        }
    }

    private IllegalArgumentException fehler(String text) {
        return new IllegalArgumentException("JSON: " + text + " bei Zeichen " + i);
    }
}
