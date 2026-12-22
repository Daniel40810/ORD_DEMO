-- ===========================================================================
-- ORD_DEMO - Stufe 7c / Messung fuer Teil 2 (Volltext im Archiv)
--
-- Teil 2 legt fest, wie das Archiv die Sprache eines Dokuments bestimmt und wie
-- seine beiden Text-Indizes gebaut sind. Dieses Skript misst vorher, was Oracle
-- Text an den echten Texten tut (aus ORDX_FORMAT.textauszug, ORDX 0.7.1):
--
--   T  Texte       alle Dokumente des Manifests herausziehen (Zeit je Dokument)
--   S  Sprache     CTX_DOC.POLICY_LANGUAGES an drei Fassungen des Textes (ganz;
--                  nur Worte ohne Zahlen; jedes Wort nur einmal), dazu der Anteil
--                  an Funktionswoertern und Kontrolltexte in sechs Sprachen
--   I  Index       deutscher Lexer in drei Fassungen: findet jeder Suchbegriff
--                  sein Dokument, was tun Stamm, unscharf, Platzhalter, Umschrift
--   F  Suchsprache Eingaben, die eine Anfrage brechen koennten
--   A  Ausschnitt  CTX_DOC.SNIPPET aus gespeichertem Code und aus SQL
--   M  Metadaten   ein Index ueber Titel, Schlagworte und KA_METADATEN aller
--                  Medien (USER_DATASTORE, PATH_SECTION_GROUP)
--
-- Legt nur Testobjekte M7C_... und das Hilfspaket MESSUNG7C an und entfernt sie
-- am Ende wieder. Das Archiv liest es nur. Eine Zeile mit WIRFT ist hier ein
-- Messwert, kein Abbruch.
--
-- Aufruf als ORD_DEMO, aus dem Repo-Verzeichnis, nach @install/stufe8a_aktualisieren.sql:
--   sqlplus ord_demo@pdborcl
--   @install/00_pruefung/47_messung_stufe7c.sql
-- Protokoll: doc/pruefung/stufe7c_messung.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK OFF
SET TIMING OFF
SET LINESIZE 2500
SET PAGESIZE 1000
SET LONG 4000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe7c_messung.txt

PROMPT
PROMPT Messung fuer Stufe 7c Teil 2
PROMPT ============================
COLUMN container FORMAT A12
COLUMN benutzer  FORMAT A12
COLUMN jetzt     FORMAT A20
COLUMN ordx      FORMAT A20
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS jetzt,
       ordx.ordx_info.version || ' / ' || ordx.ordx_info.teilstufe AS ordx
  FROM dual;

-- Ohne ORDX 0.7.1 gibt es keine Texte und nichts zu messen: hier aufhoeren
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
DECLARE
  l_n PLS_INTEGER;
BEGIN
  SELECT COUNT(*) INTO l_n
    FROM all_procedures
   WHERE owner = 'ORDX' AND object_name = 'ORDX_FORMAT' AND procedure_name = 'TEXTAUSZUG';
  IF l_n = 0 THEN
    RAISE_APPLICATION_ERROR(-20190, 'ORDX ' || ordx.ordx_info.version || ' kennt textauszug nicht. '
                            || 'Erst als SYS: @install/stufe8a_aktualisieren.sql');
  END IF;
END;
/
WHENEVER SQLERROR CONTINUE

