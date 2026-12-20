-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 14: Directory ORD_DEMO_MEDIEN
-- Zeigt auf den Ordner media/ im Repo. Darueber laedt Stufe 4 die Medien
-- (BFILE). Nur lesend - geschrieben wird ausschliesslich in die Datenbank.
-- Erwartet die Substitutionsvariable ord_medien.
-- ===========================================================================

PROMPT
PROMPT === 14 Directory ORD_DEMO_MEDIEN ===

CREATE OR REPLACE DIRECTORY ord_demo_medien AS '&ord_medien';

GRANT READ ON DIRECTORY ord_demo_medien TO ord_demo;
GRANT READ ON DIRECTORY ord_demo_medien TO ordx;
