# Stufe 5a – Bildwerkstatt: process, processCopy, ORD_IMAGE (ORDX 0.5.0)

Stand 21.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 5“ (Entscheidungen 1–14, alle Variante A) und „Stufe 5a“ (Festlegungen beim Bau).

> **Gebaut und außerhalb der Datenbank geprüft:** ORDX 0.5.0 mit der Bildwerkstatt, `WerkstattFaelle` **186/186** (nach der Korrektur unten; vorher 179) ([stufe5a_werkstattfaelle.txt](stufe5a_werkstattfaelle.txt)), Probenlauf **46/46** ([stufe5_proben.txt](stufe5_proben.txt)), Prüflauf 134/134, `BildFaelle` 36/36, `ErkennungsFaelle` 43/43, `MedienFaelle` 33/33, `StrukturFaelle` 14/14. `21_ordx_java.sql` neu erzeugt (90 Quellen, vorher 70).
> **In der Datenbank, erster Lauf (21.12.2026):** `@install/stufe5_aktualisieren.sql` als SYS um 07:15 fehlerfrei – 90 Java-Quellen gültig, ORDX und ORD_DEMO ohne ungültige Objekte, „ORDX jetzt: 0.5.0 (Teilstufe 5a, Java 0.5.0)“, 92 Medien vorher und nachher ([stufe5_aktualisieren.txt](stufe5_aktualisieren.txt)). Selbsttest ([stufe5a_selbsttest.txt](stufe5a_selbsttest.txt)): Teile 91–97 ohne Fehler; **Teil 98: 118 Tests, 115 OK, 1 FEHLER, 2 INFO (88,3 s)** – alle Befehle, Aufrufe, ORD_IMAGE-Formen, Fehlerfälle, Katalog und Umfang gleich; von den 46 Proben 45 gleich, **W11** (BMP mit RLE8) mit anderer Pixel-Prüfsumme. Ursache und Korrektur im nächsten Abschnitt; die Engine bleibt 0.5.0 (5a war noch nicht abgeschlossen).
> **Zweiter Lauf nach der Korrektur (21.12.2026):** `stufe5_aktualisieren.sql` um 07:35 fehlerfrei (vorher und nachher 0.5.0/5a, 90 Quellen gültig, alle Objekte gültig, 92 Medien). Selbsttest um 07:38: Teile 91–97 ohne Fehler, **Teil 98: 118 Tests, 116 OK, 0 Fehler, 2 INFO (46,3 s) – bestanden**; alle 46 Proben gleich den Sollwerten von außerhalb, W11 jetzt OK. `WerkstattFaelle` 186/186. Die Proben dauerten 28,4 s statt 61,6 s im ersten Lauf; am längsten W07 (GIF mit Floyd-Steinberg, 7,3 s statt 15,9 s) und W11 (3,5 s).

## Befund W11: BMP mit RLE und der Leser von Java 8

In der Datenbank dekodiert ORDX BMP über ImageIO der OJVM (JDK 1.8.0_301), außerhalb über das ImageIO der jeweiligen JVM. Der Vergleich der Quelltexte von `BMPImageReader` (jdk8u gegen jdk21u) zeigt zwei Eigenheiten von JDK 8, die später behoben wurden:

1. **RLE8 und RLE4:** Eine Zeile wird nur mit dem Zeilenende `00 00` in das Bild übernommen. Der Schreiber schloss die letzte Zeile direkt mit dem Bildende `00 01` ab (das erlaubt das Format) – JDK 8 verwarf deshalb die oberste Zeile, sie blieb Palettenindex 0. Genau das traf W11.
2. **RLE4:** Nach einem absoluten Lauf mit ungerader Pixelzahl berechnet JDK 8 das Füllbyte nach `end/2` statt nach `(end+1)/2` und liest danach versetzt weiter (bis zur Ausnahme). Keine Probe hatte RLE4, in der Datenbank wäre so ein Bild aber unlesbar gewesen.

