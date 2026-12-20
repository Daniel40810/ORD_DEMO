package com.dan.ordx;

/**
 * Feste Befund-Codes der Engine (ORDX-nnnn).
 *
 * Nummernkreise: 01xx Erkennung und Endung - 02xx Bild - 03xx Ton -
 * 04xx Film - 05xx Dokument und Text - 09xx Quelle und Engine.
 * Die Fehlergruppe bestimmt die Oracle-Fehlernummer, mit der PL/SQL bei
 * FEHLER abbricht (ORA-20701 ... ORA-20709, siehe Paket ORDX_FEHLER).
 * Texte bewusst ohne Umlaute (ae/oe/ue): Die Java-Quellen sind reines ASCII.
 */
public enum Meldung {

    // ---------------------------------------------------------- Erkennung
    LEER(101, Stufe.FEHLER, Gruppe.LEER,
            "Inhalt ist leer (0 Byte)"),
    UNBEKANNT(102, Stufe.FEHLER, Gruppe.UNBEKANNT,
            "Format nicht erkannt: keine bekannte Signatur und kein Text"),
    NICHT_UNTERSTUETZT(103, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Format %s erkannt, wird von ORDX nicht unterstuetzt"),
    ART_FALSCH(104, Stufe.FEHLER, Gruppe.ART,
            "Inhalt ist %s (%s), erwartet wird %s"),
    ENDUNG_FALSCH(110, Stufe.WARNUNG, Gruppe.KEINE,
            "Dateiendung .%s passt nicht zum Inhalt (%s)"),
    ENDUNG_FEHLT(111, Stufe.WARNUNG, Gruppe.KEINE,
            "Datei ohne Endung; Format %s am Inhalt erkannt"),
    ENDUNG_OHNE_SIGNATUR(112, Stufe.FEHLER, Gruppe.UNBEKANNT,
            "Endung .%s verspricht %s, der Inhalt hat keine passende Signatur (%s)"),
    ENDUNG_UNBEKANNT(113, Stufe.WARNUNG, Gruppe.KEINE,
            "Endung .%s ist unbekannt; Inhalt als %s erkannt"),

    // ---------------------------------------------------------------- Bild
    KOPF_UNVOLLSTAENDIG(201, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Bildkopf unvollstaendig: %s"),
    ENDMARKE_FEHLT(202, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Endmarke fehlt: %s"),
    PRUEFSUMME_FALSCH(203, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Pruefsumme falsch: %s"),
    DATEN_UNVOLLSTAENDIG(204, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Bilddaten unvollstaendig: %s"),
    MASSE_UNPLAUSIBEL(205, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Bildmasse unplausibel: %s"),
    STRUKTUR_FEHLER(206, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Struktur fehlerhaft: %s"),
    NICHT_DEKODIERT(207, Stufe.WARNUNG, Gruppe.KEINE,
            "Bilddaten nicht dekodiert: %s"),
    DEKODIERFEHLER(208, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Dekodieren fehlgeschlagen: %s"),
    DATEN_NACH_ENDE(209, Stufe.OK, Gruppe.KEINE,
            "%d Byte nach dem Ende der Bilddaten"),
    METADATEN_FEHLER(210, Stufe.WARNUNG, Gruppe.KEINE,
            "Metadaten fehlerhaft: %s"),
    KOPF_ABWEICHUNG(211, Stufe.OK, Gruppe.KEINE,
            "Kopfangabe weicht ab: %s"),
    VARIANTE_UNBEKANNT(212, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Variante nicht unterstuetzt: %s"),
    DEKODER_WARNUNG(213, Stufe.WARNUNG, Gruppe.KEINE,
            "Dekoder meldet: %s"),

    // ------------------------------------------------------- Dokument/Text
    ZEICHENSATZ_WIDERSPRUCH(501, Stufe.WARNUNG, Gruppe.KEINE,
            "Zeichensatz-Angabe %s passt nicht zum Inhalt (%s)"),
    ZEICHENSATZ_UNBEKANNT(502, Stufe.WARNUNG, Gruppe.KEINE,
            "Zeichensatz %s ist in Java nicht bekannt"),
    ZEICHENSATZ_TEILWEISE(503, Stufe.OK, Gruppe.KEINE,
            "Zeichensatz nach den ersten %d Byte bestimmt"),
    STEUERZEICHEN_C1(504, Stufe.OK, Gruppe.KEINE,
            "Angabe ISO-8859-1, der Inhalt enthaelt aber Zeichen 0x80-0x9F (vermutlich windows-1252)"),

    // ------------------------------------------------------ Quelle/Engine
    QUELLE_FEHLT(901, Stufe.FEHLER, Gruppe.QUELLE,
            "Kein Inhalt: %s"),
    LESEFEHLER(902, Stufe.FEHLER, Gruppe.QUELLE,
            "Lesefehler: %s"),
    OPTION_UNGUELTIG(905, Stufe.FEHLER, Gruppe.AUFRUF,
            "Ungueltige Option: %s"),
    INTERN(909, Stufe.FEHLER, Gruppe.ENGINE,
            "Interner Fehler der Engine: %s");

    /** Fehlergruppen; Nummer = Oracle-Fehler -20700 - nummer. */
    public enum Gruppe {
        KEINE(0),
        LEER(1),
        UNBEKANNT(2),
        ART(3),
        BESCHAEDIGT(4),
        QUELLE(5),
        NICHT_UNTERSTUETZT(6),
        AUFRUF(7),
        ENGINE(9);

        private final int nummer;

        Gruppe(int nummer) {
            this.nummer = nummer;
        }

        /** Oracle-Fehlernummer als positive Zahl (20701 ...), 0 ohne Fehler. */
        public int oraFehler() {
            return nummer == 0 ? 0 : 20700 + nummer;
        }
    }

    private final int nummer;
    private final Stufe stufe;
    private final Gruppe gruppe;
    private final String vorlage;

    Meldung(int nummer, Stufe stufe, Gruppe gruppe, String vorlage) {
        this.nummer = nummer;
        this.stufe = stufe;
        this.gruppe = gruppe;
        this.vorlage = vorlage;
    }

    /** Code im Format ORDX-0110. */
    public String code() {
        return String.format(java.util.Locale.ROOT, "ORDX-%04d", nummer);
    }

    public Stufe stufe() {
        return stufe;
    }

    public Gruppe gruppe() {
        return gruppe;
    }

    /** Meldungstext mit eingesetzten Werten. */
    public String text(Object... werte) {
        return werte.length == 0 ? vorlage : String.format(java.util.Locale.ROOT, vorlage, werte);
    }
}
