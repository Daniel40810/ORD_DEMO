-- ===========================================================================
-- ORD_DEMO - Stufe 8 / Inventar: JSON-Typ, Migration, Abhaengigkeit von ORDSYS
--
-- Grundlage fuer den Bau von Stufe 8 (Entscheidungen 2 bis 11 in
-- doc/KONZEPT.md). Was nur diese Datenbank beantwortet:
--
--   Teil A (SYS)       nur lesend: Version und Parameter, Platz im Tablespace;
--                      was an ORDSYS haengt - Spalten, XML-Schemata und jedes
--                      Objekt von ORDX und ORD_DEMO, auch ueber Umwege
--   Teil B (ORD_DEMO)  der Typ JSON: Spalten, Regeln, Zahlen und Zeiten im
--                      Dokument, PL/SQL, lange Texte, Aendern, Vergleichen
--   Teil C (ORD_DEMO)  EXIF, XMP und comments als JSON; ein Dokument fuer jedes
--                      Medium des Archivs; die Inhalte als BLOB kopiert
--   Teil D (ORD_DEMO)  Index auf einen Wert, Multivalue-Index auf die
--                      Schlagworte, JSON-Suchindex, relationale Sicht
--   Teil E (ORD_DEMO)  vier Fragen klassisch und modern: gleiche Zahl, Zeit
--   Teil F (ORD_DEMO)  Platz je Spur; was ORD_DEMO von den Abhaengigkeiten sieht
--
-- Als SYS aendert das Skript nichts. In ORD_DEMO legt es Testobjekte
-- INVENTAR8_... an (darin eine Kopie aller Inhalte, rund 60 MB) und entfernt sie
-- am Ende wieder; Reste eines abgebrochenen Laufs raeumt es zu Beginn weg. Das
-- Kuestenarchiv und ORDX liest es nur.
--
-- Status: OK = geht, WIRFT = Ausnahme (mit Nummer). Beides ist eine Antwort,
-- kein Fehler des Skripts.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/48_inventar_stufe8.sql
-- SQL*Plus fragt einmal nach einem Passwort: fuer ORD_DEMO (Teile B bis F).
-- Vorher einen Ladelauf in ORD_Studio beenden; verbunden bleiben darf es.
-- Protokoll: doc/pruefung/stufe8_inventar.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK OFF
SET TIMING OFF
SET LINESIZE 1000
SET PAGESIZE 1000
SET LONG 30000
SET LONGCHUNKSIZE 200
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe8_inventar.txt

PROMPT
PROMPT ORD_DEMO - Inventar Stufe 8
PROMPT ===========================
COLUMN container FORMAT A12
COLUMN benutzer  FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
DECLARE
  l_n     PLS_INTEGER;
  l_laden VARCHAR2(20);
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als SYS AS SYSDBA aufrufen.');
  END IF;
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte direkt in der PDB aufrufen (sqlplus sys@pdborcl as sysdba).');
  END IF;
  SELECT COUNT(*) INTO l_n FROM dba_users WHERE username IN ('ORDX', 'ORD_DEMO');
  IF l_n < 2 THEN
    RAISE_APPLICATION_ERROR(-20190, 'ORDX oder ORD_DEMO fehlt - bitte install.sql ausfuehren.');
  END IF;
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; END;' USING OUT l_laden;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ord_demo.ka_metadaten' INTO l_n;
  DBMS_OUTPUT.PUT_LINE('KA_LADEN Stand ' || l_laden || ', ' || l_n || ' Medien mit Metadaten');
  IF l_laden < '7c' OR l_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Das Inventar braucht ein geladenes Archiv mit Stand 7c.');
  END IF;
END;
/
WHENEVER SQLERROR CONTINUE

-- ===========================================================================
-- Teil A: Datenbank und Abhaengigkeiten (SYS, nur lesend)
-- ===========================================================================

PROMPT
PROMPT === A1 Version, Parameter, Komponenten ===
COLUMN banner FORMAT A120
SELECT banner_full AS banner FROM v$version;
COLUMN parameter FORMAT A28
COLUMN wert      FORMAT A40
SELECT name AS parameter, value AS wert
  FROM v$parameter
 WHERE name IN ('compatible', 'db_securefile', 'max_string_size', 'db_block_size', 'optimizer_features_enable')
 ORDER BY name;
COLUMN komponente FORMAT A40
COLUMN version    FORMAT A14
COLUMN status     FORMAT A10
COLUMN schemata   FORMAT A60
SELECT comp_name AS komponente, version, status,
       schema || NVL2(other_schemas, ', ' || other_schemas, NULL) AS schemata
  FROM dba_registry
 WHERE comp_id IN ('ORDIM', 'XDB', 'CONTEXT', 'JAVAVM', 'SDO')
 ORDER BY comp_id;

PROMPT
PROMPT --- Pakete zu JSON in dieser Version
COLUMN paket FORMAT A30
SELECT object_name AS paket, status
  FROM dba_objects
 WHERE owner = 'SYS' AND object_type = 'PACKAGE'
   AND object_name IN ('DBMS_JSON', 'DBMS_JSON_SCHEMA', 'DBMS_JSON_DUALITY', 'DBMS_JSON0', 'DBMS_SODA')
 ORDER BY 1;

PROMPT
PROMPT === A2 Platz im Tablespace ORD_DEMO_DATA (MB) ===
SELECT ROUND(d.belegt / 1048576, 1)               AS datei_mb,
       ROUND(d.hoechstens / 1048576, 1)           AS hoechstens_mb,
       ROUND(NVL(f.frei, 0) / 1048576, 1)         AS frei_mb
  FROM (SELECT SUM(bytes) AS belegt, SUM(GREATEST(bytes, maxbytes)) AS hoechstens
          FROM dba_data_files WHERE tablespace_name = 'ORD_DEMO_DATA') d,
       (SELECT SUM(bytes) AS frei FROM dba_free_space WHERE tablespace_name = 'ORD_DEMO_DATA') f;