**Korrektur in `BmpSchreiber`:** jede Zeile endet mit `00 00`, danach folgt `00 01`; RLE4 schreibt absolute Läufe nur mit gerader Pixelzahl ab 4, Reste als kurze Läufe. Beides ist gültiges BMP und für jeden Leser gleich; die Pixel-Prüfsummen außerhalb ändern sich nicht (`media/bearbeitung.json` bleibt gleich, W11 auch). **Neue Prüfung in `WerkstattFaelle`:** Jedes BMP mit RLE wird zusätzlich mit einem Nachbau der Dekodierung von JDK 8 gelesen und Pixel für Pixel verglichen; dazu kommen 6 kleine Bilder mit ungerader Breite. Vor der Korrektur schlugen damit 5 von 5 RLE-Fällen fehl (oberste Zeile falsch bzw. Ausnahme bei RLE4), danach 11 von 11 gleich.

## Inventar der OJVM (vor dem Bau)

`@install/00_pruefung/42_inventar_stufe5.sql` als ORD_DEMO, Lauf 21.12.2026 06:38 ([stufe5a_inventar.txt](stufe5a_inventar.txt)): 26 Proben, 23 OK, 0 Fehler, 3 INFO, 75 s.

| Frage | Befund | Folge für 5a |
|---|---|---|
| Java, Speicher | 1.8.0_301 (JServer VM), 1 Prozessor, `MaxMemorySize` 2048 MB; Felder mit 64 Mio. Pixeln gehen, zwei zugleich auch | Grenze 40 Mio. Pixel je Bild (ORDX-0607) |
| JPEG schreiben | byteweise gleich mit Java 21 (19246/41016/90305/342881 Byte, gleiche Abweichungen) | JFIF-Sollwerte mit SHA-256 und Länge der Datei |
| PNG, Deflate | andere Bytes als Java 21, aber dieselben Pixel | verlustfreie Sollwerte als Pixel-Prüfsumme |
| Pixelschleifen | Prüfwerte gleich (29433/46433/29311/24211) | ganzzahliger Kern rechnet überall gleich |
| Schriften | keine („No fonts found“) | Wasserzeichen in 5b mit eingebauter Strichschrift |
| Laufzeit | die OJVM übersetzt erst nach einigen Durchläufen: Flächenmittel 5079/5205/5159 ms, Drehung 2930/2993/3157 ms, Fehlerdiffusion 25511/247/239 ms, Faltung 6164/5908/109 ms; Flächenmittel danach erneut 83/86/87 ms | der erste Selbsttest nach dem Einspielen dauert; Schleifen ohne Speicheranlage je Pixel |
| ImageIO-Schreiber | bmp, gif, jpeg, jpg, png, wbmp; PNG ohne Kompressionswahl; GIF aus RGB quantisiert ImageIO selbst; BMP kann kein ARGB | JPEG, PNG, GIF, WBMP über ImageIO (GIF mit eigener Palette), der Rest eigen |
| Archiv | `KA_BILD` 42 Bilder (+ 6 ohne Format), höchstens 1920×1080; `KA_VIDEO` 7 Standbilder (1 BMPF, 6 JFIF) | für 5c: Vorschaubilder und Ableitungen |

Im ersten Lauf (06:33) scheiterte beim Aufräumen `DROP JAVA SOURCE` mit ORA-29553 (die Klasse war in der Sitzung noch geladen); in einer neuen Sitzung ging es durch. Das Skript beendet seitdem vorher den Java-Zustand der Sitzung (`DBMS_JAVA.ENDSESSION_AND_RELATED_STATE`); im Lauf 06:38 blieben keine Reste.

## Was 5a liefert

**Engine** (Pakete `bearbeitung/` und `schreiber/`, Einzelheiten im [README der Engine](../../java/ORDX_Engine/README.md)):

- `Werkstatt.bearbeiten(quelle, name, befehl)` → Bytes des Ergebnisses und seine Analyse mit `befehl` (kanonisch), Hinweisen und `dauer_ms`; `Werkstatt.pruefen(befehl)` prüft nur den Befehl.
- Befehlssprache nach Oracle: Trenner Leerraum oder Komma, `=` mit oder ohne Leerraum, Werte in Anführungszeichen, Operatoren ohne Groß-/Kleinschreibung, Schalter `flip`, `mirror`, `nometadata`, `tiled`; Farbnamen; Qualitätsnamen `MAXCOMPRATIO`/`HIGHCOMP`/`MEDCOMP`/`LOWCOMP`/`MAXINTEGRITY` (10/30/50/75/95); Formatnamen wie `JPEG`, `PNG`, `TIF`. Jeder Operator höchstens einmal (0601), höchstens eine Skalierung (0604).
- Kanonische Form in fester Reihenfolge: `fileFormat page cut scale xScale yScale fixedScale maxScale rotate mirror flip gamma contrast sharpen transparencyFillColor contentFormat quantize compressionFormat compressionQuality tiled scanlineOrder nometadata`.
- Schreiber für alle 12 Bildformate, die ORDX liest; Kompressionen je Format in der [Kompatibilitätsmatrix](../KOMPATIBILITAET.md).
- TIFF-Dekoder mit Kacheln und CMYK; JPEG wird für die Werkstatt immer dekodiert.

