-- ===========================================================================
-- ORD_DEMO - Stufe 7b / 33d: Paket KA_META (Metadaten ablegen und bearbeiten)
--
-- Legt die Metadaten jedes Mediums in KA_METADATEN ab - eine Zeile je Medium
-- wie Oracles Beispieltabelle photos - und laesst KA_RAUM daraus Position und
-- Spur rechnen. Beispiele (als ORD_DEMO):
--   SELECT ka_meta.lesen('B01') FROM dual;          -- neu lesen (schreibt fest)
--   EXEC ka_meta.nachholen                          -- fuer ein geladenes Archiv
--   SELECT ka_meta.xmp('B01') FROM dual;            -- geltendes XMP
--   DECLARE f NUMBER; BEGIN
--     f := ka_meta.xmp_setzen('B01', XMLTYPE('<xmpMetadata xmlns=...>...</xmpMetadata>'));
--   END;                                            -- eigene Fassung (Nummer f)
--   SELECT ka_meta.in_datei('B01') FROM dual;       -- als Ableitung METADATEN
--   EXEC ka_meta.xmp_verwerfen('B01')               -- Fassung und Ableitung weg
--
-- Was je Medium abgelegt wird (Bauplan 7b Nr. 2):
--   Bild      ORDIMAGE (ordImageAttributes aus den Attributen, nur bei
--             analysierten Bildern; ORDX_IMAGE.get_metadata), EXIF, IPTC, XMP
--             aus der Datei (ORDX_FORMAT.metadaten) - auch bei Fehlerfaellen,
--             deren Inhalt geladen ist
--   Ton, Film, Dokument   MEDIUM: das comments-XML (urn:ordx:medium:1)
-- Jedes Dokument wird vor dem Ablegen gegen sein Schema geprueft
-- (isSchemaValid); ein ungueltiges bleibt draussen und steht in BEFUNDE. Die
-- Spalten pruefen es noch einmal (CHECK XMLIsValid, binaer voll).
--
-- Bearbeitetes XMP (Bauplan 7b Nr. 3): xmp_setzen legt eine eigene Fassung in
-- XMP_BEARBEITET ab und zaehlt XMP_FASSUNG hoch; das XMP aus der Datei bleibt.
-- in_datei schreibt die Fassung mit ORDX (putMetadata) in eine Kopie des
-- Originals: Ableitung METADATEN in KA_ABLEITUNG (KA_ABLEITEN.metadaten). Sie
-- ist aktuell, solange Original und Fassung gleich bleiben. Nur JPEG, TIFF,
-- PNG und GIF tragen XMP.
--
-- Aktuell ist eine Zeile, solange die Pruefsumme des Originals und die erste
-- und zweite Stelle der ORDX-Version gleich sind; nachholen liest die anderen
-- und die fehlenden.
--
-- Fehler: ORA-20830 Medium gibt es nicht, 20831 Medium ohne Inhalt, 20832
-- XMP ungueltig, 20833 Medium kann kein XMP tragen, 20834 keine bearbeitete
-- Fassung. Fehler von ORDX kommen unveraendert als ORA-207xx durch.
--
-- AUTHID DEFINER wie KA_LADEN. anlegen und leeren schreiben nicht fest (fuer
-- KA_LADEN), alles andere schon.
-- ===========================================================================

