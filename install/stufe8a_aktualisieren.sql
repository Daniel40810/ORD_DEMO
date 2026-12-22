-- ===========================================================================
-- ORD_DEMO - Stufe 8a einspielen: das Archiv ohne Oracle Multimedia
--
-- Bringt eine Installation mit Stand 7a, 7b oder 7c auf 8a. Neu:
--   ORDX 0.7.2
--     26a  ORDX_MODERN: Analyse, Metadaten, Merkmale, Aehnlichkeit, Text und
--          Bildbefehle fuer BLOBs, Ergebnisse vom Typ JSON, ohne ORDSYS
--     20   ORDX_INFO nennt ORDSYS nur noch in dynamischem SQL
--     21   die Java-Engine mit neuer Nummer, sonst unveraendert
--   ORD_DEMO
--     31e  KA_MODERN, KA_MODERN_BILD; KA_LADEPROTOKOLL mit dem Schritt MODERN
--     33   Sichten KA_MODERNQUELLE und KA_MODERNSTAND
--     33g  KA_MIGRATION (ueberfuehren, nachholen)
--     34   KA_LADEN 8a (Schritt MODERN am Ende eines Laufs)
-- Dazu laufen die Skripte von 7b und 7c mit (22, 26, 31c, 31d, 32, 33a, 33c bis
-- 33f; was da ist, bleibt).
--
-- Das geladene Kuestenarchiv bleibt, wie es ist. KA_MODERN fuellt danach
-- @install/migration.sql als ORD_DEMO. Das Skript laesst sich wiederholen.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe8a_aktualisieren.sql
-- Vorher alle Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen, SQL
-- Developer abmelden): Wer waehrend des Austauschs die Engine benutzt, wartet
-- auf Sperren oder bekommt beim naechsten Aufruf einmalig ORA-29549 (Java-
-- Zustand verworfen) bzw. ORA-04068 und muss den Aufruf wiederholen.
--
-- Protokoll: doc/pruefung/stufe8a_aktualisieren.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
-- Java-Quellen enthalten '&'
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe8a_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 8a einspielen (ORDX 0.7.2 mit ORDX_MODERN, KA_MODERN, KA_MIGRATION)
PROMPT ====================================================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_anzahl  PLS_INTEGER;
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_laden   VARCHAR2(10);
  l_kompat  VARCHAR2(30);
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als SYS AS SYSDBA aufrufen.');
  END IF;
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte direkt in der PDB aufrufen (sqlplus sys@pdborcl as sysdba).');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM dba_users WHERE username IN ('ORDX', 'ORD_DEMO');
  IF l_anzahl < 2 THEN
    RAISE_APPLICATION_ERROR(-20190, 'ORDX oder ORD_DEMO fehlt - bitte install.sql ausfuehren.');
  END IF;
  -- dynamisch: ohne die Pakete bliebe der Block sonst nicht uebersetzbar. Nur die
  -- PL/SQL-Seite: ein Aufruf der Java-Engine wuerde die alten Klassen in diese
  -- Sitzung laden, und nach dem Austausch verwirft Oracle deren Java-Zustand
  -- beim naechsten Aufruf einmal (ORA-29549).
  EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :t := ordx.ordx_info.teilstufe;'
                    || ' :l := ord_demo.ka_laden.stand; END;'
    USING OUT l_version, OUT l_teil, OUT l_laden;
  DBMS_OUTPUT.PUT_LINE('  ORDX ' || l_version || ' (Teilstufe ' || l_teil || '), KA_LADEN Stand ' || l_laden);
  IF l_version NOT LIKE '0.7.%' OR l_laden NOT IN ('6b', '7b', '7c', '8a') THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet ORDX 0.7.x und KA_LADEN ab 6b - ein aelterer Stand braucht '
                                    || '@install/install.sql und @install/laden.sql.');
  END IF;
  -- der Typ JSON braucht compatible 20.1 oder hoeher
  SELECT value INTO l_kompat FROM v$parameter WHERE name = 'compatible';
  DBMS_OUTPUT.PUT_LINE('  compatible ' || l_kompat);
  IF TO_NUMBER(REGEXP_SUBSTR(l_kompat, '^[0-9]+')) < 20 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Der Typ JSON braucht compatible ab 20.1, eingestellt ist ' || l_kompat || '.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM dba_roles WHERE role = 'CTXAPP';
  IF l_anzahl = 0 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Rolle CTXAPP fehlt - ist Oracle Text installiert?');
  END IF;
  SELECT COUNT(*) INTO l_anzahl
    FROM dba_xml_schemas
   WHERE schema_url IN ('http://xmlns.ordx.local/medium-1.xsd',
                        'http://xmlns.oracle.com/ord/meta/ordimage', 'http://xmlns.oracle.com/ord/meta/exif',
                        'http://xmlns.oracle.com/ord/meta/iptc', 'http://xmlns.oracle.com/ord/meta/xmp');
  IF l_anzahl < 5 THEN
    RAISE_APPLICATION_ERROR(-20190, 'XML-Schemata fehlen (' || l_anzahl || ' von 5: urn:ordx:medium:1 und Oracles '
                                    || 'ord/meta/...) - KA_METADATEN braucht sie.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM v$session WHERE username = 'ORD_DEMO';
  IF l_anzahl > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  ACHTUNG: ' || l_anzahl || ' offene Sitzung(en) von ORD_DEMO - sie bekommen beim'
                         || ' naechsten Aufruf der Engine einmalig ORA-29549 oder ORA-04068.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  keine offene Sitzung von ORD_DEMO');
  END IF;