**Datenbank:**

| Paket | neu |
|---|---|
| `ORDX_ENGINE` (intern) | `bearbeiten_blob`, `bearbeiten_bfile`, `befehl_pruefen` |
| `ORDX_FORMAT` | `bearbeiten(ORDSource | BLOB | BFILE, …, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2` – wirft nie, `p_ziel` ist bei FEHLER NULL; `befehl_pruefen(befehl)` |
| `ORDX_IMAGE` | `process(ORDImage, cmd)` (nur lokale Daten, sonst ORA-20707), `process_copy(ORDImage, cmd, dest ORDImage)` (LOCAL und FILE; dest NULL → neues lokales Bild), `befehl(cmd)`; statisch: `process(BLOB, cmd)`, `process(BLOB, cmd, width, height, fileFormat, contentFormat, compressionFormat)`, `process_copy(BLOB | BFILE, cmd, dest BLOB [, Angaben])`; `convert`, `crop`, `flip`, `grayscale`, `mirror`, `page`, `rotate`, `scale(w, h)`, `scale(f)` je an Ort und Stelle (BLOB), BFILE → BLOB und BLOB → BLOB |
| `ORDX_INFO` | 0.5.0, Stufe 5, Teilstufe 5a |

## Regeln der Werkstatt

- **Lesen:** erstes Einzelbild bzw. die Seite aus `page` (ab 0, nur TIFF) als ARGB. Animiertes GIF: das erste Bild (Hinweis 0613, wenn es mehrere gibt). CMYK nach Oracles Formel ohne Farbprofil. Metadaten gehen nicht mit (0611 nennt, welche die Quelle hatte; Stufe 7).
- **cut** muss ganz im Bild liegen (0603). **Skalieren:** `scale`, `xScale`/`yScale`, `fixedScale`, `maxScale` (Seitenverhältnis bleibt, eine Seite erreicht ihre Grenze – auch beim Vergrößern); Maße runden kaufmännisch, mindestens 1. Nach Oracles Regel wird abgetastet (nächster Pixel) bei `compressionQuality` MAXCOMPRATIO oder HIGHCOMP und beim Vergrößern in beiden Richtungen (bei `xScale`/`yScale` nur nach der Qualität), sonst über die überdeckte Fläche gemittelt (ganzzahlig, mit vormultiplizierter Deckkraft).
- **rotate:** 90/180/270 exakt; andere Winkel bilinear um die Mitte, die neue Fläche umschließt das gedrehte Bild, außen schwarz. Sinus und Kosinus aus `StrictMath`, gerechnet in 16.16-Festkomma.
- **gamma** über eine Tabelle (`StrictMath.pow`), **contrast** in Prozent oder als Grenzen, **sharpen** mit Kern 0/1/2 in Achtzehnteln, **transparencyFillColor** legt das Bild auf die Farbe. Ohne sie verwirft ein Ziel ohne Alphakanal die Transparenz, und eine Palette mit einer transparenten Farbe macht aus Teiltransparenz ganz oder gar nicht (beides Hinweis 0612).
- **Inhaltsformat:** Vorgabe ist das der Quelle, soweit das Ziel es kann; sonst der nächste Ersatz (Grau als 8-Bit-Graupalette bei GIF/BMP, als RGB bei PPM, Schwarzweiß bei WBMP/PBM; Hinweis 0614). Grau nach Rec. 601 ganzzahlig. Paletten: genau, wenn das Bild höchstens so viele Farben hat (Reihenfolge des ersten Auftretens), sonst Median Cut. Verteilen: Floyd-Steinberg (Vorgabe), `ORDEREDDITHER` (Bayer), `THRESHOLD n` nur für Schwarzweiß.
- **Kompression:** bleibt das Format, bleibt die Kompression der Quelle, wenn das Ziel sie schreiben kann; sonst die Vorgabe des Formats. `compressionQuality` nur bei JPEG, `tiled` nur bei TIFF, `scanlineOrder` nur bei BMP (0604).
- **Ergebnis** ist die Analyse der geschriebenen Datei – die Angaben stimmen also mit dem überein, was `setProperties` später liest.

