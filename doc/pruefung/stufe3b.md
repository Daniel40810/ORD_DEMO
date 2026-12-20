# Stufe 3b – Bildleser, Dekoder, Pixel-Prüfsumme, ORDX_IMAGE

Stand 20.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 3b“.

> **Ergebnis: bestanden.** Installation in Ordnung (42 Java-Quellen, Engine 0.3.0-3b), Selbsttest Stufe 1 **24/24**, Teil 92 **124 OK, 0 FEHLER, 1 INFO** (Manifest-Abgleich **107 von 107**), Teil 93 **153 von 153** – alle 62 Bilder mit `set_properties` wie im Soll, volle Prüfung 62/62, alle **40 Pixel-Prüfsummen gleich**. Lauf vom 20.12.2026, 06:24 (2. Lauf). Protokolle: [stufe3b_install.txt](stufe3b_install.txt), [stufe3b_selbsttest.txt](stufe3b_selbsttest.txt)
>
> Außerhalb der Datenbank: Prüflauf 107/107 unter Java 21 und Java 8 und auf Daniels Rechner, Gegenprobe mit Pillow 40/40, Grenzfälle Bild 36/36, Erkennung 39/39, Belastungstest 4.812 Läufe ohne internen Fehler.

## Was 3b liefert

| Teil | Inhalt |
|---|---|
| Generator-Nachtrag | 20 Prüfbilder in `media/varianten/` (Formatvarianten, die das Archiv nicht hat), `pixel_sha256` für alle 40 verlustfreien Bilder, Manifest-Stand 3b, Schalter `"variante"` je Medium; zwei Kennungen nach Oracle berichtigt (siehe unten) |
| Bildleser | 12 Formate mit Strukturprüfung (Paket `com.dan.ordx.bild`): JFIF, PNGF, GIFF, BMPF, WBMP, TIFF, PBMF/PGMF/PPMF/PNMF, TGAF, RASF |
| Dekoder | ImageIO für JPEG, PNG, GIF, BMP; eigene für TIFF (ohne Kompression, LZW mit Prädiktor, Deflate, PackBits), Netpbm (Text und binär), WBMP, TGA (roh, RLE, Farbtabelle), Sun Raster (roh, RLE, Farbtabelle) |
| Pixel-Prüfsumme | SHA-256 über das erste Einzelbild als RGBA (siehe unten); in der DB schreibt Java die Pixel in einen temporären BLOB, `DBMS_CRYPTO` rechnet |
| PL/SQL | neues Paket `ORDX_IMAGE`; `ORDX_FORMAT` mit `tiefe=voll` und Pixel-Prüfsumme; `ORDX_ENGINE` mit zwei Aufrufen für die volle Prüfung |
| Befunde | 13 neue Codes `ORDX-0201` … `0213` |
| Selbsttest | 92 vergleicht jetzt alle Bildschlüssel und die 20 Prüfbilder; neu 93: `ORDX_IMAGE` und volle Prüfung |
| Engine | 0.3.0-3b, 42 Java-Quellen (vorher 20) |

## Prüfbilder (`media/varianten/`)

| ID | Variante | Format | Inhalt | Kompression |
|---|---|---|---|---|
| P01 | progressives JPEG | JFIF | 24BITRGB | JPEG-PROGRESSIVE |
| P02 | JPEG Graustufen | JFIF | 8BITGRAYSCALE | JPEG |
| P03 | PNG mit Zeilensprung | PNGF | 24BITRGB | DEFLATE-ADAM7 |
| P04 | PNG 16 Bit je Kanal, alle fünf Zeilenfilter | PNGF | 48BITRGB | DEFLATE |
| P05 | PNG Palette, tRNS kürzer als die Palette | PNGF | 8BITLUTRGBA | DEFLATE |
| P06 | PNG mit Alphakanal | PNGF | 32BITRGBA | DEFLATE |
| P07 | GIF ohne Zeilensprung, transparente Farbe | GIFF | 8BITLUTRGBT | GIFLZW |
| P08 | BMP 8-Bit-Palette, Zeilen aufgefüllt | BMPF | 8BITLUTRGB | NONE |
| P09 | BMP RLE8 | BMPF | 8BITLUTRGB | BMPRLE |
| P10 | BMP von oben nach unten | BMPF | 24BITRGB | NONE |
| P11 | TIFF LZW mit Prädiktor, Streifen zu 16 Zeilen | TIFF | 24BITRGB | LZWHDIFF |
| P12 | TIFF Big-Endian, 2 Seiten (RGBA Deflate mit EXIF, GPS, XMP; 4-Bit-Palette PackBits) | TIFF | 32BITRGBA | DEFLATE |
| P13 | TIFF 16-Bit-Graustufen | TIFF | 16BITGRAYSCALE | NONE |
| P14–P16 | PBM, PGM (Höchstwert 15), PPM als Text | PBMF, PGMF, PPMF | 1BITMONOCHROME, 4BITGRAYSCALE, 24BITRGB | ASCII |
| P17 | WAP-Bitmap | WBMP | 1BITMONOCHROME | NONE |
| P18 | TGA Graustufen, Ursprung unten, ohne Fußzeile | TGAF | 8BITGRAYSCALE | NONE |
| P19 | TGA Farbtabelle RLE | TGAF | 8BITLUTRGB | TARGARLE |
| P20 | Sun Raster mit Farbtabelle, ungerade Breite | RASF | 8BITLUTRGB | NONE |

