-- ===========================================================================
-- ORD_DEMO - Stufe 8a / 33g: Paket KA_MIGRATION (weg von Oracle Multimedia)
--
-- Ueberfuehrt ein Medium aus den Tabellen mit ORDSYS-Typen nach KA_MODERN und
-- KA_MODERN_BILD: der Inhalt als BLOB, alles uebrige als ein Dokument vom Typ
-- JSON. Das klassische Archiv bleibt, wie es ist. Beispiele (als ORD_DEMO):
--   EXEC ka_migration.nachholen                      -- was fehlt oder veraltet ist
--   DECLARE t VARCHAR2(4000); BEGIN t := ka_migration.ueberfuehren('B01'); END;
--   SELECT kennung, aktuell, grund FROM ka_modernstand;
--   SELECT JSON_SERIALIZE(dok PRETTY ORDERED) FROM ka_modern WHERE kennung = 'B01';
--
-- Je Medium in einer Transaktion:
--   1. SHA-256 des Originals; passt er nicht zum Kopfsatz: ORA-20871
--   2. Kopie des Inhalts und SHA-256 der Kopie; weicht er ab: ORA-20872
--   3. ORDX_MODERN analysiert die Kopie (nicht das ORDSYS-Objekt); Format, MIME
--      und Masse muessen zu den ORDSYS-Attributen passen, sonst ein Hinweis
--   4. das Dokument: Kopf, datei, technik, metadaten (EXIF, IPTC, XMP oder die
--      Quellen von Ton, Film und Dokument; bearbeitetes XMP als eigener
--      Abschnitt mit Fassung, Feldern und Wortlaut), position, merkmale, text
--      (nur Sprache und Umfang, der Text bleibt in KA_TEXT), befunde
--   5. dasselbe fuer jede Zeile aus KA_ABLEITUNG, Eltern zuerst
-- Bei einem Medium mit Status FEHLER bleiben technik, format und mime weg wie in
-- den ORDSYS-Attributen; was ORDX fand, steht in befunde und meldung.
--
-- KA_LADEN ruft anlegen am Ende eines Laufs fuer jedes seiner Medien (Schritt
-- MODERN). Was sich danach aendert - Titel, Fassung des XMP, Ableitungen -,
-- zeigt KA_MODERNSTAND, und nachholen zieht es nach.
--
-- Fehler: ORA-20870 Medium gibt es nicht, 20871 Original passt nicht zur
-- Pruefsumme, 20872 Kopie weicht ab.
--
-- AUTHID DEFINER wie KA_LADEN. anlegen schreibt nicht fest, ueberfuehren und
-- nachholen schon.
-- ===========================================================================

