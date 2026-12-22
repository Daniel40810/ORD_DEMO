-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 90: Installation pruefen (als SYS, Stand 9b)
-- Zeigt, was angelegt wurde, und bricht mit Fehler ab, wenn Objekte
-- ungueltig sind, LOBs nicht als SecureFile angelegt wurden, der Java-Einstieg
-- nicht sichtbar ist, Java- und PL/SQL-Seite verschiedene Versionen haben oder
-- ein Directory (ORD_DEMO_MEDIEN lesend, ORD_DEMO_EXPORT lesend und
-- schreibend fuer ORD_DEMO) fehlt. Ab 4b: 10 KA_-Tabellen und das Paket
-- KA_LADEN; ab 4d dessen Stand (ka_laden.stand = 9a), ab 5c KA_ABLEITEN, ab
-- 6b 12 Tabellen und KA_AEHNLICH, ab 7b 16 Tabellen, KA_RAUM und KA_META;
-- die Spatial-Indizes zeigt es nur an (laden.sql legt sie notfalls an). Ab 7c
-- 18 Tabellen, KA_VOLLTEXT und KA_SUCHE, ab 8a 20 Tabellen und KA_MIGRATION, ab 8b
-- KA_VERGLEICH, ab 9a 23 Tabellen, KA_SELBSTTEST, KA_MATRIX und die
-- Testprozeduren, ab 9b KA_INFO und die Versionen (ORDX und ORD_DEMO 1.x); die
-- beiden Text-Indizes und die Indizes auf KA_MODERN legt erst laden.sql an
-- (35_volltextindex.sql, 36_modernindex.sql, als ORD_DEMO).
-- ===========================================================================

PROMPT
PROMPT === 90.1 Benutzer ===
SELECT username, account_status, authentication_type, default_tablespace
  FROM dba_users
 WHERE username IN ('ORDX', 'ORD_DEMO')
 ORDER BY username;

PROMPT
PROMPT === 90.2 Systemrechte ===
SELECT grantee, privilege
  FROM dba_sys_privs
 WHERE grantee IN ('ORDX', 'ORD_DEMO')
 ORDER BY grantee, privilege;

PROMPT
PROMPT === 90.3 Objektrechte ===
SELECT grantee, owner, table_name, privilege
  FROM dba_tab_privs
 WHERE grantee IN ('ORDX', 'ORD_DEMO')
 ORDER BY grantee, owner, table_name;

PROMPT
PROMPT === 90.4 Tablespace und Directories ===
SELECT tablespace_name, file_name,
       ROUND(bytes / 1024 / 1024)    AS mb,
       autoextensible,
       ROUND(maxbytes / 1024 / 1024) AS max_mb
  FROM dba_data_files
 WHERE tablespace_name = 'ORD_DEMO_DATA';

SELECT d.directory_name, d.directory_path,
       (SELECT LISTAGG(p.privilege, ', ') WITHIN GROUP (ORDER BY p.privilege)
          FROM dba_tab_privs p
         WHERE p.table_name = d.directory_name
           AND p.grantee = 'ORD_DEMO') AS rechte_ord_demo
  FROM dba_directories d
 WHERE d.directory_name IN ('ORD_DEMO_MEDIEN', 'ORD_DEMO_EXPORT')
 ORDER BY d.directory_name;

PROMPT
PROMPT === 90.5 Objekte ===
SELECT owner, object_type, COUNT(*) AS anzahl,
       SUM(CASE WHEN status <> 'VALID' THEN 1 ELSE 0 END) AS ungueltig
  FROM dba_objects
 WHERE owner IN ('ORDX', 'ORD_DEMO')
 GROUP BY owner, object_type
 ORDER BY owner, object_type;

PROMPT
PROMPT === 90.6 Java in ORDX und oeffentliche Synonyme ===
SELECT object_type, status, COUNT(*) AS anzahl
  FROM dba_objects
 WHERE owner = 'ORDX'
   AND object_type LIKE 'JAVA%'
 GROUP BY object_type, status
 ORDER BY object_type, status;

COLUMN synonym_name FORMAT A40
COLUMN table_name FORMAT A40
SELECT synonym_name, table_owner, table_name
  FROM dba_synonyms
 WHERE owner = 'PUBLIC'
   AND table_owner = 'ORDX'
 ORDER BY synonym_name;

