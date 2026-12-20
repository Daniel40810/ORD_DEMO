-- ===========================================================================
-- ORD_DEMO - Stufe 0b / Teil 2: Inventar des Schemas ORDSYS
-- Nur lesend. Als SYS AS SYSDBA im Container PDBORCL.
-- ===========================================================================

PROMPT
PROMPT === 2.1 Kern-Typen: Attribute, Methoden, Body ===
SELECT t.type_name, t.typecode, t.attributes, t.methods,
       NVL((SELECT 'ja'
              FROM dba_objects o
             WHERE o.owner = 'ORDSYS'
               AND o.object_type = 'TYPE BODY'
               AND o.object_name = t.type_name), 'nein') AS body
  FROM dba_types t
 WHERE t.owner = 'ORDSYS'
   AND t.type_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC',
                       'ORDIMAGESIGNATURE', 'ORDDICOM',
                       'SI_STILLIMAGE', 'SI_COLOR', 'SI_AVERAGECOLOR',
                       'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR',
                       'SI_TEXTURE', 'SI_FEATURELIST')
 ORDER BY t.type_name;

PROMPT
PROMPT === 2.2 Alle Typ-Bodies in ORDSYS ===
SELECT object_name, status, last_ddl_time
  FROM dba_objects
 WHERE owner = 'ORDSYS'
   AND object_type = 'TYPE BODY'
 ORDER BY object_name;

PROMPT
PROMPT === 2.3 Typen nach Namensgruppe (woraus bestehen die 446 Typen?) ===
SELECT gruppe, COUNT(*) AS anzahl
  FROM (SELECT CASE
                 WHEN type_name LIKE 'SI\_%' ESCAPE '\' THEN 'SI_*     SQL/MM Still Image'
                 WHEN type_name LIKE 'ORDDCM%'           THEN 'ORDDCM*  DICOM'
                 WHEN type_name LIKE 'ORD%'              THEN 'ORD*     Multimedia'
                 WHEN type_name LIKE 'SYS%'              THEN 'SYS*     systemgeneriert'
                 ELSE 'sonstige'
               END AS gruppe
          FROM dba_types
         WHERE owner = 'ORDSYS')
 GROUP BY gruppe
 ORDER BY anzahl DESC;

PROMPT
PROMPT === 2.4 Attribute der Kern-Typen (Reihenfolge fuer Stufe 1) ===
SELECT type_name, attr_no, attr_name, attr_type_owner, attr_type_name,
       length, precision, scale
  FROM dba_type_attrs
 WHERE owner = 'ORDSYS'
   AND type_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC',
                     'SI_STILLIMAGE', 'SI_COLOR', 'SI_AVERAGECOLOR',
                     'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR',
                     'SI_TEXTURE', 'SI_FEATURELIST')
 ORDER BY type_name, attr_no;

PROMPT
PROMPT === 2.5 Anzahl Methoden je Kern-Typ ===
SELECT type_name, method_type, COUNT(*) AS anzahl
  FROM dba_type_methods
 WHERE owner = 'ORDSYS'
   AND type_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC',
                     'SI_STILLIMAGE', 'SI_COLOR', 'SI_AVERAGECOLOR',
                     'SI_COLORHISTOGRAM', 'SI_POSITIONALCOLOR',
                     'SI_TEXTURE', 'SI_FEATURELIST')
 GROUP BY type_name, method_type
 ORDER BY type_name, method_type;

PROMPT
PROMPT === 2.6 Methoden von ORDImage (vollstaendige API) ===
SELECT method_no, method_name, method_type, parameters, results,
       final, instantiable, overriding, inherited
  FROM dba_type_methods
 WHERE owner = 'ORDSYS'
   AND type_name = 'ORDIMAGE'
 ORDER BY method_no;

PROMPT
PROMPT === 2.7 Packages, Funktionen, Prozeduren ===
SELECT o.object_type, o.object_name, o.status,
       CASE WHEN o.object_type = 'PACKAGE' THEN
         NVL((SELECT 'ja'
                FROM dba_objects b
               WHERE b.owner = 'ORDSYS'
                 AND b.object_type = 'PACKAGE BODY'
                 AND b.object_name = o.object_name), 'nein')
       END AS body
  FROM dba_objects o
 WHERE o.owner = 'ORDSYS'
   AND o.object_type IN ('PACKAGE', 'FUNCTION', 'PROCEDURE')
 ORDER BY o.object_type, o.object_name;

PROMPT
PROMPT === 2.8 Tabellen, Views, Indizes, Libraries ===
SELECT object_type, object_name, status
  FROM dba_objects
 WHERE owner = 'ORDSYS'
   AND object_type IN ('TABLE', 'VIEW', 'INDEX', 'LIBRARY')
 ORDER BY object_type, object_name;

SELECT library_name, file_spec, dynamic, status
  FROM dba_libraries
 WHERE owner = 'ORDSYS'
 ORDER BY library_name;

PROMPT
PROMPT === 2.9 SQL/MM-Informationsschema: Views (Inhalt siehe 04) ===
-- Keine Public-Synonyme vorhanden: Zugriff nur mit Praefix ORDSYS.
SELECT owner, view_name
  FROM dba_views
 WHERE owner IN ('ORDSYS', 'SI_INFORMTN_SCHEMA')
 ORDER BY owner, view_name;

PROMPT
PROMPT === 2.10 Rechte von PUBLIC an ORDSYS-Objekten ===
SELECT o.object_type, p.privilege, COUNT(*) AS anzahl
  FROM dba_tab_privs p
  JOIN dba_objects o
    ON o.owner = p.owner
   AND o.object_name = p.table_name
   AND o.object_type NOT LIKE '% BODY'
 WHERE p.owner = 'ORDSYS'
   AND p.grantee = 'PUBLIC'
 GROUP BY o.object_type, p.privilege
 ORDER BY o.object_type, p.privilege;

SELECT COUNT(*) AS public_synonyme_auf_ordsys
  FROM dba_synonyms
 WHERE owner = 'PUBLIC'
   AND table_owner = 'ORDSYS';
