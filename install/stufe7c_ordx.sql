-- ===========================================================================
-- ORD_DEMO - Stufe 7c Teil 1 einspielen: ORDX 0.7.1 mit dem Textauszug
--
-- Bringt ORDX von 0.7.0 auf 0.7.1: ORDX_FORMAT.textauszug liefert den
-- sichtbaren Text eines Dokuments (TXT, CSV, HTML, RTF, XML, GPX, PDF) als
-- CLOB. Alle anderen Ergebnisse bleiben gleich - Ableitungen, Merkmale und
-- Metadaten im Archiv gelten weiter (sie haengen an den ersten beiden Stellen
-- der Version).
--
-- Ersetzt ORDX_INFO (20), die Java-Quellen (21), ORDX_ENGINE (22) und
-- ORDX_FORMAT (26) und uebersetzt danach neu. ORD_DEMO und das geladene
-- Kuestenarchiv bleiben. Das Skript laesst sich wiederholen.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe7c_ordx.sql
-- Vorher in NetBeans MedienGenerator (Run: Manifest 7c, keine Datei aendert
-- sich) und ORDX_Engine (Clean and Build, dann Run: schreibt media/texte.json).
-- Danach als ORD_DEMO:
--   @install/00_pruefung/47_messung_stufe7c.sql   Sprache und Indizes messen, fuer Teil 2
--   @install/selbsttest.sql                       (Teil 104 neu)
--
-- Vorher alle Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen, SQL
-- Developer abmelden): Wer waehrend des Austauschs die Engine benutzt, wartet
-- auf Sperren oder bekommt beim naechsten Aufruf einmalig ORA-29549 (Java-
-- Zustand verworfen) bzw. ORA-04068 und muss den Aufruf wiederholen.
--
-- Protokoll: doc/pruefung/stufe7c_ordx.txt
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
SPOOL doc/pruefung/stufe7c_ordx.txt

PROMPT
PROMPT ORD_DEMO - Stufe 7c Teil 1 einspielen (ORDX 0.7.1, Textauszug)
PROMPT ================================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_anzahl PLS_INTEGER;
  l_wert   VARCHAR2(200);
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
  BEGIN
    -- dynamisch: ohne ORDX_INFO bliebe der Block sonst gar nicht uebersetzbar.
    -- Nur die PL/SQL-Seite: ein Aufruf der Java-Engine wuerde die alten Klassen
    -- in diese Sitzung laden, und nach dem Austausch verwirft Oracle deren
    -- Java-Zustand beim naechsten Aufruf einmal (ORA-29549).
    EXECUTE IMMEDIATE 'SELECT ordx.ordx_info.version || '' (Teilstufe '' || ordx.ordx_info.teilstufe'
                   || ' || '')'' FROM dual'
      INTO l_wert;
    DBMS_OUTPUT.PUT_LINE('  ORDX bisher: ' || l_wert);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('  ORDX bisher: nicht ermittelbar (' || SQLERRM || ')');
  END;
  IF NVL(l_wert, '-') NOT LIKE '0.7.%' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet ORDX 0.7.x - erst @install/stufe7a_aktualisieren.sql und '
                                    || '@install/stufe7b_aktualisieren.sql.');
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

PROMPT
PROMPT === Pakete 22 und 26 (neu in 7c: Textauszug in ORDX_ENGINE und ORDX_FORMAT), 29 Rechte ===
@install/20_ordx/22_ordx_engine.sql
@install/20_ordx/26_ordx_format.sql
@install/20_ordx/29_ordx_rechte.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Java-Klassen nachloesen, PL/SQL neu uebersetzen ===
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
PROMPT === Nachher ===
DECLARE
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_engine  VARCHAR2(200);
  l_laden   VARCHAR2(10);
  l_ableit  VARCHAR2(10);
  l_anzahl  PLS_INTEGER;
BEGIN
  l_version := ordx.ordx_info.version;
  l_teil    := ordx.ordx_info.teilstufe;
  -- Java-Version ueber ORDX_INFO (Definer-Rechte): ORDX_ENGINE und ORDX_FORMAT
  -- laufen mit den Rechten des Aufrufers, und SYS gibt ORDX kein INHERIT
  -- PRIVILEGES (ORA-06598) - das bleibt so. Ein Aufruf der Engine durch den
  -- Eigentuemer ORDX geht. Zweiter Versuch: hat diese Sitzung die Engine vor dem
  -- Austausch schon benutzt (etwa ein frueherer Lauf im selben SQL*Plus),
  -- verwirft Oracle beim ersten Aufruf ihren Java-Zustand (ORA-29549), und
  -- engine_version liefert dann einmal NULL.
  l_engine := ordx.ordx_info.engine_version;
  IF l_engine IS NULL THEN
    DBMS_OUTPUT.PUT_LINE('  Java-Version beim ersten Aufruf leer (Java-Zustand der Sitzung verworfen?)'
                         || ' - zweiter Versuch');
    l_engine := ordx.ordx_info.engine_version;
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORDX jetzt: ' || l_version || ' (Teilstufe ' || l_teil || ', Java '
                       || NVL(l_engine, '-') || ')');
  IF l_version <> '0.7.1' OR l_teil <> '7c' OR NVL(l_engine, '-') <> l_version THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet ORDX 0.7.1, Teilstufe 7c, Java = PL/SQL - bekommen '
                            || l_version || ' / ' || l_teil || ' / ' || NVL(l_engine, '-'));
  END IF;
  -- dynamisch: der Block soll auch dann laufen, wenn die Pakete fehlen
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; :a := ord_demo.ka_ableiten.stand; END;'
    USING OUT l_laden, OUT l_ableit;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ord_demo.ka_ableitung' INTO l_anzahl;
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN Stand ' || l_laden || ', KA_ABLEITEN Stand ' || l_ableit || ', ' ||
                       l_anzahl || ' Ableitungen');
  IF NVL(l_laden, '-') < '7b' OR NVL(l_ableit, '-') < '7b' THEN
    RAISE_APPLICATION_ERROR(-20196, 'Erwartet KA_LADEN und KA_ABLEITEN ab Stand 7b.');
  END IF;
  -- Eine Analyse als Probe gehoert zu ORD_DEMO (Aufruferrechte, siehe oben):
  -- der Selbsttest und ORD_Studio (Umgebungscheck, C3Check) laufen so.
  DBMS_OUTPUT.PUT_LINE('  Probe einer Analyse: als ORD_DEMO (Selbsttest oder ORD_Studio C3Check)');
END;
/

SELECT COUNT(*) AS medien_nachher FROM ord_demo.ka_medium;

PROMPT
PROMPT Stufe 7c Teil 1 eingespielt: ORDX 0.7.1 mit ORDX_FORMAT.textauszug. Das Archiv ist unveraendert.
PROMPT Naechste Schritte als ORD_DEMO:
PROMPT   @install/00_pruefung/47_messung_stufe7c.sql  Sprache und Indizes messen, fuer Teil 2
PROMPT   @install/selbsttest.sql                      (Teil 104 neu)
PROMPT Der erste Lauf dauert laenger, bis die OJVM den neuen Java-Code uebersetzt hat.

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
