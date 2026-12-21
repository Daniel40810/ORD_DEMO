package com.dan.ordx.bearbeitung;

import com.dan.ordx.Befund;
import com.dan.ordx.Meldung;

/**
 * Bricht eine Bearbeitung mit einem Befund ab: ungueltiger Befehl, nicht
 * unterstuetztes Ziel, unlesbare Quelle (dann mit dem Befund der Analyse).
 * Die Werkstatt macht daraus ein Ergebnis mit Status FEHLER.
 */
public final class Bearbeitungsfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Befund befund;

    public Bearbeitungsfehler(Meldung meldung, Object... werte) {
        this(new Befund(meldung, werte));
    }

    public Bearbeitungsfehler(Befund befund) {
        super(befund.code() + ": " + befund.text());
        this.befund = befund;
    }

    public Befund befund() {
        return befund;
    }
}
