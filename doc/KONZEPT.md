# ORD_DEMO – Konzept

Stand: 20.12.2026 (Stufe 3a)

## Ziel

Ein Beispielschema, das Oracle Multimedia (ORDSYS) auf Oracle 21c so weit ausreizt, wie es geht – als Datengrundlage für ORD_Studio. Was Oracle entfernt hat, baut ein eigenes Code-Schema nach. Inhalt ist ein **Küstenarchiv** mit Bildern, Tönen, Videos und Dokumenten.

## Ausgangslage

Oracle Multimedia ist seit 19c ohne Support, die Implementierung wurde entfernt. Typen und Pakete stehen weiter im Dictionary, Aufrufe enden in Exceptions. Ganz entfernt wird die Komponente ORDIM erst beim Upgrade auf 26ai.

Befund auf PDBORCL (Details in [pruefung/stufe0a.md](pruefung/stufe0a.md), [pruefung/stufe0b.md](pruefung/stufe0b.md) und [pruefung/stufe0c.md](pruefung/stufe0c.md)):

- ORDIM, JAVAVM, CATJAVA, XML, XDB, CONTEXT und SDO: alle 21.3, VALID
- ORDSYS: 446 Typen, 15 Typ-Bodies, 24 Packages (18 mit Body), keine Java-Klassen
- **Container funktionieren:** ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc und SI_StillImage lassen sich anlegen, befüllen und lesen → **Weg A bestätigt**
- OJVM: JDK 1.8.0_301, headless, ImageIO, Java Sound und XML-Parser vorhanden
- PUBLIC hat EXECUTE auf alle ORDSYS-Typen und -Pakete → keine Extra-Rechte nötig
- ORDX ist frei; ORD_DEMO existiert bereits, ist aber leer
- **Keine einzige Methode läuft mehr** (Stufe 0c als ORD_DEMO): alle Konstruktoren mit Logik, alle Lese- und Verarbeitungsmethoden, alle relationalen Pakete und SI-Funktionen werfen `User-Defined Exception` → jede Logik kommt aus ORDX
- Das SQL/MM-Informationsschema (17 Bildformate, Wandlungen, Merkmale, Thumbnail-Formate) ist lesbar und dient ORDX als Katalog

Gegenüberstellung im Detail: [KOMPATIBILITAET.md](KOMPATIBILITAET.md)

## Entscheidungen (20.12.2026)

| Thema | Entscheidung |
|---|---|
| Schemata | getrennt: **ORDX** (Code) und **ORD_DEMO** (Daten), nach dem Muster MDSYS/MDDATA |
| Engine | beides: Kern in der Datenbank (Java in der OJVM + PL/SQL), aufwendige Analysen in ORD_Studio |
| Repo | eigenes Git-Repo `NetBeansProjects/ORD_DEMO` |
| Testdaten | Küstenarchiv (Leuchttürme, Robben, Hafen …), komplett selbst erzeugt |
| DICOM | ausgeklammert |
| Umgebung | Oracle 21c, PDB `PDBORCL`, SRID 8307, IDs per Sequence + Trigger, Java 8 (`--release 8`) |

### Stufe 1 (20.12.2026)

| Thema | Entscheidung |
|---|---|
| Vorhandenes ORD_DEMO | wird bei der Installation gelöscht und mit schlanken Rechten neu angelegt (war leer) |
| Tablespace | eigener Tablespace `ORD_DEMO_DATA` für Tabellen und alle Medien-LOBs |
| Tabellen | eine Tabelle je Medienart + Sicht `ONLINE_MEDIA` im Stil des alten PM-Schemas |
| ORDX | reines Code-Schema ohne Anmeldung (`NO AUTHENTICATION`) |
| Medien | nur der Generator kommt ins Repo, `media/` wird nicht eingecheckt |

Umsetzung dazu:

- Ein Installationslauf als SYS; Objekte in ORDX und ORD_DEMO entstehen über `ALTER SESSION SET CURRENT_SCHEMA`. Kein Passwort steht in einer Datei.
- ORDX ist eine Bibliothek wie ORDSYS: Sie arbeitet auf übergebenen Objekten und kennt die Tabellen von ORD_DEMO nicht.
- Art-Kopplung deklarativ: Jede Detailtabelle hat eine feste Spalte `ART` und einen Fremdschlüssel `(MEDIUM_ID, ART)` auf `KA_MEDIUM`.
- SecureFiles ohne COMPRESS/DEDUPLICATE, weil diese die Option Advanced Compression erfordern.
- Räumliche Metadaten und Indizes für `KA_ORT` folgen erst in Stufe 7.

