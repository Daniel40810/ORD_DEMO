-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 29: Rechte und Sichtbarkeit von ORDX
--
-- Java mit den Rechten des Aufrufers: Die OJVM sucht die Klasse einer
-- Aufrufspezifikation mit AUTHID CURRENT_USER im Schema des Aufrufers
-- (ORA-29540, Rauchtest Stufe 3a). Die Einstiegsklasse OrdxDb bekommt
-- deshalb ein oeffentliches Synonym - wie Oracles eigene Java-Klassen - und
-- EXECUTE fuer die Benutzer der Engine. Die uebrigen Klassen erreicht OrdxDb
-- intern; sie brauchen weder Synonym noch Recht.
--
-- ORD_DEMO bekommt EXECUTE auf die oeffentliche API (ORDX_INFO, ORDX_FEHLER,
-- ORDX_SOURCE, ORDX_FORMAT, ab 3b ORDX_IMAGE, ab 3c ORDX_AUDIO, ORDX_VIDEO,
-- ORDX_DOC, ab 5b ORDX_SI, ab 8a ORDX_MODERN) und SELECT auf ORDX_FORMATE. ORDX_ENGINE, ORDX_INTERN,
-- ORDX_VORLAGE (ab 6a) und ORDX_KOMMENTAR bleiben intern.
-- ===========================================================================

PROMPT
PROMPT === 29 ORDX: Rechte und Synonym der Einstiegsklasse ===

CREATE OR REPLACE PUBLIC SYNONYM "com/dan/ordx/db/OrdxDb" FOR ordx."com/dan/ordx/db/OrdxDb";
GRANT EXECUTE ON ordx."com/dan/ordx/db/OrdxDb" TO ord_demo;

GRANT EXECUTE ON ordx.ordx_info   TO ord_demo;
GRANT EXECUTE ON ordx.ordx_fehler TO ord_demo;
GRANT EXECUTE ON ordx.ordx_source TO ord_demo;
GRANT EXECUTE ON ordx.ordx_format TO ord_demo;
GRANT EXECUTE ON ordx.ordx_image  TO ord_demo;
GRANT EXECUTE ON ordx.ordx_audio  TO ord_demo;
GRANT EXECUTE ON ordx.ordx_video  TO ord_demo;
GRANT EXECUTE ON ordx.ordx_doc    TO ord_demo;
GRANT EXECUTE ON ordx.ordx_si     TO ord_demo;
GRANT EXECUTE ON ordx.ordx_modern TO ord_demo;
GRANT SELECT  ON ordx.ordx_formate TO ord_demo;
