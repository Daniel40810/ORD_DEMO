-- ===========================================================================
-- ORD_DEMO - Stufe 9a einspielen: Selbsttest und Matrix im Schema
--
-- Bringt eine Installation mit Stand 8a oder 8b auf 9a. Neu:
--   20   ORDX_INFO nennt Teilstufe 9a (ORDX bleibt 0.7.2, die Java-Engine auch)
--   28 - 28d  set_mime_type setzt updateTime und lehnt NULL ab, wie bei Oracle
--   31f  Tabellen KA_PRUEFLAUF, KA_PRUEFZEILE, KA_KOMPATIBILITAET
--   33h  der Trockenlauf kennt die Testprozeduren
--   34   KA_LADEN 9a: ein abgebrochener Lauf ueberfuehrt noch, was er geladen hat
--   40   Paket KA_SELBSTTEST, Sichten KA_PRUEFSTAND, KA_PRUEFVERGLEICH, die
--        Testprozeduren KA_TEST_91 bis KA_TEST_108
--   41   Paket KA_MATRIX, Sichten KA_MATRIXSTAND, KA_ORDX_ABDECKUNG
-- Dazu zwei Leserechte fuer ORD_DEMO auf Sichten von Oracle Text.
--
-- Das Kuestenarchiv bleibt, wie es ist. Das Skript laesst sich wiederholen;
-- gemerkte Laeufe des Selbsttests bleiben dabei.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe9a_aktualisieren.sql
-- Vorher die Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen): wer die
-- Pakete gerade benutzt, bekommt beim naechsten Aufruf einmalig ORA-04068.
--
-- Protokoll: doc/pruefung/stufe9a_aktualisieren.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe9a_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 9a einspielen (KA_SELBSTTEST, KA_MATRIX, KA_LADEN 9a)
PROMPT ======================================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_anzahl  PLS_INTEGER;
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_migr    VARCHAR2(10);
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als SYS AS SYSDBA aufrufen.');
  END IF;
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte direkt in der PDB aufrufen (sqlplus sys@pdborcl as sysdba).');
  END IF;
  SELECT COUNT(*) INTO l_anzahl
    FROM dba_objects
   WHERE (owner, object_name) IN (('ORDX', 'ORDX_MODERN'), ('ORD_DEMO', 'KA_MIGRATION'))
     AND object_type = 'PACKAGE';
  IF l_anzahl < 2 THEN
    RAISE_APPLICATION_ERROR(-20190, 'ORDX_MODERN oder KA_MIGRATION fehlt - bitte neu installieren: @install/install.sql.');
  END IF;
  -- dynamisch: ohne die Pakete bliebe der Block sonst nicht uebersetzbar
  EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :t := ordx.ordx_info.teilstufe;'
                    || ' :m := ord_demo.ka_migration.stand; END;'
    USING OUT l_version, OUT l_teil, OUT l_migr;
  DBMS_OUTPUT.PUT_LINE('  ORDX ' || l_version || ' (Teilstufe ' || l_teil || '), KA_MIGRATION Stand ' || l_migr);
  IF l_version <> '0.7.2' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet ORDX 0.7.2 - bitte neu installieren: @install/install.sql.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM v$session WHERE username = 'ORD_DEMO';
  IF l_anzahl > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  ACHTUNG: ' || l_anzahl || ' offene Sitzung(en) von ORD_DEMO - sie bekommen beim'
                         || ' naechsten Aufruf einmalig ORA-04068.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  keine offene Sitzung von ORD_DEMO');
  END IF;
END;
/

PROMPT
PROMPT === Rechte: zwei Sichten von Oracle Text fuer die Testprozeduren ===
GRANT SELECT ON ctxsys.ctx_user_pending      TO ord_demo;
GRANT SELECT ON ctxsys.ctx_user_index_errors TO ord_demo;

@install/20_ordx/20_ordx_info.sql
@install/20_ordx/28_ordx_image.sql
@install/20_ordx/28b_ordx_audio.sql
@install/20_ordx/28c_ordx_video.sql
@install/20_ordx/28d_ordx_doc.sql
@install/30_ord_demo/31f_ka_pruefung.sql
@install/30_ord_demo/33h_ka_vergleich.sql
@install/30_ord_demo/34_ka_laden.sql
@install/40_selbsttest/40_ka_selbsttest.sql
@install/40_selbsttest/41_ka_matrix.sql
@install/40_selbsttest/ka_test_91.sql
@install/40_selbsttest/ka_test_92.sql
@install/40_selbsttest/ka_test_93.sql
@install/40_selbsttest/ka_test_94.sql
@install/40_selbsttest/ka_test_95.sql
@install/40_selbsttest/ka_test_96.sql
@install/40_selbsttest/ka_test_97.sql
@install/40_selbsttest/ka_test_98.sql
@install/40_selbsttest/ka_test_99.sql
@install/40_selbsttest/ka_test_100.sql
@install/40_selbsttest/ka_test_101.sql
@install/40_selbsttest/ka_test_102.sql
@install/40_selbsttest/ka_test_103.sql
@install/40_selbsttest/ka_test_104.sql
@install/40_selbsttest/ka_test_105.sql
@install/40_selbsttest/ka_test_106.sql
@install/40_selbsttest/ka_test_107.sql
@install/40_selbsttest/ka_test_108.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Neu uebersetzen und pruefen ===
DECLARE
  l_ungueltig PLS_INTEGER;
