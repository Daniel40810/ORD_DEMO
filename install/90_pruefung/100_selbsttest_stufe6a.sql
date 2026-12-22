-- ===========================================================================
-- ORD_DEMO - Stufe 6 / 100: Selbsttest SQL/MM Still Image (als ORD_DEMO, Stand 6a)
--
-- Prueft ORDX_SI: Merkmale, Scores, das Bild SI_StillImage und den Umfang.
-- Sollwerte: media/merkmale.json (Merkmallauf der Engine ausserhalb der
-- Datenbank). Die OJVM muss auf dieselben Zahlen kommen, Stelle fuer Stelle.
-- Schreibt nur kurz in KA_BILD.STILLIMAGE und rollt das zurueck.
--
-- ENGINE    Version 0.6.x, Teilstufe ab 6a, Java = PL/SQL
-- MERKMAL   je Medium des Archivs (45 Bilder, 7 Standbilder): merkmalsbild aus
--           der Datei bzw. dem Einzelbild 1, alle vier Merkmale wie das Soll
-- SCORE     sechs Suchbilder gegen das ganze Archiv (vergleichen): vier Scores
--           und das gewogene Mittel; dazu die fuenf aehnlichsten. Ein Suchbild
--           auch ueber SI_FindAvgClr ... und SI_ScoreBy...
-- BILD      SI_StillImage anlegen (mit und ohne Format, mit Hoehe und Breite),
--           lesen, Inhalt tauschen, Format wandeln, Merkmale speichern und
--           loeschen, Thumbnails
-- SUCHE     Farbe, Teil eines Histogramms und Merkmalsliste als Vorgabe
-- SQL       Scores, Merkmale als Zeilen und SI_StillImage in KA_BILD
-- LEER      NULL-Regeln: Abfragen und Scores liefern NULL
-- FEHLER    ungueltige Angaben werfen ORA-207xx
-- KATALOG   Grenzwerte SI_VALUES und Merkmale je Format gegen ORDX
-- UMFANG    alle Funktionen und Prozeduren SI_... und alle Methoden der
--           SI-Typen von ORDSYS haben ein Gegenstueck in ORDX_SI
--
-- Der erste Lauf nach dem Einspielen dauert: Die OJVM fuehrt den neuen
-- Java-Code zunaechst interpretiert aus und uebersetzt ihn nach und nach.
--
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 100 Selbsttest Stufe 6a: SQL/MM Still Image (ORDX_SI) ===
DECLARE
  c_sep  CONSTANT VARCHAR2(1)   := CHR(31);
  c_dir  CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_b01  CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';
  c_b04  CONSTANT VARCHAR2(100) := 'bilder/b04_leuchtturm_travemuende_mittag.png';

  TYPE t_bilder IS TABLE OF ORDSYS.SI_StillImage INDEX BY VARCHAR2(10);

  l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok     PLS_INTEGER := 0;
  l_fehl   PLS_INTEGER := 0;
  l_info   PLS_INTEGER := 0;
  l_cur    SYS_REFCURSOR;
  l_soll   CLOB;
  l_t0     TIMESTAMP := SYSTIMESTAMP;
  l_t1     TIMESTAMP;
  l_text   VARCHAR2(4000);
  l_engine VARCHAR2(40);
  l_java   VARCHAR2(40);
  l_n      NUMBER;
  l_bilder t_bilder;
  l_jpg    BLOB;
  l_png    BLOB;
  l_lob    BLOB;
  l_bild   ORDSYS.SI_StillImage;
  l_bild2  ORDSYS.SI_StillImage;
  l_farbe  ORDSYS.SI_AverageColor;
  l_histo  ORDSYS.SI_ColorHistogram;
  l_pos    ORDSYS.SI_PositionalColor;
  l_textur ORDSYS.SI_Texture;
  l_liste  ORDSYS.SI_FeatureList;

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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 50) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN ja(a = b) OR (a IS NULL AND b IS NULL);
  END gleich;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  -- Zahl mit Punkt, unabhaengig von der Sitzung
  FUNCTION z(p NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(RTRIM(TO_CHAR(p, 'FM9999999990D9999', 'NLS_NUMERIC_CHARACTERS=''.,'''), '.'), 'NULL');
  END z;

  PROCEDURE frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  -- Datei aus media/ als temporaerer BLOB
  FUNCTION blob_aus_datei(p_datei VARCHAR2) RETURN BLOB IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_bf    BFILE := BFILENAME(c_dir, p_datei);
    l_neu   BLOB;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_neu, TRUE);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_neu, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    DBMS_LOB.FILECLOSE(l_bf);
    RETURN l_neu;
  END blob_aus_datei;

  PROCEDURE soll_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_datei BFILE := BFILENAME(c_dir, 'merkmale.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_soll, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_soll, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  END soll_laden;

  -- Kenndaten als "FORMAT BxH INHALT KOMPRESSION MIME"
  FUNCTION kenndaten(p ORDSYS.SI_StillImage) RETURN VARCHAR2 IS
  BEGIN
    IF p IS NULL THEN
      RETURN 'kein Bild';
    END IF;
    RETURN p.format_SI || ' ' || p.width_SI || 'x' || p.height_SI || ' ' || p.contentFormat_ora || ' '
           || p.compressionFormat_ora || ' ' || p.mimeType_ora;
  END kenndaten;

  -- Fuehrt einen Aufruf mit vorbereiteten Variablen aus: b = Bild als BLOB, c = eine
  -- Farbe, i = SI_StillImage aus b, i0 = NULL; info nimmt das Ergebnis auf. Wirft weiter.
  FUNCTION rufen(p_code VARCHAR2) RETURN VARCHAR2 IS
    l_erg VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE
      'DECLARE b BLOB := :b; info VARCHAR2(4000); c ORDSYS.SI_Color := ORDSYS.SI_Color(100, 150, 200);
         i ORDSYS.SI_StillImage; i0 ORDSYS.SI_StillImage; c0 ORDSYS.SI_Color; b0 BLOB;
         a ORDSYS.SI_AverageColor; a0 ORDSYS.SI_AverageColor; h ORDSYS.SI_ColorHistogram;
         h0 ORDSYS.SI_ColorHistogram; p ORDSYS.SI_PositionalColor; p0 ORDSYS.SI_PositionalColor;
         t ORDSYS.SI_Texture; t0 ORDSYS.SI_Texture; f ORDSYS.SI_FeatureList; f0 ORDSYS.SI_FeatureList;
         n NUMBER; l BLOB;
       BEGIN i := ordx.ordx_si.si_still_image(b); ' || p_code || ' :info := info; END;'
      USING IN l_png, OUT l_erg;
    RETURN l_erg;
  END rufen;

  -- der Aufruf muss p_code (z. B. -20707) werfen
  PROCEDURE wirft(p_test VARCHAR2, p_code VARCHAR2, p_nummer PLS_INTEGER) IS
    l_erg VARCHAR2(4000);
  BEGIN
    l_erg := rufen(p_code);
    melde('FEHLER', p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler: ' || l_erg);
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer, SQLERRM);
  END wirft;

  -- der Aufruf darf nicht werfen, info muss p_soll sein
  PROCEDURE laeuft(p_bereich VARCHAR2, p_test VARCHAR2, p_code VARCHAR2, p_soll VARCHAR2) IS
    l_erg VARCHAR2(4000);
  BEGIN
    l_erg := rufen(p_code);
    melde(p_bereich, p_test, gleich(l_erg, p_soll), NVL(l_erg, 'NULL')
          || CASE WHEN NOT gleich(l_erg, p_soll) THEN ' - erwartet ' || NVL(p_soll, 'NULL') END);
  EXCEPTION
    WHEN OTHERS THEN
      melde(p_bereich, p_test, FALSE, SQLERRM);
  END laeuft;

BEGIN
  -- ============================================================== ENGINE
  BEGIN
    melde('ENGINE', 'Version 0.6.x/0.7.x, Teilstufe ab 6a, Java = PL/SQL',
          ja(REGEXP_LIKE(ordx.ordx_info.version, '^0\.[67]\.') AND ordx.ordx_info.teilstufe >= '6a'
             AND ordx.ordx_info.engine_version = ordx.ordx_info.version),
          'PL/SQL ' || ordx.ordx_info.version || ', Java ' || ordx.ordx_info.engine_version ||
          ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version 0.6.x, Teilstufe ab 6a, Java = PL/SQL', FALSE, SQLERRM);
  END;

  -- ============================================================= MERKMAL
  BEGIN
    soll_laden;
    SELECT MAX(engine), MAX(java), COUNT(kennung) INTO l_engine, l_java, l_n
      FROM JSON_TABLE(l_soll, '$'
             COLUMNS (engine VARCHAR2(40) PATH '$.engine',
                      java   VARCHAR2(40) PATH '$.java',
                      NESTED PATH '$.merkmale[*]' COLUMNS (kennung VARCHAR2(10) PATH '$.kennung')));
    melde('MERKMAL', 'media/merkmale.json gelesen', l_n > 0,
          l_n || ' Medien, Sollwerte von Engine ' || l_engine || ' unter Java ' || l_java);
  EXCEPTION
    WHEN OTHERS THEN
      melde('MERKMAL', 'media/merkmale.json gelesen', FALSE,
            SQLERRM || ' - erst den Prueflauf der Engine laufen lassen (NetBeans: Run, F6)');
      l_n := 0;
  END;
  IF l_n > 0 THEN
    FOR m IN (SELECT *
                FROM JSON_TABLE(l_soll, '$.merkmale[*]'
                       COLUMNS (nr         FOR ORDINALITY,
                                kennung    VARCHAR2(10)   PATH '$.kennung',
                                datei      VARCHAR2(400)  PATH '$.datei',
                                aus        VARCHAR2(10)   PATH '$.aus',
                                farbe      VARCHAR2(10)   PATH '$.farbe',
                                histogramm VARCHAR2(4000) PATH '$.histogramm',
                                positionen VARCHAR2(200)  PATH '$.positionen',
                                textur     VARCHAR2(200)  PATH '$.textur'))
               ORDER BY nr) LOOP
      DECLARE
        l_si   ORDSYS.SI_StillImage;
        l_film BLOB;
        l_json VARCHAR2(32767);
        l_ist  VARCHAR2(4000);
        l_s    VARCHAR2(4000) := m.farbe || '|' || m.histogramm || '|' || m.positionen || '|' || m.textur;
        l_tp   TIMESTAMP := SYSTIMESTAMP;
      BEGIN
        IF m.aus = 'STANDBILD' THEN
          l_json := ordx.ordx_format.einzelbild(
                      ORDSYS.ORDSource(NULL, 'FILE', c_dir, m.datei, SYSDATE, 0), 1, l_film);
          ordx.ordx_fehler.pruefen(l_json);
          l_si := ordx.ordx_si.merkmalsbild(l_film);
          frei(l_film);
        ELSE
          l_si := ordx.ordx_si.merkmalsbild(BFILENAME(c_dir, m.datei));
        END IF;
        l_ist := ordx.ordx_si.merkmalstext(l_si);
        l_bilder(m.kennung) := l_si;
        melde('MERKMAL', m.kennung || ' ' || LOWER(m.aus),
              gleich(l_ist, l_s) AND ja(l_si.retainFeatures_SI = 1) AND l_si.content_SI IS NULL
              AND l_si.width_SI > 0,
              CASE WHEN gleich(l_ist, l_s)
                   THEN 'Farbe ' || m.farbe || ', ' || l_si.colorsList_ora.COUNT || ' Farben, Textur ' || m.textur
                   ELSE 'soll ' || SUBSTR(l_s, 1, 60) || ' ... ' || m.textur || ' ist ' || SUBSTR(l_ist, 1, 60)
                        || ' ... ' || SUBSTR(l_ist, INSTR(l_ist, '|', -1) + 1) END
              || ', ' || ms_seit(l_tp) || ' ms');
      EXCEPTION
        WHEN OTHERS THEN
          frei(l_film);
          melde('MERKMAL', m.kennung || ' ' || LOWER(m.aus), FALSE, SQLERRM);
      END;
    END LOOP;
  END IF;

  -- =============================================================== SCORE
  IF l_bilder.COUNT > 0 THEN
    FOR g IN (SELECT DISTINCT gesucht
                FROM JSON_TABLE(l_soll, '$.scores[*]' COLUMNS (gesucht VARCHAR2(10) PATH '$.gesucht'))
               ORDER BY gesucht) LOOP
      DECLARE
        l_f     NUMBER;
        l_h     NUMBER;
        l_p     NUMBER;
        l_t     NUMBER;
        l_m     NUMBER;
        l_paare PLS_INTEGER := 0;
        l_falsch PLS_INTEGER := 0;
        l_erste VARCHAR2(400);
        l_rang  SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
        l_ist   VARCHAR2(400);
        l_s     VARCHAR2(400);
      BEGIN
        l_t1 := SYSTIMESTAMP;
        FOR s IN (SELECT *
                    FROM JSON_TABLE(l_soll, '$.scores[*]'
                           COLUMNS (gesucht    VARCHAR2(10) PATH '$.gesucht',
                                    bild       VARCHAR2(10) PATH '$.bild',
                                    farbe      NUMBER       PATH '$.farbe',
                                    histogramm NUMBER       PATH '$.histogramm',
                                    position   NUMBER       PATH '$.position',
                                    textur     NUMBER       PATH '$.textur',
                                    zusammen   NUMBER       PATH '$.zusammen'))
                   WHERE gesucht = g.gesucht) LOOP
          l_paare := l_paare + 1;
          IF l_bilder.EXISTS(s.gesucht) AND l_bilder.EXISTS(s.bild) THEN
            ordx.ordx_si.vergleichen(l_bilder(s.gesucht), l_bilder(s.bild), l_f, l_h, l_p, l_t);
            l_m := ROUND((l_f + l_h + l_p + l_t) / 4, 4);
          ELSE
            l_m := NULL;
          END IF;
          IF NOT ja(l_f = s.farbe AND l_h = s.histogramm AND l_p = s.position AND l_t = s.textur
                    AND l_m = s.zusammen) THEN
            l_falsch := l_falsch + 1;
            IF l_erste IS NULL THEN
              l_erste := '; ' || s.bild || ' soll ' || z(s.farbe) || '/' || z(s.histogramm) || '/' || z(s.position)
                         || '/' || z(s.textur) || '/' || z(s.zusammen) || ' ist ' || z(l_f) || '/' || z(l_h)
                         || '/' || z(l_p) || '/' || z(l_t) || '/' || z(l_m);
            END IF;
          END IF;
          IF s.bild <> s.gesucht AND l_m IS NOT NULL THEN
            l_rang.EXTEND;
            l_rang(l_rang.COUNT) := TO_CHAR(ROUND(l_m * 10000), 'FM0000000') || s.bild;
          END IF;
        END LOOP;
        melde('SCORE', g.gesucht || ' gegen das Archiv', l_paare > 0 AND l_falsch = 0,
              l_paare || ' Vergleiche, ' || l_falsch || ' abweichend, ' || ms_seit(l_t1) || ' ms' || l_erste);
        SELECT LISTAGG(kennung, ',') WITHIN GROUP (ORDER BY platz) INTO l_ist
          FROM (SELECT SUBSTR(column_value, 8) AS kennung,
                       ROW_NUMBER() OVER (ORDER BY column_value) AS platz
                  FROM TABLE(l_rang))
         WHERE platz <= 5;
        SELECT MAX(treffer) INTO l_s
          FROM JSON_TABLE(l_soll, '$.treffer[*]' COLUMNS (kennung VARCHAR2(10) PATH '$.kennung',
                                                          treffer VARCHAR2(400) PATH '$.treffer'))
         WHERE kennung = g.gesucht;
        melde('SCORE', g.gesucht || ': die fuenf aehnlichsten', gleich(l_ist, l_s),
              l_ist || CASE WHEN NOT gleich(l_ist, l_s) THEN ' - erwartet ' || l_s END);
      EXCEPTION
        WHEN OTHERS THEN
          melde('SCORE', g.gesucht || ' gegen das Archiv', FALSE, SQLERRM);
      END;
    END LOOP;

    -- dasselbe ueber die Funktionen des Standards: B01 gegen B02
    BEGIN
      l_farbe  := ordx.ordx_si.si_find_avg_clr(l_bilder('B01'));
      l_histo  := ordx.ordx_si.si_find_clr_hstgr(l_bilder('B01'));
      l_pos    := ordx.ordx_si.si_find_pstnl_clr(l_bilder('B01'));
      l_textur := ordx.ordx_si.si_find_texture(l_bilder('B01'));
      l_liste  := ordx.ordx_si.si_mk_ftr_list(l_farbe, 1, l_histo, 1, l_pos, 1, l_textur, 1);
      SELECT s.farbe || '/' || s.histogramm || '/' || s.position || '/' || s.textur || '/' || s.zusammen INTO l_text
        FROM JSON_TABLE(l_soll, '$.scores[*]'
               COLUMNS (gesucht    VARCHAR2(10) PATH '$.gesucht',
                        bild       VARCHAR2(10) PATH '$.bild',
                        farbe      VARCHAR2(20) PATH '$.farbe',
                        histogramm VARCHAR2(20) PATH '$.histogramm',
                        position   VARCHAR2(20) PATH '$.position',
                        textur     VARCHAR2(20) PATH '$.textur',
                        zusammen   VARCHAR2(20) PATH '$.zusammen')) s
       WHERE gesucht = 'B01' AND bild = 'B02';
      DECLARE
        l_fkt VARCHAR2(400);
        l_mth VARCHAR2(400);
      BEGIN
        l_fkt := z(ordx.ordx_si.si_score_by_avg_clr(l_farbe, l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score_by_clr_hstgr(l_histo, l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score_by_pstnl_clr(l_pos, l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score_by_texture(l_textur, l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score_by_ftr_list(l_liste, l_bilder('B02')));
        melde('SCORE', 'SI_Find... und SI_ScoreBy... (B01 gegen B02)', gleich(l_fkt, l_text),
              l_fkt || CASE WHEN NOT gleich(l_fkt, l_text) THEN ' - erwartet ' || l_text END);
        l_mth := z(ordx.ordx_si.si_score(ordx.ordx_si.si_average_color(l_bilder('B01')), l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score(ordx.ordx_si.si_color_histogram(l_bilder('B01')), l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score(ordx.ordx_si.si_positional_color(l_bilder('B01')), l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score(ordx.ordx_si.si_texture(l_bilder('B01')), l_bilder('B02'))) || '/'
              || z(ordx.ordx_si.si_score(l_liste, l_bilder('B02')));
        melde('SCORE', 'Konstruktoren und SI_Score (B01 gegen B02)', gleich(l_mth, l_text),
              l_mth || CASE WHEN NOT gleich(l_mth, l_text) THEN ' - erwartet ' || l_text END);
      END;
    EXCEPTION
      WHEN OTHERS THEN
        melde('SCORE', 'SI_Find... und SI_ScoreBy... (B01 gegen B02)', FALSE, SQLERRM);
    END;
  END IF;

  -- ================================================================ BILD
  BEGIN
    l_jpg := blob_aus_datei(c_b01);
    l_png := blob_aus_datei(c_b04);
    l_bild := ordx.ordx_si.si_mk_still_image1(l_png);
    melde('BILD', 'SI_MkStillImage1',
          gleich(kenndaten(l_bild), 'PNGF 1024x768 24BITRGB DEFLATE image/png')
          AND l_bild.contentLength_SI = DBMS_LOB.GETLENGTH(l_png) AND l_bild.retainFeatures_SI = 0
          AND l_bild.colorsList_ora IS NULL,
          kenndaten(l_bild) || ', ' || l_bild.contentLength_SI || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', 'SI_MkStillImage1', FALSE, SQLERRM);
  END;
  laeuft('BILD', 'SI_MkStillImage2 mit pngf',
         'info := ordx.ordx_si.si_mk_still_image2(b, '' pngf '').format_SI;', 'PNGF');
  laeuft('BILD', 'SI_StillImage mit Hoehe und Breite: Bild gilt',
         'i := ordx.ordx_si.si_still_image(b, ''PNGF'', 5, 7); info := i.width_SI || ''x'' || i.height_SI;',
         '1024x768');
  laeuft('BILD', 'ORA_SI_MkStillImage, Format ohne Leser',
         'l := HEXTORAW(''D0CF11E0A1B11AE100000000''); i := ordx.ordx_si.ora_si_mk_still_image(l, ''fpix'', 5, 7); '
         || 'info := i.format_SI || '' '' || i.width_SI || ''x'' || i.height_SI || '' '' || i.contentLength_SI '
         || '|| '' Score '' || NVL(TO_CHAR(ordx.ordx_si.si_score(ordx.ordx_si.si_mk_avg_clr(c), i)), ''NULL'');',
         'FPIX 7x5 12 Score NULL');
  laeuft('BILD', 'SI_GetWidth, Height, Format, Lngth, Content',
         'info := ordx.ordx_si.si_get_width(i) || ''x'' || ordx.ordx_si.si_get_height(i) || '' '' '
         || '|| ordx.ordx_si.si_get_format(i) || '' '' || CASE WHEN ordx.ordx_si.si_get_content_lngth(i) '
         || '= DBMS_LOB.GETLENGTH(ordx.ordx_si.si_get_content(i)) THEN ''Laenge passt'' END;',
         '1024x768 PNGF Laenge passt');
  laeuft('BILD', 'SI_Width, SI_Height, SI_Format, SI_ContentLength',
         'info := ordx.ordx_si.si_width(i) || ''x'' || ordx.ordx_si.si_height(i) || '' '' '
         || '|| ordx.ordx_si.si_format(i) || '' '' || CASE WHEN ordx.ordx_si.si_content_length(i) '
         || '= DBMS_LOB.GETLENGTH(ordx.ordx_si.si_content(i)) THEN ''Laenge passt'' END;',
         '1024x768 PNGF Laenge passt');
  BEGIN
    -- Merkmale speichern: danach steht im Bild dasselbe, was sonst jedes Mal gerechnet wird
    l_bild := ordx.ordx_si.si_still_image(l_png);
    l_text := ordx.ordx_si.merkmalstext(l_bild);
    ordx.ordx_si.si_init_features(l_bild);
    melde('BILD', 'SI_InitFeatures, SI_RetainFeatures',
          ja(ordx.ordx_si.si_retain_features(l_bild)) AND ordx.ordx_si.si_retain_features_nr(l_bild) = 1
          AND gleich(ordx.ordx_si.merkmalstext(l_bild), l_text) AND l_bild.colorsList_ora.COUNT > 1
          AND l_bild.colorsList_ora.COUNT = l_bild.frequenciesList_ora.COUNT AND l_bild.colorPositions_ora.COUNT = 9
          AND l_bild.textureEncoding_ora.COUNT = 5,
          l_bild.colorsList_ora.COUNT || ' Farben, ' || l_bild.colorPositions_ora.COUNT || ' Felder, '
          || l_bild.textureEncoding_ora.COUNT || ' Texturwerte');
    IF l_bilder.EXISTS('B04') THEN
      melde('BILD', 'Merkmale aus BLOB und BFILE gleich', gleich(l_text, ordx.ordx_si.merkmalstext(l_bilder('B04'))),
            SUBSTR(l_text, 1, 60) || ' ...');
    END IF;
    l_bild2 := ordx.ordx_si.merkmalsbild(ordx.ordx_image.init('FILE', c_dir, c_b04));
    melde('BILD', 'merkmalsbild(ORDImage)', gleich(ordx.ordx_si.merkmalstext(l_bild2), l_text)
          AND gleich(kenndaten(l_bild2), kenndaten(l_bild)) AND l_bild2.content_SI IS NULL, kenndaten(l_bild2));

    -- anderer Inhalt im selben Format, dann ein anderes Format
    l_text := kenndaten(ordx.ordx_si.si_get_sized_thmbnl(l_bild, 90, 120));
    melde('BILD', 'SI_GetSizedThmbnl(Bild, Hoehe 90, Breite 120)', ja(l_text LIKE 'PNGF 120x90 %'), l_text);
    l_text := kenndaten(ordx.ordx_si.si_thumbnail(l_bild));
    melde('BILD', 'SI_Thumbnail(Bild)', ja(l_text LIKE 'PNGF 80x60 %'), l_text);
    ordx.ordx_si.si_set_content(l_bild, ordx.ordx_si.si_get_content(ordx.ordx_si.si_get_sized_thmbnl(l_bild, 90, 120)));
    l_text := ordx.ordx_si.merkmalstext(l_bild);
    ordx.ordx_si.si_clear_features(l_bild);
    melde('BILD', 'SI_SetContent rechnet gespeicherte Merkmale neu',
          ja(l_bild.width_SI = 120 AND l_bild.height_SI = 90)
          AND gleich(ordx.ordx_si.merkmalstext(l_bild), l_text)
          AND NOT gleich(l_text, ordx.ordx_si.merkmalstext(l_bild2)),
          kenndaten(l_bild) || ', ' || SUBSTR(l_text, 1, 40) || ' ...');
    melde('BILD', 'SI_ClearFeatures', ja(ordx.ordx_si.si_retain_features_nr(l_bild) = 0)
          AND l_bild.averageColorSpec_ora IS NULL AND l_bild.colorsList_ora IS NULL
          AND l_bild.frequenciesList_ora IS NULL AND l_bild.colorPositions_ora IS NULL
          AND l_bild.textureEncoding_ora IS NULL, 'retainFeatures_SI = ' || l_bild.retainFeatures_SI);
    ordx.ordx_si.si_change_format(l_bild, 'bmpf');
    melde('BILD', 'SI_ChangeFormat PNGF -> BMPF (verlustfrei)',
          ja(kenndaten(l_bild) LIKE 'BMPF 120x90 % image/%bmp%')
          AND l_bild.contentLength_SI = DBMS_LOB.GETLENGTH(l_bild.content_SI.localData)
          AND gleich(ordx.ordx_si.merkmalstext(l_bild), l_text),
          kenndaten(l_bild) || ', ' || l_bild.contentLength_SI || ' Byte, Merkmale gleich');
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', 'SI_InitFeatures, SI_SetContent, SI_ChangeFormat', FALSE, SQLERRM);
  END;

  -- =============================================================== SUCHE
  IF l_bilder.EXISTS('B01') THEN
    BEGIN
      -- Farbe: Abstand im RGB-Wuerfel, hier von Hand nachgerechnet
      l_n := ROUND(100 * SQRT((POWER(l_bilder('B01').averageColorSpec_ora.redValue - 100, 2)
                               + POWER(l_bilder('B01').averageColorSpec_ora.greenValue - 150, 2)
                               + POWER(l_bilder('B01').averageColorSpec_ora.blueValue - 200, 2))
                              / (3 * 255 * 255)), 4);
      l_farbe := ordx.ordx_si.si_mk_avg_clr(ordx.ordx_si.si_mk_rgb_clr(100, 150, 200));
      melde('SUCHE', 'Farbe 100/150/200 gegen B01', ja(ordx.ordx_si.si_score(l_farbe, l_bilder('B01')) = l_n),
            z(ordx.ordx_si.si_score(l_farbe, l_bilder('B01'))) || ', gerechnet ' || z(l_n));

      -- die groesste Farbe des Histogramms: bis zu ihrem Anteil passt sie genau, darueber nicht
      l_histo := ordx.ordx_si.si_mk_clr_hstgr(l_bilder('B01').colorsList_ora(1),
                                              FLOOR(l_bilder('B01').frequenciesList_ora(1)));
      l_n := ordx.ordx_si.si_score(l_histo, l_bilder('B01'));
      l_histo := ordx.ordx_si.si_mk_clr_hstgr(l_bilder('B01').colorsList_ora(1), 100);
      melde('SUCHE', 'Teil des Histogramms', l_n = 0 AND ordx.ordx_si.si_score(l_histo, l_bilder('B01')) > 0,
            FLOOR(l_bilder('B01').frequenciesList_ora(1)) || ' Prozent davon: ' || z(l_n) || ', 100 Prozent: '
            || z(ordx.ordx_si.si_score(l_histo, l_bilder('B01'))));

      -- Farbe fuer Farbe angehaengt = aus den Listen gebaut = aus dem Bild
      l_histo := ordx.ordx_si.si_color_histogram(l_bilder('B01').colorsList_ora(1),
                                                 l_bilder('B01').frequenciesList_ora(1));
      FOR i IN 2 .. l_bilder('B01').colorsList_ora.COUNT LOOP
        ordx.ordx_si.si_append(l_histo, l_bilder('B01').colorsList_ora(i), l_bilder('B01').frequenciesList_ora(i));
      END LOOP;
      melde('SUCHE', 'SI_Append: Histogramm Farbe fuer Farbe',
            ja(l_histo.SI_ColorsList.COUNT = l_bilder('B01').colorsList_ora.COUNT
               AND ordx.ordx_si.si_score(l_histo, l_bilder('B01')) = 0
               AND ordx.ordx_si.si_score(ordx.ordx_si.si_array_clr_hstgr(l_bilder('B01').colorsList_ora,
                                           l_bilder('B01').frequenciesList_ora), l_bilder('B01')) = 0),
            l_histo.SI_ColorsList.COUNT || ' Farben, Score ' || z(ordx.ordx_si.si_score(l_histo, l_bilder('B01'))));
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'Farbe und Histogramm als Vorgabe', FALSE, SQLERRM);
    END;
    BEGIN
      -- Merkmalsliste: gewogenes Mittel, fehlende Merkmale und Gewicht 0 zaehlen nicht
      l_liste := ordx.ordx_si.si_feature_list(l_farbe, 3, NULL, 5, NULL, NULL, NULL, -1);
      melde('SUCHE', 'SI_FeatureList: Merkmal NULL hat Gewicht 0',
            ja(ordx.ordx_si.si_get_avg_clr_ftr_w(l_liste) = 3 AND ordx.ordx_si.si_get_clr_hstgr_ftr_w(l_liste) = 0
               AND ordx.ordx_si.si_get_pstnl_clr_ftr_w(l_liste) = 0 AND ordx.ordx_si.si_get_texture_ftr_w(l_liste) = 0
               AND ordx.ordx_si.si_score(l_liste, l_bilder('B01')) = ordx.ordx_si.si_score(l_farbe, l_bilder('B01'))),
            z(ordx.ordx_si.si_avg_clr_ftr_wght(l_liste)) || '/' || z(ordx.ordx_si.si_clr_hstgr_ftr_wght(l_liste)) || '/'
            || z(ordx.ordx_si.si_pstnl_clr_ftr_wght(l_liste)) || '/' || z(ordx.ordx_si.si_texture_ftr_wght(l_liste)));
      l_textur := ordx.ordx_si.si_find_texture(l_bilder('B02'));
      ordx.ordx_si.si_set_feature(l_liste, l_textur, 1.5);
      l_n := ROUND((3 * ordx.ordx_si.si_score(l_farbe, l_bilder('B01'))
                    + 1.5 * ordx.ordx_si.si_score(l_textur, l_bilder('B01'))) / 4.5, 4);
      melde('SUCHE', 'SI_SetFeature: Farbe 3, Textur 1.5',
            ja(ordx.ordx_si.si_score(l_liste, l_bilder('B01')) = l_n)
            AND ordx.ordx_si.si_get_texture_ftr(l_liste) IS NOT NULL AND ordx.ordx_si.si_get_clr_hstgr_ftr(l_liste) IS NULL,
            z(ordx.ordx_si.si_score(l_liste, l_bilder('B01'))) || ', gerechnet ' || z(l_n));
      ordx.ordx_si.si_set_avg_clr_ftr(l_liste, l_farbe, 0);
      ordx.ordx_si.si_set_texture_ftr(l_liste, l_textur, 0);
      melde('SUCHE', 'alle Gewichte 0 -> NULL', ordx.ordx_si.si_score(l_liste, l_bilder('B01')) IS NULL,
            z(ordx.ordx_si.si_score(l_liste, l_bilder('B01'))));
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'Merkmalsliste', FALSE, SQLERRM);
    END;
  END IF;

  -- ================================================================= SQL
  IF l_bilder.EXISTS('B01') THEN
    BEGIN
      l_bild  := l_bilder('B01');
      l_farbe := ordx.ordx_si.si_find_avg_clr(l_bilder('B02'));
      SELECT ordx.ordx_si.si_score_by_avg_clr(l_farbe, l_bild) INTO l_n FROM dual;
      melde('SQL', 'Score in einer Abfrage', ja(l_n = ordx.ordx_si.si_score_by_avg_clr(l_farbe, l_bild)), z(l_n));
      SELECT ordx.ordx_si.merkmalstext(l_bild) INTO l_text FROM dual;
      melde('SQL', 'merkmalstext in einer Abfrage', gleich(l_text, ordx.ordx_si.merkmalstext(l_bild)),
            SUBSTR(l_text, 1, 60) || ' ...');
    EXCEPTION
      WHEN OTHERS THEN
        melde('SQL', 'Score in einer Abfrage', FALSE, SQLERRM);
    END;
  END IF;
  SELECT COUNT(*) INTO l_n
    FROM ka_medium m JOIN ka_bild b ON b.medium_id = m.medium_id
   WHERE m.kennung IN ('B01', 'B02', 'B04') AND b.bild IS NOT NULL;
  IF NOT l_bilder.EXISTS('B01') OR NOT l_bilder.EXISTS('B02') OR NOT l_bilder.EXISTS('B04') THEN
    melde('SQL', 'SI_StillImage in KA_BILD', NULL, 'ohne die Merkmale aus dem Bereich MERKMAL uebersprungen');
  ELSIF l_n < 3 THEN
    melde('SQL', 'SI_StillImage in KA_BILD', NULL, 'Kuestenarchiv nicht geladen - uebersprungen (@install/laden.sql)');
  ELSE
    BEGIN
      SAVEPOINT vor_sql;
      -- aus dem gespeicherten Original, ohne Umweg ueber PL/SQL
      UPDATE ka_bild b
         SET b.stillimage = ordx.ordx_si.merkmalsbild(b.bild)
       WHERE b.medium_id IN (SELECT medium_id FROM ka_medium WHERE kennung IN ('B01', 'B02', 'B04'));
      l_n := 0;
      l_text := NULL;
      FOR r IN (SELECT m.kennung, ordx.ordx_si.merkmalstext(b.stillimage) AS merkmale
                  FROM ka_medium m JOIN ka_bild b ON b.medium_id = m.medium_id
                 WHERE m.kennung IN ('B01', 'B02', 'B04')
                 ORDER BY m.kennung) LOOP
        IF gleich(r.merkmale, ordx.ordx_si.merkmalstext(l_bilder(r.kennung))) THEN
          l_n := l_n + 1;
        ELSE
          l_text := l_text || ' ' || r.kennung || ' ' || SUBSTR(r.merkmale, 1, 60);
        END IF;
      END LOOP;
      melde('SQL', 'UPDATE KA_BILD mit merkmalsbild(bild)', l_n = 3, l_n || ' von 3 wie aus der Datei' || l_text);

      SELECT b.stillimage.averageColorSpec_ora.redValue || '/' || b.stillimage.format_SI || '/'
             || b.stillimage.width_SI || '/' || CASE WHEN b.stillimage.content_SI IS NULL THEN 'ohne Inhalt' END
        INTO l_text
        FROM ka_medium m JOIN ka_bild b ON b.medium_id = m.medium_id
       WHERE m.kennung = 'B01';
      melde('SQL', 'Attribute lesen', gleich(l_text, l_bilder('B01').averageColorSpec_ora.redValue || '/JFIF/'
            || l_bilder('B01').width_SI || '/ohne Inhalt'), l_text);

      l_n := 0;
      FOR i IN 1 .. l_bilder('B01').colorsList_ora.COUNT LOOP
        l_n := l_n + l_bilder('B01').colorsList_ora(i).redValue;
      END LOOP;
      SELECT COUNT(*) || ' Farben, Summe Rot ' || SUM(c.redValue) INTO l_text
        FROM ka_medium m, ka_bild b, TABLE(b.stillimage.colorsList_ora) c
       WHERE m.kennung = 'B01' AND b.medium_id = m.medium_id;
      melde('SQL', 'Farben als Zeilen (TABLE)',
            gleich(l_text, l_bilder('B01').colorsList_ora.COUNT || ' Farben, Summe Rot ' || l_n), l_text);

      l_farbe := ordx.ordx_si.si_find_avg_clr(l_bilder('B01'));
      SELECT LISTAGG(kennung, ',') WITHIN GROUP (ORDER BY score, kennung) INTO l_text
        FROM (SELECT m.kennung, ordx.ordx_si.si_score_by_avg_clr(l_farbe, b.stillimage) AS score
                FROM ka_medium m JOIN ka_bild b ON b.medium_id = m.medium_id
               WHERE m.kennung IN ('B01', 'B02', 'B04'));
      melde('SQL', 'nach Aehnlichkeit sortiert', ja(SUBSTR(l_text, 1, 3) = 'B01'), l_text);
      ROLLBACK TO vor_sql;
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
        ROLLBACK;
        melde('SQL', 'SI_StillImage in KA_BILD', FALSE, l_text);
    END;
  END IF;

  -- ================================================================ LEER
  laeuft('LEER', 'Abfragen mit Bild NULL',
         'info := ordx.ordx_si.si_get_width(i0) || ordx.ordx_si.si_get_height(i0) || ordx.ordx_si.si_get_format(i0) '
         || '|| ordx.ordx_si.si_get_content_lngth(i0) || ordx.ordx_si.merkmalstext(i0) '
         || '|| ordx.ordx_si.si_retain_features_nr(i0); l := ordx.ordx_si.si_get_content(i0); '
         || 'IF l IS NOT NULL OR ordx.ordx_si.si_get_thmbnl(i0) IS NOT NULL '
         || 'OR ordx.ordx_si.si_get_sized_thmbnl(i0, NULL, NULL) IS NOT NULL THEN info := info || ''nicht leer''; END IF;',
         NULL);
  laeuft('LEER', 'Scores mit Bild NULL',
         'a := ordx.ordx_si.si_mk_avg_clr(c); f := ordx.ordx_si.si_mk_ftr_list(a, 1, NULL, 0, NULL, 0, NULL, 0); '
         || 'info := ordx.ordx_si.si_score_by_avg_clr(a, i0) || ordx.ordx_si.si_score_by_ftr_list(f, i0);', NULL);
  laeuft('LEER', 'Scores mit Merkmal NULL',
         'info := ordx.ordx_si.si_score_by_avg_clr(a0, i) || ordx.ordx_si.si_score_by_clr_hstgr(h0, i) '
         || '|| ordx.ordx_si.si_score_by_pstnl_clr(p0, i) || ordx.ordx_si.si_score_by_texture(t0, i) '
         || '|| ordx.ordx_si.si_score_by_ftr_list(f0, i);', NULL);
  laeuft('LEER', 'Bild ohne Inhalt und ohne Merkmale',
         'i.content_SI := NULL; info := ordx.ordx_si.si_score(ordx.ordx_si.si_mk_avg_clr(c), i);', NULL);
  laeuft('LEER', 'Merkmalsliste NULL: lesen und setzen',
         'a := ordx.ordx_si.si_mk_avg_clr(c); ordx.ordx_si.si_set_avg_clr_ftr(f0, a, 1); '
         || 'ordx.ordx_si.si_append_clr_hstgr(h0, c, 1); info := ordx.ordx_si.si_get_avg_clr_ftr_w(f0) '
         || '|| CASE WHEN f0 IS NOT NULL OR h0 IS NOT NULL THEN ''nicht leer'' END;', NULL);

  -- ============================================================== FEHLER
  wirft('Inhalt NULL', 'i := ordx.ordx_si.si_mk_still_image1(b0);', -20707);
  wirft('Inhalt leer', 'i := ordx.ordx_si.si_mk_still_image1(EMPTY_BLOB());', -20701);
  wirft('Inhalt unbekannt', 'l := HEXTORAW(''0102030405060708''); i := ordx.ordx_si.si_mk_still_image1(l);', -20702);
  wirft('Inhalt ist Text', 'l := HEXTORAW(''30313233343536373839''); i := ordx.ordx_si.si_mk_still_image1(l);', -20703);
  wirft('Format ohne Leser (FPIX)',
        'l := HEXTORAW(''D0CF11E0A1B11AE100000000''); i := ordx.ordx_si.si_mk_still_image2(l, ''FPIX'');', -20706);
  wirft('Format passt nicht zum Inhalt', 'i := ordx.ordx_si.si_mk_still_image2(b, ''JFIF'');', -20707);
  wirft('Hoehe NULL', 'i := ordx.ordx_si.ora_si_mk_still_image(b, ''PNGF'', NULL, 5);', -20707);
  wirft('Breite negativ', 'i := ordx.ordx_si.ora_si_mk_still_image(b, ''PNGF'', 5, -5);', -20707);
  wirft('SI_SetContent mit anderem Format',
        'ordx.ordx_si.si_convert_format(i, ''BMPF''); ordx.ordx_si.si_set_content(i, b);', -20707);
  wirft('SI_ChangeFormat ohne Ziel', 'ordx.ordx_si.si_change_format(i, NULL);', -20707);
  wirft('SI_ChangeFormat mit Operator', 'ordx.ordx_si.si_change_format(i, ''BMPF rotate=90'');', -20707);
  wirft('SI_FindAvgClr mit Bild NULL', 'a := ordx.ordx_si.si_find_avg_clr(i0);', -20707);
  wirft('SI_MkRGBClr mit 256', 'c := ordx.ordx_si.si_mk_rgb_clr(256, 0, 0);', -20707);
  wirft('SI_MkRGBClr mit NULL', 'c := ordx.ordx_si.si_mk_rgb_clr(0, NULL, 0);', -20707);
  wirft('SI_MkAvgClr ohne Farbe', 'a := ordx.ordx_si.si_mk_avg_clr(c0);', -20707);
  wirft('Histogramm: Anteil 100.5', 'h := ordx.ordx_si.si_mk_clr_hstgr(c, 100.5);', -20707);
  wirft('Histogramm: 101 Farben',
        'h := ordx.ordx_si.si_mk_clr_hstgr(c, 1); FOR k IN 1 .. 100 LOOP ordx.ordx_si.si_append(h, c, 1); END LOOP;',
        -20707);
  wirft('Histogramm: Listen verschieden lang',
        'h := ordx.ordx_si.si_array_clr_hstgr(ORDSYS.colorsList(c, c), ORDSYS.colorFrequenciesList(50));', -20707);
  wirft('Merkmalsliste ohne Merkmale', 'f := ordx.ordx_si.si_mk_ftr_list(a0, 1, h0, 1, p0, 1, t0, 1);', -20707);
  wirft('Gewicht NULL',
        'a := ordx.ordx_si.si_mk_avg_clr(c); f := ordx.ordx_si.si_mk_ftr_list(a, NULL, h0, 1, p0, 1, t0, 1);', -20707);
  wirft('Gewicht negativ',
        'a := ordx.ordx_si.si_mk_avg_clr(c); f := ordx.ordx_si.si_mk_ftr_list(a, 1, h0, 1, p0, 1, t0, 1); '
        || 'ordx.ordx_si.si_set_feature(f, a, -1);', -20707);
  wirft('Texturwert negativ',
        't := ORDSYS.SI_Texture(ORDSYS.textureEncoding(1, 2, 3, 4, -5)); n := ordx.ordx_si.si_score(t, i);', -20707);

  -- ============================================================= KATALOG
  BEGIN
    SELECT LISTAGG(si_value || '=' || si_supported_value, ', ') WITHIN GROUP (ORDER BY si_value) INTO l_text
      FROM ordsys.si_values
     WHERE si_value IN ('SI_MaxHistogramLength', 'SI_MaxRGBColor', 'SI_MaxTextureLength', 'SI_NumberSections');
    melde('KATALOG', 'SI_VALUES: Grenzen wie in ORDX',
          gleich(l_text, 'SI_MaxHistogramLength=100, SI_MaxRGBColor=255, SI_MaxTextureLength=5, SI_NumberSections=9'),
          l_text);
    DECLARE
      l_alle NUMBER;
      l_ordx NUMBER;
      l_ohne VARCHAR2(400);
    BEGIN
      SELECT COUNT(*), COUNT(f.format) INTO l_alle, l_ordx
        FROM ordsys.si_image_format_features c
        LEFT JOIN (SELECT DISTINCT format FROM ordx.ordx_formate WHERE art = 'BILD') f ON f.format = c.si_format;
      SELECT LISTAGG(DISTINCT c.si_format, ', ') WITHIN GROUP (ORDER BY c.si_format) INTO l_ohne
        FROM ordsys.si_image_format_features c
       WHERE NOT EXISTS (SELECT 1 FROM ordx.ordx_formate f WHERE f.format = c.si_format AND f.art = 'BILD');
      melde('KATALOG', 'SI_IMAGE_FORMAT_FEATURES gegen ORDX',
            ja(l_alle = 68 AND l_ordx = 48 AND l_ohne = 'CALS, FPIX, PCXF, PICT, RPIX'),
            l_alle || ' Paare aus Format und Merkmal: ' || l_ordx || ' kann ORDX, ohne Ersatz: ' || l_ohne);
    END;
  EXCEPTION
    WHEN OTHERS THEN
      melde('KATALOG', 'SI_VALUES und SI_IMAGE_FORMAT_FEATURES', FALSE, SQLERRM);
  END;

  -- ============================================================== UMFANG
  DECLARE
    l_da    NUMBER;
    l_fehlt VARCHAR2(4000);
  BEGIN
    SELECT COUNT(*), COUNT(p.name), LISTAGG(CASE WHEN p.name IS NULL THEN o.object_name END, ', ')
                                    WITHIN GROUP (ORDER BY o.object_name)
      INTO l_n, l_da, l_fehlt
      FROM all_objects o
      LEFT JOIN (SELECT DISTINCT REPLACE(procedure_name, '_') AS name
                   FROM all_procedures
                  WHERE owner = 'ORDX' AND object_name = 'ORDX_SI' AND procedure_name IS NOT NULL) p
        ON p.name = REPLACE(o.object_name, '_')
     WHERE o.owner = 'ORDSYS'
       AND o.object_type IN ('FUNCTION', 'PROCEDURE')
       AND (o.object_name LIKE 'SI\_%' ESCAPE '\' OR o.object_name LIKE 'ORA\_SI\_%' ESCAPE '\');
    melde('UMFANG', 'Funktionen und Prozeduren SI_... in ORDX_SI', l_n = 39 AND l_da = l_n,
          l_da || ' von ' || l_n || CASE WHEN l_fehlt IS NOT NULL THEN ', fehlen: ' || l_fehlt END);
    FOR t IN (SELECT m.type_name, COUNT(DISTINCT m.method_name) AS alle, COUNT(DISTINCT p.name) AS da
                FROM all_type_methods m
                LEFT JOIN (SELECT DISTINCT REPLACE(procedure_name, '_') AS name
                             FROM all_procedures
                            WHERE owner = 'ORDX' AND object_name = 'ORDX_SI' AND procedure_name IS NOT NULL) p
                  ON p.name = REPLACE(m.method_name, '_')
               WHERE m.owner = 'ORDSYS'
                 AND m.type_name IN ('SI_AVERAGECOLOR', 'SI_COLOR', 'SI_COLORHISTOGRAM', 'SI_FEATURELIST',
                                     'SI_POSITIONALCOLOR', 'SI_STILLIMAGE', 'SI_TEXTURE')
               GROUP BY m.type_name
               ORDER BY m.type_name) LOOP
      melde('UMFANG', t.type_name || ': Methoden in ORDX_SI', t.alle > 0 AND t.da = t.alle,
            t.da || ' von ' || t.alle || ' (nach Namen)');
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      melde('UMFANG', 'SI_... in ORDX_SI', FALSE, SQLERRM);
  END;

  -- ================================================================ ENDE
  ROLLBACK;
  frei(l_jpg);
  frei(l_png);
  frei(l_lob);

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 100 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_soll IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_soll) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_soll);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
