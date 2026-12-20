package com.dan.ordx;

/**
 * Versionsangaben der ORDX-Engine.
 *
 * Eigene Klasse ohne Abhaengigkeiten, damit sie von ueberall erreichbar ist,
 * ohne Zyklen zwischen den Quellen zu erzeugen (siehe SqlExport).
 */
public final class Version {

    /** Engine-Version; Teilstufe als Zusatz, bis Stufe 3 abgeschlossen ist. */
    public static final String ENGINE = "0.3.0-3a";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "3a";

    private Version() {
    }
}
