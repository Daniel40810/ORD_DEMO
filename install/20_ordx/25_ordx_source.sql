-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 25: Paket ORDX_SOURCE
--
-- Ersatz fuer die Methoden von ORDSYS.ORDSource, die auf 21c nur noch
-- werfen (Stufe 0c): Fabrikfunktionen statt Konstruktoren mit Logik,
-- Lese- und Setzmethoden, Laenge und Pruefsumme des Inhalts.
-- Namen wie bei Oracle (isLocal -> is_local ...); neu sind aus_blob und
-- pruefsumme, ab 3c get_content_in_lob (fuer ORDAudio, ORDVideo und ORDDoc
-- .getContentInLob). import/importFrom/export folgen mit Stufe 4.
--
-- Quellarten:
--   local = 1     Inhalt in localData (BLOB)
--   srcType FILE  Datei: srcLocation = Directory, srcName = Dateiname,
--                 auch mit Unterordner ('bilder/b01.jpg', Rauchtest 3a)
--   srcType HTTP  nur als Verweis; ORDX liest keine HTTP-Quellen
--
-- AUTHID CURRENT_USER wie ORDSYS: Dateien werden mit den Rechten des
-- Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 25 ORDX: Paket ORDX_SOURCE ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_source AUTHID CURRENT_USER AS

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Leere lokale Quelle (localData = EMPTY_BLOB, local = 1), wie ORDImage.init()
  FUNCTION init RETURN ORDSYS.ORDSource;

  -- Quelle ausserhalb der Datenbank (local = 0), wie init(srcType, srcLocation, srcName);
  -- fuer FILE wird das Directory grossgeschrieben
  FUNCTION init(p_src_type VARCHAR2, p_src_location VARCHAR2, p_src_name VARCHAR2)
    RETURN ORDSYS.ORDSource;

  -- Lokale Quelle aus einem BLOB; p_name bleibt als srcName fuer die Endungspruefung
  FUNCTION aus_blob(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN ORDSYS.ORDSource;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION is_local(p_quelle ORDSYS.ORDSource) RETURN BOOLEAN;
  FUNCTION get_local_content(p_quelle ORDSYS.ORDSource) RETURN BLOB;
  FUNCTION get_source_type(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION get_source_location(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION get_source_name(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  -- srcType://srcLocation/srcName (Oracle-Schreibweise)
  FUNCTION get_source_information(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION get_update_time(p_quelle ORDSYS.ORDSource) RETURN DATE;
  -- BFILE einer FILE-Quelle (wirft ORA-20707 bei anderen Quellarten)
  FUNCTION get_bfile(p_quelle ORDSYS.ORDSource) RETURN BFILE;
  -- Laenge des Inhalts in Byte; NULL, wenn keiner da ist
  FUNCTION get_content_length(p_quelle ORDSYS.ORDSource) RETURN INTEGER;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource);
  PROCEDURE clear_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource);
  PROCEDURE set_source_information(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                                   p_src_type     VARCHAR2,
                                   p_src_location VARCHAR2,
                                   p_src_name     VARCHAR2);
  PROCEDURE set_update_time(p_quelle IN OUT NOCOPY ORDSYS.ORDSource,
                            p_zeit   DATE DEFAULT SYSDATE);

  -- ----------------------------------------------------------------- neu

  -- 'LOCAL', 'FILE', 'HTTP' oder 'LEER' (kein Inhalt und keine Datei)
  FUNCTION quellart(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;

  -- SHA-256 des Inhalts als 64 Hexziffern (DBMS_CRYPTO ueber ORDX_INTERN)
  FUNCTION pruefsumme(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  -- SHA-256 einer Datei; liest sie mit den Rechten des Aufrufers
  FUNCTION pruefsumme(p_datei BFILE) RETURN VARCHAR2;

  -- Kopiert den ganzen Inhalt nach p_ziel (ab 3c). Ist p_ziel NULL, entsteht
  -- ein temporaerer BLOB (Dauer: Sitzung); ein vorhandener wird vorher
  -- geleert (ein BLOB einer Tabelle braucht wie bei Oracle die Zeilensperre).
  -- Wie bei Oracle darf p_ziel nicht localData derselben Quelle sein (das
  -- Leeren vorab traefe sonst den Inhalt selbst).
  PROCEDURE get_content_in_lob(p_quelle ORDSYS.ORDSource, p_ziel IN OUT NOCOPY BLOB);

END ordx_source;
/

CREATE OR REPLACE PACKAGE BODY ordx_source AS

  FUNCTION init RETURN ORDSYS.ORDSource IS
  BEGIN
    -- localData, srcType, srcLocation, srcName, updateTime, local
    RETURN ORDSYS.ORDSource(EMPTY_BLOB(), NULL, NULL, NULL, SYSDATE, 1);
  END init;

  FUNCTION init(p_src_type VARCHAR2, p_src_location VARCHAR2, p_src_name VARCHAR2)
    RETURN ORDSYS.ORDSource IS
    l_typ VARCHAR2(4000) := UPPER(TRIM(p_src_type));
  BEGIN
    RETURN ORDSYS.ORDSource(NULL, l_typ,
                            CASE WHEN l_typ = 'FILE' THEN UPPER(p_src_location) ELSE p_src_location END,
                            p_src_name, SYSDATE, 0);
  END init;

  FUNCTION aus_blob(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN ORDSYS.ORDSource IS
  BEGIN
    RETURN ORDSYS.ORDSource(p_inhalt, NULL, NULL, p_name, SYSDATE, 1);
  END aus_blob;

  FUNCTION is_local(p_quelle ORDSYS.ORDSource) RETURN BOOLEAN IS
  BEGIN
    RETURN p_quelle IS NOT NULL AND NVL(p_quelle.local, 0) = 1;
  END is_local;

  FUNCTION get_local_content(p_quelle ORDSYS.ORDSource) RETURN BLOB IS
  BEGIN
    RETURN p_quelle.localData;
  END get_local_content;

  FUNCTION get_source_type(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_quelle.srcType;
  END get_source_type;

  FUNCTION get_source_location(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_quelle.srcLocation;
  END get_source_location;

  FUNCTION get_source_name(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_quelle.srcName;
  END get_source_name;

  FUNCTION get_source_information(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    IF p_quelle.srcType IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN LOWER(p_quelle.srcType) || '://' || p_quelle.srcLocation || '/' || p_quelle.srcName;
  END get_source_information;

  FUNCTION get_update_time(p_quelle ORDSYS.ORDSource) RETURN DATE IS
  BEGIN
    RETURN p_quelle.updateTime;
  END get_update_time;

  FUNCTION get_bfile(p_quelle ORDSYS.ORDSource) RETURN BFILE IS
  BEGIN
    IF UPPER(p_quelle.srcType) <> 'FILE' OR p_quelle.srcType IS NULL THEN
      ordx_fehler.aufruf('get_bfile: Quelle ist keine Datei (srcType ' ||
                         NVL(p_quelle.srcType, 'NULL') || ')');
    END IF;
    RETURN BFILENAME(UPPER(p_quelle.srcLocation), p_quelle.srcName);
  END get_bfile;

  FUNCTION quellart(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    IF p_quelle IS NULL THEN
      RETURN 'LEER';
    ELSIF NVL(p_quelle.local, 0) = 1 THEN
      RETURN CASE WHEN p_quelle.localData IS NULL THEN 'LEER' ELSE 'LOCAL' END;
    ELSIF UPPER(p_quelle.srcType) IN ('FILE', 'HTTP') THEN
      RETURN UPPER(p_quelle.srcType);
    ELSE
      RETURN 'LEER';
    END IF;
  END quellart;

  FUNCTION get_content_length(p_quelle ORDSYS.ORDSource) RETURN INTEGER IS
  BEGIN
    CASE quellart(p_quelle)
      WHEN 'LOCAL' THEN
        RETURN DBMS_LOB.GETLENGTH(p_quelle.localData);
      WHEN 'FILE' THEN
        RETURN DBMS_LOB.GETLENGTH(get_bfile(p_quelle));
      ELSE
        RETURN NULL;
    END CASE;
  END get_content_length;

  PROCEDURE set_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource) IS
  BEGIN
    p_quelle.local := 1;
  END set_local;

  PROCEDURE clear_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource) IS
  BEGIN
    p_quelle.local := 0;
  END clear_local;

  PROCEDURE set_source_information(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                                   p_src_type     VARCHAR2,
                                   p_src_location VARCHAR2,
                                   p_src_name     VARCHAR2) IS
  BEGIN
    p_quelle.srcType     := UPPER(TRIM(p_src_type));
    p_quelle.srcLocation := CASE WHEN UPPER(TRIM(p_src_type)) = 'FILE'
                                 THEN UPPER(p_src_location) ELSE p_src_location END;
    p_quelle.srcName     := p_src_name;
  END set_source_information;

  PROCEDURE set_update_time(p_quelle IN OUT NOCOPY ORDSYS.ORDSource,
                            p_zeit   DATE DEFAULT SYSDATE) IS
  BEGIN
    p_quelle.updateTime := p_zeit;
  END set_update_time;

  FUNCTION pruefsumme(p_datei BFILE) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_blob  BLOB;
    l_wert  VARCHAR2(64);
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_offen BOOLEAN := FALSE;
  BEGIN
    IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
      DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
      l_offen := TRUE;
    END IF;
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE, DBMS_LOB.CALL);
    IF DBMS_LOB.GETLENGTH(l_datei) > 0 THEN
      DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    END IF;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
      l_offen := FALSE;
    END IF;
    l_wert := ordx_intern.sha256(l_blob);
    DBMS_LOB.FREETEMPORARY(l_blob);
    RETURN l_wert;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      IF l_blob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_blob) = 1 THEN
        DBMS_LOB.FREETEMPORARY(l_blob);
      END IF;
      RAISE;
  END pruefsumme;

  FUNCTION pruefsumme(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    CASE quellart(p_quelle)
      WHEN 'LOCAL' THEN
        RETURN ordx_intern.sha256(p_quelle.localData);
      WHEN 'FILE' THEN
        RETURN pruefsumme(get_bfile(p_quelle));
      ELSE
        ordx_fehler.aufruf('pruefsumme: Quelle ohne lesbaren Inhalt (' || quellart(p_quelle) || ')');
    END CASE;
    RETURN NULL;
  END pruefsumme;

  PROCEDURE get_content_in_lob(p_quelle ORDSYS.ORDSource, p_ziel IN OUT NOCOPY BLOB) IS
    l_art   VARCHAR2(10) := quellart(p_quelle);
    l_datei BFILE;
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_offen BOOLEAN := FALSE;
  BEGIN
    IF l_art NOT IN ('LOCAL', 'FILE') THEN
      ordx_fehler.aufruf('get_content_in_lob: Quelle ohne lesbaren Inhalt (' || l_art || ')');
    END IF;
    IF p_ziel IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_ziel, TRUE, DBMS_LOB.SESSION);
    ELSE
      DBMS_LOB.TRIM(p_ziel, 0);
    END IF;
    IF l_art = 'LOCAL' THEN
      IF DBMS_LOB.GETLENGTH(p_quelle.localData) > 0 THEN
        DBMS_LOB.COPY(p_ziel, p_quelle.localData, DBMS_LOB.GETLENGTH(p_quelle.localData), 1, 1);
      END IF;
    ELSE
      l_datei := get_bfile(p_quelle);
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
      IF DBMS_LOB.GETLENGTH(l_datei) > 0 THEN
        DBMS_LOB.LOADBLOBFROMFILE(p_ziel, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
      END IF;
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
        l_offen := FALSE;
      END IF;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      RAISE;
  END get_content_in_lob;

END ordx_source;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
