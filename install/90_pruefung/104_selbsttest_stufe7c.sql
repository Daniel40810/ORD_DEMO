-- ===========================================================================
-- ORD_DEMO - Stufe 7c / 104: Selbsttest Textauszug und Volltext (als ORD_DEMO)
--
-- Teil 1: prueft ORDX_FORMAT.textauszug (ORDX 0.7.1) an allen Dokumenten des
-- Manifests - Archiv, Fehlerfaelle, Pruef-Dokumente (BFILE aus
-- ORD_DEMO_MEDIEN) - gegen media/texte.json (Textlauf der Engine ausserhalb der
-- Datenbank) und gegen die Sollwerte des Medien-Generators (manifest.json,
-- "text" ab Nachtrag 7c, "suchbegriffe" seit 2c).
-- Teil 2: prueft Text, Sprache und Suche im geladenen Archiv (KA_TEXT,
-- KA_SUCHTEXT, KA_VOLLTEXT, KA_SUCHE). Ohne Archiv eine INFO-Zeile.
--
-- ENGINE    ORDX 0.7.x ab 0.7.1, Teilstufe ab 7c, Java = PL/SQL
-- LESEN     jedes Dokument: Status, Zeichen, Woerter, Befunde und SHA-256 des
--           Textes wie ausserhalb der Datenbank
-- SOLL      Wortzahl wie vom Generator geschrieben, jeder Suchbegriff im Text
-- QUELLE    derselbe Text aus BFILE, BLOB, ORDSource und aus dem Archiv
-- JSON      die Analyse selbst bleibt ohne text_... (wie 0.7.0)
-- FEHLER    Bild (ORDX-0520, ORA-20706), leer (20701), NULL (20705), Text mit
--           Endung .pdf (20702): Status FEHLER, Text NULL, keine Ausnahme
-- SCHEMA    Tabellen, Sicht, Trigger, Pakete, Stand 7c; beide Text-Indizes
--           gueltig, ohne Fehlerzeilen, nichts ausstehend
-- ABLAGE    KA_TEXT: jedes Dokument mit Inhalt, aktuell, Text wie texte.json
-- SPRACHE   die Sprache des Manifests je Dokument, keine falsche; Kontrolltexte
--           in sechs Sprachen; zu kurzer Text bleibt unbestimmt
-- SUCHE     alle Suchbegriffe finden ihr Dokument; Woerter aus Text und
--           Angaben zusammen, Folge, Muster, Minus, Beugung, Umschrift,
--           unscharf, Art, Feld, Umkreis (gegen SDO_DISTANCE), Ausschnitt
-- EINGABE   Sonderzeichen brechen keine Suche; ORA-20850 ... 20855, 20860, 20861
-- NACHZUG   an einer Kopie von B01 (JPEG mit XMP): gefunden
--           nach dem Laden, nach einem neuen Titel, nach bearbeitetem XMP; weg
--           nach dem Entfernen. An einem neuen Text: Schritt TEXT, Sprache
--
-- Legt zwei Medien an (HINZUGEFUEGT) und entfernt sie wieder.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 104 Selbsttest Stufe 7c: Textauszug, Sprache, Volltextsuche ===
-- Fehlt ORDX 0.7.1 oder KA_SUCHE, laesst sich der Test nicht uebersetzen: vorher sagen, warum
DECLARE
  l_n PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_n
    FROM all_procedures
   WHERE owner = 'ORDX' AND object_name = 'ORDX_FORMAT' AND procedure_name = 'TEXTAUSZUG';
  IF l_n = 0 THEN
    DBMS_OUTPUT.PUT_LINE('-> TEIL 104 LAEUFT NICHT: ORDX ' || ordx.ordx_info.version || ' kennt textauszug nicht. '
                         || 'Erst als SYS: @install/stufe8a_aktualisieren.sql');
    DBMS_OUTPUT.PUT_LINE('   Die folgenden Meldungen PLS-00302 sind die Folge davon.');
  END IF;
  SELECT COUNT(*) INTO l_n
    FROM user_objects
   WHERE object_name IN ('KA_VOLLTEXT', 'KA_SUCHE') AND object_type = 'PACKAGE BODY' AND status = 'VALID';
  IF l_n < 2 THEN
    DBMS_OUTPUT.PUT_LINE('-> TEIL 104 LAEUFT NICHT: KA_VOLLTEXT und KA_SUCHE fehlen. Erst als SYS: '
                         || '@install/stufe8a_aktualisieren.sql, dann als ORD_DEMO: @install/volltext.sql');
    DBMS_OUTPUT.PUT_LINE('   Die folgenden Meldungen PLS-00201 sind die Folge davon.');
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
  l_abw      VARCHAR2(4000);
  l_codes    VARCHAR2(1000);
  l_codes2   VARCHAR2(1000);
  l_sha      VARCHAR2(64);
  l_sha2     VARCHAR2(64);
  l_n        PLS_INTEGER;
  l_n2       PLS_INTEGER;
  l_quelle   ORDSYS.ORDSource;
  l_archiv   BOOLEAN;
  l_id       NUMBER;
  l_dat      PLS_INTEGER;
  l_erg      VARCHAR2(4000);
  l_x        XMLTYPE;
  k_kopie    VARCHAR2(20);
  k_neu      VARCHAR2(20);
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

  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(a = b, a IS NULL AND b IS NULL);
  END gleich;

  -- Treffer einer Suche als Kennungen, das beste zuerst. p_aufruf: etwa
  -- suche('Kutter'); p_wo: Bedingung auf die Spalten des Ergebnisses
  FUNCTION treffer(p_aufruf VARCHAR2, p_wo VARCHAR2 DEFAULT '1 = 1') RETURN VARCHAR2 IS
    l_t VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'SELECT LISTAGG(kennung, '','' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY punkte DESC, kennung)'
                      || ' FROM TABLE(ka_suche.' || p_aufruf || ') WHERE ' || p_wo INTO l_t;
    RETURN l_t;
  END treffer;

  FUNCTION enthaelt(p_liste VARCHAR2, p_kennung VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN INSTR(',' || p_liste || ',', ',' || p_kennung || ',') > 0;
  END enthaelt;

  -- eine Suche muss mit genau dieser Nummer scheitern
  PROCEDURE wirft(p_test VARCHAR2, p_aufruf VARCHAR2, p_nummer PLS_INTEGER) IS
    l_t VARCHAR2(4000);
  BEGIN
    l_t := treffer(p_aufruf);
    melde('EINGABE', p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler: ' || l_t);
  EXCEPTION
    WHEN OTHERS THEN
      melde('EINGABE', p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer, SUBSTR(SQLERRM, 1, 250));
  END wirft;

  -- ein hinzugefuegtes Medium entfernen, falls es noch da ist
  PROCEDURE weg(p_kennung IN OUT VARCHAR2) IS
  BEGIN
    IF p_kennung IS NOT NULL THEN
      ka_laden.entfernen(p_kennung);
      p_kennung := NULL;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      melde('NACHZUG', p_kennung || ' entfernen', FALSE, SQLERRM);
      p_kennung := NULL;
  END weg;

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

  -- ============================================================== SCHEMA
  SELECT COUNT(*) INTO l_n FROM ka_medium WHERE status = 'ANALYSIERT';
  l_archiv := l_n > 0;
  ROLLBACK;   -- KA_LADEN und KA_META schreiben fest: nichts aus frueheren Teilen mitnehmen
  SELECT COUNT(*), NVL(MAX(lauf_id), 0) INTO v_laeufe, v_lauf_max FROM ka_ladelauf;
  SELECT COUNT(*) INTO v_prot FROM ka_ladeprotokoll;
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_TEXT', 'TABLE'), ('KA_SUCHTEXT', 'TABLE'), ('KA_TEXTSTAND', 'VIEW'),
                                          ('KA_SUCHTEXT_DOK', 'PROCEDURE'), ('KA_MEDIUM_SUCHE', 'TRIGGER'),
                                          ('KA_METADATEN_SUCHE', 'TRIGGER'), ('KA_ORT_SUCHE', 'TRIGGER'),
                                          ('KA_VOLLTEXT', 'PACKAGE'), ('KA_VOLLTEXT', 'PACKAGE BODY'),
                                          ('KA_SUCHE', 'PACKAGE'), ('KA_SUCHE', 'PACKAGE BODY'))
       AND status = 'VALID';
    l_abw := 'KA_VOLLTEXT ' || ka_volltext.stand || ', KA_SUCHE ' || ka_suche.stand || ', KA_LADEN ' || ka_laden.stand;
    melde('SCHEMA', 'Tabellen, Sicht, Trigger, Pakete gueltig, Stand 7c',
          l_n = 11 AND l_abw = 'KA_VOLLTEXT 7c, KA_SUCHE 7c, KA_LADEN 8a', l_n || ' von 11 Objekten gueltig, ' || l_abw);
    SELECT COUNT(*) INTO l_n
      FROM user_indexes
     WHERE index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX')
       AND status = 'VALID' AND domidx_status = 'VALID' AND domidx_opstatus = 'VALID';
    SELECT COUNT(*) INTO l_n2 FROM ctx_user_index_errors WHERE err_index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX');
    melde('SCHEMA', 'beide Text-Indizes gueltig, ohne Fehlerzeilen', l_n = 2 AND l_n2 = 0,
          l_n || ' von 2 Indizes, ' || l_n2 || ' Zeilen mit Fehler'
          || CASE WHEN l_n < 2 THEN ' - erst @install/volltext.sql' END);
    IF l_n < 2 THEN
      l_archiv := FALSE;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Tabellen, Sicht, Trigger, Pakete, Indizes', FALSE, fehlertext);
      l_archiv := FALSE;
  END;

  IF NOT l_archiv THEN
    melde('ABLAGE', 'Text, Sprache und Suche im Archiv', NULL, 'Archiv nicht geladen oder ohne Text-Indizes');
  ELSE
    -- ============================================================ ABLAGE
    BEGIN
      SELECT COUNT(*), COUNT(CASE WHEN t.medium_id IS NOT NULL AND s.aktuell = 'JA' THEN 1 END),
             LISTAGG(CASE WHEN t.medium_id IS NULL OR s.aktuell <> 'JA' THEN m.kennung END, ' ')
               WITHIN GROUP (ORDER BY m.kennung)
        INTO l_n, l_n2, l_abw
        FROM ka_medium m
        LEFT JOIN ka_text t      ON t.medium_id = m.medium_id
        LEFT JOIN ka_textstand s ON s.medium_id = m.medium_id
       WHERE m.art = 'DOKUMENT' AND m.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER');
      melde('ABLAGE', 'jedes Dokument mit Inhalt hat eine aktuelle Zeile', l_n > 0 AND l_n = l_n2,
            l_n2 || ' von ' || l_n || CASE WHEN l_abw IS NOT NULL THEN ' - ohne: ' || l_abw || ' (@install/volltext.sql)' END);
      SELECT COUNT(*), COUNT(s.medium_id) INTO l_n, l_n2
        FROM ka_medium m LEFT JOIN ka_suchtext s ON s.medium_id = m.medium_id;
      melde('ABLAGE', 'jedes Medium hat eine Zeile in KA_SUCHTEXT', l_n = l_n2, l_n2 || ' von ' || l_n);
      IF l_soll IS NOT NULL THEN
        l_n := 0;
        l_n2 := 0;
        l_abw := NULL;
        FOR s IN (SELECT m.kennung, t.text, j.sha
                    FROM JSON_TABLE(l_soll, '$.dokumente[*]'
                           COLUMNS (kennung VARCHAR2(20) PATH '$.kennung',
                                    sha     VARCHAR2(64) PATH '$.text_sha256')) j
                    JOIN ka_medium m    ON m.kennung = j.kennung AND m.herkunft = 'MANIFEST'
                    LEFT JOIN ka_text t ON t.medium_id = m.medium_id
                   ORDER BY m.kennung) LOOP
          l_n := l_n + 1;
          IF gleich(sha_clob(s.text), s.sha) THEN
            l_n2 := l_n2 + 1;
          ELSE
            dazu(l_abw, s.kennung);
          END IF;
        END LOOP;
        melde('ABLAGE', 'Text in KA_TEXT wie texte.json', l_n > 0 AND l_n = l_n2,
              l_n2 || ' von ' || l_n || ' Dokumenten' || CASE WHEN l_abw IS NOT NULL THEN ' - anders: ' || l_abw END);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        melde('ABLAGE', 'KA_TEXT und KA_SUCHTEXT', FALSE, fehlertext);
    END;

    -- =========================================================== SPRACHE
    BEGIN
      SELECT COUNT(*),
             COUNT(CASE WHEN t.sprache = NVL(j.sprache, 'de') THEN 1 END),
             COUNT(CASE WHEN t.sprache <> NVL(j.sprache, 'de') THEN 1 END),
             COUNT(CASE WHEN t.sprache_quelle = 'DATEI' THEN 1 END),
             LISTAGG(CASE WHEN t.sprache_quelle <> 'DATEI'
                          THEN m.kennung || ' ' || NVL(t.sprache, '?') || '+' || t.sprache_abstand END, ', ')
               WITHIN GROUP (ORDER BY m.kennung)
        INTO l_n, l_n2, l_id, l_dat, l_abw
        FROM ka_text t
        JOIN ka_medium m ON m.medium_id = t.medium_id AND m.herkunft = 'MANIFEST'
        LEFT JOIN JSON_TABLE(l_manifest, '$.medien[*]'
                    COLUMNS (id      VARCHAR2(10) PATH '$.id',
                             sprache VARCHAR2(10) PATH '$.soll.sprache')) j ON j.id = m.kennung
       WHERE t.zeichen > 0;
      melde('SPRACHE', 'Sprache wie im Manifest, keine falsche', l_n > 0 AND l_n = l_n2 AND l_id = 0,
            l_n2 || ' von ' || l_n || ' richtig, ' || l_id || ' falsch; ' || l_dat || ' aus der Datei, erkannt: ' || l_abw);
    EXCEPTION
      WHEN OTHERS THEN
        melde('SPRACHE', 'Sprache wie im Manifest, keine falsche', FALSE, fehlertext);
    END;
    -- die Erkennung an jedem Text des Archivs, auch wo die Datei die Sprache nennt
    BEGIN
      l_abw := NULL;
      l_n := 0;
      l_n2 := 0;
      FOR d IN (SELECT m.kennung, t.text FROM ka_text t JOIN ka_medium m ON m.medium_id = t.medium_id
                 WHERE t.zeichen > 0 AND m.herkunft = 'MANIFEST' ORDER BY m.kennung) LOOP
        l_n := l_n + 1;
        l_sha := ka_volltext.sprache_von(d.text);
        IF l_sha = 'de' THEN
          l_n2 := l_n2 + 1;
        ELSE
          dazu(l_abw, d.kennung || ' ' || NVL(l_sha, 'unbestimmt'));
        END IF;
      END LOOP;
      melde('SPRACHE', 'Erkennung am Text: jedes Dokument deutsch', l_n > 0 AND l_n = l_n2,
            l_n2 || ' von ' || l_n || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('SPRACHE', 'Erkennung am Text: jedes Dokument deutsch', FALSE, fehlertext);
    END;
    BEGIN
      l_abw := NULL;
      l_n := 0;
      FOR k IN (SELECT 'de' AS soll, TO_CHAR(UNISTR('Am Morgen lag der Nebel noch \00FCber dem Hafen. Die Fischer flickten ihre Netze und warteten auf die Flut, w\00E4hrend die Kinder die M\00F6wen auf der alten Mole z\00E4hlten.')) AS text FROM dual
                UNION ALL SELECT 'en', 'In the morning the fog was still lying over the harbour. The fishermen mended their nets and waited for the tide, while the children counted the gulls on the old pier.' FROM dual
                UNION ALL SELECT 'da', TO_CHAR(UNISTR('Om morgenen l\00E5 t\00E5gen stadig over havnen. Fiskerne reparerede deres garn og ventede p\00E5 tidevandet, mens b\00F8rnene talte m\00E5gerne p\00E5 den gamle mole.')) FROM dual
                UNION ALL SELECT 'nl', 'In de ochtend hing de mist nog boven de haven. De vissers herstelden hun netten en wachtten op het tij, terwijl de kinderen de meeuwen op de oude pier telden.' FROM dual
                UNION ALL SELECT 'fr', TO_CHAR(UNISTR('Le matin, la brume recouvrait encore le port. Les p\00EAcheurs r\00E9paraient leurs filets et attendaient la mar\00E9e, pendant que les enfants comptaient les mouettes sur la vieille jet\00E9e.')) FROM dual
                UNION ALL SELECT 'pl', TO_CHAR(UNISTR('Rano mg\0142a wci\0105\017C wisia\0142a nad portem. Rybacy naprawiali sieci i czekali na przyp\0142yw, a dzieci liczy\0142y mewy na starym drewnianym molo.')) FROM dual) LOOP
        l_sha := ka_volltext.sprache_von(TO_CLOB(k.text));
        dazu(l_abw, k.soll || ': ' || NVL(l_sha, 'unbestimmt'));
        IF l_sha <> k.soll OR (k.soll = 'de' AND l_sha IS NULL) THEN
          l_n := l_n + 1;
        END IF;
      END LOOP;
      melde('SPRACHE', 'Kontrolltexte: deutsch erkannt, keine falsche', l_n = 0, l_abw);
      l_sha := ka_volltext.sprache_von(TO_CLOB('Logbuch des Kutters Seeschwalbe'));
      melde('SPRACHE', 'vier Woerter genuegen nicht', l_sha IS NULL, NVL(l_sha, 'unbestimmt'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('SPRACHE', 'Kontrolltexte', FALSE, fehlertext);
    END;

    -- ============================================================= SUCHE
    BEGIN
      l_n := 0;
      l_n2 := 0;
      l_abw := NULL;
      -- NESTED PATH: ein JSON_TABLE auf der Spalte eines anderen weist 21c ab (ORA-40556)
      FOR b IN (SELECT m.id, m.wort
                  FROM JSON_TABLE(l_manifest, '$.medien[*]'
                         COLUMNS (id VARCHAR2(10) PATH '$.id',
                                  NESTED PATH '$.soll.suchbegriffe[*]' COLUMNS (wort VARCHAR2(200) PATH '$'))) m
                  JOIN ka_medium k ON k.kennung = m.id
                 WHERE m.wort IS NOT NULL
                 ORDER BY m.id) LOOP
        l_n := l_n + 1;
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM TABLE(ka_suche.suche(:w, 1000, NULL, ''NEIN''))'
                          || ' WHERE kennung = :k AND fundstelle IN (''TEXT'', ''BEIDE'')'
          INTO l_id USING b.wort, b.id;
        l_n2 := l_n2 + l_id;
        IF l_id = 0 THEN
          dazu(l_abw, b.id || ' ' || b.wort);
        END IF;
      END LOOP;
      melde('SUCHE', 'jeder Suchbegriff findet sein Dokument', l_n > 0 AND l_n = l_n2,
            l_n2 || ' von ' || l_n || CASE WHEN l_abw IS NOT NULL THEN ' - fehlt: ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'jeder Suchbegriff findet sein Dokument', FALSE, fehlertext);
    END;
    BEGIN
      l_erg := treffer('suche(''Kutter'')');
      SELECT MIN(punkte), MAX(punkte) INTO l_n, l_n2 FROM TABLE(ka_suche.suche('Kutter'));
      melde('SUCHE', 'Kutter: Text (D01, D10) und Angaben (A12, B16, B20, V04)',
            enthaelt(l_erg, 'D01') AND enthaelt(l_erg, 'D10') AND enthaelt(l_erg, 'A12') AND enthaelt(l_erg, 'B16')
            AND enthaelt(l_erg, 'B20') AND enthaelt(l_erg, 'V04') AND l_n >= 1 AND l_n2 <= 100,
            l_erg || ', Punkte ' || l_n || ' bis ' || l_n2);
      l_erg := treffer('suche(''Kutter Krabben'')');
      melde('SUCHE', 'Kutter Krabben: alle Woerter', enthaelt(l_erg, 'D01') AND NOT enthaelt(l_erg, 'D10')
            AND NOT enthaelt(l_erg, 'V04'), l_erg);
      l_erg := treffer('suche(''Krabben TXT'')', 'fundstelle = ''BEIDE''');
      melde('SUCHE', 'Krabben TXT: ein Wort im Text, eins in den Angaben', enthaelt(l_erg, 'D01'), l_erg);
      l_erg := treffer('suche(''Kutter -Nebelhorn'')');
      melde('SUCHE', 'Kutter -Nebelhorn: ohne D01', enthaelt(l_erg, 'D10') AND NOT enthaelt(l_erg, 'D01'), l_erg);
      l_erg := treffer('suche(UNISTR(''"Nebelhorn geh\00F6rt"''), 50, NULL, ''NEIN'')');
      l_abw := treffer('suche(UNISTR(''"geh\00F6rt Nebelhorn"''), 50, NULL, ''NEIN'')');
      melde('SUCHE', 'Folge in Anfuehrungszeichen, in dieser Reihenfolge', enthaelt(l_erg, 'D01') AND NOT enthaelt(l_abw, 'D01'),
            l_erg || '; umgekehrt: ' || NVL(l_abw, 'nichts'));
      l_erg := treffer('suche(''*turm*'', p_art => ''DOKUMENT'')');
      l_abw := treffer('suche(''Turm'', p_art => ''DOKUMENT'')');
      melde('SUCHE', '*turm*: Leuchtturm, Sturmtief', enthaelt(l_erg, 'D04') AND enthaelt(l_erg, 'D07')
            AND enthaelt(l_erg, 'D08') AND enthaelt(l_erg, 'D09') AND NOT enthaelt(l_abw, 'D08'),
            l_erg || '; ohne Stern: ' || NVL(l_abw, 'nichts'));
      l_erg := treffer('suche(''Seehund'', 50, NULL, ''NEIN'')');
      melde('SUCHE', 'Seehund findet Seehunde (D03, D06)', enthaelt(l_erg, 'D03') AND enthaelt(l_erg, 'D06'), l_erg);
      l_n := 0;
      l_abw := NULL;
      FOR w IN (SELECT column_value AS wort FROM TABLE(SYS.ODCIVARCHAR2LIST('Buesum', 'Busum', 'B\00FCsum', 'BUESUM'))) LOOP
        l_erg := treffer('suche(UNISTR(''' || w.wort || '''), 50, NULL, ''NEIN'')');
        dazu(l_abw, w.wort || ': ' || l_erg);
        IF enthaelt(l_erg, 'D01') AND enthaelt(l_erg, 'D02') AND enthaelt(l_erg, 'D03') AND enthaelt(l_erg, 'V04')
           AND enthaelt(l_erg, 'B16') THEN
          l_n := l_n + 1;
        END IF;
      END LOOP;
      melde('SUCHE', 'Umlaut, Umschrift, ohne Punkte, gross', l_n = 4, l_abw);

      l_erg := treffer('suche(''Kuter'')', 'unscharf = ''JA''');
      l_abw := treffer('suche(''Kuter'', 50, NULL, ''NEIN'')');
      melde('SUCHE', 'Kuter: unscharf Kutter, mit NEIN nichts', enthaelt(l_erg, 'D01') AND enthaelt(l_erg, 'D10')
            AND enthaelt(l_erg, 'V04') AND l_abw IS NULL AND treffer('suche(''Kutter'')', 'unscharf = ''JA''') IS NULL,
            l_erg || '; NEIN: ' || NVL(l_abw, 'nichts'));
      l_erg := treffer('suche(''Kutter'', p_art => ''VIDEO'')');
      l_abw := treffer('suche(''Kutter'', p_art => ''VIDEO'')', 'art <> ''VIDEO''');
      melde('SUCHE', 'nur Filme', enthaelt(l_erg, 'V04') AND l_abw IS NULL, l_erg);
      l_erg := treffer('suche_feld(''Kutter'', ''TITEL'')');
      l_abw := treffer('suche_feld(''Nordsee'', ''//dc:subject'')');
      melde('SUCHE', 'Feld: Titel und //dc:subject', enthaelt(l_erg, 'V04') AND NOT enthaelt(l_erg, 'D10') AND enthaelt(l_abw, 'B01'),
            'TITEL Kutter: ' || l_erg || '; //dc:subject Nordsee: ' || l_abw);
      SELECT COUNT(*) INTO l_n FROM TABLE(ka_suche.suche('Leuchtturm', 3));
      melde('SUCHE', 'hoechstens drei', l_n = 3, l_n || ' Treffer');

      -- Umkreis gegen SDO_DISTANCE ueber alle Treffer
      l_erg := treffer('suche_umkreis(''Kutter'', ''BUESUM'', 30000)');
      SELECT LISTAGG(x.kennung, ',') WITHIN GROUP (ORDER BY x.punkte DESC, x.kennung) INTO l_abw
        FROM (SELECT s.kennung, s.punkte,
                     CASE WHEN p.medium_id IS NOT NULL THEN SDO_GEOM.SDO_DISTANCE(p.punkt, b.geometrie, 0.05, 'unit=M')
                          WHEN o.ort_id IS NOT NULL THEN SDO_GEOM.SDO_DISTANCE(o.geometrie, b.geometrie, 0.05, 'unit=M') END AS m
                FROM TABLE(ka_suche.suche('Kutter')) s
                JOIN ka_medium k        ON k.kennung   = s.kennung
                LEFT JOIN ka_position p ON p.medium_id = k.medium_id
                LEFT JOIN ka_ort o      ON o.ort_id    = k.ort_id
                JOIN ka_ort b           ON b.kuerzel   = 'BUESUM') x
       WHERE x.m <= 30000;
      melde('SUCHE', 'Kutter bis 30 km um Buesum', gleich(l_erg, l_abw) AND enthaelt(l_erg, 'D01') AND enthaelt(l_erg, 'V04')
            AND NOT enthaelt(l_erg, 'D10') AND NOT enthaelt(l_erg, 'A12'), l_erg || ' (soll ' || l_abw || ')');

      SELECT MAX(CASE WHEN kennung = 'D01' THEN ausschnitt END), MAX(CASE WHEN kennung = 'V04' THEN ausschnitt END)
        INTO l_erg, l_abw
        FROM TABLE(ka_suche.suche('Kutter'));
      melde('SUCHE', 'Ausschnitt aus dem Text (D01)', INSTR(l_erg, '[Kutter') > 0, l_erg);
      melde('SUCHE', 'Ausschnitt aus den Angaben (V04)',
            CASE WHEN INSTR(l_abw, '[Kutter') > 0 THEN TRUE WHEN l_abw IS NULL THEN FALSE END, l_abw);
      l_abw := ka_volltext.angaben('B01');
      melde('SUCHE', 'Angaben von B01 lesbar', INSTR(l_abw, 'titel: Leuchtturm') > 0 AND INSTR(l_abw, 'City: Westerhever') > 0
            AND INSTR(l_abw, '<') = 0, SUBSTR(l_abw, 1, 1000));
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'KA_SUCHE', FALSE, fehlertext);
    END;

    -- =========================================================== EINGABE
    -- Sonderzeichen und Operatoren von Oracle Text: Die Suche bricht nicht, und
    -- wo Kutter drinsteht, wird Kutter gefunden
    BEGIN
      l_n := 0;
      l_n2 := 0;
      l_abw := NULL;
      FOR w IN (SELECT column_value AS wort
                  FROM TABLE(SYS.ODCIVARCHAR2LIST('Kutter)', '(Kutter', '{Kutter}', 'Kutter}', '"Kutter', 'Kutter"', '$Kutter',
                                                  '?Kutter', '!Kutter', 'Kutter;', 'Kutter,', 'Kutter\', '%Kutter%', 'Kutter_',
                                                  'Kutter > 5', 'Kutter & der', 'Kutter | und', '100 %', 'GPX-Datei',
                                                  'Tim''s Boot', '04:54', '1.004,2', 'NEAR((a,b),1)', 'ABOUT(Meer)',
                                                  'Kutter -', '- Kutter', '--Kutter', '"" Kutter', '}{', '*', '%', '_', '\'))) LOOP
        l_n := l_n + 1;
        BEGIN
          EXECUTE IMMEDIATE 'SELECT LISTAGG(kennung, '','' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY kennung)'
                            || ' FROM TABLE(ka_suche.suche(:w, 1000, NULL, ''NEIN''))' INTO l_erg USING w.wort;
          IF INSTR(w.wort, 'Kutter') = 0 OR INSTR(w.wort, '5') > 0 OR enthaelt(l_erg, 'D01') THEN
            l_n2 := l_n2 + 1;
          ELSE
            dazu(l_abw, w.wort || ': ' || NVL(l_erg, 'nichts'));
          END IF;
        EXCEPTION
          WHEN OTHERS THEN
            IF SQLCODE IN (-20850, -20851) THEN
              l_n2 := l_n2 + 1;
            ELSE
              dazu(l_abw, w.wort || ': ' || SUBSTR(SQLERRM, 1, 200));
            END IF;
        END;
      END LOOP;
      melde('EINGABE', 'Sonderzeichen brechen keine Suche', l_n = l_n2,
            l_n2 || ' von ' || l_n || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('EINGABE', 'Sonderzeichen brechen keine Suche', FALSE, fehlertext);
    END;
    wirft('leer', 'suche('''')', -20850);
    wirft('nur Fuellwoerter', 'suche(''der und im'')', -20850);
    wirft('nur mit Minus', 'suche(''-Sturm'')', -20850);
    wirft('Muster mit einem Buchstaben', 'suche(''*a*'')', -20851);
    wirft('dreizehn Woerter', 'suche(''eins zwei drei vier fuenf sechs sieben acht neun zehn elf zwoelf dreizehn'')', -20851);
    wirft('p_unscharf', 'suche(''Kutter'', p_unscharf => ''VIELLEICHT'')', -20851);
    wirft('p_art', 'suche(''Kutter'', p_art => ''FILM'')', -20851);
    wirft('p_anzahl', 'suche(''Kutter'', 0)', -20851);
    wirft('Feld', 'suche_feld(''Kutter'', ''//a[1]'')', -20851);
    wirft('Ort', 'suche_umkreis(''Kutter'', ''ATLANTIS'', 1000)', -20854);
    wirft('Meter', 'suche_umkreis(''Kutter'', ''BUESUM'', 0)', -20854);
    l_abw := NULL;
    BEGIN
      l_erg := ka_suche.ausschnitt('X99', 'Kutter');
      l_abw := 'ausschnitt X99: kein Fehler';
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE <> -20855 THEN dazu(l_abw, SQLERRM); END IF;
    END;
    BEGIN
      l_erg := ka_volltext.lesen('X99');
      dazu(l_abw, 'lesen X99: kein Fehler');
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE <> -20860 THEN dazu(l_abw, SQLERRM); END IF;
    END;
    BEGIN
      l_erg := ka_volltext.lesen('B01');
      dazu(l_abw, 'lesen B01: kein Fehler');
    EXCEPTION
      WHEN OTHERS THEN
        IF SQLCODE <> -20861 THEN dazu(l_abw, SQLERRM); END IF;
    END;
    melde('EINGABE', 'ausschnitt und lesen: ORA-20855, 20860, 20861', l_abw IS NULL, NVL(l_abw, 'alle drei'));

    -- =========================================================== NACHZUG
    -- Kopie von B01: neue Angaben sind nach dem COMMIT in der Suche
    BEGIN
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      FOR q IN (SELECT b.bild.source.localData AS d FROM ka_bild b JOIN ka_medium m ON m.medium_id = b.medium_id
                 WHERE m.kennung = 'B01') LOOP
        DBMS_LOB.COPY(l_blob, q.d, DBMS_LOB.GETLENGTH(q.d));
      END LOOP;
      k_kopie := ka_laden.hinzufuegen(l_blob, 'selbsttest_104.jpg', 'Selbsttest 104 Xylofonkahn', 'LEUCHTTURM',
                                      p_ort => 'BUESUM', p_schlagworte => 'Selbsttest');
      DBMS_LOB.FREETEMPORARY(l_blob);
      l_erg := treffer('suche(''Xylofonkahn'')', 'fundstelle = ''ANGABEN''');
      melde('NACHZUG', 'nach dem Laden gefunden', gleich(l_erg, k_kopie), k_kopie || ': ' || NVL(l_erg, 'nichts'));

      UPDATE ka_medium SET titel = 'Selbsttest 104 Zimtschaluppe' WHERE kennung = k_kopie;
      COMMIT;
      l_erg := treffer('suche(''Zimtschaluppe'')');
      l_abw := treffer('suche(''Xylofonkahn'', 50, NULL, ''NEIN'')');
      melde('NACHZUG', 'neuer Titel gefunden, alter nicht mehr', gleich(l_erg, k_kopie) AND l_abw IS NULL,
            'neu: ' || NVL(l_erg, 'nichts') || ', alt: ' || NVL(l_abw, 'nichts'));

      l_x := ka_meta.xmp(k_kopie);
      l_id := ka_meta.xmp_setzen(k_kopie, XMLTYPE(REPLACE(l_x.getClobVal(), 'Leuchtturm Westerheversand im Morgenlicht',
                                                          'Pfefferkogge am Kai')));
      l_erg := treffer('suche_feld(''Pfefferkogge'', ''//dc:title'')');
      l_abw := treffer('suche_feld(''Morgenlicht'', ''//dc:title'')');
      melde('NACHZUG', 'bearbeitetes XMP geht vor dem Original', gleich(l_erg, k_kopie) AND NOT enthaelt(l_abw, k_kopie)
            AND enthaelt(l_abw, 'B01'), 'Fassung ' || l_id || ': ' || NVL(l_erg, 'nichts') || '; Morgenlicht: ' || l_abw);
      ka_meta.xmp_verwerfen(k_kopie);
      l_erg := treffer('suche(''Pfefferkogge'', 50, NULL, ''NEIN'')');
      l_abw := treffer('suche_feld(''Morgenlicht'', ''//dc:title'')');
      melde('NACHZUG', 'Fassung verworfen: wieder das Original', l_erg IS NULL AND enthaelt(l_abw, k_kopie),
            'Pfefferkogge: ' || NVL(l_erg, 'nichts') || '; Morgenlicht: ' || l_abw);
      l_erg := k_kopie;
      weg(k_kopie);
      l_abw := treffer('suche(''Zimtschaluppe'', 50, NULL, ''NEIN'')');
      melde('NACHZUG', 'nach dem Entfernen nicht mehr gefunden', l_abw IS NULL, l_erg || ' entfernt: ' || NVL(l_abw, 'nichts'));
    EXCEPTION
      WHEN OTHERS THEN
        l_abw := fehlertext;
        ROLLBACK;
        melde('NACHZUG', 'Kopie von B01', FALSE, l_abw);
        weg(k_kopie);
    END;

    -- ein neues Dokument: Schritt TEXT, erkannte Sprache, Treffer im Text
    BEGIN
      DECLARE
        l_c    CLOB := TO_CLOB('Harbour notes of the Marzipanlotse. In the morning the fog was still lying over the harbour. '
                               || 'The fishermen mended their nets and waited for the tide, while the children counted the gulls '
                               || 'on the old pier. Later the wind turned to the west and the first boats came home.');
        l_z    INTEGER := 1;
        l_q    INTEGER := 1;
        l_ctx  INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
        l_w    INTEGER;
      BEGIN
        DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
        DBMS_LOB.CONVERTTOBLOB(l_blob, l_c, DBMS_LOB.LOBMAXSIZE, l_z, l_q, NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_w);
      END;
      k_neu := ka_laden.hinzufuegen(l_blob, 'selbsttest_104.txt', 'Selbsttest 104 Text', 'LEUCHTTURM');
      DBMS_LOB.FREETEMPORARY(l_blob);
      SELECT LISTAGG(schritt || '=' || status, ',') WITHIN GROUP (ORDER BY protokoll_id),
             MAX(CASE WHEN schritt = 'TEXT' THEN meldung END)
        INTO l_erg, l_abw
        FROM ka_ladeprotokoll
       WHERE kennung = k_neu;
      melde('NACHZUG', 'neues Dokument: Schritt TEXT nach METADATEN', INSTR(l_erg, 'METADATEN=OK,TEXT=OK,ROH=') > 0,
            k_neu || ': ' || l_abw || ' (' || l_erg || ')');
      SELECT MAX(sprache || ' ' || sprache_quelle || ' ' || aktuell) INTO l_abw FROM ka_textstand WHERE kennung = k_neu;
      l_erg := treffer('suche(''Marzipanlotse'')', 'fundstelle = ''TEXT''');
      melde('NACHZUG', 'englisch erkannt, im Text gefunden', gleich(l_abw, 'en ERKANNT JA') AND gleich(l_erg, k_neu),
            l_abw || '; Treffer ' || NVL(l_erg, 'nichts'));
      weg(k_neu);
    EXCEPTION
      WHEN OTHERS THEN
        l_abw := fehlertext;
        ROLLBACK;
        melde('NACHZUG', 'neues Dokument', FALSE, l_abw);
        weg(k_neu);
    END;
    BEGIN
      DELETE FROM ka_ladelauf
       WHERE lauf_id > v_lauf_max AND quelle = 'HINZUGEFUEGT' AND filter IN ('selbsttest_104.jpg', 'selbsttest_104.txt');
      COMMIT;
      SELECT COUNT(*) INTO l_n FROM ka_medium WHERE dateiname IN ('selbsttest_104.jpg', 'selbsttest_104.txt');
      SELECT COUNT(*) INTO l_n2 FROM ctx_user_pending WHERE pnd_index_name IN ('KA_TEXT_CTX', 'KA_SUCHTEXT_CTX');
      SELECT COUNT(*) INTO l_id FROM ka_ladelauf;
      SELECT COUNT(*) INTO l_dat FROM ka_ladeprotokoll;
      melde('NACHZUG', 'aufgeraeumt, nichts ausstehend', l_n = 0 AND l_n2 = 0 AND l_id = v_laeufe AND l_dat = v_prot,
            l_n || ' Medien uebrig, ' || l_n2 || ' Zeilen ausstehend, ' || l_id || ' Laeufe (vorher ' || v_laeufe || '), '
            || l_dat || ' Protokollzeilen (vorher ' || v_prot || ')');
    EXCEPTION
      WHEN OTHERS THEN
        melde('NACHZUG', 'aufgeraeumt, nichts ausstehend', FALSE, fehlertext);
    END;
  END IF;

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
