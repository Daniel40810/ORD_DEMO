-- ===========================================================================
-- ORD_DEMO - Stufe 7 / Inventar: Metadaten, Oracle Text, Spatial
--
-- Grundlage fuer den Bau von Stufe 7 (Entscheidungen 2, 7, 9, 10 und 11).
-- Was nur diese Datenbank beantwortet:
--
--   Teil A (SYS)       nur lesend: Zeichensatz, Komponenten, die XML-Schemata
--                      von ORDSYS in XML DB. Die vier Schemata ord/meta/...
--                      landen als Dateien in doc/pruefung/lokal/stufe7_ord*.xsd
--                      - die Vorlage fuer die Engine; Quelltext von Oracle,
--                      deshalb nur lokal (nicht eingecheckt)
--   Teil B (SYS)       Oracle Text: Version, Objekte, Rolle CTXAPP, Typen von
--                      CTX_DOC. Gibt ORD_DEMO die Rolle CTXAPP
--                      (Entscheidung 11; sie bleibt)
--   Teil C (SYS)       registriert ein Test-Schema urn:ordx:inventar7:1
--                      global mit Eigentuemer ORDX - so soll spaeter das
--                      Schema fuer comments liegen (Entscheidung 7)
--   Teil D (ORD_DEMO)  getMetadata und putMetadata von ORDSYS einmal rufen;
--                      XMLType-Spalten an die Schemata von ORDSYS und an das
--                      Test-Schema binden, gueltige und ungueltige Dokumente,
--                      XMLSequenceType
--   Teil E (ORD_DEMO)  Oracle Text: deutscher Lexer, AUTO_FILTER an HTML,
--                      RTF, PDF, CSV, XML und GPX des Archivs,
--                      Spracherkennung, Index mit Komposita, Stamm und Pfaden,
--                      CTX_DDL aus einer gespeicherten Prozedur
--   Teil F (ORD_DEMO)  Spatial: Metadaten, Index, Abstand, Umkreis,
--                      naechste Orte, Linie
--   Teil G (ORD_DEMO)  OJVM: XML-Parser, XPath, StAX und Transformer
--   Teil H (SYS)       Aufraeumen: das Test-Schema entfernen
--
-- Legt in ORD_DEMO Testobjekte INVENTAR7_... an und entfernt sie am Ende
-- wieder. Bleibend aendert es nur eines: ORD_DEMO hat danach die Rolle CTXAPP.
-- ORDX und das Kuestenarchiv bleiben unberuehrt.
--
-- Status: OK = geht, WIRFT = Ausnahme (mit Nummer). Beides ist eine Antwort,
-- kein Fehler des Skripts.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/44_inventar_stufe7.sql
-- SQL*Plus fragt zweimal nach einem Passwort: fuer ORD_DEMO (Teil D) und am
-- Ende noch einmal fuer SYS (Teil H).
-- Protokoll: doc/pruefung/stufe7_inventar.txt, dazu die vier Schemata als
-- doc/pruefung/lokal/stufe7_ordimage.xsd, stufe7_ordexif.xsd, stufe7_ordiptc.xsd,
-- stufe7_ordxmp.xsd (nicht eingecheckt)
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET TIMING OFF
SET LINESIZE 220
SET PAGESIZE 1000
SET LONG 4000
SET LONGCHUNKSIZE 200
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe7_inventar.txt

PROMPT
PROMPT ORD_DEMO - Inventar Stufe 7
PROMPT ===========================
COLUMN container FORMAT A12
COLUMN benutzer  FORMAT A12
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

-- ===========================================================================
-- Teil A: Zeichensatz, Komponenten, XML-Schemata von ORDSYS (nur lesend)
-- ===========================================================================

PROMPT
PROMPT === A1 Zeichensatz und Komponenten ===
COLUMN parameter FORMAT A28
COLUMN wert      FORMAT A40
SELECT parameter, value AS wert
  FROM nls_database_parameters
 WHERE parameter IN ('NLS_CHARACTERSET', 'NLS_NCHAR_CHARACTERSET', 'NLS_LANGUAGE', 'NLS_TERRITORY')
 ORDER BY parameter;

COLUMN komponente FORMAT A40
COLUMN version    FORMAT A14
COLUMN status     FORMAT A10
SELECT comp_name AS komponente, version, status
  FROM dba_registry
 WHERE comp_id IN ('XDB', 'CONTEXT', 'SDO', 'JAVAVM', 'ORDIM', 'XML')
 ORDER BY comp_id;

PROMPT
PROMPT === A2 XML-Schemata von ORDSYS in XML DB ===
COLUMN schema_url FORMAT A62
COLUMN lokal      FORMAT A5
COLUMN binaer     FORMAT A6
COLUMN hierarchie FORMAT A10
COLUMN zeichen    FORMAT 99999999
SELECT s.schema_url,
       s.local     AS lokal,
       s.binary    AS binaer,
       s.hier_type AS hierarchie,
       DBMS_LOB.GETLENGTH(XMLSERIALIZE(DOCUMENT s.schema AS CLOB)) AS zeichen
  FROM dba_xml_schemas s
 WHERE s.owner = 'ORDSYS'
 ORDER BY s.schema_url;

PROMPT
PROMPT === A3 Die vier Schemata ord/meta: Zielnamensraum, Wurzeln, Umfang ===
COLUMN schema    FORMAT A10
COLUMN ziel      FORMAT A42
COLUMN wurzeln   FORMAT A60 WORD_WRAPPED
COLUMN elemente  FORMAT 9999
COLUMN beliebig  FORMAT 9999
COLUMN importe   FORMAT A40 WORD_WRAPPED
SELECT SUBSTR(s.schema_url, 32) AS schema,
       x.ziel, x.wurzeln, x.elemente, x.beliebig, x.importe
  FROM dba_xml_schemas s,
       XMLTABLE(XMLNAMESPACES('http://www.w3.org/2001/XMLSchema' AS "xs"),
                '/xs:schema' PASSING s.schema
                COLUMNS ziel     VARCHAR2(100) PATH '@targetNamespace',
                        wurzeln  VARCHAR2(400) PATH 'fn:string-join(xs:element/@name, " ")',
                        elemente NUMBER        PATH 'fn:count(//xs:element[@name])',
                        beliebig NUMBER        PATH 'fn:count(//xs:any)',
                        importe  VARCHAR2(400) PATH 'fn:string-join(xs:import/@namespace, " ")') x
 WHERE s.owner = 'ORDSYS'
   AND s.schema_url IN ('http://xmlns.oracle.com/ord/meta/ordimage', 'http://xmlns.oracle.com/ord/meta/exif',
                        'http://xmlns.oracle.com/ord/meta/iptc', 'http://xmlns.oracle.com/ord/meta/xmp')
 ORDER BY s.schema_url;

PROMPT
PROMPT === A4 Elemente unter den Wurzeln (zwei Ebenen) ===
COLUMN schema  FORMAT A10
COLUMN element FORMAT A40
COLUMN typ     FORMAT A36
COLUMN minocc  FORMAT A6
COLUMN maxocc  FORMAT A9
COLUMN eltern  FORMAT A30
SELECT SUBSTR(s.schema_url, 32) AS schema, x.element, x.typ, x.minocc, x.maxocc, x.eltern
  FROM dba_xml_schemas s,
       XMLTABLE(XMLNAMESPACES('http://www.w3.org/2001/XMLSchema' AS "xs"),
                'for $e in //xs:element[@name]
                 let $p := $e/ancestor::xs:element[@name][1]
                 where fn:count($e/ancestor::xs:element[@name]) <= 1
                 return <e n="{fn:string($e/@name)}" t="{fn:string($e/@type)}"
                           mi="{fn:string($e/@minOccurs)}" ma="{fn:string($e/@maxOccurs)}"
                           p="{fn:string($p/@name)}"/>'
                PASSING s.schema
                COLUMNS element VARCHAR2(60) PATH '@n',
                        typ     VARCHAR2(60) PATH '@t',
                        minocc  VARCHAR2(10) PATH '@mi',
                        maxocc  VARCHAR2(10) PATH '@ma',
                        eltern  VARCHAR2(60) PATH '@p') x
 WHERE s.owner = 'ORDSYS'
   AND s.schema_url IN ('http://xmlns.oracle.com/ord/meta/iptc', 'http://xmlns.oracle.com/ord/meta/xmp')
 ORDER BY s.schema_url, x.eltern NULLS FIRST, x.element;

