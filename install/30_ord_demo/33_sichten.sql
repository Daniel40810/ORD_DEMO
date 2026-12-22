-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 33: Sichten (Stand 7c)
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
-- KA_BILDMERKMALE       ab 6b: Merkmale je Bild und Film als Zahlen und als
--                       Text, mit der Angabe, ob sie noch aktuell sind
-- KA_METADATENSTAND     ab 7b: je Medium, welche Metadaten abgelegt sind,
--                       Fassung des XMP, Position, Spur und AKTUELL
-- KA_POSITIONEN         ab 7b: Positionen (Punkte) und Spuren (Linien) der
--                       Medien mit Fundort und Abstand zu ihm in Metern
-- KA_TEXTSTAND          ab 7c: je Dokument Umfang und Sprache seines Textes,
--                       Befunde und AKTUELL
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
-- muessen aktuell sein; ab 7b bei der Art METADATEN auch aus der Fassung des
-- XMP, die heute gilt. Sonst NEIN: ka_ableiten.erneuern rechnet neu.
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
               AND (a.art <> 'METADATEN' OR (md.bearbeitet_am IS NOT NULL AND a.fassung = md.xmp_fassung))
              THEN 'JA' ELSE 'NEIN' END,
         a.pruefsumme
    FROM baum b
    JOIN ka_ableitung a      ON a.medium_id = b.medium_id
                            AND NVL(a.eltern_id, 0) = b.ableitung_id
    LEFT JOIN ka_medium w    ON w.medium_id = a.wz_medium_id
    LEFT JOIN ka_metadaten md ON md.medium_id = a.medium_id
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
            WHEN a.art = 'METADATEN'         THEN 'XMP-Fassung ' || a.fassung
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

-- --------------------------------------------------------- KA_BILDMERKMALE
-- Eine Zeile je Medium mit Merkmalen (Bilder; Filme mit dem Standbild).
-- MERKMALE ist die Textform von ORDX ("farbe|histogramm|positionen|textur"),
-- so gehen sie in ordx_format.aehnlichkeit und in ORD_Studio; die uebrigen
-- Spalten sind daraus gelesen. AKTUELL ist JA, wenn das Bild heute noch
-- dieselbe SHA-256 hat und ORDX in den ersten beiden Stellen dieselbe Version
-- (die dritte aendert keine Ergebnisse); sonst rechnet ka_aehnlich.nachholen
-- neu.
CREATE OR REPLACE VIEW ka_bildmerkmale AS
WITH x AS (
  SELECT /*+ NO_MERGE */
         b.medium_id,
         ordx.ordx_si.merkmalstext(b.stillimage) AS merkmale,
         b.stillimage.width_SI                   AS breite,
         b.stillimage.height_SI                  AS hoehe,
         b.stillimage.format_SI                  AS format
    FROM ka_bild b
   WHERE b.stillimage IS NOT NULL
  UNION ALL
  SELECT v.medium_id,
         ordx.ordx_si.merkmalstext(v.stillimage),
         v.stillimage.width_SI,
         v.stillimage.height_SI,
         v.stillimage.format_SI
    FROM ka_video v
   WHERE v.stillimage IS NOT NULL
),
y AS (
  SELECT x.medium_id,
         x.merkmale,
         x.breite,
         x.hoehe,
         x.format,
         SUBSTR(x.merkmale, 1, 6)                                          AS farbe,
         SUBSTR(x.merkmale, INSTR(x.merkmale, '|') + 1,
                INSTR(x.merkmale, '|', 1, 2) - INSTR(x.merkmale, '|') - 1) AS histogramm,
         SUBSTR(x.merkmale, INSTR(x.merkmale, '|', 1, 3) + 1)              AS textur
    FROM x
   WHERE x.merkmale IS NOT NULL
)
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.titel,
       s.kuerzel                                                           AS sammlung,
       k.quelle,
       y.format,
       y.breite,
       y.hoehe,
       y.farbe,
       TO_NUMBER(SUBSTR(y.farbe, 1, 2), 'XX')                              AS rot,
       TO_NUMBER(SUBSTR(y.farbe, 3, 2), 'XX')                              AS gruen,
       TO_NUMBER(SUBSTR(y.farbe, 5, 2), 'XX')                              AS blau,
       REGEXP_COUNT(y.histogramm, ':')                                     AS farben,
       SUBSTR(y.histogramm, 1, 6)                                          AS hauptfarbe,
       TO_NUMBER(REGEXP_SUBSTR(y.histogramm, '[0-9.]+', 8), '9990D9999',
                 'NLS_NUMERIC_CHARACTERS=''.,''')                          AS hauptanteil,
       TO_NUMBER(REGEXP_SUBSTR(y.textur, '[^ ]+', 1, 1), '9990D9999',
                 'NLS_NUMERIC_CHARACTERS=''.,''')                          AS grobheit,
       TO_NUMBER(REGEXP_SUBSTR(y.textur, '[^ ]+', 1, 2), '9990D9999',
                 'NLS_NUMERIC_CHARACTERS=''.,''')                          AS kontrast,
       TO_NUMBER(REGEXP_SUBSTR(y.textur, '[^ ]+', 1, 3), '9990D9999',
                 'NLS_NUMERIC_CHARACTERS=''.,''')                          AS gerichtetheit,
       TO_NUMBER(REGEXP_SUBSTR(y.textur, '[^ ]+', 1, 4), '9990D9999',
                 'NLS_NUMERIC_CHARACTERS=''.,''')                          AS richtung,
       TO_NUMBER(REGEXP_SUBSTR(y.textur, '[^ ]+', 1, 5), '9990D9999',
                 'NLS_NUMERIC_CHARACTERS=''.,''')                          AS kanten,
       CASE WHEN REGEXP_SUBSTR(k.ordx_version, '^[0-9]+[.][0-9]+')
                 = REGEXP_SUBSTR(ordx.ordx_info.version, '^[0-9]+[.][0-9]+')
             AND (   (k.quelle = 'BILD' AND k.pruefsumme = m.pruefsumme)
                  OR (k.quelle = 'STANDBILD' AND k.pruefsumme = a.pruefsumme
                      AND a.eltern_pruefsumme = m.pruefsumme))
            THEN 'JA' ELSE 'NEIN' END                                      AS aktuell,
       k.ordx_version,
       k.dauer_ms,
       k.gerechnet_am,
       y.merkmale
  FROM y
  JOIN ka_medium m         ON m.medium_id = y.medium_id
  JOIN ka_sammlung s       ON s.sammlung_id = m.sammlung_id
  LEFT JOIN ka_merkmal k   ON k.medium_id = y.medium_id
  LEFT JOIN ka_ableitung a ON a.medium_id = y.medium_id AND a.art = 'STANDBILD';