### Stufe 2 (20.12.2026)

| Thema | Entscheidung |
|---|---|
| Projektform | eigenes NetBeans-Projekt `tools/MedienGenerator`, Paket `com.dan.orddemo.generator`, Kommandozeile, ohne FStyle, Java 8 |
| Manifest | `media/manifest.json` mit Sammlungen, Orten und je Medium den Sollwerten (MIME, Format, Inhalts-/Kompressionsformat, Maße, Bytes, SHA-256, Metadaten) |
| Sonderformate | TIFF, Netpbm, TGA und Sun Raster werden mit erzeugt, damit die ORDX-Leser Prüffälle haben |
| Metadaten | EXIF mit GPS (JPEG) und XMP (JPEG, PNG); kein IPTC |
| Orte | acht Orte mit gerundeten Koordinaten (siehe `Ort.java`) |
| Teilstufen | 2a Grundgerüst, Manifest, Bilder · 2b Audio · 2c Video, Dokumente, Fehlerfälle |

Umsetzung dazu:

- Alle Zufallswerte stammen aus einem festen Startwert je Medium; zwei Läufe erzeugen byte-gleiche Dateien.
- Format-, Inhalts- und Kompressionskennungen folgen Oracle Multimedia (`JFIF`, `PNGF`, `24BITRGB`, `PACKBITS` …).
- EXIF-Texte sind ASCII (Umlaute umschrieben), XMP ist UTF-8.
- Audio (2b): 15 Klänge in WAV, AU und AIFF, eigene Schreiber; Metadaten als RIFF-INFO (ISO-8859-1), AU-Anmerkung (UTF-8) und AIFF-Textblöcke (ASCII). Der Zeichensatz steht im Manifest.
- AIFF-Textblöcke werden auf gerade Länge gebracht, weil Java Sound das Füllbyte sonst nicht überspringt; die spezifikationstreue Variante kommt in 2c als Grenzfall dazu.
- Die Klangsynthese rechnet mit `StrictMath`, damit die Bytes auf jedem Rechner gleich sind. PNG-Bytes können zwischen Java-Installationen abweichen (zlib), Pixel und Metadaten nicht.
- Video (2c): 6 Filme, AVI und QuickTime selbst geschrieben – Motion-JPEG, unkomprimiertes DIB (24 Bit, Zeilen auf 4 Byte aufgefüllt) und zwei AVIs mit PCM-Tonspur; beim Gewitter liegen die Donner im Ton hinter den Blitzen im Bild. Metadaten: RIFF-INFO (AVI), QuickTime-Benutzerdaten mit Ort nach ISO 6709 (MOV).
- Dokumente (2c): 10 Begleittexte in TXT, CSV, HTML, RTF, XML, GPX und PDF, in UTF-8 (mit und ohne BOM), ISO-8859-1 und Windows-1252, mit LF und CRLF. Inhalte fiktiv und als fiktiv gekennzeichnet. Je Dokument stehen Suchbegriffe im Manifest – für den Volltexttest in Stufe 7. PDFs selbst geschrieben, Ströme unkomprimiert (gleiche Bytes überall).
- Fehlerfälle (2c): 14 Dateien, jede mit Fehlerart und Erwartung (`OK`, `WARNUNG`, `FEHLER`) im Manifest – das ist der Prüfmaßstab für die Formaterkennung in Stufe 3 und das Laden in Stufe 4.
- Software-Angabe in allen Medien ohne Stand („ORD_DEMO MedienGenerator“), damit sich Dateien nicht mit jedem Generator-Stand ändern.

