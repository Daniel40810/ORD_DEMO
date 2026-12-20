-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 14: Directory ORD_DEMO_MEDIEN
-- Zeigt auf den Ordner media/ im Repo. Darueber liest ORDX die Medien
-- (BFILE, Stufe 3), und Stufe 4 laedt sie. Nur lesend - geschrieben wird ausschliesslich in die Datenbank.
-- Erwartet die Substitutionsvariable ord_medien.
-- ===========================================================================

PROMPT
PROMPT === 14 Directory ORD_DEMO_MEDIEN ===

CREATE OR REPLACE DIRECTORY ord_demo_medien AS '&ord_medien';

GRANT READ ON DIRECTORY ord_demo_medien TO ord_demo;

-- ORDX bekommt bewusst kein Leserecht (seit Stufe 3a): Die Engine liest mit
-- den Rechten des Aufrufers, so wie ORDSYS. Wer ORDX nutzt, braucht selbst
-- READ auf das Directory. Unterordner (bilder/b01.jpg) sind lesbar.
