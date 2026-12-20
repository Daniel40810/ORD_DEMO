-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 12: Tablespace ORD_DEMO_DATA
-- Nimmt Tabellen und alle Medien-LOBs (SecureFiles) auf.
-- Ablage: per OMF, wenn db_create_file_dest gesetzt ist, sonst im Verzeichnis
-- der USERS-Datendatei dieser PDB.
-- Hinweis: COMPRESS/DEDUPLICATE fuer SecureFiles werden bewusst nicht
-- benutzt - sie erfordern die Option Advanced Compression.
-- ===========================================================================

PROMPT
PROMPT === 12 Tablespace ORD_DEMO_DATA ===
DECLARE
  c_optionen CONSTANT VARCHAR2(400) :=
    ' SIZE 100M REUSE AUTOEXTEND ON NEXT 50M MAXSIZE 4G' ||
    ' EXTENT MANAGEMENT LOCAL AUTOALLOCATE SEGMENT SPACE MANAGEMENT AUTO';
  l_omf    VARCHAR2(512);
  l_datei  VARCHAR2(600);
  l_pos    PLS_INTEGER;
BEGIN
  SELECT value INTO l_omf
    FROM v$parameter
   WHERE name = 'db_create_file_dest';

  IF l_omf IS NOT NULL THEN
    EXECUTE IMMEDIATE 'CREATE TABLESPACE ord_demo_data DATAFILE' ||
                      REPLACE(c_optionen, ' REUSE', '');
    DBMS_OUTPUT.PUT_LINE('  angelegt per OMF unter ' || l_omf);
  ELSE
    SELECT file_name INTO l_datei
      FROM dba_data_files
     WHERE tablespace_name = 'USERS'
       AND ROWNUM = 1;
    l_pos   := GREATEST(INSTR(l_datei, '\', -1), INSTR(l_datei, '/', -1));
    l_datei := SUBSTR(l_datei, 1, l_pos) || 'ORD_DEMO_DATA01.DBF';
    EXECUTE IMMEDIATE 'CREATE TABLESPACE ord_demo_data DATAFILE ''' || l_datei || '''' ||
                      c_optionen;
    DBMS_OUTPUT.PUT_LINE('  angelegt: ' || l_datei);
  END IF;
END;
/