### Stufe 3 (20.12.2026)

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Java in die DB | Der Build schreibt die Java-Quellen in ein eingechecktes SQL-Skript (`install/20_ordx/21_ordx_java.sql`), die OJVM kompiliert selbst; die Installation bleibt ein SQL*Plus-Lauf. Java-Quellen reines ASCII |
| 2 | Projekt | NetBeans-Projekt `java/ORDX_Engine`, Paket `com.dan.ordx`; der Kern kommt ohne Oracle-Klassen aus (später als JAR in ORD_Studio), der DB-Adapter `com.dan.ordx.db` ist getrennt |
| 3 | Java → PL/SQL | JSON mit denselben Schlüsseln wie `soll` im Manifest, dazu `status`, `befunde`, `fehlernummer`; PL/SQL setzt daraus die ORDSYS-Attribute |
| 4 | Lesen | eigene Kopf-Leser für alle Formate; Prüftiefe STRUKTUR (Standard) und VOLL (zusätzlich dekodieren); Lesen blockweise mit Puffer |
| 5 | Dekoder | TIFF, Netpbm, TGA, Sun Raster schon in 3b; Generator-Nachtrag: Pixel-Prüfsumme für verlustfreie Bilder im Manifest |
| 6 | Fehler | Befunde OK/WARNUNG/FEHLER mit festen Codes (`ORDX-nnnn`); `set_properties` wirft nur bei FEHLER (ORA-20701 bis -20709); `ORDX_FORMAT` wirft nie; Endungsregel: der Inhalt gewinnt, ohne Signatur gilt die Text-Erkennung nur bei Text-Endung oder ohne Endung |
| 7 | Rechte | Engine mit `AUTHID CURRENT_USER` wie ORDSYS: Dateien liest ORDX mit den Rechten des Aufrufers; ORDX hat kein READ auf `ORD_DEMO_MEDIEN` |
| 8 | Namen | Ersatz für Oracle-Methoden heißt wie bei Oracle (`ordx_source.get_source_name` …), Neues ohne Vorbild deutsch (`erkennen`, `pruefen`, Befunde) |

Teilstufen: **3a** Fundament der Engine, Formaterkennung, `ORDX_SOURCE`, `ORDX_FORMAT` · **3b** Bildleser und Dekoder, `ORDX_IMAGE` · **3c** Ton, Film, Dokument, `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC`, Version 0.3.0.

Befunde des OJVM-Rauchtests (3a, Details in [pruefung/stufe3a.md](pruefung/stufe3a.md)) und was daraus folgt:

| Befund | Folge |
|---|---|
| SQL*Plus liest eine Zeile, die mit `@` beginnt, als Skriptaufruf – auch mitten in einem Block oder Textliteral – und beendet sich bei `WHENEVER OSERROR` | Der SQL-Export lässt reine Annotationszeilen (`@Override`) weg und lehnt jede andere Zeile mit `@` oder `#` am Anfang ab |
| Der Quellparser der OJVM (aus SQLJ-Zeiten) kennt keine Default-Methoden in Interfaces (ORA-29536); Lambdas, Methodenreferenzen, Streams, try-with-resources gehen | Keine Default-Methoden; der SQL-Export lehnt sie ab. `Quelle` ist eine abstrakte Klasse |
| Bei `AUTHID CURRENT_USER` sucht die OJVM die Java-Klasse im Schema des Aufrufers (ORA-29540) | Die Einstiegsklasse `com/dan/ordx/db/OrdxDb` bekommt ein öffentliches Synonym und EXECUTE – wie Oracles eigene Java-Klassen; die übrigen Klassen erreicht sie intern |
| Java mit ORDX-Rechten darf eine vom Aufrufer geöffnete Datei nicht einmal prüfen (ORA-22285) | Weg „DEFINER-Java“ verworfen; Entscheidung 7 gilt wie geplant |
| SHA-256 in Java braucht in der OJVM 18 s für 3,5 MB (interpretiert) | Prüfsummen rechnet `DBMS_CRYPTO` im DEFINER-Paket `ORDX_INTERN`; ORDX hat EXECUTE darauf |
| Ein `switch` über ein Enum scheitert beim Übersetzen in der OJVM: Die versteckte Hilfsklasse (`Name$1` mit der SwitchMap) kann sie nicht ablegen („error while writing … destination for …“, Installation 3a, 1. Lauf) | Kein `switch` über Enums, sondern `if`; der SQL-Export lehnt `case`-Marken mit Bezeichnern ab |
| `Enum.valueOf` scheitert in der OJVM mit den Rechten des Aufrufers (sucht per Reflexion; Selbsttest 3a, 1. Lauf: `tiefe=voll` und `art=AUDIO` abgewiesen); `values()` geht | Kein `valueOf` auf Enums, sondern eine Schleife über `values()`; der SQL-Export prüft das |
| Vorwärtsverweise und Zyklen zwischen Quellen übersetzt die OJVM | Der Export ordnet trotzdem nach Abhängigkeiten (Zyklen sind ein Fehler) |
| BFILEs lesen Unterordner (`bilder/b01.jpg`) | ein Directory für alle Medien genügt |
| ImageIO (lesen, schreiben, Graphics2D) und Java Sound laufen headless; die OJVM speichert übersetzten Code dauerhaft (JPEG 1,4 s beim ersten Lauf, danach 42 ms) | Grundlage für 3b und Stufe 5 |
| Rückgabe aus Java höchstens 32.767 Byte | JSON ist reines ASCII (`\uXXXX`), höchstens 32.000 Zeichen |

