-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 11: Aufraeumen
-- Entfernt ORD_DEMO, ORDX, die oeffentlichen Synonyme auf ORDX (Java-Einstieg,
-- ab Stufe 3; DROP USER CASCADE entfernt sie nicht), das Directory
-- ORD_DEMO_MEDIEN, ab Stufe 4 ORD_DEMO_EXPORT, die Hilfs-Directories
-- ORD_DEMO_RT_* aus dem Rauchtest Stufe 3a, ab 7a das XML-Schema
-- urn:ordx:medium:1, ab 7b die Spatial-Metadaten von ORD_DEMO und den
-- Tablespace ORD_DEMO_DATA, soweit vorhanden. Wird von install.sql (vor dem
-- Neuanlegen) und von deinstall.sql aufgerufen. Die Dateien in media/ und
-- export/ bleiben. Ab 7b: erst ORD_DEMO (KA_METADATEN haengt am Schema),
-- dann das Schema, dann ORDX (ihm gehoert es).
-- ===========================================================================

PROMPT
PROMPT === 11 Aufraeumen ===
DECLARE
  l_anzahl PLS_INTEGER := 0;

  PROCEDURE ddl(p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    DBMS_OUTPUT.PUT_LINE('  ' || p_sql);
    l_anzahl := l_anzahl + 1;
  END ddl;
BEGIN
  FOR s IN (SELECT synonym_name
              FROM dba_synonyms
             WHERE owner = 'PUBLIC'
               AND table_owner = 'ORDX'
             ORDER BY synonym_name) LOOP
    ddl('DROP PUBLIC SYNONYM "' || s.synonym_name || '"');
  END LOOP;

  -- ORD_DEMO zuerst: es haengt an ORDX (Rechte) und am Schema, nicht umgekehrt
  FOR u IN (SELECT username FROM dba_users WHERE username = 'ORD_DEMO') LOOP
    ddl('DROP USER ' || u.username || ' CASCADE');
  END LOOP;

  -- ab 7b: Spatial-Metadaten von ORD_DEMO (USER_SDO_GEOM_METADATA), falls
  -- DROP USER sie nicht mitnimmt
  BEGIN
    EXECUTE IMMEDIATE 'DELETE FROM mdsys.sdo_geom_metadata_table WHERE sdo_owner = ''ORD_DEMO''';
    IF SQL%ROWCOUNT > 0 THEN
      DBMS_OUTPUT.PUT_LINE('  Spatial-Metadaten von ORD_DEMO: ' || SQL%ROWCOUNT || ' Zeilen entfernt');
      l_anzahl := l_anzahl + 1;
    END IF;
    COMMIT;
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('  Spatial-Metadaten nicht geprueft: ' || SQLERRM);
  END;

  -- ab 7a: das Schema urn:ordx:medium:1 (global, Eigentuemer ORDX)
  FOR x IN (SELECT schema_url
              FROM dba_xml_schemas
             WHERE schema_url = 'http://xmlns.ordx.local/medium-1.xsd') LOOP
    DBMS_XMLSCHEMA.deleteSchema(x.schema_url, DBMS_XMLSCHEMA.DELETE_CASCADE_FORCE);
    DBMS_OUTPUT.PUT_LINE('  deleteSchema ' || x.schema_url);
    l_anzahl := l_anzahl + 1;
  END LOOP;

  FOR u IN (SELECT username FROM dba_users WHERE username = 'ORDX') LOOP
    ddl('DROP USER ' || u.username || ' CASCADE');
  END LOOP;

  FOR d IN (SELECT directory_name
              FROM dba_directories
             WHERE directory_name IN ('ORD_DEMO_MEDIEN', 'ORD_DEMO_EXPORT')
                OR directory_name LIKE 'ORD\_DEMO\_RT\_%' ESCAPE '\'
             ORDER BY directory_name) LOOP
    ddl('DROP DIRECTORY ' || d.directory_name);
  END LOOP;

  FOR t IN (SELECT tablespace_name
              FROM dba_tablespaces
             WHERE tablespace_name = 'ORD_DEMO_DATA') LOOP
    ddl('DROP TABLESPACE ' || t.tablespace_name ||
        ' INCLUDING CONTENTS AND DATAFILES CASCADE CONSTRAINTS');
  END LOOP;

  IF l_anzahl = 0 THEN
    DBMS_OUTPUT.PUT_LINE('  nichts zu entfernen');
  END IF;
END;
/
