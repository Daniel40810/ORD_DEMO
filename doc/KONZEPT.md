# ORD_DEMO – Konzept

Stand: 22.12.2026 (Stufe 7 abgeschlossen: Metadaten, Positionen, Volltext; Stufe 8 abgeschlossen: Archiv überführt, klassisch und modern verglichen)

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

Selbsttest in der Datenbank: 0 Fehler (Teil 92 Manifest-Abgleich 134/134, Teil 93 158/158, Teil 94 155 OK + 4 INFO, alle 31 Ton- und Pixel-Prüfsummen gleich dem Soll). Für Ton, Film und Dokument hat ORDSYS kein XML-Schema – nur für Bilder (`ordimage`, `exif`, `iptc`, `xmp`) und DICOM.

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

### Stufe 4 (20.12.2026)

Teilstufen: **4a** Bibliothek – die fehlenden Methoden von ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc und die relationale Schnittstelle, ORDX 0.4.0 · **4b** Küstenarchiv laden – Lader, Dubletten, relationale Spur, Ladeprotokoll. Danach bekommt ORD_Studio seinen Stufenplan.

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Ablauf | 4a beginnt mit einem Inventarlauf (`install/00_pruefung/40_inventar_stufe4a.sql`): Signaturen aller Methoden der fünf Typen und der Pakete `ORD_IMAGE`, `ORD_AUDIO`, `ORD_VIDEO`, `ORD_DOC` aus dem Dictionary, Schema `ordimage` aus XML DB, Schreibprobe für den Exportordner. Gebaut wird nach dem Inventar, nicht nach der Doku |
| 2 | `import` bei ORDAudio und ORDVideo | Oracle-Verhalten als Standard; optional `p_set_properties => TRUE` wie bei `init` |
| 3 | Export | Directory `ORD_DEMO_EXPORT` auf `export/` im Repo (eingecheckt nur die README), READ und WRITE für ORD_DEMO; `ORD_DEMO_MEDIEN` bleibt nur lesend. Geschrieben wird mit `UTL_FILE` und den Rechten des Aufrufers; eine vorhandene Datei wird überschrieben |
| 4 | `writeToSource`, `trimSource` | lokal auf `localData`; FILE nur lesend (ORA-20706 wie Oracles Datei-Plug-in); ein LOB aus der Tabelle ohne Sperre wird wie bei `comments` durch eine temporäre Kopie ersetzt, gespeichert wird mit `UPDATE` |
| 5 | Relationale Schnittstelle | Überladungen in `ORDX_IMAGE`, `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC` mit BLOB oder BFILE als erstem Parameter; ohne `ctx` haben Oracles statische Methoden und die Pakete `ORD_*` dieselbe Signatur |
| 6 | XML aus `getProperties` | Bild im Format von Oracles Schema `ordimage` (im Selbsttest gegen das registrierte Schema validiert); Ton, Film, Dokument als ORDX-XML `urn:ordx:medium:1` wie `comments` – Oracle legt dafür keinen Aufbau fest |
| 7 | Lader | Paket `KA_LADEN` im Schema ORD_DEMO (ORDX bleibt ohne Tabellenwissen), liest `manifest.json` wie Teil 92; Aufruf über `install/laden.sql` als ORD_DEMO nach der Installation |
| 8 | Umfang des Archivs | 92 Medien: 73 Archivmedien und 19 Fehlerfälle (44,7 MB); die 42 Prüfvarianten bleiben Testmaterial |
| 9 | Ablauf je Medium | NEU → GELADEN → ANALYSIERT (mit `comments`, Warnungen in `meldung`) oder FEHLER (ORA-207xx); Commit je Medium; neue Spalte `kennung` (B01 …, eindeutig); erneutes Laden ersetzt Medien gleicher Kennung |
| 10 | Dubletten | über SHA-256 (`pruefsumme`, Index vorhanden): das zuerst geladene Medium ist das Original; die Dublette wird geladen, Status ANALYSIERT mit Warnung „Dublette von B01“, Spalte `dublette_von`, Sicht `KA_DUBLETTEN` |
| 11 | Relationale Spur | `KA_ROH` für alle 92 Medien: Inhalt als SecureFile-BLOB, Eigenschaften aus `get_properties` als binärer XMLType, Vergleichssicht Objekt- gegen relationale Spur. Rund 90 MB statt 45 – DEDUPLICATE ist nicht lizenziert |
| 12 | Ladeprotokoll | `KA_LADELAUF` (je Lauf: Zeit, Dauer, Anzahl je Status) und `KA_LADEPROTOKOLL` (je Medium und Schritt: Status, Code, Meldung, Laufzeit) – Grundlage für eine Ladeansicht in ORD_Studio |

Festlegungen, die Oracle folgen oder schon entschieden sind:

- `import`: Quelle → `localData`, `setLocal`; Quellangaben und `updateTime` bleiben – so steht es in der Typspezifikation von ORDSource (berichtigt nach dem Inventar 4a). `importFrom`: zusätzlich die neuen Quellangaben und `updateTime`. `export`: BLOB unverändert, kein `clearLocal`, die Quellangaben zeigen danach auf das Ziel, `updateTime`.
- ORDImage ruft nach `import`/`importFrom` selbst `setProperties` (außer `fileFormat` beginnt mit `OTHER`); ORDDoc steuert das über `set_prop`.
- Ohne `ctx`, Namen wie bei Oracle (Stufe 3, Nr. 8); HTTP bleibt Verweis und wirft ORA-20706 (Stufe 1).
- Nicht in Stufe 4: `process`, `processCopy`, `applyWatermark` (Stufe 5), `getMetadata`, `putMetadata` (Stufe 7), `getDicomMetadata` (DICOM ausgeklammert).
- `ORDVideo.getSourceObject` ist undokumentiert und kommt als `get_source_object` (= `get_source`).
- Die Prüfung UMFANG umfasst alle fünf Typen und die vier Pakete `ORD_*`.
- Selbsttest: Teil 95 prüft die ORDX-API der Stufe 4, Teil 96 das geladene Archiv (nur lesend).
- ORA-22288 (offen seit Stufe 1): Der Lader protokolliert ihn gesondert, ohne stille Wiederholung.

Befunde aus dem Inventar 4a (Details in [pruefung/stufe4a.md](pruefung/stufe4a.md)):

| Befund | Folge |
|---|---|
| Die Typspezifikation von ORDSource sagt: `import` setzt `updateTime` nicht, `importFrom` schon | Festlegung oben berichtigt |
| `ORDSource.import`/`importFrom` gibt es auch mit Ziel-LOB (`dlob`); `getContentInTempLob` hat `duration := 10, cache := TRUE` | ORDX bildet beides nach |
| Statische `getProperties` von ORDAudio, ORDVideo, ORDDoc: XML-Variante mit `format IN` (Vorgabe), Attributvariante mit `format IN OUT`; die Pakete `ORD_*` ohne Vorgabe (`format OUT`) | ORDX bietet alle Formen; eine Vorgabe, die nicht zum Inhalt passt, ergibt ORA-20707 |
| `ORD_*.export(src, dest_location, dest_name)` hat keinen `source_type` | zweite Form `export(BLOB, Ort, Name)`, immer FILE |
| `ORD_IMAGE` hat zusätzlich `convert`, `crop`, `flip`, `grayscale`, `mirror`, `page`, `rotate`, `scale`, `thumbnail` | Stufe 5; UMFANG führt sie als „später“ |
| Spezifikationen lesbar, alle Rümpfe verschlüsselt; in ORDPLUGINS nur noch die Format-Plug-ins – das Datei-Plug-in `ORDX_FILE_SOURCE` fehlt | ORDX ist das Datei-Plug-in |
| Schema `ordimage`: Wurzel `ordImageAttributes`, `xsd:all` mit sieben optionalen Elementen | Bild-XML genau so, im Selbsttest validiert |
| Schreibprobe: der Oracle-Dienst schreibt nach `export/`, ORD_DEMO auch über ORDX mit Aufruferrechten; `ORD_DEMO_MEDIEN` weist ab (ORA-29289) | export mit `UTL_FILE`, kein Java-Dateirecht nötig |

#### Stufe 4b – Küstenarchiv laden (20.12.2026)

Zu den Entscheidungen 7–12 oben kamen nach dem Plan 4b diese neun (alle wie empfohlen):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | `kennung` außerhalb des Manifests | NOT NULL; der Trigger vergibt `M<medium_id>`, wenn keine angegeben ist – Testzeilen und spätere Uploads aus ORD_Studio brauchen nichts zu ändern |
| 2 | Orte | `KA_ORT` bekommt `kuerzel` (eindeutig, frei für Orte von Hand) und `gemeinde`; Sammlungen und Orte kommen per MERGE aus dem Manifest |
| 3 | Inhalt bei FEHLER | bleibt in `localData`, die Attribute bleiben leer, der Fehler steht in `meldung` – die Datei gehört zum Archiv |
| 4 | Erneutes Laden | `medium_id` bleibt (UPDATE des Kopfsatzes, Detailzeile und `KA_ROH` neu); Dublettenbezüge bleiben gültig |
| 5 | Abgleich mit dem Manifest | SHA-256 gegen `soll.sha256`; eine Abweichung ist eine Warnung „Datei weicht vom Manifest ab“ |
| 6 | Standbild der Filme | jetzt aus Bild 1 (`ordx_video.einzelbild`, als ORDImage mit Eigenschaften); `vorschau` (Stufe 5) und `stillimage` (Stufe 6) bleiben leer |
| 7 | Aufruf | `ka_laden.laden(p_filter, p_tiefe)`: Filter als LIKE auf die Kennung, Tiefe `struktur` (Standard) oder `voll` |
| 8 | `KA_ROH` | `medium_id` als Primär- und Fremdschlüssel (CASCADE); Spalten für Inhalt, Eigenschaften (binäres XMLType), Format, MIME-Typ, Maße, Dauer, Fehler; Sicht `KA_ROH_VERGLEICH` mit Spalte `ABWEICHUNG` |
| 9 | Teil 96 ohne geladenes Archiv | eine INFO-Zeile, kein Fehler; der Selbsttest läuft vor und nach dem Laden |

Festlegungen beim Bau:

- Laden nach dem Muster von Oracle Multimedia: Zeile mit `EMPTY_BLOB()`, LOB mit `SELECT … FOR UPDATE`, Datei direkt hinein, `set_properties`, `UPDATE` – keine temporären LOBs für den Inhalt und kein `FREETEMPORARY` auf Objektattributen (der erste Lauf mit temporären LOBs brach mit ORA-07445 [kkxlln] ab, Details in [pruefung/stufe4b.md](pruefung/stufe4b.md)).
- Schritte je Medium: KOPF → LADEN (`ordx_source.import_from`) → PRUEFSUMME (Manifest, Dublette) → ANALYSE (`set_properties`, Ton/Film/Dokument mit comments) → VOLL (nur mit `p_tiefe => 'voll'`) → STANDBILD (Filme) → ROH → SPEICHERN. Jeder Schritt steht in `KA_LADEPROTOKOLL` (autonome Transaktion); `KA_MEDIUM`, Detailzeile und `KA_ROH` entstehen in **einer** Transaktion je Medium, festgeschrieben am Ende. Die Zwischenstände NEU und GELADEN stehen deshalb im Protokoll, in `KA_MEDIUM` steht der Endstand (GELADEN bleibt nur, wenn die Analyse unerwartet abbricht).
- Misslingt das Speichern, bleibt der Kopfsatz mit Status FEHLER und ohne Inhalt; ein Fehler beim Laden der Datei (ORA-20705, darin ORA-22288) ergibt ebenso FEHLER ohne Inhalt.
- Dublette: das Medium mit gleichem SHA-256 und kleinerer `medium_id` – beim ersten Laden das in der Manifest-Reihenfolge frühere. Das Manifest hat **vier** byte-gleiche Paare, nicht nur F14: B01/F14, B04/F03, B41/F13, A03/F04. F03, F04 und F13 tragen deshalb zwei Warnungen (falsche oder fehlende Endung und Dublette).
- Die relationale Spur arbeitet wie Oracles relationale Schnittstelle **ohne Dateinamen**. Vorab mit der Engine geprüft (Dokumente, Fehlerfälle, TGA): D03 (CSV wird ohne Endung zu TXT) und F09 (Text mit Endung .pdf: Objekt FEHLER ORA-20702, relational TXT); im Lauf kam B35 dazu (PNM: mit Endung PNMF, ohne PPMF). Der Lader meldet sie als Warnung im Schritt ROH (nicht in `meldung`); Teil 96 verlangt, dass sich jede Abweichung in `KA_ROH_VERGLEICH` über den Dateinamen erklärt.
- Sicht `KA_LADESTAND`: je Medium der letzte Lauf mit Schritten, Warnungen und Dauer – Grundlage der Ladeansicht in ORD_Studio.
- ORDX bleibt unverändert bei 0.4.0; 4b ist reine Arbeit im Schema ORD_DEMO.

