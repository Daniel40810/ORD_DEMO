# Stufe 0b – Inventar und Funktionstest (als SYS)

Lauf vom 20.12.2026, 01:43 · SQL*Plus 21.3 · `SYS@PDBORCL` (SYSDBA) · Rohausgabe: [stufe0b_lauf_sys.txt](stufe0b_lauf_sys.txt)

## Kernaussagen

1. **Weg A ist bestätigt.** ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc und SI_StillImage lassen sich über den Attribut-Konstruktor anlegen; Attribute lassen sich setzen und lesen, einschließlich des BLOBs in ORDSource. ORDX braucht keine eigenen Typen.
2. **Zu den Methoden gibt es noch keine Aussage.** Jeder Methodenaufruf endet mit ORA-06598. Die ORDSYS-Methoden laufen mit den Rechten des Aufrufers (Invoker Rights). Ruft SYS sie auf, bräuchte ORDSYS das Recht INHERIT PRIVILEGES auf SYS. Das ist bewusst nicht vergeben, und wir vergeben es auch nicht. Der Funktionstest muss als normaler Benutzer laufen → Stufe 0c.
3. **Die OJVM ist bereit:** JDK 1.8.0_301, `java.awt.headless = true`; ImageIO, Graphics2D, BufferedImage, Java Sound und der XML-Parser sind vorhanden.
4. **Rechte:** PUBLIC hat EXECUTE auf alle 446 Typen, 17 Packages, 32 Funktionen und 7 Prozeduren sowie READ auf die 5 Views. ORDX und ORD_DEMO brauchen keine zusätzlichen Rechte an ORDSYS.
5. **Benutzer:** ORDX ist frei. **ORD_DEMO existiert bereits** (OPEN, nicht Oracle-maintained, Tablespace USERS).
6. **Native Bibliothek:** ORDIMLIBS zeigt auf `$ORACLE_HOME\bin\oraordim.dll`. Ob dahinter noch Bildverarbeitung arbeitet, zeigt Stufe 0c.
7. **Parameter:** `compatible` 21.0.0 (nativer JSON-Typ verfügbar), `db_securefile` PREFERRED (neue LOBs werden SecureFiles), Zeichensatz AL32UTF8, `java_pool_size` 0 (automatisch verwaltet).

## Funktionstest

| Ergebnis | Tests |
|---|---|
| OK | Container: ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc, SI_StillImage; OJVM-Eigenschaften `java.version`, `java.awt.headless` |
| ORA-06598 | alle Methoden und Paketaufrufe (Invoker Rights unter SYS, s. o.) |
| PLS-00306 | `ORDDoc.setProperties(ctx)`: der zweite Parameter `set_comments` hat keinen Default → im Skript korrigiert |

Weitere Korrekturen für den nächsten Lauf:

- Die SQL/MM-Views (`SI_IMAGE_FORMATS`, `SI_VALUES` …) haben keine Public-Synonyme; Zugriff nur mit Präfix `ORDSYS.` (ORA-00942 ohne Präfix).
- Der Test „SI_Color Container + SI_RGBColor()“ war gekoppelt; Konstruktor und Methode werden jetzt getrennt geprüft.
- Die SQL/MM-Merkmale werden jetzt auf einem SI_StillImage-Container geprüft, unabhängig vom Konstruktor `SI_StillImage(BLOB)`.

## Typen im Überblick

| Typ | Attribute | Methoden |
|---|---:|---:|
| ORDSource | 6 | 27 |
| ORDImage | 8 | 65 |
| ORDAudio | 11 | 72 |
| ORDVideo | 14 | 77 |
| ORDDoc | 5 | 40 |
| SI_StillImage | 14 | 15 |
| SI_FeatureList | 8 | 14 |
| SI_ColorHistogram | 2 | 5 |
| SI_AverageColor | 1 | 3 |
| SI_PositionalColor | 1 | 2 |
| SI_Texture | 1 | 2 |
| SI_Color | 3 | 1 |

Von den 446 Typen gehören 11 zur ORD*-Familie und 7 zu SI_*; die übrigen 428 sind Hilfstypen (z. B. `COLORSLIST`, `TEXTUREENCODING`) und vermutlich größtenteils das DICOM-Modell. Für ORD_DEMO sind sie ohne Belang.

Alle 15 Typ-Bodies stammen vom 28.09.2021 (Auslieferung 21.3).

## Attributaufbau (Grundlage für Stufe 1)

```
ORDSource      localData BLOB, srcType VARCHAR2(4000), srcLocation VARCHAR2(4000),
               srcName VARCHAR2(4000), updateTime DATE, local NUMBER

ORDImage       source ORDSource, height INTEGER, width INTEGER, contentLength INTEGER,
               fileFormat VARCHAR2(4000), contentFormat VARCHAR2(4000),
               compressionFormat VARCHAR2(4000), mimeType VARCHAR2(4000)

ORDAudio       description VARCHAR2(4000), source ORDSource, format VARCHAR2(31),
               mimeType VARCHAR2(4000), comments CLOB, encoding VARCHAR2(256),
               numberOfChannels INTEGER, samplingRate INTEGER, sampleSize INTEGER,
               compressionType VARCHAR2(4000), audioDuration INTEGER

ORDVideo       description VARCHAR2(4000), source ORDSource, format VARCHAR2(31),
               mimeType VARCHAR2(4000), comments CLOB, width INTEGER, height INTEGER,
               frameResolution INTEGER, frameRate INTEGER, videoDuration INTEGER,
               numberOfFrames INTEGER, compressionType VARCHAR2(4000),
               numberOfColors INTEGER, bitRate INTEGER

ORDDoc         source ORDSource, format VARCHAR2(80), mimeType VARCHAR2(80),
               contentLength INTEGER, comments CLOB

SI_StillImage  content_SI ORDSource, contentLength_SI INTEGER, format_SI VARCHAR2(4000),
               height_SI INTEGER, width_SI INTEGER, mimeType_ora VARCHAR2(4000),
               contentFormat_ora VARCHAR2(4000), compressionFormat_ora VARCHAR2(4000),
               retainFeatures_SI INTEGER, averageColorSpec_ora SI_Color,
               colorsList_ora COLORSLIST, frequenciesList_ora COLORFREQUENCIESLIST,
               colorPositions_ora COLORPOSITIONS, textureEncoding_ora TEXTUREENCODING

SI_Color       redValue INTEGER, greenValue INTEGER, blueValue INTEGER
SI_FeatureList je Merkmal (AverageColor, ColorHistogram, PositionalColor, Texture)
               ein Objekt + Gewicht DOUBLE PRECISION
```

Auffällig: Bei ORDDoc sind `format` und `mimeType` nur VARCHAR2(80) lang, bei den anderen Typen 4000 bzw. 31 (`format` bei Audio und Video).

## Nächster Schritt

Stufe 0c: derselbe Funktionstest als normaler Benutzer, dazu Rechte und Inhalt des vorhandenen Schemas ORD_DEMO und das SQL/MM-Informationsschema → `install/00_pruefung/10_pruefung_benutzer.sql`.
