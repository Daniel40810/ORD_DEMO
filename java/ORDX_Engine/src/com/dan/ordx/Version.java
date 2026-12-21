package com.dan.ordx;

/**
 * Versionsangaben der ORDX-Engine.
 *
 * Eigene Klasse ohne Abhaengigkeiten, damit sie von ueberall erreichbar ist,
 * ohne Zyklen zwischen den Quellen zu erzeugen (siehe SqlExport).
 */
public final class Version {

    /**
     * Engine-Version; Stufe 3 (3a, 3b, 3c) war 0.3.0, Stufe 4 (4a, 4b) 0.4.0,
     * 4c mit dem Beobachter fuer ORD_Studio C3 ist 0.4.1.
     */
    public static final String ENGINE = "0.4.1";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "4c";

    private Version() {
    }
}
