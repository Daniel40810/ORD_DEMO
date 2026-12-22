-- ===========================================================================
-- ORD_DEMO - Stufe 7a: Ableitungen und Merkmale neu rechnen (als ORD_DEMO)
--
-- Mit ORDX 0.7.0 nimmt process die Metadaten der Quelle mit, Vorschaubilder
-- entstehen mit nometadata. Die Demo-Ableitungen aus Bildern mit EXIF oder
-- XMP sind deshalb jetzt andere Dateien, die Vorschaubilder haben einen
-- anderen Befehl (gleiche Bytes). Dieses Skript rechnet alle Vorschaubilder
-- und die Demo-Ableitungen neu (ka_ableiten.nachholen(TRUE)); eigene
-- Ableitungen bleiben. Danach stimmen sie wieder mit media/ableitungen.json
-- ueberein (Selbsttest Teil 99). Ausserdem rechnet es die Merkmale neu
-- (ka_aehnlich.nachholen): KA_BILDMERKMALE nennt Merkmale aus einer anderen
-- Version in den ersten beiden Stellen veraltet (Teil 101); die Werte selbst
-- sind mit 0.7.0 dieselben.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe7a_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/stufe7a_ableiten.sql
-- Protokoll: doc/pruefung/stufe7a_ableiten.txt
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

SPOOL doc/pruefung/stufe7a_ableiten.txt

PROMPT
PROMPT === Alle Vorschaubilder und Demo-Ableitungen neu (KA_ABLEITEN, ORDX 0.7.0) ===
BEGIN
  ka_ableiten.nachholen(TRUE);
END;
/

PROMPT
PROMPT === Merkmale neu (KA_AEHNLICH): mit 0.6 gerechnete gelten unter 0.7 als veraltet ===
BEGIN
  ka_aehnlich.nachholen;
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