PROMPT
PROMPT === 90.7 LOB-Segmente ===
SELECT table_name, column_name, segment_name, securefile, tablespace_name
  FROM dba_lobs
 WHERE owner = 'ORD_DEMO'
 ORDER BY table_name, column_name;

PROMPT
PROMPT === 90.8 Ergebnis ===
DECLARE
  l_ungueltig NUMBER;
  l_basic     NUMBER;
  l_tabellen  NUMBER;
  l_quellen   NUMBER;
  l_synonym   NUMBER;
  l_plsql     VARCHAR2(50);
  l_java      VARCHAR2(50);
  l_rechte    NUMBER;
  l_paket     NUMBER;
  l_stand     VARCHAR2(10);
  l_schema    VARCHAR2(50);
  l_tests     NUMBER;
  l_spatial   NUMBER;
BEGIN
  SELECT COUNT(*) INTO l_ungueltig
    FROM dba_objects
   WHERE owner IN ('ORDX', 'ORD_DEMO')
     AND status <> 'VALID';

  SELECT COUNT(*) INTO l_basic
    FROM dba_lobs
   WHERE owner = 'ORD_DEMO'
     AND segment_name LIKE 'KA\_%' ESCAPE '\'
     AND securefile <> 'YES';

  SELECT COUNT(*) INTO l_tabellen
    FROM dba_tables
   WHERE owner = 'ORD_DEMO'
     AND table_name LIKE 'KA\_%' ESCAPE '\';

  IF l_ungueltig > 0 THEN
    FOR f IN (SELECT owner, name, type, line, position, text
                FROM dba_errors
               WHERE owner IN ('ORDX', 'ORD_DEMO') AND attribute = 'ERROR'
               ORDER BY owner, name, type, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.owner || '.' || f.name || ' ' || f.type || ' ' || f.line || '/' ||
                           f.position || ': ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20190, l_ungueltig || ' ungueltige Objekte in ORDX/ORD_DEMO.');
  END IF;
  IF l_basic > 0 THEN
    RAISE_APPLICATION_ERROR(-20191, l_basic || ' Medien-LOBs sind keine SecureFiles.');
  END IF;
  IF l_tabellen <> 23 THEN
    RAISE_APPLICATION_ERROR(-20192, 'Erwartet 23 KA_-Tabellen, gefunden ' || l_tabellen || '.');
  END IF;

  SELECT COUNT(*) INTO l_paket
    FROM dba_objects
   WHERE owner = 'ORD_DEMO'
     AND object_name IN ('KA_INFO', 'KA_LADEN', 'KA_ABLEITEN', 'KA_AEHNLICH', 'KA_RAUM', 'KA_META',
                         'KA_VOLLTEXT', 'KA_SUCHE', 'KA_MIGRATION', 'KA_VERGLEICH', 'KA_SELBSTTEST', 'KA_MATRIX')
     AND object_type IN ('PACKAGE', 'PACKAGE BODY')
     AND status = 'VALID';
  IF l_paket <> 24 THEN
    RAISE_APPLICATION_ERROR(-20197, 'Paket ORD_DEMO.KA_INFO, KA_LADEN, KA_ABLEITEN, KA_AEHNLICH, KA_RAUM, KA_META, KA_VOLLTEXT, KA_SUCHE, KA_MIGRATION, KA_VERGLEICH, KA_SELBSTTEST oder KA_MATRIX' ||
                                    ' fehlt oder ist ungueltig (' || l_paket || ' von 24 Teilen).');
  END IF;
  SELECT COUNT(*) INTO l_tests
    FROM dba_objects
   WHERE owner = 'ORD_DEMO'
     AND object_type = 'PROCEDURE'
     AND object_name LIKE 'KA\_TEST\_%' ESCAPE '\'
     AND status = 'VALID';
  IF l_tests <> 18 THEN
    RAISE_APPLICATION_ERROR(-20199, 'Erwartet 18 Testprozeduren KA_TEST_91 bis KA_TEST_108, gefunden ' || l_tests || '.');
  END IF;
  SELECT COUNT(*) INTO l_spatial
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO'
     AND index_name IN ('KA_ORT_SX', 'KA_POSITION_SX', 'KA_SPUR_SX', 'KA_SPURPUNKT_SX')
     AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';

  SELECT COUNT(*) INTO l_quellen
    FROM dba_objects
   WHERE owner = 'ORDX'
     AND object_type = 'JAVA SOURCE';

  SELECT COUNT(*) INTO l_synonym
    FROM dba_synonyms
   WHERE owner = 'PUBLIC'
     AND synonym_name = 'com/dan/ordx/db/OrdxDb'
     AND table_owner = 'ORDX';
  IF l_synonym <> 1 THEN
    RAISE_APPLICATION_ERROR(-20194, 'Oeffentliches Synonym fuer com/dan/ordx/db/OrdxDb fehlt.');
  END IF;

  SELECT COUNT(*) INTO l_rechte
    FROM dba_tab_privs
   WHERE grantee = 'ORD_DEMO'
     AND (table_name, privilege) IN (('ORD_DEMO_MEDIEN', 'READ'),
                                     ('ORD_DEMO_EXPORT', 'READ'),
                                     ('ORD_DEMO_EXPORT', 'WRITE'));
  IF l_rechte <> 3 THEN
    RAISE_APPLICATION_ERROR(-20196, 'Directories: erwartet READ auf ORD_DEMO_MEDIEN und READ, WRITE ' ||
                            'auf ORD_DEMO_EXPORT fuer ORD_DEMO, gefunden ' || l_rechte || ' von 3 Rechten.');
  END IF;
  -- KA_LADEN mit dem Stand des Pakets (ab 4d; Definer-Rechte, auch fuer SYS)
  EXECUTE IMMEDIATE 'BEGIN :s := ord_demo.ka_laden.stand; END;' USING OUT l_stand;
  IF l_stand IS NULL OR l_stand <> '9a' THEN
    RAISE_APPLICATION_ERROR(-20198, 'KA_LADEN hat Stand ' || NVL(l_stand, '?') || ', erwartet 9a.');
  END IF;
  EXECUTE IMMEDIATE 'BEGIN :p := ordx.ordx_info.version; :j := ordx.ordx_info.engine_version; END;'
    USING OUT l_plsql, OUT l_java;
  IF l_java IS NULL OR l_java <> l_plsql THEN
    RAISE_APPLICATION_ERROR(-20195, 'Version PL/SQL ' || l_plsql || ' passt nicht zur Java-Engine ' ||
                            NVL(l_java, '(nicht erreichbar)') || '.');
  END IF;
  -- ab 9b: die Version des Schemas (Definer-Rechte, auch fuer SYS). ORD_DEMO und
  -- ORDX gehoeren in der ersten Stelle zusammen
  EXECUTE IMMEDIATE 'BEGIN :v := ord_demo.ka_info.version; END;' USING OUT l_schema;
  IF l_schema IS NULL OR SUBSTR(l_schema, 1, INSTR(l_schema, '.')) <> SUBSTR(l_plsql, 1, INSTR(l_plsql, '.')) THEN
    RAISE_APPLICATION_ERROR(-20195, 'ORD_DEMO ' || NVL(l_schema, '?') || ' passt nicht zu ORDX ' || l_plsql || '.');
  END IF;

  DBMS_OUTPUT.PUT_LINE('Installation in Ordnung: ORD_DEMO ' || l_schema || ', ORDX ' || l_plsql || ' (Java ' || l_java || ').');
  DBMS_OUTPUT.PUT_LINE('23 Tabellen, KA_INFO, KA_LADEN ' || l_stand || ', KA_ABLEITEN, KA_AEHNLICH, ' ||
                       'KA_RAUM, KA_META, KA_VOLLTEXT, KA_SUCHE, KA_MIGRATION, KA_VERGLEICH, KA_SELBSTTEST, KA_MATRIX, ' ||
                       l_tests || ' Testprozeduren, alle Objekte gueltig, ' ||
                       'alle Medien-LOBs als SecureFile, beide Directories, ' || l_quellen || ' Java-Quellen.');
  IF l_spatial = 4 THEN
    DBMS_OUTPUT.PUT_LINE('Spatial: 4 Indizes (KA_ORT, KA_POSITION, KA_SPUR, KA_SPURPUNKT).');
  ELSE
    DBMS_OUTPUT.PUT_LINE('Spatial: ' || l_spatial || ' von 4 Indizes - laden.sql (als ORD_DEMO) legt sie an.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('Oracle Text und KA_MODERN: die fuenf Indizes legt laden.sql (als ORD_DEMO) an.');
END;
/
