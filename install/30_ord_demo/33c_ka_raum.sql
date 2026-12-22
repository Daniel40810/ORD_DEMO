-- ===========================================================================
-- ORD_DEMO - Stufe 7b / 33c: Paket KA_RAUM (Positionen, Spuren, Suche)
--
-- Rechnet aus den Metadaten in KA_METADATEN die Position eines Mediums
-- (KA_POSITION) und liest aus GPX-Dokumenten Spuren und Wegpunkte
-- (KA_SPUR, KA_SPURPUNKT); sucht mit Oracle Spatial im Raum. Beispiele (als
-- ORD_DEMO):
--   SELECT * FROM TABLE(ka_raum.umkreis_ort('BUESUM', 30000));     -- 30 km um Buesum
--   SELECT * FROM TABLE(ka_raum.umkreis(54.373, 8.641, 500));      -- 500 m um einen Punkt
--   SELECT * FROM TABLE(ka_raum.umkreis_medium('V04', 15000));     -- um die Position von V04
--   SELECT * FROM TABLE(ka_raum.naechste('B01', 3));               -- die drei naechsten
--   SELECT * FROM TABLE(ka_raum.entlang('D08', 500));              -- an der Spur von D08
--   SELECT * FROM ka_positionen ORDER BY kennung;                  -- Positionen mit Ort
--
-- Woher die Position kommt (Vorrang in dieser Folge, Bauplan 7b Nr. 4):
--   EXIF       GPS-Verzeichnis: GPSLatitude/GPSLongitude in Grad, Ref Nord/Sued
--              bzw. Ost/West, GPSAltitude als Hoehe
--   XMP        exif:GPSLatitude/GPSLongitude ("54,22.380000N" oder
--              "54,22,22.8N"), als Element oder Attribut
--   QUICKTIME  comments-XML: Felder breite/laenge eines Blocks QT-... oder
--              MP4-... (Atom (c)xyz)
--   AU         comments-XML: Felder breite/laenge eines Blocks AU-...
-- Haben EXIF und XMP beide eine Position, steht der Abstand in ABWEICHUNG_M;
-- ab 10 m auch ein Hinweis. Ein GPX-Dokument bekommt keinen Punkt, sondern
-- seine Spur (Linie) in KA_SPUR; Wegpunkte stehen in KA_SPURPUNKT.
--
-- Alle Geometrien in SRID 8307 (WGS 84), Abstaende geodaetisch in Metern,
-- Toleranz 0,05 m. Die Suchen laufen ueber Spatial-Indizes
-- (SPATIAL_INDEX_V2); die legt einrichten an, mit den Metadaten in
-- USER_SDO_GEOM_METADATA (KA_ORT, KA_POSITION, KA_SPUR, KA_SPURPUNKT). Die
-- Suchen finden Medien mit Position (Punkte); eine Spur durchsucht entlang.
--
-- Fehler: ORA-20840 Medium gibt es nicht, 20841 Medium ohne Position, 20842
-- Ort gibt es nicht oder ohne Geometrie, 20843 keine Spur (kein GPX oder
-- nicht gelesen), 20844 Angabe ungueltig (Meter, Anzahl, Breite, Laenge),
-- 20845 Spatial-Metadaten nicht als ORD_DEMO eingetragen.
--
-- AUTHID DEFINER wie KA_LADEN: einrichten traegt die Metadaten und Indizes
-- fuer ORD_DEMO ein, wer es auch aufruft. position_rechnen, spur_lesen und
-- leeren schreiben nicht fest (fuer KA_META), nachrechnen schon.
-- ===========================================================================

PROMPT
PROMPT === 33c ORD_DEMO: Paket KA_RAUM ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_raum AUTHID DEFINER AS

  -- Stand des Pakets: '7b'
  FUNCTION stand RETURN VARCHAR2;

  -- Toleranz der Spatial-Metadaten und aller Rechnungen (Meter)
  c_toleranz CONSTANT NUMBER := 0.05;

  -- ein Medium im Ergebnis einer Suche, das naechste zuerst (bei entlang:
  -- in der Folge der Spur). ORT ist das Kuerzel des Fundorts laut Manifest,
  -- STRECKE_M (nur entlang) die Meter vom Start bis zum naechsten Spurpunkt
  TYPE t_treffer IS RECORD (
    kennung   VARCHAR2(20),
    art       VARCHAR2(10),
    titel     VARCHAR2(200),
    ort       VARCHAR2(30),
    quelle    VARCHAR2(10),
    breite    NUMBER,
    laenge    NUMBER,
    abstand_m NUMBER,
    strecke_m NUMBER);
  TYPE t_trefferliste IS TABLE OF t_treffer;

  -- Medien mit Position im Umkreis von p_meter Metern um einen Punkt, einen
  -- Ort (Kuerzel) oder die Position eines Mediums (ohne es selbst)
  FUNCTION umkreis(p_breite NUMBER, p_laenge NUMBER, p_meter NUMBER) RETURN t_trefferliste PIPELINED;
  FUNCTION umkreis_ort(p_ort VARCHAR2, p_meter NUMBER) RETURN t_trefferliste PIPELINED;
  FUNCTION umkreis_medium(p_kennung VARCHAR2, p_meter NUMBER) RETURN t_trefferliste PIPELINED;

  -- die p_anzahl Medien, die der Position eines Mediums am naechsten liegen
  -- (SDO_NN, ohne das Medium selbst; gleicher Abstand nach Kennung)
  FUNCTION naechste(p_kennung VARCHAR2, p_anzahl NUMBER DEFAULT 5) RETURN t_trefferliste PIPELINED;

  -- Medien mit Position bis p_meter Meter neben der Spur eines GPX-Dokuments,
  -- in der Folge der Spur
  FUNCTION entlang(p_kennung VARCHAR2, p_meter NUMBER DEFAULT 500) RETURN t_trefferliste PIPELINED;

  -- Spatial-Metadaten und Indizes; laesst sich wiederholen (Vorhandenes
  -- bleibt). Wirft ORA-20845, wenn die Metadaten nicht bei ORD_DEMO landen
  PROCEDURE einrichten;

  -- Positionen aller Medien aus KA_METADATEN und Spuren aller GPX-Dokumente
  -- neu, ohne die Dateien neu zu lesen; schreibt fest, Ausgabe per DBMS_OUTPUT
  PROCEDURE nachrechnen;

  -- ------------------------------------------------- fuer KA_META
  -- Schreiben NICHT fest. p_meldung: Text fuer das Protokoll, p_warnung:
  -- was nicht ging (NULL = in Ordnung).

  -- Position eines Mediums aus seiner Zeile in KA_METADATEN (ersetzt sie)
  PROCEDURE position_rechnen(p_medium_id NUMBER, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2);

  -- Spuren und Wegpunkte eines GPX-Dokuments aus seinem Inhalt (ersetzt sie)
  PROCEDURE spur_lesen(p_medium_id NUMBER, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2);

  -- Ist das Medium ein GPX-Dokument (Format GPX, MIME oder Endung)?
  FUNCTION ist_gpx(p_medium_id NUMBER) RETURN BOOLEAN;

  -- Position, Spuren und Wegpunkte eines Mediums entfernen
  PROCEDURE leeren(p_medium_id NUMBER);

