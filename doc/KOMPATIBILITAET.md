# Kompatibilitätsmatrix ORDSYS ↔ ORDX

Was bietet Oracle Multimedia auf 21c noch, und was übernimmt ORDX?
Stand: 20.12.2026, nach Stufe 3b (Datenbank: 1. Lauf 152 von 153, behoben, 2. Lauf steht aus). Wird mit jeder Stufe fortgeschrieben; in Stufe 9 erzeugt ein Selbsttest-Paket diese Tabelle automatisch.

Legende: ✅ läuft · ❌ wirft `User-Defined Exception` · ◻ noch nicht geprüft

## API

| Bereich | Oracle 21c | ORDX-Ersatz | Stufe |
|---|:---:|---|:---:|
| Typen als Datencontainer (Attribut-Konstruktor, Attribute lesen/schreiben) | ✅ | wird direkt genutzt | 1 |
| Ablage in Tabellen (Objektspalten, LOB im ORDSource, SecureFile) | ✅ | wird direkt genutzt (Selbsttest Stufe 1) | 1 |
| Konstruktoren mit Logik (`ORDImage()`, `ORDImage(BLOB)`, `init()` …) | ❌ | ORDSource: `ordx_source.init`, `aus_blob` ✅ (3a) · Bild: `ordx_image.init`, `init(src_type, …, p_set_properties)`, `aus_blob` (3b) · Ton/Film/Dokument folgen | 3a / 3b / 3c |
| Lesemethoden (`getMimeType`, `getWidth`, `isLocal`, `getContent` …) | ❌ | ORDSource: `ordx_source.is_local`, `get_source_name`, `get_content_length` … ✅ (3a) · Bild: `ordx_image.get_height`, `get_width`, `get_file_format` … (3b) · übrige in den Typ-Paketen | 3a / 3b / 3c |
| `setProperties`, `checkProperties` (Bild, Audio, Video, Dokument) | ❌ | Formaterkennung `ordx_format.erkennen` ✅ (3a, Manifest-Abgleich 87/87 in der DB) · Bild: `ordx_image.set_properties`, `check_properties` (3b, 12 Formate, Prüflauf 107/107) · Ton/Film/Dokument folgen | 3a / 3b / 3c |
| `setProperties(description)` für Fremdbilder (Rohpixel ohne Kopf) | ❌ | nicht vorgesehen bis Stufe 9 | – |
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
| SQL/MM-Informationsschema (`SI_VALUES`, Formate, Wandlungen, Merkmale, Thumbnail-Formate) | ✅ | als Katalog genutzt: Sicht `ORDX_FORMATE` gleicht die Bildformate ab | 3a |
| OJVM: JDK 1.8.0_301, headless, ImageIO, Java Sound, XML | ✅ | Grundlage der Engine; Rauchtest 3a: ImageIO lesen/schreiben, Graphics2D, Java Sound, BLOB/BFILE, Java 8 ohne Default-Methoden | 3a |
| Java-Klassen mit Aufruferrechten (`AUTHID CURRENT_USER`) | – | Einstiegsklasse über öffentliches Synonym sichtbar (sonst ORA-29540) | 3a |
| Prüfsumme | – | `ordx_source.pruefsumme` über `DBMS_CRYPTO` (SHA-256); Java-SHA-256 in der OJVM zu langsam | 3a |
| Pixel-Prüfsumme (dekodierte Pixel, unabhängig von Kompression und Kodierer) | – | `ordx_image.pruefen`, `ordx_format.analysieren(…, 'tiefe=voll')`: Java schreibt RGBA in einen BLOB, `DBMS_CRYPTO` rechnet | 3b |

## ORDX-API (Stand 3b)

