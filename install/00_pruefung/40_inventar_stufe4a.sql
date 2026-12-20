-- ===========================================================================
-- ORD_DEMO - Stufe 4a / Inventar: Signaturen, relationale Pakete, Schema
-- ordimage, Schreibprobe fuer den Exportordner
--
-- Grundlage fuer den Bau von Stufe 4a (Entscheidung 1): gebaut wird nach dem
-- Dictionary, nicht nach der Doku.
--
--   Teil A (SYS)       nur lesend: Methoden der fuenf Typen mit Parametern,
--                      Pakete ORD_IMAGE/ORD_AUDIO/ORD_VIDEO/ORD_DOC,
--                      Ausnahmen, Schema ordimage, Rechte, Directories
--   Teil B (SYS)       Quelltexte von Oracle (Typ- und Paketspezifikationen,
--                      ORDPLUGINS, XSD ordimage) nach doc/pruefung/lokal/ -
--                      wird nicht eingecheckt
--   Teil C (SYS)       Hilfs-Directory ORD_PROBE_EXPORT auf den Exportordner
--                      (READ, WRITE an ORD_DEMO), Hilfsprozedur
--                      ORDX.ORDX_PROBE_EXPORT (AUTHID CURRENT_USER),
--                      Schreibprobe als SYS
--   Teil D (ORD_DEMO)  Schreibprobe direkt und ueber ORDX mit den Rechten
--                      des Aufrufers - so wie export in Stufe 4a schreibt
--   Teil E (SYS)       Hilfsobjekte und Probedateien entfernen
--
-- Aendert sonst nichts. Abgefragt werden der Exportordner (Enter = Vorgabe),
-- beim Wechsel zu ORD_DEMO dessen Passwort, danach das von SYS.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/40_inventar_stufe4a.sql
-- Protokolle: doc/pruefung/stufe4a_inventar.txt (wird eingecheckt)
--             doc/pruefung/lokal/stufe4a_oracle_quellen.txt (nur lokal)
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 220
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE ON
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

ACCEPT ord_export CHAR DEFAULT 'C:\Users\Dan40810\Documents\NetBeansProjects\ORD_DEMO\export' -
       PROMPT 'Exportordner (Enter = ...\NetBeansProjects\ORD_DEMO\export): '

SET DEFINE OFF

SPOOL doc/pruefung/stufe4a_inventar.txt

PROMPT
PROMPT ORD_DEMO - Inventar Stufe 4a
PROMPT ============================
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

-- ===========================================================================
-- Teil A: nur lesend
-- ===========================================================================

PROMPT
PROMPT === A1 Methoden der fuenf Typen mit Parametern (DBA_METHOD_PARAMS) ===
PROMPT     ART: MEMBER mit dem Modus von SELF (IN = Funktion/liest, IN OUT = aendert) oder STATIC
COLUMN typ      FORMAT A9
COLUMN nr       FORMAT 99
COLUMN art      FORMAT A13
COLUMN signatur FORMAT A190 WORD_WRAPPED
BREAK ON typ SKIP 1
SELECT m.type_name AS typ,
       m.method_no AS nr,
       NVL((SELECT 'MEMBER ' || p.param_mode
              FROM dba_method_params p
             WHERE p.owner      = m.owner
               AND p.type_name  = m.type_name
               AND p.method_no  = m.method_no
               AND p.param_name = 'SELF'), 'STATIC') AS art,
       m.method_name || '(' ||
       (SELECT LISTAGG(p.param_name || ' ' || p.param_mode || ' ' ||
                       NVL2(p.param_type_owner, p.param_type_owner || '.', NULL) ||
                       p.param_type_name, ', ')
                 WITHIN GROUP (ORDER BY p.param_no)
          FROM dba_method_params p
         WHERE p.owner       = m.owner
           AND p.type_name   = m.type_name
           AND p.method_no   = m.method_no
           AND p.param_name <> 'SELF') || ')' ||
       (SELECT ' RETURN ' || NVL2(r.result_type_owner, r.result_type_owner || '.', NULL) ||
               r.result_type_name
          FROM dba_method_results r
         WHERE r.owner     = m.owner
           AND r.type_name = m.type_name
           AND r.method_no = m.method_no) AS signatur
  FROM dba_type_methods m
 WHERE m.owner = 'ORDSYS'
   AND m.type_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC')
 ORDER BY DECODE(m.type_name, 'ORDSOURCE', 1, 'ORDIMAGE', 2, 'ORDAUDIO', 3, 'ORDVIDEO', 4, 5),
          m.method_no;
