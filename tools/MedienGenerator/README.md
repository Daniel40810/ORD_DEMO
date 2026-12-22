# MedienGenerator

Erzeugt die Medien des Küstenarchivs (ORD_DEMO, Stufe 2: Bilder, Audio, Video, Dokumente, Fehlerfälle; Nachtrag 3b: Prüfbilder; Nachtrag 3c: Prüftöne, Prüffilme, Prüfdokumente, Fehlerfälle F15–F19; Nachtrag 7a: Prüfbilder für die Metadaten und die Sollwerte von getMetadata; Nachtrag 7b: GPX-Zeiten berichtigt, Sollwerte der Spur; Nachtrag 7c: Sollwerte zum Text der Dokumente) – reproduzierbar: gleicher Stand, Byte für Byte gleiche Dateien. Dazu das Manifest `media/manifest.json` mit den Sollwerten jeder Datei.

NetBeans-Projekt (Ant), Paket `com.dan.orddemo.generator`, Java-8-kompatibel, ohne fremde Bibliotheken.

## Starten

- **NetBeans:** Projekt öffnen, *Run* (F6). Der Generator sucht vom Projektordner aufwärts das Repo (erkennbar an `install/install.sql`) und schreibt nach `media/`.
- **Kommandozeile:** `java -jar dist/MedienGenerator.jar [--ziel ORDNER]`

Vorhandene Dateien gleichen Namens werden überschrieben, andere bleiben unberührt. Ein Lauf dauert wenige Sekunden.

## Aufbau

| Paket | Inhalt |
|---|---|
| `com.dan.orddemo.generator` | `MedienGenerator` (Hauptprogramm, Manifest), `Katalog` (was erzeugt wird), `Sammlung`, `Ort`, `Tageszeit`, `Wetter`, `Auftrag` (gemeinsame Grundlage), `BildAuftrag`/`Bildformat`, `AudioAuftrag`/`Audioformat`/`Klang`, `VideoAuftrag`/`Videoformat`/`Film`, `DokumentAuftrag`/`Dokumentformat`/`Schriftstueck`, `FehlerAuftrag`/`Fehlerart`/`Eingriff`, `PruefbildAuftrag`/`Pruefformat`; Nachtrag 3c: `PrueftonAuftrag`/`Pruefton`, `PruefFilmAuftrag`/`Prueffilm`, `PruefdokumentAuftrag`/`Pruefdokument`, `Filmsoll` (Sollwerte aller Filme) |
| `…generator.bild` | `SzenenMaler` (sechs Motive), `FilmMaler` (Bewegung je Einzelbild), `Landschaft` (Himmel, Meer, Wolken, Wetter), `Figuren` (Leuchtturm, Robben, Kutter, Strandkorb, Möwen), `Stimmung` (Licht und Farben) |
| `…generator.format` | `BildSchreiber` (Einstieg), `ImageIoSchreiber` (JPEG, PNG, GIF, BMP), `RohSchreiber` (TIFF, Netpbm, TGA, Sun Raster), `Exif`, `Xmp`, `Ifd`, `PixelSumme` (Pixel-Prüfsumme), `PruefbildSchreiber` (Prüfbilder, Nachtrag 3b); Nachtrag 7a: `Metadatenbilder` (Prüfbilder P43–P51), `Iim` (IPTC-IIM und Photoshop-Ressource), `Metadatensoll` (Sollwerte von getMetadata) |
| `…generator.audio` | `KlangSynth` (15 Klänge und Filmton), `Dsp` (Filter, Hüllkurven, Schwankungen), `AudioSchreiber` (WAV, AU, AIFF samt µ-law, RIFF-INFO), `AudioMetadaten`, `PrueftonSchreiber` (Prüftöne, 3c), `TonSumme` (Ton-Prüfsumme, G.711) |
| `…generator.video` | `AviSchreiber` (MJPEG, DIB 24/8 Bit mit Palette, PCM-Ton, `idx1` oder OpenDML-Index, Bildrate als Bruch), `MovSchreiber` (QuickTime Photo-JPEG, Benutzerdaten), `AtomSchreiber` (QuickTime und MP4 für die Prüffilme: `mdat` vorn, `co64`, Edit-Liste, Ton `twos`, `esds`, iTunes-Metadaten) |
| `…generator.dokument` | `Dokumente` (Inhalte), `PdfSchreiber` (PDF 1.4 mit Text, JPEG, XMP), `Pruefdokumente` (PDF 1.5 mit Objektströmen, inkrementelles PDF, Textdokumente der Prüfdateien), `Flate` (eigener zlib-Kodierer, damit jeder Rechner dieselben Bytes schreibt) |
| `…generator.fehler` | `Fehlerfaelle` (leer, abschneiden, Kopie, Prüfsumme, Kopfangaben, AIFF, AVI ohne Index; 3c: PDF ohne Querverweise, MOV-Verweis hinter dem Ende, AIFF ohne SSND, AU-Versatz, XML nicht wohlgeformt) |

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

## Nachtrag 3c: Prüftöne, Prüffilme, Prüfdokumente, Ton-Prüfsumme

