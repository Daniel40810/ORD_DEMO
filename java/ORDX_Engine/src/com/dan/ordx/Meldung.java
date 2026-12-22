package com.dan.ordx;

/**
 * Feste Befund-Codes der Engine (ORDX-nnnn).
 *
 * Nummernkreise: 01xx Erkennung und Endung - 02xx Bild - 03xx Ton -
 * 04xx Film - 05xx Dokument und Text - 06xx Bildwerkstatt (ab 0.5.0) -
 * 07xx Merkmale und Aehnlichkeit (ab 0.6.0) - 08xx Metadaten (ab 0.7.0) -
 * 09xx Quelle und Engine.
 * Bedeutung und Pruefaelle: doc/pruefung/stufe3b.md (02xx), stufe3c.md (03xx-05xx).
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

    // ----------------------------------------------------------------- Ton
    TON_KOPF(301, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Tonkopf unvollstaendig oder ungueltig: %s"),
    TON_KUERZER(302, Stufe.WARNUNG, Gruppe.KEINE,
            "Tondaten kuerzer als angegeben: %s"),
    TON_FEHLT(303, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Tondaten fehlen: %s"),
    TON_STRUKTUR(304, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Struktur fehlerhaft: %s"),
    TON_NICHT_DEKODIERT(305, Stufe.WARNUNG, Gruppe.KEINE,
            "Tondaten nicht dekodiert: %s"),
    TON_METADATEN(306, Stufe.WARNUNG, Gruppe.KEINE,
            "Metadaten fehlerhaft: %s"),
    TON_KOPF_ABWEICHUNG(307, Stufe.OK, Gruppe.KEINE,
            "Kopfangabe weicht ab: %s"),
    TON_NACH_ENDE(308, Stufe.OK, Gruppe.KEINE,
            "%d Byte nach dem Ende der Tondaten"),
    TON_VARIANTE(309, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Variante nicht unterstuetzt: %s"),

    // ---------------------------------------------------------------- Film
    FILM_KOPF(401, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Filmkopf unvollstaendig oder ungueltig: %s"),
    INDEX_FEHLT(402, Stufe.WARNUNG, Gruppe.KEINE,
            "Index fehlt: %s"),
    CONTAINER_LAENGE(403, Stufe.WARNUNG, Gruppe.KEINE,
            "Containerlaenge zeigt ueber das Dateiende: %s"),
    VERWEIS_HINTER_ENDE(404, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Verweis hinter das Dateiende: %s"),
    FILM_KOPF_ABWEICHUNG(405, Stufe.OK, Gruppe.KEINE,
            "Kopfangabe weicht ab: %s"),
    BILDER_NICHT_DEKODIERT(406, Stufe.WARNUNG, Gruppe.KEINE,
            "Einzelbilder nicht dekodiert: %s"),
    EINZELBILD_FEHLER(407, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Einzelbild nicht dekodierbar: %s"),
    FILM_METADATEN(408, Stufe.WARNUNG, Gruppe.KEINE,
            "Metadaten fehlerhaft: %s"),
    FILM_NACH_ENDE(409, Stufe.OK, Gruppe.KEINE,
            "%d Byte nach dem Ende der Filmdaten"),
    FILM_STRUKTUR(410, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "Struktur fehlerhaft: %s"),
    TONSPUR_NICHT_DEKODIERT(411, Stufe.WARNUNG, Gruppe.KEINE,
            "Tonspur nicht dekodiert: %s"),
    FILM_VARIANTE(412, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Variante nicht unterstuetzt: %s"),
    EINZELBILD_NUMMER(413, Stufe.FEHLER, Gruppe.AUFRUF,
            "Einzelbild %s gibt es nicht (1 bis %d)"),

    // ------------------------------------------------------- Dokument/Text
    ZEICHENSATZ_WIDERSPRUCH(501, Stufe.WARNUNG, Gruppe.KEINE,
            "Zeichensatz-Angabe %s passt nicht zum Inhalt (%s)"),
    ZEICHENSATZ_UNBEKANNT(502, Stufe.WARNUNG, Gruppe.KEINE,
            "Zeichensatz %s ist in Java nicht bekannt"),
    ZEICHENSATZ_TEILWEISE(503, Stufe.OK, Gruppe.KEINE,
            "Zeichensatz nach den ersten %d Byte bestimmt"),
    STEUERZEICHEN_C1(504, Stufe.OK, Gruppe.KEINE,
            "Angabe ISO-8859-1, der Inhalt enthaelt aber Zeichen 0x80-0x9F (vermutlich windows-1252)"),
    PDF_STRUKTUR(505, Stufe.FEHLER, Gruppe.BESCHAEDIGT,
            "PDF-Struktur unbrauchbar: %s"),
    PDF_WIEDERHERGESTELLT(506, Stufe.WARNUNG, Gruppe.KEINE,
            "Querverweise fehlen oder sind fehlerhaft, Objekte selbst gesucht: %s"),
    PDF_VERSCHLUESSELT(507, Stufe.WARNUNG, Gruppe.KEINE,
            "PDF verschluesselt (%s): Eigenschaften gelesen, Inhalt nicht"),
    XML_NICHT_WOHLGEFORMT(508, Stufe.WARNUNG, Gruppe.KEINE,
            "XML nicht wohlgeformt: %s"),
    PDF_FASSUNGEN(509, Stufe.OK, Gruppe.KEINE,
            "PDF mit %d Fassungen (inkrementelle Aenderungen)"),
    DOKUMENT_KOPF_ABWEICHUNG(510, Stufe.OK, Gruppe.KEINE,
            "Kopfangabe weicht ab: %s"),
    DOKUMENT_METADATEN(511, Stufe.WARNUNG, Gruppe.KEINE,
            "Metadaten fehlerhaft: %s"),
    // Textauszug (ab 0.7.1): nur Textauszug meldet sie, nicht die Analyse
    KEIN_TEXT(520, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Kein Text: %s"),
    TEXT_UNVOLLSTAENDIG(521, Stufe.WARNUNG, Gruppe.KEINE,
            "Text unvollstaendig: %s"),
    TEXT_OHNE_UNICODE(522, Stufe.OK, Gruppe.KEINE,
            "%d Zeichen ohne Unicode-Zuordnung ausgelassen (%s)"),
    TEXT_LEER(523, Stufe.OK, Gruppe.KEINE,
            "Dokument ohne Text%s"),

    // ----------------------------------------- Bildwerkstatt (ab 0.5.0)
    BEFEHL_UNGUELTIG(601, Stufe.FEHLER, Gruppe.AUFRUF,
            "Befehl ungueltig: %s"),
    OPERATOR_UNBEKANNT(602, Stufe.FEHLER, Gruppe.AUFRUF,
            "Operator %s gibt es nicht"),
    WERT_UNGUELTIG(603, Stufe.FEHLER, Gruppe.AUFRUF,
            "Wert fuer %s ungueltig: %s"),
    OPERATOREN_WIDERSPRUCH(604, Stufe.FEHLER, Gruppe.AUFRUF,
            "Operatoren passen nicht zusammen: %s"),
    ZIEL_NICHT_UNTERSTUETZT(605, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Nicht unterstuetzt: %s"),
    QUELLE_NICHT_BEARBEITBAR(606, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Quelle nicht bearbeitbar: %s"),
    ZU_GROSS(607, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "Bild zu gross: %s"),
    SEITE_FEHLT(608, Stufe.FEHLER, Gruppe.AUFRUF,
            "Seite %d gibt es nicht (0 bis %d)"),
    WASSERZEICHEN_FEHLT(609, Stufe.FEHLER, Gruppe.AUFRUF,
            "Wasserzeichen fehlt: %s"),
    METADATEN_NICHT_UEBERNOMMEN(611, Stufe.OK, Gruppe.KEINE,
            "Metadaten der Quelle nicht uebernommen (%s)"),
    TRANSPARENZ_REDUZIERT(612, Stufe.OK, Gruppe.KEINE,
            "Transparenz: %s"),
    NICHT_ERSTES_EINZELBILD(613, Stufe.OK, Gruppe.KEINE,
            "Quelle hat %d Einzelbilder bzw. Seiten, bearbeitet wurde Nummer %d (ab 0)"),
    INHALT_ANGEPASST(614, Stufe.OK, Gruppe.KEINE,
            "Inhaltsformat %s als %s geschrieben"),
    // Wasserzeichen (ab 0.5.1): Hinweise, die auch im logging von Oracle stehen
    WASSERZEICHEN_EIGENSCHAFT(615, Stufe.OK, Gruppe.KEINE,
            "Wasserzeichen-Eigenschaft ignoriert: %s"),
    TEXT_GEKUERZT(616, Stufe.OK, Gruppe.KEINE,
            "Wasserzeichentext gekuerzt: %s"),
    ZEICHEN_ERSETZT(617, Stufe.OK, Gruppe.KEINE,
            "Zeichen ohne Glyphe durch ? ersetzt: %s"),
    WASSERZEICHEN_ABGESCHNITTEN(618, Stufe.OK, Gruppe.KEINE,
            "Wasserzeichenbild abgeschnitten: %s"),

    // ------------------------------------------------ Merkmale (ab 0.6.0)
    MERKMAL_UNGUELTIG(701, Stufe.FEHLER, Gruppe.AUFRUF,
            "Merkmal ungueltig: %s"),

    // ------------------------------------------------------ Metadaten (ab 0.7.0)
    METADATENTYP_UNBEKANNT(801, Stufe.FEHLER, Gruppe.AUFRUF,
            "Metadatentyp %s gibt es nicht (ALL, ORDIMAGE, EXIF, IPTC, IPTC-IIM, XMP)"),
    XMP_UNGUELTIG(802, Stufe.FEHLER, Gruppe.AUFRUF,
            "XMP ungueltig: %s"),
    XMP_ZU_GROSS(803, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "XMP-Paket zu gross fuer %s: %d Byte (hoechstens %d)"),
    KODIERUNG_UNGUELTIG(804, Stufe.FEHLER, Gruppe.AUFRUF,
            "Kodierung %s geht nicht: %s"),
    XMP_NICHT_SCHREIBBAR(805, Stufe.FEHLER, Gruppe.NICHT_UNTERSTUETZT,
            "%s kann kein XMP aufnehmen (nur JFIF, TIFF, PNGF, GIFF)"),
    METADATUM_AUSGELASSEN(810, Stufe.OK, Gruppe.KEINE,
            "Metadatum ausgelassen: %s"),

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
