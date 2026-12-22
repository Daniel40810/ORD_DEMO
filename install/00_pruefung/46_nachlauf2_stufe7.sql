-- ===========================================================================
-- ORD_DEMO - Stufe 7 / Nachlauf 2 zum Inventar
--
-- 45_nachlauf_stufe7.sql brach bei B5 ab: Die Java-Quelle hatte Zeilen mit
-- @Override am Anfang, SQL*Plus liest so eine Zeile als Skriptaufruf, und
-- WHENEVER OSERROR beendete die Sitzung. Aufraeumen und Teil C liefen nicht.
-- Ausserdem blieb B4 leer (UNISTR liefert NVARCHAR2, UNION ALL mit VARCHAR2
-- wirft ORA-12704), und den Nachzieh-Test in B3 verhinderte der fehlgeschlagene
-- Index mit MULTI_COLUMN_DATASTORE (ORA-29861 bei jedem UPDATE der Tabelle).
--
--   Teil 0 (SYS)       Reste aus 45 zeigen
--   Teil B (ORD_DEMO)  Reste wegraeumen, dann
--     B4  Komposita: fuenf Lexer, Tokens im Index, Suchen (repariert)
--     B7  Nachziehen mit USER_DATASTORE: Aendert sich nur eine Spalte, die
--         der Datastore liest, aber nicht die indizierte Spalte - wird der
--         Index nach COMMIT nachgezogen? Ohne Trigger, mit Trigger, der den
--         gleichen Wert setzt, und mit Trigger, der den Wert wechselt
--     B5  XML in der OJVM (Java-Quelle ohne Annotationen)
--     B6  Sprache aller zehn Dokumente; CTX_DOC aus gespeicherten Einheiten
--   Teil C (SYS)       die Test-Schemata aus 45 entfernen
--
-- Legt nur Testobjekte NL7_... und das Hilfspaket NACHLAUF7 an und entfernt
-- sie am Ende wieder. Bleibend aendert es nichts.
--
-- Aufruf als SYS AS SYSDBA in PDBORCL, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/46_nachlauf2_stufe7.sql
-- SQL*Plus fragt zweimal nach einem Passwort: ORD_DEMO und am Ende SYS.
-- Protokoll: doc/pruefung/stufe7_nachlauf2.txt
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

SPOOL doc/pruefung/stufe7_nachlauf2.txt

PROMPT
PROMPT Nachlauf 2 zum Inventar Stufe 7
PROMPT ===============================
COLUMN container FORMAT A12
COLUMN benutzer  FORMAT A12
COLUMN jetzt     FORMAT A20
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'YYYY-MM-DD HH24:MI:SS') AS jetzt
  FROM dual;

PROMPT
PROMPT === 0 Reste aus 45 (vorher) ===
COLUMN art FORMAT A20
COLUMN name FORMAT A40
SELECT object_type AS art, object_name AS name, status
  FROM dba_objects
 WHERE owner = 'ORD_DEMO'
   AND (object_name LIKE 'NL7%' OR object_name LIKE 'DR$NL7%' OR object_name IN ('NACHLAUF7', 'Nachlauf7Xml'))
 ORDER BY 1, 2;
COLUMN schema_url FORMAT A50
SELECT owner, schema_url, binary FROM dba_xml_schemas WHERE schema_url LIKE '%nachlauf7%' ORDER BY 2;


PROMPT
PROMPT === Anmeldung als ORD_DEMO (Passwort) ===
CONNECT ord_demo@pdborcl
SET SERVEROUTPUT ON SIZE UNLIMITED FORMAT WRAPPED
SET DEFINE OFF
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer
  FROM dual;

PROMPT

-- ===========================================================================
-- Aufraeumen als ORD_DEMO
-- ===========================================================================

