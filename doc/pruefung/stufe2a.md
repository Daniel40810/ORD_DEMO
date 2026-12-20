# Stufe 2a – Medien-Generator: Grundgerüst, Manifest, Bilder

Stand 20.12.2026. Getestet im Arbeitsbereich von Claude (OpenJDK 21, kompiliert mit `--release 8`); unabhängige Prüfung mit Python/Pillow 13 und ImageMagick.

## Ergebnis

- **42 Bilder, 13,2 MB**, Laufzeit rund 2,5 s
- **Alle 42 bestanden** die unabhängige Prüfung gegen das Manifest: Bytes, SHA-256, Breite × Höhe, Farbmodell, Anzahl Einzelbilder
- **EXIF:** in allen 20 JPEGs lesbar – Hersteller, Aufnahmezeit, GPS (z. B. 54,3730 N / 8,6410 E für Westerheversand); ImageMagick liest dieselben Werte
- **XMP:** in 20 JPEGs und 6 PNGs vorhanden und wohlgeformt (Titel, Schlagworte mit Umlauten, GPS)
- **Reproduzierbar:** zwei Läufe erzeugen byte-gleiche Dateien und ein byte-gleiches Manifest
- Kontaktbogen durchgesehen; nach der ersten Sichtung nachgebessert: Küstenlinie beim Leuchtturm, Sonnenstand über dem Meer, Dünenform, Abstand der Robben, Nebeldichte

## Verlustfreie Formate – Rundreise

Ein Testbild 333 × 211 (ungerade Breite, Flächen mit Bytewert 0x80, Verlauf, Rauschen) in allen Formaten geschrieben und mit Pillow zurückgelesen:

| Format | pixelgleich |
|---|---|
| BMP, PNG, PPM, PNM, TGA, TGA-RLE, TIFF, TIFF-PackBits, Sun Raster | ✅ |
| Sun Raster RLE | ✅ mit eigenem Referenzdecoder · ❌ mit Pillow |

Zur Sun-RLE-Abweichung: Der Generator folgt der Sun-Spezifikation (Zeilen auf 16 Bit aufgefüllt, Füllbytes gehören zum RLE-Strom; `0x80 n v` = n+1 Wiederholungen). Ein unabhängiger Referenzdecoder nach dieser Regel stellt die Rohdaten exakt wieder her. Pillow ignoriert beim RLE-Lesen die Zeilenauffüllung und liest deshalb nur Bilder mit gerader Zeilenlänge richtig. Das Katalogbild B36 (640 Pixel breit) ist davon nicht betroffen. **Für Stufe 3 merken:** Der Sun-Raster-Leser von ORDX muss die Auffüllung berücksichtigen.

## Größe der RLE-Varianten

RLE lohnt sich nur bei Flächen: B28 (Strand am Abend, TGA-RLE) schrumpft auf 23 % der Rohgröße, B22 (TIFF-PackBits) und B36 (Sun-RLE) werden durch Verläufe, Wellen und Regen sogar etwas größer als roh. Das ist realistisch und ein guter Prüffall für die Eigenschaftserkennung.

## Lauf auf deinem Rechner (NetBeans, F6)

Der Generator lief nach dem Nachtrag von `lib/nblibraries.properties` durch: 42 Medien, Manifest Stand 2a, alle SHA-256-Werte passen zu den Dateien.

Verglichen mit dem Lauf im Arbeitsbereich sind **36 Bilder byte-gleich**, die **6 PNGs** (B04, B11, B18, B24, B32, B39) nicht. Am Beispiel B04 nachgeprüft (180.332 statt 183.225 Bytes): **Pixel und XMP sind identisch**, nur der komprimierte Datenstrom unterscheidet sich. Ursache ist die zlib-Bibliothek, die `java.util.zip.Deflater` je nach Java-Installation verwendet – gleiche Eingabe, anderer, gleichwertiger Ausgabestrom.

Folge: Das Manifest gilt immer für den Lauf, der es geschrieben hat. Für die Prüfung in Stufe 3/4 zählen bei PNG die Pixel und Metadaten, nicht die Bytes über Rechner hinweg.

## Noch offen in Stufe 2

- 2b: Audio (WAV, AU, AIFF) – erledigt, siehe [stufe2b.md](stufe2b.md)
- 2c: Video (AVI/Motion-JPEG), Dokumente, Fehlerfälle
