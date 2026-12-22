# ORDX_Engine

Java-Engine von ORDX, dem Ersatz für die Logik von Oracle Multimedia (ORDSYS) auf Oracle 21c. Sie erkennt Medien am Inhalt und liest ihre Eigenschaften – Bild, Ton, Film und Dokument – und bearbeitet Bilder nach Oracles Process-Sprache, mit Wasserzeichen und Thumbnails; ab 0.6.0 misst sie Farbe, Farbverteilung und Textur und vergleicht Bilder (SQL/MM Still Image), ab 0.7.0 liest und schreibt sie Metadaten, ab 0.7.1 zieht sie den Text aus Dokumenten. Engine 0.7.2, Teilstufe 8a (dieselben Ergebnisse wie 0.7.1; neu ist nur die Schnittstelle `ORDX_MODERN` in PL/SQL). In der Datenbank läuft sie in der OJVM (Schema ORDX). Außerhalb läuft sie als gewöhnliches JAR – so auch in ORD_Studio (`lib/ORDX_Engine.jar`), dessen Struktur-Inspektor sich über einen Beobachter zeigen lässt, wie die Engine eine Datei liest.

NetBeans-Projekt (Ant), Java-8-kompatibel (`--release 8`), ohne fremde Bibliotheken.

## Bedienen

| Aktion | NetBeans | Wirkung |
|---|---|---|
| Clean and Build | Umschalt+F11 | übersetzt die Engine und schreibt `install/20_ordx/21_ordx_java.sql` neu |
| Run | F6 | Prüflauf: alle Medien aus `media/manifest.json` gegen ORDX, Protokoll `doc/pruefung/stufe3_prueflauf.txt`; danach (ab 5a) der Probenlauf der Bildwerkstatt: schreibt die Sollwerte `media/bearbeitung.json` für Teil 98 des Selbsttests, Protokoll `doc/pruefung/stufe5_proben.txt`; danach (ab 5c) der Rezeptlauf: rechnet die Demo-Ableitungen aus `rezepte/demo_ableitungen.json` und alle Vorschaubilder und schreibt `media/ableitungen.json` für `KA_ABLEITEN` und Teil 99, Protokoll `doc/pruefung/stufe5_rezepte.txt`; danach (ab 6a) der Merkmallauf: misst alle lesbaren Bilder und Standbilder, vergleicht jedes mit jedem und schreibt `media/merkmale.json` für Teil 100, Protokoll `doc/pruefung/stufe6_merkmale.txt`; danach (ab 7a) der Metadatenlauf: liest die Metadaten aller Bilder des Manifests (Archiv, Fehlerfälle, Prüfbilder), vergleicht sie mit den Sollwerten des Generators (`metadaten` im Manifest, ab Nachtrag 7a) und schreibt `media/metadaten.json` für Teil 102, Protokoll `doc/pruefung/stufe7_metadaten.txt`; danach (ab 7c) der Textlauf: zieht den Text aus allen Dokumenten, vergleicht ihn mit den Sollwerten des Generators (`text` und `suchbegriffe` im Manifest, ab Nachtrag 7c) und schreibt `media/texte.json` für Teil 104, Protokoll `doc/pruefung/stufe7_texte.txt` |
| Run File auf `test/.../ErkennungsFaelle.java` | Umschalt+F6 | Grenzfälle der Erkennung, die das Archiv nicht abdeckt |
| Run File auf `test/.../BildFaelle.java` | Umschalt+F6 | Grenzfälle der Bildleser (ab 3b): Endmarken, Prüfsummen, abgeschnittene Daten, Hinweise |
| Run File auf `test/.../MedienFaelle.java` | Umschalt+F6 | Grenzfälle der Ton-, Film- und Dokumentleser (ab 3c): seltene Kodierungen, MP4 nur mit Ton, PDF-Sonderfälle, Sprachangaben |
| Run File auf `test/.../StrukturFaelle.java` | Umschalt+F6 | Beobachter (ab 4c): alle Medien mit und ohne Beobachter gleich, Baum, Lückenlosigkeit, Befunde der Fehlerfälle an ihrer Stelle; Protokoll `doc/pruefung/stufe4c_strukturfaelle.txt` |
| Run File auf `test/.../WerkstattFaelle.java` | Umschalt+F6 | Bildwerkstatt (ab 5a): Befehlssprache, jeder Schreiber mit jedem Inhalts- und Kompressionsformat hin und zurück (BMP mit RLE auch wie JDK 8 gelesen), Operatoren, Fehlerfälle; ab 5b Wasserzeichen und Thumbnails; Protokoll `doc/pruefung/stufe5_werkstattfaelle.txt` |
| Run File auf `test/.../MerkmalFaelle.java` | Umschalt+F6 | Merkmale und Scores (ab 6a): nachgerechnete Testbilder, Textform, Farbtransport, Fassungen desselben Bildes; Protokoll `doc/pruefung/stufe6_merkmalfaelle.txt` |
| Run File auf `test/.../MetadatenFaelle.java` | Umschalt+F6 | Metadaten (ab 7a): jedes Bild gegen die Sollwerte des Generators, jedes Dokument gegen Oracles Schemata (wenn `doc/pruefung/lokal/stufe7_ord*.xsd` da sind), die Typen von getMetadata, XMP schreiben in jedes Format mit Kodierungen, Grenze und Fehlern, process mit und ohne Metadaten; Protokoll `doc/pruefung/stufe7a_metadatenfaelle.txt` |
| Run File auf `test/.../TextFaelle.java` | Umschalt+F6 | Textauszug (ab 7c): Zeichensätze, Entitäten, HTML-Regeln, XML und GPX, RTF mit Codepages und Unicode, PDF mit Kodierungen, Schriften ohne `/ToUnicode`, Wortlücken, Trennung, Fehlerfälle; Protokoll `doc/pruefung/stufe7c_textfaelle.txt` |

