-- ===========================================================================
-- ORD_DEMO - Stufe 5 einspielen - ABGELOEST
--
-- Seit 6a bringt @install/stufe6_aktualisieren.sql (als SYS) auch Stufe 5 mit:
-- die Bildwerkstatt (5a, 5b) und den Ableitungsbaum (5c). Die ORDX-Skripte
-- 20-29 haben jetzt den Stand 0.6.0; dieses Skript wuerde sie einspielen und
-- sich dann ueber die Version beschweren. Es aendert deshalb nichts mehr, es
-- weist nur den Weg. (Der Stand von 5c steht in der Versionsgeschichte.)
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT
PROMPT Stufe 5 ist in Stufe 6 aufgegangen. Bitte als SYS in der PDB:
PROMPT   sqlplus sys@pdborcl as sysdba
PROMPT   @install/stufe6_aktualisieren.sql
PROMPT Es wurde nichts geaendert.
