-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 33: Sichten (Stand 5c)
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
-- KA_ABLEITUNGSBAUM     ab 5c: Original und Ableitungen als Baum, mit Kenndaten
--                       und der Angabe, ob eine Ableitung noch aktuell ist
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

-- ------------------------------------------------------- KA_ABLEITUNGSBAUM
-- Je Medium mit Ableitungen das Original (EBENE 0) und darunter der Baum.
-- FOLGE sortiert ihn so, dass Kinder direkt unter ihren Eltern stehen:
--   SELECT LPAD(' ', 2 * ebene) || bezeichnung, format, breite, hoehe, aktuell
--     FROM ka_ableitungsbaum WHERE kennung = 'B01' ORDER BY folge
-- AKTUELL ist JA, wenn der Inhalt da ist und aus genau dem gerechnet wurde,
-- was heute in den Eltern (und im Wasserzeichenbild) steht - auch die Eltern
-- muessen aktuell sein. Sonst NEIN: ka_ableiten.erneuern rechnet neu.
CREATE OR REPLACE VIEW ka_ableitungsbaum AS
WITH baum (medium_id, ableitung_id, ebene, pfad, aktuell, inhalt_sha) AS (
  SELECT m.medium_id,
         0,
         0,
         CAST(m.kennung AS VARCHAR2(4000)),
         CAST('JA' AS VARCHAR2(4)),
         m.pruefsumme
    FROM ka_medium m
   WHERE m.medium_id IN (SELECT x.medium_id FROM ka_ableitung x)
  UNION ALL
  SELECT a.medium_id,
         a.ableitung_id,
         b.ebene + 1,
         SUBSTRB(b.pfad, 1, 3700) || ' > ' || a.bezeichnung,
         CASE WHEN b.aktuell = 'JA'
               AND a.pruefsumme IS NOT NULL
               AND a.eltern_pruefsumme = b.inhalt_sha
               AND (a.wz_pruefsumme IS NULL OR a.wz_pruefsumme = w.pruefsumme)
              THEN 'JA' ELSE 'NEIN' END,
         a.pruefsumme
    FROM baum b
    JOIN ka_ableitung a   ON a.medium_id = b.medium_id
                         AND NVL(a.eltern_id, 0) = b.ableitung_id
    LEFT JOIN ka_medium w ON w.medium_id = a.wz_medium_id
)
SEARCH DEPTH FIRST BY medium_id, ableitung_id SET folge
SELECT b.folge,
       b.ebene,
       b.medium_id,
       m.kennung,
       NULLIF(b.ableitung_id, 0)                          AS ableitung_id,
       a.eltern_id,
       NVL(a.art, 'ORIGINAL')                             AS art,
       NVL(a.bezeichnung, m.titel)                        AS bezeichnung,
       a.herkunft,
       a.rezept,
       CASE WHEN a.wz_text IS NOT NULL       THEN 'Wasserzeichen "' || a.wz_text || '"'
            WHEN a.wz_pruefsumme IS NOT NULL THEN 'Wasserzeichen ' || NVL(w.kennung, '(Bild geloescht)')
            WHEN a.art = 'STANDBILD'         THEN 'Bild 1 des Films'
            ELSE a.befehl END                             AS rechenweg,
       a.wz_eigenschaften,
       CASE a.ablage WHEN 'KA_ABLEITUNG'       THEN a.bild.fileFormat
                     WHEN 'KA_BILD.VORSCHAU'   THEN k.vorschau.fileFormat
                     WHEN 'KA_VIDEO.STANDBILD' THEN v.standbild.fileFormat
                     ELSE COALESCE(k.bild.fileFormat, v.video.format) END       AS format,
       CASE a.ablage WHEN 'KA_ABLEITUNG'       THEN a.bild.contentFormat
                     WHEN 'KA_BILD.VORSCHAU'   THEN k.vorschau.contentFormat
                     WHEN 'KA_VIDEO.STANDBILD' THEN v.standbild.contentFormat
                     ELSE k.bild.contentFormat END                              AS inhaltsformat,
       CASE a.ablage WHEN 'KA_ABLEITUNG'       THEN a.bild.width
                     WHEN 'KA_BILD.VORSCHAU'   THEN k.vorschau.width
                     WHEN 'KA_VIDEO.STANDBILD' THEN v.standbild.width
                     ELSE COALESCE(k.bild.width, v.video.width) END             AS breite,
       CASE a.ablage WHEN 'KA_ABLEITUNG'       THEN a.bild.height
                     WHEN 'KA_BILD.VORSCHAU'   THEN k.vorschau.height
                     WHEN 'KA_VIDEO.STANDBILD' THEN v.standbild.height
                     ELSE COALESCE(k.bild.height, v.video.height) END           AS hoehe,
       CASE a.ablage WHEN 'KA_ABLEITUNG'       THEN DBMS_LOB.GETLENGTH(a.bild.source.localData)
                     WHEN 'KA_BILD.VORSCHAU'   THEN DBMS_LOB.GETLENGTH(k.vorschau.source.localData)
                     WHEN 'KA_VIDEO.STANDBILD' THEN DBMS_LOB.GETLENGTH(v.standbild.source.localData)
                     ELSE COALESCE(DBMS_LOB.GETLENGTH(k.bild.source.localData),
                                   DBMS_LOB.GETLENGTH(v.video.source.localData)) END AS bytes,
       b.aktuell,
       b.inhalt_sha                                       AS pruefsumme,
       a.hinweise,
       a.wz_logging,
       a.ablage,
       a.ordx_version,
       a.dauer_ms,
       a.gerechnet_am,
       b.pfad
  FROM baum b
  JOIN ka_medium m         ON m.medium_id    = b.medium_id
  LEFT JOIN ka_ableitung a ON a.ableitung_id = b.ableitung_id
  LEFT JOIN ka_medium w    ON w.medium_id    = a.wz_medium_id
  LEFT JOIN ka_bild k      ON k.medium_id    = b.medium_id
  LEFT JOIN ka_video v     ON v.medium_id    = b.medium_id;

COMMENT ON TABLE ka_ableitungsbaum IS
  'Kuestenarchiv: Original und Ableitungen als Baum (ORDER BY folge), mit Rechenweg, Kenndaten und AKTUELL, ab 5c';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
