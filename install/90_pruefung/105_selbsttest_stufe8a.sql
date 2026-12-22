-- ===========================================================================
-- ORD_DEMO - Stufe 8a / 105: Selbsttest Archiv ohne Oracle Multimedia
--
-- Aufruf als ORD_DEMO, ueblich ueber @install/selbsttest.sql. Voraussetzung:
-- @install/stufe8a_aktualisieren.sql (SYS) und @install/migration.sql.
--
-- ENGINE    ORDX 0.7.x ab 0.7.2, Teilstufe ab 8a, ORDX_MODERN dieselbe Version
-- SCHEMA    Tabellen, Sichten, Paket gueltig, Stand 8a, Spalten DOK vom Typ JSON
-- WEG       die neuen Tabellen und die Schnittstellen von ORDX_MODERN und
--           ORDX_INFO haengen an nichts von Oracle Multimedia (die Ruempfe
--           sieht nur SYS: stufe8a_aktualisieren.sql)
-- STAND     nach dem Nachholen ist jedes Medium aktuell, ohne Hinweis
-- INHALT    SHA-256 jedes Inhalts neu gerechnet gleich KA_MEDIUM, jedes Bild
--           gleich KA_ABLEITUNG; gleich viele Zeilen
-- FELDER    Kopf, Datei, Technik, Schlagworte, Position, Text je Medium gegen
--           KA_MEDIUM_UEBERSICHT, KA_POSITION und KA_TEXT
-- TYPEN     Zahlen sind number, Zeitpunkte timestamp, "0232" ein Text
-- META      das Dokument aus KA_METADATEN gleich dem, was ORDX_MODERN frisch
--           aus der Datei liest - zwei verschiedene Wege
-- MERKMALE  gleich KA_BILDMERKMALE; Aehnlichkeit gleich ORDX_FORMAT
-- BILDER    Baum, Befehl und Bezeichnung gegen KA_ABLEITUNG
-- MODERN    ORDX_MODERN gegen ORDX_FORMAT: Analyse, Textauszug, Bildbefehl;
--           Fehlerfaelle (NULL, leer, Bild ohne Text) werfen nicht
-- VERALTET  an einer Kopie von B01: neuer Titel, bearbeitetes XMP, neue
--           Ableitung, andere Version, andere Form, anderer Inhalt - erkannt und
--           ueberfuehrt; nach dem Entfernen ist auch KA_MODERN leer
--
-- Holt zuerst nach, was in KA_MODERN fehlt oder veraltet ist (die Teile davor
-- laden B41 und B06 neu); legt ein Medium an (HINZUGEFUEGT) und entfernt es
-- wieder.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 105 Selbsttest Stufe 8a: das Archiv ohne Oracle Multimedia ===
DECLARE
  l_n PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_n
    FROM all_procedures
   WHERE owner = 'ORDX' AND object_name = 'ORDX_MODERN' AND procedure_name = 'ANALYSIEREN';
  IF l_n = 0 THEN
    DBMS_OUTPUT.PUT_LINE('-> TEIL 105 LAEUFT NICHT: ORDX ' || ordx.ordx_info.version || ' hat kein ORDX_MODERN. '
                         || 'Erst als SYS: @install/stufe8a_aktualisieren.sql');
    DBMS_OUTPUT.PUT_LINE('   Die folgenden Meldungen PLS-00201 sind die Folge davon.');
  END IF;
