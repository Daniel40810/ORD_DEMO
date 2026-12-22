-- ===========================================================================
-- ORD_DEMO - Stufe 7c Teil 2 einspielen: Volltext im Kuestenarchiv
--
-- Bringt ORD_DEMO auf 7c (von 7b oder gleich von 7a); ORDX bleibt 0.7.1. Neu:
--   31d  KA_TEXT (Text und Sprache je Dokument), KA_SUCHTEXT (Anker fuer den
--        Index der Angaben); KA_LADEPROTOKOLL mit dem Schritt TEXT
--   32   Trigger, die den Index der Angaben nachhalten (KA_MEDIUM,
--        KA_METADATEN, KA_ORT)
--   33   Sicht KA_TEXTSTAND
--   33e  KA_VOLLTEXT (Text, Sprache, nachholen), Prozedur KA_SUCHTEXT_DOK
--   33f  KA_SUCHE (Suche in Text und Angaben, mit Umkreis und Ausschnitt)
--   34   KA_LADEN 7c (Schritt TEXT nach METADATEN)
-- ORD_DEMO bekommt die Rolle CTXAPP. Dazu laufen die Skripte der Stufe 7b mit
-- (31c, 33a, 33c, 33d; was da ist, bleibt).
--
-- Das geladene Kuestenarchiv bleibt. Die beiden Text-Indizes und die Texte
-- holt danach @install/volltext.sql als ORD_DEMO nach. Das Skript laesst sich
-- wiederholen.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe7c_aktualisieren.sql
-- Vorher die Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen): wer die
-- Pakete gerade benutzt, bekommt beim naechsten Aufruf einmalig ORA-04068.
--
-- Protokoll: doc/pruefung/stufe7c_aktualisieren.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe7c_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 7c Teil 2 einspielen (Volltext im Archiv: KA_VOLLTEXT, KA_SUCHE)
PROMPT ===============================================================================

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
  -- dynamisch: ohne die Pakete bliebe der Block sonst nicht uebersetzbar
  EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :t := ordx.ordx_info.teilstufe;'
                    || ' :l := ord_demo.ka_laden.stand; END;'
    USING OUT l_version, OUT l_teil, OUT l_laden;
  DBMS_OUTPUT.PUT_LINE('  ORDX ' || l_version || ' (Teilstufe ' || l_teil || '), KA_LADEN Stand ' || l_laden);
  IF l_version NOT LIKE '0.7.%' OR l_teil < '7c' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet ORDX 0.7.x ab 0.7.1 (Teilstufe 7c) - erst @install/stufe7c_ordx.sql.');
  END IF;
  IF l_laden NOT IN ('6b', '7b', '7c') THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet KA_LADEN 6b, 7b oder 7c - erst @install/stufe6b_aktualisieren.sql.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM dba_roles WHERE role = 'CTXAPP';
  IF l_anzahl = 0 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Rolle CTXAPP fehlt - ist Oracle Text installiert?');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM dba_xml_schemas WHERE schema_url = 'http://xmlns.ordx.local/medium-1.xsd';
  IF l_anzahl = 0 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Schema urn:ordx:medium:1 fehlt - erst @install/stufe7a_aktualisieren.sql.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl
    FROM dba_xml_schemas
   WHERE schema_url IN ('http://xmlns.oracle.com/ord/meta/ordimage', 'http://xmlns.oracle.com/ord/meta/exif',
                        'http://xmlns.oracle.com/ord/meta/iptc', 'http://xmlns.oracle.com/ord/meta/xmp');
  IF l_anzahl < 4 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Oracles Schemata ord/meta/... fehlen (' || l_anzahl || ' von 4) - '
                                    || 'KA_METADATEN braucht sie (Oracle Multimedia in XML DB).');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM v$session WHERE username = 'ORD_DEMO';
  IF l_anzahl > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  ACHTUNG: ' || l_anzahl || ' offene Sitzung(en) von ORD_DEMO - sie bekommen beim'
                         || ' naechsten Aufruf einmalig ORA-04068.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  keine offene Sitzung von ORD_DEMO');
  END IF;
END;
/

SELECT COUNT(*) AS medien_vorher FROM ord_demo.ka_medium;

PROMPT
PROMPT === Rolle CTXAPP fuer ORD_DEMO ===
GRANT CTXAPP TO ord_demo;