COMMENT ON TABLE ka_bildmerkmale IS
  'Kuestenarchiv: Merkmale nach SQL/MM Still Image je Bild und Film (Farbe, Histogramm, Position, Textur), mit AKTUELL, ab 6b';

-- ------------------------------------------------------- KA_METADATENSTAND
-- Je Medium mit einer Zeile in KA_METADATEN: welche Dokumente abgelegt sind
-- (J/N), die Bloecke der Datei (ARTEN), die Fassung des XMP, die Position und
-- die Spur. AKTUELL ist JA, wenn das Original heute noch dieselbe SHA-256 hat
-- und ORDX in den ersten beiden Stellen dieselbe Version; sonst liest
-- ka_meta.nachholen neu.
CREATE OR REPLACE VIEW ka_metadatenstand AS
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.status,
       x.arten,
       x.dokumente,
       CASE WHEN x.ordimage IS NOT NULL THEN 'J' ELSE 'N' END        AS ordimage,
       CASE WHEN x.exif     IS NOT NULL THEN 'J' ELSE 'N' END        AS exif,
       CASE WHEN x.iptc     IS NOT NULL THEN 'J' ELSE 'N' END        AS iptc,
       CASE WHEN x.xmp      IS NOT NULL THEN 'J' ELSE 'N' END        AS xmp,
       CASE WHEN x.medium   IS NOT NULL THEN 'J' ELSE 'N' END        AS medium,
       CASE WHEN x.bearbeitet_am IS NOT NULL THEN x.xmp_fassung END   AS xmp_fassung,
       x.bearbeitet_von,
       x.bearbeitet_am,
       p.quelle                                                      AS position,
       (SELECT COUNT(*) FROM ka_spur s WHERE s.medium_id = m.medium_id) AS spuren,
       CASE WHEN x.pruefsumme = m.pruefsumme
             AND REGEXP_SUBSTR(x.ordx_version, '^[0-9]+[.][0-9]+')
                 = REGEXP_SUBSTR(ordx.ordx_info.version, '^[0-9]+[.][0-9]+')
            THEN 'JA' ELSE 'NEIN' END                                AS aktuell,
       x.befunde,
       x.ordx_version,
       x.dauer_ms,
       x.gelesen_am
  FROM ka_metadaten x
  JOIN ka_medium m        ON m.medium_id = x.medium_id
  LEFT JOIN ka_position p ON p.medium_id = x.medium_id;

COMMENT ON TABLE ka_metadatenstand IS
  'Kuestenarchiv: je Medium die abgelegten Metadaten (J/N), Fassung des XMP, Position, Spuren und AKTUELL, ab 7b';

