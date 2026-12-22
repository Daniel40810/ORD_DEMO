-- ===========================================================================
-- ORD_DEMO - Stufe 8b / 33h: klassisch und modern nebeneinander
--
-- KA_MODERN_UEBERSICHT  Sicht: KA_MODERN mit den Spalten von
--                       KA_MEDIUM_UEBERSICHT (Bauplan 8b Nr. 2). ANGELEGT_AM und
--                       GEAENDERT_AM kommen aus KA_MEDIUM; QUELLE fehlt, das ist
--                       ein Attribut von ORDSource
-- KA_VERGLEICH          Paket (Nr. 5 bis 9): zehn Fragen an beide Archive, der
--                       Platz je Spur, was ohne Oracle Multimedia faellt
-- KA_PLATZVERGLEICH     Sicht: belegte und wirklich benutzte MB je Spur und
--                       Tabelle
-- KA_TROCKENLAUF        Sicht: jedes Objekt von ORD_DEMO und ORDX mit dem, was
--                       beim Entfernen von Oracle Multimedia (Upgrade auf 26ai)
--                       daraus wird, und dem Ersatz
--
-- Beispiele (als ORD_DEMO, vorher @install/vergleich.sql fuer die Indizes):
--   SELECT nr, frage, treffer_klassisch, treffer_modern, gleich,
--          median_klassisch, median_modern FROM TABLE(ka_vergleich.vergleichen);
--   SELECT * FROM TABLE(ka_vergleich.antwort(7, 'MODERN'));
--   SELECT sql_klassisch, sql_modern FROM TABLE(ka_vergleich.fragen) WHERE nr = 5;
--   SELECT spur, SUM(belegt_mb), SUM(benutzt_mb) FROM ka_platzvergleich GROUP BY spur;
--   SELECT * FROM ka_trockenlauf WHERE wirkung <> 'BLEIBT';
--
-- Die Fragen stehen als Text im Paket und laufen als dynamisches SQL. KA_VERGLEICH
-- haengt deshalb selbst nicht an Oracle Multimedia: Faellt es weg, antwortet die
-- moderne Seite weiter, die klassische meldet ihren Fehler in FEHLER.
--
-- Zeiten sind Groessenordnungen: 92 Medien passen in den Speicher, und die Uhr
-- unter Windows misst grob. Der erste Ruf enthaelt das Uebersetzen des SQL.
--
-- AUTHID DEFINER wie KA_LADEN; schreibt nichts (EXPLAIN PLAN in eigener
-- Transaktion, zurueckgerollt).
-- Fehler: ORA-20875 Frage gibt es nicht, 20876 falscher Parameter.
-- ===========================================================================

PROMPT
PROMPT === 33h ORD_DEMO: KA_MODERN_UEBERSICHT, KA_VERGLEICH, KA_PLATZVERGLEICH, KA_TROCKENLAUF ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

-- Zeitpunkte als TIMESTAMP lesen: RETURNING DATE laesst die Uhrzeit weg
CREATE OR REPLACE VIEW ka_modern_uebersicht AS
SELECT n.medium_id,
       n.kennung,
       n.art,
       JSON_VALUE(n.dok, '$.titel' RETURNING VARCHAR2(200))                      AS titel,
       JSON_VALUE(n.dok, '$.sammlung.kuerzel' RETURNING VARCHAR2(30))            AS sammlung,
       JSON_VALUE(n.dok, '$.sammlung.name' RETURNING VARCHAR2(100))              AS sammlung_name,
       JSON_VALUE(n.dok, '$.ort.name' RETURNING VARCHAR2(200))                   AS ort,
       CAST(JSON_VALUE(n.dok, '$.aufgenommen_am' RETURNING TIMESTAMP) AS DATE)   AS aufgenommen_am,
       JSON_VALUE(n.dok, '$.datei.name' RETURNING VARCHAR2(400))                 AS dateiname,
       JSON_VALUE(n.dok, '$.status' RETURNING VARCHAR2(12))                      AS status,
       JSON_VALUE(n.dok, '$.meldung' RETURNING VARCHAR2(4000))                   AS meldung,
       n.pruefsumme,
       JSON_VALUE(n.dok, '$.dublette_von' RETURNING VARCHAR2(20))                AS dublette_von,
       JSON_VALUE(n.dok, '$.datei.mime' RETURNING VARCHAR2(200))                 AS mime_type,
       JSON_VALUE(n.dok, '$.datei.format' RETURNING VARCHAR2(80))                AS format,
       JSON_VALUE(n.dok, '$.datei.bytes' RETURNING NUMBER)                       AS groesse_bytes,
       JSON_VALUE(n.dok, '$.technik.breite' RETURNING NUMBER)                    AS breite,
       JSON_VALUE(n.dok, '$.technik.hoehe' RETURNING NUMBER)                     AS hoehe,
       ROUND(JSON_VALUE(n.dok, '$.technik.dauer_s' RETURNING NUMBER))            AS dauer,
       m.angelegt_am,
       m.geaendert_am,
       JSON_VALUE(n.dok, '$.herkunft' RETURNING VARCHAR2(12))                    AS herkunft
  FROM ka_modern n
  JOIN ka_medium m ON m.medium_id = n.medium_id;

COMMENT ON TABLE ka_modern_uebersicht IS
  'Kuestenarchiv ohne Oracle Multimedia: alle Medien flach, Spalten wie KA_MEDIUM_UEBERSICHT (ohne QUELLE), ab 8b';