Vor dem ersten Build zeigt der Editor im Paket `com.dan.ordx.db` rote Marken. Die verschwinden nach Clean and Build, denn erst dann gibt es `build/stub-classes` (siehe unten).

## Aufbau

```
src/com/dan/ordx/
  Ordx, Ergebnis, Format, Art, Stufe, Meldung, Befund, Optionen, Version
  Beobachter (ab 4c: Bloecke und Befunde an ihrer Stelle)
  Metadatum, Runden (Bruch, kaufmaennisch)
  quelle/     Quelle (abstrakt), ByteQuelle, DateiQuelle, PufferQuelle, Leser, Pruefsumme,
              QuellenStrom (InputStream), Senke + DigestSenke (Pixel- und Ton-Pruefsumme)
  erkennung/  Erkennung (Signaturen, Endungsregel), TextAnalyse (Zeichensatz, BOM, Zeilenende)
  bild/       BildLeser (Einstieg, ab 3b), je Format ein Leser: JpegLeser, PngLeser, GifLeser,
              BmpLeser, WbmpLeser, TiffLeser + TiffVerzeichnis + TiffDekoder (ab 5a auch Kacheln
              und CMYK), NetpbmLeser,
              TiffBloecke (Aufbau von TIFF und EXIF fuer den Beobachter),
              TgaLeser, SunLeser; Bildkontext, Inhalt (Kennungen), Metadaten (EXIF/XMP/GPS),
              ImageIoDekoder, Pixelwandler
  ton/        TonLeser (Einstieg, ab 3c), WavLeser + WaveFormat + RiffInfo, AuLeser, AiffLeser
              (AIFF und AIFC); Tonkontext, Abtastwerte (Dekoder PCM, Gleitkomma, G.711), Feldtext
  film/       FilmLeser (Einstieg, Einzelbild), AviLeser (auch OpenDML), AtomLeser (QuickTime, MP4);
              Filmkontext, Filmbild (JPEG ueber ImageIO, DIB, raw, BMP fuer Einzelbilder)
  dokument/   DokumentLeser (Einstieg), PdfDatei + PdfParser (oeffentlich, auch fuer ORD_Studio)
              + PdfLeser + PdfStruktur (Aufbau fuer den Beobachter), Sprache, XmlPruefung;
              ab 7c PdfText + PdfTextschrift + Schriftkodierung + Glyphnamen (Text der Seiten)
  text/       Textauszug (Einstieg, ab 7c), Markuptext (HTML, XML, GPX), Rtftext, Textfluss
              (Leerraum), Textkodierung, Entitaeten
  bearbeitung/ Bildwerkstatt (ab 5a): Werkstatt (Einstieg), Befehl (Process-Sprache: Zerlegen,
              Pruefen, kanonische Form), Rasterleser + RasterSenke + Rasterbild (erste Seite bzw.
              page als ARGB, hoechstens 40 Mio. Pixel), Bildoperationen (cut, Skalieren, rotate,
              mirror/flip, gamma, contrast, sharpen, Fuellfarbe), Inhaltsziel (contentFormat),
              Farbreduktion (Grau, Schwellwert, Bayer, Floyd-Steinberg, Median Cut), Werkstueck,
              Bearbeitungsfehler; ab 5b Wasserzeichen (Eigenschaften, Rahmen, Rasterer, Mischen),
              Strichschrift + HersheyDaten (Hershey Roman Simplex und Complex)
  schreiber/  BildSchreiber (Verteiler, Kompressionen je Format), Ausgabebild, Schreiboptionen,
              Ausgabepuffer, ImageIoSchreiber (JPEG, PNG, GIF, WBMP), BmpSchreiber, TiffSchreiber,
              NetpbmSchreiber, TgaSchreiber, RasSchreiber
  merkmal/    SQL/MM Still Image (ab 6a): Stichprobe (hoechstens 100 Pixel Kante), Merkmalsrechner
              (Einstieg), Merkmale (Daten und Textform), Aehnlichkeit (Scores), Farbtransport
  metadaten/  Metadaten (ab 7a): Metadatenwerkstatt (Einstieg Lesen und XMP schreiben), Fundstellen
              (Bloecke je Format), TiffStruktur (EXIF-Verzeichnisse), ExifDokument, Iptc, Xmp (Kodierung,
              Ausschnitt, Paket), Xmltext, Mitnahme (process), IfdSchreiber, Einbetten, Metadatenfehler
  xml/        MediumXml (comments als XML, Namensraum urn:ordx:medium:1)
  json/       JsonSchreiber (reines ASCII)
  db/         OrdxDb, LobQuelle, BlobSenke - nur in der OJVM, einzige Klassen mit oracle.sql
  werkzeug/   Prueflauf, Probenlauf (ab 5a), Rezeptlauf (ab 5c), Merkmallauf (ab 6a),
              Metadatenlauf (ab 7a), Textlauf (ab 7c), SqlExport,
              JsonLeser - nicht in der Datenbank
rezepte/          demo_ableitungen.json (ab 5c): Rezepte der Demo-Ableitungen des Archivs
stub/oracle/sql/  BLOB, BFILE, CLOB: Kompilier-Platzhalter, nicht im JAR, nicht in der DB
test/             ErkennungsFaelle, BildFaelle, MedienFaelle, StrukturFaelle, WerkstattFaelle,
                  MerkmalFaelle, MetadatenFaelle, TextFaelle (ohne JUnit)
```

