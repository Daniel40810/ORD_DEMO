-- ===========================================================================
-- ORD_DEMO - Stufe 7c Teil 2 einspielen (Volltext im Archiv) - ABGELOEST
--
-- Die Skripte in 20_ordx und 30_ord_demo stehen inzwischen auf 8a (ORDX 0.7.2).
-- Dieses Skript haette sie eingespielt und danach den alten Stand erwartet. Es
-- aendert deshalb nichts mehr, es weist nur den Weg.
-- (Der fruehere Stand steht in der Versionsgeschichte des Repos.)
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT
PROMPT Einen Stand 7a, 7b oder 7c hebt ein einziges Skript auf 8a. Bitte als SYS in
PROMPT der PDB (das Archiv bleibt geladen):
PROMPT   sqlplus sys@pdborcl as sysdba
PROMPT   @install/stufe8a_aktualisieren.sql
PROMPT Es wurde nichts geaendert.