### Stufe 3b (20.12.2026)

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Formatvarianten | Generator-Nachtrag mit 20 Prüfbildern in `media/varianten/` (im Manifest `"variante": true`), damit jeder Leserzweig einen Prüffall hat |
| 2 | Pixel-Prüfsumme | `pixel_sha256` = SHA-256 über das erste Einzelbild als RGBA, 8 Bit je Kanal, Zeilen von oben; mehr als 8 Bit: die oberen 8 Bit; nur verlustfreie Formate. Der Generator rechnet aus den Werten, die er schreibt |
| 3 | JPEG in STRUKTUR | Segmentkette und EOI am Ende; die Entropiedaten durchläuft erst VOLL. PNG-CRC bleibt in STRUKTUR |
| 4 | TIFF-Dekoder | ohne Kompression, PackBits, LZW (mit Prädiktor), Deflate; 1/2/4/8/16 Bit, Graustufen, RGB, Palette, je mit Alpha. CCITT, JPEG, Kacheln, CMYK: Eigenschaften ja, VOLL warnt (ORDX-0207) |
| 5 | Warnungen aus `set_properties` | Überladung mit `p_ergebnis OUT` (JSON, wirft nicht); `letztes_ergebnis` bleibt |
| 6 | `setProperties(description)` für Fremdbilder | nicht in 3b |

Kennungen des Inhaltsformats (`contentFormat`) nach dem Schema von Oracle Multimedia: Bittiefe des ganzen Pixels, dann die Art – `1BITMONOCHROME`, `{n}BITGRAYSCALE` (mit Alpha `…A`), `{n}BITRGB`, `{n}BITRGBA`, `{n}BITCMYK`, Palette `{n}BITLUTRGB` bzw. `LUTGRAY` mit `T` (eine transparente Farbe) oder `A` (Alphawerte). Kompression wie in Oracles Tabelle der Bildformate, z. B. `JPEG-PROGRESSIVE`, `DEFLATE-ADAM7`, `GIFLZW-INTERLACED`, `BMPRLE`, `LZWHDIFF` (LZW mit Prädiktor), `RAW`/`ASCII` (Netpbm). Der Nachtrag berichtigt danach zwei Sollwerte im Manifest: GIF mit Zeilensprung und binäres Netpbm (Details in [pruefung/stufe3b.md](pruefung/stufe3b.md)).

Befunde beim Bau von 3b:

| Befund | Folge |
|---|---|
| ImageIO schreibt GIF standardmäßig mit Zeilensprung | Sollwert der Archiv-GIFs ist `GIFLZW-INTERLACED` |
| PNG-Bytes des Generators hängen vom zlib des Betriebssystems ab, alle anderen Dateien sind überall gleich | Pixel-Prüfsumme ist davon unabhängig; Datei-Prüfsumme kommt je Rechner ins Manifest |
| ImageIO wendet tRNS bei PNG-Graustufen und -RGB erst ab Java 11 an | ORDX wendet tRNS selbst an (Java 8 in der OJVM = Java 21 außerhalb) |
| `BufferedImage.getRGB` rechnet Graustufen über den linearen Farbraum um | Pixel aus den Abtastwerten des Rasters und der Palette |
| SHA-256 über Pixel wäre in der OJVM zu langsam (3a) | Java schreibt die Pixel in einen temporären BLOB, `DBMS_CRYPTO` rechnet |
| Der SQL-Export lehnt Zyklen zwischen Quellen ab | gemeinsames TIFF-Modell in eigener Klasse |
| Ein `EMPTY_BLOB()` in einer PL/SQL-Variablen lässt sich aus Java nicht lesen („ungültiger leerer LOB-Vorgang“, Selbsttest 3b, 1. Lauf); `DBMS_LOB.GETLENGTH` liefert 0 | `ORDX_FORMAT` gibt der Engine bei Länge 0 einen leeren temporären BLOB |
| Volle Prüfung in der OJVM: 62 Bilder in 8,3 s, PNG bis 0,6 s je Bild; Java schreibt die Pixel in einen temporären BLOB, `DBMS_CRYPTO` rechnet | trägt, auch beim ersten Lauf |