| Paket | Ersetzt | Inhalt |
|---|---|---|
| `ORDX_INFO` | – | Version (PL/SQL und Java), Stufe, Teilstufe, JDK |
| `ORDX_SOURCE` | Methoden von `ORDSource` | `init`, `init(src_type, src_location, src_name)`, `aus_blob`, `is_local`, `get_local_content`, `get_source_type`, `get_source_location`, `get_source_name`, `get_source_information`, `get_update_time`, `get_bfile`, `get_content_length`, `set_local`, `clear_local`, `set_source_information`, `set_update_time` · neu: `quellart`, `pruefsumme` |
| `ORDX_FORMAT` | Formaterkennung von `setProperties` | `erkennen`, `analysieren` (mit Optionen), `pruefen`, `letztes_ergebnis` – für BLOB, BFILE und ORDSource; Ergebnis als JSON, wirft nie. Ab 3b mit Bildeigenschaften und, bei `tiefe=voll`, Pixel-Prüfsumme |
| `ORDX_IMAGE` | Methoden von `ORDImage` | `init`, `init(src_type, src_location, src_name, p_set_properties)`, `aus_blob`, `set_properties` (auch ohne Ausnahme mit `p_ergebnis`), `check_properties`, `check_properties_nr` (für SQL), `get_height`, `get_width`, `get_content_length`, `get_file_format`, `get_content_format`, `get_compression_format`, `get_mime_type`, `get_content`, `get_bfile`, `get_source`, `get_source_type`, `get_source_location`, `get_source_name`, `get_update_time`, `is_local`, `set_mime_type`, `set_source`, `set_local`, `clear_local`, `set_update_time`, `delete_content` · neu: `pruefen` (volle Prüfung mit Pixel-Prüfsumme) |
| `ORDX_FEHLER` | Ausnahmen von `ORDImageExceptions` … | ORA-20701 leer · 20702 unbekannt · 20703 falsche Art · 20704 beschädigt · 20705 Quelle · 20706 nicht unterstützt · 20707 Aufruf · 20709 Engine; `pruefen(ergebnis)` löst aus |
| Sicht `ORDX_FORMATE` | `SI_IMAGE_FORMATS` | 24 Formate der Engine mit Abgleich gegen den SQL/MM-Katalog |

Intern (ohne Recht für Anwendungen): `ORDX_ENGINE` (Aufrufe der Java-Engine), `ORDX_INTERN` (SHA-256 über `DBMS_CRYPTO`).

## Bildformate (Stand 3b)

Oracle führt 17 Formate. ORDX liest 12 davon mit eigenem Strukturleser (Kopf, Blockfolge, Endmarke, Prüfsumme); dekodiert wird mit ImageIO oder einem eigenen Dekoder. Prüffälle: Archivbilder (B), Prüfbilder (P, `media/varianten/`), Fehlerfälle (F).

| Format | Oracle | ORDX | Dekoder | Varianten mit Prüffall |
|---|:---:|:---:|---|---|
| JFIF (JPEG) | ✅ Katalog | ✅ 3b | ImageIO | Baseline mit EXIF/GPS/XMP (B), progressiv, Graustufen (P), ohne EOI (F02) |
| PNGF | ✅ Katalog | ✅ 3b | ImageIO; tRNS selbst | RGB mit XMP (B), Zeilensprung, 16 Bit, Palette + tRNS, RGBA (P), falsche CRC (F05) |
| GIFF | ✅ Katalog | ✅ 3b | ImageIO | mit Zeilensprung, animiert (B), transparent ohne Zeilensprung (P), nur Kopf (F11) |
| BMPF | ✅ Katalog | ✅ 3b | ImageIO | 24 Bit (B), 8-Bit-Palette, RLE8, von oben nach unten (P), falsche Höhe (F12) |
| WBMP | ✅ Katalog | ✅ 3b | eigener | P17 |
| TIFF | ✅ Katalog | ✅ 3b | eigener: ohne Kompression, PackBits, LZW (+ Prädiktor), Deflate | RGB, PackBits, Graustufen (B), LZW mit Prädiktor, mehrseitig mit EXIF/GPS/XMP, 16 Bit (P); CCITT, JPEG, Kacheln, CMYK nur Eigenschaften |
| PBMF, PGMF, PPMF, PNMF (Netpbm) | ✅ Katalog | ✅ 3b | eigener | binär (B), Text P1–P3 (P), mehrere Bilder |
| TGAF | ✅ Katalog | ✅ 3b | eigener | roh, RLE (B), Graustufen ohne Fußzeile, Farbtabelle RLE (P) |
| RASF (Sun Raster) | ✅ Katalog | ✅ 3b | eigener | roh, RLE (B), Farbtabelle (P) |
| PCXF | ✅ Katalog | ◻ | – | erkannt, nicht unterstützt (ORDX-0103) |
| RPIX (Oracle Raw Pixel) | ✅ Katalog | ◻ | – | optional, Oracles eigenes Rohformat |
| CALS, FPIX, PICT | ✅ Katalog | – | – | nicht vorgesehen |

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