- **Einstieg** ist `Ordx.analysieren(quelle, dateiname, optionen)`. Die Methode wirft nie, jedes Problem wird zum Befund.
- **Ergebnis** als JSON mit denselben Schlüsseln wie `soll` im Manifest (`format`, `mime`, `bytes`, `zeichensatz` …), dazu `status`, `befunde`, `fehlernummer`.
- **Befund-Codes** `ORDX-nnnn` stehen in `Meldung`: 01xx Erkennung, 02xx Bild, 03xx Ton, 04xx Film, 05xx Dokument, 06xx Bildwerkstatt (ab 5a), 07xx Merkmale (ab 6a), 08xx Metadaten (ab 7a), 09xx Quelle/Engine. Die Gruppe ergibt die Oracle-Fehlernummer ORA-20701 … 20709.
- **Lesen:** Leser springen über `Quelle` beliebig im Inhalt. In der Datenbank steht eine `PufferQuelle` mit 64-KB-Blöcken vor dem LOB.
- **Bilder (ab 3b):** `tiefe=struktur` liest Kopf, Blockfolge, Prüfsummen und Endmarken; `tiefe=voll` dekodiert zusätzlich und liefert bei verlustfreien Formaten `pixel_sha256` (erstes Einzelbild als RGBA, Regeln in `doc/pruefung/stufe3b.md`). Die Pixel gehen an eine `Senke`: außerhalb der DB rechnet `DigestSenke` die SHA-256, in der DB schreibt `BlobSenke` in einen BLOB und `DBMS_CRYPTO` rechnet.
- **Ton und Film (ab 3c):** `tiefe=struktur` liest Kopf, Blöcke bzw. Atome, Index und Verweise; `tiefe=voll` dekodiert alle Abtastwerte (`ton_sha256` über die Werte als 16 Bit) und alle Einzelbilder (`pixel_sha256` des ersten bei verlustfreien Filmen). Regeln in `doc/pruefung/stufe3c.md`. `FilmLeser.einzelbild` entnimmt ein Einzelbild (JPEG unverändert, sonst BMP).
- **Dokumente (ab 3c):** PDF mit eigenem Parser (Querverweise, Objektströme, Wiederherstellung), Sprache nur aus Angaben im Dokument, XML/GPX auf Wohlgeformtheit (SAX ohne externe Entitäten).
- **Beobachter (ab 4c):** `Ordx.analysieren(quelle, name, optionen, pixel, ton, beobachter)` meldet jeden Block (`ebene`, `kennung`, `versatz`, `länge`, `kopf` = Byte des Kopfes, `text`) und jeden Befund mit seiner Stelle (−1 = ohne Stelle). Ein Block der Ebene n gehört zum letzten gemeldeten Block der Ebene n−1, der ihn enthält. Das Ergebnis ist mit und ohne Beobachter dasselbe; in der Datenbank gibt es keinen. Leser melden Befunde mit `Ergebnis.befundBei(versatz, …)` bzw. `Bildfehler`/`Tonfehler`/`Filmfehler.bei(stelle)`.
- **Bildwerkstatt (ab 5a):** `Werkstatt.bearbeiten(quelle, name, befehl)` liefert ein `Werkstueck` mit den Bytes des Ergebnisses und seiner Analyse (dazu `befehl` in kanonischer Form, Hinweise 061x, `dauer_ms`); `Werkstatt.pruefen(befehl)` prüft nur den Befehl. Gerechnet wird ganzzahlig und ohne `Graphics2D`, damit die OJVM dieselben Pixel liefert wie jede andere JVM; feste Reihenfolge page → cut → Skalieren → rotate → mirror → flip → gamma → contrast → sharpen → Füllfarbe → Inhaltsformat → Schreiben. Geschrieben werden alle 12 Bildformate, die ORDX liest. Regeln und Sollwerte in `doc/pruefung/stufe5a.md`.
- **Wasserzeichen (ab 5b):** `Werkstatt.wasserzeichenText(quelle, name, text, eigenschaften)` und `wasserzeichenBild(quelle, name, bild, bildName, eigenschaften)` – Eigenschaften wie Oracles `ORD_STR_LIST`, je Eintrag eine Zeile; Ergebnis mit `wasserzeichen` (wirksame Eigenschaften), `schrift` und `logging`. Text zeichnet ein eigener Rasterer aus den Strichen der Hershey-Schriften (die OJVM hat keine Schriften), ganzzahlig mit 4 × 4 Proben je Pixel. Thumbnails sind Befehle (`maxScale=80 80`, `fixedScale=w h`). Regeln in `doc/pruefung/stufe5b.md`.
- **Merkmale (ab 6a):** `Merkmalsrechner.ergebnis(quelle, name)` liefert `farbe`, `histogramm`, `positionen` und `textur` in der Textform von `Merkmale`; `Aehnlichkeit.alle(gesucht, bild)` vergleicht zwei davon (0 bis 1000000 = 100, −1 = nicht vergleichbar), `zusammen(scores, gewichte)` bildet das gewogene Mittel. Gerechnet wird in Zehntausendsteln, damit jede JVM auf dieselben Werte kommt. Regeln in `doc/pruefung/stufe6a.md`.
- **Metadaten (ab 7a):** `Metadatenwerkstatt.lesen(quelle, name, typ)` liefert die Dokumente nach Oracles Schemata `xmp`, `exif` und `iptc` (in dieser Folge, `ordImageAttributes` baut PL/SQL) und Hinweise 0810 für Werte, die das Schema nicht zulässt; `xmpSchreiben(quelle, name, xmpDokument, kodierung)` ersetzt das XMP in JPEG, TIFF, PNG oder GIF und lässt alles andere Byte für Byte. `Mitnahme` trägt EXIF, IPTC und XMP durch `process` (EXIF neu geschrieben mit den neuen Maßen), `nometadata` lässt sie weg. Regeln in `doc/pruefung/stufe7a.md`.
- **Textauszug (ab 7c):** `Textauszug.lesen(quelle, name)` liefert den sichtbaren Text eines Dokuments und dazu die Analyse mit `text_zeichen` und `text_woerter`; wirft nie, bei `FEHLER` ist der Text `null` (Befunde 0520 bis 0523). HTML und XML liest ein eigener, nachsichtiger Leser, damit auch nicht wohlgeformte Dokumente Text geben und jede JVM denselben. Regeln in `doc/pruefung/stufe7c.md`.
- **Versionen:** die dritte Stelle ändert keine bisherigen Ergebnisse (0.4.0 → 0.4.1 nur der Beobachter, 0.7.0 → 0.7.1 nur der Textauszug, 0.7.1 → 0.7.2 nur die Nummer; neu ist dort `ORDX_MODERN` in PL/SQL). In der Datenbank erneuert `install/ordx_aktualisieren.sql` die Engine ohne Neuinstallation; eine neue erste oder zweite Stelle bringt neue Pakete mit und kommt mit dem Nachtrag der Stufe (0.6.0: `install/stufe6_aktualisieren.sql`, 0.7.0: `install/stufe7a_aktualisieren.sql`). 0.7.1 bringt neue Aufrufe in `ORDX_ENGINE` und `ORDX_FORMAT` mit; 0.7.2 bringt `ORDX_MODERN` mit. Beide kommen mit `install/stufe8a_aktualisieren.sql`.
- **comments:** `MediumXml.schreiben(ergebnis)` liefert das Ergebnis als XML mit den Metadaten der Datei im Wortlaut; `OrdxDb` schreibt es in einen CLOB.