#### Stufe 4c – Struktur-Beobachter, ORDX 0.4.1 (21.12.2026)

Ein Nachtrag für den Struktur-Inspektor von ORD_Studio (Studio-Stufe C3): Die Engine meldet auf Wunsch, **wie** sie eine Datei liest – Block für Block, und jeden Befund an seiner Stelle. Die Ergebnisse (JSON, comments, Eigenschaften der Objekte) bleiben genau die von 0.4.0; die Datenbank-API und die Daten ändern sich nicht.

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Schnittstelle | abstrakte Klasse `com.dan.ordx.Beobachter` (keine Default-Methoden in der OJVM) mit `block(ebene, kennung, versatz, länge, kopf, text)` und `befund(befund, versatz)`; neue Überladung `Ordx.analysieren(…, Beobachter)`. Ohne Beobachter (so immer in der Datenbank) läuft alles wie bisher |
| 2 | Baum | Ebene 0 sind die obersten Blöcke; ein Block der Ebene n gehört zum letzten gemeldeten Block der Ebene n−1, der ihn enthält. Länge 0 ist erlaubt (Objekte in Objektströmen von PDF) |
| 3 | Feinheit | bis zu den wichtigen Kopffeldern: JPEG-Segmente mit EXIF-Verzeichnissen (`TiffBloecke`, jeder Eintrag mit Wert), PNG-Blöcke mit CRC, GIF-Blöcke, TIFF-Verzeichnisse mit Einträgen, Werten, Streifen und Kacheln, RIFF/AIFF-Blöcke mit INFO-Feldern, QuickTime-Atome bis `stbl`, jedes Einzelbild und jeder Tonblock (`movi`, `mdat`), PDF-Objekte mit Strom, Querverweise, Trailer, `startxref` (`PdfStruktur`), Text mit BOM und Zeilenzahl |
| 4 | Befunde an ihrer Stelle | die Leser geben den Versatz weiter (`Bildfehler`/`Tonfehler`/`Filmfehler.bei(stelle)`, `Ergebnis.befundBei`); ohne Stelle (z. B. AVI ohne Index) gehört der Befund zur Datei |
| 5 | Versionsregel | die dritte Stelle ändert keine Ergebnisse: 0.4.1 liefert dieselben JSON und comments wie 0.4.0. Ein Ladelauf mit 0.4.0 bleibt gültig; ORD_Studio meldet ihn als „gleiche Ergebnisse“ |
| 6 | Erneuern | `install/ordx_aktualisieren.sql` (als SYS): `ORDX_INFO` und Java-Quellen ersetzen, Java nachlösen, ORDX und ORD_DEMO neu übersetzen, Version prüfen (über `ORDX_INFO`; die Engine selbst ruft SYS nicht auf – Aufruferrechte, ORA-06598) – ohne Neuinstallation, das Archiv bleibt geladen |
| 7 | PDF-Leser | `PdfDatei` und `PdfParser` werden öffentlich (mit den Ergänzungen, die ORD_Studio für die Seitenansicht brauchte: Längen, Bildfilter, Entpacken, Objektnummern, Lage); das Studio benutzt die Klassen der Engine statt einer Kopie |
| 8 | Prüfung | `StrukturFaelle`: alle 134 Medien mit und ohne Beobachter (STRUKTUR und VOLL) – JSON und XML gleich; Baum, Lückenlosigkeit der Blockketten, Befunde der Fehlerfälle an ihrer Stelle |

Festlegungen beim Bau:

- Ein Beobachter darf nichts am Ergebnis ändern: `TiffBloecke` und `PdfStruktur` laufen in eigenem `try/catch`, Ausnahmen darin bleiben folgenlos. Der Prüflauf vergleicht dafür jedes Medium in beiden Tiefen.
- Abgeschnittene Dateien: der Befund steht am Ende der Datei (F02, F08, F11, F12, F15) – dort, wo der fehlende Teil beginnen müsste. F05 (falsche Prüfsumme) zeigt auf das CRC-Feld des IDAT-Blocks, F16 auf den Eintrag in `stco`, F19 rechnet Zeile und Spalte des XML-Parsers in eine Byte-Stelle um.
- Nicht lückenlos sind nur Formate, deren Aufbau Lücken erlaubt (TIFF, PDF) und Fehlerfälle; die übrigen 110 Medien sind Byte für Byte von Blöcken bedeckt.

#### Stufe 4d – KA_LADEN für den Lade-Leitstand (21.12.2026)

Ein Nachtrag für den Lade-Leitstand von ORD_Studio (Studio-Stufe D, Entscheidungen dort D-1 bis D-12): Läufe aus dem Studio starten, verfolgen und abbrechen (D1), Medien hinzufügen und entfernen (D2). Alles, was D in der Datenbank braucht, kommt in **einem** Nachtrag; ORDX bleibt 0.4.1, das Archiv bleibt geladen.

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Lauf | `KA_LADELAUF` bekommt `quelle` (MANIFEST oder HINZUGEFUEGT), `geplant` (Zahl der Medien, sobald die Auswahl steht), `abbruch_am` (Abbruchwunsch) und `sitzung` (`DBMS_SESSION.UNIQUE_SESSION_ID` der Sitzung, die lädt) |
| 2 | Abbruchwunsch | `ka_laden.abbrechen(p_lauf)` (NULL: jeder laufende) schreibt `abbruch_am` in eigener Transaktion; der Lauf prüft ihn **vor jedem Medium** und endet mit ABGEBROCHEN „vom Benutzer abgebrochen nach n von m Medien“ – das Medium, das gerade lädt, wird fertig. Der Abbruch der Anweisung allein (ORA-01013) reicht auf der Windows-Datenbank nicht immer |
| 3 | Ein Lauf zur Zeit | lebt die Sitzung eines Laufs auf LAEUFT, scheitert ein neuer mit ORA-20805; einen Lauf, dessen Sitzung endete (ORA-03113, Abbruch der Anweisung), schließt der nächste als ABGEBROCHEN ab |
| 4 | Vorschau | `ka_laden.auswahl(p_filter)` (Kennungen mit Komma, in Ladereihenfolge) und `ka_laden.anzahl(p_filter)` – dieselbe Auswahl wie `laden`, aus dem Manifest der Datenbank |
| 5 | Hinzufügen | `ka_laden.hinzufuegen(p_inhalt BLOB, p_dateiname, p_titel, p_sammlung, p_ort, p_aufgenommen, p_schlagworte, p_beschreibung, p_tiefe)` – dieselben Schritte wie `laden` (KOPF … SPEICHERN) ohne Manifest, in einem eigenen Lauf mit Quelle HINZUGEFUEGT; die Art erkennt ORDX (sonst DOKUMENT), Kennung `M<medium_id>`, Herkunft HINZUGEFUEGT; Quelle LOCAL ohne Directory |
| 6 | Entfernen | `ka_laden.entfernen(p_kennung)` nur für Medien mit Herkunft HINZUGEFUEGT (ORA-20806), unbekannte Kennung ORA-20809; Detailzeile, `KA_ROH` und Protokoll gehen mit (CASCADE) |
| 7 | Herkunft | `KA_MEDIUM.herkunft` (MANIFEST oder HINZUGEFUEGT, Vorgabe MANIFEST), auch in `KA_MEDIUM_UEBERSICHT` |
| 8 | Einspielen | `install/stufe4d_aktualisieren.sql` **als ORD_DEMO** (kein SYS): Spalten nachrüsten (idempotent), Sicht und Paket neu, Schema übersetzen, alles gültig, `ka_laden.stand = '4d'`; `install.sql` legt gleich 4d an |
| 9 | Selbsttest | Teil 96 prüft die Medien des Manifests mit ihrem letzten Lauf – Teilläufe, abgebrochene Läufe und hinzugefügte Medien stören nicht; neuer Teil 97 für 4d (räumt alles wieder ab) |

Festlegungen beim Bau:

- Der Filter wird wie bisher mit `LIKE UPPER(p_filter)` verglichen und im Lauf so vermerkt, wie er kam; ORD_Studio schickt ihn groß geschrieben.
- `KA_LADELAUF.anzahl` und die übrigen Zahlen stehen wie bisher erst am Ende des Laufs fest; den Fortschritt liest ORD_Studio aus `KA_LADEPROTOKOLL` (autonome Transaktion, sofort sichtbar).
- Ein hinzugefügter Inhalt wird als `IN`-Parameter übergeben und direkt in den LOB der Zeile kopiert (`DBMS_LOB.COPY`); eine Zuweisung an eine Paketvariable hätte eine tiefe Kopie im temporären Tablespace erzeugt.
- Sammlung und Ort eines hinzugefügten Mediums sind Kürzel aus `KA_SAMMLUNG` und `KA_ORT`; ein unbekanntes Kürzel scheitert vor dem Lauf (ORA-20802, ORA-20803), ein leerer Inhalt mit ORA-20807, eine unbekannte Tiefe mit ORA-20800.

### Stufe 5 – Bildwerkstatt (21.12.2026)

Ersatz für `process`, `processCopy`, die Prozeduren von `ORD_IMAGE` (convert, crop, flip, grayscale, mirror, page, rotate, scale), `thumbnail`, `applyWatermark` und `SI_GetThmbnl`/`SI_GetSizedThmbnl`; im Küstenarchiv ein Ableitungsbaum. Grundlage ist das Inventar der OJVM ([stufe5a.md](pruefung/stufe5a.md)).

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Teilstufen | 5a Werkstatt in der Engine, `process`/`processCopy`/`ORD_IMAGE`, Teil 98; 5b Wasserzeichen, Thumbnails, SI-Thumbnails; 5c Küstenarchiv: `KA_ABLEITUNG`, Vorschaubilder, Demo-Ableitungen. Jede Teilstufe mit eigenem Prüfdokument, Lauf und Push |
| 2 | Rasterkern | eigener, ganzzahliger Kern ohne `Graphics2D` (die OJVM hat keine Schriften, Java2D rechnet je JVM anders); höchstens 40 Mio. Pixel je Bild (ORDX-0607) |
| 3 | Operatoren | alle von Oracle; `channelOrder`, `pixelOrder`, `inputChannels` und die BSQ/BIL/BIP-Anordnung gibt es nur bei Raw Pixel (RPIX) → ORDX-0605; `scanlineOrder` nur bei BMPF |
| 4 | Syntax | streng nach Oracle (Trenner Leerraum oder Komma, Anführungszeichen, Namen ohne Groß-/Kleinschreibung); jeder Befehl hat eine kanonische Form, die im Ergebnis steht |
| 5 | Reihenfolge | fest: page → cut → Skalieren → rotate → mirror → flip → gamma → contrast → sharpen → transparencyFillColor → Inhaltsformat/quantize → Schreiben. Verkleinern mittelt Flächen (Oracles Regel), Vergrößern tastet ab; rotate 90/180/270 exakt, sonst bilinear mit schwarzem Rand |
| 6 | Schreiber | alle 12 Formate, die ORDX liest (BMPF, GIFF, JFIF, PBMF, PGMF, PNGF, PNMF, PPMF, RASF, TGAF, TIFF, WBMP); CALS, FPIX, PCXF, PICT, RPIX sowie FAX3/FAX4/JPEG in TIFF nicht → ORDX-0605 |
| 7 | Katalog | Abgleich mit `SI_IMAGE_FORMAT_CONVERSIONS` (240 Paare): 132 kann ORDX, 36 mit Ziel CALS/PICT/RPIX, 72 mit Quelle, die ORDX nicht liest |
| 8 | Inhaltsformate | eigene, deterministische Farbreduktion: Floyd-Steinberg als Vorgabe, `ORDEREDDITHER` (Bayer), `THRESHOLD` (nur Schwarzweiß), `MEDIANCUT` (Palette durch Median Cut); was ein Format nicht kann, wird ersetzt (ORDX-0614) |
| 9 | Quellen | `page` nur bei TIFF; animiertes GIF: das erste Bild (ORDX-0613); Metadaten gehen in Stufe 5 nie mit (ORDX-0611, Stufe 7); CMYK nach Oracles Formel; `process` braucht lokale Daten, `processCopy` liest LOCAL und FILE, HTTP gibt einen Befund |
| 10 | Wasserzeichen | Text mit eingebauter Strichschrift (Hershey), weil die OJVM keine Schriften hat; Protokoll (`logging`) wie bei Oracle |
| 11 | Thumbnails | `thumbnail` 80×80 im Format der Quelle; `SI_GetThmbnl`/`SI_GetSizedThmbnl` jetzt für ORDImage und BLOB, die Form für `SI_StillImage` in Stufe 6 |
| 12 | Ableitungen | eine Tabelle `KA_ABLEITUNG` mit Baum über `ELTERN_ID`, Art VORSCHAU, STANDBILD, VARIANTE, WASSERZEICHEN; Sicht `KA_ABLEITUNGSBAUM` |
| 13 | Laden | `KA_LADEN` bekommt die Schritte VORSCHAU (`maxScale=160 160`, JFIF, bei Transparenz PNGF) und ABLEITEN (etwa 12 Demo-Ableitungen); Paket `KA_ABLEITEN` |
| 14 | Prüfung | ein Probenlauf außerhalb der Datenbank schreibt die Sollwerte (`media/bearbeitung.json`); neuer Teil 98 (nur lesend); `install/stufe5_aktualisieren.sql`; Engine 0.5.0; die Kompatibilitätsmatrix nennt die Ersatzwege |

