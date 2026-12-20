-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 21: Java-Quellen der ORDX-Engine
--
-- ERZEUGT von com.dan.ordx.werkzeug.SqlExport (java/ORDX_Engine, nach jedem
-- Build). Nicht von Hand aendern - die Quellen liegen in
-- java/ORDX_Engine/src/com/dan/ordx.
--
-- Engine 0.3.0-3b: 42 Quellen, 5666 Zeilen.
-- Jede Quelle wird per EXECUTE IMMEDIATE angelegt und uebersetzt; die
-- Reihenfolge folgt den Abhaengigkeiten. Reine Annotationszeilen (23)
-- entfallen, weil SQL*Plus eine Zeile mit @ am Anfang als Skriptaufruf liest.
-- Am Ende bricht ein Pruefblock ab, wenn eine Java-Klasse in ORDX ungueltig ist.
-- Aufruf aus install.sql als SYS.
-- ===========================================================================

PROMPT
PROMPT === 21 ORDX: Java-Quellen der Engine (42) ===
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
 * vertragen (z. B. .pnm fuer jedes Netpbm-Bild, .xml fuer GPX).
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
    AIFF(Art.AUDIO, "audio/x-aiff", Familie.EINZELN, false, "aif aiff"),

    // ---------------------------------------------------------------- Film
    AVI(Art.VIDEO, "video/x-msvideo", Familie.EINZELN, false, "avi"),
    MOOV(Art.VIDEO, "video/quicktime", Familie.EINZELN, false, "mov qt"),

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
        EINZELN, NETPBM, TEXT, XML
    }

    private final Art art;
    private final String mime;
    private final Familie familie;
    private final boolean text;
    private final List<String> endungen;

    Format(Art art, String mime, Familie familie, boolean text, String endungen) {
        this.art = art;
        this.mime = mime;
        this.familie = familie;
        this.text = text;
        this.endungen = Collections.unmodifiableList(Arrays.asList(endungen.split(" ")));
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
     * GPX, .txt fuer CSV). Eine spezielle Endung (.ppm, .gpx) passt nur zum
     * eigenen Format.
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

    /** Allgemeines Format seiner Familie (PNMF, XML, TXT). */
    public boolean istAllgemein() {
        return this == PNMF || this == XML || this == TXT;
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

    /** Engine-Version; Teilstufe als Zusatz, bis Stufe 3 abgeschlossen ist. */
    public static final String ENGINE = "0.3.0-3b";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "3b";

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

PROMPT   com/dan/ordx/bild/PixelSenke
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/PixelSenke" AS
package com.dan.ordx.bild;

import java.io.IOException;

/**
 * Nimmt die dekodierten Pixel des ersten Einzelbilds auf: RGBA mit 8 Bit je
 * Kanal, 4 Byte je Pixel, Zeilen von oben nach unten (doc/KONZEPT.md, Stufe 3b).
 *
 * Ausserhalb der Datenbank rechnet DigestSenke die SHA-256 in Java. In der
 * Datenbank schreibt BlobSenke die Pixel in einen temporaeren BLOB, und
 * DBMS_CRYPTO rechnet die Pruefsumme (SHA-256 in Java ist in der OJVM zu
 * langsam, Rauchtest Stufe 3a). Abstrakte Klasse statt Interface: Regel 3.
 */
public abstract class PixelSenke {

    /** Haengt Pixel an (len ist ein Vielfaches von 4). */
    public abstract void schreiben(byte[] rgba, int off, int len) throws IOException;

    /** Verwirft alles Geschriebene, z. B. wenn das Dekodieren abbricht. */
    public abstract void verwerfen() throws IOException;

    /** SHA-256 als 64 Hexziffern; null, wenn sie ausserhalb von Java entsteht (BlobSenke). */
    public abstract String sha256() throws IOException;
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/PixelSenke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/bild/DigestSenke  (nutzt PixelSenke)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/DigestSenke" AS
package com.dan.ordx.bild;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

/** Pixel-Pruefsumme in Java (ausserhalb der Datenbank, z. B. Prueflauf und ORD_Studio). */
public final class DigestSenke extends PixelSenke {

    private MessageDigest md;

    public DigestSenke() throws IOException {
        verwerfen();
    }

    public void schreiben(byte[] rgba, int off, int len) {
        md.update(rgba, off, len);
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
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/DigestSenke: ' || SQLERRM);
END;
/

PROMPT   com/dan/ordx/db/BlobSenke  (nutzt PixelSenke)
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

import com.dan.ordx.bild.PixelSenke;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BLOB;

/**
 * Schreibt die Pixel in einen temporaeren BLOB, den PL/SQL bereitstellt
 * (ORDX_FORMAT). Die SHA-256 darueber rechnet DBMS_CRYPTO in ORDX_INTERN -
 * in der OJVM ist SHA-256 in Java zu langsam (Rauchtest Stufe 3a: 18 s fuer
 * 3,5 MB); ein Bild mit 1280 x 720 Pixeln hat 3,7 MB RGBA.
 */
final class BlobSenke extends PixelSenke {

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
            throw new IOException("Pixel-BLOB schreiben ab Byte " + pos + ": " + e.getMessage(), e);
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
            throw new IOException("Pixel-BLOB leeren: " + e.getMessage(), e);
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

PROMPT   com/dan/ordx/Ergebnis  (nutzt JsonSchreiber, Art, Format, Befund, Meldung, Stufe, Version)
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

    // --------------------------------------------------------------- Befunde

    public void befund(Meldung m, Object... w) {
        befunde.add(new Befund(m, w));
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
        m.put("format", format == null ? null : format.name());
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

PROMPT   com/dan/ordx/bild/QuellenStrom  (nutzt Quelle)
DECLARE
  l_ddl CLOB;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/bild/QuellenStrom" AS
package com.dan.ordx.bild;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.io.InputStream;

/** Liest eine Quelle der Reihe nach, fuer ImageIO. */
final class QuellenStrom extends InputStream {

    private final Quelle quelle;
    private final long laenge;
    private long pos;
    private final byte[] eins = new byte[1];

    QuellenStrom(Quelle quelle, long start) throws IOException {
        this.quelle = quelle;
        this.laenge = quelle.laenge();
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
        if (pos >= laenge) {
            return -1;
        }
        int n = quelle.lesen(pos, b, off, (int) Math.min(len, laenge - pos));
        if (n <= 0) {
            return -1;
        }
        pos += n;
        return n;
    }

    public long skip(long n) {
        long s = Math.max(0, Math.min(n, laenge - pos));
        pos += s;
        return s;
    }

    public int available() {
        return (int) Math.min(Integer.MAX_VALUE, laenge - pos);
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/QuellenStrom: ' || SQLERRM);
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
            e.befund(Meldung.ENDUNG_FEHLT, Format.TXT.name());
        } else if (nachEndung == null) {
            textFormat = Format.TXT;
            e.befund(Meldung.ENDUNG_UNBEKANNT, endung, Format.TXT.name());
        } else if (nachEndung.familie() == Format.Familie.TEXT) {
            textFormat = nachEndung;
        } else {
            e.mime(Format.TXT.mime());
            e.befund(Meldung.ENDUNG_OHNE_SIGNATUR, endung, nachEndung.name(),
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
            e.befund(Meldung.ENDUNG_FEHLT, f.name());
        } else if (!f.passtZuEndung(endung)) {
            if (Format.zurEndung(endung) == null) {
                e.befund(Meldung.ENDUNG_UNBEKANNT, endung, f.name());
            } else {
                e.befund(Meldung.ENDUNG_FALSCH, endung, f.name());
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
        if ("MOOV".equals(quicktime(k, n))) {
            return Format.MOOV;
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
     * QuickTime/ISO-BMFF: "MOOV" fuer QuickTime, sonst Name eines nicht
     * unterstuetzten Verwandten (MP4, HEIF ...), null wenn kein Atom-Kopf.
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
        if (q != null && !q.equals("MOOV")) {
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
            return typ.equals("AIFC") ? "AIFC" : "IFF/" + typ.trim();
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
     * Bewusst if statt switch: Ein switch ueber ein Enum erzeugt eine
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
~');
  teil(q'~                return m.group(1);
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

PROMPT   com/dan/ordx/bild/Bildkontext  (nutzt Ergebnis, Format, Meldung, Leser, Quelle, PixelSenke, Bildfehler)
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
    private final PixelSenke senke;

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

    Bildkontext(Quelle q, Ergebnis e, boolean voll, PixelSenke senke) throws IOException {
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

    /** Daten hinter dem Ende: Hinweis, wenn es welche gibt. */
    void restPruefen(long ende) {
        if (ende < n) {
            e.befund(Meldung.DATEN_NACH_ENDE, n - ende);
        }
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

    /** Pixel-Pruefsumme gewuenscht: VOLL, mit Senke, verlustfreies Format. */
    boolean pixelGewuenscht() {
        return voll && senke != null && format != Format.JFIF;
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

PROMPT   com/dan/ordx/bild/ImageIoDekoder  (nutzt Meldung, Bildkontext, Bildfehler, QuellenStrom)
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

    private Metadaten() {
    }

    /** XMP-Paket nennt eine GPS-Position? */
    static boolean gpsInXmp(byte[] b, int off, int len) {
        int ende = off + len - XMP_GPS.length;
        for (int i = off; i <= ende; i++) {
            int k = 0;
            while (k < XMP_GPS.length && b[i + k] == XMP_GPS[k]) {
                k++;
            }
            if (k == XMP_GPS.length) {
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

PROMPT   com/dan/ordx/bild/JpegLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, ImageIoDekoder, Inhalt, Metadaten)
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
        int sof = -1;
        long scanStart;
        while (true) {
            long markePos = l.pos();
            int b = l.u8();
            if (b != 0xFF) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Marke erwartet bei Byte " + markePos);
            }
            int m = l.u8();
            while (m == 0xFF) {
                m = l.u8();
            }
            if (m == 0x01 || m >= 0xD0 && m <= 0xD7) {
                continue;
            }
            if (m == EOI || m == 0xD8 || m == 0x00) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Marke FF%02X vor den Bilddaten (Byte %d)", m, markePos));
            }
            int laenge = l.u16();
            if (laenge < 2) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, markePos));
            }
            long ende = l.pos() + laenge - 2;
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
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Hoehe 0 (DNL-Marke wird nicht unterstuetzt)");
                }
                k.masse(breite, hoehe);
                k.inhalt(inhalt(komponenten, praezision));
                k.kompression(kompression(m));
            } else if (m == APP1) {
                app1(k, k.bytes(l.pos(), laenge - 2));
            } else if (m == SOS) {
                if (sof < 0) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Scan ohne Bildkopf (SOF)");
                }
                scanStart = ende;
                break;
            }
            l.setzen(ende);
        }
        k.einzelbilder(1);

        long eoi = k.voll ? scansDurchlaufen(k, scanStart) : eoiSuchen(k, scanStart);
        if (eoi < 0) {
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "EOI (FFD9) nach den Bilddaten");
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

    private static void app1(Bildkontext k, byte[] d) {
        if (beginnt(d, EXIF)) {
            k.exif(true);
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
        while (true) {
            long marke = naechsteMarke(k, pos);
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
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, marke));
            }
            pos = marke + 2 + laenge;
            if (pos > k.n) {
                return -1;
            }
        }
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
            if (ende > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte",
                        kopf.breite, kopf.hoehe, datenLaenge(kopf), k.n - kopf.datenStart));
            }
            int bilder = 1;
            while (ende + 3 <= k.n) {
                byte[] b = k.q.bytes(ende, 2);
                if (b[0] != 'P' || b[1] != '0' + typ) {
                    break;
                }
                Kopf weiterer = kopf(new Text(k, ende), k);
                long e2 = weiterer.datenStart + datenLaenge(weiterer);
                if (e2 > k.n) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Einzelbild " + (bilder + 1) + " abgeschnitten");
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
            textDurchlaufen(k, daten, kopf, werte, null);
            daten.leerraum();
            if (!daten.amEnde()) {
                k.befund(Meldung.DATEN_NACH_ENDE, k.n - daten.pos());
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
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Wert " + v + " ueber dem Hoechstwert " + kopf.max);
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
            return new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, i + " von " + anzahl + " Werten vorhanden");
        }
        return new Bildfehler(Meldung.STRUKTUR_FEHLER, "unerwartetes Zeichen bei Byte " + (t.pos() - 1));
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
                        "Zahl erwartet bei Byte " + pos);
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
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "BMP-Infokopf mit " + kopf + " Byte");
        }
        boolean obenNachUnten = h < 0;
        long hoehe = Math.abs(h);
        k.masse(w, hoehe);
        if (ebenen != 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, ebenen + " Ebenen (erlaubt ist 1)");
        }
        if (bpp != 1 && bpp != 2 && bpp != 4 && bpp != 8 && bpp != 16 && bpp != 24 && bpp != 32) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, bpp + " Bit je Pixel");
        }
        boolean kompOk = kompr == BI_RGB
                || kompr == BI_RLE8 && bpp == 8 || kompr == BI_RLE4 && bpp == 4
                || (kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS) && (bpp == 16 || bpp == 32)
                || kompr == BI_JPEG || kompr == BI_PNG;
        if (!kompOk) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Kompression " + kompr + " bei " + bpp + " Bit je Pixel");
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
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "keine Palette vor den Bilddaten");
                }
                k.befund(Meldung.KOPF_ABWEICHUNG, "Palette mit " + verfuegbar + " statt " + anzahl + " Eintraegen");
                anzahl = (int) verfuegbar;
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
                    + datenStart + ")");
        }
        long vorhanden = k.n - datenStart;
        if (kompr == BI_RGB || kompr == BI_BITFIELDS || kompr == BI_ALPHABITFIELDS) {
            long zeile = ((w * bpp + 31) / 32) * 4;
            long noetig = zeile * hoehe;
            if (vorhanden < noetig) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, hoehe, noetig, vorhanden));
            }
            k.restPruefen(datenStart + noetig);
        } else if (kompr == BI_RLE8 || kompr == BI_RLE4) {
            if (obenNachUnten) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "RLE mit Zeilen von oben (negative Hoehe)");
            }
            long ende = rle(k, datenStart, kompr == BI_RLE4);
            k.restPruefen(ende);
        }
        if (dateiGroesse != k.n) {
            k.befund(Meldung.KOPF_ABWEICHUNG, "Dateigroesse im Kopf " + dateiGroesse + ", tatsaechlich " + k.n);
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
        throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "RLE-Bildende (00 01)");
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

