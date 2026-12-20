package com.dan.orddemo.generator;

/**
 * Tageszeit einer Szene. Bestimmt Licht, Himmelsfarben und das Gestirn.
 */
public enum Tageszeit {

    MORGEN("Morgen", "am Morgen", 7),
    MITTAG("Mittag", "am Mittag", 12),
    ABEND("Abend", "am Abend", 20),
    NACHT("Nacht", "in der Nacht", 23);

    private final String name;
    private final String wendung;
    private final int stunde;

    Tageszeit(String name, String wendung, int stunde) {
        this.name = name;
        this.wendung = wendung;
        this.stunde = stunde;
    }

    /** Anzeigename, z. B. "Morgen". */
    public String getName() {
        return name;
    }

    /** Wendung fuer Titel, z. B. "am Morgen". */
    public String getWendung() {
        return wendung;
    }

    /** Typische Stunde fuer das Aufnahmedatum. */
    public int getStunde() {
        return stunde;
    }
}
