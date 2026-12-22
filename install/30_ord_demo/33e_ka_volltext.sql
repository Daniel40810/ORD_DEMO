-- ===========================================================================
-- ORD_DEMO - Stufe 7c / 33e: Paket KA_VOLLTEXT (Text und Sprache ablegen),
--            Prozedur KA_SUCHTEXT_DOK (Dokument fuer den Index der Angaben)
--
-- Zieht mit ORDX den Text aus jedem Dokument, bestimmt seine Sprache und legt
-- beides in KA_TEXT ab. Beispiele (als ORD_DEMO):
--   SELECT ka_volltext.lesen('D09') FROM dual;      -- neu lesen (schreibt fest)
--   EXEC ka_volltext.nachholen                      -- fuer ein geladenes Archiv
--   SELECT ka_volltext.sprache_von(TO_CLOB('...')) FROM dual;
--   SELECT ka_volltext.angaben('B01') FROM dual;    -- was der Index der Angaben
--                                                   -- von B01 kennt, lesbar
--   SELECT * FROM ka_textstand ORDER BY kennung;
-- Gesucht wird mit KA_SUCHE.
--
-- Sprache (Bauplan 7c Nr. 7, Messung 47):
--   1. Die Angabe im Dokument gilt (HTML lang, RTF \deflang, xml:lang, PDF
--      /Lang ...): SPRACHE_QUELLE DATEI.
--   2. Sonst erkennt Oracle Text sie (AUTO_LEXER, Richtlinie KA_SPRACHE), mit
--      zwei Messungen: am Wortschatz (jedes Wort ab drei Buchstaben ohne
--      Ziffern einmal) und am ganzen Text. Der Wortschatz erkennt Tabellen,
--      in denen sich wenige Woerter wiederholen (D02, eine Gezeitentafel, war
--      am ganzen Text daenisch); der ganze Text erkennt Englisch besser, weil
--      dort die haeufigen kleinen Woerter zaehlen. Es gilt die Messung mit dem
--      groesseren Vorsprung; ERKANNT heisst eine Sprache nur ab 10
--      verschiedenen Woertern und 2 Punkten Vorsprung vor der naechsten
--      anderen, und wenn die zweite Messung nicht mit Vorsprung widerspricht.
--      Bokmal und Nynorsk zaehlen als eine Sprache (no); Daenisch und
--      Norwegisch liegen meist gleichauf und bleiben offen.
--   3. Sonst UNBESTIMMT, SPRACHE leer. SPRACHEN nennt die ersten vier.
--
-- Aktuell ist eine Zeile, solange die Pruefsumme des Originals und die erste
-- und zweite Stelle der ORDX-Version gleich sind.
--
-- KA_SUCHTEXT_DOK baut je Medium ein XML-Dokument aus Titel, Beschreibung,
-- Schlagworten, Ort und Dateiname (/ka/titel ...) und den Metadaten aus
-- KA_METADATEN: die bearbeitete Fassung des XMP geht vor dem Original, dazu
-- IPTC, EXIF und das comments-XML. Oracle Text ruft sie beim Indizieren auf.
--
-- Fehler: ORA-20860 Medium gibt es nicht, 20861 kein Dokument. Fehler von ORDX
-- stehen als Befund in KA_TEXT.
--
-- AUTHID DEFINER wie KA_LADEN. anlegen und leeren schreiben nicht fest (fuer
-- KA_LADEN), lesen und nachholen schon.
-- ===========================================================================

