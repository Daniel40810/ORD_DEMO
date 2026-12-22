-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 28: Paket ORDX_IMAGE (Stand 7a)
--
-- Ersatz fuer die Methoden von ORDSYS.ORDImage, die auf 21c nur noch werfen
-- (Stufe 0c). Das Objekt bleibt ein ORDSYS.ORDImage - Spalten und Attribute
-- wie bei Oracle -, die Logik steckt hier: Methode m(...) wird zu
-- ordx_image.m(bild, ...), Namen wie bei Oracle (setProperties ->
-- set_properties). Ab 4a: import, importFrom, export, die *Source-Methoden,
-- copy und die relationale Schnittstelle (statische Methoden und Paket
-- ORD_IMAGE: getProperties, importFrom, export). Ab 5a die Bildwerkstatt:
-- process, processCopy (Methoden und statisch) und aus ORD_IMAGE convert,
-- crop, flip, grayscale, mirror, page, process, processCopy, rotate, scale.
-- Ab 5b applyWatermark (Text und Bild, Methoden und statisch) und
-- ORD_IMAGE.thumbnail; die SQL/MM-Thumbnails stehen in ORDX_SI. Ab 7a die
-- Metadaten: getMetadata (EXIF, IPTC, XMP und die Attribute als Dokumente nach
-- Oracles Schemata, zurueck als SYS.XMLSequenceType) und putMetadata (XMP),
-- Methoden und statisch; process nimmt Metadaten mit (Regeln in
-- doc/pruefung/stufe7a.md), Thumbnails nicht (nometadata).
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

  -- Wie bei Oracle: setzt updateTime, NULL ergibt ORA-20707 (beides ab 9a)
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

  -- ====================================================== Bildwerkstatt (ab 5a)
  -- Befehle in der Process-Sprache von Oracle Multimedia ('name=wert', z. B.
  -- 'fileFormat=PNGF maxScale=160 160'), gelesen von der ORDX-Engine (doc/KONZEPT.md,
  -- Stufe 5). Fehler werfen ORA-20701 ... ORA-20709 mit dem Befund (ungueltiger
  -- Befehl ORDX-0601 ... 0604 und ORA-20707, nicht unterstuetzt ORDX-0605 ... 0607
  -- und ORA-20706, unlesbare Quelle wie set_properties). Die Attribute des
  -- Ergebnisses stammen aus seiner Analyse durch ORDX. Metadaten der Quelle
  -- uebernimmt Stufe 5 nicht (Hinweis ORDX-0611 in ordx_format.letztes_ergebnis).
  --
  -- localData des Ziels: ein temporaerer LOB oder ein LOB der Tabelle mit
  -- Zeilensperre wird beschrieben; ohne Sperre oder als EMPTY_BLOB() in einer
  -- Variablen wird er durch einen temporaeren LOB ersetzt (dann mit UPDATE
  -- speichern) - wie write/trim in ORDX_SOURCE.

  -- ORDImage.process: das lokale Bild selbst bearbeiten (Daten nicht lokal:
  -- ORA-20707 wie DATA_NOT_LOCAL, dann process_copy verwenden)
  PROCEDURE process(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_command VARCHAR2);
  -- ORDImage.processCopy: Quelle lokal oder Datei, Ergebnis lokal nach p_dest
  -- (p_dest NULL: neues Bild; local = 1, die Quellangaben von p_dest bleiben)
  PROCEDURE process_copy(p_bild ORDSYS.ORDImage, p_command VARCHAR2, p_dest IN OUT NOCOPY ORDSYS.ORDImage);

  -- Befehl ohne Bild pruefen: kanonische Form, z. B. fuer KA_ABLEITUNG; wirft
  -- bei einem ungueltigen Befehl wie process
  FUNCTION befehl(p_command VARCHAR2) RETURN VARCHAR2;

  -- statische Methoden von ORDImage und ORD_IMAGE.process/processCopy (Ziel-LOBs
  -- wie in der relationalen Schnittstelle: NULL -> temporaer, sonst geleert)
  PROCEDURE process(p_image_blob IN OUT NOCOPY BLOB, p_command VARCHAR2);
  -- mit Angaben zur Quelle: was nicht NULL ist, muss zum Inhalt passen (sonst ORA-20707)
  PROCEDURE process(p_image_blob         IN OUT NOCOPY BLOB,
                    p_command            VARCHAR2,
                    p_width              INTEGER,
                    p_height             INTEGER,
                    p_file_format        VARCHAR2,
                    p_content_format     VARCHAR2,
                    p_compression_format VARCHAR2);
  PROCEDURE process_copy(p_image_blob BLOB, p_command VARCHAR2, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE process_copy(p_image_bfile BFILE, p_command VARCHAR2, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE process_copy(p_image_blob         BLOB,
                         p_command            VARCHAR2,
                         p_dest               IN OUT NOCOPY BLOB,
                         p_width              INTEGER,
                         p_height             INTEGER,
                         p_file_format        VARCHAR2,
                         p_content_format     VARCHAR2,
                         p_compression_format VARCHAR2);
  PROCEDURE process_copy(p_image_bfile        BFILE,
                         p_command            VARCHAR2,
                         p_dest               IN OUT NOCOPY BLOB,
                         p_width              INTEGER,
                         p_height             INTEGER,
                         p_file_format        VARCHAR2,
                         p_content_format     VARCHAR2,
                         p_compression_format VARCHAR2);

  -- Paket ORD_IMAGE: je an Ort und Stelle (BLOB), BFILE -> p_dest, BLOB -> p_dest.
  -- Sie werden zu Befehlen: convert = fileFormat, crop = cut, flip, mirror,
  -- grayscale = contentFormat=8bitgray, page, rotate, scale(Breite, Hoehe) =
  -- maxScale (Seitenverhaeltnis bleibt), scale(Faktor) = scale.
  PROCEDURE convert(p_image_blob IN OUT NOCOPY BLOB, p_file_format VARCHAR2);
  PROCEDURE convert(p_image_bfile BFILE, p_file_format VARCHAR2, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE convert(p_image_blob BLOB, p_file_format VARCHAR2, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE crop(p_image_blob IN OUT NOCOPY BLOB, p_origin_x NUMBER, p_origin_y NUMBER,
                 p_width NUMBER, p_height NUMBER);
  PROCEDURE crop(p_image_bfile BFILE, p_origin_x NUMBER, p_origin_y NUMBER,
                 p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE crop(p_image_blob BLOB, p_origin_x NUMBER, p_origin_y NUMBER,
                 p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE flip(p_image_blob IN OUT NOCOPY BLOB);
  PROCEDURE flip(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE flip(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE grayscale(p_image_blob IN OUT NOCOPY BLOB);
  PROCEDURE grayscale(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE grayscale(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE mirror(p_image_blob IN OUT NOCOPY BLOB);
  PROCEDURE mirror(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE mirror(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB);
  -- page: Seite eines TIFF, ab 0
  PROCEDURE page(p_image_blob IN OUT NOCOPY BLOB, p_page_number NUMBER);
  PROCEDURE page(p_image_bfile BFILE, p_page_number NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE page(p_image_blob BLOB, p_page_number NUMBER, p_dest IN OUT NOCOPY BLOB);
  -- rotate: Winkel in Grad, positiv im Uhrzeigersinn
  PROCEDURE rotate(p_image_blob IN OUT NOCOPY BLOB, p_angle NUMBER);
  PROCEDURE rotate(p_image_bfile BFILE, p_angle NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE rotate(p_image_blob BLOB, p_angle NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE scale(p_image_blob IN OUT NOCOPY BLOB, p_width NUMBER, p_height NUMBER);
  PROCEDURE scale(p_image_bfile BFILE, p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE scale(p_image_blob BLOB, p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE scale(p_image_blob IN OUT NOCOPY BLOB, p_scale_factor NUMBER);
  PROCEDURE scale(p_image_bfile BFILE, p_scale_factor NUMBER, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE scale(p_image_blob BLOB, p_scale_factor NUMBER, p_dest IN OUT NOCOPY BLOB);

  -- applyWatermark (ab 5b): Text oder Bild auf das Bild, Ergebnis nach p_dest im
  -- Format, Inhalts- und Kompressionsformat der Quelle. ORDImage-Ziel wie bei
  -- process_copy (NULL wird ein neues lokales Bild), BLOB-Ziel wie bei den
  -- statischen Methoden (NULL -> temporaer, sonst geleert). Quelle und
  -- Wasserzeichenbild duerfen lokal oder eine Datei sein. p_logging: was
  -- auffiel, englisch wie bei Oracle (z. B. "WARNING: text is too long and
  -- truncated."), NULL ohne Auffaelligkeit. Eigenschaften "name=wert" nach
  -- Oracles Tabelle D-2: font_name, font_style, font_size, text_color,
  -- text_color_red/green/blue, position, position_x/position_y, transparency,
  -- width, height (doc/KONZEPT.md, Stufe 5); ungueltige werden ignoriert.
  PROCEDURE apply_watermark(p_bild                 ORDSYS.ORDImage,
                            p_added_text           VARCHAR2,
                            p_dest                 IN OUT NOCOPY ORDSYS.ORDImage,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL);
  PROCEDURE apply_watermark(p_bild                 ORDSYS.ORDImage,
                            p_added_image          ORDSYS.ORDImage,
                            p_dest                 IN OUT NOCOPY ORDSYS.ORDImage,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL);
  PROCEDURE apply_watermark(p_image_blob           BLOB,
                            p_added_text           VARCHAR2,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL);
  PROCEDURE apply_watermark(p_image_blob           BLOB,
                            p_added_image          BLOB,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL);
  PROCEDURE apply_watermark(p_image_bfile          BFILE,
                            p_added_text           VARCHAR2,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL);
  PROCEDURE apply_watermark(p_image_bfile          BFILE,
                            p_added_image          BFILE,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL);

  -- ORD_IMAGE.thumbnail (ab 5b): hoechstens 80 x 80 mit Seitenverhaeltnis
  -- (maxScale=80 80, vergroessert auch kleine Bilder), Format der Quelle
  PROCEDURE thumbnail(p_image_blob IN OUT NOCOPY BLOB);
  PROCEDURE thumbnail(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB);
  PROCEDURE thumbnail(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB);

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

  -- -------------------------------------------------------- Metadaten (ab 7a)

  -- ORDImage.getMetadata: Dokumente nach Oracles Schemata in der Reihenfolge
  -- ordImageAttributes (ORDIMAGE), xmpMetadata (XMP), exifMetadata (EXIF),
  -- iptcMetadata (IPTC-IIM) - jedes nur, wenn das Bild es hat. p_metadata_type:
  -- ALL (Vorgabe), ORDIMAGE, XMP, EXIF, IPTC-IIM (auch IPTC). ORDIMAGE kommt beim
  -- Objekt aus seinen Attributen, beim BLOB/BFILE aus dem Inhalt. Liest den Inhalt
  -- (lokal oder Datei) und wirft bei einem unlesbaren Inhalt (ORA-207xx); kaputte
  -- Bloecke und ausgelassene Werte stehen danach in ordx_format.letztes_ergebnis.
  FUNCTION get_metadata(p_bild ORDSYS.ORDImage, p_metadata_type VARCHAR2 DEFAULT 'ALL')
    RETURN SYS.XMLSequenceType;
  -- statisch (ORDImage.getMetadata(BLOB|BFILE), ORD_IMAGE.getMetadata)
  FUNCTION get_metadata(p_image_blob BLOB, p_metadata_type VARCHAR2 DEFAULT 'ALL')
    RETURN SYS.XMLSequenceType;
  FUNCTION get_metadata(p_image_bfile BFILE, p_metadata_type VARCHAR2 DEFAULT 'ALL')
    RETURN SYS.XMLSequenceType;

  -- ORDImage.putMetadata: schreibt XMP (nur XMP, wie Oracle) in das lokale Bild;
  -- p_xml_data muss nach Oracles Schema xmp gueltig sein (xmpMetadata mit
  -- rdf:RDF). Vorhandenes XMP wird ersetzt, alles andere bleibt. p_encoding:
  -- UTF-8 (Vorgabe), UTF-16, UTF-16BE, UTF-16LE; PNG und GIF nur UTF-8. Danach
  -- stimmen contentLength und die anderen Attribute wieder.
  PROCEDURE put_metadata(p_bild          IN OUT NOCOPY ORDSYS.ORDImage,
                         p_xml_data      SYS.XMLType,
                         p_metadata_type VARCHAR2 DEFAULT 'XMP',
                         p_encoding      VARCHAR2 DEFAULT 'UTF-8');
  -- statisch: Ergebnis nach p_dest (NULL: ein neuer temporaerer BLOB)
  PROCEDURE put_metadata(p_image_blob    BLOB,
                         p_dest          IN OUT NOCOPY BLOB,
                         p_xml_data      SYS.XMLType,
                         p_metadata_type VARCHAR2 DEFAULT 'XMP',
                         p_encoding      VARCHAR2 DEFAULT 'UTF-8');
  PROCEDURE put_metadata(p_image_bfile   BFILE,
                         p_dest          IN OUT NOCOPY BLOB,
                         p_xml_data      SYS.XMLType,
                         p_metadata_type VARCHAR2 DEFAULT 'XMP',
                         p_encoding      VARCHAR2 DEFAULT 'UTF-8');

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
    IF p_mime IS NULL THEN
      ordx_fehler.aufruf('set_mime_type: Wert ist NULL');
    END IF;
    p_bild.mimeType := p_mime;
    ordx_source.set_update_time(p_bild.source);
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

  -- ====================================================== Bildwerkstatt (ab 5a)

  PROCEDURE blob_frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END blob_frei;

  -- localData bekommt den Inhalt von p_neu: in den LOB, wenn er beschreibbar ist
  -- (temporaer oder Tabelle mit Sperre); sonst wird p_neu selbst eingesetzt
  -- (ORA-22920 ohne Sperre, ORA-22275 EMPTY_BLOB in einer Variablen ...)
  PROCEDURE inhalt_setzen(p_lob IN OUT NOCOPY BLOB, p_neu IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NULL THEN
      p_lob := p_neu;
      p_neu := NULL;
      RETURN;
    END IF;
    BEGIN
      DBMS_LOB.TRIM(p_lob, 0);
      DBMS_LOB.COPY(p_lob, p_neu, DBMS_LOB.GETLENGTH(p_neu), 1, 1);
      blob_frei(p_neu);
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE IN (-22920, -22275, -22292, -22990) THEN
          p_lob := p_neu;
          p_neu := NULL;
        ELSE
          blob_frei(p_neu);
          RAISE;
        END IF;
    END;
  END inhalt_setzen;

  -- relationaler Ziel-LOB (Regel aus 4a): NULL -> der temporaere Ergebnis-LOB
  -- selbst, sonst geleert und beschrieben (ein LOB der Tabelle braucht die Sperre)
  PROCEDURE ziel_setzen(p_dest IN OUT NOCOPY BLOB, p_neu IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_dest IS NULL THEN
      p_dest := p_neu;
      p_neu := NULL;
      RETURN;
    END IF;
    BEGIN
      DBMS_LOB.TRIM(p_dest, 0);
      DBMS_LOB.COPY(p_dest, p_neu, DBMS_LOB.GETLENGTH(p_neu), 1, 1);
    EXCEPTION
      WHEN OTHERS THEN
        blob_frei(p_neu);
        RAISE;
    END;
    blob_frei(p_neu);
  END ziel_setzen;

  -- Angaben zur Quelle (statische process/processCopy): was nicht NULL ist, muss passen
  PROCEDURE angaben_pruefen(p_json               VARCHAR2,
                            p_width              INTEGER,
                            p_height             INTEGER,
                            p_file_format        VARCHAR2,
                            p_content_format     VARCHAR2,
                            p_compression_format VARCHAR2,
                            p_methode            VARCHAR2) IS
    l_obj JSON_OBJECT_T;

    PROCEDURE vergleich(p_name VARCHAR2, p_soll VARCHAR2, p_ist VARCHAR2) IS
    BEGIN
      IF p_soll IS NOT NULL AND UPPER(p_soll) <> NVL(UPPER(p_ist), '-') THEN
        ordx_fehler.aufruf(p_methode || ': Angabe ' || p_name || ' = ' || p_soll ||
                           ' passt nicht zum Inhalt (' || NVL(p_ist, 'unbekannt') || ')');
      END IF;
    END vergleich;
  BEGIN
    IF COALESCE(TO_CHAR(p_width), TO_CHAR(p_height), p_file_format, p_content_format,
                p_compression_format) IS NULL THEN
      RETURN;
    END IF;
    ordx_fehler.pruefen(p_json);
    l_obj := JSON_OBJECT_T.parse(p_json);
    vergleich('width', TO_CHAR(p_width), TO_CHAR(l_obj.get_number('breite')));
    vergleich('height', TO_CHAR(p_height), TO_CHAR(l_obj.get_number('hoehe')));
    vergleich('fileFormat', p_file_format, l_obj.get_string('format'));
    vergleich('contentFormat', p_content_format, l_obj.get_string('inhaltsformat'));
    vergleich('compressionFormat', p_compression_format, l_obj.get_string('kompression'));
  END angaben_pruefen;

  FUNCTION befehl(p_command VARCHAR2) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767) := ordx_format.befehl_pruefen(p_command);
  BEGIN
    ordx_fehler.pruefen(l_json);
    RETURN JSON_OBJECT_T.parse(l_json).get_string('befehl');
  END befehl;

  PROCEDURE process(p_bild IN OUT NOCOPY ORDSYS.ORDImage, p_command VARCHAR2) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'process');
    IF ordx_source.quellart(p_bild.source) <> 'LOCAL' THEN
      ordx_fehler.aufruf('process: das Bild ist nicht lokal (wie DATA_NOT_LOCAL) - process_copy liest auch Dateien');
    END IF;
    l_json := ordx_format.bearbeiten(p_bild.source, p_command, l_neu);
    ordx_fehler.pruefen(l_json);
    inhalt_setzen(p_bild.source.localData, l_neu);
    uebernehmen(p_bild, l_json);
    ordx_source.set_update_time(p_bild.source);
  END process;

  PROCEDURE process_copy(p_bild ORDSYS.ORDImage, p_command VARCHAR2, p_dest IN OUT NOCOPY ORDSYS.ORDImage) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'process_copy');
    l_json := ordx_format.bearbeiten(p_bild.source, p_command, l_neu);
    ordx_fehler.pruefen(l_json);
    IF p_dest IS NULL OR p_dest.source IS NULL THEN
      -- source, height, width, contentLength, fileFormat, contentFormat, compressionFormat, mimeType
      p_dest := ORDSYS.ORDImage(ORDSYS.ORDSource(NULL, NULL, NULL, NULL, SYSDATE, 1),
                                NULL, NULL, NULL, NULL, NULL, NULL, NULL);
    END IF;
    inhalt_setzen(p_dest.source.localData, l_neu);
    p_dest.source.local := 1;
    uebernehmen(p_dest, l_json);
    ordx_source.set_update_time(p_dest.source);
  END process_copy;

  -- ------------------------------------------- relational (statisch, ORD_IMAGE)

  -- an Ort und Stelle: Ergebnis zurueck in p_blob
  PROCEDURE rel_ort(p_blob IN OUT NOCOPY BLOB, p_befehl VARCHAR2, p_methode VARCHAR2) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_blob IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BLOB ist NULL');
    END IF;
    l_json := ordx_format.bearbeiten(p_blob, NULL, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_blob, l_neu);
  END rel_ort;

  PROCEDURE rel_kopie(p_blob BLOB, p_befehl VARCHAR2, p_dest IN OUT NOCOPY BLOB, p_methode VARCHAR2) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_blob IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BLOB ist NULL');
    END IF;
    l_json := ordx_format.bearbeiten(p_blob, NULL, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
  END rel_kopie;

  PROCEDURE rel_kopie(p_datei BFILE, p_befehl VARCHAR2, p_dest IN OUT NOCOPY BLOB, p_methode VARCHAR2) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_datei IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BFILE ist NULL');
    END IF;
    l_json := ordx_format.bearbeiten(p_datei, NULL, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
  END rel_kopie;

  -- Zahl fuer einen Befehl: ganz und nicht negativ, sonst ORA-20707
  FUNCTION ganz(p_wert NUMBER, p_name VARCHAR2, p_methode VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_wert IS NULL OR p_wert <> TRUNC(p_wert) OR p_wert < 0 THEN
      ordx_fehler.aufruf(p_methode || ': ' || p_name || ' = ' || NVL(TO_CHAR(p_wert), 'NULL') ||
                         ' (ganze Zahl ab 0 erwartet)');
    END IF;
    RETURN TO_CHAR(p_wert);
  END ganz;

  -- Gleitkommazahl fuer einen Befehl, mit Punkt und hoechstens 6 Nachkommastellen
  FUNCTION zahl(p_wert NUMBER, p_name VARCHAR2, p_methode VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_wert IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': ' || p_name || ' ist NULL');
    END IF;
    RETURN TO_CHAR(ROUND(p_wert, 6), 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,''');
  END zahl;

  -- Dateiformat fuer convert: nur Buchstaben (kein zweiter Operator im Befehl)
  FUNCTION format_wert(p_format VARCHAR2, p_methode VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_format IS NULL OR NOT REGEXP_LIKE(p_format, '^[A-Za-z]{3,4}$') THEN
      ordx_fehler.aufruf(p_methode || ': Dateiformat ' || NVL(p_format, 'NULL') || ' ist ungueltig');
    END IF;
    RETURN p_format;
  END format_wert;

  PROCEDURE process(p_image_blob IN OUT NOCOPY BLOB, p_command VARCHAR2) IS
  BEGIN
    rel_ort(p_image_blob, p_command, 'process');
  END process;

  PROCEDURE process(p_image_blob         IN OUT NOCOPY BLOB,
                    p_command            VARCHAR2,
                    p_width              INTEGER,
                    p_height             INTEGER,
                    p_file_format        VARCHAR2,
                    p_content_format     VARCHAR2,
                    p_compression_format VARCHAR2) IS
  BEGIN
    IF COALESCE(TO_CHAR(p_width), TO_CHAR(p_height), p_file_format, p_content_format,
                p_compression_format) IS NOT NULL THEN
      angaben_pruefen(rel_blob(p_image_blob, 'process'), p_width, p_height, p_file_format,
                      p_content_format, p_compression_format, 'process');
    END IF;
    rel_ort(p_image_blob, p_command, 'process');
  END process;

  PROCEDURE process_copy(p_image_blob BLOB, p_command VARCHAR2, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, p_command, p_dest, 'process_copy');
  END process_copy;

  PROCEDURE process_copy(p_image_bfile BFILE, p_command VARCHAR2, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, p_command, p_dest, 'process_copy');
  END process_copy;

  PROCEDURE process_copy(p_image_blob         BLOB,
                         p_command            VARCHAR2,
                         p_dest               IN OUT NOCOPY BLOB,
                         p_width              INTEGER,
                         p_height             INTEGER,
                         p_file_format        VARCHAR2,
                         p_content_format     VARCHAR2,
                         p_compression_format VARCHAR2) IS
  BEGIN
    IF COALESCE(TO_CHAR(p_width), TO_CHAR(p_height), p_file_format, p_content_format,
                p_compression_format) IS NOT NULL THEN
      angaben_pruefen(rel_blob(p_image_blob, 'process_copy'), p_width, p_height, p_file_format,
                      p_content_format, p_compression_format, 'process_copy');
    END IF;
    rel_kopie(p_image_blob, p_command, p_dest, 'process_copy');
  END process_copy;

  PROCEDURE process_copy(p_image_bfile        BFILE,
                         p_command            VARCHAR2,
                         p_dest               IN OUT NOCOPY BLOB,
                         p_width              INTEGER,
                         p_height             INTEGER,
                         p_file_format        VARCHAR2,
                         p_content_format     VARCHAR2,
                         p_compression_format VARCHAR2) IS
  BEGIN
    IF COALESCE(TO_CHAR(p_width), TO_CHAR(p_height), p_file_format, p_content_format,
                p_compression_format) IS NOT NULL THEN
      angaben_pruefen(rel_bfile(p_image_bfile, 'process_copy'), p_width, p_height, p_file_format,
                      p_content_format, p_compression_format, 'process_copy');
    END IF;
    rel_kopie(p_image_bfile, p_command, p_dest, 'process_copy');
  END process_copy;

  -- ------------------------------------------------------------- ORD_IMAGE

  PROCEDURE convert(p_image_blob IN OUT NOCOPY BLOB, p_file_format VARCHAR2) IS
  BEGIN
    rel_ort(p_image_blob, 'fileFormat=' || format_wert(p_file_format, 'convert'), 'convert');
  END convert;

  PROCEDURE convert(p_image_bfile BFILE, p_file_format VARCHAR2, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'fileFormat=' || format_wert(p_file_format, 'convert'), p_dest, 'convert');
  END convert;

  PROCEDURE convert(p_image_blob BLOB, p_file_format VARCHAR2, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'fileFormat=' || format_wert(p_file_format, 'convert'), p_dest, 'convert');
  END convert;

  FUNCTION cut_befehl(p_x NUMBER, p_y NUMBER, p_w NUMBER, p_h NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'cut=' || ganz(p_x, 'originX', 'crop') || ' ' || ganz(p_y, 'originY', 'crop') || ' ' ||
           ganz(p_w, 'width', 'crop') || ' ' || ganz(p_h, 'height', 'crop');
  END cut_befehl;

  PROCEDURE crop(p_image_blob IN OUT NOCOPY BLOB, p_origin_x NUMBER, p_origin_y NUMBER,
                 p_width NUMBER, p_height NUMBER) IS
  BEGIN
    rel_ort(p_image_blob, cut_befehl(p_origin_x, p_origin_y, p_width, p_height), 'crop');
  END crop;

  PROCEDURE crop(p_image_bfile BFILE, p_origin_x NUMBER, p_origin_y NUMBER,
                 p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, cut_befehl(p_origin_x, p_origin_y, p_width, p_height), p_dest, 'crop');
  END crop;

  PROCEDURE crop(p_image_blob BLOB, p_origin_x NUMBER, p_origin_y NUMBER,
                 p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, cut_befehl(p_origin_x, p_origin_y, p_width, p_height), p_dest, 'crop');
  END crop;

  PROCEDURE flip(p_image_blob IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_ort(p_image_blob, 'flip', 'flip');
  END flip;

  PROCEDURE flip(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'flip', p_dest, 'flip');
  END flip;

  PROCEDURE flip(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'flip', p_dest, 'flip');
  END flip;

  PROCEDURE grayscale(p_image_blob IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_ort(p_image_blob, 'contentFormat=8bitgray', 'grayscale');
  END grayscale;

  PROCEDURE grayscale(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'contentFormat=8bitgray', p_dest, 'grayscale');
  END grayscale;

  PROCEDURE grayscale(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'contentFormat=8bitgray', p_dest, 'grayscale');
  END grayscale;

  PROCEDURE mirror(p_image_blob IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_ort(p_image_blob, 'mirror', 'mirror');
  END mirror;

  PROCEDURE mirror(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'mirror', p_dest, 'mirror');
  END mirror;

  PROCEDURE mirror(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'mirror', p_dest, 'mirror');
  END mirror;

  PROCEDURE page(p_image_blob IN OUT NOCOPY BLOB, p_page_number NUMBER) IS
  BEGIN
    rel_ort(p_image_blob, 'page=' || ganz(p_page_number, 'pageNumber', 'page'), 'page');
  END page;

  PROCEDURE page(p_image_bfile BFILE, p_page_number NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'page=' || ganz(p_page_number, 'pageNumber', 'page'), p_dest, 'page');
  END page;

  PROCEDURE page(p_image_blob BLOB, p_page_number NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'page=' || ganz(p_page_number, 'pageNumber', 'page'), p_dest, 'page');
  END page;

  PROCEDURE rotate(p_image_blob IN OUT NOCOPY BLOB, p_angle NUMBER) IS
  BEGIN
    rel_ort(p_image_blob, 'rotate=' || zahl(p_angle, 'angle', 'rotate'), 'rotate');
  END rotate;

  PROCEDURE rotate(p_image_bfile BFILE, p_angle NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'rotate=' || zahl(p_angle, 'angle', 'rotate'), p_dest, 'rotate');
  END rotate;

  PROCEDURE rotate(p_image_blob BLOB, p_angle NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'rotate=' || zahl(p_angle, 'angle', 'rotate'), p_dest, 'rotate');
  END rotate;

  FUNCTION max_befehl(p_w NUMBER, p_h NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'maxScale=' || ganz(p_w, 'width', 'scale') || ' ' || ganz(p_h, 'height', 'scale');
  END max_befehl;

  PROCEDURE scale(p_image_blob IN OUT NOCOPY BLOB, p_width NUMBER, p_height NUMBER) IS
  BEGIN
    rel_ort(p_image_blob, max_befehl(p_width, p_height), 'scale');
  END scale;

  PROCEDURE scale(p_image_bfile BFILE, p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, max_befehl(p_width, p_height), p_dest, 'scale');
  END scale;

  PROCEDURE scale(p_image_blob BLOB, p_width NUMBER, p_height NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, max_befehl(p_width, p_height), p_dest, 'scale');
  END scale;

  PROCEDURE scale(p_image_blob IN OUT NOCOPY BLOB, p_scale_factor NUMBER) IS
  BEGIN
    rel_ort(p_image_blob, 'scale=' || zahl(p_scale_factor, 'scaleFactor', 'scale'), 'scale');
  END scale;

  PROCEDURE scale(p_image_bfile BFILE, p_scale_factor NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'scale=' || zahl(p_scale_factor, 'scaleFactor', 'scale'), p_dest, 'scale');
  END scale;

  PROCEDURE scale(p_image_blob BLOB, p_scale_factor NUMBER, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'scale=' || zahl(p_scale_factor, 'scaleFactor', 'scale'), p_dest, 'scale');
  END scale;

  -- ---------------------------------------------------- Wasserzeichen (ab 5b)

  -- Ergebnis in ein ORDImage (Regel von process_copy)
  PROCEDURE bild_setzen(p_dest IN OUT NOCOPY ORDSYS.ORDImage, p_neu IN OUT NOCOPY BLOB, p_json VARCHAR2) IS
  BEGIN
    IF p_dest IS NULL OR p_dest.source IS NULL THEN
      -- source, height, width, contentLength, fileFormat, contentFormat, compressionFormat, mimeType
      p_dest := ORDSYS.ORDImage(ORDSYS.ORDSource(NULL, NULL, NULL, NULL, SYSDATE, 1),
                                NULL, NULL, NULL, NULL, NULL, NULL, NULL);
    END IF;
    inhalt_setzen(p_dest.source.localData, p_neu);
    p_dest.source.local := 1;
    uebernehmen(p_dest, p_json);
    ordx_source.set_update_time(p_dest.source);
  END bild_setzen;

  FUNCTION logtext(p_json VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN JSON_OBJECT_T.parse(p_json).get_string('logging');
  END logtext;

  PROCEDURE apply_watermark(p_bild                 ORDSYS.ORDImage,
                            p_added_text           VARCHAR2,
                            p_dest                 IN OUT NOCOPY ORDSYS.ORDImage,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'apply_watermark');
    l_json := ordx_format.wasserzeichen(p_bild.source, p_added_text,
                                        ordx_format.eigenschaften(p_watermark_properties), l_neu);
    ordx_fehler.pruefen(l_json);
    bild_setzen(p_dest, l_neu, l_json);
    p_logging := logtext(l_json);
  END apply_watermark;

  PROCEDURE apply_watermark(p_bild                 ORDSYS.ORDImage,
                            p_added_image          ORDSYS.ORDImage,
                            p_dest                 IN OUT NOCOPY ORDSYS.ORDImage,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'apply_watermark');
    pflicht(p_added_image, 'apply_watermark (Wasserzeichenbild)');
    l_json := ordx_format.wasserzeichen_bild(p_bild.source, p_added_image.source,
                                             ordx_format.eigenschaften(p_watermark_properties), l_neu);
    ordx_fehler.pruefen(l_json);
    bild_setzen(p_dest, l_neu, l_json);
    p_logging := logtext(l_json);
  END apply_watermark;

  PROCEDURE apply_watermark(p_image_blob           BLOB,
                            p_added_text           VARCHAR2,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image_blob IS NULL THEN
      ordx_fehler.aufruf('apply_watermark: BLOB ist NULL');
    END IF;
    l_json := ordx_format.wasserzeichen(p_image_blob, NULL, p_added_text,
                                        ordx_format.eigenschaften(p_watermark_properties), l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
    p_logging := logtext(l_json);
  END apply_watermark;

  PROCEDURE apply_watermark(p_image_blob           BLOB,
                            p_added_image          BLOB,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image_blob IS NULL OR p_added_image IS NULL THEN
      ordx_fehler.aufruf('apply_watermark: BLOB ist NULL');
    END IF;
    l_json := ordx_format.wasserzeichen_bild(p_image_blob, NULL, p_added_image,
                                             ordx_format.eigenschaften(p_watermark_properties), l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
    p_logging := logtext(l_json);
  END apply_watermark;

  PROCEDURE apply_watermark(p_image_bfile          BFILE,
                            p_added_text           VARCHAR2,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image_bfile IS NULL THEN
      ordx_fehler.aufruf('apply_watermark: BFILE ist NULL');
    END IF;
    l_json := ordx_format.wasserzeichen(p_image_bfile, NULL, p_added_text,
                                        ordx_format.eigenschaften(p_watermark_properties), l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
    p_logging := logtext(l_json);
  END apply_watermark;

  PROCEDURE apply_watermark(p_image_bfile          BFILE,
                            p_added_image          BFILE,
                            p_dest                 IN OUT NOCOPY BLOB,
                            p_logging              OUT VARCHAR2,
                            p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL) IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image_bfile IS NULL OR p_added_image IS NULL THEN
      ordx_fehler.aufruf('apply_watermark: BFILE ist NULL');
    END IF;
    l_json := ordx_format.wasserzeichen_bild(p_image_bfile, NULL, p_added_image,
                                             ordx_format.eigenschaften(p_watermark_properties), l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
    p_logging := logtext(l_json);
  END apply_watermark;

  -- ------------------------------------------------------- thumbnail (ab 5b)

  PROCEDURE thumbnail(p_image_blob IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_ort(p_image_blob, 'maxScale=80 80 nometadata', 'thumbnail');
  END thumbnail;

  PROCEDURE thumbnail(p_image_bfile BFILE, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_bfile, 'maxScale=80 80 nometadata', p_dest, 'thumbnail');
  END thumbnail;

  PROCEDURE thumbnail(p_image_blob BLOB, p_dest IN OUT NOCOPY BLOB) IS
  BEGIN
    rel_kopie(p_image_blob, 'maxScale=80 80 nometadata', p_dest, 'thumbnail');
  END thumbnail;

  -- ------------------------------------------------------- Metadaten (ab 7a)

  -- ordImageAttributes aus den Attributen des Objekts
  FUNCTION ordimage_aus(p_bild ORDSYS.ORDImage) RETURN VARCHAR2 IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T();
  BEGIN
    l_obj.put('hoehe', p_bild.height);
    l_obj.put('breite', p_bild.width);
    l_obj.put('bytes', p_bild.contentLength);
    l_obj.put('format', p_bild.fileFormat);
    l_obj.put('inhaltsformat', p_bild.contentFormat);
    l_obj.put('kompression', p_bild.compressionFormat);
    l_obj.put('mime', p_bild.mimeType);
    RETURN ordimage_xml(l_obj.to_string);
  END ordimage_aus;

  -- die Folge: ordImageAttributes (falls gewuenscht), dann die Dokumente aus p_xml.
  -- Jedes Dokument wird neu geparst: ein Knoten aus XMLTABLE ist kein eigenes
  -- Dokument, isSchemaValid liefert fuer ihn 0 (erster Lauf 7a).
  FUNCTION folge(p_json VARCHAR2, p_xml IN OUT NOCOPY CLOB, p_ordimage VARCHAR2) RETURN SYS.XMLSequenceType IS
    l_folge SYS.XMLSequenceType := SYS.XMLSequenceType();
    l_typ   VARCHAR2(20) := ordx_format.wert(p_json, 'metadatentyp');
  BEGIN
    IF p_ordimage IS NOT NULL AND l_typ IN ('ALL', 'ORDIMAGE') THEN
      l_folge.EXTEND;
      l_folge(l_folge.LAST) := XMLTYPE(p_ordimage);
    END IF;
    IF p_xml IS NOT NULL AND DBMS_LOB.GETLENGTH(p_xml) > 0 THEN
      FOR d IN (SELECT x.dok
                  FROM XMLTABLE('/metadaten/*' PASSING XMLTYPE(p_xml) COLUMNS dok XMLTYPE PATH '.') x) LOOP
        l_folge.EXTEND;
        l_folge(l_folge.LAST) := XMLTYPE(d.dok.getClobVal());
      END LOOP;
    END IF;
    IF p_xml IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_xml) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_xml);
    END IF;
    RETURN l_folge;
  END folge;

  FUNCTION get_metadata(p_bild ORDSYS.ORDImage, p_metadata_type VARCHAR2 DEFAULT 'ALL')
    RETURN SYS.XMLSequenceType IS
    l_xml  CLOB;
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'get_metadata');
    l_json := ordx_format.metadaten(p_bild.source, p_metadata_type, l_xml);
    ordx_fehler.pruefen(l_json);
    RETURN folge(l_json, l_xml, ordimage_aus(p_bild));
  END get_metadata;

  FUNCTION get_metadata(p_image_blob BLOB, p_metadata_type VARCHAR2 DEFAULT 'ALL')
    RETURN SYS.XMLSequenceType IS
    l_xml  CLOB;
    l_json VARCHAR2(32767);
    l_eig  VARCHAR2(32767);
  BEGIN
    IF p_image_blob IS NULL THEN
      ordx_fehler.aufruf('get_metadata: BLOB ist NULL');
    END IF;
    l_json := ordx_format.metadaten(p_image_blob, NULL, p_metadata_type, l_xml);
    ordx_fehler.pruefen(l_json);
    IF ordx_format.wert(l_json, 'metadatentyp') IN ('ALL', 'ORDIMAGE') THEN
      l_eig := rel_blob(p_image_blob, 'get_metadata');
      ordx_fehler.pruefen(l_eig);
      RETURN folge(l_json, l_xml, ordimage_xml(l_eig));
    END IF;
    RETURN folge(l_json, l_xml, NULL);
  END get_metadata;

  FUNCTION get_metadata(p_image_bfile BFILE, p_metadata_type VARCHAR2 DEFAULT 'ALL')
    RETURN SYS.XMLSequenceType IS
    l_xml  CLOB;
    l_json VARCHAR2(32767);
    l_eig  VARCHAR2(32767);
  BEGIN
    IF p_image_bfile IS NULL THEN
      ordx_fehler.aufruf('get_metadata: BFILE ist NULL');
    END IF;
    l_json := ordx_format.metadaten(p_image_bfile, NULL, p_metadata_type, l_xml);
    ordx_fehler.pruefen(l_json);
    IF ordx_format.wert(l_json, 'metadatentyp') IN ('ALL', 'ORDIMAGE') THEN
      l_eig := rel_bfile(p_image_bfile, 'get_metadata');
      ordx_fehler.pruefen(l_eig);
      RETURN folge(l_json, l_xml, ordimage_xml(l_eig));
    END IF;
    RETURN folge(l_json, l_xml, NULL);
  END get_metadata;

  -- prueft Typ und Dokument wie Oracle und gibt das Dokument als CLOB
  FUNCTION xmp_pruefen(p_xml_data SYS.XMLType, p_metadata_type VARCHAR2, p_methode VARCHAR2) RETURN CLOB IS
  BEGIN
    IF UPPER(TRIM(NVL(p_metadata_type, 'XMP'))) <> 'XMP' THEN
      ordx_fehler.aufruf(p_methode || ': schreiben laesst sich nur XMP (wie bei Oracle), nicht '
                         || p_metadata_type);
    END IF;
    IF p_xml_data IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': xmlData ist NULL');
    END IF;
    -- neu geparst: auch ein Knoten aus XMLTABLE oder extract gilt (eigenes Dokument)
    IF XMLTYPE(p_xml_data.getClobVal()).isSchemaValid('http://xmlns.oracle.com/ord/meta/xmp', 'xmpMetadata') <> 1 THEN
      ordx_fehler.aufruf(p_methode || ': xmlData ist kein gueltiges xmpMetadata nach dem Schema '
                         || 'http://xmlns.oracle.com/ord/meta/xmp');
    END IF;
    RETURN p_xml_data.getClobVal();
  END xmp_pruefen;

  PROCEDURE put_metadata(p_bild          IN OUT NOCOPY ORDSYS.ORDImage,
                         p_xml_data      SYS.XMLType,
                         p_metadata_type VARCHAR2 DEFAULT 'XMP',
                         p_encoding      VARCHAR2 DEFAULT 'UTF-8') IS
    l_xmp  CLOB;
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_bild, 'put_metadata');
    l_xmp := xmp_pruefen(p_xml_data, p_metadata_type, 'put_metadata');
    IF ordx_source.quellart(p_bild.source) <> 'LOCAL' THEN
      ordx_fehler.aufruf('put_metadata: das Bild ist nicht lokal (wie DATA_NOT_LOCAL)');
    END IF;
    l_json := ordx_format.xmp_schreiben(p_bild.source, l_xmp, p_encoding, l_neu);
    ordx_fehler.pruefen(l_json);
    inhalt_setzen(p_bild.source.localData, l_neu);
    uebernehmen(p_bild, l_json);
    ordx_source.set_update_time(p_bild.source);
  END put_metadata;

  PROCEDURE put_metadata(p_image_blob    BLOB,
                         p_dest          IN OUT NOCOPY BLOB,
                         p_xml_data      SYS.XMLType,
                         p_metadata_type VARCHAR2 DEFAULT 'XMP',
                         p_encoding      VARCHAR2 DEFAULT 'UTF-8') IS
    l_xmp  CLOB;
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image_blob IS NULL THEN
      ordx_fehler.aufruf('put_metadata: BLOB ist NULL');
    END IF;
    l_xmp := xmp_pruefen(p_xml_data, p_metadata_type, 'put_metadata');
    l_json := ordx_format.xmp_schreiben(p_image_blob, NULL, l_xmp, p_encoding, l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
  END put_metadata;

  PROCEDURE put_metadata(p_image_bfile   BFILE,
                         p_dest          IN OUT NOCOPY BLOB,
                         p_xml_data      SYS.XMLType,
                         p_metadata_type VARCHAR2 DEFAULT 'XMP',
                         p_encoding      VARCHAR2 DEFAULT 'UTF-8') IS
    l_xmp  CLOB;
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image_bfile IS NULL THEN
      ordx_fehler.aufruf('put_metadata: BFILE ist NULL');
    END IF;
    l_xmp := xmp_pruefen(p_xml_data, p_metadata_type, 'put_metadata');
    l_json := ordx_format.xmp_schreiben(p_image_bfile, NULL, l_xmp, p_encoding, l_neu);
    ordx_fehler.pruefen(l_json);
    ziel_setzen(p_dest, l_neu);
  END put_metadata;

END ordx_image;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