END;
/

SELECT COUNT(*) AS medien_vorher FROM ord_demo.ka_medium;

@install/20_ordx/20_ordx_info.sql

-- 21 bricht am Ende ab, wenn eine Java-Klasse ungueltig ist. Beim Ersetzen
-- (statt Neuanlegen) kann eine Klasse kurz ungueltig bleiben, deren Abhaengige
-- erst spaeter ersetzt werden; der Block danach loest sie nach und prueft streng.
WHENEVER SQLERROR CONTINUE
@install/20_ordx/21_ordx_java.sql
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

@install/20_ordx/22_ordx_engine.sql
@install/20_ordx/26_ordx_format.sql
@install/20_ordx/26a_ordx_modern.sql
@install/20_ordx/29_ordx_rechte.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Java-Klassen nachloesen ===
DECLARE
  l_quellen   PLS_INTEGER;
  l_ungueltig PLS_INTEGER;
BEGIN
  FOR runde IN 1 .. 3 LOOP
    FOR k IN (SELECT object_name, object_type
                FROM dba_objects
               WHERE owner = 'ORDX'
                 AND object_type IN ('JAVA SOURCE', 'JAVA CLASS')
                 AND status <> 'VALID') LOOP
      BEGIN
        IF k.object_type = 'JAVA SOURCE' THEN
          EXECUTE IMMEDIATE 'ALTER JAVA SOURCE ordx."' || k.object_name || '" COMPILE';
        ELSE
          EXECUTE IMMEDIATE 'ALTER JAVA CLASS ordx."' || k.object_name || '" RESOLVE';
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          NULL; -- die strenge Pruefung unten nennt, was bleibt
      END;
    END LOOP;
  END LOOP;
  SELECT COUNT(CASE WHEN object_type = 'JAVA SOURCE' THEN 1 END),
         COUNT(CASE WHEN status <> 'VALID' THEN 1 END)
    INTO l_quellen, l_ungueltig
    FROM dba_objects
   WHERE owner = 'ORDX'
     AND object_type IN ('JAVA SOURCE', 'JAVA CLASS');
  IF l_ungueltig > 0 THEN
    FOR f IN (SELECT dbms_java.longname(name) AS name, line, text
                FROM dba_errors
               WHERE owner = 'ORDX' AND type LIKE 'JAVA%'
               ORDER BY name, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.name || ':' || f.line || ' ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20193, l_ungueltig || ' ungueltige Java-Objekte in ORDX.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ' || l_quellen || ' Java-Quellen, alle Klassen gueltig (erwartet 119).');
END;
/

PROMPT
PROMPT === Rolle CTXAPP fuer ORD_DEMO (seit 7c) ===
GRANT CTXAPP TO ord_demo;

@install/30_ord_demo/31c_ka_metadaten.sql
@install/30_ord_demo/31d_ka_text.sql
@install/30_ord_demo/31e_ka_modern.sql
@install/30_ord_demo/32_trigger.sql
@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/33a_ka_ableiten.sql
@install/30_ord_demo/33c_ka_raum.sql
@install/30_ord_demo/33d_ka_meta.sql
@install/30_ord_demo/33e_ka_volltext.sql
@install/30_ord_demo/33f_ka_suche.sql
@install/30_ord_demo/33g_ka_migration.sql
@install/30_ord_demo/34_ka_laden.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Neu uebersetzen und pruefen ===
DECLARE
  l_ungueltig PLS_INTEGER;
BEGIN
  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORDX', compile_all => FALSE);
  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORD_DEMO', compile_all => FALSE);
  SELECT COUNT(*) INTO l_ungueltig
    FROM dba_objects
   WHERE owner IN ('ORDX', 'ORD_DEMO')
     AND status <> 'VALID';
  IF l_ungueltig > 0 THEN
    FOR o IN (SELECT owner, object_type, object_name
                FROM dba_objects
               WHERE owner IN ('ORDX', 'ORD_DEMO')
                 AND status <> 'VALID'
               ORDER BY owner, object_type, object_name) LOOP
      DBMS_OUTPUT.PUT_LINE('  ungueltig: ' || o.owner || '.' || o.object_name || ' (' || o.object_type || ')');
    END LOOP;
    FOR f IN (SELECT owner, name, type, line, position, text
                FROM dba_errors
               WHERE owner IN ('ORDX', 'ORD_DEMO') AND attribute = 'ERROR' AND type NOT LIKE 'JAVA%'
               ORDER BY owner, name, type, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.owner || '.' || f.name || ' ' || f.type || ' ' || f.line || '/' ||
                           f.position || ': ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20194, l_ungueltig || ' ungueltige Objekte in ORDX/ORD_DEMO.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORDX und ORD_DEMO: alle Objekte gueltig.');
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Weg zu Oracle Multimedia: ORDX_MODERN, ORDX_INFO, KA_MODERN, KA_MODERN_BILD ===
-- Huelle der Abhaengigkeiten jedes Objekts (mit seinem Rumpf). Erwartet: keines
-- fuehrt zu ORDSYS, ORDPLUGINS, ORDDATA oder SI_INFORMTN_SCHEMA. Objekte von
-- Oracle selbst (SYS, XDB, PUBLIC) werden nicht weiter verfolgt.
DECLARE
  l_schlecht PLS_INTEGER := 0;

  PROCEDURE pruefen(p_owner VARCHAR2, p_name VARCHAR2) IS
    TYPE t_menge IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(400);
    l_gesehen t_menge;
    l_offen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(p_owner || '.' || p_name);
    l_i       PLS_INTEGER := 1;
    l_treffer VARCHAR2(4000);
    l_o       VARCHAR2(130);
    l_n       VARCHAR2(130);
    l_da      PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_da FROM dba_objects WHERE owner = p_owner AND object_name = p_name;
    IF l_da = 0 THEN
      l_schlecht := l_schlecht + 1;
      DBMS_OUTPUT.PUT_LINE('  ' || p_owner || '.' || p_name || ' gibt es nicht');
      RETURN;
    END IF;
    l_gesehen(l_offen(1)) := 1;
    WHILE l_i <= l_offen.COUNT LOOP
      l_o := SUBSTR(l_offen(l_i), 1, INSTR(l_offen(l_i), '.') - 1);
      l_n := SUBSTR(l_offen(l_i), INSTR(l_offen(l_i), '.') + 1);
      FOR d IN (SELECT DISTINCT referenced_owner AS o, referenced_name AS n
                  FROM dba_dependencies
                 WHERE owner = l_o AND name = l_n) LOOP
        IF d.o IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA') THEN
          l_treffer := SUBSTR(l_treffer || ' ' || l_offen(l_i) || ' -> ' || d.o || '.' || d.n || ';', 1, 1000);
        ELSIF d.o IN ('ORDX', 'ORD_DEMO') AND NOT l_gesehen.EXISTS(d.o || '.' || d.n) THEN
          l_gesehen(d.o || '.' || d.n) := 1;
          l_offen.EXTEND;
          l_offen(l_offen.COUNT) := d.o || '.' || d.n;
        END IF;
      END LOOP;
      l_i := l_i + 1;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(p_owner || '.' || p_name, 26) || l_offen.COUNT || ' Objekte in der Huelle, ' ||
                         CASE WHEN l_treffer IS NULL THEN 'kein Weg zu Oracle Multimedia' ELSE 'WEG:' || l_treffer END);
    IF l_treffer IS NOT NULL THEN
      l_schlecht := l_schlecht + 1;
    END IF;
  END pruefen;
BEGIN
  pruefen('ORDX', 'ORDX_MODERN');
  pruefen('ORDX', 'ORDX_INFO');
  pruefen('ORD_DEMO', 'KA_MODERN');
  pruefen('ORD_DEMO', 'KA_MODERN_BILD');
  IF l_schlecht > 0 THEN
    RAISE_APPLICATION_ERROR(-20197, l_schlecht || ' von 4 Objekten haengen an Oracle Multimedia oder fehlen.');
  END IF;
END;
/

PROMPT
PROMPT === Nachher ===
DECLARE
  l_version  VARCHAR2(20);
  l_teil     VARCHAR2(5);
  l_engine   VARCHAR2(200);
  l_laden    VARCHAR2(10);
  l_migr     VARCHAR2(10);
  l_meta     VARCHAR2(10);
  l_volltext VARCHAR2(10);
  l_spatial  PLS_INTEGER;
  l_ctx      PLS_INTEGER;
BEGIN
  l_version := ordx.ordx_info.version;
  l_teil    := ordx.ordx_info.teilstufe;
  -- Zweiter Versuch: hat diese Sitzung die Engine vor dem Austausch schon
  -- benutzt, verwirft Oracle beim ersten Aufruf ihren Java-Zustand (ORA-29549),
  -- und engine_version liefert dann einmal NULL.
  l_engine := ordx.ordx_info.engine_version;
  IF l_engine IS NULL THEN
    DBMS_OUTPUT.PUT_LINE('  Java-Version beim ersten Aufruf leer (Java-Zustand der Sitzung verworfen?)'
                         || ' - zweiter Versuch');
    l_engine := ordx.ordx_info.engine_version;
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORDX jetzt: ' || l_version || ' (Teilstufe ' || l_teil || ', Java '
                       || NVL(l_engine, '-') || '), Methoden von ORDSYS aktiv: ' || ordx.ordx_info.ordsys_methoden_aktiv);
  IF l_version <> '0.7.2' OR l_teil <> '8a' OR NVL(l_engine, '-') <> l_version THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet ORDX 0.7.2, Teilstufe 8a, Java = PL/SQL - bekommen '
                            || l_version || ' / ' || l_teil || ' / ' || NVL(l_engine, '-'));
  END IF;
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; :g := ord_demo.ka_migration.stand;'
                    || ' :m := ord_demo.ka_meta.stand; :v := ord_demo.ka_volltext.stand; END;'
    USING OUT l_laden, OUT l_migr, OUT l_meta, OUT l_volltext;
  SELECT COUNT(*) INTO l_spatial
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO'
     AND index_name IN ('KA_ORT_SX', 'KA_POSITION_SX', 'KA_SPUR_SX', 'KA_SPURPUNKT_SX')
     AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
  SELECT COUNT(*) INTO l_ctx
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO' AND index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX')
     AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN ' || l_laden || ', KA_MIGRATION ' || l_migr || ', KA_META ' || l_meta ||
                       ', KA_VOLLTEXT ' || l_volltext || '; ' || l_spatial || ' von 4 Spatial-Indizes, ' ||
                       l_ctx || ' von 2 Text-Indizes');
  IF NVL(l_laden, '-') <> '8a' OR NVL(l_migr, '-') <> '8a' OR NVL(l_meta, '-') <> '7b'
     OR NVL(l_volltext, '-') <> '7c' THEN
    RAISE_APPLICATION_ERROR(-20196, 'Erwartet KA_LADEN und KA_MIGRATION mit Stand 8a, KA_META 7b, KA_VOLLTEXT 7c.');
  END IF;
  IF l_spatial < 4 THEN
    DBMS_OUTPUT.PUT_LINE('  Spatial-Indizes fehlen noch - vor migration.sql: @install/metadaten.sql (als ORD_DEMO).');
  END IF;
  IF l_ctx < 2 THEN
    DBMS_OUTPUT.PUT_LINE('  Text-Indizes fehlen noch - vor migration.sql: @install/volltext.sql (als ORD_DEMO).');
  END IF;
END;
/

SELECT COUNT(*) AS medien_nachher FROM ord_demo.ka_medium;

PROMPT
PROMPT Stufe 8a eingespielt: ORDX 0.7.2 mit ORDX_MODERN, KA_MODERN, KA_MIGRATION, KA_LADEN 8a.
PROMPT Das klassische Archiv ist unveraendert. Naechste Schritte als ORD_DEMO:
PROMPT   @install/migration.sql   KA_MODERN fuellen (beim ersten Mal alle Medien)
PROMPT   @install/selbsttest.sql  (Teil 105 neu)
PROMPT Der erste Lauf dauert laenger, bis die OJVM den neuen Java-Code uebersetzt hat.

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
