-- ===========================================================================
-- ORD_DEMO - Stufe 9a / KA_TEST_108: Selbsttest und Kompatibilitaetsmatrix
--
-- SCHEMA    Pakete, Tabellen, Sichten gueltig, Stand 9a; zu jedem Teil aus
--           KA_SELBSTTEST.teile gibt es genau eine Testprozedur und umgekehrt
-- RAHMEN    unbekannter Teil ORA-20880, ein zweiter Teil waehrend eines Teils
--           ORA-20881; KA_PRUEFVERGLEICH an zwei erfundenen Laeufen: neuer Fehler,
--           wieder OK, neu, entfallen, gleiche Namen (zurueckgerollt)
-- MATRIX    KA_MATRIX.pruefen: jede Methode aus dem Data Dictionary einmal, jede
--           Fassung gerufen, jede hat einen Ersatz, und ein Test ruft ihn. Eine
--           INFO, wenn noch eine arbeitet oder eine andere Ausnahme wirft als
--           Oracles eigene (SQLCODE 1)
-- ABDECKUNG jeder oeffentliche Name von ORDX steht in mindestens einem Test
-- MARKDOWN  die Zeilen fuer doc/KOMPATIBILITAET_METHODEN.md
-- TROCKEN   der Rahmen und die Matrix haengen nicht an Oracle Multimedia, jeder
--           Test, der daran haengt, ist im Trockenlauf eingeordnet
--
-- Schreibt KA_KOMPATIBILITAET neu, sonst nichts. Braucht kein geladenes Archiv.
--
-- Gespeicherte Prozedur; der Rahmen KA_SELBSTTEST zaehlt, gibt aus und merkt sich
-- das Ergebnis. Aufruf: EXEC ka_selbsttest.teil(108)
-- ===========================================================================

