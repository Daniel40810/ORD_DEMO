package com.dan.ordx.json;

import java.util.Iterator;
import java.util.List;
import java.util.Map;

/**
 * Schreibt JSON aus Map, List, String, Number, Boolean und null.
 *
 * Alles ausserhalb von ASCII wird als \\uXXXX geschrieben. Das Ergebnis ist
 * damit reines ASCII und kommt unveraendert durch jede Zeichensatz-Wandlung
 * (Java-String -> VARCHAR2 -> JSON_OBJECT_T).
 */
public final class JsonSchreiber {

    private JsonSchreiber() {
    }

    public static String schreiben(Object wert) {
        StringBuilder sb = new StringBuilder(256);
        wert(sb, wert);
        return sb.toString();
    }

    private static void wert(StringBuilder sb, Object w) {
        if (w == null) {
            sb.append("null");
        } else if (w instanceof String) {
            text(sb, (String) w);
        } else if (w instanceof Boolean) {
            sb.append(((Boolean) w).booleanValue() ? "true" : "false");
        } else if (w instanceof Double || w instanceof Float) {
            double d = ((Number) w).doubleValue();
            if (Double.isNaN(d) || Double.isInfinite(d)) {
                sb.append("null");
            } else if (d == Math.rint(d) && Math.abs(d) < 1e15) {
                sb.append((long) d);
            } else {
                sb.append(d);
            }
        } else if (w instanceof Number) {
            sb.append(w.toString());
        } else if (w instanceof Map) {
            sb.append('{');
            Iterator<? extends Map.Entry<?, ?>> it = ((Map<?, ?>) w).entrySet().iterator();
            while (it.hasNext()) {
                Map.Entry<?, ?> e = it.next();
                text(sb, String.valueOf(e.getKey()));
                sb.append(':');
                wert(sb, e.getValue());
                if (it.hasNext()) {
                    sb.append(',');
                }
            }
            sb.append('}');
        } else if (w instanceof List) {
            sb.append('[');
            List<?> l = (List<?>) w;
            for (int i = 0; i < l.size(); i++) {
                if (i > 0) {
                    sb.append(',');
                }
                wert(sb, l.get(i));
            }
            sb.append(']');
        } else {
            text(sb, w.toString());
        }
    }

    private static void text(StringBuilder sb, String s) {
        sb.append('"');
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '"':
                    sb.append("\\\"");
                    break;
                case '\\':
                    sb.append("\\\\");
                    break;
                case '\n':
                    sb.append("\\n");
                    break;
                case '\r':
                    sb.append("\\r");
                    break;
                case '\t':
                    sb.append("\\t");
                    break;
                default:
                    if (c < 0x20 || c > 0x7E) {
                        sb.append(String.format(java.util.Locale.ROOT, "\\u%04x", (int) c));
                    } else {
                        sb.append(c);
                    }
            }
        }
        sb.append('"');
    }
}
