-- ===========================================================================
-- ORD_DEMO - Stufe 9a: Kompatibilitaetsmatrix rechnen und als Markdown schreiben
--
-- Aufruf als ORD_DEMO, aus dem Repo-Verzeichnis:
--   sqlplus ord_demo@pdborcl
--   @install/matrix.sql
--
-- KA_MATRIX.pruefen ruft jede Methode von Oracle Multimedia einmal und ordnet ihr
-- den Ersatz in ORDX und die Testteile zu (KA_KOMPATIBILITAET). Das Ergebnis je
-- Methode geht nach doc/KOMPATIBILITAET_METHODEN.md; die Zahlen stehen auch im
-- Protokoll doc/pruefung/stufe9a_matrix.txt.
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

SPOOL doc/pruefung/stufe9a_matrix.txt

PROMPT
PROMPT === Matrix rechnen (KA_MATRIX.pruefen) ===
EXEC ka_matrix.pruefen

COLUMN quelle        FORMAT A20
COLUMN paket         FORMAT A12
COLUMN methode       FORMAT A30
COLUMN name          FORMAT A30
COLUMN fehlertext    FORMAT A60
COLUMN testteile     FORMAT A40

PROMPT
PROMPT === Oracle Multimedia: Methoden, Fassungen, Verhalten, Ersatz, geprueft ===
SELECT quelle, paket, methoden, fassungen, wirft, ohne_wirkung, laeuft, nicht_gerufen, ersetzt, geprueft
  FROM ka_matrixstand
 ORDER BY folge;

SELECT SUM(methoden) AS methoden, SUM(fassungen) AS fassungen, SUM(wirft) AS wirft, SUM(ohne_wirkung) AS ohne_wirkung,
       SUM(laeuft) AS laeuft, SUM(nicht_gerufen) AS nicht_gerufen, SUM(ersetzt) AS ersetzt, SUM(geprueft) AS geprueft
  FROM ka_matrixstand;

PROMPT
PROMPT === Was auffaellt: arbeitet noch, nicht gerufen, ohne Ersatz, ohne Test ===
SELECT quelle, methode, laeuft, nicht_gerufen, ersatz_fassungen, testteile, fehlertext
  FROM ka_kompatibilitaet
 WHERE laeuft > 0 OR nicht_gerufen > 0 OR ersatz IS NULL OR testteile IS NULL
 ORDER BY quelle, methode;

PROMPT
PROMPT === ORDX: Namen je Paket, davon in einem Test ===
SELECT paket, COUNT(*) AS namen, SUM(fassungen) AS fassungen, COUNT(testteile) AS in_einem_test
  FROM ka_ordx_abdeckung
 GROUP BY ROLLUP(paket)
 ORDER BY paket NULLS LAST;

SPOOL OFF

-- die Datei: ohne Kopfzeilen, ohne Meldungen, eine Zeile je Eintrag
SET FEEDBACK OFF
SET HEADING OFF
SET PAGESIZE 0
SET LINESIZE 2000
SET TERMOUT OFF
COLUMN column_value FORMAT A2000
SPOOL doc/KOMPATIBILITAET_METHODEN.md
SELECT column_value FROM TABLE(ka_matrix.markdown);
SPOOL OFF
COLUMN column_value CLEAR
SET TERMOUT ON
SET LINESIZE 200
SET PAGESIZE 1000
SET HEADING ON
SET FEEDBACK ON

PROMPT
PROMPT Geschrieben: doc/KOMPATIBILITAET_METHODEN.md, Zahlen in doc/pruefung/stufe9a_matrix.txt

WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
