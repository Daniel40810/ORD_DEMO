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
}
