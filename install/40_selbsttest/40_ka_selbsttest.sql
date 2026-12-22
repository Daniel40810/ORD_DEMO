-- ===========================================================================
-- ORD_DEMO - Stufe 9a / 40: Paket KA_SELBSTTEST, der Rahmen des Selbsttests
--
-- Die Tests stehen als Prozeduren KA_TEST_91 bis KA_TEST_108 im Schema (je eine
-- Datei ka_test_nn.sql in diesem Ordner). Der Rahmen ruft sie auf, zaehlt mit,
-- gibt aus und merkt sich das Ergebnis in KA_PRUEFLAUF und KA_PRUEFZEILE.
--
--   EXEC ka_selbsttest.teil(93)          -- ein Teil, mit allen Zeilen als Ergebnis
--   EXEC ka_selbsttest.laufen            -- alle Teile, eine Zeile je Teil
--   EXEC ka_selbsttest.laufen('91,107')  -- diese Teile
--   SELECT * FROM TABLE(ka_selbsttest.teile);
--
-- KA_PRUEFSTAND     Sicht: je Teil der letzte Lauf und was sich gegenueber dem
--                   Lauf davor geaendert hat
-- KA_PRUEFVERGLEICH Sicht: Test fuer Test, der letzte Lauf gegen den davor
--
-- Ein Teil besteht aus melde-Aufrufen: TRUE ist OK, FALSE ein FEHLER, NULL eine
-- INFO (ein offener Punkt, kein Fehler). Wirft er selbst, ist er GESCHEITERT:
-- Was bis dahin gemeldet war, bleibt, und teil reicht den Fehler weiter; laufen
-- faehrt mit dem naechsten Teil fort.
--
-- Gemerkt wird in eigener Transaktion, denn die Tests rollen zurueck. Je Teil
-- bleiben die letzten 20 Laeufe. Der Rahmen haengt nicht an Oracle Multimedia
-- und ruft die Tests dynamisch auf: Faellt es weg, meldet er, welche Teile
-- nicht mehr laufen.
--
-- AUTHID DEFINER wie KA_LADEN. Fehler: ORA-20880 Teil gibt es nicht, ORA-20881
-- in dieser Sitzung laeuft schon ein Teil.
-- ===========================================================================

PROMPT
PROMPT === 40 ORD_DEMO: Paket KA_SELBSTTEST, Sichten KA_PRUEFSTAND, KA_PRUEFVERGLEICH ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_selbsttest AUTHID DEFINER AS

  TYPE t_teil IS RECORD (
    teil      NUMBER(3),
    titel     VARCHAR2(200),
    schreibt  VARCHAR2(4),        -- JA: legt kurz etwas an und raeumt es wieder weg
    ohne_lauf VARCHAR2(4));       -- JA: nicht, waehrend ein Ladelauf laeuft
  TYPE t_teile IS TABLE OF t_teil;

  -- Stand des Pakets
  FUNCTION stand RETURN VARCHAR2;

  -- alle Teile in ihrer Reihenfolge
  FUNCTION teile RETURN t_teile PIPELINED;

  -- ein Teil. Ergebnis als Tabelle (implizites Ergebnis NR, BEREICH, TEST,
  -- STATUS, MELDUNG) und ueber DBMS_OUTPUT
  PROCEDURE teil(p_teil PLS_INTEGER);

  -- mehrere Teile hintereinander: NULL alle, sonst Nummern mit Komma. Ergebnis
  -- eine Zeile je Teil; die Tests dazu in KA_PRUEFVERGLEICH
  PROCEDURE laufen(p_teile VARCHAR2 DEFAULT NULL);

  -- fuer die Testprozeduren: TRUE OK, FALSE FEHLER, NULL INFO
  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2);

END ka_selbsttest;
/

