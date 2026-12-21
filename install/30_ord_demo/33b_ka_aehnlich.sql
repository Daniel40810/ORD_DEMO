-- ===========================================================================
-- ORD_DEMO - Stufe 6b / 33b: Paket KA_AEHNLICH (Merkmale und Aehnlichkeit)
--
-- Sucht im Kuestenarchiv Bilder und Filme, die einem Bild, einer Farbe oder
-- vorgegebenen Merkmalen aehnlich sind, nach SQL/MM Still Image (ORDX_SI).
-- Beispiele (als ORD_DEMO):
--   SELECT * FROM TABLE(ka_aehnlich.zu_medium('B01'));
--   SELECT * FROM TABLE(ka_aehnlich.zu_medium('B01', p_textur => 0, p_anzahl => 5));
--   SELECT * FROM TABLE(ka_aehnlich.zu_medium('V01', p_sammlung => 'LEUCHTTURM'));
--   SELECT * FROM TABLE(ka_aehnlich.zu_farbe('6484B1'));       -- im Mittel dieses Blau
--   SELECT * FROM TABLE(ka_aehnlich.zu_farbe('6484B1', 20));   -- mindestens 20 Prozent davon
--   SELECT * FROM TABLE(ka_aehnlich.zu_bild(blob_mit_einem_bild));
--   SELECT * FROM TABLE(ka_aehnlich.farben('B01'));            -- Histogramm mit Farbnamen
--   SELECT * FROM TABLE(ka_aehnlich.paletten('B01'));          -- Paletten aus COLOR_ADMIN
--
-- Score: 0 = gleich, 100 = voellig verschieden. SCORE ist das mit den vier
-- Gewichten gewogene Mittel der Einzelscores FARBE, HISTOGRAMM, POSITION und
-- TEXTUR; ein Einzelscore ohne Wert zaehlt nicht mit. Gespeichert wird kein
-- Score: Jede Suche rechnet neu. Die Merkmale beschreiben Farbe, Aufteilung
-- und Struktur - was auf dem Bild zu sehen ist, wissen sie nicht. Fuer das
-- Motiv grenzt p_sammlung ein.
--
-- Die Merkmale selbst stehen in KA_BILD.STILLIMAGE und KA_VIDEO.STILLIMAGE
-- (Herkunft in KA_MERKMAL, als Zahlen in der Sicht KA_BILDMERKMALE). KA_LADEN
-- rechnet sie im Schritt MERKMALE; nachholen fuellt ein Archiv, das vorher
-- geladen wurde (@install/merkmale.sql). Medien ohne Merkmale kommen in
-- keinem Ergebnis vor.
--
-- COLOR_ADMIN: farbname, farben (Spalten NAME, ABSTAND) und paletten lesen das
-- Schema COLOR_ADMIN, wenn es da ist (SELECT hat dort PUBLIC). Ohne dieses
-- Schema bleiben die Namen NULL, und paletten wirft ORA-20825.
--
-- Fehler: ORA-20820 Medium fehlt, 20821 Medium ohne Merkmale oder ohne
-- lesbares Bild, 20822 Gewicht ungueltig, 20823 Farbe ungueltig, 20824 Anteil
-- oder Anzahl ungueltig, 20825 COLOR_ADMIN nicht lesbar. Fehler von ORDX
-- kommen unveraendert als ORA-207xx durch (z. B. ORA-20702: kein Bild).
--
-- AUTHID DEFINER wie KA_LADEN und KA_ABLEITEN.
-- ===========================================================================