PROMPT   com/dan/ordx/bild/GifLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Metadaten, Inhalt, ImageIoDekoder, Pixelwandler)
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
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "keine Bilddaten");
                }
                throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "Trailer (3B) nach " + bilder + " Einzelbild(ern)");
            }
            long pos = l.pos();
            int b = l.u8();
            if (b == 0x3B) {
                break;
            }
            if (b == 0x21) {
                int etikett = l.u8();
                if (etikett == 0xF9) {
                    byte[] gce = unterbloecke(l, true, k);
                    if (gce.length >= 1 && (gce[0] & 1) != 0) {
                        transparent = true;
                    }
                } else if (etikett == 0xFF) {
                    byte[] app = unterbloecke(l, true, k);
                    if (app.length >= 11 && new String(app, 0, 11, "ISO-8859-1").equals("XMP DataXMP")) {
                        k.xmp(true);
                        k.gps(Metadaten.gpsInXmp(app, 11, app.length - 11));
                    }
                } else {
                    unterbloecke(l, false, k);
                }
            } else if (b == 0x2C) {
                l.u16();
                l.u16();
                int bw = l.u16();
                int bh = l.u16();
                int g = l.u8();
                if (bw == 0 || bh == 0) {
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Einzelbild " + (bilder + 1) + " mit "
                            + bw + " x " + bh + " Pixel");
                }
                int[] lokal = null;
                int lokalBits = 0;
                if ((g & 0x80) != 0) {
                    lokalBits = (g & 7) + 1;
                    lokal = farben(l.bytes(3 * (1 << lokalBits)));
                }
                int lzw = l.u8();
                if (lzw < 1 || lzw > 11) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "LZW-Startbreite " + lzw + " (Byte " + l.pos() + ")");
                }
                unterbloecke(l, false, k);
                bilder++;
                if (bilder == 1) {
                    zeilensprung = (g & 0x40) != 0;
                    if (lokal != null) {
                        palette = lokal;
                        paletteBits = lokalBits;
                    }
                }
            } else {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, String.format("unbekannter Block %02X bei Byte %d", b, pos));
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

