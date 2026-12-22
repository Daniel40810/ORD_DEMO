-- ===========================================================================
-- ORD_DEMO - Stufe 7a einspielen (ORDX 0.7.0) - ABGELOEST
--
-- Die ORDX-Skripte 20-29 stehen inzwischen auf 0.7.2 (Teilstufe 8a). Dieses
-- Skript haette sie eingespielt und danach 0.7.0 erwartet. Es aendert deshalb
-- nichts mehr, es weist nur den Weg. Ab Stand 7a geht es mit
-- @install/stufe8a_aktualisieren.sql weiter.
-- (Der Stand von 7a steht in der Versionsgeschichte des Repos.)
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT
PROMPT Einen Stand vor 7a hebt kein Nachtrag mehr an. Bitte als SYS in der PDB neu
PROMPT installieren (loescht ORD_DEMO und ORDX und legt beide neu an):
PROMPT   sqlplus sys@pdborcl as sysdba
PROMPT   @install/install.sql
PROMPT und danach als ORD_DEMO:
PROMPT   @install/laden.sql
PROMPT Es wurde nichts geaendert.
