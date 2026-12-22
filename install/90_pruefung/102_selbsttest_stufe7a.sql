-- ===========================================================================
-- ORD_DEMO - Stufe 7a / 102: Selbsttest Metadaten (als ORD_DEMO)
--
-- Prueft getMetadata und putMetadata von ORDX 0.7.0 an allen Bildern des
-- Manifests - Archiv, Fehlerfaelle, Pruefbilder (BFILE aus ORD_DEMO_MEDIEN) -
-- gegen media/metadaten.json (Metadatenlauf der Engine ausserhalb der
-- Datenbank), gegen die Sollwerte des Medien-Generators (manifest.json,
-- "metadaten", ab Nachtrag 7a) und gegen Oracles Schemata in XML DB. Braucht
-- kein geladenes Archiv; nur KOMMENTAR liest KA_ROH (ohne Archiv: INFO).
--
-- ENGINE    ORDX 0.7.x, Teilstufe ab 7a, Java = PL/SQL; Schema
--           urn:ordx:medium:1 registriert (binaer, Eigentuemer ORDX)
-- LESEN     jedes Bild: dieselben Arten, Dokumente und Byte des XML wie
--           ausserhalb (SHA-256); Fehlerfaelle wie ausserhalb mit FEHLER
-- GUELTIG   jedes Dokument jedes Bilds nach seinem Schema gueltig
--           (isSchemaValid), ordImageAttributes zuerst; ALL wirft nur bei
--           unlesbaren Bildern
-- SOLL      jedes Bild mit Sollwerten des Generators: die Dokumente, jedes
--           Feld, die Zahl der ausgelassenen Werte (ORDX-0810) und der
--           kaputten Bloecke (ORDX-0210); die Pruefbilder P43-P51 einzeln
--           (IPTC in JPEG und TIFF, XMP in GIF, UTF-16, an der Grenze, kaputt)
-- TYP       ALL, ORDIMAGE, EXIF, XMP, IPTC-IIM, IPTC an B01; das Objekt
--           (Attribute als ordImageAttributes)
-- PUT       XMP schreiben und wieder lesen: JPEG (UTF-8, UTF-16), PNG, GIF,
--           TIFF, statisch und am Objekt; EXIF bleibt Byte fuer Byte; GIF mit
--           XMP ersetzt, TIFF behaelt IPTC; ueber 65501 Byte in JPEG: ORA-20706
-- PROCESS   process nimmt EXIF und XMP mit (neue Masse im EXIF), nometadata
--           und BMP nicht (ORDX-0611), Thumbnails nie; IPTC nach TIFF
-- KOMMENTAR comments-XML (KA_ROH) nach urn:ordx:medium:1 gueltig
-- FEHLER    ORA-20707 (Typ, ungueltiges XMP, Kodierung), ORA-20706 (BMP),
--           ORA-20703 (kein Bild)
--
-- Schreibt nichts fest (nur temporaere LOBs).
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 102 Selbsttest Stufe 7a: Metadaten (getMetadata, putMetadata) ===
DECLARE
  c_sep    CONSTANT VARCHAR2(1)   := CHR(31);
  c_dir    CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_b01    CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';
  c_b04    CONSTANT VARCHAR2(100) := 'bilder/b04_leuchtturm_travemuende_mittag.png';
  c_b06    CONSTANT VARCHAR2(100) := 'bilder/b06_leuchtturm_dahmeshoeved_nacht_sturm.tif';
  c_b08    CONSTANT VARCHAR2(100) := 'bilder/b08_leuchtturm_westerhever_nacht_animiert.gif';
  c_b20    CONSTANT VARCHAR2(100) := 'bilder/b20_hafen_niendorf_mittag_bewoelkt.bmp';
  c_p43    CONSTANT VARCHAR2(100) := 'varianten/p43_jpeg_exif_iptc_xmp.jpg';
  c_p45    CONSTANT VARCHAR2(100) := 'varianten/p45_tiff_iptc_xmp.tif';
  c_p46    CONSTANT VARCHAR2(100) := 'varianten/p46_gif_xmp.gif';
  c_a01    CONSTANT VARCHAR2(100) := 'audio/a01_strand_westerhever_brandung.wav';
  c_medium CONSTANT VARCHAR2(100) := 'http://xmlns.ordx.local/medium-1.xsd';
  -- Befunde der Erkennung mit Stufe FEHLER (0110, 0111, 0113 sind Warnungen: F03, F13)
  c_erkannt_nicht CONSTANT VARCHAR2(40) := 'ORDX-010[1-4]|ORDX-0112';
  c_ns_x   CONSTANT VARCHAR2(400) :=
    'declare namespace rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"; '
    || 'declare namespace dc="http://purl.org/dc/elements/1.1/"; '
    || 'declare namespace photoshop="http://ns.adobe.com/photoshop/1.0/"; ';

  l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok     PLS_INTEGER := 0;
  l_fehl   PLS_INTEGER := 0;
  l_info   PLS_INTEGER := 0;
  l_cur    SYS_REFCURSOR;
  l_soll   CLOB;
  l_manifest CLOB;
  l_t0     TIMESTAMP := SYSTIMESTAMP;
  l_text   VARCHAR2(4000);
  l_abw    VARCHAR2(3000);
  l_n      NUMBER;
  l_n2     NUMBER;
  l_n3     NUMBER;
  l_json   VARCHAR2(32767);
  l_xml    CLOB;
  l_folge  SYS.XMLSequenceType;
  l_folge2 SYS.XMLSequenceType;
  l_ziel   BLOB;
  l_ziel2  BLOB;
  l_quelle BLOB;
  l_bild   ORDSYS.ORDImage;
  l_doc    XMLTYPE;
  l_da     BOOLEAN := FALSE;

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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 50) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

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

  PROCEDURE soll_laden IS
  BEGIN
    l_soll := json_laden('metadaten.json');
  END soll_laden;

  -- wie oft steht ein Befund-Code im Ergebnis-JSON?
  FUNCTION anzahl_code(p_json VARCHAR2, p_code VARCHAR2) RETURN PLS_INTEGER IS
  BEGIN
    RETURN REGEXP_COUNT(p_json, '"code":"' || p_code || '"');
  END anzahl_code;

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

  PROCEDURE frei(p IN OUT NOCOPY BLOB) IS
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
    DBMS_LOB.CREATETEMPORARY(l_b, TRUE);
    DBMS_LOB.CONVERTTOBLOB(l_b, p, DBMS_LOB.LOBMAXSIZE, l_z, l_q, NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_w);
    l_r := LOWER(ordx.ordx_source.pruefsumme(ORDSYS.ORDSource(l_b, 'LOCAL', NULL, NULL, SYSDATE, 1)));
    DBMS_LOB.FREETEMPORARY(l_b);
    RETURN l_r;
  END sha_clob;

  -- Namensraum der Wurzel eines Dokuments (ob $d Dokument oder Element ist)
  FUNCTION ns(p XMLTYPE) RETURN VARCHAR2 IS
    l_r VARCHAR2(200);
  BEGIN
    SELECT XMLCAST(XMLQUERY('fn:namespace-uri(($d/descendant-or-self::*)[1])' PASSING p AS "d"
                            RETURNING CONTENT) AS VARCHAR2(200))
      INTO l_r FROM dual;
    RETURN l_r;
  END ns;

  -- Wurzeln einer Folge als "ordimage xmp exif" (letzter Teil des Namensraums)
  FUNCTION arten(p SYS.XMLSequenceType) RETURN VARCHAR2 IS
    l_r VARCHAR2(400);
  BEGIN
    IF p IS NULL THEN
      RETURN 'NULL';
    END IF;
    FOR i IN 1 .. p.COUNT LOOP
      l_r := l_r || CASE WHEN i > 1 THEN ' ' END || REGEXP_SUBSTR(ns(p(i)), '[^/]+$');
    END LOOP;
    RETURN NVL(l_r, '-');
  END arten;

  -- das Dokument der Art p_art aus einer Folge
  FUNCTION dok(p SYS.XMLSequenceType, p_art VARCHAR2) RETURN XMLTYPE IS
  BEGIN
    FOR i IN 1 .. p.COUNT LOOP
      IF ns(p(i)) = 'http://xmlns.oracle.com/ord/meta/' || p_art THEN
        RETURN p(i);
      END IF;
    END LOOP;
    RETURN NULL;
  END dok;

  -- Text per XQuery aus einem XMP-Dokument
  FUNCTION xmp_wert(p XMLTYPE, p_pfad VARCHAR2) RETURN VARCHAR2 IS
    l_r VARCHAR2(4000);
  BEGIN
    IF p IS NULL THEN
      RETURN NULL;
    END IF;
    EXECUTE IMMEDIATE 'SELECT XMLCAST(XMLQUERY(''' || c_ns_x || 'string(($d' || p_pfad || ')[1])'' '
                      || 'PASSING :d AS "d" RETURNING CONTENT) AS VARCHAR2(4000)) FROM dual' INTO l_r USING p;
    RETURN l_r;
  END xmp_wert;

  -- Text per XQuery aus einem Dokument nach Oracles Schema p_art (exif, ordimage ...)
  FUNCTION ord_wert(p XMLTYPE, p_art VARCHAR2, p_pfad VARCHAR2) RETURN VARCHAR2 IS
    l_r VARCHAR2(4000);
  BEGIN
    IF p IS NULL THEN
      RETURN NULL;
    END IF;
    EXECUTE IMMEDIATE 'SELECT XMLCAST(XMLQUERY(''declare default element namespace '
                      || '"http://xmlns.oracle.com/ord/meta/' || p_art || '"; string(($d' || p_pfad || ')[1])'' '
                      || 'PASSING :d AS "d" RETURNING CONTENT) AS VARCHAR2(4000)) FROM dual' INTO l_r USING p;
    RETURN l_r;
  END ord_wert;

  FUNCTION exif_wert(p XMLTYPE, p_pfad VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN ord_wert(p, 'exif', p_pfad);
  END exif_wert;

  -- ein XMP-Dokument wie von getMetadata, mit anderem Ort
  FUNCTION xmp_mit_ort(p XMLTYPE, p_ort VARCHAR2) RETURN XMLTYPE IS
  BEGIN
    RETURN XMLTYPE(REPLACE(p.getClobVal(), '>Westerhever</photoshop:City>', '>' || p_ort || '</photoshop:City>'));
  END xmp_mit_ort;

  -- der Block muss mit p_nummer werfen, die Meldung muss p_muster enthalten
  PROCEDURE wirft(p_test VARCHAR2, p_block VARCHAR2, p_nummer PLS_INTEGER, p_muster VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_block;
    melde('FEHLER', p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer AND INSTR(SQLERRM, p_muster) > 0,
            SQLERRM);
  END wirft;

BEGIN
  -- ============================================================== ENGINE
  BEGIN
    melde('ENGINE', 'Version 0.7.x, Teilstufe ab 7a, Java = PL/SQL',
          ja(REGEXP_LIKE(ordx.ordx_info.version, '^0\.7\.') AND ordx.ordx_info.teilstufe >= '7a'
             AND ordx.ordx_info.engine_version = ordx.ordx_info.version),
          'PL/SQL ' || ordx.ordx_info.version || ', Java ' || ordx.ordx_info.engine_version ||
          ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version 0.7.x, Teilstufe ab 7a, Java = PL/SQL', FALSE, SQLERRM);
  END;
  BEGIN
    SELECT COUNT(*), MAX(owner || ', binaer ' || binary) INTO l_n, l_text
      FROM all_xml_schemas WHERE schema_url = c_medium;
    melde('ENGINE', 'Schema urn:ordx:medium:1 registriert', ja(l_n = 1 AND l_text = 'ORDX, binaer YES'),
          c_medium || ': ' || NVL(l_text, 'fehlt'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Schema urn:ordx:medium:1 registriert', FALSE, SQLERRM);
  END;

  -- ======================================================== LESEN, GUELTIG
  BEGIN
    soll_laden;
    SELECT COUNT(*) INTO l_n FROM JSON_TABLE(l_soll, '$.bilder[*]' COLUMNS (k VARCHAR2(20) PATH '$.kennung'));
    l_da := l_n > 0;
    melde('LESEN', 'media/metadaten.json', l_da, l_n || ' Bilder im Soll');
  EXCEPTION
    WHEN OTHERS THEN
      melde('LESEN', 'media/metadaten.json', FALSE,
            SQLERRM || ' - erst den Prueflauf der Engine laufen lassen (NetBeans: Run, F6)');
  END;

  IF l_da THEN
    DECLARE
      l_gleich   PLS_INTEGER := 0;
      l_fehlerf  PLS_INTEGER := 0;
      l_docs     PLS_INTEGER := 0;
      l_gueltig  PLS_INTEGER := 0;
      l_ungueltig VARCHAR2(3000);
      l_reihe    VARCHAR2(3000);
      l_sha      VARCHAR2(64);
      l_fehler   BOOLEAN;
      l_mit_ord  BOOLEAN;
      l_wirft    VARCHAR2(1000);
      l_wirft_ok BOOLEAN := TRUE;
      l_teil     SYS.XMLSequenceType;
    BEGIN
      l_abw := NULL;
      FOR s IN (SELECT j.kennung, j.datei, j.arten, j.dokumente, j.xml_sha256, j.befunde
                  FROM JSON_TABLE(l_soll, '$.bilder[*]'
                         COLUMNS (kennung    VARCHAR2(20)  PATH '$.kennung',
                                  datei      VARCHAR2(400) PATH '$.datei',
                                  arten      VARCHAR2(100) PATH '$.arten',
                                  dokumente  NUMBER        PATH '$.dokumente',
                                  xml_sha256 VARCHAR2(64)  PATH '$.xml_sha256',
                                  befunde    VARCHAR2(400) FORMAT JSON PATH '$.befunde')) j
                 ORDER BY j.kennung) LOOP
        l_fehler := REGEXP_LIKE(s.befunde, c_erkannt_nicht);
        l_json := ordx.ordx_format.metadaten(BFILENAME(c_dir, s.datei), REGEXP_SUBSTR(s.datei, '[^/]+$'),
                                             'ALL', l_xml);
        IF l_fehler THEN
          IF ordx.ordx_fehler.status(l_json) = 'FEHLER' THEN
            l_fehlerf := l_fehlerf + 1;
          ELSE
            dazu(l_abw, s.kennung || ': FEHLER erwartet, Status ' || ordx.ordx_fehler.status(l_json));
          END IF;
        ELSE
          l_sha := sha_clob(l_xml);
          IF l_sha = s.xml_sha256
             AND NVL(ordx.ordx_format.wert(l_json, 'metadaten'), ' ') = NVL(s.arten, ' ')
             AND ordx.ordx_format.wert(l_json, 'dokumente') = TO_CHAR(s.dokumente) THEN
            l_gleich := l_gleich + 1;
          ELSE
            dazu(l_abw, s.kennung || ': ' || ordx.ordx_format.wert(l_json, 'metadaten') || '/'
                        || ordx.ordx_format.wert(l_json, 'dokumente') || ' SHA ' || SUBSTR(l_sha, 1, 12)
                        || ', soll ' || s.arten || '/' || s.dokumente || ' SHA ' || SUBSTR(s.xml_sha256, 1, 12));
          END IF;
          -- GUELTIG: die Folge von getMetadata. Ein Bild, das ORDX nicht lesen kann,
          -- hat keine ordImageAttributes: ALL wirft dann wie setProperties, die
          -- Typen einzeln liefern die Dokumente trotzdem.
          BEGIN
            l_folge := ordx.ordx_image.get_metadata(BFILENAME(c_dir, s.datei), 'ALL');
            l_mit_ord := TRUE;
          EXCEPTION
            WHEN OTHERS THEN
              IF SQLCODE NOT BETWEEN -20709 AND -20701 THEN
                RAISE;
              END IF;
              l_wirft := l_wirft || CASE WHEN l_wirft IS NOT NULL THEN ', ' END
                         || s.kennung || ' ' || REGEXP_SUBSTR(SQLERRM, 'ORDX-[0-9]{4}');
              IF ordx.ordx_fehler.status(ordx.ordx_format.analysieren(BFILENAME(c_dir, s.datei), NULL, 'art=BILD'))
                 <> 'FEHLER' THEN
                l_wirft_ok := FALSE;
                l_wirft := l_wirft || ' (lesbar!)';
              END IF;
              l_folge := SYS.XMLSequenceType();
              FOR t IN (SELECT column_value AS typ FROM TABLE(SYS.ODCIVARCHAR2LIST('XMP', 'EXIF', 'IPTC'))) LOOP
                l_teil := ordx.ordx_image.get_metadata(BFILENAME(c_dir, s.datei), t.typ);
                FOR i IN 1 .. l_teil.COUNT LOOP
                  l_folge.EXTEND;
                  l_folge(l_folge.LAST) := l_teil(i);
                END LOOP;
              END LOOP;
              l_mit_ord := FALSE;
          END;
          IF l_mit_ord AND (ns(l_folge(1)) <> 'http://xmlns.oracle.com/ord/meta/ordimage'
                            OR l_folge.COUNT <> s.dokumente + 1)
             OR NOT l_mit_ord AND l_folge.COUNT <> s.dokumente THEN
            dazu(l_reihe, s.kennung || ': ' || arten(l_folge));
          END IF;
          FOR i IN 1 .. l_folge.COUNT LOOP
            l_docs := l_docs + 1;
            IF l_folge(i).isSchemaValid(ns(l_folge(i)), l_folge(i).getRootElement()) = 1 THEN
              l_gueltig := l_gueltig + 1;
            ELSE
              dazu(l_ungueltig, s.kennung || ' ' || l_folge(i).getRootElement());
            END IF;
          END LOOP;
        END IF;
        IF l_xml IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_xml) = 1 THEN
          DBMS_LOB.FREETEMPORARY(l_xml);
        END IF;
      END LOOP;
      SELECT COUNT(*) INTO l_n FROM JSON_TABLE(l_soll, '$.bilder[*]' COLUMNS (b VARCHAR2(400) FORMAT JSON PATH '$.befunde'))
       WHERE REGEXP_LIKE(b, c_erkannt_nicht);
      SELECT COUNT(*) INTO l_n2 FROM JSON_TABLE(l_soll, '$.bilder[*]' COLUMNS (k VARCHAR2(20) PATH '$.kennung'));
      melde('LESEN', 'Arten, Dokumente, SHA-256 des XML wie ausserhalb', l_abw IS NULL,
            l_gleich || ' von ' || (l_n2 - l_n) || ' Bildern gleich, ' || l_fehlerf || ' von ' || l_n
            || ' Fehlerfaellen mit FEHLER' || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
      melde('GUELTIG', 'jedes Dokument nach seinem Schema', l_ungueltig IS NULL AND l_docs > 0,
            l_gueltig || ' von ' || l_docs || ' gueltig' || CASE WHEN l_ungueltig IS NOT NULL THEN ' - ' || l_ungueltig END);
      melde('GUELTIG', 'ordImageAttributes zuerst, dann die Dokumente', l_reihe IS NULL, NVL(l_reihe, 'alle Bilder'));
      melde('GUELTIG', 'ALL wirft nur bei unlesbaren Bildern', l_wirft_ok,
            NVL(l_wirft, 'bei keinem') || CASE WHEN l_wirft IS NOT NULL THEN ' - die Typen einzeln lesen' END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('LESEN', 'Arten, Dokumente, SHA-256 des XML wie ausserhalb', FALSE, SQLERRM);
    END;
  END IF;

  -- ================================================================ SOLL
  -- Sollwerte des Medien-Generators (manifest.json, "metadaten"): die
  -- Dokumente in Oracles Folge, jedes Feld (Element ohne Namensraum, das nr-te),
  -- die Zahl der ausgelassenen Werte und der kaputten Bloecke.
  BEGIN
    l_manifest := json_laden('manifest.json');
    DECLARE
      l_bilder   PLS_INTEGER := 0;
      l_gleich   PLS_INTEGER := 0;
      l_felder   PLS_INTEGER := 0;
      l_abw_b    VARCHAR2(3000);
      l_doks     VARCHAR2(100);
      l_ist      VARCHAR2(100);
      l_wert     VARCHAR2(4000);
      l_x        XMLTYPE;
      l_n810     PLS_INTEGER;
      l_n210     PLS_INTEGER;
    BEGIN
      FOR m IN (SELECT j.id, j.datei, j.variante, j.dokumente, j.felder,
                       REGEXP_COUNT(j.aus, '"') / 2 AS n_aus, REGEXP_COUNT(j.kaputt, '"') / 2 AS n_kaputt
                  FROM JSON_TABLE(l_manifest, '$.medien[*]'
                         COLUMNS (id        VARCHAR2(10)   PATH '$.id',
                                  datei     VARCHAR2(400)  PATH '$.datei',
                                  variante  VARCHAR2(5)    PATH '$.variante',
                                  dokumente VARCHAR2(200)  FORMAT JSON PATH '$.metadaten.dokumente',
                                  aus       VARCHAR2(1000) FORMAT JSON PATH '$.metadaten.ausgelassen',
                                  kaputt    VARCHAR2(1000) FORMAT JSON PATH '$.metadaten.kaputt',
                                  felder    CLOB           FORMAT JSON PATH '$.metadaten.felder')) j
                 WHERE j.dokumente IS NOT NULL
                 ORDER BY j.id) LOOP
        l_bilder := l_bilder + 1;
        l_abw := NULL;
        l_json := ordx.ordx_format.metadaten(BFILENAME(c_dir, m.datei), REGEXP_SUBSTR(m.datei, '[^/]+$'),
                                             'ALL', l_xml);
        l_x := CASE WHEN l_xml IS NOT NULL AND DBMS_LOB.GETLENGTH(l_xml) > 0 THEN XMLTYPE(l_xml) END;
        -- Dokumente: ["xmp","exif"] -> xmp exif
        l_doks := TRIM(REGEXP_REPLACE(m.dokumente, '[^a-z]+', ' '));
        IF l_x IS NULL THEN
          l_ist := NULL;
        ELSE
          SELECT LISTAGG(REGEXP_SUBSTR(x.ns, '[^/]+$'), ' ') WITHIN GROUP (ORDER BY x.nr)
            INTO l_ist
            FROM XMLTABLE('/metadaten/*' PASSING l_x
                   COLUMNS nr FOR ORDINALITY,
                           ns VARCHAR2(200) PATH 'fn:namespace-uri(.)') x;
        END IF;
        IF NVL(l_ist, '-') <> NVL(l_doks, '-') THEN
          dazu(l_abw, 'Dokumente ' || NVL(l_ist, '-') || ', soll ' || NVL(l_doks, '-'));
        END IF;
        FOR f IN (SELECT ff.dokument, ff.feld, ff.nr, ff.wert
                    FROM JSON_TABLE(m.felder, '$[*]'
                           COLUMNS (dokument VARCHAR2(10)   PATH '$.dokument',
                                    feld     VARCHAR2(60)   PATH '$.feld',
                                    nr       NUMBER         PATH '$.nr',
                                    wert     VARCHAR2(4000) PATH '$.wert')) ff) LOOP
          l_felder := l_felder + 1;
          l_wert := NULL;
          IF l_x IS NOT NULL THEN
            SELECT XMLCAST(XMLQUERY(
                     'string(((($d/metadaten/*[local-name() = $r])[1])//*[local-name() = $f])[position() = $n])'
                     PASSING l_x AS "d", f.dokument || 'Metadata' AS "r", f.feld AS "f", f.nr AS "n"
                     RETURNING CONTENT) AS VARCHAR2(4000))
              INTO l_wert FROM dual;
          END IF;
          IF l_wert IS NULL OR l_wert <> f.wert THEN
            dazu(l_abw, f.dokument || ' ' || f.feld || CASE WHEN f.nr > 1 THEN '[' || f.nr || ']' END || ' = "'
                        || SUBSTR(l_wert, 1, 60) || '", soll "' || SUBSTR(f.wert, 1, 60) || '"');
          END IF;
        END LOOP;
        l_n810 := anzahl_code(l_json, 'ORDX-0810');
        l_n210 := anzahl_code(l_json, 'ORDX-0210');
        IF l_n810 <> NVL(m.n_aus, 0) OR l_n210 <> NVL(m.n_kaputt, 0) THEN
          dazu(l_abw, 'ausgelassen ' || l_n810 || ' (soll ' || NVL(m.n_aus, 0) || '), kaputt ' || l_n210
                      || ' (soll ' || NVL(m.n_kaputt, 0) || ')');
        END IF;
        IF l_abw IS NULL THEN
          l_gleich := l_gleich + 1;
        ELSE
          dazu(l_abw_b, m.id || ': ' || l_abw);
        END IF;
        IF m.variante = 'true' AND m.id >= 'P43' THEN
          melde('SOLL', m.id || ' ' || SUBSTR(REGEXP_SUBSTR(m.datei, '[^/]+$'), 1, 30) || ': '
                         || NVL(l_doks, 'keine'), l_abw IS NULL,
                NVL(l_abw, NVL(l_ist, 'keine') || CASE WHEN l_n810 + l_n210 > 0 THEN ', 0810: ' || l_n810
                                                                                 || ', 0210: ' || l_n210 END));
        END IF;
        IF l_xml IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_xml) = 1 THEN
          DBMS_LOB.FREETEMPORARY(l_xml);
        END IF;
      END LOOP;
      IF l_bilder = 0 THEN
        melde('SOLL', 'Sollwerte des Generators', FALSE,
              'manifest.json ohne "metadaten" - Medien-Generator ab Nachtrag 7a laufen lassen');
      ELSE
        melde('SOLL', 'alle Bilder mit Sollwerten des Generators', l_abw_b IS NULL,
              l_gleich || ' von ' || l_bilder || ' Bildern gleich, ' || l_felder || ' Felder'
              || CASE WHEN l_abw_b IS NOT NULL THEN ' - ' || l_abw_b END);
      END IF;
    END;
  EXCEPTION
    WHEN OTHERS THEN
      melde('SOLL', 'Sollwerte des Generators', FALSE, SQLERRM);
  END;

  -- ================================================================= TYP
  BEGIN
    l_text := NULL;
    FOR t IN (SELECT column_value AS typ FROM TABLE(SYS.ODCIVARCHAR2LIST('ALL', 'ORDIMAGE', 'EXIF', 'XMP',
                                                                          'IPTC-IIM', 'iptc'))) LOOP
      l_folge := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_b01), t.typ);
      l_text := l_text || t.typ || '=' || arten(l_folge) || ' ';
    END LOOP;
    melde('TYP', 'B01: ALL, ORDIMAGE, EXIF, XMP, IPTC-IIM, iptc',
          l_text = 'ALL=ordimage xmp exif ORDIMAGE=ordimage EXIF=exif XMP=xmp IPTC-IIM=- iptc=- ', l_text);
    l_folge := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_b01), 'ALL');
    melde('TYP', 'B01: Titel (XMP), Make und Breite (EXIF)',
          ja(xmp_wert(dok(l_folge, 'xmp'), '//dc:title//rdf:li') = 'Leuchtturm Westerheversand im Morgenlicht'
             AND exif_wert(dok(l_folge, 'exif'), '//Make') = 'Kuestenarchiv'
             AND exif_wert(dok(l_folge, 'exif'), '//GPSLatitude') = '54.373'),
          xmp_wert(dok(l_folge, 'xmp'), '//dc:title//rdf:li') || ' | ' || exif_wert(dok(l_folge, 'exif'), '//Make')
          || ' | ' || exif_wert(dok(l_folge, 'exif'), '//GPSLatitude'));
    l_quelle := laden(c_b01);
    l_bild := ordx.ordx_image.aus_blob(l_quelle, 'b01.jpg', TRUE);
    l_folge := ordx.ordx_image.get_metadata(l_bild);
    l_doc := dok(l_folge, 'ordimage');
    l_text := ord_wert(l_doc, 'ordimage', '//width') || 'x' || ord_wert(l_doc, 'ordimage', '//height') || ' '
              || ord_wert(l_doc, 'ordimage', '//fileFormat');
    melde('TYP', 'Objekt: ALL, ordImageAttributes aus den Attributen',
          ja(arten(l_folge) = 'ordimage xmp exif' AND l_text = '1280x720 JFIF'), arten(l_folge) || ', ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('TYP', 'getMetadata an B01', FALSE, SQLERRM);
  END;

  -- ================================================================= PUT
  BEGIN
    l_folge := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_b01), 'ALL');
    l_doc := xmp_mit_ort(dok(l_folge, 'xmp'), 'Hallig Hooge');
    l_ziel := NULL;
    ordx.ordx_image.put_metadata(BFILENAME(c_dir, c_b01), l_ziel, l_doc);
    l_folge2 := ordx.ordx_image.get_metadata(l_ziel, 'ALL');
    melde('PUT', 'JPEG: XMP neu, EXIF Byte fuer Byte gleich',
          ja(xmp_wert(dok(l_folge2, 'xmp'), '//photoshop:City') = 'Hallig Hooge'
             AND arten(l_folge2) = 'ordimage xmp exif'
             AND DBMS_LOB.COMPARE(dok(l_folge, 'exif').getClobVal(), dok(l_folge2, 'exif').getClobVal()) = 0),
          arten(l_folge2) || ', City ' || xmp_wert(dok(l_folge2, 'xmp'), '//photoshop:City') || ', '
          || DBMS_LOB.GETLENGTH(l_ziel) || ' Byte');
    -- zweimal schreiben: das XMP wird ersetzt, nicht angehaengt
    l_ziel2 := NULL;
    ordx.ordx_image.put_metadata(l_ziel, l_ziel2, xmp_mit_ort(dok(l_folge, 'xmp'), 'Pellworm'));
    l_folge2 := ordx.ordx_image.get_metadata(l_ziel2, 'XMP');
    l_n := DBMS_LOB.INSTR(l_ziel2, UTL_RAW.CAST_TO_RAW('http://ns.adobe.com/xap/1.0/' || CHR(0)));
    l_n2 := DBMS_LOB.INSTR(l_ziel2, UTL_RAW.CAST_TO_RAW('http://ns.adobe.com/xap/1.0/' || CHR(0)), 1, 2);
    melde('PUT', 'JPEG zweimal: ersetzt (ein APP1 mit XMP)',
          ja(xmp_wert(l_folge2(1), '//photoshop:City') = 'Pellworm' AND l_n > 0 AND l_n2 = 0),
          'City ' || xmp_wert(l_folge2(1), '//photoshop:City') || ', XMP-Kopf an ' || l_n || ' und ' || l_n2);
    frei(l_ziel2);
    ordx.ordx_image.put_metadata(BFILENAME(c_dir, c_b01), l_ziel2, l_doc, 'XMP', 'UTF-16');
    l_folge2 := ordx.ordx_image.get_metadata(l_ziel2, 'XMP');
    melde('PUT', 'JPEG in UTF-16: liest sich gleich',
          ja(DBMS_LOB.COMPARE(l_folge2(1).getClobVal(),
                              dok(ordx.ordx_image.get_metadata(l_ziel, 'XMP'), 'xmp').getClobVal()) = 0),
          DBMS_LOB.GETLENGTH(l_ziel2) - DBMS_LOB.GETLENGTH(l_ziel) || ' Byte mehr als in UTF-8');
    frei(l_ziel2);
    FOR b IN (SELECT column_value AS datei FROM TABLE(SYS.ODCIVARCHAR2LIST(c_b04, c_b08, c_b06))) LOOP
      l_ziel2 := NULL;
      ordx.ordx_image.put_metadata(BFILENAME(c_dir, b.datei), l_ziel2, l_doc);
      l_folge2 := ordx.ordx_image.get_metadata(l_ziel2, 'ALL');
      melde('PUT', UPPER(REGEXP_SUBSTR(b.datei, '[^.]+$')) || ': XMP schreiben und lesen',
            ja(xmp_wert(dok(l_folge2, 'xmp'), '//photoshop:City') = 'Hallig Hooge'),
            arten(l_folge2) || ', ' || DBMS_LOB.GETLENGTH(l_ziel2) || ' Byte');
      frei(l_ziel2);
    END LOOP;
    -- GIF mit XMP (P46): ersetzt; TIFF mit IPTC (P45): IPTC und EXIF bleiben
    l_folge := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_p46), 'XMP');
    l_ziel2 := NULL;
    ordx.ordx_image.put_metadata(BFILENAME(c_dir, c_p46), l_ziel2,
                                 XMLTYPE(REPLACE(l_folge(1).getClobVal(), '</photoshop:City>', ' (neu)</photoshop:City>')));
    l_folge2 := ordx.ordx_image.get_metadata(l_ziel2, 'XMP');
    -- Kopf der Erweiterung 21 FF 0B "XMP DataXMP" (der Text allein steht auch im Titel von P46)
    l_n := DBMS_LOB.INSTR(l_ziel2, UTL_RAW.CONCAT(HEXTORAW('21FF0B'), UTL_RAW.CAST_TO_RAW('XMP DataXMP')));
    l_n2 := DBMS_LOB.INSTR(l_ziel2, UTL_RAW.CONCAT(HEXTORAW('21FF0B'), UTL_RAW.CAST_TO_RAW('XMP DataXMP')), 1, 2);
    melde('PUT', 'GIF mit XMP (P46): ersetzt, eine Erweiterung',
          ja(xmp_wert(l_folge2(1), '//photoshop:City') = 'Helgoland (neu)' AND l_n > 0 AND l_n2 = 0),
          'City ' || xmp_wert(l_folge2(1), '//photoshop:City') || ', Erweiterung an ' || l_n || ' und ' || l_n2);
    frei(l_ziel2);
    l_folge := ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_p45), 'ALL');
    l_ziel2 := NULL;
    ordx.ordx_image.put_metadata(BFILENAME(c_dir, c_p45), l_ziel2, l_doc, 'XMP', 'UTF-16LE');
    l_folge2 := ordx.ordx_image.get_metadata(l_ziel2, 'ALL');
    melde('PUT', 'TIFF mit IPTC (P45), UTF-16LE: IPTC und EXIF bleiben',
          ja(arten(l_folge2) = 'ordimage xmp exif iptc'
             AND xmp_wert(dok(l_folge2, 'xmp'), '//photoshop:City') = 'Hallig Hooge'
             AND DBMS_LOB.COMPARE(dok(l_folge, 'iptc').getClobVal(), dok(l_folge2, 'iptc').getClobVal()) = 0
             AND DBMS_LOB.COMPARE(dok(l_folge, 'exif').getClobVal(), dok(l_folge2, 'exif').getClobVal()) = 0),
          arten(l_folge2) || ', ' || DBMS_LOB.GETLENGTH(l_ziel2) || ' Byte');
    frei(l_ziel2);
    -- ueber der Grenze von JPEG: ORDX-0803 (ORA-20706); in PNG geht es
    DECLARE
      l_gross CLOB;
      l_teil  VARCHAR2(32767) := RPAD('Wattenmeer', 32000, 'Wattenmeer');
    BEGIN
      l_gross := dok(ordx.ordx_image.get_metadata(BFILENAME(c_dir, c_b01), 'XMP'), 'xmp').getClobVal();
      l_gross := REPLACE(l_gross, '>Westerhever</photoshop:City>', '>' || 'X' || '</photoshop:City>');
      l_gross := REPLACE(l_gross, '>X</photoshop:City>', '>' || l_teil || '</photoshop:City>');
      l_gross := REPLACE(l_gross, '</photoshop:City>', l_teil || '</photoshop:City>');
      l_ziel2 := NULL;
      BEGIN
        ordx.ordx_image.put_metadata(BFILENAME(c_dir, c_b01), l_ziel2, XMLTYPE(l_gross));
        melde('PUT', 'JPEG mit 64 KB XMP: ORA-20706 (ORDX-0803)', FALSE, 'keine Ausnahme');
      EXCEPTION
        WHEN OTHERS THEN
          melde('PUT', 'JPEG mit 64 KB XMP: ORA-20706 (ORDX-0803)',
                SQLCODE = -20706 AND INSTR(SQLERRM, 'ORDX-0803') > 0, SUBSTR(SQLERRM, 1, 200));
      END;
      frei(l_ziel2);
      ordx.ordx_image.put_metadata(BFILENAME(c_dir, c_b04), l_ziel2, XMLTYPE(l_gross));
      -- das alte XMP von B04 (rund 1,7 KB) wird ersetzt: gut 62 KB mehr
      l_folge2 := ordx.ordx_image.get_metadata(l_ziel2, 'XMP');
      melde('PUT', 'PNG mit 64 KB XMP: geht, liest sich wieder',
            ja(DBMS_LOB.GETLENGTH(l_ziel2) > DBMS_LOB.GETLENGTH(BFILENAME(c_dir, c_b04)) + 60000
               AND l_folge2.COUNT = 1 AND DBMS_LOB.GETLENGTH(l_folge2(1).getClobVal()) > 64000),
            DBMS_LOB.GETLENGTH(l_ziel2) || ' Byte (B04: ' || DBMS_LOB.GETLENGTH(BFILENAME(c_dir, c_b04)) || ')');
      frei(l_ziel2);
    EXCEPTION
      WHEN OTHERS THEN
        melde('PUT', 'XMP ueber der Grenze von JPEG', FALSE, SQLERRM);
    END;
    -- am Objekt (lokal): Inhalt und Attribute
    l_bild := ordx.ordx_image.aus_blob(laden(c_b01), 'b01.jpg', TRUE);
    l_n := l_bild.contentLength;
    ordx.ordx_image.put_metadata(l_bild, l_doc);
    l_folge2 := ordx.ordx_image.get_metadata(l_bild, 'ALL');
    melde('PUT', 'Objekt: XMP neu, contentLength stimmt',
          ja(xmp_wert(dok(l_folge2, 'xmp'), '//photoshop:City') = 'Hallig Hooge'
             AND l_bild.contentLength = DBMS_LOB.GETLENGTH(l_bild.source.localData) AND l_bild.contentLength <> l_n),
          'vorher ' || l_n || ', nachher ' || l_bild.contentLength || ' Byte, ' || arten(l_folge2));
    frei(l_ziel);
  EXCEPTION
    WHEN OTHERS THEN
      melde('PUT', 'putMetadata', FALSE, SQLERRM);
  END;

  -- ============================================================= PROCESS
  BEGIN
    l_ziel := NULL;
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b01), 'maxScale=320 240', l_ziel);
    l_folge := ordx.ordx_image.get_metadata(l_ziel, 'ALL');
    melde('PROCESS', 'process nimmt EXIF und XMP mit, neue Masse',
          ja(arten(l_folge) = 'ordimage xmp exif' AND exif_wert(dok(l_folge, 'exif'), '//PixelXDimension') = '320'
             AND exif_wert(dok(l_folge, 'exif'), '//PixelYDimension') = '180'
             AND exif_wert(dok(l_folge, 'exif'), '//Make') = 'Kuestenarchiv'),
          arten(l_folge) || ', EXIF ' || exif_wert(dok(l_folge, 'exif'), '//PixelXDimension') || 'x'
          || exif_wert(dok(l_folge, 'exif'), '//PixelYDimension'));
    frei(l_ziel);
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b01), 'maxScale=320 240 nometadata', l_ziel);
    l_json := ordx.ordx_format.letztes_ergebnis;
    l_folge := ordx.ordx_image.get_metadata(l_ziel, 'ALL');
    melde('PROCESS', 'nometadata: ohne, Hinweis ORDX-0611',
          ja(arten(l_folge) = 'ordimage' AND INSTR(l_json, 'ORDX-0611') > 0), arten(l_folge));
    frei(l_ziel);
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b01), 'fileFormat=BMPF maxScale=100 100', l_ziel);
    l_json := ordx.ordx_format.letztes_ergebnis;
    melde('PROCESS', 'nach BMP: Hinweis ORDX-0611', INSTR(l_json, 'ORDX-0611') > 0,
          REGEXP_SUBSTR(l_json, 'ORDX-0611[^"]*"[^"]*"[^"]*"'));
    frei(l_ziel);
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b01), 'fileFormat=PNGF maxScale=100 100', l_ziel);
    l_folge := ordx.ordx_image.get_metadata(l_ziel, 'ALL');
    melde('PROCESS', 'nach PNG: EXIF (eXIf) und XMP (iTXt)', arten(l_folge) = 'ordimage xmp exif', arten(l_folge));
    frei(l_ziel);
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_p43), 'fileFormat=TIFF', l_ziel);
    l_folge := ordx.ordx_image.get_metadata(l_ziel, 'ALL');
    melde('PROCESS', 'P43 nach TIFF: EXIF, IPTC und XMP', arten(l_folge) = 'ordimage xmp exif iptc', arten(l_folge));
    frei(l_ziel);
    ordx.ordx_image.thumbnail(BFILENAME(c_dir, c_b01), l_ziel);
    l_folge := ordx.ordx_image.get_metadata(l_ziel, 'ALL');
    melde('PROCESS', 'Thumbnail ohne Metadaten', arten(l_folge) = 'ordimage', arten(l_folge));
    frei(l_ziel);
  EXCEPTION
    WHEN OTHERS THEN
      melde('PROCESS', 'process mit Metadaten', FALSE, SQLERRM);
  END;

  -- =========================================================== KOMMENTAR
  BEGIN
    SELECT COUNT(*), SUM(CASE WHEN r.eigenschaften.isSchemaValid(c_medium, 'medium') = 1 THEN 1 ELSE 0 END)
      INTO l_n, l_n2
      FROM ka_roh r
     WHERE r.art <> 'BILD' AND r.eigenschaften IS NOT NULL;
    IF l_n = 0 THEN
      melde('KOMMENTAR', 'comments-XML nach urn:ordx:medium:1', NULL, 'Archiv nicht geladen');
    ELSE
      melde('KOMMENTAR', 'comments-XML nach urn:ordx:medium:1', l_n = l_n2,
            l_n2 || ' von ' || l_n || ' Toenen, Filmen und Dokumenten in KA_ROH gueltig');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      melde('KOMMENTAR', 'comments-XML nach urn:ordx:medium:1', FALSE, SQLERRM);
  END;

  -- ============================================================== FEHLER
  wirft('Metadatentyp FOO', 'DECLARE f SYS.XMLSequenceType; BEGIN f := ordx.ordx_image.get_metadata('
        || 'BFILENAME(''' || c_dir || ''', ''' || c_b01 || '''), ''FOO''); END;', -20707, 'ORDX-0801');
  wirft('Ton ist kein Bild', 'DECLARE f SYS.XMLSequenceType; BEGIN f := ordx.ordx_image.get_metadata('
        || 'BFILENAME(''' || c_dir || ''', ''' || c_a01 || ''')); END;', -20703, 'ORDX-0104');
  wirft('putMetadata mit EXIF', 'DECLARE z BLOB; BEGIN ordx.ordx_image.put_metadata(BFILENAME(''' || c_dir
        || ''', ''' || c_b01 || '''), z, XMLTYPE(''<exifMetadata xmlns="http://xmlns.oracle.com/ord/meta/exif"/>''),'
        || ' ''EXIF''); END;', -20707, 'nur XMP');
  wirft('putMetadata mit ungueltigem XMP', 'DECLARE z BLOB; BEGIN ordx.ordx_image.put_metadata(BFILENAME('''
        || c_dir || ''', ''' || c_b01 || '''), z, XMLTYPE(''<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">'
        || '<kaputt/></xmpMetadata>'')); END;', -20707, 'kein gueltiges xmpMetadata');
  wirft('PNG in UTF-16', 'DECLARE z BLOB; f SYS.XMLSequenceType := ordx.ordx_image.get_metadata(BFILENAME('''
        || c_dir || ''', ''' || c_b04 || '''), ''XMP''); BEGIN ordx.ordx_image.put_metadata(BFILENAME(''' || c_dir
        || ''', ''' || c_b04 || '''), z, f(1), ''XMP'', ''UTF-16''); END;', -20707, 'ORDX-0804');
  wirft('BMP kann kein XMP', 'DECLARE z BLOB; f SYS.XMLSequenceType := ordx.ordx_image.get_metadata(BFILENAME('''
        || c_dir || ''', ''' || c_b01 || '''), ''XMP''); BEGIN ordx.ordx_image.put_metadata(BFILENAME(''' || c_dir
        || ''', ''' || c_b20 || '''), z, f(1)); END;', -20706, 'ORDX-0805');

  -- ================================================================ ENDE
  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 102 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_soll IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_soll) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_soll);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
