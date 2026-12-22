-- ===========================================================================
-- ORD_DEMO - Stufe 5c / 33a: Paket KA_ABLEITEN (Ableitungsbaum), Stand 7b
--
-- Rechnet Bilder des Kuestenarchivs mit der Bildwerkstatt von ORDX und haelt
-- in KA_ABLEITUNG fest, woraus und womit. Aufruf als ORD_DEMO:
--
--   DECLARE
--     l_id NUMBER;
--   BEGIN
--     l_id := ka_ableiten.ableiten('B05', 'maxScale=400 400 fileFormat=PNGF', 'Klein als PNG');
--     l_id := ka_ableiten.wasserzeichen_text('B05', 'Dahmeshoeved', 'position=topleft', p_eltern => l_id);
--   END;
--   EXEC ka_ableiten.nachholen                   -- Vorschaubilder und Demo
--                                                -- fuer ein geladenes Archiv
--   SELECT LPAD(' ', 2 * ebene) || bezeichnung, rechenweg, aktuell
--     FROM ka_ableitungsbaum ORDER BY folge
--
-- Woher die Ableitungen kommen (HERKUNFT):
--   LADER  Vorschaubild je Bild und Film (hoechstens 160 Pixel Kante, kleinere
--          Bilder werden nicht vergroessert; JPEG, bei Transparenz PNG mit
--          Alphakanal), bei Filmen darueber das Standbild. KA_LADEN ruft dafuer
--          vorschau_anlegen im Schritt VORSCHAU
--   DEMO   Rezepte aus media/ableitungen.json (schreibt der Rezeptlauf der
--          Engine, NetBeans ORDX_Engine, Run), Schritt ABLEITEN von KA_LADEN
--   EIGEN  ableiten, wasserzeichen_text, wasserzeichen_bild; ab 7b metadaten:
--          das Original mit der bearbeiteten Fassung des XMP (KA_META,
--          Spalte KA_METADATEN.XMP_BEARBEITET), Art METADATEN - je Medium
--          hoechstens eine, aktuell solange Original und Fassung gleich sind
--
-- Neu laden: Vorschau, Standbild und Demo werden in ihrer Zeile neu
-- gerechnet (die ABLEITUNG_ID bleibt), eigene Ableitungen bleiben stehen. Hat
-- sich das Original geaendert, zeigt KA_ABLEITUNGSBAUM sie mit AKTUELL = NEIN;
-- erneuern rechnet sie neu.
--
-- LOB-Muster wie KA_LADEN: Die Zeile bekommt EMPTY_BLOB(), der Inhalt kommt
-- mit SELECT ... FOR UPDATE und DBMS_LOB.COPY hinein. Der temporaere BLOB aus
-- ORDX liegt nie in einem Objekt und wird danach freigegeben.
--
-- Fehler: ORA-20810 Medium gibt es nicht, 20811 kein (lesbares) Bild, 20812
-- Ableitung gibt es nicht oder gehoert zu einem anderen Medium, 20813 Angabe
-- fehlt (ab 7b auch: keine bearbeitete Fassung des XMP), 20814
-- media/ableitungen.json nicht lesbar, 20815 Rezept nicht
-- rechenbar, 20816 Vorschau und Standbild gehoeren dem Lader, 20817
-- Wasserzeichenbild fehlt. Fehler der Werkstatt kommen unveraendert als
-- ORA-207xx durch (z. B. ORA-20707 bei einem ungueltigen Befehl).
--
-- AUTHID DEFINER wie KA_LADEN. Was nicht ausdruecklich anders beschrieben
-- ist, schreibt fest (COMMIT).
-- ===========================================================================

PROMPT
PROMPT === 33a ORD_DEMO: Paket KA_ABLEITEN ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_ableiten AUTHID DEFINER AS

  -- Stand des Pakets: '7b' (vorher '5c')
  FUNCTION stand RETURN VARCHAR2;

  -- Neue Ableitung mit einem Befehl der Process-Sprache. p_eltern: Ableitung
  -- desselben Mediums, NULL = das Original (bei Filmen das Standbild).
  -- Liefert die ABLEITUNG_ID.
  FUNCTION ableiten(p_kennung     VARCHAR2,
                    p_befehl      VARCHAR2,
                    p_bezeichnung VARCHAR2 DEFAULT NULL,
                    p_eltern      NUMBER   DEFAULT NULL) RETURN NUMBER;

  -- Neue Ableitung mit Text-Wasserzeichen. p_eigenschaften: name=wert je
  -- Zeile (CHR(10)), Namen nach Oracles Tabelle D-2
  FUNCTION wasserzeichen_text(p_kennung       VARCHAR2,
                              p_text          VARCHAR2,
                              p_eigenschaften VARCHAR2 DEFAULT NULL,
                              p_bezeichnung   VARCHAR2 DEFAULT NULL,
                              p_eltern        NUMBER   DEFAULT NULL) RETURN NUMBER;

  -- Neue Ableitung mit dem Bild eines Mediums (p_bild) als Wasserzeichen
  FUNCTION wasserzeichen_bild(p_kennung       VARCHAR2,
                              p_bild          VARCHAR2,
                              p_eigenschaften VARCHAR2 DEFAULT NULL,
                              p_bezeichnung   VARCHAR2 DEFAULT NULL,
                              p_eltern        NUMBER   DEFAULT NULL) RETURN NUMBER;

  -- ab 7b: das Original eines Bildes mit der bearbeiteten Fassung seines XMP
  -- (KA_META.xmp_setzen) als Ableitung METADATEN; ersetzt die vorige. ORDX
  -- schreibt das XMP (putMetadata), alles andere der Datei bleibt. Liefert die
  -- ABLEITUNG_ID; ohne Fassung ORA-20813
  FUNCTION metadaten(p_kennung VARCHAR2, p_bezeichnung VARCHAR2 DEFAULT NULL) RETURN NUMBER;

  -- Rechnet eine Ableitung und alles neu, was darunter veraltet ist; ohne
  -- Angabe alle veralteten. Liefert die Zahl der neu gerechneten. Ohne Angabe
  -- wirft ein einzelner Fehler nicht, er steht in DBMS_OUTPUT.
  FUNCTION erneuern(p_ableitung_id NUMBER DEFAULT NULL) RETURN NUMBER;

  -- Entfernt eine Ableitung mit ihrem Teilbaum (nicht Vorschau und Standbild,
  -- ORA-20816). Eine Demo-Ableitung kommt mit dem naechsten Lauf wieder.
  PROCEDURE entfernen(p_ableitung_id NUMBER);

  -- Inhalt einer Ableitung, wo immer er liegt (LOB der Tabelle, nur lesen)
  FUNCTION inhalt(p_ableitung_id NUMBER) RETURN BLOB;

  -- Fuer ein schon geladenes Archiv: fehlende oder veraltete Vorschaubilder
  -- (p_alles TRUE: alle) und die Demo-Ableitungen. Fehler einzelner Medien
  -- stehen in DBMS_OUTPUT und halten den Lauf nicht an.
  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE);

  -- ------------------------------------------------- fuer KA_LADEN
  -- Diese Aufrufe schreiben NICHT fest: sie gehoeren zur Transaktion des
  -- Mediums, das KA_LADEN gerade laedt.

  -- Vorschaubild eines Mediums (bei Filmen auch die Zeile des Standbilds).
  -- p_pruefsumme: SHA-256 des Originals, die beim Laden noch nicht im
  -- Kopfsatz steht. p_meldung: Text fuer das Protokoll. Wirft bei Fehlern.
  PROCEDURE vorschau_anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2);

  -- Vor dem Ersetzen eines Mediums: Vorschau und Standbild gelten als leer
  PROCEDURE lader_leeren(p_medium_id NUMBER);

  -- Nach dem Laden: Zeilen von Vorschau und Standbild, die leer geblieben
  -- sind, entfernen - ausser es haengen eigene Ableitungen daran
  PROCEDURE lader_aufraeumen(p_medium_id NUMBER);

  -- Kennungen mit Rezepten, kommagetrennt in der Reihenfolge der Rezepte;
  -- liest media/ableitungen.json (ORA-20814)
  FUNCTION demo_medien RETURN VARCHAR2;

  -- Demo-Ableitungen eines Mediums nach den zuletzt gelesenen Rezepten.
  -- Schreibt fest und wirft nicht: p_anzahl gerechnete, p_meldung was
  -- entstand, p_fehler was nicht ging (NULL = alles in Ordnung).
  PROCEDURE demo(p_kennung VARCHAR2, p_anzahl OUT NUMBER, p_meldung OUT VARCHAR2, p_fehler OUT VARCHAR2);

