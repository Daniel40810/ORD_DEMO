# Stufe 7a – Metadaten: getMetadata, putMetadata, process (ORDX 0.7.0)

Stand 22.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 7“ (Entscheidungen 1–12) und „Stufe 7a – Festlegungen beim Bau“; Inventar und Nachläufe: [stufe7.md](stufe7.md).

7a kommt in zwei Lieferungen. **Teil 1:** Engine 0.7.0 mit Lesen und Schreiben, die Datenbankseite, das Schema für `comments`, Teil 102 des Selbsttests gegen die Sollwerte des Metadatenlaufs. **Teil 2:** der Generator-Nachtrag mit den Prüfbildern (IPTC in JPEG und TIFF, XMP in GIF und TIFF, UTF-16, nahe der JPEG-Grenze, kaputte Blöcke) und ihren Sollwerten vom Generator, `MetadatenFaelle` in der Engine und Teil 102 dazu (Entscheidungen 6 und 12) – siehe „Teil 2“ unten.

> **Außerhalb der Datenbank geprüft (Teil 1):** alle 61 Dokumente aus den 51 Bildern des Archivs und den Prüfbildern P01–P20 sind nach Oracles Schemata gültig (xmllint gegen die vier Dateien aus dem Inventar). XMP schreiben in JPEG (UTF-8, UTF-16), PNG, GIF (animiert, 12 Bilder bleiben), TIFF, zweimal hintereinander (ersetzt, nicht angehängt); process nach JPEG, PNG, GIF, TIFF, BMP und mit `nometadata`. Pillow und ImageMagick lesen EXIF und XMP der Ergebnisse. Die 134 Analysen für `comments` sind nach dem neuen Schema `urn:ordx:medium:1` gültig. Alle Fallklassen der Engine bestehen (Erkennung 43, Bild 36, Medien 33, Struktur 14, Werkstatt 230, Merkmale 75), der Prüflauf 134/134, der Probenlauf 60/60 (21 Proben mit anderen Hinweisen, siehe unten), Rezeptlauf, Merkmallauf und der neue Metadatenlauf (51 Bilder, 57 Dokumente).
> **In der Datenbank (22.12.2026, erster Lauf):** `stufe7a_aktualisieren.sql` ohne Fehler (0.7.0, Java = PL/SQL), `stufe7a_ableiten.sql` 52 Vorschaubilder und 12 Demo-Ableitungen ohne Fehler. Im Selbsttest übersetzte Teil 102 nicht: `XMLQUERY` verlangt eine Zeichenkette als Literal, nicht zusammengesetzt (ORA-19109) – jetzt über `EXECUTE IMMEDIATE` wie die anderen Abfragen. In den älteren Teilen fielen 5 Tests durch, alle Folgen von 0.7.0: 95 (Versionsprüfung bis 0.6), 98 (thumbnail gegen processCopy ohne `nometadata`), 99 (zweimal der Rechenweg der Vorschau ohne `nometadata`), 101 (Merkmale aus 0.6 gelten als veraltet). Nachgezogen, siehe unten.
> **Zweiter Lauf:** Teile 91–101 bestanden, `stufe7a_ableiten.sql` dazu 50 Merkmale neu. Teil 102 24 von 26: (1) `getMetadata` mit ALL warf bei F02 (abgeschnittenes JPEG, ORDX-0202) – richtig, denn ohne lesbares Bild gibt es keine ordImageAttributes, aber der Test erwartete es nicht; (2) die Dokumente der Folge waren Knoten aus `XMLTABLE`, keine eigenen Dokumente – `isSchemaValid` lieferte für sie 0, `putMetadata` mit einem Dokument direkt aus `getMetadata` scheiterte deshalb mit ORA-20707 statt ORDX-0805. Behoben: `ORDX_IMAGE` gibt jedes Dokument neu geparst zurück und prüft auch das XMP für `putMetadata` an einer neu geparsten Kopie; Teil 102 erwartet den Fehler bei unlesbaren Bildern und prüft bei den Fehlerfällen auch die ORDX-Nummer.
> **Dritter Lauf:** Teile 91–101 bestanden, Teil 102 28 von 29 – 47 von 47 Bildern mit Arten, Dokumenten und SHA-256 wie außerhalb, 97 von 97 Dokumenten gültig, ALL wirft genau bei F02, F05, F11, F12. Der eine Fehlschlag lag im Test: er erwartete FEHLER bei jedem Befund 01xx, auch bei den Warnungen 0110 und 0111 (F03 PNG mit Endung .jpg, F13 ohne Endung). Jetzt nur bei den Befunden der Erkennung mit Stufe FEHLER (0101–0104, 0112).
> **Vierter Lauf:** Selbsttest 0 Fehler (1017 Tests in den Teilen 91–102), Teil 102 29 von 29: 49 von 49 Bildern wie außerhalb, 2 von 2 Fehlerfällen mit FEHLER, 97 Dokumente gültig. **Teil 1 fertig.**