## Regeln für den Quelltext

Der Export prüft die ersten sechs Regeln und bricht mit `Datei:Zeile` bzw. dem Zyklus ab. Die Gründe stehen in `doc/pruefung/stufe3a.md`.

1. **Reines ASCII.** Texte ohne Umlaute (ae/oe/ue) oder mit `\u00fc`.
2. **Keine Zeile, die mit `@` oder `#` beginnt, und keine Zeile nur mit `/` oder `.`.** SQL*Plus liest `@…` als Skriptaufruf, auch mitten in einem Block. Reine Annotationszeilen wie `@Override` lässt der Export in der Datenbankfassung weg.
3. **Keine Default-Methoden in Interfaces.** Der Quellparser der OJVM lehnt sie ab (ORA-29536). Stattdessen gibt es abstrakte Klassen.
4. **Kein `switch` über Enums.** Die versteckte Hilfsklasse (`Name$1`) legt der Compiler der OJVM nicht ab. Stattdessen `if`; `switch` über String, char und Zahlen ist erlaubt. Der Export erkennt einen Enum-`switch` am `case NAME:`; auch Konstanten wie `case EXIF:` gelten deshalb als verboten (dann `if`, siehe `ExifDokument.wert`).
5. **Kein `valueOf` auf Enums.** Es sucht per Reflexion und scheitert in der OJVM mit den Rechten des Aufrufers. Stattdessen eine Schleife über `values()` (siehe `Art.aus`).
6. **Eindeutige Klassennamen** im ganzen Projekt, **keine Zyklen** zwischen Quellen. Der Export erkennt Abhängigkeiten am einfachen Namen und ordnet die Quellen danach; brauchen zwei Klassen dasselbe, gehört es in eine dritte (siehe `TiffVerzeichnis`).
   Außerdem prüft der Export, dass die Zeichenfolge `~'` nicht vorkommt: Sie beendet im SQL-Skript ein Quelltextstück.
