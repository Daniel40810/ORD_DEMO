package com.dan.ordx;

/** Ein einzelner Befund einer Analyse: Code, Stufe, Text. */
public final class Befund {

    private final Meldung meldung;
    private final String text;

    public Befund(Meldung meldung, Object... werte) {
        this.meldung = meldung;
        this.text = meldung.text(werte);
    }

    public Meldung meldung() {
        return meldung;
    }

    public String code() {
        return meldung.code();
    }

    public Stufe stufe() {
        return meldung.stufe();
    }

    public String text() {
        return text;
    }

    @Override
    public String toString() {
        return code() + " " + stufe() + ": " + text;
    }
}
