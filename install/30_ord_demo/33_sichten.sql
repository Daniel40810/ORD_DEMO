-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 33: Sichten
--
-- KA_MEDIUM_UEBERSICHT  flache Liste aller Medien ohne LOBs - die Kenndaten
--                       werden direkt aus den Attributen der ORDSYS-Objekte
--                       gelesen (deren Lesemethoden werfen auf 21c).
-- ONLINE_MEDIA          eine Zeile je Medium mit allen Objektspalten - im
--                       Stil der Tabelle ONLINE_MEDIA aus Oracles frueherem
--                       Beispielschema PM (Product Media).
-- ===========================================================================

PROMPT
PROMPT === 33 ORD_DEMO: Sichten ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE VIEW ka_medium_uebersicht AS
SELECT m.medium_id,
       m.art,
       m.titel,
       s.kuerzel                                         AS sammlung,
       s.name                                            AS sammlung_name,
       o.name                                            AS ort,
       m.aufgenommen_am,
       m.dateiname,
       m.status,
       COALESCE(b.bild.mimeType, a.audio.mimeType,
                v.video.mimeType, d.dokument.mimeType)   AS mime_type,
       COALESCE(b.bild.fileFormat, a.audio.format,
                v.video.format, d.dokument.format)       AS format,
       COALESCE(DBMS_LOB.GETLENGTH(b.bild.source.localData),
                DBMS_LOB.GETLENGTH(a.audio.source.localData),
                DBMS_LOB.GETLENGTH(v.video.source.localData),
                DBMS_LOB.GETLENGTH(d.dokument.source.localData)) AS groesse_bytes,
       COALESCE(b.bild.width,  v.video.width)            AS breite,
       COALESCE(b.bild.height, v.video.height)           AS hoehe,
       COALESCE(a.audio.audioDuration, v.video.videoDuration) AS dauer,
       COALESCE(b.bild.source.srcType, a.audio.source.srcType,
                v.video.source.srcType, d.dokument.source.srcType) AS quelle,
       m.angelegt_am,
       m.geaendert_am
  FROM ka_medium m
  JOIN ka_sammlung s      ON s.sammlung_id = m.sammlung_id
  LEFT JOIN ka_ort o      ON o.ort_id      = m.ort_id
  LEFT JOIN ka_bild b     ON b.medium_id   = m.medium_id
  LEFT JOIN ka_audio a    ON a.medium_id   = m.medium_id
  LEFT JOIN ka_video v    ON v.medium_id   = m.medium_id
  LEFT JOIN ka_dokument d ON d.medium_id   = m.medium_id;

COMMENT ON TABLE ka_medium_uebersicht IS
  'Kuestenarchiv: alle Medien flach, Kenndaten aus den ORDSYS-Attributen';

CREATE OR REPLACE VIEW online_media AS
SELECT m.medium_id,
       m.titel,
       s.kuerzel     AS sammlung,
       m.art,
       b.bild        AS foto,
       b.vorschau    AS foto_vorschau,
       b.stillimage  AS foto_stillimage,
       a.audio       AS audio,
       v.video       AS video,
       v.standbild   AS video_standbild,
       d.dokument    AS dokument
  FROM ka_medium m
  JOIN ka_sammlung s      ON s.sammlung_id = m.sammlung_id
  LEFT JOIN ka_bild b     ON b.medium_id   = m.medium_id
  LEFT JOIN ka_audio a    ON a.medium_id   = m.medium_id
  LEFT JOIN ka_video v    ON v.medium_id   = m.medium_id
  LEFT JOIN ka_dokument d ON d.medium_id   = m.medium_id;

COMMENT ON TABLE online_media IS
  'Kuestenarchiv im Stil von PM.ONLINE_MEDIA: eine Zeile je Medium mit allen ORDSYS-Objektspalten';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
