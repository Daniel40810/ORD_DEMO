package com.dan.orddemo.generator;

/**
 * Fundort des Kuestenarchivs. Entspricht einer Zeile in KA_ORT.
 * Die Koordinaten sind auf drei Nachkommastellen gerundet (etwa 100 m)
 * und nur ungefaehr - fuer ein Beispielschema genuegt das.
 */
public enum Ort {

    WESTERHEVER("Leuchtturm Westerheversand", "Nordsee", "Westerhever", 54.373, 8.641),
    FRIEDRICHSKOOG("Seehundstation Friedrichskoog", "Nordsee", "Friedrichskoog", 54.031, 8.881),
    HELGOLAND("Helgoland, D\u00fcne", "Helgoland", "Helgoland", 54.186, 7.913),
    BUESUM("B\u00fcsumer Hafen", "Nordsee", "B\u00fcsum", 54.127, 8.859),
    TIMMENDORF("Timmendorfer Strand", "Ostsee", "Timmendorfer Strand", 53.995, 10.778),
    NIENDORF("Niendorfer Hafen", "Ostsee", "Niendorf/Ostsee", 53.993, 10.811),
    TRAVEMUENDE("Alter Leuchtturm Travem\u00fcnde", "Ostsee", "Travem\u00fcnde", 53.962, 10.871),
    DAHMESHOEVED("Leuchtturm Dahmesh\u00f6ved", "Ostsee", "Dahme", 54.212, 11.086);

    private final String name;
    private final String region;
    private final String gemeinde;
    private final double breite;
    private final double laenge;

    Ort(String name, String region, String gemeinde, double breite, double laenge) {
        this.name = name;
        this.region = region;
        this.gemeinde = gemeinde;
        this.breite = breite;
        this.laenge = laenge;
    }

    public String getKuerzel() {
        return name();
    }

    /** Name wie in KA_ORT.NAME. */
    public String getName() {
        return name;
    }

    /** Nordsee, Ostsee oder Helgoland. */
    public String getRegion() {
        return region;
    }

    /** Gemeinde, fuer XMP (photoshop:City). */
    public String getGemeinde() {
        return gemeinde;
    }

    /** Geografische Breite in Grad (Nord positiv), WGS84. */
    public double getBreite() {
        return breite;
    }

    /** Geografische Laenge in Grad (Ost positiv), WGS84. */
    public double getLaenge() {
        return laenge;
    }
}