@install/30_ord_demo/31c_ka_metadaten.sql
@install/30_ord_demo/31d_ka_text.sql
@install/30_ord_demo/32_trigger.sql
@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/33a_ka_ableiten.sql
@install/30_ord_demo/33c_ka_raum.sql
@install/30_ord_demo/33d_ka_meta.sql
@install/30_ord_demo/33e_ka_volltext.sql
@install/30_ord_demo/33f_ka_suche.sql
@install/30_ord_demo/34_ka_laden.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Neu uebersetzen und pruefen ===
DECLARE
  l_ungueltig PLS_INTEGER;
  l_laden     VARCHAR2(10);
  l_ableit    VARCHAR2(10);
  l_meta      VARCHAR2(10);
  l_raum      VARCHAR2(10);
  l_volltext  VARCHAR2(10);
  l_suche     VARCHAR2(10);
  l_trigger   PLS_INTEGER;
  l_ctx       PLS_INTEGER;
  l_tabellen  PLS_INTEGER;
  l_spatial   PLS_INTEGER;
BEGIN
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
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; :a := ord_demo.ka_ableiten.stand;'
                    || ' :m := ord_demo.ka_meta.stand; :r := ord_demo.ka_raum.stand;'
                    || ' :v := ord_demo.ka_volltext.stand; :s := ord_demo.ka_suche.stand; END;'
    USING OUT l_laden, OUT l_ableit, OUT l_meta, OUT l_raum, OUT l_volltext, OUT l_suche;
  SELECT COUNT(*) INTO l_tabellen
    FROM dba_tables
   WHERE owner = 'ORD_DEMO'
     AND table_name IN ('KA_METADATEN', 'KA_POSITION', 'KA_SPUR', 'KA_SPURPUNKT', 'KA_TEXT', 'KA_SUCHTEXT');
  SELECT COUNT(*) INTO l_trigger
    FROM dba_triggers
   WHERE owner = 'ORD_DEMO' AND status = 'ENABLED'
     AND trigger_name IN ('KA_MEDIUM_SUCHE', 'KA_METADATEN_SUCHE', 'KA_ORT_SUCHE');
  SELECT COUNT(*) INTO l_spatial
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO'
     AND index_name IN ('KA_ORT_SX', 'KA_POSITION_SX', 'KA_SPUR_SX', 'KA_SPURPUNKT_SX')
     AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
  SELECT COUNT(*) INTO l_ctx
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO' AND index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX')
     AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN ' || l_laden || ', KA_VOLLTEXT ' || l_volltext || ', KA_SUCHE ' || l_suche ||
                       ', KA_META ' || l_meta || ', KA_RAUM ' || l_raum || ', KA_ABLEITEN ' || l_ableit || '; ' ||
                       l_tabellen || ' von 6 Tabellen der Stufe 7, ' || l_trigger || ' von 3 Triggern, ' ||
                       l_spatial || ' von 4 Spatial-Indizes, ' || l_ctx || ' von 2 Text-Indizes');
  IF NVL(l_laden, '-') <> '7c' OR NVL(l_volltext, '-') <> '7c' OR NVL(l_suche, '-') <> '7c'
     OR NVL(l_ableit, '-') <> '7b' OR NVL(l_meta, '-') <> '7b' OR NVL(l_raum, '-') <> '7b'
     OR l_tabellen <> 6 OR l_trigger <> 3 THEN
    RAISE_APPLICATION_ERROR(-20196, 'Erwartet KA_LADEN, KA_VOLLTEXT, KA_SUCHE mit Stand 7c, KA_ABLEITEN, KA_META,'
                                    || ' KA_RAUM mit Stand 7b, sechs Tabellen und drei Trigger.');
  END IF;
  IF l_spatial < 4 THEN
    DBMS_OUTPUT.PUT_LINE('  Spatial-Indizes fehlen noch - @install/metadaten.sql (als ORD_DEMO) legt sie an.');
  END IF;
  IF l_ctx < 2 THEN
    DBMS_OUTPUT.PUT_LINE('  Text-Indizes fehlen noch - @install/volltext.sql (als ORD_DEMO) legt sie an.');
  END IF;
END;
/

SELECT COUNT(*) AS medien_nachher FROM ord_demo.ka_medium;

PROMPT
PROMPT Stufe 7c Teil 2 eingespielt: KA_TEXT, KA_SUCHTEXT, KA_VOLLTEXT, KA_SUCHE, KA_LADEN 7c.
PROMPT Das Archiv ist unveraendert. Naechste Schritte als ORD_DEMO:
PROMPT   @install/volltext.sql    Text-Indizes anlegen, Texte und Sprachen nachholen
PROMPT   @install/selbsttest.sql  (Teil 104 erweitert)
PROMPT Kommt das Archiv von 7a: vorher @install/metadaten.sql

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