#### Stufe 5a – Werkstatt, process, processCopy, ORD_IMAGE (21.12.2026)

Festlegungen beim Bau:

- **Lesen:** Die Werkstatt liest das Bild über den Leser der Analyse (`tiefe=voll`) in eine `RasterSenke` (ARGB). JPEG wird dafür auch dann dekodiert, wenn die Analyse sonst keine Pixel braucht; TIFF bekommt dabei Kacheln und CMYK (8 und 16 Bit, Oracles Formel ohne Farbprofil). Fehlerfolge: zu groß (0607) → Fehler der Analyse → `page` bei Nicht-TIFF (0604) → Seite fehlt (0608) → nicht dekodierbar (0606).
- **Codes 06xx:** 0601 Befehl ungültig, 0602 Operator unbekannt, 0603 Wert ungültig, 0604 Operatoren widersprechen sich, 0608 Seite fehlt (alle ORA-20707); 0605 Ziel nicht unterstützt, 0606 Quelle nicht bearbeitbar, 0607 zu groß (ORA-20706). Hinweise mit Status OK: 0611 Metadaten nicht übernommen, 0612 Transparenz reduziert, 0613 nicht das erste Einzelbild bzw. die erste Seite, 0614 Inhaltsformat ersetzt.
- **Kompression:** bleibt das Format gleich, bleibt die Kompression der Quelle, wenn das Ziel sie schreiben kann; sonst die Vorgabe des Formats (die erste in `BildSchreiber.kompressionen`). `BMPRLE` nur bei 4- und 8-Bit-Palette, `LZWHDIFF` nur bei 8 Bit je Kanal.
- **Schreiber:** JPEG, PNG, GIF und WBMP über ImageIO (in der OJVM laut Inventar byteweise gleich bzw. pixelgleich); BMP, TIFF, Netpbm, TGA und Sun Raster eigen. Den BMP-Schreiber von ImageIO ersetzt ein eigener, weil dessen RLE4 fehlerhafte Daten schreibt. BMP mit RLE schließt jede Zeile mit `00 00` ab und schreibt bei RLE4 nur gerade absolute Läufe, weil der BMP-Leser von JDK 8 (OJVM) sonst die oberste Zeile verwirft bzw. sich verzählt.
- **WBMP** hat keine Signatur: das Ergebnis wird mit dem Namen `ergebnis.wbmp` analysiert.
- **PL/SQL:** `ordx_format.bearbeiten` (ORDSource, BLOB, BFILE) wirft nie und gibt das Ergebnis in einem temporären BLOB zurück; `ordx_image.process`/`process_copy` (ORDImage) und die statischen Formen werfen ORA-2070x. Ein beschreibbarer `localData` wird überschrieben, sonst ersetzt (Regel aus Stufe 4); ein relationaler Ziel-LOB NULL wird zum temporären LOB, sonst geleert und beschrieben. Die statischen Formen mit Angaben zur Quelle prüfen jede Angabe, die nicht NULL ist, gegen den Inhalt. `ordx_image.befehl(cmd)` liefert die kanonische Form oder wirft.
- **ORD_IMAGE:** `convert` nimmt nur ein Formatwort (kein zweiter Operator im Befehl), `crop` und `page` nur ganze Zahlen ab 0, `scale(w, h)` ist `maxScale=w h` (Seitenverhältnis bleibt), `scale(f)` ist `scale=f`, `grayscale` ist `contentFormat=8bitgray`.

#### Stufe 5b – Wasserzeichen und Thumbnails, ORDX 0.5.1 (21.12.2026)

Grundlage: die Signaturen aus dem Inventar 4a (sechsmal `applyWatermark`, dreimal `ORD_IMAGE.thumbnail`) und Oracles Tabelle D-2 der Wasserzeichen-Eigenschaften.

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Umfang | Wasserzeichen als Text und Bild in allen sechs Formen, `thumbnail` in drei, SI-Thumbnails für BLOB, BFILE und ORDImage; nie werfende Gegenstücke in `ORDX_FORMAT` für das Studio |
| 2 | Eigenschaften | alle aus Tabelle D-2 mit Oracles Vorgaben; ungültige oder unbekannte werden ignoriert, die Vorgabe gilt, Eintrag im logging, Hinweis ORDX-0615 |
| 3 | Schrift | Hershey Roman Simplex (serifenlos) und Complex (Serifen) mit der vorgeschriebenen Danksagung; font_name entscheidet (Times/Serif/… → Complex, Courier/Mono → feste Laufweite); BOLD dicker, ITALIC 12° geneigt; ASCII, ÄÖÜäöüß, ©, °; andere Zeichen → „?“ (0617); font_size = Pixel pro Geviert |
| 4 | Zeichnen | eigener Rasterer (Kapseln, 4 × 4 Proben je Pixel, ganzzahlig), Deckkraft = transparency × Abdeckung (× Alpha) in 1/256 |
| 5 | Lage und Rahmen | position an neun Stellen ohne Rand, position_x/y = linke obere Ecke; Rahmen aus dem Text oder aus width/height mit Umbruch an Wortgrenzen; Überstehendes entfällt mit `WARNING: text is too long and truncated.` und 0616 |
| 6 | Bild | width und height genau, einer davon mit Seitenverhältnis, sonst Originalgröße; Alpha zählt; erstes Einzelbild; über den Rand abgeschnitten mit `WARNING: watermark image is clipped.` und 0618 |
| 7 | Ergebnis | Format, Inhalts- und Kompressionsformat der Quelle wie process ohne Befehl, Metadaten nicht (0611); `dest` wie bei process_copy; logging leer ohne Auffälligkeit |
| 8 | Thumbnails | `thumbnail` = `SI_GetThmbnl` = `maxScale=80 80`, `SI_GetSizedThmbnl(h, w)` = `fixedScale=w h`; Abgleich mit `SI_THUMBNAIL_FORMATS` (15: 12 ORDX, ohne Ersatz CALS, PICT, RPIX) |
| 9 | Ort | neues Paket `ORDX_SI`, das Stufe 6 fortsetzt |
| 10 | Version | 0.5.1, Teilstufe 5b (bisherige Ergebnisse bleiben gleich) |
| 11 | Prüfung | `WerkstattFaelle` mit Wasserzeichen und Thumbnails, Probenlauf mit 14 weiteren Proben (Arten TEXT, BILD, THUMBNAIL, SI), Teil 98 erweitert |
| 12 | Doku | `stufe5b.md`, Konzept, Matrix, README |

Festlegungen beim Bau:

- **Logging englisch wie bei Oracle**, je Auffälligkeit ein Satz mit `WARNING:`; die Befunde im JSON bleiben deutsch.
- **Farben** wie bei `transparencyFillColor` (dieselbe Tabelle für die 13 Namen).
- **Rahmen ohne Angaben:** Ränder für Strich, Neigung und den Überhang der Glyphen (Umlautpunkte, Klammern) – ein Rahmen oben links bleibt so ganz im Bild.
- **Umbruch:** ein Wort, das allein nicht in die Breite passt, wird zwischen Zeichen getrennt; nur Zeilen, die ganz in `height` passen, werden gezeichnet.
- **Bild-Wasserzeichen aus einer Datei** liest `ORDX_FORMAT` in einen temporären BLOB; die Engine bekommt das Wasserzeichen immer als BLOB.
- **Leerer Text** ist ein Aufruffehler (ORDX-0609, ORA-20707).
- **Rechte:** `ORDSYS.ORD_STR_LIST` bekommen ORDX und ORD_DEMO ausdrücklich (EXECUTE), unabhängig von PUBLIC.

#### Stufe 5c – Ableitungsbaum im Küstenarchiv, ORDX 0.5.2 (21.12.2026)

Zum Plan 5c zwölf Entscheidungen, alle wie empfohlen („1–12 A“, mit den vorgeschlagenen Demo-Ableitungen):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zuschnitt | ORDX 0.5.2, `KA_LADEN` mit Stand 5c und ein kleiner Studio-Nachtrag 0.9.1 zusammen – der Lade-Leitstand verglich den Stand fest mit „4d“ und hätte mit „5c“ keine Läufe mehr gestartet |
| 2 | Ablage | Vorschau und Standbild bleiben in `KA_BILD.VORSCHAU` und `KA_VIDEO.STANDBILD`; `KA_ABLEITUNG` hält dazu nur Herkunft und Befehl |
| 3 | Vorschau | alle lesbaren Bilder (45) und Filme (7, aus dem Standbild); kleine Bilder werden nicht vergrößert |
| 4 | Baum | Fremdschlüssel (`ELTERN_ID`, `MEDIUM_ID`) auf dieselbe Tabelle: Kinder bleiben beim selben Medium; Löschen nimmt den Teilbaum mit |
| 5 | Herkunft | kanonischer Befehl oder Wasserzeichen, Hinweise, ORDX-Version, Dauer, SHA-256 von Ergebnis, Eltern und Wasserzeichenbild; die Sicht zeigt `AKTUELL` |
| 6 | Neu laden | Vorschau und Demo entstehen neu, eigene Ableitungen bleiben und gelten bei geändertem Original als veraltet; `ka_ableiten.erneuern` |
| 7 | `KA_ABLEITEN` | eigenes Paket: ableiten, Wasserzeichen (Text, Bild), Vorschau, Demo, erneuern, entfernen, nachholen; Fehler ORA-20810 … 20817 |
| 8 | Zeitpunkt | VORSCHAU je Medium in seiner Transaktion, ABLEITEN nach dem letzten Medium (ein Wasserzeichenbild kann ein späteres Medium sein); Fehler dort sind Warnungen |
| 9 | Rezepte | eine Datei im Engine-Projekt (`rezepte/demo_ableitungen.json`); der Rezeptlauf rechnet daraus Sollwerte nach `media/ableitungen.json`, die `KA_ABLEITEN` und Teil 99 lesen |
| 10 | Nachrüsten | `stufe5_aktualisieren.sql` erweitert; `ableiten.sql` füllt das vorhandene Archiv, ohne neu zu laden |
| 11 | Gesammeltes | eine ID je hinzugefügtem Medium, breitere Kennungsspalte, NULL in `ordx_fehler` und bei den comments-Methoden |
| 12 | Prüfung | neuer Teil 99; Teile 96 und 97 angepasst |

