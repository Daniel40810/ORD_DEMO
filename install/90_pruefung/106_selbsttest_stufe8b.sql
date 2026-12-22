-- ===========================================================================
-- ORD_DEMO - Stufe 8b / 106: Selbsttest Vergleich klassisch und modern
--
-- Aufruf als ORD_DEMO, ueblich ueber @install/selbsttest.sql. Voraussetzung:
-- @install/stufe8b_aktualisieren.sql (SYS) und @install/vergleich.sql.
--
-- SCHEMA    Sichten und Paket gueltig, Stand 8b, drei Indizes auf KA_MODERN
--           gueltig, nichts ausstehend
-- SICHT     KA_MODERN_UEBERSICHT: 22 Spalten je Medium wie KA_MEDIUM_UEBERSICHT
-- FRAGEN    zehn Fragen, jede mit Treffern und auf beiden Seiten denselben
-- ZUGRIFF   Schlagwort ueber den Multivalue-Index, Volltext ueber den Suchindex
-- SUCHE     an einer Kopie von B01: neuer Titel ist nach dem Ueberfuehren
--           sofort im Suchindex, der alte nicht mehr; nach dem Entfernen weg
-- PLATZ     vier Spuren; der Inhalt von KA_MODERN belegt mindestens so viel, wie
--           seine Medien gross sind, gemessen mit DBMS_SPACE
-- TROCKEN   was faellt und was bleibt, jedes fallende Objekt mit Ersatz; das
--           Neue aus Stufe 8 bleibt
-- FEHLER    unbekannte Frage, falsche Seite, falsche Zahl von Aufrufen
--
-- Legt ein Medium an (HINZUGEFUEGT) und entfernt es wieder.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 106 Selbsttest Stufe 8b: klassisch und modern vergleichen ===
DECLARE
  l_n PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_n FROM user_objects WHERE object_name = 'KA_VERGLEICH' AND object_type = 'PACKAGE';
  IF l_n = 0 THEN
    DBMS_OUTPUT.PUT_LINE('-> TEIL 106 LAEUFT NICHT: KA_VERGLEICH fehlt. Erst als SYS: @install/stufe8b_aktualisieren.sql,'
                         || ' dann als ORD_DEMO: @install/vergleich.sql');
    DBMS_OUTPUT.PUT_LINE('   Die folgenden Meldungen PLS-00201 sind die Folge davon.');
  END IF;
END;
/
DECLARE
  c_sep      CONSTANT VARCHAR2(1) := CHR(31);

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_t0       TIMESTAMP := SYSTIMESTAMP;
  l_text     VARCHAR2(32767);
  l_text2    VARCHAR2(32767);
  l_n        PLS_INTEGER;
  l_n2       PLS_INTEGER;
  l_n3       PLS_INTEGER;
  l_bytes    NUMBER;
  l_belegt   NUMBER;
  l_benutzt  NUMBER;
  l_medien   PLS_INTEGER;
  l_indizes  PLS_INTEGER := 0;
  l_blob     BLOB;
  l_b1       BLOB;
  l_liste    SYS.ODCIVARCHAR2LIST;
  k_kopie    VARCHAR2(20);
  v_lauf_max NUMBER;
  v_laeufe   PLS_INTEGER;
  v_prot     PLS_INTEGER;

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
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, 58) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION fehlertext RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK || ' ' || DBMS_UTILITY.FORMAT_ERROR_BACKTRACE, 1, 2000);
  END fehlertext;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  -- Zahl der Dokumente mit diesem Wort. Dynamisch: ohne Suchindex liesse sich
  -- der ganze Test nicht uebersetzen (ORA-40467)
  FUNCTION im_index(p_wort VARCHAR2) RETURN PLS_INTEGER IS
    l_x PLS_INTEGER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ka_modern n WHERE JSON_TEXTCONTAINS(n.dok, ''$'', ''' || p_wort || ''')'
      INTO l_x;
    RETURN l_x;
  END im_index;

  PROCEDURE wirft(p_test VARCHAR2, p_block VARCHAR2, p_nummer PLS_INTEGER) IS
  BEGIN
    EXECUTE IMMEDIATE p_block;
    melde('FEHLER', p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer, SUBSTR(SQLERRM, 1, 200));
  END wirft;

  PROCEDURE weg(p_kennung IN OUT VARCHAR2) IS
  BEGIN
    IF p_kennung IS NOT NULL THEN
      ka_laden.entfernen(p_kennung);
      p_kennung := NULL;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      melde('SUCHE', p_kennung || ' entfernen', FALSE, SQLERRM);
      p_kennung := NULL;
  END weg;

