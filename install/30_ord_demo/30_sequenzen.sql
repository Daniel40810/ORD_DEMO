-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 30: Sequenzen (Stand 4b)
--
-- IDs der Stammdaten und Medien per Sequence + Trigger; Ladelauf und
-- Ladeprotokoll (ab 4b) vergibt das Paket KA_LADEN direkt.
-- ===========================================================================

PROMPT
PROMPT === 30 ORD_DEMO: Sequenzen ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE SEQUENCE ka_sammlung_seq START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE ka_ort_seq      START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE ka_medium_seq   START WITH 1000 INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE ka_ladelauf_seq START WITH 1    INCREMENT BY 1 NOCACHE;
CREATE SEQUENCE ka_ladeprotokoll_seq START WITH 1 INCREMENT BY 1 CACHE 100;
