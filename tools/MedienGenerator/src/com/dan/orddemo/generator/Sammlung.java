package com.dan.orddemo.generator;

/**
 * Sammlung (Thema) des Kuestenarchivs. Entspricht einer Zeile in KA_SAMMLUNG.
 */
public enum Sammlung {

    LEUCHTTURM("Leuchtt\u00fcrme", "#C81E1E", "Leuchtt\u00fcrme an Nord- und Ostsee, bei Tag und Nacht"),
    ROBBE("Robben", "#6E7F80", "Seehunde und Kegelrobben auf Sandb\u00e4nken"),
    HAFEN("Hafen und Schiffe", "#1F4E79", "Kutter, Kaimauern und Dalben in kleinen H\u00e4fen"),
    STRAND("Strand und D\u00fcnen", "#E3C58E", "Str\u00e4nde, D\u00fcnen und Strandk\u00f6rbe"),
    WETTER("Wetter und Himmel", "#5B8DB8", "Sonnenuntergang, Sturm, Nebel und Sternenhimmel \u00fcber dem Meer"),
    VOGEL("M\u00f6wen und Seev\u00f6gel", "#F2F2F2", "M\u00f6wen im Flug und auf dem Dalben");

    private final String name;
    private final String farbe;
    private final String beschreibung;

    Sammlung(String name, String farbe, String beschreibung) {
        this.name = name;
        this.farbe = farbe;
        this.beschreibung = beschreibung;
    }

    /** Kuerzel wie in KA_SAMMLUNG.KUERZEL. */
    public String getKuerzel() {
        return name();
    }

    public String getName() {
        return name;
    }

    /** Kennfarbe als #RRGGBB. */
    public String getFarbe() {
        return farbe;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    /** Anzeigereihenfolge, beginnend bei 1. */
    public int getReihenfolge() {
        return ordinal() + 1;
    }
}
