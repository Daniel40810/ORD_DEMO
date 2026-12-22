-- ===========================================================================
-- ORD_DEMO - Stufe 7c / 104: Selbsttest Textauszug (als ORD_DEMO)
--
-- Teil 1 der Stufe 7c: prueft ORDX_FORMAT.textauszug (ORDX 0.7.1) an allen
-- Dokumenten des Manifests - Archiv, Fehlerfaelle, Pruef-Dokumente (BFILE aus
-- ORD_DEMO_MEDIEN) - gegen media/texte.json (Textlauf der Engine ausserhalb der
-- Datenbank) und gegen die Sollwerte des Medien-Generators (manifest.json,
-- "text" ab Nachtrag 7c, "suchbegriffe" seit 2c). Braucht kein geladenes
-- Archiv; nur QUELLE liest dort D09 (ohne Archiv: INFO).
--
-- ENGINE    ORDX 0.7.x ab 0.7.1, Teilstufe ab 7c, Java = PL/SQL
-- LESEN     jedes Dokument: Status, Zeichen, Woerter, Befunde und SHA-256 des
--           Textes wie ausserhalb der Datenbank
-- SOLL      Wortzahl wie vom Generator geschrieben, jeder Suchbegriff im Text
-- QUELLE    derselbe Text aus BFILE, BLOB, ORDSource und aus dem Archiv
-- JSON      die Analyse selbst bleibt ohne text_... (wie 0.7.0)
-- FEHLER    Bild (ORDX-0520, ORA-20706), leer (20701), NULL (20705), Text mit
--           Endung .pdf (20702): Status FEHLER, Text NULL, keine Ausnahme
--
-- Der Volltext im Archiv (KA_TEXT, KA_SUCHE, Indizes) kommt mit Teil 2 dazu.
-- Schreibt nichts (nur temporaere LOBs).
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 104 Selbsttest Stufe 7c: Textauszug aus Dokumenten ===
-- Fehlt ORDX 0.7.1, laesst sich der Test nicht uebersetzen (PLS-00302): vorher sagen, warum
DECLARE
  l_n PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_n
    FROM all_procedures
   WHERE owner = 'ORDX' AND object_name = 'ORDX_FORMAT' AND procedure_name = 'TEXTAUSZUG';
  IF l_n = 0 THEN
    DBMS_OUTPUT.PUT_LINE('-> TEIL 104 LAEUFT NICHT: ORDX ' || ordx.ordx_info.version || ' kennt textauszug nicht. '
                         || 'Erst als SYS: @install/stufe7c_ordx.sql');
    DBMS_OUTPUT.PUT_LINE('   Die folgenden Meldungen PLS-00302 sind die Folge davon.');
  END IF;
