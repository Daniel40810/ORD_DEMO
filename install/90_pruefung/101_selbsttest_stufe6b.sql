-- ===========================================================================
-- ORD_DEMO - Stufe 6b / 101: Selbsttest Aehnlichkeit im Archiv (als ORD_DEMO)
--
-- Prueft die Merkmale im Kuestenarchiv und das Paket KA_AEHNLICH gegen
-- media/merkmale.json (Merkmallauf der Engine ausserhalb der Datenbank).
-- Braucht das geladene Archiv mit Merkmalen (@install/laden.sql ab 6b oder
-- @install/merkmale.sql); sonst INFO-Zeilen. Teil 99 hat vorher B41 und B06
-- neu geladen, deren Merkmale stammen also aus KA_LADEN.
--
-- SCHEMA    Tabelle, Spalten, Sicht, Paket gueltig mit Stand 6b, KA_LADEN 7c
-- MERKMAL   jedes lesbare Bild und jeder Film hat Merkmale wie ausserhalb,
--           ohne Inhalt, aktuell; Fehlerfaelle haben keine; veraltet, wenn die
--           Pruefsumme nicht mehr passt, und nach dem Rechnen wieder
--           aktuell (zurueckgerollt)
-- SUCHE     zu_medium: die fuenf aehnlichsten wie ausserhalb (sechs
--           Suchbilder), Gewichte, Sammlung, Anzahl; zu_bild mit einer Datei;
--           zu_farbe nach Mittel und nach Anteil; zu_merkmalen
-- FARBEN    farben: Histogramm als Zeilen
-- PALETTE   farbname und paletten gegen COLOR_ADMIN, nachgerechnet in SQL
--           (ohne COLOR_ADMIN: NULL bzw. ORA-20825)
-- FEHLER    ORA-20820 bis 20824, ORA-20702 aus ORDX
--
-- Schreibt nichts fest.
-- Ausgabe: Ergebnistabelle (implizites Ergebnis) + DBMS_OUTPUT.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 101 Selbsttest Stufe 6b: Aehnlichkeit im Archiv (KA_AEHNLICH) ===
DECLARE
  c_sep  CONSTANT VARCHAR2(1)   := CHR(31);
  c_dir  CONSTANT VARCHAR2(30)  := 'ORD_DEMO_MEDIEN';
  c_b01  CONSTANT VARCHAR2(100) := 'bilder/b01_leuchtturm_westerhever_morgen.jpg';

  l_zeilen SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok     PLS_INTEGER := 0;
  l_fehl   PLS_INTEGER := 0;
  l_info   PLS_INTEGER := 0;
  l_cur    SYS_REFCURSOR;
  l_soll   CLOB;
  l_t0     TIMESTAMP := SYSTIMESTAMP;
  l_t1     TIMESTAMP;
  l_text   VARCHAR2(4000);
  l_abw    VARCHAR2(3000);
  l_n      NUMBER;
  l_n2     NUMBER;
  l_n3     NUMBER;
  l_da     BOOLEAN := FALSE;   -- Archiv mit Merkmalen und Sollwerte da
  l_lob    BLOB;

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

  -- Zahl mit Punkt, unabhaengig von der Sitzung
  FUNCTION z(p NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN NVL(RTRIM(TO_CHAR(p, 'FM9999999990D9999', 'NLS_NUMERIC_CHARACTERS=''.,'''), '.'), 'NULL');
  END z;

  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF NVL(LENGTH(p_liste), 0) < 2500 THEN
      p_liste := p_liste || CASE WHEN p_liste IS NOT NULL THEN '; ' END || SUBSTR(p_text, 1, 300);
    END IF;
  END dazu;

  PROCEDURE soll_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_datei BFILE := BFILENAME(c_dir, 'merkmale.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_soll, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_soll, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  END soll_laden;

  -- die Abfrage muss mit p_nummer werfen
  PROCEDURE wirft(p_test VARCHAR2, p_quelle VARCHAR2, p_nummer PLS_INTEGER) IS
    l_anzahl NUMBER;
  BEGIN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM TABLE(' || p_quelle || ')' INTO l_anzahl;
    melde('FEHLER', p_test || ' -> ORA' || p_nummer, FALSE, 'kein Fehler, ' || l_anzahl || ' Zeilen');
  EXCEPTION
    WHEN OTHERS THEN
      melde('FEHLER', p_test || ' -> ORA' || p_nummer, SQLCODE = p_nummer, SQLERRM);
  END wirft;

BEGIN
  -- ============================================================== SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_MERKMAL', 'TABLE'), ('KA_BILDMERKMALE', 'VIEW'),
                                          ('KA_AEHNLICH', 'PACKAGE'), ('KA_AEHNLICH', 'PACKAGE BODY'))
       AND status = 'VALID';
    SELECT COUNT(*) INTO l_n2
      FROM user_tab_columns
     WHERE table_name IN ('KA_BILD', 'KA_VIDEO') AND column_name = 'STILLIMAGE' AND data_type = 'SI_STILLIMAGE';
    l_text := ka_aehnlich.stand || ', KA_LADEN ' || ka_laden.stand;
    melde('SCHEMA', 'Tabelle, Spalten, Sicht, Paket (Stand 6b, KA_LADEN 7c)',
          l_n = 4 AND l_n2 = 2 AND gleich(l_text, '6b, KA_LADEN 7c'),
          l_n || ' von 4 Objekten gueltig, ' || l_n2 || ' von 2 Spalten, Stand ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Tabelle, Spalten, Sicht, Paket (Stand 6b, KA_LADEN 7c)', FALSE, SQLERRM);
  END;

  -- ============================================================= MERKMAL
  BEGIN
    soll_laden;
    SELECT COUNT(*) INTO l_n
      FROM JSON_TABLE(l_soll, '$.merkmale[*]' COLUMNS (kennung VARCHAR2(20) PATH '$.kennung'));
    SELECT COUNT(*) INTO l_n2 FROM ka_medium WHERE herkunft = 'MANIFEST' AND status = 'ANALYSIERT';
    SELECT COUNT(*) INTO l_n3 FROM ka_merkmal;
    IF l_n2 = 0 THEN
      melde('MERKMAL', 'Archiv mit Merkmalen', NULL, 'Archiv nicht geladen - erst @install/laden.sql');
    ELSIF l_n3 = 0 THEN
      melde('MERKMAL', 'Archiv mit Merkmalen', NULL, 'noch keine Merkmale - erst @install/merkmale.sql');
    ELSE
      l_da := l_n > 0;
      melde('MERKMAL', 'media/merkmale.json und Archiv', l_da,
            l_n || ' Medien im Soll, ' || l_n3 || ' Medien mit Merkmalen im Archiv');
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      melde('MERKMAL', 'media/merkmale.json und Archiv', FALSE,
            SQLERRM || ' - erst den Prueflauf der Engine laufen lassen (NetBeans: Run, F6)');
  END;

  IF l_da THEN
    BEGIN
      l_abw := NULL;
      l_n   := 0;
      l_n2  := 0;
      FOR s IN (SELECT j.kennung, j.soll_merkmale, j.quelle AS soll_quelle, x.medium_id, x.merkmale, x.quelle, x.aktuell
                  FROM (SELECT kennung, aus AS quelle,
                               farbe || '|' || histogramm || '|' || positionen || '|' || textur AS soll_merkmale
                          FROM JSON_TABLE(l_soll, '$.merkmale[*]'
                                 COLUMNS (kennung    VARCHAR2(20)   PATH '$.kennung',
                                          aus        VARCHAR2(10)   PATH '$.aus',
                                          farbe      VARCHAR2(10)   PATH '$.farbe',
                                          histogramm VARCHAR2(3000) PATH '$.histogramm',
                                          positionen VARCHAR2(200)  PATH '$.positionen',
                                          textur     VARCHAR2(200)  PATH '$.textur'))) j
                  LEFT JOIN ka_bildmerkmale x ON x.kennung = j.kennung
                 ORDER BY j.kennung) LOOP
        l_n := l_n + 1;
        IF s.medium_id IS NULL THEN
          dazu(l_abw, s.kennung || ' ohne Merkmale');
        ELSIF NOT gleich(s.merkmale, s.soll_merkmale) THEN
          dazu(l_abw, s.kennung || ' weicht ab: ' || SUBSTR(s.merkmale, 1, 60));
        ELSIF NOT gleich(s.aktuell, 'JA') THEN
          dazu(l_abw, s.kennung || ' nicht aktuell');
        ELSIF NOT gleich(s.quelle, CASE s.soll_quelle WHEN 'ORIGINAL' THEN 'BILD' ELSE 'STANDBILD' END) THEN
          dazu(l_abw, s.kennung || ' Quelle ' || s.quelle);
        ELSE
          l_n2 := l_n2 + 1;
        END IF;
      END LOOP;
      melde('MERKMAL', 'Bilder und Filme wie ausserhalb der Datenbank', l_abw IS NULL AND l_n2 = l_n,
            l_n2 || ' von ' || l_n || ' gleich und aktuell' || CASE WHEN l_abw IS NOT NULL THEN ' - ' || l_abw END);
    EXCEPTION
      WHEN OTHERS THEN
        melde('MERKMAL', 'Bilder und Filme wie ausserhalb der Datenbank', FALSE, SQLERRM);
    END;
    BEGIN
      SELECT COUNT(CASE WHEN m.status = 'ANALYSIERT' AND k.medium_id IS NULL THEN 1 END),
             COUNT(CASE WHEN m.status <> 'ANALYSIERT' AND k.medium_id IS NOT NULL THEN 1 END),
             COUNT(k.medium_id)
        INTO l_n, l_n2, l_n3
        FROM ka_medium m
        LEFT JOIN ka_merkmal k ON k.medium_id = m.medium_id
       WHERE m.art IN ('BILD', 'VIDEO');
      melde('MERKMAL', 'alle lesbaren Medien, keine Fehlerfaelle', l_n = 0 AND l_n2 = 0,
            l_n3 || ' mit Merkmalen, lesbar ohne: ' || l_n || ', Fehlerfaelle mit: ' || l_n2);
      SELECT COUNT(*) INTO l_n FROM ka_bild b
       WHERE b.stillimage IS NOT NULL AND b.stillimage.content_SI IS NOT NULL;
      SELECT COUNT(*) INTO l_n2 FROM ka_video v
       WHERE v.stillimage IS NOT NULL AND v.stillimage.content_SI IS NOT NULL;
      melde('MERKMAL', 'STILLIMAGE ohne Kopie des Bildes', l_n = 0 AND l_n2 = 0,
            l_n + l_n2 || ' Zeilen mit Inhalt');
    EXCEPTION
      WHEN OTHERS THEN
        melde('MERKMAL', 'alle lesbaren Medien, keine Fehlerfaelle', FALSE, SQLERRM);
    END;
    BEGIN
      SELECT x.farbe || ' ' || x.rot || '/' || x.gruen || '/' || x.blau || ' ' || x.farben || ' ' || x.hauptfarbe || ' ' ||
             z_text || ' ' || x.breite || 'x' || x.hoehe
        INTO l_text
        FROM (SELECT b.*, TO_CHAR(b.hauptanteil, 'FM990D0000', 'NLS_NUMERIC_CHARACTERS=''.,''') || ' ' ||
                          TO_CHAR(b.grobheit, 'FM990D0000', 'NLS_NUMERIC_CHARACTERS=''.,''') || ' ' ||
                          TO_CHAR(b.kanten, 'FM990D0000', 'NLS_NUMERIC_CHARACTERS=''.,''') AS z_text
                FROM ka_bildmerkmale b) x
       WHERE x.kennung = 'B01';
      melde('MERKMAL', 'KA_BILDMERKMALE: Zahlen aus dem Text (B01)',
            gleich(l_text, '8D9598 141/149/152 23 6484B1 25.1429 50.8644 28.0423 1280x720'), l_text);
    EXCEPTION
      WHEN OTHERS THEN
        melde('MERKMAL', 'KA_BILDMERKMALE: Zahlen aus dem Text (B01)', FALSE, SQLERRM);
    END;
    BEGIN
      UPDATE ka_merkmal SET pruefsumme = RPAD('0', 64, '0')
       WHERE medium_id = (SELECT medium_id FROM ka_medium WHERE kennung = 'B01');
      SELECT aktuell INTO l_text FROM ka_bildmerkmale WHERE kennung = 'B01';
      SELECT medium_id INTO l_n FROM ka_medium WHERE kennung = 'B01';
      ka_aehnlich.merkmale_anlegen(l_n, NULL, l_abw);
      SELECT l_text || ' -> ' || aktuell INTO l_text FROM ka_bildmerkmale WHERE kennung = 'B01';
      ROLLBACK;
      melde('MERKMAL', 'veraltet bei anderer Pruefsumme, neu gerechnet', gleich(l_text, 'NEIN -> JA'),
            l_text || ', ' || l_abw);
    EXCEPTION
      WHEN OTHERS THEN
        ROLLBACK;
        melde('MERKMAL', 'veraltet bei anderer Pruefsumme, neu gerechnet', FALSE, SQLERRM);
    END;

    -- ============================================================= SUCHE
    FOR g IN (SELECT DISTINCT gesucht
                FROM JSON_TABLE(l_soll, '$.scores[*]' COLUMNS (gesucht VARCHAR2(20) PATH '$.gesucht'))
               ORDER BY gesucht) LOOP
      BEGIN
        l_t1 := SYSTIMESTAMP;
        -- eigene, hinzugefuegte Medien stehen nicht im Soll und zaehlen hier nicht mit
        SELECT LISTAGG(kennung, ',') WITHIN GROUP (ORDER BY platz)
          INTO l_text
          FROM (SELECT t.kennung, ROW_NUMBER() OVER (ORDER BY t.rang) AS platz
                  FROM TABLE(ka_aehnlich.zu_medium(g.gesucht)) t
                 WHERE t.kennung IN (SELECT kennung
                                       FROM JSON_TABLE(l_soll, '$.merkmale[*]'
                                              COLUMNS (kennung VARCHAR2(20) PATH '$.kennung'))))
         WHERE platz <= 5;
        SELECT MAX(treffer) INTO l_abw
          FROM JSON_TABLE(l_soll, '$.treffer[*]' COLUMNS (kennung VARCHAR2(20)  PATH '$.kennung',
                                                          treffer VARCHAR2(400) PATH '$.treffer'))
         WHERE kennung = g.gesucht;
        melde('SUCHE', 'zu_medium(' || g.gesucht || '): die fuenf aehnlichsten', gleich(l_text, l_abw),
              l_text || CASE WHEN NOT gleich(l_text, l_abw) THEN ' - erwartet ' || l_abw END || ', '
              || ms_seit(l_t1) || ' ms');
      EXCEPTION
        WHEN OTHERS THEN
          melde('SUCHE', 'zu_medium(' || g.gesucht || '): die fuenf aehnlichsten', FALSE, SQLERRM);
      END;
    END LOOP;

    BEGIN
      -- SCORE gegen die Einzelscores nachgerechnet, Reihenfolge und Rang
      SELECT COUNT(*),
             COUNT(CASE WHEN ABS(t.score - ROUND((2 * t.farbe + 0.5 * t.textur) / 2.5, 4)) > 0.0001 THEN 1 END),
             COUNT(CASE WHEN t.score < t.davor OR t.rang <> t.zeile THEN 1 END)
        INTO l_n, l_n2, l_n3
        FROM (SELECT x.*, LAG(x.score) OVER (ORDER BY x.rang) AS davor, ROW_NUMBER() OVER (ORDER BY x.score, x.kennung) AS zeile
                FROM TABLE(ka_aehnlich.zu_medium('B09', 2, 0, NULL, 0.5)) x) t;
      melde('SUCHE', 'Gewichte Farbe 2, Textur 0.5', l_n > 0 AND l_n2 = 0 AND l_n3 = 0,
            l_n || ' Treffer, falsch gewogen ' || l_n2 || ', falsch sortiert ' || l_n3);
      SELECT COUNT(*), COUNT(CASE WHEN t.sammlung <> 'LEUCHTTURM' OR t.kennung = 'B01' THEN 1 END), MAX(t.rang)
        INTO l_n, l_n2, l_n3
        FROM TABLE(ka_aehnlich.zu_medium('B01', p_sammlung => 'leuchtturm', p_anzahl => 4)) t;
      melde('SUCHE', 'Sammlung und Anzahl', l_n = 4 AND l_n2 = 0 AND l_n3 = 4,
            l_n || ' Treffer, fremde Sammlung oder selbst: ' || l_n2);
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'Gewichte, Sammlung, Anzahl', FALSE, SQLERRM);
    END;
    BEGIN
      -- fremdes Bild: die Datei von B01; B01 und seine Dublette F14 sind gleich
      DECLARE
        l_ziel  INTEGER := 1;
        l_quell INTEGER := 1;
        l_bf    BFILE := BFILENAME(c_dir, c_b01);
      BEGIN
        DBMS_LOB.CREATETEMPORARY(l_lob, TRUE);
        DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
        DBMS_LOB.LOADBLOBFROMFILE(l_lob, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
        DBMS_LOB.FILECLOSE(l_bf);
      END;
      SELECT LISTAGG(t.kennung || '=' || t.score, ',') WITHIN GROUP (ORDER BY t.rang) INTO l_text
        FROM TABLE(ka_aehnlich.zu_bild(l_lob)) t
       WHERE t.score = 0;
      melde('SUCHE', 'zu_bild mit der Datei von B01', gleich(l_text, 'B01=0,F14=0'), l_text);
      DBMS_LOB.FREETEMPORARY(l_lob);
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'zu_bild mit der Datei von B01', FALSE, SQLERRM);
    END;
    BEGIN
      SELECT MAX(CASE WHEN t.rang = 1 THEN t.kennung END) || ' ' || MAX(CASE WHEN t.rang = 1 THEN t.score END)
             || ', ' || COUNT(t.histogramm)
        INTO l_text
        FROM TABLE(ka_aehnlich.zu_farbe('#8d9598')) t;
      melde('SUCHE', 'zu_farbe: Durchschnittsfarbe von B01', gleich(l_text, 'B01 0, 0'), l_text);
      -- mindestens 20 Prozent: 0 haben genau die Bilder, in deren Histogramm die Farbe so oft steht
      SELECT LISTAGG(t.kennung, ',') WITHIN GROUP (ORDER BY t.rang) INTO l_text
        FROM TABLE(ka_aehnlich.zu_farbe('6484B1', 20)) t
       WHERE t.score = 0;
      SELECT COUNT(*) INTO l_n FROM TABLE(ka_aehnlich.zu_farbe('6484B1', 26)) t WHERE t.score = 0;
      melde('SUCHE', 'zu_farbe: mindestens 20 Prozent', gleich(l_text, 'B01,F14') AND l_n = 0,
            '20 Prozent: ' || l_text || ', 26 Prozent: ' || l_n || ' Medien');
      SELECT COUNT(*), COUNT(t.position), COUNT(t.farbe) INTO l_n, l_n2, l_n3
        FROM TABLE(ka_aehnlich.zu_merkmalen('||' || RTRIM(RPAD('FFFFFF ', 63, 'FFFFFF ')) || '|', p_anzahl => 3)) t;
      melde('SUCHE', 'zu_merkmalen: nur Positionen (alles weiss)', l_n = 3 AND l_n2 = 3 AND l_n3 = 0,
            l_n || ' Treffer mit Positionsscore, ohne Farbscore');
    EXCEPTION
      WHEN OTHERS THEN
        melde('SUCHE', 'zu_farbe, zu_merkmalen', FALSE, SQLERRM);
    END;

    -- ============================================================ FARBEN
    BEGIN
      SELECT COUNT(*) || ' ' || MAX(CASE WHEN f.nr = 1 THEN f.farbe || ' ' || f.rot || '/' || f.gruen || '/' || f.blau END),
             SUM(f.anteil), COUNT(f.name)
        INTO l_text, l_n, l_n2
        FROM TABLE(ka_aehnlich.farben('B01')) f;
      melde('FARBEN', 'farben(B01): Histogramm als Zeilen', gleich(l_text, '23 6484B1 100/132/177') AND l_n = 100,
            l_text || ', zusammen ' || z(l_n) || ' Prozent, ' || l_n2 || ' mit Namen');
    EXCEPTION
      WHEN OTHERS THEN
        melde('FARBEN', 'farben(B01): Histogramm als Zeilen', FALSE, SQLERRM);
    END;

    -- =========================================================== PALETTE
    IF ka_aehnlich.mit_color_admin = 1 THEN
      BEGIN
        EXECUTE IMMEDIATE
          'SELECT TO_CHAR(r, ''FM0X'') || TO_CHAR(g, ''FM0X'') || TO_CHAR(b, ''FM0X'') || '' '' || color_name'
          || ' FROM color_admin.ca_color WHERE color_id = (SELECT MIN(color_id) FROM color_admin.ca_color'
          || ' WHERE color_name IS NOT NULL)' INTO l_text;
        l_abw := ka_aehnlich.farbname(SUBSTR(l_text, 1, 6));
        melde('PALETTE', 'farbname: die erste Farbe von COLOR_ADMIN', gleich(l_abw, SUBSTR(l_text, 8)),
              l_text || ' -> ' || l_abw);
      EXCEPTION
        WHEN OTHERS THEN
          melde('PALETTE', 'farbname: die erste Farbe von COLOR_ADMIN', FALSE, SQLERRM);
      END;
      DECLARE
        l_name    VARCHAR2(100);
        l_id      NUMBER;
        l_deckung NUMBER;
        l_nutzung NUMBER;
        l_soll_d  NUMBER;
        l_soll_n  NUMBER;
      BEGIN
        l_t1 := SYSTIMESTAMP;
        SELECT COUNT(*), COUNT(CASE WHEN ABS(p.score - (p.deckung + p.nutzung) / 2) > 0.0001 OR p.score < p.davor
                                    THEN 1 END),
               MAX(CASE WHEN p.rang = 1 THEN p.palette_id END), MAX(CASE WHEN p.rang = 1 THEN p.name END),
               MAX(CASE WHEN p.rang = 1 THEN p.deckung END), MAX(CASE WHEN p.rang = 1 THEN p.nutzung END)
          INTO l_n, l_n2, l_id, l_name, l_deckung, l_nutzung
          FROM (SELECT x.*, LAG(x.score) OVER (ORDER BY x.rang) AS davor
                  FROM TABLE(ka_aehnlich.paletten('B01')) x) p;
        EXECUTE IMMEDIATE 'SELECT COUNT(DISTINCT palette_id) FROM color_admin.ca_palette_v' INTO l_n3;
        melde('PALETTE', 'paletten(B01): alle Paletten, sortiert', l_n = l_n3 AND l_n2 = 0,
              l_n || ' von ' || l_n3 || ' Paletten, beste ' || l_name || ' (Deckung ' || z(l_deckung) || ', Nutzung '
              || z(l_nutzung) || '), ' || ms_seit(l_t1) || ' ms');
        EXECUTE IMMEDIATE
          'SELECT SUM(anteil * d) / SUM(anteil) FROM (SELECT f.nr, f.anteil, MIN(100 * SQRT((POWER(f.rot - c.r, 2)'
          || ' + POWER(f.gruen - c.g, 2) + POWER(f.blau - c.b, 2)) / 195075)) AS d'
          || ' FROM TABLE(ka_aehnlich.farben(''B01'')) f CROSS JOIN color_admin.ca_palette_v c'
          || ' WHERE c.palette_id = :id GROUP BY f.nr, f.anteil)' INTO l_soll_d USING l_id;
        EXECUTE IMMEDIATE
          'SELECT AVG(d) FROM (SELECT c.color_id, c.sort_order, MIN(100 * SQRT((POWER(f.rot - c.r, 2)'
          || ' + POWER(f.gruen - c.g, 2) + POWER(f.blau - c.b, 2)) / 195075)) AS d'
          || ' FROM TABLE(ka_aehnlich.farben(''B01'')) f CROSS JOIN color_admin.ca_palette_v c'
          || ' WHERE c.palette_id = :id AND f.anteil >= 1 GROUP BY c.color_id, c.sort_order)' INTO l_soll_n USING l_id;
        melde('PALETTE', 'Deckung und Nutzung in SQL nachgerechnet',
              ja(ABS(l_deckung - l_soll_d) <= 0.0001 AND ABS(l_nutzung - l_soll_n) <= 0.0001),
              z(l_deckung) || '/' || z(l_nutzung) || ', in SQL ' || z(l_soll_d) || '/' || z(l_soll_n));
      EXCEPTION
        WHEN OTHERS THEN
          melde('PALETTE', 'paletten(B01)', FALSE, SQLERRM);
      END;
    ELSE
      melde('PALETTE', 'COLOR_ADMIN', NULL, 'nicht lesbar - Farbnamen und Paletten entfallen');
      l_text := ka_aehnlich.farbname('FF0000');
      melde('PALETTE', 'farbname ohne COLOR_ADMIN: NULL', l_text IS NULL, l_text);
      wirft('paletten ohne COLOR_ADMIN', 'ka_aehnlich.paletten(''B01'')', -20825);
    END IF;

    -- ============================================================ FEHLER
    wirft('Medium gibt es nicht', 'ka_aehnlich.zu_medium(''X99'')', -20820);
    wirft('Ton hat keine Merkmale', 'ka_aehnlich.zu_medium(''A01'')', -20821);
    wirft('Fehlerfall F05 hat keine Merkmale', 'ka_aehnlich.farben(''F05'')', -20821);
    wirft('alle Gewichte 0', 'ka_aehnlich.zu_medium(''B01'', 0, 0, 0, NULL)', -20822);
    wirft('Gewicht negativ', 'ka_aehnlich.zu_medium(''B01'', p_textur => -1)', -20822);
    wirft('Farbe ungueltig', 'ka_aehnlich.zu_farbe(''6484B'')', -20823);
    wirft('Anteil 0', 'ka_aehnlich.zu_farbe(''6484B1'', 0)', -20824);
    wirft('Anteil 101', 'ka_aehnlich.zu_farbe(''6484B1'', 101)', -20824);
    wirft('Anzahl 0', 'ka_aehnlich.zu_medium(''B01'', p_anzahl => 0)', -20824);
    wirft('fremde Datei ist kein Bild', 'ka_aehnlich.zu_bild(TO_BLOB(HEXTORAW(''0102030405060708'')))', -20702);
    wirft('Merkmale ungueltig', 'ka_aehnlich.zu_merkmalen(''XYZ|||'')', -20707);
  END IF;

  -- ================================================================ ENDE
  ROLLBACK;

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 101 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_soll IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_soll) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_soll);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    RAISE;
END;
/
