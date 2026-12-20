# media/

Ablage der Küstenarchiv-Medien. Die Datenbank liest diesen Ordner über das Directory `ORD_DEMO_MEDIEN` (nur lesend).

Die Medien werden **nicht eingecheckt**: Der Medien-Generator (`tools/MedienGenerator`) erzeugt sie reproduzierbar neu. Im Repo liegt nur diese Datei – der Selbsttest von Stufe 1 prüft über sie, ob das Directory auf den richtigen Ordner zeigt.

```
media/
  manifest.json  Sammlungen, Orte und je Medium die Sollwerte (Format, Maße, Bytes, SHA-256, Pixel-SHA-256 …)
  bilder/        JPEG (EXIF/GPS, XMP), PNG (XMP), GIF, BMP, TIFF, PBM/PGM/PPM/PNM, TGA, Sun Raster
  audio/         WAV (PCM 8/16 Bit, RIFF-INFO), AU (PCM, µ-law), AIFF
  video/         AVI (Motion-JPEG, unkomprimiert, mit Ton), QuickTime (MOV)
  dokumente/     TXT, CSV, HTML, RTF, XML, GPX, PDF
  fehlerfaelle/  leer, abgeschnitten, falsche/fehlende Endung, beschädigt, unbekannt, Grenzfall, Dublette
  varianten/     Prüfbilder in Formatvarianten für die ORDX-Bildleser (Nachtrag 3b, nicht Teil des Archivs)
```
