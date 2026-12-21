-- ===========================================================================
-- ORD_DEMO - Stufe 6 / Inventar: SQL/MM Still Image und COLOR_ADMIN
--
-- Grundlage fuer den Bau von Stufe 6 (Entscheidungen 1, 2 und 11). Drei
-- Fragen, die nur diese Datenbank beantwortet:
--
--   Teil A (SYS)       nur lesend: Attribute, Sammlungen und Methoden der
--                      SI-Typen, Parameter der 32 Funktionen und 7
--                      Prozeduren SI_... von ORDSYS
--   Teil B (SYS)       nur lesend: COLOR_ADMIN - Objekte, Spalten, Synonyme,
--                      Rechte, Paketaufrufe, Zeilenzahlen, je Tabelle zwei
--                      Beispielzeilen
--   Teil C (ORD_DEMO)  Merkmalsobjekte anlegen: Oracles eigene Konstruktoren
--                      werfen auf 21c und verdecken bei gleicher Signatur den
--                      Attribut-Konstruktor. Geprueft werden drei Wege:
--                      Attribute mit Namen, Attribute der Reihe nach und eine
--                      Vorlage aus einer Objekttabelle; dazu Merkmale in
--                      SI_StillImage speichern, lesen und an eine Funktion
--                      uebergeben
--   Teil D (ORD_DEMO)  alle Funktionen und Prozeduren SI_... einmal rufen
--   Teil E (ORD_DEMO)  was ORD_DEMO von COLOR_ADMIN lesen darf
--
-- Legt in ORD_DEMO sechs Tabellen INVENTAR6_... und eine Funktion an und
-- entfernt sie am Ende wieder. Aendert sonst nichts, ORDX und das
-- Kuestenarchiv bleiben unberuehrt.
--
-- Status: OK = geht, WIRFT = Ausnahme (mit Nummer). Beides ist eine Antwort,
-- kein Fehler des Skripts.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/43_inventar_stufe6.sql
-- Beim Wechsel zu ORD_DEMO fragt SQL*Plus nach dessen Passwort.
-- Protokoll: doc/pruefung/stufe6_inventar.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET TIMING OFF
SET LINESIZE 220
SET PAGESIZE 1000
SET LONG 4000
SET LONGCHUNKSIZE 200
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe6_inventar.txt

PROMPT
PROMPT ORD_DEMO - Inventar Stufe 6
PROMPT ===========================
COLUMN container FORMAT A12
COLUMN benutzer  FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

-- ===========================================================================
-- Teil A: SI-Typen und SI-Funktionen von ORDSYS (nur lesend)
-- ===========================================================================

PROMPT
PROMPT === A1 Attribute der SI-Typen ===
COLUMN typ      FORMAT A20
COLUMN nr       FORMAT 99
COLUMN attribut FORMAT A26
COLUMN datentyp FORMAT A40
BREAK ON typ SKIP 1
SELECT a.type_name AS typ,
       a.attr_no   AS nr,
       a.attr_name AS attribut,
       NVL2(a.attr_type_owner, a.attr_type_owner || '.', NULL) || a.attr_type_name ||
       NVL2(a.length, '(' || a.length || ')', NULL) AS datentyp
  FROM dba_type_attrs a
 WHERE a.owner = 'ORDSYS'
   AND a.type_name IN ('SI_COLOR', 'SI_AVERAGECOLOR', 'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR',
                       'SI_TEXTURE', 'SI_FEATURELIST', 'SI_STILLIMAGE')
 ORDER BY a.type_name, a.attr_no;
CLEAR BREAKS

PROMPT
PROMPT === A2 Sammeltypen ===
COLUMN sammeltyp FORMAT A24
COLUMN art       FORMAT A16
COLUMN grenze    FORMAT 99999
COLUMN element   FORMAT A40
SELECT c.type_name  AS sammeltyp,
       c.coll_type  AS art,
       c.upper_bound AS grenze,
       NVL2(c.elem_type_owner, c.elem_type_owner || '.', NULL) || c.elem_type_name AS element
  FROM dba_coll_types c
 WHERE c.owner = 'ORDSYS'
   AND c.type_name IN ('COLORSLIST', 'COLORFREQUENCIESLIST', 'COLORPOSITIONS', 'TEXTUREENCODING')
 ORDER BY c.type_name;

