-- ===========================================================================
-- ORD_DEMO - Nachtrag 4d (KA_LADEN fuer den Lade-Leitstand) - ABGELOEST
--
-- Die Spalten und das Paket aus 4d gehoeren laengst zur Installation; einzeln
-- laesst sich 4d nicht mehr einspielen. Dieses Skript aendert deshalb nichts
-- mehr, es weist nur den Weg. (Der Stand von 4d steht in der Versionsgeschichte
-- des Repos.)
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