## Lesen (getMetadata)

| Format | EXIF | IPTC | XMP |
|---|---|---|---|
| JPEG | APP1 `Exif` | APP13 `Photoshop 3.0`, Ressource 0x0404 (mehrere APP13 hintereinander) | APP1 mit dem Namensraum von XMP |
| TIFF | das erste Verzeichnis selbst (TiffIfd), dazu EXIF-, GPS- und Interoperabilitäts-Verzeichnis | Tag 33723, sonst Tag 34377 (Photoshop-Ressourcen) | Tag 700 |
| PNG | `eXIf` | – | `iTXt` mit dem Schlüssel `XML:com.adobe.xmp` (auch komprimiert) |
| GIF | – | – | Anwendungserweiterung `XMP DataXMP` |

- **Unlesbares Bild:** Mit `ALL` oder `ORDIMAGE` wirft `getMetadata` wie `setProperties` (ORA-2070x), denn ohne lesbares Bild gibt es keine ordImageAttributes; `XMP`, `EXIF` und `IPTC-IIM` lesen die Metadaten trotzdem (F02, F05, F11, F12).
- **Eigene Dokumente:** Jedes Element der Folge ist ein eigenes `XMLType`-Dokument (neu geparst), damit `isSchemaValid`, `putMetadata` und das Einfügen in schemagebundene Spalten gehen.
- **Folge** wie in Oracles Dokumentation: `ordImageAttributes`, `xmpMetadata`, `exifMetadata`, `iptcMetadata` – jedes nur, wenn das Bild es hat und mindestens ein Feld des Schemas darin steht. `ORDIMAGE` kommt beim Objekt aus seinen Attributen, beim BLOB/BFILE aus dem Inhalt. Typen: `ALL`, `ORDIMAGE`, `EXIF`, `XMP`, `IPTC-IIM` (auch `IPTC`), sonst ORDX-0801.
- **EXIF:** alle Felder des Schemas außer denen, die Oracles Schema selbst als nicht gelesen nennt (TransferFunction, WhitePoint, PrimaryChromaticities, YCbCrCoefficients, ReferenceBlackWhite, StripOffsets, RowsPerStrip, StripByteCounts, JPEGInterchangeFormat(Length), ISOSpeedRatings, OECF, SubjectArea, MakerNote, SpatialFrequencyResponse, SubjectLocation, CFAPattern, DeviceSettingDescription, ImageUniqueID) und ohne die Platzhalter `TiffField1` usw. Codes werden zu den Wörtern des Schemas; Zeiten `JJJJ:MM:TT hh:mm:ss` zu `xsd:dateTime`; GPS-Grad aus drei Brüchen zur Dezimalzahl; `Flash` als Gruppe. **Zahlen aus Brüchen:** höchstens 6 Nachkommastellen, kaufmännisch gerundet, ohne Nullen am Ende. Text: UTF-8, wenn die Bytes gültiges UTF-8 sind, sonst ISO-8859-1; Teile zwischen NUL mit „, “ verbunden.
- **IPTC:** die Datensätze 2:00 … 2:135 aus Oracles Liste in der Reihenfolge des Schemas (2:100 = `country`, 2:101 = `location` wie bei Oracle). Text ISO-8859-1 wie Oracle; sagt 1:90 UTF-8 an (ESC % G), UTF-8. Felder mit einem Wert nehmen den ersten; 2:26/2:27 und 2:80/2:85 werden der Reihe nach zu Paaren.
- **XMP:** Die Kodierung bestimmt ORDX selbst (BOM, sonst die Lage der Nullbytes, sonst UTF-8); SAX liest danach Zeichen, ohne DOCTYPE und Entitäten von außen. Ins Dokument kommt das erste `rdf:RDF` mit allen Namensräumen, die dort gelten (fehlt ein Standard-Namensraum, steht `xmlns=""` daran); Kommentare und Verarbeitungsanweisungen darin fallen weg.
- **Hinweis ORDX-0810** (Stufe OK) für jeden Wert, der in der Datei steht, den das Schema aber nicht zulässt: ein Code ohne Wort (Compression 5 = LZW, ResolutionUnit 1), BitsPerSample außer 8,8,8 und 16,16,16, eine Breite über 90 Grad, ein Datum, das keins ist, IPTC-Dringlichkeit 1 (das Schema erlaubt 2 bis 8). Kaputte Blöcke: **ORDX-0210** (Warnung), der Rest wird weiter gelesen.