CLEAR BREAKS

PROMPT
PROMPT === A2 Typmethoden in DBA_ARGUMENTS (Vorgabewerte: DEFAULT = Parameter hat einen) ===
SELECT package_name AS typ, COUNT(*) AS argumente
  FROM dba_arguments
 WHERE owner = 'ORDSYS'
   AND package_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC')
 GROUP BY package_name
 ORDER BY package_name;

COLUMN ueberl FORMAT A6
BREAK ON typ SKIP 1
SELECT a.package_name AS typ,
       NVL(a.overload, '-') AS ueberl,
       a.object_name || '(' ||
       LISTAGG(CASE
                 WHEN a.position > 0 AND a.argument_name IS NOT NULL THEN
                   a.argument_name || ' ' || a.in_out || ' ' ||
                   NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type) ||
                   CASE WHEN a.defaulted = 'Y' THEN ' DEFAULT' END
               END, ', ') WITHIN GROUP (ORDER BY a.position) || ')' ||
       MAX(CASE
             WHEN a.position = 0 THEN
               ' RETURN ' || NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type)
           END) AS signatur
  FROM dba_arguments a
 WHERE a.owner = 'ORDSYS'
   AND a.package_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC')
   AND a.data_level = 0
   AND a.object_name IN ('IMPORT', 'IMPORTFROM', 'EXPORT',
                         'OPENSOURCE', 'CLOSESOURCE', 'READFROMSOURCE', 'WRITETOSOURCE',
                         'TRIMSOURCE', 'GETPROPERTIES', 'GETSOURCEOBJECT',
                         'OPEN', 'CLOSE', 'READ', 'WRITE', 'TRIM',
                         'DELETELOCALCONTENT', 'GETCONTENTINTEMPLOB', 'GETSOURCEADDRESS',
                         'PROCESSCOMMAND', 'INIT', 'SETPROPERTIES')
 GROUP BY a.package_name, a.object_name, a.overload, a.subprogram_id
 ORDER BY DECODE(a.package_name, 'ORDSOURCE', 1, 'ORDIMAGE', 2, 'ORDAUDIO', 3, 'ORDVIDEO', 4, 5),
          a.subprogram_id;
CLEAR BREAKS

PROMPT
PROMPT === A3 Relationale Pakete ORD_IMAGE, ORD_AUDIO, ORD_VIDEO, ORD_DOC (DBA_ARGUMENTS) ===
COLUMN paket FORMAT A10
BREAK ON paket SKIP 1
SELECT a.package_name AS paket,
       NVL(a.overload, '-') AS ueberl,
       a.object_name || '(' ||
       LISTAGG(CASE
                 WHEN a.position > 0 AND a.argument_name IS NOT NULL THEN
                   a.argument_name || ' ' || a.in_out || ' ' ||
                   NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type) ||
                   CASE WHEN a.defaulted = 'Y' THEN ' DEFAULT' END
               END, ', ') WITHIN GROUP (ORDER BY a.position) || ')' ||
       MAX(CASE
             WHEN a.position = 0 THEN
               ' RETURN ' || NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type)
           END) AS signatur
  FROM dba_arguments a
 WHERE a.owner = 'ORDSYS'
   AND a.package_name IN ('ORD_IMAGE', 'ORD_AUDIO', 'ORD_VIDEO', 'ORD_DOC')
   AND a.data_level = 0
 GROUP BY a.package_name, a.object_name, a.overload, a.subprogram_id
 ORDER BY a.package_name, a.subprogram_id;
CLEAR BREAKS