**22 Prüfdateien** in `varianten/` (Kennungen P21 … P42, `"variante": true`), damit jeder Zweig der ORDX-Leser für Ton, Film und Dokument einen Prüffall hat:

- **10 Prüftöne:** WAV 24 Bit (WAVE_FORMAT_EXTENSIBLE), Gleitkomma mit `fact`, µ-law, A-law, IMA-ADPCM, ungerader `LIST`-Block mit Füllbyte; AU A-law mit Länge „unbekannt“, AU 8 Bit Stereo; AIFF 24 Bit; AIFC `sowt`. P26 (WAV) und P30 (AIFC) tragen dieselben Abtastwerte.
- **6 Prüffilme:** AVI mit NTSC-Bildrate 30000/1001 und Ton, AVI DIB 8 Bit mit 64-Farben-Palette und 72 dpi, AVI mit OpenDML-Index; QuickTime mit `mdat` vor `moov` und Stereo-Ton, QuickTime `raw ` mit `co64`; MP4 mit JPEG (`mp4v`) und iTunes-Metadaten samt GPS.
- **6 Prüfdokumente:** PDF 1.5 mit Objektströmen und Querverweis-Strom (Flate mit PNG-Prädiktor), PDF mit inkrementeller Änderung; Text UTF-16LE, XML in ISO-8859-1 mit `xml:lang`, HTML in Windows-1252 mit `lang`, RTF mit Unicode und `\deflang`.

**5 Fehlerfälle** F15–F19: PDF ohne Querverweistabelle, QuickTime mit Verweis hinter das Dateiende, AIFF ohne `SSND`, AU mit Datenversatz hinter dem Ende, XML nicht wohlgeformt.

**Ton-Prüfsumme** `ton_sha256` für alle Klänge, Prüftöne und Filmtonspuren, die ORDX dekodieren kann: SHA-256 über alle Abtastwerte als 16 Bit signed little endian, Kanäle verschränkt – mehr als 16 Bit mit den oberen 16 Bit, 8 Bit unsigned als (v − 128) · 256, signed als v · 256, µ-law/A-law nach G.711, Gleitkomma · 32768 gerundet und begrenzt. Der Generator rechnet aus den Werten, die er schreibt. Dazu `pixel_sha256` für die verlustfreien Filme (V06, P32, P35).

**Neue und berichtigte Sollwerte:** `kompression` der Archivklänge mit Oracles Kennung (WAV `MS_PCM`, AIFF `TWOS`, AU `MULAW`/`LINEAR` statt `NONE`/`ULAW`); bei Filmen `bildrate_genau`, `farben`, `bitrate`, `ton_kompression`, `aufloesung`; bei PDF `pdf_version`, `fassungen`. Ein Prüfton ohne Dekoder (P25) trägt `"erwartung_voll": "WARNUNG"`.

Die 107 Medien aus Stufe 2 und Nachtrag 3b bleiben Byte für Byte gleich. Den Katalog ändern: `Katalog.prueftoene()`, `Katalog.prueffilme()`, `Katalog.pruefdokumente()`, `Katalog.fehlerfaelle()`. Ein Lauf erzeugt jetzt **134 Medien** (46 MB).

## Nachtrag 7a: Prüfbilder für die Metadaten, Sollwerte von getMetadata

**9 Prüfbilder** in `varianten/` (Kennungen P43 … P51, `"variante": true`) für das, was das Archiv nicht hat:

| Kennung | Datei | Metadaten |
|---|---|---|
| P43 | `p43_jpeg_exif_iptc_xmp.jpg` | EXIF, IPTC (UTF-8, angesagt in 1:90; Beschriftung mit langer Längenangabe), XMP |
| P44 | `p44_jpeg_iptc_latin1.jpg` | nur IPTC in ISO-8859-1, auf zwei APP13-Segmente verteilt; zwei Autoren; Dringlichkeit 1 und ein Datum mit Monat 13, die Oracles Schema nicht zulässt |
| P45 | `p45_tiff_iptc_xmp.tif` | TIFF mit IPTC unter Tag 33723 als LONG, XMP unter Tag 700, EXIF-Verzeichnis |
| P46 | `p46_gif_xmp.gif` | GIF mit XMP in der Anwendungserweiterung `XMP DataXMP` (mit dem 258 Byte langen Anhang) |
| P47 | `p47_jpeg_xmp_utf16.jpg` | XMP in UTF-16 (Big-Endian) |
| P48 | `p48_jpeg_xmp_grenze.jpg` | XMP-Paket von genau 65504 Byte – das größte, das in ein APP1-Segment passt (Leerraum vor dem Paketende) |
| P49 | `p49_jpeg_metadaten_kaputt.jpg` | EXIF, dessen erstes Verzeichnis hinter dem Blockende läge, IPTC mit einem Datensatz länger als der Block, XMP heil |
| P50 | `p50_png_exif_xmp.png` | PNG mit EXIF im `eXIf`-Block und komprimiertem XMP im `iTXt`-Block |
| P51 | `p51_gif_xmp_kaputt.gif` | GIF mit nicht wohlgeformtem XMP |

