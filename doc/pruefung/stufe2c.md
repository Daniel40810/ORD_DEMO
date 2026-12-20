# Stufe 2c – Medien-Generator: Video, Dokumente, Fehlerfälle

Stand 20.12.2026. Getestet im Arbeitsbereich von Claude (OpenJDK 21, kompiliert mit `--release 8`). Unabhängig geprüft mit FFmpeg/ffprobe 6.1, poppler (pdfinfo, pdftotext), qpdf, xmllint, pandoc, `file`, Pillow, Java ImageIO und Java Sound.

## Ergebnis

- **87 Medien, 41,0 MB**, Laufzeit rund 7 s: 42 Bilder, 15 Klänge, 6 Filme, 10 Dokumente, 14 Fehlerfälle
- **Filme 6/6:** Container, Codec, Größe, Bildrate, Bildzahl, Dauer, Tonspur und Titel wie im Manifest; alle Bilder dekodieren ohne Fehler. Beim unkomprimierten Film stimmt das erste Einzelbild, selbst aus dem AVI gelesen, Pixel für Pixel mit FFmpeg überein (Zeilen von unten, Auffüllung auf 4 Byte).
- **Dokumente 10/10:** Format (laut `file`), Zeichensatz, BOM, Zeilenende, Seitenzahl, Wohlgeformtheit (XML, GPX), `qpdf --check` ohne Befund; alle Suchbegriffe im herausgezogenen Text gefunden.
- **Fehlerfälle 14/14:** jede Datei zeigt genau den Fehler, den das Manifest beschreibt.
- **Bilder und Klänge:** Bilder byte-gleich zu 2a; Klänge mit unveränderten Abtastwerten (siehe Nachtrag in [stufe2b.md](stufe2b.md)).
- **Reproduzierbar:** zwei Läufe byte-gleich, ein Lauf nur im Interpreter (`-Xint`) ebenfalls.
- Einzelbilder aller Filme und beide PDFs durchgesehen; nachgebessert: Schaumlinien liefen über die Dünen (jetzt nur über Wasser), der auslaufende Kutter fuhr zu dicht vor den anderen Kuttern.

## Filme

| ID | Titel | Format | Größe | B/s | Bilder | Ton | Bytes |
|---|---|---|---|---|---|---|---|
| V01 | Leuchtfeuer Westerheversand bei Nacht | AVI `MJPG` | 640 × 360 | 12 | 96 | PCM 22.050 Hz mono | 1.514.074 |
| V02 | Brandung am Westerheversand | AVI `MJPG` | 320 × 240 | 15 | 90 | – | 656.580 |
| V03 | Möwen über dem Niendorfer Hafen | MOOV `jpeg` | 480 × 270 | 12 | 72 | – | 1.429.596 |
| V04 | Kutter läuft aus (Büsum) | MOOV `jpeg` | 640 × 360 | 10 | 80 | – | 2.256.366 |
| V05 | Gewitter über Helgoland | AVI `MJPG` | 640 × 360 | 10 | 80 | PCM 22.050 Hz stereo | 2.064.166 |
| V06 | Seehunde auf der Sandbank (unkomprimiert) | AVI `DIB ` | 210 × 118 | 5 | 30 | – | 2.238.652 |

- **AVI:** `hdrl` mit `avih` und je Strom `strh`/`strf`/`strn`, `LIST/INFO` (ISO-8859-1, wie bei WAV), `movi` mit Ton und Bild je Einzelbild verschränkt, `idx1` mit Versätzen relativ zu `movi`.
- **QuickTime:** `ftyp qt`, `moov` vor `mdat` (schneller Start), eine Spur „Photo - JPEG“, Benutzerdaten `©nam ©ART ©alb ©cmt ©day ©xyz ©key ©cpy ©swr` in UTF-8 mit Sprachcode `deu`. FFmpeg liest Titel, Kommentar, Datum, Aufnahmezeit und den Ort (`+54.1270+008.8590/`).
- **Gewitter:** Blitze bei 1,3 s, 4,4 s und 6,6 s; der Donner setzt im Ton jeweils 0,35 s später ein.
- Die Breite 210 von V06 ist Absicht: 630 Byte je Zeile, auf 632 aufgefüllt – ein Prüffall für die Zeilenauffüllung.

