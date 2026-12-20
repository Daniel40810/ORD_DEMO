-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 27: Sicht ORDX_FORMATE
--
-- Formatkatalog der Engine (aus Java: com.dan.ordx.Format) mit Abgleich gegen
-- den SQL/MM-Katalog von Oracle (ORDSYS.SI_IMAGE_FORMATS): Welche Formate
-- kannte Oracle Multimedia, welche liest ORDX?
-- ===========================================================================

PROMPT
PROMPT === 27 ORDX: Sicht ORDX_FORMATE ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE VIEW ordx_formate AS
SELECT k.format,
       k.art,
       k.mime,
       k.endungen,
       CASE k.text WHEN 'true' THEN 'JA' ELSE 'NEIN' END              AS textformat,
       CASE WHEN o.si_format IS NOT NULL THEN 'JA'
            WHEN k.art = 'BILD' THEN 'NEIN' END                       AS sqlmm_katalog
  FROM JSON_TABLE(ordx_engine.katalog_clob, '$[*]'
         COLUMNS (format   VARCHAR2(10)  PATH '$.format',
                  art      VARCHAR2(10)  PATH '$.art',
                  mime     VARCHAR2(80)  PATH '$.mime',
                  endungen VARCHAR2(200) PATH '$.endungen',
                  text     VARCHAR2(5)   PATH '$.text')) k
  LEFT JOIN ordsys.si_image_formats o
    ON o.si_format = k.format;

COMMENT ON TABLE ordx_formate IS
  'Formatkatalog der ORDX-Engine; SQLMM_KATALOG = JA, wenn Oracle Multimedia das Bildformat fuehrte';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