**Sollwerte der Metadaten:** Für jedes Bild (Archiv und Prüfbilder, ohne Fehlerfälle) steht im Manifest neben `soll` ein Objekt `metadaten` – was `getMetadata` nach Oracles Schemata liefern muss, geschrieben aus dem, was der Generator selbst in die Datei gelegt hat:

```json
"metadaten": {
  "dokumente": ["xmp", "exif", "iptc"],
  "felder": [{"dokument": "iptc", "feld": "keyword", "nr": 2, "wert": "JFIF"}, …],
  "ausgelassen": ["urgency"],
  "kaputt": ["EXIF", "IPTC"]
}
```

`dokumente` in Oracles Folge (ohne `ordImageAttributes`), `felder` je Element ohne Namensraum das `nr`-te mit seinem Text, `ausgelassen` die Felder, deren Wert Oracles Schema nicht zulässt (ORDX-0810), `kaputt` die unlesbaren Blöcke (ORDX-0210). Regeln von Oracles Schemata, die dabei eingehen: EXIF-Zeiten als `xsd:dateTime`, GPS als Dezimalgrad (höchstens 6 Stellen), Aufzählungen als Wort; `BitsPerSample` nur 8,8,8 oder 16,16,16, `Compression` nur uncompressed oder JPEG, `PhotometricInterpretation` nur RGB oder YCbCr; IPTC-Dringlichkeit 2 bis 8, Datum JJJJMMTT als `xsd:date`, 2:100 heißt `country`, 2:101 `location`. Prüft: der Metadatenlauf der Engine (F6), `MetadatenFaelle` und der Selbsttest Teil 102.

Die 134 Medien bis Nachtrag 3c bleiben Byte für Byte gleich; im Manifest kommen bei den Bildern nur `metadaten` und bei den Prüfbildern die Flags `exif`, `xmp`, `gps` je Format dazu (Stand `7a`). P49 trägt `"erwartung": "WARNUNG"`: Bei einem Medium ohne Fehlerfall gilt `erwartung` in jeder Tiefe (das kaputte EXIF fällt schon beim Lesen der Struktur auf), `erwartung_voll` nur beim Dekodieren (P25). Den Katalog ändern: `Katalog.metadatenbilder()`. Ein Lauf erzeugt jetzt **143 Medien**.

## Nachtrag 7b: GPX-Spur berichtigt, Sollwerte der Spur

**D08** (`d08_leuchtturm_westerhever_wanderung.gpx`): Bis 7a standen bei jedem zweiten Spurpunkt ungültige Zeiten wie `2026-06-25T05:28:30:00Z` – der Generator hängte `:00Z` an `LocalDateTime.toString()`, und das lässt die Sekunden nur bei vollen Minuten weg. Jetzt schreibt er alle Zeiten als `yyyy-MM-dd'T'HH:mm:ss'Z'`. Nur die 39 Zeitzeilen ändern sich (9145 → 9028 Byte); alle anderen 142 Medien bleiben Byte für Byte gleich.

**Sollwerte der Spur:** Neben `soll` steht bei D08 ein Objekt `spur` – Name, Zahl der Spur- und Wegpunkte, Länge in Metern, Beginn und Ende (UTC):

```json
"spur": {"name": "Deichwanderung", "punkte": 79, "wegpunkte": 2, "laenge_m": 3261.9,
         "beginn": "2026-06-25T05:28:00Z", "ende": "2026-06-25T06:07:00Z"}
```

Die Länge rechnet `Spursoll` aus den Koordinaten, wie sie in der Datei stehen, Abschnitt für Abschnitt nach Vincenty auf dem WGS84-Ellipsoid – wie Oracle Spatial mit SRID 8307 (zur Probe: GeographicLib 3261,94 m). Prüft der Selbsttest Teil 103. Stand `7b`.

## Nachtrag 7c: Sollwerte zum Text der Dokumente

Neben `soll` steht bei jedem Dokument mit Text (Archiv, Prüfdokumente, dazu F15 und F19 mit dem Text ihrer Quelle) ein Objekt `text`:

```json
"text": {"woerter": 220, "wortfolge_sha256": "e6180709…"}
```

Ein Wort ist eine Folge von Buchstaben und Ziffern. `wortfolge_sha256` ist die SHA-256 aller Wörter in ihrer Folge, mit je einem Leerzeichen dazwischen, in UTF-8. So zählt nur, welche Wörter in welcher Folge dastehen, nicht Zeilenumbrüche und Satzzeichen. Die Werte stammen aus dem Text, den der Generator schreibt (bei PDF aus den gesetzten Zeilen des `PdfSchreiber`), nicht aus der fertigen Datei – sie prüfen also die Engine und nicht sich selbst. Rechnet `Textsoll`.

Alle 143 Medien bleiben Byte für Byte gleich, nur das Manifest ändert sich. Prüfen: der Textlauf der Engine (F6), `TextFaelle` und der Selbsttest Teil 104. Stand `7c`.