## Dokumente

| ID | Titel | Format | Zeichensatz | Zeilenende | Suchbegriffe | Bytes |
|---|---|---|---|---|---|---|
| D01 | Logbuch des Kutters Seeschwalbe (fiktiv) | TXT | UTF-8 | LF | Seeschwalbe, Krabben, Fanggebiet | 1.710 |
| D02 | Gezeitentafel Büsum, Juni 2026 (fiktiv) | TXT | ISO-8859-1 | CRLF | Hochwasser, Niedrigwasser, Springzeit | 2.877 |
| D03 | Robbenzählung Wattenmeer 2026 (fiktiv) | CSV | UTF-8 + BOM | CRLF | Seehunde, Heuler, Kegelrobben | 3.753 |
| D04 | Leuchtturm Westerheversand - Begleittext | HTML 5 | UTF-8 | LF | Eiderstedt, Salzwiesen, Leuchtfeuer | 4.348 |
| D05 | Strandführer Timmendorfer Strand | HTML 4.01 | ISO-8859-1 | CRLF | Strandkorb, Ostsee, Badestelle | 2.822 |
| D06 | Beobachtungsprotokoll Seehundstation Friedrichskoog | RTF | Windows-1252 | CRLF | Beobachtungsprotokoll, Sandbank, Seehunde | 4.053 |
| D07 | Wetterbeobachtungen Helgoland (fiktiv) | XML | UTF-8 | LF | Gewitter, Sturmböen | 14.934 |
| D08 | Deichwanderung zum Leuchtturm Westerheversand | GPX 1.1 | UTF-8 | LF | Deichwanderung, Leuchtturm | 9.145 |
| D09 | Merkblatt Leuchttürme im Küstenarchiv | PDF, 1 Seite | – | – | Merkblatt, Leuchtturm, Koordinaten | 4.929 |
| D10 | Postkarte vom Niendorfer Hafen | PDF, 2 Seiten, Bild, XMP | – | – | Postkarte, Niendorf, Kutter | 119.913 |

Eingebaute Prüffälle:

- **Zeichensätze:** typografische Anführungszeichen und Gedankenstrich in UTF-8 (D01), Umlaute als Bytes in ISO-8859-1 neben HTML-Entitäten (D05), `\'xx`-Escapes nach Codepage 1252 (D06), BOM (D03).
- **CSV:** Semikolon als Trenner, Dezimalkomma, ein Feld mit Semikolon in Anführungszeichen, ein Feld mit verdoppelten Anführungszeichen.
- **Verweise:** Die HTML-Seiten verlinken die Archivmedien ihres Ortes (`../bilder/…`); das Merkblatt zählt die Medien aus dem Katalog.
- **GPX:** 79 Spurpunkte mit Zeit (UTC) und Höhe, zwei Wegpunkte, Begrenzungsrahmen – Futter für die Geometrie in Stufe 7.
- **PDF:** selbst geschrieben, Standardschriften Helvetica mit WinAnsiEncoding, Infoverzeichnis, bei D10 ein JPEG (DCTDecode) und ein XMP-Paket. Alle Ströme unkomprimiert, damit die Bytes überall gleich sind.

Die Zählungen in D03 und D06 stammen aus denselben (erfundenen) Daten und passen zueinander.

## Fehlerfälle

