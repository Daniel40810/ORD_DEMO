-- ===========================================================================
-- ORD_DEMO - Stufe 7b einspielen, ohne neu zu installieren
--
-- Bringt eine Datenbank mit Stand 7a auf 7b: Metadaten im Kuestenarchiv.
-- ORDX bleibt 0.7.0 (keine Aenderung an der Engine). Neu in ORD_DEMO:
--   31c  KA_METADATEN (ORDIMAGE, EXIF, IPTC, XMP objektrelational an Oracles
--        Schemata mit CHECK XMLIsValid, MEDIUM binaer an urn:ordx:medium:1,
--        bearbeitete Fassung des XMP), KA_POSITION, KA_SPUR, KA_SPURPUNKT;
--        KA_ABLEITUNG mit der Art METADATEN und der Spalte FASSUNG;
--        KA_LADEPROTOKOLL mit dem Schritt METADATEN
--   33   Sichten KA_METADATENSTAND, KA_POSITIONEN; KA_ABLEITUNGSBAUM kennt
--        METADATEN
--   33a  KA_ABLEITEN 7b (metadaten: bearbeitetes XMP in die Datei)
--   33c  KA_RAUM (Positionen, Spuren, Umkreis, naechste, entlang) mit den
--        Spatial-Metadaten und vier Spatial-Indizes
--   33d  KA_META (ablegen, nachholen, Fassung des XMP)
--   34   KA_LADEN 7b (Schritt METADATEN nach MERKMALE)
-- Das geladene Kuestenarchiv bleibt; seine Metadaten holt danach
-- @install/metadaten.sql als ORD_DEMO nach (laedt auch D08 neu: der Medien-
-- Generator 7b schreibt dort gueltige Zeitstempel). Das Skript laesst sich
-- wiederholen.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe7b_aktualisieren.sql
-- Vorher den Medien-Generator laufen lassen (NetBeans, MedienGenerator: Run;
-- Manifest 7b, nur D08 aendert sich) und die Sitzungen von ORD_DEMO schliessen
-- (ORD_Studio trennen): wer die Pakete gerade benutzt, bekommt beim naechsten
-- Aufruf einmalig ORA-04068.
--
-- Protokoll: doc/pruefung/stufe7b_aktualisieren.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe7b_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 7b einspielen (Metadaten im Archiv, KA_META, KA_RAUM)
PROMPT ========================================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_anzahl  PLS_INTEGER;
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_laden   VARCHAR2(10);
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als SYS AS SYSDBA aufrufen.');
  END IF;
  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte direkt in der PDB aufrufen (sqlplus sys@pdborcl as sysdba).');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM dba_users WHERE username IN ('ORDX', 'ORD_DEMO');
  IF l_anzahl < 2 THEN
    RAISE_APPLICATION_ERROR(-20190, 'ORDX oder ORD_DEMO fehlt - bitte install.sql ausfuehren.');
  END IF;
  -- dynamisch: ohne die Pakete bliebe der Block sonst nicht uebersetzbar
  EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_info.version; :t := ordx.ordx_info.teilstufe;'
                    || ' :l := ord_demo.ka_laden.stand; END;'
    USING OUT l_version, OUT l_teil, OUT l_laden;
  DBMS_OUTPUT.PUT_LINE('  ORDX ' || l_version || ' (Teilstufe ' || l_teil || '), KA_LADEN Stand ' || l_laden);
  IF l_version NOT LIKE '0.7.%' OR l_teil < '7a' OR l_laden NOT IN ('6b', '7b') THEN
    RAISE_APPLICATION_ERROR(-20190, 'Erwartet ORDX 0.7.x (ab 7a) und KA_LADEN 6b - erst'
                                    || ' @install/stufe7a_aktualisieren.sql.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM dba_xml_schemas WHERE schema_url = 'http://xmlns.ordx.local/medium-1.xsd';
  IF l_anzahl = 0 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Schema urn:ordx:medium:1 fehlt - erst @install/stufe7a_aktualisieren.sql.');
  END IF;
  SELECT COUNT(*) INTO l_anzahl
    FROM dba_xml_schemas
   WHERE schema_url IN ('http://xmlns.oracle.com/ord/meta/ordimage', 'http://xmlns.oracle.com/ord/meta/exif',
                        'http://xmlns.oracle.com/ord/meta/iptc', 'http://xmlns.oracle.com/ord/meta/xmp');
  IF l_anzahl < 4 THEN
    RAISE_APPLICATION_ERROR(-20190, 'Oracles Schemata ord/meta/... fehlen (' || l_anzahl || ' von 4) - '
                                    || 'KA_METADATEN braucht sie (Oracle Multimedia in XML DB).');
  END IF;
  SELECT COUNT(*) INTO l_anzahl FROM v$session WHERE username = 'ORD_DEMO';
  IF l_anzahl > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  ACHTUNG: ' || l_anzahl || ' offene Sitzung(en) von ORD_DEMO - sie bekommen beim'
                         || ' naechsten Aufruf einmalig ORA-04068.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  keine offene Sitzung von ORD_DEMO');
  END IF;