-- ----------------------------------------------------------- KA_POSITIONEN
-- Eine Zeile je Position (FORM PUNKT, aus KA_POSITION) und je Spur eines
-- GPX-Dokuments (FORM LINIE, aus KA_SPUR), mit dem Fundort laut Manifest und
-- dem Abstand zu ihm in Metern (geodaetisch, Toleranz 0,05 m):
--   SELECT kennung, quelle, ort, ort_abstand_m FROM ka_positionen ORDER BY kennung
CREATE OR REPLACE VIEW ka_positionen AS
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.titel,
       'PUNKT'                                                       AS form,
       p.quelle,
       p.breite,
       p.laenge,
       p.hoehe,
       CAST(NULL AS NUMBER)                                          AS spur_laenge_m,
       o.kuerzel                                                     AS ort,
       ROUND(SDO_GEOM.SDO_DISTANCE(p.punkt, o.geometrie, 0.05, 'unit=M'), 2) AS ort_abstand_m,
       p.abweichung_m,
       p.hinweis,
       p.punkt                                                       AS geometrie
  FROM ka_position p
  JOIN ka_medium m   ON m.medium_id = p.medium_id
  LEFT JOIN ka_ort o ON o.ort_id    = m.ort_id
UNION ALL
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.titel,
       'LINIE',
       'GPX',
       NULL,
       NULL,
       NULL,
       s.laenge_m,
       o.kuerzel,
       ROUND(SDO_GEOM.SDO_DISTANCE(s.linie, o.geometrie, 0.05, 'unit=M'), 2),
       NULL,
       s.hinweis,
       s.linie
  FROM ka_spur s
  JOIN ka_medium m   ON m.medium_id = s.medium_id
  LEFT JOIN ka_ort o ON o.ort_id    = m.ort_id;

COMMENT ON TABLE ka_positionen IS
  'Kuestenarchiv: Positionen (Punkte) und Spuren (Linien) der Medien mit Fundort und Abstand zu ihm in Metern, ab 7b';

-- ------------------------------------------------------------ KA_TEXTSTAND
-- Je Dokument mit einer Zeile in KA_TEXT: Umfang, Sprache und woher sie kommt,
-- der Anfang des Textes. AKTUELL wie bei KA_METADATENSTAND; ka_volltext.
-- nachholen liest veraltete neu.
CREATE OR REPLACE VIEW ka_textstand AS
SELECT m.medium_id,
       m.kennung,
       m.titel,
       m.status,
       d.dokument.format                                             AS format,
       t.zeichen,
       t.woerter,
       t.sprache,
       t.sprache_quelle,
       t.sprache_abstand,
       t.sprachen,
       CASE WHEN t.pruefsumme = m.pruefsumme
             AND REGEXP_SUBSTR(t.ordx_version, '^[0-9]+[.][0-9]+')
                 = REGEXP_SUBSTR(ordx.ordx_info.version, '^[0-9]+[.][0-9]+')
            THEN 'JA' ELSE 'NEIN' END                                AS aktuell,
       DBMS_LOB.SUBSTR(t.text, 200, 1)                               AS anfang,
       t.befunde,
       t.ordx_version,
       t.dauer_ms,
       t.gelesen_am
  FROM ka_text t
  JOIN ka_medium m        ON m.medium_id = t.medium_id
  LEFT JOIN ka_dokument d ON d.medium_id = t.medium_id;

COMMENT ON TABLE ka_textstand IS
  'Kuestenarchiv: je Dokument Umfang und Sprache des Textes, Befunde und AKTUELL, ab 7c';