PROMPT   com/dan/ordx/bild/PngLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Metadaten, Inhalt, ImageIoDekoder, Pixelwandler)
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
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Block bei Byte " + start + " abgeschnitten");
            }
            long laenge = l.u32();
            byte[] typBytes = l.bytes(4);
            String typ = new String(typBytes, StandardCharsets.ISO_8859_1);
            if (!blockname(typBytes) || laenge > Integer.MAX_VALUE) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein gueltiger Block bei Byte " + start);
            }
            if (farbtyp < 0 && !typ.equals("IHDR")) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "erster Block ist " + typ + ", nicht IHDR");
            }
            if (laenge + 4 > l.rest()) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                        "Block " + typ + " (Byte " + start + ") endet hinter dem Dateiende");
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
                        throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Block " + typ + " abgeschnitten");
                    }
                    crc.update(puffer, 0, n);
                    p += n;
                    rest -= n;
                }
                l.setzen(p);
            }
            long gespeichert = l.u32();
            if (gespeichert != crc.getValue()) {
                throw new Bildfehler(Meldung.PRUEFSUMME_FALSCH, String.format(
                        "Block %s bei Byte %d: CRC gespeichert %08x, berechnet %08x",
                        typ, start, gespeichert, crc.getValue()));
            }

            if (d == null && behalten(typ)) {
                if (typ.equals("IHDR") || typ.equals("PLTE") || typ.equals("tRNS")) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Block " + typ + " mit " + laenge + " Byte");
                }
                d = new byte[0];        // sehr grosser Zusatzblock: Inhalt wird nicht ausgewertet
            }
            if (typ.equals("IHDR")) {
                if (farbtyp >= 0 || d.length != 13) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IHDR doppelt oder nicht 13 Byte lang");
                }
                long w = Metadaten.u32(d, 0, true);
                long h = Metadaten.u32(d, 4, true);
                tiefe = d[8] & 0xFF;
                farbtyp = d[9] & 0xFF;
                if (!gueltig(farbtyp, tiefe) || d[10] != 0 || d[11] != 0 || (d[12] & 0xFF) > 1) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IHDR mit Farbtyp " + farbtyp + ", Tiefe " + tiefe
                            + ", Kompression " + d[10] + ", Filter " + d[11] + ", Zeilensprung " + d[12]);
                }
                k.masse(w, h);
                k.kompression(d[12] == 1 ? "DEFLATE-ADAM7" : "DEFLATE");
            } else if (typ.equals("PLTE")) {
                if (d.length % 3 != 0 || d.length / 3 > 256 || idat) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "PLTE mit " + d.length + " Byte oder nach IDAT");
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
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IDAT-Bloecke nicht zusammenhaengend");
                }
                idat = true;
            } else if (typ.equals("IEND")) {
                iend = true;
                break;
            } else if (typ.equals("iTXt") || typ.equals("tEXt") || typ.equals("zTXt")) {
                text(k, typ, d);
            } else if (typ.equals("eXIf")) {
                k.exif(true);
                k.gps(Metadaten.gpsInExif(d, 0, d.length, k));
            } else if (typ.equals("acTL") && d.length >= 8) {
                einzelbilder = (int) Math.max(1, Metadaten.u32(d, 0, true));
            } else if (Character.isUpperCase(typ.charAt(0))) {
                throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "unbekannter kritischer Block " + typ);
            }
            if (idat && !typ.equals("IDAT")) {
                idatZuende = true;
            }
        }
        if (!iend) {
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "IEND-Block");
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
    private static void text(Bildkontext k, String typ, byte[] d) {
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
            k.befund(Meldung.METADATEN_FEHLER, "XMP im Block " + typ + " nicht lesbar");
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
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER com/dan/ordx/bild/PngLeser: ' || SQLERRM);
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
        if (typ == 4 || typ == 5 || typ == 0xFFFF) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "Sun-Raster-Typ " + typ);
        }
        if (typ > 5 || tiefe != 1 && tiefe != 8 && tiefe != 24 && tiefe != 32 || tabTyp > 2) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Typ " + typ + ", " + tiefe + " Bit, Farbtabelle " + tabTyp);
        }
        k.masse(w, h);
        int[] palette = null;
        if (tabTyp == 1 && tabLaenge > 0) {
            if (tabLaenge % 3 != 0 || tabLaenge > 3 * 256) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Farbtabelle mit " + tabLaenge + " Byte");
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
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, w + " x " + h + " Pixel");
        }
        byte[] roh = null;
        if (typ == 2) {
            long[] ende = new long[1];
            roh = rle(k, start, (int) noetig, k.pixelGewuenscht() && k.voll, ende);
            if (laenge != 0 && laenge != ende[0] - start) {
                k.befund(Meldung.KOPF_ABWEICHUNG, "Datenlaenge im Kopf " + laenge + ", RLE-Daten " + (ende[0] - start));
            }
            k.restPruefen(ende[0]);
        } else {
            if (start + noetig > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, h, noetig,
                        Math.max(0, k.n - start)));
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
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden");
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
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden");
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
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, o + " von " + noetig + " Byte vorhanden");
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

