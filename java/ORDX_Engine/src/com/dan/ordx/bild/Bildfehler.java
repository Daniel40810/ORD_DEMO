package com.dan.ordx.bild;

import com.dan.ordx.Meldung;

/**
 * Bricht das Lesen eines Bildes mit einem Befund ab. Die Leser werfen ihn,
 * BildLeser macht daraus den Befund im Ergebnis; was bis dahin gelesen ist
 * (Masse, Formate), bleibt erhalten.
 */
final class Bildfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Meldung meldung;
    private final Object[] werte;
    private long versatz = -1;

    Bildfehler(Meldung meldung, Object... werte) {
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

    /** Stelle im Inhalt, auf die sich der Befund bezieht (ab 0.4.1, nur fuer den Beobachter). */
    Bildfehler bei(long stelle) {
        this.versatz = stelle;
        return this;
    }

    /** Stelle des Befunds oder -1. */
    long versatz() {
        return versatz;
    }
}
