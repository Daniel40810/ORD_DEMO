-- ===========================================================================
-- ORD_DEMO - Stufe 3a / 31: OJVM-Rauchtest, Teil 2 (als ORD_DEMO)
--
-- Ruft die Java-Testklassen aus Teil 1 mit den Rechten von ORD_DEMO auf:
--   MANIFEST  manifest.json ueber das Directory lesen (Sollwerte, JSON_TABLE)
--   PFADE     Zugriff auf Unterordner: bilder/x, bilder\x oder Hilfs-Directory
--   UMGEBUNG  Java-Version, headless, ImageIO, Java Sound, Speicher
--   LOB       BFILE als Strom und in Bloecken, BLOB (Aufruferrechte, Loesung S)
--   BILD      ImageIO lesen (mit/ohne Plattencache), verkleinern und schreiben
--   TON       Java Sound: WAV, AU, AIFF
--   JAVA      Java-8-Mittel; K2/K4 ohne Synonym als Gegenprobe, K3/K6/K7 mit
--   TEXT      JSON-Rundreise mit Sonderzeichen, Laengengrenze von VARCHAR2
--   DEFINER   zuletzt: ORDX oeffnet selbst / Loesung D (Aufrufer oeffnet)
--
-- Status: OK / FEHLER fuer Pflichtpunkte, INFO fuer Beobachtungen, die nur
-- den weiteren Weg bestimmen (Kompilierreihenfolge, Plattencache, DEFINER).
-- Nur lesend, aendert nichts in der Datenbank.
--
-- Aufruf aus dem Repo-Verzeichnis (nach Teil 1 als SYS):
--   sqlplus ord_demo@pdborcl
--   @install/00_pruefung/31_ojvm_rauchtest_benutzer.sql
-- Protokoll: doc/pruefung/stufe3a_rauchtest_benutzer.txt
-- ===========================================================================
SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 250
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
COLUMN bereich FORMAT A9
COLUMN test FORMAT A46
COLUMN status FORMAT A6
COLUMN meldung FORMAT A160
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe3a_rauchtest_benutzer.txt

PROMPT
PROMPT === 31 OJVM-Rauchtest, Teil 2 (als ORD_DEMO) ===
SELECT USER AS benutzer, TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt FROM dual;

