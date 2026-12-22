-- ===========================================================================
-- ORD_DEMO - Selbsttest
--
-- Aufruf als ORD_DEMO, aus dem Repo-Verzeichnis:
--   sqlplus ord_demo@pdborcl
--   @install/selbsttest.sql
--
-- Ruft Teil fuer Teil KA_SELBSTTEST.teil auf. Die Tests selbst stehen ab 9a als
-- Prozeduren im Schema (install/40_selbsttest); das Ergebnis jedes Teils bleibt in
-- KA_PRUEFLAUF und KA_PRUEFZEILE, KA_PRUEFVERGLEICH sagt, was sich gegenueber dem
-- Lauf davor geaendert hat. Ohne dieses Skript, in jeder Sitzung von ORD_DEMO:
--   EXEC ka_selbsttest.laufen            alle Teile
--   EXEC ka_selbsttest.laufen('93,107')  diese Teile
--
-- Arbeitet in einer Transaktion und rollt am Ende alles zurueck (die Teile 97,
-- 99 und 103 bis 106 schreiben ueber KA_LADEN, KA_ABLEITEN, KA_META und
-- KA_MIGRATION fest und raeumen selbst wieder auf).
-- Teile: 91 Fundament (Stufe 1; ab 9b mit der Selbstauskunft KA_INFO), 92 ORDX-Kern
-- mit Manifest-Abgleich (Stufe 3a-3c),
-- 93 Bilder: ORDX_IMAGE und volle Pruefung mit Pixel-Pruefsumme (Stufe 3b),
-- 94 Ton, Film, Dokument: ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC, comments als XML,
-- Einzelbilder, volle Pruefung mit Ton- und Pixel-Pruefsumme (Stufe 3c),
-- 95 import, export, Zugriff auf die Quelle, relationale Schnittstelle,
-- Vollstaendigkeit gegen ORDSYS (Stufe 4a; schreibt kurz nach export/ und in
-- eine Testzeile und raeumt beides wieder auf),
-- 96 geladenes Kuestenarchiv gegen das Manifest (Stufe 4b; nur lesend, ohne
-- geladenes Archiv eine INFO-Zeile - vorher @install/laden.sql; ab 4d stoeren
-- Teillaeufe, abgebrochene Laeufe und hinzugefuegte Medien nicht),
-- 97 KA_LADEN fuer den Lade-Leitstand: auswahl, abbrechen, hinzufuegen,
-- entfernen, ein Lauf zur Zeit (Stufe 4d; legt ein Bild und einen Text an
-- und entfernt sie wieder - waehrenddessen darf kein Lauf laufen),
-- 98 Bildwerkstatt: Process-Sprache, Proben aus media/bearbeitung.json (vom
-- Prueflauf der Engine), process/processCopy, applyWatermark, ORD_IMAGE und
-- die Thumbnails in ORDX_SI (Stufe 5a/5b; nur lesend; der erste Lauf nach dem
-- Einspielen dauert, siehe Teil 98),
-- 99 Ableitungsbaum: Vorschaubilder und Demo-Ableitungen gegen die Sollwerte
-- aus media/ableitungen.json, eigene Ableitungen, erneuern, entfernen (Stufe
-- 5c; legt ein Medium und Ableitungen an und entfernt sie wieder),
-- 100 SQL/MM Still Image: Merkmale und Scores des ganzen Archivs gegen die
-- Sollwerte aus media/merkmale.json, SI_StillImage, ORDX_SI vollstaendig gegen
-- ORDSYS (Stufe 6a; schreibt kurz in KA_BILD.STILLIMAGE und rollt zurueck),
-- 101 Aehnlichkeit im Archiv: gespeicherte Merkmale, KA_AEHNLICH, Farbnamen
-- und Paletten aus COLOR_ADMIN (Stufe 6b; ohne Merkmale eine INFO-Zeile -
-- vorher @install/merkmale.sql),
-- 102 Metadaten: getMetadata an allen Bildern gegen media/metadaten.json, die
-- Sollwerte des Generators (manifest.json, ab Nachtrag 7a) und Oracles
-- Schemata, putMetadata in JPEG, PNG, GIF und TIFF, process mit und ohne
-- Metadaten, comments nach urn:ordx:medium:1 (Stufe 7a),
-- 103 Metadaten im Archiv: KA_METADATEN gegen media/metadaten.json und die
-- Sollwerte des Generators, Positionen, die Spur von D08 (manifest.json ab
-- 7b), Umkreis, naechste und entlang mit Oracle Spatial, die Fassung des XMP
-- als Ableitung (Stufe 7b; legt eine Kopie von B01 an und entfernt sie
-- wieder; ohne Metadaten eine INFO-Zeile - vorher @install/metadaten.sql),
-- 104 Textauszug: der Text aller Dokumente gegen media/texte.json, die
-- Sollwerte des Generators und die Suchbegriffe (manifest.json ab 7c; Stufe 7c
-- Teil 1, ORDX 0.7.1), dazu Sprache, beide Text-Indizes und die Suche (KA_SUCHE,
-- Teil 2; vorher @install/volltext.sql),
-- 105 das Archiv ohne Oracle Multimedia: Inhalte und Bilder in KA_MODERN Byte
-- fuer Byte, das Dokument Feld fuer Feld gegen das klassische Archiv, Typen im
-- JSON, veraltet und nachgeholt, ORDX_MODERN gegen ORDX_FORMAT, kein Weg von
-- ORDX_MODERN, ORDX_INFO und den neuen Tabellen zu ORDSYS (Stufe 8a; vorher
-- @install/migration.sql; legt ein Medium an und entfernt es wieder),
-- 106 klassisch und modern im Vergleich: KA_MODERN_UEBERSICHT Feld fuer Feld,
-- zehn Fragen mit derselben Antwort, die Indizes auf KA_MODERN und ihre
-- Aktualitaet, Platz je Spur, Trockenlauf ohne Oracle Multimedia (Stufe 8b;
-- vorher @install/vergleich.sql; legt ein Medium an und entfernt es wieder),
-- 107 Lese- und Setzmethoden, die kein anderer Teil ruft, gegen Sollwerte (Stufe
-- 9a; nur lesend),
-- 108 der Selbsttest selbst und die Kompatibilitaetsmatrix: jede Methode von Oracle
-- Multimedia einmal gerufen, ihr Ersatz, der Test dazu (Stufe 9a; schreibt
-- KA_KOMPATIBILITAET neu).
-- Protokoll: doc/pruefung/selbsttest.txt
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

