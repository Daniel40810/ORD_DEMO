-- ===========================================================================
-- ORD_DEMO - Stufe 4b / Diagnose: Abbruch beim Laden (ORA-03113)
--
-- Aufruf als SYS in der PDB, aus dem Repo-Verzeichnis, VOR einer neuen
-- Installation (die wuerde das Ladeprotokoll loeschen):
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/41_diagnose_laden.sql
--
-- Nur lesend. Zeigt, wie weit KA_LADEN kam (Ladelauf und Ladeprotokoll
-- schreiben autonome Transaktionen und ueberleben den Abbruch), die Eintraege
-- im Alert-Log und die Fehler- und Aufrufstapel aus den Trace-Dateien des
-- abgebrochenen Prozesses.
-- Protokoll: doc/pruefung/stufe4b_diagnose.txt
-- ===========================================================================
SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 250
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET VERIFY OFF
SET DEFINE ON
WHENEVER SQLERROR CONTINUE

ACCEPT prozess CHAR DEFAULT '38068' PROMPT 'Prozess-ID aus der Meldung ORA-03113 (Enter = 38068): '

SPOOL doc/pruefung/stufe4b_diagnose.txt

PROMPT
PROMPT === Diagnose Laden, Prozess &prozess ===
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

COLUMN meldung   FORMAT A120 WORD_WRAPPED
COLUMN kennung   FORMAT A8
COLUMN schritt   FORMAT A11
COLUMN status    FORMAT A8
COLUMN code      FORMAT A10
COLUMN zeit      FORMAT A12
COLUMN text      FORMAT A200 WORD_WRAPPED
COLUMN datei     FORMAT A40
COLUMN zeile     FORMAT A180

PROMPT
PROMPT === 1 Ladelauf ===
SELECT lauf_id, status, tiefe, filter, manifest_version, ordx_version, anzahl, analysiert, fehler,
       TO_CHAR(gestartet_am, 'HH24:MI:SS') AS start_zeit, meldung
  FROM ord_demo.ka_ladelauf
 ORDER BY lauf_id;

PROMPT
PROMPT === 2 Ladeprotokoll (wie weit kam der Lader?) ===
SELECT protokoll_id, lauf_id, kennung, schritt, status, code, dauer_ms,
       TO_CHAR(zeitpunkt, 'HH24:MI:SS.FF3') AS zeit, SUBSTR(meldung, 1, 300) AS meldung
  FROM ord_demo.ka_ladeprotokoll
 ORDER BY protokoll_id;

PROMPT
PROMPT === 3 Bestand ===
SELECT (SELECT COUNT(*) FROM ord_demo.ka_sammlung) AS sammlungen,
       (SELECT COUNT(*) FROM ord_demo.ka_ort)      AS orte,
       (SELECT COUNT(*) FROM ord_demo.ka_medium)   AS medien,
       (SELECT COUNT(*) FROM ord_demo.ka_roh)      AS roh
  FROM dual;

PROMPT
PROMPT === 4 Objekte von ORD_DEMO und ORDX (ungueltig?) ===
SELECT owner, object_type, object_name, status
  FROM dba_objects
 WHERE owner IN ('ORD_DEMO', 'ORDX')
   AND (status <> 'VALID' OR object_name = 'KA_LADEN')
 ORDER BY owner, object_name, object_type;

PROMPT
PROMPT === 5 Alert-Log der letzten 3 Stunden (Fehler, Incidents, Prozess) ===
SELECT TO_CHAR(originating_timestamp, 'HH24:MI:SS.FF3') AS zeit,
       SUBSTR(message_text, 1, 400) AS text
  FROM v$diag_alert_ext
 WHERE originating_timestamp > SYSTIMESTAMP - INTERVAL '3' HOUR
   AND (message_text LIKE '%ORA-%' OR message_text LIKE '%ncident%'
        OR message_text LIKE '%&prozess%' OR message_text LIKE '%xception%')
 ORDER BY originating_timestamp;

PROMPT
PROMPT === 6 Incidents der letzten 3 Stunden ===
SELECT incident_id, problem_key, TO_CHAR(create_time, 'HH24:MI:SS') AS zeit
  FROM v$diag_incident
 WHERE create_time > SYSTIMESTAMP - INTERVAL '3' HOUR
 ORDER BY create_time;

PROMPT
PROMPT === 7 Trace-Dateien des Prozesses ===
SELECT trace_filename AS datei, TO_CHAR(modify_time, 'DD.MM. HH24:MI:SS') AS zeit
  FROM v$diag_trace_file
 WHERE trace_filename LIKE '%\_&prozess%' ESCAPE '\'
 ORDER BY modify_time;

PROMPT
PROMPT === 8 Fehler, SQL und Aufrufstapel aus den Trace-Dateien ===
WITH t AS (
  SELECT trace_filename, line_number, payload
    FROM v$diag_trace_file_contents
   WHERE trace_filename LIKE '%\_&prozess%' ESCAPE '\'),
a AS (
  SELECT trace_filename, line_number
    FROM t
   WHERE payload LIKE '%ORA-%'
      OR payload LIKE '%PL/SQL Call Stack%'
      OR payload LIKE '%Current SQL Statement%'
      OR payload LIKE '%Exception [type%'
      OR payload LIKE '%Call Stack Trace%')
SELECT DISTINCT t.trace_filename AS datei, t.line_number,
       SUBSTR(REPLACE(REPLACE(t.payload, CHR(10)), CHR(13)), 1, 180) AS zeile
  FROM t
  JOIN a ON a.trace_filename = t.trace_filename
        AND t.line_number BETWEEN a.line_number AND a.line_number + 14
 ORDER BY 1, 2
 FETCH FIRST 400 ROWS ONLY;

SPOOL OFF
UNDEFINE prozess