END;
/
DECLARE
  c_sep      CONSTANT VARCHAR2(1)   := CHR(31);
  c_dir      CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_d09      CONSTANT VARCHAR2(100) := 'dokumente/d09_leuchtturm_dahmeshoeved_merkblatt.pdf';
  c_b01      CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';
  c_f09      CONSTANT VARCHAR2(100) := 'fehlerfaelle/f09_text_mit_endung_pdf.pdf';

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_t0       TIMESTAMP := SYSTIMESTAMP;
  l_soll     CLOB;
  l_manifest CLOB;
  l_json     VARCHAR2(32767);
  l_text     CLOB;
  l_blob     BLOB;
  l_abw      VARCHAR2(3000);
  l_codes    VARCHAR2(1000);
  l_codes2   VARCHAR2(1000);
  l_sha      VARCHAR2(64);
  l_sha2     VARCHAR2(64);
  l_n        PLS_INTEGER;
  l_n2       PLS_INTEGER;
  l_quelle   ORDSYS.ORDSource;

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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 54) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION fehlertext RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK, 1, 2000);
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
      p_liste := p_liste || CASE WHEN p_liste IS NOT NULL THEN '; ' END || SUBSTR(p_text, 1, 300);
    END IF;
  END dazu;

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

  -- Datei als temporaerer BLOB
  FUNCTION laden(p_datei VARCHAR2) RETURN BLOB IS
    l_b  BLOB;
    l_f  BFILE := BFILENAME(c_dir, p_datei);
    l_z  INTEGER := 1;
    l_q  INTEGER := 1;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_b, TRUE);
    DBMS_LOB.FILEOPEN(l_f, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_b, l_f, DBMS_LOB.LOBMAXSIZE, l_z, l_q);
    DBMS_LOB.FILECLOSE(l_f);
    RETURN l_b;
  END laden;

  PROCEDURE frei(p IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p);
    END IF;
    p := NULL;
  END frei;

  -- SHA-256 eines CLOB in UTF-8 (ueber ORDX_SOURCE.pruefsumme; ORD_DEMO hat kein DBMS_CRYPTO)
  FUNCTION sha_clob(p CLOB) RETURN VARCHAR2 IS
    l_b   BLOB;
    l_z   INTEGER := 1;
    l_q   INTEGER := 1;
    l_ctx INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_w   INTEGER;
    l_r   VARCHAR2(64);
  BEGIN
    IF p IS NULL THEN
      RETURN NULL;
    END IF;
    DBMS_LOB.CREATETEMPORARY(l_b, TRUE);
    IF DBMS_LOB.GETLENGTH(p) > 0 THEN
      DBMS_LOB.CONVERTTOBLOB(l_b, p, DBMS_LOB.LOBMAXSIZE, l_z, l_q, NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_w);
    END IF;
    l_r := LOWER(ordx.ordx_source.pruefsumme(ORDSYS.ORDSource(l_b, 'LOCAL', NULL, NULL, SYSDATE, 1)));
    DBMS_LOB.FREETEMPORARY(l_b);
    RETURN l_r;
  END sha_clob;

  -- die Codes der Befunde, mit Komma (JSON des Ergebnisses)
  FUNCTION codes(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_liste JSON_ARRAY_T := JSON_OBJECT_T.parse(p_json).get_array('befunde');
    l_r     VARCHAR2(1000);
  BEGIN
    FOR i IN 0 .. l_liste.get_size - 1 LOOP
      l_r := l_r || CASE WHEN i > 0 THEN ',' END || TREAT(l_liste.get(i) AS JSON_OBJECT_T).get_string('code');
    END LOOP;
    RETURN l_r;
  END codes;

  -- der Dateiname ohne Ordner
  FUNCTION name(p_datei VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_SUBSTR(p_datei, '[^/]+$');
  END name;

  -- Status FEHLER mit dieser Nummer, Text NULL
  PROCEDURE fehler(p_test VARCHAR2, p_nummer PLS_INTEGER) IS
  BEGIN
    melde('FEHLER', p_test || ' (ORA-' || p_nummer || ')',
          ja(ordx.ordx_fehler.status(l_json) = 'FEHLER' AND l_text IS NULL
             AND ordx.ordx_format.wert(l_json, 'fehlernummer') = TO_CHAR(p_nummer)),
          ordx.ordx_format.wert(l_json, 'fehlertext') || CASE WHEN l_text IS NOT NULL THEN ' - Text nicht NULL' END);
    frei(l_text);
  END fehler;

BEGIN
  -- ============================================================== ENGINE
  BEGIN
    melde('ENGINE', 'Version 0.7.x ab 0.7.1, Teilstufe ab 7c, Java = PL/SQL',
          ja(REGEXP_LIKE(ordx.ordx_info.version, '^0\.7\.[1-9]') AND ordx.ordx_info.teilstufe >= '7c'
             AND ordx.ordx_info.engine_version = ordx.ordx_info.version),
          'PL/SQL ' || ordx.ordx_info.version || ', Java ' || NVL(ordx.ordx_info.engine_version, '-') ||
          ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version 0.7.x ab 0.7.1, Teilstufe ab 7c, Java = PL/SQL', FALSE, fehlertext);
  END;

  -- =============================================================== LESEN
  BEGIN
    l_soll := json_laden('texte.json');
  EXCEPTION
    WHEN OTHERS THEN
      l_soll := NULL;
      melde('LESEN', 'media/texte.json', FALSE,
            SQLERRM || ' - erst den Prueflauf der Engine laufen lassen (NetBeans: ORDX_Engine, Run)');
  END;
  IF l_soll IS NOT NULL THEN
    BEGIN
      l_n := 0;
      l_n2 := 0;
      l_abw := NULL;
      FOR s IN (SELECT j.kennung, j.datei, j.status, j.zeichen, j.woerter, j.text_sha256, j.befunde
                  FROM JSON_TABLE(l_soll, '$.dokumente[*]'
                         COLUMNS (kennung     VARCHAR2(20)  PATH '$.kennung',
                                  datei       VARCHAR2(400) PATH '$.datei',
                                  status      VARCHAR2(10)  PATH '$.status',
                                  zeichen     NUMBER        PATH '$.zeichen',
                                  woerter     NUMBER        PATH '$.woerter',
                                  text_sha256 VARCHAR2(64)  PATH '$.text_sha256',
                                  befunde     VARCHAR2(400) FORMAT JSON PATH '$.befunde')) j
                 ORDER BY j.kennung) LOOP
        l_n := l_n + 1;
        l_json := ordx.ordx_format.textauszug(BFILENAME(c_dir, s.datei), name(s.datei), l_text);
        l_sha := sha_clob(l_text);
        l_codes := codes(l_json);
        -- im Soll eine Liste von Texten: ["ORDX-0112"]
        l_codes2 := REGEXP_REPLACE(s.befunde, '[]" []');
        IF ordx.ordx_fehler.status(l_json) = s.status
           AND NVL(l_sha, '-') = NVL(s.text_sha256, '-')
           AND NVL(DBMS_LOB.GETLENGTH(l_text), -1) = NVL(s.zeichen, -1)
           AND NVL(ordx.ordx_format.wert(l_json, 'text_woerter'), '-') = NVL(TO_CHAR(s.woerter), '-')
           AND NVL(l_codes, '-') = NVL(l_codes2, '-') THEN
          l_n2 := l_n2 + 1;
        ELSE
          dazu(l_abw, s.kennung || ': ' || ordx.ordx_fehler.status(l_json) || ' ' || DBMS_LOB.GETLENGTH(l_text)
                      || ' Zeichen ' || ordx.ordx_format.wert(l_json, 'text_woerter') || ' Woerter ' || l_codes
                      || ' SHA ' || SUBSTR(l_sha, 1, 12) || ', soll ' || s.status || ' ' || s.zeichen || ' '
                      || s.woerter || ' ' || l_codes2 || ' SHA ' || SUBSTR(s.text_sha256, 1, 12));
        END IF;
        frei(l_text);
      END LOOP;
      melde('LESEN', 'jedes Dokument wie ausserhalb (texte.json)', l_n > 0 AND l_n = l_n2,
            l_n2 || ' von ' || l_n || ' Dokumenten Zeichen fuer Zeichen gleich'
            || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('LESEN', 'jedes Dokument wie ausserhalb (texte.json)', FALSE, fehlertext);
    END;
  END IF;

  -- ================================================================ SOLL
  BEGIN
    l_manifest := json_laden('manifest.json');
    DECLARE
      l_dok      PLS_INTEGER := 0;
      l_woerter  PLS_INTEGER := 0;
      l_begriffe PLS_INTEGER := 0;
      l_gefunden PLS_INTEGER := 0;
      l_fehlt    VARCHAR2(3000);
    BEGIN
      l_abw := NULL;
      FOR m IN (SELECT j.id, j.datei, j.woerter, j.begriffe
                  FROM JSON_TABLE(l_manifest, '$.medien[*]'
                         COLUMNS (id       VARCHAR2(10)   PATH '$.id',
                                  datei    VARCHAR2(400)  PATH '$.datei',
                                  woerter  NUMBER         PATH '$.text.woerter',
                                  begriffe VARCHAR2(2000) FORMAT JSON PATH '$.soll.suchbegriffe')) j
                 WHERE j.woerter IS NOT NULL
                 ORDER BY j.id) LOOP
        l_dok := l_dok + 1;
        l_json := ordx.ordx_format.textauszug(BFILENAME(c_dir, m.datei), name(m.datei), l_text);
        IF ordx.ordx_format.wert(l_json, 'text_woerter') = TO_CHAR(m.woerter) THEN
          l_woerter := l_woerter + 1;
        ELSE
          dazu(l_abw, m.id || ' ' || NVL(ordx.ordx_format.wert(l_json, 'text_woerter'), 'kein Text') || ', soll '
                      || m.woerter);
        END IF;
        IF m.begriffe IS NOT NULL THEN
          FOR b IN (SELECT t.wort FROM JSON_TABLE(m.begriffe, '$[*]' COLUMNS (wort VARCHAR2(200) PATH '$')) t) LOOP
            l_begriffe := l_begriffe + 1;
            IF NVL(DBMS_LOB.INSTR(l_text, b.wort), 0) > 0 THEN
              l_gefunden := l_gefunden + 1;
            ELSE
              dazu(l_fehlt, m.id || ' ' || b.wort);
            END IF;
          END LOOP;
        END IF;
        frei(l_text);
      END LOOP;
      IF l_dok = 0 THEN
        melde('SOLL', 'Sollwerte des Generators', FALSE,
              'manifest.json ohne "text" - Medien-Generator ab Nachtrag 7c laufen lassen');
      ELSE
        melde('SOLL', 'Wortzahl wie vom Generator geschrieben', l_dok = l_woerter,
              l_woerter || ' von ' || l_dok || ' Dokumenten' || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
        melde('SOLL', 'jeder Suchbegriff steht im Text', l_begriffe > 0 AND l_begriffe = l_gefunden,
              l_gefunden || ' von ' || l_begriffe || ' Suchbegriffen'
              || CASE WHEN l_fehlt IS NOT NULL THEN ' - fehlt: ' || l_fehlt END);
      END IF;
    END;
  EXCEPTION
    WHEN OTHERS THEN
      melde('SOLL', 'Sollwerte des Generators', FALSE, fehlertext);
  END;

  -- ============================================================== QUELLE
  BEGIN
    l_json := ordx.ordx_format.textauszug(BFILENAME(c_dir, c_d09), NULL, l_text);
    l_sha := sha_clob(l_text);
    frei(l_text);
    l_blob := laden(c_d09);
    l_json := ordx.ordx_format.textauszug(l_blob, NULL, l_text);
    l_sha2 := sha_clob(l_text);
    melde('QUELLE', 'D09: BLOB wie BFILE', ja(l_sha = l_sha2),
          ordx.ordx_format.wert(l_json, 'text_woerter') || ' Woerter, ' || ordx.ordx_format.wert(l_json, 'seiten')
          || ' Seite(n), SHA ' || SUBSTR(l_sha2, 1, 12));
    frei(l_text);
    l_json := ordx.ordx_format.textauszug(ORDSYS.ORDSource(l_blob, 'LOCAL', NULL, name(c_d09), SYSDATE, 1), l_text);
    l_sha2 := sha_clob(l_text);
    frei(l_text);
    l_json := ordx.ordx_format.textauszug(ORDSYS.ORDSource(NULL, 'FILE', c_dir, c_d09, SYSDATE, 0), l_text);
    melde('QUELLE', 'D09: ORDSource lokal und als Datei', ja(l_sha = l_sha2 AND l_sha = sha_clob(l_text)),
          NVL(ordx.ordx_format.wert(l_json, 'fehlertext'), 'beide SHA ' || SUBSTR(l_sha2, 1, 12)));
    frei(l_text);
    DBMS_LOB.FREETEMPORARY(l_blob);
    BEGIN
      SELECT d.dokument.source INTO l_quelle
        FROM ka_dokument d JOIN ka_medium m ON m.medium_id = d.medium_id
       WHERE m.kennung = 'D09';
      l_json := ordx.ordx_format.textauszug(l_quelle, l_text);
      l_sha2 := sha_clob(l_text);
      melde('QUELLE', 'D09 aus dem Archiv', ja(l_sha = l_sha2),
            NVL(ordx.ordx_format.wert(l_json, 'fehlertext'), 'SHA ' || SUBSTR(l_sha2, 1, 12)));
      frei(l_text);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        melde('QUELLE', 'D09 aus dem Archiv', NULL, 'Archiv nicht geladen');
    END;
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'D09 aus allen Quellen', FALSE, fehlertext);
  END;

  -- ================================================================ JSON
  BEGIN
    l_json := ordx.ordx_format.analysieren(BFILENAME(c_dir, c_d09), NULL, NULL);
    melde('JSON', 'analysieren bleibt ohne text_... (wie 0.7.0)',
          ja(ordx.ordx_format.wert(l_json, 'text_woerter') IS NULL AND ordx.ordx_format.wert(l_json, 'format') = 'PDF'),
          SUBSTR(l_json, 1, 160));
  EXCEPTION
    WHEN OTHERS THEN
      melde('JSON', 'analysieren bleibt ohne text_... (wie 0.7.0)', FALSE, fehlertext);
  END;

  -- ============================================================== FEHLER
  BEGIN
    l_json := ordx.ordx_format.textauszug(BFILENAME(c_dir, c_b01), NULL, l_text);
    fehler('Bild hat keinen Text', 20706);
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    l_json := ordx.ordx_format.textauszug(l_blob, 'leer.txt', l_text);
    fehler('leerer Inhalt', 20701);
    DBMS_LOB.FREETEMPORARY(l_blob);
    l_blob := NULL;
    l_json := ordx.ordx_format.textauszug(l_blob, 'a.txt', l_text);
    fehler('BLOB ist NULL', 20705);
    l_json := ordx.ordx_format.textauszug(BFILENAME(c_dir, 'dokumente/gibt_es_nicht.txt'), NULL, l_text);
    fehler('Datei fehlt', 20705);
    l_json := ordx.ordx_format.textauszug(BFILENAME(c_dir, c_f09), NULL, l_text);
    fehler('Text mit Endung .pdf (F09)', 20702);
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'wirft nicht, meldet im JSON', FALSE, fehlertext);
  END;

  -- ================================================================ ENDE
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 104 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  frei(l_soll);
  frei(l_manifest);
END;
/
