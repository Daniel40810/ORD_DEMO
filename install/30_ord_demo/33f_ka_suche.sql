-- ===========================================================================
-- ORD_DEMO - Stufe 7c / 33f: Paket KA_SUCHE (Volltextsuche im Archiv)
--
-- Sucht in beiden Text-Indizes: im Text der Dokumente (KA_TEXT) und in den
-- Angaben aller Medien (Titel, Schlagworte, Ort, Metadaten; KA_SUCHTEXT).
-- Beispiele (als ORD_DEMO):
--   SELECT * FROM TABLE(ka_suche.suche('Kutter Krabben'));
--   SELECT * FROM TABLE(ka_suche.suche('"Westerhever Sand" -Sturm'));
--   SELECT * FROM TABLE(ka_suche.suche('*turm*', p_art => 'DOKUMENT'));
--   SELECT * FROM TABLE(ka_suche.suche_umkreis('Kutter', 'BUESUM', 30000));
--   SELECT * FROM TABLE(ka_suche.suche_feld('Buesum', '//photoshop:City'));
--   SELECT ka_suche.ausschnitt('D01', 'Krabben') FROM dual;
--
-- Eingabe:
--   Kutter Krabben     alle Woerter, egal ob im Text oder in den Angaben
--   "Kutter Seeschwalbe"  genau diese Folge
--   *turm*  Strand*    Teil eines Wortes, mindestens zwei Buchstaben. Ohne
--                      Stern findet "Turm" kein "Leuchtturm": Oracle Text
--                      zerlegt zusammengesetzte Woerter nur im Index, nicht
--                      bei der Suche (Nachlauf B4)
--   -Sturm             nicht mit diesem Wort
-- Hoechstens zwoelf Woerter oder Folgen. Fuellwoerter (der, und, im ...)
-- zaehlen nicht. Gross und klein, Umlaut,
-- Umschrift und Umlaut ohne Punkte sind gleich (Buesum, Busum). Ein Wort
-- findet auch seine Beugungen (Seehund: Seehunde), der genaue Treffer zaehlt
-- mehr. Alle anderen Zeichen trennen Woerter oder fallen weg; die Suchsprache
-- von Oracle Text laesst sich nicht einschleusen.
--
-- Unscharf (p_unscharf): AUTO sucht erst genau und nur, wenn gar nichts
-- passt, noch einmal unscharf (Kuter: Kutter); JA immer, NEIN nie. Spalte
-- UNSCHARF sagt, woher ein Treffer kommt.
--
-- Punkte 1 bis 100 je Wort nach Oracle Text (der bessere der beiden Indizes;
-- Titel vor Schlagworten vor dem Rest), gemittelt ueber alle Woerter.
-- FUNDSTELLE: TEXT, ANGABEN oder BEIDE. AUSSCHNITT zeigt die Stelle, die
-- Fundworte in eckigen Klammern - aus dem Text, wenn dort etwas steht, sonst
-- aus den Angaben ("titel: ... | City: ...").
--
-- Umkreis: Abstand vom Ort zur Position in der Datei (KA_POSITION), ohne sie
-- zum Fundort laut Manifest. So kommen auch Dokumente vor, die selbst keine
-- Position tragen.
--
-- Fehler: ORA-20850 Suche ohne Wort (leer, nur Fuellwoerter, nur mit Minus),
-- 20851 Angabe ungueltig (Muster zu kurz, zu viele Woerter, p_unscharf, p_art,
-- p_anzahl, Feld), 20852 Oracle Text lehnt die Anfrage ab, 20853 Text-Index
-- fehlt oder ist gestoert (@install/volltext.sql), 20854 Ort oder Meter
-- ungueltig, 20855 Medium gibt es nicht.
--
-- AUTHID DEFINER wie KA_LADEN; liest nur.
-- ===========================================================================