PROMPT
PROMPT === 33g ORD_DEMO: Paket KA_MIGRATION ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_migration AUTHID DEFINER AS

  -- Stand des Pakets: '8a'
  FUNCTION stand RETURN VARCHAR2;

  -- Ein Medium ueberfuehren (eine vorhandene Zeile wird ersetzt); schreibt fest.
  -- Liefert die Meldung, mit Hinweisen
  FUNCTION ueberfuehren(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- Alle Medien ueberfuehren, die in KA_MODERN fehlen oder veraltet sind
  -- (p_alles TRUE: alle). Ein Fehler haelt den Lauf nicht an; Ausgabe per
  -- DBMS_OUTPUT
  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE);

  -- JA, wenn die Zeile in KA_MODERN noch passt, NEIN wenn nicht oder wenn sie
  -- fehlt, NULL wenn es das Medium nicht gibt
  FUNCTION aktuell(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- Fuer KA_LADEN: wie ueberfuehren, schreibt aber NICHT fest. p_meldung: Text
  -- fuer das Protokoll; p_warnung: was auffiel (NULL = nichts). Wirft bei
  -- ORA-2087x und Unerwartetem, dann ist nichts geaendert
  PROCEDURE anlegen(p_medium_id NUMBER, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2);

END ka_migration;
/

CREATE OR REPLACE PACKAGE BODY ka_migration AS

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

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(a = b, a IS NULL AND b IS NULL);
  END gleich;

  -- Zeilen eines Textes als JSON-Liste, NULL ohne Text
  FUNCTION zeilen(p_text VARCHAR2) RETURN CLOB IS
    l_a    JSON_ARRAY_T := JSON_ARRAY_T();
    l_rest VARCHAR2(4001) := p_text;
    l_pos  PLS_INTEGER;
  BEGIN
    IF p_text IS NULL THEN
      RETURN NULL;
    END IF;
    WHILE l_rest IS NOT NULL LOOP
      l_pos := INSTR(l_rest || CHR(10), CHR(10));
      IF l_pos > 1 THEN
        l_a.append(SUBSTR(l_rest, 1, l_pos - 1));
      END IF;
      l_rest := SUBSTR(l_rest, l_pos + 1);
    END LOOP;
    RETURN l_a.to_clob;
  END zeilen;

  -- Ergebnis von ORDX_MODERN.analysieren zerlegen. p_technik: die Eigenschaften
  -- mit ihren Typen, ohne das, was im Dokument an anderer Stelle steht. Bei
  -- FEHLER bleiben technik, format und mime leer wie die ORDSYS-Attribute
  PROCEDURE zerlegen(p_analyse JSON, p_status OUT VARCHAR2, p_format OUT VARCHAR2, p_mime OUT VARCHAR2,
                     p_breite OUT NUMBER, p_hoehe OUT NUMBER, p_technik OUT JSON, p_befunde OUT CLOB) IS
    l_o JSON_OBJECT_T := JSON_OBJECT_T(p_analyse);
    l_a JSON_ARRAY_T;

    PROCEDURE ohne(p_name VARCHAR2) IS
    BEGIN
      IF l_o.has(p_name) THEN
        l_o.remove(p_name);
      END IF;
    END ohne;
  BEGIN
    p_status := l_o.get_string('status');
    IF l_o.has('befunde') THEN
      l_a := l_o.get_array('befunde');
      IF l_a.get_size() > 0 THEN
        p_befunde := l_a.to_clob;
      END IF;
    END IF;
    IF p_status = 'FEHLER' THEN
      RETURN;
    END IF;
    p_format := l_o.get_string('format');
    p_mime   := l_o.get_string('mime');
    IF l_o.has('breite') THEN
      p_breite := l_o.get_number('breite');
    END IF;
    IF l_o.has('hoehe') THEN
      p_hoehe := l_o.get_number('hoehe');
    END IF;
    ohne('status');
    ohne('art');
    ohne('format');
    ohne('mime');
    ohne('bytes');
    ohne('endung');
    ohne('befunde');
    ohne('ordx');
    -- was die Datei an Metadaten hat, zeigt der Abschnitt metadaten
    ohne('metadaten');
    ohne('exif');
    ohne('iptc');
    ohne('xmp');
    ohne('gps');
    IF l_o.get_size() > 0 THEN
      p_technik := l_o.to_json;
    END IF;
  END zerlegen;

  -- ---------------------------------------------------- Teile des Dokuments

  -- Metadaten aus KA_METADATEN. Die objektrelational abgelegten Dokumente gehen
  -- ueber ihren Text: so kommen Zahlen, wie sie in der Datei stehen
  PROCEDURE metadaten_lesen(p_medium_id NUMBER, p_metadaten OUT JSON, p_teile OUT VARCHAR2) IS
    x_exif   XMLTYPE;
    x_iptc   XMLTYPE;
    x_xmp    XMLTYPE;
    x_xmpb   XMLTYPE;
    x_medium XMLTYPE;
    l_wort   CLOB;
    l_nr     NUMBER;
    l_von    VARCHAR2(128);
    l_am     DATE;
    j_exif   JSON;
    j_iptc   JSON;
    j_xmp    JSON;
    j_felder JSON;
    j_xmpb   JSON;
    l_o      JSON_OBJECT_T;
    l_k      JSON_KEY_LIST;
  BEGIN
    SELECT CASE WHEN x.exif   IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT x.exif   AS CLOB)) END,
           CASE WHEN x.iptc   IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT x.iptc   AS CLOB)) END,
           CASE WHEN x.xmp    IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT x.xmp    AS CLOB)) END,
           CASE WHEN x.medium IS NOT NULL THEN XMLTYPE(XMLSERIALIZE(CONTENT x.medium AS CLOB)) END,
           CASE WHEN x.bearbeitet_am IS NOT NULL THEN XMLSERIALIZE(CONTENT x.xmp_bearbeitet AS CLOB) END,
           CASE WHEN x.bearbeitet_am IS NOT NULL THEN x.xmp_fassung END,
           x.bearbeitet_von,
           x.bearbeitet_am
      INTO x_exif, x_iptc, x_xmp, x_medium, l_wort, l_nr, l_von, l_am
      FROM ka_metadaten x
     WHERE x.medium_id = p_medium_id;

    IF x_medium IS NOT NULL THEN
      p_metadaten := ordx.ordx_modern.medium_json(x_medium);
      l_o := JSON_OBJECT_T(p_metadaten);
      l_k := l_o.get_keys;
      IF l_o.get_size() = 0 THEN
        p_metadaten := NULL;
      ELSE
        FOR i IN 1 .. l_k.COUNT LOOP
          dazu(p_teile, l_k(i), ', ');
        END LOOP;
      END IF;
      RETURN;
    END IF;

    j_exif := ordx.ordx_modern.exif_json(x_exif);
    j_iptc := ordx.ordx_modern.iptc_json(x_iptc);
    j_xmp  := ordx.ordx_modern.xmp_json(x_xmp);
    IF l_nr IS NOT NULL THEN
      -- j_felder und j_xmpb getrennt: dieselbe Variable im SELECT und hinter
      -- INTO ergab beim Typ JSON JZN-00091 (erster Lauf 8a)
      x_xmpb   := XMLTYPE(l_wort);
      j_felder := ordx.ordx_modern.xmp_json(x_xmpb);
      SELECT JSON_OBJECT('fassung'  VALUE l_nr,
                         'von'      VALUE l_von,
                         'am'       VALUE CAST(l_am AS TIMESTAMP),
                         'felder'   VALUE j_felder,
                         'wortlaut' VALUE l_wort
                         ABSENT ON NULL RETURNING JSON)
        INTO j_xmpb
        FROM dual;
    END IF;
    IF j_exif IS NOT NULL OR j_iptc IS NOT NULL OR j_xmp IS NOT NULL OR j_xmpb IS NOT NULL THEN
      SELECT JSON_OBJECT('exif'           VALUE j_exif,
                         'iptc'           VALUE j_iptc,
                         'xmp'            VALUE j_xmp,
                         'xmp_bearbeitet' VALUE j_xmpb
                         ABSENT ON NULL RETURNING JSON)
        INTO p_metadaten
        FROM dual;
    END IF;
    IF j_exif IS NOT NULL THEN dazu(p_teile, 'exif', ', '); END IF;
    IF j_iptc IS NOT NULL THEN dazu(p_teile, 'iptc', ', '); END IF;
    IF j_xmp  IS NOT NULL THEN dazu(p_teile, 'xmp', ', ');  END IF;
    IF j_xmpb IS NOT NULL THEN dazu(p_teile, 'xmp_bearbeitet (Fassung ' || l_nr || ')', ', '); END IF;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      p_metadaten := NULL;
  END metadaten_lesen;

  FUNCTION position_lesen(p_medium_id NUMBER) RETURN JSON IS
    l_j JSON;
  BEGIN
    SELECT JSON_OBJECT('breite' VALUE p.breite, 'laenge' VALUE p.laenge, 'hoehe' VALUE p.hoehe,
                       'quelle' VALUE p.quelle ABSENT ON NULL RETURNING JSON)
      INTO l_j
      FROM ka_position p
     WHERE p.medium_id = p_medium_id;
    RETURN l_j;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END position_lesen;

  -- Merkmale in der Textform von ORDX, wie ORDX_MODERN.aehnlichkeit sie nimmt
  FUNCTION merkmale_lesen(p_medium_id NUMBER, p_art VARCHAR2) RETURN JSON IS
    l_t VARCHAR2(4000);
    l_1 PLS_INTEGER;
    l_2 PLS_INTEGER;
    l_3 PLS_INTEGER;
    l_farbe      VARCHAR2(4000);
    l_histogramm VARCHAR2(4000);
    l_positionen VARCHAR2(4000);
    l_textur     VARCHAR2(4000);
    l_j JSON;
  BEGIN
    IF p_art = 'BILD' THEN
      SELECT ordx.ordx_si.merkmalstext(b.stillimage) INTO l_t
        FROM ka_bild b
       WHERE b.medium_id = p_medium_id AND b.stillimage IS NOT NULL;
    ELSIF p_art = 'VIDEO' THEN
      SELECT ordx.ordx_si.merkmalstext(v.stillimage) INTO l_t
        FROM ka_video v
       WHERE v.medium_id = p_medium_id AND v.stillimage IS NOT NULL;
    END IF;
    IF l_t IS NULL THEN
      RETURN NULL;
    END IF;
    l_1 := INSTR(l_t, '|', 1, 1);
    l_2 := INSTR(l_t, '|', 1, 2);
    l_3 := INSTR(l_t, '|', 1, 3);
    l_farbe      := SUBSTR(l_t, 1, l_1 - 1);
    l_histogramm := SUBSTR(l_t, l_1 + 1, l_2 - l_1 - 1);
    l_positionen := SUBSTR(l_t, l_2 + 1, l_3 - l_2 - 1);
    l_textur     := SUBSTR(l_t, l_3 + 1);
    SELECT JSON_OBJECT('farbe' VALUE l_farbe, 'histogramm' VALUE l_histogramm, 'positionen' VALUE l_positionen,
                       'textur' VALUE l_textur ABSENT ON NULL RETURNING JSON)
      INTO l_j
      FROM dual;
    RETURN l_j;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END merkmale_lesen;

  -- Sprache und Umfang; der Text selbst bleibt in KA_TEXT
  FUNCTION text_lesen(p_medium_id NUMBER) RETURN JSON IS
    l_j JSON;
  BEGIN
    SELECT JSON_OBJECT('sprache' VALUE t.sprache, 'quelle' VALUE t.sprache_quelle, 'zeichen' VALUE t.zeichen,
                       'woerter' VALUE t.woerter ABSENT ON NULL RETURNING JSON)
      INTO l_j
      FROM ka_text t
     WHERE t.medium_id = p_medium_id;
    RETURN l_j;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END text_lesen;

  FUNCTION schlagworte_lesen(p_medium_id NUMBER) RETURN JSON IS
    l_j JSON;
  BEGIN
    SELECT JSON_ARRAYAGG(w.wort ORDER BY w.nr RETURNING JSON)
      INTO l_j
      FROM (SELECT LEVEL AS nr, TRIM(REGEXP_SUBSTR(k.schlagworte, '[^,]+', 1, LEVEL)) AS wort
              FROM (SELECT schlagworte FROM ka_medium WHERE medium_id = p_medium_id) k
           CONNECT BY LEVEL <= REGEXP_COUNT(k.schlagworte, '[^,]+')) w
     WHERE w.wort IS NOT NULL;
    RETURN l_j;
  END schlagworte_lesen;

  FUNCTION ort_lesen(p_medium_id NUMBER) RETURN JSON IS
    l_j JSON;
  BEGIN
    SELECT JSON_OBJECT('kuerzel' VALUE o.kuerzel, 'name' VALUE o.name, 'gemeinde' VALUE o.gemeinde,
                       'region' VALUE o.region ABSENT ON NULL RETURNING JSON)
      INTO l_j
      FROM ka_medium k
      JOIN ka_ort o ON o.ort_id = k.ort_id
     WHERE k.medium_id = p_medium_id;
    RETURN l_j;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END ort_lesen;

  -- ----------------------------------------------------------------- Bilder

  -- Vorschau, Standbild und Ableitungen eines Mediums nach KA_MODERN_BILD
  PROCEDURE bilder_anlegen(p_medium_id NUMBER, p_anzahl OUT PLS_INTEGER) IS
    l_lob     BLOB;
    l_neu     BLOB;
    l_sha     VARCHAR2(64);
    l_vorher  VARCHAR2(64);
    l_status  VARCHAR2(20);
    l_format  VARCHAR2(40);
    l_mime    VARCHAR2(200);
    l_breite  NUMBER;
    l_hoehe   NUMBER;
    l_bytes   NUMBER;
    l_technik JSON;
    l_wz      JSON;
    l_befunde CLOB;
    l_hinweis CLOB;
    l_eig     CLOB;
    l_wz_kenn VARCHAR2(20);
    l_dok     JSON;
  BEGIN
    p_anzahl := 0;
    -- Eltern vor Kindern (Fremdschluessel ELTERN_ID)
    FOR a IN (SELECT LEVEL AS ebene, k.ableitung_id, k.eltern_id, k.art, k.ablage, k.pruefsumme, k.hinweise,
                     k.wz_text, k.wz_pruefsumme, k.wz_medium_id, k.wz_eigenschaften
                FROM ka_ableitung k
               START WITH k.medium_id = p_medium_id AND k.eltern_id IS NULL
             CONNECT BY PRIOR k.ableitung_id = k.eltern_id
               ORDER SIBLINGS BY k.ableitung_id) LOOP
      IF a.ablage = 'KA_BILD.VORSCHAU' THEN
        SELECT MAX(b.medium_id) INTO l_bytes FROM ka_bild b WHERE b.medium_id = p_medium_id;
        IF l_bytes IS NOT NULL THEN
          SELECT b.vorschau.source.localData INTO l_lob FROM ka_bild b WHERE b.medium_id = p_medium_id;
        ELSE
          l_lob := NULL;
        END IF;
      ELSIF a.ablage = 'KA_VIDEO.STANDBILD' THEN
        SELECT MAX(v.medium_id) INTO l_bytes FROM ka_video v WHERE v.medium_id = p_medium_id;
        IF l_bytes IS NOT NULL THEN
          SELECT v.standbild.source.localData INTO l_lob FROM ka_video v WHERE v.medium_id = p_medium_id;
        ELSE
          l_lob := NULL;
        END IF;
      ELSE
        SELECT k.bild.source.localData INTO l_lob FROM ka_ableitung k WHERE k.ableitung_id = a.ableitung_id;
      END IF;
      l_vorher := ordx.ordx_modern.pruefsumme(l_lob);
      IF a.pruefsumme IS NOT NULL AND NOT gleich(l_vorher, a.pruefsumme) THEN
        RAISE_APPLICATION_ERROR(-20871, 'KA_MIGRATION: Ableitung ' || a.ableitung_id || ' (' || a.art ||
                                        ') passt nicht zu ihrer Pruefsumme in KA_ABLEITUNG');
      END IF;
      INSERT INTO ka_modern_bild (ableitung_id, medium_id, eltern_id, art, inhalt)
      VALUES (a.ableitung_id, p_medium_id, a.eltern_id, a.art, l_lob);
      SELECT b.inhalt INTO l_neu FROM ka_modern_bild b WHERE b.ableitung_id = a.ableitung_id;
      l_sha := ordx.ordx_modern.pruefsumme(l_neu);
      IF NOT gleich(l_sha, l_vorher) THEN
        RAISE_APPLICATION_ERROR(-20872, 'KA_MIGRATION: Kopie der Ableitung ' || a.ableitung_id ||
                                        ' weicht vom Original ab');
      END IF;

      l_format  := NULL;
      l_mime    := NULL;
      l_technik := NULL;
      l_wz      := NULL;
      l_bytes   := NULL;
      IF l_neu IS NOT NULL THEN
        l_bytes := DBMS_LOB.GETLENGTH(l_neu);
        zerlegen(ordx.ordx_modern.analysieren(l_neu), l_status, l_format, l_mime, l_breite, l_hoehe, l_technik,
                 l_befunde);
      END IF;
      IF a.wz_text IS NOT NULL OR a.wz_pruefsumme IS NOT NULL THEN
        l_eig := zeilen(a.wz_eigenschaften);
        SELECT MAX(w.kennung) INTO l_wz_kenn FROM ka_medium w WHERE w.medium_id = a.wz_medium_id;
        SELECT JSON_OBJECT('text'          VALUE a.wz_text,
                           'medium'        VALUE l_wz_kenn,
                           'eigenschaften' VALUE l_eig FORMAT JSON
                           ABSENT ON NULL RETURNING JSON)
          INTO l_wz
          FROM dual;
      END IF;
      l_hinweis := zeilen(a.hinweise);
      SELECT JSON_OBJECT(
               'art'           VALUE k.art,
               'bezeichnung'   VALUE k.bezeichnung,
               'herkunft'      VALUE k.herkunft,
               'rezept'        VALUE k.rezept,
               'befehl'        VALUE k.befehl,
               'wasserzeichen' VALUE l_wz,
               'xmp_fassung'   VALUE k.fassung,
               'datei'         VALUE JSON_OBJECT('mime' VALUE l_mime, 'format' VALUE l_format, 'bytes' VALUE l_bytes,
                                                 'sha256' VALUE l_sha ABSENT ON NULL RETURNING JSON),
               'technik'       VALUE l_technik,
               'hinweise'      VALUE l_hinweis FORMAT JSON,
               'gerechnet_am'  VALUE CAST(k.gerechnet_am AS TIMESTAMP)
               ABSENT ON NULL RETURNING JSON)
        INTO l_dok
        FROM ka_ableitung k
       WHERE k.ableitung_id = a.ableitung_id;
      UPDATE ka_modern_bild b
         SET b.pruefsumme = l_sha,
             b.dok        = l_dok
       WHERE b.ableitung_id = a.ableitung_id;
      p_anzahl := p_anzahl + 1;
    END LOOP;
  END bilder_anlegen;

  -- ---------------------------------------------------------------- anlegen

  PROCEDURE anlegen(p_medium_id NUMBER, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2) IS
    l_kennung VARCHAR2(20);
    l_art     VARCHAR2(10);
    l_mstatus VARCHAR2(12);
    l_datei   VARCHAR2(400);
    l_msha    VARCHAR2(64);
    l_kopf    VARCHAR2(400);
    l_xmp_nr  NUMBER;
    l_bstand  VARCHAR2(60);
    l_form    NUMBER;
    l_lob     BLOB;
    l_neu     BLOB;
    l_vorher  VARCHAR2(64);
    l_sha     VARCHAR2(64);
    l_bytes   NUMBER;
    l_status  VARCHAR2(20);
    l_format  VARCHAR2(40);
    l_mime    VARCHAR2(200);
    l_breite  NUMBER;
    l_hoehe   NUMBER;
    u_format  VARCHAR2(200);
    u_mime    VARCHAR2(4000);
    u_breite  NUMBER;
    u_hoehe   NUMBER;
    j_technik JSON;
    j_meta    JSON;
    j_pos     JSON;
    j_merkm   JSON;
    j_text    JSON;
    j_worte   JSON;
    j_ort     JSON;
    j_dok     JSON;
    l_befunde CLOB;
    l_teile   VARCHAR2(4000);
    l_bilder  PLS_INTEGER;
    l_ms      NUMBER;
    l_version VARCHAR2(20) := kurz(ordx.ordx_info.version, 20);
    l_t0      TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    SAVEPOINT ka_migration_anlegen;
    BEGIN
      SELECT k.kennung, k.art, k.status, k.dateiname, k.pruefsumme
        INTO l_kennung, l_art, l_mstatus, l_datei, l_msha
        FROM ka_medium k
       WHERE k.medium_id = p_medium_id
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20870, 'KA_MIGRATION: Medium ' || p_medium_id || ' gibt es nicht');
    END;
    SELECT q.kopf_stand, q.xmp_fassung, q.bilder_stand, q.form
      INTO l_kopf, l_xmp_nr, l_bstand, l_form
      FROM ka_modernquelle q
     WHERE q.medium_id = p_medium_id;

    -- Inhalt aus dem ORDSYS-Objekt; ohne Detailzeile (Laden abgebrochen) keiner
    BEGIN
      IF l_art = 'BILD' THEN
        SELECT b.bild.source.localData INTO l_lob FROM ka_bild b WHERE b.medium_id = p_medium_id;
      ELSIF l_art = 'AUDIO' THEN
        SELECT a.audio.source.localData INTO l_lob FROM ka_audio a WHERE a.medium_id = p_medium_id;
      ELSIF l_art = 'VIDEO' THEN
        SELECT v.video.source.localData INTO l_lob FROM ka_video v WHERE v.medium_id = p_medium_id;
      ELSE
        SELECT d.dokument.source.localData INTO l_lob FROM ka_dokument d WHERE d.medium_id = p_medium_id;
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_lob := NULL;
    END;
    l_vorher := ordx.ordx_modern.pruefsumme(l_lob);
    IF l_msha IS NOT NULL AND NOT gleich(l_vorher, l_msha) THEN
      RAISE_APPLICATION_ERROR(-20871, 'KA_MIGRATION: ' || l_kennung || ' passt nicht zur Pruefsumme im Kopfsatz');
    END IF;

    -- eine vorhandene Zeile geht mit ihren Bildern (ON DELETE CASCADE)
    DELETE FROM ka_modern WHERE medium_id = p_medium_id;
    INSERT INTO ka_modern (medium_id, kennung, art, inhalt, kopf_stand, xmp_fassung, bilder_stand, ordx_version,
                           form)
    VALUES (p_medium_id, l_kennung, l_art, l_lob, l_kopf, l_xmp_nr, l_bstand, l_version, l_form);
    SELECT n.inhalt INTO l_neu FROM ka_modern n WHERE n.medium_id = p_medium_id;
    l_sha := ordx.ordx_modern.pruefsumme(l_neu);
    IF NOT gleich(l_sha, l_vorher) THEN
      RAISE_APPLICATION_ERROR(-20872, 'KA_MIGRATION: Kopie von ' || l_kennung || ' weicht vom Original ab (SHA-256)');
    END IF;

    -- Technik aus der Kopie, gegen die ORDSYS-Attribute
    IF l_neu IS NOT NULL THEN
      l_bytes := DBMS_LOB.GETLENGTH(l_neu);
      zerlegen(ordx.ordx_modern.analysieren(l_neu, SUBSTR(l_datei, INSTR(l_datei, '/', -1) + 1)), l_status, l_format,
               l_mime, l_breite, l_hoehe, j_technik, l_befunde);
      SELECT u.format, u.mime_type, u.breite, u.hoehe
        INTO u_format, u_mime, u_breite, u_hoehe
        FROM ka_medium_uebersicht u
       WHERE u.medium_id = p_medium_id;
      IF l_mstatus IN ('ANALYSIERT', 'FEHLER')
         AND NOT (gleich(l_format, u_format) AND gleich(l_mime, u_mime)
                  AND gleich(TO_CHAR(l_breite), TO_CHAR(u_breite)) AND gleich(TO_CHAR(l_hoehe), TO_CHAR(u_hoehe))) THEN
        dazu(p_warnung, 'ORDX_MODERN: ' || NVL(l_format, '-') || ' ' || NVL(l_mime, '-') || ' ' || l_breite || 'x' ||
                        l_hoehe || ', ORDSYS-Attribute: ' || NVL(u_format, '-') || ' ' || NVL(u_mime, '-') || ' ' ||
                        u_breite || 'x' || u_hoehe);
      END IF;
    END IF;

    metadaten_lesen(p_medium_id, j_meta, l_teile);
    j_pos   := position_lesen(p_medium_id);
    j_merkm := merkmale_lesen(p_medium_id, l_art);
    j_text  := text_lesen(p_medium_id);
    j_worte := schlagworte_lesen(p_medium_id);
    j_ort   := ort_lesen(p_medium_id);

    SELECT JSON_OBJECT(
             'kennung'        VALUE k.kennung,
             'art'            VALUE k.art,
             'titel'          VALUE k.titel,
             'beschreibung'   VALUE k.beschreibung,
             'sammlung'       VALUE JSON_OBJECT('kuerzel' VALUE s.kuerzel, 'name' VALUE s.name RETURNING JSON),
             'ort'            VALUE j_ort,
             'aufgenommen_am' VALUE CAST(k.aufgenommen_am AS TIMESTAMP),
             'schlagworte'    VALUE j_worte,
             'herkunft'       VALUE k.herkunft,
             'status'         VALUE k.status,
             'meldung'        VALUE k.meldung,
             'dublette_von'   VALUE o.kennung,
             'datei'          VALUE JSON_OBJECT('name' VALUE k.dateiname, 'mime' VALUE l_mime, 'format' VALUE l_format,
                                                'bytes' VALUE l_bytes, 'sha256' VALUE l_sha
                                                ABSENT ON NULL RETURNING JSON),
             'technik'        VALUE j_technik,
             'metadaten'      VALUE j_meta,
             'position'       VALUE j_pos,
             'merkmale'       VALUE j_merkm,
             'text'           VALUE j_text,
             'befunde'        VALUE l_befunde FORMAT JSON
             ABSENT ON NULL RETURNING JSON)
      INTO j_dok
      FROM ka_medium k
      JOIN ka_sammlung s    ON s.sammlung_id = k.sammlung_id
      LEFT JOIN ka_medium o ON o.medium_id   = k.dublette_von
     WHERE k.medium_id = p_medium_id;

    bilder_anlegen(p_medium_id, l_bilder);

    IF j_pos   IS NOT NULL THEN dazu(l_teile, 'position', ', '); END IF;
    IF j_merkm IS NOT NULL THEN dazu(l_teile, 'merkmale', ', '); END IF;
    IF j_text  IS NOT NULL THEN dazu(l_teile, 'text', ', ');     END IF;
    l_ms := ms_seit(l_t0);
    UPDATE ka_modern n
       SET n.dok        = j_dok,
           n.pruefsumme = l_sha,
           n.hinweise   = p_warnung,
           n.dauer_ms   = l_ms
     WHERE n.medium_id = p_medium_id;
    p_meldung := kurz(CASE WHEN l_bytes IS NULL THEN 'ohne Inhalt' ELSE l_bytes || ' Byte, SHA-256 gleich' END ||
                      CASE WHEN l_bilder = 1 THEN ', 1 Bild' WHEN l_bilder > 1 THEN ', ' || l_bilder || ' Bilder' END ||
                      CASE WHEN l_teile IS NOT NULL THEN '; ' || l_teile END, 2000);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SAVEPOINT ka_migration_anlegen;
      RAISE;
  END anlegen;

  -- ------------------------------------------------------------ oeffentlich

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '8a';
  END stand;

  FUNCTION ueberfuehren(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_id      NUMBER;
    l_meldung VARCHAR2(4000);
    l_warnung VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT medium_id INTO l_id FROM ka_medium WHERE kennung = UPPER(TRIM(p_kennung));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20870, 'KA_MIGRATION: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
    END;
    anlegen(l_id, l_meldung, l_warnung);
    COMMIT;
    RETURN kurz(l_meldung || CASE WHEN l_warnung IS NOT NULL THEN ' - ' || l_warnung END);
  END ueberfuehren;

  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE) IS
    TYPE t_zeile IS RECORD (medium_id NUMBER, kennung VARCHAR2(20), art VARCHAR2(10), grund VARCHAR2(200));
    TYPE t_liste IS TABLE OF t_zeile;
    l_liste   t_liste;
    l_alles   PLS_INTEGER := CASE WHEN p_alles THEN 1 ELSE 0 END;
    l_meldung VARCHAR2(4000);
    l_warnung VARCHAR2(4000);
    l_ok      PLS_INTEGER := 0;
    l_warn    PLS_INTEGER := 0;
    l_fehl    PLS_INTEGER := 0;
    l_alle    PLS_INTEGER;
    l_t0      TIMESTAMP := SYSTIMESTAMP;
    l_tm      TIMESTAMP;
  BEGIN
    SELECT s.medium_id, s.kennung, s.art, s.grund
      BULK COLLECT INTO l_liste
      FROM ka_modernstand s
     WHERE l_alles = 1 OR s.aktuell = 'NEIN'
     ORDER BY s.medium_id;
    SELECT COUNT(*) INTO l_alle FROM ka_medium;
    DBMS_OUTPUT.PUT_LINE('KA_MIGRATION: ' || l_liste.COUNT || ' von ' || l_alle || ' Medien zu ueberfuehren');
    FOR i IN 1 .. l_liste.COUNT LOOP
      l_tm := SYSTIMESTAMP;
      BEGIN
        anlegen(l_liste(i).medium_id, l_meldung, l_warnung);
        COMMIT;
        l_ok := l_ok + 1;
        IF l_warnung IS NOT NULL THEN
          l_warn := l_warn + 1;
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD(l_liste(i).kennung, 9) || RPAD(l_liste(i).art, 9) || LPAD(ms_seit(l_tm), 6) ||
                             ' ms  ' || RPAD(NVL(l_liste(i).grund, '-'), 12) || ' ' ||
                             SUBSTR(l_meldung || CASE WHEN l_warnung IS NOT NULL THEN ' - WARNUNG: ' || l_warnung END,
                                    1, 180));
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          ROLLBACK;
          l_fehl := l_fehl + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(l_liste(i).kennung, 9) || RPAD(l_liste(i).art, 9) || 'FEHLER  ' ||
                               SUBSTR(l_meldung, 1, 200));
          IF l_fehl = 1 THEN
            DBMS_OUTPUT.PUT_LINE('         ' || SUBSTR(DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 400));
          END IF;
      END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Ueberfuehrt: ' || l_ok || ' (davon mit Warnung ' || l_warn || ')   FEHLER: ' || l_fehl ||
                         '   schon aktuell: ' || (l_alle - l_liste.COUNT) || '   Dauer: ' ||
                         TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s');
  END nachholen;

  FUNCTION aktuell(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_a VARCHAR2(4);
  BEGIN
    SELECT s.aktuell INTO l_a FROM ka_modernstand s WHERE s.kennung = UPPER(TRIM(p_kennung));
    RETURN l_a;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END aktuell;

END ka_migration;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
