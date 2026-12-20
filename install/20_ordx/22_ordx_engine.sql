-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 22: Paket ORDX_ENGINE (Aufrufspezifikationen der Java-Engine, Stand 3c)
--
-- Duenne Schicht ueber com.dan.ordx.db.OrdxDb. Nur fuer die ORDX-Pakete
-- gedacht, nicht fuer Anwendungen (kein Recht an ORD_DEMO); die oeffentliche
-- API sind ORDX_SOURCE und ORDX_FORMAT.
--
-- AUTHID CURRENT_USER: Java laeuft mit den Rechten des Aufrufers. Die
-- Einstiegsklasse ist dafuer ueber ein oeffentliches Synonym sichtbar
-- (29_ordx_rechte.sql) - sonst sucht die OJVM sie im Schema des Aufrufers
-- (ORA-29540, Rauchtest Stufe 3a).
-- Alle Funktionen liefern Text und werfen nicht; Fehler stehen im JSON.
-- Die Pruefsumme rechnet nicht Java, sondern DBMS_CRYPTO (ORDX_INTERN): SHA-256
-- in Java brauchte in der OJVM 18 s fuer 3,5 MB (Rauchtest Stufe 3a). Ebenso
-- die Pixel-Pruefsumme ab Stufe 3b und die Ton-Pruefsumme ab 3c: Java liefert
-- Pixel und Abtastwerte in temporaeren BLOBs. Ab 3c schreibt Java ausserdem
-- das XML fuer comments in einen temporaeren CLOB und entnimmt Einzelbilder
-- aus Filmen.
-- ===========================================================================

PROMPT
PROMPT === 22 ORDX: Paket ORDX_ENGINE ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_engine AUTHID CURRENT_USER AS
  -- Engine-Version, z. B. 0.3.0
  FUNCTION version RETURN VARCHAR2;

  -- Analyse eines BLOB; p_name = Dateiname fuer die Endungspruefung (darf NULL sein)
  -- p_optionen z. B. 'tiefe=voll; pruefsumme=ja; art=BILD' (siehe ORDX_FORMAT)
  FUNCTION analysieren_blob(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2;

  -- Analyse eines BFILE; ist es nicht geoeffnet, oeffnet und schliesst Java es selbst
  FUNCTION analysieren_bfile(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2;

  -- Wie oben mit Ablagen (jede darf NULL sein):
  --   p_pixel  mit tiefe=voll die Pixel des ersten Einzelbilds (RGBA), das JSON
  --            nennt pixel_bytes; ORDX_FORMAT rechnet pixel_sha256 (Stufe 3b)
  --   p_ton    mit tiefe=voll die Abtastwerte (16 Bit, wie ton_sha256 im
  --            Manifest), das JSON nennt ton_bytes; ORDX_FORMAT rechnet ton_sha256
  --   p_xml    das Ergebnis als XML fuer comments (Namensraum urn:ordx:medium:1)
  FUNCTION analysieren_blob_voll(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2,
                                 p_pixel IN OUT BLOB, p_ton IN OUT BLOB, p_xml IN OUT CLOB) RETURN VARCHAR2;
  FUNCTION analysieren_bfile_voll(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2,
                                  p_pixel IN OUT BLOB, p_ton IN OUT BLOB, p_xml IN OUT CLOB) RETURN VARCHAR2;

  -- Einzelbild p_nr (ab 1, als Text) eines Films nach p_ziel (temporaerer BLOB): JPEG
  -- unveraendert, DIB und unkomprimierte QuickTime-Bilder als BMP. Das JSON
  -- nennt format, mime, bytes, breite, hoehe, einzelbild, einzelbilder.
  FUNCTION einzelbild_blob(p_inhalt BLOB, p_name VARCHAR2, p_nr VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2;
  FUNCTION einzelbild_bfile(p_datei BFILE, p_name VARCHAR2, p_nr VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2;

  -- Ergebnis-JSON mit Status FEHLER fuer eine fehlende oder unlesbare Quelle
  FUNCTION fehler_json(p_text VARCHAR2) RETURN VARCHAR2;

  -- Formatkatalog als JSON-Liste
  FUNCTION katalog RETURN VARCHAR2;
  -- dasselbe als CLOB, fuer SQL (Sicht ORDX_FORMATE; VARCHAR2 aus SQL hoechstens 4000 Byte)
  FUNCTION katalog_clob RETURN CLOB;
END ordx_engine;
/

CREATE OR REPLACE PACKAGE BODY ordx_engine AS

  FUNCTION version RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.version() return java.lang.String';

  FUNCTION analysieren_blob(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.analysierenBlob(oracle.sql.BLOB, java.lang.String, java.lang.String) return java.lang.String';

  FUNCTION analysieren_bfile(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.analysierenBfile(oracle.sql.BFILE, java.lang.String, java.lang.String) return java.lang.String';

  FUNCTION analysieren_blob_voll(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2,
                                 p_pixel IN OUT BLOB, p_ton IN OUT BLOB, p_xml IN OUT CLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.analysierenBlobVoll(oracle.sql.BLOB, java.lang.String, java.lang.String, oracle.sql.BLOB[], oracle.sql.BLOB[], oracle.sql.CLOB[]) return java.lang.String';

  FUNCTION analysieren_bfile_voll(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2,
                                  p_pixel IN OUT BLOB, p_ton IN OUT BLOB, p_xml IN OUT CLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.analysierenBfileVoll(oracle.sql.BFILE, java.lang.String, java.lang.String, oracle.sql.BLOB[], oracle.sql.BLOB[], oracle.sql.CLOB[]) return java.lang.String';

  FUNCTION einzelbild_blob(p_inhalt BLOB, p_name VARCHAR2, p_nr VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.einzelbildBlob(oracle.sql.BLOB, java.lang.String, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION einzelbild_bfile(p_datei BFILE, p_name VARCHAR2, p_nr VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.einzelbildBfile(oracle.sql.BFILE, java.lang.String, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION fehler_json(p_text VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.fehlerJson(java.lang.String) return java.lang.String';

  FUNCTION katalog RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.katalog() return java.lang.String';

  FUNCTION katalog_clob RETURN CLOB IS
  BEGIN
    RETURN TO_CLOB(katalog);
  END katalog_clob;

END ordx_engine;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
