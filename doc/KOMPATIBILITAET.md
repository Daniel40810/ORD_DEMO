# Kompatibilitätsmatrix ORDSYS ↔ ORDX

Was bietet Oracle Multimedia auf 21c noch, und was übernimmt ORDX?
Stand: 20.12.2026, nach Stufe 1. Wird mit jeder Stufe fortgeschrieben; in Stufe 9 erzeugt ein Selbsttest-Paket diese Tabelle automatisch.

Legende: ✅ läuft · ❌ wirft `User-Defined Exception` · ◻ noch nicht geprüft

## API

| Bereich | Oracle 21c | ORDX-Ersatz | Stufe |
|---|:---:|---|:---:|
| Typen als Datencontainer (Attribut-Konstruktor, Attribute lesen/schreiben) | ✅ | wird direkt genutzt | 1 |
| Ablage in Tabellen (Objektspalten, LOB im ORDSource, SecureFile) | ✅ | wird direkt genutzt (Selbsttest Stufe 1) | 1 |
| Konstruktoren mit Logik (`ORDImage()`, `ORDImage(BLOB)`, `init()` …) | ❌ | Fabrikfunktionen, die Container anlegen | 3 |
| Lesemethoden (`getMimeType`, `getWidth`, `isLocal`, `getContent` …) | ❌ | Attribute direkt lesen; Komfortfunktionen in ORDX | 3 |
| `setProperties`, `checkProperties` (Bild, Audio, Video, Dokument) | ❌ | Formaterkennung + Eigenschaften | 3 |
| Lesen über BFILE und Directory `ORD_DEMO_MEDIEN` (Datenbankfunktion, nicht ORDSYS) | ✅ | Grundlage für FILE-Quellen | 1 |
| `import`, `importFrom`, `export` (FILE-Quellen) | ◻ | Laden über BFILE/DIRECTORY | 4 |
| Relationale Pakete `ORD_IMAGE`, `ORD_AUDIO`, `ORD_VIDEO`, `ORD_DOC` | ❌ | relationale ORDX-Pakete auf BLOBs | 4 |
| `process`, `processCopy` | ❌ | Process-Sprache (Teilmenge) | 5 |
| `applyWatermark` | ❌ | Wasserzeichen (Text und Bild) | 5 |
| `SI_StillImage(BLOB)`, `SI_MkStillImage1/2`, `SI_MkRGBClr` | ❌ | Fabrikfunktionen | 6 |
| Merkmale `SI_AverageColor`, `SI_ColorHistogram`, `SI_PositionalColor`, `SI_Texture` | ❌ | Merkmalsberechnung in Java | 6 |
| Thumbnails `SI_GetThmbnl`, `SI_GetSizedThmbnl` | ❌ / ◻ | Thumbnail-Erzeugung | 5 |
| Ähnlichkeit `SI_ScoreBy*` | ◻ | Ähnlichkeitsmaße | 6 |
| `getMetadata`, `putMetadata` (EXIF, IPTC, XMP) | ❌ | Metadaten lesen; Schreiben offen | 7 |
| SQL/MM-Informationsschema (`SI_VALUES`, Formate, Wandlungen, Merkmale, Thumbnail-Formate) | ✅ | als Katalog genutzt | 3 |
| OJVM: JDK 1.8.0_301, headless, ImageIO, Java Sound, XML | ✅ | Grundlage der Engine | 3 |

## Bildformate (Vorschlag für Stufe 3)

Oracle führt 17 Formate. Java 8 liest von sich aus BMP, GIF, JPEG, PNG und WBMP; alles andere muss ORDX selbst lesen.