BEGIN
  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORDX', compile_all => FALSE);
  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORD_DEMO', compile_all => FALSE);
  SELECT COUNT(*) INTO l_ungueltig
    FROM dba_objects
   WHERE owner IN ('ORDX', 'ORD_DEMO')
     AND status <> 'VALID';
  IF l_ungueltig > 0 THEN
    FOR o IN (SELECT owner, object_type, object_name
                FROM dba_objects
               WHERE owner IN ('ORDX', 'ORD_DEMO')
                 AND status <> 'VALID'
               ORDER BY owner, object_type, object_name) LOOP
      DBMS_OUTPUT.PUT_LINE('  ungueltig: ' || o.owner || '.' || o.object_name || ' (' || o.object_type || ')');
    END LOOP;
    FOR f IN (SELECT owner, name, type, line, position, text
                FROM dba_errors
               WHERE owner IN ('ORDX', 'ORD_DEMO') AND attribute = 'ERROR' AND type NOT LIKE 'JAVA%'
               ORDER BY owner, name, type, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.owner || '.' || f.name || ' ' || f.type || ' ' || f.line || '/' ||
                           f.position || ': ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20194, l_ungueltig || ' ungueltige Objekte in ORDX/ORD_DEMO.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORDX und ORD_DEMO: alle Objekte gueltig.');
END;
/

PROMPT
PROMPT === Nachher ===
DECLARE
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_engine  VARCHAR2(200);
  l_laden   VARCHAR2(10);
  l_test    VARCHAR2(10);
  l_matrix  VARCHAR2(10);
  l_tests   PLS_INTEGER;
  l_faellt  PLS_INTEGER;
  l_alle    PLS_INTEGER;
  l_offen   PLS_INTEGER;
  l_indizes PLS_INTEGER;
BEGIN
  l_version := ordx.ordx_info.version;
  l_teil    := ordx.ordx_info.teilstufe;
  l_engine  := ordx.ordx_info.engine_version;
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; :t := ord_demo.ka_selbsttest.stand;'
                    || ' :m := ord_demo.ka_matrix.stand; END;'
    USING OUT l_laden, OUT l_test, OUT l_matrix;
  DBMS_OUTPUT.PUT_LINE('  ORDX jetzt: ' || l_version || ' (Teilstufe ' || l_teil || ', Java ' || NVL(l_engine, '-')
                       || '), KA_LADEN ' || l_laden || ', KA_SELBSTTEST ' || l_test || ', KA_MATRIX ' || l_matrix);
  IF l_version <> '0.7.2' OR l_teil <> '9a' OR NVL(l_engine, '-') <> l_version OR NVL(l_laden, '-') <> '9a'
     OR NVL(l_test, '-') <> '9a' OR NVL(l_matrix, '-') <> '9a' THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet ORDX 0.7.2, Teilstufe 9a, Java = PL/SQL, KA_LADEN, KA_SELBSTTEST'
                            || ' und KA_MATRIX 9a.');
  END IF;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM TABLE(ord_demo.ka_selbsttest.teile) t JOIN dba_objects o'
                    || ' ON o.owner = ''ORD_DEMO'' AND o.object_type = ''PROCEDURE'' AND o.status = ''VALID'''
                    || ' AND o.object_name = ''KA_TEST_'' || t.teil'
    INTO l_tests;
  DBMS_OUTPUT.PUT_LINE('  Testprozeduren: ' || l_tests);
  IF l_tests <> 18 THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet 18 Testprozeduren, gefunden ' || l_tests || '.');
  END IF;
  EXECUTE IMMEDIATE 'SELECT COUNT(*), COUNT(CASE WHEN wirkung <> ''BLEIBT'' THEN 1 END),'
                    || ' COUNT(CASE WHEN ersatz_durch = ''nicht eingeordnet'' THEN 1 END) FROM ord_demo.ka_trockenlauf'
    INTO l_alle, l_faellt, l_offen;
  DBMS_OUTPUT.PUT_LINE('  Trockenlauf: ' || l_faellt || ' von ' || l_alle || ' Objekten haengen an Oracle Multimedia, '
                       || l_offen || ' davon ohne Eintrag zum Ersatz');
  SELECT COUNT(*) INTO l_indizes
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO' AND index_name IN ('KA_MODERN_BREITE_IX', 'KA_MODERN_WORT_IX', 'KA_MODERN_SUCH_IX');
  IF l_indizes < 3 THEN
    DBMS_OUTPUT.PUT_LINE('  Von 8a aus fehlen noch die Indizes auf KA_MODERN: als ORD_DEMO @install/vergleich.sql');
  END IF;
END;
/

PROMPT
PROMPT Stufe 9a eingespielt: KA_SELBSTTEST mit 18 Testprozeduren, KA_MATRIX, KA_LADEN 9a.
PROMPT Naechste Schritte als ORD_DEMO:
PROMPT   @install/selbsttest.sql   (Teile 107 und 108 neu)
PROMPT   @install/matrix.sql       schreibt doc/KOMPATIBILITAET_METHODEN.md

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
