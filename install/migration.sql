-- ===========================================================================
-- ORD_DEMO - Stufe 8a: das Archiv nach KA_MODERN ueberfuehren (als ORD_DEMO)
--
-- Fuer ein Archiv, das vor 8a geladen wurde, und fuer alles, was sich seitdem
-- geaendert hat (Titel, bearbeitetes XMP, Ableitungen, ORDX): holt nach, was in
-- KA_MODERN fehlt oder veraltet ist, und zeigt eine Uebersicht. Ein Lauf von
-- laden.sql macht das fuer seine Medien von selbst. Das Skript laesst sich
-- wiederholen: Was aktuell ist, bleibt. Das klassische Archiv liest es nur.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe8a_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/migration.sql
--
-- Protokoll: doc/pruefung/stufe8a_migration.txt
-- ===========================================================================

SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 240
SET PAGESIZE 1000
SET LONG 200000
SET LONGCHUNKSIZE 240
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe8a_migration.txt

PROMPT
PROMPT === Ueberfuehren, was fehlt oder veraltet ist (KA_MIGRATION.nachholen) ===
BEGIN
  ka_migration.nachholen;
END;
/

COLUMN art            FORMAT A9
COLUMN kennung        FORMAT A8
COLUMN grund          FORMAT A40
COLUMN hinweise       FORMAT A120 WORD_WRAPPED
COLUMN abschnitt      FORMAT A16
COLUMN ablage         FORMAT A34
COLUMN titel          FORMAT A44
COLUMN typen          FORMAT A90
COLUMN dokument       FORMAT A200

PROMPT
PROMPT === Stand je Art (KA_MODERNSTAND) ===
SELECT art, COUNT(*) AS medien, SUM(CASE WHEN aktuell = 'JA' THEN 1 ELSE 0 END) AS aktuell_ja,
       SUM(bilder) AS bilder, SUM(bytes) AS bytes, SUM(bilder_bytes) AS bilder_bytes, SUM(dauer_ms) AS ms
  FROM ka_modernstand
 GROUP BY ROLLUP(art)
 ORDER BY art NULLS LAST;

PROMPT
PROMPT === Nicht aktuell oder mit Hinweis (erwartet: keine Zeile) ===
SELECT kennung, aktuell, grund, hinweise
  FROM ka_modernstand
 WHERE aktuell = 'NEIN' OR hinweise IS NOT NULL
 ORDER BY kennung;

PROMPT
PROMPT === Inhalt neu gerechnet: SHA-256 in KA_MODERN gegen KA_MEDIUM und KA_ABLEITUNG ===
SELECT 'KA_MODERN' AS ablage, COUNT(*) AS zeilen,
       COUNT(CASE WHEN ordx.ordx_modern.pruefsumme(n.inhalt) = m.pruefsumme THEN 1 END) AS gleich,
       COUNT(CASE WHEN n.inhalt IS NULL THEN 1 END) AS ohne_inhalt
  FROM ka_modern n
  JOIN ka_medium m ON m.medium_id = n.medium_id
UNION ALL
SELECT 'KA_MODERN_BILD', COUNT(*),
       COUNT(CASE WHEN ordx.ordx_modern.pruefsumme(b.inhalt) = a.pruefsumme THEN 1 END),
       COUNT(CASE WHEN b.inhalt IS NULL THEN 1 END)
  FROM ka_modern_bild b
  JOIN ka_ableitung a ON a.ableitung_id = b.ableitung_id;

PROMPT
PROMPT === Was die Dokumente enthalten (Zahl der Medien je Abschnitt) ===
SELECT 'technik' AS abschnitt, COUNT(*) AS medien FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.technik')
UNION ALL
SELECT 'metadaten', COUNT(*) FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.metadaten')
UNION ALL
SELECT 'position', COUNT(*) FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.position')
UNION ALL
SELECT 'merkmale', COUNT(*) FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.merkmale')
UNION ALL
SELECT 'text', COUNT(*) FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.text')
UNION ALL
SELECT 'befunde', COUNT(*) FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.befunde')
UNION ALL
SELECT 'xmp_bearbeitet', COUNT(*) FROM ka_modern n WHERE JSON_EXISTS(n.dok, '$.metadaten.xmp_bearbeitet');

PROMPT
PROMPT === Typen im Dokument von B01 ===
SELECT 'aufgenommen_am ' || JSON_VALUE(n.dok, '$.aufgenommen_am.type()')
       || ', breite ' || JSON_VALUE(n.dok, '$.technik.breite.type()')
       || ', DateTimeOriginal ' || JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.DateTimeOriginal.type()')
       || ', ExifVersion ' || JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.ExifVersion.type()') AS typen
  FROM ka_modern n
 WHERE n.kennung = 'B01';

PROMPT
PROMPT === Vier Dokumente zum Ansehen (B01, V03, D10, F02) ===
SET HEADING OFF
SELECT JSON_SERIALIZE(n.dok RETURNING CLOB PRETTY ORDERED) AS dokument
  FROM ka_modern n
 WHERE n.kennung IN ('B01', 'V03', 'D10', 'F02')
 ORDER BY n.kennung;

PROMPT
PROMPT === Die Bilder von B06 (KA_MODERN_BILD) ===
SELECT JSON_SERIALIZE(b.dok RETURNING CLOB PRETTY ORDERED) AS dokument
  FROM ka_modern_bild b
  JOIN ka_modern n ON n.medium_id = b.medium_id
 WHERE n.kennung = 'B06'
 ORDER BY b.ableitung_id;
SET HEADING ON

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 105 prueft KA_MODERN)

SPOOL OFF
