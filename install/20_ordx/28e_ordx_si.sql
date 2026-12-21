-- ===========================================================================
-- ORD_DEMO - Stufe 5 / 28e: Paket ORDX_SI (Stand 5b)
--
-- Ersatz fuer die SQL/MM-Still-Image-Funktionen von ORDSYS (SI_...), die auf
-- 21c nur noch werfen (Stufe 0c). Ab 5b die Thumbnails fuer BLOB, BFILE und
-- ORDImage (Plan Stufe 5, Entscheidungen 8, 9 und 11); Stufe 6 bringt hier
-- SI_StillImage, die Merkmale und die Aehnlichkeitssuche.
--
--   si_get_thmbnl        wie SI_GetThmbnl / SI_Thumbnail(): so nah an 80 x 80
--                        wie moeglich, das Seitenverhaeltnis bleibt
--                        (maxScale=80 80, vergroessert auch kleine Bilder)
--   si_get_sized_thmbnl  wie SI_GetSizedThmbnl(image, height, width) /
--                        SI_Thumbnail(height, width): genau height x width, das
--                        Seitenverhaeltnis bleibt nicht (fixedScale=width height);
--                        Achtung, die Hoehe steht wie bei Oracle vorn
--
-- Ergebnis im Format der Quelle; BLOB-Ergebnisse sind temporaere LOBs (der
-- Aufrufer gibt sie frei), ORDImage-Ergebnisse sind lokale Bilder mit
-- temporaerem localData. Fehler werfen ORA-20701 ... ORA-20709 wie ORDX_IMAGE.
-- Die Formate, aus denen ORDX Thumbnails macht, sind die 12 Bildformate der
-- Engine; SI_THUMBNAIL_FORMATS nennt zusaetzlich CALS, PICT und RPIX.
--
-- AUTHID CURRENT_USER: Dateien werden mit den Rechten des Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 28e ORDX: Paket ORDX_SI ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_si AUTHID CURRENT_USER AS

  FUNCTION si_get_thmbnl(p_image BLOB) RETURN BLOB;
  FUNCTION si_get_thmbnl(p_image BFILE) RETURN BLOB;
  FUNCTION si_get_thmbnl(p_image ORDSYS.ORDImage) RETURN ORDSYS.ORDImage;

  FUNCTION si_get_sized_thmbnl(p_image BLOB, p_height INTEGER, p_width INTEGER) RETURN BLOB;
  FUNCTION si_get_sized_thmbnl(p_image BFILE, p_height INTEGER, p_width INTEGER) RETURN BLOB;
  FUNCTION si_get_sized_thmbnl(p_image ORDSYS.ORDImage, p_height INTEGER, p_width INTEGER) RETURN ORDSYS.ORDImage;

END ordx_si;
/

CREATE OR REPLACE PACKAGE BODY ordx_si AS

  c_thumbnail CONSTANT VARCHAR2(20) := 'maxScale=80 80';

  -- fixedScale fuer SI_GetSizedThmbnl: Hoehe und Breite ganz und groesser 0
  FUNCTION fest(p_height INTEGER, p_width INTEGER) RETURN VARCHAR2 IS
  BEGIN
    IF p_height IS NULL OR p_width IS NULL OR p_height < 1 OR p_width < 1 THEN
      ordx_fehler.aufruf('SI_GetSizedThmbnl: height = ' || NVL(TO_CHAR(p_height), 'NULL') || ', width = '
                         || NVL(TO_CHAR(p_width), 'NULL') || ' (ganze Zahlen ab 1 erwartet)');
    END IF;
    RETURN 'fixedScale=' || TO_CHAR(p_width) || ' ' || TO_CHAR(p_height);
  END fest;

  FUNCTION aus_blob(p_image BLOB, p_befehl VARCHAR2, p_methode VARCHAR2) RETURN BLOB IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BLOB ist NULL');
    END IF;
    l_json := ordx_format.bearbeiten(p_image, NULL, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    RETURN l_neu;
  END aus_blob;

  FUNCTION aus_bfile(p_image BFILE, p_befehl VARCHAR2, p_methode VARCHAR2) RETURN BLOB IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': BFILE ist NULL');
    END IF;
    l_json := ordx_format.bearbeiten(p_image, NULL, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    RETURN l_neu;
  END aus_bfile;

  -- neues lokales ORDImage mit dem Ergebnis und seinen Attributen
  FUNCTION aus_bild(p_image ORDSYS.ORDImage, p_befehl VARCHAR2, p_methode VARCHAR2) RETURN ORDSYS.ORDImage IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
    l_obj  JSON_OBJECT_T;
  BEGIN
    IF p_image IS NULL OR p_image.source IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Bild oder Quelle ist NULL');
    END IF;
    l_json := ordx_format.bearbeiten(p_image.source, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    l_obj := JSON_OBJECT_T.parse(l_json);
    -- source (localData, srcType, srcLocation, srcName, updateTime, local), height, width,
    -- contentLength, fileFormat, contentFormat, compressionFormat, mimeType
    RETURN ORDSYS.ORDImage(ORDSYS.ORDSource(l_neu, NULL, NULL, NULL, SYSDATE, 1),
                           l_obj.get_number('hoehe'), l_obj.get_number('breite'), l_obj.get_number('bytes'),
                           l_obj.get_string('format'), l_obj.get_string('inhaltsformat'),
                           l_obj.get_string('kompression'), l_obj.get_string('mime'));
  END aus_bild;

  FUNCTION si_get_thmbnl(p_image BLOB) RETURN BLOB IS
  BEGIN
    RETURN aus_blob(p_image, c_thumbnail, 'SI_GetThmbnl');
  END si_get_thmbnl;

  FUNCTION si_get_thmbnl(p_image BFILE) RETURN BLOB IS
  BEGIN
    RETURN aus_bfile(p_image, c_thumbnail, 'SI_GetThmbnl');
  END si_get_thmbnl;

  FUNCTION si_get_thmbnl(p_image ORDSYS.ORDImage) RETURN ORDSYS.ORDImage IS
  BEGIN
    RETURN aus_bild(p_image, c_thumbnail, 'SI_GetThmbnl');
  END si_get_thmbnl;

  FUNCTION si_get_sized_thmbnl(p_image BLOB, p_height INTEGER, p_width INTEGER) RETURN BLOB IS
  BEGIN
    RETURN aus_blob(p_image, fest(p_height, p_width), 'SI_GetSizedThmbnl');
  END si_get_sized_thmbnl;

  FUNCTION si_get_sized_thmbnl(p_image BFILE, p_height INTEGER, p_width INTEGER) RETURN BLOB IS
  BEGIN
    RETURN aus_bfile(p_image, fest(p_height, p_width), 'SI_GetSizedThmbnl');
  END si_get_sized_thmbnl;

  FUNCTION si_get_sized_thmbnl(p_image ORDSYS.ORDImage, p_height INTEGER, p_width INTEGER) RETURN ORDSYS.ORDImage IS
  BEGIN
    RETURN aus_bild(p_image, fest(p_height, p_width), 'SI_GetSizedThmbnl');
  END si_get_sized_thmbnl;

END ordx_si;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
