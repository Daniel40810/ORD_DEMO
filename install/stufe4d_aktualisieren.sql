-- ===========================================================================
-- ORD_DEMO - Nachtrag 4d einspielen, ohne neu zu installieren
--
-- Bringt eine Datenbank mit Stand 4b/4c auf 4d (Lade-Leitstand von
-- ORD_Studio D):
--   KA_MEDIUM    + HERKUNFT (MANIFEST oder HINZUGEFUEGT)
--   KA_LADELAUF  + QUELLE, GEPLANT, ABBRUCH_AM, SITZUNG
--   Sichten      KA_MEDIUM_UEBERSICHT mit HERKUNFT
--   KA_LADEN     auswahl, anzahl, abbrechen, hinzufuegen, entfernen, stand;
--                ein Lauf zur Zeit, Abbruch zwischen zwei Medien
-- Das geladene Archiv, die Laeufe und das Protokoll bleiben; vorhandene
-- Medien und Laeufe bekommen MANIFEST. ORDX bleibt unberuehrt.
--
-- Aufruf als ORD_DEMO (kein SYS noetig), aus dem Repo-Verzeichnis:
--   sqlplus ord_demo@pdborcl
--   @install/stufe4d_aktualisieren.sql
--
-- Vorher darf kein Lauf von KA_LADEN laufen und keine andere Sitzung das
-- Paket benutzen (ORD_Studio trennen): das Ersetzen wartet sonst auf die
-- Sperre des Pakets. Das Skript laesst sich wiederholen.
--
-- Protokoll: doc/pruefung/stufe4d_aktualisieren.txt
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
SPOOL doc/pruefung/stufe4d_aktualisieren.txt

PROMPT
PROMPT ORD_DEMO - Nachtrag 4d einspielen (KA_LADEN fuer den Lade-Leitstand)
PROMPT ===================================================================

PROMPT
PROMPT Vorher
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

DECLARE
  l_stand VARCHAR2(10);
  l_n     PLS_INTEGER;
BEGIN
  IF SYS_CONTEXT('USERENV', 'SESSION_USER') <> 'ORD_DEMO' THEN
    RAISE_APPLICATION_ERROR(-20190, 'Bitte als ORD_DEMO aufrufen (sqlplus ord_demo@pdborcl).');
  END IF;
  BEGIN
    EXECUTE IMMEDIATE 'BEGIN :s := ka_laden.stand; END;' USING OUT l_stand;
  EXCEPTION
    WHEN OTHERS THEN
      l_stand := '4b';   -- vor 4d gab es ka_laden.stand nicht
  END;
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN bisher: Stand ' || l_stand);
  SELECT COUNT(*) INTO l_n FROM ka_ladelauf WHERE status = 'LAEUFT';
  IF l_n > 0 THEN
    DBMS_OUTPUT.PUT_LINE('  Hinweis: ' || l_n || ' Lauf/Laeufe auf LAEUFT - laeuft einer wirklich noch,' ||
                         ' wartet das Ersetzen des Pakets auf ihn');
  END IF;
END;
/

SELECT (SELECT COUNT(*) FROM ka_medium) AS medien_vorher, (SELECT COUNT(*) FROM ka_ladelauf) AS laeufe_vorher,
       (SELECT COUNT(*) FROM ka_ladeprotokoll) AS protokoll_vorher
  FROM dual;

PROMPT
PROMPT === Spalten ===
DECLARE
  PROCEDURE spalte(p_tabelle VARCHAR2, p_spalte VARCHAR2, p_ddl VARCHAR2) IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM user_tab_columns WHERE table_name = p_tabelle AND column_name = p_spalte;
    IF l_n = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE ' || p_tabelle || ' ADD (' || p_ddl || ')';
      DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || '.' || p_spalte || ' angelegt');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || '.' || p_spalte || ' schon da');
    END IF;
  END spalte;

  PROCEDURE regel(p_tabelle VARCHAR2, p_name VARCHAR2, p_ddl VARCHAR2) IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM user_constraints WHERE table_name = p_tabelle AND constraint_name = p_name;
    IF l_n = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE ' || p_tabelle || ' ADD CONSTRAINT ' || p_name || ' ' || p_ddl;
      DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' angelegt');
    END IF;
  END regel;
BEGIN
  spalte('KA_MEDIUM', 'HERKUNFT', 'herkunft VARCHAR2(12) DEFAULT ''MANIFEST'' NOT NULL');
  regel('KA_MEDIUM', 'KA_MEDIUM_HERKUNFT_CK', 'CHECK (herkunft IN (''MANIFEST'', ''HINZUGEFUEGT''))');
  spalte('KA_LADELAUF', 'QUELLE', 'quelle VARCHAR2(12) DEFAULT ''MANIFEST'' NOT NULL');
  spalte('KA_LADELAUF', 'GEPLANT', 'geplant NUMBER(6)');
  spalte('KA_LADELAUF', 'ABBRUCH_AM', 'abbruch_am TIMESTAMP');
  spalte('KA_LADELAUF', 'SITZUNG', 'sitzung VARCHAR2(30)');
  regel('KA_LADELAUF', 'KA_LADELAUF_QUELLE_CK', 'CHECK (quelle IN (''MANIFEST'', ''HINZUGEFUEGT''))');
