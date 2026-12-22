-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 92: Selbsttest ORDX-Kern als ORD_DEMO (Stand 3c)
--
-- ENGINE    Version PL/SQL = Java, Formatkatalog ORDX_FORMATE
-- QUELLE    ORDX_SOURCE: Fabrikfunktionen, Lesemethoden, Laenge, Pruefsumme
-- FORMAT    ORDX_FORMAT/ORDX_FEHLER: BLOB, BFILE, ORDSource, erwartete Art,
--           fehlende Datei, HTTP-Quelle, ungueltige Option
-- MEDIUM    Manifest-Abgleich: alle Medien aus media/manifest.json ueber
--           FILE-Quellen analysieren (Struktur, mit Pruefsumme) und jeden
--           Soll-Schluessel vergleichen - seit 3b Masse, Inhalts- und
--           Kompressionsformat, Einzelbilder, EXIF/XMP/GPS der Bilder, seit 3c
--           alle Eigenschaften von Ton, Film und Dokument und die 42
--           Pruefdateien (media/varianten). Pixel- und Ton-Pruefsumme
--           vergleichen 93 und 94 (volle Pruefung). sprache liefert ORDX nur
--           aus Angaben im Dokument; ohne Angabe kommt sie mit Stufe 7 (wird
--           gezaehlt, nicht verglichen). Bei Fehlerfaellen wird der Status mit
--           der Erwartung verglichen, sobald die Teilstufe dafuer erreicht
--           ist (Liste unten, gleich wie im Prueflauf der Engine).
--
-- Nur lesend, aendert nichts in der Datenbank.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 92 Selbsttest Stufe 3: ORDX-Kern ===
DECLARE
  c_sep      CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir      CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';

  TYPE t_text_liste IS TABLE OF VARCHAR2(10) INDEX BY VARCHAR2(10);
  TYPE t_zaehler    IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(40);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;

  l_spaeter  t_text_liste;
  l_offen    t_zaehler;
  l_stufe7   PLS_INTEGER := 0;
  l_manifest CLOB;
  l_json     VARCHAR2(32767);
  l_obj      JSON_OBJECT_T;
  l_text     VARCHAR2(4000);
  l_text2    VARCHAR2(4000);
  l_n        NUMBER;
  l_quelle   ORDSYS.ORDSource;
  l_blob     BLOB;
  l_b01      VARCHAR2(200);
  l_b01_sha  VARCHAR2(64);
  l_b01_n    NUMBER;
  l_t0       TIMESTAMP;

  -- Medien-Abgleich
  l_medien     PLS_INTEGER := 0;
  l_bestanden  PLS_INTEGER := 0;
  l_vergleiche PLS_INTEGER := 0;

  -- p_ok: TRUE = OK, FALSE = FEHLER, NULL = INFO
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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 9) || RPAD(p_test, 50) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  -- Pflichtpruefung: ein NULL-Vergleich zaehlt als FEHLER, nicht als INFO
  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY TO SECOND := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((EXTRACT(MINUTE FROM l_d) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  FUNCTION feld(p_json VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    IF NOT l.has(p_name) OR l.get(p_name).is_null() THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN l.get(p_name).is_string() THEN l.get_string(p_name)
                ELSE l.get(p_name).to_string() END;
  END feld;

  -- kurze Zusammenfassung eines Ergebnisses
  FUNCTION kurz(p_json VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN feld(p_json, 'status') || ' ' || NVL(feld(p_json, 'format'), '-') || ' ' ||
           NVL(feld(p_json, 'fehlertext'), '');
  END kurz;

  FUNCTION gleich(a JSON_ELEMENT_T, b JSON_ELEMENT_T) RETURN BOOLEAN IS
  BEGIN
    IF a IS NULL OR a.is_null() THEN
      RETURN b IS NULL OR b.is_null();
    END IF;
    IF b IS NULL OR b.is_null() THEN
      RETURN FALSE;
    END IF;
    IF a.is_number() AND b.is_number() THEN
      RETURN a.to_number() = b.to_number();
    END IF;
    RETURN a.to_string() = b.to_string();
  END gleich;

  FUNCTION element(p_obj JSON_OBJECT_T, p_name VARCHAR2) RETURN JSON_ELEMENT_T IS
  BEGIN
    RETURN CASE WHEN p_obj.has(p_name) THEN p_obj.get(p_name) END;
  END element;

  -- Ein Medium aus dem Manifest gegen ORDX pruefen
  PROCEDURE medium(p_id VARCHAR2, p_art VARCHAR2, p_datei VARCHAR2,
                   p_fehlerfall VARCHAR2, p_soll VARCHAR2) IS
    l_soll   JSON_OBJECT_T := JSON_OBJECT_T.parse(p_soll);
    l_ist    JSON_OBJECT_T;
    l_keys   JSON_KEY_LIST;
    l_key    VARCHAR2(40);
    l_abw    VARCHAR2(4000);
    l_erw    VARCHAR2(10);
    l_status VARCHAR2(10);
    l_ist_js VARCHAR2(32767);
    l_hinw   VARCHAR2(200);

    PROCEDURE vergleiche(p_name VARCHAR2, a JSON_ELEMENT_T, b JSON_ELEMENT_T) IS
    BEGIN
      l_vergleiche := l_vergleiche + 1;
      IF NOT gleich(a, b) THEN
        l_abw := SUBSTR(l_abw || p_name || ' soll=' ||
                        CASE WHEN a IS NULL THEN 'null' ELSE a.to_string() END || ' ist=' ||
                        CASE WHEN b IS NULL THEN 'null' ELSE b.to_string() END || '; ', 1, 2000);
      END IF;
    END vergleiche;
  BEGIN
    l_medien := l_medien + 1;
    l_ist_js := ordx.ordx_format.analysieren(
                  ordx.ordx_source.init('FILE', c_dir, p_datei), 'pruefsumme=ja');
    l_ist := JSON_OBJECT_T.parse(l_ist_js);

    vergleiche('format', element(l_soll, 'format'), element(l_ist, 'format'));
    vergleiche('mime', element(l_soll, 'mime'), element(l_ist, 'mime'));
    IF l_soll.has('format') AND NOT l_soll.get('format').is_null() THEN
      l_vergleiche := l_vergleiche + 1;
      IF NVL(l_ist.get_string('art'), '-') <> p_art THEN
        l_abw := SUBSTR(l_abw || 'art soll=' || p_art || ' ist=' || NVL(l_ist.get_string('art'), 'null') || '; ', 1, 2000);
      END IF;
    END IF;

    l_keys := l_soll.get_keys;
    FOR i IN 1 .. l_keys.COUNT LOOP
      l_key := l_keys(i);
      CONTINUE WHEN l_key IN ('pixel_sha256', 'ton_sha256');   -- volle Pruefung in 93/94
      CONTINUE WHEN l_key IN ('fehlerart', 'erwartung', 'erwartung_voll', 'quelle', 'hinweis',
                              'suchbegriffe', 'format', 'mime');
      CONTINUE WHEN l_soll.get(l_key).is_null();
      IF l_ist.has(l_key) THEN
        vergleiche(l_key, l_soll.get(l_key), l_ist.get(l_key));
      ELSIF l_key = 'sprache' THEN
        l_stufe7 := l_stufe7 + 1;   -- ohne Angabe im Dokument: Erkennung am Text in Stufe 7
      ELSE
        l_offen(l_key) := CASE WHEN l_offen.EXISTS(l_key) THEN l_offen(l_key) ELSE 0 END + 1;
      END IF;
    END LOOP;

    l_status := l_ist.get_string('status');
    -- ohne Fehlerfall gilt erwartung in jeder Tiefe (ab 7a: P49 mit kaputtem EXIF warnt)
    l_erw := CASE WHEN p_fehlerfall = 'true' THEN l_soll.get_string('erwartung')
                  ELSE NVL(l_soll.get_string('erwartung'), 'OK') END;
    IF p_fehlerfall = 'true' AND l_spaeter.EXISTS(p_id) THEN
      l_hinw := ' (Status ' || l_erw || ' ab ' || l_spaeter(p_id) || ')';
    ELSE
      l_vergleiche := l_vergleiche + 1;
      IF l_status <> l_erw THEN
        l_abw := SUBSTR(l_abw || 'status soll=' || l_erw || ' ist=' || l_status || '; ', 1, 2000);
      END IF;
    END IF;

    IF l_abw IS NULL THEN
      l_bestanden := l_bestanden + 1;
    END IF;
    melde('MEDIUM', p_id || ' ' || SUBSTR(p_datei, INSTR(p_datei, '/') + 1, 44),
          l_abw IS NULL,
          CASE WHEN l_abw IS NULL
               THEN RPAD(l_status, 8) || NVL(l_ist.get_string('format'), '-') || l_hinw
               ELSE 'ABWEICHUNG ' || l_abw END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIUM', p_id || ' ' || p_datei, FALSE, SQLERRM || ' ' || SUBSTR(l_ist_js, 1, 500));
  END medium;

  PROCEDURE manifest_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_datei BFILE := BFILENAME(c_dir, 'manifest.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_manifest, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_manifest, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  END manifest_laden;

BEGIN
  -- Fehlerfaelle, deren Status erst eine spaetere Teilstufe pruefen kann
  -- (gleiche Liste wie com.dan.ordx.werkzeug.Prueflauf)
  l_spaeter('F14') := '4';    -- Dublette: braucht den Archivbestand

  -- -------------------------------------------------------------- ENGINE
  BEGIN
    l_text  := ordx.ordx_info.version;
    l_text2 := ordx.ordx_info.engine_version;
    melde('ENGINE', 'Version PL/SQL = Java-Engine', ja(l_text = l_text2),
          'PL/SQL ' || l_text || ', Java ' || NVL(l_text2, '(nicht erreichbar)') ||
          ', Stufe ' || ordx.ordx_info.stufe || ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version PL/SQL = Java-Engine', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT COUNT(*), COUNT(CASE WHEN sqlmm_katalog = 'JA' THEN 1 END),
           LISTAGG(CASE WHEN art = 'BILD' AND sqlmm_katalog = 'NEIN' THEN format END, ',')
      INTO l_n, l_b01_n, l_text
      FROM ordx.ordx_formate;
    melde('ENGINE', 'Formatkatalog ORDX_FORMATE', ja(l_n = 27 AND l_b01_n = 12),
          l_n || ' Formate, davon ' || l_b01_n || ' Bildformate im SQL/MM-Katalog' ||
          CASE WHEN l_text IS NOT NULL THEN '; Bild ohne SQL/MM: ' || l_text END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Formatkatalog ORDX_FORMATE', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------ MANIFEST
  BEGIN
    manifest_laden;
    SELECT datei, sha256, bytes
      INTO l_b01, l_b01_sha, l_b01_n
      FROM JSON_TABLE(l_manifest, '$.medien[*]'
             COLUMNS (id     VARCHAR2(10)  PATH '$.id',
                      datei  VARCHAR2(400) PATH '$.datei',
                      sha256 VARCHAR2(64)  PATH '$.soll.sha256',
                      bytes  NUMBER        PATH '$.soll.bytes'))
     WHERE id = 'B01';
    SELECT JSON_VALUE(l_manifest, '$.version') INTO l_text FROM dual;
    melde('ENGINE', 'manifest.json gelesen (Stand 7a)', ja(l_text >= '7a'),
          'Manifest ' || l_text || ', B01 = ' || l_b01 ||
          CASE WHEN NOT ja(l_text >= '7a') THEN
            ' - Medien-Generator neu laufen lassen (Nachtrag 7a: Pruefbilder P43-P51)' END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'manifest.json gelesen (Stand 7a)', FALSE, SQLERRM);
  END;

  -- -------------------------------------------------------------- QUELLE
  BEGIN
    l_quelle := ordx.ordx_source.init;
    melde('QUELLE', 'init: leere lokale Quelle',
          ja(ordx.ordx_source.is_local(l_quelle) AND ordx.ordx_source.quellart(l_quelle) = 'LOCAL'
          AND ordx.ordx_source.get_content_length(l_quelle) = 0),
          'local=' || l_quelle.local || ', Laenge ' || ordx.ordx_source.get_content_length(l_quelle));
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'init: leere lokale Quelle', FALSE, SQLERRM);
  END;

  BEGIN
    l_quelle := ordx.ordx_source.init('file', 'ord_demo_medien', l_b01);
    melde('QUELLE', 'init(FILE ...): Datei im Unterordner',
          ja(NOT ordx.ordx_source.is_local(l_quelle) AND ordx.ordx_source.quellart(l_quelle) = 'FILE'
          AND ordx.ordx_source.get_content_length(l_quelle) = l_b01_n
          AND ordx.ordx_source.get_source_location(l_quelle) = c_dir),
          ordx.ordx_source.get_source_information(l_quelle) || ', ' ||
          ordx.ordx_source.get_content_length(l_quelle) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'init(FILE ...): Datei im Unterordner', FALSE, SQLERRM);
  END;

  BEGIN
    l_t0 := SYSTIMESTAMP;
    l_text := ordx.ordx_source.pruefsumme(l_quelle);
    melde('QUELLE', 'pruefsumme: FILE-Quelle (DBMS_CRYPTO)', ja(l_text = l_b01_sha),
          l_text || ', ' || ms_seit(l_t0) || ' ms');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'pruefsumme: FILE-Quelle (DBMS_CRYPTO)', FALSE, SQLERRM);
  END;

  DECLARE
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_datei BFILE := BFILENAME(c_dir, l_b01);
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    DBMS_LOB.FILECLOSE(l_datei);
    l_quelle := ordx.ordx_source.aus_blob(l_blob, 'b01.jpg');
    melde('QUELLE', 'aus_blob: lokale Quelle, Pruefsumme',
          ja(ordx.ordx_source.is_local(l_quelle) AND ordx.ordx_source.pruefsumme(l_quelle) = l_b01_sha
          AND ordx.ordx_source.get_source_name(l_quelle) = 'b01.jpg'),
          ordx.ordx_source.get_content_length(l_quelle) || ' Byte, Name ' ||
          ordx.ordx_source.get_source_name(l_quelle));
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'aus_blob: lokale Quelle, Pruefsumme', FALSE, SQLERRM);
  END;

  BEGIN
    l_quelle := ordx.ordx_source.aus_blob(l_blob, 'b01.jpg');
    l_text := 'ohne Fehler';
    BEGIN
      DECLARE
        l_bf BFILE := ordx.ordx_source.get_bfile(l_quelle);
      BEGIN
        NULL;
      END;
    EXCEPTION
      WHEN ordx.ordx_fehler.e_aufruf THEN
        l_text := SQLERRM;
    END;
    melde('QUELLE', 'get_bfile auf lokaler Quelle (ORA-20707)', ja(l_text LIKE 'ORA-20707%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'get_bfile auf lokaler Quelle (ORA-20707)', FALSE, SQLERRM);
  END;

  -- -------------------------------------------------------------- FORMAT
  BEGIN
    l_json := ordx.ordx_format.erkennen(l_blob);
    melde('FORMAT', 'erkennen(BLOB) ohne Namen', ja(feld(l_json, 'format') = 'JFIF'
          AND feld(l_json, 'status') = 'OK' AND feld(l_json, 'endung') IS NULL), kurz(l_json));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'erkennen(BLOB) ohne Namen', FALSE, SQLERRM);
  END;

  BEGIN
    l_json := ordx.ordx_format.erkennen(BFILENAME(c_dir, l_b01));
    melde('FORMAT', 'erkennen(BFILE), Name aus dem BFILE', ja(feld(l_json, 'format') = 'JFIF'
          AND feld(l_json, 'endung') = 'jpg' AND feld(l_json, 'bytes') = TO_CHAR(l_b01_n)), kurz(l_json));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'erkennen(BFILE), Name aus dem BFILE', FALSE, SQLERRM);
  END;

  BEGIN
    l_json := ordx.ordx_format.pruefen(ordx.ordx_source.aus_blob(l_blob, 'b01.jpg'));
    melde('FORMAT', 'pruefen(ORDSource): mit Pruefsumme', ja(feld(l_json, 'sha256') = l_b01_sha
          AND ordx.ordx_format.letztes_ergebnis = l_json), kurz(l_json) || ' sha256 ' ||
          SUBSTR(feld(l_json, 'sha256'), 1, 12) || '...');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'pruefen(ORDSource): mit Pruefsumme', FALSE, SQLERRM);
  END;

  BEGIN
    l_json := ordx.ordx_format.analysieren(l_blob, 'b01.jpg', 'art=AUDIO');
    l_text := 'keine Ausnahme';
    BEGIN
      ordx.ordx_fehler.pruefen(l_json);
    EXCEPTION
      WHEN ordx.ordx_fehler.e_art THEN
        l_text := SQLERRM;
    END;
    melde('FORMAT', 'erwartete Art AUDIO fuer ein JPEG (ORA-20703)',
          ja(feld(l_json, 'status') = 'FEHLER' AND l_text LIKE 'ORA-20703: ORDX-0104%'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'erwartete Art AUDIO fuer ein JPEG (ORA-20703)', FALSE, SQLERRM);
  END;

  BEGIN
    l_json := ordx.ordx_format.erkennen(BFILENAME(c_dir, 'bilder/gibt_es_nicht.jpg'));
    melde('FORMAT', 'fehlende Datei: Befund statt Ausnahme',
          ja(feld(l_json, 'status') = 'FEHLER' AND feld(l_json, 'fehlernummer') = '20705'), kurz(l_json));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'fehlende Datei: Befund statt Ausnahme', FALSE, SQLERRM);
  END;

  BEGIN
    l_json := ordx.ordx_format.erkennen(
                ordx.ordx_source.init('HTTP', 'www.example.org/medien', 'b01.jpg'));
    melde('FORMAT', 'HTTP-Quelle wird nicht gelesen (ORA-20705)',
          ja(feld(l_json, 'fehlernummer') = '20705'), kurz(l_json));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'HTTP-Quelle wird nicht gelesen (ORA-20705)', FALSE, SQLERRM);
  END;

  BEGIN
    -- leerer Locator aus ordx_source.init (EMPTY_BLOB in einer Variablen, Befund Selbsttest 3b)
    l_json := ordx.ordx_format.analysieren(ordx.ordx_source.init, 'tiefe=voll; pruefsumme=ja');
    melde('FORMAT', 'leere lokale Quelle (EMPTY_BLOB, ORA-20701)',
          ja(feld(l_json, 'fehlernummer') = '20701' AND feld(l_json, 'bytes') = '0'), kurz(l_json));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'leere lokale Quelle (EMPTY_BLOB, ORA-20701)', FALSE, SQLERRM);
  END;

  BEGIN
    l_json := ordx.ordx_format.analysieren(l_blob, 'b01.jpg', 'tiefe=gruendlich');
    melde('FORMAT', 'ungueltige Option (ORA-20707)',
          ja(feld(l_json, 'fehlernummer') = '20707'), kurz(l_json));
  EXCEPTION
    WHEN OTHERS THEN
      melde('FORMAT', 'ungueltige Option (ORA-20707)', FALSE, SQLERRM);
  END;

  -- -------------------------------------------------------------- MEDIUM
  l_t0 := SYSTIMESTAMP;
  BEGIN
    FOR m IN (SELECT id, art, datei, fehlerfall, soll
                FROM JSON_TABLE(l_manifest, '$.medien[*]'
                       COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                                art        VARCHAR2(10)   PATH '$.art',
                                datei      VARCHAR2(400)  PATH '$.datei',
                                fehlerfall VARCHAR2(5)    PATH '$.fehlerfall',
                                soll       VARCHAR2(4000) FORMAT JSON PATH '$.soll'))) LOOP
      medium(m.id, m.art, m.datei, m.fehlerfall, m.soll);
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIUM', 'Manifest-Abgleich', FALSE, SQLERRM);
  END;

  l_text := NULL;
  l_text2 := l_offen.FIRST;
  WHILE l_text2 IS NOT NULL LOOP
    l_text := SUBSTR(l_text || l_text2 || '=' || l_offen(l_text2) || ' ', 1, 2900);
    l_text2 := l_offen.NEXT(l_text2);
  END LOOP;
  melde('MEDIUM', 'Manifest-Abgleich: ' || l_bestanden || ' von ' || l_medien || ' bestanden',
        l_medien = 143 AND l_bestanden = l_medien,
        l_vergleiche || ' Vergleiche in ' || ms_seit(l_t0) || ' ms');
  melde('MEDIUM', 'Nicht geliefert (offen)', ja(l_text IS NULL), NVL(l_text, 'nichts'));
  melde('MEDIUM', 'sprache ohne Angabe im Dokument (Stufe 7)', NULL,
        l_stufe7 || ' Dokumente: Erkennung am Text kommt mit dem Volltext');

  -- ------------------------------------------------------------ ABSCHLUSS
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 92 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_blob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_blob) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_blob);
  END IF;
  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
END;
/