END ka_ableiten;
/

CREATE OR REPLACE PACKAGE BODY ka_ableiten AS

  c_dir       CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';
  c_rezepte   CONSTANT VARCHAR2(30) := 'ableitungen.json';
  c_kante     CONSTANT PLS_INTEGER  := 160;    -- wie KANTE im Rezeptlauf der Engine
  c_zeile     CONSTANT VARCHAR2(1)  := CHR(10);

  -- Ablagen, wie sie in KA_ABLEITUNG.ABLAGE stehen
  c_hier      CONSTANT VARCHAR2(20) := 'KA_ABLEITUNG';
  c_vorschau  CONSTANT VARCHAR2(20) := 'KA_BILD.VORSCHAU';
  c_standbild CONSTANT VARCHAR2(20) := 'KA_VIDEO.STANDBILD';

  g_rezepte   CLOB;          -- media/ableitungen.json, von demo_medien gelesen

  -- Ein Medium des Archivs (Kopfsatz)
  TYPE t_medium IS RECORD (
    medium_id  NUMBER,
    kennung    VARCHAR2(20),
    art        VARCHAR2(10),
    status     VARCHAR2(12),
    pruefsumme VARCHAR2(64),
    dateiname  VARCHAR2(400));

  -- Das Bild, aus dem gerechnet wird
  TYPE t_quelle IS RECORD (
    eltern_id  NUMBER,
    inhalt     BLOB,
    name       VARCHAR2(400),
    pruefsumme VARCHAR2(64),
    breite     NUMBER,
    hoehe      NUMBER);

  -- Was gerechnet werden soll: Befehl, Text- oder Bild-Wasserzeichen, ab 7b
  -- bearbeitetes XMP (Art METADATEN, dafuer MEDIUM_ID)
  TYPE t_auftrag IS RECORD (
    medium_id     NUMBER,
    art           VARCHAR2(13),
    bezeichnung   VARCHAR2(200),
    herkunft      VARCHAR2(6),
    rezept        VARCHAR2(10),
    befehl        VARCHAR2(4000),
    wz_text       VARCHAR2(1000),
    wz_medium_id  NUMBER,
    eigenschaften VARCHAR2(4000),
    ablage        VARCHAR2(20));

  -- Ergebnis der Werkstatt mit den Attributen fuer ORDImage
  TYPE t_ergebnis IS RECORD (
    inhalt        BLOB,
    hoehe         NUMBER,
    breite        NUMBER,
    bytes         NUMBER,
    format        VARCHAR2(4000),
    inhaltsformat VARCHAR2(4000),
    kompression   VARCHAR2(4000),
    mime          VARCHAR2(4000),
    befehl        VARCHAR2(4000),
    hinweise      VARCHAR2(4000),
    logging       VARCHAR2(4000),
    wz_pruefsumme VARCHAR2(64),
    fassung       NUMBER,
    dauer_ms      NUMBER);

  TYPE t_ids IS TABLE OF NUMBER INDEX BY VARCHAR2(30);
  TYPE t_zahlen IS TABLE OF NUMBER;

  -- Rezepte eines Mediums (NULL: alle) in der Reihenfolge der Datei
  CURSOR c_rezept(p_json CLOB, p_kennung VARCHAR2) IS
    SELECT j.nr, j.id, j.kennung, j.eltern, j.art, j.bezeichnung, j.befehl, j.w_text, j.w_bild, j.eig
      FROM JSON_TABLE(p_json, '$.rezepte[*]'
             COLUMNS (nr          FOR ORDINALITY,
                      id          VARCHAR2(10)   PATH '$.id',
                      kennung     VARCHAR2(20)   PATH '$.kennung',
                      eltern      VARCHAR2(10)   PATH '$.eltern',
                      art         VARCHAR2(13)   PATH '$.art',
                      bezeichnung VARCHAR2(200)  PATH '$.bezeichnung',
                      befehl      VARCHAR2(4000) PATH '$.befehl',
                      w_text      VARCHAR2(1000) PATH '$.text',
                      w_bild      VARCHAR2(20)   PATH '$.bild',
                      eig         VARCHAR2(4000) FORMAT JSON PATH '$.eigenschaften')) j
     WHERE p_kennung IS NULL OR j.kennung = p_kennung
     ORDER BY j.nr;

  TYPE t_rezepte IS TABLE OF c_rezept%ROWTYPE;

  -- --------------------------------------------------------------- Hilfen

  FUNCTION kurz(p_text VARCHAR2, p_bytes PLS_INTEGER DEFAULT 4000) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTRB(p_text, 1, p_bytes);
  END kurz;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  PROCEDURE frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  EXCEPTION
    WHEN OTHERS THEN
      p_lob := NULL;
  END frei;

  -- SHA-256 eines LOB als Hex
  FUNCTION sha(p_lob BLOB) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(p_lob));
  END sha;

  -- bevorzugte Endung eines Bildformats (WBMP erkennt ORDX nur an der Endung)
  FUNCTION endung(p_format VARCHAR2) RETURN VARCHAR2 IS
    l_e VARCHAR2(200);
  BEGIN
    SELECT REGEXP_SUBSTR(endungen, '[^,]+') INTO l_e
      FROM ordx.ordx_formate
     WHERE format = p_format AND art = 'BILD' AND ROWNUM = 1;
    RETURN LTRIM(RTRIM(l_e));
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'bin';
  END endung;

  -- JSON-Liste von Texten als Zeilen
  FUNCTION zeilen(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_arr JSON_ARRAY_T;
    l_t   VARCHAR2(32767);
  BEGIN
    IF p_json IS NULL THEN
      RETURN NULL;
    END IF;
    l_arr := JSON_ARRAY_T.parse(p_json);
    FOR i IN 0 .. l_arr.get_size() - 1 LOOP
      l_t := l_t || CASE WHEN i > 0 THEN c_zeile END || l_arr.get_string(i);
    END LOOP;
    RETURN kurz(l_t);
  END zeilen;

  -- Medium zur Kennung, mit gesperrtem Kopfsatz (zwei Sitzungen rechnen
  -- nicht zugleich am selben Medium)
  FUNCTION medium_von(p_kennung VARCHAR2) RETURN t_medium IS
    m t_medium;
  BEGIN
    SELECT k.medium_id, k.kennung, k.art, k.status, k.pruefsumme, k.dateiname
      INTO m
      FROM ka_medium k
     WHERE k.kennung = UPPER(LTRIM(RTRIM(p_kennung)))
       FOR UPDATE;
    RETURN m;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20810, 'KA_ABLEITEN: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
  END medium_von;

  FUNCTION medium_zu(p_medium_id NUMBER) RETURN t_medium IS
    m t_medium;
  BEGIN
    SELECT k.medium_id, k.kennung, k.art, k.status, k.pruefsumme, k.dateiname
      INTO m
      FROM ka_medium k
     WHERE k.medium_id = p_medium_id
       FOR UPDATE;
    RETURN m;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20810, 'KA_ABLEITEN: Medium ' || p_medium_id || ' gibt es nicht');
  END medium_zu;

  -- Nur Bilder und Filme, die ORDX lesen konnte
  PROCEDURE bildfaehig(m t_medium) IS
  BEGIN
    IF m.art NOT IN ('BILD', 'VIDEO') THEN
      RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung || ' hat kein Bild (Art ' || m.art || ')');
    END IF;
    IF m.status <> 'ANALYSIERT' THEN
      RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung || ' hat Status ' || m.status ||
                                      ' - ORDX kann den Inhalt nicht lesen');
    END IF;
  END bildfaehig;

  -- ABLEITUNG_ID des Standbilds eines Films, NULL wenn es keines gibt
  FUNCTION standbild_von(p_medium_id NUMBER) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    SELECT a.ableitung_id INTO l_id
      FROM ka_ableitung a
     WHERE a.medium_id = p_medium_id AND a.art = 'STANDBILD';
    RETURN l_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END standbild_von;

  -- Quelle: das Original oder eine Ableitung desselben Mediums
  FUNCTION quelle_von(m t_medium, p_eltern NUMBER) RETURN t_quelle IS
    q        t_quelle;
    l_medium NUMBER;
    l_ablage VARCHAR2(20);
  BEGIN
    q.eltern_id := p_eltern;
    IF p_eltern IS NULL AND m.art = 'VIDEO' THEN
      q.eltern_id := standbild_von(m.medium_id);
      IF q.eltern_id IS NULL THEN
        RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung ||
                                        ' hat kein Standbild - erst ka_ableiten.nachholen');
      END IF;
    END IF;

    IF q.eltern_id IS NULL THEN
      SELECT b.bild.source.localData, b.bild.width, b.bild.height
        INTO q.inhalt, q.breite, q.hoehe
        FROM ka_bild b
       WHERE b.medium_id = m.medium_id;
      q.name       := SUBSTR(m.dateiname, INSTR(m.dateiname, '/', -1) + 1);
      q.pruefsumme := m.pruefsumme;
    ELSE
      BEGIN
        SELECT a.medium_id, a.ablage, a.pruefsumme
          INTO l_medium, l_ablage, q.pruefsumme
          FROM ka_ableitung a
         WHERE a.ableitung_id = q.eltern_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20812, 'KA_ABLEITEN: Ableitung ' || q.eltern_id || ' gibt es nicht');
      END;
      IF l_medium <> m.medium_id THEN
        RAISE_APPLICATION_ERROR(-20812, 'KA_ABLEITEN: Ableitung ' || q.eltern_id ||
                                        ' gehoert nicht zu ' || m.kennung);
      END IF;
      IF l_ablage = c_hier THEN
        SELECT a.bild.source.localData, a.bild.source.srcName, a.bild.width, a.bild.height
          INTO q.inhalt, q.name, q.breite, q.hoehe
          FROM ka_ableitung a
         WHERE a.ableitung_id = q.eltern_id;
      ELSIF l_ablage = c_vorschau THEN
        SELECT b.vorschau.source.localData, b.vorschau.source.srcName, b.vorschau.width, b.vorschau.height
          INTO q.inhalt, q.name, q.breite, q.hoehe
          FROM ka_bild b
         WHERE b.medium_id = m.medium_id;
      ELSE
        SELECT v.standbild.source.localData, v.standbild.source.srcName, v.standbild.width, v.standbild.height
          INTO q.inhalt, q.name, q.breite, q.hoehe
          FROM ka_video v
         WHERE v.medium_id = m.medium_id;
      END IF;
    END IF;

    IF q.inhalt IS NULL OR DBMS_LOB.GETLENGTH(q.inhalt) = 0 THEN
      RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung ||
                                      CASE WHEN q.eltern_id IS NOT NULL THEN ', Ableitung ' || q.eltern_id END ||
                                      ' hat keinen Inhalt');
    END IF;
    RETURN q;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung || ' hat keine Detailzeile mit Inhalt');
  END quelle_von;

  -- ------------------------------------------------- rechnen und ablegen

  -- Den Auftrag mit ORDX rechnen; wirft ORA-207xx mit dem Befund. Das Ergebnis
  -- kommt ueber IN OUT NOCOPY: ein Funktionswert kopierte den temporaeren BLOB
  PROCEDURE rechnen(q t_quelle, a t_auftrag, e IN OUT NOCOPY t_ergebnis) IS
    l_leer   t_ergebnis;
    l_json   VARCHAR2(32767);
    l_o      JSON_OBJECT_T;
    l_bef    JSON_ARRAY_T;
    l_b      JSON_OBJECT_T;
    l_wz     BLOB;
    l_xmp    CLOB;
    l_status VARCHAR2(12);
    l_t0     TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    frei(e.inhalt);
    e := l_leer;
    IF a.art = 'METADATEN' THEN
      -- ab 7b: die bearbeitete Fassung des XMP in eine Kopie des Originals
      BEGIN
        SELECT XMLSERIALIZE(DOCUMENT x.xmp_bearbeitet AS CLOB), x.xmp_fassung
          INTO l_xmp, e.fassung
          FROM ka_metadaten x
         WHERE x.medium_id = a.medium_id AND x.bearbeitet_am IS NOT NULL;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20813, 'KA_ABLEITEN: keine bearbeitete Fassung des XMP' ||
                                          ' (ka_meta.xmp_setzen)');
      END;
      l_json := ordx.ordx_format.xmp_schreiben(q.inhalt, q.name, l_xmp, 'UTF-8', e.inhalt);
      IF DBMS_LOB.ISTEMPORARY(l_xmp) = 1 THEN
        DBMS_LOB.FREETEMPORARY(l_xmp);
      END IF;
    ELSIF a.art <> 'WASSERZEICHEN' THEN
      l_json := ordx.ordx_format.bearbeiten(q.inhalt, q.name, a.befehl, e.inhalt);
    ELSIF a.wz_text IS NOT NULL THEN
      l_json := ordx.ordx_format.wasserzeichen(q.inhalt, q.name, a.wz_text, a.eigenschaften, e.inhalt);
    ELSE
      BEGIN
        SELECT b.bild.source.localData, k.pruefsumme, k.status
          INTO l_wz, e.wz_pruefsumme, l_status
          FROM ka_medium k
          JOIN ka_bild b ON b.medium_id = k.medium_id
         WHERE k.medium_id = a.wz_medium_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          l_status := NULL;
      END;
      IF l_status IS NULL OR l_status <> 'ANALYSIERT' OR e.wz_pruefsumme IS NULL THEN
        RAISE_APPLICATION_ERROR(-20817, 'KA_ABLEITEN: das Wasserzeichenbild ist nicht (mehr) im Archiv' ||
                                        ' oder nicht lesbar');
      END IF;
      l_json := ordx.ordx_format.wasserzeichen_bild(q.inhalt, q.name, l_wz, a.eigenschaften, e.inhalt);
    END IF;
    ordx.ordx_fehler.pruefen(l_json);
    e.dauer_ms := ms_seit(l_t0);

    l_o := JSON_OBJECT_T.parse(l_json);
    e.hoehe         := l_o.get_number('hoehe');
    e.breite        := l_o.get_number('breite');
    e.bytes         := l_o.get_number('bytes');
    e.format        := l_o.get_string('format');
    e.inhaltsformat := l_o.get_string('inhaltsformat');
    e.kompression   := l_o.get_string('kompression');
    e.mime          := l_o.get_string('mime');
    IF a.art = 'WASSERZEICHEN' THEN
      e.logging := kurz(l_o.get_string('logging'));
    ELSIF a.art <> 'METADATEN' THEN
      e.befehl  := l_o.get_string('befehl');
    END IF;
    l_bef := l_o.get_array('befunde');
    IF l_bef IS NOT NULL THEN
      FOR i IN 0 .. l_bef.get_size() - 1 LOOP
        l_b := TREAT(l_bef.get(i) AS JSON_OBJECT_T);
        e.hinweise := kurz(e.hinweise || CASE WHEN e.hinweise IS NOT NULL THEN c_zeile END ||
                           l_b.get_string('code') || ': ' || l_b.get_string('text'));
      END LOOP;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      frei(e.inhalt);
      RAISE;
  END rechnen;

  -- Ergebnis in die Zeile p_id (NULL: neue Zeile) und an seine Ablage
  -- schreiben; gibt den temporaeren BLOB des Ergebnisses frei
  FUNCTION ablegen(m t_medium, q t_quelle, a t_auftrag, e IN OUT NOCOPY t_ergebnis, p_id NUMBER)
    RETURN NUMBER IS
    l_id      NUMBER := p_id;
    l_name    VARCHAR2(400);
    l_lob     BLOB;
    l_sha     VARCHAR2(64);
    l_version VARCHAR2(20) := kurz(ordx.ordx_info.version, 20);
  BEGIN
    IF l_id IS NULL THEN
      l_id := ka_ableitung_seq.NEXTVAL;
      INSERT INTO ka_ableitung (ableitung_id, medium_id, eltern_id, art, bezeichnung, herkunft, rezept,
                                befehl, wz_text, wz_medium_id, wz_eigenschaften, wz_pruefsumme, ablage, fassung)
      VALUES (l_id, m.medium_id, q.eltern_id, a.art, a.bezeichnung, a.herkunft, a.rezept,
              e.befehl, a.wz_text, a.wz_medium_id, a.eigenschaften, e.wz_pruefsumme, a.ablage, e.fassung);
    ELSE
      UPDATE ka_ableitung
         SET eltern_id        = q.eltern_id,
             art              = a.art,
             bezeichnung      = a.bezeichnung,
             befehl           = e.befehl,
             wz_text          = a.wz_text,
             wz_medium_id     = a.wz_medium_id,
             wz_eigenschaften = a.eigenschaften,
             wz_pruefsumme    = e.wz_pruefsumme,
             ablage           = a.ablage,
             fassung          = e.fassung
       WHERE ableitung_id = l_id;
    END IF;

    l_name := LOWER(m.kennung) || '_' ||
              CASE WHEN a.rezept IS NOT NULL THEN LOWER(a.rezept)
                   WHEN a.art = 'VORSCHAU'   THEN 'vorschau'
                   WHEN a.art = 'METADATEN'  THEN 'xmp' || e.fassung
                   ELSE 'a' || l_id END || '.' || endung(e.format);

    -- source (localData, srcType, srcLocation, srcName, updateTime, local), height, width,
    -- contentLength, fileFormat, contentFormat, compressionFormat, mimeType
    IF a.ablage = c_vorschau THEN
      UPDATE ka_bild
         SET vorschau = ORDSYS.ORDImage(ORDSYS.ORDSource(EMPTY_BLOB(), NULL, NULL, l_name, SYSDATE, 1),
                                        e.hoehe, e.breite, e.bytes, e.format, e.inhaltsformat,
                                        e.kompression, e.mime)
       WHERE medium_id = m.medium_id;
      SELECT b.vorschau.source.localData INTO l_lob
        FROM ka_bild b WHERE b.medium_id = m.medium_id FOR UPDATE;
    ELSE
      UPDATE ka_ableitung
         SET bild = ORDSYS.ORDImage(ORDSYS.ORDSource(EMPTY_BLOB(), NULL, NULL, l_name, SYSDATE, 1),
                                    e.hoehe, e.breite, e.bytes, e.format, e.inhaltsformat,
                                    e.kompression, e.mime)
       WHERE ableitung_id = l_id;
      SELECT x.bild.source.localData INTO l_lob
        FROM ka_ableitung x WHERE x.ableitung_id = l_id FOR UPDATE;
    END IF;
    DBMS_LOB.COPY(l_lob, e.inhalt, DBMS_LOB.GETLENGTH(e.inhalt));
    l_sha := sha(l_lob);
    frei(e.inhalt);

    UPDATE ka_ableitung
       SET pruefsumme        = l_sha,
           eltern_pruefsumme = q.pruefsumme,
           hinweise          = e.hinweise,
           wz_logging        = e.logging,
           ordx_version      = l_version,
           dauer_ms          = e.dauer_ms,
           benutzer          = USER,
           gerechnet_am      = SYSDATE
     WHERE ableitung_id = l_id;
    RETURN l_id;
  EXCEPTION
    WHEN OTHERS THEN
      frei(e.inhalt);
      RAISE;
  END ablegen;

  FUNCTION rechnen_und_ablegen(m t_medium, a t_auftrag, p_eltern NUMBER, p_id NUMBER) RETURN NUMBER IS
    q t_quelle;
    e t_ergebnis;
  BEGIN
    q := quelle_von(m, p_eltern);
    rechnen(q, a, e);
    RETURN ablegen(m, q, a, e, p_id);
  END rechnen_und_ablegen;

  -- ---------------------------------------------- Vorschau und Standbild

  -- Zeile fuer das Standbild eines Films; der Inhalt steht schon in KA_VIDEO
  FUNCTION standbild_eintragen(m t_medium) RETURN NUMBER IS
    l_id      NUMBER := standbild_von(m.medium_id);
    l_lob     BLOB;
    l_sha     VARCHAR2(64);
    l_version VARCHAR2(20) := kurz(ordx.ordx_info.version, 20);
  BEGIN
    BEGIN
      SELECT v.standbild.source.localData INTO l_lob
        FROM ka_video v WHERE v.medium_id = m.medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_lob := NULL;
    END;
    IF l_lob IS NULL OR DBMS_LOB.GETLENGTH(l_lob) = 0 THEN
      RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung || ' hat kein Standbild');
    END IF;
    l_sha := sha(l_lob);
    IF l_id IS NULL THEN
      l_id := ka_ableitung_seq.NEXTVAL;
      INSERT INTO ka_ableitung (ableitung_id, medium_id, art, bezeichnung, herkunft, ablage,
                                pruefsumme, eltern_pruefsumme, ordx_version)
      VALUES (l_id, m.medium_id, 'STANDBILD', 'Standbild', 'LADER', c_standbild,
              l_sha, m.pruefsumme, l_version);
    ELSE
      UPDATE ka_ableitung
         SET pruefsumme        = l_sha,
             eltern_pruefsumme = m.pruefsumme,
             hinweise          = NULL,
             ordx_version      = l_version,
             benutzer          = USER,
             gerechnet_am      = SYSDATE
       WHERE ableitung_id = l_id;
    END IF;
    RETURN l_id;
  END standbild_eintragen;

  -- Befehl eines Vorschaubilds (gleich wie vorschaubefehl im Rezeptlauf)
  FUNCTION vorschaubefehl(p_breite NUMBER, p_hoehe NUMBER, p_transparent BOOLEAN) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_breite > c_kante OR p_hoehe > c_kante
                THEN 'maxScale=' || c_kante || ' ' || c_kante || ' ' END ||
           CASE WHEN p_transparent THEN 'fileFormat=PNGF contentFormat=32BITRGBA'
                ELSE 'fileFormat=JFIF' END || ' nometadata';
  END vorschaubefehl;

  -- Vorschaubild rechnen; m.pruefsumme muss die des Originals sein
  FUNCTION vorschau_rechnen(m t_medium, p_meldung OUT VARCHAR2) RETURN NUMBER IS
    q    t_quelle;
    a    t_auftrag;
    e    t_ergebnis;
    l_id NUMBER;
  BEGIN
    IF m.art = 'VIDEO' THEN
      q := quelle_von(m, standbild_eintragen(m));
      a.ablage := c_hier;
    ELSE
      q := quelle_von(m, NULL);
      a.ablage := c_vorschau;
    END IF;
    a.art         := 'VORSCHAU';
    a.bezeichnung := 'Vorschau';
    a.herkunft    := 'LADER';
    a.befehl      := vorschaubefehl(q.breite, q.hoehe, FALSE);
    rechnen(q, a, e);
    IF INSTR(e.hinweise, 'ORDX-0612') > 0 THEN
      -- JPEG kennt keine Transparenz: noch einmal als PNG mit Alphakanal
      a.befehl := vorschaubefehl(q.breite, q.hoehe, TRUE);
      rechnen(q, a, e);
    END IF;
    p_meldung := e.format || ' ' || e.breite || 'x' || e.hoehe || ', ' || e.bytes || ' Byte' ||
                 CASE WHEN m.art = 'VIDEO' THEN ' aus dem Standbild' END;
    BEGIN
      SELECT x.ableitung_id INTO l_id
        FROM ka_ableitung x
       WHERE x.medium_id = m.medium_id AND x.art = 'VORSCHAU';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_id := NULL;
    END;
    RETURN ablegen(m, q, a, e, l_id);
  EXCEPTION
    WHEN OTHERS THEN
      frei(e.inhalt);
      RAISE;
  END vorschau_rechnen;

  PROCEDURE vorschau_anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2) IS
    m    t_medium := medium_zu(p_medium_id);
    l_id NUMBER;
  BEGIN
    m.pruefsumme := p_pruefsumme;
    SAVEPOINT ka_vorschau;
    l_id := vorschau_rechnen(m, p_meldung);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SAVEPOINT ka_vorschau;
      RAISE;
  END vorschau_anlegen;

  PROCEDURE lader_leeren(p_medium_id NUMBER) IS
  BEGIN
    UPDATE ka_ableitung
       SET pruefsumme = NULL,
           bild       = NULL,
           hinweise   = 'Inhalt fehlt seit dem letzten Laden'
     WHERE medium_id = p_medium_id
       AND herkunft = 'LADER';
  END lader_leeren;

  PROCEDURE lader_aufraeumen(p_medium_id NUMBER) IS
  BEGIN
    -- zweimal: erst die Vorschau eines Films, dann das Standbild darueber
    FOR i IN 1 .. 2 LOOP
      DELETE FROM ka_ableitung a
       WHERE a.medium_id = p_medium_id
         AND a.herkunft = 'LADER'
         AND a.pruefsumme IS NULL
         AND NOT EXISTS (SELECT 1 FROM ka_ableitung k WHERE k.eltern_id = a.ableitung_id);
    END LOOP;
  END lader_aufraeumen;

  -- ----------------------------------------------------- Demo-Ableitungen

  FUNCTION demo_medien RETURN VARCHAR2 IS
    l_datei  BFILE   := BFILENAME(c_dir, c_rezepte);
    l_ziel   INTEGER := 1;
    l_quell  INTEGER := 1;
    l_ctx    INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn   INTEGER;
    l_text   VARCHAR2(4000);
    l_fehler VARCHAR2(1000);
  BEGIN
    IF g_rezepte IS NOT NULL AND DBMS_LOB.ISTEMPORARY(g_rezepte) = 1 THEN
      DBMS_LOB.FREETEMPORARY(g_rezepte);
    END IF;
    g_rezepte := NULL;
    DBMS_LOB.CREATETEMPORARY(g_rezepte, TRUE, DBMS_LOB.SESSION);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(g_rezepte, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
    FOR r IN c_rezept(g_rezepte, NULL) LOOP
      IF l_text IS NULL OR INSTR(',' || l_text || ',', ',' || r.kennung || ',') = 0 THEN
        l_text := l_text || CASE WHEN l_text IS NOT NULL THEN ',' END || r.kennung;
      END IF;
    END LOOP;
    IF l_text IS NULL THEN
      RAISE_APPLICATION_ERROR(-20814, 'keine Rezepte in der Datei');
    END IF;
    RETURN l_text;
  EXCEPTION
    WHEN OTHERS THEN
      l_fehler := SUBSTR(SQLERRM, 1, 300);
      BEGIN
        IF DBMS_LOB.FILEISOPEN(l_datei) = 1 THEN
          DBMS_LOB.FILECLOSE(l_datei);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          NULL;
      END;
      RAISE_APPLICATION_ERROR(-20814, 'KA_ABLEITEN: media/' || c_rezepte || ' nicht lesbar (NetBeans: ' ||
                                      'ORDX_Engine, Run schreibt sie) - ' || l_fehler);
  END demo_medien;

  -- ein Rezept rechnen; wirft
  FUNCTION rezept_rechnen(m t_medium, r c_rezept%ROWTYPE) RETURN NUMBER IS
    a        t_auftrag;
    l_eltern NUMBER;
    l_id     NUMBER;
    l_medium NUMBER;
  BEGIN
    IF r.eltern = 'STANDBILD' THEN
      l_eltern := standbild_von(m.medium_id);
      IF l_eltern IS NULL THEN
        RAISE_APPLICATION_ERROR(-20815, 'KA_ABLEITEN: Rezept ' || r.id || ': ' || m.kennung ||
                                        ' hat kein Standbild');
      END IF;
    ELSIF r.eltern IS NOT NULL THEN
      BEGIN
        SELECT x.ableitung_id INTO l_eltern
          FROM ka_ableitung x
         WHERE x.rezept = r.eltern AND x.medium_id = m.medium_id;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20815, 'KA_ABLEITEN: Rezept ' || r.id || ': Eltern ' || r.eltern ||
                                          ' fehlen');
      END;
    END IF;

    a.art           := r.art;
    a.bezeichnung   := r.bezeichnung;
    a.herkunft      := 'DEMO';
    a.rezept        := r.id;
    a.befehl        := r.befehl;
    a.wz_text       := r.w_text;
    a.eigenschaften := zeilen(r.eig);
    a.ablage        := c_hier;
    IF r.w_bild IS NOT NULL THEN
      BEGIN
        SELECT k.medium_id INTO a.wz_medium_id FROM ka_medium k WHERE k.kennung = r.w_bild;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          RAISE_APPLICATION_ERROR(-20817, 'KA_ABLEITEN: Rezept ' || r.id || ': Wasserzeichenbild ' ||
                                          r.w_bild || ' ist nicht im Archiv');
      END;
    END IF;

    -- Zeile des Rezepts wiederverwenden; gehoerte es bisher zu einem anderen
    -- Medium, dort entfernen
    BEGIN
      SELECT x.ableitung_id, x.medium_id INTO l_id, l_medium
        FROM ka_ableitung x WHERE x.rezept = r.id;
      IF l_medium <> m.medium_id THEN
        DELETE FROM ka_ableitung WHERE ableitung_id = l_id;
        l_id := NULL;
      END IF;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_id := NULL;
    END;
    RETURN rechnen_und_ablegen(m, a, l_eltern, l_id);
  END rezept_rechnen;

  PROCEDURE demo(p_kennung VARCHAR2, p_anzahl OUT NUMBER, p_meldung OUT VARCHAR2, p_fehler OUT VARCHAR2) IS
    m         t_medium;
    l_rezepte t_rezepte;
    l_offen   t_ids;         -- Rezepte dieses Aufrufs, die nicht gingen
    l_id      NUMBER;
    l_text    VARCHAR2(1000);
  BEGIN
    p_anzahl := 0;
    m := medium_von(p_kennung);
    bildfaehig(m);
    OPEN c_rezept(g_rezepte, m.kennung);
    FETCH c_rezept BULK COLLECT INTO l_rezepte;
    CLOSE c_rezept;
    FOR i IN 1 .. l_rezepte.COUNT LOOP
      SAVEPOINT ka_rezept;
      BEGIN
        IF l_rezepte(i).eltern IS NOT NULL AND l_offen.EXISTS(l_rezepte(i).eltern) THEN
          RAISE_APPLICATION_ERROR(-20815, 'KA_ABLEITEN: Rezept ' || l_rezepte(i).id || ': Eltern ' ||
                                          l_rezepte(i).eltern || ' fehlen');
        END IF;
        l_id := rezept_rechnen(m, l_rezepte(i));
        p_anzahl  := p_anzahl + 1;
        p_meldung := kurz(p_meldung || CASE WHEN p_meldung IS NOT NULL THEN ', ' END ||
                          l_rezepte(i).id || ' ' || l_rezepte(i).bezeichnung, 2000);
      EXCEPTION
        WHEN OTHERS THEN
          l_text := SUBSTR(SQLERRM, 1, 500);
          ROLLBACK TO SAVEPOINT ka_rezept;
          l_offen(l_rezepte(i).id) := 1;
          p_fehler := kurz(p_fehler || CASE WHEN p_fehler IS NOT NULL THEN '; ' END ||
                           l_rezepte(i).id || ' ' || l_text, 3000);
      END;
    END LOOP;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      p_fehler := kurz(SQLERRM, 3000);
      IF c_rezept%ISOPEN THEN
        CLOSE c_rezept;
      END IF;
      ROLLBACK;
  END demo;

  -- ------------------------------------------------------- eigene Ableitungen

  FUNCTION neue(p_kennung VARCHAR2, a t_auftrag, p_eltern NUMBER) RETURN NUMBER IS
    m    t_medium;
    l_id NUMBER;
  BEGIN
    SAVEPOINT ka_neue;
    m := medium_von(p_kennung);
    bildfaehig(m);
    l_id := rechnen_und_ablegen(m, a, p_eltern, NULL);
    COMMIT;
    RETURN l_id;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SAVEPOINT ka_neue;
      RAISE;
  END neue;

  FUNCTION ableiten(p_kennung     VARCHAR2,
                    p_befehl      VARCHAR2,
                    p_bezeichnung VARCHAR2 DEFAULT NULL,
                    p_eltern      NUMBER   DEFAULT NULL) RETURN NUMBER IS
    a t_auftrag;
  BEGIN
    IF LTRIM(RTRIM(p_befehl)) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20813, 'KA_ABLEITEN: kein Befehl angegeben');
    END IF;
    a.art         := 'VARIANTE';
    a.herkunft    := 'EIGEN';
    a.befehl      := ordx.ordx_image.befehl(p_befehl);   -- kanonisch; ungueltig: ORA-20706, ORA-20707
    IF a.befehl IS NULL THEN
      RAISE_APPLICATION_ERROR(-20813, 'KA_ABLEITEN: der Befehl hat keinen Operator');
    END IF;
    a.bezeichnung := kurz(NVL(p_bezeichnung, a.befehl), 200);
    a.ablage      := c_hier;
    RETURN neue(p_kennung, a, p_eltern);
  END ableiten;

  FUNCTION wasserzeichen_text(p_kennung       VARCHAR2,
                              p_text          VARCHAR2,
                              p_eigenschaften VARCHAR2 DEFAULT NULL,
                              p_bezeichnung   VARCHAR2 DEFAULT NULL,
                              p_eltern        NUMBER   DEFAULT NULL) RETURN NUMBER IS
    a t_auftrag;
  BEGIN
    IF LTRIM(RTRIM(p_text)) IS NULL THEN
      RAISE_APPLICATION_ERROR(-20813, 'KA_ABLEITEN: kein Text fuer das Wasserzeichen angegeben');
    END IF;
    IF LENGTHB(p_text) > 1000 THEN
      RAISE_APPLICATION_ERROR(-20813, 'KA_ABLEITEN: der Text des Wasserzeichens ist laenger als 1000 Byte');
    END IF;
    a.art           := 'WASSERZEICHEN';
    a.herkunft      := 'EIGEN';
    a.wz_text       := p_text;
    a.eigenschaften := p_eigenschaften;
    a.bezeichnung   := kurz(NVL(p_bezeichnung, 'Wasserzeichen "' || p_text || '"'), 200);
    a.ablage        := c_hier;
    RETURN neue(p_kennung, a, p_eltern);
  END wasserzeichen_text;

  FUNCTION wasserzeichen_bild(p_kennung       VARCHAR2,
                              p_bild          VARCHAR2,
                              p_eigenschaften VARCHAR2 DEFAULT NULL,
                              p_bezeichnung   VARCHAR2 DEFAULT NULL,
                              p_eltern        NUMBER   DEFAULT NULL) RETURN NUMBER IS
    a         t_auftrag;
    l_kennung VARCHAR2(20);
  BEGIN
    BEGIN
      SELECT k.medium_id, k.kennung INTO a.wz_medium_id, l_kennung
        FROM ka_medium k
       WHERE k.kennung = UPPER(LTRIM(RTRIM(p_bild))) AND k.art = 'BILD';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20817, 'KA_ABLEITEN: Wasserzeichenbild ' || NVL(p_bild, '(leer)') ||
                                        ' ist kein Bild des Archivs');
    END;
    a.art           := 'WASSERZEICHEN';
    a.herkunft      := 'EIGEN';
    a.eigenschaften := p_eigenschaften;
    a.bezeichnung   := kurz(NVL(p_bezeichnung, 'Wasserzeichen ' || l_kennung), 200);
    a.ablage        := c_hier;
    RETURN neue(p_kennung, a, p_eltern);
  END wasserzeichen_bild;

  -- ab 7b: bearbeitetes XMP in die Datei
  FUNCTION metadaten(p_kennung VARCHAR2, p_bezeichnung VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    m    t_medium;
    a    t_auftrag;
    l_id NUMBER;
    l_n  PLS_INTEGER;
  BEGIN
    SAVEPOINT ka_metadaten;
    m := medium_von(p_kennung);
    bildfaehig(m);
    IF m.art <> 'BILD' THEN
      RAISE_APPLICATION_ERROR(-20811, 'KA_ABLEITEN: ' || m.kennung || ' ist ein Film - XMP nur in Bildern');
    END IF;
    SELECT COUNT(*) INTO l_n FROM ka_metadaten x WHERE x.medium_id = m.medium_id AND x.bearbeitet_am IS NOT NULL;
    IF l_n = 0 THEN
      RAISE_APPLICATION_ERROR(-20813, 'KA_ABLEITEN: ' || m.kennung || ' hat keine bearbeitete Fassung des XMP' ||
                                      ' (ka_meta.xmp_setzen)');
    END IF;
    a.medium_id   := m.medium_id;
    a.art         := 'METADATEN';
    a.herkunft    := 'EIGEN';
    a.bezeichnung := kurz(NVL(p_bezeichnung, 'Bearbeitetes XMP'), 200);
    a.ablage      := c_hier;
    BEGIN
      SELECT x.ableitung_id INTO l_id
        FROM ka_ableitung x
       WHERE x.medium_id = m.medium_id AND x.art = 'METADATEN';
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_id := NULL;
    END;
    l_id := rechnen_und_ablegen(m, a, NULL, l_id);
    COMMIT;
    RETURN l_id;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SAVEPOINT ka_metadaten;
      RAISE;
  END metadaten;

  -- ------------------------------------------------- erneuern, entfernen

  -- eine Zeile mit ihren gespeicherten Angaben neu rechnen; schreibt nicht fest
  PROCEDURE zeile_erneuern(p_id NUMBER) IS
    m         t_medium;
    a         t_auftrag;
    l_medium  NUMBER;
    l_eltern  NUMBER;
    l_id      NUMBER;
    l_meldung VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT x.medium_id, x.eltern_id, x.art, x.bezeichnung, x.herkunft, x.rezept, x.befehl, x.wz_text,
             x.wz_medium_id, x.wz_eigenschaften, x.ablage
        INTO l_medium, l_eltern, a.art, a.bezeichnung, a.herkunft, a.rezept, a.befehl, a.wz_text,
             a.wz_medium_id, a.eigenschaften, a.ablage
        FROM ka_ableitung x
       WHERE x.ableitung_id = p_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20812, 'KA_ABLEITEN: Ableitung ' || NVL(TO_CHAR(p_id), '(leer)') ||
                                        ' gibt es nicht');
    END;
    m := medium_zu(l_medium);
    bildfaehig(m);
    a.medium_id := l_medium;
    IF a.art = 'STANDBILD' THEN
      l_id := standbild_eintragen(m);
    ELSIF a.art = 'VORSCHAU' THEN
      l_id := vorschau_rechnen(m, l_meldung);
    ELSE
      l_id := rechnen_und_ablegen(m, a, l_eltern, p_id);
    END IF;
  END zeile_erneuern;

  FUNCTION ist_veraltet(p_id NUMBER) RETURN BOOLEAN IS
    l_aktuell VARCHAR2(4);
  BEGIN
    SELECT b.aktuell INTO l_aktuell FROM ka_ableitungsbaum b WHERE b.ableitung_id = p_id;
    RETURN l_aktuell = 'NEIN';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN FALSE;
  END ist_veraltet;

  FUNCTION erneuern(p_ableitung_id NUMBER DEFAULT NULL) RETURN NUMBER IS
    l_ids    t_zahlen;
    l_anzahl NUMBER := 0;
  BEGIN
    IF p_ableitung_id IS NOT NULL THEN
      zeile_erneuern(p_ableitung_id);
      l_anzahl := 1;
      -- darunter: Eltern vor Kindern, und nur, was dann nicht mehr passt
      SELECT a.ableitung_id BULK COLLECT INTO l_ids
        FROM ka_ableitung a
       WHERE a.ableitung_id <> p_ableitung_id
       START WITH a.ableitung_id = p_ableitung_id
     CONNECT BY PRIOR a.ableitung_id = a.eltern_id
       ORDER BY LEVEL, a.ableitung_id;
      FOR i IN 1 .. l_ids.COUNT LOOP
        IF ist_veraltet(l_ids(i)) THEN
          zeile_erneuern(l_ids(i));
          l_anzahl := l_anzahl + 1;
        END IF;
      END LOOP;
      COMMIT;
      RETURN l_anzahl;
    END IF;

    -- alle veralteten, in der Folge des Baums (Eltern vor Kindern)
    SELECT b.ableitung_id BULK COLLECT INTO l_ids
      FROM ka_ableitungsbaum b
     WHERE b.aktuell = 'NEIN' AND b.ableitung_id IS NOT NULL
     ORDER BY b.folge;
    FOR i IN 1 .. l_ids.COUNT LOOP
      SAVEPOINT ka_erneuern;
      BEGIN
        zeile_erneuern(l_ids(i));
        l_anzahl := l_anzahl + 1;
      EXCEPTION
        WHEN OTHERS THEN
          DBMS_OUTPUT.PUT_LINE('KA_ABLEITEN: Ableitung ' || l_ids(i) || ' bleibt veraltet: ' ||
                               SUBSTR(SQLERRM, 1, 200));
          ROLLBACK TO SAVEPOINT ka_erneuern;
      END;
      COMMIT;
    END LOOP;
    RETURN l_anzahl;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      RAISE;
  END erneuern;

  PROCEDURE entfernen(p_ableitung_id NUMBER) IS
    l_herkunft VARCHAR2(6);
    l_art      VARCHAR2(13);
  BEGIN
    BEGIN
      SELECT a.herkunft, a.art INTO l_herkunft, l_art
        FROM ka_ableitung a WHERE a.ableitung_id = p_ableitung_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20812, 'KA_ABLEITEN: Ableitung ' || NVL(TO_CHAR(p_ableitung_id), '(leer)') ||
                                        ' gibt es nicht');
    END;
    IF l_herkunft = 'LADER' THEN
      RAISE_APPLICATION_ERROR(-20816, 'KA_ABLEITEN: ' || l_art || ' gehoert zum Medium und laesst sich nicht' ||
                                      ' einzeln entfernen');
    END IF;
    DELETE FROM ka_ableitung WHERE ableitung_id = p_ableitung_id;
    COMMIT;
  END entfernen;

  FUNCTION inhalt(p_ableitung_id NUMBER) RETURN BLOB IS
    l_medium NUMBER;
    l_ablage VARCHAR2(20);
    l_lob    BLOB;
  BEGIN
    SELECT a.medium_id, a.ablage INTO l_medium, l_ablage
      FROM ka_ableitung a WHERE a.ableitung_id = p_ableitung_id;
    IF l_ablage = c_hier THEN
      SELECT a.bild.source.localData INTO l_lob FROM ka_ableitung a WHERE a.ableitung_id = p_ableitung_id;
    ELSIF l_ablage = c_vorschau THEN
      SELECT b.vorschau.source.localData INTO l_lob FROM ka_bild b WHERE b.medium_id = l_medium;
    ELSE
      SELECT v.standbild.source.localData INTO l_lob FROM ka_video v WHERE v.medium_id = l_medium;
    END IF;
    RETURN l_lob;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END inhalt;

  -- ----------------------------------------------------------- nachholen

  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE) IS
    l_ids     t_zahlen;
    m         t_medium;
    l_id      NUMBER;
    l_meldung VARCHAR2(4000);
    l_fehler  VARCHAR2(4000);
    l_neu     PLS_INTEGER := 0;
    l_da      PLS_INTEGER := 0;
    l_schlecht PLS_INTEGER := 0;
    l_demo    PLS_INTEGER := 0;
    l_n       NUMBER;
    l_rest    VARCHAR2(4000);
    l_kennung VARCHAR2(20);
    l_pos     PLS_INTEGER;
    l_t0      TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    SELECT k.medium_id BULK COLLECT INTO l_ids
      FROM ka_medium k
     WHERE k.art IN ('BILD', 'VIDEO') AND k.status = 'ANALYSIERT'
     ORDER BY k.medium_id;
    FOR i IN 1 .. l_ids.COUNT LOOP
      BEGIN
        l_id := NULL;
        IF NOT NVL(p_alles, FALSE) THEN
          BEGIN
            SELECT b.ableitung_id INTO l_id
              FROM ka_ableitungsbaum b
             WHERE b.medium_id = l_ids(i) AND b.art = 'VORSCHAU' AND b.aktuell = 'JA';
          EXCEPTION
            WHEN NO_DATA_FOUND THEN
              l_id := NULL;
          END;
        END IF;
        IF l_id IS NOT NULL THEN
          l_da := l_da + 1;
        ELSE
          m := medium_zu(l_ids(i));
          l_id := vorschau_rechnen(m, l_meldung);
          COMMIT;
          l_neu := l_neu + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(m.kennung, 9) || 'VORSCHAU  ' || l_meldung);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_fehler := SUBSTR(SQLERRM, 1, 200);
          ROLLBACK;
          l_schlecht := l_schlecht + 1;
          DBMS_OUTPUT.PUT_LINE('Medium ' || l_ids(i) || ' ohne Vorschau: ' || l_fehler);
      END;
    END LOOP;

    BEGIN
      l_rest := demo_medien;
    EXCEPTION
      WHEN OTHERS THEN
        l_rest := NULL;
        l_schlecht := l_schlecht + 1;
        DBMS_OUTPUT.PUT_LINE('Demo-Ableitungen entfallen: ' || SUBSTR(SQLERRM, 1, 300));
    END;
    WHILE l_rest IS NOT NULL LOOP
      l_pos     := INSTR(l_rest || ',', ',');
      l_kennung := SUBSTR(l_rest, 1, l_pos - 1);
      l_rest    := SUBSTR(l_rest, l_pos + 1);
      demo(l_kennung, l_n, l_meldung, l_fehler);
      l_demo := l_demo + l_n;
      IF l_meldung IS NOT NULL THEN
        DBMS_OUTPUT.PUT_LINE(RPAD(l_kennung, 9) || 'ABLEITEN  ' || l_meldung);
      END IF;
      IF l_fehler IS NOT NULL THEN
        l_schlecht := l_schlecht + 1;
        DBMS_OUTPUT.PUT_LINE(RPAD(l_kennung, 9) || 'FEHLT     ' || SUBSTR(l_fehler, 1, 300));
      END IF;
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Vorschaubilder: ' || l_neu || ' gerechnet, ' || l_da || ' schon da   ' ||
                         'Demo-Ableitungen: ' || l_demo || '   Fehler: ' || l_schlecht ||
                         '   Dauer: ' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s');
  END nachholen;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '7b';
  END stand;

END ka_ableiten;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
