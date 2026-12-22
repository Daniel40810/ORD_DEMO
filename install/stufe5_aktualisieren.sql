-- ===========================================================================
-- ORD_DEMO - Stufe 5 einspielen - ABGELOEST
--
-- Stufe 5 (Bildwerkstatt, Ableitungsbaum) gehoert laengst zur Installation. Die
-- ORDX-Skripte 20-29 haben inzwischen einen neueren Stand; dieses Skript aendert
-- deshalb nichts mehr, es weist nur den Weg. (Der Stand von 5c steht in der
-- Versionsgeschichte des Repos.)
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