Die Archivmedien bleiben Byte für Byte gleich (im Container nachgeprüft: alle 87 Dateien identisch mit dem Stand vor dem Nachtrag). Wo ImageIO Farben wählt (GIF, BMP-Palette, WBMP), liest der Generator die geschriebene Datei zurück und bricht ab, wenn ein Pixel nicht der Erwartung entspricht.

## Pixel-Prüfsumme

SHA-256 über die Pixel des **ersten Einzelbilds** (Seite 1 bei TIFF, Bild 1 bei GIF in seiner eigenen Größe) als **RGBA**, 8 Bit je Kanal, 4 Byte je Pixel, Zeilen von oben nach unten. Ohne Alphakanal ist A = 255.

- **Mehr als 8 Bit** je Kanal (PNG, TIFF 16 Bit, Netpbm 65535): die oberen 8 Bit. Die Prüfbilder P04 und P13 tragen im unteren Byte ein Muster, das deshalb nicht zählt.
- **Weniger als 8 Bit:** auf 0 … 255 gestreckt und gerundet (`(v · 255 + max/2) / max`), ebenso Netpbm mit anderem Höchstwert als 255.
- **Paletten:** Farbe aus der Palette; Transparenz aus tRNS bzw. der GIF-Grafiksteuerung (die Farbe bleibt, A = 0).
- **PNG Graustufen/RGB mit tRNS:** Die Schlüsselfarbe bekommt A = 0. ORDX wendet das selbst an, weil ImageIO es erst ab Java 11 tut.
- **BMP 32 Bit ohne Alphamaske:** A = 255 (das vierte Byte zählt nicht – wie Windows und Pillow).
- **TGA 16/32 Bit:** Alpha nur, wenn der Kopf Alpha-Bits nennt.
- **Nur verlustfreie Formate**; JPEG wird in VOLL dekodiert, hat aber keine Pixel-Prüfsumme.

ORDX liest dafür die Abtastwerte und die Palette, nicht `getRGB`: `getRGB` rechnet Graustufen über den linearen Farbraum um und rundet 16 Bit anders.

## Neue Befunde

| Code | Stufe | Gruppe (ORA) | Bedeutung |
|---|---|---|---|
| ORDX-0201 | FEHLER | 20704 | Bildkopf unvollständig |
| ORDX-0202 | FEHLER | 20704 | Endmarke fehlt (JPEG-EOI, PNG-IEND, GIF-Trailer, BMP-RLE-Ende) |
| ORDX-0203 | FEHLER | 20704 | Prüfsumme falsch (PNG-CRC) |
| ORDX-0204 | FEHLER | 20704 | Bilddaten unvollständig |
| ORDX-0205 | FEHLER | 20704 | Bildmaße unplausibel (0 oder zu groß) |
| ORDX-0206 | FEHLER | 20704 | Struktur fehlerhaft (Blockfolge, Verweise, Werte) |
| ORDX-0207 | WARNUNG | – | Bilddaten nicht dekodiert (Variante ohne Dekoder, z. B. TIFF mit CCITT, JPEG, Kacheln, CMYK) |
| ORDX-0208 | FEHLER | 20704 | Dekodieren fehlgeschlagen |
| ORDX-0209 | OK (Hinweis) | – | Daten nach dem Ende der Bilddaten |
| ORDX-0210 | WARNUNG | – | Metadaten fehlerhaft (EXIF-, GPS-Verweis, XMP) |
| ORDX-0211 | OK (Hinweis) | – | Kopfangabe weicht ab (z. B. Dateigröße im BMP-Kopf) |
| ORDX-0212 | FEHLER | 20706 | Variante nicht unterstützt (z. B. TGA Huffman, unbekannter kritischer PNG-Block) |
| ORDX-0213 | WARNUNG | – | Dekoder meldet ein Problem (ImageIO-Warnung, z. B. beschädigte JPEG-Daten) |

