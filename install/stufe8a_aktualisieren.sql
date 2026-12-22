-- ===========================================================================
-- ORD_DEMO - Stufe 8a einspielen (das Archiv ohne Oracle Multimedia) - ABGELOEST
--
-- Die Skripte in 20_ordx und 30_ord_demo stehen inzwischen auf 9a. Dieses Skript
-- haette sie eingespielt und danach den alten Stand erwartet. Es aendert deshalb
-- nichts mehr, es weist nur den Weg.
-- (Der fruehere Stand steht in der Versionsgeschichte des Repos.)
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT
PROMPT Einen Stand 8a oder 8b hebt ein einziges Skript auf 9a. Bitte als SYS in der
PROMPT PDB (das Archiv bleibt geladen):
PROMPT   sqlplus sys@pdborcl as sysdba
PROMPT   @install/stufe9a_aktualisieren.sql
PROMPT Von einem Stand davor: neu installieren (@install/install.sql) und laden.
PROMPT Es wurde nichts geaendert.
