-- ===========================================================================
-- ORD_DEMO - Installation (Stand: Stufe 3c - ORDX 0.3.0: Bild, Ton, Film, Dokument)
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/install.sql
--
-- ACHTUNG: Vorhandene Benutzer ORD_DEMO und ORDX (mit allen Objekten), die
-- oeffentlichen Synonyme auf ORDX, das Directory ORD_DEMO_MEDIEN und der
-- Tablespace ORD_DEMO_DATA werden geloescht und neu angelegt. Die Mediendateien
-- im Ordner media/ bleiben unberuehrt.
--
-- Abgefragt werden: Bestaetigung, Passwort fuer ORD_DEMO (verdeckt, steht in
-- keiner Datei) und der Medienordner. Protokoll: doc/pruefung/stufe3c_install.txt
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
PROMPT ORD_DEMO - Installation Stufe 3c (Fundament + ORDX 0.3.0: Bild, Ton, Film, Dokument)
PROMPT ===========================================
PROMPT Vorhandene Benutzer ORD_DEMO und ORDX, die oeffentlichen Synonyme auf ORDX,
PROMPT das Directory ORD_DEMO_MEDIEN und der Tablespace ORD_DEMO_DATA werden
PROMPT geloescht und neu angelegt.
PROMPT
ACCEPT ord_bestaetigung CHAR PROMPT 'Fortfahren? (JA eingeben): '
ACCEPT ord_pw           CHAR PROMPT 'Passwort fuer ORD_DEMO: ' HIDE
ACCEPT ord_medien       CHAR DEFAULT 'C:\Users\Dan40810\Documents\NetBeansProjects\ORD_DEMO\media' -
                        PROMPT 'Medienordner (Enter = ...\NetBeansProjects\ORD_DEMO\media): '

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe3c_install.txt

PROMPT
PROMPT Start: Installation Stufe 3c
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt,
       '&ord_medien' AS medienordner
  FROM dual;

@install/10_fundament/10_vorab.sql
@install/10_fundament/11_aufraeumen.sql
@install/10_fundament/12_tablespace.sql
@install/10_fundament/13_benutzer.sql
@install/10_fundament/14_directory.sql

-- ab hier keine Ersetzungsvariablen mehr: Java-Quellen enthalten '&'
SET DEFINE OFF

@install/20_ordx/20_ordx_info.sql
@install/20_ordx/21_ordx_java.sql
@install/20_ordx/22_ordx_engine.sql
@install/20_ordx/23_ordx_fehler.sql
@install/20_ordx/24_ordx_intern.sql
@install/20_ordx/25_ordx_source.sql
@install/20_ordx/26_ordx_format.sql
@install/20_ordx/27_ordx_formate.sql
@install/20_ordx/28_ordx_image.sql
@install/20_ordx/28a_ordx_kommentar.sql
@install/20_ordx/28b_ordx_audio.sql
@install/20_ordx/28c_ordx_video.sql
@install/20_ordx/28d_ordx_doc.sql
@install/20_ordx/29_ordx_rechte.sql
@install/30_ord_demo/30_sequenzen.sql
@install/30_ord_demo/31_tabellen.sql
@install/30_ord_demo/32_trigger.sql
@install/30_ord_demo/33_sichten.sql

ALTER SESSION SET CURRENT_SCHEMA = SYS;

@install/90_pruefung/90_install_pruefen.sql

PROMPT
PROMPT Installation Stufe 3c abgeschlossen.
PROMPT Naechster Schritt als ORD_DEMO:  @install/selbsttest.sql

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
UNDEFINE ord_pw
UNDEFINE ord_bestaetigung