PROMPT
PROMPT === 33d ORD_DEMO: Paket KA_META ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_meta AUTHID DEFINER AS

  -- Stand des Pakets: '7b'
  FUNCTION stand RETURN VARCHAR2;

  -- Metadaten eines Mediums neu lesen, Position und Spur neu; schreibt fest.
  -- Liefert die Meldung (mit Warnungen)
  FUNCTION lesen(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- Fuer ein schon geladenes Archiv: alle Medien mit Inhalt, deren Metadaten
  -- fehlen oder veraltet sind (p_alles TRUE: alle). Ein Fehler haelt den Lauf
  -- nicht an; Ausgabe per DBMS_OUTPUT
  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE);

  -- JA, wenn die Zeile in KA_METADATEN zum Original und zu ORDX passt, NEIN
  -- wenn nicht, NULL ohne Zeile
  FUNCTION aktuell(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- Das geltende XMP: die bearbeitete Fassung, sonst das aus der Datei
  FUNCTION xmp(p_kennung VARCHAR2) RETURN XMLTYPE;

  -- Neue Fassung des XMP (xmpMetadata nach Oracles Schema xmp). Liefert die
  -- Nummer der Fassung
  FUNCTION xmp_setzen(p_kennung VARCHAR2, p_xmp XMLTYPE) RETURN NUMBER;

  -- Fassung verwerfen, mit der Ableitung METADATEN (die Nummer zaehlt weiter)
  PROCEDURE xmp_verwerfen(p_kennung VARCHAR2);

  -- Die Fassung in eine Kopie des Originals schreiben: Ableitung METADATEN
  -- (ersetzt die vorige). Liefert die ABLEITUNG_ID
  FUNCTION in_datei(p_kennung VARCHAR2, p_bezeichnung VARCHAR2 DEFAULT NULL) RETURN NUMBER;

  -- ------------------------------------------------- fuer KA_LADEN
  -- Diese Aufrufe schreiben NICHT fest: sie gehoeren zur Transaktion des
  -- Mediums, das KA_LADEN gerade laedt.

  -- Metadaten lesen und ablegen, Position und Spur rechnen. p_pruefsumme:
  -- SHA-256 des Originals; p_meldung: Text fuer das Protokoll; p_warnung: was
  -- nicht abgelegt werden konnte (NULL = alles). Wirft nur Unerwartetes
  PROCEDURE anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2);

  -- Vor dem Ersetzen eines Mediums: Position und Spur weg, die gelesenen
  -- Metadaten auch; eine bearbeitete Fassung des XMP bleibt
  PROCEDURE leeren(p_medium_id NUMBER);

END ka_meta;
/

