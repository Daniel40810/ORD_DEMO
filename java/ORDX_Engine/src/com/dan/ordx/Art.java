package com.dan.ordx;

/** Medienart; entspricht den ORDSYS-Typen ORDImage, ORDAudio, ORDVideo, ORDDoc. */
public enum Art {
    BILD("ORDImage"),
    AUDIO("ORDAudio"),
    VIDEO("ORDVideo"),
    DOKUMENT("ORDDoc");

    private final String ordsysTyp;

    Art(String ordsysTyp) {
        this.ordsysTyp = ordsysTyp;
    }

    /** Name des passenden ORDSYS-Typs. */
    public String ordsysTyp() {
        return ordsysTyp;
    }

    /**
     * Art zum Namen (BILD, AUDIO ...), ohne Ruecksicht auf Gross-/Kleinschreibung;
     * null bei leer, IllegalArgumentException bei unbekannt.
     * Bewusst ohne valueOf: Enum.valueOf sucht per Reflexion und scheitert in der
     * OJVM mit den Rechten des Aufrufers (Selbsttest Stufe 3a); values() geht.
     */
    public static Art aus(String name) {
        if (name == null || name.trim().isEmpty()) {
            return null;
        }
        String n = name.trim().toUpperCase(java.util.Locale.ROOT);
        for (Art a : values()) {
            if (a.name().equals(n)) {
                return a;
            }
        }
        throw new IllegalArgumentException("Unbekannte Art: " + name);
    }
}