PROMPT
PROMPT === 33b ORD_DEMO: Paket KA_AEHNLICH ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_aehnlich AUTHID DEFINER AS

  -- ein Medium im Ergebnis einer Suche; RANG 1 ist das aehnlichste
  TYPE t_treffer IS RECORD (
    rang       NUMBER,
    medium_id  NUMBER,
    kennung    VARCHAR2(20),
    art        VARCHAR2(10),
    titel      VARCHAR2(200),
    sammlung   VARCHAR2(30),
    score      NUMBER,
    farbe      NUMBER,
    histogramm NUMBER,
    position   NUMBER,
    textur     NUMBER,
    aktuell    VARCHAR2(4));
  TYPE t_trefferliste IS TABLE OF t_treffer;

  -- eine Farbe eines Histogramms; NAME und ABSTAND aus COLOR_ADMIN
  TYPE t_farbe IS RECORD (
    nr      NUMBER,
    farbe   VARCHAR2(6),
    rot     NUMBER,
    gruen   NUMBER,
    blau    NUMBER,
    anteil  NUMBER,
    name    VARCHAR2(100),
    abstand NUMBER);
  TYPE t_farbliste IS TABLE OF t_farbe;

  -- eine Palette von COLOR_ADMIN im Vergleich mit einem Bild
  TYPE t_palette IS RECORD (
    rang         NUMBER,
    palette_id   NUMBER,
    name         VARCHAR2(100),
    beschreibung VARCHAR2(500),
    farben       NUMBER,
    score        NUMBER,
    deckung      NUMBER,
    nutzung      NUMBER);
  TYPE t_palettenliste IS TABLE OF t_palette;

  -- Stand des Pakets: '6b'
  FUNCTION stand RETURN VARCHAR2;

  -- --------------------------------------------------------------- Suche
  -- Gewichte ab 0, mindestens eines ueber 0 (NULL = 0). p_sammlung: Kuerzel,
  -- NULL = alle. p_anzahl: hoechstens so viele Treffer, NULL = alle.

  -- aehnlich zu einem Medium des Archivs (es selbst ist nicht dabei, eine
  -- Dublette schon)
  FUNCTION zu_medium(p_kennung    VARCHAR2,
                     p_farbe      NUMBER   DEFAULT 1,
                     p_histogramm NUMBER   DEFAULT 1,
                     p_position   NUMBER   DEFAULT 1,
                     p_textur     NUMBER   DEFAULT 1,
                     p_sammlung   VARCHAR2 DEFAULT NULL,
                     p_anzahl     NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED;

  -- aehnlich zu einem fremden Bild (jedes Bildformat, das ORDX liest)
  FUNCTION zu_bild(p_bild       BLOB,
                   p_farbe      NUMBER   DEFAULT 1,
                   p_histogramm NUMBER   DEFAULT 1,
                   p_position   NUMBER   DEFAULT 1,
                   p_textur     NUMBER   DEFAULT 1,
                   p_sammlung   VARCHAR2 DEFAULT NULL,
                   p_anzahl     NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED;

  -- aehnlich zu Merkmalen in der Textform "farbe|histogramm|positionen|textur";
  -- jeder Teil darf leer sein (siehe ORDX_FORMAT)
  FUNCTION zu_merkmalen(p_merkmale   VARCHAR2,
                        p_farbe      NUMBER   DEFAULT 1,
                        p_histogramm NUMBER   DEFAULT 1,
                        p_position   NUMBER   DEFAULT 1,
                        p_textur     NUMBER   DEFAULT 1,
                        p_sammlung   VARCHAR2 DEFAULT NULL,
                        p_anzahl     NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED;

  -- nach einer Farbe (RRGGBB, auch mit #). Ohne p_anteil zaehlt die
  -- Durchschnittsfarbe; mit p_anteil (ueber 0 bis 100) das Histogramm: SCORE 0
  -- heisst, mindestens so viel Prozent des Bildes haben genau diese Farbe
  FUNCTION zu_farbe(p_farbe    VARCHAR2,
                    p_anteil   NUMBER   DEFAULT NULL,
                    p_sammlung VARCHAR2 DEFAULT NULL,
                    p_anzahl   NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED;

  -- Merkmale eines Mediums als Text (ORA-20821, wenn es keine hat)
  FUNCTION merkmale_von(p_kennung VARCHAR2) RETURN VARCHAR2;

  -- -------------------------------------------------- Farben und Paletten

  -- Histogramm eines Mediums als Zeilen, der groesste Anteil zuerst
  FUNCTION farben(p_kennung VARCHAR2) RETURN t_farbliste PIPELINED;

  -- 1, wenn COLOR_ADMIN lesbar ist, sonst 0
  FUNCTION mit_color_admin RETURN NUMBER;

  -- Name der naechsten Farbe in COLOR_ADMIN; NULL ohne COLOR_ADMIN
  FUNCTION farbname(p_farbe VARCHAR2) RETURN VARCHAR2;

  -- Paletten von COLOR_ADMIN, die beste zuerst. DECKUNG: wie weit die Farben
  -- des Bildes im Mittel (nach Anteil) von der naechsten Palettenfarbe weg
  -- sind; NUTZUNG: wie weit die Palettenfarben im Mittel von der naechsten
  -- Bildfarbe (ab 1 Prozent Anteil) weg sind; SCORE: Mittel aus beiden.
  -- Nur mit DECKUNG gewaenne immer die Palette mit den meisten Farben.
  FUNCTION paletten(p_kennung VARCHAR2) RETURN t_palettenliste PIPELINED;

  -- ---------------------------------------------------- Merkmale rechnen

  -- Merkmale eines Mediums neu rechnen; schreibt fest
  PROCEDURE rechnen(p_kennung VARCHAR2);

  -- Fehlende und veraltete Merkmale aller Medien (p_alles TRUE: alle).
  -- Fehler einzelner Medien stehen in DBMS_OUTPUT und halten nicht an.
  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE);

  -- Fuer KA_LADEN: Merkmale in der Transaktion des Mediums, schreibt NICHT
  -- fest. p_pruefsumme: SHA-256 des Originals, die beim Laden noch nicht im
  -- Kopfsatz steht. p_meldung: Text fuer das Protokoll. Wirft bei Fehlern.
  PROCEDURE merkmale_anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2);

END ka_aehnlich;
/

CREATE OR REPLACE PACKAGE BODY ka_aehnlich AS

  c_nls CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';

  TYPE t_zahlen   IS TABLE OF NUMBER INDEX BY PLS_INTEGER;
  TYPE t_nummern  IS TABLE OF NUMBER;
  TYPE t_texte    IS TABLE OF VARCHAR2(500);

  -- Farbe mit Anteil, zum Rechnen
  TYPE t_punkt IS RECORD (
    farbe  VARCHAR2(6),
    r      PLS_INTEGER,
    g      PLS_INTEGER,
    b      PLS_INTEGER,
    anteil NUMBER);
  TYPE t_punkte IS TABLE OF t_punkt INDEX BY PLS_INTEGER;

  -- nach einem Schluessel sortiert (Score mit fuehrenden Nullen, dann Kennung)
  TYPE t_sortiert IS TABLE OF t_treffer INDEX BY VARCHAR2(60);
  TYPE t_paletten_sortiert IS TABLE OF t_palette INDEX BY VARCHAR2(60);

  -- Farben aus COLOR_ADMIN
  TYPE t_farbtafel IS RECORD (
    r    t_nummern,
    g    t_nummern,
    b    t_nummern,
    name t_texte);

  -- --------------------------------------------------------------- Hilfen

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  FUNCTION zahl_text(p_zahl NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN RTRIM(TO_CHAR(ROUND(p_zahl, 4), 'FM999999999999990D9999', c_nls), '.');
  END zahl_text;

  FUNCTION text_zahl(p_text VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN TO_NUMBER(p_text, '99999990D9999', c_nls);
  END text_zahl;

  -- Teil p_nr eines Textes mit Trennern
  FUNCTION teil(p_text VARCHAR2, p_nr PLS_INTEGER, p_trenner VARCHAR2 DEFAULT '|') RETURN VARCHAR2 IS
    l_von PLS_INTEGER := CASE WHEN p_nr = 1 THEN 1 ELSE INSTR(p_text, p_trenner, 1, p_nr - 1) + 1 END;
    l_bis PLS_INTEGER := INSTR(p_text, p_trenner, 1, p_nr);
  BEGIN
    RETURN SUBSTR(p_text, l_von, CASE WHEN l_bis = 0 THEN LENGTH(p_text) + 1 ELSE l_bis END - l_von);
  END teil;

  -- RRGGBB in Grossbuchstaben, ohne #; sonst ORA-20823
  FUNCTION farbe_von(p_farbe VARCHAR2) RETURN VARCHAR2 IS
    l_farbe VARCHAR2(4000) := UPPER(LTRIM(LTRIM(RTRIM(p_farbe)), '#'));
  BEGIN
    IF l_farbe IS NULL OR NOT REGEXP_LIKE(l_farbe, '^[0-9A-F]{6}$') THEN
      RAISE_APPLICATION_ERROR(-20823, 'KA_AEHNLICH: Farbe ' || NVL(SUBSTR(p_farbe, 1, 50), '(leer)') ||
                                      ' (sechs Hexziffern RRGGBB erwartet)');
    END IF;
    RETURN l_farbe;
  END farbe_von;

  FUNCTION punkt_von(p_farbe VARCHAR2, p_anteil NUMBER) RETURN t_punkt IS
    p t_punkt;
  BEGIN
    p.farbe  := p_farbe;
    p.r      := TO_NUMBER(SUBSTR(p_farbe, 1, 2), 'XX');
    p.g      := TO_NUMBER(SUBSTR(p_farbe, 3, 2), 'XX');
    p.b      := TO_NUMBER(SUBSTR(p_farbe, 5, 2), 'XX');
    p.anteil := p_anteil;
    RETURN p;
  END punkt_von;

  -- Quadrat des Abstands zweier Farben (0 bis 195075)
  FUNCTION quadrat(a t_punkt, p_r PLS_INTEGER, p_g PLS_INTEGER, p_b PLS_INTEGER) RETURN PLS_INTEGER IS
  BEGIN
    RETURN (a.r - p_r) * (a.r - p_r) + (a.g - p_g) * (a.g - p_g) + (a.b - p_b) * (a.b - p_b);
  END quadrat;

  -- Abstand aus dem Quadrat, Schwarz zu Weiss = 100 (wie der Score der Farbe)
  FUNCTION abstand(p_quadrat NUMBER) RETURN NUMBER IS
  BEGIN
    RETURN 100 * SQRT(p_quadrat / 195075);
  END abstand;

  -- Histogramm "RRGGBB:Anteil ..." als Farben
  FUNCTION histogramm_von(p_merkmale VARCHAR2) RETURN t_punkte IS
    l_text   VARCHAR2(4000) := teil(p_merkmale, 2);
    l_punkte t_punkte;
    l_von    PLS_INTEGER := 1;
    l_bis    PLS_INTEGER;
  BEGIN
    WHILE l_von <= NVL(LENGTH(l_text), 0) LOOP
      l_bis := INSTR(l_text, ' ', l_von);
      IF l_bis = 0 THEN
        l_bis := LENGTH(l_text) + 1;
      END IF;
      l_punkte(l_punkte.COUNT + 1) := punkt_von(SUBSTR(l_text, l_von, 6),
                                                text_zahl(SUBSTR(l_text, l_von + 7, l_bis - l_von - 7)));
      l_von := l_bis + 1;
    END LOOP;
    RETURN l_punkte;
  END histogramm_von;

  FUNCTION merkmale_von(p_kennung VARCHAR2) RETURN VARCHAR2 IS
    l_kennung VARCHAR2(4000) := UPPER(LTRIM(RTRIM(p_kennung)));
    l_art     VARCHAR2(10);
    l_status  VARCHAR2(12);
    l_text    VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT m.art, m.status,
             COALESCE(ordx.ordx_si.merkmalstext(b.stillimage), ordx.ordx_si.merkmalstext(v.stillimage))
        INTO l_art, l_status, l_text
        FROM ka_medium m
        LEFT JOIN ka_bild b  ON b.medium_id = m.medium_id
        LEFT JOIN ka_video v ON v.medium_id = m.medium_id
       WHERE m.kennung = l_kennung;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20820, 'KA_AEHNLICH: Medium ' || NVL(SUBSTR(p_kennung, 1, 50), '(leer)') ||
                                        ' gibt es nicht');
    END;
    IF l_text IS NULL THEN
      RAISE_APPLICATION_ERROR(-20821, 'KA_AEHNLICH: ' || l_kennung || ' hat keine Merkmale (Art ' || l_art ||
        ', Status ' || l_status ||
        CASE WHEN l_art IN ('BILD', 'VIDEO') AND l_status = 'ANALYSIERT' THEN '; ka_aehnlich.nachholen' END || ')');
    END IF;
    RETURN l_text;
  END merkmale_von;

  -- --------------------------------------------------------------- Suche

  PROCEDURE gewicht_pruefen(p_name VARCHAR2, p_gewicht NUMBER) IS
  BEGIN
    IF p_gewicht < 0 THEN
      RAISE_APPLICATION_ERROR(-20822, 'KA_AEHNLICH: Gewicht ' || p_name || ' ist ' || zahl_text(p_gewicht) ||
                                      ' (Zahl ab 0 erwartet)');
    END IF;
  END gewicht_pruefen;

  -- vergleicht p_merkmale mit allen Medien und sortiert; p_ohne: Kennung, die
  -- nicht ins Ergebnis kommt
  FUNCTION suchen(p_merkmale VARCHAR2, p_farbe NUMBER, p_histogramm NUMBER, p_position NUMBER, p_textur NUMBER,
                  p_sammlung VARCHAR2, p_anzahl NUMBER, p_ohne VARCHAR2) RETURN t_trefferliste IS
    l_gewicht  t_zahlen;
    l_score    t_zahlen;
    l_summe    NUMBER;
    l_teiler   NUMBER;
    l_text     VARCHAR2(32767);
    l_t        t_treffer;
    l_sortiert t_sortiert;
    l_key      VARCHAR2(60);
    l_liste    t_trefferliste := t_trefferliste();
  BEGIN
    gewicht_pruefen('Farbe', p_farbe);
    gewicht_pruefen('Histogramm', p_histogramm);
    gewicht_pruefen('Position', p_position);
    gewicht_pruefen('Textur', p_textur);
    l_gewicht(1) := NVL(p_farbe, 0);
    l_gewicht(2) := NVL(p_histogramm, 0);
    l_gewicht(3) := NVL(p_position, 0);
    l_gewicht(4) := NVL(p_textur, 0);
    IF l_gewicht(1) + l_gewicht(2) + l_gewicht(3) + l_gewicht(4) = 0 THEN
      RAISE_APPLICATION_ERROR(-20822, 'KA_AEHNLICH: mindestens ein Gewicht muss ueber 0 sein');
    END IF;
    IF p_anzahl < 1 OR p_anzahl <> TRUNC(p_anzahl) THEN
      RAISE_APPLICATION_ERROR(-20824, 'KA_AEHNLICH: Anzahl ' || zahl_text(p_anzahl) || ' (ganze Zahl ab 1 erwartet)');
    END IF;

    FOR k IN (SELECT x.medium_id, x.kennung, x.art, x.titel, x.sammlung, x.merkmale, x.aktuell
                FROM ka_bildmerkmale x
               WHERE (p_sammlung IS NULL OR x.sammlung = UPPER(LTRIM(RTRIM(p_sammlung))))
                 AND (p_ohne IS NULL OR x.kennung <> p_ohne)) LOOP
      l_text := ordx.ordx_format.aehnlichkeit(p_merkmale, k.merkmale);
      IF SUBSTR(l_text, 1, 1) = '{' THEN
        ordx.ordx_fehler.pruefen(l_text);
      END IF;
      l_summe  := 0;
      l_teiler := 0;
      FOR i IN 1 .. 4 LOOP
        l_score(i) := text_zahl(teil(l_text, i, ';'));
        IF l_score(i) IS NOT NULL THEN
          l_summe  := l_summe + l_gewicht(i) * l_score(i);
          l_teiler := l_teiler + l_gewicht(i);
        END IF;
      END LOOP;
      IF l_teiler > 0 THEN
        l_t.medium_id  := k.medium_id;
        l_t.kennung    := k.kennung;
        l_t.art        := k.art;
        l_t.titel      := k.titel;
        l_t.sammlung   := k.sammlung;
        l_t.score      := ROUND(l_summe / l_teiler, 4);
        l_t.farbe      := l_score(1);
        l_t.histogramm := l_score(2);
        l_t.position   := l_score(3);
        l_t.textur     := l_score(4);
        l_t.aktuell    := k.aktuell;
        l_sortiert(TO_CHAR(l_t.score * 10000, 'FM0000000') || k.kennung) := l_t;
      END IF;
    END LOOP;

    l_key := l_sortiert.FIRST;
    WHILE l_key IS NOT NULL AND (p_anzahl IS NULL OR l_liste.COUNT < p_anzahl) LOOP
      l_t      := l_sortiert(l_key);
      l_t.rang := l_liste.COUNT + 1;
      l_liste.EXTEND;
      l_liste(l_liste.COUNT) := l_t;
      l_key := l_sortiert.NEXT(l_key);
    END LOOP;
    RETURN l_liste;
  END suchen;

  FUNCTION zu_medium(p_kennung    VARCHAR2,
                     p_farbe      NUMBER   DEFAULT 1,
                     p_histogramm NUMBER   DEFAULT 1,
                     p_position   NUMBER   DEFAULT 1,
                     p_textur     NUMBER   DEFAULT 1,
                     p_sammlung   VARCHAR2 DEFAULT NULL,
                     p_anzahl     NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED IS
    l_liste t_trefferliste;
  BEGIN
    l_liste := suchen(merkmale_von(p_kennung), p_farbe, p_histogramm, p_position, p_textur, p_sammlung, p_anzahl,
                      UPPER(LTRIM(RTRIM(p_kennung))));
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW (l_liste(i));
    END LOOP;
    RETURN;
  END zu_medium;

  FUNCTION zu_bild(p_bild       BLOB,
                   p_farbe      NUMBER   DEFAULT 1,
                   p_histogramm NUMBER   DEFAULT 1,
                   p_position   NUMBER   DEFAULT 1,
                   p_textur     NUMBER   DEFAULT 1,
                   p_sammlung   VARCHAR2 DEFAULT NULL,
                   p_anzahl     NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED IS
    l_json  VARCHAR2(32767);
    l_liste t_trefferliste;
  BEGIN
    l_json := ordx.ordx_format.merkmale(p_bild, NULL);
    ordx.ordx_fehler.pruefen(l_json);
    l_liste := suchen(ordx.ordx_format.wert(l_json, 'farbe') || '|' || ordx.ordx_format.wert(l_json, 'histogramm') ||
                      '|' || ordx.ordx_format.wert(l_json, 'positionen') || '|' ||
                      ordx.ordx_format.wert(l_json, 'textur'),
                      p_farbe, p_histogramm, p_position, p_textur, p_sammlung, p_anzahl, NULL);
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW (l_liste(i));
    END LOOP;
    RETURN;
  END zu_bild;

  FUNCTION zu_merkmalen(p_merkmale   VARCHAR2,
                        p_farbe      NUMBER   DEFAULT 1,
                        p_histogramm NUMBER   DEFAULT 1,
                        p_position   NUMBER   DEFAULT 1,
                        p_textur     NUMBER   DEFAULT 1,
                        p_sammlung   VARCHAR2 DEFAULT NULL,
                        p_anzahl     NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED IS
    l_liste t_trefferliste;
  BEGIN
    l_liste := suchen(p_merkmale, p_farbe, p_histogramm, p_position, p_textur, p_sammlung, p_anzahl, NULL);
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW (l_liste(i));
    END LOOP;
    RETURN;
  END zu_merkmalen;

  FUNCTION zu_farbe(p_farbe    VARCHAR2,
                    p_anteil   NUMBER   DEFAULT NULL,
                    p_sammlung VARCHAR2 DEFAULT NULL,
                    p_anzahl   NUMBER   DEFAULT NULL) RETURN t_trefferliste PIPELINED IS
    l_farbe VARCHAR2(6) := farbe_von(p_farbe);
    l_liste t_trefferliste;
  BEGIN
    IF p_anteil IS NULL THEN
      l_liste := suchen(l_farbe || '|||', 1, 0, 0, 0, p_sammlung, p_anzahl, NULL);
    ELSIF p_anteil <= 0 OR p_anteil > 100 THEN
      RAISE_APPLICATION_ERROR(-20824, 'KA_AEHNLICH: Anteil ' || zahl_text(p_anteil) ||
                                      ' (Prozent ueber 0 bis 100 erwartet)');
    ELSE
      l_liste := suchen('|' || l_farbe || ':' || zahl_text(p_anteil) || '||', 0, 1, 0, 0, p_sammlung, p_anzahl, NULL);
    END IF;
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW (l_liste(i));
    END LOOP;
    RETURN;
  END zu_farbe;

  -- -------------------------------------------------- Farben und Paletten
  -- COLOR_ADMIN immer dynamisch: Das Paket muss auch ohne das Schema gueltig
  -- sein. Beide Sichten sind klein (einige hundert Zeilen).

  FUNCTION mit_color_admin RETURN NUMBER IS
    l_n NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM color_admin.ca_color WHERE ROWNUM = 1' INTO l_n;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM color_admin.ca_palette_v WHERE ROWNUM = 1' INTO l_n;
    RETURN 1;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN 0;
  END mit_color_admin;

  -- benannte Farben; ohne COLOR_ADMIN eine leere Tafel
  FUNCTION farbtafel RETURN t_farbtafel IS
    l_t    t_farbtafel;
    l_r    t_nummern;
    l_g    t_nummern;
    l_b    t_nummern;
    l_name t_texte;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT r, g, b, SUBSTRB(color_name, 1, 100) FROM color_admin.ca_color'
                      || ' WHERE color_name IS NOT NULL ORDER BY color_id'
      BULK COLLECT INTO l_r, l_g, l_b, l_name;
    l_t.r    := l_r;
    l_t.g    := l_g;
    l_t.b    := l_b;
    l_t.name := l_name;
    RETURN l_t;
  EXCEPTION
    WHEN OTHERS THEN
      l_t.r    := t_nummern();
      l_t.g    := t_nummern();
      l_t.b    := t_nummern();
      l_t.name := t_texte();
      RETURN l_t;
  END farbtafel;

  -- Stelle der naechsten Farbe in der Tafel (NULL: leer) und ihr Abstand
  PROCEDURE naechste(p_tafel t_farbtafel, p t_punkt, p_stelle OUT PLS_INTEGER, p_abstand OUT NUMBER) IS
    l_q      PLS_INTEGER;
    l_bester PLS_INTEGER;
  BEGIN
    FOR i IN 1 .. p_tafel.r.COUNT LOOP
      l_q := quadrat(p, p_tafel.r(i), p_tafel.g(i), p_tafel.b(i));
      IF l_bester IS NULL OR l_q < l_bester THEN
        l_bester := l_q;
        p_stelle := i;
      END IF;
    END LOOP;
    p_abstand := ROUND(abstand(l_bester), 4);
  END naechste;

  FUNCTION farbname(p_farbe VARCHAR2) RETURN VARCHAR2 IS
    l_tafel   t_farbtafel;
    l_stelle  PLS_INTEGER;
    l_abstand NUMBER;
    l_farbe   VARCHAR2(6) := farbe_von(p_farbe);
  BEGIN
    l_tafel := farbtafel;
    naechste(l_tafel, punkt_von(l_farbe, 0), l_stelle, l_abstand);
    IF l_stelle IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN l_tafel.name(l_stelle);
  END farbname;

  FUNCTION farben(p_kennung VARCHAR2) RETURN t_farbliste PIPELINED IS
    l_punkte t_punkte;
    l_tafel  t_farbtafel;
    l_stelle PLS_INTEGER;
    l_f      t_farbe;
  BEGIN
    l_punkte := histogramm_von(merkmale_von(p_kennung));
    l_tafel  := farbtafel;
    FOR i IN 1 .. l_punkte.COUNT LOOP
      naechste(l_tafel, l_punkte(i), l_stelle, l_f.abstand);
      l_f.nr     := i;
      l_f.farbe  := l_punkte(i).farbe;
      l_f.rot    := l_punkte(i).r;
      l_f.gruen  := l_punkte(i).g;
      l_f.blau   := l_punkte(i).b;
      l_f.anteil := l_punkte(i).anteil;
      l_f.name   := NULL;
      IF l_stelle IS NOT NULL THEN
        l_f.name := l_tafel.name(l_stelle);
      END IF;
      PIPE ROW (l_f);
    END LOOP;
    RETURN;
  END farben;

  FUNCTION paletten(p_kennung VARCHAR2) RETURN t_palettenliste PIPELINED IS
    l_punkte t_punkte;
    l_id     t_nummern;
    l_name   t_texte;
    l_text   t_texte;
    l_r      t_nummern;
    l_g      t_nummern;
    l_b      t_nummern;
    l_von    PLS_INTEGER := 1;
    l_bis    PLS_INTEGER;
    l_q      PLS_INTEGER;
    l_bester PLS_INTEGER;
    l_summe  NUMBER;
    l_teiler NUMBER;
    l_p      t_palette;
    l_sortiert t_paletten_sortiert;
    l_key    VARCHAR2(60);
    l_rang   PLS_INTEGER := 0;
  BEGIN
    l_punkte := histogramm_von(merkmale_von(p_kennung));
    IF l_punkte.COUNT = 0 THEN
      RETURN;
    END IF;
    BEGIN
      EXECUTE IMMEDIATE 'SELECT palette_id, SUBSTRB(palette_name, 1, 100), SUBSTRB(description, 1, 500), r, g, b'
                        || ' FROM color_admin.ca_palette_v ORDER BY palette_id, sort_order'
        BULK COLLECT INTO l_id, l_name, l_text, l_r, l_g, l_b;
    EXCEPTION
      WHEN OTHERS THEN
        RAISE_APPLICATION_ERROR(-20825, 'KA_AEHNLICH: COLOR_ADMIN ist nicht lesbar (' ||
                                        SUBSTR(SQLERRM, 1, 200) || ')');
    END;
    WHILE l_von <= l_id.COUNT LOOP
      -- Farben l_von bis l_bis gehoeren zu einer Palette
      l_bis := l_von;
      WHILE l_bis < l_id.COUNT AND l_id(l_bis + 1) = l_id(l_von) LOOP
        l_bis := l_bis + 1;
      END LOOP;

      -- Bild -> Palette, nach Anteil gewogen
      l_summe  := 0;
      l_teiler := 0;
      FOR i IN 1 .. l_punkte.COUNT LOOP
        l_bester := NULL;
        FOR j IN l_von .. l_bis LOOP
          l_q := quadrat(l_punkte(i), l_r(j), l_g(j), l_b(j));
          IF l_bester IS NULL OR l_q < l_bester THEN
            l_bester := l_q;
          END IF;
        END LOOP;
        l_summe  := l_summe + l_punkte(i).anteil * abstand(l_bester);
        l_teiler := l_teiler + l_punkte(i).anteil;
      END LOOP;
      l_p.deckung := ROUND(l_summe / l_teiler, 4);

      -- Palette -> Bild, jede Palettenfarbe gleich; das Histogramm beginnt mit dem
      -- groessten Anteil, bei hoechstens 100 Farben ist der immer ab 1 Prozent
      l_summe := 0;
      FOR j IN l_von .. l_bis LOOP
        l_bester := NULL;
        FOR i IN 1 .. l_punkte.COUNT LOOP
          IF i = 1 OR l_punkte(i).anteil >= 1 THEN
            l_q := quadrat(l_punkte(i), l_r(j), l_g(j), l_b(j));
            IF l_bester IS NULL OR l_q < l_bester THEN
              l_bester := l_q;
            END IF;
          END IF;
        END LOOP;
        l_summe := l_summe + abstand(l_bester);
      END LOOP;
      l_p.nutzung := ROUND(l_summe / (l_bis - l_von + 1), 4);

      l_p.score        := ROUND((l_p.deckung + l_p.nutzung) / 2, 4);
      l_p.palette_id   := l_id(l_von);
      l_p.name         := l_name(l_von);
      l_p.beschreibung := l_text(l_von);
      l_p.farben       := l_bis - l_von + 1;
      l_sortiert(TO_CHAR(l_p.score * 10000, 'FM0000000') || TO_CHAR(l_id(l_von), 'FM0000000000')) := l_p;
      l_von := l_bis + 1;
    END LOOP;

    l_key := l_sortiert.FIRST;
    WHILE l_key IS NOT NULL LOOP
      l_rang   := l_rang + 1;
      l_p      := l_sortiert(l_key);
      l_p.rang := l_rang;
      PIPE ROW (l_p);
      l_key := l_sortiert.NEXT(l_key);
    END LOOP;
    RETURN;
  END paletten;

  -- ---------------------------------------------------- Merkmale rechnen

  -- rechnet und schreibt, ohne COMMIT; p_pruefsumme NULL: die des Kopfsatzes
  PROCEDURE anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2) IS
    l_kennung VARCHAR2(20);
    l_art     VARCHAR2(10);
    l_status  VARCHAR2(12);
    l_sha     VARCHAR2(64);
    l_bild    ORDSYS.ORDImage;
    l_merkmal ORDSYS.SI_StillImage;
    l_quelle  VARCHAR2(9);
    l_n       PLS_INTEGER;
    l_dauer   NUMBER;
    l_t0      TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    BEGIN
      -- gesperrter Kopfsatz: zwei Sitzungen rechnen nicht zugleich am selben Medium
      SELECT m.kennung, m.art, m.status, NVL(p_pruefsumme, m.pruefsumme)
        INTO l_kennung, l_art, l_status, l_sha
        FROM ka_medium m
       WHERE m.medium_id = p_medium_id
         FOR UPDATE;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20820, 'KA_AEHNLICH: Medium ' || p_medium_id || ' gibt es nicht');
    END;
    IF l_art = 'BILD' THEN
      l_quelle := 'BILD';
      SELECT COUNT(*) INTO l_n FROM ka_bild b WHERE b.medium_id = p_medium_id;
      IF l_n = 1 THEN
        SELECT b.bild INTO l_bild FROM ka_bild b WHERE b.medium_id = p_medium_id;
      END IF;
    ELSIF l_art = 'VIDEO' THEN
      l_quelle := 'STANDBILD';
      SELECT COUNT(*) INTO l_n FROM ka_video v WHERE v.medium_id = p_medium_id;
      IF l_n = 1 THEN
        SELECT v.standbild INTO l_bild FROM ka_video v WHERE v.medium_id = p_medium_id;
      END IF;
    END IF;
    IF l_bild IS NULL OR l_bild.source IS NULL THEN
      RAISE_APPLICATION_ERROR(-20821, 'KA_AEHNLICH: ' || l_kennung || ' hat kein Bild (Art ' || l_art || ', Status '
                                      || l_status || ')');
    END IF;
    l_merkmal := ordx.ordx_si.merkmalsbild(l_bild);
    l_dauer   := ms_seit(l_t0);
    IF l_quelle = 'BILD' THEN
      UPDATE ka_bild SET stillimage = l_merkmal WHERE medium_id = p_medium_id;
    ELSE
      UPDATE ka_video SET stillimage = l_merkmal WHERE medium_id = p_medium_id;
      l_sha := ordx.ordx_source.pruefsumme(l_bild.source);
    END IF;
    IF l_sha IS NULL THEN
      l_sha := ordx.ordx_source.pruefsumme(l_bild.source);
    END IF;
    UPDATE ka_merkmal
       SET quelle       = l_quelle,
           pruefsumme   = l_sha,
           ordx_version = ordx.ordx_info.version,
           dauer_ms     = l_dauer,
           benutzer     = USER,
           gerechnet_am = SYSDATE
     WHERE medium_id = p_medium_id;
    IF SQL%ROWCOUNT = 0 THEN
      INSERT INTO ka_merkmal (medium_id, quelle, pruefsumme, ordx_version, dauer_ms)
      VALUES (p_medium_id, l_quelle, l_sha, ordx.ordx_info.version, l_dauer);
    END IF;
    p_meldung := 'Farbe ' || SUBSTR(ordx.ordx_si.merkmalstext(l_merkmal), 1, 6) || ', ' ||
                 l_merkmal.colorsList_ora.COUNT || ' Farben' ||
                 CASE WHEN l_quelle = 'STANDBILD' THEN ', aus dem Standbild' END;
  END anlegen;

  PROCEDURE merkmale_anlegen(p_medium_id NUMBER, p_pruefsumme VARCHAR2, p_meldung OUT VARCHAR2) IS
  BEGIN
    SAVEPOINT ka_merkmale;
    anlegen(p_medium_id, p_pruefsumme, p_meldung);
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK TO SAVEPOINT ka_merkmale;
      RAISE;
  END merkmale_anlegen;

  PROCEDURE rechnen(p_kennung VARCHAR2) IS
    l_id      NUMBER;
    l_meldung VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT m.medium_id INTO l_id FROM ka_medium m WHERE m.kennung = UPPER(LTRIM(RTRIM(p_kennung)));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20820, 'KA_AEHNLICH: Medium ' || NVL(SUBSTR(p_kennung, 1, 50), '(leer)') ||
                                        ' gibt es nicht');
    END;
    merkmale_anlegen(l_id, NULL, l_meldung);
    COMMIT;
  END rechnen;

  PROCEDURE nachholen(p_alles BOOLEAN DEFAULT FALSE) IS
    l_t0       TIMESTAMP := SYSTIMESTAMP;
    l_ids      t_nummern;
    l_namen    t_texte;
    l_aktuell  NUMBER;
    l_neu      PLS_INTEGER := 0;
    l_da       PLS_INTEGER := 0;
    l_schlecht PLS_INTEGER := 0;
    l_meldung  VARCHAR2(4000);
  BEGIN
    SELECT m.medium_id, m.kennung BULK COLLECT INTO l_ids, l_namen
      FROM ka_medium m
     WHERE m.art IN ('BILD', 'VIDEO') AND m.status = 'ANALYSIERT'
     ORDER BY m.medium_id;
    FOR i IN 1 .. l_ids.COUNT LOOP
      BEGIN
        l_aktuell := 0;
        IF NOT NVL(p_alles, FALSE) THEN
          SELECT COUNT(*) INTO l_aktuell
            FROM ka_bildmerkmale x
           WHERE x.medium_id = l_ids(i) AND x.aktuell = 'JA';
        END IF;
        IF l_aktuell > 0 THEN
          l_da := l_da + 1;
        ELSE
          merkmale_anlegen(l_ids(i), NULL, l_meldung);
          COMMIT;
          l_neu := l_neu + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(l_namen(i), 9) || 'MERKMALE  ' || l_meldung);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SUBSTR(SQLERRM, 1, 200);
          ROLLBACK;
          l_schlecht := l_schlecht + 1;
          DBMS_OUTPUT.PUT_LINE(RPAD(l_namen(i), 9) || 'ohne Merkmale: ' || l_meldung);
      END;
    END LOOP;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Merkmale: ' || l_neu || ' gerechnet, ' || l_da || ' schon da   Fehler: ' || l_schlecht ||
                         '   Dauer: ' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s');
  END nachholen;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '6b';
  END stand;

END ka_aehnlich;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
