-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 11: Aufraeumen
-- Entfernt ORD_DEMO, ORDX, das Directory ORD_DEMO_MEDIEN und den Tablespace
-- ORD_DEMO_DATA, soweit vorhanden. Wird von install.sql (vor dem Neuanlegen)
-- und von deinstall.sql aufgerufen. Die Mediendateien auf der Platte bleiben.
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
  -- ORD_DEMO zuerst: es haengt an ORDX (Rechte), nicht umgekehrt
  FOR u IN (SELECT username
              FROM dba_users
             WHERE username IN ('ORD_DEMO', 'ORDX')
             ORDER BY DECODE(username, 'ORD_DEMO', 1, 2)) LOOP
    ddl('DROP USER ' || u.username || ' CASCADE');
  END LOOP;

  FOR d IN (SELECT directory_name
              FROM dba_directories
             WHERE directory_name = 'ORD_DEMO_MEDIEN') LOOP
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