## Schreiben (putMetadata)

Nur XMP, wie bei Oracle. `xmlData` muss nach Oracles Schema `xmp` gültig sein (`isSchemaValid`, sonst ORA-20707), der Typ `XMP` (sonst ORA-20707). Das Paket bekommt den `xpacket`-Rahmen und `x:xmpmeta` mit `x:xmptk="ORDX 0.7.0"`, kein Polster.

| Ziel | wohin | Kodierung |
|---|---|---|
| JPEG | APP1 hinter APP0 und einem vorhandenen APP1 `Exif`; höchstens 65501 Byte (ORDX-0803) | UTF-8, UTF-16 (= UTF-16BE), UTF-16BE, UTF-16LE |
| TIFF | Tag 700 (UNDEFINED) in einem neuen ersten Verzeichnis am Ende der Datei; alle anderen Einträge bleiben, Verweise bleiben gültig | wie JPEG |
| PNG | `iTXt` vor dem ersten `IDAT`, unkomprimiert | nur UTF-8 (sonst ORDX-0804) |
| GIF | Anwendungserweiterung hinter der globalen Farbtabelle, mit dem Anhang von 258 Byte | nur UTF-8 |

Vorhandenes XMP wird ersetzt; alles andere in der Datei bleibt Byte für Byte. Andere Formate: ORDX-0805 (ORA-20706). Die neue Datei wird mit den Lesern von ORDX geprüft; am Objekt stimmen danach `contentLength` und die anderen Attribute.

## process nimmt Metadaten mit (Entscheidung 5)

| Ziel | EXIF | IPTC | XMP |
|---|---|---|---|
| JPEG | APP1 | APP13 | APP1 (bis 65501 Byte) |
| TIFF | Einträge im ersten Verzeichnis, EXIF- und GPS-Verzeichnis | Tag 33723 | Tag 700 |
| PNG | `eXIf` | – | `iTXt` (UTF-8) |
| GIF | – | – | Erweiterung (UTF-8) |
| BMP, PNM, TGA, Sun Raster, WBMP | – | – | – |

- **EXIF wird neu geschrieben** (Byte-Reihenfolge des Ziels): aus dem ersten Verzeichnis ImageDescription, Make, Model, Orientation, XResolution, YResolution, ResolutionUnit, Software, DateTime, Artist, Copyright; dazu das EXIF-Verzeichnis ohne MakerNote mit **PixelXDimension/PixelYDimension = neue Maße**, das Interoperabilitäts- und das GPS-Verzeichnis. Das Vorschaubild im zweiten Verzeichnis fällt weg. Nach TIFF bleiben Auflösung und Maße die des Schreibers. Orientation bleibt, wie sie war.
- IPTC und XMP gehen unverändert mit; XMP nach PNG und GIF als UTF-8.
- Was nicht mitgeht, nennt **ORDX-0611** mit Art und Grund („EXIF: GIFF trägt kein EXIF“, „EXIF, XMP: BMPF trägt keine Metadaten“), ebenso `nometadata` („EXIF, XMP: nometadata“).
- **Thumbnails ohne Metadaten:** `ORD_IMAGE.thumbnail`, `SI_GetThmbnl`, `SI_GetSizedThmbnl` und die Vorschaubilder von `KA_ABLEITEN` hängen `nometadata` an den Befehl.