### Stufe 3c (20.12.2026)

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Formatumfang | die Archivformate WAVE, AUFF, AIFF, AVI, MOOV, PDF und die Textformate, dazu AIFC (im AIFF-Leser) und MP4/M4A (im QuickTime-Leser). Eigenschaften für alle Kodierungen; dekodiert wird, was Java ohne fremde Bibliothek kann: PCM 8–32 Bit, Gleitkomma, µ-law, A-law, JPEG, DIB, unkomprimierte Bilder. Andere Kodierungen (ADPCM, H.264, AAC …): Eigenschaften ja, VOLL warnt |
| 2 | Generator-Nachtrag | 22 Prüfdateien P21–P42 in `media/varianten/` (10 Töne, 6 Filme, 6 Dokumente) und 5 Fehlerfälle F15–F19; die Archivmedien bleiben Byte für Byte gleich |
| 3 | Kennungen | `encoding` und `compressionType` mit Oracles Kennungen: WAV `MS_PCM`, `MULAW`, `ALAW`, `IEEE_FLOAT`, `DVI_ADPCM` …, AIFF `TWOS`, AIFC die Kennung aus COMM in Großbuchstaben (`SOWT`, `FL32` …), AU `LINEAR`, `MULAW`, `ALAW`, `FLOAT` …; die Kodierung nach Java Sound bleibt als JSON-Schlüssel `kodierung`. Der Nachtrag berichtigt `kompression` der Archivklänge |
| 4 | Einheiten | `audioDuration`/`videoDuration` ganze Sekunden, kaufmännisch gerundet (genau: `dauer_ms`); `frameRate` gerundet (genau als Bruch: `bildrate_genau`, z. B. `30000/1001`); AVI-Bildrate aus `strh` (dwRate/dwScale); `sampleSize` = Bit je Abtastwert; `numberOfColors` = Palettengröße, sonst 2^Farbtiefe (höchstens 2^24); `frameResolution` = Punkte je Zoll, wenn die Datei sie nennt (QuickTime `stsd`, AVI `biXPelsPerMeter`), sonst NULL; `bitRate` = mittlere Datenrate aus den Datenblöcken aller Spuren |
| 5 | comments | XML im eigenen Namensraum `urn:ordx:medium:1` (Wurzel `medium`): Eigenschaften, die Metadatenfelder der Datei im Wortlaut, Befunde. Java schreibt in einen temporären CLOB; ein XML-Schema wird erst mit Stufe 7 registriert. Der Selbsttest listet die XML-Schemata von ORDSYS (INFO) |
| 6 | VOLL | Ton: alle Abtastwerte dekodieren, `ton_sha256` über die Werte als 16 Bit (siehe [stufe3c.md](pruefung/stufe3c.md)); Film: alle Einzelbilder dekodieren, `pixel_sha256` des ersten Einzelbilds bei verlustfreien Filmen, `ton_sha256` der Tonspur. In der DB schreibt Java in temporäre BLOBs, `DBMS_CRYPTO` rechnet |
| 7 | Abgeschnittene Medien | Eigenschaften aus dem, was da ist; der Wert aus dem Kopf steht im Befund und im XML; WARNUNG, solange lesbar (F08, F10, F15) |
| 8 | PL/SQL | `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC` mit den Methoden von Oracle ohne `ctx` (auch `setKnownAttributes`, `getAllAttributes` als „Name=Wert, …“, `getAttribute`, `getContentInLob`, die comment-Methoden); `process*Command` → ORA-20706; `import`/`importFrom`/`export` in Stufe 4. Neu: `pruefen` (alle drei) und `ordx_video.einzelbild(nr)` – JPEG unverändert, DIB/raw als BMP. `description` setzt nur der Aufrufer |
| 9 | Sprache | `sprache` nur aus Angaben im Dokument (HTML `lang`, `xml:lang`, RTF `\deflang`/`\lang`, PDF `/Lang`, XMP `dc:language`); Erkennung am Text kommt mit dem Volltext in Stufe 7 (Option AUTO_FILTER). Der Prüflauf vergleicht `sprache` ohne Angabe im Dokument erst dann |

Befunde beim Bau von 3c (Details in [pruefung/stufe3c.md](pruefung/stufe3c.md)):

