-- ===========================================================================
-- ORD_DEMO - Stufe 6 einspielen - ABGELOEST
--
-- Die ORDX-Skripte 20-29 und die Skripte von ORD_DEMO stehen inzwischen auf 7c
-- (ORDX 0.7.1). Dieses Skript haette sie eingespielt und sich danach ueber die
-- Version beschwert: ORDX waere schon ersetzt gewesen, das Archiv nicht. Es
-- aendert deshalb nichts mehr, es weist nur den Weg. (Der Stand von 6b steht in
-- der Versionsgeschichte des Repos.)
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