PROMPT
PROMPT === A4 Ausnahmen der ORDSYS-Pakete (Deklarationen und EXCEPTION_INIT) ===
COLUMN zeile FORMAT A150
BREAK ON paket SKIP 1
COLUMN paket FORMAT A26
SELECT name AS paket,
       TRIM(REPLACE(REPLACE(text, CHR(10)), CHR(13))) AS zeile
  FROM dba_source
 WHERE owner = 'ORDSYS'
   AND type  = 'PACKAGE'
   AND name IN ('ORDSOURCEEXCEPTIONS', 'ORDIMAGEEXCEPTIONS', 'ORDAUDIOEXCEPTIONS',
                'ORDVIDEOEXCEPTIONS', 'ORDDOCEXCEPTIONS')
   AND (REGEXP_LIKE(text, '^\s*\w+\s+EXCEPTION', 'i')
        OR UPPER(text) LIKE '%EXCEPTION_INIT%')
 ORDER BY name, line;
CLEAR BREAKS

PROMPT
PROMPT === A5 Quelltexte: lesbar oder verschluesselt (wrapped)? ===
COLUMN eigner  FORMAT A10
COLUMN objekt  FORMAT A30
COLUMN objart  FORMAT A12
COLUMN wrapped FORMAT A7
SELECT owner AS eigner, name AS objekt, type AS objart, COUNT(*) AS zeilen,
       MAX(CASE WHEN line = 1 AND INSTR(LOWER(text), ' wrapped') > 0 THEN 'ja' ELSE 'nein' END) AS wrapped
  FROM dba_source
 WHERE (owner = 'ORDSYS'
        AND name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC',
                     'ORD_IMAGE', 'ORD_AUDIO', 'ORD_VIDEO', 'ORD_DOC',
                     'ORDSOURCEEXCEPTIONS', 'ORDIMAGEEXCEPTIONS', 'ORDAUDIOEXCEPTIONS',
                     'ORDVIDEOEXCEPTIONS', 'ORDDOCEXCEPTIONS'))
    OR owner = 'ORDPLUGINS'
 GROUP BY owner, name, type
 ORDER BY owner, name, type;

PROMPT
PROMPT === A6 Objekte in ORDPLUGINS (Oracles Quell- und Format-Plug-ins) ===
COLUMN object_name FORMAT A30
SELECT object_type, object_name, status
  FROM dba_objects
 WHERE owner = 'ORDPLUGINS'
 ORDER BY object_type, object_name;

PROMPT
PROMPT === A7 Schema ordimage in XML DB ===
COLUMN schema_url FORMAT A60
SELECT owner AS eigner, schema_url, local
  FROM dba_xml_schemas
 WHERE schema_url LIKE 'http://xmlns.oracle.com/ord/meta/%'
 ORDER BY schema_url, owner;

PROMPT
PROMPT --- A7a Elemente (ELTERN = naechstes umschliessendes Element) ---
COLUMN element FORMAT A32
COLUMN typ     FORMAT A32
COLUMN minocc  FORMAT A6
COLUMN maxocc  FORMAT A9
COLUMN eltern  FORMAT A32
SELECT x.element, x.typ, x.minocc, x.maxocc, x.eltern
  FROM (SELECT schema
          FROM dba_xml_schemas
         WHERE owner      = 'ORDSYS'
           AND schema_url = 'http://xmlns.oracle.com/ord/meta/ordimage'
           AND ROWNUM = 1) s,
       XMLTABLE(XMLNAMESPACES('http://www.w3.org/2001/XMLSchema' AS "xs"),
                'for $e in //xs:element[@name]
                 return <e n="{string($e/@name)}" t="{string($e/@type)}"
                           mi="{string($e/@minOccurs)}" ma="{string($e/@maxOccurs)}"
                           p="{string($e/ancestor::xs:element[@name][1]/@name)}"/>'
                PASSING s.schema
                COLUMNS element VARCHAR2(60) PATH '@n',
                        typ     VARCHAR2(60) PATH '@t',
                        minocc  VARCHAR2(10) PATH '@mi',
                        maxocc  VARCHAR2(10) PATH '@ma',
                        eltern  VARCHAR2(60) PATH '@p') x;

