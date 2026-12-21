-- ===========================================================================
-- ORD_DEMO - Stufe 5c: Ableitungen nachholen (als ORD_DEMO)
--
-- Fuer ein Archiv, das vor 5c geladen wurde: rechnet die fehlenden oder
-- veralteten Vorschaubilder und die Demo-Ableitungen, ohne die Medien neu zu
-- laden, und zeigt danach den Baum. Ein neuer Lauf von laden.sql macht
-- dasselbe von selbst. Das Skript laesst sich wiederholen: Aktuelle
-- Vorschaubilder bleiben, die Demo-Ableitungen entstehen neu, eigene
-- Ableitungen werden nicht angefasst.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe6_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/ableiten.sql
--
-- Braucht media/ableitungen.json vom Prueflauf der Engine (NetBeans,
-- ORDX_Engine: Clean and Build, dann Run). Ohne die Datei entstehen nur die
-- Vorschaubilder.
-- Protokoll: doc/pruefung/stufe5c_ableiten.txt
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

SPOOL doc/pruefung/stufe5c_ableiten.txt

PROMPT
PROMPT === Vorschaubilder und Demo-Ableitungen (KA_ABLEITEN) ===
BEGIN
  ka_ableiten.nachholen;
END;
/

COLUMN baum      FORMAT A48
COLUMN rechenweg FORMAT A62
COLUMN format    FORMAT A6
COLUMN masse     FORMAT A10
COLUMN aktuell   FORMAT A7
COLUMN herkunft  FORMAT A8
COLUMN segment   FORMAT A30

PROMPT
PROMPT === Ableitungsbaum der Medien mit Demo-Ableitungen ===
SELECT LPAD(' ', 2 * b.ebene) || CASE WHEN b.ebene = 0 THEN b.kennung || ' ' END || SUBSTR(b.bezeichnung, 1, 40) AS baum,
       SUBSTR(b.rechenweg, 1, 60)    AS rechenweg,
       b.format,
       b.breite || 'x' || b.hoehe    AS masse,
       b.bytes,
       b.herkunft,
       b.aktuell,
       b.dauer_ms
  FROM ka_ableitungsbaum b
 WHERE b.medium_id IN (SELECT a.medium_id FROM ka_ableitung a WHERE a.herkunft = 'DEMO')
 ORDER BY b.folge;

PROMPT
PROMPT === Ableitungen je Art ===
SELECT a.art, a.herkunft, COUNT(*) AS anzahl,
       SUM(CASE WHEN b.aktuell = 'JA' THEN 1 ELSE 0 END) AS aktuell_ja,
       ROUND(SUM(b.bytes) / 1024) AS kb,
       SUM(a.dauer_ms) AS ms
  FROM ka_ableitung a
  JOIN ka_ableitungsbaum b ON b.ableitung_id = a.ableitung_id
 GROUP BY a.art, a.herkunft
 ORDER BY a.art, a.herkunft;

PROMPT
PROMPT === Bilder und Filme ohne Vorschau (erwartet: nur Fehlerfaelle) ===
SELECT m.kennung, m.art, m.status
  FROM ka_medium m
 WHERE m.art IN ('BILD', 'VIDEO')
   AND NOT EXISTS (SELECT 1 FROM ka_ableitung a WHERE a.medium_id = m.medium_id AND a.art = 'VORSCHAU')
 ORDER BY m.kennung;

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 99 prueft die Ableitungen)

SPOOL OFF