| Befund | Folge |
|---|---|
| Java Sound (auch in der OJVM) kennt kein WAVE_FORMAT_EXTENSIBLE mit 24 Bit, liest keine Metadaten und meldet ein abgeschnittenes WAV nicht | eigene Leser und eigener Dekoder für PCM, Gleitkomma, µ-law und A-law (G.711); Java Sound wird nicht gebraucht |
| ffmpeg dekodiert alle Prüftöne und Filmtonspuren zu denselben 16-Bit-Werten wie Generator und ORDX (`ton_sha256` 28 von 28 gleich), das erste Einzelbild von V06, P32, P35 zu denselben Pixeln | Regeln der Ton-Prüfsumme bestätigt; G.711 nach der Referenz `g711.c` |
| poppler und qpdf geben bei F15 auf („Couldn’t find trailer dictionary“) | ORDX sucht die Objekte selbst (ORDX-0506, WARNUNG) und liest Seiten und Infoverzeichnis trotzdem |
| Die Zeichenfolge `~'` beendet im SQL-Skript ein Java-Quelltextstück (`q'~…~'`) | der Export lehnt sie ab; der ASCII85-Dekoder prüft das Endezeichen als Zahl (0x7E) |
| Private verschachtelte Klassen erzeugen beim Übersetzen eine versteckte Hilfsklasse `Name$1` (Zugriffskonstruktor) – wie die, an der die OJVM beim `switch` über Enums scheiterte | vorsorglich vermieden: verschachtelte Klassen ohne `private`; außer der bekannten in `PufferQuelle` gibt es keine `Name$1` |
| Belastungstest (73.226 Läufe mit abgeschnittenen und verfälschten Ton-, Film- und Dokumentdateien) fand zwei Lücken: eine Ausnahme des PDF-Parsers aus einem beschädigten Objektstrom und einen XML-Zeichensatz, den der Parser nicht kennt | beide abgefangen und als Befund gemeldet; danach kein interner Fehler mehr |
| MP4 ohne Bildspur ist Ton (`audio/mp4`), die Marken M4A/M4B/M4P ebenso; 3GP und HEIF bleiben nicht unterstützt | Formatkatalog mit 27 Einträgen; die Kennung MP4 steht zweimal (Ton und Film), Spalte `NAME` der Sicht `ORDX_FORMATE` ist eindeutig |

## Architektur

```
                 ┌──────────────┐
                 │  ORD_Studio  │  Swing im F-Style, JDBC mit eigenem SQLData-Mapping
                 └──────┬───────┘
              liest     │     ruft auf
          ┌─────────────┴─────────────┐
          ▼                           ▼
   ┌────────────┐    EXECUTE    ┌────────────┐
   │  ORD_DEMO  │ ────────────► │    ORDX    │  PL/SQL-API + Java in der OJVM
   │   Daten    │               │   Engine   │
   └─────┬──────┘               └─────┬──────┘
         │ Spaltentypen               │ füllt und verarbeitet
         ▼                            ▼
   ┌──────────────────────────────────────────┐
   │  ORDSYS (Oracle): ORDImage, ORDAudio,    │
   │  ORDVideo, ORDDoc, ORDSource, SI_*       │
   └──────────────────────────────────────────┘
```

- **Weg A (erwartet):** ORD_DEMO nutzt die ORDSYS-Typen als Spaltentypen. ORDX füllt deren Attribute und übernimmt die Verarbeitung.
- **Weg B (Rückfall):** Taugen die Typen nicht mehr als Container, stellt ORDX eigene Typen mit gleichen Signaturen bereit. Am Aufbau ändert sich nichts.

Zum Namen: Oracle hat seine Quell-Plug-ins früher als `ORDPLUGINS.ORDX_*` geführt (z. B. `ORDX_FILE_SOURCE`). ORDX passt also ins Bild; der Name ist frei (Stufe 0b).

## Funktionsumfang

1. **Typen vollständig:** ORDImage, ORDAudio, ORDVideo, ORDDoc über ORDSource mit den Quellarten LOCAL (BLOB) und FILE (BFILE über DIRECTORY); HTTP nur als Verweis.
2. **Zwei Schnittstellen:** objektbasiert (Methoden der Typen) und relational (BLOB + Pakete im Stil von `ORD_IMAGE`, `ORD_AUDIO` …) nebeneinander.
3. **SQL/MM Still Image:** `SI_StillImage` mit `SI_AverageColor`, `SI_ColorHistogram`, `SI_PositionalColor`, `SI_Texture`; Ähnlichkeitssuche; Abgleich der Farbhistogramme mit den COLOR_ADMIN-Paletten.
4. **Process-Sprache:** Teilmenge der ORDImage-Befehle (scale, rotate, cut, mirror, flip, fileFormat, contentFormat, quantize …) plus Wasserzeichen; Thumbnails; jede Ableitung mit Herkunft und Befehl, daraus ein Ableitungsbaum.
5. **Metadaten:** EXIF, IPTC und XMP als XMLType; GPS-Position als `SDO_GEOMETRY` (8307); CTX-Index auf die Metadaten als Brücke zu CTX Studio.
6. **Migrationsspur:** jedes Medium zusätzlich als SecureFile-BLOB mit Metadaten im JSON-Typ von 21c; Vergleichssichten „klassisch – modern“.
7. **Kompatibilitätsmatrix:** Selbsttest über alle ORDSYS-Methoden mit dem Ergebnis läuft / wirft (mit Fehlercode) / durch ORDX ersetzt.