CREATE OR REPLACE PACKAGE BODY ka_selbsttest AS

  c_sep      CONSTANT VARCHAR2(1) := CHR(31);
  c_behalten CONSTANT PLS_INTEGER := 20;       -- so viele Laeufe je Teil bleiben

  TYPE t_liste  IS TABLE OF t_teil INDEX BY PLS_INTEGER;
  TYPE t_zeilen IS TABLE OF ka_pruefzeile%ROWTYPE INDEX BY PLS_INTEGER;

  g_liste   t_liste;                           -- Nummer -> Teil
  g_teil    PLS_INTEGER;                       -- laeuft gerade
  g_zeilen  t_zeilen;
  g_ok      PLS_INTEGER := 0;
  g_fehler  PLS_INTEGER := 0;
  g_info    PLS_INTEGER := 0;
  g_status  VARCHAR2(12);                      -- vom letzten Lauf, fuer laufen
  g_ms      NUMBER;

  PROCEDURE dazu(p_teil PLS_INTEGER, p_titel VARCHAR2, p_schreibt VARCHAR2 DEFAULT 'NEIN',
                 p_ohne_lauf VARCHAR2 DEFAULT 'NEIN') IS
  BEGIN
    g_liste(p_teil).teil      := p_teil;
    g_liste(p_teil).titel     := p_titel;
    g_liste(p_teil).schreibt  := p_schreibt;
    g_liste(p_teil).ohne_lauf := p_ohne_lauf;
  END dazu;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    -- beide ohne Zeitzone: die der Sitzung darf nicht mitrechnen
    l_jetzt TIMESTAMP := SYSTIMESTAMP;
    l_d     INTERVAL DAY(3) TO SECOND(3) := l_jetzt - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  FUNCTION sekunden(p_ms NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN TO_CHAR(p_ms / 1000, 'FM99990D0');
  END sekunden;

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '9a';
  END stand;

  FUNCTION teile RETURN t_teile PIPELINED IS
    l_nr PLS_INTEGER := g_liste.FIRST;
  BEGIN
    WHILE l_nr IS NOT NULL LOOP
      PIPE ROW (g_liste(l_nr));
      l_nr := g_liste.NEXT(l_nr);
    END LOOP;
    RETURN;
  END teile;

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
    z ka_pruefzeile%ROWTYPE;
  BEGIN
    IF p_ok THEN
      z.status := 'OK';
      g_ok     := g_ok + 1;
    ELSIF NOT p_ok THEN
      z.status := 'FEHLER';
      g_fehler := g_fehler + 1;
    ELSE
      z.status := 'INFO';
      g_info   := g_info + 1;
    END IF;
    z.nr      := g_zeilen.COUNT + 1;
    z.bereich := SUBSTRB(NVL(p_bereich, '-'), 1, 40);
    z.test    := SUBSTRB(NVL(p_test, '-'), 1, 400);
    -- zusammen mit den anderen Spalten unter 4000 Byte (siehe ergebnis)
    z.meldung := SUBSTRB(NVL(REPLACE(REPLACE(REPLACE(p_info, CHR(13)), CHR(10), ' '), c_sep, ' '), '-'), 1, 3400);
    g_zeilen(z.nr) := z;
    DBMS_OUTPUT.PUT_LINE(RPAD(z.bereich, 11) || RPAD(z.test, 62) || RPAD(z.status, 8) || SUBSTR(z.meldung, 1, 170));
  END melde;

  -- der Lauf nach KA_PRUEFLAUF und KA_PRUEFZEILE. Geht das nicht, ist das
  -- kein Fehler des Tests: Die Ausgabe sagt es, das Ergebnis bleibt
  PROCEDURE merken(p_teil PLS_INTEGER, p_begonnen DATE, p_fehlertext VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_id    NUMBER;
    l_titel VARCHAR2(200) := g_liste(p_teil).titel;
    l_tests PLS_INTEGER   := g_zeilen.COUNT;      -- COUNT geht in SQL nicht (ORA-00984)
  BEGIN
    INSERT INTO ka_prueflauf (teil, titel, status, tests, anzahl_ok, anzahl_fehler, anzahl_info, dauer_ms,
                              begonnen_am, ordx_version, programm, fehlertext)
    VALUES (p_teil, l_titel, g_status, l_tests, g_ok, g_fehler, g_info, g_ms,
            p_begonnen, ordx.ordx_info.version, SUBSTRB(SYS_CONTEXT('USERENV', 'MODULE'), 1, 64), p_fehlertext)
    RETURNING lauf_id INTO l_id;
    FOR i IN 1 .. g_zeilen.COUNT LOOP
      g_zeilen(i).lauf_id := l_id;
    END LOOP;
    FORALL i IN 1 .. g_zeilen.COUNT
      INSERT INTO ka_pruefzeile VALUES g_zeilen(i);
    DELETE FROM ka_prueflauf
     WHERE lauf_id IN (SELECT v.lauf_id
                         FROM (SELECT l.lauf_id, ROW_NUMBER() OVER (ORDER BY l.lauf_id DESC) AS rang
                                 FROM ka_prueflauf l
                                WHERE l.teil = p_teil) v
                        WHERE v.rang > c_behalten);
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      DBMS_OUTPUT.PUT_LINE('Lauf nicht gemerkt: ' || SUBSTR(SQLERRM, 1, 200));
  END merken;

  -- die Zeilen als implizites Ergebnis
  PROCEDURE ergebnis IS
    l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
    l_cur    SYS_REFCURSOR;
  BEGIN
    FOR i IN 1 .. g_zeilen.COUNT LOOP
      l_zeilen.EXTEND;
      l_zeilen(i) := g_zeilen(i).bereich || c_sep || g_zeilen(i).test || c_sep || g_zeilen(i).status || c_sep ||
                     g_zeilen(i).meldung;
    END LOOP;
    OPEN l_cur FOR
      SELECT ROWNUM AS nr,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
        FROM TABLE(l_zeilen);
    DBMS_SQL.RETURN_RESULT(l_cur);
  END ergebnis;

  -- Status, Summenzeile, merken. p_code NULL: der Teil lief bis zum Ende
  PROCEDURE abschliessen(p_teil PLS_INTEGER, p_t0 TIMESTAMP, p_begonnen DATE, p_code PLS_INTEGER,
                         p_fehlertext VARCHAR2) IS
  BEGIN
    g_ms     := ms_seit(p_t0);
    g_status := CASE WHEN p_code = -1013 THEN 'ABGEBROCHEN'
                     WHEN p_code IS NOT NULL THEN 'GESCHEITERT'
                     WHEN g_fehler > 0 OR g_zeilen.COUNT = 0 THEN 'FEHLER'
                     ELSE 'OK' END;
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Tests: ' || g_zeilen.COUNT || '   OK: ' || g_ok || '   FEHLER: ' || g_fehler ||
                         '   INFO: ' || g_info || '   (' || sekunden(g_ms) || ' s)' ||
                         CASE g_status WHEN 'OK' THEN '   -> Teil ' || p_teil || ' bestanden'
                                       WHEN 'FEHLER' THEN NULL
                                       ELSE '   -> Teil ' || p_teil || ' ' || g_status END);
    merken(p_teil, p_begonnen, p_fehlertext);
  END abschliessen;

  PROCEDURE lauf(p_teil PLS_INTEGER) IS
    l_t0       TIMESTAMP := SYSTIMESTAMP;
    l_begonnen DATE := SYSDATE;
    l_code     PLS_INTEGER;
    l_text     VARCHAR2(4000);
  BEGIN
    IF p_teil IS NULL OR NOT g_liste.EXISTS(p_teil) THEN
      RAISE_APPLICATION_ERROR(-20880, 'KA_SELBSTTEST: Teil ' || NVL(TO_CHAR(p_teil), '(leer)') || ' gibt es nicht ('
                                      || g_liste.FIRST || ' bis ' || g_liste.LAST || ')');
    ELSIF g_teil IS NOT NULL THEN
      RAISE_APPLICATION_ERROR(-20881, 'KA_SELBSTTEST: Teil ' || g_teil || ' laeuft in dieser Sitzung gerade');
    END IF;
    g_teil := p_teil;
    g_zeilen.DELETE;
    g_ok     := 0;
    g_fehler := 0;
    g_info   := 0;
    BEGIN
      EXECUTE IMMEDIATE 'BEGIN ka_test_' || p_teil || '; END;';
    EXCEPTION
      WHEN OTHERS THEN
        l_code := SQLCODE;
        l_text := SUBSTRB(DBMS_UTILITY.FORMAT_ERROR_STACK || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 4000);
        g_teil := NULL;
        ROLLBACK;
        abschliessen(p_teil, l_t0, l_begonnen, l_code, l_text);
        RAISE;
    END;
    g_teil := NULL;
    abschliessen(p_teil, l_t0, l_begonnen, NULL, NULL);
  END lauf;

  PROCEDURE teil(p_teil PLS_INTEGER) IS
  BEGIN
    lauf(p_teil);
    ergebnis;
  END teil;

  PROCEDURE laufen(p_teile VARCHAR2 DEFAULT NULL) IS
    TYPE t_nummern IS TABLE OF PLS_INTEGER INDEX BY PLS_INTEGER;
    l_teile   t_nummern;
    l_nr      PLS_INTEGER;
    l_wort    VARCHAR2(100);
    l_zeilen  SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
    l_cur     SYS_REFCURSOR;
    l_tests   PLS_INTEGER := 0;
    l_fehler  PLS_INTEGER := 0;
    l_offen   PLS_INTEGER := 0;       -- gescheiterte Teile
  BEGIN
    -- erst alle Nummern pruefen, dann beginnen
    IF p_teile IS NULL THEN
      l_nr := g_liste.FIRST;
      WHILE l_nr IS NOT NULL LOOP
        l_teile(l_teile.COUNT + 1) := l_nr;
        l_nr := g_liste.NEXT(l_nr);
      END LOOP;
    ELSE
      LOOP
        l_wort := SUBSTR(REGEXP_SUBSTR(p_teile, '[^, ]+', 1, l_teile.COUNT + 1), 1, 100);
        EXIT WHEN l_wort IS NULL;
        l_nr := CASE WHEN REGEXP_LIKE(l_wort, '^[0-9]{1,3}$') THEN TO_NUMBER(l_wort) END;
        IF l_nr IS NULL OR NOT g_liste.EXISTS(l_nr) THEN
          RAISE_APPLICATION_ERROR(-20880, 'KA_SELBSTTEST: Teil ' || l_wort || ' gibt es nicht (' || g_liste.FIRST
                                          || ' bis ' || g_liste.LAST || ')');
        END IF;
        l_teile(l_teile.COUNT + 1) := l_nr;
      END LOOP;
    END IF;

    FOR i IN 1 .. l_teile.COUNT LOOP
      l_nr := l_teile(i);
      DBMS_OUTPUT.PUT_LINE(CHR(10) || '=== ' || l_nr || ' ' || g_liste(l_nr).titel || ' ===');
      BEGIN
        lauf(l_nr);
      EXCEPTION
        WHEN OTHERS THEN
          IF SQLCODE IN (-1013, -20881) THEN
            RAISE;
          END IF;
          l_offen := l_offen + 1;
          DBMS_OUTPUT.PUT_LINE('Teil ' || l_nr || ' gescheitert: ' || SUBSTR(SQLERRM, 1, 300));
      END;
      l_tests  := l_tests + g_zeilen.COUNT;
      l_fehler := l_fehler + g_fehler;
      l_zeilen.EXTEND;
      l_zeilen(i) := l_nr || c_sep || g_liste(l_nr).titel || c_sep || g_status || c_sep || g_zeilen.COUNT || c_sep ||
                     g_ok || c_sep || g_fehler || c_sep || g_info || c_sep || sekunden(g_ms);
    END LOOP;

    DBMS_OUTPUT.PUT_LINE(CHR(10) || RPAD('=', 110, '='));
    DBMS_OUTPUT.PUT_LINE('Selbsttest: ' || l_teile.COUNT || ' Teile, ' || l_tests || ' Tests, ' || l_fehler ||
                         ' FEHLER' || CASE WHEN l_offen > 0 THEN ', ' || l_offen || ' Teile GESCHEITERT' END);
    OPEN l_cur FOR
      SELECT REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS teil,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS titel,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS tests,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 5) AS ok,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 6) AS fehler,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 7) AS info,
             REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 8) AS sekunden
        FROM TABLE(l_zeilen);
    DBMS_SQL.RETURN_RESULT(l_cur);
  END laufen;

