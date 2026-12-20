package com.dan.ordx.film;

import com.dan.ordx.Meldung;

/**
 * Bricht das Lesen eines Films mit einem Befund ab. Was bis dahin gelesen
 * ist (Masse, Bildrate, Tonspur ...), bleibt im Ergebnis.
 */
final class Filmfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Meldung meldung;
    private final Object[] werte;

    Filmfehler(Meldung meldung, Object... werte) {
        super(meldung.text(werte));
        this.meldung = meldung;
        this.werte = werte;
    }

    Meldung meldung() {
        return meldung;
    }

    Object[] werte() {
        return werte;
    }
}
