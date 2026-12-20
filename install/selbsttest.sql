-- ===========================================================================
-- ORD_DEMO - Selbsttest
--
-- Aufruf als ORD_DEMO, aus dem Repo-Verzeichnis:
--   sqlplus ord_demo@pdborcl
--   @install/selbsttest.sql
--
-- Arbeitet in einer Transaktion und rollt am Ende alles zurueck.
-- Protokoll: doc/pruefung/stufe1_selbsttest.txt
-- ===========================================================================
SET ECHO OFF
SET FEEDBACK ON
SET LINESIZE 220
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe1_selbsttest.txt

@install/90_pruefung/91_selbsttest_stufe1.sql

SPOOL OFF
