package com.dan.ordx.text;

/**
 * Sammelt Text und haelt den Leerraum klein (ab 0.7.1): Zwischen zwei Zeichen
 * steht hoechstens ein Leerraum, und zwar der staerkste, der gemeldet wurde -
 * Leerzeichen, Tabulator (Zelle, Spalte), neue Zeile, Leerzeile (Seite,
 * Abschnitt). Am Anfang und am Ende steht keiner.
 */
public final class Textfluss {

    public static final int LEERZEICHEN = 1;
    public static final int TABULATOR = 2;
    public static final int ZEILE = 3;
    public static final int LEERZEILE = 4;

    private static final String[] RAUM = {"", " ", "\t", "\n", "\n\n"};

    private final StringBuilder sb = new StringBuilder();
    private int offen;

    /** Meldet Leerraum; er erscheint erst vor dem naechsten Zeichen. */
    public void leer(int art) {
        offen = Math.max(offen, art);
    }

    /** Ein Zeichen; Leerraum wird gemeldet statt geschrieben. */
    public void zeichen(char c) {
        if (c == '\t') {
            leer(TABULATOR);
        } else if (c <= ' ' || c == 0xA0 || c == 0x2028 || c == 0x2029) {
            leer(LEERZEICHEN);
        } else {
            if (offen > 0 && sb.length() > 0) {
                sb.append(RAUM[offen]);
            }
            offen = 0;
            sb.append(c);
        }
    }

    /** Text; Zeilenumbrueche darin sind nur Leerraum (HTML, XML). */
    public void text(String s) {
        for (int i = 0; i < s.length(); i++) {
            zeichen(s.charAt(i));
        }
    }

    /** Text; Zeilenumbrueche bleiben (HTML pre). */
    public void zeilen(String s) {
        for (int i = 0; i < s.length(); i++) {
            if (s.charAt(i) == '\n') {
                leer(ZEILE);
            } else {
                zeichen(s.charAt(i));
            }
        }
    }

    public int laenge() {
        return sb.length();
    }

    /** Steht noch nichts da, oder ist gerade Leerraum gemeldet? */
    public boolean amWortanfang() {
        return offen > 0 || sb.length() == 0;
    }

    @Override
    public String toString() {
        return sb.toString();
    }
}
