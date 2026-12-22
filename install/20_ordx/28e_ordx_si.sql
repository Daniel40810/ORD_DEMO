-- ===========================================================================
-- ORD_DEMO - Stufe 6 / 28e: Paket ORDX_SI (Stand 6a)
--
-- Ersatz fuer SQL/MM Still Image von ORDSYS (SI_...), das auf 21c nur noch
-- wirft oder NULL liefert (Stufe 0c, Inventar 6). Die Typen von ORDSYS bleiben
-- als Behaelter in Gebrauch; ORDX_SI fuellt sie und rechnet.
--
-- Umfang (Plan Stufe 6, Entscheidung 2): alle 32 Funktionen und 7 Prozeduren
-- unter ihren Namen mit Unterstrichen (SI_ScoreByAvgClr = si_score_by_avg_clr,
-- Reihenfolge der Angaben wie bei Oracle) und je Methode der Typen ein
-- Gegenstueck mit dem Objekt als erster Angabe (bild.SI_InitFeatures() =
-- si_init_features(bild)); Konstruktoren sind Funktionen mit dem Namen des
-- Typs (SI_StillImage(inhalt) = si_still_image(inhalt)). Dazu eigene:
--   merkmalsbild    SI_StillImage mit Kenndaten und Merkmalen, ohne den Inhalt
--   merkmalstext    die Merkmale als Text (wie ORDX_FORMAT.merkmale)
--   vergleichen     alle vier Scores zweier Bilder auf einmal
--   si_retain_features_nr  1 oder 0, fuer SQL
--
-- Regeln (nach dem Handbuch; Einzelheiten in doc/pruefung/stufe6a.md):
--   Score     0 = gleich, 100 = voellig verschieden; NULL, wenn Bild, Merkmal
--             oder Inhalt fehlt oder ORDX das Format nicht liest. Die Zahlen
--             sind eigene, mit denen von Oracle nicht vergleichbar.
--   Liste     gewogenes Mittel der Merkmale mit Gewicht ueber 0, die fuer das
--             Bild einen Wert haben; NULL, wenn keines uebrig bleibt
--   Merkmale  retainFeatures_SI = 1: die gespeicherten gelten (auch ohne
--             Inhalt), sonst werden sie aus dem Inhalt gerechnet
--   NULL      Abfragen, Scores und die Prozeduren fuer Histogramm und
--             Merkmalsliste liefern NULL bzw. tun nichts, wenn das Objekt
--             NULL ist (wie die Funktionen von ORDSYS); wer ein Objekt anlegt
--             oder aendert, bekommt bei fehlenden Angaben ORA-20707
--   Fehler    ORA-20701 ... ORA-20709 wie ORDX_IMAGE (Oracle: SI_... Ausnahmen)
--
-- Thumbnails (ab 5b fuer BLOB, BFILE und ORDImage, ab 6a fuer SI_StillImage):
--   si_get_thmbnl        wie SI_GetThmbnl / SI_Thumbnail(): so nah an 80 x 80
--                        wie moeglich, das Seitenverhaeltnis bleibt
--                        (maxScale=80 80, vergroessert auch kleine Bilder)
--   si_get_sized_thmbnl  wie SI_GetSizedThmbnl(image, height, width) /
--                        SI_Thumbnail(height, width): genau height x width, das
--                        Seitenverhaeltnis bleibt nicht (fixedScale=width height);
--                        Achtung, die Hoehe steht wie bei Oracle vorn
-- Ergebnis im Format der Quelle. Die Formate, aus denen ORDX Thumbnails macht,
-- sind die 12 Bildformate der Engine; SI_THUMBNAIL_FORMATS nennt zusaetzlich
-- CALS, PICT und RPIX.
--
-- BLOB-Ergebnisse sind temporaere LOBs (der Aufrufer gibt sie frei), Bilder
-- (ORDImage, SI_StillImage) sind lokal mit temporaerem localData. Der BLOB in
-- si_mk_still_image1 wird nicht kopiert: Das Objekt zeigt auf ihn, bis es in
-- einer Tabelle steht.
--
-- AUTHID CURRENT_USER: Dateien werden mit den Rechten des Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 28e ORDX: Paket ORDX_SI ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_si AUTHID CURRENT_USER AS

  -- ---------------------------------------------------- Bild SI_StillImage

  -- Bild aus einem BLOB: Format, Groesse, MIME-Typ ... stehen danach in den
  -- Attributen; explicitFormat (z. B. 'PNGF') muss zum Inhalt passen
  FUNCTION si_mk_still_image1(p_content BLOB) RETURN ORDSYS.SI_StillImage;
  FUNCTION si_mk_still_image2(p_content BLOB, p_explicit_format VARCHAR2) RETURN ORDSYS.SI_StillImage;
  -- mit Hoehe und Breite: noetig (und nur dann verwendet), wenn ORDX das Format
  -- nicht liest; ein solches Bild hat keine Merkmale
  FUNCTION ora_si_mk_still_image(p_content BLOB, p_explicit_format VARCHAR2, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage;
  -- dieselben als Konstruktoren SI_StillImage(...)
  FUNCTION si_still_image(p_content BLOB) RETURN ORDSYS.SI_StillImage;
  FUNCTION si_still_image(p_content BLOB, p_explicit_format VARCHAR2) RETURN ORDSYS.SI_StillImage;
  FUNCTION si_still_image(p_content BLOB, p_explicit_format VARCHAR2, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage;

  -- Attribute lesen (NULL bei NULL)
  FUNCTION si_get_content(p_image ORDSYS.SI_StillImage) RETURN BLOB;
  FUNCTION si_get_content_lngth(p_image ORDSYS.SI_StillImage) RETURN INTEGER;
  FUNCTION si_get_format(p_image ORDSYS.SI_StillImage) RETURN VARCHAR2;
  FUNCTION si_get_height(p_image ORDSYS.SI_StillImage) RETURN INTEGER;
  FUNCTION si_get_width(p_image ORDSYS.SI_StillImage) RETURN INTEGER;
  FUNCTION si_content(p_image ORDSYS.SI_StillImage) RETURN BLOB;
  FUNCTION si_content_length(p_image ORDSYS.SI_StillImage) RETURN INTEGER;
  FUNCTION si_format(p_image ORDSYS.SI_StillImage) RETURN VARCHAR2;
  FUNCTION si_height(p_image ORDSYS.SI_StillImage) RETURN INTEGER;
  FUNCTION si_width(p_image ORDSYS.SI_StillImage) RETURN INTEGER;

  -- neuer Inhalt im selben Format; gespeicherte Merkmale werden neu gerechnet
  PROCEDURE si_chg_content(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_content BLOB);
  PROCEDURE si_set_content(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_content BLOB);
  -- Inhalt in ein anderes Format wandeln (Kennung, z. B. 'PNGF'); dasselbe
  -- Format aendert nichts, gespeicherte Merkmale werden neu gerechnet
  PROCEDURE si_convert_format(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_target_format VARCHAR2);
  PROCEDURE si_change_format(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_target_format VARCHAR2);

  -- Merkmale im Bild speichern (retainFeatures_SI = 1) und wieder entfernen
  PROCEDURE si_init_features(p_image IN OUT NOCOPY ORDSYS.SI_StillImage);
  PROCEDURE si_clear_features(p_image IN OUT NOCOPY ORDSYS.SI_StillImage);
  FUNCTION si_retain_features(p_image ORDSYS.SI_StillImage) RETURN BOOLEAN;
  FUNCTION si_retain_features_nr(p_image ORDSYS.SI_StillImage) RETURN NUMBER;

  -- ------------------------------------------------------------ Thumbnails

  FUNCTION si_get_thmbnl(p_image BLOB) RETURN BLOB;
  FUNCTION si_get_thmbnl(p_image BFILE) RETURN BLOB;
  FUNCTION si_get_thmbnl(p_image ORDSYS.ORDImage) RETURN ORDSYS.ORDImage;
  FUNCTION si_get_thmbnl(p_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_StillImage;

  FUNCTION si_get_sized_thmbnl(p_image BLOB, p_height INTEGER, p_width INTEGER) RETURN BLOB;
  FUNCTION si_get_sized_thmbnl(p_image BFILE, p_height INTEGER, p_width INTEGER) RETURN BLOB;
  FUNCTION si_get_sized_thmbnl(p_image ORDSYS.ORDImage, p_height INTEGER, p_width INTEGER) RETURN ORDSYS.ORDImage;
  FUNCTION si_get_sized_thmbnl(p_image ORDSYS.SI_StillImage, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage;

  FUNCTION si_thumbnail(p_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_StillImage;
  FUNCTION si_thumbnail(p_image ORDSYS.SI_StillImage, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage;

  -- ----------------------------------------------------------------- Farbe

  -- Farbe aus Rot, Gruen, Blau (je 0 bis 255)
  FUNCTION si_mk_rgb_clr(p_red_value INTEGER, p_green_value INTEGER, p_blue_value INTEGER) RETURN ORDSYS.SI_Color;
  PROCEDURE si_rgb_color(p_color IN OUT NOCOPY ORDSYS.SI_Color,
                         p_red_value INTEGER, p_green_value INTEGER, p_blue_value INTEGER);

  -- -------------------------------------------------------------- Merkmale

  -- Durchschnittsfarbe: eines Bildes bzw. als Vorgabe fuer eine Suche
  FUNCTION si_find_avg_clr(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_AverageColor;
  FUNCTION si_mk_avg_clr(p_avg_clr ORDSYS.SI_Color) RETURN ORDSYS.SI_AverageColor;
  FUNCTION si_average_color(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_AverageColor;
  FUNCTION si_average_color(p_avg_clr ORDSYS.SI_Color) RETURN ORDSYS.SI_AverageColor;

  -- Farbhistogramm: eines Bildes, aus Listen oder Farbe fuer Farbe (hoechstens
  -- 100 Farben, Anteile 0 bis 100 Prozent). Weniger als 100 Prozent zusammen
  -- lassen den Rest beim Vergleich offen ("mindestens 30 Prozent davon").
  FUNCTION si_find_clr_hstgr(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_ColorHistogram;
  FUNCTION si_mk_clr_hstgr(p_first_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION)
    RETURN ORDSYS.SI_ColorHistogram;
  FUNCTION si_array_clr_hstgr(p_colors ORDSYS.colorsList, p_frequencies ORDSYS.colorFrequenciesList)
    RETURN ORDSYS.SI_ColorHistogram;
  PROCEDURE si_append_clr_hstgr(p_feature IN OUT NOCOPY ORDSYS.SI_ColorHistogram,
                                p_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION);
  FUNCTION si_color_histogram(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_ColorHistogram;
  FUNCTION si_color_histogram(p_first_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION)
    RETURN ORDSYS.SI_ColorHistogram;
  FUNCTION si_color_histogram(p_colors ORDSYS.colorsList, p_frequencies ORDSYS.colorFrequenciesList)
    RETURN ORDSYS.SI_ColorHistogram;
  PROCEDURE si_append(p_feature IN OUT NOCOPY ORDSYS.SI_ColorHistogram,
                      p_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION);

  -- Farbe nach Position (3 x 3 Felder) und Textur eines Bildes
  FUNCTION si_find_pstnl_clr(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_PositionalColor;
  FUNCTION si_positional_color(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_PositionalColor;
  FUNCTION si_find_texture(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_Texture;
  FUNCTION si_texture(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_Texture;

  -- --------------------------------------------------------- Merkmalsliste

  -- Merkmale mit Gewichten ab 0; ein Merkmal NULL bekommt das Gewicht 0
  FUNCTION si_mk_ftr_list(p_average_color_feature         ORDSYS.SI_AverageColor,
                          p_average_color_feature_wght    DOUBLE PRECISION,
                          p_color_histogram_feature       ORDSYS.SI_ColorHistogram,
                          p_color_histogram_feature_wght  DOUBLE PRECISION,
                          p_positional_color_feature      ORDSYS.SI_PositionalColor,
                          p_positional_color_feature_wght DOUBLE PRECISION,
                          p_texture_feature               ORDSYS.SI_Texture,
                          p_texture_feature_wght          DOUBLE PRECISION) RETURN ORDSYS.SI_FeatureList;
  FUNCTION si_feature_list(p_average_color_feature         ORDSYS.SI_AverageColor,
                           p_average_color_feature_wght    DOUBLE PRECISION,
                           p_color_histogram_feature       ORDSYS.SI_ColorHistogram,
                           p_color_histogram_feature_wght  DOUBLE PRECISION,
                           p_positional_color_feature      ORDSYS.SI_PositionalColor,
                           p_positional_color_feature_wght DOUBLE PRECISION,
                           p_texture_feature               ORDSYS.SI_Texture,
                           p_texture_feature_wght          DOUBLE PRECISION) RETURN ORDSYS.SI_FeatureList;

  PROCEDURE si_set_avg_clr_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_average_color_feature ORDSYS.SI_AverageColor,
                       p_average_color_feature_wght DOUBLE PRECISION);
  PROCEDURE si_set_clr_hstgr_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_color_histogram_feature ORDSYS.SI_ColorHistogram,
                       p_color_histogram_feature_wght DOUBLE PRECISION);
  PROCEDURE si_set_pstnl_clr_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_positional_color_feature ORDSYS.SI_PositionalColor,
                       p_positional_color_feature_wght DOUBLE PRECISION);
  PROCEDURE si_set_texture_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_texture_feature ORDSYS.SI_Texture,
                       p_texture_feature_wght DOUBLE PRECISION);
  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_average_color_feature ORDSYS.SI_AverageColor,
                           p_average_color_feature_weight DOUBLE PRECISION);
  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_color_histogram_feature ORDSYS.SI_ColorHistogram,
                           p_color_histogram_feature_weight DOUBLE PRECISION);
  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_positional_color_feature ORDSYS.SI_PositionalColor,
                           p_positional_color_feature_weight DOUBLE PRECISION);
  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_texture_feature ORDSYS.SI_Texture,
                           p_texture_feature_weight DOUBLE PRECISION);

  -- lesen (NULL bei NULL)
  FUNCTION si_get_avg_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_AverageColor;
  FUNCTION si_get_avg_clr_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_get_clr_hstgr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_ColorHistogram;
  FUNCTION si_get_clr_hstgr_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_get_pstnl_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_PositionalColor;
  FUNCTION si_get_pstnl_clr_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_get_texture_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_Texture;
  FUNCTION si_get_texture_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_avg_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_AverageColor;
  FUNCTION si_avg_clr_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_clr_hstgr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_ColorHistogram;
  FUNCTION si_clr_hstgr_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_pstnl_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_PositionalColor;
  FUNCTION si_pstnl_clr_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;
  FUNCTION si_texture_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_Texture;
  FUNCTION si_texture_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION;

  -- ----------------------------------------------------------------- Score

  -- Wie aehnlich ist das Bild dem Merkmal? 0 = gleich, 100 = voellig verschieden
  FUNCTION si_score_by_avg_clr(p_feature ORDSYS.SI_AverageColor, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION;
  FUNCTION si_score_by_clr_hstgr(p_feature ORDSYS.SI_ColorHistogram, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION;
  FUNCTION si_score_by_pstnl_clr(p_feature ORDSYS.SI_PositionalColor, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION;
  FUNCTION si_score_by_texture(p_feature ORDSYS.SI_Texture, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION;
  FUNCTION si_score_by_ftr_list(p_feature_list ORDSYS.SI_FeatureList, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION;
  FUNCTION si_score(p_feature ORDSYS.SI_AverageColor, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION;
  FUNCTION si_score(p_feature ORDSYS.SI_ColorHistogram, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION;
  FUNCTION si_score(p_feature ORDSYS.SI_PositionalColor, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION;
  FUNCTION si_score(p_feature ORDSYS.SI_Texture, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION;
  FUNCTION si_score(p_feature ORDSYS.SI_FeatureList, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION;

  -- ---------------------------------------------------------------- Eigene

  -- SI_StillImage mit Kenndaten und gespeicherten Merkmalen, aber ohne Inhalt
  -- (content_SI ist NULL): fuer Tabellen, in denen das Bild schon daneben steht
  FUNCTION merkmalsbild(p_image BLOB) RETURN ORDSYS.SI_StillImage;
  FUNCTION merkmalsbild(p_image BFILE) RETURN ORDSYS.SI_StillImage;
  FUNCTION merkmalsbild(p_image ORDSYS.ORDImage) RETURN ORDSYS.SI_StillImage;

  -- Merkmale als Text "farbe|histogramm|positionen|textur" (siehe ORDX_FORMAT),
  -- gespeichert oder gerechnet; NULL, wenn es keine gibt
  FUNCTION merkmalstext(p_image ORDSYS.SI_StillImage) RETURN VARCHAR2;

  -- Alle vier Scores zweier Bilder mit einem Aufruf der Engine
  PROCEDURE vergleichen(p_gesucht ORDSYS.SI_StillImage, p_bild ORDSYS.SI_StillImage,
                        p_farbe OUT NUMBER, p_histogramm OUT NUMBER,
                        p_position OUT NUMBER, p_textur OUT NUMBER);

END ordx_si;
/

CREATE OR REPLACE PACKAGE BODY ordx_si AS

  c_thumbnail  CONSTANT VARCHAR2(30) := 'maxScale=80 80 nometadata';
  c_nls        CONSTANT VARCHAR2(40) := 'NLS_NUMERIC_CHARACTERS=''.,''';
  c_max_farben CONSTANT PLS_INTEGER  := 100;

  -- 1 Farbe, 2 Histogramm, 3 Position, 4 Textur
  TYPE t_scores IS TABLE OF NUMBER INDEX BY PLS_INTEGER;

  -- ------------------------------------------------- Zahlen und Farben als Text

  -- wie die Engine: Punkt als Dezimalzeichen, hoechstens vier Stellen, eine 0 vor
  -- dem Punkt (TM9 liesse sie weg: ".5"), unabhaengig von der Sitzung
  FUNCTION zahl_text(p_zahl NUMBER) RETURN VARCHAR2 IS
  BEGIN
    RETURN RTRIM(TO_CHAR(ROUND(p_zahl, 4), 'FM999999999999990D9999', c_nls), '.');
  END zahl_text;

  FUNCTION text_zahl(p_text VARCHAR2) RETURN NUMBER IS
  BEGIN
    RETURN TO_NUMBER(p_text, '99999990D9999', c_nls);
  END text_zahl;

  -- Farbe als RRGGBB; NULL oder Werte ausserhalb 0 bis 255 sind ein Aufruffehler
  FUNCTION farbe_text(p_farbe ORDSYS.SI_Color, p_wo VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_farbe IS NULL THEN
      ordx_fehler.aufruf(p_wo || ': Farbe ist NULL');
    END IF;
    IF NVL(p_farbe.redValue, -1) NOT BETWEEN 0 AND 255 OR NVL(p_farbe.greenValue, -1) NOT BETWEEN 0 AND 255
       OR NVL(p_farbe.blueValue, -1) NOT BETWEEN 0 AND 255 THEN
      ordx_fehler.aufruf(p_wo || ': Farbe ' || NVL(TO_CHAR(p_farbe.redValue), 'NULL') || '/'
                         || NVL(TO_CHAR(p_farbe.greenValue), 'NULL') || '/'
                         || NVL(TO_CHAR(p_farbe.blueValue), 'NULL') || ' (Rot, Gruen, Blau je 0 bis 255 erwartet)');
    END IF;
    RETURN TO_CHAR(p_farbe.redValue, 'FM0X') || TO_CHAR(p_farbe.greenValue, 'FM0X')
           || TO_CHAR(p_farbe.blueValue, 'FM0X');
  END farbe_text;

  FUNCTION text_farbe(p_text VARCHAR2) RETURN ORDSYS.SI_Color IS
  BEGIN
    RETURN ORDSYS.SI_Color(TO_NUMBER(SUBSTR(p_text, 1, 2), 'XX'), TO_NUMBER(SUBSTR(p_text, 3, 2), 'XX'),
                           TO_NUMBER(SUBSTR(p_text, 5, 2), 'XX'));
  END text_farbe;

  -- ------------------------------------------------------- Merkmale als Text
  -- Textform der Engine (siehe ORDX_FORMAT); NULL = das Merkmal fehlt

  FUNCTION histogramm_text(p_farben ORDSYS.colorsList, p_anteile ORDSYS.colorFrequenciesList,
                           p_wo VARCHAR2) RETURN VARCHAR2 IS
    l_text VARCHAR2(4000);
  BEGIN
    IF p_farben IS NULL AND p_anteile IS NULL THEN
      RETURN NULL;
    END IF;
    IF p_farben IS NULL OR p_anteile IS NULL THEN
      ordx_fehler.aufruf(p_wo || ': Farben oder Anteile sind NULL');
    ELSIF p_farben.COUNT <> p_anteile.COUNT THEN
      ordx_fehler.aufruf(p_wo || ': ' || p_farben.COUNT || ' Farben, aber ' || p_anteile.COUNT || ' Anteile');
    END IF;
    FOR i IN 1 .. p_farben.COUNT LOOP
      IF NVL(p_anteile(i), -1) NOT BETWEEN 0 AND 100 THEN
        ordx_fehler.aufruf(p_wo || ': Anteil ' || NVL(zahl_text(p_anteile(i)), 'NULL') || ' (0 bis 100 erwartet)');
      END IF;
      l_text := l_text || CASE WHEN i > 1 THEN ' ' END || farbe_text(p_farben(i), p_wo) || ':'
                || zahl_text(p_anteile(i));
    END LOOP;
    RETURN l_text;
  END histogramm_text;

  FUNCTION positionen_text(p_farben ORDSYS.colorPositions, p_wo VARCHAR2) RETURN VARCHAR2 IS
    l_text VARCHAR2(200);
  BEGIN
    IF p_farben IS NOT NULL THEN
      FOR i IN 1 .. p_farben.COUNT LOOP
        l_text := l_text || CASE WHEN i > 1 THEN ' ' END || farbe_text(p_farben(i), p_wo);
      END LOOP;
    END IF;
    RETURN l_text;
  END positionen_text;

  FUNCTION textur_text(p_werte ORDSYS.textureEncoding, p_wo VARCHAR2) RETURN VARCHAR2 IS
    l_text VARCHAR2(400);
  BEGIN
    IF p_werte IS NOT NULL THEN
      FOR i IN 1 .. p_werte.COUNT LOOP
        IF p_werte(i) IS NULL THEN
          ordx_fehler.aufruf(p_wo || ': Texturwert ' || i || ' ist NULL');
        END IF;
        l_text := l_text || CASE WHEN i > 1 THEN ' ' END || zahl_text(p_werte(i));
      END LOOP;
    END IF;
    RETURN l_text;
  END textur_text;

  FUNCTION text_von(p_merkmal ORDSYS.SI_AverageColor, p_wo VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_merkmal IS NULL OR p_merkmal.SI_AverageColorSpec IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN farbe_text(p_merkmal.SI_AverageColorSpec, p_wo);
  END text_von;

  FUNCTION text_von(p_merkmal ORDSYS.SI_ColorHistogram, p_wo VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_merkmal IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN histogramm_text(p_merkmal.SI_ColorsList, p_merkmal.SI_FrequenciesList, p_wo);
  END text_von;

  FUNCTION text_von(p_merkmal ORDSYS.SI_PositionalColor, p_wo VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_merkmal IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN positionen_text(p_merkmal.SI_ColorPositions, p_wo);
  END text_von;

  FUNCTION text_von(p_merkmal ORDSYS.SI_Texture, p_wo VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_merkmal IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN textur_text(p_merkmal.SI_TextureEncoding, p_wo);
  END text_von;

  -- ------------------------------------------------------ Text zu Merkmalen

  PROCEDURE histogramm_lesen(p_text VARCHAR2, p_farben OUT NOCOPY ORDSYS.colorsList,
                             p_anteile OUT NOCOPY ORDSYS.colorFrequenciesList) IS
    l_von  PLS_INTEGER := 1;
    l_bis  PLS_INTEGER;
    l_wort VARCHAR2(100);
  BEGIN
    p_farben  := NULL;
    p_anteile := NULL;
    IF p_text IS NULL THEN
      RETURN;
    END IF;
    p_farben  := ORDSYS.colorsList();
    p_anteile := ORDSYS.colorFrequenciesList();
    WHILE l_von <= LENGTH(p_text) LOOP
      l_bis := INSTR(p_text, ' ', l_von);
      IF l_bis = 0 THEN
        l_bis := LENGTH(p_text) + 1;
      END IF;
      l_wort := SUBSTR(p_text, l_von, l_bis - l_von);
      p_farben.EXTEND;
      p_farben(p_farben.COUNT) := text_farbe(l_wort);
      p_anteile.EXTEND;
      p_anteile(p_anteile.COUNT) := text_zahl(SUBSTR(l_wort, 8));
      l_von := l_bis + 1;
    END LOOP;
  END histogramm_lesen;

  FUNCTION positionen_lesen(p_text VARCHAR2) RETURN ORDSYS.colorPositions IS
    l_liste ORDSYS.colorPositions;
  BEGIN
    IF p_text IS NOT NULL THEN
      l_liste := ORDSYS.colorPositions();
      -- je Farbe sechs Ziffern und ein Leerzeichen
      FOR i IN 0 .. TRUNC(LENGTH(p_text) / 7) LOOP
        l_liste.EXTEND;
        l_liste(l_liste.COUNT) := text_farbe(SUBSTR(p_text, 7 * i + 1, 6));
      END LOOP;
    END IF;
    RETURN l_liste;
  END positionen_lesen;

  FUNCTION textur_lesen(p_text VARCHAR2) RETURN ORDSYS.textureEncoding IS
    l_liste ORDSYS.textureEncoding;
  BEGIN
    IF p_text IS NOT NULL THEN
      l_liste := ORDSYS.textureEncoding();
      FOR i IN 1 .. 5 LOOP
        l_liste.EXTEND;
        l_liste(l_liste.COUNT) := text_zahl(REGEXP_SUBSTR(p_text, '[^ ]+', 1, i));
      END LOOP;
    END IF;
    RETURN l_liste;
  END textur_lesen;

  -- ------------------------------------------------- Bild und seine Merkmale

  FUNCTION lokal(p_inhalt BLOB) RETURN ORDSYS.ORDSource IS
  BEGIN
    RETURN ORDSYS.ORDSource(p_inhalt, NULL, NULL, NULL, SYSDATE, 1);
  END lokal;

  FUNCTION hat_inhalt(p_image ORDSYS.SI_StillImage) RETURN BOOLEAN IS
  BEGIN
    RETURN p_image.content_SI IS NOT NULL AND ordx_source.quellart(p_image.content_SI) <> 'LEER';
  END hat_inhalt;

  FUNCTION hat_merkmale(p_image ORDSYS.SI_StillImage) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p_image.retainFeatures_SI, 0) <> 0
           AND (p_image.averageColorSpec_ora IS NOT NULL OR p_image.colorsList_ora IS NOT NULL
                OR p_image.colorPositions_ora IS NOT NULL OR p_image.textureEncoding_ora IS NOT NULL);
  END hat_merkmale;

  -- Bild mit den Kenndaten eines Ergebnisses (ORDX_FORMAT), ohne Merkmale
  FUNCTION aus_ergebnis(p_quelle ORDSYS.ORDSource, p_json VARCHAR2) RETURN ORDSYS.SI_StillImage IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    -- content, contentLength, format, height, width, mimeType, contentFormat, compressionFormat,
    -- retainFeatures, averageColorSpec, colorsList, frequenciesList, colorPositions, textureEncoding
    RETURN ORDSYS.SI_StillImage(p_quelle, l_obj.get_number('bytes'), l_obj.get_string('format'),
                                l_obj.get_number('hoehe'), l_obj.get_number('breite'), l_obj.get_string('mime'),
                                l_obj.get_string('inhaltsformat'), l_obj.get_string('kompression'),
                                0, NULL, NULL, NULL, NULL, NULL);
  END aus_ergebnis;

  -- Merkmale eines Ergebnisses (ORDX_FORMAT.merkmale) im Bild speichern
  PROCEDURE merkmale_speichern(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_json VARCHAR2) IS
    l_obj     JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
    l_farbe   VARCHAR2(100) := l_obj.get_string('farbe');
    l_farben  ORDSYS.colorsList;
    l_anteile ORDSYS.colorFrequenciesList;
  BEGIN
    IF l_farbe IS NOT NULL THEN
      p_image.averageColorSpec_ora := text_farbe(l_farbe);
    ELSE
      p_image.averageColorSpec_ora := NULL;
    END IF;
    histogramm_lesen(l_obj.get_string('histogramm'), l_farben, l_anteile);
    p_image.colorsList_ora      := l_farben;
    p_image.frequenciesList_ora := l_anteile;
    p_image.colorPositions_ora  := positionen_lesen(l_obj.get_string('positionen'));
    p_image.textureEncoding_ora := textur_lesen(l_obj.get_string('textur'));
    p_image.retainFeatures_SI   := 1;
  END merkmale_speichern;

  -- Merkmale eines Bildes als Text: gespeichert, sonst aus dem Inhalt gerechnet.
  -- p_streng: ohne Bild, Inhalt oder lesbares Format eine Ausnahme, sonst NULL
  FUNCTION bildtext(p_image ORDSYS.SI_StillImage, p_streng BOOLEAN, p_wo VARCHAR2) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_obj  JSON_OBJECT_T;
  BEGIN
    IF p_image IS NULL THEN
      IF p_streng THEN
        ordx_fehler.aufruf(p_wo || ': Bild ist NULL');
      END IF;
      RETURN NULL;
    END IF;
    IF hat_merkmale(p_image) THEN
      RETURN CASE WHEN p_image.averageColorSpec_ora IS NOT NULL
                  THEN farbe_text(p_image.averageColorSpec_ora, p_wo) END
             || '|' || histogramm_text(p_image.colorsList_ora, p_image.frequenciesList_ora, p_wo)
             || '|' || positionen_text(p_image.colorPositions_ora, p_wo)
             || '|' || textur_text(p_image.textureEncoding_ora, p_wo);
    END IF;
    IF NOT hat_inhalt(p_image) THEN
      IF p_streng THEN
        ordx_fehler.aufruf(p_wo || ': Bild ohne Inhalt und ohne gespeicherte Merkmale');
      END IF;
      RETURN NULL;
    END IF;
    l_json := ordx_format.merkmale(p_image.content_SI);
    IF NOT p_streng AND ordx_format.wert(l_json, 'fehlernummer') IN ('20702', '20706') THEN
      RETURN NULL; -- Format nicht erkannt oder von ORDX nicht gelesen
    END IF;
    ordx_fehler.pruefen(l_json);
    l_obj := JSON_OBJECT_T.parse(l_json);
    RETURN l_obj.get_string('farbe') || '|' || l_obj.get_string('histogramm') || '|'
           || l_obj.get_string('positionen') || '|' || l_obj.get_string('textur');
  END bildtext;

  -- Teil p_nr (1 bis 4) der Textform
  FUNCTION teil(p_text VARCHAR2, p_nr PLS_INTEGER, p_trenner VARCHAR2 DEFAULT '|') RETURN VARCHAR2 IS
    l_von PLS_INTEGER := CASE WHEN p_nr = 1 THEN 1 ELSE INSTR(p_text, p_trenner, 1, p_nr - 1) + 1 END;
    l_bis PLS_INTEGER := INSTR(p_text, p_trenner, 1, p_nr);
  BEGIN
    RETURN SUBSTR(p_text, l_von, CASE WHEN l_bis = 0 THEN LENGTH(p_text) + 1 ELSE l_bis END - l_von);
  END teil;

  -- die vier Scores fuer zwei Merkmale in Textform
  FUNCTION scores(p_gesucht VARCHAR2, p_bild VARCHAR2) RETURN t_scores IS
    l_text VARCHAR2(32767);
    l_s    t_scores;
  BEGIN
    FOR i IN 1 .. 4 LOOP
      l_s(i) := NULL;
    END LOOP;
    IF REPLACE(p_gesucht, '|') IS NULL OR REPLACE(p_bild, '|') IS NULL THEN
      RETURN l_s;
    END IF;
    l_text := ordx_format.aehnlichkeit(p_gesucht, p_bild);
    IF SUBSTR(l_text, 1, 1) = '{' THEN
      ordx_fehler.pruefen(l_text);
    END IF;
    FOR i IN 1 .. 4 LOOP
      l_s(i) := text_zahl(teil(l_text, i, ';'));
    END LOOP;
    RETURN l_s;
  END scores;

  -- ---------------------------------------------------- Bild SI_StillImage

  FUNCTION neues_bild(p_content BLOB, p_explicit_format VARCHAR2, p_height INTEGER, p_width INTEGER,
                      p_mit_massen BOOLEAN, p_wo VARCHAR2) RETURN ORDSYS.SI_StillImage IS
    l_json   VARCHAR2(32767);
    l_format VARCHAR2(4000) := UPPER(TRIM(p_explicit_format));
    l_bild   ORDSYS.SI_StillImage;
  BEGIN
    IF p_content IS NULL THEN
      ordx_fehler.aufruf(p_wo || ': Inhalt ist NULL');
    END IF;
    IF p_mit_massen AND (p_height IS NULL OR p_width IS NULL OR p_height < 0 OR p_width < 0) THEN
      ordx_fehler.aufruf(p_wo || ': height = ' || NVL(TO_CHAR(p_height), 'NULL') || ', width = '
                         || NVL(TO_CHAR(p_width), 'NULL') || ' (ganze Zahlen ab 0 erwartet)');
    END IF;
    l_json := ordx_format.analysieren(p_content, NULL, 'art=BILD');
    IF p_mit_massen AND l_format IS NOT NULL
       AND ordx_format.wert(l_json, 'fehlernummer') IN ('20702', '20706') THEN
      -- ORDX liest das Format nicht: Angaben des Aufrufers uebernehmen
      RETURN ORDSYS.SI_StillImage(lokal(p_content), DBMS_LOB.GETLENGTH(p_content), l_format, p_height, p_width,
                                  NULL, NULL, NULL, 0, NULL, NULL, NULL, NULL, NULL);
    END IF;
    ordx_fehler.pruefen(l_json);
    l_bild := aus_ergebnis(lokal(p_content), l_json);
    IF l_format <> l_bild.format_SI THEN
      ordx_fehler.aufruf(p_wo || ': Format ' || SUBSTR(l_format, 1, 50) || ' angegeben, der Inhalt ist '
                         || l_bild.format_SI);
    END IF;
    RETURN l_bild;
  END neues_bild;

  FUNCTION si_mk_still_image1(p_content BLOB) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN neues_bild(p_content, NULL, NULL, NULL, FALSE, 'SI_MkStillImage1');
  END si_mk_still_image1;

  FUNCTION si_mk_still_image2(p_content BLOB, p_explicit_format VARCHAR2) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN neues_bild(p_content, p_explicit_format, NULL, NULL, FALSE, 'SI_MkStillImage2');
  END si_mk_still_image2;

  FUNCTION ora_si_mk_still_image(p_content BLOB, p_explicit_format VARCHAR2, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN neues_bild(p_content, p_explicit_format, p_height, p_width, TRUE, 'ORA_SI_MkStillImage');
  END ora_si_mk_still_image;

  FUNCTION si_still_image(p_content BLOB) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN neues_bild(p_content, NULL, NULL, NULL, FALSE, 'SI_StillImage');
  END si_still_image;

  FUNCTION si_still_image(p_content BLOB, p_explicit_format VARCHAR2) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN neues_bild(p_content, p_explicit_format, NULL, NULL, FALSE, 'SI_StillImage');
  END si_still_image;

  FUNCTION si_still_image(p_content BLOB, p_explicit_format VARCHAR2, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN neues_bild(p_content, p_explicit_format, p_height, p_width, TRUE, 'SI_StillImage');
  END si_still_image;

  FUNCTION si_get_content(p_image ORDSYS.SI_StillImage) RETURN BLOB IS
    l_lob BLOB;
  BEGIN
    IF p_image IS NULL OR p_image.content_SI IS NULL THEN
      RETURN NULL;
    END IF;
    IF ordx_source.quellart(p_image.content_SI) = 'FILE' THEN
      ordx_source.get_content_in_lob(p_image.content_SI, l_lob);
      RETURN l_lob;
    END IF;
    RETURN p_image.content_SI.localData;
  END si_get_content;

  FUNCTION si_get_content_lngth(p_image ORDSYS.SI_StillImage) RETURN INTEGER IS
  BEGIN
    RETURN CASE WHEN p_image IS NOT NULL THEN p_image.contentLength_SI END;
  END si_get_content_lngth;

  FUNCTION si_get_format(p_image ORDSYS.SI_StillImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN CASE WHEN p_image IS NOT NULL THEN p_image.format_SI END;
  END si_get_format;

  FUNCTION si_get_height(p_image ORDSYS.SI_StillImage) RETURN INTEGER IS
  BEGIN
    RETURN CASE WHEN p_image IS NOT NULL THEN p_image.height_SI END;
  END si_get_height;

  FUNCTION si_get_width(p_image ORDSYS.SI_StillImage) RETURN INTEGER IS
  BEGIN
    RETURN CASE WHEN p_image IS NOT NULL THEN p_image.width_SI END;
  END si_get_width;

  FUNCTION si_content(p_image ORDSYS.SI_StillImage) RETURN BLOB IS
  BEGIN
    RETURN si_get_content(p_image);
  END si_content;

  FUNCTION si_content_length(p_image ORDSYS.SI_StillImage) RETURN INTEGER IS
  BEGIN
    RETURN si_get_content_lngth(p_image);
  END si_content_length;

  FUNCTION si_format(p_image ORDSYS.SI_StillImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN si_get_format(p_image);
  END si_format;

  FUNCTION si_height(p_image ORDSYS.SI_StillImage) RETURN INTEGER IS
  BEGIN
    RETURN si_get_height(p_image);
  END si_height;

  FUNCTION si_width(p_image ORDSYS.SI_StillImage) RETURN INTEGER IS
  BEGIN
    RETURN si_get_width(p_image);
  END si_width;

  -- p_neu ersetzt p_image; hatte p_image gespeicherte Merkmale, hat p_neu sie auch
  PROCEDURE ersetzen(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_neu ORDSYS.SI_StillImage) IS
    l_neu ORDSYS.SI_StillImage := p_neu;
  BEGIN
    IF NVL(p_image.retainFeatures_SI, 0) <> 0 THEN
      si_init_features(l_neu);
    END IF;
    p_image := l_neu;
  END ersetzen;

  PROCEDURE si_chg_content(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_content BLOB) IS
    l_neu ORDSYS.SI_StillImage;
  BEGIN
    IF p_image IS NULL THEN
      ordx_fehler.aufruf('SI_ChgContent: Bild ist NULL');
    END IF;
    l_neu := neues_bild(p_content, NULL, NULL, NULL, FALSE, 'SI_ChgContent');
    IF p_image.format_SI <> l_neu.format_SI THEN
      ordx_fehler.aufruf('SI_ChgContent: Das Bild ist ' || p_image.format_SI || ', der neue Inhalt '
                         || l_neu.format_SI);
    END IF;
    ersetzen(p_image, l_neu);
  END si_chg_content;

  PROCEDURE si_set_content(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_content BLOB) IS
  BEGIN
    si_chg_content(p_image, p_content);
  END si_set_content;

  PROCEDURE si_convert_format(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_target_format VARCHAR2) IS
    l_ziel VARCHAR2(4000) := UPPER(TRIM(p_target_format));
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image IS NULL THEN
      ordx_fehler.aufruf('SI_ConvertFormat: Bild ist NULL');
    ELSIF l_ziel IS NULL OR NOT REGEXP_LIKE(l_ziel, '^[A-Z0-9]{2,10}$') THEN
      ordx_fehler.aufruf('SI_ConvertFormat: Zielformat ' || NVL(SUBSTR(l_ziel, 1, 50), 'NULL')
                         || ' (Kennung wie PNGF erwartet)');
    ELSIF l_ziel = p_image.format_SI THEN
      RETURN;
    ELSIF NOT hat_inhalt(p_image) THEN
      ordx_fehler.aufruf('SI_ConvertFormat: Bild ohne Inhalt');
    END IF;
    l_json := ordx_format.bearbeiten(p_image.content_SI, 'fileFormat=' || l_ziel, l_neu);
    ordx_fehler.pruefen(l_json);
    ersetzen(p_image, aus_ergebnis(lokal(l_neu), l_json));
  END si_convert_format;

  PROCEDURE si_change_format(p_image IN OUT NOCOPY ORDSYS.SI_StillImage, p_target_format VARCHAR2) IS
  BEGIN
    si_convert_format(p_image, p_target_format);
  END si_change_format;

  PROCEDURE si_init_features(p_image IN OUT NOCOPY ORDSYS.SI_StillImage) IS
    l_json VARCHAR2(32767);
  BEGIN
    IF p_image IS NULL THEN
      ordx_fehler.aufruf('SI_InitFeatures: Bild ist NULL');
    ELSIF NOT hat_inhalt(p_image) THEN
      ordx_fehler.aufruf('SI_InitFeatures: Bild ohne Inhalt');
    END IF;
    l_json := ordx_format.merkmale(p_image.content_SI);
    ordx_fehler.pruefen(l_json);
    merkmale_speichern(p_image, l_json);
  END si_init_features;

  PROCEDURE si_clear_features(p_image IN OUT NOCOPY ORDSYS.SI_StillImage) IS
  BEGIN
    IF p_image IS NULL THEN
      ordx_fehler.aufruf('SI_ClearFeatures: Bild ist NULL');
    END IF;
    p_image.retainFeatures_SI    := 0;
    p_image.averageColorSpec_ora := NULL;
    p_image.colorsList_ora       := NULL;
    p_image.frequenciesList_ora  := NULL;
    p_image.colorPositions_ora   := NULL;
    p_image.textureEncoding_ora  := NULL;
  END si_clear_features;

  FUNCTION si_retain_features(p_image ORDSYS.SI_StillImage) RETURN BOOLEAN IS
  BEGIN
    RETURN si_retain_features_nr(p_image) = 1;
  END si_retain_features;

  FUNCTION si_retain_features_nr(p_image ORDSYS.SI_StillImage) RETURN NUMBER IS
  BEGIN
    IF p_image IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN NVL(p_image.retainFeatures_SI, 0) <> 0 THEN 1 ELSE 0 END;
  END si_retain_features_nr;

  -- ------------------------------------------------------------ Thumbnails

  -- fixedScale fuer SI_GetSizedThmbnl: Hoehe und Breite ganz und groesser 0
  FUNCTION fest(p_height INTEGER, p_width INTEGER) RETURN VARCHAR2 IS
  BEGIN
    IF p_height IS NULL OR p_width IS NULL OR p_height < 1 OR p_width < 1 THEN
      ordx_fehler.aufruf('SI_GetSizedThmbnl: height = ' || NVL(TO_CHAR(p_height), 'NULL') || ', width = '
                         || NVL(TO_CHAR(p_width), 'NULL') || ' (ganze Zahlen ab 1 erwartet)');
    END IF;
    RETURN 'fixedScale=' || TO_CHAR(p_width) || ' ' || TO_CHAR(p_height) || ' nometadata';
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

  -- dasselbe fuer SI_StillImage; NULL bleibt NULL
  FUNCTION aus_still(p_image ORDSYS.SI_StillImage, p_befehl VARCHAR2, p_methode VARCHAR2)
    RETURN ORDSYS.SI_StillImage IS
    l_neu  BLOB;
    l_json VARCHAR2(32767);
  BEGIN
    IF NOT hat_inhalt(p_image) THEN
      ordx_fehler.aufruf(p_methode || ': Bild ohne Inhalt');
    END IF;
    l_json := ordx_format.bearbeiten(p_image.content_SI, p_befehl, l_neu);
    ordx_fehler.pruefen(l_json);
    RETURN aus_ergebnis(lokal(l_neu), l_json);
  END aus_still;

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

  FUNCTION si_get_thmbnl(p_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    IF p_image IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN aus_still(p_image, c_thumbnail, 'SI_GetThmbnl');
  END si_get_thmbnl;

  FUNCTION si_get_sized_thmbnl(p_image ORDSYS.SI_StillImage, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage IS
  BEGIN
    IF p_image IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN aus_still(p_image, fest(p_height, p_width), 'SI_GetSizedThmbnl');
  END si_get_sized_thmbnl;

  FUNCTION si_thumbnail(p_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN si_get_thmbnl(p_image);
  END si_thumbnail;

  FUNCTION si_thumbnail(p_image ORDSYS.SI_StillImage, p_height INTEGER, p_width INTEGER)
    RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN si_get_sized_thmbnl(p_image, p_height, p_width);
  END si_thumbnail;

  -- ----------------------------------------------------------------- Farbe

  FUNCTION si_mk_rgb_clr(p_red_value INTEGER, p_green_value INTEGER, p_blue_value INTEGER) RETURN ORDSYS.SI_Color IS
    l_farbe ORDSYS.SI_Color := ORDSYS.SI_Color(p_red_value, p_green_value, p_blue_value);
    l_text  VARCHAR2(10);
  BEGIN
    l_text := farbe_text(l_farbe, 'SI_MkRGBClr'); -- prueft die Werte
    RETURN l_farbe;
  END si_mk_rgb_clr;

  PROCEDURE si_rgb_color(p_color IN OUT NOCOPY ORDSYS.SI_Color,
                         p_red_value INTEGER, p_green_value INTEGER, p_blue_value INTEGER) IS
  BEGIN
    p_color := si_mk_rgb_clr(p_red_value, p_green_value, p_blue_value);
  END si_rgb_color;

  -- -------------------------------------------------------------- Merkmale

  FUNCTION si_mk_avg_clr(p_avg_clr ORDSYS.SI_Color) RETURN ORDSYS.SI_AverageColor IS
    l_text    VARCHAR2(10);
    l_merkmal ORDSYS.SI_AverageColor;
  BEGIN
    l_text := farbe_text(p_avg_clr, 'SI_MkAvgClr'); -- prueft die Farbe
    l_merkmal := ordx_vorlage.farbe;
    l_merkmal.SI_AverageColorSpec := p_avg_clr;
    RETURN l_merkmal;
  END si_mk_avg_clr;

  FUNCTION si_find_avg_clr(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_AverageColor IS
    l_text VARCHAR2(4000) := teil(bildtext(p_source_image, TRUE, 'SI_FindAvgClr'), 1);
  BEGIN
    IF l_text IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN si_mk_avg_clr(text_farbe(l_text));
  END si_find_avg_clr;

  FUNCTION si_average_color(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_AverageColor IS
  BEGIN
    RETURN si_find_avg_clr(p_source_image);
  END si_average_color;

  FUNCTION si_average_color(p_avg_clr ORDSYS.SI_Color) RETURN ORDSYS.SI_AverageColor IS
  BEGIN
    RETURN si_mk_avg_clr(p_avg_clr);
  END si_average_color;

  FUNCTION si_array_clr_hstgr(p_colors ORDSYS.colorsList, p_frequencies ORDSYS.colorFrequenciesList)
    RETURN ORDSYS.SI_ColorHistogram IS
    l_merkmal ORDSYS.SI_ColorHistogram;
  BEGIN
    IF histogramm_text(p_colors, p_frequencies, 'SI_ArrayClrHstgr') IS NULL THEN
      ordx_fehler.aufruf('SI_ArrayClrHstgr: keine Farben');
    END IF;
    l_merkmal := ordx_vorlage.histogramm;
    l_merkmal.SI_ColorsList      := p_colors;
    l_merkmal.SI_FrequenciesList := p_frequencies;
    RETURN l_merkmal;
  END si_array_clr_hstgr;

  FUNCTION si_find_clr_hstgr(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_ColorHistogram IS
    l_text    VARCHAR2(4000) := teil(bildtext(p_source_image, TRUE, 'SI_FindClrHstgr'), 2);
    l_farben  ORDSYS.colorsList;
    l_anteile ORDSYS.colorFrequenciesList;
  BEGIN
    IF l_text IS NULL THEN
      RETURN NULL;
    END IF;
    histogramm_lesen(l_text, l_farben, l_anteile);
    RETURN si_array_clr_hstgr(l_farben, l_anteile);
  END si_find_clr_hstgr;

  FUNCTION si_mk_clr_hstgr(p_first_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION)
    RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    RETURN si_array_clr_hstgr(ORDSYS.colorsList(p_first_color), ORDSYS.colorFrequenciesList(p_frequency));
  END si_mk_clr_hstgr;

  PROCEDURE si_append_clr_hstgr(p_feature IN OUT NOCOPY ORDSYS.SI_ColorHistogram,
                                p_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION) IS
    l_farben  ORDSYS.colorsList;
    l_anteile ORDSYS.colorFrequenciesList;
  BEGIN
    IF p_feature IS NULL THEN
      RETURN;
    END IF;
    l_farben  := p_feature.SI_ColorsList;
    l_anteile := p_feature.SI_FrequenciesList;
    IF l_farben IS NULL OR l_anteile IS NULL THEN
      l_farben  := ORDSYS.colorsList();
      l_anteile := ORDSYS.colorFrequenciesList();
    END IF;
    IF l_farben.COUNT >= c_max_farben THEN
      ordx_fehler.aufruf('SI_AppendClrHstgr: Das Histogramm hat schon ' || c_max_farben || ' Farben');
    END IF;
    l_farben.EXTEND;
    l_farben(l_farben.COUNT) := p_color;
    l_anteile.EXTEND;
    l_anteile(l_anteile.COUNT) := p_frequency;
    p_feature := si_array_clr_hstgr(l_farben, l_anteile);
  END si_append_clr_hstgr;

  FUNCTION si_color_histogram(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    RETURN si_find_clr_hstgr(p_source_image);
  END si_color_histogram;

  FUNCTION si_color_histogram(p_first_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION)
    RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    RETURN si_mk_clr_hstgr(p_first_color, p_frequency);
  END si_color_histogram;

  FUNCTION si_color_histogram(p_colors ORDSYS.colorsList, p_frequencies ORDSYS.colorFrequenciesList)
    RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    RETURN si_array_clr_hstgr(p_colors, p_frequencies);
  END si_color_histogram;

  PROCEDURE si_append(p_feature IN OUT NOCOPY ORDSYS.SI_ColorHistogram,
                      p_color ORDSYS.SI_Color, p_frequency DOUBLE PRECISION) IS
  BEGIN
    si_append_clr_hstgr(p_feature, p_color, p_frequency);
  END si_append;

  FUNCTION si_find_pstnl_clr(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_PositionalColor IS
    l_felder ORDSYS.colorPositions := positionen_lesen(teil(bildtext(p_source_image, TRUE, 'SI_FindPstnlClr'), 3));
  BEGIN
    IF l_felder IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN ORDSYS.SI_PositionalColor(l_felder);
  END si_find_pstnl_clr;

  FUNCTION si_positional_color(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_PositionalColor IS
  BEGIN
    RETURN si_find_pstnl_clr(p_source_image);
  END si_positional_color;

  FUNCTION si_find_texture(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_Texture IS
    l_werte ORDSYS.textureEncoding := textur_lesen(teil(bildtext(p_source_image, TRUE, 'SI_FindTexture'), 4));
  BEGIN
    IF l_werte IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN ORDSYS.SI_Texture(l_werte);
  END si_find_texture;

  FUNCTION si_texture(p_source_image ORDSYS.SI_StillImage) RETURN ORDSYS.SI_Texture IS
  BEGIN
    RETURN si_find_texture(p_source_image);
  END si_texture;

  -- --------------------------------------------------------- Merkmalsliste

  -- Gewicht eines Merkmals: 0, wenn es fehlt; sonst ist NULL oder unter 0 ein Fehler
  FUNCTION gewicht(p_da BOOLEAN, p_gewicht DOUBLE PRECISION, p_wo VARCHAR2) RETURN NUMBER IS
  BEGIN
    IF NOT p_da THEN
      RETURN 0;
    ELSIF p_gewicht IS NULL OR p_gewicht < 0 THEN
      ordx_fehler.aufruf(p_wo || ': Gewicht ' || NVL(zahl_text(p_gewicht), 'NULL') || ' (Zahl ab 0 erwartet)');
    END IF;
    RETURN p_gewicht;
  END gewicht;

  PROCEDURE si_set_avg_clr_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_average_color_feature ORDSYS.SI_AverageColor,
                       p_average_color_feature_wght DOUBLE PRECISION) IS
    l_gewicht NUMBER;
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN;
    END IF;
    l_gewicht := gewicht(p_average_color_feature IS NOT NULL, p_average_color_feature_wght, 'SI_SetAvgClrFtr');
    p_feature_list.AvgClrFtr_SI := p_average_color_feature;
    p_feature_list.AvgClrFtrWght_SI := l_gewicht;
  END si_set_avg_clr_ftr;

  PROCEDURE si_set_clr_hstgr_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_color_histogram_feature ORDSYS.SI_ColorHistogram,
                       p_color_histogram_feature_wght DOUBLE PRECISION) IS
    l_gewicht NUMBER;
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN;
    END IF;
    l_gewicht := gewicht(p_color_histogram_feature IS NOT NULL, p_color_histogram_feature_wght, 'SI_SetClrHstgrFtr');
    p_feature_list.ClrHstgrFtr_SI := p_color_histogram_feature;
    p_feature_list.ClrHstgrFtrWght_SI := l_gewicht;
  END si_set_clr_hstgr_ftr;

  PROCEDURE si_set_pstnl_clr_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_positional_color_feature ORDSYS.SI_PositionalColor,
                       p_positional_color_feature_wght DOUBLE PRECISION) IS
    l_gewicht NUMBER;
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN;
    END IF;
    l_gewicht := gewicht(p_positional_color_feature IS NOT NULL, p_positional_color_feature_wght, 'SI_SetPstnlClrFtr');
    p_feature_list.PstnlClrFtr_SI := p_positional_color_feature;
    p_feature_list.PstnlClrFtrWght_SI := l_gewicht;
  END si_set_pstnl_clr_ftr;

  PROCEDURE si_set_texture_ftr(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                       p_texture_feature ORDSYS.SI_Texture,
                       p_texture_feature_wght DOUBLE PRECISION) IS
    l_gewicht NUMBER;
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN;
    END IF;
    l_gewicht := gewicht(p_texture_feature IS NOT NULL, p_texture_feature_wght, 'SI_SetTextureFtr');
    p_feature_list.TextureFtr_SI := p_texture_feature;
    p_feature_list.TextureFtrWght_SI := l_gewicht;
  END si_set_texture_ftr;

  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_average_color_feature ORDSYS.SI_AverageColor,
                           p_average_color_feature_weight DOUBLE PRECISION) IS
  BEGIN
    si_set_avg_clr_ftr(p_feature_list, p_average_color_feature, p_average_color_feature_weight);
  END si_set_feature;

  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_color_histogram_feature ORDSYS.SI_ColorHistogram,
                           p_color_histogram_feature_weight DOUBLE PRECISION) IS
  BEGIN
    si_set_clr_hstgr_ftr(p_feature_list, p_color_histogram_feature, p_color_histogram_feature_weight);
  END si_set_feature;

  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_positional_color_feature ORDSYS.SI_PositionalColor,
                           p_positional_color_feature_weight DOUBLE PRECISION) IS
  BEGIN
    si_set_pstnl_clr_ftr(p_feature_list, p_positional_color_feature, p_positional_color_feature_weight);
  END si_set_feature;

  PROCEDURE si_set_feature(p_feature_list IN OUT NOCOPY ORDSYS.SI_FeatureList,
                           p_texture_feature ORDSYS.SI_Texture,
                           p_texture_feature_weight DOUBLE PRECISION) IS
  BEGIN
    si_set_texture_ftr(p_feature_list, p_texture_feature, p_texture_feature_weight);
  END si_set_feature;

  FUNCTION si_mk_ftr_list(p_average_color_feature         ORDSYS.SI_AverageColor,
                          p_average_color_feature_wght    DOUBLE PRECISION,
                          p_color_histogram_feature       ORDSYS.SI_ColorHistogram,
                          p_color_histogram_feature_wght  DOUBLE PRECISION,
                          p_positional_color_feature      ORDSYS.SI_PositionalColor,
                          p_positional_color_feature_wght DOUBLE PRECISION,
                          p_texture_feature               ORDSYS.SI_Texture,
                          p_texture_feature_wght          DOUBLE PRECISION) RETURN ORDSYS.SI_FeatureList IS
    l_liste ORDSYS.SI_FeatureList;
  BEGIN
    IF p_average_color_feature IS NULL AND p_color_histogram_feature IS NULL
       AND p_positional_color_feature IS NULL AND p_texture_feature IS NULL THEN
      ordx_fehler.aufruf('SI_MkFtrList: alle vier Merkmale sind NULL');
    END IF;
    l_liste := ordx_vorlage.liste;
    si_set_avg_clr_ftr(l_liste, p_average_color_feature, p_average_color_feature_wght);
    si_set_clr_hstgr_ftr(l_liste, p_color_histogram_feature, p_color_histogram_feature_wght);
    si_set_pstnl_clr_ftr(l_liste, p_positional_color_feature, p_positional_color_feature_wght);
    si_set_texture_ftr(l_liste, p_texture_feature, p_texture_feature_wght);
    RETURN l_liste;
  END si_mk_ftr_list;

  FUNCTION si_feature_list(p_average_color_feature         ORDSYS.SI_AverageColor,
                           p_average_color_feature_wght    DOUBLE PRECISION,
                           p_color_histogram_feature       ORDSYS.SI_ColorHistogram,
                           p_color_histogram_feature_wght  DOUBLE PRECISION,
                           p_positional_color_feature      ORDSYS.SI_PositionalColor,
                           p_positional_color_feature_wght DOUBLE PRECISION,
                           p_texture_feature               ORDSYS.SI_Texture,
                           p_texture_feature_wght          DOUBLE PRECISION) RETURN ORDSYS.SI_FeatureList IS
  BEGIN
    RETURN si_mk_ftr_list(p_average_color_feature, p_average_color_feature_wght,
                          p_color_histogram_feature, p_color_histogram_feature_wght,
                          p_positional_color_feature, p_positional_color_feature_wght,
                          p_texture_feature, p_texture_feature_wght);
  END si_feature_list;

  FUNCTION si_get_avg_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_AverageColor IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.AvgClrFtr_SI;
  END si_get_avg_clr_ftr;

  FUNCTION si_get_avg_clr_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.AvgClrFtrWght_SI;
  END si_get_avg_clr_ftr_w;

  FUNCTION si_get_clr_hstgr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.ClrHstgrFtr_SI;
  END si_get_clr_hstgr_ftr;

  FUNCTION si_get_clr_hstgr_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.ClrHstgrFtrWght_SI;
  END si_get_clr_hstgr_ftr_w;

  FUNCTION si_get_pstnl_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_PositionalColor IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.PstnlClrFtr_SI;
  END si_get_pstnl_clr_ftr;

  FUNCTION si_get_pstnl_clr_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.PstnlClrFtrWght_SI;
  END si_get_pstnl_clr_ftr_w;

  FUNCTION si_get_texture_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_Texture IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.TextureFtr_SI;
  END si_get_texture_ftr;

  FUNCTION si_get_texture_ftr_w(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    IF p_feature_list IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN p_feature_list.TextureFtrWght_SI;
  END si_get_texture_ftr_w;

  FUNCTION si_avg_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_AverageColor IS
  BEGIN
    RETURN si_get_avg_clr_ftr(p_feature_list);
  END si_avg_clr_ftr;

  FUNCTION si_avg_clr_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_get_avg_clr_ftr_w(p_feature_list);
  END si_avg_clr_ftr_wght;

  FUNCTION si_clr_hstgr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    RETURN si_get_clr_hstgr_ftr(p_feature_list);
  END si_clr_hstgr_ftr;

  FUNCTION si_clr_hstgr_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_get_clr_hstgr_ftr_w(p_feature_list);
  END si_clr_hstgr_ftr_wght;

  FUNCTION si_pstnl_clr_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_PositionalColor IS
  BEGIN
    RETURN si_get_pstnl_clr_ftr(p_feature_list);
  END si_pstnl_clr_ftr;

  FUNCTION si_pstnl_clr_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_get_pstnl_clr_ftr_w(p_feature_list);
  END si_pstnl_clr_ftr_wght;

  FUNCTION si_texture_ftr(p_feature_list ORDSYS.SI_FeatureList) RETURN ORDSYS.SI_Texture IS
  BEGIN
    RETURN si_get_texture_ftr(p_feature_list);
  END si_texture_ftr;

  FUNCTION si_texture_ftr_wght(p_feature_list ORDSYS.SI_FeatureList) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_get_texture_ftr_w(p_feature_list);
  END si_texture_ftr_wght;

  -- ----------------------------------------------------------------- Score

  FUNCTION si_score_by_avg_clr(p_feature ORDSYS.SI_AverageColor, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION IS
    l_gesucht VARCHAR2(4000) := text_von(p_feature, 'SI_ScoreByAvgClr');
  BEGIN
    IF l_gesucht IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN scores(l_gesucht || '|||', bildtext(p_image, FALSE, 'SI_ScoreByAvgClr'))(1);
  END si_score_by_avg_clr;

  FUNCTION si_score_by_clr_hstgr(p_feature ORDSYS.SI_ColorHistogram, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION IS
    l_gesucht VARCHAR2(4000) := text_von(p_feature, 'SI_ScoreByClrHstgr');
  BEGIN
    IF l_gesucht IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN scores('|' || l_gesucht || '||', bildtext(p_image, FALSE, 'SI_ScoreByClrHstgr'))(2);
  END si_score_by_clr_hstgr;

  FUNCTION si_score_by_pstnl_clr(p_feature ORDSYS.SI_PositionalColor, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION IS
    l_gesucht VARCHAR2(4000) := text_von(p_feature, 'SI_ScoreByPstnlClr');
  BEGIN
    IF l_gesucht IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN scores('||' || l_gesucht || '|', bildtext(p_image, FALSE, 'SI_ScoreByPstnlClr'))(3);
  END si_score_by_pstnl_clr;

  FUNCTION si_score_by_texture(p_feature ORDSYS.SI_Texture, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION IS
    l_gesucht VARCHAR2(4000) := text_von(p_feature, 'SI_ScoreByTexture');
  BEGIN
    IF l_gesucht IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN scores('|||' || l_gesucht, bildtext(p_image, FALSE, 'SI_ScoreByTexture'))(4);
  END si_score_by_texture;

  FUNCTION si_score_by_ftr_list(p_feature_list ORDSYS.SI_FeatureList, p_image ORDSYS.SI_StillImage)
    RETURN DOUBLE PRECISION IS
    c_wo      CONSTANT VARCHAR2(30) := 'SI_ScoreByFtrList';
    l_gesucht VARCHAR2(4000);
    l_gewicht t_scores;
    l_s       t_scores;
    l_summe   NUMBER := 0;
    l_teiler  NUMBER := 0;
  BEGIN
    IF p_feature_list IS NULL OR p_image IS NULL THEN
      RETURN NULL;
    END IF;
    l_gewicht(1) := NVL(p_feature_list.AvgClrFtrWght_SI, 0);
    l_gewicht(2) := NVL(p_feature_list.ClrHstgrFtrWght_SI, 0);
    l_gewicht(3) := NVL(p_feature_list.PstnlClrFtrWght_SI, 0);
    l_gewicht(4) := NVL(p_feature_list.TextureFtrWght_SI, 0);
    -- was kein Gewicht hat, muss auch nicht verglichen werden
    l_gesucht := CASE WHEN l_gewicht(1) > 0 THEN text_von(p_feature_list.AvgClrFtr_SI, c_wo) END || '|'
              || CASE WHEN l_gewicht(2) > 0 THEN text_von(p_feature_list.ClrHstgrFtr_SI, c_wo) END || '|'
              || CASE WHEN l_gewicht(3) > 0 THEN text_von(p_feature_list.PstnlClrFtr_SI, c_wo) END || '|'
              || CASE WHEN l_gewicht(4) > 0 THEN text_von(p_feature_list.TextureFtr_SI, c_wo) END;
    IF l_gesucht = '|||' THEN
      RETURN NULL;
    END IF;
    l_s := scores(l_gesucht, bildtext(p_image, FALSE, c_wo));
    FOR i IN 1 .. 4 LOOP
      IF l_s(i) IS NOT NULL THEN
        l_summe  := l_summe + l_gewicht(i) * l_s(i);
        l_teiler := l_teiler + l_gewicht(i);
      END IF;
    END LOOP;
    RETURN CASE WHEN l_teiler > 0 THEN ROUND(l_summe / l_teiler, 4) END;
  END si_score_by_ftr_list;

  FUNCTION si_score(p_feature ORDSYS.SI_AverageColor, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_score_by_avg_clr(p_feature, p_image);
  END si_score;

  FUNCTION si_score(p_feature ORDSYS.SI_ColorHistogram, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_score_by_clr_hstgr(p_feature, p_image);
  END si_score;

  FUNCTION si_score(p_feature ORDSYS.SI_PositionalColor, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_score_by_pstnl_clr(p_feature, p_image);
  END si_score;

  FUNCTION si_score(p_feature ORDSYS.SI_Texture, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_score_by_texture(p_feature, p_image);
  END si_score;

  FUNCTION si_score(p_feature ORDSYS.SI_FeatureList, p_image ORDSYS.SI_StillImage) RETURN DOUBLE PRECISION IS
  BEGIN
    RETURN si_score_by_ftr_list(p_feature, p_image);
  END si_score;

  -- ---------------------------------------------------------------- Eigene

  FUNCTION merkmalsbild_aus(p_json VARCHAR2) RETURN ORDSYS.SI_StillImage IS
    l_bild ORDSYS.SI_StillImage;
  BEGIN
    ordx_fehler.pruefen(p_json);
    l_bild := aus_ergebnis(NULL, p_json);
    merkmale_speichern(l_bild, p_json);
    RETURN l_bild;
  END merkmalsbild_aus;

  FUNCTION merkmalsbild(p_image BLOB) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN merkmalsbild_aus(ordx_format.merkmale(p_image, NULL));
  END merkmalsbild;

  FUNCTION merkmalsbild(p_image BFILE) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    RETURN merkmalsbild_aus(ordx_format.merkmale(p_image, NULL));
  END merkmalsbild;

  FUNCTION merkmalsbild(p_image ORDSYS.ORDImage) RETURN ORDSYS.SI_StillImage IS
  BEGIN
    IF p_image IS NULL OR p_image.source IS NULL THEN
      ordx_fehler.aufruf('merkmalsbild: Bild oder Quelle ist NULL');
    END IF;
    RETURN merkmalsbild_aus(ordx_format.merkmale(p_image.source));
  END merkmalsbild;

  FUNCTION merkmalstext(p_image ORDSYS.SI_StillImage) RETURN VARCHAR2 IS
  BEGIN
    RETURN bildtext(p_image, FALSE, 'merkmalstext');
  END merkmalstext;

  PROCEDURE vergleichen(p_gesucht ORDSYS.SI_StillImage, p_bild ORDSYS.SI_StillImage,
                        p_farbe OUT NUMBER, p_histogramm OUT NUMBER,
                        p_position OUT NUMBER, p_textur OUT NUMBER) IS
    l_s t_scores;
  BEGIN
    l_s := scores(bildtext(p_gesucht, FALSE, 'vergleichen'), bildtext(p_bild, FALSE, 'vergleichen'));
    p_farbe      := l_s(1);
    p_histogramm := l_s(2);
    p_position   := l_s(3);
    p_textur     := l_s(4);
  END vergleichen;

END ordx_si;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
