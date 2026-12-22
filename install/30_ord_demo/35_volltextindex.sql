-- ===========================================================================
-- ORD_DEMO - Stufe 7c / 35: Vorgaben und Indizes fuer Oracle Text
--
-- Laeuft als ORD_DEMO, nicht als SYS: Vorgaben (Preferences) gehoeren dem, der
-- sie anlegt, und CTX_DDL braucht die Rolle CTXAPP, die nur in anonymen
-- Bloecken gilt. Rufen laden.sql und volltext.sql auf; das Skript laesst sich
-- wiederholen, Vorhandenes bleibt.
--
--   KA_LEXER        deutscher Text (Messung stufe7c_messung.txt, Fassung 2):
--                   Umschrift (Buesum findet Buesum mit ue als Umlaut), Umlaut
--                   ohne Punkte (Busum), alles klein und gross gleich. Zahlen:
--                   Punkt und Komma in Ziffern trennen nicht - fest gesetzt,
--                   sonst hinge der Index an NLS der anlegenden Sitzung
--   KA_WORTLISTE    Wortstamm und unscharfe Suche deutsch, Teilwort-Index fuer
--                   *turm*
--   KA_STOPPLISTE   deutsche Fuellwoerter (KA_VOLLTEXT.stoppwoerter; die
--                   Vorgabe der Datenbank ist englisch)
--   KA_DATASTORE    KA_SUCHTEXT_DOK liefert das Dokument eines Mediums
--   KA_SPRACHE      Richtlinie mit AUTO_LEXER: erkennt die Sprache
--   KA_ANGABEN      Richtlinie mit KA_LEXER: Ausschnitt aus den Angaben
--
--   KA_TEXT_CTX      auf KA_TEXT.TEXT
--   KA_SUCHTEXT_CTX  auf KA_SUCHTEXT.SUCHE, Pfade (INPATH) mit den Praefixen
--                    des Dokuments: /ka/titel, //dc:subject, //photoshop:City
--
-- Beide mit SYNC (ON COMMIT). Ein Index, der beim Anlegen scheitert, wird
-- sofort entfernt: Er sperrte sonst jede Aenderung der Tabelle (ORA-29861).
-- ===========================================================================

PROMPT
PROMPT === 35 ORD_DEMO: Vorgaben und Indizes fuer Oracle Text ===
DECLARE
  FUNCTION vorgabe_da(p_name VARCHAR2) RETURN BOOLEAN IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM ctx_user_preferences WHERE pre_name = p_name;
    RETURN l_n > 0;
  END vorgabe_da;

  -- Indizes und Richtlinien stehen beide in CTX_USER_INDEXES
  FUNCTION index_da(p_name VARCHAR2) RETURN BOOLEAN IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM ctx_user_indexes WHERE idx_name = p_name;
    RETURN l_n > 0;
  END index_da;

  PROCEDURE indizieren(p_name VARCHAR2, p_ddl VARCHAR2) IS
    l_t0 TIMESTAMP := SYSTIMESTAMP;
    l_d  INTERVAL DAY(3) TO SECOND(3);
    l_f  VARCHAR2(2000);
    l_n  PLS_INTEGER;
  BEGIN
    -- ein Rest, der nicht benutzbar ist, sperrt die Tabelle: weg damit
    FOR i IN (SELECT index_name
                FROM user_indexes
               WHERE index_name = p_name
                 AND (status <> 'VALID' OR NVL(domidx_status, 'VALID') <> 'VALID'
                      OR NVL(domidx_opstatus, 'VALID') <> 'VALID')) LOOP
      EXECUTE IMMEDIATE 'DROP INDEX ' || i.index_name || ' FORCE';
      DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' war nicht benutzbar - entfernt');
    END LOOP;
    SELECT COUNT(*) INTO l_n FROM user_indexes WHERE index_name = p_name;
    IF l_n > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' schon da');
      RETURN;
    END IF;
    BEGIN
      EXECUTE IMMEDIATE p_ddl;
    EXCEPTION
      WHEN OTHERS THEN
        l_f := SUBSTR(DBMS_UTILITY.FORMAT_ERROR_STACK, 1, 2000);
        BEGIN
          EXECUTE IMMEDIATE 'DROP INDEX ' || p_name || ' FORCE';
        EXCEPTION
          WHEN OTHERS THEN
            NULL;   -- so weit kam er nicht
        END;
        RAISE_APPLICATION_ERROR(-20190, p_name || ' nicht angelegt: ' || l_f);
    END;
    l_d := SYSTIMESTAMP - l_t0;
    SELECT COUNT(*) INTO l_n FROM ctx_user_index_errors WHERE err_index_name = p_name;
    DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' angelegt (' || ROUND(EXTRACT(MINUTE FROM l_d) * 60000
                         + EXTRACT(SECOND FROM l_d) * 1000) || ' ms, ' || l_n || ' Zeilen mit Fehler)');
  END indizieren;