BEGIN
  dazu(91,  'Fundament: Tabellen, Trigger, Rechte (Stufe 1)');
  dazu(92,  'ORDX-Kern, alle Medien gegen das Manifest (Stufe 3)');
  dazu(93,  'Bilder: ORDX_IMAGE (Stufe 3b)');
  dazu(94,  'Ton, Film, Dokument: ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC (Stufe 3c)');
  dazu(95,  'import, export, Quelle, relationale Schnittstelle (Stufe 4a)', 'JA');
  dazu(96,  'Das geladene Kuestenarchiv gegen das Manifest (Stufe 4b)');
  dazu(97,  'KA_LADEN: auswaehlen, hinzufuegen, entfernen, abbrechen (Stufe 4d)', 'JA', 'JA');
  dazu(98,  'Bildwerkstatt: process, Wasserzeichen, Thumbnails (Stufe 5)');
  dazu(99,  'Ableitungsbaum (Stufe 5c)', 'JA', 'JA');
  dazu(100, 'SQL/MM Still Image: ORDX_SI (Stufe 6a)');
  dazu(101, 'Aehnlichkeit im Archiv: KA_AEHNLICH (Stufe 6b)');
  dazu(102, 'Metadaten: getMetadata, putMetadata (Stufe 7a)');
  dazu(103, 'Metadaten im Archiv, Positionen, Spur, Umkreis (Stufe 7b)', 'JA', 'JA');
  dazu(104, 'Textauszug, Sprache, Volltextsuche (Stufe 7c)', 'JA', 'JA');
  dazu(105, 'Das Archiv ohne Oracle Multimedia (Stufe 8a)', 'JA', 'JA');
  dazu(106, 'Klassisch und modern im Vergleich (Stufe 8b)', 'JA', 'JA');
  dazu(107, 'Lese- und Setzmethoden, die kein anderer Teil prueft (Stufe 9a)');
  dazu(108, 'Selbsttest und Kompatibilitaetsmatrix (Stufe 9a)');
