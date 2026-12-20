# MedienGenerator

Erzeugt die Medien des Küstenarchivs (ORD_DEMO, Stufe 2: Bilder, Audio, Video, Dokumente, Fehlerfälle; Nachtrag 3b: Prüfbilder) – reproduzierbar: gleicher Stand, Byte für Byte gleiche Dateien. Dazu das Manifest `media/manifest.json` mit den Sollwerten jeder Datei.

NetBeans-Projekt (Ant), Paket `com.dan.orddemo.generator`, Java-8-kompatibel, ohne fremde Bibliotheken.

## Starten

- **NetBeans:** Projekt öffnen, *Run* (F6). Der Generator sucht vom Projektordner aufwärts das Repo (erkennbar an `install/install.sql`) und schreibt nach `media/`.
- **Kommandozeile:** `java -jar dist/MedienGenerator.jar [--ziel ORDNER]`

Vorhandene Dateien gleichen Namens werden überschrieben, andere bleiben unberührt. Ein Lauf dauert wenige Sekunden.

## Aufbau

| Paket | Inhalt |
|---|---|
| `com.dan.orddemo.generator` | `MedienGenerator` (Hauptprogramm, Manifest), `Katalog` (was erzeugt wird), `Sammlung`, `Ort`, `Tageszeit`, `Wetter`, `Auftrag` (gemeinsame Grundlage), `BildAuftrag`/`Bildformat`, `AudioAuftrag`/`Audioformat`/`Klang`, `VideoAuftrag`/`Videoformat`/`Film`, `DokumentAuftrag`/`Dokumentformat`/`Schriftstueck`, `FehlerAuftrag`/`Fehlerart`/`Eingriff`, `PruefbildAuftrag`/`Pruefformat` |
| `…generator.bild` | `SzenenMaler` (sechs Motive), `FilmMaler` (Bewegung je Einzelbild), `Landschaft` (Himmel, Meer, Wolken, Wetter), `Figuren` (Leuchtturm, Robben, Kutter, Strandkorb, Möwen), `Stimmung` (Licht und Farben) |
| `…generator.format` | `BildSchreiber` (Einstieg), `ImageIoSchreiber` (JPEG, PNG, GIF, BMP), `RohSchreiber` (TIFF, Netpbm, TGA, Sun Raster), `Exif`, `Xmp`, `Ifd`, `PixelSumme` (Pixel-Prüfsumme), `PruefbildSchreiber` (Prüfbilder, Nachtrag 3b) |
| `…generator.audio` | `KlangSynth` (15 Klänge und Filmton), `Dsp` (Filter, Hüllkurven, Schwankungen), `AudioSchreiber` (WAV, AU, AIFF samt µ-law, RIFF-INFO), `AudioMetadaten` |
| `…generator.video` | `AviSchreiber` (MJPEG, DIB, PCM-Ton, Index), `MovSchreiber` (QuickTime Photo-JPEG, Benutzerdaten) |
| `…generator.dokument` | `Dokumente` (Inhalte), `PdfSchreiber` (PDF 1.4 mit Text, JPEG, XMP) |
| `…generator.fehler` | `Fehlerfaelle` (leer, abschneiden, Kopie, Prüfsumme, Kopfangaben, AIFF, AVI ohne Index) |

## Stand 2a: Bilder

42 Bilder in 16 Formatvarianten:

| Format | Varianten | Metadaten |
|---|---|---|
| JPEG | 20 | EXIF (mit GPS) + XMP |
| PNG | 6 | XMP (mit GPS) |
| GIF | 2 statisch, 1 animiert (12 Einzelbilder, Endlosschleife) | – |
| BMP | 2 | – |
| TIFF | unkomprimiert, PackBits, Graustufen | Beschreibung, Software, Datum |
| Netpbm | PBM (1 Bit, Bayer-Dithering), PGM, PPM, PNM | Kommentar |
| TGA | roh, RLE (TGA 2.0) | Bildkennung |
| Sun Raster | roh, RLE | – |

Den Katalog ändern: `Katalog.bilder()`. Format-, Inhalts- und Kompressionskennungen folgen Oracle Multimedia (`Bildformat`).

## Stand 2b: Audio

15 Klänge, alle synthetisch – Brandung, Ostseewellen, Nebelhorn, Nebelsignale, Möwen, Seehunde, Kegelrobben, Glockenboje, Kuttermotor, Sturm, Gewitter, Regen.

