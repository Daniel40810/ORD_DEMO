-- ===========================================================================
-- ORD_DEMO - Stufe 7b / 31c: Metadaten, Positionen, Spuren
--
-- KA_METADATEN   eine Zeile je Medium (Plan Stufe 7, Entscheidung 7; Bauplan
--                7b, Entscheidungen 2 und 3) wie Oracles Beispieltabelle
--                photos: ORDIMAGE, EXIF, IPTC, XMP objektrelational an
--                Oracles Schemata in XML DB, je CHECK (XMLIsValid(...) = 1) -
--                objektrelational prueft XML DB beim Einfuegen nur die
--                Struktur (Inventar 7, Nachlauf B2). XMP_BEARBEITET ist die
--                eigene Fassung des XMP (gleich gebunden), XMP_FASSUNG zaehlt
--                sie. MEDIUM ist das comments-XML von Ton, Film und Dokument,
--                binaer an urn:ordx:medium:1 (prueft voll). Rechnet KA_META.
-- KA_POSITION    eine Zeile je Medium mit Position in der Datei (Punkt, SRID
--                8307), Quelle EXIF, XMP, QUICKTIME oder AU (Entscheidung 4).
--                Rechnet KA_RAUM aus KA_METADATEN.
-- KA_SPUR        je Spur einer GPX-Datei die Linie mit Laenge und Zeitraum
-- KA_SPURPUNKT   die Spurpunkte (mit Meter ab Start) und Wegpunkte einer
--                GPX-Datei (Entscheidung 5). Liest KA_RAUM.
-- KA_ABLEITUNG   neue Art METADATEN: das Original mit bearbeitetem XMP
--                (Spalte FASSUNG: welche Fassung des XMP)
--
-- Spatial-Metadaten (Toleranz 0,05 m) und -Indizes legt KA_RAUM.einrichten
-- an (33d), denn USER_SDO_GEOM_METADATA und der Spatial-Index gehoeren dem
-- Eigentuemer der Tabelle; das Paket laeuft mit den Rechten von ORD_DEMO.
--
-- Tabellen und Bedingungen legt hier eine kurzlebige Prozedur von ORD_DEMO an
-- (Rechte des Eigentuemers - so wurde KA_METADATEN im Inventar als ORD_DEMO
-- erprobt), danach wird sie wieder entfernt.
--
-- Das Skript laesst sich wiederholen (install.sql, stufe8a_aktualisieren.sql):
-- Was schon da ist, bleibt.
-- ===========================================================================

PROMPT
PROMPT === 31c ORD_DEMO: KA_METADATEN, KA_POSITION, KA_SPUR, KA_SPURPUNKT ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PROCEDURE ka_7b_ddl(p_ddl VARCHAR2) AUTHID DEFINER IS
BEGIN
  EXECUTE IMMEDIATE p_ddl;
END ka_7b_ddl;
/

DECLARE
  l_n PLS_INTEGER;

  FUNCTION da(p_tabelle VARCHAR2) RETURN BOOLEAN IS
    l_x PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_x FROM all_tables WHERE owner = 'ORD_DEMO' AND table_name = p_tabelle;
    RETURN l_x > 0;
  END da;

  FUNCTION bedingung_da(p_name VARCHAR2, p_enthaelt VARCHAR2) RETURN BOOLEAN IS
    l_x PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_x
      FROM all_constraints
     WHERE owner = 'ORD_DEMO' AND constraint_name = p_name
       AND (p_enthaelt IS NULL OR UPPER(search_condition_vc) LIKE '%' || p_enthaelt || '%');
    RETURN l_x > 0;
  END bedingung_da;

  PROCEDURE bedingung(p_tabelle VARCHAR2, p_name VARCHAR2, p_enthaelt VARCHAR2, p_ddl VARCHAR2) IS
  BEGIN
    IF NOT bedingung_da(p_name, p_enthaelt) THEN
      IF bedingung_da(p_name, NULL) THEN
        ka_7b_ddl('ALTER TABLE ' || p_tabelle || ' DROP CONSTRAINT ' || p_name);
      END IF;
      ka_7b_ddl('ALTER TABLE ' || p_tabelle || ' ADD CONSTRAINT ' || p_name || ' ' || p_ddl);
      DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || ': ' || p_name);
    END IF;
  END bedingung;
