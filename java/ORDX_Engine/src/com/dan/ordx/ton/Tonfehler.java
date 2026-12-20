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
}
