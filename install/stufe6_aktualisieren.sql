-- ===========================================================================
-- ORD_DEMO - Stufe 6 einspielen, ohne neu zu installieren (Stand 6b)
--
-- Bringt eine Datenbank ab Stand 4b auf Stufe 6b. Ist 6a schon da, geht es
-- schneller mit @install/stufe6b_aktualisieren.sql. Neu: ORDX 0.6.0 mit SQL/MM
-- Still Image - Merkmale (Durchschnittsfarbe, Farbhistogramm, Farbe nach Position,
-- Textur) und Scores in der Engine, ORDX_FORMAT.merkmale und aehnlichkeit,
-- das Paket ORDX_SI mit allen SI-Funktionen von ORDSYS und den Vorlagen der
-- Merkmalstypen (24a: drei Objekttabellen mit je einer Zeile), und in ORD_DEMO
-- die Aehnlichkeitssuche (KA_MERKMAL, KA_BILDMERKMALE, KA_AEHNLICH, KA_LADEN
-- 6b). Wer von 4b, 4d oder 5a kommt, bekommt auch Stufe 5 (Bildwerkstatt,
-- Ableitungsbaum) und ruft danach @install/ableiten.sql.
--
-- Ersetzt alle ORDX-Skripte 20-29 (Java-Quellen und Pakete; alle CREATE OR
-- REPLACE), legt an, was in ORD_DEMO fehlt, und uebersetzt danach neu. Das
-- geladene Kuestenarchiv, Ableitungen, Ladelaeufe und Protokoll bleiben -
-- laden.sql muss NICHT erneut laufen. Das Skript laesst sich wiederholen.
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/stufe6_aktualisieren.sql
-- Danach als ORD_DEMO @install/merkmale.sql (Merkmale fuer das geladene Archiv)
-- und den Selbsttest (@install/selbsttest.sql, neu: Teile 100 und 101). Er
-- braucht Dateien vom Prueflauf der Engine (NetBeans, ORDX_Engine: Clean and
-- Build, dann Run): media/bearbeitung.json (Teil 98), media/ableitungen.json
-- (Teil 99) und neu media/merkmale.json (Teile 100 und 101).
--
-- Vorher alle Sitzungen von ORD_DEMO schliessen (ORD_Studio trennen, SQL
-- Developer abmelden): Wer waehrend des Austauschs die Engine benutzt, wartet
-- auf Sperren oder bekommt beim naechsten Aufruf einmalig ORA-29549 (Java-
-- Zustand verworfen) bzw. ORA-04068 und muss den Aufruf wiederholen.
--
-- Protokoll: doc/pruefung/stufe6_aktualisieren.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
-- Java-Quellen enthalten '&'
SET DEFINE OFF

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe6_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Stufe 6 einspielen (Stand 6b, ORDX 0.6.0)
PROMPT =====================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_anzahl PLS_INTEGER;
  l_wert   VARCHAR2(200);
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
  BEGIN
    -- dynamisch: ohne ORDX_INFO bliebe der Block sonst gar nicht uebersetzbar.
    -- Nur die PL/SQL-Seite: ein Aufruf der Java-Engine wuerde die alten Klassen
    -- in diese Sitzung laden, und nach dem Austausch verwirft Oracle deren
    -- Java-Zustand beim naechsten Aufruf einmal (ORA-29549).
    EXECUTE IMMEDIATE 'SELECT ordx.ordx_info.version || '' (Teilstufe '' || ordx.ordx_info.teilstufe'
                   || ' || '')'' FROM dual'
      INTO l_wert;
    DBMS_OUTPUT.PUT_LINE('  ORDX bisher: ' || l_wert);
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('  ORDX bisher: nicht ermittelbar (' || SQLERRM || ')');
  END;
  SELECT COUNT(*) INTO l_anzahl FROM v$session WHERE username = 'ORD_DEMO';
  IF l_anzahl > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  ACHTUNG: ' || l_anzahl || ' offene Sitzung(en) von ORD_DEMO - sie bekommen beim'
                         || ' naechsten Aufruf der Engine einmalig ORA-29549 oder ORA-04068.');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  keine offene Sitzung von ORD_DEMO');
  END IF;
