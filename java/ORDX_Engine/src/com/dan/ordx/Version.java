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
     * 4c mit dem Beobachter fuer ORD_Studio C3 0.4.1, Stufe 5 mit der
     * Bildwerkstatt (process, Schreiber) ist 0.5.0, 5b mit Wasserzeichen und
     * Thumbnails 0.5.1, 5c mit den Ableitungen im Kuestenarchiv 0.5.2,
     * Stufe 6 mit den Merkmalen und der Aehnlichkeit (SQL/MM Still Image) ist
     * 0.6.0 (die bisherigen Ergebnisse bleiben jeweils gleich). Stufe 7 mit den
     * Metadaten (getMetadata, putMetadata, process nimmt Metadaten mit) ist
     * 0.7.0 - process aendert sich damit: Ergebnisse aus Quellen mit
     * Metadaten tragen sie jetzt. 7c mit dem Textauszug aus Dokumenten ist
     * 0.7.1; alle bisherigen Ergebnisse bleiben gleich. 8a mit der
     * Schnittstelle ohne Oracle Multimedia (ORDX_MODERN, PL/SQL) ist 0.7.2; in
     * Java aendert sich nur diese Nummer. 9b ist 1.0.0: wieder nur die Nummer,
     * alle Ergebnisse bleiben gleich. Weil sich die erste Stelle aendert, gilt
     * in einem geladenen Archiv alles Gerechnete als veraltet (Ableitungen,
     * Merkmale, Metadaten, Text, KA_MODERN) - 1.0.0 kommt deshalb mit einer
     * neuen Installation.
     */
    public static final String ENGINE = "1.0.0";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "9b";

    private Version() {
    }
}
