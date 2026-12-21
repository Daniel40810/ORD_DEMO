package com.dan.ordx.ton;

import com.dan.ordx.Meldung;

/**
 * Bricht das Lesen eines Klangs mit einem Befund ab. Was bis dahin gelesen
 * ist (Kanaele, Abtastrate ...), bleibt im Ergebnis.
 */
final class Tonfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Meldung meldung;
    private final Object[] werte;
    private long versatz = -1;

    Tonfehler(Meldung meldung, Object... werte) {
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
    Tonfehler bei(long stelle) {
        this.versatz = stelle;
        return this;
    }

    /** Stelle des Befunds oder -1. */
    long versatz() {
        return versatz;
    }
}