PROMPT   com/dan/ordx/bild/TgaLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, Metadaten, Inhalt)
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
        if (typ == 32 || typ == 33) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "TGA-Typ " + typ + " (Huffman/Delta)");
        }
        boolean farbtabelle = typ == 1 || typ == 9;
        boolean grau = typ == 3 || typ == 11;
        boolean rle = typ >= 9;
        if (!(farbtabelle || grau || typ == 2 || typ == 10) || tabelleTyp > 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "TGA-Typ " + typ + " mit Farbtabellentyp " + tabelleTyp);
        }
        boolean tiefeOk = farbtabelle ? tiefe == 8 || tiefe == 16
                : grau ? tiefe == 8 || tiefe == 16 : tiefe == 15 || tiefe == 16 || tiefe == 24 || tiefe == 32;
        if (!tiefeOk || farbtabelle && (tabelleTyp != 1 || tabLaenge == 0)) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "TGA-Typ " + typ + " mit " + tiefe + " Bit je Pixel");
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
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Farbtabelle mit " + tabTiefe + " Bit");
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
        if (!rle) {
            datenEnde = start + pixel * bpp;
            if (datenEnde > ende) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte", w, h, pixel * bpp,
                        Math.max(0, ende - start)));
            }
        } else {
            datenEnde = rleDurchlaufen(k, start, ende, pixel, bpp, null);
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
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden");
            }
            int kopf = d[p++] & 0xFF;
            int anzahl = (kopf & 0x7F) + 1;
            if ((kopf & 0x80) != 0) {
                if (p + bpp > d.length) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden");
                }
                if (wa != null) {
                    for (int i = 0; i < anzahl; i++) {
                        wa.pixel(d, p);
                    }
                }
                p += bpp;
            } else {
                if (p + anzahl * bpp > d.length) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, gezaehlt + " von " + pixel + " Pixeln vorhanden");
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
 * Dekoder fuer TIFF-Seiten: Streifen, ein Kanalblock (PlanarConfiguration 1),
 * ohne Kompression, LZW (mit horizontalem Praediktor), Deflate, PackBits;
 * Graustufen (WhiteIsZero, BlackIsZero), RGB, Palette, je mit Alpha;
 * 1, 2, 4, 8 und 16 Bit. Andere Varianten (Kacheln, CCITT, JPEG, CMYK ...)
 * liefern ihre Eigenschaften, werden aber nicht dekodiert (Warnung).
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
        String grund = null;
        if (w <= 0 || h <= 0) {
            grund = "ohne Masse";
        } else if (s.tags.containsKey(TiffVerzeichnis.KACHELN)) {
            grund = "Kacheln";
        } else if (kompr != 1 && kompr != 5 && kompr != 8 && kompr != 32946 && kompr != 32773) {
            grund = "Kompression " + TiffVerzeichnis.kompression(kompr, praediktor);
        } else if (planar != 1 && spp > 1) {
            grund = "Kanaele getrennt (PlanarConfiguration 2)";
        } else if (fm != 0 && fm != 1 && fm != 2 && fm != 3) {
            grund = "Farbmodell " + fm;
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
        int farben = fm == 2 ? 3 : 1;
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
                        + daten.length + " statt " + soll + " Byte");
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

