# media/

Ablage der Küstenarchiv-Medien. Die Datenbank liest diesen Ordner über das Directory `ORD_DEMO_MEDIEN` (nur lesend).

Die Medien werden **nicht eingecheckt**: Der Medien-Generator (Stufe 2, `tools/`) erzeugt sie reproduzierbar neu. Im Repo liegt nur diese Datei – der Selbsttest von Stufe 1 prüft über sie, ob das Directory auf den richtigen Ordner zeigt.

Geplante Gliederung (Stufe 2):

```
media/
  bilder/        JPEG (mit EXIF/GPS), PNG, GIF, TIFF, BMP
  audio/         WAV, AU, AIFF
  video/         AVI (Motion-JPEG)
  dokumente/     TXT, HTML, RTF, XML, PDF
  fehlerfaelle/  abgeschnitten, falsche Endung, leer
```
