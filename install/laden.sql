-- ===========================================================================
-- ORD_DEMO - Stufe 4b: Kuestenarchiv laden (als ORD_DEMO)
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/install.sql:
--   sqlplus ord_demo@pdborcl
--   @install/laden.sql
--
-- Laedt alle 92 Medien aus media/manifest.json (73 Archivmedien und 19
-- Fehlerfaelle; die 42 Pruefvarianten bleiben Testmaterial) ueber das Paket
-- KA_LADEN. Ein erneuter Lauf ersetzt die Medien gleicher Kennung, die
-- medium_id bleibt. Teilmengen oder die volle Pruefung direkt:
--   EXEC ka_laden.laden('F%')
--   EXEC ka_laden.laden(p_tiefe => 'voll')
-- Protokoll: doc/pruefung/stufe4b_laden.txt
-- Danach den Selbsttest ausfuehren: @install/selbsttest.sql (Teil 96 prueft
-- das geladene Archiv, Teil 99 die Ableitungen, Teil 101 die Aehnlichkeit,
-- Teil 103 Metadaten, Positionen und Spur, Teil 104 Text und Suche, Teil 105
-- KA_MODERN, Teil 106 den Vergleich klassisch und modern).
-- Ab 6b rechnet der Lauf auch die Merkmale fuer die Aehnlichkeitssuche, ab
-- 7b legt er die Metadaten ab (KA_METADATEN) und rechnet Positionen und
-- Spuren (KA_POSITION, KA_SPUR); vorher richtet er die Spatial-Indizes ein. Ab
-- 7c legt er Text und Sprache der Dokumente ab (KA_TEXT); vorher richtet das
-- Skript die beiden Indizes fuer Oracle Text ein (35_volltextindex.sql).
-- Ab 8a ueberfuehrt der Lauf am Ende jedes Medium nach KA_MODERN (Inhalt als
-- BLOB, alles uebrige als JSON); ab 8b richtet das Skript vorher auch die drei
-- Indizes auf KA_MODERN ein (36_modernindex.sql).
-- Ab 5c entstehen dabei auch die Vorschaubilder und die Demo-Ableitungen
-- (Rezepte aus media/ableitungen.json, vom Prueflauf der Engine).
-- ===========================================================================

SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 220
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe4b_laden.txt

PROMPT
PROMPT === Spatial-Metadaten und Indizes (ab 7b, KA_RAUM.einrichten; schon da: bleibt) ===
BEGIN
  ka_raum.einrichten;
END;
/

PROMPT
PROMPT === Oracle Text (ab 7c; schon da: bleibt) ===
@install/30_ord_demo/35_volltextindex.sql

PROMPT
PROMPT === Indizes auf KA_MODERN (ab 8b; schon da: bleibt) ===
@install/30_ord_demo/36_modernindex.sql

PROMPT
PROMPT === Kuestenarchiv laden (KA_LADEN) ===
BEGIN
  ka_laden.laden;
END;
/

COLUMN kennung          FORMAT A8
COLUMN art              FORMAT A9
COLUMN status           FORMAT A11
COLUMN meldung          FORMAT A150 WORD_WRAPPED
COLUMN original         FORMAT A8
COLUMN dateiname        FORMAT A45
COLUMN abweichung       FORMAT A30
COLUMN objekt           FORMAT A28
COLUMN relational       FORMAT A28
COLUMN filter           FORMAT A8
COLUMN tiefe            FORMAT A8
COLUMN manifest_version FORMAT A8 HEADING MANIFEST
COLUMN ordx_version     FORMAT A8 HEADING ORDX
COLUMN segment          FORMAT A30

PROMPT
PROMPT === Ladelauf ===
SELECT lauf_id, status, tiefe, filter, manifest_version, ordx_version, anzahl, analysiert,
       mit_warnung, fehler, dubletten, ROUND(dauer_ms / 1000, 1) AS sekunden, meldung
  FROM ka_ladelauf
 WHERE lauf_id = (SELECT MAX(lauf_id) FROM ka_ladelauf);

PROMPT
PROMPT === Medien je Art und Status ===
SELECT art,
       COUNT(*)                                                      AS medien,
       SUM(CASE WHEN status = 'ANALYSIERT' THEN 1 ELSE 0 END)        AS analysiert,
       SUM(CASE WHEN status = 'ANALYSIERT' AND meldung IS NOT NULL
                THEN 1 ELSE 0 END)                                   AS mit_warnung,
       SUM(CASE WHEN status = 'FEHLER' THEN 1 ELSE 0 END)            AS fehler,
       SUM(CASE WHEN status NOT IN ('ANALYSIERT', 'FEHLER')
                THEN 1 ELSE 0 END)                                   AS sonst
  FROM ka_medium
 GROUP BY ROLLUP(art)
 ORDER BY art NULLS LAST;