| Format | Oracle | ORDX-Vorschlag | Weg |
|---|:---:|:---:|---|
| JFIF (JPEG) | ✅ Katalog | ✅ | ImageIO |
| PNGF | ✅ Katalog | ✅ | ImageIO |
| GIFF | ✅ Katalog | ✅ | ImageIO |
| BMPF | ✅ Katalog | ✅ | ImageIO |
| WBMP | ✅ Katalog | ✅ | ImageIO |
| TIFF | ✅ Katalog | ✅ | eigener Leser (Baseline) |
| PBMF, PGMF, PPMF, PNMF (Netpbm) | ✅ Katalog | ✅ | eigener Leser, sehr einfach |
| TGAF | ✅ Katalog | ✅ | eigener Leser |
| RASF (Sun Raster) | ✅ Katalog | ✅ | eigener Leser |
| PCXF | ✅ Katalog | ◻ | eigener Leser, optional |
| RPIX (Oracle Raw Pixel) | ✅ Katalog | ◻ | optional, Oracles eigenes Rohformat |
| CALS, FPIX, PICT | ✅ Katalog | – | nicht vorgesehen |

## Audioformate (Vorschlag für Stufe 3)

Java Sound steckt auch in der OJVM, liest aber keine Metadaten und scheitert an spezifikationstreuen AIFF-Dateien mit ungerade langen Blöcken (siehe [stufe2b.md](pruefung/stufe2b.md)). ORDX liest Kopf und Metadaten deshalb selbst; Java Sound bleibt für die Wiedergabe in ORD_Studio.

| Format (`ORDAudio.format`) | Prüffälle im Archiv | ORDX-Vorschlag | Weg |
|---|:---:|:---:|---|
| WAVE (RIFF) | 6 – PCM 16 und 8 Bit | ✅ | eigener Leser: `fmt`, `LIST/INFO` (ISO-8859-1), `data` |
| AUFF (Sun/NeXT) | 4 – PCM 16 Bit, µ-law | ✅ | eigener Leser: Kopf, Anmerkung (UTF-8) |
| AIFF | 4 – PCM 16 Bit | ✅ | eigener Leser: `COMM` (80-Bit-Abtastrate), Textblöcke, `SSND`, Füllbytes |
| AIFC, MP3, MP4 | – | – | nicht vorgesehen |

## Videoformate (Vorschlag für Stufe 3)

Java kennt von sich aus kein Videoformat. ORDX liest die Container selbst (Kopf, Ströme, Bildzahl, Dauer, Metadaten); Einzelbilder aus Motion-JPEG lassen sich mit ImageIO dekodieren, DIB-Bilder direkt.

| Format (`ORDVideo.format`) | Kompression | Prüffälle im Archiv | ORDX-Vorschlag | Weg |
|---|---|:---:|:---:|---|
| AVI | `MJPG` (Motion-JPEG) | 3, davon 2 mit PCM-Ton | ✅ | eigener Leser: `avih`, `strh`/`strf`, `LIST/INFO`, `movi`, `idx1` |
| AVI | `DIB ` (unkomprimiert, 24 Bit) | 1 | ✅ | wie oben; Zeilen von unten, auf 4 Byte aufgefüllt |
| MOOV (QuickTime) | `jpeg` (Photo-JPEG) | 2 | ✅ | eigener Atom-Leser: `mvhd`, `tkhd`, `mdhd`, `stsd`, `stts`, `stsz`, `stco`, `udta` (Ort nach ISO 6709) |
| MPEG, MP4 (H.264), ASF, RealMedia | – | – | – | nicht vorgesehen |

## Dokumente (Vorschlag für Stufe 3)

ORDDoc nimmt beliebige Inhalte auf. ORDX erkennt das Format am Inhalt, den Zeichensatz bei Text an BOM, Deklaration oder Bytemuster, und zieht für den Volltext (Stufe 7) den sichtbaren Text heraus.

| Format | Prüffälle | Erkennung | Text für den Volltext |
|---|:---:|---|---|
| TXT, CSV | 3 | kein Magic; Text-Heuristik, BOM | direkt, Zeichensatz beachten |
| HTML | 2 | `<!DOCTYPE html` bzw. `<HTML`; `meta charset` | Tags entfernen, Entitäten auflösen |
| RTF | 1 | `{\rtf1` | Steuerwörter entfernen, `\'xx` nach `ansicpg` |
| XML, GPX | 2 | `<?xml`, Wurzelelement | Textknoten; GPX zusätzlich als Linie (Stufe 7) |
| PDF | 2 | `%PDF-` am Anfang | Textoperatoren der Seiten (unkomprimiert), Infoverzeichnis, XMP |