PROMPT
PROMPT === A3 Methoden und Konstruktoren der SI-Typen (DBA_METHOD_PARAMS) ===
PROMPT     Konstruktor = Name wie der Typ; nur die von Oracle geschriebenen stehen hier
COLUMN modus    FORMAT A13
COLUMN signatur FORMAT A170 WORD_WRAPPED
BREAK ON typ SKIP 1
SELECT m.type_name AS typ,
       m.method_no AS nr,
       NVL((SELECT 'MEMBER ' || p.param_mode
              FROM dba_method_params p
             WHERE p.owner      = m.owner
               AND p.type_name  = m.type_name
               AND p.method_no  = m.method_no
               AND p.param_name = 'SELF'), 'STATIC') AS modus,
       m.method_name || '(' ||
       (SELECT LISTAGG(p.param_name || ' ' || p.param_mode || ' ' ||
                       NVL2(p.param_type_owner, p.param_type_owner || '.', NULL) ||
                       p.param_type_name, ', ')
                 WITHIN GROUP (ORDER BY p.param_no)
          FROM dba_method_params p
         WHERE p.owner       = m.owner
           AND p.type_name   = m.type_name
           AND p.method_no   = m.method_no
           AND p.param_name <> 'SELF') || ')' ||
       (SELECT ' RETURN ' || NVL2(r.result_type_owner, r.result_type_owner || '.', NULL) ||
               r.result_type_name
          FROM dba_method_results r
         WHERE r.owner     = m.owner
           AND r.type_name = m.type_name
           AND r.method_no = m.method_no) AS signatur
  FROM dba_type_methods m
 WHERE m.owner = 'ORDSYS'
   AND m.type_name IN ('SI_COLOR', 'SI_AVERAGECOLOR', 'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR',
                       'SI_TEXTURE', 'SI_FEATURELIST', 'SI_STILLIMAGE')
 ORDER BY m.type_name, m.method_no;
CLEAR BREAKS

PROMPT
PROMPT === A4 Funktionen und Prozeduren SI_... (DBA_ARGUMENTS) ===
SELECT CASE WHEN MIN(a.position) = 0 THEN 'FUNKTION' ELSE 'PROZEDUR' END AS art,
       a.object_name || '(' ||
       LISTAGG(CASE
                 WHEN a.position > 0 AND a.argument_name IS NOT NULL THEN
                   a.argument_name || ' ' || a.in_out || ' ' ||
                   NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type) ||
                   CASE WHEN a.defaulted = 'Y' THEN ' DEFAULT' END
               END, ', ') WITHIN GROUP (ORDER BY a.position) || ')' ||
       MAX(CASE
             WHEN a.position = 0 THEN
               ' RETURN ' || NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type)
           END) AS signatur
  FROM dba_arguments a
 WHERE a.owner = 'ORDSYS'
   AND a.package_name IS NULL
   AND a.data_level = 0
   AND (a.object_name LIKE 'SI\_%' ESCAPE '\' OR a.object_name LIKE 'ORA\_SI\_%' ESCAPE '\')
 GROUP BY a.object_name, a.object_id
 ORDER BY 1, a.object_name;

-- ===========================================================================
-- Teil B: COLOR_ADMIN (nur lesend)
-- ===========================================================================

PROMPT
PROMPT === B1 Objekte in COLOR_ADMIN ===
COLUMN objekt FORMAT A40
COLUMN status FORMAT A8
SELECT o.object_type AS art, o.object_name AS objekt, o.status
  FROM dba_objects o
 WHERE o.owner = 'COLOR_ADMIN'
   AND o.object_type IN ('TABLE', 'VIEW', 'PACKAGE', 'FUNCTION', 'PROCEDURE', 'TYPE', 'SEQUENCE',
                         'MATERIALIZED VIEW')
 ORDER BY o.object_type, o.object_name;

PROMPT
PROMPT === B2 Spalten der Tabellen und Sichten ===
COLUMN tabelle FORMAT A30
COLUMN spalte  FORMAT A30
COLUMN pflicht FORMAT A7
BREAK ON tabelle SKIP 1
SELECT c.table_name AS tabelle,
       c.column_id  AS nr,
       c.column_name AS spalte,
       NVL2(c.data_type_owner, c.data_type_owner || '.', NULL) || c.data_type ||
       CASE
         WHEN c.data_type IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'RAW') THEN '(' || c.data_length || ')'
         WHEN c.data_precision IS NOT NULL THEN '(' || c.data_precision || ',' || c.data_scale || ')'
       END AS datentyp,
       CASE c.nullable WHEN 'N' THEN 'ja' END AS pflicht
  FROM dba_tab_columns c
 WHERE c.owner = 'COLOR_ADMIN'
   AND c.table_name NOT LIKE 'BIN$%'
 ORDER BY c.table_name, c.column_id;