PROMPT
PROMPT === Reste aus 45 wegraeumen (Lauf brach bei B5 ab) ===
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
    weg('BEGIN DBMS_JAVA.ENDSESSION_AND_RELATED_STATE; END;');
    weg('DROP JAVA SOURCE "Nachlauf7Xml"');
  END LOOP;
  FOR o IN (SELECT trigger_name FROM user_triggers WHERE trigger_name LIKE 'NL7%') LOOP
    weg('DROP TRIGGER ' || o.trigger_name);
  END LOOP;
  weg('BEGIN ctx_ddl.drop_policy(''nl7_filter''); END;');
  weg('BEGIN ctx_ddl.drop_policy(''nl7_sprache''); END;');
  FOR p IN (SELECT pre_name FROM ctx_user_preferences WHERE pre_name LIKE 'NL7%') LOOP
    weg('BEGIN ctx_ddl.drop_preference(''' || p.pre_name || '''); END;');
  END LOOP;
END;
/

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
                  'SELECT 1, TO_CHAR(UNISTR(''Der Leuchtturmw\00E4rter z\00E4hlt Seehunde auf der Sandbank.'')) FROM dual UNION ALL ' ||
                  'SELECT 2, ''Beobachtungsprotokoll der Seehundstation Friedrichskoog.'' FROM dual UNION ALL ' ||
                  'SELECT 3, TO_CHAR(UNISTR(''Merkblatt: Leuchtt\00FCrme im K\00FCstenarchiv.'')) FROM dual UNION ALL ' ||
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
PROMPT === B7 Nachziehen mit USER_DATASTORE (indizierte Spalte unveraendert?) ===
BEGIN
  nachlauf7.kopf;
  nachlauf7.ddl('SYNC', 'Tabelle NL7_SYNC (titel, meta, suche)',
                'CREATE TABLE nl7_sync (id NUMBER PRIMARY KEY, titel VARCHAR2(200), meta XMLTYPE, suche VARCHAR2(1))');
  nachlauf7.ddl('SYNC', 'Prozedur nl7_sync_dok',
                q'~CREATE OR REPLACE PROCEDURE nl7_sync_dok(rid IN ROWID, doc IN OUT NOCOPY CLOB) AS
                     l CLOB;
                   BEGIN
                     FOR m IN (SELECT titel, meta FROM nl7_sync WHERE ROWID = rid) LOOP
                       l := '<ka><titel>' || DBMS_XMLGEN.CONVERT(m.titel) || '</titel>';
                       IF m.meta IS NOT NULL THEN l := l || m.meta.getClobVal(); END IF;
                       l := l || '</ka>';
                     END LOOP;
                     DBMS_LOB.TRIM(doc, 0);
                     IF l IS NOT NULL THEN DBMS_LOB.APPEND(doc, l); END IF;
                   END;~');
  nachlauf7.probe('SYNC', 'Datastore nl7_sync_uds', NULL,
                  q'~ctx_ddl.create_preference('nl7_sync_uds', 'USER_DATASTORE');
                     ctx_ddl.set_attribute('nl7_sync_uds', 'procedure', 'nl7_sync_dok');
                     ctx_ddl.set_attribute('nl7_sync_uds', 'output_type', 'CLOB');
                     ctx_ddl.create_preference('nl7_sync_lex', 'BASIC_LEXER');~');
  nachlauf7.ddl('SYNC', 'Zeile 1',
                q'~INSERT INTO nl7_sync VALUES (1, 'Leuchtturm', XMLTYPE('<m><ort>Westerhever</ort></m>'), '1')~');
  COMMIT;
  nachlauf7.ddl('SYNC', 'Index auf suche, USER_DATASTORE, PATH_SECTION_GROUP, SYNC (ON COMMIT)',
                'CREATE INDEX nl7_sync_ix ON nl7_sync (suche) INDEXTYPE IS CTXSYS.CONTEXT ' ||
                'PARAMETERS (''DATASTORE nl7_sync_uds SECTION GROUP CTXSYS.PATH_SECTION_GROUP LEXER nl7_sync_lex SYNC (ON COMMIT)'')');
  nachlauf7.summe('B7 Aufbau');
END;
/
DECLARE
  PROCEDURE schritt(p_test VARCHAR2, p_dml VARCHAR2, p_wort VARCHAR2) IS
  BEGIN
    nachlauf7.ddl('SYNC', p_test, p_dml);
    COMMIT;
    nachlauf7.probe('SYNC', '  danach: ' || p_wort || ' INPATH(//ort)', 't VARCHAR2(400);',
                    'SELECT LISTAGG(id, '','') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_sync ' ||
                    'WHERE CONTAINS(suche, ''' || p_wort || ' INPATH(//ort)'') > 0; ' ||
                    'info := CASE WHEN t IS NULL THEN ''nicht gefunden'' ELSE ''gefunden'' END;');
  END schritt;