## Engine-Aufteilung

| In der Datenbank (ORDX) | In ORD_Studio |
|---|---|
| Formaterkennung über Magic Bytes | Wiedergabe von Audio und Video |
| Eigenschaften aller vier Medienarten | Wellenform und Spektrum |
| Thumbnails, Process-Befehle, Wasserzeichen | tiefe Analyse von Videocontainern |
| Farbmerkmale, Textur, Ähnlichkeit | interaktive Vorher/Nachher-Ansichten |
| Metadaten lesen (EXIF, IPTC, XMP) | |

Die OJVM liest und schreibt Bilder ohne Bildschirm (headless): ImageIO für JPEG, PNG, GIF und BMP, Graphics2D zum Verkleinern (Rauchtest 3a). Java 8 bringt keinen TIFF-Reader/-Writer mit; TIFF behandelt ORDX deshalb selbst.

## Küstenarchiv

Sammlungen: Leuchttürme · Robben (Seehund, Kegelrobbe) · Hafen und Schiffe · Strand und Dünen · Wetter und Himmel · Möwen und Seevögel

Alle Medien erzeugt ein eigener Generator (Stufe 2) – reproduzierbar und frei von fremden Rechten.

| Art | Formate | Erzeugung |
|---|---|---|
| Bilder | JPEG (mit EXIF und GPS), PNG, GIF, TIFF, BMP | in Java2D gemalt, maritimer Stil; TIFF und EXIF selbst geschrieben |
| Audio | WAV, AU, AIFF; Prüftöne auch AIFC, WAV 24 Bit/Gleitkomma/µ-law/A-law/IMA-ADPCM | synthetisch: Brandung, Nebelhorn, Nebelsignal, Möwen, Robben, Glockenboje, Kutter, Sturm, Gewitter, Regen |
| Video | AVI (Motion-JPEG, unkomprimiert, mit Ton), QuickTime; Prüffilme auch AVI mit Palette und OpenDML-Index, MP4 | Leuchtfeuer, Brandung, Möwen, Kutter, Gewitter, Robben-Zoom; Container selbst geschrieben |
| Dokumente | TXT, CSV, HTML, RTF, XML, GPX, PDF | Logbuch, Gezeitentafel, Robbenzählung, Begleittexte, Protokoll, Wetterdaten, Wanderstrecke, Merkblatt, Postkarte |
| Fehlerfälle | leer, abgeschnitten, falsche/fehlende Endung, beschädigt, unbekannt, Grenzfall, Dublette | aus Archivmedien abgeleitet |

Umfang mit Stufe 2: 87 Medien (42 Bilder, 15 Klänge, 6 Filme, 10 Dokumente, 14 Fehlerfälle), zusammen 41 MB. Dazu die Prüfdateien in Formatvarianten, die nicht zum Archiv gehören: 20 Prüfbilder (Nachtrag 3b), 10 Prüftöne, 6 Prüffilme, 6 Prüfdokumente und 5 weitere Fehlerfälle (Nachtrag 3c) – zusammen 134 Medien, 46 MB.

## Datenmodell

### Seit Stufe 1

```
KA_SAMMLUNG 1 ──< KA_MEDIUM >── 0..1 KA_ORT
                     │ (MEDIUM_ID, ART)
      ┌──────────────┼───────────────┬────────────────┐
   KA_BILD       KA_AUDIO        KA_VIDEO        KA_DOKUMENT
   ART='BILD'    ART='AUDIO'     ART='VIDEO'     ART='DOKUMENT'
```

