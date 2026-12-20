-- ===========================================================================
-- ORD_DEMO - Stufe 0b / Teil 1: Komponenten, OJVM, Parameter, Benutzer
-- Nur lesend. Als SYS AS SYSDBA im Container PDBORCL.
-- ===========================================================================

PROMPT
PROMPT === 1.1 Komponenten ===
SELECT comp_id, comp_name, version_full, status
  FROM dba_registry
 WHERE comp_id IN ('ORDIM', 'JAVAVM', 'CATJAVA', 'XML', 'XDB', 'CONTEXT', 'SDO')
 ORDER BY comp_id;

PROMPT
PROMPT === 1.2 OJVM: JDK-Version (Fehler hier ist unkritisch) ===
SELECT dbms_java.get_jdk_version() AS jdk_version FROM dual;

PROMPT
PROMPT === 1.3 OJVM: Java-Klassen fuer Bild, Ton und XML ===
-- Was hier fehlt, kann die Ersatz-Engine in der Datenbank nicht nutzen.
SELECT dbms_java.longname(object_name) AS klasse, status
  FROM dba_objects
 WHERE owner = 'SYS'
   AND object_type = 'JAVA CLASS'
   AND dbms_java.longname(object_name) IN (
         'javax/imageio/ImageIO',
         'javax/imageio/ImageReader',
         'java/awt/image/BufferedImage',
         'java/awt/Graphics2D',
         'java/awt/GraphicsEnvironment',
         'javax/sound/sampled/AudioSystem',
         'javax/xml/parsers/DocumentBuilderFactory')
 ORDER BY 1;

PROMPT
PROMPT === 1.4 Java-Objekte im Schema ORDSYS (Original-Implementierung) ===
SELECT object_type, COUNT(*) AS anzahl
  FROM dba_objects
 WHERE owner = 'ORDSYS'
   AND object_type LIKE 'JAVA%'
 GROUP BY object_type;

PROMPT
PROMPT === 1.5 Parameter (JSON-Typ, SecureFiles, Java-Pool) ===
SELECT name, value
  FROM v$parameter
 WHERE name IN ('compatible', 'db_securefile', 'max_string_size',
                'java_pool_size', 'java_jit_enabled')
 ORDER BY name;

SELECT parameter, value
  FROM nls_database_parameters
 WHERE parameter IN ('NLS_CHARACTERSET', 'NLS_NCHAR_CHARACTERSET')
 ORDER BY parameter;

PROMPT
PROMPT === 1.6 Benutzer rund um Multimedia (ORDX und ORD_DEMO sollen frei sein) ===
SELECT username, account_status, oracle_maintained, default_tablespace
  FROM dba_users
 WHERE username IN ('ORDSYS', 'ORDDATA', 'ORDPLUGINS', 'SI_INFORMTN_SCHEMA',
                    'MDSYS', 'CTXSYS', 'ORDX', 'ORD_DEMO')
 ORDER BY username;
