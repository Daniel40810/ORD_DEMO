-- ===========================================================================
-- ORD_DEMO - Stufe 7b: Metadaten nachholen (als ORD_DEMO)
--
-- Fuer ein Archiv, das vor 7b geladen wurde:
--   1. Spatial-Metadaten und -Indizes (ka_raum.einrichten; schon da: bleibt)
--   2. Medien, deren Datei sich seit dem Laden geaendert hat (Pruefsumme im
--      Manifest ungleich der im Archiv), neu laden - bei 7b ist das D08: der
--      Medien-Generator 7b schreibt dort gueltige Zeitstempel
--   3. Metadaten aller Medien mit Inhalt nach KA_METADATEN, Positionen nach
--      KA_POSITION, Spuren nach KA_SPUR und KA_SPURPUNKT (ka_meta.nachholen)
-- und zeigt eine Uebersicht mit ein paar Suchen im Raum. Ein neuer Lauf von
-- laden.sql macht das alles von selbst. Das Skript laesst sich wiederholen:
-- Was aktuell ist, bleibt.
--
-- Aufruf aus dem Repo-Verzeichnis, nach @install/stufe7c_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/metadaten.sql
--
-- Protokoll: doc/pruefung/stufe7b_metadaten.txt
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

SPOOL doc/pruefung/stufe7b_metadaten.txt

PROMPT
PROMPT === Spatial-Metadaten und Indizes (KA_RAUM.einrichten) ===
BEGIN
  ka_raum.einrichten;
END;
/

PROMPT
PROMPT === Medien mit geaenderter Datei neu laden (Manifest gegen Archiv) ===
DECLARE
  l_manifest CLOB;
  l_ziel     INTEGER := 1;
  l_quell    INTEGER := 1;
  l_ctx      INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
  l_warn     INTEGER;
  l_datei    BFILE := BFILENAME('ORD_DEMO_MEDIEN', 'manifest.json');
  l_n        PLS_INTEGER := 0;
  TYPE t_liste IS TABLE OF VARCHAR2(200);
  l_kennung  t_liste;
  l_text     t_liste;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_manifest, TRUE);
  DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
  DBMS_LOB.LOADCLOBFROMFILE(l_manifest, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                            NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
  DBMS_LOB.FILECLOSE(l_datei);
  SELECT k.kennung,
         RPAD(k.kennung, 9) || 'Archiv ' || SUBSTR(NVL(k.pruefsumme, '-'), 1, 12) || '..., Manifest ' ||
         SUBSTR(j.sha, 1, 12) || '... - neu laden'
    BULK COLLECT INTO l_kennung, l_text
    FROM JSON_TABLE(l_manifest, '$.medien[*]'
           COLUMNS (id       VARCHAR2(20) PATH '$.id',
                    variante VARCHAR2(5)  PATH '$.variante',
                    sha      VARCHAR2(64) PATH '$.soll.sha256')) j
    JOIN ka_medium k ON k.kennung = j.id
   WHERE NVL(j.variante, 'false') <> 'true'
     AND k.herkunft = 'MANIFEST'
     AND j.sha IS NOT NULL
     AND NVL(k.pruefsumme, '-') <> j.sha
   ORDER BY k.kennung;
  DBMS_LOB.FREETEMPORARY(l_manifest);
  FOR i IN 1 .. l_kennung.COUNT LOOP
    DBMS_OUTPUT.PUT_LINE(l_text(i));
    ka_laden.laden(l_kennung(i));
    l_n := l_n + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE(l_n || ' Medien neu geladen');
END;
/

PROMPT
PROMPT === Metadaten, Positionen und Spuren (KA_META.nachholen) ===
BEGIN
  ka_meta.nachholen;
END;
/

COLUMN kennung       FORMAT A8
COLUMN art           FORMAT A8
COLUMN status        FORMAT A10
COLUMN arten         FORMAT A16
COLUMN titel         FORMAT A44
COLUMN quelle        FORMAT A9
COLUMN ort           FORMAT A14
COLUMN form          FORMAT A5
COLUMN position      FORMAT A9
COLUMN aktuell       FORMAT A7
COLUMN hinweis       FORMAT A40
COLUMN name          FORMAT A30
COLUMN befunde       FORMAT A60 WORD_WRAPPED

PROMPT
PROMPT === Metadaten je Medium (KA_METADATENSTAND) ===
SELECT kennung, art, status, arten, dokumente AS dok, ordimage AS ordi, exif, iptc, xmp, medium AS med,
       position, spuren, aktuell, dauer_ms AS ms, SUBSTR(befunde, 1, 60) AS befunde
  FROM ka_metadatenstand
 ORDER BY kennung;

PROMPT
PROMPT === Medien mit Inhalt ohne Metadaten (erwartet: keine) ===
SELECT m.kennung, m.art, m.status
  FROM ka_medium m
 WHERE m.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER')
   AND NOT EXISTS (SELECT 1 FROM ka_metadaten x WHERE x.medium_id = m.medium_id)
 ORDER BY m.kennung;

PROMPT
PROMPT === Positionen und Spuren mit Abstand zum Fundort (KA_POSITIONEN) ===
SELECT kennung, form, quelle, ROUND(breite, 6) AS breite, ROUND(laenge, 6) AS laenge, spur_laenge_m,
       ort, ort_abstand_m, abweichung_m, hinweis
  FROM ka_positionen
 ORDER BY kennung;

PROMPT
PROMPT === Positionen je Quelle ===
SELECT quelle, COUNT(*) AS anzahl, MAX(ort_abstand_m) AS max_abstand_m
  FROM ka_positionen
 GROUP BY quelle
 ORDER BY quelle;

PROMPT
PROMPT === Spur von D08 und ihre Wegpunkte ===
SELECT s.nr, s.name, s.typ, s.punkte, s.laenge_m,
       TO_CHAR(s.beginn, 'YYYY-MM-DD HH24:MI:SS TZH:TZM') AS beginn,
       TO_CHAR(s.ende, 'YYYY-MM-DD HH24:MI:SS TZH:TZM')   AS ende, s.hinweis
  FROM ka_spur s JOIN ka_medium m ON m.medium_id = s.medium_id
 WHERE m.kennung = 'D08';
SELECT p.art, p.nr, p.name, p.hoehe, p.punkt.sdo_point.y AS breite, p.punkt.sdo_point.x AS laenge
  FROM ka_spurpunkt p JOIN ka_medium m ON m.medium_id = p.medium_id
 WHERE m.kennung = 'D08' AND p.art = 'WEGPUNKT'
 ORDER BY p.nr;

PROMPT
PROMPT === Im Umkreis von 30 km um Buesum (KA_RAUM.umkreis_ort) ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, ort, quelle, ROUND(abstand_m) AS abstand_m
  FROM TABLE(ka_raum.umkreis_ort('BUESUM', 30000));

PROMPT
PROMPT === Die fuenf naechsten zu V03 (KA_RAUM.naechste, SDO_NN) ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, ort, quelle, ROUND(abstand_m) AS abstand_m
  FROM TABLE(ka_raum.naechste('V03', 5));

PROMPT
PROMPT === Bis 500 m neben der Deichwanderung D08 (KA_RAUM.entlang) ===
SELECT kennung, art, SUBSTR(titel, 1, 44) AS titel, ort, quelle, ROUND(abstand_m) AS abstand_m,
       ROUND(strecke_m) AS strecke_m
  FROM TABLE(ka_raum.entlang('D08', 500));

PROMPT
PROMPT Naechster Schritt:  @install/selbsttest.sql  (Teil 103 prueft Metadaten, Positionen, Spur und Suche)

SPOOL OFF
