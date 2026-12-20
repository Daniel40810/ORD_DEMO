-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 31: Kern-Tabellen des Kuestenarchivs
--
-- KA_SAMMLUNG   Themen: Leuchttuerme, Robben, Hafen ...
-- KA_ORT        Fundorte mit Punktgeometrie (SRID 8307)
-- KA_MEDIUM     Kopfsatz je Medium (Titel, Art, Sammlung, Ort, Status)
-- KA_BILD       ORDImage + Vorschau (ORDImage) + SI_StillImage
-- KA_AUDIO      ORDAudio
-- KA_VIDEO      ORDVideo + Standbild (ORDImage)
-- KA_DOKUMENT   ORDDoc
--
-- Art-Kopplung: Jede Detailtabelle hat eine feste Spalte ART und einen
-- Fremdschluessel (MEDIUM_ID, ART) auf KA_MEDIUM. Ein Bild-Datensatz kann
-- so nur an einem Medium der Art BILD haengen - rein deklarativ.
--
-- Alle Medien-LOBs als SecureFiles im Tablespace ORD_DEMO_DATA, ohne
-- COMPRESS/DEDUPLICATE (Lizenz Advanced Compression).
-- Raeumliche Metadaten und Indizes folgen in Stufe 7.
-- ===========================================================================

PROMPT
PROMPT === 31 ORD_DEMO: Tabellen ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

-- ---------------------------------------------------------------- KA_SAMMLUNG
CREATE TABLE ka_sammlung (
  sammlung_id    NUMBER(10)     NOT NULL,
  kuerzel        VARCHAR2(30)   NOT NULL,
  name           VARCHAR2(100)  NOT NULL,
  beschreibung   VARCHAR2(4000),
  farbe          VARCHAR2(7),
  reihenfolge    NUMBER(3)      DEFAULT 0 NOT NULL,
  angelegt_am    DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_sammlung_pk         PRIMARY KEY (sammlung_id),
  CONSTRAINT ka_sammlung_kuerzel_uk UNIQUE (kuerzel),
  CONSTRAINT ka_sammlung_kuerzel_ck CHECK (kuerzel = UPPER(kuerzel)),
  CONSTRAINT ka_sammlung_farbe_ck   CHECK (farbe IS NULL OR REGEXP_LIKE(farbe, '^#[0-9A-F]{6}$'))
);

COMMENT ON TABLE  ka_sammlung              IS 'Kuestenarchiv: Sammlungen (Themen) wie Leuchttuerme, Robben, Hafen';
COMMENT ON COLUMN ka_sammlung.kuerzel      IS 'Fachlicher Schluessel in Grossbuchstaben, z. B. LEUCHTTURM';
COMMENT ON COLUMN ka_sammlung.farbe        IS 'Kennfarbe fuer ORD_Studio als #RRGGBB';
COMMENT ON COLUMN ka_sammlung.reihenfolge  IS 'Anzeigereihenfolge';

-- -------------------------------------------------------------------- KA_ORT
CREATE TABLE ka_ort (
  ort_id         NUMBER(10)     NOT NULL,
  name           VARCHAR2(200)  NOT NULL,
  region         VARCHAR2(100),
  beschreibung   VARCHAR2(4000),
  geometrie      MDSYS.SDO_GEOMETRY,
  angelegt_am    DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_ort_pk       PRIMARY KEY (ort_id),
  CONSTRAINT ka_ort_name_uk  UNIQUE (name),
  CONSTRAINT ka_ort_srid_ck  CHECK (geometrie.sdo_srid = 8307),
  CONSTRAINT ka_ort_gtype_ck CHECK (geometrie.sdo_gtype = 2001)
);

COMMENT ON TABLE  ka_ort           IS 'Kuestenarchiv: Fundorte';
COMMENT ON COLUMN ka_ort.region    IS 'z. B. Nordsee, Ostsee, Helgoland';
COMMENT ON COLUMN ka_ort.geometrie IS 'Punkt (SDO_GTYPE 2001) in WGS84 (SRID 8307)';

