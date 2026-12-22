-- ===========================================================================
-- ORD_DEMO - Stufe 8b: klassisch und modern vergleichen (als ORD_DEMO)
--
--   1. die Indizes auf KA_MODERN (36_modernindex.sql; schon da: bleibt) und
--      Statistiken fuer den Optimizer
--   2. zehn Fragen an beide Archive: gleiche Antwort? Zeiten, Zugriffsweg, SQL
--   3. der Platz je Spur, belegt und wirklich benutzt
--   4. der Trockenlauf: was faellt, wenn Oracle Multimedia entfernt wird
-- Aendert keine Daten; das Skript laesst sich wiederholen.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe8b_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/vergleich.sql
--
-- Protokoll: doc/pruefung/stufe8b_vergleich.txt
-- ===========================================================================

SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 240
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe8b_vergleich.txt

@install/30_ord_demo/36_modernindex.sql

BEGIN
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'KA_MODERN');
  DBMS_STATS.GATHER_TABLE_STATS(USER, 'KA_MODERN_BILD');
END;
/

COLUMN index_name    FORMAT A20
COLUMN index_type    FORMAT A26
COLUMN nr            FORMAT 90
COLUMN frage         FORMAT A46
COLUMN gleich        FORMAT A6
COLUMN klassisch     FORMAT 9990
COLUMN modern        FORMAT 9990
COLUMN k_erster      FORMAT 99990.0 HEADING "KLASSISCH|1. RUF MS"
COLUMN k_median      FORMAT 99990.0 HEADING "KLASSISCH|MEDIAN MS"
COLUMN k_mittel      FORMAT 99990.0 HEADING "KLASSISCH|MITTEL MS"
COLUMN m_erster      FORMAT 99990.0 HEADING "MODERN|1. RUF MS"
COLUMN m_median      FORMAT 99990.0 HEADING "MODERN|MEDIAN MS"
COLUMN m_mittel      FORMAT 99990.0 HEADING "MODERN|MITTEL MS"
COLUMN unterschied   FORMAT A110 WORD_WRAPPED
COLUMN seite         FORMAT A9
COLUMN weg           FORMAT A170 WORD_WRAPPED
COLUMN zeile         FORMAT A100
COLUMN spur          FORMAT A10
COLUMN tabelle       FORMAT A26
COLUMN schema_name   FORMAT A8 HEADING SCHEMA
COLUMN art           FORMAT A10
COLUMN objekt        FORMAT A24
COLUMN wirkung       FORMAT A9
COLUMN ersatz        FORMAT A9
COLUMN ersatz_durch  FORMAT A92 WORD_WRAPPED

PROMPT
PROMPT === Indizes auf KA_MODERN ===
SELECT index_name, index_type, uniqueness, status, domidx_opstatus
  FROM user_indexes
 WHERE index_name IN ('KA_MODERN_BREITE_IX', 'KA_MODERN_WORT_IX', 'KA_MODERN_SUCH_IX')
 ORDER BY index_name;

PROMPT
PROMPT === Zehn Fragen: dieselbe Antwort? (Zeiten aus 20 Rufen, nur Groessenordnung) ===
SELECT v.nr, v.frage, v.treffer_klassisch AS klassisch, v.treffer_modern AS modern, v.gleich,
       v.erster_klassisch AS k_erster, v.median_klassisch AS k_median, v.mittel_klassisch AS k_mittel,
       v.erster_modern AS m_erster, v.median_modern AS m_median, v.mittel_modern AS m_mittel
  FROM TABLE(ka_vergleich.vergleichen) v
 ORDER BY v.nr;

PROMPT
PROMPT === Wo die Antworten sich unterscheiden oder scheitern (erwartet: keine Zeile) ===
SELECT v.nr, v.frage,
       'nur klassisch: ' || NVL(v.nur_klassisch, '-') || ' / nur modern: ' || NVL(v.nur_modern, '-') ||
       CASE WHEN v.fehler IS NOT NULL THEN ' / Fehler: ' || SUBSTR(v.fehler, 1, 1000) END AS unterschied
  FROM TABLE(ka_vergleich.vergleichen(p_aufrufe => 1)) v
 WHERE v.gleich = 'NEIN'
 ORDER BY v.nr;

