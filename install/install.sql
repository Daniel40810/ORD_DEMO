-- ===========================================================================
-- ORD_DEMO - Installation (Stufe 1: Fundament)
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/install.sql
--
-- ACHTUNG: Vorhandene Benutzer ORD_DEMO und ORDX (mit allen Objekten), das
-- Directory ORD_DEMO_MEDIEN und der Tablespace ORD_DEMO_DATA werden geloescht
-- und neu angelegt. Die Mediendateien im Ordner media/ bleiben unberuehrt.
--
-- Abgefragt werden: Bestaetigung, Passwort fuer ORD_DEMO (verdeckt, steht in
-- keiner Datei) und der Medienordner. Protokoll: doc/pruefung/stufe1_install.txt
-- Danach als ORD_DEMO den Selbsttest ausfuehren: @install/selbsttest.sql
--
-- Alle Unterskripte werden relativ zum Repo-Verzeichnis aufgerufen
-- (@install/...); SQL*Plus muss deshalb dort gestartet werden. Fehlt ein
-- Unterskript, bricht der Lauf sofort ab (WHENEVER OSERROR).
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE ON

PROMPT
PROMPT ORD_DEMO - Installation Stufe 1 (Fundament)
PROMPT ===========================================
PROMPT Vorhandene Benutzer ORD_DEMO und ORDX, das Directory ORD_DEMO_MEDIEN
PROMPT und der Tablespace ORD_DEMO_DATA werden geloescht und neu angelegt.
PROMPT
ACCEPT ord_bestaetigung CHAR PROMPT 'Fortfahren? (JA eingeben): '
ACCEPT ord_pw           CHAR PROMPT 'Passwort fuer ORD_DEMO: ' HIDE
ACCEPT ord_medien       CHAR DEFAULT 'C:\Users\Dan40810\Documents\NetBeansProjects\ORD_DEMO\media' -
                        PROMPT 'Medienordner (Enter = ...\NetBeansProjects\ORD_DEMO\media): '

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe1_install.txt

PROMPT
PROMPT Start: Installation Stufe 1
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt,
       '&ord_medien' AS medienordner
  FROM dual;

@install/10_fundament/10_vorab.sql
@install/10_fundament/11_aufraeumen.sql
@install/10_fundament/12_tablespace.sql
@install/10_fundament/13_benutzer.sql
@install/10_fundament/14_directory.sql
@install/20_ordx/20_ordx_info.sql
@install/30_ord_demo/30_sequenzen.sql
@install/30_ord_demo/31_tabellen.sql
@install/30_ord_demo/32_trigger.sql
@install/30_ord_demo/33_sichten.sql

ALTER SESSION SET CURRENT_SCHEMA = SYS;

@install/90_pruefung/90_install_pruefen.sql

PROMPT
PROMPT Installation Stufe 1 abgeschlossen.
PROMPT Naechster Schritt als ORD_DEMO:  @install/selbsttest.sql

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
UNDEFINE ord_pw
UNDEFINE ord_bestaetigung