PROMPT
PROMPT === KA_TEST_108: Selbsttest und Kompatibilitaetsmatrix ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PROCEDURE ka_test_108 AS
  c_teil  CONSTANT PLS_INTEGER := 999;      -- erfundener Teil fuer KA_PRUEFVERGLEICH
  l_text  VARCHAR2(32767);
  l_n     PLS_INTEGER;
  l_n2    PLS_INTEGER;
  l_n3    PLS_INTEGER;
  l_n4    PLS_INTEGER;
  l_lauf  NUMBER;
  l_t0    TIMESTAMP;
  l_md    SYS.ODCIVARCHAR2LIST;

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
  BEGIN
    ka_selbsttest.melde(p_bereich, p_test, p_ok, p_info);
  END melde;

  FUNCTION fehlertext RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 2000);
  END fehlertext;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_jetzt TIMESTAMP := SYSTIMESTAMP;
    l_d     INTERVAL DAY(3) TO SECOND(3) := l_jetzt - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  PROCEDURE wirft(p_test VARCHAR2, p_block VARCHAR2, p_nummer PLS_INTEGER) IS
  BEGIN
    EXECUTE IMMEDIATE p_block;
    melde('RAHMEN', p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler');
  EXCEPTION
    WHEN OTHERS THEN
      melde('RAHMEN', p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer, SUBSTR(SQLERRM, 1, 200));
  END wirft;

  -- ein erfundener Lauf; p_zeilen: 'Test=STATUS'
  PROCEDURE lauf(p_zeilen SYS.ODCIVARCHAR2LIST) IS
  BEGIN
    INSERT INTO ka_prueflauf (teil, titel, status, dauer_ms, begonnen_am)
    VALUES (c_teil, 'erfunden', 'OK', 0, SYSDATE)
    RETURNING lauf_id INTO l_lauf;
    FOR i IN 1 .. p_zeilen.COUNT LOOP
      INSERT INTO ka_pruefzeile (lauf_id, nr, bereich, test, status)
      VALUES (l_lauf, i, 'PROBE', REGEXP_SUBSTR(p_zeilen(i), '^[^=]+'), REGEXP_SUBSTR(p_zeilen(i), '[^=]+$'));
    END LOOP;
  END lauf;

BEGIN
  -- ============================================================== SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_SELBSTTEST', 'PACKAGE'), ('KA_SELBSTTEST', 'PACKAGE BODY'),
                                          ('KA_MATRIX', 'PACKAGE'), ('KA_MATRIX', 'PACKAGE BODY'),
                                          ('KA_PRUEFLAUF', 'TABLE'), ('KA_PRUEFZEILE', 'TABLE'),
                                          ('KA_KOMPATIBILITAET', 'TABLE'), ('KA_PRUEFLAUF_BI', 'TRIGGER'),
                                          ('KA_PRUEFSTAND', 'VIEW'), ('KA_PRUEFVERGLEICH', 'VIEW'),
                                          ('KA_MATRIXSTAND', 'VIEW'), ('KA_ORDX_ABDECKUNG', 'VIEW'))
       AND status = 'VALID';
    l_text := 'KA_SELBSTTEST ' || ka_selbsttest.stand || ', KA_MATRIX ' || ka_matrix.stand;
    melde('SCHEMA', 'Pakete, Tabellen, Sichten gueltig, Stand 9a', l_n = 12 AND l_text = 'KA_SELBSTTEST 9a, KA_MATRIX 9a',
          l_n || ' von 12 gueltig, ' || l_text);
    SELECT COUNT(CASE WHEN t.teil IS NOT NULL AND o.object_name IS NOT NULL THEN 1 END),
           COUNT(*),
           LISTAGG(CASE WHEN o.object_name IS NULL THEN 'KA_TEST_' || t.teil || ' fehlt'
                        WHEN t.teil IS NULL THEN o.object_name || ' ohne Teil' END, ', ' ON OVERFLOW TRUNCATE)
             WITHIN GROUP (ORDER BY t.teil)
      INTO l_n, l_n2, l_text
      FROM (SELECT teil FROM TABLE(ka_selbsttest.teile)) t
      FULL OUTER JOIN (SELECT object_name FROM user_objects
                        WHERE object_type = 'PROCEDURE' AND object_name LIKE 'KA\_TEST\_%' ESCAPE '\'
                          AND status = 'VALID') o
        ON o.object_name = 'KA_TEST_' || t.teil;
    melde('SCHEMA', 'zu jedem Teil genau eine gueltige Testprozedur', l_n = l_n2 AND l_n >= 18,
          l_n || ' von ' || l_n2 || CASE WHEN l_text IS NOT NULL THEN ': ' || l_text END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Pakete, Tabellen, Sichten', FALSE, fehlertext);
  END;

  -- ============================================================== RAHMEN
  wirft('Teil 90', 'BEGIN ka_selbsttest.teil(90); END;', -20880);
  wirft('laufen mit einer falschen Nummer', 'BEGIN ka_selbsttest.laufen(''91,abc''); END;', -20880);
  wirft('Teil 91 waehrend dieses Teils', 'BEGIN ka_selbsttest.teil(91); END;', -20881);
  BEGIN
    lauf(SYS.ODCIVARCHAR2LIST('bleibt=OK', 'kaputt=OK', 'heil=FEHLER', 'faellt weg=OK', 'doppelt=OK', 'doppelt=FEHLER'));
    lauf(SYS.ODCIVARCHAR2LIST('bleibt=OK', 'kaputt=FEHLER', 'heil=INFO', 'kommt dazu=OK', 'doppelt=OK', 'doppelt=FEHLER'));
    SELECT LISTAGG(v.test || ' ' || v.wechsel, ', ') WITHIN GROUP (ORDER BY v.test, v.wiederholung)
      INTO l_text
      FROM ka_pruefvergleich v
     WHERE v.teil = c_teil;
    melde('RAHMEN', 'KA_PRUEFVERGLEICH: neuer Fehler, wieder OK, neu, entfallen',
          NVL(l_text, '-') = 'bleibt GLEICH, doppelt GLEICH, doppelt GLEICH, faellt weg ENTFALLEN, heil WIEDER OK, '
                             || 'kaputt NEU FEHLER, kommt dazu NEU', l_text);
    ROLLBACK;
    lauf(SYS.ODCIVARCHAR2LIST('eins=OK'));
    SELECT MAX(v.wechsel) INTO l_text FROM ka_pruefvergleich v WHERE v.teil = c_teil;
    ROLLBACK;
    SELECT COUNT(*) INTO l_n FROM ka_prueflauf WHERE teil = c_teil;
    melde('RAHMEN', 'ein einziger Lauf ist ERSTER LAUF; nichts bleibt zurueck', NVL(l_text, '-') = 'ERSTER LAUF' AND l_n = 0,
          l_text || ', ' || l_n || ' erfundene Laeufe uebrig');
    SELECT COUNT(*), COUNT(CASE WHEN p.status <> 'NIE GELAUFEN' THEN 1 END) INTO l_n, l_n2 FROM ka_pruefstand p;
    SELECT COUNT(*) INTO l_n3 FROM TABLE(ka_selbsttest.teile);
    melde('RAHMEN', 'KA_PRUEFSTAND: eine Zeile je Teil', l_n = l_n3, l_n || ' Zeilen, ' || l_n2 || ' Teile schon gelaufen');
  EXCEPTION
    WHEN OTHERS THEN
      l_text := fehlertext;
      ROLLBACK;
      melde('RAHMEN', 'KA_PRUEFVERGLEICH und KA_PRUEFSTAND', FALSE, l_text);
  END;

  -- ============================================================== MATRIX
  BEGIN
    l_t0 := SYSTIMESTAMP;
    ka_matrix.pruefen;
    l_n4 := ms_seit(l_t0);
    -- dieselbe Zaehlung mit eigenem SQL
    SELECT COUNT(*), SUM(n) INTO l_n, l_n2
      FROM (SELECT type_name, method_name, COUNT(*) AS n
              FROM all_type_methods
             WHERE owner = 'ORDSYS' AND method_name <> type_name
               AND type_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC', 'SI_STILLIMAGE', 'SI_COLOR',
                                 'SI_AVERAGECOLOR', 'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR', 'SI_TEXTURE',
                                 'SI_FEATURELIST')
             GROUP BY type_name, method_name
            UNION ALL
            SELECT object_name, procedure_name, COUNT(*)
              FROM all_procedures
             WHERE owner = 'ORDSYS' AND object_name IN ('ORD_IMAGE', 'ORD_AUDIO', 'ORD_VIDEO', 'ORD_DOC')
               AND procedure_name IS NOT NULL
             GROUP BY object_name, procedure_name
            UNION ALL
            SELECT 'SQLMM', object_name, 1
              FROM all_objects
             WHERE owner = 'ORDSYS' AND object_type IN ('FUNCTION', 'PROCEDURE')
               AND (object_name LIKE 'SI\_%' ESCAPE '\' OR object_name LIKE 'ORA\_SI\_%' ESCAPE '\'));
    SELECT COUNT(*), SUM(fassungen) INTO l_n3, l_lauf FROM ka_kompatibilitaet;
    melde('MATRIX', 'jede Methode aus dem Data Dictionary', l_n > 0 AND l_n = l_n3 AND l_n2 = l_lauf,
          l_n3 || ' Methoden mit ' || l_lauf || ' Fassungen in ' || l_n4 || ' ms');
    SELECT SUM(nicht_gerufen), LISTAGG(CASE WHEN nicht_gerufen > 0 THEN quelle || '.' || methode || ' (' || fehlertext || ')' END,
                                       ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY quelle, methode)
      INTO l_n, l_text
      FROM ka_kompatibilitaet;
    melde('MATRIX', 'jede Fassung gerufen', l_n = 0, NVL(l_text, 'alle'));
    SELECT SUM(laeuft), SUM(wirft), SUM(ohne_wirkung),
           LISTAGG(CASE WHEN laeuft > 0 THEN quelle || '.' || methode END, ', ' ON OVERFLOW TRUNCATE)
             WITHIN GROUP (ORDER BY quelle, methode)
      INTO l_n, l_n2, l_n3, l_text
      FROM ka_kompatibilitaet;
    melde('MATRIX', 'keine Methode von Oracle Multimedia arbeitet noch', CASE WHEN l_n = 0 THEN TRUE END,
          l_n2 || ' Fassungen werfen, ' || l_n3 || ' laufen ohne Wirkung' ||
          CASE WHEN l_text IS NOT NULL THEN ', es arbeiten: ' || l_text END);
    SELECT COUNT(*), LISTAGG(quelle || '.' || methode || ' ' || fehlercode || ' ' || fehlertext, ', ' ON OVERFLOW TRUNCATE)
                       WITHIN GROUP (ORDER BY quelle, methode)
      INTO l_n, l_text
      FROM ka_kompatibilitaet
     WHERE wirft > 0 AND fehlercode <> 1;
    melde('MATRIX', 'was wirft, wirft Oracles eigene Ausnahme (SQLCODE 1)', CASE WHEN l_n = 0 THEN TRUE END,
          NVL(l_text, 'alle'));
    SELECT COUNT(CASE WHEN ersatz IS NULL THEN 1 END),
           LISTAGG(CASE WHEN ersatz IS NULL THEN quelle || '.' || methode END, ', ' ON OVERFLOW TRUNCATE)
             WITHIN GROUP (ORDER BY quelle, methode)
      INTO l_n, l_text
      FROM ka_kompatibilitaet;
    melde('MATRIX', 'jede Methode hat einen Ersatz in ORDX', l_n = 0, NVL(l_text, 'alle'));
    SELECT COUNT(CASE WHEN testteile IS NULL THEN 1 END),
           LISTAGG(CASE WHEN testteile IS NULL THEN quelle || '.' || methode END, ', ' ON OVERFLOW TRUNCATE)
             WITHIN GROUP (ORDER BY quelle, methode)
      INTO l_n, l_text
      FROM ka_kompatibilitaet;
    melde('MATRIX', 'jeden Ersatz ruft ein Test', l_n = 0, NVL(l_text, 'alle'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('MATRIX', 'KA_MATRIX.pruefen', FALSE, fehlertext);
  END;

  -- =========================================================== ABDECKUNG
  BEGIN
    SELECT COUNT(*), COUNT(testteile), COUNT(DISTINCT paket),
           LISTAGG(CASE WHEN testteile IS NULL THEN paket || '.' || name END, ', ' ON OVERFLOW TRUNCATE)
             WITHIN GROUP (ORDER BY paket, name)
      INTO l_n, l_n2, l_n3, l_text
      FROM ka_ordx_abdeckung;
    melde('ABDECKUNG', 'jeder Name von ORDX steht in einem Test', l_n > 300 AND l_n = l_n2 AND l_n3 = 10,
          l_n2 || ' von ' || l_n || ' Namen in ' || l_n3 || ' Paketen' || CASE WHEN l_text IS NOT NULL THEN ', es fehlen: ' || l_text END);
    l_md := ka_matrix.markdown;
    l_n  := 0;
    FOR i IN 1 .. l_md.COUNT LOOP
      IF l_md(i) LIKE '| `setProperties` | %' THEN
        l_n := l_n + 1;
      END IF;
    END LOOP;
    SELECT COUNT(*) INTO l_n2 FROM ka_kompatibilitaet;
    melde('MARKDOWN', 'eine Zeile je Methode, setProperties viermal', l_md.COUNT > l_n2 AND l_n = 4,
          l_md.COUNT || ' Zeilen, setProperties ' || l_n);
  EXCEPTION
    WHEN OTHERS THEN
      melde('ABDECKUNG', 'KA_ORDX_ABDECKUNG und Markdown', FALSE, fehlertext);
  END;

  -- ============================================================= TROCKEN
  BEGIN
    SELECT COUNT(CASE WHEN t.wirkung = 'BLEIBT' THEN 1 END),
           LISTAGG(CASE WHEN NVL(t.wirkung, '-') <> 'BLEIBT' THEN s.column_value || ' ' || NVL(t.wirkung, 'fehlt') || ' ' || t.weg END,
                   ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY s.column_value)
      INTO l_n, l_text
      FROM TABLE(SYS.ODCIVARCHAR2LIST('KA_SELBSTTEST', 'KA_MATRIX', 'KA_PRUEFLAUF', 'KA_PRUEFZEILE', 'KA_KOMPATIBILITAET',
                                      'KA_PRUEFSTAND', 'KA_PRUEFVERGLEICH', 'KA_MATRIXSTAND', 'KA_ORDX_ABDECKUNG',
                                      'KA_TEST_108')) s
      LEFT JOIN ka_trockenlauf t ON t.objekt = s.column_value;
    melde('TROCKEN', 'Rahmen, Matrix und dieser Teil bleiben', l_n = 10, l_n || ' von 10' ||
          CASE WHEN l_text IS NOT NULL THEN ': ' || l_text END);
    SELECT COUNT(CASE WHEN wirkung <> 'BLEIBT' THEN 1 END),
           COUNT(CASE WHEN wirkung <> 'BLEIBT' AND NVL(ersatz, '-') <> 'ENTFAELLT' THEN 1 END)
      INTO l_n, l_n2
      FROM ka_trockenlauf
     WHERE objekt LIKE 'KA\_TEST\_%' ESCAPE '\';
    melde('TROCKEN', 'die Tests von Oracle Multimedia entfallen mit ihm', l_n > 0 AND l_n2 = 0,
          l_n || ' Testprozeduren fallen, ' || l_n2 || ' davon nicht eingeordnet');
  EXCEPTION
    WHEN OTHERS THEN
      melde('TROCKEN', 'Trockenlauf', FALSE, fehlertext);
  END;
END ka_test_108;
/
