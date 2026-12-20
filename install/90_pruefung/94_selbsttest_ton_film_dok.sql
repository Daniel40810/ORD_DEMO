-- ===========================================================================
-- ORD_DEMO - Stufe 3c / 94: Selbsttest Ton, Film und Dokument als ORD_DEMO
--
-- AUDIO    ORDX_AUDIO: init, aus_blob, Lese- und Setzmethoden (updateTime,
--          NULL -> ORA-20707), set_known_attributes, check_properties (auch in
--          SQL), get_all_attributes, get_attribute, get_content_in_lob,
--          comment-Methoden, process_audio_command (ORA-20706)
-- VIDEO    ORDX_VIDEO: dasselbe fuer Filme, dazu einzelbild: JPEG unveraendert,
--          DIB/raw als BMP - die Pixel-Pruefsumme des BMP (ordx_image.pruefen)
--          ist die des Films (V06, P32, P35); falsche Nummern ORA-20707
-- DOK      ORDX_DOC: init, set_properties, set_format, get_content_in_lob, pruefen
-- XML      set_properties(p_set_comments => TRUE): comments ist XML im
--          Namensraum urn:ordx:medium:1 mit den Metadaten der Datei; ohne
--          p_set_comments und bei FEHLER bleibt comments, wie es war
-- EIGENSCH set_properties auf alle Toene und Filme des Manifests (Archiv und
--          Pruefdateien): Attribute wie im Soll, check_properties TRUE;
--          ORDDoc auf alle 134 Medien (gemeldet werden nur Abweichungen)
-- FEHLER   set_properties (ORDAudio, ORDVideo) auf die Fehlerfaelle: erwartete
--          ORA-Nummer oder Warnung
-- VOLL     volle Pruefung: alle Abtastwerte und Einzelbilder dekodieren,
--          Ton- und Pixel-Pruefsumme mit dem Soll vergleichen (DBMS_CRYPTO)
-- UMFANG   Methoden von ORDAudio, ORDVideo, ORDDoc (ALL_TYPE_METHODS) gegen die
--          ORDX-Pakete - was fehlt, steht als INFO da (ab 4a vollstaendig;
--          die strenge Pruefung aller fuenf Typen und der Pakete macht Teil 95)
-- SCHEMA   XML-Schemata von ORDSYS in XML DB (INFO, fuer Stufe 7)
--
-- Nur lesend, aendert nichts in der Datenbank.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 94 Selbsttest Stufe 3c: Ton, Film, Dokument (ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC) ===
DECLARE
  c_sep      CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir      CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';
  c_ns       CONSTANT VARCHAR2(40) := 'urn:ordx:medium:1';

  TYPE t_ora IS TABLE OF VARCHAR2(20) INDEX BY VARCHAR2(10);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;

  l_manifest CLOB;
  l_erw_a    t_ora;     -- ORDAudio.set_properties je Fehlerfall
  l_erw_v    t_ora;     -- ORDVideo.set_properties
  l_erw_d    t_ora;     -- ORDDoc.set_properties
  l_audio    ORDSYS.ORDAudio;
  l_audio2   ORDSYS.ORDAudio;
  l_video    ORDSYS.ORDVideo;
  l_video2   ORDSYS.ORDVideo;
  l_doc      ORDSYS.ORDDoc;
  l_blob     BLOB;
  l_blob2    BLOB;
  l_clob     CLOB;
  l_xml      XMLTYPE;
  l_json     VARCHAR2(32767);
  l_text     VARCHAR2(4000);
  l_text2    VARCHAR2(4000);
  l_mime     VARCHAR2(4000);
  l_fmt      VARCHAR2(4000);
  l_n        NUMBER;
  l_n2       NUMBER;
  l_t0       TIMESTAMP;

  -- Bezugsmedien
  l_a01      VARCHAR2(400);
  l_a01_soll VARCHAR2(4000);
  l_v01      VARCHAR2(400);
  l_v01_soll VARCHAR2(4000);
  l_d01      VARCHAR2(400);
  l_d09      VARCHAR2(400);
  l_d09_soll VARCHAR2(4000);

  -- Zaehler je Abschnitt
  l_anzahl   PLS_INTEGER;
  l_gut      PLS_INTEGER;
  l_summen   PLS_INTEGER;

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
    l_status VARCHAR2(10) := CASE WHEN p_ok THEN 'OK' WHEN NOT p_ok THEN 'FEHLER' ELSE 'INFO' END;
    l_rest   VARCHAR2(3000) :=
      SUBSTR(NVL(REPLACE(REPLACE(p_info, CHR(10), ' '), c_sep, ' '), '-'), 1, 3000);
  BEGIN
    IF p_ok THEN
      l_ok := l_ok + 1;
    ELSIF NOT p_ok THEN
      l_fehl := l_fehl + 1;
    ELSE
      l_info := l_info + 1;
    END IF;
    l_zeilen.EXTEND;
    l_zeilen(l_zeilen.COUNT) :=
      p_bereich || c_sep || p_test || c_sep || l_status || c_sep || l_rest;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 9) || RPAD(p_test, 50) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY TO SECOND := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND(((EXTRACT(HOUR FROM l_d) * 60 + EXTRACT(MINUTE FROM l_d)) * 60
                  + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  FUNCTION feld(p_json VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    IF NOT l.has(p_name) OR l.get(p_name).is_null() THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN l.get(p_name).is_string() THEN l.get_string(p_name)
                ELSE l.get(p_name).to_string() END;
  END feld;

  -- gleich mit NULL = NULL
  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN a = b OR (a IS NULL AND b IS NULL);
  END gleich;

  FUNCTION kurzname(p_datei VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(p_datei, INSTR(p_datei, '/') + 1, 44);
  END kurzname;

  -- Wert aus dem Soll; Zahlen als Text wie TO_CHAR
  FUNCTION s(p_soll VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN feld(p_soll, p_name);
  END s;

  FUNCTION a_attr(p ORDSYS.ORDAudio) RETURN VARCHAR2 IS
  BEGIN
    RETURN p.format || ' ' || p.mimeType || ' ' || p.encoding || ' ' || p.numberOfChannels || 'ch ' ||
           p.samplingRate || ' Hz ' || p.sampleSize || ' Bit ' || p.compressionType || ' ' ||
           p.audioDuration || ' s';
  END a_attr;

  FUNCTION v_attr(p ORDSYS.ORDVideo) RETURN VARCHAR2 IS
  BEGIN
    RETURN p.format || ' ' || p.width || 'x' || p.height || ' ' || p.compressionType || ' ' ||
           p.frameRate || ' B/s ' || p.numberOfFrames || ' Bilder ' || p.videoDuration || ' s ' ||
           p.numberOfColors || ' Farben ' || NVL(TO_CHAR(p.frameResolution), '-') || ' dpi ' ||
           p.bitRate || ' bit/s';
  END v_attr;

  -- Vergleich mit dem Soll; NULL = gleich
  FUNCTION a_abw(p ORDSYS.ORDAudio, p_soll VARCHAR2) RETURN VARCHAR2 IS
    a VARCHAR2(2000);
    PROCEDURE v(p_name VARCHAR2, p_ist VARCHAR2, p_sollwert VARCHAR2) IS
    BEGIN
      IF NOT ja(gleich(p_ist, p_sollwert)) THEN
        a := SUBSTR(a || p_name || ' soll=' || NVL(p_sollwert, 'null') || ' ist=' || NVL(p_ist, 'null') || '; ',
                    1, 2000);
      END IF;
    END v;
  BEGIN
    v('format', p.format, s(p_soll, 'format'));
    v('mimeType', p.mimeType, s(p_soll, 'mime'));
    v('encoding', p.encoding, s(p_soll, 'kompression'));
    v('numberOfChannels', TO_CHAR(p.numberOfChannels), s(p_soll, 'kanaele'));
    v('samplingRate', TO_CHAR(p.samplingRate), s(p_soll, 'abtastrate'));
    v('sampleSize', TO_CHAR(p.sampleSize), s(p_soll, 'bits'));
    v('compressionType', p.compressionType, s(p_soll, 'kompression'));
    v('audioDuration', TO_CHAR(p.audioDuration), s(p_soll, 'dauer_s'));
    RETURN a;
  END a_abw;

  FUNCTION v_abw(p ORDSYS.ORDVideo, p_soll VARCHAR2) RETURN VARCHAR2 IS
    a VARCHAR2(2000);
    PROCEDURE v(p_name VARCHAR2, p_ist VARCHAR2, p_sollwert VARCHAR2) IS
    BEGIN
      IF NOT ja(gleich(p_ist, p_sollwert)) THEN
        a := SUBSTR(a || p_name || ' soll=' || NVL(p_sollwert, 'null') || ' ist=' || NVL(p_ist, 'null') || '; ',
                    1, 2000);
      END IF;
    END v;
  BEGIN
    v('format', p.format, s(p_soll, 'format'));
    v('mimeType', p.mimeType, s(p_soll, 'mime'));
    v('width', TO_CHAR(p.width), s(p_soll, 'breite'));
    v('height', TO_CHAR(p.height), s(p_soll, 'hoehe'));
    v('frameResolution', TO_CHAR(p.frameResolution), s(p_soll, 'aufloesung'));
    v('frameRate', TO_CHAR(p.frameRate), s(p_soll, 'bildrate'));
    v('videoDuration', TO_CHAR(p.videoDuration), s(p_soll, 'dauer_s'));
    v('numberOfFrames', TO_CHAR(p.numberOfFrames), s(p_soll, 'einzelbilder'));
    v('compressionType', p.compressionType, s(p_soll, 'kompression'));
    v('numberOfColors', TO_CHAR(p.numberOfColors), s(p_soll, 'farben'));
    v('bitRate', TO_CHAR(p.bitRate), s(p_soll, 'bitrate'));
    RETURN a;
  END v_abw;

  PROCEDURE manifest_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_datei BFILE := BFILENAME(c_dir, 'manifest.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_manifest, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_manifest, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  END manifest_laden;

  PROCEDURE medium_von(p_id VARCHAR2, p_datei OUT VARCHAR2, p_soll OUT VARCHAR2) IS
  BEGIN
    SELECT datei, soll INTO p_datei, p_soll
      FROM JSON_TABLE(l_manifest, '$.medien[*]'
             COLUMNS (id    VARCHAR2(10)   PATH '$.id',
                      datei VARCHAR2(400)  PATH '$.datei',
                      soll  VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
     WHERE id = p_id;
  END medium_von;

  PROCEDURE blob_frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END blob_frei;

  PROCEDURE blob_laden(p_datei VARCHAR2) IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_bf    BFILE := BFILENAME(c_dir, p_datei);
  BEGIN
    blob_frei(l_blob);
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    DBMS_LOB.FILECLOSE(l_bf);
  END blob_laden;

  -- Ausnahme eines Aufrufs als Text: 'OK' oder die ersten 9 Zeichen von SQLERRM
  FUNCTION ora(p_text VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_text = 'OK' THEN 'OK' ELSE SUBSTR(p_text, 1, 9) END;
  END ora;

  -- Wert eines Elements im comments-XML (Namensraum urn:ordx:medium:1)
  FUNCTION xml_wert(p_xml XMLTYPE, p_pfad VARCHAR2) RETURN VARCHAR2 IS
    l_x XMLTYPE := p_xml.extract(p_pfad || '/text()', 'xmlns:m="' || c_ns || '"');
  BEGIN
    RETURN CASE WHEN l_x IS NULL THEN NULL ELSE l_x.getStringVal() END;
  END xml_wert;

BEGIN
  -- Erwartung von set_properties je Fehlerfall und Typ ('OK' = keine Ausnahme)
  --        ORDAudio                      ORDVideo                      ORDDoc
  l_erw_a('F01') := 'ORA-20701'; l_erw_v('F01') := 'ORA-20701'; l_erw_d('F01') := 'ORA-20701';  -- leer
  l_erw_a('F02') := 'ORA-20704'; l_erw_v('F02') := 'ORA-20704'; l_erw_d('F02') := 'ORA-20704';  -- JPEG ohne EOI
  l_erw_a('F03') := 'ORA-20703'; l_erw_v('F03') := 'ORA-20703'; l_erw_d('F03') := 'OK';         -- PNG als .jpg
  l_erw_a('F04') := 'OK';        l_erw_v('F04') := 'ORA-20703'; l_erw_d('F04') := 'OK';         -- WAV als .mp3
  l_erw_a('F05') := 'ORA-20704'; l_erw_v('F05') := 'ORA-20704'; l_erw_d('F05') := 'ORA-20704';  -- PNG CRC
  l_erw_a('F06') := 'ORA-20702'; l_erw_v('F06') := 'ORA-20702'; l_erw_d('F06') := 'ORA-20702';  -- Zufallsbytes
  l_erw_a('F07') := 'OK';        l_erw_v('F07') := 'ORA-20703'; l_erw_d('F07') := 'OK';         -- AIFF ungerader Block
  l_erw_a('F08') := 'OK';        l_erw_v('F08') := 'ORA-20703'; l_erw_d('F08') := 'OK';         -- WAV abgeschnitten (Warnung)
  l_erw_a('F09') := 'ORA-20702'; l_erw_v('F09') := 'ORA-20702'; l_erw_d('F09') := 'ORA-20702';  -- Text als .pdf
  l_erw_a('F10') := 'ORA-20703'; l_erw_v('F10') := 'OK';        l_erw_d('F10') := 'OK';         -- AVI ohne Index (Warnung)
  l_erw_a('F11') := 'ORA-20704'; l_erw_v('F11') := 'ORA-20704'; l_erw_d('F11') := 'ORA-20704';  -- GIF nur Kopf
  l_erw_a('F12') := 'ORA-20704'; l_erw_v('F12') := 'ORA-20704'; l_erw_d('F12') := 'ORA-20704';  -- BMP falsche Hoehe
  l_erw_a('F13') := 'ORA-20703'; l_erw_v('F13') := 'ORA-20703'; l_erw_d('F13') := 'OK';         -- JPEG ohne Endung
  l_erw_a('F14') := 'ORA-20703'; l_erw_v('F14') := 'ORA-20703'; l_erw_d('F14') := 'OK';         -- Dublette
  l_erw_a('F15') := 'ORA-20703'; l_erw_v('F15') := 'ORA-20703'; l_erw_d('F15') := 'OK';         -- PDF ohne xref (Warnung)
  l_erw_a('F16') := 'ORA-20704'; l_erw_v('F16') := 'ORA-20704'; l_erw_d('F16') := 'ORA-20704';  -- MOV Verweis hinter Ende
  l_erw_a('F17') := 'ORA-20704'; l_erw_v('F17') := 'ORA-20704'; l_erw_d('F17') := 'ORA-20704';  -- AIFF ohne SSND
  l_erw_a('F18') := 'ORA-20704'; l_erw_v('F18') := 'ORA-20704'; l_erw_d('F18') := 'ORA-20704';  -- AU Versatz hinter Ende
  l_erw_a('F19') := 'ORA-20703'; l_erw_v('F19') := 'ORA-20703'; l_erw_d('F19') := 'OK';         -- XML kaputt (Warnung)

  BEGIN
    manifest_laden;
    SELECT JSON_VALUE(l_manifest, '$.version') INTO l_text FROM dual;
    medium_von('A01', l_a01, l_a01_soll);
    medium_von('V01', l_v01, l_v01_soll);
    medium_von('D01', l_d01, l_text2);
    medium_von('D09', l_d09, l_d09_soll);
    melde('AUDIO', 'manifest.json gelesen (Stand 3c)', ja(l_text >= '3c'),
          'Manifest ' || l_text || ', A01 = ' || l_a01 || ', V01 = ' || l_v01 ||
          CASE WHEN NOT ja(l_text >= '3c') THEN
            ' - Medien-Generator neu laufen lassen (Nachtrag 3c)' END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'manifest.json gelesen (Stand 3c)', FALSE, SQLERRM);
  END;

  -- =============================================================== AUDIO
  BEGIN
    l_audio := ordx.ordx_audio.init;
    melde('AUDIO', 'init: leerer lokaler Ton',
          ja(ordx.ordx_audio.is_local(l_audio) AND l_audio.format IS NULL AND l_audio.comments IS NULL
             AND ordx.ordx_audio.get_content_length(l_audio) = 0),
          'local=' || l_audio.source.local || ', Laenge ' || ordx.ordx_audio.get_content_length(l_audio));
    l_text := 'OK';
    BEGIN
      ordx.ordx_audio.set_properties(l_audio);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
    END;
    melde('AUDIO', 'set_properties auf leerem Ton (ORA-20701)', ja(l_text LIKE 'ORA-20701%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'init: leerer lokaler Ton', FALSE, SQLERRM);
  END;

  BEGIN
    l_audio := ordx.ordx_audio.init('file', 'ord_demo_medien', l_a01, TRUE);
    melde('AUDIO', 'init(FILE ..., set_properties => TRUE)',
          ja(a_abw(l_audio, l_a01_soll) IS NULL AND NOT ordx.ordx_audio.is_local(l_audio)
             AND ordx.ordx_audio.get_source(l_audio) = 'file://' || c_dir || '/' || l_a01),
          a_attr(l_audio) || ' ' || a_abw(l_audio, l_a01_soll));
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'init(FILE ..., set_properties => TRUE)', FALSE, SQLERRM);
  END;

  BEGIN
    blob_laden(l_a01);
    l_audio2 := ordx.ordx_audio.aus_blob(l_blob, 'a01.wav', TRUE);
    melde('AUDIO', 'aus_blob(BLOB, Name, set_properties => TRUE)',
          ja(a_abw(l_audio2, l_a01_soll) IS NULL AND ordx.ordx_audio.is_local(l_audio2)
             AND ordx.ordx_audio.get_source_name(l_audio2) = 'a01.wav'),
          a_attr(l_audio2) || ' ' || a_abw(l_audio2, l_a01_soll));
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'aus_blob(BLOB, Name, set_properties => TRUE)', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_audio.get_format(l_audio) || ' ' || ordx.ordx_audio.get_mime_type(l_audio) || ' ' ||
              ordx.ordx_audio.get_encoding(l_audio) || ' ' || ordx.ordx_audio.get_number_of_channels(l_audio) ||
              'ch ' || ordx.ordx_audio.get_sampling_rate(l_audio) || ' Hz ' ||
              ordx.ordx_audio.get_sample_size(l_audio) || ' Bit ' ||
              ordx.ordx_audio.get_compression_type(l_audio) || ' ' ||
              ordx.ordx_audio.get_audio_duration(l_audio) || ' s';
    melde('AUDIO', 'Lesemethoden get_*', ja(l_text = a_attr(l_audio)
          AND ordx.ordx_audio.get_content_length(l_audio) = TO_NUMBER(s(l_a01_soll, 'bytes'))), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'Lesemethoden get_*', FALSE, SQLERRM);
  END;

  BEGIN
    l_audio2 := l_audio;
    ordx.ordx_audio.set_update_time(l_audio2, DATE '2000-01-01');
    ordx.ordx_audio.set_description(l_audio2, 'Brandung am Westerhever Leuchtturm');
    l_n := CASE WHEN ordx.ordx_audio.get_update_time(l_audio2) > DATE '2000-01-01' THEN 1 ELSE 0 END;
    ordx.ordx_audio.set_known_attributes(l_audio2, l_audio.format, l_audio.encoding, l_audio.numberOfChannels,
                                         l_audio.samplingRate, l_audio.sampleSize, l_audio.compressionType,
                                         l_audio.audioDuration);
    l_text := CASE WHEN ordx.ordx_audio.check_properties(l_audio2) THEN 'TRUE' ELSE 'FALSE' END;
    ordx.ordx_audio.set_sampling_rate(l_audio2, 48000);
    l_text := l_text || '/' || CASE WHEN ordx.ordx_audio.check_properties(l_audio2) THEN 'TRUE' ELSE 'FALSE' END;
    melde('AUDIO', 'Setzmethoden: updateTime, set_known_attributes',
          ja(l_n = 1 AND l_text = 'TRUE/FALSE'
             AND ordx.ordx_audio.get_description(l_audio2) = 'Brandung am Westerhever Leuchtturm'),
          'updateTime neu: ' || l_n || ', check_properties passend/48000 Hz: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'Setzmethoden: updateTime, set_known_attributes', FALSE, SQLERRM);
  END;

  BEGIN
    l_audio2 := l_audio;
    l_text := 'keine Ausnahme';
    BEGIN
      ordx.ordx_audio.set_format(l_audio2, NULL);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_aufruf THEN
        l_text := SQLERRM;
    END;
    melde('AUDIO', 'set_format(NULL) wie Oracle (ORA-20707)', ja(l_text LIKE 'ORA-20707%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'set_format(NULL) wie Oracle (ORA-20707)', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT ordx.ordx_audio.check_properties_nr(l_audio) INTO l_n FROM dual;
    l_audio2 := l_audio;
    l_audio2.sampleSize := l_audio2.sampleSize + 8;
    SELECT ordx.ordx_audio.check_properties_nr(l_audio2) INTO l_n2 FROM dual;
    melde('AUDIO', 'check_properties_nr in SQL: 1, verfaelscht 0', ja(l_n = 1 AND l_n2 = 0),
          'passend ' || l_n || ', sampleSize + 8: ' || l_n2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'check_properties_nr in SQL: 1, verfaelscht 0', FALSE, SQLERRM);
  END;

  BEGIN
    l_clob := NULL;
    ordx.ordx_audio.get_all_attributes(l_audio, l_clob);
    l_text := DBMS_LOB.SUBSTR(l_clob, 4000, 1);
    l_text2 := 'fileFormat=' || s(l_a01_soll, 'format') || ', mimeType=' || s(l_a01_soll, 'mime') ||
               ', encoding=' || s(l_a01_soll, 'kompression') || ', numberOfChannels=' || s(l_a01_soll, 'kanaele') ||
               ', samplingRate=' || s(l_a01_soll, 'abtastrate') || ', sampleSize=' || s(l_a01_soll, 'bits') ||
               ', compressionType=' || s(l_a01_soll, 'kompression') || ', audioDuration=' || s(l_a01_soll, 'dauer_s');
    melde('AUDIO', 'get_all_attributes', ja(l_text = l_text2), l_text);
    DBMS_LOB.FREETEMPORARY(l_clob);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'get_all_attributes', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_audio.get_attribute(l_audio, 'SamplingRate') || ' Hz, dauer_ms ' ||
              ordx.ordx_audio.get_attribute(l_audio, 'dauer_ms') || ', metadaten ' ||
              ordx.ordx_audio.get_attribute(l_audio, 'metadaten') || ', unbekannt ' ||
              NVL(ordx.ordx_audio.get_attribute(l_audio, 'gibt_es_nicht'), 'NULL');
    melde('AUDIO', 'get_attribute: Oracle-Name und JSON-Schluessel',
          ja(ordx.ordx_audio.get_attribute(l_audio, 'SamplingRate') = s(l_a01_soll, 'abtastrate')
             AND ordx.ordx_audio.get_attribute(l_audio, 'dauer_ms') = s(l_a01_soll, 'dauer_ms')
             AND ordx.ordx_audio.get_attribute(l_audio, 'gibt_es_nicht') IS NULL), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'get_attribute: Oracle-Name und JSON-Schluessel', FALSE, SQLERRM);
  END;

  BEGIN
    l_blob2 := NULL;
    ordx.ordx_audio.get_content_in_lob(l_audio, l_blob2, l_mime, l_fmt);
    l_text := ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(l_blob2));
    melde('AUDIO', 'get_content_in_lob: Datei -> BLOB',
          ja(l_text = s(l_a01_soll, 'sha256') AND l_mime = l_audio.mimeType AND l_fmt = l_audio.format),
          DBMS_LOB.GETLENGTH(l_blob2) || ' Byte, ' || l_fmt || ', ' || l_mime || ', sha256 ' ||
          SUBSTR(l_text, 1, 12) || '...');
    blob_frei(l_blob2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'get_content_in_lob: Datei -> BLOB', FALSE, SQLERRM);
  END;

  -- comment-Methoden (bei Oracle seit 9.0.1 abgekuendigt, aber vorhanden)
  DECLARE
    l_menge INTEGER := 3;
    l_bf    BFILE := BFILENAME(c_dir, l_d01);
  BEGIN
    l_audio2 := l_audio;
    ordx.ordx_audio.delete_comments(l_audio2);
    ordx.ordx_audio.append_to_comments(l_audio2, 10, 'Brandung, ');
    ordx.ordx_audio.append_to_comments(l_audio2, 11, 'Westerhever');
    l_text := ordx.ordx_audio.get_comment_length(l_audio2) || ' Zeichen, "' ||
              ordx.ordx_audio.read_from_comments(l_audio2, 1, 8) || '" bei ' ||
              ordx.ordx_audio.locate_in_comments(l_audio2, 'Wester');
    melde('AUDIO', 'comments: append, read, locate, length',
          ja(ordx.ordx_audio.get_comment_length(l_audio2) = 21
             AND ordx.ordx_audio.read_from_comments(l_audio2, 1, 8) = 'Brandung'
             AND ordx.ordx_audio.locate_in_comments(l_audio2, 'Wester') = 11), l_text);

    ordx.ordx_audio.write_to_comments(l_audio2, 1, 8, 'BRANDUNG');
    ordx.ordx_audio.trim_comments(l_audio2, 8);
    ordx.ordx_audio.erase_from_comments(l_audio2, l_menge, 1);
    l_text := '"' || ordx.ordx_audio.read_from_comments(l_audio2, 1) || '", geloescht ' || l_menge;
    DBMS_LOB.CREATETEMPORARY(l_clob, TRUE);
    DBMS_LOB.WRITEAPPEND(l_clob, 8, '   NDUNG');
    l_n := ordx.ordx_audio.compare_comments(l_audio2, l_clob);
    DBMS_LOB.FREETEMPORARY(l_clob);
    l_clob := NULL;
    ordx.ordx_audio.copy_comments_out(l_audio2, l_clob, 8);
    melde('AUDIO', 'comments: write, trim, erase, compare, copy_out',
          ja(ordx.ordx_audio.read_from_comments(l_audio2, 1) = '   NDUNG' AND l_menge = 3 AND l_n = 0
             AND DBMS_LOB.SUBSTR(l_clob, 8, 1) = '   NDUNG'),
          l_text || ', compare ' || l_n || ', Kopie "' || DBMS_LOB.SUBSTR(l_clob, 8, 1) || '"');
    DBMS_LOB.FREETEMPORARY(l_clob);

    ordx.ordx_audio.load_comments_from_file(l_audio2, l_bf, DBMS_LOB.GETLENGTH(l_bf), 1, 9);
    l_n := ordx.ordx_audio.get_comment_length(l_audio2);
    l_text := l_n || ' Zeichen aus ' || l_d01 || ', Anfang "' ||
              REPLACE(ordx.ordx_audio.read_from_comments(l_audio2, 1, 30), CHR(10), ' ') || '"';
    ordx.ordx_audio.delete_comments(l_audio2);
    melde('AUDIO', 'comments: load_comments_from_file, delete',
          ja(l_n > 100 AND l_audio2.comments IS NULL AND ordx.ordx_audio.get_comment_length(l_audio2) = 0),
          l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'comments-Methoden', FALSE, SQLERRM);
  END;

  DECLARE
    l_raw RAW(100);
    l_erg RAW(100);
  BEGIN
    l_text := 'keine Ausnahme';
    BEGIN
      l_raw := ordx.ordx_audio.process_audio_command(l_audio, 'konvertieren', NULL, l_erg);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_nicht_unterstuetzt THEN
        l_text := SQLERRM;
    END;
    melde('AUDIO', 'process_audio_command (ORA-20706)', ja(l_text LIKE 'ORA-20706%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUDIO', 'process_audio_command (ORA-20706)', FALSE, SQLERRM);
  END;

  -- =============================================================== VIDEO
  BEGIN
    l_video := ordx.ordx_video.init;
    l_text := 'OK';
    BEGIN
      ordx.ordx_video.set_properties(l_video);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
    END;
    melde('VIDEO', 'init, set_properties auf leerem Film (ORA-20701)',
          ja(ordx.ordx_video.is_local(l_video) AND l_text LIKE 'ORA-20701%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'init, set_properties auf leerem Film (ORA-20701)', FALSE, SQLERRM);
  END;

  BEGIN
    l_video := ordx.ordx_video.init('file', 'ord_demo_medien', l_v01, TRUE);
    melde('VIDEO', 'init(FILE ..., set_properties => TRUE)',
          ja(v_abw(l_video, l_v01_soll) IS NULL), v_attr(l_video) || ' ' || v_abw(l_video, l_v01_soll));
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'init(FILE ..., set_properties => TRUE)', FALSE, SQLERRM);
  END;

  DECLARE
    l_b INTEGER;
    l_h INTEGER;
  BEGIN
    ordx.ordx_video.get_frame_size(l_video, l_b, l_h);
    l_text := ordx.ordx_video.get_format(l_video) || ' ' || l_b || 'x' || l_h || ' ' ||
              ordx.ordx_video.get_compression_type(l_video) || ' ' || ordx.ordx_video.get_frame_rate(l_video) ||
              ' B/s ' || ordx.ordx_video.get_number_of_frames(l_video) || ' Bilder ' ||
              ordx.ordx_video.get_video_duration(l_video) || ' s ' ||
              ordx.ordx_video.get_number_of_colors(l_video) || ' Farben ' ||
              NVL(TO_CHAR(ordx.ordx_video.get_frame_resolution(l_video)), '-') || ' dpi ' ||
              ordx.ordx_video.get_bit_rate(l_video) || ' bit/s';
    melde('VIDEO', 'Lesemethoden get_*, get_frame_size', ja(l_text = v_attr(l_video)), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'Lesemethoden get_*, get_frame_size', FALSE, SQLERRM);
  END;

  BEGIN
    l_video2 := l_video;
    ordx.ordx_video.set_known_attributes(l_video2, l_video.format, l_video.width, l_video.height,
                                         l_video.frameResolution, l_video.frameRate, l_video.videoDuration,
                                         l_video.numberOfFrames, l_video.compressionType,
                                         l_video.numberOfColors, l_video.bitRate);
    SELECT ordx.ordx_video.check_properties_nr(l_video2) INTO l_n FROM dual;
    ordx.ordx_video.set_bit_rate(l_video2, l_video.bitRate + 1);
    SELECT ordx.ordx_video.check_properties_nr(l_video2) INTO l_n2 FROM dual;
    l_text := 'keine Ausnahme';
    BEGIN
      ordx.ordx_video.set_frame_size(l_video2, NULL, 100);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_aufruf THEN
        l_text := SQLERRM;
    END;
    melde('VIDEO', 'set_known_attributes, check_properties_nr, NULL',
          ja(l_n = 1 AND l_n2 = 0 AND l_text LIKE 'ORA-20707%'),
          'passend ' || l_n || ', bitRate + 1: ' || l_n2 || ', set_frame_size(NULL): ' || SUBSTR(l_text, 1, 60));
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'set_known_attributes, check_properties_nr, NULL', FALSE, SQLERRM);
  END;

  BEGIN
    l_clob := NULL;
    ordx.ordx_video.get_all_attributes(l_video, l_clob);
    l_text := DBMS_LOB.SUBSTR(l_clob, 4000, 1);
    l_text2 := 'width=' || s(l_v01_soll, 'breite') || ', height=' || s(l_v01_soll, 'hoehe') ||
               ', format=' || s(l_v01_soll, 'format') || ', frameResolution=' || s(l_v01_soll, 'aufloesung') ||
               ', frameRate=' || s(l_v01_soll, 'bildrate') || ', videoDuration=' || s(l_v01_soll, 'dauer_s') ||
               ', numberOfFrames=' || s(l_v01_soll, 'einzelbilder') ||
               ', compressionType=' || s(l_v01_soll, 'kompression') ||
               ', numberOfColors=' || s(l_v01_soll, 'farben') || ', bitRate=' || s(l_v01_soll, 'bitrate');
    melde('VIDEO', 'get_all_attributes', ja(l_text = l_text2), l_text);
    DBMS_LOB.FREETEMPORARY(l_clob);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'get_all_attributes', FALSE, SQLERRM);
  END;

  DECLARE
    l_p31      VARCHAR2(400);
    l_p31_soll VARCHAR2(4000);
  BEGIN
    medium_von('P31', l_p31, l_p31_soll);
    l_video2 := ordx.ordx_video.init('file', c_dir, l_p31);
    l_text := ordx.ordx_video.get_attribute(l_video2, 'FrameRate') || ' B/s, genau ' ||
              ordx.ordx_video.get_attribute(l_video2, 'bildrate_genau') || ', ' ||
              ordx.ordx_video.get_attribute(l_video2, 'dauer_ms') || ' ms';
    melde('VIDEO', 'get_attribute: Bildrate 29,97 (P31)',
          ja(ordx.ordx_video.get_attribute(l_video2, 'FrameRate') = s(l_p31_soll, 'bildrate')
             AND ordx.ordx_video.get_attribute(l_video2, 'bildrate_genau') = s(l_p31_soll, 'bildrate_genau')),
          l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'get_attribute: Bildrate 29,97 (P31)', FALSE, SQLERRM);
  END;

  -- Einzelbilder
  DECLARE
    l_bild ORDSYS.ORDImage;
  BEGIN
    l_blob2 := ordx.ordx_video.einzelbild(l_video, 1);
    l_bild := ordx.ordx_image.aus_blob(l_blob2, 'v01_bild1.jpg', TRUE);
    melde('VIDEO', 'einzelbild 1 (MJPG) -> ordx_image',
          ja(l_bild.fileFormat = 'JFIF' AND l_bild.width = l_video.width AND l_bild.height = l_video.height),
          l_bild.fileFormat || ' ' || l_bild.width || 'x' || l_bild.height || ', ' ||
          DBMS_LOB.GETLENGTH(l_blob2) || ' Byte');
    blob_frei(l_blob2);
    l_blob2 := ordx.ordx_video.einzelbild(l_video, l_video.numberOfFrames);
    melde('VIDEO', 'einzelbild ' || l_video.numberOfFrames || ' (letztes)',
          ja(DBMS_LOB.GETLENGTH(l_blob2) > 0), DBMS_LOB.GETLENGTH(l_blob2) || ' Byte');
    blob_frei(l_blob2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'einzelbild', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := NULL;
    FOR i IN 1 .. 3 LOOP
      l_n := CASE i WHEN 1 THEN 0 WHEN 2 THEN l_video.numberOfFrames + 1 ELSE 1.5 END;
      BEGIN
        l_blob2 := ordx.ordx_video.einzelbild(l_video, l_n);
        l_text := l_text || l_n || ': keine Ausnahme; ';
        blob_frei(l_blob2);
      EXCEPTION
        WHEN ordx.ordx_fehler.e_aufruf THEN
          l_text := l_text || SUBSTR(SQLERRM, 1, 70) || '; ';
      END;
    END LOOP;
    l_blob2 := ordx.ordx_video.einzelbild(l_video, 0, l_json);
    melde('VIDEO', 'einzelbild 0, n+1, 1.5 (ORA-20707)',
          ja(REGEXP_COUNT(l_text, 'ORA-20707') = 3 AND l_blob2 IS NULL AND feld(l_json, 'fehlernummer') = '20707'),
          l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'einzelbild 0, n+1, 1.5 (ORA-20707)', FALSE, SQLERRM);
  END;

  -- Einzelbild als BMP: dieselben Pixel wie die Pixel-Pruefsumme des Films
  FOR m IN (SELECT id, datei, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id    VARCHAR2(10)   PATH '$.id',
                              art   VARCHAR2(10)   PATH '$.art',
                              datei VARCHAR2(400)  PATH '$.datei',
                              pixel VARCHAR2(64)   PATH '$.soll.pixel_sha256',
                              soll  VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
             WHERE art = 'VIDEO' AND pixel IS NOT NULL) LOOP
    BEGIN
      l_video2 := ordx.ordx_video.init('FILE', c_dir, m.datei);
      l_blob2 := ordx.ordx_video.einzelbild(l_video2, 1);
      l_json := ordx.ordx_image.pruefen(ordx.ordx_image.aus_blob(l_blob2, 'bild1.bmp'));
      melde('VIDEO', 'einzelbild 1 als BMP = pixel_sha256 (' || m.id || ')',
            ja(feld(l_json, 'format') = 'BMPF' AND feld(l_json, 'pixel_sha256') = s(m.soll, 'pixel_sha256')),
            feld(l_json, 'format') || ' ' || feld(l_json, 'breite') || 'x' || feld(l_json, 'hoehe') || ' ' ||
            feld(l_json, 'inhaltsformat') || ', Pixel ' || SUBSTR(feld(l_json, 'pixel_sha256'), 1, 12) || '...');
      blob_frei(l_blob2);
    EXCEPTION
      WHEN OTHERS THEN
        melde('VIDEO', 'einzelbild 1 als BMP (' || m.id || ')', FALSE, SQLERRM);
    END;
  END LOOP;

  DECLARE
    l_p36      VARCHAR2(400);
    l_p36_soll VARCHAR2(4000);
  BEGIN
    medium_von('P36', l_p36, l_p36_soll);
    blob_laden(l_p36);
    l_video2 := ordx.ordx_video.aus_blob(l_blob, 'p36.mp4', TRUE);
    l_blob2 := ordx.ordx_video.einzelbild(l_video2, l_video2.numberOfFrames);
    melde('VIDEO', 'BLOB-Quelle: MP4, letztes Einzelbild (P36)',
          ja(v_abw(l_video2, l_p36_soll) IS NULL AND DBMS_LOB.GETLENGTH(l_blob2) > 0),
          v_attr(l_video2) || ', Bild ' || DBMS_LOB.GETLENGTH(l_blob2) || ' Byte ' || v_abw(l_video2, l_p36_soll));
    blob_frei(l_blob2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'BLOB-Quelle: MP4, letztes Einzelbild (P36)', FALSE, SQLERRM);
  END;

  DECLARE
    l_raw RAW(100);
    l_erg RAW(100);
  BEGIN
    l_video2 := l_video;
    ordx.ordx_video.append_to_comments(l_video2, 9, 'Leuchtfeu');
    l_text := 'keine Ausnahme';
    BEGIN
      l_raw := ordx.ordx_video.process_video_command(l_video2, 'schneiden', NULL, l_erg);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_nicht_unterstuetzt THEN
        l_text := SQLERRM;
    END;
    melde('VIDEO', 'comments, process_video_command (ORA-20706)',
          ja(ordx.ordx_video.get_comment_length(l_video2) = 9 AND l_text LIKE 'ORA-20706%'), l_text);
    ordx.ordx_video.delete_comments(l_video2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VIDEO', 'comments, process_video_command (ORA-20706)', FALSE, SQLERRM);
  END;

  -- ================================================================= DOK
  BEGIN
    l_doc := ordx.ordx_doc.init;
    l_text := 'OK';
    BEGIN
      ordx.ordx_doc.set_properties(l_doc);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
    END;
    melde('DOK', 'set_properties auf leerem Dokument (ORA-20701)',
          ja(ordx.ordx_doc.is_local(l_doc) AND l_text LIKE 'ORA-20701%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('DOK', 'set_properties auf leerem Dokument (ORA-20701)', FALSE, SQLERRM);
  END;

  BEGIN
    l_doc := ordx.ordx_doc.init('file', 'ord_demo_medien', l_d09, TRUE);
    l_text := ordx.ordx_doc.get_format(l_doc) || ' ' || ordx.ordx_doc.get_mime_type(l_doc) || ' ' ||
              l_doc.contentLength || ' Byte';
    melde('DOK', 'init(FILE ..., set_properties => TRUE) PDF',
          ja(l_doc.format = s(l_d09_soll, 'format') AND l_doc.mimeType = s(l_d09_soll, 'mime')
             AND l_doc.contentLength = TO_NUMBER(s(l_d09_soll, 'bytes'))
             AND ordx.ordx_doc.get_content_length(l_doc) = l_doc.contentLength), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('DOK', 'init(FILE ..., set_properties => TRUE) PDF', FALSE, SQLERRM);
  END;

  DECLARE
    l_doc2 ORDSYS.ORDDoc;
    l_raw  RAW(100);
    l_erg  RAW(100);
  BEGIN
    l_doc2 := l_doc;
    ordx.ordx_doc.set_update_time(l_doc2, DATE '2000-01-01');
    ordx.ordx_doc.set_format(l_doc2, 'PDF');
    l_n := CASE WHEN ordx.ordx_doc.get_update_time(l_doc2) > DATE '2000-01-01' THEN 1 ELSE 0 END;
    l_text := 'keine Ausnahme';
    BEGIN
      ordx.ordx_doc.set_format(l_doc2, NULL);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_aufruf THEN
        l_text := SQLERRM;
    END;
    l_text2 := 'keine Ausnahme';
    BEGIN
      l_raw := ordx.ordx_doc.process_source_command(l_doc2, 'lesen', NULL, l_erg);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_nicht_unterstuetzt THEN
        l_text2 := SQLERRM;
    END;
    melde('DOK', 'set_format, process_source_command (ORA-20706)',
          ja(l_n = 1 AND l_text LIKE 'ORA-20707%' AND l_text2 LIKE 'ORA-20706%'),
          'updateTime neu: ' || l_n || ', ' || SUBSTR(l_text, 1, 50) || ', ' || SUBSTR(l_text2, 1, 50));
    l_blob2 := NULL;
    ordx.ordx_doc.get_content_in_lob(l_doc, l_blob2, l_mime, l_fmt);
    l_text := ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(l_blob2));
    melde('DOK', 'get_content_in_lob', ja(l_text = s(l_d09_soll, 'sha256') AND l_fmt = 'PDF'),
          DBMS_LOB.GETLENGTH(l_blob2) || ' Byte, ' || l_fmt || ', ' || l_mime);
    blob_frei(l_blob2);
    l_json := ordx.ordx_doc.pruefen(l_doc);
    melde('DOK', 'pruefen: PDF mit Seiten und Pruefsumme',
          ja(feld(l_json, 'status') = 'OK' AND feld(l_json, 'sha256') = s(l_d09_soll, 'sha256')
             AND feld(l_json, 'seiten') = s(l_d09_soll, 'seiten')),
          feld(l_json, 'status') || ' ' || feld(l_json, 'seiten') || ' Seiten, PDF ' ||
          feld(l_json, 'pdf_version') || ', sha256 ' || SUBSTR(feld(l_json, 'sha256'), 1, 12) || '...');
  EXCEPTION
    WHEN OTHERS THEN
      melde('DOK', 'Setzmethoden, get_content_in_lob, pruefen', FALSE, SQLERRM);
  END;

  -- ================================================================= XML
  BEGIN
    l_audio := ordx.ordx_audio.init('file', c_dir, l_a01);
    ordx.ordx_audio.set_properties(l_audio, TRUE);
    l_xml := XMLTYPE(l_audio.comments);
    SELECT XMLCAST(XMLQUERY('declare namespace m = "urn:ordx:medium:1"; count($d/m:medium/m:metadaten/m:feld)'
                            PASSING l_xml AS "d" RETURNING CONTENT) AS NUMBER)
      INTO l_n2 FROM dual;
    l_text := l_xml.getRootElement() || ' ' || l_xml.getNamespace() || ', format ' ||
              xml_wert(l_xml, '/m:medium/m:format') || ', ' || l_n2 || ' Metadatenfelder, ' ||
              DBMS_LOB.GETLENGTH(l_audio.comments) || ' Zeichen';
    melde('XML', 'ORDAudio: comments als XML (A01)',
          ja(l_xml.getRootElement() = 'medium' AND l_xml.getNamespace() = c_ns
             AND xml_wert(l_xml, '/m:medium/m:format') = 'WAVE' AND l_n2 > 0), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('XML', 'ORDAudio: comments als XML (A01)', FALSE, SQLERRM);
  END;

  DECLARE
    l_f17      VARCHAR2(400);
    l_f17_soll VARCHAR2(4000);
  BEGIN
    l_n := DBMS_LOB.GETLENGTH(l_audio.comments);
    ordx.ordx_audio.set_properties(l_audio);
    l_n2 := DBMS_LOB.GETLENGTH(l_audio.comments);
    medium_von('F17', l_f17, l_f17_soll);
    l_audio2 := l_audio;
    ordx.ordx_audio.set_source(l_audio2, 'file', c_dir, l_f17);
    ordx.ordx_audio.set_properties(l_audio2, TRUE, l_json);
    melde('XML', 'comments bleibt: ohne p_set_comments, bei FEHLER',
          ja(l_n2 = l_n AND feld(l_json, 'status') = 'FEHLER' AND l_audio2.format = 'WAVE'
             AND DBMS_LOB.GETLENGTH(l_audio2.comments) = l_n),
          l_n || ' Zeichen, danach ' || l_n2 || '; F17: ' || feld(l_json, 'fehlertext') ||
          ', format bleibt ' || l_audio2.format);
  EXCEPTION
    WHEN OTHERS THEN
      melde('XML', 'comments bleibt: ohne p_set_comments, bei FEHLER', FALSE, SQLERRM);
  END;

  BEGIN
    l_video := ordx.ordx_video.init('file', c_dir, l_v01);
    ordx.ordx_video.set_properties(l_video, TRUE);
    l_xml := XMLTYPE(l_video.comments);
    l_text := xml_wert(l_xml, '/m:medium/m:format') || ', bildrate ' ||
              xml_wert(l_xml, '/m:medium/m:eigenschaften/m:eigenschaft[@name="bildrate"]') || ', ton ' ||
              xml_wert(l_xml, '/m:medium/m:eigenschaften/m:eigenschaft[@name="ton_kompression"]');
    melde('XML', 'ORDVideo: comments als XML (V01)',
          ja(xml_wert(l_xml, '/m:medium/m:format') = 'AVI'
             AND xml_wert(l_xml, '/m:medium/m:eigenschaften/m:eigenschaft[@name="bildrate"]') = s(l_v01_soll, 'bildrate')),
          l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('XML', 'ORDVideo: comments als XML (V01)', FALSE, SQLERRM);
  END;

  BEGIN
    l_doc := ordx.ordx_doc.init('file', c_dir, l_d09);
    ordx.ordx_doc.set_properties(l_doc, TRUE);
    l_xml := XMLTYPE(l_doc.comments);
    l_text := xml_wert(l_xml, '/m:medium/m:metadaten[@quelle="PDF-INFO"]/m:feld[@id="Title"]');
    melde('XML', 'ORDDoc: PDF-Infoverzeichnis in comments (D09)',
          ja(l_text IS NOT NULL AND xml_wert(l_xml, '/m:medium/m:format') = 'PDF'), 'Title: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('XML', 'ORDDoc: PDF-Infoverzeichnis in comments (D09)', FALSE, SQLERRM);
  END;

  DECLARE
    l_p42      VARCHAR2(400);
    l_p42_soll VARCHAR2(4000);
  BEGIN
    medium_von('P42', l_p42, l_p42_soll);
    l_doc := ordx.ordx_doc.init('file', c_dir, l_p42);
    ordx.ordx_doc.set_properties(l_doc, TRUE);
    l_xml := XMLTYPE(l_doc.comments);
    l_text := xml_wert(l_xml, '/m:medium/m:eigenschaften/m:eigenschaft[@name="sprache"]');
    l_text2 := xml_wert(l_xml, '/m:medium/m:eigenschaften/m:eigenschaft[@name="zeichensatz"]');
    melde('XML', 'ORDDoc: RTF mit Sprache und Zeichensatz (P42)',
          ja(l_text = s(l_p42_soll, 'sprache') AND l_text2 = s(l_p42_soll, 'zeichensatz')),
          'sprache ' || l_text || ', zeichensatz ' || l_text2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('XML', 'ORDDoc: RTF mit Sprache und Zeichensatz (P42)', FALSE, SQLERRM);
  END;

  -- ============================================================ EIGENSCH
  l_anzahl := 0;
  l_gut := 0;
  l_t0 := SYSTIMESTAMP;
  FOR m IN (SELECT id, datei, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              art        VARCHAR2(10)   PATH '$.art',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall',
                              soll       VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
             WHERE art = 'AUDIO' AND fehlerfall = 'false') LOOP
    l_anzahl := l_anzahl + 1;
    BEGIN
      l_audio := ordx.ordx_audio.init('FILE', c_dir, m.datei);
      ordx.ordx_audio.set_properties(l_audio);
      l_text := a_abw(l_audio, m.soll);
      IF l_text IS NULL AND NOT ordx.ordx_audio.check_properties(l_audio) THEN
        l_text := 'check_properties FALSE';
      END IF;
      IF l_text IS NULL THEN
        l_gut := l_gut + 1;
      END IF;
      melde('EIGENSCH', m.id || ' ' || kurzname(m.datei), l_text IS NULL,
            CASE WHEN l_text IS NULL THEN a_attr(l_audio) ELSE 'ABWEICHUNG ' || l_text END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('EIGENSCH', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;
  melde('EIGENSCH', 'ORDAudio.set_properties: ' || l_gut || ' von ' || l_anzahl, ja(l_anzahl = 25 AND
        l_gut = l_anzahl), 'je set_properties + check_properties, ' || ms_seit(l_t0) || ' ms');

  l_anzahl := 0;
  l_gut := 0;
  l_t0 := SYSTIMESTAMP;
  FOR m IN (SELECT id, datei, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              art        VARCHAR2(10)   PATH '$.art',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall',
                              soll       VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
             WHERE art = 'VIDEO' AND fehlerfall = 'false') LOOP
    l_anzahl := l_anzahl + 1;
    BEGIN
      l_video := ordx.ordx_video.init('FILE', c_dir, m.datei);
      ordx.ordx_video.set_properties(l_video);
      l_text := v_abw(l_video, m.soll);
      IF l_text IS NULL AND NOT ordx.ordx_video.check_properties(l_video) THEN
        l_text := 'check_properties FALSE';
      END IF;
      IF l_text IS NULL THEN
        l_gut := l_gut + 1;
      END IF;
      melde('EIGENSCH', m.id || ' ' || kurzname(m.datei), l_text IS NULL,
            CASE WHEN l_text IS NULL THEN v_attr(l_video) ELSE 'ABWEICHUNG ' || l_text END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('EIGENSCH', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;
  melde('EIGENSCH', 'ORDVideo.set_properties: ' || l_gut || ' von ' || l_anzahl, ja(l_anzahl = 12 AND
        l_gut = l_anzahl), 'je set_properties + check_properties, ' || ms_seit(l_t0) || ' ms');

  -- ORDDoc auf alle Medien: nur Abweichungen einzeln melden
  l_anzahl := 0;
  l_gut := 0;
  l_t0 := SYSTIMESTAMP;
  FOR m IN (SELECT id, datei, fehlerfall, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall',
                              soll       VARCHAR2(4000) FORMAT JSON PATH '$.soll'))) LOOP
    l_anzahl := l_anzahl + 1;
    BEGIN
      l_doc := ordx.ordx_doc.init('FILE', c_dir, m.datei);
      l_text := 'OK';
      BEGIN
        ordx.ordx_doc.set_properties(l_doc);
      EXCEPTION
        WHEN OTHERS THEN
          l_text := SQLERRM;
      END;
      IF m.fehlerfall = 'true' THEN
        l_text2 := CASE WHEN ora(l_text) = l_erw_d(m.id) THEN NULL
                        ELSE 'erwartet ' || l_erw_d(m.id) || ', ist ' || SUBSTR(l_text, 1, 120) END;
      ELSIF l_text <> 'OK' THEN
        l_text2 := SUBSTR(l_text, 1, 200);
      ELSIF NOT ja(gleich(l_doc.format, s(m.soll, 'format')) AND gleich(l_doc.mimeType, s(m.soll, 'mime'))
                   AND gleich(TO_CHAR(l_doc.contentLength), s(m.soll, 'bytes'))) THEN
        l_text2 := 'soll ' || s(m.soll, 'format') || ' ' || s(m.soll, 'mime') || ' ' || s(m.soll, 'bytes') ||
                   ', ist ' || l_doc.format || ' ' || l_doc.mimeType || ' ' || l_doc.contentLength;
      ELSE
        l_text2 := NULL;
      END IF;
      IF l_text2 IS NULL THEN
        l_gut := l_gut + 1;
      ELSE
        melde('EIGENSCH', 'ORDDoc ' || m.id || ' ' || kurzname(m.datei), FALSE, 'ABWEICHUNG ' || l_text2);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        melde('EIGENSCH', 'ORDDoc ' || m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;
  melde('EIGENSCH', 'ORDDoc.set_properties: ' || l_gut || ' von ' || l_anzahl || ' Medien',
        ja(l_anzahl = 134 AND l_gut = l_anzahl),
        'alle Arten, Fehlerfaelle mit erwarteter ORA-Nummer, ' || ms_seit(l_t0) || ' ms');

  -- ============================================================== FEHLER
  FOR m IN (SELECT id, datei
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall'))
             WHERE fehlerfall = 'true') LOOP
    BEGIN
      l_audio := ordx.ordx_audio.init('FILE', c_dir, m.datei);
      l_text := 'OK';
      BEGIN
        ordx.ordx_audio.set_properties(l_audio);
      EXCEPTION
        WHEN OTHERS THEN
          l_text := SQLERRM;
      END;
      -- Status der Ton-Analyse merken, bevor ORDVideo das letzte Ergebnis ueberschreibt
      l_fmt := CASE WHEN l_text = 'OK' THEN ordx.ordx_fehler.status(ordx.ordx_format.letztes_ergebnis) END;
      l_video := ordx.ordx_video.init('FILE', c_dir, m.datei);
      l_text2 := 'OK';
      BEGIN
        ordx.ordx_video.set_properties(l_video);
      EXCEPTION
        WHEN OTHERS THEN
          l_text2 := SQLERRM;
      END;
      melde('FEHLER', m.id || ' ' || kurzname(m.datei),
            ja(ora(l_text) = l_erw_a(m.id) AND ora(l_text2) = l_erw_v(m.id)),
            'ORDAudio ' || ora(l_text) ||
            CASE WHEN ora(l_text) <> l_erw_a(m.id) THEN ' (erwartet ' || l_erw_a(m.id) || ')' END ||
            CASE WHEN l_text = 'OK' THEN ' (' || l_fmt || ')' END ||
            ', ORDVideo ' || ora(l_text2) ||
            CASE WHEN ora(l_text2) <> l_erw_v(m.id) THEN ' (erwartet ' || l_erw_v(m.id) || ')' END ||
            ' - ' || SUBSTR(CASE WHEN l_text <> 'OK' THEN l_text ELSE l_text2 END, 12, 110));
    EXCEPTION
      WHEN OTHERS THEN
        melde('FEHLER', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;

  DECLARE
    l_f18      VARCHAR2(400);
    l_f18_soll VARCHAR2(4000);
  BEGIN
    medium_von('F18', l_f18, l_f18_soll);
    l_audio := ordx.ordx_audio.init('FILE', c_dir, l_f18);
    ordx.ordx_audio.set_properties(l_audio, l_json);
    melde('FEHLER', 'set_properties mit p_ergebnis wirft nicht (F18)',
          ja(feld(l_json, 'status') = 'FEHLER' AND feld(l_json, 'fehlernummer') = '20704'
             AND l_audio.format IS NULL),
          feld(l_json, 'fehlertext'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'set_properties mit p_ergebnis wirft nicht (F18)', FALSE, SQLERRM);
  END;

  -- ================================================================ VOLL
  l_anzahl := 0;
  l_gut := 0;
  l_summen := 0;
  l_t0 := SYSTIMESTAMP;
  FOR m IN (SELECT id, art, datei, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              art        VARCHAR2(10)   PATH '$.art',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall',
                              soll       VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
             WHERE art IN ('AUDIO', 'VIDEO', 'DOKUMENT') AND fehlerfall = 'false'
             ORDER BY CASE art WHEN 'AUDIO' THEN 1 WHEN 'VIDEO' THEN 2 ELSE 3 END, id) LOOP
    l_anzahl := l_anzahl + 1;
    DECLARE
      l_start  TIMESTAMP := SYSTIMESTAMP;
      l_status VARCHAR2(10) := NVL(s(m.soll, 'erwartung_voll'), 'OK');
      l_abw    VARCHAR2(2000);
      l_treffer PLS_INTEGER := 0;

      PROCEDURE summe(p_name VARCHAR2) IS
      BEGIN
        IF s(m.soll, p_name) IS NOT NULL THEN
          IF ja(feld(l_json, p_name) = s(m.soll, p_name)) THEN
            l_treffer := l_treffer + CASE WHEN p_name = 'sha256' THEN 0 ELSE 1 END;
          ELSE
            l_abw := l_abw || p_name || ' soll ' || SUBSTR(s(m.soll, p_name), 1, 12) || ' ist ' ||
                     NVL(SUBSTR(feld(l_json, p_name), 1, 12), 'null') || '; ';
          END IF;
        END IF;
      END summe;
    BEGIN
      IF m.art = 'AUDIO' THEN
        l_json := ordx.ordx_audio.pruefen(ordx.ordx_audio.init('FILE', c_dir, m.datei));
      ELSIF m.art = 'VIDEO' THEN
        l_json := ordx.ordx_video.pruefen(ordx.ordx_video.init('FILE', c_dir, m.datei));
      ELSE
        l_json := ordx.ordx_doc.pruefen(ordx.ordx_doc.init('FILE', c_dir, m.datei));
      END IF;
      IF NOT ja(feld(l_json, 'status') = l_status) THEN
        l_abw := 'status soll ' || l_status || ' ist ' || feld(l_json, 'status') || ' ' ||
                 SUBSTR(feld(l_json, 'befunde'), 1, 200) || '; ';
      END IF;
      summe('sha256');
      summe('ton_sha256');
      summe('pixel_sha256');
      IF l_abw IS NULL THEN
        l_gut := l_gut + 1;
      END IF;
      l_summen := l_summen + l_treffer;
      melde('VOLL', m.id || ' ' || kurzname(m.datei), l_abw IS NULL,
            CASE WHEN l_abw IS NULL
                 THEN feld(l_json, 'status') ||
                      CASE WHEN s(m.soll, 'ton_sha256') IS NOT NULL
                           THEN ' Ton ' || SUBSTR(feld(l_json, 'ton_sha256'), 1, 12) || '... = Soll' END ||
                      CASE WHEN s(m.soll, 'pixel_sha256') IS NOT NULL
                           THEN ' Pixel ' || SUBSTR(feld(l_json, 'pixel_sha256'), 1, 12) || '... = Soll' END ||
                      CASE WHEN m.art = 'VIDEO' THEN ', ' || feld(l_json, 'einzelbilder') || ' Bilder dekodiert' END ||
                      CASE WHEN l_status <> 'OK' THEN ' (erwartet: ' || SUBSTR(feld(l_json, 'befunde'), 1, 120) || ')' END
                 ELSE 'ABWEICHUNG ' || l_abw END || ', ' || ms_seit(l_start) || ' ms');
    EXCEPTION
      WHEN OTHERS THEN
        melde('VOLL', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;
  melde('VOLL', 'Volle Pruefung: ' || l_gut || ' von ' || l_anzahl || ' Medien',
        ja(l_anzahl = 53 AND l_gut = l_anzahl),
        l_summen || ' Ton- und Pixel-Pruefsummen gleich, ' || ms_seit(l_t0) || ' ms');

  BEGIN
    blob_laden(l_a01);
    l_t0 := SYSTIMESTAMP;
    l_json := ordx.ordx_audio.pruefen(ordx.ordx_audio.aus_blob(l_blob, 'a01.wav'));
    melde('VOLL', 'BLOB-Quelle: Ton-Pruefsumme (A01)',
          ja(feld(l_json, 'ton_sha256') = s(l_a01_soll, 'ton_sha256')),
          feld(l_json, 'status') || ' ' || SUBSTR(feld(l_json, 'ton_sha256'), 1, 12) || '..., ' ||
          feld(l_json, 'ton_bytes') || ' Byte Abtastwerte, ' || ms_seit(l_t0) || ' ms');
  EXCEPTION
    WHEN OTHERS THEN
      melde('VOLL', 'BLOB-Quelle: Ton-Pruefsumme (A01)', FALSE, SQLERRM);
  END;

  -- ============================================================== UMFANG
  -- Methode m von ORDSYS.T gilt als vorhanden, wenn das ORDX-Paket eine
  -- Prozedur gleichen Namens ohne Unterstriche hat (getContentLength = get_content_length)
  FOR i IN 1 .. 3 LOOP
    DECLARE
      l_typ   VARCHAR2(30) := CASE i WHEN 1 THEN 'ORDAUDIO' WHEN 2 THEN 'ORDVIDEO' ELSE 'ORDDOC' END;
      l_paket VARCHAR2(30) := CASE i WHEN 1 THEN 'ORDX_AUDIO' WHEN 2 THEN 'ORDX_VIDEO' ELSE 'ORDX_DOC' END;
    BEGIN
      SELECT COUNT(*), NVL(SUM(CASE WHEN treffer > 0 THEN 1 ELSE 0 END), 0),
             LISTAGG(CASE WHEN treffer = 0 THEN method_name END, ', ') WITHIN GROUP (ORDER BY method_name)
        INTO l_n, l_n2, l_text
        FROM (SELECT m.method_name,
                     (SELECT COUNT(*)
                        FROM all_procedures p
                       WHERE p.owner = 'ORDX'
                         AND p.object_name = l_paket
                         AND REPLACE(p.procedure_name, '_') = m.method_name) AS treffer
                FROM (SELECT DISTINCT method_name
                        FROM all_type_methods
                       WHERE owner = 'ORDSYS'
                         AND type_name = l_typ
                         AND method_name <> l_typ) m);
      melde('UMFANG', l_typ || ': ' || l_n2 || ' von ' || l_n || ' Methoden in ' || l_paket, NULL,
            CASE WHEN l_n = 0 THEN 'ALL_TYPE_METHODS zeigt keine Methoden'
                 WHEN l_text IS NULL THEN 'alle vorhanden'
                 ELSE 'fehlen: ' || l_text END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('UMFANG', l_typ, NULL, SQLERRM);
    END;
  END LOOP;

  -- ============================================================== SCHEMA
  BEGIN
    SELECT COUNT(*), LISTAGG(schema_url, ', ') WITHIN GROUP (ORDER BY schema_url)
      INTO l_n, l_text
      FROM (SELECT DISTINCT schema_url FROM all_xml_schemas WHERE owner = 'ORDSYS');
    melde('SCHEMA', 'XML-Schemata von ORDSYS in XML DB', NULL,
          l_n || ' Schemata' || CASE WHEN l_n > 0 THEN ': ' || SUBSTR(l_text, 1, 2800) END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'XML-Schemata von ORDSYS in XML DB', NULL, SQLERRM);
  END;

  -- ============================================================ ABSCHLUSS
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 94 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  blob_frei(l_blob);
  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
END;
/