PROMPT
PROMPT === Medien mit Meldung (Warnungen und Fehler) ===
SELECT kennung, status, meldung
  FROM ka_medium
 WHERE meldung IS NOT NULL
 ORDER BY kennung;

PROMPT
PROMPT === Dubletten (KA_DUBLETTEN) ===
SELECT kennung, original_kennung AS original, dateiname, pruefsumme_gleich
  FROM ka_dubletten
 ORDER BY kennung;

PROMPT
PROMPT === Objektspur gegen relationale Spur (KA_ROH_VERGLEICH, nur Abweichungen) ===
SELECT kennung, status, abweichung,
       NVL(objekt_format, '-') || ' ' || NVL(objekt_mime, '-') AS objekt,
       NVL(roh_format, '-') || ' ' || NVL(roh_mime, '-')       AS relational,
       dateiname
  FROM ka_roh_vergleich
 WHERE abweichung IS NOT NULL
 ORDER BY kennung;

PROMPT
PROMPT === Schritte mit Warnung oder Fehler im letzten Lauf ===
SELECT kennung, schritt, status, code, meldung
  FROM ka_ladeprotokoll
 WHERE lauf_id = (SELECT MAX(lauf_id) FROM ka_ladelauf)
   AND status <> 'OK'
 ORDER BY protokoll_id;

PROMPT
PROMPT === Ableitungen (KA_ABLEITUNG, ab 5c) ===
SELECT art, herkunft, COUNT(*) AS anzahl, SUM(dauer_ms) AS ms
  FROM ka_ableitung
 GROUP BY art, herkunft
 ORDER BY art, herkunft;

PROMPT
PROMPT === Merkmale fuer die Aehnlichkeitssuche (KA_MERKMAL, ab 6b) ===
SELECT k.quelle, COUNT(*) AS anzahl, SUM(CASE WHEN x.aktuell = 'JA' THEN 1 ELSE 0 END) AS aktuell_ja,
       SUM(k.dauer_ms) AS ms
  FROM ka_merkmal k
  LEFT JOIN ka_bildmerkmale x ON x.medium_id = k.medium_id
 GROUP BY k.quelle
 ORDER BY k.quelle;

PROMPT
PROMPT === Metadaten, Positionen und Spuren (KA_METADATEN, KA_POSITION, KA_SPUR, ab 7b) ===
SELECT x.art, COUNT(*) AS medien, SUM(x.dokumente) AS dokumente,
       SUM(CASE WHEN x.position IS NOT NULL THEN 1 ELSE 0 END) AS positionen,
       SUM(x.spuren) AS spuren, SUM(x.dauer_ms) AS ms
  FROM ka_metadatenstand x
 GROUP BY x.art
 ORDER BY x.art;

PROMPT
PROMPT === Text der Dokumente (KA_TEXT, ab 7c) ===
SELECT sprache, sprache_quelle, COUNT(*) AS dokumente, SUM(woerter) AS woerter, SUM(dauer_ms) AS ms
  FROM ka_textstand
 GROUP BY sprache, sprache_quelle
 ORDER BY sprache, sprache_quelle;

PROMPT
PROMPT === Ohne Oracle Multimedia (KA_MODERN, ab 8a) ===
SELECT art, COUNT(*) AS medien, SUM(CASE WHEN aktuell = 'JA' THEN 1 ELSE 0 END) AS aktuell_ja,
       SUM(bilder) AS bilder, SUM(bytes) AS bytes, SUM(dauer_ms) AS ms
  FROM ka_modernstand
 GROUP BY art
 ORDER BY art;

PROMPT
PROMPT === Platz in ORD_DEMO_DATA ===
SELECT NVL(seg, 'gesamt') AS segment, mb
  FROM (SELECT seg, ROUND(SUM(bytes) / 1024 / 1024, 1) AS mb
          FROM (SELECT CASE WHEN l.table_name IS NOT NULL THEN l.table_name || ' (LOBs)'
                            ELSE s.segment_name END AS seg,
                       s.bytes
                  FROM user_segments s
                  LEFT JOIN user_lobs l ON l.segment_name = s.segment_name)
         GROUP BY ROLLUP(seg))
 WHERE mb >= 1 OR seg IS NULL
 ORDER BY mb DESC;

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 96 prueft das geladene Archiv, Teil 99 die Ableitungen, Teil 101 die Aehnlichkeit, Teil 103 die Metadaten, Teil 104 Text und Suche, Teil 105 KA_MODERN, Teil 106 den Vergleich)

SPOOL OFF
