-- ===========================================================================
-- ORD_DEMO - Stufe 0b / Teil 3: Funktionstest - was leisten die ORDSYS-Typen
-- auf 21c noch?
--
-- Jeder Test laeuft als eigener dynamischer PL/SQL-Block. Kompilierfehler
-- (Methode/Signatur fehlt) und Laufzeitfehler (Implementierung entfernt)
-- werden abgefangen und als FEHLER mit Meldung festgehalten.
--
-- Container-Tests: Taugen die Typen als reine Datencontainer (Attribut-
-- Konstruktor, Attribute setzen und lesen)? Die Attribut-Konstruktoren
-- werden mit n-mal NULL aufgerufen (n aus ALL_TYPE_ATTRS), damit der Test
-- nicht von der Attributreihenfolge abhaengt.
-- Methoden-Tests: laufen auf diesen Containern.
--
-- WICHTIG: Die ORDSYS-Methoden laufen mit den Rechten des Aufrufers.
-- Unter SYS enden sie mit ORA-06598 - aussagekraeftig sind die Methoden-
-- Tests nur als normaler Benutzer (siehe 10_pruefung_benutzer.sql).
--
-- Nur lesend: es werden ausschliesslich temporaere LOBs benutzt.
-- Ausgabe: Ergebnistabelle als implizites Ergebnis + DBMS_OUTPUT.
-- Stand: 2. Fassung (nach Lauf 0b vom 20.12.2026)
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 3 Funktionstest ===
DECLARE
  c_sep    CONSTANT VARCHAR2(1) := CHR(31);

  -- Testmedien: 2x2-PNG (Meerblau, Gischt, Leuchtturmrot, Sand)
  --             und WAV 8 kHz, mono, 8 Bit, 16 Samples (eine Welle)
  c_png    CONSTANT VARCHAR2(200) :=
    '89504E470D0A1A0A0000000D4948445200000002000000020802000000FDD49A73' ||
    '0000001749444154785E636088EAF9FFFF3FC30939B90F77160000301507547E'   ||
    'CAD6440000000049454E44AE426082';
  c_wav    CONSTANT VARCHAR2(200) :=
    '524946463400000057415645666D74201000000001000100401F0000401F0000' ||
    '01000800646174611000000080A0BED2DCD2BEA08060422E242E4260';

  l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_png    BLOB;
  l_wav    BLOB;
  l_txt    BLOB;
  l_ok     PLS_INTEGER := 0;
  l_fehl   PLS_INTEGER := 0;
  l_cur    SYS_REFCURSOR;

  -- Codebausteine: Typ als reiner Container mit Testdaten in b
  l_quelle VARCHAR2(1000);
  l_bild   VARCHAR2(2000);
  l_audio  VARCHAR2(2000);
  l_video  VARCHAR2(2000);
  l_dok    VARCHAR2(2000);
  l_still  VARCHAR2(2000);

  FUNCTION lob_aus_raw(p_raw RAW) RETURN BLOB IS
    l BLOB;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l, TRUE);
    DBMS_LOB.WRITEAPPEND(l, UTL_RAW.LENGTH(p_raw), p_raw);
    RETURN l;
  END lob_aus_raw;

  -- 'NULL,NULL,...' passend zur Attributanzahl des Typs
  FUNCTION nullen(p_typ VARCHAR2) RETURN VARCHAR2 IS
    n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO n
      FROM all_type_attrs
     WHERE owner = 'ORDSYS'
       AND type_name = p_typ;
    IF n = 0 THEN
      RETURN 'NULL';
    END IF;
    RETURN RTRIM(RPAD('NULL,', 5 * n, 'NULL,'), ',');
  END nullen;

  PROCEDURE pruefe(p_bereich VARCHAR2,
                   p_test    VARCHAR2,
                   p_decl    VARCHAR2,
                   p_code    VARCHAR2,
                   p_daten   BLOB) IS
    l_info   VARCHAR2(4000);
    l_status VARCHAR2(10);
  BEGIN
    BEGIN
      EXECUTE IMMEDIATE
        'DECLARE b BLOB := :1; info VARCHAR2(4000) := ''ok''; ' || p_decl ||
        ' BEGIN ' || p_code || ' :2 := SUBSTR(info, 1, 4000); END;'
        USING IN p_daten, OUT l_info;
      l_status := 'OK';
      l_ok     := l_ok + 1;
    EXCEPTION
      WHEN OTHERS THEN
        l_status := 'FEHLER';
        l_fehl   := l_fehl + 1;
        l_info   := REPLACE(REPLACE(SQLERRM, CHR(10), ' '), c_sep, ' ');
    END;
    l_info := SUBSTR(NVL(l_info, '-'), 1, 3500);
    l_zeilen.EXTEND;
    l_zeilen(l_zeilen.COUNT) :=
      p_bereich || c_sep || p_test || c_sep || l_status || c_sep || l_info;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 9) || RPAD(p_test, 46) ||
                         RPAD(l_status, 8) || SUBSTR(l_info, 1, 160));
  END pruefe;