-- ----------------------------------------------------------------- KA_MEDIUM
CREATE TABLE ka_medium (
  medium_id      NUMBER(10)     NOT NULL,
  art            VARCHAR2(10)   NOT NULL,
  titel          VARCHAR2(200)  NOT NULL,
  beschreibung   VARCHAR2(4000),
  sammlung_id    NUMBER(10)     NOT NULL,
  ort_id         NUMBER(10),
  aufgenommen_am DATE,
  dateiname      VARCHAR2(400),
  schlagworte    VARCHAR2(1000),
  pruefsumme     VARCHAR2(64),
  status         VARCHAR2(12)   DEFAULT 'NEU' NOT NULL,
  meldung        VARCHAR2(4000),
  angelegt_am    DATE           DEFAULT SYSDATE NOT NULL,
  geaendert_am   DATE,
  CONSTRAINT ka_medium_pk          PRIMARY KEY (medium_id),
  CONSTRAINT ka_medium_art_uk      UNIQUE (medium_id, art),
  CONSTRAINT ka_medium_art_ck      CHECK (art IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT')),
  CONSTRAINT ka_medium_status_ck   CHECK (status IN ('NEU', 'GELADEN', 'ANALYSIERT', 'FEHLER')),
  CONSTRAINT ka_medium_sammlung_fk FOREIGN KEY (sammlung_id) REFERENCES ka_sammlung (sammlung_id),
  CONSTRAINT ka_medium_ort_fk      FOREIGN KEY (ort_id)      REFERENCES ka_ort (ort_id)
);

CREATE INDEX ka_medium_sammlung_ix   ON ka_medium (sammlung_id);
CREATE INDEX ka_medium_ort_ix        ON ka_medium (ort_id);
CREATE INDEX ka_medium_art_ix        ON ka_medium (art);
CREATE INDEX ka_medium_pruefsumme_ix ON ka_medium (pruefsumme);

COMMENT ON TABLE  ka_medium                IS 'Kuestenarchiv: Kopfsatz je Medium; Inhalt in KA_BILD, KA_AUDIO, KA_VIDEO oder KA_DOKUMENT';
COMMENT ON COLUMN ka_medium.art            IS 'BILD, AUDIO, VIDEO oder DOKUMENT - bestimmt die Detailtabelle';
COMMENT ON COLUMN ka_medium.dateiname      IS 'Dateiname relativ zum Directory ORD_DEMO_MEDIEN';
COMMENT ON COLUMN ka_medium.schlagworte    IS 'Kommagetrennte Schlagworte';
COMMENT ON COLUMN ka_medium.pruefsumme     IS 'SHA-256 des Inhalts als Hex (ab Stufe 4)';
COMMENT ON COLUMN ka_medium.status         IS 'NEU, GELADEN, ANALYSIERT oder FEHLER';
COMMENT ON COLUMN ka_medium.meldung        IS 'Letzte Meldung von Laden oder Analyse';

-- ------------------------------------------------------------------- KA_BILD
CREATE TABLE ka_bild (
  medium_id      NUMBER(10)     NOT NULL,
  art            VARCHAR2(10)   DEFAULT 'BILD' NOT NULL,
  bild           ORDSYS.ORDImage,
  vorschau       ORDSYS.ORDImage,
  stillimage     ORDSYS.SI_StillImage,
  CONSTRAINT ka_bild_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_bild_art_ck    CHECK (art = 'BILD'),
  CONSTRAINT ka_bild_medium_fk FOREIGN KEY (medium_id, art)
    REFERENCES ka_medium (medium_id, art) ON DELETE CASCADE
)
LOB (bild.source.localData)            STORE AS SECUREFILE ka_bild_bild_lob     (TABLESPACE ord_demo_data)
LOB (vorschau.source.localData)        STORE AS SECUREFILE ka_bild_vorschau_lob (TABLESPACE ord_demo_data)
LOB (stillimage.content_SI.localData)  STORE AS SECUREFILE ka_bild_still_lob    (TABLESPACE ord_demo_data);

COMMENT ON TABLE  ka_bild            IS 'Kuestenarchiv: Bilder (ORDSYS.ORDImage)';
COMMENT ON COLUMN ka_bild.bild       IS 'Original';
COMMENT ON COLUMN ka_bild.vorschau   IS 'Thumbnail (ab Stufe 5)';
COMMENT ON COLUMN ka_bild.stillimage IS 'SQL/MM Still Image mit Farb- und Texturmerkmalen (ab Stufe 6)';

-- ------------------------------------------------------------------ KA_AUDIO
CREATE TABLE ka_audio (
  medium_id      NUMBER(10)     NOT NULL,
  art            VARCHAR2(10)   DEFAULT 'AUDIO' NOT NULL,
  audio          ORDSYS.ORDAudio,
  CONSTRAINT ka_audio_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_audio_art_ck    CHECK (art = 'AUDIO'),
  CONSTRAINT ka_audio_medium_fk FOREIGN KEY (medium_id, art)
    REFERENCES ka_medium (medium_id, art) ON DELETE CASCADE
)
LOB (audio.source.localData)  STORE AS SECUREFILE ka_audio_audio_lob     (TABLESPACE ord_demo_data)
LOB (audio.comments)          STORE AS SECUREFILE ka_audio_kommentar_lob (TABLESPACE ord_demo_data);

COMMENT ON TABLE  ka_audio       IS 'Kuestenarchiv: Toene (ORDSYS.ORDAudio)';
COMMENT ON COLUMN ka_audio.audio IS 'Original';

-- ------------------------------------------------------------------ KA_VIDEO
CREATE TABLE ka_video (
  medium_id      NUMBER(10)     NOT NULL,
  art            VARCHAR2(10)   DEFAULT 'VIDEO' NOT NULL,
  video          ORDSYS.ORDVideo,
  standbild      ORDSYS.ORDImage,
  CONSTRAINT ka_video_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_video_art_ck    CHECK (art = 'VIDEO'),
  CONSTRAINT ka_video_medium_fk FOREIGN KEY (medium_id, art)
    REFERENCES ka_medium (medium_id, art) ON DELETE CASCADE
)
LOB (video.source.localData)      STORE AS SECUREFILE ka_video_video_lob     (TABLESPACE ord_demo_data)
LOB (video.comments)              STORE AS SECUREFILE ka_video_kommentar_lob (TABLESPACE ord_demo_data)
LOB (standbild.source.localData)  STORE AS SECUREFILE ka_video_standbild_lob (TABLESPACE ord_demo_data);

COMMENT ON TABLE  ka_video           IS 'Kuestenarchiv: Videos (ORDSYS.ORDVideo)';
COMMENT ON COLUMN ka_video.video     IS 'Original';
COMMENT ON COLUMN ka_video.standbild IS 'Repraesentatives Einzelbild (ab Stufe 5)';

-- --------------------------------------------------------------- KA_DOKUMENT
CREATE TABLE ka_dokument (
  medium_id      NUMBER(10)     NOT NULL,
  art            VARCHAR2(10)   DEFAULT 'DOKUMENT' NOT NULL,
  dokument       ORDSYS.ORDDoc,
  CONSTRAINT ka_dokument_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_dokument_art_ck    CHECK (art = 'DOKUMENT'),
  CONSTRAINT ka_dokument_medium_fk FOREIGN KEY (medium_id, art)
    REFERENCES ka_medium (medium_id, art) ON DELETE CASCADE
)
LOB (dokument.source.localData)  STORE AS SECUREFILE ka_dokument_dok_lob       (TABLESPACE ord_demo_data)
LOB (dokument.comments)          STORE AS SECUREFILE ka_dokument_kommentar_lob (TABLESPACE ord_demo_data);

COMMENT ON TABLE  ka_dokument          IS 'Kuestenarchiv: Dokumente (ORDSYS.ORDDoc)';
COMMENT ON COLUMN ka_dokument.dokument IS 'Original';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