Festlegungen beim Bau:

- **Zeilen bleiben:** Vorschau, Standbild und Demo werden in ihrer Zeile neu gerechnet, statt gelöscht und neu angelegt – sonst nähme das Löschen eigene Ableitungen mit, die darunter hängen. Beim Neuladen gelten Vorschau und Standbild bis zum Schritt VORSCHAU als leer; was leer bleibt und keine Kinder hat, verschwindet.
- **`IF` statt `COALESCE`** bei der ID eines hinzugefügten Mediums: sicher ohne zweiten Zugriff auf die Sequenz; Teil 97 zählt nach.
- **Transparenz** erkennt der Lader am Hinweis ORDX-0612 der Werkstatt (nicht am Inhaltsformat): dann rechnet er die Vorschau noch einmal als PNG.
- **`nachholen`** schreibt keinen Ladelauf: `KA_LADESTAND` und Teil 96 zeigen weiter den Lauf, der das Medium geladen hat; Dauer und Zeitpunkt stehen in `KA_ABLEITUNG`.
- **`31a_ka_ableitung.sql`** ist wiederholbar und dient Installation und Nachrüsten; es bringt auch die Spalten aus 4d mit. `stufe4d_aktualisieren.sql` ist damit abgelöst.
- **Rezeptlauf** rechnet auch alle 52 Vorschaubilder; Teil 99 vergleicht sie als Datei (SHA-256), weil der JPEG-Schreiber der OJVM byte-gleich schreibt.

### Stufe 6 – SQL/MM Still Image (21.12.2026)