-- ---------------------------------------------------------------------------
-- Reste eines frueheren Laufs entfernen (beim ersten Lauf: nichts)
-- ---------------------------------------------------------------------------
ROLLBACK;
DECLARE
  PROCEDURE weg(p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Aufraeumen: ' || p_sql || ': ' || SQLERRM);
  END weg;
BEGIN
  FOR o IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'M7C%' AND ityp_name IS NOT NULL) LOOP
    weg('DROP INDEX ' || o.index_name || ' FORCE');
  END LOOP;
  FOR o IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'M7C%') LOOP
    weg('DROP TABLE ' || o.table_name || ' PURGE');
  END LOOP;
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_name LIKE 'M7C%' AND object_type IN ('PROCEDURE', 'FUNCTION')) LOOP
    weg('DROP ' || o.object_type || ' ' || o.object_name);
  END LOOP;
  FOR p IN (SELECT idx_name FROM ctx_user_indexes WHERE idx_name LIKE 'M7C%') LOOP
    weg('BEGIN ctx_ddl.drop_policy(''' || p.idx_name || '''); END;');
  END LOOP;
  FOR p IN (SELECT spl_name FROM ctx_user_stoplists WHERE spl_name LIKE 'M7C%') LOOP
    weg('BEGIN ctx_ddl.drop_stoplist(''' || p.spl_name || '''); END;');
  END LOOP;
  FOR p IN (SELECT pre_name FROM ctx_user_preferences WHERE pre_name LIKE 'M7C%') LOOP
    weg('BEGIN ctx_ddl.drop_preference(''' || p.pre_name || '''); END;');
  END LOOP;
END;
/

CREATE OR REPLACE PACKAGE messung7c AUTHID CURRENT_USER AS
  -- ein Stueck PL/SQL; es setzt "info" und darf werfen
  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2);
  -- eine Anweisung (DDL oder DML)
  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2);
  PROCEDURE notiz(p_bereich VARCHAR2, p_test VARCHAR2, p_info VARCHAR2);
  -- Anfrage an M7C_DOK: alle Treffer als kennung:score
  PROCEDURE frage(p_bereich VARCHAR2, p_anfrage VARCHAR2);
  -- Anfrage an M7C_MEDIUM: Zahl der Treffer und die ersten zwoelf
  PROCEDURE frage_medium(p_anfrage VARCHAR2);
  -- alle Sprachen: die ersten vier mit Wert, Abstand und der Rang von Deutsch
  FUNCTION sprachen(p_text CLOB) RETURN VARCHAR2;
  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER;
  PROCEDURE kopf(p_teil VARCHAR2);
  PROCEDURE summe(p_teil VARCHAR2);
END messung7c;
/
CREATE OR REPLACE PACKAGE BODY messung7c AS
  g_ok    PLS_INTEGER := 0;
  g_wirft PLS_INTEGER := 0;

  PROCEDURE zeile(p_bereich VARCHAR2, p_test VARCHAR2, p_status VARCHAR2, p_info VARCHAR2) IS
  BEGIN
    IF p_status = 'OK' THEN
      g_ok := g_ok + 1;
    ELSIF p_status = 'WIRFT' THEN
      g_wirft := g_wirft + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, GREATEST(58, LENGTH(p_test) + 1)) || RPAD(p_status, 7) ||
                         SUBSTR(REGEXP_REPLACE(NVL(p_info, '-'), '\s+', ' '), 1, 1800));
  END zeile;

  FUNCTION stapel RETURN VARCHAR2 IS
  BEGIN
    RETURN 'SQLCODE ' || SQLCODE || ' ' || DBMS_UTILITY.FORMAT_ERROR_STACK;
  END stapel;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2) IS
    l_info VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DECLARE info VARCHAR2(32767) := ''ok''; ' || p_decl ||
                      ' BEGIN ' || p_code || ' :1 := SUBSTR(info, 1, 4000); END;'
      USING OUT l_info;
    zeile(p_bereich, p_test, 'OK', l_info);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END probe;

  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2) IS
    l_t0 TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    zeile(p_bereich, p_test, 'OK', ms_seit(l_t0) || ' ms');
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END ddl;

  PROCEDURE notiz(p_bereich VARCHAR2, p_test VARCHAR2, p_info VARCHAR2) IS
  BEGIN
    zeile(p_bereich, p_test, 'INFO', p_info);
  END notiz;

  PROCEDURE frage(p_bereich VARCHAR2, p_anfrage VARCHAR2) IS
    l_info VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE
      'SELECT LISTAGG(k || '':'' || s, '' '') WITHIN GROUP (ORDER BY s DESC, k) ' ||
      '  FROM (SELECT /*+ NO_MERGE */ kennung k, SCORE(1) s FROM m7c_dok WHERE CONTAINS(text, :q, 1) > 0)'
      INTO l_info USING p_anfrage;
    zeile(p_bereich, NVL(p_anfrage, '(NULL)'), 'OK', NVL(l_info, 'kein Treffer'));
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, NVL(p_anfrage, '(NULL)'), 'WIRFT', stapel);
  END frage;

  PROCEDURE frage_medium(p_anfrage VARCHAR2) IS
    l_n    PLS_INTEGER;
    l_info VARCHAR2(4000);
    l_t0   TIMESTAMP := SYSTIMESTAMP;
  BEGIN
    EXECUTE IMMEDIATE
      'SELECT COUNT(*), LISTAGG(CASE WHEN r <= 12 THEN k || '':'' || s END, '' '') WITHIN GROUP (ORDER BY r) ' ||
      '  FROM (SELECT k, s, ROW_NUMBER() OVER (ORDER BY s DESC, k) r ' ||
      '          FROM (SELECT /*+ NO_MERGE */ kennung k, SCORE(1) s FROM m7c_medium WHERE CONTAINS(suche, :q, 1) > 0))'
      INTO l_n, l_info USING p_anfrage;
    zeile('MEDIUM', p_anfrage, 'OK', l_n || ' Treffer (' || ms_seit(l_t0) || ' ms) ' || l_info);
  EXCEPTION
    WHEN OTHERS THEN
      zeile('MEDIUM', p_anfrage, 'WIRFT', stapel);
  END frage_medium;

  FUNCTION sprachen(p_text CLOB) RETURN VARCHAR2 IS
    r      ctx_doc.language_tab;
    l_info VARCHAR2(1000);
  BEGIN
    IF p_text IS NULL OR DBMS_LOB.GETLENGTH(p_text) = 0 THEN
      RETURN 'kein Text';
    END IF;
    ctx_doc.policy_languages('M7C_SPRACHE', p_text, r);
    FOR i IN 1 .. LEAST(r.COUNT, 4) LOOP
      l_info := l_info || r(i).language || '=' || r(i).score || ' ';
    END LOOP;
    IF r.COUNT >= 2 THEN
      l_info := l_info || '(Abstand ' || (r(1).score - r(2).score) || ')';
    END IF;
    FOR i IN 1 .. r.COUNT LOOP
      IF r(i).language = 'german' THEN
        l_info := l_info || ' german Rang ' || i || ' mit ' || r(i).score;
      END IF;
    END LOOP;
    RETURN NVL(l_info, 'keine Sprache');
  EXCEPTION
    WHEN OTHERS THEN
      RETURN SUBSTR(stapel, 1, 400);
  END sprachen;

  PROCEDURE kopf(p_teil VARCHAR2) IS
  BEGIN
    g_ok    := 0;
    g_wirft := 0;
    DBMS_OUTPUT.PUT_LINE(' ');
    DBMS_OUTPUT.PUT_LINE('=== ' || p_teil || ' ===');
    DBMS_OUTPUT.PUT_LINE(RPAD('BEREICH', 10) || RPAD('PROBE', 58) || RPAD('STATUS', 7) || 'MELDUNG');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 170, '-'));
  END kopf;

  PROCEDURE summe(p_teil VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 170, '-'));
    DBMS_OUTPUT.PUT_LINE(p_teil || ': ' || (g_ok + g_wirft) || ' Proben   OK: ' || g_ok || '   WIRFT: ' || g_wirft);
  END summe;
END messung7c;
/
SHOW ERRORS

CREATE TABLE m7c_dok (
  id        NUMBER PRIMARY KEY,
  kennung   VARCHAR2(20),
  datei     VARCHAR2(400),
  format    VARCHAR2(20),
  angabe    VARCHAR2(40),
  begriffe  VARCHAR2(2000),
  text      CLOB,
  worte     CLOB,
  einmal    CLOB
);

-- ---------------------------------------------------------------------------
-- T  Texte
-- ---------------------------------------------------------------------------
DECLARE
  l_manifest CLOB;
  l_datei    BFILE := BFILENAME('ORD_DEMO_MEDIEN', 'manifest.json');
  l_ziel     INTEGER := 1;
  l_quell    INTEGER := 1;
  l_ctx      INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
  l_warn     INTEGER;
  l_json     VARCHAR2(32767);
  l_text     CLOB;
  l_worte    VARCHAR2(32767);
  l_einmal   VARCHAR2(32767);
  l_wort     VARCHAR2(400);
  l_a        PLS_INTEGER;
  l_b        PLS_INTEGER;
  l_n        PLS_INTEGER := 0;
  l_t0       TIMESTAMP;
  l_ms       NUMBER;
  TYPE t_menge IS TABLE OF BOOLEAN INDEX BY VARCHAR2(400);
  l_da       t_menge;
BEGIN
  messung7c.kopf('T Texte: ORDX_FORMAT.textauszug an allen Dokumenten');
  DBMS_LOB.CREATETEMPORARY(l_manifest, TRUE);
  DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
  DBMS_LOB.LOADCLOBFROMFILE(l_manifest, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                            NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
  DBMS_LOB.FILECLOSE(l_datei);
  FOR m IN (SELECT j.id, j.datei, j.begriffe
              FROM JSON_TABLE(l_manifest, '$.medien[*]'
                     COLUMNS (id       VARCHAR2(10)   PATH '$.id',
                              datei    VARCHAR2(400)  PATH '$.datei',
                              begriffe VARCHAR2(2000) FORMAT JSON PATH '$.soll.suchbegriffe')) j
             WHERE j.begriffe IS NOT NULL
             ORDER BY j.id) LOOP
    l_n := l_n + 1;
    l_t0 := SYSTIMESTAMP;
    l_json := ordx.ordx_format.textauszug(BFILENAME('ORD_DEMO_MEDIEN', m.datei), NULL, l_text);
    l_ms := messung7c.ms_seit(l_t0);
    IF l_text IS NULL THEN
      messung7c.notiz('TEXT', m.id, SUBSTR(l_json, 1, 600));
    ELSE
      -- nur Worte: alles, was eine Ziffer enthaelt, faellt weg, dann alles ausser Buchstaben
      l_worte := DBMS_LOB.SUBSTR(l_text, 32000, 1);
      l_worte := REGEXP_REPLACE(l_worte, '[[:alnum:]]*[[:digit:]][[:alnum:]]*', ' ');
      l_worte := TRIM(REGEXP_REPLACE(l_worte, '[^[:alpha:]]+', ' '));
      -- jedes Wort ab drei Buchstaben nur einmal, klein
      l_einmal := NULL;
      l_da.DELETE;
      l_a := 1;
      WHILE l_a <= NVL(LENGTH(l_worte), 0) LOOP
        l_b := INSTR(l_worte || ' ', ' ', l_a);
        l_wort := LOWER(SUBSTR(l_worte, l_a, LEAST(l_b - l_a, 80)));
        IF LENGTH(l_wort) >= 3 AND NOT l_da.EXISTS(l_wort) THEN
          l_da(l_wort) := TRUE;
          l_einmal := l_einmal || CASE WHEN l_einmal IS NOT NULL THEN ' ' END || l_wort;
        END IF;
        l_a := l_b + 1;
      END LOOP;
      INSERT INTO m7c_dok (id, kennung, datei, format, angabe, begriffe, text, worte, einmal)
      VALUES (l_n, m.id, m.datei, ordx.ordx_format.wert(l_json, 'format'), ordx.ordx_format.wert(l_json, 'sprache'),
              m.begriffe, l_text, l_worte, l_einmal);
      messung7c.notiz('TEXT', m.id || ' ' || ordx.ordx_format.wert(l_json, 'format'),
                      l_ms || ' ms, ' || ordx.ordx_format.wert(l_json, 'text_zeichen') || ' Zeichen, '
                      || ordx.ordx_format.wert(l_json, 'text_woerter') || ' Woerter, ohne Zahlen '
                      || NVL(LENGTH(l_worte), 0) || ' Zeichen, verschiedene Worte ' || l_da.COUNT
                      || ', Angabe in der Datei ' || NVL(ordx.ordx_format.wert(l_json, 'sprache'), 'keine'));
      DBMS_LOB.FREETEMPORARY(l_text);
    END IF;
  END LOOP;
  COMMIT;
END;
/

-- ---------------------------------------------------------------------------
-- S  Sprache
-- ---------------------------------------------------------------------------
BEGIN
  messung7c.kopf('S Sprache: AUTO_LEXER an drei Fassungen (alle Dokumente sind deutsch)');
  messung7c.probe('SPRACHE', 'Richtlinie M7C_SPRACHE (AUTO_LEXER)', NULL,
                  q'~ctx_ddl.create_preference('m7c_auto', 'AUTO_LEXER');
                     ctx_ddl.create_policy('m7c_sprache', lexer => 'm7c_auto');~');
  FOR d IN (SELECT kennung, text, worte, einmal FROM m7c_dok ORDER BY id) LOOP
    messung7c.notiz('SPRACHE', d.kennung || ' ganzer Text', messung7c.sprachen(d.text));
    messung7c.notiz('SPRACHE', d.kennung || ' ohne Zahlen und Satzzeichen', messung7c.sprachen(d.worte));
    messung7c.notiz('SPRACHE', d.kennung || ' jedes Wort einmal', messung7c.sprachen(d.einmal));
  END LOOP;
END;
/

DECLARE
  -- der gleiche kleine Text in sechs Sprachen, je ganz und nur der erste Satz
  PROCEDURE kontrolle(p_sprache VARCHAR2, p_eins VARCHAR2, p_zwei VARCHAR2) IS
  BEGIN
    messung7c.notiz('KONTROLLE', p_sprache || ': ein Satz', messung7c.sprachen(TO_CLOB(p_eins)));
    messung7c.notiz('KONTROLLE', p_sprache || ': zwei Saetze', messung7c.sprachen(TO_CLOB(p_eins || ' ' || p_zwei)));
  END kontrolle;
BEGIN
  messung7c.kopf('S Sprache: Kontrolltexte');
  kontrolle('deutsch', UNISTR('Am Morgen lag der Nebel noch \00FCber dem Hafen.'),
            UNISTR('Die Fischer flickten ihre Netze und warteten auf die Flut, w\00E4hrend die Kinder die M\00F6wen auf der alten Mole z\00E4hlten.'));
  kontrolle('englisch', 'In the morning the fog was still lying over the harbour.',
            'The fishermen mended their nets and waited for the tide, while the children counted the gulls on the old pier.');
  kontrolle('daenisch', UNISTR('Om morgenen l\00E5 t\00E5gen stadig over havnen.'),
            UNISTR('Fiskerne reparerede deres garn og ventede p\00E5 tidevandet, mens b\00F8rnene talte m\00E5gerne p\00E5 den gamle mole.'));
  kontrolle('niederlaendisch', 'In de ochtend hing de mist nog boven de haven.',
            'De vissers herstelden hun netten en wachtten op het tij, terwijl de kinderen de meeuwen op de oude pier telden.');
  kontrolle('franzoesisch', 'Le matin, la brume recouvrait encore le port.',
            UNISTR('Les p\00EAcheurs r\00E9paraient leurs filets et attendaient la mar\00E9e, pendant que les enfants comptaient les mouettes sur la vieille jet\00E9e.'));
  kontrolle('polnisch', UNISTR('Rano mg\0142a wci\0105\017C wisia\0142a nad portem.'),
            UNISTR('Rybacy naprawiali sieci i czekali na przyp\0142yw, a dzieci liczy\0142y mewy na starym molo.'));
END;
/

DECLARE
  -- zweite Meinung ohne Oracle Text: Anteil haeufiger Funktionswoerter
  TYPE t_liste IS TABLE OF VARCHAR2(1000) INDEX BY VARCHAR2(2);
  l_liste t_liste;
  l_anz   PLS_INTEGER;
  l_n     PLS_INTEGER;
  l_s     VARCHAR2(2);
  l_info  VARCHAR2(1000);
  l_text  VARCHAR2(32767);
  l_wort  VARCHAR2(400);
  l_a     PLS_INTEGER;
  l_b     PLS_INTEGER;
BEGIN
  messung7c.kopf('S Sprache: Funktionswoerter je hundert Worte');
  l_liste('de') := UNISTR(' der die das und ist ein eine einen dem den des im in mit auf von zu f\00FCr nicht bei als auch am vom zum zur wird sind oder aus nach vor \00FCber unter bis ');
  l_liste('en') := ' the and of to in is a an for on with at by from was were are this that it as or not ';
  l_liste('da') := UNISTR(' og i er en et den det de til af med fra for som ikke ved har var om p\00E5 ');
  l_liste('nl') := ' de het een en van in is op te met voor aan zijn niet bij als ook of dat die er ';
  FOR d IN (SELECT kennung, worte FROM m7c_dok ORDER BY id) LOOP
    l_info := NULL;
    l_text := LOWER(DBMS_LOB.SUBSTR(d.worte, 32000, 1));
    l_s := l_liste.FIRST;
    WHILE l_s IS NOT NULL LOOP
      l_anz := 0;
      l_n := 0;
      l_a := 1;
      WHILE l_a <= NVL(LENGTH(l_text), 0) LOOP
        l_b := INSTR(l_text || ' ', ' ', l_a);
        l_wort := SUBSTR(l_text, l_a, LEAST(l_b - l_a, 80));
        l_n := l_n + 1;
        IF INSTR(l_liste(l_s), ' ' || l_wort || ' ') > 0 THEN
          l_anz := l_anz + 1;
        END IF;
        l_a := l_b + 1;
      END LOOP;
      l_info := l_info || l_s || '=' || ROUND(100 * l_anz / GREATEST(l_n, 1), 1) || ' ';
      l_s := l_liste.NEXT(l_s);
    END LOOP;
    messung7c.notiz('WOERTER', d.kennung, l_info || '(' || l_n || ' Worte)');
  END LOOP;
END;
/

-- ---------------------------------------------------------------------------
-- I  Index auf den Dokumenttexten
-- ---------------------------------------------------------------------------
BEGIN
  messung7c.kopf('I Index: Vorgaben der Datenbank, Wortliste, Stoppliste');
  messung7c.probe('VORGABE', 'CTXSYS.DEFAULT_STOPLIST', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), LISTAGG(CASE WHEN ROWNUM <= 25 THEN spw_word END, ' ') WITHIN GROUP (ORDER BY spw_word)
                       INTO n, t FROM ctx_stopwords WHERE spw_owner = 'CTXSYS' AND spw_stoplist = 'DEFAULT_STOPLIST';
                     info := n || ' Woerter: ' || t;~');
  messung7c.probe('VORGABE', 'CTXSYS.DEFAULT_LEXER und DEFAULT_WORDLIST', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(prv_preference || '.' || prv_attribute || '=' || prv_value, ' ') WITHIN GROUP (ORDER BY prv_preference, prv_attribute)
                       INTO t FROM ctx_preference_values
                      WHERE prv_owner = 'CTXSYS' AND prv_preference IN ('DEFAULT_LEXER', 'DEFAULT_WORDLIST');
                     info := NVL(t, 'keine Attribute');~');
  messung7c.probe('VORGABE', 'Parameter von CTX_DOC.SNIPPET', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(argument_name || ' ' || data_type, ', ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY subprogram_id, overload, sequence)
                       INTO t FROM all_arguments
                      WHERE owner = 'CTXSYS' AND package_name = 'CTX_DOC' AND object_name = 'SNIPPET' AND argument_name IS NOT NULL;
                     info := NVL(t, 'nicht sichtbar');~');
  messung7c.probe('INDEX', 'Wortliste M7C_WL: Stamm und unscharf GERMAN, SUBSTRING_INDEX', NULL,
                  q'~ctx_ddl.create_preference('m7c_wl', 'BASIC_WORDLIST');
                     ctx_ddl.set_attribute('m7c_wl', 'stemmer', 'GERMAN');
                     ctx_ddl.set_attribute('m7c_wl', 'fuzzy_match', 'GERMAN');
                     ctx_ddl.set_attribute('m7c_wl', 'fuzzy_score', '60');
                     ctx_ddl.set_attribute('m7c_wl', 'fuzzy_numresults', '100');
                     ctx_ddl.set_attribute('m7c_wl', 'substring_index', 'TRUE');~');
  messung7c.probe('INDEX', 'Stoppliste M7C_STOPP: deutsche Funktionswoerter', NULL,
                  q'~ctx_ddl.create_stoplist('m7c_stopp', 'BASIC_STOPLIST');
                     FOR w IN (SELECT DISTINCT REGEXP_SUBSTR(l, '[^ ]+', 1, LEVEL) wort
                                 FROM (SELECT 'der die das und ist ein eine einen dem den des im in mit auf von zu nicht bei als auch am vom zum zur wird sind oder aus nach vor unter bis' l FROM dual)
                              CONNECT BY REGEXP_SUBSTR(l, '[^ ]+', 1, LEVEL) IS NOT NULL) LOOP
                       ctx_ddl.add_stopword('m7c_stopp', w.wort);
                     END LOOP;~');
  messung7c.probe('INDEX', 'Lexer M7C_LEX1: Umschrift GERMAN', NULL,
                  q'~ctx_ddl.create_preference('m7c_lex1', 'BASIC_LEXER');
                     ctx_ddl.set_attribute('m7c_lex1', 'mixed_case', 'NO');
                     ctx_ddl.set_attribute('m7c_lex1', 'alternate_spelling', 'GERMAN');~');
  messung7c.probe('INDEX', 'Lexer M7C_LEX2: Umschrift GERMAN, BASE_LETTER', NULL,
                  q'~ctx_ddl.create_preference('m7c_lex2', 'BASIC_LEXER');
                     ctx_ddl.set_attribute('m7c_lex2', 'mixed_case', 'NO');
                     ctx_ddl.set_attribute('m7c_lex2', 'alternate_spelling', 'GERMAN');
                     ctx_ddl.set_attribute('m7c_lex2', 'base_letter', 'YES');~');
  messung7c.probe('INDEX', 'Lexer M7C_LEX3: wie 2, OVERRIDE_BASE_LETTER', NULL,
                  q'~ctx_ddl.create_preference('m7c_lex3', 'BASIC_LEXER');
                     ctx_ddl.set_attribute('m7c_lex3', 'mixed_case', 'NO');
                     ctx_ddl.set_attribute('m7c_lex3', 'alternate_spelling', 'GERMAN');
                     ctx_ddl.set_attribute('m7c_lex3', 'base_letter', 'YES');
                     ctx_ddl.set_attribute('m7c_lex3', 'override_base_letter', 'TRUE');~');
  messung7c.summe('I Vorgaben');
END;
/

DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(400);
  l_fragen t_liste := t_liste(
    -- Umlaut, Umschrift, ohne Punkte
    UNISTR('{Leuchtt\00FCrme}'), '{Leuchttuerme}', '{Leuchtturme}',
    UNISTR('{B\00FCsum}'), '{Buesum}', '{Busum}',
    UNISTR('{Sturmb\00F6en}'), '{Sturmboeen}', '{Sturmboen}',
    -- Stamm
    '${Leuchtturm}', '${Seehund}', '${Salzwiese}', '${Kutter}',
    -- unscharf
    'fuzzy({Kuter},60,20,weight)', 'fuzzy({Seeschwalbe},60,20,weight)', 'fuzzy({Westerhefer},60,20,weight)',
    'fuzzy({Strandkorp},60,20,weight)',
    -- Teile von Woertern
    '%turm%', '%tuerm%', '%hund%', 'Strand%', '%protokoll',
    -- Teile zusammengesetzter Woerter ohne Platzhalter
    '{Turm}', '{Protokoll}', '{Wanderung}',
    -- mehrere Worte, Stoppwort, Zahlen
    '{Kutter} AND {Krabben}', 'NEAR(({Kutter},{Krabben}),10)', '{Kutter Seeschwalbe}', '{in den Salzwiesen}',
    '{Westerhever Leuchtturm}', '{54}', '{1.4}');
  l_gefunden PLS_INTEGER;
  l_begriffe PLS_INTEGER;
  l_weitere  PLS_INTEGER;
  l_n        PLS_INTEGER;
  l_fehlt    VARCHAR2(2000);
BEGIN
  FOR v IN 1 .. 3 LOOP
    messung7c.kopf('I Index: Lexer ' || v || CASE v WHEN 1 THEN ' (Umschrift)' WHEN 2 THEN ' (Umschrift, BASE_LETTER)'
                                                    ELSE ' (Umschrift, BASE_LETTER, OVERRIDE_BASE_LETTER)' END);
    IF v > 1 THEN
      messung7c.ddl('INDEX', 'M7C_IX entfernen', 'DROP INDEX m7c_ix FORCE');
    END IF;
    messung7c.ddl('INDEX', 'M7C_IX anlegen',
                  'CREATE INDEX m7c_ix ON m7c_dok (text) INDEXTYPE IS CTXSYS.CONTEXT PARAMETERS (''LEXER m7c_lex' || v
                  || ' WORDLIST m7c_wl STOPLIST m7c_stopp SYNC (ON COMMIT)'')');
    messung7c.probe('INDEX', 'Zeilen mit Fehler, Tokens, Tokens mit TURM oder T?RM', 'n NUMBER; k NUMBER; t VARCHAR2(4000);',
                    q'~SELECT COUNT(*) INTO n FROM ctx_user_index_errors WHERE err_index_name = 'M7C_IX';
                       SELECT COUNT(DISTINCT token_text) INTO k FROM dr$m7c_ix$i;
                       SELECT LISTAGG(tt, ' ' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY tt) INTO t
                         FROM (SELECT DISTINCT token_text || CASE WHEN token_type <> 0 THEN '/' || token_type END tt
                                 FROM dr$m7c_ix$i WHERE REGEXP_LIKE(token_text, 'T(U|UE|.)RM'));
                       info := n || ' Fehler, ' || k || ' Tokens: ' || t;~');
    -- jeder Suchbegriff des Manifests in seinem Dokument
    l_gefunden := 0;
    l_begriffe := 0;
    l_weitere  := 0;
    l_fehlt    := NULL;
    FOR b IN (SELECT d.id, d.kennung, t.wort
                FROM m7c_dok d,
                     JSON_TABLE(d.begriffe, '$[*]' COLUMNS (wort VARCHAR2(200) PATH '$')) t
               ORDER BY d.id) LOOP
      l_begriffe := l_begriffe + 1;
      BEGIN
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM m7c_dok WHERE CONTAINS(text, :q) > 0 AND id = :i'
          INTO l_n USING '{' || b.wort || '}', b.id;
        l_gefunden := l_gefunden + l_n;
        IF l_n = 0 THEN
          l_fehlt := SUBSTR(l_fehlt || ' ' || b.kennung || ' ' || b.wort, 1, 2000);
        END IF;
        EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM m7c_dok WHERE CONTAINS(text, :q) > 0 AND id <> :i'
          INTO l_n USING '{' || b.wort || '}', b.id;
        l_weitere := l_weitere + l_n;
      EXCEPTION
        WHEN OTHERS THEN
          l_fehlt := SUBSTR(l_fehlt || ' ' || b.kennung || ' ' || b.wort || ' ' || SQLERRM, 1, 2000);
      END;
    END LOOP;
    messung7c.notiz('BEGRIFFE', 'Suchbegriffe finden ihr Dokument',
                    l_gefunden || ' von ' || l_begriffe || ', dazu ' || l_weitere || ' Treffer in anderen Dokumenten'
                    || CASE WHEN l_fehlt IS NOT NULL THEN ', fehlt:' || l_fehlt END);
    FOR i IN 1 .. l_fragen.COUNT LOOP
      messung7c.frage('SUCHE', l_fragen(i));
    END LOOP;
    messung7c.summe('I Lexer ' || v);
  END LOOP;
END;
/

-- ---------------------------------------------------------------------------
-- F  Suchsprache: was darf eine Eingabe enthalten (Index mit Lexer 3)
-- ---------------------------------------------------------------------------
DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(400);
  l_fragen t_liste := t_liste(
    '{und}', '{Kutter} AND {und}', '{und} OR {Kutter}', '{}', '{ }', '{100 %}', '{*}', '{a-b}', '{GPX-Datei}',
    '{Tim''s}', '{Kutter)}', '{Kutter}}}', '{"Kutter"}', '{near}', '{Kutter;Krabben}', 'Kutter)', 'Kutter AND',
    '%', '%%', '%a%', '_',
    '({Kutter})*3, (${Kutter})*2, fuzzy({Kutter},60,20,weight)',
    '({Seehund})*3, (${Seehund})*2, fuzzy({Seehund},60,20,weight)',
    'DEFINEMERGE((({Seehund}),(${Seehund}),(fuzzy({Seehund},60,20,weight))),OR,MAX)');
BEGIN
  messung7c.kopf('F Suchsprache: Klammern, Sonderzeichen, Gewichte');
  FOR i IN 1 .. l_fragen.COUNT LOOP
    messung7c.frage('EINGABE', l_fragen(i));
  END LOOP;
  messung7c.frage('EINGABE', NULL);
  messung7c.probe('ZEIT', 'SYNC (ON COMMIT): 10 Texte einzeln geaendert', 't TIMESTAMP := SYSTIMESTAMP; n NUMBER := 0;',
                  q'~FOR r IN (SELECT id FROM m7c_dok WHERE id <= 10) LOOP
                       UPDATE m7c_dok SET text = text WHERE id = r.id;
                       COMMIT;
                       n := n + 1;
                     END LOOP;
                     info := n || ' Texte, ' || messung7c.ms_seit(t) || ' ms';~');
  messung7c.summe('F');
END;
/

-- ---------------------------------------------------------------------------
-- A  Ausschnitt
-- ---------------------------------------------------------------------------
BEGIN
  messung7c.kopf('A Ausschnitt: CTX_DOC.SNIPPET');
  messung7c.ddl('SNIPPET', 'Funktion m7c_ausschnitt (Definer Rights)',
                q'~CREATE OR REPLACE FUNCTION m7c_ausschnitt(p_id NUMBER, p_q VARCHAR2, p_radius NUMBER, p_max NUMBER) RETURN VARCHAR2 AS
                   BEGIN
                     ctx_doc.set_key_type('PRIMARY_KEY');
                     RETURN ctx_doc.snippet('M7C_IX', TO_CHAR(p_id), p_q, '[', ']', FALSE, ' ... ', p_radius, p_max);
                   END;~');
  messung7c.probe('SNIPPET', 'Uebersetzungsfehler (USER_ERRORS)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(line || ': ' || text, ' ') WITHIN GROUP (ORDER BY sequence) INTO t
                       FROM user_errors WHERE name = 'M7C_AUSSCHNITT'; info := NVL(t, 'keiner');~');
  messung7c.probe('SNIPPET', 'D01 {Krabben}, Radius 40, hoechstens 200', 'i NUMBER;',
                  q'~SELECT id INTO i FROM m7c_dok WHERE kennung = 'D01'; info := m7c_ausschnitt(i, '{Krabben}', 40, 200);~');
  messung7c.probe('SNIPPET', 'D01 {Krabben}, Radius 0 (ganze Saetze), hoechstens 300', 'i NUMBER;',
                  q'~SELECT id INTO i FROM m7c_dok WHERE kennung = 'D01'; info := m7c_ausschnitt(i, '{Krabben}', 0, 300);~');
  messung7c.probe('SNIPPET', 'D06 ${Seehund} (Stamm)', 'i NUMBER;',
                  q'~SELECT id INTO i FROM m7c_dok WHERE kennung = 'D06'; info := m7c_ausschnitt(i, '${Seehund}', 40, 200);~');
  messung7c.probe('SNIPPET', 'D09 %turm% (Platzhalter)', 'i NUMBER;',
                  q'~SELECT id INTO i FROM m7c_dok WHERE kennung = 'D09'; info := m7c_ausschnitt(i, '%turm%', 40, 200);~');
  messung7c.probe('SNIPPET', 'D07 {Sturmboeen} (Umschrift)', 'i NUMBER;',
                  q'~SELECT id INTO i FROM m7c_dok WHERE kennung = 'D07'; info := m7c_ausschnitt(i, '{Sturmboeen}', 40, 200);~');
  messung7c.probe('SNIPPET', 'D05 {Seeschwalbe} (Wort steht nicht im Dokument)', 'i NUMBER;',
                  q'~SELECT id INTO i FROM m7c_dok WHERE kennung = 'D05'; info := m7c_ausschnitt(i, '{Seeschwalbe}', 40, 200);~');
  messung7c.probe('SNIPPET', 'aus SQL, alle Treffer fuer {Leuchtturm}', NULL,
                  q'~info := NULL;
                     FOR r IN (SELECT kennung, m7c_ausschnitt(id, '{Leuchtturm}', 25, 100) a, SCORE(1) s
                                 FROM m7c_dok WHERE CONTAINS(text, '{Leuchtturm}', 1) > 0 ORDER BY SCORE(1) DESC, kennung) LOOP
                       info := info || r.kennung || ':' || r.s || ' <' || r.a || '> ';
                     END LOOP;~');
  messung7c.summe('A');
END;
/

-- ---------------------------------------------------------------------------
-- M  Metadaten aller Medien
-- ---------------------------------------------------------------------------
BEGIN
  messung7c.kopf('M Metadaten: Index ueber alle Medien des Archivs');
  messung7c.ddl('AUFBAU', 'Tabelle M7C_MEDIUM',
                q'~CREATE TABLE m7c_medium (medium_id NUMBER PRIMARY KEY, kennung VARCHAR2(20), suche VARCHAR2(1))~');
  messung7c.ddl('AUFBAU', 'Zeilen aus KA_MEDIUM',
                q'~INSERT INTO m7c_medium SELECT medium_id, kennung, 'N' FROM ka_medium~');
  COMMIT;
  messung7c.ddl('AUFBAU', 'Prozedur m7c_medium_dok',
                q'~CREATE OR REPLACE PROCEDURE m7c_medium_dok(rid IN ROWID, doc IN OUT NOCOPY CLOB) AS
                     PROCEDURE text(p_name VARCHAR2, p_wert VARCHAR2) IS
                       l VARCHAR2(32767);
                     BEGIN
                       IF p_wert IS NOT NULL THEN
                         l := '<' || p_name || '>' || DBMS_XMLGEN.CONVERT(p_wert) || '</' || p_name || '>';
                         DBMS_LOB.WRITEAPPEND(doc, LENGTH(l), l);
                       END IF;
                     END text;
                     PROCEDURE dokument(p_xml XMLTYPE) IS
                       l CLOB;
                       a PLS_INTEGER := 1;
                     BEGIN
                       IF p_xml IS NOT NULL THEN
                         l := p_xml.getClobVal();
                         IF DBMS_LOB.SUBSTR(l, 5, 1) = '<?xml' THEN
                           a := DBMS_LOB.INSTR(l, '?>') + 2;
                         END IF;
                         DBMS_LOB.COPY(doc, l, DBMS_LOB.GETLENGTH(l) - a + 1, DBMS_LOB.GETLENGTH(doc) + 1, a);
                       END IF;
                     END dokument;
                   BEGIN
                     DBMS_LOB.TRIM(doc, 0);
                     FOR m IN (SELECT k.titel, k.beschreibung, k.schlagworte, k.dateiname, o.name ort,
                                      d.exif, d.iptc, d.xmp, d.xmp_bearbeitet, d.medium
                                 FROM m7c_medium x
                                 JOIN ka_medium k ON k.medium_id = x.medium_id
                                 LEFT JOIN ka_ort o ON o.ort_id = k.ort_id
                                 LEFT JOIN ka_metadaten d ON d.medium_id = k.medium_id
                                WHERE x.ROWID = rid) LOOP
                       DBMS_LOB.WRITEAPPEND(doc, 4, '<ka>');
                       text('titel', m.titel);
                       text('beschreibung', m.beschreibung);
                       text('schlagworte', m.schlagworte);
                       text('ort', m.ort);
                       text('datei', m.dateiname);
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
                   END;~');
  messung7c.probe('AUFBAU', 'Uebersetzungsfehler (USER_ERRORS)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(line || ': ' || text, ' ') WITHIN GROUP (ORDER BY sequence) INTO t
                       FROM user_errors WHERE name = 'M7C_MEDIUM_DOK'; info := NVL(t, 'keiner');~');
  FOR k IN (SELECT kennung FROM ka_medium WHERE kennung IN ('B01', 'B21', 'A01', 'V03', 'D09') ORDER BY kennung) LOOP
    messung7c.probe('DOKUMENT', k.kennung || ': wie der Index es sieht', 'c CLOB; r ROWID;',
                    'SELECT ROWID INTO r FROM m7c_medium WHERE kennung = ''' || k.kennung || '''; ' ||
                    'DBMS_LOB.CREATETEMPORARY(c, TRUE); m7c_medium_dok(r, c); ' ||
                    'info := DBMS_LOB.GETLENGTH(c) || '' Zeichen, wohlgeformt '' || ' ||
                    'CASE WHEN XMLTYPE(c).isFragment() = 0 THEN ''ja'' ELSE ''Fragment'' END || '': '' || ' ||
                    'DBMS_LOB.SUBSTR(c, 700, 1); DBMS_LOB.FREETEMPORARY(c);');
  END LOOP;
  messung7c.probe('AUFBAU', 'Datastore M7C_UDS', NULL,
                  q'~ctx_ddl.create_preference('m7c_uds', 'USER_DATASTORE');
                     ctx_ddl.set_attribute('m7c_uds', 'procedure', 'm7c_medium_dok');
                     ctx_ddl.set_attribute('m7c_uds', 'output_type', 'CLOB');~');
  messung7c.ddl('AUFBAU', 'Index M7C_MEDIUM_IX (PATH_SECTION_GROUP, Lexer 3)',
                'CREATE INDEX m7c_medium_ix ON m7c_medium (suche) INDEXTYPE IS CTXSYS.CONTEXT PARAMETERS ' ||
                '(''DATASTORE m7c_uds SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER m7c_lex3 WORDLIST m7c_wl ' ||
                'STOPLIST m7c_stopp SYNC (ON COMMIT)'')');
  messung7c.probe('AUFBAU', 'Zeilen mit Fehler, Tokens', 'n NUMBER; k NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), MIN(SUBSTR(err_text, 1, 300)) INTO n, t FROM ctx_user_index_errors WHERE err_index_name = 'M7C_MEDIUM_IX';
                     SELECT COUNT(DISTINCT token_text) INTO k FROM dr$m7c_medium_ix$i;
                     info := n || ' Fehler ' || t || ', ' || k || ' verschiedene Tokens';~');
  messung7c.probe('ZEIT', 'SYNC (ON COMMIT): 10 Medien einzeln geaendert', 't TIMESTAMP := SYSTIMESTAMP; n NUMBER := 0;',
                  q'~FOR r IN (SELECT medium_id FROM m7c_medium WHERE ROWNUM <= 10) LOOP
                       UPDATE m7c_medium SET suche = suche WHERE medium_id = r.medium_id;
                       COMMIT;
                       n := n + 1;
                     END LOOP;
                     info := n || ' Medien, ' || messung7c.ms_seit(t) || ' ms';~');
  messung7c.summe('M Aufbau');
END;
/

DECLARE
  TYPE t_liste IS TABLE OF VARCHAR2(400);
  l_fragen t_liste := t_liste(
    '{Leuchtturm}', '{Leuchtturm} INPATH(/ka/titel)', '{Kutter}', '{Buesum}', '{Buesum} INPATH(//photoshop:City)',
    '{Buesum} INPATH(//ort)', '{Nordsee} INPATH(//dc:subject)', '{Westerhever} INPATH(//dc:title)',
    '{Kuestenarchiv} INPATH(//Make)', '{Kuestenarchiv}', 'HASPATH(//GpsIfd)', '%turm%', '${Seehund}',
    'fuzzy({Kuter},60,20,weight)', '{jpg}', '{http}', '{urn}', '{mpeg}',
    '({Buesum} INPATH(//titel))*5, ({Buesum} INPATH(//schlagworte))*3, {Buesum}');
BEGIN
  messung7c.kopf('M Metadaten: Suchen');
  FOR i IN 1 .. l_fragen.COUNT LOOP
    messung7c.frage_medium(l_fragen(i));
  END LOOP;
  messung7c.summe('M Suche');
END;
/

-- ===========================================================================
-- Aufraeumen
-- ===========================================================================
PROMPT
PROMPT === Aufraeumen ===
ROLLBACK;
DECLARE
  PROCEDURE weg(p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Aufraeumen: ' || p_sql || ': ' || SQLERRM);
  END weg;
BEGIN
  FOR o IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'M7C%' AND ityp_name IS NOT NULL) LOOP
    weg('DROP INDEX ' || o.index_name || ' FORCE');
  END LOOP;
  FOR o IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'M7C%') LOOP
    weg('DROP TABLE ' || o.table_name || ' PURGE');
  END LOOP;
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_name LIKE 'M7C%' AND object_type IN ('PROCEDURE', 'FUNCTION')) LOOP
    weg('DROP ' || o.object_type || ' ' || o.object_name);
  END LOOP;
  FOR p IN (SELECT idx_name FROM ctx_user_indexes WHERE idx_name LIKE 'M7C%') LOOP
    weg('BEGIN ctx_ddl.drop_policy(''' || p.idx_name || '''); END;');
  END LOOP;
  FOR p IN (SELECT spl_name FROM ctx_user_stoplists WHERE spl_name LIKE 'M7C%') LOOP
    weg('BEGIN ctx_ddl.drop_stoplist(''' || p.spl_name || '''); END;');
  END LOOP;
  FOR p IN (SELECT pre_name FROM ctx_user_preferences WHERE pre_name LIKE 'M7C%') LOOP
    weg('BEGIN ctx_ddl.drop_preference(''' || p.pre_name || '''); END;');
  END LOOP;
END;
/
DROP PACKAGE messung7c;
SET LINESIZE 200
SELECT (SELECT COUNT(*) FROM user_objects WHERE object_name LIKE 'M7C%' OR object_name LIKE 'DR$M7C%' OR object_name = 'MESSUNG7C') AS objekt_reste,
       (SELECT COUNT(*) FROM ctx_user_preferences WHERE pre_name LIKE 'M7C%') AS ctx_reste,
       (SELECT COUNT(*) FROM ka_medium) AS medien
  FROM dual;

PROMPT
PROMPT === Messung fuer Stufe 7c Teil 2 fertig ===
PROMPT Protokoll: doc/pruefung/stufe7c_messung.txt
SPOOL OFF
SET FEEDBACK ON
WHENEVER OSERROR CONTINUE