| ID | Datei | Fehlerart | Quelle | Format nach Inhalt | Erwartung |
|---|---|---|---|---|---|
| F01 | `f01_leer.jpg` | LEER | – | – | FEHLER |
| F02 | `f02_jpeg_abgeschnitten.jpg` | ABGESCHNITTEN | B05 | JFIF | FEHLER |
| F03 | `f03_png_mit_endung_jpg.jpg` | FALSCHE_ENDUNG | B04 | PNGF | WARNUNG |
| F04 | `f04_wav_mit_endung_mp3.mp3` | FALSCHE_ENDUNG | A03 | WAVE | WARNUNG |
| F05 | `f05_png_pruefsumme_falsch.png` | BESCHAEDIGT | B11 | PNGF | FEHLER |
| F06 | `f06_unbekannt.tif` | UNBEKANNT | – | – | FEHLER |
| F07 | `f07_aiff_ungerader_block.aif` | GRENZFALL | A05 | AIFF | OK |
| F08 | `f08_wav_abgeschnitten.wav` | ABGESCHNITTEN | A09 | WAVE | WARNUNG |
| F09 | `f09_text_mit_endung_pdf.pdf` | FALSCHE_ENDUNG | – | – | FEHLER |
| F10 | `f10_avi_ohne_index.avi` | ABGESCHNITTEN | V02 | AVI | WARNUNG |
| F11 | `f11_gif_nur_kopf.gif` | ABGESCHNITTEN | B40 | GIFF | FEHLER |
| F12 | `f12_bmp_falsche_hoehe.bmp` | BESCHAEDIGT | B42 | BMPF | FEHLER |
| F13 | `f13_jpeg_ohne_endung` | OHNE_ENDUNG | B41 | JFIF | WARNUNG |
| F14 | `f14_dublette_von_b01.jpg` | DUBLETTE | B01 | JFIF | WARNUNG |

Die Erwartung ist der Maßstab für Stufe 3/4: **OK** = gültig, **WARNUNG** = lesbar, aber etwas stimmt nicht (Endung, Länge, Dublette), **FEHLER** = nicht verwertbar. F03 und F05 sind Kopien von PNGs und haben deshalb – wie die PNGs selbst – auf anderen Rechnern andere Bytes.

## Befunde

**1. Java merkt zwei Fehler nicht.** Java ImageIO liest das abgeschnittene JPEG (F02) ohne Ausnahme und füllt den Rest grau; Java Sound liest das abgeschnittene WAV (F08) ohne Meldung bis zum Dateiende. Pillow und FFmpeg melden beide Fälle. ORDX muss deshalb selbst prüfen: EOI-Marke bei JPEG, angegebene gegen vorhandene Datenlänge bei RIFF/AIFF/AU.

**2. So reagiert Java auf die übrigen Fälle** (wichtig, weil ORDX in der OJVM auf Java 8 läuft):

| Fall | Java ImageIO / Java Sound |
|---|---|
| F01, F06, F09, F10 | kein Leser (`null`) |
| F03, F13, F14 | liest das Bild einwandfrei |
| F04 | liest den Ton einwandfrei |
| F05 | `IIOException: Error reading PNG image data` |
| F07 | `IOException: Resetting to invalid mark` |
| F11 | `IIOException: I/O error reading header!` |
| F12 | `IIOException: Invalid width/height for BI_RGB image data.` |

**3. Signatursuche statt Signatur am Anfang.** Eine erste Fassung von F09 enthielt im Text die Zeichenfolge der PDF-Signatur – `file` erkannte die Textdatei daraufhin als PDF, weil es die Signatur auch innerhalb der ersten Bytes sucht (wie Acrobat, das bis zu 1024 Bytes Vorlauf duldet). Der Text nennt die Signatur jetzt nicht mehr; F09 ist so ein eindeutiger Fall. Für ORDX merken: PDF nur bei Signatur am Dateianfang erkennen, oder die Duldung bewusst festlegen.

**4. HTML 5 und xmllint.** Der HTML-Parser von xmllint kennt nur HTML 4 und meldet `<header>` und `<figure>` als unbekannt; pandoc liest D04 einwandfrei. Kein Fehler im Dokument.

**5. Feste Software-Angabe.** Alle Medien nennen jetzt „ORD_DEMO MedienGenerator“ ohne Stand. Damit ändern sich künftige Generator-Stände nicht mehr auf alle Dateien aus.

## Noch offen in Stufe 2

- Lauf des Generators auf deinem Rechner über NetBeans (F6) mit Stand 2c, danach Abgleich der Prüfsummen
