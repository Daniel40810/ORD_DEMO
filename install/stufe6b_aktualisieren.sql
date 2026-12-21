-- ===========================================================================
-- ORD_DEMO - Stufe 6b einspielen (Aehnlichkeit im Archiv), wenn 6a schon da ist
--
-- Bringt eine Datenbank vom Stand 6a (ORDX 0.6.0) auf 6b und fasst dabei nur
-- ORD_DEMO an: Tabelle KA_MERKMAL, Spalte KA_VIDEO.STILLIMAGE, Sicht
-- KA_BILDMERKMALE, Paket KA_AEHNLICH, KA_LADEN mit dem Schritt MERKMALE. ORDX
-- und die Java-Klassen bleiben, wie sie sind - deshalb dauert es nur Sekunden,
-- und die OJVM behaelt den Java-Code, den sie schon uebersetzt hat. Das
-- geladene Archiv, Ableitungen, Laeufe und Protokoll bleiben. Das Skript
-- laesst sich wiederholen.
--
-- Von einem aelteren Stand (4b bis 5c) geht es mit
-- @install/stufe6_aktualisieren.sql direkt nach 6b.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe6b_aktualisieren.sql
-- Danach als ORD_DEMO:
--   @install/merkmale.sql     Merkmale fuer das geladene Archiv nachholen
--   @install/selbsttest.sql   (neu: Teil 101; braucht media/merkmale.json)
--
-- Vorher alle Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen, SQL
-- Developer abmelden).
--
-- Protokoll: doc/pruefung/stufe6b_aktualisieren.txt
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
SPOOL doc/pruefung/stufe6b_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 6b einspielen (Aehnlichkeit im Archiv)
PROMPT ========================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_anzahl  PLS_INTEGER;
  l_version VARCHAR2(20);
  l_stand   VARCHAR2(10);
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als SYS AS SYSDBA aufrufen.');
  END IF;
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte direkt in der PDB aufrufen (sqlplus sys@pdborcl as sysdba).');
  END IF;
  BEGIN
    -- dynamisch: ohne die Pakete bliebe der Block sonst unuebersetzbar
    EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :s := ord_demo.ka_laden.stand; END;'
      USING OUT l_version, OUT l_stand;
  EXCEPTION
    WHEN OTHERS THEN
      RAISE_APPLICATION_ERROR(-20190, 'ORDX oder KA_LADEN fehlt (' || SQLERRM ||
                              ') - bitte install.sql oder stufe6_aktualisieren.sql.');
  END;
  DBMS_OUTPUT.PUT_LINE('  ORDX ' || l_version || ', KA_LADEN Stand ' || l_stand);
  IF l_version NOT LIKE '0.6.%' OR l_stand NOT IN ('5c', '6b') THEN
    RAISE_APPLICATION_ERROR(-20190, 'Dieses Skript braucht ORDX 0.6.x und KA_LADEN ab 5c - bitte ' ||
                            '@install/stufe6_aktualisieren.sql.');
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

@install/30_ord_demo/31b_ka_merkmal.sql
@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/33b_ka_aehnlich.sql
@install/30_ord_demo/34_ka_laden.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Neu uebersetzen und pruefen ===
DECLARE
  l_ungueltig PLS_INTEGER;
  l_laden     VARCHAR2(10);
  l_ableit    VARCHAR2(10);
  l_aehnlich  VARCHAR2(10);
  l_anzahl    PLS_INTEGER;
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
                    || ' :s := ord_demo.ka_aehnlich.stand; END;'
    USING OUT l_laden, OUT l_ableit, OUT l_aehnlich;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ord_demo.ka_merkmal' INTO l_anzahl;
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN Stand ' || l_laden || ', KA_ABLEITEN Stand ' || l_ableit ||
                       ', KA_AEHNLICH Stand ' || l_aehnlich || ', ' || l_anzahl || ' Medien mit Merkmalen');
  IF NVL(l_laden, '-') <> '6b' OR NVL(l_ableit, '-') <> '5c' OR NVL(l_aehnlich, '-') <> '6b' THEN
    RAISE_APPLICATION_ERROR(-20196, 'Erwartet KA_LADEN 6b, KA_ABLEITEN 5c und KA_AEHNLICH 6b.');
  END IF;
END;
/

SELECT COUNT(*) AS medien_nachher FROM ord_demo.ka_medium;

PROMPT
PROMPT Stufe 6b eingespielt: KA_AEHNLICH, KA_BILDMERKMALE und KA_LADEN 6b. Das Archiv ist unveraendert.
PROMPT Naechste Schritte als ORD_DEMO:
PROMPT   @install/merkmale.sql    Merkmale fuer das geladene Archiv nachholen
PROMPT   @install/selbsttest.sql  (Teil 101 neu)

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