-- --------------------------------------------------------- KA_MODERNQUELLE
-- Je Medium der Stand, an dem KA_MIGRATION eine Zeile in KA_MODERN misst
-- (Bauplan 8a Nr. 9). Eine Stelle fuer beide Seiten: anlegen schreibt diese
-- Werte ab, KA_MODERNSTAND vergleicht sie. KOPF_STAND enthaelt keinen Text,
-- nur Fingerabdruecke (ORA_HASH) und Nummern; GEAENDERT_AM taugte dafuer nicht,
-- es zaehlt nur ganze Sekunden. FORM zaehlt den Aufbau des Dokuments:
--   1  erster Stand 8a: Zeitpunkte in EXIF als date
--   2  Zeitpunkte in EXIF als timestamp
CREATE OR REPLACE VIEW ka_modernquelle AS
SELECT m.medium_id,
       m.kennung,
       m.art,
       m.titel,
       m.status,
       m.pruefsumme,
       m.art || '.' || m.status || '.' || m.herkunft || '.' || m.dublette_von
         || '.' || TO_CHAR(m.aufgenommen_am, 'YYYYMMDDHH24MISS')
         || '.' || ORA_HASH(m.titel) || '.' || ORA_HASH(m.beschreibung) || '.' || ORA_HASH(m.schlagworte)
         || '.' || ORA_HASH(m.dateiname) || '.' || ORA_HASH(m.meldung)
         || '.' || ORA_HASH(s.kuerzel || '|' || s.name)
         || '.' || ORA_HASH(o.kuerzel || '|' || o.name || '|' || o.gemeinde || '|' || o.region) AS kopf_stand,
       CASE WHEN x.bearbeitet_am IS NOT NULL THEN x.xmp_fassung END AS xmp_fassung,
       (SELECT COUNT(*) || '.' || NVL(SUM(ORA_HASH(a.ableitung_id || '|' || a.eltern_id || '|' || a.pruefsumme
                                                   || '|' || a.bezeichnung)), 0)
          FROM ka_ableitung a
         WHERE a.medium_id = m.medium_id)                           AS bilder_stand,
       ordx.ordx_info.version                                       AS ordx_version,
       2                                                            AS form
  FROM ka_medium m
  JOIN ka_sammlung s       ON s.sammlung_id = m.sammlung_id
  LEFT JOIN ka_ort o       ON o.ort_id      = m.ort_id
  LEFT JOIN ka_metadaten x ON x.medium_id   = m.medium_id;

COMMENT ON TABLE ka_modernquelle IS
  'Kuestenarchiv: je Medium Pruefsumme, Fingerabdruck von Kopfsatz und Ableitungen, Fassung des XMP - Massstab fuer KA_MODERN, ab 8a';

-- ---------------------------------------------------------- KA_MODERNSTAND
-- Eine Zeile je Medium, auch wenn es in KA_MODERN fehlt. AKTUELL ist JA, wenn
-- Original, Kopfsatz, Fassung des XMP, Ableitungen, die ersten beiden Stellen
-- der ORDX-Version und die Form noch dieselben sind; GRUND nennt, was nicht:
--   SELECT kennung, grund FROM ka_modernstand WHERE aktuell = 'NEIN'
-- ka_migration.nachholen ueberfuehrt genau diese Medien.
CREATE OR REPLACE VIEW ka_modernstand AS
SELECT y.medium_id,
       y.kennung,
       y.art,
       y.titel,
       y.status,
       CASE WHEN y.grund IS NULL THEN 'JA' ELSE 'NEIN' END AS aktuell,
       y.grund,
       y.bytes,
       y.bilder,
       y.bilder_bytes,
       y.xmp_fassung,
       y.pruefsumme,
       y.hinweise,
       y.ordx_version,
       y.dauer_ms,
       y.ueberfuehrt_am
  FROM (SELECT q.medium_id,
               q.kennung,
               q.art,
               q.titel,
               q.status,
               CASE WHEN n.medium_id IS NULL THEN 'fehlt'
                    ELSE LTRIM(CASE WHEN NVL(n.pruefsumme, '-') <> NVL(q.pruefsumme, '-') THEN ', Original' END
                               || CASE WHEN n.kopf_stand <> q.kopf_stand THEN ', Kopfsatz' END
                               || CASE WHEN NVL(n.xmp_fassung, -1) <> NVL(q.xmp_fassung, -1) THEN ', XMP-Fassung' END
                               || CASE WHEN n.bilder_stand <> q.bilder_stand THEN ', Ableitungen' END
                               || CASE WHEN REGEXP_SUBSTR(n.ordx_version, '^[0-9]+[.][0-9]+')
                                            <> REGEXP_SUBSTR(q.ordx_version, '^[0-9]+[.][0-9]+')
                                       THEN ', ORDX-Version' END
                               || CASE WHEN NVL(n.form, 1) <> q.form THEN ', Form' END, ', ')
               END                                                   AS grund,
               DBMS_LOB.GETLENGTH(n.inhalt)                          AS bytes,
               (SELECT COUNT(*) FROM ka_modern_bild b WHERE b.medium_id = n.medium_id) AS bilder,
               (SELECT SUM(DBMS_LOB.GETLENGTH(b.inhalt)) FROM ka_modern_bild b
                 WHERE b.medium_id = n.medium_id)                    AS bilder_bytes,
               n.xmp_fassung,
               n.pruefsumme,
               n.hinweise,
               n.ordx_version,
               n.dauer_ms,
               n.ueberfuehrt_am
          FROM ka_modernquelle q
          LEFT JOIN ka_modern n ON n.medium_id = q.medium_id) y;

COMMENT ON TABLE ka_modernstand IS
  'Kuestenarchiv: je Medium, ob KA_MODERN noch passt (AKTUELL, GRUND), mit Groesse und Zahl der Bilder, ab 8a';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
