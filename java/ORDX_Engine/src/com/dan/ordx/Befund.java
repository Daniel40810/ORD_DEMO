package com.dan.ordx;

/** Ein einzelner Befund einer Analyse: Code, Stufe, Text. */
public final class Befund {

    private final Meldung meldung;
    private final String text;

    public Befund(Meldung meldung, Object... werte) {
        this.meldung = meldung;
        this.text = meldung.text(werte);
    }

    private Befund(Meldung meldung, String text, boolean roh) {
        this.meldung = meldung;
        this.text = text;
    }

    /** Befund mit fertigem Text (etwa ein Befund mit vorangestelltem Zusammenhang). */
    public static Befund mitText(Meldung meldung, String text) {
        return new Befund(meldung, text, true);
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
