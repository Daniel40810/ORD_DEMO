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
PROMPT Von diesem Stand fuehrt kein Nachtrag mehr weiter. Bitte neu installieren und das
PROMPT Archiv neu laden:
PROMPT   sqlplus sys@pdborcl as sysdba      @install/install.sql
PROMPT   sqlplus ord_demo@pdborcl           @install/laden.sql
PROMPT Es wurde nichts geaendert.