BEGIN
  -- ============================================================== SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_MODERN_UEBERSICHT', 'VIEW'), ('KA_PLATZVERGLEICH', 'VIEW'),
                                          ('KA_TROCKENLAUF', 'VIEW'), ('KA_VERGLEICH', 'PACKAGE'),
                                          ('KA_VERGLEICH', 'PACKAGE BODY'))
       AND status = 'VALID';
    l_text := 'KA_VERGLEICH ' || ka_vergleich.stand || ', ORDX Teilstufe ' || ordx.ordx_info.teilstufe;
    melde('SCHEMA', 'Sichten und Paket gueltig, Stand 8b',
          ja(l_n = 5 AND ka_vergleich.stand = '8b' AND ordx.ordx_info.teilstufe >= '8b'), l_n || ' von 5 gueltig, ' || l_text);
    SELECT COUNT(*), LISTAGG(index_name || ' ' || status, ', ') WITHIN GROUP (ORDER BY index_name)
      INTO l_indizes, l_text
      FROM user_indexes
     WHERE index_name IN ('KA_MODERN_BREITE_IX', 'KA_MODERN_WORT_IX', 'KA_MODERN_SUCH_IX')
       AND status = 'VALID' AND NVL(domidx_status, 'VALID') = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
    SELECT COUNT(*) INTO l_n2 FROM ctx_user_pending WHERE pnd_index_name = 'KA_MODERN_SUCH_IX';
    SELECT COUNT(*) INTO l_n3 FROM ctx_user_index_errors WHERE err_index_name = 'KA_MODERN_SUCH_IX';
    melde('SCHEMA', 'drei Indizes auf KA_MODERN gueltig, nichts ausstehend', l_indizes = 3 AND l_n2 = 0 AND l_n3 = 0,
          NVL(l_text, 'keiner') || '; ausstehend ' || l_n2 || ', mit Fehler ' || l_n3
          || CASE WHEN l_indizes < 3 THEN ' - erst @install/vergleich.sql' END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Sichten, Paket, Indizes', FALSE, fehlertext);
  END;

  SELECT COUNT(*) INTO l_medien FROM ka_medium;
  SELECT COUNT(*) INTO l_n FROM ka_modern;
  IF l_medien = 0 OR l_n < l_medien THEN
    melde('SICHT', 'Archiv', NULL, l_n || ' von ' || l_medien || ' Medien in KA_MODERN - vorher @install/laden.sql'
                                   || ' oder @install/migration.sql');
  END IF;

  -- =============================================================== SICHT
  BEGIN
    SELECT COUNT(*), LISTAGG(CASE WHEN x.abw IS NOT NULL THEN x.kennung || ':' || x.abw END, '; '
                             ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY x.kennung)
      INTO l_n, l_text
      FROM (SELECT u.kennung,
                   CASE WHEN DECODE(n.kennung, u.kennung, 1, 0) = 0               THEN ' kennung' END ||
                   CASE WHEN DECODE(n.art, u.art, 1, 0) = 0                       THEN ' art' END ||
                   CASE WHEN DECODE(n.titel, u.titel, 1, 0) = 0                   THEN ' titel' END ||
                   CASE WHEN DECODE(n.sammlung, u.sammlung, 1, 0) = 0             THEN ' sammlung' END ||
                   CASE WHEN DECODE(n.sammlung_name, u.sammlung_name, 1, 0) = 0   THEN ' sammlung_name' END ||
                   CASE WHEN DECODE(n.ort, u.ort, 1, 0) = 0                       THEN ' ort' END ||
                   CASE WHEN DECODE(n.aufgenommen_am, u.aufgenommen_am, 1, 0) = 0 THEN ' aufgenommen_am' END ||
                   CASE WHEN DECODE(n.dateiname, u.dateiname, 1, 0) = 0           THEN ' dateiname' END ||
                   CASE WHEN DECODE(n.status, u.status, 1, 0) = 0                 THEN ' status' END ||
                   CASE WHEN DECODE(n.meldung, u.meldung, 1, 0) = 0               THEN ' meldung' END ||
                   CASE WHEN DECODE(n.pruefsumme, u.pruefsumme, 1, 0) = 0         THEN ' pruefsumme' END ||
                   CASE WHEN DECODE(n.dublette_von, u.dublette_von, 1, 0) = 0     THEN ' dublette_von' END ||
                   CASE WHEN DECODE(n.mime_type, u.mime_type, 1, 0) = 0           THEN ' mime_type' END ||
                   CASE WHEN DECODE(n.format, u.format, 1, 0) = 0                 THEN ' format' END ||
                   CASE WHEN DECODE(n.groesse_bytes, u.groesse_bytes, 1, 0) = 0   THEN ' groesse_bytes' END ||
                   CASE WHEN DECODE(n.breite, u.breite, 1, 0) = 0                 THEN ' breite' END ||
                   CASE WHEN DECODE(n.hoehe, u.hoehe, 1, 0) = 0                   THEN ' hoehe' END ||
                   CASE WHEN DECODE(n.dauer, u.dauer, 1, 0) = 0                   THEN ' dauer' END ||
                   CASE WHEN DECODE(n.angelegt_am, u.angelegt_am, 1, 0) = 0       THEN ' angelegt_am' END ||
                   CASE WHEN DECODE(n.geaendert_am, u.geaendert_am, 1, 0) = 0     THEN ' geaendert_am' END ||
                   CASE WHEN DECODE(n.herkunft, u.herkunft, 1, 0) = 0             THEN ' herkunft' END AS abw
              FROM ka_medium_uebersicht u
              LEFT JOIN ka_modern_uebersicht n ON n.medium_id = u.medium_id) x;
    SELECT COUNT(*), LISTAGG(CASE WHEN n.column_name IS NULL THEN u.column_name END, ', ') WITHIN GROUP (ORDER BY u.column_id)
      INTO l_n2, l_text2
      FROM user_tab_columns u
      LEFT JOIN user_tab_columns n ON n.table_name = 'KA_MODERN_UEBERSICHT' AND n.column_name = u.column_name
     WHERE u.table_name = 'KA_MEDIUM_UEBERSICHT';
    melde('SICHT', 'KA_MODERN_UEBERSICHT Feld fuer Feld', l_n = l_medien AND l_text IS NULL,
          l_n || ' Medien' || CASE WHEN l_text IS NOT NULL THEN ', Abweichungen: ' || l_text ELSE ', keine Abweichung' END);
    melde('SICHT', 'alle Spalten ausser QUELLE', ja(l_text2 = 'QUELLE'), l_n2 || ' Spalten klassisch, es fehlt: ' || l_text2);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SICHT', 'KA_MODERN_UEBERSICHT Feld fuer Feld', FALSE, fehlertext);
  END;

  -- ===================================================== FRAGEN, ZUGRIFF
  IF l_indizes = 3 THEN
    l_n := 0;
    BEGIN
      FOR v IN (SELECT x.nr, x.frage, x.treffer_klassisch, x.treffer_modern, x.gleich, x.nur_klassisch, x.nur_modern,
                       x.fehler, x.median_klassisch, x.median_modern, x.weg_klassisch, x.weg_modern
                  FROM TABLE(ka_vergleich.vergleichen(NULL, 3)) x ORDER BY x.nr) LOOP
        l_n := l_n + 1;
        melde('FRAGEN', v.nr || ' ' || v.frage, v.gleich = 'JA' AND v.treffer_modern > 0,
              NVL(TO_CHAR(v.treffer_klassisch), '-') || ' klassisch, ' || NVL(TO_CHAR(v.treffer_modern), '-') || ' modern; Median '
              || v.median_klassisch || ' und ' || v.median_modern || ' ms'
              || CASE WHEN v.nur_klassisch IS NOT NULL THEN '; nur klassisch: ' || SUBSTR(v.nur_klassisch, 1, 400) END
              || CASE WHEN v.nur_modern IS NOT NULL THEN '; nur modern: ' || SUBSTR(v.nur_modern, 1, 400) END
              || CASE WHEN v.fehler IS NOT NULL THEN '; ' || SUBSTR(v.fehler, 1, 600) END);
        IF v.nr = 2 THEN
          -- der Suchindex waere auch ein Weg (INFO), die ganze Tabelle nicht
          melde('ZUGRIFF', 'Schlagwort ueber den Multivalue-Index',
                CASE WHEN INSTR(v.weg_modern, 'KA_MODERN_WORT_IX') > 0 THEN TRUE
                     WHEN INSTR(v.weg_modern, 'KA_MODERN_SUCH_IX') > 0 THEN NULL
                     ELSE FALSE END, v.weg_modern);
        ELSIF v.nr = 7 THEN
          melde('ZUGRIFF', 'Volltext ueber Suchindex und KA_TEXT_CTX',
                INSTR(v.weg_modern, 'KA_MODERN_SUCH_IX') > 0 AND INSTR(v.weg_modern, 'KA_TEXT_CTX') > 0, v.weg_modern);
        END IF;
        IF v.weg_klassisch LIKE 'nicht ermittelt%' OR v.weg_modern LIKE 'nicht ermittelt%' THEN
          melde('ZUGRIFF', 'Frage ' || v.nr || ': Zugriffsweg', FALSE, v.weg_klassisch || ' / ' || v.weg_modern);
        END IF;
      END LOOP;
      melde('FRAGEN', 'zehn Fragen gestellt', l_n = 10, l_n || ' von 10');
      l_liste := ka_vergleich.antwort(8, 'MODERN');
      melde('FRAGEN', 'antwort liefert die Zeilen einer Seite', l_liste.COUNT = 5 AND l_liste(1) LIKE '01 %',
            l_liste.COUNT || ' Zeilen, die erste: ' || CASE WHEN l_liste.COUNT > 0 THEN l_liste(1) END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('FRAGEN', 'zehn Fragen', FALSE, fehlertext);
    END;

    -- ============================================================= SUCHE
    SELECT NVL(MAX(lauf_id), 0), COUNT(*) INTO v_lauf_max, v_laeufe FROM ka_ladelauf;
    SELECT COUNT(*) INTO v_prot FROM ka_ladeprotokoll;
    BEGIN
      SELECT n.inhalt INTO l_b1 FROM ka_modern n WHERE n.kennung = 'B01';
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      DBMS_LOB.COPY(l_blob, l_b1, DBMS_LOB.GETLENGTH(l_b1));
      k_kopie := ka_laden.hinzufuegen(l_blob, 'selbsttest_106.jpg', 'Selbsttest 106 Quittenschoner', 'LEUCHTTURM',
                                      p_ort => 'BUESUM', p_schlagworte => 'Selbsttest106');
      DBMS_LOB.FREETEMPORARY(l_blob);
      l_n := im_index('Quittenschoner');
      SELECT COUNT(*) INTO l_n2 FROM ka_modern n
       WHERE JSON_EXISTS(n.dok, '$.schlagworte[*]?(@.string() == "Selbsttest106")');
      melde('SUCHE', 'neues Medium sofort im Suchindex, Schlagwort auch', l_n = 1 AND l_n2 = 1,
            k_kopie || ': Volltext ' || l_n || ', Schlagwort ' || l_n2);
      UPDATE ka_medium SET titel = 'Selbsttest 106 Dattelbrigg' WHERE kennung = k_kopie;
      COMMIT;
      l_text := ka_migration.ueberfuehren(k_kopie);
      l_n    := im_index('Dattelbrigg');
      l_n2   := im_index('Quittenschoner');
      melde('SUCHE', 'nach neuem Titel und Ueberfuehren: neu ja, alt nein', l_n = 1 AND l_n2 = 0,
            'neu ' || l_n || ', alt ' || l_n2);
      weg(k_kopie);
      l_n := im_index('Dattelbrigg');
      SELECT COUNT(*) INTO l_n2 FROM ctx_user_pending WHERE pnd_index_name = 'KA_MODERN_SUCH_IX';
      melde('SUCHE', 'nach dem Entfernen nicht mehr gefunden', l_n = 0 AND l_n2 = 0, l_n || ' Treffer, ausstehend ' || l_n2);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := fehlertext;
        ROLLBACK;
        melde('SUCHE', 'Kopie von B01', FALSE, l_text);
        weg(k_kopie);
    END;
    BEGIN
      DELETE FROM ka_ladelauf
       WHERE lauf_id > v_lauf_max AND quelle = 'HINZUGEFUEGT' AND filter = 'selbsttest_106.jpg';
      COMMIT;
      SELECT COUNT(*) INTO l_n FROM ka_medium WHERE dateiname = 'selbsttest_106.jpg';
      SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf;
      SELECT COUNT(*) INTO l_n3 FROM ka_ladeprotokoll;
      melde('SUCHE', 'aufgeraeumt', l_n = 0 AND l_n2 = v_laeufe AND l_n3 = v_prot,
            l_n || ' Medien uebrig, ' || l_n2 || ' Laeufe (vorher ' || v_laeufe || '), ' || l_n3 ||
            ' Protokollzeilen (vorher ' || v_prot || ')');
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'aufgeraeumt', FALSE, fehlertext);
    END;
  END IF;

  -- =============================================================== PLATZ
  BEGIN
    SELECT COUNT(DISTINCT spur), LISTAGG(spur || ' ' || belegt || '/' || benutzt || ' MB', ', ') WITHIN GROUP (ORDER BY spur)
      INTO l_n, l_text
      FROM (SELECT spur, SUM(belegt_mb) AS belegt, SUM(benutzt_mb) AS benutzt FROM ka_platzvergleich GROUP BY spur);
    melde('PLATZ', 'vier Spuren, belegt und benutzt', l_n = 4, l_text);
    SELECT MAX(p.belegt), MAX(p.benutzt), MAX(p.messung) INTO l_belegt, l_benutzt, l_text
      FROM TABLE(ka_vergleich.platz) p
     WHERE p.tabelle = 'KA_MODERN' AND p.segment = 'KA_MODERN_INHALT_LOB';
    SELECT SUM(DBMS_LOB.GETLENGTH(inhalt)) INTO l_bytes FROM ka_modern;
    melde('PLATZ', 'Inhalt von KA_MODERN: Medien <= benutzt <= belegt',
          ja(l_text = 'DBMS_SPACE' AND l_bytes <= l_benutzt AND l_benutzt <= l_belegt),
          'Medien ' || l_bytes || ', benutzt ' || l_benutzt || ', belegt ' || l_belegt || ' Byte (' || l_text || ')');
    SELECT COUNT(*), LISTAGG(DISTINCT p.tabelle, ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY p.tabelle)
      INTO l_n, l_text
      FROM TABLE(ka_vergleich.platz) p WHERE p.messung = 'SEGMENT';
    melde('PLATZ', 'Segmente ohne genaue Messung', NULL, l_n || ': ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('PLATZ', 'Platz je Spur', FALSE, fehlertext);
  END;

  -- ============================================================= TROCKEN
  BEGIN
    SELECT COUNT(*), COUNT(CASE WHEN wirkung <> 'BLEIBT' THEN 1 END),
           LISTAGG(CASE WHEN ersatz_durch = 'nicht eingeordnet' THEN objekt END, ', ') WITHIN GROUP (ORDER BY objekt)
      INTO l_n, l_n2, l_text
      FROM ka_trockenlauf;
    melde('TROCKEN', 'jedes fallende Objekt mit Angabe zum Ersatz', l_n2 > 0 AND l_text IS NULL,
          l_n2 || ' von ' || l_n || ' haengen an Oracle Multimedia' || CASE WHEN l_text IS NOT NULL THEN ', nicht eingeordnet: '
          || l_text END);
    -- was nach dem Inventar (doc/pruefung/stufe8.md) faellt
    SELECT COUNT(CASE WHEN t.wirkung = s.soll THEN 1 END),
           LISTAGG(CASE WHEN NVL(t.wirkung, '-') <> s.soll THEN s.objekt || ' ' || NVL(t.wirkung, 'fehlt') || ' statt ' || s.soll END,
                   ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY s.objekt)
      INTO l_n, l_text
      FROM (SELECT REGEXP_SUBSTR(column_value, '[^ ]+', 1, 1) AS objekt, REGEXP_SUBSTR(column_value, '[^ ]+', 1, 2) AS soll
              FROM TABLE(SYS.ODCIVARCHAR2LIST(
                'KA_BILD UNGUELTIG', 'KA_AUDIO UNGUELTIG', 'KA_VIDEO UNGUELTIG', 'KA_DOKUMENT UNGUELTIG',
                'KA_ABLEITUNG UNGUELTIG', 'KA_METADATEN UNGUELTIG', 'KA_MEDIUM_UEBERSICHT UNGUELTIG',
                'KA_LADEN RUMPF', 'KA_AEHNLICH RUMPF', 'KA_RAUM RUMPF', 'KA_META RUMPF', 'KA_VOLLTEXT RUMPF',
                'KA_MIGRATION RUMPF', 'KA_SUCHE LAUFZEIT', 'ORDX_FORMAT UNGUELTIG', 'ORDX_IMAGE UNGUELTIG',
                'ORDX_SI UNGUELTIG', 'ORDX_FORMATE UNGUELTIG'))) s
      LEFT JOIN ka_trockenlauf t ON t.objekt = s.objekt;
    melde('TROCKEN', 'faellt wie im Inventar (18 Stichproben)', l_n = 18, l_n || ' von 18' ||
          CASE WHEN l_text IS NOT NULL THEN ': ' || l_text END);
    SELECT COUNT(CASE WHEN t.wirkung = 'BLEIBT' THEN 1 END),
           LISTAGG(CASE WHEN NVL(t.wirkung, '-') <> 'BLEIBT' THEN s.column_value || ' ' || NVL(t.wirkung, 'fehlt') || ' ' || t.weg END,
                   ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY s.column_value)
      INTO l_n, l_text
      FROM TABLE(SYS.ODCIVARCHAR2LIST('KA_MODERN', 'KA_MODERN_BILD', 'KA_MODERN_UEBERSICHT', 'KA_VERGLEICH',
                                      'KA_PLATZVERGLEICH', 'KA_TROCKENLAUF', 'KA_MEDIUM', 'KA_TEXT', 'KA_POSITION', 'KA_ROH',
                                      'ORDX_MODERN', 'ORDX_INFO', 'ORDX_ENGINE', 'ORDX_INTERN', 'ORDX_FEHLER')) s
      LEFT JOIN ka_trockenlauf t ON t.objekt = s.column_value;
    melde('TROCKEN', 'bleibt: das Neue aus Stufe 8, Kopfsatz, Text, Position', l_n = 15, l_n || ' von 15' ||
          CASE WHEN l_text IS NOT NULL THEN ': ' || l_text END);
    SELECT COUNT(*), MAX(objekt || ' ' || wirkung) INTO l_n, l_text
      FROM ka_trockenlauf WHERE art = 'JAVA' AND wirkung = 'BLEIBT' AND objekt LIKE '119 %';
    melde('TROCKEN', 'die Java-Engine bleibt', l_n = 1, NVL(l_text, 'keine Zeile'));
  EXCEPTION
    WHEN OTHERS THEN
      melde('TROCKEN', 'Trockenlauf', FALSE, fehlertext);
  END;

  -- ============================================================== FEHLER
  wirft('Frage 11', 'DECLARE l SYS.ODCIVARCHAR2LIST; BEGIN l := ka_vergleich.antwort(11, ''MODERN''); END;', -20875);
  wirft('Seite QUER', 'DECLARE l SYS.ODCIVARCHAR2LIST; BEGIN l := ka_vergleich.antwort(1, ''QUER''); END;', -20876);
  wirft('0 Aufrufe', 'DECLARE n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM TABLE(ka_vergleich.vergleichen(1, 0)); END;', -20876);

  -- ================================================================ ENDE
  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 AND l_indizes = 3 THEN '   -> Teil 106 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);
END;
/
