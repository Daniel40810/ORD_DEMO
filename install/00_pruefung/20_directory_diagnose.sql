-- ===========================================================================
-- ORD_DEMO - Diagnose: Kann die Datenbank Dateien in Ordnern lesen (BFILE)?
--
-- Anlass: Selbsttest Stufe 1 - FILEEXISTS auf ORD_DEMO_MEDIEN endet mit
-- ORA-22288 "Die Daten sind unzulaessig".
--
-- Prueft denselben Vorgang an mehreren Orten - innerhalb und ausserhalb des
-- Benutzerprofils, mit selbst angelegten und mit ueber Claude geschriebenen
-- Dateien. Legt dafuer kurzzeitig Directory-Objekte ORD_DIAG_n an und
-- entfernt sie sofort wieder. Sonst wird nichts veraendert.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   @install/00_pruefung/20_directory_diagnose.sql
-- Protokoll: doc/pruefung/stufe1_directory_diagnose.txt
-- ===========================================================================
SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 220
SET TRIMSPOOL ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE

SPOOL doc/pruefung/stufe1_directory_diagnose.txt

PROMPT
PROMPT === Diagnose Directory-Zugriff ===
DECLARE
  l_repo     VARCHAR2(600);
  l_daten    VARCHAR2(600);
  l_nr       PLS_INTEGER := 0;

  PROCEDURE teste(p_ort VARCHAR2, p_pfad VARCHAR2, p_datei VARCHAR2, p_oeffnen BOOLEAN) IS
    l_dir      VARCHAR2(30);
    l_bf       BFILE;
    l_offen    BOOLEAN := FALSE;
    l_ergebnis VARCHAR2(4000);
  BEGIN
    l_nr  := l_nr + 1;
    l_dir := 'ORD_DIAG_' || l_nr;
    EXECUTE IMMEDIATE 'CREATE OR REPLACE DIRECTORY ' || l_dir || ' AS ''' || p_pfad || '''';
    BEGIN
      l_bf := BFILENAME(l_dir, p_datei);
      IF DBMS_LOB.FILEEXISTS(l_bf) = 1 THEN
        IF p_oeffnen THEN
          DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
          l_offen := TRUE;
          l_ergebnis := 'OK - gelesen, ' || DBMS_LOB.GETLENGTH(l_bf) || ' Byte';
          DBMS_LOB.FILECLOSE(l_bf);
          l_offen := FALSE;
        ELSE
          l_ergebnis := 'OK - vorhanden';
        END IF;
      ELSE
        l_ergebnis := 'Ordner erreichbar, Datei nicht vorhanden';
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_ergebnis := 'FEHLER ' || REPLACE(SQLERRM, CHR(10), ' ');
        IF l_offen THEN
          DBMS_LOB.FILECLOSE(l_bf);
        END IF;
    END;
    EXECUTE IMMEDIATE 'DROP DIRECTORY ' || l_dir;

    DBMS_OUTPUT.PUT_LINE(l_nr || ') ' || p_ort);
    DBMS_OUTPUT.PUT_LINE('   ' || p_pfad || '\' || p_datei);
    DBMS_OUTPUT.PUT_LINE('   -> ' || l_ergebnis);
  END teste;

BEGIN
  -- Repo-Ordner aus dem Directory ORD_DEMO_MEDIEN ableiten (...\ORD_DEMO\media)
  SELECT directory_path INTO l_repo
    FROM dba_directories
   WHERE directory_name = 'ORD_DEMO_MEDIEN';
  l_repo := RTRIM(l_repo, '\');
  l_repo := SUBSTR(l_repo, 1, INSTR(l_repo, '\', -1) - 1);

  SELECT file_name INTO l_daten
    FROM dba_data_files
   WHERE tablespace_name = 'ORD_DEMO_DATA'
     AND ROWNUM = 1;
  l_daten := SUBSTR(l_daten, 1, INSTR(l_daten, '\', -1) - 1);

  teste('Datendateien der PDB (nur Existenz)', l_daten,           'ORD_DEMO_DATA01.DBF', FALSE);
  teste('Windows-Ordner, ausserhalb des Profils', 'C:\Windows',    'win.ini',             TRUE);
  teste('Oeffentliche Dokumente',  'C:\Users\Public\Documents',    'desktop.ini',         TRUE);
  teste('Repo, Datei von Claude geschrieben', l_repo,              'README.md',           TRUE);
  teste('Repo\doc, Datei von dir angelegt',   l_repo || '\doc',    'Vorab.txt',           TRUE);
  teste('Repo\doc, Datei von Claude geschrieben', l_repo || '\doc', 'KONZEPT.md',         TRUE);
  teste('Repo\media (ORD_DEMO_MEDIEN)',       l_repo || '\media',  'README.md',           TRUE);

  DBMS_OUTPUT.PUT_LINE('---');
  DBMS_OUTPUT.PUT_LINE('Lesehilfe:');
  DBMS_OUTPUT.PUT_LINE('  2 OK, 4-7 FEHLER  -> Rechte im Benutzerprofil (Konto des Oracle-Dienstes)');
  DBMS_OUTPUT.PUT_LINE('  auch 2 FEHLER     -> grundsaetzliches Directory-Problem dieser 21c-Installation');
  DBMS_OUTPUT.PUT_LINE('  5 OK, 4/6/7 FEHLER -> Dateien, die ueber Claude geschrieben wurden');
END;
/

SPOOL OFF
