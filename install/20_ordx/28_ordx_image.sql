-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 28: Paket ORDX_IMAGE (Stand 4a)
--
-- Ersatz fuer die Methoden von ORDSYS.ORDImage, die auf 21c nur noch werfen
-- (Stufe 0c). Das Objekt bleibt ein ORDSYS.ORDImage - Spalten und Attribute
-- wie bei Oracle -, die Logik steckt hier: Methode m(...) wird zu
-- ordx_image.m(bild, ...), Namen wie bei Oracle (setProperties ->
-- set_properties). Ab 4a: import, importFrom, export, die *Source-Methoden,
-- copy und die relationale Schnittstelle (statische Methoden und Paket
-- ORD_IMAGE: getProperties, importFrom, export). process mit Stufe 5,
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

  -- ---------------------------------------------- import und export (ab 4a)
  -- Regeln fuer localData, Directory und Fehler wie in ORDX_SOURCE.

  -- import: Inhalt der Quelle (FILE) nach localData, local = 1; Quellangaben
  -- und updateTime bleiben. Danach set_properties wie bei Oracle - ausser
  -- fileFormat beginnt mit OTHER (fremdes Bild); wirft dann wie set_properties.
  PROCEDURE import(p_bild IN OUT NOCOPY ORDSYS.ORDImage);
  -- import_from: Quellangaben setzen (updateTime), dann wie import
  PROCEDURE import_from(p_bild         IN OUT NOCOPY ORDSYS.ORDImage,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2);
  -- export: localData in eine Datei (nur FILE, ueberschreibt); localData und
  -- local bleiben, die Quellangaben zeigen danach auf die Datei, updateTime
  PROCEDURE export(p_bild IN OUT NOCOPY ORDSYS.ORDImage,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2);

  -- ------------------------------------------- Zugriff auf die Quelle (ab 4a)
  -- Ohne ctx, Regeln in ORDX_SOURCE: lokal lesen und schreiben, FILE nur lesen.
  -- open_source: 0 = bereit, 1 = kein Inhalt, 2 = Directory nicht lesbar
  FUNCTION open_source(p_bild ORDSYS.ORDImage, p_user_arg RAW DEFAULT NULL) RETURN INTEGER;
  FUNCTION close_source(p_bild ORDSYS.ORDImage) RETURN INTEGER;
  FUNCTION trim_source(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_newlen INTEGER) RETURN INTEGER;
  PROCEDURE read_from_source(p_bild ORDSYS.ORDImage, p_start_pos INTEGER,
                             p_num_bytes IN OUT INTEGER, p_buffer OUT RAW);
  PROCEDURE write_to_source(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_start_pos INTEGER,
                            p_num_bytes IN OUT INTEGER, p_buffer RAW);

  -- -------------------------------------------------------- weitere (ab 4a)
  -- Kopie nach p_dest wie ORDImage.copy: alle Attribute und Quellangaben; ein
  -- lokaler Inhalt wird in einen temporaeren BLOB kopiert (mit UPDATE speichern)
  PROCEDURE copy(p_bild ORDSYS.ORDImage, p_dest IN OUT NOCOPY ORDSYS.ORDImage);
  -- Quellen-Plugins gibt es nicht: wirft immer ORA-20706
  FUNCTION process_source_command(p_bild      IN OUT NOCOPY ORDSYS.ORDImage,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW;

  -- ---------------------------------- relationale Schnittstelle (ab 4a)
  -- Statische Methoden von ORDImage und Paket ORDSYS.ORD_IMAGE auf BLOB und BFILE,
  -- ohne ctx. Ziel-LOBs: NULL -> temporaer (Sitzung), sonst geleert - ein LOB
  -- einer Tabelle braucht wie bei Oracle die Zeilensperre.

  -- Datei nach p_dest (ORDImage.importFrom)
  PROCEDURE import_from(p_dest            IN OUT NOCOPY BLOB,
                        p_source_type     VARCHAR2,
                        p_source_location VARCHAR2,
                        p_source_name     VARCHAR2);
  -- wie oben, dazu Format und MIME-Typ, wie ORDX sie erkennt (NULL: unbekannt)
  PROCEDURE import_from(p_dest            IN OUT NOCOPY BLOB,
                        p_source_type     VARCHAR2,
                        p_source_location VARCHAR2,
                        p_source_name     VARCHAR2,
                        p_format          OUT VARCHAR2,
                        p_mime_type       OUT VARCHAR2);
  -- BLOB in eine Datei (statische Methode: p_source_type muss FILE sein)
  PROCEDURE export(p_local_data      BLOB,
                   p_source_type     VARCHAR2,
                   p_source_location VARCHAR2,
                   p_source_name     VARCHAR2);
  -- wie ORD_IMAGE.export: immer FILE
  PROCEDURE export(p_src BLOB, p_dest_location VARCHAR2, p_dest_name VARCHAR2);

  -- getProperties: liest den Inhalt wie set_properties und wirft wie dort.
  -- XML im Format von Oracles Schema ordimage
  -- (<ordImageAttributes xmlns="http://xmlns.oracle.com/ord/meta/ordimage">).
  PROCEDURE get_properties(p_image_blob BLOB, p_attributes IN OUT NOCOPY CLOB);
  PROCEDURE get_properties(p_image_bfile BFILE, p_attributes IN OUT NOCOPY CLOB);
  -- die Attribute einzeln (ORD_IMAGE.getProperties ohne XML)
  PROCEDURE get_properties(p_image_blob BLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER);
  PROCEDURE get_properties(p_image_bfile BFILE,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER);
  -- XML und Attribute (statische Methode); p_file_format IN OUT: Vorgabe wie oben
  -- oder NULL, zurueck kommt das erkannte Format
  PROCEDURE get_properties(p_image_blob BLOB,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        IN OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER);
  PROCEDURE get_properties(p_image_bfile BFILE,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        IN OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER);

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

  -- ========================================================= ab Stufe 4a

  -- CLOB fuer get_properties: NULL -> temporaer, sonst geleert (ein CLOB einer
  -- Tabelle braucht wie bei Oracle die Zeilensperre)
  PROCEDURE clob_bereit(p_ziel IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_ziel IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_ziel, TRUE, DBMS_LOB.SESSION);
    ELSE
      DBMS_LOB.TRIM(p_ziel, 0);
    END IF;
  END clob_bereit;

  PROCEDURE xml_frei(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END xml_frei;

  -- Analyse fuer die relationale Schnittstelle
  FUNCTION rel_blob(p_inhalt BLOB, p_methode VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_inhalt IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BLOB ist NULL');
    END IF;
    RETURN ordx_format.analysieren(p_inhalt, NULL, c_struktur);
  END rel_blob;

  FUNCTION rel_bfile(p_datei BFILE, p_methode VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_datei IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BFILE ist NULL');
    END IF;
    RETURN ordx_format.analysieren(p_datei, NULL, c_struktur);
  END rel_bfile;

  -- wirft bei FEHLER; eine Formatvorgabe muss zum Inhalt passen
  PROCEDURE rel_pruefen(p_json VARCHAR2, p_vorgabe VARCHAR2, p_methode VARCHAR2) IS
    l_format VARCHAR2(4000);
  BEGIN
    ordx_fehler.pruefen(p_json);
    l_format := JSON_OBJECT_T.parse(p_json).get_string('format');
    IF p_vorgabe IS NOT NULL AND UPPER(p_vorgabe) <> NVL(UPPER(l_format), '-') THEN
      ordx_fehler.aufruf(p_methode || ': Formatvorgabe ' || p_vorgabe ||
                         ' passt nicht zum Inhalt (' || NVL(l_format, 'unbekannt') || ')');
    END IF;
  END rel_pruefen;

  -- Attribute aus dem Ergebnis-JSON in die OUT-Parameter
  PROCEDURE rel_werte(p_json VARCHAR2,
                      p_mime_type          OUT VARCHAR2,
                      p_width              OUT INTEGER,
                      p_height             OUT INTEGER,
                      p_file_format        OUT VARCHAR2,
                      p_content_format     OUT VARCHAR2,
                      p_compression_format OUT VARCHAR2,
                      p_content_length     OUT INTEGER) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    p_mime_type := l_obj.get_string('mime');
    p_width := l_obj.get_number('breite');
    p_height := l_obj.get_number('hoehe');
    p_file_format := l_obj.get_string('format');
    p_content_format := l_obj.get_string('inhaltsformat');
    p_compression_format := l_obj.get_string('kompression');
    p_content_length := l_obj.get_number('bytes');
  END rel_werte;

  -- XML nach Oracles Schema ordimage; leere Werte fehlen (alle Elemente sind
  -- optional, Zahlen sind positiveInteger)
  FUNCTION ordimage_xml(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
    l_xml VARCHAR2(4000);

    FUNCTION esc(p VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
      RETURN REPLACE(REPLACE(REPLACE(p, '&', '&amp;'), '<', '&lt;'), '>', '&gt;');
    END esc;

    PROCEDURE element(p_name VARCHAR2, p_wert VARCHAR2) IS
    BEGIN
      IF p_wert IS NOT NULL THEN
        l_xml := l_xml || '  <' || p_name || '>' || esc(p_wert) || '</' || p_name || '>' || CHR(10);
      END IF;
    END element;

    PROCEDURE zahl(p_name VARCHAR2, p_wert NUMBER) IS
    BEGIN
      IF p_wert > 0 THEN
        element(p_name, TO_CHAR(TRUNC(p_wert)));
      END IF;
    END zahl;
  BEGIN
    l_xml := '<ordImageAttributes xmlns="http://xmlns.oracle.com/ord/meta/ordimage">' || CHR(10);
    zahl('height', l_obj.get_number('hoehe'));
    zahl('width', l_obj.get_number('breite'));
    zahl('contentLength', l_obj.get_number('bytes'));
    element('fileFormat', l_obj.get_string('format'));
    element('contentFormat', l_obj.get_string('inhaltsformat'));
    element('compressionFormat', l_obj.get_string('kompression'));
    element('mimeType', l_obj.get_string('mime'));
    RETURN l_xml || '</ordImageAttributes>';
  END ordimage_xml;

  PROCEDURE xml_setzen(p_ziel IN OUT NOCOPY CLOB, p_json VARCHAR2) IS
    l_xml VARCHAR2(4000) := ordimage_xml(p_json);
  BEGIN
    clob_bereit(p_ziel);
    DBMS_LOB.WRITEAPPEND(p_ziel, LENGTH(l_xml), l_xml);
  END xml_setzen;

  -- ---------------------------------------------- import und export (ab 4a)

  -- fremde Bilder (fileFormat OTHER...) bekommen wie bei Oracle kein set_properties
  PROCEDURE nach_import(p_bild IN OUT NOCOPY ORDSYS.ORDImage) IS
  BEGIN
    IF NVL(UPPER(SUBSTR(p_bild.fileFormat, 1, 5)), '-') <> 'OTHER' THEN
      set_properties(p_bild);
    END IF;
  END nach_import;

  PROCEDURE import(p_bild IN OUT NOCOPY ORDSYS.ORDImage) IS
    l_mime VARCHAR2(4000);
    l_fmt  VARCHAR2(4000);
  BEGIN
    pflicht(p_bild, 'import');
    ordx_source.import(p_bild.source, l_mime, l_fmt);
    nach_import(p_bild);
  END import;

  PROCEDURE import_from(p_bild         IN OUT NOCOPY ORDSYS.ORDImage,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2) IS
    l_mime VARCHAR2(4000);
    l_fmt  VARCHAR2(4000);
  BEGIN
    pflicht(p_bild, 'import_from');
    ordx_source.import_from(p_bild.source, l_mime, l_fmt, p_src_type, p_src_location, p_src_name);
    nach_import(p_bild);
  END import_from;

  PROCEDURE export(p_bild IN OUT NOCOPY ORDSYS.ORDImage,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2) IS
  BEGIN
    pflicht(p_bild, 'export');
    ordx_source.export(p_bild.source, p_src_type, p_src_location, p_src_name);
  END export;

  -- ------------------------------------------- Zugriff auf die Quelle (ab 4a)

  FUNCTION open_source(p_bild ORDSYS.ORDImage, p_user_arg RAW DEFAULT NULL) RETURN INTEGER IS
  BEGIN
    pflicht(p_bild, 'open_source');
    RETURN ordx_source.open(p_bild.source, p_user_arg);
  END open_source;

  FUNCTION close_source(p_bild ORDSYS.ORDImage) RETURN INTEGER IS
  BEGIN
    pflicht(p_bild, 'close_source');
    RETURN ordx_source.close(p_bild.source);
  END close_source;

  FUNCTION trim_source(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_newlen INTEGER) RETURN INTEGER IS
  BEGIN
    pflicht(p_bild, 'trim_source');
    RETURN ordx_source.trim(p_bild.source, p_newlen);
  END trim_source;

  PROCEDURE read_from_source(p_bild ORDSYS.ORDImage, p_start_pos INTEGER,
                             p_num_bytes IN OUT INTEGER, p_buffer OUT RAW) IS
  BEGIN
    pflicht(p_bild, 'read_from_source');
    ordx_source.read(p_bild.source, p_start_pos, p_num_bytes, p_buffer);
  END read_from_source;

  PROCEDURE write_to_source(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_start_pos INTEGER,
                            p_num_bytes IN OUT INTEGER, p_buffer RAW) IS
  BEGIN
    pflicht(p_bild, 'write_to_source');
    ordx_source.write(p_bild.source, p_start_pos, p_num_bytes, p_buffer);
  END write_to_source;

  -- -------------------------------------------------------- weitere (ab 4a)

  PROCEDURE copy(p_bild ORDSYS.ORDImage, p_dest IN OUT NOCOPY ORDSYS.ORDImage) IS
    l_len INTEGER;
  BEGIN
    pflicht(p_bild, 'copy');
    -- source, height, width, contentLength, fileFormat, contentFormat, compressionFormat, mimeType;
    -- localData erst NULL, der Inhalt kommt danach direkt hinein (keine Kopie des LOB)
    p_dest := ORDSYS.ORDImage(
                ORDSYS.ORDSource(NULL, p_bild.source.srcType, p_bild.source.srcLocation,
                                 p_bild.source.srcName, p_bild.source.updateTime, p_bild.source.local),
                p_bild.height, p_bild.width, p_bild.contentLength, p_bild.fileFormat,
                p_bild.contentFormat, p_bild.compressionFormat, p_bild.mimeType);
    IF ordx_source.quellart(p_bild.source) = 'LOCAL' THEN
      DBMS_LOB.CREATETEMPORARY(p_dest.source.localData, TRUE, DBMS_LOB.SESSION);
      l_len := NVL(DBMS_LOB.GETLENGTH(p_bild.source.localData), 0);
      IF l_len > 0 THEN
        DBMS_LOB.COPY(p_dest.source.localData, p_bild.source.localData, l_len, 1, 1);
      END IF;
    END IF;
  END copy;

  FUNCTION process_source_command(p_bild      IN OUT NOCOPY ORDSYS.ORDImage,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW IS
  BEGIN
    p_result := NULL;
    RAISE_APPLICATION_ERROR(ordx_fehler.c_nicht_unterstuetzt,
      'ORDX: process_source_command gibt es nicht - ORDX hat keine Quellen-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_source_command;

  -- ---------------------------------- relationale Schnittstelle (ab 4a)

  PROCEDURE import_from(p_dest            IN OUT NOCOPY BLOB,
                        p_source_type     VARCHAR2,
                        p_source_location VARCHAR2,
                        p_source_name     VARCHAR2) IS
  BEGIN
    ordx_source.import_from(p_dest, p_source_type, p_source_location, p_source_name);
  END import_from;

  PROCEDURE import_from(p_dest            IN OUT NOCOPY BLOB,
                        p_source_type     VARCHAR2,
                        p_source_location VARCHAR2,
                        p_source_name     VARCHAR2,
                        p_format          OUT VARCHAR2,
                        p_mime_type       OUT VARCHAR2) IS
    l_json VARCHAR2(32767);
    l_obj  JSON_OBJECT_T;
  BEGIN
    p_format    := NULL;
    p_mime_type := NULL;
    ordx_source.import_from(p_dest, p_source_type, p_source_location, p_source_name);
    l_json := ordx_format.erkennen(p_dest, p_source_name);
    IF ordx_fehler.status(l_json) <> 'FEHLER' THEN
      l_obj       := JSON_OBJECT_T.parse(l_json);
      p_format    := l_obj.get_string('format');
      p_mime_type := l_obj.get_string('mime');
    END IF;
  END import_from;

  PROCEDURE export(p_local_data      BLOB,
                   p_source_type     VARCHAR2,
                   p_source_location VARCHAR2,
                   p_source_name     VARCHAR2) IS
  BEGIN
    ordx_source.export(p_local_data, p_source_type, p_source_location, p_source_name);
  END export;

  PROCEDURE export(p_src BLOB, p_dest_location VARCHAR2, p_dest_name VARCHAR2) IS
  BEGIN
    ordx_source.export(p_src, 'FILE', p_dest_location, p_dest_name);
  END export;

  PROCEDURE get_properties(p_image_blob BLOB, p_attributes IN OUT NOCOPY CLOB) IS
    l_json VARCHAR2(32767) := rel_blob(p_image_blob, 'get_properties');
  BEGIN
    rel_pruefen(l_json, NULL, 'get_properties');
    xml_setzen(p_attributes, l_json);
  END get_properties;

  PROCEDURE get_properties(p_image_bfile BFILE, p_attributes IN OUT NOCOPY CLOB) IS
    l_json VARCHAR2(32767) := rel_bfile(p_image_bfile, 'get_properties');
  BEGIN
    rel_pruefen(l_json, NULL, 'get_properties');
    xml_setzen(p_attributes, l_json);
  END get_properties;

  PROCEDURE get_properties(p_image_blob BLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER) IS
    l_json VARCHAR2(32767) := rel_blob(p_image_blob, 'get_properties');
  BEGIN
    rel_pruefen(l_json, NULL, 'get_properties');
    rel_werte(l_json, p_mime_type, p_width, p_height, p_file_format, p_content_format, p_compression_format, p_content_length);
  END get_properties;

  PROCEDURE get_properties(p_image_bfile BFILE,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER) IS
    l_json VARCHAR2(32767) := rel_bfile(p_image_bfile, 'get_properties');
  BEGIN
    rel_pruefen(l_json, NULL, 'get_properties');
    rel_werte(l_json, p_mime_type, p_width, p_height, p_file_format, p_content_format, p_compression_format, p_content_length);
  END get_properties;

  PROCEDURE get_properties(p_image_blob BLOB,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        IN OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER) IS
    l_json VARCHAR2(32767) := rel_blob(p_image_blob, 'get_properties');
  BEGIN
    rel_pruefen(l_json, p_file_format, 'get_properties');
    xml_setzen(p_attributes, l_json);
    rel_werte(l_json, p_mime_type, p_width, p_height, p_file_format, p_content_format, p_compression_format, p_content_length);
  END get_properties;

  PROCEDURE get_properties(p_image_bfile BFILE,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_width              OUT INTEGER,
                           p_height             OUT INTEGER,
                           p_file_format        IN OUT VARCHAR2,
                           p_content_format     OUT VARCHAR2,
                           p_compression_format OUT VARCHAR2,
                           p_content_length     OUT INTEGER) IS
    l_json VARCHAR2(32767) := rel_bfile(p_image_bfile, 'get_properties');
  BEGIN
    rel_pruefen(l_json, p_file_format, 'get_properties');
    xml_setzen(p_attributes, l_json);
    rel_werte(l_json, p_mime_type, p_width, p_height, p_file_format, p_content_format, p_compression_format, p_content_length);
  END get_properties;

END ordx_image;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
