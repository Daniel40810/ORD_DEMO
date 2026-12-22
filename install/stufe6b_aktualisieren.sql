-- ===========================================================================
-- ORD_DEMO - Stufe 6b einspielen (Aehnlichkeit im Archiv) - ABGELOEST
--
-- KA_LADEN und die Sichten, die dieses Skript einspielte, stehen inzwischen auf
-- 7c und brauchen ORDX 0.7.1. Es aendert deshalb nichts mehr, es weist nur den
-- Weg. (Der Stand von 6b steht in der Versionsgeschichte des Repos.)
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