CLEAR BREAKS

PROMPT
PROMPT === B3 Oeffentliche Synonyme auf COLOR_ADMIN ===
COLUMN syn     FORMAT A30
COLUMN ziel    FORMAT A60
SELECT s.synonym_name AS syn, s.table_owner || '.' || s.table_name AS ziel
  FROM dba_synonyms s
 WHERE s.owner = 'PUBLIC'
   AND s.table_owner = 'COLOR_ADMIN'
 ORDER BY s.synonym_name;

PROMPT
PROMPT === B4 Rechte an COLOR_ADMIN ===
COLUMN empfaenger FORMAT A20
COLUMN rechte     FORMAT A80
SELECT p.table_name AS objekt, p.grantee AS empfaenger,
       LISTAGG(p.privilege, ', ') WITHIN GROUP (ORDER BY p.privilege) AS rechte
  FROM dba_tab_privs p
 WHERE p.owner = 'COLOR_ADMIN'
 GROUP BY p.table_name, p.grantee
 ORDER BY p.table_name, p.grantee;

PROMPT
PROMPT === B5 Aufrufe der Pakete von COLOR_ADMIN ===
COLUMN paket FORMAT A24
BREAK ON paket SKIP 1
SELECT a.package_name AS paket,
       a.object_name || '(' ||
       LISTAGG(CASE
                 WHEN a.position > 0 AND a.argument_name IS NOT NULL THEN
                   a.argument_name || ' ' || a.in_out || ' ' ||
                   NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type) ||
                   CASE WHEN a.defaulted = 'Y' THEN ' DEFAULT' END
               END, ', ') WITHIN GROUP (ORDER BY a.position) || ')' ||
       MAX(CASE
             WHEN a.position = 0 THEN
               ' RETURN ' || NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type)
           END) AS signatur
  FROM dba_arguments a
 WHERE a.owner = 'COLOR_ADMIN'
   AND a.package_name IS NOT NULL
   AND a.data_level = 0
 GROUP BY a.package_name, a.object_name, a.overload, a.subprogram_id
 ORDER BY a.package_name, a.subprogram_id;
CLEAR BREAKS

PROMPT
PROMPT === B6 Zeilenzahlen und je zwei Beispielzeilen (als XML, gekuerzt) ===
DECLARE
  l_n   NUMBER;
  l_xml CLOB;
BEGIN
  FOR t IN (SELECT table_name
              FROM dba_tables
             WHERE owner = 'COLOR_ADMIN'
               AND table_name NOT LIKE 'BIN$%'
               AND nested = 'NO'
             ORDER BY table_name) LOOP
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM color_admin."' || t.table_name || '"' INTO l_n;
      DBMS_OUTPUT.PUT_LINE(RPAD(t.table_name, 32) || l_n || ' Zeilen');
      IF l_n > 0 THEN
        l_xml := DBMS_XMLGEN.GETXML('SELECT * FROM color_admin."' || t.table_name ||
                                    '" WHERE ROWNUM <= 2');
        l_xml := REGEXP_REPLACE(l_xml, '<\?xml[^>]*>\s*', '');
        l_xml := REGEXP_REPLACE(l_xml, '>\s+<', '><');
        DBMS_OUTPUT.PUT_LINE('    ' || DBMS_LOB.SUBSTR(l_xml, 900, 1));
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(RPAD(t.table_name, 32) || SUBSTR(REPLACE(SQLERRM, CHR(10), ' '), 1, 160));
    END;
  END LOOP;
END;
/

-- ===========================================================================
-- Teil C: Merkmalsobjekte anlegen, als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Anmeldung als ORD_DEMO (Passwort) ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer
  FROM dual;