PROMPT
PROMPT === 33e ORD_DEMO: KA_SUCHTEXT_DOK, Paket KA_VOLLTEXT ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PROCEDURE ka_suchtext_dok(rid IN ROWID, doc IN OUT NOCOPY CLOB) AUTHID DEFINER AS

  PROCEDURE feld(p_name VARCHAR2, p_wert VARCHAR2) IS
    l_t VARCHAR2(32767);
  BEGIN
    IF p_wert IS NOT NULL THEN
      l_t := '<' || p_name || '>' || DBMS_XMLGEN.CONVERT(REGEXP_REPLACE(p_wert, '[[:cntrl:]]', ' '))
             || '</' || p_name || '>';
      DBMS_LOB.WRITEAPPEND(doc, LENGTH(l_t), l_t);
    END IF;
  END feld;

  PROCEDURE dokument(p_xml XMLTYPE) IS
    l_c CLOB;
    l_a INTEGER := 1;
  BEGIN
    IF p_xml IS NOT NULL THEN
      l_c := p_xml.getClobVal();
      -- eine XML-Deklaration darf nicht mitten im Dokument stehen
      IF DBMS_LOB.SUBSTR(l_c, 5, 1) = '<?xml' THEN
        l_a := DBMS_LOB.INSTR(l_c, '?>') + 2;
      END IF;
      DBMS_LOB.COPY(doc, l_c, DBMS_LOB.GETLENGTH(l_c) - l_a + 1, DBMS_LOB.GETLENGTH(doc) + 1, l_a);
      IF DBMS_LOB.ISTEMPORARY(l_c) = 1 THEN
        DBMS_LOB.FREETEMPORARY(l_c);
      END IF;
    END IF;
  END dokument;

BEGIN
  DBMS_LOB.TRIM(doc, 0);
  FOR m IN (SELECT k.kennung, k.titel, k.beschreibung, k.schlagworte, k.dateiname,
                   TO_CHAR(k.aufgenommen_am, 'YYYY-MM-DD') AS aufgenommen,
                   o.name AS ort, o.gemeinde, o.region,
                   x.exif, x.iptc, x.xmp, x.xmp_bearbeitet, x.medium
              FROM ka_suchtext s
              JOIN ka_medium k          ON k.medium_id = s.medium_id
              LEFT JOIN ka_ort o        ON o.ort_id    = k.ort_id
              LEFT JOIN ka_metadaten x  ON x.medium_id = k.medium_id
             WHERE s.ROWID = rid) LOOP
    DBMS_LOB.WRITEAPPEND(doc, 4, '<ka>');
    feld('kennung', m.kennung);
    feld('titel', m.titel);
    feld('schlagworte', m.schlagworte);
    feld('beschreibung', m.beschreibung);
    feld('ort', m.ort);
    feld('gemeinde', m.gemeinde);
    feld('region', m.region);
    feld('datei', m.dateiname);
    feld('aufgenommen', m.aufgenommen);
    IF m.xmp_bearbeitet IS NOT NULL THEN
      dokument(m.xmp_bearbeitet);
    ELSE
      dokument(m.xmp);
    END IF;
    dokument(m.iptc);
    dokument(m.exif);
    dokument(m.medium);
    DBMS_LOB.WRITEAPPEND(doc, 5, '</ka>');
  END LOOP;
END ka_suchtext_dok;
/

CREATE OR REPLACE PACKAGE ka_volltext AUTHID DEFINER AS

  -- Stand des Pakets: '7c'
  FUNCTION stand RETURN VARCHAR2;

  -- Text und Sprache eines Dokuments neu lesen; schreibt fest. Liefert die
  -- Meldung (mit Warnungen)
  FUNCTION lesen(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- Fuer ein schon geladenes Archiv: alle Dokumente mit Inhalt, deren Text
  -- fehlt oder veraltet ist (p_alles TRUE: alle). Ein Fehler haelt den Lauf
  -- nicht an; Ausgabe per DBMS_OUTPUT
  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE);

  -- JA, wenn die Zeile in KA_TEXT zum Original und zu ORDX passt, NEIN wenn
  -- nicht, NULL ohne Zeile
  FUNCTION aktuell(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- Sprache eines Textes nach der Regel oben (ISO 639-1); NULL = unbestimmt
  FUNCTION sprache_von(p_text CLOB) RETURN VARCHAR2;

  -- Was der Index der Angaben von einem Medium kennt, lesbar in einer Zeile:
  -- "titel: ... | schlagworte: ... | City: ... | Make: ..." (hoechstens 3000
  -- Zeichen)
  FUNCTION angaben(p_kennung VARCHAR2) RETURN VARCHAR2;
  FUNCTION angaben(p_medium_id NUMBER) RETURN VARCHAR2;

  -- Fuellwoerter, die beide Indizes und KA_SUCHE uebergehen, mit Leerzeichen
  -- getrennt
  FUNCTION stoppwoerter RETURN VARCHAR2;

  -- ------------------------------------------------- fuer KA_LADEN
  -- Diese Aufrufe schreiben NICHT fest: sie gehoeren zur Transaktion des
  -- Mediums, das KA_LADEN gerade laedt.

  -- Text lesen und ablegen. p_pruefsumme: SHA-256 des Originals; p_meldung:
  -- Text fuer das Protokoll; p_warnung: was nicht ging (NULL = alles). Ein
  -- Dokument ohne Text ist keine Warnung, der Befund steht in der Meldung
  PROCEDURE anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2);

  -- Vor dem Ersetzen eines Mediums: der Text weg
  PROCEDURE leeren(p_medium_id NUMBER);