| Format | Kodierung | Abtastraten | Metadaten |
|---|---|---|---|
| WAV | PCM 16 Bit, PCM 8 Bit unsigned | 8.000 – 44.100 Hz, Mono und Stereo | `LIST/INFO` (ISO-8859-1) |
| AU | PCM 16 Bit, µ-law | 8.000 – 22.050 Hz | Anmerkung `schlüssel=wert` (UTF-8) |
| AIFF | PCM 16 Bit | 22.050 – 44.100 Hz | NAME, AUTH, (c), ANNO (ASCII) |

Den Katalog ändern: `Katalog.audio()`. Die Synthese rechnet mit `StrictMath`, damit jeder Rechner dieselben Bytes erzeugt. Alle Klänge werden auf −1 dBFS normiert.

## Stand 2c: Video, Dokumente, Fehlerfälle

**6 Filme** – Szene vom `SzenenMaler`, Bewegung vom `FilmMaler`:

| Kennung | Film | Format | Größe, Bildrate, Dauer | Ton |
|---|---|---|---|---|
| V01 | Leuchtfeuer bei Nacht (jedes Bild neu gemalt) | AVI, Motion-JPEG | 640 × 360, 12 B/s, 8 s | PCM 22.050 Hz mono |
| V02 | Schwenk über die Brandung | AVI, Motion-JPEG | 320 × 240, 15 B/s, 6 s | – |
| V03 | Kreisende Möwen am Hafen | QuickTime, Photo-JPEG | 480 × 270, 12 B/s, 6 s | – |
| V04 | Kutter läuft aus | QuickTime, Photo-JPEG | 640 × 360, 10 B/s, 8 s | – |
| V05 | Gewitter mit Blitzen und Regen | AVI, Motion-JPEG | 640 × 360, 10 B/s, 8 s | PCM 22.050 Hz stereo, Donner nach den Blitzen |
| V06 | Zoom auf die Robben | AVI, unkomprimiert (DIB 24 Bit) | 210 × 118, 5 B/s, 6 s | – |

**10 Dokumente** in sieben Formaten und vier Zeichensätzen (UTF-8, UTF-8 mit BOM, ISO-8859-1, Windows-1252), LF und CRLF. Jedes Dokument hat Suchbegriffe im Manifest, die der Generator selbst im sichtbaren Text prüft.

**14 Fehlerfälle** in `fehlerfaelle/`, abgeleitet aus Archivmedien. Im Manifest stehen Fehlerart, Quelle, das erwartete Format nach Inhalt und die Erwartung an ORDX (`OK`, `WARNUNG`, `FEHLER`).

Kataloge ändern: `Katalog.videos()`, `Katalog.dokumente()`, `Katalog.fehlerfaelle()`.

## Nachtrag 3b: Prüfbilder und Pixel-Prüfsumme

**20 Prüfbilder** in `varianten/` – kleine Bilder in Formatvarianten, die das Archiv nicht enthält, damit jeder Zweig der ORDX-Bildleser einen Prüffall hat: progressives und Graustufen-JPEG; PNG mit Zeilensprung, 16 Bit, Palette mit tRNS, RGBA; GIF transparent ohne Zeilensprung; BMP mit Palette, RLE8, von oben nach unten; TIFF mit LZW und Prädiktor, mehrseitig (Big-Endian, Deflate, EXIF/GPS/XMP, 4-Bit-Palette mit PackBits), 16-Bit-Graustufen; PBM, PGM, PPM als Text; WBMP; TGA Graustufen und Farbtabelle mit RLE; Sun Raster mit Farbtabelle. Im Manifest stehen sie mit `"variante": true` (Kennungen P01 … P20); sie gehören nicht zum Archiv.

**Pixel-Prüfsumme** `pixel_sha256` für alle verlustfreien Bilder (Archiv und Prüfbilder): SHA-256 über das erste Einzelbild als RGBA, 8 Bit je Kanal, Zeilen von oben; mehr als 8 Bit zählen mit den oberen 8 Bit. Der Generator rechnet aus genau den Werten, die er schreibt; wo ImageIO Farben wählt (GIF, BMP-Palette, WBMP), liest er die Datei zurück und vergleicht.

**Berichtigte Sollwerte** (die Dateien bleiben gleich): GIF mit Zeilensprung heißt bei Oracle `GIFLZW-INTERLACED`, binäres Netpbm `RAW`.

Den Katalog ändern: `Katalog.pruefbilder()`. Ein Lauf erzeugt jetzt 107 Medien.
