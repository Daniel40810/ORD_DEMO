# MedienGenerator

Erzeugt die Medien des Küstenarchivs (ORD_DEMO, Stufe 2: Bilder und Audio) – reproduzierbar: gleicher Stand, Byte für Byte gleiche Dateien. Dazu das Manifest `media/manifest.json` mit den Sollwerten jeder Datei.

NetBeans-Projekt (Ant), Paket `com.dan.orddemo.generator`, Java-8-kompatibel, ohne fremde Bibliotheken.

## Starten

- **NetBeans:** Projekt öffnen, *Run* (F6). Der Generator sucht vom Projektordner aufwärts das Repo (erkennbar an `install/install.sql`) und schreibt nach `media/`.
- **Kommandozeile:** `java -jar dist/MedienGenerator.jar [--ziel ORDNER]`

Vorhandene Dateien gleichen Namens werden überschrieben, andere bleiben unberührt. Ein Lauf dauert wenige Sekunden.

## Aufbau

| Paket | Inhalt |
|---|---|
| `com.dan.orddemo.generator` | `MedienGenerator` (Hauptprogramm, Manifest), `Katalog` (was erzeugt wird), `Sammlung`, `Ort`, `Tageszeit`, `Wetter`, `Auftrag` (gemeinsame Grundlage), `BildAuftrag`, `Bildformat`, `AudioAuftrag`, `Audioformat`, `Klang` |
| `…generator.bild` | `SzenenMaler` (sechs Motive), `Landschaft` (Himmel, Meer, Wolken, Wetter), `Figuren` (Leuchtturm, Robben, Kutter, Strandkorb, Möwen), `Stimmung` (Licht und Farben) |
| `…generator.format` | `BildSchreiber` (Einstieg), `ImageIoSchreiber` (JPEG, PNG, GIF, BMP), `RohSchreiber` (TIFF, Netpbm, TGA, Sun Raster), `Exif`, `Xmp`, `Ifd` |
| `…generator.audio` | `KlangSynth` (15 Klänge), `Dsp` (Filter, Hüllkurven, Schwankungen), `AudioSchreiber` (WAV, AU, AIFF samt µ-law), `AudioMetadaten` |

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