END ka_volltext;
/

CREATE OR REPLACE PACKAGE BODY ka_volltext AS

  c_zeile        CONSTANT VARCHAR2(1) := CHR(10);
  c_mindestworte CONSTANT PLS_INTEGER := 10;      -- verschiedene Woerter fuer die Erkennung
  c_mindestab    CONSTANT PLS_INTEGER := 2;       -- Punkte Vorsprung
  c_stueck       CONSTANT PLS_INTEGER := 8000;    -- Zeichen je Stueck Text
  c_hoechstens   CONSTANT PLS_INTEGER := 400000;  -- so viele Zeichen genuegen fuer den Wortschatz
  c_ganz         CONSTANT PLS_INTEGER := 100000;  -- und so viele fuer die Messung am Text

  c_stopp CONSTANT VARCHAR2(1000) := UNISTR(
    'der die das den dem des ein eine einen einem einer eines und oder aber ist sind war waren wird werden '
    || 'im in am an auf aus bei bis mit nach von vom vor zu zum zur f\00FCr \00FCber unter durch als auch nicht '
    || 'nur noch so wie es er sie ich wir man hat haben kann dass');

  -- Ergebnis der Erkennung
  TYPE t_sprache IS RECORD (
    code     VARCHAR2(10),
    abstand  NUMBER,
    sprachen VARCHAR2(200),
    warnung  VARCHAR2(1000));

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

  -- Befunde aus einem Ergebnis von ORDX als Zeilen "ORDX-0521: Text"
  PROCEDURE befunde_aus(p_json VARCHAR2, p_befunde IN OUT NOCOPY VARCHAR2) IS
    l_bef JSON_ARRAY_T := JSON_OBJECT_T.parse(p_json).get_array('befunde');
    l_b   JSON_OBJECT_T;
  BEGIN
    IF l_bef IS NOT NULL THEN
      FOR i IN 0 .. l_bef.get_size() - 1 LOOP
        l_b := TREAT(l_bef.get(i) AS JSON_OBJECT_T);
        dazu(p_befunde, l_b.get_string('code') || ': ' || l_b.get_string('text'));
      END LOOP;
    END IF;
  END befunde_aus;

  FUNCTION stoppwoerter RETURN VARCHAR2 IS
  BEGIN
    RETURN c_stopp;
  END stoppwoerter;

  -- -------------------------------------------------------------- Sprache

  -- Oracles Name einer Sprache als ISO 639-1; NULL, wenn er unbekannt ist
  FUNCTION iso(p_name VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE LOWER(p_name)
             WHEN 'german' THEN 'de'      WHEN 'american' THEN 'en'   WHEN 'english' THEN 'en'
             WHEN 'dutch' THEN 'nl'       WHEN 'danish' THEN 'da'     WHEN 'swedish' THEN 'sv'
             WHEN 'bokmal' THEN 'no'      WHEN 'nynorsk' THEN 'no'    WHEN 'norwegian' THEN 'no'
             WHEN 'finnish' THEN 'fi'     WHEN 'french' THEN 'fr'     WHEN 'spanish' THEN 'es'
             WHEN 'portuguese' THEN 'pt'  WHEN 'italian' THEN 'it'    WHEN 'catalan' THEN 'ca'
             WHEN 'polish' THEN 'pl'      WHEN 'czech' THEN 'cs'      WHEN 'slovak' THEN 'sk'
             WHEN 'slovenian' THEN 'sl'   WHEN 'croatian' THEN 'hr'   WHEN 'serbian' THEN 'sr'
             WHEN 'hungarian' THEN 'hu'   WHEN 'romanian' THEN 'ro'   WHEN 'russian' THEN 'ru'
             WHEN 'greek' THEN 'el'       WHEN 'turkish' THEN 'tr'    WHEN 'arabic' THEN 'ar'
             WHEN 'hebrew' THEN 'he'      WHEN 'persian' THEN 'fa'    WHEN 'japanese' THEN 'ja'
             WHEN 'korean' THEN 'ko'      WHEN 'thai' THEN 'th'
             WHEN 'simplified chinese' THEN 'zh' WHEN 'traditional chinese' THEN 'zh'
           END;
  END iso;

  -- Wortschatz eines Textes: jedes Wort ab drei Buchstaben einmal, klein, ohne
  -- alles, was eine Ziffer enthaelt; hoechstens 30000 Byte
  FUNCTION wortschatz(p_text CLOB, p_anzahl OUT PLS_INTEGER) RETURN VARCHAR2 IS
    TYPE t_menge IS TABLE OF BOOLEAN INDEX BY VARCHAR2(400);
    l_da     t_menge;
    l_liste  VARCHAR2(32767);
    l_stueck VARCHAR2(32767);
    l_wort   VARCHAR2(400);
    l_ende   INTEGER := LEAST(NVL(DBMS_LOB.GETLENGTH(p_text), 0), c_hoechstens);
    l_pos    INTEGER := 1;
    l_a      PLS_INTEGER;
    l_b      PLS_INTEGER;
  BEGIN
    <<stuecke>>
    WHILE l_pos <= l_ende LOOP
      l_stueck := DBMS_LOB.SUBSTR(p_text, c_stueck, l_pos);
      l_pos    := l_pos + c_stueck;
      l_stueck := REGEXP_REPLACE(l_stueck, '[[:alnum:]]*[[:digit:]][[:alnum:]]*', ' ');
      l_stueck := LOWER(TRIM(REGEXP_REPLACE(l_stueck, '[^[:alpha:]]+', ' ')));
      l_a := 1;
      WHILE l_a <= NVL(LENGTH(l_stueck), 0) LOOP
        l_b := INSTR(l_stueck, ' ', l_a);
        IF l_b = 0 THEN
          l_b := LENGTH(l_stueck) + 1;
        END IF;
        l_wort := SUBSTR(l_stueck, l_a, LEAST(l_b - l_a, 80));
        l_a    := l_b + 1;
        IF LENGTH(l_wort) >= 3 AND NOT l_da.EXISTS(l_wort) THEN
          EXIT stuecke WHEN NVL(LENGTHB(l_liste), 0) + LENGTHB(l_wort) > 30000;
          l_da(l_wort) := TRUE;
          l_liste := l_liste || CASE WHEN l_liste IS NOT NULL THEN ' ' END || l_wort;
        END IF;
      END LOOP;
    END LOOP stuecke;
    p_anzahl := l_da.COUNT;
    RETURN l_liste;
  END wortschatz;

  -- fragt Oracle Text nach der Sprache eines Textes; CODE nur mit genuegend
  -- Vorsprung
  FUNCTION messen(p_text CLOB) RETURN t_sprache IS
    s t_sprache;
    r ctx_doc.language_tab;
  BEGIN
    BEGIN
      ctx_doc.policy_languages('KA_SPRACHE', p_text, r);
    EXCEPTION
      WHEN OTHERS THEN
        s.warnung := kurz('Sprache nicht erkannt: ' || SQLERRM, 1000);
        RETURN s;
    END;
    -- r ist nach Punkten sortiert, die beste Sprache zuerst
    FOR i IN 1 .. LEAST(r.COUNT, 4) LOOP
      s.sprachen := kurz(s.sprachen || CASE WHEN i > 1 THEN ', ' END || r(i).language || ' ' || r(i).score, 95);
    END LOOP;
    IF r.COUNT = 0 OR iso(r(1).language) IS NULL THEN
      RETURN s;
    END IF;
    FOR i IN 2 .. r.COUNT LOOP
      IF NVL(iso(r(i).language), '?') <> iso(r(1).language) THEN
        s.abstand := r(1).score - r(i).score;
        EXIT;
      END IF;
    END LOOP;
    IF NVL(s.abstand, c_mindestab) >= c_mindestab THEN
      s.code := iso(r(1).language);
    END IF;
    RETURN s;
  END messen;

  -- zwei Messungen: am Wortschatz und am ganzen Text; es gilt die deutlichere.
  -- Nennen beide mit Vorsprung verschiedene Sprachen, bleibt es offen
  FUNCTION erkennen(p_text CLOB) RETURN t_sprache IS
    s       t_sprache;
    g       t_sprache;
    l_worte VARCHAR2(32767);
    l_n     PLS_INTEGER;
    l_c     CLOB;
  BEGIN
    l_worte := wortschatz(p_text, l_n);
    IF l_n < c_mindestworte THEN
      s.sprachen := 'nur ' || l_n || ' verschiedene Woerter';
      RETURN s;
    END IF;
    l_c := l_worte;
    s := messen(l_c);
    IF s.warnung IS NOT NULL THEN
      RETURN s;
    END IF;
    IF DBMS_LOB.GETLENGTH(p_text) <= c_ganz THEN
      g := messen(p_text);
    ELSE
      DBMS_LOB.CREATETEMPORARY(l_c, TRUE);
      DBMS_LOB.COPY(l_c, p_text, c_ganz);
      g := messen(l_c);
      frei(l_c);
    END IF;
    IF s.code <> g.code THEN
      s.code     := NULL;
      s.abstand  := NULL;
      s.sprachen := kurz(s.sprachen || ' / ' || g.sprachen, 200);
    ELSIF g.code IS NOT NULL AND (s.code IS NULL OR g.abstand > s.abstand) THEN
      RETURN g;
    END IF;
    RETURN s;
  END erkennen;

  FUNCTION sprache_von(p_text CLOB) RETURN VARCHAR2 IS
    s t_sprache;
  BEGIN
    IF p_text IS NULL THEN
      RETURN NULL;
    END IF;
    s := erkennen(p_text);
    RETURN s.code;
  END sprache_von;

  -- ---------------------------------------------------------------- anlegen

  PROCEDURE leeren(p_medium_id NUMBER) IS
  BEGIN
    DELETE FROM ka_text WHERE medium_id = p_medium_id;
  END leeren;

  PROCEDURE anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2, p_warnung OUT VARCHAR2) IS
    l_art     VARCHAR2(10);
    l_datei   VARCHAR2(400);
    l_lob     BLOB;
    l_json    VARCHAR2(32767);
    l_text    CLOB;
    l_zeichen NUMBER;
    l_woerter NUMBER;
    l_quelle  VARCHAR2(10) := 'UNBESTIMMT';
    s         t_sprache;
    l_befunde VARCHAR2(4000);
    l_ms      NUMBER;
    l_version VARCHAR2(20) := kurz(ordx.ordx_info.version, 20);
    l_t0      TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    SAVEPOINT ka_volltext_anlegen;
    BEGIN
      SELECT k.art, k.dateiname INTO l_art, l_datei FROM ka_medium k WHERE k.medium_id = p_medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20860, 'KA_VOLLTEXT: Medium ' || p_medium_id || ' gibt es nicht');
    END;
    IF l_art <> 'DOKUMENT' THEN
      leeren(p_medium_id);
      p_meldung := 'kein Dokument - kein Text';
      RETURN;
    END IF;
    BEGIN
      SELECT d.dokument.source.localData INTO l_lob FROM ka_dokument d WHERE d.medium_id = p_medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_lob := NULL;
    END;
    IF l_lob IS NULL THEN
      leeren(p_medium_id);
      p_meldung := 'kein Inhalt - kein Text';
      RETURN;
    END IF;
    l_datei := SUBSTR(l_datei, INSTR(l_datei, '/', -1) + 1);

    l_json := ordx.ordx_format.textauszug(l_lob, l_datei, l_text);   -- wirft nicht
    befunde_aus(l_json, l_befunde);
    IF l_text IS NOT NULL THEN
      l_zeichen := DBMS_LOB.GETLENGTH(l_text);
      l_woerter := TO_NUMBER(ordx.ordx_format.wert(l_json, 'text_woerter'));
      s.code    := kurz(LOWER(ordx.ordx_format.wert(l_json, 'sprache')), 10);
      IF s.code IS NOT NULL THEN
        l_quelle := 'DATEI';
      ELSE
        s := erkennen(l_text);
        IF s.code IS NOT NULL THEN
          l_quelle := 'ERKANNT';
        END IF;
        p_warnung := s.warnung;
      END IF;
    END IF;

    l_ms := ms_seit(l_t0);   -- private Funktionen nicht in SQL (PLS-00231)
    UPDATE ka_text
       SET text            = l_text,
           zeichen         = l_zeichen,
           woerter         = l_woerter,
           sprache         = s.code,
           sprache_quelle  = l_quelle,
           sprache_abstand = s.abstand,
           sprachen        = s.sprachen,
           befunde         = l_befunde,
           pruefsumme      = p_pruefsumme,
           ordx_version    = l_version,
           dauer_ms        = l_ms,
           gelesen_am      = SYSDATE
     WHERE medium_id = p_medium_id;
    IF SQL%ROWCOUNT = 0 THEN
      INSERT INTO ka_text (medium_id, text, zeichen, woerter, sprache, sprache_quelle, sprache_abstand, sprachen,
                           befunde, pruefsumme, ordx_version, dauer_ms)
      VALUES (p_medium_id, l_text, l_zeichen, l_woerter, s.code, l_quelle, s.abstand, s.sprachen,
              l_befunde, p_pruefsumme, l_version, l_ms);
    END IF;
    IF l_text IS NULL THEN
      p_meldung := kurz('kein Text: ' || REPLACE(l_befunde, c_zeile, '; '), 2000);
    ELSE
      p_meldung := kurz(l_zeichen || ' Zeichen, ' || l_woerter || ' Woerter, Sprache ' ||
                        CASE l_quelle WHEN 'DATEI'   THEN s.code || ' (Angabe in der Datei)'
                                      WHEN 'ERKANNT' THEN s.code || ' (erkannt, Vorsprung ' || s.abstand || ')'
                                      ELSE 'unbestimmt (' || NVL(s.sprachen, '-') || ')' END ||
                        CASE WHEN l_befunde IS NOT NULL THEN '; ' || REPLACE(l_befunde, c_zeile, '; ') END, 2000);
    END IF;
    frei(l_text);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_text);
      ROLLBACK TO SAVEPOINT ka_volltext_anlegen;
      RAISE;
  END anlegen;

  -- ----------------------------------------------------- lesen, nachholen

  FUNCTION lesen(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_id      NUMBER;
    l_art     VARCHAR2(10);
    l_sha     VARCHAR2(64);
    l_meldung VARCHAR2(4000);
    l_warnung VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT k.medium_id, k.art, k.pruefsumme INTO l_id, l_art, l_sha
        FROM ka_medium k
       WHERE k.kennung = UPPER(TRIM(p_kennung))
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20860, 'KA_VOLLTEXT: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
    END;
    IF l_art <> 'DOKUMENT' THEN
      RAISE_APPLICATION_ERROR(-20861, 'KA_VOLLTEXT: ' || UPPER(TRIM(p_kennung)) || ' ist kein Dokument (Art ' ||
                                      l_art || ') - Text haben nur Dokumente');
    END IF;
    anlegen(l_id, l_sha, l_meldung, l_warnung);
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
    SELECT CASE WHEN t.pruefsumme = k.pruefsumme
                 AND REGEXP_SUBSTR(t.ordx_version, '^[0-9]+[.][0-9]+') = l_stellen THEN 'JA' ELSE 'NEIN' END
      INTO l_ja
      FROM ka_medium k JOIN ka_text t ON t.medium_id = k.medium_id
     WHERE k.kennung = UPPER(TRIM(p_kennung));
    RETURN l_ja;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN NULL;
  END aktuell;

  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE) IS
    TYPE t_liste IS TABLE OF VARCHAR2(20);
    l_kennung t_liste;
    l_alles   PLS_INTEGER := CASE WHEN NVL(p_alles, FALSE) THEN 1 ELSE 0 END;
    l_stellen VARCHAR2(20) := stellen(ordx.ordx_info.version);
    l_meldung VARCHAR2(4000);
    l_gelesen PLS_INTEGER := 0;
    l_warn    PLS_INTEGER := 0;
    l_fehler  PLS_INTEGER := 0;
    l_inhalt  PLS_INTEGER;
    l_text    PLS_INTEGER;
    l_t0      TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    SELECT k.kennung BULK COLLECT INTO l_kennung
      FROM ka_medium k
      LEFT JOIN ka_text t ON t.medium_id = k.medium_id
     WHERE k.art = 'DOKUMENT'
       AND k.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER')
       AND (l_alles = 1 OR t.medium_id IS NULL OR t.pruefsumme IS NULL
            OR t.pruefsumme <> NVL(k.pruefsumme, '-')
            OR NVL(REGEXP_SUBSTR(t.ordx_version, '^[0-9]+[.][0-9]+'), '-') <> l_stellen)
     ORDER BY k.kennung;
    SELECT COUNT(*) INTO l_inhalt
      FROM ka_medium k
     WHERE k.art = 'DOKUMENT' AND k.status IN ('GELADEN', 'ANALYSIERT', 'FEHLER');
    FOR i IN 1 .. l_kennung.COUNT LOOP
      BEGIN
        l_meldung := lesen(l_kennung(i));
        l_gelesen := l_gelesen + 1;
        IF INSTR(l_meldung, ' - WARNUNG: ') > 0 THEN
          l_warn := l_warn + 1;
        END IF;
        DBMS_OUTPUT.PUT_LINE(RPAD(l_kennung(i), 9) || 'TEXT      ' || SUBSTR(l_meldung, 1, 200));
      EXCEPTION
        WHEN OTHERS THEN
          ROLLBACK;
          l_fehler := l_fehler + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(l_kennung(i), 9) || 'FEHLER    ' || SUBSTR(SQLERRM, 1, 300));
      END;
    END LOOP;
    SELECT COUNT(*) INTO l_text FROM ka_text WHERE zeichen > 0;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Texte: ' || l_gelesen || ' gelesen (' || l_warn || ' mit Warnung), ' ||
                         (l_inhalt - l_kennung.COUNT) || ' waren aktuell   Fehler: ' || l_fehler ||
                         '   Archiv: ' || l_text || ' Dokumente mit Text   Dauer: ' ||
                         TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s');
  END nachholen;

  -- -------------------------------------------------------------- Angaben

  FUNCTION angaben(p_medium_id NUMBER) RETURN VARCHAR2 IS
    l_rid ROWID;
    l_c   CLOB;
    l_x   XMLTYPE;
    l_r   VARCHAR2(12000);
    -- je Text des Dokuments "name: wert"; ein Listeneintrag (rdf:li) heisst wie
    -- sein Feld, ein Feld des comments-XML wie sein Attribut name oder id.
    -- Dynamisch, damit ein XQuery, das eine andere Fassung von XML DB ablehnt,
    -- nicht das Paket ungueltig macht
    c_xq  CONSTANT VARCHAR2(1000) :=
      'SELECT XMLCAST(XMLQUERY(''substring(string-join('
      || 'for $t in $d//text() where normalize-space($t) != "" return concat('
      || 'if ($t/../@name) then string($t/../@name) else if ($t/../@id) then string($t/../@id) '
      || 'else if (local-name($t/..) = "li") then local-name($t/../../..) else local-name($t/..), '
      || '": ", normalize-space($t)), " | "), 1, 3000)'' '
      || 'PASSING :x AS "d" RETURNING CONTENT) AS VARCHAR2(4000)) FROM dual';
  BEGIN
    BEGIN
      SELECT s.ROWID INTO l_rid FROM ka_suchtext s WHERE s.medium_id = p_medium_id;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN NULL;
    END;
    DBMS_LOB.CREATETEMPORARY(l_c, TRUE);
    ka_suchtext_dok(l_rid, l_c);
    BEGIN
      l_x := XMLTYPE(l_c);
      EXECUTE IMMEDIATE c_xq INTO l_r USING l_x;
    EXCEPTION
      WHEN OTHERS THEN
        -- ohne XQuery: nur die Auszeichnung weg
        l_r := REGEXP_REPLACE(DBMS_LOB.SUBSTR(l_c, 3000, 1), '<[^>]*>', ' ');
        l_r := TRIM(REGEXP_REPLACE(l_r, '[[:space:]]+', ' '));
    END;
    frei(l_c);
    RETURN kurz(l_r, 4000);
  END angaben;

  FUNCTION angaben(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_id NUMBER;
  BEGIN
    SELECT k.medium_id INTO l_id FROM ka_medium k WHERE k.kennung = UPPER(TRIM(p_kennung));
    RETURN angaben(l_id);
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20860, 'KA_VOLLTEXT: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
  END angaben;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '7c';
  END stand;

END ka_volltext;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
