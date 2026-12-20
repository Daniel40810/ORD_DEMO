-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 28: Paket ORDX_IMAGE
--
-- Ersatz fuer die Methoden von ORDSYS.ORDImage, die auf 21c nur noch werfen
-- (Stufe 0c). Das Objekt bleibt ein ORDSYS.ORDImage - Spalten und Attribute
-- wie bei Oracle -, die Logik steckt hier: Methode m(...) wird zu
-- ordx_image.m(bild, ...), Namen wie bei Oracle (setProperties ->
-- set_properties). import/export folgen mit Stufe 4, process mit Stufe 5,
-- Metadaten (getMetadata, putMetadata) mit Stufe 7.
--
-- set_properties liest das Bild (ORDX-Engine, tiefe=struktur, art=BILD) und
-- setzt height, width, contentLength, fileFormat, contentFormat,
-- compressionFormat und mimeType. Ist der Inhalt kein lesbares Bild, wirft es
-- eine Ausnahme ORA-20701 ... ORA-20709 (ORDX_FEHLER); Warnungen (z. B. eine
-- unpassende Dateiendung) stehen danach in ordx_format.letztes_ergebnis.
-- Die Variante mit p_ergebnis wirft nicht und liefert das JSON.
--
-- Kennungen nach Oracle Multimedia (doc/KONZEPT.md, Stufe 3b):
--   fileFormat         JFIF, PNGF, GIFF, BMPF, WBMP, TIFF, PBMF, PGMF, PPMF, PNMF, TGAF, RASF
--   contentFormat      z. B. 24BITRGB, 32BITRGBA, 8BITGRAYSCALE, 8BITLUTRGB(T|A), 1BITMONOCHROME
--   compressionFormat  z. B. JPEG, JPEG-PROGRESSIVE, DEFLATE, DEFLATE-ADAM7, GIFLZW,
--                      GIFLZW-INTERLACED, BMPRLE, LZW, LZWHDIFF, PACKBITS, ASCII, RAW, NONE
--
-- AUTHID CURRENT_USER wie ORDSYS: Dateien werden mit den Rechten des
-- Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 28 ORDX: Paket ORDX_IMAGE ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_image AUTHID CURRENT_USER AS

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Leeres lokales Bild, wie ORDImage.init(): localData = EMPTY_BLOB, Attribute NULL
  FUNCTION init RETURN ORDSYS.ORDImage;

  -- Bild aus einer Quelle ausserhalb der Datenbank, wie init(srcType, srcLocation, srcName);
  -- p_set_properties TRUE: gleich die Eigenschaften lesen (wie der Konstruktor
  -- ORDImage(source_type, ..., setproperties => 1))
  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDImage;

  -- Bild aus einem BLOB, wie der Konstruktor ORDImage(data BLOB, setproperties);
  -- p_name bleibt als srcName fuer die Endungspruefung
  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDImage;

  -- --------------------------------------------------------- Eigenschaften

  -- Liest das Bild und setzt die Attribute; wirft bei FEHLER (ORA-2070x)
  PROCEDURE set_properties(p_bild IN OUT NOCOPY ORDSYS.ORDImage);

  -- Wie oben, wirft aber nicht: p_ergebnis = JSON der Analyse; bei Status
  -- FEHLER bleiben die Attribute unveraendert (fuer ORD_Studio)
  PROCEDURE set_properties(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_ergebnis OUT VARCHAR2);

  -- TRUE, wenn height, width, contentLength, fileFormat, contentFormat und
  -- compressionFormat zum Inhalt passen; wirft, wenn der Inhalt kein lesbares Bild ist
  FUNCTION check_properties(p_bild ORDSYS.ORDImage) RETURN BOOLEAN;

  -- Fuer SQL: 1 = passt, 0 = passt nicht, NULL = Inhalt nicht lesbar (wirft nie)
  FUNCTION check_properties_nr(p_bild ORDSYS.ORDImage) RETURN NUMBER;

  -- Volle Pruefung als JSON: dekodieren, SHA-256 des Inhalts, Pixel-Pruefsumme
  -- (verlustfreie Formate); wirft nicht
  FUNCTION pruefen(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_height(p_bild ORDSYS.ORDImage) RETURN INTEGER;
  FUNCTION get_width(p_bild ORDSYS.ORDImage) RETURN INTEGER;
  FUNCTION get_content_length(p_bild ORDSYS.ORDImage) RETURN INTEGER;
  FUNCTION get_file_format(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_content_format(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_compression_format(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_mime_type(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_content(p_bild ORDSYS.ORDImage) RETURN BLOB;
  -- BFILE einer FILE-Quelle (wirft ORA-20707 bei anderen Quellarten)
  FUNCTION get_bfile(p_bild ORDSYS.ORDImage) RETURN BFILE;
  -- srcType://srcLocation/srcName, wie getSource
  FUNCTION get_source(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_source_type(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_source_location(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_source_name(p_bild ORDSYS.ORDImage) RETURN VARCHAR2;
  FUNCTION get_update_time(p_bild ORDSYS.ORDImage) RETURN DATE;
  FUNCTION is_local(p_bild ORDSYS.ORDImage) RETURN BOOLEAN;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_mime_type(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_mime VARCHAR2);
  -- Quelle ausserhalb der Datenbank setzen; wie setSource mit clearLocal und setUpdateTime
  PROCEDURE set_source(p_bild         IN OUT NOCOPY ORDSYS.ORDImage,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2);
  PROCEDURE set_local(p_bild IN OUT NOCOPY ORDSYS.ORDImage);
  PROCEDURE clear_local(p_bild IN OUT NOCOPY ORDSYS.ORDImage);
  PROCEDURE set_update_time(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_zeit DATE DEFAULT SYSDATE);
  -- Inhalt in localData leeren (EMPTY_BLOB) und updateTime setzen; wirksam
  -- in der Tabelle, sobald das Objekt zurueckgeschrieben wird (UPDATE)
  PROCEDURE delete_content(p_bild IN OUT NOCOPY ORDSYS.ORDImage);

END ordx_image;
/

CREATE OR REPLACE PACKAGE BODY ordx_image AS

  c_struktur CONSTANT VARCHAR2(40) := 'art=BILD';
  c_voll     CONSTANT VARCHAR2(60) := 'tiefe=voll; pruefsumme=ja; art=BILD';

  PROCEDURE pflicht(p_bild ORDSYS.ORDImage, p_methode VARCHAR2) IS
  BEGIN
    IF p_bild IS NULL OR p_bild.source IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Bild oder Quelle ist NULL');
    END IF;
  END pflicht;

  -- Attribute aus einem Ergebnis-JSON uebernehmen
  PROCEDURE uebernehmen(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_json VARCHAR2) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    p_bild.height            := l_obj.get_number('hoehe');
    p_bild.width             := l_obj.get_number('breite');
    p_bild.contentLength     := l_obj.get_number('bytes');
    p_bild.fileFormat        := l_obj.get_string('format');
    p_bild.contentFormat     := l_obj.get_string('inhaltsformat');
    p_bild.compressionFormat := l_obj.get_string('kompression');
    p_bild.mimeType          := l_obj.get_string('mime');
  END uebernehmen;

  -- ------------------------------------------------------ Fabrikfunktionen

  FUNCTION init RETURN ORDSYS.ORDImage IS
  BEGIN
    -- source, height, width, contentLength, fileFormat, contentFormat, compressionFormat, mimeType
    RETURN ORDSYS.ORDImage(ordx_source.init, NULL, NULL, NULL, NULL, NULL, NULL, NULL);
  END init;

  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDImage IS
    l_bild ORDSYS.ORDImage := ORDSYS.ORDImage(ordx_source.init(p_src_type, p_src_location, p_src_name),
                                              NULL, NULL, NULL, NULL, NULL, NULL, NULL);
  BEGIN
    IF p_set_properties THEN
      set_properties(l_bild);
    END IF;
    RETURN l_bild;
  END init;

  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDImage IS
    l_bild ORDSYS.ORDImage := ORDSYS.ORDImage(ordx_source.aus_blob(p_inhalt, p_name),
                                              NULL, NULL, NULL, NULL, NULL, NULL, NULL);
  BEGIN
    IF p_set_properties THEN
      set_properties(l_bild);
    END IF;
    RETURN l_bild;
  END aus_blob;

  -- --------------------------------------------------------- Eigenschaften

  PROCEDURE set_properties(p_bild IN OUT NOCOPY ORDSYS.ORDImage) IS
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'set_properties');
    l_json := ordx_format.analysieren(p_bild.source, c_struktur);
    ordx_fehler.pruefen(l_json);
    uebernehmen(p_bild, l_json);
  END set_properties;

  PROCEDURE set_properties(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_ergebnis OUT VARCHAR2) IS
  BEGIN
    IF p_bild IS NULL OR p_bild.source IS NULL THEN
      p_ergebnis := ordx_engine.fehler_json('set_properties: Bild oder Quelle ist NULL');
      RETURN;
    END IF;
    p_ergebnis := ordx_format.analysieren(p_bild.source, c_struktur);
    IF ordx_fehler.status(p_ergebnis) <> 'FEHLER' THEN
      uebernehmen(p_bild, p_ergebnis);
    END IF;
  END set_properties;

  FUNCTION check_properties(p_bild ORDSYS.ORDImage) RETURN BOOLEAN IS
    l_json VARCHAR2(32767);
    l_obj  JSON_OBJECT_T;

    -- NULL-sicher: zwei NULL sind gleich, NULL und ein Wert nicht
    FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      RETURN CASE WHEN a = b OR (a IS NULL AND b IS NULL) THEN TRUE ELSE FALSE END;
    END gleich;

    FUNCTION gleich_n(a NUMBER, b NUMBER) RETURN BOOLEAN IS
    BEGIN
      RETURN CASE WHEN a = b OR (a IS NULL AND b IS NULL) THEN TRUE ELSE FALSE END;
    END gleich_n;
  BEGIN
    pflicht(p_bild, 'check_properties');
    l_json := ordx_format.analysieren(p_bild.source, c_struktur);
    ordx_fehler.pruefen(l_json);
    l_obj := JSON_OBJECT_T.parse(l_json);
    RETURN gleich_n(p_bild.height, l_obj.get_number('hoehe'))
       AND gleich_n(p_bild.width, l_obj.get_number('breite'))
       AND gleich_n(p_bild.contentLength, l_obj.get_number('bytes'))
       AND gleich(p_bild.fileFormat, l_obj.get_string('format'))
       AND gleich(p_bild.contentFormat, l_obj.get_string('inhaltsformat'))
       AND gleich(p_bild.compressionFormat, l_obj.get_string('kompression'));
  END check_properties;

  FUNCTION check_properties_nr(p_bild ORDSYS.ORDImage) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN check_properties(p_bild) THEN 1 ELSE 0 END;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END check_properties_nr;

  FUNCTION pruefen(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    IF p_bild IS NULL OR p_bild.source IS NULL THEN
      RETURN ordx_engine.fehler_json('pruefen: Bild oder Quelle ist NULL');
    END IF;
    RETURN ordx_format.analysieren(p_bild.source, c_voll);
  END pruefen;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_height(p_bild ORDSYS.ORDImage) RETURN INTEGER IS
  BEGIN
    RETURN p_bild.height;
  END get_height;

  FUNCTION get_width(p_bild ORDSYS.ORDImage) RETURN INTEGER IS
  BEGIN
    RETURN p_bild.width;
  END get_width;

  FUNCTION get_content_length(p_bild ORDSYS.ORDImage) RETURN INTEGER IS
  BEGIN
    RETURN p_bild.contentLength;
  END get_content_length;

  FUNCTION get_file_format(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_bild.fileFormat;
  END get_file_format;

  FUNCTION get_content_format(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_bild.contentFormat;
  END get_content_format;

  FUNCTION get_compression_format(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_bild.compressionFormat;
  END get_compression_format;

  FUNCTION get_mime_type(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_bild.mimeType;
  END get_mime_type;

  FUNCTION get_content(p_bild ORDSYS.ORDImage) RETURN BLOB IS
  BEGIN
    RETURN ordx_source.get_local_content(p_bild.source);
  END get_content;

  FUNCTION get_bfile(p_bild ORDSYS.ORDImage) RETURN BFILE IS
  BEGIN
    pflicht(p_bild, 'get_bfile');
    RETURN ordx_source.get_bfile(p_bild.source);
  END get_bfile;

  FUNCTION get_source(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_information(p_bild.source);
  END get_source;

  FUNCTION get_source_type(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_type(p_bild.source);
  END get_source_type;

  FUNCTION get_source_location(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_location(p_bild.source);
  END get_source_location;

  FUNCTION get_source_name(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_name(p_bild.source);
  END get_source_name;

  FUNCTION get_update_time(p_bild ORDSYS.ORDImage) RETURN DATE IS
  BEGIN
    RETURN ordx_source.get_update_time(p_bild.source);
  END get_update_time;

  FUNCTION is_local(p_bild ORDSYS.ORDImage) RETURN BOOLEAN IS
  BEGIN
    RETURN ordx_source.is_local(p_bild.source);
  END is_local;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_mime_type(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_mime VARCHAR2) IS
  BEGIN
    pflicht(p_bild, 'set_mime_type');
    p_bild.mimeType := p_mime;
  END set_mime_type;

  PROCEDURE set_source(p_bild         IN OUT NOCOPY ORDSYS.ORDImage,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2) IS
  BEGIN
    pflicht(p_bild, 'set_source');
    ordx_source.set_source_information(p_bild.source, p_src_type, p_src_location, p_src_name);
    ordx_source.clear_local(p_bild.source);
    ordx_source.set_update_time(p_bild.source);
  END set_source;

  PROCEDURE set_local(p_bild IN OUT NOCOPY ORDSYS.ORDImage) IS
  BEGIN
    pflicht(p_bild, 'set_local');
    ordx_source.set_local(p_bild.source);
  END set_local;

  PROCEDURE clear_local(p_bild IN OUT NOCOPY ORDSYS.ORDImage) IS
  BEGIN
    pflicht(p_bild, 'clear_local');
    ordx_source.clear_local(p_bild.source);
  END clear_local;

  PROCEDURE set_update_time(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_zeit DATE DEFAULT SYSDATE) IS
  BEGIN
    pflicht(p_bild, 'set_update_time');
    ordx_source.set_update_time(p_bild.source, p_zeit);
  END set_update_time;

  PROCEDURE delete_content(p_bild IN OUT NOCOPY ORDSYS.ORDImage) IS
  BEGIN
    pflicht(p_bild, 'delete_content');
    p_bild.source.localData := EMPTY_BLOB();
    ordx_source.set_update_time(p_bild.source);
  END delete_content;

END ordx_image;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