END;
/

SELECT COUNT(*) AS medien_vorher FROM ord_demo.ka_medium;

@install/30_ord_demo/31c_ka_metadaten.sql
@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/33a_ka_ableiten.sql
@install/30_ord_demo/33c_ka_raum.sql
@install/30_ord_demo/33d_ka_meta.sql
@install/30_ord_demo/34_ka_laden.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Neu uebersetzen und pruefen ===
DECLARE
  l_ungueltig PLS_INTEGER;
  l_laden     VARCHAR2(10);
  l_ableit    VARCHAR2(10);
  l_meta      VARCHAR2(10);
  l_raum      VARCHAR2(10);
  l_tabellen  PLS_INTEGER;
  l_spatial   PLS_INTEGER;
BEGIN
  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORD_DEMO', compile_all => FALSE);
  SELECT COUNT(*) INTO l_ungueltig
    FROM dba_objects
   WHERE owner IN ('ORDX', 'ORD_DEMO')
     AND status <> 'VALID';
  IF l_ungueltig > 0 THEN
    FOR o IN (SELECT owner, object_type, object_name
                FROM dba_objects
               WHERE owner IN ('ORDX', 'ORD_DEMO')
                 AND status <> 'VALID'
               ORDER BY owner, object_type, object_name) LOOP
      DBMS_OUTPUT.PUT_LINE('  ungueltig: ' || o.owner || '.' || o.object_name || ' (' || o.object_type || ')');
    END LOOP;
    FOR f IN (SELECT owner, name, type, line, position, text
                FROM dba_errors
               WHERE owner IN ('ORDX', 'ORD_DEMO') AND attribute = 'ERROR' AND type NOT LIKE 'JAVA%'
               ORDER BY owner, name, type, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.owner || '.' || f.name || ' ' || f.type || ' ' || f.line || '/' ||
                           f.position || ': ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20194, l_ungueltig || ' ungueltige Objekte in ORDX/ORD_DEMO.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORDX und ORD_DEMO: alle Objekte gueltig.');
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; :a := ord_demo.ka_ableiten.stand;'
                    || ' :m := ord_demo.ka_meta.stand; :r := ord_demo.ka_raum.stand; END;'
    USING OUT l_laden, OUT l_ableit, OUT l_meta, OUT l_raum;
  SELECT COUNT(*) INTO l_tabellen
    FROM dba_tables
   WHERE owner = 'ORD_DEMO' AND table_name IN ('KA_METADATEN', 'KA_POSITION', 'KA_SPUR', 'KA_SPURPUNKT');
  SELECT COUNT(*) INTO l_spatial
    FROM dba_indexes
   WHERE owner = 'ORD_DEMO'
     AND index_name IN ('KA_ORT_SX', 'KA_POSITION_SX', 'KA_SPUR_SX', 'KA_SPURPUNKT_SX')
     AND status = 'VALID' AND NVL(domidx_opstatus, 'VALID') = 'VALID';
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN ' || l_laden || ', KA_ABLEITEN ' || l_ableit || ', KA_META ' || l_meta ||
                       ', KA_RAUM ' || l_raum || '; ' || l_tabellen || ' von 4 neuen Tabellen, ' ||
                       l_spatial || ' von 4 Spatial-Indizes');
  IF NVL(l_laden, '-') <> '7b' OR NVL(l_ableit, '-') <> '7b' OR NVL(l_meta, '-') <> '7b'
     OR NVL(l_raum, '-') <> '7b' OR l_tabellen <> 4 THEN
    RAISE_APPLICATION_ERROR(-20196, 'Erwartet KA_LADEN, KA_ABLEITEN, KA_META und KA_RAUM mit Stand 7b'
                                    || ' und die vier Tabellen.');
  END IF;
  IF l_spatial < 4 THEN
    DBMS_OUTPUT.PUT_LINE('  Spatial-Indizes fehlen noch - @install/metadaten.sql (als ORD_DEMO) legt sie an.');
  END IF;
END;
/

SELECT COUNT(*) AS medien_nachher FROM ord_demo.ka_medium;

PROMPT
PROMPT Stufe 7b eingespielt: KA_METADATEN, KA_POSITION, KA_SPUR, KA_SPURPUNKT, KA_META, KA_RAUM, KA_LADEN 7b.
PROMPT Das Archiv ist unveraendert. Naechste Schritte als ORD_DEMO:
PROMPT   @install/metadaten.sql   D08 neu laden, Metadaten, Positionen und Spuren nachholen
PROMPT   @install/selbsttest.sql  (Teil 103 neu)

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