## Sollwerte und Teil 98

Der **Probenlauf** (Run in NetBeans, nach dem Prüflauf) bearbeitet 46 Proben W01–W46 – alle 12 Zielformate, Kompressionen, Inhaltsformate und Operatoren, Quellen aus Archiv- und Prüfbildern – und schreibt `media/bearbeitung.json`: je Probe Befehl, kanonische Form, Format, Maße, Inhalts- und Kompressionsformat, Hinweise und – zurückgelesen mit `tiefe=voll` – die Pixel-Prüfsumme bzw. bei JPEG SHA-256 und Länge der Datei. Protokoll [stufe5_proben.txt](stufe5_proben.txt).

**Teil 98** (`install/90_pruefung/98_selbsttest_stufe5.sql`, nur lesend, nur temporäre LOBs):

| Bereich | Prüfung |
|---|---|
| ENGINE | Version 0.5.x, Teilstufe ab 5a, Java = PL/SQL |
| BEFEHL | 8 gültige Befehle mit ihrer kanonischen Form, 8 ungültige mit ihrem Code (0601–0605), `ordx_image.befehl` kanonisch und mit ORA-20707 |
| PROBE | alle Proben aus `media/bearbeitung.json` über `ordx_format.bearbeiten(BFILE …)` in der Datenbank, verglichen mit den Sollwerten von außerhalb; Dauer aller Proben als INFO |
| AUFRUF | `process_copy` Datei → neues Bild und → `init()` (EMPTY_BLOB wird ersetzt), `process` auf Datei (ORA-20707) und lokal, statisch an Ort und Stelle, mit passenden und falschen Angaben, aus BLOB und BFILE |
| ORD_IMAGE | die neun Prozeduren je in drei Formen (27 Fälle) |
| FEHLER | unbekannter Operator, PICT, RGBA in JPEG, `crop` mit 1.5, `convert` mit eingeschleustem Operator, `cut` außerhalb, `page` bei PNG, leerer BLOB (20701), fehlende Datei (20705), kein Bild (20703) |
| KATALOG | `SI_IMAGE_FORMAT_CONVERSIONS`: 240 Paare = 132 (ORDX) + 36 (Ziel CALS, PICT, RPIX) + 72 (Quelle, die ORDX nicht liest); kein Paar zwischen ORDX-Formaten fehlt bei Oracle |
| UMFANG | `process`, `processCopy` und die neun Prozeduren in `ORDX_IMAGE`; `applyWatermark` und `thumbnail` als INFO (5b) |

Teil 95 nimmt jetzt 0.4.x und 0.5.x an; seine UMFANG-Prüfung zählt `process` von selbst als vorhanden.

## Prüfung außerhalb der Datenbank

`WerkstattFaelle` (Run File, Protokoll [stufe5a_werkstattfaelle.txt](stufe5a_werkstattfaelle.txt)):

| Bereich | Fälle | Ergebnis |
|---|---|---|
| Befehlssprache: Zerlegen, kanonische Form, Fehlercodes | 29 | 29/29 |
| Rundlauf: jeder Schreiber mit jedem Inhalts- und Kompressionsformat, auch mit Rauschbildern, mit ORDX zurückgelesen, Pixel verglichen; BMP mit RLE zusätzlich wie JDK 8 gelesen | 119 | 119/119 |
| Operatoren: cut, Skalieren, rotate, mirror/flip, gamma, contrast, sharpen, Füllfarbe, page, Farbreduktion | 24 | 24/24 |
| Fehlerfälle: leer, abgeschnitten, zu groß, Seite fehlt, nicht unterstützt | 14 | 14/14 |

Laufzeiten außerhalb (Java 21), alle 42 Archivbilder je Befehl: Vorschau JFIF 1,1 s; GIF mit Floyd-Steinberg 9,6 s (höchstens 0,8 s je Bild); BMP RLE8 quantisiert 8,9 s; andere Befehle 0,7–2 s. B17 (1920×1080): PNG 145 ms, GIF Median Cut 400 ms, Floyd-Steinberg etwa 800 ms.

Bei der Entwicklung gefunden und behoben:

