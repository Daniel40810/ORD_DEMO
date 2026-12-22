-- ===========================================================================
-- ORD_DEMO - Stufe 3c / 28b: Paket ORDX_AUDIO (Stand 4a)
--
-- Ersatz fuer die Methoden von ORDSYS.ORDAudio, die auf 21c nur noch werfen
-- (Stufe 0c). Das Objekt bleibt ein ORDSYS.ORDAudio, die Logik steckt hier:
-- Methode m(ctx, ...) wird zu ordx_audio.m(ton, ...) - ohne den Parameter
-- ctx, der bei Oracle nur fuer Format-Plugins da war. Namen wie bei Oracle
-- (setProperties -> set_properties). Ab 4a: import, importFrom, export, die
-- *Source-Methoden und die relationale Schnittstelle (statische Methoden und
-- Paket ORD_AUDIO). processAudioCommand und processSourceCommand (Format-Plugins)
-- gibt es in ORDX nicht: ORA-20706.
--
-- set_properties liest den Ton (ORDX-Engine, tiefe=struktur, art=AUDIO) und
-- setzt format, mimeType, encoding, numberOfChannels, samplingRate,
-- sampleSize, compressionType und audioDuration; was sich nicht bestimmen
-- laesst, wird NULL (wie bei Oracle). Mit p_set_comments => TRUE kommt das
-- Ergebnis als XML nach comments (Namensraum urn:ordx:medium:1, mit den
-- Textfeldern der Datei im Wortlaut). description setzt nur der Aufrufer.
--
-- Kennungen (doc/KONZEPT.md, Stufe 3c):
--   format             WAVE, AIFF, AIFC, AUFF, MP4
--   encoding und       wie Oracle: WAV MS_PCM, MULAW, ALAW, IEEE_FLOAT,
--   compressionType    DVI_ADPCM ...; AIFF TWOS; AIFC die Kennung in Gross-
--                      buchstaben (NONE, SOWT, FL32, ULAW ...); AU LINEAR,
--                      MULAW, ALAW, FLOAT ...
--   sampleSize         Bit je Abtastwert
--   audioDuration      ganze Sekunden, kaufmaennisch gerundet (genau: dauer_ms
--                      im Ergebnis-JSON)
--
-- check_properties vergleicht wie Oracle format, encoding, numberOfChannels,
-- samplingRate und sampleSize (nicht mimeType). get_attribute liefert - anders
-- als Oracle, wo es nur fuer Plugin-Formate ging - jeden Wert des Ergebnisses
-- (Oracle-Name wie SamplingRate oder Schluessel wie dauer_ms).
--
-- AUTHID CURRENT_USER wie ORDSYS: Dateien werden mit den Rechten des
-- Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 28b ORDX: Paket ORDX_AUDIO ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_audio AUTHID CURRENT_USER AS

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Leerer lokaler Ton wie ORDAudio.init(): localData = EMPTY_BLOB, sonst NULL
  FUNCTION init RETURN ORDSYS.ORDAudio;

  -- Ton aus einer Quelle ausserhalb der Datenbank, wie init(srcType, srcLocation, srcName);
  -- p_set_properties TRUE: gleich die Eigenschaften lesen
  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDAudio;

  -- Ton aus einem BLOB; p_name bleibt als srcName fuer die Endungspruefung
  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDAudio;

  -- --------------------------------------------------------- Eigenschaften

  -- Liest den Ton und setzt die Attribute; wirft bei FEHLER (ORA-2070x).
  -- p_set_comments TRUE: das Ergebnis als XML nach comments
  PROCEDURE set_properties(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_set_comments BOOLEAN DEFAULT FALSE);

  -- Wie oben, wirft aber nicht: p_ergebnis = JSON der Analyse; bei Status
  -- FEHLER bleiben Attribute und comments unveraendert (fuer ORD_Studio)
  PROCEDURE set_properties(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_ergebnis OUT VARCHAR2);
  PROCEDURE set_properties(p_audio        IN OUT NOCOPY ORDSYS.ORDAudio,
                           p_set_comments BOOLEAN,
                           p_ergebnis     OUT VARCHAR2);

  -- TRUE, wenn format, encoding, numberOfChannels, samplingRate und sampleSize
  -- zum Inhalt passen; wirft, wenn der Inhalt kein lesbarer Ton ist
  FUNCTION check_properties(p_audio ORDSYS.ORDAudio) RETURN BOOLEAN;

  -- Fuer SQL: 1 = passt, 0 = passt nicht, NULL = Inhalt nicht lesbar (wirft nie)
  FUNCTION check_properties_nr(p_audio ORDSYS.ORDAudio) RETURN NUMBER;

  -- Volle Pruefung als JSON: alle Abtastwerte dekodieren, SHA-256 des Inhalts
  -- und ton_sha256 (Abtastwerte als 16 Bit, wie im Manifest); wirft nicht
  FUNCTION pruefen(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;

  -- Alle Attribute aus dem Inhalt als Text nach p_attributes:
  -- "fileFormat=WAVE, mimeType=audio/x-wav, encoding=MS_PCM, numberOfChannels=2,
  --  samplingRate=44100, sampleSize=16, compressionType=MS_PCM, audioDuration=20"
  PROCEDURE get_all_attributes(p_audio ORDSYS.ORDAudio, p_attributes IN OUT NOCOPY CLOB);

  -- Ein Wert aus dem Inhalt: Oracle-Name (FileFormat, MimeType, Encoding,
  -- NumberOfChannels, SamplingRate, SampleSize, CompressionType, AudioDuration;
  -- Gross-/Kleinschreibung egal) oder Schluessel des Ergebnis-JSON (dauer_ms,
  -- einzelwerte, metadaten ...); NULL, wenn es ihn nicht gibt
  FUNCTION get_attribute(p_audio ORDSYS.ORDAudio, p_name VARCHAR2) RETURN VARCHAR2;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_description(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_format(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_encoding(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_number_of_channels(p_audio ORDSYS.ORDAudio) RETURN INTEGER;
  FUNCTION get_sampling_rate(p_audio ORDSYS.ORDAudio) RETURN INTEGER;
  FUNCTION get_sample_size(p_audio ORDSYS.ORDAudio) RETURN INTEGER;
  FUNCTION get_compression_type(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_audio_duration(p_audio ORDSYS.ORDAudio) RETURN INTEGER;
  FUNCTION get_mime_type(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  -- Laenge des Inhalts in der Quelle (Byte)
  FUNCTION get_content_length(p_audio ORDSYS.ORDAudio) RETURN INTEGER;
  -- Kopiert den Inhalt nach p_dest_lob (NULL: temporaerer BLOB); dazu mimeType und format
  PROCEDURE get_content_in_lob(p_audio     ORDSYS.ORDAudio,
                               p_dest_lob  IN OUT NOCOPY BLOB,
                               p_mime_type OUT VARCHAR2,
                               p_format    OUT VARCHAR2);
  FUNCTION get_content(p_audio ORDSYS.ORDAudio) RETURN BLOB;
  -- BFILE einer FILE-Quelle (wirft ORA-20707 bei anderen Quellarten)
  FUNCTION get_bfile(p_audio ORDSYS.ORDAudio) RETURN BFILE;
  -- srcType://srcLocation/srcName, wie getSource
  FUNCTION get_source(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_source_type(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_source_location(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_source_name(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2;
  FUNCTION get_update_time(p_audio ORDSYS.ORDAudio) RETURN DATE;
  FUNCTION is_local(p_audio ORDSYS.ORDAudio) RETURN BOOLEAN;

  -- --------------------------------------------------------- Setzmethoden
  -- Wie bei Oracle setzen alle updateTime; NULL als Wert ergibt ORA-20707
  -- (Oracle: NULL_INPUT_VALUE) - ausser bei description und set_known_attributes.

  PROCEDURE set_description(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_description VARCHAR2);
  PROCEDURE set_format(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_format VARCHAR2);
  PROCEDURE set_encoding(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_encoding VARCHAR2);
  PROCEDURE set_number_of_channels(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_number_of_channels INTEGER);
  PROCEDURE set_sampling_rate(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_sampling_rate INTEGER);
  PROCEDURE set_sample_size(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_sample_size INTEGER);
  PROCEDURE set_compression_type(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_compression_type VARCHAR2);
  PROCEDURE set_audio_duration(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_audio_duration INTEGER);
  PROCEDURE set_known_attributes(p_audio              IN OUT NOCOPY ORDSYS.ORDAudio,
                                 p_format             VARCHAR2,
                                 p_encoding           VARCHAR2,
                                 p_number_of_channels INTEGER,
                                 p_sampling_rate      INTEGER,
                                 p_sample_size        INTEGER,
                                 p_compression_type   VARCHAR2,
                                 p_audio_duration     INTEGER);
  PROCEDURE set_mime_type(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_mime VARCHAR2);
  -- Quelle ausserhalb der Datenbank setzen; wie setSource mit clearLocal und setUpdateTime
  PROCEDURE set_source(p_audio        IN OUT NOCOPY ORDSYS.ORDAudio,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2);
  PROCEDURE set_local(p_audio IN OUT NOCOPY ORDSYS.ORDAudio);
  PROCEDURE clear_local(p_audio IN OUT NOCOPY ORDSYS.ORDAudio);
  PROCEDURE set_update_time(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_zeit DATE DEFAULT SYSDATE);
  -- Inhalt in localData leeren (EMPTY_BLOB) und updateTime setzen
  PROCEDURE delete_content(p_audio IN OUT NOCOPY ORDSYS.ORDAudio);

  -- ------------------------------------------------------------ comments
  -- Wie bei Oracle (dort seit 9.0.1 abgekuendigt); Regeln fuer den CLOB in ORDX_KOMMENTAR

  PROCEDURE append_to_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                               p_amount BINARY_INTEGER, p_buffer VARCHAR2);
  PROCEDURE write_to_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_offset INTEGER,
                              p_amount BINARY_INTEGER, p_buffer VARCHAR2);
  FUNCTION read_from_comments(p_audio ORDSYS.ORDAudio, p_offset INTEGER,
                              p_amount BINARY_INTEGER DEFAULT 32767) RETURN VARCHAR2;
  FUNCTION locate_in_comments(p_audio ORDSYS.ORDAudio, p_pattern VARCHAR2,
                              p_offset INTEGER DEFAULT 1, p_occurrence INTEGER DEFAULT 1) RETURN INTEGER;
  PROCEDURE trim_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_newlen INTEGER);
  PROCEDURE erase_from_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                                p_amount IN OUT NOCOPY INTEGER, p_offset INTEGER DEFAULT 1);
  PROCEDURE delete_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio);
  PROCEDURE load_comments_from_file(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_fileobj BFILE,
                                    p_amount INTEGER, p_from_loc INTEGER DEFAULT 1,
                                    p_to_loc INTEGER DEFAULT 1);
  PROCEDURE copy_comments_out(p_audio ORDSYS.ORDAudio, p_dest IN OUT NOCOPY CLOB, p_amount INTEGER,
                              p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1);
  FUNCTION compare_comments(p_audio ORDSYS.ORDAudio, p_compare_with_lob CLOB,
                            p_amount INTEGER DEFAULT 4294967295,
                            p_starting_pos_in_comment INTEGER DEFAULT 1,
                            p_starting_pos_in_compare INTEGER DEFAULT 1) RETURN INTEGER;
  FUNCTION get_comment_length(p_audio ORDSYS.ORDAudio) RETURN INTEGER;

  -- ------------------------------------------------------ nicht in ORDX

  -- Format-Plugins gibt es nicht: wirft immer ORA-20706
  FUNCTION process_audio_command(p_audio     IN OUT NOCOPY ORDSYS.ORDAudio,
                                 p_cmd       VARCHAR2,
                                 p_arguments VARCHAR2,
                                 p_result    OUT RAW) RETURN RAW;
  FUNCTION process_source_command(p_audio     IN OUT NOCOPY ORDSYS.ORDAudio,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW;

  -- ---------------------------------------------- import und export (ab 4a)
  -- Regeln fuer localData, Directory und Fehler wie in ORDX_SOURCE.

  -- import: Inhalt der Quelle (FILE) nach localData, local = 1; Quellangaben
  -- und updateTime bleiben. Wie bei Oracle ohne set_properties - ORDX-Zusatz:
  -- p_set_properties TRUE liest danach die Eigenschaften (wirft wie set_properties).
  PROCEDURE import(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_set_properties BOOLEAN DEFAULT FALSE);
  -- import_from: Quellangaben setzen (updateTime), dann wie import
  PROCEDURE import_from(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                        p_src_type       VARCHAR2,
                        p_src_location   VARCHAR2,
                        p_src_name       VARCHAR2,
                        p_set_properties BOOLEAN DEFAULT FALSE);
  -- export: localData in eine Datei (nur FILE, ueberschreibt); localData und
  -- local bleiben, die Quellangaben zeigen danach auf die Datei, updateTime
  PROCEDURE export(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2);

  -- ------------------------------------------- Zugriff auf die Quelle (ab 4a)
  -- Ohne ctx, Regeln in ORDX_SOURCE: lokal lesen und schreiben, FILE nur lesen.
  -- open_source: 0 = bereit, 1 = kein Inhalt, 2 = Directory nicht lesbar
  FUNCTION open_source(p_audio ORDSYS.ORDAudio, p_user_arg RAW DEFAULT NULL) RETURN INTEGER;
  FUNCTION close_source(p_audio ORDSYS.ORDAudio) RETURN INTEGER;
  FUNCTION trim_source(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_newlen INTEGER) RETURN INTEGER;
  PROCEDURE read_from_source(p_audio ORDSYS.ORDAudio, p_start_pos INTEGER,
                             p_num_bytes IN OUT INTEGER, p_buffer OUT RAW);
  PROCEDURE write_to_source(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_start_pos INTEGER,
                            p_num_bytes IN OUT INTEGER, p_buffer RAW);

  -- ---------------------------------- relationale Schnittstelle (ab 4a)
  -- Statische Methoden von ORDAudio und Paket ORDSYS.ORD_AUDIO auf BLOB und BFILE,
  -- ohne ctx. Ziel-LOBs: NULL -> temporaer (Sitzung), sonst geleert - ein LOB
  -- einer Tabelle braucht wie bei Oracle die Zeilensperre.

  -- Datei nach p_dest (ORDAudio.importFrom)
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
  -- wie ORD_AUDIO.export: immer FILE
  PROCEDURE export(p_src BLOB, p_dest_location VARCHAR2, p_dest_name VARCHAR2);

  -- getProperties: liest den Inhalt wie set_properties und wirft wie dort.
  -- XML als ORDX-XML (urn:ordx:medium:1, wie comments); p_format: Vorgabe -
  -- passt sie nicht zum Inhalt, ORA-20707 (NULL: das Format bestimmt der Inhalt).
  PROCEDURE get_properties(p_audio_blob BLOB, p_attributes IN OUT NOCOPY CLOB, p_format VARCHAR2 DEFAULT NULL);
  PROCEDURE get_properties(p_audio_bfile BFILE, p_attributes IN OUT NOCOPY CLOB, p_format VARCHAR2 DEFAULT NULL);
  -- die Attribute einzeln (ORD_AUDIO.getProperties ohne XML)
  PROCEDURE get_properties(p_audio_blob BLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_format             OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER);
  PROCEDURE get_properties(p_audio_bfile BFILE,
                           p_mime_type          OUT VARCHAR2,
                           p_format             OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER);
  -- XML und Attribute (statische Methode); p_format IN OUT: Vorgabe wie oben
  -- oder NULL, zurueck kommt das erkannte Format
  PROCEDURE get_properties(p_audio_blob BLOB,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_format             IN OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER);
  PROCEDURE get_properties(p_audio_bfile BFILE,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_format             IN OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER);

END ordx_audio;
/

CREATE OR REPLACE PACKAGE BODY ordx_audio AS

  c_struktur CONSTANT VARCHAR2(40) := 'art=AUDIO';
  c_voll     CONSTANT VARCHAR2(60) := 'tiefe=voll; pruefsumme=ja; art=AUDIO';

  PROCEDURE pflicht(p_audio ORDSYS.ORDAudio, p_methode VARCHAR2) IS
  BEGIN
    IF p_audio IS NULL OR p_audio.source IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Ton oder Quelle ist NULL');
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
  PROCEDURE uebernehmen(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_json VARCHAR2) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    p_audio.format           := l_obj.get_string('format');
    p_audio.mimeType         := l_obj.get_string('mime');
    p_audio.encoding         := l_obj.get_string('kompression');
    p_audio.numberOfChannels := l_obj.get_number('kanaele');
    p_audio.samplingRate     := l_obj.get_number('abtastrate');
    p_audio.sampleSize       := l_obj.get_number('bits');
    p_audio.compressionType  := l_obj.get_string('kompression');
    p_audio.audioDuration    := l_obj.get_number('dauer_s');
  END uebernehmen;

  -- Kern von set_properties; p_werfen: bei FEHLER die Ausnahme ausloesen
  PROCEDURE lesen(p_audio        IN OUT NOCOPY ORDSYS.ORDAudio,
                  p_set_comments BOOLEAN,
                  p_ergebnis     OUT VARCHAR2) IS
    l_xml CLOB;
  BEGIN
    IF NVL(p_set_comments, FALSE) THEN
      p_ergebnis := ordx_format.analysieren(p_audio.source, c_struktur, l_xml);
    ELSE
      p_ergebnis := ordx_format.analysieren(p_audio.source, c_struktur);
    END IF;
    IF ordx_fehler.status(p_ergebnis) <> 'FEHLER' THEN
      uebernehmen(p_audio, p_ergebnis);
      IF NVL(p_set_comments, FALSE) THEN
        ordx_kommentar.xml_uebernehmen(p_audio.comments, l_xml);
      END IF;
    END IF;
    frei(l_xml);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_xml);
      RAISE;
  END lesen;

  -- Analyse fuer get_all_attributes, get_attribute und check_properties; wirft bei FEHLER
  FUNCTION analyse(p_audio ORDSYS.ORDAudio, p_methode VARCHAR2) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_audio, p_methode);
    l_json := ordx_format.analysieren(p_audio.source, c_struktur);
    ordx_fehler.pruefen(l_json);
    RETURN l_json;
  END analyse;

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Attributwert-Konstruktor: description, source, format, mimeType, comments,
  -- encoding, numberOfChannels, samplingRate, sampleSize, compressionType, audioDuration
  FUNCTION neu(p_quelle ORDSYS.ORDSource) RETURN ORDSYS.ORDAudio IS
  BEGIN
    RETURN ORDSYS.ORDAudio(NULL, p_quelle, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL);
  END neu;

  FUNCTION init RETURN ORDSYS.ORDAudio IS
  BEGIN
    RETURN neu(ordx_source.init);
  END init;

  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDAudio IS
    l_audio ORDSYS.ORDAudio := neu(ordx_source.init(p_src_type, p_src_location, p_src_name));
  BEGIN
    IF p_set_properties THEN
      set_properties(l_audio);
    END IF;
    RETURN l_audio;
  END init;

  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDAudio IS
    l_audio ORDSYS.ORDAudio := neu(ordx_source.aus_blob(p_inhalt, p_name));
  BEGIN
    IF p_set_properties THEN
      set_properties(l_audio);
    END IF;
    RETURN l_audio;
  END aus_blob;

  -- --------------------------------------------------------- Eigenschaften

  PROCEDURE set_properties(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_set_comments BOOLEAN DEFAULT FALSE) IS
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_audio, 'set_properties');
    lesen(p_audio, p_set_comments, l_json);
    ordx_fehler.pruefen(l_json);
  END set_properties;

  PROCEDURE set_properties(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_ergebnis OUT VARCHAR2) IS
  BEGIN
    set_properties(p_audio, FALSE, p_ergebnis);
  END set_properties;

  PROCEDURE set_properties(p_audio        IN OUT NOCOPY ORDSYS.ORDAudio,
                           p_set_comments BOOLEAN,
                           p_ergebnis     OUT VARCHAR2) IS
  BEGIN
    IF p_audio IS NULL OR p_audio.source IS NULL THEN
      p_ergebnis := ordx_engine.fehler_json('set_properties: Ton oder Quelle ist NULL');
      RETURN;
    END IF;
    lesen(p_audio, p_set_comments, p_ergebnis);
  END set_properties;

  FUNCTION check_properties(p_audio ORDSYS.ORDAudio) RETURN BOOLEAN IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(analyse(p_audio, 'check_properties'));

    FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      RETURN CASE WHEN a = b OR (a IS NULL AND b IS NULL) THEN TRUE ELSE FALSE END;
    END gleich;

    FUNCTION gleich_n(a NUMBER, b NUMBER) RETURN BOOLEAN IS
    BEGIN
      RETURN CASE WHEN a = b OR (a IS NULL AND b IS NULL) THEN TRUE ELSE FALSE END;
    END gleich_n;
  BEGIN
    RETURN gleich(p_audio.format, l_obj.get_string('format'))
       AND gleich(p_audio.encoding, l_obj.get_string('kompression'))
       AND gleich_n(p_audio.numberOfChannels, l_obj.get_number('kanaele'))
       AND gleich_n(p_audio.samplingRate, l_obj.get_number('abtastrate'))
       AND gleich_n(p_audio.sampleSize, l_obj.get_number('bits'));
  END check_properties;

  FUNCTION check_properties_nr(p_audio ORDSYS.ORDAudio) RETURN NUMBER IS
  BEGIN
    RETURN CASE WHEN check_properties(p_audio) THEN 1 ELSE 0 END;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END check_properties_nr;

  FUNCTION pruefen(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    IF p_audio IS NULL OR p_audio.source IS NULL THEN
      RETURN ordx_engine.fehler_json('pruefen: Ton oder Quelle ist NULL');
    END IF;
    RETURN ordx_format.analysieren(p_audio.source, c_voll);
  END pruefen;

  PROCEDURE get_all_attributes(p_audio ORDSYS.ORDAudio, p_attributes IN OUT NOCOPY CLOB) IS
    l_json VARCHAR2(32767) := analyse(p_audio, 'get_all_attributes');
  BEGIN
    ordx_kommentar.text_setzen(p_attributes,
         'fileFormat='        || ordx_format.wert(l_json, 'format')
      || ', mimeType='        || ordx_format.wert(l_json, 'mime')
      || ', encoding='        || ordx_format.wert(l_json, 'kompression')
      || ', numberOfChannels='|| ordx_format.wert(l_json, 'kanaele')
      || ', samplingRate='    || ordx_format.wert(l_json, 'abtastrate')
      || ', sampleSize='      || ordx_format.wert(l_json, 'bits')
      || ', compressionType=' || ordx_format.wert(l_json, 'kompression')
      || ', audioDuration='   || ordx_format.wert(l_json, 'dauer_s'));
  END get_all_attributes;

  FUNCTION get_attribute(p_audio ORDSYS.ORDAudio, p_name VARCHAR2) RETURN VARCHAR2 IS
    l_json      VARCHAR2(32767) := analyse(p_audio, 'get_attribute');
    l_schluessel VARCHAR2(100);
  BEGIN
    l_schluessel := CASE UPPER(TRIM(p_name))
                      WHEN 'FILEFORMAT'       THEN 'format'
                      WHEN 'FORMAT'           THEN 'format'
                      WHEN 'MIMETYPE'         THEN 'mime'
                      WHEN 'ENCODING'         THEN 'kompression'
                      WHEN 'NUMBEROFCHANNELS' THEN 'kanaele'
                      WHEN 'SAMPLINGRATE'     THEN 'abtastrate'
                      WHEN 'SAMPLESIZE'       THEN 'bits'
                      WHEN 'COMPRESSIONTYPE'  THEN 'kompression'
                      WHEN 'AUDIODURATION'    THEN 'dauer_s'
                      ELSE LOWER(TRIM(p_name))
                    END;
    RETURN ordx_format.wert(l_json, l_schluessel);
  END get_attribute;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_description(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_audio.description;
  END get_description;

  FUNCTION get_format(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_audio.format;
  END get_format;

  FUNCTION get_encoding(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_audio.encoding;
  END get_encoding;

  FUNCTION get_number_of_channels(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    RETURN p_audio.numberOfChannels;
  END get_number_of_channels;

  FUNCTION get_sampling_rate(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    RETURN p_audio.samplingRate;
  END get_sampling_rate;

  FUNCTION get_sample_size(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    RETURN p_audio.sampleSize;
  END get_sample_size;

  FUNCTION get_compression_type(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_audio.compressionType;
  END get_compression_type;

  FUNCTION get_audio_duration(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    RETURN p_audio.audioDuration;
  END get_audio_duration;

  FUNCTION get_mime_type(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_audio.mimeType;
  END get_mime_type;

  FUNCTION get_content_length(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    pflicht(p_audio, 'get_content_length');
    RETURN ordx_source.get_content_length(p_audio.source);
  END get_content_length;

  PROCEDURE get_content_in_lob(p_audio     ORDSYS.ORDAudio,
                               p_dest_lob  IN OUT NOCOPY BLOB,
                               p_mime_type OUT VARCHAR2,
                               p_format    OUT VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'get_content_in_lob');
    ordx_source.get_content_in_lob(p_audio.source, p_dest_lob);
    p_mime_type := p_audio.mimeType;
    p_format    := p_audio.format;
  END get_content_in_lob;

  FUNCTION get_content(p_audio ORDSYS.ORDAudio) RETURN BLOB IS
  BEGIN
    RETURN ordx_source.get_local_content(p_audio.source);
  END get_content;

  FUNCTION get_bfile(p_audio ORDSYS.ORDAudio) RETURN BFILE IS
  BEGIN
    pflicht(p_audio, 'get_bfile');
    RETURN ordx_source.get_bfile(p_audio.source);
  END get_bfile;

  FUNCTION get_source(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_information(p_audio.source);
  END get_source;

  FUNCTION get_source_type(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_type(p_audio.source);
  END get_source_type;

  FUNCTION get_source_location(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_location(p_audio.source);
  END get_source_location;

  FUNCTION get_source_name(p_audio ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_name(p_audio.source);
  END get_source_name;

  FUNCTION get_update_time(p_audio ORDSYS.ORDAudio) RETURN DATE IS
  BEGIN
    RETURN ordx_source.get_update_time(p_audio.source);
  END get_update_time;

  FUNCTION is_local(p_audio ORDSYS.ORDAudio) RETURN BOOLEAN IS
  BEGIN
    RETURN ordx_source.is_local(p_audio.source);
  END is_local;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_description(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_description VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'set_description');
    p_audio.description := p_description;
    ordx_source.set_update_time(p_audio.source);
  END set_description;

  PROCEDURE set_format(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_format VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'set_format');
    nicht_null(p_format, 'set_format');
    p_audio.format := p_format;
    ordx_source.set_update_time(p_audio.source);
  END set_format;

  PROCEDURE set_encoding(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_encoding VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'set_encoding');
    nicht_null(p_encoding, 'set_encoding');
    p_audio.encoding := p_encoding;
    ordx_source.set_update_time(p_audio.source);
  END set_encoding;

  PROCEDURE set_number_of_channels(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_number_of_channels INTEGER) IS
  BEGIN
    pflicht(p_audio, 'set_number_of_channels');
    nicht_null(p_number_of_channels, 'set_number_of_channels');
    p_audio.numberOfChannels := p_number_of_channels;
    ordx_source.set_update_time(p_audio.source);
  END set_number_of_channels;

  PROCEDURE set_sampling_rate(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_sampling_rate INTEGER) IS
  BEGIN
    pflicht(p_audio, 'set_sampling_rate');
    nicht_null(p_sampling_rate, 'set_sampling_rate');
    p_audio.samplingRate := p_sampling_rate;
    ordx_source.set_update_time(p_audio.source);
  END set_sampling_rate;

  PROCEDURE set_sample_size(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_sample_size INTEGER) IS
  BEGIN
    pflicht(p_audio, 'set_sample_size');
    nicht_null(p_sample_size, 'set_sample_size');
    p_audio.sampleSize := p_sample_size;
    ordx_source.set_update_time(p_audio.source);
  END set_sample_size;

  PROCEDURE set_compression_type(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_compression_type VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'set_compression_type');
    nicht_null(p_compression_type, 'set_compression_type');
    p_audio.compressionType := p_compression_type;
    ordx_source.set_update_time(p_audio.source);
  END set_compression_type;

  PROCEDURE set_audio_duration(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_audio_duration INTEGER) IS
  BEGIN
    pflicht(p_audio, 'set_audio_duration');
    nicht_null(p_audio_duration, 'set_audio_duration');
    p_audio.audioDuration := p_audio_duration;
    ordx_source.set_update_time(p_audio.source);
  END set_audio_duration;

  PROCEDURE set_known_attributes(p_audio              IN OUT NOCOPY ORDSYS.ORDAudio,
                                 p_format             VARCHAR2,
                                 p_encoding           VARCHAR2,
                                 p_number_of_channels INTEGER,
                                 p_sampling_rate      INTEGER,
                                 p_sample_size        INTEGER,
                                 p_compression_type   VARCHAR2,
                                 p_audio_duration     INTEGER) IS
  BEGIN
    pflicht(p_audio, 'set_known_attributes');
    p_audio.format           := p_format;
    p_audio.encoding         := p_encoding;
    p_audio.numberOfChannels := p_number_of_channels;
    p_audio.samplingRate     := p_sampling_rate;
    p_audio.sampleSize       := p_sample_size;
    p_audio.compressionType  := p_compression_type;
    p_audio.audioDuration    := p_audio_duration;
    ordx_source.set_update_time(p_audio.source);
  END set_known_attributes;

  PROCEDURE set_mime_type(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_mime VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'set_mime_type');
    IF p_mime IS NULL THEN
      ordx_fehler.aufruf('set_mime_type: Wert ist NULL');
    END IF;
    p_audio.mimeType := p_mime;
    ordx_source.set_update_time(p_audio.source);
  END set_mime_type;

  PROCEDURE set_source(p_audio        IN OUT NOCOPY ORDSYS.ORDAudio,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'set_source');
    ordx_source.set_source_information(p_audio.source, p_src_type, p_src_location, p_src_name);
    ordx_source.clear_local(p_audio.source);
    ordx_source.set_update_time(p_audio.source);
  END set_source;

  PROCEDURE set_local(p_audio IN OUT NOCOPY ORDSYS.ORDAudio) IS
  BEGIN
    pflicht(p_audio, 'set_local');
    ordx_source.set_local(p_audio.source);
  END set_local;

  PROCEDURE clear_local(p_audio IN OUT NOCOPY ORDSYS.ORDAudio) IS
  BEGIN
    pflicht(p_audio, 'clear_local');
    ordx_source.clear_local(p_audio.source);
  END clear_local;

  PROCEDURE set_update_time(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_zeit DATE DEFAULT SYSDATE) IS
  BEGIN
    pflicht(p_audio, 'set_update_time');
    ordx_source.set_update_time(p_audio.source, p_zeit);
  END set_update_time;

  PROCEDURE delete_content(p_audio IN OUT NOCOPY ORDSYS.ORDAudio) IS
  BEGIN
    pflicht(p_audio, 'delete_content');
    p_audio.source.localData := EMPTY_BLOB();
    ordx_source.set_update_time(p_audio.source);
  END delete_content;

  -- ------------------------------------------------------------ comments

  PROCEDURE append_to_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                               p_amount BINARY_INTEGER, p_buffer VARCHAR2) IS
  BEGIN
    ordx_kommentar.append_to_comments(p_audio.comments, p_amount, p_buffer);
  END append_to_comments;

  PROCEDURE write_to_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_offset INTEGER,
                              p_amount BINARY_INTEGER, p_buffer VARCHAR2) IS
  BEGIN
    ordx_kommentar.write_to_comments(p_audio.comments, p_offset, p_amount, p_buffer);
  END write_to_comments;

  FUNCTION read_from_comments(p_audio ORDSYS.ORDAudio, p_offset INTEGER,
                              p_amount BINARY_INTEGER DEFAULT 32767) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_kommentar.read_from_comments(p_audio.comments, p_offset, p_amount);
  END read_from_comments;

  FUNCTION locate_in_comments(p_audio ORDSYS.ORDAudio, p_pattern VARCHAR2,
                              p_offset INTEGER DEFAULT 1, p_occurrence INTEGER DEFAULT 1) RETURN INTEGER IS
  BEGIN
    RETURN ordx_kommentar.locate_in_comments(p_audio.comments, p_pattern, p_offset, p_occurrence);
  END locate_in_comments;

  PROCEDURE trim_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_newlen INTEGER) IS
  BEGIN
    ordx_kommentar.trim_comments(p_audio.comments, p_newlen);
  END trim_comments;

  PROCEDURE erase_from_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                                p_amount IN OUT NOCOPY INTEGER, p_offset INTEGER DEFAULT 1) IS
  BEGIN
    ordx_kommentar.erase_from_comments(p_audio.comments, p_amount, p_offset);
  END erase_from_comments;

  PROCEDURE delete_comments(p_audio IN OUT NOCOPY ORDSYS.ORDAudio) IS
  BEGIN
    ordx_kommentar.delete_comments(p_audio.comments);
  END delete_comments;

  PROCEDURE load_comments_from_file(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_fileobj BFILE,
                                    p_amount INTEGER, p_from_loc INTEGER DEFAULT 1,
                                    p_to_loc INTEGER DEFAULT 1) IS
  BEGIN
    ordx_kommentar.load_comments_from_file(p_audio.comments, p_fileobj, p_amount, p_from_loc, p_to_loc);
  END load_comments_from_file;

  PROCEDURE copy_comments_out(p_audio ORDSYS.ORDAudio, p_dest IN OUT NOCOPY CLOB, p_amount INTEGER,
                              p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1) IS
  BEGIN
    ordx_kommentar.copy_comments_out(p_audio.comments, p_dest, p_amount, p_from_loc, p_to_loc);
  END copy_comments_out;

  FUNCTION compare_comments(p_audio ORDSYS.ORDAudio, p_compare_with_lob CLOB,
                            p_amount INTEGER DEFAULT 4294967295,
                            p_starting_pos_in_comment INTEGER DEFAULT 1,
                            p_starting_pos_in_compare INTEGER DEFAULT 1) RETURN INTEGER IS
  BEGIN
    RETURN ordx_kommentar.compare_comments(p_audio.comments, p_compare_with_lob, p_amount,
                                           p_starting_pos_in_comment, p_starting_pos_in_compare);
  END compare_comments;

  FUNCTION get_comment_length(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    RETURN ordx_kommentar.get_comment_length(p_audio.comments);
  END get_comment_length;

  -- ------------------------------------------------------ nicht in ORDX

  FUNCTION process_audio_command(p_audio     IN OUT NOCOPY ORDSYS.ORDAudio,
                                 p_cmd       VARCHAR2,
                                 p_arguments VARCHAR2,
                                 p_result    OUT RAW) RETURN RAW IS
  BEGIN
    RAISE_APPLICATION_ERROR(ordx_fehler.c_nicht_unterstuetzt,
      'ORDX: process_audio_command gibt es nicht - ORDX hat keine Format-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_audio_command;

  FUNCTION process_source_command(p_audio     IN OUT NOCOPY ORDSYS.ORDAudio,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW IS
  BEGIN
    RAISE_APPLICATION_ERROR(ordx_fehler.c_nicht_unterstuetzt,
      'ORDX: process_source_command gibt es nicht - ORDX hat keine Quellen-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_source_command;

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
                      p_format             OUT VARCHAR2,
                      p_encoding           OUT VARCHAR2,
                      p_number_of_channels OUT INTEGER,
                      p_sampling_rate      OUT INTEGER,
                      p_sample_size        OUT INTEGER,
                      p_compression_type   OUT VARCHAR2,
                      p_audio_duration     OUT INTEGER) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    p_mime_type := l_obj.get_string('mime');
    p_format := l_obj.get_string('format');
    p_encoding := l_obj.get_string('kompression');
    p_number_of_channels := l_obj.get_number('kanaele');
    p_sampling_rate := l_obj.get_number('abtastrate');
    p_sample_size := l_obj.get_number('bits');
    p_compression_type := l_obj.get_string('kompression');
    p_audio_duration := l_obj.get_number('dauer_s');
  END rel_werte;

  PROCEDURE xml_setzen(p_ziel IN OUT NOCOPY CLOB, p_xml CLOB) IS
  BEGIN
    clob_bereit(p_ziel);
    IF p_xml IS NOT NULL AND DBMS_LOB.GETLENGTH(p_xml) > 0 THEN
      DBMS_LOB.APPEND(p_ziel, p_xml);
    END IF;
  END xml_setzen;

  -- ---------------------------------------------- import und export (ab 4a)

  PROCEDURE import(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_set_properties BOOLEAN DEFAULT FALSE) IS
    l_mime VARCHAR2(4000);
    l_fmt  VARCHAR2(4000);
  BEGIN
    pflicht(p_audio, 'import');
    ordx_source.import(p_audio.source, l_mime, l_fmt);
    IF NVL(p_set_properties, FALSE) THEN
      set_properties(p_audio);
    END IF;
  END import;

  PROCEDURE import_from(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                        p_src_type       VARCHAR2,
                        p_src_location   VARCHAR2,
                        p_src_name       VARCHAR2,
                        p_set_properties BOOLEAN DEFAULT FALSE) IS
    l_mime VARCHAR2(4000);
    l_fmt  VARCHAR2(4000);
  BEGIN
    pflicht(p_audio, 'import_from');
    ordx_source.import_from(p_audio.source, l_mime, l_fmt, p_src_type, p_src_location, p_src_name);
    IF NVL(p_set_properties, FALSE) THEN
      set_properties(p_audio);
    END IF;
  END import_from;

  PROCEDURE export(p_audio IN OUT NOCOPY ORDSYS.ORDAudio,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2) IS
  BEGIN
    pflicht(p_audio, 'export');
    ordx_source.export(p_audio.source, p_src_type, p_src_location, p_src_name);
  END export;

  -- ------------------------------------------- Zugriff auf die Quelle (ab 4a)

  FUNCTION open_source(p_audio ORDSYS.ORDAudio, p_user_arg RAW DEFAULT NULL) RETURN INTEGER IS
  BEGIN
    pflicht(p_audio, 'open_source');
    RETURN ordx_source.open(p_audio.source, p_user_arg);
  END open_source;

  FUNCTION close_source(p_audio ORDSYS.ORDAudio) RETURN INTEGER IS
  BEGIN
    pflicht(p_audio, 'close_source');
    RETURN ordx_source.close(p_audio.source);
  END close_source;

  FUNCTION trim_source(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_newlen INTEGER) RETURN INTEGER IS
  BEGIN
    pflicht(p_audio, 'trim_source');
    RETURN ordx_source.trim(p_audio.source, p_newlen);
  END trim_source;

  PROCEDURE read_from_source(p_audio ORDSYS.ORDAudio, p_start_pos INTEGER,
                             p_num_bytes IN OUT INTEGER, p_buffer OUT RAW) IS
  BEGIN
    pflicht(p_audio, 'read_from_source');
    ordx_source.read(p_audio.source, p_start_pos, p_num_bytes, p_buffer);
  END read_from_source;

  PROCEDURE write_to_source(p_audio IN OUT NOCOPY ORDSYS.ORDAudio, p_start_pos INTEGER,
                            p_num_bytes IN OUT INTEGER, p_buffer RAW) IS
  BEGIN
    pflicht(p_audio, 'write_to_source');
    ordx_source.write(p_audio.source, p_start_pos, p_num_bytes, p_buffer);
  END write_to_source;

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

  PROCEDURE get_properties(p_audio_blob BLOB, p_attributes IN OUT NOCOPY CLOB, p_format VARCHAR2 DEFAULT NULL) IS
    l_json VARCHAR2(32767);
    l_xml  CLOB;
  BEGIN
    IF p_audio_blob IS NULL THEN
      ordx_fehler.aufruf('get_properties: BLOB ist NULL');
    END IF;
    l_json := ordx_format.analysieren(p_audio_blob, NULL, c_struktur, l_xml);
    rel_pruefen(l_json, p_format, 'get_properties');
    xml_setzen(p_attributes, l_xml);
    xml_frei(l_xml);
  EXCEPTION
    WHEN OTHERS THEN
      xml_frei(l_xml);
      RAISE;
  END get_properties;

  PROCEDURE get_properties(p_audio_bfile BFILE, p_attributes IN OUT NOCOPY CLOB, p_format VARCHAR2 DEFAULT NULL) IS
    l_json VARCHAR2(32767);
    l_xml  CLOB;
  BEGIN
    IF p_audio_bfile IS NULL THEN
      ordx_fehler.aufruf('get_properties: BFILE ist NULL');
    END IF;
    l_json := ordx_format.analysieren(p_audio_bfile, NULL, c_struktur, l_xml);
    rel_pruefen(l_json, p_format, 'get_properties');
    xml_setzen(p_attributes, l_xml);
    xml_frei(l_xml);
  EXCEPTION
    WHEN OTHERS THEN
      xml_frei(l_xml);
      RAISE;
  END get_properties;

  PROCEDURE get_properties(p_audio_blob BLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_format             OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER) IS
    l_json VARCHAR2(32767) := rel_blob(p_audio_blob, 'get_properties');
  BEGIN
    rel_pruefen(l_json, NULL, 'get_properties');
    rel_werte(l_json, p_mime_type, p_format, p_encoding, p_number_of_channels, p_sampling_rate, p_sample_size, p_compression_type, p_audio_duration);
  END get_properties;

  PROCEDURE get_properties(p_audio_bfile BFILE,
                           p_mime_type          OUT VARCHAR2,
                           p_format             OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER) IS
    l_json VARCHAR2(32767) := rel_bfile(p_audio_bfile, 'get_properties');
  BEGIN
    rel_pruefen(l_json, NULL, 'get_properties');
    rel_werte(l_json, p_mime_type, p_format, p_encoding, p_number_of_channels, p_sampling_rate, p_sample_size, p_compression_type, p_audio_duration);
  END get_properties;

  PROCEDURE get_properties(p_audio_blob BLOB,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_format             IN OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER) IS
    l_json VARCHAR2(32767);
    l_xml  CLOB;
  BEGIN
    IF p_audio_blob IS NULL THEN
      ordx_fehler.aufruf('get_properties: BLOB ist NULL');
    END IF;
    l_json := ordx_format.analysieren(p_audio_blob, NULL, c_struktur, l_xml);
    rel_pruefen(l_json, p_format, 'get_properties');
    xml_setzen(p_attributes, l_xml);
    xml_frei(l_xml);
    rel_werte(l_json, p_mime_type, p_format, p_encoding, p_number_of_channels, p_sampling_rate, p_sample_size, p_compression_type, p_audio_duration);
  EXCEPTION
    WHEN OTHERS THEN
      xml_frei(l_xml);
      RAISE;
  END get_properties;

  PROCEDURE get_properties(p_audio_bfile BFILE,
                           p_attributes IN OUT NOCOPY CLOB,
                           p_mime_type          OUT VARCHAR2,
                           p_format             IN OUT VARCHAR2,
                           p_encoding           OUT VARCHAR2,
                           p_number_of_channels OUT INTEGER,
                           p_sampling_rate      OUT INTEGER,
                           p_sample_size        OUT INTEGER,
                           p_compression_type   OUT VARCHAR2,
                           p_audio_duration     OUT INTEGER) IS
    l_json VARCHAR2(32767);
    l_xml  CLOB;
  BEGIN
    IF p_audio_bfile IS NULL THEN
      ordx_fehler.aufruf('get_properties: BFILE ist NULL');
    END IF;
    l_json := ordx_format.analysieren(p_audio_bfile, NULL, c_struktur, l_xml);
    rel_pruefen(l_json, p_format, 'get_properties');
    xml_setzen(p_attributes, l_xml);
    xml_frei(l_xml);
    rel_werte(l_json, p_mime_type, p_format, p_encoding, p_number_of_channels, p_sampling_rate, p_sample_size, p_compression_type, p_audio_duration);
  EXCEPTION
    WHEN OTHERS THEN
      xml_frei(l_xml);
      RAISE;
  END get_properties;

END ordx_audio;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
