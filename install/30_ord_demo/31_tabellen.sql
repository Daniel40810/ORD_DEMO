-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 31: Tabellen des Kuestenarchivs (Stand 5c)
--
-- KA_SAMMLUNG       Themen: Leuchttuerme, Robben, Hafen ...
-- KA_ORT            Fundorte mit Punktgeometrie (SRID 8307), Kuerzel (ab 4b)
-- KA_MEDIUM         Kopfsatz je Medium (Kennung, Titel, Art, Sammlung, Ort,
--                   Status, Pruefsumme, Dublette; ab 4d Herkunft)
-- KA_BILD           ORDImage + Vorschau (ORDImage) + SI_StillImage
-- KA_AUDIO          ORDAudio
-- KA_VIDEO          ORDVideo + Standbild (ORDImage)
-- KA_DOKUMENT       ORDDoc
-- KA_ROH            relationale Spur (ab 4b): Inhalt als nackter BLOB,
--                   Eigenschaften aus get_properties als binaeres XMLType
-- KA_LADELAUF       ein Satz je Lauf von KA_LADEN (ab 4b; ab 4d mit Quelle,
--                   geplanter Zahl, Abbruchwunsch und Sitzung)
-- KA_LADEPROTOKOLL  ein Satz je Medium und Schritt (ab 4b)
-- KA_ABLEITUNG      Ableitungsbaum (ab 5c): eigenes Skript 31a, das sich
--                   wiederholen laesst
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
  kuerzel        VARCHAR2(30),
  name           VARCHAR2(200)  NOT NULL,
  region         VARCHAR2(100),
  gemeinde       VARCHAR2(100),
  beschreibung   VARCHAR2(4000),
  geometrie      MDSYS.SDO_GEOMETRY,
  angelegt_am    DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_ort_pk         PRIMARY KEY (ort_id),
  CONSTRAINT ka_ort_name_uk    UNIQUE (name),
  CONSTRAINT ka_ort_kuerzel_uk UNIQUE (kuerzel),
  CONSTRAINT ka_ort_kuerzel_ck CHECK (kuerzel = UPPER(kuerzel)),
  CONSTRAINT ka_ort_srid_ck  CHECK (geometrie.sdo_srid = 8307),
  CONSTRAINT ka_ort_gtype_ck CHECK (geometrie.sdo_gtype = 2001)
);

COMMENT ON TABLE  ka_ort           IS 'Kuestenarchiv: Fundorte';
COMMENT ON COLUMN ka_ort.kuerzel   IS 'Fachlicher Schluessel aus dem Manifest, z. B. WESTERHEVER (ab 4b; frei fuer Orte von Hand)';
COMMENT ON COLUMN ka_ort.region    IS 'z. B. Nordsee, Ostsee, Helgoland';
COMMENT ON COLUMN ka_ort.gemeinde  IS 'Gemeinde laut Manifest (ab 4b)';
COMMENT ON COLUMN ka_ort.geometrie IS 'Punkt (SDO_GTYPE 2001) in WGS84 (SRID 8307)';