CREATE OR REPLACE PACKAGE ka_vergleich AUTHID DEFINER AS

  -- Stand des Pakets: '8b'
  FUNCTION stand RETURN VARCHAR2;

  -- ------------------------------------------------------------- die Fragen
  -- Jedes SQL liefert eine Spalte ZEILE; gleich heisst: dieselben Zeilen
  TYPE t_frage IS RECORD (
    nr            NUMBER,
    frage         VARCHAR2(200),
    sql_klassisch VARCHAR2(4000),
    sql_modern    VARCHAR2(4000),
    hinweis       VARCHAR2(1000));
  TYPE t_fragen IS TABLE OF t_frage;

  FUNCTION fragen RETURN t_fragen PIPELINED;

  -- GLEICH: JA oder NEIN; NUR_...: Zeilen, die nur eine Seite hat. Zeiten in
  -- Millisekunden: erster Ruf, dann Median und Mittel aus p_aufrufe Rufen.
  -- WEG_...: Zugriffsweg nach EXPLAIN PLAN, von aussen nach innen
  TYPE t_ergebnis IS RECORD (
    nr                NUMBER,
    frage             VARCHAR2(200),
    treffer_klassisch NUMBER,
    treffer_modern    NUMBER,
    gleich            VARCHAR2(4),
    nur_klassisch     VARCHAR2(4000),
    nur_modern        VARCHAR2(4000),
    fehler            VARCHAR2(4000),
    erster_klassisch  NUMBER,
    median_klassisch  NUMBER,
    mittel_klassisch  NUMBER,
    erster_modern     NUMBER,
    median_modern     NUMBER,
    mittel_modern     NUMBER,
    weg_klassisch     VARCHAR2(4000),
    weg_modern        VARCHAR2(4000));
  TYPE t_ergebnisse IS TABLE OF t_ergebnis;

  -- p_nr NULL: alle zehn; p_aufrufe 1 bis 1000 (nach dem ersten Ruf)
  FUNCTION vergleichen(p_nr NUMBER DEFAULT NULL, p_aufrufe NUMBER DEFAULT 20) RETURN t_ergebnisse PIPELINED;

  -- die Zeilen einer Antwort, geordnet. p_seite: KLASSISCH oder MODERN
  FUNCTION antwort(p_nr NUMBER, p_seite VARCHAR2) RETURN SYS.ODCIVARCHAR2LIST;

  -- --------------------------------------------------------------- der Platz
  -- je Segment. SPUR: KLASSISCH (Objekte von ORDSYS und was daran haengt),
  -- RELATIONAL (KA_ROH), MODERN oder GEMEINSAM (Kopfsatz, Orte, Text, Protokoll).
  -- MESSUNG: DBMS_SPACE, oder SEGMENT, wenn nur die belegte Groesse bekannt ist
  TYPE t_platz IS RECORD (
    spur    VARCHAR2(10),
    tabelle VARCHAR2(130),
    teil    VARCHAR2(10),
    segment VARCHAR2(130),
    belegt  NUMBER,
    benutzt NUMBER,
    messung VARCHAR2(10));
  TYPE t_platzliste IS TABLE OF t_platz;

  FUNCTION platz RETURN t_platzliste PIPELINED;

  -- --------------------------------------------- ohne Oracle Multimedia
  -- WIRKUNG   UNGUELTIG  laesst sich nicht mehr uebersetzen, eine Tabelle
  --                      verliert ihre Spalten
  --           RUMPF      Paket: die Schnittstelle bleibt, der Rumpf nicht
  --           LAUFZEIT   bleibt gueltig, ruft aber etwas mit kaputtem Rumpf
  --           BLEIBT
  -- WEG       unmittelbar an ORDSYS oder ueber welches Objekt
  -- ERSATZ    JA, TEILS, NEIN oder ENTFAELLT (wird dann nicht mehr gebraucht);
  --           ERSATZ_DURCH sagt, was es ist und was fehlt
  TYPE t_wirkung IS RECORD (
    schema_name  VARCHAR2(10),
    art          VARCHAR2(20),
    objekt       VARCHAR2(130),
    wirkung      VARCHAR2(10),
    weg          VARCHAR2(300),
    ersatz       VARCHAR2(10),
    ersatz_durch VARCHAR2(400));
  TYPE t_wirkungen IS TABLE OF t_wirkung;

  FUNCTION trockenlauf RETURN t_wirkungen PIPELINED;

END ka_vergleich;
/

