package com.dan.ordx;

/**
 * Versionsangaben der ORDX-Engine.
 *
 * Eigene Klasse ohne Abhaengigkeiten, damit sie von ueberall erreichbar ist,
 * ohne Zyklen zwischen den Quellen zu erzeugen (siehe SqlExport).
 */
public final class Version {

    /** Engine-Version; mit Stufe 3 (3a, 3b, 3c) abgeschlossen: 0.3.0. */
    public static final String ENGINE = "0.3.0";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "3c";

    private Version() {
    }
}
