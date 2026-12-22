-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 91: Selbsttest als ORD_DEMO
--
-- Prueft das Fundament mit echten Tabellen: Medien als ORDSYS-Objekte
-- speichern und byte-genau zuruecklesen, SecureFile-Ablage, Art-Kopplung,
-- SRID-Pruefung, Kaskade, Sichten, Trigger, ORDX-Selbstauskunft und den
-- Zugriff auf das Directory ORD_DEMO_MEDIEN.
--
-- Alles laeuft in einer Transaktion und wird am Ende ZURUECKGEROLLT -
-- das Archiv bleibt leer (nur Sequenznummern werden verbraucht).
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 91 Selbsttest Stufe 1 ===
DECLARE
  c_sep    CONSTANT VARCHAR2(1) := CHR(31);

  -- Testmedien wie in Stufe 0: 2x2-PNG und WAV 8 kHz mono 8 Bit
  c_png    CONSTANT VARCHAR2(200) :=
    '89504E470D0A1A0A0000000D4948445200000002000000020802000000FDD49A73' ||
    '0000001749444154785E636088EAF9FFFF3FC30939B90F77160000301507547E'   ||
    'CAD6440000000049454E44AE426082';
  c_wav    CONSTANT VARCHAR2(200) :=
    '524946463400000057415645666D74201000000001000100401F0000401F0000' ||
    '01000800646174611000000080A0BED2DCD2BEA08060422E242E4260';

  l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok     PLS_INTEGER := 0;
  l_fehl   PLS_INTEGER := 0;
  l_cur    SYS_REFCURSOR;

  l_png    BLOB;
  l_wav    BLOB;
  l_txt    BLOB;
  l_lies   BLOB;
  l_datei  BFILE;

  l_sammlung_id NUMBER;
  l_ort_id      NUMBER;
  l_bild_id     NUMBER;
  l_audio_id    NUMBER;
  l_video_id    NUMBER;
  l_dok_id      NUMBER;

  l_bild   ORDSYS.ORDImage;
  l_still  ORDSYS.SI_StillImage;
  l_audio  ORDSYS.ORDAudio;
  l_video  ORDSYS.ORDVideo;
  l_dok    ORDSYS.ORDDoc;

  l_n      NUMBER;
  l_code   PLS_INTEGER;
  l_text   VARCHAR2(4000);
  l_text2  VARCHAR2(4000);
  l_datum  DATE;

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
    l_status VARCHAR2(10) := CASE WHEN p_ok THEN 'OK' ELSE 'FEHLER' END;
    l_info   VARCHAR2(3500) :=
      SUBSTR(NVL(REPLACE(REPLACE(p_info, CHR(10), ' '), c_sep, ' '), '-'), 1, 3500);
  BEGIN
    IF p_ok THEN l_ok := l_ok + 1; ELSE l_fehl := l_fehl + 1; END IF;
    l_zeilen.EXTEND;
    l_zeilen(l_zeilen.COUNT) :=
      p_bereich || c_sep || p_test || c_sep || l_status || c_sep || l_info;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 46) ||
                         RPAD(l_status, 8) || SUBSTR(l_info, 1, 140));
  END melde;

  FUNCTION lob_aus_raw(p_raw RAW) RETURN BLOB IS
    l BLOB;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l, TRUE);
    DBMS_LOB.WRITEAPPEND(l, UTL_RAW.LENGTH(p_raw), p_raw);
    RETURN l;
  END lob_aus_raw;

  FUNCTION quelle(p_daten BLOB) RETURN ORDSYS.ORDSource IS
  BEGIN
    -- localData, srcType, srcLocation, srcName, updateTime, local
    RETURN ORDSYS.ORDSource(p_daten, 'LOCAL', NULL, NULL, SYSDATE, 1);
  END quelle;

  FUNCTION ja_nein(p BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p THEN 'ja' WHEN NOT p THEN 'nein' ELSE '?' END;
  END ja_nein;

BEGIN
  l_png := lob_aus_raw(HEXTORAW(c_png));
  l_wav := lob_aus_raw(HEXTORAW(c_wav));
  l_txt := lob_aus_raw(UTL_RAW.CAST_TO_RAW(
             'Logbuch Leuchtturm Westerheversand - Testdokument Kuestenarchiv'));

  -- ------------------------------------------------------------ UMGEBUNG
  BEGIN
    SELECT default_tablespace INTO l_text FROM user_users;
    melde('UMGEBUNG', 'Benutzer und Standard-Tablespace',
          USER = 'ORD_DEMO' AND l_text = 'ORD_DEMO_DATA', USER || ' / ' || l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('UMGEBUNG', 'Benutzer und Standard-Tablespace', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT COUNT(*) INTO l_n FROM user_objects WHERE status <> 'VALID';
    melde('UMGEBUNG', 'Alle eigenen Objekte gueltig', l_n = 0, l_n || ' ungueltig');
  EXCEPTION WHEN OTHERS THEN
    melde('UMGEBUNG', 'Alle eigenen Objekte gueltig', FALSE, SQLERRM);
  END;

  BEGIN
    l_datei := BFILENAME('ORD_DEMO_MEDIEN', 'README.md');
    l_n := DBMS_LOB.FILEEXISTS(l_datei);
    IF l_n = 1 THEN
      melde('UMGEBUNG', 'Directory ORD_DEMO_MEDIEN lesbar', TRUE,
            'media/README.md gefunden, ' || DBMS_LOB.GETLENGTH(l_datei) || ' Byte');
    ELSE
      melde('UMGEBUNG', 'Directory ORD_DEMO_MEDIEN lesbar', FALSE,
            'media/README.md nicht gefunden - Pfad des Directory pruefen');
    END IF;
  EXCEPTION WHEN OTHERS THEN
    melde('UMGEBUNG', 'Directory ORD_DEMO_MEDIEN lesbar', FALSE, SQLERRM);
  END;

  -- ---------------------------------------------------------------- ORDX
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :s := ordx.ordx_info.stufe; END;'
      USING OUT l_text, OUT l_n;
    melde('ORDX', 'ORDX_INFO.version / stufe', l_n >= 1, 'Version ' || l_text || ', Stufe ' || l_n);
  EXCEPTION WHEN OTHERS THEN
    melde('ORDX', 'ORDX_INFO.version / stufe', FALSE, SQLERRM);
  END;

  BEGIN
    EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.jdk_version; END;' USING OUT l_text;
    melde('ORDX', 'ORDX_INFO.jdk_version', l_text IS NOT NULL, NVL(l_text, '(leer)'));
  EXCEPTION WHEN OTHERS THEN
    melde('ORDX', 'ORDX_INFO.jdk_version', FALSE, SQLERRM);
  END;

  BEGIN
    EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.ordsys_methoden_aktiv; END;' USING OUT l_text;
    melde('ORDX', 'ORDSYS-Methoden aktiv? (erwartet NEIN)', l_text = 'NEIN', l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('ORDX', 'ORDSYS-Methoden aktiv? (erwartet NEIN)', FALSE, SQLERRM);
  END;

  -- ---------------------------------------------------------- STAMMDATEN
  BEGIN
    INSERT INTO ka_sammlung (kuerzel, name, farbe)
    VALUES ('TEST_LEUCHTTURM', 'Test: Leuchttuerme', '#C81E1E')
    RETURNING sammlung_id INTO l_sammlung_id;
    melde('STAMM', 'Sammlung anlegen (ID per Trigger)', l_sammlung_id IS NOT NULL,
          'sammlung_id = ' || l_sammlung_id);
  EXCEPTION WHEN OTHERS THEN
    melde('STAMM', 'Sammlung anlegen (ID per Trigger)', FALSE, SQLERRM);
  END;

  BEGIN
    INSERT INTO ka_sammlung (kuerzel, name, farbe)
    VALUES ('TEST_FARBE', 'Test: falsche Farbe', 'rot');
    melde('STAMM', 'Farbcode-Pruefung (muss abweisen)', FALSE, 'falscher Farbcode wurde angenommen');
  EXCEPTION WHEN OTHERS THEN
    melde('STAMM', 'Farbcode-Pruefung (muss abweisen)', SQLCODE = -2290, SQLERRM);
  END;

  BEGIN
    INSERT INTO ka_ort (name, region, geometrie)
    VALUES ('TEST Westerheversand', 'Nordsee',
            MDSYS.SDO_GEOMETRY(2001, 8307, MDSYS.SDO_POINT_TYPE(8.64, 54.37, NULL), NULL, NULL))
    RETURNING ort_id INTO l_ort_id;
    melde('STAMM', 'Ort mit Punkt in SRID 8307 anlegen', l_ort_id IS NOT NULL, 'ort_id = ' || l_ort_id);
  EXCEPTION WHEN OTHERS THEN
    melde('STAMM', 'Ort mit Punkt in SRID 8307 anlegen', FALSE, SQLERRM);
  END;

  BEGIN
    INSERT INTO ka_ort (name, geometrie)
    VALUES ('TEST falsche SRID',
            MDSYS.SDO_GEOMETRY(2001, 4326, MDSYS.SDO_POINT_TYPE(8.64, 54.37, NULL), NULL, NULL));
    melde('STAMM', 'SRID-Pruefung (muss abweisen)', FALSE, 'SRID 4326 wurde angenommen');
  EXCEPTION WHEN OTHERS THEN
    -- ab 7b prueft der Spatial-Index auf KA_ORT.GEOMETRIE zuerst (ORA-29875
    -- mit ORA-13365), ohne Index die Bedingung KA_ORT_SRID_CK (ORA-02290)
    l_code := SQLCODE;
    l_text := SQLERRM;
    SELECT COUNT(*) INTO l_n FROM user_constraints
     WHERE constraint_name = 'KA_ORT_SRID_CK' AND status = 'ENABLED';
    melde('STAMM', 'SRID-Pruefung (muss abweisen)',
          l_n = 1 AND (l_code = -2290 OR l_code = -29875 AND INSTR(l_text, 'ORA-13365') > 0),
          CASE WHEN l_code = -29875 THEN 'vom Spatial-Index abgewiesen, ' END ||
          'KA_ORT_SRID_CK ' || CASE WHEN l_n = 1 THEN 'aktiv' ELSE 'FEHLT' END || ': ' || l_text);
  END;

  -- ---------------------------------------------------------------- BILD
  BEGIN
    INSERT INTO ka_medium (art, titel, sammlung_id, ort_id, dateiname)
    VALUES ('BILD', 'Test: Leuchtturm 2x2', l_sammlung_id, l_ort_id, 'test/leuchtturm.png')
    RETURNING medium_id INTO l_bild_id;

    -- source, height, width, contentLength, fileFormat, contentFormat, compressionFormat, mimeType
    l_bild := ORDSYS.ORDImage(quelle(l_png), 2, 2, DBMS_LOB.GETLENGTH(l_png),
                              'PNGF', '24BITRGB', 'DEFLATE', 'image/png');
    -- content_SI, contentLength_SI, format_SI, height_SI, width_SI, mimeType_ora,
    -- contentFormat_ora, compressionFormat_ora, retainFeatures_SI, averageColorSpec_ora,
    -- colorsList_ora, frequenciesList_ora, colorPositions_ora, textureEncoding_ora
    l_still := ORDSYS.SI_StillImage(quelle(l_png), DBMS_LOB.GETLENGTH(l_png), 'PNGF', 2, 2,
                                    'image/png', '24BITRGB', 'DEFLATE', 0,
                                    NULL, NULL, NULL, NULL, NULL);

    INSERT INTO ka_bild (medium_id, bild, vorschau, stillimage)
    VALUES (l_bild_id, l_bild, l_bild, l_still);
    melde('BILD', 'ORDImage + SI_StillImage speichern', TRUE, 'medium_id = ' || l_bild_id);
  EXCEPTION WHEN OTHERS THEN
    melde('BILD', 'ORDImage + SI_StillImage speichern', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT b.bild.mimeType, b.bild.width || 'x' || b.bild.height, b.bild.source.localData
      INTO l_text, l_text2, l_lies
      FROM ka_bild b
     WHERE b.medium_id = l_bild_id;
    melde('BILD', 'Zuruecklesen byte-genau',
          DBMS_LOB.COMPARE(l_lies, l_png) = 0,
          l_text || ' ' || l_text2 || ', ' || DBMS_LOB.GETLENGTH(l_lies) || ' Byte');
    melde('BILD', 'Ablage als SecureFile',
          DBMS_LOB.ISSECUREFILE(l_lies), 'SecureFile: ' || ja_nein(DBMS_LOB.ISSECUREFILE(l_lies)));
  EXCEPTION WHEN OTHERS THEN
    melde('BILD', 'Zuruecklesen', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT b.stillimage.mimeType_ora || ' ' || b.stillimage.width_SI || 'x' || b.stillimage.height_SI
      INTO l_text
      FROM ka_bild b
     WHERE b.medium_id = l_bild_id;
    melde('BILD', 'SI_StillImage zuruecklesen', l_text = 'image/png 2x2', l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('BILD', 'SI_StillImage zuruecklesen', FALSE, SQLERRM);
  END;

  BEGIN
    INSERT INTO ka_audio (medium_id, audio) VALUES (l_bild_id, NULL);
    melde('BILD', 'Art-Kopplung (Audio an Bild muss scheitern)', FALSE,
          'Audio-Datensatz an Bild-Medium wurde angenommen');
  EXCEPTION WHEN OTHERS THEN
    melde('BILD', 'Art-Kopplung (Audio an Bild muss scheitern)', SQLCODE = -2291, SQLERRM);
  END;

  -- --------------------------------------------------------------- AUDIO
  BEGIN
    INSERT INTO ka_medium (art, titel, sammlung_id, ort_id)
    VALUES ('AUDIO', 'Test: Ton 8 kHz', l_sammlung_id, l_ort_id)
    RETURNING medium_id INTO l_audio_id;

    -- description, source, format, mimeType, comments, encoding, numberOfChannels,
    -- samplingRate, sampleSize, compressionType, audioDuration
    l_audio := ORDSYS.ORDAudio('Testton', quelle(l_wav), 'WAVE', 'audio/x-wav', NULL,
                               'PCM', 1, 8000, 8, 'NONE', 0);
    INSERT INTO ka_audio (medium_id, audio) VALUES (l_audio_id, l_audio);

    SELECT a.audio.samplingRate, a.audio.source.localData
      INTO l_n, l_lies
      FROM ka_audio a
     WHERE a.medium_id = l_audio_id;
    melde('AUDIO', 'ORDAudio speichern und zuruecklesen',
          l_n = 8000 AND DBMS_LOB.COMPARE(l_lies, l_wav) = 0,
          l_n || ' Hz, ' || DBMS_LOB.GETLENGTH(l_lies) || ' Byte');
  EXCEPTION WHEN OTHERS THEN
    melde('AUDIO', 'ORDAudio speichern und zuruecklesen', FALSE, SQLERRM);
  END;

  -- --------------------------------------------------------------- VIDEO
  BEGIN
    INSERT INTO ka_medium (art, titel, sammlung_id)
    VALUES ('VIDEO', 'Test: Leuchtfeuer', l_sammlung_id)
    RETURNING medium_id INTO l_video_id;

    -- description, source, format, mimeType, comments, width, height, frameResolution,
    -- frameRate, videoDuration, numberOfFrames, compressionType, numberOfColors, bitRate
    l_video := ORDSYS.ORDVideo('Testclip', quelle(l_txt), 'AVI', 'video/x-msvideo', NULL,
                               2, 2, NULL, 1, 0, 0, 'MJPG', NULL, NULL);
    INSERT INTO ka_video (medium_id, video, standbild) VALUES (l_video_id, l_video, l_bild);

    SELECT v.video.mimeType || ' ' || v.video.width || 'x' || v.video.height || ', Standbild ' ||
           v.standbild.mimeType
      INTO l_text
      FROM ka_video v
     WHERE v.medium_id = l_video_id;
    melde('VIDEO', 'ORDVideo + Standbild speichern', TRUE, l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('VIDEO', 'ORDVideo + Standbild speichern', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------ DOKUMENT
  BEGIN
    INSERT INTO ka_medium (art, titel, sammlung_id)
    VALUES ('DOKUMENT', 'Test: Logbuch', l_sammlung_id)
    RETURNING medium_id INTO l_dok_id;

    -- source, format, mimeType, contentLength, comments
    l_dok := ORDSYS.ORDDoc(quelle(l_txt), 'TXT', 'text/plain', DBMS_LOB.GETLENGTH(l_txt), NULL);
    INSERT INTO ka_dokument (medium_id, dokument) VALUES (l_dok_id, l_dok);

    SELECT d.dokument.mimeType || ', ' || d.dokument.contentLength || ' Byte'
      INTO l_text
      FROM ka_dokument d
     WHERE d.medium_id = l_dok_id;
    melde('DOKUMENT', 'ORDDoc speichern und zuruecklesen', TRUE, l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('DOKUMENT', 'ORDDoc speichern und zuruecklesen', FALSE, SQLERRM);
  END;

  -- -------------------------------------------------------------- SICHTEN
  BEGIN
    SELECT COUNT(*), MAX(CASE WHEN art = 'BILD' THEN mime_type || ', ' || groesse_bytes || ' Byte' END)
      INTO l_n, l_text
      FROM ka_medium_uebersicht
     WHERE sammlung = 'TEST_LEUCHTTURM';
    melde('SICHTEN', 'KA_MEDIUM_UEBERSICHT (4 Medien)', l_n = 4, l_n || ' Zeilen, Bild: ' || l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('SICHTEN', 'KA_MEDIUM_UEBERSICHT (4 Medien)', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT COUNT(*),
           SUM(CASE WHEN o.foto IS NOT NULL THEN 1 ELSE 0 END) || ' Foto, ' ||
           SUM(CASE WHEN o.audio IS NOT NULL THEN 1 ELSE 0 END) || ' Audio, ' ||
           SUM(CASE WHEN o.video IS NOT NULL THEN 1 ELSE 0 END) || ' Video, ' ||
           SUM(CASE WHEN o.dokument IS NOT NULL THEN 1 ELSE 0 END) || ' Dokument'
      INTO l_n, l_text
      FROM online_media o
     WHERE o.sammlung = 'TEST_LEUCHTTURM';
    melde('SICHTEN', 'ONLINE_MEDIA (PM-Stil)', l_n = 4, l_text);
  EXCEPTION WHEN OTHERS THEN
    melde('SICHTEN', 'ONLINE_MEDIA (PM-Stil)', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------- TRIGGER
  BEGIN
    UPDATE ka_medium SET status = 'GELADEN' WHERE medium_id = l_bild_id;
    SELECT geaendert_am INTO l_datum FROM ka_medium WHERE medium_id = l_bild_id;
    melde('TRIGGER', 'geaendert_am bei UPDATE', l_datum IS NOT NULL,
          TO_CHAR(l_datum, 'DD.MM.YYYY HH24:MI:SS'));
  EXCEPTION WHEN OTHERS THEN
    melde('TRIGGER', 'geaendert_am bei UPDATE', FALSE, SQLERRM);
  END;

  BEGIN
    UPDATE ka_medium SET status = 'UNBEKANNT' WHERE medium_id = l_bild_id;
    melde('TRIGGER', 'Status-Pruefung (muss abweisen)', FALSE, 'Status UNBEKANNT wurde angenommen');
  EXCEPTION WHEN OTHERS THEN
    melde('TRIGGER', 'Status-Pruefung (muss abweisen)', SQLCODE = -2290, SQLERRM);
  END;

  -- -------------------------------------------------------------- KASKADE
  BEGIN
    DELETE FROM ka_medium WHERE medium_id = l_dok_id;
    SELECT COUNT(*) INTO l_n FROM ka_dokument WHERE medium_id = l_dok_id;
    melde('KASKADE', 'Medium loeschen entfernt Detailsatz', l_n = 0, l_n || ' Detailsaetze uebrig');
  EXCEPTION WHEN OTHERS THEN
    melde('KASKADE', 'Medium loeschen entfernt Detailsatz', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------ ABSCHLUSS
  ROLLBACK;

  BEGIN
    SELECT COUNT(*) INTO l_n FROM ka_sammlung WHERE kuerzel LIKE 'TEST%';
    melde('ABSCHLUSS', 'Zurueckgerollt, keine Testdaten uebrig', l_n = 0, l_n || ' Testsammlungen uebrig');
  EXCEPTION WHEN OTHERS THEN
    melde('ABSCHLUSS', 'Zurueckgerollt, keine Testdaten uebrig', FALSE, SQLERRM);
  END;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl) || '   OK: ' || l_ok || '   FEHLER: ' || l_fehl ||
                       CASE WHEN l_fehl = 0 THEN '   -> Stufe 1 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  DBMS_LOB.FREETEMPORARY(l_png);
  DBMS_LOB.FREETEMPORARY(l_wav);
  DBMS_LOB.FREETEMPORARY(l_txt);
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