CREATE OR REPLACE PACKAGE BODY ka_meta AS

  c_ordimage CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/ordimage';
  c_exif     CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/exif';
  c_iptc     CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/iptc';
  c_xmp      CONSTANT VARCHAR2(100) := 'http://xmlns.oracle.com/ord/meta/xmp';
  c_medium   CONSTANT VARCHAR2(100) := 'http://xmlns.ordx.local/medium-1.xsd';
  c_zeile    CONSTANT VARCHAR2(1)   := CHR(10);

  TYPE t_medium IS RECORD (
    medium_id  NUMBER,
    kennung    VARCHAR2(20),
    art        VARCHAR2(10),
    status     VARCHAR2(12),
    pruefsumme VARCHAR2(64));

  -- --------------------------------------------------------------- Hilfen

  FUNCTION kurz(p_text VARCHAR2, p_bytes PLS_INTEGER DEFAULT 4000) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTRB(p_text, 1, p_bytes);
  END kurz;

  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2, p_trenner VARCHAR2 DEFAULT c_zeile) IS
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

  PROCEDURE frei(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  EXCEPTION
    WHEN OTHERS THEN
      p_lob := NULL;
  END frei;

  -- erste und zweite Stelle einer Version
  FUNCTION stellen(p_version VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_SUBSTR(p_version, '^[0-9]+[.][0-9]+');
  END stellen;

  FUNCTION medium_von(p_kennung VARCHAR2) RETURN t_medium IS
    m t_medium;
  BEGIN
    SELECT k.medium_id, k.kennung, k.art, k.status, k.pruefsumme
      INTO m
      FROM ka_medium k
     WHERE k.kennung = UPPER(TRIM(p_kennung))
       FOR UPDATE;
    RETURN m;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20830, 'KA_META: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
  END medium_von;

  -- eigenstaendiges Dokument (ein Knoten aus XMLTABLE ist keines: isSchemaValid
  -- liefert fuer ihn 0, Stufe 7a)
  FUNCTION dokument(p_x XMLTYPE) RETURN XMLTYPE IS
    l_c CLOB;
    l_d XMLTYPE;
  BEGIN
    l_c := p_x.getClobVal();
    l_d := XMLTYPE(l_c);
    frei(l_c);
    RETURN l_d;
  END dokument;

  -- gueltig nach seinem Schema? Sonst Befund und Warnung
  FUNCTION gueltig(p_doc XMLTYPE, p_url VARCHAR2, p_element VARCHAR2,
                   p_befunde IN OUT NOCOPY VARCHAR2, p_warnung IN OUT NOCOPY VARCHAR2) RETURN BOOLEAN IS
    l_text VARCHAR2(1000);
  BEGIN
    IF p_doc.isSchemaValid(p_url, p_element) = 1 THEN
      RETURN TRUE;
    END IF;
    l_text := p_element || ' nicht gueltig nach ' || p_url || ' - nicht abgelegt';
    dazu(p_befunde, l_text);
    dazu(p_warnung, l_text, '; ');
    RETURN FALSE;
  EXCEPTION
    WHEN OTHERS THEN
      l_text := p_element || ' nicht pruefbar (' || SUBSTR(SQLERRM, 1, 200) || ') - nicht abgelegt';
      dazu(p_befunde, l_text);
      dazu(p_warnung, l_text, '; ');
      RETURN FALSE;
  END gueltig;

  -- Befunde aus einem Ergebnis von ORDX als Zeilen "ORDX-0810: Text"
  PROCEDURE befunde_aus(p_json VARCHAR2, p_befunde IN OUT NOCOPY VARCHAR2) IS
    l_o   JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
    l_bef JSON_ARRAY_T;
    l_b   JSON_OBJECT_T;
  BEGIN
    l_bef := l_o.get_array('befunde');
    IF l_bef IS NOT NULL THEN
      FOR i IN 0 .. l_bef.get_size() - 1 LOOP
        l_b := TREAT(l_bef.get(i) AS JSON_OBJECT_T);
        dazu(p_befunde, l_b.get_string('code') || ': ' || l_b.get_string('text'));
      END LOOP;
    END IF;
    IF ordx.ordx_fehler.status(p_json) = 'FEHLER' AND l_o.has('fehlertext') THEN
      dazu(p_befunde, 'ORDX: ' || l_o.get_string('fehlertext'));
    END IF;
  END befunde_aus;

  -- ---------------------------------------------------------------- anlegen

  PROCEDURE leeren(p_medium_id NUMBER) IS
  BEGIN
    ka_raum.leeren(p_medium_id);
    DELETE FROM ka_metadaten WHERE medium_id = p_medium_id AND bearbeitet_am IS NULL;
    UPDATE ka_metadaten
       SET ordimage   = NULL,
           exif       = NULL,
           iptc       = NULL,
           xmp        = NULL,
           medium     = NULL,
           arten      = NULL,
           dokumente  = 0,
           befunde    = 'Inhalt fehlt seit dem letzten Laden',
           pruefsumme = NULL
     WHERE medium_id = p_medium_id;
  END leeren;

  PROCEDURE anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2) IS
    l_art      VARCHAR2(10);
    l_datei    VARCHAR2(400);
    l_lob      BLOB;
    l_bild     ORDSYS.ORDImage;
    l_comments CLOB;
    l_xml      CLOB;
    l_json     VARCHAR2(32767);
    l_folge    SYS.XMLSequenceType;
    l_doc      XMLTYPE;
    l_ordimage XMLTYPE;
    l_exif     XMLTYPE;
    l_iptc     XMLTYPE;
    l_xmp      XMLTYPE;
    l_medium   XMLTYPE;
    l_arten    VARCHAR2(200);
    l_dok      PLS_INTEGER := 0;
    l_befunde  VARCHAR2(4000);
    l_raum     VARCHAR2(4000);
    l_raum_w   VARCHAR2(4000);
    l_m        VARCHAR2(32767);
    l_ms       NUMBER;
    l_version  VARCHAR2(20) := kurz(ordx.ordx_info.version, 20);
    l_t0       TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    SAVEPOINT ka_meta_anlegen;
    BEGIN
      SELECT k.art, k.dateiname INTO l_art, l_datei FROM ka_medium k WHERE k.medium_id = p_medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20830, 'KA_META: Medium ' || p_medium_id || ' gibt es nicht');
    END;
    l_datei := SUBSTR(l_datei, INSTR(l_datei, '/', -1) + 1);

    -- Inhalt (und bei Ton, Film, Dokument das comments-XML)
    BEGIN
      IF l_art = 'BILD' THEN
        SELECT b.bild INTO l_bild FROM ka_bild b WHERE b.medium_id = p_medium_id;
        l_lob := l_bild.source.localData;
      ELSIF l_art = 'AUDIO' THEN
        SELECT a.audio.source.localData, a.audio.comments INTO l_lob, l_comments
          FROM ka_audio a WHERE a.medium_id = p_medium_id;
      ELSIF l_art = 'VIDEO' THEN
        SELECT v.video.source.localData, v.video.comments INTO l_lob, l_comments
          FROM ka_video v WHERE v.medium_id = p_medium_id;
      ELSE
        SELECT d.dokument.source.localData, d.dokument.comments INTO l_lob, l_comments
          FROM ka_dokument d WHERE d.medium_id = p_medium_id;
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_lob := NULL;
    END;
    IF l_lob IS NULL THEN
      -- keine Detailzeile (Laden abgebrochen); eine leere Datei bekommt ihre Zeile
      leeren(p_medium_id);
      p_meldung := 'kein Inhalt - keine Metadaten';
      RETURN;
    END IF;

    IF l_art = 'BILD' THEN
      -- EXIF, IPTC, XMP aus der Datei; wirft nicht
      l_json := ordx.ordx_format.metadaten(l_lob, l_datei, 'ALL', l_xml);
      befunde_aus(l_json, l_befunde);
      IF ordx.ordx_fehler.status(l_json) <> 'FEHLER' THEN
        l_arten := kurz(ordx.ordx_format.wert(l_json, 'metadaten'), 200);
      END IF;
      IF l_xml IS NOT NULL AND DBMS_LOB.GETLENGTH(l_xml) > 0 THEN
        FOR d IN (SELECT x.dok, x.name
                    FROM XMLTABLE('/metadaten/*' PASSING XMLTYPE(l_xml)
                           COLUMNS dok  XMLTYPE      PATH '.',
                                   name VARCHAR2(40) PATH 'local-name(.)') x) LOOP
          l_doc := dokument(d.dok);
          IF d.name = 'exifMetadata' THEN
            IF gueltig(l_doc, c_exif, d.name, l_befunde, p_warnung) THEN
              l_exif := l_doc;
            END IF;
          ELSIF d.name = 'iptcMetadata' THEN
            IF gueltig(l_doc, c_iptc, d.name, l_befunde, p_warnung) THEN
              l_iptc := l_doc;
            END IF;
          ELSIF d.name = 'xmpMetadata' THEN
            IF gueltig(l_doc, c_xmp, d.name, l_befunde, p_warnung) THEN
              l_xmp := l_doc;
            END IF;
          ELSE
            dazu(l_befunde, 'unbekanntes Dokument ' || d.name || ' - nicht abgelegt');
          END IF;
        END LOOP;
      END IF;
      frei(l_xml);
      -- ordImageAttributes nur, wenn ORDX das Bild analysiert hat (Attribute)
      IF l_bild.fileFormat IS NOT NULL THEN
        BEGIN
          l_folge := ordx.ordx_image.get_metadata(l_bild, 'ORDIMAGE');
          IF l_folge.COUNT > 0 THEN
            l_doc := dokument(l_folge(1));
            IF gueltig(l_doc, c_ordimage, 'ordImageAttributes', l_befunde, p_warnung) THEN
              l_ordimage := l_doc;
            END IF;
          END IF;
        EXCEPTION
          WHEN OTHERS THEN
            dazu(l_befunde, 'ordImageAttributes: ' || SUBSTR(SQLERRM, 1, 300));
            dazu(p_warnung, 'ordImageAttributes: ' || SUBSTR(SQLERRM, 1, 300), '; ');
        END;
      END IF;
    ELSIF l_comments IS NOT NULL AND DBMS_LOB.GETLENGTH(l_comments) > 0 THEN
      BEGIN
        l_doc := XMLTYPE(l_comments);
        IF gueltig(l_doc, c_medium, 'medium', l_befunde, p_warnung) THEN
          l_medium := l_doc;
          SELECT XMLCAST(XMLQUERY('declare default element namespace "urn:ordx:medium:1";
                                   substring(string-join(distinct-values(/medium/metadaten/@quelle), ", "), 1, 200)'
                                  PASSING l_doc RETURNING CONTENT) AS VARCHAR2(800))
            INTO l_arten
            FROM dual;
          l_arten := kurz(l_arten, 200);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          dazu(l_befunde, 'comments ist kein XML: ' || SUBSTR(SQLERRM, 1, 300));
          dazu(p_warnung, 'comments ist kein XML', '; ');
      END;
    ELSE
      dazu(l_befunde, 'ohne comments (nicht analysiert)');
    END IF;

    l_dok := CASE WHEN l_ordimage IS NOT NULL THEN 1 ELSE 0 END + CASE WHEN l_exif IS NOT NULL THEN 1 ELSE 0 END
           + CASE WHEN l_iptc IS NOT NULL THEN 1 ELSE 0 END + CASE WHEN l_xmp IS NOT NULL THEN 1 ELSE 0 END
           + CASE WHEN l_medium IS NOT NULL THEN 1 ELSE 0 END;

    l_ms := ms_seit(l_t0);   -- private Funktionen nicht in SQL (PLS-00231)
    UPDATE ka_metadaten
       SET ordimage     = l_ordimage,
           exif         = l_exif,
           iptc         = l_iptc,
           xmp          = l_xmp,
           medium       = l_medium,
           arten        = l_arten,
           dokumente    = l_dok,
           befunde      = l_befunde,
           pruefsumme   = p_pruefsumme,
           ordx_version = l_version,
           dauer_ms     = l_ms,
           gelesen_am   = SYSDATE
     WHERE medium_id = p_medium_id;
    IF SQL%ROWCOUNT = 0 THEN
      INSERT INTO ka_metadaten (medium_id, ordimage, exif, iptc, xmp, medium, arten, dokumente, befunde,
                                pruefsumme, ordx_version, dauer_ms)
      VALUES (p_medium_id, l_ordimage, l_exif, l_iptc, l_xmp, l_medium, l_arten, l_dok, l_befunde,
              p_pruefsumme, l_version, l_ms);
    END IF;

    -- Position und, bei GPX, die Spur
    ka_raum.position_rechnen(p_medium_id, l_raum, l_raum_w);
    dazu(p_warnung, l_raum_w, '; ');
    l_m := NVL(l_arten, CASE WHEN l_medium IS NOT NULL THEN 'comments-XML' ELSE 'keine Metadaten' END) ||
           ' (' || l_dok || CASE WHEN l_dok = 1 THEN ' Dokument' ELSE ' Dokumente' END || ')';
    IF l_raum LIKE 'Position%' THEN
      l_m := l_m || ', ' || l_raum;
    END IF;
    IF ka_raum.ist_gpx(p_medium_id) THEN
      ka_raum.spur_lesen(p_medium_id, l_raum, l_raum_w);
      l_m := l_m || ', ' || l_raum;
      dazu(p_warnung, l_raum_w, '; ');
    END IF;
    IF l_befunde IS NOT NULL THEN
      l_m := l_m || '; ' || REPLACE(l_befunde, c_zeile, '; ');
    END IF;
    p_meldung := kurz(l_m, 2000);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_xml);
      ROLLBACK TO SAVEPOINT ka_meta_anlegen;
      RAISE;
  END anlegen;

  -- ----------------------------------------------------- lesen, nachholen

  FUNCTION lesen(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    m         t_medium;
    l_meldung VARCHAR2(4000);
    l_warnung VARCHAR2(4000);
  BEGIN
    m := medium_von(p_kennung);
    anlegen(m.medium_id, m.pruefsumme, l_meldung, l_warnung);
    COMMIT;
    RETURN kurz(l_meldung || CASE WHEN l_warnung IS NOT NULL THEN ' - WARNUNG: ' || l_warnung END, 4000);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END lesen;

  FUNCTION aktuell(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_ja      VARCHAR2(4);
    l_stellen VARCHAR2(20) := stellen(ordx.ordx_info.version);
  BEGIN
    SELECT CASE WHEN x.pruefsumme = k.pruefsumme
                 AND REGEXP_SUBSTR(x.ordx_version, '^[0-9]+[.][0-9]+') = l_stellen THEN 'JA' ELSE 'NEIN' END
      INTO l_ja
      FROM ka_medium k JOIN ka_metadaten x ON x.medium_id = k.medium_id
     WHERE k.kennung = UPPER(TRIM(p_kennung));
    RETURN l_ja;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END aktuell;

  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE) IS
    TYPE t_ids IS TABLE OF NUMBER;
    l_ids      t_ids;
    l_alles    PLS_INTEGER := CASE WHEN NVL(p_alles, FALSE) THEN 1 ELSE 0 END;
    l_stellen  VARCHAR2(20) := stellen(ordx.ordx_info.version);
    l_kennung  VARCHAR2(20);
    l_meldung  VARCHAR2(4000);
    l_warnung  VARCHAR2(4000);
    l_gelesen  PLS_INTEGER := 0;
    l_warn     PLS_INTEGER := 0;
    l_fehler   PLS_INTEGER := 0;
    l_inhalt   PLS_INTEGER;
    l_dok      NUMBER;
    l_pos      NUMBER;
    l_spur     NUMBER;
    l_t0       TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    SELECT k.medium_id BULK COLLECT INTO l_ids
      FROM ka_medium k
      LEFT JOIN ka_metadaten x ON x.medium_id = k.medium_id
     WHERE k.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER')
       AND (l_alles = 1 OR x.medium_id IS NULL OR x.pruefsumme IS NULL
            OR x.pruefsumme <> NVL(k.pruefsumme, '-')
            OR NVL(REGEXP_SUBSTR(x.ordx_version, '^[0-9]+[.][0-9]+'), '-') <> l_stellen)
     ORDER BY k.kennung;
    SELECT COUNT(*) INTO l_inhalt FROM ka_medium k WHERE k.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER');
    FOR i IN 1 .. l_ids.COUNT LOOP
      BEGIN
        SELECT k.kennung INTO l_kennung FROM ka_medium k WHERE k.medium_id = l_ids(i);
        l_meldung := lesen(l_kennung);
        l_gelesen := l_gelesen + 1;
        IF INSTR(l_meldung, ' - WARNUNG: ') > 0 THEN
          l_warn := l_warn + 1;
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD(l_kennung, 9) || 'METADATEN ' || SUBSTR(l_meldung, 1, 200));
      EXCEPTION
        WHEN OTHERS THEN
          ROLLBACK;
          l_fehler := l_fehler + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(NVL(l_kennung, TO_CHAR(l_ids(i))), 9) || 'FEHLER    ' || SUBSTR(SQLERRM, 1, 300));
      END;
    END LOOP;
    SELECT NVL(SUM(dokumente), 0) INTO l_dok FROM ka_metadaten;
    SELECT COUNT(*) INTO l_pos FROM ka_position;
    SELECT COUNT(*) INTO l_spur FROM ka_spur;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Metadaten: ' || l_gelesen || ' gelesen (' || l_warn || ' mit Warnung), ' ||
                         (l_inhalt - l_ids.COUNT) || ' waren aktuell   Fehler: ' || l_fehler ||
                         '   Archiv: ' || l_dok || ' Dokumente, ' || l_pos || ' Positionen, ' || l_spur ||
                         ' Spuren   Dauer: ' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s');
  END nachholen;

  -- ------------------------------------------------------------------ XMP

  FUNCTION xmp(p_kennung VARCHAR2) RETURN XMLTYPE IS
    l_orig XMLTYPE;
    l_bear XMLTYPE;
  BEGIN
    SELECT x.xmp, x.xmp_bearbeitet INTO l_orig, l_bear
      FROM ka_metadaten x JOIN ka_medium k ON k.medium_id = x.medium_id
     WHERE k.kennung = UPPER(TRIM(p_kennung));
    RETURN CASE WHEN l_bear IS NOT NULL THEN l_bear ELSE l_orig END;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END xmp;

  FUNCTION xmp_setzen(p_kennung VARCHAR2, p_xmp XMLTYPE) RETURN NUMBER IS
    m         t_medium;
    l_format  VARCHAR2(4000);
    l_doc     XMLTYPE;
    l_n       PLS_INTEGER;
    l_fassung NUMBER;
    l_meldung VARCHAR2(4000);
    l_warnung VARCHAR2(4000);
  BEGIN
    SAVEPOINT ka_meta_xmp;
    m := medium_von(p_kennung);
    IF m.art <> 'BILD' THEN
      RAISE_APPLICATION_ERROR(-20833, 'KA_META: ' || m.kennung || ' ist kein Bild (Art ' || m.art ||
                                      ') - XMP schreibt ORDX nur in Bilder');
    END IF;
    BEGIN
      SELECT b.bild.fileFormat INTO l_format FROM ka_bild b WHERE b.medium_id = m.medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_format := NULL;
    END;
    IF m.status <> 'ANALYSIERT' OR NVL(l_format, '-') NOT IN ('JFIF', 'TIFF', 'PNGF', 'GIFF') THEN
      RAISE_APPLICATION_ERROR(-20833, 'KA_META: ' || m.kennung || ' (' || NVL(l_format, m.status) ||
                                      ') kann kein XMP tragen - nur analysierte JPEG, TIFF, PNG und GIF');
    END IF;
    IF p_xmp IS NULL THEN
      RAISE_APPLICATION_ERROR(-20832, 'KA_META: kein XMP angegeben');
    END IF;
    l_doc := dokument(p_xmp);
    IF l_doc.getRootElement() <> 'xmpMetadata' OR NVL(l_doc.getNamespace(), '-') <> c_xmp THEN
      RAISE_APPLICATION_ERROR(-20832, 'KA_META: ' || NVL(l_doc.getRootElement(), '?') || ' ist kein xmpMetadata' ||
                                      ' im Namensraum ' || c_xmp);
    END IF;
    IF l_doc.isSchemaValid(c_xmp, 'xmpMetadata') <> 1 THEN
      RAISE_APPLICATION_ERROR(-20832, 'KA_META: das XMP ist nicht gueltig nach Oracles Schema xmp' ||
                                      ' (genau ein rdf:RDF in xmpMetadata)');
    END IF;
    SELECT COUNT(*) INTO l_n FROM ka_metadaten WHERE medium_id = m.medium_id;
    IF l_n = 0 THEN
      anlegen(m.medium_id, m.pruefsumme, l_meldung, l_warnung);
    END IF;
    UPDATE ka_metadaten
       SET xmp_bearbeitet = l_doc,
           xmp_fassung    = xmp_fassung + 1,
           bearbeitet_von = USER,
           bearbeitet_am  = SYSDATE
     WHERE medium_id = m.medium_id
    RETURNING xmp_fassung INTO l_fassung;
    COMMIT;
    RETURN l_fassung;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SAVEPOINT ka_meta_xmp;
      RAISE;
  END xmp_setzen;

  PROCEDURE xmp_verwerfen(p_kennung VARCHAR2) IS
    m t_medium;
  BEGIN
    m := medium_von(p_kennung);
    UPDATE ka_metadaten
       SET xmp_bearbeitet = NULL,
           bearbeitet_von = NULL,
           bearbeitet_am  = NULL
     WHERE medium_id = m.medium_id;
    DELETE FROM ka_ableitung WHERE medium_id = m.medium_id AND art = 'METADATEN';
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END xmp_verwerfen;

  FUNCTION in_datei(p_kennung VARCHAR2, p_bezeichnung VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM ka_metadaten x JOIN ka_medium k ON k.medium_id = x.medium_id
     WHERE k.kennung = UPPER(TRIM(p_kennung)) AND x.bearbeitet_am IS NOT NULL;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20834, 'KA_META: ' || UPPER(TRIM(p_kennung)) || ' hat keine bearbeitete Fassung' ||
                                      ' des XMP (ka_meta.xmp_setzen)');
    END IF;
    RETURN ka_ableiten.metadaten(p_kennung, p_bezeichnung);
  END in_datei;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '7b';
  END stand;

END ka_meta;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