-- ----------------------------------------------------------------- KA_MEDIUM
CREATE TABLE ka_medium (
  medium_id      NUMBER(10)     NOT NULL,
  kennung        VARCHAR2(20)   NOT NULL,
  art            VARCHAR2(10)   NOT NULL,
  titel          VARCHAR2(200)  NOT NULL,
  beschreibung   VARCHAR2(4000),
  sammlung_id    NUMBER(10)     NOT NULL,
  ort_id         NUMBER(10),
  aufgenommen_am DATE,
  dateiname      VARCHAR2(400),
  schlagworte    VARCHAR2(1000),
  pruefsumme     VARCHAR2(64),
  dublette_von   NUMBER(10),
  status         VARCHAR2(12)   DEFAULT 'NEU' NOT NULL,
  meldung        VARCHAR2(4000),
  angelegt_am    DATE           DEFAULT SYSDATE NOT NULL,
  geaendert_am   DATE,
  herkunft       VARCHAR2(12)   DEFAULT 'MANIFEST' NOT NULL,
  CONSTRAINT ka_medium_pk          PRIMARY KEY (medium_id),
  CONSTRAINT ka_medium_kennung_uk  UNIQUE (kennung),
  CONSTRAINT ka_medium_kennung_ck  CHECK (kennung = UPPER(kennung)),
  CONSTRAINT ka_medium_art_uk      UNIQUE (medium_id, art),
  CONSTRAINT ka_medium_art_ck      CHECK (art IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT')),
  CONSTRAINT ka_medium_status_ck   CHECK (status IN ('NEU', 'GELADEN', 'ANALYSIERT', 'FEHLER')),
  CONSTRAINT ka_medium_sammlung_fk FOREIGN KEY (sammlung_id) REFERENCES ka_sammlung (sammlung_id),
  CONSTRAINT ka_medium_ort_fk      FOREIGN KEY (ort_id)      REFERENCES ka_ort (ort_id),
  CONSTRAINT ka_medium_dublette_fk FOREIGN KEY (dublette_von) REFERENCES ka_medium (medium_id)
    ON DELETE SET NULL,
  CONSTRAINT ka_medium_dublette_ck CHECK (dublette_von <> medium_id),
  CONSTRAINT ka_medium_herkunft_ck CHECK (herkunft IN ('MANIFEST', 'HINZUGEFUEGT'))
);

CREATE INDEX ka_medium_sammlung_ix   ON ka_medium (sammlung_id);
CREATE INDEX ka_medium_ort_ix        ON ka_medium (ort_id);
CREATE INDEX ka_medium_art_ix        ON ka_medium (art);
CREATE INDEX ka_medium_pruefsumme_ix ON ka_medium (pruefsumme);
CREATE INDEX ka_medium_dublette_ix   ON ka_medium (dublette_von);

COMMENT ON TABLE  ka_medium                IS 'Kuestenarchiv: Kopfsatz je Medium; Inhalt in KA_BILD, KA_AUDIO, KA_VIDEO oder KA_DOKUMENT';
COMMENT ON COLUMN ka_medium.kennung        IS 'Fachliche Kennung, eindeutig: aus dem Manifest (B01, A01, V01, D01, F01 ...), sonst M<medium_id> (Trigger)';
COMMENT ON COLUMN ka_medium.art            IS 'BILD, AUDIO, VIDEO oder DOKUMENT - bestimmt die Detailtabelle';
COMMENT ON COLUMN ka_medium.dateiname      IS 'Dateiname relativ zum Directory ORD_DEMO_MEDIEN; bei HINZUGEFUEGT der Name der hochgeladenen Datei';
COMMENT ON COLUMN ka_medium.schlagworte    IS 'Kommagetrennte Schlagworte';
COMMENT ON COLUMN ka_medium.pruefsumme     IS 'SHA-256 des Inhalts als Hex (ab Stufe 4)';
COMMENT ON COLUMN ka_medium.dublette_von   IS 'Original mit gleicher Pruefsumme (zuerst geladen); NULL, wenn das Medium selbst ein Original ist';
COMMENT ON COLUMN ka_medium.status         IS 'NEU, GELADEN, ANALYSIERT oder FEHLER';
COMMENT ON COLUMN ka_medium.meldung        IS 'Fehler (ORA-207xx) oder Warnungen des letzten Ladens, durch Semikolon getrennt';
COMMENT ON COLUMN ka_medium.herkunft       IS 'MANIFEST (KA_LADEN.laden) oder HINZUGEFUEGT (KA_LADEN.hinzufuegen, Kennung M<medium_id>), ab 4d';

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
COMMENT ON COLUMN ka_bild.vorschau   IS 'Vorschaubild, hoechstens 160 Pixel Kante (ab 5c, Herkunft in KA_ABLEITUNG)';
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
COMMENT ON COLUMN ka_video.standbild IS 'Repraesentatives Einzelbild: Bild 1 des Films (ab 4b, ordx_video.einzelbild)';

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

-- -------------------------------------------------------------------- KA_ROH
-- Relationale Spur: dieselben Medien wie nackte BLOBs, die Eigenschaften aus
-- der relationalen Schnittstelle (ordx_*.get_properties, ohne Dateiname) -
-- Bild als XML nach Oracles Schema ordimage, sonst ORDX-XML urn:ordx:medium:1.
-- Binaeres XMLType; DEDUPLICATE/COMPRESS sind nicht lizenziert, der Inhalt
-- liegt also ein zweites Mal in der Datenbank.
CREATE TABLE ka_roh (
  medium_id      NUMBER(10)     NOT NULL,
  art            VARCHAR2(10)   NOT NULL,
  inhalt         BLOB,
  eigenschaften  XMLTYPE,
  mime_type      VARCHAR2(200),
  format         VARCHAR2(40),
  breite         NUMBER(10),
  hoehe          NUMBER(10),
  dauer          NUMBER(10),
  bytes          NUMBER(12),
  fehler         VARCHAR2(4000),
  angelegt_am    DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_roh_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_roh_art_ck    CHECK (art IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT')),
  CONSTRAINT ka_roh_medium_fk FOREIGN KEY (medium_id, art)
    REFERENCES ka_medium (medium_id, art) ON DELETE CASCADE
)
XMLTYPE COLUMN eigenschaften STORE AS SECUREFILE BINARY XML ka_roh_xml_lob (TABLESPACE ord_demo_data)
LOB (inhalt) STORE AS SECUREFILE ka_roh_inhalt_lob (TABLESPACE ord_demo_data);

COMMENT ON TABLE  ka_roh               IS 'Kuestenarchiv: relationale Spur - Inhalt als BLOB, Eigenschaften aus get_properties (ab 4b)';
COMMENT ON COLUMN ka_roh.eigenschaften IS 'XML aus get_properties(BLOB, CLOB): Bild nach Schema ordimage, sonst urn:ordx:medium:1';
COMMENT ON COLUMN ka_roh.dauer         IS 'audio_duration bzw. video_duration aus get_properties';
COMMENT ON COLUMN ka_roh.bytes         IS 'Laenge des BLOB';
COMMENT ON COLUMN ka_roh.fehler        IS 'Ausnahme von get_properties (ORA-207xx), sonst NULL';


-- --------------------------------------------------------------- KA_LADELAUF
CREATE TABLE ka_ladelauf (
  lauf_id          NUMBER(10)     NOT NULL,
  gestartet_am     TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
  beendet_am       TIMESTAMP,
  dauer_ms         NUMBER(12),
  benutzer         VARCHAR2(128)  DEFAULT USER NOT NULL,
  filter           VARCHAR2(100),
  tiefe            VARCHAR2(10)   NOT NULL,
  manifest_version VARCHAR2(20),
  ordx_version     VARCHAR2(20),
  status           VARCHAR2(12)   DEFAULT 'LAEUFT' NOT NULL,
  anzahl           NUMBER(6)      DEFAULT 0 NOT NULL,
  analysiert       NUMBER(6)      DEFAULT 0 NOT NULL,
  mit_warnung      NUMBER(6)      DEFAULT 0 NOT NULL,
  fehler           NUMBER(6)      DEFAULT 0 NOT NULL,
  dubletten        NUMBER(6)      DEFAULT 0 NOT NULL,
  meldung          VARCHAR2(4000),
  quelle           VARCHAR2(12)   DEFAULT 'MANIFEST' NOT NULL,
  geplant          NUMBER(6),
  abbruch_am       TIMESTAMP,
  sitzung          VARCHAR2(30),
  CONSTRAINT ka_ladelauf_pk        PRIMARY KEY (lauf_id),
  CONSTRAINT ka_ladelauf_tiefe_ck  CHECK (tiefe IN ('STRUKTUR', 'VOLL')),
  CONSTRAINT ka_ladelauf_status_ck CHECK (status IN ('LAEUFT', 'FERTIG', 'ABGEBROCHEN')),
  CONSTRAINT ka_ladelauf_quelle_ck CHECK (quelle IN ('MANIFEST', 'HINZUGEFUEGT'))
);

COMMENT ON TABLE  ka_ladelauf             IS 'Kuestenarchiv: Laeufe von KA_LADEN (ab 4b)';
COMMENT ON COLUMN ka_ladelauf.filter      IS 'LIKE-Muster auf die Kennung; NULL = alle Medien des Manifests';
COMMENT ON COLUMN ka_ladelauf.tiefe       IS 'Pruefumfang: STRUKTUR (Standard) oder VOLL (zusaetzlich dekodieren)';
COMMENT ON COLUMN ka_ladelauf.analysiert  IS 'Medien mit Status ANALYSIERT (mit_warnung davon mit Meldung)';
COMMENT ON COLUMN ka_ladelauf.fehler      IS 'Medien mit Status FEHLER';
COMMENT ON COLUMN ka_ladelauf.dubletten   IS 'Medien, die als Dublette geladen wurden';
COMMENT ON COLUMN ka_ladelauf.quelle      IS 'MANIFEST (laden) oder HINZUGEFUEGT (hinzufuegen; filter = Dateiname), ab 4d';
COMMENT ON COLUMN ka_ladelauf.geplant     IS 'Zahl der Medien, die der Lauf laden will (nach dem Lesen des Manifests), ab 4d';
COMMENT ON COLUMN ka_ladelauf.abbruch_am  IS 'Abbruchwunsch (ka_laden.abbrechen); der Lauf prueft ihn vor jedem Medium, ab 4d';
COMMENT ON COLUMN ka_ladelauf.sitzung     IS 'DBMS_SESSION.UNIQUE_SESSION_ID der ladenden Sitzung - ein LAEUFT ohne lebende Sitzung ist abgebrochen, ab 4d';


-- ---------------------------------------------------------- KA_LADEPROTOKOLL
CREATE TABLE ka_ladeprotokoll (
  protokoll_id   NUMBER(12)     NOT NULL,
  lauf_id        NUMBER(10)     NOT NULL,
  kennung        VARCHAR2(20),
  medium_id      NUMBER(10),
  schritt        VARCHAR2(12)   NOT NULL,
  status         VARCHAR2(8)    NOT NULL,
  code           VARCHAR2(20),
  meldung        VARCHAR2(4000),
  dauer_ms       NUMBER(12),
  zeitpunkt      TIMESTAMP      DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT ka_ladeprotokoll_pk         PRIMARY KEY (protokoll_id),
  CONSTRAINT ka_ladeprotokoll_lauf_fk    FOREIGN KEY (lauf_id) REFERENCES ka_ladelauf (lauf_id)
    ON DELETE CASCADE,
  CONSTRAINT ka_ladeprotokoll_schritt_ck CHECK (schritt IN ('STAMMDATEN', 'KOPF', 'LADEN', 'PRUEFSUMME',
                                                            'ANALYSE', 'VOLL', 'STANDBILD', 'VORSCHAU', 'ROH',
                                                            'SPEICHERN', 'ABLEITEN')),
  CONSTRAINT ka_ladeprotokoll_status_ck  CHECK (status IN ('OK', 'WARNUNG', 'FEHLER'))
);

CREATE INDEX ka_ladeprotokoll_lauf_ix    ON ka_ladeprotokoll (lauf_id);
CREATE INDEX ka_ladeprotokoll_kennung_ix ON ka_ladeprotokoll (kennung, lauf_id);

COMMENT ON TABLE  ka_ladeprotokoll         IS 'Kuestenarchiv: Schritte von KA_LADEN je Medium (ab 4b)';
COMMENT ON COLUMN ka_ladeprotokoll.schritt IS 'STAMMDATEN, KOPF, LADEN, PRUEFSUMME, ANALYSE, VOLL, STANDBILD, VORSCHAU (ab 5c), ROH, SPEICHERN, ABLEITEN (ab 5c)';
COMMENT ON COLUMN ka_ladeprotokoll.code    IS 'ORA-207xx, ORA-22288, ORDX-nnnn, DUBLETTE oder MANIFEST';
COMMENT ON COLUMN ka_ladeprotokoll.medium_id IS 'ohne Fremdschluessel: das Protokoll bleibt, auch wenn das Medium geloescht wird';


ALTER SESSION SET CURRENT_SCHEMA = SYS;