END;
/

SELECT COUNT(*) AS medien_vorher FROM ord_demo.ka_medium;

@install/20_ordx/20_ordx_info.sql

-- 21 bricht am Ende ab, wenn eine Java-Klasse ungueltig ist. Beim Ersetzen
-- (statt Neuanlegen) kann eine Klasse kurz ungueltig bleiben, deren Abhaengige
-- erst spaeter ersetzt werden; der Block danach loest sie nach und prueft streng.
WHENEVER SQLERROR CONTINUE
@install/20_ordx/21_ordx_java.sql
WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK

PROMPT
PROMPT === Pakete 22-29 (neu in 6a: ORDX_VORLAGE, ORDX_SI vollstaendig) ===
@install/20_ordx/22_ordx_engine.sql
@install/20_ordx/23_ordx_fehler.sql
@install/20_ordx/24_ordx_intern.sql
@install/20_ordx/24a_ordx_vorlage.sql
@install/20_ordx/25_ordx_source.sql
@install/20_ordx/26_ordx_format.sql
@install/20_ordx/27_ordx_formate.sql
@install/20_ordx/28_ordx_image.sql
@install/20_ordx/28a_ordx_kommentar.sql
@install/20_ordx/28b_ordx_audio.sql
@install/20_ordx/28c_ordx_video.sql
@install/20_ordx/28d_ordx_doc.sql
@install/20_ordx/28e_ordx_si.sql
@install/20_ordx/29_ordx_rechte.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === ORD_DEMO: Ableitungsbaum (5c), Aehnlichkeit (6b) ===
@install/30_ord_demo/31a_ka_ableitung.sql
@install/30_ord_demo/31b_ka_merkmal.sql
@install/30_ord_demo/32_trigger.sql
@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/33a_ka_ableiten.sql
@install/30_ord_demo/33b_ka_aehnlich.sql
@install/30_ord_demo/34_ka_laden.sql
ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Java-Klassen nachloesen, PL/SQL neu uebersetzen ===
DECLARE
  l_quellen   PLS_INTEGER;
  l_ungueltig PLS_INTEGER;
BEGIN
  FOR runde IN 1 .. 3 LOOP
    FOR k IN (SELECT object_name, object_type
                FROM dba_objects
               WHERE owner = 'ORDX'
                 AND object_type IN ('JAVA SOURCE', 'JAVA CLASS')
                 AND status <> 'VALID') LOOP
      BEGIN
        IF k.object_type = 'JAVA SOURCE' THEN
          EXECUTE IMMEDIATE 'ALTER JAVA SOURCE ordx."' || k.object_name || '" COMPILE';
        ELSE
          EXECUTE IMMEDIATE 'ALTER JAVA CLASS ordx."' || k.object_name || '" RESOLVE';
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          NULL; -- die strenge Pruefung unten nennt, was bleibt
      END;
    END LOOP;
  END LOOP;
  SELECT COUNT(CASE WHEN object_type = 'JAVA SOURCE' THEN 1 END),
         COUNT(CASE WHEN status <> 'VALID' THEN 1 END)
    INTO l_quellen, l_ungueltig
    FROM dba_objects
   WHERE owner = 'ORDX'
     AND object_type IN ('JAVA SOURCE', 'JAVA CLASS');
  IF l_ungueltig > 0 THEN
    FOR f IN (SELECT dbms_java.longname(name) AS name, line, text
                FROM dba_errors
               WHERE owner = 'ORDX' AND type LIKE 'JAVA%'
               ORDER BY name, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.name || ':' || f.line || ' ' || SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20193, l_ungueltig || ' ungueltige Java-Objekte in ORDX.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ' || l_quellen || ' Java-Quellen, alle Klassen gueltig (erwartet 98).');

  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORDX', compile_all => FALSE);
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
END;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === Nachher ===
DECLARE
  l_version VARCHAR2(20);
  l_teil    VARCHAR2(5);
  l_engine  VARCHAR2(200);
  l_laden   VARCHAR2(10);
  l_ableit  VARCHAR2(10);
  l_anzahl  PLS_INTEGER;