**Folgen für die Sollwerte:** Im Probenlauf haben 21 Proben andere Hinweise (meist entfällt ORDX-0611), 6 JPEG-Proben andere Bytes und SHA-256; PNG-, GIF- und TIFF-Proben vergleichen Pixel und bleiben. Im Rezeptlauf ändern sich 8 der 12 Demo-Ableitungen (Bytes) und bei allen 52 Vorschaubildern nur der Befehl. Deshalb rechnet `@install/stufe7a_ableiten.sql` schon in 7a alle Ableitungen neu (Entscheidung 5 sah das für 7b vor) – sonst fiele Teil 99 bis 7b durch. Dasselbe Skript rechnet auch die Merkmale neu: `KA_BILDMERKMALE` nennt Merkmale aus 0.6 unter 0.7 veraltet (erste zwei Stellen), obwohl die Werte gleich bleiben (`media/merkmale.json` ändert sich nur in `engine`).

**Ältere Selbsttest-Teile:** 95 nimmt 0.7 an, 98 vergleicht `thumbnail` mit `processCopy maxScale=80 80 nometadata`, 99 erwartet die Rechenwege der Vorschaubilder mit `nometadata`.

## Datenbank

| Paket | neu |
|---|---|
| `ORDX_ENGINE` (intern) | `metadaten_blob`, `metadaten_bfile`, `xmp_schreiben_blob`, `xmp_schreiben_bfile` |
| `ORDX_FORMAT` | `metadaten(ORDSource \| BLOB \| BFILE, …, p_xml IN OUT CLOB)` – die Dokumente in einem Element `metadaten`; `xmp_schreiben(ORDSource \| BLOB \| BFILE, …, p_ziel IN OUT BLOB)`; beide werfen nicht |
| `ORDX_IMAGE` | `get_metadata(ORDImage \| BLOB \| BFILE, p_metadata_type DEFAULT 'ALL') RETURN SYS.XMLSequenceType`; `put_metadata(ORDImage IN OUT, xmlData, type DEFAULT 'XMP', encoding DEFAULT 'UTF-8')`, statisch `put_metadata(BLOB \| BFILE, dest IN OUT BLOB, xmlData, type, encoding)`; Thumbnails mit `nometadata` |
| `ORDX_SI` | Thumbnails mit `nometadata` |
| `ORDX_INFO` | 0.7.0, Stufe 7, Teilstufe 7a |
| `29a_ordx_schema.sql` (neu) | Schema `urn:ordx:medium:1` mit der URL `http://xmlns.ordx.local/medium-1.xsd`, global, Eigentümer ORDX, binär; `11_aufraeumen.sql` entfernt es |
| `KA_ABLEITEN` | Vorschaubilder mit `nometadata` (Stand bleibt 5c) |

Die Folge baut PL/SQL: `ordImageAttributes` (beim Objekt aus den Attributen, sonst aus einer Analyse wie `getProperties`), danach die Kinder des Elements `metadaten` aus der Engine (`XMLTABLE`). Die Dokumente sind gewöhnliches `XMLType`; sie lassen sich in die objektrelational gebundenen Spalten von `KA_METADATEN` (7b) einfügen.

**Neue Befunde:** 0801 Metadatentyp unbekannt (ORA-20707), 0802 XMP ungültig (ORA-20707), 0803 XMP-Paket zu groß (ORA-20706), 0804 Kodierung geht nicht (ORA-20707), 0805 Format kann kein XMP (ORA-20706), 0810 Metadatum ausgelassen (Hinweis).

## Sollwerte und Teil 102

Der **Metadatenlauf** (Run in NetBeans, nach dem Merkmallauf) liest die Metadaten aller Bilder des Manifests (Teil 1: die 51 des Archivs samt Fehlerfällen; ab Teil 2 dazu die 29 Prüfbilder, zusammen 80) und schreibt `media/metadaten.json`: je Bild die Arten in der Datei, die Zahl der Dokumente, die SHA-256 des Elements `metadaten` in UTF-8 (so wie es `ORDX_FORMAT.metadaten` in den CLOB schreibt) und die Codes der Befunde. Protokoll [stufe7_metadaten.txt](stufe7_metadaten.txt).

