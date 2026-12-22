-- ===========================================================================
-- ORD_DEMO - Stufe 7c: Volltext nachholen (als ORD_DEMO)
--
-- Fuer ein Archiv, das vor 7c geladen wurde:
--   1. Vorgaben und die beiden Indizes fuer Oracle Text (35_volltextindex.sql;
--      schon da: bleibt, gestoert: wird neu gebaut)
--   2. Text und Sprache aller Dokumente nach KA_TEXT (ka_volltext.nachholen)
-- und zeigt eine Uebersicht mit ein paar Suchen. Ein neuer Lauf von laden.sql
-- macht das alles von selbst. Das Skript laesst sich wiederholen: Was aktuell
-- ist, bleibt.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe7c_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/volltext.sql
--
-- Protokoll: doc/pruefung/stufe7c_volltext.txt
-- ===========================================================================

SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 240
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe7c_volltext.txt

@install/30_ord_demo/35_volltextindex.sql

PROMPT
PROMPT === Text und Sprache der Dokumente (KA_VOLLTEXT.nachholen) ===
BEGIN
  ka_volltext.nachholen;
END;
/

COLUMN index_name     FORMAT A18
COLUMN tabelle        FORMAT A12
COLUMN kennung        FORMAT A8
COLUMN format         FORMAT A6
COLUMN status         FORMAT A10
COLUMN art            FORMAT A8
COLUMN sprache        FORMAT A7
COLUMN sprache_quelle FORMAT A10 HEADING QUELLE
COLUMN sprachen       FORMAT A44
COLUMN aktuell        FORMAT A7
COLUMN anfang         FORMAT A60
COLUMN befunde        FORMAT A60
COLUMN titel          FORMAT A44
COLUMN ort            FORMAT A14
COLUMN fundstelle     FORMAT A10
COLUMN unscharf       FORMAT A8
COLUMN ausschnitt     FORMAT A110 WORD_WRAPPED
COLUMN fehler         FORMAT A100

PROMPT
PROMPT === Zustand der Indizes ===
SELECT i.index_name, i.table_name AS tabelle, i.status, i.domidx_opstatus,
       (SELECT COUNT(*) FROM ctx_user_index_errors e WHERE e.err_index_name = i.index_name) AS mit_fehler,
       (SELECT COUNT(*) FROM ctx_user_pending p WHERE p.pnd_index_name = i.index_name)      AS ausstehend
  FROM user_indexes i
 WHERE i.index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX')
 ORDER BY i.index_name DESC;
SELECT err_index_name AS index_name, SUBSTR(err_text, 1, 100) AS fehler
  FROM ctx_user_index_errors
 WHERE err_index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX');

PROMPT
PROMPT === Text je Dokument (KA_TEXTSTAND) ===
SELECT kennung, format, status, zeichen, woerter, sprache, sprache_quelle, sprache_abstand AS vorspr, sprachen,
       aktuell, dauer_ms AS ms, REPLACE(SUBSTR(anfang, 1, 60), CHR(10), ' ') AS anfang, SUBSTR(befunde, 1, 60) AS befunde
  FROM ka_textstand
 ORDER BY kennung;

PROMPT
PROMPT === Was der Index der Angaben von B01 kennt (KA_VOLLTEXT.angaben) ===
SET LONG 4000
COLUMN angaben FORMAT A200 WORD_WRAPPED
SELECT ka_volltext.angaben('B01') AS angaben FROM dual;

PROMPT
PROMPT === Suche: Kutter ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, ort, punkte, fundstelle, unscharf, ausschnitt
  FROM TABLE(ka_suche.suche('Kutter'));

PROMPT
PROMPT === Suche: Kutter bis 30 km um Buesum ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, ort, punkte, fundstelle, ROUND(abstand_m) AS abstand_m
  FROM TABLE(ka_suche.suche_umkreis('Kutter', 'BUESUM', 30000));

PROMPT
PROMPT === Suche: Kuter (vertippt, unscharf) ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, punkte, unscharf, ausschnitt
  FROM TABLE(ka_suche.suche('Kuter'));

PROMPT
PROMPT === Suche: *turm* nur in Dokumenten ===
SELECT kennung, SUBSTR(titel, 1, 44) AS titel, punkte, fundstelle, ausschnitt
  FROM TABLE(ka_suche.suche('*turm*', p_art => 'DOKUMENT'));

PROMPT
PROMPT === Suche: Buesum im XMP-Feld photoshop:City ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, punkte, ausschnitt
  FROM TABLE(ka_suche.suche_feld('Buesum', '//photoshop:City'));

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 104 prueft Text, Sprache und Suche)

SPOOL OFF
