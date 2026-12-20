-- ===========================================================================
-- ORD_DEMO - Diagnose 2: Directory-Zugriff als normaler Benutzer
--
-- Befund Diagnose 1: Als SYS ist jeder Ort lesbar, auch media\README.md.
-- Als ORD_DEMO scheitert FILEEXISTS dort mit ORA-22288. Der Oracle-Prozess
-- liest in beiden Faellen unter demselben Windows-Konto - der Unterschied
-- liegt in Oracles eigener Pfadpruefung fuer normale Benutzer (Pruefung auf
-- Verknuepfungen im Pfad, seit 18c).
--
-- Dieses Skript legt fuer jede Stufe des Pfads ein Hilfs-Directory an,
-- prueft dann ALS ORD_DEMO, ab welcher Stufe der Zugriff scheitert, und
-- entfernt die Hilfs-Directories wieder.
--
-- Ablauf in EINER SQL*Plus-Sitzung, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/21_directory_diagnose_benutzer.sql
-- Unterwegs wird zweimal nach einem Passwort gefragt (ORD_DEMO, dann SYS).
-- Protokoll: doc/pruefung/stufe1_directory_diagnose2.txt
-- ===========================================================================
SET ECHO OFF
SET FEEDBACK OFF
SET LINESIZE 220
SET TRIMSPOOL ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE

SPOOL doc/pruefung/stufe1_directory_diagnose2.txt

PROMPT
PROMPT === Teil A (SYS): Hilfs-Directories je Pfadstufe anlegen ===
DECLARE
  l_media VARCHAR2(600);
  l_p     VARCHAR2(600);

  FUNCTION eltern(p VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(p, 1, INSTR(p, '\', -1) - 1);
  END eltern;

  PROCEDURE lege_an(p_name VARCHAR2, p_pfad VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE 'CREATE OR REPLACE DIRECTORY ' || p_name || ' AS ''' || p_pfad || '''';
    EXECUTE IMMEDIATE 'GRANT READ ON DIRECTORY ' || p_name || ' TO ord_demo';
    DBMS_OUTPUT.PUT_LINE('  ' || RPAD(p_name, 22) || p_pfad);
  END lege_an;
BEGIN
  IF USER <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20200, 'Bitte als SYS AS SYSDBA starten.');
  END IF;

  SELECT RTRIM(directory_path, '\') INTO l_media
    FROM dba_directories
   WHERE directory_name = 'ORD_DEMO_MEDIEN';

  lege_an('ORD_DIAG_0_WINDOWS', 'C:\Windows');
  l_p := eltern(l_media);  lege_an('ORD_DIAG_5_REPO',      l_p);
  l_p := eltern(l_p);      lege_an('ORD_DIAG_4_PROJEKTE',  l_p);
  l_p := eltern(l_p);      lege_an('ORD_DIAG_3_DOKUMENTE', l_p);
  l_p := eltern(l_p);      lege_an('ORD_DIAG_2_PROFIL',    l_p);
  l_p := eltern(l_p);      lege_an('ORD_DIAG_1_USERS',     l_p);
END;
/

PROMPT
PROMPT === Teil B: Anmeldung als ORD_DEMO ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT
PROMPT === Teil B (ORD_DEMO): Zugriff je Pfadstufe ===
PROMPT (Datei "nicht vorhanden" heisst: Pfadpruefung bestanden, Ordner lesbar)
DECLARE
  c_dummy CONSTANT VARCHAR2(40) := 'ord_diag_nicht_vorhanden.txt';

  PROCEDURE teste(p_dir VARCHAR2, p_datei VARCHAR2) IS
    l_bf       BFILE;
    l_pfad     VARCHAR2(600);
    l_ergebnis VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT directory_path INTO l_pfad FROM all_directories WHERE directory_name = p_dir;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN l_pfad := '(Directory nicht sichtbar)';
    END;
    BEGIN
      l_bf := BFILENAME(p_dir, p_datei);
      IF DBMS_LOB.FILEEXISTS(l_bf) = 1 THEN
        l_ergebnis := 'OK - Datei vorhanden, ' || DBMS_LOB.GETLENGTH(l_bf) || ' Byte';
      ELSE
        l_ergebnis := 'OK - Pfad geprueft, Datei nicht vorhanden';
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_ergebnis := 'FEHLER ' || REPLACE(SQLERRM, CHR(10), ' ');
    END;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_dir, 22) || l_pfad || '\' || p_datei);
    DBMS_OUTPUT.PUT_LINE(RPAD(' ', 22) || '-> ' || l_ergebnis);
  END teste;
BEGIN
  DBMS_OUTPUT.PUT_LINE('Angemeldet als ' || USER);
  teste('ORD_DIAG_0_WINDOWS',   'win.ini');
  teste('ORD_DIAG_1_USERS',     c_dummy);
  teste('ORD_DIAG_2_PROFIL',    c_dummy);
  teste('ORD_DIAG_3_DOKUMENTE', c_dummy);
  teste('ORD_DIAG_4_PROJEKTE',  c_dummy);
  teste('ORD_DIAG_5_REPO',      'README.md');
  teste('ORD_DEMO_MEDIEN',      'README.md');
END;
/

PROMPT
PROMPT === Teil C: Anmeldung als SYS, Hilfs-Directories entfernen ===
CONNECT sys@pdborcl AS SYSDBA
SET SERVEROUTPUT ON SIZE UNLIMITED

BEGIN
  FOR d IN (SELECT directory_name FROM dba_directories
             WHERE directory_name LIKE 'ORD\_DIAG\_%' ESCAPE '\') LOOP
    EXECUTE IMMEDIATE 'DROP DIRECTORY ' || d.directory_name;
    DBMS_OUTPUT.PUT_LINE('  entfernt: ' || d.directory_name);
  END LOOP;
END;
/

PROMPT
PROMPT === Diagnose 2 fertig ===
SPOOL OFF
SET FEEDBACK ON
