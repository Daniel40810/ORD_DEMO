-- ===========================================================================
-- ORD_DEMO - Stufe 5 / 98: Selbsttest Bildwerkstatt (als ORD_DEMO, Stand 5c)
--
-- Prueft die Process-Sprache von ORDX (ab 5a) und die Wasserzeichen und
-- Thumbnails (ab 5b): Befehle, die Proben aus media/bearbeitung.json
-- (Sollwerte des Probenlaufs ausserhalb der Datenbank), alle Aufrufformen von
-- process, processCopy und applyWatermark, die Prozeduren aus ORD_IMAGE, die
-- SQL/MM-Thumbnails (ORDX_SI), die Kataloge der Formatwandlungen und der
-- Thumbnail-Formate und den Umfang.
-- Nur lesend: gearbeitet wird mit temporaeren LOBs, das Archiv bleibt
-- unberuehrt.
--
-- ENGINE    Version 0.5.x oder 0.6.x, Teilstufe ab 5b, Java = PL/SQL
-- BEFEHL    gueltige Befehle in kanonischer Form, ungueltige mit ihrem Befund
-- PROBE     je Probe (Art BEFEHL, TEXT, BILD, THUMBNAIL, SI): bearbeiten bzw.
--           Wasserzeichen bzw. Thumbnail, Format, Masse, Inhalts- und
--           Kompressionsformat, Hinweise, kanonischer Befehl bzw. wirksame
--           Eigenschaften und logging; zurueckgelesen mit Pixel-Pruefsumme
--           (verlustfrei) bzw. SHA-256 und Laenge der Datei (JPEG)
-- AUFRUF    ORDImage: process_copy (Datei -> neues Bild, -> init()), process
--           (lokal; Datei -> ORA-20707); statisch: process an Ort und Stelle,
--           mit Angaben zur Quelle, process_copy aus BLOB und BFILE
-- ORD_IMAGE convert, crop, flip, grayscale, mirror, page, rotate, scale
--           (Breite/Hoehe und Faktor) je an Ort und Stelle, BFILE -> Ziel,
--           BLOB -> Ziel
-- FEHLER    ungueltiger Befehl, nicht unterstuetztes Ziel, falsche Zahl,
--           eingeschleuster Operator, page bei PNG, leerer BLOB, fehlende
--           Datei, kein Bild
-- WASSERZ.  applyWatermark: ORDImage mit Text und Bild (Ziel NULL und init()),
--           statisch BLOB/BLOB, BLOB/Text, BFILE/Text, BFILE/BFILE, logging,
--           Methode und statisch liefern dieselben Bytes, Fehler
-- THUMBNAIL ORD_IMAGE.thumbnail in drei Formen; ORDX_SI.si_get_thmbnl und
--           si_get_sized_thmbnl fuer BLOB, BFILE und ORDImage, auch in SQL
-- KATALOG   ORDSYS.SI_IMAGE_FORMAT_CONVERSIONS (240 Paare) gegen ORDX: jedes
--           Paar kann ORDX, oder ORDX liest die Quelle bzw. schreibt das
--           Ziel nicht (CALS, FPIX, PCXF, PICT, RPIX); kein ORDX-Paar fehlt
--           bei Oracle; SI_THUMBNAIL_FORMATS (15) gegen ORDX (12)
-- UMFANG    process/processCopy, applyWatermark, thumbnail und die
--           ORD_IMAGE-Prozeduren in ORDX_IMAGE; die Thumbnails in ORDX_SI
--
-- Der erste Lauf nach dem Einspielen dauert: Die OJVM fuehrt den neuen
-- Java-Code zunaechst interpretiert aus und uebersetzt ihn nach und nach
-- (Inventar 5a); spaetere Laeufe sind deutlich schneller.
--
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 98 Selbsttest Stufe 5: Bildwerkstatt (process) ===
DECLARE
  c_sep  CONSTANT VARCHAR2(1)   := CHR(31);
  c_dir  CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_b04  CONSTANT VARCHAR2(100) := 'bilder/b04_leuchtturm_travemuende_mittag.png';
  c_p12  CONSTANT VARCHAR2(100) := 'varianten/p12_tiff_mehrseitig.tif';
  c_p06  CONSTANT VARCHAR2(100) := 'varianten/p06_png_rgba.png';
  c_b01  CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';

  l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok     PLS_INTEGER := 0;
  l_fehl   PLS_INTEGER := 0;
  l_info   PLS_INTEGER := 0;
  l_cur    SYS_REFCURSOR;
  l_proben CLOB;
  l_t0     TIMESTAMP := SYSTIMESTAMP;
  l_t1     TIMESTAMP;
  l_text   VARCHAR2(4000);
  l_engine VARCHAR2(40);
  l_java   VARCHAR2(40);
  l_n      NUMBER;
  l_bild   ORDSYS.ORDImage;
  l_dest   ORDSYS.ORDImage;
  l_b      BLOB;
  l_d      BLOB;
  l_w      BLOB;
  l_d2     BLOB;
  l_log    VARCHAR2(4000);
  l_wz     ORDSYS.ORDImage;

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

  FUNCTION feld(p_json VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    IF NOT l.has(p_name) OR l.get(p_name).is_null() THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN l.get(p_name).is_string() THEN l.get_string(p_name)
                ELSE l.get(p_name).to_string() END;
  END feld;

  -- Codes der Befunde eines Ergebnisses, durch Komma getrennt
  FUNCTION codes(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_arr JSON_ARRAY_T;
    l_t   VARCHAR2(4000);
  BEGIN
    l_arr := JSON_OBJECT_T.parse(p_json).get_array('befunde');
    IF l_arr IS NULL THEN
      RETURN NULL;
    END IF;
    FOR i IN 0 .. l_arr.get_size() - 1 LOOP
      l_t := l_t || CASE WHEN i > 0 THEN ',' END || TREAT(l_arr.get(i) AS JSON_OBJECT_T).get_string('code');
    END LOOP;
    RETURN l_t;
  END codes;

  -- Abweichung vom Soll; verglichen wird nur, was das Soll nennt
  PROCEDURE v(p_abw IN OUT NOCOPY VARCHAR2, p_name VARCHAR2, p_ist VARCHAR2, p_soll VARCHAR2) IS
  BEGIN
    IF p_soll IS NOT NULL AND NOT ja(p_ist = p_soll) THEN
      p_abw := SUBSTR(p_abw || p_name || ' soll=' || p_soll || ' ist=' || NVL(p_ist, 'null') || ' ', 1, 1000);
    END IF;
  END v;

  PROCEDURE frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  -- Datei aus media/ als temporaerer BLOB
  FUNCTION blob_aus_datei(p_datei VARCHAR2) RETURN BLOB IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_bf    BFILE := BFILENAME(c_dir, p_datei);
    l_lob   BLOB;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_lob, TRUE);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_lob, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    DBMS_LOB.FILECLOSE(l_bf);
    RETURN l_lob;
  END blob_aus_datei;

  PROCEDURE proben_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_datei BFILE := BFILENAME(c_dir, 'bearbeitung.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_proben, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_proben, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  END proben_laden;

  -- bevorzugte Endung eines Bildformats (WBMP erkennt ORDX nur an der Endung)
  FUNCTION endung(p_format VARCHAR2) RETURN VARCHAR2 IS
    l_e VARCHAR2(200);
  BEGIN
    SELECT REGEXP_SUBSTR(endungen, '[^,]+') INTO l_e
      FROM ordx.ordx_formate
     WHERE format = p_format AND art = 'BILD' AND ROWNUM = 1;
    RETURN l_e;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'bin';
  END endung;

  -- JSON-Liste der Eigenschaften einer Probe als Text (je Eintrag eine Zeile)
  FUNCTION eig_text(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_arr JSON_ARRAY_T;
    l_t   VARCHAR2(4000);
  BEGIN
    IF p_json IS NULL THEN
      RETURN NULL;
    END IF;
    l_arr := JSON_ARRAY_T.parse(p_json);
    FOR i IN 0 .. l_arr.get_size() - 1 LOOP
      l_t := l_t || CASE WHEN i > 0 THEN CHR(10) END || l_arr.get_string(i);
    END LOOP;
    RETURN l_t;
  END eig_text;

  -- Eigenschaften eines BLOB (ORD_IMAGE.getProperties) als "FORMAT BxH INHALT KOMPRESSION"
  FUNCTION eigenschaften(p_lob BLOB) RETURN VARCHAR2 IS
    l_mime VARCHAR2(4000);
    l_w    INTEGER;
    l_h    INTEGER;
    l_ff   VARCHAR2(4000);
    l_cf   VARCHAR2(4000);
    l_comp VARCHAR2(4000);
    l_len  INTEGER;
  BEGIN
    IF p_lob IS NULL THEN
      RETURN 'kein Ziel';
    END IF;
    ordx.ordx_image.get_properties(p_lob, l_mime, l_w, l_h, l_ff, l_cf, l_comp, l_len);
    RETURN l_ff || ' ' || l_w || 'x' || l_h || ' ' || l_cf || ' ' || l_comp;
  END eigenschaften;

  -- ein gueltiger Befehl und seine kanonische Form
  PROCEDURE befehl(p_befehl VARCHAR2, p_soll VARCHAR2) IS
    l_j VARCHAR2(32767);
  BEGIN
    l_j := ordx.ordx_format.befehl_pruefen(p_befehl);
    melde('BEFEHL', SUBSTR('''' || p_befehl || '''', 1, 50),
          ja(feld(l_j, 'status') = 'OK') AND gleich(feld(l_j, 'befehl'), p_soll),
          NVL(feld(l_j, 'befehl'), '(leer)') || CASE WHEN feld(l_j, 'status') <> 'OK'
                                                     THEN ' ' || feld(l_j, 'fehlertext') END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('BEFEHL', SUBSTR('''' || p_befehl || '''', 1, 50), FALSE, SQLERRM);
  END befehl;

  -- ein ungueltiger Befehl und sein Befund
  PROCEDURE befehl_fehler(p_befehl VARCHAR2, p_code VARCHAR2) IS
    l_j VARCHAR2(32767);
  BEGIN
    l_j := ordx.ordx_format.befehl_pruefen(p_befehl);
    melde('BEFEHL', SUBSTR('''' || p_befehl || ''' -> ' || p_code, 1, 50),
          ja(feld(l_j, 'status') = 'FEHLER') AND ja(SUBSTR(feld(l_j, 'fehlertext'), 1, 9) = p_code),
          feld(l_j, 'fehlertext'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('BEFEHL', SUBSTR('''' || p_befehl || ''' -> ' || p_code, 1, 50), FALSE, SQLERRM);
  END befehl_fehler;

  -- eine Prozedur aus ORD_IMAGE in drei Formen: an Ort und Stelle, BFILE -> Ziel, BLOB -> Ziel
  PROCEDURE drei(p_op VARCHAR2, p_datei VARCHAR2, p_soll VARCHAR2) IS
    l_q BLOB;
    l_z BLOB;
    l_f BFILE := BFILENAME(c_dir, p_datei);
    l_e VARCHAR2(4000);

    PROCEDURE ort IS
    BEGIN
      IF p_op = 'convert' THEN
        ordx.ordx_image.convert(l_q, 'GIFF');
      ELSIF p_op = 'crop' THEN
        ordx.ordx_image.crop(l_q, 100, 100, 300, 200);
      ELSIF p_op = 'flip' THEN
        ordx.ordx_image.flip(l_q);
      ELSIF p_op = 'grayscale' THEN
        ordx.ordx_image.grayscale(l_q);
      ELSIF p_op = 'mirror' THEN
        ordx.ordx_image.mirror(l_q);
      ELSIF p_op = 'page' THEN
        ordx.ordx_image.page(l_q, 1);
      ELSIF p_op = 'rotate' THEN
        ordx.ordx_image.rotate(l_q, 90);
      ELSIF p_op = 'scale' THEN
        ordx.ordx_image.scale(l_q, 200, 200);
      ELSE
        ordx.ordx_image.scale(l_q, 0.5);
      END IF;
    END ort;

    PROCEDURE aus_datei IS
    BEGIN
      IF p_op = 'convert' THEN
        ordx.ordx_image.convert(l_f, 'GIFF', l_z);
      ELSIF p_op = 'crop' THEN
        ordx.ordx_image.crop(l_f, 100, 100, 300, 200, l_z);
      ELSIF p_op = 'flip' THEN
        ordx.ordx_image.flip(l_f, l_z);
      ELSIF p_op = 'grayscale' THEN
        ordx.ordx_image.grayscale(l_f, l_z);
      ELSIF p_op = 'mirror' THEN
        ordx.ordx_image.mirror(l_f, l_z);
      ELSIF p_op = 'page' THEN
        ordx.ordx_image.page(l_f, 1, l_z);
      ELSIF p_op = 'rotate' THEN
        ordx.ordx_image.rotate(l_f, 90, l_z);
      ELSIF p_op = 'scale' THEN
        ordx.ordx_image.scale(l_f, 200, 200, l_z);
      ELSE
        ordx.ordx_image.scale(l_f, 0.5, l_z);
      END IF;
    END aus_datei;

    PROCEDURE aus_blob IS
    BEGIN
      IF p_op = 'convert' THEN
        ordx.ordx_image.convert(l_q, 'GIFF', l_z);
      ELSIF p_op = 'crop' THEN
        ordx.ordx_image.crop(l_q, 100, 100, 300, 200, l_z);
      ELSIF p_op = 'flip' THEN
        ordx.ordx_image.flip(l_q, l_z);
      ELSIF p_op = 'grayscale' THEN
        ordx.ordx_image.grayscale(l_q, l_z);
      ELSIF p_op = 'mirror' THEN
        ordx.ordx_image.mirror(l_q, l_z);
      ELSIF p_op = 'page' THEN
        ordx.ordx_image.page(l_q, 1, l_z);
      ELSIF p_op = 'rotate' THEN
        ordx.ordx_image.rotate(l_q, 90, l_z);
      ELSIF p_op = 'scale' THEN
        ordx.ordx_image.scale(l_q, 200, 200, l_z);
      ELSE
        ordx.ordx_image.scale(l_q, 0.5, l_z);
      END IF;
    END aus_blob;
  BEGIN
    BEGIN
      l_q := blob_aus_datei(p_datei);
      ort;
      l_e := eigenschaften(l_q);
      melde('ORD_IMAGE', p_op || ': an Ort und Stelle', gleich(l_e, p_soll), l_e);
      frei(l_q);
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_q);
        melde('ORD_IMAGE', p_op || ': an Ort und Stelle', FALSE, SQLERRM);
    END;
    BEGIN
      l_z := NULL;
      aus_datei;
      l_e := eigenschaften(l_z);
      melde('ORD_IMAGE', p_op || ': BFILE -> Ziel (NULL)', gleich(l_e, p_soll), l_e);
      frei(l_z);
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_z);
        melde('ORD_IMAGE', p_op || ': BFILE -> Ziel (NULL)', FALSE, SQLERRM);
    END;
    BEGIN
      l_q := blob_aus_datei(p_datei);
      DBMS_LOB.CREATETEMPORARY(l_z, TRUE);
      DBMS_LOB.WRITEAPPEND(l_z, 4, UTL_RAW.CAST_TO_RAW('alt!'));
      aus_blob;
      l_e := eigenschaften(l_z);
      melde('ORD_IMAGE', p_op || ': BLOB -> Ziel (vorhanden)', gleich(l_e, p_soll), l_e);
      frei(l_q);
      frei(l_z);
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_q);
        frei(l_z);
        melde('ORD_IMAGE', p_op || ': BLOB -> Ziel (vorhanden)', FALSE, SQLERRM);
    END;
  END drei;

BEGIN
  -- ============================================================== ENGINE
  BEGIN
    melde('ENGINE', 'Version 0.5.x bis 0.7.x, Teilstufe ab 5b, Java = PL/SQL',
          ja(REGEXP_LIKE(ordx.ordx_info.version, '^0\.[567]\.') AND ordx.ordx_info.teilstufe >= '5b'
             AND ordx.ordx_info.engine_version = ordx.ordx_info.version),
          'PL/SQL ' || ordx.ordx_info.version || ', Java ' || ordx.ordx_info.engine_version ||
          ', Teilstufe ' || ordx.ordx_info.teilstufe);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ENGINE', 'Version 0.5.x/0.6.x, Teilstufe ab 5b, Java = PL/SQL', FALSE, SQLERRM);
  END;

  -- ============================================================== BEFEHL
  befehl('maxScale=80 80', 'maxScale=80 80');
  befehl('fileformat = png  ,  MAXSCALE=200 200, sharpen=0 "2.0"', 'fileFormat=PNGF maxScale=200 200 sharpen=0 2');
  befehl('contentformat=8bitlut quantize = mediancut 2', 'contentFormat=8BITLUTRGB quantize=MEDIANCUT 2');
  befehl('fileFormat=jpeg compressionQuality=highcomp scale=0.5',
         'fileFormat=JFIF scale=0.5 compressionQuality=HIGHCOMP');
  befehl('flip mirror rotate=-45.5 cut=10 20 30 40 page=1', 'page=1 cut=10 20 30 40 rotate=-45.5 mirror flip');
  befehl('gamma="1.8" contrast=10 240 transparencyFillColor=red',
         'gamma=1.8 contrast=10 240 transparencyFillColor=255 0 0');
  befehl('fileFormat=TIFF tiled compressionFormat=lzwhdiff contentFormat=16bitgrayscalea',
         'fileFormat=TIFF contentFormat=16BITGRAYSCALEA compressionFormat=LZWHDIFF tiled');
  befehl('', NULL);
  befehl_fehler('maxscale=80', 'ORDX-0603');
  befehl_fehler('groesse=80 80', 'ORDX-0602');
  befehl_fehler('scale=0.5 maxScale=80 80', 'ORDX-0604');
  befehl_fehler('scale=0.5 scale=2', 'ORDX-0601');
  befehl_fehler('fileFormat=PICT', 'ORDX-0605');
  befehl_fehler('contentFormat=24bitbsqrgb', 'ORDX-0605');
  befehl_fehler('channelOrder=RGB', 'ORDX-0605');
  befehl_fehler('rotate=1e3', 'ORDX-0603');
  BEGIN
    l_text := ordx.ordx_image.befehl('MAXSCALE=80 80 fileformat=gif');
    melde('BEFEHL', 'ordx_image.befehl: kanonisch', gleich(l_text, 'fileFormat=GIFF maxScale=80 80'), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('BEFEHL', 'ordx_image.befehl: kanonisch', FALSE, SQLERRM);
  END;
  BEGIN
    l_text := ordx.ordx_image.befehl('maxScale=80');
    melde('BEFEHL', 'ordx_image.befehl: ungueltig -> ORA-20707', FALSE, 'keine Ausnahme: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('BEFEHL', 'ordx_image.befehl: ungueltig -> ORA-20707', SQLCODE = -20707, SUBSTR(SQLERRM, 1, 150));
  END;

  -- =============================================================== PROBE
  BEGIN
    proben_laden;
    SELECT COUNT(id), MAX(engine), MAX(java) INTO l_n, l_engine, l_java
      FROM JSON_TABLE(l_proben, '$'
             COLUMNS (engine VARCHAR2(40) PATH '$.engine',
                      java   VARCHAR2(40) PATH '$.java',
                      NESTED PATH '$.proben[*]' COLUMNS (id VARCHAR2(10) PATH '$.id')));
    melde('PROBE', 'media/bearbeitung.json gelesen', l_n > 0,
          l_n || ' Proben, Sollwerte von Engine ' || l_engine || ' unter Java ' || l_java);
  EXCEPTION
    WHEN OTHERS THEN
      melde('PROBE', 'media/bearbeitung.json gelesen', FALSE,
            SQLERRM || ' - erst den Prueflauf der Engine laufen lassen (NetBeans: Run, F6)');
      l_n := 0;
  END;
  IF l_n > 0 THEN
    l_t1 := SYSTIMESTAMP;
    FOR p IN (SELECT *
                FROM JSON_TABLE(l_proben, '$.proben[*]'
                       COLUMNS (id         VARCHAR2(10)   PATH '$.id',
                                art        VARCHAR2(10)   PATH '$.art',
                                datei      VARCHAR2(400)  PATH '$.datei',
                                befehl     VARCHAR2(4000) PATH '$.befehl',
                                w_text     VARCHAR2(4000) PATH '$.text',
                                eig        VARCHAR2(4000) FORMAT JSON PATH '$.eigenschaften',
                                zusatz     VARCHAR2(400)  PATH '$.zusatz',
                                g_hoehe    NUMBER         PATH '$.groesse[0]',
                                g_breite   NUMBER         PATH '$.groesse[1]',
                                kanonisch  VARCHAR2(4000) PATH '$.kanonisch',
                                s_format   VARCHAR2(10)   PATH '$.soll.format',
                                s_breite   NUMBER         PATH '$.soll.breite',
                                s_hoehe    NUMBER         PATH '$.soll.hoehe',
                                s_inhalt   VARCHAR2(40)   PATH '$.soll.inhaltsformat',
                                s_kompr    VARCHAR2(40)   PATH '$.soll.kompression',
                                s_hinweise VARCHAR2(400)  PATH '$.soll.hinweise',
                                s_logging  VARCHAR2(4000) PATH '$.soll.logging',
                                s_bytes    NUMBER         PATH '$.soll.bytes',
                                s_sha      VARCHAR2(64)   PATH '$.soll.sha256',
                                s_pixel    VARCHAR2(64)   PATH '$.soll.pixel_sha256'))
               ORDER BY id) LOOP
      DECLARE
        l_art   VARCHAR2(10) := NVL(p.art, 'BEFEHL');
        l_name  VARCHAR2(400) := SUBSTR(p.datei, INSTR(p.datei, '/', -1) + 1);
        l_titel VARCHAR2(200);
        l_ziel  BLOB;
        l_e     VARCHAR2(32767);
        l_r     VARCHAR2(32767);
        l_abw   VARCHAR2(1000);
        l_tp    TIMESTAMP := SYSTIMESTAMP;
        l_ms    NUMBER;
      BEGIN
        l_titel := SUBSTR(RPAD(p.id, 4) || CASE l_art
                     WHEN 'TEXT' THEN 'TEXT ' || p.w_text
                     WHEN 'BILD' THEN 'BILD ' || SUBSTR(p.zusatz, INSTR(p.zusatz, '/', -1) + 1)
                     WHEN 'THUMBNAIL' THEN 'thumbnail'
                     WHEN 'SI' THEN 'si_get_sized_thmbnl ' || p.g_hoehe || ' ' || p.g_breite
                     ELSE p.befehl END, 1, 50);
        IF l_art = 'TEXT' THEN
          l_e := ordx.ordx_format.wasserzeichen(BFILENAME(c_dir, p.datei), l_name, p.w_text, eig_text(p.eig), l_ziel);
        ELSIF l_art = 'BILD' THEN
          l_e := ordx.ordx_format.wasserzeichen_bild(BFILENAME(c_dir, p.datei), l_name, BFILENAME(c_dir, p.zusatz),
                                                     eig_text(p.eig), l_ziel);
        ELSIF l_art = 'THUMBNAIL' THEN
          ordx.ordx_image.thumbnail(BFILENAME(c_dir, p.datei), l_ziel);
          l_e := ordx.ordx_format.analysieren(l_ziel, 'ergebnis.' || endung(p.s_format), 'art=BILD');
        ELSIF l_art = 'SI' THEN
          l_ziel := ordx.ordx_si.si_get_sized_thmbnl(BFILENAME(c_dir, p.datei), p.g_hoehe, p.g_breite);
          l_e := ordx.ordx_format.analysieren(l_ziel, 'ergebnis.' || endung(p.s_format), 'art=BILD');
        ELSE
          l_e := ordx.ordx_format.bearbeiten(BFILENAME(c_dir, p.datei), l_name, p.befehl, l_ziel);
        END IF;
        l_ms := ms_seit(l_tp);
        IF feld(l_e, 'status') = 'FEHLER' THEN
          melde('PROBE', l_titel, FALSE, feld(l_e, 'fehlertext'));
        ELSE
          v(l_abw, 'format', feld(l_e, 'format'), p.s_format);
          v(l_abw, 'breite', feld(l_e, 'breite'), TO_CHAR(p.s_breite));
          v(l_abw, 'hoehe', feld(l_e, 'hoehe'), TO_CHAR(p.s_hoehe));
          v(l_abw, 'inhaltsformat', feld(l_e, 'inhaltsformat'), p.s_inhalt);
          v(l_abw, 'kompression', feld(l_e, 'kompression'), p.s_kompr);
          IF l_art IN ('TEXT', 'BILD') THEN
            v(l_abw, 'wasserzeichen', feld(l_e, 'wasserzeichen'), p.kanonisch);
            IF NOT gleich(feld(l_e, 'logging'), p.s_logging) THEN
              l_abw := SUBSTR(l_abw || 'logging soll=' || NVL(p.s_logging, '-') || ' ist=' ||
                              NVL(feld(l_e, 'logging'), '-') || ' ', 1, 1000);
            END IF;
          ELSIF l_art = 'BEFEHL' THEN
            v(l_abw, 'befehl', feld(l_e, 'befehl'), p.kanonisch);
          END IF;
          -- Thumbnails kommen aus ORD_IMAGE/ORDX_SI ohne Ergebnis-JSON: keine Hinweise
          IF l_art NOT IN ('THUMBNAIL', 'SI') AND NOT gleich(codes(l_e), p.s_hinweise) THEN
            l_abw := SUBSTR(l_abw || 'hinweise soll=' || NVL(p.s_hinweise, '-') || ' ist=' ||
                            NVL(codes(l_e), '-') || ' ', 1, 1000);
          END IF;
          l_r := ordx.ordx_format.analysieren(l_ziel, 'ergebnis.' || endung(p.s_format), 'tiefe=voll; pruefsumme=ja');
          IF feld(l_r, 'status') <> 'OK' THEN
            l_abw := SUBSTR(l_abw || 'zurueckgelesen ' || feld(l_r, 'status') || ' ' ||
                            feld(l_r, 'fehlertext') || ' ', 1, 1000);
          ELSIF p.s_format = 'JFIF' THEN
            v(l_abw, 'bytes', feld(l_r, 'bytes'), TO_CHAR(p.s_bytes));
            v(l_abw, 'sha256', feld(l_r, 'sha256'), p.s_sha);
          ELSE
            v(l_abw, 'pixel_sha256', feld(l_r, 'pixel_sha256'), p.s_pixel);
          END IF;
          melde('PROBE', l_titel, l_abw IS NULL,
                NVL(l_abw, feld(l_e, 'format') || ' ' || feld(l_e, 'breite') || 'x' || feld(l_e, 'hoehe') ||
                           ' ' || feld(l_e, 'inhaltsformat') || ' ' || feld(l_e, 'kompression') ||
                           ', ' || feld(l_e, 'bytes') || ' Byte' ||
                           CASE WHEN codes(l_e) IS NOT NULL THEN ', ' || codes(l_e) END ||
                           ', ' || l_ms || ' ms'));
        END IF;
        frei(l_ziel);
      EXCEPTION
        WHEN OTHERS THEN
          frei(l_ziel);
          melde('PROBE', l_titel, FALSE, SQLERRM);
      END;
    END LOOP;
    melde('PROBE', 'Dauer aller Proben', NULL, TO_CHAR(ms_seit(l_t1) / 1000, 'FM99990D0') || ' s');
  END IF;

  -- ============================================================== AUFRUF
  BEGIN
    l_bild := ordx.ordx_image.init('FILE', c_dir, c_b04);
    l_dest := NULL;
    ordx.ordx_image.process_copy(l_bild, 'maxScale=100 100 fileFormat=GIFF', l_dest);
    melde('AUFRUF', 'process_copy: Datei -> neues Bild (NULL)',
          ja(l_dest.fileFormat = 'GIFF' AND l_dest.width = 100 AND l_dest.height = 75
             AND l_dest.mimeType = 'image/gif' AND l_dest.source.local = 1
             AND l_dest.contentLength = DBMS_LOB.GETLENGTH(l_dest.source.localData)),
          l_dest.fileFormat || ' ' || l_dest.width || 'x' || l_dest.height || ' ' || l_dest.contentFormat ||
          ', ' || l_dest.contentLength || ' Byte, local=' || l_dest.source.local);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUFRUF', 'process_copy: Datei -> neues Bild (NULL)', FALSE, SQLERRM);
  END;

  BEGIN
    ordx.ordx_image.process(l_bild, 'flip');
    melde('AUFRUF', 'process auf Datei -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUFRUF', 'process auf Datei -> ORA-20707', SQLCODE = -20707, SUBSTR(SQLERRM, 1, 150));
  END;

  BEGIN
    ordx.ordx_image.process(l_dest, 'rotate=90');
    melde('AUFRUF', 'process: lokales Bild an Ort und Stelle',
          ja(l_dest.fileFormat = 'GIFF' AND l_dest.width = 75 AND l_dest.height = 100
             AND l_dest.contentLength = DBMS_LOB.GETLENGTH(l_dest.source.localData)
             AND l_dest.source.updateTime IS NOT NULL),
          l_dest.fileFormat || ' ' || l_dest.width || 'x' || l_dest.height || ' ' || l_dest.contentFormat ||
          ', ' || l_dest.contentLength || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUFRUF', 'process: lokales Bild an Ort und Stelle', FALSE, SQLERRM);
  END;
  IF l_dest IS NOT NULL THEN
    frei(l_dest.source.localData);
  END IF;

  BEGIN
    l_dest := ordx.ordx_image.init;
    ordx.ordx_image.process_copy(l_bild, 'fileFormat=TIFF compressionFormat=LZW', l_dest);
    melde('AUFRUF', 'process_copy: in init() (EMPTY_BLOB wird ersetzt)',
          ja(l_dest.fileFormat = 'TIFF' AND l_dest.compressionFormat = 'LZW' AND l_dest.width = 1024
             AND DBMS_LOB.ISTEMPORARY(l_dest.source.localData) = 1
             AND l_dest.contentLength = DBMS_LOB.GETLENGTH(l_dest.source.localData)),
          l_dest.fileFormat || ' ' || l_dest.width || 'x' || l_dest.height || ' ' || l_dest.compressionFormat ||
          ', ' || l_dest.contentLength || ' Byte');
    frei(l_dest.source.localData);
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUFRUF', 'process_copy: in init() (EMPTY_BLOB wird ersetzt)', FALSE, SQLERRM);
  END;

  BEGIN
    l_b := blob_aus_datei(c_b04);
    ordx.ordx_image.process(l_b, 'fileFormat=JFIF maxScale=200 200');
    l_text := eigenschaften(l_b);
    melde('AUFRUF', 'statisch process: BLOB an Ort und Stelle', gleich(l_text, 'JFIF 200x150 24BITRGB JPEG'),
          l_text);
    frei(l_b);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      melde('AUFRUF', 'statisch process: BLOB an Ort und Stelle', FALSE, SQLERRM);
  END;

  BEGIN
    l_b := blob_aus_datei(c_b04);
    ordx.ordx_image.process(l_b, 'mirror', 1024, 768, 'PNGF', '24BITRGB', 'DEFLATE');
    l_text := eigenschaften(l_b);
    melde('AUFRUF', 'statisch process: mit passenden Angaben', gleich(l_text, 'PNGF 1024x768 24BITRGB DEFLATE'),
          l_text);
    frei(l_b);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      melde('AUFRUF', 'statisch process: mit passenden Angaben', FALSE, SQLERRM);
  END;

  BEGIN
    l_b := blob_aus_datei(c_b04);
    ordx.ordx_image.process(l_b, 'mirror', 99, NULL, NULL, NULL, NULL);
    frei(l_b);
    melde('AUFRUF', 'statisch process: falsche Breite -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      melde('AUFRUF', 'statisch process: falsche Breite -> ORA-20707', SQLCODE = -20707, SUBSTR(SQLERRM, 1, 150));
  END;

  BEGIN
    l_b := blob_aus_datei(c_b04);
    l_d := NULL;
    ordx.ordx_image.process_copy(l_b, 'cut=0 0 512 384 fileFormat=BMPF', l_d);
    l_text := eigenschaften(l_d);
    melde('AUFRUF', 'statisch process_copy: BLOB -> Ziel (NULL)', gleich(l_text, 'BMPF 512x384 24BITRGB NONE'),
          l_text);
    frei(l_b);
    frei(l_d);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      frei(l_d);
      melde('AUFRUF', 'statisch process_copy: BLOB -> Ziel (NULL)', FALSE, SQLERRM);
  END;

  BEGIN
    l_d := NULL;
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b04), 'fileFormat=TGAF compressionFormat=TARGARLE', l_d,
                                 1024, 768, 'PNGF', NULL, NULL);
    l_text := eigenschaften(l_d);
    melde('AUFRUF', 'statisch process_copy: BFILE mit Angaben', gleich(l_text, 'TGAF 1024x768 24BITRGB TARGARLE'),
          l_text);
    frei(l_d);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_d);
      melde('AUFRUF', 'statisch process_copy: BFILE mit Angaben', FALSE, SQLERRM);
  END;

  BEGIN
    l_d := NULL;
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b04), 'flip', l_d, NULL, NULL, 'JFIF', NULL, NULL);
    frei(l_d);
    melde('AUFRUF', 'statisch process_copy: Format falsch -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_d);
      melde('AUFRUF', 'statisch process_copy: Format falsch -> ORA-20707', SQLCODE = -20707,
            SUBSTR(SQLERRM, 1, 150));
  END;

  -- =========================================================== ORD_IMAGE
  drei('convert', c_b04, 'GIFF 1024x768 8BITLUTRGB GIFLZW');
  drei('crop', c_b04, 'PNGF 300x200 24BITRGB DEFLATE');
  drei('flip', c_b04, 'PNGF 1024x768 24BITRGB DEFLATE');
  drei('grayscale', c_b04, 'PNGF 1024x768 8BITGRAYSCALE DEFLATE');
  drei('mirror', c_b04, 'PNGF 1024x768 24BITRGB DEFLATE');
  drei('page', c_p12, 'TIFF 60x40 32BITRGBA DEFLATE');
  drei('rotate', c_b04, 'PNGF 768x1024 24BITRGB DEFLATE');
  drei('scale', c_b04, 'PNGF 200x150 24BITRGB DEFLATE');
  drei('scale (Faktor)', c_b04, 'PNGF 512x384 24BITRGB DEFLATE');

  -- ============================================================== FEHLER
  BEGIN
    l_b := blob_aus_datei(c_b04);
    l_d := NULL;
    ordx.ordx_image.process_copy(l_b, 'groesse=80 80', l_d);
    melde('FEHLER', 'unbekannter Operator -> ORA-20707 (ORDX-0602)', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'unbekannter Operator -> ORA-20707 (ORDX-0602)',
            SQLCODE = -20707 AND INSTR(SQLERRM, 'ORDX-0602') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.process_copy(l_b, 'fileFormat=PICT', l_d);
    melde('FEHLER', 'fileFormat=PICT -> ORA-20706 (ORDX-0605)', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'fileFormat=PICT -> ORA-20706 (ORDX-0605)',
            SQLCODE = -20706 AND INSTR(SQLERRM, 'ORDX-0605') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.process_copy(l_b, 'fileFormat=JFIF contentFormat=32bitrgba', l_d);
    melde('FEHLER', 'RGBA in JFIF -> ORA-20706 (ORDX-0605)', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'RGBA in JFIF -> ORA-20706 (ORDX-0605)',
            SQLCODE = -20706 AND INSTR(SQLERRM, 'ORDX-0605') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.crop(l_b, 1.5, 0, 10, 10, l_d);
    melde('FEHLER', 'crop mit 1.5 -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'crop mit 1.5 -> ORA-20707', SQLCODE = -20707, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.convert(l_b, 'PNG cut=0 0 1 1', l_d);
    melde('FEHLER', 'convert mit eingeschleustem Operator -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'convert mit eingeschleustem Operator -> ORA-20707', SQLCODE = -20707,
            SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.process_copy(l_b, 'cut=1000 700 100 100', l_d);
    melde('FEHLER', 'cut ausserhalb -> ORA-20707 (ORDX-0603)', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'cut ausserhalb -> ORA-20707 (ORDX-0603)',
            SQLCODE = -20707 AND INSTR(SQLERRM, 'ORDX-0603') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.page(BFILENAME(c_dir, c_b04), 1, l_d);
    melde('FEHLER', 'page bei PNG -> ORA-20707 (ORDX-0604)', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'page bei PNG -> ORA-20707 (ORDX-0604)',
            SQLCODE = -20707 AND INSTR(SQLERRM, 'ORDX-0604') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);
  frei(l_b);

  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_b, TRUE);
    ordx.ordx_image.process_copy(l_b, 'flip', l_d);
    melde('FEHLER', 'leerer BLOB -> ORA-20701', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'leerer BLOB -> ORA-20701', SQLCODE = -20701, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_b);
  frei(l_d);

  BEGIN
    ordx.ordx_image.process_copy(BFILENAME(c_dir, 'bilder/gibt_es_nicht.png'), 'flip', l_d);
    melde('FEHLER', 'fehlende Datei -> ORA-20705', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'fehlende Datei -> ORA-20705', SQLCODE = -20705, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  BEGIN
    ordx.ordx_image.process_copy(BFILENAME(c_dir, 'manifest.json'), 'flip', l_d);
    melde('FEHLER', 'kein Bild (manifest.json) -> ORA-20703', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', 'kein Bild (manifest.json) -> ORA-20703', SQLCODE = -20703, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  -- ======================================================= WASSERZEICHEN
  BEGIN
    l_bild := ordx.ordx_image.init('FILE', c_dir, c_b04);
    l_dest := NULL;
    l_log := 'x';
    ordx.ordx_image.apply_watermark(l_bild, 'ORDX 5b', l_dest, l_log,
                                    ORDSYS.ORD_STR_LIST('font_size=40', 'position=topleft', 'text_color=red'));
    melde('WASSERZ.', 'ORDImage + Text -> neues Bild (NULL)',
          ja(l_dest.fileFormat = 'PNGF' AND l_dest.width = 1024 AND l_dest.height = 768
             AND l_dest.source.local = 1 AND l_log IS NULL
             AND l_dest.contentLength = DBMS_LOB.GETLENGTH(l_dest.source.localData)),
          l_dest.fileFormat || ' ' || l_dest.width || 'x' || l_dest.height || ' ' || l_dest.contentFormat ||
          ', ' || l_dest.contentLength || ' Byte, logging=' || NVL(l_log, 'NULL'));
    -- dasselbe statisch aus dem BFILE: dieselben Bytes
    l_d := NULL;
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, c_b04), 'ORDX 5b', l_d, l_log,
                                    ORDSYS.ORD_STR_LIST('font_size=40', 'position=topleft', 'text_color=red'));
    melde('WASSERZ.', 'statisch BFILE + Text: dieselben Bytes wie die Methode',
          DBMS_LOB.COMPARE(l_d, l_dest.source.localData) = 0,
          DBMS_LOB.GETLENGTH(l_d) || ' und ' || DBMS_LOB.GETLENGTH(l_dest.source.localData) || ' Byte');
    frei(l_d);
    frei(l_dest.source.localData);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_d);
      melde('WASSERZ.', 'ORDImage + Text -> neues Bild (NULL)', FALSE, SQLERRM);
  END;

  BEGIN
    l_wz := ordx.ordx_image.init('FILE', c_dir, c_p06);
    l_dest := ordx.ordx_image.init;
    ordx.ordx_image.apply_watermark(l_bild, l_wz, l_dest, l_log,
                                    ORDSYS.ORD_STR_LIST('position=bottomright', 'transparency=0.8'));
    melde('WASSERZ.', 'ORDImage + Bild (Datei) -> init()',
          ja(l_dest.fileFormat = 'PNGF' AND l_dest.width = 1024 AND l_log IS NULL
             AND DBMS_LOB.ISTEMPORARY(l_dest.source.localData) = 1),
          l_dest.fileFormat || ' ' || l_dest.width || 'x' || l_dest.height || ', logging=' || NVL(l_log, 'NULL'));
    frei(l_dest.source.localData);
  EXCEPTION
    WHEN OTHERS THEN
      melde('WASSERZ.', 'ORDImage + Bild (Datei) -> init()', FALSE, SQLERRM);
  END;

  BEGIN
    l_b := blob_aus_datei(c_b04);
    DBMS_LOB.CREATETEMPORARY(l_d, TRUE);
    DBMS_LOB.WRITEAPPEND(l_d, 4, UTL_RAW.CAST_TO_RAW('alt!'));
    ordx.ordx_image.apply_watermark(l_b, 'Ein langer Wasserzeichentext, der nicht in den Rahmen passt', l_d, l_log,
                                    ORDSYS.ORD_STR_LIST('width=200', 'height=50', 'font_size=30'));
    l_text := eigenschaften(l_d);
    melde('WASSERZ.', 'statisch BLOB + Text: Kuerzung im logging',
          gleich(l_text, 'PNGF 1024x768 24BITRGB DEFLATE') AND gleich(l_log, 'WARNING: text is too long and truncated.'),
          l_text || ', logging=' || NVL(l_log, 'NULL'));
    frei(l_d);
    l_w := blob_aus_datei(c_p06);
    ordx.ordx_image.apply_watermark(l_b, l_w, l_d, l_log);
    l_text := eigenschaften(l_d);
    melde('WASSERZ.', 'statisch BLOB + BLOB (Vorgaben)', gleich(l_text, 'PNGF 1024x768 24BITRGB DEFLATE')
          AND l_log IS NULL, l_text || ', logging=' || NVL(l_log, 'NULL'));
    frei(l_d);
    frei(l_w);
    frei(l_b);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      frei(l_w);
      frei(l_d);
      melde('WASSERZ.', 'statisch BLOB + Text / BLOB + BLOB', FALSE, SQLERRM);
  END;

  BEGIN
    l_d := NULL;
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, c_b01), 'Westerhever', l_d, l_log);
    l_text := eigenschaften(l_d);
    melde('WASSERZ.', 'statisch BFILE + Text, JPEG bleibt JPEG', gleich(l_text, 'JFIF 1280x720 24BITRGB JPEG')
          AND l_log IS NULL, l_text || ', logging=' || NVL(l_log, 'NULL'));
    frei(l_d);
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, c_b04), BFILENAME(c_dir, c_p06), l_d, l_log,
                                    ORDSYS.ORD_STR_LIST('position_x=1000', 'position_y=700'));
    l_text := eigenschaften(l_d);
    melde('WASSERZ.', 'statisch BFILE + BFILE: abgeschnitten im logging',
          gleich(l_text, 'PNGF 1024x768 24BITRGB DEFLATE') AND gleich(l_log, 'WARNING: watermark image is clipped.'),
          l_text || ', logging=' || NVL(l_log, 'NULL'));
    frei(l_d);
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, c_b04), 'x', l_d, l_log, ORDSYS.ORD_STR_LIST('foo=1'));
    melde('WASSERZ.', 'unbekannte Eigenschaft: keine Ausnahme, logging',
          ja(l_log LIKE 'WARNING: unknown watermark property foo ignored.%'), NVL(l_log, 'NULL'));
    frei(l_d);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_d);
      melde('WASSERZ.', 'statisch BFILE + Text / BFILE + BFILE', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := NULL;
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, c_b04), l_text, l_d, l_log);
    melde('WASSERZ.', 'leerer Text -> ORA-20707 (ORDX-0609)', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('WASSERZ.', 'leerer Text -> ORA-20707 (ORDX-0609)',
            SQLCODE = -20707 AND INSTR(SQLERRM, 'ORDX-0609') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);
  BEGIN
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, c_b04), BFILENAME(c_dir, 'manifest.json'), l_d, l_log);
    melde('WASSERZ.', 'Wasserzeichen kein Bild -> ORA-20703', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('WASSERZ.', 'Wasserzeichen kein Bild -> ORA-20703',
            SQLCODE = -20703 AND INSTR(SQLERRM, 'Wasserzeichenbild') > 0, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);
  BEGIN
    ordx.ordx_image.apply_watermark(BFILENAME(c_dir, 'bilder/gibt_es_nicht.png'), 'x', l_d, l_log);
    melde('WASSERZ.', 'fehlende Datei -> ORA-20705', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('WASSERZ.', 'fehlende Datei -> ORA-20705', SQLCODE = -20705, SUBSTR(SQLERRM, 1, 150));
  END;
  frei(l_d);

  -- =========================================================== THUMBNAIL
  BEGIN
    l_b := blob_aus_datei(c_b04);
    ordx.ordx_image.thumbnail(l_b);
    l_text := eigenschaften(l_b);
    melde('THUMBNAIL', 'thumbnail: BLOB an Ort und Stelle', gleich(l_text, 'PNGF 80x60 24BITRGB DEFLATE'), l_text);
    frei(l_b);
    l_d := NULL;
    ordx.ordx_image.thumbnail(BFILENAME(c_dir, c_b04), l_d);
    l_text := eigenschaften(l_d);
    melde('THUMBNAIL', 'thumbnail: BFILE -> Ziel (NULL)', gleich(l_text, 'PNGF 80x60 24BITRGB DEFLATE'), l_text);
    l_d2 := NULL;
    ordx.ordx_image.process_copy(BFILENAME(c_dir, c_b04), 'maxScale=80 80 nometadata', l_d2);
    melde('THUMBNAIL', 'thumbnail = processCopy maxScale=80 80 nometadata', DBMS_LOB.COMPARE(l_d, l_d2) = 0,
          DBMS_LOB.GETLENGTH(l_d) || ' und ' || DBMS_LOB.GETLENGTH(l_d2) || ' Byte');
    frei(l_d2);
    l_b := blob_aus_datei(c_b01);
    ordx.ordx_image.thumbnail(l_b, l_d);
    l_text := eigenschaften(l_d);
    melde('THUMBNAIL', 'thumbnail: BLOB -> Ziel (vorhanden), JPEG', gleich(l_text, 'JFIF 80x45 24BITRGB JPEG'), l_text);
    frei(l_b);
    frei(l_d);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      frei(l_d);
      frei(l_d2);
      melde('THUMBNAIL', 'ORD_IMAGE.thumbnail', FALSE, SQLERRM);
  END;

  BEGIN
    l_b := blob_aus_datei(c_b04);
    l_d := ordx.ordx_si.si_get_thmbnl(l_b);
    l_text := eigenschaften(l_d);
    melde('THUMBNAIL', 'si_get_thmbnl(BLOB)', gleich(l_text, 'PNGF 80x60 24BITRGB DEFLATE'), l_text);
    frei(l_d);
    l_d := ordx.ordx_si.si_get_thmbnl(BFILENAME(c_dir, c_b04));
    l_text := eigenschaften(l_d);
    melde('THUMBNAIL', 'si_get_thmbnl(BFILE)', gleich(l_text, 'PNGF 80x60 24BITRGB DEFLATE'), l_text);
    frei(l_d);
    l_dest := ordx.ordx_si.si_get_thmbnl(ordx.ordx_image.init('FILE', c_dir, c_b04));
    melde('THUMBNAIL', 'si_get_thmbnl(ORDImage)', ja(l_dest.width = 80 AND l_dest.height = 60
          AND l_dest.fileFormat = 'PNGF' AND l_dest.source.local = 1
          AND l_dest.contentLength = DBMS_LOB.GETLENGTH(l_dest.source.localData)),
          l_dest.fileFormat || ' ' || l_dest.width || 'x' || l_dest.height || ', ' || l_dest.contentLength || ' Byte');
    frei(l_dest.source.localData);
    l_d := ordx.ordx_si.si_get_sized_thmbnl(l_b, 40, 100);
    l_text := eigenschaften(l_d);
    melde('THUMBNAIL', 'si_get_sized_thmbnl(BLOB, 40, 100): Hoehe zuerst',
          gleich(l_text, 'PNGF 100x40 24BITRGB DEFLATE'), l_text);
    frei(l_d);
    l_d := ordx.ordx_si.si_get_sized_thmbnl(BFILENAME(c_dir, c_b04), 50, 50);
    l_text := eigenschaften(l_d);
    melde('THUMBNAIL', 'si_get_sized_thmbnl(BFILE, 50, 50)', gleich(l_text, 'PNGF 50x50 24BITRGB DEFLATE'), l_text);
    frei(l_d);
    l_dest := ordx.ordx_si.si_get_sized_thmbnl(ordx.ordx_image.init('FILE', c_dir, c_b04), 30, 120);
    melde('THUMBNAIL', 'si_get_sized_thmbnl(ORDImage, 30, 120)', ja(l_dest.width = 120 AND l_dest.height = 30),
          l_dest.width || 'x' || l_dest.height);
    frei(l_dest.source.localData);
    SELECT DBMS_LOB.GETLENGTH(ordx.ordx_si.si_get_thmbnl(BFILENAME(c_dir, c_b04))) INTO l_n FROM dual;
    melde('THUMBNAIL', 'si_get_thmbnl in SQL (SELECT ... FROM dual)', l_n > 0, l_n || ' Byte');
    frei(l_b);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_b);
      frei(l_d);
      melde('THUMBNAIL', 'ORDX_SI', FALSE, SQLERRM);
  END;

  BEGIN
    l_d := ordx.ordx_si.si_get_sized_thmbnl(BFILENAME(c_dir, c_b04), 0, 10);
    frei(l_d);
    melde('THUMBNAIL', 'si_get_sized_thmbnl mit Hoehe 0 -> ORA-20707', FALSE, 'keine Ausnahme');
  EXCEPTION
    WHEN OTHERS THEN
      melde('THUMBNAIL', 'si_get_sized_thmbnl mit Hoehe 0 -> ORA-20707', SQLCODE = -20707, SUBSTR(SQLERRM, 1, 150));
  END;

  -- ============================================================= KATALOG
  DECLARE
    l_alle    NUMBER;
    l_ordx    NUMBER;
    l_ziel    NUMBER;
    l_quelle  NUMBER;
    l_fremd   VARCHAR2(400);
    l_fehlt   NUMBER;
  BEGIN
    SELECT COUNT(*),
           COUNT(CASE WHEN q.format IS NOT NULL AND z.format IS NOT NULL THEN 1 END),
           COUNT(CASE WHEN q.format IS NOT NULL AND z.format IS NULL THEN 1 END),
           COUNT(CASE WHEN q.format IS NULL THEN 1 END)
      INTO l_alle, l_ordx, l_ziel, l_quelle
      FROM ordsys.si_image_format_conversions c
      LEFT JOIN (SELECT DISTINCT format FROM ordx.ordx_formate WHERE art = 'BILD') q
        ON q.format = c.si_source_format
      LEFT JOIN (SELECT DISTINCT format FROM ordx.ordx_formate WHERE art = 'BILD') z
        ON z.format = c.si_target_format;
    SELECT LISTAGG(DISTINCT c.si_target_format, ', ') WITHIN GROUP (ORDER BY c.si_target_format)
      INTO l_fremd
      FROM ordsys.si_image_format_conversions c
     WHERE NOT EXISTS (SELECT 1 FROM ordx.ordx_formate f WHERE f.format = c.si_target_format AND f.art = 'BILD');
    melde('KATALOG', 'SI_IMAGE_FORMAT_CONVERSIONS gegen ORDX',
          ja(l_alle = 240 AND l_ordx = 132 AND l_ziel = 36 AND l_quelle = 72
             AND l_fremd = 'CALS, PICT, RPIX'),
          l_alle || ' Paare: ' || l_ordx || ' kann ORDX, ' || l_ziel || ' mit Ziel, das ORDX nicht schreibt ('
          || l_fremd || '), ' || l_quelle || ' mit Quelle, die ORDX nicht liest');
    SELECT COUNT(*) INTO l_fehlt
      FROM (SELECT DISTINCT format FROM ordx.ordx_formate WHERE art = 'BILD') a
     CROSS JOIN (SELECT DISTINCT format FROM ordx.ordx_formate WHERE art = 'BILD') b
     WHERE a.format <> b.format
       AND NOT EXISTS (SELECT 1 FROM ordsys.si_image_format_conversions c
                        WHERE c.si_source_format = a.format AND c.si_target_format = b.format);
    melde('KATALOG', 'jedes ORDX-Paar kennt auch Oracle', l_fehlt = 0, l_fehlt || ' Paare fehlen bei Oracle');
    SELECT COUNT(*),
           COUNT(CASE WHEN EXISTS (SELECT 1 FROM ordx.ordx_formate f WHERE f.format = t.si_format AND f.art = 'BILD')
                      THEN 1 END),
           LISTAGG(CASE WHEN NOT EXISTS (SELECT 1 FROM ordx.ordx_formate f
                                          WHERE f.format = t.si_format AND f.art = 'BILD')
                        THEN t.si_format END, ', ') WITHIN GROUP (ORDER BY t.si_format)
      INTO l_alle, l_ordx, l_fremd
      FROM ordsys.si_thumbnail_formats t;
    melde('KATALOG', 'SI_THUMBNAIL_FORMATS gegen ORDX',
          ja(l_alle = 15 AND l_ordx = 12 AND l_fremd = 'CALS, PICT, RPIX'),
          l_alle || ' Formate: ' || l_ordx || ' macht ORDX zu Thumbnails, ohne Ersatz: ' || l_fremd);
  EXCEPTION
    WHEN OTHERS THEN
      melde('KATALOG', 'SI_IMAGE_FORMAT_CONVERSIONS gegen ORDX', FALSE, SQLERRM);
  END;

  -- ============================================================== UMFANG
  DECLARE
    l_da    VARCHAR2(400);
    l_fehlt VARCHAR2(400);
  BEGIN
    FOR m IN (SELECT column_value AS name
                FROM TABLE(SYS.ODCIVARCHAR2LIST('PROCESS', 'PROCESSCOPY', 'APPLYWATERMARK', 'CONVERT', 'CROP',
                                                'FLIP', 'GRAYSCALE', 'MIRROR', 'PAGE', 'ROTATE', 'SCALE',
                                                'THUMBNAIL'))) LOOP
      SELECT COUNT(*) INTO l_n
        FROM all_procedures
       WHERE owner = 'ORDX' AND object_name = 'ORDX_IMAGE' AND REPLACE(procedure_name, '_') = m.name;
      IF l_n > 0 THEN
        l_da := l_da || m.name || ' ';
      ELSE
        l_fehlt := l_fehlt || m.name || ' ';
      END IF;
    END LOOP;
    melde('UMFANG', 'process, applyWatermark, ORD_IMAGE in ORDX_IMAGE', l_fehlt IS NULL,
          CASE WHEN l_fehlt IS NOT NULL THEN 'fehlen: ' || l_fehlt || '; ' END || 'da: ' || l_da);
    SELECT COUNT(DISTINCT procedure_name) INTO l_n
      FROM all_procedures
     WHERE owner = 'ORDX' AND object_name = 'ORDX_SI'
       AND procedure_name IN ('SI_GET_THMBNL', 'SI_GET_SIZED_THMBNL');
    melde('UMFANG', 'SI_GetThmbnl und SI_GetSizedThmbnl in ORDX_SI', l_n = 2, l_n || ' von 2');
  EXCEPTION
    WHEN OTHERS THEN
      melde('UMFANG', 'process und ORD_IMAGE-Prozeduren in ORDX_IMAGE', FALSE, SQLERRM);
  END;

  -- ================================================================ ENDE
  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 98 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_proben IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_proben) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_proben);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
