package com.dan.orddemo.generator;

/**
 * Die synthetischen Klaenge des Kuestenarchivs.
 */
public enum Klang {

    BRANDUNG("Brandung", "Brechende Wellen mit Rauschen und Gischt"),
    WELLEN("Wellen", "Sanfte Ostseewellen am flachen Strand"),
    NEBELHORN("Nebelhorn", "Tiefes Nebelhorn mit Nachhall"),
    NEBELSIGNAL_ZWEITON("Nebelsignal", "Zweiton-Nebelsignal, hoch und tief"),
    NEBELSIGNAL("Nebelsignal", "Einzelton-Nebelsignal in regelm\u00e4\u00dfigem Takt"),
    MOEWE_RUFE("M\u00f6wenrufe", "Rufe von Silberm\u00f6wen"),
    MOEWE_LACHEN("M\u00f6wenlachen", "Lachende Rufreihen von M\u00f6wen"),
    MOEWE_KURZ("M\u00f6we", "Einzelner kurzer M\u00f6wenruf"),
    SEEHUND("Seehundruf", "Rufe junger Seehunde (Heuler)"),
    KEGELROBBE("Kegelrobben", "Langgezogener Gesang von Kegelrobben"),
    GLOCKENBOJE("Glockenboje", "Glockenboje, die mit dem Seegang anschl\u00e4gt"),
    KUTTERMOTOR("Kuttermotor", "Vorbeifahrender Kutter mit Dieselmotor"),
    STURMWIND("Sturm", "Heulender Sturmwind in B\u00f6en"),
    GEWITTER("Gewitter", "Regen mit Donnerschl\u00e4gen"),
    REGEN("Regen", "Gleichm\u00e4\u00dfiger Regen mit Tropfen");

    private final String name;
    private final String beschreibung;

    Klang(String name, String beschreibung) {
        this.name = name;
        this.beschreibung = beschreibung;
    }

    public String getName() {
        return name;
    }

    public String getBeschreibung() {
        return beschreibung;
    }
}