END;
/

COMMENT ON COLUMN ka_medium.herkunft      IS 'MANIFEST (KA_LADEN.laden) oder HINZUGEFUEGT (KA_LADEN.hinzufuegen, Kennung M<medium_id>), ab 4d';
COMMENT ON COLUMN ka_medium.dateiname     IS 'Dateiname relativ zum Directory ORD_DEMO_MEDIEN; bei HINZUGEFUEGT der Name der hochgeladenen Datei';
COMMENT ON COLUMN ka_ladelauf.quelle      IS 'MANIFEST (laden) oder HINZUGEFUEGT (hinzufuegen; filter = Dateiname), ab 4d';
COMMENT ON COLUMN ka_ladelauf.geplant     IS 'Zahl der Medien, die der Lauf laden will (nach dem Lesen des Manifests), ab 4d';
COMMENT ON COLUMN ka_ladelauf.abbruch_am  IS 'Abbruchwunsch (ka_laden.abbrechen); der Lauf prueft ihn vor jedem Medium, ab 4d';
COMMENT ON COLUMN ka_ladelauf.sitzung     IS 'DBMS_SESSION.UNIQUE_SESSION_ID der ladenden Sitzung - ein LAEUFT ohne lebende Sitzung ist abgebrochen, ab 4d';

@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/34_ka_laden.sql

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

PROMPT
PROMPT === Neu uebersetzen und pruefen ===
DECLARE
  l_n     PLS_INTEGER;
  l_stand VARCHAR2(10);
BEGIN
  DBMS_UTILITY.COMPILE_SCHEMA(schema => 'ORD_DEMO', compile_all => FALSE);
  SELECT COUNT(*) INTO l_n FROM user_objects WHERE status <> 'VALID';
  IF l_n > 0 THEN
    FOR o IN (SELECT object_type, object_name FROM user_objects WHERE status <> 'VALID'
               ORDER BY object_type, object_name) LOOP
      DBMS_OUTPUT.PUT_LINE('  ungueltig: ' || o.object_name || ' (' || o.object_type || ')');
    END LOOP;
    FOR f IN (SELECT name, type, line, position, text FROM user_errors ORDER BY name, type, sequence) LOOP
      DBMS_OUTPUT.PUT_LINE('  ' || f.name || ' ' || f.type || ' ' || f.line || '/' || f.position || ': ' ||
                           SUBSTR(f.text, 1, 200));
    END LOOP;
    RAISE_APPLICATION_ERROR(-20194, l_n || ' ungueltige Objekte in ORD_DEMO.');
  END IF;
  DBMS_OUTPUT.PUT_LINE('  ORD_DEMO: alle Objekte gueltig.');
  l_stand := ka_laden.stand;
  SELECT COUNT(*) INTO l_n
    FROM user_tab_columns
   WHERE (table_name, column_name) IN (('KA_MEDIUM', 'HERKUNFT'), ('KA_LADELAUF', 'QUELLE'),
                                       ('KA_LADELAUF', 'GEPLANT'), ('KA_LADELAUF', 'ABBRUCH_AM'),
                                       ('KA_LADELAUF', 'SITZUNG'));
  DBMS_OUTPUT.PUT_LINE('  KA_LADEN jetzt: Stand ' || l_stand || ', neue Spalten ' || l_n || ' von 5');
  IF l_stand <> '4d' OR l_n <> 5 THEN
    RAISE_APPLICATION_ERROR(-20195, 'Erwartet KA_LADEN 4d und 5 neue Spalten.');
  END IF;
  -- Probe: die Auswahl liest das Manifest wie ein Lauf, laedt aber nichts
  DBMS_OUTPUT.PUT_LINE('  Probe ka_laden.anzahl: ' || ka_laden.anzahl || ' Medien im Manifest, ' ||
                       ka_laden.anzahl('F%') || ' Fehlerfaelle (' || ka_laden.auswahl('F0%') || ' ...)');
END;
/

SELECT (SELECT COUNT(*) FROM ka_medium) AS medien_nachher, (SELECT COUNT(*) FROM ka_ladelauf) AS laeufe_nachher,
       (SELECT COUNT(*) FROM ka_ladeprotokoll) AS protokoll_nachher,
       (SELECT COUNT(*) FROM ka_medium WHERE herkunft = 'MANIFEST') AS aus_dem_manifest
  FROM dual;

PROMPT
PROMPT Nachtrag 4d eingespielt. Das Archiv ist unveraendert; danach wahlweise
PROMPT @install/selbsttest.sql (Teil 97 prueft 4d) und in ORD_Studio der Leitstand.

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