PROMPT
PROMPT === C1 Objekttabellen als Vorlage (INSERT nennt die Attribute, ruft keinen Konstruktor) ===
CREATE TABLE inventar6_avg OF ORDSYS.SI_AverageColor;
CREATE TABLE inventar6_hist OF ORDSYS.SI_ColorHistogram;
CREATE TABLE inventar6_pos OF ORDSYS.SI_PositionalColor;
CREATE TABLE inventar6_tex OF ORDSYS.SI_Texture;
CREATE TABLE inventar6_ftr OF ORDSYS.SI_FeatureList;
CREATE TABLE inventar6_still (id NUMBER, s ORDSYS.SI_StillImage, h ORDSYS.SI_ColorHistogram);

PROMPT
PROMPT --- Durchschnittsfarbe
INSERT INTO inventar6_avg VALUES (ORDSYS.SI_Color(1, 2, 3));
PROMPT --- Histogramm
INSERT INTO inventar6_hist VALUES (ORDSYS.colorsList(ORDSYS.SI_Color(1, 2, 3)), ORDSYS.colorFrequenciesList(100));
PROMPT --- Farbe nach Position
INSERT INTO inventar6_pos VALUES (ORDSYS.colorPositions(ORDSYS.SI_Color(1, 2, 3)));
PROMPT --- Textur
INSERT INTO inventar6_tex VALUES (ORDSYS.textureEncoding(1));
PROMPT --- Merkmalsliste
INSERT INTO inventar6_ftr VALUES (NULL, 0, NULL, 0, NULL, 0, NULL, 0);
COMMIT;

PROMPT
PROMPT === C2 Funktion mit SI-Typen als Parameter ===
CREATE OR REPLACE FUNCTION inventar6_zaehle(p_h ORDSYS.SI_ColorHistogram, p_s ORDSYS.SI_StillImage)
  RETURN NUMBER IS
BEGIN
  RETURN 100 * p_h.SI_ColorsList.COUNT + p_s.colorsList_ora.COUNT;
END;
/
SHOW ERRORS

