package com.dan.orddemo.generator.audio;

import java.util.Collections;
import java.util.List;

/**
 * Texte, die in die Audiodatei geschrieben werden.
 */
public final class AudioMetadaten {

    public static final String KUENSTLER = "K\u00fcstenarchiv ORD_DEMO";
    public static final String RECHTE = "Synthetisch erzeugt, frei verwendbar";

    private final String titel;
    private final String sammlung;
    private final String beschreibung;
    private final List<String> schlagworte;
    private final String datum;
    private final String ort;
    private final double breite;
    private final double laenge;
    private final String software;

    public AudioMetadaten(String titel, String sammlung, String beschreibung, List<String> schlagworte,
                          String datum, String ort, double breite, double laenge, String software) {
        this.titel = titel;
        this.sammlung = sammlung;
        this.beschreibung = beschreibung;
        this.schlagworte = Collections.unmodifiableList(schlagworte);
        this.datum = datum;
        this.ort = ort;
        this.breite = breite;
        this.laenge = laenge;
        this.software = software;
    }

    public String getTitel() {
        return titel;
    }

    /** Name der Sammlung; steht als Album (RIFF IPRD, AU album). */
    public String getSammlung() {
        return sammlung;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    public List<String> getSchlagworte() {
        return schlagworte;
    }

    /** Schlagworte mit Semikolon getrennt, wie im RIFF-Feld IKEY ueblich. */
    public String getSchlagworteText() {
        StringBuilder sb = new StringBuilder();
        for (String s : schlagworte) {
            if (sb.length() > 0) {
                sb.append("; ");
            }
            sb.append(s);
        }
        return sb.toString();
    }

    /** Aufnahmedatum JJJJ-MM-TT. */
    public String getDatum() {
        return datum;
    }

    public String getOrt() {
        return ort;
    }

    public double getBreite() {
        return breite;
    }

    public double getLaenge() {
        return laenge;
    }

    public String getSoftware() {
        return software;
    }
}
