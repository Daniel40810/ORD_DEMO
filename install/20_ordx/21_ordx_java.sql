-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 21: Java-Quellen der ORDX-Engine
--
-- ERZEUGT von com.dan.ordx.werkzeug.SqlExport (java/ORDX_Engine, nach jedem
-- Build). Nicht von Hand aendern - die Quellen liegen in
-- java/ORDX_Engine/src/com/dan/ordx.
--
-- Engine 0.7.0: 109 Quellen, 22279 Zeilen.
-- Jede Quelle wird per EXECUTE IMMEDIATE angelegt und uebersetzt; die
-- Reihenfolge folgt den Abhaengigkeiten. Reine Annotationszeilen (56)
-- entfallen, weil SQL*Plus eine Zeile mit @ am Anfang als Skriptaufruf liest.
-- Am Ende bricht ein Pruefblock ab, wenn eine Java-Klasse in ORDX ungueltig ist.
-- Aufruf aus install.sql als SYS.
-- ===========================================================================

PROMPT
PROMPT === 21 ORDX: Java-Quellen der Engine (109) ===
SET DEFINE OFF
SET SQLBLANKLINES ON
ALTER SESSION SET CURRENT_SCHEMA = ORDX;

PROMPT   com/dan/ordx/Art
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Art" AS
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
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Art: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Format  (nutzt Art)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Format" AS
package com.dan.ordx;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.Locale;

/**
 * Formatkatalog der Engine.
 *
 * Kennungen folgen Oracle Multimedia (ORDImage.fileFormat, ORDAudio.format,
 * ORDVideo.format); die Bildformate stehen so auch im SQL/MM-Katalog
 * ORDSYS.SI_IMAGE_FORMATS. Die Dokumentformate sind ORDX-eigene Kennungen.
 * Die Familie fasst Formate zusammen, deren Endungen sich gegenseitig
 * vertragen (z. B. .pnm fuer jedes Netpbm-Bild, .xml fuer GPX, .aif fuer
 * AIFC, .mp4 fuer M4A).
 *
 * Die Kennung (kennung()) steht im Ergebnis und in den ORDSYS-Attributen.
 * Sie ist meist der Name; MP4 gibt es als Film (MP4) und als Ton (MP4A),
 * beide mit der Oracle-Kennung MP4.
 */
public enum Format {

    // ---------------------------------------------------------------- Bild
    JFIF(Art.BILD, "image/jpeg", Familie.EINZELN, false, "jpg jpeg jpe jfif"),
    PNGF(Art.BILD, "image/png", Familie.EINZELN, false, "png"),
    GIFF(Art.BILD, "image/gif", Familie.EINZELN, false, "gif"),
    BMPF(Art.BILD, "image/bmp", Familie.EINZELN, false, "bmp dib"),
    WBMP(Art.BILD, "image/vnd.wap.wbmp", Familie.EINZELN, false, "wbmp"),
    TIFF(Art.BILD, "image/tiff", Familie.EINZELN, false, "tif tiff"),
    PBMF(Art.BILD, "image/x-portable-bitmap", Familie.NETPBM, false, "pbm"),
    PGMF(Art.BILD, "image/x-portable-graymap", Familie.NETPBM, false, "pgm"),
    PPMF(Art.BILD, "image/x-portable-pixmap", Familie.NETPBM, false, "ppm"),
    PNMF(Art.BILD, "image/x-portable-anymap", Familie.NETPBM, false, "pnm"),
    TGAF(Art.BILD, "image/x-tga", Familie.EINZELN, false, "tga tpic icb vda vst"),
    RASF(Art.BILD, "image/x-sun-raster", Familie.EINZELN, false, "ras sun rs"),

    // ----------------------------------------------------------------- Ton
    WAVE(Art.AUDIO, "audio/x-wav", Familie.EINZELN, false, "wav wave"),
    AUFF(Art.AUDIO, "audio/basic", Familie.EINZELN, false, "au snd"),
    AIFF(Art.AUDIO, "audio/x-aiff", Familie.AIFF, false, "aif aiff"),
    AIFC(Art.AUDIO, "audio/x-aiff", Familie.AIFF, false, "aifc afc"),
    MP4A(Art.AUDIO, "audio/mp4", Familie.MP4, false, "m4a m4b", "MP4"),

    // ---------------------------------------------------------------- Film
    AVI(Art.VIDEO, "video/x-msvideo", Familie.EINZELN, false, "avi"),
    MOOV(Art.VIDEO, "video/quicktime", Familie.EINZELN, false, "mov qt"),
    MP4(Art.VIDEO, "video/mp4", Familie.MP4, false, "mp4 m4v"),

    // ------------------------------------------------------------ Dokument
    TXT(Art.DOKUMENT, "text/plain", Familie.TEXT, true, "txt text log"),
    CSV(Art.DOKUMENT, "text/csv", Familie.TEXT, true, "csv"),
    HTML(Art.DOKUMENT, "text/html", Familie.EINZELN, true, "html htm xhtml"),
    RTF(Art.DOKUMENT, "application/rtf", Familie.EINZELN, true, "rtf"),
    XML(Art.DOKUMENT, "application/xml", Familie.XML, true, "xml"),
    GPX(Art.DOKUMENT, "application/gpx+xml", Familie.XML, true, "gpx"),
    PDF(Art.DOKUMENT, "application/pdf", Familie.EINZELN, false, "pdf");

    /** Formate, deren Endungen gegenseitig passen. */
    public enum Familie {
        EINZELN, NETPBM, TEXT, XML, AIFF, MP4
    }

    private final Art art;
    private final String mime;
    private final Familie familie;
    private final boolean text;
    private final List<String> endungen;
    private final String kennung;

    Format(Art art, String mime, Familie familie, boolean text, String endungen) {
        this(art, mime, familie, text, endungen, null);
    }

    Format(Art art, String mime, Familie familie, boolean text, String endungen, String kennung) {
        this.art = art;
        this.mime = mime;
        this.familie = familie;
        this.text = text;
        this.endungen = Collections.unmodifiableList(Arrays.asList(endungen.split(" ")));
        this.kennung = kennung;
    }

    /** Kennung nach Oracle Multimedia (ORDImage.fileFormat, ORDAudio.format ...), meist der Name. */
    public String kennung() {
        return kennung != null ? kennung : name();
    }

    /** Wie kennung(): so erscheint das Format in Befundtexten. */
    public String toString() {
        return kennung();
    }

    public Art art() {
        return art;
    }

    public String mime() {
        return mime;
    }

    public Familie familie() {
        return familie;
    }

    /** true fuer Textformate (Zeichensatz, BOM, Zeilenende werden bestimmt). */
    public boolean istText() {
        return text;
    }

    /** Uebliche Endungen, kleingeschrieben; die erste ist die bevorzugte. */
    public List<String> endungen() {
        return endungen;
    }

    /** Format zu einer Endung (ohne Punkt), null wenn unbekannt. */
    public static Format zurEndung(String endung) {
        if (endung == null || endung.isEmpty()) {
            return null;
        }
        String e = endung.toLowerCase(Locale.ROOT);
        for (Format f : values()) {
            if (f.endungen.contains(e)) {
                return f;
            }
        }
        return null;
    }

    /**
     * true, wenn die Endung zu diesem Format passt: die eigene Endung oder die
     * allgemeine Endung der Familie (.pnm fuer jedes Netpbm-Bild, .xml fuer
     * GPX, .txt fuer CSV, .aif fuer AIFC, .mp4 fuer M4A). Eine spezielle
     * Endung (.ppm, .gpx, .aifc) passt nur zum eigenen Format.
     */
    public boolean passtZuEndung(String endung) {
        Format f = zurEndung(endung);
        if (f == null) {
            return false;
        }
        if (f == this) {
            return true;
        }
        return familie != Familie.EINZELN && f.familie == familie && f.istAllgemein();
    }

    /** Allgemeines Format seiner Familie (PNMF, XML, TXT, AIFF, MP4). */
    public boolean istAllgemein() {
        return this == PNMF || this == XML || this == TXT || this == AIFF || this == MP4;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Format: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Metadatum
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Metadatum" AS
package com.dan.ordx;

/**
 * Ein Feld aus den Metadaten einer Datei, z. B. INAM aus RIFF-INFO oder
 * /Title aus dem PDF-Infoverzeichnis - als Text, im richtigen Zeichensatz
 * dekodiert. Steht im XML fuer comments (Stufe 3c) und spaeter in
 * KA_METADATEN (Stufe 7).
 */
public final class Metadatum {

    private final String quelle;
    private final String id;
    private final String name;
    private final String text;

    /**
     * @param quelle Art der Metadaten (RIFF-INFO, AU-ANMERKUNG, AIFF-TEXT, QT-UDTA, MP4-ILST, PDF-INFO, XMP ...)
     * @param id     Feldkennung in der Datei (INAM, title, NAME, (c)nam, Title ...)
     * @param name   einheitlicher Name (titel, kuenstler, kommentar ...) oder null
     * @param text   Inhalt
     */
    public Metadatum(String quelle, String id, String name, String text) {
        this.quelle = quelle;
        this.id = id;
        this.name = name;
        this.text = text;
    }

    public String quelle() {
        return quelle;
    }

    public String id() {
        return id;
    }

    public String name() {
        return name;
    }

    public String text() {
        return text;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Metadatum: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Optionen  (nutzt Art)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Optionen" AS
package com.dan.ordx;

import java.util.Locale;

/**
 * Optionen einer Analyse, als Text uebergeben, z. B.
 * {@code "tiefe=voll; pruefsumme=ja; art=BILD"}.
 *
 * tiefe       STRUKTUR (Standard): Kopf, Blockfolge, Laengen, Pruefsummen und
 *             Endmarken des Formats - VOLL: zusaetzlich vollstaendig dekodieren;
 *             bei verlustfreien Bildern mit Pixel-Pruefsumme (pixel_sha256)
 * pruefsumme  ja: SHA-256 ueber den ganzen Inhalt
 * art         erwartete Medienart; ein anderer Inhalt ist ein FEHLER
 *             (DOKUMENT nimmt jeden Inhalt, wie ORDDoc)
 */
public final class Optionen {

    /** Pruefumfang. */
    public enum Tiefe {
        STRUKTUR, VOLL;

        /** Wie Art.aus: ohne valueOf (Reflexion scheitert in der OJVM). */
        static Tiefe aus(String name) {
            String n = name.trim().toUpperCase(Locale.ROOT);
            for (Tiefe t : values()) {
                if (t.name().equals(n)) {
                    return t;
                }
            }
            throw new IllegalArgumentException("Unbekannte Tiefe: " + name);
        }
    }

    private Tiefe tiefe = Tiefe.STRUKTUR;
    private boolean pruefsumme;
    private Art art;

    public static Optionen standard() {
        return new Optionen();
    }

    /** Liest "schluessel=wert; ..." ohne Ruecksicht auf Gross-/Kleinschreibung. */
    public static Optionen aus(String text) {
        Optionen o = new Optionen();
        if (text == null) {
            return o;
        }
        for (String teil : text.split("[;,]")) {
            int p = teil.indexOf('=');
            if (p < 0) {
                continue;
            }
            String k = teil.substring(0, p).trim().toLowerCase(Locale.ROOT);
            String w = teil.substring(p + 1).trim();
            switch (k) {
                case "tiefe":
                    try {
                        o.tiefe = Tiefe.aus(w);
                    } catch (IllegalArgumentException e) {
                        throw new IllegalArgumentException("tiefe=" + w + " (erlaubt: struktur, voll)");
                    }
                    break;
                case "pruefsumme":
                    o.pruefsumme = ja(w);
                    break;
                case "art":
                    try {
                        o.art = Art.aus(w);
                    } catch (IllegalArgumentException e) {
                        throw new IllegalArgumentException("art=" + w + " (erlaubt: BILD, AUDIO, VIDEO, DOKUMENT)");
                    }
                    break;
                default:
                    throw new IllegalArgumentException("Unbekannte Option: " + k);
            }
        }
        return o;
    }

    private static boolean ja(String w) {
        String s = w.toLowerCase(Locale.ROOT);
        return s.equals("ja") || s.equals("true") || s.equals("1") || s.equals("yes");
    }

    public Tiefe tiefe() {
        return tiefe;
    }

    public boolean pruefsumme() {
        return pruefsumme;
    }

    public Art art() {
        return art;
    }

    public Optionen tiefe(Tiefe t) {
        this.tiefe = t;
        return this;
    }

    public Optionen pruefsumme(boolean p) {
        this.pruefsumme = p;
        return this;
    }

    public Optionen art(Art a) {
        this.art = a;
        return this;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Optionen: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Runden
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Runden" AS
package com.dan.ordx;

/**
 * Ganzzahlige Rechenregeln der Engine (Stufe 3c): gerundet wird "halb auf",
 * Brueche werden gekuerzt. Ganzzahlig, damit Engine, Generator und Selbsttest
 * auf jedem Rechner dieselben Werte liefern.
 */
public final class Runden {

    private Runden() {
    }

    /** zaehler / nenner, kaufmaennisch gerundet (beide nicht negativ, nenner > 0). */
    public static long halbAuf(long zaehler, long nenner) {
        return (2 * zaehler + nenner) / (2 * nenner);
    }

    /** Groesster gemeinsamer Teiler. */
    public static long ggt(long a, long b) {
        while (b != 0) {
            long t = a % b;
            a = b;
            b = t;
        }
        return a;
    }

    /** Bruch gekuerzt als Text: "12" oder "30000/1001". */
    public static String bruch(long zaehler, long nenner) {
        long g = ggt(zaehler, nenner);
        if (g == 0) {
            return null;
        }
        long z = zaehler / g;
        long n = nenner / g;
        return n == 1 ? Long.toString(z) : z + "/" + n;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Runden: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Stufe
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Stufe" AS
package com.dan.ordx;

/**
 * Schwere eines Befunds und Gesamtstatus einer Analyse.
 *
 * OK: gueltig (ein Befund der Stufe OK ist ein Hinweis) -
 * WARNUNG: lesbar, aber etwas stimmt nicht (Endung, Laenge, Dublette) -
 * FEHLER: nicht verwertbar.
 */
public enum Stufe {
    OK,
    WARNUNG,
    FEHLER;

    /** Die schwerere von zwei Stufen. */
    public Stufe max(Stufe andere) {
        return andere != null && andere.ordinal() > ordinal() ? andere : this;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Stufe: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Meldung  (nutzt Stufe)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Meldung" AS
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
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Meldung: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Befund  (nutzt Meldung, Stufe)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Befund" AS
package com.dan.ordx;

/** Ein einzelner Befund einer Analyse: Code, Stufe, Text. */
public final class Befund {

    private final Meldung meldung;
    private final String text;

    public Befund(Meldung meldung, Object... werte) {
        this.meldung = meldung;
        this.text = meldung.text(werte);
    }

    private Befund(Meldung meldung, String text, boolean roh) {
        this.meldung = meldung;
        this.text = text;
    }

    /** Befund mit fertigem Text (etwa ein Befund mit vorangestelltem Zusammenhang). */
    public static Befund mitText(Meldung meldung, String text) {
        return new Befund(meldung, text, true);
    }

    public Meldung meldung() {
        return meldung;
    }

    public String code() {
        return meldung.code();
    }

    public Stufe stufe() {
        return meldung.stufe();
    }

    public String text() {
        return text;
    }

    public String toString() {
        return code() + " " + stufe() + ": " + text;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Befund: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Beobachter  (nutzt Befund)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Beobachter" AS
package com.dan.ordx;

/**
 * Nimmt den Aufbau eines Mediums auf, waehrend die Leser es lesen (ab 0.4.1,
 * fuer den Struktur-Inspektor von ORD_Studio, Stufe C3): jeden Block mit
 * Ebene, Versatz, Laenge und Kopflaenge, dazu jeden Befund an seiner Stelle.
 *
 * Reihenfolge: Ein Block der Ebene n gehoert zum zuletzt gemeldeten Block der
 * Ebene n - 1, der ihn enthaelt; enthaelt ihn keiner (Werte eines TIFF-
 * Verzeichnisses liegen anderswo in der Datei), zum zuletzt gemeldeten Block
 * der Ebene n - 1. Ebene 0 liegt direkt in der Datei. Geschwister duerfen in
 * beliebiger Folge kommen; ORD_Studio ordnet sie nach dem Versatz.
 *
 * Ohne Wirkung auf das Ergebnis: Mit und ohne Beobachter entsteht dasselbe
 * JSON und dasselbe XML (Pruefung StrukturFaelle). In der Datenbank gibt es
 * keinen Beobachter - OrdxDb uebergibt keinen, und die Leser fragen
 * Ergebnis.beobachtet(), bevor sie Texte fuer Bloecke bauen.
 *
 * Abstrakte Klasse statt Interface: README Regel 3.
 */
public abstract class Beobachter {

    /**
     * Ein Block des Mediums.
     *
     * @param ebene   0 = direkt in der Datei, 1 = darin ...
     * @param kennung kurze Kennung: Marke, Blocktyp, FourCC, Atom, Objekt
     *                (z. B. "APP1", "IHDR", "LIST movi", "moov", "12 0 obj")
     * @param versatz erstes Byte im Inhalt
     * @param laenge  Laenge in Byte samt Kopf; zeigt sie ueber das Ende des
     *                Inhalts hinaus, steht ein Befund dabei
     * @param kopf    so viele Byte am Anfang sind Kopf (Marke, Laenge, Typ); 0 = keiner
     * @param text    kurze Beschreibung oder null
     */
    public abstract void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text);

    /**
     * Ein Befund, sobald er entsteht.
     *
     * @param versatz Stelle im Inhalt, auf die sich der Befund bezieht; -1 = ohne Stelle
     */
    public abstract void befund(Befund b, long versatz);
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Beobachter: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Version
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Version" AS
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
     * Metadaten tragen sie jetzt.
     */
    public static final String ENGINE = "0.7.0";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "7a";

    private Version() {
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Version: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Bearbeitungsfehler  (nutzt Befund, Meldung)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Bearbeitungsfehler" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Befund;
import com.dan.ordx.Meldung;

/**
 * Bricht eine Bearbeitung mit einem Befund ab: ungueltiger Befehl, nicht
 * unterstuetztes Ziel, unlesbare Quelle (dann mit dem Befund der Analyse).
 * Die Werkstatt macht daraus ein Ergebnis mit Status FEHLER.
 */
public final class Bearbeitungsfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Befund befund;

    public Bearbeitungsfehler(Meldung meldung, Object... werte) {
        this(new Befund(meldung, werte));
    }

    public Bearbeitungsfehler(Befund befund) {
        super(befund.code() + ": " + befund.text());
        this.befund = befund;
    }

    public Befund befund() {
        return befund;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Bearbeitungsfehler: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/HersheyDaten
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/HersheyDaten" AS
package com.dan.ordx.bearbeitung;

/**
 * Glyphen der Hershey-Schriften fuer die Wasserzeichen (Stufe 5b): Roman
 * Simplex (futural, serifenlos) und Roman Complex (timesr, mit Serifen), je die
 * Zeichen 32 bis 126 in der Kodierung der jhf-Dateien: erstes Zeichenpaar linke
 * und rechte Grenze, dann Punkte als Paare (Wert = Zeichen - 'R', y nach unten,
 * Grundlinie bei 9), " R" hebt den Stift. Dazu drei eigene Zeichen (sz, Copyright,
 * Grad) in derselben Kodierung.
 *
 * Quelle: hershey-fonts von Kamal Mostafa (github.com/kamalmostafa/hershey-fonts),
 * Dateien futural.jhf und timesr.jhf. Pflichtangaben zu den Schriftdaten:
 *
 * - The Hershey Fonts were originally created by Dr. A. V. Hershey while
 *   working at the U. S. National Bureau of Standards.
 * - The format of the Font data in this distribution was originally created
 *   by James Hurt, Cognition, Inc., 900 Technology Park Drive, Billerica,
 *   MA 01821 (mit-eddie!ci-dandelion!hurt).
 *
 * Die Daten stehen hier nicht im Format des U.S. NTIS (Bedingung 2 der Lizenz).
 */
final class HersheyDaten {

    private HersheyDaten() {
    }

    /** Roman Simplex (futural), Zeichen 32 bis 126. */
    static final String[] SIMPLEX = {
        "JZ",
        "MWRFRT RRYQZR[SZRY",
        "JZNFNM RVFVM",
        "H]SBLb RYBRb RLOZO RKUYU",
        "H\\PBP_ RTBT_ RYIWGTFPFMGKIKKLMMNOOUQWRXSYUYXWZT[P[MZKX",
        "F^[FI[ RNFPHPJOLMMKMIKIIJGLFNFPGSHVHYG[F RWTUUTWTYV[X[ZZ[X[VYTWT",
        "E_\\O\\N[MZMYNXPVUTXRZP[L[JZIYHWHUISJRQNRMSKSIRGPFNGMIMKNNPQUXWZY[[[\\Z\\Y",
        "MWRHQGRFSGSIRKQL",
        "KYVBTDRGPKOPOTPYR]T`Vb",
        "KYNBPDRGTKUPUTTYR]P`Nb",
        "JZRLRX RMOWU RWOMU",
        "E_RIR[ RIR[R",
        "NVSWRXQWRVSWSYQ[",
        "E_IR[R",
        "NVRVQWRXSWRV",
        "G][BIb",
        "H\\QFNGLJKOKRLWNZQ[S[VZXWYRYOXJVGSFQF",
        "H\\NJPISFS[",
        "H\\LKLJMHNGPFTFVGWHXJXLWNUQK[Y[",
        "H\\MFXFRNUNWOXPYSYUXXVZS[P[MZLYKW",
        "H\\UFKTZT RUFU[",
        "H\\WFMFLOMNPMSMVNXPYSYUXXVZS[P[MZLYKW",
        "H\\XIWGTFRFOGMJLOLTMXOZR[S[VZXXYUYTXQVOSNRNOOMQLT",
        "H\\YFO[ RKFYF",
        "H\\PFMGLILKMMONSOVPXRYTYWXYWZT[P[MZLYKWKTLRNPQOUNWMXKXIWGTFPF",
        "H\\XMWPURRSQSNRLPKMKLLINGQFRFUGWIXMXRWWUZR[P[MZLX",
        "NVROQPRQSPRO RRVQWRXSWRV",
        "NVROQPRQSPRO RSWRXQWRVSWSYQ[",
        "F^ZIJRZ[",
        "E_IO[O RIU[U",
        "F^JIZRJ[",
        "I[LKLJMHNGPFTFVGWHXJXLWNVORQRT RRYQZR[SZRY",
        "E`WNVLTKQKOLNMMPMSNUPVSVUUVS RQKOMNPNSOUPV RWKVSVUXVZV\\T]Q]O\\L[JYHWGTFQFNGLHJJILHOHRIUJWLYNZQ[T[WZYYZX RXKWSWUXV",
        "I[RFJ[ RRFZ[ RMTWT",
        "G\\KFK[ RKFTFWGXHYJYLXNWOTP RKPTPWQXRYTYWXYWZT[K[",
        "H]ZKYIWGUFQFOGMILKKNKSLVMXOZQ[U[WZYXZV",
        "G\\KFK[ RKFRFUGWIXKYNYSXVWXUZR[K[",
        "H[LFL[ RLFYF RLPTP RL[Y[",
        "HZLFL[ RLFYF RLPTP",
        "H]ZKYIWGUFQFOGMILKKNKSLVMXOZQ[U[WZYXZVZS RUSZS",
        "G]KFK[ RYFY[ RKPYP",
        "NVRFR[",
        "JZVFVVUYTZR[P[NZMYLVLT",
        "G\\KFK[ RYFKT RPOY[",
        "HYLFL[ RL[X[",
        "F^JFJ[ RJFR[ RZFR[ RZFZ[",
        "G]KFK[ RKFY[ RYFY[",
        "G]PFNGLIKKJNJSKVLXNZP[T[VZXXYVZSZNYKXIVGTFPF",
        "G\\KFK[ RKFTFWGXHYJYMXOWPTQKQ",
        "G]PFNGLIKKJNJSKVLXNZP[T[VZXXYVZSZNYKXIVGTFPF RSWY]",
        "G\\KFK[ RKFTFWGXHYJYLXNWOTPKP RRPY[",
        "H\\YIWGTFPFMGKIKKLMMNOOUQWRXSYUYXWZT[P[MZKX",
        "JZRFR[ RKFYF",
        "G]KFKULXNZQ[S[VZXXYUYF",
        "I[JFR[ RZFR[",
        "F^HFM[ RRFM[ RRFW[ R\\FW[",
        "H\\KFY[ RYFK[",
        "I[JFRPR[ RZFRP",
        "H\\YFK[ RKFYF RK[Y[",
        "KYOBOb RPBPb ROBVB RObVb",
        "KYKFY^",
        "KYTBTb RUBUb RNBUB RNbUb",
        "JZRDJR RRDZR",
        "I[Ib[b",
        "NVSKQMQORPSORNQO",
        "I\\XMX[ RXPVNTMQMONMPLSLUMXOZQ[T[VZXX",
        "H[LFL[ RLPNNPMSMUNWPXSXUWXUZS[P[NZLX",
        "I[XPVNTMQMONMPLSLUMXOZQ[T[VZXX",
        "I\\XFX[ RXPVNTMQMONMPLSLUMXOZQ[T[VZXX",
        "I[LSXSXQWOVNTMQMONMPLSLUMXOZQ[T[VZXX",
        "MYWFUFSGRJR[ ROMVM",
        "I\\XMX]W`VaTbQbOa RXPVNTMQMONMPLSLUMXOZQ[T[VZXX",
        "I\\MFM[ RMQPNRMUMWNXQX[",
        "NVQFRGSFREQF RRMR[",
        "MWRFSGTFSERF RSMS^RaPbNb",
        "IZMFM[ RWMMW RQSX[",
        "NVRFR[",
        "CaGMG[ RGQJNLMOMQNRQR[ RRQUNWMZM\\N]Q][",
        "I\\MMM[ RMQPNRMUMWNXQX[",
        "I\\QMONMPLSLUMXOZQ[T[VZXXYUYSXPVNTMQM",
        "H[LMLb RLPNNPMSMUNWPXSXUWXUZS[P[NZLX",
        "I\\XMXb RXPVNTMQMONMPLSLUMXOZQ[T[VZXX",
        "KXOMO[ ROSPPRNTMWM",
        "J[XPWNTMQMNNMPNRPSUTWUXWXXWZT[Q[NZMX",
        "MYRFRWSZU[W[ ROMVM",
        "I\\MMMWNZP[S[UZXW RXMX[",
        "JZLMR[ RXMR[",
        "G]JMN[ RRMN[ RRMV[ RZMV[",
        "J[MMX[ RXMM[",
        "JZLMR[ RXMR[P_NaLbKb",
        "J[XMM[ RMMXM RM[X[",
        "KYTBRCQDPFPHQJRKSMSOQQ RRCQEQGRISJTLTNSPORSTTVTXSZR[Q]Q_Ra RQSSUSWRYQZP\\P^Q`RaTb",
        "NVRBRb",
        "KYPBRCSDTFTHSJRKQMQOSQ RRCSESGRIQJPLPNQPURQTPVPXQZR[S]S_Ra RSSQUQWRYSZT\\T^S`RaPb",
        "F^IUISJPLONOPPTSVTXTZS[Q RISJQLPNPPQTTVUXUZT[Q[O",
        "JZJFJ[K[KFLFL[M[MFNFN[O[OFPFP[Q[QFRFR[S[SFTFT[U[UFVFV[W[WFXFX[Y[YFZFZ["
    };

    /** Roman Complex (timesr), Zeichen 32 bis 126. */
    static final String[] COMPLEX = {
        "JZ",
        "MWRFQHRTSHRF RRHRN RRYQZR[SZRY",
        "I[NFMGMM RNGMM RNFOGMM RWFVGVM RWGVM RWFXGVM",
        "H]SBLb RYBRb RLOZO RKUYU",
        "H\\PBP_ RTBT_ RXIWJXKYJYIWGTFPFMGKIKKLMMNOOUQWRYT RKKMMONUPWQXRYTYXWZT[P[MZKXKWLVMWLX",
        "F^[FI[ RNFPHPJOLMMKMIKIIJGLFNFPGSHVHYG[F RWTUUTWTYV[X[ZZ[X[VYTWT",
        "F_[NZO[P\\O\\N[MZMYNXPVUTXRZP[M[JZIXIUJSPORMSKSIRGPFNGMIMKNNPQUXWZZ[[[\\Z\\Y RM[KZJXJUKSMQ RMKNMVXXZZ[",
        "NVRFQM RSFQM",
        "KYVBTDRGPKOPOTPYR]T`Vb RTDRHQKPPPTQYR\\T`",
        "KYNBPDRGTKUPUTTYR]P`Nb RPDRHSKTPTTSYR\\P`",
        "JZRLRX RMOWU RWOMU",
        "E_RIR[ RIR[R",
        "NVSWRXQWRVSWSYQ[",
        "E_IR[R",
        "NVRVQWRXSWRV",
        "G][BIb",
        "H\\QFNGLJKOKRLWNZQ[S[VZXWYRYOXJVGSFQF RQFOGNHMJLOLRMWNYOZQ[ RS[UZVYWWXRXOWJVHUGSF",
        "H\\NJPISFS[ RRGR[ RN[W[",
        "H\\LJMKLLKKKJLHMGPFTFWGXHYJYLXNUPPRNSLUKXK[ RTFVGWHXJXLWNTPPR RKYLXNXSZVZXYYX RNXS[W[XZYXYV",
        "H\\LJMKLLKKKJLHMGPFTFWGXIXLWNTOQO RTFVGWIWLVNTO RTOVPXRYTYWXYWZT[P[MZLYKWKVLUMVLW RWQXTXWWYVZT[",
        "H\\THT[ RUFU[ RUFJUZU RQ[X[",
        "H\\MFKP RKPMNPMSMVNXPYSYUXXVZS[P[MZLYKWKVLUMVLW RSMUNWPXSXUWXUZS[ RMFWF RMGRGWF",
        "H\\WIVJWKXJXIWGUFRFOGMILKKOKULXNZQ[S[VZXXYUYTXQVOSNRNOOMQLT RRFPGNIMKLOLUMXOZQ[ RS[UZWXXUXTWQUOSN",
        "H\\KFKL RKJLHNFPFUIWIXHYF RLHNGPGUI RYFYIXLTQSSRVR[ RXLSQRSQVQ[",
        "H\\PFMGLILLMNPOTOWNXLXIWGTFPF RPFNGMIMLNNPO RTOVNWLWIVGTF RPOMPLQKSKWLYMZP[T[WZXYYWYSXQWPTO RPONPMQLSLWMYNZP[ RT[VZWYXWXSWQVPTO",
        "H\\XMWPURRSQSNRLPKMKLLINGQFSFVGXIYLYRXVWXUZR[O[MZLXLWMVNWMX RQSORMPLMLLMIOGQF RSFUGWIXLXRWVVXTZR[",
        "NVROQPRQSPRO RRVQWRXSWRV",
        "NVROQPRQSPRO RSWRXQWRVSWSYQ[",
        "F^ZIJRZ[",
        "E_IO[O RIU[U",
        "F^JIZRJ[",
        "I[MJNKMLLKLJMHNGPFSFVGWHXJXLWNVORQRT RSFUGVHWJWLVNTP RRYQZR[SZRY",
        "E`WNVLTKQKOLNMMPMSNUPVSVUUVS RQKOMNPNSOUPV RWKVSVUXVZV\\T]Q]O\\L[JYHWGTFQFNGLHJJILHOHRIUJWLYNZQ[T[WZYYZX RXKWSWUXV",
        "H\\RFK[ RRFY[ RRIX[ RMUVU RI[O[ RU[[[",
        "G]LFL[ RMFM[ RIFUFXGYHZJZLYNXOUP RUFWGXHYJYLXNWOUP RMPUPXQYRZTZWYYXZU[I[ RUPWQXRYTYWXYWZU[",
        "G\\XIYLYFXIVGSFQFNGLIKKJNJSKVLXNZQ[S[VZXXYV RQFOGMILKKNKSLVMXOZQ[",
        "G]LFL[ RMFM[ RIFSFVGXIYKZNZSYVXXVZS[I[ RSFUGWIXKYNYSXVWXUZS[",
        "G\\LFL[ RMFM[ RSLST RIFYFYLXF RMPSP RI[Y[YUX[",
        "G[LFL[ RMFM[ RSLST RIFYFYLXF RMPSP RI[P[",
        "G^XIYLYFXIVGSFQFNGLIKKJNJSKVLXNZQ[S[VZXX RQFOGMILKKNKSLVMXOZQ[ RXSX[ RYSY[ RUS\\S",
        "F^KFK[ RLFL[ RXFX[ RYFY[ RHFOF RUF\\F RLPXP RH[O[ RU[\\[",
        "MXRFR[ RSFS[ ROFVF RO[V[",
        "KZUFUWTZR[P[NZMXMVNUOVNW RTFTWSZR[ RQFXF",
        "F\\KFK[ RLFL[ RYFLS RQOY[ RPOX[ RHFOF RUF[F RH[O[ RU[[[",
        "I[NFN[ ROFO[ RKFRF RK[Z[ZUY[",
        "F_KFK[ RLFRX RKFR[ RYFR[ RYFY[ RZFZ[ RHFLF RYF]F RH[N[ RV[][",
        "G^LFL[ RMFYY RMHY[ RYFY[ RIFMF RVF\\F RI[O[",
        "G]QFNGLIKKJOJRKVLXNZQ[S[VZXXYVZRZOYKXIVGSFQF RQFOGMILKKOKRLVMXOZQ[ RS[UZWXXVYRYOXKWIUGSF",
        "G]LFL[ RMFM[ RIFUFXGYHZJZMYOXPUQMQ RUFWGXHYJYMXOWPUQ RI[P[",
        "G]QFNGLIKKJOJRKVLXNZQ[S[VZXXYVZRZOYKXIVGSFQF RQFOGMILKKOKRLVMXOZQ[ RS[UZWXXVYRYOXKWIUGSF RNYNXOVQURUTVUXV_W`Y`Z^Z] RUXV\\W^X_Y_Z^",
        "G]LFL[ RMFM[ RIFUFXGYHZJZLYNXOUPMP RUFWGXHYJYLXNWOUP RI[P[ RRPTQURXYYZZZ[Y RTQUSWZX[Z[[Y[X",
        "H\\XIYFYLXIVGSFPFMGKIKKLMMNOOUQWRYT RKKMMONUPWQXRYTYXWZT[Q[NZLXKUK[LX",
        "I\\RFR[ RSFS[ RLFKLKFZFZLYF RO[V[",
        "F^KFKULXNZQ[S[VZXXYUYF RLFLUMXOZQ[ RHFOF RVF\\F",
        "H\\KFR[ RLFRX RYFR[ RIFOF RUF[F",
        "F^JFN[ RKFNV RRFN[ RRFV[ RSFVV RZFV[ RGFNF RWF]F",
        "H\\KFX[ RLFY[ RYFK[ RIFOF RUF[F RI[O[ RU[[[",
        "H]KFRQR[ RLFSQS[ RZFSQ RIFOF RVF\\F RO[V[",
        "H\\XFK[ RYFL[ RLFKLKFYF RK[Y[YUX[",
        "KYOBOb RPBPb ROBVB RObVb",
        "KYKFY^",
        "KYTBTb RUBUb RNBUB RNbUb",
        "G]JTROZT RJTRPZT",
        "H\\Hb\\b",
        "LXPFUL RPFOGUL",
        "I]NONPMPMONNPMTMVNWOXQXXYZZ[ RWOWXXZZ[[[ RWQVRPSMTLVLXMZP[S[UZWX RPSNTMVMXNZP[",
        "G\\LFL[ RMFM[ RMPONQMSMVNXPYSYUXXVZS[Q[OZMX RSMUNWPXSXUWXUZS[ RIFMF",
        "H[WPVQWRXQXPVNTMQMNNLPKSKULXNZQ[S[VZXX RQMONMPLSLUMXOZQ[",
        "H]WFW[ RXFX[ RWPUNSMQMNNLPKSKULXNZQ[S[UZWX RQMONMPLSLUMXOZQ[ RTFXF RW[[[",
        "H[LSXSXQWOVNTMQMNNLPKSKULXNZQ[S[VZXX RWSWPVN RQMONMPLSLUMXOZQ[",
        "KXUGTHUIVHVGUFSFQGPIP[ RSFRGQIQ[ RMMUM RM[T[",
        "I\\QMONNOMQMSNUOVQWSWUVVUWSWQVOUNSMQM RONNPNTOV RUVVTVPUN RVOWNYMYNWN RNUMVLXLYM[P\\U\\X]Y^ RLYMZP[U[X\\Y^Y_XaUbObLaK_K^L\\O[",
        "G]LFL[ RMFM[ RMPONRMTMWNXPX[ RTMVNWPW[ RIFMF RI[P[ RT[[[",
        "MXRFQGRHSGRF RRMR[ RSMS[ ROMSM RO[V[",
        "MXSFRGSHTGSF RTMT_SaQbObNaN`O_P`Oa RSMS_RaQb RPMTM",
        "G\\LFL[ RMFM[ RWMMW RRSX[ RQSW[ RIFMF RTMZM RI[P[ RT[Z[",
        "MXRFR[ RSFS[ ROFSF RO[V[",
        "BcGMG[ RHMH[ RHPJNMMOMRNSPS[ ROMQNRPR[ RSPUNXMZM]N^P^[ RZM\\N]P][ RDMHM RD[K[ RO[V[ RZ[a[",
        "G]LML[ RMMM[ RMPONRMTMWNXPX[ RTMVNWPW[ RIMMM RI[P[ RT[[[",
        "H\\QMNNLPKSKULXNZQ[S[VZXXYUYSXPVNSMQM RQMONMPLSLUMXOZQ[ RS[UZWXXUXSWPUNSM",
        "G\\LMLb RMMMb RMPONQMSMVNXPYSYUXXVZS[Q[OZMX RSMUNWPXSXUWXUZS[ RIMMM RIbPb",
        "H\\WMWb RXMXb RWPUNSMQMNNLPKSKULXNZQ[S[UZWX RQMONMPLSLUMXOZQ[ RTb[b",
        "IZNMN[ ROMO[ ROSPPRNTMWMXNXOWPVOWN RKMOM RK[R[",
        "J[WOXMXQWOVNTMPMNNMOMQNRPSUUWVXW RMPNQPRUTWUXVXYWZU[Q[OZNYMWM[NY",
        "KZPFPWQZS[U[WZXX RQFQWRZS[ RMMUM",
        "G]LMLXMZP[R[UZWX RMMMXNZP[ RWMW[ RXMX[ RIMMM RTMXM RW[[[",
        "I[LMR[ RMMRY RXMR[ RJMPM RTMZM",
        "F^JMN[ RKMNX RRMN[ RRMV[ RSMVX RZMV[ RGMNM RWM]M",
        "H\\LMW[ RMMX[ RXML[ RJMPM RTMZM RJ[P[ RT[Z[",
        "H[LMR[ RMMRY RXMR[P_NaLbKbJaK`La RJMPM RTMZM",
        "I[WML[ RXMM[ RMMLQLMXM RL[X[XWW[",
        "KYTBRCQDPFPHQJRKSMSOQQ RRCQEQGRISJTLTNSPORSTTVTXSZR[Q]Q_Ra RQSSUSWRYQZP\\P^Q`RaTb",
        "NVRBRb",
        "KYPBRCSDTFTHSJRKQMQOSQ RRCSESGRIQJPLPNQPURQTPVPXQZR[S]S_Ra RSSQUQWRYSZT\\T^S`RaPb",
        "F^IUISJPLONOPPTSVTXTZS[Q RISJQLPNPPQTTVUXUZT[Q[O",
        "JZJFJ[K[KFLFL[M[MFNFN[O[OFPFP[Q[QFRFR[S[SFTFT[U[UFVFV[W[WFXFX[Y[YFZFZ["
    };

    /** Eigenes Zeichen: scharfes s (Breite wie b). */
    static final String SZ = "I[L[LLMHOFRFTGUIUKTMRNPN RPNSNVOXQXUWXUZR[P[";

    /** Eigenes Zeichen: Copyright (Kreis mit c). */
    static final String COPYRIGHT = "E_\\P\\S[UYWWYUZRZOZMYKWIUHSHPHMIKKIMGOFRFUFWGYI[K\\M\\P RVMTLRKPKOLMNMPMROTPURUTTVS";

    /** Eigenes Zeichen: Grad. */
    static final String GRAD = "MWUITKRLPKOIPGRFTGUI";
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/HersheyDaten: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Rasterbild  (nutzt Format)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Rasterbild" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Format;

/**
 * Ein Bild in der Bildwerkstatt: ARGB je Pixel (nicht vormultipliziert,
 * 8 Bit je Kanal, Zeilen von oben) und die Herkunft aus der Quelle (Format,
 * Inhalts- und Kompressionsformat, Einzelbilder, Metadaten). Die Operationen
 * liefern neue Rasterbilder mit derselben Herkunft.
 */
public final class Rasterbild {

    /**
     * Hoechstens so viele Pixel hat ein Bild in der Werkstatt, auch jedes
     * Zwischenergebnis (Plan Stufe 5, Entscheidung 2): 40 Millionen, je
     * Pixel 4 Byte, also 160 MB je Feld.
     */
    public static final long MAX_PIXEL = 40000000L;

    final int breite;
    final int hoehe;
    final int[] argb;

    // Herkunft (aus der Analyse der Quelle)
    Format format;
    String inhalt;
    String kompression;
    int einzelbilder = 1;
    int seite;
    String metadaten;

    Rasterbild(int breite, int hoehe, int[] argb) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.argb = argb;
    }

    /** Neues Raster mit derselben Herkunft. */
    Rasterbild mit(int w, int h, int[] px) {
        Rasterbild r = new Rasterbild(w, h, px);
        r.format = format;
        r.inhalt = inhalt;
        r.kompression = kompression;
        r.einzelbilder = einzelbilder;
        r.seite = seite;
        r.metadaten = metadaten;
        return r;
    }

    public int breite() {
        return breite;
    }

    public int hoehe() {
        return hoehe;
    }

    /** Format der Quelle oder null. */
    public Format format() {
        return format;
    }

    /** Inhaltsformat der Quelle (Kennung wie in ORDImage) oder null. */
    public String inhalt() {
        return inhalt;
    }

    /** Kompressionsformat der Quelle oder null. */
    public String kompression() {
        return kompression;
    }

    /** Pixel als ARGB, Zeilen von oben (das Feld selbst, nicht kopiert). */
    public int[] argb() {
        return argb;
    }

    /** Gibt es einen Pixel mit Alpha unter 255? */
    boolean hatAlpha() {
        for (int p : argb) {
            if (p >>> 24 != 255) {
                return true;
            }
        }
        return false;
    }

    /** Gibt es einen Pixel mit Alpha zwischen 1 und 254 (Teiltransparenz)? */
    boolean hatTeiltransparenz() {
        for (int p : argb) {
            int a = p >>> 24;
            if (a != 0 && a != 255) {
                return true;
            }
        }
        return false;
    }

    /** Sind alle Pixel grau (R = G = B)? */
    boolean istGrau() {
        for (int p : argb) {
            int r = (p >> 16) & 0xFF;
            if (r != ((p >> 8) & 0xFF) || r != (p & 0xFF)) {
                return false;
            }
        }
        return true;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Rasterbild: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Strichschrift  (nutzt HersheyDaten)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Strichschrift" AS
package com.dan.ordx.bearbeitung;

/**
 * Strichschrift fuer Text-Wasserzeichen (Stufe 5b, Entscheidung 3): die
 * Hershey-Schriften aus HersheyDaten, ausgepackt in Zahlen. Die OJVM hat
 * keine Schriften (Inventar 5a), deshalb zeichnet ORDX Text aus Strichen.
 *
 * Eine Glyphe ist ein int[][]: Zeile 0 = {links, rechts} (Grenzen fuer den
 * Vorschub), jede weitere Zeile ein Strich als x0, y0, x1, y1, ... in
 * Hershey-Einheiten (y nach unten, Grundlinie bei 9, Zeile von -16 bis 16).
 *
 * Zeichen: 32 bis 126 aus den Schriftdaten, dazu Umlaute (Grundzeichen mit
 * zwei Punkten), sz, Copyright und Grad (eigene Zeichen in HersheyDaten).
 */
final class Strichschrift {

    static final int SERIFENLOS = 0;
    static final int SERIFEN = 1;

    /** Grundlinie und Zeilenhoehe in Hershey-Einheiten. */
    static final int GRUNDLINIE = 9;
    static final int OBEN = -16;
    static final int ZEILE = 32;

    private static int[][][] serifenlos;
    private static int[][][] serifen;

    private Strichschrift() {
    }

    /** Gibt es fuer das Zeichen eine Glyphe? */
    static boolean hat(char c) {
        return c >= 32 && c <= 126 || "\u00c4\u00d6\u00dc\u00e4\u00f6\u00fc\u00df\u00a9\u00b0".indexOf(c) >= 0;
    }

    /** Glyphe eines Zeichens, null ohne Glyphe. */
    static int[][] glyphe(int schrift, char c) {
        int[][][] satz = satz(schrift);
        if (c >= 32 && c <= 126) {
            return satz[c - 32];
        }
        switch (c) {
            case '\u00c4':
                return mitPunkten(satz['A' - 32], -16, 4);
            case '\u00d6':
                return mitPunkten(satz['O' - 32], -16, 4);
            case '\u00dc':
                return mitPunkten(satz['U' - 32], -16, 4);
            case '\u00e4':
                return mitPunkten(satz['a' - 32], -8, 3);
            case '\u00f6':
                return mitPunkten(satz['o' - 32], -8, 3);
            case '\u00fc':
                return mitPunkten(satz['u' - 32], -8, 3);
            case '\u00df':
                return lesen(HersheyDaten.SZ);
            case '\u00a9':
                return lesen(HersheyDaten.COPYRIGHT);
            case '\u00b0':
                return lesen(HersheyDaten.GRAD);
            default:
                return null;
        }
    }

    private static synchronized int[][][] satz(int schrift) {
        if (schrift == SERIFEN) {
            if (serifen == null) {
                serifen = auspacken(HersheyDaten.COMPLEX);
            }
            return serifen;
        }
        if (serifenlos == null) {
            serifenlos = auspacken(HersheyDaten.SIMPLEX);
        }
        return serifenlos;
    }

    private static int[][][] auspacken(String[] daten) {
        int[][][] g = new int[daten.length][][];
        for (int i = 0; i < daten.length; i++) {
            g[i] = lesen(daten[i]);
        }
        return g;
    }

    /** Eine Glyphe aus der jhf-Kodierung: Grenzpaar, dann Punkte, " R" hebt den Stift. */
    static int[][] lesen(String d) {
        int striche = 0;
        boolean imStrich = false;
        for (int i = 2; i + 1 < d.length(); i += 2) {
            if (d.charAt(i) == ' ' && d.charAt(i + 1) == 'R') {
                imStrich = false;
            } else if (!imStrich) {
                striche++;
                imStrich = true;
            }
        }
        int[][] g = new int[striche + 1][];
        g[0] = new int[] {d.charAt(0) - 'R', d.charAt(1) - 'R'};
        int k = 0;
        int i = 2;
        while (i + 1 < d.length()) {
            if (d.charAt(i) == ' ' && d.charAt(i + 1) == 'R') {
                i += 2;
                continue;
            }
            int n = 0;
            int j = i;
            while (j + 1 < d.length() && !(d.charAt(j) == ' ' && d.charAt(j + 1) == 'R')) {
                n++;
                j += 2;
            }
            int[] s = new int[2 * n];
            for (int p = 0; p < n; p++) {
                s[2 * p] = d.charAt(i + 2 * p) - 'R';
                s[2 * p + 1] = d.charAt(i + 2 * p + 1) - 'R';
            }
            g[++k] = s;
            i = j;
        }
        return g;
    }

    /** Grundzeichen mit zwei Punkten (Rauten mit Radius 1) bei x = -dx und +dx, Hoehe y. */
    private static int[][] mitPunkten(int[][] basis, int y, int dx) {
        int[][] g = new int[basis.length + 2][];
        System.arraycopy(basis, 0, g, 0, basis.length);
        g[basis.length] = raute(-dx, y);
        g[basis.length + 1] = raute(dx, y);
        return g;
    }

    private static int[] raute(int x, int y) {
        return new int[] {x, y - 1, x - 1, y, x, y + 1, x + 1, y, x, y - 1};
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Strichschrift: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/Bildfehler  (nutzt Meldung)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/Bildfehler" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;

/**
 * Bricht das Lesen eines Bildes mit einem Befund ab. Die Leser werfen ihn,
 * BildLeser macht daraus den Befund im Ergebnis; was bis dahin gelesen ist
 * (Masse, Formate), bleibt erhalten.
 */
final class Bildfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Meldung meldung;
    private final Object[] werte;
    private long versatz = -1;

    Bildfehler(Meldung meldung, Object... werte) {
        super(meldung.text(werte));
        this.meldung = meldung;
        this.werte = werte;
    }

    Meldung meldung() {
        return meldung;
    }

    Object[] werte() {
        return werte;
    }

    /** Stelle im Inhalt, auf die sich der Befund bezieht (ab 0.4.1, nur fuer den Beobachter). */
    Bildfehler bei(long stelle) {
        this.versatz = stelle;
        return this;
    }

    /** Stelle des Befunds oder -1. */
    long versatz() {
        return versatz;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/Bildfehler: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/Inhalt
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/Inhalt" AS
package com.dan.ordx.bild;

/**
 * Kennungen des Inhaltsformats (ORDImage.contentFormat) nach dem Schema von
 * Oracle Multimedia: Bittiefe je Pixel, dann die Art.
 *
 * <pre>
 *   1BITMONOCHROME          schwarz/weiss (auch 1-Bit-Palette aus Schwarz und Weiss)
 *   {n}BITGRAYSCALE         Graustufen, n Bit           {n}BITGRAYSCALEA  mit Alpha
 *   {n}BITRGB               Farbe direkt, n = 3 x Kanal {n}BITRGBA        mit Alpha
 *   {n}BITCMYK              CMYK
 *   {n}BITLUTRGB, LUTGRAY   Palette mit n Bit je Index; T = eine transparente
 *                           Farbe (nur 0 oder 255), A = Alphawerte je Eintrag
 * </pre>
 * n zaehlt den ganzen Pixel: 24BITRGB, 32BITRGBA, 48BITRGB, 16BITGRAYSCALEA.
 */
final class Inhalt {

    static final int KEINE_TRANSPARENZ = 0;
    static final int TRANSPARENTE_FARBE = 1;
    static final int ALPHA = 2;

    private Inhalt() {
    }

    static String grau(int bits) {
        return bits == 1 ? "1BITMONOCHROME" : bits + "BITGRAYSCALE";
    }

    static String grauAlpha(int bitsGesamt) {
        return bitsGesamt + "BITGRAYSCALEA";
    }

    static String rgb(int bitsGesamt) {
        return bitsGesamt + "BITRGB";
    }

    static String rgba(int bitsGesamt) {
        return bitsGesamt + "BITRGBA";
    }

    static String cmyk(int bitsGesamt) {
        return bitsGesamt + "BITCMYK";
    }

    /**
     * Palette.
     *
     * @param bits    Bit je Index
     * @param palette Farben als 0xRRGGBB (null, wenn unbekannt)
     * @param anzahl  benutzte Eintraege
     */
    static String lut(int bits, int[] palette, int anzahl, int transparenz) {
        if (palette != null && bits == 1 && anzahl == 2 && transparenz == KEINE_TRANSPARENZ
                && ((palette[0] & 0xFFFFFF) == 0 && (palette[1] & 0xFFFFFF) == 0xFFFFFF
                    || (palette[0] & 0xFFFFFF) == 0xFFFFFF && (palette[1] & 0xFFFFFF) == 0)) {
            return "1BITMONOCHROME";
        }
        boolean grau = palette != null && anzahl > 0;
        for (int i = 0; grau && i < anzahl && i < palette.length; i++) {
            int r = (palette[i] >> 16) & 0xFF;
            int g = (palette[i] >> 8) & 0xFF;
            int b = palette[i] & 0xFF;
            grau = r == g && g == b;
        }
        String s = bits + (grau ? "BITLUTGRAY" : "BITLUTRGB");
        if (transparenz == TRANSPARENTE_FARBE) {
            return s + "T";
        }
        return transparenz == ALPHA ? s + "A" : s;
    }

    /** Bits, die ein Hoechstwert braucht (255 -> 8, 15 -> 4, 65535 -> 16). */
    static int bitsFuer(int hoechstwert) {
        return 32 - Integer.numberOfLeadingZeros(Math.max(1, hoechstwert));
    }

    /**
     * Ein Abtastwert mit beliebiger Tiefe als 8-Bit-Wert: 8 Bit unveraendert,
     * mehr als 8 Bit die oberen 8 Bit, weniger gerundet auf 0..255 gestreckt.
     */
    static int achtBit(int v, int bits) {
        if (bits == 8) {
            return v & 0xFF;
        }
        if (bits > 8) {
            return (v >>> (bits - 8)) & 0xFF;
        }
        int max = (1 << bits) - 1;
        return (v * 255 + max / 2) / max;
    }

    /** Wert mit Hoechstwert (Netpbm) als 8-Bit-Wert: 255 unveraendert, 65535 obere 8 Bit, sonst gerundet. */
    static int achtBitMax(int v, int max) {
        if (max == 255) {
            return v;
        }
        if (max == 65535) {
            return v >>> 8;
        }
        return (int) (((long) v * 255 + max / 2) / max);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/Inhalt: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/PdfParser
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/PdfParser" AS
package com.dan.ordx.dokument;

import java.io.ByteArrayOutputStream;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Liest PDF-Objekte aus einem Byte-Ausschnitt (ISO 32000-1, 7.2/7.3).
 *
 * Darstellung: Zahlen als Long oder Double, Namen als Name, Zeichenketten als
 * byte[], Felder als List, Verzeichnisse als Map (Schluessel ohne "/"),
 * Verweise als Ref, Stroeme als Strom, true/false als Boolean, null als NULL.
 * Reicht der Ausschnitt nicht, wirft der Parser Ende - der Aufrufer liest
 * dann einen groesseren Ausschnitt.
 *
 * Ab 0.4.1 oeffentlich: ORD_Studio liest Seiten, Schriften und Bilder mit
 * demselben Parser (Stufe C3, vorher eine Kopie im Studio).
 */
public final class PdfParser {

    /** Ein PDF-Name (ohne Schraegstrich). */
    public static final class Name {
        public final String wert;

        public Name(String wert) {
            this.wert = wert;
        }

        public boolean equals(Object o) {
            return o instanceof Name && ((Name) o).wert.equals(wert);
        }

        public int hashCode() {
            return wert.hashCode();
        }

        public String toString() {
            return "/" + wert;
        }
    }

    /** Verweis auf ein indirektes Objekt. */
    public static final class Ref {
        public final int nr;
        public final int gen;

        public Ref(int nr, int gen) {
            this.nr = nr;
            this.gen = gen;
        }

        public boolean equals(Object o) {
            return o instanceof Ref && ((Ref) o).nr == nr && ((Ref) o).gen == gen;
        }

        public int hashCode() {
            return nr * 31 + gen;
        }

        public String toString() {
            return nr + " " + gen + " R";
        }
    }

    /** Ein Strom: Verzeichnis und Lage der Daten in der Datei. */
    public static final class Strom {
        public final Map<String, Object> dict;
        public final long start;

        public Strom(Map<String, Object> dict, long start) {
            this.dict = dict;
            this.start = start;
        }
    }

    /** Schluesselwort (obj, endobj, stream, R, xref, trailer ...). */
    public static final class Wort {
        public final String wert;

        public Wort(String wert) {
            this.wert = wert;
        }
    }

    /** Ausschnitt zu Ende, bevor das Objekt vollstaendig war. */
    public static final class Ende extends RuntimeException {
        private static final long serialVersionUID = 1L;

        public Ende() {
            super("Ausschnitt zu kurz");
        }
    }

    /** Das PDF-null. */
    public static final Object NULL = new Wort("null");

    private static final Object FELD_ZU = new Wort("]");
    private static final Object DICT_ZU = new Wort(">>");

    public final byte[] b;
    public final long basis;
    public int pos;
    private final boolean dateiende;

    /**
     * @param b         Ausschnitt
     * @param basis     Lage von b[0] in der Datei
     * @param dateiende true, wenn b bis zum Dateiende reicht (dann ist "zu kurz" endgueltig)
     */
    public PdfParser(byte[] b, long basis, boolean dateiende) {
        this.b = b;
        this.basis = basis;
        this.dateiende = dateiende;
    }

    public static boolean leer(int c) {
        return c == 0 || c == 9 || c == 10 || c == 12 || c == 13 || c == 32;
    }

    public static boolean trenner(int c) {
        return c == '(' || c == ')' || c == '<' || c == '>' || c == '[' || c == ']' || c == '{' || c == '}'
            || c == '/' || c == '%';
    }

    private int c(int i) {
        if (i >= b.length) {
            throw new Ende();
        }
        return b[i] & 0xFF;
    }

    /** Ueberspringt Leerraum und Kommentare. */
    public void leerraum() {
        while (pos < b.length) {
            int c = b[pos] & 0xFF;
            if (leer(c)) {
                pos++;
            } else if (c == '%') {
                while (pos < b.length && b[pos] != '\n' && b[pos] != '\r') {
                    pos++;
                }
            } else {
                return;
            }
        }
    }

    /** Naechstes Element; Ende, wenn der Ausschnitt nicht reicht. */
    public Object element() {
        leerraum();
        if (pos >= b.length) {
            throw new Ende();
        }
        int c = c(pos);
        if (c == '/') {
            pos++;
            return new Name(name());
        }
        if (c == '(') {
            pos++;
            return zeichenkette();
        }
        if (c == '<') {
            if (c(pos + 1) == '<') {
                pos += 2;
                return verzeichnis();
            }
            pos++;
            return hex();
        }
        if (c == '>') {
            if (c(pos + 1) == '>') {
                pos += 2;
                return DICT_ZU;
            }
            pos++;
            throw new IllegalArgumentException("einzelnes '>' an Stelle " + (basis + pos));
        }
        if (c == '[') {
            pos++;
            return feld();
        }
        if (c == ']') {
            pos++;
            return FELD_ZU;
        }
        if (c == '+' || c == '-' || c == '.' || c >= '0' && c <= '9') {
            return zahlOderVerweis();
        }
        int start = pos;
        while (pos < b.length && !leer(b[pos] & 0xFF) && !trenner(b[pos] & 0xFF)) {
            pos++;
        }
        if (pos >= b.length && !dateiende) {
            throw new Ende();
        }
        if (pos == start) {
            pos++;
            throw new IllegalArgumentException("unerwartetes Zeichen '" + (char) c + "' an Stelle " + (basis + start));
        }
        String w = new String(b, start, pos - start, java.nio.charset.StandardCharsets.ISO_8859_1);
        if (w.equals("true")) {
            return Boolean.TRUE;
        }
        if (w.equals("false")) {
            return Boolean.FALSE;
        }
        if (w.equals("null")) {
            return NULL;
        }
        return new Wort(w);
    }

    /** Ein Wert (kein schliessendes Zeichen). */
    public Object wert() {
        Object o = element();
        if (o == FELD_ZU || o == DICT_ZU) {
            throw new IllegalArgumentException("unerwartetes Ende eines Felds oder Verzeichnisses an Stelle "
                                               + (basis + pos));
        }
        return o;
    }

    private String name() {
        StringBuilder sb = new StringBuilder();
        while (true) {
            if (pos >= b.length) {
                if (dateiende) {
                    break;
                }
                throw new Ende();
            }
            int c = b[pos] & 0xFF;
            if (leer(c) || trenner(c)) {
                break;
            }
            if (c == '#' && pos + 2 < b.length && hexwert(b[pos + 1]) >= 0 && hexwert(b[pos + 2]) >= 0) {
                sb.append((char) (hexwert(b[pos + 1]) * 16 + hexwert(b[pos + 2])));
                pos += 3;
            } else {
                sb.append((char) c);
                pos++;
            }
        }
        return sb.toString();
    }

    public static int hexwert(byte x) {
        int c = x & 0xFF;
        if (c >= '0' && c <= '9') {
            return c - '0';
        }
        if (c >= 'a' && c <= 'f') {
            return c - 'a' + 10;
        }
        if (c >= 'A' && c <= 'F') {
            return c - 'A' + 10;
        }
        return -1;
    }

    private byte[] zeichenkette() {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        int tiefe = 1;
        while (true) {
            int c = c(pos++);
            if (c == '\\') {
                int d = c(pos++);
                if (d == 'n') {
                    o.write('\n');
                } else if (d == 'r') {
                    o.write('\r');
                } else if (d == 't') {
                    o.write('\t');
                } else if (d == 'b') {
                    o.write('\b');
                } else if (d == 'f') {
                    o.write('\f');
                } else if (d >= '0' && d <= '7') {
                    int v = d - '0';
                    for (int i = 0; i < 2 && c(pos) >= '0' && c(pos) <= '7'; i++) {
                        v = v * 8 + c(pos++) - '0';
                    }
                    o.write(v & 0xFF);
                } else if (d == '\r') {
                    if (c(pos) == '\n') {
                        pos++;
                    }
                } else if (d != '\n') {
                    o.write(d);
                }
            } else if (c == '(') {
                tiefe++;
                o.write(c);
            } else if (c == ')') {
                if (--tiefe == 0) {
                    return o.toByteArray();
                }
                o.write(c);
            } else {
                o.write(c);
            }
        }
    }

    private byte[] hex() {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        int erste = -1;
        while (true) {
            int c = c(pos++);
            if (c == '>') {
                break;
            }
            int v = hexwert((byte) c);
            if (v < 0) {
                continue;
            }
            if (erste < 0) {
                erste = v;
            } else {
                o.write(erste * 16 + v);
                erste = -1;
            }
        }
        if (erste >= 0) {
            o.write(erste * 16);
        }
        return o.toByteArray();
    }

    private Map<String, Object> verzeichnis() {
        Map<String, Object> m = new LinkedHashMap<String, Object>();
        while (true) {
            Object k = element();
            if (k == DICT_ZU) {
                return m;
            }
            if (!(k instanceof Name)) {
                throw new IllegalArgumentException("Schluessel im Verzeichnis ist kein Name an Stelle " + (basis + pos));
            }
            Object v = element();
            if (v == DICT_ZU) {
                m.put(((Name) k).wert, NULL);
                return m;
            }
            m.put(((Name) k).wert, v);
        }
    }

    private List<Object> feld() {
        List<Object> l = new ArrayList<Object>();
        while (true) {
            Object o = element();
            if (o == FELD_ZU) {
                return l;
            }
            if (o == DICT_ZU) {
                throw new IllegalArgumentException("'>>' in einem Feld an Stelle " + (basis + pos));
            }
            l.add(o);
        }
    }

    private Object zahl() {
        int start = pos;
        boolean punkt = false;
        if (c(pos) == '+' || c(pos) == '-') {
            pos++;
        }
        while (true) {
            if (pos >= b.length) {
                if (!dateiende) {
                    throw new Ende();
                }
                break;
            }
            int c = b[pos] & 0xFF;
            if (c == '.') {
                punkt = true;
            } else if (c < '0' || c > '9') {
                break;
            }
            pos++;
        }
        String s = new String(b, start, pos - start, java.nio.charset.StandardCharsets.ISO_8859_1);
        if (s.equals("+") || s.equals("-") || s.equals(".") || s.isEmpty()) {
            return Long.valueOf(0);
        }
        try {
            if (punkt) {
                return Double.valueOf(s);
            }
            return Long.valueOf(s.length() > 18 ? s.substring(0, 18) : s);
        } catch (NumberFormatException e) {
            return Long.valueOf(0);
        }
    }

    /** Zahl, oder "n g R" als Verweis. */
    private Object zahlOderVerweis() {
        Object z = zahl();
        if (!(z instanceof Long)) {
            return z;
        }
        int merke = pos;
        try {
            leerraum();
            if (pos < b.length && c(pos) >= '0' && c(pos) <= '9') {
                Object g = zahl();
                leerraum();
                if (g instanceof Long && pos < b.length && c(pos) == 'R'
                        && (pos + 1 >= b.length || leer(c(pos + 1)) || trenner(c(pos + 1)))) {
                    pos++;
                    return new Ref((int) (long) (Long) z, (int) (long) (Long) g);
                }
            }
        } catch (Ende e) {
            if (!dateiende) {
                throw e;
            }
        }
        pos = merke;
        return z;
    }

    /**
     * Indirektes Objekt "nr gen obj Wert [stream]" ab pos.
     *
     * @return {Ref, Wert}; bei einem Strom ist Wert ein Strom (Daten ab start)
     */
    public Object[] indirekt() {
        leerraum();
        Object nr = element();
        Object gen = element();
        Object obj = element();
        if (!(nr instanceof Long) || !(gen instanceof Long) || !(obj instanceof Wort)
                || !((Wort) obj).wert.equals("obj")) {
            throw new IllegalArgumentException("kein 'n g obj' an Stelle " + basis);
        }
        Object w = wert();
        Ref r = new Ref((int) (long) (Long) nr, (int) (long) (Long) gen);
        int merke = pos;
        leerraum();
        if (w instanceof Map && pos + 6 <= b.length && new String(b, pos, 6,
                java.nio.charset.StandardCharsets.ISO_8859_1).equals("stream")) {
            pos += 6;
            if (pos < b.length && b[pos] == '\r') {
                pos++;
            }
            if (pos < b.length && b[pos] == '\n') {
                pos++;
            }
            Map<String, Object> d = (Map<String, Object>) w;
            return new Object[] {r, new Strom(d, basis + pos)};
        }
        if (w instanceof Map && pos + 6 > b.length && !dateiende) {
            throw new Ende();
        }
        pos = merke;
        return new Object[] {r, w};
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/PdfParser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/Sprache
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/Sprache" AS
package com.dan.ordx.dokument;

import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Sprache eines Dokuments aus Angaben im Dokument (Stufe 3c, Entscheidung 9):
 * HTML lang/xml:lang am html-Element oder Content-Language im meta-Element,
 * XML xml:lang (erstes Vorkommen, "x-default" zaehlt nicht), RTF \deflang
 * oder \lang (Windows-Sprachkennung), PDF /Lang oder dc:language im XMP.
 * Ergebnis ist die Hauptsprache nach ISO 639 in Kleinbuchstaben ("de").
 * Ohne Angabe gibt es keine Sprache; die Erkennung am Text kommt mit dem
 * Volltext in Stufe 7.
 */
final class Sprache {

    private static final Pattern HTML_TAG = Pattern.compile("<html\\b([^>]*)>", Pattern.CASE_INSENSITIVE);
    private static final Pattern LANG_ATTR = Pattern.compile(
            "(?:^|\\s)(?:xml:)?lang\\s*=\\s*[\"']?([A-Za-z]{1,8}(?:-[A-Za-z0-9]{1,8})*)", Pattern.CASE_INSENSITIVE);
    private static final Pattern META = Pattern.compile("<meta\\b([^>]*)>", Pattern.CASE_INSENSITIVE);
    private static final Pattern META_CL = Pattern.compile("http-equiv\\s*=\\s*[\"']?content-language",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern META_INHALT = Pattern.compile(
            "content\\s*=\\s*[\"']?([A-Za-z]{1,8}(?:-[A-Za-z0-9]{1,8})*)", Pattern.CASE_INSENSITIVE);
    private static final Pattern XML_LANG = Pattern.compile(
            "xml:lang\\s*=\\s*[\"']([A-Za-z]{1,8}(?:-[A-Za-z0-9]{1,8})*)[\"']");
    private static final Pattern RTF_LANG = Pattern.compile("\\\\(deflang|lang)(\\d+)");

    /** Windows-Hauptsprachkennung (LCID & 0x3FF) -> ISO 639-1. */
    private static final int[] LCID = {0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B, 0x0C,
        0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x18, 0x19, 0x1A, 0x1B, 0x1D, 0x1F, 0x22,
        0x24, 0x25, 0x26, 0x27, 0x62};
    private static final String[] ISO = {"ar", "bg", "ca", "zh", "cs", "da", "de", "el", "en", "es", "fi", "fr",
        "he", "hu", "is", "it", "ja", "ko", "nl", "no", "pl", "pt", "ro", "ru", "hr", "sk", "sv", "tr", "uk",
        "sl", "et", "lv", "lt", "fy"};

    private Sprache() {
    }

    /** Hauptsprache einer Sprachangabe ("de-DE" -> "de"); null fuer "x-default", "und", "i-..." u. a. */
    static String normieren(String tag) {
        if (tag == null) {
            return null;
        }
        String t = tag.trim().toLowerCase(Locale.ROOT);
        int p = t.indexOf('-');
        if (p < 0) {
            p = t.indexOf('_');
        }
        String haupt = p >= 0 ? t.substring(0, p) : t;
        if (!haupt.matches("[a-z]{2,3}") || haupt.equals("und") || haupt.equals("mul") || haupt.equals("zxx")) {
            return null;
        }
        return haupt;
    }

    static String html(String text) {
        Matcher h = HTML_TAG.matcher(text);
        if (h.find()) {
            Matcher a = LANG_ATTR.matcher(h.group(1));
            while (a.find()) {
                String s = normieren(a.group(1));
                if (s != null) {
                    return s;
                }
            }
        }
        Matcher m = META.matcher(text);
        while (m.find()) {
            String attr = m.group(1);
            if (META_CL.matcher(attr).find()) {
                Matcher c = META_INHALT.matcher(attr);
                if (c.find()) {
                    return normieren(c.group(1));
                }
            }
        }
        return null;
    }

    static String xml(String text) {
        Matcher m = XML_LANG.matcher(text);
        while (m.find()) {
            String s = normieren(m.group(1));
            if (s != null) {
                return s;
            }
        }
        return null;
    }

    static String rtf(String text) {
        Matcher m = RTF_LANG.matcher(text);
        String lang = null;
        while (m.find()) {
            String s = lcid(Integer.parseInt(m.group(2)));
            if (s == null) {
                continue;
            }
            if (m.group(1).equals("deflang")) {
                return s;
            }
            if (lang == null) {
                lang = s;
            }
        }
        return lang;
    }

    /** Windows-Sprachkennung -> ISO 639-1; null fuer 1024 (keine Sprache) und unbekannte. */
    static String lcid(int id) {
        if (id == 1024 || id <= 0) {
            return null;
        }
        int haupt = id & 0x3FF;
        for (int i = 0; i < LCID.length; i++) {
            if (LCID[i] == haupt) {
                return ISO[i];
            }
        }
        return null;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/Sprache: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/erkennung/TextAnalyse
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/erkennung/TextAnalyse" AS
package com.dan.ordx.erkennung;

import java.nio.charset.Charset;

/**
 * Untersucht, ob Bytes Text sind, und bestimmt Zeichensatz, BOM und Zeilenende.
 *
 * Reihenfolge: BOM (UTF-8, UTF-16, UTF-32) -> Steuerzeichen (NUL oder zu viele
 * Steuerzeichen = kein Text) -> UTF-8-Pruefung -> 8 Bit: Byte 0x80-0x9F
 * spricht fuer windows-1252, sonst ISO-8859-1. Reines ASCII ergibt US-ASCII.
 * Zeichensatznamen sind die kanonischen Java-Namen (UTF-8, ISO-8859-1,
 * windows-1252 ...).
 */
public final class TextAnalyse {

    /** Hoechstens so viele Byte werden untersucht. */
    public static final int FENSTER = 1024 * 1024;

    private boolean text;
    private String bomZeichensatz;
    private int bomLaenge;
    private String zeichensatz;
    private boolean utf8Gueltig;
    private int mehrbyte;
    private int c1;
    private String zeilenende;
    private boolean vollstaendig;
    private int geprueft;
    private String anfang = "";

    private TextAnalyse() {
    }

    /**
     * @param b            die ersten Byte des Inhalts
     * @param n            Anzahl gueltiger Byte in b
     * @param vollstaendig true, wenn b den ganzen Inhalt enthaelt
     */
    public static TextAnalyse pruefen(byte[] b, int n, boolean vollstaendig) {
        TextAnalyse t = new TextAnalyse();
        t.vollstaendig = vollstaendig;
        t.geprueft = n;
        t.bom(b, n);
        if (t.bomZeichensatz != null && t.bomZeichensatz.startsWith("UTF-16")
                || t.bomZeichensatz != null && t.bomZeichensatz.startsWith("UTF-32")) {
            t.breit(b, n);
        } else {
            t.schmal(b, n);
        }
        return t;
    }

    private void bom(byte[] b, int n) {
        if (n >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            bomZeichensatz = "UTF-8";
            bomLaenge = 3;
        } else if (n >= 4 && b[0] == 0 && b[1] == 0 && (b[2] & 0xFF) == 0xFE && (b[3] & 0xFF) == 0xFF) {
            bomZeichensatz = "UTF-32BE";
            bomLaenge = 4;
        } else if (n >= 4 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE && b[2] == 0 && b[3] == 0) {
            bomZeichensatz = "UTF-32LE";
            bomLaenge = 4;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF) {
            bomZeichensatz = "UTF-16BE";
            bomLaenge = 2;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE) {
            bomZeichensatz = "UTF-16LE";
            bomLaenge = 2;
        }
    }

    /** UTF-16/UTF-32 mit BOM: dekodieren und an den Zeichen pruefen. */
    private void breit(byte[] b, int n) {
        int einheit = bomZeichensatz.startsWith("UTF-32") ? 4 : 2;
        int laenge = ((n - bomLaenge) / einheit) * einheit;
        String s;
        try {
            s = new String(b, bomLaenge, laenge, Charset.forName(bomZeichensatz));
        } catch (RuntimeException e) {
            text = false;
            return;
        }
        int steuer = 0;
        int cr = 0;
        int lf = 0;
        int crlf = 0;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '\r') {
                if (i + 1 < s.length() && s.charAt(i + 1) == '\n') {
                    crlf++;
                    i++;
                } else {
                    cr++;
                }
            } else if (c == '\n') {
                lf++;
            } else if (c < 0x20 && c != '\t' && c != '\f' || c == 0x7F) {
                steuer++;
            }
        }
        text = steuer * 200 <= s.length();
        zeichensatz = bomZeichensatz;
        utf8Gueltig = false;
        zeilenende = zeilenende(cr, lf, crlf);
        anfang = s.substring(0, Math.min(s.length(), 4096));
    }

    /** 8-Bit-Zeichensaetze und UTF-8. */
    private void schmal(byte[] b, int n) {
        int steuer = 0;
        int hoch = 0;
        int cr = 0;
        int lf = 0;
        int crlf = 0;
        boolean nul = false;
        for (int i = bomLaenge; i < n; i++) {
            int c = b[i] & 0xFF;
            if (c == '\r') {
                if (i + 1 < n && b[i + 1] == '\n') {
                    crlf++;
                    i++;
                } else if (i + 1 < n || vollstaendig) {
                    cr++;
                }
            } else if (c == '\n') {
                lf++;
            } else if (c == 0) {
                nul = true;
            } else if (c < 0x20 && c != '\t' && c != '\f' || c == 0x7F) {
                if (!(c == 0x1A && i == n - 1 && vollstaendig)) {
                    steuer++;
                }
            } else if (c >= 0x80) {
                hoch++;
                if (c <= 0x9F) {
                    c1++;
                }
            }
        }
        int inhalt = n - bomLaenge;
        utf8Gueltig = utf8(b, bomLaenge, n);
        text = !nul && steuer * 200 <= inhalt && (utf8Gueltig || hoch * 10 <= inhalt * 3);
        zeilenende = zeilenende(cr, lf, crlf);
        if (bomZeichensatz != null) {
            zeichensatz = bomZeichensatz;
        } else if (utf8Gueltig) {
            zeichensatz = mehrbyte > 0 ? "UTF-8" : "US-ASCII";
        } else {
            zeichensatz = c1 > 0 ? "windows-1252" : "ISO-8859-1";
        }
        anfang = new String(b, bomLaenge, Math.min(Math.max(inhalt, 0), 4096),
                java.nio.charset.StandardCharsets.ISO_8859_1);
    }

    /** Strenge UTF-8-Pruefung (keine Ueberlaengen, keine Surrogate). */
    private boolean utf8(byte[] b, int von, int bis) {
        int i = von;
        while (i < bis) {
            int c = b[i] & 0xFF;
            if (c < 0x80) {
                i++;
                continue;
            }
            int folge;
            int min;
            if (c >= 0xC2 && c <= 0xDF) {
                folge = 1;
                min = 0x80;
            } else if (c >= 0xE0 && c <= 0xEF) {
                folge = 2;
                min = 0x800;
            } else if (c >= 0xF0 && c <= 0xF4) {
                folge = 3;
                min = 0x10000;
            } else {
                return false;
            }
            if (i + folge >= bis) {
                // Sequenz reicht ueber das Fensterende: nur bei vollstaendigem Inhalt ein Fehler
                return !vollstaendig;
            }
            int wert = c & (0x3F >> folge);
            for (int k = 1; k <= folge; k++) {
                int f = b[i + k] & 0xFF;
                if ((f & 0xC0) != 0x80) {
                    return false;
                }
                wert = (wert << 6) | (f & 0x3F);
            }
            if (wert < min || wert > 0x10FFFF || (wert >= 0xD800 && wert <= 0xDFFF)) {
                return false;
            }
            mehrbyte++;
            i += folge + 1;
        }
        return true;
    }

    private static String zeilenende(int cr, int lf, int crlf) {
        int arten = (cr > 0 ? 1 : 0) + (lf > 0 ? 1 : 0) + (crlf > 0 ? 1 : 0);
        if (arten == 0) {
            return null;
        }
        if (arten > 1) {
            return "GEMISCHT";
        }
        return crlf > 0 ? "CRLF" : lf > 0 ? "LF" : "CR";
    }

    /** true, wenn der Inhalt als Text gilt. */
    public boolean istText() {
        return text;
    }

    /** Zeichensatz laut BOM oder null. */
    public String bomZeichensatz() {
        return bomZeichensatz;
    }

    public boolean hatBom() {
        return bomZeichensatz != null;
    }

    /** Zeichensatz nach BOM oder Bytemuster. */
    public String zeichensatz() {
        return zeichensatz;
    }

    public boolean utf8Gueltig() {
        return utf8Gueltig;
    }

    /** Anzahl Byte im Bereich 0x80-0x9F (nur 8-Bit-Pruefung). */
    public int c1() {
        return c1;
    }

    public int mehrbyte() {
        return mehrbyte;
    }

    /** LF, CRLF, CR, GEMISCHT oder null (kein Zeilenumbruch). */
    public String zeilenende() {
        return zeilenende;
    }

    public boolean vollstaendig() {
        return vollstaendig;
    }

    public int geprueft() {
        return geprueft;
    }

    /** Die ersten (hoechstens) 4096 Zeichen nach dem BOM, fuer Signaturen in Textform. */
    public String anfang() {
        return anfang;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/erkennung/TextAnalyse: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/film/Filmfehler  (nutzt Meldung)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/film/Filmfehler" AS
package com.dan.ordx.film;

import com.dan.ordx.Meldung;

/**
 * Bricht das Lesen eines Films mit einem Befund ab. Was bis dahin gelesen
 * ist (Masse, Bildrate, Tonspur ...), bleibt im Ergebnis.
 */
final class Filmfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Meldung meldung;
    private final Object[] werte;
    private long versatz = -1;

    Filmfehler(Meldung meldung, Object... werte) {
        super(meldung.text(werte));
        this.meldung = meldung;
        this.werte = werte;
    }

    Meldung meldung() {
        return meldung;
    }

    Object[] werte() {
        return werte;
    }

    /** Stelle im Inhalt, auf die sich der Befund bezieht (ab 0.4.1, nur fuer den Beobachter). */
    Filmfehler bei(long stelle) {
        this.versatz = stelle;
        return this;
    }

    /** Stelle des Befunds oder -1. */
    long versatz() {
        return versatz;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/film/Filmfehler: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/json/JsonSchreiber
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/json/JsonSchreiber" AS
package com.dan.ordx.json;

import java.util.Iterator;
import java.util.List;
import java.util.Map;

/**
 * Schreibt JSON aus Map, List, String, Number, Boolean und null.
 *
 * Alles ausserhalb von ASCII wird als \\uXXXX geschrieben. Das Ergebnis ist
 * damit reines ASCII und kommt unveraendert durch jede Zeichensatz-Wandlung
 * (Java-String -> VARCHAR2 -> JSON_OBJECT_T).
 */
public final class JsonSchreiber {

    private JsonSchreiber() {
    }

    public static String schreiben(Object wert) {
        StringBuilder sb = new StringBuilder(256);
        wert(sb, wert);
        return sb.toString();
    }

    private static void wert(StringBuilder sb, Object w) {
        if (w == null) {
            sb.append("null");
        } else if (w instanceof String) {
            text(sb, (String) w);
        } else if (w instanceof Boolean) {
            sb.append(((Boolean) w).booleanValue() ? "true" : "false");
        } else if (w instanceof Double || w instanceof Float) {
            double d = ((Number) w).doubleValue();
            if (Double.isNaN(d) || Double.isInfinite(d)) {
                sb.append("null");
            } else if (d == Math.rint(d) && Math.abs(d) < 1e15) {
                sb.append((long) d);
            } else {
                sb.append(d);
            }
        } else if (w instanceof Number) {
            sb.append(w.toString());
        } else if (w instanceof Map) {
            sb.append('{');
            Iterator<? extends Map.Entry<?, ?>> it = ((Map<?, ?>) w).entrySet().iterator();
            while (it.hasNext()) {
                Map.Entry<?, ?> e = it.next();
                text(sb, String.valueOf(e.getKey()));
                sb.append(':');
                wert(sb, e.getValue());
                if (it.hasNext()) {
                    sb.append(',');
                }
            }
            sb.append('}');
        } else if (w instanceof List) {
            sb.append('[');
            List<?> l = (List<?>) w;
            for (int i = 0; i < l.size(); i++) {
                if (i > 0) {
                    sb.append(',');
                }
                wert(sb, l.get(i));
            }
            sb.append(']');
        } else {
            text(sb, w.toString());
        }
    }

    private static void text(StringBuilder sb, String s) {
        sb.append('"');
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            switch (c) {
                case '"':
                    sb.append("\\\"");
                    break;
                case '\\':
                    sb.append("\\\\");
                    break;
                case '\n':
                    sb.append("\\n");
                    break;
                case '\r':
                    sb.append("\\r");
                    break;
                case '\t':
                    sb.append("\\t");
                    break;
                default:
                    if (c < 0x20 || c > 0x7E) {
                        sb.append(String.format(java.util.Locale.ROOT, "\\u%04x", (int) c));
                    } else {
                        sb.append(c);
                    }
            }
        }
        sb.append('"');
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/json/JsonSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Ergebnis  (nutzt JsonSchreiber, Art, Format, Befund, Metadatum, Beobachter, Meldung, Stufe, Version)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Ergebnis" AS
package com.dan.ordx;

import com.dan.ordx.json.JsonSchreiber;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Ergebnis einer Analyse: Status, Art, Format, MIME, Groesse, Befunde und
 * die Eigenschaften des Formats.
 *
 * Die Schluessel der Eigenschaften sind dieselben wie unter "soll" im
 * Manifest des Kuestenarchivs (breite, hoehe, zeichensatz ...). So vergleicht
 * der Selbsttest Soll und Ist ohne Sonderfaelle, und das JSON ist zugleich
 * das Format der Migrationsspur (Stufe 8).
 *
 * Ab 3c sammelt das Ergebnis zusaetzlich die Metadatenfelder der Datei; sie
 * stehen nur im XML (comments), nicht im JSON.
 *
 * Ab 0.4.1 reicht es Bloecke und Befunde mit Stelle an einen Beobachter weiter
 * (Struktur-Inspektor von ORD_Studio); auf JSON und XML hat das keine Wirkung.
 */
public final class Ergebnis {

    private Art art;
    private Format format;
    private String mime;
    private long bytes = -1;
    private String endung;
    private String erkannt;
    private final Map<String, Object> werte = new LinkedHashMap<>();
    private final List<Befund> befunde = new ArrayList<>();
    private final List<Metadatum> metadaten = new ArrayList<>();
    private Beobachter beobachter;

    // ------------------------------------------------------------ Kopfdaten

    public Art art() {
        return art;
    }

    public Format format() {
        return format;
    }

    public String mime() {
        return mime;
    }

    public long bytes() {
        return bytes;
    }

    /** Dateiendung klein und ohne Punkt; "" ohne Endung; null wenn kein Name bekannt. */
    public String endung() {
        return endung;
    }

    /** Name eines erkannten, aber nicht unterstuetzten Formats (z. B. MP3). */
    public String erkannt() {
        return erkannt;
    }

    /** Setzt Format, Art und MIME zusammen. */
    public void format(Format f) {
        this.format = f;
        this.art = f == null ? null : f.art();
        this.mime = f == null ? null : f.mime();
    }

    public void mime(String m) {
        this.mime = m;
    }

    public void bytes(long b) {
        this.bytes = b;
    }

    public void endung(String e) {
        this.endung = e;
    }

    public void erkannt(String name) {
        this.erkannt = name;
    }

    // --------------------------------------------------------- Eigenschaften

    /** Setzt eine Eigenschaft (Schluessel wie im Manifest); null entfernt sie. */
    public void wert(String schluessel, Object wert) {
        if (wert == null) {
            werte.remove(schluessel);
        } else {
            werte.put(schluessel, wert);
        }
    }

    public Object wert(String schluessel) {
        return werte.get(schluessel);
    }

    public Map<String, Object> werte() {
        return Collections.unmodifiableMap(werte);
    }

    // ------------------------------------------------------------- Metadaten

    /**
     * Ein Feld aus den Metadaten der Datei (RIFF-INFO, AU-Anmerkung, AIFF-Text,
     * QuickTime-Benutzerdaten, PDF-Infoverzeichnis ...). Nicht im JSON - zu lang
     * fuer VARCHAR2 -, sondern im XML fuer comments (com.dan.ordx.xml.MediumXml).
     */
    public void metadatum(String quelle, String id, String name, String text) {
        if (text != null) {
            metadaten.add(new Metadatum(quelle, id, name, text));
        }
    }

    public List<Metadatum> metadaten() {
        return Collections.unmodifiableList(metadaten);
    }

    // ------------------------------------------------------------ Beobachter

    /** Setzt den Beobachter des Aufbaus (ab 0.4.1); null = keiner (in der Datenbank immer). */
    public void beobachter(Beobachter b) {
        this.beobachter = b;
    }

    /** Wird der Aufbau beobachtet? Die Leser bauen Blocktexte nur dann. */
    public boolean beobachtet() {
        return beobachter != null;
    }

    /** Meldet einen Block an den Beobachter (siehe Beobachter.block); ohne Beobachter nichts. */
    public void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        if (beobachter != null) {
            beobachter.block(ebene, kennung, versatz, laenge, kopf, text);
        }
    }

    // --------------------------------------------------------------- Befunde

    public void befund(Meldung m, Object... w) {
        befundBei(-1, m, w);
    }

    /**
     * Ein Befund an einer Stelle des Inhalts (ab 0.4.1). Die Stelle geht nur an
     * den Beobachter; JSON und XML bleiben wie ohne Stelle.
     *
     * @param versatz Stelle im Inhalt, -1 = ohne
     */
    public void befundBei(long versatz, Meldung m, Object... w) {
        Befund b = new Befund(m, w);
        befunde.add(b);
        if (beobachter != null) {
            beobachter.befund(b, versatz);
        }
    }

    /** Uebernimmt einen fertigen Befund (z. B. aus einer anderen Analyse). */
    public void befund(Befund b) {
        befunde.add(b);
    }

    public List<Befund> befunde() {
        return Collections.unmodifiableList(befunde);
    }

    /** Gesamtstatus: schwerster Befund, OK ohne Befunde. */
    public Stufe status() {
        Stufe s = Stufe.OK;
        for (Befund b : befunde) {
            s = s.max(b.stufe());
        }
        return s;
    }

    /** Erster Befund der Stufe FEHLER oder null. */
    public Befund ersterFehler() {
        for (Befund b : befunde) {
            if (b.stufe() == Stufe.FEHLER) {
                return b;
            }
        }
        return null;
    }

    // ------------------------------------------------------------------ JSON

    /** Ergebnis als geordnete Map (Grundlage fuer JSON). */
    public Map<String, Object> alsMap() {
        Map<String, Object> m = new LinkedHashMap<>();
        Stufe status = status();
        m.put("status", status.name());
        m.put("art", art == null ? null : art.name());
        m.put("format", format == null ? null : format.kennung());
        m.put("mime", mime);
        m.put("bytes", bytes < 0 ? null : bytes);
        m.put("endung", endung);
        if (erkannt != null) {
            m.put("erkannt", erkannt);
        }
        m.putAll(werte);
        List<Map<String, Object>> bl = new ArrayList<>();
        for (Befund b : befunde) {
            Map<String, Object> e = new LinkedHashMap<>();
            e.put("code", b.code());
            e.put("stufe", b.stufe().name());
            e.put("text", b.text());
            bl.add(e);
        }
        m.put("befunde", bl);
        Befund f = ersterFehler();
        if (f != null) {
            m.put("fehlernummer", f.meldung().gruppe().oraFehler());
            m.put("fehlertext", f.code() + ": " + f.text());
        }
        m.put("ordx", Version.ENGINE);
        return m;
    }

    public String alsJson() {
        return JsonSchreiber.schreiben(alsMap());
    }

    public String toString() {
        return alsJson();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Ergebnis: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Werkstueck  (nutzt Ergebnis)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Werkstueck" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Ergebnis;

/**
 * Ergebnis der Bildwerkstatt: die geschriebene Datei (null bei FEHLER) und
 * ihre Analyse mit dem Befehl in kanonischer Form und den Hinweisen der
 * Bearbeitung (Befunde der Stufe OK, ORDX-0611 ... 0614).
 */
public final class Werkstueck {

    public final byte[] daten;
    public final Ergebnis ergebnis;

    public Werkstueck(byte[] daten, Ergebnis ergebnis) {
        this.daten = daten;
        this.ergebnis = ergebnis;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Werkstueck: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/merkmal/Farbtransport
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/merkmal/Farbtransport" AS
package com.dan.ordx.merkmal;

/**
 * Abstand zweier Farbhistogramme als Transport (Earth Mover's Distance): wie
 * viel Farbe muss wie weit verschoben werden, damit aus dem einen das andere
 * wird? Ueber die ganze Menge gemittelt, also 0 bis 100 wie der Farbabstand.
 *
 * Hat die gesuchte Verteilung weniger als 100 Prozent (etwa nur "30 Prozent
 * Blau"), ist der Rest offen: gesucht wird die guenstigste Teilmenge.
 *
 * Genaue Loesung mit ganzen Zahlen (kuerzeste Wege mit Potentialen), damit
 * jede JVM auf denselben Wert kommt.
 */
final class Farbtransport {

    private static final long WEIT = Long.MAX_VALUE / 4;

    private Farbtransport() {
    }

    /**
     * @param menge  gesuchte Mengen, zusammen hoechstens so viel wie angebot
     * @param angebot vorhandene Mengen
     * @param kosten je Paar (gesucht, vorhanden), ab 0
     * @return Summe aus Menge mal Kosten der guenstigsten Verschiebung
     */
    static long kosten(long[] menge, long[] angebot, int[][] kosten) {
        int n = menge.length;
        int m = angebot.length;
        long[] offen = menge.clone();
        long[] frei = angebot.clone();
        long[][] fluss = new long[n][m];
        long[] pz = new long[n];
        long[] ps = new long[m];
        long summe = 0;
        long[] dz = new long[n];
        long[] ds = new long[m];
        boolean[] fz = new boolean[n];
        boolean[] fs = new boolean[m];
        int[] vonSpalte = new int[n];
        int[] vonZeile = new int[m];
        while (true) {
            // Dijkstra von allen Zeilen mit offener Menge
            boolean rest = false;
            for (int i = 0; i < n; i++) {
                fz[i] = false;
                vonSpalte[i] = -1;
                dz[i] = offen[i] > 0 ? -pz[i] : WEIT;
                rest |= offen[i] > 0;
            }
            if (!rest) {
                return summe;
            }
            for (int j = 0; j < m; j++) {
                fs[j] = false;
                vonZeile[j] = -1;
                ds[j] = WEIT;
            }
            int ziel = -1;
            long zielweg = WEIT;
            while (true) {
                int b = -1;
                long d = WEIT;
                for (int i = 0; i < n; i++) {
                    if (!fz[i] && dz[i] < d) {
                        d = dz[i];
                        b = i;
                    }
                }
                for (int j = 0; j < m; j++) {
                    if (!fs[j] && ds[j] < d) {
                        d = ds[j];
                        b = n + j;
                    }
                }
                if (b < 0) {
                    break;
                }
                if (b < n) {
                    fz[b] = true;
                    for (int j = 0; j < m; j++) {
                        long x = d + kosten[b][j] + pz[b] - ps[j];
                        if (!fs[j] && x < ds[j]) {
                            ds[j] = x;
                            vonZeile[j] = b;
                        }
                    }
                } else {
                    int j = b - n;
                    fs[j] = true;
                    if (frei[j] > 0 && d + ps[j] < zielweg) {
                        zielweg = d + ps[j];
                        ziel = j;
                    }
                    for (int i = 0; i < n; i++) {
                        long x = d - kosten[i][j] + ps[j] - pz[i];
                        if (fluss[i][j] > 0 && !fz[i] && x < dz[i]) {
                            dz[i] = x;
                            vonSpalte[i] = j;
                        }
                    }
                }
            }
            for (int i = 0; i < n; i++) {
                pz[i] += dz[i] < WEIT ? dz[i] : 0;
            }
            for (int j = 0; j < m; j++) {
                ps[j] += ds[j] < WEIT ? ds[j] : 0;
            }
            // Engstelle auf dem Weg zurueck, dann verschieben
            long d = frei[ziel];
            int j = ziel;
            while (true) {
                int i = vonZeile[j];
                if (vonSpalte[i] < 0) {
                    d = Math.min(d, offen[i]);
                    break;
                }
                d = Math.min(d, fluss[i][vonSpalte[i]]);
                j = vonSpalte[i];
            }
            frei[ziel] -= d;
            j = ziel;
            while (true) {
                int i = vonZeile[j];
                fluss[i][j] += d;
                summe += d * kosten[i][j];
                if (vonSpalte[i] < 0) {
                    offen[i] -= d;
                    break;
                }
                j = vonSpalte[i];
                fluss[i][j] -= d;
                summe -= d * kosten[i][j];
            }
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/merkmal/Farbtransport: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/merkmal/Merkmale  (nutzt Befund, Meldung, Bearbeitungsfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/merkmal/Merkmale" AS
package com.dan.ordx.merkmal;

import com.dan.ordx.Befund;
import com.dan.ordx.Meldung;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import java.util.ArrayList;
import java.util.List;

/**
 * Die vier Merkmale eines Bildes nach SQL/MM Still Image (ab 0.6.0), so wie
 * sie in SI_StillImage stehen: Durchschnittsfarbe, Farbhistogramm, Farbe nach
 * Position, Textur. Jedes darf fehlen (null).
 *
 * Alle Zahlen sind ganz: Farben als 0xRRGGBB, Anteile und Texturwerte in
 * Zehntausendsteln (100 Prozent = 1000000). So steht in den Objekten der
 * Datenbank genau das, womit gerechnet wird, und die OJVM kommt auf dieselben
 * Werte wie jede andere JVM.
 *
 * Als Text (text(), lesen()) gehen die Merkmale zwischen PL/SQL und Java hin
 * und her: vier Teile mit | dazwischen, leer = fehlt,
 *   RRGGBB | RRGGBB:12.3456 RRGGBB:... | RRGGBB ... (hoechstens neun) |
 *   Grobheit Kontrast Gerichtetheit Richtung Kanten
 */
public final class Merkmale {

    /** Ganze Zahl fuer 1 Prozent bzw. 1 Punkt. */
    public static final int EINHEIT = 10000;
    /** 100 Prozent. */
    public static final int GANZ = 100 * EINHEIT;
    /** Hoechstens so viele Farben im Histogramm (SI_MaxHistogramLength). */
    public static final int MAX_FARBEN = 100;
    /** Felder der Farbe nach Position (SI_NumberSections). */
    public static final int FELDER = 9;
    /** Texturwerte (SI_MaxTextureLength). */
    public static final int TEXTURWERTE = 5;

    static final int GROBHEIT = 0;
    static final int KONTRAST = 1;
    static final int GERICHTET = 2;
    /** Richtung der Linien in Grad, 0 = waagerecht, 90 = senkrecht, gegen den Uhrzeiger, unter 180. */
    static final int RICHTUNG = 3;
    static final int KANTEN = 4;

    /** Durchschnittsfarbe 0xRRGGBB, -1 = fehlt. */
    int farbe = -1;
    /** Farben des Histogramms, der groesste Anteil zuerst; null = fehlt. */
    int[] farben;
    /** Anteile dazu in Zehntausendstel Prozent. */
    int[] anteile;
    /** Haeufigste Farbe je Feld, zeilenweise von oben links; null = fehlt. */
    int[] positionen;
    /** Texturwerte in Zehntausendsteln; null = fehlt. */
    int[] textur;

    Merkmale() {
    }

    public boolean mitFarbe() {
        return farbe >= 0;
    }

    public boolean mitHistogramm() {
        return farben != null;
    }

    public boolean mitPositionen() {
        return positionen != null;
    }

    public boolean mitTextur() {
        return textur != null;
    }

    /** Durchschnittsfarbe 0xRRGGBB oder -1. */
    public int farbe() {
        return farbe;
    }

    public int[] farben() {
        return farben == null ? null : farben.clone();
    }

    /** Anteile in Zehntausendstel Prozent (1000000 = 100 Prozent). */
    public int[] anteile() {
        return anteile == null ? null : anteile.clone();
    }

    public int[] positionen() {
        return positionen == null ? null : positionen.clone();
    }

    /** Grobheit, Kontrast, Gerichtetheit, Richtung, Kanten in Zehntausendsteln. */
    public int[] textur() {
        return textur == null ? null : textur.clone();
    }

    // ---------------------------------------------------------------- Text

    /** Die vier Teile mit | dazwischen. */
    public String text() {
        return farbtext() + "|" + histogrammtext() + "|" + positionstext() + "|" + texturtext();
    }

    public String farbtext() {
        return farbe < 0 ? "" : hex(farbe);
    }

    public String histogrammtext() {
        if (farben == null) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < farben.length; i++) {
            b.append(i > 0 ? " " : "").append(hex(farben[i])).append(':').append(zahl(anteile[i]));
        }
        return b.toString();
    }

    public String positionstext() {
        if (positionen == null) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < positionen.length; i++) {
            b.append(i > 0 ? " " : "").append(hex(positionen[i]));
        }
        return b.toString();
    }

    public String texturtext() {
        if (textur == null) {
            return "";
        }
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < textur.length; i++) {
            b.append(i > 0 ? " " : "").append(zahl(textur[i]));
        }
        return b.toString();
    }

    /** Liest die Form von text(); mit ORDX-0701, wenn etwas nicht stimmt. */
    public static Merkmale lesen(String text) throws Bearbeitungsfehler {
        Merkmale m = new Merkmale();
        if (text == null) {
            return m;
        }
        List<String> teile = teile(text, '|');
        if (teile.size() != 4) {
            throw fehler("vier Teile mit | erwartet, " + teile.size() + " gefunden");
        }
        String f = teile.get(0).trim();
        if (!f.isEmpty()) {
            m.farbe = farbe(f);
        }
        List<String> h = worte(teile.get(1));
        if (!h.isEmpty()) {
            if (h.size() > MAX_FARBEN) {
                throw fehler("Histogramm mit " + h.size() + " Farben (hoechstens " + MAX_FARBEN + ")");
            }
            m.farben = new int[h.size()];
            m.anteile = new int[h.size()];
            for (int i = 0; i < h.size(); i++) {
                int k = h.get(i).indexOf(':');
                if (k < 0) {
                    throw fehler("Farbe:Anteil erwartet, nicht " + h.get(i));
                }
                m.farben[i] = farbe(h.get(i).substring(0, k));
                m.anteile[i] = zahl(h.get(i).substring(k + 1));
            }
        }
        List<String> p = worte(teile.get(2));
        if (!p.isEmpty()) {
            if (p.size() > FELDER) {
                throw fehler(p.size() + " Positionsfarben (hoechstens " + FELDER + ")");
            }
            m.positionen = new int[p.size()];
            for (int i = 0; i < p.size(); i++) {
                m.positionen[i] = farbe(p.get(i));
            }
        }
        List<String> t = worte(teile.get(3));
        if (!t.isEmpty()) {
            if (t.size() != TEXTURWERTE) {
                throw fehler(t.size() + " Texturwerte (" + TEXTURWERTE + " erwartet)");
            }
            m.textur = new int[TEXTURWERTE];
            for (int i = 0; i < TEXTURWERTE; i++) {
                m.textur[i] = zahl(t.get(i));
            }
            if (m.textur[RICHTUNG] >= 180 * EINHEIT) {
                m.textur[RICHTUNG] = m.textur[RICHTUNG] % (180 * EINHEIT);
            }
        }
        return m;
    }

    private static Bearbeitungsfehler fehler(String text) {
        return new Bearbeitungsfehler(new Befund(Meldung.MERKMAL_UNGUELTIG, text));
    }

    private static List<String> teile(String s, char trenner) {
        List<String> l = new ArrayList<String>();
        int von = 0;
        for (int i = 0; i <= s.length(); i++) {
            if (i == s.length() || s.charAt(i) == trenner) {
                l.add(s.substring(von, i));
                von = i + 1;
            }
        }
        return l;
    }

    private static List<String> worte(String s) {
        List<String> l = new ArrayList<String>();
        for (String w : teile(s, ' ')) {
            if (!w.isEmpty()) {
                l.add(w);
            }
        }
        return l;
    }

    private static int farbe(String s) throws Bearbeitungsfehler {
        if (s.length() == 6) {
            int f = 0;
            for (int i = 0; i < 6; i++) {
                int z = Character.digit(s.charAt(i), 16);
                if (z < 0) {
                    f = -1;
                    break;
                }
                f = f << 4 | z;
            }
            if (f >= 0) {
                return f;
            }
        }
        throw fehler("Farbe als sechs Hexziffern erwartet, nicht " + s);
    }

    /** Dezimalzahl ab 0 mit Punkt, auf vier Stellen gerundet. */
    private static int zahl(String s) throws Bearbeitungsfehler {
        long g = 0;
        int stellen = -1;
        boolean ziffer = false;
        boolean auf = false;
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '.' && stellen < 0) {
                stellen = 0;
            } else if (c >= '0' && c <= '9') {
                ziffer = true;
                if (stellen < 4) {
                    g = 10 * g + (c - '0');
                    if (stellen >= 0) {
                        stellen++;
                    }
                } else if (stellen == 4) {
                    auf = c >= '5';
                    stellen++;
                }
                if (g > 1000000000L) {
                    throw fehler("Zahl zu gross: " + s);
                }
            } else {
                throw fehler("Zahl ab 0 erwartet, nicht " + s);
            }
        }
        if (!ziffer) {
            throw fehler("Zahl ab 0 erwartet, nicht " + s);
        }
        for (int i = Math.max(0, stellen); i < 4; i++) {
            g *= 10;
        }
        g += auf ? 1 : 0;
        if (g > 1000 * (long) EINHEIT) {
            throw fehler("Zahl zu gross: " + s);
        }
        return (int) g;
    }

    /** Zehntausendstel als Dezimalzahl mit Punkt, ohne Nullen am Ende. */
    static String zahl(long v) {
        String s = String.valueOf(v / EINHEIT);
        int rest = (int) (v % EINHEIT);
        if (rest == 0) {
            return s;
        }
        String n = String.valueOf(EINHEIT + rest).substring(1);
        int e = 4;
        while (n.charAt(e - 1) == '0') {
            e--;
        }
        return s + "." + n.substring(0, e);
    }

    static String hex(int rgb) {
        String s = Integer.toHexString(0x1000000 | rgb & 0xFFFFFF);
        return s.substring(1).toUpperCase(java.util.Locale.ROOT);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/merkmal/Merkmale: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/merkmal/Aehnlichkeit  (nutzt Bearbeitungsfehler, Merkmale, Farbtransport)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/merkmal/Aehnlichkeit" AS
package com.dan.ordx.merkmal;

import com.dan.ordx.bearbeitung.Bearbeitungsfehler;

/**
 * Vergleicht ein gesuchtes Merkmal mit einem Bild - Ersatz fuer SI_Score und
 * die Funktionen SI_ScoreBy... (ab 0.6.0). Wie bei Oracle: 0 = gleich, 100 =
 * voellig verschieden; die Merkmalsliste ist das mit den Gewichten gewogene
 * Mittel. Die Werte selbst sind eigene (siehe Merkmalsrechner), nicht die von
 * Oracle.
 *
 * - Farbe: Abstand im RGB-Wuerfel, Schwarz zu Weiss = 100.
 * - Histogramm: Farbtransport (wie viel Farbe muesste wie weit verschoben
 *   werden). Ein Histogramm mit weniger als 100 Prozent laesst den Rest offen,
 *   eines mit mehr wird auf 100 Prozent verkleinert.
 * - Position: mittlerer Farbabstand der Felder.
 * - Textur: Mittel der fuenf Unterschiede; die Richtung zaehlt nur so weit,
 *   wie beide Bilder gerichtet sind.
 *
 * Ergebnisse in Zehntausendsteln (1000000 = 100), -1 = nicht vergleichbar
 * (ein Merkmal fehlt).
 */
public final strictfp class Aehnlichkeit {

    /** Laenge der Raumdiagonale des RGB-Wuerfels, zum Quadrat. */
    private static final double DIAGONALE2 = 3.0 * 255 * 255;

    private Aehnlichkeit() {
    }

    /** Abstand zweier Farben 0xRRGGBB: 0 bis 1000000. */
    public static int farbabstand(int a, int b) {
        int r = (a >> 16 & 0xFF) - (b >> 16 & 0xFF);
        int g = (a >> 8 & 0xFF) - (b >> 8 & 0xFF);
        int d = (a & 0xFF) - (b & 0xFF);
        return (int) Math.floor(Math.sqrt((r * r + g * g + d * d) / DIAGONALE2) * Merkmale.GANZ + 0.5);
    }

    public static int farbe(Merkmale gesucht, Merkmale bild) {
        return gesucht.farbe < 0 || bild.farbe < 0 ? -1 : farbabstand(gesucht.farbe, bild.farbe);
    }

    public static int histogramm(Merkmale gesucht, Merkmale bild) {
        if (gesucht.farben == null || bild.farben == null) {
            return -1;
        }
        long[] menge = hoechstensGanz(gesucht.anteile);
        long[] angebot = hoechstensGanz(bild.anteile);
        long m = summe(menge);
        long a = summe(angebot);
        if (m == 0 || a == 0) {
            return -1;
        }
        if (a < m) {
            // auch das Bild ist nur ein Teil (selbst gebautes Histogramm): beide auf dieselbe Menge
            for (int i = 0; i < menge.length; i++) {
                menge[i] *= a;
            }
            for (int j = 0; j < angebot.length; j++) {
                angebot[j] *= m;
            }
            m *= a;
        }
        int[][] k = new int[menge.length][angebot.length];
        for (int i = 0; i < menge.length; i++) {
            for (int j = 0; j < angebot.length; j++) {
                k[i][j] = farbabstand(gesucht.farben[i], bild.farben[j]);
            }
        }
        return (int) teilen(Farbtransport.kosten(menge, angebot, k), m);
    }

    public static int positionen(Merkmale gesucht, Merkmale bild) {
        if (gesucht.positionen == null || bild.positionen == null) {
            return -1;
        }
        int n = Math.min(gesucht.positionen.length, bild.positionen.length);
        long s = 0;
        for (int i = 0; i < n; i++) {
            s += farbabstand(gesucht.positionen[i], bild.positionen[i]);
        }
        return n == 0 ? -1 : (int) teilen(s, n);
    }

    public static int textur(Merkmale gesucht, Merkmale bild) {
        int[] a = gesucht.textur;
        int[] b = bild.textur;
        if (a == null || b == null) {
            return -1;
        }
        long s = unterschied(a, b, Merkmale.GROBHEIT) + unterschied(a, b, Merkmale.KONTRAST)
                + unterschied(a, b, Merkmale.GERICHTET) + unterschied(a, b, Merkmale.KANTEN);
        // Richtung: 90 Grad Unterschied = 100, gewogen mit der kleineren Gerichtetheit
        long d = Math.abs((long) a[Merkmale.RICHTUNG] - b[Merkmale.RICHTUNG]);
        d = Math.min(d, 180L * Merkmale.EINHEIT - d);
        long g = Math.min(Merkmale.GANZ, Math.min(a[Merkmale.GERICHTET], b[Merkmale.GERICHTET]));
        s += teilen(d * g, 90L * Merkmale.EINHEIT);
        return (int) Math.min(Merkmale.GANZ, teilen(s, Merkmale.TEXTURWERTE));
    }

    private static long unterschied(int[] a, int[] b, int i) {
        return Math.min(Merkmale.GANZ, Math.abs((long) a[i] - b[i]));
    }

    /**
     * Gewogenes Mittel wie SI_FeatureList.SI_Score: Merkmale ohne Wert (-1) oder
     * ohne Gewicht zaehlen nicht.
     *
     * @param scores   Farbe, Histogramm, Position, Textur
     * @param gewichte dazu, ab 0 (null = alle gleich)
     * @return 0 bis 1000000 oder -1, wenn nichts zaehlt
     */
    public static int zusammen(int[] scores, double[] gewichte) {
        double s = 0;
        double g = 0;
        for (int i = 0; i < scores.length; i++) {
            double w = gewichte == null ? 1.0 : gewichte[i];
            if (scores[i] >= 0 && w > 0) {
                s += w * scores[i];
                g += w;
            }
        }
        return g > 0 ? (int) Math.floor(s / g + 0.5) : -1;
    }

    /** Alle vier Werte: Farbe, Histogramm, Position, Textur. */
    public static int[] alle(Merkmale gesucht, Merkmale bild) {
        return new int[] {farbe(gesucht, bild), histogramm(gesucht, bild), positionen(gesucht, bild),
            textur(gesucht, bild)};
    }

    /**
     * Fuer PL/SQL: zwei Merkmale in Textform, vier Werte mit Semikolon
     * dazwischen (Farbe;Histogramm;Position;Textur), leer = nicht vergleichbar.
     */
    public static String text(String gesucht, String bild) throws Bearbeitungsfehler {
        int[] s = alle(Merkmale.lesen(gesucht), Merkmale.lesen(bild));
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < s.length; i++) {
            b.append(i > 0 ? ";" : "").append(s[i] < 0 ? "" : Merkmale.zahl(s[i]));
        }
        return b.toString();
    }

    // -------------------------------------------------------------- Hilfen

    /** Mengen, bei mehr als 100 Prozent auf 100 Prozent verkleinert (Summe dann genau 100). */
    private static long[] hoechstensGanz(int[] anteile) {
        long[] m = new long[anteile.length];
        long s = 0;
        for (int i = 0; i < m.length; i++) {
            m[i] = anteile[i];
            s += m[i];
        }
        if (s > Merkmale.GANZ) {
            long rest = Merkmale.GANZ;
            long bisher = 0;
            long vergeben = 0;
            for (int i = 0; i < m.length; i++) {
                bisher += anteile[i];
                long bis = bisher * Merkmale.GANZ / s;
                m[i] = bis - vergeben;
                vergeben = bis;
                rest -= m[i];
            }
            m[m.length - 1] += rest;
        }
        return m;
    }

    private static long summe(long[] m) {
        long s = 0;
        for (long x : m) {
            s += x;
        }
        return s;
    }

    /** Kaufmaennisch gerundet, beide ab 0. */
    private static long teilen(long a, long b) {
        return a / b + (a % b * 2 >= b ? 1 : 0);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/merkmal/Aehnlichkeit: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/merkmal/Stichprobe  (nutzt Rasterbild)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/merkmal/Stichprobe" AS
package com.dan.ordx.merkmal;

import com.dan.ordx.bearbeitung.Rasterbild;

/**
 * Das Bild, an dem die Merkmale gemessen werden: hoechstens 100 Pixel lange
 * Kante, jeder Punkt das Mittel seiner Flaeche im Original (kleinere Bilder
 * bleiben, wie sie sind). So hat dasselbe Bild in anderer Groesse fast
 * dieselben Merkmale, und die Rechnung dauert bei jedem Bild gleich lang.
 *
 * Gemittelt wird genau (Flaechenanteile als ganze Zahlen), gewichtet mit dem
 * Alphawert: Durchsichtiges zaehlt nicht. Ist alles durchsichtig, gilt das
 * Bild ohne Alphakanal.
 */
final class Stichprobe {

    /** Laengste Kante (SQL/MM nennt nur "n samples"). */
    static final int KANTE = 100;

    final int breite;
    final int hoehe;
    /** Farbe je Punkt, 0xRRGGBB. */
    final int[] rgb;
    /** Deckung je Punkt, 0 (zaehlt nicht) bis 255. */
    final int[] deckung;
    /** Mittlere Farbe ueber das ganze Bild. */
    final int mittel;

    Stichprobe(Rasterbild r) {
        int w = r.breite();
        int h = r.hoehe();
        int m = Math.max(w, h);
        breite = m <= KANTE ? w : Math.max(1, (int) ((2L * w * KANTE + m) / (2L * m)));
        hoehe = m <= KANTE ? h : Math.max(1, (int) ((2L * h * KANTE + m) / (2L * m)));
        int n = breite * hoehe;
        long[][] s = summen(r, false);
        long alles = 0;
        for (int i = 0; i < n; i++) {
            alles += s[0][i];
        }
        if (alles == 0) {
            s = summen(r, true);
            alles = 0;
            for (int i = 0; i < n; i++) {
                alles += s[0][i];
            }
        }
        rgb = new int[n];
        deckung = new int[n];
        long flaeche = m <= KANTE ? 1 : (long) w * h;
        // drei Farbsummen ueber das ganze Bild; durch flaeche gekuerzt, damit nichts ueberlaeuft
        double[] g = new double[3];
        for (int i = 0; i < n; i++) {
            long a = s[0][i];
            if (a > 0) {
                int f = 0;
                for (int k = 1; k <= 3; k++) {
                    f = f << 8 | (int) ((2 * s[k][i] + a) / (2 * a));
                    g[k - 1] += (double) s[k][i];
                }
                rgb[i] = f;
                deckung[i] = (int) ((2 * a + flaeche) / (2 * flaeche));
            }
        }
        int f = 0;
        for (int k = 0; k < 3; k++) {
            f = f << 8 | (int) Math.min(255, Math.floor(g[k] / (double) alles + 0.5));
        }
        mittel = f;
    }

    /** Je Punkt die Summen von Alpha, Alpha * R, Alpha * G, Alpha * B ueber seine Flaeche. */
    private long[][] summen(Rasterbild r, boolean ohneAlpha) {
        int w = r.breite();
        int h = r.hoehe();
        int[] px = r.argb();
        long[][] s = new long[4][breite * hoehe];
        boolean gleich = w == breite && h == hoehe;
        long[][] z = new long[4][breite];
        for (int y = 0; y < h; y++) {
            for (int k = 0; k < 4; k++) {
                java.util.Arrays.fill(z[k], 0L);
            }
            int zeile = y * w;
            if (gleich) {
                for (int x = 0; x < w; x++) {
                    punkt(z, x, px[zeile + x], 1, ohneAlpha);
                }
                for (int k = 0; k < 4; k++) {
                    System.arraycopy(z[k], 0, s[k], y * breite, breite);
                }
                continue;
            }
            // Original-Pixel x deckt [x * breite, (x + 1) * breite), Punkt t deckt [t * w, (t + 1) * w)
            int t = 0;
            long ende = w;
            long von = 0;
            for (int x = 0; x < w; x++) {
                long bis = von + breite;
                if (bis <= ende) {
                    punkt(z, t, px[zeile + x], breite, ohneAlpha);
                } else {
                    int links = (int) (ende - von);
                    if (links > 0) {
                        punkt(z, t, px[zeile + x], links, ohneAlpha);
                    }
                    t++;
                    ende += w;
                    punkt(z, t, px[zeile + x], breite - links, ohneAlpha);
                }
                von = bis;
            }
            long oben = (long) y * hoehe;
            long unten = oben + hoehe;
            int zy = (int) (oben / h);
            while (oben < unten) {
                long grenze = Math.min(unten, (long) (zy + 1) * h);
                long anteil = grenze - oben;
                int o = zy * breite;
                for (int k = 0; k < 4; k++) {
                    long[] sk = s[k];
                    long[] zk = z[k];
                    for (int x = 0; x < breite; x++) {
                        sk[o + x] += anteil * zk[x];
                    }
                }
                oben = grenze;
                zy++;
            }
        }
        return s;
    }

    private static void punkt(long[][] z, int t, int p, int anteil, boolean ohneAlpha) {
        long a = (long) (ohneAlpha ? 255 : p >>> 24) * anteil;
        if (a != 0) {
            z[0][t] += a;
            z[1][t] += a * (p >> 16 & 0xFF);
            z[2][t] += a * (p >> 8 & 0xFF);
            z[3][t] += a * (p & 0xFF);
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/merkmal/Stichprobe: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Metadatenfehler
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Metadatenfehler" AS
package com.dan.ordx.metadaten;

/** Ein Metadaten-Block ist kaputt; der Text wird zum Befund ORDX-0210 (oder 0802 beim Schreiben). */
final class Metadatenfehler extends Exception {

    private static final long serialVersionUID = 1L;

    Metadatenfehler(String text) {
        super(text);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Metadatenfehler: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Xmltext
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Xmltext" AS
package com.dan.ordx.metadaten;

/**
 * Text fuer die Metadaten-Dokumente: maskiert und ohne Zeichen, die XML 1.0
 * nicht erlaubt - die werden wie bei Oracle zum Leerzeichen (Schema iptc:
 * "Illegal XML characters are replaced with the space character").
 */
final class Xmltext {

    private Xmltext() {
    }

    static void anhaengen(StringBuilder sb, String s, boolean attribut) {
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '&') {
                sb.append("&amp;");
            } else if (c == '<') {
                sb.append("&lt;");
            } else if (c == '>') {
                sb.append("&gt;");
            } else if (c == '"' && attribut) {
                sb.append("&quot;");
            } else if (c == '\r') {
                sb.append("&#13;");
            } else if ((c == '\n' || c == '\t') && attribut) {
                sb.append("&#").append((int) c).append(';');
            } else if (c == '\n' || c == '\t') {
                sb.append(c);
            } else if (c < 0x20 || c == 0xFFFE || c == 0xFFFF) {
                sb.append(' ');
            } else if (Character.isHighSurrogate(c)) {
                if (i + 1 < s.length() && Character.isLowSurrogate(s.charAt(i + 1))) {
                    sb.append(c).append(s.charAt(++i));
                } else {
                    sb.append(' ');
                }
            } else if (Character.isLowSurrogate(c)) {
                sb.append(' ');
            } else {
                sb.append(c);
            }
        }
    }

    /** Element mit Text; nichts bei null. */
    static void element(StringBuilder sb, String einzug, String name, String tag, String wert) {
        if (wert == null) {
            return;
        }
        sb.append(einzug).append('<').append(name);
        if (tag != null) {
            sb.append(" tag=\"").append(tag).append('"');
        }
        sb.append('>');
        anhaengen(sb, wert, false);
        sb.append("</").append(name).append(">\n");
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Xmltext: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Xmp  (nutzt Version, Metadatenfehler, Xmltext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Xmp" AS
package com.dan.ordx.metadaten;

import com.dan.ordx.Version;
import java.io.StringReader;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.Charset;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.Map;
import javax.xml.parsers.SAXParserFactory;
import org.xml.sax.Attributes;
import org.xml.sax.EntityResolver;
import org.xml.sax.InputSource;
import org.xml.sax.SAXParseException;
import org.xml.sax.XMLReader;
import org.xml.sax.helpers.DefaultHandler;

/**
 * XMP (ab 0.7.0): Pakete lesen und schreiben.
 *
 * Lesen: Die Kodierung bestimmt ORDX selbst (BOM, sonst die Lage der Nullbyte
 * vor dem ersten Zeichen, sonst UTF-8), danach liest SAX den Text - der Parser
 * der OJVM sieht also immer Zeichen. Ins Dokument nach Oracles Schema xmp kommt
 * das erste rdf:RDF mit allem darin, mit allen Namensraeumen, die dort gelten;
 * Kommentare und Verarbeitungsanweisungen darin fallen weg. DOCTYPE und
 * Entitaeten von aussen gibt es nicht.
 *
 * Schreiben: ein Paket mit xpacket-Rahmen und x:xmpmeta, ohne Polster, in
 * UTF-8, UTF-16 (= UTF-16BE) oder UTF-16LE wie bei Oracle.
 */
final class Xmp {

    static final String NS = "http://xmlns.oracle.com/ord/meta/xmp";
    static final String RDF = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";

    /** Groesstes XMP-Paket in JPEG (APP1, Oracle: unter 65502 Byte). */
    static final int JPEG_GRENZE = 65501;

    private Xmp() {
    }

    // ------------------------------------------------------------- Kodierung

    /** Text eines Pakets; ein BOM am Anfang faellt weg. */
    static String dekodieren(byte[] b) throws Metadatenfehler {
        int n = b.length;
        Charset cs;
        int off = 0;
        if (n >= 4 && b[0] == 0 && b[1] == 0 && (b[2] & 0xFF) == 0xFE && (b[3] & 0xFF) == 0xFF) {
            cs = Charset.forName("UTF-32BE");
            off = 4;
        } else if (n >= 4 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE && b[2] == 0 && b[3] == 0) {
            cs = Charset.forName("UTF-32LE");
            off = 4;
        } else if (n >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            cs = StandardCharsets.UTF_8;
            off = 3;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF) {
            cs = StandardCharsets.UTF_16BE;
            off = 2;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE) {
            cs = StandardCharsets.UTF_16LE;
            off = 2;
        } else if (n >= 4 && b[0] == 0 && b[1] == 0 && b[2] == 0 && b[3] != 0) {
            cs = Charset.forName("UTF-32BE");
        } else if (n >= 4 && b[0] != 0 && b[1] == 0 && b[2] == 0 && b[3] == 0) {
            cs = Charset.forName("UTF-32LE");
        } else if (n >= 2 && b[0] == 0 && b[1] != 0) {
            cs = StandardCharsets.UTF_16BE;
        } else if (n >= 2 && b[0] != 0 && b[1] == 0) {
            cs = StandardCharsets.UTF_16LE;
        } else {
            cs = StandardCharsets.UTF_8;
        }
        try {
            String s = cs.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(b, off, n - off)).toString();
            while (s.length() > 0 && s.charAt(0) == '\uFEFF') {
                s = s.substring(1);
            }
            int e = s.length();
            while (e > 0 && s.charAt(e - 1) == 0) {
                e--;
            }
            return s.substring(0, e);
        } catch (CharacterCodingException e) {
            throw new Metadatenfehler("XMP ist kein gueltiges " + cs.name());
        }
    }

    /** Zeichensatz zum Schreiben; null, wenn es die Kodierung nicht gibt. */
    static Charset kodierung(String k) {
        String u = k == null ? "UTF-8" : k.trim().toUpperCase(java.util.Locale.ROOT);
        if (u.isEmpty() || u.equals("UTF-8") || u.equals("UTF8")) {
            return StandardCharsets.UTF_8;
        }
        if (u.equals("UTF-16") || u.equals("UTF-16BE")) {
            return StandardCharsets.UTF_16BE;
        }
        if (u.equals("UTF-16LE")) {
            return StandardCharsets.UTF_16LE;
        }
        return null;
    }

    /** Ein vollstaendiges Paket um rdf:RDF (Text des Elements mit seinen Namensraeumen). */
    static byte[] paket(String rdf, Charset cs) {
        String t = "<?xpacket begin=\"\uFEFF\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>\n"
                   + "<x:xmpmeta xmlns:x=\"adobe:ns:meta/\" x:xmptk=\"ORDX " + Version.ENGINE + "\">\n"
                   + rdf + "\n</x:xmpmeta>\n<?xpacket end=\"w\"?>";
        return t.getBytes(cs);
    }

    /** Dasselbe Paket in UTF-8 (fuer GIF, das nur UTF-8 traegt). */
    static byte[] alsUtf8(byte[] paket) throws Metadatenfehler {
        return dekodieren(paket).getBytes(StandardCharsets.UTF_8);
    }

    // ------------------------------------------------------------- Lesen

    /** Dokument nach Oracles Schema xmp aus einem Paket. */
    static String dokument(byte[] paket) throws Metadatenfehler {
        String rdf = ausschnitt(dekodieren(paket), false);
        return "<xmpMetadata xmlns=\"" + NS + "\">\n" + rdf + "\n</xmpMetadata>\n";
    }

    /**
     * rdf:RDF aus einem Dokument xmpMetadata (fuer putMetadata): Die Wurzel muss
     * xmpMetadata im Namensraum von Oracles Schema sein, ihr einziges Element
     * rdf:RDF.
     */
    static String rdfAusDokument(String xml) throws Metadatenfehler {
        return ausschnitt(xml, true);
    }

    private static String ausschnitt(String text, boolean dokument) throws Metadatenfehler {
        Ausschnitt h = new Ausschnitt(dokument);
        try {
            SAXParserFactory f = SAXParserFactory.newInstance();
            f.setNamespaceAware(true);
            merkmal(f, "http://xml.org/sax/features/namespace-prefixes", true);
            merkmal(f, "http://apache.org/xml/features/disallow-doctype-decl", true);
            merkmal(f, "http://xml.org/sax/features/external-general-entities", false);
            merkmal(f, "http://xml.org/sax/features/external-parameter-entities", false);
            XMLReader r = f.newSAXParser().getXMLReader();
            r.setContentHandler(h);
            r.setEntityResolver(h);
            r.setErrorHandler(h);
            r.parse(new InputSource(new StringReader(text)));
        } catch (SAXParseException e) {
            throw new Metadatenfehler("XMP nicht wohlgeformt (Zeile " + e.getLineNumber() + ", Spalte "
                                      + e.getColumnNumber() + "): " + e.getMessage());
        } catch (Exception e) {
            if (e.getCause() instanceof Metadatenfehler) {
                throw (Metadatenfehler) e.getCause();
            }
            throw new Metadatenfehler("XMP nicht lesbar: " + e);
        }
        if (h.fehler != null) {
            throw new Metadatenfehler(h.fehler);
        }
        if (h.ergebnis == null) {
            throw new Metadatenfehler(dokument ? "xmpMetadata ohne rdf:RDF" : "XMP ohne rdf:RDF");
        }
        return h.ergebnis;
    }

    private static void merkmal(SAXParserFactory f, String name, boolean wert) {
        try {
            f.setFeature(name, wert);
        } catch (Exception e) {
            // der Parser kennt das Merkmal nicht - der EntityResolver sichert trotzdem ab
        }
    }

    /** Schreibt das erste rdf:RDF samt Inhalt als Text (benannte Klasse, README Regel 4). */
    static final class Ausschnitt extends DefaultHandler implements EntityResolver {
        private final boolean dokument;
        private final Deque<Map<String, String>> stapel = new ArrayDeque<Map<String, String>>();
        private Map<String, String> neu = new LinkedHashMap<String, String>();
        private StringBuilder aus;
        private int tiefe;
        private int ebene;
        String ergebnis;
        String fehler;

        Ausschnitt(boolean dokument) {
            this.dokument = dokument;
            stapel.push(new HashMap<String, String>());
        }

        public InputSource resolveEntity(String publicId, String systemId) {
            return new InputSource(new StringReader(""));
        }

        public void startPrefixMapping(String prefix, String uri) {
            neu.put(prefix == null ? "" : prefix, uri == null ? "" : uri);
        }

        public void startElement(String uri, String local, String qName, Attributes atts) {
            Map<String, String> gilt = new HashMap<String, String>(stapel.peek());
            gilt.putAll(neu);
            stapel.push(gilt);
            ebene++;
            if (dokument && ebene == 1 && !(NS.equals(uri) && "xmpMetadata".equals(local))) {
                fehler = fehler != null ? fehler : "Wurzel ist " + name(uri, local) + " statt xmpMetadata im Namensraum "
                                                   + NS;
            }
            if (dokument && ebene == 2 && aus == null && ergebnis == null
                && !(RDF.equals(uri) && "RDF".equals(local))) {
                fehler = fehler != null ? fehler : "in xmpMetadata steht " + name(uri, local) + " statt rdf:RDF";
            }
            if (dokument && ebene == 2 && ergebnis != null) {
                fehler = fehler != null ? fehler : "xmpMetadata enthaelt mehr als ein Element";
            }
            if (aus == null && ergebnis == null && RDF.equals(uri) && "RDF".equals(local)
                && (!dokument || ebene == 2)) {
                aus = new StringBuilder(4096);
                tiefe = 0;
                beginn(uri, local, qName, atts, gilt, true);
            } else if (aus != null) {
                tiefe++;
                beginn(uri, local, qName, atts, gilt, false);
            }
            neu = new LinkedHashMap<String, String>();
        }

        private void beginn(String uri, String local, String qName, Attributes atts, Map<String, String> gilt,
                            boolean wurzel) {
            aus.append('<').append(qn(uri, local, qName, gilt));
            Map<String, String> dekl = wurzel ? new java.util.TreeMap<String, String>(gilt) : neu;
            if (wurzel && dokument && NS.equals(dekl.get(""))) {
                // der Standard-Namensraum von xmpMetadata gilt im Paket nicht mehr
                dekl.remove("");
            } else if (wurzel && !gilt.containsKey("")) {
                // im Dokument xmpMetadata gilt sonst dessen Standard-Namensraum
                aus.append(" xmlns=\"\"");
            }
            for (Map.Entry<String, String> d : dekl.entrySet()) {
                aus.append(d.getKey().isEmpty() ? " xmlns" : " xmlns:" + d.getKey()).append("=\"");
                Xmltext.anhaengen(aus, d.getValue(), true);
                aus.append('"');
            }
            for (int i = 0; i < atts.getLength(); i++) {
                String q = atts.getQName(i);
                if (q != null && (q.equals("xmlns") || q.startsWith("xmlns:"))) {
                    continue;
                }
                aus.append(' ').append(qn(atts.getURI(i), atts.getLocalName(i), q, gilt)).append("=\"");
                Xmltext.anhaengen(aus, atts.getValue(i), true);
                aus.append('"');
            }
            aus.append('>');
        }

        public void characters(char[] ch, int start, int length) {
            if (aus != null) {
                Xmltext.anhaengen(aus, new String(ch, start, length), false);
            }
        }

        public void ignorableWhitespace(char[] ch, int start, int length) {
            characters(ch, start, length);
        }

        public void endElement(String uri, String local, String qName) {
            Map<String, String> gilt = stapel.pop();
            ebene--;
            if (aus != null) {
                aus.append("</").append(qn(uri, local, qName, gilt)).append('>');
                if (tiefe == 0) {
                    ergebnis = aus.toString();
                    aus = null;
                } else {
                    tiefe--;
                }
            }
        }

        /** qName vom Parser, sonst aus dem Praefix, das fuer uri gilt. */
        private static String qn(String uri, String local, String qName, Map<String, String> gilt) {
            if (qName != null && !qName.isEmpty()) {
                return qName;
            }
            if (uri == null || uri.isEmpty()) {
                return local;
            }
            for (Map.Entry<String, String> e : gilt.entrySet()) {
                if (uri.equals(e.getValue())) {
                    return e.getKey().isEmpty() ? local : e.getKey() + ":" + local;
                }
            }
            return local;
        }

        private static String name(String uri, String local) {
            return uri == null || uri.isEmpty() ? local : "{" + uri + "}" + local;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Xmp: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/Quelle
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/Quelle" AS
package com.dan.ordx.quelle;

import java.io.IOException;

/**
 * Wahlfreier, nur lesender Zugriff auf einen Medieninhalt.
 *
 * Umsetzungen: ByteQuelle (Speicher), DateiQuelle (Datei),
 * PufferQuelle (Blockpuffer vor einer langsamen Quelle, z. B. einem LOB).
 * Positionen zaehlen ab 0.
 *
 * Abstrakte Klasse statt Interface mit Default-Methode: Default-Methoden
 * versteht der Quellparser der OJVM nicht (ORA-29536, Rauchtest Stufe 3a).
 */
public abstract class Quelle {

    /** Laenge des Inhalts in Byte. */
    public abstract long laenge() throws IOException;

    /**
     * Liest bis zu len Byte ab pos nach ziel[off...].
     *
     * @return Anzahl gelesener Byte; 0 nur, wenn pos am oder hinter dem Ende liegt
     */
    public abstract int lesen(long pos, byte[] ziel, int off, int len) throws IOException;

    /** Liest genau len Byte ab pos oder weniger, wenn das Ende vorher erreicht ist. */
    public byte[] bytes(long pos, int len) throws IOException {
        long rest = Math.max(0, laenge() - pos);
        int n = (int) Math.min(len, rest);
        byte[] b = new byte[n];
        int gelesen = 0;
        while (gelesen < n) {
            int r = lesen(pos + gelesen, b, gelesen, n - gelesen);
            if (r <= 0) {
                break;
            }
            gelesen += r;
        }
        if (gelesen < n) {
            byte[] k = new byte[gelesen];
            System.arraycopy(b, 0, k, 0, gelesen);
            return k;
        }
        return b;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/Quelle: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/db/LobQuelle  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/db/LobQuelle" AS
package com.dan.ordx.db;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BFILE;
import oracle.sql.BLOB;

/**
 * Quelle ueber einem BLOB oder BFILE der Datenbank (nur in der OJVM).
 *
 * Liest ueber getBytes (Positionen ab 1). Davor gehoert immer eine
 * PufferQuelle, damit jeder LOB-Zugriff einen ganzen Block holt.
 * Ein BFILE muss vor dem Lesen geoeffnet sein (siehe OrdxDb).
 */
final class LobQuelle extends Quelle {

    private final BLOB blob;
    private final BFILE bfile;
    private final long laenge;

    LobQuelle(BLOB blob) throws IOException {
        this.blob = blob;
        this.bfile = null;
        try {
            this.laenge = blob.length();
        } catch (SQLException e) {
            throw new IOException("BLOB-Laenge: " + e.getMessage(), e);
        }
    }

    LobQuelle(BFILE bfile) throws IOException {
        this.blob = null;
        this.bfile = bfile;
        try {
            this.laenge = bfile.length();
        } catch (SQLException e) {
            throw new IOException("BFILE-Laenge: " + e.getMessage(), e);
        }
    }

    public long laenge() {
        return laenge;
    }

    public int lesen(long pos, byte[] ziel, int off, int len) throws IOException {
        if (pos >= laenge || len <= 0) {
            return 0;
        }
        int n = (int) Math.min(len, laenge - pos);
        byte[] b;
        try {
            b = blob != null ? blob.getBytes(pos + 1, n) : bfile.getBytes(pos + 1, n);
        } catch (SQLException e) {
            throw new IOException("LOB lesen ab Byte " + pos + ": " + e.getMessage(), e);
        }
        if (b == null) {
            return 0;
        }
        System.arraycopy(b, 0, ziel, off, b.length);
        return b.length;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/db/LobQuelle: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/PdfDatei  (nutzt Quelle, PdfParser)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/PdfDatei" AS
package com.dan.ordx.dokument;

import com.dan.ordx.quelle.Quelle;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * Zugriff auf die Objekte einer PDF-Datei: Querverweise (Tabelle und Strom,
 * auch hybrid), Kette der Fassungen ueber /Prev, Objektstroeme, Filter
 * (FlateDecode mit Praediktoren, ASCIIHex, ASCII85, RunLength) und - wenn die
 * Querverweise fehlen oder nicht stimmen - Wiederherstellung durch Suche nach
 * "n g obj" in der ganzen Datei.
 *
 * Ab 0.4.1 oeffentlich und um das ergaenzt, was ORD_Studio fuer seinen PDF-
 * Renderer braucht (Stufe C3; bis C2 eine Kopie im Studio): Art der
 * Querverweise, Stromdaten bis zu einem Bildfilter, Objektnummern und Lage.
 * Dazu merkt sie sich die Lage der Querverweis-Abschnitte fuer den Beobachter
 * (PdfStruktur).
 */
public final class PdfDatei {

    /** Hoechstens so viele Byte werden fuer ein Objekt gelesen (ohne Stromdaten). */
    private static final int MAX_OBJEKT = 4 * 1024 * 1024;
    /** Hoechstens so viele Byte hat ein dekodierter Strom, den ORDX liest (Querverweise, Objektstroeme, XMP). */
    static final int MAX_STROM = 64 * 1024 * 1024;
    private static final Pattern OBJ = Pattern.compile("(\\d{1,10})\\s+(\\d{1,5})\\s+obj\\b");

    /** Eintrag der Querverweise: Typ 0 frei, 1 an Stelle, 2 im Objektstrom. */
    static final class Eintrag {
        final int typ;
        final long feld2;
        final long feld3;

        Eintrag(int typ, long feld2, long feld3) {
            this.typ = typ;
            this.feld2 = feld2;
            this.feld3 = feld3;
        }
    }

    final Quelle q;
    final long n;
    final Map<Integer, Eintrag> eintraege = new HashMap<Integer, Eintrag>();
    /** Trailer-Verzeichnis der neuesten Fassung (oder aus der Wiederherstellung). */
    public Map<String, Object> trailer;
    /** Zahl der Querverweis-Abschnitte ueber /Prev. */
    public int fassungen;
    /** Objekte selbst gesucht, weil die Querverweise fehlen oder nicht stimmen. */
    public boolean wiederhergestellt;
    /** Warum die Querverweise nicht taugen; null = sie taugen. */
    public String problem;
    /** Querverweise als Tabelle gelesen (fuer ORD_Studio). */
    public boolean mitTabelle;
    /** Querverweise als Strom gelesen, auch hybrid (fuer ORD_Studio). */
    public boolean mitStrom;
    /** Querverweis-Abschnitte fuer den Beobachter: {Anfang, Ende oder -1, Art 0 Tabelle / 1 Strom, Fassung}. */
    final List<long[]> abschnitte = new ArrayList<long[]>();
    /** Aeltere Fassungen von Objekten (ersetzt durch eine neuere): {Nummer, Stelle}, fuer den Beobachter. */
    final List<long[]> ersetzt = new ArrayList<long[]>();
    private final Map<Integer, Object> cache = new HashMap<Integer, Object>();
    private final Map<Integer, Object[]> objektstroeme = new HashMap<Integer, Object[]>();
    private final Set<Integer> inArbeit = new HashSet<Integer>();

    public PdfDatei(Quelle q) throws IOException {
        this.q = q;
        this.n = q.laenge();
    }

    // ------------------------------------------------------------- Lesen

    /** Parser ueber einen Ausschnitt ab pos; waechst, bis das Objekt hineinpasst. */
    Object[] indirektAn(long pos) throws IOException {
        int laenge = 4096;
        while (true) {
            int len = (int) Math.min(laenge, n - pos);
            if (len <= 0) {
                throw new IllegalArgumentException("Stelle " + pos + " liegt hinter dem Dateiende");
            }
            PdfParser p = new PdfParser(q.bytes(pos, len), pos, pos + len >= n);
            try {
                return p.indirekt();
            } catch (PdfParser.Ende e) {
                if (pos + len >= n || laenge >= MAX_OBJEKT) {
                    throw new IllegalArgumentException("Objekt an Stelle " + pos + " endet nicht");
                }
                laenge *= 4;
            }
        }
    }

    /** Einzelnes Element ab pos (z. B. trailer-Verzeichnis). */
    Object elementAn(long pos, boolean wert) throws IOException {
        int laenge = 4096;
        while (true) {
            int len = (int) Math.min(laenge, n - pos);
            if (len <= 0) {
                throw new IllegalArgumentException("Stelle " + pos + " liegt hinter dem Dateiende");
            }
            PdfParser p = new PdfParser(q.bytes(pos, len), pos, pos + len >= n);
            try {
                return wert ? p.wert() : p.element();
            } catch (PdfParser.Ende e) {
                if (pos + len >= n || laenge >= MAX_OBJEKT) {
                    throw new IllegalArgumentException("Element an Stelle " + pos + " endet nicht");
                }
                laenge *= 4;
            }
        }
    }

    /** Folgt einem Verweis; andere Werte unveraendert. NULL, wenn das Objekt fehlt. */
    public Object aufloesen(Object o) throws IOException {
        int tiefe = 0;
        while (o instanceof PdfParser.Ref && tiefe++ < 32) {
            o = objekt(((PdfParser.Ref) o).nr);
        }
        return o;
    }

    public Map<String, Object> verzeichnis(Object o) throws IOException {
        Object a = aufloesen(o);
        if (a instanceof PdfParser.Strom) {
            return ((PdfParser.Strom) a).dict;
        }
        return a instanceof Map ? (Map<String, Object>) a : null;
    }

    public static String name(Object o) {
        return o instanceof PdfParser.Name ? ((PdfParser.Name) o).wert : null;
    }

    public long zahl(Object o, long sonst) throws IOException {
        Object a = aufloesen(o);
        return a instanceof Long ? (Long) a : a instanceof Double ? (long) (double) (Double) a : sonst;
    }

    /** Objekt nr (aus Querverweisen oder Wiederherstellung); NULL, wenn es fehlt. */
    public Object objekt(int nr) throws IOException {
        if (cache.containsKey(nr)) {
            return cache.get(nr);
        }
        Eintrag e = eintraege.get(nr);
        Object w = PdfParser.NULL;
        if (e != null && e.typ != 0 && inArbeit.add(nr)) {
            try {
                if (e.typ == 1) {
                    Object[] io = indirektAn(e.feld2);
                    if (((PdfParser.Ref) io[0]).nr != nr) {
                        throw new IllegalArgumentException("Querverweis fuer Objekt " + nr + " zeigt auf Objekt "
                                                           + ((PdfParser.Ref) io[0]).nr);
                    }
                    w = io[1];
                } else {
                    w = ausObjektstrom((int) e.feld2, (int) e.feld3, nr);
                }
            } finally {
                inArbeit.remove(nr);
            }
        }
        cache.put(nr, w);
        return w;
    }

    private Object ausObjektstrom(int strom, int index, int nr) throws IOException {
        Object[] s = objektstroeme.get(strom);
        if (s == null) {
            Object o = objekt(strom);
            if (!(o instanceof PdfParser.Strom)) {
                throw new IllegalArgumentException("Objektstrom " + strom + " fehlt");
            }
            PdfParser.Strom st = (PdfParser.Strom) o;
            byte[] d = daten(st);
            long anzahl = zahl(st.dict.get("N"), 0);
            long erstes = zahl(st.dict.get("First"), 0);
            if (anzahl < 0 || anzahl > d.length / 2 || erstes < 0 || erstes > d.length) {
                throw new IllegalArgumentException("Objektstrom " + strom + ": /N " + anzahl + " oder /First "
                    + erstes + " passt nicht zu " + d.length + " Byte");
            }
            PdfParser p = new PdfParser(d, 0, true);
            long[] nummern = new long[(int) anzahl];
            long[] lagen = new long[(int) anzahl];
            try {
                for (int i = 0; i < anzahl; i++) {
                    nummern[i] = (Long) p.wert();
                    lagen[i] = (Long) p.wert();
                }
            } catch (PdfParser.Ende e) {
                throw new IllegalArgumentException("Objektstrom " + strom + " endet vor seinem Verzeichnis");
            }
            s = new Object[] {d, nummern, lagen, erstes};
            objektstroeme.put(strom, s);
        }
        byte[] d = (byte[]) s[0];
        long[] nummern = (long[]) s[1];
        long[] lagen = (long[]) s[2];
        long erstes = (Long) s[3];
        int i = index >= 0 && index < nummern.length && nummern[index] == nr ? index : -1;
        for (int k = 0; i < 0 && k < nummern.length; k++) {
            if (nummern[k] == nr) {
                i = k;
            }
        }
        if (i < 0) {
            throw new IllegalArgumentException("Objekt " + nr + " fehlt im Objektstrom " + strom);
        }
        long lage = erstes + lagen[i];
        if (lagen[i] < 0 || lage >= d.length) {
            throw new IllegalArgumentException("Objekt " + nr + " liegt hinter dem Ende von Objektstrom " + strom);
        }
        PdfParser p = new PdfParser(d, 0, true);
        p.pos = (int) lage;
        try {
            return p.wert();
        } catch (PdfParser.Ende e) {
            throw new IllegalArgumentException("Objekt " + nr + " in Objektstrom " + strom + " endet nicht");
        }
    }

    // ------------------------------------------------------------ Stroeme

    /** Laenge der Stromdaten: /Length, sonst bis "endstream". */
    public long stromLaenge(PdfParser.Strom s) throws IOException {
        long len = zahl(s.dict.get("Length"), -1);
        if (len >= 0 && s.start + len <= n) {
            byte[] nach = q.bytes(s.start + len, (int) Math.min(20, n - s.start - len));
            String t = new String(nach, StandardCharsets.ISO_8859_1).trim();
            if (t.startsWith("endstream")) {
                return len;
            }
        }
        // /Length fehlt oder stimmt nicht: endstream suchen
        long pos = s.start;
        while (pos < n) {
            int blk = (int) Math.min(1 << 16, n - pos);
            String t = new String(q.bytes(pos, blk), StandardCharsets.ISO_8859_1);
            int i = t.indexOf("endstream");
            if (i >= 0) {
                long ende = pos + i;
                byte[] vor = q.bytes(Math.max(s.start, ende - 2), (int) Math.min(2, ende - s.start));
                int abzug = vor.length == 2 && vor[0] == '\r' && vor[1] == '\n' ? 2
                    : vor.length >= 1 && (vor[vor.length - 1] == '\n' || vor[vor.length - 1] == '\r') ? 1 : 0;
                return ende - abzug - s.start;
            }
            if (blk < 1 << 16) {
                break;
            }
            pos += blk - 16;
        }
        throw new IllegalArgumentException("Strom an Stelle " + s.start + " endet nicht (endstream fehlt)");
    }

    /** Dekodierte Stromdaten (Filter nacheinander). */
    public byte[] daten(PdfParser.Strom s) throws IOException {
        long len = stromLaenge(s);
        if (len > MAX_STROM) {
            throw new IllegalArgumentException("Strom zu gross (" + len + " Byte)");
        }
        byte[] d = q.bytes(s.start, (int) len);
        Object f = aufloesen(s.dict.get("Filter"));
        Object p = aufloesen(s.dict.get("DecodeParms"));
        List<Object> filter = new ArrayList<Object>();
        List<Object> parms = new ArrayList<Object>();
        if (f instanceof List) {
            filter.addAll((List<?>) f);
            if (p instanceof List) {
                parms.addAll((List<?>) p);
            }
        } else if (f instanceof PdfParser.Name) {
            filter.add(f);
            parms.add(p);
        }
        for (int i = 0; i < filter.size(); i++) {
            String name = name(aufloesen(filter.get(i)));
            Map<String, Object> pm = i < parms.size() ? verzeichnis(parms.get(i)) : null;
            d = filtern(name, d, pm);
        }
        return d;
    }

    byte[] filtern(String name, byte[] d, Map<String, Object> pm) throws IOException {
        if (name == null) {
            return d;
        }
        if (name.equals("FlateDecode") || name.equals("Fl")) {
            return praediktor(inflate(d), pm);
        }
        if (name.equals("ASCIIHexDecode") || name.equals("AHx")) {
            return asciiHex(d);
        }
        if (name.equals("ASCII85Decode") || name.equals("A85")) {
            return ascii85(d);
        }
        if (name.equals("RunLengthDecode") || name.equals("RL")) {
            return runLength(d);
        }
        throw new IllegalArgumentException("Filter " + name + " wird nicht unterstuetzt");
    }

    private static byte[] inflate(byte[] d) {
        Inflater inf = new Inflater();
        inf.setInput(d);
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length * 3);
        byte[] puffer = new byte[64 * 1024];
        try {
            while (!inf.finished()) {
                int k = inf.inflate(puffer);
                if (k == 0) {
                    if (inf.needsInput() || inf.needsDictionary()) {
                        break;
                    }
                }
                o.write(puffer, 0, k);
                if (o.size() > MAX_STROM) {
                    throw new IllegalArgumentException("Strom entpackt zu gross");
                }
            }
        } catch (DataFormatException e) {
            if (o.size() == 0) {
                throw new IllegalArgumentException("FlateDecode: " + e.getMessage());
            }
        } finally {
            inf.end();
        }
        return o.toByteArray();
    }

    /** PNG-Praediktoren (10-15) und TIFF-Praediktor 2 (8 Bit). */
    private byte[] praediktor(byte[] d, Map<String, Object> pm) throws IOException {
        long pr = pm == null ? 1 : zahl(pm.get("Predictor"), 1);
        if (pr < 2) {
            return d;
        }
        int farben = (int) (pm == null ? 1 : zahl(pm.get("Colors"), 1));
        int bits = (int) (pm == null ? 8 : zahl(pm.get("BitsPerComponent"), 8));
        int spalten = (int) (pm == null ? 1 : zahl(pm.get("Columns"), 1));
        int bpp = Math.max(1, (farben * bits + 7) / 8);
        int zeile = (spalten * farben * bits + 7) / 8;
        if (pr == 2) {
            byte[] o = d.clone();
            for (int z = 0; z + zeile <= o.length; z += zeile) {
                for (int i = bpp; i < zeile; i++) {
                    o[z + i] = (byte) (o[z + i] + o[z + i - bpp]);
                }
            }
            return o;
        }
        int zeilen = d.length / (zeile + 1);
        byte[] o = new byte[zeilen * zeile];
        byte[] vorige = new byte[zeile];
        for (int z = 0; z < zeilen; z++) {
            int typ = d[z * (zeile + 1)] & 0xFF;
            int q0 = z * (zeile + 1) + 1;
            int o0 = z * zeile;
            for (int i = 0; i < zeile; i++) {
                int x = d[q0 + i] & 0xFF;
                int a = i >= bpp ? o[o0 + i - bpp] & 0xFF : 0;
                int bb = vorige[i] & 0xFF;
                int c = i >= bpp ? vorige[i - bpp] & 0xFF : 0;
                int v;
                if (typ == 1) {
                    v = x + a;
                } else if (typ == 2) {
                    v = x + bb;
                } else if (typ == 3) {
                    v = x + (a + bb) / 2;
                } else if (typ == 4) {
                    int p = a + bb - c;
                    int pa = Math.abs(p - a);
                    int pb = Math.abs(p - bb);
                    int pc = Math.abs(p - c);
                    v = x + (pa <= pb && pa <= pc ? a : pb <= pc ? bb : c);
                } else {
                    v = x;
                }
                o[o0 + i] = (byte) v;
            }
            System.arraycopy(o, o0, vorige, 0, zeile);
        }
        return o;
    }

    private static byte[] asciiHex(byte[] d) {
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length / 2);
        int erste = -1;
        for (byte x : d) {
            if (x == '>') {
                break;
            }
            int v = PdfParser.hexwert(x);
            if (v < 0) {
                continue;
            }
            if (erste < 0) {
                erste = v;
            } else {
                o.write(erste * 16 + v);
                erste = -1;
            }
        }
        if (erste >= 0) {
            o.write(erste * 16);
        }
        return o.toByteArray();
    }

    private static byte[] ascii85(byte[] d) {
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length);
        long wert = 0;
        int anzahl = 0;
        for (int i = 0; i < d.length; i++) {
            int c = d[i] & 0xFF;
            if (c == 0x7E) {   // Ende-Marke ~> (als Zahl: die Zeichenfolge ist der Trenner im SQL-Skript)
                break;
            }
            if (PdfParser.leer(c)) {
                continue;
            }
            if (c == 'z' && anzahl == 0) {
                o.write(0);
                o.write(0);
                o.write(0);
                o.write(0);
                continue;
            }
            if (c < '!' || c > 'u') {
                continue;
            }
            wert = wert * 85 + (c - '!');
            if (++anzahl == 5) {
                for (int k = 3; k >= 0; k--) {
                    o.write((int) (wert >> (8 * k)) & 0xFF);
                }
                wert = 0;
                anzahl = 0;
            }
        }
        if (anzahl > 1) {
            for (int k = anzahl; k < 5; k++) {
                wert = wert * 85 + 84;
            }
            for (int k = 3; k > 4 - anzahl; k--) {
                o.write((int) (wert >> (8 * k)) & 0xFF);
            }
        }
        return o.toByteArray();
    }

    private static byte[] runLength(byte[] d) {
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length * 2);
        int i = 0;
        while (i < d.length) {
            int len = d[i++] & 0xFF;
            if (len == 128) {
                break;
            }
            if (len < 128) {
                for (int k = 0; k <= len && i < d.length; k++) {
                    o.write(d[i++]);
                }
            } else if (i < d.length) {
                for (int k = 0; k < 257 - len; k++) {
                    o.write(d[i]);
                }
                i++;
            }
        }
        return o.toByteArray();
    }

    // ------------------------------------------------------- Querverweise

    /**
     * Liest die Querverweise ab startxref und folgt /Prev. Gelingt das nicht,
     * bleibt problem gesetzt (der Aufrufer stellt dann wieder her).
     */
    public void querverweise() throws IOException {
        long start;
        try {
            start = startxref();
        } catch (IllegalArgumentException e) {
            problem = e.getMessage();
            return;
        }
        Set<Long> gesehen = new HashSet<Long>();
        long pos = start;
        try {
            while (pos >= 0 && gesehen.add(pos) && gesehen.size() < 1000) {
                Map<String, Object> t = abschnitt(pos);
                if (trailer == null) {
                    trailer = t;
                }
                fassungen++;
                pos = zahl(t.get("Prev"), -1);
            }
        } catch (IllegalArgumentException e) {
            problem = e.getMessage();
        }
    }

    private long startxref() throws IOException {
        int len = (int) Math.min(2048, n);
        String t = new String(q.bytes(n - len, len), StandardCharsets.ISO_8859_1);
        int i = t.lastIndexOf("startxref");
        if (i < 0) {
            throw new IllegalArgumentException("startxref fehlt");
        }
~');
  teil(q'~        Matcher m = Pattern.compile("startxref\\s+(\\d+)").matcher(t.substring(i));
        if (!m.find()) {
            throw new IllegalArgumentException("startxref ohne Zahl");
        }
        long s = Long.parseLong(m.group(1));
        if (s <= 0 || s >= n) {
            throw new IllegalArgumentException("startxref " + s + " liegt ausserhalb der Datei");
        }
        eofFehlt = t.indexOf("%%EOF", i) < 0;
        return s;
    }

    /** Nach startxref fehlt %%EOF (Hinweis). */
    public boolean eofFehlt;

    /** Ein Querverweis-Abschnitt (Tabelle oder Strom) ab pos; liefert sein trailer-Verzeichnis. */
    private Map<String, Object> abschnitt(long pos) throws IOException {
        Object erstes = elementAn(pos, false);
        if (erstes instanceof PdfParser.Wort && ((PdfParser.Wort) erstes).wert.equals("xref")) {
            mitTabelle = true;
            return tabelle(pos);
        }
        mitStrom = true;
        abschnitte.add(new long[] {pos, -1, 1, fassungen + 1});
        Object[] io = indirektAn(pos);
        if (!(io[1] instanceof PdfParser.Strom)) {
            throw new IllegalArgumentException("an startxref/Prev (" + pos + ") steht weder xref noch ein Strom");
        }
        PdfParser.Strom s = (PdfParser.Strom) io[1];
        if (!"XRef".equals(name(s.dict.get("Type")))) {
            throw new IllegalArgumentException("Strom an Stelle " + pos + " ist kein Querverweis-Strom");
        }
        strom(s);
        return s.dict;
    }

    private Map<String, Object> tabelle(long pos) throws IOException {
        int laenge = 64 * 1024;
        while (true) {
            int len = (int) Math.min(laenge, n - pos);
            PdfParser p = new PdfParser(q.bytes(pos, len), pos, pos + len >= n);
            try {
                p.element();                                    // xref
                Map<Integer, Eintrag> neu = new LinkedHashMap<Integer, Eintrag>();
                while (true) {
                    Object a = p.element();
                    if (a instanceof PdfParser.Wort && ((PdfParser.Wort) a).wert.equals("trailer")) {
                        break;
                    }
                    Object b = p.element();
                    if (!(a instanceof Long) || !(b instanceof Long)) {
                        throw new IllegalArgumentException("Querverweistabelle an Stelle " + pos + " fehlerhaft");
                    }
                    long erste = (Long) a;
                    long anzahl = (Long) b;
                    for (long i = 0; i < anzahl; i++) {
                        Object x = p.element();
                        Object g = p.element();
                        Object t = p.element();
                        if (!(x instanceof Long) || !(g instanceof Long) || !(t instanceof PdfParser.Wort)) {
                            throw new IllegalArgumentException("Eintrag " + (erste + i) + " der Querverweistabelle fehlerhaft");
                        }
                        String typ = ((PdfParser.Wort) t).wert;
                        neu.put((int) (erste + i), new Eintrag(typ.equals("n") ? 1 : 0, (Long) x, (Long) g));
                    }
                }
                Object tr = p.wert();
                if (!(tr instanceof Map)) {
                    throw new IllegalArgumentException("trailer an Stelle " + pos + " ist kein Verzeichnis");
                }
                Map<String, Object> t = (Map<String, Object>) tr;
                abschnitte.add(new long[] {pos, pos + p.pos, 0, fassungen + 1});
                uebernehmen(neu);
                long hybrid = zahl(t.get("XRefStm"), -1);
                if (hybrid > 0 && hybrid < n) {
                    mitStrom = true;
                    abschnitte.add(new long[] {hybrid, -1, 1, fassungen + 1});
                    Object[] io = indirektAn(hybrid);
                    if (io[1] instanceof PdfParser.Strom) {
                        strom((PdfParser.Strom) io[1]);
                    }
                }
                return t;
            } catch (PdfParser.Ende e) {
                if (pos + len >= n) {
                    throw new IllegalArgumentException("Querverweistabelle an Stelle " + pos + " endet nicht");
                }
                laenge *= 4;
            }
        }
    }

    /** Eintraege eines Querverweis-Stroms (/W, /Index). */
    private void strom(PdfParser.Strom s) throws IOException {
        byte[] d = daten(s);
        Object w = aufloesen(s.dict.get("W"));
        if (!(w instanceof List) || ((List<?>) w).size() < 3) {
            throw new IllegalArgumentException("Querverweis-Strom ohne /W");
        }
        int[] breite = new int[3];
        for (int i = 0; i < 3; i++) {
            breite[i] = (int) zahl(((List<?>) w).get(i), 0);
        }
        int zeile = breite[0] + breite[1] + breite[2];
        List<long[]> index = new ArrayList<long[]>();
        Object ix = aufloesen(s.dict.get("Index"));
        if (ix instanceof List) {
            List<?> l = (List<?>) ix;
            for (int i = 0; i + 1 < l.size(); i += 2) {
                index.add(new long[] {zahl(l.get(i), 0), zahl(l.get(i + 1), 0)});
            }
        } else {
            index.add(new long[] {0, zahl(s.dict.get("Size"), 0)});
        }
        Map<Integer, Eintrag> neu = new LinkedHashMap<Integer, Eintrag>();
        int p = 0;
        for (long[] bereich : index) {
            for (long i = 0; i < bereich[1] && p + zeile <= d.length; i++) {
                long[] f = new long[3];
                for (int k = 0; k < 3; k++) {
                    long v = 0;
                    for (int j = 0; j < breite[k]; j++) {
                        v = (v << 8) | (d[p++] & 0xFF);
                    }
                    f[k] = v;
                }
                int typ = breite[0] == 0 ? 1 : (int) f[0];
                neu.put((int) (bereich[0] + i), new Eintrag(typ, f[1], f[2]));
            }
        }
        uebernehmen(neu);
    }

    /** Neuere Eintraege gewinnen: aeltere Abschnitte ergaenzen nur, was fehlt. */
    private void uebernehmen(Map<Integer, Eintrag> neu) {
        for (Map.Entry<Integer, Eintrag> e : neu.entrySet()) {
            if (!eintraege.containsKey(e.getKey())) {
                eintraege.put(e.getKey(), e.getValue());
            } else if (e.getValue().typ == 1 && eintraege.get(e.getKey()).feld2 != e.getValue().feld2) {
                ersetzt.add(new long[] {e.getKey(), e.getValue().feld2});
            }
        }
    }

    // ---------------------------------------------------- Wiederherstellung

    /**
     * Sucht alle "n g obj" in der Datei (das letzte gewinnt) und das letzte
     * trailer-Verzeichnis. Ohne trailer: Katalog und Infoverzeichnis nach Art.
     */
    public void wiederherstellen() throws IOException {
        wiederhergestellt = true;
        eintraege.clear();
        cache.clear();
        objektstroeme.clear();
        Map<String, Object> letzterTrailer = null;
        int block = 1 << 20;
        for (long pos = 0; pos < n; pos += block - 64) {
            int len = (int) Math.min(block, n - pos);
            String t = new String(q.bytes(pos, len), StandardCharsets.ISO_8859_1);
            Matcher m = OBJ.matcher(t);
            while (m.find()) {
                if (m.start() > 0 && Character.isDigit(t.charAt(m.start() - 1))) {
                    continue;
                }
                long stelle = pos + m.start();
                if (pos > 0 && m.end() <= 64) {
                    continue;            // liegt ganz in der Ueberlappung: schon im vorigen Block gefunden
                }
                eintraege.put(Integer.parseInt(m.group(1)), new Eintrag(1, stelle, Long.parseLong(m.group(2))));
            }
            int tr = t.lastIndexOf("trailer");
            if (tr >= 0) {
                try {
                    Object o = elementAn(pos + tr + 7, true);
                    if (o instanceof Map) {
                        letzterTrailer = (Map<String, Object>) o;
                    }
                } catch (IllegalArgumentException e) {
                    // kaputter trailer: weiter suchen
                }
            }
            if (len < block) {
                break;
            }
        }
        // Objektstroeme und Querverweis-Stroeme (PDF 1.5) einbeziehen
        List<Integer> nummern = new ArrayList<Integer>(eintraege.keySet());
        for (int nr : nummern) {
            Object o;
            try {
                o = objekt(nr);
            } catch (IllegalArgumentException e) {
                continue;
            }
            if (o instanceof PdfParser.Strom) {
                Map<String, Object> d = ((PdfParser.Strom) o).dict;
                String typ = name(d.get("Type"));
                if ("XRef".equals(typ) && letzterTrailer == null) {
                    letzterTrailer = d;
                } else if ("ObjStm".equals(typ)) {
                    try {
                        objektstromEintragen(nr, (PdfParser.Strom) o);
                    } catch (IllegalArgumentException e) {
                        // unlesbarer Objektstrom: seine Objekte fehlen eben
                    }
                }
            }
        }
        cache.clear();
        trailer = letzterTrailer != null ? letzterTrailer : new LinkedHashMap<String, Object>();
        if (!trailer.containsKey("Root")) {
            for (int nr : new ArrayList<Integer>(eintraege.keySet())) {
                Map<String, Object> d = verzeichnisSicher(nr);
                if (d != null && "Catalog".equals(name(d.get("Type")))) {
                    trailer.put("Root", new PdfParser.Ref(nr, 0));
                }
            }
        }
        if (!trailer.containsKey("Info")) {
            for (int nr : new ArrayList<Integer>(eintraege.keySet())) {
                Map<String, Object> d = verzeichnisSicher(nr);
                if (d != null && !d.containsKey("Type") && (d.containsKey("Producer") || d.containsKey("Creator")
                        || d.containsKey("Title") && d.containsKey("Author"))) {
                    trailer.put("Info", new PdfParser.Ref(nr, 0));
                }
            }
        }
    }

    private Map<String, Object> verzeichnisSicher(int nr) throws IOException {
        try {
            Object o = objekt(nr);
            return o instanceof PdfParser.Strom ? null : verzeichnis(o);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private void objektstromEintragen(int strom, PdfParser.Strom s) throws IOException {
        byte[] d = daten(s);
        long anzahl = Math.min(zahl(s.dict.get("N"), 0), d.length / 2);
        PdfParser p = new PdfParser(d, 0, true);
        try {
            for (int i = 0; i < anzahl; i++) {
                int nr = (int) (long) (Long) p.wert();
                p.wert();
                if (!eintraege.containsKey(nr)) {
                    eintraege.put(nr, new Eintrag(2, strom, i));
                }
            }
        } catch (PdfParser.Ende | ClassCastException e) {
            // Verzeichnis des Objektstroms beschaedigt: was bis hier stand, bleibt
        }
    }

    // --------------------------------------------- fuer ORD_Studio (ab 0.4.1)

    /** Laenge des Inhalts in Byte. */
    public long laenge() {
        return n;
    }

    /** Bildfilter, die ORD_Studio nicht selbst entpackt: die Daten davor gehen an den Bild-Dekoder. */
    public static boolean bildfilter(String name) {
        return "DCTDecode".equals(name) || "DCT".equals(name) || "JPXDecode".equals(name)
            || "CCITTFaxDecode".equals(name) || "CCF".equals(name) || "JBIG2Decode".equals(name);
    }

    /**
     * Stromdaten bis zum ersten Bildfilter: {Daten, Name des Bildfilters oder null}.
     * So bekommt ImageIO ein JPEG unveraendert.
     */
    public Object[] datenBisBild(PdfParser.Strom s) throws IOException {
        long len = stromLaenge(s);
        if (len > MAX_STROM) {
            throw new IllegalArgumentException("Strom zu gross (" + len + " Byte)");
        }
        return entpacken(q.bytes(s.start, (int) len), s.dict);
    }

    /**
     * Wendet die Filter eines Verzeichnisses an, bis zum ersten Bildfilter (auch fuer
     * Inline-Bilder mit den Kurzformen /F und /DP).
     *
     * @return {Daten, Name des Bildfilters oder null}
     */
    public Object[] entpacken(byte[] d, Map<String, Object> dict) throws IOException {
        Object f = aufloesen(dict.containsKey("Filter") ? dict.get("Filter") : dict.get("F"));
        Object p = aufloesen(dict.containsKey("DecodeParms") ? dict.get("DecodeParms") : dict.get("DP"));
        List<Object> filter = new ArrayList<Object>();
        List<Object> parms = new ArrayList<Object>();
        if (f instanceof List) {
            filter.addAll((List<?>) f);
            if (p instanceof List) {
                parms.addAll((List<?>) p);
            }
        } else if (f instanceof PdfParser.Name) {
            filter.add(f);
            parms.add(p);
        }
        for (int i = 0; i < filter.size(); i++) {
            String name = name(aufloesen(filter.get(i)));
            if (bildfilter(name)) {
                return new Object[] {d, name};
            }
            Map<String, Object> pm = i < parms.size() ? verzeichnis(parms.get(i)) : null;
            d = filtern(name, d, pm);
        }
        return new Object[] {d, null};
    }

    /** Laenge der Rohdaten eines Stroms oder -1, wenn er nicht endet. */
    public long rohlaenge(PdfParser.Strom s) {
        try {
            return stromLaenge(s);
        } catch (IOException | RuntimeException e) {
            return -1;
        }
    }

    /** Die Nummern aller Objekte aus Querverweisen oder Wiederherstellung, aufsteigend. */
    public List<Integer> objektnummern() {
        List<Integer> l = new ArrayList<Integer>();
        for (Map.Entry<Integer, Eintrag> e : eintraege.entrySet()) {
            if (e.getValue().typ != 0) {
                l.add(e.getKey());
            }
        }
        java.util.Collections.sort(l);
        return l;
    }

    /** Lage eines Objekts: "an Stelle n", "in Objektstrom n (Index i)" oder null. */
    public String lage(int nr) {
        Eintrag e = eintraege.get(nr);
        if (e == null || e.typ == 0) {
            return null;
        }
        return e.typ == 1 ? "an Stelle " + e.feld2 : "in Objektstrom " + e.feld2 + " (Index " + e.feld3 + ")";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/PdfDatei: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/PdfStruktur  (nutzt Ergebnis, PdfDatei, PdfParser)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/PdfStruktur" AS
package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;

/**
 * Meldet den Aufbau einer PDF-Datei an den Beobachter (ab 0.4.1): Kopf, jedes
 * indirekte Objekt mit seinen Stromdaten, die Objekte in Objektstroemen,
 * Querverweistabellen mit Trailer, startxref und %%EOF.
 *
 * Laeuft am Ende von PdfLeser.lesen, nur wenn der Aufbau beobachtet wird, und
 * aendert das Ergebnis nicht: Die Eigenschaften stehen dann schon fest, und
 * jeder Fehler beendet nur die Meldung.
 */
final class PdfStruktur {

    /** Hoechstens so viele Objekte werden gemeldet. */
    private static final int MAX_OBJEKTE = 20000;

    private PdfStruktur() {
    }

    static void melden(PdfDatei d, Ergebnis e) {
        if (!e.beobachtet()) {
            return;
        }
        try {
            kopf(d, e);
            objekte(d, e);
            querverweise(d, e);
            startxref(d, e);
        } catch (IOException | RuntimeException x) {
            // nur die Meldung endet; Befunde gibt PdfLeser
        }
    }

    /** %PDF-x.y und die Kommentarzeilen direkt danach. */
    private static void kopf(PdfDatei d, Ergebnis e) throws IOException {
        byte[] b = d.q.bytes(0, (int) Math.min(1024, d.n));
        if (b.length < 5 || b[0] != '%') {
            return;
        }
        int p = 0;
        while (p < b.length && b[p] == '%') {
            while (p < b.length && b[p] != '\n' && b[p] != '\r') {
                p++;
            }
            while (p < b.length && (b[p] == '\n' || b[p] == '\r')) {
                p++;
            }
        }
        int zeile = 0;
        while (zeile < b.length && b[zeile] != '\n' && b[zeile] != '\r') {
            zeile++;
        }
        e.block(0, "Kopf", 0, p, 0, new String(b, 0, Math.min(zeile, 20), StandardCharsets.ISO_8859_1).trim());
    }

    /** Alle indirekten Objekte an ihrer Stelle, nach Lage geordnet. */
    private static void objekte(PdfDatei d, Ergebnis e) throws IOException {
        List<long[]> lagen = new ArrayList<long[]>();
        for (Map.Entry<Integer, PdfDatei.Eintrag> x : d.eintraege.entrySet()) {
            if (x.getValue().typ == 1 && x.getValue().feld2 >= 0 && x.getValue().feld2 < d.n) {
                lagen.add(new long[] {x.getValue().feld2, x.getKey(), 0});
            }
        }
        if (!d.wiederhergestellt) {
            for (long[] x : d.ersetzt) {
                if (x[1] >= 0 && x[1] < d.n) {
                    lagen.add(new long[] {x[1], x[0], 1});
                }
            }
        }
        Collections.sort(lagen, new LagenVergleich());
        int gemeldet = 0;
        for (long[] l : lagen) {
            if (gemeldet++ >= MAX_OBJEKTE) {
                break;
            }
            try {
                objekt(d, e, l[0], (int) l[1], l[2] == 1);
            } catch (IllegalArgumentException | PdfParser.Ende x) {
                e.block(0, l[1] + " ? obj", l[0], 0, 0, "nicht lesbar: " + x.getMessage());
            }
        }
    }

    /** Ordnet {Lage, Nummer} nach der Lage (benannte Klasse, README Regel 8). */
    static final class LagenVergleich implements java.util.Comparator<long[]> {
        public int compare(long[] a, long[] b) {
            return Long.compare(a[0], b[0]);
        }
    }

    private static void objekt(PdfDatei d, Ergebnis e, long pos, int nr, boolean alt) throws IOException {
        int laenge = 4096;
        PdfParser p;
        Object[] io;
        while (true) {
            int len = (int) Math.min(laenge, d.n - pos);
            p = new PdfParser(d.q.bytes(pos, len), pos, pos + len >= d.n);
            try {
                io = p.indirekt();
                break;
            } catch (PdfParser.Ende x) {
                if (pos + len >= d.n || laenge >= 4 * 1024 * 1024) {
                    throw new IllegalArgumentException("Objekt endet nicht");
                }
                laenge *= 4;
            }
        }
        PdfParser.Ref r = (PdfParser.Ref) io[0];
        Object w = io[1];
        int kopf = kopflaenge(p.b);
        String vorher = alt ? "\u00e4ltere Fassung, ersetzt: " : "";
        if (w instanceof PdfParser.Strom) {
            PdfParser.Strom s = (PdfParser.Strom) w;
            long roh = d.rohlaenge(s);
            long datenEnde = roh < 0 ? d.n : s.start + roh;
            long ende = endobj(d, datenEnde);
            e.block(0, r.nr + " " + r.gen + " obj", pos, ende - pos, kopf, vorher + beschreibung(d, s.dict, true)
                    + ", " + (roh < 0 ? "endet nicht" : roh + " Byte"));
            e.block(1, "stream", s.start, roh < 0 ? d.n - s.start : roh, 0, "Stromdaten" + filter(d, s.dict));
            if (!alt && "ObjStm".equals(PdfDatei.name(d.aufloesen(s.dict.get("Type"))))) {
                List<int[]> drin = new ArrayList<int[]>();
                for (Map.Entry<Integer, PdfDatei.Eintrag> x : d.eintraege.entrySet()) {
                    if (x.getValue().typ == 2 && x.getValue().feld2 == r.nr) {
                        drin.add(new int[] {(int) x.getValue().feld3, x.getKey()});
                    }
                }
                Collections.sort(drin, new IndexVergleich());
                for (int[] o : drin) {
                    e.block(2, o[1] + " 0 obj", s.start, 0, 0, "im Objektstrom (Index " + o[0] + "), komprimiert");
                }
            }
        } else {
            long ende = endobj(d, pos + p.pos);
            e.block(0, r.nr + " " + r.gen + " obj", pos, ende - pos, kopf, vorher + (w instanceof Map
                    ? beschreibung(d, verzeichnis(w), false) : wert(w)));
        }
    }

    /** Ordnet {Index, Nummer} nach dem Index (benannte Klasse, README Regel 8). */
    static final class IndexVergleich implements java.util.Comparator<int[]> {
        public int compare(int[] a, int[] b) {
            return Integer.compare(a[0], b[0]);
        }
    }

    private static Map<String, Object> verzeichnis(Object w) {
        return (Map<String, Object>) w;
    }

    /** Laenge von "n g obj" am Anfang (bis nach "obj"). */
    private static int kopflaenge(byte[] b) {
        String t = new String(b, 0, Math.min(b.length, 40), StandardCharsets.ISO_8859_1);
        int i = t.indexOf("obj");
        return i < 0 ? 0 : i + 3;
    }

    /** Stelle nach "endobj" ab ab (hoechstens 64 Byte weiter, sonst ab selbst). */
    private static long endobj(PdfDatei d, long ab) throws IOException {
        if (ab >= d.n) {
            return d.n;
        }
        String t = new String(d.q.bytes(ab, (int) Math.min(64, d.n - ab)), StandardCharsets.ISO_8859_1);
        int i = t.indexOf("endobj");
        return i < 0 ? ab : ab + i + 6;
    }

    /** /Type, /Subtype und einige Schluessel als kurzer Text. */
    private static String beschreibung(PdfDatei d, Map<String, Object> m, boolean strom) throws IOException {
        StringBuilder sb = new StringBuilder(strom ? "Strom" : "Verzeichnis");
        String typ = PdfDatei.name(d.aufloesen(m.get("Type")));
        String sub = PdfDatei.name(d.aufloesen(m.get("Subtype")));
        if (typ != null) {
            sb.append(" /").append(typ);
        }
        if (sub != null) {
            sb.append(" /").append(sub);
        }
        if ("XRef".equals(typ)) {
            sb.append(" (Querverweis-Strom)");
        } else if ("ObjStm".equals(typ)) {
            sb.append(" (Objektstrom mit ").append(d.zahl(m.get("N"), 0)).append(" Objekten)");
        } else if ("Catalog".equals(typ)) {
            sb.append(" (Katalog)");
        } else if ("Pages".equals(typ)) {
            sb.append(" (Seitenbaum, ").append(d.zahl(m.get("Count"), 0)).append(" Seiten)");
        } else if ("Page".equals(typ)) {
            sb.append(" (Seite)");
        } else if ("Font".equals(typ)) {
            String bf = PdfDatei.name(d.aufloesen(m.get("BaseFont")));
            sb.append(bf == null ? " (Schrift)" : " (Schrift " + bf + ")");
        } else if ("Image".equals(sub)) {
            sb.append(" (Bild ").append(d.zahl(m.get("Width"), 0)).append(" \u00d7 ")
                .append(d.zahl(m.get("Height"), 0)).append(')');
        } else if (typ == null && sub == null && (m.containsKey("Producer") || m.containsKey("Creator")
                || m.containsKey("Title"))) {
            sb.append(" (Infoverzeichnis)");
        } else if (typ == null && sub == null) {
            int i = 0;
            for (String k : m.keySet()) {
                if (i++ == 4) {
                    sb.append(" \u2026");
                    break;
                }
                sb.append(" /").append(k);
            }
        }
        return sb.toString();
    }

    private static String filter(PdfDatei d, Map<String, Object> m) throws IOException {
        Object f = d.aufloesen(m.get("Filter"));
        if (f instanceof PdfParser.Name) {
            return ", /" + ((PdfParser.Name) f).wert;
        }
        if (f instanceof List) {
            StringBuilder sb = new StringBuilder(",");
            for (Object o : (List<?>) f) {
                String n = PdfDatei.name(d.aufloesen(o));
                if (n != null) {
                    sb.append(" /").append(n);
                }
            }
            return sb.toString();
        }
        return ", ungefiltert";
    }

    private static String wert(Object w) {
        if (w instanceof byte[]) {
            byte[] b = (byte[]) w;
            return "Zeichenkette, " + b.length + " Byte";
        }
        if (w instanceof List) {
            return "Feld mit " + ((List<?>) w).size() + " Elementen";
        }
        if (w instanceof PdfParser.Name) {
            return "Name /" + ((PdfParser.Name) w).wert;
        }
        return w == PdfParser.NULL ? "null" : "Wert " + w;
    }

    /** Querverweistabellen mit ihrem Trailer (Querverweis-Stroeme sind Objekte). */
    private static void querverweise(PdfDatei d, Ergebnis e) throws IOException {
        for (long[] a : d.abschnitte) {
            if (a[2] != 0 || a[1] <= a[0]) {
                continue;
            }
            String t = new String(d.q.bytes(a[0], (int) Math.min(a[1] - a[0], 1 << 22)), StandardCharsets.ISO_8859_1);
            int tr = t.lastIndexOf("trailer");
            long trailer = tr < 0 ? a[1] : a[0] + tr;
            e.block(0, "xref", a[0], trailer - a[0], 4, "Querverweistabelle (Fassung " + a[3] + ")");
            if (tr >= 0) {
                e.block(0, "trailer", trailer, a[1] - trailer, 7, "Trailer der Fassung " + a[3]);
            }
        }
    }

    /** Jedes "startxref n %%EOF" am Ende einer Fassung. */
    private static void startxref(PdfDatei d, Ergebnis e) throws IOException {
        int block = 1 << 20;
        for (long pos = 0; pos < d.n; pos += block - 32) {
            int len = (int) Math.min(block, d.n - pos);
            String t = new String(d.q.bytes(pos, len), StandardCharsets.ISO_8859_1);
            int i = t.indexOf("startxref");
            while (i >= 0) {
                if (pos == 0 || i >= 32) {
                    int eof = t.indexOf("%%EOF", i);
                    int ende = eof < 0 ? Math.min(t.length(), i + 40) : eof + 5;
                    while (ende < t.length() && (t.charAt(ende) == '\n' || t.charAt(ende) == '\r')) {
                        ende++;
                    }
                    String zahl = t.substring(i + 9, Math.min(t.length(), i + 40)).trim();
                    int z = 0;
                    while (z < zahl.length() && Character.isDigit(zahl.charAt(z))) {
                        z++;
                    }
                    e.block(0, "startxref", pos + i, ende - i, 9, "Querverweise bei " + zahl.substring(0, z)
                            + (eof < 0 ? ", ohne %%EOF" : ", %%EOF"));
                }
                i = t.indexOf("startxref", i + 9);
            }
            if (len < block) {
                break;
            }
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/PdfStruktur: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/PdfLeser  (nutzt Ergebnis, Meldung, Quelle, PdfDatei, PdfParser, Sprache, PdfStruktur)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/PdfLeser" AS
package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * PDF (Stufe 3c): Version, Querverweise und Fassungen, Katalog, Seitenbaum
 * (gezaehlt, mit /Count verglichen), Infoverzeichnis, XMP, Sprache (/Lang,
 * sonst dc:language im XMP), Verschluesselung.
 *
 * Ergebnis: seiten, pdf_version, fassungen, xmp, verschluesselt, sprache;
 * die Felder des Infoverzeichnisses und das XMP-Paket als Metadaten (XML).
 * Fehlen die Querverweise oder stimmen sie nicht, sucht ORDX die Objekte
 * selbst (WARNUNG ORDX-0506) - poppler und qpdf geben dann auf (F15).
 */
final class PdfLeser {

    static final String INFO = "PDF-INFO";
    static final String XMP = "XMP";

    private static final Pattern VERSION = Pattern.compile("%PDF-(\\d\\.\\d)");
    private static final Pattern DC_SPRACHE = Pattern.compile(
            "<dc:language>\\s*<rdf:(?:Bag|Seq|Alt)>\\s*<rdf:li[^>]*>([^<]+)</rdf:li>", Pattern.DOTALL);
    private static final String[][] INFO_NAMEN = {
        {"Title", "titel"}, {"Author", "autor"}, {"Subject", "thema"}, {"Keywords", "schlagworte"},
        {"Creator", "erstellt_mit"}, {"Producer", "software"}, {"CreationDate", "erstellt"},
        {"ModDate", "geaendert"}, {"Trapped", "ueberfuellung"}
    };

    /** PDFDocEncoding 0x80-0xA0 (ISO 32000-1, Anhang D); sonst wie ISO-8859-1. */
    private static final String PDFDOC_80 = "\u2022\u2020\u2021\u2026\u2014\u2013\u0192\u2044\u2039\u203a\u2212"
        + "\u2030\u201e\u201c\u201d\u2018\u2019\u201a\u2122\ufb01\ufb02\u0141\u0152\u0160\u0178\u017d\u0131"
        + "\u0142\u0153\u0161\u017e\ufffd\u20ac";

    private PdfLeser() {
    }

    static void lesen(Quelle q, Ergebnis e) throws IOException {
        PdfDatei d = new PdfDatei(q);
        String kopf = new String(q.bytes(0, (int) Math.min(1024, d.n)), StandardCharsets.ISO_8859_1);
        Matcher mv = VERSION.matcher(kopf);
        String version = mv.find() ? mv.group(1) : null;

        Integer seiten = null;
        Integer fassungen = null;
        boolean xmp = false;
        boolean verschluesselt = false;
        String sprache = null;
        try {
            d.querverweise();
            Map<String, Object> katalog = null;
            if (d.problem == null) {
                try {
                    katalog = d.verzeichnis(d.trailer.get("Root"));
                } catch (IllegalArgumentException x) {
                    d.problem = x.getMessage();
                }
                if (katalog == null && d.problem == null) {
                    d.problem = "Katalog (/Root) nicht lesbar";
                }
            }
            if (d.problem != null) {
                String grund = d.problem;
                d.wiederherstellen();
                e.befundBei(d.n, Meldung.PDF_WIEDERHERGESTELLT, grund);
                katalog = d.verzeichnis(d.trailer.get("Root"));
            } else {
                fassungen = d.fassungen - (linearisiert(d) ? 1 : 0);
                if (fassungen > 1) {
                    e.befund(Meldung.PDF_FASSUNGEN, fassungen);
                }
                if (d.eofFehlt) {
                    e.befundBei(d.n, Meldung.DOKUMENT_KOPF_ABWEICHUNG, "%%EOF fehlt nach startxref");
                }
            }
            Object verschl = d.trailer.get("Encrypt");
            if (verschl != null && verschl != PdfParser.NULL) {
                verschluesselt = true;
                Map<String, Object> v = sicher(d, verschl);
                e.befund(Meldung.PDF_VERSCHLUESSELT, v == null ? "?" : "Filter " + PdfDatei.name(v.get("Filter"))
                         + ", V " + d.zahl(v.get("V"), 0) + ", R " + d.zahl(v.get("R"), 0));
            }
            if (katalog == null) {
                if (!verschluesselt) {
                    e.befund(Meldung.PDF_STRUKTUR, "Katalog (/Root) nicht gefunden");
                }
            } else {
                String kv = PdfDatei.name(d.aufloesen(katalog.get("Version")));
                if (kv != null && version != null && kv.matches("\\d\\.\\d") && kv.compareTo(version) > 0) {
                    version = kv;
                }
                seiten = seiten(d, e, katalog);
                if (!verschluesselt) {
                    info(d, e);
                    Object lang = d.aufloesen(katalog.get("Lang"));
                    if (lang instanceof byte[]) {
                        sprache = Sprache.normieren(text((byte[]) lang));
                    }
                }
                String paket = xmp(d, e, katalog);
                if (paket != null) {
                    xmp = true;
                    if (sprache == null) {
                        Matcher m = DC_SPRACHE.matcher(paket);
                        if (m.find()) {
                            sprache = Sprache.normieren(m.group(1));
                        }
                    }
                }
            }
        } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
            e.befund(Meldung.PDF_STRUKTUR, x.getMessage());
        }
        e.wert("sprache", sprache);
        e.wert("seiten", seiten);
        e.wert("pdf_version", version);
        e.wert("fassungen", fassungen);
        e.wert("xmp", xmp);
        e.wert("verschluesselt", verschluesselt);
        PdfStruktur.melden(d, e);
    }

    private static Map<String, Object> sicher(PdfDatei d, Object o) {
        try {
            return d.verzeichnis(o);
        } catch (IOException | RuntimeException e) {
            return null;
        }
    }

    /** Linearisiert: das erste Objekt traegt /Linearized (dann zaehlt der erste Querverweis nicht als Fassung). */
    private static boolean linearisiert(PdfDatei d) throws IOException {
        String t = new String(d.q.bytes(0, (int) Math.min(1024, d.n)), StandardCharsets.ISO_8859_1);
        return t.contains("/Linearized");
    }

    /** Seiten zaehlen: Blaetter des Seitenbaums (Zyklen und zu tiefe Baeume brechen ab). */
    private static Integer seiten(PdfDatei d, Ergebnis e, Map<String, Object> katalog) throws IOException {
        Object wurzel = katalog.get("Pages");
        Map<String, Object> w = d.verzeichnis(wurzel);
        if (w == null) {
            e.befund(Meldung.PDF_STRUKTUR, "Seitenbaum (/Pages) fehlt");
            return null;
        }
        Set<Object> gesehen = new HashSet<Object>();
        int[] zahl = new int[1];
        boolean ok = zaehlen(d, wurzel, gesehen, zahl, 0);
        long count = d.zahl(w.get("Count"), -1);
        if (!ok) {
            e.befund(Meldung.PDF_STRUKTUR, "Seitenbaum fehlerhaft (Zyklus, zu tief oder Seite fehlt)");
            return count >= 0 ? Integer.valueOf((int) count) : null;
        }
        if (count >= 0 && count != zahl[0]) {
            e.befund(Meldung.DOKUMENT_KOPF_ABWEICHUNG, "/Count nennt " + count + " Seiten, der Seitenbaum hat "
                     + zahl[0]);
        }
        return zahl[0];
    }

    private static boolean zaehlen(PdfDatei d, Object knoten, Set<Object> gesehen, int[] zahl, int tiefe)
            throws IOException {
        if (tiefe > 64 || knoten instanceof PdfParser.Ref && !gesehen.add(knoten)) {
            return false;
        }
        Map<String, Object> k = d.verzeichnis(knoten);
        if (k == null) {
            return false;
        }
        Object kids = d.aufloesen(k.get("Kids"));
        String typ = PdfDatei.name(k.get("Type"));
        if ("Page".equals(typ) || kids == null || kids == PdfParser.NULL) {
            zahl[0]++;
            return true;
        }
        if (!(kids instanceof List)) {
            return false;
        }
        for (Object kind : (List<?>) kids) {
            if (!zaehlen(d, kind, gesehen, zahl, tiefe + 1)) {
                return false;
            }
        }
        return true;
    }

    /** Text einer PDF-Zeichenkette: UTF-16BE (FE FF), UTF-8 (EF BB BF) oder PDFDocEncoding. */
    static String text(byte[] b) {
        if (b.length >= 2 && (b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF) {
            return new String(b, 2, b.length - 2, StandardCharsets.UTF_16BE);
        }
        if (b.length >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            return new String(b, 3, b.length - 3, StandardCharsets.UTF_8);
        }
        StringBuilder sb = new StringBuilder(b.length);
        for (byte x : b) {
            int c = x & 0xFF;
            sb.append(c >= 0x80 && c <= 0xA0 ? PDFDOC_80.charAt(c - 0x80) : (char) c);
        }
        return sb.toString();
    }

    private static void info(PdfDatei d, Ergebnis e) throws IOException {
        Map<String, Object> info;
        try {
            info = d.verzeichnis(d.trailer.get("Info"));
        } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
            e.befund(Meldung.DOKUMENT_METADATEN, "Infoverzeichnis: " + x.getMessage());
            return;
        }
        if (info == null) {
            return;
        }
        for (Map.Entry<String, Object> f : info.entrySet()) {
            Object v;
            try {
                v = d.aufloesen(f.getValue());
            } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
                e.befund(Meldung.DOKUMENT_METADATEN, "Infofeld " + f.getKey() + ": " + x.getMessage());
                continue;
            }
            String t = v instanceof byte[] ? text((byte[]) v) : v instanceof PdfParser.Name
                ? ((PdfParser.Name) v).wert : null;
            if (t == null || t.trim().isEmpty()) {
                continue;
            }
            String name = null;
            for (String[] n : INFO_NAMEN) {
                if (n[0].equals(f.getKey())) {
                    name = n[1];
                }
            }
            e.metadatum(INFO, f.getKey(), name, t.trim());
        }
    }

    /** XMP-Paket aus /Metadata des Katalogs (UTF-8); null ohne. */
    private static String xmp(PdfDatei d, Ergebnis e, Map<String, Object> katalog) throws IOException {
        Object m = d.aufloesen(katalog.get("Metadata"));
        if (!(m instanceof PdfParser.Strom)) {
            return null;
        }
        try {
            byte[] b = d.daten((PdfParser.Strom) m);
            String t = new String(b, StandardCharsets.UTF_8);
            e.metadatum(XMP, "Metadata", "xmp", t);
            return t;
        } catch (IllegalArgumentException | PdfParser.Ende x) {
            e.befund(Meldung.DOKUMENT_METADATEN, "XMP: " + x.getMessage());
            return null;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/PdfLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/erkennung/Erkennung  (nutzt Ergebnis, Format, Meldung, Quelle, Art, TextAnalyse)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/erkennung/Erkennung" AS
package com.dan.ordx.erkennung;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Formaterkennung am Inhalt (Signaturen), mit der Endung als Gegenprobe.
 *
 * Regeln (doc/KONZEPT.md, Stufe 3):
 * <ol>
 * <li>Der Inhalt gewinnt. Passt die Endung nicht oder fehlt sie: WARNUNG.</li>
 * <li>Starke Signaturen (JPEG, PNG, RIFF ...) gelten immer. Schwache
 *     (TGA ohne Fusszeile, WBMP, PCX, MP3-Rahmen) nur mit passender Endung.</li>
 * <li>Bekannte, aber nicht unterstuetzte Formate (MP3, ZIP ...): FEHLER mit Namen.</li>
 * <li>Ohne Signatur gilt die Text-Erkennung nur bei Text-Endung (txt, csv),
 *     unbekannter Endung oder ganz ohne Endung. Verspricht die Endung ein
 *     Format mit Signatur (z. B. .pdf), ist das ein FEHLER.</li>
 * <li>Bei Textformaten werden Zeichensatz, BOM und Zeilenende bestimmt;
 *     eine Angabe im Dokument (XML-Deklaration, HTML-meta, RTF-ansicpg)
 *     hat Vorrang vor dem Bytemuster.</li>
 * </ol>
 */
public final class Erkennung {

    /** So viele Byte vom Anfang reichen fuer alle Signaturen. */
    static final int KOPF = 4096;

    /** Laenge der TGA-2.0-Fusszeile ("TRUEVISION-XFILE.\0" in den letzten 18 Byte). */
    static final int TGA_FUSS = 26;

    private static final Pattern XML_ENCODING =
            Pattern.compile("<\\?xml[^>]*?encoding\\s*=\\s*[\"']([A-Za-z0-9._:-]+)[\"']");
    private static final Pattern HTML_CHARSET =
            Pattern.compile("<meta[^>]+?charset\\s*=\\s*[\"']?([A-Za-z0-9._:-]+)",
                    Pattern.CASE_INSENSITIVE);
    private static final Pattern RTF_CODEPAGE = Pattern.compile("\\\\ansicpg(\\d+)");

    private Erkennung() {
    }

    /** Dateiendung klein ohne Punkt; "" ohne Endung; null ohne Namen. */
    public static String endungAus(String name) {
        if (name == null || name.trim().isEmpty()) {
            return null;
        }
        String n = name.trim();
        int s = Math.max(n.lastIndexOf('/'), n.lastIndexOf('\\'));
        n = n.substring(s + 1);
        int p = n.lastIndexOf('.');
        if (p <= 0 || p == n.length() - 1) {
            return "";
        }
        return n.substring(p + 1).toLowerCase(Locale.ROOT);
    }

    /**
     * Erkennt das Format und traegt Format, MIME, Groesse, Endung, Textangaben
     * und Befunde in das Ergebnis ein.
     */
    public static void erkennen(Quelle q, String name, Ergebnis e) throws IOException {
        long n = q.laenge();
        String endung = endungAus(name);
        e.bytes(n);
        e.endung(endung);
        if (n == 0) {
            e.befund(Meldung.LEER);
            return;
        }
        byte[] kopf = q.bytes(0, (int) Math.min(n, KOPF));
        byte[] fuss = q.bytes(Math.max(0, n - TGA_FUSS), (int) Math.min(n, TGA_FUSS));

        boolean textartig = kopfIstTextartig(kopf);
        Format f = signatur(kopf, fuss, n, endung);
        if (f == null && textartig) {
            f = textSignatur(q, n, endung);
        }
        if (f != null) {
            e.format(f);
            endungPruefen(e, f, endung);
            if (f.istText()) {
                textAngaben(q, n, f, e);
            } else if (f.art() == com.dan.ordx.Art.DOKUMENT) {
                e.wert("bom", Boolean.FALSE);
            }
            return;
        }

        String fremd = fremdSignatur(kopf, n, endung);
        if (fremd != null) {
            e.erkannt(fremd);
            e.befund(Meldung.NICHT_UNTERSTUETZT, fremd);
            return;
        }

        // keine Signatur: Text?
        TextAnalyse t = textartig ? textAnalyse(q, n) : null;
        if (t == null || !t.istText()) {
            e.befund(Meldung.UNBEKANNT);
            return;
        }
        Format nachEndung = Format.zurEndung(endung);
        Format textFormat;
        if (endung == null) {
            textFormat = Format.TXT;
        } else if (endung.isEmpty()) {
            textFormat = Format.TXT;
            e.befund(Meldung.ENDUNG_FEHLT, Format.TXT.kennung());
        } else if (nachEndung == null) {
            textFormat = Format.TXT;
            e.befund(Meldung.ENDUNG_UNBEKANNT, endung, Format.TXT.kennung());
        } else if (nachEndung.familie() == Format.Familie.TEXT) {
            textFormat = nachEndung;
        } else {
            e.mime(Format.TXT.mime());
            e.befund(Meldung.ENDUNG_OHNE_SIGNATUR, endung, nachEndung.kennung(),
                    "Inhalt ist reiner Text");
            return;
        }
        e.format(textFormat);
        textAngaben(t, textFormat, e);
    }

    // ------------------------------------------------------------- Endung

    private static void endungPruefen(Ergebnis e, Format f, String endung) {
        if (endung == null) {
            return;
        }
        if (endung.isEmpty()) {
            e.befund(Meldung.ENDUNG_FEHLT, f.kennung());
        } else if (!f.passtZuEndung(endung)) {
            if (Format.zurEndung(endung) == null) {
                e.befund(Meldung.ENDUNG_UNBEKANNT, endung, f.kennung());
            } else {
                e.befund(Meldung.ENDUNG_FALSCH, endung, f.kennung());
            }
        }
    }

    // ---------------------------------------------------------- Signaturen

    /** Binaere Signaturen der unterstuetzten Formate; null, wenn keine passt. */
    static Format signatur(byte[] k, byte[] fuss, long n, String endung) {
        if (beginnt(k, 0xFF, 0xD8, 0xFF)) {
            return Format.JFIF;
        }
        if (beginnt(k, 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A)) {
            return Format.PNGF;
        }
        if (beginnt(k, "GIF87a") || beginnt(k, "GIF89a")) {
            return Format.GIFF;
        }
        if (beginnt(k, "BM") && bmpKopf(k)) {
            return Format.BMPF;
        }
        if (beginnt(k, 'I', 'I', 0x2A, 0x00) || beginnt(k, 'M', 'M', 0x00, 0x2A)) {
            return Format.TIFF;
        }
        if (k.length >= 3 && k[0] == 'P' && k[1] >= '1' && k[1] <= '6' && leerzeichen(k[2])) {
            return netpbm(k[1], endung);
        }
        if (beginnt(k, 0x59, 0xA6, 0x6A, 0x95)) {
            return Format.RASF;
        }
        if (tgaFuss(fuss)) {
            return Format.TGAF;
        }
        if (beginnt(k, "RIFF") && k.length >= 12) {
            String typ = ascii(k, 8, 4);
            if (typ.equals("WAVE")) {
                return Format.WAVE;
            }
            if (typ.equals("AVI ")) {
                return Format.AVI;
            }
        }
        if (beginnt(k, ".snd")) {
            return Format.AUFF;
        }
        if (beginnt(k, "FORM") && k.length >= 12 && ascii(k, 8, 4).equals("AIFF")) {
            return Format.AIFF;
        }
        if (beginnt(k, "FORM") && k.length >= 12 && ascii(k, 8, 4).equals("AIFC")) {
            return Format.AIFC;
        }
        String iso = quicktime(k, n);
        if ("MOOV".equals(iso)) {
            return Format.MOOV;
        }
        if ("MP4".equals(iso)) {
            return Format.MP4;
        }
        if ("M4A".equals(iso)) {
            return Format.MP4A;
        }
        if (beginnt(k, "%PDF-")) {
            return Format.PDF;
        }
        // schwache Signaturen: nur mit passender Endung
        if (Format.TGAF.passtZuEndung(endung) && tgaKopf(k, n)) {
            return Format.TGAF;
        }
        if (Format.WBMP.passtZuEndung(endung) && wbmpKopf(k, n)) {
            return Format.WBMP;
        }
        return null;
    }

    /** Textformate mit Signatur in Textform (RTF, XML, GPX, HTML). */
    private static Format textSignatur(Quelle q, long n, String endung) throws IOException {
        TextAnalyse t = textAnalyse(q, n);
        if (!t.istText()) {
            return null;
        }
        String a = t.anfang();
        String s = ohneLeerraum(a);
        String klein = s.toLowerCase(Locale.ROOT);
        if (s.startsWith("{\\rtf")) {
            return Format.RTF;
        }
        if (s.startsWith("<?xml")) {
            return xmlFamilie(s);
        }
        if (klein.startsWith("<!doctype html") || klein.startsWith("<html")) {
            return Format.HTML;
        }
        Format nachEndung = Format.zurEndung(endung);
        if (nachEndung == Format.HTML && (klein.contains("<html") || klein.contains("<body"))) {
            return Format.HTML;
        }
        // XML ohne Deklaration ist eine schwache Signatur: nicht bei Text-Endung (.txt, .csv)
        boolean textEndung = nachEndung != null && nachEndung.familie() == Format.Familie.TEXT;
        if (!textEndung && s.length() > 1 && s.charAt(0) == '<' && Character.isLetter(s.charAt(1))
                && wurzel(s) != null && s.indexOf('>') > 0) {
            return xmlFamilie(s);
        }
        return null;
    }

    /** XML, GPX oder HTML (XHTML) nach dem Wurzelelement. */
    static Format xmlFamilie(String s) {
        String w = wurzel(s);
        if (w == null) {
            return Format.XML;
        }
        int p = w.indexOf(':');
        String lokal = (p >= 0 ? w.substring(p + 1) : w).toLowerCase(Locale.ROOT);
        if (lokal.equals("gpx")) {
            return Format.GPX;
        }
        if (lokal.equals("html")) {
            return Format.HTML;
        }
        return Format.XML;
    }

    /** Name des Wurzelelements nach Prolog, Kommentaren und DOCTYPE; null wenn nicht gefunden. */
    static String wurzel(String s) {
        int i = 0;
        int n = s.length();
        while (i < n) {
            while (i < n && Character.isWhitespace(s.charAt(i))) {
                i++;
            }
            if (i >= n || s.charAt(i) != '<') {
                return null;
            }
            if (s.startsWith("<?", i)) {
                int e = s.indexOf("?>", i);
                if (e < 0) {
                    return null;
                }
                i = e + 2;
            } else if (s.startsWith("<!--", i)) {
                int e = s.indexOf("-->", i);
                if (e < 0) {
                    return null;
                }
                i = e + 3;
            } else if (s.startsWith("<!", i)) {
                int tiefe = 0;
                int j = i + 2;
                for (; j < n; j++) {
                    char c = s.charAt(j);
                    if (c == '[') {
                        tiefe++;
                    } else if (c == ']') {
                        tiefe--;
                    } else if (c == '>' && tiefe <= 0) {
                        break;
                    }
                }
                i = j + 1;
            } else {
                int j = i + 1;
                while (j < n && !Character.isWhitespace(s.charAt(j)) && s.charAt(j) != '>'
                        && s.charAt(j) != '/') {
                    j++;
                }
                return j > i + 1 ? s.substring(i + 1, j) : null;
            }
        }
        return null;
    }

    /** Netpbm: P1/P4 Bitmap, P2/P5 Graustufen, P3/P6 Farbe; mit Endung .pnm immer PNMF. */
    private static Format netpbm(byte typ, String endung) {
        if ("pnm".equals(endung)) {
            return Format.PNMF;
        }
        switch (typ) {
            case '1':
            case '4':
                return Format.PBMF;
            case '2':
            case '5':
                return Format.PGMF;
            default:
                return Format.PPMF;
        }
    }

    /** BMP: Kopflaenge im Infoblock ist eine der bekannten Groessen. */
    private static boolean bmpKopf(byte[] k) {
        if (k.length < 18) {
            return false;
        }
        long kopf = le32(k, 14);
        return kopf == 12 || kopf == 16 || kopf == 40 || kopf == 52 || kopf == 56
                || kopf == 64 || kopf == 108 || kopf == 124;
    }

    /** TGA 2.0: Fusszeile "TRUEVISION-XFILE." mit Nullbyte am Ende. */
    private static boolean tgaFuss(byte[] fuss) {
        if (fuss.length < 18) {
            return false;
        }
        String s = ascii(fuss, fuss.length - 18, 18);
        return s.equals("TRUEVISION-XFILE.\0");
    }

    /** TGA ohne Fusszeile: Plausibilitaet des 18-Byte-Kopfs. */
    private static boolean tgaKopf(byte[] k, long n) {
        if (k.length < 18) {
            return false;
        }
        int farbtabelle = k[1] & 0xFF;
        int typ = k[2] & 0xFF;
        int breite = le16(k, 12);
        int hoehe = le16(k, 14);
        int tiefe = k[16] & 0xFF;
        boolean typOk = typ == 1 || typ == 2 || typ == 3 || typ == 9 || typ == 10 || typ == 11;
        boolean tiefeOk = tiefe == 8 || tiefe == 15 || tiefe == 16 || tiefe == 24 || tiefe == 32;
        return farbtabelle <= 1 && typOk && tiefeOk && breite > 0 && hoehe > 0 && n > 18;
    }

    /** WBMP Typ 0: Typ 0, Kopf 0, Breite und Hoehe als Mehrbyte-Zahlen, Groesse passt. */
    private static boolean wbmpKopf(byte[] k, long n) {
        if (k.length < 4 || k[0] != 0 || k[1] != 0) {
            return false;
        }
        int[] pos = {2};
        long b = mehrbyte(k, pos);
        long h = mehrbyte(k, pos);
        if (b <= 0 || h <= 0) {
            return false;
        }
        return pos[0] + ((b + 7) / 8) * h == n;
    }

    private static long mehrbyte(byte[] k, int[] pos) {
        long w = 0;
        for (int i = 0; i < 4 && pos[0] < k.length; i++) {
            int c = k[pos[0]++] & 0xFF;
            w = (w << 7) | (c & 0x7F);
            if ((c & 0x80) == 0) {
                return w;
            }
        }
        return -1;
    }

    /**
     * QuickTime/ISO-BMFF: "MOOV" fuer QuickTime, "MP4" bzw. "M4A" (Marke M4A,
     * M4B, M4P) fuer MP4 (ab 3c unterstuetzt), sonst Name eines nicht
     * unterstuetzten Verwandten (3GP, HEIF ...), null wenn kein Atom-Kopf.
     */
    static String quicktime(byte[] k, long n) {
        if (k.length < 12) {
            return null;
        }
        long groesse = be32(k, 0);
        String typ = ascii(k, 4, 4);
        if (typ.equals("ftyp")) {
            String marke = ascii(k, 8, 4);
            if (marke.equals("qt  ")) {
                return "MOOV";
            }
            int ende = (int) Math.min(Math.min(groesse, k.length), 64);
            for (int i = 16; i + 4 <= ende; i += 4) {
                if (ascii(k, i, 4).equals("qt  ")) {
                    return "MOOV";
                }
            }
            if (marke.startsWith("hei") || marke.startsWith("mif") || marke.startsWith("msf")
                    || marke.startsWith("avi")) {
                return "HEIF/AVIF";
            }
            if (marke.startsWith("3g")) {
                return "3GP";
            }
            if (marke.equals("M4A ") || marke.equals("M4B ") || marke.equals("M4P ")) {
                return "M4A";
            }
            return "MP4";
        }
        boolean atom = typ.equals("moov") || typ.equals("mdat") || typ.equals("wide")
                || typ.equals("free") || typ.equals("skip") || typ.equals("pnot");
        if (atom && (groesse == 0 || groesse == 1 || groesse >= 8 && groesse <= n)) {
            return "MOOV";
        }
        return null;
    }

    /** Bekannte Formate, die ORDX nicht unterstuetzt; Name oder null. */
    static String fremdSignatur(byte[] k, long n, String endung) {
        String q = quicktime(k, n);
        if (q != null && !q.equals("MOOV") && !q.equals("MP4") && !q.equals("M4A")) {
            return q;
        }
        if (beginnt(k, "ID3")) {
            return "MP3";
        }
        if ("mp3".equals(endung) && k.length >= 2 && (k[0] & 0xFF) == 0xFF && (k[1] & 0xE0) == 0xE0) {
            return "MP3";
        }
        if (beginnt(k, "OggS")) {
            return "Ogg";
        }
        if (beginnt(k, "fLaC")) {
            return "FLAC";
        }
        if (beginnt(k, "MThd")) {
            return "MIDI";
        }
        if (beginnt(k, 'P', 'K', 3, 4) || beginnt(k, 'P', 'K', 5, 6)) {
            return "ZIP (auch Office/OpenDocument)";
        }
        if (beginnt(k, 0x1F, 0x8B)) {
            return "GZIP";
        }
        if (beginnt(k, "BZh")) {
            return "BZIP2";
        }
        if (beginnt(k, '7', 'z', 0xBC, 0xAF, 0x27, 0x1C)) {
            return "7-Zip";
        }
        if (beginnt(k, "Rar!")) {
            return "RAR";
        }
        if (beginnt(k, 0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1)) {
            return "OLE2 (Office 97-2003, FlashPix)";
        }
        if (beginnt(k, "8BPS")) {
            return "Photoshop (PSD)";
        }
        if (beginnt(k, 0x00, 0x00, 0x00, 0x0C, 'j', 'P', ' ', ' ') || beginnt(k, 0xFF, 0x4F, 0xFF, 0x51)) {
            return "JPEG 2000";
        }
        if (beginnt(k, 0x1A, 0x45, 0xDF, 0xA3)) {
            return "Matroska/WebM";
        }
        if (beginnt(k, 0x30, 0x26, 0xB2, 0x75, 0x8E, 0x66, 0xCF, 0x11)) {
            return "ASF/WMV";
        }
        if (beginnt(k, 0x00, 0x00, 0x01, 0xBA) || beginnt(k, 0x00, 0x00, 0x01, 0xB3)) {
            return "MPEG";
        }
        if (beginnt(k, "FLV")) {
            return "FLV";
        }
        if (beginnt(k, "%!PS")) {
            return "PostScript";
        }
        if (beginnt(k, 'I', 'I', 0x2B, 0x00) || beginnt(k, 'M', 'M', 0x00, 0x2B)) {
            return "BigTIFF";
        }
        if (k.length >= 132 && ascii(k, 128, 4).equals("DICM")) {
            return "DICOM";
        }
        if (k.length >= 7 && k[0] == 'P' && k[1] == '7' && leerzeichen(k[2])) {
            return "PAM (Netpbm)";
        }
        if (beginnt(k, "RIFF") && k.length >= 12) {
            String typ = ascii(k, 8, 4);
            return typ.equals("WEBP") ? "WebP" : "RIFF/" + typ.trim();
        }
        if (beginnt(k, "FORM") && k.length >= 12) {
            String typ = ascii(k, 8, 4);
            return "IFF/" + typ.trim();
        }
        if ("pcx".equals(endung) && k.length >= 4 && k[0] == 0x0A && (k[1] & 0xFF) <= 5
                && (k[2] & 0xFF) <= 1 && (k[3] == 1 || k[3] == 2 || k[3] == 4 || k[3] == 8)) {
            return "PCX";
        }
        return null;
    }

    // --------------------------------------------------------- Textangaben

    private static TextAnalyse textAnalyse(Quelle q, long n) throws IOException {
        int fenster = (int) Math.min(n, TextAnalyse.FENSTER);
        byte[] b = q.bytes(0, fenster);
        return TextAnalyse.pruefen(b, b.length, b.length >= n);
    }

    private static void textAngaben(Quelle q, long n, Format f, Ergebnis e) throws IOException {
        textAngaben(textAnalyse(q, n), f, e);
    }

    /** Zeichensatz, BOM und Zeilenende; Angabe im Dokument vor Bytemuster. */
    private static void textAngaben(TextAnalyse t, Format f, Ergebnis e) {
        String angabe = angegebenerZeichensatz(t, f);
        String zeichensatz = t.zeichensatz();
        if (angabe != null) {
            String kanonisch = kanonisch(angabe);
            if (kanonisch == null) {
                e.befund(Meldung.ZEICHENSATZ_UNBEKANNT, angabe);
                kanonisch = angabe;
            } else {
                widerspruch(t, kanonisch, e);
            }
            zeichensatz = kanonisch;
        } else if (f == Format.XML || f == Format.GPX) {
            // XML ohne Angabe: UTF-8 (oder UTF-16 nach BOM)
            zeichensatz = t.hatBom() ? t.bomZeichensatz() : "UTF-8";
            widerspruch(t, zeichensatz, e);
        }
        if (!t.vollstaendig()) {
            e.befund(Meldung.ZEICHENSATZ_TEILWEISE, t.geprueft());
        }
        e.wert("zeichensatz", zeichensatz);
        e.wert("bom", t.hatBom());
        e.wert("zeilenende", t.zeilenende());
    }

    /**
     * Zeichensatz laut Dokument: XML-Deklaration, HTML-meta, RTF-Codepage.
~');
  teil(q'~     * Bewusst if statt switch: Ein switch ueber ein Enum erzeugt eine
     * synthetische Klasse (Erkennung$1), die die OJVM nicht ablegen kann
     * (Installation Stufe 3a); SqlExport prueft das.
     */
    private static String angegebenerZeichensatz(TextAnalyse t, Format f) {
        String a = t.anfang();
        Matcher m;
        if (f == Format.XML || f == Format.GPX) {
            m = XML_ENCODING.matcher(a);
            return m.find() ? m.group(1) : null;
        }
        if (f == Format.HTML) {
            m = XML_ENCODING.matcher(a);
            if (m.find()) {
                return m.group(1);
            }
            m = HTML_CHARSET.matcher(a);
            return m.find() ? m.group(1) : null;
        }
        if (f == Format.RTF) {
            m = RTF_CODEPAGE.matcher(a);
            if (m.find()) {
                return "windows-" + m.group(1);
            }
            if (a.startsWith("{\\rtf1\\mac")) {
                return "x-MacRoman";
            }
            if (a.startsWith("{\\rtf1\\pca")) {
                return "IBM850";
            }
            if (a.startsWith("{\\rtf1\\pc")) {
                return "IBM437";
            }
            return "windows-1252";
        }
        return null;
    }

    /** Kanonischer Java-Name oder null, wenn Java den Zeichensatz nicht kennt. */
    static String kanonisch(String name) {
        try {
            return Charset.forName(name).name();
        } catch (RuntimeException e) {
            return null;
        }
    }

    /** Prueft eine Zeichensatz-Angabe gegen das Bytemuster. */
    private static void widerspruch(TextAnalyse t, String angabe, Ergebnis e) {
        if (t.hatBom() && !t.bomZeichensatz().equalsIgnoreCase(angabe)) {
            e.befund(Meldung.ZEICHENSATZ_WIDERSPRUCH, angabe, "BOM " + t.bomZeichensatz());
            return;
        }
        if (t.hatBom()) {
            return;
        }
        boolean utf8Angabe = angabe.equalsIgnoreCase("UTF-8");
        boolean einByte = angabe.equalsIgnoreCase("ISO-8859-1") || angabe.equalsIgnoreCase("US-ASCII")
                || angabe.toLowerCase(Locale.ROOT).startsWith("windows-");
        if (utf8Angabe && !t.utf8Gueltig()) {
            e.befund(Meldung.ZEICHENSATZ_WIDERSPRUCH, angabe, "kein gueltiges UTF-8");
        } else if (einByte && t.utf8Gueltig() && t.mehrbyte() > 0) {
            e.befund(Meldung.ZEICHENSATZ_WIDERSPRUCH, angabe, "Inhalt ist gueltiges UTF-8");
        } else if (angabe.equalsIgnoreCase("ISO-8859-1") && t.c1() > 0) {
            e.befund(Meldung.STEUERZEICHEN_C1);
        }
    }

    // ------------------------------------------------------------ Helfer

    /** Erste Byte sehen nach Text aus (fuer Signaturen in Textform)? */
    private static boolean kopfIstTextartig(byte[] k) {
        TextAnalyse t = TextAnalyse.pruefen(k, k.length, false);
        return t.istText();
    }

    private static String ohneLeerraum(String s) {
        int i = 0;
        while (i < s.length() && Character.isWhitespace(s.charAt(i))) {
            i++;
        }
        return s.substring(i);
    }

    private static boolean leerzeichen(byte b) {
        return b == ' ' || b == '\t' || b == '\n' || b == '\r';
    }

    static boolean beginnt(byte[] k, String s) {
        if (k.length < s.length()) {
            return false;
        }
        for (int i = 0; i < s.length(); i++) {
            if (k[i] != (byte) s.charAt(i)) {
                return false;
            }
        }
        return true;
    }

    static boolean beginnt(byte[] k, int... werte) {
        if (k.length < werte.length) {
            return false;
        }
        for (int i = 0; i < werte.length; i++) {
            if ((k[i] & 0xFF) != (werte[i] & 0xFF)) {
                return false;
            }
        }
        return true;
    }

    static String ascii(byte[] k, int von, int n) {
        if (von + n > k.length) {
            return "";
        }
        return new String(k, von, n, StandardCharsets.ISO_8859_1);
    }

    static long le32(byte[] k, int p) {
        return (k[p] & 0xFFL) | (k[p + 1] & 0xFFL) << 8 | (k[p + 2] & 0xFFL) << 16 | (k[p + 3] & 0xFFL) << 24;
    }

    static long be32(byte[] k, int p) {
        return (k[p] & 0xFFL) << 24 | (k[p + 1] & 0xFFL) << 16 | (k[p + 2] & 0xFFL) << 8 | (k[p + 3] & 0xFFL);
    }

    static int le16(byte[] k, int p) {
        return (k[p] & 0xFF) | (k[p + 1] & 0xFF) << 8;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/erkennung/Erkennung: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/TiffStruktur  (nutzt Quelle, Metadatenfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/TiffStruktur" AS
package com.dan.ordx.metadaten;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;

/**
 * Daten im Aufbau von TIFF (ab 0.7.0): ein EXIF-Block aus JPEG (APP1) oder
 * PNG (eXIf) oder eine ganze TIFF-Datei. Liest Kopf und Verzeichnisse; die
 * Werte der Eintraege kommen als Byte in der Reihenfolge der Quelle.
 * Werte ueber 1 MB und Eintraege mit unbekanntem Typ bleiben ohne Wert
 * (wert == null). Jeder Verweis muss im Block liegen.
 */
final class TiffStruktur {

    static final int GRENZE_WERT = 1 << 20;
    static final int GRENZE_FELDER = 1000;

    static final int EXIF = 34665;
    static final int GPS = 34853;
    static final int INTEROP = 40965;
    static final int XMP = 700;
    static final int IPTC = 33723;
    static final int PHOTOSHOP = 34377;

    /** Ein Eintrag eines Verzeichnisses. */
    static final class Feld {
        final int tag;
        final int typ;
        final long anzahl;
        final byte[] wert;
        final boolean be;

        Feld(int tag, int typ, long anzahl, byte[] wert, boolean be) {
            this.tag = tag;
            this.typ = typ;
            this.anzahl = anzahl;
            this.wert = wert;
            this.be = be;
        }

        int groesse() {
            return groesseVon(typ);
        }

        /** Anzahl der Werte, die wirklich da sind. */
        int werte() {
            int g = groesse();
            return wert == null || g == 0 ? 0 : wert.length / g;
        }

        /** Ganze Zahl Nummer i (BYTE, SHORT, LONG, UNDEFINED ohne, SBYTE, SSHORT, SLONG mit Vorzeichen). */
        long zahl(int i) {
            int g = groesse();
            int p = i * g;
            switch (typ) {
                case 1: case 2: case 7:
                    return wert[p] & 0xFF;
                case 6:
                    return wert[p];
                case 3:
                    return u16(wert, p, be);
                case 8:
                    return (short) u16(wert, p, be);
                case 4: case 13:
                    return u32(wert, p, be);
                case 9:
                    return (int) u32(wert, p, be);
                default:
                    throw new IllegalStateException("kein ganzzahliger Typ " + typ);
            }
        }

        boolean ganz() {
            return typ == 1 || typ == 3 || typ == 4 || typ == 6 || typ == 7 || typ == 8 || typ == 9 || typ == 13;
        }

        boolean bruch() {
            return typ == 5 || typ == 10;
        }

        /** Bruch Nummer i: {Zaehler, Nenner}. */
        long[] bruch(int i) {
            int p = i * 8;
            if (typ == 5) {
                return new long[] {u32(wert, p, be), u32(wert, p + 4, be)};
            }
            return new long[] {(int) u32(wert, p, be), (int) u32(wert, p + 4, be)};
        }

        /** ASCII-Text: Teile zwischen NUL mit ", " verbunden, Rand ohne Leerzeichen. */
        String text() {
            if (wert == null) {
                return null;
            }
            StringBuilder sb = new StringBuilder();
            int a = 0;
            for (int i = 0; i <= wert.length; i++) {
                if (i == wert.length || wert[i] == 0) {
                    String t = zeichen(wert, a, i - a).trim();
                    if (t.length() > 0) {
                        sb.append(sb.length() > 0 ? ", " : "").append(t);
                    }
                    a = i + 1;
                }
            }
            return sb.toString();
        }
    }

    /** Ein Verzeichnis (IFD). */
    static final class Verzeichnis {
        final long versatz;
        final List<Feld> felder = new ArrayList<Feld>();
        long naechstes;

        Verzeichnis(long versatz) {
            this.versatz = versatz;
        }

        Feld feld(int tag) {
            for (Feld f : felder) {
                if (f.tag == tag) {
                    return f;
                }
            }
            return null;
        }
    }

    final Quelle q;
    final long basis;
    final long laenge;
    final boolean be;
    final long erstes;

    private TiffStruktur(Quelle q, long basis, long laenge, boolean be, long erstes) {
        this.q = q;
        this.basis = basis;
        this.laenge = laenge;
        this.be = be;
        this.erstes = erstes;
    }

    static TiffStruktur oeffnen(Quelle q, long basis, long laenge) throws Metadatenfehler, IOException {
        byte[] k = q.bytes(basis, 8);
        if (k.length < 8 || laenge < 8) {
            throw new Metadatenfehler("TIFF-Kopf zu kurz");
        }
        boolean be;
        if (k[0] == 'I' && k[1] == 'I') {
            be = false;
        } else if (k[0] == 'M' && k[1] == 'M') {
            be = true;
        } else {
            throw new Metadatenfehler("ohne TIFF-Kopf (II oder MM)");
        }
        if (u16(k, 2, be) != 42) {
            throw new Metadatenfehler("TIFF-Kennung " + u16(k, 2, be) + " statt 42");
        }
        return new TiffStruktur(q, basis, laenge, be, u32(k, 4, be));
    }

    /** Liest das Verzeichnis ab versatz (vom Anfang des Blocks). */
    Verzeichnis lesen(long versatz) throws Metadatenfehler, IOException {
        if (versatz < 8 || versatz + 2 > laenge) {
            throw new Metadatenfehler("Verzeichnis bei " + versatz + " ausserhalb des Blocks (" + laenge + " Byte)");
        }
        int n = u16(q.bytes(basis + versatz, 2), 0, be);
        if (n == 0 || n > GRENZE_FELDER) {
            throw new Metadatenfehler("Verzeichnis bei " + versatz + " mit " + n + " Eintraegen");
        }
        if (versatz + 2 + 12L * n > laenge) {
            throw new Metadatenfehler("Verzeichnis bei " + versatz + " reicht ueber das Ende des Blocks");
        }
        byte[] e = q.bytes(basis + versatz + 2, 12 * n + 4);
        Verzeichnis v = new Verzeichnis(versatz);
        for (int i = 0; i < n; i++) {
            int p = 12 * i;
            int tag = u16(e, p, be);
            int typ = u16(e, p + 2, be);
            long anzahl = u32(e, p + 4, be);
            int g = groesseVon(typ);
            byte[] wert = null;
            if (g > 0 && anzahl > 0 && anzahl <= GRENZE_WERT / g) {
                int gesamt = (int) (anzahl * g);
                if (gesamt <= 4) {
                    wert = new byte[gesamt];
                    System.arraycopy(e, p + 8, wert, 0, gesamt);
                } else {
                    long ort = u32(e, p + 8, be);
                    if (ort + gesamt <= laenge) {
                        wert = q.bytes(basis + ort, gesamt);
                        if (wert.length < gesamt) {
                            wert = null;
                        }
                    }
                }
            }
            v.felder.add(new Feld(tag, typ, anzahl, wert, be));
        }
        v.naechstes = e.length >= 12 * n + 4 ? u32(e, 12 * n, be) : 0;
        return v;
    }

    /** Unterverzeichnis, auf das ein Eintrag zeigt (EXIF, GPS, Interoperabilitaet); null, wenn keins. */
    Verzeichnis unter(Verzeichnis v, int tag) throws Metadatenfehler, IOException {
        Feld f = v == null ? null : v.feld(tag);
        if (f == null) {
            return null;
        }
        if (!f.ganz() || f.werte() < 1) {
            throw new Metadatenfehler("Verweis " + tag + " ohne Wert");
        }
        long ort = f.zahl(0);
        if (ort == v.versatz) {
            throw new Metadatenfehler("Verweis " + tag + " zeigt auf sein eigenes Verzeichnis");
        }
        return lesen(ort);
    }

    static int groesseVon(int typ) {
        switch (typ) {
            case 1: case 2: case 6: case 7:
                return 1;
            case 3: case 8:
                return 2;
            case 4: case 9: case 11: case 13:
                return 4;
            case 5: case 10: case 12:
                return 8;
            default:
                return 0;
        }
    }

    static int u16(byte[] b, int p, boolean be) {
        int a = b[p] & 0xFF;
        int c = b[p + 1] & 0xFF;
        return be ? (a << 8) | c : (c << 8) | a;
    }

    static long u32(byte[] b, int p, boolean be) {
        long a = b[p] & 0xFF;
        long c = b[p + 1] & 0xFF;
        long d = b[p + 2] & 0xFF;
        long e = b[p + 3] & 0xFF;
        return be ? (a << 24) | (c << 16) | (d << 8) | e : (e << 24) | (d << 16) | (c << 8) | a;
    }

    /** Text aus Byte: UTF-8, wenn die Byte gueltiges UTF-8 sind, sonst ISO-8859-1. */
    static String zeichen(byte[] b, int off, int len) {
        try {
            return StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(b, off, len)).toString();
        } catch (CharacterCodingException e) {
            return new String(b, off, len, StandardCharsets.ISO_8859_1);
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/TiffStruktur: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/ExifDokument  (nutzt TiffStruktur, Metadatenfehler, Xmltext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/ExifDokument" AS
package com.dan.ordx.metadaten;

import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.util.List;

/**
 * EXIF als Dokument nach Oracles Schema exif (ab 0.7.0): exifMetadata mit
 * TiffIfd, ExifIfd, GpsIfd und InteroperabilityIfd, je Feld das Attribut tag.
 *
 * Gelesen wird, was Oracle las: alle Felder des Schemas ausser denen, die das
 * Schema selbst als nicht gelesen nennt (TransferFunction, WhitePoint,
 * PrimaryChromaticities, YCbCrCoefficients, ReferenceBlackWhite,
 * StripOffsets, RowsPerStrip, StripByteCounts, JPEGInterchangeFormat(Length),
 * ISOSpeedRatings, OECF, SubjectArea, MakerNote, SpatialFrequencyResponse,
 * SubjectLocation, CFAPattern, DeviceSettingDescription, ImageUniqueID) und
 * ohne die Platzhalter TiffField1 usw. Aufzaehlungen werden zum Wort des
 * Schemas. Ein Wert, den das Schema nicht zulaesst (ein Code ohne Wort,
 * eine Breite ueber 90 Grad, ein Datum, das keins ist), fehlt im Dokument
 * und wird zum Hinweis ORDX-0810. Zahlen aus Bruechen: Dezimalzahl mit
 * hoechstens 6 Nachkommastellen, kaufmaennisch gerundet, ohne Nullen am Ende.
 */
final class ExifDokument {

    static final String NS = "http://xmlns.oracle.com/ord/meta/exif";

    private static final int GANZ_POS = 1;
    private static final int GANZ_NN = 2;
    private static final int TEXT = 3;
    private static final int REAL_NN = 4;
    private static final int REAL = 5;
    private static final int ZEIT = 6;
    private static final int DATUM = 7;
    private static final int UHRZEIT = 8;
    private static final int AUSWAHL = 9;
    private static final int BITS = 10;
    private static final int YCBCR = 11;
    private static final int BLITZ = 12;
    private static final int VERSION = 13;
    private static final int KOMPONENTEN = 14;
    private static final int KODIERT = 15;
    private static final int SUBSEC = 16;
    private static final int REF = 17;
    private static final int GRAD = 18;
    private static final int PEILUNG = 19;
    private static final int GPSVERSION = 20;
    private static final int SZENE = 21;
    private static final int ABSTAND = 22;
    private static final int TEXTAUSWAHL = 23;

    /** Ein Feld des Schemas: Name, Tag, Art und bei Aufzaehlungen Codes und Woerter. */
    static final class Regel {
        final String name;
        final int tag;
        final int art;
        final long[] codes;
        final String[] woerter;
        final int grenze;

        Regel(String name, int tag, int art, long[] codes, String[] woerter, int grenze) {
            this.name = name;
            this.tag = tag;
            this.art = art;
            this.codes = codes;
            this.woerter = woerter;
            this.grenze = grenze;
        }
    }

    private static Regel r(String name, int tag, int art) {
        return new Regel(name, tag, art, null, null, 0);
    }

    private static Regel grad(String name, int tag, int grenze) {
        return new Regel(name, tag, GRAD, null, null, grenze);
    }

    private static Regel w(String name, int tag, long[] codes, String... woerter) {
        return new Regel(name, tag, AUSWAHL, codes, woerter, 0);
    }

    /** Aufzaehlung mit den Codes 0, 1, 2 ... */
    private static Regel w0(String name, int tag, String... woerter) {
        long[] c = new long[woerter.length];
        for (int i = 0; i < c.length; i++) {
            c[i] = i;
        }
        return w(name, tag, c, woerter);
    }

    /** Aufzaehlung ueber ein ASCII-Zeichen (GPS-Referenzen); codes = Zeichen. */
    private static Regel ref(String name, int tag, String zeichen, String... woerter) {
        long[] c = new long[zeichen.length()];
        for (int i = 0; i < c.length; i++) {
            c[i] = zeichen.charAt(i);
        }
        return new Regel(name, tag, REF, c, woerter, 0);
    }

    private static long[] c(long... w) {
        return w;
    }

    private static final Regel[] TIFF_IFD = {
        r("ImageWidth", 256, GANZ_POS),
        r("ImageLength", 257, GANZ_POS),
        r("BitsPerSample", 258, BITS),
        w("Compression", 259, c(1, 6, 7), "uncompressed", "JPEG", "JPEG"),
        w("PhotometricInterpretation", 262, c(2, 6), "RGB", "YCbCr"),
        w("Orientation", 274, c(1, 2, 3, 4, 5, 6, 7, 8), "top left", "top right", "bottom right", "bottom left",
          "left top", "right top", "right bottom", "left bottom"),
        r("SamplesPerPixel", 277, GANZ_POS),
        w("PlanarConfiguration", 284, c(1, 2), "chunky", "planar"),
        r("YCbCrSubSampling", 530, YCBCR),
        w("YCbCrPositioning", 531, c(1, 2), "centered", "co-sited"),
        r("XResolution", 282, REAL_NN),
        r("YResolution", 283, REAL_NN),
        w("ResolutionUnit", 296, c(2, 3), "inches", "centimeters"),
        r("DateTime", 306, ZEIT),
        r("ImageDescription", 270, TEXT),
        r("Make", 271, TEXT),
        r("Model", 272, TEXT),
        r("Software", 305, TEXT),
        r("Artist", 315, TEXT),
        r("Copyright", 33432, TEXT),
    };

    private static final Regel[] EXIF_IFD = {
        r("ExifVersion", 36864, VERSION),
        r("FlashpixVersion", 40960, VERSION),
        w("ColorSpace", 40961, c(1, 65535), "sRGB", "Uncalibrated"),
        r("ComponentsConfiguration", 37121, KOMPONENTEN),
        r("CompressedBitsPerPixel", 37122, REAL_NN),
        r("PixelXDimension", 40962, GANZ_NN),
        r("PixelYDimension", 40963, GANZ_NN),
        r("UserComment", 37510, KODIERT),
        r("RelatedSoundFile", 40964, TEXT),
        r("DateTimeOriginal", 36867, ZEIT),
        r("DateTimeDigitized", 36868, ZEIT),
        r("SubSecTime", 37520, SUBSEC),
        r("SubSecTimeOriginal", 37521, SUBSEC),
        r("SubSecTimeDigitized", 37522, SUBSEC),
        r("ExposureTime", 33434, REAL_NN),
        r("FNumber", 33437, REAL_NN),
        w0("ExposureProgram", 34850, "Not defined", "Manual", "Normal program", "Aperture priority",
           "Shutter priority", "Creative program", "Action program", "Portrait mode", "Landscape mode"),
        r("SpectralSensitivity", 34852, TEXT),
        r("ShutterSpeedValue", 37377, REAL),
        r("ApertureValue", 37378, REAL_NN),
        r("BrightnessValue", 37379, REAL),
        r("ExposureBiasValue", 37380, REAL),
        r("MaxApertureValue", 37381, REAL_NN),
        r("SubjectDistance", 37382, ABSTAND),
        w("MeteringMode", 37383, c(0, 1, 2, 3, 4, 5, 6, 255), "unknown", "Average", "Center Weighted Average",
          "Spot", "MultiSpot", "Pattern", "Partial", "other"),
        w("LightSource", 37384, c(0, 1, 2, 3, 4, 9, 10, 11, 12, 13, 14, 17, 18, 19, 20, 21, 22, 23, 24, 255),
          "unknown", "Daylight", "Fluorescent", "Tungsten", "Flash", "Fine weather", "Cloudy weather", "Shade",
          "Daylight fluorescent", "Day white fluorescent", "Cool white fluorescent", "Standard light A",
          "Standard light B", "Standard light C", "D55", "D65", "D75", "D50", "ISO studio tungsten",
          "other light source"),
        r("Flash", 37385, BLITZ),
        r("FocalLength", 37386, REAL_NN),
        r("FlashEnergy", 41483, REAL_NN),
        r("FocalPlaneXResolution", 41486, REAL_NN),
        r("FocalPlaneYResolution", 41487, REAL_NN),
        w("FocalPlaneResolutionUnit", 41488, c(2, 3), "inches", "centimeters"),
        r("ExposureIndex", 41493, REAL_NN),
        w("SensingMethod", 41495, c(1, 2, 3, 4, 5, 7, 8), "Not defined", "One-chip color area",
          "Two-chip color area", "Three-chip color area", "Color-sequential area", "Trilinear",
          "Color sequential linear"),
        w0("FileSource", 41728, "others", "scanner of transparent type", "scanner of reflex type", "DSC"),
        r("SceneType", 41729, SZENE),
        w0("CustomRendered", 41985, "Normal process", "Custom process"),
        w0("ExposureMode", 41986, "Auto exposure", "Manual exposure", "Auto bracket"),
        w0("WhiteBalance", 41987, "Auto", "Manual"),
        r("DigitalZoomRatio", 41988, REAL_NN),
        r("FocalLengthIn35mmFilm", 41989, GANZ_POS),
        w0("SceneCaptureType", 41990, "Standard", "Landscape", "Portrait", "Night scene"),
        w0("GainControl", 41991, "None", "Low gain up", "High gain up", "Low gain down", "High gain down"),
        w0("Contrast", 41992, "Normal", "Soft", "Hard"),
        w0("Saturation", 41993, "Normal", "Low saturation", "High saturation"),
        w0("Sharpness", 41994, "Normal", "Soft", "Hard"),
        w0("SubjectDistanceRange", 41996, "unknown", "Macro", "Close view", "Distant view"),
        r("Gamma", 42240, REAL_NN),
    };

    private static final Regel[] GPS_IFD = {
        r("GPSVersionID", 0, GPSVERSION),
        ref("GPSLatitudeRef", 1, "NS", "North latitude", "South latitude"),
        grad("GPSLatitude", 2, 90),
        ref("GPSLongitudeRef", 3, "EW", "East longitude", "West longitude"),
        grad("GPSLongitude", 4, 180),
        w0("GPSAltitudeRef", 5, "Sea level", "Sea level reference"),
        r("GPSAltitude", 6, REAL_NN),
        r("GPSTimeStamp", 7, UHRZEIT),
        r("GPSSatellites", 8, TEXT),
        ref("GPSStatus", 9, "AV", "Measurement in progress", "Measurement interoperability"),
        ref("GPSMeasureMode", 10, "23", "2-dimensional measurement", "3-dimensional measurement"),
        r("GPSDOP", 11, REAL_NN),
        ref("GPSSpeedRef", 12, "KMN", "Kilometers per hour", "Miles per hour", "Knots"),
        r("GPSSpeed", 13, REAL_NN),
        ref("GPSTrackRef", 14, "TM", "True direction", "Magnetic direction"),
        r("GPSTrack", 15, PEILUNG),
        ref("GPSImgDirectionRef", 16, "TM", "True direction", "Magnetic direction"),
        r("GPSImgDirection", 17, PEILUNG),
        r("GPSMapDatum", 18, TEXT),
        ref("GPSDestLatitudeRef", 19, "NS", "North latitude", "South latitude"),
        grad("GPSDestLatitude", 20, 90),
        ref("GPSDestLongitudeRef", 21, "EW", "East longitude", "West longitude"),
        grad("GPSDestLongitude", 22, 180),
        ref("GPSDestBearingRef", 23, "TM", "True direction", "Magnetic direction"),
        r("GPSDestBearing", 24, PEILUNG),
        ref("GPSDestDistanceRef", 25, "KMN", "Kilometers", "Miles", "Knots"),
        r("GPSDestDistance", 26, REAL_NN),
        r("GPSProcessingMethod", 27, KODIERT),
        r("GPSAreaInformation", 28, KODIERT),
        r("GPSDateStamp", 29, DATUM),
        w0("GPSDifferential", 30, "Measurement without differential correction", "Differential correction applied"),
    };

    private static final Regel[] INTEROP_IFD = {
        new Regel("InteroperabilityIndex", 1, TEXTAUSWAHL, null, new String[] {"R98", "THM", "R03"}, 0),
    };

    private ExifDokument() {
    }

    /**
     * Das Dokument zu einem Block im Aufbau von TIFF; null, wenn kein Feld
     * des Schemas vorkommt. Kaputte Unterverzeichnisse kommen in fehler, der
     * Rest wird trotzdem gelesen.
     */
    static String dokument(TiffStruktur t, TiffStruktur.Verzeichnis ifd0, List<String> hinweise,
                           List<String> fehler) throws IOException {
        TiffStruktur.Verzeichnis exif = null;
        TiffStruktur.Verzeichnis gps = null;
        TiffStruktur.Verzeichnis interop = null;
        try {
            exif = t.unter(ifd0, TiffStruktur.EXIF);
        } catch (Metadatenfehler f) {
            fehler.add("EXIF-Verzeichnis: " + f.getMessage());
        }
        try {
            gps = t.unter(ifd0, TiffStruktur.GPS);
        } catch (Metadatenfehler f) {
            fehler.add("GPS-Verzeichnis: " + f.getMessage());
        }
        try {
            interop = t.unter(exif, TiffStruktur.INTEROP);
        } catch (Metadatenfehler f) {
            fehler.add("Interoperabilitaets-Verzeichnis: " + f.getMessage());
        }
        StringBuilder sb = new StringBuilder(2048);
        int n = 0;
        n += teil(sb, "TiffIfd", null, ifd0, TIFF_IFD, hinweise);
        n += teil(sb, "ExifIfd", "34665", exif, EXIF_IFD, hinweise);
        n += teil(sb, "GpsIfd", "34853", gps, GPS_IFD, hinweise);
        n += teil(sb, "InteroperabilityIfd", "40965", interop, INTEROP_IFD, hinweise);
        if (n == 0) {
            return null;
        }
        return "<exifMetadata xmlns=\"" + NS + "\">\n" + sb + "</exifMetadata>\n";
    }

    private static int teil(StringBuilder sb, String name, String tag, TiffStruktur.Verzeichnis v, Regel[] regeln,
                            List<String> hinweise) {
        if (v == null) {
            return 0;
        }
        StringBuilder t = new StringBuilder();
        int n = 0;
        for (Regel r : regeln) {
            TiffStruktur.Feld f = v.feld(r.tag);
            if (f == null) {
                continue;
            }
            if (f.wert == null) {
                hinweise.add("EXIF " + r.name + ": Wert nicht lesbar (Typ " + f.typ + ", " + f.anzahl + " Werte)");
                continue;
            }
            try {
                if (r.art == BLITZ) {
                    if (blitz(t, f)) {
                        n++;
                    }
                    continue;
                }
                String w = wert(r, f);
                if (w != null) {
                    Xmltext.element(t, "    ", r.name, Integer.toString(r.tag), w);
                    n++;
                }
            } catch (Ausgelassen a) {
                hinweise.add("EXIF " + r.name + ": " + a.getMessage());
            } catch (RuntimeException e) {
                hinweise.add("EXIF " + r.name + ": Typ " + f.typ + " passt nicht");
            }
        }
        if (n > 0) {
            sb.append("  <").append(name);
            if (tag != null) {
                sb.append(" tag=\"").append(tag).append('"');
            }
            sb.append(">\n").append(t).append("  </").append(name).append(">\n");
        }
        return n;
    }

    /** Wert ist da, aber das Schema laesst ihn nicht zu. */
    static final class Ausgelassen extends Exception {
        private static final long serialVersionUID = 1L;

        Ausgelassen(String text) {
            super(text);
        }
    }

    /** Text des Elements; null = still weglassen (leer, unbekannt). */
    private static String wert(Regel r, TiffStruktur.Feld f) throws Ausgelassen {
        int a = r.art;
        if (a == GANZ_POS || a == GANZ_NN) {
            long v = ganz(f);
            if (v == 0 && r.art == GANZ_POS) {
                return null;
            }
            if (v < 0) {
                throw new Ausgelassen(v + " ist negativ");
            }
            return Long.toString(v);
        }
        if (a == TEXT) {
            String s = f.text();
            return s == null || s.isEmpty() ? null : s;
        }
        if (a == REAL_NN || a == REAL || a == PEILUNG) {
            BigDecimal v = real(f, 0);
            if (v == null) {
                return null;
            }
            if (r.art != REAL && v.signum() < 0) {
                throw new Ausgelassen(dezimal(v) + " ist negativ");
            }
            if (r.art == PEILUNG && v.compareTo(BigDecimal.valueOf(360)) >= 0) {
                throw new Ausgelassen(dezimal(v) + " Grad (das Schema erlaubt 0 bis unter 360)");
            }
            return dezimal(v);
        }
        if (a == ZEIT) {
            return zeit(f.text());
        }
        if (a == DATUM) {
            return datum(f.text());
        }
        if (a == UHRZEIT) {
            return uhrzeit(f);
        }
        if (a == AUSWAHL) {
            long v = ganz(f);
            return wort(r, v, Long.toString(v));
        }
        if (a == REF) {
            String s = f.text();
            if (s == null || s.isEmpty()) {
                return null;
            }
            return wort(r, s.charAt(0), "\"" + s + "\"");
        }
        if (a == TEXTAUSWAHL) {
            String s = f.text();
            if (s == null || s.isEmpty()) {
                return null;
            }
            for (String x : r.woerter) {
                if (x.equals(s)) {
                    return s;
                }
            }
            throw new Ausgelassen("\"" + s + "\" (das Schema kennt " + String.join(", ", r.woerter) + ")");
        }
        if (a == BITS) {
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < f.werte(); i++) {
                b.append(i > 0 ? "," : "").append(f.zahl(i));
            }
            String s = b.toString();
            if (s.equals("8,8,8") || s.equals("16,16,16")) {
                return s;
            }
            throw new Ausgelassen(s + " (das Schema kennt 8,8,8 und 16,16,16)");
        }
        if (a == YCBCR) {
            if (f.werte() < 2) {
                throw new Ausgelassen("zwei Werte erwartet");
            }
            long h = f.zahl(0);
            long v = f.zahl(1);
            if (h == 2 && v == 1) {
                return "4:2:2";
            }
            if (h == 2 && v == 2) {
                return "4:2:0";
            }
            throw new Ausgelassen(h + "," + v + " (das Schema kennt 4:2:2 und 4:2:0)");
        }
        if (a == VERSION) {
            StringBuilder b = new StringBuilder();
            boolean druckbar = true;
            for (int i = 0; i < f.wert.length; i++) {
                int c = f.wert[i] & 0xFF;
                if (c == 0) {
                    break;
                }
                druckbar &= c >= 0x20 && c < 0x7F;
                b.append((char) c);
            }
            if (!druckbar) {
                b.setLength(0);
                for (int i = 0; i < f.wert.length; i++) {
                    b.append(i > 0 ? "." : "").append(f.wert[i] & 0xFF);
                }
            }
            return b.length() == 0 ? null : b.toString();
        }
        if (a == KOMPONENTEN) {
            String[] namen = {"", "Y", "Cb", "Cr", "R", "G", "B"};
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < f.wert.length; i++) {
                int c = f.wert[i] & 0xFF;
                if (c >= namen.length) {
                    throw new Ausgelassen("Komponente " + c + " gibt es nicht");
                }
                b.append(namen[c]);
            }
            return b.length() == 0 ? null : b.toString();
        }
        if (a == KODIERT) {
            return kodiert(f);
        }
        if (a == SUBSEC) {
            String s = f.text();
            if (s == null || s.isEmpty()) {
                return null;
            }
            if (!s.matches("[0-9]+")) {
                throw new Ausgelassen("\"" + s + "\" ist keine Zahl");
            }
            return s;
        }
        if (a == GRAD) {
            return grad(r, f);
        }
        if (a == GPSVERSION) {
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < f.wert.length; i++) {
                b.append(i > 0 ? "." : "").append(f.wert[i] & 0xFF);
            }
            return b.toString();
        }
        if (a == SZENE) {
            long v = ganz(f);
            return v == 1 ? "directly photographed" : Long.toString(v);
        }
        if (a == ABSTAND) {
            if (!f.bruch() || f.werte() < 1) {
                throw new Ausgelassen("Typ " + f.typ + " statt RATIONAL");
            }
            long[] b = f.bruch(0);
            if (b[0] == 0xFFFFFFFFL) {
                return "infinity";
            }
            if (b[0] == 0) {
                return "unknown";
            }
            if (b[1] == 0) {
                throw new Ausgelassen("Nenner 0");
            }
            return dezimal(BigDecimal.valueOf(b[0]).divide(BigDecimal.valueOf(b[1]), 10, RoundingMode.HALF_UP));
        }
        throw new IllegalStateException("Art " + r.art);
    }

    private static String wort(Regel r, long code, String anzeige) throws Ausgelassen {
        for (int i = 0; i < r.codes.length; i++) {
            if (r.codes[i] == code) {
~');
  teil(q'~                return r.woerter[i];
            }
        }
        StringBuilder m = new StringBuilder();
        for (String x : r.woerter) {
            if (m.indexOf(x) < 0) {
                m.append(m.length() > 0 ? ", " : "").append(x);
            }
        }
        throw new Ausgelassen(anzeige + " (das Schema kennt " + m + ")");
    }

    private static long ganz(TiffStruktur.Feld f) throws Ausgelassen {
        if (!f.ganz() || f.werte() < 1) {
            throw new Ausgelassen("Typ " + f.typ + " statt ganzer Zahl");
        }
        return f.zahl(0);
    }

    /** Wert i als Dezimalzahl: aus einem Bruch oder einer ganzen Zahl; null bei 0/0. */
    private static BigDecimal real(TiffStruktur.Feld f, int i) throws Ausgelassen {
        if (f.werte() <= i) {
            throw new Ausgelassen("zu wenige Werte");
        }
        if (f.ganz()) {
            return BigDecimal.valueOf(f.zahl(i));
        }
        if (!f.bruch()) {
            throw new Ausgelassen("Typ " + f.typ + " statt RATIONAL");
        }
        long[] b = f.bruch(i);
        if (b[1] == 0) {
            if (b[0] == 0) {
                return null;
            }
            throw new Ausgelassen(b[0] + "/0");
        }
        return BigDecimal.valueOf(b[0]).divide(BigDecimal.valueOf(b[1]), 10, RoundingMode.HALF_UP);
    }

    /** Dezimalzahl mit hoechstens 6 Nachkommastellen, kaufmaennisch gerundet, ohne Nullen am Ende. */
    static String dezimal(BigDecimal v) {
        BigDecimal r = v.setScale(6, RoundingMode.HALF_UP);
        if (r.signum() == 0) {
            return "0";
        }
        return r.stripTrailingZeros().toPlainString();
    }

    private static String grad(Regel r, TiffStruktur.Feld f) throws Ausgelassen {
        BigDecimal g = real(f, 0);
        if (g == null) {
            return null;
        }
        if (f.werte() >= 2) {
            BigDecimal m = real(f, 1);
            if (m != null) {
                g = g.add(m.divide(BigDecimal.valueOf(60), 12, RoundingMode.HALF_UP));
            }
        }
        if (f.werte() >= 3) {
            BigDecimal s = real(f, 2);
            if (s != null) {
                g = g.add(s.divide(BigDecimal.valueOf(3600), 12, RoundingMode.HALF_UP));
            }
        }
        if (g.signum() < 0 || g.compareTo(BigDecimal.valueOf(r.grenze)) > 0) {
            throw new Ausgelassen(dezimal(g) + " Grad (das Schema erlaubt 0 bis " + r.grenze + ")");
        }
        return dezimal(g);
    }

    /** "JJJJ:MM:TT hh:mm:ss" als xsd:dateTime; leer oder nur Nullen: unbekannt. */
    static String zeit(String s) throws Ausgelassen {
        if (s == null || s.replace(" ", "").replace(":", "").replace("0", "").isEmpty()) {
            return null;
        }
        if (!s.matches("[0-9]{4}:[0-9]{2}:[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}")) {
            throw new Ausgelassen("\"" + s + "\" ist keine Zeit nach EXIF (JJJJ:MM:TT hh:mm:ss)");
        }
        String d = datumTeil(s.substring(0, 10), s);
        int h = Integer.parseInt(s.substring(11, 13));
        int m = Integer.parseInt(s.substring(14, 16));
        int x = Integer.parseInt(s.substring(17, 19));
        if (h > 23 || m > 59 || x > 59) {
            throw new Ausgelassen("\"" + s + "\" ist keine gueltige Uhrzeit");
        }
        return d + "T" + s.substring(11, 19);
    }

    /** "JJJJ:MM:TT" als xsd:date. */
    static String datum(String s) throws Ausgelassen {
        if (s == null || s.replace(" ", "").replace(":", "").replace("0", "").isEmpty()) {
            return null;
        }
        if (!s.matches("[0-9]{4}:[0-9]{2}:[0-9]{2}")) {
            throw new Ausgelassen("\"" + s + "\" ist kein Datum nach EXIF (JJJJ:MM:TT)");
        }
        return datumTeil(s, s);
    }

    private static String datumTeil(String d, String ganz) throws Ausgelassen {
        int j = Integer.parseInt(d.substring(0, 4));
        int mo = Integer.parseInt(d.substring(5, 7));
        int t = Integer.parseInt(d.substring(8, 10));
        int[] tage = {31, (j % 4 == 0 && (j % 100 != 0 || j % 400 == 0)) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31,
                      30, 31};
        if (j < 1 || mo < 1 || mo > 12 || t < 1 || t > tage[mo - 1]) {
            throw new Ausgelassen("\"" + ganz + "\" ist kein gueltiges Datum");
        }
        return d.substring(0, 4) + "-" + d.substring(5, 7) + "-" + d.substring(8, 10);
    }

    /** GPSTimeStamp: drei Brueche (Stunde, Minute, Sekunde) als xsd:time. */
    private static String uhrzeit(TiffStruktur.Feld f) throws Ausgelassen {
        if (f.werte() < 3) {
            throw new Ausgelassen("drei Werte erwartet");
        }
        BigDecimal h = real(f, 0);
        BigDecimal m = real(f, 1);
        BigDecimal s = real(f, 2);
        if (h == null || m == null || s == null) {
            return null;
        }
        if (h.stripTrailingZeros().scale() > 0 || m.stripTrailingZeros().scale() > 0) {
            throw new Ausgelassen("Stunde und Minute muessen ganz sein");
        }
        int hh = h.intValue();
        int mm = m.intValue();
        if (hh < 0 || hh > 23 || mm < 0 || mm > 59 || s.signum() < 0 || s.compareTo(BigDecimal.valueOf(60)) >= 0) {
            throw new Ausgelassen(dezimal(h) + ":" + dezimal(m) + ":" + dezimal(s) + " ist keine Uhrzeit");
        }
        String sek = dezimal(s);
        if (s.compareTo(BigDecimal.TEN) < 0) {
            sek = "0" + sek;
        }
        return (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm + ":" + sek;
    }

    /** UserComment, GPSProcessingMethod, GPSAreaInformation: 8 Byte Zeichensatz, dann der Text. */
    private static String kodiert(TiffStruktur.Feld f) throws Ausgelassen {
        byte[] b = f.wert;
        if (f.typ == 2) {
            String s = f.text();
            return s == null || s.isEmpty() ? null : s;
        }
        if (b.length < 8) {
            throw new Ausgelassen("kuerzer als die 8 Byte fuer den Zeichensatz");
        }
        String kopf = new String(b, 0, 8, StandardCharsets.ISO_8859_1);
        String s;
        if (kopf.startsWith("UNICODE")) {
            int n = (b.length - 8) / 2 * 2;
            s = new String(b, 8, n, f.be ? StandardCharsets.UTF_16BE : StandardCharsets.UTF_16LE);
        } else if (kopf.startsWith("ASCII") || kopf.equals("\0\0\0\0\0\0\0\0")) {
            s = TiffStruktur.zeichen(b, 8, b.length - 8);
        } else if (kopf.startsWith("JIS")) {
            throw new Ausgelassen("Zeichensatz JIS liest ORDX nicht");
        } else {
            throw new Ausgelassen("Zeichensatz \"" + kopf.trim() + "\" unbekannt");
        }
        int e = s.length();
        while (e > 0 && (s.charAt(e - 1) == 0 || s.charAt(e - 1) == ' ')) {
            e--;
        }
        s = s.substring(0, e).replace('\0', ' ').trim();
        return s.isEmpty() ? null : s;
    }

    private static boolean blitz(StringBuilder sb, TiffStruktur.Feld f) throws Ausgelassen {
        long v = ganz(f);
        sb.append("    <Flash tag=\"37385\">\n");
        sb.append("      <Fired>").append((v & 1) != 0 ? "Yes" : "No").append("</Fired>\n");
        int ret = (int) ((v >> 1) & 3);
        String[] r = {"No strobe return function", null, "Strobe return not detected", "Strobe return detected"};
        if (r[ret] != null) {
            sb.append("      <Return>").append(r[ret]).append("</Return>\n");
        }
        String[] m = {"unknown", "Compulsory firing", "Compulsory suppression", "Auto"};
        sb.append("      <Mode>").append(m[(int) ((v >> 3) & 3)]).append("</Mode>\n");
        sb.append("      <Function>").append((v & 0x20) != 0 ? "No" : "Yes").append("</Function>\n");
        sb.append("      <RedEyeReduction>").append((v & 0x40) != 0 ? "Yes" : "No").append("</RedEyeReduction>\n");
        sb.append("    </Flash>\n");
        return true;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/ExifDokument: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/IfdSchreiber  (nutzt TiffStruktur)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/IfdSchreiber" AS
package com.dan.ordx.metadaten;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

/**
 * Schreibt Verzeichnisse im Aufbau von TIFF (ab 0.7.0): fuer einen
 * EXIF-Block (JPEG APP1, PNG eXIf) oder angehaengt an eine TIFF-Datei.
 * Ein Verzeichnis kommt zuerst, dahinter seine Werte ueber 4 Byte (jeweils
 * auf gerade Stelle), dahinter seine Unterverzeichnisse.
 */
final class IfdSchreiber {

    /** Ein Eintrag: Wert in der Byte-Reihenfolge des Ziels, ein Unterverzeichnis oder 4 Byte wie gelesen. */
    static final class Eintrag {
        final int tag;
        final int typ;
        final long anzahl;
        final byte[] wert;
        final Knoten kind;
        final byte[] roh4;

        private Eintrag(int tag, int typ, long anzahl, byte[] wert, Knoten kind, byte[] roh4) {
            this.tag = tag;
            this.typ = typ;
            this.anzahl = anzahl;
            this.wert = wert;
            this.kind = kind;
            this.roh4 = roh4;
        }

        static Eintrag wert(int tag, int typ, long anzahl, byte[] wert) {
            return new Eintrag(tag, typ, anzahl, wert, null, null);
        }

        static Eintrag verweis(int tag, Knoten kind) {
            return new Eintrag(tag, 4, 1, null, kind, null);
        }

        /** Eintrag einer vorhandenen Datei: die 4 Byte bleiben (Verweise bleiben gueltig, weil nur angehaengt wird). */
        static Eintrag roh(int tag, int typ, long anzahl, byte[] roh4) {
            return new Eintrag(tag, typ, anzahl, null, null, roh4);
        }

        int laenge() {
            return wert == null ? 0 : wert.length;
        }
    }

    /** Ein Verzeichnis. */
    static final class Knoten {
        final List<Eintrag> eintraege = new ArrayList<Eintrag>();
        long naechstes;

        void setzen(Eintrag e) {
            for (int i = 0; i < eintraege.size(); i++) {
                if (eintraege.get(i).tag == e.tag) {
                    eintraege.set(i, e);
                    return;
                }
            }
            eintraege.add(e);
        }

        void entfernen(int tag) {
            for (int i = eintraege.size() - 1; i >= 0; i--) {
                if (eintraege.get(i).tag == tag) {
                    eintraege.remove(i);
                }
            }
        }

        boolean leer() {
            return eintraege.isEmpty();
        }
    }

    private IfdSchreiber() {
    }

    /** EXIF-Block: Kopf II*, erstes Verzeichnis ab 8. */
    static byte[] block(Knoten wurzel) {
        byte[] r = region(wurzel, false, 8);
        byte[] b = new byte[8 + r.length];
        b[0] = 'I';
        b[1] = 'I';
        b[2] = 42;
        b[4] = 8;
        System.arraycopy(r, 0, b, 8, r.length);
        return b;
    }

    static long groesse(Knoten k) {
        long g = 2 + 12L * k.eintraege.size() + 4;
        for (Eintrag e : k.eintraege) {
            if (e.wert != null && e.laenge() > 4) {
                g += (e.laenge() + 1) & ~1;
            }
        }
        for (Eintrag e : k.eintraege) {
            if (e.kind != null) {
                g += groesse(e.kind);
            }
        }
        return g;
    }

    /** Die Byte eines Verzeichnisses samt Werten und Unterverzeichnissen, das an Stelle basis (gerade) beginnt. */
    static byte[] region(Knoten k, boolean be, long basis) {
        byte[] out = new byte[(int) groesse(k)];
        schreiben(k, be, basis, out, 0);
        return out;
    }

    private static void schreiben(Knoten k, boolean be, long basis, byte[] out, int p) {
        List<Eintrag> l = new ArrayList<Eintrag>(k.eintraege);
        Collections.sort(l, new NachTag());
        int n = l.size();
        long werte = basis + p + 2 + 12L * n + 4;
        long kinder = werte;
        for (Eintrag e : l) {
            if (e.wert != null && e.laenge() > 4) {
                kinder += (e.laenge() + 1) & ~1;
            }
        }
        u16(out, p, n, be);
        int q = p + 2;
        long w = werte;
        long c = kinder;
        for (Eintrag e : l) {
            u16(out, q, e.tag, be);
            u16(out, q + 2, e.typ, be);
            u32(out, q + 4, e.anzahl, be);
            if (e.roh4 != null) {
                System.arraycopy(e.roh4, 0, out, q + 8, 4);
            } else if (e.kind != null) {
                u32(out, q + 8, c, be);
                schreiben(e.kind, be, basis, out, (int) (c - basis));
                c += groesse(e.kind);
            } else if (e.laenge() <= 4) {
                System.arraycopy(e.wert, 0, out, q + 8, e.laenge());
            } else {
                u32(out, q + 8, w, be);
                System.arraycopy(e.wert, 0, out, (int) (w - basis), e.laenge());
                w += (e.laenge() + 1) & ~1;
            }
            q += 12;
        }
        u32(out, q, k.naechstes, be);
    }

    /** Ordnet Eintraege nach Tag (benannte Klasse, README Regel 4). */
    static final class NachTag implements Comparator<Eintrag> {
        public int compare(Eintrag a, Eintrag b) {
            return Integer.compare(a.tag, b.tag);
        }
    }

    /** Werte eines gelesenen Feldes in die Byte-Reihenfolge des Ziels. */
    static byte[] umdrehen(TiffStruktur.Feld f, boolean zielBe) {
        byte[] w = f.wert.clone();
        if (f.be == zielBe) {
            return w;
        }
        int g = f.groesse();
        int teil = (f.typ == 5 || f.typ == 10) ? 4 : g;
        if (teil <= 1) {
            return w;
        }
        for (int i = 0; i + teil <= w.length; i += teil) {
            for (int a = i, b = i + teil - 1; a < b; a++, b--) {
                byte t = w[a];
                w[a] = w[b];
                w[b] = t;
            }
        }
        return w;
    }

    static byte[] lang(long v, boolean be) {
        byte[] b = new byte[4];
        u32(b, 0, v, be);
        return b;
    }

    static void u16(byte[] b, int p, int v, boolean be) {
        if (be) {
            b[p] = (byte) (v >> 8);
            b[p + 1] = (byte) v;
        } else {
            b[p] = (byte) v;
            b[p + 1] = (byte) (v >> 8);
        }
    }

    static void u32(byte[] b, int p, long v, boolean be) {
        if (be) {
            b[p] = (byte) (v >> 24);
            b[p + 1] = (byte) (v >> 16);
            b[p + 2] = (byte) (v >> 8);
            b[p + 3] = (byte) v;
        } else {
            b[p] = (byte) v;
            b[p + 1] = (byte) (v >> 8);
            b[p + 2] = (byte) (v >> 16);
            b[p + 3] = (byte) (v >> 24);
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/IfdSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Iptc  (nutzt Metadatenfehler, TiffStruktur, Xmltext, ExifDokument)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Iptc" AS
package com.dan.ordx.metadaten;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * IPTC-IIM (ab 0.7.0): Datensaetze aus Photoshop-Ressourcen (JPEG APP13,
 * TIFF-Tag 34377) oder direkt (TIFF-Tag 33723), als Dokument nach Oracles
 * Schema iptc.
 *
 * Wie Oracle: die Datensaetze 2:00 ... 2:135 aus der Liste des Schemas, in
 * dessen Reihenfolge; Text als ISO-8859-1, Zeichen, die XML nicht erlaubt,
 * als Leerzeichen. Dazu, was Oracle nicht konnte: sagt 1:90 UTF-8 an
 * (ESC % G), ist der Text UTF-8. Felder mit einem Wert nehmen den ersten;
 * 2:26/2:27 und 2:80/2:85 werden der Reihe nach zu Paaren. Dringlichkeit 1
 * laesst Oracles Schema nicht zu (2 bis 8): Hinweis ORDX-0810.
 */
final class Iptc {

    static final String NS = "http://xmlns.oracle.com/ord/meta/iptc";

    /** Ein Datensatz: Record, Nummer, Daten. */
    static final class Satz {
        final int record;
        final int nummer;
        final byte[] daten;

        Satz(int record, int nummer, byte[] daten) {
            this.record = record;
            this.nummer = nummer;
            this.daten = daten;
        }
    }

    /** Elemente des Schemas in seiner Reihenfolge: Name und Datensatz (Paare gesondert). */
    private static final Object[][] FELDER = {
        {"objectName", 5}, {"editStatus", 7}, {"urgency", 10}, {"category", 15},
        {"supplementalCategory*", 20}, {"fixtureIdentifier", 22}, {"keyword*", 25},
        {"contentLocation", 26}, {"instructions", 40}, {"dateCreated", 55}, {"timeCreated", 60},
        {"digitalCreationDate", 62}, {"digitalCreationTime", 63}, {"byline", 80}, {"city", 90},
        {"subLocation", 92}, {"provinceState", 95}, {"country", 100}, {"location", 101},
        {"transmissionReference", 103}, {"headline", 105}, {"credit", 110}, {"source", 115},
        {"copyright", 116}, {"contact*", 118}, {"caption", 120}, {"captionWriter*", 122}, {"languageId", 135},
    };

    private Iptc() {
    }

    /** Die IIM-Daten aus Photoshop-Ressourcen ("8BIM", Kennung 0x0404); null, wenn keine. */
    static byte[] ausRessourcen(byte[] b, int off) throws Metadatenfehler {
        int p = off;
        while (p + 12 <= b.length) {
            if (b[p] != '8' || b[p + 1] != 'B' || b[p + 2] != 'I' || b[p + 3] != 'M') {
                throw new Metadatenfehler("Photoshop-Ressource ohne 8BIM bei " + (p - off));
            }
            int id = ((b[p + 4] & 0xFF) << 8) | (b[p + 5] & 0xFF);
            int nl = b[p + 6] & 0xFF;
            int q = p + 6 + ((nl + 2) & ~1);
            if (q + 4 > b.length) {
                throw new Metadatenfehler("Photoshop-Ressource " + id + " abgeschnitten");
            }
            long groesse = TiffStruktur.u32(b, q, true);
            q += 4;
            if (q + groesse > b.length) {
                throw new Metadatenfehler("Photoshop-Ressource " + id + " mit " + groesse + " Byte reicht ueber das Ende");
            }
            if (id == 0x0404) {
                byte[] d = new byte[(int) groesse];
                System.arraycopy(b, q, d, 0, d.length);
                return d;
            }
            p = q + (int) ((groesse + 1) & ~1L);
        }
        return null;
    }

    /** Zerlegt IIM in Datensaetze. */
    static List<Satz> saetze(byte[] b) throws Metadatenfehler {
        List<Satz> l = new ArrayList<Satz>();
        int p = 0;
        while (p < b.length) {
            if (b[p] == 0 && allesNull(b, p)) {
                break;
            }
            if (b[p] != 0x1C) {
                throw new Metadatenfehler("IIM-Datensatz ohne 0x1C bei " + p);
            }
            if (p + 5 > b.length) {
                throw new Metadatenfehler("IIM-Datensatz bei " + p + " abgeschnitten");
            }
            int rec = b[p + 1] & 0xFF;
            int nr = b[p + 2] & 0xFF;
            int len = ((b[p + 3] & 0xFF) << 8) | (b[p + 4] & 0xFF);
            p += 5;
            if ((len & 0x8000) != 0) {
                int k = len & 0x7FFF;
                if (k > 4 || p + k > b.length) {
                    throw new Metadatenfehler("IIM-Laenge mit " + k + " Byte bei " + (p - 5));
                }
                long n = 0;
                for (int i = 0; i < k; i++) {
                    n = (n << 8) | (b[p + i] & 0xFF);
                }
                p += k;
                if (n > Integer.MAX_VALUE) {
                    throw new Metadatenfehler("IIM-Datensatz zu lang");
                }
                len = (int) n;
            }
            if (p + len > b.length) {
                throw new Metadatenfehler("IIM-Datensatz " + rec + ":" + nr + " reicht ueber das Ende");
            }
            byte[] d = new byte[len];
            System.arraycopy(b, p, d, 0, len);
            l.add(new Satz(rec, nr, d));
            p += len;
        }
        return l;
    }

    private static boolean allesNull(byte[] b, int p) {
        for (int i = p; i < b.length; i++) {
            if (b[i] != 0) {
                return false;
            }
        }
        return true;
    }

    /** Das Dokument; null, wenn kein Datensatz des Schemas vorkommt. */
    static String dokument(List<Satz> saetze, List<String> hinweise) {
        boolean utf8 = false;
        for (Satz s : saetze) {
            if (s.record == 1 && s.nummer == 90 && s.daten.length >= 3 && s.daten[0] == 0x1B
                && s.daten[1] == 0x25 && s.daten[2] == 0x47) {
                utf8 = true;
            }
        }
        StringBuilder sb = new StringBuilder(1024);
        int n = 0;
        List<byte[]> rv = alle(saetze, 0);
        if (!rv.isEmpty()) {
            byte[] d = rv.get(0);
            if (d.length == 2) {
                Xmltext.element(sb, "  ", "recordVersion", null, Integer.toString(((d[0] & 0xFF) << 8) | (d[1] & 0xFF)));
                n++;
            } else {
                hinweise.add("IPTC 2:00 recordVersion mit " + d.length + " statt 2 Byte");
            }
        }
        for (Object[] f : FELDER) {
            String name = (String) f[0];
            int nr = (Integer) f[1];
            boolean mehrere = name.endsWith("*");
            if (mehrere) {
                name = name.substring(0, name.length() - 1);
            }
            if (nr == 26) {
                n += paare(sb, "contentLocation", "code", "name", alle(saetze, 26), alle(saetze, 27), utf8, true);
                continue;
            }
            if (nr == 80) {
                n += paare(sb, "byline", "author", "authorTitle", alle(saetze, 80), alle(saetze, 85), utf8, false);
                continue;
            }
            List<byte[]> werte = alle(saetze, nr);
            for (int i = 0; i < werte.size() && (mehrere || i == 0); i++) {
                String t = text(werte.get(i), utf8);
                if (nr == 10) {
                    t = t.trim();
                    if (!t.matches("[2-8]")) {
                        hinweise.add("IPTC 2:10 urgency \"" + t + "\" (das Schema erlaubt 2 bis 8)");
                        continue;
                    }
                } else if (nr == 55 || nr == 62) {
                    String d = datum(t.trim());
                    if (d == null) {
                        hinweise.add("IPTC 2:" + nr + " " + name + " \"" + t + "\" ist kein Datum (JJJJMMTT)");
                        continue;
                    }
                    t = d;
                }
                Xmltext.element(sb, "  ", name, null, t);
                n++;
            }
        }
        if (n == 0) {
            return null;
        }
        return "<iptcMetadata xmlns=\"" + NS + "\">\n" + sb + "</iptcMetadata>\n";
    }

    private static int paare(StringBuilder sb, String name, String erstes, String zweites, List<byte[]> a,
                             List<byte[]> b, boolean utf8, boolean zweitesPflicht) {
        int n = Math.max(a.size(), b.size());
        for (int i = 0; i < n; i++) {
            sb.append("  <").append(name).append(">\n");
            Xmltext.element(sb, "    ", erstes, null, i < a.size() ? text(a.get(i), utf8) : "");
            if (i < b.size()) {
                Xmltext.element(sb, "    ", zweites, null, text(b.get(i), utf8));
            } else if (zweitesPflicht) {
                Xmltext.element(sb, "    ", zweites, null, "");
            }
            sb.append("  </").append(name).append(">\n");
        }
        return n;
    }

    private static List<byte[]> alle(List<Satz> saetze, int nr) {
        List<byte[]> l = new ArrayList<byte[]>();
        for (Satz s : saetze) {
            if (s.record == 2 && s.nummer == nr) {
                l.add(s.daten);
            }
        }
        return l;
    }

    private static String text(byte[] d, boolean utf8) {
        return utf8 ? new String(d, StandardCharsets.UTF_8) : new String(d, StandardCharsets.ISO_8859_1);
    }

    /** JJJJMMTT als xsd:date; null, wenn es keins ist. */
    static String datum(String s) {
        if (!s.matches("[0-9]{8}")) {
            return null;
        }
        try {
            return ExifDokument.datum(s.substring(0, 4) + ":" + s.substring(4, 6) + ":" + s.substring(6, 8));
        } catch (Exception e) {
            return null;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Iptc: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/ByteQuelle  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/ByteQuelle" AS
package com.dan.ordx.quelle;

/** Quelle ueber einem Byte-Feld im Speicher. */
public final class ByteQuelle extends Quelle {

    private final byte[] daten;

    public ByteQuelle(byte[] daten) {
        this.daten = daten;
    }

    public long laenge() {
        return daten.length;
    }

    public int lesen(long pos, byte[] ziel, int off, int len) {
        if (pos >= daten.length || len <= 0) {
            return 0;
        }
        int n = (int) Math.min(len, daten.length - pos);
        System.arraycopy(daten, (int) pos, ziel, off, n);
        return n;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/ByteQuelle: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Fundstellen  (nutzt Format, ByteQuelle, Quelle, TiffStruktur, Metadatenfehler, Iptc)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Fundstellen" AS
package com.dan.ordx.metadaten;

import com.dan.ordx.Format;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Quelle;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * Sucht die Metadaten-Bloecke einer Bilddatei (ab 0.7.0):
 * <ul>
 * <li>JPEG: APP1 "Exif" (EXIF), APP1 mit dem Namensraum von XMP, APP13
 * "Photoshop 3.0" (IPTC in Ressource 0x0404; mehrere APP13 hintereinander)</li>
 * <li>TIFF: das erste Verzeichnis selbst (EXIF mit TiffIfd), Tag 700 (XMP),
 * 33723 (IPTC) oder 34377 (Photoshop-Ressourcen)</li>
 * <li>PNG: eXIf (EXIF), iTXt mit dem Schluessel XML:com.adobe.xmp (XMP, auch
 * komprimiert)</li>
 * <li>GIF: Anwendungserweiterung "XMP DataXMP" (XMP)</li>
 * </ul>
 * Kaputte Bloecke kommen als Text in fehler (Befund ORDX-0210), der Rest wird
 * weiter gelesen.
 */
final class Fundstellen {

    static final byte[] EXIF_KOPF = {'E', 'x', 'i', 'f', 0, 0};
    static final byte[] XMP_KOPF = "http://ns.adobe.com/xap/1.0/\0".getBytes(StandardCharsets.ISO_8859_1);
    static final byte[] PS_KOPF = "Photoshop 3.0\0".getBytes(StandardCharsets.ISO_8859_1);
    static final String PNG_XMP = "XML:com.adobe.xmp";
    static final byte[] GIF_XMP = "XMP DataXMP".getBytes(StandardCharsets.ISO_8859_1);

    /** Was gefunden wurde. */
    static final class Roh {
        TiffStruktur exif;
        TiffStruktur.Verzeichnis exif0;
        boolean exifIstDatei;
        byte[] iim;
        byte[] xmp;
        final List<String> fehler = new ArrayList<String>();

        boolean leer() {
            return exif0 == null && iim == null && xmp == null;
        }

        /** "EXIF, IPTC, XMP" - was da ist. */
        String arten() {
            StringBuilder sb = new StringBuilder();
            if (exif0 != null) {
                sb.append("EXIF");
            }
            if (iim != null) {
                sb.append(sb.length() > 0 ? ", " : "").append("IPTC");
            }
            if (xmp != null) {
                sb.append(sb.length() > 0 ? ", " : "").append("XMP");
            }
            return sb.toString();
        }
    }

    private Fundstellen() {
    }

    static Roh lesen(Quelle q, Format f) throws IOException {
        Roh r = new Roh();
        if (f == Format.JFIF) {
            jpeg(q, r);
        } else if (f == Format.TIFF) {
            tiff(q, r);
        } else if (f == Format.PNGF) {
            png(q, r);
        } else if (f == Format.GIFF) {
            gif(q, r);
        }
        return r;
    }

    // ------------------------------------------------------------------ JPEG

    private static void jpeg(Quelle q, Roh r) throws IOException {
        long n = q.laenge();
        long p = 2;
        ByteArrayOutputStream ps = null;
        while (p + 4 <= n) {
            byte[] k = q.bytes(p, 4);
            if ((k[0] & 0xFF) != 0xFF) {
                r.fehler.add("JPEG: kein Marker bei " + p);
                break;
            }
            int m = k[1] & 0xFF;
            if (m == 0xFF) {
                p++;
                continue;
            }
            if (m == 0xD9 || m == 0xDA) {
                break;
            }
            if (m == 0x01 || (m >= 0xD0 && m <= 0xD7)) {
                p += 2;
                continue;
            }
            int len = ((k[2] & 0xFF) << 8) | (k[3] & 0xFF);
            if (len < 2 || p + 2 + len > n) {
                r.fehler.add("JPEG: Segment " + Integer.toHexString(m).toUpperCase() + " bei " + p
                             + " reicht ueber das Ende");
                break;
            }
            if (m == 0xE1 || m == 0xED) {
                byte[] d = q.bytes(p + 4, len - 2);
                if (m == 0xE1 && beginnt(d, EXIF_KOPF) && r.exif0 == null) {
                    exifBlock(new ByteQuelle(d), EXIF_KOPF.length, d.length - EXIF_KOPF.length, r, "JPEG APP1");
                } else if (m == 0xE1 && beginnt(d, XMP_KOPF) && r.xmp == null) {
                    r.xmp = teil(d, XMP_KOPF.length);
                } else if (m == 0xED && beginnt(d, PS_KOPF)) {
                    if (ps == null) {
                        ps = new ByteArrayOutputStream();
                    }
                    ps.write(d, PS_KOPF.length, d.length - PS_KOPF.length);
                }
            }
            p += 2 + len;
        }
        if (ps != null) {
            ressourcen(ps.toByteArray(), r, "JPEG APP13");
        }
    }

    private static void exifBlock(Quelle q, long basis, long laenge, Roh r, String wo) throws IOException {
        try {
            TiffStruktur t = TiffStruktur.oeffnen(q, basis, laenge);
            r.exif0 = t.lesen(t.erstes);
            r.exif = t;
        } catch (Metadatenfehler e) {
            r.fehler.add("EXIF (" + wo + "): " + e.getMessage());
        }
    }

    private static void ressourcen(byte[] d, Roh r, String wo) {
        try {
            r.iim = Iptc.ausRessourcen(d, 0);
        } catch (Metadatenfehler e) {
            r.fehler.add("IPTC (" + wo + "): " + e.getMessage());
        }
    }

    // ------------------------------------------------------------------ TIFF

    private static void tiff(Quelle q, Roh r) throws IOException {
        TiffStruktur t;
        TiffStruktur.Verzeichnis v;
        try {
            t = TiffStruktur.oeffnen(q, 0, q.laenge());
            v = t.lesen(t.erstes);
        } catch (Metadatenfehler e) {
            r.fehler.add("TIFF: " + e.getMessage());
            return;
        }
        r.exif = t;
        r.exif0 = v;
        r.exifIstDatei = true;
        TiffStruktur.Feld x = v.feld(TiffStruktur.XMP);
        if (x != null) {
            if (x.wert != null && (x.typ == 1 || x.typ == 7 || x.typ == 2)) {
                r.xmp = x.wert;
            } else {
                r.fehler.add("TIFF: Tag 700 (XMP) mit Typ " + x.typ + " oder zu gross");
            }
        }
        TiffStruktur.Feld i = v.feld(TiffStruktur.IPTC);
        if (i != null) {
            if (i.wert != null) {
                r.iim = i.wert;
            } else {
                r.fehler.add("TIFF: Tag 33723 (IPTC) ohne lesbaren Wert");
            }
        } else {
            TiffStruktur.Feld ps = v.feld(TiffStruktur.PHOTOSHOP);
            if (ps != null && ps.wert != null) {
                ressourcen(ps.wert, r, "TIFF Tag 34377");
            }
        }
    }

    // ------------------------------------------------------------------- PNG

    private static void png(Quelle q, Roh r) throws IOException {
        long n = q.laenge();
        long p = 8;
        while (p + 8 <= n) {
            byte[] k = q.bytes(p, 8);
            long len = TiffStruktur.u32(k, 0, true);
            String typ = new String(k, 4, 4, StandardCharsets.ISO_8859_1);
            if (p + 12 + len > n) {
                r.fehler.add("PNG: Block " + typ + " bei " + p + " reicht ueber das Ende");
                break;
            }
            if (typ.equals("IEND")) {
                break;
            }
            if (typ.equals("eXIf") && r.exif0 == null) {
                if (len > TiffStruktur.GRENZE_WERT * 16L) {
                    r.fehler.add("PNG: eXIf zu gross");
                } else {
                    byte[] d = q.bytes(p + 8, (int) len);
                    exifBlock(new ByteQuelle(d), 0, d.length, r, "PNG eXIf");
                }
            } else if (typ.equals("iTXt") && r.xmp == null && len >= PNG_XMP.length() + 5
                       && len < Integer.MAX_VALUE) {
                byte[] kopf = q.bytes(p + 8, PNG_XMP.length() + 1);
                if (new String(kopf, StandardCharsets.ISO_8859_1).equals(PNG_XMP + "\0")) {
                    try {
                        r.xmp = itxt(q.bytes(p + 8, (int) len));
                    } catch (Metadatenfehler e) {
                        r.fehler.add("XMP (PNG iTXt): " + e.getMessage());
                    }
                }
            }
            p += 12 + len;
        }
    }

    /** Text eines iTXt-Blocks: Schluessel, Kompression, Methode, Sprache, Uebersetzung, Text. */
    static byte[] itxt(byte[] d) throws Metadatenfehler {
        int p = PNG_XMP.length() + 1;
        int komprimiert = d[p] & 0xFF;
        int methode = d[p + 1] & 0xFF;
        p += 2;
        for (int z = 0; z < 2; z++) {
            while (p < d.length && d[p] != 0) {
                p++;
            }
            if (p >= d.length) {
                throw new Metadatenfehler("iTXt ohne Ende von Sprache oder Uebersetzung");
            }
            p++;
        }
        byte[] text = teil(d, p);
        if (komprimiert == 0) {
            return text;
        }
        if (methode != 0) {
            throw new Metadatenfehler("iTXt mit Kompressionsmethode " + methode);
        }
        Inflater inf = new Inflater();
        try {
            inf.setInput(text);
            ByteArrayOutputStream o = new ByteArrayOutputStream(text.length * 4);
            byte[] puffer = new byte[8192];
            while (!inf.finished()) {
                int k = inf.inflate(puffer);
                if (k == 0 && (inf.needsInput() || inf.needsDictionary())) {
                    throw new Metadatenfehler("iTXt: komprimierter Text abgeschnitten");
                }
                o.write(puffer, 0, k);
                if (o.size() > TiffStruktur.GRENZE_WERT * 16) {
                    throw new Metadatenfehler("iTXt: entpackt ueber 16 MB");
                }
            }
            return o.toByteArray();
        } catch (DataFormatException e) {
            throw new Metadatenfehler("iTXt: " + e.getMessage());
        } finally {
            inf.end();
        }
    }

    // ------------------------------------------------------------------- GIF

    private static void gif(Quelle q, Roh r) throws IOException {
        long n = q.laenge();
        byte[] k = q.bytes(0, 13);
        if (k.length < 13) {
            return;
        }
        long p = 13;
        if ((k[10] & 0x80) != 0) {
            p += 3L << ((k[10] & 7) + 1);
        }
        while (p < n) {
            int b = q.bytes(p, 1)[0] & 0xFF;
            if (b == 0x3B) {
                break;
            }
            if (b == 0x21) {
                byte[] e = q.bytes(p + 1, 13);
                if (e.length < 2) {
                    r.fehler.add("GIF: Erweiterung bei " + p + " abgeschnitten");
                    return;
                }
                long start = p + 2;
                if ((e[0] & 0xFF) == 0xFF && (e[1] & 0xFF) == 11 && e.length >= 13
                    && beginnt(teil(e, 2), GIF_XMP) && r.xmp == null) {
                    long daten = p + 14;
                    long ende = unterbloecke(q, daten, n);
                    if (ende < 0) {
                        r.fehler.add("GIF: XMP-Erweiterung reicht ueber das Ende");
                        return;
                    }
                    r.xmp = gifXmp(q.bytes(daten, (int) Math.min(Integer.MAX_VALUE, ende - 1 - daten)));
                    p = ende;
                    continue;
                }
                long ende = unterbloecke(q, start, n);
                if (ende < 0) {
                    r.fehler.add("GIF: Erweiterung bei " + p + " reicht ueber das Ende");
                    return;
                }
                p = ende;
            } else if (b == 0x2C) {
                byte[] d = q.bytes(p, 10);
                if (d.length < 10) {
                    return;
                }
                long s = p + 10;
                if ((d[9] & 0x80) != 0) {
                    s += 3L << ((d[9] & 7) + 1);
                }
                long ende = unterbloecke(q, s + 1, n);
                if (ende < 0) {
                    return;
                }
                p = ende;
            } else {
                return;
            }
        }
    }

    /** Ende einer Folge von Unterbloecken (hinter dem Null-Block); -1 = ueber das Ende. */
    static long unterbloecke(Quelle q, long p, long n) throws IOException {
        while (p < n) {
            int len = q.bytes(p, 1)[0] & 0xFF;
            p += 1 + len;
            if (len == 0) {
                return p;
            }
        }
        return -1;
    }

    /** XMP in GIF: der Text bis zum Ende von xpacket end, sonst ohne den Anhang von 257 Byte. */
    static byte[] gifXmp(byte[] roh) {
        byte[] ende = "<?xpacket end=".getBytes(StandardCharsets.ISO_8859_1);
        int i = suchen(roh, ende, 0);
        if (i >= 0) {
            int j = suchen(roh, new byte[] {'?', '>'}, i);
            if (j >= 0) {
                byte[] d = new byte[j + 2];
                System.arraycopy(roh, 0, d, 0, d.length);
                return d;
            }
        }
        int n = Math.max(0, roh.length - 257);
        byte[] d = new byte[n];
        System.arraycopy(roh, 0, d, 0, n);
        return d;
    }

    // ------------------------------------------------------------- Hilfen

    static boolean beginnt(byte[] d, byte[] kopf) {
        if (d.length < kopf.length) {
            return false;
        }
        for (int i = 0; i < kopf.length; i++) {
            if (d[i] != kopf[i]) {
                return false;
            }
        }
        return true;
    }

    static byte[] teil(byte[] d, int ab) {
        byte[] t = new byte[Math.max(0, d.length - ab)];
        System.arraycopy(d, ab, t, 0, t.length);
        return t;
    }

    static int suchen(byte[] d, byte[] m, int ab) {
        aussen:
        for (int i = ab; i <= d.length - m.length; i++) {
            for (int k = 0; k < m.length; k++) {
                if (d[i + k] != m[k]) {
                    continue aussen;
                }
            }
            return i;
        }
        return -1;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Fundstellen: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Einbetten  (nutzt Metadatenfehler, Fundstellen, IfdSchreiber, TiffStruktur)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Einbetten" AS
package com.dan.ordx.metadaten;

import java.io.ByteArrayOutputStream;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.zip.CRC32;

/**
 * Setzt Metadaten-Bloecke in eine fertige Datei (ab 0.7.0) - beim Schreiben
 * von XMP (putMetadata) und beim Mitnehmen in process. Alles andere in der
 * Datei bleibt Byte fuer Byte.
 * <ul>
 * <li>JPEG: neue Segmente hinter APP0 und einem vorhandenen APP1 "Exif":
 * APP1 EXIF, APP1 XMP, APP13 mit IPTC</li>
 * <li>PNG: eXIf und iTXt (XML:com.adobe.xmp, unkomprimiert) vor dem ersten IDAT</li>
 * <li>GIF: Anwendungserweiterung "XMP DataXMP" mit dem Anhang von 258 Byte
 * hinter der globalen Farbtabelle</li>
 * <li>TIFF: neues erstes Verzeichnis am Ende der Datei (alle Eintraege des
 * alten und die neuen), Kopf zeigt darauf</li>
 * </ul>
 * Mit xmpErsetzen faellt vorhandenes XMP weg.
 */
final class Einbetten {

    private Einbetten() {
    }

    // ------------------------------------------------------------------ JPEG

    static byte[] jpeg(byte[] d, byte[] exif, byte[] iim, byte[] xmp, boolean xmpErsetzen) throws Metadatenfehler {
        if (d.length < 4 || (d[0] & 0xFF) != 0xFF || (d[1] & 0xFF) != 0xD8) {
            throw new Metadatenfehler("JPEG ohne SOI");
        }
        ByteArrayOutputStream kopf = new ByteArrayOutputStream();
        ByteArrayOutputStream rest = new ByteArrayOutputStream(d.length);
        kopf.write(d, 0, 2);
        int p = 2;
        boolean amAnfang = true;
        while (p + 4 <= d.length) {
            int m = d[p + 1] & 0xFF;
            if ((d[p] & 0xFF) != 0xFF) {
                throw new Metadatenfehler("JPEG: kein Marker bei " + p);
            }
            if (m == 0xDA || m == 0xD9) {
                break;
            }
            if (m == 0x01 || (m >= 0xD0 && m <= 0xD7) || m == 0xFF) {
                (amAnfang ? kopf : rest).write(d, p, m == 0xFF ? 1 : 2);
                p += m == 0xFF ? 1 : 2;
                continue;
            }
            int len = ((d[p + 2] & 0xFF) << 8) | (d[p + 3] & 0xFF);
            if (p + 2 + len > d.length) {
                throw new Metadatenfehler("JPEG: Segment bei " + p + " reicht ueber das Ende");
            }
            boolean istExif = m == 0xE1 && beginntBei(d, p + 4, Fundstellen.EXIF_KOPF);
            boolean istXmp = m == 0xE1 && beginntBei(d, p + 4, Fundstellen.XMP_KOPF);
            amAnfang = amAnfang && (m == 0xE0 || istExif);
            if (!(istXmp && xmpErsetzen)) {
                (amAnfang ? kopf : rest).write(d, p, 2 + len);
            }
            p += 2 + len;
        }
        rest.write(d, p, d.length - p);
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length + 4096);
        byte[] k = kopf.toByteArray();
        o.write(k, 0, k.length);
        if (exif != null) {
            segment(o, 0xE1, Fundstellen.EXIF_KOPF, exif);
        }
        if (xmp != null) {
            segment(o, 0xE1, Fundstellen.XMP_KOPF, xmp);
        }
        if (iim != null) {
            segment(o, 0xED, Fundstellen.PS_KOPF, ressource(iim));
        }
        byte[] r = rest.toByteArray();
        o.write(r, 0, r.length);
        return o.toByteArray();
    }

    /** Groesste Nutzlast eines JPEG-Segments hinter seinem Kopf. */
    static int jpegPlatz(byte[] kopf) {
        return 65535 - 2 - kopf.length;
    }

    private static void segment(ByteArrayOutputStream o, int marker, byte[] kopf, byte[] daten)
            throws Metadatenfehler {
        int len = 2 + kopf.length + daten.length;
        if (len > 65535) {
            throw new Metadatenfehler("JPEG-Segment mit " + len + " Byte");
        }
        o.write(0xFF);
        o.write(marker);
        o.write(len >> 8);
        o.write(len & 0xFF);
        o.write(kopf, 0, kopf.length);
        o.write(daten, 0, daten.length);
    }

    /** Photoshop-Ressource 0x0404 (IPTC) ohne Namen. */
    static byte[] ressource(byte[] iim) {
        ByteArrayOutputStream o = new ByteArrayOutputStream(iim.length + 14);
        o.write('8');
        o.write('B');
        o.write('I');
        o.write('M');
        o.write(0x04);
        o.write(0x04);
        o.write(0);
        o.write(0);
        byte[] n = IfdSchreiber.lang(iim.length, true);
        o.write(n, 0, 4);
        o.write(iim, 0, iim.length);
        if ((iim.length & 1) != 0) {
            o.write(0);
        }
        return o.toByteArray();
    }

    // ------------------------------------------------------------------- PNG

    static byte[] png(byte[] d, byte[] exif, byte[] xmpUtf8, boolean xmpErsetzen) throws Metadatenfehler {
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length + 4096);
        o.write(d, 0, 8);
        int p = 8;
        boolean eingefuegt = false;
        while (p + 12 <= d.length) {
            long len = TiffStruktur.u32(d, p, true);
            String typ = new String(d, p + 4, 4, StandardCharsets.ISO_8859_1);
            if (p + 12 + len > d.length) {
                throw new Metadatenfehler("PNG: Block " + typ + " reicht ueber das Ende");
            }
            if (!eingefuegt && (typ.equals("IDAT") || typ.equals("IEND"))) {
                if (exif != null) {
                    block(o, "eXIf", exif);
                }
                if (xmpUtf8 != null) {
                    ByteArrayOutputStream t = new ByteArrayOutputStream(xmpUtf8.length + 32);
                    byte[] s = (Fundstellen.PNG_XMP + "\0").getBytes(StandardCharsets.ISO_8859_1);
                    t.write(s, 0, s.length);
                    t.write(0);
                    t.write(0);
                    t.write(0);
                    t.write(0);
                    t.write(xmpUtf8, 0, xmpUtf8.length);
                    block(o, "iTXt", t.toByteArray());
                }
                eingefuegt = true;
            }
            boolean altesXmp = typ.equals("iTXt") && xmpErsetzen && len > Fundstellen.PNG_XMP.length()
                               && new String(d, p + 8, Fundstellen.PNG_XMP.length() + 1, StandardCharsets.ISO_8859_1)
                                       .equals(Fundstellen.PNG_XMP + "\0");
            if (!altesXmp) {
                o.write(d, p, (int) (12 + len));
            }
            p += (int) (12 + len);
            if (typ.equals("IEND")) {
                break;
            }
        }
        if (!eingefuegt) {
            throw new Metadatenfehler("PNG ohne IDAT und IEND");
        }
        return o.toByteArray();
    }

    private static void block(ByteArrayOutputStream o, String typ, byte[] daten) {
        byte[] t = typ.getBytes(StandardCharsets.ISO_8859_1);
        o.write(IfdSchreiber.lang(daten.length, true), 0, 4);
        o.write(t, 0, 4);
        o.write(daten, 0, daten.length);
        CRC32 c = new CRC32();
        c.update(t);
        c.update(daten);
        o.write(IfdSchreiber.lang(c.getValue(), true), 0, 4);
    }

    // ------------------------------------------------------------------- GIF

    static byte[] gif(byte[] d, byte[] xmpUtf8, boolean xmpErsetzen) throws Metadatenfehler {
        if (d.length < 13) {
            throw new Metadatenfehler("GIF zu kurz");
        }
        int p = 13;
        if ((d[10] & 0x80) != 0) {
            p += 3 << ((d[10] & 7) + 1);
        }
        ByteArrayOutputStream o = new ByteArrayOutputStream(d.length + xmpUtf8.length + 300);
        o.write(d, 0, p);
        o.write(0x21);
        o.write(0xFF);
        o.write(11);
        o.write(Fundstellen.GIF_XMP, 0, 11);
        o.write(xmpUtf8, 0, xmpUtf8.length);
        o.write(1);
        for (int i = 255; i >= 0; i--) {
            o.write(i);
        }
        o.write(0);
        // der Rest; vorhandenes XMP faellt bei xmpErsetzen weg
        while (p < d.length) {
            int b = d[p] & 0xFF;
            int start = p;
            if (b == 0x21) {
                boolean xmp = p + 14 <= d.length && (d[p + 1] & 0xFF) == 0xFF && d[p + 2] == 11
                              && beginntBei(d, p + 3, Fundstellen.GIF_XMP);
                int ende = ende(d, xmp ? p + 14 : p + 2);
                if (ende < 0) {
                    throw new Metadatenfehler("GIF: Erweiterung bei " + p + " reicht ueber das Ende");
                }
                p = ende;
                if (xmp && xmpErsetzen) {
                    continue;
                }
            } else if (b == 0x2C) {
                if (p + 10 > d.length) {
                    throw new Metadatenfehler("GIF: Bildbeschreibung abgeschnitten");
                }
                int s = p + 10;
                if ((d[p + 9] & 0x80) != 0) {
                    s += 3 << ((d[p + 9] & 7) + 1);
                }
                int ende = ende(d, s + 1);
                if (ende < 0) {
                    throw new Metadatenfehler("GIF: Bilddaten reichen ueber das Ende");
                }
                p = ende;
            } else {
                p = d.length;
            }
            o.write(d, start, p - start);
        }
        return o.toByteArray();
    }

    private static int ende(byte[] d, int p) {
        while (p < d.length) {
            int len = d[p] & 0xFF;
            p += 1 + len;
            if (len == 0) {
                return p;
            }
        }
        return -1;
    }

    // ------------------------------------------------------------------ TIFF

    /**
     * Neues erstes Verzeichnis am Ende: die Eintraege des alten (ausser denen
     * mit den Tags von neu) und neu.
     */
    static byte[] tiff(byte[] d, List<IfdSchreiber.Eintrag> neu) throws Metadatenfehler {
        if (d.length < 8 || !((d[0] == 'I' && d[1] == 'I') || (d[0] == 'M' && d[1] == 'M'))) {
            throw new Metadatenfehler("TIFF ohne Kopf");
        }
        boolean be = d[0] == 'M';
        long ifd = TiffStruktur.u32(d, 4, be);
        if (ifd < 8 || ifd + 2 > d.length) {
            throw new Metadatenfehler("TIFF: erstes Verzeichnis ausserhalb der Datei");
        }
        int n = TiffStruktur.u16(d, (int) ifd, be);
        if (ifd + 2 + 12L * n + 4 > d.length) {
            throw new Metadatenfehler("TIFF: erstes Verzeichnis reicht ueber das Ende");
        }
        IfdSchreiber.Knoten k = new IfdSchreiber.Knoten();
        List<Integer> ersetzt = new ArrayList<Integer>();
        for (IfdSchreiber.Eintrag e : neu) {
            ersetzt.add(e.tag);
        }
        for (int i = 0; i < n; i++) {
            int q = (int) ifd + 2 + 12 * i;
            int tag = TiffStruktur.u16(d, q, be);
            if (ersetzt.contains(tag)) {
                continue;
            }
            byte[] roh = new byte[4];
            System.arraycopy(d, q + 8, roh, 0, 4);
            k.eintraege.add(IfdSchreiber.Eintrag.roh(tag, TiffStruktur.u16(d, q + 2, be),
                                                     TiffStruktur.u32(d, q + 4, be), roh));
        }
        k.eintraege.addAll(neu);
        k.naechstes = TiffStruktur.u32(d, (int) ifd + 2 + 12 * n, be);
        long basis = (d.length + 1) & ~1L;
        byte[] r = IfdSchreiber.region(k, be, basis);
        byte[] o = new byte[(int) basis + r.length];
        System.arraycopy(d, 0, o, 0, d.length);
        System.arraycopy(r, 0, o, (int) basis, r.length);
        IfdSchreiber.u32(o, 4, basis, be);
        return o;
    }

    /** Byte-Reihenfolge einer TIFF-Datei. */
    static boolean tiffBe(byte[] d) {
        return d.length > 1 && d[0] == 'M';
    }

    private static boolean beginntBei(byte[] d, int p, byte[] kopf) {
        if (p + kopf.length > d.length) {
            return false;
        }
        for (int i = 0; i < kopf.length; i++) {
            if (d[p + i] != kopf[i]) {
                return false;
            }
        }
        return true;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Einbetten: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Mitnahme  (nutzt Format, Quelle, Fundstellen, TiffStruktur, Xmp, Metadatenfehler, Einbetten, IfdSchreiber)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Mitnahme" AS
package com.dan.ordx.metadaten;

import com.dan.ordx.Format;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Metadaten der Quelle fuer process (ab 0.7.0, Plan Stufe 7, Entscheidung 5):
 * EXIF, IPTC und XMP gehen in das Ergebnis mit, soweit das Zielformat sie
 * tragen kann. JPEG traegt alle drei, TIFF alle drei, PNG EXIF und XMP, GIF
 * nur XMP; BMP, PNM, TGA, Sun Raster und WBMP keins. Was nicht mitgeht, nennt
 * der Hinweis ORDX-0611.
 *
 * EXIF wird neu geschrieben (Byte-Reihenfolge des Ziels): aus dem ersten
 * Verzeichnis die beschreibenden Felder (ImageDescription, Make, Model,
 * Orientation, Aufloesung, Software, DateTime, Artist, Copyright), dazu die
 * Verzeichnisse EXIF (ohne MakerNote, PixelXDimension/PixelYDimension mit
 * den neuen Massen), Interoperabilitaet und GPS. Das Vorschaubild (zweites
 * Verzeichnis) faellt weg. In TIFF bleiben Aufloesung und Masse die des
 * Schreibers. IPTC und XMP gehen unveraendert mit; XMP in PNG und GIF als
 * UTF-8, in JPEG nur bis 65501 Byte.
 */
public final class Mitnahme {

    private static final int[] BESCHREIBEND = {270, 271, 272, 274, 282, 283, 296, 305, 306, 315, 33432};
    private static final int[] NUR_DATEI = {282, 283, 296};

    private final Fundstellen.Roh roh;

    private Mitnahme(Fundstellen.Roh roh) {
        this.roh = roh;
    }

    /** Liest die Metadaten der Quelle; null, wenn sie keine hat. Wirft nur bei Lesefehlern. */
    public static Mitnahme lesen(Quelle q, Format f) throws IOException {
        Fundstellen.Roh r = Fundstellen.lesen(q, f);
        if (r.leer()) {
            return null;
        }
        if (r.exifIstDatei) {
            // eine TIFF-Datei: EXIF nur, wenn es ausser den Bildangaben etwas zu tragen gibt
            boolean etwas = false;
            for (int t : BESCHREIBEND) {
                boolean nurDatei = false;
                for (int x : NUR_DATEI) {
                    nurDatei |= x == t;
                }
                etwas |= !nurDatei && r.exif0.feld(t) != null;
            }
            etwas |= r.exif0.feld(TiffStruktur.EXIF) != null || r.exif0.feld(TiffStruktur.GPS) != null;
            if (!etwas) {
                r.exif0 = null;
                r.exif = null;
            }
            if (r.leer()) {
                return null;
            }
        }
        return new Mitnahme(r);
    }

    /** "EXIF, IPTC, XMP" - was die Quelle hat. */
    public String arten() {
        return roh.arten();
    }

    /**
     * Setzt die Metadaten in die geschriebene Datei.
     *
     * @param nicht nimmt auf, was nicht mitgeht (Art und Grund)
     */
    public byte[] einbetten(byte[] d, Format ziel, int breite, int hoehe, List<String> nicht) {
        boolean jpeg = ziel == Format.JFIF;
        boolean tiff = ziel == Format.TIFF;
        boolean png = ziel == Format.PNGF;
        boolean gif = ziel == Format.GIFF;
        if (!(jpeg || tiff || png || gif)) {
            nicht.add(arten() + ": " + ziel.name() + " traegt keine Metadaten");
            return d;
        }
        byte[] xmp = roh.xmp;
        if (xmp != null && (png || gif)) {
            try {
                xmp = Xmp.alsUtf8(xmp);
            } catch (Metadatenfehler e) {
                nicht.add("XMP: " + e.getMessage());
                xmp = null;
            }
        }
        if (xmp != null && jpeg && xmp.length > Xmp.JPEG_GRENZE) {
            nicht.add("XMP: " + xmp.length + " Byte, JPEG traegt hoechstens " + Xmp.JPEG_GRENZE);
            xmp = null;
        }
        byte[] iim = roh.iim;
        if (iim != null && (png || gif)) {
            nicht.add("IPTC: " + ziel.name() + " traegt kein IPTC");
            iim = null;
        }
        if (iim != null && jpeg && iim.length + 12 > Einbetten.jpegPlatz(Fundstellen.PS_KOPF)) {
            nicht.add("IPTC: " + iim.length + " Byte, zu gross fuer ein APP13-Segment");
            iim = null;
        }
        boolean exifDa = roh.exif0 != null;
        if (exifDa && gif) {
            nicht.add("EXIF: GIFF traegt kein EXIF");
            exifDa = false;
        }
        try {
            if (tiff) {
                List<IfdSchreiber.Eintrag> neu = new ArrayList<IfdSchreiber.Eintrag>();
                boolean be = Einbetten.tiffBe(d);
                if (exifDa) {
                    IfdSchreiber.Knoten k = exif(be, breite, hoehe, true);
                    neu.addAll(k.eintraege);
                }
                if (iim != null) {
                    neu.add(IfdSchreiber.Eintrag.wert(TiffStruktur.IPTC, 7, iim.length, iim));
                }
                if (xmp != null) {
                    neu.add(IfdSchreiber.Eintrag.wert(TiffStruktur.XMP, 7, xmp.length, xmp));
                }
                return neu.isEmpty() ? d : Einbetten.tiff(d, neu);
            }
            byte[] exif = null;
            if (exifDa) {
                IfdSchreiber.Knoten k = exif(false, breite, hoehe, false);
                if (!k.leer()) {
                    exif = IfdSchreiber.block(k);
                    if (jpeg && exif.length > Einbetten.jpegPlatz(Fundstellen.EXIF_KOPF)) {
                        nicht.add("EXIF: " + exif.length + " Byte, zu gross fuer ein APP1-Segment");
                        exif = null;
                    }
                }
            }
            if (jpeg) {
                return Einbetten.jpeg(d, exif, iim, xmp, true);
            }
            if (png) {
                return Einbetten.png(d, exif, xmp, true);
            }
            return xmp == null ? d : Einbetten.gif(d, xmp, true);
        } catch (Metadatenfehler | IOException e) {
            nicht.add(arten() + ": " + e.getMessage());
            return d;
        }
    }

    /** Das erste Verzeichnis fuer das Ziel samt Unterverzeichnissen. */
    private IfdSchreiber.Knoten exif(boolean be, int breite, int hoehe, boolean fuerTiff) throws IOException {
        TiffStruktur t = roh.exif;
        TiffStruktur.Verzeichnis v0 = roh.exif0;
        IfdSchreiber.Knoten k = new IfdSchreiber.Knoten();
        for (int tag : BESCHREIBEND) {
            boolean nurDatei = false;
            for (int x : NUR_DATEI) {
                nurDatei |= x == tag;
            }
            if (fuerTiff && nurDatei) {
                continue;
            }
            kopieren(k, v0.feld(tag), be);
        }
        TiffStruktur.Verzeichnis exif = unter(t, v0, TiffStruktur.EXIF);
        if (exif != null) {
            IfdSchreiber.Knoten e = new IfdSchreiber.Knoten();
            for (TiffStruktur.Feld f : exif.felder) {
                if (f.tag != 37500 && f.tag != TiffStruktur.INTEROP && f.tag != 40962 && f.tag != 40963) {
                    kopieren(e, f, be);
                }
            }
            e.setzen(IfdSchreiber.Eintrag.wert(40962, 4, 1, IfdSchreiber.lang(breite, be)));
            e.setzen(IfdSchreiber.Eintrag.wert(40963, 4, 1, IfdSchreiber.lang(hoehe, be)));
            TiffStruktur.Verzeichnis io = unter(t, exif, TiffStruktur.INTEROP);
            if (io != null) {
                IfdSchreiber.Knoten i = new IfdSchreiber.Knoten();
                for (TiffStruktur.Feld f : io.felder) {
                    kopieren(i, f, be);
                }
                if (!i.leer()) {
                    e.setzen(IfdSchreiber.Eintrag.verweis(TiffStruktur.INTEROP, i));
                }
            }
            k.setzen(IfdSchreiber.Eintrag.verweis(TiffStruktur.EXIF, e));
        }
        TiffStruktur.Verzeichnis gps = unter(t, v0, TiffStruktur.GPS);
        if (gps != null) {
            IfdSchreiber.Knoten g = new IfdSchreiber.Knoten();
            for (TiffStruktur.Feld f : gps.felder) {
                kopieren(g, f, be);
            }
            if (!g.leer()) {
                k.setzen(IfdSchreiber.Eintrag.verweis(TiffStruktur.GPS, g));
            }
        }
        return k;
    }

    private static TiffStruktur.Verzeichnis unter(TiffStruktur t, TiffStruktur.Verzeichnis v, int tag)
            throws IOException {
        try {
            return t.unter(v, tag);
        } catch (Metadatenfehler e) {
            return null;
        }
    }

    private static void kopieren(IfdSchreiber.Knoten k, TiffStruktur.Feld f, boolean be) {
        if (f == null || f.wert == null || f.groesse() == 0) {
            return;
        }
        k.setzen(IfdSchreiber.Eintrag.wert(f.tag, f.typ, f.wert.length / f.groesse(), IfdSchreiber.umdrehen(f, be)));
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Mitnahme: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/DateiQuelle  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/DateiQuelle" AS
package com.dan.ordx.quelle;

import java.io.Closeable;
import java.io.File;
import java.io.IOException;
import java.io.RandomAccessFile;

/** Quelle ueber einer Datei (Pruefungen ausserhalb der Datenbank, ORD_Studio). */
public final class DateiQuelle extends Quelle implements Closeable {

    private final RandomAccessFile datei;

    public DateiQuelle(File f) throws IOException {
        this.datei = new RandomAccessFile(f, "r");
    }

    public long laenge() throws IOException {
        return datei.length();
    }

    public int lesen(long pos, byte[] ziel, int off, int len) throws IOException {
        if (pos >= datei.length() || len <= 0) {
            return 0;
        }
        datei.seek(pos);
        int n = datei.read(ziel, off, len);
        return Math.max(n, 0);
    }

    public void close() throws IOException {
        datei.close();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/DateiQuelle: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/Leser  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/Leser" AS
package com.dan.ordx.quelle;

import java.io.EOFException;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * Lesezeiger ueber einer Quelle mit umschaltbarer Bytereihenfolge.
 *
 * Grundlage aller Formatleser: Ganzzahlen in Little- oder Big-Endian,
 * Kennungen (FourCC), Springen und Positionsangaben. Lesen ueber das Ende
 * hinaus wirft EOFException mit Position - die Leser machen daraus Befunde.
 */
public final class Leser {

    private final Quelle quelle;
    private final long laenge;
    private long pos;
    private boolean bigEndian;
    private final byte[] puffer = new byte[8];

    public Leser(Quelle quelle) throws IOException {
        this.quelle = quelle;
        this.laenge = quelle.laenge();
    }

    public Quelle quelle() {
        return quelle;
    }

    public Leser bigEndian() {
        bigEndian = true;
        return this;
    }

    public Leser littleEndian() {
        bigEndian = false;
        return this;
    }

    public long pos() {
        return pos;
    }

    public long laenge() {
        return laenge;
    }

    /** Byte bis zum Ende ab der aktuellen Position. */
    public long rest() {
        return laenge - pos;
    }

    public Leser setzen(long p) {
        this.pos = p;
        return this;
    }

    public Leser ueberspringen(long n) {
        this.pos += n;
        return this;
    }

    private void fuellen(int n) throws IOException {
        if (pos + n > laenge) {
            throw new EOFException("Inhalt endet bei Byte " + laenge + ", gebraucht bis " + (pos + n));
        }
        int gelesen = 0;
        while (gelesen < n) {
            int r = quelle.lesen(pos + gelesen, puffer, gelesen, n - gelesen);
            if (r <= 0) {
                throw new EOFException("Inhalt endet bei Byte " + (pos + gelesen));
            }
            gelesen += r;
        }
        pos += n;
    }

    public int u8() throws IOException {
        fuellen(1);
        return puffer[0] & 0xFF;
    }

    public int u16() throws IOException {
        fuellen(2);
        int a = puffer[0] & 0xFF;
        int b = puffer[1] & 0xFF;
        return bigEndian ? (a << 8) | b : (b << 8) | a;
    }

    public long u32() throws IOException {
        fuellen(4);
        long a = puffer[0] & 0xFF;
        long b = puffer[1] & 0xFF;
        long c = puffer[2] & 0xFF;
        long d = puffer[3] & 0xFF;
        return bigEndian ? (a << 24) | (b << 16) | (c << 8) | d : (d << 24) | (c << 16) | (b << 8) | a;
    }

    public int s32() throws IOException {
        return (int) u32();
    }

    /** Vier Byte als ASCII-Kennung (FourCC), z. B. "RIFF". */
    public String kennung() throws IOException {
        fuellen(4);
        return new String(puffer, 0, 4, StandardCharsets.ISO_8859_1);
    }

    public byte[] bytes(int n) throws IOException {
        if (pos + n > laenge) {
            throw new EOFException("Inhalt endet bei Byte " + laenge + ", gebraucht bis " + (pos + n));
        }
        byte[] b = quelle.bytes(pos, n);
        if (b.length < n) {
            throw new EOFException("Inhalt endet bei Byte " + (pos + b.length));
        }
        pos += n;
        return b;
    }

    /** n Byte als ISO-8859-1-Text. */
    public String text(int n) throws IOException {
        return new String(bytes(n), StandardCharsets.ISO_8859_1);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/Leser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/TiffVerzeichnis  (nutzt Leser)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/TiffVerzeichnis" AS
package com.dan.ordx.bild;

import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.HashMap;
import java.util.Map;

/**
 * Datenmodell einer TIFF-Datei, das TiffLeser (Struktur) und TiffDekoder
 * (Pixel) gemeinsam nutzen: Tag-Nummern, Verzeichnis-Eintraege, Seiten und
 * das Lesen ihrer Werte. Eigene Klasse, damit zwischen Leser und Dekoder kein
 * Zyklus entsteht (SqlExport ordnet die Quellen nach Abhaengigkeiten).
 */
final class TiffVerzeichnis {

    static final int BREITE = 256;
    static final int HOEHE = 257;
    static final int BITS = 258;
    static final int KOMPRESSION = 259;
    static final int FARBMODELL = 262;
    static final int FUELLFOLGE = 266;
    static final int STREIFEN = 273;
    static final int KANAELE = 277;
    static final int ZEILEN = 278;
    static final int STREIFEN_BYTES = 279;
    static final int PLANAR = 284;
    static final int PRAEDIKTOR = 317;
    static final int FARBTABELLE = 320;
    static final int KACHEL_BREITE = 322;
    static final int KACHEL_HOEHE = 323;
    static final int KACHELN = 324;
    static final int KACHEL_BYTES = 325;
    static final int TINTENSATZ = 332;
    static final int ZUSATZKANAL = 338;
    static final int ZAHLENFORMAT = 339;
    static final int XMP = 700;
    static final int EXIF = 34665;
    static final int GPS = 34853;

    /** Ein Eintrag eines Verzeichnisses: Typ, Anzahl und Lage der Werte. */
    static final class Eintrag {
        final int typ;
        final long anzahl;
        final long pos;

        Eintrag(int typ, long anzahl, long pos) {
            this.typ = typ;
            this.anzahl = anzahl;
            this.pos = pos;
        }
    }

    /** Eine Seite: die Eintraege ihres Verzeichnisses. */
    static final class Seite {
        final int nummer;
        final Map<Integer, Eintrag> tags = new HashMap<Integer, Eintrag>();
        long naechste;

        Seite(int nummer) {
            this.nummer = nummer;
        }
    }

    private TiffVerzeichnis() {
    }

    /** Groesse eines Werts in Byte nach TIFF-Typ; 0 = unbekannt. */
    static int groesse(int typ) {
        switch (typ) {
            case 1: case 2: case 6: case 7:
                return 1;
            case 3: case 8:
                return 2;
            case 4: case 9: case 11: case 13:
                return 4;
            case 5: case 10: case 12:
                return 8;
            default:
                return 0;
        }
    }

    /** Ganzzahliger Wert i eines Eintrags (BYTE, SHORT, LONG, IFD). */
    static long wert(Leser l, Eintrag e, int i) throws IOException {
        int g = groesse(e.typ);
        l.setzen(e.pos + (long) i * g);
        if (g == 1) {
            return l.u8();
        }
        if (g == 2) {
            return e.typ == 8 ? (short) l.u16() : l.u16();
        }
        return l.u32();
    }

    static long[] werte(Leser l, Eintrag e) throws IOException {
        long[] w = new long[(int) Math.min(e.anzahl, 1 << 24)];
        for (int i = 0; i < w.length; i++) {
            w[i] = wert(l, e, i);
        }
        return w;
    }

    /** Erster Wert eines Tags oder vorgabe. */
    static long zahl(Leser l, Seite s, int tag, long vorgabe) throws IOException {
        Eintrag e = s.tags.get(tag);
        return e == null || e.anzahl < 1 ? vorgabe : wert(l, e, 0);
    }

    static String kompression(int k, int praediktor) {
        switch (k) {
            case 1: return "NONE";
            case 2: return "HUFFMAN3";
            case 3: return "FAX3";
            case 4: return "FAX4";
            case 5: return praediktor == 2 ? "LZWHDIFF" : "LZW";
            case 6:
            case 7: return "JPEG";
            case 8:
            case 32946: return "DEFLATE";
            case 32773: return "PACKBITS";
            default: return "TIFF-" + k;
        }
    }

    /** Ein Zusatzkanal ist Alpha (ExtraSamples 1 = vormultipliziert, 2 = nicht). */
    static boolean alpha(Leser l, Seite s, int spp, int fm) throws IOException {
        int farben = fm == 0 || fm == 1 || fm == 3 ? 1 : fm == 5 ? 4 : 3;
        if (spp <= farben) {
            return false;
        }
        long z = zahl(l, s, ZUSATZKANAL, 0);
        return z == 1 || z == 2;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/TiffVerzeichnis: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/film/Filmkontext  (nutzt Ergebnis, Meldung, Runden, Leser, Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/film/Filmkontext" AS
package com.dan.ordx.film;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.Runden;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Gemeinsamer Zustand beim Lesen eines Films: Quelle, Ergebnis und das, was
 * die Leser (AviLeser, AtomLeser) finden - Masse, Bildrate, Lage jedes
 * Einzelbilds, Tonspur, Metadaten. FilmLeser macht daraus die Eigenschaften,
 * dekodiert in VOLL und entnimmt Einzelbilder.
 *
 * Rechenregeln (Stufe 3c, ganzzahlig, "halb auf" gerundet):
 * dauer_ms = Dauer (Bruch) auf ms; dauer_s = ORDVideo.videoDuration;
 * bildrate = rate/scale gerundet (ORDVideo.frameRate), genau als Bruch;
 * bitrate = Byte aller Bild- und Tonbloecke * 8 / Dauer;
 * farben = Palettengroesse oder 2^Farbtiefe (hoechstens 2^24);
 * aufloesung = dpi aus der Bildbeschreibung, sonst keine Angabe.
 */
final class Filmkontext {

    /** Bildkodierungen, die ORDX dekodiert. */
    static final int KEIN_DEKODER = 0;
    static final int JPEG = 1;
    static final int DIB = 2;
    static final int RAW = 3;

    final Quelle q;
    final long n;
    final Ergebnis e;

    boolean kopfGelesen;

    // Bild
    boolean bildspur;
    String kompression;
    Integer breite;
    Integer hoehe;
    Integer farbtiefe;
    Long farben;
    Integer aufloesung;
    long rate;
    long scale;
    /** Dauer als Bruch dauerZaehler/dauerNenner Sekunden. */
    long dauerZaehler;
    long dauerNenner;
    /** Lage der Einzelbilder: {Position, Laenge}. */
    final List<long[]> bilder = new ArrayList<long[]>();
    long nutzBytes;
    int bildDekoder;
    String ohneBildDekoder;
    /** DIB: Bit je Pixel, Zeilen von unten, Palette (BGRA je Eintrag) und Zeilenlaenge. */
    int dibBits;
    boolean dibVonUnten = true;
    byte[] palette;
    int zeile;

    // Ton
    boolean ton;
    String tonKodierung;
    String tonKompression;
    Long tonRate;
    Integer tonKanaele;
    Integer tonBits;
    Long tonWerte;
    int tonDarstellung;
    String ohneTonDekoder;
    /** Lage der Tondaten: {Position, Laenge} je Block. */
    final List<long[]> tonBloecke = new ArrayList<long[]>();

    // Metadaten
    String metadaten;
    String zeichensatz;
    boolean gps;

    Filmkontext(Quelle q, Ergebnis e) throws IOException {
        this.q = q;
        this.n = q.laenge();
        this.e = e;
    }

    Leser leser() throws IOException {
        return new Leser(q);
    }

    void befund(Meldung m, Object... werte) {
        e.befund(m, werte);
    }

    /** Befund an einer Stelle (ab 0.4.1; die Stelle sieht nur der Beobachter). */
    void befundBei(long stelle, Meldung m, Object... werte) {
        e.befundBei(stelle, m, werte);
    }

    /** Wird der Aufbau beobachtet (ab 0.4.1)? */
    boolean beobachtet() {
        return e.beobachtet();
    }

    /** Ein Block fuer den Beobachter (siehe com.dan.ordx.Beobachter). */
    void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        e.block(ebene, kennung, versatz, laenge, kopf, text);
    }

    /** Vier Byte an Stelle p sind eine lesbare Kennung (FourCC)? */
    boolean kennung(long p) throws IOException {
        if (p < 0 || p + 4 > n) {
            return false;
        }
        byte[] b = q.bytes(p, 4);
        for (byte x : b) {
            int c = x & 0xFF;
            if (c < 0x20 || c > 0x7E) {
                return false;
            }
        }
        return true;
    }

    /** 2^Bit, hoechstens 2^24. */
    static long farbenAus(int bits) {
        return 1L << Math.max(0, Math.min(bits, 24));
    }

    /** Eigenschaften als Film (Schluessel wie im Manifest). */
    void alsFilm() {
        e.wert("kompression", kompression);
        e.wert("breite", breite);
        e.wert("hoehe", hoehe);
        e.wert("farbtiefe", farbtiefe);
        e.wert("farben", farben);
        e.wert("aufloesung", aufloesung);
        if (rate > 0 && scale > 0) {
            e.wert("bildrate", Runden.halbAuf(rate, scale));
            e.wert("bildrate_genau", Runden.bruch(rate, scale));
        }
        if (kopfGelesen) {
            e.wert("einzelbilder", bilder.size());
        }
        dauer();
        if (dauerZaehler > 0 && dauerNenner > 0) {
            e.wert("bitrate", Runden.halbAuf(nutzBytes * 8 * dauerNenner, dauerZaehler));
        }
        if (kopfGelesen) {
            e.wert("ton", ton);
        }
        if (ton) {
            e.wert("ton_kodierung", tonKodierung);
            e.wert("ton_kompression", tonKompression);
            e.wert("ton_abtastrate", tonRate);
            e.wert("ton_kanaele", tonKanaele);
            e.wert("ton_bits", tonBits);
        }
        e.wert("metadaten", metadaten);
        e.wert("zeichensatz", zeichensatz);
        if (kopfGelesen) {
            e.wert("gps", gps);
        }
    }

    /** Eigenschaften als Klang (MP4 ohne Bildspur, Format MP4A). */
    void alsTon() {
        e.wert("kodierung", tonKodierung);
        e.wert("kompression", tonKompression);
        e.wert("kanaele", tonKanaele);
        e.wert("abtastrate", tonRate);
        e.wert("bits", tonBits);
        e.wert("einzelwerte", tonWerte);
        dauer();
        e.wert("metadaten", metadaten);
        e.wert("zeichensatz", zeichensatz);
    }

    private void dauer() {
        if (dauerZaehler >= 0 && dauerNenner > 0 && kopfGelesen) {
            long ms = Runden.halbAuf(dauerZaehler * 1000, dauerNenner);
            e.wert("dauer_ms", ms);
            e.wert("dauer_s", Runden.halbAuf(ms, 1000));
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/film/Filmkontext: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/Pruefsumme  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/Pruefsumme" AS
package com.dan.ordx.quelle;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

/** SHA-256 ueber den ganzen Inhalt einer Quelle, in 64-KB-Schritten. */
public final class Pruefsumme {

    private Pruefsumme() {
    }

    /** SHA-256 als 64 Hexziffern in Kleinschrift. */
    public static String sha256(Quelle q) throws IOException {
        MessageDigest md;
        try {
            md = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IOException("SHA-256 nicht verfuegbar", e);
        }
        long n = q.laenge();
        byte[] b = new byte[65536];
        long pos = 0;
        while (pos < n) {
            int r = q.lesen(pos, b, 0, (int) Math.min(b.length, n - pos));
            if (r <= 0) {
                throw new IOException("Quelle endet vorzeitig bei Byte " + pos);
            }
            md.update(b, 0, r);
            pos += r;
        }
        StringBuilder sb = new StringBuilder(64);
        for (byte x : md.digest()) {
            sb.append(String.format(Locale.ROOT, "%02x", x & 0xFF));
        }
        return sb.toString();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/Pruefsumme: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/PufferQuelle  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/PufferQuelle" AS
package com.dan.ordx.quelle;

import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Blockpuffer vor einer langsamen Quelle (LOB in der Datenbank).
 *
 * Liest in festen Bloecken (Standard 64 KB) und haelt die zuletzt benutzten
 * Bloecke vor (Standard 16, also 1 MB). Leser springen so beliebig im Inhalt,
 * ohne dass ein grosses Medium ganz in den Speicher muss.
 */
public final class PufferQuelle extends Quelle {

    public static final int BLOCK = 64 * 1024;
    public static final int BLOECKE = 16;

    private final Quelle innen;
    private final int block;
    private final long laenge;
    private final Map<Long, byte[]> puffer;
    private long zugriffe;
    private long nachgeladen;

    public PufferQuelle(Quelle innen) throws IOException {
        this(innen, BLOCK, BLOECKE);
    }

    public PufferQuelle(Quelle innen, int block, final int bloecke) throws IOException {
        this.innen = innen;
        this.block = block;
        this.laenge = innen.laenge();
        this.puffer = new LinkedHashMap<Long, byte[]>(bloecke * 2, 0.75f, true) {
            private static final long serialVersionUID = 1L;

            protected boolean removeEldestEntry(Map.Entry<Long, byte[]> eldest) {
                return size() > bloecke;
            }
        };
    }

    public long laenge() {
        return laenge;
    }

    public int lesen(long pos, byte[] ziel, int off, int len) throws IOException {
        if (pos >= laenge || len <= 0) {
            return 0;
        }
        int gesamt = 0;
        while (len > 0 && pos < laenge) {
            long nr = pos / block;
            byte[] b = block(nr);
            int inBlock = (int) (pos - nr * block);
            int n = Math.min(len, b.length - inBlock);
            if (n <= 0) {
                break;
            }
            System.arraycopy(b, inBlock, ziel, off, n);
            pos += n;
            off += n;
            len -= n;
            gesamt += n;
        }
        return gesamt;
    }

    private byte[] block(long nr) throws IOException {
        zugriffe++;
        byte[] b = puffer.get(nr);
        if (b == null) {
            nachgeladen++;
            long start = nr * block;
            int n = (int) Math.min(block, laenge - start);
            b = new byte[n];
            int gelesen = 0;
            while (gelesen < n) {
                int r = innen.lesen(start + gelesen, b, gelesen, n - gelesen);
                if (r <= 0) {
                    throw new IOException("Quelle endet vorzeitig bei Byte " + (start + gelesen));
                }
                gelesen += r;
            }
            puffer.put(nr, b);
        }
        return b;
    }

    /** Statistik fuer Pruefungen: Blockzugriffe und davon nachgeladen. */
    public String statistik() {
        return zugriffe + " Zugriffe, " + nachgeladen + " Bloecke geladen";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/PufferQuelle: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/QuellenStrom  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/QuellenStrom" AS
package com.dan.ordx.quelle;

import java.io.IOException;
import java.io.InputStream;

/**
 * Liest eine Quelle der Reihe nach, fuer ImageIO und den XML-Parser; optional
 * nur einen Ausschnitt (Einzelbild im Film, Strom im PDF).
 */
public final class QuellenStrom extends InputStream {

    private final Quelle quelle;
    private final long ende;
    private long pos;
    private final byte[] eins = new byte[1];

    /** Ab start bis zum Ende der Quelle. */
    public QuellenStrom(Quelle quelle, long start) throws IOException {
        this(quelle, start, quelle.laenge() - start);
    }

    /** Nur laenge Byte ab start (begrenzt auf das Ende der Quelle). */
    public QuellenStrom(Quelle quelle, long start, long laenge) throws IOException {
        this.quelle = quelle;
        this.ende = Math.min(quelle.laenge(), start + Math.max(0, laenge));
        this.pos = start;
    }

    public int read() throws IOException {
        int n = read(eins, 0, 1);
        return n <= 0 ? -1 : eins[0] & 0xFF;
    }

    public int read(byte[] b, int off, int len) throws IOException {
        if (len == 0) {
            return 0;
        }
        if (pos >= ende) {
            return -1;
        }
        int n = quelle.lesen(pos, b, off, (int) Math.min(len, ende - pos));
        if (n <= 0) {
            return -1;
        }
        pos += n;
        return n;
    }

    public long skip(long n) {
        long s = Math.max(0, Math.min(n, ende - pos));
        pos += s;
        return s;
    }

    public int available() {
        return (int) Math.min(Integer.MAX_VALUE, ende - pos);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/QuellenStrom: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/XmlPruefung  (nutzt Ergebnis, Meldung, Quelle, QuellenStrom)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/XmlPruefung" AS
package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.QuellenStrom;
import java.io.IOException;
import java.io.StringReader;
import javax.xml.parsers.SAXParser;
import javax.xml.parsers.SAXParserFactory;
import org.xml.sax.EntityResolver;
import org.xml.sax.InputSource;
import org.xml.sax.SAXException;
import org.xml.sax.SAXParseException;
import org.xml.sax.helpers.DefaultHandler;

/**
 * Prueft XML und GPX auf Wohlgeformtheit (SAX, mit Namensraeumen). Externe
 * Entitaeten und DTDs werden nicht geladen. Nicht wohlgeformt ist eine
 * WARNUNG (ORDX-0508): Der Inhalt ist als Text lesbar. Einen Zeichensatz, den
 * der Parser nicht kennt, hat die Erkennung schon gemeldet (ORDX-0502); dann
 * bleibt es bei einem Hinweis.
 */
final class XmlPruefung {

    /** Laedt nichts von aussen (benannte Klasse, README Regel 4). */
    static final class KeinLaden extends DefaultHandler implements EntityResolver {
        public InputSource resolveEntity(String publicId, String systemId) {
            return new InputSource(new StringReader(""));
        }
    }

    private XmlPruefung() {
    }

    private static void merkmal(SAXParserFactory f, String name, boolean wert) {
        try {
            f.setFeature(name, wert);
        } catch (Exception e) {
            // Parser kennt das Merkmal nicht (z. B. in der OJVM) - der EntityResolver sichert trotzdem ab
        }
    }

    /**
     * Byte-Stelle zu Zeile und Spalte des Parsers (fuer den Beobachter, ab 0.4.1):
     * Zeilen enden mit LF, CR oder CRLF; Spalten zaehlen Zeichen. Bei UTF-8 gelten
     * Folgebytes nicht als Zeichen; UTF-16 und UTF-32 bleiben ohne Stelle (-1).
     */
    static long stelle(Quelle q, Ergebnis e, int zeile, int spalte) {
        try {
            Object zs = e.wert("zeichensatz");
            String z = zs == null ? "UTF-8" : zs.toString().toUpperCase(java.util.Locale.ROOT);
            if (zeile < 1 || z.startsWith("UTF-16") || z.startsWith("UTF-32")) {
                return -1;
            }
            boolean utf8 = z.equals("UTF-8");
            long n = q.laenge();
            byte[] b = q.bytes(0, (int) Math.min(n, 64L * 1024 * 1024));
            int p = b.length >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF ? 3 : 0;
            int nr = 1;
            while (nr < zeile && p < b.length) {
                if (b[p] == '\n') {
                    nr++;
                } else if (b[p] == '\r') {
                    if (p + 1 >= b.length || b[p + 1] != '\n') {
                        nr++;
                    }
                }
                p++;
            }
            int zeichen = 1;
            while (zeichen < spalte && p < b.length && b[p] != '\n' && b[p] != '\r') {
                p++;
                while (utf8 && p < b.length && (b[p] & 0xC0) == 0x80) {
                    p++;
                }
                zeichen++;
            }
            return Math.min(p, Math.max(0, n - 1));
        } catch (IOException | RuntimeException x) {
            return -1;
        }
    }

    static void pruefen(Quelle q, Ergebnis e) throws IOException {
        SAXParserFactory f = SAXParserFactory.newInstance();
        f.setNamespaceAware(true);
        f.setValidating(false);
        merkmal(f, "http://xml.org/sax/features/external-general-entities", false);
        merkmal(f, "http://xml.org/sax/features/external-parameter-entities", false);
        merkmal(f, "http://apache.org/xml/features/nonvalidating/load-external-dtd", false);
        KeinLaden h = new KeinLaden();
        try {
            SAXParser p = f.newSAXParser();
            org.xml.sax.XMLReader r = p.getXMLReader();
            r.setEntityResolver(h);
            r.setContentHandler(h);
            r.setErrorHandler(h);
            r.parse(new InputSource(new QuellenStrom(q, 0)));
        } catch (SAXParseException x) {
            long stelle = e.beobachtet() ? stelle(q, e, x.getLineNumber(), x.getColumnNumber()) : -1;
            e.befundBei(stelle, Meldung.XML_NICHT_WOHLGEFORMT, "Zeile " + x.getLineNumber() + ", Spalte "
                        + x.getColumnNumber() + ": " + x.getMessage());
        } catch (SAXException x) {
            e.befund(Meldung.XML_NICHT_WOHLGEFORMT, String.valueOf(x.getMessage()));
        } catch (java.io.UnsupportedEncodingException x) {
            // die Erkennung meldet den unbekannten Zeichensatz schon (ORDX-0502)
            e.befund(Meldung.DOKUMENT_KOPF_ABWEICHUNG, "XML nicht geprueft: Zeichensatz " + x.getMessage()
                     + " kennt der Parser nicht");
        } catch (java.io.CharConversionException x) {
            // Bytes passen nicht zum erklaerten Zeichensatz: nach XML 1.0 ein schwerer Fehler
            e.befund(Meldung.XML_NICHT_WOHLGEFORMT, "Zeichen passen nicht zum Zeichensatz: " + x.getMessage());
        } catch (javax.xml.parsers.ParserConfigurationException x) {
            e.befund(Meldung.DOKUMENT_KOPF_ABWEICHUNG, "XML-Parser nicht verfuegbar: " + x.getMessage());
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/XmlPruefung: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/dokument/DokumentLeser  (nutzt Ergebnis, Format, Optionen, Quelle, PdfLeser, Sprache, XmlPruefung)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/dokument/DokumentLeser" AS
package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Optionen;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.Charset;

/**
 * Einstieg des Dokumentlesers (Stufe 3c). Zeichensatz, BOM und Zeilenende
 * bestimmt schon die Erkennung (Stufe 3a). Hier: PDF (Seiten, Version,
 * Fassungen, Infoverzeichnis, XMP, Verschluesselung), XML/GPX
 * (Wohlgeformtheit), und fuer alle die Sprache aus Angaben im Dokument.
 *
 * Ergebnis: sprache (nur mit Angabe), seiten (PDF: gezaehlt, sonst 0).
 */
public final class DokumentLeser {

    /** So viel Text am Anfang wird nach Sprachangaben durchsucht. */
    private static final int FENSTER = 256 * 1024;

    private DokumentLeser() {
    }

    public static void lesen(Quelle q, Ergebnis e, Optionen o) throws IOException {
        Format f = e.format();
        if (f == Format.PDF) {
            PdfLeser.lesen(q, e);
            return;
        }
        if (e.beobachtet()) {
            textbloecke(q, e);
        }
        String text = anfang(q, e);
        String sprache = null;
        if (f == Format.HTML) {
            sprache = Sprache.html(text);
        } else if (f == Format.XML || f == Format.GPX) {
            sprache = Sprache.xml(text);
        } else if (f == Format.RTF) {
            sprache = Sprache.rtf(text);
        }
        e.wert("sprache", sprache);
        e.wert("seiten", 0);
        if (f == Format.XML || f == Format.GPX) {
            XmlPruefung.pruefen(q, e);
        }
    }

    /**
     * Fuer den Beobachter (ab 0.4.1): Byte-Reihenfolge-Marke und Text mit
     * Zeichensatz, Zeilenende und Zahl der Zeilen.
     */
    private static void textbloecke(Quelle q, Ergebnis e) throws IOException {
        long n = q.laenge();
        byte[] b = q.bytes(0, (int) Math.min(4, n));
        int bom = 0;
        String art = null;
        if (b.length >= 4 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE && b[2] == 0 && b[3] == 0
                || b.length >= 4 && b[0] == 0 && b[1] == 0 && (b[2] & 0xFF) == 0xFE && (b[3] & 0xFF) == 0xFF) {
            bom = 4;
            art = "UTF-32";
        } else if (b.length >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            bom = 3;
            art = "UTF-8";
        } else if (b.length >= 2 && ((b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF
                || (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE)) {
            bom = 2;
            art = (b[0] & 0xFF) == 0xFE ? "UTF-16BE" : "UTF-16LE";
        }
        if (bom > 0) {
            e.block(0, "BOM", 0, bom, 0, "Byte-Reihenfolge-Marke " + art);
        }
        long zeilen = 0;
        int breite = art != null && art.startsWith("UTF-16") ? 2 : art != null && art.startsWith("UTF-32") ? 4 : 1;
        boolean gross = art != null && (art.endsWith("BE") || art.equals("UTF-32") && bom == 4 && b[0] == 0);
        for (long p = bom; p < n; p += 1 << 16) {
            byte[] t = q.bytes(p, (int) Math.min(1 << 16, n - p));
            for (int i = 0; i < t.length; i += breite) {
                int stelle = breite == 1 ? i : gross ? i + breite - 1 : i;
                if (stelle < t.length && t[stelle] == '\n') {
                    zeilen++;
                }
            }
        }
        Object zs = e.wert("zeichensatz");
        Object ze = e.wert("zeilenende");
        e.block(0, "Text", bom, n - bom, 0, (zs == null ? "Text" : zs.toString()) + ", " + (zeilen + 1) + " Zeilen"
                + (ze == null ? "" : ", Zeilenende " + ze));
    }

    /** Der Anfang als Text im erkannten Zeichensatz (ohne BOM). */
    private static String anfang(Quelle q, Ergebnis e) throws IOException {
        byte[] b = q.bytes(0, (int) Math.min(FENSTER, q.laenge()));
        Object zs = e.wert("zeichensatz");
        Charset cs;
        try {
            cs = Charset.forName(zs == null ? "ISO-8859-1" : zs.toString());
        } catch (RuntimeException x) {
            cs = Charset.forName("ISO-8859-1");
        }
        String t = new String(b, cs);
        return t.length() > 0 && t.charAt(0) == '\ufeff' ? t.substring(1) : t;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/dokument/DokumentLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/Senke
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/Senke" AS
package com.dan.ordx.quelle;

import java.io.IOException;

/**
 * Nimmt Bytes fuer eine Pruefsumme auf: die dekodierten Pixel des ersten
 * Einzelbilds (RGBA, Stufe 3b) oder die Abtastwerte eines Klangs (16 Bit,
 * Little-Endian, Kanaele verschraenkt, Stufe 3c).
 *
 * Ausserhalb der Datenbank rechnet DigestSenke die SHA-256 in Java. In der
 * Datenbank schreibt BlobSenke in einen temporaeren BLOB, und DBMS_CRYPTO
 * rechnet die Pruefsumme (SHA-256 in Java ist in der OJVM zu langsam,
 * Rauchtest Stufe 3a). Abstrakte Klasse statt Interface: README Regel 3.
 */
public abstract class Senke {

    /** Haengt Bytes an. */
    public abstract void schreiben(byte[] b, int off, int len) throws IOException;

    /** Verwirft alles Geschriebene, z. B. wenn das Dekodieren abbricht. */
    public abstract void verwerfen() throws IOException;

    /** SHA-256 als 64 Hexziffern; null, wenn sie ausserhalb von Java entsteht (BlobSenke). */
    public abstract String sha256() throws IOException;

    /**
     * Ab 0.5.0 (Bildwerkstatt): true, wenn auch verlustbehaftete Formate (JPEG)
     * ihre Pixel liefern sollen. Fuer Pruefsummen nicht: die gibt es nur bei
     * verlustfreien Formaten.
     */
    public boolean auchVerlustbehaftet() {
        return false;
    }

    /** Ab 0.5.0: Seite eines mehrseitigen Bildes (TIFF), deren Pixel kommen sollen; 0 = erste. */
    public int seite() {
        return 0;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/Senke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/RasterSenke  (nutzt Senke, Rasterbild)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/RasterSenke" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.quelle.Senke;
import java.io.IOException;

/**
 * Nimmt die Pixel eines Bildes als Zeilen auf (RGBA, 8 Bit je Kanal, Zeilen
 * von oben) und legt sie als ARGB-Feld ab - der Weg der Bildleser in die
 * Bildwerkstatt. Anders als die Senken der Pruefsumme nimmt sie auch JPEG
 * und eine beliebige Seite eines TIFF.
 *
 * Jeder Aufruf von schreiben ist eine Zeile (so rufen alle Leser die Senke
 * auf); die Breite ergibt sich aus der ersten Zeile. Fertig ist das Bild,
 * wenn der Leser die Pruefsumme abfragt (Bildkontext.pixelEnde); bricht er
 * ab, verwirft er alles.
 */
final class RasterSenke extends Senke {

    private final int seite;
    private int breite = -1;
    private int hoehe;
    private int[] argb = new int[0];
    private boolean fertig;
    private boolean zuGross;

    RasterSenke(int seite) {
        this.seite = seite;
    }

    public void schreiben(byte[] b, int off, int len) throws IOException {
        if (len % 4 != 0 || breite >= 0 && len != 4 * breite) {
            throw new IOException("Zeile mit " + len + " Byte passt nicht zur Breite " + breite);
        }
        if (breite < 0) {
            breite = len / 4;
        }
        long noetig = (long) (hoehe + 1) * breite;
        if (noetig > Rasterbild.MAX_PIXEL) {
            zuGross = true;
            throw new IOException("mehr als " + Rasterbild.MAX_PIXEL + " Pixel");
        }
        if (noetig > argb.length) {
            int neu = (int) Math.min(Rasterbild.MAX_PIXEL, Math.max(noetig, Math.max(256L * breite, 2L * argb.length)));
            argb = java.util.Arrays.copyOf(argb, neu);
        }
        int z = hoehe * breite;
        for (int x = 0; x < breite; x++) {
            int p = off + 4 * x;
            argb[z + x] = (b[p + 3] & 0xFF) << 24 | (b[p] & 0xFF) << 16 | (b[p + 1] & 0xFF) << 8 | (b[p + 2] & 0xFF);
        }
        hoehe++;
    }

    public void verwerfen() {
        breite = -1;
        hoehe = 0;
        argb = new int[0];
        fertig = false;
    }

    /** Der Leser ist am Ende des Bildes: das Raster ist vollstaendig. */
    public String sha256() {
        fertig = true;
        return null;
    }

    public boolean auchVerlustbehaftet() {
        return true;
    }

    public int seite() {
        return seite;
    }

    boolean fertig() {
        return fertig && breite > 0 && hoehe > 0;
    }

    /** Hat das Bild mehr Pixel als Rasterbild.MAX_PIXEL? Dann brach der Leser ab. */
    boolean zuGross() {
        return zuGross;
    }

    int breite() {
        return breite;
    }

    int hoehe() {
        return hoehe;
    }

    /** Das Feld in genau der Groesse des Bildes. */
    int[] argb() {
        int n = breite * hoehe;
        return argb.length == n ? argb : java.util.Arrays.copyOf(argb, n);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/RasterSenke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/Bildkontext  (nutzt Ergebnis, Format, Meldung, Leser, Quelle, Senke, Bildfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/Bildkontext" AS
package com.dan.ordx.bild;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.EOFException;
import java.io.IOException;

/**
 * Gemeinsamer Zustand beim Lesen eines Bildes: Quelle, Ergebnis, Pruefumfang
 * und die gefundenen Eigenschaften. Die Leser setzen die Eigenschaften hier;
 * abschliessen() schreibt sie in fester Reihenfolge ins Ergebnis - auch nach
 * einem Abbruch, damit ORD_Studio zeigen kann, wie weit das Lesen kam.
 */
final class Bildkontext {

    /** Bis zu dieser Pixelzahl wird in VOLL dekodiert (64 Megapixel). */
    static final long MAX_PIXEL = 64L * 1024 * 1024;

    final Quelle q;
    final long n;
    final Ergebnis e;
    final Format format;
    final boolean voll;
    private final Senke senke;

    /** true, sobald Kopf und Masse gelesen sind (fuer die Art des Befunds bei Dateiende). */
    boolean kopfGelesen;
    /** true waehrend des Dekodierens (Laufzeitfehler sind dann Dekodierfehler). */
    boolean imDekoder;

    private Integer breite;
    private Integer hoehe;
    private String inhalt;
    private String kompression;
    private Integer einzelbilder;
    private boolean exif;
    private boolean xmp;
    private boolean gps;

    private boolean pixelLaeuft;
    private long pixelBytes;

    Bildkontext(Quelle q, Ergebnis e, boolean voll, Senke senke) throws IOException {
        this.q = q;
        this.n = q.laenge();
        this.e = e;
        this.format = e.format();
        this.voll = voll;
        this.senke = senke;
    }

    Leser leser() throws IOException {
        return new Leser(q);
    }

    /** Genau len Byte ab pos; wirft EOFException, wenn der Inhalt vorher endet. */
    byte[] bytes(long pos, int len) throws IOException {
        if (pos < 0 || pos + len > n) {
            throw new EOFException("Inhalt endet bei Byte " + n + ", gebraucht bis " + (pos + len));
        }
        byte[] b = q.bytes(pos, len);
        if (b.length < len) {
            throw new EOFException("Inhalt endet bei Byte " + (pos + b.length));
        }
        return b;
    }

    // ------------------------------------------------------- Eigenschaften

    /** Setzt Breite und Hoehe; 0 oder unplausibel grosse Masse brechen ab. */
    void masse(long w, long h) throws Bildfehler {
        if (w <= 0 || h <= 0 || w > Integer.MAX_VALUE || h > Integer.MAX_VALUE) {
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, w + " x " + h + " Pixel");
        }
        breite = (int) w;
        hoehe = (int) h;
        kopfGelesen = true;
    }

    int breite() {
        return breite == null ? 0 : breite;
    }

    int hoehe() {
        return hoehe == null ? 0 : hoehe;
    }

    void inhalt(String s) {
        inhalt = s;
    }

    void kompression(String s) {
        kompression = s;
    }

    void einzelbilder(int anzahl) {
        einzelbilder = anzahl;
    }

    void exif(boolean b) {
        exif |= b;
    }

    void xmp(boolean b) {
        xmp |= b;
    }

    void gps(boolean b) {
        gps |= b;
    }

    void befund(Meldung m, Object... werte) {
        e.befund(m, werte);
    }

    /** Befund an einer Stelle (ab 0.4.1; die Stelle sieht nur der Beobachter). */
    void befundBei(long stelle, Meldung m, Object... werte) {
        e.befundBei(stelle, m, werte);
    }

    /** Daten hinter dem Ende: Hinweis, wenn es welche gibt; mit Block fuer den Beobachter. */
    void restPruefen(long ende) {
        if (ende < n) {
            if (e.beobachtet()) {
                e.block(0, "Rest", ende, n - ende, 0, "Daten nach dem Ende des Bildes");
            }
            e.befundBei(ende, Meldung.DATEN_NACH_ENDE, n - ende);
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Wird der Aufbau beobachtet (ab 0.4.1)? Nur dann lohnen Blocktexte. */
    boolean beobachtet() {
        return e.beobachtet();
    }

    /** Ein Block fuer den Beobachter (siehe com.dan.ordx.Beobachter). */
    void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        e.block(ebene, kennung, versatz, laenge, kopf, text);
    }

    /** Darf dekodiert werden? Sonst Warnung (zu gross). */
    boolean dekodierbar() {
        if ((long) breite() * hoehe() > MAX_PIXEL) {
            e.befund(Meldung.NICHT_DEKODIERT, "zu gross (" + breite() + " x " + hoehe() + " Pixel)");
            return false;
        }
        return true;
    }

    // ---------------------------------------------------------------- Pixel

    /**
     * Pixel gewuenscht: VOLL, mit Senke, verlustfreies Format - oder (ab 0.5.0)
     * eine Senke der Bildwerkstatt, die auch JPEG-Pixel nimmt.
     */
    boolean pixelGewuenscht() {
        return voll && senke != null && (format != Format.JFIF || senke.auchVerlustbehaftet());
    }

    /** Seite, deren Pixel in die Senke gehen (ab 0.5.0, TIFF); 0 = erste. */
    int seite() {
        return senke == null ? 0 : senke.seite();
    }

    void pixelBeginn() throws IOException {
        if (pixelGewuenscht()) {
            senke.verwerfen();
            pixelLaeuft = true;
            pixelBytes = 0;
        }
    }

    /** Eine Zeile RGBA (len = 4 * Breite). */
    void pixelZeile(byte[] rgba, int len) throws IOException {
        if (pixelLaeuft) {
            senke.schreiben(rgba, 0, len);
            pixelBytes += len;
        }
    }

    /** Erstes Einzelbild vollstaendig: Pruefsumme eintragen. */
    void pixelEnde() throws IOException {
        if (pixelLaeuft) {
            pixelLaeuft = false;
            e.wert("pixel_sha256", senke.sha256());
            e.wert("pixel_bytes", pixelBytes);
        }
    }

    void pixelVerwerfen() {
        if (senke != null && (pixelLaeuft || pixelBytes > 0)) {
            pixelLaeuft = false;
            pixelBytes = 0;
            e.wert("pixel_sha256", null);
            e.wert("pixel_bytes", null);
            try {
                senke.verwerfen();
            } catch (IOException ex) {
                // nichts mehr zu retten; die Pruefsumme fehlt ohnehin
            }
        }
    }

    /** Schreibt die Eigenschaften in fester Reihenfolge (Schluessel wie im Manifest). */
    void abschliessen() {
        Object ps = e.wert("pixel_sha256");
        Object pb = e.wert("pixel_bytes");
        e.wert("pixel_sha256", null);
        e.wert("pixel_bytes", null);
        e.wert("breite", breite);
        e.wert("hoehe", hoehe);
        e.wert("inhaltsformat", inhalt);
        e.wert("kompression", kompression);
        e.wert("einzelbilder", einzelbilder);
        e.wert("exif", exif);
        e.wert("xmp", xmp);
        e.wert("gps", gps);
        e.wert("pixel_sha256", ps);
        e.wert("pixel_bytes", pb);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/Bildkontext: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/ImageIoDekoder  (nutzt Meldung, QuellenStrom, Bildkontext, Bildfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/ImageIoDekoder" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.QuellenStrom;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.event.IIOReadWarningListener;
import javax.imageio.stream.ImageInputStream;
import javax.imageio.stream.MemoryCacheImageInputStream;

/**
 * Dekodiert mit ImageIO (JPEG, PNG, GIF, BMP). Ohne Plattencache: In der OJVM
 * soll ImageIO keine Dateien anlegen. Warnungen des Dekoders werden Befunde.
 */
final class ImageIoDekoder {

    /** Sammelt Warnungen von ImageIO (benannte Klasse statt anonymer, siehe README Regel 4). */
    static final class Warnungen implements IIOReadWarningListener {
        final List<String> texte = new ArrayList<String>();

        public void warningOccurred(ImageReader quelle, String warnung) {
            if (texte.size() < 5) {
                texte.add(warnung);
            }
        }
    }

    private ImageIoDekoder() {
    }

    /**
     * Liest alle Einzelbilder (hoechstens max) und gibt das erste zurueck.
     *
     * @param erwartet erwartete Zahl der Einzelbilder (0 = nicht pruefen)
     */
    static BufferedImage lesen(Bildkontext k, String format, int erwartet) throws IOException, Bildfehler {
        ImageIO.setUseCache(false);
        Iterator<ImageReader> it = ImageIO.getImageReadersByFormatName(format);
        if (!it.hasNext()) {
            k.befund(Meldung.NICHT_DEKODIERT, "kein ImageIO-Leser fuer " + format);
            return null;
        }
        ImageReader r = it.next();
        ImageInputStream in = new MemoryCacheImageInputStream(new QuellenStrom(k.q, 0));
        Warnungen w = new Warnungen();
        try {
            r.setInput(in, false, true);
            r.addIIOReadWarningListener(w);
            BufferedImage erstes = r.read(0);
            int anzahl = 1;
            if (erwartet > 1) {
                while (anzahl < erwartet) {
                    r.read(anzahl);
                    anzahl++;
                }
            }
            for (String t : w.texte) {
                k.befund(Meldung.DEKODER_WARNUNG, t);
            }
            return erstes;
        } catch (IOException | RuntimeException ex) {
            String m = ex.getMessage();
            throw new Bildfehler(Meldung.DEKODIERFEHLER,
                    ex.getClass().getSimpleName() + (m == null ? "" : ": " + m));
        } finally {
            r.dispose();
            in.close();
        }
    }

    /** Dekodiertes Bild muss die Masse aus dem Kopf haben. */
    static void massePruefen(Bildkontext k, BufferedImage b, int w, int h) throws Bildfehler {
        if (b.getWidth() != w || b.getHeight() != h) {
            throw new Bildfehler(Meldung.DEKODIERFEHLER, "dekodiert " + b.getWidth() + " x " + b.getHeight()
                    + ", Kopf nennt " + w + " x " + h);
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/ImageIoDekoder: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/Metadaten  (nutzt Meldung, Bildkontext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/Metadaten" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import java.nio.charset.StandardCharsets;

/**
 * Metadaten-Merkmale fuer Stufe 3b: Gibt es EXIF, XMP, GPS? Die Inhalte
 * liest ORDX erst in Stufe 7. GPS gilt als vorhanden, wenn ein GPS-Verzeichnis
 * im EXIF Eintraege hat oder das XMP-Paket exif:GPSLatitude nennt.
 */
final class Metadaten {

    private static final byte[] XMP_GPS = "GPSLatitude".getBytes(StandardCharsets.US_ASCII);
    private static final byte[] XMP_GPS_BE = "GPSLatitude".getBytes(StandardCharsets.UTF_16BE);
    private static final byte[] XMP_GPS_LE = "GPSLatitude".getBytes(StandardCharsets.UTF_16LE);

    private Metadaten() {
    }

    /** XMP-Paket nennt eine GPS-Position? In UTF-8 oder, ab 0.7.0, UTF-16 (P47). */
    static boolean gpsInXmp(byte[] b, int off, int len) {
        return enthaelt(b, off, len, XMP_GPS) || enthaelt(b, off, len, XMP_GPS_BE)
               || enthaelt(b, off, len, XMP_GPS_LE);
    }

    private static boolean enthaelt(byte[] b, int off, int len, byte[] muster) {
        int ende = off + len - muster.length;
        for (int i = off; i <= ende; i++) {
            int k = 0;
            while (k < muster.length && b[i + k] == muster[k]) {
                k++;
            }
            if (k == muster.length) {
                return true;
            }
        }
        return false;
    }

    /**
     * EXIF-Block in TIFF-Struktur ("II*" oder "MM*") ab off: hat das erste
     * Verzeichnis ein GPS-Verzeichnis mit Eintraegen? Fehler werden zur Warnung.
     */
    static boolean gpsInExif(byte[] b, int off, int len, Bildkontext k) {
        try {
            if (len < 8) {
                throw new IllegalArgumentException("zu kurz");
            }
            boolean be;
            if (b[off] == 'I' && b[off + 1] == 'I') {
                be = false;
            } else if (b[off] == 'M' && b[off + 1] == 'M') {
                be = true;
            } else {
                throw new IllegalArgumentException("ohne TIFF-Kopf");
            }
            long ifd0 = u32(b, off + 4, be);
            int anzahl = u16(b, off + (int) ifd0, be);
            for (int i = 0; i < anzahl; i++) {
                int p = off + (int) ifd0 + 2 + 12 * i;
                if (u16(b, p, be) == 34853) {
                    long gps = u32(b, p + 8, be);
                    if (gps <= 0 || gps + 2 > len) {
                        throw new IllegalArgumentException("GPS-Verzeichnis ausserhalb des Blocks");
                    }
                    return u16(b, off + (int) gps, be) > 0;
                }
            }
            return false;
        } catch (RuntimeException ex) {
            k.befund(Meldung.METADATEN_FEHLER, "EXIF " + ex.getMessage());
            return false;
        }
    }

    static int u16(byte[] b, int p, boolean be) {
        if (p < 0 || p + 2 > b.length) {
            throw new IllegalArgumentException("Verweis ausserhalb des Blocks");
        }
        int a = b[p] & 0xFF;
        int c = b[p + 1] & 0xFF;
        return be ? (a << 8) | c : (c << 8) | a;
    }

    static long u32(byte[] b, int p, boolean be) {
        if (p < 0 || p + 4 > b.length) {
            throw new IllegalArgumentException("Verweis ausserhalb des Blocks");
        }
        long a = b[p] & 0xFF;
        long c = b[p + 1] & 0xFF;
        long d = b[p + 2] & 0xFF;
        long f = b[p + 3] & 0xFF;
        return be ? (a << 24) | (c << 16) | (d << 8) | f : (f << 24) | (d << 16) | (c << 8) | a;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/Metadaten: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/NetpbmLeser  (nutzt Meldung, Bildkontext, Bildfehler, Inhalt)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/NetpbmLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import java.io.IOException;

/**
 * Netpbm: P1-P3 als Text (ASCII), P4-P6 binaer (RAW). Kopf mit Kommentaren;
 * binaer folgt genau ein Leerzeichen auf den letzten Kopfwert. Binaere
 * Dateien duerfen weitere Bilder anhaengen (Einzelbilder). Hoechstwert bis
 * 65535 (dann 2 Byte je Wert, Big-Endian). Dekoder in ORDX selbst:
 * Hoechstwert 255 unveraendert, 65535 obere 8 Bit, sonst gerundet gestreckt;
 * bei PBM ist 1 schwarz.
 */
final class NetpbmLeser {

    /** Kopf eines Netpbm-Bildes. */
    static final class Kopf {
        int typ;
        long breite;
        long hoehe;
        int max;
        long datenStart;
    }

    private NetpbmLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Text t = new Text(k, 0);
        Kopf kopf = kopf(t, k);
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, kopf.datenStart, 2, "P" + kopf.typ + ", " + kopf.breite + " \u00d7 " + kopf.hoehe
                    + (kopf.typ == 1 || kopf.typ == 4 ? "" : ", H\u00f6chstwert " + kopf.max));
        }
        k.masse(kopf.breite, kopf.hoehe);
        int typ = kopf.typ;
        if (typ == 1 || typ == 4) {
            k.inhalt("1BITMONOCHROME");
        } else if (typ == 2 || typ == 5) {
            k.inhalt(Inhalt.grau(Inhalt.bitsFuer(kopf.max)));
        } else {
            k.inhalt(Inhalt.rgb(3 * Inhalt.bitsFuer(kopf.max)));
        }
        k.kompression(typ <= 3 ? "ASCII" : "RAW");

        if (typ >= 4) {
            long ende = kopf.datenStart + datenLaenge(kopf);
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", kopf.datenStart, datenLaenge(kopf), 0, "bin\u00e4r, " + kopf.hoehe + " Zeilen");
            }
            if (ende > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte",
                        kopf.breite, kopf.hoehe, datenLaenge(kopf), k.n - kopf.datenStart)).bei(k.n);
            }
            int bilder = 1;
            while (ende + 3 <= k.n) {
                byte[] b = k.q.bytes(ende, 2);
                if (b[0] != 'P' || b[1] != '0' + typ) {
                    break;
                }
                Kopf weiterer = kopf(new Text(k, ende), k);
                long e2 = weiterer.datenStart + datenLaenge(weiterer);
                if (k.beobachtet()) {
                    k.block(0, "Bild " + (bilder + 1), ende, e2 - ende, 0, "weiteres Einzelbild, " + weiterer.breite
                            + " \u00d7 " + weiterer.hoehe);
                    k.block(1, "Kopf", ende, weiterer.datenStart - ende, 2, "P" + weiterer.typ);
                    k.block(1, "Bilddaten", weiterer.datenStart, datenLaenge(weiterer), 0, "bin\u00e4r");
                }
                if (e2 > k.n) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Einzelbild " + (bilder + 1) + " abgeschnitten")
                        .bei(k.n);
                }
                bilder++;
                ende = e2;
            }
            k.einzelbilder(bilder);
            k.restPruefen(ende);
        } else {
            k.einzelbilder(1);
            Text daten = new Text(k, kopf.datenStart);
            long werte = kopf.breite * kopf.hoehe * (typ == 3 ? 3 : 1);
            long bis;
            try {
                bis = textDurchlaufen(k, daten, kopf, werte, null);
            } catch (Bildfehler x) {
                if (k.beobachtet()) {
                    k.block(0, "Bilddaten", kopf.datenStart, k.n - kopf.datenStart, 0, "Text, unvollst\u00e4ndig");
                }
                throw x;
            }
            daten.leerraum();
            if (k.beobachtet()) {
                long bild = daten.amEnde() ? k.n : Math.max(bis, daten.pos());
                k.block(0, "Bilddaten", kopf.datenStart, bild - kopf.datenStart, 0, "Text, " + werte + " Werte");
            }
            if (!daten.amEnde()) {
                if (k.beobachtet()) {
                    k.block(0, "Rest", daten.pos(), k.n - daten.pos(), 0, "Daten nach dem Ende des Bildes");
                }
                k.befundBei(daten.pos(), Meldung.DATEN_NACH_ENDE, k.n - daten.pos());
            }
        }

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            if (typ >= 4) {
                binaer(k, kopf);
            } else {
                k.pixelBeginn();
                textDurchlaufen(k, new Text(k, kopf.datenStart), kopf,
                        kopf.breite * kopf.hoehe * (typ == 3 ? 3 : 1), new byte[(int) kopf.breite * 4]);
                k.pixelEnde();
            }
            k.imDekoder = false;
        }
    }

    private static long datenLaenge(Kopf k) {
        int bps = k.max < 256 ? 1 : 2;
        long zeile;
        if (k.typ == 4) {
            zeile = (k.breite + 7) / 8;
        } else if (k.typ == 5) {
            zeile = k.breite * bps;
        } else {
            zeile = 3 * k.breite * bps;
        }
        return zeile * k.hoehe;
    }

    private static Kopf kopf(Text t, Bildkontext k) throws IOException, Bildfehler {
        Kopf kopf = new Kopf();
        int p = t.zeichen();
        int z = t.zeichen();
        if (p != 'P' || z < '1' || z > '6') {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein Netpbm-Kopf");
        }
        kopf.typ = z - '0';
        kopf.breite = t.zahl();
        kopf.hoehe = t.zahl();
        if (kopf.typ != 1 && kopf.typ != 4) {
            long max = t.zahl();
            if (max < 1 || max > 65535) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Hoechstwert " + max + " (erlaubt 1 bis 65535)");
            }
            kopf.max = (int) max;
        } else {
            kopf.max = 1;
        }
        if (kopf.breite <= 0 || kopf.hoehe <= 0) {
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, kopf.breite + " x " + kopf.hoehe + " Pixel");
        }
        if (kopf.typ >= 4) {
            int c = t.zeichen();          // genau ein Leerraumzeichen nach dem letzten Kopfwert
            if (!Text.leer(c)) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein Leerzeichen vor den Bilddaten");
            }
        }
        kopf.datenStart = t.pos();
        return kopf;
    }

    /**
     * Textdaten durchlaufen: anzahl Werte, jeder hoechstens max. Mit zeile
     * (RGBA-Puffer) werden die Pixel ausgegeben. Liefert die Position nach
     * dem letzten Wert.
     */
    private static long textDurchlaufen(Bildkontext k, Text t, Kopf kopf, long anzahl, byte[] zeile)
            throws IOException, Bildfehler {
        int w = (int) Math.min(kopf.breite, Integer.MAX_VALUE);
        int kanaele = kopf.typ == 3 ? 3 : 1;
        int x = 0;
        int kanal = 0;
        for (long i = 0; i < anzahl; i++) {
            long v;
            if (kopf.typ == 1) {
                t.leerraum();
                int c = t.zeichen();
                if (c != '0' && c != '1') {
                    throw fehlt(k, t, i, anzahl, c);
                }
                v = c - '0';
            } else {
                v = t.zahlOderMinus();
                if (v < 0) {
                    throw fehlt(k, t, i, anzahl, -1);
                }
                if (v > kopf.max) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Wert " + v + " ueber dem Hoechstwert " + kopf.max)
                        .bei(t.pos());
                }
            }
            if (zeile != null) {
                int o = 4 * x;
                if (kopf.typ == 1) {
                    int g = v == 1 ? 0 : 255;
                    zeile[o] = (byte) g;
                    zeile[o + 1] = (byte) g;
                    zeile[o + 2] = (byte) g;
                } else if (kanaele == 1) {
                    int g = Inhalt.achtBitMax((int) v, kopf.max);
                    zeile[o] = (byte) g;
                    zeile[o + 1] = (byte) g;
                    zeile[o + 2] = (byte) g;
                } else {
                    zeile[o + kanal] = (byte) Inhalt.achtBitMax((int) v, kopf.max);
                }
                zeile[o + 3] = (byte) 255;
            }
            kanal++;
            if (kanal == kanaele) {
                kanal = 0;
                x++;
                if (x == w) {
                    x = 0;
                    if (zeile != null) {
                        k.pixelZeile(zeile, zeile.length);
                    }
                }
            }
        }
        return t.pos();
    }

    private static Bildfehler fehlt(Bildkontext k, Text t, long i, long anzahl, int c) {
        if (t.amEnde()) {
            return new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, i + " von " + anzahl + " Werten vorhanden").bei(k.n);
        }
        return new Bildfehler(Meldung.STRUKTUR_FEHLER, "unerwartetes Zeichen bei Byte " + (t.pos() - 1))
            .bei(t.pos() - 1);
    }

    private static void binaer(Bildkontext k, Kopf kopf) throws IOException {
        int w = (int) kopf.breite;
        int bps = kopf.max < 256 ? 1 : 2;
        int zeile = kopf.typ == 4 ? (w + 7) / 8 : (kopf.typ == 5 ? w : 3 * w) * bps;
        byte[] rgba = new byte[w * 4];
        long p = kopf.datenStart;
        k.pixelBeginn();
        for (int y = 0; y < kopf.hoehe; y++) {
            byte[] z = k.bytes(p, zeile);
            p += zeile;
            for (int x = 0; x < w; x++) {
                int o = 4 * x;
                if (kopf.typ == 4) {
                    int g = ((z[x >> 3] >> (7 - (x & 7))) & 1) == 1 ? 0 : 255;
                    rgba[o] = (byte) g;
                    rgba[o + 1] = (byte) g;
                    rgba[o + 2] = (byte) g;
                } else if (kopf.typ == 5) {
                    int g = Inhalt.achtBitMax(abtast(z, x, bps), kopf.max);
                    rgba[o] = (byte) g;
                    rgba[o + 1] = (byte) g;
                    rgba[o + 2] = (byte) g;
                } else {
                    for (int c = 0; c < 3; c++) {
                        rgba[o + c] = (byte) Inhalt.achtBitMax(abtast(z, 3 * x + c, bps), kopf.max);
                    }
                }
                rgba[o + 3] = (byte) 255;
            }
            k.pixelZeile(rgba, rgba.length);
        }
        k.pixelEnde();
    }

    private static int abtast(byte[] z, int i, int bps) {
        return bps == 1 ? z[i] & 0xFF : ((z[2 * i] & 0xFF) << 8) | (z[2 * i + 1] & 0xFF);
    }

    /** Zeichenweises Lesen mit Blockpuffer; Kommentare (# bis Zeilenende) zaehlen als Leerraum. */
    static final class Text {
        private final Bildkontext k;
        private long pos;
        private byte[] block = new byte[0];
        private long blockStart;

        Text(Bildkontext k, long start) {
            this.k = k;
            this.pos = start;
        }

        long pos() {
            return pos;
        }

        boolean amEnde() {
            return pos >= k.n;
        }

        /** Naechstes Zeichen oder -1 am Ende. */
        int zeichen() throws IOException {
            if (pos >= k.n) {
                pos++;
                return -1;
            }
            if (pos < blockStart || pos >= blockStart + block.length) {
                blockStart = pos;
                block = k.q.bytes(pos, (int) Math.min(65536, k.n - pos));
            }
            return block[(int) (pos++ - blockStart)] & 0xFF;
        }

        static boolean leer(int c) {
            return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == 0x0B || c == 0x0C;
        }

        /** Leerraum und Kommentare ueberspringen. */
        void leerraum() throws IOException {
            while (pos < k.n) {
                int c = zeichen();
                if (c == '#') {
                    while (pos < k.n) {
                        int d = zeichen();
                        if (d == '\n' || d == '\r') {
                            break;
                        }
                    }
                } else if (!leer(c)) {
                    pos--;
                    return;
                }
            }
        }

        /** Dezimalzahl nach Leerraum; Fehler, wenn keine kommt. */
        long zahl() throws IOException, Bildfehler {
            long v = zahlOderMinus();
            if (v < 0) {
                throw new Bildfehler(amEnde() ? Meldung.KOPF_UNVOLLSTAENDIG : Meldung.STRUKTUR_FEHLER,
                        "Zahl erwartet bei Byte " + pos).bei(pos);
            }
            return v;
        }

        /** Dezimalzahl nach Leerraum oder -1. Das Zeichen nach der Zahl bleibt ungelesen. */
        long zahlOderMinus() throws IOException {
            leerraum();
            long v = -1;
            while (pos < k.n) {
                int c = zeichen();
                if (c < '0' || c > '9') {
                    pos--;
                    break;
                }
                v = (v < 0 ? 0 : v * 10) + (c - '0');
                if (v > Integer.MAX_VALUE) {
                    return Long.MAX_VALUE;
                }
            }
            return v;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/NetpbmLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/Pixelwandler  (nutzt Bildkontext, Inhalt)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/Pixelwandler" AS
package com.dan.ordx.bild;

import java.awt.image.BufferedImage;
import java.awt.image.ColorModel;
import java.awt.image.IndexColorModel;
import java.awt.image.Raster;
import java.io.IOException;

/**
 * Bringt ein von ImageIO dekodiertes Bild in die Form der Pixel-Pruefsumme:
 * RGBA, 8 Bit je Kanal, Zeilen von oben.
 *
 * Gelesen werden die Abtastwerte des Rasters und die Palette, nicht getRGB:
 * getRGB rechnet Graustufen ueber den linearen Farbraum um und skaliert
 * 16 Bit gerundet statt ueber die oberen 8 Bit.
 */
final class Pixelwandler {

    private Pixelwandler() {
    }

    /**
     * @param schluessel tRNS-Farbe bei PNG-Graustufen/RGB in Abtastwerten
     *                   (1 oder 3 Werte) oder null; dann bestimmt ORDX das
     *                   Alpha selbst und ignoriert ein Alpha des Dekoders
     */
    static void zeilen(BufferedImage b, Bildkontext k, int[] schluessel) throws IOException {
        int w = b.getWidth();
        int h = b.getHeight();
        Raster r = b.getRaster();
        ColorModel cm = b.getColorModel();
        byte[] z = new byte[w * 4];
        k.pixelBeginn();
        if (cm instanceof IndexColorModel) {
            IndexColorModel icm = (IndexColorModel) cm;
            int m = icm.getMapSize();
            byte[] rot = new byte[m];
            byte[] gruen = new byte[m];
            byte[] blau = new byte[m];
            byte[] alpha = new byte[m];
            icm.getReds(rot);
            icm.getGreens(gruen);
            icm.getBlues(blau);
            icm.getAlphas(alpha);
            int[] px = new int[w];
            for (int y = 0; y < h; y++) {
                r.getSamples(0, y, w, 1, 0, px);
                for (int x = 0; x < w; x++) {
                    int i = px[x] < m ? px[x] : 0;
                    z[4 * x] = rot[i];
                    z[4 * x + 1] = gruen[i];
                    z[4 * x + 2] = blau[i];
                    z[4 * x + 3] = alpha[i];
                }
                k.pixelZeile(z, z.length);
            }
        } else {
            int baender = r.getNumBands();
            int farben = cm.getNumColorComponents();
            boolean alphaDekoder = cm.hasAlpha() && schluessel == null && baender > farben;
            int[] bits = new int[baender];
            for (int i = 0; i < baender; i++) {
                bits[i] = r.getSampleModel().getSampleSize(i);
            }
            int[] px = new int[w * baender];
            for (int y = 0; y < h; y++) {
                r.getPixels(0, y, w, 1, px);
                for (int x = 0; x < w; x++) {
                    int p = x * baender;
                    int rot;
                    int gruen;
                    int blau;
                    if (farben == 1) {
                        rot = Inhalt.achtBit(px[p], bits[0]);
                        gruen = rot;
                        blau = rot;
                    } else {
                        rot = Inhalt.achtBit(px[p], bits[0]);
                        gruen = Inhalt.achtBit(px[p + 1], bits[1]);
                        blau = Inhalt.achtBit(px[p + 2], bits[2]);
                    }
                    int a = 255;
                    if (schluessel != null) {
                        boolean gleich = px[p] == schluessel[0];
                        if (farben > 1) {
                            gleich = gleich && px[p + 1] == schluessel[1] && px[p + 2] == schluessel[2];
                        }
                        a = gleich ? 0 : 255;
                    } else if (alphaDekoder) {
                        a = Inhalt.achtBit(px[p + farben], bits[farben]);
                    }
                    z[4 * x] = (byte) rot;
                    z[4 * x + 1] = (byte) gruen;
                    z[4 * x + 2] = (byte) blau;
                    z[4 * x + 3] = (byte) a;
                }
                k.pixelZeile(z, z.length);
            }
        }
        k.pixelEnde();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/Pixelwandler: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/BmpLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Inhalt, ImageIoDekoder, Pixelwandler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/BmpLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.IOException;

/**
 * Windows-/OS2-Bitmap. STRUKTUR: Dateikopf, Infokopf (12 bis 124 Byte),
 * Palette, Bitmasken, Lage der Bilddaten; unkomprimiert muss die Datenlaenge
 * zu Breite, Hoehe und Zeilenauffuellung passen, RLE4/RLE8 wird bis zur
 * Endmarke (00 01) durchlaufen. Negative Hoehe = Zeilen von oben.
 * VOLL: ImageIO, Pixel-Pruefsumme.
 */
final class BmpLeser {

    private static final int BI_RGB = 0;
    private static final int BI_RLE8 = 1;
    private static final int BI_RLE4 = 2;
    private static final int BI_BITFIELDS = 3;
    private static final int BI_JPEG = 4;
    private static final int BI_PNG = 5;
    private static final int BI_ALPHABITFIELDS = 6;

    private BmpLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().littleEndian();
        l.setzen(2);
        long dateiGroesse = l.u32();
        l.u16();
        l.u16();
        long datenStart = l.u32();
        long kopf = l.u32();
        long w;
        long h;
        int ebenen;
        int bpp;
        int kompr = BI_RGB;
        long farbenBenutzt = 0;
        int eintrag = 4;
        long alphaMaske = 0;
        if (kopf == 12) {
            w = l.u16();
            h = (short) l.u16();
            ebenen = l.u16();
            bpp = l.u16();
            eintrag = 3;
        } else if (kopf == 16 || kopf == 40 || kopf == 52 || kopf == 56 || kopf == 64 || kopf == 108 || kopf == 124) {
            w = l.s32();
            h = l.s32();
            ebenen = l.u16();
            bpp = l.u16();
            if (kopf > 16) {
                kompr = (int) l.u32();
                l.u32();                       // Bildgroesse
                l.u32();
                l.u32();                       // Aufloesung
                farbenBenutzt = l.u32();
                l.u32();
            }
            if (kopf >= 56 && kopf != 64) {
                l.setzen(14 + 40 + 12);
                alphaMaske = l.u32();
            } else if (kopf == 40 && kompr == BI_ALPHABITFIELDS) {
                l.setzen(14 + 40 + 12);
                alphaMaske = l.u32();
            }
        } else {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "BMP-Infokopf mit " + kopf + " Byte").bei(14);
        }
        boolean obenNachUnten = h < 0;
        long hoehe = Math.abs(h);
        if (k.beobachtet()) {
            k.block(0, "Dateikopf", 0, 14, 2, "BITMAPFILEHEADER: Gr\u00f6\u00dfe " + dateiGroesse + ", Bilddaten ab "
                    + datenStart);
            k.block(0, "Infokopf", 14, kopf, 0, kopfName(kopf) + ": " + w + " \u00d7 " + h + ", " + bpp
                    + " Bit, Kompression " + kompr);
        }
        k.masse(w, hoehe);
        if (ebenen != 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, ebenen + " Ebenen (erlaubt ist 1)").bei(14);
        }
        if (bpp != 1 && bpp != 2 && bpp != 4 && bpp != 8 && bpp != 16 && bpp != 24 && bpp != 32) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, bpp + " Bit je Pixel").bei(14);
        }
        boolean kompOk = kompr == BI_RGB
                || kompr == BI_RLE8 && bpp == 8 || kompr == BI_RLE4 && bpp == 4
                || (kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS) && (bpp == 16 || bpp == 32)
                || kompr == BI_JPEG || kompr == BI_PNG;
        if (!kompOk) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Kompression " + kompr + " bei " + bpp + " Bit je Pixel")
                .bei(14);
        }
        if (k.beobachtet() && kopf == 40 && (kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS)) {
            k.block(0, "Bitmasken", 14 + 40, kompr == BI_BITFIELDS ? 12 : 16, 0, "Farbmasken R, G, B"
                    + (kompr == BI_ALPHABITFIELDS ? ", A" : ""));
        }

        int[] palette = null;
        int anzahl = 0;
        if (bpp <= 8) {
            anzahl = (int) (farbenBenutzt > 0 && farbenBenutzt <= (1 << bpp) ? farbenBenutzt : 1 << bpp);
            long pal = 14 + kopf + (kopf == 40 && kompr == BI_BITFIELDS ? 12 : 0)
                    + (kopf == 40 && kompr == BI_ALPHABITFIELDS ? 16 : 0);
            long verfuegbar = (datenStart - pal) / eintrag;
            if (verfuegbar < anzahl) {
                if (verfuegbar < 1) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "keine Palette vor den Bilddaten").bei(pal);
                }
                k.befundBei(pal, Meldung.KOPF_ABWEICHUNG, "Palette mit " + verfuegbar + " statt " + anzahl
                            + " Eintraegen");
                anzahl = (int) verfuegbar;
            }
            if (k.beobachtet()) {
                k.block(0, "Palette", pal, (long) anzahl * eintrag, 0, anzahl + " Farben zu je " + eintrag + " Byte");
            }
            byte[] p = k.bytes(pal, anzahl * eintrag);
            palette = new int[anzahl];
            for (int i = 0; i < anzahl; i++) {
                int o = i * eintrag;
                palette[i] = ((p[o + 2] & 0xFF) << 16) | ((p[o + 1] & 0xFF) << 8) | (p[o] & 0xFF);
            }
        }

        if (bpp <= 8) {
            k.inhalt(Inhalt.lut(bpp, palette, anzahl, Inhalt.KEINE_TRANSPARENZ));
        } else if (bpp == 16) {
            k.inhalt(Inhalt.rgb(16));
        } else if (bpp == 24) {
            k.inhalt(Inhalt.rgb(24));
        } else {
            k.inhalt(alphaMaske != 0 ? Inhalt.rgba(32) : Inhalt.rgb(32));
        }
        if (kompr == BI_RLE8 || kompr == BI_RLE4) {
            k.kompression("BMPRLE");
        } else if (kompr == BI_JPEG) {
            k.kompression("JPEG");
        } else if (kompr == BI_PNG) {
            k.kompression("DEFLATE");
        } else {
            k.kompression("NONE");
        }
        k.einzelbilder(1);

        if (datenStart > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Bilddaten beginnen hinter dem Dateiende (Byte "
                    + datenStart + ")").bei(10);
        }
        long vorhanden = k.n - datenStart;
        if (kompr == BI_RGB || kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS) {
            long zeile = ((w * bpp + 31) / 32) * 4;
            long noetig = zeile * hoehe;
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", datenStart, noetig, 0, hoehe + " Zeilen zu " + zeile + " Byte, "
                        + (obenNachUnten ? "von oben" : "von unten"));
            }
            if (vorhanden < noetig) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, hoehe, noetig, vorhanden))
                    .bei(k.n);
            }
            k.restPruefen(datenStart + noetig);
        } else if (kompr == BI_RLE8 || kompr == BI_RLE4) {
            if (obenNachUnten) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "RLE mit Zeilen von oben (negative Hoehe)").bei(14);
            }
            long ende;
            try {
                ende = rle(k, datenStart, kompr == BI_RLE4);
            } catch (Bildfehler x) {
                if (k.beobachtet()) {
                    k.block(0, "Bilddaten", datenStart, k.n - datenStart, 0, "RLE ohne Bildende");
                }
                throw x;
            }
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", datenStart, ende - datenStart, 0, "RLE bis zum Bildende (00 01)");
            }
            k.restPruefen(ende);
        } else if (k.beobachtet()) {
            k.block(0, "Bilddaten", datenStart, k.n - datenStart, 0, kompr == BI_JPEG ? "eingebettetes JPEG"
                    : "eingebettetes PNG");
        }
        if (dateiGroesse != k.n) {
            k.befundBei(2, Meldung.KOPF_ABWEICHUNG, "Dateigroesse im Kopf " + dateiGroesse + ", tatsaechlich " + k.n);
        }

        if (k.voll && k.dekodierbar()) {
            if (kompr == BI_JPEG || kompr == BI_PNG) {
                k.befund(Meldung.NICHT_DEKODIERT, "BMP mit eingebettetem " + (kompr == BI_JPEG ? "JPEG" : "PNG"));
                return;
            }
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "bmp", 1);
            if (b != null) {
                ImageIoDekoder.massePruefen(k, b, k.breite(), k.hoehe());
                if (k.pixelGewuenscht()) {
                    Pixelwandler.zeilen(b, k, null);
                }
            }
            k.imDekoder = false;
        }
    }

    /** RLE8/RLE4 bis zur Endmarke 00 01 durchlaufen; liefert das Ende der Daten. */
    private static long rle(Bildkontext k, long start, boolean vier) throws IOException, Bildfehler {
        long n = Math.min(k.n - start, 256L * 1024 * 1024);
        byte[] d = k.q.bytes(start, (int) n);
        int p = 0;
        while (p + 2 <= d.length) {
            int a = d[p] & 0xFF;
            int c = d[p + 1] & 0xFF;
            p += 2;
            if (a > 0) {
                continue;               // Lauf: a Pixel mit dem Wert c
            }
            if (c == 0) {
                continue;               // Zeilenende
            }
            if (c == 1) {
                return start + p;       // Bildende
            }
            if (c == 2) {
                p += 2;                 // Versatz dx, dy
                continue;
            }
            int bytes = vier ? (c + 1) / 2 : c;   // absolute Pixel, auf 16 Bit aufgefuellt
            p += bytes + (bytes & 1);
        }
        throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "RLE-Bildende (00 01)").bei(k.n);
    }

    private static String kopfName(long kopf) {
        return kopf == 12 ? "BITMAPCOREHEADER" : kopf == 40 ? "BITMAPINFOHEADER" : kopf == 108 ? "BITMAPV4HEADER"
            : kopf == 124 ? "BITMAPV5HEADER" : kopf == 16 || kopf == 64 ? "OS/2-Kopf" : "Infokopf " + kopf + " Byte";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/BmpLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/SunLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Inhalt)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/SunLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * Sun Raster: Typ 0/1 roh (BGR), 2 RLE (0x80-Laeufe), 3 roh (RGB); 1, 8, 24,
 * 32 Bit; RGB-Farbtabelle; Zeilen auf 16 Bit aufgefuellt. STRUKTUR: Kopf,
 * Farbtabelle, Datenlaenge bzw. RLE bis zum letzten Byte. Dekoder in ORDX.
 * Ohne Farbtabelle ist bei 1 Bit eine gesetzte 1 schwarz.
 */
final class SunLeser {

    private SunLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().bigEndian();
        l.setzen(4);
        long w = l.u32();
        long h = l.u32();
        int tiefe = (int) l.u32();
        long laenge = l.u32();
        int typ = (int) l.u32();
        int tabTyp = (int) l.u32();
        long tabLaenge = l.u32();
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 32, 4, w + " \u00d7 " + h + ", " + tiefe + " Bit, Typ " + typ + ", Farbtabelle "
                    + tabTyp + " (" + tabLaenge + " Byte)");
            if (tabLaenge > 0) {
                k.block(0, "Farbtabelle", 32, tabLaenge, 0, tabLaenge / 3 + " Farben (erst alle Rot, dann Gr\u00fcn, Blau)");
            }
        }
        if (typ == 4 || typ == 5 || typ == 0xFFFF) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "Sun-Raster-Typ " + typ).bei(20);
        }
        if (typ > 5 || tiefe != 1 && tiefe != 8 && tiefe != 24 && tiefe != 32 || tabTyp > 2) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Typ " + typ + ", " + tiefe + " Bit, Farbtabelle " + tabTyp)
                .bei(12);
        }
        k.masse(w, h);
        int[] palette = null;
        if (tabTyp == 1 && tabLaenge > 0) {
            if (tabLaenge % 3 != 0 || tabLaenge > 3 * 256) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Farbtabelle mit " + tabLaenge + " Byte").bei(28);
            }
            int n = (int) (tabLaenge / 3);
            byte[] t = k.bytes(32, (int) tabLaenge);
            palette = new int[n];
            for (int i = 0; i < n; i++) {
                palette[i] = ((t[i] & 0xFF) << 16) | ((t[n + i] & 0xFF) << 8) | (t[2 * n + i] & 0xFF);
            }
        }
        if (tiefe <= 8) {
            k.inhalt(palette != null ? Inhalt.lut(tiefe, palette, palette.length, Inhalt.KEINE_TRANSPARENZ)
                    : Inhalt.grau(tiefe));
        } else {
            k.inhalt(Inhalt.rgb(tiefe));
        }
        k.kompression(typ == 2 ? "SUNRLE" : "NONE");
        k.einzelbilder(1);

        long zeile = ((w * tiefe + 15) / 16) * 2;
        long noetig = zeile * h;
        long start = 32 + tabLaenge;
        if (noetig > Integer.MAX_VALUE - 8) {
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, w + " x " + h + " Pixel").bei(4);
        }
        byte[] roh = null;
        if (typ == 2) {
            long[] ende = new long[1];
            roh = rle(k, start, (int) noetig, k.pixelGewuenscht() && k.voll, ende);
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, ende[0] - start, 0, "RLE (Fluchtzeichen 80), " + noetig
                        + " Byte entpackt");
            }
            if (laenge != 0 && laenge != ende[0] - start) {
                k.befundBei(16, Meldung.KOPF_ABWEICHUNG, "Datenlaenge im Kopf " + laenge + ", RLE-Daten "
                            + (ende[0] - start));
            }
            k.restPruefen(ende[0]);
        } else {
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, noetig, 0, h + " Zeilen zu " + zeile + " Byte");
            }
            if (start + noetig > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, h, noetig,
                        Math.max(0, k.n - start))).bei(k.n);
            }
            k.restPruefen(start + noetig);
        }

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            if (roh == null) {
                roh = k.bytes(start, (int) noetig);
            }
            int bw = (int) w;
            byte[] z = new byte[bw * 4];
            k.pixelBeginn();
            for (int y = 0; y < h; y++) {
                int b = (int) (y * zeile);
                for (int x = 0; x < bw; x++) {
                    int r;
                    int g;
                    int bl;
                    if (tiefe == 1 || tiefe == 8) {
                        int v = tiefe == 8 ? roh[b + x] & 0xFF : (roh[b + (x >> 3)] >> (7 - (x & 7))) & 1;
                        int c;
                        if (palette != null) {
                            c = v < palette.length ? palette[v] : 0;
                        } else if (tiefe == 1) {
                            c = v == 1 ? 0 : 0xFFFFFF;
                        } else {
                            c = (v << 16) | (v << 8) | v;
                        }
                        r = (c >> 16) & 0xFF;
                        g = (c >> 8) & 0xFF;
                        bl = c & 0xFF;
                    } else {
                        int o = b + x * (tiefe / 8) + (tiefe == 32 ? 1 : 0);
                        if (typ == 3) {
                            r = roh[o] & 0xFF;
                            g = roh[o + 1] & 0xFF;
                            bl = roh[o + 2] & 0xFF;
                        } else {
                            bl = roh[o] & 0xFF;
                            g = roh[o + 1] & 0xFF;
                            r = roh[o + 2] & 0xFF;
                        }
                    }
                    z[4 * x] = (byte) r;
                    z[4 * x + 1] = (byte) g;
                    z[4 * x + 2] = (byte) bl;
                    z[4 * x + 3] = (byte) 255;
                }
                k.pixelZeile(z, z.length);
            }
            k.pixelEnde();
            k.imDekoder = false;
        }
    }

    /** Sun-RLE entpacken bzw. nur durchlaufen: 80 n v = (n+1) mal v, 80 00 = ein 80. */
    private static byte[] rle(Bildkontext k, long start, int noetig, boolean behalten, long[] ende)
            throws IOException, Bildfehler {
        byte[] d = k.q.bytes(start, (int) Math.min(k.n - start, Integer.MAX_VALUE - 8));
        byte[] aus = behalten ? new byte[noetig] : null;
        int p = 0;
        int o = 0;
        while (o < noetig) {
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden").bei(k.n);
            }
            int c = d[p++] & 0xFF;
            if (c != 0x80) {
                if (aus != null) {
                    aus[o] = (byte) c;
                }
                o++;
                continue;
            }
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden").bei(k.n);
            }
            int n = d[p++] & 0xFF;
            if (n == 0) {
                if (aus != null) {
                    aus[o] = (byte) 0x80;
                }
                o++;
                continue;
            }
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden").bei(k.n);
            }
            byte v = d[p++];
            int anzahl = Math.min(n + 1, noetig - o);
            if (aus != null) {
                for (int i = 0; i < anzahl; i++) {
                    aus[o + i] = v;
                }
            }
            o += anzahl;
        }
        ende[0] = start + p;
        return aus;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/SunLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/TiffBloecke  (nutzt Quelle, Bildkontext, TiffVerzeichnis)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/TiffBloecke" AS
package com.dan.ordx.bild;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Meldet den Aufbau einer TIFF-Struktur an den Beobachter (ab 0.4.1): Kopf,
 * Verzeichnisse (IFD0, IFD1 ..., Exif-, GPS-, Interop-IFD), jeden Eintrag mit
 * Namen und Wert, Werte ausserhalb des Eintrags, Streifen und Kacheln einer
 * TIFF-Datei, das Vorschaubild im EXIF. Gebraucht fuer TIFF-Dateien und fuer
 * EXIF in JPEG (APP1) und PNG (eXIf).
 *
 * Laeuft nur, wenn der Aufbau beobachtet wird, und aendert das Ergebnis nie:
 * Fehler in der Struktur sind Sache der Leser (TiffLeser, Metadaten); hier
 * endet die Meldung dann einfach.
 */
final class TiffBloecke {

    /** Hoechstens so viele Verzeichnisse, Eintraege je Verzeichnis und Streifen werden gemeldet. */
    private static final int MAX_IFD = 64;
    private static final int MAX_EINTRAEGE = 1000;
    private static final int MAX_STREIFEN = 4096;

    private static final int HAUPT = 0;
    private static final int EXIF = 1;
    private static final int GPS = 2;
    private static final int INTEROP = 3;

    /** Die Bytes einer TIFF-Struktur: ein Feld (EXIF-Block) oder die Quelle (TIFF-Datei). */
    static final class Daten {
        final byte[] b;
        final int off;
        final Quelle q;
        final long basis;
        final long laenge;
        boolean be;

        Daten(byte[] b, int off, long basis) {
            this.b = b;
            this.off = off;
            this.q = null;
            this.basis = basis;
            this.laenge = b.length - off;
        }

        Daten(Quelle q, long laenge) {
            this.b = null;
            this.off = 0;
            this.q = q;
            this.basis = 0;
            this.laenge = laenge;
        }

        /** n Byte ab rel (relativ zum TIFF-Kopf) oder null, wenn sie nicht ganz da sind. */
        byte[] bytes(long rel, int n) throws IOException {
            if (rel < 0 || n < 0 || rel + n > laenge) {
                return null;
            }
            if (b != null) {
                byte[] r = new byte[n];
                System.arraycopy(b, off + (int) rel, r, 0, n);
                return r;
            }
            byte[] r = q.bytes(rel, n);
            return r.length == n ? r : null;
        }

        long zahl(byte[] d, int p, int g) {
            long v = 0;
            for (int i = 0; i < g; i++) {
                int x = d[p + (be ? i : g - 1 - i)] & 0xFF;
                v = (v << 8) | x;
            }
            return v;
        }
    }

    /** Ein Verzeichnis, das noch gemeldet werden soll. */
    static final class Offen {
        final long rel;
        final String name;
        final int art;

        Offen(long rel, String name, int art) {
            this.rel = rel;
            this.name = name;
            this.art = art;
        }
    }

    private TiffBloecke() {
    }

    /**
     * EXIF in einem Block: d[off] ist der TIFF-Kopf ("II" oder "MM"), basis seine Lage in der Datei.
     */
    static void exif(Bildkontext k, byte[] d, int off, long basis, int ebene) {
        if (!k.beobachtet() || off < 0 || off + 8 > d.length) {
            return;
        }
        try {
            melden(k, new Daten(d, off, basis), ebene, false);
        } catch (IOException | RuntimeException x) {
            // nur die Meldung endet; Befunde zum EXIF gibt Metadaten.gpsInExif
        }
    }

    /** Eine TIFF-Datei (ab Byte 0). */
    static void datei(Bildkontext k) {
        if (!k.beobachtet()) {
            return;
        }
        try {
            melden(k, new Daten(k.q, k.n), 0, true);
        } catch (IOException | RuntimeException x) {
            // nur die Meldung endet; Befunde gibt TiffLeser
        }
    }

    private static void melden(Bildkontext k, Daten t, int ebene, boolean datei) throws IOException {
        byte[] kopf = t.bytes(0, 8);
        if (kopf == null || !(kopf[0] == 'I' && kopf[1] == 'I' || kopf[0] == 'M' && kopf[1] == 'M')) {
            return;
        }
        t.be = kopf[0] == 'M';
        long ifd0 = t.zahl(kopf, 4, 4);
        k.block(ebene, "TIFF-Kopf", t.basis, 8, 0, (t.be ? "MM, Big-Endian" : "II, Little-Endian")
                + ", erstes Verzeichnis bei " + ifd0);
        List<Offen> liste = new ArrayList<Offen>();
        liste.add(new Offen(ifd0, datei ? "IFD0 (Seite 1)" : "IFD0", HAUPT));
        Set<Long> gesehen = new HashSet<Long>();
        int haupt = 0;
        for (int i = 0; i < liste.size() && i < MAX_IFD; i++) {
            Offen o = liste.get(i);
            if (o.rel < 8 || !gesehen.add(o.rel)) {
                continue;
            }
            byte[] z = t.bytes(o.rel, 2);
            if (z == null) {
                continue;
            }
            int anzahl = (int) t.zahl(z, 0, 2);
            long groesse = 2 + 12L * anzahl + 4;
            k.block(ebene, o.name, t.basis + o.rel, groesse, 2, anzahl + " Eintr\u00e4ge");
            long naechstes = verzeichnis(k, t, o, anzahl, ebene + 1, datei, liste);
            if (o.art == HAUPT && naechstes > 0) {
                haupt++;
                liste.add(new Offen(naechstes, datei ? "IFD" + haupt + " (Seite " + (haupt + 1) + ")"
                        : "IFD" + haupt + (haupt == 1 ? " (Vorschaubild)" : ""), HAUPT));
            }
        }
    }

    /** Eintraege eines Verzeichnisses; liefert den Verweis auf das naechste (0 = keins). */
    private static long verzeichnis(Bildkontext k, Daten t, Offen o, int anzahl, int ebene, boolean datei,
                                     List<Offen> liste) throws IOException {
        long[] streifen = null;
        long[] laengen = null;
        boolean kacheln = false;
        long vorschau = -1;
        long vorschauLaenge = -1;
        int n = Math.min(anzahl, MAX_EINTRAEGE);
        for (int i = 0; i < n; i++) {
            long p = o.rel + 2 + 12L * i;
            byte[] e = t.bytes(p, 12);
            if (e == null) {
                return 0;
            }
            int tag = (int) t.zahl(e, 0, 2);
            int typ = (int) t.zahl(e, 2, 2);
            long zahl = t.zahl(e, 4, 4);
            int g = TiffVerzeichnis.groesse(typ);
            long bytes = zahl * g;
            boolean drin = g > 0 && bytes <= 4;
            long wertRel = drin ? p + 8 : t.zahl(e, 8, 4);
            String name = tagName(tag, o.art);
            String wert = g == 0 ? "Typ " + typ + " (unbekannt)" : wert(t, tag, typ, zahl, wertRel, o.art);
            k.block(ebene, "Tag " + tag, t.basis + p, 12, 0, (name == null ? "" : name + " = ") + wert);
            if (g > 0 && !drin && bytes > 0) {
                k.block(ebene + 1, "Werte", t.basis + wertRel, bytes, 0, zahl + " \u00d7 " + typName(typ)
                        + (wertRel + bytes > t.laenge ? " (reicht \u00fcber das Ende)" : ""));
            }
            if (o.art == HAUPT && g > 0) {
                if (tag == TiffVerzeichnis.EXIF) {
                    liste.add(new Offen(erster(t, typ, wertRel), "Exif-IFD", EXIF));
                } else if (tag == TiffVerzeichnis.GPS) {
                    liste.add(new Offen(erster(t, typ, wertRel), "GPS-IFD", GPS));
                } else if (tag == TiffVerzeichnis.STREIFEN || tag == TiffVerzeichnis.KACHELN) {
                    streifen = alle(t, typ, zahl, wertRel);
                    kacheln = tag == TiffVerzeichnis.KACHELN;
                } else if (tag == TiffVerzeichnis.STREIFEN_BYTES || tag == TiffVerzeichnis.KACHEL_BYTES) {
                    laengen = alle(t, typ, zahl, wertRel);
                } else if (tag == 513) {
                    vorschau = erster(t, typ, wertRel);
                } else if (tag == 514) {
                    vorschauLaenge = erster(t, typ, wertRel);
                }
            } else if (o.art == EXIF && tag == 40965 && g > 0) {
                liste.add(new Offen(erster(t, typ, wertRel), "Interop-IFD", INTEROP));
            }
        }
        long weiter = o.rel + 2 + 12L * anzahl;
        byte[] v = t.bytes(weiter, 4);
        long naechstes = v == null ? 0 : t.zahl(v, 0, 4);
        if (v != null) {
            k.block(ebene, "n\u00e4chstes", t.basis + weiter, 4, 0, naechstes == 0 ? "kein weiteres Verzeichnis"
                    : "n\u00e4chstes Verzeichnis bei " + naechstes);
        }
        if (streifen != null && datei) {
            String art = kacheln ? "Kachel " : "Streifen ";
            for (int i = 0; i < streifen.length && i < MAX_STREIFEN; i++) {
                long len = laengen != null && i < laengen.length ? laengen[i] : 0;
                k.block(ebene, art + (i + 1), streifen[i], len, 0, len + " Byte Bilddaten");
            }
        }
        if (vorschau > 0 && vorschauLaenge > 0) {
            k.block(ebene, "Vorschaubild", t.basis + vorschau, vorschauLaenge, 0, "JPEG, " + vorschauLaenge + " Byte");
        }
        return naechstes;
    }

    private static long erster(Daten t, int typ, long rel) throws IOException {
        int g = TiffVerzeichnis.groesse(typ);
        byte[] b = g > 0 ? t.bytes(rel, g) : null;
        return b == null ? -1 : t.zahl(b, 0, g);
    }

    private static long[] alle(Daten t, int typ, long zahl, long rel) throws IOException {
        int g = TiffVerzeichnis.groesse(typ);
        int n = (int) Math.min(zahl, MAX_STREIFEN);
        byte[] b = g > 0 ? t.bytes(rel, n * g) : null;
        if (b == null) {
            return new long[0];
        }
        long[] w = new long[n];
        for (int i = 0; i < n; i++) {
            w[i] = t.zahl(b, i * g, g);
        }
        return w;
    }

    /** Der Wert eines Eintrags als kurzer Text. */
    private static String wert(Daten t, int tag, int typ, long zahl, long rel, int art) throws IOException {
        int g = TiffVerzeichnis.groesse(typ);
        if (typ == 2) {
            byte[] b = t.bytes(rel, (int) Math.min(zahl, 64));
            if (b == null) {
                return zahl + " Zeichen (au\u00dferhalb)";
            }
            StringBuilder sb = new StringBuilder("\"");
            for (byte x : b) {
                int c = x & 0xFF;
                if (c == 0) {
                    break;
                }
                sb.append(c >= 0x20 && c < 0x7F ? (char) c : '.');
            }
            return sb.append(zahl > 64 ? "\u2026\"" : "\"").toString();
        }
        if (typ == 7) {
            if ((tag == 36864 || tag == 40960 || art == INTEROP && tag == 2) && zahl == 4) {
                byte[] b = t.bytes(rel, 4);
                return b == null ? "4 Byte" : "\"" + new String(b, StandardCharsets.ISO_8859_1) + "\"";
            }
            return zahl + " Byte";
        }
        int zeigen = (int) Math.min(zahl, typ == 5 || typ == 10 ? 4 : 6);
        byte[] b = t.bytes(rel, zeigen * g);
        if (b == null) {
            return zahl + " \u00d7 " + typName(typ) + " (au\u00dferhalb)";
        }
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < zeigen; i++) {
            if (i > 0) {
                sb.append(", ");
            }
            int p = i * g;
            if (typ == 5 || typ == 10) {
                long z = t.zahl(b, p, 4);
                long nn = t.zahl(b, p + 4, 4);
                if (typ == 10) {
                    z = (int) z;
                    nn = (int) nn;
                }
                sb.append(nn == 0 ? z + "/0" : zahlText((double) z / nn));
            } else if (typ == 11) {
                sb.append(zahlText(Float.intBitsToFloat((int) t.zahl(b, p, 4))));
            } else if (typ == 12) {
                sb.append(zahlText(Double.longBitsToDouble(t.zahl(b, p, 8))));
            } else {
                long v = t.zahl(b, p, g);
                if (typ == 6) {
                    v = (byte) v;
                } else if (typ == 8) {
                    v = (short) v;
                } else if (typ == 9) {
                    v = (int) v;
                }
                sb.append(v);
            }
        }
        if (zahl > zeigen) {
            sb.append(", \u2026 (").append(zahl).append(')');
        }
        return sb.toString();
    }

    private static String zahlText(double d) {
        if (d == Math.rint(d) && Math.abs(d) < 1e15) {
            return Long.toString((long) d);
        }
        String s = String.format(Locale.ROOT, "%.6f", d);
        while (s.endsWith("0")) {
            s = s.substring(0, s.length() - 1);
        }
        return s;
    }

    static String typName(int typ) {
        switch (typ) {
            case 1: return "BYTE";
            case 2: return "ASCII";
            case 3: return "SHORT";
            case 4: return "LONG";
            case 5: return "RATIONAL";
            case 6: return "SBYTE";
            case 7: return "UNDEFINED";
            case 8: return "SSHORT";
            case 9: return "SLONG";
            case 10: return "SRATIONAL";
            case 11: return "FLOAT";
            case 12: return "DOUBLE";
            case 13: return "IFD";
            default: return "Typ " + typ;
        }
    }

    /** Name eines Tags nach TIFF 6.0, EXIF 2.3 und dem GPS-Verzeichnis; null = unbekannt. */
    static String tagName(int tag, int art) {
        if (art == GPS) {
            switch (tag) {
                case 0: return "GPSVersionID";
                case 1: return "GPSLatitudeRef";
                case 2: return "GPSLatitude";
                case 3: return "GPSLongitudeRef";
                case 4: return "GPSLongitude";
                case 5: return "GPSAltitudeRef";
                case 6: return "GPSAltitude";
                case 7: return "GPSTimeStamp";
                case 8: return "GPSSatellites";
                case 12: return "GPSSpeedRef";
                case 13: return "GPSSpeed";
                case 16: return "GPSImgDirectionRef";
                case 17: return "GPSImgDirection";
                case 18: return "GPSMapDatum";
                case 27: return "GPSProcessingMethod";
                case 29: return "GPSDateStamp";
                default: return null;
            }
        }
        if (art == INTEROP) {
            switch (tag) {
                case 1: return "InteroperabilityIndex";
                case 2: return "InteroperabilityVersion";
                default: return null;
            }
        }
        switch (tag) {
            case 254: return "NewSubfileType";
            case 256: return "ImageWidth";
            case 257: return "ImageLength";
            case 258: return "BitsPerSample";
            case 259: return "Compression";
            case 262: return "PhotometricInterpretation";
            case 266: return "FillOrder";
            case 270: return "ImageDescription";
            case 271: return "Make";
            case 272: return "Model";
            case 273: return "StripOffsets";
            case 274: return "Orientation";
            case 277: return "SamplesPerPixel";
            case 278: return "RowsPerStrip";
            case 279: return "StripByteCounts";
            case 282: return "XResolution";
            case 283: return "YResolution";
            case 284: return "PlanarConfiguration";
            case 296: return "ResolutionUnit";
            case 305: return "Software";
            case 306: return "DateTime";
            case 315: return "Artist";
            case 317: return "Predictor";
            case 320: return "ColorMap";
            case 322: return "TileWidth";
            case 323: return "TileLength";
            case 324: return "TileOffsets";
            case 325: return "TileByteCounts";
            case 330: return "SubIFDs";
            case 338: return "ExtraSamples";
            case 339: return "SampleFormat";
            case 513: return "JPEGInterchangeFormat";
            case 514: return "JPEGInterchangeFormatLength";
            case 529: return "YCbCrCoefficients";
            case 530: return "YCbCrSubSampling";
            case 531: return "YCbCrPositioning";
            case 532: return "ReferenceBlackWhite";
            case 700: return "XMP";
            case 33432: return "Copyright";
            case 33434: return "ExposureTime";
            case 33437: return "FNumber";
            case 34665: return "ExifIFD";
            case 34850: return "ExposureProgram";
            case 34853: return "GPSInfo";
            case 34855: return "ISOSpeedRatings";
            case 36864: return "ExifVersion";
            case 36867: return "DateTimeOriginal";
            case 36868: return "DateTimeDigitized";
            case 37121: return "ComponentsConfiguration";
            case 37377: return "ShutterSpeedValue";
            case 37378: return "ApertureValue";
            case 37380: return "ExposureBiasValue";
            case 37381: return "MaxApertureValue";
            case 37383: return "MeteringMode";
            case 37385: return "Flash";
            case 37386: return "FocalLength";
            case 37500: return "MakerNote";
            case 37510: return "UserComment";
            case 40960: return "FlashpixVersion";
            case 40961: return "ColorSpace";
            case 40962: return "PixelXDimension";
            case 40963: return "PixelYDimension";
            case 40965: return "InteroperabilityIFD";
            case 41495: return "SensingMethod";
            case 41728: return "FileSource";
            case 41729: return "SceneType";
            case 41985: return "CustomRendered";
            case 41986: return "ExposureMode";
            case 41987: return "WhiteBalance";
            case 41989: return "FocalLengthIn35mmFilm";
            case 41990: return "SceneCaptureType";
            case 42016: return "ImageUniqueID";
            case 42033: return "BodySerialNumber";
            case 42035: return "LensMake";
            case 42036: return "LensModel";
            default: return null;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/TiffBloecke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/JpegLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, ImageIoDekoder, Pixelwandler, Inhalt, TiffBloecke, Metadaten)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/JpegLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.EOFException;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * JPEG (JFIF, EXIF). STRUKTUR: Segmentkette bis zum ersten Scan, Bildkopf
 * (SOFn), APP1 mit EXIF und XMP, Endmarke EOI am Ende der Daten. VOLL:
 * zusaetzlich alle Scans bis EOI durchlaufen und mit ImageIO dekodieren
 * (verlustbehaftet: ohne Pixel-Pruefsumme).
 */
final class JpegLeser {

    private static final int SOS = 0xDA;
    private static final int EOI = 0xD9;
    private static final int APP1 = 0xE1;

    private static final byte[] EXIF = {'E', 'x', 'i', 'f', 0, 0};
    private static final byte[] XMP = "http://ns.adobe.com/xap/1.0/\0".getBytes(StandardCharsets.US_ASCII);
    private static final byte[] XMP_ERW = "http://ns.adobe.com/xmp/extension/\0".getBytes(StandardCharsets.US_ASCII);

    private JpegLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().bigEndian();
        l.setzen(2);
        k.block(0, "SOI", 0, 2, 2, "Bildanfang (Start of Image)");
        int sof = -1;
        long scanStart;
        while (true) {
            long markePos = l.pos();
            int b = l.u8();
            if (b != 0xFF) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Marke erwartet bei Byte " + markePos).bei(markePos);
            }
            int m = l.u8();
            while (m == 0xFF) {
                m = l.u8();
            }
            if (m == 0x01 || m >= 0xD0 && m <= 0xD7) {
                k.block(0, name(m), markePos, l.pos() - markePos, (int) (l.pos() - markePos), "Marke ohne Daten");
                continue;
            }
            if (m == EOI || m == 0xD8 || m == 0x00) {
                k.block(0, name(m), markePos, l.pos() - markePos, (int) (l.pos() - markePos), null);
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Marke FF%02X vor den Bilddaten (Byte %d)", m, markePos)).bei(markePos);
            }
            int laenge = l.u16();
            if (laenge < 2) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, markePos)).bei(markePos);
            }
            long ende = l.pos() + laenge - 2;
            if (k.beobachtet()) {
                segment(k, m, markePos, ende, laenge);
            }
            if (ende > k.n) {
                throw new EOFException(String.format("Segment FF%02X endet hinter dem Dateiende", m));
            }
            if (istSof(m) && sof < 0) {
                sof = m;
                int praezision = l.u8();
                int hoehe = l.u16();
                int breite = l.u16();
                int komponenten = l.u8();
                if (hoehe == 0) {
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Hoehe 0 (DNL-Marke wird nicht unterstuetzt)")
                        .bei(markePos);
                }
                k.masse(breite, hoehe);
                k.inhalt(inhalt(komponenten, praezision));
                k.kompression(kompression(m));
            } else if (m == APP1) {
                app1(k, k.bytes(l.pos(), laenge - 2), l.pos());
            } else if (m == SOS) {
                if (sof < 0) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Scan ohne Bildkopf (SOF)").bei(markePos);
                }
                scanStart = ende;
                break;
            }
            l.setzen(ende);
        }
        k.einzelbilder(1);

        long eoi = k.voll ? scansDurchlaufen(k, scanStart) : eoiSuchen(k, scanStart);
        if (eoi < 0) {
            if (k.beobachtet() && !k.voll) {
                k.block(0, "Scan", scanStart, k.n - scanStart, 0, "Bilddaten (Entropiedaten) ohne Endmarke");
            }
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "EOI (FFD9) nach den Bilddaten").bei(k.n);
        }
        if (k.beobachtet()) {
            if (!k.voll) {
                k.block(0, "Scan", scanStart, eoi - scanStart, 0, "Bilddaten (Entropiedaten) bis EOI");
            }
            k.block(0, "EOI", eoi, 2, 2, "Bildende (End of Image)");
        }
        k.restPruefen(eoi + 2);

        if (k.voll && k.dekodierbar()) {
            if (sof != 0xC0 && sof != 0xC1 && sof != 0xC2) {
                k.befund(Meldung.NICHT_DEKODIERT, String.format("JPEG-Variante SOF%d", sof - 0xC0));
                return;
            }
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "jpeg", 1);
            if (b != null) {
                ImageIoDekoder.massePruefen(k, b, k.breite(), k.hoehe());
                // nur fuer die Bildwerkstatt (ab 0.5.0): JPEG hat keine Pixel-Pruefsumme
                if (k.pixelGewuenscht()) {
                    Pixelwandler.zeilen(b, k, null);
                }
            }
            k.imDekoder = false;
        }
    }

    private static boolean istSof(int m) {
        return m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC;
    }

    /** Kompression nach SOF-Marke: sequentiell, progressiv oder verlustfrei (auch arithmetisch, hierarchisch). */
    static String kompression(int sof) {
        int art = (sof - 0xC0) & 3;
        if (art == 2) {
            return "JPEG-PROGRESSIVE";
        }
        if (art == 3) {
            return "JPEG-LOSSLESS";
        }
        return "JPEG";
    }

    private static String inhalt(int komponenten, int praezision) {
        if (komponenten == 1) {
            return Inhalt.grau(praezision);
        }
        if (komponenten == 3) {
            return Inhalt.rgb(3 * praezision);
        }
        if (komponenten == 4) {
            return Inhalt.cmyk(4 * praezision);
        }
        return null;
    }

    private static void app1(Bildkontext k, byte[] d, long pos) {
        if (beginnt(d, EXIF)) {
            k.exif(true);
            if (k.beobachtet()) {
                k.block(1, "Exif", pos, EXIF.length, 0, "Kennung Exif\\0\\0");
                TiffBloecke.exif(k, d, EXIF.length, pos + EXIF.length, 1);
            }
            k.gps(Metadaten.gpsInExif(d, EXIF.length, d.length - EXIF.length, k));
        } else if (beginnt(d, XMP)) {
            k.xmp(true);
            k.gps(Metadaten.gpsInXmp(d, XMP.length, d.length - XMP.length));
        } else if (beginnt(d, XMP_ERW)) {
            k.xmp(true);
        }
    }

    private static boolean beginnt(byte[] d, byte[] p) {
        if (d.length < p.length) {
            return false;
        }
        for (int i = 0; i < p.length; i++) {
            if (d[i] != p[i]) {
                return false;
            }
        }
        return true;
    }

    /** STRUKTUR: EOI von hinten suchen, hoechstens bis zum Beginn des ersten Scans. */
    private static long eoiSuchen(Bildkontext k, long grenze) throws IOException {
        int block = 65536;
        long ende = k.n;
        while (ende - 2 >= grenze) {
            long start = Math.max(grenze, ende - block);
            byte[] b = k.q.bytes(start, (int) (ende - start));
            for (int i = b.length - 2; i >= 0; i--) {
                if ((b[i] & 0xFF) == 0xFF && (b[i + 1] & 0xFF) == EOI) {
                    return start + i;
                }
            }
            if (start == grenze) {
                break;
            }
            ende = start + 1;      // ein Byte Ueberlappung fuer FF am Blockende
        }
        return -1;
    }

    /**
     * VOLL: Entropiedaten aller Scans durchlaufen. Im Datenstrom steht FF nur
     * als FF00 (Stopfbyte) oder als Neustartmarke FFD0-FFD7; jede andere Marke
     * beendet den Scan. Liefert die Position von EOI oder -1.
     */
    private static long scansDurchlaufen(Bildkontext k, long pos) throws IOException, Bildfehler {
        int scan = 1;
        while (true) {
            long marke = naechsteMarke(k, pos);
            if (k.beobachtet()) {
                long bis = marke < 0 ? k.n : marke;
                if (bis > pos) {
                    k.block(0, "Scan", pos, bis - pos, 0, "Bilddaten von Scan " + scan + " (Entropiedaten"
                            + (marke < 0 ? ", ohne Endmarke)" : ")"));
                }
            }
            if (marke < 0) {
                return -1;
            }
            int m = k.q.bytes(marke + 1, 1)[0] & 0xFF;
            if (m == EOI) {
                return marke;
            }
            byte[] l = k.q.bytes(marke + 2, 2);
            if (l.length < 2) {
                return -1;
            }
            int laenge = ((l[0] & 0xFF) << 8) | (l[1] & 0xFF);
            if (laenge < 2) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, marke)).bei(marke);
            }
            pos = marke + 2 + laenge;
            if (k.beobachtet()) {
                segment(k, m, marke, pos, laenge);
            }
            if (m == SOS) {
                scan++;
            }
            if (pos > k.n) {
                return -1;
            }
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Name einer Marke nach ITU T.81 (SOF0, DHT, APP1 ...). */
    static String name(int m) {
        if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
            return "SOF" + (m - 0xC0);
        }
        if (m >= 0xD0 && m <= 0xD7) {
            return "RST" + (m - 0xD0);
        }
        if (m >= 0xE0 && m <= 0xEF) {
            return "APP" + (m - 0xE0);
        }
        if (m >= 0xF0 && m <= 0xFD) {
            return "JPG" + (m - 0xF0);
        }
        switch (m) {
            case 0x01: return "TEM";
            case 0xC4: return "DHT";
            case 0xC8: return "JPG";
            case 0xCC: return "DAC";
            case 0xD8: return "SOI";
            case 0xD9: return "EOI";
            case 0xDA: return "SOS";
            case 0xDB: return "DQT";
            case 0xDC: return "DNL";
            case 0xDD: return "DRI";
            case 0xDE: return "DHP";
            case 0xDF: return "EXP";
            case 0xFE: return "COM";
            default: return String.format("FF%02X", m);
        }
    }

    /** Meldet ein Segment mit Laenge (Marke, Laengenfeld, Daten) und einem kurzen Text. */
    private static void segment(Bildkontext k, int m, long marke, long ende, int laenge) throws IOException {
        long datenPos = marke + 4;
        int n = (int) Math.max(0, Math.min(Math.min(laenge - 2, 64), k.n - datenPos));
        byte[] d = n > 0 ? k.q.bytes(datenPos, n) : new byte[0];
        String text;
        if (istSof(m)) {
            text = d.length >= 6 ? "Bildkopf: " + (((d[3] & 0xFF) << 8) | (d[4] & 0xFF)) + " \u00d7 "
                + (((d[1] & 0xFF) << 8) | (d[2] & 0xFF)) + " Pixel, " + (d[5] & 0xFF) + " Komponente(n), "
                + (d[0] & 0xFF) + " Bit, " + sofArt(m) : "Bildkopf";
        } else if (m == 0xC4) {
            text = "Huffman-Tabelle(n)";
        } else if (m == 0xDB) {
            text = "Quantisierungstabelle(n)";
        } else if (m == SOS) {
            text = "Scan-Kopf" + (d.length >= 1 ? ": " + (d[0] & 0xFF) + " Komponente(n)" : "");
        } else if (m == 0xDD) {
            text = d.length >= 2 ? "Neustart-Intervall " + (((d[0] & 0xFF) << 8) | (d[1] & 0xFF)) : "Neustart-Intervall";
        } else if (m == 0xFE) {
            text = "Kommentar: " + lesbar(d, 0, d.length);
        } else if (m == 0xE0 && beginnt(d, new byte[] {'J', 'F', 'I', 'F', 0}) && d.length >= 7) {
            text = "JFIF " + (d[5] & 0xFF) + "." + String.format("%02d", d[6] & 0xFF);
        } else if (m == 0xE0 && beginnt(d, new byte[] {'J', 'F', 'X', 'X', 0})) {
            text = "JFIF-Erweiterung (Vorschaubild)";
        } else if (m == APP1 && beginnt(d, EXIF)) {
            text = "EXIF";
        } else if (m == APP1 && beginnt(d, XMP)) {
            text = "XMP-Paket";
        } else if (m == APP1 && d.length >= 29 && beginnt(d, java.util.Arrays.copyOf(XMP_ERW, 29))) {
            text = "XMP-Erweiterung";
        } else if (m == 0xE2 && beginnt(d, "ICC_PROFILE".getBytes(StandardCharsets.US_ASCII))) {
            text = "ICC-Farbprofil";
        } else if (m == 0xEE && beginnt(d, "Adobe".getBytes(StandardCharsets.US_ASCII))) {
            text = "Adobe (Farbtransformation)";
        } else if (m >= 0xE0 && m <= 0xEF) {
            text = "Anwendungsdaten" + (d.length > 0 ? ": " + lesbar(d, 0, Math.min(d.length, 16)) : "");
        } else {
            text = null;
        }
        k.block(0, name(m), marke, ende - marke, 4, text);
    }

    private static String sofArt(int m) {
        int art = (m - 0xC0) & 3;
        String a = art == 2 ? "progressiv" : art == 3 ? "verlustfrei" : m == 0xC0 ? "Baseline" : "sequentiell";
        return m >= 0xC9 ? a + ", arithmetisch" : m >= 0xC5 && m != 0xC8 ? a + ", hierarchisch" : a;
    }

    /** Druckbarer Anfang eines Textes (bis zur ersten Null, hoechstens 60 Zeichen). */
    static String lesbar(byte[] d, int off, int len) {
        StringBuilder sb = new StringBuilder();
        for (int i = off; i < off + len && sb.length() < 60; i++) {
            int c = d[i] & 0xFF;
            if (c == 0) {
                break;
            }
            sb.append(c >= 0x20 && c < 0x7F ? (char) c : '.');
        }
        return sb.toString();
    }

    /** Position der naechsten echten Marke (FF, dann weder 00 noch D0-D7 noch FF) ab pos, sonst -1. */
    private static long naechsteMarke(Bildkontext k, long pos) throws IOException {
        int block = 65536;
        boolean ff = false;
        while (pos < k.n) {
            byte[] b = k.q.bytes(pos, (int) Math.min(block, k.n - pos));
            for (int i = 0; i < b.length; i++) {
                int c = b[i] & 0xFF;
                if (ff) {
                    if (c != 0x00 && c != 0xFF && (c < 0xD0 || c > 0xD7)) {
                        return pos + i - 1;
                    }
                    ff = c == 0xFF;
                } else {
                    ff = c == 0xFF;
                }
            }
            pos += b.length;
        }
        return -1;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/JpegLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/GifLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Metadaten, JpegLeser, Inhalt, ImageIoDekoder, Pixelwandler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/GifLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;

/**
 * GIF87a/89a. STRUKTUR: Bildschirmbeschreibung, Farbtabellen, alle Bloecke
 * bis zum Trailer (3B), Einzelbilder zaehlen, Zeilensprung des ersten Bildes,
 * Transparenz (Grafiksteuerung), XMP ("XMP DataXMP"). VOLL: alle Einzelbilder
 * mit ImageIO, Pixel-Pruefsumme des ersten in seiner eigenen Groesse.
 */
final class GifLeser {

    private GifLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().littleEndian();
        l.setzen(6);
        int w = l.u16();
        int h = l.u16();
        int gepackt = l.u8();
        l.u8();     // Hintergrundfarbe
        l.u8();     // Seitenverhaeltnis
        int[] global = null;
        int globalBits = 0;
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 6, 6, "Signatur " + new String(k.bytes(0, 6), "ISO-8859-1"));
            k.block(0, "Bildschirm", 6, 7, 0, "Logischer Bildschirm " + w + " \u00d7 " + h
                    + ((gepackt & 0x80) != 0 ? ", globale Farbtabelle mit " + (1 << ((gepackt & 7) + 1)) + " Farben"
                    : ", ohne globale Farbtabelle"));
            if ((gepackt & 0x80) != 0) {
                k.block(0, "Farbtabelle", 13, 3L * (1 << ((gepackt & 7) + 1)), 0, "globale Farbtabelle");
            }
        }
        if ((gepackt & 0x80) != 0) {
            globalBits = (gepackt & 7) + 1;
            global = farben(l.bytes(3 * (1 << globalBits)));
        }
        k.masse(w, h);

        int bilder = 0;
        boolean transparent = false;
        boolean zeilensprung = false;
        int[] palette = global;
        int paletteBits = globalBits;
        while (true) {
            if (l.rest() == 0) {
                if (bilder == 0) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "keine Bilddaten").bei(k.n);
                }
                throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "Trailer (3B) nach " + bilder + " Einzelbild(ern)")
                    .bei(k.n);
            }
            long pos = l.pos();
            int b = l.u8();
            if (b == 0x3B) {
                k.block(0, "Trailer", pos, 1, 1, "Dateiende (3B)");
                break;
            }
            if (b == 0x21) {
                int etikett = l.u8();
                if (etikett == 0xF9) {
                    byte[] gce = unterbloecke(l, true, k);
                    if (gce.length >= 1 && (gce[0] & 1) != 0) {
                        transparent = true;
                    }
                    if (k.beobachtet()) {
                        k.block(0, "Erweiterung F9", pos, l.pos() - pos, 2, "Grafiksteuerung"
                                + (gce.length >= 3 ? ", Pause " + (((gce[2] & 0xFF) << 8 | (gce[1] & 0xFF)) * 10) + " ms"
                                : "") + (gce.length >= 1 && (gce[0] & 1) != 0 ? ", transparente Farbe" : ""));
                    }
                } else if (etikett == 0xFF) {
                    byte[] app = unterbloecke(l, true, k);
                    if (app.length >= 11 && new String(app, 0, 11, "ISO-8859-1").equals("XMP DataXMP")) {
                        k.xmp(true);
                        k.gps(Metadaten.gpsInXmp(app, 11, app.length - 11));
                    }
                    if (k.beobachtet()) {
                        k.block(0, "Erweiterung FF", pos, l.pos() - pos, 2, "Anwendung "
                                + JpegLeser.lesbar(app, 0, Math.min(11, app.length)));
                    }
                } else {
                    unterbloecke(l, false, k);
                    if (k.beobachtet()) {
                        k.block(0, String.format("Erweiterung %02X", etikett), pos, l.pos() - pos, 2,
                                etikett == 0xFE ? "Kommentar" : etikett == 0x01 ? "Klartext" : "Erweiterung");
                    }
                }
            } else if (b == 0x2C) {
                int bx = l.u16();
                int by = l.u16();
                int bw = l.u16();
                int bh = l.u16();
                int g = l.u8();
                if (bw == 0 || bh == 0) {
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Einzelbild " + (bilder + 1) + " mit "
                            + bw + " x " + bh + " Pixel").bei(pos);
                }
                int[] lokal = null;
                int lokalBits = 0;
                if ((g & 0x80) != 0) {
                    lokalBits = (g & 7) + 1;
                    lokal = farben(l.bytes(3 * (1 << lokalBits)));
                }
                long lzwPos = l.pos();
                int lzw = l.u8();
                if (lzw < 1 || lzw > 11) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "LZW-Startbreite " + lzw + " (Byte " + l.pos() + ")")
                        .bei(lzwPos);
                }
                try {
                    unterbloecke(l, false, k);
                } catch (java.io.EOFException x) {
                    if (k.beobachtet()) {
                        k.block(0, "Bild " + (bilder + 1), pos, k.n - pos, 0, bw + " \u00d7 " + bh
                                + ", Daten abgeschnitten");
                    }
                    throw x;
                }
                if (k.beobachtet()) {
                    k.block(0, "Bild " + (bilder + 1), pos, l.pos() - pos, 0, bw + " \u00d7 " + bh + " an " + bx + ", "
                            + by + ((g & 0x40) != 0 ? ", Zeilensprung" : ""));
                    k.block(1, "Bildbeschreibung", pos, 10, 1, "Lage und Gr\u00f6\u00dfe, Merker "
                            + String.format("%02X", g));
                    if (lokal != null) {
                        k.block(1, "Farbtabelle", pos + 10, 3L * (1 << lokalBits), 0, "lokale Farbtabelle mit "
                                + (1 << lokalBits) + " Farben");
                    }
                    k.block(1, "LZW-Daten", lzwPos, l.pos() - lzwPos, 1, "Startbreite " + lzw + " Bit, Unterbl\u00f6cke");
                }
                bilder++;
                if (bilder == 1) {
                    zeilensprung = (g & 0x40) != 0;
                    if (lokal != null) {
                        palette = lokal;
                        paletteBits = lokalBits;
                    }
                }
            } else {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, String.format("unbekannter Block %02X bei Byte %d", b, pos))
                    .bei(pos);
            }
        }
        if (bilder == 0) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "keine Bilddaten vor dem Trailer");
        }
        k.einzelbilder(bilder);
        k.kompression(zeilensprung ? "GIFLZW-INTERLACED" : "GIFLZW");
        int bits = palette == null ? 8 : paletteBits;
        k.inhalt(Inhalt.lut(bits, palette, palette == null ? 0 : palette.length,
                transparent ? Inhalt.TRANSPARENTE_FARBE : Inhalt.KEINE_TRANSPARENZ));
        k.restPruefen(l.pos());

        if (k.voll && k.dekodierbar()) {
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "gif", bilder);
            if (b != null && k.pixelGewuenscht()) {
                Pixelwandler.zeilen(b, k, null);
            }
            k.imDekoder = false;
        }
    }

    private static int[] farben(byte[] d) {
        int[] f = new int[d.length / 3];
        for (int i = 0; i < f.length; i++) {
            f[i] = ((d[3 * i] & 0xFF) << 16) | ((d[3 * i + 1] & 0xFF) << 8) | (d[3 * i + 2] & 0xFF);
        }
        return f;
    }

    /**
     * Unterbloecke bis zum Nullblock. Mit behalten: Inhalt zurueck (bei XMP
     * samt Laengenbytes, die dort Teil des Textes sind; hoechstens 1 MB).
     */
    private static byte[] unterbloecke(Leser l, boolean behalten, Bildkontext k) throws IOException {
        ByteArrayOutputStream out = behalten ? new ByteArrayOutputStream() : null;
        while (true) {
            int n = l.u8();
            if (n == 0) {
                break;
            }
            if (out != null && out.size() < (1 << 20)) {
                if (out.size() > 0) {
                    out.write(n);
                }
                byte[] b = l.bytes(n);
                out.write(b, 0, b.length);
            } else {
                if (l.pos() + n > k.n) {
                    throw new java.io.EOFException("Unterblock bei Byte " + (l.pos() - 1) + " endet hinter dem Dateiende");
                }
                l.ueberspringen(n);
            }
        }
        return out == null ? new byte[0] : out.toByteArray();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/GifLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/PngLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Metadaten, TiffBloecke, Inhalt, ImageIoDekoder, Pixelwandler, JpegLeser)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/PngLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.zip.CRC32;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * PNG. STRUKTUR: Blockkette mit CRC jedes Blocks, IHDR zuerst, PLTE/tRNS,
 * IDAT zusammenhaengend, IEND als Ende; XMP (iTXt, auch komprimiert), EXIF
 * (eXIf), Einzelbilder bei APNG (acTL). VOLL: Dekodieren mit ImageIO, Pixel-
 * Pruefsumme; tRNS bei Graustufen und RGB wendet ORDX selbst an, weil sich
 * ImageIO darin je nach Java-Version unterscheidet.
 */
final class PngLeser {

    /** Kleine Bloecke werden ganz gelesen, grosse nur fuer die CRC durchlaufen. */
    private static final int BEHALTEN = 1 << 20;

    private static final String XMP_SCHLUESSEL = "XML:com.adobe.xmp";

    private PngLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().bigEndian();
        l.setzen(8);
        k.block(0, "Signatur", 0, 8, 8, "PNG-Signatur 89 50 4E 47 0D 0A 1A 0A");
        CRC32 crc = new CRC32();
        byte[] puffer = new byte[65536];

        int farbtyp = -1;
        int tiefe = 0;
        int[] palette = null;
        int paletteAnzahl = 0;
        byte[] trns = null;
        boolean idat = false;
        boolean idatZuende = false;
        boolean iend = false;
        int einzelbilder = 1;

        while (l.rest() > 0) {
            long start = l.pos();
            if (l.rest() < 12) {
                if (k.beobachtet()) {
                    k.block(0, "Rest", start, l.rest(), 0, "abgeschnittener Block");
                }
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Block bei Byte " + start + " abgeschnitten")
                    .bei(start);
            }
            long laenge = l.u32();
            byte[] typBytes = l.bytes(4);
            String typ = new String(typBytes, StandardCharsets.ISO_8859_1);
            if (!blockname(typBytes) || laenge > Integer.MAX_VALUE) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein gueltiger Block bei Byte " + start).bei(start);
            }
            if (k.beobachtet()) {
                k.block(0, typ, start, 12 + laenge, 8, blocktext(k, typ, start + 8, laenge));
            }
            if (farbtyp < 0 && !typ.equals("IHDR")) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "erster Block ist " + typ + ", nicht IHDR").bei(start);
            }
            if (laenge + 4 > l.rest()) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                        "Block " + typ + " (Byte " + start + ") endet hinter dem Dateiende").bei(start);
            }
            crc.reset();
            crc.update(typBytes, 0, 4);
            byte[] d = null;
            if (laenge <= BEHALTEN && behalten(typ)) {
                d = l.bytes((int) laenge);
                crc.update(d, 0, d.length);
            } else {
                long rest = laenge;
                long p = l.pos();
                while (rest > 0) {
                    int n = k.q.lesen(p, puffer, 0, (int) Math.min(puffer.length, rest));
                    if (n <= 0) {
                        throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Block " + typ + " abgeschnitten").bei(start);
                    }
                    crc.update(puffer, 0, n);
                    p += n;
                    rest -= n;
                }
                l.setzen(p);
            }
            long gespeichert = l.u32();
            if (k.beobachtet()) {
                k.block(1, "CRC", start + 8 + laenge, 4, 0, gespeichert == crc.getValue()
                        ? String.format("CRC %08x stimmt", gespeichert)
                        : String.format("CRC gespeichert %08x, berechnet %08x", gespeichert, crc.getValue()));
            }
            if (gespeichert != crc.getValue()) {
                throw new Bildfehler(Meldung.PRUEFSUMME_FALSCH, String.format(
                        "Block %s bei Byte %d: CRC gespeichert %08x, berechnet %08x",
                        typ, start, gespeichert, crc.getValue())).bei(start + 8 + laenge);
            }

            if (d == null && behalten(typ)) {
                if (typ.equals("IHDR") || typ.equals("PLTE") || typ.equals("tRNS")) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Block " + typ + " mit " + laenge + " Byte").bei(start);
                }
                d = new byte[0];        // sehr grosser Zusatzblock: Inhalt wird nicht ausgewertet
            }
            if (typ.equals("IHDR")) {
                if (farbtyp >= 0 || d.length != 13) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IHDR doppelt oder nicht 13 Byte lang").bei(start);
                }
                long w = Metadaten.u32(d, 0, true);
                long h = Metadaten.u32(d, 4, true);
                tiefe = d[8] & 0xFF;
                farbtyp = d[9] & 0xFF;
                if (!gueltig(farbtyp, tiefe) || d[10] != 0 || d[11] != 0 || (d[12] & 0xFF) > 1) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IHDR mit Farbtyp " + farbtyp + ", Tiefe " + tiefe
                            + ", Kompression " + d[10] + ", Filter " + d[11] + ", Zeilensprung " + d[12]).bei(start);
                }
                k.masse(w, h);
                k.kompression(d[12] == 1 ? "DEFLATE-ADAM7" : "DEFLATE");
            } else if (typ.equals("PLTE")) {
                if (d.length % 3 != 0 || d.length / 3 > 256 || idat) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "PLTE mit " + d.length + " Byte oder nach IDAT")
                        .bei(start);
                }
                paletteAnzahl = d.length / 3;
                palette = new int[paletteAnzahl];
                for (int i = 0; i < paletteAnzahl; i++) {
                    palette[i] = ((d[3 * i] & 0xFF) << 16) | ((d[3 * i + 1] & 0xFF) << 8) | (d[3 * i + 2] & 0xFF);
                }
            } else if (typ.equals("tRNS")) {
                trns = d;
            } else if (typ.equals("IDAT")) {
                if (idatZuende) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IDAT-Bloecke nicht zusammenhaengend").bei(start);
                }
                idat = true;
            } else if (typ.equals("IEND")) {
                iend = true;
                break;
            } else if (typ.equals("iTXt") || typ.equals("tEXt") || typ.equals("zTXt")) {
                text(k, typ, d, start);
            } else if (typ.equals("eXIf")) {
                k.exif(true);
                TiffBloecke.exif(k, d, 0, start + 8, 1);
                k.gps(Metadaten.gpsInExif(d, 0, d.length, k));
            } else if (typ.equals("acTL") && d.length >= 8) {
                einzelbilder = (int) Math.max(1, Metadaten.u32(d, 0, true));
            } else if (Character.isUpperCase(typ.charAt(0))) {
                throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "unbekannter kritischer Block " + typ).bei(start);
            }
            if (idat && !typ.equals("IDAT")) {
                idatZuende = true;
            }
        }
        if (!iend) {
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "IEND-Block").bei(k.n);
        }
        if (!idat) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "kein IDAT-Block");
        }
        if (farbtyp == 3 && palette == null) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Palettenbild ohne PLTE");
        }
        k.einzelbilder(einzelbilder);
        k.restPruefen(l.pos());

        int[] schluessel = null;
        if (farbtyp == 0) {
            k.inhalt(tiefe == 1 && trns == null ? "1BITMONOCHROME" : Inhalt.grau(tiefe));
            if (trns != null && trns.length >= 2) {
                schluessel = new int[] {Metadaten.u16(trns, 0, true)};
            }
        } else if (farbtyp == 2) {
            k.inhalt(Inhalt.rgb(3 * tiefe));
            if (trns != null && trns.length >= 6) {
                schluessel = new int[] {Metadaten.u16(trns, 0, true), Metadaten.u16(trns, 2, true),
                    Metadaten.u16(trns, 4, true)};
            }
        } else if (farbtyp == 3) {
            int t = Inhalt.KEINE_TRANSPARENZ;
            if (trns != null) {
                if (trns.length > paletteAnzahl) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "tRNS laenger als die Palette");
                }
                t = Inhalt.TRANSPARENTE_FARBE;
                for (byte a : trns) {
                    int v = a & 0xFF;
                    if (v != 0 && v != 255) {
                        t = Inhalt.ALPHA;
                    }
                }
            }
            k.inhalt(Inhalt.lut(tiefe, palette, paletteAnzahl, t));
        } else if (farbtyp == 4) {
            k.inhalt(Inhalt.grauAlpha(2 * tiefe));
        } else {
            k.inhalt(Inhalt.rgba(4 * tiefe));
        }

        if (k.voll && k.dekodierbar()) {
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "png", 1);
            if (b != null) {
                ImageIoDekoder.massePruefen(k, b, k.breite(), k.hoehe());
                if (k.pixelGewuenscht()) {
                    Pixelwandler.zeilen(b, k, schluessel);
                }
            }
            k.imDekoder = false;
        }
    }

    private static boolean behalten(String typ) {
        return !typ.equals("IDAT") && !typ.equals("fdAT");
    }

    private static boolean blockname(byte[] t) {
        for (byte b : t) {
            if (!(b >= 'A' && b <= 'Z' || b >= 'a' && b <= 'z')) {
                return false;
            }
        }
        return true;
    }

    private static boolean gueltig(int farbtyp, int tiefe) {
        switch (farbtyp) {
            case 0:
                return tiefe == 1 || tiefe == 2 || tiefe == 4 || tiefe == 8 || tiefe == 16;
            case 3:
                return tiefe == 1 || tiefe == 2 || tiefe == 4 || tiefe == 8;
            case 2:
            case 4:
            case 6:
                return tiefe == 8 || tiefe == 16;
            default:
                return false;
        }
    }

    /** XMP in iTXt (auch komprimiert), tEXt oder zTXt mit dem Schluessel XML:com.adobe.xmp. */
    private static void text(Bildkontext k, String typ, byte[] d, long start) {
        int nul = 0;
        while (nul < d.length && d[nul] != 0) {
            nul++;
        }
        String schluessel = new String(d, 0, nul, StandardCharsets.ISO_8859_1);
        if (schluessel.equals("Raw profile type exif") || schluessel.equals("Raw profile type APP1")) {
            k.exif(true);
            return;
        }
        if (!schluessel.equals(XMP_SCHLUESSEL)) {
            return;
        }
        k.xmp(true);
        try {
            int p = nul + 1;
            boolean komprimiert;
            if (typ.equals("iTXt")) {
                komprimiert = d[p] == 1;
                p += 2;
                while (d[p] != 0) {
                    p++;            // Sprache
                }
                p++;
                while (d[p] != 0) {
                    p++;            // uebersetzter Schluessel
                }
                p++;
            } else {
                komprimiert = typ.equals("zTXt");
                if (komprimiert) {
                    p++;
                }
            }
            byte[] text = komprimiert ? inflate(d, p) : d;
            int off = komprimiert ? 0 : p;
            k.gps(Metadaten.gpsInXmp(text, off, text.length - off));
        } catch (RuntimeException | DataFormatException ex) {
            k.befundBei(start, Meldung.METADATEN_FEHLER, "XMP im Block " + typ + " nicht lesbar");
        }
    }

    private static byte[] inflate(byte[] d, int off) throws DataFormatException {
        Inflater inf = new Inflater();
        try {
            inf.setInput(d, off, d.length - off);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] b = new byte[8192];
            while (!inf.finished() && out.size() < 16 * 1024 * 1024) {
                int n = inf.inflate(b);
                if (n == 0 && (inf.needsInput() || inf.needsDictionary())) {
                    break;
                }
                out.write(b, 0, n);
            }
            return out.toByteArray();
        } finally {
            inf.end();
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Kurzer Text zu einem Block fuer den Beobachter; liest hoechstens 80 Byte. */
    private static String blocktext(Bildkontext k, String typ, long daten, long laenge) throws IOException {
        int n = (int) Math.max(0, Math.min(Math.min(laenge, 80), k.n - daten));
        byte[] d = n > 0 ? k.q.bytes(daten, n) : new byte[0];
        if (typ.equals("IHDR") && d.length >= 13) {
            int ft = d[9] & 0xFF;
            String art = ft == 0 ? "Grau" : ft == 2 ? "RGB" : ft == 3 ? "Palette" : ft == 4 ? "Grau mit Alpha"
                : ft == 6 ? "RGBA" : "Farbtyp " + ft;
            return "Bildkopf: " + Metadaten.u32(d, 0, true) + " \u00d7 " + Metadaten.u32(d, 4, true) + " Pixel, "
                + (d[8] & 0xFF) + " Bit, " + art + (d[12] == 1 ? ", Zeilensprung (Adam7)" : "");
        }
        if (typ.equals("PLTE")) {
            return "Palette mit " + laenge / 3 + " Farben";
        }
        if (typ.equals("tRNS")) {
            return "Transparenz (" + laenge + " Byte)";
        }
        if (typ.equals("IDAT")) {
            return "Bilddaten (zlib), " + laenge + " Byte";
        }
        if (typ.equals("IEND")) {
            return "Bildende";
        }
        if (typ.equals("tEXt") || typ.equals("zTXt") || typ.equals("iTXt")) {
            return (typ.equals("tEXt") ? "Text" : typ.equals("zTXt") ? "Text, komprimiert" : "Text (UTF-8)") + ": "
                + JpegLeser.lesbar(d, 0, d.length);
        }
        if (typ.equals("eXIf")) {
            return "EXIF";
        }
        if (typ.equals("acTL") && d.length >= 8) {
            return "Animation: " + Metadaten.u32(d, 0, true) + " Einzelbilder";
        }
        if (typ.equals("fcTL")) {
            return "Einzelbild-Steuerung";
        }
        if (typ.equals("fdAT")) {
            return "Einzelbild-Daten";
        }
        if (typ.equals("gAMA") && d.length >= 4) {
            return "Gamma " + Metadaten.u32(d, 0, true) / 100000.0;
        }
        if (typ.equals("sRGB")) {
            return "sRGB-Farbraum";
        }
        if (typ.equals("iCCP")) {
            return "ICC-Profil: " + JpegLeser.lesbar(d, 0, d.length);
        }
        if (typ.equals("cHRM")) {
            return "Prim\u00e4rfarben";
        }
        if (typ.equals("pHYs") && d.length >= 9) {
            return "Pixelma\u00dfe " + Metadaten.u32(d, 0, true) + " \u00d7 " + Metadaten.u32(d, 4, true)
                + (d[8] == 1 ? " je Meter" : " (Verh\u00e4ltnis)");
        }
        if (typ.equals("tIME") && d.length >= 7) {
            return String.format(java.util.Locale.ROOT, "Zeit %04d-%02d-%02d %02d:%02d:%02d",
                    Metadaten.u16(d, 0, true), d[2], d[3], d[4], d[5], d[6]);
        }
        if (typ.equals("bKGD")) {
            return "Hintergrundfarbe";
        }
        return Character.isUpperCase(typ.charAt(0)) ? "kritischer Block" : "Zusatzblock";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/PngLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/TgaLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, JpegLeser, Metadaten, Inhalt)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/TgaLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * Truevision TGA (1.0 und 2.0 mit Fusszeile). Typen 1/2/3 roh, 9/10/11 RLE;
 * Farbtabelle, Ursprung (oben/unten, links/rechts), Alpha-Bits. STRUKTUR:
 * Kopf, Farbtabelle, Datenlaenge bzw. RLE-Pakete bis zum letzten Pixel.
 * Dekoder in ORDX selbst; 15/16 Bit gestreckt, Alpha nur mit Alpha-Bits.
 */
final class TgaLeser {

    private static final int FUSS = 26;

    private TgaLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().littleEndian();
        int idLaenge = l.u8();
        int tabelleTyp = l.u8();
        int typ = l.u8();
        int tabStart = l.u16();
        int tabLaenge = l.u16();
        int tabTiefe = l.u8();
        l.u16();
        l.u16();
        int w = l.u16();
        int h = l.u16();
        int tiefe = l.u8();
        int beschreibung = l.u8();
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 18, 0, "Typ " + typ + ", " + w + " \u00d7 " + h + ", " + tiefe + " Bit"
                    + (tabelleTyp == 1 ? ", Farbtabelle " + tabLaenge + " \u00d7 " + tabTiefe + " Bit" : ""));
            if (idLaenge > 0) {
                byte[] id = k.q.bytes(18, Math.min(idLaenge, 60));
                k.block(0, "Bildkennung", 18, idLaenge, 0, JpegLeser.lesbar(id, 0, id.length));
            }
        }
        if (typ == 32 || typ == 33) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "TGA-Typ " + typ + " (Huffman/Delta)").bei(2);
        }
        boolean farbtabelle = typ == 1 || typ == 9;
        boolean grau = typ == 3 || typ == 11;
        boolean rle = typ >= 9;
        if (!(farbtabelle || grau || typ == 2 || typ == 10) || tabelleTyp > 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "TGA-Typ " + typ + " mit Farbtabellentyp " + tabelleTyp)
                .bei(1);
        }
        boolean tiefeOk = farbtabelle ? tiefe == 8 || tiefe == 16
                : grau ? tiefe == 8 || tiefe == 16 : tiefe == 15 || tiefe == 16 || tiefe == 24 || tiefe == 32;
        if (!tiefeOk || farbtabelle && (tabelleTyp != 1 || tabLaenge == 0)) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "TGA-Typ " + typ + " mit " + tiefe + " Bit je Pixel").bei(16);
        }
        k.masse(w, h);
        int alphaBits = beschreibung & 0x0F;

        long ende = k.n;
        boolean fuss = false;
        if (k.n >= 18 + FUSS) {
            byte[] f = k.q.bytes(k.n - FUSS, FUSS);
            if (new String(f, 8, 18, "ISO-8859-1").equals("TRUEVISION-XFILE.\0")) {
                fuss = true;
                long erw = Metadaten.u32(f, 0, false);
                long ent = Metadaten.u32(f, 4, false);
                ende = k.n - FUSS;
                if (erw > 0 && erw < ende) {
                    ende = erw;
                }
                if (ent > 0 && ent < ende) {
                    ende = ent;
                }
            }
        }

        int eintrag = (tabTiefe + 7) / 8;
        long tabPos = 18 + idLaenge;
        int[] palette = null;
        if (tabelleTyp == 1) {
            if (tabTiefe != 15 && tabTiefe != 16 && tabTiefe != 24 && tabTiefe != 32) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Farbtabelle mit " + tabTiefe + " Bit").bei(7);
            }
            if (k.beobachtet()) {
                k.block(0, "Farbtabelle", tabPos, (long) tabLaenge * eintrag, 0, tabLaenge + " Farben zu " + tabTiefe
                        + " Bit");
            }
            byte[] t = k.bytes(tabPos, tabLaenge * eintrag);
            palette = new int[tabLaenge];
            for (int i = 0; i < tabLaenge; i++) {
                palette[i] = farbe(t, i * eintrag, tabTiefe, alphaBits);
            }
        }
        long start = tabPos + (long) tabLaenge * (tabelleTyp == 1 ? eintrag : 0);
        int bpp = (tiefe + 7) / 8;

        if (farbtabelle) {
            int[] rgb = new int[palette.length];
            for (int i = 0; i < rgb.length; i++) {
                rgb[i] = palette[i] & 0xFFFFFF;
            }
            k.inhalt(Inhalt.lut(tiefe, rgb, rgb.length, Inhalt.KEINE_TRANSPARENZ));
        } else if (grau) {
            k.inhalt(tiefe == 8 ? Inhalt.grau(8) : Inhalt.grauAlpha(16));
        } else if (tiefe == 32) {
            k.inhalt(alphaBits == 8 ? Inhalt.rgba(32) : Inhalt.rgb(32));
        } else {
            k.inhalt(Inhalt.rgb(tiefe == 24 ? 24 : 16));
        }
        k.kompression(rle ? "TARGARLE" : "NONE");
        k.einzelbilder(1);

        long pixel = (long) w * h;
        long datenEnde;
        if (k.beobachtet() && fuss) {
            byte[] f = k.bytes(k.n - FUSS, FUSS);
            long erw = Metadaten.u32(f, 0, false);
            long ent = Metadaten.u32(f, 4, false);
            k.block(0, "Fu\u00df", k.n - FUSS, FUSS, 0, "TRUEVISION-XFILE, Erweiterung bei " + erw
                    + ", Entwicklerverzeichnis bei " + ent);
            if (erw > 0 && erw + 2 <= k.n - FUSS) {
                int el = Metadaten.u16(k.bytes(erw, 2), 0, false);
                k.block(0, "Erweiterung", erw, Math.min(el, k.n - FUSS - erw), 0, "Erweiterungsbereich (" + el + " Byte)");
            }
            if (ent > 0 && ent + 2 <= k.n - FUSS) {
                int anzahl = Metadaten.u16(k.bytes(ent, 2), 0, false);
                k.block(0, "Entwickler", ent, 2 + 10L * anzahl, 0, "Entwicklerverzeichnis mit " + anzahl + " Eintr\u00e4gen");
            }
        }
        if (!rle) {
            datenEnde = start + pixel * bpp;
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, pixel * bpp, 0, "unkomprimiert, " + pixel + " Pixel zu " + bpp + " Byte");
            }
            if (datenEnde > ende) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, h, pixel * bpp,
                        Math.max(0, ende - start))).bei(ende);
            }
        } else {
            try {
                datenEnde = rleDurchlaufen(k, start, ende, pixel, bpp, null);
            } catch (Bildfehler x) {
                if (k.beobachtet()) {
                    k.block(0, "Bilddaten", start, ende - start, 0, "RLE, unvollst\u00e4ndig");
                }
                throw x;
            }
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", start, datenEnde - start, 0, "RLE, " + pixel + " Pixel");
            }
        }
        if (!fuss) {
            k.restPruefen(datenEnde);
        }

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            int[] bild = new int[(int) pixel];
            if (rle) {
                rleDurchlaufen(k, start, ende, pixel, bpp, new Wandler(bild, tiefe, grau, palette, tabStart, alphaBits));
            } else {
                Wandler wa = new Wandler(bild, tiefe, grau, palette, tabStart, alphaBits);
                byte[] d = k.bytes(start, (int) (pixel * bpp));
                for (int i = 0; i < pixel; i++) {
                    wa.pixel(d, i * bpp);
                }
            }
            boolean oben = (beschreibung & 0x20) != 0;
            boolean rechts = (beschreibung & 0x10) != 0;
            byte[] z = new byte[w * 4];
            k.pixelBeginn();
            for (int y = 0; y < h; y++) {
                int zeile = oben ? y : h - 1 - y;
                for (int x = 0; x < w; x++) {
                    int c = bild[zeile * w + (rechts ? w - 1 - x : x)];
                    z[4 * x] = (byte) (c >> 16);
                    z[4 * x + 1] = (byte) (c >> 8);
                    z[4 * x + 2] = (byte) c;
                    z[4 * x + 3] = (byte) (c >>> 24);
                }
                k.pixelZeile(z, z.length);
            }
            k.pixelEnde();
            k.imDekoder = false;
        }
    }

    /** ARGB aus einem Tabelleneintrag oder Pixel mit 15, 16, 24 oder 32 Bit (BGR[A]). */
    static int farbe(byte[] d, int o, int tiefe, int alphaBits) {
        if (tiefe == 24) {
            return 0xFF000000 | ((d[o + 2] & 0xFF) << 16) | ((d[o + 1] & 0xFF) << 8) | (d[o] & 0xFF);
        }
        if (tiefe == 32) {
            int a = alphaBits == 8 ? d[o + 3] & 0xFF : 255;
            return (a << 24) | ((d[o + 2] & 0xFF) << 16) | ((d[o + 1] & 0xFF) << 8) | (d[o] & 0xFF);
        }
        int v = (d[o] & 0xFF) | ((d[o + 1] & 0xFF) << 8);
        int r = Inhalt.achtBit((v >> 10) & 31, 5);
        int g = Inhalt.achtBit((v >> 5) & 31, 5);
        int b = Inhalt.achtBit(v & 31, 5);
        int a = tiefe == 16 && alphaBits >= 1 ? ((v & 0x8000) != 0 ? 255 : 0) : 255;
        return (a << 24) | (r << 16) | (g << 8) | b;
    }

    /** Setzt Pixel der Reihe nach in ein ARGB-Feld (Dateireihenfolge). */
    static final class Wandler {
        private final int[] bild;
        private final int tiefe;
        private final boolean grau;
        private final int[] palette;
        private final int tabStart;
        private final int alphaBits;
        private int i;

        Wandler(int[] bild, int tiefe, boolean grau, int[] palette, int tabStart, int alphaBits) {
            this.bild = bild;
            this.tiefe = tiefe;
            this.grau = grau;
            this.palette = palette;
            this.tabStart = tabStart;
            this.alphaBits = alphaBits;
        }

        void pixel(byte[] d, int o) {
            if (i >= bild.length) {
                return;
            }
            int c;
            if (palette != null) {
                int idx = (tiefe == 8 ? d[o] & 0xFF : (d[o] & 0xFF) | ((d[o + 1] & 0xFF) << 8)) - tabStart;
                if (idx < 0 || idx >= palette.length) {
                    throw new IllegalArgumentException("Farbindex " + (idx + tabStart) + " ausserhalb der Tabelle");
                }
                c = palette[idx];
            } else if (grau) {
                int g = d[o] & 0xFF;
                int a = tiefe == 16 ? d[o + 1] & 0xFF : 255;
                c = (a << 24) | (g << 16) | (g << 8) | g;
            } else {
                c = farbe(d, o, tiefe, alphaBits);
            }
            bild[i++] = c;
        }
    }

    /**
     * RLE-Pakete bis zum letzten Pixel durchlaufen (Kopfbyte: Bit 7 = Lauf,
     * Bits 0-6 = Anzahl - 1). Liefert das Ende der Daten.
     */
    private static long rleDurchlaufen(Bildkontext k, long start, long ende, long pixel, int bpp, Wandler wa)
            throws IOException, Bildfehler {
        long verfuegbar = Math.max(0, ende - start);
        byte[] d = k.q.bytes(start, (int) Math.min(verfuegbar, Integer.MAX_VALUE - 8));
        int p = 0;
        long gezaehlt = 0;
        while (gezaehlt < pixel) {
            if (p >= d.length) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden").bei(ende);
            }
            int kopf = d[p++] & 0xFF;
            int anzahl = (kopf & 0x7F) + 1;
            if ((kopf & 0x80) != 0) {
                if (p + bpp > d.length) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden").bei(ende);
                }
                if (wa != null) {
                    for (int i = 0; i < anzahl; i++) {
                        wa.pixel(d, p);
                    }
                }
                p += bpp;
            } else {
                if (p + anzahl * bpp > d.length) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden").bei(ende);
                }
                if (wa != null) {
                    for (int i = 0; i < anzahl; i++) {
                        wa.pixel(d, p + i * bpp);
                    }
                }
                p += anzahl * bpp;
            }
            gezaehlt += anzahl;
        }
        return start + p;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/TgaLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/TiffDekoder  (nutzt Meldung, Leser, Bildkontext, TiffVerzeichnis, Bildfehler, Inhalt)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/TiffDekoder" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * Dekoder fuer TIFF-Seiten: Streifen und (ab 0.5.0) Kacheln, ein Kanalblock
 * (PlanarConfiguration 1), ohne Kompression, LZW (mit horizontalem
 * Praediktor), Deflate, PackBits; Graustufen (WhiteIsZero, BlackIsZero),
 * RGB, Palette, je mit Alpha, und (ab 0.5.0) CMYK mit 8 oder 16 Bit nach den
 * Formeln von Oracle Multimedia (R = 255 * (1 - K/255) * (1 - C/255) ...);
 * 1, 2, 4, 8 und 16 Bit. Andere Varianten (CCITT, JPEG, YCbCr ...) liefern
 * ihre Eigenschaften, werden aber nicht dekodiert (Warnung).
 */
final class TiffDekoder {

    private TiffDekoder() {
    }

    static void seite(Bildkontext k, Leser l, TiffVerzeichnis.Seite s, boolean pixel) throws IOException, Bildfehler {
        int w = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.BREITE, 0);
        int h = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.HOEHE, 0);
        int spp = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KANAELE, 1);
        int bits = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.BITS, 1);
        int kompr = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KOMPRESSION, 1);
        int fm = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.FARBMODELL, spp >= 3 ? 2 : 1);
        int planar = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.PLANAR, 1);
        int praediktor = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.PRAEDIKTOR, 1);
        int zahlenformat = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.ZAHLENFORMAT, 1);
        long zps = TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.ZEILEN, 0xFFFFFFFFL);
        boolean kacheln = s.tags.containsKey(TiffVerzeichnis.KACHELN);
        int kw = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KACHEL_BREITE, 0);
        int kh = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KACHEL_HOEHE, 0);
        String grund = null;
        if (w <= 0 || h <= 0) {
            grund = "ohne Masse";
        } else if (kacheln && (kw <= 0 || kh <= 0 || (long) kw * kh > Bildkontext.MAX_PIXEL)) {
            grund = "Kacheln ohne gueltige TileWidth/TileLength";
        } else if (kompr != 1 && kompr != 5 && kompr != 8 && kompr != 32946 && kompr != 32773) {
            grund = "Kompression " + TiffVerzeichnis.kompression(kompr, praediktor);
        } else if (planar != 1 && spp > 1) {
            grund = "Kanaele getrennt (PlanarConfiguration 2)";
        } else if (fm != 0 && fm != 1 && fm != 2 && fm != 3 && fm != 5) {
            grund = "Farbmodell " + fm;
        } else if (fm == 5 && (bits != 8 && bits != 16
                || TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.TINTENSATZ, 1) != 1)) {
            grund = "CMYK mit " + bits + " Bit oder ohne InkSet CMYK";
        } else if (zahlenformat != 1) {
            grund = "Zahlenformat " + zahlenformat;
        } else if (bits != 1 && bits != 2 && bits != 4 && bits != 8 && bits != 16 || fm == 2 && bits < 8) {
            grund = bits + " Bit je Kanal";
        } else if (praediktor != 1 && praediktor != 2) {
            grund = "Praediktor " + praediktor;
        } else if (TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.FUELLFOLGE, 1) != 1) {
            grund = "Bitfolge umgekehrt (FillOrder 2)";
        } else if (kompr == 5 && altesLzw(k, l, s)) {
            grund = "LZW in der alten Schreibweise (vor TIFF 6.0)";
        }
        int farben = fm == 2 ? 3 : fm == 5 ? 4 : 1;
        if (grund == null && (spp < farben || fm == 3 && spp != 1 && !TiffVerzeichnis.alpha(l, s, spp, fm))) {
            grund = spp + " Kanaele bei Farbmodell " + fm;
        }
        if (grund != null) {
            k.befund(Meldung.NICHT_DEKODIERT, "Seite " + s.nummer + ": " + grund);
            return;
        }
        boolean alpha = TiffVerzeichnis.alpha(l, s, spp, fm);
        boolean bigEndian = l.quelle().bytes(0, 1)[0] == 'M';
        int[] palette = null;
        if (fm == 3) {
            TiffVerzeichnis.Eintrag t = s.tags.get(TiffVerzeichnis.FARBTABELLE);
            int anzahl = 1 << bits;
            if (t == null || t.anzahl < 3L * anzahl) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": Palettenbild ohne vollstaendige ColorMap");
            }
            palette = new int[anzahl];
            for (int i = 0; i < anzahl; i++) {
                int r = (int) TiffVerzeichnis.wert(l, t, i) >> 8;
                int g = (int) TiffVerzeichnis.wert(l, t, anzahl + i) >> 8;
                int b = (int) TiffVerzeichnis.wert(l, t, 2 * anzahl + i) >> 8;
                palette[i] = 0xFF000000 | (r << 16) | (g << 8) | b;
            }
        }

        if (kacheln) {
            kacheln(k, l, s, w, h, kw, kh, spp, bits, kompr, fm, alpha, palette, praediktor, bigEndian, pixel);
            return;
        }
        long[] off = TiffVerzeichnis.werte(l, s.tags.get(TiffVerzeichnis.STREIFEN));
        TiffVerzeichnis.Eintrag lenE = s.tags.get(TiffVerzeichnis.STREIFEN_BYTES);
        long[] len = lenE == null ? null : TiffVerzeichnis.werte(l, lenE);
        int zeile = (int) (((long) w * spp * bits + 7) / 8);
        int zeilenJeStreifen = (int) Math.min(h, Math.max(1, zps));
        int streifen = (h + zeilenJeStreifen - 1) / zeilenJeStreifen;
        if (off.length < streifen) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": " + off.length + " Streifen, "
                    + streifen + " noetig");
        }
        byte[] rgba = new byte[w * 4];
        if (pixel) {
            k.pixelBeginn();
        }
        for (int i = 0; i < streifen; i++) {
            int zeilen = Math.min(zeilenJeStreifen, h - i * zeilenJeStreifen);
            int soll = zeile * zeilen;
            long n = len != null ? len[i] : soll;
            byte[] roh = k.bytes(off[i], (int) Math.min(n, Integer.MAX_VALUE - 8));
            byte[] daten = entpacken(kompr, roh, soll);
            if (daten.length < soll) {
                throw new Bildfehler(Meldung.DEKODIERFEHLER, "Seite " + s.nummer + ", Streifen " + (i + 1) + ": "
                        + daten.length + " statt " + soll + " Byte").bei(off[i]);
            }
            if (praediktor == 2) {
                praediktor(daten, zeilen, zeile, w, spp, bits, bigEndian);
            }
            if (pixel) {
                for (int y = 0; y < zeilen; y++) {
                    zeileWandeln(daten, y * zeile, w, spp, bits, fm, alpha, palette, bigEndian, rgba);
                    k.pixelZeile(rgba, rgba.length);
                }
            }
        }
        if (pixel) {
            k.pixelEnde();
        }
    }

    /**
     * Kacheln (ab 0.5.0): jede Kachel wird entpackt, der Praediktor gilt je
     * Kachelzeile; die Kacheln einer Reihe ergeben zusammen kh Bildzeilen.
     * Kacheln am rechten und unteren Rand sind aufgefuellt und werden beschnitten.
     */
    private static void kacheln(Bildkontext k, Leser l, TiffVerzeichnis.Seite s, int w, int h, int kw, int kh,
                                int spp, int bits, int kompr, int fm, boolean alpha, int[] palette,
                                int praediktor, boolean bigEndian, boolean pixel) throws IOException, Bildfehler {
        long[] off = TiffVerzeichnis.werte(l, s.tags.get(TiffVerzeichnis.KACHELN));
        TiffVerzeichnis.Eintrag lenE = s.tags.get(TiffVerzeichnis.KACHEL_BYTES);
        long[] len = lenE == null ? null : TiffVerzeichnis.werte(l, lenE);
        int quer = (w + kw - 1) / kw;
        int hoch = (h + kh - 1) / kh;
        if (off.length < (long) quer * hoch) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": " + off.length + " Kacheln, "
                    + ((long) quer * hoch) + " noetig");
        }
        int kachelZeile = (int) (((long) kw * spp * bits + 7) / 8);
        int soll = kachelZeile * kh;
        int zeile = (int) (((long) w * spp * bits + 7) / 8);
        int probenBits = spp * bits;
        byte[] band = new byte[zeile * kh];
        byte[] rgba = new byte[w * 4];
        if (pixel) {
            k.pixelBeginn();
        }
        for (int ty = 0; ty < hoch; ty++) {
            java.util.Arrays.fill(band, (byte) 0);
            for (int tx = 0; tx < quer; tx++) {
                int i = ty * quer + tx;
                long n = len != null ? len[i] : soll;
                byte[] roh = k.bytes(off[i], (int) Math.min(n, Integer.MAX_VALUE - 8));
                byte[] daten = entpacken(kompr, roh, soll);
                if (daten.length < soll) {
                    throw new Bildfehler(Meldung.DEKODIERFEHLER, "Seite " + s.nummer + ", Kachel " + (i + 1) + ": "
                            + daten.length + " statt " + soll + " Byte").bei(off[i]);
                }
                if (praediktor == 2) {
                    praediktor(daten, kh, kachelZeile, kw, spp, bits, bigEndian);
                }
                int breite = Math.min(kw, w - tx * kw);
                for (int y = 0; y < kh; y++) {
                    int ziel = y * zeile;
                    if (probenBits % 8 == 0) {
                        int b = probenBits / 8;
                        System.arraycopy(daten, y * kachelZeile, band, ziel + tx * kw * b, breite * b);
                    } else {
                        for (int x = 0; x < breite; x++) {
                            for (int c = 0; c < spp; c++) {
                                int v = wert(daten, y * kachelZeile, x * spp + c, bits, bigEndian);
                                int bit = ((tx * kw + x) * spp + c) * bits;
                                int sh = 8 - bits - (bit & 7);
                                band[ziel + (bit >> 3)] |= (byte) (v << sh);
                            }
                        }
                    }
                }
            }
            if (pixel) {
                int zeilen = Math.min(kh, h - ty * kh);
                for (int y = 0; y < zeilen; y++) {
                    zeileWandeln(band, y * zeile, w, spp, bits, fm, alpha, palette, bigEndian, rgba);
                    k.pixelZeile(rgba, rgba.length);
                }
            }
        }
        if (pixel) {
            k.pixelEnde();
        }
    }

    /** Alte LZW-Schreibweise (LSB zuerst): beginnt mit 00 und gesetztem untersten Bit. */
    private static boolean altesLzw(Bildkontext k, Leser l, TiffVerzeichnis.Seite s) throws IOException {
        TiffVerzeichnis.Eintrag e = s.tags.get(TiffVerzeichnis.STREIFEN);
        if (e == null) {
            return false;
        }
        byte[] b = k.q.bytes(TiffVerzeichnis.wert(l, e, 0), 2);
        return b.length == 2 && b[0] == 0 && (b[1] & 1) != 0;
    }

    static byte[] entpacken(int kompr, byte[] roh, int soll) throws Bildfehler {
        if (kompr == 1) {
            return roh;
        }
        if (kompr == 32773) {
            return packBits(roh, soll);
        }
        if (kompr == 5) {
            return lzw(roh, soll);
        }
        return deflate(roh, soll);
    }

    static byte[] packBits(byte[] ein, int soll) {
        byte[] aus = new byte[soll];
        int p = 0;
        int o = 0;
        while (p < ein.length && o < soll) {
            int n = ein[p++];
            if (n >= 0) {
                int c = Math.min(n + 1, Math.min(soll - o, ein.length - p));
                System.arraycopy(ein, p, aus, o, c);
                p += n + 1;
                o += c;
            } else if (n != -128) {
                if (p >= ein.length) {
                    break;
                }
                byte v = ein[p++];
                int c = Math.min(1 - n, soll - o);
                for (int i = 0; i < c; i++) {
                    aus[o++] = v;
                }
            }
        }
        return o == soll ? aus : java.util.Arrays.copyOf(aus, o);
    }

    private static byte[] deflate(byte[] ein, int soll) throws Bildfehler {
        Inflater inf = new Inflater();
        try {
            inf.setInput(ein);
            byte[] aus = new byte[soll];
            int o = 0;
            while (o < soll && !inf.finished()) {
                int n = inf.inflate(aus, o, soll - o);
                if (n == 0 && (inf.needsInput() || inf.needsDictionary())) {
                    break;
                }
                o += n;
            }
            return o == soll ? aus : java.util.Arrays.copyOf(aus, o);
        } catch (DataFormatException e) {
            throw new Bildfehler(Meldung.DEKODIERFEHLER, "Deflate: " + e.getMessage());
        } finally {
            inf.end();
        }
    }

    /**
     * LZW nach TIFF 6.0 (wie libtiff): Codes ab 9 Bit, hoechstwertiges Bit
     * zuerst; die Breite waechst, sobald der naechste freie Code 511, 1023
     * bzw. 2047 erreicht; ClearCode 256, EndOfInformation 257.
     */
    static byte[] lzw(byte[] ein, int soll) throws Bildfehler {
        int[] praefix = new int[4096];
        byte[] zeichen = new byte[4096];
        byte[] erstes = new byte[4096];
        int[] laenge = new int[4096];
        for (int i = 0; i < 256; i++) {
            zeichen[i] = (byte) i;
            erstes[i] = (byte) i;
            laenge[i] = 1;
        }
        byte[] aus = new byte[soll];
        int o = 0;
        int breite = 9;
        int naechster = 258;
        int alt = -1;
        long puffer = 0;
        int bits = 0;
        int p = 0;
        while (o < soll) {
            while (bits < breite && p < ein.length) {
                puffer = (puffer << 8) | (ein[p++] & 0xFF);
                bits += 8;
            }
            if (bits < breite) {
                break;
            }
            int code = (int) ((puffer >>> (bits - breite)) & ((1 << breite) - 1));
            bits -= breite;
            if (code == 257) {
                break;
            }
            if (code == 256) {
                breite = 9;
                naechster = 258;
                alt = -1;
                continue;
            }
            if (alt == -1) {
                if (code > 255) {
                    throw new Bildfehler(Meldung.DEKODIERFEHLER, "LZW: erster Code " + code);
                }
                aus[o++] = (byte) code;
                alt = code;
                continue;
            }
            int neu;
            if (code < naechster) {
                neu = code;
            } else if (code == naechster) {
                neu = -1;
            } else {
                throw new Bildfehler(Meldung.DEKODIERFEHLER, "LZW: Code " + code + " nicht in der Tabelle");
            }
            if (naechster >= 4096) {
                throw new Bildfehler(Meldung.DEKODIERFEHLER, "LZW: Tabelle voll ohne ClearCode");
            }
            byte anfang = neu >= 0 ? erstes[neu] : erstes[alt];
            praefix[naechster] = alt;
            zeichen[naechster] = anfang;
            erstes[naechster] = erstes[alt];
            laenge[naechster] = laenge[alt] + 1;
            int ausgabe = neu >= 0 ? neu : naechster;
            naechster++;
            int n = laenge[ausgabe];
            int c = ausgabe;
            for (int i = n - 1; i >= 0; i--) {
                if (o + i < soll) {
                    aus[o + i] = zeichen[c];
                }
                c = praefix[c];
            }
            o = Math.min(soll, o + n);
            if (naechster >= (1 << breite) - 1 && breite < 12) {
                breite++;
            }
            alt = ausgabe;
        }
        return o == soll ? aus : java.util.Arrays.copyOf(aus, o);
    }

    /** Horizontaler Praediktor: Werte sind Differenzen zum linken Nachbarn desselben Kanals. */
    private static void praediktor(byte[] d, int zeilen, int zeile, int w, int spp, int bits, boolean be) {
        if (bits == 8) {
            for (int y = 0; y < zeilen; y++) {
                int b = y * zeile;
                for (int i = spp; i < w * spp; i++) {
                    d[b + i] = (byte) (d[b + i] + d[b + i - spp]);
                }
            }
        } else if (bits == 16) {
            for (int y = 0; y < zeilen; y++) {
                int b = y * zeile;
                for (int i = spp; i < w * spp; i++) {
                    int v = u16(d, b + 2 * i, be) + u16(d, b + 2 * (i - spp), be);
                    setze16(d, b + 2 * i, v, be);
                }
            }
        }
    }

    private static int u16(byte[] d, int p, boolean be) {
        return be ? ((d[p] & 0xFF) << 8) | (d[p + 1] & 0xFF) : ((d[p + 1] & 0xFF) << 8) | (d[p] & 0xFF);
    }

    private static void setze16(byte[] d, int p, int v, boolean be) {
        if (be) {
            d[p] = (byte) (v >> 8);
            d[p + 1] = (byte) v;
        } else {
            d[p] = (byte) v;
            d[p + 1] = (byte) (v >> 8);
        }
    }

    /** Abtastwert j (0 ... w*spp-1) einer Zeile. */
    private static int wert(byte[] d, int basis, int j, int bits, boolean be) {
        if (bits == 8) {
            return d[basis + j] & 0xFF;
        }
        if (bits == 16) {
            return u16(d, basis + 2 * j, be);
        }
        int bit = j * bits;
        int b = d[basis + (bit >> 3)] & 0xFF;
        return (b >> (8 - bits - (bit & 7))) & ((1 << bits) - 1);
    }

    private static void zeileWandeln(byte[] d, int basis, int w, int spp, int bits, int fm, boolean alpha,
                                     int[] palette, boolean be, byte[] rgba) {
        int max = (1 << bits) - 1;
        for (int x = 0; x < w; x++) {
            int j = x * spp;
            int r;
            int g;
            int b;
            int a = 255;
            if (fm == 3) {
                int i = wert(d, basis, j, bits, be);
                int c = i < palette.length ? palette[i] : 0;
                r = (c >> 16) & 0xFF;
                g = (c >> 8) & 0xFF;
                b = c & 0xFF;
            } else if (fm == 5) {
                // CMYK nach Oracle Multimedia: R = 255 * (1 - K/255) * (1 - C/255) ...
                int max16 = (1 << bits) - 1;
                long kk = max16 - wert(d, basis, j + 3, bits, be);
                r = Inhalt.achtBit((int) ((max16 - wert(d, basis, j, bits, be)) * kk / max16), bits);
                g = Inhalt.achtBit((int) ((max16 - wert(d, basis, j + 1, bits, be)) * kk / max16), bits);
                b = Inhalt.achtBit((int) ((max16 - wert(d, basis, j + 2, bits, be)) * kk / max16), bits);
                if (alpha) {
                    a = Inhalt.achtBit(wert(d, basis, j + 4, bits, be), bits);
                }
            } else if (fm == 2) {
                r = Inhalt.achtBit(wert(d, basis, j, bits, be), bits);
                g = Inhalt.achtBit(wert(d, basis, j + 1, bits, be), bits);
                b = Inhalt.achtBit(wert(d, basis, j + 2, bits, be), bits);
                if (alpha) {
                    a = Inhalt.achtBit(wert(d, basis, j + 3, bits, be), bits);
                }
            } else {
                int v = wert(d, basis, j, bits, be);
                if (fm == 0) {
                    v = max - v;
                }
                r = Inhalt.achtBit(v, bits);
                g = r;
                b = r;
                if (alpha) {
                    a = Inhalt.achtBit(wert(d, basis, j + 1, bits, be), bits);
                }
            }
            rgba[4 * x] = (byte) r;
            rgba[4 * x + 1] = (byte) g;
            rgba[4 * x + 2] = (byte) b;
            rgba[4 * x + 3] = (byte) a;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/TiffDekoder: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/TiffLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, TiffBloecke, TiffVerzeichnis, Metadaten, TiffDekoder, Inhalt)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/TiffLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * TIFF 6.0 (klassisch, II und MM). STRUKTUR: Kette der Verzeichnisse (IFD)
 * = Seiten, Pflichtangaben der ersten Seite, Lage aller Streifen und Kacheln
 * innerhalb der Datei, EXIF-, GPS-Verzeichnis und XMP (Tag 700).
 * VOLL: Dekodieren aller Seiten mit TiffDekoder, Pixel-Pruefsumme der ersten.
 */
final class TiffLeser {

    private static final int MAX_SEITEN = 65535;

    private TiffLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser();
        if (k.q.bytes(0, 1)[0] == 'M') {
            l.bigEndian();
        } else {
            l.littleEndian();
        }
        l.setzen(4);
        long ifd = l.u32();
        TiffBloecke.datei(k);
        List<TiffVerzeichnis.Seite> seiten = new ArrayList<TiffVerzeichnis.Seite>();
        Set<Long> gesehen = new HashSet<Long>();
        while (ifd != 0) {
            if (ifd < 8 || ifd + 2 > k.n) {
                throw new Bildfehler(seiten.isEmpty() ? Meldung.STRUKTUR_FEHLER : Meldung.DATEN_UNVOLLSTAENDIG,
                        "Verzeichnis " + (seiten.size() + 1) + " bei Byte " + ifd + " liegt ausserhalb der Datei")
                    .bei(Math.min(ifd, k.n));
            }
            if (!gesehen.add(ifd)) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Verzeichniskette laeuft im Kreis (Byte " + ifd + ")")
                    .bei(ifd);
            }
            if (seiten.size() >= MAX_SEITEN) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "mehr als " + MAX_SEITEN + " Seiten");
            }
            TiffVerzeichnis.Seite s = verzeichnis(k, l, ifd, seiten.size() + 1);
            seiten.add(s);
            ifd = s.naechste;
        }
        if (seiten.isEmpty()) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein Verzeichnis (IFD)");
        }

        TiffVerzeichnis.Seite erste = seiten.get(0);
        long w = TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.BREITE, -1);
        long h = TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.HOEHE, -1);
        if (w < 0 || h < 0) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Pflichtangabe ImageWidth/ImageLength fehlt");
        }
        k.masse(w, h);
        k.einzelbilder(seiten.size());
        int kompr = (int) TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.KOMPRESSION, 1);
        k.kompression(TiffVerzeichnis.kompression(kompr, (int) TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.PRAEDIKTOR, 1)));
        k.inhalt(inhalt(l, erste));

        for (TiffVerzeichnis.Seite s : seiten) {
            datenPruefen(k, l, s);
        }

        TiffVerzeichnis.Eintrag exif = erste.tags.get(TiffVerzeichnis.EXIF);
        if (exif != null) {
            k.exif(true);
            long off = TiffVerzeichnis.wert(l, exif, 0);
            if (off < 8 || off + 2 > k.n) {
                k.befund(Meldung.METADATEN_FEHLER, "EXIF-Verzeichnis ausserhalb der Datei");
            }
        }
        TiffVerzeichnis.Eintrag gps = erste.tags.get(TiffVerzeichnis.GPS);
        if (gps != null) {
            long off = TiffVerzeichnis.wert(l, gps, 0);
            if (off < 8 || off + 2 > k.n) {
                k.befund(Meldung.METADATEN_FEHLER, "GPS-Verzeichnis ausserhalb der Datei");
            } else {
                l.setzen(off);
                k.gps(l.u16() > 0);
            }
        }
        TiffVerzeichnis.Eintrag xmp = erste.tags.get(TiffVerzeichnis.XMP);
        if (xmp != null) {
            k.xmp(true);
            long laenge = xmp.anzahl * TiffVerzeichnis.groesse(xmp.typ);
            if (xmp.pos + laenge > k.n || laenge > 16L * 1024 * 1024) {
                k.befund(Meldung.METADATEN_FEHLER, "XMP-Paket ausserhalb der Datei");
            } else {
                byte[] b = k.bytes(xmp.pos, (int) laenge);
                k.gps(Metadaten.gpsInXmp(b, 0, b.length));
            }
        }

        if (k.voll && k.dekodierbar()) {
            k.imDekoder = true;
            for (TiffVerzeichnis.Seite s : seiten) {
                // Pixel der gewuenschten Seite: fuer die Pruefsumme die erste, fuer
                // die Bildwerkstatt (ab 0.5.0) die mit page=n gewaehlte
                TiffDekoder.seite(k, l, s, s.nummer - 1 == k.seite() && k.pixelGewuenscht());
            }
            k.imDekoder = false;
        }
    }

    /** Liest ein Verzeichnis: Eintraege und Verweis auf das naechste. */
    private static TiffVerzeichnis.Seite verzeichnis(Bildkontext k, Leser l, long ifd, int nummer) throws IOException, Bildfehler {
        l.setzen(ifd);
        int anzahl = l.u16();
        if (ifd + 2 + 12L * anzahl + 4 > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                    "Verzeichnis " + nummer + " (" + anzahl + " Eintraege) endet hinter dem Dateiende").bei(ifd);
        }
        TiffVerzeichnis.Seite s = new TiffVerzeichnis.Seite(nummer);
        for (int i = 0; i < anzahl; i++) {
            long p = ifd + 2 + 12L * i;
            l.setzen(p);
            int tag = l.u16();
            int typ = l.u16();
            long n = l.u32();
            int g = TiffVerzeichnis.groesse(typ);
            long wertPos;
            if (g == 0) {
                continue;               // unbekannter Typ: Eintrag wird uebergangen (TIFF 6.0)
            }
            if (n * g <= 4) {
                wertPos = p + 8;
            } else {
                wertPos = l.u32();
                if (wertPos + n * g > k.n) {
                    if (tag == TiffVerzeichnis.STREIFEN || tag == TiffVerzeichnis.STREIFEN_BYTES || tag == TiffVerzeichnis.KACHELN || tag == TiffVerzeichnis.KACHEL_BYTES
                            || tag == TiffVerzeichnis.BITS || tag == TiffVerzeichnis.FARBTABELLE) {
                        throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                                "Werte von Tag " + tag + " (Seite " + nummer + ") liegen hinter dem Dateiende").bei(p);
                    }
                    k.befundBei(p, Meldung.METADATEN_FEHLER, "Werte von Tag " + tag + " (Seite " + nummer
                            + ") liegen hinter dem Dateiende");
                    continue;
                }
            }
            s.tags.put(tag, new TiffVerzeichnis.Eintrag(typ, n, wertPos));
        }
        l.setzen(ifd + 2 + 12L * anzahl);
        s.naechste = l.u32();
        return s;
    }






    private static String inhalt(Leser l, TiffVerzeichnis.Seite s) throws IOException {
        int spp = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KANAELE, 1);
        int bits = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.BITS, 1);
        int fm = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.FARBMODELL, spp >= 3 ? 2 : 1);
        boolean alpha = TiffVerzeichnis.alpha(l, s, spp, fm);
        if (fm == 0 || fm == 1) {
            return alpha ? Inhalt.grauAlpha(2 * bits) : Inhalt.grau(bits);
        }
        if (fm == 2 || fm == 6) {
            return alpha ? Inhalt.rgba(4 * bits) : Inhalt.rgb(3 * bits);
        }
        if (fm == 3) {
            TiffVerzeichnis.Eintrag t = s.tags.get(TiffVerzeichnis.FARBTABELLE);
            int anzahl = 1 << Math.min(bits, 16);
            int[] pal = null;
            if (t != null && t.anzahl >= 3L * anzahl && anzahl <= 256) {
                pal = new int[anzahl];
                for (int i = 0; i < anzahl; i++) {
                    int r = (int) TiffVerzeichnis.wert(l, t, i) >> 8;
                    int g = (int) TiffVerzeichnis.wert(l, t, anzahl + i) >> 8;
                    int b = (int) TiffVerzeichnis.wert(l, t, 2 * anzahl + i) >> 8;
                    pal[i] = (r << 16) | (g << 8) | b;
                }
            }
            return Inhalt.lut(bits, pal, anzahl, Inhalt.KEINE_TRANSPARENZ);
        }
        if (fm == 5) {
            return Inhalt.cmyk(spp * bits);
        }
        return null;
    }


    /** Streifen oder Kacheln einer Seite muessen in der Datei liegen. */
    private static void datenPruefen(Bildkontext k, Leser l, TiffVerzeichnis.Seite s) throws IOException, Bildfehler {
        boolean kacheln = s.tags.containsKey(TiffVerzeichnis.KACHELN);
        TiffVerzeichnis.Eintrag off = s.tags.get(kacheln ? TiffVerzeichnis.KACHELN : TiffVerzeichnis.STREIFEN);
        TiffVerzeichnis.Eintrag len = s.tags.get(kacheln ? TiffVerzeichnis.KACHEL_BYTES : TiffVerzeichnis.STREIFEN_BYTES);
        if (off == null) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + " ohne "
                    + (kacheln ? "TileOffsets" : "StripOffsets"));
        }
        long[] o = TiffVerzeichnis.werte(l, off);
        long[] n = len == null ? null : TiffVerzeichnis.werte(l, len);
        if (n == null && TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KOMPRESSION, 1) != 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + " ohne "
                    + (kacheln ? "TileByteCounts" : "StripByteCounts"));
        }
        if (n != null && n.length != o.length) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": " + o.length + " Verweise, "
                    + n.length + " Laengen");
        }
        for (int i = 0; i < o.length; i++) {
            long ende = o[i] + (n == null ? 0 : n[i]);
            if (o[i] > k.n || ende > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, (kacheln ? "Kachel " : "Streifen ") + (i + 1)
                        + " von Seite " + s.nummer + " endet hinter dem Dateiende (Byte " + ende + ")")
                    .bei(Math.min(o[i], k.n));
            }
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/TiffLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/WbmpLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/WbmpLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * WAP-Bitmap Typ 0: Mehrbyte-Zahlen fuer Typ, Breite, Hoehe; 1 Bit je Pixel,
 * 1 = weiss, Zeilen auf ganze Byte aufgefuellt. Dekoder in ORDX selbst.
 */
final class WbmpLeser {

    private WbmpLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser();
        long typ = mehrbyte(l);
        int kopf = l.u8();
        if (typ != 0 || (kopf & 0x9F) != 0) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "WBMP Typ " + typ + " mit Kopfangabe " + kopf);
        }
        long w = mehrbyte(l);
        long h = mehrbyte(l);
        int zeile = (int) ((w + 7) / 8);
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, l.pos(), 0, "Typ 0, " + w + " \u00d7 " + h + " Pixel (Mehrbyte-Zahlen)");
            k.block(0, "Bilddaten", l.pos(), (long) zeile * h, 0, h + " Zeilen zu " + zeile + " Byte, 1 Bit je Pixel");
        }
        k.masse(w, h);
        k.inhalt("1BITMONOCHROME");
        k.kompression("NONE");
        k.einzelbilder(1);
        long ende = l.pos() + (long) zeile * h;
        if (ende > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, (ende - k.n) + " Byte fehlen").bei(k.n);
        }
        k.restPruefen(ende);

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            int bw = (int) w;
            byte[] rgba = new byte[bw * 4];
            k.pixelBeginn();
            long p = l.pos();
            for (int y = 0; y < h; y++) {
                byte[] z = k.bytes(p, zeile);
                p += zeile;
                for (int x = 0; x < bw; x++) {
                    int v = ((z[x >> 3] >> (7 - (x & 7))) & 1) == 1 ? 255 : 0;
                    rgba[4 * x] = (byte) v;
                    rgba[4 * x + 1] = (byte) v;
                    rgba[4 * x + 2] = (byte) v;
                    rgba[4 * x + 3] = (byte) 255;
                }
                k.pixelZeile(rgba, rgba.length);
            }
            k.pixelEnde();
            k.imDekoder = false;
        }
    }

    private static long mehrbyte(Leser l) throws IOException {
        long v = 0;
        for (int i = 0; i < 5; i++) {
            int c = l.u8();
            v = (v << 7) | (c & 0x7F);
            if ((c & 0x80) == 0) {
                return v;
            }
        }
        return -1;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/WbmpLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/BildLeser  (nutzt Ergebnis, Format, Meldung, Optionen, Quelle, Senke, Bildkontext, JpegLeser, PngLeser, GifLeser, BmpLeser, WbmpLeser, TiffLeser, NetpbmLeser, TgaLeser, SunLeser, Bildfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/BildLeser" AS
package com.dan.ordx.bild;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.EOFException;
import java.io.IOException;

/**
 * Einstieg der Bildleser (Stufe 3b): liest ein erkanntes Bild je nach Format.
 *
 * STRUKTUR (Standard): Kopf, Masse, Inhalts- und Kompressionsformat,
 * Einzelbilder, EXIF/XMP/GPS, Blockfolge mit Laengen, Pruefsummen und
 * Endmarken. VOLL: zusaetzlich dekodieren, beim ersten Einzelbild eines
 * verlustfreien Formats mit Pixel-Pruefsumme.
 *
 * Bewusst if statt switch ueber das Format (README Regel 4).
 */
public final class BildLeser {

    private BildLeser() {
    }

    /**
     * Liest das Bild und traegt Eigenschaften und Befunde ins Ergebnis ein.
     * Lesefehler der Quelle (IOException ausser Dateiende) gehen an den Aufrufer.
     *
     * @param senke nimmt in VOLL die Pixel auf; null = keine Pixel-Pruefsumme
     */
    public static void lesen(Quelle q, Ergebnis e, Optionen o, Senke senke) throws IOException {
        Format f = e.format();
        Bildkontext k = new Bildkontext(q, e, o.tiefe() == Optionen.Tiefe.VOLL, senke);
        try {
            if (f == Format.JFIF) {
                JpegLeser.lesen(k);
            } else if (f == Format.PNGF) {
                PngLeser.lesen(k);
            } else if (f == Format.GIFF) {
                GifLeser.lesen(k);
            } else if (f == Format.BMPF) {
                BmpLeser.lesen(k);
            } else if (f == Format.WBMP) {
                WbmpLeser.lesen(k);
            } else if (f == Format.TIFF) {
                TiffLeser.lesen(k);
            } else if (f == Format.PBMF || f == Format.PGMF || f == Format.PPMF || f == Format.PNMF) {
                NetpbmLeser.lesen(k);
            } else if (f == Format.TGAF) {
                TgaLeser.lesen(k);
            } else if (f == Format.RASF) {
                SunLeser.lesen(k);
            }
        } catch (Bildfehler b) {
            k.pixelVerwerfen();
            e.befundBei(b.versatz(), b.meldung(), b.werte());
        } catch (EOFException x) {
            k.pixelVerwerfen();
            e.befundBei(k.n, k.kopfGelesen ? Meldung.DATEN_UNVOLLSTAENDIG : Meldung.KOPF_UNVOLLSTAENDIG,
                        x.getMessage());
        } catch (RuntimeException x) {
            k.pixelVerwerfen();
            if (!k.imDekoder) {
                throw x;
            }
            String m = x.getMessage();
            e.befund(Meldung.DEKODIERFEHLER, x.getClass().getSimpleName() + (m == null ? "" : ": " + m));
        } finally {
            k.abschliessen();
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/BildLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/db/BlobSenke  (nutzt Senke)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/db/BlobSenke" AS
package com.dan.ordx.db;

import com.dan.ordx.quelle.Senke;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BLOB;

/**
 * Schreibt die Pixel (Stufe 3b) oder Abtastwerte (Stufe 3c) in einen
 * temporaeren BLOB, den PL/SQL bereitstellt (ORDX_FORMAT). Die SHA-256
 * darueber rechnet DBMS_CRYPTO in ORDX_INTERN - in der OJVM ist SHA-256 in
 * Java zu langsam (Rauchtest Stufe 3a: 18 s fuer 3,5 MB); ein Bild mit
 * 1280 x 720 Pixeln hat 3,7 MB RGBA, ein Klang mit 20 s Stereo 3,5 MB.
 */
final class BlobSenke extends Senke {

    private static final int BLOCK = 256 * 1024;

    private final BLOB blob;
    private final byte[] puffer = new byte[BLOCK];
    private int gefuellt;
    private long pos = 1;

    BlobSenke(BLOB blob) {
        this.blob = blob;
    }

    public void schreiben(byte[] rgba, int off, int len) throws IOException {
        while (len > 0) {
            int n = Math.min(len, BLOCK - gefuellt);
            System.arraycopy(rgba, off, puffer, gefuellt, n);
            gefuellt += n;
            off += n;
            len -= n;
            if (gefuellt == BLOCK) {
                leeren();
            }
        }
    }

    private void leeren() throws IOException {
        if (gefuellt == 0) {
            return;
        }
        byte[] b = puffer;
        if (gefuellt < BLOCK) {
            b = new byte[gefuellt];
            System.arraycopy(puffer, 0, b, 0, gefuellt);
        }
        try {
            blob.setBytes(pos, b);
        } catch (SQLException e) {
            throw new IOException("BLOB schreiben ab Byte " + pos + ": " + e.getMessage(), e);
        }
        pos += gefuellt;
        gefuellt = 0;
    }

    public void verwerfen() throws IOException {
        gefuellt = 0;
        pos = 1;
        try {
            blob.truncate(0);
        } catch (SQLException e) {
            throw new IOException("BLOB leeren: " + e.getMessage(), e);
        }
    }

    /** Schreibt den Rest; die Pruefsumme rechnet PL/SQL (null). */
    public String sha256() throws IOException {
        leeren();
        return null;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/db/BlobSenke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/film/Filmbild  (nutzt QuellenStrom, Senke, Filmkontext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/film/Filmbild" AS
package com.dan.ordx.film;

import com.dan.ordx.quelle.QuellenStrom;
import com.dan.ordx.quelle.Senke;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.event.IIOReadWarningListener;
import javax.imageio.stream.ImageInputStream;
import javax.imageio.stream.MemoryCacheImageInputStream;

/**
 * Einzelbilder eines Films: JPEG ueber ImageIO dekodieren, unkomprimierte
 * Bilder (DIB aus AVI, raw aus QuickTime) als RGBA-Zeilen von oben in eine
 * Senke schreiben (Pixel-Pruefsumme wie bei Bildern, Stufe 3b) und als
 * BMP-Datei ausgeben (Einzelbild-Entnahme).
 */
final class Filmbild {

    /** Sammelt Warnungen von ImageIO (benannte Klasse statt anonymer, README Regel 4). */
    static final class Warnungen implements IIOReadWarningListener {
        final List<String> texte = new ArrayList<String>();

        public void warningOccurred(ImageReader quelle, String warnung) {
            if (texte.size() < 3) {
                texte.add(warnung);
            }
        }
    }

    private Filmbild() {
    }

    /** JPEG-Leser von ImageIO; null, wenn es keinen gibt. */
    static ImageReader jpegLeser() {
        ImageIO.setUseCache(false);
        Iterator<ImageReader> it = ImageIO.getImageReadersByFormatName("jpeg");
        return it.hasNext() ? it.next() : null;
    }

    /** Dekodiert ein JPEG-Einzelbild aus dem Ausschnitt [pos, pos + len) der Quelle. */
    static BufferedImage jpeg(ImageReader r, Filmkontext k, long pos, long len, Warnungen w) throws IOException {
        ImageInputStream in = new MemoryCacheImageInputStream(new QuellenStrom(k.q, pos, len));
        try {
            r.setInput(in, true, true);
            r.removeAllIIOReadWarningListeners();
            r.addIIOReadWarningListener(w);
            return r.read(0);
        } finally {
            in.close();
        }
    }

    /** Byte, die ein unkomprimiertes Einzelbild mindestens hat. */
    static long erwartet(Filmkontext k) {
        return (long) k.zeile * k.hoehe;
    }

    /** Farbe aus der DIB-Palette (BGRA je Eintrag) als 0xRRGGBB. */
    private static int palette(Filmkontext k, int i) {
        int p = 4 * i;
        if (k.palette == null || p + 3 > k.palette.length) {
            return 0;
        }
        return (k.palette[p + 2] & 0xFF) << 16 | (k.palette[p + 1] & 0xFF) << 8 | (k.palette[p] & 0xFF);
    }

    /** Zeile y (von oben) eines unkomprimierten Bilds als RGBA. */
    private static void zeile(Filmkontext k, byte[] d, int y, byte[] rgba) {
        int w = k.breite;
        if (k.bildDekoder == Filmkontext.RAW) {
            int o = y * k.zeile;
            for (int x = 0; x < w; x++) {
                rgba[4 * x] = d[o + 3 * x];
                rgba[4 * x + 1] = d[o + 3 * x + 1];
                rgba[4 * x + 2] = d[o + 3 * x + 2];
                rgba[4 * x + 3] = (byte) 255;
            }
            return;
        }
        int zeileImSpeicher = k.dibVonUnten ? k.hoehe - 1 - y : y;
        int o = zeileImSpeicher * k.zeile;
        for (int x = 0; x < w; x++) {
            int rgb;
            if (k.dibBits == 8) {
                rgb = palette(k, d[o + x] & 0xFF);
            } else {
                int bpp = k.dibBits / 8;
                int p = o + bpp * x;
                rgb = (d[p + 2] & 0xFF) << 16 | (d[p + 1] & 0xFF) << 8 | (d[p] & 0xFF);
            }
            rgba[4 * x] = (byte) (rgb >> 16);
            rgba[4 * x + 1] = (byte) (rgb >> 8);
            rgba[4 * x + 2] = (byte) rgb;
            rgba[4 * x + 3] = (byte) 255;
        }
    }

    /** Schreibt ein unkomprimiertes Bild als RGBA (Zeilen von oben) in die Senke; liefert die Byte. */
    static long rgba(Filmkontext k, byte[] d, Senke s) throws IOException {
        byte[] z = new byte[4 * k.breite];
        long summe = 0;
        for (int y = 0; y < k.hoehe; y++) {
            zeile(k, d, y, z);
            s.schreiben(z, 0, z.length);
            summe += z.length;
        }
        return summe;
    }

    /** Ein unkomprimiertes Einzelbild als BMP-Datei (24 Bit oder 8 Bit mit Palette, von unten). */
    static byte[] bmp(Filmkontext k, byte[] d) {
        boolean palette = k.bildDekoder == Filmkontext.DIB && k.dibBits == 8;
        int w = k.breite;
        int h = k.hoehe;
        int zeile = palette ? (w + 3) / 4 * 4 : (w * 3 + 3) / 4 * 4;
        int farben = palette ? k.palette.length / 4 : 0;
        int kopf = 14 + 40 + 4 * farben;
        ByteArrayOutputStream o = new ByteArrayOutputStream(kopf + zeile * h);
        o.write('B');
        o.write('M');
        le32(o, kopf + zeile * h);
        le32(o, 0);
        le32(o, kopf);
        le32(o, 40);
        le32(o, w);
        le32(o, h);
        le16(o, 1);
        le16(o, palette ? 8 : 24);
        le32(o, 0);
        le32(o, zeile * h);
        le32(o, k.aufloesung == null ? 0 : (int) Math.round(k.aufloesung / 0.0254));
        le32(o, k.aufloesung == null ? 0 : (int) Math.round(k.aufloesung / 0.0254));
        le32(o, farben);
        le32(o, 0);
        if (palette) {
            o.write(k.palette, 0, 4 * farben);
        }
        byte[] rgba = new byte[4 * w];
        byte[] aus = new byte[zeile];
        for (int yUnten = 0; yUnten < h; yUnten++) {
            int y = h - 1 - yUnten;
            if (palette) {
                int z = k.dibVonUnten ? yUnten : y;
                System.arraycopy(d, z * k.zeile, aus, 0, w);
            } else {
                zeile(k, d, y, rgba);
                for (int x = 0; x < w; x++) {
                    aus[3 * x] = rgba[4 * x + 2];
                    aus[3 * x + 1] = rgba[4 * x + 1];
                    aus[3 * x + 2] = rgba[4 * x];
                }
            }
            o.write(aus, 0, zeile);
        }
        return o.toByteArray();
    }

    private static void le16(ByteArrayOutputStream o, int v) {
        o.write(v & 0xFF);
        o.write((v >> 8) & 0xFF);
    }

    private static void le32(ByteArrayOutputStream o, int v) {
        le16(o, v);
        le16(o, v >>> 16);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/film/Filmbild: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/quelle/DigestSenke  (nutzt Senke)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/quelle/DigestSenke" AS
package com.dan.ordx.quelle;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

/** Pruefsumme in Java (ausserhalb der Datenbank, z. B. Prueflauf und ORD_Studio). */
public final class DigestSenke extends Senke {

    private MessageDigest md;

    public DigestSenke() throws IOException {
        verwerfen();
    }

    public void schreiben(byte[] b, int off, int len) {
        md.update(b, off, len);
    }

    public void verwerfen() throws IOException {
        try {
            md = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IOException("SHA-256 nicht verfuegbar", e);
        }
    }

    public String sha256() {
        StringBuilder sb = new StringBuilder(64);
        for (byte x : md.digest()) {
            sb.append(String.format(Locale.ROOT, "%02x", x & 0xFF));
        }
        return sb.toString();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/quelle/DigestSenke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/Ausgabebild
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/Ausgabebild" AS
package com.dan.ordx.schreiber;

/**
 * Ein Bild fertig zum Schreiben: Inhaltsart, Proben und gegebenenfalls die
 * Palette. Die Bildwerkstatt bestimmt das Inhaltsformat und reduziert die
 * Farben; die Schreiber setzen nur noch um, was hier steht.
 *
 * <pre>
 *   art    Proben je Pixel (je 1 Byte)        Inhaltsformat (ORDX-Kennung)
 *   MONO   1: 0 = schwarz, 1 = weiss          1BITMONOCHROME
 *   GRAU   1: Grauwert                        8BITGRAYSCALE
 *   GRAUA  2: Grauwert, Alpha                 16BITGRAYSCALEA
 *   RGB    3: R, G, B                         24BITRGB
 *   RGBA   4: R, G, B, A                      32BITRGBA
 *   LUT    1: Index in die Palette            {bits}BITLUT(RGB|GRAY)[T|A]
 * </pre>
 * Die Palette hat hoechstens 2^bits Eintraege (ARGB); transparent ist der
 * Index der transparenten Farbe (LUT mit T) oder -1.
 */
public final class Ausgabebild {

    public static final int MONO = 1;
    public static final int GRAU = 2;
    public static final int GRAUA = 3;
    public static final int RGB = 4;
    public static final int RGBA = 5;
    public static final int LUT = 6;

    public final int breite;
    public final int hoehe;
    public final int art;
    /** Bit je Index bei LUT (1, 2, 4, 8); sonst 8 (MONO: 1). */
    public final int bits;
    public final byte[] proben;
    public final int[] palette;
    public final int transparent;

    public Ausgabebild(int breite, int hoehe, int art, int bits, byte[] proben, int[] palette, int transparent) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.art = art;
        this.bits = bits;
        this.proben = proben;
        this.palette = palette;
        this.transparent = transparent;
    }

    /** Proben je Pixel. */
    public int kanaele() {
        if (art == GRAUA) {
            return 2;
        }
        if (art == RGB) {
            return 3;
        }
        return art == RGBA ? 4 : 1;
    }

    /** Hat die Palette Alphawerte unter 255 (LUT mit A oder T)? */
    public boolean paletteMitAlpha() {
        if (palette == null) {
            return false;
        }
        for (int c : palette) {
            if (c >>> 24 != 255) {
                return true;
            }
        }
        return false;
    }

    /** Sind alle Palettenfarben grau? */
    public boolean paletteGrau() {
        if (palette == null) {
            return false;
        }
        for (int c : palette) {
            int r = (c >> 16) & 0xFF;
            if (r != ((c >> 8) & 0xFF) || r != (c & 0xFF)) {
                return false;
            }
        }
        return true;
    }

    /** Farbe eines Pixels als ARGB, so wie ein Leser sie zurueckliefern soll. */
    public int argb(int i) {
        int k = kanaele();
        int p = i * k;
        if (art == MONO) {
            return proben[p] != 0 ? 0xFFFFFFFF : 0xFF000000;
        }
        if (art == GRAU) {
            int g = proben[p] & 0xFF;
            return 0xFF000000 | g << 16 | g << 8 | g;
        }
        if (art == GRAUA) {
            int g = proben[p] & 0xFF;
            return (proben[p + 1] & 0xFF) << 24 | g << 16 | g << 8 | g;
        }
        if (art == RGB) {
            return 0xFF000000 | (proben[p] & 0xFF) << 16 | (proben[p + 1] & 0xFF) << 8 | (proben[p + 2] & 0xFF);
        }
        if (art == RGBA) {
            return (proben[p + 3] & 0xFF) << 24 | (proben[p] & 0xFF) << 16 | (proben[p + 1] & 0xFF) << 8
                    | (proben[p + 2] & 0xFF);
        }
        int idx = proben[p] & 0xFF;
        return idx < palette.length ? palette[idx] : 0xFF000000;
    }

    /** Palette auf 2^bits Eintraege aufgefuellt (schwarz, deckend). */
    public int[] volle(int anzahlBits) {
        int n = 1 << anzahlBits;
        int[] v = new int[n];
        for (int i = 0; i < n; i++) {
            v[i] = palette != null && i < palette.length ? palette[i] : 0xFF000000;
        }
        return v;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/Ausgabebild: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Inhaltsziel  (nutzt Format, Meldung, Ausgabebild, Bearbeitungsfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Inhaltsziel" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.schreiber.Ausgabebild;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Inhaltsformat eines Ergebnisses: Art (MONO, GRAU, GRAUA, RGB, RGBA, LUT wie
 * im Ausgabebild), Bit je Index, Palette grau, Transparenz der Palette.
 *
 * Liest den Wert des Operators contentFormat (Schreibweisen von Oracle
 * Multimedia: monochrome, 8bitlutrgb, 8bitlut, 8bitlutgray, 8bitgray,
 * 8bitgreyscale, 24bitrgb, 24bitdrctrgb, 32bitrgba, 16bitgrayscalea, mit T
 * oder A; SCALE ohne Wirkung) und das Inhaltsformat aus der Analyse
 * (24BITRGB, 8BITLUTRGBT ...). Welche Formate welchen Inhalt aufnehmen, steht
 * in erlaubt(); ohne contentFormat waehlt vorgabe().
 */
final class Inhaltsziel {

    static final int KEINE = 0;
    static final int FARBE = 1;
    static final int ALPHA = 2;

    private static final Pattern ORACLE = Pattern.compile(
            "(\\d+)bit(lut|drct|bip|bil|bsq)?(rgb|grayscale|greyscale|gray|grey|monochrome)?(a|t)?");
    private static final Pattern ORDX = Pattern.compile(
            "(\\d+)BIT(LUT)?(RGB|GRAYSCALE|GRAY|CMYK|MONOCHROME)(A|T)?");

    final int art;
    final int bits;
    final boolean grau;
    final int transparenz;

    Inhaltsziel(int art, int bits, boolean grau, int transparenz) {
        this.art = art;
        this.bits = art == Ausgabebild.LUT ? bits : art == Ausgabebild.MONO ? 1 : 8;
        this.grau = art == Ausgabebild.LUT ? grau : art == Ausgabebild.MONO || art == Ausgabebild.GRAU
                || art == Ausgabebild.GRAUA;
        this.transparenz = art == Ausgabebild.LUT ? transparenz : KEINE;
    }

    static Inhaltsziel einfach(int art) {
        return new Inhaltsziel(art, 8, false, KEINE);
    }

    static Inhaltsziel lut(int bits, boolean grau, int transparenz) {
        return new Inhaltsziel(Ausgabebild.LUT, bits, grau, transparenz);
    }

    /** Kennung nach ORDX (wie contentFormat aus der Analyse). */
    String kennung() {
        if (art == Ausgabebild.MONO) {
            return "1BITMONOCHROME";
        }
        if (art == Ausgabebild.GRAU) {
            return "8BITGRAYSCALE";
        }
        if (art == Ausgabebild.GRAUA) {
            return "16BITGRAYSCALEA";
        }
        if (art == Ausgabebild.RGB) {
            return "24BITRGB";
        }
        if (art == Ausgabebild.RGBA) {
            return "32BITRGBA";
        }
        return bits + "BITLUT" + (grau ? "GRAY" : "RGB") + (transparenz == FARBE ? "T" : transparenz == ALPHA ? "A" : "");
    }

    /** Dasselbe ohne Transparenz (nach transparencyFillColor). */
    Inhaltsziel ohneAlpha() {
        if (art == Ausgabebild.RGBA) {
            return einfach(Ausgabebild.RGB);
        }
        if (art == Ausgabebild.GRAUA) {
            return einfach(Ausgabebild.GRAU);
        }
        return art == Ausgabebild.LUT ? lut(bits, grau, KEINE) : this;
    }

    boolean mitAlpha() {
        return art == Ausgabebild.GRAUA || art == Ausgabebild.RGBA || transparenz != KEINE;
    }

    public boolean equals(Object o) {
        if (!(o instanceof Inhaltsziel)) {
            return false;
        }
        Inhaltsziel z = (Inhaltsziel) o;
        return z.art == art && z.bits == bits && z.grau == grau && z.transparenz == transparenz;
    }

    public int hashCode() {
        return kennung().hashCode();
    }

    public String toString() {
        return kennung();
    }

    // ------------------------------------------------------------- lesen

    /** Wert des Operators contentFormat. */
    static Inhaltsziel ausBefehl(String wert) throws Bearbeitungsfehler {
        String v = wert.toLowerCase(Locale.ROOT);
        if (v.equals("monochrome")) {
            return einfach(Ausgabebild.MONO);
        }
        if (v.endsWith("scale") && !v.endsWith("grayscale") && !v.endsWith("greyscale")) {
            v = v.substring(0, v.length() - 5);
        }
        Matcher m = ORACLE.matcher(v);
        if (!m.matches()) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat", wert);
        }
        int n = Integer.parseInt(m.group(1));
        String ordnung = m.group(2);
        String farbe = m.group(3);
        String zusatz = m.group(4);
        if ("bip".equals(ordnung) || "bil".equals(ordnung) || "bsq".equals(ordnung)) {
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + wert
                    + ": die Pixelanordnung gibt es nur bei Raw Pixel (RPIX), das ORDX nicht schreibt");
        }
        boolean istGrau = farbe != null && (farbe.startsWith("gr"));
        if ("monochrome".equals(farbe)) {
            if (n != 1 || ordnung != null || zusatz != null) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat", wert);
            }
            return einfach(Ausgabebild.MONO);
        }
        if ("lut".equals(ordnung)) {
            if (n != 1 && n != 2 && n != 4 && n != 8) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat",
                        wert + " (Paletten mit 1, 2, 4 oder 8 Bit)");
            }
            int t = zusatz == null ? KEINE : zusatz.equals("t") ? FARBE : ALPHA;
            return lut(n, istGrau, t);
        }
        if (istGrau) {
            if (n == 1 && zusatz == null) {
                return einfach(Ausgabebild.MONO);
            }
            if (n == 8 && zusatz == null) {
                return einfach(Ausgabebild.GRAU);
            }
            if (n == 16 && zusatz != null) {
                return einfach(Ausgabebild.GRAUA);
            }
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + wert
                    + ": ORDX schreibt Graustufen mit 8 Bit, mit Alpha 16 Bit");
        }
        if (farbe == null && n != 24 && n != 32) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat", wert);
        }
        if (n == 24 && zusatz == null) {
            return einfach(Ausgabebild.RGB);
        }
        if (n == 32 && zusatz != null) {
            return einfach(Ausgabebild.RGBA);
        }
        if (n == 32 || n == 24) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat",
                    wert + " (32 Bit RGB nur mit A, 24 Bit ohne)");
        }
        throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + wert
                + ": ORDX schreibt Farbe mit 24 Bit, mit Alpha 32 Bit");
    }

    /** Inhaltsformat aus der Analyse; null, wenn unbekannt. */
    static Inhaltsziel ausKennung(String k) {
        if (k == null) {
            return null;
        }
        Matcher m = ORDX.matcher(k);
        if (!m.matches()) {
            return null;
        }
        int n = Integer.parseInt(m.group(1));
        boolean lut = m.group(2) != null;
        String farbe = m.group(3);
        String zusatz = m.group(4);
        if (farbe.equals("MONOCHROME")) {
            return einfach(Ausgabebild.MONO);
        }
        if (lut) {
            int b = n == 1 || n == 2 || n == 4 ? n : 8;
            int t = zusatz == null ? KEINE : zusatz.equals("T") ? FARBE : ALPHA;
            return lut(b, farbe.startsWith("GRAY"), t);
        }
        if (farbe.startsWith("GRAY")) {
            return einfach(zusatz != null ? Ausgabebild.GRAUA : Ausgabebild.GRAU);
        }
        if (farbe.equals("CMYK")) {
            return einfach(Ausgabebild.RGB);
        }
        return einfach(zusatz != null ? Ausgabebild.RGBA : Ausgabebild.RGB);
    }

    // ------------------------------------------------------ was wohin passt

    /** Nimmt das Dateiformat diesen Inhalt auf? */
    boolean erlaubt(Format f) {
        if (art == Ausgabebild.MONO) {
            return f == Format.PNGF || f == Format.GIFF || f == Format.BMPF || f == Format.WBMP || f == Format.TIFF
                    || f == Format.PBMF || f == Format.PNMF || f == Format.RASF;
        }
        if (art == Ausgabebild.GRAU) {
            return f == Format.JFIF || f == Format.PNGF || f == Format.TIFF || f == Format.PGMF || f == Format.PNMF
                    || f == Format.TGAF || f == Format.RASF;
        }
        if (art == Ausgabebild.GRAUA || art == Ausgabebild.RGBA) {
            return f == Format.PNGF || f == Format.TIFF || f == Format.TGAF;
        }
        if (art == Ausgabebild.RGB) {
            return f == Format.JFIF || f == Format.PNGF || f == Format.BMPF || f == Format.TIFF || f == Format.PPMF
                    || f == Format.PNMF || f == Format.TGAF || f == Format.RASF;
        }
        if (f == Format.PNGF) {
            return true;
        }
        if (f == Format.GIFF) {
            return transparenz != ALPHA;
        }
        if (transparenz != KEINE) {
            return false;
        }
        if (f == Format.BMPF) {
            return bits != 2;
        }
        if (f == Format.TIFF) {
            return true;
        }
        return (f == Format.TGAF || f == Format.RASF) && bits == 8;
    }

    /**
     * Ein ausdruecklich verlangtes Inhaltsformat, das das Ziel nicht kennt:
     * 8-Bit-Grau (auch ORD_IMAGE.grayscale) wird in GIF und BMP zur grauen
     * Palette, in PPM zu RGB mit grauen Pixeln, in WBMP und PBM zu
     * Schwarzweiss; sonst null (Fehler ORDX-0605).
     */
    Inhaltsziel ersatz(Format f) {
        if (art != Ausgabebild.GRAU) {
            return null;
        }
        if (f == Format.GIFF || f == Format.BMPF) {
            return lut(8, true, KEINE);
        }
        if (f == Format.PPMF) {
            return einfach(Ausgabebild.RGB);
        }
        if (f == Format.WBMP || f == Format.PBMF) {
            return einfach(Ausgabebild.MONO);
        }
        return null;
    }

    /**
     * Ohne contentFormat: das Inhaltsformat der Quelle, wenn das Ziel es
     * aufnimmt (wie bei Oracle), sonst das naechste, das es aufnimmt.
     *
     * @param quelle Inhaltsformat der Quelle oder null (dann aus dem Raster)
     */
    static Inhaltsziel vorgabe(Format f, Inhaltsziel quelle, boolean rasterGrau, boolean rasterAlpha) {
        Inhaltsziel b = quelle;
        if (b == null) {
            b = einfach(rasterGrau ? (rasterAlpha ? Ausgabebild.GRAUA : Ausgabebild.GRAU)
                    : (rasterAlpha ? Ausgabebild.RGBA : Ausgabebild.RGB));
        }
        if (b.erlaubt(f)) {
            return b;
        }
        boolean g = b.grau;
        boolean a = b.mitAlpha();
        if (f == Format.JFIF) {
            return einfach(g ? Ausgabebild.GRAU : Ausgabebild.RGB);
        }
        if (f == Format.GIFF) {
            if (b.art == Ausgabebild.LUT) {
                return lut(b.bits, g, FARBE);
            }
            return lut(8, g, a ? FARBE : KEINE);
        }
        if (f == Format.BMPF) {
            if (b.art == Ausgabebild.LUT) {
                return lut(b.bits == 2 ? 4 : b.bits, g, KEINE);
            }
            return g ? lut(8, true, KEINE) : einfach(Ausgabebild.RGB);
        }
        if (f == Format.WBMP || f == Format.PBMF) {
            return einfach(Ausgabebild.MONO);
        }
        if (f == Format.PGMF) {
            return einfach(Ausgabebild.GRAU);
        }
        if (f == Format.PPMF) {
            return einfach(Ausgabebild.RGB);
        }
        if (f == Format.PNMF) {
            return einfach(g ? Ausgabebild.GRAU : Ausgabebild.RGB);
        }
        if (f == Format.TIFF) {
            return einfach(g ? Ausgabebild.GRAUA : Ausgabebild.RGBA);
        }
        if (f == Format.TGAF) {
            if (b.art == Ausgabebild.MONO) {
                return einfach(Ausgabebild.GRAU);
            }
            if (b.art == Ausgabebild.LUT && !a) {
                return lut(8, g, KEINE);
            }
            return einfach(g ? Ausgabebild.GRAUA : Ausgabebild.RGBA);
        }
        if (f == Format.RASF) {
            if (b.art == Ausgabebild.LUT) {
                return lut(8, g, KEINE);
            }
            return einfach(g ? Ausgabebild.GRAU : Ausgabebild.RGB);
        }
        return einfach(Ausgabebild.RGBA);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Inhaltsziel: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Befehl  (nutzt Format, Meldung, Inhaltsziel, Bearbeitungsfehler, Art, Ausgabebild)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Befehl" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Ein Befehl der Process-Sprache von Oracle Multimedia (ORDImage.process,
 * processCopy), gelesen und geprueft (Plan Stufe 5, Entscheidungen 3 und 4).
 *
 * Schreibweise wie bei Oracle: Operatoren "name=wert", Gross- und
 * Kleinschreibung egal, getrennt durch Leerzeichen oder Komma; Werte mit
 * mehreren Zahlen durch Leerzeichen getrennt; Gleitkommazahlen wahlweise in
 * Anfuehrungszeichen ("2.0"). flip, mirror, nometadata und tiled stehen ohne
 * Wert. Gelesen wird streng: ein unbekannter Operator, ein falscher Wert, ein
 * doppelter Operator oder zwei Skalierungen sind Fehler (ORDX-0601 bis 0605).
 *
 * kanonisch() schreibt den Befehl in fester Reihenfolge mit den Namen von
 * Oracle und ORDX-Kennungen fuer Formate (so steht er in KA_ABLEITUNG).
 */
public final class Befehl {

    /** Operatoren in der Schreibweise von Oracle (Reihenfolge der kanonischen Form). */
    static final String[] NAMEN = {
        "fileFormat", "page", "cut", "scale", "xScale", "yScale", "fixedScale", "maxScale", "rotate", "mirror",
        "flip", "gamma", "contrast", "sharpen", "transparencyFillColor", "contentFormat", "quantize",
        "compressionFormat", "compressionQuality", "tiled", "scanlineOrder", "nometadata",
        "channelOrder", "pixelOrder", "inputChannels"
    };

    /** Operatoren ohne Wert. */
    private static final String[] OHNE_WERT = {"flip", "mirror", "nometadata", "tiled"};

    /** Benannte Farben (transparencyFillColor). */
    static final String[] FARBNAMEN = {
        "black", "blue", "cyan", "dark_gray", "gray", "green", "light_gray", "magenta", "orange", "pink", "red",
        "white", "yellow"
    };
    static final int[] FARBWERTE = {
        0x000000, 0x0000FF, 0x00FFFF, 0xA9A9A9, 0x808080, 0x00FF00, 0xD3D3D3, 0xFF00FF, 0xFF8000, 0xFFC0CB, 0xFF0000,
        0xFFFFFF, 0xFFFF00
    };

    /** Benannte Qualitaeten in Oracles Reihenfolge und ihre JPEG-Qualitaet bei ORDX. */
    static final String[] QUALITAETEN = {"MAXCOMPRATIO", "HIGHCOMP", "MEDCOMP", "LOWCOMP", "MAXINTEGRITY"};
    static final int[] QUALITAETSWERTE = {10, 30, 50, 75, 95};

    // ------------------------------------------------------------ Werte

    Format fileFormat;
    int page = -1;
    int[] cut;
    double scale;
    double xScale;
    double yScale;
    int[] fixedScale;
    int[] maxScale;
    boolean mitRotate;
    double rotate;
    boolean mirror;
    boolean flip;
    double[] gamma;
    /** contrast in Prozent (1 oder 3 Werte) ... */
    double[] contrastProzent;
    /** ... oder mit Grenzen (2 oder 6 Werte). */
    int[] contrastGrenzen;
    int sharpenKern = -1;
    double sharpenVerstaerkung;
    /** transparencyFillColor als 0xRRGGBB oder -1. */
    int fuellfarbe = -1;
    Inhaltsziel contentFormat;
    /** ERRORDIFFUSION, ORDEREDDITHER, THRESHOLD, MEDIANCUT oder null. */
    String quantize;
    int quantizeWert = -1;
    String compressionFormat;
    /** JPEG-Qualitaet 0 ... 100 oder -1; benannt in qualitaetName. */
    int qualitaet = -1;
    String qualitaetName;
    boolean tiled;
    /** NORMAL (von oben) oder INVERSE (von unten), nur BMPF; null = Vorgabe. */
    String scanlineOrder;
    boolean nometadata;

    private Befehl() {
    }

    // ---------------------------------------------------------- Abfragen

    /** Zielformat oder null (Format der Quelle). */
    public Format zielformat() {
        return fileFormat;
    }

    /** Seite (page) oder 0. */
    public int seite() {
        return page < 0 ? 0 : page;
    }

    /** Gibt es eine Skalierung? */
    boolean skaliert() {
        return scale > 0 || xScale > 0 || yScale > 0 || fixedScale != null || maxScale != null;
    }

    /** Abtasten statt Mitteln bei Qualitaet MAXCOMPRATIO oder HIGHCOMP (wie Oracle). */
    boolean grobeQualitaet() {
        return "MAXCOMPRATIO".equals(qualitaetName) || "HIGHCOMP".equals(qualitaetName);
    }

    /** JPEG-Qualitaet 0 ... 1 fuer ImageIO; ohne Angabe LOWCOMP (0.75). */
    float jpegQualitaet() {
        return (qualitaet < 0 ? 75 : qualitaet) / 100f;
    }

    // ------------------------------------------------------------- lesen

    /** Liest einen Befehl; null oder leer ist erlaubt (keine Operatoren). */
    public static Befehl lesen(String text) throws Bearbeitungsfehler {
        Befehl b = new Befehl();
        List<String> t = zerlegen(text == null ? "" : text);
        boolean[] gesehen = new boolean[NAMEN.length];
        int i = 0;
        while (i < t.size()) {
            String wort = t.get(i);
            if (wort.equals("=")) {
                throw new Bearbeitungsfehler(Meldung.BEFEHL_UNGUELTIG, "'=' ohne Operator davor");
            }
            int nr = nummer(wort);
            if (nr < 0) {
                throw new Bearbeitungsfehler(Meldung.OPERATOR_UNBEKANNT, wort);
            }
            String name = NAMEN[nr];
            if (gesehen[nr]) {
                throw new Bearbeitungsfehler(Meldung.BEFEHL_UNGUELTIG, name + " steht zweimal im Befehl");
            }
            gesehen[nr] = true;
            i++;
            List<String> werte = new ArrayList<String>();
            if (i < t.size() && t.get(i).equals("=")) {
                i++;
                while (i < t.size() && !t.get(i).equals("=")
                        && !(i + 1 < t.size() && t.get(i + 1).equals("="))
                        && !ohneWert(t.get(i))) {
                    werte.add(t.get(i));
                    i++;
                }
                if (werte.isEmpty()) {
                    throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "Wert fehlt");
                }
            } else if (!ohneWert(name)) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "Wert fehlt ('" + name + "=...')");
            }
            b.setzen(name, werte);
        }
        b.pruefen();
        return b;
    }

    /** Woerter, '=' und Texte in Anfuehrungszeichen; Leerzeichen und Komma trennen. */
    private static List<String> zerlegen(String s) throws Bearbeitungsfehler {
        List<String> t = new ArrayList<String>();
        int i = 0;
        while (i < s.length()) {
            char c = s.charAt(i);
            if (Character.isWhitespace(c) || c == ',') {
                i++;
            } else if (c == '=') {
                t.add("=");
                i++;
            } else if (c == '"') {
                int e = s.indexOf('"', i + 1);
                if (e < 0) {
                    throw new Bearbeitungsfehler(Meldung.BEFEHL_UNGUELTIG, "Anfuehrungszeichen ohne Ende");
                }
                t.add(s.substring(i + 1, e).trim());
                i = e + 1;
            } else {
                int e = i;
                while (e < s.length() && !Character.isWhitespace(s.charAt(e)) && s.charAt(e) != ','
                        && s.charAt(e) != '=' && s.charAt(e) != '"') {
                    e++;
                }
                t.add(s.substring(i, e));
                i = e;
            }
        }
        return t;
    }

    private static int nummer(String wort) {
        for (int i = 0; i < NAMEN.length; i++) {
            if (NAMEN[i].equalsIgnoreCase(wort)) {
                return i;
            }
        }
        return -1;
    }

    private static boolean ohneWert(String wort) {
        for (String o : OHNE_WERT) {
            if (o.equalsIgnoreCase(wort)) {
                return true;
            }
        }
        return false;
    }

    private void setzen(String name, List<String> w) throws Bearbeitungsfehler {
        if (ohneWert(name)) {
            if (!w.isEmpty()) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "steht ohne Wert");
            }
            if (name.equals("flip")) {
                flip = true;
            } else if (name.equals("mirror")) {
                mirror = true;
            } else if (name.equals("nometadata")) {
                nometadata = true;
            } else {
                tiled = true;
            }
            return;
        }
        if (name.equals("fileFormat")) {
            anzahl(name, w, 1);
            fileFormat = format(w.get(0));
        } else if (name.equals("page")) {
            anzahl(name, w, 1);
            page = ganz(name, w.get(0), 0, 65534);
        } else if (name.equals("cut")) {
            anzahl(name, w, 4);
            cut = new int[] {ganz(name, w.get(0), 0, Integer.MAX_VALUE), ganz(name, w.get(1), 0, Integer.MAX_VALUE),
                ganz(name, w.get(2), 1, Integer.MAX_VALUE), ganz(name, w.get(3), 1, Integer.MAX_VALUE)};
        } else if (name.equals("scale")) {
            anzahl(name, w, 1);
            scale = positiv(name, w.get(0));
        } else if (name.equals("xScale")) {
            anzahl(name, w, 1);
            xScale = positiv(name, w.get(0));
        } else if (name.equals("yScale")) {
            anzahl(name, w, 1);
            yScale = positiv(name, w.get(0));
        } else if (name.equals("fixedScale")) {
            anzahl(name, w, 2);
            fixedScale = new int[] {ganz(name, w.get(0), 1, 65535), ganz(name, w.get(1), 1, 65535)};
        } else if (name.equals("maxScale")) {
            anzahl(name, w, 2);
            maxScale = new int[] {ganz(name, w.get(0), 1, 65535), ganz(name, w.get(1), 1, 65535)};
        } else if (name.equals("rotate")) {
            anzahl(name, w, 1);
            rotate = zahl(name, w.get(0));
            mitRotate = true;
        } else if (name.equals("gamma")) {
            if (w.size() != 1 && w.size() != 3) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, "1 oder 3 Werte erwartet, " + w.size()
                        + " gefunden");
            }
            gamma = new double[w.size()];
            for (int i = 0; i < w.size(); i++) {
                gamma[i] = positiv(name, w.get(i));
            }
        } else if (name.equals("contrast")) {
            contrast(w);
        } else if (name.equals("sharpen")) {
            anzahl(name, w, 2);
            sharpenKern = ganz(name, w.get(0), 0, 2);
            sharpenVerstaerkung = positiv(name, w.get(1));
        } else if (name.equals("transparencyFillColor")) {
            fuellfarbe(w);
        } else if (name.equals("contentFormat")) {
            anzahl(name, w, 1);
            contentFormat = Inhaltsziel.ausBefehl(w.get(0));
        } else if (name.equals("quantize")) {
            quantize(w);
        } else if (name.equals("compressionFormat")) {
            anzahl(name, w, 1);
            compressionFormat = kompression(w.get(0));
        } else if (name.equals("compressionQuality")) {
            anzahl(name, w, 1);
            qualitaet(w.get(0));
        } else if (name.equals("scanlineOrder")) {
            anzahl(name, w, 1);
            String v = w.get(0).toUpperCase(Locale.ROOT);
            if (!v.equals("NORMAL") && !v.equals("INVERSE")) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, w.get(0) + " (normal oder inverse)");
            }
            scanlineOrder = v;
        } else {
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, name
                    + " gibt es nur bei Raw Pixel (RPIX), das ORDX nicht liest und nicht schreibt");
        }
    }

    private void contrast(List<String> w) throws Bearbeitungsfehler {
        int n = w.size();
        if (n == 1 || n == 3) {
            contrastProzent = new double[n];
            for (int i = 0; i < n; i++) {
                double p = zahl("contrast", w.get(i));
                if (p <= 0 || p > 100) {
                    throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contrast", w.get(i) + " (Prozent ueber 0 bis 100)");
                }
                contrastProzent[i] = p;
            }
        } else if (n == 2 || n == 6) {
            contrastGrenzen = new int[n];
            for (int i = 0; i < n; i++) {
                contrastGrenzen[i] = ganz("contrast", w.get(i), 0, 255);
            }
            for (int i = 0; i < n; i += 2) {
                if (contrastGrenzen[i] >= contrastGrenzen[i + 1]) {
                    throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contrast", "untere Grenze "
                            + contrastGrenzen[i] + " nicht kleiner als obere " + contrastGrenzen[i + 1]);
                }
            }
        } else {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contrast",
                    "1 oder 3 Prozentwerte oder 2 oder 6 Grenzen erwartet, " + n + " gefunden");
        }
    }

    private void fuellfarbe(List<String> w) throws Bearbeitungsfehler {
        if (w.size() == 1) {
            for (int i = 0; i < FARBNAMEN.length; i++) {
                if (FARBNAMEN[i].equalsIgnoreCase(w.get(0))) {
                    fuellfarbe = FARBWERTE[i];
                    return;
                }
            }
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "transparencyFillColor", w.get(0));
        }
        anzahl("transparencyFillColor", w, 3);
        fuellfarbe = ganz("transparencyFillColor", w.get(0), 0, 255) << 16
                | ganz("transparencyFillColor", w.get(1), 0, 255) << 8 | ganz("transparencyFillColor", w.get(2), 0, 255);
    }

    private void quantize(List<String> w) throws Bearbeitungsfehler {
        String q = w.get(0).toUpperCase(Locale.ROOT);
        if (q.equals("ERRORDIFFUSION") || q.equals("ORDEREDDITHER")) {
            anzahl("quantize", w, 1);
        } else if (q.equals("THRESHOLD")) {
            anzahl("quantize", w, 2);
            quantizeWert = ganz("quantize", w.get(1), 0, 256);
        } else if (q.equals("MEDIANCUT")) {
            if (w.size() > 2) {
                anzahl("quantize", w, 2);
            }
            quantizeWert = w.size() == 2 ? ganz("quantize", w.get(1), 1, 1000000) : 1;
        } else {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "quantize",
                    w.get(0) + " (errordiffusion, ordereddither, threshold n, mediancut [n])");
        }
        quantize = q;
    }

    private void qualitaet(String v) throws Bearbeitungsfehler {
        String u = v.toUpperCase(Locale.ROOT);
        for (int i = 0; i < QUALITAETEN.length; i++) {
            if (QUALITAETEN[i].equals(u)) {
                qualitaetName = u;
                qualitaet = QUALITAETSWERTE[i];
                return;
            }
        }
        qualitaet = ganz("compressionQuality", v, 0, 100);
    }

    /** Dateiformat: Kennung nach Oracle (JFIF, PNGF ...) oder ueblicher Name (JPEG, PNG ...). */
    static Format format(String v) throws Bearbeitungsfehler {
        String u = v.toUpperCase(Locale.ROOT);
        String[] fremd = {"CALS", "FPIX", "PCXF", "PICT", "RPIX"};
        for (String f : fremd) {
            if (f.equals(u)) {
                throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "fileFormat=" + u
                        + " (ORDX schreibt BMPF, GIFF, JFIF, PBMF, PGMF, PNGF, PNMF, PPMF, RASF, TGAF, TIFF, WBMP)");
            }
        }
        String[][] namen = {
            {"JPEG", "JFIF"}, {"JPG", "JFIF"}, {"PNG", "PNGF"}, {"GIF", "GIFF"}, {"BMP", "BMPF"}, {"TIF", "TIFF"},
            {"PBM", "PBMF"}, {"PGM", "PGMF"}, {"PPM", "PPMF"}, {"PNM", "PNMF"}, {"TGA", "TGAF"}, {"RAS", "RASF"},
            {"SUN", "RASF"}
        };
        for (String[] n : namen) {
            if (n[0].equals(u)) {
                u = n[1];
            }
        }
        for (Format f : Format.values()) {
            if (f.art() == com.dan.ordx.Art.BILD && f.name().equals(u)) {
                return f;
            }
        }
        throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "fileFormat", v);
    }

    private static String kompression(String v) throws Bearbeitungsfehler {
        String u = v.toUpperCase(Locale.ROOT);
        String[] alle = {"NONE", "JPEG", "JPEG-PROGRESSIVE", "DEFLATE", "DEFLATE-ADAM7", "GIFLZW",
            "GIFLZW-INTERLACED", "BMPRLE", "SUNRLE", "TARGARLE", "LZW", "LZWHDIFF", "PACKBITS", "ASCII", "RAW"};
        for (String k : alle) {
            if (k.equals(u)) {
                return u;
            }
        }
        if (u.equals("FAX3") || u.equals("FAX4") || u.equals("HUFFMAN3")) {
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "compressionFormat=" + u
                    + " (CCITT schreibt ORDX nicht)");
        }
        throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "compressionFormat", v);
    }

    private static void anzahl(String name, List<String> w, int n) throws Bearbeitungsfehler {
        if (w.size() != n) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, n + (n == 1 ? " Wert" : " Werte")
                    + " erwartet, " + w.size() + " gefunden");
        }
    }

    private static int ganz(String name, String v, int min, int max) throws Bearbeitungsfehler {
        if (!v.matches("[+-]?\\d{1,10}")) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (ganze Zahl erwartet)");
        }
        long z = Long.parseLong(v);
        if (z < min || z > max) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (erlaubt " + min + " bis "
                    + (max == Integer.MAX_VALUE ? "..." : String.valueOf(max)) + ")");
        }
        return (int) z;
    }

    private static double zahl(String name, String v) throws Bearbeitungsfehler {
        if (!v.matches("[+-]?(\\d{1,9}(\\.\\d{0,9})?|\\.\\d{1,9})")) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (Zahl erwartet)");
        }
        return Double.parseDouble(v);
    }

    private static double positiv(String name, String v) throws Bearbeitungsfehler {
        double d = zahl(name, v);
        if (d <= 0) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, name, v + " (muss groesser als 0 sein)");
        }
        return d;
    }

    /** Pruefungen, die nicht vom Bild abhaengen. */
    private void pruefen() throws Bearbeitungsfehler {
        int skalierungen = (scale > 0 ? 1 : 0) + (xScale > 0 || yScale > 0 ? 1 : 0) + (fixedScale != null ? 1 : 0)
                + (maxScale != null ? 1 : 0);
        if (skalierungen > 1) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "nur eine Skalierung (scale, xScale/yScale, fixedScale oder maxScale)");
        }
        if (quantize != null && quantize.equals("THRESHOLD") && contentFormat != null
                && contentFormat.art != com.dan.ordx.schreiber.Ausgabebild.MONO) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "quantize=threshold gilt nur fuer contentFormat=monochrome");
        }
    }

    // ---------------------------------------------------- kanonische Form

    /** Der Befehl in fester Reihenfolge, Namen wie bei Oracle, Formate als ORDX-Kennung. */
    public String kanonisch() {
        StringBuilder sb = new StringBuilder();
        if (fileFormat != null) {
            teil(sb, "fileFormat=" + fileFormat.name());
        }
        if (page >= 0) {
            teil(sb, "page=" + page);
        }
        if (cut != null) {
            teil(sb, "cut=" + cut[0] + " " + cut[1] + " " + cut[2] + " " + cut[3]);
        }
        if (scale > 0) {
            teil(sb, "scale=" + text(scale));
        }
        if (xScale > 0) {
            teil(sb, "xScale=" + text(xScale));
        }
        if (yScale > 0) {
            teil(sb, "yScale=" + text(yScale));
        }
        if (fixedScale != null) {
            teil(sb, "fixedScale=" + fixedScale[0] + " " + fixedScale[1]);
        }
~');
  teil(q'~        if (maxScale != null) {
            teil(sb, "maxScale=" + maxScale[0] + " " + maxScale[1]);
        }
        if (mitRotate) {
            teil(sb, "rotate=" + text(rotate));
        }
        if (mirror) {
            teil(sb, "mirror");
        }
        if (flip) {
            teil(sb, "flip");
        }
        if (gamma != null) {
            teil(sb, "gamma=" + texte(gamma));
        }
        if (contrastProzent != null) {
            teil(sb, "contrast=" + texte(contrastProzent));
        }
        if (contrastGrenzen != null) {
            StringBuilder c = new StringBuilder("contrast=");
            for (int i = 0; i < contrastGrenzen.length; i++) {
                c.append(i == 0 ? "" : " ").append(contrastGrenzen[i]);
            }
            teil(sb, c.toString());
        }
        if (sharpenKern >= 0) {
            teil(sb, "sharpen=" + sharpenKern + " " + text(sharpenVerstaerkung));
        }
        if (fuellfarbe >= 0) {
            teil(sb, "transparencyFillColor=" + ((fuellfarbe >> 16) & 0xFF) + " " + ((fuellfarbe >> 8) & 0xFF) + " "
                    + (fuellfarbe & 0xFF));
        }
        if (contentFormat != null) {
            teil(sb, "contentFormat=" + contentFormat.kennung());
        }
        if (quantize != null) {
            teil(sb, "quantize=" + quantize + (quantize.equals("THRESHOLD") || quantize.equals("MEDIANCUT")
                    ? " " + quantizeWert : ""));
        }
        if (compressionFormat != null) {
            teil(sb, "compressionFormat=" + compressionFormat);
        }
        if (qualitaet >= 0) {
            teil(sb, "compressionQuality=" + (qualitaetName != null ? qualitaetName : String.valueOf(qualitaet)));
        }
        if (tiled) {
            teil(sb, "tiled");
        }
        if (scanlineOrder != null) {
            teil(sb, "scanlineOrder=" + scanlineOrder);
        }
        if (nometadata) {
            teil(sb, "nometadata");
        }
        return sb.toString();
    }

    private static void teil(StringBuilder sb, String s) {
        if (sb.length() > 0) {
            sb.append(' ');
        }
        sb.append(s);
    }

    /** Zahl ohne Exponent und ohne Nullen am Ende (1.5, 2, 0.25). */
    static String text(double d) {
        BigDecimal b = new BigDecimal(Double.toString(d)).stripTrailingZeros();
        return b.scale() < 0 ? b.setScale(0).toPlainString() : b.toPlainString();
    }

    private static String texte(double[] d) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < d.length; i++) {
            sb.append(i == 0 ? "" : " ").append(text(d[i]));
        }
        return sb.toString();
    }

    public String toString() {
        return kanonisch();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Befehl: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Farbreduktion  (nutzt Ausgabebild, Rasterbild, Inhaltsziel, Befehl)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Farbreduktion" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.schreiber.Ausgabebild;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

/**
 * Bringt ein Rasterbild in das gewaehlte Inhaltsformat (Plan Stufe 5,
 * Entscheidung 8): Grau nach Rec. 601 mit ganzen Zahlen, Schwarzweiss und
 * Paletten mit eigenen, deterministischen Verfahren.
 *
 * Paletten: Hat das Bild hoechstens so viele Farben, wie die Palette fasst,
 * werden sie genau uebernommen (Reihenfolge des ersten Auftretens). Sonst
 * baut Median-Cut die Palette, und quantize bestimmt die Zuordnung:
 * ERRORDIFFUSION (Floyd-Steinberg, Vorgabe), ORDEREDDITHER (Bayer 8 x 8),
 * MEDIANCUT [n] (naechste Farbe ohne Streuung, Palette aus jedem n-ten Pixel).
 * Schwarzweiss: ERRORDIFFUSION, ORDEREDDITHER oder THRESHOLD n (weiss ab n).
 * Wo quantize nicht passt, wirkt es nicht (wie bei Oracle).
 */
final class Farbreduktion {

    /** Bayer-Matrix 8 x 8 (Werte 0 ... 63). */
    private static final int[] BAYER = {
        0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26,
        12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22,
        3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25,
        15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21
    };

    private Farbreduktion() {
    }

    /** Grauwert nach Rec. 601: (299 R + 587 G + 114 B) / 1000, gerundet. */
    static int grau(int p) {
        return (299 * ((p >> 16) & 0xFF) + 587 * ((p >> 8) & 0xFF) + 114 * (p & 0xFF) + 500) / 1000;
    }

    static Ausgabebild umwandeln(Rasterbild r, Inhaltsziel z, Befehl b) {
        int w = r.breite;
        int h = r.hoehe;
        int n = w * h;
        int[] q = r.argb;
        String verfahren = b.quantize == null ? "ERRORDIFFUSION" : b.quantize;
        if (z.art == Ausgabebild.MONO) {
            int[] g = new int[n];
            for (int i = 0; i < n; i++) {
                g[i] = grau(q[i]);
            }
            return new Ausgabebild(w, h, Ausgabebild.MONO, 1, schwarzweiss(g, w, h, verfahren, b.quantizeWert), null, -1);
        }
        if (z.art == Ausgabebild.GRAU || z.art == Ausgabebild.GRAUA) {
            int k = z.art == Ausgabebild.GRAU ? 1 : 2;
            byte[] p = new byte[n * k];
            for (int i = 0; i < n; i++) {
                p[i * k] = (byte) grau(q[i]);
                if (k == 2) {
                    p[i * k + 1] = (byte) (q[i] >>> 24);
                }
            }
            return new Ausgabebild(w, h, z.art, 8, p, null, -1);
        }
        if (z.art == Ausgabebild.RGB || z.art == Ausgabebild.RGBA) {
            int k = z.art == Ausgabebild.RGB ? 3 : 4;
            byte[] p = new byte[n * k];
            for (int i = 0; i < n; i++) {
                int c = q[i];
                p[i * k] = (byte) (c >> 16);
                p[i * k + 1] = (byte) (c >> 8);
                p[i * k + 2] = (byte) c;
                if (k == 4) {
                    p[i * k + 3] = (byte) (c >>> 24);
                }
            }
            return new Ausgabebild(w, h, z.art, 8, p, null, -1);
        }
        return palette(r, z, verfahren, b.quantizeWert);
    }

    // --------------------------------------------------------- Schwarzweiss

    /** Proben 0 (schwarz) oder 1 (weiss). */
    static byte[] schwarzweiss(int[] g, int w, int h, String verfahren, int wert) {
        byte[] p = new byte[w * h];
        if (verfahren.equals("THRESHOLD")) {
            for (int i = 0; i < p.length; i++) {
                p[i] = (byte) (g[i] >= wert ? 1 : 0);
            }
        } else if (verfahren.equals("ORDEREDDITHER")) {
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    int schwelle = BAYER[(y & 7) * 8 + (x & 7)] * 4 + 2;
                    p[y * w + x] = (byte) (g[y * w + x] > schwelle ? 1 : 0);
                }
            }
        } else {
            int[] f = new int[2 * (w + 2)];
            for (int y = 0; y < h; y++) {
                int a = (y & 1) * (w + 2);
                int nz = ((y + 1) & 1) * (w + 2);
                Arrays.fill(f, nz, nz + w + 2, 0);
                for (int x = 0; x < w; x++) {
                    int v = g[y * w + x] + (f[a + x + 1] >> 4);
                    int ziel = v >= 128 ? 255 : 0;
                    p[y * w + x] = (byte) (ziel == 255 ? 1 : 0);
                    int e = v - ziel;
                    f[a + x + 2] += 7 * e;
                    f[nz + x] += 3 * e;
                    f[nz + x + 1] += 5 * e;
                    f[nz + x + 2] += e;
                }
            }
        }
        return p;
    }

    // ------------------------------------------------------------ Paletten

    private static Ausgabebild palette(Rasterbild r, Inhaltsziel z, String verfahren, int wert) {
        int w = r.breite;
        int h = r.hoehe;
        int n = w * h;
        int platz = 1 << z.bits;
        // Farben, wie sie in die Palette sollen: ohne Alpha deckend, mit T transparent = 0
        int[] f = new int[n];
        boolean transparente = false;
        for (int i = 0; i < n; i++) {
            int c = r.argb[i];
            if (z.grau) {
                int g = grau(c);
                c = (c & 0xFF000000) | g << 16 | g << 8 | g;
            }
            if (z.transparenz == Inhaltsziel.KEINE) {
                c |= 0xFF000000;
            } else if (z.transparenz == Inhaltsziel.FARBE) {
                if (c >>> 24 < 128) {
                    c = 0;
                    transparente = true;
                } else {
                    c |= 0xFF000000;
                }
            }
            f[i] = c;
        }
        int frei = transparente ? platz - 1 : platz;
        int[] genau = genaue(f, frei, z.transparenz == Inhaltsziel.FARBE);
        byte[] p = new byte[n];
        int[] pal;
        if (genau != null) {
            Map<Integer, Integer> index = new HashMap<Integer, Integer>();
            for (int i = 0; i < genau.length; i++) {
                index.put(genau[i], i);
            }
            int t = genau.length;
            for (int i = 0; i < n; i++) {
                Integer k = index.get(f[i]);
                p[i] = (byte) (k == null ? t : k);
            }
            pal = transparente ? Arrays.copyOf(genau, genau.length + 1) : genau;
        } else {
            boolean mitAlpha = z.transparenz == Inhaltsziel.ALPHA;
            int[] basis;
            if (z.grau) {
                basis = graustufen(frei);
            } else {
                int rate = verfahren.equals("MEDIANCUT") && wert > 0 ? wert : 1;
                basis = medianCut(f, rate, frei, mitAlpha);
            }
            Palettensuche s = new Palettensuche(basis, mitAlpha);
            int t = basis.length;
            if (verfahren.equals("ORDEREDDITHER")) {
                geordnet(f, w, h, s, basis.length, p, t);
            } else if (verfahren.equals("MEDIANCUT")) {
                for (int i = 0; i < n; i++) {
                    p[i] = (byte) (f[i] == 0 && transparente ? t : s.naechste(f[i]));
                }
            } else {
                streuen(f, w, h, s, basis, mitAlpha, transparente, p, t);
            }
            pal = transparente ? Arrays.copyOf(basis, basis.length + 1) : basis;
        }
        return new Ausgabebild(w, h, Ausgabebild.LUT, z.bits, p, pal, transparente ? pal.length - 1 : -1);
    }

    /** Die Farben des Bildes, wenn es hoechstens platz sind (ohne die transparente); sonst null. */
    private static int[] genaue(int[] f, int platz, boolean ohneTransparente) {
        Map<Integer, Integer> gesehen = new HashMap<Integer, Integer>();
        int[] liste = new int[platz];
        int anzahl = 0;
        for (int c : f) {
            if (ohneTransparente && c == 0) {
                continue;
            }
            if (!gesehen.containsKey(c)) {
                if (anzahl == platz) {
                    return null;
                }
                gesehen.put(c, anzahl);
                liste[anzahl++] = c;
            }
        }
        return Arrays.copyOf(liste, Math.max(1, anzahl));
    }

    /** Gleichmaessig verteilte Graustufen. */
    private static int[] graustufen(int anzahl) {
        int n = Math.max(2, anzahl);
        int[] g = new int[n];
        for (int i = 0; i < n; i++) {
            int v = (i * 255 * 2 + (n - 1)) / (2 * (n - 1));
            g[i] = 0xFF000000 | v << 16 | v << 8 | v;
        }
        return g;
    }

    /**
     * Median-Cut: Kasten mit der groessten Spannweite (in einem Kanal) am
     * gewichteten Median teilen, bis es so viele Kaesten wie Farben gibt;
     * jede Farbe ist das gewichtete Mittel ihres Kastens. Ganzzahlig und
     * mit fester Sortierung, also ueberall gleich.
     */
    static int[] medianCut(int[] f, int rate, int anzahl, boolean mitAlpha) {
        int m = 0;
        int[] probe = new int[(f.length + rate - 1) / rate];
        for (int i = 0; i < f.length; i += rate) {
            if (mitAlpha || f[i] != 0) {
                probe[m++] = f[i];
            }
        }
        probe = Arrays.copyOf(probe, m);
        Arrays.sort(probe);
        int[] farbe = new int[m];
        int[] zahl = new int[m];
        int u = 0;
        for (int i = 0; i < m; i++) {
            if (u > 0 && farbe[u - 1] == probe[i]) {
                zahl[u - 1]++;
            } else {
                farbe[u] = probe[i];
                zahl[u] = 1;
                u++;
            }
        }
        if (u == 0) {
            return new int[] {0xFF000000};
        }
        Map<Integer, Integer> anzahlJeFarbe = new HashMap<Integer, Integer>();
        for (int i = 0; i < u; i++) {
            anzahlJeFarbe.put(farbe[i], zahl[i]);
        }
        int kanaele = mitAlpha ? 4 : 3;
        int[] von = new int[anzahl];
        int[] bis = new int[anzahl];
        int[] spanne = new int[anzahl];
        int[] achse = new int[anzahl];
        int kaesten = 1;
        von[0] = 0;
        bis[0] = u;
        vermessen(farbe, 0, u, kanaele, spanne, achse, 0);
        long[] schluessel = new long[u];
        while (kaesten < anzahl) {
            int best = -1;
            for (int k = 0; k < kaesten; k++) {
                if (bis[k] - von[k] >= 2 && spanne[k] > 0 && (best < 0 || spanne[k] > spanne[best])) {
                    best = k;
                }
            }
            if (best < 0) {
                break;
            }
            int bestKanal = achse[best];
            int a = von[best];
            int e = bis[best];
            for (int i = a; i < e; i++) {
                schluessel[i] = ((long) kanal(farbe[i], bestKanal) << 32) | (farbe[i] & 0xFFFFFFFFL);
            }
            Arrays.sort(schluessel, a, e);
            long summe = 0;
            for (int i = a; i < e; i++) {
                farbe[i] = (int) schluessel[i];
                zahl[i] = anzahlJeFarbe.get(farbe[i]);
                summe += zahl[i];
            }
            long lauf = 0;
            int teil = a + 1;
            for (int i = a; i < e - 1; i++) {
                lauf += zahl[i];
                teil = i + 1;
                if (2 * lauf >= summe) {
                    break;
                }
            }
            von[kaesten] = teil;
            bis[kaesten] = e;
            bis[best] = teil;
            vermessen(farbe, a, teil, kanaele, spanne, achse, best);
            vermessen(farbe, teil, e, kanaele, spanne, achse, kaesten);
            kaesten++;
        }
        int[] pal = new int[kaesten];
        for (int k = 0; k < kaesten; k++) {
            long s = 0;
            long[] t = new long[4];
            for (int i = von[k]; i < bis[k]; i++) {
                s += zahl[i];
                for (int c = 0; c < 4; c++) {
                    t[c] += (long) zahl[i] * kanal(farbe[i], c);
                }
            }
            int al = mitAlpha ? (int) ((t[3] + s / 2) / s) : 255;
            pal[k] = al << 24 | (int) ((t[0] + s / 2) / s) << 16 | (int) ((t[1] + s / 2) / s) << 8
                    | (int) ((t[2] + s / 2) / s);
        }
        return pal;
    }

    /** Groesste Spannweite eines Kastens und ihr Kanal (bei Gleichstand der erste). */
    private static void vermessen(int[] farbe, int a, int e, int kanaele, int[] spanne, int[] achse, int k) {
        int best = -1;
        int bestKanal = 0;
        for (int c = 0; c < kanaele; c++) {
            int lo = 255;
            int hi = 0;
            for (int i = a; i < e; i++) {
                int v = kanal(farbe[i], c);
                if (v < lo) {
                    lo = v;
                }
                if (v > hi) {
                    hi = v;
                }
            }
            if (hi - lo > best) {
                best = hi - lo;
                bestKanal = c;
            }
        }
        spanne[k] = Math.max(0, best);
        achse[k] = bestKanal;
    }

    /** Kanal 0 = Rot, 1 = Gruen, 2 = Blau, 3 = Alpha. */
    static int kanal(int c, int k) {
        return k == 3 ? c >>> 24 : (c >> (16 - 8 * k)) & 0xFF;
    }

    /** Floyd-Steinberg; Fehler in 1/16, zwei Zeilen Puffer je Kanal. */
    private static void streuen(int[] f, int w, int h, Palettensuche s, int[] pal, boolean mitAlpha,
                                boolean transparente, byte[] p, int t) {
        int k = mitAlpha ? 4 : 3;
        int breite = (w + 2) * k;
        int[] fe = new int[2 * breite];
        int[] v = new int[4];
        for (int y = 0; y < h; y++) {
            int a = (y & 1) * breite;
            int nz = ((y + 1) & 1) * breite;
            Arrays.fill(fe, nz, nz + breite, 0);
            for (int x = 0; x < w; x++) {
                int c = f[y * w + x];
                if (transparente && c == 0) {
                    p[y * w + x] = (byte) t;
                    continue;
                }
                for (int i = 0; i < k; i++) {
                    v[i] = Math.max(0, Math.min(255, kanal(c, i) + (fe[a + (x + 1) * k + i] >> 4)));
                }
                int gesucht = (mitAlpha ? v[3] : 255) << 24 | v[0] << 16 | v[1] << 8 | v[2];
                int idx = s.naechste(gesucht);
                p[y * w + x] = (byte) idx;
                int g = pal[idx];
                for (int i = 0; i < k; i++) {
                    int e = v[i] - kanal(g, i);
                    fe[a + (x + 2) * k + i] += 7 * e;
                    fe[nz + x * k + i] += 3 * e;
                    fe[nz + (x + 1) * k + i] += 5 * e;
                    fe[nz + (x + 2) * k + i] += e;
                }
            }
        }
    }

    /** Geordnete Streuung: Bayer-Schwelle als Versatz je Kanal, dann naechste Farbe. */
    private static void geordnet(int[] f, int w, int h, Palettensuche s, int anzahl, byte[] p, int t) {
        int spanne = anzahl >= 128 ? 32 : anzahl >= 16 ? 64 : 128;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int c = f[y * w + x];
                if (c == 0 && s.mitTransparenz(t)) {
                    p[y * w + x] = (byte) t;
                    continue;
                }
                int d = (BAYER[(y & 7) * 8 + (x & 7)] * 2 - 63) * spanne / 128;
                int r = Math.max(0, Math.min(255, ((c >> 16) & 0xFF) + d));
                int g = Math.max(0, Math.min(255, ((c >> 8) & 0xFF) + d));
                int b = Math.max(0, Math.min(255, (c & 0xFF) + d));
                p[y * w + x] = (byte) s.naechste((c & 0xFF000000) | r << 16 | g << 8 | b);
            }
        }
    }

    /**
     * Naechste Palettenfarbe (kleinster quadratischer Abstand, bei Gleichstand
     * die zuerst gefundene). Die Palette ist nach Gruen sortiert; gesucht wird
     * von der passenden Stelle nach beiden Seiten, bis der Abstand im Gruen
     * allein groesser ist als der beste.
     */
    static final class Palettensuche {
        private final int[] gruen;
        private final int[] farbe;
        private final int[] index;
        private final boolean mitAlpha;
        private final int laenge;

        Palettensuche(int[] pal, boolean mitAlpha) {
            this.mitAlpha = mitAlpha;
            this.laenge = pal.length;
            long[] s = new long[pal.length];
            for (int i = 0; i < pal.length; i++) {
                s[i] = ((long) ((pal[i] >> 8) & 0xFF) << 40) | ((long) i << 32) | (pal[i] & 0xFFFFFFFFL);
            }
            Arrays.sort(s);
            gruen = new int[pal.length];
            farbe = new int[pal.length];
            index = new int[pal.length];
            for (int i = 0; i < s.length; i++) {
                gruen[i] = (int) (s[i] >>> 40);
                index[i] = (int) ((s[i] >>> 32) & 0xFF);
                farbe[i] = (int) s[i];
            }
        }

        /** Gibt es einen Index fuer die transparente Farbe (hinter der Palette)? */
        boolean mitTransparenz(int t) {
            return t >= laenge;
        }

        int naechste(int c) {
            int g = (c >> 8) & 0xFF;
            int lo = 0;
            int hi = gruen.length;
            while (lo < hi) {
                int m = (lo + hi) >>> 1;
                if (gruen[m] < g) {
                    lo = m + 1;
                } else {
                    hi = m;
                }
            }
            int best = -1;
            long bestD = Long.MAX_VALUE;
            int i = lo;
            int j = lo - 1;
            while (i < gruen.length || j >= 0) {
                if (i < gruen.length) {
                    long dg = gruen[i] - g;
                    if (dg * dg > bestD) {
                        i = gruen.length;
                    } else {
                        long d = abstand(farbe[i], c);
                        if (d < bestD || d == bestD && index[i] < best) {
                            bestD = d;
                            best = index[i];
                        }
                        i++;
                    }
                }
                if (j >= 0) {
                    long dg = g - gruen[j];
                    if (dg * dg > bestD) {
                        j = -1;
                    } else {
                        long d = abstand(farbe[j], c);
                        if (d < bestD || d == bestD && index[j] < best) {
                            bestD = d;
                            best = index[j];
                        }
                        j--;
                    }
                }
            }
            return best;
        }

        private long abstand(int a, int b) {
            long dr = ((a >> 16) & 0xFF) - ((b >> 16) & 0xFF);
            long dg = ((a >> 8) & 0xFF) - ((b >> 8) & 0xFF);
            long db = (a & 0xFF) - (b & 0xFF);
            long d = dr * dr + dg * dg + db * db;
            if (mitAlpha) {
                long da = (a >>> 24) - (b >>> 24);
                d += da * da;
            }
            return d;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Farbreduktion: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Bildoperationen  (nutzt Meldung, Bearbeitungsfehler, Rasterbild, Befehl, Farbreduktion)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Bildoperationen" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Meldung;

/**
 * Die Bildoperationen der Werkstatt (Plan Stufe 5, Entscheidungen 2 und 5):
 * Ausschnitt, Skalierung, Drehung, Spiegeln, Gamma, Kontrast, Schaerfen und
 * Fuellfarbe fuer Transparenz. Eigener Code ohne Graphics2D: Ganzzahlen,
 * Grundrechenarten und StrictMath geben in der OJVM (Java 8) und ausserhalb
 * (Java 21) dieselben Pixel (Inventar 5a: gleiche Pruefwerte).
 *
 * Farben werden mit Alpha gewichtet gemittelt (vormultipliziert), damit
 * transparente Pixel keine Farbsaeume hinterlassen.
 */
final class Bildoperationen {

    private Bildoperationen() {
    }

    static void grenze(long w, long h, String was) throws Bearbeitungsfehler {
        if (w * h > Rasterbild.MAX_PIXEL) {
            throw new Bearbeitungsfehler(Meldung.ZU_GROSS, was + " ergaebe " + w + " x " + h + " Pixel (hoechstens "
                    + Rasterbild.MAX_PIXEL + ")");
        }
    }

    // ---------------------------------------------------------------- cut

    static Rasterbild ausschnitt(Rasterbild r, int x0, int y0, int w, int h) throws Bearbeitungsfehler {
        if ((long) x0 + w > r.breite || (long) y0 + h > r.hoehe) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "cut", x0 + " " + y0 + " " + w + " " + h
                    + " (das Fenster liegt nicht im Bild mit " + r.breite + " x " + r.hoehe + " Pixeln)");
        }
        int[] z = new int[w * h];
        for (int y = 0; y < h; y++) {
            System.arraycopy(r.argb, (y0 + y) * r.breite + x0, z, y * w, w);
        }
        return r.mit(w, h, z);
    }

    // ---------------------------------------------------------- Skalierung

    /** Groesse nach scale, xScale/yScale, fixedScale oder maxScale; mindestens 1 x 1. */
    static int[] zielgroesse(Befehl b, int w, int h) {
        long zw = w;
        long zh = h;
        if (b.scale > 0) {
            zw = runde(w * b.scale);
            zh = runde(h * b.scale);
        } else if (b.xScale > 0 || b.yScale > 0) {
            zw = b.xScale > 0 ? runde(w * b.xScale) : w;
            zh = b.yScale > 0 ? runde(h * b.yScale) : h;
        } else if (b.fixedScale != null) {
            zw = b.fixedScale[0];
            zh = b.fixedScale[1];
        } else if (b.maxScale != null) {
            long mw = b.maxScale[0];
            long mh = b.maxScale[1];
            // Seitenverhaeltnis bleibt; eine Seite erreicht ihre Grenze
            if (w * mh >= h * mw) {
                zw = mw;
                zh = (h * mw * 2 + w) / (2L * w);
            } else {
                zh = mh;
                zw = (w * mh * 2 + h) / (2L * h);
            }
        }
        return new int[] {(int) Math.max(1, Math.min(Integer.MAX_VALUE, zw)),
            (int) Math.max(1, Math.min(Integer.MAX_VALUE, zh))};
    }

    private static long runde(double d) {
        return (long) Math.floor(d + 0.5);
    }

    /**
     * Skaliert nach der Regel von Oracle: Abtasten (naechster Pixel) bei der
     * Qualitaet MAXCOMPRATIO oder HIGHCOMP und beim Vergroessern in beiden
     * Richtungen (bei xScale/yScale nur nach der Qualitaet), sonst Mitteln
     * ueber die ueberdeckte Flaeche.
     */
    static Rasterbild skalieren(Rasterbild r, Befehl b) throws Bearbeitungsfehler {
        int[] g = zielgroesse(b, r.breite, r.hoehe);
        int zw = g[0];
        int zh = g[1];
        if (zw == r.breite && zh == r.hoehe) {
            return r;
        }
        grenze(zw, zh, "die Skalierung");
        boolean abtasten = b.grobeQualitaet();
        if (!abtasten && b.xScale <= 0 && b.yScale <= 0) {
            abtasten = zw >= r.breite && zh >= r.hoehe;
        }
        return r.mit(zw, zh, abtasten ? abtasten(r, zw, zh) : mitteln(r, zw, zh));
    }

    static int[] abtasten(Rasterbild r, int zw, int zh) {
        int w = r.breite;
        int h = r.hoehe;
        int[] sx = new int[zw];
        for (int x = 0; x < zw; x++) {
            sx[x] = (int) (((2L * x + 1) * w) / (2L * zw));
        }
        int[] z = new int[zw * zh];
        for (int y = 0; y < zh; y++) {
            int sy = (int) (((2L * y + 1) * h) / (2L * zh));
            zeileAbtasten(r.argb, sy * w, sx, z, y * zw);
        }
        return z;
    }

    private static void zeileAbtasten(int[] q, int basis, int[] sx, int[] z, int ziel) {
        for (int x = 0; x < sx.length; x++) {
            z[ziel + x] = q[basis + sx[x]];
        }
    }

    /**
     * Flaechenmittel: Zielpixel x deckt [x*w, (x+1)*w) in Einheiten von 1/zw
     * Quellpixel ab; jeder Quellpixel zaehlt mit der ueberdeckten Flaeche.
     * Erst die Spalten (je Quellzeile), dann die Zeilen - beides mit ganzen
     * Zahlen, vormultipliziert mit Alpha.
     */
    static int[] mitteln(Rasterbild r, int zw, int zh) {
        int w = r.breite;
        int h = r.hoehe;
        // Gewichte je Zielspalte: erste Quellspalte, Anzahl, Gewichte (Summe = w)
        int[][] sp = gewichte(w, zw);
        int[][] ze = gewichte(h, zh);
        // vormultipliziert, je Kanal ein long-Feld fuer eine Zwischenzeile
        long[] zwischenA = new long[zw * h];
        long[] zwischenR = new long[zw * h];
        long[] zwischenG = new long[zw * h];
        long[] zwischenB = new long[zw * h];
        for (int y = 0; y < h; y++) {
            spalten(r.argb, y * w, sp, zw, zwischenA, zwischenR, zwischenG, zwischenB, y * zw);
        }
        int[] z = new int[zw * zh];
        long nenner = (long) w * h;
        for (int y = 0; y < zh; y++) {
            zeilen(ze[y], zw, zwischenA, zwischenR, zwischenG, zwischenB, nenner, z, y * zw);
        }
        return z;
    }

    /** Je Zielposition: [erste Quellposition, Gewichte...]; Gewichte summieren sich zu n. */
    static int[][] gewichte(int n, int zn) {
        int[][] g = new int[zn][];
        for (int i = 0; i < zn; i++) {
            long a = (long) i * n;
            long e = a + n;
            int erste = (int) (a / zn);
            int letzte = (int) ((e - 1) / zn);
            int[] t = new int[letzte - erste + 2];
            t[0] = erste;
            for (int s = erste; s <= letzte; s++) {
                long von = Math.max(a, (long) s * zn);
                long bis = Math.min(e, (long) (s + 1) * zn);
                t[s - erste + 1] = (int) (bis - von);
            }
            g[i] = t;
        }
        return g;
    }

    private static void spalten(int[] q, int basis, int[][] sp, int zw, long[] za, long[] zr, long[] zg, long[] zb,
                                int ziel) {
        for (int x = 0; x < zw; x++) {
            int[] t = sp[x];
            long a = 0;
            long rr = 0;
            long gg = 0;
            long bb = 0;
            for (int i = 1; i < t.length; i++) {
                int p = q[basis + t[0] + i - 1];
                long f = t[i];
                long al = (p >>> 24) * f;
                a += al;
                rr += al * ((p >> 16) & 0xFF);
                gg += al * ((p >> 8) & 0xFF);
                bb += al * (p & 0xFF);
            }
            za[ziel + x] = a;
            zr[ziel + x] = rr;
            zg[ziel + x] = gg;
            zb[ziel + x] = bb;
        }
    }

    private static void zeilen(int[] t, int zw, long[] za, long[] zr, long[] zg, long[] zb, long nenner, int[] z,
                               int ziel) {
        for (int x = 0; x < zw; x++) {
            long a = 0;
            long rr = 0;
            long gg = 0;
            long bb = 0;
            for (int i = 1; i < t.length; i++) {
                int k = (t[0] + i - 1) * zw + x;
                long f = t[i];
                a += za[k] * f;
                rr += zr[k] * f;
                gg += zg[k] * f;
                bb += zb[k] * f;
            }
            int al = (int) ((a + nenner / 2) / nenner);
            int r = a == 0 ? 0 : (int) ((rr + a / 2) / a);
            int g = a == 0 ? 0 : (int) ((gg + a / 2) / a);
            int b = a == 0 ? 0 : (int) ((bb + a / 2) / a);
            z[ziel + x] = al << 24 | r << 16 | g << 8 | b;
        }
    }

    // ------------------------------------------------------------ Drehung

    /**
     * Dreht um den Winkel (positiv im Uhrzeigersinn). 90, 180 und 270 Grad
     * kopieren die Pixel um; andere Winkel rechnen bilinear mit Festkomma
     * (16 Bit Nachkomma, Sinus und Kosinus aus StrictMath). Das Ergebnis
     * umschliesst das gedrehte Bild; was frei bleibt, ist schwarz (wie Oracle).
     */
    static Rasterbild drehen(Rasterbild r, double winkel) throws Bearbeitungsfehler {
        double a = winkel % 360.0;
        if (a < 0) {
            a += 360.0;
        }
        int w = r.breite;
        int h = r.hoehe;
        if (a == 0) {
            return r;
        }
        if (a == 90 || a == 270) {
            int[] z = new int[w * h];
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    int zx = a == 90 ? h - 1 - y : y;
                    int zy = a == 90 ? x : w - 1 - x;
                    z[zy * h + zx] = r.argb[y * w + x];
                }
            }
            return r.mit(h, w, z);
        }
        if (a == 180) {
            int n = w * h;
            int[] z = new int[n];
            for (int i = 0; i < n; i++) {
                z[i] = r.argb[n - 1 - i];
            }
            return r.mit(w, h, z);
        }
        double bogen = StrictMath.toRadians(a);
        long cos = Math.round(StrictMath.cos(bogen) * 65536.0);
        long sin = Math.round(StrictMath.sin(bogen) * 65536.0);
        // Groesse aus den gedrehten Ecken (Festkomma, aufgerundet)
        long zw2 = Math.abs(w * cos) + Math.abs(h * sin);
        long zh2 = Math.abs(w * sin) + Math.abs(h * cos);
        int zw = (int) Math.max(1, (zw2 + 65535 - 64) >> 16);
        int zh = (int) Math.max(1, (zh2 + 65535 - 64) >> 16);
        grenze(zw, zh, "die Drehung");
        int[] z = new int[zw * zh];
        for (int y = 0; y < zh; y++) {
            zeileDrehen(r.argb, w, h, z, y, zw, zh, cos, sin);
        }
        return r.mit(zw, zh, z);
    }

    /**
     * Eine Zielzeile: Zielpixel (x, y) kommt von der Quellstelle
     * cos*dx + sin*dy, -sin*dx + cos*dy um die Mitte (in halben Pixeln).
     */
    private static void zeileDrehen(int[] q, int w, int h, int[] z, int y, int zw, int zh, long cos, long sin) {
        long dy = 2L * y + 1 - zh;
        for (int x = 0; x < zw; x++) {
            long dx = 2L * x + 1 - zw;
            // Quellkoordinate in 1/65536 Pixel, Pixelmitte bei ganzen Zahlen
            long sx = (cos * dx + sin * dy + (long) (w - 1) * 65536) >> 1;
            long sy = (-sin * dx + cos * dy + (long) (h - 1) * 65536) >> 1;
            int ix = (int) (sx >> 16);
            int iy = (int) (sy >> 16);
            if (ix < -1 || iy < -1 || ix >= w || iy >= h) {
                z[y * zw + x] = 0xFF000000;
                continue;
            }
            int fx = (int) ((sx & 0xFFFF) >> 8);
            int fy = (int) ((sy & 0xFFFF) >> 8);
            int p00 = pixel(q, w, h, ix, iy);
            int p10 = pixel(q, w, h, ix + 1, iy);
            int p01 = pixel(q, w, h, ix, iy + 1);
            int p11 = pixel(q, w, h, ix + 1, iy + 1);
            z[y * zw + x] = bilinear(p00, p10, p01, p11, fx, fy);
        }
    }

    /** Pixel oder Schwarz ausserhalb des Bildes. */
    private static int pixel(int[] q, int w, int h, int x, int y) {
        return x < 0 || y < 0 || x >= w || y >= h ? 0xFF000000 : q[y * w + x];
    }

    /** Bilinear mit Gewichten 0 ... 256, vormultipliziert mit Alpha. */
    static int bilinear(int p00, int p10, int p01, int p11, int fx, int fy) {
        int w00 = (256 - fx) * (256 - fy);
        int w10 = fx * (256 - fy);
        int w01 = (256 - fx) * fy;
        int w11 = fx * fy;
        long a00 = (long) (p00 >>> 24) * w00;
        long a10 = (long) (p10 >>> 24) * w10;
        long a01 = (long) (p01 >>> 24) * w01;
        long a11 = (long) (p11 >>> 24) * w11;
        long a = a00 + a10 + a01 + a11;
        if (a == 0) {
            return 0;
        }
        int al = (int) ((a + 32768) >> 16);
        int v = al << 24;
        for (int s = 16; s >= 0; s -= 8) {
            long c = a00 * ((p00 >> s) & 0xFF) + a10 * ((p10 >> s) & 0xFF) + a01 * ((p01 >> s) & 0xFF)
                    + a11 * ((p11 >> s) & 0xFF);
            v |= (int) ((c + a / 2) / a) << s;
        }
        return v;
    }

    // --------------------------------------------------- Spiegeln, Kippen

    /** mirror: Spalten von links nach rechts vertauscht. */
    static Rasterbild spiegeln(Rasterbild r) {
        int w = r.breite;
        int[] z = new int[r.argb.length];
        for (int y = 0; y < r.hoehe; y++) {
            int b = y * w;
            for (int x = 0; x < w; x++) {
                z[b + x] = r.argb[b + w - 1 - x];
            }
        }
        return r.mit(w, r.hoehe, z);
    }

    /** flip: Zeilen von oben nach unten vertauscht. */
    static Rasterbild kippen(Rasterbild r) {
        int w = r.breite;
        int h = r.hoehe;
        int[] z = new int[r.argb.length];
        for (int y = 0; y < h; y++) {
            System.arraycopy(r.argb, (h - 1 - y) * w, z, y * w, w);
        }
        return r.mit(w, h, z);
    }

    // ------------------------------------------------- Tonwerte (Tabellen)

    /** gamma = g [g g]: aus = 255 * (ein/255)^(1/g); g ueber 1 hellt auf. */
    static Rasterbild gamma(Rasterbild r, double[] g) {
        int[][] t = new int[3][256];
        for (int k = 0; k < 3; k++) {
            double gk = g[g.length == 3 ? k : 0];
            for (int v = 0; v < 256; v++) {
                t[k][v] = (int) Math.floor(255.0 * StrictMath.pow(v / 255.0, 1.0 / gk) + 0.5);
            }
        }
        return tabellen(r, t);
    }

    /**
     * contrast: Prozent (der mittlere Teil des Eingabebereichs wird auf 0 ...
     * 255 gestreckt, der Rest wird schwarz bzw. weiss) oder Grenzen (unten,
     * oben) je Kanal.
     */
    static Rasterbild kontrast(Rasterbild r, double[] prozent, int[] grenzen) {
        int[][] t = new int[3][256];
        for (int k = 0; k < 3; k++) {
            double unten;
            double oben;
            if (prozent != null) {
                double p = prozent[prozent.length == 3 ? k : 0];
                unten = 127.5 - 127.5 * p / 100.0;
                oben = 127.5 + 127.5 * p / 100.0;
            } else {
                int i = grenzen.length == 6 ? 2 * k : 0;
                unten = grenzen[i];
                oben = grenzen[i + 1];
            }
            for (int v = 0; v < 256; v++) {
                double x = (v - unten) * 255.0 / (oben - unten);
                t[k][v] = (int) Math.max(0, Math.min(255, Math.floor(x + 0.5)));
            }
        }
        return tabellen(r, t);
    }

    private static Rasterbild tabellen(Rasterbild r, int[][] t) {
        int[] z = new int[r.argb.length];
        for (int i = 0; i < z.length; i++) {
            int p = r.argb[i];
            z[i] = (p & 0xFF000000) | t[0][(p >> 16) & 0xFF] << 16 | t[1][(p >> 8) & 0xFF] << 8 | t[2][p & 0xFF];
        }
        return r.mit(r.breite, r.hoehe, z);
    }

    // ------------------------------------------------------------ Schaerfen

    /**
     * sharpen = kern verstaerkung: aus = c + verstaerkung * d mit
     * 0 (Mittelwert) d = c - Mittel der 3x3-Umgebung,
     * 1 (Laplace) d = (4c - Summe der 4 Nachbarn) / 2,
     * 2 (erweitert) d = (8c - Summe der 8 Nachbarn) / 2.
     * Am Rand zaehlt der naechste Pixel im Bild; Alpha bleibt.
     */
    static Rasterbild schaerfen(Rasterbild r, int kern, double verstaerkung) {
        int w = r.breite;
        int h = r.hoehe;
        int[] z = new int[r.argb.length];
        long g = Math.round(verstaerkung * 1024.0);
        for (int y = 0; y < h; y++) {
            zeileSchaerfen(r.argb, w, h, y, kern, g, z);
        }
        return r.mit(w, h, z);
    }

    private static void zeileSchaerfen(int[] q, int w, int h, int y, int kern, long g, int[] z) {
        int yo = Math.max(0, y - 1);
        int yu = Math.min(h - 1, y + 1);
        for (int x = 0; x < w; x++) {
            int xl = Math.max(0, x - 1);
            int xr = Math.min(w - 1, x + 1);
            int c = q[y * w + x];
            int v = c & 0xFF000000;
            for (int s = 16; s >= 0; s -= 8) {
                int m = (c >> s) & 0xFF;
                int n4 = ((q[yo * w + x] >> s) & 0xFF) + ((q[yu * w + x] >> s) & 0xFF)
                        + ((q[y * w + xl] >> s) & 0xFF) + ((q[y * w + xr] >> s) & 0xFF);
                long d18;   // Detail in 1/18
                if (kern == 1) {
                    d18 = 9L * (4 * m - n4);
                } else {
                    int ecken = ((q[yo * w + xl] >> s) & 0xFF) + ((q[yo * w + xr] >> s) & 0xFF)
                            + ((q[yu * w + xl] >> s) & 0xFF) + ((q[yu * w + xr] >> s) & 0xFF);
                    int n8 = n4 + ecken;
                    d18 = kern == 0 ? 2L * (8 * m - n8) : 9L * (8 * m - n8);
                }
                long neu = (long) m * 18 * 1024 + d18 * g;
                long e = Math.floorDiv(neu + 9 * 1024, 18 * 1024);
                v |= (int) Math.max(0, Math.min(255, e)) << s;
            }
            z[y * w + x] = v;
        }
    }

    // ---------------------------------------------------------------- Grau

    /** Grau nach Rec. 601 (wie Farbreduktion.grau), Alpha bleibt. */
    static Rasterbild grau(Rasterbild r) {
        int[] z = new int[r.argb.length];
        for (int i = 0; i < z.length; i++) {
            int p = r.argb[i];
            int g = Farbreduktion.grau(p);
            z[i] = (p & 0xFF000000) | g << 16 | g << 8 | g;
        }
        return r.mit(r.breite, r.hoehe, z);
    }

    // --------------------------------------------------------- Fuellfarbe

    /** transparencyFillColor: transparente Bereiche auf die Farbe legen; das Ergebnis ist deckend. */
    static Rasterbild fuellen(Rasterbild r, int farbe) {
        int[] z = new int[r.argb.length];
        int fr = (farbe >> 16) & 0xFF;
        int fg = (farbe >> 8) & 0xFF;
        int fb = farbe & 0xFF;
        for (int i = 0; i < z.length; i++) {
            int p = r.argb[i];
            int a = p >>> 24;
            int rr = (((p >> 16) & 0xFF) * a + fr * (255 - a) + 127) / 255;
            int gg = (((p >> 8) & 0xFF) * a + fg * (255 - a) + 127) / 255;
            int bb = ((p & 0xFF) * a + fb * (255 - a) + 127) / 255;
            z[i] = 0xFF000000 | rr << 16 | gg << 8 | bb;
        }
        return r.mit(r.breite, r.hoehe, z);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Bildoperationen: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Wasserzeichen  (nutzt Befund, Meldung, Rasterbild, Bearbeitungsfehler, Strichschrift, Befehl, Bildoperationen)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Wasserzeichen" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Befund;
import com.dan.ordx.Meldung;
import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Wasserzeichen aus Text oder Bild (Stufe 5b, Entscheidungen 2 bis 7): Ersatz
 * fuer ORDImage.applyWatermark und ORD_IMAGE.applyWatermark.
 *
 * Eigenschaften wie in Oracles Tabelle D-2 ("name=wert", je Eintrag der
 * ORD_STR_LIST eine Zeile): font_name (Arial), font_style (PLAIN, BOLD,
 * ITALIC), font_size (30), text_color (blue) oder text_color_red/green/blue
 * (nur zu dritt), position (middlecenter) oder position_x/position_y (nur zu
 * zweit), transparency (0.5; 0 = unsichtbar, 1 = deckend), width und height
 * (Rahmen; beim Bild die Groesse). Unbekannte oder ungueltige Eigenschaften
 * werden ignoriert, es gilt die Vorgabe; das steht im logging (englisch wie
 * bei Oracle) und als Hinweis ORDX-0615.
 *
 * Gerechnet wird nur mit ganzen Zahlen, damit die OJVM dieselben Pixel liefert
 * wie jede andere JVM: Striche als Kapseln, je Pixel 4 x 4 Proben in 1/16
 * Pixel, Deckkraft in 1/256.
 */
final class Wasserzeichen {

    static final String[] POSITIONEN = {
        "topleft", "topcenter", "topright", "middleleft", "middlecenter", "middleright", "bottomleft",
        "bottomcenter", "bottomright"
    };

    private static final String[] NAMEN = {
        "font_name", "font_style", "font_size", "text_color", "text_color_red", "text_color_green",
        "text_color_blue", "position", "position_x", "position_y", "transparency", "width", "height"
    };

    /** Groesste Schrift in Pixel pro Geviert (darueber wird gekappt). */
    static final int MAX_SCHRIFT = 1000;
    /** Groesste Zahl fuer Lage und Rahmen. */
    private static final int MAX_ZAHL = 1000000;

    // Feineinheiten: 1/80 Hershey-Einheit; Neigung ITALIC 17/80 (tan 12 Grad = 0,2126)
    private static final int FEIN = 80;
    private static final int NEIGUNG = 17;
    /** Geviert der Schrift in Hershey-Einheiten (Versalhoehe 21 = 0,7 Geviert). */
    private static final int GEVIERT = 30;

    final boolean istText;
    final String text;
    final Rasterbild bild;

    // wirksame Eigenschaften
    String fontName = "Arial";
    String fontStyle = "PLAIN";
    int fontSize = 30;
    int farbe = 0x0000FF;
    String farbText = "blue";
    String position = "middlecenter";
    int posX = -1;
    int posY = -1;
    int deckkraft = 128;
    String transparenz = "0.5";
    int breite = -1;
    int hoehe = -1;

    private final List<String> logging = new ArrayList<String>();
    private final List<Befund> hinweise = new ArrayList<Befund>();

    private Wasserzeichen(String text, Rasterbild bild) {
        this.istText = text != null;
        this.text = text;
        this.bild = bild;
    }

    static Wasserzeichen text(String text, String eigenschaften) throws Bearbeitungsfehler {
        if (text == null || text.length() == 0) {
            throw new Bearbeitungsfehler(Meldung.WASSERZEICHEN_FEHLT, "der Text ist leer");
        }
        Wasserzeichen w = new Wasserzeichen(text, null);
        w.eigenschaften(eigenschaften);
        return w;
    }

    static Wasserzeichen bild(Rasterbild bild, String eigenschaften) {
        Wasserzeichen w = new Wasserzeichen(null, bild);
        w.eigenschaften(eigenschaften);
        return w;
    }

    String logging() {
        StringBuilder s = new StringBuilder();
        for (String l : logging) {
            s.append(s.length() > 0 ? " " : "").append(l);
        }
        return s.toString();
    }

    List<Befund> hinweise() {
        return hinweise;
    }

    /** Wirksame Eigenschaften in fester Reihenfolge (fuer Ergebnis und Sollwerte). */
    String kanonisch() {
        StringBuilder s = new StringBuilder();
        if (istText) {
            s.append("font_name=").append(fontName).append(" font_style=").append(fontStyle)
                    .append(" font_size=").append(fontSize).append(" text_color=").append(farbText).append(' ');
        }
        if (posX >= 0) {
            s.append("position_x=").append(posX).append(" position_y=").append(posY);
        } else {
            s.append("position=").append(position);
        }
        s.append(" transparency=").append(transparenz);
        if (breite > 0) {
            s.append(" width=").append(breite);
        }
        if (hoehe > 0) {
            s.append(" height=").append(hoehe);
        }
        return s.toString();
    }

    /** Name der Strichschrift, die font_name ersetzt. */
    String schrift() {
        int s = schriftArt();
        String n = s == Strichschrift.SERIFEN ? "Hershey Roman Complex" : "Hershey Roman Simplex";
        return feste() ? n + ", feste Laufweite" : n;
    }

    private int schriftArt() {
        String n = fontName.toLowerCase(Locale.ROOT);
        if (n.contains("times") || n.contains("serif") && !n.contains("sans") || n.contains("georgia")
                || n.contains("garamond") || n.contains("book") || n.contains("roman")) {
            return Strichschrift.SERIFEN;
        }
        return Strichschrift.SERIFENLOS;
    }

    private boolean feste() {
        String n = fontName.toLowerCase(Locale.ROOT);
        return n.contains("courier") || n.contains("mono") || n.contains("consol");
    }

    // ------------------------------------------------------ Eigenschaften

    private void eigenschaften(String liste) {
        String[] rgb = new String[3];
        String px = null;
        String py = null;
        if (liste == null) {
            return;
        }
        for (String zeile : liste.split("\n")) {
            String z = zeile.trim();
            if (z.length() == 0) {
                continue;
            }
            int gleich = z.indexOf('=');
            String name = (gleich < 0 ? z : z.substring(0, gleich)).trim().toLowerCase(Locale.ROOT);
            String wert = gleich < 0 ? "" : z.substring(gleich + 1).trim();
            boolean bekannt = false;
            for (String n : NAMEN) {
                bekannt |= n.equals(name);
            }
            if (!bekannt) {
                warnung("WARNING: unknown watermark property " + name + " ignored.",
                        name + " gibt es nicht");
                continue;
            }
            if (!istText && (name.startsWith("font_") || name.startsWith("text_color"))) {
                warnung("WARNING: watermark property " + name + " does not apply to image watermarks and is ignored.",
                        name + " gilt nur fuer Text");
                continue;
            }
            if (name.equals("font_name")) {
                if (wert.length() == 0) {
                    ungueltig(name, wert, "Arial");
                } else {
                    fontName = wert;
                }
            } else if (name.equals("font_style")) {
                String s = wert.toUpperCase(Locale.ROOT);
                if (s.equals("PLAIN") || s.equals("BOLD") || s.equals("ITALIC")) {
                    fontStyle = s;
                } else {
                    ungueltig(name, wert, "PLAIN");
                }
            } else if (name.equals("font_size")) {
                int v = ganz(wert, 1);
                if (v < 0) {
                    ungueltig(name, wert, "30");
                } else if (v > MAX_SCHRIFT) {
                    fontSize = MAX_SCHRIFT;
                    warnung("WARNING: font_size " + wert + " is too large, " + MAX_SCHRIFT + " used.",
                            "font_size=" + wert + " (hoechstens " + MAX_SCHRIFT + ")");
                } else {
                    fontSize = v;
                }
            } else if (name.equals("text_color")) {
                int i = farbIndex(wert);
                if (i < 0) {
                    ungueltig(name, wert, "blue");
                } else {
                    farbe = Befehl.FARBWERTE[i];
                    farbText = Befehl.FARBNAMEN[i];
                }
            } else if (name.startsWith("text_color_")) {
                int i = name.endsWith("red") ? 0 : name.endsWith("green") ? 1 : 2;
                int v = ganz(wert, 0);
                if (v < 0 || v > 255) {
                    ungueltig(name, wert, "text_color");
                } else {
                    rgb[i] = String.valueOf(v);
                }
            } else if (name.equals("position")) {
                String s = wert.toLowerCase(Locale.ROOT);
                boolean ok = false;
                for (String p : POSITIONEN) {
                    ok |= p.equals(s);
                }
                if (ok) {
                    position = s;
                } else {
                    ungueltig(name, wert, "middlecenter");
                }
            } else if (name.equals("position_x") || name.equals("position_y")) {
                int v = ganz(wert, 0);
                if (v < 0) {
                    ungueltig(name, wert, "position");
                } else if (name.endsWith("x")) {
                    px = String.valueOf(v);
                } else {
                    py = String.valueOf(v);
                }
            } else if (name.equals("transparency")) {
                BigDecimal t = zahl(wert);
                if (t == null || t.compareTo(BigDecimal.ZERO) < 0 || t.compareTo(BigDecimal.ONE) > 0) {
                    ungueltig(name, wert, "0.5");
                } else {
                    deckkraft = t.multiply(BigDecimal.valueOf(256)).setScale(0, BigDecimal.ROUND_HALF_UP).intValue();
                    transparenz = t.compareTo(BigDecimal.ZERO) == 0 ? "0" : t.stripTrailingZeros().toPlainString();
                }
            } else {
                int v = ganz(wert, 1);
                if (v < 0) {
                    ungueltig(name, wert, istText ? "Textgroesse" : "Bildgroesse");
                } else if (name.equals("width")) {
                    breite = v;
                } else {
                    hoehe = v;
                }
            }
        }
        if (px != null && py != null) {
            posX = Integer.parseInt(px);
            posY = Integer.parseInt(py);
        } else if (px != null || py != null) {
            warnung("WARNING: position_x and position_y must be specified together, position used.",
                    "position_x und position_y nur zu zweit");
        }
        if (rgb[0] != null && rgb[1] != null && rgb[2] != null) {
            farbe = Integer.parseInt(rgb[0]) << 16 | Integer.parseInt(rgb[1]) << 8 | Integer.parseInt(rgb[2]);
            farbText = rgb[0] + " " + rgb[1] + " " + rgb[2];
        } else if (rgb[0] != null || rgb[1] != null || rgb[2] != null) {
            warnung("WARNING: text_color_red, text_color_green and text_color_blue must be specified together, "
                    + "text_color used.", "text_color_red/green/blue nur zu dritt");
        }
    }

    private void ungueltig(String name, String wert, String vorgabe) {
        warnung("WARNING: invalid value for watermark property " + name + ", default used.",
                name + "=" + wert + " (es gilt " + vorgabe + ")");
    }

    private void warnung(String englisch, String deutsch) {
        logging.add(englisch);
        hinweise.add(new Befund(Meldung.WASSERZEICHEN_EIGENSCHAFT, deutsch));
    }

    /** Ganze Zahl ab min bis MAX_ZAHL, sonst -1. */
    private static int ganz(String s, int min) {
        if (!s.matches("[0-9]{1,7}")) {
            return -1;
        }
        int v = Integer.parseInt(s);
        return v < min || v > MAX_ZAHL ? -1 : v;
    }

    private static BigDecimal zahl(String s) {
        return s.matches("[0-9]{0,6}(\\.[0-9]{1,9})?") && s.length() > 0 && !s.equals(".") ? new BigDecimal(s)
                : null;
    }

    private static int farbIndex(String s) {
        for (int i = 0; i < Befehl.FARBNAMEN.length; i++) {
            if (Befehl.FARBNAMEN[i].equalsIgnoreCase(s)) {
                return i;
            }
        }
        return -1;
    }

    // ------------------------------------------------------------- Lage

    /** Linke obere Ecke des Rahmens fw x fh im Bild w x h. */
    private int[] lage(int w, int h, int fw, int fh) {
        if (posX >= 0) {
            return new int[] {posX, posY};
        }
        int i = 4;
        for (int k = 0; k < POSITIONEN.length; k++) {
            if (POSITIONEN[k].equals(position)) {
                i = k;
            }
        }
        int sp = i % 3;
        int ze = i / 3;
        int x = sp == 0 ? 0 : sp == 1 ? Math.floorDiv(w - fw, 2) : w - fw;
        int y = ze == 0 ? 0 : ze == 1 ? Math.floorDiv(h - fh, 2) : h - fh;
        return new int[] {x, y};
    }

    // ------------------------------------------------------- Auftragen

    Rasterbild auftragen(Rasterbild r) throws Bearbeitungsfehler {
        int[] z = r.argb.clone();
        if (istText) {
            textAuftragen(r.breite, r.hoehe, z);
        } else {
            bildAuftragen(r.breite, r.hoehe, z);
        }
        return r.mit(r.breite, r.hoehe, z);
    }

    /** Mischt einen Pixel mit Farbe c und Deckkraft a (0 bis 256). */
    private static int mischen(int p, int c, int a) {
        int b = 256 - a;
        int pa = p >>> 24;
        int r = (((p >> 16) & 0xFF) * b + ((c >> 16) & 0xFF) * a + 128) >> 8;
        int g = (((p >> 8) & 0xFF) * b + ((c >> 8) & 0xFF) * a + 128) >> 8;
        int bl = ((p & 0xFF) * b + (c & 0xFF) * a + 128) >> 8;
        int al = pa + (((255 - pa) * a + 128) >> 8);
        return al << 24 | r << 16 | g << 8 | bl;
    }

    // ---------------------------------------------------------- Bild

    private void bildAuftragen(int w, int h, int[] z) throws Bearbeitungsfehler {
        int w0 = bild.breite;
        int h0 = bild.hoehe;
        int bw = w0;
        int bh = h0;
        if (breite > 0 && hoehe > 0) {
            bw = breite;
            bh = hoehe;
        } else if (breite > 0) {
            bw = breite;
            bh = (int) Math.max(1, ((long) breite * h0 * 2 + w0) / (2L * w0));
        } else if (hoehe > 0) {
            bh = hoehe;
            bw = (int) Math.max(1, ((long) hoehe * w0 * 2 + h0) / (2L * h0));
        }
        int[] q = bild.argb;
        if (bw != w0 || bh != h0) {
            Bildoperationen.grenze(bw, bh, "das Wasserzeichenbild");
            q = bw >= w0 && bh >= h0 ? Bildoperationen.abtasten(bild, bw, bh) : Bildoperationen.mitteln(bild, bw, bh);
        }
        int[] o = lage(w, h, bw, bh);
        int x0 = Math.max(0, o[0]);
        int y0 = Math.max(0, o[1]);
        int x1 = (int) Math.min(w, (long) o[0] + bw);
        int y1 = (int) Math.min(h, (long) o[1] + bh);
        if (x0 > o[0] || y0 > o[1] || x1 < (long) o[0] + bw || y1 < (long) o[1] + bh) {
            logging.add("WARNING: watermark image is clipped.");
            hinweise.add(new Befund(Meldung.WASSERZEICHEN_ABGESCHNITTEN, bw + " x " + bh + " Pixel bei " + o[0] + ", "
                    + o[1] + " im Bild mit " + w + " x " + h + " Pixeln"));
        }
        for (int y = y0; y < y1; y++) {
            int qz = (y - o[1]) * bw - o[0];
            for (int x = x0; x < x1; x++) {
                int p = q[qz + x];
                int a = (p >>> 24) * deckkraft / 255;
                if (a > 0) {
                    z[y * w + x] = mischen(z[y * w + x], p & 0xFFFFFF, a);
                }
            }
        }
    }

    // ---------------------------------------------------------- Text

    /** Feineinheiten in 1/16 Pixel (gerundet). */
    private long f16(long f) {
        return Math.floorDiv(2L * f * fontSize + 150, 300);
    }

    /** Feineinheiten in ganzen Pixeln (aufgerundet). */
    private int fPx(long f) {
        return (int) Math.floorDiv(f * fontSize + 2399, 2400);
    }

    private long vorschub(int schrift, char c) {
        if (feste()) {
            return 20L * FEIN;
        }
        int[][] g = Strichschrift.glyphe(schrift, c);
        return (long) (g[0][1] - g[0][0]) * FEIN;
    }

    private long breite(int schrift, String s) {
        long f = 0;
        for (int i = 0; i < s.length(); i++) {
            f += vorschub(schrift, s.charAt(i));
        }
        return f;
    }

    private void textAuftragen(int w, int h, int[] z) {
        int schrift = schriftArt();
        boolean fett = fontStyle.equals("BOLD");
        boolean kursiv = fontStyle.equals("ITALIC");

        // Zeichen pruefen
        StringBuilder t = new StringBuilder();
        StringBuilder ersetzt = new StringBuilder();
        StringBuilder gesehen = new StringBuilder();
        String roh = text.replace("\r\n", "\n").replace('\r', '\n').replace('\t', ' ');
        for (int i = 0; i < roh.length(); i++) {
            char c = roh.charAt(i);
            if (c == '\n' || Strichschrift.hat(c)) {
                t.append(c);
            } else {
                t.append('?');
                if (gesehen.indexOf(String.valueOf(c)) < 0 && gesehen.length() < 10) {
                    gesehen.append(c);
                    ersetzt.append(c < 128 ? String.valueOf(c) : String.format(Locale.ROOT, "U+%04X", (int) c))
                            .append(' ');
                }
            }
        }
        if (ersetzt.length() > 0) {
            logging.add("WARNING: characters without glyph replaced by '?'.");
            hinweise.add(new Befund(Meldung.ZEICHEN_ERSETZT, ersetzt.toString().trim()));
        }

        // Strichstaerke (Radius in 1/16 Pixel) und Raender
        int prozent = schrift == Strichschrift.SERIFEN ? (fett ? 72 : 40) : (fett ? 112 : 64);
        long radius = Math.max(fett ? 12 : 8, (long) fontSize * prozent / 100);
        // Ueberhang der Glyphen ueber Vorschub und Zeile (Neigung, Umlautpunkte, Klammern)
        long ueberLinks = 0;
        long ueberRechts = 0;
        long ueberOben = 0;
        long ueberUnten = 0;
        for (int i = 0; i < t.length(); i++) {
            char c = t.charAt(i);
            if (c == '\n') {
                continue;
            }
            int[][] g = Strichschrift.glyphe(schrift, c);
            long a = vorschub(schrift, c);
            for (int k = 1; k < g.length; k++) {
                for (int j = 0; j < g[k].length; j += 2) {
                    long xf = xFein(g, g[k][j], g[k][j + 1], kursiv);
                    ueberLinks = Math.max(ueberLinks, -xf);
                    ueberRechts = Math.max(ueberRechts, xf - a);
                    ueberOben = Math.max(ueberOben, (long) FEIN * (Strichschrift.OBEN - g[k][j + 1]));
                    ueberUnten = Math.max(ueberUnten, (long) FEIN * (g[k][j + 1] - Strichschrift.ZEILE / 2));
                }
            }
        }
        int randLinks = (int) ((radius + f16(ueberLinks) + 15) / 16);
        int randRechts = (int) ((radius + f16(ueberRechts) + 15) / 16);
        int randOben = (int) ((radius + f16(ueberOben) + 15) / 16);
        int randUnten = (int) ((radius + f16(ueberUnten) + 15) / 16);
        int zeilenhoehe = fPx((long) Strichschrift.ZEILE * FEIN);

        // Zeilen: Absaetze, mit width Umbruch an Wortgrenzen
        List<String> zeilen = new ArrayList<String>();
        long verfuegbar = breite > 0 ? Math.max(1, breite - randLinks - randRechts) : Long.MAX_VALUE;
        for (String absatz : t.toString().split("\n", -1)) {
            umbrechen(schrift, absatz, verfuegbar, zeilen);
        }
        long textBreite = 0;
        for (String s : zeilen) {
            textBreite = Math.max(textBreite, fPx(breite(schrift, s)));
        }
        int fw = breite > 0 ? breite : (int) Math.min(MAX_ZAHL, randLinks + textBreite + randRechts);
        int fh = hoehe > 0 ? hoehe
                : (int) Math.min(MAX_ZAHL, (long) randOben + randUnten + (long) zeilen.size() * zeilenhoehe);
        boolean gekuerzt = false;
        String grund = null;
~');
  teil(q'~        int passen = Math.min(zeilen.size(), Math.max(0, fh - randOben - randUnten) / Math.max(1, zeilenhoehe));
        if (passen < zeilen.size()) {
            gekuerzt = true;
            grund = (zeilen.size() - passen) + " von " + zeilen.size() + " Zeilen passen nicht in den Rahmen ("
                    + fw + " x " + fh + " Pixel)";
        }
        int[] o = lage(w, h, fw, fh);

        // sichtbarer Bereich: Rahmen und Bild
        long sx0 = Math.max(0, o[0]);
        long sy0 = Math.max(0, o[1]);
        long sx1 = Math.min(w, (long) o[0] + fw);
        long sy1 = Math.min(h, (long) o[1] + fh);

        // Striche sammeln (Endpunkte in 1/16 Pixel) und Tintenflaeche bestimmen
        List<long[]> striche = new ArrayList<long[]>();
        long[] tinte = {Long.MAX_VALUE, Long.MAX_VALUE, Long.MIN_VALUE, Long.MIN_VALUE};
        for (int zi = 0; zi < passen; zi++) {
            String s = zeilen.get(zi);
            long stift = 0;
            long oben16 = ((long) o[1] + randOben + (long) zi * zeilenhoehe) * 16;
            long links16 = ((long) o[0] + randLinks) * 16;
            for (int i = 0; i < s.length(); i++) {
                char c = s.charAt(i);
                int[][] g = Strichschrift.glyphe(schrift, c);
                for (int k = 1; k < g.length; k++) {
                    int[] st = g[k];
                    long[] p = new long[st.length];
                    for (int j = 0; j < st.length; j += 2) {
                        int y = st[j + 1];
                        p[j] = links16 + f16(stift + xFein(g, st[j], y, kursiv));
                        p[j + 1] = oben16 + f16((long) FEIN * (y - Strichschrift.OBEN));
                        tinte[0] = Math.min(tinte[0], p[j] - radius);
                        tinte[1] = Math.min(tinte[1], p[j + 1] - radius);
                        tinte[2] = Math.max(tinte[2], p[j] + radius);
                        tinte[3] = Math.max(tinte[3], p[j + 1] + radius);
                    }
                    striche.add(p);
                }
                stift += vorschub(schrift, c);
            }
        }
        if (striche.isEmpty()) {
            melden(gekuerzt, grund);
            return;
        }
        long tx0 = Math.floorDiv(tinte[0], 16);
        long ty0 = Math.floorDiv(tinte[1], 16);
        long tx1 = Math.floorDiv(tinte[2], 16) + 1;
        long ty1 = Math.floorDiv(tinte[3], 16) + 1;
        if (tx0 < sx0 || ty0 < sy0 || tx1 > sx1 || ty1 > sy1) {
            // Tinte ausserhalb des Bildes oder des Rahmens: abgeschnitten
            boolean ausserhalbBild = tx0 < 0 || ty0 < 0 || tx1 > w || ty1 > h;
            if (!gekuerzt || ausserhalbBild) {
                gekuerzt = true;
                grund = ausserhalbBild ? "der Text ragt ueber den Bildrand (" + w + " x " + h + " Pixel)"
                        : "der Text ragt ueber den Rahmen (" + fw + " x " + fh + " Pixel)";
            }
        }
        // Zeichenflaeche: Tinte im sichtbaren Bereich
        int bx0 = (int) Math.max(tx0, sx0);
        int by0 = (int) Math.max(ty0, sy0);
        int bx1 = (int) Math.min(tx1, sx1);
        int by1 = (int) Math.min(ty1, sy1);
        if (bx1 > bx0 && by1 > by0) {
            int mw = bx1 - bx0;
            int mh = by1 - by0;
            char[] maske = new char[mw * mh];
            long r2 = radius * radius;
            for (long[] p : striche) {
                if (p.length == 2) {
                    zeichnen(p[0], p[1], p[0], p[1], radius, r2, maske, bx0, by0, mw, mh);
                }
                for (int j = 0; j + 3 < p.length; j += 2) {
                    zeichnen(p[j], p[j + 1], p[j + 2], p[j + 3], radius, r2, maske, bx0, by0, mw, mh);
                }
            }
            for (int y = 0; y < mh; y++) {
                for (int x = 0; x < mw; x++) {
                    int m = maske[y * mw + x];
                    if (m != 0) {
                        int a = Integer.bitCount(m) * deckkraft / 16;
                        int i = (by0 + y) * w + bx0 + x;
                        z[i] = mischen(z[i], farbe, a);
                    }
                }
            }
        }
        melden(gekuerzt, grund);
    }

    /** x eines Glyphenpunkts in Feineinheiten ab dem Stift (feste Laufweite: Glyphe mittig in 20 Einheiten). */
    private long xFein(int[][] g, int x, int y, boolean kursiv) {
        long xf = feste() ? (2L * FEIN * x - (long) FEIN * (g[0][0] + g[0][1])) / 2 + 10L * FEIN
                : (long) FEIN * (x - g[0][0]);
        if (kursiv) {
            xf += (long) NEIGUNG * (Strichschrift.GRUNDLINIE - y);
        }
        return xf;
    }

    private void melden(boolean gekuerzt, String grund) {
        if (gekuerzt) {
            logging.add("WARNING: text is too long and truncated.");
            hinweise.add(new Befund(Meldung.TEXT_GEKUERZT, grund));
        }
    }

    /** Umbruch an Leerzeichen; ein Wort, das allein nicht passt, wird zwischen Zeichen getrennt. */
    private void umbrechen(int schrift, String absatz, long verfuegbar, List<String> zeilen) {
        if (verfuegbar == Long.MAX_VALUE || fPx(breite(schrift, absatz)) <= verfuegbar) {
            zeilen.add(absatz);
            return;
        }
        String[] woerter = absatz.split(" ", -1);
        StringBuilder z = new StringBuilder();
        for (String wort : woerter) {
            String probe = z.length() == 0 ? wort : z + " " + wort;
            if (fPx(breite(schrift, probe)) <= verfuegbar) {
                z.setLength(0);
                z.append(probe);
                continue;
            }
            if (z.length() > 0) {
                zeilen.add(z.toString());
                z.setLength(0);
            }
            // Wort allein zu breit: zwischen Zeichen trennen
            String rest = wort;
            while (rest.length() > 0 && fPx(breite(schrift, rest)) > verfuegbar) {
                int n = 1;
                while (n < rest.length() && fPx(breite(schrift, rest.substring(0, n + 1))) <= verfuegbar) {
                    n++;
                }
                zeilen.add(rest.substring(0, n));
                rest = rest.substring(n);
            }
            z.append(rest);
        }
        zeilen.add(z.toString());
    }

    /** Kapsel von (ax, ay) bis (bx, by) mit Radius r (1/16 Pixel) in die Maske (je Pixel 4 x 4 Proben). */
    private static void zeichnen(long ax, long ay, long bx, long by, long r, long r2, char[] maske, int mx0, int my0,
                                 int mw, int mh) {
        long x0 = Math.max(mx0, Math.floorDiv(Math.min(ax, bx) - r, 16));
        long y0 = Math.max(my0, Math.floorDiv(Math.min(ay, by) - r, 16));
        long x1 = Math.min(mx0 + mw - 1, Math.floorDiv(Math.max(ax, bx) + r, 16));
        long y1 = Math.min(my0 + mh - 1, Math.floorDiv(Math.max(ay, by) + r, 16));
        long dx = bx - ax;
        long dy = by - ay;
        long laenge2 = dx * dx + dy * dy;
        for (long py = y0; py <= y1; py++) {
            for (long px = x0; px <= x1; px++) {
                int idx = (int) ((py - my0) * mw + (px - mx0));
                int m = maske[idx];
                if (m == 0xFFFF) {
                    continue;
                }
                for (int j = 0; j < 4; j++) {
                    long qy = py * 16 + 2 + 4 * j;
                    for (int i = 0; i < 4; i++) {
                        int bit = 1 << (j * 4 + i);
                        if ((m & bit) != 0) {
                            continue;
                        }
                        long qx = px * 16 + 2 + 4 * i;
                        long apx = qx - ax;
                        long apy = qy - ay;
                        long skalar = apx * dx + apy * dy;
                        boolean drin;
                        if (laenge2 == 0 || skalar <= 0) {
                            drin = apx * apx + apy * apy <= r2;
                        } else if (skalar >= laenge2) {
                            long bpx = qx - bx;
                            long bpy = qy - by;
                            drin = bpx * bpx + bpy * bpy <= r2;
                        } else {
                            long kreuz = apx * dy - apy * dx;
                            drin = kreuz * kreuz <= r2 * laenge2;
                        }
                        if (drin) {
                            m |= bit;
                        }
                    }
                }
                maske[idx] = (char) m;
            }
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Wasserzeichen: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/Ausgabepuffer
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/Ausgabepuffer" AS
package com.dan.ordx.schreiber;

import java.util.Arrays;

/** Wachsender Bytepuffer mit Zahlen in Little- oder Big-Endian (fuer die eigenen Schreiber). */
final class Ausgabepuffer {

    private byte[] d;
    private int n;
    private final boolean bigEndian;

    Ausgabepuffer(int anfang, boolean bigEndian) {
        this.d = new byte[Math.max(64, anfang)];
        this.bigEndian = bigEndian;
    }

    private void platz(int mehr) {
        if (n + mehr > d.length) {
            d = Arrays.copyOf(d, Math.max(n + mehr, d.length * 2));
        }
    }

    int laenge() {
        return n;
    }

    Ausgabepuffer u8(int v) {
        platz(1);
        d[n++] = (byte) v;
        return this;
    }

    Ausgabepuffer u16(int v) {
        platz(2);
        if (bigEndian) {
            d[n++] = (byte) (v >> 8);
            d[n++] = (byte) v;
        } else {
            d[n++] = (byte) v;
            d[n++] = (byte) (v >> 8);
        }
        return this;
    }

    Ausgabepuffer u32(long v) {
        platz(4);
        if (bigEndian) {
            d[n++] = (byte) (v >> 24);
            d[n++] = (byte) (v >> 16);
            d[n++] = (byte) (v >> 8);
            d[n++] = (byte) v;
        } else {
            d[n++] = (byte) v;
            d[n++] = (byte) (v >> 8);
            d[n++] = (byte) (v >> 16);
            d[n++] = (byte) (v >> 24);
        }
        return this;
    }

    Ausgabepuffer bytes(byte[] b) {
        return bytes(b, 0, b.length);
    }

    Ausgabepuffer bytes(byte[] b, int off, int len) {
        platz(len);
        System.arraycopy(b, off, d, n, len);
        n += len;
        return this;
    }

    Ausgabepuffer text(String s) {
        for (int i = 0; i < s.length(); i++) {
            u8(s.charAt(i));
        }
        return this;
    }

    /** Schreibt einen 32-Bit-Wert an eine fruehere Stelle (Verweise nachtragen). */
    void u32An(int pos, long v) {
        int alt = n;
        n = pos;
        u32(v);
        n = alt;
    }

    byte[] fertig() {
        return Arrays.copyOf(d, n);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/Ausgabepuffer: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/BmpSchreiber  (nutzt Ausgabebild, Ausgabepuffer)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/BmpSchreiber" AS
package com.dan.ordx.schreiber;

/**
 * Windows-BMP mit BITMAPINFOHEADER (40 Byte): 1, 4 und 8 Bit mit Palette,
 * 24 Bit BGR; Zeilen auf 4 Byte aufgefuellt, von unten nach oben (Vorgabe)
 * oder von oben (negative Hoehe, scanlineOrder=normal). BMPRLE = RLE8 bzw.
 * RLE4 (immer von unten), jede Zeile mit 00 00, danach das Bildende 00 01;
 * RLE4 mit geraden absoluten Laeufen. Beides fuer den BMP-Leser von Java 8,
 * mit dem die OJVM dekodiert (Teil 98, Probe W11, 21.12.2026).
 *
 * Eigener Schreiber statt ImageIO: dessen RLE4 ist bei unruhigen Bildern
 * fehlerhaft (gelesen mit ImageIO selbst wichen 58243 von 63133 Pixeln ab).
 */
final class BmpSchreiber {

    private BmpSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean rle, boolean vonOben) {
        int w = a.breite;
        int h = a.hoehe;
        int bits = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.LUT ? a.bits : 24;
        int[] pal = a.art == Ausgabebild.MONO ? new int[] {0xFF000000, 0xFFFFFFFF}
                : a.art == Ausgabebild.LUT ? a.palette : null;
        int farben = pal == null ? 0 : pal.length;
        int zeile = ((w * bits + 31) / 32) * 4;
        int kompr = rle ? (bits == 8 ? 1 : 2) : 0;

        Ausgabepuffer d = new Ausgabepuffer(zeile * h + 64, false);
        byte[] z = new byte[zeile];
        for (int i = 0; i < h; i++) {
            int y = vonOben && !rle ? i : h - 1 - i;
            if (rle) {
                if (bits == 8) {
                    rle8(a.proben, y * w, w, d);
                } else {
                    rle4(a.proben, y * w, w, d);
                }
                // jede Zeile mit 00 00, danach das Bildende 00 01: der BMP-Leser
                // von Java 8 (OJVM) uebernimmt eine Zeile nur mit 00 00
                d.u8(0).u8(0);
            } else {
                java.util.Arrays.fill(z, (byte) 0);
                packen(a, y, bits, z);
                d.bytes(z);
            }
        }
        if (rle) {
            d.u8(0).u8(1);
        }
        byte[] daten = d.fertig();

        int start = 14 + 40 + 4 * farben;
        Ausgabepuffer p = new Ausgabepuffer(start + daten.length, false);
        p.text("BM").u32(start + daten.length).u16(0).u16(0).u32(start);
        p.u32(40).u32(w).u32(vonOben && !rle ? -h : h).u16(1).u16(bits).u32(kompr).u32(daten.length);
        p.u32(2835).u32(2835).u32(farben).u32(0);
        for (int i = 0; i < farben; i++) {
            int c = pal[i];
            p.u8(c).u8(c >> 8).u8(c >> 16).u8(0);
        }
        p.bytes(daten);
        return p.fertig();
    }

    private static void packen(Ausgabebild a, int y, int bits, byte[] z) {
        int w = a.breite;
        if (bits == 24) {
            for (int x = 0; x < w; x++) {
                int q = (y * w + x) * 3;
                z[3 * x] = a.proben[q + 2];
                z[3 * x + 1] = a.proben[q + 1];
                z[3 * x + 2] = a.proben[q];
            }
            return;
        }
        if (bits == 8) {
            System.arraycopy(a.proben, y * w, z, 0, w);
            return;
        }
        for (int x = 0; x < w; x++) {
            int v = a.proben[y * w + x] & 0xFF;
            int bit = x * bits;
            z[bit >> 3] |= (byte) (v << (8 - bits - (bit & 7)));
        }
    }

    /** RLE8 einer Zeile: Laeufe ab 2 gleichen Pixeln, sonst absolut (ab 3 Pixeln, auf 16 Bit aufgefuellt). */
    private static void rle8(byte[] q, int s, int w, Ausgabepuffer d) {
        int i = 0;
        while (i < w) {
            int lauf = 1;
            while (i + lauf < w && lauf < 255 && q[s + i + lauf] == q[s + i]) {
                lauf++;
            }
            if (lauf >= 2) {
                d.u8(lauf).u8(q[s + i]);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < w && k - i < 255 && !(k + 1 < w && q[s + k] == q[s + k + 1])) {
                k++;
            }
            int n = k - i;
            if (n < 3) {
                for (int j = i; j < k; j++) {
                    d.u8(1).u8(q[s + j]);
                }
            } else {
                d.u8(0).u8(n).bytes(q, s + i, n);
                if ((n & 1) != 0) {
                    d.u8(0);
                }
            }
            i = k;
        }
    }

    /**
     * RLE4 einer Zeile: Lauf = n Pixel abwechselnd aus den beiden Haelften
     * eines Bytes; gleiche Pixel als Lauf, sonst absolut mit einer geraden
     * Pixelzahl ab 4 (Bytezahl auf 16 Bit aufgefuellt), Reste von 1 bis 3
     * Pixeln als kurze Laeufe. Gerade, weil der BMP-Leser von Java 8 (OJVM)
     * das Fuellbyte nach einem ungeraden absoluten Lauf falsch berechnet.
     */
    private static void rle4(byte[] q, int s, int w, Ausgabepuffer d) {
        int i = 0;
        while (i < w) {
            int v = q[s + i] & 0x0F;
            int lauf = 1;
            while (i + lauf < w && lauf < 255 && (q[s + i + lauf] & 0x0F) == v) {
                lauf++;
            }
            if (lauf >= 3) {
                d.u8(lauf).u8(v << 4 | v);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < w && k - i < 252 && !(k + 2 < w && q[s + k] == q[s + k + 1] && q[s + k] == q[s + k + 2])) {
                k++;
            }
            int n = k - i;
            int m = n >= 4 ? n & ~1 : 0;
            if (m > 0) {
                d.u8(0).u8(m);
                int bytes = m / 2;
                for (int j = 0; j < bytes; j++) {
                    d.u8((q[s + i + 2 * j] & 0x0F) << 4 | (q[s + i + 2 * j + 1] & 0x0F));
                }
                if ((bytes & 1) != 0) {
                    d.u8(0);
                }
            }
            for (int j = i + m; j < k; j += 2) {
                int a = q[s + j] & 0x0F;
                int b = j + 1 < k ? q[s + j + 1] & 0x0F : 0;
                d.u8(j + 1 < k ? 2 : 1).u8(a << 4 | b);
            }
            i = k;
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/BmpSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/NetpbmSchreiber  (nutzt Ausgabebild, Ausgabepuffer)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/NetpbmSchreiber" AS
package com.dan.ordx.schreiber;

/**
 * Netpbm: PBM (P1/P4, 1 = schwarz), PGM (P2/P5, Hoechstwert 255), PPM
 * (P3/P6). ASCII-Zeilen hoechstens 70 Zeichen; RAW-PBM mit auf volle Byte
 * aufgefuellten Zeilen. Welche Variante, bestimmt die Inhaltsart.
 */
final class NetpbmSchreiber {

    private NetpbmSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean ascii) {
        int w = a.breite;
        int h = a.hoehe;
        int typ = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.GRAU ? 2 : 3;
        Ausgabepuffer p = new Ausgabepuffer(w * h * (ascii ? 4 * typ : typ) + 32, true);
        p.text("P" + (ascii ? typ : typ + 3) + "\n" + w + " " + h + "\n" + (typ == 1 ? "" : "255\n"));
        if (ascii) {
            int spalte = 0;
            int k = typ == 3 ? 3 : 1;
            for (int i = 0; i < w * h * k; i++) {
                String t;
                if (typ == 1) {
                    t = a.proben[i] != 0 ? "0" : "1";
                } else {
                    t = String.valueOf(a.proben[i] & 0xFF);
                }
                int naechste = spalte == 0 ? t.length() : spalte + 1 + t.length();
                boolean zeilenende = typ == 1 ? (i + 1) % w == 0 : false;
                if (naechste > 70) {
                    p.u8('\n');
                    spalte = 0;
                }
                if (spalte > 0) {
                    p.u8(' ');
                    spalte++;
                }
                p.text(t);
                spalte += t.length();
                if (zeilenende) {
                    p.u8('\n');
                    spalte = 0;
                }
            }
            if (spalte > 0) {
                p.u8('\n');
            }
        } else if (typ == 1) {
            int zeile = (w + 7) / 8;
            byte[] z = new byte[zeile];
            for (int y = 0; y < h; y++) {
                java.util.Arrays.fill(z, (byte) 0);
                for (int x = 0; x < w; x++) {
                    if (a.proben[y * w + x] == 0) {
                        z[x >> 3] |= (byte) (0x80 >> (x & 7));
                    }
                }
                p.bytes(z);
            }
        } else {
            p.bytes(a.proben, 0, w * h * (typ == 3 ? 3 : 1));
        }
        return p.fertig();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/NetpbmSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/RasSchreiber  (nutzt Ausgabebild, Ausgabepuffer)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/RasSchreiber" AS
package com.dan.ordx.schreiber;

/**
 * Sun Raster (Big-Endian): 1 Bit (1 = schwarz, ohne Farbtabelle), 8 Bit grau
 * ohne Farbtabelle, 8 Bit mit Farbtabelle (erst alle Rot, dann Gruen, Blau),
 * 24 Bit (Typ 1: BGR). Zeilen auf 16 Bit aufgefuellt. SUNRLE = Typ 2
 * (byte-kodiert, Fluchtzeichen 0x80) ueber alle Bilddaten.
 */
final class RasSchreiber {

    private RasSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean rle) {
        int w = a.breite;
        int h = a.hoehe;
        int tiefe = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.RGB ? 24 : 8;
        int zeile = ((w * tiefe + 15) / 16) * 2;
        byte[] daten = new byte[zeile * h];
        int k = a.kanaele();
        for (int y = 0; y < h; y++) {
            int b = y * zeile;
            for (int x = 0; x < w; x++) {
                int q = (y * w + x) * k;
                if (tiefe == 1) {
                    if (a.proben[q] == 0) {
                        daten[b + (x >> 3)] |= (byte) (0x80 >> (x & 7));
                    }
                } else if (tiefe == 8) {
                    daten[b + x] = a.proben[q];
                } else {
                    daten[b + 3 * x] = a.proben[q + 2];
                    daten[b + 3 * x + 1] = a.proben[q + 1];
                    daten[b + 3 * x + 2] = a.proben[q];
                }
            }
        }
        byte[] inhalt = rle ? rle(daten) : daten;
        int[] pal = a.art == Ausgabebild.LUT ? a.palette : null;
        Ausgabepuffer p = new Ausgabepuffer(inhalt.length + 1024, true);
        p.u32(0x59a66a95L).u32(w).u32(h).u32(tiefe).u32(inhalt.length).u32(rle ? 2 : 1);
        p.u32(pal != null ? 1 : 0).u32(pal != null ? 3L * pal.length : 0);
        if (pal != null) {
            for (int s = 16; s >= 0; s -= 8) {
                for (int c : pal) {
                    p.u8(c >> s);
                }
            }
        }
        p.bytes(inhalt);
        return p.fertig();
    }

    /** Byte-Kodierung: Lauf ab 3 gleichen Byte als 80 n v (n+1 mal v), 80 selbst als 80 00 bzw. Lauf. */
    private static byte[] rle(byte[] d) {
        Ausgabepuffer p = new Ausgabepuffer(d.length + 64, true);
        int i = 0;
        while (i < d.length) {
            int lauf = 1;
            while (i + lauf < d.length && lauf < 256 && d[i + lauf] == d[i]) {
                lauf++;
            }
            int v = d[i] & 0xFF;
            if (lauf >= 3 || v == 0x80 && lauf >= 2) {
                p.u8(0x80).u8(lauf - 1).u8(v);
            } else if (v == 0x80) {
                p.u8(0x80).u8(0);
            } else {
                for (int j = 0; j < lauf; j++) {
                    p.u8(v);
                }
            }
            i += lauf;
        }
        return p.fertig();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/RasSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/Schreiboptionen
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/Schreiboptionen" AS
package com.dan.ordx.schreiber;

/**
 * Wie geschrieben wird: Kompressionsformat (Kennung nach Oracle Multimedia,
 * z. B. DEFLATE-ADAM7, LZWHDIFF, BMPRLE), JPEG-Qualitaet, Kacheln (TIFF)
 * und die Zeilenfolge von BMP.
 */
public final class Schreiboptionen {

    /** Kompressionsformat; nie null (die Werkstatt setzt die Vorgabe des Formats ein). */
    public String kompression = "NONE";
    /** JPEG-Qualitaet 0 ... 1 (ImageIO). */
    public float qualitaet = 0.75f;
    /** TIFF mit Kacheln statt Streifen (Operator tiled). */
    public boolean kacheln;
    /** BMP von oben nach unten (scanlineOrder=normal); Vorgabe von BMP ist von unten (inverse). */
    public boolean vonOben;
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/Schreiboptionen: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/ImageIoSchreiber  (nutzt Ausgabebild, Schreiboptionen)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/ImageIoSchreiber" AS
package com.dan.ordx.schreiber;

import java.awt.Transparency;
import java.awt.color.ColorSpace;
import java.awt.image.BufferedImage;
import java.awt.image.ComponentColorModel;
import java.awt.image.DataBuffer;
import java.awt.image.IndexColorModel;
import java.awt.image.WritableRaster;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Iterator;
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.MemoryCacheImageOutputStream;

/**
 * Schreibt JPEG, PNG, GIF und WBMP mit ImageIO (Inventar 5a: die Schreiber
 * gibt es in der OJVM; JPEG schreibt sie byte-gleich wie Java 21). Die Pixel kommen fertig aus der Werkstatt:
 * Paletten baut ORDX selbst, ImageIO quantisiert nie. Ohne Plattencache.
 */
final class ImageIoSchreiber {

    private ImageIoSchreiber() {
    }

    /**
     * @param format jpeg, png, gif oder wbmp
     */
    static byte[] schreiben(Ausgabebild a, String format, Schreiboptionen o) throws IOException {
        ImageIO.setUseCache(false);
        BufferedImage b = bild(a);
        Iterator<ImageWriter> it = ImageIO.getImageWritersByFormatName(format);
        if (!it.hasNext()) {
            throw new IOException("kein ImageIO-Schreiber fuer " + format);
        }
        ImageWriter w = it.next();
        try {
            ImageWriteParam p = w.getDefaultWriteParam();
            String k = o.kompression;
            if (format.equals("jpeg")) {
                p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
                p.setCompressionQuality(o.qualitaet);
                p.setProgressiveMode(k.equals("JPEG-PROGRESSIVE")
                        ? ImageWriteParam.MODE_DEFAULT : ImageWriteParam.MODE_DISABLED);
            } else if (format.equals("png")) {
                p.setProgressiveMode(k.equals("DEFLATE-ADAM7")
                        ? ImageWriteParam.MODE_DEFAULT : ImageWriteParam.MODE_DISABLED);
            } else if (format.equals("gif")) {
                p.setProgressiveMode(k.equals("GIFLZW-INTERLACED")
                        ? ImageWriteParam.MODE_DEFAULT : ImageWriteParam.MODE_DISABLED);
            }
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            MemoryCacheImageOutputStream out = new MemoryCacheImageOutputStream(bos);
            try {
                w.setOutput(out);
                w.write(null, new IIOImage(b, null, null), p);
            } finally {
                out.close();
            }
            return bos.toByteArray();
        } finally {
            w.dispose();
        }
    }

    /** Das Ausgabebild als BufferedImage im passenden Typ. */
    static BufferedImage bild(Ausgabebild a) {
        int w = a.breite;
        int h = a.hoehe;
        if (a.art == Ausgabebild.MONO || a.art == Ausgabebild.LUT) {
            int bits = a.art == Ausgabebild.MONO ? 1 : a.bits;
            IndexColorModel cm = a.art == Ausgabebild.MONO ? schwarzWeiss() : palette(a, bits);
            BufferedImage b = bits == 8 ? new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, cm)
                    : new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY, cm);
            WritableRaster r = b.getRaster();
            int[] zeile = new int[w];
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    zeile[x] = a.proben[y * w + x] & 0xFF;
                }
                r.setSamples(0, y, w, 1, 0, zeile);
            }
            return b;
        }
        if (a.art == Ausgabebild.GRAU) {
            BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_GRAY);
            proben(b.getRaster(), a, 1);
            return b;
        }
        if (a.art == Ausgabebild.GRAUA) {
            ComponentColorModel cm = new ComponentColorModel(ColorSpace.getInstance(ColorSpace.CS_GRAY), true, false,
                    Transparency.TRANSLUCENT, DataBuffer.TYPE_BYTE);
            WritableRaster r = cm.createCompatibleWritableRaster(w, h);
            proben(r, a, 2);
            return new BufferedImage(cm, r, false, null);
        }
        if (a.art == Ausgabebild.RGB) {
            BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_3BYTE_BGR);
            proben(b.getRaster(), a, 3);
            return b;
        }
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_4BYTE_ABGR);
        proben(b.getRaster(), a, 4);
        return b;
    }

    /** Proben zeilenweise ins Raster; die Baender stehen in der Reihenfolge R, G, B, A bzw. Grau, A. */
    private static void proben(WritableRaster r, Ausgabebild a, int k) {
        int w = a.breite;
        int[] zeile = new int[w * k];
        for (int y = 0; y < a.hoehe; y++) {
            int basis = y * w * k;
            for (int i = 0; i < w * k; i++) {
                zeile[i] = a.proben[basis + i] & 0xFF;
            }
            r.setPixels(0, y, w, 1, zeile);
        }
    }

    private static IndexColorModel schwarzWeiss() {
        byte[] v = {0, (byte) 255};
        return new IndexColorModel(1, 2, v, v, v);
    }

    private static IndexColorModel palette(Ausgabebild a, int bits) {
        int[] p = a.volle(bits);
        int n = p.length;
        byte[] r = new byte[n];
        byte[] g = new byte[n];
        byte[] b = new byte[n];
        byte[] al = new byte[n];
        for (int i = 0; i < n; i++) {
            r[i] = (byte) (p[i] >> 16);
            g[i] = (byte) (p[i] >> 8);
            b[i] = (byte) p[i];
            al[i] = (byte) (p[i] >>> 24);
        }
        if (a.transparent >= 0) {
            return new IndexColorModel(bits, n, r, g, b, a.transparent);
        }
        return a.paletteMitAlpha() ? new IndexColorModel(bits, n, r, g, b, al) : new IndexColorModel(bits, n, r, g, b);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/ImageIoSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/TgaSchreiber  (nutzt Ausgabebild, Ausgabepuffer)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/TgaSchreiber" AS
package com.dan.ordx.schreiber;

/**
 * Truevision TGA 2.0 mit Fusszeile, Ursprung oben links: Typ 1/9 Farbtabelle
 * (8 Bit Index, Eintraege BGR 24 Bit), 2/10 Echtfarbe (BGR 24 Bit, BGRA 32
 * Bit mit 8 Alpha-Bits), 3/11 Grau (8 Bit, mit Alpha 16 Bit). RLE (TARGARLE)
 * mit Paketen, die nicht ueber das Zeilenende reichen.
 */
final class TgaSchreiber {

    private TgaSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean rle) {
        int w = a.breite;
        int h = a.hoehe;
        boolean lut = a.art == Ausgabebild.LUT;
        boolean grau = a.art == Ausgabebild.GRAU || a.art == Ausgabebild.GRAUA;
        int typ = (lut ? 1 : grau ? 3 : 2) + (rle ? 8 : 0);
        int bpp = a.art == Ausgabebild.RGBA ? 4 : a.art == Ausgabebild.RGB ? 3 : a.art == Ausgabebild.GRAUA ? 2 : 1;
        int alphaBits = a.art == Ausgabebild.RGBA || a.art == Ausgabebild.GRAUA ? 8 : 0;
        int[] pal = lut ? a.palette : null;
        Ausgabepuffer p = new Ausgabepuffer(w * h * bpp + 1024, false);
        p.u8(0).u8(lut ? 1 : 0).u8(typ);
        p.u16(0).u16(lut ? pal.length : 0).u8(lut ? 24 : 0);
        p.u16(0).u16(0).u16(w).u16(h).u8(8 * bpp).u8(alphaBits | 0x20);
        if (lut) {
            for (int c : pal) {
                p.u8(c).u8(c >> 8).u8(c >> 16);
            }
        }
        byte[] zeile = new byte[w * bpp];
        int k = a.kanaele();
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int q = (y * w + x) * k;
                int z = x * bpp;
                if (a.art == Ausgabebild.RGB || a.art == Ausgabebild.RGBA) {
                    zeile[z] = a.proben[q + 2];
                    zeile[z + 1] = a.proben[q + 1];
                    zeile[z + 2] = a.proben[q];
                    if (bpp == 4) {
                        zeile[z + 3] = a.proben[q + 3];
                    }
                } else if (a.art == Ausgabebild.GRAUA) {
                    zeile[z] = a.proben[q];
                    zeile[z + 1] = a.proben[q + 1];
                } else {
                    zeile[z] = a.proben[q];
                }
            }
            if (rle) {
                rleZeile(zeile, w, bpp, p);
            } else {
                p.bytes(zeile);
            }
        }
        p.u32(0).u32(0).text("TRUEVISION-XFILE.").u8(0);
        return p.fertig();
    }

    /** RLE-Pakete einer Zeile: Lauf ab 2 gleichen Pixeln, sonst woertlich, je hoechstens 128. */
    private static void rleZeile(byte[] z, int w, int bpp, Ausgabepuffer p) {
        int i = 0;
        while (i < w) {
            int lauf = 1;
            while (i + lauf < w && lauf < 128 && gleich(z, i, i + lauf, bpp)) {
                lauf++;
            }
            if (lauf >= 2) {
                p.u8(0x80 | (lauf - 1)).bytes(z, i * bpp, bpp);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < w && k - i < 128 && !(k + 1 < w && gleich(z, k, k + 1, bpp))) {
                k++;
            }
            if (k == i) {
                k = i + 1;
            }
            p.u8(k - i - 1).bytes(z, i * bpp, (k - i) * bpp);
            i = k;
        }
    }

    private static boolean gleich(byte[] z, int a, int b, int bpp) {
        for (int i = 0; i < bpp; i++) {
            if (z[a * bpp + i] != z[b * bpp + i]) {
                return false;
            }
        }
        return true;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/TgaSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/TiffSchreiber  (nutzt Ausgabebild, Schreiboptionen, Ausgabepuffer)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/TiffSchreiber" AS
package com.dan.ordx.schreiber;

import java.util.zip.Deflater;

/**
 * Schreibt TIFF 6.0 (Little-Endian, eine Seite): Streifen von etwa 8 KB oder
 * Kacheln von 64 x 64 Pixeln (Operator tiled); ohne Kompression, PackBits,
 * LZW, LZW mit horizontalem Praediktor (LZWHDIFF) oder Deflate (Adobe, 8).
 *
 * Inhalt: 1BITMONOCHROME (BlackIsZero, 1 = weiss), Palette mit 1, 2, 4, 8
 * Bit (ColorMap), 8-Bit-Grau, Grau mit Alpha, RGB, RGBA; Alpha als
 * ExtraSamples = 2 (nicht vormultipliziert). Den Praediktor gibt es nur bei
 * 8 Bit je Probe; das prueft die Werkstatt vorher.
 */
final class TiffSchreiber {

    static final int KACHEL = 64;
    private static final int STREIFEN_BYTES = 8192;

    private TiffSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, Schreiboptionen o) {
        int w = a.breite;
        int h = a.hoehe;
        int spp = a.kanaele();
        int bits = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.LUT ? a.bits : 8;
        int kompr = kompressionsnummer(o.kompression);
        boolean praediktor = o.kompression.equals("LZWHDIFF");

        Ausgabepuffer p = new Ausgabepuffer(w * h * spp / 2 + 1024, false);
        p.text("II").u16(42).u32(0);

        long[] off;
        long[] len;
        int rps = 0;
        if (o.kacheln) {
            int quer = (w + KACHEL - 1) / KACHEL;
            int hoch = (h + KACHEL - 1) / KACHEL;
            off = new long[quer * hoch];
            len = new long[quer * hoch];
            int zeile = (KACHEL * spp * bits + 7) / 8;
            for (int ty = 0; ty < hoch; ty++) {
                for (int tx = 0; tx < quer; tx++) {
                    byte[] roh = new byte[zeile * KACHEL];
                    for (int y = 0; y < KACHEL; y++) {
                        int sy = ty * KACHEL + y;
                        if (sy < h) {
                            packen(a, sy, tx * KACHEL, Math.min(KACHEL, w - tx * KACHEL), bits, roh, y * zeile);
                        }
                    }
                    if (praediktor) {
                        differenzen(roh, KACHEL, zeile, KACHEL, spp);
                    }
                    byte[] d = komprimieren(kompr, roh, zeile);
                    int i = ty * quer + tx;
                    off[i] = p.laenge();
                    len[i] = d.length;
                    p.bytes(d);
                    if ((p.laenge() & 1) != 0) {
                        p.u8(0);
                    }
                }
            }
        } else {
            int zeile = (w * spp * bits + 7) / 8;
            rps = Math.max(1, Math.min(h, STREIFEN_BYTES / Math.max(1, zeile)));
            int anzahl = (h + rps - 1) / rps;
            off = new long[anzahl];
            len = new long[anzahl];
            for (int s = 0; s < anzahl; s++) {
                int zeilen = Math.min(rps, h - s * rps);
                byte[] roh = new byte[zeile * zeilen];
                for (int y = 0; y < zeilen; y++) {
                    packen(a, s * rps + y, 0, w, bits, roh, y * zeile);
                }
                if (praediktor) {
                    differenzen(roh, zeilen, zeile, w, spp);
                }
                byte[] d = komprimieren(kompr, roh, zeile);
                off[s] = p.laenge();
                len[s] = d.length;
                p.bytes(d);
                if ((p.laenge() & 1) != 0) {
                    p.u8(0);
                }
            }
        }

        // Werte, die nicht in den Eintrag passen
        int[] bitsJeProbe = new int[spp];
        java.util.Arrays.fill(bitsJeProbe, bits);
        int bitsPos = spp > 2 ? feldShort(p, bitsJeProbe) : -1;
        int aufloesung = p.laenge();
        p.u32(72).u32(1);
        int farbtabelle = -1;
        if (a.art == Ausgabebild.LUT) {
            int[] pal = a.volle(bits);
            int[] t = new int[3 * pal.length];
            for (int i = 0; i < pal.length; i++) {
                t[i] = ((pal[i] >> 16) & 0xFF) * 257;
                t[pal.length + i] = ((pal[i] >> 8) & 0xFF) * 257;
                t[2 * pal.length + i] = (pal[i] & 0xFF) * 257;
            }
            farbtabelle = feldShort(p, t);
        }
        int offPos = off.length > 1 ? feldLong(p, off) : -1;
        int lenPos = len.length > 1 ? feldLong(p, len) : -1;
        if ((p.laenge() & 1) != 0) {
            p.u8(0);
        }

        // Verzeichnis (Eintraege nach Tag aufsteigend)
        int ifd = p.laenge();
        p.u32An(4, ifd);
        boolean alpha = a.art == Ausgabebild.GRAUA || a.art == Ausgabebild.RGBA;
        int foto = a.art == Ausgabebild.LUT ? 3 : a.art == Ausgabebild.RGB || a.art == Ausgabebild.RGBA ? 2 : 1;
        int eintraege = 12 + (praediktor ? 1 : 0) + (farbtabelle >= 0 ? 1 : 0) + (alpha ? 1 : 0)
                + (o.kacheln ? 2 : 1);
        p.u16(eintraege);
        eintrag(p, 256, 4, 1, w);
        eintrag(p, 257, 4, 1, h);
        if (bitsPos >= 0) {
            eintrag(p, 258, 3, spp, bitsPos);
        } else if (spp == 2) {
            p.u16(258).u16(3).u32(2).u16(bits).u16(bits);
        } else {
            eintrag(p, 258, 3, 1, bits);
        }
        eintrag(p, 259, 3, 1, kompr);
        eintrag(p, 262, 3, 1, foto);
        if (!o.kacheln) {
            eintrag(p, 273, 4, off.length, offPos >= 0 ? offPos : off[0]);
        }
        eintrag(p, 277, 3, 1, spp);
        if (!o.kacheln) {
            eintrag(p, 278, 4, 1, rps);
            eintrag(p, 279, 4, len.length, lenPos >= 0 ? lenPos : len[0]);
        }
        eintrag(p, 282, 5, 1, aufloesung);
        eintrag(p, 283, 5, 1, aufloesung);
        eintrag(p, 284, 3, 1, 1);
        eintrag(p, 296, 3, 1, 2);
        if (praediktor) {
            eintrag(p, 317, 3, 1, 2);
        }
        if (farbtabelle >= 0) {
            eintrag(p, 320, 3, 3 * (1 << bits), farbtabelle);
        }
        if (o.kacheln) {
            eintrag(p, 322, 4, 1, KACHEL);
            eintrag(p, 323, 4, 1, KACHEL);
            eintrag(p, 324, 4, off.length, offPos >= 0 ? offPos : off[0]);
            eintrag(p, 325, 4, len.length, lenPos >= 0 ? lenPos : len[0]);
        }
        if (alpha) {
            eintrag(p, 338, 3, 1, 2);
        }
        p.u32(0);
        return p.fertig();
    }

    static int kompressionsnummer(String k) {
        if (k.equals("PACKBITS")) {
            return 32773;
        }
        if (k.equals("LZW") || k.equals("LZWHDIFF")) {
            return 5;
        }
        if (k.equals("DEFLATE")) {
            return 8;
        }
        return 1;
    }

    /** Ein Eintrag; ein SHORT-Wert steht linksbuendig im Wertfeld. */
    private static void eintrag(Ausgabepuffer p, int tag, int typ, long anzahl, long wert) {
        p.u16(tag).u16(typ).u32(anzahl);
        if (typ == 3 && anzahl == 1) {
            p.u16((int) wert).u16(0);
        } else {
            p.u32(wert);
        }
    }

    private static int feldShort(Ausgabepuffer p, int[] werte) {
        int pos = p.laenge();
        for (int v : werte) {
            p.u16(v);
        }
        return pos;
    }

    private static int feldLong(Ausgabepuffer p, long[] werte) {
        if ((p.laenge() & 1) != 0) {
            p.u8(0);
        }
        int pos = p.laenge();
        for (long v : werte) {
            p.u32(v);
        }
        return pos;
    }

    /** Pixel x0 ... x0+anzahl-1 der Zeile y gepackt ab ziel[basis] (hoechstwertiges Bit zuerst). */
    private static void packen(Ausgabebild a, int y, int x0, int anzahl, int bits, byte[] ziel, int basis) {
        int k = a.kanaele();
        int w = a.breite;
        if (bits == 8) {
            System.arraycopy(a.proben, (y * w + x0) * k, ziel, basis, anzahl * k);
            return;
        }
        for (int x = 0; x < anzahl; x++) {
            int v = a.proben[y * w + x0 + x] & 0xFF;
            int bit = x * bits;
            ziel[basis + (bit >> 3)] |= (byte) (v << (8 - bits - (bit & 7)));
        }
    }

    /** Horizontaler Praediktor (8 Bit je Probe): Differenz zum linken Nachbarn desselben Kanals. */
    private static void differenzen(byte[] d, int zeilen, int zeile, int w, int spp) {
        for (int y = 0; y < zeilen; y++) {
            int b = y * zeile;
            for (int i = w * spp - 1; i >= spp; i--) {
                d[b + i] = (byte) (d[b + i] - d[b + i - spp]);
            }
        }
    }

    private static byte[] komprimieren(int kompr, byte[] roh, int zeile) {
        if (kompr == 32773) {
            Ausgabepuffer p = new Ausgabepuffer(roh.length + roh.length / 64 + 16, false);
            for (int z = 0; z < roh.length; z += zeile) {
                packBits(roh, z, Math.min(zeile, roh.length - z), p);
            }
            return p.fertig();
        }
        if (kompr == 5) {
            return lzw(roh);
        }
        if (kompr == 8) {
            Deflater d = new Deflater(6);
            try {
                d.setInput(roh);
                d.finish();
                Ausgabepuffer p = new Ausgabepuffer(roh.length / 2 + 64, false);
                byte[] puffer = new byte[16384];
                while (!d.finished()) {
                    int n = d.deflate(puffer);
                    p.bytes(puffer, 0, n);
                }
                return p.fertig();
            } finally {
                d.end();
            }
        }
        return roh;
    }

    /** PackBits je Zeile: Laeufe ab 3 gleichen Byte, sonst woertlich (je hoechstens 128). */
    static void packBits(byte[] d, int start, int n, Ausgabepuffer p) {
        int i = start;
        int ende = start + n;
        while (i < ende) {
            int lauf = 1;
            while (i + lauf < ende && lauf < 128 && d[i + lauf] == d[i]) {
                lauf++;
            }
            if (lauf >= 3) {
                p.u8(1 - lauf).u8(d[i]);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < ende && k - i < 128) {
                if (k + 2 < ende && d[k] == d[k + 1] && d[k] == d[k + 2]) {
                    break;
                }
                k++;
            }
            p.u8(k - i - 1).bytes(d, i, k - i);
            i = k;
        }
    }

    /**
     * LZW nach TIFF 6.0, passend zum Dekoder von ORDX (TiffDekoder.lzw):
     * ClearCode am Anfang, Codes ab 9 Bit mit dem hoechstwertigen Bit zuerst.
     * Der Dekoder vergroessert die Breite, sobald sein naechster freier Code
     * 2^n - 1 erreicht; er traegt jeden Code einen Schritt spaeter ein als
     * der Kodierer. Der Kodierer vergroessert deshalb bei 2^n und vor EOI
     * schon bei 2^n - 1. Bei 4094 Eintraegen kommt ein neuer ClearCode.
     */
    static byte[] lzw(byte[] d) {
        Ausgabepuffer p = new Ausgabepuffer(d.length / 2 + 64, false);
        int[] schluessel = new int[16384];
        int[] code = new int[16384];
        long puffer = 0;
        int bits = 0;
        int breite = 9;
        int naechster = 258;
        java.util.Arrays.fill(schluessel, -1);
        // ClearCode
        puffer = (puffer << breite) | 256;
        bits += breite;
        if (d.length == 0) {
            puffer = (puffer << breite) | 257;
            bits += breite;
            return ausgeben(p, puffer, bits, true);
        }
        int wort = d[0] & 0xFF;
        for (int i = 1; i < d.length; i++) {
            int c = d[i] & 0xFF;
            int s = (wort << 8) | c;
            int h = (s * 0x9E3779B1) >>> 18;
            while (schluessel[h] != -1 && schluessel[h] != s) {
                h = (h + 1) & 16383;
            }
            if (schluessel[h] == s) {
                wort = code[h];
                continue;
            }
            puffer = (puffer << breite) | wort;
            bits += breite;
            while (bits >= 8) {
                p.u8((int) (puffer >>> (bits - 8)));
                bits -= 8;
            }
            schluessel[h] = s;
            code[h] = naechster++;
            if (naechster >= (1 << breite) && breite < 12) {
                breite++;
            }
            if (naechster >= 4094) {
                puffer = (puffer << breite) | 256;
                bits += breite;
                while (bits >= 8) {
                    p.u8((int) (puffer >>> (bits - 8)));
                    bits -= 8;
                }
                java.util.Arrays.fill(schluessel, -1);
                breite = 9;
                naechster = 258;
            }
            wort = c;
        }
        puffer = (puffer << breite) | wort;
        bits += breite;
        while (bits >= 8) {
            p.u8((int) (puffer >>> (bits - 8)));
            bits -= 8;
        }
        if (naechster + 1 >= (1 << breite) && breite < 12 && naechster > 258) {
            breite++;
        }
        puffer = (puffer << breite) | 257;
        bits += breite;
        return ausgeben(p, puffer, bits, true);
    }

    private static byte[] ausgeben(Ausgabepuffer p, long puffer, int bits, boolean auffuellen) {
        while (bits >= 8) {
            p.u8((int) (puffer >>> (bits - 8)));
            bits -= 8;
        }
        if (auffuellen && bits > 0) {
            p.u8((int) (puffer << (8 - bits)));
        }
        return p.fertig();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/TiffSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/schreiber/BildSchreiber  (nutzt Format, Art, Ausgabebild, Schreiboptionen, ImageIoSchreiber, BmpSchreiber, TiffSchreiber, NetpbmSchreiber, TgaSchreiber, RasSchreiber)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/schreiber/BildSchreiber" AS
package com.dan.ordx.schreiber;

import com.dan.ordx.Format;
import java.io.IOException;

/**
 * Einstieg der Bildschreiber (ab 0.5.0): ORDX schreibt jedes Bildformat, das
 * es liest. JFIF, PNGF, GIFF und WBMP ueber ImageIO, BMP, TIFF, Netpbm, TGA
 * und Sun Raster mit eigenen Schreibern (Java 8 hat fuer TIFF, Netpbm, TGA
 * und Sun Raster keine, und das RLE4 von ImageIO ist fehlerhaft).
 *
 * Welche Inhaltsformate ein Format aufnimmt, entscheidet die Werkstatt
 * (Inhaltsziel); hier steht, welche Kompressionsformate es gibt.
 * Bewusst if statt switch ueber das Format (README Regel 4).
 */
public final class BildSchreiber {

    private BildSchreiber() {
    }

    /** Schreibt ORDX dieses Format? */
    public static boolean schreibbar(Format f) {
        return f != null && f.art() == com.dan.ordx.Art.BILD;
    }

    /**
     * Kompressionsformate (Kennungen nach Oracle Multimedia), die ORDX fuer
     * dieses Dateiformat schreibt; das erste ist die Vorgabe.
     */
    public static String[] kompressionen(Format f) {
        if (f == Format.JFIF) {
            return new String[] {"JPEG", "JPEG-PROGRESSIVE"};
        }
        if (f == Format.PNGF) {
            return new String[] {"DEFLATE", "DEFLATE-ADAM7"};
        }
        if (f == Format.GIFF) {
            return new String[] {"GIFLZW", "GIFLZW-INTERLACED"};
        }
        if (f == Format.BMPF) {
            return new String[] {"NONE", "BMPRLE"};
        }
        if (f == Format.TIFF) {
            return new String[] {"NONE", "PACKBITS", "LZW", "LZWHDIFF", "DEFLATE"};
        }
        if (f == Format.PBMF || f == Format.PGMF || f == Format.PPMF || f == Format.PNMF) {
            return new String[] {"RAW", "ASCII"};
        }
        if (f == Format.TGAF) {
            return new String[] {"NONE", "TARGARLE"};
        }
        if (f == Format.RASF) {
            return new String[] {"NONE", "SUNRLE"};
        }
        return new String[] {"NONE"};
    }

    /** Gehoert das Kompressionsformat zum Dateiformat? */
    public static boolean passt(Format f, String kompression) {
        for (String k : kompressionen(f)) {
            if (k.equals(kompression)) {
                return true;
            }
        }
        return false;
    }

    public static byte[] schreiben(Ausgabebild a, Format f, Schreiboptionen o) throws IOException {
        if (f == Format.JFIF) {
            return ImageIoSchreiber.schreiben(a, "jpeg", o);
        }
        if (f == Format.PNGF) {
            return ImageIoSchreiber.schreiben(a, "png", o);
        }
        if (f == Format.GIFF) {
            return ImageIoSchreiber.schreiben(a, "gif", o);
        }
        if (f == Format.BMPF) {
            return BmpSchreiber.schreiben(a, o.kompression.equals("BMPRLE"), o.vonOben);
        }
        if (f == Format.WBMP) {
            return ImageIoSchreiber.schreiben(a, "wbmp", o);
        }
        if (f == Format.TIFF) {
            return TiffSchreiber.schreiben(a, o);
        }
        if (f == Format.PBMF || f == Format.PGMF || f == Format.PPMF || f == Format.PNMF) {
            return NetpbmSchreiber.schreiben(a, o.kompression.equals("ASCII"));
        }
        if (f == Format.TGAF) {
            return TgaSchreiber.schreiben(a, o.kompression.equals("TARGARLE"));
        }
        if (f == Format.RASF) {
            return RasSchreiber.schreiben(a, o.kompression.equals("SUNRLE"));
        }
        throw new IOException("Format " + f + " schreibt ORDX nicht");
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/schreiber/BildSchreiber: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/Abtastwerte  (nutzt Quelle, Senke)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/Abtastwerte" AS
package com.dan.ordx.ton;

import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.IOException;

/**
 * Dekodiert Abtastwerte in die Form der Ton-Pruefsumme (Stufe 3c): 16 Bit mit
 * Vorzeichen, Little-Endian, Kanaele verschraenkt - so, wie sie in der Datei
 * aufeinander folgen.
 *
 * Regeln: 16 Bit unveraendert; 8 Bit ohne Vorzeichen (v - 128) * 256; 8 Bit
 * mit Vorzeichen v * 256; mehr als 16 Bit die oberen 16 Bit (arithmetisch
 * geschoben); mu-law und A-law nach G.711 (g711.c, wie FFmpeg); Gleitkomma
 * x * 32768, zur naechsten ganzen Zahl (bei .5 zur geraden), begrenzt auf
 * -32768 ... 32767.
 *
 * Darstellungen als int (README Regel 4: kein switch ueber Enums).
 */
public final class Abtastwerte {

    public static final int KEINE = 0;
    public static final int U8 = 1;
    public static final int S8 = 2;
    public static final int S16LE = 3;
    public static final int S16BE = 4;
    public static final int S24LE = 5;
    public static final int S24BE = 6;
    public static final int S32LE = 7;
    public static final int S32BE = 8;
    public static final int F32LE = 9;
    public static final int F32BE = 10;
    public static final int F64LE = 11;
    public static final int F64BE = 12;
    public static final int ULAW = 13;
    public static final int ALAW = 14;

    private static final int BLOCK = 64 * 1024;
    private static final short[] ULAW_TABELLE = new short[256];
    private static final short[] ALAW_TABELLE = new short[256];

    static {
        for (int i = 0; i < 256; i++) {
            ULAW_TABELLE[i] = (short) ulaw(i);
            ALAW_TABELLE[i] = (short) alaw(i);
        }
    }

    private Abtastwerte() {
    }

    /** Byte je Abtastwert (ein Kanal); 0 fuer KEINE. */
    public static int bytes(int d) {
        if (d == U8 || d == S8 || d == ULAW || d == ALAW) {
            return 1;
        }
        if (d == S16LE || d == S16BE) {
            return 2;
        }
        if (d == S24LE || d == S24BE) {
            return 3;
        }
        if (d == S32LE || d == S32BE || d == F32LE || d == F32BE) {
            return 4;
        }
        if (d == F64LE || d == F64BE) {
            return 8;
        }
        return 0;
    }

    /** G.711 mu-law -> linear (ulaw2linear in g711.c). */
    static int ulaw(int u) {
        u = ~u & 0xFF;
        int t = ((u & 0x0F) << 3) + 0x84;
        t <<= (u & 0x70) >> 4;
        return (u & 0x80) != 0 ? 0x84 - t : t - 0x84;
    }

    /** G.711 A-law -> linear (alaw2linear in g711.c). */
    static int alaw(int a) {
        a = (a ^ 0x55) & 0xFF;
        int t = (a & 0x0F) << 4;
        int seg = (a & 0x70) >> 4;
        if (seg == 0) {
            t += 8;
        } else if (seg == 1) {
            t += 0x108;
        } else {
            t += 0x108;
            t <<= seg - 1;
        }
        return (a & 0x80) != 0 ? t : -t;
    }

    private static int gleit(double x) {
        if (x != x) {
            return 0;
        }
        double v = Math.rint(x * 32768.0);
        if (v > 32767) {
            return 32767;
        }
        if (v < -32768) {
            return -32768;
        }
        return (int) v;
    }

    /**
     * Dekodiert laenge Byte ab start und schreibt die 16-Bit-Werte in die Senke.
     * Ein unvollstaendiger letzter Wert zaehlt nicht.
     *
     * @return geschriebene Byte (2 je Wert)
     */
    public static long dekodieren(Quelle q, long start, long laenge, int d, Senke s) throws IOException {
        int bps = bytes(d);
        if (bps == 0) {
            throw new IllegalArgumentException("Darstellung " + d + " ist nicht dekodierbar");
        }
        long werte = laenge / bps;
        long rest = werte * bps;
        int block = BLOCK / bps * bps;
        byte[] aus = new byte[block / bps * 2];
        long pos = start;
        long ende = start + rest;
        long geschrieben = 0;
        while (pos < ende) {
            int len = (int) Math.min(block, ende - pos);
            byte[] b = q.bytes(pos, len);
            int n = b.length / bps;
            if (n == 0) {
                break;
            }
            umrechnen(b, n, d, aus);
            s.schreiben(aus, 0, 2 * n);
            geschrieben += 2L * n;
            pos += (long) n * bps;
            if (b.length < len) {
                break;
            }
        }
        return geschrieben;
    }

    private static void umrechnen(byte[] b, int n, int d, byte[] aus) {
        if (d == S16LE) {
            System.arraycopy(b, 0, aus, 0, 2 * n);
            return;
        }
        for (int i = 0; i < n; i++) {
            int v;
            if (d == S16BE) {
                v = (b[2 * i] << 8) | (b[2 * i + 1] & 0xFF);
            } else if (d == U8) {
                v = ((b[i] & 0xFF) - 128) << 8;
            } else if (d == S8) {
                v = b[i] << 8;
            } else if (d == ULAW) {
                v = ULAW_TABELLE[b[i] & 0xFF];
            } else if (d == ALAW) {
                v = ALAW_TABELLE[b[i] & 0xFF];
            } else if (d == S24LE) {
                v = (b[3 * i + 2] << 8) | (b[3 * i + 1] & 0xFF);
            } else if (d == S24BE) {
                v = (b[3 * i] << 8) | (b[3 * i + 1] & 0xFF);
            } else if (d == S32LE) {
                v = (b[4 * i + 3] << 8) | (b[4 * i + 2] & 0xFF);
            } else if (d == S32BE) {
                v = (b[4 * i] << 8) | (b[4 * i + 1] & 0xFF);
            } else if (d == F32LE || d == F32BE) {
                int o = 4 * i;
                int bits = d == F32LE
                    ? (b[o] & 0xFF) | (b[o + 1] & 0xFF) << 8 | (b[o + 2] & 0xFF) << 16 | (b[o + 3] & 0xFF) << 24
                    : (b[o + 3] & 0xFF) | (b[o + 2] & 0xFF) << 8 | (b[o + 1] & 0xFF) << 16 | (b[o] & 0xFF) << 24;
                v = gleit(Float.intBitsToFloat(bits));
            } else {
                int o = 8 * i;
                long bits = 0;
                for (int k = 0; k < 8; k++) {
                    int idx = d == F64LE ? o + 7 - k : o + k;
                    bits = (bits << 8) | (b[idx] & 0xFF);
                }
                v = gleit(Double.longBitsToDouble(bits));
            }
            aus[2 * i] = (byte) v;
            aus[2 * i + 1] = (byte) (v >> 8);
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/Abtastwerte: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/film/AtomLeser  (nutzt Meldung, Leser, Abtastwerte, Filmkontext, Filmfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/film/AtomLeser" AS
package com.dan.ordx.film;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.ton.Abtastwerte;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * QuickTime und MP4 (ISO-Basisformat, Big-Endian): Atome mit 32- oder
 * 64-Bit-Laenge; moov mit mvhd, je Spur trak (tkhd, edts, mdia mit mdhd,
 * hdlr und der Beispieltabelle stsd, stts, stsc, stsz, stco/co64), udta mit
 * QuickTime-Texten (\u00a9nam ...) oder iTunes-Metadaten (meta/ilst). mdat darf vor
 * oder hinter moov stehen.
 *
 * Aus stsc, stco/co64 und stsz entsteht die Lage jedes Einzelbilds und jedes
 * Tonblocks; jeder muss in der Datei liegen (sonst FEHLER, F16).
 *
 * Kompression: FourCC aus stsd unveraendert ("jpeg", "raw ", "mp4v" ...), wie
 * bei Oracle. Bildrate aus stts (Zeitbasis/Dauer je Bild), Dauer aus mvhd.
 */
final class AtomLeser {

    private static final int MAX_TIEFE = 12;

    private AtomLeser() {
    }

    /** Eine Spur (trak). */
    static final class Spur {
        String handler;
        long zeitbasis;
        long dauer;
        String format;
        int breite;
        int hoehe;
        int tiefe;
        long hres;
        int esdsObjekttyp = -1;
        int tonVersion;
        int kanaele;
        int bits;
        long rate;
        long bytesJeRahmen;
        long lpcmFlags = -1;
        List<long[]> stts = new ArrayList<long[]>();
        List<long[]> stsc = new ArrayList<long[]>();
        long[] chunks = new long[0];
        long stszGroesse;
        long[] groessen;
        long anzahl;
        int edits;
        /** Stellen fuer Befunde (ab 0.4.1, nur fuer den Beobachter): erste Eintraege von stco/co64 und stsz. */
        long chunksPos = -1;
        int chunksBreite = 4;
        long stszPos = -1;
    }

    /** Zustand des Lesens. */
    static final class Lauf {
        long filmZeitbasis;
        long filmDauer = -1;
        boolean moov;
        final List<Spur> spuren = new ArrayList<Spur>();
        boolean udtaText;
        boolean ilst;
        boolean macRoman;
    }

    static void lesen(Filmkontext k) throws IOException, Filmfehler {
        Leser l = k.leser().bigEndian();
        Lauf lauf = new Lauf();
        long pos = 0;
        long letztesEnde = 0;
        while (pos + 8 <= k.n) {
            l.setzen(pos);
            long groesse = l.u32();
            String typ = l.kennung();
            long kopf = 8;
            if (groesse == 1) {
                groesse = u64(l);
                kopf = 16;
            } else if (groesse == 0) {
                groesse = k.n - pos;
            }
            if (groesse < kopf || !k.kennung(pos + 4)) {
                if (lauf.moov) {
                    k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos
                                + " (uebergangen)");
                    break;
                }
                throw new Filmfehler(Meldung.FILM_STRUKTUR, "Atom an Stelle " + pos + " ungueltig").bei(pos);
            }
            long ende = pos + groesse;
            if (k.beobachtet()) {
                melden(k, 0, typ, pos, groesse, (int) kopf);
            }
            if (ende > k.n) {
                if (typ.equals("moov")) {
                    throw new Filmfehler(Meldung.FILM_KOPF, "moov reicht ueber das Dateiende").bei(pos);
                }
                k.befundBei(pos, Meldung.CONTAINER_LAENGE, "Atom '" + typ + "' reicht " + (ende - k.n)
                         + " Byte ueber das Dateiende");
            }
            if (typ.equals("moov")) {
                lauf.moov = true;
                moov(k, l, lauf, pos + kopf, Math.min(ende, k.n));
            }
            letztesEnde = Math.min(ende, k.n);
            pos = ende;
        }
        if (!lauf.moov) {
            throw new Filmfehler(Meldung.FILM_KOPF, "moov fehlt");
        }
        k.kopfGelesen = true;
        auswerten(k, lauf);
        if (k.beobachtet()) {
            for (int i = 0; i < k.bilder.size(); i++) {
                long[] b = k.bilder.get(i);
                k.block(1, "Bild " + (i + 1), b[0], b[1], 0, "Einzelbild " + (i + 1) + ", " + b[1] + " Byte");
            }
            for (int i = 0; i < k.tonBloecke.size(); i++) {
                long[] b = k.tonBloecke.get(i);
                k.block(1, "Ton " + (i + 1), b[0], b[1], 0, "Tonblock " + (i + 1) + ", " + b[1] + " Byte");
            }
        }
    }

    private static long u64(Leser l) throws IOException {
        long hi = l.u32();
        long lo = l.u32();
        return hi << 32 | lo;
    }

    /** Kinder eines Containers: {Position Inhalt, Ende, Kennung als long} je Atom. */
    private static List<Object[]> kinder(Filmkontext k, Leser l, long start, long ende, int ebene)
            throws IOException {
        List<Object[]> liste = new ArrayList<Object[]>();
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            long groesse = l.u32();
            String typ = l.kennung();
            long kopf = 8;
            if (groesse == 1) {
                groesse = u64(l);
                kopf = 16;
            } else if (groesse == 0) {
                groesse = ende - pos;
            }
            if (groesse < kopf || pos + groesse > ende) {
                k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "Atom '" + typ + "' an Stelle " + pos
                         + " passt nicht in den umgebenden Block (uebergangen)");
                break;
            }
            if (ebene >= 0 && k.beobachtet()) {
                melden(k, ebene, typ, pos, groesse, (int) kopf);
            }
            liste.add(new Object[] {typ, pos + kopf, pos + groesse});
            pos += groesse;
        }
        return liste;
    }

    private static void moov(Filmkontext k, Leser l, Lauf lauf, long start, long ende) throws IOException {
        for (Object[] a : kinder(k, l, start, ende, 1)) {
            String typ = (String) a[0];
            long s = (Long) a[1];
            long e = (Long) a[2];
            if (typ.equals("mvhd")) {
                l.setzen(s);
                int version = l.u8();
                l.ueberspringen(3);
                if (version == 1) {
                    l.ueberspringen(16);
                    lauf.filmZeitbasis = l.u32();
                    lauf.filmDauer = u64(l);
                } else {
                    l.ueberspringen(8);
                    lauf.filmZeitbasis = l.u32();
                    lauf.filmDauer = l.u32();
                }
            } else if (typ.equals("trak")) {
                Spur sp = new Spur();
                trak(k, l, lauf, sp, s, e, 0);
                lauf.spuren.add(sp);
            } else if (typ.equals("udta")) {
                udta(k, l, lauf, s, e, 2);
            } else if (typ.equals("meta")) {
                meta(k, l, lauf, s, e, 2);
            }
        }
    }

    /** trak und seine Unterbloecke (mdia, minf, stbl) rekursiv. */
    private static void trak(Filmkontext k, Leser l, Lauf lauf, Spur sp, long start, long ende, int tiefe)
            throws IOException {
        if (tiefe > MAX_TIEFE) {
            return;
        }
        for (Object[] a : kinder(k, l, start, ende, 2 + tiefe)) {
            String typ = (String) a[0];
            long s = (Long) a[1];
            long e = (Long) a[2];
            if (typ.equals("mdia") || typ.equals("minf") || typ.equals("stbl") || typ.equals("edts")) {
                trak(k, l, lauf, sp, s, e, tiefe + 1);
            } else if (typ.equals("tkhd")) {
                l.setzen(s);
                int version = l.u8();
                l.ueberspringen(3 + (version == 1 ? 32 : 20) + 8 + 8 + 36);
                if (l.pos() + 8 <= e) {
                    if (sp.breite == 0) {
                        sp.breite = (int) (l.u32() >> 16);
                        sp.hoehe = (int) (l.u32() >> 16);
                    }
                }
            } else if (typ.equals("elst")) {
                l.setzen(s + 4);
                sp.edits = (int) l.u32();
            } else if (typ.equals("mdhd")) {
                l.setzen(s);
                int version = l.u8();
                l.ueberspringen(3);
                if (version == 1) {
                    l.ueberspringen(16);
                    sp.zeitbasis = l.u32();
                    sp.dauer = u64(l);
                } else {
                    l.ueberspringen(8);
                    sp.zeitbasis = l.u32();
                    sp.dauer = l.u32();
                }
            } else if (typ.equals("hdlr")) {
                l.setzen(s + 8);
                String h = l.kennung();
                if (sp.handler == null || !sp.handler.equals("vide") && !sp.handler.equals("soun")) {
                    sp.handler = h;
                }
            } else if (typ.equals("stsd")) {
                stsd(k, l, sp, s, e, 3 + tiefe);
            } else if (typ.equals("stts")) {
                l.setzen(s + 4);
                long m = l.u32();
                for (long i = 0; i < m && l.pos() + 8 <= e; i++) {
                    sp.stts.add(new long[] {l.u32(), l.u32()});
                }
            } else if (typ.equals("stsc")) {
                l.setzen(s + 4);
                long m = l.u32();
                for (long i = 0; i < m && l.pos() + 12 <= e; i++) {
                    sp.stsc.add(new long[] {l.u32(), l.u32(), l.u32()});
                }
            } else if (typ.equals("stsz")) {
                sp.stszPos = s - 8;
                l.setzen(s + 4);
                sp.stszGroesse = l.u32();
                sp.anzahl = l.u32();
                if (sp.stszGroesse == 0) {
                    int m = (int) Math.min(sp.anzahl, (e - l.pos()) / 4);
                    sp.groessen = new long[m];
                    for (int i = 0; i < m; i++) {
                        sp.groessen[i] = l.u32();
                    }
                }
            } else if (typ.equals("stco") || typ.equals("co64")) {
                l.setzen(s + 4);
                int breite = typ.equals("co64") ? 8 : 4;
                sp.chunksPos = s + 8;
                sp.chunksBreite = breite;
                int m = (int) Math.min(l.u32(), (e - l.pos()) / breite);
                sp.chunks = new long[m];
                for (int i = 0; i < m; i++) {
                    sp.chunks[i] = breite == 8 ? u64(l) : l.u32();
                }
            } else if (typ.equals("udta")) {
                udta(k, l, lauf, s, e, 3 + tiefe);
            }
        }
    }

    /** Erste Beschreibung in stsd (Bild oder Ton). */
    private static void stsd(Filmkontext k, Leser l, Spur sp, long start, long ende, int ebene) throws IOException {
        l.setzen(start + 4);
        long m = l.u32();
        if (m < 1 || l.pos() + 16 > ende) {
            return;
        }
        long epos = l.pos();
        long egroesse = l.u32();
        sp.format = l.kennung();
        long eEnde = Math.min(epos + egroesse, ende);
        if (k.beobachtet()) {
            k.block(ebene, "'" + sp.format + "'", epos, egroesse, 8, "Beschreibung: " + ("vide".equals(sp.handler)
                    ? "Bildformat" : "soun".equals(sp.handler) ? "Tonformat" : "Format") + " '" + sp.format + "'");
        }
        l.setzen(epos + 16);
        if ("vide".equals(sp.handler)) {
            if (epos + 86 > eEnde) {
                return;
            }
            l.ueberspringen(16);
            sp.breite = l.u16();
            sp.hoehe = l.u16();
            sp.hres = l.u32();
            l.u32();
            l.u32();
            l.u16();
            l.ueberspringen(32);
            sp.tiefe = l.u16();
            l.u16();
            // Unteratome der Bildbeschreibung (esds fuer mp4v)
            for (Object[] a : kinder(k, l, epos + 86, eEnde, ebene + 1)) {
                if ("esds".equals(a[0])) {
                    sp.esdsObjekttyp = objekttyp(k.q.bytes((Long) a[1], (int) Math.min((Long) a[2] - (Long) a[1], 256)));
                }
            }
        } else if ("soun".equals(sp.handler)) {
            if (epos + 36 > eEnde) {
                return;
            }
            sp.tonVersion = l.u16();
            l.u16();
            l.u32();
            sp.kanaele = l.u16();
            sp.bits = l.u16();
            l.u16();
            l.u16();
            sp.rate = l.u32() >> 16;
            if (sp.tonVersion == 1 && l.pos() + 16 <= eEnde) {
                l.u32();
                l.u32();
                sp.bytesJeRahmen = l.u32();
            } else if (sp.tonVersion == 2 && l.pos() + 36 <= eEnde) {
                l.u32();
                sp.rate = Math.round(Double.longBitsToDouble(u64(l)));
                sp.kanaele = (int) l.u32();
                l.u32();
                sp.bits = (int) l.u32();
                sp.lpcmFlags = l.u32();
                sp.bytesJeRahmen = l.u32();
            }
        }
    }

    /** objectTypeIndication aus einem esds-Atom (ES_Descriptor -> DecoderConfigDescriptor). */
    private static int objekttyp(byte[] b) {
        int p = 4;
        while (p < b.length) {
            int tag = b[p++] & 0xFF;
            int len = 0;
            for (int i = 0; i < 4 && p < b.length; i++) {
                int c = b[p++] & 0xFF;
                len = (len << 7) | (c & 0x7F);
                if ((c & 0x80) == 0) {
                    break;
                }
            }
            if (tag == 0x03) {
                if (p + 3 > b.length) {
                    return -1;
                }
                int flags = b[p + 2] & 0xFF;
                p += 3;
                if ((flags & 0x80) != 0) {
                    p += 2;
                }
                if ((flags & 0x40) != 0 && p < b.length) {
                    p += 1 + (b[p] & 0xFF);
                }
                if ((flags & 0x20) != 0) {
                    p += 2;
                }
            } else if (tag == 0x04) {
                return p < b.length ? b[p] & 0xFF : -1;
            } else {
                p += len;
            }
        }
        return -1;
    }

    /** udta: QuickTime-Texte (\u00a9xxx) und meta/ilst. */
    private static void udta(Filmkontext k, Leser l, Lauf lauf, long start, long ende, int ebene)
            throws IOException {
        for (Object[] a : kinder(k, l, start, ende, ebene)) {
            String typ = (String) a[0];
            long s = (Long) a[1];
            long e = (Long) a[2];
            if (typ.equals("meta")) {
                meta(k, l, lauf, s, e, ebene + 1);
            } else if (typ.charAt(0) == '\u00a9' && e - s >= 4) {
                byte[] b = k.q.bytes(s, (int) Math.min(e - s, 1 << 16));
                int p = 0;
                while (p + 4 <= b.length) {
                    int len = ((b[p] & 0xFF) << 8) | (b[p + 1] & 0xFF);
                    int sprache = ((b[p + 2] & 0xFF) << 8) | (b[p + 3] & 0xFF);
                    if (p + 4 + len > b.length) {
                        k.befundBei(s + p, Meldung.FILM_METADATEN, "Text in '" + typ + "' reicht ueber das Atomende");
                        break;
                    }
                    byte[] t = java.util.Arrays.copyOfRange(b, p + 4, p + 4 + len);
                    boolean mac = sprache < 0x400 && sprache != 0;
                    lauf.macRoman |= mac;
                    String text = mac ? macRoman(t) : new String(t, StandardCharsets.UTF_8);
                    feld(k, lauf, "QT-UDTA", typ, text.trim());
                    lauf.udtaText = true;
                    p += 4 + len;
                }
            }
        }
    }

    /** meta (mit oder ohne Versionsfeld) mit hdlr und ilst. */
    private static void meta(Filmkontext k, Leser l, Lauf lauf, long start, long ende, int ebene)
            throws IOException {
        long s = start;
        l.setzen(start + 4);
        if (start + 8 <= ende && !l.kennung().equals("hdlr")) {
            s = start + 4;               // Full-Box (ISO): Version und Flags
        }
        for (Object[] a : kinder(k, l, s, ende, ebene)) {
            if (!"ilst".equals(a[0])) {
                continue;
            }
            for (Object[] item : kinder(k, l, (Long) a[1], (Long) a[2], ebene + 1)) {
                for (Object[] d : kinder(k, l, (Long) item[1], (Long) item[2], ebene + 2)) {
                    if (!"data".equals(d[0]) || (Long) d[2] - (Long) d[1] < 8) {
                        continue;
                    }
                    long ds = (Long) d[1];
                    l.setzen(ds);
                    long typNr = l.u32() & 0xFFFFFF;
                    byte[] t = k.q.bytes(ds + 8, (int) Math.min((Long) d[2] - ds - 8, 1 << 16));
                    if (typNr == 1) {
                        feld(k, lauf, "MP4-ILST", (String) item[0], new String(t, StandardCharsets.UTF_8).trim());
                        lauf.ilst = true;
                    }
                }
            }
        }
    }

    private static String name(String typ) {
        String[][] n = {{"nam", "titel"}, {"ART", "kuenstler"}, {"alb", "album"}, {"cmt", "kommentar"},
            {"day", "datum"}, {"xyz", "ort"}, {"key", "schlagworte"}, {"cpy", "rechte"}, {"swr", "software"},
            {"too", "software"}, {"des", "beschreibung"}, {"gen", "genre"}, {"wrt", "autor"}};
        String kurz = typ.length() == 4 ? typ.substring(1) : typ;
        for (String[] e : n) {
            if (e[0].equals(kurz)) {
                return e[1];
            }
        }
        return null;
    }

    private static void feld(Filmkontext k, Lauf lauf, String quelle, String typ, String text) {
        String id = typ.charAt(0) == '\u00a9' ? "(c)" + typ.substring(1) : typ;
        k.e.metadatum(quelle, id, name(typ), text);
        if (typ.endsWith("xyz")) {
            k.gps = true;
            String[] g = iso6709(text);
            if (g != null) {
                k.e.metadatum(quelle, id, "breite", g[0]);
                k.e.metadatum(quelle, id, "laenge", g[1]);
            }
        }
    }

    /** Ort nach ISO 6709 (+54.1270+008.8590/): Breite und Laenge als Text, null wenn nicht lesbar. */
    static String[] iso6709(String s) {
        java.util.regex.Matcher m = java.util.regex.Pattern
            .compile("^([+-]\\d+(?:\\.\\d+)?)([+-]\\d+(?:\\.\\d+)?)").matcher(s.trim());
        if (!m.find()) {
            return null;
        }
        return new String[] {m.group(1), m.group(2)};
    }

    /** Mac Roman (QuickTime-Texte mit Mac-Sprachcode): Bereich 0x80-0xFF ueber eine Tabelle. */
    private static String macRoman(byte[] b) {
        String hoch = "\u00c4\u00c5\u00c7\u00c9\u00d1\u00d6\u00dc\u00e1\u00e0\u00e2\u00e4\u00e3\u00e5\u00e7\u00e9"
            + "\u00e8\u00ea\u00eb\u00ed\u00ec\u00ee\u00ef\u00f1\u00f3\u00f2\u00f4\u00f6\u00f5\u00fa\u00f9\u00fb"
            + "\u00fc\u2020\u00b0\u00a2\u00a3\u00a7\u2022\u00b6\u00df\u00ae\u00a9\u2122\u00b4\u00a8\u2260\u00c6"
            + "\u00d8\u221e\u00b1\u2264\u2265\u00a5\u00b5\u2202\u2211\u220f\u03c0\u222b\u00aa\u00ba\u03a9\u00e6"
            + "\u00f8\u00bf\u00a1\u00ac\u221a\u0192\u2248\u2206\u00ab\u00bb\u2026\u00a0\u00c0\u00c3\u00d5\u0152"
            + "\u0153\u2013\u2014\u201c\u201d\u2018\u2019\u00f7\u25ca\u00ff\u0178\u2044\u20ac\u2039\u203a\ufb01"
            + "\ufb02\u2021\u00b7\u201a\u201e\u2030\u00c2\u00ca\u00c1\u00cb\u00c8\u00cd\u00ce\u00cf\u00cc\u00d3"
            + "\u00d4\uf8ff\u00d2\u00da\u00db\u00d9\u0131\u02c6\u02dc\u00af\u02d8\u02d9\u02da\u00b8\u02dd\u02db"
            + "\u02c7";
        StringBuilder sb = new StringBuilder(b.length);
        for (byte x : b) {
            int c = x & 0xFF;
            sb.append(c < 0x80 ? (char) c : hoch.charAt(c - 0x80));
        }
        return sb.toString();
    }

    // ------------------------------------------------------------ Auswerten

~');
  teil(q'~    /** Werte je Block (chunk) aus stsc. */
    private static long werteJeBlock(Spur sp, int block) {
        long w = 0;
        for (long[] e : sp.stsc) {
            if (e[0] <= block) {
                w = e[1];
            } else {
                break;
            }
        }
        return w;
    }

    /**
     * Lage aller Samples einer Spur: bei Bildspuren je Sample, bei Tonspuren
     * je Block (zusammenhaengend). Wirft, wenn ein Block hinter dem Dateiende endet.
     */
    private static List<long[]> lage(Filmkontext k, Spur sp, boolean jeSample, long rahmenBytes)
            throws Filmfehler {
        List<long[]> l = new ArrayList<long[]>();
        long sample = 0;
        for (int c = 0; c < sp.chunks.length && sample < sp.anzahl; c++) {
            long w = werteJeBlock(sp, c + 1);
            long pos = sp.chunks[c];
            long blockStart = pos;
            for (long i = 0; i < w && sample < sp.anzahl; i++) {
                long g = sp.stszGroesse != 0 ? sp.stszGroesse : sample < sp.groessen.length
                         ? sp.groessen[(int) sample] : 0;
                if (rahmenBytes > 0 && sp.stszGroesse == 1) {
                    g = rahmenBytes;
                }
                if (jeSample) {
                    l.add(new long[] {pos, g});
                }
                pos += g;
                sample++;
            }
            if (!jeSample) {
                l.add(new long[] {blockStart, pos - blockStart});
            }
            if (pos > k.n) {
                throw new Filmfehler(Meldung.VERWEIS_HINTER_ENDE, "Spur '" + sp.handler + "', Block " + (c + 1)
                                     + " endet bei Byte " + pos + ", Datei hat " + k.n + " Byte")
                    .bei(sp.chunksPos < 0 ? -1 : sp.chunksPos + (long) c * sp.chunksBreite);
            }
        }
        if (sample < sp.anzahl) {
            k.befundBei(sp.stszPos, Meldung.FILM_KOPF_ABWEICHUNG, "Spur '" + sp.handler + "': stsz nennt " + sp.anzahl
                     + " Samples, die Bloecke fassen " + sample);
        }
        return l;
    }

    private static void auswerten(Filmkontext k, Lauf lauf) throws Filmfehler {
        Spur bild = null;
        Spur ton = null;
        for (Spur s : lauf.spuren) {
            if ("vide".equals(s.handler) && bild == null) {
                bild = s;
            } else if ("soun".equals(s.handler) && ton == null) {
                ton = s;
            }
        }
        // Metadaten
        if (lauf.ilst) {
            k.metadaten = "MP4-ILST";
        } else if (lauf.udtaText) {
            k.metadaten = "QT-UDTA";
        }
        if (k.metadaten != null) {
            // QuickTime-Texte mit ISO-Sprachcode und iTunes-Daten vom Typ 1 sind UTF-8
            k.zeichensatz = lauf.macRoman ? "x-MacRoman" : "UTF-8";
        }

        // Dauer: mvhd, sonst die erste Spur
        if (lauf.filmDauer >= 0 && lauf.filmZeitbasis > 0) {
            k.dauerZaehler = lauf.filmDauer;
            k.dauerNenner = lauf.filmZeitbasis;
        } else if (bild != null && bild.zeitbasis > 0) {
            k.dauerZaehler = bild.dauer;
            k.dauerNenner = bild.zeitbasis;
        }

        if (bild != null) {
            k.bildspur = true;
            k.kompression = bild.format;
            k.breite = bild.breite;
            k.hoehe = bild.hoehe;
            int tiefe = bild.tiefe > 32 ? bild.tiefe - 32 : bild.tiefe;
            k.farbtiefe = bild.tiefe;
            k.farben = Filmkontext.farbenAus(tiefe);
            k.aufloesung = bild.hres > 0 ? Integer.valueOf((int) (bild.hres >> 16)) : null;
            List<long[]> b = lage(k, bild, true, 0);
            k.bilder.addAll(b);
            for (long[] x : b) {
                k.nutzBytes += x[1];
            }
            if (bild.stts.size() == 1 && bild.stts.get(0)[1] > 0) {
                k.rate = bild.zeitbasis;
                k.scale = bild.stts.get(0)[1];
            } else if (bild.dauer > 0) {
                k.rate = (long) k.bilder.size() * bild.zeitbasis;
                k.scale = bild.dauer;
            }
            String f = bild.format == null ? "" : bild.format;
            if (f.equals("jpeg") || f.equals("mjpa") || f.equals("mp4v") && bild.esdsObjekttyp == 0x6C) {
                k.bildDekoder = Filmkontext.JPEG;
            } else if (f.equals("raw ") && bild.tiefe == 24) {
                k.bildDekoder = Filmkontext.RAW;
            } else {
                k.ohneBildDekoder = "Kompression '" + f + "'"
                    + (bild.esdsObjekttyp >= 0 ? " (Objekttyp 0x" + Integer.toHexString(bild.esdsObjekttyp) + ")" : "")
                    + " hat keinen Dekoder in ORDX";
            }
        }
        if (ton != null) {
            k.ton = true;
            String f = ton.format == null ? "    " : ton.format;
            String fl = f.toLowerCase(Locale.ROOT);
            k.tonKanaele = ton.kanaele;
            k.tonRate = ton.rate;
            k.tonBits = ton.bits > 0 ? Integer.valueOf(ton.bits) : null;
            k.tonKompression = f.trim().toUpperCase(Locale.ROOT);
            int bytes = (ton.bits + 7) / 8;
            int d = Abtastwerte.KEINE;
            if (fl.equals("twos") || fl.equals("none")) {
                k.tonKodierung = "PCM_SIGNED";
                d = bytes == 1 ? Abtastwerte.S8 : bytes == 2 ? Abtastwerte.S16BE : bytes == 3 ? Abtastwerte.S24BE
                    : bytes == 4 ? Abtastwerte.S32BE : Abtastwerte.KEINE;
            } else if (fl.equals("sowt")) {
                k.tonKodierung = "PCM_SIGNED";
                d = bytes == 2 ? Abtastwerte.S16LE : bytes == 3 ? Abtastwerte.S24LE : bytes == 4 ? Abtastwerte.S32LE
                    : Abtastwerte.KEINE;
            } else if (fl.equals("raw ")) {
                k.tonKodierung = "PCM_UNSIGNED";
                d = Abtastwerte.U8;
                bytes = 1;
            } else if (fl.equals("in24")) {
                k.tonKodierung = "PCM_SIGNED";
                d = Abtastwerte.S24BE;
                bytes = 3;
            } else if (fl.equals("in32")) {
                k.tonKodierung = "PCM_SIGNED";
                d = Abtastwerte.S32BE;
                bytes = 4;
            } else if (fl.equals("fl32")) {
                k.tonKodierung = "PCM_FLOAT";
                d = Abtastwerte.F32BE;
                bytes = 4;
            } else if (fl.equals("fl64")) {
                k.tonKodierung = "PCM_FLOAT";
                d = Abtastwerte.F64BE;
                bytes = 8;
            } else if (fl.equals("ulaw")) {
                k.tonKodierung = "ULAW";
                d = Abtastwerte.ULAW;
                bytes = 1;
                k.tonBits = 8;
            } else if (fl.equals("alaw")) {
                k.tonKodierung = "ALAW";
                d = Abtastwerte.ALAW;
                bytes = 1;
                k.tonBits = 8;
            } else if (fl.equals("lpcm") && ton.lpcmFlags >= 0) {
                boolean gleit = (ton.lpcmFlags & 1) != 0;
                boolean gross = (ton.lpcmFlags & 2) != 0;
                k.tonKodierung = gleit ? "PCM_FLOAT" : "PCM_SIGNED";
                if (gleit) {
                    d = bytes == 4 ? (gross ? Abtastwerte.F32BE : Abtastwerte.F32LE)
                        : bytes == 8 ? (gross ? Abtastwerte.F64BE : Abtastwerte.F64LE) : Abtastwerte.KEINE;
                } else {
                    d = bytes == 2 ? (gross ? Abtastwerte.S16BE : Abtastwerte.S16LE)
                        : bytes == 3 ? (gross ? Abtastwerte.S24BE : Abtastwerte.S24LE)
                        : bytes == 4 ? (gross ? Abtastwerte.S32BE : Abtastwerte.S32LE) : Abtastwerte.KEINE;
                }
            }
            k.tonDarstellung = d;
            if (d == Abtastwerte.KEINE) {
                k.ohneTonDekoder = "Tonformat '" + f + "' hat keinen Dekoder in ORDX";
            }
            long rahmen = d != Abtastwerte.KEINE ? (long) bytes * Math.max(1, ton.kanaele) : 0;
            if (ton.bytesJeRahmen > 0 && d != Abtastwerte.KEINE) {
                rahmen = ton.bytesJeRahmen;
            }
            List<long[]> bloecke = lage(k, ton, false, rahmen);
            k.tonBloecke.addAll(bloecke);
            for (long[] x : bloecke) {
                k.nutzBytes += x[1];
            }
            if (ton.zeitbasis > 0 && ton.rate > 0) {
                k.tonWerte = ton.dauer * ton.rate / ton.zeitbasis;
            }
        }
        if (bild == null && ton == null) {
            throw new Filmfehler(Meldung.FILM_KOPF, "weder Bild- noch Tonspur");
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Meldet ein Atom mit kurzem Text. */
    private static void melden(Filmkontext k, int ebene, String typ, long pos, long groesse, int kopf)
            throws IOException {
        String text;
        if (typ.equals("ftyp") && groesse >= 16 && pos + 16 <= k.n) {
            byte[] b = k.q.bytes(pos + 8, 4);
            text = "Dateityp '" + new String(b, StandardCharsets.ISO_8859_1) + "'";
        } else if (typ.equals("moov")) {
            text = "Filmkopf (alle Spuren)";
        } else if (typ.equals("mdat")) {
            text = "Film- und Tondaten";
        } else if (typ.equals("free") || typ.equals("skip") || typ.equals("wide")) {
            text = "Freiraum";
        } else if (typ.equals("mvhd")) {
            text = "Filmkopf: Zeitbasis und Dauer";
        } else if (typ.equals("trak")) {
            text = "Spur";
        } else if (typ.equals("tkhd")) {
            text = "Spurkopf";
        } else if (typ.equals("edts") || typ.equals("elst")) {
            text = "Schnittliste";
        } else if (typ.equals("mdia")) {
            text = "Medium der Spur";
        } else if (typ.equals("mdhd")) {
            text = "Medienkopf: Zeitbasis und Dauer";
        } else if (typ.equals("hdlr") && pos + kopf + 12 <= k.n) {
            byte[] b = k.q.bytes(pos + kopf + 8, 4);
            String h = new String(b, StandardCharsets.ISO_8859_1);
            text = "Art '" + h + "'" + (h.equals("vide") ? " (Bild)" : h.equals("soun") ? " (Ton)" : "");
        } else if (typ.equals("minf")) {
            text = "Medieninformation";
        } else if (typ.equals("vmhd") || typ.equals("smhd") || typ.equals("gmhd")) {
            text = "Medienkopf der Art";
        } else if (typ.equals("dinf") || typ.equals("dref")) {
            text = "Datenverweis";
        } else if (typ.equals("stbl")) {
            text = "Beispieltabelle";
        } else if (typ.equals("stsd")) {
            text = "Beschreibungen";
        } else if (typ.equals("stts")) {
            text = "Dauer je Sample";
        } else if (typ.equals("stsc")) {
            text = "Samples je Block";
        } else if (typ.equals("stsz")) {
            text = "Gr\u00f6\u00dfe je Sample";
        } else if (typ.equals("stco")) {
            text = "Lage der Bl\u00f6cke (32 Bit)";
        } else if (typ.equals("co64")) {
            text = "Lage der Bl\u00f6cke (64 Bit)";
        } else if (typ.equals("stss")) {
            text = "Schl\u00fcsselbilder";
        } else if (typ.equals("udta")) {
            text = "Benutzerdaten";
        } else if (typ.equals("meta")) {
            text = "Metadaten";
        } else if (typ.equals("ilst")) {
            text = "iTunes-Metadaten";
        } else if (typ.equals("data")) {
            text = "Wert";
        } else if (typ.equals("esds")) {
            text = "MPEG-4-Beschreibung";
        } else if (typ.charAt(0) == '\u00a9') {
            String n = name(typ);
            text = "Text" + (n == null ? "" : " (" + n + ")");
        } else {
            text = null;
        }
        k.block(ebene, typ, pos, groesse, kopf, text);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/film/AtomLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/Feldtext
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/Feldtext" AS
package com.dan.ordx.ton;

import java.nio.charset.Charset;
import java.util.List;

/**
 * Text in Metadatenfeldern (RIFF-INFO, AU-Anmerkung, AIFF-Textbloecke,
 * QuickTime-Benutzerdaten): Zeichensatz bestimmen und dekodieren.
 *
 * Regel: gueltiges UTF-8 mit Mehrbytezeichen ist UTF-8; Byte 0x80-0x9F spricht
 * fuer windows-1252; andere Byte ueber 0x7F fuer ISO-8859-1; reines ASCII
 * ergibt die Vorgabe des Formats (RIFF-INFO: ISO-8859-1 laut Spezifikation,
 * AIFF: US-ASCII, AU: US-ASCII).
 */
public final class Feldtext {

    private Feldtext() {
    }

    /** Zeichensatz aller Felder zusammen; null ohne Felder. */
    public static String erkennen(List<byte[]> texte, String beiAscii) {
        if (texte.isEmpty()) {
            return null;
        }
        boolean hoch = false;
        boolean c1 = false;
        boolean utf8 = true;
        boolean mehrbyte = false;
        for (byte[] t : texte) {
            int i = 0;
            while (i < t.length) {
                int c = t[i] & 0xFF;
                if (c < 0x80) {
                    i++;
                    continue;
                }
                hoch = true;
                if (c >= 0x80 && c <= 0x9F) {
                    c1 = true;
                }
                int folge = c >= 0xF0 && c <= 0xF4 ? 3 : c >= 0xE0 ? 2 : c >= 0xC2 && c <= 0xDF ? 1 : -1;
                if (folge < 0 || i + folge >= t.length) {
                    utf8 = false;
                    i++;
                    continue;
                }
                boolean ok = true;
                for (int k = 1; k <= folge; k++) {
                    if ((t[i + k] & 0xC0) != 0x80) {
                        ok = false;
                    }
                }
                if (ok) {
                    mehrbyte = true;
                    i += folge + 1;
                } else {
                    utf8 = false;
                    i++;
                }
            }
        }
        if (!hoch) {
            return beiAscii;
        }
        if (utf8 && mehrbyte) {
            return "UTF-8";
        }
        return c1 ? "windows-1252" : "ISO-8859-1";
    }

    /** Dekodiert und schneidet abschliessende Nullbyte und Leerraum ab. */
    public static String dekodieren(byte[] b, int off, int len, String zeichensatz) {
        int ende = off + len;
        while (ende > off && (b[ende - 1] == 0 || b[ende - 1] == ' ' || b[ende - 1] == '\n'
                || b[ende - 1] == '\r')) {
            ende--;
        }
        Charset cs;
        try {
            cs = Charset.forName(zeichensatz == null ? "ISO-8859-1" : zeichensatz);
        } catch (RuntimeException e) {
            cs = Charset.forName("ISO-8859-1");
        }
        return new String(b, off, ende - off, cs);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/Feldtext: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/RiffInfo  (nutzt Ergebnis, Feldtext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/RiffInfo" AS
package com.dan.ordx.ton;

import com.dan.ordx.Ergebnis;
import java.util.ArrayList;
import java.util.List;

/**
 * Liest einen LIST/INFO-Block (WAV und AVI): Unterbloecke mit Kennung,
 * Laenge und nullterminiertem Text. Der Zeichensatz gilt fuer alle Felder
 * (Feldtext; ohne Byte ueber 0x7F: ISO-8859-1 laut RIFF-Spezifikation).
 */
public final class RiffInfo {

    public static final String QUELLE = "RIFF-INFO";

    private static final String[][] NAMEN = {
        {"INAM", "titel"}, {"IART", "kuenstler"}, {"IPRD", "album"}, {"ICMT", "kommentar"},
        {"ICRD", "datum"}, {"IKEY", "schlagworte"}, {"ICOP", "rechte"}, {"ISFT", "software"},
        {"IGNR", "genre"}, {"ISBJ", "thema"}, {"ISRC", "quelle"}, {"IENG", "ingenieur"},
        {"ITCH", "techniker"}, {"ILNG", "sprache"}, {"IMED", "medium"}, {"ICMS", "auftraggeber"},
        {"ISRF", "quellform"}, {"IDIT", "digitalisiert"}, {"ITRK", "titelnummer"}, {"IPRT", "teil"}
    };

    /** Ergebnis des Lesens: Zeichensatz der Felder, Anzahl, Problem (oder null). */
    public static final class Info {
        public final String zeichensatz;
        public final int felder;
        public final String problem;

        Info(String zeichensatz, int felder, String problem) {
            this.zeichensatz = zeichensatz;
            this.felder = felder;
            this.problem = problem;
        }
    }

    private RiffInfo() {
    }

    /**
     * Meldet die Felder eines LIST/INFO-Blocks an den Beobachter (ab 0.4.1):
     * b wie bei lesen (ab off das erste Feld), basis = Lage von b[0] in der Datei.
     */
    public static void bloecke(Ergebnis e, byte[] b, int off, long basis, int ebene) {
        if (!e.beobachtet()) {
            return;
        }
        List<byte[]> texte = new ArrayList<byte[]>();
        List<int[]> felder = new ArrayList<int[]>();
        int p = off;
        while (p + 8 <= b.length && kennung(b, p)) {
            long len = (b[p + 4] & 0xFFL) | (b[p + 5] & 0xFFL) << 8 | (b[p + 6] & 0xFFL) << 16
                       | (b[p + 7] & 0xFFL) << 24;
            int vorhanden = (int) Math.min(len, b.length - p - 8);
            felder.add(new int[] {p, (int) Math.min(len, Integer.MAX_VALUE), vorhanden});
            byte[] t = new byte[vorhanden];
            System.arraycopy(b, p + 8, t, 0, vorhanden);
            texte.add(t);
            if (p + 8 + len > b.length) {
                break;
            }
            p += 8 + (int) len + (int) (len & 1);
        }
        String zs = Feldtext.erkennen(texte, "ISO-8859-1");
        for (int[] f : felder) {
            String id = new String(b, f[0], 4, java.nio.charset.StandardCharsets.ISO_8859_1);
            String text = Feldtext.dekodieren(b, f[0] + 8, f[2], zs);
            String n = name(id);
            if (text.length() > 60) {
                text = text.substring(0, 60) + "\u2026";
            }
            e.block(ebene, id, basis + f[0], 8L + f[1], 8, (n == null ? "" : n + ": ") + text);
        }
    }

    static String name(String id) {
        for (String[] n : NAMEN) {
            if (n[0].equals(id)) {
                return n[1];
            }
        }
        return null;
    }

    private static boolean kennung(byte[] b, int p) {
        if (p + 4 > b.length) {
            return false;
        }
        for (int i = 0; i < 4; i++) {
            int c = b[p + i] & 0xFF;
            if (c < 0x20 || c > 0x7E) {
                return false;
            }
        }
        return true;
    }

    /**
     * Liest die Felder ab off (erstes Byte nach "INFO") bis zum Ende von b und
     * traegt sie ins Ergebnis ein.
     *
     * Reicht ein Feld ueber das Blockende, zaehlen die Felder davor; das
     * Problem steht in Info.problem (fuer einen Befund des Aufrufers).
     */
    public static Info lesen(byte[] b, int off, Ergebnis e) {
        List<int[]> felder = new ArrayList<int[]>();
        List<byte[]> texte = new ArrayList<byte[]>();
        String problem = null;
        int p = off;
        while (p + 8 <= b.length) {
            if (!kennung(b, p)) {
                problem = "unlesbare Kennung an Stelle " + p;
                break;
            }
            long len = (b[p + 4] & 0xFFL) | (b[p + 5] & 0xFFL) << 8 | (b[p + 6] & 0xFFL) << 16
                       | (b[p + 7] & 0xFFL) << 24;
            if (p + 8 + len > b.length) {
                problem = "Feld " + new String(b, p, 4, java.nio.charset.StandardCharsets.ISO_8859_1)
                          + " reicht ueber das Ende von INFO";
                break;
            }
            felder.add(new int[] {p, (int) len});
            byte[] t = new byte[(int) len];
            System.arraycopy(b, p + 8, t, 0, (int) len);
            texte.add(t);
            p += 8 + (int) len + (int) (len & 1);
        }
        String zs = Feldtext.erkennen(texte, "ISO-8859-1");
        for (int i = 0; i < felder.size(); i++) {
            int[] f = felder.get(i);
            String id = new String(b, f[0], 4, java.nio.charset.StandardCharsets.ISO_8859_1);
            String text = Feldtext.dekodieren(b, f[0] + 8, f[1], zs);
            if (!text.isEmpty()) {
                e.metadatum(QUELLE, id, name(id), text);
            }
        }
        return new Info(zs, felder.size(), problem);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/RiffInfo: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/Tonfehler  (nutzt Meldung)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/Tonfehler" AS
package com.dan.ordx.ton;

import com.dan.ordx.Meldung;

/**
 * Bricht das Lesen eines Klangs mit einem Befund ab. Was bis dahin gelesen
 * ist (Kanaele, Abtastrate ...), bleibt im Ergebnis.
 */
final class Tonfehler extends Exception {

    private static final long serialVersionUID = 1L;

    private final Meldung meldung;
    private final Object[] werte;
    private long versatz = -1;

    Tonfehler(Meldung meldung, Object... werte) {
        super(meldung.text(werte));
        this.meldung = meldung;
        this.werte = werte;
    }

    Meldung meldung() {
        return meldung;
    }

    Object[] werte() {
        return werte;
    }

    /** Stelle im Inhalt, auf die sich der Befund bezieht (ab 0.4.1, nur fuer den Beobachter). */
    Tonfehler bei(long stelle) {
        this.versatz = stelle;
        return this;
    }

    /** Stelle des Befunds oder -1. */
    long versatz() {
        return versatz;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/Tonfehler: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/Tonkontext  (nutzt Ergebnis, Meldung, Runden, Leser, Quelle, Senke, Abtastwerte)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/Tonkontext" AS
package com.dan.ordx.ton;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.Runden;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Gemeinsamer Zustand beim Lesen eines Klangs: Quelle, Ergebnis, Pruefumfang
 * und die gefundenen Eigenschaften. abschliessen() schreibt sie in fester
 * Reihenfolge ins Ergebnis (Schluessel wie im Manifest) - auch nach einem
 * Abbruch, damit ORD_Studio zeigen kann, wie weit das Lesen kam.
 *
 * Dauer: einzelwerte * 1000 / abtastrate, auf ms gerundet (dauer_ms); daraus
 * dauer_s fuer ORDAudio.audioDuration (ganze Sekunden, kaufmaennisch gerundet).
 */
final class Tonkontext {

    final Quelle q;
    final long n;
    final Ergebnis e;
    final boolean voll;
    private final Senke senke;

    boolean kopfGelesen;

    String kodierung;
    String kompression;
    Integer kanaele;
    Long abtastrate;
    Integer bits;
    Long einzelwerte;
    String metadaten;
    String zeichensatz;

    /** Lage der Tondaten (vorhandene Byte) und ihre Darstellung; KEINE = nicht dekodierbar. */
    long datenStart = -1;
    long datenLaenge;
    int darstellung;
    String ohneDekoder;

    /** Texte fuer die Zeichensatzbestimmung (AU, AIFF). */
    final List<byte[]> texte = new ArrayList<byte[]>();
    /** Textfelder (Kennung, Name, Byte), eingetragen, sobald der Zeichensatz feststeht (AIFF). */
    final List<Object[]> textfelder = new ArrayList<Object[]>();

    Tonkontext(Quelle q, Ergebnis e, boolean voll, Senke senke) throws IOException {
        this.q = q;
        this.n = q.laenge();
        this.e = e;
        this.voll = voll;
        this.senke = senke;
    }

    Leser leser() throws IOException {
        return new Leser(q);
    }

    void befund(Meldung m, Object... werte) {
        e.befund(m, werte);
    }

    /** Befund an einer Stelle (ab 0.4.1; die Stelle sieht nur der Beobachter). */
    void befundBei(long stelle, Meldung m, Object... werte) {
        e.befundBei(stelle, m, werte);
    }

    /** Wird der Aufbau beobachtet (ab 0.4.1)? */
    boolean beobachtet() {
        return e.beobachtet();
    }

    /** Ein Block fuer den Beobachter (siehe com.dan.ordx.Beobachter). */
    void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        e.block(ebene, kennung, versatz, laenge, kopf, text);
    }

    /** Daten hinter dem Ende des Containers: Block und Hinweis an ihrer Stelle. */
    void rest(long ende) {
        if (e.beobachtet()) {
            e.block(0, "Rest", ende, n - ende, 0, "Daten nach dem Ende des Containers");
        }
        e.befundBei(ende, Meldung.TON_NACH_ENDE, n - ende);
    }

    /** Vier Byte an Stelle p sind eine lesbare Kennung (FourCC)? */
    boolean kennung(long p) throws IOException {
        if (p < 0 || p + 4 > n) {
            return false;
        }
        byte[] b = q.bytes(p, 4);
        for (byte x : b) {
            int c = x & 0xFF;
            if (c < 0x20 || c > 0x7E) {
                return false;
            }
        }
        return true;
    }

    /**
     * Naechster Block nach einem Block ungerader Laenge: normalerweise mit
     * Fuellbyte. Fehlt das Fuellbyte (die Kennung steht ein Byte frueher),
     * wird das toleriert und als Hinweis vermerkt.
     */
    long naechster(long daten, long len, long ende, String id) throws IOException {
        long mit = daten + len + (len & 1);
        if ((len & 1) == 1 && mit + 8 <= ende && !kennung(mit) && kennung(daten + len)) {
            befundBei(daten + len, Meldung.TON_KOPF_ABWEICHUNG, "Fuellbyte nach Block '" + id.trim()
                      + "' fehlt (toleriert)");
            return daten + len;
        }
        return mit;
    }

    /** VOLL: Tondaten dekodieren und die Ton-Pruefsumme bilden. */
    void dekodieren() throws IOException {
        if (!voll || datenStart < 0) {
            return;
        }
        if (darstellung == Abtastwerte.KEINE) {
            befund(Meldung.TON_NICHT_DEKODIERT, ohneDekoder != null ? ohneDekoder
                   : "Kodierung " + kompression + " hat keinen Dekoder in ORDX");
            return;
        }
        if (senke == null) {
            return;
        }
        senke.verwerfen();
        long b = Abtastwerte.dekodieren(q, datenStart, datenLaenge, darstellung, senke);
        e.wert("ton_sha256", senke.sha256());
        e.wert("ton_bytes", b);
    }

    /** Schreibt die Eigenschaften in fester Reihenfolge. */
    void abschliessen() {
        Object ts = e.wert("ton_sha256");
        Object tb = e.wert("ton_bytes");
        e.wert("ton_sha256", null);
        e.wert("ton_bytes", null);
        e.wert("kodierung", kodierung);
        e.wert("kompression", kompression);
        e.wert("kanaele", kanaele);
        e.wert("abtastrate", abtastrate);
        e.wert("bits", bits);
        e.wert("einzelwerte", einzelwerte);
        if (einzelwerte != null && abtastrate != null && abtastrate > 0) {
            long ms = Runden.halbAuf(einzelwerte * 1000, abtastrate);
            e.wert("dauer_ms", ms);
            e.wert("dauer_s", Runden.halbAuf(ms, 1000));
        }
        e.wert("metadaten", metadaten);
        e.wert("zeichensatz", zeichensatz);
        e.wert("ton_sha256", ts);
        e.wert("ton_bytes", tb);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/Tonkontext: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/AiffLeser  (nutzt Meldung, Leser, Tonkontext, Tonfehler, Abtastwerte, Feldtext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/AiffLeser" AS
package com.dan.ordx.ton;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.Locale;

/**
 * AIFF und AIFF-C (IFF, Big-Endian): COMM (Kanaele, Tonrahmen, Bit,
 * Abtastrate als 80-Bit-Gleitkommazahl; bei AIFC zusaetzlich die
 * Kompression), SSND (Versatz, Blockgroesse, Daten), Textbloecke NAME, AUTH,
 * "(c) ", ANNO und COMT.
 *
 * Bloecke ungerader Laenge haben ein Fuellbyte, das nicht zur Laenge zaehlt
 * (Spezifikation). Java Sound ueberspringt es nicht (Stufe 2b, F07) - ORDX
 * schon; ein fehlendes Fuellbyte wird toleriert (Hinweis).
 *
 * Kennungen (Oracles Tabelle der AIFF/AIFC-Kompressionen): unkomprimiert TWOS,
 * sonst der FourCC aus COMM grossgeschrieben (SOWT, FL32, ULAW, ACE2, MAC3 ...).
 */
final class AiffLeser {

    static final String QUELLE = "AIFF-TEXT";

    private AiffLeser() {
    }

    /** 80-Bit-Gleitkommazahl (IEEE 754 extended, Big-Endian). */
    static double extended(byte[] b) {
        int exp = ((b[0] & 0x7F) << 8) | (b[1] & 0xFF);
        long mant = 0;
        for (int i = 2; i < 10; i++) {
            mant = (mant << 8) | (b[i] & 0xFF);
        }
        if (exp == 0 && mant == 0) {
            return 0;
        }
        double m = (double) (mant >>> 1) * 2.0 + (mant & 1);
        double v = Math.scalb(m, exp - 16383 - 63);
        return (b[0] & 0x80) != 0 ? -v : v;
    }

    static void lesen(Tonkontext k) throws IOException, Tonfehler {
        Leser l = k.leser().bigEndian();
        if (k.n < 12) {
            throw new Tonfehler(Meldung.TON_KOPF, "FORM-Kopf unvollstaendig (" + k.n + " Byte)").bei(0);
        }
        l.setzen(4);
        long formEnde = 8 + l.u32();
        boolean aifc = l.kennung().equals("AIFC");
        long ende = Math.min(formEnde, k.n);
        k.block(0, aifc ? "FORM AIFC" : "FORM AIFF", 0, formEnde, 12, "IFF-Container, " + (formEnde - 8) + " Byte");
        long commPos = -1;

        boolean comm = false;
        long rahmen = 0;
        int bits = 0;
        String fourcc = "NONE";
        long ssndStart = -1;
        long ssndLaenge = 0;
        long ssndKopf = 0;
        long pos = 12;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                if (comm && ssndStart >= 0) {
                    k.befundBei(pos, Meldung.TON_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos + " (uebergangen)");
                    break;
                }
                throw new Tonfehler(Meldung.TON_STRUKTUR, "keine Blockkennung an Stelle " + pos).bei(pos);
            }
            if (k.beobachtet()) {
                blockMelden(k, id, pos, len);
            }
            if (id.equals("SSND")) {
                if (len < 8 || daten + 8 > k.n) {
                    throw new Tonfehler(Meldung.TON_STRUKTUR, "SSND-Kopf unvollstaendig").bei(pos);
                }
                l.setzen(daten);
                long versatz = l.u32();
                l.u32();
                ssndStart = daten + 8 + versatz;
                ssndKopf = len - 8 - versatz;
                ssndLaenge = Math.max(0, Math.min(ssndKopf, k.n - ssndStart));
                if (daten + len >= ende) {
                    break;
                }
            } else if (daten + len > k.n) {
                if (id.equals("COMM")) {
                    throw new Tonfehler(Meldung.TON_KOPF, "COMM-Block reicht ueber das Dateiende").bei(pos);
                }
                k.befundBei(pos, Meldung.TON_METADATEN, "Block '" + id.trim() + "' reicht ueber das Dateiende");
                break;
            } else if (id.equals("COMM")) {
                commPos = pos;
                if (len < 18) {
                    throw new Tonfehler(Meldung.TON_KOPF, "COMM-Block hat nur " + len + " Byte").bei(pos);
                }
                l.setzen(daten);
                k.kanaele = l.u16();
                rahmen = l.u32();
                bits = l.u16();
                double rate = extended(l.bytes(10));
                k.abtastrate = Math.round(rate);
                if (aifc && len >= 22) {
                    fourcc = l.kennung();
                }
                comm = true;
                k.kopfGelesen = true;
                if (Math.abs(rate - Math.rint(rate)) > 1e-9) {
                    k.befundBei(daten + 8, Meldung.TON_KOPF_ABWEICHUNG, String.format(Locale.ROOT,
                             "Abtastrate %.4f Hz, als %d Hz gefuehrt", rate, k.abtastrate));
                }
            } else if (id.equals("NAME") || id.equals("AUTH") || id.equals("(c) ") || id.equals("ANNO")) {
                text(k, id, k.q.bytes(daten, (int) Math.min(len, 1 << 16)));
            } else if (id.equals("COMT")) {
                kommentare(k, k.q.bytes(daten, (int) Math.min(len, 1 << 16)), daten);
            }
            pos = k.naechster(daten, len, ende, id);
        }

        if (!comm) {
            throw new Tonfehler(Meldung.TON_KOPF, "COMM-Block fehlt");
        }
        metadatenAbschliessen(k);
        int kanaele = k.kanaele;
        if (kanaele <= 0 || k.abtastrate <= 0) {
            throw new Tonfehler(Meldung.TON_KOPF, "Kanaele " + kanaele + ", Abtastrate " + k.abtastrate).bei(commPos);
        }

        // Kompression und Darstellung
        String f = fourcc.toLowerCase(Locale.ROOT);
        int bytesJeWert = (bits + 7) / 8;
        int darstellung = Abtastwerte.KEINE;
        if (!aifc || f.equals("none") || f.equals("twos")) {
            k.kompression = "TWOS";
            k.kodierung = "PCM_SIGNED";
            darstellung = bytesJeWert == 1 ? Abtastwerte.S8 : bytesJeWert == 2 ? Abtastwerte.S16BE
                : bytesJeWert == 3 ? Abtastwerte.S24BE : bytesJeWert == 4 ? Abtastwerte.S32BE : Abtastwerte.KEINE;
        } else {
            k.kompression = fourcc.toUpperCase(Locale.ROOT);
            if (f.equals("sowt")) {
                k.kodierung = "PCM_SIGNED";
                darstellung = bytesJeWert == 2 ? Abtastwerte.S16LE : bytesJeWert == 3 ? Abtastwerte.S24LE
                    : bytesJeWert == 4 ? Abtastwerte.S32LE : bytesJeWert == 1 ? Abtastwerte.S8 : Abtastwerte.KEINE;
            } else if (f.equals("raw ")) {
                k.kodierung = "PCM_UNSIGNED";
                darstellung = Abtastwerte.U8;
                bytesJeWert = 1;
            } else if (f.equals("fl32")) {
                k.kodierung = "PCM_FLOAT";
                darstellung = Abtastwerte.F32BE;
                bytesJeWert = 4;
            } else if (f.equals("fl64")) {
                k.kodierung = "PCM_FLOAT";
                darstellung = Abtastwerte.F64BE;
                bytesJeWert = 8;
            } else if (f.equals("in24")) {
                k.kodierung = "PCM_SIGNED";
                darstellung = Abtastwerte.S24BE;
                bytesJeWert = 3;
            } else if (f.equals("in32")) {
                k.kodierung = "PCM_SIGNED";
                darstellung = Abtastwerte.S32BE;
                bytesJeWert = 4;
            } else if (f.equals("ulaw")) {
                k.kodierung = "ULAW";
                darstellung = Abtastwerte.ULAW;
                bytesJeWert = 1;
                bits = 8;
            } else if (f.equals("alaw")) {
                k.kodierung = "ALAW";
                darstellung = Abtastwerte.ALAW;
                bytesJeWert = 1;
                bits = 8;
            } else {
                bytesJeWert = 0;
            }
        }
        k.bits = bits;

        if (ssndStart < 0) {
            if (rahmen > 0) {
                throw new Tonfehler(Meldung.TON_FEHLT, "SSND-Block fehlt, COMM nennt " + rahmen + " Tonrahmen");
            }
            k.einzelwerte = 0L;
            return;
        }
        if (formEnde < k.n) {
            k.rest(formEnde);
        }
        if (bytesJeWert > 0) {
            long rahmenBytes = (long) bytesJeWert * kanaele;
            long erwartet = rahmen * rahmenBytes;
            if (ssndLaenge < erwartet) {
                k.befundBei(k.n, Meldung.TON_KUERZER, "COMM nennt " + rahmen + " Tonrahmen (" + erwartet
                         + " Byte), vorhanden sind " + ssndLaenge + " Byte");
                k.einzelwerte = ssndLaenge / rahmenBytes;
            } else {
                k.einzelwerte = rahmen;
                if (ssndKopf > erwartet + 3) {
                    k.befundBei(ssndStart + erwartet, Meldung.TON_KOPF_ABWEICHUNG, "SSND enthaelt "
                                + (ssndKopf - erwartet) + " Byte mehr als die Tonrahmen");
                }
            }
            k.datenLaenge = Math.min(ssndLaenge, erwartet);
        } else {
            k.einzelwerte = rahmen;
            k.datenLaenge = ssndLaenge;
            k.ohneDekoder = "Kompression " + k.kompression + " hat keinen Dekoder in ORDX";
        }
        if (formEnde > k.n && ssndLaenge >= ssndKopf) {
            k.befundBei(4, Meldung.TON_KOPF_ABWEICHUNG, "FORM-Laenge zeigt " + (formEnde - k.n)
                     + " Byte ueber das Dateiende");
        }
        k.datenStart = ssndStart;
        k.darstellung = darstellung;
        k.dekodieren();
    }

    /** Meldet einen Block des IFF-Containers (Ebene 1) mit kurzem Text. */
    private static void blockMelden(Tonkontext k, String id, long pos, long len) throws IOException {
        String text;
        if (id.equals("COMM") && len >= 18 && pos + 26 <= k.n) {
            byte[] c = k.q.bytes(pos + 8, 18);
            double rate = extended(java.util.Arrays.copyOfRange(c, 8, 18));
            text = "Kopf: " + (((c[0] & 0xFF) << 8) | (c[1] & 0xFF)) + " Kanal/Kan\u00e4le, "
                + ((c[2] & 0xFFL) << 24 | (c[3] & 0xFFL) << 16 | (c[4] & 0xFFL) << 8 | (c[5] & 0xFFL)) + " Tonrahmen, "
                + (((c[6] & 0xFF) << 8) | (c[7] & 0xFF)) + " Bit, "
                + String.format(Locale.ROOT, "%.0f", rate) + " Hz";
        } else if (id.equals("SSND")) {
            text = "Tondaten, " + Math.max(0, len - 8) + " Byte nach Versatz und Blockgr\u00f6\u00dfe";
        } else if (id.equals("FVER")) {
            text = "AIFC-Version";
        } else if (id.equals("NAME") || id.equals("AUTH") || id.equals("(c) ") || id.equals("ANNO")) {
            byte[] t = k.q.bytes(pos + 8, (int) Math.min(len, 60));
            text = (id.equals("NAME") ? "Titel" : id.equals("AUTH") ? "Autor" : id.equals("ANNO") ? "Anmerkung"
                : "Rechte") + ": " + new String(t, java.nio.charset.StandardCharsets.ISO_8859_1).trim();
        } else if (id.equals("COMT")) {
            text = "Kommentare";
        } else if (id.equals("MARK")) {
            text = "Marken";
        } else if (id.equals("INST")) {
            text = "Instrument";
        } else if (id.equals("APPL")) {
            text = "Anwendungsdaten";
        } else if (id.equals("ID3 ")) {
            text = "ID3-Metadaten";
        } else {
            text = "Zusatzblock";
        }
        k.block(1, id.trim(), pos, 8 + len, 8, text);
    }

    private static String name(String id) {
        if (id.equals("NAME")) {
            return "titel";
        }
        if (id.equals("AUTH")) {
            return "kuenstler";
        }
        if (id.equals("(c) ")) {
            return "rechte";
        }
        return "kommentar";
    }

    private static void text(Tonkontext k, String id, byte[] b) {
        k.texte.add(b);
        k.textfelder.add(new Object[] {id.trim(), name(id), b});
    }

    /** COMT: Anzahl, dann je Kommentar Zeitstempel, Marke, Laenge, Text (auf gerade Laenge aufgefuellt). */
    private static void kommentare(Tonkontext k, byte[] b, long basis) {
        if (b.length < 2) {
            return;
        }
        int anzahl = ((b[0] & 0xFF) << 8) | (b[1] & 0xFF);
        int p = 2;
        for (int i = 0; i < anzahl && p + 8 <= b.length; i++) {
            int len = ((b[p + 6] & 0xFF) << 8) | (b[p + 7] & 0xFF);
            p += 8;
            if (p + len > b.length) {
                k.befundBei(basis + p - 8, Meldung.TON_METADATEN, "COMT-Eintrag reicht ueber das Blockende");
                return;
            }
            text(k, "COMT", java.util.Arrays.copyOfRange(b, p, p + len));
            p += len + (len & 1);
        }
    }

    /** Textbloecke eintragen, sobald der Zeichensatz aller Texte feststeht. */
    private static void metadatenAbschliessen(Tonkontext k) {
        if (k.texte.isEmpty()) {
            return;
        }
        String zs = Feldtext.erkennen(k.texte, "US-ASCII");
        k.metadaten = QUELLE;
        k.zeichensatz = zs;
        for (Object[] f : k.textfelder) {
            byte[] b = (byte[]) f[2];
            String t = Feldtext.dekodieren(b, 0, b.length, zs);
            if (!t.isEmpty()) {
                k.e.metadatum(QUELLE, (String) f[0], (String) f[1], t);
            }
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/AiffLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/AuLeser  (nutzt Meldung, Leser, Tonkontext, Tonfehler, Abtastwerte, Feldtext)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/AuLeser" AS
package com.dan.ordx.ton;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * AU (Sun/NeXT, Big-Endian): 24-Byte-Kopf (Datenversatz, Datenlaenge,
 * Kodierung, Abtastrate, Kanaele), dahinter die Anmerkung bis zum
 * Datenversatz. Eine Datenlaenge 0xFFFFFFFF heisst "bis zum Dateiende".
 *
 * Kennungen (Oracles Tabelle der AU-Kodierungen, encoding = compressionType):
 * UNSPECIFIED, MULAW, LINEAR (8/16/24/32 Bit), FLOAT, DOUBLE, FRAGMENTED,
 * NESTED, DSP_CORE, DSP_DATA, UNKNOWN, DISPLAY, MULAW_SQUELCH, EMPHASIZED,
 * COMPRESSED, COMPRESSED_EMPHASIZED, DSP_COMMANDS, DSP_COMMANDS_SAMPLES,
 * ADPCM_G721, ADPCM_G722, ADPCM_G723_3, ADPCM_G723_5, ALAW.
 *
 * Die Anmerkung: Zeilen schluessel=wert (wie FFmpeg sie schreibt) oder freier
 * Text; Zeichensatz nach Feldtext (Vorgabe US-ASCII).
 */
final class AuLeser {

    static final String QUELLE = "AU-ANMERKUNG";

    /** Index = Kodierungsnummer 0 ... 27. */
    private static final String[] KENNUNG = {"UNSPECIFIED", "MULAW", "LINEAR", "LINEAR", "LINEAR", "LINEAR",
        "FLOAT", "DOUBLE", "FRAGMENTED", "NESTED", "DSP_CORE", "DSP_DATA", "DSP_DATA", "DSP_DATA", "DSP_DATA",
        "UNKNOWN", "DISPLAY", "MULAW_SQUELCH", "EMPHASIZED", "COMPRESSED", "COMPRESSED_EMPHASIZED",
        "DSP_COMMANDS", "DSP_COMMANDS_SAMPLES", "ADPCM_G721", "ADPCM_G722", "ADPCM_G723_3", "ADPCM_G723_5",
        "ALAW"};
    /** Bit je Wert, 0 = veraenderlich oder unbekannt. */
    private static final int[] BITS = {0, 8, 8, 16, 24, 32, 32, 64, 0, 0, 0, 8, 16, 24, 32, 0, 0, 8, 16, 16, 16,
        0, 0, 4, 8, 3, 5, 8};
    private static final String[][] NAMEN = {
        {"title", "titel"}, {"artist", "kuenstler"}, {"album", "album"}, {"comment", "kommentar"},
        {"date", "datum"}, {"location", "ort"}, {"latitude", "breite"}, {"longitude", "laenge"},
        {"keywords", "schlagworte"}, {"copyright", "rechte"}, {"encoder", "software"}, {"genre", "genre"}
    };

    private AuLeser() {
    }

    static void lesen(Tonkontext k) throws IOException, Tonfehler {
        Leser l = k.leser().bigEndian();
        if (k.n < 24) {
            throw new Tonfehler(Meldung.TON_KOPF, "AU-Kopf unvollstaendig (" + k.n + " von 24 Byte)").bei(0);
        }
        l.setzen(4);
        long versatz = l.u32();
        long groesse = l.u32();
        long kodierung = l.u32();
        long rate = l.u32();
        long kanaele = l.u32();
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 24, 4, ".snd: Daten ab " + versatz + ", " + (groesse == 0xFFFFFFFFL ? "L\u00e4nge offen"
                    : groesse + " Byte") + ", Kodierung " + kodierung + ", " + rate + " Hz, " + kanaele + " Kanal/Kan\u00e4le");
            if (versatz > 24) {
                k.block(0, "Anmerkung", 24, Math.min(versatz, k.n) - 24, 0, "Text zwischen Kopf und Daten");
            }
        }
        if (versatz < 24) {
            throw new Tonfehler(Meldung.TON_KOPF, "Datenversatz " + versatz + " kleiner als der Kopf (24 Byte)").bei(4);
        }
        if (versatz > k.n) {
            throw new Tonfehler(Meldung.TON_STRUKTUR, "Datenversatz " + versatz + " liegt hinter dem Dateiende ("
                                + k.n + " Byte)").bei(4);
        }
        int nr = kodierung <= 27 ? (int) kodierung : -1;
        k.kompression = nr >= 0 ? KENNUNG[nr] : "UNKNOWN";
        k.kodierung = nr == 1 ? "ULAW" : nr == 27 ? "ALAW" : nr >= 2 && nr <= 5 ? "PCM_SIGNED"
            : nr == 6 || nr == 7 ? "PCM_FLOAT" : null;
        int bits = nr >= 0 ? BITS[nr] : 0;
        k.bits = bits > 0 ? Integer.valueOf(bits) : null;
        k.abtastrate = rate;
        k.kanaele = (int) kanaele;
        k.kopfGelesen = true;

        anmerkung(k, (int) (versatz - 24));

        if (rate == 0 || kanaele == 0 || kanaele > 65535) {
            throw new Tonfehler(Meldung.TON_KOPF, "Abtastrate " + rate + ", Kanaele " + kanaele).bei(16);
        }
        long vorhanden = k.n - versatz;
        if (k.beobachtet()) {
            k.block(0, "Tondaten", versatz, groesse == 0xFFFFFFFFL ? vorhanden : groesse, 0,
                    (groesse == 0xFFFFFFFFL ? vorhanden : groesse) + " Byte");
        }
        if (groesse != 0xFFFFFFFFL) {
            if (groesse > vorhanden) {
                k.befundBei(k.n, Meldung.TON_KUERZER, "Kopf nennt " + groesse + " Byte Tondaten, vorhanden sind "
                            + vorhanden);
            } else {
                if (groesse < vorhanden) {
                    k.rest(versatz + groesse);
                }
                vorhanden = groesse;
            }
        }
        int darstellung = nr == 1 ? Abtastwerte.ULAW : nr == 27 ? Abtastwerte.ALAW : nr == 2 ? Abtastwerte.S8
            : nr == 3 ? Abtastwerte.S16BE : nr == 4 ? Abtastwerte.S24BE : nr == 5 ? Abtastwerte.S32BE
            : nr == 6 ? Abtastwerte.F32BE : nr == 7 ? Abtastwerte.F64BE : Abtastwerte.KEINE;
        int bytesJeWert = darstellung != Abtastwerte.KEINE ? Abtastwerte.bytes(darstellung)
            : nr >= 11 && nr <= 14 ? nr - 10 : 0;
        if (bytesJeWert > 0) {
            k.einzelwerte = vorhanden / (bytesJeWert * kanaele);
        }
        if (nr < 0) {
            throw new Tonfehler(Meldung.TON_VARIANTE, "Kodierung " + kodierung).bei(12);
        }
        k.datenStart = versatz;
        k.datenLaenge = vorhanden;
        k.darstellung = darstellung;
        k.dekodieren();
    }

    private static String name(String schluessel) {
        for (String[] n : NAMEN) {
            if (n[0].equalsIgnoreCase(schluessel)) {
                return n[1];
            }
        }
        return null;
    }

    /** Anmerkung zwischen Kopf und Daten: schluessel=wert je Zeile oder freier Text. */
    private static void anmerkung(Tonkontext k, int laenge) throws IOException {
        if (laenge <= 0) {
            return;
        }
        byte[] b = k.q.bytes(24, Math.min(laenge, 1 << 20));
        int ende = b.length;
        while (ende > 0 && b[ende - 1] == 0) {
            ende--;
        }
        if (ende == 0) {
            return;
        }
        byte[] t = java.util.Arrays.copyOf(b, ende);
        k.texte.add(t);
        String zs = Feldtext.erkennen(k.texte, "US-ASCII");
        String text = Feldtext.dekodieren(t, 0, t.length, zs);
        k.metadaten = QUELLE;
        k.zeichensatz = zs;
        boolean paare = false;
        for (String zeile : text.split("\n")) {
            int p = zeile.indexOf('=');
            if (p > 0) {
                paare = true;
                String s = zeile.substring(0, p).trim();
                k.e.metadatum(QUELLE, s, name(s), zeile.substring(p + 1).trim());
            }
        }
        if (!paare) {
            k.e.metadatum(QUELLE, "info", "kommentar", text.trim());
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/AuLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/WaveFormat  (nutzt Abtastwerte)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/WaveFormat" AS
package com.dan.ordx.ton;

/**
 * Der Inhalt eines fmt-Blocks (WAVEFORMATEX, auch WAVE_FORMAT_EXTENSIBLE) -
 * in WAV und als Tonformat im AVI (strf eines auds-Stroms).
 *
 * Kennungen: kompression() nach Oracles Tabelle der WAV-Kompressionen (MS_PCM,
 * MULAW, ALAW, DVI_ADPCM ...); IEEE_FLOAT und MPEGLAYER3 nennt ORDX selbst,
 * sie fehlen in Oracles Tabelle. kodierung() nach Java Sound.
 */
public final class WaveFormat {

    /** Oracles Tabelle (ORDAudio, WAV) in der Reihenfolge der Formatnummern aus mmreg.h. */
    private static final int[] NUMMER = {0x0000, 0x0001, 0x0002, 0x0003, 0x0005, 0x0006, 0x0007, 0x0010,
        0x0011, 0x0012, 0x0013, 0x0014, 0x0015, 0x0016, 0x0017, 0x0020, 0x0021, 0x0022, 0x0023, 0x0024,
        0x0025, 0x0026, 0x0030, 0x0031, 0x0033, 0x0034, 0x0035, 0x0036, 0x0037, 0x0038, 0x0039, 0x0040,
        0x0050, 0x0055, 0x0200, 0x0202, 0x0203, 0x0300, 0x1000, 0x1001, 0x1002, 0x1003, 0x1004};
    private static final String[] KENNUNG = {"UNKNOWN", "MS_PCM", "MS_ADPCM", "IEEE_FLOAT", "IBM_CVSD", "ALAW",
        "MULAW", "OKI_ADPCM", "DVI_ADPCM", "MEDIASPACE_ADPCM", "SIERRA_ADPCM", "ANTEX_G723_ADPCM", "DIGISTD",
        "DIGIFIX", "DIALOGIC_OKI_ADPCM", "YAMAHA_ADPCM", "SONARC", "DSPGROUP_TRUESPEECH", "ECHOSC1",
        "AUDIOFILE_AF36", "APTX", "AUDIOFILE_AF10", "DOLBY_AC2", "MS_GSM610", "ANTEX_ADPCME",
        "CONTROL_RES_VQLPC", "DIGIREAL", "DIGIADPCM", "CONTROL_RES_CR10", "NMS_VBXADPCM", "CS_IMAADPCM",
        "ANTEX_G721_ADPCM", "MPEG", "MPEGLAYER3", "CREATIVE_ADPCM", "CREATIVE_FASTSPEECH8",
        "CREATIVE_FASTSPEECH10", "FM_TOWNS_SND", "OLIGSM", "OLIADPCM", "OLICELP", "OLISBC", "OLIOPR"};

    /** Formatnummer; bei WAVE_FORMAT_EXTENSIBLE die aus dem SubFormat. */
    public final int nummer;
    public final boolean extensible;
    public final int kanaele;
    public final long abtastrate;
    public final long bytesJeSekunde;
    public final int blockAlign;
    /** Bit je Abtastwert im Container (wBitsPerSample). */
    public final int bits;
    /** Gueltige Bit (Extensible), sonst wie bits. */
    public final int gueltigeBits;
    /** Werte je Block bei ADPCM (cbSize >= 2), sonst 0. */
    public final int werteJeBlock;

    private WaveFormat(int nummer, boolean extensible, int kanaele, long abtastrate, long bytesJeSekunde,
                       int blockAlign, int bits, int gueltigeBits, int werteJeBlock) {
        this.nummer = nummer;
        this.extensible = extensible;
        this.kanaele = kanaele;
        this.abtastrate = abtastrate;
        this.bytesJeSekunde = bytesJeSekunde;
        this.blockAlign = blockAlign;
        this.bits = bits;
        this.gueltigeBits = gueltigeBits;
        this.werteJeBlock = werteJeBlock;
    }

    private static int u16(byte[] b, int p) {
        return (b[p] & 0xFF) | (b[p + 1] & 0xFF) << 8;
    }

    private static long u32(byte[] b, int p) {
        return ((long) u16(b, p + 2) << 16) | u16(b, p);
    }

    /** Liest den Inhalt eines fmt-Blocks; IllegalArgumentException, wenn er zu kurz ist. */
    public static WaveFormat lesen(byte[] b) {
        if (b.length < 14) {
            throw new IllegalArgumentException("fmt-Block hat nur " + b.length + " Byte");
        }
        int tag = u16(b, 0);
        int kanaele = u16(b, 2);
        long rate = u32(b, 4);
        long bps = u32(b, 8);
        int align = u16(b, 12);
        int bits = b.length >= 16 ? u16(b, 14) : 8;
        int cb = b.length >= 18 ? u16(b, 16) : 0;
        int gueltig = bits;
        int werteJeBlock = 0;
        boolean ext = false;
        if (tag == 0xFFFE && b.length >= 40 && cb >= 22) {
            ext = true;
            int vb = u16(b, 18);
            if (vb > 0) {
                gueltig = vb;
            }
            // SubFormat-GUID xxxxxxxx-0000-0010-8000-00AA00389B71: die ersten zwei Byte sind die Formatnummer
            tag = u16(b, 24);
        } else if (cb >= 2 && b.length >= 20) {
            werteJeBlock = u16(b, 18);
        }
        return new WaveFormat(tag, ext, kanaele, rate, bps, align, bits, gueltig, werteJeBlock);
    }

    /** Oracle-Kennung (compressionType = encoding). */
    public String kompression() {
        for (int i = 0; i < NUMMER.length; i++) {
            if (NUMMER[i] == nummer) {
                return KENNUNG[i];
            }
        }
        return "UNKNOWN";
    }

    /** Kodierung der Abtastwerte nach Java Sound; null, wenn es dafuer keinen Namen gibt. */
    public String kodierung() {
        if (nummer == 1) {
            return bits == 8 ? "PCM_UNSIGNED" : "PCM_SIGNED";
        }
        if (nummer == 3) {
            return "PCM_FLOAT";
        }
        if (nummer == 6) {
            return "ALAW";
        }
        if (nummer == 7) {
            return "ULAW";
        }
        if (nummer == 2) {
            return "MS_ADPCM";
        }
        if (nummer == 0x11) {
            return "IMA_ADPCM";
        }
        return null;
    }

    /** Bit je Abtastwert fuer ORDAudio.sampleSize (gueltige Bit). */
    public int bitsAngabe() {
        return gueltigeBits;
    }

    /** Darstellung fuer Abtastwerte; KEINE, wenn ORDX das Format nicht dekodiert. */
    public int darstellung() {
        int bpw = kanaele > 0 ? blockAlign / kanaele : 0;
        if (nummer == 1) {
            if (bpw == 1) {
                return Abtastwerte.U8;
            }
            if (bpw == 2) {
                return Abtastwerte.S16LE;
            }
            if (bpw == 3) {
                return Abtastwerte.S24LE;
            }
            if (bpw == 4) {
                return Abtastwerte.S32LE;
            }
        } else if (nummer == 3) {
            if (bpw == 4) {
                return Abtastwerte.F32LE;
            }
            if (bpw == 8) {
                return Abtastwerte.F64LE;
            }
        } else if (nummer == 6 && bpw == 1) {
            return Abtastwerte.ALAW;
        } else if (nummer == 7 && bpw == 1) {
            return Abtastwerte.ULAW;
        }
        return Abtastwerte.KEINE;
    }

    /** Jeder Block enthaelt genau einen Wert je Kanal (PCM, Gleitkomma, A-law, mu-law)? */
    public boolean festeGroesse() {
        return darstellung() != Abtastwerte.KEINE && blockAlign == kanaele * Abtastwerte.bytes(darstellung());
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/WaveFormat: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/film/AviLeser  (nutzt Meldung, Leser, RiffInfo, WaveFormat, Filmkontext, Filmfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/film/AviLeser" AS
package com.dan.ordx.film;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.ton.RiffInfo;
import com.dan.ordx.ton.WaveFormat;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Locale;

/**
 * AVI (RIFF, Little-Endian): hdrl mit avih, je Strom strl (strh, strf, strn,
 * indx), odml/dmlh; LIST INFO; movi mit den Bild- und Tonbloecken (auch in
 * "rec "-Listen); Index idx1 oder OpenDML (indx, ix##); weitere RIFF-AVIX-
 * Abschnitte (OpenDML ueber 1 GB).
 *
 * Gezaehlt wird, was in movi steht (Entscheidung 3c-7); Kopfangaben (avih,
 * dmlh, idx1) werden damit verglichen. Kompression: FourCC aus strf
 * (biCompression) grossgeschrieben wie bei Oracle; unkomprimiert (BI_RGB,
 * BI_BITFIELDS) heisst "DIB ", RLE "RLE8"/"RLE4".
 */
final class AviLeser {

    private AviLeser() {
    }

    /** Zustand des Lesens (Stroeme, Kopfangaben, Index). */
    static final class Lauf {
        int strom = -1;
        int bildStrom = -1;
        int tonStrom = -1;
        long avihBilder = -1;
        long avihMikro;
        long dmlhBilder = -1;
        String handler;
        boolean index;
        long idx1Bilder = -1;
        long moviBasis = -1;
        boolean movi;
        int unvollstaendig;
        /** Stellen fuer Befunde (ab 0.4.1, nur fuer den Beobachter). */
        long unvollstaendigAb = -1;
        long avihPos = -1;
        long dmlhPos = -1;
        long idx1Pos = -1;
    }

    static void lesen(Filmkontext k) throws IOException, Filmfehler {
        Leser l = k.leser().littleEndian();
        if (k.n < 12) {
            throw new Filmfehler(Meldung.FILM_KOPF, "RIFF-Kopf unvollstaendig (" + k.n + " Byte)").bei(0);
        }
        Lauf lauf = new Lauf();
        long riffStart = 0;
        boolean erster = true;
        while (riffStart + 12 <= k.n) {
            l.setzen(riffStart);
            if (!l.kennung().equals("RIFF")) {
                break;
            }
            long riffEnde = riffStart + 8 + l.u32();
            String typ = l.kennung();
            if (!erster && !typ.equals("AVIX")) {
                break;
            }
            if (k.beobachtet()) {
                k.block(0, "RIFF " + typ.trim(), riffStart, riffEnde - riffStart, 12, typ.equals("AVIX")
                        ? "OpenDML-Erweiterung (weiterer RIFF-Abschnitt)" : "RIFF-Container AVI");
            }
            if (riffEnde > k.n) {
                k.befundBei(riffStart + 4, Meldung.CONTAINER_LAENGE, "RIFF-Laenge zeigt " + (riffEnde - k.n)
                         + " Byte ueber das Dateiende");
            }
            abschnitt(k, l, lauf, riffStart + 12, Math.min(riffEnde, k.n));
            erster = false;
            riffStart = riffEnde + (riffEnde & 1);
        }
        if (riffStart < k.n && !erster && riffStart > 12) {
            if (k.beobachtet()) {
                k.block(0, "Rest", riffStart, k.n - riffStart, 0, "Daten nach dem letzten RIFF-Abschnitt");
            }
            k.befundBei(riffStart, Meldung.FILM_NACH_ENDE, k.n - riffStart);
        }
        if (!k.kopfGelesen) {
            throw new Filmfehler(Meldung.FILM_KOPF, "hdrl/avih fehlt");
        }
        if (lauf.bildStrom < 0) {
            throw new Filmfehler(Meldung.FILM_KOPF, "kein Bildstrom (strh vids)");
        }
        if (!lauf.movi) {
            throw new Filmfehler(Meldung.FILM_STRUKTUR, "movi fehlt");
        }
        if (lauf.unvollstaendig > 0) {
            k.befundBei(lauf.unvollstaendigAb, Meldung.CONTAINER_LAENGE, lauf.unvollstaendig
                     + " Block/Bloecke in movi reichen ueber das Dateiende (verworfen)");
        }
        if (!lauf.index) {
            k.befund(Meldung.INDEX_FEHLT, "weder idx1 noch OpenDML-Index; "
                     + k.bilder.size() + " Einzelbilder aus movi gezaehlt");
        }
        long kopf = lauf.dmlhBilder >= 0 ? lauf.dmlhBilder : lauf.avihBilder;
        if (kopf >= 0 && kopf != k.bilder.size()) {
            k.befundBei(lauf.dmlhBilder >= 0 ? lauf.dmlhPos : lauf.avihPos, Meldung.FILM_KOPF_ABWEICHUNG,
                        (lauf.dmlhBilder >= 0 ? "dmlh" : "avih") + " nennt " + kopf
                        + " Einzelbilder, movi enthaelt " + k.bilder.size());
        }
        if (lauf.idx1Bilder >= 0 && lauf.idx1Bilder != k.bilder.size()) {
            k.befundBei(lauf.idx1Pos, Meldung.FILM_KOPF_ABWEICHUNG, "idx1 nennt " + lauf.idx1Bilder
                        + " Einzelbilder, movi enthaelt " + k.bilder.size());
        }
        if (k.rate <= 0 || k.scale <= 0) {
            if (lauf.avihMikro > 0) {
                k.rate = 1000000;
                k.scale = lauf.avihMikro;
            } else {
                throw new Filmfehler(Meldung.FILM_KOPF, "keine Bildrate (strh und avih)");
            }
        }
        k.dauerZaehler = (long) k.bilder.size() * k.scale;
        k.dauerNenner = k.rate;
        if (k.kompression == null && lauf.handler != null) {
            k.kompression = lauf.handler.toUpperCase(Locale.ROOT);
        }
    }

    /** Ein RIFF-Abschnitt (AVI oder AVIX) von start bis ende. */
    private static void abschnitt(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                if (lauf.movi) {
                    k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos + " (uebergangen)");
                    return;
                }
                throw new Filmfehler(Meldung.FILM_STRUKTUR, "keine Blockkennung an Stelle " + pos).bei(pos);
            }
            long blockEnde = Math.min(daten + len, k.n);
            if (k.beobachtet()) {
                melden(k, 1, id, pos, len, -1);
            }
            if (id.equals("LIST") && len >= 4) {
                l.setzen(daten);
                String typ = l.kennung();
                if (typ.equals("hdrl")) {
                    hdrl(k, l, lauf, daten + 4, blockEnde);
                } else if (typ.equals("INFO")) {
                    byte[] b = k.q.bytes(daten, (int) Math.min(blockEnde - daten, 1 << 20));
                    RiffInfo.bloecke(k.e, b, 4, daten, 2);
                    RiffInfo.Info info = RiffInfo.lesen(b, 4, k.e);
                    if (info.felder > 0) {
                        k.metadaten = RiffInfo.QUELLE;
                        k.zeichensatz = info.zeichensatz;
                    }
                    if (info.problem != null) {
                        k.befundBei(daten, Meldung.FILM_METADATEN, info.problem);
                    }
                } else if (typ.equals("movi")) {
                    lauf.movi = true;
                    if (lauf.moviBasis < 0) {
                        lauf.moviBasis = daten;
                    }
                    movi(k, l, lauf, daten + 4, blockEnde, 2);
                }
            } else if (id.equals("idx1")) {
                lauf.idx1Pos = pos;
                idx1(k, l, lauf, daten, blockEnde);
            }
            if (daten + len > k.n) {
                return;
            }
            pos = daten + len + (len & 1);
        }
    }

    private static void hdrl(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (k.beobachtet()) {
                melden(k, 2, id, pos, len, -1);
            }
            if (daten + len > ende) {
                throw new Filmfehler(Meldung.FILM_KOPF, "Block '" + id.trim() + "' in hdrl reicht ueber das Ende")
                    .bei(pos);
            }
            if (id.equals("avih")) {
                if (len < 40) {
                    throw new Filmfehler(Meldung.FILM_KOPF, "avih hat nur " + len + " Byte").bei(pos);
                }
                lauf.avihPos = daten + 16;
                l.setzen(daten);
                lauf.avihMikro = l.u32();
                l.u32();
                l.u32();
                l.u32();
                lauf.avihBilder = l.u32();
                l.u32();
                l.u32();
                l.u32();
                long w = l.u32();
                long h = l.u32();
                if (k.breite == null && w > 0) {
                    k.breite = (int) w;
                    k.hoehe = (int) h;
                }
                k.kopfGelesen = true;
            } else if (id.equals("LIST") && len >= 4) {
                l.setzen(daten);
                String typ = l.kennung();
                if (typ.equals("strl")) {
                    lauf.strom++;
                    strl(k, l, lauf, daten + 4, daten + len);
                } else if (typ.equals("odml")) {
                    odml(k, l, lauf, daten + 4, daten + len);
                }
            }
            pos = daten + len + (len & 1);
        }
    }

    private static void odml(Filmkontext k, Leser l, Lauf lauf, long start, long ende) throws IOException {
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            if (k.beobachtet()) {
                melden(k, 3, id, pos, len, -1);
            }
            if (id.equals("dmlh") && len >= 4) {
                lauf.dmlhPos = pos + 8;
                lauf.dmlhBilder = l.u32();
            }
            pos += 8 + len + (len & 1);
        }
    }

    private static void strl(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        String art = null;
        long scale = 0;
        long rate = 0;
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (k.beobachtet()) {
                melden(k, 3, id, pos, len, -1);
            }
            if (id.equals("strh") && len >= 48) {
                l.setzen(daten);
                art = l.kennung();
                String handler = l.kennung();
                l.setzen(daten + 20);
                scale = l.u32();
                rate = l.u32();
                if (art.equals("vids") && lauf.bildStrom < 0) {
                    lauf.bildStrom = lauf.strom;
                    lauf.handler = handler;
                    k.bildspur = true;
                    k.rate = rate;
                    k.scale = scale;
                } else if (art.equals("auds") && lauf.tonStrom < 0) {
                    lauf.tonStrom = lauf.strom;
                }
            } else if (id.equals("strf") && art != null) {
                byte[] b = k.q.bytes(daten, (int) Math.min(len, 1 << 16));
                if (art.equals("vids") && lauf.bildStrom == lauf.strom) {
                    try {
                        bildformat(k, b);
                    } catch (Filmfehler f) {
                        throw f.bei(pos);
                    }
                } else if (art.equals("auds") && lauf.tonStrom == lauf.strom) {
                    tonformat(k, b, pos);
                }
            } else if (id.equals("indx")) {
                lauf.index = true;
                superindex(k, l, daten, len);
            } else if (id.equals("strn") && art != null) {
                byte[] b = k.q.bytes(daten, (int) Math.min(len, 1 << 12));
                String t = new String(b, StandardCharsets.ISO_8859_1).trim();
                int nul = t.indexOf('\u0000');
                k.e.metadatum("AVI-STRN", "strn" + lauf.strom, "strom", nul >= 0 ? t.substring(0, nul) : t);
            }
            pos = daten + len + (len & 1);
        }
    }

    private static int le16(byte[] b, int p) {
        return (b[p] & 0xFF) | (b[p + 1] & 0xFF) << 8;
    }

    private static long le32(byte[] b, int p) {
        return (b[p] & 0xFFL) | (b[p + 1] & 0xFFL) << 8 | (b[p + 2] & 0xFFL) << 16 | (b[p + 3] & 0xFFL) << 24;
    }

    /** BITMAPINFOHEADER (strf des Bildstroms) mit Palette. */
    private static void bildformat(Filmkontext k, byte[] b) throws Filmfehler {
        if (b.length < 40) {
            throw new Filmfehler(Meldung.FILM_KOPF, "strf (BITMAPINFOHEADER) hat nur " + b.length + " Byte");
        }
        long groesse = le32(b, 0);
        int w = (int) le32(b, 4);
        int h = (int) le32(b, 8);
        int bits = le16(b, 14);
        long komp = le32(b, 16);
        long ppm = le32(b, 24);
        long clrUsed = le32(b, 32);
        k.breite = Math.abs(w);
        k.hoehe = Math.abs(h);
        k.dibVonUnten = h > 0;
        k.farbtiefe = bits;
        if (komp == 0 || komp == 3) {
            k.kompression = "DIB ";
            k.bildDekoder = Filmkontext.DIB;
        } else if (komp == 1) {
            k.kompression = "RLE8";
        } else if (komp == 2) {
            k.kompression = "RLE4";
        } else {
            k.kompression = new String(b, 16, 4, StandardCharsets.ISO_8859_1).toUpperCase(Locale.ROOT);
            if (k.kompression.equals("MJPG") || k.kompression.equals("JPEG") || k.kompression.equals("AVRN")) {
                k.bildDekoder = Filmkontext.JPEG;
            }
        }
        if (k.bildDekoder == Filmkontext.KEIN_DEKODER) {
            k.ohneBildDekoder = "Kompression " + k.kompression.trim() + " hat keinen Dekoder in ORDX";
        }
        if (bits <= 8 && bits > 0) {
            long eintraege = clrUsed > 0 ? clrUsed : 1L << bits;
            k.farben = eintraege;
            int start = (int) Math.min(groesse, b.length);
            int len = (int) Math.min(eintraege * 4, Math.max(0, b.length - start));
            k.palette = java.util.Arrays.copyOfRange(b, start, start + len);
        } else {
            k.farben = Filmkontext.farbenAus(bits);
        }
        if (k.bildDekoder == Filmkontext.DIB) {
            k.dibBits = bits;
            k.zeile = (int) (((long) k.breite * bits + 31) / 32 * 4);
            if (bits != 8 && bits != 24 && bits != 32 || komp == 3) {
                k.bildDekoder = Filmkontext.KEIN_DEKODER;
                k.ohneBildDekoder = "DIB mit " + bits + " Bit" + (komp == 3 ? " (BI_BITFIELDS)" : "")
                                    + " hat keinen Dekoder in ORDX";
            }
        }
        k.aufloesung = ppm > 0 ? Integer.valueOf((int) ((ppm * 254 + 5000) / 10000)) : null;
    }

    /** WAVEFORMATEX (strf des Tonstroms). */
    private static void tonformat(Filmkontext k, byte[] b, long pos) {
        WaveFormat wf;
        try {
            wf = WaveFormat.lesen(b);
        } catch (IllegalArgumentException x) {
            k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "Tonformat: " + x.getMessage());
            return;
        }
        k.ton = true;
        k.tonKodierung = wf.kodierung();
        k.tonKompression = wf.kompression();
        k.tonRate = wf.abtastrate;
        k.tonKanaele = wf.kanaele;
        k.tonBits = wf.bitsAngabe();
        k.tonDarstellung = wf.darstellung();
        if (k.tonDarstellung == 0) {
            k.ohneTonDekoder = "Tonformat " + wf.kompression() + " hat keinen Dekoder in ORDX";
        }
    }

    /** OpenDML-Superindex: Eintraege muessen in der Datei liegen. */
    private static void superindex(Filmkontext k, Leser l, long daten, long len) throws IOException, Filmfehler {
        if (len < 24) {
            return;
        }
        l.setzen(daten);
        int langWorte = l.u16();
        l.u8();
        int typ = l.u8();
        long anzahl = l.u32();
        if (typ != 0 || langWorte != 4) {
            return;
        }
        for (long i = 0; i < anzahl && 24 + (i + 1) * 16 <= len; i++) {
            l.setzen(daten + 24 + i * 16);
            long lo = l.u32();
            long hi = l.u32();
            long versatz = hi << 32 | lo;
            long groesse = l.u32();
            if (versatz + groesse > k.n) {
                throw new Filmfehler(Meldung.VERWEIS_HINTER_ENDE, "indx-Eintrag " + (i + 1) + " zeigt auf Byte "
                                     + versatz + " bis " + (versatz + groesse) + ", Datei hat " + k.n + " Byte")
                    .bei(daten + 24 + i * 16);
            }
        }
    }

    /** Bild- und Tonbloecke in movi (auch in "rec "-Listen). */
    private static void movi(Filmkontext k, Leser l, Lauf lauf, long start, long ende, int ebene)
            throws IOException {
        long pos = start;
        String bildNr = lauf.bildStrom >= 0 ? String.format(Locale.ROOT, "%02d", lauf.bildStrom) : "--";
        String tonNr = lauf.tonStrom >= 0 ? String.format(Locale.ROOT, "%02d", lauf.tonStrom) : "--";
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "unlesbare Daten in movi ab Stelle " + pos
                            + " (uebergangen)");
                return;
            }
            if (daten + len > k.n) {
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "reicht \u00fcber das Dateiende (verworfen)");
                }
                if (lauf.unvollstaendig == 0) {
                    lauf.unvollstaendigAb = pos;
                }
                lauf.unvollstaendig++;
                return;
            }
            if (id.equals("LIST") && len >= 4) {
                if (k.beobachtet()) {
                    melden(k, ebene, id, pos, len, -1);
                }
                movi(k, l, lauf, daten + 4, daten + len, ebene + 1);
            } else if (id.startsWith("ix")) {
                lauf.index = true;
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "OpenDML-Standardindex");
                }
            } else if (id.startsWith(bildNr) && (id.endsWith("dc") || id.endsWith("db"))) {
                k.bilder.add(new long[] {daten, len});
                k.nutzBytes += len;
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "Einzelbild " + k.bilder.size() + ", " + len + " Byte");
                }
            } else if (id.startsWith(tonNr) && id.endsWith("wb")) {
                k.tonBloecke.add(new long[] {daten, len});
                k.nutzBytes += len;
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "Tonblock " + k.tonBloecke.size() + ", " + len + " Byte");
                }
            } else if (k.beobachtet()) {
                melden(k, ebene, id, pos, len, -1);
            }
            pos = daten + len + (len & 1);
        }
    }

    /**
     * idx1: Eintraege (Kennung, Flags, Versatz, Laenge); Versatz relativ zu
     * "movi" oder - bei manchen Schreibern - zum Dateianfang.
     */
    private static void idx1(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        lauf.index = true;
        long anzahl = (ende - start) / 16;
        if (anzahl == 0 || lauf.moviBasis < 0) {
            return;
        }
        l.setzen(start + 8);
        long erster = l.u32();
        long basis = erster >= lauf.moviBasis ? 0 : lauf.moviBasis;
        String bildNr = String.format(Locale.ROOT, "%02d", Math.max(0, lauf.bildStrom));
        long bilder = 0;
        for (long i = 0; i < anzahl; i++) {
            l.setzen(start + i * 16);
            String id = l.kennung();
            l.u32();
            long versatz = l.u32();
            long len = l.u32();
~');
  teil(q'~            long datenEnde = basis + versatz + 8 + len;
            if (datenEnde > k.n) {
                throw new Filmfehler(Meldung.VERWEIS_HINTER_ENDE, "idx1-Eintrag " + (i + 1) + " (" + id
                                     + ") endet bei Byte " + datenEnde + ", Datei hat " + k.n + " Byte")
                    .bei(start + i * 16);
            }
            if (id.startsWith(bildNr) && (id.endsWith("dc") || id.endsWith("db"))) {
                bilder++;
            }
        }
        lauf.idx1Bilder = bilder;
    }

    // ----------------------------------------------------------- Beobachter

    /** Meldet einen RIFF-Block mit kurzem Text (LIST mit ihrem Typ). */
    private static void melden(Filmkontext k, int ebene, String id, long pos, long len, int nr) throws IOException {
        String kennung = id.trim();
        String text;
        int kopf = 8;
        if (id.equals("LIST") && len >= 4 && pos + 12 <= k.n) {
            String typ = new String(k.q.bytes(pos + 8, 4), StandardCharsets.ISO_8859_1);
            kennung = "LIST " + typ.trim();
            kopf = 12;
            text = typ.equals("hdrl") ? "Kopfliste" : typ.equals("strl") ? "Stromliste" : typ.equals("movi")
                ? "Film- und Tondaten" : typ.equals("INFO") ? "Metadaten (RIFF-INFO)" : typ.equals("odml")
                ? "OpenDML-Kopf" : typ.equals("rec ") ? "Gruppe" : "Liste";
        } else if (id.equals("avih") && len >= 40 && pos + 48 <= k.n) {
            byte[] b = k.q.bytes(pos + 8, 40);
            text = "Hauptkopf: " + le32(b, 16) + " Einzelbilder, " + le32(b, 32) + " \u00d7 " + le32(b, 36) + ", "
                + le32(b, 0) + " \u00b5s je Bild, " + le32(b, 24) + " Str\u00f6me";
        } else if (id.equals("strh") && len >= 48 && pos + 56 <= k.n) {
            byte[] b = k.q.bytes(pos + 8, 48);
            text = "Stromkopf: " + new String(b, 0, 4, StandardCharsets.ISO_8859_1) + " "
                + new String(b, 4, 4, StandardCharsets.ISO_8859_1).trim() + ", Rate " + le32(b, 24) + "/" + le32(b, 20)
                + ", L\u00e4nge " + le32(b, 32);
        } else if (id.equals("strf")) {
            text = "Stromformat (BITMAPINFOHEADER oder WAVEFORMATEX)";
        } else if (id.equals("strn")) {
            text = "Stromname";
        } else if (id.equals("strd")) {
            text = "Stromdaten des Kodierers";
        } else if (id.equals("indx")) {
            text = "OpenDML-Superindex";
        } else if (id.equals("dmlh")) {
            text = "Gesamtzahl der Einzelbilder";
        } else if (id.equals("idx1")) {
            text = "Index, " + len / 16 + " Eintr\u00e4ge";
        } else if (id.equals("JUNK")) {
            text = "F\u00fcllung";
        } else {
            text = "Zusatzblock";
        }
        k.block(ebene, kennung, pos, 8 + len, kopf, text);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/film/AviLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/film/FilmLeser  (nutzt Art, Ergebnis, Format, Meldung, Optionen, Erkennung, Quelle, Senke, Abtastwerte, Filmkontext, Filmfehler, AviLeser, AtomLeser, Filmbild, Befund)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/film/FilmLeser" AS
package com.dan.ordx.film;

import com.dan.ordx.Art;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import com.dan.ordx.ton.Abtastwerte;
import java.awt.image.BufferedImage;
import java.io.EOFException;
import java.io.IOException;
import javax.imageio.ImageReader;

/**
 * Einstieg der Filmleser (Stufe 3c): AVI (AviLeser), QuickTime und MP4
 * (AtomLeser). Ein MP4 ohne Bildspur ist ein Klang (Format MP4A, wie
 * ORDAudio.format MP4).
 *
 * STRUKTUR (Standard): Kopf, Stroeme/Spuren, Lage aller Einzelbilder und
 * Tonbloecke (jeder muss in der Datei liegen), Bildrate, Dauer, Bitrate,
 * Tonspur, Metadaten, Index. VOLL: zusaetzlich alle Einzelbilder dekodieren
 * (JPEG ueber ImageIO, DIB und raw selbst), Pixel-Pruefsumme des ersten
 * Einzelbilds bei verlustfreien Filmen (DIB, raw), Ton-Pruefsumme der Tonspur.
 */
public final class FilmLeser {

    /** Ein entnommenes Einzelbild (ordx_video.einzelbild). */
    public static final class Einzelbild {
        /** Bilddatei (JPEG unveraendert, DIB/raw als BMP) oder null bei FEHLER. */
        public final byte[] daten;
        /** Analyse des Films mit Befunden; dazu format, mime, bytes, breite, hoehe des Einzelbilds. */
        public final Ergebnis ergebnis;

        Einzelbild(byte[] daten, Ergebnis ergebnis) {
            this.daten = daten;
            this.ergebnis = ergebnis;
        }
    }

    private FilmLeser() {
    }

    /**
     * Liest den Film und traegt Eigenschaften und Befunde ins Ergebnis ein.
     *
     * @param pixel Senke fuer das erste Einzelbild (VOLL, verlustfrei) oder null
     * @param ton   Senke fuer die Abtastwerte der Tonspur (VOLL) oder null
     */
    public static void lesen(Quelle q, Ergebnis e, Optionen o, Senke pixel, Senke ton) throws IOException {
        Filmkontext k = new Filmkontext(q, e);
        try {
            einlesen(k);
            if (o.tiefe() == Optionen.Tiefe.VOLL) {
                dekodieren(k, pixel, ton);
            }
        } catch (Filmfehler f) {
            verwerfen(e);
            e.befundBei(f.versatz(), f.meldung(), f.werte());
        } catch (EOFException x) {
            verwerfen(e);
            e.befundBei(k.n, k.kopfGelesen ? Meldung.FILM_STRUKTUR : Meldung.FILM_KOPF, x.getMessage());
        } finally {
            abschliessen(k);
        }
    }

    private static void einlesen(Filmkontext k) throws IOException, Filmfehler {
        Format f = k.e.format();
        if (f == Format.AVI) {
            AviLeser.lesen(k);
        } else {
            AtomLeser.lesen(k);
            if (!k.bildspur && k.ton && (f == Format.MP4 || f == Format.MP4A)) {
                k.e.format(Format.MP4A);
            } else if (k.bildspur && f == Format.MP4A) {
                k.e.format(Format.MP4);
            }
        }
    }

    private static void verwerfen(Ergebnis e) {
        e.wert("pixel_sha256", null);
        e.wert("pixel_bytes", null);
        e.wert("ton_sha256", null);
        e.wert("ton_bytes", null);
    }

    /** Eigenschaften in fester Reihenfolge, die Pruefsummen zuletzt. */
    private static void abschliessen(Filmkontext k) {
        Ergebnis e = k.e;
        Object ps = e.wert("pixel_sha256");
        Object pb = e.wert("pixel_bytes");
        Object ts = e.wert("ton_sha256");
        Object tb = e.wert("ton_bytes");
        verwerfen(e);
        if (e.format() == Format.MP4A) {
            k.alsTon();
        } else {
            k.alsFilm();
        }
        e.wert("pixel_sha256", ps);
        e.wert("pixel_bytes", pb);
        e.wert("ton_sha256", ts);
        e.wert("ton_bytes", tb);
    }

    // ----------------------------------------------------------- Dekodieren

    private static void dekodieren(Filmkontext k, Senke pixel, Senke ton) throws IOException, Filmfehler {
        if (k.bildspur) {
            bilderDekodieren(k, pixel);
        }
        if (k.ton) {
            if (k.tonDarstellung == Abtastwerte.KEINE) {
                k.befund(k.bildspur ? Meldung.TONSPUR_NICHT_DEKODIERT : Meldung.TON_NICHT_DEKODIERT,
                         k.ohneTonDekoder);
            } else if (ton != null) {
                ton.verwerfen();
                long summe = 0;
                for (long[] b : k.tonBloecke) {
                    summe += Abtastwerte.dekodieren(k.q, b[0], b[1], k.tonDarstellung, ton);
                }
                k.e.wert("ton_sha256", ton.sha256());
                k.e.wert("ton_bytes", summe);
            }
        }
    }

    private static void bilderDekodieren(Filmkontext k, Senke pixel) throws IOException, Filmfehler {
        if (k.bildDekoder == Filmkontext.KEIN_DEKODER) {
            k.befund(Meldung.BILDER_NICHT_DEKODIERT, k.ohneBildDekoder);
            return;
        }
        if (k.breite == null || k.hoehe == null || k.breite <= 0 || k.hoehe <= 0) {
            throw new Filmfehler(Meldung.FILM_KOPF, "Bildmasse fehlen");
        }
        if (k.bildDekoder == Filmkontext.JPEG) {
            ImageReader r = Filmbild.jpegLeser();
            if (r == null) {
                k.befund(Meldung.BILDER_NICHT_DEKODIERT, "kein ImageIO-Leser fuer JPEG");
                return;
            }
            Filmbild.Warnungen w = new Filmbild.Warnungen();
            try {
                for (int i = 0; i < k.bilder.size(); i++) {
                    long[] b = k.bilder.get(i);
                    if (b[1] == 0) {
                        continue;
                    }
                    BufferedImage bild;
                    try {
                        bild = Filmbild.jpeg(r, k, b[0], b[1], w);
                    } catch (IOException | RuntimeException x) {
                        String m = x.getMessage();
                        throw new Filmfehler(Meldung.EINZELBILD_FEHLER, "Einzelbild " + (i + 1) + ": "
                                             + x.getClass().getSimpleName() + (m == null ? "" : ": " + m)).bei(b[0]);
                    }
                    if (bild.getWidth() != k.breite || bild.getHeight() != k.hoehe) {
                        throw new Filmfehler(Meldung.EINZELBILD_FEHLER, "Einzelbild " + (i + 1) + " hat "
                                             + bild.getWidth() + " x " + bild.getHeight() + " Pixel, der Kopf nennt "
                                             + k.breite + " x " + k.hoehe).bei(b[0]);
                    }
                }
            } finally {
                r.dispose();
            }
            for (String t : w.texte) {
                k.befund(Meldung.DEKODER_WARNUNG, t);
            }
            return;
        }
        // DIB und raw: Laenge pruefen, erstes Bild in die Pixel-Senke
        if (k.zeile <= 0 && k.bildDekoder == Filmkontext.RAW) {
            k.zeile = k.breite * 3;
        }
        long soll = Filmbild.erwartet(k);
        boolean erstes = true;
        for (int i = 0; i < k.bilder.size(); i++) {
            long[] b = k.bilder.get(i);
            if (b[1] == 0) {
                continue;
            }
            if (b[1] < soll) {
                throw new Filmfehler(Meldung.EINZELBILD_FEHLER, "Einzelbild " + (i + 1) + " hat " + b[1]
                                     + " Byte, erwartet " + soll).bei(b[0]);
            }
            if (erstes && pixel != null) {
                byte[] d = k.q.bytes(b[0], (int) soll);
                pixel.verwerfen();
                long n = Filmbild.rgba(k, d, pixel);
                k.e.wert("pixel_sha256", pixel.sha256());
                k.e.wert("pixel_bytes", n);
            }
            erstes = false;
        }
    }

    // ------------------------------------------------------------ Einzelbild

    /**
     * Entnimmt Einzelbild nr (ab 1): JPEG unveraendert (JFIF), DIB und raw als
     * BMP (BMPF). Ohne Ausnahme: Probleme stehen als Befund im Ergebnis.
     */
    public static Einzelbild einzelbild(Quelle q, String name, int nr) {
        return einzelbild(q, name, Integer.toString(nr));
    }

    /**
     * Wie oben; die Nummer als Text (aus PL/SQL: auch 1.5 oder leer, dann
     * ORDX-0413 mit dem Text, wie er kam).
     */
    public static Einzelbild einzelbild(Quelle q, String name, String nummer) {
        String text = nummer == null ? "NULL" : nummer.trim();
        int nr;
        try {
            nr = Integer.parseInt(text);
        } catch (NumberFormatException x) {
            nr = 0;
        }
        Ergebnis e = new Ergebnis();
        try {
            Erkennung.erkennen(q, name, e);
            Format f = e.format();
            if (f == null) {
                return new Einzelbild(null, e);
            }
            if (f != Format.AVI && f != Format.MOOV && f != Format.MP4 && f != Format.MP4A) {
                e.befund(Meldung.ART_FALSCH, e.art(), f, Art.VIDEO);
                return new Einzelbild(null, e);
            }
            Filmkontext k = new Filmkontext(q, e);
            try {
                einlesen(k);
            } catch (Filmfehler x) {
                e.befund(x.meldung(), x.werte());
                return new Einzelbild(null, e);
            }
            if (!k.bildspur || k.bilder.isEmpty()) {
                e.befund(Meldung.EINZELBILD_NUMMER, text, 0);
                return new Einzelbild(null, e);
            }
            if (nr < 1 || nr > k.bilder.size()) {
                e.befund(Meldung.EINZELBILD_NUMMER, text, k.bilder.size());
                return new Einzelbild(null, e);
            }
            long[] b = k.bilder.get(nr - 1);
            byte[] daten;
            Format bildformat;
            if (k.bildDekoder == Filmkontext.JPEG) {
                daten = k.q.bytes(b[0], (int) b[1]);
                bildformat = Format.JFIF;
            } else if (k.bildDekoder == Filmkontext.DIB || k.bildDekoder == Filmkontext.RAW) {
                if (k.zeile <= 0) {
                    k.zeile = k.breite * 3;
                }
                long soll = Filmbild.erwartet(k);
                if (b[1] < soll) {
                    e.befund(Meldung.EINZELBILD_FEHLER, "Einzelbild " + nr + " hat " + b[1] + " Byte, erwartet " + soll);
                    return new Einzelbild(null, e);
                }
                daten = Filmbild.bmp(k, k.q.bytes(b[0], (int) soll));
                bildformat = Format.BMPF;
            } else {
                e.befund(Meldung.BILDER_NICHT_DEKODIERT, k.ohneBildDekoder);
                return new Einzelbild(null, e);
            }
            Ergebnis bild = new Ergebnis();
            bild.format(bildformat);
            bild.bytes(daten.length);
            bild.wert("film", f.kennung());
            bild.wert("einzelbild", nr);
            bild.wert("einzelbilder", k.bilder.size());
            bild.wert("breite", k.breite);
            bild.wert("hoehe", k.hoehe);
            for (com.dan.ordx.Befund x : e.befunde()) {
                bild.befund(x);
            }
            return new Einzelbild(daten, bild);
        } catch (IOException x) {
            e.befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage());
        } catch (RuntimeException x) {
            e.befund(Meldung.INTERN, x.getClass().getSimpleName() + ": " + x.getMessage());
        }
        return new Einzelbild(null, e);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/film/FilmLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/WavLeser  (nutzt Meldung, Leser, Tonkontext, Tonfehler, WaveFormat, RiffInfo)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/WavLeser" AS
package com.dan.ordx.ton;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * WAV (RIFF/WAVE, Little-Endian): fmt (auch WAVE_FORMAT_EXTENSIBLE), fact,
 * LIST/INFO, data. Bloecke ungerader Laenge mit Fuellbyte; ein fehlendes
 * Fuellbyte wird toleriert (Hinweis).
 *
 * Java Sound meldet ein abgeschnittenes WAV nicht (Stufe 2c, F08) - ORDX
 * vergleicht die Laenge im data-Kopf mit den vorhandenen Byte.
 */
final class WavLeser {

    private static final long OFFEN = 0xFFFFFFFFL;

    private WavLeser() {
    }

    static void lesen(Tonkontext k) throws IOException, Tonfehler {
        Leser l = k.leser().littleEndian();
        if (k.n < 12) {
            throw new Tonfehler(Meldung.TON_KOPF, "RIFF-Kopf unvollstaendig (" + k.n + " Byte)").bei(0);
        }
        l.setzen(4);
        long riffEnde = 8 + l.u32();
        long ende = Math.min(riffEnde, k.n);
        k.block(0, "RIFF WAVE", 0, riffEnde, 12, "RIFF-Container, " + (riffEnde - 8) + " Byte");
        long fmtPos = -1;
        long factPos = -1;

        WaveFormat wf = null;
        Long fact = null;
        long datenStart = -1;
        long datenKopf = 0;
        boolean datenOffen = false;
        long pos = 12;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                if (wf != null && datenStart >= 0) {
                    k.befundBei(pos, Meldung.TON_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos + " (uebergangen)");
                    break;
                }
                throw new Tonfehler(Meldung.TON_STRUKTUR, "keine Blockkennung an Stelle " + pos).bei(pos);
            }
            if (k.beobachtet()) {
                blockMelden(k, id, pos, len);
            }
            if (id.equals("data")) {
                datenStart = daten;
                datenKopf = len;
                if (len == OFFEN || len == 0 && k.n > daten) {
                    datenOffen = true;
                    datenKopf = k.n - daten;
                    k.befundBei(pos + 4, Meldung.TON_KOPF_ABWEICHUNG, "data-Laenge " + len
                                + " (offen), Daten bis zum Dateiende");
                }
                if (daten + datenKopf >= ende) {
                    break;
                }
            } else if (daten + len > k.n) {
                if (id.equals("fmt ")) {
                    throw new Tonfehler(Meldung.TON_KOPF, "fmt-Block reicht ueber das Dateiende").bei(pos);
                }
                k.befundBei(pos, Meldung.TON_METADATEN, "Block '" + id.trim() + "' reicht ueber das Dateiende");
                break;
            } else if (id.equals("fmt ")) {
                fmtPos = pos;
                try {
                    wf = WaveFormat.lesen(k.q.bytes(daten, (int) len));
                } catch (IllegalArgumentException x) {
                    throw new Tonfehler(Meldung.TON_KOPF, x.getMessage()).bei(daten);
                }
            } else if (id.equals("fact") && len >= 4) {
                factPos = pos;
                l.setzen(daten);
                fact = l.u32();
            } else if (id.equals("LIST") && len >= 4) {
                byte[] b = k.q.bytes(daten, (int) Math.min(len, 1 << 20));
                String typ = new String(b, 0, 4, java.nio.charset.StandardCharsets.ISO_8859_1);
                if (typ.equals("INFO")) {
                    RiffInfo.bloecke(k.e, b, 4, daten, 2);
                    RiffInfo.Info info = RiffInfo.lesen(b, 4, k.e);
                    if (info.felder > 0) {
                        k.metadaten = RiffInfo.QUELLE;
                        k.zeichensatz = info.zeichensatz;
                    }
                    if (info.problem != null) {
                        k.befundBei(daten, Meldung.TON_METADATEN, info.problem);
                    }
                }
            } else if ((id.equals("id3 ") || id.equals("ID3 ")) && k.metadaten == null) {
                k.metadaten = "ID3";
            }
            pos = k.naechster(daten, len, ende, id);
        }

        if (wf == null) {
            throw new Tonfehler(Meldung.TON_KOPF, "fmt-Block fehlt");
        }
        k.kopfGelesen = true;
        k.kanaele = wf.kanaele;
        k.abtastrate = wf.abtastrate;
        k.bits = wf.bitsAngabe();
        k.kodierung = wf.kodierung();
        k.kompression = wf.kompression();
        if (wf.kanaele <= 0 || wf.abtastrate <= 0 || wf.blockAlign <= 0) {
            throw new Tonfehler(Meldung.TON_KOPF, "Kanaele " + wf.kanaele + ", Abtastrate " + wf.abtastrate
                                + ", Blockgroesse " + wf.blockAlign).bei(fmtPos);
        }
        if (datenStart < 0) {
            throw new Tonfehler(Meldung.TON_FEHLT, "data-Block fehlt");
        }

        long vorhanden = Math.min(datenKopf, k.n - datenStart);
        if (vorhanden < datenKopf) {
            k.befundBei(k.n, Meldung.TON_KUERZER, "data nennt " + datenKopf + " Byte, vorhanden sind " + vorhanden);
        } else if (!datenOffen && riffEnde > k.n) {
            k.befundBei(4, Meldung.TON_KOPF_ABWEICHUNG, "RIFF-Laenge zeigt " + (riffEnde - k.n)
                     + " Byte ueber das Dateiende");
        }
        if (riffEnde < k.n && !datenOffen) {
            k.rest(riffEnde);
        }

        if (wf.festeGroesse()) {
            k.einzelwerte = vorhanden / wf.blockAlign;
            if (vorhanden % wf.blockAlign != 0) {
                k.befundBei(datenStart + vorhanden - vorhanden % wf.blockAlign, Meldung.TON_KOPF_ABWEICHUNG,
                            "letzter Block unvollstaendig (" + vorhanden % wf.blockAlign + " von " + wf.blockAlign
                            + " Byte)");
            }
            if (fact != null && fact != k.einzelwerte && vorhanden == datenKopf) {
                k.befundBei(factPos, Meldung.TON_KOPF_ABWEICHUNG, "fact nennt " + fact + " Werte, data enthaelt "
                         + k.einzelwerte);
            }
        } else if (fact != null && vorhanden == datenKopf) {
            k.einzelwerte = fact;
        } else if (wf.werteJeBlock > 0) {
            k.einzelwerte = vorhanden / wf.blockAlign * wf.werteJeBlock;
        }

        k.datenStart = datenStart;
        k.datenLaenge = vorhanden;
        k.darstellung = wf.darstellung();
        k.dekodieren();
    }

    /** Meldet einen Block des RIFF-Containers (Ebene 1) mit kurzem Text. */
    private static void blockMelden(Tonkontext k, String id, long pos, long len) throws IOException {
        String text;
        String kennung = id;
        if (id.equals("fmt ")) {
            String t;
            try {
                WaveFormat w = WaveFormat.lesen(k.q.bytes(pos + 8, (int) Math.min(len, Math.max(0, k.n - pos - 8))));
                t = "Format " + w.kompression() + ", " + w.kanaele + " Kanal/Kan\u00e4le, " + w.abtastrate + " Hz, "
                    + w.bits + " Bit, Blockgr\u00f6\u00dfe " + w.blockAlign;
            } catch (RuntimeException x) {
                t = "Format (nicht lesbar)";
            }
            text = t;
        } else if (id.equals("data")) {
            text = "Tondaten, " + len + " Byte";
        } else if (id.equals("fact")) {
            text = "Zahl der Werte";
        } else if (id.equals("LIST") && len >= 4 && pos + 12 <= k.n) {
            String typ = new String(k.q.bytes(pos + 8, 4), java.nio.charset.StandardCharsets.ISO_8859_1);
            kennung = "LIST " + typ;
            text = typ.equals("INFO") ? "Metadaten (RIFF-INFO)" : "Liste";
        } else if (id.equals("id3 ") || id.equals("ID3 ")) {
            text = "ID3-Metadaten";
        } else if (id.equals("cue ")) {
            text = "Marken";
        } else if (id.equals("smpl")) {
            text = "Sampler-Angaben";
        } else if (id.equals("bext")) {
            text = "Broadcast-Wave-Kopf";
        } else {
            text = "Zusatzblock";
        }
        k.block(1, kennung.trim(), pos, 8 + len, id.equals("LIST") ? 12 : 8, text);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/WavLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/ton/TonLeser  (nutzt Ergebnis, Format, Meldung, Optionen, Quelle, Senke, Tonkontext, WavLeser, AuLeser, AiffLeser, Tonfehler)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/ton/TonLeser" AS
package com.dan.ordx.ton;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.EOFException;
import java.io.IOException;

/**
 * Einstieg der Tonleser (Stufe 3c): liest einen erkannten Klang je nach Format.
 *
 * STRUKTUR (Standard): Kopf, Blockfolge, Kanaele, Abtastrate, Bit, Zahl der
 * Werte, Dauer, Kennungen nach Oracle, Metadaten im richtigen Zeichensatz,
 * angegebene gegen vorhandene Datenlaenge. VOLL: zusaetzlich alle Werte
 * dekodieren und die Ton-Pruefsumme bilden (ton_sha256, Regeln in Abtastwerte).
 *
 * Bei abgeschnittenen Daten gelten die vorhandenen Werte (Entscheidung 3c-7);
 * die Kopfangabe steht im Befund.
 */
public final class TonLeser {

    private TonLeser() {
    }

    /**
     * @param senke nimmt in VOLL die 16-Bit-Werte auf; null = keine Ton-Pruefsumme
     */
    public static void lesen(Quelle q, Ergebnis e, Optionen o, Senke senke) throws IOException {
        Format f = e.format();
        Tonkontext k = new Tonkontext(q, e, o.tiefe() == Optionen.Tiefe.VOLL, senke);
        try {
            if (f == Format.WAVE) {
                WavLeser.lesen(k);
            } else if (f == Format.AUFF) {
                AuLeser.lesen(k);
            } else if (f == Format.AIFF || f == Format.AIFC) {
                AiffLeser.lesen(k);
            }
        } catch (Tonfehler t) {
            verwerfen(k);
            e.befundBei(t.versatz(), t.meldung(), t.werte());
        } catch (EOFException x) {
            verwerfen(k);
            e.befundBei(k.n, k.kopfGelesen ? Meldung.TON_STRUKTUR : Meldung.TON_KOPF, x.getMessage());
        } finally {
            k.abschliessen();
        }
    }

    private static void verwerfen(Tonkontext k) {
        k.e.wert("ton_sha256", null);
        k.e.wert("ton_bytes", null);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/ton/TonLeser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/Ordx  (nutzt BildLeser, DokumentLeser, Erkennung, FilmLeser, DigestSenke, Pruefsumme, Quelle, Senke, TonLeser, Ergebnis, Optionen, Beobachter, Art, Format, Meldung)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/Ordx" AS
package com.dan.ordx;

import com.dan.ordx.bild.BildLeser;
import com.dan.ordx.dokument.DokumentLeser;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.film.FilmLeser;
import com.dan.ordx.quelle.DigestSenke;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import com.dan.ordx.ton.TonLeser;
import java.io.IOException;

/**
 * Einstieg in die ORDX-Engine: erkennt ein Medium und liest seine Eigenschaften.
 *
 * Wirft nie: Jeder Fehler wird zum Befund, das Ergebnis traegt dann den
 * Status FEHLER. Die Datenbank-Seite (com.dan.ordx.db) und ORD_Studio rufen
 * nur diese Klasse auf.
 *
 * Ausbau: 3a Erkennung und Textangaben - 3b Bildleser (Struktur, Dekoder,
 * Pixel-Pruefsumme) - 3c Ton (WAV, AU, AIFF/AIFC), Film (AVI, QuickTime,
 * MP4), Dokument (PDF, Sprache, XML), Ton-Pruefsumme - 4c (0.4.1) Beobachter
 * fuer den Aufbau (Bloecke, Befunde an ihrer Stelle).
 */
public final class Ordx {

    private Ordx() {
    }

    /** Analyse mit Standardoptionen (Struktur, ohne Pruefsumme, ohne erwartete Art). */
    public static Ergebnis analysieren(Quelle q, String name) {
        return analysieren(q, name, Optionen.standard());
    }

    /**
     * @param q    Inhalt
     * @param name Dateiname fuer die Endungspruefung (ORDSource.srcName); null = unbekannt
     * @param o    Optionen
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o) {
        return analysieren(q, name, o, null, null);
    }

    /**
     * Wie oben, mit eigenen Senken fuer die Pruefsummen in VOLL (in der
     * Datenbank je ein BLOB, siehe com.dan.ordx.db): pixel nimmt das erste
     * Einzelbild als RGBA auf (Bilder, verlustfreie Filme), ton die Abtastwerte
     * (Klaenge, Tonspuren). Ohne Senke rechnet Java die Pruefsumme selbst.
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o, Senke pixel, Senke ton) {
        return analysieren(q, name, o, pixel, ton, null);
    }

    /**
     * Wie oben, dazu ein Beobachter, der den Aufbau des Mediums aufnimmt
     * (ab 0.4.1, Struktur-Inspektor von ORD_Studio): jeden Block mit Ebene,
     * Versatz und Laenge, jeden Befund an seiner Stelle. Das Ergebnis ist mit
     * und ohne Beobachter dasselbe. In der Datenbank gibt es keinen (null).
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o, Senke pixel, Senke ton,
                                       Beobachter beobachter) {
        Ergebnis e = new Ergebnis();
        e.beobachter(beobachter);
        try {
            Erkennung.erkennen(q, name, e);
            boolean voll = o.tiefe() == Optionen.Tiefe.VOLL;
            Senke p = pixel == null && voll ? new DigestSenke() : pixel;
            Senke t = ton == null && voll ? new DigestSenke() : ton;
            if (e.format() != null) {
                if (e.art() == Art.BILD) {
                    BildLeser.lesen(q, e, o, p);
                } else if (e.format() == Format.MOOV || e.format() == Format.MP4 || e.format() == Format.MP4A
                           || e.format() == Format.AVI) {
                    FilmLeser.lesen(q, e, o, p, t);
                } else if (e.art() == Art.AUDIO) {
                    TonLeser.lesen(q, e, o, t);
                } else if (e.art() == Art.DOKUMENT) {
                    DokumentLeser.lesen(q, e, o);
                }
            }
            artPruefen(e, o);
            if (o.pruefsumme()) {
                e.wert("sha256", Pruefsumme.sha256(q));
            }
        } catch (IOException ex) {
            e.befund(Meldung.LESEFEHLER, nachricht(ex));
        } catch (RuntimeException ex) {
            e.befund(Meldung.INTERN, nachricht(ex));
        }
        return e;
    }

    /** Erwartete Art: ein anderer Inhalt ist ein FEHLER; DOKUMENT nimmt alles (wie ORDDoc). */
    private static void artPruefen(Ergebnis e, Optionen o) {
        Art soll = o.art();
        if (soll == null || soll == Art.DOKUMENT || e.format() == null) {
            return;
        }
        if (e.art() != soll) {
            e.befund(Meldung.ART_FALSCH, e.art(), e.format(), soll);
        }
    }

    private static String nachricht(Throwable t) {
        String m = t.getMessage();
        return t.getClass().getSimpleName() + (m == null ? "" : ": " + m);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/Ordx: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Rasterleser  (nutzt Art, Befund, Ergebnis, Format, Meldung, Optionen, Ordx, Stufe, Quelle, Rasterbild, Bearbeitungsfehler, RasterSenke)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Rasterleser" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Art;
import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.quelle.Quelle;

/**
 * Liest ein Bild fuer die Werkstatt: dieselben Leser wie die Analyse (tiefe
 * voll, art=BILD), die Pixel gehen in eine RasterSenke. Ein Bild, das ORDX
 * nicht lesen kann, bricht mit dem Befund der Analyse ab (dieselbe
 * Fehlernummer wie bei set_properties); eines, das ORDX beschreibt, aber
 * nicht dekodiert (CCITT, JPEG im TIFF, verlustfreies JPEG ...), mit ORDX-0606.
 */
final class Rasterleser {

    private Rasterleser() {
    }

    /**
     * @param seite Seite (TIFF) bzw. Einzelbild, ab 0; nur TIFF kennt mehr als 0
     */
    static Rasterbild lesen(Quelle q, String name, int seite) throws Bearbeitungsfehler {
        RasterSenke s = new RasterSenke(seite);
        Optionen o = Optionen.standard().tiefe(Optionen.Tiefe.VOLL).art(Art.BILD);
        Ergebnis e = Ordx.analysieren(q, name, o, s, null);
        if (s.zuGross()) {
            throw new Bearbeitungsfehler(Meldung.ZU_GROSS, "die Quelle hat mehr als " + Rasterbild.MAX_PIXEL
                    + " Pixel");
        }
        if (e.status() == Stufe.FEHLER) {
            throw new Bearbeitungsfehler(e.ersterFehler());
        }
        int bilder = zahl(e.wert("einzelbilder"), 1);
        if (seite > 0 && e.format() != Format.TIFF) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "page gilt nur fuer TIFF, die Quelle ist " + e.format());
        }
        if (seite >= bilder) {
            throw new Bearbeitungsfehler(Meldung.SEITE_FEHLT, seite, bilder - 1);
        }
        if (!s.fertig()) {
            String grund = "nicht dekodiert";
            for (Befund b : e.befunde()) {
                if (b.meldung() == Meldung.NICHT_DEKODIERT || b.meldung() == Meldung.DEKODER_WARNUNG) {
                    grund = b.text();
                    break;
                }
            }
            throw new Bearbeitungsfehler(Meldung.QUELLE_NICHT_BEARBEITBAR, e.format() + ": " + grund);
        }
        Rasterbild r = new Rasterbild(s.breite(), s.hoehe(), s.argb());
        r.format = e.format();
        r.inhalt = (String) e.wert("inhaltsformat");
        r.kompression = (String) e.wert("kompression");
        r.einzelbilder = bilder;
        r.seite = seite;
        StringBuilder m = new StringBuilder();
        if (Boolean.TRUE.equals(e.wert("exif"))) {
            m.append("EXIF");
        }
        if (Boolean.TRUE.equals(e.wert("xmp"))) {
            m.append(m.length() > 0 ? ", " : "").append("XMP");
        }
        if (Boolean.TRUE.equals(e.wert("gps"))) {
            m.append(m.length() > 0 ? ", " : "").append("GPS");
        }
        r.metadaten = m.length() > 0 ? m.toString() : null;
        return r;
    }

    private static int zahl(Object o, int vorgabe) {
        return o instanceof Number ? ((Number) o).intValue() : vorgabe;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Rasterleser: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bearbeitung/Werkstatt  (nutzt Art, Befund, Ergebnis, Format, Meldung, Optionen, Ordx, Stufe, Mitnahme, ByteQuelle, Quelle, Ausgabebild, BildSchreiber, Schreiboptionen, Rasterbild, Bearbeitungsfehler, Rasterleser, Werkstueck, Befehl, Wasserzeichen, Bildoperationen, Inhaltsziel, Farbreduktion)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bearbeitung/Werkstatt" AS
package com.dan.ordx.bearbeitung;

import com.dan.ordx.Art;
import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.metadaten.Mitnahme;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.schreiber.Ausgabebild;
import com.dan.ordx.schreiber.BildSchreiber;
import com.dan.ordx.schreiber.Schreiboptionen;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Bildwerkstatt (ab 0.5.0): Ersatz fuer ORDImage.process und processCopy und
 * die Prozeduren von ORD_IMAGE (convert, crop, flip, grayscale, mirror, page,
 * rotate, scale); ab 0.5.1 auch applyWatermark (Text und Bild). Thumbnails
 * sind Befehle (maxScale=80 80, fixedScale=w h). Wirft nie: Fehler stehen als
 * Befund im Ergebnis.
 *
 * Ablauf in fester Reihenfolge, gleich wie die Operatoren im Befehl stehen
 * (Plan Stufe 5, Entscheidung 5): Quelle lesen (page) - cut - Skalierung -
 * rotate - mirror - flip - gamma - contrast - sharpen - transparencyFillColor
 * - Wasserzeichen (nur bei applyWatermark) - Inhaltsformat und quantize -
 * schreiben (fileFormat, compressionFormat,
 * compressionQuality, tiled, scanlineOrder). Das Ergebnis wird zum Schluss
 * mit den Lesern von ORDX analysiert; daher kommen die Attribute fuer
 * ORDImage (format, inhaltsformat, kompression, breite, hoehe, bytes).
 *
 * Metadaten der Quelle (EXIF, IPTC, XMP) gehen ab 0.7.0 mit, soweit das
 * Zielformat sie tragen kann (Plan Stufe 7, Entscheidung 5; Regeln in
 * metadaten.Mitnahme). Mit nometadata und wo das Ziel sie nicht tragen kann,
 * nennt der Hinweis ORDX-0611, was fehlt. Bis 0.6.0 gingen sie nie mit.
 */
public final class Werkstatt {

    private Werkstatt() {
    }

    /**
     * Liest das erste Einzelbild als Raster (ab 0.6.0, fuer die Merkmale): dieselben
     * Leser, Grenzen und Fehler wie beim Bearbeiten.
     */
    public static Rasterbild lesen(Quelle q, String name) throws Bearbeitungsfehler {
        return Rasterleser.lesen(q, name, 0);
    }

    /**
     * @param q      Quelle (ein Bild in einem Format, das ORDX liest)
     * @param name   Dateiname fuer die Endungspruefung oder null
     * @param befehl Befehl der Process-Sprache (null oder leer: unveraendert neu schreiben)
     */
    public static Werkstueck bearbeiten(Quelle q, String name, String befehl) {
        long t0 = System.nanoTime();
        Befehl b = null;
        try {
            b = Befehl.lesen(befehl);
            Rasterbild r = Rasterleser.lesen(q, name, b.seite());
            return bearbeiten(r, b, t0, null, mitnahme(q, r));
        } catch (Bearbeitungsfehler f) {
            return fehler(f.befund(), b);
        } catch (OutOfMemoryError f) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"), b);
        } catch (IOException | RuntimeException f) {
            String m = f.getMessage();
            return fehler(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (m == null ? "" : ": " + m)), b);
        }
    }

    /**
     * Text-Wasserzeichen (applyWatermark mit added_text, ab 0.5.1).
     *
     * @param eigenschaften Eintraege der ORD_STR_LIST ("name=wert"), je einer pro Zeile; null fuer keine
     */
    public static Werkstueck wasserzeichenText(Quelle q, String name, String text, String eigenschaften) {
        long t0 = System.nanoTime();
        try {
            Wasserzeichen w = Wasserzeichen.text(text, eigenschaften);
            Rasterbild r = Rasterleser.lesen(q, name, 0);
            return bearbeiten(r, Befehl.lesen(null), t0, w, mitnahme(q, r));
        } catch (Bearbeitungsfehler f) {
            return fehler(f.befund(), null);
        } catch (OutOfMemoryError f) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"), null);
        } catch (IOException | RuntimeException f) {
            String m = f.getMessage();
            return fehler(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (m == null ? "" : ": " + m)),
                    null);
        }
    }

    /**
     * Bild-Wasserzeichen (applyWatermark mit added_image, ab 0.5.1): das erste
     * Einzelbild von bild, mit seinem Alphakanal.
     */
    public static Werkstueck wasserzeichenBild(Quelle q, String name, Quelle bild, String bildName,
                                               String eigenschaften) {
        long t0 = System.nanoTime();
        try {
            Rasterbild zeichen;
            try {
                zeichen = Rasterleser.lesen(bild, bildName, 0);
            } catch (Bearbeitungsfehler f) {
                Befund b = f.befund();
                throw new Bearbeitungsfehler(Befund.mitText(b.meldung(), "Wasserzeichenbild: " + b.text()));
            }
            Wasserzeichen w = Wasserzeichen.bild(zeichen, eigenschaften);
            Rasterbild r = Rasterleser.lesen(q, name, 0);
            return bearbeiten(r, Befehl.lesen(null), t0, w, mitnahme(q, r));
        } catch (Bearbeitungsfehler f) {
            return fehler(f.befund(), null);
        } catch (OutOfMemoryError f) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"), null);
        } catch (IOException | RuntimeException f) {
            String m = f.getMessage();
            return fehler(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (m == null ? "" : ": " + m)),
                    null);
        }
    }

    /** Prueft einen Befehl ohne Bild: Ergebnis mit befehl (kanonisch) oder dem Befund. */
    public static Ergebnis pruefen(String befehl) {
        Ergebnis e = new Ergebnis();
        try {
            Befehl b = Befehl.lesen(befehl);
            e.wert("befehl", b.kanonisch());
            if (b.zielformat() != null) {
                e.wert("zielformat", b.zielformat().name());
            }
        } catch (Bearbeitungsfehler f) {
            e.befund(f.befund());
        }
        return e;
    }

    private static Werkstueck fehler(Befund b, Befehl befehl) {
        Ergebnis e = new Ergebnis();
        if (befehl != null) {
            e.wert("befehl", befehl.kanonisch());
        }
        e.befund(b);
        return new Werkstueck(null, e);
    }

    /** Metadaten der Quelle zum Mitnehmen; null, wenn keine (oder nicht lesbar - dann gehen sie eben nicht mit). */
    private static Mitnahme mitnahme(Quelle q, Rasterbild r) {
        try {
            return Mitnahme.lesen(q, r.format);
        } catch (IOException | RuntimeException e) {
            return null;
        }
    }

    static Werkstueck bearbeiten(Rasterbild r, Befehl b, long t0, Wasserzeichen wz, Mitnahme mit)
            throws Bearbeitungsfehler, IOException {
        List<Befund> hinweise = new ArrayList<Befund>();
        Format quellformat = r.format;
        Format ziel = b.zielformat() != null ? b.zielformat() : quellformat;
        String quellInhalt = r.inhalt;
        String quellKompression = r.kompression;

        if (b.cut != null) {
            r = Bildoperationen.ausschnitt(r, b.cut[0], b.cut[1], b.cut[2], b.cut[3]);
        }
        if (b.skaliert()) {
            r = Bildoperationen.skalieren(r, b);
        }
        if (b.mitRotate) {
            r = Bildoperationen.drehen(r, b.rotate);
        }
        if (b.mirror) {
            r = Bildoperationen.spiegeln(r);
        }
        if (b.flip) {
            r = Bildoperationen.kippen(r);
        }
        if (b.gamma != null) {
            r = Bildoperationen.gamma(r, b.gamma);
        }
        if (b.contrastProzent != null || b.contrastGrenzen != null) {
            r = Bildoperationen.kontrast(r, b.contrastProzent, b.contrastGrenzen);
        }
        if (b.sharpenKern >= 0) {
            r = Bildoperationen.schaerfen(r, b.sharpenKern, b.sharpenVerstaerkung);
        }
        if (b.fuellfarbe >= 0) {
            r = Bildoperationen.fuellen(r, b.fuellfarbe);
        }
        if (wz != null) {
            r = wz.auftragen(r);
            hinweise.addAll(wz.hinweise());
        }

        // Inhaltsformat
        Inhaltsziel z;
        if (b.contentFormat != null) {
            z = b.contentFormat;
            if (!z.erlaubt(ziel)) {
                Inhaltsziel e = z.ersatz(ziel);
                if (e == null) {
                    throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + z.kennung()
                            + " in fileFormat=" + ziel.name());
                }
                hinweise.add(new Befund(Meldung.INHALT_ANGEPASST, z.kennung(), e.kennung()));
                z = e;
            }
            if (b.contentFormat.grau && b.contentFormat.art != Ausgabebild.MONO) {
                // Grau bleibt grau, auch wenn das Ziel es als RGB oder Palette schreibt
                r = Bildoperationen.grau(r);
            }
        } else {
            Inhaltsziel quelle = Inhaltsziel.ausKennung(quellInhalt);
            if (b.fuellfarbe >= 0 && quelle != null) {
                quelle = quelle.ohneAlpha();
            }
            boolean alpha = r.hatAlpha();
            z = Inhaltsziel.vorgabe(ziel, quelle, quelle == null && r.istGrau(), alpha);
        }
        if (r.hatAlpha() && !z.mitAlpha()) {
            hinweise.add(new Befund(Meldung.TRANSPARENZ_REDUZIERT, ziel.name() + " mit " + z.kennung()
                    + " hat keinen Alphakanal, die Transparenz ist verworfen"));
        } else if (z.transparenz == Inhaltsziel.FARBE && r.hatTeiltransparenz()) {
            hinweise.add(new Befund(Meldung.TRANSPARENZ_REDUZIERT,
                    "Teiltransparenz auf eine transparente Farbe reduziert (" + z.kennung() + ")"));
        }

        // Kompression und Schreibangaben
        String k = kompression(b, ziel, quellformat, quellKompression, z);
        if (b.qualitaet >= 0 && !k.startsWith("JPEG")) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "compressionQuality gilt nur fuer JPEG ("
                    + ziel.name() + " mit " + k + ")");
        }
        if (b.tiled && ziel != Format.TIFF) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "tiled gilt nur fuer TIFF, nicht fuer "
                    + ziel.name());
        }
        if (b.scanlineOrder != null && ziel != Format.BMPF) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "scanlineOrder gilt bei ORDX nur fuer BMPF");
        }
        if ("NORMAL".equals(b.scanlineOrder) && k.equals("BMPRLE")) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "BMP mit BMPRLE steht immer von unten nach oben (scanlineOrder=normal geht nicht)");
        }
        Schreiboptionen o = new Schreiboptionen();
        o.kompression = k;
        o.qualitaet = b.jpegQualitaet();
        o.kacheln = b.tiled;
        o.vonOben = "NORMAL".equals(b.scanlineOrder);

        Ausgabebild a = Farbreduktion.umwandeln(r, z, b);
        byte[] d = BildSchreiber.schreiben(a, ziel, o);
        if (mit != null) {
            if (b.nometadata) {
                hinweise.add(new Befund(Meldung.METADATEN_NICHT_UEBERNOMMEN, mit.arten() + ": nometadata"));
            } else {
                List<String> nicht = new ArrayList<String>();
                d = mit.einbetten(d, ziel, r.breite, r.hoehe, nicht);
                for (String x : nicht) {
                    hinweise.add(new Befund(Meldung.METADATEN_NICHT_UEBERNOMMEN, x));
                }
            }
        }

        // mit der Endung des Formats: WBMP hat keine Signatur, ORDX erkennt es an der Endung
        Ergebnis e = Ordx.analysieren(new ByteQuelle(d), "ergebnis." + ziel.endungen().get(0),
                Optionen.standard().art(Art.BILD));
        if (e.status() == Stufe.FEHLER) {
            Befund f = e.ersterFehler();
            throw new Bearbeitungsfehler(Meldung.INTERN, "das geschriebene " + ziel.name()
                    + " liest ORDX nicht: " + f.code() + " " + f.text());
        }
        if (wz == null) {
            e.wert("befehl", b.kanonisch());
        } else {
            e.wert("wasserzeichen", (wz.istText ? "TEXT " : "BILD ") + wz.kanonisch());
            if (wz.istText) {
                e.wert("schrift", wz.schrift());
            }
            e.wert("logging", wz.logging());
        }
        if (r.einzelbilder > 1) {
            hinweise.add(new Befund(Meldung.NICHT_ERSTES_EINZELBILD, r.einzelbilder, r.seite));
        }
        for (Befund h : hinweise) {
            e.befund(h);
        }
        e.wert("dauer_ms", (System.nanoTime() - t0) / 1000000L);
        return new Werkstueck(d, e);
    }

    /**
     * Kompressionsformat: das verlangte (muss zum Format passen), sonst das
     * der Quelle, wenn das Format bleibt und es passt (wie Oracle), sonst die
     * Vorgabe des Formats. BMPRLE braucht eine Palette mit 4 oder 8 Bit,
     * LZWHDIFF Proben mit 8 Bit.
     */
    private static String kompression(Befehl b, Format ziel, Format quelle, String quellKompression, Inhaltsziel z)
            throws Bearbeitungsfehler {
        boolean rleGeht = z.art == Ausgabebild.LUT && (z.bits == 4 || z.bits == 8);
        boolean praediktorGeht = z.art != Ausgabebild.MONO && !(z.art == Ausgabebild.LUT && z.bits < 8);
        String k = b.compressionFormat;
        if (k != null) {
            if (!BildSchreiber.passt(ziel, k)) {
                StringBuilder m = new StringBuilder();
                for (String x : BildSchreiber.kompressionen(ziel)) {
                    m.append(m.length() > 0 ? ", " : "").append(x);
                }
                throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "compressionFormat=" + k
                        + " gibt es bei " + ziel.name() + " nicht (moeglich: " + m + ")");
            }
            if (k.equals("BMPRLE") && !rleGeht) {
                throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                        "BMPRLE braucht eine Palette mit 4 oder 8 Bit, das Ergebnis ist " + z.kennung());
            }
            if (k.equals("LZWHDIFF") && !praediktorGeht) {
                throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                        "LZWHDIFF braucht 8 Bit je Probe, das Ergebnis ist " + z.kennung());
            }
            return k;
        }
        if (ziel == quelle && quellKompression != null && BildSchreiber.passt(ziel, quellKompression)) {
            if (quellKompression.equals("BMPRLE") && !rleGeht) {
                return "NONE";
            }
            if (quellKompression.equals("LZWHDIFF") && !praediktorGeht) {
                return "LZW";
            }
            return quellKompression;
        }
        return BildSchreiber.kompressionen(ziel)[0];
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bearbeitung/Werkstatt: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/merkmal/Merkmalsrechner  (nutzt Befund, Ergebnis, Meldung, Bearbeitungsfehler, Rasterbild, Werkstatt, Quelle, Merkmale, Stichprobe)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/merkmal/Merkmalsrechner" AS
package com.dan.ordx.merkmal;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import com.dan.ordx.bearbeitung.Rasterbild;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;

/**
 * Berechnet die vier Merkmale von SQL/MM Still Image (ab 0.6.0) - Ersatz fuer
 * SI_AverageColor, SI_ColorHistogram, SI_PositionalColor und SI_Texture. Wie
 * Oracle gerechnet hat, ist mit der Bibliothek oraordim verschwunden; die
 * Regeln hier sind eigene, nach der Beschreibung im Handbuch (Grundlagen:
 * Plan Stufe 6, Entscheidungen 3 bis 6, doc/pruefung/stufe6a.md).
 *
 * Gemessen wird an der Stichprobe (hoechstens 100 Pixel Kante):
 * - Durchschnittsfarbe: Mittel je Kanal ueber das ganze Bild.
 * - Histogramm: 100 feste Felder im RGB-Wuerfel (4 x 5 x 5); je belegtem Feld
 *   die mittlere Farbe seiner Punkte und ihr Anteil, der groesste zuerst;
 *   zusammen genau 100 Prozent.
 * - Farbe nach Position: 3 x 3 Felder, je Feld die haeufigste Farbe (das
 *   vollste der 100 Farbfelder, davon die mittlere Farbe).
 * - Textur (nach Tamura, Mori, Yamawaki 1978, auf der Helligkeit):
 *   Grobheit, Kontrast, Gerichtetheit 0 bis 100, Richtung der Linien 0 bis
 *   unter 180 Grad, Anteil der Kantenpunkte 0 bis 100.
 *
 * Gerechnet wird ganzzahlig, wo es geht; sonst nur mit den Grundrechenarten,
 * sqrt und StrictMath (strictfp) - die Ergebnisse sind in jeder JVM gleich.
 */
public final strictfp class Merkmalsrechner {

    /** Fensterweiten der Grobheit: 2, 4, 8, 16 Punkte. */
    private static final int STUFEN = 4;
    /** Unterschied der Fenstermittel, ab dem eine Struktur zaehlt (Tausendstel Helligkeit). */
    private static final int SICHTBAR = 1000;
    /** Betrag des Gradienten, ab dem ein Punkt Kante ist (Tausendstel Helligkeit). */
    private static final int KANTE = 12000;

    private Merkmalsrechner() {
    }

    /**
     * Merkmale eines Bildes als Ergebnis fuer JSON: format, mime, bytes, breite,
     * hoehe, inhaltsformat, kompression, farbe, histogramm, positionen, textur
     * (Textform wie in Merkmale) und dauer_ms. Wirft nie; ein unlesbares Bild
     * ergibt den Befund der Werkstatt.
     */
    public static Ergebnis ergebnis(Quelle q, String name) {
        long t0 = System.nanoTime();
        Ergebnis e = new Ergebnis();
        try {
            Rasterbild r = Werkstatt.lesen(q, name);
            Merkmale m = rechnen(r);
            e.format(r.format());
            e.bytes(q.laenge());
            e.wert("breite", (long) r.breite());
            e.wert("hoehe", (long) r.hoehe());
            e.wert("inhaltsformat", r.inhalt());
            e.wert("kompression", r.kompression());
            e.wert("farbe", m.farbtext());
            e.wert("histogramm", m.histogrammtext());
            e.wert("positionen", m.positionstext());
            e.wert("textur", m.texturtext());
            e.wert("dauer_ms", (System.nanoTime() - t0) / 1000000L);
        } catch (Bearbeitungsfehler f) {
            e.befund(f.befund());
        } catch (OutOfMemoryError f) {
            e.befund(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"));
        } catch (IOException | RuntimeException f) {
            String t = f.getMessage();
            e.befund(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (t == null ? "" : ": " + t)));
        }
        return e;
    }

    /** Die vier Merkmale eines Rasters. */
    public static Merkmale rechnen(Rasterbild r) {
        Stichprobe s = new Stichprobe(r);
        Merkmale m = new Merkmale();
        m.farbe = s.mittel;
        histogramm(s, m);
        m.positionen = positionen(s);
        m.textur = textur(s);
        return m;
    }

    /** Eines der 100 Felder im RGB-Wuerfel: 4 Stufen Rot, je 5 Gruen und Blau. */
    static int feld(int rgb) {
        return ((rgb >> 16 & 0xFF) * 4 >> 8) * 25 + ((rgb >> 8 & 0xFF) * 5 >> 8) * 5 + ((rgb & 0xFF) * 5 >> 8);
    }

    /** Summen je Farbfeld (Gewicht, R, G, B) ueber einen Ausschnitt der Stichprobe. */
    private static long[][] felder(Stichprobe s, int x0, int y0, int x1, int y1) {
        long[][] f = new long[Merkmale.MAX_FARBEN][4];
        for (int y = y0; y < y1; y++) {
            for (int x = x0; x < x1; x++) {
                int i = y * s.breite + x;
                int g = s.deckung[i];
                if (g > 0) {
                    int p = s.rgb[i];
                    long[] z = f[feld(p)];
                    z[0] += g;
                    z[1] += (long) g * (p >> 16 & 0xFF);
                    z[2] += (long) g * (p >> 8 & 0xFF);
                    z[3] += (long) g * (p & 0xFF);
                }
            }
        }
        return f;
    }

    private static int mittel(long[] z) {
        int f = 0;
        for (int k = 1; k <= 3; k++) {
            f = f << 8 | (int) ((2 * z[k] + z[0]) / (2 * z[0]));
        }
        return f;
    }

    private static void histogramm(Stichprobe s, Merkmale m) {
        long[][] f = felder(s, 0, 0, s.breite, s.hoehe);
        long summe = 0;
        for (long[] z : f) {
            summe += z[0];
        }
        // Anteile in Zehntausendstel Prozent; der Rest geht an die groessten Reste, Summe genau 100 Prozent
        long[] anteil = new long[f.length];
        long[] rest = new long[f.length];
        long offen = Merkmale.GANZ;
        for (int i = 0; i < f.length; i++) {
            anteil[i] = f[i][0] * Merkmale.GANZ / summe;
            rest[i] = f[i][0] * Merkmale.GANZ % summe;
            offen -= anteil[i];
        }
        while (offen > 0) {
            int b = 0;
            for (int i = 1; i < f.length; i++) {
                if (rest[i] > rest[b]) {
                    b = i;
                }
            }
            anteil[b]++;
            rest[b] = -1;
            offen--;
        }
        int n = 0;
        for (long a : anteil) {
            n += a > 0 ? 1 : 0;
        }
        m.farben = new int[n];
        m.anteile = new int[n];
        for (int k = 0; k < n; k++) {
            int b = -1;
            for (int i = 0; i < f.length; i++) {
                if (anteil[i] > 0 && (b < 0 || anteil[i] > anteil[b])) {
                    b = i;
                }
            }
            m.farben[k] = mittel(f[b]);
            m.anteile[k] = (int) anteil[b];
            anteil[b] = 0;
        }
    }

    private static int[] positionen(Stichprobe s) {
        int[] p = new int[Merkmale.FELDER];
        for (int i = 0; i < p.length; i++) {
            int x0 = i % 3 * s.breite / 3;
            int y0 = i / 3 * s.hoehe / 3;
            long[][] f = felder(s, x0, y0, Math.max(x0 + 1, (i % 3 + 1) * s.breite / 3),
                    Math.max(y0 + 1, (i / 3 + 1) * s.hoehe / 3));
            int b = 0;
            for (int k = 1; k < f.length; k++) {
                if (f[k][0] > f[b][0]) {
                    b = k;
                }
            }
            // ganz durchsichtiges Feld: die Durchschnittsfarbe
            p[i] = f[b][0] == 0 ? s.mittel : mittel(f[b]);
        }
        return p;
    }

    // -------------------------------------------------------------- Textur

    private static int[] textur(Stichprobe s) {
        int w = s.breite;
        int h = s.hoehe;
        // Helligkeit in Tausendsteln; wo nichts deckt, die mittlere
        int grund = hell(s.mittel);
        int[] y = new int[w * h];
        for (int i = 0; i < y.length; i++) {
            y[i] = s.deckung[i] > 0 ? hell(s.rgb[i]) : grund;
        }
        int[] t = new int[Merkmale.TEXTURWERTE];
        t[Merkmale.GROBHEIT] = grobheit(y, w, h);
        t[Merkmale.KONTRAST] = kontrast(y, s.deckung);
        kanten(y, s.deckung, w, h, t);
        return t;
    }

    private static int hell(int rgb) {
        return 299 * (rgb >> 16 & 0xFF) + 587 * (rgb >> 8 & 0xFF) + 114 * (rgb & 0xFF);
    }

    /**
     * Je Punkt die groesste Fensterweite (2 bis 16), bei der sich benachbarte
     * Fenster fast am staerksten (ab 90 Prozent) unterscheiden. Mittel ueber die Punkte mit sichtbarem
     * Unterschied, 16 = 100; ein Bild ganz ohne Struktur hat 100. Glatte
     * Flaechen zaehlen nicht mit (wie viel davon da ist, sagt der Anteil der
     * Kantenpunkte).
     */
    private static int grobheit(int[] y, int w, int h) {
        long[] s = new long[(w + 1) * (h + 1)];
        for (int j = 0; j < h; j++) {
            for (int i = 0; i < w; i++) {
                s[(j + 1) * (w + 1) + i + 1] = s[j * (w + 1) + i + 1] + s[(j + 1) * (w + 1) + i]
                        - s[j * (w + 1) + i] + y[j * w + i];
            }
        }
        long summe = 0;
        long n = 0;
        long[] e = new long[STUFEN + 1];
        for (int j = 0; j < h; j++) {
            for (int i = 0; i < w; i++) {
                long bester = 0;
                int stufen = 0;
                for (int k = 1; k <= STUFEN; k++) {
                    int a = 1 << k - 1;     // halbe Fensterweite
                    if (i < 2 * a || j < 2 * a || i + 2 * a > w || j + 2 * a > h) {
                        break;
                    }
                    long quer = Math.abs(fenster(s, w, i, j - a, 2 * a) - fenster(s, w, i - 2 * a, j - a, 2 * a));
                    long hoch = Math.abs(fenster(s, w, i - a, j, 2 * a) - fenster(s, w, i - a, j - 2 * a, 2 * a));
                    // auf das groesste Fenster (16 x 16) hochgerechnet, damit ganzzahlig verglichen wird
                    e[k] = Math.max(quer, hoch) << 2 * (STUFEN - k);
                    bester = Math.max(bester, e[k]);
                    stufen = k;
                }
                if (bester >= (long) SICHTBAR << 2 * STUFEN) {
                    while (10 * e[stufen] < 9 * bester) {
                        stufen--;
                    }
                    summe += 1L << stufen;
                    n++;
                }
            }
        }
        if (n == 0) {
            return Merkmale.GANZ;
        }
        return (int) ((2 * summe * Merkmale.GANZ + n * (1L << STUFEN)) / (2 * n * (1L << STUFEN)));
    }

    /** Summe der Helligkeit im Quadrat ab (x, y) mit der Kante a. */
    private static long fenster(long[] s, int w, int x, int y, int a) {
        int z = w + 1;
        return s[(y + a) * z + x + a] - s[y * z + x + a] - s[(y + a) * z + x] + s[y * z + x];
    }

    /**
     * Kontrast nach Tamura: Standardabweichung durch die vierte Wurzel der
     * Woelbung; halb Schwarz, halb Weiss ergibt 100.
     */
    private static int kontrast(int[] y, int[] deckung) {
        double n = 0;
        double summe = 0;
        for (int i = 0; i < y.length; i++) {
            n += deckung[i];
            summe += (double) deckung[i] * y[i];
        }
        double mittel = summe / n;
        double m2 = 0;
        double m4 = 0;
        for (int i = 0; i < y.length; i++) {
            double d = (y[i] - mittel) / 1000.0;
            double q = d * d;
            m2 += deckung[i] * q;
            m4 += deckung[i] * (q * q);
        }
        m2 /= n;
        m4 /= n;
        if (m2 < 1e-6) {
            return 0;
        }
        double woelbung = m4 / (m2 * m2);
        return rund(Math.sqrt(m2) / Math.sqrt(Math.sqrt(woelbung)) / 1.275, 100);
    }

    /** Gerichtetheit, Richtung und Kantenanteil aus den Gradienten (Prewitt). */
    private static void kanten(int[] y, int[] deckung, int w, int h, int[] t) {
        double c = 0;
        double s = 0;
        long kanten = 0;
        long punkte = 0;
        for (int j = 1; j < h - 1; j++) {
            for (int i = 1; i < w - 1; i++) {
                int p = j * w + i;
                if (!gedeckt(deckung, p, w)) {
                    continue;
                }
                punkte++;
                long gx = (long) y[p - w + 1] + y[p + 1] + y[p + w + 1] - y[p - w - 1] - y[p - 1] - y[p + w - 1];
                long gy = (long) y[p + w - 1] + y[p + w] + y[p + w + 1] - y[p - w - 1] - y[p - w] - y[p - w + 1];
                if (Math.abs(gx) + Math.abs(gy) < 2L * KANTE) {
                    continue;
                }
                kanten++;
                double q = (double) (gx * gx + gy * gy);
                c += (gx * gx - gy * gy) / q;
                s += 2.0 * gx * gy / q;
            }
        }
        if (kanten == 0) {
            return;
        }
        t[Merkmale.GERICHTET] = rund(Math.sqrt(c * c + s * s) / kanten * 100.0, 100);
        // Winkel des Gradienten (y nach unten) -> Richtung der Linie (y nach oben)
        double grad = 90.0 - StrictMath.atan2(s, c) * 90.0 / 3.141592653589793;
        int r = rund(grad < 0 ? grad + 180.0 : grad, 180);
        t[Merkmale.RICHTUNG] = r >= 180 * Merkmale.EINHEIT ? r - 180 * Merkmale.EINHEIT : r;
        t[Merkmale.KANTEN] = (int) ((2 * kanten * Merkmale.GANZ + punkte) / (2 * punkte));
    }

    private static boolean gedeckt(int[] deckung, int p, int w) {
        for (int j = -w; j <= w; j += w) {
            if (deckung[p + j - 1] == 0 || deckung[p + j] == 0 || deckung[p + j + 1] == 0) {
                return false;
            }
        }
        return true;
    }

    private static int rund(double d, int hoechstens) {
        return (int) Math.min((long) hoechstens * Merkmale.EINHEIT, (long) Math.floor(d * Merkmale.EINHEIT + 0.5));
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/merkmal/Merkmalsrechner: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/metadaten/Metadatenwerkstatt  (nutzt Art, Befund, Ergebnis, Format, Meldung, Optionen, Ordx, Stufe, Werkstueck, Erkennung, ByteQuelle, Quelle, Fundstellen, Xmp, Metadatenfehler, ExifDokument, Iptc, Einbetten, IfdSchreiber, TiffStruktur)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/metadaten/Metadatenwerkstatt" AS
package com.dan.ordx.metadaten;

import com.dan.ordx.Art;
import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Metadaten von Bildern (ab 0.7.0): Ersatz fuer getMetadata (lesen) und
 * putMetadata (xmpSchreiben) von ORDImage und ORD_IMAGE. Wirft nie: Fehler
 * stehen als Befund im Ergebnis.
 *
 * Lesen liefert die Dokumente nach Oracles Schemata exif, iptc und xmp in
 * der Reihenfolge XMP, EXIF, IPTC (Oracle: ORDIMAGE, XMP, EXIF, IPTC-IIM;
 * ordImageAttributes setzt die Datenbank davor, sie kennt die Eigenschaften
 * schon). Ein Dokument gibt es nur, wenn die Datei die Art enthaelt und
 * mindestens ein Feld des Schemas darin vorkommt.
 */
public final class Metadatenwerkstatt {

    /** Ergebnis des Lesens: die Dokumente einzeln und zusammen. */
    public static final class Lesung {
        public final Ergebnis ergebnis;
        public final String xmp;
        public final String exif;
        public final String iptc;

        Lesung(Ergebnis ergebnis, String xmp, String exif, String iptc) {
            this.ergebnis = ergebnis;
            this.xmp = xmp;
            this.exif = exif;
            this.iptc = iptc;
        }

        /** Alle Dokumente in einem Element metadaten (ohne Namensraum), je mit seinem eigenen. */
        public String xml() {
            StringBuilder sb = new StringBuilder("<metadaten>\n");
            for (String d : new String[] {xmp, exif, iptc}) {
                if (d != null) {
                    sb.append(d);
                }
            }
            return sb.append("</metadaten>\n").toString();
        }

        public int anzahl() {
            return (xmp != null ? 1 : 0) + (exif != null ? 1 : 0) + (iptc != null ? 1 : 0);
        }
    }

    private Metadatenwerkstatt() {
    }

    /** Normalisiert den Metadatentyp; null = gibt es nicht. IPTC-IIM und IPTC sind dasselbe. */
    public static String typ(String t) {
        String u = t == null ? "ALL" : t.trim().toUpperCase(Locale.ROOT);
        if (u.isEmpty()) {
            return "ALL";
        }
        if (u.equals("IPTC-IIM")) {
            return "IPTC";
        }
        if (u.equals("ALL") || u.equals("ORDIMAGE") || u.equals("EXIF") || u.equals("IPTC") || u.equals("XMP")) {
            return u;
        }
        return null;
    }

    /**
     * @param q    Bild
     * @param name Dateiname oder null
     * @param typ  ALL, ORDIMAGE, EXIF, IPTC (auch IPTC-IIM) oder XMP; null = ALL
     */
    public static Lesung lesen(Quelle q, String name, String typ) {
        Ergebnis e = new Ergebnis();
        String t = typ(typ);
        if (t == null) {
            e.befund(Meldung.METADATENTYP_UNBEKANNT, typ);
            return new Lesung(e, null, null, null);
        }
        e.wert("metadatentyp", t);
        String xmp = null;
        String exif = null;
        String iptc = null;
        try {
            Erkennung.erkennen(q, name, e);
            Format f = e.format();
            if (f == null || f.art() != Art.BILD || t.equals("ORDIMAGE")) {
                return new Lesung(e, null, null, null);
            }
            Fundstellen.Roh r = Fundstellen.lesen(q, f);
            List<String> hinweise = new ArrayList<String>();
            List<String> fehler = new ArrayList<String>(r.fehler);
            if (r.xmp != null && (t.equals("ALL") || t.equals("XMP"))) {
                try {
                    xmp = Xmp.dokument(r.xmp);
                } catch (Metadatenfehler x) {
                    fehler.add(x.getMessage());
                }
            }
            if (r.exif0 != null && (t.equals("ALL") || t.equals("EXIF"))) {
                exif = ExifDokument.dokument(r.exif, r.exif0, hinweise, fehler);
            }
            if (r.iim != null && (t.equals("ALL") || t.equals("IPTC"))) {
                try {
                    iptc = Iptc.dokument(Iptc.saetze(r.iim), hinweise);
                } catch (Metadatenfehler x) {
                    fehler.add("IPTC: " + x.getMessage());
                }
            }
            if (!r.leer()) {
                e.wert("metadaten", r.arten());
            }
            for (String x : fehler) {
                e.befund(Meldung.METADATEN_FEHLER, x);
            }
            for (String x : hinweise) {
                e.befund(Meldung.METADATUM_AUSGELASSEN, x);
            }
        } catch (IOException x) {
            e.befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage());
        } catch (RuntimeException x) {
            e.befund(Meldung.INTERN, x.getClass().getSimpleName() + (x.getMessage() == null ? "" : ": "
                                                                       + x.getMessage()));
        }
        Lesung l = new Lesung(e, xmp, exif, iptc);
        e.wert("dokumente", l.anzahl());
        return l;
    }

    /**
     * Schreibt XMP in ein Bild (putMetadata, nur XMP wie bei Oracle): JPEG,
     * TIFF, PNG und GIF; vorhandenes XMP wird ersetzt, alles andere bleibt.
     * Das Werkstueck traegt die neue Datei und ihre Analyse (dazu xmp_bytes und
     * kodierung) oder einen Befund mit Status FEHLER und keine Daten.
     *
     * @param xmpDokument ein Dokument xmpMetadata nach Oracles Schema xmp
     * @param kodierung   UTF-8 (Vorgabe), UTF-16 (= UTF-16BE), UTF-16BE oder UTF-16LE; PNG und GIF nur UTF-8
     */
    public static Werkstueck xmpSchreiben(Quelle q, String name, String xmpDokument, String kodierung) {
        Ergebnis e0 = new Ergebnis();
        try {
            String rdf;
            try {
                rdf = Xmp.rdfAusDokument(xmpDokument == null ? "" : xmpDokument);
            } catch (Metadatenfehler f) {
                return fehler(new Befund(Meldung.XMP_UNGUELTIG, f.getMessage()));
            }
            Charset cs = Xmp.kodierung(kodierung);
            if (cs == null) {
                return fehler(new Befund(Meldung.KODIERUNG_UNGUELTIG, kodierung,
                                         "nur UTF-8, UTF-16, UTF-16BE oder UTF-16LE"));
            }
            Erkennung.erkennen(q, name, e0);
            Format f = e0.format();
            if (f == null) {
                return new Werkstueck(null, e0);
            }
            if (f != Format.JFIF && f != Format.TIFF && f != Format.PNGF && f != Format.GIFF) {
                return fehler(new Befund(Meldung.XMP_NICHT_SCHREIBBAR, f.name()));
            }
            if ((f == Format.PNGF || f == Format.GIFF) && cs != StandardCharsets.UTF_8) {
                return fehler(new Befund(Meldung.KODIERUNG_UNGUELTIG, kodierung, f.name() + " traegt XMP nur in UTF-8"));
            }
            byte[] paket = Xmp.paket(rdf, cs);
            if (f == Format.JFIF && paket.length > Xmp.JPEG_GRENZE) {
                return fehler(new Befund(Meldung.XMP_ZU_GROSS, "JFIF", paket.length, Xmp.JPEG_GRENZE));
            }
            long n = q.laenge();
            if (n > Integer.MAX_VALUE - (1 << 20)) {
                return fehler(new Befund(Meldung.ZU_GROSS, n + " Byte"));
            }
            byte[] d = q.bytes(0, (int) n);
            byte[] neu;
            try {
                if (f == Format.JFIF) {
                    neu = Einbetten.jpeg(d, null, null, paket, true);
                } else if (f == Format.PNGF) {
                    neu = Einbetten.png(d, null, paket, true);
                } else if (f == Format.GIFF) {
                    neu = Einbetten.gif(d, paket, true);
                } else {
                    java.util.List<IfdSchreiber.Eintrag> l = new ArrayList<IfdSchreiber.Eintrag>();
                    l.add(IfdSchreiber.Eintrag.wert(TiffStruktur.XMP, 7, paket.length, paket));
                    neu = Einbetten.tiff(d, l);
                }
            } catch (Metadatenfehler x) {
                return fehler(new Befund(Meldung.STRUKTUR_FEHLER, x.getMessage()));
            }
            Ergebnis e = Ordx.analysieren(new ByteQuelle(neu), name, Optionen.standard().art(Art.BILD));
            if (e.status() == Stufe.FEHLER) {
                Befund b = e.ersterFehler();
                return fehler(new Befund(Meldung.INTERN, "das geschriebene " + f.name() + " liest ORDX nicht: "
                                                         + b.code() + " " + b.text()));
            }
            e.wert("xmp_bytes", paket.length);
            e.wert("kodierung", cs.name());
            return new Werkstueck(neu, e);
        } catch (IOException x) {
            return fehler(new Befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage()));
        } catch (OutOfMemoryError x) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"));
        } catch (RuntimeException x) {
            return fehler(new Befund(Meldung.INTERN, x.getClass().getSimpleName()
                                                     + (x.getMessage() == null ? "" : ": " + x.getMessage())));
        }
    }

    private static Werkstueck fehler(Befund b) {
        Ergebnis e = new Ergebnis();
        e.befund(b);
        return new Werkstueck(null, e);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/metadaten/Metadatenwerkstatt: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/xml/MediumXml  (nutzt Befund, Ergebnis, Metadatum, Version)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/xml/MediumXml" AS
package com.dan.ordx.xml;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Metadatum;
import com.dan.ordx.Version;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Das Ergebnis einer Analyse als XML - der Inhalt von comments (ORDAudio,
 * ORDVideo, ORDDoc) bei set_properties mit p_set_comments = TRUE (Stufe 3c,
 * Entscheidung 5). Oracle schrieb dort "format and application properties in
 * XML form" ohne festes Schema; ORDX hat einen eigenen Namensraum:
 *
 * <pre>
 * &lt;medium xmlns="urn:ordx:medium:1" ordx="0.4.1" status="OK"&gt;
 *   &lt;art&gt;AUDIO&lt;/art&gt; &lt;format&gt;WAVE&lt;/format&gt; &lt;mime&gt;...&lt;/mime&gt; &lt;bytes&gt;...&lt;/bytes&gt;
 *   &lt;eigenschaften&gt;&lt;eigenschaft name="kanaele"&gt;2&lt;/eigenschaft&gt; ...&lt;/eigenschaften&gt;
 *   &lt;metadaten quelle="RIFF-INFO"&gt;&lt;feld id="INAM" name="titel"&gt;...&lt;/feld&gt; ...&lt;/metadaten&gt;
 *   &lt;befunde&gt;&lt;befund code="ORDX-0302" stufe="WARNUNG"&gt;...&lt;/befund&gt;&lt;/befunde&gt;
 * &lt;/medium&gt;
 * </pre>
 *
 * Die Metadaten stehen so, wie sie in der Datei stehen (im richtigen
 * Zeichensatz dekodiert) - Grundlage fuer KA_METADATEN und den CTX-Index
 * (Stufe 7). Das XML ist ein Java-String; Zeichen, die XML 1.0 nicht erlaubt,
 * werden ausgelassen.
 */
public final class MediumXml {

    public static final String NAMENSRAUM = "urn:ordx:medium:1";

    private MediumXml() {
    }

    public static String schreiben(Ergebnis e) {
        StringBuilder sb = new StringBuilder(4096);
        sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
        sb.append("<medium xmlns=\"").append(NAMENSRAUM).append("\" ordx=\"").append(Version.ENGINE)
          .append("\" status=\"").append(e.status().name()).append("\">\n");
        element(sb, "  ", "art", e.art() == null ? null : e.art().name());
        element(sb, "  ", "format", e.format() == null ? null : e.format().kennung());
        element(sb, "  ", "mime", e.mime());
        element(sb, "  ", "bytes", e.bytes() < 0 ? null : Long.toString(e.bytes()));
        element(sb, "  ", "endung", e.endung());
        element(sb, "  ", "erkannt", e.erkannt());
        if (!e.werte().isEmpty()) {
            sb.append("  <eigenschaften>\n");
            for (Map.Entry<String, Object> w : e.werte().entrySet()) {
                if (w.getValue() == null) {
                    continue;
                }
                sb.append("    <eigenschaft name=\"");
                text(sb, w.getKey(), true);
                sb.append("\">");
                text(sb, String.valueOf(w.getValue()), false);
                sb.append("</eigenschaft>\n");
            }
            sb.append("  </eigenschaften>\n");
        }
        Map<String, List<Metadatum>> gruppen = new LinkedHashMap<String, List<Metadatum>>();
        for (Metadatum m : e.metadaten()) {
            List<Metadatum> l = gruppen.get(m.quelle());
            if (l == null) {
                l = new ArrayList<Metadatum>();
                gruppen.put(m.quelle(), l);
            }
            l.add(m);
        }
        for (Map.Entry<String, List<Metadatum>> g : gruppen.entrySet()) {
            sb.append("  <metadaten quelle=\"");
            text(sb, g.getKey(), true);
            sb.append('"');
            Object zs = e.wert("zeichensatz");
            if (zs != null && g.getKey().equals(e.wert("metadaten"))) {
                sb.append(" zeichensatz=\"");
                text(sb, zs.toString(), true);
                sb.append('"');
            }
            sb.append(">\n");
            for (Metadatum m : g.getValue()) {
                sb.append("    <feld id=\"");
                text(sb, m.id(), true);
                sb.append('"');
                if (m.name() != null) {
                    sb.append(" name=\"");
                    text(sb, m.name(), true);
                    sb.append('"');
                }
                sb.append('>');
                text(sb, m.text(), false);
                sb.append("</feld>\n");
            }
            sb.append("  </metadaten>\n");
        }
        if (!e.befunde().isEmpty()) {
            sb.append("  <befunde>\n");
            for (Befund b : e.befunde()) {
                sb.append("    <befund code=\"").append(b.code()).append("\" stufe=\"").append(b.stufe().name())
                  .append("\">");
                text(sb, b.text(), false);
                sb.append("</befund>\n");
            }
            sb.append("  </befunde>\n");
        }
        sb.append("</medium>\n");
        return sb.toString();
    }

    private static void element(StringBuilder sb, String einzug, String name, String wert) {
        if (wert == null) {
            return;
        }
        sb.append(einzug).append('<').append(name).append('>');
        text(sb, wert, false);
        sb.append("</").append(name).append(">\n");
    }

    /** Maskiert &amp; &lt; &gt; (und in Attributen &quot;); laesst in XML 1.0 verbotene Zeichen aus. */
    static void text(StringBuilder sb, String s, boolean attribut) {
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '&') {
                sb.append("&amp;");
            } else if (c == '<') {
                sb.append("&lt;");
            } else if (c == '>') {
                sb.append("&gt;");
            } else if (c == '"' && attribut) {
                sb.append("&quot;");
            } else if (c == '\n' || c == '\r' || c == '\t') {
                sb.append(attribut ? "&#" + (int) c + ";" : String.valueOf(c));
            } else if (c < 0x20 || c == 0xFFFE || c == 0xFFFF) {
                continue;
            } else if (Character.isHighSurrogate(c)) {
                if (i + 1 < s.length() && Character.isLowSurrogate(s.charAt(i + 1))) {
                    sb.append(c).append(s.charAt(++i));
                }
            } else if (Character.isLowSurrogate(c)) {
                continue;
            } else {
                sb.append(c);
            }
        }
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/xml/MediumXml: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/db/OrdxDb  (nutzt Ergebnis, Format, Meldung, Optionen, Ordx, Version, Bearbeitungsfehler, Werkstatt, Werkstueck, FilmLeser, JsonSchreiber, Aehnlichkeit, Merkmalsrechner, Metadatenwerkstatt, PufferQuelle, Pruefsumme, Quelle, MediumXml, BlobSenke, LobQuelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/db/OrdxDb" AS
package com.dan.ordx.db;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Version;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.film.FilmLeser;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.merkmal.Aehnlichkeit;
import com.dan.ordx.merkmal.Merkmalsrechner;
import com.dan.ordx.metadaten.Metadatenwerkstatt;
import com.dan.ordx.quelle.PufferQuelle;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.xml.MediumXml;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BFILE;
import oracle.sql.BLOB;
import oracle.sql.CLOB;

/**
 * Einstieg aus PL/SQL (Aufrufspezifikationen im Paket ORDX_ENGINE).
 * Einzige Klasse, die von aussen aufgerufen wird.
 *
 * Alle Methoden liefern Text und werfen nicht: Die Analyse kommt als JSON
 * zurueck (Schluessel wie im Manifest, siehe Ergebnis), Fehler als Befund mit
 * Status FEHLER. PL/SQL entscheidet, ob daraus eine Ausnahme wird.
 * Ein BFILE wird hier geoeffnet und wieder geschlossen, falls der Aufrufer
 * es nicht schon geoeffnet hat.
 *
 * Pruefsummen ueber Pixel und Abtastwerte (tiefe=voll) schreibt Java in
 * temporaere BLOBs von ORDX_FORMAT; DBMS_CRYPTO rechnet. Das XML fuer comments
 * (Stufe 3c) schreibt Java in einen temporaeren CLOB, ein entnommenes
 * Einzelbild in einen temporaeren BLOB.
 */
public final class OrdxDb {

    /** Obergrenze fuer die Rueckgabe als VARCHAR2 (32767 Byte, JSON ist ASCII). */
    static final int MAX_JSON = 32000;
    /** Schreibbloecke fuer CLOB (Zeichen) und BLOB (Byte). */
    private static final int BLOCK = 32000;

    private OrdxDb() {
    }

    /** Engine-Version, z. B. 0.3.0. */
    public static String version() {
        return Version.ENGINE;
    }

    // ------------------------------------------------------------- Analyse

    /** Analyse eines BLOB; name = Dateiname fuer die Endungspruefung (darf NULL sein). */
    public static String analysierenBlob(BLOB inhalt, String name, String optionen) {
        return blob(inhalt, name, optionen, null, null, null);
    }

    /** Analyse eines BFILE (Quellart FILE); name wie oben, sonst der Dateiname des BFILE. */
    public static String analysierenBfile(BFILE datei, String name, String optionen) {
        return bfile(datei, name, optionen, null, null, null);
    }

    /**
     * Analyse mit Ablagen fuer PL/SQL: mit tiefe=voll gehen die Pixel des
     * ersten Einzelbilds (RGBA) in pixel[0] und die Abtastwerte (16 Bit) in
     * ton[0] - temporaere BLOBs von ORDX_FORMAT; das JSON nennt dann
     * pixel_bytes bzw. ton_bytes, und PL/SQL traegt die Pruefsummen nach
     * (DBMS_CRYPTO). Das XML fuer comments (Stufe 3c) geht in xml[0], einen
     * temporaeren CLOB. Jede Ablage darf NULL sein: ohne Pixel- oder Ton-BLOB
     * rechnet Java diese Pruefsumme selbst (langsam), ohne CLOB gibt es kein XML.
     */
    public static String analysierenBlobVoll(BLOB inhalt, String name, String optionen, BLOB[] pixel, BLOB[] ton,
                                             CLOB[] xml) {
        return blob(inhalt, name, optionen, senke(pixel), senke(ton), xml);
    }

    /** Wie analysierenBlobVoll fuer ein BFILE. */
    public static String analysierenBfileVoll(BFILE datei, String name, String optionen, BLOB[] pixel, BLOB[] ton,
                                              CLOB[] xml) {
        return bfile(datei, name, optionen, senke(pixel), senke(ton), xml);
    }

    private static BlobSenke senke(BLOB[] b) {
        return b == null || b.length == 0 || b[0] == null ? null : new BlobSenke(b[0]);
    }

    private static String blob(BLOB inhalt, String name, String optionen, BlobSenke pixel, BlobSenke ton,
                               CLOB[] xml) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        try {
            return ausgeben(Ordx.analysieren(new PufferQuelle(new LobQuelle(inhalt)), name, o, pixel, ton), xml);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    private static String bfile(BFILE datei, String name, String optionen, BlobSenke pixel, BlobSenke ton,
                                CLOB[] xml) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        boolean selbstGeoeffnet = false;
        try {
            // In der Regel hat PL/SQL (ORDX_FORMAT) die Datei schon mit den Rechten
            // des Aufrufers geoeffnet; nur sonst wird hier geprueft und geoeffnet.
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return ausgeben(Ordx.analysieren(new PufferQuelle(new LobQuelle(datei)), n, o, pixel, ton), xml);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // Schliessen ist best effort; die Sitzung schliesst offene BFILEs ohnehin
                }
            }
        }
    }

    /** JSON zurueck, XML (falls gewuenscht) in den CLOB. */
    private static String ausgeben(Ergebnis e, CLOB[] xml) throws SQLException {
        if (xml != null && xml.length > 0 && xml[0] != null) {
            schreiben(xml[0], MediumXml.schreiben(e));
        }
        return json(e);
    }

    /** Schreibt Text blockweise in einen CLOB (vorher geleert). */
    static void schreiben(CLOB ziel, String text) throws SQLException {
        ziel.truncate(0);
        long pos = 1;
        for (int i = 0; i < text.length(); i += BLOCK) {
            String stueck = text.substring(i, Math.min(text.length(), i + BLOCK));
            ziel.setString(pos, stueck);
            pos += stueck.length();
        }
    }

    /** Schreibt Byte blockweise in einen BLOB (vorher geleert). */
    static void schreiben(BLOB ziel, byte[] daten) throws SQLException {
        ziel.truncate(0);
        for (int i = 0; i < daten.length; i += BLOCK) {
            int len = Math.min(BLOCK, daten.length - i);
            byte[] stueck = new byte[len];
            System.arraycopy(daten, i, stueck, 0, len);
            ziel.setBytes(i + 1, stueck);
        }
    }

    // ---------------------------------------------------------- Einzelbild

    /**
     * Entnimmt Einzelbild nr (ab 1) eines Films nach ziel[0] (temporaerer BLOB):
     * JPEG unveraendert, DIB/raw als BMP. Das JSON nennt format, mime, bytes,
     * breite, hoehe, einzelbild und einzelbilder (oder Befunde, Status FEHLER).
     * Die Nummer kommt als Text, damit auch 1.5 oder NULL eine klare Meldung
     * ergeben (ORDX-0413, ORA-20707).
     */
    public static String einzelbildBlob(BLOB inhalt, String name, String nr, BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return einzelbild(new PufferQuelle(new LobQuelle(inhalt)), name, nr, ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie einzelbildBlob fuer ein BFILE. */
    public static String einzelbildBfile(BFILE datei, String name, String nr, BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            return einzelbild(new PufferQuelle(new LobQuelle(datei)), name != null ? name : datei.getName(), nr, ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    private static String einzelbild(Quelle q, String name, String nr, BLOB[] ziel) throws SQLException {
        FilmLeser.Einzelbild b = FilmLeser.einzelbild(q, name, nr);
        if (b.daten != null && ziel != null && ziel.length > 0 && ziel[0] != null) {
            schreiben(ziel[0], b.daten);
        }
        return json(b.ergebnis);
    }

    // -------------------------------------------- Bildwerkstatt (ab 0.5.0)

    /**
     * Bearbeitet ein Bild nach einem Befehl der Process-Sprache (ORDImage.
     * process/processCopy) und schreibt das Ergebnis nach ziel[0] (einen
     * temporaeren BLOB; PL/SQL kopiert es, wohin es gehoert). Das JSON ist die
     * Analyse des Ergebnisses mit befehl (kanonisch), dauer_ms und den
     * Hinweisen der Bearbeitung - oder ein Befund mit Status FEHLER; dann
     * bleibt ziel[0] unberuehrt.
     */
    public static String bearbeitenBlob(BLOB inhalt, String name, String befehl, BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return werkstueck(Werkstatt.bearbeiten(new PufferQuelle(new LobQuelle(inhalt)), name, befehl), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie bearbeitenBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String bearbeitenBfile(BFILE datei, String name, String befehl, BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Werkstatt.bearbeiten(new PufferQuelle(new LobQuelle(datei)), n, befehl), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    // ------------------------------------------- Wasserzeichen (ab 0.5.1)

    /**
     * Text-Wasserzeichen (applyWatermark mit added_text). eigenschaften: die
     * Eintraege der ORD_STR_LIST, je einer pro Zeile (PL/SQL fuegt sie mit
     * CHR(10) zusammen). Das JSON enthaelt wasserzeichen (wirksame
     * Eigenschaften), schrift und logging; Ergebnis wie bearbeitenBlob.
     */
    public static String wasserzeichenTextBlob(BLOB inhalt, String name, String text, String eigenschaften,
                                               BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return werkstueck(Werkstatt.wasserzeichenText(new PufferQuelle(new LobQuelle(inhalt)), name, text,
                    eigenschaften), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie wasserzeichenTextBlob fuer ein BFILE. */
    public static String wasserzeichenTextBfile(BFILE datei, String name, String text, String eigenschaften,
                                                BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Werkstatt.wasserzeichenText(new PufferQuelle(new LobQuelle(datei)), n, text,
                    eigenschaften), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    /**
     * Bild-Wasserzeichen (applyWatermark mit added_image): das Wasserzeichen
     * kommt immer als BLOB (PL/SQL laedt ein BFILE vorher in einen temporaeren
     * BLOB).
     */
    public static String wasserzeichenBildBlob(BLOB inhalt, String name, BLOB bild, String eigenschaften,
                                               BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        if (bild == null) {
            return fehlt("Wasserzeichenbild ist NULL");
        }
        try {
            return werkstueck(Werkstatt.wasserzeichenBild(new PufferQuelle(new LobQuelle(inhalt)), name,
                    new PufferQuelle(new LobQuelle(bild)), null, eigenschaften), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie wasserzeichenBildBlob fuer eine Quelle im BFILE. */
    public static String wasserzeichenBildBfile(BFILE datei, String name, BLOB bild, String eigenschaften,
                                                BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        if (bild == null) {
            return fehlt("Wasserzeichenbild ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Werkstatt.wasserzeichenBild(new PufferQuelle(new LobQuelle(datei)), n,
                    new PufferQuelle(new LobQuelle(bild)), null, eigenschaften), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    private static void schliessen(BFILE datei, boolean selbstGeoeffnet) {
        if (selbstGeoeffnet) {
            try {
                datei.closeFile();
            } catch (SQLException e) {
                // best effort
            }
        }
    }

    /** Prueft einen Befehl ohne Bild: JSON mit befehl (kanonisch) und zielformat oder dem Befund. */
    public static String befehlPruefen(String befehl) {
        return json(Werkstatt.pruefen(befehl));
    }

    // ------------------------------------- Merkmale, Aehnlichkeit (ab 0.6.0)

    /**
     * Die vier Merkmale von SQL/MM Still Image (Durchschnittsfarbe, Histogramm,
     * Farbe nach Position, Textur) als JSON: farbe, histogramm, positionen und
     * textur in der Textform von Merkmale, dazu format, mime, bytes, breite,
     * hoehe, inhaltsformat, kompression, dauer_ms - oder ein Befund mit Status
     * FEHLER.
     */
    public static String merkmaleBlob(BLOB inhalt, String name) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return json(Merkmalsrechner.ergebnis(new PufferQuelle(new LobQuelle(inhalt)), name));
        } catch (IOException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie merkmaleBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String merkmaleBfile(BFILE datei, String name) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return json(Merkmalsrechner.ergebnis(new PufferQuelle(new LobQuelle(datei)), n));
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    /**
     * Vergleicht zwei Merkmale in Textform (gesucht, Bild): vier Werte 0 bis 100
     * mit Semikolon dazwischen, Farbe;Histogramm;Position;Textur, leer = nicht
     * vergleichbar. Kein JSON, weil eine Suche das je Bild einmal ruft; nur ein
     * Fehler kommt als JSON (beginnt mit einer geschweiften Klammer).
     */
    public static String aehnlichkeit(String gesucht, String bild) {
        try {
            return Aehnlichkeit.text(gesucht, bild);
        } catch (Bearbeitungsfehler f) {
            Ergebnis e = new Ergebnis();
            e.befund(f.befund());
            return json(e);
        } catch (RuntimeException e) {
            return intern(e);
        }
    }

    private static String werkstueck(Werkstueck w, BLOB[] ziel) throws SQLException {
        if (w.daten != null && ziel != null && ziel.length > 0 && ziel[0] != null) {
            schreiben(ziel[0], w.daten);
        }
        return json(w.ergebnis);
    }

    // --------------------------------------------- Metadaten (ab 0.7.0)

    /**
     * Metadaten eines Bilds (getMetadata). typ: ALL, ORDIMAGE, EXIF, IPTC,
     * IPTC-IIM oder XMP. Die Dokumente nach Oracles Schemata xmp, exif und iptc
     * gehen in einem Element metadaten nach xml[0] (temporaerer CLOB; PL/SQL
     * zerlegt es und setzt ordImageAttributes davor). Das JSON nennt format,
     * metadatentyp, metadaten (was die Datei hat), dokumente und die Befunde
     * (ORDX-0210 kaputter Block, 0810 ausgelassener Wert, 0801 Typ unbekannt).
     */
    public static String metadatenBlob(BLOB inhalt, String name, String typ, CLOB[] xml) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return metadatenAusgeben(Metadatenwerkstatt.lesen(new PufferQuelle(new LobQuelle(inhalt)), name, typ), xml);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie metadatenBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String metadatenBfile(BFILE datei, String name, String typ, CLOB[] xml) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
~');
  teil(q'~                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return metadatenAusgeben(Metadatenwerkstatt.lesen(new PufferQuelle(new LobQuelle(datei)), n, typ), xml);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    private static String metadatenAusgeben(Metadatenwerkstatt.Lesung l, CLOB[] xml) throws SQLException {
        if (xml != null && xml.length > 0 && xml[0] != null) {
            schreiben(xml[0], l.xml());
        }
        return json(l.ergebnis);
    }

    /**
     * XMP in ein Bild schreiben (putMetadata): xmp ist ein Dokument
     * xmpMetadata nach Oracles Schema, kodierung UTF-8 (Vorgabe), UTF-16,
     * UTF-16BE oder UTF-16LE. Die neue Datei geht nach ziel[0] wie bei
     * bearbeitenBlob; das JSON ist ihre Analyse mit xmp_bytes und kodierung -
     * oder ein Befund mit Status FEHLER (0802 XMP ungueltig, 0803 zu gross,
     * 0804 Kodierung, 0805 Format ohne XMP); dann bleibt ziel[0] unberuehrt.
     */
    public static String xmpSchreibenBlob(BLOB inhalt, String name, CLOB xmp, String kodierung, BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return werkstueck(Metadatenwerkstatt.xmpSchreiben(new PufferQuelle(new LobQuelle(inhalt)), name,
                                                               text(xmp), kodierung), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie xmpSchreibenBlob fuer ein BFILE. */
    public static String xmpSchreibenBfile(BFILE datei, String name, CLOB xmp, String kodierung, BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Metadatenwerkstatt.xmpSchreiben(new PufferQuelle(new LobQuelle(datei)), n, text(xmp),
                                                               kodierung), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    /** Inhalt eines CLOB als Text; null bei NULL. */
    private static String text(CLOB c) throws SQLException {
        if (c == null) {
            return null;
        }
        long n = c.length();
        if (n > 16L * 1024 * 1024) {
            throw new SQLException("CLOB mit " + n + " Zeichen ist zu lang");
        }
        StringBuilder sb = new StringBuilder((int) n);
        for (long p = 1; p <= n; p += BLOCK) {
            sb.append(c.getSubString(p, (int) Math.min(BLOCK, n - p + 1)));
        }
        return sb.toString();
    }

    // --------------------------------------------------------- Pruefsummen

    /** SHA-256 eines BLOB als 64 Hexziffern. */
    public static String pruefsummeBlob(BLOB inhalt) throws IOException {
        return Pruefsumme.sha256(new PufferQuelle(new LobQuelle(inhalt)));
    }

    /** SHA-256 eines BFILE als 64 Hexziffern. */
    public static String pruefsummeBfile(BFILE datei) throws IOException, SQLException {
        boolean selbstGeoeffnet = !datei.isFileOpen();
        if (selbstGeoeffnet) {
            datei.openFile();
        }
        try {
            return Pruefsumme.sha256(new PufferQuelle(new LobQuelle(datei)));
        } finally {
            if (selbstGeoeffnet) {
                datei.closeFile();
            }
        }
    }

    // --------------------------------------------------------------- Hilfen

    /** Ergebnis mit Status FEHLER fuer eine fehlende oder unlesbare Quelle (fuer PL/SQL). */
    public static String fehlerJson(String text) {
        return fehlt(text);
    }

    /**
     * Formatkatalog als JSON-Liste: name (Eintrag), format (Kennung wie in
     * fileFormat/format), art, mime, endungen, text. Die Kennung ist nicht
     * eindeutig: MP4 gibt es als Ton (Eintrag MP4A) und als Film (MP4).
     */
    public static String katalog() {
        java.util.List<java.util.Map<String, Object>> l = new java.util.ArrayList<>();
        for (Format f : Format.values()) {
            java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
            m.put("name", f.name());
            m.put("format", f.kennung());
            m.put("art", f.art().name());
            m.put("mime", f.mime());
            m.put("endungen", String.join(",", f.endungen()));
            m.put("text", f.istText());
            l.add(m);
        }
        return JsonSchreiber.schreiben(l);
    }

    private static String json(Ergebnis e) {
        String j = e.alsJson();
        if (j.length() > MAX_JSON) {
            Ergebnis k = new Ergebnis();
            k.befund(Meldung.INTERN, "Ergebnis zu lang fuer VARCHAR2 (" + j.length() + " Zeichen)");
            return k.alsJson();
        }
        return j;
    }

    /** Optionen lesen; null, wenn sie ungueltig sind. */
    private static Optionen optionen(String text) {
        try {
            return Optionen.aus(text);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static String option(String text) {
        Ergebnis e = new Ergebnis();
        String grund;
        try {
            Optionen.aus(text);
            grund = text;
        } catch (IllegalArgumentException ex) {
            grund = ex.getMessage();
        }
        e.befund(Meldung.OPTION_UNGUELTIG, grund + " (in '" + text + "')");
        return e.alsJson();
    }

    private static String fehlt(String text) {
        Ergebnis e = new Ergebnis();
        e.befund(Meldung.QUELLE_FEHLT, text);
        return e.alsJson();
    }

    private static String intern(Throwable t) {
        Ergebnis e = new Ergebnis();
        String m = t.getMessage();
        e.befund(t instanceof IOException || t instanceof SQLException ? Meldung.LESEFEHLER : Meldung.INTERN,
                t.getClass().getSimpleName() + (m == null ? "" : ": " + m));
        return e.alsJson();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/db/OrdxDb: ' || SQLERRM);
END;
/

PROMPT Pruefung der Java-Klassen
DECLARE
  l_quellen   PLS_INTEGER;
  l_ungueltig PLS_INTEGER;
BEGIN
  SELECT COUNT(CASE WHEN object_type = 'JAVA SOURCE' THEN 1 END),
         COUNT(CASE WHEN status <> 'VALID' THEN 1 END)
    INTO l_quellen, l_ungueltig
    FROM dba_objects
   WHERE owner = 'ORDX'
     AND object_type IN ('JAVA SOURCE', 'JAVA CLASS');
  IF l_ungueltig > 0 THEN
    FOR f IN (SELECT dbms_java.longname(name) AS name, line, text
                FROM dba_errors
               WHERE owner = 'ORDX' AND type LIKE 'JAVA%'
               ORDER BY name, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.name || ':' || f.line || ' ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20193, l_ungueltig || ' ungueltige Java-Objekte in ORDX.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ' || l_quellen || ' Java-Quellen, alle Klassen gueltig (erwartet 109).');
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