BEGIN
  l_version := ordx.ordx_info.version;
  l_teil    := ordx.ordx_info.teilstufe;
  -- Java-Version ueber ORDX_INFO (Definer-Rechte): ORDX_ENGINE und ORDX_FORMAT
  -- laufen mit den Rechten des Aufrufers, und SYS gibt ORDX kein INHERIT
  -- PRIVILEGES (ORA-06598) - das bleibt so. Ein Aufruf der Engine durch den
  -- Eigentuemer ORDX geht. Zweiter Versuch: hat diese Sitzung die Engine vor dem
  -- Austausch schon benutzt (etwa ein frueherer Lauf im selben SQL*Plus),
  -- verwirft Oracle beim ersten Aufruf ihren Java-Zustand (ORA-29549), und
  -- engine_version liefert dann einmal NULL.
  l_engine := ordx.ordx_info.engine_version;
  IF l_engine IS NULL THEN
    DBMS_OUTPUT.PUT_LINE('  Java-Version beim ersten Aufruf leer (Java-Zustand der Sitzung verworfen?)'
                         || ' - zweiter Versuch');
    l_engine := ordx.ordx_info.engine_version;
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORDX jetzt: ' || l_version || ' (Teilstufe ' || l_teil || ', Java '
                       || NVL(l_engine, '-') || ')');
  IF l_version <> '0.6.0' OR l_teil <> '6a' OR NVL(l_engine, '-') <> l_version THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet ORDX 0.6.0, Teilstufe 6a, Java = PL/SQL - bekommen '
                            || l_version || ' / ' || l_teil || ' / ' || NVL(l_engine, '-'));
  END IF;
  -- dynamisch: der Block soll auch dann laufen, wenn die Pakete fehlen
  EXECUTE IMMEDIATE 'BEGIN :l := ord_demo.ka_laden.stand; :a := ord_demo.ka_ableiten.stand; END;'
    USING OUT l_laden, OUT l_ableit;
  EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ord_demo.ka_ableitung' INTO l_anzahl;
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN Stand ' || l_laden || ', KA_ABLEITEN Stand ' || l_ableit || ', ' ||
                       l_anzahl || ' Ableitungen');
  IF NVL(l_laden, '-') <> '6b' OR NVL(l_ableit, '-') <> '5c' THEN
    RAISE_APPLICATION_ERROR(-20196, 'Erwartet KA_LADEN mit Stand 6b und KA_ABLEITEN mit Stand 5c.');
  END IF;
  -- Eine Analyse als Probe gehoert zu ORD_DEMO (Aufruferrechte, siehe oben):
  -- der Selbsttest und ORD_Studio (Umgebungscheck, C3Check) laufen so.
  DBMS_OUTPUT.PUT_LINE('  Probe einer Analyse: als ORD_DEMO (Selbsttest oder ORD_Studio C3Check)');
END;
/

SELECT COUNT(*) AS medien_nachher FROM ord_demo.ka_medium;

PROMPT
PROMPT Stufe 6b eingespielt: ORDX 0.6.0 mit ORDX_SI, KA_AEHNLICH, KA_LADEN 6b. Das Archiv ist unveraendert.
PROMPT Naechste Schritte als ORD_DEMO:
PROMPT   @install/merkmale.sql    Merkmale fuer das geladene Archiv nachholen
PROMPT   @install/selbsttest.sql  (Teile 100 und 101 neu)
PROMPT Der erste Lauf dauert laenger, bis die OJVM den neuen Java-Code uebersetzt hat.

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