PROMPT
PROMPT === C3 Proben ===
DECLARE
  l_ok     PLS_INTEGER := 0;
  l_wirft  PLS_INTEGER := 0;

  -- Bausteine
  l_farbe  CONSTANT VARCHAR2(200) := 'ORDSYS.SI_Color(10, 20, 30)';
  l_liste  CONSTANT VARCHAR2(200) := 'ORDSYS.colorsList(ORDSYS.SI_Color(10, 20, 30), ORDSYS.SI_Color(40, 50, 60))';
  l_anteil CONSTANT VARCHAR2(200) := 'ORDSYS.colorFrequenciesList(75, 25)';
  l_still  CONSTANT VARCHAR2(2000) :=
    'si := ORDSYS.SI_StillImage(ORDSYS.ORDSource(NULL, NULL, NULL, NULL, SYSDATE, 1), 0, ''PNGF'', 2, 2, ' ||
    '''image/png'', ''24BITRGB'', ''DEFLATE'', 1, ORDSYS.SI_Color(10, 20, 30), ' ||
    'ORDSYS.colorsList(ORDSYS.SI_Color(10, 20, 30), ORDSYS.SI_Color(40, 50, 60)), ' ||
    'ORDSYS.colorFrequenciesList(75, 25), ORDSYS.colorPositions(ORDSYS.SI_Color(7, 8, 9)), ' ||
    'ORDSYS.textureEncoding(1.5, 2.5, 3.5, 4.5, 5.5)); ';

  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2) IS
    l_info   VARCHAR2(4000);
    l_status VARCHAR2(8);
  BEGIN
    BEGIN
      EXECUTE IMMEDIATE 'DECLARE info VARCHAR2(4000) := ''ok''; ' || p_decl ||
                        ' BEGIN ' || p_code || ' :1 := SUBSTR(info, 1, 4000); END;'
        USING OUT l_info;
      l_status := 'OK';
      l_ok     := l_ok + 1;
    EXCEPTION
      WHEN OTHERS THEN
        l_status := 'WIRFT';
        l_wirft  := l_wirft + 1;
        l_info   := REGEXP_REPLACE(SQLERRM, '\s+', ' ');
    END;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 11) || RPAD(p_test, 52) || RPAD(l_status, 7) ||
                         SUBSTR(NVL(l_info, '-'), 1, 420));
  END probe;

BEGIN
  DBMS_OUTPUT.PUT_LINE(RPAD('BEREICH', 11) || RPAD('PROBE', 52) || RPAD('STATUS', 7) || 'MELDUNG');
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 200, '-'));

  -- ----------------------------------------------------------- Sammlungen
  probe('SAMMLUNG', 'SI_Color(10, 20, 30)', 'c ORDSYS.SI_Color;',
        'c := ' || l_farbe || '; info := c.redValue || ''/'' || c.greenValue || ''/'' || c.blueValue;');
  probe('SAMMLUNG', 'colorsList: 100 Farben, Grenze', 'l ORDSYS.colorsList := ORDSYS.colorsList();',
        'FOR i IN 1 .. 100 LOOP l.EXTEND; l(i) := ORDSYS.SI_Color(i, 0, 0); END LOOP; ' ||
        'info := l.COUNT || '' von '' || l.LIMIT;');
  probe('SAMMLUNG', 'colorFrequenciesList: Nachkommastellen',
        'l ORDSYS.colorFrequenciesList := ORDSYS.colorFrequenciesList(12.3456789, 1/3);',
        'info := TO_CHAR(l(1)) || '' '' || TO_CHAR(l(2)) || '', Grenze '' || l.LIMIT;');
  probe('SAMMLUNG', 'colorPositions: neun Farben', 'l ORDSYS.colorPositions := ORDSYS.colorPositions();',
        'FOR i IN 1 .. 9 LOOP l.EXTEND; l(i) := ORDSYS.SI_Color(i, 0, 0); END LOOP; ' ||
        'info := l.COUNT || '' von '' || l.LIMIT;');
  probe('SAMMLUNG', 'textureEncoding: fuenf Werte',
        'l ORDSYS.textureEncoding := ORDSYS.textureEncoding(1.25, 2, 3, 4, 5);',
        'info := l.COUNT || '' von '' || l.LIMIT || '', l(1) = '' || TO_CHAR(l(1));');

  -- ------------------------------------------------- Weg 1: Attribute mit Namen
  probe('NAMEN', 'SI_AverageColor(SI_AverageColorSpec => ...)', 'a ORDSYS.SI_AverageColor;',
        'a := ORDSYS.SI_AverageColor(SI_AverageColorSpec => ' || l_farbe || '); ' ||
        'info := ''rot '' || a.SI_AverageColorSpec.redValue;');
  probe('NAMEN', 'SI_ColorHistogram(SI_ColorsList => , SI_Freq...)', 'h ORDSYS.SI_ColorHistogram;',
        'h := ORDSYS.SI_ColorHistogram(SI_ColorsList => ' || l_liste || ', SI_FrequenciesList => ' ||
        l_anteil || '); info := h.SI_ColorsList.COUNT || '' Farben'';');
  probe('NAMEN', 'SI_PositionalColor(SI_ColorPositions => ...)', 'p ORDSYS.SI_PositionalColor;',
        'p := ORDSYS.SI_PositionalColor(SI_ColorPositions => ORDSYS.colorPositions(' || l_farbe ||
        ')); info := p.SI_ColorPositions.COUNT || '' Feld'';');
  probe('NAMEN', 'SI_Texture(SI_TextureEncoding => ...)', 't ORDSYS.SI_Texture;',
        't := ORDSYS.SI_Texture(SI_TextureEncoding => ORDSYS.textureEncoding(1, 2, 3, 4, 5)); ' ||
        'info := t.SI_TextureEncoding.COUNT || '' Werte'';');
  probe('NAMEN', 'SI_FeatureList(AvgClrFtr_SI => , ...)', 'f ORDSYS.SI_FeatureList;',
        'f := ORDSYS.SI_FeatureList(AvgClrFtr_SI => NULL, AvgClrFtrWght_SI => 0, ClrHstgrFtr_SI => NULL, ' ||
        'ClrHstgrFtrWght_SI => 0, PstnlClrFtr_SI => NULL, PstnlClrFtrWght_SI => 0, ' ||
        'TextureFtr_SI => NULL, TextureFtrWght_SI => 0); info := ''Gewicht '' || f.AvgClrFtrWght_SI;');

  -- --------------------------------------------- Weg 2: Attribute der Reihe nach
  probe('REIHE', 'SI_AverageColor(Farbe)', 'a ORDSYS.SI_AverageColor;',
        'a := ORDSYS.SI_AverageColor(' || l_farbe || '); info := ''rot '' || a.SI_AverageColorSpec.redValue;');
  probe('REIHE', 'SI_ColorHistogram(Liste, Anteile)', 'h ORDSYS.SI_ColorHistogram;',
        'h := ORDSYS.SI_ColorHistogram(' || l_liste || ', ' || l_anteil ||
        '); info := h.SI_ColorsList.COUNT || '' Farben'';');
  probe('REIHE', 'SI_PositionalColor(Felder)', 'p ORDSYS.SI_PositionalColor;',
        'p := ORDSYS.SI_PositionalColor(ORDSYS.colorPositions(' || l_farbe ||
        ')); info := p.SI_ColorPositions.COUNT || '' Feld'';');
  probe('REIHE', 'SI_Texture(Werte)', 't ORDSYS.SI_Texture;',
        't := ORDSYS.SI_Texture(ORDSYS.textureEncoding(1, 2, 3, 4, 5)); ' ||
        'info := t.SI_TextureEncoding.COUNT || '' Werte'';');
  probe('REIHE', 'SI_FeatureList(acht Angaben)', 'f ORDSYS.SI_FeatureList;',
        'f := ORDSYS.SI_FeatureList(NULL, 0, NULL, 0, NULL, 0, NULL, 0); ' ||
        'info := ''Gewicht '' || f.AvgClrFtrWght_SI;');

  -- ----------------------------- Weg 3: Vorlage lesen, dann Attribute zuweisen
  probe('VORLAGE', 'SI_AverageColor', 'a ORDSYS.SI_AverageColor;',
        'SELECT VALUE(x) INTO a FROM inventar6_avg x; a.SI_AverageColorSpec := ' || l_farbe || '; ' ||
        'info := ''rot '' || a.SI_AverageColorSpec.redValue;');
  probe('VORLAGE', 'SI_ColorHistogram', 'h ORDSYS.SI_ColorHistogram;',
        'SELECT VALUE(x) INTO h FROM inventar6_hist x; h.SI_ColorsList := ' || l_liste || '; ' ||
        'h.SI_FrequenciesList := ' || l_anteil || '; info := h.SI_ColorsList.COUNT || '' Farben, '' || ' ||
        'h.SI_FrequenciesList(1);');
  probe('VORLAGE', 'SI_PositionalColor', 'p ORDSYS.SI_PositionalColor;',
        'SELECT VALUE(x) INTO p FROM inventar6_pos x; p.SI_ColorPositions := ORDSYS.colorPositions(' || l_farbe ||
        '); info := ''rot '' || p.SI_ColorPositions(1).redValue;');
  probe('VORLAGE', 'SI_Texture', 't ORDSYS.SI_Texture;',
        'SELECT VALUE(x) INTO t FROM inventar6_tex x; t.SI_TextureEncoding := ' ||
        'ORDSYS.textureEncoding(1, 2, 3, 4, 5); info := t.SI_TextureEncoding.COUNT || '' Werte'';');
  probe('VORLAGE', 'SI_FeatureList mit zwei Merkmalen',
        'f ORDSYS.SI_FeatureList; a ORDSYS.SI_AverageColor; h ORDSYS.SI_ColorHistogram;',
        'SELECT VALUE(x) INTO f FROM inventar6_ftr x; SELECT VALUE(x) INTO a FROM inventar6_avg x; ' ||
        'SELECT VALUE(x) INTO h FROM inventar6_hist x; f.AvgClrFtr_SI := a; f.AvgClrFtrWght_SI := 0.5; ' ||
        'f.ClrHstgrFtr_SI := h; f.ClrHstgrFtrWght_SI := 0.25; ' ||
        'info := f.AvgClrFtrWght_SI || '' / '' || f.ClrHstgrFtrWght_SI || '' / '' || ' ||
        'CASE WHEN f.TextureFtr_SI IS NULL THEN ''Textur NULL'' ELSE ''Textur da'' END;');

  -- Weg 4 (JSON_VALUE ... RETURNING ORDSYS.SI_AverageColor) bricht mit ORA-00600
  -- [kope2_readstr232] ab, auch an EXCEPTION vorbei (erster Lauf am 21.12.2026,
  -- 17:12). Er entfaellt, ebenso der Weg ueber XMLTYPE.toObject: die Vorlage geht.

  -- ------------------------------------------------ SI_StillImage mit Merkmalen
  probe('STILL', 'Attribut-Konstruktor mit allen Merkmalen', 'si ORDSYS.SI_StillImage;',
        l_still || 'info := si.colorsList_ora.COUNT || '' Farben, Textur '' || TO_CHAR(si.textureEncoding_ora(1));');
  probe('STILL', 'speichern (mit Histogramm-Vorlage)', 'si ORDSYS.SI_StillImage; h ORDSYS.SI_ColorHistogram;',
        l_still || 'SELECT VALUE(x) INTO h FROM inventar6_hist x; ' ||
        'INSERT INTO inventar6_still VALUES (1, si, h); info := SQL%ROWCOUNT || '' Zeile'';');
  probe('STILL', 'Attribute in SQL lesen', 'n NUMBER; m NUMBER;',
        'SELECT x.s.averageColorSpec_ora.greenValue, (SELECT COUNT(*) FROM TABLE(x.s.colorsList_ora)) ' ||
        'INTO n, m FROM inventar6_still x; info := ''gruen '' || n || '', '' || m || '' Farben'';');
  probe('STILL', 'Farben als Zeilen (TABLE, Attribute)', 't VARCHAR2(4000);',
        'SELECT LISTAGG(c.redValue || ''/'' || c.greenValue || ''/'' || c.blueValue, '' '') WITHIN GROUP (ORDER BY ROWNUM) ' ||
        'INTO t FROM inventar6_still x, TABLE(x.s.colorsList_ora) c; info := t;');
  probe('STILL', 'Funktion mit SI-Typen in SQL', 'n NUMBER;',
        'SELECT inventar6_zaehle(x.h, x.s) INTO n FROM inventar6_still x; info := TO_CHAR(n) || '' (erwartet 102)'';');
  probe('STILL', 'nur die Merkmale aendern (UPDATE x.s.attribut)', 'n NUMBER;',
        'UPDATE inventar6_still x SET x.s.averageColorSpec_ora = ORDSYS.SI_Color(9, 9, 9), ' ||
        'x.s.retainFeatures_SI = 0; SELECT x.s.averageColorSpec_ora.redValue INTO n FROM inventar6_still x; ' ||
        'info := ''rot '' || n;');

  -- ----------------------------------------------------- Methoden der SI-Typen
  probe('METHODE', 'SI_StillImage.SI_Height()', 'si ORDSYS.SI_StillImage;',
        l_still || 'info := TO_CHAR(si.SI_Height());');
  probe('METHODE', 'SI_StillImage.SI_InitFeatures()', 'si ORDSYS.SI_StillImage;', l_still || 'si.SI_InitFeatures();');
  probe('METHODE', 'SI_StillImage.SI_RetainFeatures()', 'si ORDSYS.SI_StillImage;',
        l_still || 'info := CASE WHEN si.SI_RetainFeatures() THEN ''TRUE'' ELSE ''FALSE'' END;');
  probe('METHODE', 'SI_AverageColor.SI_Score(Bild)', 'si ORDSYS.SI_StillImage; a ORDSYS.SI_AverageColor;',
        l_still || 'SELECT VALUE(x) INTO a FROM inventar6_avg x; info := TO_CHAR(a.SI_Score(si));');
  probe('METHODE', 'SI_ColorHistogram.SI_Append(Farbe, Anteil)', 'h ORDSYS.SI_ColorHistogram;',
        'SELECT VALUE(x) INTO h FROM inventar6_hist x; h.SI_Append(' || l_farbe || ', 5);');
  probe('METHODE', 'SI_FeatureList.SI_AvgClrFtrWght()', 'f ORDSYS.SI_FeatureList;',
        'SELECT VALUE(x) INTO f FROM inventar6_ftr x; info := TO_CHAR(f.SI_AvgClrFtrWght());');

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 200, '-'));
  DBMS_OUTPUT.PUT_LINE('Proben: ' || (l_ok + l_wirft) || '   OK: ' || l_ok || '   WIRFT: ' || l_wirft);
END;
/

-- ===========================================================================
-- Teil D: alle Funktionen und Prozeduren SI_... einmal rufen
-- ===========================================================================

PROMPT
PROMPT === D SI_... mit leeren Angaben: laeuft oder wirft? ===
DECLARE
  l_ok    PLS_INTEGER := 0;
  l_wirft PLS_INTEGER := 0;
  l_decl  VARCHAR2(4000);
  l_ruf   VARCHAR2(4000);
  l_ziel  VARCHAR2(200);
  l_typ   VARCHAR2(300);
  l_info  VARCHAR2(4000);
BEGIN
  FOR f IN (SELECT DISTINCT a.object_name, a.object_id
              FROM all_arguments a
             WHERE a.owner = 'ORDSYS'
               AND a.package_name IS NULL
               AND (a.object_name LIKE 'SI\_%' ESCAPE '\' OR a.object_name LIKE 'ORA\_SI\_%' ESCAPE '\')
             ORDER BY a.object_name) LOOP
    l_decl := NULL;
    l_ruf  := NULL;
    l_ziel := NULL;
    FOR a IN (SELECT position, data_type, type_owner, type_name
                FROM all_arguments
               WHERE owner = 'ORDSYS'
                 AND object_id = f.object_id
                 AND data_level = 0
                 AND data_type IS NOT NULL
               ORDER BY position) LOOP
      l_typ := CASE
                 WHEN a.type_name IS NOT NULL THEN a.type_owner || '.' || a.type_name
                 WHEN a.data_type = 'VARCHAR2' THEN 'VARCHAR2(4000)'
                 WHEN a.data_type = 'PL/SQL BOOLEAN' THEN 'BOOLEAN'
                 ELSE a.data_type
               END;
      l_decl := l_decl || 'p' || a.position || ' ' || l_typ || '; ';
      IF a.position = 0 THEN
        l_ziel := 'p0 := ';
      ELSE
        l_ruf := l_ruf || CASE WHEN l_ruf IS NOT NULL THEN ', ' END || 'p' || a.position;
      END IF;
    END LOOP;
    BEGIN
      EXECUTE IMMEDIATE 'DECLARE ' || l_decl || ' BEGIN ' || l_ziel || 'ORDSYS.' || f.object_name ||
                        '(' || l_ruf || '); END;';
      l_ok   := l_ok + 1;
      l_info := 'laeuft';
    EXCEPTION
      WHEN OTHERS THEN
        l_wirft := l_wirft + 1;
        l_info  := 'wirft   SQLCODE ' || SQLCODE || ' ' || SUBSTR(REGEXP_REPLACE(SQLERRM, '\s+', ' '), 1, 130);
    END;
    DBMS_OUTPUT.PUT_LINE(RPAD(f.object_name, 26) || l_info);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('Aufrufe: ' || (l_ok + l_wirft) || '   laeuft: ' || l_ok || '   wirft: ' || l_wirft);
END;
/

-- ===========================================================================
-- Teil E: COLOR_ADMIN mit den Rechten von ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === E Was ORD_DEMO von COLOR_ADMIN lesen darf (ueber die Synonyme) ===
DECLARE
  l_n     NUMBER;
  l_da    PLS_INTEGER := 0;
BEGIN
  FOR s IN (SELECT synonym_name
              FROM all_synonyms
             WHERE owner = 'PUBLIC'
               AND table_owner = 'COLOR_ADMIN'
             ORDER BY synonym_name) LOOP
    l_da := l_da + 1;
    BEGIN
      EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM "' || s.synonym_name || '"' INTO l_n;
      DBMS_OUTPUT.PUT_LINE(RPAD(s.synonym_name, 32) || 'lesbar, ' || l_n || ' Zeilen');
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(RPAD(s.synonym_name, 32) || SUBSTR(REGEXP_REPLACE(SQLERRM, '\s+', ' '), 1, 130));
    END;
  END LOOP;
  IF l_da = 0 THEN
    DBMS_OUTPUT.PUT_LINE('ORD_DEMO sieht keine Synonyme auf COLOR_ADMIN.');
  END IF;
END;
/

-- ===========================================================================
-- Aufraeumen
-- ===========================================================================

PROMPT
PROMPT === Aufraeumen ===
ROLLBACK;
DROP FUNCTION inventar6_zaehle;
DROP TABLE inventar6_still PURGE;
DROP TABLE inventar6_ftr PURGE;
DROP TABLE inventar6_tex PURGE;
DROP TABLE inventar6_pos PURGE;
DROP TABLE inventar6_hist PURGE;
DROP TABLE inventar6_avg PURGE;
SELECT COUNT(*) AS reste
  FROM user_objects
 WHERE object_name LIKE 'INVENTAR6%';

PROMPT
PROMPT === Inventar Stufe 6 fertig ===
PROMPT Protokoll: doc/pruefung/stufe6_inventar.txt
SPOOL OFF
