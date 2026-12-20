package com.dan.ordx.ton;

import java.nio.charset.Charset;
import java.util.List;

/**
 * Text in Metadatenfeldern (RIFF-INFO, AU-Anmerkung, AIFF-Textbloecke,
 * QuickTime-Benutzerdaten): Zeichensatz bestimmen und dekodieren.
 *
 * Regel: gueltiges UTF-8 mit Mehrbytezeichen ist UTF-8; Byte 0x80-0x9F spricht
 * fuer windows-1252; andere Byte ueber 0x7F fuer ISO-8859-1; reines ASCII
 * ergibt die Vorgabe des Formats (RIFF-INFO: ISO-8859-1 laut Spezifikation,
 * AIFF: US-ASCII, AU: US-ASCII).
 */
public final class Feldtext {

    private Feldtext() {
    }

    /** Zeichensatz aller Felder zusammen; null ohne Felder. */
    public static String erkennen(List<byte[]> texte, String beiAscii) {
        if (texte.isEmpty()) {
            return null;
        }
        boolean hoch = false;
        boolean c1 = false;
        boolean utf8 = true;
        boolean mehrbyte = false;
        for (byte[] t : texte) {
            int i = 0;
            while (i < t.length) {
                int c = t[i] & 0xFF;
                if (c < 0x80) {
                    i++;
                    continue;
                }
                hoch = true;
                if (c >= 0x80 && c <= 0x9F) {
                    c1 = true;
                }
                int folge = c >= 0xF0 && c <= 0xF4 ? 3 : c >= 0xE0 ? 2 : c >= 0xC2 && c <= 0xDF ? 1 : -1;
                if (folge < 0 || i + folge >= t.length) {
                    utf8 = false;
                    i++;
                    continue;
                }
                boolean ok = true;
                for (int k = 1; k <= folge; k++) {
                    if ((t[i + k] & 0xC0) != 0x80) {
                        ok = false;
                    }
                }
                if (ok) {
                    mehrbyte = true;
                    i += folge + 1;
                } else {
                    utf8 = false;
                    i++;
                }
            }
        }
        if (!hoch) {
            return beiAscii;
        }
        if (utf8 && mehrbyte) {
            return "UTF-8";
        }
        return c1 ? "windows-1252" : "ISO-8859-1";
    }

    /** Dekodiert und schneidet abschliessende Nullbyte und Leerraum ab. */
    public static String dekodieren(byte[] b, int off, int len, String zeichensatz) {
        int ende = off + len;
        while (ende > off && (b[ende - 1] == 0 || b[ende - 1] == ' ' || b[ende - 1] == '\n'
                || b[ende - 1] == '\r')) {
            ende--;
        }
        Charset cs;
        try {
            cs = Charset.forName(zeichensatz == null ? "ISO-8859-1" : zeichensatz);
        } catch (RuntimeException e) {
            cs = Charset.forName("ISO-8859-1");
        }
        return new String(b, off, ende - off, cs);
    }
}