END ka_raum;
/

CREATE OR REPLACE PACKAGE BODY ka_raum AS

  c_srid      CONSTANT PLS_INTEGER  := 8307;
  c_hinweis_m CONSTANT NUMBER       := 10;     -- EXIF und XMP: ab hier ein Hinweis
  c_zeile     CONSTANT VARCHAR2(1)  := CHR(10);
  c_nls       CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';
  c_exif_ns   CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/exif';
  c_zeit      CONSTANT VARCHAR2(100) :=
    '^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})([.][0-9]{1,9})?(Z|[+-][0-9]{2}:[0-9]{2})$';
  c_xmp_grad  CONSTANT VARCHAR2(100) :=
    '^([0-9]{1,3}),([0-9]{1,2}([.][0-9]+)?)(,([0-9]{1,2}([.][0-9]+)?))?([NSEW])$';

  TYPE t_punkt IS RECORD (
    breite NUMBER,
    laenge NUMBER,
    hoehe  NUMBER,
    zeit   TIMESTAMP WITH TIME ZONE,
    name   VARCHAR2(800));
  TYPE t_punkte IS TABLE OF t_punkt;

  -- Rohwerte eines Spur- oder Wegpunkts aus dem GPX
  TYPE t_roh IS RECORD (
    lat  VARCHAR2(60),
    lon  VARCHAR2(60),
    ele  VARCHAR2(60),
    zeit VARCHAR2(60),
    name VARCHAR2(800));
  TYPE t_rohliste IS TABLE OF t_roh;

  -- Treffer der Suchen; die Spalten wie t_treffer
  CURSOR c_umkreis(p_ref MDSYS.SDO_GEOMETRY, p_abstand VARCHAR2, p_ohne NUMBER) IS
    SELECT m.kennung, m.art, m.titel, o.kuerzel AS ort, p.quelle, p.breite, p.laenge,
           ROUND(SDO_GEOM.SDO_DISTANCE(p.punkt, p_ref, c_toleranz, 'unit=M'), 2) AS abstand_m,
           CAST(NULL AS NUMBER) AS strecke_m
      FROM ka_position p
      JOIN ka_medium m   ON m.medium_id = p.medium_id
      LEFT JOIN ka_ort o ON o.ort_id    = m.ort_id
     WHERE SDO_WITHIN_DISTANCE(p.punkt, p_ref, p_abstand) = 'TRUE'
       AND (p_ohne IS NULL OR p.medium_id <> p_ohne)
     ORDER BY abstand_m, m.kennung;

  -- --------------------------------------------------------------- Hilfen

  FUNCTION kurz(p_text VARCHAR2, p_bytes PLS_INTEGER DEFAULT 4000) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTRB(p_text, 1, p_bytes);
  END kurz;

  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2, p_trenner VARCHAR2 DEFAULT '; ') IS
  BEGIN
    IF p_text IS NOT NULL THEN
      p_liste := kurz(p_liste || CASE WHEN p_liste IS NOT NULL THEN p_trenner END || p_text, 4000);
    END IF;
  END dazu;

  -- Zahl als Text mit Punkt
  FUNCTION als_text(p_zahl NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p_zahl, 'TM9', c_nls);
  END als_text;

  -- Text mit Punkt als Zahl ("+53.9930", "-8.5", "3"); NULL, wenn es keine
  -- ist. Nur Ziffern gehen durch TO_NUMBER: unabhaengig von NLS
  FUNCTION zahl(p_text VARCHAR2) RETURN NUMBER IS
    l_t   VARCHAR2(200) := TRIM(p_text);
    l_neg BOOLEAN;
    l_p   PLS_INTEGER;
    l_g   VARCHAR2(200);
    l_n   VARCHAR2(200);
    l_v   NUMBER;
  BEGIN
    IF l_t IS NULL OR LENGTH(l_t) > 60
       OR NOT REGEXP_LIKE(l_t, '^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)$') THEN
      RETURN NULL;
    END IF;
    l_neg := SUBSTR(l_t, 1, 1) = '-';
    l_t   := LTRIM(l_t, '+-');
    l_p   := INSTR(l_t, '.');
    IF l_p = 0 THEN
      l_g := l_t;
    ELSE
      l_g := SUBSTR(l_t, 1, l_p - 1);
      l_n := SUBSTR(l_t, l_p + 1);
    END IF;
    l_v := NVL(TO_NUMBER(l_g), 0);
    IF l_n IS NOT NULL THEN
      l_v := l_v + TO_NUMBER(l_n) / POWER(10, LENGTH(l_n));
    END IF;
    RETURN CASE WHEN l_neg THEN -l_v ELSE l_v END;
  END zahl;

  -- Grad aus XMP: "54,22.380000N" (Grad, Minuten) oder "54,22,22.8N"
  FUNCTION xmp_grad(p_text VARCHAR2) RETURN NUMBER IS
    l_t VARCHAR2(100) := UPPER(TRIM(SUBSTR(p_text, 1, 100)));
    l_v NUMBER;
  BEGIN
    IF l_t IS NULL OR NOT REGEXP_LIKE(l_t, c_xmp_grad) THEN
      RETURN NULL;
    END IF;
    l_v := zahl(REGEXP_SUBSTR(l_t, c_xmp_grad, 1, 1, NULL, 1))
         + zahl(REGEXP_SUBSTR(l_t, c_xmp_grad, 1, 1, NULL, 2)) / 60
         + NVL(zahl(REGEXP_SUBSTR(l_t, c_xmp_grad, 1, 1, NULL, 5)), 0) / 3600;
    IF REGEXP_SUBSTR(l_t, c_xmp_grad, 1, 1, NULL, 7) IN ('S', 'W') THEN
      l_v := -l_v;
    END IF;
    RETURN l_v;
  END xmp_grad;

  -- Zeit aus GPX (xsd:dateTime mit Zone); NULL, wenn sie ungueltig ist
  FUNCTION zeit(p_text VARCHAR2) RETURN TIMESTAMP WITH TIME ZONE IS
    l_t VARCHAR2(60) := TRIM(p_text);
    l_z VARCHAR2(10);
  BEGIN
    IF l_t IS NULL OR NOT REGEXP_LIKE(l_t, c_zeit) THEN
      RETURN NULL;
    END IF;
    l_z := REGEXP_SUBSTR(l_t, c_zeit, 1, 1, NULL, 3);
    RETURN TO_TIMESTAMP_TZ(REGEXP_SUBSTR(l_t, c_zeit, 1, 1, NULL, 1) || NVL(REGEXP_SUBSTR(l_t, c_zeit, 1, 1, NULL, 2), '.0')
                           || ' ' || CASE WHEN l_z = 'Z' THEN '+00:00' ELSE l_z END,
                           'YYYY-MM-DD"T"HH24:MI:SS.FF TZH:TZM');
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;   -- z. B. 2026-02-30
  END zeit;

  FUNCTION ist_ort(p_breite NUMBER, p_laenge NUMBER) RETURN BOOLEAN IS
  BEGIN
    RETURN p_breite BETWEEN -90 AND 90 AND p_laenge BETWEEN -180 AND 180;
  END ist_ort;

  FUNCTION punkt(p_breite NUMBER, p_laenge NUMBER) RETURN MDSYS.SDO_GEOMETRY IS
  BEGIN
    RETURN MDSYS.SDO_GEOMETRY(2001, c_srid, MDSYS.SDO_POINT_TYPE(p_laenge, p_breite, NULL), NULL, NULL);
  END punkt;

  FUNCTION abstand(p_a MDSYS.SDO_GEOMETRY, p_b MDSYS.SDO_GEOMETRY) RETURN NUMBER IS
  BEGIN
    RETURN SDO_GEOM.SDO_DISTANCE(p_a, p_b, c_toleranz, 'unit=M');
  END abstand;

  -- Parameter fuer SDO_WITHIN_DISTANCE
  FUNCTION abstand_text(p_meter NUMBER) RETURN VARCHAR2 IS
  BEGIN
    IF p_meter IS NULL OR p_meter <= 0 OR p_meter > 2.1E7 THEN
      RAISE_APPLICATION_ERROR(-20844, 'KA_RAUM: Abstand ' || NVL(als_text(p_meter), '(leer)') ||
                                      ' m ungueltig (groesser als 0, hoechstens 21 000 km)');
    END IF;
    RETURN 'distance=' || als_text(p_meter) || ' unit=M';
  END abstand_text;

  FUNCTION medium_id_von(p_kennung VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    SELECT k.medium_id INTO l_id FROM ka_medium k WHERE k.kennung = UPPER(TRIM(p_kennung));
    RETURN l_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20840, 'KA_RAUM: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
  END medium_id_von;

  -- Position eines Mediums (fuer die Suchen)
  FUNCTION position_von(p_medium_id NUMBER, p_kennung VARCHAR2) RETURN MDSYS.SDO_GEOMETRY IS
    l_g MDSYS.SDO_GEOMETRY;
  BEGIN
    SELECT p.punkt INTO l_g FROM ka_position p WHERE p.medium_id = p_medium_id;
    RETURN l_g;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20841, 'KA_RAUM: ' || UPPER(TRIM(p_kennung)) || ' hat keine Position' ||
                                      ' (keine in der Datei oder Metadaten nicht gelesen: ka_meta.nachholen)');
  END position_von;

  -- -------------------------------------------------------- Suchen

  FUNCTION zeile(r c_umkreis%ROWTYPE) RETURN t_treffer IS
    t t_treffer;
  BEGIN
    t.kennung   := r.kennung;
    t.art       := r.art;
    t.titel     := r.titel;
    t.ort       := r.ort;
    t.quelle    := r.quelle;
    t.breite    := r.breite;
    t.laenge    := r.laenge;
    t.abstand_m := r.abstand_m;
    t.strecke_m := r.strecke_m;
    RETURN t;
  END zeile;

  FUNCTION umkreis(p_breite NUMBER, p_laenge NUMBER, p_meter NUMBER) RETURN t_trefferliste PIPELINED IS
    l_abstand VARCHAR2(100) := abstand_text(p_meter);
  BEGIN
    IF NOT NVL(ist_ort(p_breite, p_laenge), FALSE) THEN
      RAISE_APPLICATION_ERROR(-20844, 'KA_RAUM: Breite ' || NVL(als_text(p_breite), '(leer)') || ', Laenge ' ||
                                      NVL(als_text(p_laenge), '(leer)') || ' ungueltig');
    END IF;
    FOR r IN c_umkreis(punkt(p_breite, p_laenge), l_abstand, NULL) LOOP
      PIPE ROW(zeile(r));
    END LOOP;
    RETURN;
  END umkreis;

  FUNCTION umkreis_ort(p_ort VARCHAR2, p_meter NUMBER) RETURN t_trefferliste PIPELINED IS
    l_abstand VARCHAR2(100) := abstand_text(p_meter);
    l_g       MDSYS.SDO_GEOMETRY;
  BEGIN
    BEGIN
      SELECT o.geometrie INTO l_g FROM ka_ort o WHERE o.kuerzel = UPPER(TRIM(p_ort));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_g := NULL;
    END;
    IF l_g IS NULL THEN
      RAISE_APPLICATION_ERROR(-20842, 'KA_RAUM: Ort ' || NVL(p_ort, '(leer)') || ' gibt es nicht oder hat keine Geometrie');
    END IF;
    FOR r IN c_umkreis(l_g, l_abstand, NULL) LOOP
      PIPE ROW(zeile(r));
    END LOOP;
    RETURN;
  END umkreis_ort;

  FUNCTION umkreis_medium(p_kennung VARCHAR2, p_meter NUMBER) RETURN t_trefferliste PIPELINED IS
    l_abstand VARCHAR2(100) := abstand_text(p_meter);
    l_id      NUMBER := medium_id_von(p_kennung);
  BEGIN
    FOR r IN c_umkreis(position_von(l_id, p_kennung), l_abstand, l_id) LOOP
      PIPE ROW(zeile(r));
    END LOOP;
    RETURN;
  END umkreis_medium;

  FUNCTION naechste(p_kennung VARCHAR2, p_anzahl NUMBER DEFAULT 5) RETURN t_trefferliste PIPELINED IS
    l_id  NUMBER := medium_id_von(p_kennung);
    l_ref MDSYS.SDO_GEOMETRY;
    t     t_treffer;
  BEGIN
    IF p_anzahl IS NULL OR p_anzahl < 1 OR p_anzahl > 1000 OR p_anzahl <> TRUNC(p_anzahl) THEN
      RAISE_APPLICATION_ERROR(-20844, 'KA_RAUM: Anzahl ' || NVL(als_text(p_anzahl), '(leer)') ||
                                      ' ungueltig (1 bis 1000)');
    END IF;
    l_ref := position_von(l_id, p_kennung);
    -- SDO_NN liefert das Medium selbst mit Abstand 0: ausgeschlossen. Mit
    -- sdo_batch_size holt der Operator nach, bis die Abfrage genug hat. Ohne
    -- unit im Parameter: "sdo_batch_size=10 unit=M" weist 21c mit ORA-13207
    -- (INVALID UNITS) ab. Den Abstand rechnet SDO_DISTANCE in Metern wie bei
    -- umkreis und entlang, nicht SDO_NN_DISTANCE (die darf auf der Kugel rechnen)
    FOR r IN (SELECT /*+ INDEX(p ka_position_sx) */
                     m.kennung, m.art, m.titel, o.kuerzel AS ort, p.quelle, p.breite, p.laenge,
                     ROUND(SDO_GEOM.SDO_DISTANCE(p.punkt, l_ref, c_toleranz, 'unit=M'), 2) AS abstand_m
                FROM ka_position p
                JOIN ka_medium m   ON m.medium_id = p.medium_id
                LEFT JOIN ka_ort o ON o.ort_id    = m.ort_id
               WHERE SDO_NN(p.punkt, l_ref, 'sdo_batch_size=10') = 'TRUE'
                 AND p.medium_id <> l_id
               ORDER BY abstand_m, m.kennung
               FETCH FIRST p_anzahl ROWS ONLY) LOOP
      t.kennung   := r.kennung;
      t.art       := r.art;
      t.titel     := r.titel;
      t.ort       := r.ort;
      t.quelle    := r.quelle;
      t.breite    := r.breite;
      t.laenge    := r.laenge;
      t.abstand_m := r.abstand_m;
      t.strecke_m := NULL;
      PIPE ROW(t);
    END LOOP;
    RETURN;
  END naechste;

  FUNCTION entlang(p_kennung VARCHAR2, p_meter NUMBER DEFAULT 500) RETURN t_trefferliste PIPELINED IS
    l_abstand VARCHAR2(100) := abstand_text(p_meter);
    l_id      NUMBER := medium_id_von(p_kennung);
    l_n       PLS_INTEGER;
    t         t_treffer;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM ka_spur s WHERE s.medium_id = l_id AND s.linie IS NOT NULL;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20843, 'KA_RAUM: ' || UPPER(TRIM(p_kennung)) || ' hat keine Spur' ||
                                      ' (kein GPX-Dokument oder nicht gelesen: ka_meta.lesen)');
    END IF;
    FOR s IN (SELECT x.spur_id, x.linie FROM ka_spur x
               WHERE x.medium_id = l_id AND x.linie IS NOT NULL ORDER BY x.nr) LOOP
      FOR r IN (SELECT m.kennung, m.art, m.titel, o.kuerzel AS ort, p.quelle, p.breite, p.laenge,
                       ROUND(SDO_GEOM.SDO_DISTANCE(p.punkt, s.linie, c_toleranz, 'unit=M'), 2) AS abstand_m,
                       (SELECT q.strecke_m
                          FROM ka_spurpunkt q
                         WHERE q.spur_id = s.spur_id
                         ORDER BY SDO_GEOM.SDO_DISTANCE(q.punkt, p.punkt, c_toleranz, 'unit=M'), q.nr
                         FETCH FIRST 1 ROWS ONLY) AS strecke_m
                  FROM ka_position p
                  JOIN ka_medium m   ON m.medium_id = p.medium_id
                  LEFT JOIN ka_ort o ON o.ort_id    = m.ort_id
                 WHERE SDO_WITHIN_DISTANCE(p.punkt, s.linie, l_abstand) = 'TRUE'
                   AND p.medium_id <> l_id
                 ORDER BY strecke_m, abstand_m, m.kennung) LOOP
        t.kennung   := r.kennung;
        t.art       := r.art;
        t.titel     := r.titel;
        t.ort       := r.ort;
        t.quelle    := r.quelle;
        t.breite    := r.breite;
        t.laenge    := r.laenge;
        t.abstand_m := r.abstand_m;
        t.strecke_m := r.strecke_m;
        PIPE ROW(t);
      END LOOP;
    END LOOP;
    RETURN;
  END entlang;

  -- ------------------------------------------------- Metadaten und Indizes

  PROCEDURE einrichten IS
    l_n PLS_INTEGER;

    PROCEDURE metadaten(p_tabelle VARCHAR2, p_spalte VARCHAR2) IS
    BEGIN
      SELECT COUNT(*) INTO l_n
        FROM user_sdo_geom_metadata
       WHERE table_name = p_tabelle AND column_name = p_spalte;
      IF l_n = 0 THEN
        INSERT INTO user_sdo_geom_metadata (table_name, column_name, diminfo, srid)
        VALUES (p_tabelle, p_spalte,
                MDSYS.SDO_DIM_ARRAY(MDSYS.SDO_DIM_ELEMENT('Longitude', -180, 180, c_toleranz),
                                    MDSYS.SDO_DIM_ELEMENT('Latitude', -90, 90, c_toleranz)),
                c_srid);
        DBMS_OUTPUT.PUT_LINE('  Spatial-Metadaten ' || p_tabelle || '.' || p_spalte || ' (8307, 0.05 m)');
      END IF;
      -- landen sie bei ORD_DEMO? (USER_SDO_GEOM_METADATA haengt am Schema der Sitzung)
      SELECT COUNT(*) INTO l_n
        FROM all_sdo_geom_metadata
       WHERE owner = 'ORD_DEMO' AND table_name = p_tabelle AND column_name = p_spalte;
      IF l_n = 0 THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20845, 'KA_RAUM: Spatial-Metadaten fuer ' || p_tabelle || ' sind nicht bei' ||
                                        ' ORD_DEMO eingetragen - ka_raum.einrichten als ORD_DEMO aufrufen');
      END IF;
    END metadaten;

    PROCEDURE index_(p_name VARCHAR2, p_tabelle VARCHAR2, p_spalte VARCHAR2, p_gtype VARCHAR2) IS
    BEGIN
      SELECT COUNT(*) INTO l_n FROM user_indexes WHERE index_name = p_name;
      IF l_n = 0 THEN
        EXECUTE IMMEDIATE 'CREATE INDEX ' || p_name || ' ON ' || p_tabelle || ' (' || p_spalte || ')' ||
                          ' INDEXTYPE IS MDSYS.SPATIAL_INDEX_V2' ||
                          CASE WHEN p_gtype IS NOT NULL THEN ' PARAMETERS (''layer_gtype=' || p_gtype || ''')' END;
        DBMS_OUTPUT.PUT_LINE('  Spatial-Index ' || p_name || CASE WHEN p_gtype IS NOT NULL THEN ' (' || p_gtype || ')' END);
      END IF;
    END index_;
  BEGIN
    metadaten('KA_ORT', 'GEOMETRIE');
    metadaten('KA_POSITION', 'PUNKT');
    metadaten('KA_SPUR', 'LINIE');
    metadaten('KA_SPURPUNKT', 'PUNKT');
    COMMIT;
    index_('KA_ORT_SX', 'KA_ORT', 'GEOMETRIE', 'POINT');
    index_('KA_POSITION_SX', 'KA_POSITION', 'PUNKT', 'POINT');
    index_('KA_SPUR_SX', 'KA_SPUR', 'LINIE', NULL);
    index_('KA_SPURPUNKT_SX', 'KA_SPURPUNKT', 'PUNKT', 'POINT');
  END einrichten;

  -- ------------------------------------------------------------ Position

  -- Position aus EXIF (Grad, typisiert gespeichert)
  PROCEDURE exif_lesen(p_exif XMLTYPE, p_breite OUT NUMBER, p_laenge OUT NUMBER, p_hoehe OUT NUMBER) IS
    l_brr VARCHAR2(100);
    l_lar VARCHAR2(100);
    l_hor VARCHAR2(100);
  BEGIN
    SELECT g.br, g.brr, g.la, g.lar, g.ho, g.hor
      INTO p_breite, l_brr, p_laenge, l_lar, p_hoehe, l_hor
      FROM XMLTABLE(XMLNAMESPACES(DEFAULT 'http://xmlns.oracle.com/ord/meta/exif'),
                    '/exifMetadata/GpsIfd' PASSING p_exif
                    COLUMNS br  NUMBER        PATH 'GPSLatitude',
                            brr VARCHAR2(100) PATH 'GPSLatitudeRef',
                            la  NUMBER        PATH 'GPSLongitude',
                            lar VARCHAR2(100) PATH 'GPSLongitudeRef',
                            ho  NUMBER        PATH 'GPSAltitude',
                            hor VARCHAR2(100) PATH 'GPSAltitudeRef') g;
    IF l_brr LIKE 'South%' THEN
      p_breite := -p_breite;
    END IF;
    IF l_lar LIKE 'West%' THEN
      p_laenge := -p_laenge;
    END IF;
    IF l_hor = 'Sea level reference' THEN   -- unter dem Meeresspiegel
      p_hoehe := -p_hoehe;
    END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_breite := NULL;
      p_laenge := NULL;
      p_hoehe  := NULL;
  END exif_lesen;

  -- Position aus XMP (Text im RDF, Element oder Attribut)
  PROCEDURE xmp_lesen(p_xmp XMLTYPE, p_breite OUT NUMBER, p_laenge OUT NUMBER, p_roh OUT VARCHAR2) IS
    l_br VARCHAR2(200);
    l_la VARCHAR2(200);
  BEGIN
    SELECT XMLCAST(XMLQUERY('declare namespace exif = "http://ns.adobe.com/exif/1.0/";
                             substring(string((//exif:GPSLatitude | //@exif:GPSLatitude)[1]), 1, 100)'
                            PASSING p_xmp RETURNING CONTENT) AS VARCHAR2(200)),
           XMLCAST(XMLQUERY('declare namespace exif = "http://ns.adobe.com/exif/1.0/";
                             substring(string((//exif:GPSLongitude | //@exif:GPSLongitude)[1]), 1, 100)'
                            PASSING p_xmp RETURNING CONTENT) AS VARCHAR2(200))
      INTO l_br, l_la
      FROM dual;
    p_breite := xmp_grad(l_br);
    p_laenge := xmp_grad(l_la);
    IF l_br IS NOT NULL OR l_la IS NOT NULL THEN
      p_roh := l_br || ' ' || l_la;
    END IF;
  END xmp_lesen;

  -- Position aus dem comments-XML (urn:ordx:medium:1): erster Block mit den
  -- Feldern breite und laenge
  PROCEDURE medium_lesen(p_medium XMLTYPE, p_breite OUT NUMBER, p_laenge OUT NUMBER, p_quelle OUT VARCHAR2) IS
    l_t VARCHAR2(800);
    l_1 PLS_INTEGER;
    l_2 PLS_INTEGER;
  BEGIN
    SELECT XMLCAST(XMLQUERY('declare default element namespace "urn:ordx:medium:1";
                             let $b := (/medium/metadaten[feld[@name = "breite"] and feld[@name = "laenge"]])[1]
                             return if (empty($b)) then ""
                                    else concat(substring(string($b/@quelle), 1, 60), "|",
                                                substring(string(($b/feld[@name = "breite"])[1]), 1, 60), "|",
                                                substring(string(($b/feld[@name = "laenge"])[1]), 1, 60))'
                            PASSING p_medium RETURNING CONTENT) AS VARCHAR2(800))
      INTO l_t
      FROM dual;
    l_1 := INSTR(l_t, '|');
    l_2 := INSTR(l_t, '|', l_1 + 1);
    IF l_1 > 1 AND l_2 > l_1 THEN
      p_quelle := SUBSTR(l_t, 1, l_1 - 1);
      p_breite := zahl(SUBSTR(l_t, l_1 + 1, l_2 - l_1 - 1));
      p_laenge := zahl(SUBSTR(l_t, l_2 + 1));
    END IF;
  END medium_lesen;

  PROCEDURE position_rechnen(p_medium_id NUMBER, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2) IS
    l_exif    XMLTYPE;
    l_xmp     XMLTYPE;
    l_medium  XMLTYPE;
    e_br      NUMBER;
    e_la      NUMBER;
    e_ho      NUMBER;
    x_br      NUMBER;
    x_la      NUMBER;
    x_roh     VARCHAR2(400);
    m_br      NUMBER;
    m_la      NUMBER;
    m_quelle  VARCHAR2(60);
    l_quelle  VARCHAR2(10);
    l_br      NUMBER;
    l_la      NUMBER;
    l_ho      NUMBER;
    l_abw     NUMBER;
    l_hinweis VARCHAR2(1000);
    l_punkt   MDSYS.SDO_GEOMETRY;
  BEGIN
    DELETE FROM ka_position WHERE medium_id = p_medium_id;
    BEGIN
      SELECT x.exif, x.xmp, x.medium INTO l_exif, l_xmp, l_medium
        FROM ka_metadaten x WHERE x.medium_id = p_medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        p_meldung := 'keine Position (Metadaten nicht gelesen)';
        RETURN;
    END;

    IF l_exif IS NOT NULL THEN
      exif_lesen(l_exif, e_br, e_la, e_ho);
      IF e_br IS NOT NULL AND e_la IS NOT NULL AND NOT NVL(ist_ort(e_br, e_la), FALSE) THEN
        dazu(p_warnung, 'GPS im EXIF ausserhalb der Erde: ' || als_text(e_br) || ' ' || als_text(e_la));
        e_br := NULL;
      END IF;
    END IF;
    IF l_xmp IS NOT NULL THEN
      xmp_lesen(l_xmp, x_br, x_la, x_roh);
      IF x_roh IS NOT NULL AND (x_br IS NULL OR x_la IS NULL OR NOT NVL(ist_ort(x_br, x_la), FALSE)) THEN
        dazu(p_warnung, 'GPS im XMP nicht lesbar: ' || SUBSTR(x_roh, 1, 200));
        x_br := NULL;
      END IF;
    END IF;
    IF l_medium IS NOT NULL THEN
      medium_lesen(l_medium, m_br, m_la, m_quelle);
      IF m_quelle IS NOT NULL AND (m_br IS NULL OR m_la IS NULL OR NOT NVL(ist_ort(m_br, m_la), FALSE)) THEN
        dazu(p_warnung, 'Position in ' || m_quelle || ' nicht lesbar');
        m_br := NULL;
      END IF;
    END IF;

    IF e_br IS NOT NULL AND e_la IS NOT NULL THEN
      l_quelle := 'EXIF';
      l_br := e_br;
      l_la := e_la;
      l_ho := e_ho;
      IF x_br IS NOT NULL AND x_la IS NOT NULL THEN
        l_abw := ROUND(abstand(punkt(e_br, e_la), punkt(x_br, x_la)), 2);
        IF l_abw >= c_hinweis_m THEN
          l_hinweis := 'EXIF und XMP liegen ' || als_text(ROUND(l_abw)) || ' m auseinander; EXIF gilt';
        END IF;
      END IF;
    ELSIF x_br IS NOT NULL AND x_la IS NOT NULL THEN
      l_quelle := 'XMP';
      l_br := x_br;
      l_la := x_la;
    ELSIF m_br IS NOT NULL AND m_la IS NOT NULL THEN
      l_quelle := CASE WHEN m_quelle LIKE 'QT%' OR m_quelle LIKE 'MP4%' THEN 'QUICKTIME'
                       WHEN m_quelle LIKE 'AU%' THEN 'AU' END;
      IF l_quelle IS NULL THEN
        dazu(p_warnung, 'Position in ' || m_quelle || ' - diese Quelle kennt KA_POSITION nicht');
      END IF;
      l_br := m_br;
      l_la := m_la;
    END IF;

    IF l_quelle IS NULL THEN
      p_meldung := 'keine Position';
      RETURN;
    END IF;
    l_punkt := punkt(l_br, l_la);   -- private Funktionen nicht in SQL (PLS-00231)
    INSERT INTO ka_position (medium_id, punkt, quelle, breite, laenge, hoehe, abweichung_m, hinweis)
    VALUES (p_medium_id, l_punkt, l_quelle, l_br, l_la, l_ho, l_abw, l_hinweis);
    p_meldung := 'Position ' || l_quelle || ' ' || als_text(ROUND(l_br, 6)) || ' ' || als_text(ROUND(l_la, 6)) ||
                 CASE WHEN l_abw IS NOT NULL THEN ' (XMP ' || als_text(l_abw) || ' m daneben)' END;
    IF l_hinweis IS NOT NULL THEN
      dazu(p_warnung, l_hinweis);
    END IF;
  END position_rechnen;

  -- --------------------------------------------------------------- Spur

  FUNCTION ist_gpx(p_medium_id NUMBER) RETURN BOOLEAN IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM ka_medium m
      LEFT JOIN ka_dokument d ON d.medium_id = m.medium_id
     WHERE m.medium_id = p_medium_id
       AND m.art = 'DOKUMENT'
       AND (UPPER(d.dokument.format) = 'GPX'
            OR LOWER(d.dokument.mimeType) = 'application/gpx+xml'
            OR LOWER(m.dateiname) LIKE '%.gpx');
    RETURN l_n > 0;
  END ist_gpx;

  PROCEDURE leeren(p_medium_id NUMBER) IS
  BEGIN
    DELETE FROM ka_position  WHERE medium_id = p_medium_id;
    DELETE FROM ka_spurpunkt WHERE medium_id = p_medium_id;
    DELETE FROM ka_spur      WHERE medium_id = p_medium_id;
  END leeren;

  -- Rohpunkte pruefen: ungueltige zaehlen, gueltige als t_punkte
  FUNCTION punkte_aus(p_roh t_rohliste, p_ungueltig IN OUT PLS_INTEGER, p_ohne_zeit IN OUT PLS_INTEGER)
    RETURN t_punkte IS
    l_p t_punkte := t_punkte();
    l_x t_punkt;
  BEGIN
    FOR i IN 1 .. p_roh.COUNT LOOP
      l_x.breite := zahl(p_roh(i).lat);
      l_x.laenge := zahl(p_roh(i).lon);
      l_x.hoehe  := zahl(p_roh(i).ele);
      l_x.zeit   := zeit(p_roh(i).zeit);
      l_x.name   := p_roh(i).name;
      IF l_x.breite IS NULL OR l_x.laenge IS NULL OR NOT NVL(ist_ort(l_x.breite, l_x.laenge), FALSE) THEN
        p_ungueltig := p_ungueltig + 1;
      ELSE
        IF l_x.zeit IS NULL AND p_roh(i).zeit IS NOT NULL THEN
          p_ohne_zeit := p_ohne_zeit + 1;
        END IF;
        l_p.EXTEND;
        l_p(l_p.COUNT) := l_x;
      END IF;
    END LOOP;
    RETURN l_p;
  END punkte_aus;

  PROCEDURE spur_lesen(p_medium_id NUMBER, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2) IS
    l_lob       BLOB;
    l_x         XMLTYPE;
    l_roh       t_rohliste;
    l_p         t_punkte;
    l_ord       MDSYS.SDO_ORDINATE_ARRAY;
    l_linie     MDSYS.SDO_GEOMETRY;
    l_vorher    MDSYS.SDO_GEOMETRY;
    l_jetzt     MDSYS.SDO_GEOMETRY;
    l_spur_id   NUMBER;
    l_strecke   NUMBER;
    l_laenge    NUMBER;
    l_beginn    TIMESTAMP WITH TIME ZONE;
    l_ende      TIMESTAMP WITH TIME ZONE;
    l_nr        PLS_INTEGER := 0;
    l_spuren    PLS_INTEGER := 0;
    l_punkte    PLS_INTEGER := 0;
    l_wege      PLS_INTEGER := 0;
    l_ungueltig PLS_INTEGER;
    l_ohne_zeit PLS_INTEGER;
    l_hinweis   VARCHAR2(4000);
    l_text      VARCHAR2(4000);
    l_name      VARCHAR2(200);
    l_typ       VARCHAR2(100);
    l_anzahl    PLS_INTEGER;
  BEGIN
    leeren(p_medium_id);
    BEGIN
      SELECT d.dokument.source.localData INTO l_lob FROM ka_dokument d WHERE d.medium_id = p_medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_lob := NULL;
    END;
    IF l_lob IS NULL OR DBMS_LOB.GETLENGTH(l_lob) = 0 THEN
      p_meldung := 'GPX ohne Inhalt';
      p_warnung := p_meldung;
      RETURN;
    END IF;
    BEGIN
      l_x := XMLTYPE(l_lob, NLS_CHARSET_ID('AL32UTF8'));
    EXCEPTION
      WHEN OTHERS THEN
        p_meldung := 'GPX nicht lesbar: ' || SUBSTR(SQLERRM, 1, 300);
        p_warnung := p_meldung;
        RETURN;
    END;
    IF l_x.getRootElement() <> 'gpx' THEN
      p_meldung := 'kein GPX (Wurzel ' || l_x.getRootElement() || ')';
      p_warnung := p_meldung;
      RETURN;
    END IF;

    -- Spuren (GPX 1.0 und 1.1: Namen ohne Namensraum), alle Segmente einer
    -- Spur zusammen
    FOR t IN (SELECT x.nr, x.name, x.typ, x.trk
                FROM XMLTABLE('/*[local-name() = "gpx"]/*[local-name() = "trk"]' PASSING l_x
                       COLUMNS nr   FOR ORDINALITY,
                               name VARCHAR2(800) PATH 'substring(string((*[local-name() = "name"])[1]), 1, 200)',
                               typ  VARCHAR2(400) PATH 'substring(string((*[local-name() = "type"])[1]), 1, 100)',
                               trk  XMLTYPE       PATH '.') x
               ORDER BY x.nr) LOOP
      SELECT p.lat, p.lon, p.ele, p.zeit, NULL
        BULK COLLECT INTO l_roh
        FROM XMLTABLE('/*/*[local-name() = "trkseg"]/*[local-name() = "trkpt"]' PASSING t.trk
               COLUMNS nr   FOR ORDINALITY,
                       lat  VARCHAR2(60) PATH 'substring(string(@lat), 1, 60)',
                       lon  VARCHAR2(60) PATH 'substring(string(@lon), 1, 60)',
                       ele  VARCHAR2(60) PATH 'substring(string((*[local-name() = "ele"])[1]), 1, 60)',
                       zeit VARCHAR2(60) PATH 'substring(string((*[local-name() = "time"])[1]), 1, 60)') p
       ORDER BY p.nr;
      l_ungueltig := 0;
      l_ohne_zeit := 0;
      l_p := punkte_aus(l_roh, l_ungueltig, l_ohne_zeit);
      l_hinweis := NULL;
      IF l_ungueltig > 0 THEN
        dazu(l_hinweis, l_ungueltig || ' Punkte ohne gueltige Koordinaten ausgelassen');
      END IF;
      IF l_ohne_zeit > 0 THEN
        dazu(l_hinweis, l_ohne_zeit || ' Zeiten ungueltig (ohne Zeit uebernommen)');
      END IF;

      -- Linie (zwei gleiche Punkte hintereinander nur einmal) und Strecke
      l_ord := MDSYS.SDO_ORDINATE_ARRAY();
      l_beginn := NULL;
      l_ende := NULL;
      FOR i IN 1 .. l_p.COUNT LOOP
        IF i = 1 OR l_p(i).breite <> l_p(i - 1).breite OR l_p(i).laenge <> l_p(i - 1).laenge THEN
          l_ord.EXTEND(2);
          l_ord(l_ord.COUNT - 1) := l_p(i).laenge;
          l_ord(l_ord.COUNT)     := l_p(i).breite;
        END IF;
        IF l_p(i).zeit IS NOT NULL THEN
          IF l_beginn IS NULL OR l_p(i).zeit < l_beginn THEN
            l_beginn := l_p(i).zeit;
          END IF;
          IF l_ende IS NULL OR l_p(i).zeit > l_ende THEN
            l_ende := l_p(i).zeit;
          END IF;
        END IF;
      END LOOP;
      IF l_ord.COUNT >= 4 THEN
        l_linie  := MDSYS.SDO_GEOMETRY(2002, c_srid, NULL, MDSYS.SDO_ELEM_INFO_ARRAY(1, 2, 1), l_ord);
        l_laenge := ROUND(SDO_GEOM.SDO_LENGTH(l_linie, c_toleranz, 'unit=M'), 1);
      ELSE
        l_linie  := NULL;
        l_laenge := NULL;
        dazu(l_hinweis, 'weniger als zwei verschiedene Punkte - keine Linie');
      END IF;

      l_spur_id := ka_spur_seq.NEXTVAL;
      l_name    := kurz(t.name, 200);
      l_typ     := kurz(t.typ, 100);
      l_anzahl  := l_p.COUNT;   -- Methoden einer Sammlung nicht in SQL (ORA-00984)
      INSERT INTO ka_spur (spur_id, medium_id, nr, name, typ, linie, punkte, laenge_m, beginn, ende, hinweis)
      VALUES (l_spur_id, p_medium_id, t.nr, l_name, l_typ, l_linie, l_anzahl, l_laenge,
              l_beginn, l_ende, l_hinweis);
      l_strecke := 0;
      l_vorher  := NULL;
      FOR i IN 1 .. l_p.COUNT LOOP
        l_jetzt := punkt(l_p(i).breite, l_p(i).laenge);
        IF l_vorher IS NOT NULL THEN
          l_strecke := l_strecke + abstand(l_vorher, l_jetzt);
        END IF;
        l_nr := l_nr + 1;
        INSERT INTO ka_spurpunkt (medium_id, art, nr, spur_id, punkt, hoehe, zeit, name, strecke_m)
        VALUES (p_medium_id, 'SPUR', l_nr, l_spur_id, l_jetzt, l_p(i).hoehe, l_p(i).zeit, NULL,
                ROUND(l_strecke, 1));
        l_vorher := l_jetzt;
      END LOOP;
      l_spuren := l_spuren + 1;
      l_punkte := l_punkte + l_p.COUNT;
      dazu(l_text, 'Spur ' || t.nr || CASE WHEN t.name IS NOT NULL THEN ' "' || SUBSTR(t.name, 1, 60) || '"' END || ': ' ||
                   l_p.COUNT || ' Punkte' ||
                   CASE WHEN l_laenge IS NOT NULL THEN ', ' || als_text(l_laenge) || ' m' END);
      IF l_hinweis IS NOT NULL THEN
        dazu(p_warnung, 'Spur ' || t.nr || ': ' || l_hinweis);
      END IF;
    END LOOP;

    -- Wegpunkte
    SELECT w.lat, w.lon, w.ele, w.zeit, w.name
      BULK COLLECT INTO l_roh
      FROM XMLTABLE('/*[local-name() = "gpx"]/*[local-name() = "wpt"]' PASSING l_x
             COLUMNS nr   FOR ORDINALITY,
                     lat  VARCHAR2(60)  PATH 'substring(string(@lat), 1, 60)',
                     lon  VARCHAR2(60)  PATH 'substring(string(@lon), 1, 60)',
                     ele  VARCHAR2(60)  PATH 'substring(string((*[local-name() = "ele"])[1]), 1, 60)',
                     zeit VARCHAR2(60)  PATH 'substring(string((*[local-name() = "time"])[1]), 1, 60)',
                     name VARCHAR2(800) PATH 'substring(string((*[local-name() = "name"])[1]), 1, 200)') w
     ORDER BY w.nr;
    l_ungueltig := 0;
    l_ohne_zeit := 0;
    l_p := punkte_aus(l_roh, l_ungueltig, l_ohne_zeit);
    FOR i IN 1 .. l_p.COUNT LOOP
      l_jetzt := punkt(l_p(i).breite, l_p(i).laenge);
      l_name  := kurz(l_p(i).name, 200);
      INSERT INTO ka_spurpunkt (medium_id, art, nr, spur_id, punkt, hoehe, zeit, name, strecke_m)
      VALUES (p_medium_id, 'WEGPUNKT', i, NULL, l_jetzt, l_p(i).hoehe, l_p(i).zeit, l_name, NULL);
    END LOOP;
    l_wege := l_p.COUNT;
    IF l_ungueltig > 0 THEN
      dazu(p_warnung, l_ungueltig || ' Wegpunkte ohne gueltige Koordinaten ausgelassen');
    END IF;

    IF l_spuren = 0 AND l_wege = 0 THEN
      p_meldung := 'GPX ohne Spur und Wegpunkte';
    ELSE
      p_meldung := kurz(NVL(l_text, 'keine Spur') || ', ' || l_wege || ' Wegpunkte', 2000);
    END IF;
  END spur_lesen;

  -- ----------------------------------------------------------- nachrechnen

  PROCEDURE nachrechnen IS
    l_meldung VARCHAR2(4000);
    l_warnung VARCHAR2(4000);
    l_pos     PLS_INTEGER := 0;
    l_spuren  PLS_INTEGER := 0;
    l_warn    PLS_INTEGER := 0;
    l_fehler  PLS_INTEGER := 0;
  BEGIN
    FOR m IN (SELECT k.medium_id, k.kennung
                FROM ka_medium k
               WHERE EXISTS (SELECT 1 FROM ka_metadaten x WHERE x.medium_id = k.medium_id)
               ORDER BY k.kennung) LOOP
      BEGIN
        position_rechnen(m.medium_id, l_meldung, l_warnung);
        IF ist_gpx(m.medium_id) THEN
          spur_lesen(m.medium_id, l_meldung, l_warnung);
          l_spuren := l_spuren + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(m.kennung, 9) || 'SPUR      ' || l_meldung);
        ELSIF l_meldung LIKE 'Position%' THEN
          l_pos := l_pos + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(m.kennung, 9) || 'POSITION  ' || l_meldung);
        END IF;
        IF l_warnung IS NOT NULL THEN
          l_warn := l_warn + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(m.kennung, 9) || 'WARNUNG   ' || SUBSTR(l_warnung, 1, 300));
        END IF;
        COMMIT;
      EXCEPTION
        WHEN OTHERS THEN
          ROLLBACK;
          l_fehler := l_fehler + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(m.kennung, 9) || 'FEHLER    ' || SUBSTR(SQLERRM, 1, 300));
      END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE('KA_RAUM: ' || l_pos || ' Positionen, ' || l_spuren || ' GPX-Dokumente, ' ||
                         l_warn || ' mit Warnung, ' || l_fehler || ' Fehler');
  END nachrechnen;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '7b';
  END stand;

END ka_raum;
/

-- Spatial-Metadaten und Indizes. Das Paket laeuft mit den Rechten von
-- ORD_DEMO; landen die Metadaten trotzdem nicht dort (ORA-20845), holt
-- @install/metadaten.sql als ORD_DEMO das nach
BEGIN
  ka_raum.einrichten;
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  HINWEIS: ' || SQLERRM);
    DBMS_OUTPUT.PUT_LINE('  -> als ORD_DEMO: EXEC ka_raum.einrichten  (macht auch @install/metadaten.sql)');
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