## Prüfungen außerhalb der Datenbank (Container)

| Prüfung | Ergebnis |
|---|---|
| Prüflauf `Prueflauf` (F6), `tiefe=voll`, Java 21 | **107 von 107**, 1.198 Vergleiche, 0,8 s – [stufe3_prueflauf.txt](stufe3_prueflauf.txt). F02, F05, F11, F12 jetzt mit Status FEHLER wie erwartet; offen sind nur Ton-, Film- und Dokumentschlüssel (3c) |
| Prüflauf unter **Java 8** (wie die OJVM) | 107 von 107, gleiche Ergebnisse |
| Gegenprobe Pixel-Prüfsumme mit **Pillow** (unabhängiger Dekoder) | 40 von 40 |
| Zweige ohne Archiv-Prüffall (30 Dateien aus Pillow und von Hand: PNG 1/2/4/16 Bit, Graustufen + Alpha, tRNS, APNG; BMP 1/4 Bit, 32 Bit; TGA grau RLE, RGBA, Palette; TIFF LZW mit Clear-Codes, Deflate + Prädiktor, Palette, 1 Bit, PackBits RGBA; Sun 1/32 Bit, Typ 3; PPM Höchstwert 1000 mit 2 Bildern) | 26 von 30 gleich; die vier übrigen wie vorgesehen: TIFF Fax4, JPEG-in-TIFF und CMYK melden ORDX-0207, BMP 32 Bit ohne Alphamaske zählt A = 255 (Pillow liest es genauso) |
| Grenzfälle Bild `test/.../BildFaelle.java` | **36 von 36** (Java 21 und 8) |
| Grenzfälle Erkennung `ErkennungsFaelle.java` | 39 von 39 (drei Fälle aus 3a nutzen jetzt gültige Kleinstbilder statt Signatur-Stummel; der Stummel ist als eigener Fall FEHLER) |
| Belastungstest: alle 76 Dateien aus `bilder/`, `varianten/` und `fehlerfaelle/` je 7-mal abgeschnitten und 25-mal mit zufällig veränderten Bytes, STRUKTUR und VOLL | 4.812 Läufe, **kein interner Fehler, keine Ausnahme** |
| SQL-Export | 42 Quellen, Regeln eingehalten; aus dem erzeugten SQL zurückgewonnen und übersetzt: dieselben 52 Klassen; keine versteckten Hilfsklassen (`Name$1`) außer der bekannten in `PufferQuelle` |
| Kompilieren gegen das echte `ojdbc11.jar` | ohne Fehler (`BLOB.setBytes`, `BLOB.truncate`) |

## Berichtigungen am Manifest

Beim Durchsehen der Archivbilder fielen zwei Kennungen auf, die nicht der Oracle-Tabelle der Bildformate folgen. Der Nachtrag berichtigt die Sollwerte, die Dateien bleiben gleich:

| Bilder | vorher | jetzt | Grund |
|---|---|---|---|
| B08, B27, B40 (GIF) | GIFLZW | **GIFLZW-INTERLACED** | ImageIO schreibt GIF standardmäßig mit Zeilensprung; Oracle unterscheidet das |
| B07, B14, B29, B35 (Netpbm binär) | NONE | **RAW** | Oracle nennt binäres Netpbm RAW, Text ASCII |

## Befunde beim Bau

| Befund | Folge |
|---|---|
| ImageIO schreibt GIF mit Zeilensprung, wenn man es nicht abschaltet | Manifest berichtigt; das Prüfbild P07 ist ohne Zeilensprung |
| PNG-Dateien des Generators unterscheiden sich zwischen Windows und Linux (zlib), alle anderen Dateien sind gleich | Pixel-Prüfsumme hängt nicht davon ab; die Datei-Prüfsumme schreibt der Generator auf jedem Rechner neu ins Manifest |
| ImageIO wendet tRNS bei PNG-Graustufen und -RGB erst ab Java 11 an | ORDX wendet es selbst an; Java 8 und 21 liefern dieselbe Prüfsumme |
| `getRGB` rechnet Graustufen über den linearen Farbraum um | Pixel aus den Abtastwerten des Rasters |
| TIFF-LZW: Der Leser liegt einen Tabelleneintrag hinter dem Schreiber („early change“) | Generator und Dekoder nach libtiff; Gegenprobe mit Pillow (libtiff) und einer Datei mit Clear-Codes |
| Der SQL-Export lehnt Zyklen ab (TiffLeser ↔ TiffDekoder) | gemeinsames Modell in `TiffVerzeichnis` |