- **BMP mit RLE** für den Leser von Java 8 – siehe Befund W11 oben.
- **ImageIO-BMP mit RLE4** schreibt bei Archivbildern fehlerhafte Daten (58243 von 63133 Pixeln falsch, auch beim Zurücklesen mit ImageIO selbst; die kleine Probe des Inventars ging noch gut) → eigener `BmpSchreiber` für alle BMP-Varianten.
- **TIFF:** Kacheln und CMYK konnte der Dekoder bisher nur beschreiben; jetzt dekodiert er sie (Kacheln auch bei weniger als 8 Bit je Probe, Prädiktor je Kachelzeile). `BildFaelle` erwartet für das gekachelte TIFF jetzt OK.
- **WBMP** hat keine Signatur: das Ergebnis wird als `ergebnis.wbmp` analysiert.
- **Median Cut:** Zähler und Farbe im selben Schlüssel überlappten → Farbe als Schlüssel, Zähler getrennt.

## Einspielen und prüfen

1. NetBeans, `ORDX_Engine`: **Clean and Build**, dann **Run** (F6) – Prüflauf 134/134 und Probenlauf 46/46; schreibt `media/bearbeitung.json`. Optional **Run File** auf `test/…/WerkstattFaelle.java` (186/186).
2. Alle Verbindungen von ORD_DEMO trennen, als SYS: `@install/stufe5_aktualisieren.sql` – erwartet 90 Java-Quellen gültig, ORDX und ORD_DEMO ohne ungültige Objekte, „ORDX jetzt: 0.5.0 (Teilstufe 5a, Java 0.5.0)“, das Archiv unverändert.
3. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe5a_selbsttest.txt`) – Teil 98 ohne Fehler; Teile 91–97 wie bisher. Der erste Lauf nach dem Einspielen ist langsam, weil die OJVM den neuen Code erst interpretiert.

## Dateien

| Datei | Änderung |
|---|---|
| `java/ORDX_Engine/src/com/dan/ordx/bearbeitung/*` | neu: Werkstatt, Befehl, Rasterleser, RasterSenke, Rasterbild, Bildoperationen, Inhaltsziel, Farbreduktion, Werkstueck, Bearbeitungsfehler |
| `java/ORDX_Engine/src/com/dan/ordx/schreiber/*` | neu: BildSchreiber, Ausgabebild, Schreiboptionen, Ausgabepuffer, ImageIoSchreiber, BmpSchreiber, TiffSchreiber, NetpbmSchreiber, TgaSchreiber, RasSchreiber |
| `…/werkzeug/Probenlauf.java` | neu; `Prueflauf` ruft ihn nach dem Prüflauf |
| `…/bild/TiffDekoder.java`, `TiffLeser.java`, `TiffVerzeichnis.java`, `JpegLeser.java`, `Bildkontext.java`, `…/quelle/Senke.java` | Kacheln, CMYK, Pixel für die Werkstatt, gewählte Seite |
| `…/Meldung.java`, `Version.java`, `…/db/OrdxDb.java` | Codes 0601–0614, 0.5.0/5a, `bearbeitenBlob`, `bearbeitenBfile`, `befehlPruefen` |
| `java/ORDX_Engine/test/com/dan/ordx/WerkstattFaelle.java` | neu |
| `java/ORDX_Engine/test/com/dan/ordx/BildFaelle.java` | gekacheltes TIFF jetzt OK |
| `install/00_pruefung/42_inventar_stufe5.sql` | neu (Inventar, schon gelaufen) |
| `install/20_ordx/20_ordx_info.sql`, `21_ordx_java.sql` (erzeugt), `22_ordx_engine.sql`, `26_ordx_format.sql`, `28_ordx_image.sql` | 0.5.0/5a, Werkstatt |
| `install/90_pruefung/98_selbsttest_stufe5.sql` | neu |
| `install/90_pruefung/95_selbsttest_stufe4a.sql` | ENGINE: 0.4.x oder 0.5.x |
| `install/stufe5_aktualisieren.sql` | neu (SYS) |
| `install/selbsttest.sql`, `install.sql`, `ordx_aktualisieren.sql` | Teil 98, Protokollname, Hinweise |
| `README.md`, `doc/KONZEPT.md`, `doc/KOMPATIBILITAET.md`, `java/ORDX_Engine/README.md` | Stand 5a |

Tabellen und das geladene Archiv ändern sich in 5a nicht.
