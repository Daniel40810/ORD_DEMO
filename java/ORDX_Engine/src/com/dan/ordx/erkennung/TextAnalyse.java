package com.dan.ordx.erkennung;

import java.nio.charset.Charset;

/**
 * Untersucht, ob Bytes Text sind, und bestimmt Zeichensatz, BOM und Zeilenende.
 *
 * Reihenfolge: BOM (UTF-8, UTF-16, UTF-32) -> Steuerzeichen (NUL oder zu viele
 * Steuerzeichen = kein Text) -> UTF-8-Pruefung -> 8 Bit: Byte 0x80-0x9F
 * spricht fuer windows-1252, sonst ISO-8859-1. Reines ASCII ergibt US-ASCII.
 * Zeichensatznamen sind die kanonischen Java-Namen (UTF-8, ISO-8859-1,
 * windows-1252 ...).
 */
public final class TextAnalyse {

    /** Hoechstens so viele Byte werden untersucht. */
    public static final int FENSTER = 1024 * 1024;

    private boolean text;
    private String bomZeichensatz;
    private int bomLaenge;
    private String zeichensatz;
    private boolean utf8Gueltig;
    private int mehrbyte;
    private int c1;
    private String zeilenende;
    private boolean vollstaendig;
    private int geprueft;
    private String anfang = "";

    private TextAnalyse() {
    }

    /**
     * @param b            die ersten Byte des Inhalts
     * @param n            Anzahl gueltiger Byte in b
     * @param vollstaendig true, wenn b den ganzen Inhalt enthaelt
     */
    public static TextAnalyse pruefen(byte[] b, int n, boolean vollstaendig) {
        TextAnalyse t = new TextAnalyse();
        t.vollstaendig = vollstaendig;
        t.geprueft = n;
        t.bom(b, n);
        if (t.bomZeichensatz != null && t.bomZeichensatz.startsWith("UTF-16")
                || t.bomZeichensatz != null && t.bomZeichensatz.startsWith("UTF-32")) {
            t.breit(b, n);
        } else {
            t.schmal(b, n);
        }
        return t;
    }

    private void bom(byte[] b, int n) {
        if (n >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            bomZeichensatz = "UTF-8";
            bomLaenge = 3;
        } else if (n >= 4 && b[0] == 0 && b[1] == 0 && (b[2] & 0xFF) == 0xFE && (b[3] & 0xFF) == 0xFF) {
            bomZeichensatz = "UTF-32BE";
            bomLaenge = 4;
        } else if (n >= 4 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE && b[2] == 0 && b[3] == 0) {
            bomZeichensatz = "UTF-32LE";
            bomLaenge = 4;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF) {
            bomZeichensatz = "UTF-16BE";
            bomLaenge = 2;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE) {
            bomZeichensatz = "UTF-16LE";
            bomLaenge = 2;
        }
    }

