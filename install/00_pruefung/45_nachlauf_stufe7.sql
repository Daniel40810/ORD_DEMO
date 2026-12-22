-- ===========================================================================
-- ORD_DEMO - Stufe 7 / Nachlauf zum Inventar
--
-- 44_inventar_stufe7.sql liess vier Fragen offen (doc/pruefung/stufe7.md,
-- Abschnitt "Offen nach dem Inventar"):
--
--   Teil A (SYS)       Warum liess sich das Test-Schema nicht registrieren
--                      (ORA-31154)? Fuenf Varianten - URL als urn: oder
--                      http:, binaer oder objektrelational, Eigentuemer ORDX
--                      oder SYS, volles Schema oder ein einziges Element -,
--                      jede mit dem ganzen Fehlerstapel
--   Teil B (ORD_DEMO)
--     B1  Spalten an die registrierten Test-Schemata binden; gueltige und
--         ungueltige Dokumente, Lesen, isSchemaValid
--     B2  eine Tabelle wie KA_METADATEN: Spalten objektrelational an
--         ordimage, exif, iptc und xmp gebunden (XMP aus B01 und B04, so wie
--         es in der Datei steht), dazu eine binaere Spalte am Test-Schema.
--         Rundreise, Lesen per XQuery, was beim Einfuegen geprueft wird,
--         CHECK mit XMLIsValid
--     B3  Volltext ueber mehrere XMLType-Spalten: MULTI_COLUMN_DATASTORE,
--         USER_DATASTORE und ein Index direkt auf der XMP-Spalte, jeweils
--         mit PATH_SECTION_GROUP; Nachziehen nach COMMIT
--     B4  Komposita: fuenf Lexer, was im Index steht, was gefunden wird
--         (im Inventar fand "Leuchtturm" das Wort "Leuchtturmwaerter" nicht)
--     B5  OJVM: SAX wie in der Engine (auch aus Bytes, UTF-16), DOM, XPath,
--         StAX, Transformer (im Inventar hiess die Aufrufspezifikation wie
--         eine Tabelle aus E5 und wurde nicht angelegt)
--     B6  Sprache aller zehn Dokumente (POLICY_FILTER, dann
--         POLICY_LANGUAGES am ganzen CLOB); CTX_DOC aus gespeicherten
--         Einheiten wirklich ausfuehren
--   Teil C (SYS)       Test-Schemata entfernen
--
-- Legt nur Testobjekte NL7_... und das Hilfspaket NACHLAUF7 an und entfernt
-- sie am Ende wieder. Bleibend aendert es nichts.
--
-- Status: OK = geht, WIRFT = Ausnahme (mit Fehlerstapel). Beides ist eine
-- Antwort, kein Fehler des Skripts.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/45_nachlauf_stufe7.sql
-- SQL*Plus fragt zweimal nach einem Passwort: fuer ORD_DEMO (Teil B) und am
-- Ende noch einmal fuer SYS (Teil C).
-- Protokoll: doc/pruefung/stufe7_nachlauf.txt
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

SPOOL doc/pruefung/stufe7_nachlauf.txt

PROMPT
PROMPT Nachlauf zum Inventar Stufe 7
PROMPT =============================
COLUMN container FORMAT A12
COLUMN benutzer  FORMAT A12
COLUMN jetzt     FORMAT A20
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS jetzt
  FROM dual;

-- ===========================================================================
-- Teil A: Test-Schema registrieren (als SYS)
-- ===========================================================================

PROMPT
PROMPT === A0 Rechte von ORDX (fuer objektrelationale Typen) ===
COLUMN recht FORMAT A40
SELECT privilege AS recht FROM dba_sys_privs WHERE grantee = 'ORDX'
UNION ALL
SELECT 'Rolle ' || granted_role FROM dba_role_privs WHERE grantee = 'ORDX'
ORDER BY 1;

PROMPT
PROMPT === A1 Test-Schema registrieren: fuenf Varianten (global) ===
DECLARE
  c_voll CONSTANT VARCHAR2(4000) :=
    '<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema" targetNamespace="#NS#" ' ||
    'xmlns="#NS#" elementFormDefault="qualified">' ||
    '<xs:element name="medium"><xs:complexType><xs:sequence>' ||
    '<xs:element name="format" type="xs:string"/>' ||
    '<xs:element name="feld" minOccurs="0" maxOccurs="unbounded"><xs:complexType><xs:simpleContent>' ||
    '<xs:extension base="xs:string"><xs:attribute name="name" type="xs:string" use="required"/>' ||
    '</xs:extension></xs:simpleContent></xs:complexType></xs:element>' ||
    '</xs:sequence><xs:attribute name="version" type="xs:string"/></xs:complexType></xs:element>' ||
    '</xs:schema>';
  c_mini CONSTANT VARCHAR2(4000) :=
    '<xs:schema xmlns:xs="http://www.w3.org/2001/XMLSchema" targetNamespace="#NS#" ' ||
    'xmlns="#NS#" elementFormDefault="qualified"><xs:element name="medium" type="xs:string"/></xs:schema>';
  PROCEDURE versuch(p_nr VARCHAR2, p_was VARCHAR2, p_url VARCHAR2, p_ns VARCHAR2, p_xsd VARCHAR2,
                    p_binaer BOOLEAN, p_owner VARCHAR2) IS
    l_doc XMLTYPE;
  BEGIN
    l_doc := XMLTYPE(REPLACE(p_xsd, '#NS#', p_ns));
    IF p_binaer THEN
      DBMS_XMLSCHEMA.registerSchema(schemaurl => p_url, schemadoc => l_doc, local => FALSE,
                                    gentypes => FALSE, gentables => FALSE, owner => p_owner,
                                    options => DBMS_XMLSCHEMA.REGISTER_BINARYXML);
    ELSE
      DBMS_XMLSCHEMA.registerSchema(schemaurl => p_url, schemadoc => l_doc, local => FALSE,
                                    gentypes => TRUE, gentables => FALSE, owner => p_owner);
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_nr, 4) || RPAD(p_was, 60) || 'OK');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE(RPAD(p_nr, 4) || RPAD(p_was, 60) || 'WIRFT  ' ||
                           SUBSTR(REGEXP_REPLACE(DBMS_UTILITY.FORMAT_ERROR_STACK, '\s+', ' '), 1, 1500));
  END versuch;
BEGIN
  versuch('S1', 'urn:-URL, binaer, Eigentuemer ORDX (wie im Inventar)',
          'urn:ordx:nachlauf7:1', 'urn:ordx:nachlauf7:1', c_voll, TRUE, 'ORDX');
  versuch('S2', 'http:-URL, binaer, Eigentuemer ORDX',
          'http://xmlns.ordx.local/nachlauf7/medium2.xsd', 'urn:ordx:nachlauf7:2', c_voll, TRUE, 'ORDX');
  versuch('S3', 'http:-URL, objektrelational, Eigentuemer ORDX',
          'http://xmlns.ordx.local/nachlauf7/medium3.xsd', 'urn:ordx:nachlauf7:3', c_voll, FALSE, 'ORDX');
  versuch('S4', 'urn:-URL, binaer, Eigentuemer ORDX, nur ein Element',
          'urn:ordx:nachlauf7:4', 'urn:ordx:nachlauf7:4', c_mini, TRUE, 'ORDX');
  versuch('S5', 'http:-URL, binaer, Eigentuemer SYS',
          'http://xmlns.ordx.local/nachlauf7/medium5.xsd', 'urn:ordx:nachlauf7:5', c_voll, TRUE, NULL);
END;
/
COLUMN eigner FORMAT A8
COLUMN schema_url FORMAT A50
COLUMN lokal FORMAT A5
COLUMN binaer FORMAT A6
SELECT owner AS eigner, schema_url, local AS lokal, binary AS binaer
  FROM dba_xml_schemas
 WHERE schema_url LIKE '%nachlauf7%'
 ORDER BY schema_url;

-- ===========================================================================
-- Teil B: als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Anmeldung als ORD_DEMO (Passwort) ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer
  FROM dual;

