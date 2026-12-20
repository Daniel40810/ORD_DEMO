package com.dan.orddemo.generator;

import java.util.List;
import java.util.Locale;

/**
 * Kleiner JSON-Schreiber mit Einrueckung - genug fuer das Manifest,
 * ohne fremde Bibliothek.
 */
final class Json {

    private final StringBuilder sb = new StringBuilder(64 * 1024);
    private int ebene;
    private boolean erstes = true;

    Json objektAuf() {
        wertAnfang();
        sb.append('{');
        ebene++;
        erstes = true;
        return this;
    }

    Json objektZu() {
        ebene--;
        neueZeile();
        sb.append('}');
        erstes = false;
        return this;
    }

    Json listeAuf() {
        wertAnfang();
        sb.append('[');
        ebene++;
        erstes = true;
        return this;
    }

    Json listeZu() {
        ebene--;
        neueZeile();
        sb.append(']');
        erstes = false;
        return this;
    }

    /** Schluessel eines Objektfelds; der Wert folgt mit dem naechsten Aufruf. */
    Json feld(String name) {
        if (!erstes) {
            sb.append(',');
        }
        neueZeile();
        text(name);
        sb.append(": ");
        erstes = true;     // der folgende Wert bekommt kein eigenes Komma
        schluesselOffen = true;
        return this;
    }

    Json wert(String v) {
        wertAnfang();
        if (v == null) {
            sb.append("null");
        } else {
            text(v);
        }
        erstes = false;
        return this;
    }

    Json wert(long v) {
        wertAnfang();
        sb.append(v);
        erstes = false;
        return this;
    }

    Json wert(double v) {
        wertAnfang();
        sb.append(String.format(Locale.ROOT, "%.6f", v));
        erstes = false;
        return this;
    }

    Json wert(boolean v) {
        wertAnfang();
        sb.append(v);
        erstes = false;
        return this;
    }

    /** Liste von Texten in einer Zeile. */
    Json texte(List<String> werte) {
        wertAnfang();
        sb.append('[');
        for (int i = 0; i < werte.size(); i++) {
            if (i > 0) {
                sb.append(", ");
            }
            text(werte.get(i));
        }
        sb.append(']');
        erstes = false;
        return this;
    }

    @Override
    public String toString() {
        return sb.toString() + "\n";
    }

    // ------------------------------------------------------------------

    private boolean schluesselOffen;

    private void wertAnfang() {
        if (schluesselOffen) {
            schluesselOffen = false;
            return;
        }
        if (ebene > 0) {
            if (!erstes) {
                sb.append(',');
            }
            neueZeile();
        }
    }

    private void neueZeile() {
        sb.append('\n');
        for (int i = 0; i < ebene; i++) {
            sb.append("  ");
        }
    }

    private void text(String s) {
        sb.append('"');
        for (char c : s.toCharArray()) {
            switch (c) {
                case '"':  sb.append("\\\""); break;
                case '\\': sb.append("\\\\"); break;
                case '\n': sb.append("\\n"); break;
                case '\r': sb.append("\\r"); break;
                case '\t': sb.append("\\t"); break;
                default:
                    if (c < 0x20) {
                        sb.append(String.format("\\u%04x", (int) c));
                    } else {
                        sb.append(c);
                    }
            }
        }
        sb.append('"');
    }
}
