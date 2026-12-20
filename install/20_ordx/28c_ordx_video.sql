-- ===========================================================================
-- ORD_DEMO - Stufe 3c / 28c: Paket ORDX_VIDEO
--
-- Ersatz fuer die Methoden von ORDSYS.ORDVideo, die auf 21c nur noch werfen
-- (Stufe 0c). Das Objekt bleibt ein ORDSYS.ORDVideo, die Logik steckt hier:
-- Methode m(ctx, ...) wird zu ordx_video.m(film, ...) - ohne ctx (nur fuer
-- Format-Plugins). Namen wie bei Oracle. import/importFrom/export folgen mit
-- Stufe 4; processVideoCommand und processSourceCommand gibt es in ORDX
-- nicht: ORA-20706. Neu: einzelbild (ein Einzelbild als JPEG oder BMP).
--
-- set_properties liest den Film (ORDX-Engine, tiefe=struktur, art=VIDEO) und
-- setzt format, mimeType, width, height, frameResolution, frameRate,
-- videoDuration, numberOfFrames, compressionType, numberOfColors und
-- bitRate; was sich nicht bestimmen laesst, wird NULL (wie bei Oracle). Mit
-- p_set_comments => TRUE kommt das Ergebnis als XML nach comments.
-- description setzt nur der Aufrufer.
--
-- Kennungen und Einheiten (doc/KONZEPT.md, Stufe 3c):
--   format             AVI, MOOV (QuickTime), MP4
--   compressionType    AVI: FourCC aus strf in Grossbuchstaben (MJPG, DIB ...),
--                      QuickTime/MP4: Kennung aus stsd (jpeg, raw , mp4v ...)
--   frameRate          Bilder je Sekunde, gerundet (genau: bildrate_genau im
--                      Ergebnis-JSON, z. B. 30000/1001)
--   videoDuration      ganze Sekunden, kaufmaennisch gerundet (genau: dauer_ms)
--   frameResolution    Punkte je Zoll, wenn die Datei sie nennt, sonst NULL
--   numberOfColors     Palettengroesse, sonst 2 hoch Farbtiefe (hoechstens 2^24)
--   bitRate            mittlere Datenrate aller Spuren in Bit je Sekunde
--
-- check_properties vergleicht wie Oracle format, width, height,
-- frameResolution, frameRate, videoDuration, numberOfFrames, compressionType,
-- numberOfColors und bitRate.
--
-- AUTHID CURRENT_USER wie ORDSYS: Dateien werden mit den Rechten des
-- Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 28c ORDX: Paket ORDX_VIDEO ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_video AUTHID CURRENT_USER AS

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Leerer lokaler Film wie ORDVideo.init(): localData = EMPTY_BLOB, sonst NULL
  FUNCTION init RETURN ORDSYS.ORDVideo;

  -- Film aus einer Quelle ausserhalb der Datenbank, wie init(srcType, srcLocation, srcName);
  -- p_set_properties TRUE: gleich die Eigenschaften lesen
  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDVideo;

  -- Film aus einem BLOB; p_name bleibt als srcName fuer die Endungspruefung
  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDVideo;

  -- --------------------------------------------------------- Eigenschaften

  -- Liest den Film und setzt die Attribute; wirft bei FEHLER (ORA-2070x).
  -- p_set_comments TRUE: das Ergebnis als XML nach comments
  PROCEDURE set_properties(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_set_comments BOOLEAN DEFAULT FALSE);

  -- Wie oben, wirft aber nicht: p_ergebnis = JSON der Analyse; bei Status
  -- FEHLER bleiben Attribute und comments unveraendert (fuer ORD_Studio)
  PROCEDURE set_properties(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_ergebnis OUT VARCHAR2);
  PROCEDURE set_properties(p_video        IN OUT NOCOPY ORDSYS.ORDVideo,
                           p_set_comments BOOLEAN,
                           p_ergebnis     OUT VARCHAR2);

  -- TRUE, wenn format, width, height, frameResolution, frameRate,
  -- videoDuration, numberOfFrames, compressionType, numberOfColors und bitRate
  -- zum Inhalt passen; wirft, wenn der Inhalt kein lesbarer Film ist
  FUNCTION check_properties(p_video ORDSYS.ORDVideo) RETURN BOOLEAN;

  -- Fuer SQL: 1 = passt, 0 = passt nicht, NULL = Inhalt nicht lesbar (wirft nie)
  FUNCTION check_properties_nr(p_video ORDSYS.ORDVideo) RETURN NUMBER;

  -- Volle Pruefung als JSON: alle Einzelbilder dekodieren, SHA-256 des
  -- Inhalts, pixel_sha256 des ersten Einzelbilds (verlustfreie Filme) und
  -- ton_sha256 der Tonspur; wirft nicht
  FUNCTION pruefen(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;

  -- Einzelbild p_nr (ab 1) als temporaerer BLOB: JPEG unveraendert, DIB und
  -- unkomprimierte QuickTime-Bilder als BMP. Wirft bei FEHLER (eine Nummer
  -- ausserhalb 1 .. numberOfFrames: ORA-20707). Den BLOB gibt der Aufrufer
  -- mit DBMS_LOB.FREETEMPORARY frei.
  FUNCTION einzelbild(p_video ORDSYS.ORDVideo, p_nr NUMBER) RETURN BLOB;
  -- Wie oben, wirft aber nicht: NULL bei FEHLER, p_ergebnis = JSON
  -- (format, mime, bytes, breite, hoehe, einzelbild, einzelbilder, befunde)
  FUNCTION einzelbild(p_video ORDSYS.ORDVideo, p_nr NUMBER, p_ergebnis OUT VARCHAR2) RETURN BLOB;

  -- Alle Attribute aus dem Inhalt als Text nach p_attributes (Reihenfolge wie
  -- bei Oracle): "width=640, height=360, format=AVI, frameResolution=,
  --  frameRate=12, videoDuration=8, numberOfFrames=96, compressionType=MJPG,
  --  numberOfColors=16777216, bitRate=1508610"
  PROCEDURE get_all_attributes(p_video ORDSYS.ORDVideo, p_attributes IN OUT NOCOPY CLOB);

  -- Ein Wert aus dem Inhalt: Oracle-Name (Width, Height, Format, MimeType,
  -- FrameResolution, FrameRate, VideoDuration, NumberOfFrames,
  -- CompressionType, NumberOfColors, BitRate) oder Schluessel des
  -- Ergebnis-JSON (bildrate_genau, dauer_ms, ton_abtastrate ...)
  FUNCTION get_attribute(p_video ORDSYS.ORDVideo, p_name VARCHAR2) RETURN VARCHAR2;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_description(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  FUNCTION get_format(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  PROCEDURE get_frame_size(p_video ORDSYS.ORDVideo, p_width OUT INTEGER, p_height OUT INTEGER);
  FUNCTION get_frame_resolution(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  FUNCTION get_frame_rate(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  FUNCTION get_video_duration(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  FUNCTION get_number_of_frames(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  FUNCTION get_compression_type(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  FUNCTION get_number_of_colors(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  FUNCTION get_bit_rate(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  FUNCTION get_mime_type(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  -- Laenge des Inhalts in der Quelle (Byte)
  FUNCTION get_content_length(p_video ORDSYS.ORDVideo) RETURN INTEGER;
  -- Kopiert den Inhalt nach p_dest_lob (NULL: temporaerer BLOB); dazu mimeType und format
  PROCEDURE get_content_in_lob(p_video     ORDSYS.ORDVideo,
                               p_dest_lob  IN OUT NOCOPY BLOB,
                               p_mime_type OUT VARCHAR2,
                               p_format    OUT VARCHAR2);
  FUNCTION get_content(p_video ORDSYS.ORDVideo) RETURN BLOB;
  -- BFILE einer FILE-Quelle (wirft ORA-20707 bei anderen Quellarten)
  FUNCTION get_bfile(p_video ORDSYS.ORDVideo) RETURN BFILE;
  -- srcType://srcLocation/srcName, wie getSource
  FUNCTION get_source(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  FUNCTION get_source_type(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  FUNCTION get_source_location(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  FUNCTION get_source_name(p_video ORDSYS.ORDVideo) RETURN VARCHAR2;
  FUNCTION get_update_time(p_video ORDSYS.ORDVideo) RETURN DATE;
  FUNCTION is_local(p_video ORDSYS.ORDVideo) RETURN BOOLEAN;

  -- --------------------------------------------------------- Setzmethoden
  -- Wie bei Oracle setzen alle updateTime; NULL als Wert ergibt ORA-20707
  -- (Oracle: NULL_INPUT_VALUE) - ausser bei description und set_known_attributes.

  PROCEDURE set_description(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_description VARCHAR2);
  PROCEDURE set_format(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_format VARCHAR2);
  PROCEDURE set_frame_size(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_width INTEGER, p_height INTEGER);
  PROCEDURE set_frame_resolution(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_frame_resolution INTEGER);
  PROCEDURE set_frame_rate(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_frame_rate INTEGER);
  PROCEDURE set_video_duration(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_video_duration INTEGER);
  PROCEDURE set_number_of_frames(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_number_of_frames INTEGER);
  PROCEDURE set_compression_type(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_compression_type VARCHAR2);
  PROCEDURE set_number_of_colors(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_number_of_colors INTEGER);
  PROCEDURE set_bit_rate(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_bit_rate INTEGER);
  PROCEDURE set_known_attributes(p_video            IN OUT NOCOPY ORDSYS.ORDVideo,
                                 p_format           VARCHAR2,
                                 p_width            INTEGER,
                                 p_height           INTEGER,
                                 p_frame_resolution INTEGER,
                                 p_frame_rate       INTEGER,
                                 p_video_duration   INTEGER,
                                 p_number_of_frames INTEGER,
                                 p_compression_type VARCHAR2,
                                 p_number_of_colors INTEGER,
                                 p_bit_rate         INTEGER);
  PROCEDURE set_mime_type(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_mime VARCHAR2);
  -- Quelle ausserhalb der Datenbank setzen; wie setSource mit clearLocal und setUpdateTime
  PROCEDURE set_source(p_video        IN OUT NOCOPY ORDSYS.ORDVideo,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2);
  PROCEDURE set_local(p_video IN OUT NOCOPY ORDSYS.ORDVideo);
  PROCEDURE clear_local(p_video IN OUT NOCOPY ORDSYS.ORDVideo);
  PROCEDURE set_update_time(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_zeit DATE DEFAULT SYSDATE);
  -- Inhalt in localData leeren (EMPTY_BLOB) und updateTime setzen
  PROCEDURE delete_content(p_video IN OUT NOCOPY ORDSYS.ORDVideo);

  -- ------------------------------------------------------------ comments
  -- Wie bei Oracle (dort seit 9.0.1 abgekuendigt); Regeln fuer den CLOB in ORDX_KOMMENTAR

  PROCEDURE append_to_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo,
                               p_amount BINARY_INTEGER, p_buffer VARCHAR2);
  PROCEDURE write_to_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_offset INTEGER,
                              p_amount BINARY_INTEGER, p_buffer VARCHAR2);
  FUNCTION read_from_comments(p_video ORDSYS.ORDVideo, p_offset INTEGER,
                              p_amount BINARY_INTEGER DEFAULT 32767) RETURN VARCHAR2;
  FUNCTION locate_in_comments(p_video ORDSYS.ORDVideo, p_pattern VARCHAR2,
                              p_offset INTEGER DEFAULT 1, p_occurrence INTEGER DEFAULT 1) RETURN INTEGER;
  PROCEDURE trim_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_newlen INTEGER);
  PROCEDURE erase_from_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo,
                                p_amount IN OUT NOCOPY INTEGER, p_offset INTEGER DEFAULT 1);
  PROCEDURE delete_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo);
  PROCEDURE load_comments_from_file(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_fileobj BFILE,
                                    p_amount INTEGER, p_from_loc INTEGER DEFAULT 1,
                                    p_to_loc INTEGER DEFAULT 1);
  PROCEDURE copy_comments_out(p_video ORDSYS.ORDVideo, p_dest IN OUT NOCOPY CLOB, p_amount INTEGER,
                              p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1);
  FUNCTION compare_comments(p_video ORDSYS.ORDVideo, p_compare_with_lob CLOB,
                            p_amount INTEGER DEFAULT 4294967295,
                            p_starting_pos_in_comment INTEGER DEFAULT 1,
                            p_starting_pos_in_compare INTEGER DEFAULT 1) RETURN INTEGER;
  FUNCTION get_comment_length(p_video ORDSYS.ORDVideo) RETURN INTEGER;

  -- ------------------------------------------------------ nicht in ORDX

  -- Format-Plugins gibt es nicht: wirft immer ORA-20706
  FUNCTION process_video_command(p_video     IN OUT NOCOPY ORDSYS.ORDVideo,
                                 p_cmd       VARCHAR2,
                                 p_arguments VARCHAR2,
                                 p_result    OUT RAW) RETURN RAW;
  FUNCTION process_source_command(p_video     IN OUT NOCOPY ORDSYS.ORDVideo,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW;

END ordx_video;
/

CREATE OR REPLACE PACKAGE BODY ordx_video AS

  c_struktur CONSTANT VARCHAR2(40) := 'art=VIDEO';
  c_voll     CONSTANT VARCHAR2(60) := 'tiefe=voll; pruefsumme=ja; art=VIDEO';

  PROCEDURE pflicht(p_video ORDSYS.ORDVideo, p_methode VARCHAR2) IS
  BEGIN
    IF p_video IS NULL OR p_video.source IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Film oder Quelle ist NULL');
    END IF;
  END pflicht;

  PROCEDURE nicht_null(p_wert VARCHAR2, p_methode VARCHAR2) IS
  BEGIN
    IF p_wert IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Wert ist NULL');
    END IF;
  END nicht_null;

  PROCEDURE frei(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  -- Attribute aus einem Ergebnis-JSON uebernehmen (fehlende Werte werden NULL)
  PROCEDURE uebernehmen(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_json VARCHAR2) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    p_video.format          := l_obj.get_string('format');
    p_video.mimeType        := l_obj.get_string('mime');
    p_video.width           := l_obj.get_number('breite');
    p_video.height          := l_obj.get_number('hoehe');
    p_video.frameResolution := l_obj.get_number('aufloesung');
    p_video.frameRate       := l_obj.get_number('bildrate');
    p_video.videoDuration   := l_obj.get_number('dauer_s');
    p_video.numberOfFrames  := l_obj.get_number('einzelbilder');
    p_video.compressionType := l_obj.get_string('kompression');
    p_video.numberOfColors  := l_obj.get_number('farben');
    p_video.bitRate         := l_obj.get_number('bitrate');
  END uebernehmen;

  -- Kern von set_properties
  PROCEDURE lesen(p_video        IN OUT NOCOPY ORDSYS.ORDVideo,
                  p_set_comments BOOLEAN,
                  p_ergebnis     OUT VARCHAR2) IS
    l_xml CLOB;
  BEGIN
    IF NVL(p_set_comments, FALSE) THEN
      p_ergebnis := ordx_format.analysieren(p_video.source, c_struktur, l_xml);
    ELSE
      p_ergebnis := ordx_format.analysieren(p_video.source, c_struktur);
    END IF;
    IF ordx_fehler.status(p_ergebnis) <> 'FEHLER' THEN
      uebernehmen(p_video, p_ergebnis);
      IF NVL(p_set_comments, FALSE) THEN
        ordx_kommentar.xml_uebernehmen(p_video.comments, l_xml);
      END IF;
    END IF;
    frei(l_xml);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_xml);
      RAISE;
  END lesen;

  -- Analyse fuer get_all_attributes, get_attribute und check_properties; wirft bei FEHLER
  FUNCTION analyse(p_video ORDSYS.ORDVideo, p_methode VARCHAR2) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_video, p_methode);
    l_json := ordx_format.analysieren(p_video.source, c_struktur);
    ordx_fehler.pruefen(l_json);
    RETURN l_json;
  END analyse;

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Attributwert-Konstruktor: description, source, format, mimeType, comments,
  -- width, height, frameResolution, frameRate, videoDuration, numberOfFrames,
  -- compressionType, numberOfColors, bitRate
  FUNCTION neu(p_quelle ORDSYS.ORDSource) RETURN ORDSYS.ORDVideo IS
  BEGIN
    RETURN ORDSYS.ORDVideo(NULL, p_quelle, NULL, NULL, NULL, NULL, NULL,
                           NULL, NULL, NULL, NULL, NULL, NULL, NULL);
  END neu;

  FUNCTION init RETURN ORDSYS.ORDVideo IS
  BEGIN
    RETURN neu(ordx_source.init);
  END init;

  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDVideo IS
    l_video ORDSYS.ORDVideo := neu(ordx_source.init(p_src_type, p_src_location, p_src_name));
  BEGIN
    IF p_set_properties THEN
      set_properties(l_video);
    END IF;
    RETURN l_video;
  END init;

  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDVideo IS
    l_video ORDSYS.ORDVideo := neu(ordx_source.aus_blob(p_inhalt, p_name));
  BEGIN
    IF p_set_properties THEN
      set_properties(l_video);
    END IF;
    RETURN l_video;
  END aus_blob;

  -- --------------------------------------------------------- Eigenschaften

  PROCEDURE set_properties(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_set_comments BOOLEAN DEFAULT FALSE) IS
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_video, 'set_properties');
    lesen(p_video, p_set_comments, l_json);
    ordx_fehler.pruefen(l_json);
  END set_properties;

  PROCEDURE set_properties(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_ergebnis OUT VARCHAR2) IS
  BEGIN
    set_properties(p_video, FALSE, p_ergebnis);
  END set_properties;

  PROCEDURE set_properties(p_video        IN OUT NOCOPY ORDSYS.ORDVideo,
                           p_set_comments BOOLEAN,
                           p_ergebnis     OUT VARCHAR2) IS
  BEGIN
    IF p_video IS NULL OR p_video.source IS NULL THEN
      p_ergebnis := ordx_engine.fehler_json('set_properties: Film oder Quelle ist NULL');
      RETURN;
    END IF;
    lesen(p_video, p_set_comments, p_ergebnis);
  END set_properties;

  FUNCTION check_properties(p_video ORDSYS.ORDVideo) RETURN BOOLEAN IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(analyse(p_video, 'check_properties'));

    FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      RETURN CASE WHEN a = b OR (a IS NULL AND b IS NULL) THEN TRUE ELSE FALSE END;
    END gleich;

    FUNCTION gleich_n(a NUMBER, b NUMBER) RETURN BOOLEAN IS
    BEGIN
      RETURN CASE WHEN a = b OR (a IS NULL AND b IS NULL) THEN TRUE ELSE FALSE END;
    END gleich_n;
  BEGIN
    RETURN gleich(p_video.format, l_obj.get_string('format'))
       AND gleich_n(p_video.width, l_obj.get_number('breite'))
       AND gleich_n(p_video.height, l_obj.get_number('hoehe'))
       AND gleich_n(p_video.frameResolution, l_obj.get_number('aufloesung'))
       AND gleich_n(p_video.frameRate, l_obj.get_number('bildrate'))
       AND gleich_n(p_video.videoDuration, l_obj.get_number('dauer_s'))
       AND gleich_n(p_video.numberOfFrames, l_obj.get_number('einzelbilder'))
       AND gleich(p_video.compressionType, l_obj.get_string('kompression'))
       AND gleich_n(p_video.numberOfColors, l_obj.get_number('farben'))
       AND gleich_n(p_video.bitRate, l_obj.get_number('bitrate'));
  END check_properties;

  FUNCTION check_properties_nr(p_video ORDSYS.ORDVideo) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN check_properties(p_video) THEN 1 ELSE 0 END;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END check_properties_nr;

  FUNCTION pruefen(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    IF p_video IS NULL OR p_video.source IS NULL THEN
      RETURN ordx_engine.fehler_json('pruefen: Film oder Quelle ist NULL');
    END IF;
    RETURN ordx_format.analysieren(p_video.source, c_voll);
  END pruefen;

  FUNCTION einzelbild(p_video ORDSYS.ORDVideo, p_nr NUMBER, p_ergebnis OUT VARCHAR2) RETURN BLOB IS
    l_bild BLOB;
  BEGIN
    IF p_video IS NULL OR p_video.source IS NULL THEN
      p_ergebnis := ordx_engine.fehler_json('einzelbild: Film oder Quelle ist NULL');
      RETURN NULL;
    END IF;
    p_ergebnis := ordx_format.einzelbild(p_video.source, p_nr, l_bild);
    RETURN l_bild;
  END einzelbild;

  FUNCTION einzelbild(p_video ORDSYS.ORDVideo, p_nr NUMBER) RETURN BLOB IS
    l_json VARCHAR2(32767);
    l_bild BLOB;
  BEGIN
    pflicht(p_video, 'einzelbild');
    l_bild := einzelbild(p_video, p_nr, l_json);
    ordx_fehler.pruefen(l_json);
    RETURN l_bild;
  END einzelbild;

  PROCEDURE get_all_attributes(p_video ORDSYS.ORDVideo, p_attributes IN OUT NOCOPY CLOB) IS
    l_json VARCHAR2(32767) := analyse(p_video, 'get_all_attributes');
  BEGIN
    ordx_kommentar.text_setzen(p_attributes,
         'width='             || ordx_format.wert(l_json, 'breite')
      || ', height='          || ordx_format.wert(l_json, 'hoehe')
      || ', format='          || ordx_format.wert(l_json, 'format')
      || ', frameResolution=' || ordx_format.wert(l_json, 'aufloesung')
      || ', frameRate='       || ordx_format.wert(l_json, 'bildrate')
      || ', videoDuration='   || ordx_format.wert(l_json, 'dauer_s')
      || ', numberOfFrames='  || ordx_format.wert(l_json, 'einzelbilder')
      || ', compressionType=' || ordx_format.wert(l_json, 'kompression')
      || ', numberOfColors='  || ordx_format.wert(l_json, 'farben')
      || ', bitRate='         || ordx_format.wert(l_json, 'bitrate'));
  END get_all_attributes;

  FUNCTION get_attribute(p_video ORDSYS.ORDVideo, p_name VARCHAR2) RETURN VARCHAR2 IS
    l_json       VARCHAR2(32767) := analyse(p_video, 'get_attribute');
    l_schluessel VARCHAR2(100);
  BEGIN
    l_schluessel := CASE UPPER(TRIM(p_name))
                      WHEN 'WIDTH'           THEN 'breite'
                      WHEN 'HEIGHT'          THEN 'hoehe'
                      WHEN 'FORMAT'          THEN 'format'
                      WHEN 'FILEFORMAT'      THEN 'format'
                      WHEN 'MIMETYPE'        THEN 'mime'
                      WHEN 'FRAMERESOLUTION' THEN 'aufloesung'
                      WHEN 'FRAMERATE'       THEN 'bildrate'
                      WHEN 'VIDEODURATION'   THEN 'dauer_s'
                      WHEN 'NUMBEROFFRAMES'  THEN 'einzelbilder'
                      WHEN 'COMPRESSIONTYPE' THEN 'kompression'
                      WHEN 'NUMBEROFCOLORS'  THEN 'farben'
                      WHEN 'BITRATE'         THEN 'bitrate'
                      ELSE LOWER(TRIM(p_name))
                    END;
    RETURN ordx_format.wert(l_json, l_schluessel);
  END get_attribute;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_description(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_video.description;
  END get_description;

  FUNCTION get_format(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_video.format;
  END get_format;

  PROCEDURE get_frame_size(p_video ORDSYS.ORDVideo, p_width OUT INTEGER, p_height OUT INTEGER) IS
  BEGIN
    p_width  := p_video.width;
    p_height := p_video.height;
  END get_frame_size;

  FUNCTION get_frame_resolution(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN p_video.frameResolution;
  END get_frame_resolution;

  FUNCTION get_frame_rate(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN p_video.frameRate;
  END get_frame_rate;

  FUNCTION get_video_duration(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN p_video.videoDuration;
  END get_video_duration;

  FUNCTION get_number_of_frames(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN p_video.numberOfFrames;
  END get_number_of_frames;

  FUNCTION get_compression_type(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_video.compressionType;
  END get_compression_type;

  FUNCTION get_number_of_colors(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN p_video.numberOfColors;
  END get_number_of_colors;

  FUNCTION get_bit_rate(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN p_video.bitRate;
  END get_bit_rate;

  FUNCTION get_mime_type(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_video.mimeType;
  END get_mime_type;

  FUNCTION get_content_length(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    pflicht(p_video, 'get_content_length');
    RETURN ordx_source.get_content_length(p_video.source);
  END get_content_length;

  PROCEDURE get_content_in_lob(p_video     ORDSYS.ORDVideo,
                               p_dest_lob  IN OUT NOCOPY BLOB,
                               p_mime_type OUT VARCHAR2,
                               p_format    OUT VARCHAR2) IS
  BEGIN
    pflicht(p_video, 'get_content_in_lob');
    ordx_source.get_content_in_lob(p_video.source, p_dest_lob);
    p_mime_type := p_video.mimeType;
    p_format    := p_video.format;
  END get_content_in_lob;

  FUNCTION get_content(p_video ORDSYS.ORDVideo) RETURN BLOB IS
  BEGIN
    RETURN ordx_source.get_local_content(p_video.source);
  END get_content;

  FUNCTION get_bfile(p_video ORDSYS.ORDVideo) RETURN BFILE IS
  BEGIN
    pflicht(p_video, 'get_bfile');
    RETURN ordx_source.get_bfile(p_video.source);
  END get_bfile;

  FUNCTION get_source(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_information(p_video.source);
  END get_source;

  FUNCTION get_source_type(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_type(p_video.source);
  END get_source_type;

  FUNCTION get_source_location(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_location(p_video.source);
  END get_source_location;

  FUNCTION get_source_name(p_video ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_name(p_video.source);
  END get_source_name;

  FUNCTION get_update_time(p_video ORDSYS.ORDVideo) RETURN DATE IS
  BEGIN
    RETURN ordx_source.get_update_time(p_video.source);
  END get_update_time;

  FUNCTION is_local(p_video ORDSYS.ORDVideo) RETURN BOOLEAN IS
  BEGIN
    RETURN ordx_source.is_local(p_video.source);
  END is_local;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_description(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_description VARCHAR2) IS
  BEGIN
    pflicht(p_video, 'set_description');
    p_video.description := p_description;
    ordx_source.set_update_time(p_video.source);
  END set_description;

  PROCEDURE set_format(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_format VARCHAR2) IS
  BEGIN
    pflicht(p_video, 'set_format');
    nicht_null(p_format, 'set_format');
    p_video.format := p_format;
    ordx_source.set_update_time(p_video.source);
  END set_format;

  PROCEDURE set_frame_size(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_width INTEGER, p_height INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_frame_size');
    nicht_null(p_width, 'set_frame_size');
    nicht_null(p_height, 'set_frame_size');
    p_video.width  := p_width;
    p_video.height := p_height;
    ordx_source.set_update_time(p_video.source);
  END set_frame_size;

  PROCEDURE set_frame_resolution(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_frame_resolution INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_frame_resolution');
    nicht_null(p_frame_resolution, 'set_frame_resolution');
    p_video.frameResolution := p_frame_resolution;
    ordx_source.set_update_time(p_video.source);
  END set_frame_resolution;

  PROCEDURE set_frame_rate(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_frame_rate INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_frame_rate');
    nicht_null(p_frame_rate, 'set_frame_rate');
    p_video.frameRate := p_frame_rate;
    ordx_source.set_update_time(p_video.source);
  END set_frame_rate;

  PROCEDURE set_video_duration(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_video_duration INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_video_duration');
    nicht_null(p_video_duration, 'set_video_duration');
    p_video.videoDuration := p_video_duration;
    ordx_source.set_update_time(p_video.source);
  END set_video_duration;

  PROCEDURE set_number_of_frames(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_number_of_frames INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_number_of_frames');
    nicht_null(p_number_of_frames, 'set_number_of_frames');
    p_video.numberOfFrames := p_number_of_frames;
    ordx_source.set_update_time(p_video.source);
  END set_number_of_frames;

  PROCEDURE set_compression_type(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_compression_type VARCHAR2) IS
  BEGIN
    pflicht(p_video, 'set_compression_type');
    nicht_null(p_compression_type, 'set_compression_type');
    p_video.compressionType := p_compression_type;
    ordx_source.set_update_time(p_video.source);
  END set_compression_type;

  PROCEDURE set_number_of_colors(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_number_of_colors INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_number_of_colors');
    nicht_null(p_number_of_colors, 'set_number_of_colors');
    p_video.numberOfColors := p_number_of_colors;
    ordx_source.set_update_time(p_video.source);
  END set_number_of_colors;

  PROCEDURE set_bit_rate(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_bit_rate INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_bit_rate');
    nicht_null(p_bit_rate, 'set_bit_rate');
    p_video.bitRate := p_bit_rate;
    ordx_source.set_update_time(p_video.source);
  END set_bit_rate;

  PROCEDURE set_known_attributes(p_video            IN OUT NOCOPY ORDSYS.ORDVideo,
                                 p_format           VARCHAR2,
                                 p_width            INTEGER,
                                 p_height           INTEGER,
                                 p_frame_resolution INTEGER,
                                 p_frame_rate       INTEGER,
                                 p_video_duration   INTEGER,
                                 p_number_of_frames INTEGER,
                                 p_compression_type VARCHAR2,
                                 p_number_of_colors INTEGER,
                                 p_bit_rate         INTEGER) IS
  BEGIN
    pflicht(p_video, 'set_known_attributes');
    p_video.format          := p_format;
    p_video.width           := p_width;
    p_video.height          := p_height;
    p_video.frameResolution := p_frame_resolution;
    p_video.frameRate       := p_frame_rate;
    p_video.videoDuration   := p_video_duration;
    p_video.numberOfFrames  := p_number_of_frames;
    p_video.compressionType := p_compression_type;
    p_video.numberOfColors  := p_number_of_colors;
    p_video.bitRate         := p_bit_rate;
    ordx_source.set_update_time(p_video.source);
  END set_known_attributes;

  PROCEDURE set_mime_type(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_mime VARCHAR2) IS
  BEGIN
    pflicht(p_video, 'set_mime_type');
    p_video.mimeType := p_mime;
  END set_mime_type;

  PROCEDURE set_source(p_video        IN OUT NOCOPY ORDSYS.ORDVideo,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2) IS
  BEGIN
    pflicht(p_video, 'set_source');
    ordx_source.set_source_information(p_video.source, p_src_type, p_src_location, p_src_name);
    ordx_source.clear_local(p_video.source);
    ordx_source.set_update_time(p_video.source);
  END set_source;

  PROCEDURE set_local(p_video IN OUT NOCOPY ORDSYS.ORDVideo) IS
  BEGIN
    pflicht(p_video, 'set_local');
    ordx_source.set_local(p_video.source);
  END set_local;

  PROCEDURE clear_local(p_video IN OUT NOCOPY ORDSYS.ORDVideo) IS
  BEGIN
    pflicht(p_video, 'clear_local');
    ordx_source.clear_local(p_video.source);
  END clear_local;

  PROCEDURE set_update_time(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_zeit DATE DEFAULT SYSDATE) IS
  BEGIN
    pflicht(p_video, 'set_update_time');
    ordx_source.set_update_time(p_video.source, p_zeit);
  END set_update_time;

  PROCEDURE delete_content(p_video IN OUT NOCOPY ORDSYS.ORDVideo) IS
  BEGIN
    pflicht(p_video, 'delete_content');
    p_video.source.localData := EMPTY_BLOB();
    ordx_source.set_update_time(p_video.source);
  END delete_content;

  -- ------------------------------------------------------------ comments

  PROCEDURE append_to_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo,
                               p_amount BINARY_INTEGER, p_buffer VARCHAR2) IS
  BEGIN
    ordx_kommentar.append_to_comments(p_video.comments, p_amount, p_buffer);
  END append_to_comments;

  PROCEDURE write_to_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_offset INTEGER,
                              p_amount BINARY_INTEGER, p_buffer VARCHAR2) IS
  BEGIN
    ordx_kommentar.write_to_comments(p_video.comments, p_offset, p_amount, p_buffer);
  END write_to_comments;

  FUNCTION read_from_comments(p_video ORDSYS.ORDVideo, p_offset INTEGER,
                              p_amount BINARY_INTEGER DEFAULT 32767) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_kommentar.read_from_comments(p_video.comments, p_offset, p_amount);
  END read_from_comments;

  FUNCTION locate_in_comments(p_video ORDSYS.ORDVideo, p_pattern VARCHAR2,
                              p_offset INTEGER DEFAULT 1, p_occurrence INTEGER DEFAULT 1) RETURN INTEGER IS
  BEGIN
    RETURN ordx_kommentar.locate_in_comments(p_video.comments, p_pattern, p_offset, p_occurrence);
  END locate_in_comments;

  PROCEDURE trim_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_newlen INTEGER) IS
  BEGIN
    ordx_kommentar.trim_comments(p_video.comments, p_newlen);
  END trim_comments;

  PROCEDURE erase_from_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo,
                                p_amount IN OUT NOCOPY INTEGER, p_offset INTEGER DEFAULT 1) IS
  BEGIN
    ordx_kommentar.erase_from_comments(p_video.comments, p_amount, p_offset);
  END erase_from_comments;

  PROCEDURE delete_comments(p_video IN OUT NOCOPY ORDSYS.ORDVideo) IS
  BEGIN
    ordx_kommentar.delete_comments(p_video.comments);
  END delete_comments;

  PROCEDURE load_comments_from_file(p_video IN OUT NOCOPY ORDSYS.ORDVideo, p_fileobj BFILE,
                                    p_amount INTEGER, p_from_loc INTEGER DEFAULT 1,
                                    p_to_loc INTEGER DEFAULT 1) IS
  BEGIN
    ordx_kommentar.load_comments_from_file(p_video.comments, p_fileobj, p_amount, p_from_loc, p_to_loc);
  END load_comments_from_file;

  PROCEDURE copy_comments_out(p_video ORDSYS.ORDVideo, p_dest IN OUT NOCOPY CLOB, p_amount INTEGER,
                              p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1) IS
  BEGIN
    ordx_kommentar.copy_comments_out(p_video.comments, p_dest, p_amount, p_from_loc, p_to_loc);
  END copy_comments_out;

  FUNCTION compare_comments(p_video ORDSYS.ORDVideo, p_compare_with_lob CLOB,
                            p_amount INTEGER DEFAULT 4294967295,
                            p_starting_pos_in_comment INTEGER DEFAULT 1,
                            p_starting_pos_in_compare INTEGER DEFAULT 1) RETURN INTEGER IS
  BEGIN
    RETURN ordx_kommentar.compare_comments(p_video.comments, p_compare_with_lob, p_amount,
                                           p_starting_pos_in_comment, p_starting_pos_in_compare);
  END compare_comments;

  FUNCTION get_comment_length(p_video ORDSYS.ORDVideo) RETURN INTEGER IS
  BEGIN
    RETURN ordx_kommentar.get_comment_length(p_video.comments);
  END get_comment_length;


  -- ------------------------------------------------------ nicht in ORDX

  FUNCTION process_video_command(p_video     IN OUT NOCOPY ORDSYS.ORDVideo,
                                 p_cmd       VARCHAR2,
                                 p_arguments VARCHAR2,
                                 p_result    OUT RAW) RETURN RAW IS
  BEGIN
    RAISE_APPLICATION_ERROR(ordx_fehler.c_nicht_unterstuetzt,
      'ORDX: process_video_command gibt es nicht - ORDX hat keine Format-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_video_command;

  FUNCTION process_source_command(p_video     IN OUT NOCOPY ORDSYS.ORDVideo,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW IS
  BEGIN
    RAISE_APPLICATION_ERROR(ordx_fehler.c_nicht_unterstuetzt,
      'ORDX: process_source_command gibt es nicht - ORDX hat keine Quellen-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_source_command;

END ordx_video;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
