package com.dan.ordx;

/**
 * Versionsangaben der ORDX-Engine.
 *
 * Eigene Klasse ohne Abhaengigkeiten, damit sie von ueberall erreichbar ist,
 * ohne Zyklen zwischen den Quellen zu erzeugen (siehe SqlExport).
 */
public final class Version {

    /** Engine-Version; Stufe 3 (3a, 3b, 3c) war 0.3.0, Stufe 4 ist 0.4.0. */
    public static final String ENGINE = "0.4.0";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "4a";

    private Version() {
    }
}