| Tabelle | Inhalt |
|---|---|
| `KA_SAMMLUNG` | Themen (Leuchttürme, Robben, Hafen …) mit Kürzel und Kennfarbe |
| `KA_ORT` | Fundorte mit `SDO_GEOMETRY`, geprüft auf Punkt und SRID 8307 |
| `KA_MEDIUM` | Kopfsatz: Art, Titel, Sammlung, Ort, Aufnahmezeit, Dateiname, Prüfsumme, Status |
| `KA_BILD` | `bild` und `vorschau` (ORDImage), `stillimage` (SI_StillImage) |
| `KA_AUDIO` | `audio` (ORDAudio) |
| `KA_VIDEO` | `video` (ORDVideo), `standbild` (ORDImage) |
| `KA_DOKUMENT` | `dokument` (ORDDoc) |
| Sicht `KA_MEDIUM_UEBERSICHT` | alle Medien flach, Kenndaten direkt aus den ORDSYS-Attributen |
| Sicht `ONLINE_MEDIA` | eine Zeile je Medium mit allen Objektspalten, im Stil von `PM.ONLINE_MEDIA` |

Status eines Mediums: `NEU` → `GELADEN` → `ANALYSIERT` oder `FEHLER`.

### Spätere Stufen

| Tabelle | Inhalt | Stufe |
|---|---|:---:|
| `KA_ROH` | dieselben Medien als nackte BLOBs (relationale Schnittstelle) | 4 |
| `KA_ABLEITUNG` | Herkunft und Process-Befehl jeder Variante | 5 |
| `KA_METADATEN` | EXIF, IPTC, XMP als `XMLType` | 7 |
| `KA_MODERN` | SecureFile-BLOB + `JSON` (Migrationsspur) | 8 |

Offen für Stufe 6: Ob `stillimage` eine Kopie des Bildinhalts trägt oder nur die Merkmale.

## Stufenplan

| Stufe | Inhalt | Ergebnis |
|---|---|---|
| 0 | Prüfung: Komponenten (0a), Inventar und Container-Test als SYS (0b), Methoden-Test als normaler Benutzer (0c) | Ausgangslage, erste Kompatibilitätsmatrix |
| 1 | Fundament: Benutzer ORDX und ORD_DEMO, Rechte, DIRECTORY, Kern-Tabellen, Installations- und Deinstallationsgerüst | leeres, installierbares Schema |
| 2 | Medien-Generator (Java 8, außerhalb der Datenbank) | Küstenarchiv-Medien in `media/` |
| 3 | ORDX-Kern: OJVM-Test, Formaterkennung, Eigenschaften für Bild, Audio, Video, Dokument | Ersatz für `setProperties` |
| 4 | Laden und Befüllen: Import über BFILE, Objekt- und relationale Spur | gefülltes Küstenarchiv |
| 5 | Process-Sprache, Thumbnails, Wasserzeichen, Ableitungsbaum | Ersatz für `process` |
| 6 | SQL/MM Still Image: Merkmale, Ähnlichkeitssuche, COLOR_ADMIN-Brücke | „finde ähnliche Bilder“ |
| 7 | Metadaten: EXIF/IPTC/XMP, GPS als Geometrie, CTX-Index | Karte und Volltext |
| 8 | Migrationsspur: SecureFiles + JSON, Vergleichssichten | klassisch und modern nebeneinander |
| 9 | Selbsttest als Paket, Kompatibilitätsmatrix, Dokumentation | Version 1.0 |

ORD_Studio bekommt einen eigenen Stufenplan, sobald Stufe 4 steht – dann gibt es etwas zu zeigen.

## Offene Punkte

- Stufe 1 ist abgeschlossen (24/24). Ein einmaliger ORA-22288 beim Lesen des Medienordners ließ sich nicht wiederholen – beim Laden in Stufe 4 im Blick behalten. In den Rauchtests der Stufe 3a trat er nicht mehr auf.
- Stufe 6: Inhalt von `stillimage` – Kopie des Bildes oder nur Merkmale?
- Erledigt in 3c: Zeichensatz der Metadaten je Format (RIFF-INFO, AU-Anmerkung, AIFF-Textblöcke, QuickTime-Benutzerdaten in Mac Roman), AIFF-Füllbytes, Datenlänge abgeschnittener WAV (F08) und AVI ohne Index (F10). Erledigt in 3b: Zeilenauffüllung bei Sun-Raster-RLE, EOI-Prüfung bei JPEG (F02).
- Stufe 7: `sprache` aus dem Text (8 Dokumente ohne Sprachangabe), XML-Schema für comments registrieren (Namensraum `urn:ordx:medium:1`), Abgleich mit den XML-Schemata von ORDSYS.
- Stufe 4: `import`, `importFrom`, `export` für alle vier Typen; die Dublette F14 erkennen.
