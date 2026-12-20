package com.dan.ordx;

/**
 * Schwere eines Befunds und Gesamtstatus einer Analyse.
 *
 * OK: gueltig (ein Befund der Stufe OK ist ein Hinweis) -
 * WARNUNG: lesbar, aber etwas stimmt nicht (Endung, Laenge, Dublette) -
 * FEHLER: nicht verwertbar.
 */
public enum Stufe {
    OK,
    WARNUNG,
    FEHLER;

    /** Die schwerere von zwei Stufen. */
    public Stufe max(Stufe andere) {
        return andere != null && andere.ordinal() > ordinal() ? andere : this;
    }
}