PROMPT
PROMPT === A3 Spalten mit Typen von Oracle Multimedia (alle Benutzer ausser Oracles eigenen) ===
COLUMN eigner  FORMAT A12
COLUMN tabelle FORMAT A30
COLUMN spalte  FORMAT A24
COLUMN typ     FORMAT A34
SELECT c.owner AS eigner, c.table_name AS tabelle, c.column_name AS spalte,
       c.data_type_owner || '.' || c.data_type AS typ
  FROM dba_tab_cols c
 WHERE c.owner NOT IN (SELECT username FROM dba_users WHERE oracle_maintained = 'Y')
   AND c.hidden_column = 'NO'
   AND (c.data_type_owner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA')
        OR (c.data_type_owner = 'PUBLIC'
            AND c.data_type IN (SELECT s.synonym_name FROM dba_synonyms s
                                 WHERE s.owner = 'PUBLIC'
                                   AND s.table_owner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA'))))
 ORDER BY 1, 2, c.column_id;

PROMPT
PROMPT === A4 XMLType-Spalten an einem XML-Schema ===
COLUMN schema_url FORMAT A48
COLUMN besitzer   FORMAT A10
COLUMN ablage     FORMAT A18
SELECT x.owner AS eigner, x.table_name AS tabelle, x.column_name AS spalte,
       x.schema_owner AS besitzer, x.storage_type AS ablage, x.xmlschema AS schema_url
  FROM dba_xml_tab_cols x
 WHERE x.owner IN ('ORD_DEMO', 'ORDX')
 ORDER BY 1, 2, 3;

PROMPT
PROMPT === A5 Was an Oracle Multimedia haengt: jedes Objekt von ORDX und ORD_DEMO ===
PROMPT UNGUELTIG = laesst sich ohne ORDSYS nicht mehr uebersetzen (bei Tabellen: Spalten verloren)
PROMPT RUMPF     = die Schnittstelle bleibt gueltig, der Paketrumpf nicht
PROMPT LAUFZEIT  = bleibt gueltig, ruft aber etwas mit kaputtem Rumpf
DECLARE
  TYPE t_zahl IS TABLE OF PLS_INTEGER   INDEX BY VARCHAR2(400);
  TYPE t_text IS TABLE OF VARCHAR2(400) INDEX BY VARCHAR2(400);
  CURSOR c_kanten IS
    SELECT DISTINCT d.owner            AS eigner,
           d.name                      AS objekt,
           d.type                      AS art,
           d.referenced_owner          AS r_eigner,
           d.referenced_name           AS r_objekt,
           d.referenced_type           AS r_art
      FROM dba_dependencies d
     WHERE d.owner IN ('ORDX', 'ORD_DEMO');
  TYPE t_kanten IS TABLE OF c_kanten%ROWTYPE;
  l_kanten   t_kanten;
  l_synonym  t_zahl;
  l_stufe    t_zahl;
  l_weg      t_text;
  l_schl     VARCHAR2(400);
  l_ref      VARCHAR2(400);
  l_r        PLS_INTEGER;
  l_neu      PLS_INTEGER;
  l_geaendert BOOLEAN := TRUE;
  l_java     PLS_INTEGER := 0;
  l_n        PLS_INTEGER;
  l_frei     VARCHAR2(32767);
  l_anzahl   PLS_INTEGER;

  FUNCTION schluessel(p_eigner VARCHAR2, p_art VARCHAR2, p_objekt VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    -- Rumpf und Schnittstelle zaehlen als ein Objekt
    RETURN p_eigner || '|' || REPLACE(p_art, ' BODY') || '|' || p_objekt;
  END schluessel;

  FUNCTION multimedia(p_eigner VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN p_eigner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA');
  END multimedia;
BEGIN
  FOR s IN (SELECT synonym_name FROM dba_synonyms
             WHERE owner = 'PUBLIC'
               AND table_owner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA')) LOOP
    l_synonym(s.synonym_name) := 1;
  END LOOP;
  OPEN c_kanten;
  FETCH c_kanten BULK COLLECT INTO l_kanten;
  CLOSE c_kanten;

  -- so lange weiterreichen, bis sich nichts mehr aendert
  WHILE l_geaendert LOOP
    l_geaendert := FALSE;
    FOR i IN 1 .. l_kanten.COUNT LOOP
      l_schl := schluessel(l_kanten(i).eigner, l_kanten(i).art, l_kanten(i).objekt);
      l_ref  := schluessel(l_kanten(i).r_eigner, l_kanten(i).r_art, l_kanten(i).r_objekt);
      l_r    := 0;
      IF multimedia(l_kanten(i).r_eigner)
         OR (l_kanten(i).r_eigner = 'PUBLIC' AND l_synonym.EXISTS(l_kanten(i).r_objekt)) THEN
        l_r := 4;
      ELSIF l_ref <> l_schl AND l_stufe.EXISTS(l_ref) THEN
        l_r := l_stufe(l_ref);
      END IF;
      l_neu := CASE
                 WHEN l_r >= 3 AND l_kanten(i).art LIKE '% BODY' THEN 2
                 WHEN l_r >= 3                                   THEN 3
                 WHEN l_r IN (1, 2)                              THEN 1
                 ELSE 0
               END;
      IF l_neu > 0 AND (NOT l_stufe.EXISTS(l_schl) OR l_stufe(l_schl) < l_neu) THEN
        l_stufe(l_schl) := l_neu;
        l_weg(l_schl)   := CASE WHEN l_r = 4 THEN 'unmittelbar: ' ELSE 'ueber: ' END ||
                           l_kanten(i).r_eigner || '.' || SUBSTR(l_kanten(i).r_objekt, 1, 60);
        l_geaendert := TRUE;
      END IF;
    END LOOP;
  END LOOP;

  FOR e IN (SELECT DISTINCT owner FROM dba_objects WHERE owner IN ('ORDX', 'ORD_DEMO') ORDER BY owner) LOOP
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE(e.owner);
    l_n      := 0;
    l_anzahl := 0;
    l_frei   := NULL;
    FOR o IN (SELECT DISTINCT object_type, object_name
                FROM dba_objects
               WHERE owner = e.owner
                 AND object_type IN ('TABLE', 'VIEW', 'PACKAGE', 'PROCEDURE', 'FUNCTION', 'TRIGGER', 'TYPE', 'SEQUENCE')
                 AND generated = 'N'
                 AND secondary = 'N'
                 AND object_name NOT LIKE 'SYS\_%' ESCAPE '\'
                 AND object_name NOT LIKE 'MDR%$'
               ORDER BY object_type, object_name) LOOP
      l_schl   := e.owner || '|' || o.object_type || '|' || o.object_name;
      l_anzahl := l_anzahl + 1;
      IF l_stufe.EXISTS(l_schl) THEN
        l_n := l_n + 1;
        DBMS_OUTPUT.PUT_LINE('  ' || RPAD(CASE l_stufe(l_schl) WHEN 3 THEN 'UNGUELTIG' WHEN 2 THEN 'RUMPF'
                                                               ELSE 'LAUFZEIT' END, 11) ||
                             RPAD(o.object_type, 11) || RPAD(o.object_name, GREATEST(32, LENGTH(o.object_name) + 1)) || l_weg(l_schl));
      ELSE
        l_frei := SUBSTR(l_frei || ', ' || o.object_name, 1, 32000);
      END IF;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('  ' || l_n || ' von ' || l_anzahl || ' haengen an Oracle Multimedia');
    DBMS_OUTPUT.PUT_LINE('  bleibt: ' || SUBSTR(l_frei, 3));
  END LOOP;

  -- Java nur zaehlen
  l_schl := l_stufe.FIRST;
  WHILE l_schl IS NOT NULL LOOP
    IF l_schl LIKE 'ORDX|JAVA%' THEN
      l_java := l_java + 1;
    END IF;
    l_schl := l_stufe.NEXT(l_schl);
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(' ');
  DBMS_OUTPUT.PUT_LINE('Java-Objekte von ORDX an Oracle Multimedia: ' || l_java);
END;
/

PROMPT
PROMPT === A6 Andere Benutzer mit Bezug zu Oracle Multimedia ===
SELECT d.owner AS eigner, COUNT(DISTINCT d.name) AS objekte
  FROM dba_dependencies d
 WHERE d.referenced_owner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA')
   AND d.owner NOT IN (SELECT username FROM dba_users WHERE oracle_maintained = 'Y')
   AND d.owner NOT IN ('PUBLIC', 'ORDX', 'ORD_DEMO')
 GROUP BY d.owner
 ORDER BY 1;
PROMPT (keine Zeile = nur ORDX und ORD_DEMO)

-- ===========================================================================
-- Ab hier als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Anmeldung als ORD_DEMO (Passwort) ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer
  FROM dual;

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'ORD_DEMO' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Die Teile B bis F brauchen die Anmeldung als ORD_DEMO.');
  END IF;
END;
/
WHENEVER SQLERROR CONTINUE

PROMPT
PROMPT --- Reste eines frueheren Laufs (beim ersten Lauf keine)
DECLARE
  PROCEDURE weg(p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE('entfernt: ' || p_sql);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Aufraeumen: ' || p_sql || ' - ' || SQLERRM);
  END weg;
BEGIN
  FOR o IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'INVENTAR8%' AND ityp_name IS NOT NULL) LOOP
    weg('DROP INDEX ' || o.index_name || ' FORCE');
  END LOOP;
  FOR o IN (SELECT view_name FROM user_views WHERE view_name LIKE 'INVENTAR8%') LOOP
    weg('DROP VIEW ' || o.view_name);
  END LOOP;
  FOR o IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'INVENTAR8%') LOOP
    weg('DROP TABLE ' || o.table_name || ' PURGE');
  END LOOP;
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_name LIKE 'INVENTAR8%' AND object_type IN ('PROCEDURE', 'FUNCTION', 'PACKAGE')) LOOP
    weg('DROP ' || o.object_type || ' ' || o.object_name);
  END LOOP;
END;
/

-- Bestand vorher; am Ende wird verglichen
VARIABLE vorher VARCHAR2(400)
BEGIN
  SELECT (SELECT COUNT(*) FROM ka_medium) || ' Medien, ' || (SELECT COUNT(*) FROM ka_roh) || ' in KA_ROH, ' ||
         (SELECT COUNT(*) FROM ka_metadaten) || ' Metadaten, ' ||
         (SELECT COUNT(*) FROM ka_ableitung) || ' Ableitungen, zuletzt ' ||
         (SELECT TO_CHAR(MAX(GREATEST(angelegt_am, NVL(geaendert_am, angelegt_am))), 'YYYY-MM-DD HH24:MI:SS')
            FROM ka_medium)
    INTO :vorher
    FROM dual;
  DBMS_OUTPUT.PUT_LINE('Archiv vorher: ' || :vorher);
END;
/

PROMPT
PROMPT --- Hilfspaket fuer die Proben (wird am Ende entfernt)
CREATE OR REPLACE PACKAGE inventar8 AUTHID CURRENT_USER AS
  -- ein Stueck PL/SQL; es setzt "info" und darf werfen
  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2);
  -- eine Anweisung (DDL oder DML), mit Dauer
  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2);
  -- der Zugriffsweg einer Abfrage (EXPLAIN PLAN)
  PROCEDURE zugriff(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2);
  -- eine Abfrage mit genau einer Zahl, mehrmals gerufen: Ergebnis und Dauer
  PROCEDURE zeit(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2, p_mal PLS_INTEGER DEFAULT 20);
  -- einen Domaenenindex entfernen, der nicht heil ist (er sperrt sonst die Tabelle)
  PROCEDURE index_pruefen(p_index VARCHAR2);
  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER;
  PROCEDURE kopf;
  PROCEDURE summe(p_teil VARCHAR2);
END inventar8;
/
CREATE OR REPLACE PACKAGE BODY inventar8 AS
  g_ok    PLS_INTEGER := 0;
  g_wirft PLS_INTEGER := 0;

  PROCEDURE zeile(p_bereich VARCHAR2, p_test VARCHAR2, p_status VARCHAR2, p_info VARCHAR2) IS
  BEGIN
    IF p_status = 'OK' THEN
      g_ok := g_ok + 1;
    ELSE
      g_wirft := g_wirft + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, GREATEST(64, LENGTH(p_test) + 1)) || RPAD(p_status, 7) ||
                         SUBSTR(REGEXP_REPLACE(NVL(p_info, '-'), '\s+', ' '), 1, 1800));
  END zeile;

  FUNCTION stapel RETURN VARCHAR2 IS
  BEGIN
    RETURN 'SQLCODE ' || SQLCODE || ' ' || DBMS_UTILITY.FORMAT_ERROR_STACK;
  END stapel;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(6) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000, 2);
  END ms_seit;

  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2) IS
    l_info VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DECLARE info VARCHAR2(32767) := ''ok''; ' || p_decl ||
                      ' BEGIN ' || p_code || ' :1 := SUBSTR(info, 1, 1900); END;'
      USING OUT l_info;
    zeile(p_bereich, p_test, 'OK', l_info);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END probe;

  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2) IS
    l_t0 TIMESTAMP := SYSTIMESTAMP;
    l_n  PLS_INTEGER;
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    l_n := SQL%ROWCOUNT;
    zeile(p_bereich, p_test, 'OK', ms_seit(l_t0) || ' ms' || CASE WHEN l_n > 0 THEN ', ' || l_n || ' Zeilen' END);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END ddl;

  PROCEDURE zugriff(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2) IS
    l_info VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DELETE FROM plan_table WHERE statement_id = ''I8''';
    EXECUTE IMMEDIATE 'EXPLAIN PLAN SET STATEMENT_ID = ''I8'' FOR ' || p_sql;
    EXECUTE IMMEDIATE
      'SELECT LISTAGG(operation || NVL2(options, '' '' || options, NULL) || NVL2(object_name, '' '' || object_name, NULL), ' ||
      ''' < '') WITHIN GROUP (ORDER BY id) FROM plan_table WHERE statement_id = ''I8'''
      INTO l_info;
    zeile(p_bereich, p_test, 'OK', l_info);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END zugriff;

  PROCEDURE zeit(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2, p_mal PLS_INTEGER DEFAULT 20) IS
    l_t0 TIMESTAMP;
    l_n  NUMBER;
    l_1  NUMBER;
  BEGIN
    l_t0 := SYSTIMESTAMP;
    EXECUTE IMMEDIATE p_sql INTO l_n;
    l_1  := ms_seit(l_t0);
    l_t0 := SYSTIMESTAMP;
    FOR i IN 1 .. p_mal LOOP
      EXECUTE IMMEDIATE p_sql INTO l_n;
    END LOOP;
    zeile(p_bereich, p_test, 'OK', 'Ergebnis ' || l_n || '; erster Ruf ' || l_1 || ' ms, danach '
                                   || ROUND(ms_seit(l_t0) / p_mal, 2) || ' ms je Ruf');
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END zeit;

  PROCEDURE index_pruefen(p_index VARCHAR2) IS
    l_stand VARCHAR2(100);
  BEGIN
    SELECT status || '/' || NVL(domidx_status, '-') || '/' || NVL(domidx_opstatus, '-') INTO l_stand
      FROM user_indexes WHERE index_name = p_index;
    IF l_stand <> 'VALID/VALID/VALID' THEN
      EXECUTE IMMEDIATE 'DROP INDEX ' || p_index || ' FORCE';
      DBMS_OUTPUT.PUT_LINE('          ' || p_index || ' war ' || l_stand || ' und ist entfernt');
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      NULL;
  END index_pruefen;

  PROCEDURE kopf IS
  BEGIN
    g_ok    := 0;
    g_wirft := 0;
    DBMS_OUTPUT.PUT_LINE(RPAD('BEREICH', 10) || RPAD('PROBE', 64) || RPAD('STATUS', 7) || 'MELDUNG');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 180, '-'));
  END kopf;

  PROCEDURE summe(p_teil VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 180, '-'));
    DBMS_OUTPUT.PUT_LINE(p_teil || ': ' || (g_ok + g_wirft) || ' Proben   OK: ' || g_ok || '   WIRFT: ' || g_wirft);
  END summe;
END inventar8;
/
SHOW ERRORS

-- ===========================================================================
-- Teil B: der Typ JSON
-- ===========================================================================

PROMPT
PROMPT === B1 Tabellen mit JSON-Spalte, Regeln ===
BEGIN
  inventar8.kopf;
  inventar8.ddl('TABELLE', 'JSON-Spalte ohne Angaben',
                'CREATE TABLE inventar8_doc (medium_id NUMBER(10) NOT NULL, dok JSON NOT NULL, ' ||
                'CONSTRAINT inventar8_doc_pk PRIMARY KEY (medium_id))');
  inventar8.ddl('TABELLE', 'JSON (dok) STORE AS name (TABLESPACE ...)',
                'CREATE TABLE inventar8_doc2 (id NUMBER, dok JSON) ' ||
                'JSON (dok) STORE AS inventar8_dok2_lob (TABLESPACE ord_demo_data)');
  inventar8.ddl('TABELLE', 'LOB (dok) STORE AS SECUREFILE name (TABLESPACE ...)',
                'CREATE TABLE inventar8_doc3 (id NUMBER, dok JSON) ' ||
                'LOB (dok) STORE AS SECUREFILE inventar8_dok3_lob (TABLESPACE ord_demo_data)');
  inventar8.ddl('TABELLE', 'BLOB und JSON in einer Tabelle',
                'CREATE TABLE inventar8_voll (medium_id NUMBER(10) NOT NULL, inhalt BLOB, dok JSON, ' ||
                'CONSTRAINT inventar8_voll_pk PRIMARY KEY (medium_id)) ' ||
                'LOB (inhalt) STORE AS SECUREFILE inventar8_inhalt_lob (TABLESPACE ord_demo_data)');
  inventar8.ddl('TABELLE', 'einfache Tabelle fuer die Regeln',
                'CREATE TABLE inventar8_regel (id NUMBER, dok JSON)');
  inventar8.probe('TABELLE', 'so steht die Spalte im Dictionary', 't VARCHAR2(4000); l VARCHAR2(4000);',
                  q'~SELECT LISTAGG(table_name || '.' || column_name || ' ' || data_type || '(' || data_length || ')', ', ')
                              WITHIN GROUP (ORDER BY table_name)
                       INTO t FROM user_tab_columns WHERE table_name LIKE 'INVENTAR8%' AND column_name = 'DOK';
                     SELECT LISTAGG(table_name || '.' || column_name || ' ' || segment_name || ' securefile=' || securefile
                                    || ' in_row=' || in_row, ', ') WITHIN GROUP (ORDER BY table_name, column_name)
                       INTO l FROM user_lobs WHERE table_name LIKE 'INVENTAR8%';
                     info := t || ' | LOB: ' || l;~');
  inventar8.ddl('REGEL', 'CHECK mit JSON_EXISTS',
                q'~ALTER TABLE inventar8_regel ADD CONSTRAINT inventar8_ck1 CHECK (JSON_EXISTS(dok, '$.kennung'))~');
  inventar8.ddl('REGEL', 'CHECK mit JSON_VALUE',
                q'~ALTER TABLE inventar8_regel ADD CONSTRAINT inventar8_ck2
                   CHECK (JSON_VALUE(dok, '$.art') IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT'))~');
  inventar8.ddl('REGEL', 'IS JSON VALIDATE (JSON-Schema, erwartet: WIRFT)',
                q'~ALTER TABLE inventar8_regel ADD CONSTRAINT inventar8_ck3 CHECK (dok IS JSON VALIDATE '{"type":"object"}')~');
  inventar8.ddl('REGEL', 'virtuelle Spalte aus dem Dokument',
                q'~ALTER TABLE inventar8_regel ADD (kennung VARCHAR2(20)
                   GENERATED ALWAYS AS (JSON_VALUE(dok, '$.kennung' RETURNING VARCHAR2(20))) VIRTUAL)~');
  inventar8.ddl('REGEL', 'UNIQUE auf der virtuellen Spalte',
                'ALTER TABLE inventar8_regel ADD CONSTRAINT inventar8_uk UNIQUE (kennung)');
  inventar8.ddl('REGEL', 'gutes Dokument',
                q'~INSERT INTO inventar8_regel (id, dok) VALUES (1, JSON('{"kennung":"B01","art":"BILD"}'))~');
  inventar8.ddl('REGEL', 'ohne kennung (erwartet: WIRFT ORA-02290)',
                q'~INSERT INTO inventar8_regel (id, dok) VALUES (2, JSON('{"art":"BILD"}'))~');
  inventar8.ddl('REGEL', 'falsche art (erwartet: WIRFT ORA-02290)',
                q'~INSERT INTO inventar8_regel (id, dok) VALUES (3, JSON('{"kennung":"B02","art":"FILM"}'))~');
  inventar8.ddl('REGEL', 'kennung doppelt (erwartet: WIRFT ORA-00001)',
                q'~INSERT INTO inventar8_regel (id, dok) VALUES (4, JSON('{"kennung":"B01","art":"BILD"}'))~');
  inventar8.ddl('REGEL', 'kein JSON (erwartet: WIRFT)',
                q'~INSERT INTO inventar8_regel (id, dok) VALUES (5, JSON('{"kennung":"B05",'))~');
  inventar8.summe('B1');
END;
/
COMMIT;

PROMPT
PROMPT === B2 Zahlen, Zeiten und Texte im Dokument; PL/SQL ===
BEGIN
  inventar8.kopf;
  inventar8.probe('WERT', 'JSON_OBJECT RETURNING JSON: Zahl, DATE, TIMESTAMP, Text', 'j JSON;',
                  q'~SELECT JSON_OBJECT('z' VALUE 54.373, 'd' VALUE DATE '2026-09-12',
                                        't' VALUE TIMESTAMP '2026-09-12 07:13:00', 'x' VALUE 'Text' RETURNING JSON)
                       INTO j FROM dual;
                     SELECT 'z=' || JSON_VALUE(j, '$.z.type()') || ' d=' || JSON_VALUE(j, '$.d.type()') ||
                            ' t=' || JSON_VALUE(j, '$.t.type()') || ' x=' || JSON_VALUE(j, '$.x.type()') ||
                            ' | ' || JSON_SERIALIZE(j RETURNING VARCHAR2(400))
                       INTO info FROM dual;~');
  inventar8.probe('WERT', 'CAST(DATE AS TIMESTAMP) und zurueck als DATE', 'j JSON; d DATE;',
                  q'~SELECT JSON_OBJECT('t' VALUE CAST(TO_DATE('2026-09-12 07:13', 'YYYY-MM-DD HH24:MI') AS TIMESTAMP)
                                        RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_VALUE(j, '$.t' RETURNING DATE) INTO d FROM dual;
                     info := TO_CHAR(d, 'YYYY-MM-DD HH24:MI:SS');~');
  inventar8.probe('WERT', 'JSON_VALUE ... RETURNING DATE PRESERVE TIME', 'j JSON; d DATE;',
                  q'~SELECT JSON_OBJECT('t' VALUE TIMESTAMP '2026-09-12 07:13:00' RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_VALUE(j, '$.t' RETURNING DATE PRESERVE TIME) INTO d FROM dual;
                     info := TO_CHAR(d, 'YYYY-MM-DD HH24:MI:SS');~');
  inventar8.probe('WERT', 'JSON_VALUE ... RETURNING TIMESTAMP', 'j JSON; t TIMESTAMP;',
                  q'~SELECT JSON_OBJECT('t' VALUE TIMESTAMP '2026-09-12 07:13:00' RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_VALUE(j, '$.t' RETURNING TIMESTAMP) INTO t FROM dual;
                     info := TO_CHAR(t, 'YYYY-MM-DD HH24:MI:SS');~');
  inventar8.probe('WERT', 'Zeit als Text im JSON-Text bleibt Text', 'j JSON;',
                  q'~SELECT JSON('{"t":"2026-09-12T07:13:00"}') INTO j FROM dual;
                     SELECT JSON_VALUE(j, '$.t.type()') INTO info FROM dual;~');
  inventar8.probe('WERT', 'Zahl genau (54.373, 1E-7, 12 Stellen)', 'j JSON;',
                  q'~SELECT JSON_OBJECT('a' VALUE 54.373, 'b' VALUE 0.0000001, 'c' VALUE 123456789.123 RETURNING JSON) INTO j FROM dual;
                     SELECT CASE WHEN JSON_VALUE(j, '$.a' RETURNING NUMBER) = 54.373
                                  AND JSON_VALUE(j, '$.b' RETURNING NUMBER) = 0.0000001
                                  AND JSON_VALUE(j, '$.c' RETURNING NUMBER) = 123456789.123 THEN 'gleich' ELSE 'UNGLEICH' END
                            || ' ' || JSON_SERIALIZE(j RETURNING VARCHAR2(200))
                       INTO info FROM dual;~');
  inventar8.probe('WERT', 'Umlaute und ein Zeichen ausserhalb der BMP', 'j JSON; t VARCHAR2(100); r VARCHAR2(100);',
                  q'~t := TO_CHAR(UNISTR('M\00F6we \00DF \D83C\DF0A "5 < 7" \005C'));
                     SELECT JSON_OBJECT('t' VALUE t RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_VALUE(j, '$.t') INTO r FROM dual;
                     info := CASE WHEN r = t THEN 'gleich' ELSE 'UNGLEICH' END || ', ' || LENGTHB(r) || ' Byte';~');
  inventar8.probe('WERT', 'NULL: ABSENT ON NULL und leere Liste', 'j JSON;',
                  q'~SELECT JSON_OBJECT('a' VALUE CAST(NULL AS VARCHAR2(10)), 'b' VALUE 1,
                                        'l' VALUE (SELECT JSON_ARRAYAGG(dummy RETURNING JSON) FROM dual WHERE 1 = 0)
                                        ABSENT ON NULL RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('WERT', 'Schluessel doppelt', 'j JSON;',
                  q'~SELECT JSON('{"a":1,"a":2}') INTO j FROM dual;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('LANG', 'Text mit 73.000 Zeichen als ein Wert (bearbeitetes XMP)', 'j JSON; c CLOB; r CLOB;',
                  q'~DBMS_LOB.CREATETEMPORARY(c, TRUE);
                     FOR i IN 1 .. 73 LOOP
                       DBMS_LOB.WRITEAPPEND(c, 1000, RPAD('Kuestenarchiv ' || i || ' ', 1000, 'x'));
                     END LOOP;
                     SELECT JSON_OBJECT('xmp' VALUE c RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_VALUE(j, '$.xmp' RETURNING CLOB) INTO r FROM dual;
                     info := DBMS_LOB.GETLENGTH(r) || ' Zeichen, Vergleich ' || DBMS_LOB.COMPARE(c, r);~');
  inventar8.probe('LANG', 'derselbe Text ueber JSON_OBJECT_T', 'o JSON_OBJECT_T := JSON_OBJECT_T(); j JSON; c CLOB; r CLOB;',
                  q'~DBMS_LOB.CREATETEMPORARY(c, TRUE);
                     FOR i IN 1 .. 73 LOOP
                       DBMS_LOB.WRITEAPPEND(c, 1000, RPAD('Kuestenarchiv ' || i || ' ', 1000, 'x'));
                     END LOOP;
                     o.put('xmp', c);
                     j := o.to_json;
                     SELECT JSON_VALUE(j, '$.xmp' RETURNING CLOB) INTO r FROM dual;
                     info := DBMS_LOB.GETLENGTH(r) || ' Zeichen, Vergleich ' || DBMS_LOB.COMPARE(c, r);~');
  inventar8.probe('PLSQL', 'JSON -> JSON_OBJECT_T -> JSON', 'j JSON; o JSON_OBJECT_T;',
                  q'~SELECT JSON('{"titel":"alt","n":1}') INTO j FROM dual;
                     o := JSON_OBJECT_T(j);
                     o.put('titel', 'neu');
                     j := o.to_json;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('PLSQL', 'Liste mit JSON_ARRAY_T, Zeit mit put(DATE)', 'j JSON; o JSON_OBJECT_T := JSON_OBJECT_T(); a JSON_ARRAY_T := JSON_ARRAY_T();',
                  q'~a.append('Nordsee');
                     a.append('Morgen');
                     o.put('schlagworte', a);
                     o.put('am', TO_DATE('2026-09-12 07:13', 'YYYY-MM-DD HH24:MI'));
                     j := o.to_json;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) || ' am=' || JSON_VALUE(j, '$.am.type()')
                       INTO info FROM dual;~');
  inventar8.ddl('PLSQL', 'gespeicherte Funktion mit JSON als Angabe und Rueckgabe',
                q'~CREATE OR REPLACE FUNCTION inventar8_echo(p JSON) RETURN JSON AUTHID DEFINER IS
                     l JSON;
                   BEGIN
                     SELECT JSON_TRANSFORM(p, SET '$.echo' = 'ja') INTO l FROM dual;
                     RETURN l;
                   END;~');
  inventar8.probe('PLSQL', 'die Funktion aus SQL gerufen', NULL,
                  q'~SELECT JSON_SERIALIZE(inventar8_echo(JSON('{"a":1}')) RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('PLSQL', '%ROWTYPE und Sammlung mit JSON',
                  'TYPE t_liste IS TABLE OF inventar8_regel%ROWTYPE; l t_liste;',
                  q'~SELECT * BULK COLLECT INTO l FROM inventar8_regel;
                     info := l.COUNT || ' Zeilen';~');
  inventar8.summe('B2');
END;
/

PROMPT
PROMPT === B3 Aendern und Vergleichen ===
BEGIN
  inventar8.kopf;
  inventar8.probe('AENDERN', 'JSON_TRANSFORM: SET, APPEND, REMOVE', 'j JSON;',
                  q'~SELECT JSON_TRANSFORM(JSON('{"titel":"alt","weg":1,"liste":["a"]}'),
                                           SET '$.titel' = 'neu', APPEND '$.liste' = 'b', REMOVE '$.weg')
                       INTO j FROM dual;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('AENDERN', 'JSON_TRANSFORM: ein Dokument einsetzen', 'j JSON;',
                  q'~SELECT JSON_TRANSFORM(JSON('{"a":1}'), SET '$.meta' = JSON('{"exif":{"Make":"x"}}'))
                       INTO j FROM dual;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('AENDERN', 'JSON_MERGEPATCH mit dem Typ JSON', 'j JSON;',
                  q'~SELECT JSON_MERGEPATCH(JSON('{"a":1,"b":2}'), JSON('{"b":null,"c":3}') RETURNING JSON) INTO j FROM dual;
                     SELECT JSON_SERIALIZE(j RETURNING VARCHAR2(200)) INTO info FROM dual;~');
  inventar8.probe('GLEICH', 'JSON_EQUAL mit dem Typ JSON', NULL,
                  q'~SELECT CASE WHEN JSON_EQUAL(JSON('{"a":1,"b":[1,2]}'), JSON('{"b":[1,2],"a":1.0}'))
                                 THEN 'gleich' ELSE 'ungleich' END INTO info FROM dual;~');
  inventar8.probe('GLEICH', 'JSON_EQUAL ueber JSON_SERIALIZE', NULL,
                  q'~SELECT CASE WHEN JSON_EQUAL(JSON_SERIALIZE(JSON('{"a":1,"b":[1,2]}') RETURNING CLOB),
                                                 JSON_SERIALIZE(JSON('{"b":[1,2],"a":1.0}') RETURNING CLOB))
                                 THEN 'gleich' ELSE 'ungleich' END INTO info FROM dual;~');
  inventar8.probe('GLEICH', 'Reihenfolge der Schluessel bleibt?', NULL,
                  q'~SELECT JSON_SERIALIZE(JSON('{"z":1,"a":2,"m":{"y":1,"b":2}}') RETURNING VARCHAR2(200))
                       INTO info FROM dual;~');
  inventar8.probe('GLEICH', 'JSON_SERIALIZE ... ORDERED (erwartet: WIRFT)', NULL,
                  q'~EXECUTE IMMEDIATE 'SELECT JSON_SERIALIZE(JSON(''{"z":1,"a":2}'') RETURNING VARCHAR2(200) ORDERED) FROM dual'
                       INTO info;~');
  inventar8.summe('B3');
END;
/
ROLLBACK;

-- ===========================================================================
-- Teil C: das Archiv als JSON
-- ===========================================================================

PROMPT
PROMPT === C1 EXIF, XMP und comments als Liste von Feldern ===
BEGIN
  inventar8.kopf;
  inventar8.probe('XML', 'JSON unmittelbar aus XMLType (erwartet: WIRFT)', 'j JSON;',
                  q'~EXECUTE IMMEDIATE 'SELECT JSON(XMLTYPE(''<a><b>1</b></a>'')) FROM dual' INTO j;~');
  inventar8.probe('XML', 'EXIF von B01, Spalte unmittelbar (objektrelational)', 'n NUMBER; t VARCHAR2(4000); t0 TIMESTAMP := SYSTIMESTAMP;',
                  q'~SELECT COUNT(*), SUBSTR(LISTAGG(x.gruppe || '.' || x.feld || '=' || x.wert, ', ' ON OVERFLOW TRUNCATE)
                                             WITHIN GROUP (ORDER BY x.nr), 1, 1500)
                       INTO n, t
                       FROM ka_medium k, ka_metadaten m,
                            XMLTABLE('for $e in $d//*[not(*)] return <f g="{local-name($e/..)}" n="{local-name($e)}">{string($e)}</f>'
                                     PASSING m.exif AS "d"
                                     COLUMNS nr     FOR ORDINALITY,
                                             gruppe VARCHAR2(100)  PATH '@g',
                                             feld   VARCHAR2(100)  PATH '@n',
                                             wert   VARCHAR2(1000) PATH '.') x
                      WHERE m.medium_id = k.medium_id AND k.kennung = 'B01';
                     info := n || ' Felder, ' || inventar8.ms_seit(t0) || ' ms: ' || t;~');
  inventar8.probe('XML', 'EXIF von B01, vorher als Text gelesen', 'n NUMBER; t VARCHAR2(4000); d XMLTYPE; t0 TIMESTAMP := SYSTIMESTAMP;',
                  q'~SELECT XMLTYPE(XMLSERIALIZE(CONTENT m.exif AS CLOB)) INTO d
                       FROM ka_medium k, ka_metadaten m
                      WHERE m.medium_id = k.medium_id AND k.kennung = 'B01';
                     SELECT COUNT(*), SUBSTR(LISTAGG(x.gruppe || '.' || x.feld || '=' || x.wert, ', ' ON OVERFLOW TRUNCATE)
                                             WITHIN GROUP (ORDER BY x.nr), 1, 1500)
                       INTO n, t
                       FROM XMLTABLE('for $e in $d//*[not(*)] return <f g="{local-name($e/..)}" n="{local-name($e)}">{string($e)}</f>'
                                     PASSING d AS "d"
                                     COLUMNS nr     FOR ORDINALITY,
                                             gruppe VARCHAR2(100)  PATH '@g',
                                             feld   VARCHAR2(100)  PATH '@n',
                                             wert   VARCHAR2(1000) PATH '.') x;
                     info := n || ' Felder, ' || inventar8.ms_seit(t0) || ' ms: ' || t;~');
  inventar8.probe('XML', 'XMP von B01: Eigenschaften mit Praefix, Listen einzeln', 'n NUMBER; t VARCHAR2(4000); d XMLTYPE;',
                  q'~SELECT XMLTYPE(XMLSERIALIZE(CONTENT m.xmp AS CLOB)) INTO d
                       FROM ka_medium k, ka_metadaten m
                      WHERE m.medium_id = k.medium_id AND k.kennung = 'B01';
                     SELECT COUNT(*), SUBSTR(LISTAGG(x.feld || NVL2(x.sprache, '[' || x.sprache || ']', NULL) || '=' || x.wert, ', '
                                                     ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY x.nr), 1, 1500)
                       INTO n, t
                       FROM XMLTABLE('declare namespace rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";
                                      for $p in $d//rdf:Description/*
                                      for $w in (if ($p//rdf:li) then $p//rdf:li else $p)
                                      return <f n="{name($p)}" l="{$w/@xml:lang}">{string($w)}</f>'
                                     PASSING d AS "d"
                                     COLUMNS nr      FOR ORDINALITY,
                                             feld    VARCHAR2(100)  PATH '@n',
                                             sprache VARCHAR2(20)   PATH '@l',
                                             wert    VARCHAR2(1000) PATH '.') x;
                     info := n || ' Werte: ' || t;~');
  inventar8.probe('XML', 'comments von V03: Eigenschaften und Felder', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), SUBSTR(LISTAGG(x.quelle || '.' || x.feld || '=' || x.wert, ', ' ON OVERFLOW TRUNCATE)
                                             WITHIN GROUP (ORDER BY x.nr), 1, 1500)
                       INTO n, t
                       FROM ka_medium k, ka_metadaten m,
                            XMLTABLE('for $e in $d//*[local-name(.) = "eigenschaft" or local-name(.) = "feld"]
                                      return <f q="{if ($e/../@quelle) then string($e/../@quelle) else local-name($e/..)}"
                                                n="{if ($e/@name) then string($e/@name) else string($e/@id)}">{string($e)}</f>'
                                     PASSING m.medium AS "d"
                                     COLUMNS nr     FOR ORDINALITY,
                                             quelle VARCHAR2(100)  PATH '@q',
                                             feld   VARCHAR2(100)  PATH '@n',
                                             wert   VARCHAR2(1000) PATH '.') x
                      WHERE m.medium_id = k.medium_id AND k.kennung = 'V03';
                     info := n || ' Felder: ' || t;~');
  inventar8.probe('XML', 'wie viele Medien EXIF, IPTC und XMP haben', 'e NUMBER; i NUMBER; x NUMBER; g NUMBER;',
                  q'~SELECT COUNT(CASE WHEN m.exif IS NOT NULL THEN 1 END), COUNT(CASE WHEN m.iptc IS NOT NULL THEN 1 END),
                            COUNT(CASE WHEN m.xmp IS NOT NULL THEN 1 END), MAX(DBMS_LOB.GETLENGTH(XMLSERIALIZE(CONTENT m.xmp AS CLOB)))
                       INTO e, i, x, g FROM ka_metadaten m;
                     info := 'EXIF ' || e || ', IPTC ' || i || ', XMP ' || x || ', groesstes XMP ' || g || ' Zeichen';~');
  inventar8.probe('XML', 'EXIF-Felder, die in einer Gruppe mehrfach vorkommen', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), SUBSTR(LISTAGG(kennung || ' ' || gruppe || '.' || feld || ' x' || anzahl, ', ' ON OVERFLOW TRUNCATE)
                                             WITHIN GROUP (ORDER BY kennung, feld), 1, 1500)
                       INTO n, t
                       FROM (SELECT k.kennung, x.gruppe, x.feld, COUNT(*) AS anzahl
                               FROM ka_medium k, ka_metadaten m,
                                    XMLTABLE('for $e in $d//*[not(*)]
                                              return <f g="{local-name($e/..)}" n="{local-name($e)}"/>'
                                             PASSING CASE WHEN m.exif IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT m.exif AS CLOB)) END AS "d"
                                             COLUMNS gruppe VARCHAR2(100) PATH '@g',
                                                     feld   VARCHAR2(100) PATH '@n') x
                              WHERE m.medium_id = k.medium_id AND m.exif IS NOT NULL
                              GROUP BY k.kennung, x.gruppe, x.feld
                             HAVING COUNT(*) > 1);
                     info := n || ': ' || NVL(t, 'keine');~');
  inventar8.summe('C1');
END;
/

PROMPT
PROMPT === C2 Ein Dokument je Medium (Entwurf, noch nicht die endgueltige Form) ===
CREATE OR REPLACE FUNCTION inventar8_dok(p_id NUMBER) RETURN JSON AUTHID DEFINER IS
  l_exif_x XMLTYPE;
  l_xmp_x  XMLTYPE;
  l_exif   JSON;
  l_xmp    JSON;
  l_worte  JSON;
  l_ort    JSON;
  l_pos    JSON;
  l_dok    JSON;
BEGIN
  SELECT CASE WHEN m.exif IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT m.exif AS CLOB)) END,
         CASE WHEN m.xmp  IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT m.xmp  AS CLOB)) END
    INTO l_exif_x, l_xmp_x
    FROM ka_medium k
    LEFT JOIN ka_metadaten m ON m.medium_id = k.medium_id
   WHERE k.medium_id = p_id;

  IF l_exif_x IS NOT NULL THEN
    SELECT JSON_OBJECTAGG(KEY g.gruppe VALUE g.felder RETURNING JSON)
      INTO l_exif
      FROM (SELECT y.gruppe, JSON_OBJECTAGG(KEY y.feld VALUE y.wert RETURNING JSON) AS felder
              FROM (SELECT x.gruppe, x.feld, MIN(x.wert) AS wert   -- doppelte Felder zaehlt C1
                      FROM XMLTABLE('for $e in $d//*[not(*)]
                                     return <f g="{local-name($e/..)}" n="{local-name($e)}">{string($e)}</f>'
                                    PASSING l_exif_x AS "d"
                                    COLUMNS gruppe VARCHAR2(100)  PATH '@g',
                                            feld   VARCHAR2(100)  PATH '@n',
                                            wert   VARCHAR2(4000) PATH '.') x
                     GROUP BY x.gruppe, x.feld) y
             GROUP BY y.gruppe) g;
  END IF;

  IF l_xmp_x IS NOT NULL THEN
    SELECT JSON_OBJECTAGG(KEY g.feld VALUE g.werte RETURNING JSON)
      INTO l_xmp
      FROM (SELECT x.feld, JSON_ARRAYAGG(x.wert ORDER BY x.nr RETURNING JSON) AS werte
              FROM XMLTABLE('declare namespace rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";
                             for $p in $d//rdf:Description/*
                             for $w in (if ($p//rdf:li) then $p//rdf:li else $p)
                             return <f n="{name($p)}">{string($w)}</f>'
                            PASSING l_xmp_x AS "d"
                            COLUMNS nr   FOR ORDINALITY,
                                    feld VARCHAR2(100)  PATH '@n',
                                    wert VARCHAR2(4000) PATH '.') x
             GROUP BY x.feld) g;
  END IF;

  SELECT JSON_ARRAYAGG(w.wort ORDER BY w.nr RETURNING JSON)
    INTO l_worte
    FROM (SELECT LEVEL AS nr, TRIM(REGEXP_SUBSTR(k.schlagworte, '[^,]+', 1, LEVEL)) AS wort
            FROM (SELECT schlagworte FROM ka_medium WHERE medium_id = p_id) k
         CONNECT BY LEVEL <= REGEXP_COUNT(k.schlagworte, '[^,]+')) w
   WHERE w.wort IS NOT NULL;

  BEGIN
    SELECT JSON_OBJECT('kuerzel' VALUE o.kuerzel, 'name' VALUE o.name, 'gemeinde' VALUE o.gemeinde,
                       'region' VALUE o.region ABSENT ON NULL RETURNING JSON)
      INTO l_ort
      FROM ka_medium k
      JOIN ka_ort o ON o.ort_id = k.ort_id
     WHERE k.medium_id = p_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      l_ort := NULL;
  END;

  BEGIN
    SELECT JSON_OBJECT('breite' VALUE p.breite, 'laenge' VALUE p.laenge, 'hoehe' VALUE p.hoehe,
                       'quelle' VALUE p.quelle ABSENT ON NULL RETURNING JSON)
      INTO l_pos
      FROM ka_position p
     WHERE p.medium_id = p_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      l_pos := NULL;
  END;

  SELECT JSON_OBJECT(
           'kennung'        VALUE k.kennung,
           'art'            VALUE k.art,
           'titel'          VALUE k.titel,
           'beschreibung'   VALUE k.beschreibung,
           'sammlung'       VALUE JSON_OBJECT('kuerzel' VALUE s.kuerzel, 'name' VALUE s.name RETURNING JSON),
           'ort'            VALUE l_ort,
           'aufgenommen_am' VALUE CAST(k.aufgenommen_am AS TIMESTAMP),
           'schlagworte'    VALUE l_worte,
           'datei'          VALUE JSON_OBJECT('name' VALUE k.dateiname, 'mime' VALUE u.mime_type, 'format' VALUE u.format,
                                              'bytes' VALUE u.groesse_bytes, 'sha256' VALUE k.pruefsumme
                                              ABSENT ON NULL RETURNING JSON),
           'technik'        VALUE JSON_OBJECT('breite' VALUE u.breite, 'hoehe' VALUE u.hoehe, 'dauer' VALUE u.dauer
                                              ABSENT ON NULL RETURNING JSON),
           'metadaten'      VALUE JSON_OBJECT('exif' VALUE l_exif, 'xmp' VALUE l_xmp ABSENT ON NULL RETURNING JSON),
           'position'       VALUE l_pos
           ABSENT ON NULL RETURNING JSON)
    INTO l_dok
    FROM ka_medium k
    JOIN ka_sammlung s          ON s.sammlung_id = k.sammlung_id
    JOIN ka_medium_uebersicht u ON u.medium_id   = k.medium_id
   WHERE k.medium_id = p_id;
  RETURN l_dok;
END inventar8_dok;
/
SHOW ERRORS FUNCTION inventar8_dok

DECLARE
  l_n PLS_INTEGER := 0;
BEGIN
  inventar8.kopf;
  inventar8.ddl('AUFBAU', 'ein Dokument je Medium (Funktion mit EXIF und XMP)',
                'INSERT INTO inventar8_doc (medium_id, dok) SELECT medium_id, inventar8_dok(medium_id) FROM ka_medium');
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM inventar8_doc' INTO l_n;
  IF l_n = 0 THEN
    -- damit die Teile D bis F trotzdem etwas messen
    inventar8.ddl('AUFBAU', 'Ersatz: flache Dokumente ohne Metadaten',
                  q'~INSERT INTO inventar8_doc (medium_id, dok)
                     SELECT u.medium_id,
                            JSON_OBJECT('kennung' VALUE u.kennung, 'art' VALUE u.art, 'titel' VALUE u.titel,
                                        'schlagworte' VALUE JSON_ARRAY(k.schlagworte RETURNING JSON),
                                        'datei' VALUE JSON_OBJECT('format' VALUE u.format, 'bytes' VALUE u.groesse_bytes RETURNING JSON),
                                        'technik' VALUE JSON_OBJECT('breite' VALUE u.breite, 'hoehe' VALUE u.hoehe RETURNING JSON)
                                        ABSENT ON NULL RETURNING JSON)
                       FROM ka_medium_uebersicht u JOIN ka_medium k ON k.medium_id = u.medium_id~');
  END IF;
  COMMIT;
  inventar8.probe('AUFBAU', 'Typen im Dokument von B01', NULL,
                  q'~SELECT 'aufgenommen_am=' || JSON_VALUE(d.dok, '$.aufgenommen_am.type()') ||
                            ' breite=' || JSON_VALUE(d.dok, '$.technik.breite.type()') ||
                            ' schlagworte=' || JSON_VALUE(d.dok, '$.schlagworte.size()') ||
                            ' Make=' || JSON_VALUE(d.dok, '$.metadaten.exif.TiffIfd.Make') ||
                            ' dc:title=' || JSON_VALUE(d.dok, '$.metadaten.xmp."dc:title"[0]')
                       INTO info
                       FROM inventar8_doc d JOIN ka_medium k ON k.medium_id = d.medium_id
                      WHERE k.kennung = 'B01';~');
  inventar8.probe('GROESSE', 'JSON als Text, EXIF und XMP als XML (Summe in Byte)', 'a NUMBER; b NUMBER; c NUMBER;',
                  q'~SELECT SUM(DBMS_LOB.GETLENGTH(JSON_SERIALIZE(dok RETURNING BLOB))),
                            MAX(DBMS_LOB.GETLENGTH(JSON_SERIALIZE(dok RETURNING BLOB))) INTO a, b FROM inventar8_doc;
                     SELECT SUM(NVL(DBMS_LOB.GETLENGTH(XMLSERIALIZE(CONTENT exif AS CLOB)), 0) +
                                NVL(DBMS_LOB.GETLENGTH(XMLSERIALIZE(CONTENT xmp  AS CLOB)), 0)) INTO c FROM ka_metadaten;
                     info := 'JSON-Text ' || a || ', groesstes ' || b || '; XML ' || c;~');
  inventar8.probe('GROESSE', 'OSON: VSIZE(dok)', 'a NUMBER; b NUMBER;',
                  q'~EXECUTE IMMEDIATE 'SELECT SUM(VSIZE(dok)), MAX(VSIZE(dok)) FROM inventar8_doc' INTO a, b;
                     info := 'Summe ' || a || ', groesstes ' || b;~');
  inventar8.probe('GROESSE', 'OSON: JSON_QUERY ... RETURNING BLOB FORMAT OSON', 'a NUMBER;',
                  q'~EXECUTE IMMEDIATE 'SELECT SUM(DBMS_LOB.GETLENGTH(JSON_QUERY(dok, ''$'' RETURNING BLOB FORMAT OSON))) FROM inventar8_doc'
                       INTO a;
                     info := 'Summe ' || a;~');
  inventar8.probe('SCHEMA', 'JSON_DATAGUIDE ueber alle Dokumente', 'c CLOB;',
                  q'~SELECT JSON_DATAGUIDE(dok) INTO c FROM inventar8_doc;
                     info := DBMS_LOB.GETLENGTH(c) || ' Zeichen, ' || REGEXP_COUNT(c, '"o:path"') || ' Pfade: ' || DBMS_LOB.SUBSTR(c, 300, 1);~');
  inventar8.summe('C2');
END;
/

PROMPT
PROMPT --- C2a Drei Dokumente zum Ansehen (B01, V03, D09)
SET HEADING OFF
COLUMN dokument FORMAT A200
SELECT JSON_SERIALIZE(d.dok RETURNING CLOB PRETTY) AS dokument
  FROM inventar8_doc d
  JOIN ka_medium k ON k.medium_id = d.medium_id
 WHERE k.kennung IN ('B01', 'V03', 'D09')
 ORDER BY k.kennung;
SET HEADING ON

PROMPT
PROMPT === C3 Die Inhalte aus den ORDSYS-Objekten in eine BLOB-Spalte ===
BEGIN
  inventar8.kopf;
  inventar8.ddl('INHALT', 'Bilder',
                'INSERT INTO inventar8_voll (medium_id, inhalt, dok) SELECT o.medium_id, o.bild.source.localData, d.dok ' ||
                'FROM ka_bild o JOIN inventar8_doc d ON d.medium_id = o.medium_id');
  inventar8.ddl('INHALT', 'Toene',
                'INSERT INTO inventar8_voll (medium_id, inhalt, dok) SELECT o.medium_id, o.audio.source.localData, d.dok ' ||
                'FROM ka_audio o JOIN inventar8_doc d ON d.medium_id = o.medium_id');
  inventar8.ddl('INHALT', 'Filme',
                'INSERT INTO inventar8_voll (medium_id, inhalt, dok) SELECT o.medium_id, o.video.source.localData, d.dok ' ||
                'FROM ka_video o JOIN inventar8_doc d ON d.medium_id = o.medium_id');
  inventar8.ddl('INHALT', 'Dokumente',
                'INSERT INTO inventar8_voll (medium_id, inhalt, dok) SELECT o.medium_id, o.dokument.source.localData, d.dok ' ||
                'FROM ka_dokument o JOIN inventar8_doc d ON d.medium_id = o.medium_id');
  COMMIT;
  inventar8.probe('INHALT', 'Byte fuer Byte gleich KA_ROH', 'n NUMBER; g NUMBER; b NUMBER; l NUMBER;',
                  q'~SELECT COUNT(*),
                            COUNT(CASE WHEN NVL(DBMS_LOB.GETLENGTH(v.inhalt), 0) = NVL(DBMS_LOB.GETLENGTH(r.inhalt), 0)
                                        AND (NVL(DBMS_LOB.GETLENGTH(v.inhalt), 0) = 0
                                             OR DBMS_LOB.COMPARE(v.inhalt, r.inhalt) = 0) THEN 1 END),
                            SUM(DBMS_LOB.GETLENGTH(v.inhalt)),
                            COUNT(CASE WHEN NVL(DBMS_LOB.GETLENGTH(v.inhalt), 0) = 0 THEN 1 END)
                       INTO n, g, b, l
                       FROM inventar8_voll v LEFT JOIN ka_roh r ON r.medium_id = v.medium_id;
                     info := g || ' von ' || n || ' gleich, ' || b || ' Byte, ohne Inhalt: ' || l;~');
  inventar8.probe('INHALT', 'Vorschaubilder, Standbilder, Ableitungen: Zahl und Byte', 'a VARCHAR2(200); b VARCHAR2(200); c VARCHAR2(200);',
                  q'~SELECT COUNT(DBMS_LOB.GETLENGTH(o.vorschau.source.localData)) || ' Vorschaubilder '
                            || SUM(DBMS_LOB.GETLENGTH(o.vorschau.source.localData)) INTO a FROM ka_bild o;
                     SELECT COUNT(DBMS_LOB.GETLENGTH(o.standbild.source.localData)) || ' Standbilder '
                            || SUM(DBMS_LOB.GETLENGTH(o.standbild.source.localData)) INTO b FROM ka_video o;
                     SELECT COUNT(DBMS_LOB.GETLENGTH(o.bild.source.localData)) || ' Ableitungen '
                            || SUM(DBMS_LOB.GETLENGTH(o.bild.source.localData)) INTO c FROM ka_ableitung o;
                     info := a || ', ' || b || ', ' || c;~');
  inventar8.summe('C3');
END;
/

-- ===========================================================================
-- Teil D: Indizes und relationale Sicht
-- ===========================================================================

PROMPT
PROMPT === D1 Index auf einen Wert, Multivalue-Index ===
BEGIN
  inventar8.kopf;
  inventar8.ddl('STATISTIK', 'Tabelle vermessen', q'~BEGIN DBMS_STATS.GATHER_TABLE_STATS(USER, 'INVENTAR8_DOC'); END;~');
  inventar8.ddl('INDEX', 'JSON_VALUE ... RETURNING NUMBER (technik.breite)',
                q'~CREATE INDEX inventar8_breite_ix ON inventar8_doc
                   (JSON_VALUE(dok, '$.technik.breite' RETURNING NUMBER ERROR ON ERROR NULL ON EMPTY))~');
  inventar8.ddl('INDEX', 'JSON_VALUE ... UNIQUE (kennung)',
                q'~CREATE UNIQUE INDEX inventar8_kennung_ix ON inventar8_doc
                   (JSON_VALUE(dok, '$.kennung' RETURNING VARCHAR2(20) ERROR ON ERROR))~');
  inventar8.ddl('INDEX', 'MULTIVALUE auf schlagworte (Punktschreibweise)',
                'CREATE MULTIVALUE INDEX inventar8_wort_ix ON inventar8_doc d (d.dok.schlagworte[*].string())');
  inventar8.ddl('INDEX', 'MULTIVALUE mit JSON_TABLE (Wort und Nummer)',
                q'~CREATE MULTIVALUE INDEX inventar8_wort2_ix ON inventar8_doc
                   (JSON_TABLE(dok, '$.schlagworte[*]' ERROR ON ERROR NULL ON EMPTY NULL ON MISMATCH
                    COLUMNS (wort VARCHAR2(100) PATH '$', nr FOR ORDINALITY)))~');
  inventar8.zugriff('ZUGRIFF', 'breite > 1000, wie im Index geschrieben',
                    q'~SELECT /*+ INDEX(d inventar8_breite_ix) */ COUNT(*) FROM inventar8_doc d
                        WHERE JSON_VALUE(dok, '$.technik.breite' RETURNING NUMBER ERROR ON ERROR NULL ON EMPTY) > 1000~');
  inventar8.zugriff('ZUGRIFF', 'breite > 1000, kurz geschrieben',
                    q'~SELECT /*+ INDEX(d inventar8_breite_ix) */ COUNT(*) FROM inventar8_doc d
                        WHERE JSON_VALUE(dok, '$.technik.breite' RETURNING NUMBER) > 1000~');
  inventar8.zugriff('ZUGRIFF', 'breite > 1000, Punktschreibweise',
                    'SELECT /*+ INDEX(d inventar8_breite_ix) */ COUNT(*) FROM inventar8_doc d WHERE d.dok.technik.breite.number() > 1000');
  inventar8.zugriff('ZUGRIFF', 'Schlagwort: JSON_EXISTS mit @.string()',
                    q'~SELECT COUNT(*) FROM inventar8_doc d WHERE JSON_EXISTS(d.dok, '$.schlagworte[*]?(@.string() == "Nordsee")')~');
  inventar8.zugriff('ZUGRIFF', 'dasselbe mit INDEX-Hinweis',
                    q'~SELECT /*+ INDEX(d inventar8_wort_ix) */ COUNT(*) FROM inventar8_doc d
                        WHERE JSON_EXISTS(d.dok, '$.schlagworte[*]?(@.string() == "Nordsee")')~');
  inventar8.zugriff('ZUGRIFF', 'Schlagwort: JSON_EXISTS mit PASSING',
                    q'~SELECT /*+ INDEX(d inventar8_wort_ix) */ COUNT(*) FROM inventar8_doc d
                        WHERE JSON_EXISTS(d.dok, '$.schlagworte[*]?(@.string() == $w)' PASSING 'Nordsee' AS "w")~');
  inventar8.probe('SUCHE', 'Schlagwort mit Umlaut (Leuchttuerme)', 'n NUMBER; k NUMBER; w VARCHAR2(50);',
                  q'~w := TO_CHAR(UNISTR('Leuchtt\00FCrme'));
                     SELECT COUNT(*) INTO n FROM inventar8_doc d
                      WHERE JSON_EXISTS(d.dok, '$.schlagworte[*]?(@.string() == $w)' PASSING w AS "w");
                     SELECT COUNT(*) INTO k FROM ka_medium
                      WHERE ',' || REPLACE(schlagworte, ', ', ',') || ',' LIKE '%,' || w || ',%';
                     info := 'JSON ' || n || ', klassisch ' || k;~');
  inventar8.summe('D1');
END;
/

PROMPT
PROMPT === D2 JSON-Suchindex ===
DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(100);
  l_worte t_liste := t_liste('Leuchtturm', 'Kutter', 'Buesum', '%turm%', '?Kuter', 'Nordsee AND Morgen', 'Kuestenarchiv');

  PROCEDURE suchen(p_fassung VARCHAR2) IS
  BEGIN
    FOR i IN 1 .. l_worte.COUNT LOOP
      inventar8.zeit('SUCHE', p_fassung || ': JSON_TEXTCONTAINS $ ' || l_worte(i),
                     'SELECT COUNT(*) FROM inventar8_doc WHERE JSON_TEXTCONTAINS(dok, ''$'', ''' || l_worte(i) || ''')', 5);
    END LOOP;
    inventar8.zeit('SUCHE', p_fassung || ': nur im Titel, Leuchtturm',
                   q'~SELECT COUNT(*) FROM inventar8_doc WHERE JSON_TEXTCONTAINS(dok, '$.titel', 'Leuchtturm')~', 5);
    inventar8.zeit('SUCHE', p_fassung || ': nur in dc:title, Leuchtturm',
                   q'~SELECT COUNT(*) FROM inventar8_doc WHERE JSON_TEXTCONTAINS(dok, '$.metadaten.xmp."dc:title"', 'Leuchtturm')~', 5);
    inventar8.zugriff('ZUGRIFF', p_fassung || ': JSON_TEXTCONTAINS',
                      q'~SELECT COUNT(*) FROM inventar8_doc WHERE JSON_TEXTCONTAINS(dok, '$', 'Leuchtturm')~');
    inventar8.zugriff('ZUGRIFF', p_fassung || ': JSON_EXISTS auf ein Feld ohne eigenen Index',
                      q'~SELECT COUNT(*) FROM inventar8_doc
                          WHERE JSON_EXISTS(dok, '$.metadaten.exif.TiffIfd?(@.Make == "Kuestenarchiv")')~');
  END suchen;
BEGIN
  inventar8.kopf;
  inventar8.ddl('INDEX', 'CREATE SEARCH INDEX ... FOR JSON, SYNC (ON COMMIT)',
                q'~CREATE SEARCH INDEX inventar8_such_ix ON inventar8_doc (dok) FOR JSON PARAMETERS ('SYNC (ON COMMIT)')~');
  inventar8.index_pruefen('INVENTAR8_SUCH_IX');
  suchen('ohne Vorgaben');
  inventar8.ddl('INDEX', 'Suchindex wieder entfernen', 'DROP INDEX inventar8_such_ix FORCE');
  inventar8.ddl('INDEX', 'mit Lexer, Wortliste und Stoppliste aus 7c',
                q'~CREATE SEARCH INDEX inventar8_such_ix ON inventar8_doc (dok) FOR JSON
                   PARAMETERS ('LEXER ka_lexer WORDLIST ka_wortliste STOPLIST ka_stoppliste SYNC (ON COMMIT)')~');
  inventar8.index_pruefen('INVENTAR8_SUCH_IX');
  suchen('mit Vorgaben');
  inventar8.summe('D2');
END;
/

PROMPT
PROMPT === D3 Aendern bei vorhandenen Indizes ===
BEGIN
  inventar8.kopf;
  inventar8.ddl('AENDERN', 'JSON_TRANSFORM an einem Medium (Titel, Schlagwort)',
                q'~UPDATE inventar8_doc d
                      SET d.dok = JSON_TRANSFORM(d.dok, SET '$.titel' = 'Pruefwort8 am Titel', APPEND '$.schlagworte' = 'Pruefwort8')
                    WHERE d.medium_id = (SELECT medium_id FROM ka_medium WHERE kennung = 'B01')~');
  COMMIT;
  inventar8.zeit('SUCHE', 'nach dem COMMIT: Volltext findet das Wort (1)',
                 q'~SELECT COUNT(*) FROM inventar8_doc WHERE JSON_TEXTCONTAINS(dok, '$.titel', 'Pruefwort8')~', 1);
  inventar8.zeit('SUCHE', 'nach dem COMMIT: Schlagwort findet das Medium (1)',
                 q'~SELECT COUNT(*) FROM inventar8_doc d WHERE JSON_EXISTS(d.dok, '$.schlagworte[*]?(@.string() == "Pruefwort8")')~', 1);
  inventar8.probe('INDEX', 'ausstehende Zeilen im Suchindex', 'n NUMBER;',
                  q'~SELECT COUNT(*) INTO n FROM ctx_user_pending WHERE pnd_index_name = 'INVENTAR8_SUCH_IX';
                     info := n || ' ausstehend';~');
  inventar8.summe('D3');
END;
/

PROMPT
PROMPT === D4 Relationale Sicht ueber den Dokumenten ===
BEGIN
  inventar8.kopf;
  inventar8.ddl('SICHT', 'Spalten wie KA_MEDIUM_UEBERSICHT (Auszug)',
                q'~CREATE OR REPLACE VIEW inventar8_sicht AS
                   SELECT d.medium_id,
                          JSON_VALUE(d.dok, '$.kennung' RETURNING VARCHAR2(20))                   AS kennung,
                          JSON_VALUE(d.dok, '$.art' RETURNING VARCHAR2(10))                       AS art,
                          JSON_VALUE(d.dok, '$.sammlung.kuerzel' RETURNING VARCHAR2(30))          AS sammlung,
                          JSON_VALUE(d.dok, '$.ort.name' RETURNING VARCHAR2(200))                 AS ort,
                          CAST(JSON_VALUE(d.dok, '$.aufgenommen_am' RETURNING TIMESTAMP) AS DATE) AS aufgenommen_am,
                          JSON_VALUE(d.dok, '$.datei.format' RETURNING VARCHAR2(80))              AS format,
                          JSON_VALUE(d.dok, '$.datei.mime' RETURNING VARCHAR2(200))               AS mime_type,
                          JSON_VALUE(d.dok, '$.datei.bytes' RETURNING NUMBER)                     AS groesse_bytes,
                          JSON_VALUE(d.dok, '$.technik.breite' RETURNING NUMBER)                  AS breite,
                          JSON_VALUE(d.dok, '$.technik.hoehe' RETURNING NUMBER)                   AS hoehe,
                          JSON_VALUE(d.dok, '$.technik.dauer' RETURNING NUMBER)                   AS dauer
                     FROM inventar8_doc d~');
  inventar8.probe('SICHT', 'Feld fuer Feld gegen KA_MEDIUM_UEBERSICHT', 'n NUMBER; a NUMBER;',
                  q'~SELECT COUNT(*),
                            COUNT(CASE WHEN DECODE(s.kennung, u.kennung, 1, 0) = 0 OR DECODE(s.art, u.art, 1, 0) = 0
                                         OR DECODE(s.sammlung, u.sammlung, 1, 0) = 0 OR DECODE(s.ort, u.ort, 1, 0) = 0
                                         OR DECODE(s.aufgenommen_am, u.aufgenommen_am, 1, 0) = 0
                                         OR DECODE(s.format, u.format, 1, 0) = 0 OR DECODE(s.mime_type, u.mime_type, 1, 0) = 0
                                         OR DECODE(s.groesse_bytes, u.groesse_bytes, 1, 0) = 0
                                         OR DECODE(s.breite, u.breite, 1, 0) = 0 OR DECODE(s.hoehe, u.hoehe, 1, 0) = 0
                                         OR DECODE(s.dauer, u.dauer, 1, 0) = 0 THEN 1 END)
                       INTO n, a
                       FROM ka_medium_uebersicht u LEFT JOIN inventar8_sicht s ON s.medium_id = u.medium_id;
                     info := n || ' Medien, ' || a || ' mit Abweichung';~');
  inventar8.zugriff('SICHT', 'nutzt die Sicht den Index auf breite?',
                    'SELECT /*+ INDEX(s.d inventar8_breite_ix) */ COUNT(*) FROM inventar8_sicht s WHERE s.breite > 1000');
  inventar8.zugriff('SICHT', 'nutzt die Sicht den Index auf kennung?',
                    q'~SELECT medium_id FROM inventar8_sicht s WHERE s.kennung = 'B01'~');
  inventar8.summe('D4');
END;
/

-- ===========================================================================
-- Teil E: dieselbe Frage klassisch und modern
-- ===========================================================================

PROMPT
PROMPT === E1 Vier Fragen (das Ergebnis muss je Paar gleich sein) ===
BEGIN
  inventar8.kopf;
  inventar8.zeit('KLASSISCH', '1 Bilder breiter als 1000 Pixel', 'SELECT COUNT(*) FROM ka_bild b WHERE b.bild.width > 1000');
  inventar8.zeit('MODERN',    '1 Bilder breiter als 1000 Pixel',
                 q'~SELECT COUNT(*) FROM inventar8_doc d WHERE JSON_VALUE(d.dok, '$.technik.breite' RETURNING NUMBER) > 1000
                       AND JSON_VALUE(d.dok, '$.art') = 'BILD'~');
  inventar8.zeit('KLASSISCH', '2 Schlagwort Nordsee',
                 q'~SELECT COUNT(*) FROM ka_medium WHERE ',' || REPLACE(schlagworte, ', ', ',') || ',' LIKE '%,Nordsee,%'~');
  inventar8.zeit('MODERN',    '2 Schlagwort Nordsee',
                 q'~SELECT COUNT(*) FROM inventar8_doc d WHERE JSON_EXISTS(d.dok, '$.schlagworte[*]?(@.string() == "Nordsee")')~');
  inventar8.zeit('KLASSISCH', '3 EXIF Make = Kuestenarchiv',
                 q'~SELECT COUNT(*) FROM ka_metadaten m
                     WHERE XMLEXISTS('declare default element namespace "http://xmlns.oracle.com/ord/meta/exif";
                                      /exifMetadata/TiffIfd[Make="Kuestenarchiv"]' PASSING m.exif)~');
  inventar8.zeit('MODERN',    '3 EXIF Make = Kuestenarchiv',
                 q'~SELECT COUNT(*) FROM inventar8_doc d
                     WHERE JSON_EXISTS(d.dok, '$.metadaten.exif.TiffIfd?(@.Make == "Kuestenarchiv")')~');
  inventar8.zeit('KLASSISCH', '4 Byte aller Filme',
                 'SELECT SUM(DBMS_LOB.GETLENGTH(v.video.source.localData)) FROM ka_video v');
  inventar8.zeit('MODERN',    '4 Byte aller Filme',
                 q'~SELECT SUM(JSON_VALUE(d.dok, '$.datei.bytes' RETURNING NUMBER)) FROM inventar8_doc d
                     WHERE JSON_VALUE(d.dok, '$.art') = 'VIDEO'~');
  inventar8.summe('E1');
END;
/

-- ===========================================================================
-- Teil F: Platz, Abhaengigkeiten aus der Sicht von ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === F1 Platz je Tabelle und Textindex: Tabelle, LOBs, Indizes (MB belegte Segmente) ===
COLUMN tabelle  FORMAT A30
COLUMN tabelle_mb FORMAT 99990.00
COLUMN lob_mb     FORMAT 99990.00
COLUMN index_mb   FORMAT 99990.00
COLUMN gesamt_mb  FORMAT 99990.00
WITH stamm AS (
  -- geschachtelte Tabellen (objektrelationales XML) zaehlen zu ihrer Wurzel,
  -- die Tabellen von Oracle Text (DR$name$I ...) zu ihrem Index
  SELECT t.table_name,
         REGEXP_REPLACE(t.table_name, '^DR[$#](.+)[$].*$', 'Index \1') AS wurzel
    FROM user_all_tables t
   WHERE t.nested = 'NO'
  UNION ALL
  SELECT n.table_name, CONNECT_BY_ROOT n.parent_table_name
    FROM user_nested_tables n
   START WITH n.parent_table_name NOT IN (SELECT table_name FROM user_nested_tables)
  CONNECT BY PRIOR n.table_name = n.parent_table_name
),
teile AS (
  SELECT s.wurzel, 'TABELLE' AS teil, s.table_name AS segment FROM stamm s
  UNION ALL
  SELECT s.wurzel, 'LOB', l.segment_name FROM stamm s JOIN user_lobs l ON l.table_name = s.table_name
  UNION ALL
  SELECT s.wurzel, 'INDEX', i.index_name FROM stamm s JOIN user_indexes i ON i.table_name = s.table_name
)
SELECT t.wurzel AS tabelle,
       SUM(CASE WHEN t.teil = 'TABELLE' THEN g.bytes ELSE 0 END) / 1048576 AS tabelle_mb,
       SUM(CASE WHEN t.teil = 'LOB'     THEN g.bytes ELSE 0 END) / 1048576 AS lob_mb,
       SUM(CASE WHEN t.teil = 'INDEX'   THEN g.bytes ELSE 0 END) / 1048576 AS index_mb,
       SUM(g.bytes) / 1048576                                              AS gesamt_mb
  FROM teile t
  JOIN user_segments g ON g.segment_name = t.segment
 WHERE t.wurzel LIKE 'KA\_%' ESCAPE '\' OR t.wurzel LIKE 'INVENTAR8%' OR t.wurzel LIKE 'Index %'
 GROUP BY t.wurzel
 ORDER BY gesamt_mb DESC, 1;

PROMPT
PROMPT === F2 Wirklich benutzte Bytes je LOB (DBMS_SPACE) ===
BEGIN
  inventar8.kopf;
  FOR l IN (SELECT segment_name, table_name FROM user_lobs
             WHERE segment_name IN ('KA_ROH_INHALT_LOB', 'KA_BILD_BILD_LOB', 'INVENTAR8_INHALT_LOB')
             ORDER BY 1) LOOP
    inventar8.probe('PLATZ', l.table_name || ' ' || l.segment_name,
                    'a NUMBER; b NUMBER; c NUMBER; d NUMBER; e NUMBER; f NUMBER; g NUMBER; h NUMBER;',
                    'DBMS_SPACE.SPACE_USAGE(segment_owner => USER, segment_name => ''' || l.segment_name || ''', ' ||
                    'segment_type => ''LOB'', segment_size_blocks => a, segment_size_bytes => b, used_blocks => c, ' ||
                    'used_bytes => d, expired_blocks => e, expired_bytes => f, unexpired_blocks => g, unexpired_bytes => h); ' ||
                    'info := ''Segment '' || b || '', benutzt '' || d || '', abgelaufen '' || f || '', noch gehalten '' || h;');
  END LOOP;
  inventar8.summe('F2');
END;
/

PROMPT
PROMPT === F3 Was ORD_DEMO selbst von den Abhaengigkeiten sieht ===
BEGIN
  inventar8.kopf;
  inventar8.probe('SICHTBAR', 'USER_DEPENDENCIES: eigene Objekte mit Bezug zu ORDSYS', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), SUBSTR(LISTAGG(name || ' ' || art, ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY name), 1, 1500)
                       INTO n, t
                       FROM (SELECT DISTINCT name, type AS art FROM user_dependencies WHERE referenced_owner = 'ORDSYS');
                     info := n || ': ' || t;~');
  inventar8.probe('SICHTBAR', 'ALL_DEPENDENCIES: Objekte von ORDX', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), SUBSTR(LISTAGG(name || ' ' || art, ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY name), 1, 1500)
                       INTO n, t
                       FROM (SELECT DISTINCT name, type AS art FROM all_dependencies
                              WHERE owner = 'ORDX' AND type LIKE 'PACKAGE%');
                     info := n || ': ' || t;~');
  inventar8.probe('SICHTBAR', 'ALL_DEPENDENCIES: davon mit Bezug zu ORDSYS', 'n NUMBER;',
                  q'~SELECT COUNT(DISTINCT name) INTO n FROM all_dependencies
                      WHERE owner = 'ORDX' AND referenced_owner = 'ORDSYS';
                     info := n || ' Pakete';~');
  inventar8.probe('SICHTBAR', 'USER_XML_TAB_COLS: Spalten an Oracles Schemata', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), LISTAGG(table_name || '.' || column_name, ', ') WITHIN GROUP (ORDER BY table_name, column_name)
                       INTO n, t FROM user_xml_tab_cols WHERE schema_owner = 'ORDSYS';
                     info := n || ': ' || t;~');
  inventar8.summe('F3');
END;
/

-- ===========================================================================
-- Aufraeumen
-- ===========================================================================

PROMPT
PROMPT === Aufraeumen ORD_DEMO ===
ROLLBACK;
DECLARE
  PROCEDURE weg(p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Aufraeumen: ' || p_sql || ' - ' || SQLERRM);
  END weg;
BEGIN
  weg('DELETE FROM plan_table WHERE statement_id = ''I8''');
  COMMIT;
  FOR o IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'INVENTAR8%' AND ityp_name IS NOT NULL) LOOP
    weg('DROP INDEX ' || o.index_name || ' FORCE');
  END LOOP;
  FOR o IN (SELECT view_name FROM user_views WHERE view_name LIKE 'INVENTAR8%') LOOP
    weg('DROP VIEW ' || o.view_name);
  END LOOP;
  FOR o IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'INVENTAR8%') LOOP
    weg('DROP TABLE ' || o.table_name || ' PURGE');
  END LOOP;
  FOR o IN (SELECT object_name FROM user_objects WHERE object_name LIKE 'INVENTAR8%' AND object_type = 'FUNCTION') LOOP
    weg('DROP FUNCTION ' || o.object_name);
  END LOOP;