END ka_selbsttest;
/

-- Test fuer Test: der letzte Lauf jedes Teils gegen den davor. Gleiche Namen im
-- selben Lauf zaehlen der Reihe nach (WIEDERHOLUNG)
CREATE OR REPLACE VIEW ka_pruefvergleich AS
WITH laeufe AS (
  SELECT l.lauf_id, l.teil, ROW_NUMBER() OVER (PARTITION BY l.teil ORDER BY l.lauf_id DESC) AS rang,
         COUNT(*) OVER (PARTITION BY l.teil) AS anzahl
    FROM ka_prueflauf l),
zeilen AS (
  SELECT l.teil, l.rang, l.anzahl, z.nr, z.bereich, z.test, z.status, z.meldung,
         ROW_NUMBER() OVER (PARTITION BY z.lauf_id, z.bereich, z.test ORDER BY z.nr) AS wiederholung
    FROM laeufe l
    JOIN ka_pruefzeile z ON z.lauf_id = l.lauf_id
   WHERE l.rang <= 2),
neu AS (SELECT * FROM zeilen WHERE rang = 1),
alt AS (SELECT * FROM zeilen WHERE rang = 2)
SELECT NVL(n.teil, a.teil)                 AS teil,
       n.nr,
       NVL(n.bereich, a.bereich)           AS bereich,
       NVL(n.test, a.test)                 AS test,
       NVL(n.wiederholung, a.wiederholung) AS wiederholung,
       n.status,
       a.status                            AS vorher,
       CASE WHEN n.status IS NULL                             THEN 'ENTFALLEN'
            WHEN n.anzahl = 1                                 THEN 'ERSTER LAUF'
            WHEN a.status IS NULL AND n.status = 'FEHLER'     THEN 'NEU FEHLER'
            WHEN a.status IS NULL                             THEN 'NEU'
            WHEN n.status = 'FEHLER' AND a.status <> 'FEHLER' THEN 'NEU FEHLER'
            WHEN n.status <> 'FEHLER' AND a.status = 'FEHLER' THEN 'WIEDER OK'
            ELSE 'GLEICH' END              AS wechsel,
       n.meldung
  FROM neu n
  FULL OUTER JOIN alt a
    ON a.teil = n.teil AND a.bereich = n.bereich AND a.test = n.test AND a.wiederholung = n.wiederholung;