PROMPT   com/dan/ordx/bild/TiffLeser  (nutzt Meldung, Leser, Bildkontext, Bildfehler, TiffVerzeichnis, Metadaten, TiffDekoder, Inhalt)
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
        List<TiffVerzeichnis.Seite> seiten = new ArrayList<TiffVerzeichnis.Seite>();
        Set<Long> gesehen = new HashSet<Long>();
        while (ifd != 0) {
            if (ifd < 8 || ifd + 2 > k.n) {
                throw new Bildfehler(seiten.isEmpty() ? Meldung.STRUKTUR_FEHLER : Meldung.DATEN_UNVOLLSTAENDIG,
                        "Verzeichnis " + (seiten.size() + 1) + " bei Byte " + ifd + " liegt ausserhalb der Datei");
            }
            if (!gesehen.add(ifd)) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Verzeichniskette laeuft im Kreis (Byte " + ifd + ")");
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
                TiffDekoder.seite(k, l, s, s == erste && k.pixelGewuenscht());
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
                    "Verzeichnis " + nummer + " (" + anzahl + " Eintraege) endet hinter dem Dateiende");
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
                                "Werte von Tag " + tag + " (Seite " + nummer + ") liegen hinter dem Dateiende");
                    }
                    k.befund(Meldung.METADATEN_FEHLER, "Werte von Tag " + tag + " (Seite " + nummer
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
                        + " von Seite " + s.nummer + " endet hinter dem Dateiende (Byte " + ende + ")");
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
        k.masse(w, h);
        k.inhalt("1BITMONOCHROME");
        k.kompression("NONE");
        k.einzelbilder(1);
        int zeile = (int) ((w + 7) / 8);
        long ende = l.pos() + (long) zeile * h;
        if (ende > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, (ende - k.n) + " Byte fehlen");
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