**Teil 102** (`install/90_pruefung/102_selbsttest_stufe7a.sql`, als ORD_DEMO, schreibt nichts fest):

| Bereich | Prüfung |
|---|---|
| ENGINE | 0.7.x, Teilstufe ab 7a, Java = PL/SQL; Schema `urn:ordx:medium:1` binär mit Eigentümer ORDX |
| LESEN | jedes Bild: Arten, Dokumente und SHA-256 des XML wie außerhalb; die Fehlerfälle F01 und F06 mit FEHLER |
| GÜLTIG | jedes Dokument jedes Bilds nach seinem Schema (`isSchemaValid`), `ordImageAttributes` zuerst; ALL wirft nur bei unlesbaren Bildern |
| SOLL (Teil 2) | jedes Bild mit Sollwerten des Generators: Dokumente, Felder, Zahl der ORDX-0810 und ORDX-0210; P43–P51 einzeln |
| TYP | B01 mit ALL, ORDIMAGE, EXIF, XMP, IPTC-IIM, iptc; Titel, Make, Breite; das Objekt |
| PUT | JPEG (EXIF bleibt Byte für Byte, zweimal schreiben ersetzt), UTF-16, PNG, GIF, TIFF, am Objekt (contentLength); Teil 2: GIF mit XMP ersetzt (P46), TIFF mit IPTC in UTF-16LE (P45), JPEG über der Grenze ORA-20706, PNG ohne Grenze |
| PROCESS | EXIF und XMP gehen mit (320 × 180 im EXIF), `nometadata` und BMP mit ORDX-0611, nach PNG, Thumbnail ohne; Teil 2: P43 nach TIFF mit IPTC |
| KOMMENTAR | die Analysen der Töne, Filme und Dokumente in `KA_ROH` nach `urn:ordx:medium:1` gültig |
| FEHLER | Typ FOO, Ton statt Bild, `putMetadata` mit EXIF, ungültiges XMP, PNG in UTF-16, BMP |

## Einspielen

1. NetBeans, ORDX_Engine: **Clean and Build**, dann **Run** – schreibt `21_ordx_java.sql` (109 Quellen) und die Sollwerte `media/bearbeitung.json`, `ableitungen.json`, `merkmale.json` und neu `metadaten.json`.
2. Als SYS: `@install/stufe7a_aktualisieren.sql` (Protokoll `stufe7a_aktualisieren.txt`).
3. Als ORD_DEMO: `@install/stufe7a_ableiten.sql` – alle Vorschaubilder, Demo-Ableitungen und Merkmale neu.
4. Als ORD_DEMO: `@install/selbsttest.sql` (neu: Teil 102; Protokoll jetzt `stufe7a_selbsttest.txt`).

## Teil 2: Prüfbilder des Generators, MetadatenFaelle (22.12.2026)

**Generator-Nachtrag 7a** (`tools/MedienGenerator`, Stand `7a`, Einzelheiten in seiner README): neun Prüfbilder P43–P51 – IPTC in JPEG (UTF-8 mit 1:90 und ISO-8859-1 auf zwei APP13 verteilt) und in TIFF (Tag 33723 als LONG), XMP in GIF und TIFF, XMP in UTF-16, ein XMP-Paket von genau 65504 Byte, kaputtes EXIF und IPTC, kaputtes XMP, EXIF im PNG-Block `eXIf` mit komprimiertem `iTXt`. Dazu für **jedes** Bild ohne Fehlerfall (42 Archiv, 29 Prüfbilder) die Sollwerte von getMetadata im Manifest (`metadaten`: Dokumente, Felder, ausgelassene Werte, kaputte Blöcke) – geschrieben aus dem, was der Generator in die Datei legt, nicht aus einer Analyse (Entscheidung 6). Die 134 Medien bis 3c bleiben Byte für Byte gleich, das Archiv bei 92 Medien; das Manifest hat jetzt 143.

