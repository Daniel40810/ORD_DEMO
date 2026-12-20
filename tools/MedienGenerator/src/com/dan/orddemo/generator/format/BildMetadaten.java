package com.dan.orddemo.generator.format;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

/**
 * Die Angaben, die als EXIF und XMP in ein Bild geschrieben werden.
 */
public final class BildMetadaten {

    private final String titel;
    private final String beschreibung;
    private final List<String> schlagworte;
    private final String aufnahmeIso;
    private final String aufnahmeExif;
    private final String gemeinde;
    private final double breite;
    private final double laenge;

    public BildMetadaten(String titel, String beschreibung, List<String> schlagworte,
                         String aufnahmeIso, String aufnahmeExif, String gemeinde,
                         double breite, double laenge) {
        this.titel = titel;
        this.beschreibung = beschreibung;
        this.schlagworte = Collections.unmodifiableList(new ArrayList<String>(schlagworte));
        this.aufnahmeIso = aufnahmeIso;
        this.aufnahmeExif = aufnahmeExif;
        this.gemeinde = gemeinde;
        this.breite = breite;
        this.laenge = laenge;
    }

    public String getTitel() {
        return titel;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    public List<String> getSchlagworte() {
        return schlagworte;
    }

    public String getAufnahmeIso() {
        return aufnahmeIso;
    }

    public String getAufnahmeExif() {
        return aufnahmeExif;
    }

    public String getGemeinde() {
        return gemeinde;
    }

    public double getBreite() {
        return breite;
    }

    public double getLaenge() {
        return laenge;
    }
}