PROMPT
PROMPT --- A4a EXIF: Verzeichnisse (Kinder der Wurzel) und je Verzeichnis die Zahl der Felder
COLUMN verzeichnis FORMAT A30
COLUMN felder      FORMAT 9999
SELECT x.verzeichnis, x.felder
  FROM dba_xml_schemas s,
       XMLTABLE(XMLNAMESPACES('http://www.w3.org/2001/XMLSchema' AS "xs"),
                'for $e in //xs:element[@name]
                 where fn:count($e/ancestor::xs:element[@name]) = 1
                 return <e n="{fn:string($e/@name)}" f="{fn:count($e//xs:element)}"/>'
                PASSING s.schema
                COLUMNS verzeichnis VARCHAR2(60) PATH '@n',
                        felder      NUMBER       PATH '@f') x
 WHERE s.owner = 'ORDSYS'
   AND s.schema_url = 'http://xmlns.oracle.com/ord/meta/exif';

PROMPT
PROMPT === A5 Die vier Schemata als Dateien (doc/pruefung/lokal/stufe7_ord*.xsd) ===
SPOOL OFF
SET TERMOUT OFF
SET HEADING OFF
SET FEEDBACK OFF
SET PAGESIZE 0
SET LINESIZE 32767
SET LONG 20000000
SET LONGCHUNKSIZE 32767

SPOOL doc/pruefung/lokal/stufe7_ordimage.xsd
SELECT XMLSERIALIZE(DOCUMENT s.schema AS CLOB INDENT SIZE = 2)
  FROM dba_xml_schemas s
 WHERE s.owner = 'ORDSYS' AND s.schema_url = 'http://xmlns.oracle.com/ord/meta/ordimage';
SPOOL OFF

SPOOL doc/pruefung/lokal/stufe7_ordexif.xsd
SELECT XMLSERIALIZE(DOCUMENT s.schema AS CLOB INDENT SIZE = 2)
  FROM dba_xml_schemas s
 WHERE s.owner = 'ORDSYS' AND s.schema_url = 'http://xmlns.oracle.com/ord/meta/exif';
SPOOL OFF

SPOOL doc/pruefung/lokal/stufe7_ordiptc.xsd
SELECT XMLSERIALIZE(DOCUMENT s.schema AS CLOB INDENT SIZE = 2)
  FROM dba_xml_schemas s
 WHERE s.owner = 'ORDSYS' AND s.schema_url = 'http://xmlns.oracle.com/ord/meta/iptc';
SPOOL OFF

SPOOL doc/pruefung/lokal/stufe7_ordxmp.xsd
SELECT XMLSERIALIZE(DOCUMENT s.schema AS CLOB INDENT SIZE = 2)
  FROM dba_xml_schemas s
 WHERE s.owner = 'ORDSYS' AND s.schema_url = 'http://xmlns.oracle.com/ord/meta/xmp';
SPOOL OFF

SET TERMOUT ON
SET HEADING ON
SET FEEDBACK ON
SET PAGESIZE 1000
SET LINESIZE 220
SET LONG 4000
SET LONGCHUNKSIZE 200
SPOOL doc/pruefung/stufe7_inventar.txt APPEND
PROMPT geschrieben: lokal/stufe7_ordimage.xsd, stufe7_ordexif.xsd, stufe7_ordiptc.xsd, stufe7_ordxmp.xsd

PROMPT
PROMPT === A6 getMetadata und putMetadata in ORDSYS (DBA_ARGUMENTS) ===
COLUMN paket     FORMAT A12
COLUMN methode   FORMAT A12
COLUMN ueberl    FORMAT A6
COLUMN signatur  FORMAT A150 WORD_WRAPPED
SELECT NVL(a.package_name, '-') AS paket,
       a.object_name AS methode,
       NVL(a.overload, '-') AS ueberl,
       LISTAGG(CASE WHEN a.position = 0 THEN 'RETURN ' ELSE a.argument_name || ' ' || a.in_out || ' ' END ||
               NVL2(a.type_name, a.type_owner || '.' || a.type_name, a.data_type) ||
               CASE WHEN a.defaulted = 'Y' THEN ' DEFAULT' END, ', ')
         WITHIN GROUP (ORDER BY a.position) AS signatur
  FROM dba_arguments a
 WHERE a.owner = 'ORDSYS'
   AND a.object_name IN ('GETMETADATA', 'PUTMETADATA')
   AND a.data_level = 0
 GROUP BY a.package_name, a.object_name, a.overload
 ORDER BY 1, 2, 3;

-- ===========================================================================
-- Teil B: Oracle Text (lesend; am Ende die Rolle CTXAPP fuer ORD_DEMO)
-- ===========================================================================

PROMPT
PROMPT === B1 Version von Oracle Text ===
SELECT ver_dict, ver_code FROM ctxsys.ctx_version;

PROMPT
PROMPT === B2 Was die Rolle CTXAPP darf ===
COLUMN objekt  FORMAT A30
COLUMN recht   FORMAT A12
SELECT p.table_name AS objekt, p.privilege AS recht
  FROM dba_tab_privs p
 WHERE p.grantee = 'CTXAPP'
 ORDER BY 1, 2;
COLUMN recht FORMAT A40
SELECT privilege AS recht FROM dba_sys_privs WHERE grantee = 'CTXAPP' ORDER BY 1;

PROMPT
PROMPT === B3 Rechte von ORD_DEMO an CTXSYS, MDSYS, XDB und Rollen (vorher) ===
COLUMN eigner FORMAT A10
SELECT p.owner AS eigner, p.table_name AS objekt, p.privilege AS recht
  FROM dba_tab_privs p
 WHERE p.grantee = 'ORD_DEMO'
   AND p.owner IN ('CTXSYS', 'MDSYS', 'XDB', 'SYS')
 ORDER BY 1, 2, 3;
COLUMN rolle FORMAT A30
SELECT granted_role AS rolle, default_role FROM dba_role_privs WHERE grantee = 'ORD_DEMO' ORDER BY 1;

PROMPT
PROMPT === B4 Bausteine von Oracle Text (CTX_OBJECTS) ===
COLUMN klasse FORMAT A16
COLUMN name   FORMAT A30
COLUMN beschreibung FORMAT A80 WORD_WRAPPED
SELECT obj_class AS klasse, obj_name AS name, obj_description AS beschreibung
  FROM ctxsys.ctx_objects
 WHERE obj_class IN ('LEXER', 'FILTER', 'SECTION_GROUP', 'DATASTORE', 'WORDLIST', 'STORAGE')
 ORDER BY 1, 2;

PROMPT
PROMPT === B5 Typen von CTX_DOC fuer die Spracherkennung (DBA_PLSQL_TYPE_ATTRS) ===
COLUMN typ      FORMAT A26
COLUMN attribut FORMAT A26
COLUMN datentyp FORMAT A30
SELECT c.type_name AS typ, c.coll_type AS attribut, c.elem_type_name AS datentyp
  FROM dba_plsql_coll_types c
 WHERE c.owner = 'CTXSYS' AND c.package_name = 'CTX_DOC'
   AND c.type_name LIKE 'LANGUAGE%'
 ORDER BY 1;
SELECT a.type_name AS typ, a.attr_name AS attribut,
       a.attr_type_name || NVL2(a.length, '(' || a.length || ')', NULL) AS datentyp
  FROM dba_plsql_type_attrs a
 WHERE a.owner = 'CTXSYS' AND a.package_name = 'CTX_DOC'
   AND a.type_name LIKE 'LANGUAGE%'
 ORDER BY a.type_name, a.attr_no;

PROMPT
PROMPT === B6 POLICY_LANGUAGES und POLICY_FILTER in CTX_DOC (DBA_ARGUMENTS) ===
SELECT a.object_name AS methode,
       NVL(a.overload, '-') AS ueberl,
       LISTAGG(a.argument_name || ' ' || a.in_out || ' ' ||
               NVL2(a.type_name, a.type_owner || '.' || NVL2(a.type_subname, a.type_name || '.' || a.type_subname,
                                                              a.type_name), a.data_type), ', ')
         WITHIN GROUP (ORDER BY a.position) AS signatur
  FROM dba_arguments a
 WHERE a.owner = 'CTXSYS' AND a.package_name = 'CTX_DOC'
   AND a.object_name IN ('POLICY_LANGUAGES', 'POLICY_FILTER')
   AND a.data_level = 0
 GROUP BY a.object_name, a.overload
 ORDER BY 1, 2;

PROMPT
PROMPT === B7 Voreinstellungen von Oracle Text (CTX_PARAMETERS) ===
COLUMN parameter FORMAT A30
COLUMN wert      FORMAT A50
SELECT par_name AS parameter, par_value AS wert FROM ctxsys.ctx_parameters ORDER BY 1;