BEGIN
  nachlauf7.kopf;
  schritt('ohne Trigger: nur meta aendern (Ort Buesum)',
          q'~UPDATE nl7_sync SET meta = XMLTYPE('<m><ort>Buesum</ort></m>') WHERE id = 1~', 'Buesum');
  schritt('ohne Trigger: suche auf denselben Wert setzen',
          q'~UPDATE nl7_sync SET suche = suche WHERE id = 1~', 'Buesum');
  nachlauf7.ddl('SYNC', 'Trigger T1: BEFORE UPDATE OF titel, meta setzt :new.suche := :old.suche',
                q'~CREATE OR REPLACE TRIGGER nl7_sync_t1 BEFORE UPDATE OF titel, meta ON nl7_sync FOR EACH ROW
                   BEGIN :new.suche := :old.suche; END;~');
  schritt('mit T1: nur meta aendern (Ort Niendorf)',
          q'~UPDATE nl7_sync SET meta = XMLTYPE('<m><ort>Niendorf</ort></m>') WHERE id = 1~', 'Niendorf');
  nachlauf7.ddl('SYNC', 'T1 weg', 'DROP TRIGGER nl7_sync_t1');
  nachlauf7.ddl('SYNC', 'Trigger T2: wechselt suche zwischen 1 und 2',
                q'~CREATE OR REPLACE TRIGGER nl7_sync_t2 BEFORE UPDATE OF titel, meta ON nl7_sync FOR EACH ROW
                   BEGIN :new.suche := CASE :old.suche WHEN '1' THEN '2' ELSE '1' END; END;~');
  schritt('mit T2: nur meta aendern (Ort Helgoland)',
          q'~UPDATE nl7_sync SET meta = XMLTYPE('<m><ort>Helgoland</ort></m>') WHERE id = 1~', 'Helgoland');
  nachlauf7.probe('SYNC', 'mit T2: alter Ort Niendorf noch im Index?', 't VARCHAR2(400);',
                  q'~SELECT LISTAGG(id, ',') WITHIN GROUP (ORDER BY id) INTO t FROM nl7_sync
                      WHERE CONTAINS(suche, 'Niendorf INPATH(//ort)') > 0;
                     info := CASE WHEN t IS NULL THEN 'nicht gefunden' ELSE 'gefunden' END;~');
  nachlauf7.probe('SYNC', 'ausstehende Zeilen (CTX_USER_PENDING)', 'n NUMBER;',
                  q'~SELECT COUNT(*) INTO n FROM ctx_user_pending; info := n || ' ausstehend';~');
  nachlauf7.summe('B7');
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

        public org.xml.sax.InputSource resolveEntity(String publicId, String systemId) {
            return new org.xml.sax.InputSource(new java.io.StringReader(""));
        }

        public void startElement(String uri, String local, String q, org.xml.sax.Attributes a) {
            elemente++;
            text = new StringBuilder();
        }

        public void characters(char[] c, int o, int n) {
            if (text != null) {
                text.append(c, o, n);
            }
        }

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
    weg('BEGIN DBMS_JAVA.ENDSESSION_AND_RELATED_STATE; END;');
    weg('DROP JAVA SOURCE "Nachlauf7Xml"');
  END LOOP;
  FOR o IN (SELECT trigger_name FROM user_triggers WHERE trigger_name LIKE 'NL7%') LOOP
    weg('DROP TRIGGER ' || o.trigger_name);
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
PROMPT === Nachlauf 2 Stufe 7 fertig ===
PROMPT Protokoll: doc/pruefung/stufe7_nachlauf2.txt
SPOOL OFF
