-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 93: Selbsttest Bilder (ORDX_IMAGE) als ORD_DEMO (Stand 3c)
--
-- API      ORDX_IMAGE: init, aus_blob, Lese- und Setzmethoden, delete_content,
--          check_properties in SQL
-- EIGENSCH set_properties auf alle Bilder des Manifests (Archiv und Pruefbilder)
--          ueber FILE-Quellen: Attribute wie im Soll, check_properties TRUE;
--          ein verfaelschtes Attribut ergibt FALSE
-- FEHLER   set_properties auf die Fehlerfaelle: erwartete ORA-Nummer oder
--          Warnung; die Variante mit p_ergebnis wirft nicht
-- PIXEL    volle Pruefung (ordx_image.pruefen): alle Bilder dekodieren, die
--          Pixel-Pruefsumme der verlustfreien mit dem Soll vergleichen; dazu
--          einmal ueber eine BLOB-Quelle. Die Zeit des ersten Laufs steht im
--          Protokoll - beim zweiten Lauf ist der Java-Code uebersetzt (JIT).
--
-- Nur lesend, aendert nichts in der Datenbank.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 93 Selbsttest Stufe 3b/3c: Bilder (ORDX_IMAGE) ===
DECLARE
  c_sep      CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir      CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';

  TYPE t_ora IS TABLE OF VARCHAR2(20) INDEX BY VARCHAR2(10);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;

  l_manifest CLOB;
  l_erwartet t_ora;
  l_bild     ORDSYS.ORDImage;
  l_bild2    ORDSYS.ORDImage;
  l_blob     BLOB;
  l_json     VARCHAR2(32767);
  l_text     VARCHAR2(4000);
  l_n        NUMBER;
  l_t0       TIMESTAMP;
  l_p12      VARCHAR2(400);
  l_p12_soll VARCHAR2(4000);

  -- Zaehler je Abschnitt
  l_anzahl   PLS_INTEGER;
  l_gut      PLS_INTEGER;
  l_pixel    PLS_INTEGER;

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

  FUNCTION attribute(p ORDSYS.ORDImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN p.width || 'x' || p.height || ' ' || p.fileFormat || ' ' || p.contentFormat || ' ' ||
           p.compressionFormat || ' ' || p.mimeType || ' ' || p.contentLength || ' Byte';
  END attribute;

  -- Vergleich der Attribute mit dem Soll aus dem Manifest; NULL = gleich
  FUNCTION abweichung(p ORDSYS.ORDImage, p_soll VARCHAR2) RETURN VARCHAR2 IS
    s JSON_OBJECT_T := JSON_OBJECT_T.parse(p_soll);
    a VARCHAR2(2000);
    PROCEDURE v(p_name VARCHAR2, p_ist VARCHAR2, p_sollwert VARCHAR2) IS
    BEGIN
      IF NOT (p_ist = p_sollwert) OR p_ist IS NULL OR p_sollwert IS NULL THEN
        a := SUBSTR(a || p_name || ' soll=' || NVL(p_sollwert, 'null') || ' ist=' || NVL(p_ist, 'null') || '; ',
                    1, 2000);
      END IF;
    END v;
  BEGIN
    v('width', TO_CHAR(p.width), TO_CHAR(s.get_number('breite')));
    v('height', TO_CHAR(p.height), TO_CHAR(s.get_number('hoehe')));
    v('contentLength', TO_CHAR(p.contentLength), TO_CHAR(s.get_number('bytes')));
    v('fileFormat', p.fileFormat, s.get_string('format'));
    v('contentFormat', p.contentFormat, s.get_string('inhaltsformat'));
    v('compressionFormat', p.compressionFormat, s.get_string('kompression'));
    v('mimeType', p.mimeType, s.get_string('mime'));
    RETURN a;
  END abweichung;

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

  PROCEDURE blob_laden(p_datei VARCHAR2) IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_bf    BFILE := BFILENAME(c_dir, p_datei);
  BEGIN
    IF l_blob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_blob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(l_blob);
    END IF;
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    DBMS_LOB.FILECLOSE(l_bf);
  END blob_laden;

BEGIN
  -- erwartete Ausnahme von set_properties je Fehlerfall ('OK' = keine)
  l_erwartet('F01') := 'ORA-20701';   -- leer
  l_erwartet('F02') := 'ORA-20704';   -- JPEG ohne EOI
  l_erwartet('F03') := 'OK';          -- PNG mit Endung .jpg: Warnung
  l_erwartet('F04') := 'ORA-20703';   -- WAV ist kein Bild
  l_erwartet('F05') := 'ORA-20704';   -- PNG mit falscher CRC
  l_erwartet('F06') := 'ORA-20702';   -- Zufallsbytes
  l_erwartet('F07') := 'ORA-20703';   -- AIFF ist kein Bild
  l_erwartet('F08') := 'ORA-20703';   -- WAV ist kein Bild
  l_erwartet('F09') := 'ORA-20702';   -- Text mit Endung .pdf
  l_erwartet('F10') := 'ORA-20703';   -- AVI ist kein Bild
  l_erwartet('F11') := 'ORA-20704';   -- GIF nur Kopf
  l_erwartet('F12') := 'ORA-20704';   -- BMP mit falscher Hoehe
  l_erwartet('F13') := 'OK';          -- JPEG ohne Endung: Warnung
  l_erwartet('F14') := 'OK';          -- Dublette (erkennt erst Stufe 4)
  l_erwartet('F15') := 'ORA-20703';   -- PDF ohne Querverweise (lesbar) ist kein Bild
  l_erwartet('F16') := 'ORA-20704';   -- MOV mit Verweis hinter das Ende: beschaedigt
  l_erwartet('F17') := 'ORA-20704';   -- AIFF ohne SSND: beschaedigt
  l_erwartet('F18') := 'ORA-20704';   -- AU mit Versatz hinter das Ende: beschaedigt
  l_erwartet('F19') := 'ORA-20703';   -- XML nicht wohlgeformt (lesbar) ist kein Bild

  BEGIN
    manifest_laden;
    SELECT JSON_VALUE(l_manifest, '$.version') INTO l_text FROM dual;
    melde('API', 'manifest.json gelesen (Stand 7a)', ja(l_text >= '7a'),
          'Manifest ' || l_text ||
          CASE WHEN NOT ja(l_text >= '7a') THEN
            ' - Medien-Generator neu laufen lassen (Nachtrag 7a)' END);
    SELECT datei, soll INTO l_p12, l_p12_soll
      FROM JSON_TABLE(l_manifest, '$.medien[*]'
             COLUMNS (id    VARCHAR2(10)   PATH '$.id',
                      datei VARCHAR2(400)  PATH '$.datei',
                      soll  VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
     WHERE id = 'P12';
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'manifest.json gelesen (Stand 7a)', FALSE, SQLERRM);
  END;

  -- ----------------------------------------------------------------- API
  BEGIN
    l_bild := ordx.ordx_image.init;
    melde('API', 'init: leeres lokales Bild',
          ja(ordx.ordx_image.is_local(l_bild) AND l_bild.height IS NULL
             AND DBMS_LOB.GETLENGTH(ordx.ordx_image.get_content(l_bild)) = 0),
          'local=' || l_bild.source.local || ', Attribute ' || NVL(attribute(l_bild), '-'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'init: leeres lokales Bild', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := 'keine Ausnahme';
    BEGIN
      ordx.ordx_image.set_properties(l_bild);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
    END;
    melde('API', 'set_properties auf leerem Bild (ORA-20701)', ja(l_text LIKE 'ORA-20701%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'set_properties auf leerem Bild (ORA-20701)', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild := ordx.ordx_image.init('file', 'ord_demo_medien', l_p12, TRUE);
    melde('API', 'init(FILE ..., set_properties => TRUE)',
          ja(abweichung(l_bild, l_p12_soll) IS NULL AND NOT ordx.ordx_image.is_local(l_bild)
             AND ordx.ordx_image.get_source(l_bild) = 'file://' || c_dir || '/' || l_p12),
          attribute(l_bild) || ' ' || abweichung(l_bild, l_p12_soll));
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'init(FILE ..., set_properties => TRUE)', FALSE, SQLERRM);
  END;

  BEGIN
    blob_laden(l_p12);
    l_bild := ordx.ordx_image.aus_blob(l_blob, 'p12.tif', TRUE);
    melde('API', 'aus_blob(BLOB, Name, set_properties => TRUE)',
          ja(abweichung(l_bild, l_p12_soll) IS NULL AND ordx.ordx_image.is_local(l_bild)
             AND ordx.ordx_image.get_source_name(l_bild) = 'p12.tif'),
          attribute(l_bild) || ' ' || abweichung(l_bild, l_p12_soll));
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'aus_blob(BLOB, Name, set_properties => TRUE)', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_image.get_width(l_bild) || 'x' || ordx.ordx_image.get_height(l_bild) || ' ' ||
              ordx.ordx_image.get_file_format(l_bild) || ' ' || ordx.ordx_image.get_content_format(l_bild) ||
              ' ' || ordx.ordx_image.get_compression_format(l_bild) || ' ' ||
              ordx.ordx_image.get_mime_type(l_bild) || ' ' || ordx.ordx_image.get_content_length(l_bild);
    melde('API', 'Lesemethoden get_*', ja(l_text || ' Byte' = attribute(l_bild)), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'Lesemethoden get_*', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild2 := l_bild;
    ordx.ordx_image.set_mime_type(l_bild2, 'image/x-test');
    ordx.ordx_image.set_update_time(l_bild2, DATE '2026-12-24');
    -- check_properties vergleicht den MIME-Typ bewusst nicht (wie Oracle)
    melde('API', 'set_mime_type, set_update_time',
          ja(ordx.ordx_image.get_mime_type(l_bild2) = 'image/x-test'
             AND ordx.ordx_image.get_update_time(l_bild2) = DATE '2026-12-24'
             AND ordx.ordx_image.check_properties(l_bild2)),
          ordx.ordx_image.get_mime_type(l_bild2) || ', ' ||
          TO_CHAR(ordx.ordx_image.get_update_time(l_bild2), 'DD.MM.YYYY'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'set_mime_type, set_update_time', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild2 := l_bild;
    ordx.ordx_image.set_source(l_bild2, 'file', 'ord_demo_medien', l_p12);
    melde('API', 'set_source: Datei statt BLOB, clear_local',
          ja(NOT ordx.ordx_image.is_local(l_bild2) AND ordx.ordx_image.check_properties(l_bild2)),
          ordx.ordx_image.get_source(l_bild2));
    ordx.ordx_image.set_local(l_bild2);
    l_text := CASE WHEN ordx.ordx_image.is_local(l_bild2) THEN 'local' ELSE 'nicht local' END;
    ordx.ordx_image.clear_local(l_bild2);
    melde('API', 'set_local, clear_local',
          ja(l_text = 'local' AND NOT ordx.ordx_image.is_local(l_bild2)), l_text || ' -> nicht local');
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'set_source: Datei statt BLOB, clear_local', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild2 := l_bild;
    ordx.ordx_image.delete_content(l_bild2);
    melde('API', 'delete_content: localData leer',
          ja(DBMS_LOB.GETLENGTH(ordx.ordx_image.get_content(l_bild2)) = 0),
          DBMS_LOB.GETLENGTH(ordx.ordx_image.get_content(l_bild2)) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'delete_content: localData leer', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT ordx.ordx_image.check_properties_nr(l_bild) INTO l_n FROM dual;
    l_bild2 := l_bild;
    l_bild2.height := l_bild2.height + 1;
    SELECT ordx.ordx_image.check_properties_nr(l_bild2) INTO l_text FROM dual;
    melde('API', 'check_properties_nr in SQL: 1, verfaelscht 0', ja(l_n = 1 AND l_text = '0'),
          'passend ' || l_n || ', Hoehe + 1: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('API', 'check_properties_nr in SQL: 1, verfaelscht 0', FALSE, SQLERRM);
  END;

  -- ----------------------------------------------------------- EIGENSCH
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
             WHERE art = 'BILD' AND fehlerfall = 'false') LOOP
    l_anzahl := l_anzahl + 1;
    BEGIN
      l_bild := ordx.ordx_image.init('FILE', c_dir, m.datei);
      ordx.ordx_image.set_properties(l_bild);
      l_text := abweichung(l_bild, m.soll);
      IF l_text IS NULL AND NOT ordx.ordx_image.check_properties(l_bild) THEN
        l_text := 'check_properties FALSE';
      END IF;
      IF l_text IS NULL THEN
        l_gut := l_gut + 1;
      END IF;
      melde('EIGENSCH', m.id || ' ' || SUBSTR(m.datei, INSTR(m.datei, '/') + 1, 44), l_text IS NULL,
            CASE WHEN l_text IS NULL THEN attribute(l_bild) ELSE 'ABWEICHUNG ' || l_text END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('EIGENSCH', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;
  melde('EIGENSCH', 'set_properties: ' || l_gut || ' von ' || l_anzahl || ' Bildern', ja(l_anzahl = 71 AND
        l_gut = l_anzahl), 'je set_properties + check_properties, ' || ms_seit(l_t0) || ' ms');

  -- -------------------------------------------------------------- FEHLER
  FOR m IN (SELECT id, datei
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall'))
             WHERE fehlerfall = 'true') LOOP
    BEGIN
      l_bild := ordx.ordx_image.init('FILE', c_dir, m.datei);
      l_text := 'OK';
      BEGIN
        ordx.ordx_image.set_properties(l_bild);
      EXCEPTION
        WHEN OTHERS THEN
          l_text := SQLERRM;
      END;
      melde('FEHLER', m.id || ' ' || SUBSTR(m.datei, INSTR(m.datei, '/') + 1, 44),
            ja(SUBSTR(l_text, 1, 9) = l_erwartet(m.id)),
            CASE WHEN l_text = 'OK'
                 THEN 'OK, ' || ordx.ordx_fehler.status(ordx.ordx_format.letztes_ergebnis) || ' ' ||
                      attribute(l_bild)
                 ELSE SUBSTR(l_text, 1, 160) END ||
            CASE WHEN SUBSTR(l_text, 1, 9) <> l_erwartet(m.id) THEN ' (erwartet ' || l_erwartet(m.id) || ')' END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('FEHLER', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;

  BEGIN
    SELECT datei INTO l_text
      FROM JSON_TABLE(l_manifest, '$.medien[*]'
             COLUMNS (id VARCHAR2(10) PATH '$.id', datei VARCHAR2(400) PATH '$.datei'))
     WHERE id = 'F05';
    l_bild := ordx.ordx_image.init('FILE', c_dir, l_text);
    ordx.ordx_image.set_properties(l_bild, l_json);
    melde('FEHLER', 'set_properties mit p_ergebnis wirft nicht (F05)',
          ja(feld(l_json, 'status') = 'FEHLER' AND feld(l_json, 'fehlernummer') = '20704'
             AND l_bild.height IS NULL),
          feld(l_json, 'fehlertext'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'set_properties mit p_ergebnis wirft nicht (F05)', FALSE, SQLERRM);
  END;

  -- --------------------------------------------------------------- PIXEL
  l_anzahl := 0;
  l_gut := 0;
  l_pixel := 0;
  l_t0 := SYSTIMESTAMP;
  FOR m IN (SELECT id, datei, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                              art        VARCHAR2(10)   PATH '$.art',
                              datei      VARCHAR2(400)  PATH '$.datei',
                              fehlerfall VARCHAR2(5)    PATH '$.fehlerfall',
                              soll       VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
             WHERE art = 'BILD' AND fehlerfall = 'false') LOOP
    l_anzahl := l_anzahl + 1;
    DECLARE
      l_soll  VARCHAR2(64) := feld(m.soll, 'pixel_sha256');
      l_start TIMESTAMP := SYSTIMESTAMP;
      l_ist   VARCHAR2(64);
      l_gleich BOOLEAN;
    BEGIN
      l_json := ordx.ordx_image.pruefen(ordx.ordx_image.init('FILE', c_dir, m.datei));
      l_ist := feld(l_json, 'pixel_sha256');
      -- Status OK, ausser das Manifest sagt anderes (ab 7a: P49 warnt wegen des kaputten EXIF)
      l_gleich := feld(l_json, 'status') = NVL(feld(m.soll, 'erwartung_voll'), NVL(feld(m.soll, 'erwartung'), 'OK'))
              AND feld(l_json, 'sha256') = feld(m.soll, 'sha256')
              AND (l_soll IS NULL AND l_ist IS NULL OR l_soll = l_ist);
      IF ja(l_gleich) THEN
        l_gut := l_gut + 1;
      END IF;
      IF l_soll IS NOT NULL AND l_soll = l_ist THEN
        l_pixel := l_pixel + 1;
      END IF;
      melde('PIXEL', m.id || ' ' || SUBSTR(m.datei, INSTR(m.datei, '/') + 1, 44), ja(l_gleich),
            feld(l_json, 'status') || ' ' ||
            CASE WHEN l_soll IS NULL THEN 'dekodiert (verlustbehaftet, ohne Pixel-Pruefsumme)'
                 WHEN l_soll = l_ist THEN 'Pixel ' || SUBSTR(l_ist, 1, 12) || '... = Soll'
                 ELSE 'Pixel soll ' || SUBSTR(l_soll, 1, 12) || ' ist ' || NVL(SUBSTR(l_ist, 1, 12), 'null') END ||
            ', ' || ms_seit(l_start) || ' ms' ||
            CASE WHEN feld(l_json, 'status') <> 'OK' THEN ' ' || feld(l_json, 'fehlertext') ||
                      SUBSTR(feld(l_json, 'befunde'), 1, 300) END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('PIXEL', m.id || ' ' || m.datei, FALSE, SQLERRM);
    END;
  END LOOP;
  melde('PIXEL', 'Volle Pruefung: ' || l_gut || ' von ' || l_anzahl || ' Bildern',
        ja(l_anzahl = 71 AND l_gut = l_anzahl AND l_pixel = 44),
        l_pixel || ' Pixel-Pruefsummen gleich, ' || ms_seit(l_t0) || ' ms');

  BEGIN
    blob_laden(l_p12);
    l_t0 := SYSTIMESTAMP;
    l_json := ordx.ordx_image.pruefen(ordx.ordx_image.aus_blob(l_blob, 'p12.tif'));
    melde('PIXEL', 'BLOB-Quelle: Pixel-Pruefsumme (P12)',
          ja(feld(l_json, 'pixel_sha256') = feld(l_p12_soll, 'pixel_sha256')
             AND feld(l_json, 'einzelbilder') = '2'),
          feld(l_json, 'status') || ' ' || SUBSTR(feld(l_json, 'pixel_sha256'), 1, 12) || '..., ' ||
          feld(l_json, 'pixel_bytes') || ' Byte RGBA, ' || ms_seit(l_t0) || ' ms');
  EXCEPTION
    WHEN OTHERS THEN
      melde('PIXEL', 'BLOB-Quelle: Pixel-Pruefsumme (P12)', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------ ABSCHLUSS
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 93 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_blob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_blob) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_blob);
  END IF;
  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
END;
/
