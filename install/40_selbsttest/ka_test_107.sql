-- ===========================================================================
-- ORD_DEMO - Stufe 9a / KA_TEST_107: Lese- und Setzmethoden, die kein anderer Teil prueft
--
-- Bis Stufe 8 nannte der Selbsttest 270 der 362 oeffentlichen Namen von ORDX. Die
-- uebrigen 92 stehen hier, jeder mit einem erwarteten Wert. Ob wirklich alle
-- dabei sind, prueft Teil 108 aus dem Quelltext der Tests (KA_ORDX_ABDECKUNG).
--
-- INFO      ORDX_INFO.objekte und kanten (Grundlage des Trockenlaufs)
-- FEHLER    ORDX_FEHLER.aufruf und ausloesen: Nummern und Text
-- QUELLE    ORDX_SOURCE: Angaben zur Quelle lesen und setzen, local, updateTime,
--           Inhalt in einen vorhandenen BLOB
-- FORMAT    eigenschaften (ORD_STR_LIST als Text); xmp_schreiben aus Datei, BLOB
--           und Quelle mit denselben Bytes, ungueltiges XMP als Befund
-- MODERN    exif_json, iptc_json, xmp_json, medium_json gegen metadaten derselben
--           Datei
-- BILD      get_bfile, Angaben zur Quelle
-- TON       import ohne und mit set_properties, Setzmethoden, local, Inhalt
-- FILM      alle Lese- und Setzmethoden von ORDX_VIDEO, comments
-- DOKUMENT  Lese- und Setzmethoden, import
-- MIME      set_mime_type setzt updateTime und lehnt NULL ab, wie bei Oracle
--           (bis 8b tat ORDX beides nicht - gefunden beim Schreiben dieses Teils)
-- STILL     ORDX_SI: Inhalt tauschen, Farbe setzen, Merkmale der Merkmalsliste
--           einzeln setzen und lesen
--
-- Nur lesend: gearbeitet wird mit den Dateien aus ORD_DEMO_MEDIEN und temporaeren
-- LOBs. Braucht kein geladenes Archiv.
--
-- Gespeicherte Prozedur; der Rahmen KA_SELBSTTEST zaehlt, gibt aus und merkt sich
-- das Ergebnis. Aufruf: EXEC ka_selbsttest.teil(107)
-- ===========================================================================

