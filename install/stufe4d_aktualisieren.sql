-- ===========================================================================
-- ORD_DEMO - Nachtrag 4d (KA_LADEN fuer den Lade-Leitstand) - ABGELOEST
--
-- Seit 5c bringt der Nachtrag der jeweils letzten Stufe, jetzt
-- @install/stufe6_aktualisieren.sql (als SYS), auch die Spalten und das Paket
-- aus 4d mit. Einzeln laesst sich 4d nicht mehr einspielen:
-- KA_LADEN und die Sichten brauchen jetzt KA_ABLEITUNG, KA_ABLEITEN und
-- ORDX ab 0.5. Dieses Skript aendert deshalb nichts mehr, es weist nur den Weg.
-- (Der Stand von 4d steht in der Versionsgeschichte des Repos.)
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED

PROMPT
PROMPT Der Nachtrag 4d ist in Stufe 6 aufgegangen. Bitte als SYS in der PDB:
PROMPT   sqlplus sys@pdborcl as sysdba
PROMPT   @install/stufe6_aktualisieren.sql
PROMPT Es wurde nichts geaendert.
