-- ===========================================================================
-- ORD_DEMO - Stufe 6b: Merkmale nachholen (als ORD_DEMO)
--
-- Fuer ein Archiv, das vor 6b geladen wurde: rechnet zu jedem lesbaren Bild
-- und zum Standbild jedes Films die Merkmale nach SQL/MM Still Image, ohne
-- die Medien neu zu laden, und zeigt eine Uebersicht mit ein paar Suchen. Ein
-- neuer Lauf von laden.sql rechnet sie von selbst. Das Skript laesst sich
-- wiederholen: Was aktuell ist, bleibt.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe6b_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/merkmale.sql
--
-- Protokoll: doc/pruefung/stufe6b_merkmale.txt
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

SPOOL doc/pruefung/stufe6b_merkmale.txt

PROMPT
PROMPT === Merkmale rechnen (KA_AEHNLICH.nachholen) ===
BEGIN
  ka_aehnlich.nachholen;
END;
/

COLUMN kennung      FORMAT A8
COLUMN titel        FORMAT A44
COLUMN sammlung     FORMAT A11
COLUMN quelle       FORMAT A9
COLUMN farbe        FORMAT A7
COLUMN farbname     FORMAT A22
COLUMN hauptfarbe   FORMAT A10
COLUMN aktuell      FORMAT A7
COLUMN name         FORMAT A26
COLUMN beschreibung FORMAT A50

PROMPT
PROMPT === Merkmale je Medium (KA_BILDMERKMALE) ===
SELECT x.kennung,
       SUBSTR(x.titel, 1, 44)          AS titel,
       x.quelle,
       x.farbe,
       ka_aehnlich.farbname(x.farbe)   AS farbname,
       x.farben,
       x.hauptfarbe,
       ROUND(x.hauptanteil, 1)         AS anteil,
       ROUND(x.grobheit, 1)            AS grob,
       ROUND(x.kontrast, 1)            AS kontr,
       ROUND(x.gerichtetheit, 1)       AS gericht,
       ROUND(x.richtung, 1)            AS grad,
       ROUND(x.kanten, 1)              AS kanten,
       x.aktuell,
       x.dauer_ms                      AS ms
  FROM ka_bildmerkmale x
 ORDER BY x.kennung;

PROMPT
PROMPT === Bilder und Filme ohne Merkmale (erwartet: nur Fehlerfaelle) ===
SELECT m.kennung, m.art, m.status
  FROM ka_medium m
 WHERE m.art IN ('BILD', 'VIDEO')
   AND NOT EXISTS (SELECT 1 FROM ka_merkmal k WHERE k.medium_id = m.medium_id)
 ORDER BY m.kennung;

PROMPT
PROMPT === Aehnlich zu B01, alle Merkmale gleich gewichtet ===
SELECT rang, kennung, SUBSTR(titel, 1, 44) AS titel, sammlung, score, farbe AS s_farbe, histogramm, position, textur
  FROM TABLE(ka_aehnlich.zu_medium('B01', p_anzahl => 6));

PROMPT
PROMPT === Mindestens 20 Prozent vom Himmelblau aus B01 (6484B1) ===
SELECT rang, kennung, SUBSTR(titel, 1, 44) AS titel, sammlung, score
  FROM TABLE(ka_aehnlich.zu_farbe('6484B1', 20, p_anzahl => 6));

PROMPT
PROMPT === Farben von B01 (Namen aus COLOR_ADMIN, wenn es da ist) ===
SELECT nr, farbe, ROUND(anteil, 1) AS anteil, name, ROUND(abstand, 1) AS abstand
  FROM TABLE(ka_aehnlich.farben('B01'))
 WHERE nr <= 8;

PROMPT
PROMPT === Beste Palette von COLOR_ADMIN je Sammlung (Mittel ueber ihre Bilder; ohne COLOR_ADMIN ORA-20825) ===
SELECT sammlung, name, farben, score, deckung, nutzung
  FROM (SELECT x.sammlung, p.name, p.farben, ROUND(AVG(p.score), 1) AS score, ROUND(AVG(p.deckung), 1) AS deckung,
               ROUND(AVG(p.nutzung), 1) AS nutzung,
               ROW_NUMBER() OVER (PARTITION BY x.sammlung ORDER BY AVG(p.score), p.name) AS platz
          FROM ka_bildmerkmale x, TABLE(ka_aehnlich.paletten(x.kennung)) p
         GROUP BY x.sammlung, p.name, p.farben)
 WHERE platz = 1
 ORDER BY sammlung;

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 101 prueft Merkmale und Suche)

SPOOL OFF
