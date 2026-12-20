# Stufe 0c – Funktionstest als normaler Benutzer

Lauf vom 20.12.2026, 01:51 · SQL*Plus 21.3 · `ORD_DEMO@PDBORCL` · Rohausgabe: [stufe0c_lauf.txt](stufe0c_lauf.txt)

## Kernaussagen

1. **Die ORDSYS-Logik ist vollständig abgeschaltet.** Alle 34 Methoden- und Paketaufrufe enden mit `User-Defined Exception` – auch triviale Lesemethoden wie `getMimeType()` oder `isLocal()` und reine Hilfsfunktionen wie `SI_MkRGBClr`. Die Bodies sind offenbar Platzhalter, die sofort eine Exception werfen; die native Bibliothek `oraordim.dll` wird vermutlich gar nicht erst erreicht.
2. **Die Container funktionieren auch als normaler Benutzer:** ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc, SI_StillImage und SI_Color (9 von 9 Container-Tests OK).
3. **Das SQL/MM-Informationsschema ist intakt und lesbar** – ein fertiger Formatkatalog (siehe unten).
4. **INHERIT PRIVILEGES** auf ORD_DEMO ist an PUBLIC vergeben (Standard). Die ORA-06598 aus Stufe 0b lag also nur an SYS.
5. **Schema ORD_DEMO ist leer**, hat aber sehr weite Rechte und Kontingente (siehe unten).

Folge für das Konzept: Weg A bleibt – ORDSYS liefert die Typen, **jede** Logik kommt aus ORDX. Auch Lesemethoden müssen ersetzt werden; im Zweifel werden die Attribute direkt gelesen.

## Funktionstest

| Bereich | OK | Fehler | Bemerkung |
|---|---:|---:|---|
| QUELLE | 1 | 1 | Container OK, `isLocal()` wirft |
| BILD | 1 | 15 | Container OK, alle Konstruktoren mit Logik und alle Methoden werfen |
| BILD-REL | 0 | 2 | `ORD_IMAGE.getProperties`, `processCopy` werfen |
| SQL/MM | 2 | 10 | Container SI_StillImage und SI_Color OK, Merkmale, Thumbnail, `SI_Mk*` werfen |
| AUDIO | 1 | 3 | Container OK |
| VIDEO | 1 | 2 | Container OK |
| DOK | 1 | 2 | Container OK; `setProperties(ctx, FALSE)` hat jetzt die richtige Signatur und wirft |
| OJVM | 2 | 0 | `java.version` 1.8.0_301, `java.awt.headless` true |
| **Summe** | **9** | **34** | 43 Tests |

## SQL/MM-Informationsschema

| View | Inhalt |
|---|---|
| `SI_VALUES` | 8 Kennzahlen: MaxContentLength 4 000 000 000, MaxFeatureNameLength 255, MaxFormatLength 4000, MaxHistogramLength 100, MaxRGBColor 255, MaxTextureLength 5, NumberSections 9, MaxValueLength 4000 |
| `SI_IMAGE_FORMATS` | 17 Formate: BMPF, CALS, FPIX, GIFF, JFIF, PBMF, PCXF, PGMF, PICT, PNGF, PNMF, PPMF, RPIX, RASF, TGAF, TIFF, WBMP |
| `SI_IMAGE_FORMAT_CONVERSIONS` | Wandlungen zwischen diesen Formaten |
| `SI_IMAGE_FORMAT_FEATURES` | 68 Zeilen: alle 17 Formate × 4 Merkmale (AverageColor, ColorHistogram, PositionalColor, Texture) |
| `SI_THUMBNAIL_FORMATS` | 15 Formate (alle außer FPIX und PCXF) |

Die Views beschreiben, was Oracle Multimedia einmal konnte – nicht, was heute läuft. ORDX nutzt sie als Katalog und ergänzt, was es selbst unterstützt (siehe [../KOMPATIBILITAET.md](../KOMPATIBILITAET.md)).

## Der vorhandene Benutzer ORD_DEMO

- **Objekte:** keine – das Schema ist leer.
- **Rolle:** DB_CONNECT
- **Systemrechte (20):** u. a. CREATE TABLE, CREATE TYPE, CREATE PROCEDURE, CREATE TRIGGER, CREATE SEQUENCE, CREATE VIEW – aber auch weitreichende wie **CREATE USER**, **CREATE ANY SEQUENCE**, **ALTER ANY SEQUENCE**, **ALTER ANY MATERIALIZED VIEW**, **CREATE DATABASE LINK**, **MANAGE SCHEDULER**, **SET CONTAINER**
- **Kontingente:** unbegrenzt auf USERS, **SYSTEM** und **SYSAUX**

Für ein Beispielschema ist das deutlich mehr als nötig; Entscheidung dazu in Stufe 1.
