-- ===========================================================================
-- ORD_DEMO - Stufe 0b: Pruefung der Datenbank (nur lesend)
--
-- Aufruf:  als SYS AS SYSDBA im Container PDBORCL, als Skript ausfuehren
--          (SQL Developer: F5), aus dem Repo-Verzeichnis:
--            @install/00_pruefung/00_pruefung.sql
--          Die drei Teilskripte laufen auch einzeln.
--
-- Legt nichts an und aendert nichts. Es werden nur temporaere LOBs benutzt.
-- Ergebnis bitte als Bericht/Export sichern (doc/pruefung/).
--
-- Hinweis: Unter SYS enden alle ORDSYS-Methoden mit ORA-06598 (Invoker
-- Rights). Den Funktionstest deshalb zusaetzlich als normaler Benutzer
-- laufen lassen: 10_pruefung_benutzer.sql (Stufe 0c).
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

PROMPT
PROMPT === 0 Verbindung ===
SELECT SYS_CONTEXT('USERENV', 'CON_NAME')     AS container,
       SYS_CONTEXT('USERENV', 'SESSION_USER') AS benutzer,
       (SELECT banner_full FROM v$version WHERE ROWNUM = 1) AS version
  FROM dual;

@@01_komponenten.sql
@@02_inventar.sql
@@04_informationsschema.sql
@@03_funktionstest.sql

PROMPT
PROMPT === Stufe 0b fertig ===
