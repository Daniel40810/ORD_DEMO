-- ===========================================================================
-- ORD_DEMO - Stufe 9a / 41: Paket KA_MATRIX, die Kompatibilitaetsmatrix
--
-- Beantwortet je Methode von Oracle Multimedia drei Fragen, aus der Datenbank
-- selbst und nicht von Hand:
--   Was tut sie hier?      jede Fassung wird einmal gerufen: sie wirft, laeuft
--                          ohne Wirkung (NULL statt eines Ergebnisses) oder laeuft
--   Was ersetzt sie?       die Namen im zugehoerigen Paket von ORDX, nach
--                          derselben Regel wie in den Teilen 95 und 100: gleich
--                          ohne Unterstriche (setProperties = set_properties)
--   Ist der Ersatz geprueft? welche Testprozeduren KA_TEST_nn ihn rufen
--
--   EXEC ka_matrix.pruefen                 -- rechnet, schreibt KA_KOMPATIBILITAET
--   SELECT * FROM ka_matrixstand;          -- je Typ und Paket eine Zeile
--   SELECT * FROM ka_kompatibilitaet WHERE testteile IS NULL;
--   SELECT * FROM ka_ordx_abdeckung WHERE testteile IS NULL;
--   @install/matrix.sql                    -- schreibt doc/KOMPATIBILITAET_METHODEN.md
--
-- Gezaehlt werden die Methoden von ORDSource, ORDImage, ORDAudio, ORDVideo,
-- ORDDoc und der sieben Typen von SQL/MM Still Image, die Prozeduren der Pakete
-- ORD_IMAGE, ORD_AUDIO, ORD_VIDEO, ORD_DOC und die Funktionen SI_...; ohne
-- Konstruktoren und ohne DICOM.
--
-- Der Aufruf bekommt Werte: ein kleines Bild von B01 als Inhalt, Objekte aus den
-- Fabrikfunktionen von ORDX, Zahlen, wo SQL/MM welche verlangt. Geschrieben wird
-- dabei nichts. "Geprueft" heisst: Der Name steht in einem Test. Bei mehreren
-- Fassungen sagt das nicht, dass jede davon gerufen wird.
--
-- Alles ist dynamisch, deshalb haengt das Paket selbst nicht an Oracle Multimedia:
-- Faellt es weg, ist die Matrix leer. AUTHID DEFINER; KA_KOMPATIBILITAET
-- schreibt es in eigener Transaktion.
-- ===========================================================================

PROMPT
PROMPT === 41 ORD_DEMO: Paket KA_MATRIX, Sichten KA_MATRIXSTAND, KA_ORDX_ABDECKUNG ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

-- je Typ, Paket und fuer die Funktionen eine Zeile
CREATE OR REPLACE VIEW ka_matrixstand AS
SELECT CASE k.quelle WHEN 'ORDSOURCE' THEN 1 WHEN 'ORDIMAGE' THEN 2 WHEN 'ORDAUDIO' THEN 3 WHEN 'ORDVIDEO' THEN 4
                     WHEN 'ORDDOC' THEN 5 WHEN 'ORD_IMAGE' THEN 6 WHEN 'ORD_AUDIO' THEN 7 WHEN 'ORD_VIDEO' THEN 8
                     WHEN 'ORD_DOC' THEN 9 WHEN 'SI_STILLIMAGE' THEN 10 WHEN 'SI_COLOR' THEN 11
                     WHEN 'SI_AVERAGECOLOR' THEN 12 WHEN 'SI_COLORHISTOGRAM' THEN 13
                     WHEN 'SI_POSITIONALCOLOR' THEN 14 WHEN 'SI_TEXTURE' THEN 15 WHEN 'SI_FEATURELIST' THEN 16
                     ELSE 17 END                         AS folge,
       k.quelle,
       k.art,
       k.paket,
       COUNT(*)                                          AS methoden,
       SUM(k.fassungen)                                  AS fassungen,
       SUM(k.wirft)                                      AS wirft,
       SUM(k.ohne_wirkung)                               AS ohne_wirkung,
       SUM(k.laeuft)                                     AS laeuft,
       SUM(k.nicht_gerufen)                              AS nicht_gerufen,
       COUNT(k.ersatz)                                   AS ersetzt,
       COUNT(k.testteile)                                AS geprueft,
       MAX(k.geprueft_am)                                AS geprueft_am
  FROM ka_kompatibilitaet k
 GROUP BY k.quelle, k.art, k.paket;

COMMENT ON TABLE ka_matrixstand IS
  'Kompatibilitaetsmatrix in Zahlen: je Typ und Paket von Oracle Multimedia eine Zeile (KA_MATRIX.pruefen), ab 9a';

CREATE OR REPLACE PACKAGE ka_matrix AUTHID DEFINER AS

  TYPE t_abdeckung IS RECORD (
    paket      VARCHAR2(30),
    name       VARCHAR2(128),
    fassungen  NUMBER,
    testteile  VARCHAR2(200));    -- '93, 107'; NULL: kein Test nennt ihn
  TYPE t_abdeckungen IS TABLE OF t_abdeckung;

  -- Stand des Pakets
  FUNCTION stand RETURN VARCHAR2;

  -- alle Methoden rufen, KA_KOMPATIBILITAET neu schreiben
  PROCEDURE pruefen;

  -- jeder oeffentliche Name von ORDX mit den Testteilen, die ihn nennen
  FUNCTION abdeckung RETURN t_abdeckungen PIPELINED;

  -- die gespeicherte Matrix als Markdown, je Eintrag eine Zeile
  FUNCTION markdown RETURN SYS.ODCIVARCHAR2LIST;

