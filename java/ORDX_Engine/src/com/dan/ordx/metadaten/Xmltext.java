package com.dan.ordx.metadaten;

/**
 * Text fuer die Metadaten-Dokumente: maskiert und ohne Zeichen, die XML 1.0
 * nicht erlaubt - die werden wie bei Oracle zum Leerzeichen (Schema iptc:
 * "Illegal XML characters are replaced with the space character").
 */
final class Xmltext {

    private Xmltext() {
    }

    static void anhaengen(StringBuilder sb, String s, boolean attribut) {
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '&') {
                sb.append("&amp;");
            } else if (c == '<') {
                sb.append("&lt;");
            } else if (c == '>') {
                sb.append("&gt;");
            } else if (c == '"' && attribut) {
                sb.append("&quot;");
            } else if (c == '\r') {
                sb.append("&#13;");
            } else if ((c == '\n' || c == '\t') && attribut) {
                sb.append("&#").append((int) c).append(';');
            } else if (c == '\n' || c == '\t') {
                sb.append(c);
            } else if (c < 0x20 || c == 0xFFFE || c == 0xFFFF) {
                sb.append(' ');
            } else if (Character.isHighSurrogate(c)) {
                if (i + 1 < s.length() && Character.isLowSurrogate(s.charAt(i + 1))) {
                    sb.append(c).append(s.charAt(++i));
                } else {
                    sb.append(' ');
                }
            } else if (Character.isLowSurrogate(c)) {
                sb.append(' ');
            } else {
                sb.append(c);
            }
        }
    }

    /** Element mit Text; nichts bei null. */
    static void element(StringBuilder sb, String einzug, String name, String tag, String wert) {
        if (wert == null) {
            return;
        }
        sb.append(einzug).append('<').append(name);
        if (tag != null) {
            sb.append(" tag=\"").append(tag).append('"');
        }
        sb.append('>');
        anhaengen(sb, wert, false);
        sb.append("</").append(name).append(">\n");
    }
}