PROMPT
PROMPT === B8 ORD_DEMO bekommt die Rolle CTXAPP (Entscheidung 11, bleibt) ===
GRANT CTXAPP TO ord_demo;
SELECT granted_role AS rolle, default_role FROM dba_role_privs WHERE grantee = 'ORD_DEMO' ORDER BY 1;

-- ===========================================================================
-- Teil C: Test-Schema global mit Eigentuemer ORDX
-- ===========================================================================

PROMPT
PROMPT === C1 urn:ordx:inventar7:1 registrieren (global, Eigentuemer ORDX, binaeres XML) ===
DECLARE
  l_xsd CONSTANT VARCHAR2(4000) :=
    '<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema" targetNamespace="urn:ordx:inventar7:1" ' ||
    'xmlns="urn:ordx:inventar7:1" elementFormDefault="qualified">' ||
    '<xs:element name="medium"><xs:complexType><xs:sequence>' ||
    '<xs:element name="format" type="xs:string"/>' ||
    '<xs:element name="feld" minOccurs="0" maxOccurs="unbounded"><xs:complexType><xs:simpleContent>' ||
    '<xs:extension base="xs:string"><xs:attribute name="name" type="xs:string" use="required"/>' ||
    '</xs:extension></xs:simpleContent></xs:complexType></xs:element>' ||
    '</xs:sequence><xs:attribute name="version" type="xs:string"/></xs:complexType></xs:element>' ||
    '</xs:schema>';
  PROCEDURE versuch(p_url VARCHAR2, p_owner VARCHAR2) IS
  BEGIN
    DBMS_XMLSCHEMA.registerSchema(schemaurl => p_url,
                                  schemadoc => XMLTYPE(REPLACE(l_xsd, 'inventar7:1', SUBSTR(p_url, 10))),
                                  local     => FALSE,
                                  gentypes  => FALSE,
                                  gentables => FALSE,
                                  owner     => p_owner,
                                  options   => DBMS_XMLSCHEMA.REGISTER_BINARYXML);
    DBMS_OUTPUT.PUT_LINE(RPAD(p_url, 30) || RPAD(NVL(p_owner, 'SYS'), 8) || 'OK');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_url, 30) || RPAD(NVL(p_owner, 'SYS'), 8) || 'WIRFT  ' ||
                           SUBSTR(REGEXP_REPLACE(SQLERRM, '\s+', ' '), 1, 300));
  END versuch;
BEGIN
  versuch('urn:ordx:inventar7:1', 'ORDX');
  -- zum Vergleich: dasselbe mit Eigentuemer SYS
  versuch('urn:ordx:inventar7:2', NULL);
END;
/
COLUMN eigner FORMAT A10
SELECT owner AS eigner, schema_url, local AS lokal, binary AS binaer
  FROM dba_xml_schemas
 WHERE schema_url LIKE 'urn:ordx:%'
 ORDER BY schema_url;

-- ===========================================================================
-- Ab hier als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Anmeldung als ORD_DEMO (Passwort) ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer
  FROM dual;
COLUMN rolle FORMAT A30
SELECT role AS rolle FROM session_roles ORDER BY 1;

PROMPT
PROMPT --- Hilfspaket fuer die Proben (wird am Ende entfernt)
CREATE OR REPLACE PACKAGE inventar7 AUTHID CURRENT_USER AS
  -- ein Stueck PL/SQL; es setzt "info" und darf werfen
  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2);
  -- eine Anweisung (DDL oder DML)
  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2);
  PROCEDURE kopf;
  PROCEDURE summe(p_teil VARCHAR2);
END inventar7;
/
CREATE OR REPLACE PACKAGE BODY inventar7 AS
  g_ok    PLS_INTEGER := 0;
  g_wirft PLS_INTEGER := 0;

  PROCEDURE zeile(p_bereich VARCHAR2, p_test VARCHAR2, p_status VARCHAR2, p_info VARCHAR2) IS
  BEGIN
    IF p_status = 'OK' THEN
      g_ok := g_ok + 1;
    ELSE
      g_wirft := g_wirft + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, GREATEST(60, LENGTH(p_test) + 1)) || RPAD(p_status, 7) ||
                         SUBSTR(REGEXP_REPLACE(NVL(p_info, '-'), '\s+', ' '), 1, 900));
  END zeile;

  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2) IS
    l_info VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DECLARE info VARCHAR2(32767) := ''ok''; ' || p_decl ||
                      ' BEGIN ' || p_code || ' :1 := SUBSTR(info, 1, 4000); END;'
      USING OUT l_info;
    zeile(p_bereich, p_test, 'OK', l_info);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', 'SQLCODE ' || SQLCODE || ' ' || SQLERRM);
  END probe;

  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    zeile(p_bereich, p_test, 'OK', CASE WHEN SQL%ROWCOUNT > 0 THEN SQL%ROWCOUNT || ' Zeilen' END);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', 'SQLCODE ' || SQLCODE || ' ' || SQLERRM);
  END ddl;

  PROCEDURE kopf IS
  BEGIN
    g_ok    := 0;
    g_wirft := 0;
    DBMS_OUTPUT.PUT_LINE(RPAD('BEREICH', 10) || RPAD('PROBE', 60) || RPAD('STATUS', 7) || 'MELDUNG');
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 200, '-'));
  END kopf;

  PROCEDURE summe(p_teil VARCHAR2) IS
  BEGIN
    DBMS_OUTPUT.PUT_LINE(RPAD('-', 200, '-'));
    DBMS_OUTPUT.PUT_LINE(p_teil || ': ' || (g_ok + g_wirft) || ' Proben   OK: ' || g_ok || '   WIRFT: ' || g_wirft);
  END summe;
END inventar7;
/
SHOW ERRORS

-- ===========================================================================
-- Teil D: ORDSYS-Methoden und XML
-- ===========================================================================

PROMPT
PROMPT === D1 getMetadata und putMetadata von ORDSYS an B01 (erwartet: WIRFT) ===
DECLARE
  c_bild CONSTANT VARCHAR2(400) :=
    'SELECT kb.bild.source.localData INTO b FROM ka_bild kb JOIN ka_medium km ON km.medium_id = kb.medium_id ' ||
    'WHERE km.kennung = ''B01''; ';
  c_obj  CONSTANT VARCHAR2(600) :=
    'SELECT kb.bild INTO o FROM ka_bild kb JOIN ka_medium km ON km.medium_id = kb.medium_id ' ||
    'WHERE km.kennung = ''B01''; DBMS_LOB.CREATETEMPORARY(t, TRUE); ' ||
    'DBMS_LOB.COPY(t, o.source.localData, DBMS_LOB.GETLENGTH(o.source.localData)); o.source.localData := t; ';
  c_xmp  CONSTANT VARCHAR2(800) :=
    'x := XMLTYPE(''<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">' ||
    '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/">' ||
    '<rdf:Description><dc:rights><rdf:Alt><rdf:li xml:lang="x-default">Kuestenarchiv</rdf:li></rdf:Alt>' ||
    '</dc:rights></rdf:Description></rdf:RDF></xmpMetadata>''); ';
BEGIN
  inventar7.kopf;
  inventar7.probe('ORDSYS', 'ORD_IMAGE.getMetadata(BLOB, ALL)', 'b BLOB; m SYS.XMLSequenceType;',
                  c_bild || 'm := ORDSYS.ORD_IMAGE.getMetadata(b, ''ALL''); info := m.COUNT || '' Dokumente'';');
  inventar7.probe('ORDSYS', 'ORD_IMAGE.getMetadata(BLOB, EXIF)', 'b BLOB; m SYS.XMLSequenceType;',
                  c_bild || 'm := ORDSYS.ORD_IMAGE.getMetadata(b, ''EXIF''); info := m.COUNT || '' Dokumente'';');
  inventar7.probe('ORDSYS', 'ORD_IMAGE.getMetadata(BFILE, ALL)', 'f BFILE; m SYS.XMLSequenceType;',
                  'f := BFILENAME(''ORD_DEMO_MEDIEN'', ''bilder/b01_leuchtturm_westerhever_morgen.jpg''); ' ||
                  'm := ORDSYS.ORD_IMAGE.getMetadata(f, ''ALL''); info := m.COUNT || '' Dokumente'';');
  inventar7.probe('ORDSYS', 'ORD_IMAGE.putMetadata(BLOB, dest, XMP)', 'b BLOB; d BLOB; x XMLTYPE;',
                  c_bild || c_xmp || 'DBMS_LOB.CREATETEMPORARY(d, TRUE); ' ||
                  'ORDSYS.ORD_IMAGE.putMetadata(b, d, x, ''XMP'', ''UTF-8''); info := DBMS_LOB.GETLENGTH(d) || '' Byte'';');
  inventar7.probe('ORDSYS', 'ORDImage.getMetadata(ALL)', 'o ORDSYS.ORDImage; t BLOB; m SYS.XMLSequenceType;',
                  c_obj || 'm := o.getMetadata(''ALL''); info := m.COUNT || '' Dokumente'';');
  inventar7.probe('ORDSYS', 'ORDImage.putMetadata(XMP) auf einer Kopie', 'o ORDSYS.ORDImage; t BLOB; x XMLTYPE;',
                  c_obj || c_xmp || 'o.putMetadata(x, ''XMP'', ''UTF-8''); info := o.getContentLength() || '' Byte'';');
  inventar7.summe('D1');
