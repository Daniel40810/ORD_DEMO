-- ===========================================================================
-- ORD_DEMO - Stufe 4a / 95: Selbsttest import, export, Zugriff auf die Quelle
-- und relationale Schnittstelle (ORDX 0.4.0) als ORD_DEMO
--
-- ENGINE   Version 0.4.x (ab 4c: 0.4.1, ab 5a: 0.5.x, ab 6a: 0.6.x), Directory ORD_DEMO_EXPORT (READ, WRITE), Manifest
-- QUELLE   ORDX_SOURCE: import (Quellangaben und updateTime bleiben), import
--          mit Ziel-LOB, import_from (setzt updateTime), Fehler (20705-20707,
--          Objekt bleibt unveraendert), export mit Rundreise und Ueberschreiben,
--          export-Fehler (ORD_DEMO_MEDIEN ist nur lesbar), read blockweise
--          (lokal und Datei, SHA-256 = Soll), write und trim (temporaer und
--          EMPTY_BLOB), FILE nur lesend, open/close, get_source_address,
--          get_content_in_temp_lob, delete_local_content, process_command
-- MEDIEN   ORDX_IMAGE, ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC: import_from (Bild mit
--          set_properties, ausser fileFormat OTHER...; Ton/Film/Dokument nur
--          mit p_set_properties bzw. p_set_prop), export mit Rundreise,
--          *_source-Methoden, get_source_object (Film), copy und
--          process_source_command (Bild)
-- REL      relationale Schnittstelle auf alle 143 Medien des Manifests:
--          statisches import_from (SHA-256 = Soll), get_properties ueber BFILE
--          (Attribute wie set_properties auf der Datei) und ueber BLOB (XML und
--          Attribute wie set_properties auf dem BLOB); Fehlerfaelle mit
--          derselben ORA-Nummer; Bild-XML gueltig nach Oracles Schema ordimage,
--          Ton-, Film- und Dokument-XML im Namensraum urn:ordx:medium:1. Dazu
--          statisches export (beide Formen), Format und MIME-Typ aus
--          import_from, Formatvorgabe
-- TABELLE  write_to_source und trim_source auf einem LOB der Tabelle: mit
--          Zeilensperre direkt, ohne Sperre ueber eine temporaere Kopie (die
--          Tabelle bleibt unveraendert) - Entscheidung 4 der Stufe 4. Dafuer
--          legt der Test eine Zeile in KA_SAMMLUNG/KA_MEDIUM/KA_BILD an
--          (autonom, Sammlung SELBSTTEST95) und loescht sie danach wieder.
-- UMFANG   alle Methoden von ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc und
--          die Prozeduren der Pakete ORD_IMAGE, ORD_AUDIO, ORD_VIDEO, ORD_DOC
--          gegen die ORDX-Pakete; erlaubt fehlen nur, was spaeter kommt
--          (Stufe 5: process ..., Stufe 7: Metadaten; ab 5a ist process da,
--          es zaehlt dann von selbst als vorhanden)
-- ENDE     Exportdateien (selbsttest_*) entfernen, zurueckrollen
--
-- Schreibt nur in export/ (und entfernt die Dateien wieder) und kurz in die
-- Testzeile; sonst rollt es zurueck.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 95 Selbsttest Stufe 4a: import, export, Quelle, relationale Schnittstelle ===
DECLARE
  c_sep     CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir     CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';
  c_exp     CONSTANT VARCHAR2(30) := 'ORD_DEMO_EXPORT';
  c_ns      CONSTANT VARCHAR2(40) := 'urn:ordx:medium:1';
  c_ns_bild CONSTANT VARCHAR2(60) := 'http://xmlns.oracle.com/ord/meta/ordimage';
  c_alt     CONSTANT DATE         := DATE '2000-01-01';
  c_block   CONSTANT PLS_INTEGER  := 32000;

  TYPE t_namen IS TABLE OF VARCHAR2(400);
  TYPE t_zahl  IS TABLE OF PLS_INTEGER    INDEX BY VARCHAR2(10);
  TYPE t_text  IS TABLE OF VARCHAR2(4000) INDEX BY VARCHAR2(10);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_manifest CLOB;
  l_export   t_namen := t_namen();

  -- Bezugsmedien
  l_b01      VARCHAR2(400);
  l_b01_soll VARCHAR2(4000);
  l_a01      VARCHAR2(400);
  l_a01_soll VARCHAR2(4000);
  l_v01      VARCHAR2(400);
  l_v01_soll VARCHAR2(4000);
  l_d01      VARCHAR2(400);
  l_d01_soll VARCHAR2(4000);

  l_q        ORDSYS.ORDSource;
  l_q2       ORDSYS.ORDSource;
  l_bild     ORDSYS.ORDImage;
  l_bild2    ORDSYS.ORDImage;
  l_audio    ORDSYS.ORDAudio;
  l_audio2   ORDSYS.ORDAudio;
  l_video    ORDSYS.ORDVideo;
  l_video2   ORDSYS.ORDVideo;
  l_doc      ORDSYS.ORDDoc;
  l_doc2     ORDSYS.ORDDoc;
  l_blob     BLOB;
  l_blob2    BLOB;
  l_clob     CLOB;
  l_raw      RAW(32767);
  l_json     VARCHAR2(32767);
  l_json2    VARCHAR2(32767);
  l_text     VARCHAR2(4000);
  l_text2    VARCHAR2(4000);
  l_name     VARCHAR2(400);
  l_n        NUMBER;
  l_n2       NUMBER;
  l_rc       NUMBER;
  l_t0       TIMESTAMP;
  l_med      NUMBER;
  l_ok_b     BOOLEAN;

  -- OUT-Parameter der relationalen Schnittstelle
  l_mime     VARCHAR2(4000);
  l_fmt      VARCHAR2(4000);
  l_enc      VARCHAR2(4000);
  l_cf       VARCHAR2(4000);
  l_comp     VARCHAR2(4000);
  l_ct       VARCHAR2(4000);
  l_w        NUMBER;
  l_h        NUMBER;
  l_len      NUMBER;
  l_ch       NUMBER;
  l_rate     NUMBER;
  l_size     NUMBER;
  l_dur      NUMBER;
  l_res      NUMBER;
  l_frate    NUMBER;
  l_nfr      NUMBER;
  l_ncol     NUMBER;
  l_brate    NUMBER;

  -- Zaehler der relationalen Pruefung je Art
  r_n        t_zahl;
  r_imp      t_zahl;
  r_bfile    t_zahl;
  r_blob     t_zahl;
  r_xml      t_zahl;
  r_fehl     t_zahl;
  r_abw      t_text;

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

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY TO SECOND := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND(((EXTRACT(HOUR FROM l_d) * 60 + EXTRACT(MINUTE FROM l_d)) * 60
                  + EXTRACT(SECOND FROM l_d)) * 1000);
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

  -- Wert aus dem Soll; Zahlen als Text wie TO_CHAR
  FUNCTION s(p_soll VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN feld(p_soll, p_name);
  END s;

  -- gleich mit NULL = NULL
  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN a = b OR (a IS NULL AND b IS NULL);
  END gleich;

  FUNCTION kurzname(p_datei VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(p_datei, INSTR(p_datei, '/', -1) + 1, 44);
  END kurzname;

  -- Abweichung sammeln: "name ist/soll; "
  PROCEDURE vgl(p_abw IN OUT VARCHAR2, p_name VARCHAR2, p_a VARCHAR2, p_b VARCHAR2) IS
  BEGIN
    IF NOT ja(gleich(p_a, p_b)) THEN
      p_abw := SUBSTR(p_abw || p_name || ' ' || NVL(p_a, 'null') || '/' || NVL(p_b, 'null') || '; ', 1, 1000);
    END IF;
  END vgl;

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

  PROCEDURE medium_von(p_id VARCHAR2, p_datei OUT VARCHAR2, p_soll OUT VARCHAR2) IS
  BEGIN
    SELECT datei, soll INTO p_datei, p_soll
      FROM JSON_TABLE(l_manifest, '$.medien[*]'
             COLUMNS (id    VARCHAR2(10)   PATH '$.id',
                      datei VARCHAR2(400)  PATH '$.datei',
                      soll  VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
     WHERE id = p_id;
  END medium_von;

  PROCEDURE blob_frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END blob_frei;

  PROCEDURE clob_frei(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END clob_frei;

  -- SHA-256 eines BLOB bzw. einer Datei
  FUNCTION sha(p_blob BLOB) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(p_blob));
  END sha;

  FUNCTION sha_datei(p_dir VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx.ordx_source.pruefsumme(BFILENAME(p_dir, p_name));
  EXCEPTION
    WHEN OTHERS THEN
      RETURN 'nicht lesbar: ' || SQLERRM;
  END sha_datei;

  -- Name einer Exportdatei (selbsttest_<praefix>_<dateiname>), fuer das Aufraeumen gemerkt
  FUNCTION exportname(p_praefix VARCHAR2, p_datei VARCHAR2) RETURN VARCHAR2 IS
    l_name VARCHAR2(400) := 'selbsttest_' || p_praefix || '_' || SUBSTR(p_datei, INSTR(p_datei, '/', -1) + 1);
  BEGIN
    l_export.EXTEND;
    l_export(l_export.COUNT) := l_name;
    RETURN l_name;
  END exportname;

  -- Inhalt einer Quelle blockweise ueber ordx_source.read lesen; SHA-256 des Gelesenen
  FUNCTION sha_gelesen(p_quelle ORDSYS.ORDSource, p_bloecke OUT NUMBER) RETURN VARCHAR2 IS
    l_ziel  BLOB;
    l_pos   INTEGER := 1;
    l_anz   INTEGER;
    l_puf   RAW(32767);
    l_wert  VARCHAR2(200);
  BEGIN
    p_bloecke := 0;
    DBMS_LOB.CREATETEMPORARY(l_ziel, TRUE, DBMS_LOB.CALL);
    LOOP
      l_anz := c_block;
      ordx.ordx_source.read(p_quelle, l_pos, l_anz, l_puf);
      EXIT WHEN l_anz = 0;
      DBMS_LOB.WRITEAPPEND(l_ziel, l_anz, l_puf);
      l_pos := l_pos + l_anz;
      p_bloecke := p_bloecke + 1;
    END LOOP;
    l_wert := sha(l_ziel);
    DBMS_LOB.FREETEMPORARY(l_ziel);
    RETURN l_wert;
  END sha_gelesen;

  -- XML gueltig nach dem Schema ordimage? 'OK' oder der Fehler
  FUNCTION bild_xml_gueltig(p_clob CLOB) RETURN VARCHAR2 IS
    l_x  XMLTYPE;
    l_x2 XMLTYPE;
  BEGIN
    l_x := XMLTYPE(p_clob);
    BEGIN
      IF l_x.isSchemaValid(c_ns_bild, 'ordImageAttributes') = 1 THEN
        RETURN 'OK';
      END IF;
      RETURN 'isSchemaValid = 0';
    EXCEPTION
      WHEN OTHERS THEN
        l_x2 := l_x.createSchemaBasedXML(c_ns_bild);
        l_x2.schemaValidate();
        RETURN 'OK';
    END;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN SUBSTR(SQLERRM, 1, 200);
  END bild_xml_gueltig;

  -- ORDX-XML: wohlgeformt, Wurzel medium im Namensraum urn:ordx:medium:1, format wie erwartet
  FUNCTION ordx_xml_gueltig(p_clob CLOB, p_format VARCHAR2) RETURN VARCHAR2 IS
    l_x XMLTYPE;
  BEGIN
    l_x := XMLTYPE(p_clob);
    IF NOT ja(l_x.getNamespace() = c_ns) OR NOT ja(l_x.getRootElement() = 'medium') THEN
      RETURN 'Wurzel ' || l_x.getRootElement() || ' {' || l_x.getNamespace() || '}';
    END IF;
    IF p_format IS NOT NULL AND DBMS_LOB.INSTR(p_clob, '<format>' || p_format || '</format>') = 0 THEN
      RETURN 'format ' || p_format || ' fehlt im XML';
    END IF;
    RETURN 'OK';
  EXCEPTION
    WHEN OTHERS THEN
      RETURN SUBSTR(SQLERRM, 1, 200);
  END ordx_xml_gueltig;

  -- erwartete Ausnahme aus einem Ergebnis-JSON (FEHLER) gegen SQLCODE
  FUNCTION passt(p_json VARCHAR2, p_code NUMBER) RETURN BOOLEAN IS
  BEGIN
    RETURN ja(feld(p_json, 'status') = 'FEHLER'
              AND p_code = -TO_NUMBER(NVL(feld(p_json, 'fehlernummer'), '20709')));
  END passt;

  PROCEDURE rel_abw(p_art VARCHAR2, p_id VARCHAR2, p_was VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF p_text IS NOT NULL THEN
      r_abw(p_art) := SUBSTR(r_abw(p_art) || p_id || ' ' || p_was || ': ' || p_text || ' | ', 1, 2500);
    END IF;
  END rel_abw;

  -- Testzeile in KA_* (autonom: committet, ohne Sperre dieser Sitzung)
  PROCEDURE testzeile_loeschen IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    DELETE FROM ka_medium
     WHERE sammlung_id IN (SELECT sammlung_id FROM ka_sammlung WHERE kuerzel = 'SELBSTTEST95');
    DELETE FROM ka_sammlung WHERE kuerzel = 'SELBSTTEST95';
    COMMIT;
  END testzeile_loeschen;

  FUNCTION testzeile_anlegen(p_bild ORDSYS.ORDImage) RETURN NUMBER IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_samm NUMBER;
    l_id   NUMBER;
  BEGIN
    INSERT INTO ka_sammlung (kuerzel, name) VALUES ('SELBSTTEST95', 'Selbsttest Teil 95')
      RETURNING sammlung_id INTO l_samm;
    INSERT INTO ka_medium (art, titel, sammlung_id) VALUES ('BILD', 'Selbsttest Teil 95', l_samm)
      RETURNING medium_id INTO l_id;
    INSERT INTO ka_bild (medium_id, bild) VALUES (l_id, p_bild);
    COMMIT;
    RETURN l_id;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END testzeile_anlegen;

  FUNCTION tabelle_sha(p_id NUMBER) RETURN VARCHAR2 IS
    l_lob BLOB;
  BEGIN
    SELECT b.bild.source.localData INTO l_lob FROM ka_bild b WHERE b.medium_id = p_id;
    RETURN sha(l_lob);
  END tabelle_sha;

  FUNCTION tabelle_laenge(p_id NUMBER) RETURN NUMBER IS
    l_lob BLOB;
  BEGIN
    SELECT b.bild.source.localData INTO l_lob FROM ka_bild b WHERE b.medium_id = p_id;
    RETURN DBMS_LOB.GETLENGTH(l_lob);
  END tabelle_laenge;

  -- Vollstaendigkeit: Methoden des Typs bzw. Prozeduren des Pakets in ORDSYS gegen
  -- das ORDX-Paket (getContentLength = get_content_length); p_art T = Typ, P = Paket
  PROCEDURE umfang(p_quelle VARCHAR2, p_art VARCHAR2, p_paket VARCHAR2,
                   p_spaeter5 VARCHAR2, p_spaeter7 VARCHAR2) IS
    l_gesamt PLS_INTEGER := 0;
    l_da     PLS_INTEGER := 0;
    l_t      PLS_INTEGER;
    l_fehlt  VARCHAR2(4000);
    l_sp5    VARCHAR2(4000);
    l_sp7    VARCHAR2(4000);
  BEGIN
    FOR m IN (SELECT method_name AS name
                FROM all_type_methods
               WHERE p_art = 'T' AND owner = 'ORDSYS' AND type_name = p_quelle AND method_name <> p_quelle
              UNION
              SELECT procedure_name
                FROM all_procedures
               WHERE p_art = 'P' AND owner = 'ORDSYS' AND object_name = p_quelle
                 AND procedure_name IS NOT NULL
              ORDER BY 1) LOOP
      l_gesamt := l_gesamt + 1;
      SELECT COUNT(*) INTO l_t
        FROM all_procedures p
       WHERE p.owner = 'ORDX'
         AND p.object_name = p_paket
         AND REPLACE(p.procedure_name, '_') = m.name;
      IF l_t > 0 THEN
        l_da := l_da + 1;
      ELSIF INSTR(',' || p_spaeter5 || ',', ',' || m.name || ',') > 0 THEN
        l_sp5 := l_sp5 || m.name || ', ';
      ELSIF INSTR(',' || p_spaeter7 || ',', ',' || m.name || ',') > 0 THEN
        l_sp7 := l_sp7 || m.name || ', ';
      ELSE
        l_fehlt := l_fehlt || m.name || ', ';
      END IF;
    END LOOP;
    melde('UMFANG', p_quelle || ': ' || l_da || ' von ' || l_gesamt || ' in ' || p_paket,
          l_gesamt > 0 AND l_fehlt IS NULL,
          CASE WHEN l_gesamt = 0 THEN 'keine Methoden gefunden; ' END ||
          CASE WHEN l_fehlt IS NOT NULL THEN 'fehlen: ' || RTRIM(l_fehlt, ', ') || '; ' END ||
          CASE WHEN l_sp5 IS NULL AND l_sp7 IS NULL THEN 'alle vorhanden'
               ELSE 'spaeter:' ||
                    CASE WHEN l_sp5 IS NOT NULL THEN ' Stufe 5 ' || RTRIM(l_sp5, ', ') END ||
                    CASE WHEN l_sp5 IS NOT NULL AND l_sp7 IS NOT NULL THEN ';' END ||
                    CASE WHEN l_sp7 IS NOT NULL THEN ' Stufe 7 ' || RTRIM(l_sp7, ', ') END
          END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('UMFANG', p_quelle, FALSE, SQLERRM);
  END umfang;

BEGIN
  -- ============================================================== ENGINE
  BEGIN
    -- ab 4c: 0.4.x (die dritte Stelle aendert keine Ergebnisse), ab 5a auch 0.5.x, ab 6a 0.6.x;
    -- Teilstufe 4a oder spaeter
    melde('ENGINE', 'Version 0.4.x bis 0.7.x, Teilstufe ab 4a, Java = PL/SQL',
          ja(REGEXP_LIKE(ordx.ordx_info.version, '^0\.[4567]\.')
             AND ordx.ordx_info.teilstufe >= '4a'
             AND ordx.ordx_info.engine_version = ordx.ordx_info.version),
          'PL/SQL ' || ordx.ordx_info.version || ', Java ' || ordx.ordx_info.engine_version ||
          ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version 0.4.x bis 0.7.x, Teilstufe ab 4a, Java = PL/SQL', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT LISTAGG(privilege, ', ') WITHIN GROUP (ORDER BY privilege)
      INTO l_text
      FROM all_tab_privs
     WHERE table_name = c_exp
       AND grantee = USER;
    SELECT MAX(directory_path) INTO l_text2 FROM all_directories WHERE directory_name = c_exp;
    melde('ENGINE', 'Directory ORD_DEMO_EXPORT: READ, WRITE', ja(l_text = 'READ, WRITE'),
          NVL(l_text, 'keine Rechte') || ' auf ' || NVL(l_text2, '(nicht sichtbar)'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Directory ORD_DEMO_EXPORT: READ, WRITE', FALSE, SQLERRM);
  END;

  BEGIN
    manifest_laden;
    SELECT JSON_VALUE(l_manifest, '$.version') INTO l_text FROM dual;
    medium_von('B01', l_b01, l_b01_soll);
    medium_von('A01', l_a01, l_a01_soll);
    medium_von('V01', l_v01, l_v01_soll);
    medium_von('D01', l_d01, l_d01_soll);
    melde('ENGINE', 'manifest.json gelesen (Stand 3c)', ja(l_text >= '3c'),
          'Manifest ' || l_text || ', B01 = ' || kurzname(l_b01) || ', D01 = ' || kurzname(l_d01));
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'manifest.json gelesen (Stand 3c)', FALSE, SQLERRM);
  END;

  -- ============================================================== QUELLE
  BEGIN
    l_q := ordx.ordx_source.init('FILE', c_dir, l_b01);
    l_q.updateTime := c_alt;
    ordx.ordx_source.import(l_q, l_mime, l_fmt);
    l_text := ordx.ordx_source.pruefsumme(l_q);
    melde('QUELLE', 'import: Datei nach localData (B01)',
          ja(l_q.local = 1 AND DBMS_LOB.ISTEMPORARY(l_q.localData) = 1
             AND DBMS_LOB.GETLENGTH(l_q.localData) = TO_NUMBER(s(l_b01_soll, 'bytes'))
             AND l_text = s(l_b01_soll, 'sha256')),
          DBMS_LOB.GETLENGTH(l_q.localData) || ' Byte, SHA-256 ' || SUBSTR(l_text, 1, 12) || '...');
    melde('QUELLE', 'import: Quelle und updateTime bleiben, MIME NULL',
          ja(l_q.srcType = 'FILE' AND l_q.srcLocation = c_dir AND l_q.srcName = l_b01
             AND l_q.updateTime = c_alt AND l_mime IS NULL AND l_fmt IS NULL),
          l_q.srcType || '://' || l_q.srcLocation || '/' || kurzname(l_q.srcName) ||
          ', updateTime ' || TO_CHAR(l_q.updateTime, 'DD.MM.YYYY'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'import: Datei nach localData (B01)', FALSE, SQLERRM);
  END;

  BEGIN
    l_q2 := ordx.ordx_source.init('FILE', c_dir, l_b01);
    blob_frei(l_blob2);
    DBMS_LOB.CREATETEMPORARY(l_blob2, TRUE);
    ordx.ordx_source.import(l_q2, l_blob2, l_mime, l_fmt);
    melde('QUELLE', 'import mit Ziel-LOB (dlob)',
          ja(DBMS_LOB.GETLENGTH(l_blob2) = TO_NUMBER(s(l_b01_soll, 'bytes')) AND l_q2.local = 1
             AND sha(l_q2.localData) = s(l_b01_soll, 'sha256')),
          'dlob ' || DBMS_LOB.GETLENGTH(l_blob2) || ' Byte, localData ' || DBMS_LOB.GETLENGTH(l_q2.localData));
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'import mit Ziel-LOB (dlob)', FALSE, SQLERRM);
  END;

  BEGIN
    l_q2 := ordx.ordx_source.init;
    l_q2.updateTime := c_alt;
    ordx.ordx_source.import_from(l_q2, l_mime, l_fmt, 'file', LOWER(c_dir), l_a01);
    melde('QUELLE', 'import_from: Quelle neu, updateTime gesetzt (A01)',
          ja(l_q2.srcType = 'FILE' AND l_q2.srcLocation = c_dir AND l_q2.srcName = l_a01
             AND l_q2.updateTime > c_alt AND l_q2.local = 1
             AND ordx.ordx_source.pruefsumme(l_q2) = s(l_a01_soll, 'sha256')),
          l_q2.srcType || '://' || l_q2.srcLocation || '/' || kurzname(l_q2.srcName) || ', ' ||
          DBMS_LOB.GETLENGTH(l_q2.localData) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'import_from: Quelle neu, updateTime gesetzt (A01)', FALSE, SQLERRM);
  END;

  -- Fehler bei import und import_from; das Objekt bleibt dabei, wie es war
  FOR i IN 1 .. 4 LOOP
    DECLARE
      l_test VARCHAR2(60) := CASE i WHEN 1 THEN 'import ohne srcType -> ORA-20707'
                                    WHEN 2 THEN 'import aus HTTP -> ORA-20706'
                                    WHEN 3 THEN 'import: Datei fehlt -> ORA-20705'
                                    ELSE 'import_from: Fehler laesst Objekt unveraendert' END;
      l_erw  NUMBER := CASE i WHEN 1 THEN -20707 WHEN 2 THEN -20706 ELSE -20705 END;
    BEGIN
      IF i = 1 THEN
        l_q2 := ordx.ordx_source.init;
      ELSIF i = 2 THEN
        l_q2 := ordx.ordx_source.init('HTTP', 'www.example.org', 'b01.jpg');
      ELSIF i = 3 THEN
        l_q2 := ordx.ordx_source.init('FILE', c_dir, 'gibt/es/nicht.jpg');
      ELSE
        l_q2 := ordx.ordx_source.init('FILE', c_dir, l_b01);
      END IF;
      l_q2.local := 0;
      IF i < 4 THEN
        ordx.ordx_source.import(l_q2, l_mime, l_fmt);
      ELSE
        ordx.ordx_source.import_from(l_q2, l_mime, l_fmt, 'FILE', c_dir, 'gibt/es/nicht.jpg');
      END IF;
      melde('QUELLE', l_test, FALSE, 'keine Ausnahme');
    EXCEPTION
      WHEN OTHERS THEN
        melde('QUELLE', l_test,
              SQLCODE = l_erw AND (i < 4 OR ja(l_q2.srcName = l_b01 AND l_q2.localData IS NULL)),
              SUBSTR(SQLERRM, 1, 150) ||
              CASE WHEN i = 4 THEN ' - srcName ' || kurzname(l_q2.srcName) END);
    END;
  END LOOP;

  -- export mit Rundreise: localData (B01 aus dem ersten Test) in eine Datei
  BEGIN
    l_name := exportname('q', l_b01);
    l_q.updateTime := c_alt;
    ordx.ordx_source.export(l_q, 'FILE', LOWER(c_exp), l_name);
    l_text := sha_datei(c_exp, l_name);
    melde('QUELLE', 'export: Datei byte-gleich (Rundreise)', ja(l_text = s(l_b01_soll, 'sha256')),
          l_name || ': ' || SUBSTR(l_text, 1, 40));
    melde('QUELLE', 'export: Quellangaben auf die Datei, local bleibt',
          ja(l_q.srcType = 'FILE' AND l_q.srcLocation = c_exp AND l_q.srcName = l_name
             AND l_q.local = 1 AND l_q.updateTime > c_alt
             AND ordx.ordx_source.pruefsumme(l_q) = s(l_b01_soll, 'sha256')),
          l_q.srcType || '://' || l_q.srcLocation || '/' || l_q.srcName || ', local ' || l_q.local);
    -- dieselbe Datei mit A01 ueberschreiben
    l_q2 := ordx.ordx_source.init('FILE', c_dir, l_a01);
    ordx.ordx_source.import(l_q2, l_mime, l_fmt);
    ordx.ordx_source.export(l_q2, 'FILE', c_exp, l_name);
    l_text := sha_datei(c_exp, l_name);
    melde('QUELLE', 'export ueberschreibt eine vorhandene Datei', ja(l_text = s(l_a01_soll, 'sha256')),
          'jetzt ' || DBMS_LOB.GETLENGTH(BFILENAME(c_exp, l_name)) || ' Byte (A01)');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'export (Rundreise)', FALSE, SQLERRM);
  END;

  FOR i IN 1 .. 4 LOOP
    DECLARE
      l_test VARCHAR2(60) := CASE i WHEN 1 THEN 'export nach ORD_DEMO_MEDIEN -> ORA-20705'
                                    WHEN 2 THEN 'export nach HTTP -> ORA-20706'
                                    WHEN 3 THEN 'export ohne Quellart -> ORA-20707'
                                    ELSE 'export ohne lokalen Inhalt -> ORA-20705' END;
      l_erw  NUMBER := CASE i WHEN 1 THEN -20705 WHEN 2 THEN -20706 WHEN 3 THEN -20707 ELSE -20705 END;
    BEGIN
      IF i = 4 THEN
        l_q2 := ordx.ordx_source.init('FILE', c_dir, l_b01);
      END IF;
      ordx.ordx_source.export(l_q2, CASE i WHEN 2 THEN 'HTTP' WHEN 3 THEN NULL ELSE 'FILE' END,
                              CASE i WHEN 1 THEN c_dir ELSE c_exp END, 'selbsttest_darf_nicht.bin');
      melde('QUELLE', l_test, FALSE, 'keine Ausnahme');
    EXCEPTION
      WHEN OTHERS THEN
        melde('QUELLE', l_test, SQLCODE = l_erw, SUBSTR(SQLERRM, 1, 160));
    END;
  END LOOP;

  -- read blockweise: aus der Datei und aus localData
  BEGIN
    l_q2 := ordx.ordx_source.init('FILE', c_dir, l_a01);
    l_text := sha_gelesen(l_q2, l_n);
    melde('QUELLE', 'read aus der Datei, blockweise (A01)', ja(l_text = s(l_a01_soll, 'sha256')),
          l_n || ' Bloecke zu ' || c_block || ' Byte, SHA-256 ' || SUBSTR(l_text, 1, 12) || '...');
    ordx.ordx_source.import(l_q2, l_mime, l_fmt);
    l_text := sha_gelesen(l_q2, l_n);
    melde('QUELLE', 'read aus localData, blockweise (A01)', ja(l_text = s(l_a01_soll, 'sha256')),
          l_n || ' Bloecke, SHA-256 ' || SUBSTR(l_text, 1, 12) || '...');
    l_n := 100;
    ordx.ordx_source.read(l_q2, DBMS_LOB.GETLENGTH(l_q2.localData) + 1, l_n, l_raw);
    melde('QUELLE', 'read hinter dem Ende: 0 Byte, Puffer NULL', ja(l_n = 0 AND l_raw IS NULL),
          'gelesen ' || l_n);
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'read blockweise', FALSE, SQLERRM);
  END;

  BEGIN
    l_n := 10;
    ordx.ordx_source.read(l_q2, 0, l_n, l_raw);
    melde('QUELLE', 'read ab Position 0 -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'read ab Position 0 -> ORA-20707', SQLCODE = -20707, SUBSTR(SQLERRM, 1, 150));
  END;

  -- write und trim auf einem temporaeren LOB und auf EMPTY_BLOB() aus init
  BEGIN
    blob_frei(l_blob);
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    DBMS_LOB.WRITEAPPEND(l_blob, 8, UTL_RAW.CAST_TO_RAW('ABCDEFGH'));
    l_q2 := ordx.ordx_source.aus_blob(l_blob);
    l_q2.updateTime := c_alt;
    l_n := 2;
    ordx.ordx_source.write(l_q2, 3, l_n, UTL_RAW.CAST_TO_RAW('XY'));
    l_text := UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_q2.localData, 100, 1));
    melde('QUELLE', 'write: 2 Byte ab Position 3, updateTime gesetzt',
          ja(l_text = 'ABXYEFGH' AND l_n = 2 AND l_q2.updateTime > c_alt), l_text);
    l_rc := ordx.ordx_source.trim(l_q2, 4);
    l_text := UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_q2.localData, 100, 1));
    melde('QUELLE', 'trim auf 4 Byte', ja(l_rc = 0 AND l_text = 'ABXY'), l_text || ', Rueckgabe ' || l_rc);
    l_n := NULL;
    ordx.ordx_source.write(l_q2, 7, l_n, UTL_RAW.CAST_TO_RAW('Z'));
    melde('QUELLE', 'write hinter das Ende: Luecke mit Nullbytes',
          ja(DBMS_LOB.GETLENGTH(l_q2.localData) = 7 AND l_n = 1
             AND DBMS_LOB.SUBSTR(l_q2.localData, 3, 5) = HEXTORAW('00005A')),
          DBMS_LOB.GETLENGTH(l_q2.localData) || ' Byte: ' || RAWTOHEX(DBMS_LOB.SUBSTR(l_q2.localData, 7, 1)));
    l_q2 := ordx.ordx_source.init;
    l_n := 2;
    ordx.ordx_source.write(l_q2, 1, l_n, UTL_RAW.CAST_TO_RAW('OK'));
    melde('QUELLE', 'write in EMPTY_BLOB aus init: temporaere Kopie',
          ja(DBMS_LOB.ISTEMPORARY(l_q2.localData) = 1 AND DBMS_LOB.GETLENGTH(l_q2.localData) = 2),
          DBMS_LOB.GETLENGTH(l_q2.localData) || ' Byte, temporaer ' || DBMS_LOB.ISTEMPORARY(l_q2.localData));
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'write und trim', FALSE, SQLERRM);
  END;

  FOR i IN 1 .. 3 LOOP
    DECLARE
      l_test VARCHAR2(60) := CASE i WHEN 1 THEN 'write in eine FILE-Quelle -> ORA-20706'
                                    WHEN 2 THEN 'trim einer FILE-Quelle -> ORA-20706'
                                    ELSE 'read aus HTTP -> ORA-20706' END;
    BEGIN
      IF i < 3 THEN
        l_q2 := ordx.ordx_source.init('FILE', c_dir, l_a01);
      ELSE
        l_q2 := ordx.ordx_source.init('HTTP', 'www.example.org', 'a01.wav');
      END IF;
      l_n := 2;
      IF i = 1 THEN
        ordx.ordx_source.write(l_q2, 1, l_n, UTL_RAW.CAST_TO_RAW('XY'));
      ELSIF i = 2 THEN
        l_rc := ordx.ordx_source.trim(l_q2, 10);
      ELSE
        ordx.ordx_source.read(l_q2, 1, l_n, l_raw);
      END IF;
      melde('QUELLE', l_test, FALSE, 'keine Ausnahme');
    EXCEPTION
      WHEN OTHERS THEN
        melde('QUELLE', l_test, SQLCODE = -20706, SUBSTR(SQLERRM, 1, 150));
    END;
  END LOOP;

  BEGIN
    l_q2 := ordx.ordx_source.init('FILE', c_dir, l_b01);
    l_n  := ordx.ordx_source.open(l_q2);
    l_n2 := ordx.ordx_source.open(ordx.ordx_source.init('FILE', c_dir, 'gibt/es/nicht.jpg'));
    l_rc := ordx.ordx_source.close(l_q2);
    melde('QUELLE', 'open: 0 bereit, 1 Datei fehlt; close: 0',
          ja(l_n = 0 AND l_n2 = 1 AND l_rc = 0 AND ordx.ordx_source.open(l_q) = 0),
          'open ' || l_n || '/' || l_n2 || ', lokal ' || ordx.ordx_source.open(l_q) || ', close ' || l_rc);
    l_text  := ordx.ordx_source.get_source_address(l_q2);
    l_text2 := ordx.ordx_source.get_source_address(
                 ordx.ordx_source.init('HTTP', 'www.example.org/bilder', 'b01.jpg'));
    melde('QUELLE', 'get_source_address: Pfad, URL, lokal NULL',
          ja(INSTR(l_text, kurzname(l_b01)) > 0 AND INSTR(l_text, 'bilder') > 0
             AND l_text2 = 'http://www.example.org/bilder/b01.jpg'
             AND ordx.ordx_source.get_source_address(ordx.ordx_source.aus_blob(NULL)) IS NULL),
          l_text || ' | ' || l_text2);
    blob_frei(l_blob2);
    ordx.ordx_source.get_content_in_temp_lob(l_q2, l_blob2, l_mime, l_fmt);
    melde('QUELLE', 'get_content_in_temp_lob (Datei)',
          ja(DBMS_LOB.ISTEMPORARY(l_blob2) = 1 AND sha(l_blob2) = s(l_b01_soll, 'sha256')),
          DBMS_LOB.GETLENGTH(l_blob2) || ' Byte, temporaer ' || DBMS_LOB.ISTEMPORARY(l_blob2));
    ordx.ordx_source.import(l_q2, l_mime, l_fmt);
    ordx.ordx_source.delete_local_content(l_q2);
    melde('QUELLE', 'delete_local_content: localData leer',
          ja(DBMS_LOB.GETLENGTH(l_q2.localData) = 0), DBMS_LOB.GETLENGTH(l_q2.localData) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'open, close, Adresse, Inhalt', FALSE, SQLERRM);
  END;

  BEGIN
    l_raw := ordx.ordx_source.process_command(l_q2, 'cmd', NULL, l_raw);
    melde('QUELLE', 'process_command -> ORA-20706', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('QUELLE', 'process_command -> ORA-20706', SQLCODE = -20706, SUBSTR(SQLERRM, 1, 150));
  END;

  -- ============================================================== MEDIEN
  -- Bild: import_from liest die Eigenschaften selbst (wie Oracle)
  BEGIN
    l_bild := ordx.ordx_image.init;
    l_bild.source.updateTime := c_alt;
    ordx.ordx_image.import_from(l_bild, 'FILE', c_dir, l_b01);
    melde('MEDIEN', 'Bild: import_from setzt die Eigenschaften (B01)',
          ja(l_bild.width = TO_NUMBER(s(l_b01_soll, 'breite'))
             AND l_bild.height = TO_NUMBER(s(l_b01_soll, 'hoehe'))
             AND l_bild.fileFormat = s(l_b01_soll, 'format') AND l_bild.mimeType = s(l_b01_soll, 'mime')
             AND l_bild.source.local = 1 AND l_bild.source.updateTime > c_alt
             AND ordx.ordx_source.pruefsumme(l_bild.source) = s(l_b01_soll, 'sha256')),
          l_bild.width || 'x' || l_bild.height || ' ' || l_bild.fileFormat || ' ' || l_bild.mimeType);
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Bild: import_from setzt die Eigenschaften (B01)', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild2 := ordx.ordx_image.init('FILE', c_dir, l_b01);
    l_bild2.fileFormat := 'OTHER_RAW';
    ordx.ordx_image.import(l_bild2);
    melde('MEDIEN', 'Bild: import bei OTHER... ohne set_properties',
          ja(l_bild2.width IS NULL AND l_bild2.fileFormat = 'OTHER_RAW' AND l_bild2.source.local = 1
             AND DBMS_LOB.GETLENGTH(l_bild2.source.localData) = TO_NUMBER(s(l_b01_soll, 'bytes'))),
          'width ' || NVL(TO_CHAR(l_bild2.width), 'NULL') || ', ' || l_bild2.fileFormat);
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Bild: import bei OTHER... ohne set_properties', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild2 := ordx.ordx_image.init('FILE', c_dir, l_a01);
    ordx.ordx_image.import(l_bild2);
    melde('MEDIEN', 'Bild: import eines Tons wirft wie set_properties', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Bild: import eines Tons wirft wie set_properties', SQLCODE = -20703,
            SUBSTR(SQLERRM, 1, 150));
  END;

  -- Ton, Film, Dokument: ohne Schalter wie Oracle nur der Inhalt, mit Schalter die Eigenschaften
  BEGIN
    l_audio := ordx.ordx_audio.init;
    ordx.ordx_audio.import_from(l_audio, 'FILE', c_dir, l_a01);
    l_ok_b := ja(l_audio.format IS NULL AND l_audio.source.local = 1
                 AND ordx.ordx_source.pruefsumme(l_audio.source) = s(l_a01_soll, 'sha256'));
    ordx.ordx_audio.import_from(l_audio, 'FILE', c_dir, l_a01, p_set_properties => TRUE);
    melde('MEDIEN', 'Ton: import_from, Eigenschaften per Schalter',
          l_ok_b AND ja(l_audio.format = s(l_a01_soll, 'format')
                        AND l_audio.samplingRate = TO_NUMBER(s(l_a01_soll, 'abtastrate'))),
          'ohne Schalter: format NULL, mit: ' || l_audio.format || ' ' || l_audio.samplingRate || ' Hz');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Ton: import_from, Eigenschaften per Schalter', FALSE, SQLERRM);
  END;

  BEGIN
    l_video := ordx.ordx_video.init('FILE', c_dir, l_v01);
    ordx.ordx_video.import(l_video);
    l_ok_b := ja(l_video.format IS NULL AND l_video.source.local = 1
                 AND ordx.ordx_source.pruefsumme(l_video.source) = s(l_v01_soll, 'sha256'));
    ordx.ordx_video.import(l_video, p_set_properties => TRUE);
    melde('MEDIEN', 'Film: import, Eigenschaften per Schalter',
          l_ok_b AND ja(l_video.format = s(l_v01_soll, 'format')
                        AND l_video.numberOfFrames = TO_NUMBER(s(l_v01_soll, 'einzelbilder'))),
          'ohne Schalter: format NULL, mit: ' || l_video.format || ', ' || l_video.numberOfFrames || ' Bilder');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Film: import, Eigenschaften per Schalter', FALSE, SQLERRM);
  END;

  BEGIN
    l_doc := ordx.ordx_doc.init;
    ordx.ordx_doc.import_from(l_doc, 'FILE', c_dir, l_d01, p_set_prop => TRUE);
    melde('MEDIEN', 'Dokument: import_from mit p_set_prop',
          ja(l_doc.format = s(l_d01_soll, 'format') AND l_doc.mimeType = s(l_d01_soll, 'mime')
             AND l_doc.contentLength = TO_NUMBER(s(l_d01_soll, 'bytes'))),
          l_doc.format || ' ' || l_doc.mimeType || ' ' || l_doc.contentLength || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Dokument: import_from mit p_set_prop', FALSE, SQLERRM);
  END;

  -- export je Art, Rundreise ueber die Datei
  FOR i IN 1 .. 4 LOOP
    DECLARE
      l_test   VARCHAR2(60) := CASE i WHEN 1 THEN 'Bild' WHEN 2 THEN 'Ton' WHEN 3 THEN 'Film'
                                      ELSE 'Dokument' END || ': export, Datei byte-gleich';
      l_soll   VARCHAR2(4000) := CASE i WHEN 1 THEN l_b01_soll WHEN 2 THEN l_a01_soll
                                        WHEN 3 THEN l_v01_soll ELSE l_d01_soll END;
      l_quelle ORDSYS.ORDSource;
    BEGIN
      l_name := exportname('m', CASE i WHEN 1 THEN l_b01 WHEN 2 THEN l_a01 WHEN 3 THEN l_v01 ELSE l_d01 END);
      IF i = 1 THEN
        ordx.ordx_image.export(l_bild, 'FILE', c_exp, l_name);
        l_quelle := l_bild.source;
      ELSIF i = 2 THEN
        ordx.ordx_audio.export(l_audio, 'FILE', c_exp, l_name);
        l_quelle := l_audio.source;
      ELSIF i = 3 THEN
        ordx.ordx_video.export(l_video, 'FILE', c_exp, l_name);
        l_quelle := l_video.source;
      ELSE
        ordx.ordx_doc.export(l_doc, 'FILE', c_exp, l_name);
        l_quelle := l_doc.source;
      END IF;
      l_text := sha_datei(c_exp, l_name);
      melde('MEDIEN', l_test,
            ja(l_text = s(l_soll, 'sha256') AND l_quelle.srcLocation = c_exp AND l_quelle.srcName = l_name
               AND l_quelle.local = 1),
            l_name || ', Quelle ' || l_quelle.srcLocation);
    EXCEPTION
      WHEN OTHERS THEN
        melde('MEDIEN', l_test, FALSE, SQLERRM);
    END;
  END LOOP;

  -- Zugriff auf die Quelle je Art: open, read (erste 64 Byte wie in der Datei), write,
  -- trim auf dem lokalen Inhalt, close
  FOR i IN 1 .. 4 LOOP
    DECLARE
      l_art    VARCHAR2(10) := CASE i WHEN 1 THEN 'Bild' WHEN 2 THEN 'Ton' WHEN 3 THEN 'Film'
                                      ELSE 'Dokument' END;
      l_test   VARCHAR2(60) := l_art || ': open/read/write/trim/close_source';
      l_datei  VARCHAR2(400) := CASE i WHEN 1 THEN l_b01 WHEN 2 THEN l_a01 WHEN 3 THEN l_v01 ELSE l_d01 END;
      l_kopf   RAW(64);
      l_offen  NUMBER;
      l_zu     NUMBER;
      l_trim   NUMBER;
      l_laenge NUMBER;
      l_bf     BFILE := BFILENAME(c_dir, l_datei);
    BEGIN
      DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
      l_kopf := DBMS_LOB.SUBSTR(l_bf, 64, 1);
      DBMS_LOB.FILECLOSE(l_bf);
      l_n  := 64;
      l_n2 := 4;
      IF i = 1 THEN
        l_offen := ordx.ordx_image.open_source(l_bild);
        ordx.ordx_image.read_from_source(l_bild, 1, l_n, l_raw);
        ordx.ordx_image.write_to_source(l_bild, 1, l_n2, UTL_RAW.CAST_TO_RAW('ORDX'));
        l_trim   := ordx.ordx_image.trim_source(l_bild, 100);
        l_laenge := DBMS_LOB.GETLENGTH(l_bild.source.localData);
        l_text   := UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_bild.source.localData, 4, 1));
        l_zu     := ordx.ordx_image.close_source(l_bild);
      ELSIF i = 2 THEN
        l_offen := ordx.ordx_audio.open_source(l_audio);
        ordx.ordx_audio.read_from_source(l_audio, 1, l_n, l_raw);
        ordx.ordx_audio.write_to_source(l_audio, 1, l_n2, UTL_RAW.CAST_TO_RAW('ORDX'));
        l_trim   := ordx.ordx_audio.trim_source(l_audio, 100);
        l_laenge := DBMS_LOB.GETLENGTH(l_audio.source.localData);
        l_text   := UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_audio.source.localData, 4, 1));
        l_zu     := ordx.ordx_audio.close_source(l_audio);
      ELSIF i = 3 THEN
        l_offen := ordx.ordx_video.open_source(l_video);
        ordx.ordx_video.read_from_source(l_video, 1, l_n, l_raw);
        ordx.ordx_video.write_to_source(l_video, 1, l_n2, UTL_RAW.CAST_TO_RAW('ORDX'));
        l_trim   := ordx.ordx_video.trim_source(l_video, 100);
        l_laenge := DBMS_LOB.GETLENGTH(l_video.source.localData);
        l_text   := UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_video.source.localData, 4, 1));
        l_zu     := ordx.ordx_video.close_source(l_video);
      ELSE
        l_offen := ordx.ordx_doc.open_source(l_doc);
        ordx.ordx_doc.read_from_source(l_doc, 1, l_n, l_raw);
        ordx.ordx_doc.write_to_source(l_doc, 1, l_n2, UTL_RAW.CAST_TO_RAW('ORDX'));
        l_trim   := ordx.ordx_doc.trim_source(l_doc, 100);
        l_laenge := DBMS_LOB.GETLENGTH(l_doc.source.localData);
        l_text   := UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_doc.source.localData, 4, 1));
        l_zu     := ordx.ordx_doc.close_source(l_doc);
      END IF;
      melde('MEDIEN', l_test,
            ja(l_offen = 0 AND l_n = 64 AND l_raw = l_kopf AND l_n2 = 4 AND l_trim = 0
               AND l_laenge = 100 AND l_text = 'ORDX' AND l_zu = 0),
            'open ' || l_offen || ', read ' || l_n || ' Byte ' ||
            CASE WHEN l_raw = l_kopf THEN 'wie Datei' ELSE 'ABWEICHEND' END ||
            ', write ' || l_n2 || ', trim -> ' || l_laenge || ' Byte, Anfang ' || l_text ||
            ', close ' || l_zu);
    EXCEPTION
      WHEN OTHERS THEN
        IF DBMS_LOB.FILEISOPEN(l_bf) = 1 THEN
          DBMS_LOB.FILECLOSE(l_bf);
        END IF;
        melde('MEDIEN', l_test, FALSE, SQLERRM);
    END;
  END LOOP;

  BEGIN
    l_video2 := ordx.ordx_video.init('FILE', c_dir, l_v01);
    l_q2 := ordx.ordx_video.get_source_object(l_video2);
    melde('MEDIEN', 'Film: get_source_object liefert die Quelle',
          ja(l_q2.srcName = l_v01 AND l_q2.srcLocation = c_dir AND l_q2.local = 0),
          l_q2.srcType || '://' || l_q2.srcLocation || '/' || kurzname(l_q2.srcName));
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Film: get_source_object liefert die Quelle', FALSE, SQLERRM);
  END;

  BEGIN
    l_bild := ordx.ordx_image.init('FILE', c_dir, l_b01, p_set_properties => TRUE);
    ordx.ordx_image.import(l_bild);
    l_bild2 := NULL;
    ordx.ordx_image.copy(l_bild, l_bild2);
    melde('MEDIEN', 'Bild: copy - Attribute, Quellangaben, Inhalt',
          ja(l_bild2.width = l_bild.width AND l_bild2.height = l_bild.height
             AND l_bild2.fileFormat = l_bild.fileFormat AND l_bild2.mimeType = l_bild.mimeType
             AND l_bild2.source.srcName = l_bild.source.srcName AND l_bild2.source.local = 1
             AND DBMS_LOB.ISTEMPORARY(l_bild2.source.localData) = 1
             AND ordx.ordx_source.pruefsumme(l_bild2.source) = s(l_b01_soll, 'sha256')),
          l_bild2.width || 'x' || l_bild2.height || ' ' || l_bild2.fileFormat || ', ' ||
          DBMS_LOB.GETLENGTH(l_bild2.source.localData) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Bild: copy - Attribute, Quellangaben, Inhalt', FALSE, SQLERRM);
  END;

  BEGIN
    l_raw := ordx.ordx_image.process_source_command(l_bild, 'cmd', NULL, l_raw);
    melde('MEDIEN', 'Bild: process_source_command -> ORA-20706', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MEDIEN', 'Bild: process_source_command -> ORA-20706', SQLCODE = -20706,
            SUBSTR(SQLERRM, 1, 150));
  END;

  -- ================================================================= REL
  -- Alle Medien des Manifests: statisches import_from, get_properties ueber BFILE
  -- (gegen set_properties auf der Datei) und ueber BLOB (gegen set_properties auf dem BLOB)
  FOR a IN (SELECT 'BILD' AS art FROM dual UNION ALL SELECT 'AUDIO' FROM dual
            UNION ALL SELECT 'VIDEO' FROM dual UNION ALL SELECT 'DOKUMENT' FROM dual) LOOP
    r_n(a.art)     := 0;
    r_imp(a.art)   := 0;
    r_bfile(a.art) := 0;
    r_blob(a.art)  := 0;
    r_xml(a.art)   := 0;
    r_fehl(a.art)  := 0;
    r_abw(a.art)   := NULL;
  END LOOP;

  l_t0 := SYSTIMESTAMP;
  FOR m IN (SELECT id, art, datei, soll
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id    VARCHAR2(10)   PATH '$.id',
                              art   VARCHAR2(10)   PATH '$.art',
                              datei VARCHAR2(400)  PATH '$.datei',
                              soll  VARCHAR2(4000) FORMAT JSON PATH '$.soll'))
             ORDER BY id) LOOP
    DECLARE
      l_abw VARCHAR2(1000);
      l_bf  BFILE := BFILENAME(c_dir, m.datei);
      l_was VARCHAR2(10);
    BEGIN
      r_n(m.art) := r_n(m.art) + 1;

      -- statisches import_from in einen BLOB
      l_was := 'import';
      blob_frei(l_blob);
      IF m.art = 'BILD' THEN
        ordx.ordx_image.import_from(l_blob, 'FILE', c_dir, m.datei);
      ELSIF m.art = 'AUDIO' THEN
        ordx.ordx_audio.import_from(l_blob, 'FILE', c_dir, m.datei);
      ELSIF m.art = 'VIDEO' THEN
        ordx.ordx_video.import_from(l_blob, 'FILE', c_dir, m.datei);
      ELSE
        ordx.ordx_doc.import_from(l_blob, 'FILE', c_dir, m.datei);
      END IF;
      IF ja(sha(l_blob) = s(m.soll, 'sha256')) THEN
        r_imp(m.art) := r_imp(m.art) + 1;
      ELSE
        rel_abw(m.art, m.id, 'import', 'SHA-256 weicht ab');
      END IF;

      -- Objektspur auf der Datei und auf dem BLOB (werfen nicht)
      l_was := 'objekt';
      IF m.art = 'BILD' THEN
        l_bild := ordx.ordx_image.init('FILE', c_dir, m.datei);
        ordx.ordx_image.set_properties(l_bild, l_json);
        l_bild2 := ordx.ordx_image.aus_blob(l_blob);
        ordx.ordx_image.set_properties(l_bild2, l_json2);
      ELSIF m.art = 'AUDIO' THEN
        l_audio := ordx.ordx_audio.init('FILE', c_dir, m.datei);
        ordx.ordx_audio.set_properties(l_audio, l_json);
        l_audio2 := ordx.ordx_audio.aus_blob(l_blob);
        ordx.ordx_audio.set_properties(l_audio2, l_json2);
      ELSIF m.art = 'VIDEO' THEN
        l_video := ordx.ordx_video.init('FILE', c_dir, m.datei);
        ordx.ordx_video.set_properties(l_video, l_json);
        l_video2 := ordx.ordx_video.aus_blob(l_blob);
        ordx.ordx_video.set_properties(l_video2, l_json2);
      ELSE
        l_doc := ordx.ordx_doc.init('FILE', c_dir, m.datei);
        ordx.ordx_doc.set_properties(l_doc, l_json);
        l_doc2 := ordx.ordx_doc.aus_blob(l_blob);
        ordx.ordx_doc.set_properties(l_doc2, l_json2);
      END IF;
      IF feld(l_json, 'status') = 'FEHLER' THEN
        r_fehl(m.art) := r_fehl(m.art) + 1;
      END IF;

      -- relational ueber BFILE: die Attribute einzeln
      l_was := 'BFILE';
      BEGIN
        l_abw := NULL;
        IF m.art = 'BILD' THEN
          ordx.ordx_image.get_properties(l_bf, l_mime, l_w, l_h, l_fmt, l_cf, l_comp, l_len);
          vgl(l_abw, 'mimeType', l_mime, l_bild.mimeType);
          vgl(l_abw, 'width', TO_CHAR(l_w), TO_CHAR(l_bild.width));
          vgl(l_abw, 'height', TO_CHAR(l_h), TO_CHAR(l_bild.height));
          vgl(l_abw, 'fileFormat', l_fmt, l_bild.fileFormat);
          vgl(l_abw, 'contentFormat', l_cf, l_bild.contentFormat);
          vgl(l_abw, 'compressionFormat', l_comp, l_bild.compressionFormat);
          vgl(l_abw, 'contentLength', TO_CHAR(l_len), TO_CHAR(l_bild.contentLength));
        ELSIF m.art = 'AUDIO' THEN
          ordx.ordx_audio.get_properties(l_bf, l_mime, l_fmt, l_enc, l_ch, l_rate, l_size, l_ct, l_dur);
          vgl(l_abw, 'mimeType', l_mime, l_audio.mimeType);
          vgl(l_abw, 'format', l_fmt, l_audio.format);
          vgl(l_abw, 'encoding', l_enc, l_audio.encoding);
          vgl(l_abw, 'numberOfChannels', TO_CHAR(l_ch), TO_CHAR(l_audio.numberOfChannels));
          vgl(l_abw, 'samplingRate', TO_CHAR(l_rate), TO_CHAR(l_audio.samplingRate));
          vgl(l_abw, 'sampleSize', TO_CHAR(l_size), TO_CHAR(l_audio.sampleSize));
          vgl(l_abw, 'compressionType', l_ct, l_audio.compressionType);
          vgl(l_abw, 'audioDuration', TO_CHAR(l_dur), TO_CHAR(l_audio.audioDuration));
        ELSIF m.art = 'VIDEO' THEN
          ordx.ordx_video.get_properties(l_bf, l_mime, l_fmt, l_w, l_h, l_res, l_frate, l_dur,
                                         l_nfr, l_ct, l_ncol, l_brate);
          vgl(l_abw, 'mimeType', l_mime, l_video.mimeType);
          vgl(l_abw, 'format', l_fmt, l_video.format);
          vgl(l_abw, 'width', TO_CHAR(l_w), TO_CHAR(l_video.width));
          vgl(l_abw, 'height', TO_CHAR(l_h), TO_CHAR(l_video.height));
          vgl(l_abw, 'frameResolution', TO_CHAR(l_res), TO_CHAR(l_video.frameResolution));
          vgl(l_abw, 'frameRate', TO_CHAR(l_frate), TO_CHAR(l_video.frameRate));
          vgl(l_abw, 'videoDuration', TO_CHAR(l_dur), TO_CHAR(l_video.videoDuration));
          vgl(l_abw, 'numberOfFrames', TO_CHAR(l_nfr), TO_CHAR(l_video.numberOfFrames));
          vgl(l_abw, 'compressionType', l_ct, l_video.compressionType);
          vgl(l_abw, 'numberOfColors', TO_CHAR(l_ncol), TO_CHAR(l_video.numberOfColors));
          vgl(l_abw, 'bitRate', TO_CHAR(l_brate), TO_CHAR(l_video.bitRate));
        ELSE
          ordx.ordx_doc.get_properties(l_bf, l_mime, l_fmt, l_len);
          vgl(l_abw, 'mimeType', l_mime, l_doc.mimeType);
          vgl(l_abw, 'format', l_fmt, l_doc.format);
          vgl(l_abw, 'contentLength', TO_CHAR(l_len), TO_CHAR(l_doc.contentLength));
        END IF;
        IF feld(l_json, 'status') = 'FEHLER' THEN
          rel_abw(m.art, m.id, 'BFILE', 'keine Ausnahme, erwartet ORA-' || feld(l_json, 'fehlernummer'));
        ELSIF l_abw IS NULL THEN
          r_bfile(m.art) := r_bfile(m.art) + 1;
        ELSE
          rel_abw(m.art, m.id, 'BFILE', l_abw);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          IF passt(l_json, SQLCODE) THEN
            r_bfile(m.art) := r_bfile(m.art) + 1;
          ELSE
            rel_abw(m.art, m.id, 'BFILE', SUBSTR(SQLERRM, 1, 120));
          END IF;
      END;

      -- relational ueber BLOB: XML und Attribute in einem Aufruf
      l_was := 'BLOB';
      BEGIN
        l_abw := NULL;
        clob_frei(l_clob);
        l_fmt := NULL;
        IF m.art = 'BILD' THEN
          ordx.ordx_image.get_properties(l_blob, l_clob, l_mime, l_w, l_h, l_fmt, l_cf, l_comp, l_len);
          vgl(l_abw, 'mimeType', l_mime, l_bild2.mimeType);
          vgl(l_abw, 'width', TO_CHAR(l_w), TO_CHAR(l_bild2.width));
          vgl(l_abw, 'height', TO_CHAR(l_h), TO_CHAR(l_bild2.height));
          vgl(l_abw, 'fileFormat', l_fmt, l_bild2.fileFormat);
          vgl(l_abw, 'contentFormat', l_cf, l_bild2.contentFormat);
          vgl(l_abw, 'compressionFormat', l_comp, l_bild2.compressionFormat);
          vgl(l_abw, 'contentLength', TO_CHAR(l_len), TO_CHAR(l_bild2.contentLength));
          l_text := bild_xml_gueltig(l_clob);
          IF l_text = 'OK' AND (DBMS_LOB.INSTR(l_clob, '<width>' || l_w || '</width>') = 0
                                OR DBMS_LOB.INSTR(l_clob, '<fileFormat>' || l_fmt || '</fileFormat>') = 0
                                OR DBMS_LOB.INSTR(l_clob, '<mimeType>' || l_mime || '</mimeType>') = 0) THEN
            l_text := 'Werte fehlen im XML';
          END IF;
        ELSIF m.art = 'AUDIO' THEN
          ordx.ordx_audio.get_properties(l_blob, l_clob, l_mime, l_fmt, l_enc, l_ch, l_rate, l_size,
                                         l_ct, l_dur);
          vgl(l_abw, 'mimeType', l_mime, l_audio2.mimeType);
          vgl(l_abw, 'format', l_fmt, l_audio2.format);
          vgl(l_abw, 'encoding', l_enc, l_audio2.encoding);
          vgl(l_abw, 'numberOfChannels', TO_CHAR(l_ch), TO_CHAR(l_audio2.numberOfChannels));
          vgl(l_abw, 'samplingRate', TO_CHAR(l_rate), TO_CHAR(l_audio2.samplingRate));
          vgl(l_abw, 'sampleSize', TO_CHAR(l_size), TO_CHAR(l_audio2.sampleSize));
          vgl(l_abw, 'compressionType', l_ct, l_audio2.compressionType);
          vgl(l_abw, 'audioDuration', TO_CHAR(l_dur), TO_CHAR(l_audio2.audioDuration));
          l_text := ordx_xml_gueltig(l_clob, l_fmt);
        ELSIF m.art = 'VIDEO' THEN
          ordx.ordx_video.get_properties(l_blob, l_clob, l_mime, l_fmt, l_w, l_h, l_res, l_frate, l_dur,
                                         l_nfr, l_ct, l_ncol, l_brate);
          vgl(l_abw, 'mimeType', l_mime, l_video2.mimeType);
          vgl(l_abw, 'format', l_fmt, l_video2.format);
          vgl(l_abw, 'width', TO_CHAR(l_w), TO_CHAR(l_video2.width));
          vgl(l_abw, 'height', TO_CHAR(l_h), TO_CHAR(l_video2.height));
          vgl(l_abw, 'frameResolution', TO_CHAR(l_res), TO_CHAR(l_video2.frameResolution));
          vgl(l_abw, 'frameRate', TO_CHAR(l_frate), TO_CHAR(l_video2.frameRate));
          vgl(l_abw, 'videoDuration', TO_CHAR(l_dur), TO_CHAR(l_video2.videoDuration));
          vgl(l_abw, 'numberOfFrames', TO_CHAR(l_nfr), TO_CHAR(l_video2.numberOfFrames));
          vgl(l_abw, 'compressionType', l_ct, l_video2.compressionType);
          vgl(l_abw, 'numberOfColors', TO_CHAR(l_ncol), TO_CHAR(l_video2.numberOfColors));
          vgl(l_abw, 'bitRate', TO_CHAR(l_brate), TO_CHAR(l_video2.bitRate));
          l_text := ordx_xml_gueltig(l_clob, l_fmt);
        ELSE
          ordx.ordx_doc.get_properties(l_blob, l_clob, l_mime, l_fmt, l_len);
          vgl(l_abw, 'mimeType', l_mime, l_doc2.mimeType);
          vgl(l_abw, 'format', l_fmt, l_doc2.format);
          vgl(l_abw, 'contentLength', TO_CHAR(l_len), TO_CHAR(l_doc2.contentLength));
          l_text := ordx_xml_gueltig(l_clob, l_fmt);
        END IF;
        IF feld(l_json2, 'status') = 'FEHLER' THEN
          rel_abw(m.art, m.id, 'BLOB', 'keine Ausnahme, erwartet ORA-' || feld(l_json2, 'fehlernummer'));
        ELSE
          IF l_abw IS NULL THEN
            r_blob(m.art) := r_blob(m.art) + 1;
          ELSE
            rel_abw(m.art, m.id, 'BLOB', l_abw);
          END IF;
          IF l_text = 'OK' THEN
            r_xml(m.art) := r_xml(m.art) + 1;
          ELSE
            rel_abw(m.art, m.id, 'XML', l_text);
          END IF;
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          IF passt(l_json2, SQLCODE) THEN
            r_blob(m.art) := r_blob(m.art) + 1;
            r_xml(m.art)  := r_xml(m.art) + 1;     -- Fehlerfall: kein XML erwartet
          ELSE
            rel_abw(m.art, m.id, 'BLOB', SUBSTR(SQLERRM, 1, 120));
          END IF;
      END;
    EXCEPTION
      WHEN OTHERS THEN
        rel_abw(m.art, m.id, l_was, SUBSTR(SQLERRM, 1, 150));
    END;
  END LOOP;
  l_n := ms_seit(l_t0);

  FOR a IN (SELECT 'BILD' AS art FROM dual UNION ALL SELECT 'AUDIO' FROM dual
            UNION ALL SELECT 'VIDEO' FROM dual UNION ALL SELECT 'DOKUMENT' FROM dual) LOOP
    melde('REL', a.art || ': import_from, BFILE, BLOB, XML',
          r_n(a.art) > 0 AND r_imp(a.art) = r_n(a.art) AND r_bfile(a.art) = r_n(a.art)
          AND r_blob(a.art) = r_n(a.art) AND r_xml(a.art) = r_n(a.art),
          r_n(a.art) || ' Medien (davon ' || r_fehl(a.art) || ' mit Ausnahme): import ' || r_imp(a.art) ||
          ', BFILE ' || r_bfile(a.art) || ', BLOB ' || r_blob(a.art) || ', XML ' || r_xml(a.art) ||
          CASE WHEN r_abw(a.art) IS NOT NULL THEN ' - ' || r_abw(a.art) END);
  END LOOP;
  melde('REL', 'Laufzeit der relationalen Pruefung', NULL,
        (r_n('BILD') + r_n('AUDIO') + r_n('VIDEO') + r_n('DOKUMENT')) || ' Medien in ' || l_n || ' ms');

  -- statisches export in beiden Formen, import_from mit Format und MIME-Typ
  BEGIN
    blob_frei(l_blob);
    ordx.ordx_image.import_from(l_blob, 'FILE', c_dir, l_b01, l_fmt, l_mime);
    melde('REL', 'import_from mit Format und MIME-Typ (B01)',
          ja(l_fmt = s(l_b01_soll, 'format') AND l_mime = s(l_b01_soll, 'mime')), l_fmt || ' ' || l_mime);
    l_name := exportname('r4', l_b01);
    ordx.ordx_image.export(l_blob, 'FILE', c_exp, l_name);
    l_text := sha_datei(c_exp, l_name);
    l_name := exportname('r3', l_b01);
    ordx.ordx_audio.export(l_blob, c_exp, l_name);
    l_text2 := sha_datei(c_exp, l_name);
    melde('REL', 'export(BLOB, Typ, Ort, Name) / (BLOB, Ort, Name)',
          ja(l_text = s(l_b01_soll, 'sha256') AND l_text2 = s(l_b01_soll, 'sha256')),
          SUBSTR(l_text, 1, 12) || '... / ' || SUBSTR(l_text2, 1, 12) || '...');
  EXCEPTION
    WHEN OTHERS THEN
      melde('REL', 'statisches import_from und export', FALSE, SQLERRM);
  END;

  BEGIN
    blob_frei(l_blob2);
    ordx.ordx_doc.import_from(l_blob2, 'FILE', c_dir, 'fehlerfaelle/f01_leer.jpg', l_fmt, l_mime);
    melde('REL', 'import_from leere Datei: Format, MIME NULL',
          ja(DBMS_LOB.GETLENGTH(l_blob2) = 0 AND l_fmt IS NULL AND l_mime IS NULL),
          DBMS_LOB.GETLENGTH(l_blob2) || ' Byte, format ' || NVL(l_fmt, 'NULL'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('REL', 'import_from leere Datei: Format, MIME NULL', FALSE, SQLERRM);
  END;

  BEGIN
    ordx.ordx_video.export(l_blob, 'HTTP', 'www.example.org', 'b01.jpg');
    melde('REL', 'export(BLOB) nach HTTP -> ORA-20706', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('REL', 'export(BLOB) nach HTTP -> ORA-20706', SQLCODE = -20706, SUBSTR(SQLERRM, 1, 150));
  END;

  -- Formatvorgabe: passend geht, unpassend ORA-20707
  BEGIN
    blob_frei(l_blob);
    ordx.ordx_audio.import_from(l_blob, 'FILE', c_dir, l_a01);
    clob_frei(l_clob);
    ordx.ordx_audio.get_properties(l_blob, l_clob, s(l_a01_soll, 'format'));
    l_ok_b := ja(DBMS_LOB.GETLENGTH(l_clob) > 0);
    BEGIN
      ordx.ordx_audio.get_properties(l_blob, l_clob, 'AIFF');
      melde('REL', 'Formatvorgabe: passend OK, unpassend ORA-20707', FALSE, 'AIFF auf WAV ohne Ausnahme');
    EXCEPTION
      WHEN OTHERS THEN
        melde('REL', 'Formatvorgabe: passend OK, unpassend ORA-20707', l_ok_b AND SQLCODE = -20707,
              SUBSTR(SQLERRM, 1, 150));
    END;
  EXCEPTION
    WHEN OTHERS THEN
      melde('REL', 'Formatvorgabe: passend OK, unpassend ORA-20707', FALSE, SQLERRM);
  END;

  BEGIN
    l_fmt := 'PNGF';
    ordx.ordx_image.get_properties(BFILENAME(c_dir, l_b01), l_clob, l_mime, l_w, l_h, l_fmt, l_cf,
                                   l_comp, l_len);
    melde('REL', 'Bild: Vorgabe PNGF auf JPEG -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('REL', 'Bild: Vorgabe PNGF auf JPEG -> ORA-20707', SQLCODE = -20707,
            SUBSTR(SQLERRM, 1, 150));
  END;

  -- ============================================================= TABELLE
  BEGIN
    testzeile_loeschen;                   -- Reste eines abgebrochenen Laufs
    l_bild := ordx.ordx_image.init('FILE', c_dir, l_b01);
    ordx.ordx_image.import(l_bild);
    l_med := testzeile_anlegen(l_bild);
    melde('TABELLE', 'Testzeile angelegt (autonom, SELBSTTEST95)',
          ja(tabelle_sha(l_med) = s(l_b01_soll, 'sha256')), 'medium_id ' || l_med);
  EXCEPTION
    WHEN OTHERS THEN
      l_med := NULL;
      melde('TABELLE', 'Testzeile angelegt (autonom, SELBSTTEST95)', FALSE, SQLERRM);
  END;

  IF l_med IS NOT NULL THEN
    -- ohne Sperre: der LOB der Tabelle wird durch eine temporaere Kopie ersetzt
    BEGIN
      SELECT bild INTO l_bild FROM ka_bild WHERE medium_id = l_med;
      l_n := 4;
      ordx.ordx_image.write_to_source(l_bild, 1, l_n, UTL_RAW.CAST_TO_RAW('ORDX'));
      l_n2 := ordx.ordx_image.trim_source(l_bild, 1000);
      melde('TABELLE', 'ohne Sperre: temp. Kopie, Tabelle unveraendert',
            ja(DBMS_LOB.ISTEMPORARY(l_bild.source.localData) = 1
               AND UTL_RAW.CAST_TO_VARCHAR2(DBMS_LOB.SUBSTR(l_bild.source.localData, 4, 1)) = 'ORDX'
               AND DBMS_LOB.GETLENGTH(l_bild.source.localData) = 1000
               AND tabelle_sha(l_med) = s(l_b01_soll, 'sha256')),
            'Objekt ' || DBMS_LOB.GETLENGTH(l_bild.source.localData) || ' Byte (temporaer ' ||
            DBMS_LOB.ISTEMPORARY(l_bild.source.localData) || '), Tabelle ' || tabelle_laenge(l_med) || ' Byte');
    EXCEPTION
      WHEN OTHERS THEN
        melde('TABELLE', 'ohne Sperre: temp. Kopie, Tabelle unveraendert', FALSE, SQLERRM);
    END;

    -- mit Sperre: direkt in den LOB der Tabelle (ohne UPDATE sichtbar), danach zurueckrollen
    BEGIN
      SAVEPOINT st95_sperre;
      SELECT bild INTO l_bild FROM ka_bild WHERE medium_id = l_med FOR UPDATE;
      l_n := 4;
      ordx.ordx_image.write_to_source(l_bild, 1, l_n, UTL_RAW.CAST_TO_RAW('ORDX'));
      l_n2 := ordx.ordx_image.trim_source(l_bild, 1000);
      l_text := CASE WHEN DBMS_LOB.ISTEMPORARY(l_bild.source.localData) = 0 THEN 'direkt' ELSE 'Kopie' END;
      l_n := tabelle_laenge(l_med);
      ROLLBACK TO st95_sperre;
      melde('TABELLE', 'mit Sperre: direkt in die Tabelle, zurueckrollbar',
            ja(l_text = 'direkt' AND l_n = 1000 AND tabelle_sha(l_med) = s(l_b01_soll, 'sha256')),
            l_text || ', Tabelle vor dem Zurueckrollen ' || l_n || ' Byte, danach ' ||
            tabelle_laenge(l_med) || ' Byte');
    EXCEPTION
      WHEN OTHERS THEN
        BEGIN
          ROLLBACK TO st95_sperre;
        EXCEPTION
          WHEN OTHERS THEN
            NULL;
        END;
        melde('TABELLE', 'mit Sperre: direkt in die Tabelle, zurueckrollbar', FALSE, SQLERRM);
    END;

    BEGIN
      testzeile_loeschen;
      SELECT COUNT(*) INTO l_n FROM ka_sammlung WHERE kuerzel = 'SELBSTTEST95';
      melde('TABELLE', 'Testzeile entfernt', l_n = 0, l_n || ' Zeilen uebrig');
    EXCEPTION
      WHEN OTHERS THEN
        melde('TABELLE', 'Testzeile entfernt', FALSE, SQLERRM);
    END;
  END IF;

  -- ============================================================== UMFANG
  umfang('ORDSOURCE', 'T', 'ORDX_SOURCE', NULL, NULL);
  umfang('ORDIMAGE',  'T', 'ORDX_IMAGE', 'PROCESS,PROCESSCOPY,APPLYWATERMARK', 'GETMETADATA,PUTMETADATA');
  umfang('ORDAUDIO',  'T', 'ORDX_AUDIO', NULL, NULL);
  umfang('ORDVIDEO',  'T', 'ORDX_VIDEO', NULL, NULL);
  umfang('ORDDOC',    'T', 'ORDX_DOC',   NULL, NULL);
  umfang('ORD_IMAGE', 'P', 'ORDX_IMAGE',
         'APPLYWATERMARK,CONVERT,CROP,FLIP,GRAYSCALE,MIRROR,PAGE,PROCESS,PROCESSCOPY,ROTATE,SCALE,THUMBNAIL',
         'GETMETADATA,PUTMETADATA');
  umfang('ORD_AUDIO', 'P', 'ORDX_AUDIO', NULL, NULL);
  umfang('ORD_VIDEO', 'P', 'ORDX_VIDEO', NULL, NULL);
  umfang('ORD_DOC',   'P', 'ORDX_DOC',   NULL, NULL);

  -- =========================================================== ENDE
  DECLARE
    l_da    BOOLEAN;
    l_laeng NUMBER;
    l_block BINARY_INTEGER;
    l_rest  PLS_INTEGER := 0;
  BEGIN
    FOR i IN 1 .. l_export.COUNT LOOP
      BEGIN
        UTL_FILE.FGETATTR(c_exp, l_export(i), l_da, l_laeng, l_block);
        IF l_da THEN
          UTL_FILE.FREMOVE(c_exp, l_export(i));
        END IF;
        UTL_FILE.FGETATTR(c_exp, l_export(i), l_da, l_laeng, l_block);
        IF l_da THEN
          l_rest := l_rest + 1;
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_rest := l_rest + 1;
      END;
    END LOOP;
    melde('ENDE', 'Exportdateien selbsttest_* entfernt', l_rest = 0,
          l_export.COUNT || ' Dateien, ' || l_rest || ' uebrig');
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENDE', 'Exportdateien selbsttest_* entfernt', FALSE, SQLERRM);
  END;

  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 95 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  blob_frei(l_blob);
  blob_frei(l_blob2);
  clob_frei(l_clob);
  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