SPOOL doc/pruefung/selbsttest.txt

PROMPT
PROMPT === ORD_DEMO und ORDX ===
COLUMN ord_demo  FORMAT A10
COLUMN teilstufe FORMAT A9
COLUMN ordx      FORMAT A10
COLUMN java_engine FORMAT A11
COLUMN zeitpunkt FORMAT A16
SELECT ka_info.version AS ord_demo, ka_info.teilstufe AS teilstufe, ordx.ordx_info.version AS ordx,
       ordx.ordx_info.engine_version AS java_engine, TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI') AS zeitpunkt
  FROM dual;
COLUMN ord_demo  CLEAR
COLUMN teilstufe CLEAR
COLUMN ordx      CLEAR
COLUMN java_engine CLEAR
COLUMN zeitpunkt CLEAR

@install/90_pruefung/91_selbsttest_stufe1.sql
@install/90_pruefung/92_selbsttest_stufe3.sql
@install/90_pruefung/93_selbsttest_bild.sql
@install/90_pruefung/94_selbsttest_ton_film_dok.sql
@install/90_pruefung/95_selbsttest_stufe4a.sql
@install/90_pruefung/96_selbsttest_stufe4b.sql
@install/90_pruefung/97_selbsttest_stufe4d.sql
@install/90_pruefung/98_selbsttest_stufe5.sql
@install/90_pruefung/99_selbsttest_stufe5c.sql
@install/90_pruefung/100_selbsttest_stufe6a.sql
@install/90_pruefung/101_selbsttest_stufe6b.sql
@install/90_pruefung/102_selbsttest_stufe7a.sql
@install/90_pruefung/103_selbsttest_stufe7b.sql
@install/90_pruefung/104_selbsttest_stufe7c.sql
@install/90_pruefung/105_selbsttest_stufe8a.sql
@install/90_pruefung/106_selbsttest_stufe8b.sql
@install/90_pruefung/107_selbsttest_stufe9a.sql
@install/90_pruefung/108_selbsttest_stufe9a.sql

PROMPT
PROMPT === Stand je Teil, gegenueber dem Lauf davor (KA_PRUEFSTAND) ===
COLUMN titel  FORMAT A66
COLUMN status FORMAT A12
SELECT teil, titel, status, tests, anzahl_ok AS ok, anzahl_fehler AS fehler, anzahl_info AS info, sekunden,
       neu_fehler, wieder_ok
  FROM ka_pruefstand
 ORDER BY teil;

SELECT COUNT(*) AS teile, SUM(tests) AS tests, SUM(anzahl_ok) AS ok, SUM(anzahl_fehler) AS fehler,
       SUM(anzahl_info) AS info, COUNT(CASE WHEN status <> 'OK' THEN 1 END) AS teile_nicht_ok
  FROM ka_pruefstand;
COLUMN titel  CLEAR
COLUMN status CLEAR

SPOOL OFF
