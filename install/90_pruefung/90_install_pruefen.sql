-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 90: Installation pruefen (als SYS, Stand 3c)
-- Zeigt, was angelegt wurde, und bricht mit Fehler ab, wenn Objekte
-- ungueltig sind, LOBs nicht als SecureFile angelegt wurden, der Java-Einstieg
-- nicht sichtbar ist oder Java- und PL/SQL-Seite verschiedene Versionen haben.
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
PROMPT === 90.4 Tablespace und Directory ===
SELECT tablespace_name, file_name,
       ROUND(bytes / 1024 / 1024)    AS mb,
       autoextensible,
       ROUND(maxbytes / 1024 / 1024) AS max_mb
  FROM dba_data_files
 WHERE tablespace_name = 'ORD_DEMO_DATA';

SELECT directory_name, directory_path
  FROM dba_directories
 WHERE directory_name = 'ORD_DEMO_MEDIEN';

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
    RAISE_APPLICATION_ERROR(-20190, l_ungueltig || ' ungueltige Objekte in ORDX/ORD_DEMO.');
  END IF;
  IF l_basic > 0 THEN
    RAISE_APPLICATION_ERROR(-20191, l_basic || ' Medien-LOBs sind keine SecureFiles.');
  END IF;
  IF l_tabellen <> 7 THEN
    RAISE_APPLICATION_ERROR(-20192, 'Erwartet 7 KA_-Tabellen, gefunden ' || l_tabellen || '.');
  END IF;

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

  EXECUTE IMMEDIATE 'BEGIN :p := ordx.ordx_info.version; :j := ordx.ordx_info.engine_version; END;'
    USING OUT l_plsql, OUT l_java;
  IF l_java IS NULL OR l_java <> l_plsql THEN
    RAISE_APPLICATION_ERROR(-20195, 'Version PL/SQL ' || l_plsql || ' passt nicht zur Java-Engine ' ||
                            NVL(l_java, '(nicht erreichbar)') || '.');
  END IF;

  DBMS_OUTPUT.PUT_LINE('Installation in Ordnung: 7 Tabellen, alle Objekte gueltig, ' ||
                       'alle Medien-LOBs als SecureFile, ' || l_quellen || ' Java-Quellen, ' ||
                       'Engine ' || l_java || '.');
END;
/