PROMPT
PROMPT === 33f ORD_DEMO: Paket KA_SUCHE ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_suche AUTHID DEFINER AS

  -- Stand des Pakets: '7c'
  FUNCTION stand RETURN VARCHAR2;

  -- ein Medium im Ergebnis, das beste zuerst (gleiche Punkte nach Kennung)
  TYPE t_treffer IS RECORD (
    kennung    VARCHAR2(20),
    art        VARCHAR2(10),
    titel      VARCHAR2(200),
    ort        VARCHAR2(30),
    status     VARCHAR2(12),
    punkte     NUMBER,
    fundstelle VARCHAR2(7),
    unscharf   VARCHAR2(4),
    sprache    VARCHAR2(10),
    abstand_m  NUMBER,
    ausschnitt VARCHAR2(4000));
  TYPE t_trefferliste IS TABLE OF t_treffer;

  -- Suche in Text und Angaben. p_art: BILD, AUDIO, VIDEO, DOKUMENT oder NULL
  FUNCTION suche(p_text     VARCHAR2,
                 p_anzahl   NUMBER   DEFAULT 50,
                 p_art      VARCHAR2 DEFAULT NULL,
                 p_unscharf VARCHAR2 DEFAULT 'AUTO') RETURN t_trefferliste PIPELINED;

  -- dasselbe im Umkreis von p_meter Metern um einen Ort (Kuerzel)
  FUNCTION suche_umkreis(p_text     VARCHAR2,
                         p_ort      VARCHAR2,
                         p_meter    NUMBER,
                         p_anzahl   NUMBER   DEFAULT 50,
                         p_art      VARCHAR2 DEFAULT NULL,
                         p_unscharf VARCHAR2 DEFAULT 'AUTO') RETURN t_trefferliste PIPELINED;

  -- Suche in einem Feld der Angaben: TITEL, SCHLAGWORTE, BESCHREIBUNG, ORT,
  -- GEMEINDE, REGION, DATEI, KENNUNG oder ein Pfad mit den Praefixen des
  -- Dokuments (//dc:title, //photoshop:City, //Make, //keyword). Nicht unscharf
  FUNCTION suche_feld(p_text   VARCHAR2,
                      p_feld   VARCHAR2,
                      p_anzahl NUMBER   DEFAULT 50,
                      p_art    VARCHAR2 DEFAULT NULL) RETURN t_trefferliste PIPELINED;

  -- Ausschnitt mit den Fundworten in Klammern, aus dem Text eines Dokuments,
  -- sonst aus den Angaben
  FUNCTION ausschnitt(p_kennung VARCHAR2, p_text VARCHAR2) RETURN VARCHAR2;

  -- Was Oracle Text je Wort gefragt wird, eine Zeile je Wort und Index (zum
  -- Nachsehen)
  FUNCTION anfrage(p_text VARCHAR2, p_unscharf VARCHAR2 DEFAULT 'NEIN') RETURN VARCHAR2;

END ka_suche;
/

CREATE OR REPLACE PACKAGE BODY ka_suche AS

  c_zeile      CONSTANT VARCHAR2(1)  := CHR(10);
  c_hoechstens CONSTANT PLS_INTEGER  := 12;      -- Woerter je Suche
  c_toleranz   CONSTANT NUMBER       := 0.05;
  c_zitat      CONSTANT VARCHAR2(40) := UNISTR('\201E\201C\201D\00AB\00BB');   -- typografische Anfuehrungszeichen

  -- Teil einer Suche. ART: WORT (nur Buchstaben: mit Stamm und unscharf),
  -- FOLGE (genau so, auch Zahlen und Worte mit Bindestrich), MUSTER (mit %)
  TYPE t_teil IS RECORD (
    art   VARCHAR2(6),
    wort  VARCHAR2(1000),
    nicht BOOLEAN);
  TYPE t_teile IS TABLE OF t_teil INDEX BY PLS_INTEGER;

  -- Punkte je medium_id
  TYPE t_punkte IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  TYPE t_fund IS RECORD (
    summe   NUMBER,
    text    BOOLEAN,
    angaben BOOLEAN);
  TYPE t_funde IS TABLE OF t_fund INDEX BY PLS_INTEGER;

  -- ------------------------------------------------------------- Eingabe

  FUNCTION ist_fuellwort(p_wort VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN INSTR(' ' || ka_volltext.stoppwoerter || ' ', ' ' || LOWER(p_wort) || ' ') > 0;
  END ist_fuellwort;

  PROCEDURE teil_dazu(p_teile IN OUT NOCOPY t_teile, p_art VARCHAR2, p_wort VARCHAR2, p_nicht BOOLEAN) IS
    t t_teil;
  BEGIN
    IF p_teile.COUNT >= c_hoechstens THEN
      RAISE_APPLICATION_ERROR(-20851, 'KA_SUCHE: hoechstens ' || c_hoechstens || ' Woerter je Suche');
    END IF;
    t.art   := p_art;
    t.wort  := p_wort;
    t.nicht := p_nicht;
    p_teile(p_teile.COUNT + 1) := t;
  END teil_dazu;

  -- ein Wort der Eingabe, ohne Leerraum und Anfuehrungszeichen
  PROCEDURE wort_dazu(p_teile IN OUT NOCOPY t_teile, p_wort VARCHAR2, p_nicht BOOLEAN) IS
    l_w     VARCHAR2(1000) := p_wort;
    l_stueck VARCHAR2(1000);
    l_i     PLS_INTEGER := 1;
  BEGIN
    IF INSTR(l_w, '*') > 0 THEN
      -- Muster: in Klammern gaelte das % nicht, deshalb nur Buchstaben und
      -- Ziffern; an allem anderen wird getrennt
      l_w := REGEXP_REPLACE(l_w, '[^[:alnum:]*]+', ' ');
      LOOP
        l_stueck := REGEXP_SUBSTR(l_w, '[^ ]+', 1, l_i);
        EXIT WHEN l_stueck IS NULL;
        l_i := l_i + 1;
        IF INSTR(l_stueck, '*') = 0 THEN
          wort_dazu(p_teile, l_stueck, p_nicht);
        ELSIF NVL(LENGTH(REPLACE(l_stueck, '*')), 0) < 2 THEN
          RAISE_APPLICATION_ERROR(-20851, 'KA_SUCHE: "' || SUBSTR(p_wort, 1, 60) ||
                                          '" ist zu kurz - neben dem Stern mindestens zwei Buchstaben');
        ELSE
          teil_dazu(p_teile, 'MUSTER', SUBSTR(REGEXP_REPLACE(l_stueck, '[*]+', '%'), 1, 64), p_nicht);
        END IF;
      END LOOP;
      RETURN;
    END IF;
    l_w := REGEXP_REPLACE(l_w, '^[^[:alnum:]]+|[^[:alnum:]]+$', '');
    IF l_w IS NULL OR ist_fuellwort(l_w) THEN
      RETURN;
    END IF;
    teil_dazu(p_teile, CASE WHEN REGEXP_LIKE(l_w, '^[[:alpha:]]+$') THEN 'WORT' ELSE 'FOLGE' END,
              SUBSTR(l_w, 1, 64), p_nicht);
  END wort_dazu;

  -- eine Folge in Anfuehrungszeichen
  PROCEDURE folge_dazu(p_teile IN OUT NOCOPY t_teile, p_folge VARCHAR2, p_nicht BOOLEAN) IS
    l_w     VARCHAR2(1000);
    l_i     PLS_INTEGER := 1;
    l_zaehlt BOOLEAN := FALSE;
  BEGIN
    -- eine Folge nur aus Fuellwoertern faende nichts und schloesse alles aus
    LOOP
      l_w := REGEXP_SUBSTR(p_folge, '[[:alnum:]]+', 1, l_i);
      EXIT WHEN l_w IS NULL OR l_zaehlt;
      l_zaehlt := NOT ist_fuellwort(l_w);
      l_i := l_i + 1;
    END LOOP;
    IF l_zaehlt THEN
      teil_dazu(p_teile, 'FOLGE', SUBSTR(TRIM(p_folge), 1, 200), p_nicht);
    END IF;
  END folge_dazu;

  -- zerlegt die Eingabe; wirft ORA-20850, wenn kein Wort bleibt
  FUNCTION zerlegen(p_text VARCHAR2) RETURN t_teile IS
    l_teile t_teile;
    l_t     VARCHAR2(4000) := SUBSTR(p_text, 1, 1000);
    l_n     PLS_INTEGER;
    l_i     PLS_INTEGER := 1;
    l_j     PLS_INTEGER;
    l_z     VARCHAR2(4);
    l_nicht BOOLEAN;
    l_da    BOOLEAN := FALSE;
  BEGIN
    -- geschweifte Klammern und Rueckstrich gehoeren zur Suchsprache von Oracle
    -- Text: weg damit, dann kann nichts aus den Klammern ausbrechen
    l_t := TRANSLATE(l_t, c_zitat || '{}\' || CHR(9) || CHR(10) || CHR(13), '"""""      ');
    l_n := NVL(LENGTH(l_t), 0);
    WHILE l_i <= l_n LOOP
      l_z := SUBSTR(l_t, l_i, 1);
      IF l_z = ' ' THEN
        l_i := l_i + 1;
      ELSE
        l_nicht := FALSE;
        IF l_z = '-' AND l_i < l_n AND SUBSTR(l_t, l_i + 1, 1) NOT IN (' ', '-') THEN
          l_nicht := TRUE;
          l_i := l_i + 1;
          l_z := SUBSTR(l_t, l_i, 1);
        END IF;
        IF l_z = '"' THEN
          l_j := INSTR(l_t, '"', l_i + 1);
          IF l_j = 0 THEN
            l_j := l_n + 1;
          END IF;
          folge_dazu(l_teile, SUBSTR(l_t, l_i + 1, l_j - l_i - 1), l_nicht);
          l_i := l_j + 1;
        ELSE
          l_j := l_i;
          WHILE l_j <= l_n AND SUBSTR(l_t, l_j, 1) NOT IN (' ', '"') LOOP
            l_j := l_j + 1;
          END LOOP;
          wort_dazu(l_teile, SUBSTR(l_t, l_i, l_j - l_i), l_nicht);
          l_i := l_j;
        END IF;
      END IF;
    END LOOP;
    FOR i IN 1 .. l_teile.COUNT LOOP
      IF NOT l_teile(i).nicht THEN
        l_da := TRUE;
      END IF;
    END LOOP;
    IF NOT l_da THEN
      RAISE_APPLICATION_ERROR(-20850, 'KA_SUCHE: kein Suchwort in "' || SUBSTR(p_text, 1, 100) ||
                                      '" (Fuellwoerter zaehlen nicht, ein Wort mit Minus allein genuegt nicht)');
    END IF;
    RETURN l_teile;
  END zerlegen;

  -- ------------------------------------------------- Fragen an Oracle Text

  FUNCTION stamm_moeglich(t t_teil) RETURN BOOLEAN IS
  BEGIN
    RETURN t.art = 'WORT' AND LENGTH(t.wort) >= 3;
  END stamm_moeglich;

  FUNCTION unscharf_moeglich(t t_teil) RETURN BOOLEAN IS
  BEGIN
    RETURN t.art = 'WORT' AND LENGTH(t.wort) >= 4;
  END unscharf_moeglich;

  FUNCTION unscharf_text(t t_teil) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'fuzzy({' || t.wort || '},60,20,weight)';
  END unscharf_text;

  -- Frage an den Text der Dokumente
  FUNCTION frage_text(t t_teil, p_unscharf BOOLEAN) RETURN VARCHAR2 IS
    l_q VARCHAR2(32767);
  BEGIN
    IF t.art = 'MUSTER' THEN
      RETURN t.wort;
    END IF;
    l_q := '({' || t.wort || '})*3';
    IF stamm_moeglich(t) THEN
      l_q := l_q || ', (${' || t.wort || '})*2';
    END IF;
    IF p_unscharf AND unscharf_moeglich(t) THEN
      l_q := l_q || ', ' || unscharf_text(t);
    END IF;
    RETURN l_q;
  END frage_text;

  -- Frage an die Angaben: Titel vor Schlagworten vor dem Rest
  FUNCTION frage_angaben(t t_teil, p_unscharf BOOLEAN) RETURN VARCHAR2 IS
    l_q VARCHAR2(32767);
  BEGIN
    IF t.art = 'MUSTER' THEN
      RETURN t.wort;
    END IF;
    l_q := '({' || t.wort || '} INPATH(/ka/titel))*5, ({' || t.wort || '} INPATH(/ka/schlagworte))*3, ({'
           || t.wort || '})*2';
    IF stamm_moeglich(t) THEN
      l_q := l_q || ', ${' || t.wort || '}';
    END IF;
    IF p_unscharf AND unscharf_moeglich(t) THEN
      l_q := l_q || ', ' || unscharf_text(t);
    END IF;
    RETURN l_q;
  END frage_angaben;

  -- Frage an ein Feld der Angaben
  FUNCTION frage_feld(t t_teil, p_pfad VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF t.art = 'MUSTER' THEN
      RETURN t.wort || ' INPATH(' || p_pfad || ')';
    END IF;
    RETURN '({' || t.wort || '} INPATH(' || p_pfad || '))*3' ||
           CASE WHEN stamm_moeglich(t) THEN ', (${' || t.wort || '} INPATH(' || p_pfad || '))*2' END;
  END frage_feld;

  -- alle Woerter mit ODER, fuer den Ausschnitt
  FUNCTION frage_ausschnitt(p_teile t_teile, p_unscharf BOOLEAN) RETURN VARCHAR2 IS
    l_q VARCHAR2(32767);
    t   t_teil;
  BEGIN
    FOR i IN 1 .. p_teile.COUNT LOOP
      t := p_teile(i);
      IF NOT t.nicht THEN
        l_q := l_q || CASE WHEN l_q IS NOT NULL THEN ' OR ' END ||
               CASE WHEN t.art = 'MUSTER' THEN t.wort ELSE '{' || t.wort || '}' END ||
               CASE WHEN stamm_moeglich(t) THEN ' OR ${' || t.wort || '}' END ||
               CASE WHEN p_unscharf AND unscharf_moeglich(t) THEN ' OR ' || unscharf_text(t) END;
      END IF;
    END LOOP;
    RETURN l_q;
  END frage_ausschnitt;

  -- Fehler von Oracle Text uebersetzen
  PROCEDURE fehler(p_text VARCHAR2, p_anfrage VARCHAR2) IS
  BEGIN
    IF INSTR(p_text, 'DRG-10599') > 0 OR INSTR(p_text, 'ORA-29861') > 0 OR INSTR(p_text, 'DRG-10502') > 0 THEN
      RAISE_APPLICATION_ERROR(-20853, 'KA_SUCHE: Text-Index fehlt oder ist gestoert - als ORD_DEMO' ||
                                      ' @install/volltext.sql (' || SUBSTR(p_text, 1, 300) || ')');
    END IF;
    RAISE_APPLICATION_ERROR(-20852, 'KA_SUCHE: Oracle Text lehnt die Anfrage ab: ' ||
                                    SUBSTR(p_text, 1, 600) || ' - ' || SUBSTR(p_anfrage, 1, 300));
  END fehler;

  PROCEDURE im_text(p_anfrage VARCHAR2, p_punkte OUT NOCOPY t_punkte) IS
  BEGIN
    p_punkte.DELETE;
    FOR r IN (SELECT t.medium_id, SCORE(1) AS punkte
                FROM ka_text t
               WHERE CONTAINS(t.text, p_anfrage, 1) > 0) LOOP
      p_punkte(r.medium_id) := r.punkte;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      fehler(DBMS_UTILITY.FORMAT_ERROR_STACK, p_anfrage);
  END im_text;

  PROCEDURE in_angaben(p_anfrage VARCHAR2, p_punkte OUT NOCOPY t_punkte) IS
  BEGIN
    p_punkte.DELETE;
    FOR r IN (SELECT s.medium_id, SCORE(1) AS punkte
                FROM ka_suchtext s
               WHERE CONTAINS(s.suche, p_anfrage, 1) > 0) LOOP
      p_punkte(r.medium_id) := r.punkte;
    END LOOP;
  EXCEPTION
    WHEN OTHERS THEN
      fehler(DBMS_UTILITY.FORMAT_ERROR_STACK, p_anfrage);
  END in_angaben;

  -- Medien, die alle Woerter tragen (jedes im Text oder in den Angaben) und
  -- keines mit Minus. p_pfad: nur dieses Feld der Angaben
  FUNCTION finden(p_teile t_teile, p_unscharf BOOLEAN, p_pfad VARCHAR2) RETURN t_funde IS
    l_funde t_funde;
    l_t     t_punkte;
    l_a     t_punkte;
    l_leer  t_punkte;
    f       t_fund;
    l_id    PLS_INTEGER;
    l_nx    PLS_INTEGER;
    l_erst  BOOLEAN := TRUE;
    l_zahl  PLS_INTEGER := 0;

    PROCEDURE punkte_holen(t t_teil) IS
    BEGIN
      l_t := l_leer;
      IF p_pfad IS NOT NULL THEN
        in_angaben(frage_feld(t, p_pfad), l_a);
      ELSE
        im_text(frage_text(t, p_unscharf AND NOT t.nicht), l_t);
        in_angaben(frage_angaben(t, p_unscharf AND NOT t.nicht), l_a);
      END IF;
    END punkte_holen;

    -- Punkte des laufenden Wortes zu einem Fund
    PROCEDURE werten(p_id PLS_INTEGER) IS
    BEGIN
      f.summe   := NVL(f.summe, 0) + GREATEST(CASE WHEN l_t.EXISTS(p_id) THEN l_t(p_id) ELSE 0 END,
                                              CASE WHEN l_a.EXISTS(p_id) THEN l_a(p_id) ELSE 0 END);
      f.text    := NVL(f.text, FALSE) OR l_t.EXISTS(p_id);
      f.angaben := NVL(f.angaben, FALSE) OR l_a.EXISTS(p_id);
      l_funde(p_id) := f;
    END werten;
  BEGIN
    FOR i IN 1 .. p_teile.COUNT LOOP
      IF NOT p_teile(i).nicht THEN
        l_zahl := l_zahl + 1;
        punkte_holen(p_teile(i));
        IF l_erst THEN
          l_erst := FALSE;
          l_id := l_t.FIRST;
          WHILE l_id IS NOT NULL LOOP
            f := NULL;
            werten(l_id);
            l_id := l_t.NEXT(l_id);
          END LOOP;
          l_id := l_a.FIRST;
          WHILE l_id IS NOT NULL LOOP
            IF NOT l_t.EXISTS(l_id) THEN
              f := NULL;
              werten(l_id);
            END IF;
            l_id := l_a.NEXT(l_id);
          END LOOP;
        ELSE
          l_id := l_funde.FIRST;
          WHILE l_id IS NOT NULL LOOP
            l_nx := l_funde.NEXT(l_id);
            IF l_t.EXISTS(l_id) OR l_a.EXISTS(l_id) THEN
              f := l_funde(l_id);
              werten(l_id);
            ELSE
              l_funde.DELETE(l_id);
            END IF;
            l_id := l_nx;
          END LOOP;
        END IF;
        EXIT WHEN l_funde.COUNT = 0;
      END IF;
    END LOOP;
    FOR i IN 1 .. p_teile.COUNT LOOP
      IF p_teile(i).nicht AND l_funde.COUNT > 0 THEN
        punkte_holen(p_teile(i));
        l_id := l_funde.FIRST;
        WHILE l_id IS NOT NULL LOOP
          l_nx := l_funde.NEXT(l_id);
          IF l_t.EXISTS(l_id) OR l_a.EXISTS(l_id) THEN
            l_funde.DELETE(l_id);
          END IF;
          l_id := l_nx;
        END LOOP;
      END IF;
    END LOOP;
    l_id := l_funde.FIRST;
    WHILE l_id IS NOT NULL LOOP
      l_funde(l_id).summe := LEAST(100, GREATEST(1, ROUND(l_funde(l_id).summe / l_zahl)));
      l_id := l_funde.NEXT(l_id);
    END LOOP;
    RETURN l_funde;
  END finden;

  -- ----------------------------------------------------------- Ausschnitt

  FUNCTION ausschnitt_text(p_id NUMBER, p_frage VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    ctx_doc.set_key_type('PRIMARY_KEY');
    RETURN SUBSTRB(REGEXP_REPLACE(ctx_doc.snippet('KA_TEXT_CTX', TO_CHAR(p_id), p_frage, '[', ']', FALSE, ' ... ', 40, 240),
                                  '[[:space:]]+', ' '), 1, 4000);
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;   -- der Treffer gilt auch ohne Ausschnitt
  END ausschnitt_text;

  -- aus den lesbaren Angaben, mit der Richtlinie KA_ANGABEN. Dynamisch: Der
  -- Ausschnitt ist Beiwerk; geht er nicht, kommt der Anfang der Angaben
  FUNCTION ausschnitt_angaben(p_id NUMBER, p_frage VARCHAR2) RETURN VARCHAR2 IS
    l_a VARCHAR2(4000) := ka_volltext.angaben(p_id);
    l_r VARCHAR2(4000);
  BEGIN
    IF l_a IS NULL THEN
      RETURN NULL;
    END IF;
    BEGIN
      EXECUTE IMMEDIATE
        'DECLARE d VARCHAR2(4000) := :d; q VARCHAR2(4000) := :q; BEGIN '
        || ':r := SUBSTRB(ctx_doc.policy_snippet(policy_name => ''KA_ANGABEN'', document => d, text_query => q, '
        || 'starttag => ''['', endtag => '']'', entity_translation => FALSE, separator => '' ... '', '
        || 'radius => 40, max_length => 240), 1, 4000); END;'
        USING IN l_a, IN p_frage, OUT l_r;
    EXCEPTION
      WHEN OTHERS THEN
        l_r := NULL;
    END;
    RETURN NVL(l_r, SUBSTR(l_a, 1, 240));
  END ausschnitt_angaben;

  -- ---------------------------------------------------------------- Suche

  PROCEDURE suchen(p_text VARCHAR2, p_anzahl NUMBER, p_art VARCHAR2, p_unscharf VARCHAR2, p_pfad VARCHAR2,
                   p_ref MDSYS.SDO_GEOMETRY, p_meter NUMBER, p_liste OUT NOCOPY t_trefferliste) IS
    TYPE t_folge IS TABLE OF PLS_INTEGER INDEX BY VARCHAR2(60);
    l_teile    t_teile;
    l_funde    t_funde;
    l_folge    t_folge;
    l_abstand  t_punkte;
    l_modus    VARCHAR2(10) := UPPER(TRIM(NVL(p_unscharf, 'AUTO')));
    l_art      VARCHAR2(20) := UPPER(TRIM(p_art));
    l_unscharf BOOLEAN;
    l_moeglich BOOLEAN := FALSE;
    l_frage    VARCHAR2(32767);
    l_id       PLS_INTEGER;
    l_key      VARCHAR2(60);
    l_kennung  VARCHAR2(20);
    l_m_art    VARCHAR2(10);
    l_m        NUMBER;
    e          t_treffer;
  BEGIN
    p_liste := t_trefferliste();
    IF l_modus NOT IN ('AUTO', 'JA', 'NEIN') THEN
      RAISE_APPLICATION_ERROR(-20851, 'KA_SUCHE: p_unscharf ' || p_unscharf || ' gibt es nicht (AUTO, JA, NEIN)');
    END IF;
    IF l_art IS NOT NULL AND l_art NOT IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT') THEN
      RAISE_APPLICATION_ERROR(-20851, 'KA_SUCHE: Art ' || p_art || ' gibt es nicht (BILD, AUDIO, VIDEO, DOKUMENT)');
    END IF;
    IF p_anzahl IS NULL OR p_anzahl < 1 OR p_anzahl > 1000 THEN
      RAISE_APPLICATION_ERROR(-20851, 'KA_SUCHE: Anzahl ' || NVL(TO_CHAR(p_anzahl), '(leer)') || ' ungueltig (1 bis 1000)');
    END IF;

    l_teile := zerlegen(p_text);
    FOR i IN 1 .. l_teile.COUNT LOOP
      l_moeglich := l_moeglich OR (unscharf_moeglich(l_teile(i)) AND NOT l_teile(i).nicht);
    END LOOP;
    l_unscharf := l_modus = 'JA' AND l_moeglich AND p_pfad IS NULL;
    l_funde := finden(l_teile, l_unscharf, p_pfad);
    IF l_funde.COUNT = 0 AND l_modus = 'AUTO' AND l_moeglich AND p_pfad IS NULL THEN
      l_unscharf := TRUE;
      l_funde := finden(l_teile, TRUE, NULL);
    END IF;

    -- Art und Umkreis; Schluessel fuer die Folge: Punkte absteigend, Kennung
    l_id := l_funde.FIRST;
    WHILE l_id IS NOT NULL LOOP
      SELECT k.kennung, k.art,
             CASE WHEN p_ref IS NULL THEN NULL
                  WHEN p.medium_id IS NOT NULL THEN ROUND(SDO_GEOM.SDO_DISTANCE(p.punkt, p_ref, c_toleranz, 'unit=M'), 1)
                  WHEN o.geometrie IS NOT NULL THEN ROUND(SDO_GEOM.SDO_DISTANCE(o.geometrie, p_ref, c_toleranz, 'unit=M'), 1)
             END
        INTO l_kennung, l_m_art, l_m
        FROM ka_medium k
        LEFT JOIN ka_position p ON p.medium_id = k.medium_id
        LEFT JOIN ka_ort o      ON o.ort_id    = k.ort_id
       WHERE k.medium_id = l_id;
      IF (l_art IS NULL OR l_m_art = l_art) AND (p_ref IS NULL OR l_m <= p_meter) THEN
        l_folge(TO_CHAR(1000 - l_funde(l_id).summe, 'FM0000') || ' ' || l_kennung) := l_id;
        l_abstand(l_id) := l_m;
      END IF;
      l_id := l_funde.NEXT(l_id);
    END LOOP;

    l_frage := frage_ausschnitt(l_teile, l_unscharf);
    l_key := l_folge.FIRST;
    WHILE l_key IS NOT NULL AND p_liste.COUNT < p_anzahl LOOP
      l_id := l_folge(l_key);
      SELECT k.kennung, k.art, k.titel, o.kuerzel, k.status, t.sprache
        INTO e.kennung, e.art, e.titel, e.ort, e.status, e.sprache
        FROM ka_medium k
        LEFT JOIN ka_ort o  ON o.ort_id    = k.ort_id
        LEFT JOIN ka_text t ON t.medium_id = k.medium_id
       WHERE k.medium_id = l_id;
      e.punkte     := l_funde(l_id).summe;
      e.fundstelle := CASE WHEN l_funde(l_id).text AND l_funde(l_id).angaben THEN 'BEIDE'
                           WHEN l_funde(l_id).text THEN 'TEXT' ELSE 'ANGABEN' END;
      e.unscharf   := CASE WHEN l_unscharf THEN 'JA' ELSE 'NEIN' END;
      e.abstand_m  := l_abstand(l_id);
      e.ausschnitt := CASE WHEN l_funde(l_id).text THEN ausschnitt_text(l_id, l_frage) END;
      IF e.ausschnitt IS NULL THEN
        e.ausschnitt := ausschnitt_angaben(l_id, l_frage);
      END IF;
      p_liste.EXTEND;
      p_liste(p_liste.COUNT) := e;
      l_key := l_folge.NEXT(l_key);
    END LOOP;
  END suchen;

  FUNCTION suche(p_text     VARCHAR2,
                 p_anzahl   NUMBER   DEFAULT 50,
                 p_art      VARCHAR2 DEFAULT NULL,
                 p_unscharf VARCHAR2 DEFAULT 'AUTO') RETURN t_trefferliste PIPELINED IS
    l_liste t_trefferliste;
  BEGIN
    suchen(p_text, p_anzahl, p_art, p_unscharf, NULL, NULL, NULL, l_liste);
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW(l_liste(i));
    END LOOP;
    RETURN;
  END suche;

  FUNCTION suche_umkreis(p_text     VARCHAR2,
                         p_ort      VARCHAR2,
                         p_meter    NUMBER,
                         p_anzahl   NUMBER   DEFAULT 50,
                         p_art      VARCHAR2 DEFAULT NULL,
                         p_unscharf VARCHAR2 DEFAULT 'AUTO') RETURN t_trefferliste PIPELINED IS
    l_liste t_trefferliste;
    l_ref   MDSYS.SDO_GEOMETRY;
  BEGIN
    IF p_meter IS NULL OR p_meter <= 0 OR p_meter > 2.1E7 THEN
      RAISE_APPLICATION_ERROR(-20854, 'KA_SUCHE: Abstand ' || NVL(TO_CHAR(p_meter), '(leer)') ||
                                      ' m ungueltig (groesser als 0, hoechstens 21 000 km)');
    END IF;
    BEGIN
      SELECT o.geometrie INTO l_ref FROM ka_ort o WHERE o.kuerzel = UPPER(TRIM(p_ort));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        l_ref := NULL;
    END;
    IF l_ref IS NULL THEN
      RAISE_APPLICATION_ERROR(-20854, 'KA_SUCHE: Ort ' || NVL(p_ort, '(leer)') || ' gibt es nicht oder hat keine Geometrie');
    END IF;
    suchen(p_text, p_anzahl, p_art, p_unscharf, NULL, l_ref, p_meter, l_liste);
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW(l_liste(i));
    END LOOP;
    RETURN;
  END suche_umkreis;

  FUNCTION suche_feld(p_text   VARCHAR2,
                      p_feld   VARCHAR2,
                      p_anzahl NUMBER   DEFAULT 50,
                      p_art    VARCHAR2 DEFAULT NULL) RETURN t_trefferliste PIPELINED IS
    l_liste t_trefferliste;
    l_pfad  VARCHAR2(400) := TRIM(SUBSTR(p_feld, 1, 400));
  BEGIN
    IF UPPER(l_pfad) IN ('TITEL', 'SCHLAGWORTE', 'BESCHREIBUNG', 'ORT', 'GEMEINDE', 'REGION', 'DATEI', 'KENNUNG') THEN
      l_pfad := '/ka/' || LOWER(l_pfad);
    ELSIF l_pfad IS NULL
          OR NOT REGEXP_LIKE(l_pfad, '^(//?[[:alpha:]_][[:alnum:]_.-]*(:[[:alpha:]_][[:alnum:]_.-]*)?)+$') THEN
      RAISE_APPLICATION_ERROR(-20851, 'KA_SUCHE: Feld ' || NVL(p_feld, '(leer)') || ' gibt es nicht (TITEL, SCHLAGWORTE,' ||
                                      ' BESCHREIBUNG, ORT, GEMEINDE, REGION, DATEI, KENNUNG oder ein Pfad wie //dc:title)');
    END IF;
    suchen(p_text, p_anzahl, p_art, 'NEIN', l_pfad, NULL, NULL, l_liste);
    FOR i IN 1 .. l_liste.COUNT LOOP
      PIPE ROW(l_liste(i));
    END LOOP;
    RETURN;
  END suche_feld;

  FUNCTION ausschnitt(p_kennung VARCHAR2, p_text VARCHAR2) RETURN VARCHAR2 IS
    l_teile t_teile := zerlegen(p_text);
    l_frage VARCHAR2(32767);
    l_id    NUMBER;
    l_z     NUMBER;
    l_r     VARCHAR2(4000);
  BEGIN
    BEGIN
      SELECT k.medium_id, t.zeichen INTO l_id, l_z
        FROM ka_medium k LEFT JOIN ka_text t ON t.medium_id = k.medium_id
       WHERE k.kennung = UPPER(TRIM(p_kennung));
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20855, 'KA_SUCHE: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
    END;
    l_frage := frage_ausschnitt(l_teile, FALSE);
    IF l_z > 0 THEN
      -- ohne Fundwort liefert Oracle Text den Anfang: dann lieber die Angaben
      l_r := ausschnitt_text(l_id, l_frage);
      IF INSTR(l_r, '[') > 0 THEN
        RETURN l_r;
      END IF;
    END IF;
    RETURN ausschnitt_angaben(l_id, l_frage);
  END ausschnitt;

  FUNCTION anfrage(p_text VARCHAR2, p_unscharf VARCHAR2 DEFAULT 'NEIN') RETURN VARCHAR2 IS
    l_teile t_teile := zerlegen(p_text);
    l_u     BOOLEAN := UPPER(TRIM(p_unscharf)) = 'JA';
    l_r     VARCHAR2(32767);
  BEGIN
    FOR i IN 1 .. l_teile.COUNT LOOP
      l_r := l_r || CASE WHEN i > 1 THEN c_zeile END ||
             CASE WHEN l_teile(i).nicht THEN 'NICHT ' END ||
             'TEXT: ' || frage_text(l_teile(i), l_u) || c_zeile ||
             CASE WHEN l_teile(i).nicht THEN 'NICHT ' END ||
             'ANGABEN: ' || frage_angaben(l_teile(i), l_u);
    END LOOP;
    RETURN SUBSTRB(l_r, 1, 4000);
  END anfrage;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '7c';
  END stand;

END ka_suche;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