BEGIN
  -- --------------------------------------------------------- KA_METADATEN
  IF NOT da('KA_METADATEN') THEN
    ka_7b_ddl(q'[
CREATE TABLE ka_metadaten (
  medium_id      NUMBER(10)     NOT NULL,
  ordimage       XMLTYPE,
  exif           XMLTYPE,
  iptc           XMLTYPE,
  xmp            XMLTYPE,
  xmp_bearbeitet XMLTYPE,
  medium         XMLTYPE,
  arten          VARCHAR2(200),
  dokumente      NUMBER(2)      DEFAULT 0 NOT NULL,
  befunde        VARCHAR2(4000),
  pruefsumme     VARCHAR2(64),
  ordx_version   VARCHAR2(20)   NOT NULL,
  dauer_ms       NUMBER(12),
  gelesen_am     DATE           DEFAULT SYSDATE NOT NULL,
  xmp_fassung    NUMBER(10)     DEFAULT 0 NOT NULL,
  bearbeitet_von VARCHAR2(128),
  bearbeitet_am  DATE,
  CONSTRAINT ka_metadaten_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_metadaten_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE
)
XMLTYPE COLUMN ordimage STORE AS OBJECT RELATIONAL
  XMLSCHEMA "http://xmlns.oracle.com/ord/meta/ordimage" ELEMENT "ordImageAttributes"
XMLTYPE COLUMN exif STORE AS OBJECT RELATIONAL
  XMLSCHEMA "http://xmlns.oracle.com/ord/meta/exif" ELEMENT "exifMetadata"
XMLTYPE COLUMN iptc STORE AS OBJECT RELATIONAL
  XMLSCHEMA "http://xmlns.oracle.com/ord/meta/iptc" ELEMENT "iptcMetadata"
XMLTYPE COLUMN xmp STORE AS OBJECT RELATIONAL
  XMLSCHEMA "http://xmlns.oracle.com/ord/meta/xmp" ELEMENT "xmpMetadata"
XMLTYPE COLUMN xmp_bearbeitet STORE AS OBJECT RELATIONAL
  XMLSCHEMA "http://xmlns.oracle.com/ord/meta/xmp" ELEMENT "xmpMetadata"
XMLTYPE COLUMN medium STORE AS BINARY XML
  XMLSCHEMA "http://xmlns.ordx.local/medium-1.xsd" ELEMENT "medium"]');
    DBMS_OUTPUT.PUT_LINE('  KA_METADATEN angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_METADATEN schon da');
  END IF;
  bedingung('ka_metadaten', 'KA_METADATEN_ORDIMAGE_CK', 'XMLISVALID',
            'CHECK (ordimage IS NULL OR XMLIsValid(ordimage) = 1)');
  bedingung('ka_metadaten', 'KA_METADATEN_EXIF_CK', 'XMLISVALID',
            'CHECK (exif IS NULL OR XMLIsValid(exif) = 1)');
  bedingung('ka_metadaten', 'KA_METADATEN_IPTC_CK', 'XMLISVALID',
            'CHECK (iptc IS NULL OR XMLIsValid(iptc) = 1)');
  bedingung('ka_metadaten', 'KA_METADATEN_XMP_CK', 'XMLISVALID',
            'CHECK (xmp IS NULL OR XMLIsValid(xmp) = 1)');
  bedingung('ka_metadaten', 'KA_METADATEN_XMPB_CK', 'XMLISVALID',
            'CHECK (xmp_bearbeitet IS NULL OR XMLIsValid(xmp_bearbeitet) = 1)');
  bedingung('ka_metadaten', 'KA_METADATEN_BEARBEITET_CK', 'BEARBEITET_AM',
            'CHECK ((xmp_bearbeitet IS NULL AND bearbeitet_am IS NULL) '
            || 'OR (xmp_bearbeitet IS NOT NULL AND bearbeitet_am IS NOT NULL))');

  -- ---------------------------------------------------------- KA_POSITION
  IF NOT da('KA_POSITION') THEN
    ka_7b_ddl(q'[
CREATE TABLE ka_position (
  medium_id     NUMBER(10)     NOT NULL,
  punkt         MDSYS.SDO_GEOMETRY NOT NULL,
  quelle        VARCHAR2(10)   NOT NULL,
  breite        NUMBER         NOT NULL,
  laenge        NUMBER         NOT NULL,
  hoehe         NUMBER,
  abweichung_m  NUMBER(12,2),
  hinweis       VARCHAR2(1000),
  gerechnet_am  DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_position_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_position_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_position_quelle_ck CHECK (quelle IN ('EXIF', 'XMP', 'QUICKTIME', 'AU')),
  CONSTRAINT ka_position_srid_ck   CHECK (punkt.sdo_srid = 8307),
  CONSTRAINT ka_position_gtype_ck  CHECK (punkt.sdo_gtype = 2001),
  CONSTRAINT ka_position_breite_ck CHECK (breite BETWEEN -90 AND 90),
  CONSTRAINT ka_position_laenge_ck CHECK (laenge BETWEEN -180 AND 180)
)]');
    DBMS_OUTPUT.PUT_LINE('  KA_POSITION angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_POSITION schon da');
  END IF;

  -- ------------------------------------------------------- KA_SPUR, PUNKTE
  SELECT COUNT(*) INTO l_n FROM all_sequences WHERE sequence_owner = 'ORD_DEMO' AND sequence_name = 'KA_SPUR_SEQ';
  IF l_n = 0 THEN
    ka_7b_ddl('CREATE SEQUENCE ka_spur_seq START WITH 1 INCREMENT BY 1 NOCACHE');
  END IF;
  IF NOT da('KA_SPUR') THEN
    ka_7b_ddl(q'[
CREATE TABLE ka_spur (
  spur_id       NUMBER(10)     NOT NULL,
  medium_id     NUMBER(10)     NOT NULL,
  nr            NUMBER(5)      NOT NULL,
  name          VARCHAR2(200),
  typ           VARCHAR2(100),
  linie         MDSYS.SDO_GEOMETRY,
  punkte        NUMBER(10)     NOT NULL,
  laenge_m      NUMBER(12,1),
  beginn        TIMESTAMP WITH TIME ZONE,
  ende          TIMESTAMP WITH TIME ZONE,
  hinweis       VARCHAR2(4000),
  gelesen_am    DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_spur_pk        PRIMARY KEY (spur_id),
  CONSTRAINT ka_spur_nr_uk     UNIQUE (medium_id, nr),
  CONSTRAINT ka_spur_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_spur_srid_ck   CHECK (linie.sdo_srid = 8307),
  CONSTRAINT ka_spur_gtype_ck  CHECK (linie.sdo_gtype = 2002)
)]');
    DBMS_OUTPUT.PUT_LINE('  KA_SPUR angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_SPUR schon da');
  END IF;
  IF NOT da('KA_SPURPUNKT') THEN
    ka_7b_ddl(q'[
CREATE TABLE ka_spurpunkt (
  medium_id     NUMBER(10)     NOT NULL,
  art           VARCHAR2(8)    NOT NULL,
  nr            NUMBER(10)     NOT NULL,
  spur_id       NUMBER(10),
  punkt         MDSYS.SDO_GEOMETRY NOT NULL,
  hoehe         NUMBER,
  zeit          TIMESTAMP WITH TIME ZONE,
  name          VARCHAR2(200),
  strecke_m     NUMBER(12,1),
  CONSTRAINT ka_spurpunkt_pk        PRIMARY KEY (medium_id, art, nr),
  CONSTRAINT ka_spurpunkt_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_spurpunkt_spur_fk   FOREIGN KEY (spur_id)
    REFERENCES ka_spur (spur_id) ON DELETE CASCADE,
  CONSTRAINT ka_spurpunkt_art_ck    CHECK ((art = 'SPUR' AND spur_id IS NOT NULL)
                                        OR (art = 'WEGPUNKT' AND spur_id IS NULL)),
  CONSTRAINT ka_spurpunkt_srid_ck   CHECK (punkt.sdo_srid = 8307),
  CONSTRAINT ka_spurpunkt_gtype_ck  CHECK (punkt.sdo_gtype = 2001)
)]');
    ka_7b_ddl('CREATE INDEX ka_spurpunkt_spur_ix ON ka_spurpunkt (spur_id)');
    DBMS_OUTPUT.PUT_LINE('  KA_SPURPUNKT angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_SPURPUNKT schon da');
  END IF;

  -- ------------------------------------------- KA_ABLEITUNG: Art METADATEN
  SELECT COUNT(*) INTO l_n
    FROM all_tab_columns
   WHERE owner = 'ORD_DEMO' AND table_name = 'KA_ABLEITUNG' AND column_name = 'FASSUNG';
  IF l_n = 0 THEN
    ka_7b_ddl('ALTER TABLE ka_ableitung ADD (fassung NUMBER(10))');
    DBMS_OUTPUT.PUT_LINE('  KA_ABLEITUNG.FASSUNG angelegt');
  END IF;
  bedingung('ka_ableitung', 'KA_ABLEITUNG_ART_CK', 'METADATEN',
            q'[CHECK (art IN ('VORSCHAU', 'STANDBILD', 'VARIANTE', 'WASSERZEICHEN', 'METADATEN'))]');
  bedingung('ka_ableitung', 'KA_ABLEITUNG_HERKUNFT_CK', 'METADATEN', q'[CHECK (
       (art IN ('VORSCHAU', 'STANDBILD') AND herkunft = 'LADER' AND rezept IS NULL)
    OR (art IN ('VARIANTE', 'WASSERZEICHEN', 'METADATEN') AND herkunft = 'EIGEN' AND rezept IS NULL)
    OR (art IN ('VARIANTE', 'WASSERZEICHEN') AND herkunft = 'DEMO' AND rezept IS NOT NULL))]');
  bedingung('ka_ableitung', 'KA_ABLEITUNG_ABLAGE_CK', 'METADATEN', q'[CHECK (
       (art = 'STANDBILD' AND ablage = 'KA_VIDEO.STANDBILD')
    OR (art = 'VORSCHAU' AND ablage IN ('KA_BILD.VORSCHAU', 'KA_ABLEITUNG'))
    OR (art IN ('VARIANTE', 'WASSERZEICHEN', 'METADATEN') AND ablage = 'KA_ABLEITUNG'))]');
  bedingung('ka_ableitung', 'KA_ABLEITUNG_BEFEHL_CK', 'METADATEN', q'[CHECK (
       (art IN ('VORSCHAU', 'VARIANTE') AND befehl IS NOT NULL AND wz_text IS NULL AND wz_pruefsumme IS NULL)
    OR (art IN ('STANDBILD', 'METADATEN') AND befehl IS NULL AND wz_text IS NULL AND wz_pruefsumme IS NULL)
    OR (art = 'WASSERZEICHEN' AND befehl IS NULL AND wz_text IS NOT NULL AND wz_pruefsumme IS NULL)
    OR (art = 'WASSERZEICHEN' AND befehl IS NULL AND wz_text IS NULL AND wz_pruefsumme IS NOT NULL))]');
  bedingung('ka_ableitung', 'KA_ABLEITUNG_FASSUNG_CK', 'FASSUNG',
            q'[CHECK ((art = 'METADATEN' AND fassung IS NOT NULL AND eltern_id IS NULL)
                      OR (art <> 'METADATEN' AND fassung IS NULL))]');
  SELECT COUNT(*) INTO l_n FROM all_indexes WHERE owner = 'ORD_DEMO' AND index_name = 'KA_ABLEITUNG_METADATEN_UK';
  IF l_n = 0 THEN
    -- je Medium hoechstens eine Ableitung mit bearbeitetem XMP
    ka_7b_ddl(q'[CREATE UNIQUE INDEX ka_ableitung_metadaten_uk
      ON ka_ableitung (CASE WHEN art = 'METADATEN' THEN medium_id END)]');
  END IF;

  -- KA_LADEN kennt ab 7b den Schritt METADATEN
  bedingung('ka_ladeprotokoll', 'KA_LADEPROTOKOLL_SCHRITT_CK', 'METADATEN',
            q'[CHECK (schritt IN ('STAMMDATEN', 'KOPF', 'LADEN', 'PRUEFSUMME', 'ANALYSE', 'VOLL', 'STANDBILD',
                                  'VORSCHAU', 'MERKMALE', 'METADATEN', 'ROH', 'SPEICHERN', 'ABLEITEN'))]');