**Engine:** Der Metadatenlauf liest alle 80 Bilder und vergleicht jedes mit den Sollwerten (bei einer Abweichung schreibt er `metadaten.json` nicht). `MetadatenFaelle` (Run File) prüft dasselbe, jedes Dokument gegen Oracles Schemata aus `doc/pruefung/lokal/` und rund 60 Einzelfälle: die Typen, XMP schreiben in jedes Format mit allen Kodierungen (ersetzt, nicht angehängt; IPTC, EXIF und Pixel bleiben), die Grenze von JPEG (ORDX-0803) und PNG ohne Grenze, ORDX-0802/0804/0805, process mit EXIF, IPTC und XMP nach JPEG, TIFF, PNG, GIF, BMP und mit `nometadata`.

**Was der Nachtrag an der Engine fand:** Die Analyse meldete `gps` nicht, wenn das XMP in UTF-16 steht (P47) – die Suche nach `GPSLatitude` kannte nur ASCII. Jetzt auch UTF-16BE und -LE. Das ändert kein Ergebnis bisheriger Dateien; die Version bleibt 0.7.0 (Stand am Ende von 7a), `21_ordx_java.sql` ist neu.

**Selbsttest:** Teil 92 erwartet 143 Medien, Teil 93 71 Bilder mit 44 Pixel-Prüfsummen, Teil 94 143 Medien, alle drei das Manifest ab Stand 7a. Teil 102 neu: SOLL (jedes Bild mit Sollwerten in der Datenbank, die neun Prüfbilder einzeln), PUT mit P46, P45 und der Grenze, PROCESS mit P43 nach TIFF.

> **Außerhalb der Datenbank geprüft (Teil 2):** Generator 143 Medien, die 134 alten Byte für Byte gleich; Prüflauf 143/143 (vor der Korrektur P47 `gps`), Metadatenlauf 80 Bilder, 74 Dokumente, 71 mit Sollwerten ohne Abweichung (absichtlich verfälschte Sollwerte werden erkannt); `MetadatenFaelle` 131/131, 74 Dokumente nach Oracles Schemata gültig; alle anderen Fallklassen bestehen.
> **In der Datenbank (22.12.2026, erster Lauf Teil 2):** Generator 143 Medien, Metadatenlauf 80 Bilder ohne Fehler, `MetadatenFaelle` 131/131 (auch auf dem zweiten Rechner), `stufe7a_aktualisieren.sql` ohne Fehler. Selbsttest: Teile 94–101 bestanden; Teil 102 43 von 44 – SOLL 71 von 71 Bildern mit 550 Feldern gleich, alle neun Prüfbilder einzeln richtig, GIF ersetzt, TIFF behält IPTC, JPEG über der Grenze ORA-20706. Drei Fehlschläge lagen in den Tests: P49 warnt wegen des kaputten EXIF schon beim Lesen der Struktur, das Manifest sagte das nur für die volle Tiefe (`erwartung_voll`), Teil 92 und 93 erwarteten deshalb OK; und die Schwelle „64 KB mehr“ beim PNG übersah, dass das alte XMP von B04 ersetzt wird. Jetzt: `erwartung` gilt bei einem Medium ohne Fehlerfall in jeder Tiefe (Generator, Prüflauf, Teil 92 und 93), die Schwelle ist 60 KB und das XMP wird wieder gelesen.
> **Zweiter Lauf Teil 2:** Selbsttest 0 Fehler (1059 Tests in den Teilen 91–102): Manifest-Abgleich 143/143, volle Prüfung 71 Bilder mit 44 Pixel-Prüfsummen, Teil 102 44/44 (SOLL 71 von 71 Bildern, 550 Felder). **Stufe 7a fertig.**

### Einspielen (Teil 2)

1. NetBeans, **MedienGenerator**: Run (F6) – schreibt die neun Prüfbilder und das Manifest (Stand 7a, 143 Medien).
2. NetBeans, **ORDX_Engine**: Clean and Build, dann Run (F6) – Prüflauf 143, Metadatenlauf 80 Bilder; optional Run File auf `MetadatenFaelle`.
3. Als SYS: `@install/stufe7a_aktualisieren.sql` (neue Java-Quellen).
4. Als ORD_DEMO: `@install/selbsttest.sql`.
