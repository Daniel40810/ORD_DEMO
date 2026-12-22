-- ===========================================================================
-- ORD_DEMO - Stufe 4b / 96: Selbsttest geladenes Kuestenarchiv (als ORD_DEMO)
--
-- Prueft das Archiv, das install/laden.sql (Paket KA_LADEN) geladen hat,
-- gegen media/manifest.json - nur lesend. Ohne geladenes Archiv meldet der
-- Teil eine INFO-Zeile und sonst nichts (der Selbsttest laeuft vor und nach
-- dem Laden).
--
-- Ab 4d: geprueft werden die Medien des Manifests, jedes mit seinem letzten
-- Lauf. Teillaeufe und abgebrochene Laeufe (etwa aus ORD_Studio) und
-- hinzugefuegte Medien (HERKUNFT HINZUGEFUEGT) stoeren nicht.
--
-- ARCHIV    letzter Ladelauf aus dem Manifest FERTIG (spaeter abgebrochene:
--           INFO), Manifest gelesen
-- STAMM     Sammlungen und Orte (Kuerzel, Gemeinde, Punkt in SRID 8307)
-- KOPF      alle 92 Medien da; Art, Titel, Sammlung, Ort, Datei, Datum,
--           Schlagworte
-- STATUS    Erwartung des Manifests: OK/WARNUNG -> ANALYSIERT (WARNUNG mit
--           meldung, OK ohne), FEHLER -> FEHLER mit ORA-207xx
-- INHALT    Laenge und SHA-256 wie im Manifest, localData neu gerechnet,
--           Quelle FILE ORD_DEMO_MEDIEN/<datei> und lokal
-- ATTRIBUT  ORDSYS-Attribute je Art gegen das Soll (nur was das Soll nennt),
--           comments als ORDX-XML bei Ton, Film, Dokument
-- STANDBILD Bild 1 jedes analysierten Films, Groesse wie der Film
-- DUBLETTE  erwartet aus dem Manifest (gleicher SHA-256, das erste Medium
--           ist das Original) gegen dublette_von und KA_DUBLETTEN
-- ROH       KA_ROH je Medium: Inhalt byte-gleich, Bild-XML nach Schema
--           ordimage, sonst urn:ordx:medium:1; KA_ROH_VERGLEICH: jede
--           Abweichung muss sich ueber den Dateinamen erklaeren (die
--           relationale Schnittstelle kennt ihn nicht)
-- PROTOKOLL Schritte je Medium im letzten Lauf, ORA-22288, KA_LADELAUF,
--           KA_LADESTAND
-- SICHT     KA_MEDIUM_UEBERSICHT mit Kennung und Dublette
--
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 96 Selbsttest Stufe 4b: geladenes Kuestenarchiv ===
DECLARE
  c_sep     CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir     CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';
  c_ns      CONSTANT VARCHAR2(40) := 'urn:ordx:medium:1';
  c_ns_bild CONSTANT VARCHAR2(60) := 'http://xmlns.oracle.com/ord/meta/ordimage';

  TYPE t_text IS TABLE OF VARCHAR2(20) INDEX BY VARCHAR2(64);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_manifest CLOB;
  l_lauf     NUMBER;
  l_text     VARCHAR2(4000);
  l_n        NUMBER;
  l_n2       NUMBER;
  l_t0       TIMESTAMP;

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

  -- Befund an eine Liste haengen (Liste bleibt unter 3000 Zeichen)
  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF LENGTH(p_liste) > 2900 THEN
      IF SUBSTR(p_liste, -3) <> '...' THEN
        p_liste := p_liste || '...';
      END IF;
    ELSE
      p_liste := SUBSTR(p_liste || CASE WHEN p_liste IS NOT NULL THEN '; ' END || p_text, 1, 2950);
    END IF;
  END dazu;

  -- Abweichung eines Attributs vom Soll; verglichen wird nur, was das Soll nennt
  PROCEDURE v(p_abw IN OUT NOCOPY VARCHAR2, p_name VARCHAR2, p_ist VARCHAR2, p_soll VARCHAR2) IS
  BEGIN
    IF p_soll IS NOT NULL AND NOT ja(p_ist = p_soll) THEN
      p_abw := SUBSTR(p_abw || p_name || ' soll=' || p_soll || ' ist=' || NVL(p_ist, 'null') || ' ', 1, 1000);
    END IF;
  END v;

  FUNCTION liste(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_arr  JSON_ARRAY_T;
    l_text VARCHAR2(32767);
  BEGIN
    IF p_json IS NULL THEN
      RETURN NULL;
    END IF;
    l_arr := JSON_ARRAY_T.parse(p_json);
    FOR i IN 0 .. l_arr.get_size() - 1 LOOP
      l_text := l_text || CASE WHEN i > 0 THEN ', ' END || l_arr.get_string(i);
    END LOOP;
    RETURN SUBSTRB(l_text, 1, 1000);
  END liste;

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

  -- XML gueltig nach dem Schema ordimage? 'OK' oder der Fehler
  FUNCTION bild_xml_gueltig(p_x XMLTYPE) RETURN VARCHAR2 IS
    l_x  XMLTYPE;
    l_x2 XMLTYPE;
  BEGIN
    l_x := XMLTYPE(p_x.getClobVal());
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

  -- ----------------------------------------------- Attribute gegen das Soll
  FUNCTION attr_bild(p ORDSYS.ORDImage, s VARCHAR2) RETURN VARCHAR2 IS
    a VARCHAR2(1000);
  BEGIN
    v(a, 'width', TO_CHAR(p.width), feld(s, 'breite'));
    v(a, 'height', TO_CHAR(p.height), feld(s, 'hoehe'));
    v(a, 'contentLength', TO_CHAR(p.contentLength), feld(s, 'bytes'));
    v(a, 'fileFormat', p.fileFormat, feld(s, 'format'));
    v(a, 'contentFormat', p.contentFormat, feld(s, 'inhaltsformat'));
    v(a, 'compressionFormat', p.compressionFormat, feld(s, 'kompression'));
    v(a, 'mimeType', p.mimeType, feld(s, 'mime'));
    RETURN a;
  END attr_bild;

  FUNCTION attr_audio(p ORDSYS.ORDAudio, s VARCHAR2) RETURN VARCHAR2 IS
    a VARCHAR2(1000);
  BEGIN
    v(a, 'format', p.format, feld(s, 'format'));
    v(a, 'mimeType', p.mimeType, feld(s, 'mime'));
    v(a, 'encoding', p.encoding, feld(s, 'kompression'));
    v(a, 'numberOfChannels', TO_CHAR(p.numberOfChannels), feld(s, 'kanaele'));
    v(a, 'samplingRate', TO_CHAR(p.samplingRate), feld(s, 'abtastrate'));
    v(a, 'sampleSize', TO_CHAR(p.sampleSize), feld(s, 'bits'));
    v(a, 'compressionType', p.compressionType, feld(s, 'kompression'));
    v(a, 'audioDuration', TO_CHAR(p.audioDuration), feld(s, 'dauer_s'));
    RETURN a;
  END attr_audio;

  FUNCTION attr_video(p ORDSYS.ORDVideo, s VARCHAR2) RETURN VARCHAR2 IS
    a VARCHAR2(1000);
  BEGIN
    v(a, 'format', p.format, feld(s, 'format'));
    v(a, 'mimeType', p.mimeType, feld(s, 'mime'));
    v(a, 'width', TO_CHAR(p.width), feld(s, 'breite'));
    v(a, 'height', TO_CHAR(p.height), feld(s, 'hoehe'));
    v(a, 'frameResolution', TO_CHAR(p.frameResolution), feld(s, 'aufloesung'));
    v(a, 'frameRate', TO_CHAR(p.frameRate), feld(s, 'bildrate'));
    v(a, 'videoDuration', TO_CHAR(p.videoDuration), feld(s, 'dauer_s'));
    v(a, 'numberOfFrames', TO_CHAR(p.numberOfFrames), feld(s, 'einzelbilder'));
    v(a, 'compressionType', p.compressionType, feld(s, 'kompression'));
    v(a, 'numberOfColors', TO_CHAR(p.numberOfColors), feld(s, 'farben'));
    v(a, 'bitRate', TO_CHAR(p.bitRate), feld(s, 'bitrate'));
    RETURN a;
  END attr_video;

  FUNCTION attr_doc(p ORDSYS.ORDDoc, s VARCHAR2) RETURN VARCHAR2 IS
    a VARCHAR2(1000);
  BEGIN
    v(a, 'format', p.format, feld(s, 'format'));
    v(a, 'mimeType', p.mimeType, feld(s, 'mime'));
    v(a, 'contentLength', TO_CHAR(p.contentLength), feld(s, 'bytes'));
    RETURN a;
  END attr_doc;

  -- comments: 'OK' oder was fehlt
  FUNCTION comments_ok(p_c CLOB) RETURN VARCHAR2 IS
    l_x  XMLTYPE;
    l_ns VARCHAR2(4000);
  BEGIN
    IF p_c IS NULL OR DBMS_LOB.GETLENGTH(p_c) = 0 THEN
      RETURN 'leer';
    END IF;
    l_x  := XMLTYPE(p_c);
    l_ns := l_x.getNamespace();
    IF NOT gleich(l_ns, c_ns) THEN
      RETURN 'Namensraum ' || NVL(l_ns, 'ohne');
    END IF;
    RETURN 'OK';
  EXCEPTION
    WHEN OTHERS THEN
      RETURN SUBSTR(SQLERRM, 1, 100);
  END comments_ok;

  -- =========================================================================
  PROCEDURE archiv_pruefen IS
    TYPE t_zahl IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(10);

    l_erst      t_text;           -- SHA-256 -> Kennung des ersten Mediums
    l_soll_dub  t_text;           -- Kennung -> erwartetes Original (Index Kennung)
    l_version   VARCHAR2(20);
    l_dauer_sha NUMBER := 0;

    -- Kopfsatz
    k_id        NUMBER;
    k_art       VARCHAR2(10);
    k_titel     VARCHAR2(200);
    k_samml     VARCHAR2(30);
    k_ort       VARCHAR2(30);
    k_datei     VARCHAR2(400);
    k_auf       DATE;
    k_schlag    VARCHAR2(1000);
    k_sha       VARCHAR2(64);
    k_status    VARCHAR2(12);
    k_meldung   VARCHAR2(4000);
    k_dub       VARCHAR2(20);

    l_bild      ORDSYS.ORDImage;
    l_still     ORDSYS.ORDImage;
    l_audio     ORDSYS.ORDAudio;
    l_video     ORDSYS.ORDVideo;
    l_doc       ORDSYS.ORDDoc;
    l_q         ORDSYS.ORDSource;
    l_len       NUMBER;
    l_sha       VARCHAR2(64);
    l_abw       VARCHAR2(1000);
    l_c         VARCHAR2(4000);
    l_erw       VARCHAR2(10);
    l_soll_st   VARCHAR2(12);
    l_schritte  VARCHAR2(4000);
    l_soll_sch  VARCHAR2(4000);
    l_lauf_m    NUMBER;
    l_t1        TIMESTAMP;

    -- ROH
    r_inhalt    BLOB;
    r_eig       XMLTYPE;
    r_bytes     NUMBER;
    r_fehler    VARCHAR2(4000);
    r_art       VARCHAR2(10);

    -- Zaehler
    n_med       PLS_INTEGER := 0;
    n_da        PLS_INTEGER := 0;
    n_analys    PLS_INTEGER := 0;
    n_warn      PLS_INTEGER := 0;
    n_fehler    PLS_INTEGER := 0;
    n_inhalt    PLS_INTEGER := 0;
    n_comm      PLS_INTEGER := 0;
    n_still     PLS_INTEGER := 0;
    n_filme     PLS_INTEGER := 0;
    n_dub       PLS_INTEGER := 0;
    n_roh       PLS_INTEGER := 0;
    n_xml_b     PLS_INTEGER := 0;
    n_xml_o     PLS_INTEGER := 0;
    n_attr      t_zahl;

    -- Befunde
    a_fehlt     VARCHAR2(3000);
    a_kopf      VARCHAR2(3000);
    a_status    VARCHAR2(3000);
    a_code      VARCHAR2(3000);
    a_inhalt    VARCHAR2(3000);
    a_sha       VARCHAR2(3000);
    a_quelle    VARCHAR2(3000);
    a_comm      VARCHAR2(3000);
    a_still     VARCHAR2(3000);
    a_dub       VARCHAR2(3000);
    a_dubmeld   VARCHAR2(3000);
    a_roh       VARCHAR2(3000);
    a_rohsha    VARCHAR2(3000);
    a_xml_b     VARCHAR2(3000);
    a_xml_o     VARCHAR2(3000);
    a_schritte  VARCHAR2(3000);
    a_attr_b    VARCHAR2(3000);
    a_attr_a    VARCHAR2(3000);
    a_attr_v    VARCHAR2(3000);
    a_attr_d    VARCHAR2(3000);
    l_dub_text  VARCHAR2(3000);

  BEGIN
    n_attr('BILD') := 0;
    n_attr('AUDIO') := 0;
    n_attr('VIDEO') := 0;
    n_attr('DOKUMENT') := 0;

    -- ------------------------------------------------------------ ARCHIV
    BEGIN
      SELECT JSON_VALUE(l_manifest, '$.version') INTO l_version FROM dual;
      melde('ARCHIV', 'manifest.json gelesen (Stand 3c)', ja(l_version >= '3c'), 'Manifest ' || l_version);
    EXCEPTION
      WHEN OTHERS THEN
        melde('ARCHIV', 'manifest.json gelesen (Stand 3c)', FALSE, SQLERRM);
    END;

    -- ------------------------------------------------------------ STAMM
    BEGIN
      l_abw := NULL;
      l_n   := 0;
      FOR s IN (SELECT j.kuerzel, j.name, j.farbe, z.name AS ist_name, z.farbe AS ist_farbe,
                       z.sammlung_id
                  FROM JSON_TABLE(l_manifest, '$.sammlungen[*]'
                         COLUMNS (kuerzel VARCHAR2(30)  PATH '$.kuerzel',
                                  name    VARCHAR2(100) PATH '$.name',
                                  farbe   VARCHAR2(7)   PATH '$.farbe')) j
                  LEFT JOIN ka_sammlung z ON z.kuerzel = j.kuerzel) LOOP
        l_n := l_n + 1;
        IF s.sammlung_id IS NULL THEN
          l_abw := SUBSTR(l_abw || s.kuerzel || ' fehlt ', 1, 1000);
        ELSIF NOT gleich(s.name, s.ist_name) OR NOT gleich(s.farbe, s.ist_farbe) THEN
          l_abw := SUBSTR(l_abw || s.kuerzel || ' anders ', 1, 1000);
        END IF;
      END LOOP;
      melde('STAMM', 'Sammlungen wie im Manifest', l_n > 0 AND l_abw IS NULL,
            NVL(l_abw, l_n || ' Sammlungen mit Name und Farbe'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('STAMM', 'Sammlungen wie im Manifest', FALSE, SQLERRM);
    END;

    BEGIN
      l_abw := NULL;
      l_n   := 0;
      FOR o IN (SELECT j.kuerzel, j.name, j.gemeinde, j.breite, j.laenge,
                       z.ort_id, z.name AS ist_name, z.gemeinde AS ist_gemeinde,
                       z.geometrie.sdo_point.x AS ist_x, z.geometrie.sdo_point.y AS ist_y,
                       z.geometrie.sdo_srid AS ist_srid
                  FROM JSON_TABLE(l_manifest, '$.orte[*]'
                         COLUMNS (kuerzel  VARCHAR2(30)  PATH '$.kuerzel',
                                  name     VARCHAR2(200) PATH '$.name',
                                  gemeinde VARCHAR2(100) PATH '$.gemeinde',
                                  breite   NUMBER        PATH '$.breite',
                                  laenge   NUMBER        PATH '$.laenge')) j
                  LEFT JOIN ka_ort z ON z.kuerzel = j.kuerzel) LOOP
        l_n := l_n + 1;
        IF o.ort_id IS NULL THEN
          l_abw := SUBSTR(l_abw || o.kuerzel || ' fehlt ', 1, 1000);
        ELSIF NOT gleich(o.name, o.ist_name) OR NOT gleich(o.gemeinde, o.ist_gemeinde)
              OR NOT ja(o.ist_x = o.laenge) OR NOT ja(o.ist_y = o.breite) OR NOT ja(o.ist_srid = 8307) THEN
          l_abw := SUBSTR(l_abw || o.kuerzel || ' anders ', 1, 1000);
        END IF;
      END LOOP;
      melde('STAMM', 'Orte mit Kuerzel, Gemeinde und Punkt (8307)', l_n > 0 AND l_abw IS NULL,
            NVL(l_abw, l_n || ' Orte, Punkt = Laenge/Breite aus dem Manifest'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('STAMM', 'Orte mit Kuerzel, Gemeinde und Punkt (8307)', FALSE, SQLERRM);
    END;

    -- ----------------------------------------- ein Durchgang ueber das Manifest
    FOR m IN (SELECT j.nr, j.id, j.art, j.datei, j.titel, j.sammlung, j.ort, j.aufgenommen_am,
                     j.schlagworte, j.fehlerfall, j.sha256, j.bytes, j.erwartung, j.soll
                FROM JSON_TABLE(l_manifest, '$.medien[*]'
                       COLUMNS (nr             FOR ORDINALITY,
                                id             VARCHAR2(20)   PATH '$.id',
                                art            VARCHAR2(10)   PATH '$.art',
                                datei          VARCHAR2(400)  PATH '$.datei',
                                titel          VARCHAR2(200)  PATH '$.titel',
                                sammlung       VARCHAR2(30)   PATH '$.sammlung',
                                ort            VARCHAR2(30)   PATH '$.ort',
                                aufgenommen_am VARCHAR2(30)   PATH '$.aufgenommen_am',
                                schlagworte    VARCHAR2(4000) FORMAT JSON PATH '$.schlagworte',
                                fehlerfall     VARCHAR2(5)    PATH '$.fehlerfall',
                                variante       VARCHAR2(5)    PATH '$.variante',
                                sha256         VARCHAR2(64)   PATH '$.soll.sha256',
                                bytes          NUMBER         PATH '$.soll.bytes',
                                erwartung      VARCHAR2(10)   PATH '$.soll.erwartung',
                                soll           VARCHAR2(4000) FORMAT JSON PATH '$.soll')) j
               WHERE NVL(j.variante, 'false') = 'false'
               ORDER BY j.nr) LOOP
      n_med := n_med + 1;

      -- erwartete Dublette: das erste Medium mit diesem SHA-256 ist das Original
      IF m.sha256 IS NOT NULL THEN
        IF l_erst.EXISTS(m.sha256) THEN
          l_soll_dub(m.id) := l_erst(m.sha256);
          dazu(l_dub_text, m.id || '->' || l_erst(m.sha256));
        ELSE
          l_erst(m.sha256) := m.id;
        END IF;
      END IF;

      BEGIN
        SELECT k.medium_id, k.art, k.titel, s.kuerzel, o.kuerzel, k.dateiname, k.aufgenommen_am,
               k.schlagworte, k.pruefsumme, k.status, k.meldung, od.kennung
          INTO k_id, k_art, k_titel, k_samml, k_ort, k_datei, k_auf,
               k_schlag, k_sha, k_status, k_meldung, k_dub
          FROM ka_medium k
          JOIN ka_sammlung s     ON s.sammlung_id = k.sammlung_id
          LEFT JOIN ka_ort o     ON o.ort_id      = k.ort_id
          LEFT JOIN ka_medium od ON od.medium_id  = k.dublette_von
         WHERE k.kennung = m.id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          k_id := NULL;
      END;

      IF k_id IS NULL THEN
        dazu(a_fehlt, m.id);
      ELSE
        n_da := n_da + 1;

        -- KOPF
        l_abw := NULL;
        v(l_abw, 'art', k_art, m.art);
        v(l_abw, 'titel', k_titel, m.titel);
        v(l_abw, 'sammlung', k_samml, m.sammlung);
        v(l_abw, 'ort', k_ort, m.ort);
        v(l_abw, 'datei', k_datei, m.datei);
        v(l_abw, 'aufgenommen_am', TO_CHAR(k_auf, 'YYYY-MM-DD"T"HH24:MI:SS'), SUBSTR(m.aufgenommen_am, 1, 19));
        v(l_abw, 'schlagworte', k_schlag, liste(m.schlagworte));
        IF l_abw IS NOT NULL THEN
          dazu(a_kopf, m.id || ': ' || l_abw);
        END IF;

        -- STATUS
        l_erw := CASE WHEN m.fehlerfall = 'true' THEN NVL(m.erwartung, 'OK') ELSE 'OK' END;
        l_soll_st := CASE WHEN l_erw = 'FEHLER' THEN 'FEHLER' ELSE 'ANALYSIERT' END;
        IF NOT gleich(k_status, l_soll_st) THEN
          dazu(a_status, m.id || ' soll=' || l_soll_st || ' ist=' || k_status);
        ELSIF l_erw = 'WARNUNG' AND k_meldung IS NULL THEN
          dazu(a_status, m.id || ' Warnung erwartet, meldung leer');
        ELSIF l_erw = 'OK' AND k_meldung IS NOT NULL THEN
          dazu(a_status, m.id || ' ohne Warnung erwartet: ' || SUBSTR(k_meldung, 1, 80));
        END IF;
        IF k_status = 'ANALYSIERT' THEN
          n_analys := n_analys + 1;
          IF k_meldung IS NOT NULL THEN
            n_warn := n_warn + 1;
          END IF;
        ELSIF k_status = 'FEHLER' THEN
          n_fehler := n_fehler + 1;
          IF NOT ja(k_meldung LIKE 'ORA-207__: %') THEN
            dazu(a_code, m.id || ': ' || NVL(SUBSTR(k_meldung, 1, 40), 'meldung leer'));
          END IF;
        END IF;

        -- DUBLETTE
        IF l_soll_dub.EXISTS(m.id) THEN
          IF NOT gleich(k_dub, l_soll_dub(m.id)) THEN
            dazu(a_dub, m.id || ' soll Dublette von ' || l_soll_dub(m.id) || ', ist ' || NVL(k_dub, 'keine'));
          ELSE
            n_dub := n_dub + 1;
          END IF;
          IF NOT ja(INSTR(k_meldung, 'Dublette von ' || l_soll_dub(m.id)) > 0) THEN
            dazu(a_dubmeld, m.id || ': ' || NVL(SUBSTR(k_meldung, 1, 60), 'meldung leer'));
          END IF;
        ELSIF k_dub IS NOT NULL THEN
          dazu(a_dub, m.id || ' ist Dublette von ' || k_dub || ', erwartet keine');
        END IF;

        -- INHALT: Pruefsumme der Spalte gegen das Manifest
        IF NOT gleich(k_sha, m.sha256) THEN
          dazu(a_inhalt, m.id || ' pruefsumme ' || NVL(SUBSTR(k_sha, 1, 12), 'NULL'));
        END IF;

        -- Objekt lesen, Inhalt und Quelle pruefen, Attribute vergleichen
        BEGIN
          l_abw := NULL;
          CASE k_art
            WHEN 'BILD' THEN
              SELECT b.bild INTO l_bild FROM ka_bild b WHERE b.medium_id = k_id;
              l_q := l_bild.source;
              IF k_status = 'ANALYSIERT' THEN
                l_abw := attr_bild(l_bild, m.soll);
              END IF;
            WHEN 'AUDIO' THEN
              SELECT a.audio INTO l_audio FROM ka_audio a WHERE a.medium_id = k_id;
              l_q := l_audio.source;
              IF k_status = 'ANALYSIERT' THEN
                l_abw := attr_audio(l_audio, m.soll);
                l_c := comments_ok(l_audio.comments);
                IF l_c = 'OK' THEN n_comm := n_comm + 1; ELSE dazu(a_comm, m.id || ': ' || l_c); END IF;
              END IF;
            WHEN 'VIDEO' THEN
              SELECT x.video, x.standbild INTO l_video, l_still FROM ka_video x WHERE x.medium_id = k_id;
              l_q := l_video.source;
              n_filme := n_filme + 1;
              IF k_status = 'ANALYSIERT' THEN
                l_abw := attr_video(l_video, m.soll);
                l_c := comments_ok(l_video.comments);
                IF l_c = 'OK' THEN n_comm := n_comm + 1; ELSE dazu(a_comm, m.id || ': ' || l_c); END IF;
                IF l_still IS NULL THEN
                  dazu(a_still, m.id || ' ohne Standbild');
                ELSIF NOT ja(l_still.width = l_video.width) OR NOT ja(l_still.height = l_video.height)
                      OR NOT ja(l_still.mimeType LIKE 'image/%')
                      OR NOT ja(DBMS_LOB.GETLENGTH(l_still.source.localData) > 0) THEN
                  dazu(a_still, m.id || ' Standbild ' || l_still.width || 'x' || l_still.height || ' ' ||
                                l_still.mimeType || ', Film ' || l_video.width || 'x' || l_video.height);
                ELSE
                  n_still := n_still + 1;
                END IF;
              ELSIF l_still IS NOT NULL THEN
                dazu(a_still, m.id || ' (' || k_status || ') hat ein Standbild');
              END IF;
            ELSE
              SELECT d.dokument INTO l_doc FROM ka_dokument d WHERE d.medium_id = k_id;
              l_q := l_doc.source;
              IF k_status = 'ANALYSIERT' THEN
                l_abw := attr_doc(l_doc, m.soll);
                l_c := comments_ok(l_doc.comments);
                IF l_c = 'OK' THEN n_comm := n_comm + 1; ELSE dazu(a_comm, m.id || ': ' || l_c); END IF;
              END IF;
          END CASE;
          IF k_status = 'ANALYSIERT' THEN
            IF l_abw IS NULL THEN
              n_attr(k_art) := n_attr(k_art) + 1;
            ELSIF k_art = 'BILD' THEN
              dazu(a_attr_b, m.id || ': ' || l_abw);
            ELSIF k_art = 'AUDIO' THEN
              dazu(a_attr_a, m.id || ': ' || l_abw);
            ELSIF k_art = 'VIDEO' THEN
              dazu(a_attr_v, m.id || ': ' || l_abw);
            ELSE
              dazu(a_attr_d, m.id || ': ' || l_abw);
            END IF;
          END IF;

          -- Laenge, neu gerechneter SHA-256, Quellangaben
          l_len := DBMS_LOB.GETLENGTH(l_q.localData);
          l_t1  := SYSTIMESTAMP;
          l_sha := ordx.ordx_source.pruefsumme(l_q);
          l_dauer_sha := l_dauer_sha + ms_seit(l_t1);
          IF NOT ja(l_len = m.bytes) THEN
            dazu(a_inhalt, m.id || ' Laenge ' || l_len || ' statt ' || m.bytes);
          ELSE
            n_inhalt := n_inhalt + 1;
          END IF;
          IF NOT gleich(l_sha, k_sha) THEN
            dazu(a_sha, m.id);
          END IF;
          IF NOT gleich(l_q.srcType, 'FILE') OR NOT gleich(l_q.srcLocation, c_dir)
             OR NOT gleich(l_q.srcName, m.datei) OR NOT ja(l_q.local = 1) THEN
            dazu(a_quelle, m.id || ': ' || l_q.srcType || '://' || l_q.srcLocation || '/' || l_q.srcName ||
                           ', local ' || NVL(TO_CHAR(l_q.local), 'NULL'));
          END IF;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            dazu(a_inhalt, m.id || ' ohne Detailzeile');
          WHEN OTHERS THEN
            dazu(a_inhalt, m.id || ': ' || SUBSTR(SQLERRM, 1, 100));
        END;

        -- ROH
        BEGIN
          SELECT r.inhalt, r.eigenschaften, r.bytes, r.fehler, r.art
            INTO r_inhalt, r_eig, r_bytes, r_fehler, r_art
            FROM ka_roh r
           WHERE r.medium_id = k_id;
          n_roh := n_roh + 1;
          IF NOT ja(r_bytes = m.bytes) OR NOT ja(DBMS_LOB.GETLENGTH(r_inhalt) = m.bytes)
             OR NOT gleich(r_art, k_art) THEN
            dazu(a_roh, m.id || ' bytes ' || r_bytes || ', art ' || r_art);
          END IF;
          IF NOT gleich(ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(r_inhalt)), m.sha256) THEN
            dazu(a_rohsha, m.id);
          END IF;
          IF r_fehler IS NOT NULL THEN
            IF r_eig IS NOT NULL THEN
              dazu(a_xml_o, m.id || ' Fehler und XML');
            END IF;
          ELSIF r_eig IS NULL THEN
            dazu(a_xml_o, m.id || ' ohne XML');
          ELSIF r_art = 'BILD' THEN
            l_c := bild_xml_gueltig(r_eig);
            IF l_c = 'OK' THEN n_xml_b := n_xml_b + 1; ELSE dazu(a_xml_b, m.id || ': ' || l_c); END IF;
          ELSIF gleich(r_eig.getNamespace(), c_ns) THEN
            n_xml_o := n_xml_o + 1;
          ELSE
            dazu(a_xml_o, m.id || ' Namensraum ' || NVL(r_eig.getNamespace(), 'ohne'));
          END IF;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            dazu(a_roh, m.id || ' fehlt');
          WHEN OTHERS THEN
            dazu(a_roh, m.id || ': ' || SUBSTR(SQLERRM, 1, 100));
        END;

        -- PROTOKOLL: Schritte des letzten Laufs dieses Mediums
        BEGIN
          SELECT MAX(lauf_id) INTO l_lauf_m FROM ka_ladeprotokoll WHERE kennung = m.id;
          SELECT LISTAGG(schritt, ',') WITHIN GROUP (ORDER BY protokoll_id)
            INTO l_schritte
            FROM ka_ladeprotokoll
           WHERE kennung = m.id AND lauf_id = l_lauf_m;
          l_soll_sch := 'KOPF,LADEN,PRUEFSUMME,ANALYSE' ||
                        CASE WHEN k_art = 'VIDEO' AND k_status = 'ANALYSIERT' THEN ',STANDBILD' END ||
                        ',ROH,SPEICHERN';
          -- MODERN gibt es ab 8a, TEXT ab 7c, METADATEN ab 7b, MERKMALE ab 6b,
          -- VORSCHAU und ABLEITEN ab 5c; vorher geladene Medien haben sie nicht im Protokoll (nachgeholt) - Teile 99, 101 und 103 bis 105 pruefen sie
          IF NOT gleich(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(REPLACE(l_schritte, ',MODERN'), ',VOLL'),
                                                        ',VORSCHAU'), ',MERKMALE'), ',METADATEN'), ',TEXT'), ',ABLEITEN'), l_soll_sch) THEN
            dazu(a_schritte, m.id || ': ' || NVL(l_schritte, 'kein Protokoll'));
          END IF;
        EXCEPTION
          WHEN OTHERS THEN
            dazu(a_schritte, m.id || ': ' || SUBSTR(SQLERRM, 1, 100));
        END;
      END IF;
    END LOOP;

    -- ------------------------------------------------------------ Meldungen
    melde('KOPF', 'alle Medien des Manifests geladen', n_med > 0 AND n_da = n_med AND a_fehlt IS NULL,
          n_da || ' von ' || n_med || ' (ohne Pruefvarianten)' ||
          CASE WHEN a_fehlt IS NOT NULL THEN '; fehlen: ' || a_fehlt END);
    melde('KOPF', 'Kopfdaten wie im Manifest', n_da > 0 AND a_kopf IS NULL,
          NVL(a_kopf, n_da || ' Medien: Art, Titel, Sammlung, Ort, Datei, Datum, Schlagworte'));
    melde('STATUS', 'Status wie erwartet (Manifest)', n_da > 0 AND a_status IS NULL,
          NVL(a_status, n_analys || ' ANALYSIERT (' || n_warn || ' mit Warnung), ' || n_fehler || ' FEHLER'));
    melde('STATUS', 'FEHLER mit ORA-207xx in meldung', a_code IS NULL,
          NVL(a_code, n_fehler || ' Medien'));
    melde('INHALT', 'Laenge und SHA-256 wie im Manifest', n_inhalt = n_da AND a_inhalt IS NULL,
          NVL(a_inhalt, n_inhalt || ' Medien'));
    melde('INHALT', 'localData neu gerechnet = pruefsumme', n_da > 0 AND a_sha IS NULL,
          NVL(a_sha, n_da || ' Medien, SHA-256 in ' || l_dauer_sha || ' ms'));
    melde('INHALT', 'Quelle FILE ORD_DEMO_MEDIEN/<datei>, lokal', n_da > 0 AND a_quelle IS NULL,
          NVL(a_quelle, 'srcType FILE, srcLocation ' || c_dir || ', srcName = Datei, local 1'));
    melde('ATTRIBUT', 'BILD: Attribute wie im Manifest', a_attr_b IS NULL,
          NVL(a_attr_b, n_attr('BILD') || ' analysierte Bilder'));
    melde('ATTRIBUT', 'AUDIO: Attribute wie im Manifest', a_attr_a IS NULL,
          NVL(a_attr_a, n_attr('AUDIO') || ' analysierte Toene'));
    melde('ATTRIBUT', 'VIDEO: Attribute wie im Manifest', a_attr_v IS NULL,
          NVL(a_attr_v, n_attr('VIDEO') || ' analysierte Filme'));
    melde('ATTRIBUT', 'DOKUMENT: Attribute wie im Manifest', a_attr_d IS NULL,
          NVL(a_attr_d, n_attr('DOKUMENT') || ' analysierte Dokumente'));
    melde('ATTRIBUT', 'comments: ORDX-XML bei Ton, Film, Dokument', n_comm > 0 AND a_comm IS NULL,
          NVL(a_comm, n_comm || ' Medien mit comments im Namensraum ' || c_ns));
    melde('STANDBILD', 'Standbild = Bild 1, Groesse wie der Film', n_still > 0 AND a_still IS NULL,
          NVL(a_still, n_still || ' Standbilder bei ' || n_filme || ' Filmen (ohne die mit FEHLER)'));

    BEGIN
      SELECT COUNT(*) INTO l_n
        FROM ka_dubletten d
        JOIN ka_medium k ON k.medium_id = d.medium_id
       WHERE k.herkunft = 'MANIFEST';
      melde('DUBLETTE', 'Dubletten wie im Manifest (gleicher SHA)',
            a_dub IS NULL AND n_dub = l_soll_dub.COUNT AND l_n = l_soll_dub.COUNT
            AND l_soll_dub.COUNT > 0,
            NVL(a_dub, l_soll_dub.COUNT || ' erwartet, ' || l_n || ' in KA_DUBLETTEN: ' || l_dub_text));
    EXCEPTION
      WHEN OTHERS THEN
        melde('DUBLETTE', 'Dubletten wie im Manifest (gleicher SHA)', FALSE, SQLERRM);
    END;
    melde('DUBLETTE', 'meldung nennt das Original', a_dubmeld IS NULL,
          NVL(a_dubmeld, '"Dublette von ..." in allen ' || l_soll_dub.COUNT || ' Dubletten'));

    melde('ROH', 'KA_ROH: eine Zeile je Medium mit Inhalt', n_roh = n_da AND a_roh IS NULL,
          NVL(a_roh, n_roh || ' Zeilen, Laenge wie im Manifest'));
    melde('ROH', 'KA_ROH: Inhalt byte-gleich (SHA-256)', n_roh > 0 AND a_rohsha IS NULL,
          NVL(a_rohsha, n_roh || ' Inhalte'));
    melde('ROH', 'KA_ROH: Bild-XML gueltig nach Schema ordimage', n_xml_b > 0 AND a_xml_b IS NULL,
          NVL(a_xml_b, n_xml_b || ' Bilder gegen ' || c_ns_bild));
    melde('ROH', 'KA_ROH: ORDX-XML bei Ton, Film, Dokument', n_xml_o > 0 AND a_xml_o IS NULL,
          NVL(a_xml_o, n_xml_o || ' Medien im Namensraum ' || c_ns || '; bei Fehlern kein XML'));

    -- Abweichungen der relationalen Spur: nur ueber den Dateinamen erklaerbar?
    DECLARE
      l_mit   VARCHAR2(32767);
      l_ohne  VARCHAR2(32767);
      l_erkl  VARCHAR2(3000);
      l_offen VARCHAR2(3000);
      l_obj   BOOLEAN;
      l_rel   BOOLEAN;
      l_anz   PLS_INTEGER := 0;
    BEGIN
      FOR r IN (SELECT v.kennung, v.art, v.status, v.dateiname, v.objekt_format, v.objekt_mime,
                       v.roh_format, v.roh_mime, v.roh_fehler, v.abweichung, k.inhalt
                  FROM ka_roh_vergleich v
                  LEFT JOIN ka_roh k ON k.medium_id = v.medium_id
                 WHERE v.abweichung IS NOT NULL
                 ORDER BY v.kennung) LOOP
        l_anz := l_anz + 1;
        IF r.inhalt IS NULL THEN
          dazu(l_offen, r.kennung || ': ' || r.abweichung);
        ELSE
          l_mit  := ordx.ordx_format.analysieren(r.inhalt, r.dateiname, 'art=' || r.art);
          l_ohne := ordx.ordx_format.analysieren(r.inhalt, NULL, 'art=' || r.art);
          l_obj := CASE WHEN r.status = 'FEHLER' THEN gleich(feld(l_mit, 'status'), 'FEHLER')
                        ELSE gleich(feld(l_mit, 'format'), r.objekt_format)
                             AND gleich(feld(l_mit, 'mime'), r.objekt_mime) END;
          l_rel := CASE WHEN r.roh_fehler IS NOT NULL THEN gleich(feld(l_ohne, 'status'), 'FEHLER')
                        ELSE gleich(feld(l_ohne, 'format'), r.roh_format)
                             AND gleich(feld(l_ohne, 'mime'), r.roh_mime)
                             AND NOT gleich(feld(l_ohne, 'status'), 'FEHLER') END;
          IF l_obj AND l_rel THEN
            dazu(l_erkl, r.kennung || ' ' || r.abweichung || ' (mit Endung ' ||
                         NVL(feld(l_mit, 'format'), feld(l_mit, 'status')) || ', ohne ' ||
                         NVL(feld(l_ohne, 'format'), feld(l_ohne, 'status')) || ')');
          ELSE
            dazu(l_offen, r.kennung || ': ' || r.abweichung);
          END IF;
        END IF;
      END LOOP;
      melde('ROH', 'KA_ROH_VERGLEICH: Abweichung nur ueber Endung', l_offen IS NULL,
            CASE WHEN l_offen IS NOT NULL THEN 'nicht erklaert: ' || l_offen
                 WHEN l_anz = 0 THEN 'keine Abweichung'
                 ELSE l_anz || ' erklaert: ' || l_erkl END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('ROH', 'KA_ROH_VERGLEICH: Abweichung nur ueber Endung', FALSE, SQLERRM);
    END;

    -- ---------------------------------------------------------- PROTOKOLL
    melde('PROTOKOLL', 'Schritte je Medium im letzten Lauf', n_da > 0 AND a_schritte IS NULL,
          NVL(a_schritte, n_da || ' Medien: KOPF, LADEN, PRUEFSUMME, ANALYSE, (STANDBILD), (VORSCHAU), (MERKMALE), (METADATEN), (TEXT), ROH, SPEICHERN, (ABLEITEN), (MODERN)'));

    BEGIN
      SELECT COUNT(*), LISTAGG(kennung || ' (Lauf ' || lauf_id || ')', ', ') WITHIN GROUP (ORDER BY protokoll_id)
        INTO l_n, l_text
        FROM ka_ladeprotokoll
       WHERE code = 'ORA-22288';
      melde('PROTOKOLL', 'ORA-22288 beim Laden', CASE WHEN l_n = 0 THEN TRUE END,
            CASE WHEN l_n = 0 THEN 'nicht aufgetreten'
                 ELSE l_n || ' mal: ' || SUBSTR(l_text, 1, 200) END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('PROTOKOLL', 'ORA-22288 beim Laden', FALSE, SQLERRM);
    END;

    DECLARE
      l_l ka_ladelauf%ROWTYPE;
    BEGIN
      SELECT * INTO l_l
        FROM ka_ladelauf
       WHERE lauf_id = (SELECT MAX(lauf_id) FROM ka_ladelauf
                         WHERE status = 'FERTIG' AND filter IS NULL AND quelle = 'MANIFEST');
      melde('PROTOKOLL', 'KA_LADELAUF: Zahlen = Tabellen',
            ja(l_l.anzahl = n_med AND l_l.analysiert = n_analys AND l_l.mit_warnung = n_warn
               AND l_l.fehler = n_fehler AND l_l.dubletten = l_soll_dub.COUNT),
            'Lauf ' || l_l.lauf_id || ': ' || l_l.anzahl || ' Medien, ' || l_l.analysiert || ' ANALYSIERT (' ||
            l_l.mit_warnung || ' mit Warnung), ' || l_l.fehler || ' FEHLER, ' || l_l.dubletten ||
            ' Dubletten, ' || ROUND(l_l.dauer_ms / 1000, 1) || ' s, Tiefe ' || LOWER(l_l.tiefe));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        melde('PROTOKOLL', 'KA_LADELAUF: Zahlen = Tabellen', NULL,
              'kein vollstaendiger Lauf (nur Teilmengen geladen)');
      WHEN OTHERS THEN
        melde('PROTOKOLL', 'KA_LADELAUF: Zahlen = Tabellen', FALSE, SQLERRM);
    END;

    BEGIN
      SELECT COUNT(*), COUNT(lauf_id) INTO l_n, l_n2
        FROM ka_ladestand
       WHERE kennung IN (SELECT j.id
                           FROM JSON_TABLE(l_manifest, '$.medien[*]'
                                  COLUMNS (id       VARCHAR2(20) PATH '$.id',
                                           variante VARCHAR2(5)  PATH '$.variante')) j
                          WHERE NVL(j.variante, 'false') = 'false');
      melde('PROTOKOLL', 'KA_LADESTAND: jedes Medium mit Lauf', l_n = n_da AND l_n2 = n_da,
            l_n || ' Medien, ' || l_n2 || ' mit Lauf');
    EXCEPTION
      WHEN OTHERS THEN
        melde('PROTOKOLL', 'KA_LADESTAND: jedes Medium mit Lauf', FALSE, SQLERRM);
    END;

    -- ---------------------------------------------------------------- SICHT
    BEGIN
      SELECT COUNT(*), MAX(CASE WHEN kennung = 'F14' THEN dublette_von END)
        INTO l_n, l_text
        FROM ka_medium_uebersicht
       WHERE kennung IN (SELECT j.id
                           FROM JSON_TABLE(l_manifest, '$.medien[*]'
                                  COLUMNS (id       VARCHAR2(20) PATH '$.id',
                                           variante VARCHAR2(5)  PATH '$.variante')) j
                          WHERE NVL(j.variante, 'false') = 'false');
      melde('SICHT', 'KA_MEDIUM_UEBERSICHT: Kennung und Dublette',
            l_n = n_da AND (NOT l_soll_dub.EXISTS('F14') OR gleich(l_text, l_soll_dub('F14'))),
            l_n || ' Medien, F14 Dublette von ' || NVL(l_text, '-'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('SICHT', 'KA_MEDIUM_UEBERSICHT: Kennung und Dublette', FALSE, SQLERRM);
    END;
  END archiv_pruefen;

BEGIN
  l_t0 := SYSTIMESTAMP;

  -- ------------------------------------------------------------ ARCHIV
  BEGIN
    SELECT MAX(lauf_id) INTO l_lauf FROM ka_ladelauf WHERE status = 'FERTIG' AND quelle = 'MANIFEST';
    IF l_lauf IS NULL THEN
      melde('ARCHIV', 'Archiv geladen (letzter Lauf FERTIG)', NULL,
            'noch nicht geladen - erst @install/laden.sql, dann den Selbsttest erneut');
    ELSE
      SELECT 'Lauf ' || lauf_id || ' vom ' || TO_CHAR(gestartet_am, 'DD.MM.YYYY HH24:MI') || ', ' ||
             anzahl || ' Medien, Filter ' || NVL(filter, '(alle)') || ', Tiefe ' || LOWER(tiefe) ||
             ', Manifest ' || manifest_version || ', ORDX ' || ordx_version
        INTO l_text
        FROM ka_ladelauf
       WHERE lauf_id = l_lauf;
      -- spaeter abgebrochene Laeufe (Abbruch zwischen zwei Medien, ab 4d) sind
      -- kein Fehler des Archivs: geprueft wird jedes Medium mit seinem letzten Lauf
      SELECT COUNT(*) INTO l_n FROM ka_ladelauf WHERE status <> 'FERTIG' AND lauf_id > l_lauf;
      melde('ARCHIV', 'Archiv geladen (letzter Lauf FERTIG)', CASE WHEN l_n = 0 THEN TRUE END,
            l_text || CASE WHEN l_n > 0 THEN '; danach ' || l_n || ' Lauf/Laeufe nicht FERTIG' ||
                                             ' (abgebrochen; jedes Medium zaehlt mit seinem letzten Lauf)' END);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      melde('ARCHIV', 'Archiv geladen (letzter Lauf FERTIG)', FALSE, SQLERRM);
      l_lauf := NULL;
  END;

  IF l_lauf IS NOT NULL THEN
    BEGIN
      manifest_laden;
      archiv_pruefen;
    EXCEPTION
      WHEN OTHERS THEN
        melde('ARCHIV', 'Pruefung des Archivs', FALSE, SQLERRM);
    END;
  END IF;

  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 96 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
