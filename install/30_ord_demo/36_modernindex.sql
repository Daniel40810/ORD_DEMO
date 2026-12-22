-- ===========================================================================
-- ORD_DEMO - Stufe 8b / 36: Indizes auf KA_MODERN
--
-- Laeuft als ORD_DEMO, nicht als SYS (wie 35: die Vorgaben fuer Oracle Text
-- gehoeren ORD_DEMO). Rufen laden.sql und vergleich.sql auf, nach
-- 35_volltextindex.sql; das Skript laesst sich wiederholen, Vorhandenes bleibt.
--
--   KA_MODERN_BREITE_IX  Wert: technik.breite
--   KA_MODERN_WORT_IX    Multivalue: jedes Schlagwort eine Zeile. Mit JSON_TABLE
--                        geschrieben, denn nur diese Form benutzt der Optimizer
--                        (Inventar Stufe 8, D1)
--   KA_MODERN_SUCH_IX    JSON-Suchindex ueber das ganze Dokument mit Lexer,
--                        Wortliste und Stoppliste aus 7c - sonst faende
--                        Kuestenarchiv nicht auch die Form mit Umlaut
--
-- Alle drei ziehen beim COMMIT nach. Ein Suchindex, der beim Anlegen scheitert
-- oder gestoert ist, wird entfernt: Er sperrte sonst jede Aenderung an KA_MODERN
-- (ORA-29861).
-- ===========================================================================

PROMPT
PROMPT === 36 ORD_DEMO: Indizes auf KA_MODERN ===
DECLARE
  PROCEDURE indizieren(p_name VARCHAR2, p_ddl VARCHAR2) IS
    l_t0 TIMESTAMP := SYSTIMESTAMP;
    l_d  INTERVAL DAY(3) TO SECOND(3);
    l_f  VARCHAR2(2000);
    l_n  PLS_INTEGER;
  BEGIN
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
    DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' angelegt (' || ROUND(EXTRACT(MINUTE FROM l_d) * 60000
                         + EXTRACT(SECOND FROM l_d) * 1000) || ' ms)');
  END indizieren;
BEGIN
  IF USER <> 'ORD_DEMO' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als ORD_DEMO ausfuehren (angemeldet: ' || USER || ').');
  END IF;
  indizieren('KA_MODERN_BREITE_IX',
             q'~CREATE INDEX ka_modern_breite_ix ON ka_modern
                (JSON_VALUE(dok, '$.technik.breite' RETURNING NUMBER ERROR ON ERROR NULL ON EMPTY))~');
  indizieren('KA_MODERN_WORT_IX',
             q'~CREATE MULTIVALUE INDEX ka_modern_wort_ix ON ka_modern
                (JSON_TABLE(dok, '$.schlagworte[*]' ERROR ON ERROR NULL ON EMPTY NULL ON MISMATCH
                 COLUMNS (wort VARCHAR2(1000) PATH '$', nr FOR ORDINALITY)))~');
  indizieren('KA_MODERN_SUCH_IX',
             q'~CREATE SEARCH INDEX ka_modern_such_ix ON ka_modern (dok) FOR JSON
                PARAMETERS ('LEXER ka_lexer WORDLIST ka_wortliste STOPLIST ka_stoppliste SYNC (ON COMMIT)')~');
END;
/
