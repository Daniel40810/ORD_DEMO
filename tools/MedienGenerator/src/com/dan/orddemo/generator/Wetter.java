package com.dan.orddemo.generator;

/**
 * Wetterlage einer Szene.
 */
public enum Wetter {

    KLAR("klar", ""),
    BEWOELKT("bew\u00f6lkt", "unter Wolken"),
    NEBEL("Nebel", "im Nebel"),
    STURM("Sturm", "im Sturm");

    private final String name;
    private final String wendung;

    Wetter(String name, String wendung) {
        this.name = name;
        this.wendung = wendung;
    }

    /** Anzeigename, z. B. "Nebel". */
    public String getName() {
        return name;
    }

    /** Wendung fuer Titel, z. B. "im Nebel"; leer bei klarem Wetter. */
    public String getWendung() {
        return wendung;
    }
}