PROMPT   com/dan/ordx/bild/BildLeser  (nutzt Ergebnis, Format, Meldung, Optionen, Quelle, PixelSenke, Bildkontext, JpegLeser, PngLeser, GifLeser, BmpLeser, WbmpLeser, TiffLeser, NetpbmLeser, TgaLeser, SunLeser, Bildfehler)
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
    public static void lesen(Quelle q, Ergebnis e, Optionen o, PixelSenke senke) throws IOException {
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
            e.befund(b.meldung(), b.werte());
        } catch (EOFException x) {
            k.pixelVerwerfen();
            e.befund(k.kopfGelesen ? Meldung.DATEN_UNVOLLSTAENDIG : Meldung.KOPF_UNVOLLSTAENDIG, x.getMessage());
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

PROMPT   com/dan/ordx/Ordx  (nutzt BildLeser, DigestSenke, PixelSenke, Erkennung, Pruefsumme, Quelle, Ergebnis, Optionen, Art, Meldung)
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
import com.dan.ordx.bild.DigestSenke;
import com.dan.ordx.bild.PixelSenke;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;

/**
 * Einstieg in die ORDX-Engine: erkennt ein Medium und liest seine Eigenschaften.
 *
 * Wirft nie: Jeder Fehler wird zum Befund, das Ergebnis traegt dann den
 * Status FEHLER. Die Datenbank-Seite (com.dan.ordx.db) und ORD_Studio rufen
 * nur diese Klasse auf.
 *
 * Ausbau: 3a Erkennung und Textangaben - 3b Bildleser (Struktur, Dekoder,
 * Pixel-Pruefsumme) - 3c Ton, Film, Dokument.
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
        return analysieren(q, name, o, null);
    }

    /**
     * Wie oben, mit eigener Senke fuer die Pixel (in der Datenbank ein BLOB,
     * siehe com.dan.ordx.db). Ohne Senke rechnet Java die Pixel-Pruefsumme.
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o, PixelSenke senke) {
        Ergebnis e = new Ergebnis();
        try {
            Erkennung.erkennen(q, name, e);
            if (e.format() != null && e.art() == Art.BILD) {
                PixelSenke s = senke;
                if (s == null && o.tiefe() == Optionen.Tiefe.VOLL) {
                    s = new DigestSenke();
                }
                BildLeser.lesen(q, e, o, s);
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

PROMPT   com/dan/ordx/db/OrdxDb  (nutzt Ergebnis, Format, Meldung, Optionen, Ordx, Version, JsonSchreiber, PufferQuelle, Pruefsumme, Quelle, LobQuelle, BlobSenke)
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
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.quelle.PufferQuelle;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BFILE;
import oracle.sql.BLOB;

/**
 * Einstieg aus PL/SQL (Aufrufspezifikationen im Paket ORDX_ENGINE).
 * Einzige Klasse, die von aussen aufgerufen wird.
 *
 * Alle Methoden liefern Text und werfen nicht: Die Analyse kommt als JSON
 * zurueck (Schluessel wie im Manifest, siehe Ergebnis), Fehler als Befund mit
 * Status FEHLER. PL/SQL entscheidet, ob daraus eine Ausnahme wird.
 * Ein BFILE wird hier geoeffnet und wieder geschlossen, falls der Aufrufer
 * es nicht schon geoeffnet hat.
 */
public final class OrdxDb {

    /** Obergrenze fuer die Rueckgabe als VARCHAR2 (32767 Byte, JSON ist ASCII). */
    static final int MAX_JSON = 32000;

    private OrdxDb() {
    }

    /** Engine-Version, z. B. 0.3.0-3b. */
    public static String version() {
        return Version.ENGINE;
    }

    /** Analyse eines BLOB; name = Dateiname fuer die Endungspruefung (darf NULL sein). */
    public static String analysierenBlob(BLOB inhalt, String name, String optionen) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        try {
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(inhalt)), name, o));
        } catch (IOException | RuntimeException e) {
            return intern(e);
        }
    }

    /**
     * Analyse mit tiefe=voll: die Pixel des ersten Einzelbilds (RGBA) gehen in
     * pixel[0], einen temporaeren BLOB von ORDX_FORMAT; das JSON nennt dann
     * pixel_bytes, und PL/SQL traegt pixel_sha256 nach (DBMS_CRYPTO).
     * Ist pixel[0] NULL, rechnet Java die Pruefsumme selbst.
     */
    public static String analysierenBlobVoll(BLOB inhalt, String name, String optionen, BLOB[] pixel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        try {
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(inhalt)), name, o, senke(pixel)));
        } catch (IOException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie analysierenBlobVoll fuer ein BFILE (siehe analysierenBfile). */
    public static String analysierenBfileVoll(BFILE datei, String name, String optionen, BLOB[] pixel) {
        return bfile(datei, name, optionen, senke(pixel));
    }

    private static BlobSenke senke(BLOB[] pixel) {
        return pixel == null || pixel.length == 0 || pixel[0] == null ? null : new BlobSenke(pixel[0]);
    }

    /** Analyse eines BFILE (Quellart FILE); name wie oben, sonst der Dateiname des BFILE. */
    public static String analysierenBfile(BFILE datei, String name, String optionen) {
        return bfile(datei, name, optionen, null);
    }

    private static String bfile(BFILE datei, String name, String optionen, BlobSenke senke) {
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
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(datei)), n, o, senke));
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

    /** Ergebnis mit Status FEHLER fuer eine fehlende oder unlesbare Quelle (fuer PL/SQL). */
    public static String fehlerJson(String text) {
        return fehlt(text);
    }

    /** Formatkatalog als JSON-Liste: format, art, mime, endungen, text. */
    public static String katalog() {
        java.util.List<java.util.Map<String, Object>> l = new java.util.ArrayList<>();
        for (Format f : Format.values()) {
            java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
            m.put("format", f.name());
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
  DBMS_OUTPUT.PUT_LINE('  ' || l_quellen || ' Java-Quellen, alle Klassen gueltig (erwartet 42).');
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