DECLARE
  c_sep      CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir      CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';

  TYPE t_medium IS RECORD (
    datei  VARCHAR2(400),
    bytes  NUMBER,
    sha256 VARCHAR2(64),
    breite NUMBER,
    hoehe  NUMBER
  );

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;

  l_manifest CLOB;
  l_modus    VARCHAR2(20);
  l_text     VARCHAR2(32767);
  l_m        t_medium;
  l_blob     BLOB;
  l_bf       BFILE;
  l_json     JSON_OBJECT_T;
  l_n        NUMBER;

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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 47) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 180));
  END melde;

  -- langen Text in Stuecken ausgeben (an "; " umbrechen)
  PROCEDURE ausgeben(p_titel VARCHAR2, p_text VARCHAR2) IS
    l_rest VARCHAR2(32767) := p_text;
    l_pos  PLS_INTEGER;
  BEGIN
    DBMS_OUTPUT.PUT_LINE(p_titel);
    WHILE l_rest IS NOT NULL LOOP
      l_pos := INSTR(l_rest, '; ');
      IF l_pos = 0 THEN
        DBMS_OUTPUT.PUT_LINE('  ' || SUBSTR(l_rest, 1, 240));
        l_rest := SUBSTR(l_rest, 241);
      ELSE
        DBMS_OUTPUT.PUT_LINE('  ' || SUBSTR(l_rest, 1, LEAST(l_pos - 1, 240)));
        l_rest := SUBSTR(l_rest, l_pos + 2);
      END IF;
    END LOOP;
  END ausgeben;

  FUNCTION medium(p_id VARCHAR2) RETURN t_medium IS
    l t_medium;
  BEGIN
    SELECT datei, bytes, sha256, breite, hoehe
      INTO l.datei, l.bytes, l.sha256, l.breite, l.hoehe
      FROM JSON_TABLE(l_manifest, '$.medien[*]'
             COLUMNS (id     VARCHAR2(10)  PATH '$.id',
                      datei  VARCHAR2(400) PATH '$.datei',
                      bytes  NUMBER        PATH '$.soll.bytes',
                      sha256 VARCHAR2(64)  PATH '$.soll.sha256',
                      breite NUMBER        PATH '$.soll.breite',
                      hoehe  NUMBER        PATH '$.soll.hoehe'))
     WHERE id = p_id;
    RETURN l;
  END medium;

  -- Datei eines Mediums nach dem Zugriffsweg, der unter PFADE funktioniert hat
  FUNCTION datei(p_pfad VARCHAR2) RETURN BFILE IS
    l_ordner VARCHAR2(100) := SUBSTR(p_pfad, 1, INSTR(p_pfad, '/') - 1);
    l_name   VARCHAR2(400) := SUBSTR(p_pfad, INSTR(p_pfad, '/') + 1);
  BEGIN
    IF l_modus = 'SLASH' THEN
      RETURN BFILENAME(c_dir, p_pfad);
    ELSIF l_modus = 'BACKSLASH' THEN
      RETURN BFILENAME(c_dir, REPLACE(p_pfad, '/', '\'));
    ELSE
      RETURN BFILENAME('ORD_DEMO_RT_' || UPPER(l_ordner), l_name);
    END IF;
  END datei;

  FUNCTION existiert(p_datei BFILE) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE DBMS_LOB.FILEEXISTS(p_datei) WHEN 1 THEN 'ja' ELSE 'nein' END;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN SUBSTR(SQLERRM, 1, 200);
  END existiert;

  FUNCTION sha_passt(p_text VARCHAR2, p_sha VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN INSTR(p_text, 'sha256=' || p_sha) > 0;
  END sha_passt;

  FUNCTION mass_passt(p_text VARCHAR2, p_m t_medium) RETURN BOOLEAN IS
  BEGIN
    RETURN p_text LIKE p_m.breite || 'x' || p_m.hoehe || ';%';
  END mass_passt;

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

  -- Bildtest mit Mass-Pruefung gegen das Manifest
  PROCEDURE bild(p_id VARCHAR2, p_test VARCHAR2, p_cache NUMBER) IS
  BEGIN
    l_m := medium(p_id);
    l_text := ordx.ordx_rauchtest.bild_lesen(datei(l_m.datei), p_cache);
    melde('BILD', p_test, mass_passt(l_text, l_m),
          l_text || ' (Soll ' || l_m.breite || 'x' || l_m.hoehe || ')');
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', p_test, FALSE, SQLERRM);
  END bild;

  PROCEDURE ton(p_id VARCHAR2, p_test VARCHAR2, p_pflicht BOOLEAN) IS
  BEGIN
    l_m := medium(p_id);
    l_text := ordx.ordx_rauchtest.ton_lesen(datei(l_m.datei));
    melde('TON', p_test, CASE WHEN p_pflicht THEN TRUE END, l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('TON', p_test, CASE WHEN p_pflicht THEN FALSE END, SQLERRM);
  END ton;

BEGIN
  -- ------------------------------------------------------------ MANIFEST
  BEGIN
    manifest_laden;
    SELECT COUNT(*) INTO l_n
      FROM JSON_TABLE(l_manifest, '$.medien[*]' COLUMNS (id VARCHAR2(10) PATH '$.id'));
    melde('MANIFEST', 'manifest.json lesen, Medien zaehlen', l_n = 87,
          l_n || ' Medien, ' || DBMS_LOB.GETLENGTH(l_manifest) || ' Zeichen');
  EXCEPTION
    WHEN OTHERS THEN
      melde('MANIFEST', 'manifest.json lesen, Medien zaehlen', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT JSON_VALUE(l_manifest, '$.archiv') INTO l_text FROM dual;
    melde('MANIFEST', 'Umlaute aus UTF-8 korrekt', l_text = UNISTR('K\00fcstenarchiv ORD_DEMO'),
          l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('MANIFEST', 'Umlaute aus UTF-8 korrekt', FALSE, SQLERRM);
  END;

  -- --------------------------------------------------------------- PFADE
  BEGIN
    l_m := medium('B01');
    l_text := existiert(BFILENAME(c_dir, l_m.datei));
    melde('PFADE', 'Unterordner mit /  (bilder/b01...)', NULL, 'vorhanden: ' || l_text);
    IF l_text = 'ja' THEN
      l_modus := 'SLASH';
    END IF;

    l_text := existiert(BFILENAME(c_dir, REPLACE(l_m.datei, '/', '\')));
    melde('PFADE', 'Unterordner mit \  (bilder\b01...)', NULL, 'vorhanden: ' || l_text);
    IF l_text = 'ja' AND l_modus IS NULL THEN
      l_modus := 'BACKSLASH';
    END IF;

    l_text := existiert(BFILENAME('ORD_DEMO_RT_BILDER', SUBSTR(l_m.datei, 8)));
    melde('PFADE', 'Hilfs-Directory ORD_DEMO_RT_BILDER', NULL, 'vorhanden: ' || l_text);
    IF l_text = 'ja' AND l_modus IS NULL THEN
      l_modus := 'HILFSDIR';
    END IF;

    melde('PFADE', 'Zugriffsweg fuer die weiteren Tests', l_modus IS NOT NULL,
          NVL(l_modus, 'keiner - Medien nicht erreichbar'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('PFADE', 'Zugriff auf Unterordner', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------ UMGEBUNG
  BEGIN
    l_text := ordx.ordx_rauchtest.umgebung;
    melde('UMGEBUNG', 'Java-Umgebung (headless, ImageIO, Sound)',
          INSTR(l_text, 'java.awt.headless=true') > 0 AND INSTR(l_text, 'imageio_leser=') > 0
          AND INSTR(l_text, 'imageio=FEHLER') = 0 AND INSTR(l_text, 'audio=FEHLER') = 0,
          SUBSTR(l_text, 1, 200));
    ausgeben('  Umgebung vollstaendig:', l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('UMGEBUNG', 'Java-Umgebung (headless, ImageIO, Sound)', FALSE, SQLERRM);
  END;

  -- ----------------------------------------------------------------- LOB
  BEGIN
    l_m := medium('A01');
    l_text := ordx.ordx_rauchtest.bfile_lesen(datei(l_m.datei));
    melde('LOB', 'BFILE als Strom (A01, 3,5 MB)', sha_passt(l_text, l_m.sha256), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('LOB', 'BFILE als Strom (A01, 3,5 MB)', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.bfile_bloecke(datei(l_m.datei), 65536);
    melde('LOB', 'BFILE in 64-KB-Bloecken (getBytes)', sha_passt(l_text, l_m.sha256), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('LOB', 'BFILE in 64-KB-Bloecken (getBytes)', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.bfile_bloecke(datei(l_m.datei), 8192);
    melde('LOB', 'BFILE in 8-KB-Bloecken (getBytes)', sha_passt(l_text, l_m.sha256), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('LOB', 'BFILE in 8-KB-Bloecken (getBytes)', FALSE, SQLERRM);
  END;

  DECLARE
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
  BEGIN
    l_bf := datei(l_m.datei);
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    DBMS_LOB.FILECLOSE(l_bf);
    l_text := ordx.ordx_rauchtest.blob_lesen(l_blob);
    melde('LOB', 'BLOB als Strom (A01 als temporaerer BLOB)', sha_passt(l_text, l_m.sha256), l_text);
    DBMS_LOB.FREETEMPORARY(l_blob);
  EXCEPTION
    WHEN OTHERS THEN
      melde('LOB', 'BLOB als Strom (A01 als temporaerer BLOB)', FALSE, SQLERRM);
  END;


  -- ---------------------------------------------------------------- BILD
  bild('B01', 'ImageIO JPEG (B01), ohne Cache, 1. Aufruf', 0);
  bild('B01', 'ImageIO JPEG (B01), ohne Cache, 2. Aufruf', 0);
  bild('B04', 'ImageIO PNG (B04)', 0);
  bild('B08', 'ImageIO GIF animiert (B08)', 0);
  bild('B20', 'ImageIO BMP (B20)', 0);

  BEGIN
    l_m := medium('B01');
    l_text := ordx.ordx_rauchtest.bild_lesen(datei(l_m.datei), 1);
    melde('BILD', 'ImageIO mit Plattencache (B01)', NULL, 'geht: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', 'ImageIO mit Plattencache (B01)', NULL, 'geht nicht: ' || SQLERRM);
  END;

  BEGIN
    l_m := medium('B01');
    l_text := ordx.ordx_rauchtest.bild_schreiben(datei(l_m.datei), 160);
    melde('BILD', 'Verkleinern (Graphics2D), JPEG + PNG schreiben',
          l_text LIKE '160x90; jpeg=% Byte; png=% Byte;%', l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', 'Verkleinern (Graphics2D), JPEG + PNG schreiben', FALSE, SQLERRM);
  END;

  BEGIN
    l_m := medium('F02');
    l_text := ordx.ordx_rauchtest.bild_lesen(datei(l_m.datei), 0);
    melde('BILD', 'Abgeschnittenes JPEG (F02) mit ImageIO', NULL, 'liest ohne Meldung: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('BILD', 'Abgeschnittenes JPEG (F02) mit ImageIO', NULL, 'meldet: ' || SQLERRM);
  END;

  -- ----------------------------------------------------------------- TON
  ton('A01', 'Java Sound WAV (A01)', TRUE);
  ton('A04', 'Java Sound AU mu-law (A04)', TRUE);
  ton('A02', 'Java Sound AIFF (A02)', TRUE);
  ton('F07', 'Java Sound AIFF ungerader Block (F07)', FALSE);

  -- ---------------------------------------------------------------- JAVA
  BEGIN
    l_text := ordx.ordx_rauchtest.java8;
    melde('JAVA', 'K1 Java 8 (Lambda, Stream, Default ...)',
          INSTR(l_text, 'switch=ok') > 0 AND INSTR(l_text, 'merge=2') > 0 AND
          INSTR(l_text, 'twr=42') > 0 AND INSTR(l_text, 'default=Moin Seehund') > 0, l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('JAVA', 'K1 Java 8 (Lambda, Stream, Default ...)', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.nutzer;
    melde('JAVA', 'K2 Nutzer ohne Synonym (Gegenprobe)', NULL, 'geht: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('JAVA', 'K2 Nutzer ohne Synonym (Gegenprobe)', NULL, 'geht nicht: ' || SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.vorwaerts;
    melde('JAVA', 'K3 Vorwaerts mit Synonym, nutzt Spaeter ohne', TRUE, l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('JAVA', 'K3 Vorwaerts mit Synonym, nutzt Spaeter ohne', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.zyklus;
    melde('JAVA', 'K4 ZyklusA ohne Synonym (Gegenprobe)', NULL, 'geht: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('JAVA', 'K4 ZyklusA ohne Synonym (Gegenprobe)', NULL, 'geht nicht: ' || SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.grenze_feld;
    melde('JAVA', 'K6 Lambda/Methodenreferenz im Feld', TRUE, l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('JAVA', 'K6 Lambda/Methodenreferenz im Feld', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.grenze_statisch;
    melde('JAVA', 'K7 statische Interface-Methode', TRUE, l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('JAVA', 'K7 statische Interface-Methode', FALSE, SQLERRM);
  END;

  -- ---------------------------------------------------------------- TEXT
  BEGIN
    l_text := ordx.ordx_rauchtest.json_probe;
    l_json := JSON_OBJECT_T.parse(l_text);
    melde('TEXT', 'JSON-Rundreise mit Sonderzeichen',
          l_json.get_string('archiv') = UNISTR('K\00fcstenarchiv') AND
          l_json.get_string('zeichen') = UNISTR('\20ac \00df \201eAnf\00fchrung\201c') AND
          l_json.get_number('zahl') = 42 AND l_json.get_array('liste').get_size() = 3,
          l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('TEXT', 'JSON-Rundreise mit Sonderzeichen', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.text_probe(32767, 0);
    melde('TEXT', 'Rueckgabe 32767 Zeichen ASCII', LENGTH(l_text) = 32767,
          LENGTH(l_text) || ' Zeichen');
  EXCEPTION
    WHEN OTHERS THEN
      melde('TEXT', 'Rueckgabe 32767 Zeichen ASCII', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.text_probe(16000, 1);
    melde('TEXT', 'Rueckgabe 16000 Umlaute (32000 Byte)', LENGTHB(l_text) = 32000,
          LENGTH(l_text) || ' Zeichen, ' || LENGTHB(l_text) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('TEXT', 'Rueckgabe 16000 Umlaute (32000 Byte)', FALSE, SQLERRM);
  END;

  BEGIN
    l_text := ordx.ordx_rauchtest.text_probe(17000, 1);
    melde('TEXT', 'Rueckgabe 17000 Umlaute (34000 Byte)', NULL,
          'geht: ' || LENGTHB(l_text) || ' Byte');
  EXCEPTION
    WHEN OTHERS THEN
      melde('TEXT', 'Rueckgabe 17000 Umlaute (34000 Byte)', NULL, 'Grenze: ' || SQLERRM);
  END;

  -- ------------------------------------------------------------- DEFINER
  -- bewusst zuletzt: ein DEFINER-Aufruf laedt die Klasse in die Sitzung und
  -- wuerde die Proben mit Aufruferrechten oben verfaelschen
  BEGIN
    l_m := medium('A01');
    l_text := ordx.ordx_rauchtest_def.bfile_lesen(datei(l_m.datei));
    melde('DEFINER', 'Gegenprobe: ORDX oeffnet selbst (ohne READ)', NULL, 'liest: ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('DEFINER', 'Gegenprobe: ORDX oeffnet selbst (ohne READ)', NULL, 'verweigert: ' || SQLERRM);
  END;

  DECLARE
    l_offen BFILE;
  BEGIN
    l_m := medium('A01');
    l_offen := datei(l_m.datei);
    DBMS_LOB.FILEOPEN(l_offen, DBMS_LOB.FILE_READONLY);
    l_text := ordx.ordx_rauchtest_def.bfile_offen_lesen(l_offen);
    DBMS_LOB.FILECLOSE(l_offen);
    melde('DEFINER', 'Loesung D: Aufrufer oeffnet, ORDX liest', sha_passt(l_text, l_m.sha256), l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('DEFINER', 'Loesung D: Aufrufer oeffnet, ORDX liest', FALSE, SQLERRM);
      BEGIN
        DBMS_LOB.FILECLOSEALL;
      EXCEPTION
        WHEN OTHERS THEN
          NULL;
      END;
  END;

  -- ------------------------------------------------------------ ABSCHLUSS
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       CASE WHEN l_fehl = 0 THEN '   -> Rauchtest bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
END;
/

SPOOL OFF
