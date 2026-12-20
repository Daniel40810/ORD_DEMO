-- ===========================================================================
-- ORD_DEMO - Selbsttest
--
-- Aufruf als ORD_DEMO, aus dem Repo-Verzeichnis:
--   sqlplus ord_demo@pdborcl
--   @install/selbsttest.sql
--
-- Arbeitet in einer Transaktion und rollt am Ende alles zurueck.
-- Teile: 91 Fundament (Stufe 1), 92 ORDX-Kern mit Manifest-Abgleich (Stufe 3a-3c),
-- 93 Bilder: ORDX_IMAGE und volle Pruefung mit Pixel-Pruefsumme (Stufe 3b),
-- 94 Ton, Film, Dokument: ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC, comments als XML,
-- Einzelbilder, volle Pruefung mit Ton- und Pixel-Pruefsumme (Stufe 3c).
-- Protokoll: doc/pruefung/stufe3c_selbsttest.txt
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

SPOOL doc/pruefung/stufe3c_selbsttest.txt

@install/90_pruefung/91_selbsttest_stufe1.sql
@install/90_pruefung/92_selbsttest_stufe3.sql
@install/90_pruefung/93_selbsttest_bild.sql
@install/90_pruefung/94_selbsttest_ton_film_dok.sql

SPOOL OFF