END;
/
DROP PACKAGE inventar8;
SELECT COUNT(*) AS objekt_reste
  FROM user_objects
 WHERE object_name LIKE 'INVENTAR8%' OR object_name LIKE 'DR$INVENTAR8%';
DECLARE
  l_nachher VARCHAR2(400);
BEGIN
  SELECT (SELECT COUNT(*) FROM ka_medium) || ' Medien, ' || (SELECT COUNT(*) FROM ka_roh) || ' in KA_ROH, ' ||
         (SELECT COUNT(*) FROM ka_metadaten) || ' Metadaten, ' ||
         (SELECT COUNT(*) FROM ka_ableitung) || ' Ableitungen, zuletzt ' ||
         (SELECT TO_CHAR(MAX(GREATEST(angelegt_am, NVL(geaendert_am, angelegt_am))), 'YYYY-MM-DD HH24:MI:SS')
            FROM ka_medium)
    INTO l_nachher
    FROM dual;
  DBMS_OUTPUT.PUT_LINE('Archiv nachher: ' || l_nachher ||
                       CASE WHEN l_nachher = :vorher THEN ' - wie vorher' ELSE ' - GEAENDERT, vorher: ' || :vorher END);
END;
/

PROMPT
PROMPT === Inventar Stufe 8 fertig ===
PROMPT Protokoll: doc/pruefung/stufe8_inventar.txt
SPOOL OFF
SET FEEDBACK ON
WHENEVER OSERROR CONTINUE