END;
/

DROP PROCEDURE ka_7b_ddl;

COMMENT ON TABLE  ka_metadaten                IS 'Kuestenarchiv: Metadaten je Medium nach Oracles Schemata (wie Oracles Tabelle photos), ab 7b';
COMMENT ON COLUMN ka_metadaten.ordimage       IS 'ordImageAttributes (Bilder), objektrelational an ord/meta/ordimage, CHECK XMLIsValid';
COMMENT ON COLUMN ka_metadaten.exif           IS 'exifMetadata aus der Datei, objektrelational an ord/meta/exif, CHECK XMLIsValid';
COMMENT ON COLUMN ka_metadaten.iptc           IS 'iptcMetadata aus der Datei, objektrelational an ord/meta/iptc, CHECK XMLIsValid';
COMMENT ON COLUMN ka_metadaten.xmp            IS 'xmpMetadata aus der Datei (Original), objektrelational an ord/meta/xmp, CHECK XMLIsValid';
COMMENT ON COLUMN ka_metadaten.xmp_bearbeitet IS 'eigene Fassung des XMP (KA_META.xmp_setzen); NULL = keine. In die Datei als Ableitung METADATEN';
COMMENT ON COLUMN ka_metadaten.medium         IS 'comments-XML von Ton, Film und Dokument, binaer an urn:ordx:medium:1 (prueft voll)';
COMMENT ON COLUMN ka_metadaten.arten          IS 'Bloecke in der Datei wie ORDX sie nennt (EXIF, IPTC, XMP)';
COMMENT ON COLUMN ka_metadaten.dokumente      IS 'Zahl der gespeicherten Dokumente (ORDIMAGE, EXIF, IPTC, XMP oder MEDIUM)';
COMMENT ON COLUMN ka_metadaten.befunde        IS 'Befunde beim Lesen (ORDX-0210 kaputter Block, ORDX-0810 ausgelassener Wert) und was nicht gespeichert wurde';
COMMENT ON COLUMN ka_metadaten.pruefsumme     IS 'SHA-256 des Originals beim Lesen - weicht sie ab, sind die Metadaten veraltet';
COMMENT ON COLUMN ka_metadaten.xmp_fassung    IS 'Zaehlt die Fassungen von XMP_BEARBEITET; die Ableitung METADATEN merkt sich, aus welcher sie gerechnet ist';
COMMENT ON TABLE  ka_position                 IS 'Kuestenarchiv: Position je Medium aus seiner Datei (SRID 8307), ab 7b';
COMMENT ON COLUMN ka_position.quelle          IS 'EXIF (GPS-Verzeichnis), XMP (exif:GPSLatitude), QUICKTIME ((c)xyz), AU (Anmerkung); Vorrang in dieser Folge';
COMMENT ON COLUMN ka_position.abweichung_m    IS 'Abstand zwischen EXIF und XMP in Metern, wenn beide eine Position haben';
COMMENT ON TABLE  ka_spur                     IS 'Kuestenarchiv: Spuren aus GPX-Dateien als Linie (SRID 8307), ab 7b';
COMMENT ON COLUMN ka_spur.laenge_m            IS 'Laenge der Linie in Metern (SDO_GEOM.SDO_LENGTH, geodaetisch)';
COMMENT ON TABLE  ka_spurpunkt                IS 'Kuestenarchiv: Spurpunkte (mit Meter ab Start) und Wegpunkte aus GPX-Dateien, ab 7b';
COMMENT ON COLUMN ka_spurpunkt.strecke_m      IS 'Meter vom ersten Punkt der Spur bis hier, entlang der Spur';
COMMENT ON COLUMN ka_ableitung.fassung        IS 'Art METADATEN: Fassung des bearbeiteten XMP (KA_METADATEN.XMP_FASSUNG), ab 7b';
COMMENT ON COLUMN ka_ladeprotokoll.schritt    IS 'STAMMDATEN, KOPF, LADEN, PRUEFSUMME, ANALYSE, VOLL, STANDBILD, VORSCHAU (ab 5c), MERKMALE (ab 6b), METADATEN (ab 7b), ROH, SPEICHERN, ABLEITEN (ab 5c)';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