    /** UTF-16/UTF-32 mit BOM: dekodieren und an den Zeichen pruefen. */
    private void breit(byte[] b, int n) {
        int einheit = bomZeichensatz.startsWith("UTF-32") ? 4 : 2;
        int laenge = ((n - bomLaenge) / einheit) * einheit;
        String s;
        try {
            s = new String(b, bomLaenge, laenge, Charset.forName(bomZeichensatz));
        } catch (RuntimeException e) {
            text = false;
            return;
        }
        int steuer = 0;
        int cr = 0;
        int lf = 0;
        int crlf = 0;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '\r') {
                if (i + 1 < s.length() && s.charAt(i + 1) == '\n') {
                    crlf++;
                    i++;
                } else {
                    cr++;
                }
            } else if (c == '\n') {
                lf++;
            } else if (c < 0x20 && c != '\t' && c != '\f' || c == 0x7F) {
                steuer++;
            }
        }
        text = steuer * 200 <= s.length();
        zeichensatz = bomZeichensatz;
        utf8Gueltig = false;
        zeilenende = zeilenende(cr, lf, crlf);
        anfang = s.substring(0, Math.min(s.length(), 4096));
    }

    /** 8-Bit-Zeichensaetze und UTF-8. */
    private void schmal(byte[] b, int n) {
        int steuer = 0;
        int hoch = 0;
        int cr = 0;
        int lf = 0;
        int crlf = 0;
        boolean nul = false;
        for (int i = bomLaenge; i < n; i++) {
            int c = b[i] & 0xFF;
            if (c == '\r') {
                if (i + 1 < n && b[i + 1] == '\n') {
                    crlf++;
                    i++;
                } else if (i + 1 < n || vollstaendig) {
                    cr++;
                }
            } else if (c == '\n') {
                lf++;
            } else if (c == 0) {
                nul = true;
            } else if (c < 0x20 && c != '\t' && c != '\f' || c == 0x7F) {
                if (!(c == 0x1A && i == n - 1 && vollstaendig)) {
                    steuer++;
                }
            } else if (c >= 0x80) {
                hoch++;
                if (c <= 0x9F) {
                    c1++;
                }
            }
        }
        int inhalt = n - bomLaenge;
        utf8Gueltig = utf8(b, bomLaenge, n);
        text = !nul && steuer * 200 <= inhalt && (utf8Gueltig || hoch * 10 <= inhalt * 3);
        zeilenende = zeilenende(cr, lf, crlf);
        if (bomZeichensatz != null) {
            zeichensatz = bomZeichensatz;
        } else if (utf8Gueltig) {
            zeichensatz = mehrbyte > 0 ? "UTF-8" : "US-ASCII";
        } else {
            zeichensatz = c1 > 0 ? "windows-1252" : "ISO-8859-1";
        }
        anfang = new String(b, bomLaenge, Math.min(Math.max(inhalt, 0), 4096),
                java.nio.charset.StandardCharsets.ISO_8859_1);
    }

    /** Strenge UTF-8-Pruefung (keine Ueberlaengen, keine Surrogate). */
    private boolean utf8(byte[] b, int von, int bis) {
        int i = von;
        while (i < bis) {
            int c = b[i] & 0xFF;
            if (c < 0x80) {
                i++;
                continue;
            }
            int folge;
            int min;
            if (c >= 0xC2 && c <= 0xDF) {
                folge = 1;
                min = 0x80;
            } else if (c >= 0xE0 && c <= 0xEF) {
                folge = 2;
                min = 0x800;
            } else if (c >= 0xF0 && c <= 0xF4) {
                folge = 3;
                min = 0x10000;
            } else {
                return false;
            }
            if (i + folge >= bis) {
                // Sequenz reicht ueber das Fensterende: nur bei vollstaendigem Inhalt ein Fehler
                return !vollstaendig;
            }
            int wert = c & (0x3F >> folge);
            for (int k = 1; k <= folge; k++) {
                int f = b[i + k] & 0xFF;
                if ((f & 0xC0) != 0x80) {
                    return false;
                }
                wert = (wert << 6) | (f & 0x3F);
            }
            if (wert < min || wert > 0x10FFFF || (wert >= 0xD800 && wert <= 0xDFFF)) {
                return false;
            }
            mehrbyte++;
            i += folge + 1;
        }
        return true;
    }

    private static String zeilenende(int cr, int lf, int crlf) {
        int arten = (cr > 0 ? 1 : 0) + (lf > 0 ? 1 : 0) + (crlf > 0 ? 1 : 0);
        if (arten == 0) {
            return null;
        }
        if (arten > 1) {
            return "GEMISCHT";
        }
        return crlf > 0 ? "CRLF" : lf > 0 ? "LF" : "CR";
    }

    /** true, wenn der Inhalt als Text gilt. */
    public boolean istText() {
        return text;
    }

    /** Zeichensatz laut BOM oder null. */
    public String bomZeichensatz() {
        return bomZeichensatz;
    }

    public boolean hatBom() {
        return bomZeichensatz != null;
    }

    /** Zeichensatz nach BOM oder Bytemuster. */
    public String zeichensatz() {
        return zeichensatz;
    }

    public boolean utf8Gueltig() {
        return utf8Gueltig;
    }

    /** Anzahl Byte im Bereich 0x80-0x9F (nur 8-Bit-Pruefung). */
    public int c1() {
        return c1;
    }

    public int mehrbyte() {
        return mehrbyte;
    }

    /** LF, CRLF, CR, GEMISCHT oder null (kein Zeilenumbruch). */
    public String zeilenende() {
        return zeilenende;
    }

    public boolean vollstaendig() {
        return vollstaendig;
    }

    public int geprueft() {
        return geprueft;
    }

    /** Die ersten (hoechstens) 4096 Zeichen nach dem BOM, fuer Signaturen in Textform. */
    public String anfang() {
        return anfang;
    }
}