Vorher ein Inventar (`install/00_pruefung/43_inventar_stufe6.sql`). Zum Plan zwölf Entscheidungen, alle wie empfohlen („1–12 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zuschnitt | Inventar, **6a** ORDX 0.6.0 (Merkmale, Scores, `ORDX_SI`), **6b** Küstenarchiv (Merkmale speichern, Ähnlichkeitssuche, Paletten, Studio-Nachtrag 0.11.1); je eigener Lauf |
| 2 | Umfang von `ORDX_SI` | alle 32 Funktionen und 7 Prozeduren von ORDSYS, dazu die Methoden der SI-Typen |
| 3 | Stichprobe | jedes Bild zuerst auf höchstens 100 Pixel Kante mitteln |
| 4 | Farbraum | RGB, ganzzahlig – die Typen kennen nichts anderes |
| 5 | Histogramm | 100 feste Farbfelder (4 × 5 × 5); Score als Farbtransport (Earth Mover's Distance) |
| 6 | Position und Textur | häufigste Farbe in 3 × 3 Feldern; fünf Texturwerte: Grobheit, Kontrast, Gerichtetheit, Hauptrichtung, Kantendichte |
| 7 | Inhalt von `stillimage` | nur Merkmale und Kenndaten, keine Kopie des Bildes |
| 8 | Filme | neue Spalte `KA_VIDEO.STILLIMAGE`, gerechnet aus dem Standbild |
| 9 | Ablage | Tabelle `KA_MERKMAL` (Prüfsumme, Version, Dauer, aktuell), Ladeschritt MERKMALE, `merkmale.sql` zum Nachholen ohne Neuladen |
| 10 | Suche | Paket `KA_AEHNLICH`, in SQL benutzbar: nach Medium, fremdem Bild oder Farbe, vier Gewichte; Ergebnis mit Gesamt- und Einzelscores, immer frisch gerechnet |
| 11 | COLOR_ADMIN | nur lesend und freiwillig: nächste benannte Farbe und beste Palette je Bild; ORD_DEMO läuft auch ohne |
| 12 | Grenzen | nur die vier Merkmale des Standards; dass sie das Motiv nicht erkennen, steht offen in der Doku (Motiv über Sammlung und Schlagworte) |

#### Stufe 6a – Merkmale, Scores, ORDX_SI, ORDX 0.6.0 (21.12.2026)

Festlegungen beim Bau:

- **Vorlagen:** Drei der SI-Typen lassen sich auf 21c mit keinem Konstruktor mehr anlegen. ORDX hält je Typ eine Zeile in einer Objekttabelle (`ORDX_VORLAGE_…`) und setzt in der Kopie die Attribute.
- **Textform** zwischen PL/SQL und Java: `farbe|histogramm|positionen|textur`, Zahlen mit Punkt und höchstens vier Stellen. Dieselben Zahlen stehen in den Objekten, ein Hin- und Rückweg verliert nichts.
- **Ganzzahlig:** Merkmale und Scores rechnen in Zehntausendsteln, der Rest läuft mit `strictfp`. Teil 100 vergleicht mit der OJVM ohne Toleranz.
- **Namen:** Oracles Namen mit Unterstrichen, damit der Selbsttest den Umfang gegen das Dictionary abgleichen kann (`REPLACE(name, '_')`).
- **NULL-Regeln** nach dem Handbuch und dem Verhalten der verbliebenen ORDSYS-Funktionen; eigene Meldungen nur, wo Oracle eine Ausnahme vorsieht (ORA-20707).
- **Gespeicherte Merkmale** gelten auch ohne Inhalt (Erweiterung gegenüber Oracle, nötig für Entscheidung 7).

#### Stufe 6b – Ähnlichkeit im Küstenarchiv (21.12.2026)

Setzt die Entscheidungen 7 bis 11 um. Festlegungen beim Bau:

- **ORDX bleibt 0.6.0 (Teilstufe 6a):** 6b ändert nur ORD_DEMO. `stufe6b_aktualisieren.sql` fasst die Java-Klassen deshalb nicht an, und die OJVM behält ihren übersetzten Code. `stufe6_aktualisieren.sql` bringt ältere Stände direkt nach 6b.
- **`KA_MERKMAL` hält nur die Herkunft**, die Merkmale selbst stehen in `STILLIMAGE`. Die Sicht `KA_BILDMERKMALE` zeigt sie als Zahlen und als Text; `AKTUELL` vergleicht die Prüfsumme des Bildes und die ersten beiden Stellen der ORDX-Version.
- **Suchergebnisse sind Tabellenfunktionen** (`SELECT … FROM TABLE(ka_aehnlich.zu_medium('B01'))`) mit den vier Einzelscores neben dem Gesamtscore. So kann ORD_Studio die Gewichte ändern, ohne neu zu suchen.
- **Das gesuchte Medium** steht nicht in seinem eigenen Ergebnis, eine Dublette schon (Score 0).
- **Farbsuche:** ohne Anteil nach der Durchschnittsfarbe, mit Anteil nach dem Histogramm („mindestens 20 Prozent von diesem Blau“).
- **Paletten** bekommen das Mittel aus Deckung (Bild → Palette) und Nutzung (Palette → Bild). Nur nach Deckung gewänne immer die Palette mit den meisten Farben, die 140 CSS-Farben.
- **COLOR_ADMIN** wird nur dynamisch gelesen: Das Paket ist auch ohne das Schema gültig, Farbnamen sind dann NULL, `paletten` meldet ORA-20825.
- **`KA_ABLEITEN` behält Stand 5c**, `KA_LADEN` bekommt 6b (neuer Schritt MERKMALE nach VORSCHAU; ein Fehler dort ist eine Warnung).

### Stufe 7 – Metadaten, Positionen, Volltext (21.12.2026)

Vorher ein Inventar (`install/00_pruefung/44_inventar_stufe7.sql`): die vier Metadaten-Schemata von ORDSYS als Dateien, Bindung von XMLType-Spalten an sie, ein eigenes Schema mit Eigentümer ORDX, Oracle Text (Lexer, AUTO_FILTER, Spracherkennung, Rechte aus gespeicherten Einheiten), Spatial (Metadaten, Index, Abstand, Umkreis) und der XML-Parser der OJVM. Es gibt ORD_DEMO die Rolle `CTXAPP` (Entscheidung 11).

Ergebnis (21.12.2026, [stufe7.md](pruefung/stufe7.md)): Die Schemata von ORDSYS sind nicht binär registriert – die Spalten von `KA_METADATEN` werden objektrelational gebunden. Oracle Text nur aus Installationsskripten anlegen, Indizes mit `SYNC (ON COMMIT)`; gespeicherter Code braucht kein Recht auf `CTX_DDL`. Sprache nur mit `AUTO_LEXER` und am Text (CLOB). Nachlauf (`45_nachlauf_stufe7.sql`, 22.12.2026): Das eigene Schema braucht eine `http:`-URL (mit `urn:` sucht XML DB eine Datei) und wird binär registriert, das prüft beim Einfügen voll; die objektrelationalen Spalten prüfen nur die Struktur, deshalb je Spalte `CHECK (XMLIsValid(…) = 1)`. Volltext über die Metadaten mit `USER_DATASTORE` (`MULTI_COLUMN_DATASTORE` nimmt kein XMLType). Komposita, Nachziehen und Spracherkennung aller Dokumente klärt `46_nachlauf2_stufe7.sql` für 7c.

Ausgangslage: `getMetadata` und `putMetadata` werfen in 21c wie alle Methoden von ORDSYS; die Schemata `ord/meta/ordimage`, `exif`, `iptc` und `xmp` sind in XML DB noch registriert (Inventar 4a), `KA_ROH` prüft seit 4b gegen `ordimage`. ORDX 0.6.0 meldet bei Bildern nur, ob EXIF, XMP und GPS da sind; bei Ton, Film und Dokument stehen die Felder in `comments`. Im Archiv: 20 JPEG mit EXIF, XMP und GPS, 6 PNG mit XMP, kein IPTC, GPS in V03 und V04, die Spur D08.

Zum Plan zwölf Entscheidungen, alle wie empfohlen („1–12 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zuschnitt | Inventar, **7a** ORDX 0.7.0 (Metadaten lesen und schreiben), **7b** Küstenarchiv (Ablage, Positionen, Spur, Spatial), **7c** Volltext (Oracle Text); je eigener Lauf und Selbsttest-Teil; danach der Nachtrag für ORD_Studio |
| 2 | Form | die vier Schemata von Oracle (`ordImageAttributes`, `exifMetadata`, `iptcMetadata`, `xmpMetadata`), jedes Dokument schemagültig, zurück als `SYS.XMLSequenceType` wie bei Oracle |
| 3 | Lesen | Oracles Umfang (EXIF und IPTC aus JPEG und TIFF, XMP aus JPEG, GIF und TIFF) und dazu PNG (EXIF im `eXIf`-Block, XMP im `iTXt`), weil sechs Archivbilder ihr XMP in PNG tragen |
| 4 | Schreiben | nur XMP wie Oracle, in JPEG, GIF, TIFF und PNG; vorhandenes XMP wird ersetzt, das Original bleibt; Kodierungen und Grenzen wie Oracle (GIF nur UTF-8, JPEG-Paket unter 65502 Byte) |
| 5 | process | Metadaten gehen mit, außer bei `nometadata` und wo das Zielformat sie nicht tragen kann (dann ORDX-0611); EXIF-Maße werden angepasst; Thumbnails und Vorschaubilder bleiben ohne; 7b rechnet die zwölf Demo-Ableitungen neu |
| 6 | Prüfdaten | Generator-Nachtrag mit Prüfbildern für das, was das Archiv nicht hat: IPTC in JPEG und TIFF, XMP in GIF und TIFF, XMP in UTF-16, XMP nahe der JPEG-Grenze, kaputte Blöcke; die Sollwerte schreibt der Generator, nicht die Engine; das Archiv bleibt bei 92 Medien |
| 7 | Ablage | `KA_METADATEN`, eine Zeile je Medium, Spalten für die vier Arten an Oracles Schemata gebunden (wie Oracles Beispieltabelle `photos`), dazu eine Spalte für Ton, Film und Dokument mit eigenem, registriertem Schema für `urn:ordx:medium:1` |
| 8 | Bearbeiten | bearbeitetes XMP ist eine eigene Fassung in `KA_METADATEN`, das Original bleibt; in die Datei kommt es als Ableitung (`KA_ABLEITEN`) oder beim Export |
| 9 | Positionen | Punkt je Medium (SRID 8307) aus EXIF, XMP oder Film (QuickTime, MP4), Sicht mit dem Abstand zum Ort in Metern, Spatial-Metadaten und Indizes auf Orte und Positionen, Suche im Umkreis |
| 10 | GPX | D08 als Linie (`KA_SPUR`) und Punkte mit Zeit und Höhe (`KA_SPURPUNKT`), dazu die Wegpunkte; Suche nach Medien entlang der Spur |
| 11 | Volltext | zwei Indizes von Oracle Text: der Text der Dokumente, von ORDX herausgezogen, mit deutschem Lexer; Titel, Schlagworte und Metadaten aller Medien mit Pfadsuche (`INPATH`); Oracle Text bestimmt die Sprache der acht Dokumente ohne Angabe; ORD_DEMO bekommt `CTXAPP` |
| 12 | Prüfen | Selbsttest 102 (7a: alle Prüfbilder gegen die Sollwerte des Generators, jedes Dokument schemagültig, Schreiben und Wiederlesen, `process` mit und ohne `nometadata`), 103 (7b: Archiv, Positionen gegen Orte, Spur), 104 (7c: jeder Suchbegriff findet sein Dokument, die Sprache stimmt); dazu `MetadatenFaelle` in der Engine wie `MerkmalFaelle` |

Ausgeklammert bleiben DICOM (`getDicomMetadata`), Metadaten in Ton und Film schreiben (konnte Oracle auch nicht) und ein Kartengrund (Küstenlinie); der gehört zum Plan für ORD_Studio H.

#### Stufe 7a – Festlegungen beim Bau (22.12.2026)

Einzelheiten in [stufe7a.md](pruefung/stufe7a.md).

- **Zwei Lieferungen:** Teil 1 Engine 0.7.0, Datenbank, Schema für `comments`, Teil 102 gegen die Sollwerte des Metadatenlaufs; Teil 2 die Prüfbilder des Generators mit seinen Sollwerten, `MetadatenFaelle` und Teil 102 dazu.
- **Lesen wie Oracle:** Felder, die Oracles Schema selbst als nicht gelesen nennt (u. a. MakerNote, ISOSpeedRatings, StripOffsets), bleiben weg; Codes werden zu den Wörtern des Schemas; ein Wert, den das Schema nicht zulässt, fehlt im Dokument und wird zum Hinweis ORDX-0810. Zahlen aus Brüchen mit höchstens 6 Nachkommastellen. IPTC als ISO-8859-1 wie Oracle, UTF-8 nur, wenn 1:90 es ansagt.
- **XMP:** Kodierung bestimmt ORDX selbst, SAX liest Zeichen; ins Dokument kommt das erste `rdf:RDF` mit seinen Namensräumen. Geschriebene Pakete ohne Polster.
- **Folge** von getMetadata wie in Oracles Dokumentation: ordImageAttributes, XMP, EXIF, IPTC.
- **process:** EXIF wird neu geschrieben (beschreibende Felder, EXIF-, Interoperabilitäts- und GPS-Verzeichnis ohne MakerNote, neue Maße, ohne Vorschaubild), IPTC und XMP gehen unverändert mit; Orientation bleibt. Thumbnails (`ORD_IMAGE.thumbnail`, SI) und Vorschaubilder bekommen `nometadata`.
- **Ableitungen und Merkmale neu schon in 7a** (`stufe7a_ableiten.sql`): process ändert sich mit 0.7.0, sonst fiele Teil 99 bis 7b durch (Entscheidung 5 hatte das für 7b vorgesehen); Merkmale gelten nur in derselben Version der ersten beiden Stellen (Teil 101).
- **Schema für `comments`:** URL `http://xmlns.ordx.local/medium-1.xsd`, Namensraum `urn:ordx:medium:1`, global, Eigentümer ORDX, binär (Nachlauf zum Inventar).
- **Sollwerte des Archivs** schreibt der Metadatenlauf der Engine (`media/metadaten.json`): Teil 102 prüft, dass die OJVM dieselben Bytes liefert. Die Sollwerte der Prüfbilder kommen in Teil 2 vom Generator (Entscheidung 6).
- **Teil 2 (Generator-Nachtrag 7a):** Prüfbilder P43–P51 als Varianten im Manifest wie in 3b/3c (das Manifest hat damit 143 Medien, Teile 92–94 zählen nach); Sollwerte von getMetadata für **alle** Bilder ohne Fehlerfall, nicht nur die Prüfbilder (`metadaten` im Manifest neben `soll`: Dokumente, Felder, ausgelassen, kaputt). Dazu ein PNG mit `eXIf` (P50), das Entscheidung 6 nicht nennt, das aber den Leser aus Entscheidung 3 erst prüft. Der Metadatenlauf liest jetzt auch die Prüfbilder. Die Schemata von ORDSYS liegen in `doc/pruefung/lokal/` (Quelltext von Oracle, nicht eingecheckt); `MetadatenFaelle` prüft mit ihnen, wenn sie da sind.
- **ORD_Studio:** Seine Prüfungen zählen das Manifest (C1aSmokeTest: 71 Bilder gelesen, 20 Prüfvarianten, 41 Pixel-Prüfsummen; A0SmokeTest: 134 Medien). Mit dem Manifest 7a stimmen diese Zahlen nicht mehr; nachgezogen wird mit dem Studio-Nachtrag nach Stufe 7.

#### Stufe 7b – Bauplan (22.12.2026)

Fund vorab: In D08 sind 40 der 79 Zeitstempel ungültig (`05:28:30:00Z`) – der Generator hängte `:00Z` an `LocalDateTime.toString()`. Sieben Entscheidungen, alle wie empfohlen („1–7 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zeiten in D08 | Generator berichtigen (nur D08 ändert sich, im Archiv neu laden mit `ka_laden.laden('D08')`); der Generator schreibt Sollwerte der Spur ins Manifest (`spur`: Punkte, Wegpunkte, Länge, Beginn, Ende) |
| 2 | `KA_METADATEN` | eine Zeile je Medium wie Oracles Tabelle `photos`: `ordimage`, `exif`, `iptc`, `xmp` objektrelational an Oracles Schemata, je `CHECK (XMLIsValid(…) = 1)`, `medium` binär an `urn:ordx:medium:1` (Ton, Film, Dokument); dazu Prüfsumme des Originals, ORDX-Version, Befunde, Lesezeit |
| 3 | Bearbeitetes XMP | Spalte `xmp_bearbeitet` (gleich gebunden) mit Fassungsnummer, Zeit und Benutzer in derselben Zeile; in die Datei als neue Ableitungsart `METADATEN` (Original mit bearbeitetem XMP per `putMetadata`), aktuell, solange Original und Fassung gleich sind |
| 4 | Positionen | Tabelle `KA_POSITION`, eine Zeile je Medium (Punkt SRID 8307, Quelle EXIF, XMP, QUICKTIME oder AU), in PL/SQL aus den gespeicherten Dokumenten; Vorrang EXIF vor XMP vor Film vor Ton; EXIF und XMP mehr als 10 m auseinander: Hinweis; Sicht `KA_POSITIONEN` mit Ort und Abstand in Metern. Die GPX-Datei bekommt ihre Linie, keinen Punkt |
| 5 | Spur | `KA_SPUR` (Linie, Name, Länge, Beginn, Ende) und `KA_SPURPUNKT` (SPUR oder WEGPUNKT, Nr., Punkt, Höhe, Zeit, Name, Meter ab Start) per `XMLTABLE` aus jeder GPX-Datei, auch aus hinzugefügten |
| 6 | Spatial | Metadaten (Toleranz 0,05 m) und Indizes (`SPATIAL_INDEX_V2`) auf `KA_ORT`, `KA_POSITION`, `KA_SPUR`, `KA_SPURPUNKT`; Paket `KA_RAUM`: Umkreis um Punkt, Ort oder Medium, die nächsten ohne das Medium selbst, Medien entlang einer Spur mit Abstand und Meter ab Start |
| 7 | Laden | neuer Schritt `METADATEN` in `KA_LADEN` nach `MERKMALE` (Dokumente, Position, bei GPX die Spur), Stand 7b; für das geladene Archiv `stufe7b_nachholen.sql` (gebaut als `metadaten.sql`) |

ORDX bleibt 0.7.0. Pakete `KA_META` (Ablage, Fassung, Ableitung) und `KA_RAUM` (Positionen, Spur, Suche); Fehler ORA-20830 … 20839 und 20840 … 20849. Selbsttest Teil 103.

#### Stufe 7b – Festlegungen beim Bau

- **Dateien:** `31c_ka_metadaten.sql` (Tabellen, `KA_ABLEITUNG` mit Art `METADATEN` und Spalte `FASSUNG`, Schritt `METADATEN`), `33c_ka_raum.sql` vor `33d_ka_meta.sql` (KA_META ruft KA_RAUM), `stufe7b_aktualisieren.sql` (SYS) und `metadaten.sql` (ORD_DEMO; lädt Medien neu, deren Datei sich geändert hat – bei 7b D08 –, und holt die Metadaten nach). Sichten `KA_METADATENSTAND` und `KA_POSITIONEN` in `33_sichten.sql`.
- **Rechte:** `KA_METADATEN` legt eine kurzlebige Prozedur von ORD_DEMO an (wie im Inventar als ORD_DEMO erprobt). Spatial-Metadaten und Indizes legt `ka_raum.einrichten` an (Definer-Rechte; prüft, dass die Metadaten bei ORD_DEMO landen, sonst ORA-20845). Aufgerufen von 33c, `laden.sql` und `metadaten.sql`.
- **Laden:** Der Schritt `METADATEN` läuft bei jedem Medium mit Inhalt, auch bei Fehlerfällen; seine Befunde stehen nur im Protokoll und in `KA_METADATEN` – Status und Meldung der Medien bleiben wie in 7a. Beim Neuladen bleibt eine bearbeitete Fassung des XMP stehen.
- **Zahlen aus Text** (XMP, `comments`, GPX) ohne NLS: nur Ziffern gehen an `TO_NUMBER`. EXIF-Werte kommen typisiert aus der objektrelationalen Spalte.
- **Aufräumen** (`11_aufraeumen.sql`): erst ORD_DEMO (KA_METADATEN hängt am Schema), dann die Spatial-Metadaten von ORD_DEMO, das Schema `urn:ordx:medium:1`, zuletzt ORDX.
- **Ältere Selbsttest-Teile:** Schritt `METADATEN` in 96, 97, 99; Stand 7b in 97, 99, 101 und `90_install_pruefen` (16 Tabellen, fünf Pakete).
- **Nach dem ersten Lauf berichtigt** (22.12.2026, [stufe7b.md](pruefung/stufe7b.md)): `SDO_NN` ohne `unit` (21c weist `sdo_batch_size=10 unit=M` mit ORA-13207 ab), Abstand mit `SDO_DISTANCE`; typisierte Sollwerte vergleicht Teil 103 in PL/SQL statt in XQuery; Teil 91 lässt gelten, dass der Spatial-Index auf `KA_ORT` eine falsche SRID vor der Bedingung abweist.

#### Stufe 7c – Bauplan (22.12.2026)

Zehn Entscheidungen, alle wie empfohlen („1–10 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zuschnitt | zwei Lieferungen: erst der Textauszug in ORDX, dann Indizes und Suche im Archiv |
| 2 | Version | ORDX 0.7.1 (dritte Stelle), damit Ableitungen, Merkmale und Metadaten gültig bleiben |
| 3 | Text | ORDX zieht den Text aus allen Dokumentformaten (TXT, CSV, HTML, RTF, XML, GPX, PDF), PDF nach dem Vorbild von ORD_Studio; liest auch F15, an dem `AUTO_FILTER` scheitert |
| 4 | Ablage | Tabelle `KA_TEXT`: Text, Sprache, Prüfsumme des Originals, ORDX-Version |
| 5 | Index der Dokumente | deutscher Lexer mit Umschrift, Wortstamm und unscharfer Suche; Teile von Wörtern nur mit Platzhalter (`*turm*`), Komposita findet Oracle nicht |
| 6 | Index aller Medien | Titel, Schlagworte und Metadaten mit Pfadsuche (`USER_DATASTORE`, `PATH_SECTION_GROUP`); bearbeitetes XMP gilt vor dem Original |
| 7 | Sprache | die Angabe in der Datei zuerst, sonst Erkennung am Text ohne Zahlen; bei knappem Abstand „unbestimmt“ |
| 8 | Suche | Paket `KA_SUCHE` über beide Indizes mit Textausschnitt, auf Wunsch mit Umkreis („Kutter“ bis 30 km um Büsum) |
| 9 | Laden | Schritt `TEXT` in `KA_LADEN`, dazu `volltext.sql` für das geladene Archiv |
| 10 | Prüfen | Selbsttest Teil 104: alle 28 Suchbegriffe finden ihr Dokument, keine falsche Sprache; die Sollwerte zum Text schreibt der Generator |

#### Stufe 7c – Festlegungen beim Bau (Teil 1)

Einzelheiten in [stufe7c.md](pruefung/stufe7c.md).

- **Sieben Formate**, nicht acht, wie im Plan stand.
- **API:** `ORDX_FORMAT.textauszug` (BLOB, BFILE, ORDSource) mit dem Text in einem temporären CLOB und der Analyse als JSON; wirft nicht. `analysieren` bleibt unverändert.
- **HTML, XML und GPX** liest ein eigener, nachsichtiger Leser statt SAX: Auch F19 (nicht wohlgeformt) gibt Text, und das Ergebnis hängt nicht vom XML-Parser der OJVM ab. Aus GPX kommen nur Namen und Beschreibungen; die Messwerte stehen in `KA_SPURPUNKT`.
- **Bereinigter Text:** Ligaturen aufgelöst, weiche Trennstriche weg, Trennung am Zeilenende in PDF zusammengefügt – sonst fände die Suche die Wörter nicht.
- **Sollwerte aus zwei Quellen:** Wortzahl und Wortfolge vom Generator (Manifest `text`), Zeichen und SHA-256 vom Textlauf der Engine (`media/texte.json`); Teil 104 prüft gegen beide.
- **Messung vor Teil 2** (`47_messung_stufe7c.sql`): Sprachregel, Lexer, Suchsprache, Ausschnitt und Metadaten-Index werden an den echten Texten gemessen, bevor `KA_TEXT` und `KA_SUCHE` entstehen.

#### Stufe 7c – Festlegungen beim Bau (Teil 2)

- **Sprache mit zwei Messungen:** Entscheidung 7 sah „Text ohne Zahlen“ vor. Die Messung zeigt, dass die Wiederholung stört, nicht die Zahlen (D02); dafür hilft der Wortschatz, in dem jedes Wort einmal zählt. Englisch braucht dagegen den ganzen Text (erster Lauf von Teil 104). `KA_VOLLTEXT` misst beides und nimmt das deutlichere Ergebnis; Mindestvorsprung 2 Punkte, mindestens 10 verschiedene Wörter, bei Widerspruch unbestimmt. Bokmål und Nynorsk gelten als eine Sprache, Dänisch gegen Norwegisch bleibt unbestimmt.
- **Lexer mit `BASE_LETTER`:** So findet `*turm*` auch „Leuchttürme“ und „Busum“ „Büsum“.
- **Ankertabelle `KA_SUCHTEXT`** für den Index der Angaben statt einer Spalte in `KA_MEDIUM`; drei Trigger halten ihn nach.
- **Indizes und Vorgaben** legt `35_volltextindex.sql` als ORD_DEMO an, aufgerufen von `laden.sql` und `volltext.sql`; `install.sql` gibt nur die Rolle `CTXAPP`.
- **Zwei Pakete:** `KA_VOLLTEXT` (ablegen, Sprache) und `KA_SUCHE` (suchen, liest nur). Fehler ORA-20850 … 20855 und 20860, 20861.
- **Jedes Wort für sich:** `KA_SUCHE` fragt beide Indizes je Wort und verknüpft selbst. So findet „Krabben TXT“ ein Dokument, bei dem ein Wort im Text und eins in den Schlagworten steht. Unscharf wird nur gesucht, wenn genau nichts passt.
- **Umkreis über den Fundort:** Medien ohne eigene Position zählen mit dem Ort laut Manifest, sonst käme kein Dokument vor.
- **`stufe7c_aktualisieren.sql`** nimmt auch einen Stand 7a; das Skript von 7b ruft es nur noch auf.

### Stufe 8 – Migration (22.12.2026)

Ausgangslage: Beim Upgrade auf 26ai wird ORDIM entfernt, ein Downgrade bringt es nicht zurück (Upgrade Guide, „Oracle Spatial and Obsolete Objects“). Nach den Skripten hängen daran in ORD_DEMO sechs Tabellen – `KA_BILD`, `KA_AUDIO`, `KA_VIDEO`, `KA_DOKUMENT` und `KA_ABLEITUNG` über ihre Objektspalten, `KA_METADATEN` über Oracles XML-Schemata – mit allem, was auf sie zugreift, und in ORDX fast jedes Paket, auch `ORDX_FORMAT` (seine Formen für `ORDSource`). Ohne ORDSYS kommen die Java-Engine und `ORDX_ENGINE` aus. Die genaue Liste liefert das Inventar.

Zum Plan zwölf Entscheidungen, alle wie empfohlen („1–12 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zuschnitt | Inventar, **8a** Überführen, **8b** Vergleichen; danach der Nachtrag für ORD_Studio (0.16.1) und der Plan für Studio I |
| 2 | Zieltabelle | `KA_MODERN` mit eigenem SecureFile-BLOB und einem Dokument vom Typ `JSON`, rund 60 MB mehr; `KA_ROH` bleibt als Spur der relationalen Schnittstelle |
| 3 | Umfang | die Originale, dazu Vorschaubilder, Standbilder und Ableitungen in `KA_MODERN_BILD` – sonst fehlten sie nach dem Wegfall von ORDSYS |
| 4 | JSON | ein Dokument je Medium, Feldnamen wie im Manifest; Zahlen und Zeiten als Zahlen und Zeiten, nicht als Text |
| 5 | Metadaten | EXIF, IPTC und XMP als JSON; ein bearbeitetes XMP zusätzlich im Wortlaut, weil es im Original nicht steht |
| 6 | Weg | aus den ORDSYS-Objekten der Datenbank, SHA-256 vorher und nachher; nicht neu aus den Dateien |
| 7 | Ohne ORDSYS | neues Paket `ORDX_MODERN` (BLOB hinein, JSON heraus) unmittelbar auf `ORDX_ENGINE`, ORDX 0.7.2; die dritte Stelle, damit Ableitungen, Merkmale und Metadaten gültig bleiben |
| 8 | Trockenlauf 26ai | Sicht über alle Abhängigkeiten von ORDSYS: was fällt, was bleibt, was es ersetzt. Eine Klon-PDB, in der ORDIM wirklich entfernt wird, lässt sich nachholen |
| 9 | Aktualität | Schritt `MODERN` in `KA_LADEN`; ändert sich danach das Medium, gilt die moderne Zeile als veraltet und wird nachgeholt, ohne Trigger |
| 10 | Abfragen | Sicht mit den Spalten von `KA_MEDIUM_UEBERSICHT`, Multivalue-Index auf die Schlagworte, JSON-Suchindex |
| 11 | Vergleich | Feld für Feld, Platz je Spur, etwa zehn Fragen klassisch und modern mit SQL und Zeit – Grundlage für Studio I |
| 12 | Prüfen | Selbsttest Teil 105: gleiche Bytes, gleiche Felder, gleiche Antworten, kein Weg zu ORDSYS |

Ausgeklammert bleiben Kompression und Deduplizierung der SecureFiles (Option Advanced Compression) und JSON Relational Duality (erst ab 23ai).

Vorher das Inventar `install/00_pruefung/48_inventar_stufe8.sql`; Fragen und Befunde in [stufe8.md](pruefung/stufe8.md). Nebenbei abgelöst: `stufe6_`, `stufe6b_` und `stufe7a_aktualisieren.sql` – mit den heutigen Dateien hätten 6 und 7a ORDX ersetzt und wären danach an ihrer Versionsprüfung abgebrochen.

#### Stufe 8a – Bauplan (22.12.2026)

Zehn Entscheidungen nach dem Inventar, alle wie empfohlen („8a mit 1–10 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Lieferung | ein Einspielskript als SYS (`stufe8a_aktualisieren.sql`), dann `migration.sql` als ORD_DEMO |
| 2 | Regeln | an echten Spalten (`KENNUNG`, `ART`, Verweis auf `KA_MEDIUM`), keine am JSON |
| 3 | Inhalt des Dokuments | alles über das Medium: Kopf, Datei, Technik, Metadaten, Position, Merkmale, Textsprache, Status und Befunde; der Volltext bleibt in `KA_TEXT` |
| 4 | Zahlen und Zeiten in EXIF | nach einer festen Feldliste aus Oracles Schema, nie nach dem Aussehen |
| 5 | XMP | Liste nur, wo XMP eine hat, sonst ein einzelner Wert |
| 6 | Bearbeitetes XMP | eigener Abschnitt mit Fassung, Feldern und Wortlaut; das XMP der Datei bleibt daneben |
| 7 | `KA_MODERN_BILD` | 71 Zeilen mit den Nummern aus `KA_ABLEITUNG`, auch Vorschau und Standbilder |
| 8 | `ORDX_MODERN` | Analyse, Metadaten, Merkmale, Ähnlichkeit, Text, Bildbefehle, Prüfsumme; `ORDX_INFO` wird unabhängig von ORDSYS |
| 9 | Veraltet | wenn sich Original, Kopfsatz, XMP-Fassung, Ableitungen oder die ersten beiden Stellen der ORDX-Version ändern |
| 10 | Prüfen | Teil 105: gleiche Prüfsummen für 92 Medien und 71 Bilder, Felder, Typen, veraltet und nachgeholt, kein Weg zu ORDSYS |

Beim Bau festgelegt:

- **Kopfsatz:** Verglichen wird ein Fingerabdruck (`ORA_HASH` je Feld, mit Sammlung und Ort), nicht `GEAENDERT_AM` – das zählt nur ganze Sekunden. Die Sicht `KA_MODERNQUELLE` rechnet ihn einmal für beide Seiten.
- **Schritt `MODERN`:** eigene Phase nach `ABLEITEN`, je Medium eine Transaktion, auch für Medien mit `FEHLER`. Scheitert er, ist das eine Warnung; das klassische Medium bleibt.
- **Fehlerfälle:** `technik`, `format` und `mime` bleiben weg wie in den ORDSYS-Attributen; was die Engine fand, steht in `befunde` und `meldung`. So geben klassisch und modern in 8b dieselben Antworten.
- **Gegenprobe:** Technik kommt aus der Kopie, nicht aus dem ORDSYS-Objekt; Format, MIME und Maße müssen dazu passen, sonst steht ein Hinweis in `KA_MODERN.HINWEISE`.
- **XMP in PDF-Dateien** steht wie bei Bildern unter `metadaten.xmp`.
- **Einspielen:** `stufe8a_aktualisieren.sql` hebt 7a, 7b und 7c in einem Zug; `stufe7b_aktualisieren.sql`, `stufe7c_ordx.sql` und `stufe7c_aktualisieren.sql` sind abgelöst und weisen nur noch den Weg. Es prüft als SYS die ganze Hülle der Abhängigkeiten, denn ORD_DEMO sieht von ORDX nur die Schnittstellen.
- **Java:** nur die neue Nummer 0.7.2.
- **Form (nach dem ersten Lauf):** `KA_MODERN.FORM` zählt den Aufbau des Dokuments; ändert er sich, gilt die Zeile als veraltet (ergänzt Nr. 9). Zeitpunkte in EXIF stehen als `timestamp` wie `aufgenommen_am`. Gelesen werden sie mit `RETURNING TIMESTAMP`; `RETURNING DATE` lässt die Uhrzeit weg.
- **Regel für den Typ `JSON`:** nie dieselbe Variable als Wert im `SELECT` und hinter `INTO`; und `JSON_MERGEPATCH` verschweigt Fehler (`NULL ON ERROR`).

#### Stufe 8b – Bauplan (22.12.2026)

Elf Entscheidungen, alle wie empfohlen („8b mit 1–11 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Lieferung | ein Skript als SYS (`stufe8b_aktualisieren.sql`), dann `vergleich.sql` als ORD_DEMO |
| 2 | Übersicht | Sicht `KA_MODERN_UEBERSICHT` mit den Spalten von `KA_MEDIUM_UEBERSICHT`; Anlage- und Änderungsdatum aus `KA_MEDIUM`; `QUELLE` entfällt, das gibt es nur in ORDSYS |
| 3 | Indizes | Schlagworte (Multivalue), Bildbreite und ein JSON-Suchindex mit den Vorgaben aus 7c, aktuell nach jedem COMMIT |
| 4 | Moderne Suche | Suchindex und der vorhandene Index auf `KA_TEXT` |
| 5 | Fragen | zehn, siehe [stufe8b.md](pruefung/stufe8b.md); weichen Antworten ab, zeigt es der Vergleich |
| 6 | Form | Paket `KA_VERGLEICH`: je Frage beide SQL, Treffer, gleich oder nicht, Zugriffsweg; Studio I kann es unmittelbar zeigen |
| 7 | Zeiten | Median aus 20 Aufrufen, als Größenordnung bezeichnet |
| 8 | Platz | belegt und wirklich benutzt, je Spur |
| 9 | Trockenlauf 26ai | Sicht `KA_TROCKENLAUF`: was fällt, was bleibt, was es ersetzt |
| 10 | Ersatz für `KA_SUCHE`, `KA_AEHNLICH`, `KA_RAUM` | nur als SQL in den Fragen; der Trockenlauf nennt offen, was noch keinen Ersatz hat |
| 11 | Prüfen | neuer Teil 106 |

Beim Bau festgelegt:

- **Die Fragen stehen als Text im Paket** und laufen als dynamisches SQL. `KA_VERGLEICH` hängt deshalb selbst nicht an ORDSYS: Fällt es weg, antwortet die moderne Seite weiter, die klassische meldet ihren Fehler in `FEHLER`.
- **Eine Spalte je Frage (`ZEILE`):** Gleich heißt, beide Seiten liefern dieselben Zeilen gleich oft. Was nur eine Seite hat, steht in `NUR_KLASSISCH` und `NUR_MODERN`.
- **Abhängigkeiten von ORDX** liefert `ORDX_INFO` (`objekte`, `kanten`), kein eigenes Paket: ORD_DEMO sieht dort keine Paketrümpfe, und die Selbstauskunft gehört dorthin. ORDX bleibt 0.7.2, Teilstufe 8b.
- **Vierte Spur `GEMEINSAM`** im Platzvergleich: Kopfsatz, Orte, Text, Positionen und Protokoll brauchen beide Archive.
- **Ersatz** (`JA`, `TEILS`, `NEIN`, `ENTFAELLT`) ist von Hand eingeordnet; ein neues Objekt, das an ORDSYS hängt, meldet sich mit „nicht eingeordnet“, und Teil 106 scheitert.
- **Umkreis** rechnet modern ohne Spatial-Index. `KA_POSITION` hängt nicht an ORDSYS und bleibt mit seinem Index auch nach dem Upgrade der bessere Weg.
- **Indizes legt ORD_DEMO an** (`36_modernindex.sql`, aus `vergleich.sql` und `laden.sql`), weil Lexer und Wortliste ihm gehören. Fehler ORA-20875 und 20876.

### Stufe 9 – Selbsttest, Matrix, Version 1.0 (22.12.2026)

Elf Entscheidungen, alle wie empfohlen („9 mit 1–11 A“):

| # | Thema | Entscheidung |
|---|---|---|
| 1 | Zuschnitt | 9a: Selbsttest und Matrix im Schema, das geladene Archiv bleibt; 9b: Version 1.0 |
| 2 | Selbsttest | Paket `KA_SELBSTTEST`, je Teil eine gespeicherte Prozedur; die Skripte 91–106 rufen sie nur noch auf, `selbsttest.sql` und der Prüfstand im Studio laufen weiter wie bisher |
| 3 | Ergebnisse | Läufe und Zeilen in zwei Tabellen, dazu eine Sicht mit den Änderungen gegenüber dem Lauf davor; das Dashboard im Studio (J) liest sie |
| 4 | Matrix | in der Datenbank: je ORDSYS-Methode, was sie in 21c tut, welcher Ersatz da ist und welcher Testteil ihn prüft; das Markdown dazu entsteht daraus |
| 5 | Testlücken | neuer Teil 107 prüft die Namen, die bisher kein Test ruft, mit Sollwerten |
| 6 | Abgebrochener Ladelauf | überführt die schon geladenen Medien noch nach `KA_MODERN` |
| 7 | Rohpixel (`setProperties(description)`) | bleiben draußen, in der Matrix „nicht vorgesehen“ |
| 8 | Versionsnummer (9b) | ORDX und ORD_DEMO werden 1.0.0 |
| 9 | Aufräumen (9b) | die acht abgelösten Nachträge der Stufen 4d bis 7c löschen, Protokolle ohne Stufe im Namen |
| 10 | Abnahme (9b) | neu installieren, laden, Selbsttest |
| 11 | Studio | Nachtrag 0.18.1 zusammen mit 9b |

#### Stufe 9a – Festlegungen beim Bau

- **Ein Rahmen, 18 Prozeduren:** `KA_TEST_91` bis `KA_TEST_108` melden nur noch; `KA_SELBSTTEST` zählt, gibt aus und merkt sich das Ergebnis. Die Zeilen und die Summenzeile sehen aus wie vorher.
- **Dynamischer Aufruf:** Der Rahmen hängt an keinem Test und damit nicht an Oracle Multimedia. Fällt es weg, meldet er die Teile, die nicht mehr laufen.
- **Gemerkt wird in eigener Transaktion,** weil die Tests zurückrollen. Je Teil bleiben 20 Läufe.
- **`WECHSEL`** in `KA_PRUEFVERGLEICH`: `ERSTER LAUF`, `NEU`, `NEU FEHLER`, `WIEDER OK`, `ENTFALLEN`, `GLEICH`. Gleiche Namen im selben Lauf zählen der Reihe nach.
- **Rechte:** In gespeicherten Prozeduren zählen Rechte aus Rollen nicht. ORD_DEMO bekommt deshalb zwei Sichten von Oracle Text ausdrücklich (`CTX_USER_PENDING`, `CTX_USER_INDEX_ERRORS`).
- **Die Matrix ruft wirklich:** `KA_MATRIX.pruefen` baut aus dem Data Dictionary für jede Fassung jeder Methode einen Aufruf mit passenden Werten und hält fest, ob sie wirft, ohne Wirkung läuft oder arbeitet. Was sie ersetzt, folgt derselben Namensregel wie in den Teilen 95 und 100.
- **„Geprüft“ heißt: Der Name steht in einem Test.** Das liest `KA_MATRIX` aus dem Quelltext der Testprozeduren. Bei mehreren Fassungen sagt es nicht, dass jede davon läuft.
- **Zwei Dateien:** `KOMPATIBILITAET.md` bleibt der von Hand geschriebene Überblick mit Formaten und Regeln. `KOMPATIBILITAET_METHODEN.md` schreibt `matrix.sql`.
- **Fund beim Schreiben von Teil 107:** `set_mime_type` setzte in allen vier Paketen `updateTime` nicht und nahm NULL an. Oracle tut beides anders; ORDX jetzt auch (NULL ergibt ORA-20707).
- Neue Fehler ORA-20880 (Teil gibt es nicht) und ORA-20881 (in dieser Sitzung läuft schon ein Teil).

#### Stufe 9b – Festlegungen beim Bau

- **1.0.0 ist dieselbe Engine wie 0.7.2.** In Java ändert sich nur die Klasse `Version`; alle Sollwerte in `media/` bleiben bis auf ihre Kopfzeile gleich.
- **Neue Installation statt Nachtrag:** Mit der ersten Stelle gälte in einem geladenen Archiv alles Gerechnete als veraltet (Ableitungen, Merkmale, Metadaten, Text, `KA_MODERN`). Auf 1.0.0 führen deshalb nur `install.sql` und `laden.sql`.
- **ORD_DEMO bekommt eine Version:** Paket `KA_INFO` mit `version`, `stufe`, `teilstufe` und `pakete`. Es sammelt die Stände der Pakete dynamisch ein und hängt so an keinem davon – auch nicht an Oracle Multimedia.
- **Der Stand eines Pakets bleibt die Teilstufe seiner letzten Änderung** (`KA_LADEN` 9a, `KA_ABLEITEN` 7b). ORD_Studio vergleicht diese Stände als Text; eine „1.0“ dort stünde vor „4d“.
- **Versionsprüfungen in den Tests:** Sechs Teile verlangten 0.x nach Muster. Sie verlangen jetzt „ab“ ihrer Version, damit eine höhere sie nicht bricht.
- **`ordx_aktualisieren.sql`** war seit Stufe 5 nicht mehr zu gebrauchen (es erwartete am Ende 0.4.1). Jetzt allgemein: gleiche erste und zweite Stelle, sonst Abbruch vor den Java-Quellen.
- **Zwölf Skripte gelöscht statt acht:** Zu den acht abgelösten Nachträgen kommen die von 8a und 8b (seit 9a abgelöst), der von 9a (erwartet 0.7.2) und `stufe7a_ableiten.sql`.
- **Protokolle:** Name des Skripts oder Laufs, ohne Stufe. Die Protokolle der Stufen bleiben, wie sie sind; nichts wird umbenannt, kein Verweis bricht.
- **`install.sql`** übersetzt am Ende neu, was ungültig ist, und sagt, wie viel das war. Erwartet ist null: Die Skripte stehen in der Reihenfolge ihrer Abhängigkeiten (außerhalb der Datenbank geprüft).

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
| `KA_ORT` | Fundorte mit `SDO_GEOMETRY`, geprüft auf Punkt und SRID 8307; ab 4b mit Kürzel und Gemeinde |
| `KA_MEDIUM` | Kopfsatz: Kennung (ab 4b), Art, Titel, Sammlung, Ort, Aufnahmezeit, Dateiname, Prüfsumme, Dublette (ab 4b), Status, Meldung |
| `KA_BILD` | `bild` und `vorschau` (ORDImage), `stillimage` (SI_StillImage) |
| `KA_AUDIO` | `audio` (ORDAudio) |
| `KA_VIDEO` | `video` (ORDVideo), `standbild` (ORDImage), ab 6b `stillimage` (SI_StillImage) |
| `KA_DOKUMENT` | `dokument` (ORDDoc) |
| Sicht `KA_MEDIUM_UEBERSICHT` | alle Medien flach, Kenndaten direkt aus den ORDSYS-Attributen |
| Sicht `ONLINE_MEDIA` | eine Zeile je Medium mit allen Objektspalten, im Stil von `PM.ONLINE_MEDIA` |
| `KA_ROH` (4b) | dieselben Medien als nackte BLOBs, Eigenschaften aus `get_properties` als binäres XMLType |
| `KA_LADELAUF`, `KA_LADEPROTOKOLL` (4b) | Ladeläufe und Schritte je Medium |
| Sichten `KA_DUBLETTEN`, `KA_ROH_VERGLEICH`, `KA_LADESTAND` (4b) | Dubletten mit Original, Objekt- gegen relationale Spur, letzter Lauf je Medium |
| Paket `KA_LADEN` (4b) | Lader: Manifest → Archiv; ab 4d mit `stand`, `auswahl`, `anzahl`, `abbrechen`, `hinzufuegen`, `entfernen` |
| Spalten ab 4d | `KA_MEDIUM.herkunft`; `KA_LADELAUF.quelle`, `geplant`, `abbruch_am`, `sitzung` |
| `KA_ABLEITUNG` (5c) | Ableitungen als Baum je Medium: Eltern, Art, Herkunft, Befehl oder Wasserzeichen, Prüfsummen, Bild (`ORDImage`) |
| Sicht `KA_ABLEITUNGSBAUM` (5c) | Original und Ableitungen in Baumfolge, mit Rechenweg, Kenndaten und `AKTUELL` |
| Paket `KA_ABLEITEN` (5c) | rechnet Ableitungen mit der Bildwerkstatt von ORDX |
| `KA_MERKMAL` (6b) | Herkunft der Merkmale je Medium: Quelle, Prüfsumme, ORDX-Version, Dauer |
| Sicht `KA_BILDMERKMALE` (6b) | Merkmale je Bild und Film als Zahlen und Text, mit `AKTUELL` |
| Paket `KA_AEHNLICH` (6b) | Ähnlichkeitssuche, Farben und Paletten, Merkmale rechnen |
| `KA_METADATEN` (7b) | je Medium ORDIMAGE, EXIF, IPTC, XMP (objektrelational an Oracles Schemata) bzw. das `comments`-XML (binär an `urn:ordx:medium:1`), dazu eine bearbeitete Fassung des XMP |
| `KA_POSITION` (7b) | Position je Medium aus seiner Datei (Punkt, SRID 8307), Quelle EXIF, XMP, QUICKTIME oder AU |
| `KA_SPUR`, `KA_SPURPUNKT` (7b) | Spuren aus GPX-Dokumenten als Linie, ihre Punkte (mit Metern ab Start) und Wegpunkte |
| Sichten `KA_METADATENSTAND`, `KA_POSITIONEN` (7b) | abgelegte Metadaten je Medium mit `AKTUELL`; Punkte und Linien mit Fundort und Abstand |
| Pakete `KA_META`, `KA_RAUM` (7b) | Metadaten ablegen und bearbeiten; Positionen, Spuren, Umkreis, nächste, entlang (Oracle Spatial) |

Status eines Mediums: `NEU` → `GELADEN` → `ANALYSIERT` oder `FEHLER`.

### Spätere Stufen

| Tabelle | Inhalt | Stufe |
|---|---|:---:|
| `KA_MODERN` | je Medium SecureFile-BLOB + ein Dokument `JSON` (Migrationsspur), ohne ORDSYS; schreibt `KA_MIGRATION` | 8a |
| `KA_MODERN_BILD` | Vorschaubilder, Standbilder und Ableitungen als BLOB + `JSON`, Nummern wie `KA_ABLEITUNG` | 8a |
| Sicht `KA_MODERN_UEBERSICHT` | `KA_MODERN` flach, Spalten wie `KA_MEDIUM_UEBERSICHT` ohne `QUELLE` | 8b |
| Paket `KA_VERGLEICH`, Sichten `KA_PLATZVERGLEICH`, `KA_TROCKENLAUF` | zehn Fragen an beide Archive, Platz je Spur, was ohne Oracle Multimedia fällt und was es ersetzt | 8b |
| `KA_PRUEFLAUF`, `KA_PRUEFZEILE` | Selbsttest: je Lauf eines Teils eine Zeile, dazu seine Tests; schreibt `KA_SELBSTTEST` | 9a |
| Sichten `KA_PRUEFSTAND`, `KA_PRUEFVERGLEICH` | der letzte Lauf je Teil; Test für Test gegen den Lauf davor | 9a |
| `KA_KOMPATIBILITAET` | je Methode von Oracle Multimedia Verhalten, Ersatz und Testteile; schreibt `KA_MATRIX` | 9a |
| Sichten `KA_MATRIXSTAND`, `KA_ORDX_ABDECKUNG` | die Matrix in Zahlen; jeder Name von ORDX mit den Tests, die ihn nennen | 9a |
| Paket `KA_INFO` | Selbstauskunft des Schemas: Version 1.0.0, Stufe, Teilstufe, Stand jedes Pakets | 9b |

`KA_BILD.STILLIMAGE` und `KA_VIDEO.STILLIMAGE` enthalten seit 6b nur Merkmale und Kenndaten, keine Kopie des Bildes (Stufe 6, Entscheidung 7).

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
- Erledigt in 3c: Zeichensatz der Metadaten je Format (RIFF-INFO, AU-Anmerkung, AIFF-Textblöcke, QuickTime-Benutzerdaten in Mac Roman), AIFF-Füllbytes, Datenlänge abgeschnittener WAV (F08) und AVI ohne Index (F10). Erledigt in 3b: Zeilenauffüllung bei Sun-Raster-RLE, EOI-Prüfung bei JPEG (F02).
- Stufe 7: `sprache` aus dem Text (8 Dokumente ohne Sprachangabe), XML-Schema für comments registrieren (Namensraum `urn:ordx:medium:1`), Abgleich mit den XML-Schemata von ORDSYS – alle drei sind jetzt Teil des Plans (Entscheidungen 2, 7 und 11).
- Stufe 4 abgeschlossen: 4a (ORDX 0.4.0, [stufe4a.md](pruefung/stufe4a.md)), 4b (Küstenarchiv mit 92 Medien geladen, Teil 96 29/29, [stufe4b.md](pruefung/stufe4b.md)). Als Nächstes der Stufenplan für ORD_Studio.
- Nachtrag 4c (ORDX 0.4.1, Struktur-Beobachter, [stufe4c.md](pruefung/stufe4c.md)): am 21.12.2026 mit `@install/ordx_aktualisieren.sql` eingespielt; ORD_Studio `C3Check` 15/0.
- Nachtrag 4d (KA_LADEN für den Lade-Leitstand, [stufe4d.md](pruefung/stufe4d.md)): am 21.12.2026 mit `@install/stufe4d_aktualisieren.sql` eingespielt (zweiter Lauf; der erste scheiterte an ORA-00937 in der Zählung, ohne etwas zu ändern); Selbsttest 0 Fehler, Teil 96 29/29, Teil 97 22/22. ORD_Studio `DCheck` 34/0 (Läufe aus dem Studio, Abbruchwunsch, ein Lauf zur Zeit mit ORA-20805). Schönheitsfehler für den nächsten Nachtrag: die Kennungsspalte der DBMS_OUTPUT-Zeilen von `KA_LADEN` ist für `M<id>` zu schmal.
- Stufe 5a (ORDX 0.5.0, Bildwerkstatt, [stufe5a.md](pruefung/stufe5a.md)): außerhalb der Datenbank fertig geprüft; am 21.12.2026 eingespielt, Teil 98 im ersten Lauf 115 OK, 1 Fehler (W11: BMP mit RLE, das der BMP-Leser von Java 8 in der OJVM anders liest – der Schreiber ist angepasst, `WerkstattFaelle` liest jedes BMP mit RLE zusätzlich wie JDK 8). Im zweiten Lauf Selbsttest 0 Fehler, Teil 98 116 OK.
- Stufe 5b (ORDX 0.5.1, Wasserzeichen und Thumbnails, Paket `ORDX_SI`, [stufe5b.md](pruefung/stufe5b.md)): abgeschlossen – außerhalb der Datenbank `WerkstattFaelle` 230/230 und Probenlauf 60/60, am 21.12.2026 eingespielt, Selbsttest im ersten Lauf 777 Tests, 0 Fehler (Teil 98 155 OK, 1 INFO). Danach 5c.
- Stufe 5c (Ableitungsbaum, ORDX 0.5.2, `KA_ABLEITEN`, `KA_LADEN` 5c, [stufe5c.md](pruefung/stufe5c.md)): abgeschlossen – am 21.12.2026 im ersten Lauf eingespielt, 52 Vorschaubilder und 12 Demo-Ableitungen ohne Fehler, Selbsttest 823 Tests, 0 Fehler (Teil 99 45/45). Damit ist Stufe 5 fertig; als Nächstes ORD_Studio Stufe F (Werkstatt), danach Stufe 6 (Still Image).
- Stufe 6a (ORDX 0.6.0, Merkmale, Scores, `ORDX_SI`, [stufe6a.md](pruefung/stufe6a.md)): abgeschlossen – am 21.12.2026 eingespielt, Selbsttest im zweiten Lauf 954 Tests, 0 Fehler (Teil 100 131/131). Der erste Lauf fand einen Fehler in der Textform gespeicherter Merkmale.
- Stufe 6b (`KA_AEHNLICH`, `KA_MERKMAL`, `KA_LADEN` 6b, [stufe6b.md](pruefung/stufe6b.md)): abgeschlossen – am 21.12.2026 im ersten Lauf eingespielt, 52 Medien in 2,4 s gerechnet, Selbsttest 988 Tests, 0 Fehler (Teil 101 34/34). Damit ist Stufe 6 fertig; als Nächstes ORD_Studio Stufe G (Ähnlichkeit).
- Stufe 7a und 7b (Metadaten in ORDX 0.7.0, `KA_METADATEN`, `KA_RAUM`, [stufe7a.md](pruefung/stufe7a.md), [stufe7b.md](pruefung/stufe7b.md)): abgeschlossen – am 22.12.2026 Selbsttest im zweiten Lauf von 7b 1113 Tests, 0 Fehler (Teil 103 53 OK, 1 INFO). 7c Teil 1 (ORDX 0.7.1, Textauszug, [stufe7c.md](pruefung/stufe7c.md)): abgeschlossen – am 22.12.2026 Selbsttest 1126 Tests, 0 Fehler (Teil 104 13/13). 7c Teil 2 (Volltext im Archiv): abgeschlossen – im ersten Selbsttest 2 Fehler in Teil 104 (einer im Test, einer in der Sprachregel für Englisch), berichtigt; zweiter Lauf 1173 Tests, 0 Fehler (Teil 104 60/60). Damit ist Stufe 7 fertig; als Nächstes der Nachtrag für ORD_Studio und sein Stufenplan H.
- ORA-22288: der Lader protokolliert ihn mit eigenem Code; im Lauf 4b trat er nicht auf (Teil 96 meldet es bei jedem Selbsttest).
- Stufe 8: Plan bestätigt, Inventar am 22.12.2026 gelaufen ([stufe8.md](pruefung/stufe8.md)). Ergebnis: Der Plan trägt; Regeln gehören an echte Spalten statt an das JSON (ORA-00600 beim Einfügen), auch `ORDX_INFO` hängt an ORDSYS, der Platzvergleich muss die benutzten Bytes nennen. 8a ([stufe8a.md](pruefung/stufe8a.md)): abgeschlossen – Archiv überführt, Teil 105 im dritten Lauf 33 OK, 1 INFO, 0 Fehler. 8b (Vergleichen, [stufe8b.md](pruefung/stufe8b.md)): abgeschlossen – im ersten Lauf zehn von zehn Fragen mit derselben Antwort, Selbsttest 1239 Tests, 0 Fehler (Teil 106 31 OK, 1 INFO). Damit ist Stufe 8 fertig. Danach Studio I (Migration, 0.17.0 und 0.18.0).
- Stufe 9a (Selbsttest und Matrix im Schema, [stufe9a.md](pruefung/stufe9a.md)): abgeschlossen – am 22.12.2026 im zweiten Lauf eingespielt (der erste scheiterte an ORA-00984 im Rumpf von `KA_SELBSTTEST`), Selbsttest 1313 Tests, 0 Fehler (Teil 107 56/56, Teil 108 18/18); Matrix 315 Methoden in 412 Fassungen, alle werfen, alle ersetzt, alle in einem Test.
- Stufe 9b (Version 1.0, [stufe9b.md](pruefung/stufe9b.md)): gebaut – ORDX und ORD_DEMO 1.0.0, `KA_INFO`, zwölf Skripte gelöscht, Protokolle ohne Stufe im Namen. Abgeschlossen: Abnahme am 22.12.2026 im ersten Lauf – Installation ohne ungültige Objekte, 92 Medien geladen, Selbsttest 1314 Tests, 0 Fehler (Teil 91 25/25), Matrix 315 Methoden in 412 Fassungen, alle ersetzt und geprüft. Damit ist Stufe 9 fertig und der Stufenplan durch; als Nächstes ORD_Studio J (Dashboard).