PROMPT
PROMPT --- Hilfspaket fuer die Proben (wird am Ende entfernt)
CREATE OR REPLACE PACKAGE nachlauf7 AUTHID CURRENT_USER AS
  -- ein Stueck PL/SQL; es setzt "info" und darf werfen
  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2);
  -- eine Anweisung (DDL oder DML)
  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2);
  -- eine Zeile ohne Zaehlung
  PROCEDURE notiz(p_bereich VARCHAR2, p_test VARCHAR2, p_info VARCHAR2);
  PROCEDURE kopf;
  PROCEDURE summe(p_teil VARCHAR2);
END nachlauf7;
/
CREATE OR REPLACE PACKAGE BODY nachlauf7 AS
  g_ok    PLS_INTEGER := 0;
  g_wirft PLS_INTEGER := 0;

  PROCEDURE zeile(p_bereich VARCHAR2, p_test VARCHAR2, p_status VARCHAR2, p_info VARCHAR2) IS
  BEGIN
    IF p_status = 'OK' THEN
      g_ok := g_ok + 1;
    ELSIF p_status = 'WIRFT' THEN
      g_wirft := g_wirft + 1;
    END IF;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 10) || RPAD(p_test, GREATEST(60, LENGTH(p_test) + 1)) || RPAD(p_status, 7) ||
                         SUBSTR(REGEXP_REPLACE(NVL(p_info, '-'), '\s+', ' '), 1, 1800));
  END zeile;

  FUNCTION stapel RETURN VARCHAR2 IS
  BEGIN
    RETURN 'SQLCODE ' || SQLCODE || ' ' || DBMS_UTILITY.FORMAT_ERROR_STACK;
  END stapel;

  PROCEDURE probe(p_bereich VARCHAR2, p_test VARCHAR2, p_decl VARCHAR2, p_code VARCHAR2) IS
    l_info VARCHAR2(4000);
  BEGIN
    EXECUTE IMMEDIATE 'DECLARE info VARCHAR2(32767) := ''ok''; ' || p_decl ||
                      ' BEGIN ' || p_code || ' :1 := SUBSTR(info, 1, 4000); END;'
      USING OUT l_info;
    zeile(p_bereich, p_test, 'OK', l_info);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END probe;

  PROCEDURE ddl(p_bereich VARCHAR2, p_test VARCHAR2, p_sql VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_sql;
    zeile(p_bereich, p_test, 'OK', CASE WHEN SQL%ROWCOUNT > 0 THEN SQL%ROWCOUNT || ' Zeilen' END);
  EXCEPTION
    WHEN OTHERS THEN
      zeile(p_bereich, p_test, 'WIRFT', stapel);
  END ddl;

  PROCEDURE notiz(p_bereich VARCHAR2, p_test VARCHAR2, p_info VARCHAR2) IS
  BEGIN
    zeile(p_bereich, p_test, 'INFO', p_info);
  END notiz;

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
END nachlauf7;
/
SHOW ERRORS

-- ---------------------------------------------------------------------------
PROMPT
PROMPT === B1 Spalten an die Test-Schemata binden ===
DECLARE
  TYPE t_texte IS TABLE OF VARCHAR2(200);
  l_nr  t_texte := t_texte('S1', 'S2', 'S3', 'S4', 'S5');
  l_url t_texte := t_texte('urn:ordx:nachlauf7:1',
                           'http://xmlns.ordx.local/nachlauf7/medium2.xsd',
                           'http://xmlns.ordx.local/nachlauf7/medium3.xsd',
                           'urn:ordx:nachlauf7:4',
                           'http://xmlns.ordx.local/nachlauf7/medium5.xsd');
  l_ns  t_texte := t_texte('urn:ordx:nachlauf7:1', 'urn:ordx:nachlauf7:2', 'urn:ordx:nachlauf7:3',
                           'urn:ordx:nachlauf7:4', 'urn:ordx:nachlauf7:5');
  n          NUMBER;
  l_gut      VARCHAR2(400);
  l_schlecht VARCHAR2(400);
  l_tab      VARCHAR2(30);
BEGIN
  nachlauf7.kopf;
  FOR i IN 1 .. l_nr.COUNT LOOP
    SELECT COUNT(*) INTO n FROM all_xml_schemas WHERE schema_url = l_url(i);
    IF n = 0 THEN
      nachlauf7.notiz('SCHEMA', l_nr(i) || ' ' || l_url(i), 'nicht registriert (Teil A)');
      CONTINUE;
    END IF;
    IF l_nr(i) = 'S4' THEN
      l_gut      := '<medium xmlns="' || l_ns(i) || '">Brandung</medium>';
      l_schlecht := '<medium xmlns="' || l_ns(i) || '"><x/></medium>';
    ELSE
      l_gut      := '<medium xmlns="' || l_ns(i) || '" version="1"><format>WAVE</format>' ||
                    '<feld name="INAM">Brandung</feld></medium>';
      l_schlecht := '<medium xmlns="' || l_ns(i) || '"><feld name="INAM">x</feld></medium>';
    END IF;
    nachlauf7.probe('GUELTIG', l_nr(i) || ' isSchemaValid: gutes Dokument (erwartet 1)', 'n NUMBER;',
                    'SELECT XMLTYPE(''' || l_gut || ''').isSchemaValid(''' || l_url(i) || ''', ''medium'') ' ||
                    'INTO n FROM dual; info := ''isSchemaValid = '' || n;');
    nachlauf7.probe('GUELTIG', l_nr(i) || ' isSchemaValid: schlechtes Dokument (erwartet 0)', 'n NUMBER;',
                    'SELECT XMLTYPE(''' || l_schlecht || ''').isSchemaValid(''' || l_url(i) || ''', ''medium'') ' ||
                    'INTO n FROM dual; info := ''isSchemaValid = '' || n;');
    FOR s IN 1 .. 2 LOOP
      l_tab := 'nl7_s' || i || CASE s WHEN 1 THEN 'b' ELSE 'o' END;
      nachlauf7.ddl('BINDEN', l_nr(i) || CASE s WHEN 1 THEN ' binaer' ELSE ' objektrelational' END,
                    'CREATE TABLE ' || l_tab || ' (id NUMBER, x XMLTYPE) XMLTYPE COLUMN x STORE AS ' ||
                    CASE s WHEN 1 THEN 'BINARY XML' ELSE 'OBJECT RELATIONAL' END ||
                    ' XMLSCHEMA "' || l_url(i) || '" ELEMENT "medium"');
      SELECT COUNT(*) INTO n FROM user_tables WHERE table_name = UPPER(l_tab);
      IF n > 0 THEN
        nachlauf7.ddl('EINFUEGEN', l_nr(i) || ' ' || l_tab || ': gutes Dokument',
                      'INSERT INTO ' || l_tab || ' VALUES (1, XMLTYPE(''' || l_gut || '''))');
        nachlauf7.ddl('EINFUEGEN', l_nr(i) || ' ' || l_tab || ': schlechtes Dokument (erwartet WIRFT)',
                      'INSERT INTO ' || l_tab || ' VALUES (2, XMLTYPE(''' || l_schlecht || '''))');
        nachlauf7.probe('LESEN', l_nr(i) || ' ' || l_tab || ': Text und isSchemaValid je Zeile', 't VARCHAR2(4000);',
                        'SELECT LISTAGG(x.id || '': '' || XMLCAST(XMLQUERY(''string(/*)'' PASSING x.x RETURNING CONTENT) ' ||
                        'AS VARCHAR2(200)) || '' gueltig='' || x.x.isSchemaValid(), ''; '') WITHIN GROUP (ORDER BY x.id) ' ||
                        'INTO t FROM ' || l_tab || ' x; info := NVL(t, ''keine Zeilen'');');
      END IF;
    END LOOP;
  END LOOP;
  COMMIT;
  nachlauf7.summe('B1');
END;
/

-- ---------------------------------------------------------------------------
PROMPT
PROMPT === B2 Tabelle wie KA_METADATEN: Spalten an ordimage, exif, iptc, xmp (objektrelational) ===
DECLARE
  c_exif CONSTANT VARCHAR2(4000) :=
    '<exifMetadata xmlns="http://xmlns.oracle.com/ord/meta/exif"><TiffIfd>' ||
    '<ImageDescription tag="270">Leuchtturm Westerheversand im Morgenlicht</ImageDescription>' ||
    '<Make tag="271">Kuestenarchiv</Make><Model tag="272">MedienGenerator</Model>' ||
    '<XResolution tag="282">72</XResolution><YResolution tag="283">72</YResolution>' ||
    '<ResolutionUnit tag="296">inches</ResolutionUnit><DateTime tag="306">2026-09-12T07:13:00</DateTime>' ||
    '<Artist tag="315">Kuestenarchiv ORD_DEMO</Artist><Copyright tag="33432">frei - synthetisch erzeugt</Copyright>' ||
    '</TiffIfd><ExifIfd tag="34665"><DateTimeOriginal tag="36867">2026-09-12T07:13:00</DateTimeOriginal></ExifIfd>' ||
    '<GpsIfd tag="34853"><GPSLatitudeRef tag="1">North latitude</GPSLatitudeRef><GPSLatitude tag="2">54.373</GPSLatitude>' ||
    '<GPSLongitudeRef tag="3">East longitude</GPSLongitudeRef><GPSLongitude tag="4">8.641</GPSLongitude>' ||
    '<GPSMapDatum tag="18">WGS-84</GPSMapDatum></GpsIfd></exifMetadata>';
  c_iptc CONSTANT VARCHAR2(4000) :=
    '<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc"><recordVersion>4</recordVersion>' ||
    '<objectName>Leuchtturm Westerheversand</objectName><keyword>Nordsee</keyword><keyword>Leuchtturm</keyword>' ||
    '<byline><author>Kuestenarchiv ORD_DEMO</author></byline><city>Westerhever</city>' ||
    '<provinceState>Schleswig-Holstein</provinceState><country>Deutschland</country>' ||
    '<copyright>frei - synthetisch erzeugt</copyright><caption>Leuchtturm im Morgenlicht</caption></iptcMetadata>';
  -- XMP aus der Datei (ka_roh.inhalt): rdf:RDF ... /rdf:RDF in xmpMetadata
  c_xmp_aus CONSTANT VARCHAR2(1000) :=
    'SELECT inhalt, eigenschaften INTO b, o FROM ka_roh r JOIN ka_medium km ON km.medium_id = r.medium_id ' ||
    'WHERE km.kennung = :k; ' ||
    'a := DBMS_LOB.INSTR(b, UTL_RAW.CAST_TO_RAW(''<rdf:RDF'')); ' ||
    'e := DBMS_LOB.INSTR(b, UTL_RAW.CAST_TO_RAW(''</rdf:RDF>''), a) + 10; ' ||
    'r := ''<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">'' || ' ||
    'UTL_I18N.RAW_TO_CHAR(DBMS_LOB.SUBSTR(b, e - a, a), ''AL32UTF8'') || ''</xmpMetadata>''; ';
  c_decl CONSTANT VARCHAR2(200) := 'b BLOB; o XMLTYPE; a INTEGER; e INTEGER; r VARCHAR2(32767); n NUMBER; t VARCHAR2(4000);';
  l_url VARCHAR2(200);
  FUNCTION xmp(p_kennung VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(c_xmp_aus, ':k', '''' || p_kennung || '''');
  END xmp;
BEGIN
  nachlauf7.kopf;
  nachlauf7.ddl('BINDEN', 'NL7_META: vier Spalten objektrelational in einer Tabelle',
                'CREATE TABLE nl7_meta (id NUMBER PRIMARY KEY, titel VARCHAR2(200), ' ||
                'ordimage XMLTYPE, exif XMLTYPE, iptc XMLTYPE, xmp XMLTYPE, suche VARCHAR2(1), suche2 VARCHAR2(1)) ' ||
                'XMLTYPE COLUMN ordimage STORE AS OBJECT RELATIONAL ' ||
                'XMLSCHEMA "http://xmlns.oracle.com/ord/meta/ordimage" ELEMENT "ordImageAttributes" ' ||
                'XMLTYPE COLUMN exif STORE AS OBJECT RELATIONAL ' ||
                'XMLSCHEMA "http://xmlns.oracle.com/ord/meta/exif" ELEMENT "exifMetadata" ' ||
                'XMLTYPE COLUMN iptc STORE AS OBJECT RELATIONAL ' ||
                'XMLSCHEMA "http://xmlns.oracle.com/ord/meta/iptc" ELEMENT "iptcMetadata" ' ||
                'XMLTYPE COLUMN xmp STORE AS OBJECT RELATIONAL ' ||
                'XMLSCHEMA "http://xmlns.oracle.com/ord/meta/xmp" ELEMENT "xmpMetadata"');
  -- dazu eine binaere Spalte am ersten binaer registrierten Test-Schema
  SELECT MIN(schema_url) KEEP (DENSE_RANK FIRST ORDER BY CASE WHEN schema_url LIKE 'http%' THEN 0 ELSE 1 END, schema_url)
    INTO l_url
    FROM all_xml_schemas
   WHERE schema_url LIKE '%nachlauf7%' AND binary = 'YES' AND schema_url NOT LIKE '%:4';
  IF l_url IS NULL THEN
    nachlauf7.notiz('BINDEN', 'NL7_META.medium binaer am Test-Schema', 'kein binaeres Test-Schema registriert (Teil A)');
  ELSE
    nachlauf7.ddl('BINDEN', 'NL7_META.medium binaer an ' || l_url,
                  'ALTER TABLE nl7_meta ADD (medium XMLTYPE) XMLTYPE COLUMN medium STORE AS BINARY XML ' ||
                  'XMLSCHEMA "' || l_url || '" ELEMENT "medium"');
  END IF;

  nachlauf7.probe('EINFUEGEN', 'Zeile 1: B01 mit ordimage (KA_ROH), EXIF, IPTC, XMP aus der Datei', c_decl,
                  xmp('B01') ||
                  'INSERT INTO nl7_meta (id, titel, ordimage, exif, iptc, xmp, suche, suche2) VALUES (1, ' ||
                  '''Leuchtturm Westerheversand im Morgenlicht'', o, XMLTYPE(''' || c_exif || '''), ' ||
                  'XMLTYPE(''' || c_iptc || '''), XMLTYPE(r), ''1'', ''1''); info := LENGTH(r) || '' Zeichen XMP'';');
  nachlauf7.probe('EINFUEGEN', 'Zeile 2: B04 (PNG) mit ordimage und XMP', c_decl,
                  xmp('B04') ||
                  'INSERT INTO nl7_meta (id, titel, ordimage, xmp, suche, suche2) VALUES (2, ' ||
                  'UNISTR(''Alter Leuchtturm Travem\00FCnde am Mittag''), o, XMLTYPE(r), ''1'', ''1''); ' ||
                  'info := LENGTH(r) || '' Zeichen XMP'';');
  IF l_url IS NOT NULL THEN
    nachlauf7.ddl('EINFUEGEN', 'Zeile 1: medium (binaer, Test-Schema)',
                  'UPDATE nl7_meta SET medium = XMLTYPE(''<medium xmlns="' ||
                  REPLACE(REPLACE(l_url, 'http://xmlns.ordx.local/nachlauf7/medium', 'urn:ordx:nachlauf7:'), '.xsd', '') ||
                  '" version="1"><format>JFIF</format><feld name="titel">Leuchtturm</feld></medium>'') WHERE id = 1');
  END IF;
  COMMIT;

  nachlauf7.probe('RUNDREISE', 'XMP B01: gespeichert gleich eingefuegt (deep-equal)?', c_decl,
                  xmp('B01') ||
                  'SELECT XMLCAST(XMLQUERY(''deep-equal($a, $b)'' PASSING m.xmp AS "a", XMLTYPE(r) AS "b" ' ||
                  'RETURNING CONTENT) AS VARCHAR2(10)), LENGTH(XMLSERIALIZE(CONTENT m.xmp AS CLOB)) ' ||
                  'INTO t, n FROM nl7_meta m WHERE m.id = 1; ' ||
                  'info := ''deep-equal '' || t || '', eingefuegt '' || LENGTH(r) || '', gespeichert '' || n || '' Zeichen'';');
  nachlauf7.probe('RUNDREISE', 'XMP B01: Namensraeume an rdf:Description erhalten?', 'c CLOB;',
                  'SELECT XMLSERIALIZE(CONTENT m.xmp AS CLOB) INTO c FROM nl7_meta m WHERE m.id = 1; ' ||
                  'info := ''xmlns:photoshop an Stelle '' || DBMS_LOB.INSTR(c, ''xmlns:photoshop'') || '', Anfang: '' || ' ||
                  'DBMS_LOB.SUBSTR(c, 400, 1);');
  nachlauf7.probe('LESEN', 'XMP: Titel, Ort, Schlagworte, Breite (XQuery)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(m.id || ': ' || XMLCAST(XMLQUERY(
                       'declare namespace rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#";
                        declare namespace dc="http://purl.org/dc/elements/1.1/";
                        declare namespace photoshop="http://ns.adobe.com/photoshop/1.0/";
                        declare namespace exif="http://ns.adobe.com/exif/1.0/";
                        concat(string((//dc:title//rdf:li)[1]), " | ", string(//photoshop:City), " | ",
                               string-join(//dc:subject//rdf:li, ","), " | ", string(//exif:GPSLatitude))'
                       PASSING m.xmp RETURNING CONTENT) AS VARCHAR2(1000)), '; ') WITHIN GROUP (ORDER BY m.id)
                       INTO t FROM nl7_meta m WHERE m.xmp IS NOT NULL;
                     info := t;~');
  nachlauf7.probe('LESEN', 'EXIF: Make, DateTime, GPSLatitude als Zahl', 't VARCHAR2(400); n NUMBER;',
                  q'~SELECT XMLCAST(XMLQUERY('declare default element namespace "http://xmlns.oracle.com/ord/meta/exif";
                                              concat(/exifMetadata/TiffIfd/Make, " ", /exifMetadata/TiffIfd/DateTime)'
                                            PASSING m.exif RETURNING CONTENT) AS VARCHAR2(400)),
                            XMLCAST(XMLQUERY('declare default element namespace "http://xmlns.oracle.com/ord/meta/exif";
                                              /exifMetadata/GpsIfd/GPSLatitude/text()'
                                            PASSING m.exif RETURNING CONTENT) AS NUMBER)
                       INTO t, n FROM nl7_meta m WHERE m.id = 1;
                     info := t || ', Breite ' || TO_CHAR(n, 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,''');~');
  nachlauf7.probe('LESEN', 'IPTC: Schlagworte (XMLTABLE)', 't VARCHAR2(400);',
                  q'~SELECT LISTAGG(k.wort, ',') WITHIN GROUP (ORDER BY k.nr) INTO t
                       FROM nl7_meta m,
                            XMLTABLE(XMLNAMESPACES(DEFAULT 'http://xmlns.oracle.com/ord/meta/iptc'),
                                     '/iptcMetadata/keyword' PASSING m.iptc
                                     COLUMNS nr FOR ORDINALITY, wort VARCHAR2(100) PATH '.') k
                      WHERE m.id = 1;
                     info := t;~');
  nachlauf7.probe('LESEN', 'ordimage: Breite x Hoehe, Format', 't VARCHAR2(400);',
                  q'~SELECT LISTAGG(m.id || ': ' || XMLCAST(XMLQUERY(
                       'declare default element namespace "http://xmlns.oracle.com/ord/meta/ordimage";
                        concat(/ordImageAttributes/width, "x", /ordImageAttributes/height, " ", /ordImageAttributes/fileFormat)'
                       PASSING m.ordimage RETURNING CONTENT) AS VARCHAR2(100)), '; ') WITHIN GROUP (ORDER BY m.id)
                       INTO t FROM nl7_meta m;
                     info := t;~');
  nachlauf7.probe('LESEN', 'XMLSequenceType aus einer Zeile (wie getMetadata)', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), LISTAGG(XMLCAST(XMLQUERY('fn:namespace-uri($x/*)' PASSING s.COLUMN_VALUE AS "x"
                                                            RETURNING CONTENT) AS VARCHAR2(100)), ' ')
                                     WITHIN GROUP (ORDER BY NULL)
                       INTO n, t
                       FROM nl7_meta m, TABLE(SYS.XMLSequenceType(m.ordimage, m.exif, m.iptc, m.xmp)) s
                      WHERE m.id = 1;
                     info := n || ' Dokumente: ' || t;~');
  nachlauf7.probe('GUELTIG', 'isSchemaValid der Zeilen 1 und 2 (ordimage exif iptc xmp)', 't VARCHAR2(400);',
                  q'~SELECT LISTAGG(m.id || ': ' || m.ordimage.isSchemaValid() || ' ' || NVL(TO_CHAR(m.exif.isSchemaValid()), '-') ||
                                    ' ' || NVL(TO_CHAR(m.iptc.isSchemaValid()), '-') || ' ' || m.xmp.isSchemaValid(), '; ')
                            WITHIN GROUP (ORDER BY m.id)
                       INTO t FROM nl7_meta m WHERE m.id IN (1, 2);
                     info := t;~');

  -- Was prueft die objektrelationale Speicherung beim Einfuegen?
  nachlauf7.ddl('PRUEFUNG', 'EXIF mit fremdem Element (Zeile 11)',
                'INSERT INTO nl7_meta (id, exif) VALUES (11, XMLTYPE(''' ||
                REPLACE(c_exif, '<Make tag="271">', '<Marke tag="1">x</Marke><Make tag="271">') || '''))');
  nachlauf7.ddl('PRUEFUNG', 'EXIF: ExifIfd ohne Pflichtattribut tag (Zeile 12)',
                'INSERT INTO nl7_meta (id, exif) VALUES (12, XMLTYPE(''' ||
                REPLACE(c_exif, '<ExifIfd tag="34665">', '<ExifIfd>') || '''))');
  nachlauf7.ddl('PRUEFUNG', 'EXIF: Breite 95 (Schema erlaubt 0..90, Zeile 13)',
                'INSERT INTO nl7_meta (id, exif) VALUES (13, XMLTYPE(''' ||
                REPLACE(c_exif, '>54.373<', '>95<') || '''))');
  nachlauf7.ddl('PRUEFUNG', 'IPTC: urgency 1 (Schema: groesser als 1, Zeile 15)',
                'INSERT INTO nl7_meta (id, iptc) VALUES (15, XMLTYPE(''' ||
                REPLACE(c_iptc, '<keyword>Nordsee', '<urgency>1</urgency><keyword>Nordsee') || '''))');
  nachlauf7.ddl('PRUEFUNG', 'IPTC: Reihenfolge vertauscht, city vor keyword (Zeile 16)',
                'INSERT INTO nl7_meta (id, iptc) VALUES (16, XMLTYPE(''<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc">' ||
                '<city>Westerhever</city><keyword>Nordsee</keyword></iptcMetadata>''))');
  nachlauf7.ddl('PRUEFUNG', 'XMP: Kind nicht aus dem RDF-Namensraum (Zeile 17)',
                'INSERT INTO nl7_meta (id, xmp) VALUES (17, XMLTYPE(''<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">' ||
                '<kaputt/></xmpMetadata>''))');
  nachlauf7.ddl('PRUEFUNG', 'XMP: zwei rdf:RDF (Schema: genau eines, Zeile 18)',
                'INSERT INTO nl7_meta (id, xmp) VALUES (18, XMLTYPE(''<xmpMetadata xmlns="http://xmlns.oracle.com/ord/meta/xmp">' ||
                '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/>' ||
                '<rdf:RDF xmlns:rdf="http://www.w3.org/1999/02/22-rdf-syntax-ns#"/></xmpMetadata>''))');
  COMMIT;
  nachlauf7.probe('PRUEFUNG', 'eingefuegte Pruefzeilen und isSchemaValid', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(m.id || ':' || COALESCE(TO_CHAR(m.exif.isSchemaValid()), TO_CHAR(m.iptc.isSchemaValid()),
                                                         TO_CHAR(m.xmp.isSchemaValid())), ' ') WITHIN GROUP (ORDER BY m.id)
                       INTO t FROM nl7_meta m WHERE m.id > 10;
                     info := NVL(t, 'keine');~');
  nachlauf7.ddl('PRUEFUNG', 'Pruefzeilen wieder loeschen', 'DELETE FROM nl7_meta WHERE id > 10');
  COMMIT;
  nachlauf7.ddl('PRUEFUNG', 'CHECK (XMLIsValid(exif) = 1) anlegen',
                'ALTER TABLE nl7_meta ADD CONSTRAINT nl7_meta_exif_ck CHECK (exif IS NULL OR XMLIsValid(exif) = 1)');
  nachlauf7.ddl('PRUEFUNG', 'mit CHECK: ExifIfd ohne tag (erwartet WIRFT)',
                'INSERT INTO nl7_meta (id, exif) VALUES (12, XMLTYPE(''' ||
                REPLACE(c_exif, '<ExifIfd tag="34665">', '<ExifIfd>') || '''))');
  nachlauf7.ddl('PRUEFUNG', 'mit CHECK: gueltiges EXIF (erwartet OK)',
                'INSERT INTO nl7_meta (id, exif) VALUES (19, XMLTYPE(''' || c_exif || '''))');
  ROLLBACK;
  nachlauf7.summe('B2');
END;
/

-- ---------------------------------------------------------------------------
PROMPT
PROMPT === B3 Volltext ueber mehrere XMLType-Spalten mit Pfaden ===
BEGIN
  nachlauf7.kopf;
  nachlauf7.probe('TEXT', 'Lexer nl7_lex (einfach) und MULTI_COLUMN_DATASTORE titel, xmp, exif, iptc', NULL,
                  q'~ctx_ddl.create_preference('nl7_lex', 'BASIC_LEXER');
                     ctx_ddl.set_attribute('nl7_lex', 'mixed_case', 'NO');
                     ctx_ddl.create_preference('nl7_mcds', 'MULTI_COLUMN_DATASTORE');
                     ctx_ddl.set_attribute('nl7_mcds', 'columns', 'titel, xmp, exif, iptc');~');
  nachlauf7.ddl('TEXT', 'Index auf suche mit MULTI_COLUMN_DATASTORE, PATH_SECTION_GROUP, SYNC (ON COMMIT)',
                'CREATE INDEX nl7_meta_ix ON nl7_meta (suche) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                'PARAMETERS (''DATASTORE nl7_mcds SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER nl7_lex SYNC (ON COMMIT)'')');
  nachlauf7.probe('TEXT', 'Dokument, das der Datastore baut (CTX_DOC.FILTER, Zeile 1)', 'c CLOB;',
                  q'~DBMS_LOB.CREATETEMPORARY(c, TRUE);
                     ctx_doc.filter('nl7_meta_ix', '1', c, FALSE);
                     info := DBMS_LOB.GETLENGTH(c) || ' Zeichen: ' || DBMS_LOB.SUBSTR(c, 700, 1);~');
  nachlauf7.probe('TEXT', 'USER_DATASTORE: Prozedur nl7_dokument', NULL,
                  q'~EXECUTE IMMEDIATE '
                       CREATE OR REPLACE PROCEDURE nl7_dokument(rid IN ROWID, doc IN OUT NOCOPY CLOB) AS
                         l CLOB;
                       BEGIN
                         FOR m IN (SELECT titel, xmp, exif, iptc FROM nl7_meta WHERE ROWID = rid) LOOP
                           l := ''<ka><titel>'' || DBMS_XMLGEN.CONVERT(m.titel) || ''</titel>'';
                           IF m.xmp IS NOT NULL THEN l := l || m.xmp.getClobVal(); END IF;
                           IF m.exif IS NOT NULL THEN l := l || m.exif.getClobVal(); END IF;
                           IF m.iptc IS NOT NULL THEN l := l || m.iptc.getClobVal(); END IF;
                           l := l || ''</ka>'';
                         END LOOP;
                         DBMS_LOB.TRIM(doc, 0);
                         IF l IS NOT NULL THEN DBMS_LOB.APPEND(doc, l); END IF;
                       END;';
                     ctx_ddl.create_preference('nl7_uds', 'USER_DATASTORE');
                     ctx_ddl.set_attribute('nl7_uds', 'procedure', 'nl7_dokument');
                     ctx_ddl.set_attribute('nl7_uds', 'output_type', 'CLOB');~');
  nachlauf7.ddl('TEXT', 'Index auf suche2 mit USER_DATASTORE, PATH_SECTION_GROUP, SYNC (ON COMMIT)',
                'CREATE INDEX nl7_meta2_ix ON nl7_meta (suche2) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                'PARAMETERS (''DATASTORE nl7_uds SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER nl7_lex SYNC (ON COMMIT)'')');
  nachlauf7.probe('TEXT', 'Dokument, das USER_DATASTORE baut (CTX_DOC.FILTER, Zeile 1)', 'c CLOB;',
                  q'~DBMS_LOB.CREATETEMPORARY(c, TRUE);
                     ctx_doc.filter('nl7_meta2_ix', '1', c, FALSE);
                     info := DBMS_LOB.GETLENGTH(c) || ' Zeichen: ' || DBMS_LOB.SUBSTR(c, 300, 1);~');
  nachlauf7.ddl('TEXT', 'Index direkt auf der XMP-Spalte (objektrelational), PATH_SECTION_GROUP',
                'CREATE INDEX nl7_xmp_ix ON nl7_meta (xmp) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                'PARAMETERS (''SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER nl7_lex SYNC (ON COMMIT)'')');
  nachlauf7.probe('TEXT', 'Fehler beim Indizieren (CTX_USER_INDEX_ERRORS)', 'n NUMBER; t VARCHAR2(4000);',
                  q'~SELECT COUNT(*), MAX(err_index_name || ': ' || err_text) INTO n, t FROM ctx_user_index_errors;
                     info := n || ' Fehler ' || t;~');
  nachlauf7.summe('B3');
END;
/
DECLARE
  TYPE t_texte IS TABLE OF VARCHAR2(200);
  l_fragen t_texte := t_texte('Westerhever', 'Westerhever INPATH(//photoshop:City)', 'Westerhever INPATH(//City)',
                              'Westerhever INPATH(//city)', 'Kuestenarchiv INPATH(//Make)',
                              'Leuchtturm INPATH(//titel)', 'Leuchtturm INPATH(//TITEL)', 'Leuchtturm INPATH(/ka/titel)',
                              'Nordsee INPATH(//keyword)', 'Nordsee INPATH(//dc:subject)', 'HASPATH(//GpsIfd)',
                              'Mittag INPATH(//dc:title)');
  PROCEDURE suche(p_index VARCHAR2, p_spalte VARCHAR2) IS
  BEGIN
    FOR i IN 1 .. l_fragen.COUNT LOOP
      nachlauf7.probe('SUCHE', p_index || ': ' || l_fragen(i),
                      't VARCHAR2(400); f VARCHAR2(400) := ''' || l_fragen(i) || ''';',
                      'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_meta ' ||
                      'WHERE CONTAINS(' || p_spalte || ', f) > 0; info := ''Treffer: '' || NVL(t, ''keine'');');
    END LOOP;
  END suche;
BEGIN
  nachlauf7.kopf;
  suche('MULTI_COLUMN', 'suche');
  suche('USER_DATASTORE', 'suche2');
  suche('XMP-Spalte', 'xmp');
  nachlauf7.summe('B3 Suche');
END;
/
PROMPT --- Nachziehen: Zeile 2 bekommt IPTC mit city Westerhever, dann COMMIT
DECLARE
  TYPE t_texte IS TABLE OF VARCHAR2(200);
  l_fragen t_texte := t_texte('Westerhever INPATH(//city)', 'Westerhever');
BEGIN
  nachlauf7.kopf;
  nachlauf7.ddl('SYNC', 'UPDATE Zeile 2: iptc, suche, suche2',
                q'~UPDATE nl7_meta SET iptc = XMLTYPE('<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc"><keyword>Ostsee</keyword><city>Westerhever</city></iptcMetadata>'),
                          suche = '1', suche2 = '1' WHERE id = 2~');
  COMMIT;
  FOR i IN 1 .. l_fragen.COUNT LOOP
    nachlauf7.probe('SYNC', 'nach COMMIT, MULTI_COLUMN: ' || l_fragen(i) || ' (erwartet 1,2)',
                    't VARCHAR2(400); f VARCHAR2(400) := ''' || l_fragen(i) || ''';',
                    'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_meta ' ||
                    'WHERE CONTAINS(suche, f) > 0; info := ''Treffer: '' || NVL(t, ''keine'');');
    nachlauf7.probe('SYNC', 'nach COMMIT, USER_DATASTORE: ' || l_fragen(i) || ' (erwartet 1,2)',
                    't VARCHAR2(400); f VARCHAR2(400) := ''' || l_fragen(i) || ''';',
                    'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_meta ' ||
                    'WHERE CONTAINS(suche2, f) > 0; info := ''Treffer: '' || NVL(t, ''keine'');');
  END LOOP;
  nachlauf7.ddl('SYNC', 'UPDATE Zeile 2: nur iptc (suche bleibt), COMMIT',
                q'~UPDATE nl7_meta SET iptc = XMLTYPE('<iptcMetadata xmlns="http://xmlns.oracle.com/ord/meta/iptc"><keyword>Ostsee</keyword><city>Friedrichskoog</city></iptcMetadata>') WHERE id = 2~');
  COMMIT;
  nachlauf7.probe('SYNC', 'ohne Aenderung an suche: Friedrichskoog INPATH(//city) (zeigt, ob nachgezogen wird)',
                  't VARCHAR2(400);',
                  q'~SELECT LISTAGG(id, ',') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_meta
                      WHERE CONTAINS(suche, 'Friedrichskoog INPATH(//city)') > 0;
                     info := 'Treffer: ' || NVL(t, 'keine');~');
  nachlauf7.summe('B3 Nachziehen');
END;
/

-- ---------------------------------------------------------------------------
PROMPT
PROMPT === B4 Komposita: fuenf Lexer, Tokens im Index, Suchen ===
DECLARE
  TYPE t_texte IS TABLE OF VARCHAR2(400);
  l_was t_texte := t_texte('K1 composite GERMAN',
                           'K2 composite + alternate_spelling GERMAN',
                           'K3 composite + base_letter YES',
                           'K4 composite + alternate_spelling + base_letter + index_stems (wie Inventar)',
                           'K5 composite + index_stems GERMAN');
  PROCEDURE lexer(p_nr PLS_INTEGER) IS
    l_name VARCHAR2(30) := 'nl7_k' || p_nr || '_lex';
    l_code VARCHAR2(4000);
  BEGIN
    l_code := 'ctx_ddl.create_preference(''' || l_name || ''', ''BASIC_LEXER''); ' ||
              'ctx_ddl.set_attribute(''' || l_name || ''', ''composite'', ''GERMAN''); ' ||
              'ctx_ddl.set_attribute(''' || l_name || ''', ''mixed_case'', ''NO''); ';
    IF p_nr IN (2, 4) THEN
      l_code := l_code || 'ctx_ddl.set_attribute(''' || l_name || ''', ''alternate_spelling'', ''GERMAN''); ';
    END IF;
    IF p_nr IN (3, 4) THEN
      l_code := l_code || 'ctx_ddl.set_attribute(''' || l_name || ''', ''base_letter'', ''YES''); ';
    END IF;
    IF p_nr IN (4, 5) THEN
      l_code := l_code || 'ctx_ddl.set_attribute(''' || l_name || ''', ''index_stems'', ''GERMAN''); ';
    END IF;
    nachlauf7.probe('LEXER', l_was(p_nr), NULL, l_code);
    nachlauf7.ddl('LEXER', 'K' || p_nr || ' Tabelle', 'CREATE TABLE nl7_k' || p_nr || ' (id NUMBER PRIMARY KEY, txt CLOB)');
    nachlauf7.ddl('LEXER', 'K' || p_nr || ' Zeilen',
                  'INSERT INTO nl7_k' || p_nr || ' ' ||
                  'SELECT 1, UNISTR(''Der Leuchtturmw\00E4rter z\00E4hlt Seehunde auf der Sandbank.'') FROM dual UNION ALL ' ||
                  'SELECT 2, ''Beobachtungsprotokoll der Seehundstation Friedrichskoog.'' FROM dual UNION ALL ' ||
                  'SELECT 3, UNISTR(''Merkblatt: Leuchtt\00FCrme im K\00FCstenarchiv.'') FROM dual UNION ALL ' ||
                  'SELECT 4, ''Deichwanderung durch die Salzwiesen bei Westerhever.'' FROM dual UNION ALL ' ||
                  'SELECT 5, ''Der Leuchtturmwaerter zaehlt Seehunde.'' FROM dual');
    COMMIT;
    nachlauf7.ddl('LEXER', 'K' || p_nr || ' Index',
                  'CREATE INDEX nl7_k' || p_nr || '_ix ON nl7_k' || p_nr || ' (txt) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                  'PARAMETERS (''LEXER ' || l_name || ''')');
  END lexer;