PROMPT
PROMPT --- A7b Aufzaehlungen (erlaubte Werte je Element bzw. Typ) ---
COLUMN einfachtyp FORMAT A32
COLUMN wert       FORMAT A40
SELECT x.element, x.einfachtyp, x.wert
  FROM (SELECT schema
          FROM dba_xml_schemas
         WHERE owner      = 'ORDSYS'
           AND schema_url = 'http://xmlns.oracle.com/ord/meta/ordimage'
           AND ROWNUM = 1) s,
       XMLTABLE(XMLNAMESPACES('http://www.w3.org/2001/XMLSchema' AS "xs"),
                'for $v in //xs:enumeration
                 return <v e="{string($v/ancestor::xs:element[@name][1]/@name)}"
                           s="{string($v/ancestor::xs:simpleType[@name][1]/@name)}"
                           w="{string($v/@value)}"/>'
                PASSING s.schema
                COLUMNS element    VARCHAR2(60)  PATH '@e',
                        einfachtyp VARCHAR2(60)  PATH '@s',
                        wert       VARCHAR2(100) PATH '@w') x;

PROMPT
PROMPT === A8 Rechte auf benoetigte SYS-Pakete (PUBLIC, ORDX, ORD_DEMO) ===
COLUMN grantee   FORMAT A12
COLUMN privilege FORMAT A10
SELECT table_name AS objekt, grantee, privilege
  FROM dba_tab_privs
 WHERE owner = 'SYS'
   AND table_name IN ('UTL_FILE', 'DBMS_LOB', 'DBMS_CRYPTO', 'UTL_RAW', 'UTL_HTTP',
                      'DBMS_XMLSCHEMA', 'DBMS_XMLDOM')
   AND grantee IN ('PUBLIC', 'ORDX', 'ORD_DEMO')
 ORDER BY table_name, grantee;

PROMPT
PROMPT === A9 Directories ORD* mit Rechten ===
COLUMN directory_name FORMAT A22
COLUMN directory_path FORMAT A70
COLUMN rechte         FORMAT A60
SELECT d.directory_name, d.directory_path,
       (SELECT LISTAGG(p.grantee || ':' || p.privilege, ', ')
                 WITHIN GROUP (ORDER BY p.grantee, p.privilege)
          FROM dba_tab_privs p
         WHERE p.owner      = 'SYS'
           AND p.table_name = d.directory_name) AS rechte
  FROM dba_directories d
 WHERE d.directory_name LIKE 'ORD%'
 ORDER BY d.directory_name;

PROMPT
PROMPT === A10 Stand ORDX und ORD_DEMO ===
COLUMN status FORMAT A8
SELECT owner AS eigner, object_type AS objart, status, COUNT(*) AS anzahl
  FROM dba_objects
 WHERE owner IN ('ORDX', 'ORD_DEMO')
 GROUP BY owner, object_type, status
 ORDER BY owner, object_type, status;

SELECT (SELECT COUNT(*) FROM ord_demo.ka_medium)   AS medien,
       (SELECT COUNT(*) FROM ord_demo.ka_sammlung) AS sammlungen,
       (SELECT COUNT(*) FROM ord_demo.ka_ort)      AS orte
  FROM dual;

-- ===========================================================================
-- Teil B: Quelltexte von Oracle - nur lokal
-- ===========================================================================

PROMPT
PROMPT === B Quelltexte nach doc/pruefung/lokal/stufe4a_oracle_quellen.txt (nicht eingecheckt) ===
SPOOL OFF
SPOOL doc/pruefung/lokal/stufe4a_oracle_quellen.txt

SET TERMOUT OFF
SET HEADING OFF
SET PAGESIZE 0
SET FEEDBACK OFF
SET LINESIZE 4000
SET LONG 2000000
SET LONGCHUNKSIZE 32767
COLUMN txt FORMAT A4000

