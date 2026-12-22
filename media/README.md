# media/

Ablage der Küstenarchiv-Medien. Die Datenbank liest diesen Ordner über das Directory `ORD_DEMO_MEDIEN` (nur lesend).

Die Medien werden **nicht eingecheckt**: Der Medien-Generator (`tools/MedienGenerator`) erzeugt sie reproduzierbar neu. Im Repo liegt nur diese Datei – der Selbsttest von Stufe 1 prüft über sie, ob das Directory auf den richtigen Ordner zeigt.

```
media/
  manifest.json  Sammlungen, Orte und je Medium die Sollwerte (Format, Maße, Bytes, SHA-256, Pixel- und Ton-SHA-256 …)
  bearbeitung.json  ab 5a: Proben und Sollwerte der Bildwerkstatt (vom Prüflauf der Engine)
  ableitungen.json  ab 5c: Rezepte der Demo-Ableitungen, Sollwerte aller Ableitungen (vom Prüflauf der Engine)
  merkmale.json  ab 6a: Merkmale und Scores (vom Prüflauf der Engine)
  metadaten.json ab 7a: Metadaten aller Bilder, SHA-256 des XML (vom Prüflauf der Engine); die Sollwerte des
                 Generators stehen im Manifest je Bild unter "metadaten"; ab 7b je GPX-Dokument unter
                 "spur" (Name, Punkte, Wegpunkte, Länge in Metern, Beginn, Ende)
  texte.json     ab 7c: Zeichen, Wörter und SHA-256 des Textes je Dokument (vom Prüflauf der Engine); die
                 Sollwerte des Generators stehen im Manifest je Dokument unter "text" (Wörter, SHA-256 der
                 Wortfolge)
  bilder/        JPEG (EXIF/GPS, XMP), PNG (XMP), GIF, BMP, TIFF, PBM/PGM/PPM/PNM, TGA, Sun Raster
  audio/         WAV (PCM 8/16 Bit, RIFF-INFO), AU (PCM, µ-law), AIFF
  video/         AVI (Motion-JPEG, unkomprimiert, mit Ton), QuickTime (MOV)
  dokumente/     TXT, CSV, HTML, RTF, XML, GPX, PDF
  fehlerfaelle/  leer, abgeschnitten, falsche/fehlende Endung, beschädigt, unbekannt, Grenzfall, Dublette (F01–F19)
  varianten/     Prüfdateien in Formatvarianten für die ORDX-Leser, nicht Teil des Archivs:
                 Prüfbilder P01–P20 (Nachtrag 3b), Prüftöne P21–P30, Prüffilme P31–P36,
                 Prüfdokumente P37–P42 (Nachtrag 3c), Prüfbilder für die Metadaten P43–P51 (Nachtrag 7a)
```