END;
/
ROLLBACK;

PROMPT
PROMPT === D2 Schemata ord/meta fuer ORD_DEMO sichtbar, Dokumente gueltig? ===
DECLARE
  c_xmp  CONSTANT VARCHAR2(800) :=
    '<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">' ||
    '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/" ' ||
    'xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/">' ||
    '<rdf:Description rdf:about=""><dc:title><rdf:Alt><rdf:li xml:lang="x-default">Leuchtturm</rdf:li></rdf:Alt>' ||
    '</dc:title><photoshop:City>Westerhever</photoshop:City></rdf:Description></rdf:RDF></xmpMetadata>';
  PROCEDURE gueltig(p_test VARCHAR2, p_url VARCHAR2, p_wurzel VARCHAR2, p_doc VARCHAR2) IS
  BEGIN
    inventar7.probe('GUELTIG', p_test, 'x XMLTYPE;',
                    'x := XMLTYPE(''' || REPLACE(p_doc, '''', '''''') || '''); ' ||
                    'info := ''isSchemaValid = '' || x.isSchemaValid(''' || p_url || ''', ''' || p_wurzel || ''');');
  END gueltig;
BEGIN
  inventar7.kopf;
  inventar7.probe('SCHEMA', 'ALL_XML_SCHEMAS: ord/meta und urn:ordx', 'n NUMBER; t VARCHAR2(4000);',
                  'SELECT COUNT(*), LISTAGG(SUBSTR(schema_url, INSTR(schema_url, ''/'', -1) + 1) || '' '' || owner, '', '') ' ||
                  'WITHIN GROUP (ORDER BY schema_url) INTO n, t FROM all_xml_schemas ' ||
                  'WHERE schema_url LIKE ''http://xmlns.oracle.com/ord/meta/%'' OR schema_url LIKE ''urn:ordx:%''; ' ||
                  'info := n || '': '' || t;');
  gueltig('xmpMetadata mit RDF (wie der Generator)', 'http://xmlns.oracle.com/ord/meta/xmp', 'xmpMetadata', c_xmp);
  gueltig('xmpMetadata mit fremdem Element (erwartet 0)', 'http://xmlns.oracle.com/ord/meta/xmp', 'xmpMetadata',
          '<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp"><kaputt/></xmpMetadata>');
  gueltig('exifMetadata leer', 'http://xmlns.oracle.com/ord/meta/exif', 'exifMetadata',
          '<exifMetadata xmlns="http://xmlns.oracle.com/ord/meta/exif"/>');
  gueltig('exifMetadata TiffIfd/Make tag=271', 'http://xmlns.oracle.com/ord/meta/exif', 'exifMetadata',
          '<exifMetadata xmlns="http://xmlns.oracle.com/ord/meta/exif"><TiffIfd><Make tag="271">Kuestenarchiv</Make>' ||
          '</TiffIfd></exifMetadata>');
  gueltig('iptcMetadata leer', 'http://xmlns.oracle.com/ord/meta/iptc', 'iptcMetadata',
          '<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc"/>');
  gueltig('urn:ordx:inventar7:1 medium', 'urn:ordx:inventar7:1', 'medium',
          '<medium xmlns="urn:ordx:inventar7:1" version="1"><format>WAVE</format><feld name="INAM">Brandung</feld></medium>');
  gueltig('urn:ordx:inventar7:1 ohne format (erwartet 0)', 'urn:ordx:inventar7:1', 'medium',
          '<medium xmlns="urn:ordx:inventar7:1"><feld name="INAM">x</feld></medium>');
  inventar7.probe('GUELTIG', 'ordImageAttributes von ORDX (KA_ROH, B01)', 'x XMLTYPE;',
                  'SELECT r.eigenschaften INTO x FROM ka_roh r JOIN ka_medium km ON km.medium_id = r.medium_id ' ||
                  'WHERE km.kennung = ''B01''; info := ''isSchemaValid = '' || ' ||
                  'x.isSchemaValid(''http://xmlns.oracle.com/ord/meta/ordimage'', ''ordImageAttributes'');');
  inventar7.probe('SEQUENZ', 'XMLSequenceType mit zwei Dokumenten, Namensraum je Dokument',
                  'm SYS.XMLSequenceType; ns VARCHAR2(200);',
                  q'~m := SYS.XMLSequenceType(XMLTYPE('<exifMetadata xmlns="http://xmlns.oracle.com/ord/meta/exif"/>'),
                                             XMLTYPE('<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc"/>'));
                     info := m.COUNT || ' Dokumente:';
                     FOR i IN 1 .. m.COUNT LOOP
                       SELECT XMLCAST(XMLQUERY('fn:namespace-uri($x/*)' PASSING m(i) AS "x" RETURNING CONTENT)
                                      AS VARCHAR2(200)) INTO ns FROM dual;
                       info := info || ' ' || ns;
                     END LOOP;~');
  inventar7.probe('SEQUENZ', 'XMLSequenceType in SQL: TABLE() und leere Sequenz',
                  'n NUMBER; m SYS.XMLSequenceType := SYS.XMLSequenceType();',
                  q'~SELECT COUNT(*) INTO n FROM TABLE(SYS.XMLSequenceType(XMLTYPE('<a/>'), XMLTYPE('<b/>')));
                     info := n || ' Zeilen; leer: ' || m.COUNT;~');
  inventar7.summe('D2');
END;
/

PROMPT
PROMPT === D3 XMLType-Spalten an die Schemata binden (binaer und objektrelational) ===
DECLARE
  TYPE t_texte IS TABLE OF VARCHAR2(200);
  l_kurz   t_texte := t_texte('ordimage', 'exif', 'iptc', 'xmp');
  l_wurzel t_texte := t_texte('ordImageAttributes', 'exifMetadata', 'iptcMetadata', 'xmpMetadata');
BEGIN
  inventar7.kopf;
  FOR i IN 1 .. l_kurz.COUNT LOOP
    inventar7.ddl('BINDEN', 'BINARY XML an ' || l_kurz(i),
                  'CREATE TABLE inventar7_b_' || l_kurz(i) || ' (id NUMBER, x XMLTYPE) ' ||
                  'XMLTYPE COLUMN x STORE AS BINARY XML XMLSCHEMA "http://xmlns.oracle.com/ord/meta/' ||
                  l_kurz(i) || '" ELEMENT "' || l_wurzel(i) || '"');
    inventar7.ddl('BINDEN', 'OBJECT RELATIONAL an ' || l_kurz(i),
                  'CREATE TABLE inventar7_o_' || l_kurz(i) || ' (id NUMBER, x XMLTYPE) ' ||
                  'XMLTYPE COLUMN x STORE AS OBJECT RELATIONAL XMLSCHEMA "http://xmlns.oracle.com/ord/meta/' ||
                  l_kurz(i) || '" ELEMENT "' || l_wurzel(i) || '"');
  END LOOP;
  inventar7.ddl('BINDEN', 'BINARY XML an urn:ordx:inventar7:1',
                'CREATE TABLE inventar7_b_ordx (id NUMBER, x XMLTYPE) XMLTYPE COLUMN x STORE AS BINARY XML ' ||
                'XMLSCHEMA "urn:ordx:inventar7:1" ELEMENT "medium"');
  inventar7.ddl('BINDEN', 'BINARY XML an urn:ordx:inventar7:2 (Eigentuemer SYS)',
                'CREATE TABLE inventar7_b_ordx2 (id NUMBER, x XMLTYPE) XMLTYPE COLUMN x STORE AS BINARY XML ' ||
                'XMLSCHEMA "urn:ordx:inventar7:2" ELEMENT "medium"');

  -- Einfuegen: gueltig, ungueltig, mit und ohne Angabe des Schemas
  inventar7.ddl('EINFUEGEN', 'xmp binaer: gueltiges XMP',
                q'~INSERT INTO inventar7_b_xmp VALUES (1, XMLTYPE('<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/"><rdf:Description rdf:about=""><photoshop:City>Westerhever</photoshop:City></rdf:Description></rdf:RDF></xmpMetadata>'))~');
  inventar7.ddl('EINFUEGEN', 'xmp binaer: fremdes Element (erwartet WIRFT)',
                q'~INSERT INTO inventar7_b_xmp VALUES (2, XMLTYPE('<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp"><kaputt/></xmpMetadata>'))~');
  inventar7.ddl('EINFUEGEN', 'xmp objektrelational: gueltiges XMP',
                q'~INSERT INTO inventar7_o_xmp VALUES (1, XMLTYPE('<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"><rdf:Description rdf:about=""/></rdf:RDF></xmpMetadata>'))~');
  inventar7.ddl('EINFUEGEN', 'exif binaer: TiffIfd/Make',
                q'~INSERT INTO inventar7_b_exif VALUES (1, XMLTYPE('<exifMetadata xmlns="http://xmlns.oracle.com/ord/meta/exif"><TiffIfd><Make tag="271">Kuestenarchiv</Make></TiffIfd></exifMetadata>'))~');
  inventar7.ddl('EINFUEGEN', 'iptc binaer: leer',
                q'~INSERT INTO inventar7_b_iptc VALUES (1, XMLTYPE('<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc"/>'))~');
  inventar7.ddl('EINFUEGEN', 'ordimage binaer: aus KA_ROH (B01)',
                q'~INSERT INTO inventar7_b_ordimage SELECT 1, r.eigenschaften FROM ka_roh r JOIN ka_medium km ON km.medium_id = r.medium_id WHERE km.kennung = 'B01'~');
  inventar7.ddl('EINFUEGEN', 'ordimage objektrelational: aus KA_ROH (B01)',
                q'~INSERT INTO inventar7_o_ordimage SELECT 1, r.eigenschaften FROM ka_roh r JOIN ka_medium km ON km.medium_id = r.medium_id WHERE km.kennung = 'B01'~');
  inventar7.ddl('EINFUEGEN', 'urn:ordx:inventar7:1: gueltig',
                q'~INSERT INTO inventar7_b_ordx VALUES (1, XMLTYPE('<medium xmlns="urn:ordx:inventar7:1" version="1"><format>WAVE</format><feld name="INAM">Brandung</feld></medium>'))~');
  inventar7.ddl('EINFUEGEN', 'urn:ordx:inventar7:1: ohne format (erwartet WIRFT)',
                q'~INSERT INTO inventar7_b_ordx VALUES (2, XMLTYPE('<medium xmlns="urn:ordx:inventar7:1"><feld name="INAM">x</feld></medium>'))~');
  inventar7.probe('LESEN', 'XMP-Feld aus der gebundenen Spalte (XMLCAST/XMLQUERY)', 't VARCHAR2(200);',
                  q'~SELECT XMLCAST(XMLQUERY('declare namespace p="http://ns.adobe.com/photoshop/1.0/"; //p:City/text()'
                                           PASSING x.x RETURNING CONTENT) AS VARCHAR2(200))
                       INTO t FROM inventar7_b_xmp x WHERE x.id = 1;
                     info := 'City = ' || t;~');
  inventar7.probe('LESEN', 'Speicherform der Spalten (USER_XML_TAB_COLS)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(table_name || ' ' || storage_type, ', ') WITHIN GROUP (ORDER BY table_name)
                       INTO t FROM user_xml_tab_cols WHERE table_name LIKE 'INVENTAR7%';
                     info := t;~');
  COMMIT;
  inventar7.summe('D3');
END;
/

-- ===========================================================================
-- Teil E: Oracle Text
-- ===========================================================================

PROMPT
PROMPT === E1 Vorlieben und Richtlinien anlegen (deutscher Lexer, AUTO_LEXER, AUTO_FILTER) ===
BEGIN
  inventar7.kopf;
  inventar7.probe('TEXT', 'BASIC_LEXER: composite, alternate_spelling GERMAN', NULL,
                  q'~ctx_ddl.create_preference('inventar7_lexer', 'BASIC_LEXER');
                     ctx_ddl.set_attribute('inventar7_lexer', 'composite', 'GERMAN');
                     ctx_ddl.set_attribute('inventar7_lexer', 'mixed_case', 'NO');
                     ctx_ddl.set_attribute('inventar7_lexer', 'alternate_spelling', 'GERMAN');
                     ctx_ddl.set_attribute('inventar7_lexer', 'base_letter', 'YES');~');
  inventar7.probe('TEXT', 'BASIC_LEXER: index_stems GERMAN', NULL,
                  q'~ctx_ddl.set_attribute('inventar7_lexer', 'index_stems', 'GERMAN');~');
  inventar7.probe('TEXT', 'BASIC_WORDLIST: stemmer und fuzzy_match GERMAN', NULL,
                  q'~ctx_ddl.create_preference('inventar7_wl', 'BASIC_WORDLIST');
                     ctx_ddl.set_attribute('inventar7_wl', 'stemmer', 'GERMAN');
                     ctx_ddl.set_attribute('inventar7_wl', 'fuzzy_match', 'GERMAN');~');
  inventar7.probe('TEXT', 'AUTO_LEXER', NULL,
                  q'~ctx_ddl.create_preference('inventar7_auto', 'AUTO_LEXER');~');
  inventar7.probe('TEXT', 'Richtlinie mit AUTO_FILTER', NULL,
                  q'~ctx_ddl.create_policy('inventar7_filter', filter => 'CTXSYS.AUTO_FILTER');~');
  inventar7.probe('TEXT', 'Richtlinie mit AUTO_LEXER (Sprache)', NULL,
                  q'~ctx_ddl.create_policy('inventar7_sprache', lexer => 'inventar7_auto');~');
  inventar7.probe('TEXT', 'Richtlinie mit dem deutschen BASIC_LEXER (Sprache)', NULL,
                  q'~ctx_ddl.create_policy('inventar7_sprache2', lexer => 'inventar7_lexer');~');
  inventar7.summe('E1');
END;
/

PROMPT
PROMPT === E2 AUTO_FILTER an den Dokumenten des Archivs (Suchbegriffe aus dem Manifest) ===
DECLARE
  PROCEDURE filtern(p_kennung VARCHAR2, p_art VARCHAR2, p_begriffe VARCHAR2) IS
  BEGIN
    inventar7.probe('FILTER', p_kennung || ' ' || p_art || ': Text und Suchbegriffe',
                    'b BLOB; t CLOB; n PLS_INTEGER := 0; w VARCHAR2(200); g VARCHAR2(1000) := ''' || p_begriffe || ''';',
                    'SELECT d.dokument.source.localData INTO b FROM ka_dokument d JOIN ka_medium km ' ||
                    'ON km.medium_id = d.medium_id WHERE km.kennung = ''' || p_kennung || '''; ' ||
                    'DBMS_LOB.CREATETEMPORARY(t, TRUE); ' ||
                    'ctx_doc.policy_filter(''inventar7_filter'', b, t, TRUE); ' ||
                    'FOR i IN 1 .. REGEXP_COUNT(g, ''[^,]+'') LOOP w := REGEXP_SUBSTR(g, ''[^,]+'', 1, i); ' ||
                    'IF DBMS_LOB.INSTR(t, w) > 0 THEN n := n + 1; END IF; END LOOP; ' ||
                    'info := DBMS_LOB.GETLENGTH(t) || '' Zeichen, Begriffe '' || n || ''/'' || ' ||
                    'REGEXP_COUNT(g, ''[^,]+'') || '': '' || DBMS_LOB.SUBSTR(t, 150, 1); ' ||
                    'DBMS_LOB.FREETEMPORARY(t);');
  END filtern;
BEGIN
  inventar7.kopf;
  filtern('D01', 'TXT', 'Seeschwalbe,Krabben,Fanggebiet');
  filtern('D03', 'CSV', 'Seehunde,Heuler,Kegelrobben');
  filtern('D04', 'HTML', 'Eiderstedt,Salzwiesen,Leuchtfeuer');
  filtern('D06', 'RTF', 'Beobachtungsprotokoll,Sandbank,Seehunde');
  filtern('D07', 'XML', 'Gewitter,' || UNISTR('Sturmb\00F6en'));
  filtern('D08', 'GPX', 'Deichwanderung,Leuchtturm');
  filtern('D09', 'PDF', 'Merkblatt,Leuchtturm,Koordinaten');
  filtern('D10', 'PDF', 'Postkarte,Niendorf,Kutter');
  filtern('F15', 'PDF ohne Querverweise', 'Leuchtturm');
  inventar7.summe('E2');
END;
/

PROMPT
PROMPT === E3 Spracherkennung (CTX_DOC.POLICY_LANGUAGES) ===
DECLARE
  l_rec VARCHAR2(128);
  l_a1  VARCHAR2(128) := 'LANGUAGE';
  l_a2  VARCHAR2(128) := 'SCORE';
  l_aus VARCHAR2(400);
  PROCEDURE sprache(p_test VARCHAR2, p_policy VARCHAR2, p_text_code VARCHAR2) IS
  BEGIN
    inventar7.probe('SPRACHE', p_test,
                    'r ctx_doc.language_tab; x VARCHAR2(32767); b BLOB; t CLOB;',
                    p_text_code ||
                    'ctx_doc.policy_languages(''' || p_policy || ''', x, r); ' ||
                    'info := r.COUNT || '' Sprachen:''; ' ||
                    'FOR i IN 1 .. LEAST(r.COUNT, 3) LOOP ' || l_aus || ' END LOOP;');
  END sprache;
  FUNCTION aus_dokument(p_kennung VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN 'SELECT d.dokument.source.localData INTO b FROM ka_dokument d JOIN ka_medium km ' ||
           'ON km.medium_id = d.medium_id WHERE km.kennung = ''' || p_kennung || '''; ' ||
           'DBMS_LOB.CREATETEMPORARY(t, TRUE); ctx_doc.policy_filter(''inventar7_filter'', b, t, TRUE); ' ||
           'x := DBMS_LOB.SUBSTR(t, 3000, 1); DBMS_LOB.FREETEMPORARY(t); ';
  END aus_dokument;
BEGIN
  inventar7.kopf;
  -- Feldnamen des Ergebnisses aus dem Dictionary (Teil B5); sonst LANGUAGE und SCORE
  BEGIN
    SELECT elem_type_name INTO l_rec
      FROM all_plsql_coll_types
     WHERE owner = 'CTXSYS' AND package_name = 'CTX_DOC' AND type_name = 'LANGUAGE_TAB';
    SELECT MAX(CASE WHEN attr_no = 1 THEN attr_name END), MAX(CASE WHEN attr_no = 2 THEN attr_name END)
      INTO l_a1, l_a2
      FROM all_plsql_type_attrs
     WHERE owner = 'CTXSYS' AND package_name = 'CTX_DOC' AND type_name = l_rec;
    l_a1 := NVL(l_a1, 'LANGUAGE');
    l_a2 := NVL(l_a2, 'SCORE');
  EXCEPTION
    WHEN OTHERS THEN
      NULL;
  END;
  DBMS_OUTPUT.PUT_LINE('Felder von LANGUAGE_TAB: ' || NVL(l_rec, '?') || ' (' || l_a1 || ', ' || l_a2 || ')');
  l_aus := 'info := info || '' '' || r(i).' || l_a1 || ' || ''='' || r(i).' || l_a2 || ';';
  sprache('D01 TXT, AUTO_LEXER', 'inventar7_sprache', aus_dokument('D01'));
  sprache('D04 HTML, AUTO_LEXER', 'inventar7_sprache', aus_dokument('D04'));
  sprache('D09 PDF, AUTO_LEXER', 'inventar7_sprache', aus_dokument('D09'));
  sprache('englischer Satz, AUTO_LEXER', 'inventar7_sprache',
          'x := ''The lighthouse keeper counts the seals on the sandbank every morning before the tide comes in.''; ');
  sprache('D01 TXT, deutscher BASIC_LEXER', 'inventar7_sprache2', aus_dokument('D01'));
  inventar7.summe('E3');
END;
/

PROMPT
PROMPT === E4 Index mit deutschem Lexer: Komposita, Umlaute, Stamm, unscharf, SYNC ON COMMIT ===
BEGIN
  inventar7.kopf;
  inventar7.ddl('INDEX', 'Tabelle INVENTAR7_TEXT', 'CREATE TABLE inventar7_text (id NUMBER PRIMARY KEY, t CLOB)');
  inventar7.ddl('INDEX', 'Zeile 1', 'INSERT INTO inventar7_text VALUES (1, UNISTR(''Der Leuchtturmw\00E4rter ' ||
                'z\00E4hlt Seehunde auf der Sandbank vor Friedrichskoog.''))');
  inventar7.ddl('INDEX', 'Zeile 2', 'INSERT INTO inventar7_text VALUES (2, ''Die Kutter laufen bei Hochwasser ' ||
                'aus dem Hafen von Buesum.'')');
  inventar7.ddl('INDEX', 'Zeile 3', 'INSERT INTO inventar7_text VALUES (3, ''The lighthouse keeper counts ' ||
                'the seals on the sandbank.'')');
  COMMIT;
  inventar7.ddl('INDEX', 'CONTEXT-Index mit inventar7_lexer, inventar7_wl, SYNC (ON COMMIT)',
                'CREATE INDEX inventar7_text_ix ON inventar7_text (t) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                'PARAMETERS (''LEXER inventar7_lexer WORDLIST inventar7_wl SYNC (ON COMMIT)'')');
  inventar7.ddl('INDEX', 'Zeile 4 nach dem Index (erscheint nach COMMIT?)',
                'INSERT INTO inventar7_text VALUES (4, ''Am Deich bei Westerhever brueten Austernfischer.'')');
  COMMIT;
  inventar7.probe('INDEX', 'Fehler beim Indizieren (CTX_USER_INDEX_ERRORS)', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), MAX(err_text) INTO n, t FROM ctx_user_index_errors;
                     info := n || ' Fehler ' || t;~');
  inventar7.summe('E4');
END;
/
DECLARE
  PROCEDURE suche(p_test VARCHAR2, p_frage VARCHAR2) IS
  BEGIN
    inventar7.probe('SUCHE', p_test, 't VARCHAR2(400); f VARCHAR2(400) := ''' || REPLACE(p_frage, '''', '''''') || ''';',
                    'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM inventar7_text ' ||
                    'WHERE CONTAINS(t, f) > 0; info := ''Treffer: '' || NVL(t, ''keine'');');
  END suche;
BEGIN
  inventar7.kopf;
  suche('Leuchtturm (Kompositum Leuchtturmwaerter, erwartet 1)', 'Leuchtturm');
  suche('waerter (Teil des Kompositums, erwartet 1)', UNISTR('w\00E4rter'));
  suche('zaehlt (Umschrift ae, erwartet 1)', 'zaehlt');
  suche('Buesum (Umschrift ue, erwartet 2)', 'Buesum');
  suche('$Seehund (Stamm, erwartet 1)', '$Seehund');
  suche('?Kuter (unscharf, erwartet 2)', '?Kuter');
  suche('Sandbank NEAR Seehunde (erwartet 1)', 'Sandbank NEAR Seehunde');
  suche('Austernfischer (Zeile 4 nach COMMIT, erwartet 4)', 'Austernfischer');
  suche('lighthouse (englisch, erwartet 3)', 'lighthouse');
  inventar7.summe('E4 Suche');
END;
/

PROMPT
PROMPT === E5 Index auf XMLType mit PATH_SECTION_GROUP (Metadaten) ===
BEGIN
  inventar7.kopf;
  inventar7.ddl('PFAD', 'Tabelle INVENTAR7_XML', 'CREATE TABLE inventar7_xml (id NUMBER PRIMARY KEY, x XMLTYPE)');
  inventar7.ddl('PFAD', 'XMP wie im Archiv',
                q'~INSERT INTO inventar7_xml VALUES (1, XMLTYPE('<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/"><rdf:Description rdf:about=""><dc:title><rdf:Alt><rdf:li xml:lang="x-default">Leuchtturm im Morgenlicht</rdf:li></rdf:Alt></dc:title><dc:subject><rdf:Bag><rdf:li>Nordsee</rdf:li><rdf:li>Morgen</rdf:li></rdf:Bag></dc:subject><photoshop:City>Westerhever</photoshop:City></rdf:Description></rdf:RDF></xmpMetadata>'))~');
  inventar7.ddl('PFAD', 'XMP ohne Ort',
                q'~INSERT INTO inventar7_xml VALUES (2, XMLTYPE('<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/"><rdf:Description rdf:about=""><dc:description><rdf:Alt><rdf:li xml:lang="x-default">Westerhever im Nebel</rdf:li></rdf:Alt></dc:description></rdf:Description></rdf:RDF></xmpMetadata>'))~');
  COMMIT;
  inventar7.ddl('PFAD', 'CONTEXT-Index mit PATH_SECTION_GROUP, SYNC (ON COMMIT)',
                'CREATE INDEX inventar7_xml_ix ON inventar7_xml (x) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                'PARAMETERS (''SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER inventar7_lexer SYNC (ON COMMIT)'')');
  inventar7.summe('E5');
END;
/
DECLARE
  PROCEDURE suche(p_test VARCHAR2, p_frage VARCHAR2) IS
  BEGIN
    inventar7.probe('PFAD', p_test, 't VARCHAR2(400); f VARCHAR2(400) := ''' || REPLACE(p_frage, '''', '''''') || ''';',
                    'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM inventar7_xml ' ||
                    'WHERE CONTAINS(x, f) > 0; info := ''Treffer: '' || NVL(t, ''keine'');');
  END suche;
BEGIN
  inventar7.kopf;
  suche('Westerhever (ueberall, erwartet 1,2)', 'Westerhever');
  suche('Westerhever INPATH(//photoshop:City) (erwartet 1)', 'Westerhever INPATH(//photoshop:City)');
  suche('Westerhever INPATH(//City) (ohne Praefix)', 'Westerhever INPATH(//City)');
  suche('Westerhever WITHIN photoshop:City', 'Westerhever WITHIN photoshop:City');
  suche('Nordsee INPATH(//dc:subject)', 'Nordsee INPATH(//dc:subject)');
  suche('HASPATH(//dc:subject) (erwartet 1)', 'HASPATH(//dc:subject)');
  suche('Leuchtturm INPATH(//dc:title//rdf:li)', 'Leuchtturm INPATH(//dc:title//rdf:li)');
  inventar7.summe('E5 Suche');
END;
/

PROMPT
PROMPT === E6 Oracle Text aus gespeicherten Einheiten (Rechte ueber Rollen gelten dort nicht) ===
BEGIN
  inventar7.kopf;
  inventar7.ddl('RECHTE', 'Prozedur ruft ctx_ddl.sync_index statisch',
                q'~CREATE OR REPLACE PROCEDURE inventar7_sync AS BEGIN ctx_ddl.sync_index('inventar7_text_ix'); END;~');
  inventar7.probe('RECHTE', 'Uebersetzungsfehler dazu (USER_ERRORS)', 't VARCHAR2(4000);',
                  q'~SELECT MAX(text) INTO t FROM user_errors WHERE name = 'INVENTAR7_SYNC';
                     info := NVL(t, 'keiner');~');
  inventar7.ddl('RECHTE', 'Prozedur ruft ctx_ddl.sync_index dynamisch',
                q'~CREATE OR REPLACE PROCEDURE inventar7_sync2 AS BEGIN EXECUTE IMMEDIATE 'BEGIN ctx_ddl.sync_index(''inventar7_text_ix''); END;'; END;~');
  inventar7.probe('RECHTE', 'dynamische Prozedur ausfuehren', NULL, 'inventar7_sync2;');
  inventar7.ddl('RECHTE', 'Funktion mit CONTAINS (braucht kein Recht)',
                q'~CREATE OR REPLACE FUNCTION inventar7_treffer RETURN NUMBER AS n NUMBER; BEGIN SELECT COUNT(*) INTO n FROM inventar7_text WHERE CONTAINS(t, 'Hafen') > 0; RETURN n; END;~');
  inventar7.probe('RECHTE', 'Funktion mit CONTAINS ausfuehren', NULL, 'info := inventar7_treffer || '' Treffer'';');
  inventar7.ddl('RECHTE', 'Funktion ruft ctx_doc.policy_filter statisch',
                q'~CREATE OR REPLACE FUNCTION inventar7_filter(b BLOB) RETURN NUMBER AS t CLOB; BEGIN DBMS_LOB.CREATETEMPORARY(t, TRUE); ctx_doc.policy_filter('inventar7_filter', b, t, TRUE); RETURN DBMS_LOB.GETLENGTH(t); END;~');
  inventar7.summe('E6');
END;
/

-- ===========================================================================
-- Teil F: Spatial
-- ===========================================================================

PROMPT
PROMPT === F1 Spatial-Metadaten und Orte ===
BEGIN
  inventar7.kopf;
  inventar7.probe('SPATIAL', 'USER_SDO_GEOM_METADATA vorher', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(table_name || '.' || column_name || ' ' || srid, ', ') WITHIN GROUP (ORDER BY table_name)
                       INTO t FROM user_sdo_geom_metadata;
                     info := NVL(t, 'leer');~');
  inventar7.probe('SPATIAL', 'KA_ORT: Punkte gueltig (VALIDATE_GEOMETRY_WITH_CONTEXT)', 'n NUMBER; g NUMBER;',
                  q'~SELECT COUNT(*), SUM(CASE WHEN SDO_GEOM.VALIDATE_GEOMETRY_WITH_CONTEXT(geometrie, 0.05) = 'TRUE'
                                               THEN 1 ELSE 0 END)
                       INTO n, g FROM ka_ort;
                     info := g || ' von ' || n || ' gueltig';~');
  inventar7.probe('SPATIAL', 'Abstand Westerhever - Friedrichskoog (SDO_DISTANCE, Meter)', 'd NUMBER;',
                  q'~SELECT SDO_GEOM.SDO_DISTANCE(a.geometrie, b.geometrie, 0.05, 'unit=M') INTO d
                       FROM ka_ort a, ka_ort b WHERE a.kuerzel = 'WESTERHEVER' AND b.kuerzel = 'FRIEDRICHSKOOG';
                     info := ROUND(d) || ' m';~');
  inventar7.ddl('SPATIAL', 'Tabelle INVENTAR7_GEO mit den Orten',
                'CREATE TABLE inventar7_geo (id NUMBER PRIMARY KEY, name VARCHAR2(200), g MDSYS.SDO_GEOMETRY)');
  inventar7.ddl('SPATIAL', 'Orte kopieren', 'INSERT INTO inventar7_geo SELECT ort_id, kuerzel, geometrie FROM ka_ort');
  inventar7.ddl('SPATIAL', 'Linie (2002) Leuchtturm - Deich einfuegen',
                q'~INSERT INTO inventar7_geo VALUES (100, 'LINIE', MDSYS.SDO_GEOMETRY(2002, 8307, NULL, MDSYS.SDO_ELEM_INFO_ARRAY(1, 2, 1), MDSYS.SDO_ORDINATE_ARRAY(8.641, 54.373, 8.650, 54.370, 8.660, 54.365)))~');
  inventar7.ddl('SPATIAL', 'Metadaten eintragen (SRID 8307, Toleranz 0,05 m)',
                q'~INSERT INTO user_sdo_geom_metadata VALUES ('INVENTAR7_GEO', 'G', MDSYS.SDO_DIM_ARRAY(MDSYS.SDO_DIM_ELEMENT('Longitude', -180, 180, 0.05), MDSYS.SDO_DIM_ELEMENT('Latitude', -90, 90, 0.05)), 8307)~');
  COMMIT;
  inventar7.ddl('SPATIAL', 'Index SPATIAL_INDEX_V2',
                'CREATE INDEX inventar7_geo_sx ON inventar7_geo (g) INDEXTYPE IS MDSYS.SPATIAL_INDEX_V2');
  inventar7.probe('SPATIAL', 'Orte im Umkreis von 30 km um Buesum (SDO_WITHIN_DISTANCE)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(x.name, ', ') WITHIN GROUP (ORDER BY x.name) INTO t
                       FROM inventar7_geo x, ka_ort o
                      WHERE o.kuerzel = 'BUESUM' AND x.id < 100
                        AND SDO_WITHIN_DISTANCE(x.g, o.geometrie, 'distance=30 unit=KM') = 'TRUE';
                     info := t;~');
  inventar7.probe('SPATIAL', 'drei naechste Orte zu Timmendorf (SDO_NN, km)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(n || ' ' || ROUND(d, 1), ', ') WITHIN GROUP (ORDER BY d) INTO t
                       FROM (SELECT /*+ INDEX(x inventar7_geo_sx) */ x.name n, SDO_NN_DISTANCE(1) d
                               FROM inventar7_geo x, ka_ort o
                              WHERE o.kuerzel = 'TIMMENDORF' AND x.id < 100
                                AND SDO_NN(x.g, o.geometrie, 'sdo_num_res=4 unit=KM', 1) = 'TRUE');
                     info := t;~');
  inventar7.probe('SPATIAL', 'Linie: Laenge in Metern, gueltig', 'l NUMBER; v VARCHAR2(100);',
                  q'~SELECT SDO_GEOM.SDO_LENGTH(g, 0.05, 'unit=M'), SDO_GEOM.VALIDATE_GEOMETRY_WITH_CONTEXT(g, 0.05)
                       INTO l, v FROM inventar7_geo WHERE id = 100;
                     info := ROUND(l) || ' m, ' || v;~');
  inventar7.probe('SPATIAL', 'Orte bis 500 m an der Linie', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(x.name, ', ') WITHIN GROUP (ORDER BY x.name) INTO t
                       FROM inventar7_geo x, inventar7_geo l
                      WHERE l.id = 100 AND x.id < 100
                        AND SDO_WITHIN_DISTANCE(x.g, l.g, 'distance=500 unit=M') = 'TRUE';
                     info := NVL(t, 'keine');~');
  inventar7.probe('SPATIAL', 'GeoJSON hin und zurueck (SDO_UTIL)', 'j CLOB; g MDSYS.SDO_GEOMETRY;',
                  q'~SELECT SDO_UTIL.TO_GEOJSON(geometrie) INTO j FROM ka_ort WHERE kuerzel = 'HELGOLAND';
                     g := SDO_UTIL.FROM_GEOJSON(j);
                     info := DBMS_LOB.SUBSTR(j, 200, 1) || ' -> SRID ' || NVL(TO_CHAR(g.sdo_srid), 'NULL');~');
  inventar7.summe('F1');
END;
/

-- ===========================================================================
-- Teil G: XML in der OJVM
-- ===========================================================================

PROMPT
PROMPT === G1 XML-Parser, XPath, StAX und Transformer in der OJVM ===
BEGIN
  inventar7.kopf;
  inventar7.ddl('OJVM', 'Java-Quelle Inventar7Xml',
                q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED "Inventar7Xml" AS
public class Inventar7Xml {
    public static String probe(String xml) {
        StringBuilder s = new StringBuilder();
        try {
            s.append("Java ").append(System.getProperty("java.version"));
            javax.xml.parsers.DocumentBuilderFactory f = javax.xml.parsers.DocumentBuilderFactory.newInstance();
            s.append(", DOM ").append(f.getClass().getName());
            f.setNamespaceAware(true);
            try {
                f.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
                s.append(", DOCTYPE gesperrt");
            } catch (Exception e) {
                s.append(", DOCTYPE-Sperre geht nicht (").append(e.getClass().getSimpleName()).append(")");
            }
            try {
                f.setExpandEntityReferences(false);
            } catch (Throwable e) {
                s.append(", Entities: ").append(e.getClass().getSimpleName());
            }
            org.w3c.dom.Document d = f.newDocumentBuilder().parse(
                    new org.xml.sax.InputSource(new java.io.StringReader(xml)));
            s.append(", rdf:li ").append(d.getElementsByTagNameNS(
                    "http://www.w3.org/1999/02/22-rdf-syntax-ns#", "li").getLength());
            org.w3c.dom.NodeList c = d.getElementsByTagNameNS("http://ns.adobe.com/photoshop/1.0/", "City");
            s.append(", City ").append(c.getLength() > 0 ? c.item(0).getTextContent() : "-");
            javax.xml.xpath.XPath x = javax.xml.xpath.XPathFactory.newInstance().newXPath();
            s.append(", XPath count(//*) = ").append(x.evaluate("count(//*)", d));
            s.append(", StAX ").append(javax.xml.stream.XMLInputFactory.newInstance().getClass().getName());
            javax.xml.transform.Transformer t = javax.xml.transform.TransformerFactory.newInstance().newTransformer();
            java.io.StringWriter w = new java.io.StringWriter();
            t.transform(new javax.xml.transform.dom.DOMSource(d), new javax.xml.transform.stream.StreamResult(w));
            s.append(", Transformer ").append(w.toString().length()).append(" Zeichen");
        } catch (Throwable e) {
            s.append(" FEHLER ").append(e);
        }
        return s.toString();
    }
}~');
  inventar7.probe('OJVM', 'Uebersetzungsfehler (USER_ERRORS)', 't VARCHAR2(4000);',
                  q'~SELECT MAX(text) INTO t FROM user_errors WHERE name = 'Inventar7Xml';
                     info := NVL(t, 'keiner');~');
  inventar7.ddl('OJVM', 'Aufrufspezifikation',
                q'~CREATE OR REPLACE FUNCTION inventar7_xml(p VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA NAME 'Inventar7Xml.probe(java.lang.String) return java.lang.String';~');
  inventar7.probe('OJVM', 'XMP lesen: rdf:li, photoshop:City, XPath, StAX, Transformer', NULL,
                  q'~info := inventar7_xml('<x:xmpmeta xmlns:x="adobe:ns:meta/"><rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#" xmlns:dc="http://purl.org/dc/elements/1.1/" xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/"><rdf:Description rdf:about=""><dc:subject><rdf:Bag><rdf:li>Nordsee</rdf:li><rdf:li>Morgen</rdf:li></rdf:Bag></dc:subject><photoshop:City>Westerhever</photoshop:City></rdf:Description></rdf:RDF></x:xmpmeta>');~');
  inventar7.probe('OJVM', 'DOCTYPE mit Entity (soll abgewiesen werden)', NULL,
                  q'~info := inventar7_xml('<!DOCTYPE a [<!ENTITY e "x">]><a>&e;</a>');~');
  inventar7.summe('G1');
END;
/

-- ===========================================================================
-- Aufraeumen als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Aufraeumen ORD_DEMO ===
ROLLBACK;
DECLARE
  PROCEDURE weg(p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('Aufraeumen: ' || p_sql || ' - ' || SQLERRM);
  END weg;
BEGIN
  FOR o IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'INVENTAR7%' AND ityp_name IS NOT NULL) LOOP
    weg('DROP INDEX ' || o.index_name || ' FORCE');
  END LOOP;
  FOR o IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'INVENTAR7%') LOOP
    weg('DROP TABLE ' || o.table_name || ' PURGE');
  END LOOP;
  weg('DELETE FROM user_sdo_geom_metadata WHERE table_name LIKE ''INVENTAR7%''');
  COMMIT;
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_name LIKE 'INVENTAR7%' AND object_type IN ('PROCEDURE', 'FUNCTION')) LOOP
    weg('DROP ' || o.object_type || ' ' || o.object_name);
  END LOOP;
  FOR o IN (SELECT object_name FROM user_objects WHERE object_name = 'Inventar7Xml' AND object_type = 'JAVA SOURCE') LOOP
    weg('DROP JAVA SOURCE "Inventar7Xml"');
  END LOOP;
  weg('BEGIN ctx_ddl.drop_policy(''inventar7_filter''); END;');
  weg('BEGIN ctx_ddl.drop_policy(''inventar7_sprache''); END;');
  weg('BEGIN ctx_ddl.drop_policy(''inventar7_sprache2''); END;');
  FOR p IN (SELECT pre_name FROM ctx_user_preferences WHERE pre_name LIKE 'INVENTAR7%') LOOP
    weg('BEGIN ctx_ddl.drop_preference(''' || p.pre_name || '''); END;');
  END LOOP;
END;
/
DROP PACKAGE inventar7;
COLUMN art FORMAT A20
SELECT object_type AS art, COUNT(*) AS reste
  FROM user_objects
 WHERE object_name LIKE 'INVENTAR7%' OR object_name LIKE 'Inventar7%'
 GROUP BY object_type;
SELECT COUNT(*) AS ctx_reste FROM ctx_user_preferences WHERE pre_name LIKE 'INVENTAR7%';
SELECT COUNT(*) AS geo_reste FROM user_sdo_geom_metadata WHERE table_name LIKE 'INVENTAR7%';

-- ===========================================================================
-- Teil H: Test-Schema entfernen (als SYS)
-- ===========================================================================

PROMPT
PROMPT === Anmeldung als SYS (Passwort) ===
CONNECT sys@pdborcl AS SYSDBA
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
BEGIN
  FOR s IN (SELECT schema_url, owner FROM dba_xml_schemas WHERE schema_url LIKE 'urn:ordx:inventar7:%') LOOP
    BEGIN
      EXECUTE IMMEDIATE 'BEGIN DBMS_XMLSCHEMA.deleteSchema(:u, DBMS_XMLSCHEMA.DELETE_CASCADE_FORCE); END;'
        USING s.schema_url;
      DBMS_OUTPUT.PUT_LINE(s.schema_url || ' (' || s.owner || ') entfernt');
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE(s.schema_url || ' (' || s.owner || '): ' || SQLERRM);
    END;
  END LOOP;
END;
/
SELECT COUNT(*) AS schema_reste FROM dba_xml_schemas WHERE schema_url LIKE 'urn:ordx:inventar7:%';
SELECT granted_role AS rolle, default_role FROM dba_role_privs WHERE grantee = 'ORD_DEMO' ORDER BY 1;

PROMPT
PROMPT === Inventar Stufe 7 fertig ===
PROMPT Protokoll: doc/pruefung/stufe7_inventar.txt
SPOOL OFF