## In der Datenbank

Ablauf: Generator neu laufen lassen (F6), `install.sql` als SYS, `selbsttest.sql` als ORD_DEMO. Protokolle: [stufe3b_install.txt](stufe3b_install.txt), [stufe3b_selbsttest.txt](stufe3b_selbsttest.txt).

### 1. Lauf

| Teil | Ergebnis |
|---|---|
| Installation | in Ordnung: 7 Tabellen, alle Objekte gültig, alle Medien-LOBs als SecureFile, 42 Java-Quellen, Engine 0.3.0-3b |
| 91 Stufe 1 | 24 von 24 |
| 92 ORDX-Kern | 123 OK, 0 FEHLER, 1 INFO. Manifest-Abgleich **107 von 107**, 1.158 Vergleiche in 1,7 s (Masse, Formate, Einzelbilder, EXIF/XMP/GPS aller Bilder und Prüfbilder; die Pixel-Prüfsumme vergleicht 93) |
| 93 Bilder | 152 von 153. `set_properties` auf alle 62 Bilder: alle Attribute wie im Soll, `check_properties` TRUE (0,7 s für alle); alle 14 Fehlerfälle mit der erwarteten ORA-Nummer bzw. Warnung; volle Prüfung **62 von 62**, alle **40 Pixel-Prüfsummen gleich** (8,3 s), auch über eine BLOB-Quelle |
| Fehler | `set_properties` auf einem leeren Bild aus `ordx_image.init` meldete ORA-20705 („BLOB-Länge: ungültiger leerer LOB-Vorgang“) statt ORA-20701 |

**Ursache:** `ordx_source.init` legt `localData` als `EMPTY_BLOB()` in einer PL/SQL-Variablen an. `DBMS_LOB.GETLENGTH` liefert dafür 0, aus Java lässt sich der Locator aber nicht lesen. **Behoben** in `ORDX_FORMAT`: Bei Länge 0 bekommt die Engine einen leeren temporären BLOB und meldet wie bei jeder leeren Quelle ORDX-0101. Teil 92 prüft den Fall jetzt zusätzlich direkt (`leere lokale Quelle`).

**Tempo in der OJVM (1. Lauf):** JPEG dekodieren 15–86 ms je Bild (ImageIO), PNG 0,1–0,6 s je Bild (Entpacken, Filter und Pixelwandlung in Java), TIFF, TGA, Sun Raster und Netpbm 0,1–0,6 s bei 640 × 480 bis 800 × 600, Prüfbilder meist unter 30 ms. Die SHA-256 über die Pixel rechnet `DBMS_CRYPTO`; der Weg über den temporären BLOB trägt.

### 2. Lauf (bestanden)

| Teil | Ergebnis |
|---|---|
| Installation | in Ordnung, 42 Java-Quellen, Engine 0.3.0-3b |
| 91 Stufe 1 | 24 von 24 |
| 92 ORDX-Kern | 124 OK, 0 FEHLER, 1 INFO; neu `leere lokale Quelle (EMPTY_BLOB)` → ORDX-0101. Manifest-Abgleich 107 von 107, 1.158 Vergleiche in 0,7 s. Die INFO-Zeile nennt die Schlüssel, die erst 3c liefert (Ton, Film, Dokument) |
| 93 Bilder | **153 von 153**: `set_properties` auf ein leeres Bild jetzt ORA-20701; `set_properties` + `check_properties` auf 62 Bilder 0,6 s; volle Prüfung 62/62 mit 40 gleichen Pixel-Prüfsummen in 8,0 s |

Die volle Prüfung ist im 2. Lauf kaum schneller (8,0 statt 8,3 s): Die Installation legt die Java-Klassen neu an, der übersetzte Code des 1. Laufs gilt dann nicht mehr. Wie viel ein späterer Lauf ohne Neuinstallation gewinnt, zeigt sich beim Laden in Stufe 4.