BEGIN
  IF USER <> 'ORD_DEMO' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als ORD_DEMO ausfuehren (angemeldet: ' || USER || ').');
  END IF;

  IF NOT vorgabe_da('KA_LEXER') THEN
    ctx_ddl.create_preference('KA_LEXER', 'BASIC_LEXER');
    ctx_ddl.set_attribute('KA_LEXER', 'mixed_case', 'NO');
    ctx_ddl.set_attribute('KA_LEXER', 'alternate_spelling', 'GERMAN');
    ctx_ddl.set_attribute('KA_LEXER', 'base_letter', 'YES');
    ctx_ddl.set_attribute('KA_LEXER', 'numgroup', '.');
    ctx_ddl.set_attribute('KA_LEXER', 'numjoin', ',');
    DBMS_OUTPUT.PUT_LINE('  KA_LEXER angelegt');
  END IF;
  IF NOT vorgabe_da('KA_WORTLISTE') THEN
    ctx_ddl.create_preference('KA_WORTLISTE', 'BASIC_WORDLIST');
    ctx_ddl.set_attribute('KA_WORTLISTE', 'stemmer', 'GERMAN');
    ctx_ddl.set_attribute('KA_WORTLISTE', 'fuzzy_match', 'GERMAN');
    ctx_ddl.set_attribute('KA_WORTLISTE', 'fuzzy_score', '60');
    ctx_ddl.set_attribute('KA_WORTLISTE', 'fuzzy_numresults', '100');
    ctx_ddl.set_attribute('KA_WORTLISTE', 'substring_index', 'TRUE');
    DBMS_OUTPUT.PUT_LINE('  KA_WORTLISTE angelegt');
  END IF;
  DECLARE
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM ctx_user_stoplists WHERE spl_name = 'KA_STOPPLISTE';
    IF l_n = 0 THEN
      ctx_ddl.create_stoplist('KA_STOPPLISTE', 'BASIC_STOPLIST');
      FOR w IN (SELECT DISTINCT REGEXP_SUBSTR(l.liste, '[^ ]+', 1, LEVEL) AS wort
                  FROM (SELECT ka_volltext.stoppwoerter AS liste FROM dual) l
               CONNECT BY REGEXP_SUBSTR(l.liste, '[^ ]+', 1, LEVEL) IS NOT NULL) LOOP
        ctx_ddl.add_stopword('KA_STOPPLISTE', w.wort);
        l_n := l_n + 1;
      END LOOP;
      DBMS_OUTPUT.PUT_LINE('  KA_STOPPLISTE angelegt (' || l_n || ' Woerter)');
    END IF;
  END;
  IF NOT vorgabe_da('KA_DATASTORE') THEN
    ctx_ddl.create_preference('KA_DATASTORE', 'USER_DATASTORE');
    ctx_ddl.set_attribute('KA_DATASTORE', 'procedure', 'ka_suchtext_dok');
    ctx_ddl.set_attribute('KA_DATASTORE', 'output_type', 'CLOB');
    DBMS_OUTPUT.PUT_LINE('  KA_DATASTORE angelegt');
  END IF;
  IF NOT vorgabe_da('KA_AUTO_LEXER') THEN
    ctx_ddl.create_preference('KA_AUTO_LEXER', 'AUTO_LEXER');
  END IF;
  IF NOT index_da('KA_SPRACHE') THEN
    ctx_ddl.create_policy('KA_SPRACHE', lexer => 'KA_AUTO_LEXER');
    DBMS_OUTPUT.PUT_LINE('  Richtlinie KA_SPRACHE angelegt');
  END IF;
  IF NOT index_da('KA_ANGABEN') THEN
    ctx_ddl.create_policy('KA_ANGABEN', lexer => 'KA_LEXER', stoplist => 'KA_STOPPLISTE', wordlist => 'KA_WORTLISTE');
    DBMS_OUTPUT.PUT_LINE('  Richtlinie KA_ANGABEN angelegt');
  END IF;

  indizieren('KA_TEXT_CTX',
             'CREATE INDEX ka_text_ctx ON ka_text (text) INDEXTYPE IS CTXSYS.CONTEXT PARAMETERS '
             || '(''LEXER ka_lexer WORDLIST ka_wortliste STOPLIST ka_stoppliste SYNC (ON COMMIT)'')');

  -- Medien ohne Suchzeile (nur wenn ein gestoerter Index sie verhindert hat)
  INSERT INTO ka_suchtext (medium_id)
    SELECT m.medium_id FROM ka_medium m
     WHERE NOT EXISTS (SELECT 1 FROM ka_suchtext s WHERE s.medium_id = m.medium_id);
  IF SQL%ROWCOUNT > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  KA_SUCHTEXT: ' || SQL%ROWCOUNT || ' Medien nachgetragen');
  END IF;
  COMMIT;
  indizieren('KA_SUCHTEXT_CTX',
             'CREATE INDEX ka_suchtext_ctx ON ka_suchtext (suche) INDEXTYPE IS CTXSYS.CONTEXT PARAMETERS '
             || '(''DATASTORE ka_datastore SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER ka_lexer '
             || 'WORDLIST ka_wortliste STOPLIST ka_stoppliste SYNC (ON COMMIT)'')');
END;
/