PROMPT
PROMPT === KA_TEST_107: Lese- und Setzmethoden, die kein anderer Teil prueft ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PROCEDURE ka_test_107 AS
  c_dir  CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_b01  CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';
  c_b02  CONSTANT VARCHAR2(100) := 'bilder/b02_leuchtturm_westerhever_nacht.jpg';
  c_p43  CONSTANT VARCHAR2(100) := 'varianten/p43_jpeg_exif_iptc_xmp.jpg';
  c_a01  CONSTANT VARCHAR2(100) := 'audio/a01_strand_westerhever_brandung.wav';
  c_v01  CONSTANT VARCHAR2(100) := 'video/v01_leuchtturm_westerhever_nacht.avi';
  c_d01  CONSTANT VARCHAR2(100) := 'dokumente/d01_hafen_buesum_logbuch.txt';
  c_alt  CONSTANT DATE          := DATE '2000-01-01';
  -- ein XMP, das nach Oracles Schema xmp gilt
  c_xmp  CONSTANT VARCHAR2(1000) := '<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">'
    || '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/">'
    || '<rdf:Description rdf:about=""><dc:title><rdf:Alt><rdf:li xml:lang="x-default">Teil 107</rdf:li></rdf:Alt>'
    || '</dc:title></rdf:Description></rdf:RDF></xmpMetadata>';

  l_quelle ORDSYS.ORDSource;
  l_bild   ORDSYS.ORDImage;
  l_ton    ORDSYS.ORDAudio;
  l_film   ORDSYS.ORDVideo;
  l_dok    ORDSYS.ORDDoc;
  l_still  ORDSYS.SI_StillImage;
  l_farbe  ORDSYS.SI_Color;
  l_mittel ORDSYS.SI_AverageColor;
  l_histo  ORDSYS.SI_ColorHistogram;
  l_ftr    ORDSYS.SI_FeatureList;
  l_liste  SYS.ODCIVARCHAR2LIST;
  l_xml    SYS.XMLSequenceType;
  l_j      JSON;
  l_j2     JSON;
  l_j3     JSON;
  l_blob   BLOB;
  l_blob2  BLOB;
  l_clob   CLOB;
  l_bf     BFILE;
  l_text   VARCHAR2(32767);
  l_text2  VARCHAR2(4000);
  l_abw    VARCHAR2(4000);
  l_mime   VARCHAR2(4000);
  l_fmt    VARCHAR2(4000);
  l_sha    VARCHAR2(64);
  l_n      PLS_INTEGER;
  l_n2     PLS_INTEGER;
  l_menge  INTEGER;

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
  BEGIN
    ka_selbsttest.melde(p_bereich, p_test, p_ok, p_info);
  END melde;

  -- ein Vergleich mit NULL zaehlt als FEHLER, nicht als INFO
  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION jn(p BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p THEN 'ja' WHEN NOT p THEN 'nein' ELSE '?' END;
  END jn;

  FUNCTION fehlertext RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 2000);
  END fehlertext;

  PROCEDURE frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  PROCEDURE frei(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  -- Datei ganz in einen neuen temporaeren BLOB
  PROCEDURE laden(p_datei VARCHAR2, p_ziel IN OUT NOCOPY BLOB) IS
    l_f     BFILE   := BFILENAME(c_dir, p_datei);
    l_nach  INTEGER := 1;
    l_von   INTEGER := 1;
  BEGIN
    frei(p_ziel);
    DBMS_LOB.CREATETEMPORARY(p_ziel, TRUE);
    DBMS_LOB.FILEOPEN(l_f, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(p_ziel, l_f, DBMS_LOB.LOBMAXSIZE, l_nach, l_von);
    DBMS_LOB.FILECLOSE(l_f);
  END laden;

  FUNCTION sha_datei(p_datei VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx.ordx_source.pruefsumme(BFILENAME(c_dir, p_datei));
  END sha_datei;

  FUNCTION sha(p_blob BLOB) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(p_blob));
  END sha;

  FUNCTION laenge(p_datei VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN DBMS_LOB.GETLENGTH(BFILENAME(c_dir, p_datei));
  END laenge;

  FUNCTION json_gleich(p_a JSON, p_b JSON) RETURN BOOLEAN IS
    l_x PLS_INTEGER;
  BEGIN
    IF p_a IS NULL OR p_b IS NULL THEN
      RETURN FALSE;
    END IF;
    SELECT CASE WHEN JSON_EQUAL(p_a, p_b) THEN 1 ELSE 0 END INTO l_x FROM dual;
    RETURN l_x = 1;
  END json_gleich;

  -- Block, der eine bestimmte Nummer werfen muss
  PROCEDURE wirft(p_bereich VARCHAR2, p_test VARCHAR2, p_block VARCHAR2, p_nummer PLS_INTEGER, p_muster VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_block;
    melde(p_bereich, p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler');
  EXCEPTION
    WHEN OTHERS THEN
      melde(p_bereich, p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer AND INSTR(SQLERRM, p_muster) > 0,
            SUBSTR(SQLERRM, 1, 300));
  END wirft;

  -- jede dieser Setzmethoden lehnt NULL mit ORA-20707 ab
  PROCEDURE null_abgelehnt(p_bereich VARCHAR2, p_typ VARCHAR2, p_paket VARCHAR2, p_namen SYS.ODCIVARCHAR2LIST) IS
    l_gut PLS_INTEGER := 0;
    l_aus VARCHAR2(4000);
  BEGIN
    FOR i IN 1 .. p_namen.COUNT LOOP
      BEGIN
        EXECUTE IMMEDIATE 'DECLARE o ORDSYS.' || p_typ || ' := ordx.' || p_paket || '.init; BEGIN ordx.' || p_paket || '.'
                          || p_namen(i) || '(o, NULL); END;';
        l_aus := l_aus || p_namen(i) || ': kein Fehler; ';
      EXCEPTION
        WHEN OTHERS THEN
          IF SQLCODE = -20707 THEN
            l_gut := l_gut + 1;
          ELSE
            l_aus := l_aus || p_namen(i) || ': ' || SUBSTR(SQLERRM, 1, 120) || '; ';
          END IF;
      END;
    END LOOP;
    melde(p_bereich, 'Setzmethoden lehnen NULL ab (ORA-20707)', l_gut = p_namen.COUNT,
          l_gut || ' von ' || p_namen.COUNT || CASE WHEN l_aus IS NOT NULL THEN ' - ' || l_aus END);
  END null_abgelehnt;

BEGIN
  -- ================================================================ INFO
  BEGIN
    l_liste := ordx.ordx_info.objekte;
    l_n  := 0;
    l_n2 := 0;
    FOR i IN 1 .. l_liste.COUNT LOOP
      IF l_liste(i) IN ('PACKAGE|ORDX_IMAGE', 'PACKAGE|ORDX_MODERN', 'VIEW|ORDX_FORMATE', 'TABLE|ORDX_VORLAGE_FARBE') THEN
        l_n := l_n + 1;
      ELSIF l_liste(i) LIKE 'JAVA|%' THEN
        l_n2 := TO_NUMBER(SUBSTR(l_liste(i), 6));
      END IF;
    END LOOP;
    melde('INFO', 'objekte: Pakete, Sicht, Vorlage, Java-Quellen', l_n = 4 AND l_n2 > 100,
          l_liste.COUNT || ' Zeilen, ' || l_n || ' von 4 gefunden, ' || l_n2 || ' Java-Quellen');
    l_liste := ordx.ordx_info.kanten;
    l_n  := 0;
    l_n2 := 0;
    FOR i IN 1 .. l_liste.COUNT LOOP
      IF l_liste(i) LIKE 'PACKAGE|ORDX\_IMAGE|ORDSYS|%' ESCAPE '\' THEN
        l_n := l_n + 1;
      ELSIF l_liste(i) LIKE 'PACKAGE%|ORDX\_MODERN|ORDSYS|%' ESCAPE '\' THEN
        l_n2 := l_n2 + 1;
      END IF;
    END LOOP;
    melde('INFO', 'kanten: ORDX_IMAGE haengt an ORDSYS, ORDX_MODERN nicht', l_n > 0 AND l_n2 = 0,
          l_liste.COUNT || ' Kanten, ORDX_IMAGE ' || l_n || ', ORDX_MODERN ' || l_n2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('INFO', 'objekte und kanten', FALSE, fehlertext);
  END;

  -- ============================================================== FEHLER
  wirft('FEHLER', 'aufruf(Text)', 'BEGIN ordx.ordx_fehler.aufruf(''Probe 107''); END;', -20707, 'ORDX: Probe 107');
  wirft('FEHLER', 'ausloesen(-20704, Text)', 'BEGIN ordx.ordx_fehler.ausloesen(-20704, ''Probe 107''); END;', -20704,
        'ORDX: Probe 107');
  wirft('FEHLER', 'ausloesen mit fremder Nummer wird zu 20709',
        'BEGIN ordx.ordx_fehler.ausloesen(-20000, ''Probe 107''); END;', -20709, 'ORDX: Probe 107');

  -- ============================================================== QUELLE
  BEGIN
    l_quelle := ordx.ordx_source.init('file', 'ord_demo_medien', c_d01);
    melde('QUELLE', 'get_source_type, get_local_content einer Datei',
          ja(ordx.ordx_source.get_source_type(l_quelle) = 'FILE' AND ordx.ordx_source.get_local_content(l_quelle) IS NULL),
          ordx.ordx_source.get_source_type(l_quelle) || ', localData leer: '
          || jn(ordx.ordx_source.get_local_content(l_quelle) IS NULL));
    ordx.ordx_source.set_update_time(l_quelle, c_alt);
    l_text := TO_CHAR(ordx.ordx_source.get_update_time(l_quelle), 'YYYY-MM-DD');
    ordx.ordx_source.set_local(l_quelle);
    l_text := l_text || ', local ' || jn(ordx.ordx_source.is_local(l_quelle));
    ordx.ordx_source.clear_local(l_quelle);
    l_text := l_text || '/' || jn(ordx.ordx_source.is_local(l_quelle)) || ', danach '
              || TO_CHAR(ordx.ordx_source.get_update_time(l_quelle), 'YYYY-MM-DD');
    melde('QUELLE', 'set_update_time, set_local, clear_local', ja(l_text = '2000-01-01, local ja/nein, danach 2000-01-01'),
          l_text);
    ordx.ordx_source.set_source_information(l_quelle, 'http', 'example.org/Bilder', 'b.jpg');
    l_text := ordx.ordx_source.get_source_type(l_quelle) || ' ' || ordx.ordx_source.get_source_information(l_quelle);
    ordx.ordx_source.set_source_information(l_quelle, ' file ', 'ord_demo_medien', c_d01);
    l_text := l_text || ' | ' || ordx.ordx_source.get_source_type(l_quelle) || ' '
              || ordx.ordx_source.get_source_information(l_quelle);
    melde('QUELLE', 'set_source_information: HTTP bleibt, FILE wird gross',
          ja(l_text = 'HTTP http://example.org/Bilder/b.jpg | FILE file://ORD_DEMO_MEDIEN/' || c_d01), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'Angaben zur Quelle', FALSE, fehlertext);
  END;
  BEGIN
    laden(c_b01, l_blob);                                  -- laenger als D01: muss geleert werden
    ordx.ordx_source.get_content_in_lob(l_quelle, l_blob);
    l_text := DBMS_LOB.GETLENGTH(l_blob) || ' Byte, ' || SUBSTR(sha(l_blob), 1, 12);
    melde('QUELLE', 'get_content_in_lob: Datei in einen vorhandenen BLOB',
          ja(sha(l_blob) = sha_datei(c_d01) AND DBMS_LOB.GETLENGTH(l_blob) = laenge(c_d01)), l_text);
    l_quelle := ordx.ordx_source.aus_blob(l_blob, 'd01.txt');
    l_blob2  := NULL;
    ordx.ordx_source.get_content_in_lob(l_quelle, l_blob2);
    melde('QUELLE', 'get_content_in_lob: BLOB, Ziel NULL; get_local_content',
          ja(sha(l_blob2) = sha_datei(c_d01)
             AND DBMS_LOB.COMPARE(ordx.ordx_source.get_local_content(l_quelle), l_blob2) = 0),
          DBMS_LOB.GETLENGTH(l_blob2) || ' Byte');
    frei(l_blob2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'get_content_in_lob', FALSE, fehlertext);
  END;
  wirft('QUELLE', 'get_content_in_lob ohne Inhalt', 'DECLARE q ORDSYS.ORDSource := ordx.ordx_source.init(NULL, NULL, NULL);'
        || ' z BLOB; BEGIN ordx.ordx_source.get_content_in_lob(q, z); END;', -20707, 'ohne lesbaren Inhalt');

  -- ============================================================== FORMAT
  BEGIN
    l_text := ordx.ordx_format.eigenschaften(ORDSYS.ORD_STR_LIST('a=1', NULL, 'b=2' || CHR(10) || 'x', 'c=3'));
    melde('FORMAT', 'eigenschaften: je Eintrag eine Zeile, NULL faellt weg',
          ja(l_text = 'a=1' || CHR(10) || 'b=2 x' || CHR(10) || 'c=3' AND ordx.ordx_format.eigenschaften(NULL) IS NULL),
          REPLACE(l_text, CHR(10), ' | '));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'eigenschaften', FALSE, fehlertext);
  END;
  BEGIN
    l_blob2 := NULL;
    l_text  := ordx.ordx_format.xmp_schreiben(BFILENAME(c_dir, c_b01), 'b01.jpg', TO_CLOB(c_xmp), NULL, l_blob2);
    l_sha   := sha(l_blob2);
    l_xml   := ordx.ordx_image.get_metadata(l_blob2, 'XMP');
    l_j     := ordx.ordx_modern.xmp_json(l_xml(1));
    SELECT JSON_VALUE(l_j, '$."dc:title"') INTO l_text2 FROM dual;
    melde('FORMAT', 'xmp_schreiben: Datei -> BLOB, wieder gelesen',
          ja(ordx.ordx_fehler.status(l_text) = 'OK' AND l_text2 = 'Teil 107' AND INSTR(l_text, '"kodierung":"UTF-8"') > 0),
          ordx.ordx_fehler.status(l_text) || ', dc:title ' || l_text2 || ', ' || DBMS_LOB.GETLENGTH(l_blob2) || ' Byte');
    frei(l_blob2);
    laden(c_b01, l_blob);
    l_text  := ordx.ordx_format.xmp_schreiben(l_blob, 'b01.jpg', TO_CLOB(c_xmp), 'UTF-8', l_blob2);
    l_text2 := sha(l_blob2);
    frei(l_blob2);
    l_text  := ordx.ordx_format.xmp_schreiben(ordx.ordx_source.init('FILE', c_dir, c_b01), TO_CLOB(c_xmp), 'UTF-8', l_blob2);
    melde('FORMAT', 'xmp_schreiben: BLOB und Quelle liefern dieselben Bytes', ja(l_text2 = l_sha AND sha(l_blob2) = l_sha),
          SUBSTR(l_sha, 1, 12) || ' ' || SUBSTR(l_text2, 1, 12) || ' ' || SUBSTR(sha(l_blob2), 1, 12));
    frei(l_blob2);
    l_text := ordx.ordx_format.xmp_schreiben(l_blob, 'b01.jpg', TO_CLOB('<kaputt/>'), NULL, l_blob2);
    melde('FORMAT', 'xmp_schreiben: ungueltiges XMP ist ein Befund, keine Ausnahme',
          ja(ordx.ordx_fehler.status(l_text) = 'FEHLER' AND INSTR(l_text, 'ORDX-0802') > 0 AND l_blob2 IS NULL),
          SUBSTR(l_text, 1, 200));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'xmp_schreiben', FALSE, fehlertext);
  END;
  frei(l_blob2);

  -- ============================================================== MODERN
  BEGIN
    laden(c_p43, l_blob);
    l_j   := ordx.ordx_modern.metadaten(l_blob, 'p43.jpg');
    l_xml := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_p43), 'EXIF');
    l_j2  := ordx.ordx_modern.exif_json(l_xml(1));
    SELECT JSON_VALUE(l_j2, '$.TiffIfd.Make'), JSON_QUERY(l_j, '$.exif' RETURNING JSON) INTO l_text, l_j3 FROM dual;
    melde('MODERN', 'exif_json = metadaten.exif (P43)', json_gleich(l_j2, l_j3) AND l_text IS NOT NULL, 'Make ' || l_text);
    l_xml := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_p43), 'IPTC');
    l_j2  := ordx.ordx_modern.iptc_json(l_xml(1));
    SELECT JSON_SERIALIZE(l_j2 RETURNING VARCHAR2(4000)), JSON_QUERY(l_j, '$.iptc' RETURNING JSON) INTO l_text, l_j3 FROM dual;
    melde('MODERN', 'iptc_json = metadaten.iptc (P43)', json_gleich(l_j2, l_j3), SUBSTR(l_text, 1, 200));
    l_xml := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_p43), 'XMP');
    l_j2  := ordx.ordx_modern.xmp_json(l_xml(1));
    SELECT JSON_SERIALIZE(l_j2 RETURNING VARCHAR2(4000)), JSON_QUERY(l_j, '$.xmp' RETURNING JSON) INTO l_text, l_j3 FROM dual;
    melde('MODERN', 'xmp_json = metadaten.xmp (P43)', json_gleich(l_j2, l_j3), SUBSTR(l_text, 1, 200));
  EXCEPTION
    WHEN OTHERS THEN
      melde('MODERN', 'exif_json, iptc_json, xmp_json', FALSE, fehlertext);
  END;
  BEGIN
    laden(c_a01, l_blob);
    l_ton := ordx.ordx_audio.init('FILE', c_dir, c_a01);
    ordx.ordx_audio.set_properties(l_ton, p_set_comments => TRUE);
    l_j2  := ordx.ordx_modern.medium_json(XMLTYPE(l_ton.comments));
    l_j   := ordx.ordx_modern.metadaten(l_blob, 'a01.wav');
    SELECT JSON_TRANSFORM(l_j, REMOVE '$.status', REMOVE '$.art', REMOVE '$.format', REMOVE '$.mime', REMOVE '$.befunde',
                          REMOVE '$.fehlernummer', REMOVE '$.fehlertext' RETURNING JSON),
           JSON_SERIALIZE(l_j2 RETURNING VARCHAR2(4000))
      INTO l_j3, l_text
      FROM dual;
    melde('MODERN', 'medium_json = metadaten (A01)', json_gleich(l_j2, l_j3) AND l_text <> '{}', SUBSTR(l_text, 1, 200));
    melde('MODERN', 'NULL bleibt NULL', ordx.ordx_modern.exif_json(NULL) IS NULL AND ordx.ordx_modern.iptc_json(NULL) IS NULL
          AND ordx.ordx_modern.xmp_json(NULL) IS NULL AND ordx.ordx_modern.medium_json(NULL) IS NULL, 'alle vier');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MODERN', 'medium_json', FALSE, fehlertext);
  END;

  -- ================================================================ BILD
  BEGIN
    l_bild := ordx.ordx_image.init('FILE', c_dir, c_b01);
    l_bf   := ordx.ordx_image.get_bfile(l_bild);
    melde('BILD', 'get_bfile, get_source_type, get_source_location',
          ja(DBMS_LOB.GETLENGTH(l_bf) = laenge(c_b01) AND ordx.ordx_image.get_source_type(l_bild) = 'FILE'
             AND ordx.ordx_image.get_source_location(l_bild) = c_dir),
          ordx.ordx_image.get_source_type(l_bild) || ' ' || ordx.ordx_image.get_source_location(l_bild) || ', '
          || DBMS_LOB.GETLENGTH(l_bf) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', 'get_bfile, get_source_type, get_source_location', FALSE, fehlertext);
  END;

  -- ================================================================= TON
  BEGIN
    l_ton := ordx.ordx_audio.init('FILE', c_dir, c_a01);
    l_bf  := ordx.ordx_audio.get_bfile(l_ton);
    melde('TON', 'get_bfile, get_source_type, get_source_location',
          ja(DBMS_LOB.GETLENGTH(l_bf) = laenge(c_a01) AND ordx.ordx_audio.get_source_type(l_ton) = 'FILE'
             AND ordx.ordx_audio.get_source_location(l_ton) = c_dir AND ordx.ordx_audio.get_content(l_ton) IS NULL),
          ordx.ordx_audio.get_source_type(l_ton) || ' ' || ordx.ordx_audio.get_source_location(l_ton) || ', '
          || DBMS_LOB.GETLENGTH(l_bf) || ' Byte, noch nicht in localData');
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.import(l_ton);
    l_text := DBMS_LOB.GETLENGTH(ordx.ordx_audio.get_content(l_ton)) || ' Byte, local '
              || jn(ordx.ordx_audio.is_local(l_ton)) || ', format ' || NVL(l_ton.format, 'NULL');
    melde('TON', 'import: Inhalt in localData, updateTime bleibt, ohne Eigenschaften',
          ja(sha(ordx.ordx_audio.get_content(l_ton)) = sha_datei(c_a01) AND ordx.ordx_audio.is_local(l_ton)
             AND l_ton.format IS NULL AND ordx.ordx_audio.get_update_time(l_ton) = c_alt), l_text);
    ordx.ordx_audio.clear_local(l_ton);
    l_text := jn(ordx.ordx_audio.is_local(l_ton));
    ordx.ordx_audio.set_local(l_ton);
    melde('TON', 'clear_local, set_local', l_text = 'nein' AND ordx.ordx_audio.is_local(l_ton),
          l_text || '/' || jn(ordx.ordx_audio.is_local(l_ton)));
    ordx.ordx_audio.delete_content(l_ton);
    melde('TON', 'delete_content: leer, updateTime neu',
          ja(DBMS_LOB.GETLENGTH(ordx.ordx_audio.get_content(l_ton)) = 0 AND ordx.ordx_audio.get_update_time(l_ton) > c_alt),
          DBMS_LOB.GETLENGTH(ordx.ordx_audio.get_content(l_ton)) || ' Byte');
    l_ton := ordx.ordx_audio.init('FILE', c_dir, c_a01);
    ordx.ordx_audio.import(l_ton, TRUE);
    melde('TON', 'import mit set_properties', ja(ordx.ordx_audio.get_format(l_ton) = 'WAVE'
          AND ordx.ordx_audio.get_sampling_rate(l_ton) = 44100),
          ordx.ordx_audio.get_format(l_ton) || ' ' || ordx.ordx_audio.get_sampling_rate(l_ton) || ' Hz');
  EXCEPTION
    WHEN OTHERS THEN
      melde('TON', 'import und localData', FALSE, fehlertext);
  END;
  BEGIN
    l_abw := NULL;
    l_ton := ordx.ordx_audio.init;
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.set_encoding(l_ton, 'PROBE');
    IF NOT ja(ordx.ordx_audio.get_encoding(l_ton) = 'PROBE' AND ordx.ordx_audio.get_update_time(l_ton) > c_alt) THEN
      l_abw := l_abw || 'encoding ';
    END IF;
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.set_number_of_channels(l_ton, 6);
    IF NOT ja(ordx.ordx_audio.get_number_of_channels(l_ton) = 6 AND ordx.ordx_audio.get_update_time(l_ton) > c_alt) THEN
      l_abw := l_abw || 'number_of_channels ';
    END IF;
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.set_sample_size(l_ton, 24);
    IF NOT ja(ordx.ordx_audio.get_sample_size(l_ton) = 24 AND ordx.ordx_audio.get_update_time(l_ton) > c_alt) THEN
      l_abw := l_abw || 'sample_size ';
    END IF;
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.set_compression_type(l_ton, 'NONE');
    IF NOT ja(ordx.ordx_audio.get_compression_type(l_ton) = 'NONE' AND ordx.ordx_audio.get_update_time(l_ton) > c_alt) THEN
      l_abw := l_abw || 'compression_type ';
    END IF;
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.set_audio_duration(l_ton, 99);
    IF NOT ja(ordx.ordx_audio.get_audio_duration(l_ton) = 99 AND ordx.ordx_audio.get_update_time(l_ton) > c_alt) THEN
      l_abw := l_abw || 'audio_duration ';
    END IF;
    melde('TON', 'fuenf Setzmethoden: Wert und updateTime', l_abw IS NULL, NVL('falsch: ' || l_abw, '-'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('TON', 'fuenf Setzmethoden: Wert und updateTime', FALSE, fehlertext);
  END;
  null_abgelehnt('TON', 'ORDAudio', 'ordx_audio', SYS.ODCIVARCHAR2LIST('set_encoding', 'set_number_of_channels',
                 'set_sample_size', 'set_compression_type', 'set_audio_duration'));
  wirft('TON', 'process_source_command gibt es nicht', 'DECLARE o ORDSYS.ORDAudio := ordx.ordx_audio.init; r RAW(100); e RAW(100);'
        || ' BEGIN r := ordx.ordx_audio.process_source_command(o, ''x'', NULL, e); END;', -20706, 'Plugins');

  -- ================================================================ FILM
  BEGIN
    l_film := ordx.ordx_video.init('FILE', c_dir, c_v01, TRUE);
    l_text := ordx.ordx_video.get_source(l_film) || ' ' || ordx.ordx_video.get_source_type(l_film) || ' '
              || ordx.ordx_video.get_source_location(l_film) || ' ' || ordx.ordx_video.get_source_name(l_film);
    melde('FILM', 'get_source, get_source_type, _location, _name',
          ja(l_text = 'file://ORD_DEMO_MEDIEN/' || c_v01 || ' FILE ORD_DEMO_MEDIEN ' || c_v01), l_text);
    l_bf := ordx.ordx_video.get_bfile(l_film);
    melde('FILM', 'get_mime_type, get_content_length, get_bfile, get_content',
          ja(ordx.ordx_video.get_mime_type(l_film) = 'video/x-msvideo'
             AND ordx.ordx_video.get_content_length(l_film) = laenge(c_v01) AND DBMS_LOB.GETLENGTH(l_bf) = laenge(c_v01)
             AND ordx.ordx_video.get_content(l_film) IS NULL AND ordx.ordx_video.get_description(l_film) IS NULL
             AND ordx.ordx_video.get_update_time(l_film) IS NOT NULL),
          ordx.ordx_video.get_mime_type(l_film) || ', ' || ordx.ordx_video.get_content_length(l_film) || ' Byte');
    l_blob2 := NULL;
    ordx.ordx_video.get_content_in_lob(l_film, l_blob2, l_mime, l_fmt);
    melde('FILM', 'get_content_in_lob: Datei -> BLOB', ja(sha(l_blob2) = sha_datei(c_v01) AND l_mime = 'video/x-msvideo'
          AND l_fmt = 'AVI'), DBMS_LOB.GETLENGTH(l_blob2) || ' Byte, ' || l_fmt || ', ' || l_mime);
    l_film := ordx.ordx_video.aus_blob(l_blob2, 'v01.avi');
    ordx.ordx_video.set_update_time(l_film, c_alt);
    l_text := jn(ordx.ordx_video.is_local(l_film));
    ordx.ordx_video.clear_local(l_film);
    l_text := l_text || '/' || jn(ordx.ordx_video.is_local(l_film));
    ordx.ordx_video.set_local(l_film);
    l_text := l_text || '/' || jn(ordx.ordx_video.is_local(l_film));
    melde('FILM', 'clear_local, set_local; updateTime bleibt',
          l_text = 'ja/nein/ja' AND ja(ordx.ordx_video.get_update_time(l_film) = c_alt), l_text);
    ordx.ordx_video.set_source(l_film, 'file', 'ord_demo_medien', c_v01);
    melde('FILM', 'set_source: Angaben, nicht mehr lokal, updateTime neu',
          ja(ordx.ordx_video.get_source(l_film) = 'file://ORD_DEMO_MEDIEN/' || c_v01 AND NOT ordx.ordx_video.is_local(l_film)
             AND ordx.ordx_video.get_update_time(l_film) > c_alt), ordx.ordx_video.get_source(l_film));
    ordx.ordx_video.delete_content(l_film);
    melde('FILM', 'delete_content', ja(DBMS_LOB.GETLENGTH(ordx.ordx_video.get_content(l_film)) = 0),
          DBMS_LOB.GETLENGTH(ordx.ordx_video.get_content(l_film)) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FILM', 'Lesemethoden und Quelle', FALSE, fehlertext);
  END;
  frei(l_blob2);
  BEGIN
    l_abw  := NULL;
    l_film := ordx.ordx_video.init;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_description(l_film, 'Leuchtfeuer');
    IF NOT ja(ordx.ordx_video.get_description(l_film) = 'Leuchtfeuer' AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'description ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_format(l_film, 'MOOV');
    IF NOT ja(ordx.ordx_video.get_format(l_film) = 'MOOV' AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'format ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_frame_resolution(l_film, 72);
    IF NOT ja(ordx.ordx_video.get_frame_resolution(l_film) = 72 AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'frame_resolution ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_frame_rate(l_film, 25);
    IF NOT ja(ordx.ordx_video.get_frame_rate(l_film) = 25 AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'frame_rate ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_video_duration(l_film, 7);
    IF NOT ja(ordx.ordx_video.get_video_duration(l_film) = 7 AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'video_duration ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_number_of_frames(l_film, 175);
    IF NOT ja(ordx.ordx_video.get_number_of_frames(l_film) = 175 AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'number_of_frames ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_compression_type(l_film, 'JPEG');
    IF NOT ja(ordx.ordx_video.get_compression_type(l_film) = 'JPEG' AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'compression_type ';
    END IF;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_number_of_colors(l_film, 256);
    IF NOT ja(ordx.ordx_video.get_number_of_colors(l_film) = 256 AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'number_of_colors ';
    END IF;
    melde('FILM', 'acht Setzmethoden: Wert und updateTime', l_abw IS NULL, NVL('falsch: ' || l_abw, '-'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FILM', 'acht Setzmethoden: Wert und updateTime', FALSE, fehlertext);
  END;
  null_abgelehnt('FILM', 'ORDVideo', 'ordx_video', SYS.ODCIVARCHAR2LIST('set_format', 'set_frame_resolution',
                 'set_frame_rate', 'set_video_duration', 'set_number_of_frames', 'set_compression_type',
                 'set_number_of_colors'));
  BEGIN
    l_film := ordx.ordx_video.init;
    ordx.ordx_video.append_to_comments(l_film, 21, 'Leuchtfeuer bei Nacht');
    ordx.ordx_video.write_to_comments(l_film, 1, 11, 'LEUCHTFEUER');
    l_text := '"' || ordx.ordx_video.read_from_comments(l_film, 1, 15) || '", Nacht bei '
              || ordx.ordx_video.locate_in_comments(l_film, 'Nacht');
    melde('FILM', 'comments: write, read, locate', ja(l_text = '"LEUCHTFEUER bei", Nacht bei 17'), l_text);
    ordx.ordx_video.trim_comments(l_film, 15);
    l_n     := ordx.ordx_video.get_comment_length(l_film);
    l_menge := 3;
    ordx.ordx_video.erase_from_comments(l_film, l_menge, 13);
    DBMS_LOB.CREATETEMPORARY(l_clob, TRUE);
    DBMS_LOB.WRITEAPPEND(l_clob, 15, 'LEUCHTFEUER    ');
    l_n2 := ordx.ordx_video.compare_comments(l_film, l_clob);
    melde('FILM', 'comments: trim, erase, compare', l_n = 15 AND l_menge = 3 AND ja(l_n2 = 0),
          'Laenge ' || l_n || ', geloescht ' || l_menge || ', Vergleich ' || l_n2);
    frei(l_clob);
    ordx.ordx_video.copy_comments_out(l_film, l_clob, 11);
    l_text := DBMS_LOB.SUBSTR(l_clob, 100, 1);
    -- die ersten sieben Byte des Logbuchs ueber den Anfang schreiben
    ordx.ordx_video.load_comments_from_file(l_film, BFILENAME(c_dir, c_d01), 7, 1, 1);
    l_text2 := ordx.ordx_video.read_from_comments(l_film, 1, 11);
    melde('FILM', 'comments: copy_comments_out, load_comments_from_file',
          ja(l_text = 'LEUCHTFEUER' AND l_text2 = 'LOGBUCHEUER'), l_text || ', danach "' || l_text2 || '"');
    frei(l_clob);
  EXCEPTION
    WHEN OTHERS THEN
      melde('FILM', 'comments', FALSE, fehlertext);
      frei(l_clob);
  END;
  wirft('FILM', 'process_source_command gibt es nicht', 'DECLARE o ORDSYS.ORDVideo := ordx.ordx_video.init; r RAW(100); e RAW(100);'
        || ' BEGIN r := ordx.ordx_video.process_source_command(o, ''x'', NULL, e); END;', -20706, 'Plugins');

  -- ============================================================ DOKUMENT
  BEGIN
    l_dok  := ordx.ordx_doc.init('FILE', c_dir, c_d01);
    l_bf   := ordx.ordx_doc.get_bfile(l_dok);
    l_text := ordx.ordx_doc.get_source(l_dok) || ' ' || ordx.ordx_doc.get_source_type(l_dok) || ' '
              || ordx.ordx_doc.get_source_location(l_dok) || ' ' || ordx.ordx_doc.get_source_name(l_dok);
    melde('DOKUMENT', 'get_source, get_source_type, _location, _name, get_bfile',
          ja(l_text = 'file://ORD_DEMO_MEDIEN/' || c_d01 || ' FILE ORD_DEMO_MEDIEN ' || c_d01
             AND DBMS_LOB.GETLENGTH(l_bf) = laenge(c_d01) AND ordx.ordx_doc.get_content(l_dok) IS NULL), l_text);
    ordx.ordx_doc.import(l_dok, TRUE);
    melde('DOKUMENT', 'import mit set_properties, get_content',
          ja(sha(ordx.ordx_doc.get_content(l_dok)) = sha_datei(c_d01) AND l_dok.format = 'TXT' AND ordx.ordx_doc.is_local(l_dok)),
          DBMS_LOB.GETLENGTH(ordx.ordx_doc.get_content(l_dok)) || ' Byte, ' || l_dok.format);
    ordx.ordx_doc.clear_local(l_dok);
    l_text := jn(ordx.ordx_doc.is_local(l_dok));
    ordx.ordx_doc.set_local(l_dok);
    l_text := l_text || '/' || jn(ordx.ordx_doc.is_local(l_dok));
    ordx.ordx_doc.set_update_time(l_dok, c_alt);
    ordx.ordx_doc.set_source(l_dok, 'http', 'example.org', 'd.txt');
    l_text := l_text || '/' || jn(ordx.ordx_doc.is_local(l_dok)) || ' ' || ordx.ordx_doc.get_source(l_dok);
    melde('DOKUMENT', 'clear_local, set_local, set_source',
          ja(l_text = 'nein/ja/nein http://example.org/d.txt' AND ordx.ordx_doc.get_update_time(l_dok) > c_alt), l_text);
    ordx.ordx_doc.delete_content(l_dok);
    melde('DOKUMENT', 'delete_content', ja(DBMS_LOB.GETLENGTH(ordx.ordx_doc.get_content(l_dok)) = 0),
          DBMS_LOB.GETLENGTH(ordx.ordx_doc.get_content(l_dok)) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('DOKUMENT', 'Lese- und Setzmethoden', FALSE, fehlertext);
  END;

  -- ================================================================ MIME
  BEGIN
    l_abw  := NULL;
    l_bild := ordx.ordx_image.init;
    ordx.ordx_image.set_update_time(l_bild, c_alt);
    ordx.ordx_image.set_mime_type(l_bild, 'image/x-107');
    IF NOT ja(ordx.ordx_image.get_mime_type(l_bild) = 'image/x-107' AND ordx.ordx_image.get_update_time(l_bild) > c_alt) THEN
      l_abw := l_abw || 'Bild ';
    END IF;
    l_ton := ordx.ordx_audio.init;
    ordx.ordx_audio.set_update_time(l_ton, c_alt);
    ordx.ordx_audio.set_mime_type(l_ton, 'audio/x-107');
    IF NOT ja(ordx.ordx_audio.get_mime_type(l_ton) = 'audio/x-107' AND ordx.ordx_audio.get_update_time(l_ton) > c_alt) THEN
      l_abw := l_abw || 'Ton ';
    END IF;
    l_film := ordx.ordx_video.init;
    ordx.ordx_video.set_update_time(l_film, c_alt);
    ordx.ordx_video.set_mime_type(l_film, 'video/x-107');
    IF NOT ja(ordx.ordx_video.get_mime_type(l_film) = 'video/x-107' AND ordx.ordx_video.get_update_time(l_film) > c_alt) THEN
      l_abw := l_abw || 'Film ';
    END IF;
    l_dok := ordx.ordx_doc.init;
    ordx.ordx_doc.set_update_time(l_dok, c_alt);
    ordx.ordx_doc.set_mime_type(l_dok, 'text/x-107');
    IF NOT ja(ordx.ordx_doc.get_mime_type(l_dok) = 'text/x-107' AND ordx.ordx_doc.get_update_time(l_dok) > c_alt) THEN
      l_abw := l_abw || 'Dokument ';
    END IF;
    melde('MIME', 'set_mime_type setzt updateTime (alle vier Arten)', l_abw IS NULL, NVL('falsch: ' || l_abw, '-'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('MIME', 'set_mime_type setzt updateTime (alle vier Arten)', FALSE, fehlertext);
  END;
  null_abgelehnt('MIME', 'ORDImage', 'ordx_image', SYS.ODCIVARCHAR2LIST('set_mime_type'));
  null_abgelehnt('MIME', 'ORDAudio', 'ordx_audio', SYS.ODCIVARCHAR2LIST('set_mime_type'));
  null_abgelehnt('MIME', 'ORDVideo', 'ordx_video', SYS.ODCIVARCHAR2LIST('set_mime_type'));
  null_abgelehnt('MIME', 'ORDDoc', 'ordx_doc', SYS.ODCIVARCHAR2LIST('set_mime_type'));

  -- =============================================================== STILL
  BEGIN
    laden(c_b01, l_blob);
    laden(c_b02, l_blob2);
    l_still := ordx.ordx_si.si_mk_still_image1(l_blob);
    l_text  := ordx.ordx_si.si_width(l_still) || 'x' || ordx.ordx_si.si_height(l_still);
    ordx.ordx_si.si_chg_content(l_still, l_blob2);
    l_text  := l_text || ' -> ' || ordx.ordx_si.si_width(l_still) || 'x' || ordx.ordx_si.si_height(l_still) || ' '
               || ordx.ordx_si.si_format(l_still);
    melde('STILL', 'si_chg_content: B01 gegen B02 getauscht', ja(l_text = '1280x720 -> 1920x1080 JFIF'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('STILL', 'si_chg_content: B01 gegen B02 getauscht', FALSE, fehlertext);
  END;
  BEGIN
    ordx.ordx_si.si_rgb_color(l_farbe, 100, 132, 177);
    melde('STILL', 'si_rgb_color', ja(l_farbe.redValue = 100 AND l_farbe.greenValue = 132 AND l_farbe.blueValue = 177),
          l_farbe.redValue || '/' || l_farbe.greenValue || '/' || l_farbe.blueValue);

    l_mittel := ordx.ordx_si.si_mk_avg_clr(l_farbe);
    l_ftr    := ordx.ordx_si.si_mk_ftr_list(l_mittel, 1, NULL, 0, NULL, 0, NULL, 0);
    l_mittel := ordx.ordx_si.si_get_avg_clr_ftr(l_ftr);
    l_n      := l_mittel.SI_AverageColorSpec.redValue;
    l_mittel := ordx.ordx_si.si_avg_clr_ftr(l_ftr);
    l_n2     := l_mittel.SI_AverageColorSpec.blueValue;
    melde('STILL', 'si_get_avg_clr_ftr, si_avg_clr_ftr', ja(l_n = 100 AND l_n2 = 177), 'Rot ' || l_n || ', Blau ' || l_n2);

    ordx.ordx_si.si_set_clr_hstgr_ftr(l_ftr, ordx.ordx_si.si_mk_clr_hstgr(l_farbe, 30), 2);
    l_histo := ordx.ordx_si.si_clr_hstgr_ftr(l_ftr);
    melde('STILL', 'si_set_clr_hstgr_ftr, si_clr_hstgr_ftr',
          ja(l_histo.SI_ColorsList.COUNT = 1 AND l_histo.SI_FrequenciesList(1) = 30
             AND ordx.ordx_si.si_get_clr_hstgr_ftr_w(l_ftr) = 2),
          l_histo.SI_ColorsList.COUNT || ' Farbe, Gewicht ' || ordx.ordx_si.si_get_clr_hstgr_ftr_w(l_ftr));

    -- nur Position und Textur desselben Bilds: Der Abstand zu sich selbst ist 0
    l_ftr := ordx.ordx_si.si_mk_ftr_list(NULL, 0, NULL, 0, ordx.ordx_si.si_find_pstnl_clr(l_still), 1, NULL, 0);
    ordx.ordx_si.si_set_pstnl_clr_ftr(l_ftr, ordx.ordx_si.si_find_pstnl_clr(l_still), 3);
    ordx.ordx_si.si_set_texture_ftr(l_ftr, ordx.ordx_si.si_find_texture(l_still), 4);
    l_n := CASE WHEN ordx.ordx_si.si_get_pstnl_clr_ftr(l_ftr) IS NOT NULL THEN 1 ELSE 0 END
           + CASE WHEN ordx.ordx_si.si_pstnl_clr_ftr(l_ftr) IS NOT NULL THEN 1 ELSE 0 END
           + CASE WHEN ordx.ordx_si.si_texture_ftr(l_ftr) IS NOT NULL THEN 1 ELSE 0 END;
    melde('STILL', 'si_set_pstnl_clr_ftr, si_get_pstnl_clr_ftr, si_pstnl_clr_ftr, si_texture_ftr',
          ja(l_n = 3 AND ordx.ordx_si.si_get_pstnl_clr_ftr_w(l_ftr) = 3 AND ordx.ordx_si.si_get_texture_ftr_w(l_ftr) = 4
             AND ordx.ordx_si.si_score_by_ftr_list(l_ftr, l_still) = 0),
          l_n || ' von 3 Merkmalen, Gewichte ' || ordx.ordx_si.si_get_pstnl_clr_ftr_w(l_ftr) || ' und '
          || ordx.ordx_si.si_get_texture_ftr_w(l_ftr) || ', Abstand zu sich selbst '
          || ordx.ordx_si.si_score_by_ftr_list(l_ftr, l_still));
  EXCEPTION
    WHEN OTHERS THEN
      melde('STILL', 'Farbe und Merkmalsliste', FALSE, fehlertext);
  END;
  wirft('STILL', 'si_rgb_color mit 256', 'DECLARE f ORDSYS.SI_Color; BEGIN ordx.ordx_si.si_rgb_color(f, 256, 0, 0); END;',
        -20707, 'ORDX');

  frei(l_blob);
  frei(l_blob2);
  frei(l_clob);
END ka_test_107;
/