CREATE OR REPLACE PACKAGE BODY ka_vergleich AS

  c_zahl CONSTANT PLS_INTEGER := 10;

  -- --------------------------------------------------------------- Hilfen

  FUNCTION kurz(p_text VARCHAR2, p_bytes PLS_INTEGER DEFAULT 4000) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTRB(p_text, 1, p_bytes);
  END kurz;

  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF NVL(LENGTHB(p_liste), 0) < 3500 THEN
      p_liste := kurz(p_liste || CASE WHEN p_liste IS NOT NULL THEN ', ' END || p_text);
    END IF;
  END dazu;

  -- Millisekunden mit drei Stellen; wie fein, haengt an der Uhr des Rechners
  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    -- beide ohne Zeitzone: die der Sitzung darf nicht mitrechnen
    l_jetzt TIMESTAMP := SYSTIMESTAMP;
    l_d     INTERVAL DAY(3) TO SECOND(6) := l_jetzt - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000, 3);
  END ms_seit;

  -- Teil p_nr von "a|b|c"
  FUNCTION teil(p_text VARCHAR2, p_nr PLS_INTEGER) RETURN VARCHAR2 IS
    l_von PLS_INTEGER := CASE WHEN p_nr = 1 THEN 1 ELSE INSTR(p_text, '|', 1, p_nr - 1) + 1 END;
    l_bis PLS_INTEGER := INSTR(p_text, '|', 1, p_nr);
  BEGIN
    RETURN SUBSTR(p_text, l_von, CASE WHEN l_bis = 0 THEN LENGTH(p_text) + 1 ELSE l_bis END - l_von);
  END teil;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '8b';
  END stand;

  -- ------------------------------------------------------------- die Fragen

  FUNCTION frage_von(p_nr NUMBER) RETURN t_frage IS
    f t_frage;
  BEGIN
    f.nr := p_nr;
    IF p_nr = 1 THEN
      f.frage := 'Bilder breiter als 1000 Pixel';
      f.sql_klassisch := q'~SELECT m.kennung AS zeile
  FROM ka_bild b
  JOIN ka_medium m ON m.medium_id = b.medium_id
 WHERE b.bild.width > 1000~';
      f.sql_modern := q'~SELECT n.kennung AS zeile
  FROM ka_modern n
 WHERE n.art = 'BILD'
   AND JSON_VALUE(n.dok, '$.technik.breite' RETURNING NUMBER) > 1000~';
    ELSIF p_nr = 2 THEN
      f.frage := 'Medien mit dem Schlagwort Nordsee';
      f.sql_klassisch := q'~SELECT m.kennung AS zeile
  FROM ka_medium m
 WHERE ',' || REPLACE(m.schlagworte, ', ', ',') || ',' LIKE '%,Nordsee,%'~';
      f.sql_modern := q'~SELECT n.kennung AS zeile
  FROM ka_modern n
 WHERE JSON_EXISTS(n.dok, '$.schlagworte[*]?(@.string() == "Nordsee")')~';
      f.hinweis := 'klassisch ein Text mit Kommas, modern eine Liste mit Multivalue-Index';
    ELSIF p_nr = 3 THEN
      f.frage := 'Bilder mit dem EXIF-Hersteller Kuestenarchiv';
      f.sql_klassisch := q'~SELECT m.kennung AS zeile
  FROM ka_metadaten x
  JOIN ka_medium m ON m.medium_id = x.medium_id
 WHERE XMLEXISTS('declare default element namespace "http://xmlns.oracle.com/ord/meta/exif";
                  /exifMetadata/TiffIfd[Make="Kuestenarchiv"]' PASSING x.exif)~';
      f.sql_modern := q'~SELECT n.kennung AS zeile
  FROM ka_modern n
 WHERE JSON_EXISTS(n.dok, '$.metadaten.exif.TiffIfd?(@.Make == "Kuestenarchiv")')~';
    ELSIF p_nr = 4 THEN
      f.frage := 'Byte aller Filme je Format';
      f.sql_klassisch := q'~SELECT NVL(f.format, '-') || ' ' || SUM(f.bytes) AS zeile
  FROM (SELECT v.video.format AS format,
               DBMS_LOB.GETLENGTH(v.video.source.localData) AS bytes
          FROM ka_video v) f
 GROUP BY f.format~';
      f.sql_modern := q'~SELECT NVL(f.format, '-') || ' ' || SUM(f.bytes) AS zeile
  FROM (SELECT JSON_VALUE(n.dok, '$.datei.format') AS format,
               JSON_VALUE(n.dok, '$.datei.bytes' RETURNING NUMBER) AS bytes
          FROM ka_modern n
         WHERE n.art = 'VIDEO') f
 GROUP BY f.format~';
      f.hinweis := 'ein Strich steht fuer Filme, die ORDX nicht lesen konnte';
    ELSIF p_nr = 5 THEN
      f.frage := 'Medien bis 30 km um Buesum';
      f.sql_klassisch := q'~SELECT t.kennung AS zeile
  FROM TABLE(ka_raum.umkreis_ort('BUESUM', 30000)) t~';
      f.sql_modern := q'~SELECT v.kennung AS zeile
  FROM (SELECT n.kennung,
               JSON_VALUE(n.dok, '$.position.breite' RETURNING NUMBER) AS breite,
               JSON_VALUE(n.dok, '$.position.laenge' RETURNING NUMBER) AS laenge
          FROM ka_modern n) v
 CROSS JOIN ka_ort o
 WHERE o.kuerzel = 'BUESUM'
   AND CASE WHEN v.breite IS NOT NULL
            THEN SDO_GEOM.SDO_DISTANCE(MDSYS.SDO_GEOMETRY(2001, 8307, MDSYS.SDO_POINT_TYPE(v.laenge, v.breite, NULL), NULL, NULL),
                                       o.geometrie, 0.05, 'unit=M') END <= 30000~';
      f.hinweis := 'klassisch mit Spatial-Index auf KA_POSITION, modern jede Position gerechnet; KA_POSITION selbst bleibt ohne ORDSYS';
    ELSIF p_nr = 6 THEN
      f.frage := 'Aufnahmen zwischen 5 und 8 Uhr (EXIF)';
      f.sql_klassisch := q'~SELECT m.kennung AS zeile
  FROM ka_metadaten x
  JOIN ka_medium m ON m.medium_id = x.medium_id,
       XMLTABLE('for $e in $d//*[local-name(.) = "DateTimeOriginal"] return <f>{string($e)}</f>'
                PASSING CASE WHEN x.exif IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT x.exif AS CLOB)) END AS "d"
                COLUMNS am VARCHAR2(40) PATH '.') e
 WHERE SUBSTR(e.am, 12, 2) BETWEEN '05' AND '07'~';
      f.sql_modern := q'~SELECT n.kennung AS zeile
  FROM ka_modern n
 WHERE TO_CHAR(JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.DateTimeOriginal' RETURNING TIMESTAMP), 'HH24')
       BETWEEN '05' AND '07'~';
      f.hinweis := 'klassisch ueber den Text des XML, modern ein Zeitpunkt im Dokument';
    ELSIF p_nr = 7 THEN
      f.frage := 'Volltext: Kutter';
      f.sql_klassisch := q'~SELECT t.kennung AS zeile
  FROM TABLE(ka_suche.suche('Kutter', 1000, NULL, 'NEIN')) t~';
      f.sql_modern := q'~SELECT n.kennung AS zeile
  FROM ka_modern n
 WHERE JSON_TEXTCONTAINS(n.dok, '$', '$Kutter')
 UNION
SELECT n.kennung
  FROM ka_text t
  JOIN ka_modern n ON n.medium_id = t.medium_id
 WHERE CONTAINS(t.text, '$Kutter') > 0~';
      f.hinweis := 'das Zeichen $ sucht auch gebeugte Formen (Kutters); den Text der Dokumente hat nur KA_TEXT';
    ELSIF p_nr = 8 THEN
      f.frage := 'Die fuenf aehnlichsten Bilder zu B01';
      f.sql_klassisch := q'~SELECT LPAD(t.rang, 2, '0') || ' ' || t.kennung || ' ' || TO_CHAR(t.score, 'FM990.0000') AS zeile
  FROM TABLE(ka_aehnlich.zu_medium('B01', p_anzahl => 5)) t~';
      f.sql_modern := q'~SELECT LPAD(r.rang, 2, '0') || ' ' || r.kennung || ' ' || TO_CHAR(r.score, 'FM990.0000') AS zeile
  FROM (SELECT v.kennung, v.score, ROW_NUMBER() OVER (ORDER BY v.score, v.kennung) AS rang
          FROM (SELECT n.kennung,
                       ROUND((NVL(s.f, 0) + NVL(s.h, 0) + NVL(s.p, 0) + NVL(s.t, 0))
                             / NULLIF(NVL2(s.f, 1, 0) + NVL2(s.h, 1, 0) + NVL2(s.p, 1, 0) + NVL2(s.t, 1, 0), 0), 4) AS score
                  FROM ka_modern b, ka_modern n,
                       JSON_TABLE(ordx.ordx_modern.aehnlichkeit(JSON_QUERY(b.dok, '$.merkmale' RETURNING JSON),
                                                                JSON_QUERY(n.dok, '$.merkmale' RETURNING JSON)), '$'
                         COLUMNS (f NUMBER PATH '$.farbe', h NUMBER PATH '$.histogramm',
                                  p NUMBER PATH '$.position', t NUMBER PATH '$.textur')) s
                 WHERE b.kennung = 'B01'
                   AND n.kennung <> 'B01'
                   AND JSON_EXISTS(n.dok, '$.merkmale')) v
         WHERE v.score IS NOT NULL) r
 WHERE r.rang <= 5~';
      f.hinweis := 'Rang, Kennung, Abstand (0 = gleich); beide rechnen mit derselben Java-Engine';
    ELSIF p_nr = 9 THEN
      f.frage := 'Der Ableitungsbaum von B01';
      f.sql_klassisch := q'~SELECT b.ebene || ' ' || b.pfad || ' (' || b.breite || 'x' || b.hoehe || ')' AS zeile
  FROM ka_ableitungsbaum b
 WHERE b.kennung = 'B01'
   AND b.ableitung_id IS NOT NULL~';
      f.sql_modern := q'~SELECT LEVEL || ' B01' || SYS_CONNECT_BY_PATH(v.bezeichnung, ' > ')
       || ' (' || v.breite || 'x' || v.hoehe || ')' AS zeile
  FROM (SELECT b.ableitung_id, b.eltern_id,
               JSON_VALUE(b.dok, '$.bezeichnung') AS bezeichnung,
               JSON_VALUE(b.dok, '$.technik.breite' RETURNING NUMBER) AS breite,
               JSON_VALUE(b.dok, '$.technik.hoehe' RETURNING NUMBER)  AS hoehe
          FROM ka_modern_bild b
          JOIN ka_modern n ON n.medium_id = b.medium_id
         WHERE n.kennung = 'B01') v
 START WITH v.eltern_id IS NULL
CONNECT BY PRIOR v.ableitung_id = v.eltern_id~';
      f.hinweis := 'Ebene, Weg vom Original, Masse';
    ELSIF p_nr = 10 THEN
      f.frage := 'XMP-Titel mit Leuchtturm';
      f.sql_klassisch := q'~SELECT t.kennung AS zeile
  FROM TABLE(ka_suche.suche_feld('Leuchtturm', '//dc:title', 1000)) t~';
      f.sql_modern := q'~SELECT n.kennung AS zeile
  FROM ka_modern n
 WHERE JSON_TEXTCONTAINS(n.dok, '$.metadaten.xmp."dc:title"', '$Leuchtturm')
   AND NOT JSON_EXISTS(n.dok, '$.metadaten.xmp_bearbeitet')
 UNION
SELECT n.kennung
  FROM ka_modern n
 WHERE JSON_TEXTCONTAINS(n.dok, '$.metadaten.xmp_bearbeitet.felder."dc:title"', '$Leuchtturm')~';
      f.hinweis := 'wie klassisch geht ein bearbeitetes XMP dem Original vor';
    ELSE
      RAISE_APPLICATION_ERROR(-20875, 'KA_VERGLEICH: Frage ' || NVL(TO_CHAR(p_nr), '(leer)') || ' gibt es nicht (1 bis ' ||
                                      c_zahl || ')');
    END IF;
    RETURN f;
  END frage_von;

  FUNCTION fragen RETURN t_fragen PIPELINED IS
    f t_frage;
  BEGIN
    FOR i IN 1 .. c_zahl LOOP
      f := frage_von(i);
      PIPE ROW (f);
    END LOOP;
    RETURN;
  END fragen;

  PROCEDURE holen(p_sql VARCHAR2, p_liste OUT NOCOPY SYS.ODCIVARCHAR2LIST) IS
  BEGIN
    EXECUTE IMMEDIATE 'SELECT zeile FROM (' || p_sql || ') ORDER BY zeile' BULK COLLECT INTO p_liste;
  END holen;

  FUNCTION antwort(p_nr NUMBER, p_seite VARCHAR2) RETURN SYS.ODCIVARCHAR2LIST IS
    f       t_frage := frage_von(p_nr);
    l_seite VARCHAR2(20) := UPPER(TRIM(p_seite));
    l_liste SYS.ODCIVARCHAR2LIST;
  BEGIN
    IF l_seite = 'KLASSISCH' THEN
      holen(f.sql_klassisch, l_liste);
    ELSIF l_seite = 'MODERN' THEN
      holen(f.sql_modern, l_liste);
    ELSE
      RAISE_APPLICATION_ERROR(-20876, 'KA_VERGLEICH: Seite ' || NVL(p_seite, '(leer)') ||
                                      ' gibt es nicht (KLASSISCH, MODERN)');
    END IF;
    RETURN l_liste;
  END antwort;

  -- Zugriffsweg nach EXPLAIN PLAN. Eigene Transaktion: vergleichen laeuft in
  -- einer Abfrage, dort waere das Schreiben nach PLAN_TABLE verboten (ORA-14551)
  FUNCTION weg_von(p_sql VARCHAR2) RETURN VARCHAR2 IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_weg VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DELETE FROM plan_table WHERE statement_id = ''KA_VERGLEICH''';
    EXECUTE IMMEDIATE 'EXPLAIN PLAN SET STATEMENT_ID = ''KA_VERGLEICH'' FOR ' || p_sql;
    EXECUTE IMMEDIATE
      'SELECT LISTAGG(operation || NVL2(options, '' '' || options, NULL) || NVL2(object_name, '' '' || object_name, NULL), '
      || ''' < '' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY id) FROM plan_table '
      || 'WHERE statement_id = ''KA_VERGLEICH'' AND id > 0'
      INTO l_weg;
    ROLLBACK;
    RETURN l_weg;
  EXCEPTION
    WHEN OTHERS THEN
      l_weg := kurz('nicht ermittelt: ' || SQLERRM);
      ROLLBACK;
      RETURN l_weg;
  END weg_von;

  -- ein SQL ausfuehren und messen; die Zeilen gehoeren zum ersten Ruf
  PROCEDURE messen(p_sql VARCHAR2, p_aufrufe PLS_INTEGER, p_liste OUT NOCOPY SYS.ODCIVARCHAR2LIST,
                   p_erster OUT NUMBER, p_median OUT NUMBER, p_mittel OUT NUMBER) IS
    TYPE t_zeiten IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
    l_z     t_zeiten;
    l_x     NUMBER;
    l_j     PLS_INTEGER;
    l_summe NUMBER := 0;
    l_weiter SYS.ODCIVARCHAR2LIST;
    l_t0    TIMESTAMP;
  BEGIN
    l_t0 := SYSTIMESTAMP;
    holen(p_sql, p_liste);
    p_erster := ms_seit(l_t0);
    FOR i IN 1 .. p_aufrufe LOOP
      l_t0 := SYSTIMESTAMP;
      holen(p_sql, l_weiter);
      l_x := ms_seit(l_t0);
      l_summe := l_summe + l_x;
      -- gleich an die richtige Stelle
      l_j := i - 1;
      WHILE l_j >= 1 AND l_z(l_j) > l_x LOOP
        l_z(l_j + 1) := l_z(l_j);
        l_j := l_j - 1;
      END LOOP;
      l_z(l_j + 1) := l_x;
    END LOOP;
    p_mittel := ROUND(l_summe / p_aufrufe, 3);
    p_median := ROUND((l_z(TRUNC((p_aufrufe + 1) / 2)) + l_z(TRUNC((p_aufrufe + 2) / 2))) / 2, 3);
  END messen;

  FUNCTION vergleichen(p_nr NUMBER DEFAULT NULL, p_aufrufe NUMBER DEFAULT 20) RETURN t_ergebnisse PIPELINED IS
    TYPE t_anzahl IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(4000);
    f       t_frage;
    e       t_ergebnis;
    l_leer  t_ergebnis;
    l_k     SYS.ODCIVARCHAR2LIST;
    l_m     SYS.ODCIVARCHAR2LIST;
    l_n     t_anzahl;
    l_key   VARCHAR2(4000);
    l_ok_k  BOOLEAN;
    l_ok_m  BOOLEAN;
  BEGIN
    IF p_aufrufe IS NULL OR p_aufrufe < 1 OR p_aufrufe > 1000 OR p_aufrufe <> TRUNC(p_aufrufe) THEN
      RAISE_APPLICATION_ERROR(-20876, 'KA_VERGLEICH: p_aufrufe ' || NVL(TO_CHAR(p_aufrufe), '(leer)') ||
                                      ' (ganze Zahl von 1 bis 1000 erwartet)');
    END IF;
    FOR i IN NVL(p_nr, 1) .. NVL(p_nr, c_zahl) LOOP
      f := frage_von(i);
      e := l_leer;
      e.nr    := f.nr;
      e.frage := f.frage;
      -- eine Seite, die scheitert, haelt die andere nicht auf
      BEGIN
        messen(f.sql_klassisch, p_aufrufe, l_k, e.erster_klassisch, e.median_klassisch, e.mittel_klassisch);
        e.treffer_klassisch := l_k.COUNT;
        l_ok_k := TRUE;
      EXCEPTION
        WHEN OTHERS THEN
          l_ok_k   := FALSE;
          e.fehler := kurz('klassisch: ' || SQLERRM, 1900);
      END;
      BEGIN
        messen(f.sql_modern, p_aufrufe, l_m, e.erster_modern, e.median_modern, e.mittel_modern);
        e.treffer_modern := l_m.COUNT;
        l_ok_m := TRUE;
      EXCEPTION
        WHEN OTHERS THEN
          l_ok_m   := FALSE;
          e.fehler := kurz(e.fehler || CASE WHEN e.fehler IS NOT NULL THEN '; ' END || 'modern: ' || SQLERRM, 3900);
      END;
      IF l_ok_k AND l_ok_m THEN
        l_n.DELETE;
        FOR z IN 1 .. l_k.COUNT LOOP
          l_key := NVL(l_k(z), '(leer)');
          l_n(l_key) := CASE WHEN l_n.EXISTS(l_key) THEN l_n(l_key) ELSE 0 END + 1;
        END LOOP;
        FOR z IN 1 .. l_m.COUNT LOOP
          l_key := NVL(l_m(z), '(leer)');
          l_n(l_key) := CASE WHEN l_n.EXISTS(l_key) THEN l_n(l_key) ELSE 0 END - 1;
        END LOOP;
        l_key := l_n.FIRST;
        WHILE l_key IS NOT NULL LOOP
          IF l_n(l_key) > 0 THEN
            dazu(e.nur_klassisch, l_key);
          ELSIF l_n(l_key) < 0 THEN
            dazu(e.nur_modern, l_key);
          END IF;
          l_key := l_n.NEXT(l_key);
        END LOOP;
        e.gleich := CASE WHEN e.nur_klassisch IS NULL AND e.nur_modern IS NULL THEN 'JA' ELSE 'NEIN' END;
      ELSE
        e.gleich := 'NEIN';
      END IF;
      e.weg_klassisch := weg_von(f.sql_klassisch);
      e.weg_modern    := weg_von(f.sql_modern);
      PIPE ROW (e);
    END LOOP;
    RETURN;
  END vergleichen;

  -- --------------------------------------------------------------- der Platz

  FUNCTION spur_von(p_tabelle VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_tabelle IN ('KA_BILD', 'KA_AUDIO', 'KA_VIDEO', 'KA_DOKUMENT', 'KA_ABLEITUNG', 'KA_METADATEN',
                                'KA_MERKMAL', 'KA_SUCHTEXT', 'Index KA_SUCHTEXT_CTX') THEN 'KLASSISCH'
             WHEN p_tabelle = 'KA_ROH' THEN 'RELATIONAL'
             WHEN p_tabelle IN ('KA_MODERN', 'KA_MODERN_BILD', 'Index KA_MODERN_SUCH_IX') THEN 'MODERN'
             ELSE 'GEMEINSAM'
           END;
  END spur_von;

  -- benutzte Bytes eines Segments; NULL, wenn DBMS_SPACE es nicht kann. LOBs als
  -- SecureFile haben eine eigene Form des Aufrufs. Tabellen: jeder Block, der
  -- hoechstens zu drei Vierteln leer ist; Indizes: jeder volle Block, die freien
  -- meldet Oracle dort als FS2. Eigene Transaktion, weil platz in einer Abfrage
  -- laeuft
  FUNCTION benutzt_von(p_segment VARCHAR2, p_teil VARCHAR2) RETURN NUMBER IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    a NUMBER; b NUMBER; c NUMBER; d NUMBER; e NUMBER; f NUMBER; g NUMBER; h NUMBER;
    f1 NUMBER; f1b NUMBER; f2 NUMBER; f2b NUMBER; f3 NUMBER; f3b NUMBER; f4 NUMBER; f4b NUMBER;
    v  NUMBER; vb NUMBER;
  BEGIN
    IF p_teil = 'LOB' THEN
      DBMS_SPACE.SPACE_USAGE(segment_owner => 'ORD_DEMO', segment_name => p_segment, segment_type => 'LOB',
                             segment_size_blocks => a, segment_size_bytes => b, used_blocks => c, used_bytes => d,
                             expired_blocks => e, expired_bytes => f, unexpired_blocks => g, unexpired_bytes => h);
      COMMIT;
      RETURN d;
    END IF;
    DBMS_SPACE.SPACE_USAGE(segment_owner => 'ORD_DEMO', segment_name => p_segment,
                           segment_type => CASE p_teil WHEN 'INDEX' THEN 'INDEX' ELSE 'TABLE' END,
                           unformatted_blocks => a, unformatted_bytes => b, fs1_blocks => f1, fs1_bytes => f1b,
                           fs2_blocks => f2, fs2_bytes => f2b, fs3_blocks => f3, fs3_bytes => f3b,
                           fs4_blocks => f4, fs4_bytes => f4b, full_blocks => v, full_bytes => vb);
    COMMIT;
    RETURN CASE WHEN p_teil = 'INDEX' THEN vb ELSE f1b + f2b + f3b + vb END;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RETURN NULL;
  END benutzt_von;

  FUNCTION platz RETURN t_platzliste PIPELINED IS
    p t_platz;
  BEGIN
    FOR r IN (WITH stamm AS (
                -- geschachtelte Tabellen (objektrelationales XML) zaehlen zu ihrer
                -- Wurzel, die Tabellen von Oracle Text (DR$name$I) zu ihrem Index
                SELECT t.table_name, REGEXP_REPLACE(t.table_name, '^DR[$#](.+)[$].*$', 'Index \1') AS wurzel
                  FROM user_all_tables t
                 WHERE t.nested = 'NO'
                UNION ALL
                SELECT n.table_name, CONNECT_BY_ROOT n.parent_table_name
                  FROM user_nested_tables n
                 START WITH n.parent_table_name NOT IN (SELECT table_name FROM user_nested_tables)
               CONNECT BY PRIOR n.table_name = n.parent_table_name
              ),
              teile AS (
                SELECT s.wurzel, 'TABELLE' AS teil, s.table_name AS segment FROM stamm s
                UNION ALL
                SELECT s.wurzel, 'LOB', l.segment_name FROM stamm s JOIN user_lobs l ON l.table_name = s.table_name
                UNION ALL
                SELECT s.wurzel, 'INDEX', i.index_name FROM stamm s JOIN user_indexes i ON i.table_name = s.table_name
              )
              SELECT t.wurzel, t.teil, t.segment, SUM(g.bytes) AS bytes
                FROM teile t
                JOIN user_segments g ON g.segment_name = t.segment
               WHERE (t.wurzel LIKE 'KA\_%' ESCAPE '\' OR t.wurzel LIKE 'Index KA\_%' ESCAPE '\')
                 -- die Tabellen des Selbsttests (ab 9a) gehoeren zu keinem Archiv
                 AND t.wurzel NOT IN ('KA_PRUEFLAUF', 'KA_PRUEFZEILE', 'KA_KOMPATIBILITAET')
               GROUP BY t.wurzel, t.teil, t.segment
               ORDER BY t.wurzel, t.teil DESC, t.segment) LOOP
      p.spur    := spur_von(r.wurzel);
      p.tabelle := r.wurzel;
      p.teil    := r.teil;
      p.segment := r.segment;
      p.belegt  := r.bytes;
      p.benutzt := benutzt_von(r.segment, r.teil);
      p.messung := CASE WHEN p.benutzt IS NULL THEN 'SEGMENT' ELSE 'DBMS_SPACE' END;
      p.benutzt := NVL(p.benutzt, r.bytes);
      PIPE ROW (p);
    END LOOP;
    RETURN;
  END platz;

  -- ------------------------------------------------ ohne Oracle Multimedia

  -- was ein Objekt ersetzt, das faellt. Von Hand gepflegt: ein neues Objekt
  -- meldet sich mit "nicht eingeordnet"
  PROCEDURE ersatz_von(p_objekt VARCHAR2, p_ersatz OUT VARCHAR2, p_durch OUT VARCHAR2) IS
    PROCEDURE ist(p_e VARCHAR2, p_d VARCHAR2) IS
    BEGIN
      p_ersatz := p_e;
      p_durch  := p_d;
    END ist;
  BEGIN
    CASE p_objekt
      -- Tabellen und Sichten
      WHEN 'KA_BILD'              THEN ist('JA', 'KA_MODERN: INHALT, technik im Dokument');
      WHEN 'KA_AUDIO'             THEN ist('JA', 'KA_MODERN: INHALT, technik im Dokument');
      WHEN 'KA_VIDEO'             THEN ist('JA', 'KA_MODERN: INHALT, technik im Dokument; Standbild in KA_MODERN_BILD');
      WHEN 'KA_DOKUMENT'          THEN ist('JA', 'KA_MODERN: INHALT, technik im Dokument');
      WHEN 'KA_ABLEITUNG'         THEN ist('JA', 'KA_MODERN_BILD');
      WHEN 'KA_METADATEN'         THEN ist('JA', 'KA_MODERN: metadaten im Dokument');
      WHEN 'KA_MEDIUM_UEBERSICHT' THEN ist('JA', 'KA_MODERN_UEBERSICHT');
      WHEN 'KA_BILDMERKMALE'      THEN ist('JA', 'KA_MODERN: merkmale im Dokument');
      WHEN 'KA_ABLEITUNGSBAUM'    THEN ist('TEILS', 'KA_MODERN_BILD mit dem SQL aus Frage 9; ob ein Bild noch aktuell ist, fehlt');
      WHEN 'KA_METADATENSTAND'    THEN ist('TEILS', 'KA_MODERN: metadaten im Dokument; keine eigene Sicht');
      WHEN 'KA_TEXTSTAND'         THEN ist('TEILS', 'KA_TEXT bleibt; die Sicht muesste das Format aus KA_MODERN nehmen');
      WHEN 'KA_ROH_VERGLEICH'     THEN ist('ENTFAELLT', 'ohne Objekte gibt es nichts zu vergleichen');
      WHEN 'ONLINE_MEDIA'         THEN ist('ENTFAELLT', 'Nachbau von PM.ONLINE_MEDIA mit ORDSYS-Spalten');
      WHEN 'KA_MODERNQUELLE'      THEN ist('ENTFAELLT', 'misst das klassische Archiv');
      WHEN 'KA_MODERNSTAND'       THEN ist('ENTFAELLT', 'misst gegen das klassische Archiv');
      -- Trigger, Prozedur
      WHEN 'KA_ABLEITUNG_BI'      THEN ist('ENTFAELLT', 'gehoert zu KA_ABLEITUNG');
      WHEN 'KA_METADATEN_SUCHE'   THEN ist('JA', 'Suchindex KA_MODERN_SUCH_IX zieht beim COMMIT selbst nach');
      WHEN 'KA_SUCHTEXT_DOK'      THEN ist('JA', 'Suchindex KA_MODERN_SUCH_IX liest das Dokument selbst');
      -- Pakete
      WHEN 'KA_LADEN'             THEN ist('NEIN', 'ein Lader unmittelbar nach KA_MODERN mit ORDX_MODERN fehlt');
      WHEN 'KA_ABLEITEN'          THEN ist('TEILS', 'ORDX_MODERN.bearbeiten rechnet; Wasserzeichen und Verwaltung des Baums fehlen');
      WHEN 'KA_AEHNLICH'          THEN ist('TEILS', 'SQL aus Frage 8 mit ORDX_MODERN.aehnlichkeit; Farben und Paletten fehlen');
      WHEN 'KA_META'              THEN ist('TEILS', 'ORDX_MODERN.metadaten liest; XMP bearbeiten und in die Datei schreiben fehlt');
      WHEN 'KA_RAUM'              THEN ist('TEILS', 'KA_POSITION und KA_SPUR bleiben, SQL aus Frage 5; Position und Spur neu lesen fehlt');
      WHEN 'KA_VOLLTEXT'          THEN ist('TEILS', 'ORDX_MODERN.textauszug liefert den Text; Sprache und Ablage in KA_TEXT fehlen');
      WHEN 'KA_SUCHE'             THEN ist('TEILS', 'SQL aus den Fragen 7 und 10; Rangfolge, Ausschnitt und unscharfe Suche fehlen');
      WHEN 'KA_MIGRATION'         THEN ist('ENTFAELLT', 'nach dem Umzug gibt es nichts mehr zu ueberfuehren');
      -- ORDX
      WHEN 'ORDX_FORMAT'          THEN ist('TEILS', 'ORDX_MODERN; Wasserzeichen, XMP schreiben, BFILE und volle Pruefung fehlen dort');
      WHEN 'ORDX_IMAGE'           THEN ist('TEILS', 'ORDX_MODERN.bearbeiten; die Methoden von ORDImage entfallen');
      WHEN 'ORDX_AUDIO'           THEN ist('TEILS', 'ORDX_MODERN.analysieren; die Methoden von ORDAudio entfallen');
      WHEN 'ORDX_VIDEO'           THEN ist('TEILS', 'ORDX_MODERN.analysieren; ein Einzelbild holen fehlt dort');
      WHEN 'ORDX_DOC'             THEN ist('TEILS', 'ORDX_MODERN.analysieren; die Methoden von ORDDoc entfallen');
      WHEN 'ORDX_SOURCE'          THEN ist('TEILS', 'ORDX_MODERN.pruefsumme; Laden aus Dateien fehlt dort');
      WHEN 'ORDX_SI'              THEN ist('TEILS', 'ORDX_MODERN.merkmale und aehnlichkeit; die Typen SI_... entfallen');
      WHEN 'ORDX_FORMATE'         THEN ist('NEIN', 'der Katalog der Engine (ORDX_ENGINE.katalog) hat keine Sicht ohne ORDSYS');
      WHEN 'ORDX_VORLAGE'         THEN ist('ENTFAELLT', 'gehoert zu ORDX_SI');
      WHEN 'ORDX_VORLAGE_FARBE'   THEN ist('ENTFAELLT', 'gehoert zu ORDX_SI');
      WHEN 'ORDX_VORLAGE_HISTOGRAMM' THEN ist('ENTFAELLT', 'gehoert zu ORDX_SI');
      WHEN 'ORDX_VORLAGE_LISTE'   THEN ist('ENTFAELLT', 'gehoert zu ORDX_SI');
      ELSE
        IF p_objekt LIKE 'KA\_TEST\_%' ESCAPE '\' THEN      -- ab 9a
          ist('ENTFAELLT', 'Selbsttest: prueft, was mit Oracle Multimedia wegfaellt');
        ELSE
          ist('NEIN', 'nicht eingeordnet');
        END IF;
    END CASE;
  END ersatz_von;

  FUNCTION trockenlauf RETURN t_wirkungen PIPELINED IS
    TYPE t_zahl IS TABLE OF PLS_INTEGER   INDEX BY VARCHAR2(400);
    TYPE t_text IS TABLE OF VARCHAR2(300) INDEX BY VARCHAR2(400);
    TYPE t_kante IS RECORD (
      schl     VARCHAR2(400),      -- Schema|Art|Objekt; Rumpf und Schnittstelle zaehlen als eines
      rumpf    BOOLEAN,
      r_eigner VARCHAR2(130),
      r_objekt VARCHAR2(130),
      r_schl   VARCHAR2(400));
    TYPE t_kanten IS TABLE OF t_kante INDEX BY PLS_INTEGER;
    l_kanten    t_kanten;
    l_objekte   t_zahl;            -- Schema|Art|Objekt aller Objekte
    l_synonym   t_zahl;
    l_stufe     t_zahl;            -- 3 UNGUELTIG, 2 RUMPF, 1 LAUFZEIT
    l_weg       t_text;
    l_liste     SYS.ODCIVARCHAR2LIST;
    l_geaendert BOOLEAN := TRUE;
    l_r         PLS_INTEGER;
    l_neu       PLS_INTEGER;
    l_java      PLS_INTEGER := 0;
    l_java_weg  VARCHAR2(300);
    l_schl      VARCHAR2(400);
    w           t_wirkung;

    FUNCTION schluessel(p_eigner VARCHAR2, p_art VARCHAR2, p_objekt VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
      RETURN p_eigner || '|' || REPLACE(p_art, ' BODY') || '|' || p_objekt;
    END schluessel;

    FUNCTION multimedia(p_eigner VARCHAR2) RETURN BOOLEAN IS
    BEGIN
      RETURN p_eigner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA');
    END multimedia;

    PROCEDURE kante(p_eigner VARCHAR2, p_art VARCHAR2, p_objekt VARCHAR2, p_r_eigner VARCHAR2, p_r_art VARCHAR2,
                    p_r_objekt VARCHAR2) IS
      k t_kante;
    BEGIN
      k.schl     := schluessel(p_eigner, p_art, p_objekt);
      k.rumpf    := p_art LIKE '% BODY';
      k.r_eigner := p_r_eigner;
      k.r_objekt := p_r_objekt;
      k.r_schl   := schluessel(p_r_eigner, p_r_art, p_r_objekt);
      l_kanten(l_kanten.COUNT + 1) := k;
    END kante;
  BEGIN
    FOR s IN (SELECT synonym_name FROM all_synonyms
               WHERE owner = 'PUBLIC'
                 AND table_owner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA')) LOOP
      l_synonym(s.synonym_name) := 1;
    END LOOP;
    -- eigene Objekte; die Tabellen fuer geschachteltes XML (SYS_NT...) gehoeren
    -- zu den Kanten, stehen aber nicht in der Liste
    FOR o IN (SELECT DISTINCT REPLACE(object_type, ' BODY') AS art, object_name
                FROM user_objects
               WHERE object_type IN ('TABLE', 'VIEW', 'PACKAGE', 'PROCEDURE', 'FUNCTION', 'TRIGGER', 'TYPE', 'SEQUENCE')
                 AND generated = 'N'
                 AND secondary = 'N'
                 AND object_name NOT LIKE 'SYS\_%' ESCAPE '\'
                 AND object_name NOT LIKE 'MDR%$') LOOP
      l_objekte('ORD_DEMO|' || o.art || '|' || o.object_name) := 1;
    END LOOP;
    FOR d IN (SELECT DISTINCT name, type, referenced_owner, referenced_name, referenced_type FROM user_dependencies
               WHERE referenced_owner <> 'SYS') LOOP
      kante('ORD_DEMO', d.type, d.name, d.referenced_owner, d.referenced_type, d.referenced_name);
    END LOOP;
    -- ORDX liefert seine Seite selbst: ORD_DEMO sieht dort keine Paketruempfe
    l_liste := ordx.ordx_info.objekte;
    FOR i IN 1 .. l_liste.COUNT LOOP
      IF teil(l_liste(i), 1) = 'JAVA' THEN
        l_java := TO_NUMBER(teil(l_liste(i), 2));
      ELSE
        l_objekte('ORDX|' || teil(l_liste(i), 1) || '|' || teil(l_liste(i), 2)) := 1;
      END IF;
    END LOOP;
    l_liste := ordx.ordx_info.kanten;
    FOR i IN 1 .. l_liste.COUNT LOOP
      kante('ORDX', teil(l_liste(i), 1), teil(l_liste(i), 2), teil(l_liste(i), 3), teil(l_liste(i), 4),
            teil(l_liste(i), 5));
    END LOOP;

    -- so lange weiterreichen, bis sich nichts mehr aendert
    WHILE l_geaendert LOOP
      l_geaendert := FALSE;
      FOR i IN 1 .. l_kanten.COUNT LOOP
        l_r := 0;
        IF multimedia(l_kanten(i).r_eigner)
           OR (l_kanten(i).r_eigner = 'PUBLIC' AND l_synonym.EXISTS(l_kanten(i).r_objekt)) THEN
          l_r := 4;
        ELSIF l_kanten(i).r_schl <> l_kanten(i).schl AND l_stufe.EXISTS(l_kanten(i).r_schl) THEN
          l_r := l_stufe(l_kanten(i).r_schl);
        END IF;
        l_neu := CASE WHEN l_r >= 3 AND l_kanten(i).rumpf THEN 2
                      WHEN l_r >= 3                       THEN 3
                      WHEN l_r IN (1, 2)                  THEN 1
                      ELSE 0 END;
        l_schl := l_kanten(i).schl;
        IF l_neu > 0 AND (NOT l_stufe.EXISTS(l_schl) OR l_stufe(l_schl) < l_neu) THEN
          l_stufe(l_schl) := l_neu;
          l_weg(l_schl)   := CASE WHEN l_r = 4 THEN 'unmittelbar: ' ELSE 'ueber: ' END ||
                             l_kanten(i).r_eigner || '.' || l_kanten(i).r_objekt;
          l_geaendert := TRUE;
        END IF;
      END LOOP;
    END LOOP;

    l_schl := l_objekte.FIRST;
    WHILE l_schl IS NOT NULL LOOP
      w := NULL;
      w.schema_name := teil(l_schl, 1);
      w.art         := teil(l_schl, 2);
      w.objekt      := teil(l_schl, 3);
      IF l_stufe.EXISTS(l_schl) THEN
        w.wirkung := CASE l_stufe(l_schl) WHEN 3 THEN 'UNGUELTIG' WHEN 2 THEN 'RUMPF' ELSE 'LAUFZEIT' END;
        w.weg     := l_weg(l_schl);
        ersatz_von(w.objekt, w.ersatz, w.ersatz_durch);
      ELSE
        w.wirkung := 'BLEIBT';
      END IF;
      PIPE ROW (w);
      l_schl := l_objekte.NEXT(l_schl);
    END LOOP;

    -- die Java-Engine in einer Zeile
    l_schl := l_stufe.FIRST;
    WHILE l_schl IS NOT NULL AND l_java_weg IS NULL LOOP
      IF l_schl LIKE 'ORDX|JAVA%' THEN
        l_java_weg := l_weg(l_schl);
      END IF;
      l_schl := l_stufe.NEXT(l_schl);
    END LOOP;
    w := NULL;
    w.schema_name := 'ORDX';
    w.art         := 'JAVA';
    w.objekt      := l_java || ' Java-Quellen';
    w.wirkung     := CASE WHEN l_java_weg IS NULL THEN 'BLEIBT' ELSE 'UNGUELTIG' END;
    w.weg         := l_java_weg;
    PIPE ROW (w);
    RETURN;
  END trockenlauf;

END ka_vergleich;
/

CREATE OR REPLACE VIEW ka_platzvergleich AS
SELECT p.spur,
       p.tabelle,
       ROUND(SUM(p.belegt) / 1048576, 2)                                                AS belegt_mb,
       ROUND(SUM(p.benutzt) / 1048576, 2)                                               AS benutzt_mb,
       ROUND(SUM(CASE WHEN p.teil = 'LOB' THEN p.benutzt ELSE 0 END) / 1048576, 2)      AS davon_lob_mb,
       ROUND(SUM(CASE WHEN p.teil = 'INDEX' THEN p.benutzt ELSE 0 END) / 1048576, 2)    AS davon_index_mb,
       COUNT(*)                                                                         AS segmente,
       ROUND(SUM(CASE WHEN p.messung = 'SEGMENT' THEN p.belegt ELSE 0 END) / 1048576, 2) AS ungemessen_mb
  FROM TABLE(ka_vergleich.platz) p
 GROUP BY p.spur, p.tabelle;

COMMENT ON TABLE ka_platzvergleich IS
  'Kuestenarchiv: belegter und benutzter Platz je Spur und Tabelle; UNGEMESSEN_MB zaehlt als benutzt mit, weil DBMS_SPACE es nicht aufschluesselt, ab 8b';

CREATE OR REPLACE VIEW ka_trockenlauf AS
SELECT t.schema_name,
       t.art,
       t.objekt,
       t.wirkung,
       t.weg,
       t.ersatz,
       t.ersatz_durch
  FROM TABLE(ka_vergleich.trockenlauf) t;

COMMENT ON TABLE ka_trockenlauf IS
  'Was aus jedem Objekt von ORD_DEMO und ORDX wird, wenn Oracle Multimedia entfernt wird (26ai), und was es ersetzt, ab 8b';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
