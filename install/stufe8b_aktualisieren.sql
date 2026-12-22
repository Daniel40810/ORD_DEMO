-- ===========================================================================
-- ORD_DEMO - Stufe 8b einspielen: klassisch und modern vergleichen
--
-- Bringt eine Installation mit Stand 8a auf 8b. Neu:
--   20   ORDX_INFO.objekte und kanten: was in ORDX woran haengt, fuer den
--        Trockenlauf (ORDX bleibt 0.7.2, Teilstufe 8b; die Java-Engine bleibt)
--   33h  Sicht KA_MODERN_UEBERSICHT, Paket KA_VERGLEICH (zehn Fragen, Platz,
--        Trockenlauf), Sichten KA_PLATZVERGLEICH und KA_TROCKENLAUF
--
-- Das Kuestenarchiv bleibt, wie es ist. Die Indizes auf KA_MODERN legt danach
-- @install/vergleich.sql als ORD_DEMO an. Das Skript laesst sich wiederholen.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe8b_aktualisieren.sql
-- Vorher die Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen): wer die
-- Pakete gerade benutzt, bekommt beim naechsten Aufruf einmalig ORA-04068.
--
-- Protokoll: doc/pruefung/stufe8b_aktualisieren.txt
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
SPOOL doc/pruefung/stufe8b_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 8b einspielen (KA_VERGLEICH, KA_MODERN_UEBERSICHT, KA_TROCKENLAUF)
PROMPT ===================================================================================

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
  l_migr    VARCHAR2(10);
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als SYS AS SYSDBA aufrufen.');
  END IF;
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte direkt in der PDB aufrufen (sqlplus sys@pdborcl as sysdba).');
  END IF;
  SELECT COUNT(*) INTO l_anzahl
    FROM dba_objects
   WHERE (owner, object_name) IN (('ORDX', 'ORDX_MODERN'), ('ORD_DEMO', 'KA_MIGRATION'))
     AND object_type = 'PACKAGE';
  IF l_anzahl < 2 THEN
    RAISE_APPLICATION_ERROR(-20190, 'ORDX_MODERN oder KA_MIGRATION fehlt - erst @install/stufe8a_aktualisieren.sql.');
  END IF;
  -- dynamisch: ohne die Pakete bliebe der Block sonst nicht uebersetzbar
  EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :t := ordx.ordx_info.teilstufe;'
                    || ' :m := ord_demo.ka_migration.stand; END;'
    USING OUT l_version, OUT l_teil, OUT l_migr;
  DBMS_OUTPUT.PUT_LINE('  ORDX ' || l_version || ' (Teilstufe ' || l_teil || '), KA_MIGRATION Stand ' || l_migr);
  IF l_version <> '0.7.2' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet ORDX 0.7.2 - erst @install/stufe8a_aktualisieren.sql.');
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

@install/20_ordx/20_ordx_info.sql
@install/30_ord_demo/33h_ka_vergleich.sql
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

PROMPT
PROMPT === Nachher ===
DECLARE
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_engine  VARCHAR2(200);
  l_stand   VARCHAR2(10);
  l_faellt  PLS_INTEGER;
  l_alle    PLS_INTEGER;
  l_offen   PLS_INTEGER;
BEGIN
  l_version := ordx.ordx_info.version;
  l_teil    := ordx.ordx_info.teilstufe;
  l_engine  := ordx.ordx_info.engine_version;
  EXECUTE IMMEDIATE 'BEGIN :s := ord_demo.ka_vergleich.stand; END;' USING OUT l_stand;
  DBMS_OUTPUT.PUT_LINE('  ORDX jetzt: ' || l_version || ' (Teilstufe ' || l_teil || ', Java ' || NVL(l_engine, '-')
                       || '), KA_VERGLEICH Stand ' || l_stand);
  IF l_version <> '0.7.2' OR l_teil <> '8b' OR NVL(l_engine, '-') <> l_version OR NVL(l_stand, '-') <> '8b' THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet ORDX 0.7.2, Teilstufe 8b, Java = PL/SQL und KA_VERGLEICH 8b.');
  END IF;
  EXECUTE IMMEDIATE 'SELECT COUNT(*), COUNT(CASE WHEN wirkung <> ''BLEIBT'' THEN 1 END),'
                    || ' COUNT(CASE WHEN ersatz_durch = ''nicht eingeordnet'' THEN 1 END) FROM ord_demo.ka_trockenlauf'
    INTO l_alle, l_faellt, l_offen;
  DBMS_OUTPUT.PUT_LINE('  Trockenlauf: ' || l_faellt || ' von ' || l_alle || ' Objekten haengen an Oracle Multimedia, '
                       || l_offen || ' davon ohne Eintrag zum Ersatz');
END;
/

PROMPT
PROMPT Stufe 8b eingespielt: KA_MODERN_UEBERSICHT, KA_VERGLEICH, KA_PLATZVERGLEICH, KA_TROCKENLAUF.
PROMPT Naechste Schritte als ORD_DEMO:
PROMPT   @install/vergleich.sql   Indizes auf KA_MODERN anlegen, Vergleich zeigen
PROMPT   @install/selbsttest.sql  (Teil 106 neu)

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
