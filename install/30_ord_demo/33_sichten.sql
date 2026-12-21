-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 33: Sichten (Stand 4d)
--
-- KA_MEDIUM_UEBERSICHT  flache Liste aller Medien ohne LOBs - die Kenndaten
--                       werden direkt aus den Attributen der ORDSYS-Objekte
--                       gelesen (deren Lesemethoden werfen auf 21c); ab 4d
--                       mit HERKUNFT (am Ende).
-- ONLINE_MEDIA          eine Zeile je Medium mit allen Objektspalten - im
--                       Stil der Tabelle ONLINE_MEDIA aus Oracles frueherem
--                       Beispielschema PM (Product Media).
-- KA_DUBLETTEN          ab 4b: Medien mit gleicher Pruefsumme wie ein zuvor
--                       geladenes Original
-- KA_ROH_VERGLEICH      ab 4b: Objektspur (ORDSYS-Attribute) gegen relationale
--                       Spur (KA_ROH); ABWEICHUNG nennt die Unterschiede
-- KA_LADESTAND          ab 4b: je Medium der letzte Ladelauf mit Schritten,
--                       Warnungen und Dauer - Grundlage der Ladeansicht
-- ===========================================================================

PROMPT
PROMPT === 33 ORD_DEMO: Sichten ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE VIEW ka_medium_uebersicht AS
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.titel,
       s.kuerzel                                         AS sammlung,
       s.name                                            AS sammlung_name,
       o.name                                            AS ort,
       m.aufgenommen_am,
       m.dateiname,
       m.status,
       m.meldung,
       m.pruefsumme,
       od.kennung                                        AS dublette_von,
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
       m.geaendert_am,
       m.herkunft
  FROM ka_medium m
  JOIN ka_sammlung s      ON s.sammlung_id = m.sammlung_id
  LEFT JOIN ka_ort o      ON o.ort_id      = m.ort_id
  LEFT JOIN ka_medium od  ON od.medium_id  = m.dublette_von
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

-- ------------------------------------------------------------- KA_DUBLETTEN
CREATE OR REPLACE VIEW ka_dubletten AS
SELECT d.medium_id,
       d.kennung,
       d.art,
       d.titel,
       d.dateiname,
       o.medium_id    AS original_id,
       o.kennung      AS original_kennung,
       o.titel        AS original_titel,
       o.dateiname    AS original_dateiname,
       d.pruefsumme,
       CASE WHEN d.pruefsumme = o.pruefsumme THEN 'JA' ELSE 'NEIN' END AS pruefsumme_gleich
  FROM ka_medium d
  JOIN ka_medium o ON o.medium_id = d.dublette_von;

COMMENT ON TABLE ka_dubletten IS
  'Kuestenarchiv: Dubletten (gleicher SHA-256 wie ein zuvor geladenes Original), ab 4b';

-- --------------------------------------------------------- KA_ROH_VERGLEICH
-- Gleich heisst: beide NULL oder beide gleich (DECODE vergleicht NULL-sicher).
-- Die relationale Schnittstelle kennt keinen Dateinamen; Unterschiede, die
-- nur von der Endung kommen, sind deshalb moeglich (siehe Teil 96).
CREATE OR REPLACE VIEW ka_roh_vergleich AS
SELECT u.medium_id,
       u.kennung,
       u.art,
       u.status,
       u.dateiname,
       u.mime_type      AS objekt_mime,
       r.mime_type      AS roh_mime,
       u.format         AS objekt_format,
       r.format         AS roh_format,
       u.groesse_bytes  AS objekt_bytes,
       r.bytes          AS roh_bytes,
       u.breite         AS objekt_breite,
       r.breite         AS roh_breite,
       u.hoehe          AS objekt_hoehe,
       r.hoehe          AS roh_hoehe,
       u.dauer          AS objekt_dauer,
       r.dauer          AS roh_dauer,
       r.fehler         AS roh_fehler,
       CASE
         WHEN r.medium_id IS NULL THEN 'keine Zeile in KA_ROH'
         ELSE RTRIM(
                CASE WHEN DECODE(u.mime_type, r.mime_type, 1, 0) = 0         THEN 'mime, '   END ||
                CASE WHEN DECODE(u.format, r.format, 1, 0) = 0               THEN 'format, ' END ||
                CASE WHEN DECODE(u.groesse_bytes, r.bytes, 1, 0) = 0         THEN 'bytes, '  END ||
                CASE WHEN DECODE(u.breite, r.breite, 1, 0) = 0               THEN 'breite, ' END ||
                CASE WHEN DECODE(u.hoehe, r.hoehe, 1, 0) = 0                 THEN 'hoehe, '  END ||
                CASE WHEN DECODE(u.dauer, r.dauer, 1, 0) = 0                 THEN 'dauer, '  END ||
                CASE WHEN (u.status = 'FEHLER' AND r.fehler IS NULL)
                       OR (u.status <> 'FEHLER' AND r.fehler IS NOT NULL)    THEN 'fehler, ' END,
                ', ')
       END              AS abweichung
  FROM ka_medium_uebersicht u
  LEFT JOIN ka_roh r ON r.medium_id = u.medium_id;

COMMENT ON TABLE ka_roh_vergleich IS
  'Kuestenarchiv: Objektspur gegen relationale Spur (KA_ROH); ABWEICHUNG NULL = gleich, ab 4b';

-- ------------------------------------------------------------- KA_LADESTAND
CREATE OR REPLACE VIEW ka_ladestand AS
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.titel,
       m.status,
       m.meldung,
       l.lauf_id,
       l.geladen_am,
       l.schritte,
       l.warnungen,
       l.fehler,
       l.dauer_ms
  FROM ka_medium m
  LEFT JOIN (SELECT p.kennung,
                    p.lauf_id,
                    MIN(p.zeitpunkt)                                      AS geladen_am,
                    LISTAGG(p.schritt || '=' || p.status, ' ')
                      WITHIN GROUP (ORDER BY p.protokoll_id)              AS schritte,
                    SUM(CASE WHEN p.status = 'WARNUNG' THEN 1 ELSE 0 END) AS warnungen,
                    SUM(CASE WHEN p.status = 'FEHLER' THEN 1 ELSE 0 END)  AS fehler,
                    SUM(p.dauer_ms)                                       AS dauer_ms
               FROM ka_ladeprotokoll p
              WHERE p.kennung IS NOT NULL
                AND p.lauf_id = (SELECT MAX(p2.lauf_id)
                                   FROM ka_ladeprotokoll p2
                                  WHERE p2.kennung = p.kennung)
              GROUP BY p.kennung, p.lauf_id) l
    ON l.kennung = m.kennung;

COMMENT ON TABLE ka_ladestand IS
  'Kuestenarchiv: je Medium der letzte Ladelauf (Schritte, Warnungen, Dauer), ab 4b';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