PROMPT
PROMPT === Zugriffswege nach EXPLAIN PLAN, von aussen nach innen ===
SELECT w.nr, w.seite, w.weg
  FROM (SELECT v.nr, 1 AS folge, 'klassisch' AS seite, SUBSTR(v.weg_klassisch, 1, 1000) AS weg
          FROM TABLE(ka_vergleich.vergleichen(p_aufrufe => 1)) v
        UNION ALL
        SELECT v.nr, 2, 'modern', SUBSTR(v.weg_modern, 1, 1000)
          FROM TABLE(ka_vergleich.vergleichen(p_aufrufe => 1)) v) w
 ORDER BY w.nr, w.folge;

PROMPT
PROMPT === Vier Antworten im Einzelnen (modern): Umkreis, Volltext, Aehnlichkeit, Baum ===
SELECT 5 AS nr, a.column_value AS zeile FROM TABLE(ka_vergleich.antwort(5, 'MODERN')) a
UNION ALL
SELECT 7, a.column_value FROM TABLE(ka_vergleich.antwort(7, 'MODERN')) a
UNION ALL
SELECT 8, a.column_value FROM TABLE(ka_vergleich.antwort(8, 'MODERN')) a
UNION ALL
SELECT 9, a.column_value FROM TABLE(ka_vergleich.antwort(9, 'MODERN')) a
 ORDER BY 1, 2;

PROMPT
PROMPT === Das SQL zu jeder Frage ===
SET FEEDBACK OFF
BEGIN
  FOR f IN (SELECT x.nr, x.frage, x.hinweis, x.sql_klassisch, x.sql_modern FROM TABLE(ka_vergleich.fragen) x ORDER BY x.nr) LOOP
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 100, '-'));
    DBMS_OUTPUT.PUT_LINE(f.nr || '. ' || f.frage || CASE WHEN f.hinweis IS NOT NULL THEN ' (' || f.hinweis || ')' END);
    DBMS_OUTPUT.PUT_LINE('   klassisch:');
    DBMS_OUTPUT.PUT_LINE(f.sql_klassisch);
    DBMS_OUTPUT.PUT_LINE('   modern:');
    DBMS_OUTPUT.PUT_LINE(f.sql_modern);
  END LOOP;
END;
/
SET FEEDBACK ON

PROMPT
PROMPT === Platz je Spur in MB (KA_PLATZVERGLEICH) ===
SELECT spur, SUM(belegt_mb) AS belegt_mb, SUM(benutzt_mb) AS benutzt_mb, SUM(davon_lob_mb) AS davon_lob_mb,
       SUM(davon_index_mb) AS davon_index_mb, SUM(ungemessen_mb) AS ungemessen_mb
  FROM ka_platzvergleich
 GROUP BY ROLLUP(spur)
 ORDER BY spur NULLS LAST;

PROMPT
PROMPT === Platz je Tabelle in MB ===
SELECT spur, tabelle, belegt_mb, benutzt_mb, davon_lob_mb, davon_index_mb, segmente, ungemessen_mb
  FROM ka_platzvergleich
 ORDER BY spur, belegt_mb DESC, tabelle;

PROMPT
PROMPT === Trockenlauf 26ai: was wird aus den Objekten, wenn Oracle Multimedia weg ist? ===
SELECT schema_name, wirkung, COUNT(*) AS objekte,
       COUNT(CASE WHEN ersatz = 'JA' THEN 1 END)        AS ersetzt,
       COUNT(CASE WHEN ersatz = 'TEILS' THEN 1 END)     AS teils,
       COUNT(CASE WHEN ersatz = 'NEIN' THEN 1 END)      AS fehlt,
       COUNT(CASE WHEN ersatz = 'ENTFAELLT' THEN 1 END) AS entfaellt
  FROM ka_trockenlauf
 GROUP BY schema_name, wirkung
 ORDER BY schema_name, wirkung;

PROMPT
PROMPT === Was faellt, und was es ersetzt ===
SELECT schema_name, objekt, art, wirkung, ersatz, ersatz_durch
  FROM ka_trockenlauf
 WHERE wirkung <> 'BLEIBT'
 ORDER BY schema_name, DECODE(ersatz, 'NEIN', 1, 'TEILS', 2, 'JA', 3, 4), art, objekt;

PROMPT
PROMPT === Was bleibt ===
SELECT schema_name, art, LISTAGG(objekt, ', ') WITHIN GROUP (ORDER BY objekt) AS weg
  FROM ka_trockenlauf
 WHERE wirkung = 'BLEIBT'
 GROUP BY schema_name, art
 ORDER BY schema_name, art;

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 106 prueft den Vergleich)

SPOOL OFF
