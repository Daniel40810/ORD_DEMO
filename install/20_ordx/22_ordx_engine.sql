-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 22: Paket ORDX_ENGINE (Aufrufspezifikationen der Java-Engine, Stand 7c)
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
-- aus Filmen. Ab 5a bearbeitet die Bildwerkstatt Bilder nach einem Befehl
-- der Process-Sprache (ORDImage.process) und schreibt das Ergebnis in einen
-- temporaeren BLOB; ab 5b auch mit einem Wasserzeichen (applyWatermark).
-- Ab 6a rechnet Java die vier Merkmale von SQL/MM Still Image und vergleicht
-- sie (SI_Score).
-- Ab 7a liest Java EXIF, IPTC und XMP als XML nach Oracles Schemata und
-- schreibt XMP in JPEG, TIFF, PNG und GIF (getMetadata, putMetadata).
-- Ab 7c zieht Java den sichtbaren Text aus Dokumenten (fuer den Volltext).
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

  -- Bildwerkstatt (ab 5a): Bild nach p_befehl (Process-Sprache von Oracle) bearbeiten,
  -- Ergebnis nach p_ziel (temporaerer BLOB). Das JSON ist die Analyse des Ergebnisses
  -- (format, inhaltsformat, kompression, breite, hoehe, bytes ...) mit befehl
  -- (kanonisch), dauer_ms und Hinweisen (ORDX-0611 ... 0614); bei FEHLER bleibt
  -- p_ziel unberuehrt.
  FUNCTION bearbeiten_blob(p_inhalt BLOB, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2;
  FUNCTION bearbeiten_bfile(p_datei BFILE, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2;
  -- Befehl ohne Bild pruefen: JSON mit befehl (kanonisch) und zielformat oder Befund
  FUNCTION befehl_pruefen(p_befehl VARCHAR2) RETURN VARCHAR2;

  -- Wasserzeichen (ab 5b): Text oder Bild (immer als BLOB) auf das Bild, Ergebnis
  -- nach p_ziel wie bei bearbeiten_*. p_eigenschaften: die Eintraege der
  -- ORD_STR_LIST, mit CHR(10) verbunden. Das JSON hat zusaetzlich wasserzeichen
  -- (wirksame Eigenschaften), schrift (bei Text) und logging.
  FUNCTION wasserzeichen_text_blob(p_inhalt BLOB, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                                   p_ziel IN OUT BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_text_bfile(p_datei BFILE, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                                    p_ziel IN OUT BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_bild_blob(p_inhalt BLOB, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                                   p_ziel IN OUT BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_bild_bfile(p_datei BFILE, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                                    p_ziel IN OUT BLOB) RETURN VARCHAR2;

  -- Merkmale (ab 6a): JSON mit farbe, histogramm, positionen, textur (Textform der
  -- Engine, siehe ORDX_FORMAT.merkmale), format, mime, bytes, breite, hoehe,
  -- inhaltsformat, kompression, dauer_ms - oder einem Befund
  FUNCTION merkmale_blob(p_inhalt BLOB, p_name VARCHAR2) RETURN VARCHAR2;
  FUNCTION merkmale_bfile(p_datei BFILE, p_name VARCHAR2) RETURN VARCHAR2;
  -- zwei Merkmale in Textform vergleichen: "Farbe;Histogramm;Position;Textur", je 0
  -- bis 100, leer = nicht vergleichbar; ein Fehler kommt als JSON (beginnt mit {)
  FUNCTION aehnlichkeit(p_gesucht VARCHAR2, p_bild VARCHAR2) RETURN VARCHAR2;

  -- Metadaten (ab 7a): die Dokumente nach Oracles Schemata xmp, exif und iptc
  -- in einem Element metadaten nach p_xml (temporaerer CLOB); JSON mit format,
  -- metadatentyp, metadaten, dokumente und den Befunden. Siehe ORDX_FORMAT.metadaten
  FUNCTION metadaten_blob(p_inhalt BLOB, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT CLOB) RETURN VARCHAR2;
  FUNCTION metadaten_bfile(p_datei BFILE, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT CLOB) RETURN VARCHAR2;
  -- XMP schreiben (ab 7a): p_xmp ein Dokument xmpMetadata, Ergebnis nach p_ziel
  -- wie bei bearbeiten_*; JSON die Analyse des Ergebnisses oder ein Befund
  FUNCTION xmp_schreiben_blob(p_inhalt BLOB, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                              p_ziel IN OUT BLOB) RETURN VARCHAR2;
  FUNCTION xmp_schreiben_bfile(p_datei BFILE, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                               p_ziel IN OUT BLOB) RETURN VARCHAR2;

  -- Textauszug (ab 7c): der sichtbare Text eines Dokuments nach p_text (temporaerer
  -- CLOB); JSON die Analyse des Dokuments mit text_zeichen und text_woerter oder
  -- ein Befund (dann bleibt p_text unberuehrt). Siehe ORDX_FORMAT.textauszug
  FUNCTION text_blob(p_inhalt BLOB, p_name VARCHAR2, p_text IN OUT CLOB) RETURN VARCHAR2;
  FUNCTION text_bfile(p_datei BFILE, p_name VARCHAR2, p_text IN OUT CLOB) RETURN VARCHAR2;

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

  FUNCTION bearbeiten_blob(p_inhalt BLOB, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.bearbeitenBlob(oracle.sql.BLOB, java.lang.String, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION bearbeiten_bfile(p_datei BFILE, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.bearbeitenBfile(oracle.sql.BFILE, java.lang.String, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION befehl_pruefen(p_befehl VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.befehlPruefen(java.lang.String) return java.lang.String';

  FUNCTION wasserzeichen_text_blob(p_inhalt BLOB, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                                   p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.wasserzeichenTextBlob(oracle.sql.BLOB, java.lang.String, java.lang.String, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION wasserzeichen_text_bfile(p_datei BFILE, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                                    p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.wasserzeichenTextBfile(oracle.sql.BFILE, java.lang.String, java.lang.String, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION wasserzeichen_bild_blob(p_inhalt BLOB, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                                   p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.wasserzeichenBildBlob(oracle.sql.BLOB, java.lang.String, oracle.sql.BLOB, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION wasserzeichen_bild_bfile(p_datei BFILE, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                                    p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.wasserzeichenBildBfile(oracle.sql.BFILE, java.lang.String, oracle.sql.BLOB, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION merkmale_blob(p_inhalt BLOB, p_name VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.merkmaleBlob(oracle.sql.BLOB, java.lang.String) return java.lang.String';

  FUNCTION merkmale_bfile(p_datei BFILE, p_name VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.merkmaleBfile(oracle.sql.BFILE, java.lang.String) return java.lang.String';

  FUNCTION aehnlichkeit(p_gesucht VARCHAR2, p_bild VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.aehnlichkeit(java.lang.String, java.lang.String) return java.lang.String';

  FUNCTION metadaten_blob(p_inhalt BLOB, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT CLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.metadatenBlob(oracle.sql.BLOB, java.lang.String, java.lang.String, oracle.sql.CLOB[]) return java.lang.String';

  FUNCTION metadaten_bfile(p_datei BFILE, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT CLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.metadatenBfile(oracle.sql.BFILE, java.lang.String, java.lang.String, oracle.sql.CLOB[]) return java.lang.String';

  FUNCTION xmp_schreiben_blob(p_inhalt BLOB, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                              p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.xmpSchreibenBlob(oracle.sql.BLOB, java.lang.String, oracle.sql.CLOB, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION xmp_schreiben_bfile(p_datei BFILE, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                               p_ziel IN OUT BLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.xmpSchreibenBfile(oracle.sql.BFILE, java.lang.String, oracle.sql.CLOB, java.lang.String, oracle.sql.BLOB[]) return java.lang.String';

  FUNCTION text_blob(p_inhalt BLOB, p_name VARCHAR2, p_text IN OUT CLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.textBlob(oracle.sql.BLOB, java.lang.String, oracle.sql.CLOB[]) return java.lang.String';

  FUNCTION text_bfile(p_datei BFILE, p_name VARCHAR2, p_text IN OUT CLOB) RETURN VARCHAR2
    AS LANGUAGE JAVA
    NAME 'com.dan.ordx.db.OrdxDb.textBfile(oracle.sql.BFILE, java.lang.String, oracle.sql.CLOB[]) return java.lang.String';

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