END;
/
DECLARE
  c_sep      CONSTANT VARCHAR2(1) := CHR(31);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_t0       TIMESTAMP := SYSTIMESTAMP;
  l_text     VARCHAR2(32767);
  l_text2    VARCHAR2(32767);
  l_abw      VARCHAR2(4000);
  l_n        PLS_INTEGER;
  l_n2       PLS_INTEGER;
  l_n3       PLS_INTEGER;
  l_medien   PLS_INTEGER;
  l_da       PLS_INTEGER;
  l_j        JSON;
  l_j2       JSON;
  l_c        CLOB;
  l_c2       CLOB;
  l_blob     BLOB;
  l_b1       BLOB;
  l_b2       BLOB;
  l_x        XMLTYPE;
  l_id       NUMBER;
  k_kopie    VARCHAR2(20);
  v_lauf_max NUMBER;
  v_laeufe   PLS_INTEGER;
  v_prot     PLS_INTEGER;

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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 58) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(a = b, a IS NULL AND b IS NULL);
  END gleich;

  FUNCTION fehlertext RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 2000);
  END fehlertext;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF NVL(LENGTH(p_liste), 0) < 2500 THEN
      p_liste := p_liste || CASE WHEN p_liste IS NOT NULL THEN '; ' END || SUBSTR(p_text, 1, 400);
    END IF;
  END dazu;

  -- Textwert eines Ergebnisses von ORDX_MODERN
  FUNCTION wert(p JSON, p_name VARCHAR2) RETURN VARCHAR2 IS
    l_o JSON_OBJECT_T := JSON_OBJECT_T(p);
  BEGIN
    IF NOT l_o.has(p_name) OR l_o.get(p_name).is_null() THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN l_o.get(p_name).is_string() THEN l_o.get_string(p_name)
                ELSE l_o.get(p_name).to_string() END;
  END wert;

  FUNCTION stand_von(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_s VARCHAR2(400);
  BEGIN
    SELECT s.aktuell || CASE WHEN s.grund IS NOT NULL THEN ' ' || s.grund END INTO l_s
      FROM ka_modernstand s WHERE s.kennung = p_kennung;
    RETURN l_s;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'kein Medium';
  END stand_von;

  -- Die Kopie muss aus genau diesem Grund veraltet sein, danach wieder aktuell
  PROCEDURE veraltet(p_test VARCHAR2, p_grund VARCHAR2) IS
    l_v VARCHAR2(400) := stand_von(k_kopie);
    l_m VARCHAR2(4000);
    l_h VARCHAR2(400);
  BEGIN
    l_m := ka_migration.ueberfuehren(k_kopie);
    l_h := stand_von(k_kopie);
    melde('VERALTET', p_test, gleich(l_v, 'NEIN ' || p_grund) AND gleich(l_h, 'JA'),
          'vorher ' || l_v || ', ueberfuehrt: ' || l_m || ', nachher ' || l_h);
  EXCEPTION
    WHEN OTHERS THEN
      melde('VERALTET', p_test, FALSE, 'vorher ' || l_v || ': ' || fehlertext);
  END veraltet;

  PROCEDURE weg(p_kennung IN OUT VARCHAR2) IS
  BEGIN
    IF p_kennung IS NOT NULL THEN
      ka_laden.entfernen(p_kennung);
      p_kennung := NULL;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      melde('VERALTET', p_kennung || ' entfernen', FALSE, SQLERRM);
      p_kennung := NULL;
  END weg;

BEGIN
  -- ============================================================== ENGINE
  BEGIN
    melde('ENGINE', 'Version 0.7.x ab 0.7.2, Teilstufe ab 8a, ueberall gleich',
          ja(REGEXP_LIKE(ordx.ordx_info.version, '^0\.7\.[2-9]') AND ordx.ordx_info.teilstufe >= '8a'
             AND ordx.ordx_info.engine_version = ordx.ordx_info.version
             AND ordx.ordx_modern.version = ordx.ordx_info.version),
          'PL/SQL ' || ordx.ordx_info.version || ', Java ' || NVL(ordx.ordx_info.engine_version, '-') ||
          ', ORDX_MODERN ' || ordx.ordx_modern.version || ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version 0.7.x ab 0.7.2, Teilstufe ab 8a, ueberall gleich', FALSE, fehlertext);
  END;

  -- ============================================================== SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_MODERN', 'TABLE'), ('KA_MODERN_BILD', 'TABLE'),
                                          ('KA_MODERNQUELLE', 'VIEW'), ('KA_MODERNSTAND', 'VIEW'),
                                          ('KA_MIGRATION', 'PACKAGE'), ('KA_MIGRATION', 'PACKAGE BODY'))
       AND status = 'VALID';
    SELECT COUNT(*) INTO l_n2
      FROM user_tab_columns
     WHERE table_name IN ('KA_MODERN', 'KA_MODERN_BILD') AND column_name = 'DOK' AND data_type = 'JSON';
    l_text := 'KA_MIGRATION ' || ka_migration.stand || ', KA_LADEN ' || ka_laden.stand;
    melde('SCHEMA', 'Tabellen, Sichten, Paket gueltig, Stand 8a, DOK ist JSON',
          l_n = 6 AND l_n2 = 2 AND l_text = 'KA_MIGRATION 8a, KA_LADEN 8a',
          l_n || ' von 6 Objekten gueltig, ' || l_n2 || ' von 2 Spalten JSON, ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Tabellen, Sichten, Paket gueltig, Stand 8a, DOK ist JSON', FALSE, fehlertext);
  END;

  -- ================================================================= WEG
  BEGIN
    SELECT COUNT(*), LISTAGG(owner || '.' || name || ' -> ' || referenced_owner || '.' || referenced_name, ', '
                             ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY name)
      INTO l_n, l_text
      FROM all_dependencies
     WHERE ((owner = 'ORD_DEMO' AND name IN ('KA_MODERN', 'KA_MODERN_BILD'))
            OR (owner = 'ORDX' AND name IN ('ORDX_MODERN', 'ORDX_INFO')))
       AND referenced_owner IN ('ORDSYS', 'ORDPLUGINS', 'ORDDATA', 'SI_INFORMTN_SCHEMA');
    SELECT COUNT(*), LISTAGG(table_name || '.' || column_name || ' ' || data_type, ', ') WITHIN GROUP (ORDER BY column_id)
      INTO l_n2, l_text2
      FROM user_tab_columns
     WHERE table_name IN ('KA_MODERN', 'KA_MODERN_BILD')
       AND data_type NOT IN ('NUMBER', 'VARCHAR2', 'DATE', 'BLOB', 'JSON');
    melde('WEG', 'neue Tabellen, ORDX_MODERN, ORDX_INFO: nichts von ORDSYS', l_n = 0 AND l_n2 = 0,
          NVL(l_text || l_text2, 'keine Abhaengigkeit, nur NUMBER, VARCHAR2, DATE, BLOB, JSON'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('WEG', 'neue Tabellen, ORDX_MODERN, ORDX_INFO: nichts von ORDSYS', FALSE, fehlertext);
  END;

  SELECT COUNT(*) INTO l_medien FROM ka_medium;
  IF l_medien = 0 THEN
    melde('STAND', 'Archiv', NULL, 'leer - vorher @install/laden.sql');
  ELSE
    -- ============================================================= STAND
    BEGIN
      SELECT COUNT(*), LISTAGG(kennung || ' (' || grund || ')', ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY kennung)
        INTO l_n, l_text
        FROM ka_modernstand
       WHERE aktuell = 'NEIN';
      melde('STAND', 'vor dem Nachholen veraltet oder fehlend', NULL, l_n || ' von ' || l_medien || ': ' || l_text);
      IF l_n > 0 THEN
        ka_migration.nachholen;
      END IF;
      SELECT COUNT(*), COUNT(CASE WHEN aktuell = 'NEIN' THEN 1 END),
             LISTAGG(CASE WHEN aktuell = 'NEIN' OR hinweise IS NOT NULL
                          THEN kennung || ' ' || grund || ' ' || SUBSTR(hinweise, 1, 150) END, '; '
                     ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY kennung)
        INTO l_n, l_n2, l_text
        FROM ka_modernstand;
      SELECT COUNT(*) INTO l_da FROM ka_modern;
      melde('STAND', 'jedes Medium aktuell, keine Hinweise', l_n2 = 0 AND l_da = l_medien AND l_text IS NULL,
            l_da || ' von ' || l_medien || ' Medien in KA_MODERN, nicht aktuell: ' || l_n2 || ' ' || l_text);
    EXCEPTION
      WHEN OTHERS THEN
        melde('STAND', 'jedes Medium aktuell, keine Hinweise', FALSE, fehlertext);
    END;

    -- ============================================================ INHALT
    BEGIN
      l_n := 0;
      l_n2 := 0;
      l_n3 := 0;
      l_abw := NULL;
      FOR r IN (SELECT n.kennung, n.inhalt, n.pruefsumme, m.pruefsumme AS soll
                  FROM ka_modern n JOIN ka_medium m ON m.medium_id = n.medium_id ORDER BY n.medium_id) LOOP
        l_n := l_n + 1;
        l_n3 := l_n3 + NVL(DBMS_LOB.GETLENGTH(r.inhalt), 0);
        IF gleich(ordx.ordx_modern.pruefsumme(r.inhalt), r.soll) AND gleich(r.pruefsumme, r.soll) THEN
          l_n2 := l_n2 + 1;
        ELSE
          dazu(l_abw, r.kennung);
        END IF;
      END LOOP;
      melde('INHALT', 'SHA-256 jedes Inhalts neu gerechnet gleich KA_MEDIUM', l_n = l_medien AND l_n2 = l_n,
            l_n2 || ' von ' || l_n || ' gleich, ' || l_n3 || ' Byte' || CASE WHEN l_abw IS NOT NULL THEN ', nicht: ' || l_abw END);
      l_n := 0;
      l_n2 := 0;
      l_n3 := 0;
      l_abw := NULL;
      FOR r IN (SELECT a.ableitung_id, a.art, b.inhalt, b.pruefsumme, a.pruefsumme AS soll, b.ableitung_id AS da
                  FROM ka_ableitung a LEFT JOIN ka_modern_bild b ON b.ableitung_id = a.ableitung_id
                 ORDER BY a.ableitung_id) LOOP
        l_n := l_n + 1;
        l_n3 := l_n3 + NVL(DBMS_LOB.GETLENGTH(r.inhalt), 0);
        IF r.da IS NOT NULL AND gleich(ordx.ordx_modern.pruefsumme(r.inhalt), r.soll) AND gleich(r.pruefsumme, r.soll) THEN
          l_n2 := l_n2 + 1;
        ELSE
          dazu(l_abw, r.ableitung_id || ' ' || r.art);
        END IF;
      END LOOP;
      SELECT COUNT(*) INTO l_da FROM ka_modern_bild;
      melde('INHALT', 'SHA-256 jedes Bilds neu gerechnet gleich KA_ABLEITUNG', l_n > 0 AND l_n2 = l_n AND l_da = l_n,
            l_n2 || ' von ' || l_n || ' gleich, ' || l_da || ' Zeilen in KA_MODERN_BILD, ' || l_n3 || ' Byte' ||
            CASE WHEN l_abw IS NOT NULL THEN ', nicht: ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('INHALT', 'Pruefsummen', FALSE, fehlertext);
    END;

    -- ============================================================ FELDER
    BEGIN
      SELECT COUNT(*), LISTAGG(CASE WHEN x.abw IS NOT NULL THEN x.kennung || ':' || x.abw END, '; '
                               ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY x.kennung)
        INTO l_n, l_text
        FROM (SELECT u.kennung,
                     CASE WHEN DECODE(j.kennung, u.kennung, 1, 0) = 0         THEN ' kennung' END ||
                     CASE WHEN DECODE(j.art, u.art, 1, 0) = 0                 THEN ' art' END ||
                     CASE WHEN DECODE(j.titel, u.titel, 1, 0) = 0             THEN ' titel' END ||
                     CASE WHEN DECODE(j.beschreibung, m.beschreibung, 1, 0) = 0 THEN ' beschreibung' END ||
                     CASE WHEN DECODE(j.sammlung, u.sammlung, 1, 0) = 0       THEN ' sammlung' END ||
                     CASE WHEN DECODE(j.ort, u.ort, 1, 0) = 0                 THEN ' ort' END ||
                     CASE WHEN DECODE(j.aufgenommen, CAST(u.aufgenommen_am AS TIMESTAMP), 1, 0) = 0 THEN ' aufgenommen_am' END ||
                     CASE WHEN DECODE(j.herkunft, u.herkunft, 1, 0) = 0       THEN ' herkunft' END ||
                     CASE WHEN DECODE(j.status, u.status, 1, 0) = 0           THEN ' status' END ||
                     CASE WHEN DECODE(j.meldung, u.meldung, 1, 0) = 0         THEN ' meldung' END ||
                     CASE WHEN DECODE(j.dublette_von, u.dublette_von, 1, 0) = 0 THEN ' dublette_von' END ||
                     CASE WHEN DECODE(j.datei, u.dateiname, 1, 0) = 0         THEN ' datei.name' END ||
                     CASE WHEN DECODE(j.mime, u.mime_type, 1, 0) = 0          THEN ' mime' END ||
                     CASE WHEN DECODE(j.format, u.format, 1, 0) = 0           THEN ' format' END ||
                     CASE WHEN DECODE(j.bytes, u.groesse_bytes, 1, 0) = 0     THEN ' bytes' END ||
                     CASE WHEN DECODE(j.sha256, u.pruefsumme, 1, 0) = 0       THEN ' sha256' END ||
                     CASE WHEN DECODE(j.breite, u.breite, 1, 0) = 0           THEN ' breite' END ||
                     CASE WHEN DECODE(j.hoehe, u.hoehe, 1, 0) = 0             THEN ' hoehe' END ||
                     CASE WHEN DECODE(ROUND(j.dauer), u.dauer, 1, 0) = 0      THEN ' dauer' END AS abw
                FROM ka_modern n
                JOIN ka_medium_uebersicht u ON u.medium_id = n.medium_id
                JOIN ka_medium m            ON m.medium_id = n.medium_id,
                     JSON_TABLE(n.dok, '$'
                       COLUMNS (kennung      VARCHAR2(20)   PATH '$.kennung',
                                art          VARCHAR2(10)   PATH '$.art',
                                titel        VARCHAR2(200)  PATH '$.titel',
                                beschreibung VARCHAR2(4000) PATH '$.beschreibung',
                                sammlung     VARCHAR2(30)   PATH '$.sammlung.kuerzel',
                                ort          VARCHAR2(200)  PATH '$.ort.name',
                                aufgenommen  TIMESTAMP      PATH '$.aufgenommen_am',
                                herkunft     VARCHAR2(12)   PATH '$.herkunft',
                                status       VARCHAR2(12)   PATH '$.status',
                                meldung      VARCHAR2(4000) PATH '$.meldung',
                                dublette_von VARCHAR2(20)   PATH '$.dublette_von',
                                datei        VARCHAR2(400)  PATH '$.datei.name',
                                mime         VARCHAR2(200)  PATH '$.datei.mime',
                                format       VARCHAR2(40)   PATH '$.datei.format',
                                bytes        NUMBER         PATH '$.datei.bytes',
                                sha256       VARCHAR2(64)   PATH '$.datei.sha256',
                                breite       NUMBER         PATH '$.technik.breite',
                                hoehe        NUMBER         PATH '$.technik.hoehe',
                                dauer        NUMBER         PATH '$.technik.dauer_s')) j) x;
      melde('FELDER', '19 Felder je Medium wie KA_MEDIUM_UEBERSICHT', l_n = l_medien AND l_text IS NULL,
            l_n || ' Medien' || CASE WHEN l_text IS NOT NULL THEN ', Abweichungen: ' || l_text ELSE ', keine Abweichung' END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('FELDER', '19 Felder je Medium wie KA_MEDIUM_UEBERSICHT', FALSE, fehlertext);
    END;
    BEGIN
      SELECT COUNT(*), LISTAGG(CASE WHEN DECODE(x.ist, x.soll, 1, 0) = 0 THEN x.kennung || ' "' || SUBSTR(x.ist, 1, 80)
                                         || '" statt "' || SUBSTR(x.soll, 1, 80) || '"' END, '; '
                               ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY x.kennung)
        INTO l_n, l_text
        FROM (SELECT m.kennung,
                     TRIM(REGEXP_REPLACE(m.schlagworte, ' *, *', ', ')) AS soll,
                     (SELECT LISTAGG(w.wort, ', ') WITHIN GROUP (ORDER BY w.nr)
                        FROM JSON_TABLE(n.dok, '$.schlagworte[*]'
                               COLUMNS (nr FOR ORDINALITY, wort VARCHAR2(1000) PATH '$')) w) AS ist
                FROM ka_modern n JOIN ka_medium m ON m.medium_id = n.medium_id) x;
      melde('FELDER', 'Schlagworte als Liste, in der Reihenfolge', l_n = l_medien AND l_text IS NULL,
            NVL(l_text, l_n || ' Medien, keine Abweichung'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('FELDER', 'Schlagworte als Liste, in der Reihenfolge', FALSE, fehlertext);
    END;
    BEGIN
      SELECT COUNT(CASE WHEN p.medium_id IS NOT NULL THEN 1 END), COUNT(CASE WHEN t.medium_id IS NOT NULL THEN 1 END),
             LISTAGG(CASE WHEN DECODE(j.breite, p.breite, 1, 0) = 0 OR DECODE(j.laenge, p.laenge, 1, 0) = 0
                            OR DECODE(j.hoehe, p.hoehe, 1, 0) = 0 OR DECODE(j.pquelle, p.quelle, 1, 0) = 0
                          THEN n.kennung || ' position' END ||
                     CASE WHEN DECODE(j.sprache, t.sprache, 1, 0) = 0 OR DECODE(j.zeichen, t.zeichen, 1, 0) = 0
                            OR DECODE(j.woerter, t.woerter, 1, 0) = 0 OR DECODE(j.tquelle, t.sprache_quelle, 1, 0) = 0
                          THEN n.kennung || ' text' END, '; ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY n.kennung)
        INTO l_n, l_n2, l_text
        FROM ka_modern n
        LEFT JOIN ka_position p ON p.medium_id = n.medium_id
        LEFT JOIN ka_text t     ON t.medium_id = n.medium_id,
             JSON_TABLE(n.dok, '$'
               COLUMNS (breite  NUMBER       PATH '$.position.breite',
                        laenge  NUMBER       PATH '$.position.laenge',
                        hoehe   NUMBER       PATH '$.position.hoehe',
                        pquelle VARCHAR2(10) PATH '$.position.quelle',
                        sprache VARCHAR2(10) PATH '$.text.sprache',
                        tquelle VARCHAR2(10) PATH '$.text.quelle',
                        zeichen NUMBER       PATH '$.text.zeichen',
                        woerter NUMBER       PATH '$.text.woerter')) j;
      melde('FELDER', 'Position wie KA_POSITION, Text wie KA_TEXT', l_n > 0 AND l_n2 > 0 AND l_text IS NULL,
            l_n || ' Positionen, ' || l_n2 || ' Texte' || CASE WHEN l_text IS NOT NULL THEN ', Abweichungen: ' || l_text END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('FELDER', 'Position wie KA_POSITION, Text wie KA_TEXT', FALSE, fehlertext);
    END;

    -- ============================================================= TYPEN
    BEGIN
      SELECT COUNT(j.breite), COUNT(j.original), COUNT(j.fassung),
             LISTAGG(CASE WHEN j.breite <> 'number' OR j.bytes <> 'number' OR j.lat <> 'number' OR j.pbreite <> 'number'
                            OR j.aufgenommen <> 'timestamp' OR j.original <> 'timestamp' OR j.fassung <> 'string'
                          THEN j.kennung || ' breite=' || j.breite || ' GPSLatitude=' || j.lat || ' aufgenommen_am='
                               || j.aufgenommen || ' DateTimeOriginal=' || j.original || ' ExifVersion=' || j.fassung END,
                     '; ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY j.kennung)
        INTO l_n, l_n2, l_n3, l_text
        FROM (SELECT n.kennung,
                     JSON_VALUE(n.dok, '$.technik.breite.type()')                         AS breite,
                     JSON_VALUE(n.dok, '$.datei.bytes.type()')                            AS bytes,
                     JSON_VALUE(n.dok, '$.position.breite.type()')                        AS pbreite,
                     JSON_VALUE(n.dok, '$.metadaten.exif.GpsIfd.GPSLatitude.type()')      AS lat,
                     JSON_VALUE(n.dok, '$.aufgenommen_am.type()')                         AS aufgenommen,
                     JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.DateTimeOriginal.type()') AS original,
                     JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.ExifVersion.type()')     AS fassung
                FROM ka_modern n) j;
      melde('TYPEN', 'number, timestamp; ExifVersion bleibt string', l_n > 0 AND l_n2 > 0 AND l_n3 > 0 AND l_text IS NULL,
            NVL(l_text, l_n || ' mal breite, ' || l_n2 || ' mal DateTimeOriginal, ' || l_n3 || ' mal ExifVersion'));
      SELECT MAX(JSON_VALUE(n.dok, '$.metadaten.exif.GpsIfd.GPSLatitude' RETURNING NUMBER)),
             MAX(TO_CHAR(JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.DateTimeOriginal' RETURNING TIMESTAMP),
                         'YYYY-MM-DD HH24:MI:SS')),
             MAX(TO_CHAR(JSON_VALUE(n.dok, '$.metadaten.exif.ExifIfd.DateTimeOriginal' RETURNING DATE PRESERVE TIME),
                         'YYYY-MM-DD HH24:MI:SS'))
        INTO l_id, l_text, l_text2
        FROM ka_modern n WHERE n.kennung = 'B01';
      melde('TYPEN', 'B01: 54.373 genau, Aufnahme mit Uhrzeit', ja(l_id = 54373 / 1000) AND gleich(l_text, '2026-09-12 07:13:00'),
            TO_CHAR(l_id, 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,''') || ', als TIMESTAMP ' || l_text ||
            ', als DATE PRESERVE TIME ' || l_text2);
    EXCEPTION
      WHEN OTHERS THEN
        melde('TYPEN', 'number, timestamp; ExifVersion bleibt string', FALSE, fehlertext);
    END;

    -- ============================================================== META
    -- einmal aus KA_METADATEN (objektrelational, vom Laden), einmal frisch aus
    -- dem BLOB. Bei Ton, Film und Dokument mit FEHLER hat KA_METADATEN nichts
    BEGIN
      l_n := 0;
      l_n2 := 0;
      l_abw := NULL;
      FOR r IN (SELECT n.kennung, n.inhalt, n.art, m.status, SUBSTR(m.dateiname, INSTR(m.dateiname, '/', -1) + 1) AS datei,
                       JSON_SERIALIZE(JSON_TRANSFORM(JSON_QUERY(n.dok, '$.metadaten' RETURNING JSON),
                                                     REMOVE '$.xmp_bearbeitet')
                                      RETURNING CLOB ORDERED) AS ist
                  FROM ka_modern n JOIN ka_medium m ON m.medium_id = n.medium_id
                 WHERE n.inhalt IS NOT NULL AND (n.art = 'BILD' OR m.status = 'ANALYSIERT')
                 ORDER BY n.medium_id) LOOP
        l_j := ordx.ordx_modern.metadaten(r.inhalt, r.datei);
        SELECT JSON_SERIALIZE(JSON_TRANSFORM(l_j, REMOVE '$.status', REMOVE '$.art', REMOVE '$.format', REMOVE '$.mime',
                                             REMOVE '$.befunde', REMOVE '$.fehlernummer', REMOVE '$.fehlertext')
                              RETURNING CLOB ORDERED)
          INTO l_c
          FROM dual;
        l_n := l_n + 1;
        IF NVL(DBMS_LOB.COMPARE(NVL(r.ist, TO_CLOB('{}')), l_c), 1) = 0 THEN
          l_n2 := l_n2 + 1;
        ELSE
          dazu(l_abw, r.kennung || ': ' || DBMS_LOB.SUBSTR(NVL(r.ist, TO_CLOB('{}')), 150, 1) || ' <> ' ||
                      DBMS_LOB.SUBSTR(l_c, 150, 1));
        END IF;
      END LOOP;
      melde('META', 'aus KA_METADATEN gleich frisch aus dem BLOB gelesen', l_n > 0 AND l_n2 = l_n,
            l_n2 || ' von ' || l_n || ' Medien gleich' || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('META', 'aus KA_METADATEN gleich frisch aus dem BLOB gelesen', FALSE, fehlertext);
    END;
    BEGIN
      SELECT MAX(CASE WHEN n.kennung = 'V03' THEN JSON_VALUE(n.dok, '$.metadaten."QT-UDTA".titel') END),
             MAX(CASE WHEN n.kennung = 'D10' THEN JSON_VALUE(n.dok, '$.metadaten.xmp."dc:title"') END) || ' / ' ||
             MAX(CASE WHEN n.kennung = 'D10' THEN JSON_VALUE(n.dok, '$.metadaten.xmp."dc:subject".size()') END),
             MAX(CASE WHEN n.kennung = 'B01' THEN JSON_VALUE(n.dok, '$.metadaten.xmp."dc:title".type()') || ' ' ||
                                                  JSON_VALUE(n.dok, '$.metadaten.xmp."dc:subject".type()') || ' ' ||
                                                  JSON_VALUE(n.dok, '$.metadaten.xmp."dc:creator".type()') END)
        INTO l_text, l_text2, l_abw
        FROM ka_modern n
       WHERE n.kennung IN ('B01', 'V03', 'D10');
      melde('META', 'V03 QT-UDTA, D10 XMP aus dem PDF, Listen nur bei Bag/Seq',
            ja(l_text LIKE 'M%wen %ber dem Niendorfer Hafen') AND gleich(l_text2, 'Postkarte vom Niendorfer Hafen / 6')
            AND gleich(l_abw, 'string array array'), l_text || '; ' || l_text2 || '; B01 title, subject, creator: ' || l_abw);
    EXCEPTION
      WHEN OTHERS THEN
        melde('META', 'V03 QT-UDTA, D10 XMP aus dem PDF, Listen nur bei Bag/Seq', FALSE, fehlertext);
    END;

    -- ========================================================== MERKMALE
    BEGIN
      SELECT COUNT(*), LISTAGG(CASE WHEN DECODE(x.soll, x.ist, 1, 0) = 0 THEN x.kennung END, ', '
                               ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY x.kennung)
        INTO l_n, l_text
        FROM (SELECT n.kennung, k.merkmale AS soll,
                     j.farbe || '|' || j.histogramm || '|' || j.positionen || '|' || j.textur AS ist
                FROM ka_bildmerkmale k
                JOIN ka_modern n ON n.medium_id = k.medium_id,
                     JSON_TABLE(n.dok, '$.merkmale'
                       COLUMNS (farbe      VARCHAR2(10)   PATH '$.farbe',
                                histogramm VARCHAR2(4000) PATH '$.histogramm',
                                positionen VARCHAR2(200)  PATH '$.positionen',
                                textur     VARCHAR2(200)  PATH '$.textur')) j) x;
      SELECT COUNT(*) INTO l_n2 FROM ka_bildmerkmale;
      melde('MERKMALE', 'wie KA_BILDMERKMALE', l_n = l_n2 AND l_n > 0 AND l_text IS NULL,
            l_n || ' von ' || l_n2 || CASE WHEN l_text IS NOT NULL THEN ', nicht gleich: ' || l_text END);
      SELECT MAX(CASE WHEN k.kennung = 'B01' THEN k.merkmale END), MAX(CASE WHEN k.kennung = 'B02' THEN k.merkmale END)
        INTO l_text, l_text2
        FROM ka_bildmerkmale k WHERE k.kennung IN ('B01', 'B02');
      l_text2 := ordx.ordx_format.aehnlichkeit(l_text, l_text2);
      SELECT JSON_QUERY(n.dok, '$.merkmale' RETURNING JSON) INTO l_j  FROM ka_modern n WHERE n.kennung = 'B01';
      SELECT JSON_QUERY(n.dok, '$.merkmale' RETURNING JSON) INTO l_j2 FROM ka_modern n WHERE n.kennung = 'B02';
      l_j2 := ordx.ordx_modern.aehnlichkeit(l_j, l_j2);
      SELECT COUNT(CASE WHEN ABS(x.ist - TO_NUMBER(REGEXP_SUBSTR(l_text2, '[^;]+', 1, x.nr),
                                                   '99999D999999999', 'NLS_NUMERIC_CHARACTERS=''.,''')) < 0.000001 THEN 1 END)
        INTO l_n
        FROM (SELECT 1 AS nr, JSON_VALUE(l_j2, '$.farbe' RETURNING NUMBER) AS ist FROM dual UNION ALL
              SELECT 2, JSON_VALUE(l_j2, '$.histogramm' RETURNING NUMBER) FROM dual UNION ALL
              SELECT 3, JSON_VALUE(l_j2, '$.position' RETURNING NUMBER) FROM dual UNION ALL
              SELECT 4, JSON_VALUE(l_j2, '$.textur' RETURNING NUMBER) FROM dual) x;
      SELECT JSON_SERIALIZE(l_j2 RETURNING VARCHAR2(400)) INTO l_text FROM dual;
      melde('MERKMALE', 'Aehnlichkeit B01 mit B02 wie ORDX_FORMAT', l_n = 4, l_text || ' gegen ' || l_text2);
    EXCEPTION
      WHEN OTHERS THEN
        melde('MERKMALE', 'gegen KA_BILDMERKMALE und ORDX_FORMAT', FALSE, fehlertext);
    END;

    -- ============================================================ BILDER
    BEGIN
      SELECT COUNT(*), COUNT(b.eltern_id), COUNT(JSON_VALUE(b.dok, '$.wasserzeichen.type()')),
             LISTAGG(CASE WHEN DECODE(b.eltern_id, a.eltern_id, 1, 0) = 0 OR DECODE(b.medium_id, a.medium_id, 1, 0) = 0
                            OR DECODE(b.art, a.art, 1, 0) = 0 OR DECODE(j.bezeichnung, a.bezeichnung, 1, 0) = 0
                            OR DECODE(j.herkunft, a.herkunft, 1, 0) = 0 OR DECODE(j.rezept, a.rezept, 1, 0) = 0
                            OR DECODE(j.befehl, a.befehl, 1, 0) = 0 OR DECODE(j.wztext, a.wz_text, 1, 0) = 0
                            OR DECODE(j.sha256, a.pruefsumme, 1, 0) = 0 OR DECODE(j.breite, t.breite, 1, 0) = 0
                            OR DECODE(j.hoehe, t.hoehe, 1, 0) = 0
                          THEN a.ableitung_id || ' ' || a.bezeichnung END, '; ' ON OVERFLOW TRUNCATE)
               WITHIN GROUP (ORDER BY a.ableitung_id)
        INTO l_n, l_n2, l_n3, l_text
        FROM ka_ableitung a
        JOIN ka_modern_bild b    ON b.ableitung_id = a.ableitung_id
        JOIN ka_ableitungsbaum t ON t.ableitung_id = a.ableitung_id,
             JSON_TABLE(b.dok, '$'
               COLUMNS (bezeichnung VARCHAR2(200)  PATH '$.bezeichnung',
                        herkunft    VARCHAR2(6)    PATH '$.herkunft',
                        rezept      VARCHAR2(10)   PATH '$.rezept',
                        befehl      VARCHAR2(4000) PATH '$.befehl',
                        wztext      VARCHAR2(1000) PATH '$.wasserzeichen.text',
                        sha256      VARCHAR2(64)   PATH '$.datei.sha256',
                        breite      NUMBER         PATH '$.technik.breite',
                        hoehe       NUMBER         PATH '$.technik.hoehe')) j;
      melde('BILDER', 'Baum, Befehl, Bezeichnung, Masse wie KA_ABLEITUNG', l_n = l_da AND l_n > 0 AND l_text IS NULL,
            l_n || ' Bilder, ' || l_n2 || ' mit Eltern, ' || l_n3 || ' mit Wasserzeichen' ||
            CASE WHEN l_text IS NOT NULL THEN ', Abweichungen: ' || l_text END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('BILDER', 'Baum, Befehl, Bezeichnung, Masse wie KA_ABLEITUNG', FALSE, fehlertext);
    END;

    -- ============================================================ MODERN
    BEGIN
      l_n := 0;
      l_n2 := 0;
      l_abw := NULL;
      FOR r IN (SELECT n.kennung, n.inhalt, SUBSTR(m.dateiname, INSTR(m.dateiname, '/', -1) + 1) AS datei
                  FROM ka_modern n JOIN ka_medium m ON m.medium_id = n.medium_id
                 WHERE n.kennung IN ('B01', 'B08', 'A02', 'V03', 'D09', 'F02', 'F06') ORDER BY n.medium_id) LOOP
        l_j    := ordx.ordx_modern.analysieren(r.inhalt, r.datei);
        l_text := ordx.ordx_format.analysieren(r.inhalt, r.datei, NULL);
        SELECT CASE WHEN JSON_EQUAL(l_j, JSON(l_text)) THEN 1 ELSE 0 END INTO l_n3 FROM dual;
        l_n  := l_n + 1;
        l_n2 := l_n2 + l_n3;
        IF l_n3 = 0 THEN
          dazu(l_abw, r.kennung);
        END IF;
      END LOOP;
      melde('MODERN', 'Analyse gleich ORDX_FORMAT', l_n = 7 AND l_n2 = 7,
            l_n2 || ' von ' || l_n || CASE WHEN l_abw IS NOT NULL THEN ', nicht: ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('MODERN', 'Analyse gleich ORDX_FORMAT', FALSE, fehlertext);
    END;
    BEGIN
      SELECT n.inhalt INTO l_blob FROM ka_modern n WHERE n.kennung = 'D09';
      l_j := ordx.ordx_modern.textauszug(l_blob, 'd09.pdf', l_c);
      SELECT t.text INTO l_c2 FROM ka_text t JOIN ka_medium m ON m.medium_id = t.medium_id WHERE m.kennung = 'D09';
      melde('MODERN', 'Textauszug aus D09 wie KA_TEXT', ja(DBMS_LOB.COMPARE(l_c, l_c2) = 0),
            wert(l_j, 'status') || ', ' || DBMS_LOB.GETLENGTH(l_c) || ' Zeichen');
      SELECT n.inhalt INTO l_blob FROM ka_modern n WHERE n.kennung = 'B01';
      l_j    := ordx.ordx_modern.bearbeiten(l_blob, 'b01.jpg', 'maxScale=200 200, fileFormat=PNGF', l_b1);
      l_text := ordx.ordx_format.bearbeiten(l_blob, 'b01.jpg', 'maxScale=200 200, fileFormat=PNGF', l_b2);
      melde('MODERN', 'Bildbefehl gleich ORDX_FORMAT', ja(DBMS_LOB.COMPARE(l_b1, l_b2) = 0),
            wert(l_j, 'format') || ' ' || wert(l_j, 'breite') || 'x' || wert(l_j, 'hoehe') || ', ' ||
            DBMS_LOB.GETLENGTH(l_b1) || ' Byte');
      l_text := ordx.ordx_format.merkmale(l_blob, 'b01.jpg');
      l_j    := ordx.ordx_modern.merkmale(l_blob, 'b01.jpg');
      melde('MODERN', 'Merkmale aus dem BLOB gleich ORDX_FORMAT',
            ja(wert(l_j, 'histogramm') = ordx.ordx_format.wert(l_text, 'histogramm')
               AND wert(l_j, 'textur') = ordx.ordx_format.wert(l_text, 'textur')), 'Farbe ' || wert(l_j, 'farbe'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('MODERN', 'Textauszug, Bildbefehl, Merkmale', FALSE, fehlertext);
    END;
    BEGIN
      l_abw := NULL;
      l_j := ordx.ordx_modern.analysieren(NULL);
      dazu(l_abw, 'NULL ' || wert(l_j, 'status') || ' ' || wert(l_j, 'fehlernummer'));
      l_j := ordx.ordx_modern.metadaten(NULL);
      dazu(l_abw, 'Metadaten von NULL ' || wert(l_j, 'status'));
      l_j := ordx.ordx_modern.analysieren(EMPTY_BLOB());
      dazu(l_abw, 'leer ' || wert(l_j, 'status') || ' ' || wert(l_j, 'fehlernummer'));
      l_j := ordx.ordx_modern.textauszug(l_blob, 'b01.jpg', l_c);
      dazu(l_abw, 'Text aus Bild ' || wert(l_j, 'status') || CASE WHEN l_c IS NULL THEN ' ohne Text' ELSE ' MIT TEXT' END);
      l_j := ordx.ordx_modern.bearbeiten(l_blob, 'b01.jpg', 'gibtsnicht=1', l_b1);
      dazu(l_abw, 'falscher Befehl ' || wert(l_j, 'status') || CASE WHEN l_b1 IS NULL THEN ' ohne Bild' ELSE ' MIT BILD' END);
      melde('MODERN', 'Fehlerfaelle: Status FEHLER, keine Ausnahme',
            l_abw = 'NULL FEHLER 20705; Metadaten von NULL FEHLER; leer FEHLER 20701; Text aus Bild FEHLER ohne Text; '
                    || 'falscher Befehl FEHLER ohne Bild', l_abw);
    EXCEPTION
      WHEN OTHERS THEN
        melde('MODERN', 'Fehlerfaelle: Status FEHLER, keine Ausnahme', FALSE, l_abw || ' - ' || fehlertext);
    END;

    -- ========================================================== VERALTET
    SELECT NVL(MAX(lauf_id), 0), COUNT(*) INTO v_lauf_max, v_laeufe FROM ka_ladelauf;
    SELECT COUNT(*) INTO v_prot FROM ka_ladeprotokoll;
    BEGIN
      SELECT n.inhalt INTO l_b1 FROM ka_modern n WHERE n.kennung = 'B01';
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      DBMS_LOB.COPY(l_blob, l_b1, DBMS_LOB.GETLENGTH(l_b1));
      k_kopie := ka_laden.hinzufuegen(l_blob, 'selbsttest_105.jpg', 'Selbsttest 105', 'LEUCHTTURM',
                                      p_ort => 'BUESUM', p_schlagworte => 'Selbsttest, Kopie');
      DBMS_LOB.FREETEMPORARY(l_blob);
      SELECT MAX(p.status || ': ' || p.meldung) INTO l_text
        FROM ka_ladeprotokoll p WHERE p.kennung = k_kopie AND p.schritt = 'MODERN';
      melde('VERALTET', 'neu geladen: Schritt MODERN, aktuell', ja(l_text LIKE 'OK: %') AND gleich(stand_von(k_kopie), 'JA'),
            k_kopie || ' ' || stand_von(k_kopie) || '; ' || l_text);

      UPDATE ka_medium SET titel = 'Selbsttest 105 neuer Titel' WHERE kennung = k_kopie;
      COMMIT;
      veraltet('neuer Titel', 'Kopfsatz');

      l_x  := ka_meta.xmp(k_kopie);
      l_id := ka_meta.xmp_setzen(k_kopie, XMLTYPE(REPLACE(l_x.getClobVal(), 'Leuchtturm Westerheversand im Morgenlicht',
                                                          'Selbsttest 105 im XMP')));
      veraltet('bearbeitetes XMP', 'XMP-Fassung');
      SELECT JSON_VALUE(n.dok, '$.metadaten.xmp_bearbeitet.fassung' RETURNING NUMBER) || ' | ' ||
             JSON_VALUE(n.dok, '$.metadaten.xmp_bearbeitet.felder."dc:title"') || ' | ' ||
             JSON_VALUE(n.dok, '$.metadaten.xmp."dc:title"') || ' | ' ||
             JSON_VALUE(n.dok, '$.metadaten.xmp_bearbeitet.am.type()'),
             DBMS_LOB.INSTR(JSON_VALUE(n.dok, '$.metadaten.xmp_bearbeitet.wortlaut' RETURNING CLOB), 'Selbsttest 105 im XMP')
        INTO l_text, l_n
        FROM ka_modern n WHERE n.kennung = k_kopie;
      melde('VERALTET', 'XMP: Fassung, Felder, Wortlaut neben dem Original',
            gleich(l_text, l_id || ' | Selbsttest 105 im XMP | Leuchtturm Westerheversand im Morgenlicht | timestamp')
            AND l_n > 0, l_text || ', Wortlaut Stelle ' || l_n);

      l_id := ka_ableiten.ableiten(k_kopie, 'mirror', 'Selbsttest 105 gespiegelt');
      veraltet('neue Ableitung', 'Ableitungen');
      SELECT COUNT(*) INTO l_n FROM ka_modern_bild b JOIN ka_modern n ON n.medium_id = b.medium_id WHERE n.kennung = k_kopie;
      melde('VERALTET', 'zwei Bilder: Vorschau und die neue Ableitung', l_n = 2, l_n || ' Zeilen in KA_MODERN_BILD');

      UPDATE ka_modern SET ordx_version = '0.6.0' WHERE kennung = k_kopie;
      COMMIT;
      veraltet('andere Version von ORDX', 'ORDX-Version');
      UPDATE ka_modern SET form = 1 WHERE kennung = k_kopie;
      COMMIT;
      veraltet('aelterer Aufbau des Dokuments', 'Form');
      UPDATE ka_modern SET pruefsumme = RPAD('0', 64, '0') WHERE kennung = k_kopie;
      COMMIT;
      veraltet('anderer Inhalt', 'Original');

      SELECT medium_id INTO l_id FROM ka_medium WHERE kennung = k_kopie;
      weg(k_kopie);
      SELECT COUNT(*) INTO l_n FROM ka_modern WHERE medium_id = l_id;
      SELECT COUNT(*) INTO l_n2 FROM ka_modern_bild WHERE medium_id = l_id;
      melde('VERALTET', 'nach dem Entfernen auch in KA_MODERN weg', l_n = 0 AND l_n2 = 0,
            l_n || ' Zeilen in KA_MODERN, ' || l_n2 || ' in KA_MODERN_BILD');
    EXCEPTION
      WHEN OTHERS THEN
        l_abw := fehlertext;
        ROLLBACK;
        melde('VERALTET', 'Kopie von B01', FALSE, l_abw);
        weg(k_kopie);
    END;
    BEGIN
      l_text := ka_migration.ueberfuehren('GIBTSNICHT');
      melde('VERALTET', 'unbekanntes Medium -> ORA-20870', FALSE, 'kein Fehler: ' || l_text);
    EXCEPTION
      WHEN OTHERS THEN
        melde('VERALTET', 'unbekanntes Medium -> ORA-20870', SQLCODE = -20870, SUBSTR(SQLERRM, 1, 200));
    END;
    BEGIN
      DELETE FROM ka_ladelauf
       WHERE lauf_id > v_lauf_max AND quelle = 'HINZUGEFUEGT' AND filter = 'selbsttest_105.jpg';
      COMMIT;
      SELECT COUNT(*) INTO l_n FROM ka_medium WHERE dateiname = 'selbsttest_105.jpg';
      SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf;
      SELECT COUNT(*) INTO l_n3 FROM ka_ladeprotokoll;
      SELECT COUNT(*) INTO l_da FROM ka_modernstand WHERE aktuell = 'NEIN';
      melde('VERALTET', 'aufgeraeumt, alles aktuell', l_n = 0 AND l_n2 = v_laeufe AND l_n3 = v_prot AND l_da = 0,
            l_n || ' Medien uebrig, ' || l_n2 || ' Laeufe (vorher ' || v_laeufe || '), ' || l_n3 ||
            ' Protokollzeilen (vorher ' || v_prot || '), nicht aktuell: ' || l_da);
    EXCEPTION
      WHEN OTHERS THEN
        melde('VERALTET', 'aufgeraeumt, alles aktuell', FALSE, fehlertext);
    END;
  END IF;

  -- ================================================================ ENDE
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 105 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);
END;
/
