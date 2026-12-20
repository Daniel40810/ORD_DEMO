-- ===========================================================================
-- ORD_DEMO - Deinstallation
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/deinstall.sql
--
-- Entfernt ORD_DEMO und ORDX mit allen Objekten, die oeffentlichen Synonyme
-- auf ORDX, die Directories ORD_DEMO_MEDIEN und ORD_DEMO_EXPORT (und
-- ORD_DEMO_RT_* aus dem Rauchtest) und den Tablespace ORD_DEMO_DATA samt
-- Datendatei. Die Dateien in media/ und export/ bleiben unberuehrt.
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE ON

PROMPT
PROMPT ORD_DEMO - Deinstallation
PROMPT ===========================================
PROMPT ORD_DEMO und ORDX mit allen Objekten, die Directories ORD_DEMO_MEDIEN
PROMPT und ORD_DEMO_EXPORT und der Tablespace ORD_DEMO_DATA werden endgueltig entfernt.
PROMPT
ACCEPT ord_bestaetigung CHAR PROMPT 'Wirklich entfernen? (JA eingeben): '

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK

@install/10_fundament/10_vorab.sql
@install/10_fundament/11_aufraeumen.sql

PROMPT
PROMPT Deinstallation abgeschlossen.

WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
UNDEFINE ord_bestaetigung