COMMENT ON TABLE ka_pruefvergleich IS
  'Selbsttest: jeder Test im letzten Lauf seines Teils gegen den Lauf davor (WECHSEL), ab 9a';

CREATE OR REPLACE VIEW ka_pruefstand AS
SELECT t.teil,
       t.titel,
       NVL(l.status, 'NIE GELAUFEN')  AS status,
       l.tests,
       l.anzahl_ok,
       l.anzahl_fehler,
       l.anzahl_info,
       ROUND(l.dauer_ms / 1000, 1)    AS sekunden,
       l.begonnen_am,
       l.ordx_version,
       NVL(w.neu_fehler, 0)           AS neu_fehler,
       NVL(w.wieder_ok, 0)            AS wieder_ok,
       NVL(w.neu, 0)                  AS neu,
       NVL(w.entfallen, 0)            AS entfallen,
       l.fehlertext
  FROM TABLE(ka_selbsttest.teile) t
  LEFT JOIN (SELECT v.*, ROW_NUMBER() OVER (PARTITION BY v.teil ORDER BY v.lauf_id DESC) AS rang
               FROM ka_prueflauf v) l
    ON l.teil = t.teil AND l.rang = 1
  LEFT JOIN (SELECT teil,
                    COUNT(CASE WHEN wechsel = 'NEU FEHLER' THEN 1 END) AS neu_fehler,
                    COUNT(CASE WHEN wechsel = 'WIEDER OK' THEN 1 END)  AS wieder_ok,
                    COUNT(CASE WHEN wechsel = 'NEU' THEN 1 END)        AS neu,
                    COUNT(CASE WHEN wechsel = 'ENTFALLEN' THEN 1 END)  AS entfallen
               FROM ka_pruefvergleich
              GROUP BY teil) w
    ON w.teil = t.teil;

COMMENT ON TABLE ka_pruefstand IS
  'Selbsttest: je Teil der letzte Lauf und die Aenderungen gegenueber dem Lauf davor, ab 9a';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
