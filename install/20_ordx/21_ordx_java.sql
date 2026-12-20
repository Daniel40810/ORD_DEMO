-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 21: Java-Quellen der ORDX-Engine
--
-- ERZEUGT von com.dan.ordx.werkzeug.SqlExport (java/ORDX_Engine, nach jedem
-- Build). Nicht von Hand aendern - die Quellen liegen in
-- java/ORDX_Engine/src/com/dan/ordx.
--
-- Engine 0.3.0-3a: 20 Quellen, 2322 Zeilen.
-- Jede Quelle wird per EXECUTE IMMEDIATE angelegt und uebersetzt; die
-- Reihenfolge folgt den Abhaengigkeiten. Reine Annotationszeilen (12)
-- entfallen, weil SQL*Plus eine Zeile mit @ am Anfang als Skriptaufruf liest.
-- Am Ende bricht ein Pruefblock ab, wenn eine Java-Klasse in ORDX ungueltig ist.
-- Aufruf aus install.sql als SYS.
-- ===========================================================================

PROMPT
PROMPT === 21 ORDX: Java-Quellen der Engine (20) ===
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
 *             Endmarken des Formats - VOLL: zusaetzlich vollstaendig dekodieren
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
    public static final String ENGINE = "0.3.0-3a";

    /** Ausbaustufe laut Stufenplan (doc/KONZEPT.md). */
    public static final String TEILSTUFE = "3a";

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

PROMPT   com/dan/ordx/Ordx  (nutzt Erkennung, Pruefsumme, Quelle, Ergebnis, Optionen, Meldung, Art)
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
 * Ausbau: 3a Erkennung und Textangaben - 3b Bildleser - 3c Ton, Film, Dokument.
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
        Ergebnis e = new Ergebnis();
        try {
            Erkennung.erkennen(q, name, e);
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

PROMPT   com/dan/ordx/db/OrdxDb  (nutzt Ergebnis, Format, Meldung, Optionen, Ordx, Version, JsonSchreiber, PufferQuelle, Pruefsumme, Quelle, LobQuelle)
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

    /** Engine-Version, z. B. 0.3.0-3a. */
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

    /** Analyse eines BFILE (Quellart FILE); name wie oben, sonst der Dateiname des BFILE. */
    public static String analysierenBfile(BFILE datei, String name, String optionen) {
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
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(datei)), n, o));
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
  DBMS_OUTPUT.PUT_LINE('  ' || l_quellen || ' Java-Quellen, alle Klassen gueltig (erwartet 20).');
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
