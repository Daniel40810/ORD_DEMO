-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 14: Directories ORD_DEMO_MEDIEN und ORD_DEMO_EXPORT
--
-- ORD_DEMO_MEDIEN zeigt auf den Ordner media/ im Repo. Darueber liest ORDX
-- die Medien (BFILE, Stufe 3), und Stufe 4 laedt sie. Nur lesend.
--
-- ORD_DEMO_EXPORT (ab Stufe 4) zeigt auf den Ordner export/ im Repo: Ziel von
-- export (ordx_image.export ...). Lesen und schreiben; der Oracle-Dienst
-- schreibt dort mit UTL_FILE (Schreibprobe im Inventar 4a bestanden).
--
-- Erwartet die Substitutionsvariablen ord_medien und ord_export.
-- ===========================================================================

PROMPT
PROMPT === 14 Directories ORD_DEMO_MEDIEN und ORD_DEMO_EXPORT ===

CREATE OR REPLACE DIRECTORY ord_demo_medien AS '&ord_medien';
GRANT READ ON DIRECTORY ord_demo_medien TO ord_demo;

CREATE OR REPLACE DIRECTORY ord_demo_export AS '&ord_export';
GRANT READ, WRITE ON DIRECTORY ord_demo_export TO ord_demo;

-- ORDX bekommt bewusst keine Rechte auf die Directories (seit Stufe 3a): Die
-- Engine liest und schreibt mit den Rechten des Aufrufers, so wie ORDSYS.
-- Wer ORDX nutzt, braucht selbst READ (und fuer export WRITE). Unterordner
-- (bilder/b01.jpg) sind lesbar.