END ka_matrix;
/

CREATE OR REPLACE PACKAGE BODY ka_matrix AS

  c_bild CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';

  -- Quelle | Art | Paket in ORDX, in der Reihenfolge der Tabelle
  c_quellen CONSTANT SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST(
    'ORDSOURCE|TYP|ORDX_SOURCE', 'ORDIMAGE|TYP|ORDX_IMAGE', 'ORDAUDIO|TYP|ORDX_AUDIO', 'ORDVIDEO|TYP|ORDX_VIDEO',
    'ORDDOC|TYP|ORDX_DOC', 'ORD_IMAGE|PAKET|ORDX_IMAGE', 'ORD_AUDIO|PAKET|ORDX_AUDIO', 'ORD_VIDEO|PAKET|ORDX_VIDEO',
    'ORD_DOC|PAKET|ORDX_DOC', 'SI_STILLIMAGE|TYP|ORDX_SI', 'SI_COLOR|TYP|ORDX_SI', 'SI_AVERAGECOLOR|TYP|ORDX_SI',
    'SI_COLORHISTOGRAM|TYP|ORDX_SI', 'SI_POSITIONALCOLOR|TYP|ORDX_SI', 'SI_TEXTURE|TYP|ORDX_SI',
    'SI_FEATURELIST|TYP|ORDX_SI', 'SQLMM|FUNKTION|ORDX_SI');

  -- Argumente aller Fassungen; Funktionen ohne Paket stehen unter SQLMM
  CURSOR c_argumente IS
    SELECT NVL(a.package_name, 'SQLMM') AS quelle, a.object_name AS methode, NVL(a.subprogram_id, 0) AS unter_nr,
           NVL(a.overload, '0') AS fassung, a.sequence AS folge, a.position AS stelle, a.argument_name AS name,
           UPPER(a.data_type) AS datentyp, a.in_out AS modus, a.type_owner AS typ_eigner, a.type_name AS typ
      FROM all_arguments a
     WHERE a.owner = 'ORDSYS'
       AND a.data_level = 0
       AND (a.package_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC', 'ORD_IMAGE', 'ORD_AUDIO',
                               'ORD_VIDEO', 'ORD_DOC', 'SI_STILLIMAGE', 'SI_COLOR', 'SI_AVERAGECOLOR',
                               'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR', 'SI_TEXTURE', 'SI_FEATURELIST')
            OR (a.package_name IS NULL AND (a.object_name LIKE 'SI\_%' ESCAPE '\'
                                            OR a.object_name LIKE 'ORA\_SI\_%' ESCAPE '\')))
     ORDER BY 1, 2, 3, 4, a.sequence;
  TYPE t_argumente IS TABLE OF c_argumente%ROWTYPE INDEX BY PLS_INTEGER;

  TYPE t_zahlen IS RECORD (
    gerufen PLS_INTEGER := 0,
    wirft   PLS_INTEGER := 0,
    leer    PLS_INTEGER := 0,
    laeuft  PLS_INTEGER := 0,
    nicht   PLS_INTEGER := 0,
    code    PLS_INTEGER,
    text    VARCHAR2(1000));
  TYPE t_ergebnisse IS TABLE OF t_zahlen INDEX BY VARCHAR2(260);      -- QUELLE.METHODE

  TYPE t_texte IS TABLE OF VARCHAR2(1000) INDEX BY VARCHAR2(260);
  TYPE t_zahl  IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(260);
  TYPE t_zeilen IS TABLE OF ka_kompatibilitaet%ROWTYPE INDEX BY PLS_INTEGER;

  g_argumente  t_argumente;
  g_ergebnisse t_ergebnisse;
  g_inhalt     BLOB;                -- kleines Bild fuer die Aufrufe
  g_text       CLOB;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '9a';
  END stand;

  -- Teil p_nr von "a|b|c"
  FUNCTION teil(p_text VARCHAR2, p_nr PLS_INTEGER) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_SUBSTR(p_text, '[^|]+', 1, p_nr);
  END teil;

  FUNCTION sqlmm(p_quelle VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN p_quelle = 'SQLMM' OR p_quelle LIKE 'SI\_%' ESCAPE '\';
  END sqlmm;

  -- ------------------------------------------------------------ die Aufrufe

  -- Typ der Variablen fuer ein Argument; NULL: unbekannt
  FUNCTION typ_von(a c_argumente%ROWTYPE) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN a.typ = 'XMLTYPE' OR a.datentyp LIKE '%XMLTYPE%' THEN 'SYS.XMLTYPE'
             WHEN a.typ = 'XMLSEQUENCETYPE'                        THEN 'SYS.XMLSEQUENCETYPE'
             WHEN a.typ IS NOT NULL                                THEN a.typ_eigner || '.' || a.typ
             WHEN a.datentyp IN ('VARCHAR2', 'CHAR', 'NVARCHAR2', 'NCHAR', 'LONG') THEN 'VARCHAR2(32767)'
             WHEN a.datentyp LIKE '%INTEGER%'
               OR a.datentyp IN ('NUMBER', 'FLOAT', 'REAL', 'DOUBLE PRECISION', 'BINARY_DOUBLE', 'BINARY_FLOAT')
                                                                   THEN 'NUMBER'
             WHEN a.datentyp = 'DATE'                              THEN 'DATE'
             WHEN a.datentyp LIKE 'TIMESTAMP%'                     THEN 'TIMESTAMP'
             WHEN a.datentyp IN ('RAW', 'LONG RAW')                THEN 'RAW(32767)'
             WHEN a.datentyp LIKE '%BOOLEAN'                       THEN 'BOOLEAN'
             WHEN a.datentyp = 'BLOB'                              THEN 'BLOB'
             WHEN a.datentyp IN ('CLOB', 'NCLOB')                  THEN 'CLOB'
             WHEN a.datentyp IN ('BFILE', 'BINARY FILE LOB')       THEN 'BFILE'
           END;
  END typ_von;

  -- womit ein Argument beginnt; NULL: ohne Wert
  FUNCTION wert_von(a c_argumente%ROWTYPE) RETURN VARCHAR2 IS
    c_farbe CONSTANT VARCHAR2(80)  := 'ordx.ordx_si.si_mk_rgb_clr(100, 132, 177)';
    c_still CONSTANT VARCHAR2(80)  := 'ordx.ordx_si.si_mk_still_image1(l_b)';
    l_name  VARCHAR2(128) := REPLACE(UPPER(a.name), '_');
  BEGIN
    IF a.modus = 'OUT' THEN
      RETURN NULL;
    ELSIF a.typ = 'XMLTYPE' OR a.datentyp LIKE '%XMLTYPE%' THEN
      RETURN 'SYS.XMLTYPE(''<a/>'')';
    ELSIF a.typ IS NOT NULL THEN
      RETURN CASE a.typ
               WHEN 'ORDSOURCE'            THEN 'ordx.ordx_source.aus_blob(l_b)'
               WHEN 'ORDIMAGE'             THEN 'ordx.ordx_image.aus_blob(l_b)'
               WHEN 'ORDAUDIO'             THEN 'ordx.ordx_audio.aus_blob(l_b)'
               WHEN 'ORDVIDEO'             THEN 'ordx.ordx_video.aus_blob(l_b)'
               WHEN 'ORDDOC'               THEN 'ordx.ordx_doc.aus_blob(l_b)'
               WHEN 'ORD_STR_LIST'         THEN 'ORDSYS.ORD_STR_LIST(''a=b'')'
               WHEN 'SI_STILLIMAGE'        THEN c_still
               WHEN 'SI_COLOR'             THEN c_farbe
               WHEN 'SI_AVERAGECOLOR'      THEN 'ordx.ordx_si.si_mk_avg_clr(' || c_farbe || ')'
               WHEN 'SI_COLORHISTOGRAM'    THEN 'ordx.ordx_si.si_mk_clr_hstgr(' || c_farbe || ', 30)'
               WHEN 'SI_POSITIONALCOLOR'   THEN 'ordx.ordx_si.si_find_pstnl_clr(' || c_still || ')'
               WHEN 'SI_TEXTURE'           THEN 'ordx.ordx_si.si_find_texture(' || c_still || ')'
               WHEN 'SI_FEATURELIST'       THEN 'ordx.ordx_si.si_mk_ftr_list(ordx.ordx_si.si_mk_avg_clr(' || c_farbe
                                                || '), 1, NULL, 0, NULL, 0, NULL, 0)'
               WHEN 'COLORSLIST'           THEN 'ORDSYS.colorsList(' || c_farbe || ')'
               WHEN 'COLORFREQUENCIESLIST' THEN 'ORDSYS.colorFrequenciesList(30)'
             END;
    ELSIF a.datentyp = 'BLOB' THEN
      RETURN 'l_b';
    ELSIF a.datentyp IN ('CLOB', 'NCLOB') THEN
      RETURN 'l_c';
    ELSIF a.datentyp IN ('BFILE', 'BINARY FILE LOB') THEN
      RETURN 'BFILENAME(''ORD_DEMO_MEDIEN'', ''' || c_bild || ''')';
    ELSIF NOT sqlmm(a.quelle) THEN
      RETURN NULL;                    -- die uebrigen brauchen keine Werte
    ELSIF typ_von(a) = 'NUMBER' THEN
      RETURN CASE WHEN l_name LIKE '%WGHT%' OR l_name LIKE '%WEIGHT%' THEN '1'
                  WHEN l_name LIKE '%FREQUENC%' THEN '30'
                  WHEN l_name LIKE '%RED%'      THEN '100'
                  WHEN l_name LIKE '%GREEN%'    THEN '132'
                  WHEN l_name LIKE '%BLUE%'     THEN '177'
                  ELSE '80' END;
    ELSIF typ_von(a) LIKE 'VARCHAR2%' THEN
      RETURN CASE WHEN l_name LIKE '%TARGETFORMAT%' THEN '''PNGF''' ELSE '''JFIF''' END;
    END IF;
    RETURN NULL;
  END wert_von;

  -- eine Fassung rufen: g_argumente p_von .. p_bis
  PROCEDURE rufen(p_von PLS_INTEGER, p_bis PLS_INTEGER) IS
    a         c_argumente%ROWTYPE;
    z         t_zahlen;
    l_schl    VARCHAR2(260) := g_argumente(p_von).quelle || '.' || g_argumente(p_von).methode;
    l_quelle  VARCHAR2(30)  := g_argumente(p_von).quelle;
    l_methode VARCHAR2(128) := g_argumente(p_von).methode;
    l_dekl    VARCHAR2(8000);
    l_werte   VARCHAR2(8000);
    l_liste   VARCHAR2(8000);
    l_typ     VARCHAR2(300);
    l_wert    VARCHAR2(400);
    l_selbst  BOOLEAN := FALSE;
    l_mit     BOOLEAN := FALSE;     -- hat ein Ergebnis
    l_offen   VARCHAR2(200);
    l_sql     VARCHAR2(32767);
    l_code    NUMBER;
    l_text    VARCHAR2(4000);
    l_leer    NUMBER;
  BEGIN
    IF g_ergebnisse.EXISTS(l_schl) THEN
      z := g_ergebnisse(l_schl);
    END IF;
    z.gerufen := z.gerufen + 1;
    FOR i IN p_von .. p_bis LOOP
      a := g_argumente(i);
      CONTINUE WHEN a.datentyp IS NULL;                 -- Prozedur ohne Argumente
      l_typ := typ_von(a);
      IF l_typ IS NULL THEN
        l_offen := 'Datentyp ' || a.datentyp;
        EXIT;
      END IF;
      IF a.name IS NULL AND a.stelle = 0 THEN
        l_mit  := TRUE;
        l_dekl := l_dekl || ' v_r ' || l_typ || ';';
      ELSIF a.name = 'SELF' THEN
        l_selbst := TRUE;
        l_dekl   := l_dekl || ' v_s ' || l_typ || ';';
        l_werte  := l_werte || ' v_s := ' || wert_von(a) || ';';
      ELSE
        l_dekl  := l_dekl || ' v' || i || ' ' || l_typ || ';';
        l_wert  := wert_von(a);
        IF l_wert IS NOT NULL THEN
          l_werte := l_werte || ' v' || i || ' := ' || l_wert || ';';
        END IF;
        l_liste := l_liste || CASE WHEN l_liste IS NOT NULL THEN ', ' END || '"' || a.name || '" => v' || i;
      END IF;
    END LOOP;

    IF l_offen IS NULL THEN
      l_sql := 'DECLARE l_b BLOB := :b; l_c CLOB := :c; l_code NUMBER := 0; l_text VARCHAR2(4000); l_leer NUMBER := 0;'
               || l_dekl || ' BEGIN' || l_werte || ' BEGIN ' || CASE WHEN l_mit THEN 'v_r := ' END
               || CASE WHEN l_selbst THEN 'v_s.' WHEN l_quelle = 'SQLMM' THEN 'ORDSYS.' ELSE 'ORDSYS.' || l_quelle || '.' END
               || l_methode || CASE WHEN l_liste IS NOT NULL THEN '(' || l_liste || ')' END
               || '; EXCEPTION WHEN OTHERS THEN l_code := SQLCODE; l_text := SUBSTR(SQLERRM, 1, 500); END;'
               || CASE WHEN l_mit THEN ' IF l_code = 0 AND v_r IS NULL THEN l_leer := 1; END IF;' END
               || ' :code := l_code; :text := l_text; :leer := l_leer; END;';
      BEGIN
        EXECUTE IMMEDIATE l_sql USING IN g_inhalt, IN g_text, OUT l_code, OUT l_text, OUT l_leer;
      EXCEPTION
        WHEN OTHERS THEN
          IF SQLCODE = -1013 THEN
            RAISE;
          END IF;
          l_offen := SUBSTR(SQLERRM, 1, 200);           -- schon die Vorbereitung ging nicht
      END;
    END IF;

    IF l_offen IS NOT NULL THEN
      z.nicht := z.nicht + 1;
      z.text  := NVL(z.text, SUBSTRB('nicht gerufen: ' || REPLACE(l_offen, CHR(10), ' '), 1, 1000));
    ELSIF l_code <> 0 THEN
      z.wirft := z.wirft + 1;
      IF z.code IS NULL THEN
        z.code := l_code;
        z.text := SUBSTRB(REPLACE(l_text, CHR(10), ' '), 1, 1000);
      END IF;
    ELSIF l_leer = 1 THEN
      z.leer := z.leer + 1;
    ELSE
      z.laeuft := z.laeuft + 1;
    END IF;
    g_ergebnisse(l_schl) := z;
  END rufen;

  PROCEDURE alle_rufen IS
    l_von  PLS_INTEGER := 1;
    l_bis  PLS_INTEGER;
    l_json VARCHAR2(32767);
  BEGIN
    g_ergebnisse.DELETE;
    -- ein kleines Bild: SQL/MM rechnet damit die Merkmale fuer seine Objekte
    EXECUTE IMMEDIATE 'BEGIN :j := ordx.ordx_format.bearbeiten(BFILENAME(''ORD_DEMO_MEDIEN'', :d), NULL,'
                      || ' ''maxScale=80 80'', :z); END;'
      USING OUT l_json, IN c_bild, IN OUT g_inhalt;
    DBMS_LOB.CREATETEMPORARY(g_text, TRUE);
    DBMS_LOB.WRITEAPPEND(g_text, 5, 'Probe');

    OPEN c_argumente;
    FETCH c_argumente BULK COLLECT INTO g_argumente;
    CLOSE c_argumente;
    WHILE l_von <= g_argumente.COUNT LOOP
      l_bis := l_von;
      WHILE l_bis < g_argumente.COUNT
            AND g_argumente(l_bis + 1).quelle = g_argumente(l_von).quelle
            AND g_argumente(l_bis + 1).methode = g_argumente(l_von).methode
            AND g_argumente(l_bis + 1).unter_nr = g_argumente(l_von).unter_nr
            AND g_argumente(l_bis + 1).fassung = g_argumente(l_von).fassung LOOP
        l_bis := l_bis + 1;
      END LOOP;
      IF g_argumente(l_von).methode <> g_argumente(l_von).quelle THEN      -- ohne Konstruktoren
        rufen(l_von, l_bis);
      END IF;
      l_von := l_bis + 1;
    END LOOP;
  END alle_rufen;

  PROCEDURE aufraeumen IS
  BEGIN
    IF c_argumente%ISOPEN THEN
      CLOSE c_argumente;
    END IF;
    IF g_inhalt IS NOT NULL AND DBMS_LOB.ISTEMPORARY(g_inhalt) = 1 THEN
      DBMS_LOB.FREETEMPORARY(g_inhalt);
    END IF;
    IF g_text IS NOT NULL AND DBMS_LOB.ISTEMPORARY(g_text) = 1 THEN
      DBMS_LOB.FREETEMPORARY(g_text);
    END IF;
    g_inhalt := NULL;
    g_text   := NULL;
    g_argumente.DELETE;
    g_ergebnisse.DELETE;
  END aufraeumen;

  -- ------------------------------------------------------ Ersatz und Tests

  -- welche Testteile einen Namen nennen, aus dem Quelltext der Testprozeduren:
  -- ORDX_IMAGE.SET_PROPERTIES -> '93, 95'. Kommentare zaehlen nicht
  FUNCTION testteile RETURN t_texte IS
    l_teile  t_texte;
    l_letzte t_zahl;
    l_wort   VARCHAR2(260);
    l_k      PLS_INTEGER;
  BEGIN
    FOR q IN (SELECT s.nr, REGEXP_REPLACE(s.zeile, '--.*$') AS zeile
                FROM (SELECT CASE WHEN REGEXP_LIKE(u.name, '^KA_TEST_[0-9]+$') THEN TO_NUMBER(SUBSTR(u.name, 9)) END AS nr,
                             u.line, UPPER(RTRIM(u.text, CHR(10))) AS zeile
                        FROM user_source u
                       WHERE u.type = 'PROCEDURE' AND u.name LIKE 'KA\_TEST\_%' ESCAPE '\') s
               WHERE s.nr IS NOT NULL
                 AND INSTR(s.zeile, 'ORDX_') > 0
               ORDER BY s.nr, s.line) LOOP
      l_k := 1;
      LOOP
        l_wort := REGEXP_SUBSTR(q.zeile, 'ORDX_[A-Z]+\.[A-Z0-9_$#]+', 1, l_k);
        EXIT WHEN l_wort IS NULL;
        IF NOT l_letzte.EXISTS(l_wort) THEN
          l_teile(l_wort)  := TO_CHAR(q.nr);
          l_letzte(l_wort) := q.nr;
        ELSIF l_letzte(l_wort) <> q.nr THEN
          l_teile(l_wort)  := l_teile(l_wort) || ', ' || q.nr;
          l_letzte(l_wort) := q.nr;
        END IF;
        l_k := l_k + 1;
      END LOOP;
    END LOOP;
    RETURN l_teile;
  END testteile;

  FUNCTION abdeckung RETURN t_abdeckungen PIPELINED IS
    l_teile t_texte := testteile;
    z       t_abdeckung;
  BEGIN
    FOR p IN (SELECT object_name, procedure_name, COUNT(*) AS n
                FROM all_procedures
               WHERE owner = 'ORDX' AND object_type = 'PACKAGE' AND procedure_name IS NOT NULL
               GROUP BY object_name, procedure_name
               ORDER BY object_name, procedure_name) LOOP
      z.paket     := p.object_name;
      z.name      := p.procedure_name;
      z.fassungen := p.n;
      z.testteile := CASE WHEN l_teile.EXISTS(p.object_name || '.' || p.procedure_name)
                          THEN SUBSTR(l_teile(p.object_name || '.' || p.procedure_name), 1, 200) END;
      PIPE ROW (z);
    END LOOP;
    RETURN;
  END abdeckung;

  -- Nummern aus p_neu in p_liste aufnehmen, geordnet und ohne Doppelte
  FUNCTION vereinigt(p_liste VARCHAR2, p_neu VARCHAR2) RETURN VARCHAR2 IS
    l_text VARCHAR2(1000) := p_liste || CASE WHEN p_liste IS NOT NULL AND p_neu IS NOT NULL THEN ', ' END || p_neu;
    TYPE t_nummern IS TABLE OF PLS_INTEGER INDEX BY PLS_INTEGER;
    l_nr   t_nummern;
    l_i    PLS_INTEGER := 1;
    l_wort VARCHAR2(10);
    l_neu  VARCHAR2(1000);
  BEGIN
    LOOP
      l_wort := REGEXP_SUBSTR(l_text, '[0-9]+', 1, l_i);
      EXIT WHEN l_wort IS NULL;
      l_nr(TO_NUMBER(l_wort)) := 1;
      l_i := l_i + 1;
    END LOOP;
    l_i := l_nr.FIRST;
    WHILE l_i IS NOT NULL LOOP
      l_neu := l_neu || CASE WHEN l_neu IS NOT NULL THEN ', ' END || l_i;
      l_i   := l_nr.NEXT(l_i);
    END LOOP;
    RETURN l_neu;
  END vereinigt;

  -- Schreibweise von Oracle aus dem Namen in ORDX: set_properties ->
  -- setProperties, si_get_height -> SI_GetHeight
  FUNCTION anzeige_von(p_quelle VARCHAR2, p_methode VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l_vorn VARCHAR2(10);
    l_text VARCHAR2(200) := LOWER(p_name);
  BEGIN
    IF p_name IS NULL THEN
      RETURN LOWER(p_methode);
    END IF;
    IF sqlmm(p_quelle) THEN
      l_vorn := CASE WHEN l_text LIKE 'ora\_si\_%' ESCAPE '\' THEN 'ORA_SI_' WHEN l_text LIKE 'si\_%' ESCAPE '\' THEN 'SI_' END;
      l_text := SUBSTR(l_text, NVL(LENGTH(l_vorn), 0) + 1);
    END IF;
    l_text := REPLACE(INITCAP(REPLACE(l_text, '_', ' ')), ' ');
    RETURN l_vorn || CASE WHEN l_vorn IS NULL THEN LOWER(SUBSTR(l_text, 1, 1)) || SUBSTR(l_text, 2)
                          ELSE REPLACE(l_text, 'Rgb', 'RGB') END;
  END anzeige_von;

  -- was zum Ersatz zu sagen ist, von Hand gepflegt
  FUNCTION hinweis_von(p_quelle VARCHAR2, p_methode VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE
             WHEN p_methode = 'SETPROPERTIES' AND p_quelle = 'ORDIMAGE'
               THEN 'ohne die Fassung mit description (Rohpixel ohne Kopf): nicht vorgesehen'
             WHEN p_methode IN ('PROCESSAUDIOCOMMAND', 'PROCESSVIDEOCOMMAND', 'PROCESSSOURCECOMMAND', 'PROCESSCOMMAND')
               THEN 'Plug-ins gibt es nicht: meldet ORA-20706'
             WHEN p_methode IN ('PROCESS', 'PROCESSCOPY') AND p_quelle IN ('ORDIMAGE', 'ORD_IMAGE')
               THEN 'ohne channelOrder, pixelOrder und inputChannels: ORA-20706'
             WHEN p_methode IN ('IMPORT', 'IMPORTFROM', 'EXPORT')
               THEN 'nur FILE; HTTP bleibt ein Verweis: ORA-20706'
           END;
  END hinweis_von;

  PROCEDURE schreiben(p_zeilen t_zeilen) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    DELETE FROM ka_kompatibilitaet;
    FORALL i IN 1 .. p_zeilen.COUNT
      INSERT INTO ka_kompatibilitaet VALUES p_zeilen(i);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END schreiben;

  PROCEDURE pruefen IS
    l_teile    t_texte;
    l_namen    t_texte;             -- PAKET.NAMEOHNESTRICH -> 'set_properties (3), ...'
    l_erster   t_texte;             -- ... -> der erste Name
    l_anzahl   t_zahl;
    l_tests    t_texte;
    l_zeilen   t_zeilen;
    z          ka_kompatibilitaet%ROWTYPE;
    e          t_zahlen;
    l_schl     VARCHAR2(260);
    l_quelle   VARCHAR2(30);
    l_version  VARCHAR2(20) := ordx.ordx_info.version;
    l_jetzt    DATE := SYSDATE;
  BEGIN
    aufraeumen;
    alle_rufen;
    l_teile := testteile;
    FOR p IN (SELECT object_name, procedure_name, COUNT(*) AS n
                FROM all_procedures
               WHERE owner = 'ORDX' AND object_type = 'PACKAGE' AND procedure_name IS NOT NULL
               GROUP BY object_name, procedure_name
               ORDER BY object_name, procedure_name) LOOP
      l_schl := p.object_name || '.' || REPLACE(p.procedure_name, '_');
      IF l_namen.EXISTS(l_schl) THEN
        l_namen(l_schl)  := l_namen(l_schl) || ', ';
        l_anzahl(l_schl) := l_anzahl(l_schl) + p.n;
      ELSE
        l_namen(l_schl)  := NULL;
        l_erster(l_schl) := p.procedure_name;
        l_anzahl(l_schl) := p.n;
        l_tests(l_schl)  := NULL;
      END IF;
      l_namen(l_schl) := l_namen(l_schl) || LOWER(p.procedure_name) || CASE WHEN p.n > 1 THEN ' (' || p.n || ')' END;
      IF l_teile.EXISTS(p.object_name || '.' || p.procedure_name) THEN
        l_tests(l_schl) := vereinigt(l_tests(l_schl), l_teile(p.object_name || '.' || p.procedure_name));
      END IF;
    END LOOP;

    FOR i IN 1 .. c_quellen.COUNT LOOP
      l_quelle := teil(c_quellen(i), 1);
      FOR m IN (SELECT method_name AS methode, COUNT(*) AS n
                  FROM all_type_methods
                 WHERE owner = 'ORDSYS' AND type_name = l_quelle AND method_name <> type_name
                 GROUP BY method_name
                UNION ALL
                SELECT procedure_name, COUNT(*)
                  FROM all_procedures
                 WHERE owner = 'ORDSYS' AND object_type = 'PACKAGE' AND object_name = l_quelle
                   AND procedure_name IS NOT NULL
                 GROUP BY procedure_name
                UNION ALL
                SELECT object_name, 1
                  FROM all_objects
                 WHERE owner = 'ORDSYS' AND l_quelle = 'SQLMM' AND object_type IN ('FUNCTION', 'PROCEDURE')
                   AND (object_name LIKE 'SI\_%' ESCAPE '\' OR object_name LIKE 'ORA\_SI\_%' ESCAPE '\')
                 ORDER BY 1) LOOP
        z := NULL;
        z.quelle       := l_quelle;
        z.methode      := m.methode;
        z.art          := teil(c_quellen(i), 2);
        z.paket        := teil(c_quellen(i), 3);
        z.fassungen    := m.n;
        z.ordx_version := l_version;
        z.geprueft_am  := l_jetzt;
        z.hinweis      := hinweis_von(l_quelle, m.methode);
        l_schl := z.paket || '.' || REPLACE(m.methode, '_');
        z.ersatz_fassungen := 0;
        IF l_namen.EXISTS(l_schl) THEN
          z.ersatz           := l_namen(l_schl);
          z.ersatz_fassungen := l_anzahl(l_schl);
          z.testteile        := l_tests(l_schl);
          z.anzeige          := anzeige_von(l_quelle, m.methode, l_erster(l_schl));
        ELSE
          z.anzeige          := anzeige_von(l_quelle, m.methode, NULL);
        END IF;
        e := NULL;
        IF g_ergebnisse.EXISTS(l_quelle || '.' || m.methode) THEN
          e := g_ergebnisse(l_quelle || '.' || m.methode);
        END IF;
        z.wirft        := NVL(e.wirft, 0);
        z.ohne_wirkung := NVL(e.leer, 0);
        z.laeuft       := NVL(e.laeuft, 0);
        z.nicht_gerufen := NVL(e.nicht, 0) + GREATEST(m.n - NVL(e.gerufen, 0), 0);
        z.fehlercode   := e.code;
        z.fehlertext   := e.text;
        l_zeilen(l_zeilen.COUNT + 1) := z;
      END LOOP;
    END LOOP;
    aufraeumen;
    schreiben(l_zeilen);
  EXCEPTION
    WHEN OTHERS THEN
      aufraeumen;
      RAISE;
  END pruefen;

  -- --------------------------------------------------------------- Markdown

  FUNCTION quelle_anzeige(p_quelle VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE p_quelle
             WHEN 'ORDSOURCE' THEN 'ORDSource'     WHEN 'ORDIMAGE' THEN 'ORDImage'
             WHEN 'ORDAUDIO'  THEN 'ORDAudio'      WHEN 'ORDVIDEO' THEN 'ORDVideo'
             WHEN 'ORDDOC'    THEN 'ORDDoc'        WHEN 'SI_STILLIMAGE' THEN 'SI_StillImage'
             WHEN 'SI_COLOR'  THEN 'SI_Color'      WHEN 'SI_AVERAGECOLOR' THEN 'SI_AverageColor'
             WHEN 'SI_COLORHISTOGRAM' THEN 'SI_ColorHistogram'
             WHEN 'SI_POSITIONALCOLOR' THEN 'SI_PositionalColor'
             WHEN 'SI_TEXTURE' THEN 'SI_Texture'   WHEN 'SI_FEATURELIST' THEN 'SI_FeatureList'
             WHEN 'SQLMM'     THEN 'SI_...'
             ELSE p_quelle END;
  END quelle_anzeige;

  FUNCTION verhalten(p_wirft NUMBER, p_leer NUMBER, p_laeuft NUMBER, p_nicht NUMBER) RETURN VARCHAR2 IS
    l_text VARCHAR2(200);
    PROCEDURE dazu(p_n NUMBER, p_wort VARCHAR2) IS
    BEGIN
      IF p_n > 0 THEN
        l_text := l_text || CASE WHEN l_text IS NOT NULL THEN ', ' END || p_n || ' ' || p_wort;
      END IF;
    END dazu;
  BEGIN
    IF p_leer + p_laeuft + p_nicht = 0 AND p_wirft > 0 THEN
      RETURN 'wirft';
    END IF;
    dazu(p_wirft, 'wirft');
    dazu(p_leer, 'ohne Wirkung');
    dazu(p_laeuft, 'geht');
    dazu(p_nicht, 'nicht gerufen');
    RETURN NVL(l_text, '-');
  END verhalten;

  FUNCTION markdown RETURN SYS.ODCIVARCHAR2LIST IS
    l_md      SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
    l_quelle  VARCHAR2(30);
    l_paket   VARCHAR2(30);
    l_am      DATE;
    l_version VARCHAR2(20);
    l_db      VARCHAR2(100);

    PROCEDURE z(p_text VARCHAR2 DEFAULT NULL) IS
    BEGIN
      l_md.EXTEND;
      l_md(l_md.COUNT) := SUBSTRB(NVL(p_text, ' '), 1, 4000);
    END z;
  BEGIN
    SELECT MAX(geprueft_am), MAX(ordx_version) INTO l_am, l_version FROM ka_kompatibilitaet;
    SELECT MAX(version_full) INTO l_db FROM product_component_version WHERE product LIKE 'Oracle%';
    z('# Kompatibilit&auml;tsmatrix: jede Methode');
    z;
    IF l_am IS NULL THEN
      z('Noch nicht gerechnet: EXEC ka_matrix.pruefen');
      RETURN l_md;
    END IF;
    z('Stand ' || TO_CHAR(l_am, 'DD.MM.YYYY HH24:MI') || ', Datenbank ' || l_db || ', ORDX ' || l_version
      || '. Erzeugt von `install/matrix.sql`, nicht von Hand &auml;ndern.');
    z;
    z('Der &Uuml;berblick mit Formaten und Regeln steht in [KOMPATIBILITAET.md](KOMPATIBILITAET.md). Hier steht je Methode von'
      || ' Oracle Multimedia, was sie in dieser Datenbank tut, was sie in ORDX ersetzt und welche Teile des Selbsttests'
      || ' den Ersatz rufen. Konstruktoren z&auml;hlen nicht mit.');
    z;
    z('- **wirft:** Die Methode bricht ab; bei Oracle Multimedia mit seiner eigenen Ausnahme (`SQLCODE` 1).');
    z('- **ohne Wirkung:** Sie l&auml;uft ohne Fehler und liefert nichts (NULL).');
    z('- **Fassungen:** Methoden gleichen Namens mit anderen Angaben. Gepr&uuml;ft ist der Name, nicht jede einzelne Fassung.');
    z;
    z('| Oracle | ORDX | Methoden | Fassungen | in dieser Datenbank | ersetzt | gepr&uuml;ft |');
    z('|---|---|---:|---:|---|---:|---:|');
    FOR s IN (SELECT m.quelle, m.paket, m.methoden, m.fassungen, m.wirft, m.ohne_wirkung, m.laeuft, m.nicht_gerufen,
                     m.ersetzt, m.geprueft
                FROM ka_matrixstand m
               ORDER BY m.folge) LOOP
      z('| `' || quelle_anzeige(s.quelle) || '` | `' || s.paket || '` | ' || s.methoden || ' | ' || s.fassungen || ' | '
        || verhalten(s.wirft, s.ohne_wirkung, s.laeuft, s.nicht_gerufen) || ' | ' || s.ersetzt || ' | ' || s.geprueft || ' |');
    END LOOP;
    FOR k IN (SELECT q.*, m.folge
                FROM ka_kompatibilitaet q
                JOIN ka_matrixstand m ON m.quelle = q.quelle
               ORDER BY m.folge, q.methode) LOOP
      IF l_quelle IS NULL OR l_quelle <> k.quelle THEN
        z;
        z('## ' || quelle_anzeige(k.quelle) || CASE k.art WHEN 'PAKET' THEN ' (Paket)' WHEN 'FUNKTION' THEN ' (Funktionen)' END);
        z;
        z('| Methode | Fassungen | in dieser Datenbank | Ersatz in `' || k.paket || '` | Testteile |');
        z('|---|---:|---|---|---|');
        l_quelle := k.quelle;
      END IF;
      z('| `' || k.anzeige || '` | ' || k.fassungen || ' | '
        || verhalten(k.wirft, k.ohne_wirkung, k.laeuft, k.nicht_gerufen) || ' | '
        || CASE WHEN k.ersatz IS NULL THEN 'keiner' ELSE '`' || REPLACE(k.ersatz, ', ', '`, `') || '`' END
        || CASE WHEN k.hinweis IS NOT NULL THEN '; ' || k.hinweis END || ' | ' || NVL(k.testteile, 'keiner') || ' |');
    END LOOP;
    z;
    z('## Neu in ORDX');
    z;
    z('Namen ohne Gegenst&uuml;ck in Oracle Multimedia.');
    FOR n IN (SELECT a.paket, a.name, a.fassungen, a.testteile
                FROM TABLE(ka_matrix.abdeckung) a
               WHERE NOT EXISTS (SELECT 1 FROM ka_kompatibilitaet q
                                  WHERE q.paket = a.paket AND REPLACE(q.methode, '_') = REPLACE(a.name, '_'))
               ORDER BY a.paket, a.name) LOOP
      IF l_paket IS NULL OR l_paket <> n.paket THEN
        z;
        z('| `' || n.paket || '` | Fassungen | Testteile |');
        z('|---|---:|---|');
        l_paket := n.paket;
      END IF;
      z('| `' || LOWER(n.name) || '` | ' || n.fassungen || ' | ' || NVL(n.testteile, 'keiner') || ' |');
    END LOOP;
    RETURN l_md;
  END markdown;

END ka_matrix;
/

CREATE OR REPLACE VIEW ka_ordx_abdeckung AS
SELECT a.paket,
       a.name,
       a.fassungen,
       a.testteile
  FROM TABLE(ka_matrix.abdeckung) a;

COMMENT ON TABLE ka_ordx_abdeckung IS
  'Jeder oeffentliche Name von ORDX mit den Teilen des Selbsttests, die ihn nennen, ab 9a';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
