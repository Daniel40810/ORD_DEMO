-- ===========================================================================
-- ORD_DEMO - Stufe 7b / 103: Selbsttest Metadaten im Archiv (als ORD_DEMO)
--
-- Prueft KA_METADATEN, KA_POSITION, KA_SPUR und KA_SPURPUNKT am geladenen
-- Archiv gegen die Sollwerte des Medien-Generators (manifest.json: "soll",
-- "metadaten", "spur" ab 7b) und gegen den Metadatenlauf der Engine
-- (media/metadaten.json), dazu die Suchen von KA_RAUM und die Fassung des XMP
-- an einer Kopie von B01.
--
-- SCHEMA    Tabellen, Sichten, Sequenz, Pakete gueltig, Stand 7b; Spalten von
--           KA_METADATEN objektrelational an Oracles Schemata bzw. binaer an
--           urn:ordx:medium:1, je ein CHECK XMLIsValid; Spatial-Metadaten
--           (8307, 0,05 m) und vier Spatial-Indizes
-- ABLAGE    jedes Medium mit Inhalt hat eine aktuelle Zeile; jedes Dokument
--           gueltig; Bilder mit denselben Bloecken wie ausserhalb
--           (metadaten.json), ordImageAttributes = Attribute des Bildes; Ton,
--           Film, Dokument mit dem comments-XML; ka_meta.lesen
-- SOLL      jedes Feld der Sollwerte des Generators in den gespeicherten
--           Spalten (Werte typisiert verglichen: Zahl, Zeit)
-- POSITION  Quelle je Medium wie erwartet (EXIF vor XMP, Film, Ton),
--           Fehlerfaelle als INFO; jede Position unter 1 m vom Fundort; EXIF
--           und XMP unter 1 m auseinander; GPX ohne Punkt, mit Linie
-- SPUR      D08 gegen "spur": Name, Punkte, Wegpunkte, Laenge (0,5 %),
--           Beginn, Ende, jede Zeit gueltig, Strecke steigt, Linie gueltig
-- SUCHE     umkreis_ort (30 km um Buesum), umkreis, umkreis_medium, naechste
--           (gleich wie SDO_DISTANCE), entlang (D08); Fehler ORA-20840..20844
-- FASSUNG   Kopie von B01 (hinzufuegen): Schritt METADATEN, Position;
--           xmp_setzen, in_datei (Ableitung METADATEN, neues XMP in der
--           Datei, EXIF gleich), zweite Fassung macht sie veraltet, erneuern,
--           verwerfen; Fehler ORA-20832..20834, ORA-20813
-- REGELN    CHECK XMLIsValid (ORA-02290), binaere Spalte prueft voll,
--           Ableitung METADATEN ohne Fassung (ORA-02290)
-- AUFRAEUMEN die Kopie mit allen Zeilen weg (ON DELETE CASCADE), Medien,
--           Laeufe und Protokoll wie vorher
--
-- KA_LADEN und KA_META schreiben fest. Der Teil beginnt deshalb mit ROLLBACK
-- und raeumt am Ende selbst auf. Ohne geladenes Archiv (kein B01) oder ohne
-- Metadaten (@install/metadaten.sql) entfallen die Archiv-Tests mit INFO.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 103 Selbsttest Stufe 7b: Metadaten, Positionen, Spur, Suche ===
DECLARE
  c_sep      CONSTANT VARCHAR2(1)   := CHR(31);
  c_dir      CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_kopie    CONSTANT VARCHAR2(40)  := 'teil103_b01_kopie.jpg';
  c_exif     CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/exif';
  c_xmp      CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/xmp';
  c_titel    CONSTANT VARCHAR2(100) := 'Leuchtturm Westerheversand im Morgenlicht';
  c_ns_x     CONSTANT VARCHAR2(400) :=
    'declare namespace rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"; '
    || 'declare namespace dc="http://purl.org/dc/elements/1.1/"; ';

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_t0       TIMESTAMP := SYSTIMESTAMP;
  l_manifest CLOB;
  l_soll     CLOB;
  l_text     VARCHAR2(4000);
  l_text2    VARCHAR2(4000);
  l_abw      VARCHAR2(4000);
  l_n        NUMBER;
  l_n2       NUMBER;
  l_n3       NUMBER;
  l_n4       NUMBER;
  l_n5       NUMBER;
  l_xa       XMLTYPE;
  l_xb       XMLTYPE;
  l_archiv   BOOLEAN := FALSE;
  l_meta     BOOLEAN := FALSE;

  -- Zaehlung vorher
  v_medien   NUMBER;
  v_laeufe   NUMBER;
  v_prot     NUMBER;
  v_lauf_max NUMBER;

  -- von diesem Teil angelegt
  k_kopie    VARCHAR2(20);

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
    l_status VARCHAR2(10) := CASE WHEN p_ok THEN 'OK' WHEN NOT p_ok THEN 'FEHLER' ELSE 'INFO' END;
    l_rest   VARCHAR2(3000) :=
      SUBSTR(NVL(REPLACE(REPLACE(p_info, CHR(10), ' '), c_sep, ' '), '-'), 1, 3000);
  BEGIN
    IF p_ok THEN
      l_ok := l_ok + 1;
    ELSIF NOT p_ok THEN
      l_fehl := l_fehl + 1;
    ELSE
      l_info := l_info + 1;
    END IF;
    l_zeilen.EXTEND;
    l_zeilen(l_zeilen.COUNT) :=
      p_bereich || c_sep || p_test || c_sep || l_status || c_sep || l_rest;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 11) || RPAD(p_test, 50) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN ja(a = b) OR (a IS NULL AND b IS NULL);
  END gleich;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF NVL(LENGTH(p_liste), 0) < 2500 THEN
      p_liste := p_liste || CASE WHEN p_liste IS NOT NULL THEN '; ' END || SUBSTR(p_text, 1, 300);
    END IF;
  END dazu;

  FUNCTION zahl_text(p NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p, 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,''');
  END zahl_text;

  -- eine JSON-Datei aus media/ als CLOB (UTF-8)
  FUNCTION json_laden(p_datei VARCHAR2) RETURN CLOB IS
    l_c      CLOB;
    l_ziel_p INTEGER := 1;
    l_quell  INTEGER := 1;
    l_ctx    INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn   INTEGER;
    l_datei  BFILE := BFILENAME(c_dir, p_datei);
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_c, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_c, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel_p, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
    RETURN l_c;
  END json_laden;

  -- Zeit aus dem Manifest ("2026-06-25T05:28:00Z")
  FUNCTION zeit(p_text VARCHAR2) RETURN TIMESTAMP WITH TIME ZONE IS
  BEGIN
    RETURN TO_TIMESTAMP_TZ(REPLACE(p_text, 'Z', ' +00:00'), 'YYYY-MM-DD"T"HH24:MI:SS TZH:TZM');
  END zeit;

  -- erwarteter Fehler: Block muss mit p_nummer werfen (p_nummer NULL: irgendein Fehler)
  PROCEDURE wirft(p_bereich VARCHAR2, p_test VARCHAR2, p_block VARCHAR2, p_nummer PLS_INTEGER) IS
    l_code PLS_INTEGER;
  BEGIN
    EXECUTE IMMEDIATE p_block;
    ROLLBACK;
    melde(p_bereich, p_test || CASE WHEN p_nummer IS NOT NULL THEN ' -> ORA' || p_nummer END, FALSE, 'kein Fehler');
  EXCEPTION
    WHEN OTHERS THEN
      l_code := SQLCODE;
      l_text := SQLERRM;
      ROLLBACK;
      melde(p_bereich, p_test || CASE WHEN p_nummer IS NOT NULL THEN ' -> ORA' || p_nummer END,
            p_nummer IS NULL OR l_code = p_nummer, l_text);
  END wirft;

  -- Kennungen einer Suche, kommagetrennt in der Reihenfolge des Ergebnisses
  FUNCTION treffer(p_sql VARCHAR2) RETURN VARCHAR2 IS
    l VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'SELECT LISTAGG(kennung, '','') WITHIN GROUP (ORDER BY rn) FROM '
                      || '(SELECT ROWNUM AS rn, kennung FROM TABLE(' || p_sql || '))'
      INTO l;
    RETURN l;
  END treffer;

  -- Kennungen mit Position an den Orten (KA_POSITIONEN, Punkte), sortiert,
  -- ohne p_ohne
  FUNCTION an_orten(p_orte VARCHAR2, p_ohne VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
    l VARCHAR2(4000);
  BEGIN
    SELECT LISTAGG(kennung, ',') WITHIN GROUP (ORDER BY kennung) INTO l
      FROM ka_positionen
     WHERE form = 'PUNKT'
       AND INSTR(',' || p_orte || ',', ',' || ort || ',') > 0
       AND kennung <> NVL(p_ohne, '-');
    RETURN l;
  END an_orten;

  -- dieselben Kennungen, sortiert (fuer Mengenvergleiche)
  FUNCTION sortiert(p_liste VARCHAR2) RETURN VARCHAR2 IS
    l VARCHAR2(4000);
  BEGIN
    SELECT LISTAGG(w, ',') WITHIN GROUP (ORDER BY w) INTO l
      FROM (SELECT REGEXP_SUBSTR(p_liste, '[^,]+', 1, LEVEL) AS w FROM dual
            CONNECT BY LEVEL <= REGEXP_COUNT(p_liste, '[^,]+'));
    RETURN l;
  END sortiert;

  -- Wert eines XMP-Titels (dc:title) aus einem Dokument
  FUNCTION titel_von(p_doc XMLTYPE) RETURN VARCHAR2 IS
    l VARCHAR2(4000);
  BEGIN
    IF p_doc IS NULL THEN
      RETURN NULL;
    END IF;
    SELECT XMLCAST(XMLQUERY('declare namespace rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#";
                             declare namespace dc="http://purl.org/dc/elements/1.1/";
                             normalize-space(string((//dc:title//rdf:li)[1]))'
                            PASSING p_doc RETURNING CONTENT) AS VARCHAR2(4000))
      INTO l FROM dual;
    RETURN l;
  END titel_von;

  -- ein Dokument einer Folge von getMetadata nach seinem Wurzelelement
  FUNCTION dok(p_folge SYS.XMLSequenceType, p_wurzel VARCHAR2) RETURN XMLTYPE IS
  BEGIN
    FOR i IN 1 .. p_folge.COUNT LOOP
      IF p_folge(i).getRootElement() = p_wurzel THEN
        RETURN p_folge(i);
      END IF;
    END LOOP;
    RETURN NULL;
  END dok;

  FUNCTION ser(p_doc XMLTYPE) RETURN CLOB IS
  BEGIN
    IF p_doc IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_doc.getClobVal();
  END ser;

  -- alle Zeilen eines Fehlers (SQLERRM gibt bei ORA-19112 und ORA-29902 nur
  -- die erste, der Grund steht darunter)
  FUNCTION fehlertext RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK, 1, 2000);
  END fehlertext;

  -- Text als Zahl ("54.373", "5.4373E+001"); NULL, wenn es keine ist
  FUNCTION als_zahl(p_text VARCHAR2) RETURN NUMBER IS
    l_komma VARCHAR2(1) := SUBSTR(TO_CHAR(0.5, 'FM0D0'), 2, 1);   -- Dezimalzeichen der Sitzung
  BEGIN
    IF p_text IS NULL OR LENGTH(p_text) > 60
       OR NOT REGEXP_LIKE(p_text, '^[+-]?([0-9]+([.][0-9]*)?|[.][0-9]+)([eE][+-]?[0-9]{1,3})?$') THEN
      RETURN NULL;
    END IF;
    RETURN TO_NUMBER(REPLACE(p_text, '.', l_komma));
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END als_zahl;

  -- derselbe Wert? Text ohne ueberzaehlige Leerzeichen, Zahl auf 1E-6
  -- (relativ), Zeit ohne angehaengte Nullen (07:13:00.000000)
  FUNCTION gleicher_wert(p_ist VARCHAR2, p_soll VARCHAR2) RETURN BOOLEAN IS
    c_nullen CONSTANT VARCHAR2(100) :=
      '^([0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2})[.]0+(Z|[+-][0-9]{2}:[0-9]{2})?$';
    l_ist  VARCHAR2(4000) := TRIM(REGEXP_REPLACE(p_ist, '[[:space:]]+', ' '));
    l_soll VARCHAR2(4000) := TRIM(REGEXP_REPLACE(p_soll, '[[:space:]]+', ' '));
    l_a    NUMBER;
    l_b    NUMBER;
  BEGIN
    IF l_ist IS NULL OR l_soll IS NULL THEN
      RETURN l_ist IS NULL AND l_soll IS NULL;
    ELSIF l_ist = l_soll THEN
      RETURN TRUE;
    END IF;
    l_a := als_zahl(l_ist);
    l_b := als_zahl(l_soll);
    IF l_a IS NOT NULL AND l_b IS NOT NULL THEN
      RETURN ABS(l_a - l_b) <= 0.000001 * ABS(l_b) + 0.000000001;
    END IF;
    RETURN ja(REGEXP_REPLACE(l_ist, c_nullen, '\1\2') = REGEXP_REPLACE(l_soll, c_nullen, '\1\2'));
  END gleicher_wert;

  PROCEDURE weg(p_kennung VARCHAR2) IS
  BEGIN
    IF p_kennung IS NOT NULL THEN
      ka_laden.entfernen(p_kennung);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      NULL;
  END weg;

BEGIN
  ROLLBACK;   -- KA_LADEN und KA_META schreiben fest: nichts aus frueheren Teilen mitnehmen
  SELECT COUNT(*) INTO v_medien FROM ka_medium;
  SELECT COUNT(*), NVL(MAX(lauf_id), 0) INTO v_laeufe, v_lauf_max FROM ka_ladelauf;
  SELECT COUNT(*) INTO v_prot FROM ka_ladeprotokoll;
  SELECT COUNT(*) INTO l_n FROM ka_medium WHERE kennung = 'B01' AND status = 'ANALYSIERT';
  l_archiv := l_n > 0;
  SELECT COUNT(*) INTO l_n FROM ka_metadaten;
  l_meta := l_archiv AND l_n > 0;

  -- ============================================================== SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_METADATEN', 'TABLE'), ('KA_POSITION', 'TABLE'),
                                          ('KA_SPUR', 'TABLE'), ('KA_SPURPUNKT', 'TABLE'),
                                          ('KA_SPUR_SEQ', 'SEQUENCE'), ('KA_METADATENSTAND', 'VIEW'),
                                          ('KA_POSITIONEN', 'VIEW'),
                                          ('KA_META', 'PACKAGE'), ('KA_META', 'PACKAGE BODY'),
                                          ('KA_RAUM', 'PACKAGE'), ('KA_RAUM', 'PACKAGE BODY'))
       AND status = 'VALID';
    l_text := 'KA_META ' || ka_meta.stand || ', KA_RAUM ' || ka_raum.stand || ', KA_LADEN ' || ka_laden.stand
              || ', KA_ABLEITEN ' || ka_ableiten.stand;
    melde('SCHEMA', 'Tabellen, Sichten, Pakete gueltig, Stand 7b (KA_LADEN 8a)',
          l_n = 11 AND l_text = 'KA_META 7b, KA_RAUM 7b, KA_LADEN 8a, KA_ABLEITEN 7b',
          l_n || ' von 11 Objekten gueltig, ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Tabellen, Sichten, Pakete gueltig, Stand 7b (KA_LADEN 8a)', FALSE, SQLERRM);
  END;
  BEGIN
    SELECT LISTAGG(column_name || ':' || REGEXP_SUBSTR(storage_type, '^[A-Z]+') || ':' ||
                   REGEXP_SUBSTR(xmlschema, '[^/]+$') || ':' || element_name, ' ')
             WITHIN GROUP (ORDER BY column_name)
      INTO l_text
      FROM user_xml_tab_cols
     WHERE table_name = 'KA_METADATEN';
    melde('SCHEMA', 'KA_METADATEN: 5 objektrelational, MEDIUM binaer',
          gleich(l_text, 'EXIF:OBJECT:exif:exifMetadata IPTC:OBJECT:iptc:iptcMetadata MEDIUM:BINARY:medium-1.xsd:medium '
                         || 'ORDIMAGE:OBJECT:ordimage:ordImageAttributes XMP:OBJECT:xmp:xmpMetadata '
                         || 'XMP_BEARBEITET:OBJECT:xmp:xmpMetadata'), l_text);
    SELECT COUNT(*) INTO l_n
      FROM user_constraints
     WHERE table_name = 'KA_METADATEN' AND constraint_type = 'C'
       AND UPPER(search_condition_vc) LIKE '%XMLISVALID%';
    melde('SCHEMA', 'KA_METADATEN: CHECK XMLIsValid je Spalte', l_n = 5, l_n || ' von 5 Bedingungen');
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'KA_METADATEN: Speicherung der Spalten', FALSE, SQLERRM);
  END;
  BEGIN
    SELECT COUNT(*), LISTAGG(m.table_name || '.' || m.column_name, ', ') WITHIN GROUP (ORDER BY m.table_name)
      INTO l_n, l_text
      FROM user_sdo_geom_metadata m
     WHERE m.srid = 8307
       AND (m.table_name, m.column_name) IN (('KA_ORT', 'GEOMETRIE'), ('KA_POSITION', 'PUNKT'),
                                             ('KA_SPUR', 'LINIE'), ('KA_SPURPUNKT', 'PUNKT'))
       AND (SELECT MAX(d.sdo_tolerance) FROM TABLE(m.diminfo) d) = 0.05;
    SELECT COUNT(*) INTO l_n2
      FROM user_indexes
     WHERE index_name IN ('KA_ORT_SX', 'KA_POSITION_SX', 'KA_SPUR_SX', 'KA_SPURPUNKT_SX')
       AND ityp_name = 'SPATIAL_INDEX_V2' AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
    melde('SCHEMA', 'Spatial: Metadaten (8307, 0,05 m), 4 Indizes V2', l_n = 4 AND l_n2 = 4,
          l_n || ' Metadaten (' || l_text || '), ' || l_n2 || ' von 4 Indizes'
          || CASE WHEN l_n2 < 4 THEN ' - EXEC ka_raum.einrichten' END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Spatial: Metadaten und Indizes', FALSE, SQLERRM);
  END;

  IF NOT l_archiv THEN
    melde('ABLAGE', 'Archiv', NULL, 'B01 nicht geladen - erst @install/laden.sql; Archiv-Tests entfallen');
  ELSIF NOT l_meta THEN
    melde('ABLAGE', 'Archiv', NULL, 'KA_METADATEN leer - erst @install/metadaten.sql; Archiv-Tests entfallen');
  ELSE
    l_manifest := json_laden('manifest.json');

    -- ============================================================ ABLAGE
    BEGIN
      SELECT COUNT(*), COUNT(x.medium_id), SUM(CASE WHEN s.aktuell = 'JA' THEN 1 ELSE 0 END),
             LISTAGG(CASE WHEN x.medium_id IS NULL OR s.aktuell <> 'JA' THEN m.kennung END, ',')
               WITHIN GROUP (ORDER BY m.kennung)
        INTO l_n, l_n2, l_n3, l_text
        FROM ka_medium m
        LEFT JOIN ka_metadaten x      ON x.medium_id = m.medium_id
        LEFT JOIN ka_metadatenstand s ON s.medium_id = m.medium_id
       WHERE m.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER')
         AND EXISTS (SELECT 1 FROM ka_roh r WHERE r.medium_id = m.medium_id);   -- Inhalt geladen
      melde('ABLAGE', 'jedes Medium mit Inhalt: Zeile, aktuell', l_n = l_n2 AND l_n = l_n3,
            l_n || ' Medien mit Inhalt, ' || l_n2 || ' Zeilen, ' || l_n3 || ' aktuell'
            || CASE WHEN l_text IS NOT NULL THEN ' - fehlt/veraltet: ' || SUBSTR(l_text, 1, 300) END);
      SELECT SUM(x.dokumente),
             SUM(CASE WHEN x.ordimage IS NOT NULL AND x.ordimage.isSchemaValid() <> 1 THEN 1 ELSE 0 END
                 + CASE WHEN x.exif IS NOT NULL AND x.exif.isSchemaValid() <> 1 THEN 1 ELSE 0 END
                 + CASE WHEN x.iptc IS NOT NULL AND x.iptc.isSchemaValid() <> 1 THEN 1 ELSE 0 END
                 + CASE WHEN x.xmp IS NOT NULL AND x.xmp.isSchemaValid() <> 1 THEN 1 ELSE 0 END
                 + CASE WHEN x.medium IS NOT NULL AND x.medium.isSchemaValid() <> 1 THEN 1 ELSE 0 END),
             SUM(CASE WHEN x.befunde LIKE '%nicht abgelegt%' THEN 1 ELSE 0 END)
        INTO l_n, l_n2, l_n3
        FROM ka_metadaten x;
      melde('ABLAGE', 'jedes Dokument gueltig, keines ausgelassen', l_n2 = 0 AND l_n3 = 0,
            l_n || ' Dokumente, ' || l_n2 || ' ungueltig, ' || l_n3 || ' Medien mit ausgelassenem Dokument');
    EXCEPTION
      WHEN OTHERS THEN
        melde('ABLAGE', 'Zeilen und Gueltigkeit', FALSE, SQLERRM);
    END;

    -- Bilder: Bloecke wie der Metadatenlauf der Engine (media/metadaten.json)
    BEGIN
      l_soll := json_laden('metadaten.json');
      l_abw := NULL;
      l_n := 0;
      FOR b IN (SELECT j.kennung, NVL(j.arten, '-') AS soll, NVL(x.arten, '-') AS ist, s.exif, s.iptc, s.xmp
                  FROM JSON_TABLE(l_soll, '$.bilder[*]'
                         COLUMNS (kennung VARCHAR2(20)  PATH '$.kennung',
                                  arten   VARCHAR2(100) PATH '$.arten')) j
                  JOIN ka_medium m              ON m.kennung = j.kennung
                  JOIN ka_metadaten x           ON x.medium_id = m.medium_id
                  JOIN ka_metadatenstand s      ON s.medium_id = m.medium_id
                 ORDER BY j.kennung) LOOP
        l_n := l_n + 1;
        IF b.ist <> b.soll
           OR b.exif <> CASE WHEN INSTR(b.soll, 'EXIF') > 0 THEN 'J' ELSE 'N' END
           OR b.iptc <> CASE WHEN INSTR(b.soll, 'IPTC') > 0 THEN 'J' ELSE 'N' END
           OR b.xmp  <> CASE WHEN INSTR(b.soll, 'XMP') > 0 THEN 'J' ELSE 'N' END THEN
          dazu(l_abw, b.kennung || ' ' || b.ist || ' (' || b.exif || b.iptc || b.xmp || '), soll ' || b.soll);
        END IF;
      END LOOP;
      melde('ABLAGE', 'Bilder: Bloecke wie ausserhalb (metadaten.json)', l_n > 0 AND l_abw IS NULL,
            l_n || ' Bilder' || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('ABLAGE', 'Bilder: Bloecke wie ausserhalb (metadaten.json)', FALSE,
              SQLERRM || ' (NetBeans: ORDX_Engine, Run schreibt media/metadaten.json)');
    END;

    BEGIN
      SELECT COUNT(*),
             SUM(CASE WHEN x.ordimage IS NOT NULL
                       AND XMLCAST(XMLQUERY('declare default element namespace "http://xmlns.oracle.com/ord/meta/ordimage";
                                             /ordImageAttributes/width' PASSING x.ordimage RETURNING CONTENT) AS NUMBER)
                           = b.bild.width
                       AND XMLCAST(XMLQUERY('declare default element namespace "http://xmlns.oracle.com/ord/meta/ordimage";
                                             /ordImageAttributes/height' PASSING x.ordimage RETURNING CONTENT) AS NUMBER)
                           = b.bild.height
                       AND XMLCAST(XMLQUERY('declare default element namespace "http://xmlns.oracle.com/ord/meta/ordimage";
                                             string(/ordImageAttributes/fileFormat)' PASSING x.ordimage RETURNING CONTENT)
                                   AS VARCHAR2(40)) = b.bild.fileFormat
                      THEN 1 ELSE 0 END)
        INTO l_n, l_n2
        FROM ka_medium m
        JOIN ka_bild b      ON b.medium_id = m.medium_id
        JOIN ka_metadaten x ON x.medium_id = m.medium_id
       WHERE m.status = 'ANALYSIERT';
      SELECT COUNT(*) INTO l_n3
        FROM ka_medium m JOIN ka_metadaten x ON x.medium_id = m.medium_id
       WHERE m.art = 'BILD' AND m.status <> 'ANALYSIERT' AND x.ordimage IS NOT NULL;
      melde('ABLAGE', 'ordImageAttributes = Attribute des Bildes', l_n > 0 AND l_n = l_n2 AND l_n3 = 0,
            l_n2 || ' von ' || l_n || ' analysierten Bildern gleich, ' || l_n3 || ' Fehlerfaelle mit ordImageAttributes');
    EXCEPTION
      WHEN OTHERS THEN
        melde('ABLAGE', 'ordImageAttributes = Attribute des Bildes', FALSE, SQLERRM);
    END;

    BEGIN
      SELECT COUNT(*),
             SUM(CASE WHEN x.medium IS NOT NULL
                       AND XMLCAST(XMLQUERY('declare default element namespace "urn:ordx:medium:1";
                                             string(/medium/format)' PASSING x.medium RETURNING CONTENT)
                                   AS VARCHAR2(40))
                           = COALESCE(a.audio.format, v.video.format, d.dokument.format)
                      THEN 1 ELSE 0 END)
        INTO l_n, l_n2
        FROM ka_medium m
        JOIN ka_metadaten x    ON x.medium_id = m.medium_id
        LEFT JOIN ka_audio a   ON a.medium_id = m.medium_id
        LEFT JOIN ka_video v   ON v.medium_id = m.medium_id
        LEFT JOIN ka_dokument d ON d.medium_id = m.medium_id
       WHERE m.art <> 'BILD' AND m.status = 'ANALYSIERT';
      melde('ABLAGE', 'Ton, Film, Dokument: comments-XML (MEDIUM)', l_n > 0 AND l_n = l_n2,
            l_n2 || ' von ' || l_n || ' analysierten mit MEDIUM, Format wie das Objekt');
    EXCEPTION
      WHEN OTHERS THEN
        melde('ABLAGE', 'Ton, Film, Dokument: comments-XML (MEDIUM)', FALSE, SQLERRM);
    END;

    -- ============================================================== SOLL
    -- Sollwerte des Generators gegen die gespeicherten Spalten. Typisierte
    -- Werte kommen aus der objektrelationalen Speicherung anders geschrieben
    -- zurueck (Zeit mit .000000, Gleitkomma); verglichen wird der Wert, und
    -- zwar in PL/SQL (gleicher_wert): XQuery darf beide Seiten eines "and"
    -- auswerten, xs:double an einer Zeit bricht dann trotz castable ab - so der
    -- erste Lauf mit ORA-19112
    BEGIN
      DECLARE
        l_bilder PLS_INTEGER := 0;
        l_felder PLS_INTEGER := 0;
        l_gleich PLS_INTEGER := 0;
        l_doc    XMLTYPE;
        l_r      VARCHAR2(4000);
      BEGIN
        l_abw := NULL;
        FOR m IN (SELECT j.id, j.felder, x.exif, x.iptc, x.xmp
                    FROM JSON_TABLE(l_manifest, '$.medien[*]'
                           COLUMNS (id       VARCHAR2(10) PATH '$.id',
                                    variante VARCHAR2(5)  PATH '$.variante',
                                    felder   CLOB         FORMAT JSON PATH '$.metadaten.felder')) j
                    JOIN ka_medium k    ON k.kennung = j.id
                    JOIN ka_metadaten x ON x.medium_id = k.medium_id
                   WHERE NVL(j.variante, 'false') = 'false' AND j.felder IS NOT NULL
                   ORDER BY j.id) LOOP
          l_bilder := l_bilder + 1;
          FOR f IN (SELECT ff.dokument, ff.feld, ff.nr, ff.wert
                      FROM JSON_TABLE(m.felder, '$[*]'
                             COLUMNS (dokument VARCHAR2(10)   PATH '$.dokument',
                                      feld     VARCHAR2(60)   PATH '$.feld',
                                      nr       NUMBER         PATH '$.nr',
                                      wert     VARCHAR2(4000) PATH '$.wert')) ff) LOOP
            l_felder := l_felder + 1;
            IF f.dokument = 'exif' THEN
              l_doc := m.exif;
            ELSIF f.dokument = 'iptc' THEN
              l_doc := m.iptc;
            ELSIF f.dokument = 'xmp' THEN
              l_doc := m.xmp;
            ELSE
              l_doc := NULL;
            END IF;
            IF l_doc IS NULL THEN
              l_r := '(kein Dokument)';
            ELSE
              SELECT XMLCAST(XMLQUERY('string(($d//*[local-name() = $f])[position() = $n])'
                                      PASSING l_doc AS "d", f.feld AS "f", f.nr AS "n"
                                      RETURNING CONTENT) AS VARCHAR2(4000))
                INTO l_r FROM dual;
            END IF;
            IF gleicher_wert(l_r, f.wert) THEN
              l_gleich := l_gleich + 1;
            ELSE
              dazu(l_abw, m.id || ' ' || f.dokument || ' ' || f.feld || CASE WHEN f.nr > 1 THEN '[' || f.nr || ']' END
                          || ' = "' || SUBSTR(l_r, 1, 60) || '", soll "' || SUBSTR(f.wert, 1, 60) || '"');
            END IF;
          END LOOP;
        END LOOP;
        IF l_bilder = 0 THEN
          melde('SOLL', 'Felder in den gespeicherten Spalten', FALSE,
                'keine Bilder mit Sollwerten - manifest.json ohne "metadaten"?');
        ELSE
          melde('SOLL', 'Felder in den gespeicherten Spalten', l_gleich = l_felder,
                l_gleich || ' von ' || l_felder || ' Feldern gleich, ' || l_bilder || ' Bilder'
                || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
        END IF;
      END;
    EXCEPTION
      WHEN OTHERS THEN
        melde('SOLL', 'Felder in den gespeicherten Spalten', FALSE, fehlertext);
    END;

    -- ========================================================== POSITION
    BEGIN
      DECLARE
        l_erwartet VARCHAR2(10);
        l_soll_n   PLS_INTEGER := 0;
        l_ist_n    PLS_INTEGER := 0;
        l_ff       VARCHAR2(1000);
      BEGIN
        l_abw := NULL;
        FOR m IN (SELECT j.id, j.art, j.fehlerfall, j.gps, j.exif, j.meta, p.quelle
                    FROM JSON_TABLE(l_manifest, '$.medien[*]'
                           COLUMNS (id         VARCHAR2(20) PATH '$.id',
                                    art        VARCHAR2(10) PATH '$.art',
                                    variante   VARCHAR2(5)  PATH '$.variante',
                                    fehlerfall VARCHAR2(5)  PATH '$.fehlerfall',
                                    gps        VARCHAR2(5)  PATH '$.soll.gps',
                                    exif       VARCHAR2(5)  PATH '$.soll.exif',
                                    meta       VARCHAR2(40) PATH '$.soll.metadaten')) j
                    JOIN ka_medium k        ON k.kennung = j.id
                    LEFT JOIN ka_position p ON p.medium_id = k.medium_id
                   WHERE NVL(j.variante, 'false') = 'false'
                   ORDER BY j.id) LOOP
          IF m.fehlerfall = 'true' THEN
            IF m.quelle IS NOT NULL THEN
              l_ff := l_ff || CASE WHEN l_ff IS NOT NULL THEN ', ' END || m.id || ' ' || m.quelle;
            END IF;
          ELSE
            l_erwartet := CASE WHEN m.art = 'BILD' AND m.gps = 'true' AND m.exif = 'true' THEN 'EXIF'
                               WHEN m.art = 'BILD' AND m.gps = 'true' THEN 'XMP'
                               WHEN m.art = 'VIDEO' AND m.gps = 'true' THEN 'QUICKTIME'
                               WHEN m.art = 'AUDIO' AND m.meta = 'AU-ANMERKUNG' THEN 'AU' END;
            IF l_erwartet IS NOT NULL THEN
              l_soll_n := l_soll_n + 1;
            END IF;
            IF m.quelle IS NOT NULL THEN
              l_ist_n := l_ist_n + 1;
            END IF;
            IF NOT gleich(m.quelle, l_erwartet) THEN
              dazu(l_abw, m.id || ' ' || NVL(m.quelle, 'ohne') || ', soll ' || NVL(l_erwartet, 'ohne'));
            END IF;
          END IF;
        END LOOP;
        SELECT LISTAGG(quelle || ' ' || n, ', ') WITHIN GROUP (ORDER BY quelle) INTO l_text
          FROM (SELECT p.quelle, COUNT(*) AS n
                  FROM ka_position p JOIN ka_medium k ON k.medium_id = p.medium_id
                 WHERE k.kennung NOT LIKE 'F%' AND k.herkunft = 'MANIFEST'
                 GROUP BY p.quelle);
        melde('POSITION', 'Quelle je Medium wie erwartet', l_soll_n > 0 AND l_abw IS NULL AND l_ist_n = l_soll_n,
              l_ist_n || ' Positionen (' || l_text || '), erwartet ' || l_soll_n
              || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
        melde('POSITION', 'Fehlerfaelle mit Position', NULL, NVL(l_ff, 'keine'));
      END;
      SELECT COUNT(*), SUM(CASE WHEN ort_abstand_m < 1 THEN 1 ELSE 0 END), MAX(ort_abstand_m),
             LISTAGG(CASE WHEN NVL(ort_abstand_m, 1) >= 1
                          THEN kennung || ' ' || NVL(TO_CHAR(ort_abstand_m, 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,'''), '-') END, ', ')
               WITHIN GROUP (ORDER BY kennung)
        INTO l_n, l_n2, l_n3, l_text
        FROM ka_positionen WHERE form = 'PUNKT';
      melde('POSITION', 'jede Position unter 1 m vom Fundort', l_n > 0 AND l_n = l_n2,
            l_n2 || ' von ' || l_n || ', groesster Abstand ' || zahl_text(l_n3) || ' m'
            || CASE WHEN l_text IS NOT NULL THEN ' - ' || l_text END);
      SELECT COUNT(*), SUM(CASE WHEN abweichung_m < 1 THEN 1 ELSE 0 END), MAX(abweichung_m),
             SUM(CASE WHEN hinweis IS NOT NULL THEN 1 ELSE 0 END)
        INTO l_n, l_n2, l_n3, l_n4
        FROM ka_position WHERE abweichung_m IS NOT NULL OR hinweis IS NOT NULL;
      melde('POSITION', 'EXIF und XMP unter 1 m auseinander, kein Hinweis', l_n > 0 AND l_n = l_n2 AND l_n4 = 0,
            l_n2 || ' von ' || l_n || ' mit beiden, groesste Abweichung ' || zahl_text(l_n3) || ' m, ' ||
            l_n4 || ' Hinweise');
      SELECT COUNT(*) INTO l_n FROM ka_position p JOIN ka_medium k ON k.medium_id = p.medium_id WHERE k.kennung = 'D08';
      SELECT COUNT(*), MAX(ort), MAX(ort_abstand_m) INTO l_n2, l_text, l_n3
        FROM ka_positionen WHERE kennung = 'D08' AND form = 'LINIE';
      melde('POSITION', 'GPX D08: kein Punkt, Linie bis zum Fundort', l_n = 0 AND l_n2 = 1
              AND gleich(l_text, 'WESTERHEVER') AND ja(l_n3 < 1),
            l_n || ' Punkte, ' || l_n2 || ' Linie, Ort ' || l_text || ' in ' || zahl_text(l_n3) || ' m');
    EXCEPTION
      WHEN OTHERS THEN
        melde('POSITION', 'Positionen', FALSE, SQLERRM);
    END;

    -- ============================================================== SPUR
    BEGIN
      DECLARE
        s_name   VARCHAR2(200);
        s_punkte NUMBER;
        s_wege   NUMBER;
        s_laenge NUMBER;
        s_beginn VARCHAR2(40);
        s_ende   VARCHAR2(40);
        i_name   VARCHAR2(200);
        i_punkte NUMBER;
        i_laenge NUMBER;
        i_beginn TIMESTAMP WITH TIME ZONE;
        i_ende   TIMESTAMP WITH TIME ZONE;
        i_linie  MDSYS.SDO_GEOMETRY;
        i_id     NUMBER;
      BEGIN
        SELECT j.name, j.punkte, j.wege, j.laenge, j.beginn, j.ende
          INTO s_name, s_punkte, s_wege, s_laenge, s_beginn, s_ende
          FROM JSON_TABLE(l_manifest, '$.medien[*]'
                 COLUMNS (id     VARCHAR2(20)  PATH '$.id',
                          name   VARCHAR2(200) PATH '$.spur.name',
                          punkte NUMBER        PATH '$.spur.punkte',
                          wege   NUMBER        PATH '$.spur.wegpunkte',
                          laenge NUMBER        PATH '$.spur.laenge_m',
                          beginn VARCHAR2(40)  PATH '$.spur.beginn',
                          ende   VARCHAR2(40)  PATH '$.spur.ende')) j
         WHERE j.id = 'D08';
        IF s_punkte IS NULL THEN
          melde('SPUR', 'D08 gegen die Sollwerte "spur"', FALSE,
                'manifest.json ohne "spur" bei D08 - Medien-Generator 7b laufen lassen');
        ELSE
          SELECT COUNT(*) INTO l_n FROM ka_spur s JOIN ka_medium k ON k.medium_id = s.medium_id WHERE k.kennung = 'D08';
          SELECT s.spur_id, s.name, s.punkte, s.laenge_m, s.beginn, s.ende, s.linie
            INTO i_id, i_name, i_punkte, i_laenge, i_beginn, i_ende, i_linie
            FROM ka_spur s JOIN ka_medium k ON k.medium_id = s.medium_id
           WHERE k.kennung = 'D08' AND s.nr = 1;
          melde('SPUR', 'D08: eine Spur, Name, Punkte',
                l_n = 1 AND gleich(i_name, s_name) AND ja(i_punkte = s_punkte),
                l_n || ' Spur "' || i_name || '", ' || i_punkte || ' Punkte (soll "' || s_name || '", ' || s_punkte || ')');
          melde('SPUR', 'D08: Laenge auf 0,5 % (geodaetisch)', ja(ABS(i_laenge - s_laenge) <= 0.005 * s_laenge),
                zahl_text(i_laenge) || ' m, soll ' || zahl_text(s_laenge) || ' m (Vincenty), Abweichung '
                || zahl_text(ROUND(100 * (i_laenge - s_laenge) / s_laenge, 3)) || ' %');
          melde('SPUR', 'D08: Beginn und Ende', ja(i_beginn = zeit(s_beginn)) AND ja(i_ende = zeit(s_ende)),
                TO_CHAR(i_beginn, 'YYYY-MM-DD HH24:MI:SS TZH:TZM') || ' bis ' ||
                TO_CHAR(i_ende, 'YYYY-MM-DD HH24:MI:SS TZH:TZM') || ' (soll ' || s_beginn || ' bis ' || s_ende || ')');
          SELECT COUNT(*), SUM(CASE WHEN zeit IS NOT NULL THEN 1 ELSE 0 END), MIN(strecke_m), MAX(strecke_m)
            INTO l_n, l_n2, l_n3, l_n4
            FROM ka_spurpunkt WHERE spur_id = i_id;
          SELECT COUNT(*) INTO l_n5
            FROM (SELECT strecke_m, LAG(strecke_m) OVER (ORDER BY nr) AS vorher,
                         zeit, LAG(zeit) OVER (ORDER BY nr) AS z_vorher
                    FROM ka_spurpunkt WHERE spur_id = i_id)
           WHERE strecke_m < vorher OR zeit <= z_vorher;
          melde('SPUR', 'D08: jede Zeit gueltig, Zeit und Strecke steigen',
                l_n = s_punkte AND l_n2 = l_n AND l_n5 = 0 AND l_n3 = 0 AND ABS(l_n4 - i_laenge) < 1,
                l_n2 || ' von ' || l_n || ' Zeiten, ' || l_n5 || ' Rueckschritte, Strecke ' || zahl_text(l_n3)
                || ' bis ' || zahl_text(l_n4) || ' m');
          SELECT COUNT(*), LISTAGG(p.name, ' | ') WITHIN GROUP (ORDER BY p.nr)
            INTO l_n, l_text
            FROM ka_spurpunkt p JOIN ka_medium k ON k.medium_id = p.medium_id
           WHERE k.kennung = 'D08' AND p.art = 'WEGPUNKT';
          melde('SPUR', 'D08: Wegpunkte', l_n = s_wege, l_n || ' (soll ' || s_wege || '): ' || l_text);
          l_text := SDO_GEOM.VALIDATE_GEOMETRY_WITH_CONTEXT(i_linie, 0.05);
          melde('SPUR', 'D08: Linie gueltig (2002, 8307)',
                l_text = 'TRUE' AND i_linie.sdo_gtype = 2002 AND i_linie.sdo_srid = 8307,
                l_text || ', ' || (i_linie.sdo_ordinates.COUNT / 2) || ' Stuetzpunkte');
          SELECT LISTAGG(schritt || '=' || status, ',') WITHIN GROUP (ORDER BY protokoll_id), MAX(meldung)
                   KEEP (DENSE_RANK LAST ORDER BY CASE WHEN schritt = 'METADATEN' THEN 1 ELSE 0 END, protokoll_id)
            INTO l_text, l_text2
            FROM ka_ladeprotokoll
           WHERE kennung = 'D08' AND lauf_id = (SELECT MAX(lauf_id) FROM ka_ladeprotokoll WHERE kennung = 'D08');
          melde('SPUR', 'D08: letzter Lauf mit Schritt METADATEN', INSTR(l_text, 'METADATEN=OK') > 0,
                SUBSTR(l_text2, 1, 250));
        END IF;
      END;
    EXCEPTION
      WHEN OTHERS THEN
        melde('SPUR', 'D08 gegen die Sollwerte "spur"', FALSE, SQLERRM);
    END;

    -- ka_meta.lesen liest neu (D08: auch die Spur) - dasselbe Ergebnis
    BEGIN
      SELECT COUNT(*) INTO l_n FROM ka_spurpunkt p JOIN ka_medium k ON k.medium_id = p.medium_id WHERE k.kennung = 'D08';
      l_text := ka_meta.lesen('D08');
      SELECT COUNT(*) INTO l_n2 FROM ka_spurpunkt p JOIN ka_medium k ON k.medium_id = p.medium_id WHERE k.kennung = 'D08';
      melde('ABLAGE', 'ka_meta.lesen(D08): Spur neu, gleich viele Punkte',
            l_n = l_n2 AND INSTR(l_text, 'Deichwanderung') > 0 AND gleich(ka_meta.aktuell('D08'), 'JA'),
            SUBSTR(l_text, 1, 250));
    EXCEPTION
      WHEN OTHERS THEN
        melde('ABLAGE', 'ka_meta.lesen(D08)', FALSE, SQLERRM);
    END;

    -- ============================================================= SUCHE
    BEGIN
      l_text := treffer('ka_raum.umkreis_ort(''BUESUM'', 30000)');
      l_text2 := an_orten('BUESUM,FRIEDRICHSKOOG');
      SELECT COUNT(*), MAX(abstand_m) INTO l_n, l_n2 FROM TABLE(ka_raum.umkreis_ort('BUESUM', 30000));
      melde('SUCHE', 'umkreis_ort BUESUM 30 km: Buesum, Friedrichskoog',
            l_text2 IS NOT NULL AND gleich(sortiert(l_text), l_text2) AND ja(l_n2 <= 30000),
            l_n || ' Treffer: ' || l_text || ' (soll ' || l_text2 || '), weitester ' || zahl_text(ROUND(l_n2)) ||
            ' m; Westerhever liegt 30,85 km weit');
      l_text := treffer('ka_raum.umkreis(54.373, 8.641, 500)');
      l_text2 := an_orten('WESTERHEVER');
      melde('SUCHE', 'umkreis 500 m um 54.373 8.641: Westerhever', l_text2 IS NOT NULL AND gleich(sortiert(l_text), l_text2),
            l_text || ' (soll ' || l_text2 || ')');
      l_text := treffer('ka_raum.umkreis_medium(''V04'', 15000)');
      l_text2 := an_orten('BUESUM,FRIEDRICHSKOOG', 'V04');
      melde('SUCHE', 'umkreis_medium V04 15 km: ohne V04', l_text2 IS NOT NULL AND gleich(sortiert(l_text), l_text2),
            l_text || ' (soll ' || l_text2 || ')');
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'Umkreis', FALSE, SQLERRM);
    END;
    -- naechste (SDO_NN) gegen SDO_DISTANCE ueber alle Positionen
    FOR t IN (SELECT column_value AS k FROM TABLE(SYS.ODCIVARCHAR2LIST('B01', 'V03'))) LOOP
      BEGIN
        l_n := CASE t.k WHEN 'B01' THEN 3 ELSE 5 END;
        l_text := treffer('ka_raum.naechste(''' || t.k || ''', ' || l_n || ')');
        SELECT LISTAGG(kennung, ',') WITHIN GROUP (ORDER BY rn) INTO l_text2
          FROM (SELECT kennung, ROWNUM AS rn
                  FROM (SELECT k.kennung
                          FROM ka_position p
                          JOIN ka_medium k ON k.medium_id = p.medium_id,
                               ka_position r
                          JOIN ka_medium rk ON rk.medium_id = r.medium_id
                         WHERE rk.kennung = t.k AND p.medium_id <> r.medium_id
                         ORDER BY ROUND(SDO_GEOM.SDO_DISTANCE(p.punkt, r.punkt, 0.05, 'unit=M'), 2), k.kennung)
                 WHERE ROWNUM <= l_n);
        SELECT LISTAGG(DISTINCT ort, ' ') WITHIN GROUP (ORDER BY ort) || ', bis '
               || TO_CHAR(MAX(abstand_m), 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,''') || ' m'
          INTO l_abw
          FROM TABLE(ka_raum.naechste(t.k, l_n));
        melde('SUCHE', 'naechste(' || t.k || ', ' || l_n || ') = SDO_DISTANCE, ohne ' || t.k,
              l_text IS NOT NULL AND gleich(l_text, l_text2) AND INSTR(',' || l_text || ',', ',' || t.k || ',') = 0,
              l_text || ' (soll ' || l_text2 || '); ' || l_abw);
      EXCEPTION
        WHEN OTHERS THEN
          melde('SUCHE', 'naechste(' || t.k || ')', FALSE, fehlertext);
      END;
    END LOOP;
    BEGIN
      l_text := treffer('ka_raum.entlang(''D08'', 500)');
      l_text2 := an_orten('WESTERHEVER');
      SELECT MAX(laenge_m) INTO l_n
        FROM ka_spur s JOIN ka_medium k ON k.medium_id = s.medium_id WHERE k.kennung = 'D08';
      SELECT COUNT(*), MIN(strecke_m), MAX(strecke_m), MAX(abstand_m) INTO l_n2, l_n3, l_n4, l_abw
        FROM TABLE(ka_raum.entlang('D08', 500));
      melde('SUCHE', 'entlang D08 500 m: Westerhever am Ende der Spur',
            l_text2 IS NOT NULL AND gleich(sortiert(l_text), l_text2) AND ABS(l_n3 - l_n) < 5 AND ABS(l_n4 - l_n) < 5,
            l_n2 || ' Treffer: ' || l_text || ' (soll ' || l_text2 || '), Strecke ' || zahl_text(l_n3) || ' bis '
            || zahl_text(l_n4) || ' m von ' || zahl_text(l_n) || ' m, Abstand bis ' || l_abw || ' m');
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'entlang D08', FALSE, SQLERRM);
    END;
    wirft('SUCHE', 'naechste: Medium gibt es nicht',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.naechste(''XYZ'')); END;', -20840);
    wirft('SUCHE', 'naechste: D08 hat keine Position',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.naechste(''D08'')); END;', -20841);
    wirft('SUCHE', 'umkreis_ort: Ort gibt es nicht',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.umkreis_ort(''NIRGENDWO'', 100)); END;',
          -20842);
    wirft('SUCHE', 'entlang: B01 hat keine Spur',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.entlang(''B01'')); END;', -20843);
    wirft('SUCHE', 'umkreis: Breite 95',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.umkreis(95, 8, 100)); END;', -20844);
    wirft('SUCHE', 'umkreis_ort: Abstand 0',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.umkreis_ort(''BUESUM'', 0)); END;', -20844);
    wirft('SUCHE', 'naechste: Anzahl 0',
          'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_raum.naechste(''B01'', 0)); END;', -20844);

    -- =========================================================== FASSUNG
    -- an einer Kopie von B01 (ein hinzugefuegtes Medium), am Ende entfernt
    DECLARE
      l_blob   BLOB;
      l_id     NUMBER;
      l_samml  VARCHAR2(30);
      l_ort    VARCHAR2(30);
      l_x      XMLTYPE;
      l_c      CLOB;
      l_f1     NUMBER;
      l_f2     NUMBER;
      l_abl    NUMBER;
      l_abl2   NUMBER;
      l_inhalt BLOB;
      l_folge  SYS.XMLSequenceType;
      l_orig   SYS.XMLSequenceType;
    BEGIN
      SELECT s.kuerzel, o.kuerzel INTO l_samml, l_ort
        FROM ka_medium m JOIN ka_sammlung s ON s.sammlung_id = m.sammlung_id LEFT JOIN ka_ort o ON o.ort_id = m.ort_id
       WHERE m.kennung = 'B01';
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      FOR q IN (SELECT b.bild.source.localData AS d FROM ka_bild b JOIN ka_medium m ON m.medium_id = b.medium_id
                 WHERE m.kennung = 'B01') LOOP
        DBMS_LOB.COPY(l_blob, q.d, DBMS_LOB.GETLENGTH(q.d));
      END LOOP;
      k_kopie := ka_laden.hinzufuegen(l_blob, c_kopie, 'Selbsttest 103: Kopie von B01', l_samml, l_ort,
                                      DATE '2026-12-22', 'Selbsttest, Kopie', 'angelegt und entfernt von Teil 103');
      DBMS_LOB.FREETEMPORARY(l_blob);
      SELECT medium_id INTO l_id FROM ka_medium WHERE kennung = k_kopie;

      SELECT LISTAGG(schritt, ',') WITHIN GROUP (ORDER BY protokoll_id),
             MAX(CASE WHEN schritt = 'METADATEN' THEN status END)
        INTO l_text, l_abw
        FROM ka_ladeprotokoll
       WHERE kennung = k_kopie AND lauf_id = (SELECT MAX(lauf_id) FROM ka_ladeprotokoll WHERE kennung = k_kopie);
      SELECT MAX(s.arten) || ' ' || MAX(s.ordimage) || MAX(s.exif) || MAX(s.xmp) || ', Position ' || MAX(p.quelle)
             || ' ' || TO_CHAR(MAX(p.ort_abstand_m), 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,''') || ' m vom Fundort'
        INTO l_text2
        FROM ka_metadatenstand s LEFT JOIN ka_positionen p ON p.medium_id = s.medium_id
       WHERE s.medium_id = l_id;
      melde('FASSUNG', 'Kopie von B01: Schritt METADATEN, Position EXIF',
            gleich(l_text, 'KOPF,LADEN,PRUEFSUMME,ANALYSE,VORSCHAU,MERKMALE,METADATEN,ROH,SPEICHERN,MODERN')
            AND gleich(l_abw, 'OK') AND l_text2 LIKE 'EXIF, XMP JJJ, Position EXIF %',
            k_kopie || ': ' || l_text || ' (METADATEN ' || l_abw || '); ' || l_text2);

      -- neue Fassung: Titel geaendert
      l_x := ka_meta.xmp(k_kopie);
      l_c := REPLACE(l_x.getClobVal(), c_titel, 'Selbsttest 103: erste Fassung');
      l_f1 := ka_meta.xmp_setzen(k_kopie, XMLTYPE(l_c));
      SELECT x.xmp, x.xmp_bearbeitet, x.bearbeitet_von INTO l_xa, l_xb, l_abw
        FROM ka_metadaten x WHERE x.medium_id = l_id;
      l_text  := titel_von(l_xa);
      l_text2 := titel_von(l_xb);
      melde('FASSUNG', 'xmp_setzen: Fassung 1, Original bleibt',
            ja(l_f1 = 1) AND gleich(l_text, c_titel) AND gleich(l_text2, 'Selbsttest 103: erste Fassung')
            AND gleich(titel_von(ka_meta.xmp(k_kopie)), l_text2) AND gleich(l_abw, USER),
            'Fassung ' || l_f1 || ': "' || l_text2 || '", Original "' || l_text || '", von ' || l_abw);

      -- in die Datei
      l_abl := ka_meta.in_datei(k_kopie);
      SELECT b.art || ' ' || b.herkunft || ' ' || b.aktuell || ', ' || b.rechenweg || ', ' || b.format
        INTO l_text
        FROM ka_ableitungsbaum b WHERE b.ableitung_id = l_abl;
      l_inhalt := ka_ableiten.inhalt(l_abl);
      l_folge := ordx.ordx_image.get_metadata(l_inhalt, 'ALL');
      SELECT b.bild.source.localData INTO l_blob FROM ka_bild b WHERE b.medium_id = l_id;
      l_orig := ordx.ordx_image.get_metadata(l_blob, 'ALL');
      l_text2 := titel_von(dok(l_folge, 'xmpMetadata'));
      melde('FASSUNG', 'in_datei: Ableitung METADATEN mit neuem XMP',
            gleich(l_text, 'METADATEN EIGEN JA, XMP-Fassung 1, JFIF') AND gleich(l_text2, 'Selbsttest 103: erste Fassung'),
            'Ableitung ' || l_abl || ': ' || l_text || '; XMP in der Datei "' || l_text2 || '"');
      l_xa := dok(l_folge, 'ordImageAttributes');
      SELECT XMLCAST(XMLQUERY('declare default element namespace "http://xmlns.oracle.com/ord/meta/ordimage";
                               concat(/ordImageAttributes/width, "x", /ordImageAttributes/height)'
                              PASSING l_xa RETURNING CONTENT) AS VARCHAR2(40))
        INTO l_text
        FROM dual;
      melde('FASSUNG', 'in_datei: EXIF und Masse wie im Original',
            DBMS_LOB.COMPARE(ser(dok(l_folge, 'exifMetadata')), ser(dok(l_orig, 'exifMetadata'))) = 0
            AND gleich(l_text, '1280x720'),
            'EXIF ' || DBMS_LOB.GETLENGTH(ser(dok(l_folge, 'exifMetadata'))) || ' Zeichen gleich, ' || l_text || ', ' ||
            DBMS_LOB.GETLENGTH(l_inhalt) || ' statt ' || DBMS_LOB.GETLENGTH(l_blob) || ' Byte');

      -- zweite Fassung: die Ableitung ist veraltet, erneuern rechnet sie neu
      l_c := REPLACE(l_x.getClobVal(), c_titel, 'Selbsttest 103: zweite Fassung');
      l_f2 := ka_meta.xmp_setzen(k_kopie, XMLTYPE(l_c));
      SELECT aktuell INTO l_text FROM ka_ableitungsbaum WHERE ableitung_id = l_abl;
      l_n := ka_ableiten.erneuern(l_abl);
      SELECT b.aktuell || ', ' || b.rechenweg INTO l_text2 FROM ka_ableitungsbaum b WHERE b.ableitung_id = l_abl;
      l_folge := ordx.ordx_image.get_metadata(ka_ableiten.inhalt(l_abl), 'XMP');
      melde('FASSUNG', 'zweite Fassung: veraltet, erneuern, aktuell',
            ja(l_f2 = 2) AND gleich(l_text, 'NEIN') AND ja(l_n = 1) AND gleich(l_text2, 'JA, XMP-Fassung 2')
            AND gleich(titel_von(dok(l_folge, 'xmpMetadata')), 'Selbsttest 103: zweite Fassung'),
            'Fassung ' || l_f2 || ': vorher ' || l_text || ', erneuert ' || l_n || ', nachher ' || l_text2);
      -- in_datei ersetzt (dieselbe Zeile)
      l_abl2 := ka_meta.in_datei(k_kopie, 'Selbsttest 103');
      SELECT COUNT(*) INTO l_n FROM ka_ableitung WHERE medium_id = l_id AND art = 'METADATEN';
      melde('FASSUNG', 'in_datei noch einmal: dieselbe Zeile', l_abl2 = l_abl AND l_n = 1,
            'Ableitung ' || l_abl || ' -> ' || l_abl2 || ', ' || l_n || ' Zeile(n) METADATEN');

      -- Fehler
      wirft('FASSUNG', 'xmp_setzen: XMP ohne rdf:RDF',
            'DECLARE f NUMBER; BEGIN f := ka_meta.xmp_setzen(''' || k_kopie || ''', XMLTYPE(''<xmpMetadata xmlns="'
            || c_xmp || '"><kaputt/></xmpMetadata>'')); END;', -20832);
      wirft('FASSUNG', 'xmp_setzen: EXIF statt XMP',
            'DECLARE f NUMBER; BEGIN f := ka_meta.xmp_setzen(''' || k_kopie || ''', XMLTYPE(''<exifMetadata xmlns="'
            || c_exif || '"/>'')); END;', -20832);
      wirft('FASSUNG', 'xmp_setzen: A01 ist kein Bild',
            'DECLARE f NUMBER; BEGIN f := ka_meta.xmp_setzen(''A01'', ka_meta.xmp(''B01'')); END;', -20833);
      wirft('FASSUNG', 'xmp_setzen: BMP (B20) traegt kein XMP',
            'DECLARE f NUMBER; BEGIN f := ka_meta.xmp_setzen(''B20'', ka_meta.xmp(''B01'')); END;', -20833);

      -- verwerfen
      ka_meta.xmp_verwerfen(k_kopie);
      SELECT COUNT(*) INTO l_n FROM ka_ableitung WHERE medium_id = l_id AND art = 'METADATEN';
      SELECT COUNT(*), MAX(xmp_fassung) INTO l_n2, l_n3 FROM ka_metadaten WHERE medium_id = l_id AND xmp_bearbeitet IS NULL;
      melde('FASSUNG', 'xmp_verwerfen: Fassung und Ableitung weg',
            l_n = 0 AND l_n2 = 1 AND gleich(titel_von(ka_meta.xmp(k_kopie)), c_titel),
            l_n || ' Ableitungen METADATEN, Zaehler bleibt bei ' || l_n3 || ', geltendes XMP "' ||
            titel_von(ka_meta.xmp(k_kopie)) || '"');
      wirft('FASSUNG', 'in_datei ohne Fassung',
            'DECLARE a NUMBER; BEGIN a := ka_meta.in_datei(''' || k_kopie || '''); END;', -20834);
      wirft('FASSUNG', 'ka_ableiten.metadaten ohne Fassung',
            'DECLARE a NUMBER; BEGIN a := ka_ableiten.metadaten(''' || k_kopie || '''); END;', -20813);

      -- ========================================================== REGELN
      -- das EXIF von B01 aus der Engine mit Breite 95: die Struktur stimmt, das
      -- Schema erlaubt 0 bis 90 (Inventar: objektrelational nicht geprueft)
      l_c := REPLACE(ser(dok(l_orig, 'exifMetadata')), '>54.373<', '>95<');
      BEGIN
        IF DBMS_LOB.INSTR(l_c, '>95<') = 0 THEN
          melde('REGELN', 'EXIF mit Breite 95 in KA_METADATEN (CHECK)', NULL, 'Breite 54.373 nicht im EXIF der Kopie');
        ELSE
          UPDATE ka_metadaten SET exif = XMLTYPE(l_c) WHERE medium_id = l_id;
          ROLLBACK;
          melde('REGELN', 'EXIF mit Breite 95 in KA_METADATEN (CHECK) -> ORA-2290', FALSE, 'kein Fehler');
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_n := SQLCODE;
          l_text := SQLERRM;
          ROLLBACK;
          melde('REGELN', 'EXIF mit Breite 95 in KA_METADATEN (CHECK) -> ORA-2290', l_n = -2290, l_text);
      END;
      wirft('REGELN', 'MEDIUM ohne Pflichtattribute (binaer, voll)',
            'UPDATE ka_metadaten SET medium = XMLTYPE(''<medium xmlns="urn:ordx:medium:1"/>'') WHERE medium_id = ' || l_id,
            NULL);
      wirft('REGELN', 'Ableitung METADATEN ohne Fassung',
            'INSERT INTO ka_ableitung (ableitung_id, medium_id, art, bezeichnung, herkunft, ablage) VALUES ('
            || 'ka_ableitung_seq.NEXTVAL, ' || l_id || ', ''METADATEN'', ''x'', ''EIGEN'', ''KA_ABLEITUNG'')', -2290);
    EXCEPTION
      WHEN OTHERS THEN
        melde('FASSUNG', 'Fassung des XMP an einer Kopie von B01', FALSE, SQLERRM);
        ROLLBACK;
    END;
  END IF;

  -- ========================================================== AUFRAEUMEN
  ROLLBACK;
  IF k_kopie IS NOT NULL THEN
    SELECT MAX(medium_id) INTO l_n4 FROM ka_medium WHERE kennung = k_kopie;
    weg(k_kopie);
    SELECT (SELECT COUNT(*) FROM ka_metadaten WHERE medium_id = l_n4) + (SELECT COUNT(*) FROM ka_position WHERE medium_id = l_n4)
           + (SELECT COUNT(*) FROM ka_ableitung WHERE medium_id = l_n4) + (SELECT COUNT(*) FROM ka_medium WHERE medium_id = l_n4)
      INTO l_n FROM dual;
    melde('AUFRAEUMEN', 'Kopie entfernt, ihre Zeilen mit (CASCADE)', l_n = 0, l_n || ' Zeilen uebrig');
  END IF;
  DELETE FROM ka_ladelauf WHERE lauf_id > v_lauf_max AND quelle = 'HINZUGEFUEGT' AND filter = c_kopie;
  COMMIT;
  SELECT COUNT(*) INTO l_n FROM ka_medium;
  SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf;
  SELECT COUNT(*) INTO l_n3 FROM ka_ladeprotokoll;
  melde('AUFRAEUMEN', 'Medien, Laeufe, Protokoll wie vorher', l_n = v_medien AND l_n2 = v_laeufe AND l_n3 = v_prot,
        l_n || ' Medien, ' || l_n2 || ' Laeufe, ' || l_n3 || ' Protokollzeilen (vorher ' || v_medien || ', ' ||
        v_laeufe || ', ' || v_prot || ')');

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 103 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
  IF l_soll IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_soll) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_soll);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    weg(k_kopie);
    RAISE;
END;
/
