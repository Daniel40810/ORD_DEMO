-- ===========================================================================
-- ORD_DEMO - Stufe 0 / Teil 4: SQL/MM-Informationsschema (Still Image)
-- Welche Bildformate, Konvertierungen, Merkmale und Thumbnail-Formate
-- meldet ORDSYS? Nur lesend; PUBLIC hat READ auf diese Views.
-- Laeuft als SYS und als normaler Benutzer.
-- ===========================================================================

PROMPT
PROMPT === 4.1 SI_VALUES (Grenzwerte und Kennzahlen) ===
SELECT * FROM ORDSYS.SI_VALUES;

PROMPT
PROMPT === 4.2 SI_IMAGE_FORMATS (unterstuetzte Bildformate) ===
SELECT * FROM ORDSYS.SI_IMAGE_FORMATS;

PROMPT
PROMPT === 4.3 SI_IMAGE_FORMAT_CONVERSIONS (moegliche Formatwandlungen) ===
SELECT * FROM ORDSYS.SI_IMAGE_FORMAT_CONVERSIONS;

PROMPT
PROMPT === 4.4 SI_IMAGE_FORMAT_FEATURES (Merkmale je Format) ===
SELECT * FROM ORDSYS.SI_IMAGE_FORMAT_FEATURES;

PROMPT
PROMPT === 4.5 SI_THUMBNAIL_FORMATS (Thumbnail-Formate) ===
SELECT * FROM ORDSYS.SI_THUMBNAIL_FORMATS;
