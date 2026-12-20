-- ===========================================================================
-- ORD_DEMO - Stufe 0c: Funktionstest als normaler Benutzer (nur lesend)
--
-- Warum: Die ORDSYS-Methoden laufen mit den Rechten des Aufrufers
-- (Invoker Rights). Unter SYS enden sie alle mit ORA-06598, weil ORDSYS
-- kein INHERIT PRIVILEGES auf SYS hat - und das soll so bleiben.
--
-- Aufruf:  als normaler Benutzer (z. B. ORD_DEMO) im Container PDBORCL,
--          aus dem Repo-Verzeichnis, z. B. in SQL*Plus:
--            sqlplus ord_demo@pdborcl
--            @install/00_pruefung/10_pruefung_benutzer.sql
--
-- Die Ausgabe landet zusaetzlich in doc/pruefung/stufe0c_lauf.txt.
-- Legt nichts an und aendert nichts. Es werden nur temporaere LOBs benutzt.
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

SPOOL doc/pruefung/stufe0c_lauf.txt

PROMPT
PROMPT === Stufe 0c ===

@@11_benutzer.sql
@@04_informationsschema.sql
@@03_funktionstest.sql

PROMPT
PROMPT === Stufe 0c fertig ===

SPOOL OFF