BEGIN
  DBMS_OUTPUT.PUT_LINE('Funktionstest als ' || USER || ' in ' ||
                       SYS_CONTEXT('USERENV', 'CON_NAME'));
  IF USER = 'SYS' THEN
    DBMS_OUTPUT.PUT_LINE('HINWEIS: Unter SYS enden alle ORDSYS-Methoden mit ORA-06598 ' ||
                         '(Invoker Rights). Aussagekraeftig sind hier nur die Container-Tests.');
  END IF;
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));

  l_png := lob_aus_raw(HEXTORAW(c_png));
  l_wav := lob_aus_raw(HEXTORAW(c_wav));
  l_txt := lob_aus_raw(UTL_RAW.CAST_TO_RAW(
             'Leuchtturm Westerheversand - Kuestenarchiv, Testdokument'));

  l_quelle := 'ORDSYS.ORDSource(' || nullen('ORDSOURCE') || ')';

  l_bild :=
    'img := ORDSYS.ORDImage(' || nullen('ORDIMAGE') || '); ' ||
    'img.source := ' || l_quelle || '; ' ||
    q'[img.source.localData := b; img.source.srcType := 'LOCAL'; ]' ||
    q'[img.source.local := 1; img.source.updateTime := SYSDATE; ]' ||
    q'[img.mimeType := 'image/png'; img.fileFormat := 'PNGF'; ]' ||
    q'[img.width := 2; img.height := 2; ]' ||
    q'[img.contentLength := DBMS_LOB.GETLENGTH(b); ]';

  l_audio :=
    'au := ORDSYS.ORDAudio(' || nullen('ORDAUDIO') || '); ' ||
    'au.source := ' || l_quelle || '; ' ||
    q'[au.source.localData := b; au.source.srcType := 'LOCAL'; au.source.local := 1; ]' ||
    q'[au.mimeType := 'audio/x-wav'; au.format := 'WAVE'; ]' ||
    q'[au.numberOfChannels := 1; au.samplingRate := 8000; au.sampleSize := 8; ]';

  l_video :=
    'vi := ORDSYS.ORDVideo(' || nullen('ORDVIDEO') || '); ' ||
    'vi.source := ' || l_quelle || '; ' ||
    q'[vi.source.localData := b; vi.source.srcType := 'LOCAL'; vi.source.local := 1; ]' ||
    q'[vi.mimeType := 'video/x-msvideo'; vi.width := 2; vi.height := 2; vi.frameRate := 1; ]';

  l_dok :=
    'dok := ORDSYS.ORDDoc(' || nullen('ORDDOC') || '); ' ||
    'dok.source := ' || l_quelle || '; ' ||
    q'[dok.source.localData := b; dok.source.srcType := 'LOCAL'; dok.source.local := 1; ]' ||
    q'[dok.mimeType := 'text/plain'; dok.contentLength := DBMS_LOB.GETLENGTH(b); ]';

  l_still :=
    'si := ORDSYS.SI_StillImage(' || nullen('SI_STILLIMAGE') || '); ' ||
    'si.content_SI := ' || l_quelle || '; ' ||
    q'[si.content_SI.localData := b; si.content_SI.srcType := 'LOCAL'; si.content_SI.local := 1; ]' ||
    q'[si.contentLength_SI := DBMS_LOB.GETLENGTH(b); si.format_SI := 'PNGF'; ]' ||
    q'[si.height_SI := 2; si.width_SI := 2; si.mimeType_ora := 'image/png'; ]';

  -- ---------------------------------------------------------------- QUELLE
  pruefe('QUELLE', 'ORDSource Container',
         'src ORDSYS.ORDSource;',
         'src := ' || l_quelle || '; ' ||
         q'[src.localData := b; src.srcType := 'LOCAL'; src.local := 1; ]' ||
         q'[info := 'local=' || src.local || ', ' || DBMS_LOB.GETLENGTH(src.localData) || ' Byte';]',
         l_png);

  pruefe('QUELLE', 'ORDSource.isLocal()',
         'src ORDSYS.ORDSource;',
         'src := ' || l_quelle || '; ' ||
         q'[src.localData := b; src.local := 1; ]' ||
         q'[info := CASE WHEN src.isLocal() THEN 'TRUE' ELSE 'FALSE' END;]',
         l_png);

  -- ------------------------------------------------------------------ BILD
  pruefe('BILD', 'ORDImage Container (Attribut-Konstruktor)',
         'img ORDSYS.ORDImage;',
         l_bild ||
         q'[info := img.mimeType || ' ' || img.width || 'x' || img.height || ', ' ]' ||
         q'[|| img.contentLength || ' Byte, local=' || img.source.local;]',
         l_png);

  pruefe('BILD', 'ORDImage() Standardkonstruktor',
         'img ORDSYS.ORDImage;',
         'img := ORDSYS.ORDImage();',
         l_png);

  pruefe('BILD', 'ORDImage(BLOB)',
         'img ORDSYS.ORDImage;',
         'img := ORDSYS.ORDImage(b);',
         l_png);

  pruefe('BILD', 'ORDImage(BLOB, 1) mit setProperties',
         'img ORDSYS.ORDImage;',
         q'[img := ORDSYS.ORDImage(b, 1); info := img.mimeType || ' ' || img.width || 'x' || img.height;]',
         l_png);

  pruefe('BILD', 'ORDImage.init()',
         'img ORDSYS.ORDImage;',
         'img := ORDSYS.ORDImage.init();',
         l_png);

  pruefe('BILD', 'getMimeType()',
         'img ORDSYS.ORDImage;',
         l_bild || 'info := img.getMimeType();',
         l_png);

  pruefe('BILD', 'getWidth() / getHeight()',
         'img ORDSYS.ORDImage;',
         l_bild || q'[info := img.getWidth() || 'x' || img.getHeight();]',
         l_png);

  pruefe('BILD', 'getContentLength()',
         'img ORDSYS.ORDImage;',
         l_bild || 'info := img.getContentLength();',
         l_png);

  pruefe('BILD', 'getContent()',
         'img ORDSYS.ORDImage;',
         l_bild || q'[info := DBMS_LOB.GETLENGTH(img.getContent()) || ' Byte';]',
         l_png);

  pruefe('BILD', 'isLocal()',
         'img ORDSYS.ORDImage;',
         l_bild || q'[info := CASE WHEN img.isLocal() THEN 'TRUE' ELSE 'FALSE' END;]',
         l_png);

  pruefe('BILD', 'checkProperties()',
         'img ORDSYS.ORDImage;',
         l_bild || q'[info := CASE WHEN img.checkProperties() THEN 'TRUE' ELSE 'FALSE' END;]',
         l_png);

  pruefe('BILD', 'setProperties()',
         'img ORDSYS.ORDImage;',
         l_bild || q'[img.setProperties(); info := img.fileFormat || ' ' || img.width || 'x' || img.height;]',
         l_png);

  pruefe('BILD', 'process(maxScale)',
         'img ORDSYS.ORDImage;',
         l_bild || q'[img.process('maxScale=1 1'); info := img.width || 'x' || img.height;]',
         l_png);

  pruefe('BILD', 'getMetadata(ALL)',
         'img ORDSYS.ORDImage; m SYS.XMLSequenceType;',
         l_bild || q'[m := img.getMetadata('ALL'); info := m.COUNT || ' Eintraege';]',
         l_png);

  pruefe('BILD', 'applyWatermark(Text)',
         'img ORDSYS.ORDImage; ziel ORDSYS.ORDImage; protokoll VARCHAR2(4000);',
         l_bild || q'[ziel := img; img.applyWatermark('Kuestenarchiv', ziel, protokoll); ]' ||
         q'[info := NVL(protokoll, 'ok');]',
         l_png);

  -- ------------------------------------------- BILD, relationale Schnittstelle
  pruefe('BILD-REL', 'ORD_IMAGE.getProperties(BLOB, ...)',
         'mt VARCHAR2(4000); w INTEGER; h INTEGER; ff VARCHAR2(4000); ' ||
         'cf VARCHAR2(4000); kf VARCHAR2(4000); cl INTEGER;',
         'ORDSYS.ORD_IMAGE.getProperties(b, mt, w, h, ff, cf, kf, cl); ' ||
         q'[info := mt || ' ' || w || 'x' || h || ' ' || ff;]',
         l_png);

  pruefe('BILD-REL', 'ORD_IMAGE.processCopy(BLOB, maxScale)',
         'ziel BLOB;',
         'DBMS_LOB.CREATETEMPORARY(ziel, TRUE); ' ||
         q'[ORDSYS.ORD_IMAGE.processCopy(b, 'maxScale=1 1', ziel); ]' ||
         q'[info := DBMS_LOB.GETLENGTH(ziel) || ' Byte';]',
         l_png);

  -- ---------------------------------------------------------- SQL/MM Still Image
  pruefe('SQL/MM', 'SI_StillImage Container (Attribut-Konstruktor)',
         'si ORDSYS.SI_StillImage;',
         l_still ||
         q'[info := si.mimeType_ora || ' ' || si.width_SI || 'x' || si.height_SI || ', ' ]' ||
         q'[|| si.contentLength_SI || ' Byte';]',
         l_png);

  pruefe('SQL/MM', 'SI_StillImage(BLOB)',
         'si ORDSYS.SI_StillImage;',
         'si := ORDSYS.SI_StillImage(b);',
         l_png);

  pruefe('SQL/MM', 'SI_MkStillImage1(BLOB)',
         'si ORDSYS.SI_StillImage;',
         'si := ORDSYS.SI_MkStillImage1(b);',
         l_png);

  pruefe('SQL/MM', 'SI_Color Container (Attribut-Konstruktor)',
         'c ORDSYS.SI_Color;',
         'c := ORDSYS.SI_Color(' || nullen('SI_COLOR') || '); ' ||
         q'[c.redValue := 0; c.greenValue := 90; c.blueValue := 140; ]' ||
         q'[info := 'RGB ' || c.redValue || '/' || c.greenValue || '/' || c.blueValue;]',
         l_png);

  pruefe('SQL/MM', 'SI_Color.SI_RGBColor()',
         'c ORDSYS.SI_Color;',
         'c := ORDSYS.SI_Color(' || nullen('SI_COLOR') || '); c.SI_RGBColor(0, 90, 140);',
         l_png);

  pruefe('SQL/MM', 'SI_MkRGBClr(0, 90, 140)',
         'c ORDSYS.SI_Color;',
         'c := ORDSYS.SI_MkRGBClr(0, 90, 140);',
         l_png);

  pruefe('SQL/MM', 'SI_AverageColor(Container)',
         'si ORDSYS.SI_StillImage; a ORDSYS.SI_AverageColor;',
         l_still || 'a := ORDSYS.SI_AverageColor(si);',
         l_png);

  pruefe('SQL/MM', 'SI_FindAvgClr(Container)',
         'si ORDSYS.SI_StillImage; a ORDSYS.SI_AverageColor;',
         l_still || 'a := ORDSYS.SI_FindAvgClr(si);',
         l_png);

  pruefe('SQL/MM', 'SI_ColorHistogram(Container)',
         'si ORDSYS.SI_StillImage; hi ORDSYS.SI_ColorHistogram;',
         l_still || 'hi := ORDSYS.SI_ColorHistogram(si);',
         l_png);

  pruefe('SQL/MM', 'SI_PositionalColor(Container)',
         'si ORDSYS.SI_StillImage; pc ORDSYS.SI_PositionalColor;',
         l_still || 'pc := ORDSYS.SI_PositionalColor(si);',
         l_png);

  pruefe('SQL/MM', 'SI_Texture(Container)',
         'si ORDSYS.SI_StillImage; tx ORDSYS.SI_Texture;',
         l_still || 'tx := ORDSYS.SI_Texture(si);',
         l_png);

  pruefe('SQL/MM', 'SI_GetThmbnl(Container)',
         'si ORDSYS.SI_StillImage; th ORDSYS.SI_StillImage;',
         l_still || 'th := ORDSYS.SI_GetThmbnl(si);',
         l_png);

  -- ----------------------------------------------------------------- AUDIO
  pruefe('AUDIO', 'ORDAudio Container (Attribut-Konstruktor)',
         'au ORDSYS.ORDAudio;',
         l_audio ||
         q'[info := au.mimeType || ', ' || au.samplingRate || ' Hz, ' || au.numberOfChannels || ' Kanal';]',
         l_wav);

  pruefe('AUDIO', 'ORDAudio() Standardkonstruktor',
         'au ORDSYS.ORDAudio;',
         'au := ORDSYS.ORDAudio();',
         l_wav);

  pruefe('AUDIO', 'getMimeType()',
         'au ORDSYS.ORDAudio;',
         l_audio || 'info := au.getMimeType();',
         l_wav);

  pruefe('AUDIO', 'setProperties(ctx)',
         'au ORDSYS.ORDAudio; ctx RAW(64);',
         l_audio || q'[au.setProperties(ctx); info := au.format || ', ' || au.samplingRate || ' Hz';]',
         l_wav);

  -- ----------------------------------------------------------------- VIDEO
  pruefe('VIDEO', 'ORDVideo Container (Attribut-Konstruktor)',
         'vi ORDSYS.ORDVideo;',
         l_video || q'[info := vi.mimeType || ' ' || vi.width || 'x' || vi.height;]',
         l_txt);

  pruefe('VIDEO', 'ORDVideo() Standardkonstruktor',
         'vi ORDSYS.ORDVideo;',
         'vi := ORDSYS.ORDVideo();',
         l_txt);

  pruefe('VIDEO', 'setProperties(ctx) ohne echtes Video',
         'vi ORDSYS.ORDVideo; ctx RAW(64);',
         l_video || 'vi.setProperties(ctx);',
         l_txt);

  -- ------------------------------------------------------------- DOKUMENT
  pruefe('DOK', 'ORDDoc Container (Attribut-Konstruktor)',
         'dok ORDSYS.ORDDoc;',
         l_dok || q'[info := dok.mimeType || ', ' || dok.contentLength || ' Byte';]',
         l_txt);

  pruefe('DOK', 'ORDDoc() Standardkonstruktor',
         'dok ORDSYS.ORDDoc;',
         'dok := ORDSYS.ORDDoc();',
         l_txt);

  pruefe('DOK', 'setProperties(ctx, FALSE)',
         'dok ORDSYS.ORDDoc; ctx RAW(64);',
         l_dok || q'[dok.setProperties(ctx, FALSE); info := dok.format || ' ' || dok.mimeType;]',
         l_txt);

  -- ------------------------------------------------------------------ OJVM
  pruefe('OJVM', 'Eigenschaft java.version',
         NULL,
         q'[info := dbms_java.get_ojvm_property('java.version');]',
         NULL);

  pruefe('OJVM', 'Eigenschaft java.awt.headless',
         NULL,
         q'[info := NVL(dbms_java.get_ojvm_property('java.awt.headless'), '(nicht gesetzt)');]',
         NULL);

  -- ------------------------------------------------------------- Ergebnis
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl) ||
                       '   OK: ' || l_ok || '   FEHLER: ' || l_fehl);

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
END;
/