7. **Nur `OrdxDb` wird von außen aufgerufen.** Nur diese Klasse hat in der Datenbank ein öffentliches Synonym (Aufruferrechte, ORA-29540).
8. **Keine `private` verschachtelten Klassen und keine anonymen Klassen** (Ausnahme: die bekannte in `PufferQuelle`). Beide erzeugen versteckte Hilfsklassen `Name$1`; an einer solchen scheiterte die OJVM in 3a. Verschachtelte Klassen sind paket-sichtbar und benannt (siehe `XmlPruefung.KeinLaden`).

## Hershey-Schriften

`bearbeitung/HersheyDaten.java` enthält die Glyphen von Hershey Roman Simplex und Roman Complex aus der Sammlung hershey-fonts (Kamal Mostafa, Dateien `futural.jhf` und `timesr.jhf`), umgesetzt in Java-Zeichenketten. Die Lizenz der Schriftdaten verlangt diese Danksagung:

- The Hershey Fonts were originally created by Dr. A. V. Hershey while working at the U. S. National Bureau of Standards.
- The format of the Font data in this distribution was originally created by James Hurt, Cognition, Inc., 900 Technology Park Drive, Billerica, MA 01821 (mit-eddie!ci-dandelion!hurt).

Die Daten stehen nicht im Format des U.S. NTIS (zweite Bedingung der Lizenz).

## Platzhalter für oracle.sql

`com.dan.ordx.db` braucht `oracle.sql.BLOB`, `oracle.sql.BFILE` und (ab 3c) `oracle.sql.CLOB`. Damit das Repo keine `ojdbc`-JAR mitschleppen muss, übersetzt `build.xml` vor dem Build kleine Platzhalter aus `stub/` nach `build/stub-classes`. Sie stehen nur auf dem Klassenpfad. In der Datenbank gelten die echten Klassen der OJVM.