BEGIN
  nachlauf7.kopf;
  FOR k IN 1 .. 5 LOOP
    lexer(k);
  END LOOP;
  nachlauf7.summe('B4 Aufbau');
END;
/
DECLARE
BEGIN
  nachlauf7.kopf;
  FOR k IN 1 .. 5 LOOP
    nachlauf7.probe('TOKENS', 'K' || k || ': Tokens mit TURM, RTER, STATION, PROTOKOLL, WIESE, WANDER, SEEHUND, ZA', 't VARCHAR2(4000);',
                    'SELECT LISTAGG(tt, '' '' ON OVERFLOW TRUNCATE) WITHIN GROUP (ORDER BY tt) INTO t FROM ' ||
                    '(SELECT DISTINCT token_text || CASE WHEN token_type <> 0 THEN ''/'' || token_type END tt ' ||
                    '   FROM dr$nl7_k' || k || '_ix$i ' ||
                    '  WHERE REGEXP_LIKE(token_text, ''TURM|RTER|STATION|PROTOKOLL|WIESE|WANDER|SEEHUND|^Z.{1,2}HL|BEOBACHT|DEICH'')); ' ||
                    'info := t;');
  END LOOP;
  nachlauf7.summe('B4 Tokens');
END;
/
DECLARE
BEGIN
  nachlauf7.kopf;
  DBMS_OUTPUT.PUT_LINE('Zeilen: 1 Leuchtturmwaerter (mit ae als Umlaut) zaehlt Seehunde | 2 Beobachtungsprotokoll der Seehundstation |');
  DBMS_OUTPUT.PUT_LINE('        3 Merkblatt: Leuchttuerme (Umlaut) | 4 Deichwanderung durch die Salzwiesen | 5 Leuchtturmwaerter (ae geschrieben)');
  FOR k IN 1 .. 5 LOOP
    nachlauf7.probe('SUCHE', 'K' || k,
                    'TYPE tq IS TABLE OF VARCHAR2(100); ' ||
                    'q tq := tq(''Leuchtturm'', ''Turm'', UNISTR(''W\00E4rter''), ''Waerter'', ''Station'', ''Protokoll'', ' ||
                    '''Beobachtung'', ''Wanderung'', ''Deich'', ''Wiesen'', ''Seehund'', ''Seehunde'', ' ||
                    'UNISTR(''Leucht\00FCrme''), ''Leuchttuerme'', ''$Leuchtturm'', ''%turm%''); ' ||
                    'w VARCHAR2(100); t VARCHAR2(400);',
                    'info := NULL; FOR i IN 1 .. q.COUNT LOOP w := q(i); BEGIN ' ||
                    'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_k' || k || ' ' ||
                    'WHERE CONTAINS(txt, w) > 0; EXCEPTION WHEN OTHERS THEN t := ''ORA'' || SQLCODE; END; ' ||
                    'info := info || w || ''='' || NVL(t, ''-'') || ''  ''; END LOOP;');
  END LOOP;
  nachlauf7.summe('B4 Suche');
END;
/

-- ---------------------------------------------------------------------------
PROMPT
PROMPT === B5 XML in der OJVM: SAX wie in der Engine, DOM, XPath, StAX, Transformer ===
BEGIN
  nachlauf7.kopf;
  nachlauf7.ddl('OJVM', 'Java-Quelle Nachlauf7Xml',
                q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED "Nachlauf7Xml" AS
public class Nachlauf7Xml {

    /** Sammelt photoshop:City und rdf:li; laedt nichts von aussen (wie XmlPruefung.KeinLaden). */
    static final class Sammler extends org.xml.sax.helpers.DefaultHandler implements org.xml.sax.EntityResolver {
        int elemente;
        String ort;
        final java.util.List<String> li = new java.util.ArrayList<String>();
        private StringBuilder text;

        @Override
        public org.xml.sax.InputSource resolveEntity(String publicId, String systemId) {
            return new org.xml.sax.InputSource(new java.io.StringReader(""));
        }

        @Override
        public void startElement(String uri, String local, String q, org.xml.sax.Attributes a) {
            elemente++;
            text = new StringBuilder();
        }

        @Override
        public void characters(char[] c, int o, int n) {
            if (text != null) {
                text.append(c, o, n);
            }
        }

        @Override
        public void endElement(String uri, String local, String q) {
            if (text != null) {
                if ("http://ns.adobe.com/photoshop/1.0/".equals(uri) && "City".equals(local)) {
                    ort = text.toString();
                }
                if ("http://www.w3.org/1999/02/22-rdf-syntax-ns#".equals(uri) && "li".equals(local)) {
                    li.add(text.toString());
                }
            }
            text = null;
        }
    }

    private static String sax(org.xml.sax.InputSource quelle) {
        StringBuilder s = new StringBuilder();
        try {
            javax.xml.parsers.SAXParserFactory f = javax.xml.parsers.SAXParserFactory.newInstance();
            f.setNamespaceAware(true);
            s.append("SAX ").append(f.getClass().getName());
            try {
                f.setFeature("http://xml.org/sax/features/external-general-entities", false);
                s.append(", ext. Entities aus");
            } catch (Exception e) {
                s.append(", Merkmal ext. Entities unbekannt");
            }
            Sammler h = new Sammler();
            org.xml.sax.XMLReader r = f.newSAXParser().getXMLReader();
            r.setContentHandler(h);
            r.setEntityResolver(h);
            r.setErrorHandler(h);
            r.parse(quelle);
            s.append(", ").append(h.elemente).append(" Elemente, City ").append(h.ort).append(", rdf:li ").append(h.li);
        } catch (Throwable e) {
            s.append(" FEHLER ").append(e);
        }
        return s.toString();
    }

    public static String saxText(String xml) {
        return sax(new org.xml.sax.InputSource(new java.io.StringReader(xml)));
    }

    public static String saxBytes(byte[] b) {
        return sax(new org.xml.sax.InputSource(new java.io.ByteArrayInputStream(b)));
    }

    public static String dom(String xml) {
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
            org.w3c.dom.Document d = f.newDocumentBuilder().parse(
                    new org.xml.sax.InputSource(new java.io.StringReader(xml)));
            s.append(", rdf:li ").append(d.getElementsByTagNameNS(
                    "http://www.w3.org/1999/02/22-rdf-syntax-ns#", "li").getLength());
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
  nachlauf7.probe('OJVM', 'Uebersetzungsfehler (USER_ERRORS)', 't VARCHAR2(4000);',
                  q'~SELECT MAX(text) INTO t FROM user_errors WHERE name = 'Nachlauf7Xml';
                     info := NVL(t, 'keiner');~');
  nachlauf7.ddl('OJVM', 'Aufrufspezifikation nl7_sax_text',
                q'~CREATE OR REPLACE FUNCTION nl7_sax_text(p VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA NAME 'Nachlauf7Xml.saxText(java.lang.String) return java.lang.String';~');
  nachlauf7.ddl('OJVM', 'Aufrufspezifikation nl7_sax_bytes',
                q'~CREATE OR REPLACE FUNCTION nl7_sax_bytes(p RAW) RETURN VARCHAR2 AS LANGUAGE JAVA NAME 'Nachlauf7Xml.saxBytes(byte[]) return java.lang.String';~');
  nachlauf7.ddl('OJVM', 'Aufrufspezifikation nl7_dom',
                q'~CREATE OR REPLACE FUNCTION nl7_dom(p VARCHAR2) RETURN VARCHAR2 AS LANGUAGE JAVA NAME 'Nachlauf7Xml.dom(java.lang.String) return java.lang.String';~');
  nachlauf7.summe('B5 Aufbau');
END;
/
DECLARE
  c_paket CONSTANT VARCHAR2(1000) :=
    'SELECT inhalt INTO b FROM ka_roh r JOIN ka_medium km ON km.medium_id = r.medium_id WHERE km.kennung = ''B01''; ' ||
    'a := DBMS_LOB.INSTR(b, UTL_RAW.CAST_TO_RAW(''<x:xmpmeta'')); ' ||
    'e := DBMS_LOB.INSTR(b, UTL_RAW.CAST_TO_RAW(''</x:xmpmeta>''), a) + 12; ' ||
    'p := DBMS_LOB.SUBSTR(b, e - a, a); ';
  c_decl CONSTANT VARCHAR2(200) := 'b BLOB; a INTEGER; e INTEGER; p RAW(32767);';
BEGIN
  nachlauf7.kopf;
  nachlauf7.probe('OJVM', 'SAX: XMP-Paket aus B01 als Text', c_decl,
                  c_paket || 'info := nl7_sax_text(UTL_I18N.RAW_TO_CHAR(p, ''AL32UTF8''));');
  nachlauf7.probe('OJVM', 'SAX: XMP-Paket aus B01 als Bytes (UTF-8)', c_decl,
                  c_paket || 'info := nl7_sax_bytes(p);');
  nachlauf7.probe('OJVM', 'SAX: dasselbe als UTF-16 mit BOM (Bytes)', c_decl,
                  c_paket || 'info := nl7_sax_bytes(UTL_RAW.CONCAT(HEXTORAW(''FEFF''), ' ||
                  'UTL_I18N.STRING_TO_RAW(UTL_I18N.RAW_TO_CHAR(p, ''AL32UTF8''), ''AL16UTF16'')));');
  nachlauf7.probe('OJVM', 'SAX: ISO-8859-1 mit Deklaration (Bytes)', 'p RAW(2000);',
                  q'~p := UTL_I18N.STRING_TO_RAW('<?xml version="1.0" encoding="ISO-8859-1"?>' ||
                          '<r xmlns:photoshop="http://ns.adobe.com/photoshop/1.0/"><photoshop:City>' ||
                          UNISTR('B\00FCsum') || '</photoshop:City></r>', 'WE8ISO8859P1');
                     info := nl7_sax_bytes(p);~');
  nachlauf7.probe('OJVM', 'SAX: DOCTYPE mit externer Entity (wird nicht geladen)', NULL,
                  q'~info := nl7_sax_text('<!DOCTYPE a [<!ENTITY e SYSTEM "datei-gibt-es-nicht.txt">]><a>&e;</a>');~');
  nachlauf7.probe('OJVM', 'SAX: nicht wohlgeformt (erwartet FEHLER im Text)', NULL,
                  q'~info := nl7_sax_text('<a><b></a>');~');
  nachlauf7.probe('OJVM', 'DOM, XPath, StAX, Transformer: XMP-Paket aus B01', c_decl,
                  c_paket || 'info := nl7_dom(UTL_I18N.RAW_TO_CHAR(p, ''AL32UTF8''));');
  nachlauf7.probe('OJVM', 'DOM: DOCTYPE mit Entity (soll abgewiesen werden)', NULL,
                  q'~info := nl7_dom('<!DOCTYPE a [<!ENTITY e "x">]><a>&e;</a>');~');
  nachlauf7.summe('B5');
END;
/

-- ---------------------------------------------------------------------------
PROMPT
PROMPT === B6 Sprache aller zehn Dokumente; CTX_DOC aus gespeicherten Einheiten ===
BEGIN
  nachlauf7.kopf;
  nachlauf7.probe('TEXT', 'Richtlinien nl7_filter (AUTO_FILTER) und nl7_sprache (AUTO_LEXER)', NULL,
                  q'~ctx_ddl.create_policy('nl7_filter', filter => 'CTXSYS.AUTO_FILTER');
                     ctx_ddl.create_preference('nl7_auto', 'AUTO_LEXER');
                     ctx_ddl.create_policy('nl7_sprache', lexer => 'nl7_auto');~');
  FOR d IN (SELECT km.kennung FROM ka_medium km WHERE km.kennung BETWEEN 'D01' AND 'D10' ORDER BY km.kennung) LOOP
    nachlauf7.probe('SPRACHE', d.kennung || ': POLICY_FILTER, dann POLICY_LANGUAGES am ganzen CLOB',
                    'b BLOB; c CLOB; r ctx_doc.language_tab;',
                    'SELECT x.dokument.source.localData INTO b FROM ka_dokument x JOIN ka_medium km ' ||
                    'ON km.medium_id = x.medium_id WHERE km.kennung = ''' || d.kennung || '''; ' ||
                    'DBMS_LOB.CREATETEMPORARY(c, TRUE); ctx_doc.policy_filter(''nl7_filter'', b, c, TRUE); ' ||
                    'ctx_doc.policy_languages(''nl7_sprache'', c, r); ' ||
                    'info := DBMS_LOB.GETLENGTH(c) || '' Zeichen:''; ' ||
                    'FOR i IN 1 .. LEAST(r.COUNT, 3) LOOP info := info || '' '' || r(i).language || ''='' || r(i).score; END LOOP; ' ||
                    'IF r.COUNT >= 2 THEN info := info || '' (Abstand '' || (r(1).score - r(2).score) || '')''; END IF; ' ||
                    'DBMS_LOB.FREETEMPORARY(c);');
  END LOOP;
  nachlauf7.probe('SPRACHE', 'kurzer Titel: "Logbuch des Kutters Seeschwalbe"', 'r ctx_doc.language_tab;',
                  q'~ctx_doc.policy_languages('nl7_sprache', 'Logbuch des Kutters Seeschwalbe', r);
                     info := r.COUNT || ' Sprachen:';
                     FOR i IN 1 .. LEAST(r.COUNT, 3) LOOP info := info || ' ' || r(i).language || '=' || r(i).score; END LOOP;~');
  nachlauf7.ddl('RECHTE', 'Funktion (Definer Rights) mit ctx_doc.policy_filter',
                q'~CREATE OR REPLACE FUNCTION nl7_filtern(b BLOB) RETURN NUMBER AS t CLOB; BEGIN DBMS_LOB.CREATETEMPORARY(t, TRUE); ctx_doc.policy_filter('nl7_filter', b, t, TRUE); RETURN DBMS_LOB.GETLENGTH(t); END;~');
  nachlauf7.probe('RECHTE', 'nl7_filtern an D09 ausfuehren', 'b BLOB;',
                  q'~SELECT x.dokument.source.localData INTO b FROM ka_dokument x JOIN ka_medium km
                         ON km.medium_id = x.medium_id WHERE km.kennung = 'D09';
                     info := nl7_filtern(b) || ' Zeichen';~');
  nachlauf7.ddl('RECHTE', 'Funktion (Definer Rights) mit ctx_doc.policy_languages',
                q'~CREATE OR REPLACE FUNCTION nl7_spracheig(c CLOB) RETURN VARCHAR2 AS r ctx_doc.language_tab; BEGIN ctx_doc.policy_languages('nl7_sprache', c, r); RETURN r(1).language || '=' || r(1).score; END;~');
  nachlauf7.probe('RECHTE', 'nl7_spracheig ausfuehren', NULL,
                  q'~info := nl7_spracheig(TO_CLOB('Der Leuchtturm steht auf einer Warft in den Salzwiesen vor Westerhever.'));~');
  nachlauf7.probe('RECHTE', 'Rechte an CTX_DOC und CTX_DDL (ALL_TAB_PRIVS)', 't VARCHAR2(4000);',
                  q'~SELECT LISTAGG(table_name || ':' || grantee || ':' || privilege, ', ') WITHIN GROUP (ORDER BY table_name, grantee)
                       INTO t FROM all_tab_privs
                      WHERE table_schema = 'CTXSYS' AND table_name IN ('CTX_DOC', 'CTX_DDL');
                     info := NVL(t, 'keine sichtbar');~');
  nachlauf7.summe('B6');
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
  FOR o IN (SELECT index_name FROM user_indexes WHERE index_name LIKE 'NL7%' AND ityp_name IS NOT NULL) LOOP
    weg('DROP INDEX ' || o.index_name || ' FORCE');
  END LOOP;
  FOR o IN (SELECT table_name FROM user_tables WHERE table_name LIKE 'NL7%' AND table_name NOT LIKE 'DR$%') LOOP
    weg('DROP TABLE ' || o.table_name || ' PURGE');
  END LOOP;
  FOR o IN (SELECT object_name, object_type FROM user_objects
             WHERE object_name LIKE 'NL7%' AND object_type IN ('PROCEDURE', 'FUNCTION')) LOOP
    weg('DROP ' || o.object_type || ' ' || o.object_name);
  END LOOP;
  FOR o IN (SELECT object_name FROM user_objects WHERE object_name = 'Nachlauf7Xml' AND object_type = 'JAVA SOURCE') LOOP
    weg('DROP JAVA SOURCE "Nachlauf7Xml"');
  END LOOP;
  weg('BEGIN ctx_ddl.drop_policy(''nl7_filter''); END;');
  weg('BEGIN ctx_ddl.drop_policy(''nl7_sprache''); END;');
  FOR p IN (SELECT pre_name FROM ctx_user_preferences WHERE pre_name LIKE 'NL7%') LOOP
    weg('BEGIN ctx_ddl.drop_preference(''' || p.pre_name || '''); END;');
  END LOOP;
END;
/
DROP PACKAGE nachlauf7;
COLUMN art FORMAT A20
SELECT object_type AS art, COUNT(*) AS reste
  FROM user_objects
 WHERE object_name LIKE 'NL7%' OR object_name LIKE 'Nachlauf7%' OR object_name = 'NACHLAUF7'
 GROUP BY object_type;
SELECT COUNT(*) AS ctx_reste FROM ctx_user_preferences WHERE pre_name LIKE 'NL7%';

-- ===========================================================================
-- Teil C: Test-Schemata entfernen (als SYS)
-- ===========================================================================

PROMPT
PROMPT === Anmeldung als SYS (Passwort) ===
CONNECT sys@pdborcl AS SYSDBA
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
BEGIN
  FOR s IN (SELECT schema_url, owner FROM dba_xml_schemas WHERE schema_url LIKE '%nachlauf7%') LOOP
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
SELECT COUNT(*) AS schema_reste FROM dba_xml_schemas WHERE schema_url LIKE '%nachlauf7%';

PROMPT
PROMPT === Nachlauf Stufe 7 fertig ===
PROMPT Protokoll: doc/pruefung/stufe7_nachlauf.txt
SPOOL OFF