PROMPT -- ORD_DEMO Stufe 4a: Quelltexte von Oracle aus der Datenbank - nur lokal, nicht weitergeben
PROMPT -- Nur lesbare (nicht verschluesselte) Spezifikationen und Ruempfe.

SELECT txt
  FROM (SELECT s.owner, s.name, s.type, 0 AS line,
               CHR(10) || '-- ===== ' || s.owner || '.' || s.name || ' (' || s.type || ') =====' AS txt
          FROM dba_source s
         WHERE s.line = 1
        UNION ALL
        SELECT s.owner, s.name, s.type, s.line,
               RTRIM(s.text, CHR(10) || CHR(13)) AS txt
          FROM dba_source s) q
 WHERE ((q.owner = 'ORDSYS'
         AND ((q.type IN ('TYPE', 'TYPE BODY')
               AND q.name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC'))
              OR (q.type IN ('PACKAGE', 'PACKAGE BODY')
                  AND q.name IN ('ORD_IMAGE', 'ORD_AUDIO', 'ORD_VIDEO', 'ORD_DOC',
                                 'ORDSOURCEEXCEPTIONS', 'ORDIMAGEEXCEPTIONS',
                                 'ORDAUDIOEXCEPTIONS', 'ORDVIDEOEXCEPTIONS',
                                 'ORDDOCEXCEPTIONS'))))
        OR q.owner = 'ORDPLUGINS')
   AND NOT EXISTS (SELECT 1
                     FROM dba_source w
                    WHERE w.owner = q.owner
                      AND w.name  = q.name
                      AND w.type  = q.type
                      AND w.line  = 1
                      AND INSTR(LOWER(w.text), ' wrapped') > 0)
 ORDER BY q.owner, q.name, q.type, q.line;

PROMPT
PROMPT -- ===== ORDSYS XML-Schema http://xmlns.oracle.com/ord/meta/ordimage =====
SELECT XMLSERIALIZE(DOCUMENT schema AS CLOB INDENT SIZE = 2) AS txt
  FROM dba_xml_schemas
 WHERE owner      = 'ORDSYS'
   AND schema_url = 'http://xmlns.oracle.com/ord/meta/ordimage'
   AND ROWNUM = 1;

SPOOL OFF
SET TERMOUT ON
SET HEADING ON
SET PAGESIZE 1000
SET FEEDBACK ON
SET LINESIZE 220
SPOOL doc/pruefung/stufe4a_inventar.txt APPEND
PROMPT (Teil B geschrieben)

-- ===========================================================================
-- Teil C: Hilfsobjekte und Schreibprobe als SYS
-- ===========================================================================

PROMPT
PROMPT === C1 Hilfs-Directory ORD_PROBE_EXPORT ===
SET DEFINE ON
CREATE OR REPLACE DIRECTORY ord_probe_export AS '&ord_export';
SET DEFINE OFF
GRANT READ, WRITE ON DIRECTORY ord_probe_export TO ord_demo;
SELECT directory_name, directory_path FROM dba_directories WHERE directory_name = 'ORD_PROBE_EXPORT';

PROMPT
PROMPT === C2 Hilfsprozedur ORDX.ORDX_PROBE_EXPORT (AUTHID CURRENT_USER, wie die ORDX-API) ===
CREATE OR REPLACE PROCEDURE ordx.ordx_probe_export(p_datei  IN  VARCHAR2,
                                                   p_bytes  IN  PLS_INTEGER,
                                                   p_laenge OUT NUMBER)
  AUTHID CURRENT_USER
IS
  l_datei UTL_FILE.FILE_TYPE;
  l_rest  PLS_INTEGER := p_bytes;
  l_teil  PLS_INTEGER;
  l_da    BOOLEAN;
  l_block BINARY_INTEGER;
BEGIN
  l_datei := UTL_FILE.FOPEN('ORD_PROBE_EXPORT', p_datei, 'wb', 32767);
  WHILE l_rest > 0 LOOP
    l_teil := LEAST(l_rest, 32000);
    UTL_FILE.PUT_RAW(l_datei, UTL_RAW.COPIES(HEXTORAW('4F'), l_teil), TRUE);
    l_rest := l_rest - l_teil;
  END LOOP;
  UTL_FILE.FCLOSE(l_datei);
  UTL_FILE.FGETATTR('ORD_PROBE_EXPORT', p_datei, l_da, p_laenge, l_block);
  IF NOT l_da THEN
    p_laenge := -1;
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    IF UTL_FILE.IS_OPEN(l_datei) THEN
      UTL_FILE.FCLOSE(l_datei);
    END IF;
    RAISE;
END ordx_probe_export;
/
SHOW ERRORS PROCEDURE ordx.ordx_probe_export
GRANT EXECUTE ON ordx.ordx_probe_export TO ord_demo;
SELECT object_name, status FROM dba_objects WHERE owner = 'ORDX' AND object_name = 'ORDX_PROBE_EXPORT';

PROMPT
PROMPT === C3 Schreibprobe als SYS (Windows-Rechte des Oracle-Dienstes) ===
DECLARE
  c_dir   CONSTANT VARCHAR2(30) := 'ORD_PROBE_EXPORT';
  c_datei CONSTANT VARCHAR2(60) := 'ord_probe_sys.bin';

  PROCEDURE melde(p_test VARCHAR2, p_ok BOOLEAN, p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('SYS', 9) || RPAD(p_test, 44) ||
                         RPAD(CASE WHEN p_ok IS NULL THEN 'INFO'
                                   WHEN p_ok THEN 'OK' ELSE 'FEHLER' END, 8) || p_text);
  END melde;

  PROCEDURE schreibe(p_inhalt RAW) IS
    l_f UTL_FILE.FILE_TYPE;
  BEGIN
    l_f := UTL_FILE.FOPEN(c_dir, c_datei, 'wb', 32767);
    UTL_FILE.PUT_RAW(l_f, p_inhalt, TRUE);
    UTL_FILE.FCLOSE(l_f);
  END schreibe;

  FUNCTION laenge RETURN NUMBER IS
    l_da    BOOLEAN;
    l_len   NUMBER;
    l_block BINARY_INTEGER;
  BEGIN
    UTL_FILE.FGETATTR(c_dir, c_datei, l_da, l_len, l_block);
    RETURN CASE WHEN l_da THEN l_len ELSE -1 END;
  END laenge;
BEGIN
  BEGIN
    schreibe(UTL_RAW.COPIES(HEXTORAW('53'), 64));
    melde('UTL_FILE schreiben (wb, 64 Byte)', laenge = 64, 'Laenge ' || laenge);
    schreibe(UTL_RAW.COPIES(HEXTORAW('54'), 16));
    melde('Ueberschreiben mit 16 Byte', laenge = 16, 'Laenge ' || laenge);
    UTL_FILE.FREMOVE(c_dir, c_datei);
    melde('Loeschen (FREMOVE)', laenge = -1, CASE WHEN laenge = -1 THEN 'entfernt' ELSE 'noch da' END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('Schreibprobe', FALSE, REPLACE(SQLERRM, CHR(10), ' '));
      melde('Hinweis', NULL, 'ORA-29283 = fehlendes Windows-Recht: icacls "<Exportordner>" /grant OracleHomeUser1:(OI)(CI)M');
  END;
END;
/

-- ===========================================================================
-- Teil D: als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Teil D: Anmeldung als ORD_DEMO ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
SELECT SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer FROM dual;

PROMPT
PROMPT === D1 Schreibprobe als ORD_DEMO: direkt, Rundreise ueber BFILE, ueber ORDX ===
DECLARE
  c_dir   CONSTANT VARCHAR2(30) := 'ORD_PROBE_EXPORT';
  c_datei CONSTANT VARCHAR2(60) := 'ord_probe_ord_demo.bin';
  l_hex     VARCHAR2(512);
  l_inhalt  RAW(256);
  l_bf      BFILE;
  l_zurueck RAW(256);
  l_len     NUMBER;
  l_blob    BLOB;

  PROCEDURE melde(p_test VARCHAR2, p_ok BOOLEAN, p_text VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('ORD_DEMO', 9) || RPAD(p_test, 44) ||
                         RPAD(CASE WHEN p_ok IS NULL THEN 'INFO'
                                   WHEN p_ok THEN 'OK' ELSE 'FEHLER' END, 8) || p_text);
  END melde;

  PROCEDURE schreibe(p_datei VARCHAR2, p_inhalt RAW) IS
    l_f UTL_FILE.FILE_TYPE;
  BEGIN
    l_f := UTL_FILE.FOPEN(c_dir, p_datei, 'wb', 32767);
    UTL_FILE.PUT_RAW(l_f, p_inhalt, TRUE);
    UTL_FILE.FCLOSE(l_f);
  END schreibe;

  FUNCTION laenge(p_datei VARCHAR2) RETURN NUMBER IS
    l_da    BOOLEAN;
    l_len   NUMBER;
    l_block BINARY_INTEGER;
  BEGIN
    UTL_FILE.FGETATTR(c_dir, p_datei, l_da, l_len, l_block);
    RETURN CASE WHEN l_da THEN l_len ELSE -1 END;
  END laenge;

  PROCEDURE schliesse(p_bf IN OUT NOCOPY BFILE) IS
  BEGIN
    IF DBMS_LOB.FILEISOPEN(p_bf) = 1 THEN
      DBMS_LOB.FILECLOSE(p_bf);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      NULL;
  END schliesse;
BEGIN
  -- Inhalt: die Bytes 00..FF, damit die Rundreise jedes Byte prueft
  FOR i IN 0 .. 255 LOOP
    l_hex := l_hex || TO_CHAR(i, 'FM0X');
  END LOOP;
  l_inhalt := HEXTORAW(l_hex);

  BEGIN
    schreibe(c_datei, l_inhalt);
    melde('UTL_FILE schreiben (wb, 256 Byte 00..FF)', laenge(c_datei) = 256, 'Laenge ' || laenge(c_datei));
  EXCEPTION
    WHEN OTHERS THEN
      melde('UTL_FILE schreiben', FALSE, REPLACE(SQLERRM, CHR(10), ' '));
  END;

  BEGIN
    l_bf := BFILENAME(c_dir, c_datei);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    l_zurueck := DBMS_LOB.SUBSTR(l_bf, 256, 1);
    DBMS_LOB.FILECLOSE(l_bf);
    melde('Rundreise: als BFILE zuruecklesen', l_zurueck = l_inhalt,
          'gelesen ' || UTL_RAW.LENGTH(l_zurueck) || ' Byte, ' ||
          CASE WHEN l_zurueck = l_inhalt THEN 'byte-gleich' ELSE 'ABWEICHUNG' END);
  EXCEPTION
    WHEN OTHERS THEN
      schliesse(l_bf);
      melde('Rundreise: als BFILE zuruecklesen', FALSE, REPLACE(SQLERRM, CHR(10), ' '));
  END;

  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    l_bf := BFILENAME(c_dir, c_datei);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADFROMFILE(l_blob, l_bf, DBMS_LOB.GETLENGTH(l_bf));
    DBMS_LOB.FILECLOSE(l_bf);
    melde('Rundreise: LOADFROMFILE in BLOB', DBMS_LOB.GETLENGTH(l_blob) = 256,
          DBMS_LOB.GETLENGTH(l_blob) || ' Byte');
    DBMS_LOB.FREETEMPORARY(l_blob);
  EXCEPTION
    WHEN OTHERS THEN
      schliesse(l_bf);
      melde('Rundreise: LOADFROMFILE in BLOB', FALSE, REPLACE(SQLERRM, CHR(10), ' '));
  END;

  BEGIN
    schreibe(c_datei, UTL_RAW.COPIES(HEXTORAW('54'), 16));
    melde('Ueberschreiben mit 16 Byte', laenge(c_datei) = 16, 'Laenge ' || laenge(c_datei));
    UTL_FILE.FREMOVE(c_dir, c_datei);
    melde('Loeschen (FREMOVE)', laenge(c_datei) = -1,
          CASE WHEN laenge(c_datei) = -1 THEN 'entfernt' ELSE 'noch da' END);
  EXCEPTION
    WHEN OTHERS THEN
      melde('Ueberschreiben/Loeschen', FALSE, REPLACE(SQLERRM, CHR(10), ' '));
  END;

  -- wie export in Stufe 4a: Code in ORDX (AUTHID CURRENT_USER), Rechte von ORD_DEMO,
  -- 100.000 Byte in Stuecken zu 32.000 Byte
  BEGIN
    ordx.ordx_probe_export('ord_probe_ordx.bin', 100000, l_len);
    melde('ueber ORDX (Aufruferrechte), 100.000 Byte', l_len = 100000, 'Laenge ' || l_len);
    UTL_FILE.FREMOVE(c_dir, 'ord_probe_ordx.bin');
    melde('ueber ORDX: Probedatei entfernt', laenge('ord_probe_ordx.bin') = -1, 'FREMOVE');
  EXCEPTION
    WHEN OTHERS THEN
      melde('ueber ORDX (Aufruferrechte)', FALSE, REPLACE(SQLERRM, CHR(10), ' '));
  END;

  -- Gegenprobe: ORD_DEMO_MEDIEN bleibt nur lesend
  BEGIN
    DECLARE
      l_f UTL_FILE.FILE_TYPE;
    BEGIN
      l_f := UTL_FILE.FOPEN('ORD_DEMO_MEDIEN', 'ord_probe_darf_nicht.bin', 'wb', 32767);
      UTL_FILE.FCLOSE(l_f);
      melde('Gegenprobe: ORD_DEMO_MEDIEN schreiben', FALSE, 'Schreiben war moeglich');
      UTL_FILE.FREMOVE('ORD_DEMO_MEDIEN', 'ord_probe_darf_nicht.bin');
    END;
  EXCEPTION
    WHEN OTHERS THEN
      melde('Gegenprobe: ORD_DEMO_MEDIEN schreiben', SQLCODE IN (-29289, -29283),
            'abgewiesen: ' || REPLACE(SQLERRM, CHR(10), ' '));
  END;
END;
/

-- ===========================================================================
-- Teil E: aufraeumen als SYS
-- ===========================================================================

PROMPT
PROMPT === Teil E: Anmeldung als SYS, Hilfsobjekte entfernen ===
CONNECT sys@pdborcl AS SYSDBA
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

DECLARE
  l_da    BOOLEAN;
  l_len   NUMBER;
  l_block BINARY_INTEGER;
BEGIN
  FOR d IN (SELECT 'ord_probe_sys.bin' AS datei FROM dual
            UNION ALL SELECT 'ord_probe_ord_demo.bin' FROM dual
            UNION ALL SELECT 'ord_probe_ordx.bin' FROM dual) LOOP
    BEGIN
      UTL_FILE.FGETATTR('ORD_PROBE_EXPORT', d.datei, l_da, l_len, l_block);
      IF l_da THEN
        UTL_FILE.FREMOVE('ORD_PROBE_EXPORT', d.datei);
        DBMS_OUTPUT.PUT_LINE('Probedatei entfernt: ' || d.datei);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('Probedatei ' || d.datei || ': ' || SQLERRM);
    END;
  END LOOP;
END;
/

DROP PROCEDURE ordx.ordx_probe_export;
DROP DIRECTORY ord_probe_export;
SELECT COUNT(*) AS reste
  FROM dba_objects
 WHERE (owner = 'ORDX' AND object_name = 'ORDX_PROBE_EXPORT')
    OR (object_type = 'DIRECTORY' AND object_name = 'ORD_PROBE_EXPORT');

PROMPT
PROMPT === Inventar Stufe 4a fertig ===
PROMPT Protokolle: doc/pruefung/stufe4a_inventar.txt, doc/pruefung/lokal/stufe4a_oracle_quellen.txt
SPOOL OFF
UNDEFINE ord_export
