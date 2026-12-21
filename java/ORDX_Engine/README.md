# ORDX_Engine

Java-Engine von ORDX, dem Ersatz für die Logik von Oracle Multimedia (ORDSYS) auf Oracle 21c. Sie erkennt Medien am Inhalt und liest ihre Eigenschaften – Bild, Ton, Film und Dokument (Engine 0.4.1, Teilstufe 4c). In der Datenbank läuft sie in der OJVM (Schema ORDX). Außerhalb läuft sie als gewöhnliches JAR – so auch in ORD_Studio (`lib/ORDX_Engine.jar`), dessen Struktur-Inspektor sich über einen Beobachter zeigen lässt, wie die Engine eine Datei liest.

NetBeans-Projekt (Ant), Java-8-kompatibel (`--release 8`), ohne fremde Bibliotheken.

## Bedienen

| Aktion | NetBeans | Wirkung |
|---|---|---|
| Clean and Build | Umschalt+F11 | übersetzt die Engine und schreibt `install/20_ordx/21_ordx_java.sql` neu |
| Run | F6 | Prüflauf: alle Medien aus `media/manifest.json` gegen ORDX, Protokoll `doc/pruefung/stufe3_prueflauf.txt` |
| Run File auf `test/.../ErkennungsFaelle.java` | Umschalt+F6 | Grenzfälle der Erkennung, die das Archiv nicht abdeckt |
| Run File auf `test/.../BildFaelle.java` | Umschalt+F6 | Grenzfälle der Bildleser (ab 3b): Endmarken, Prüfsummen, abgeschnittene Daten, Hinweise |
| Run File auf `test/.../MedienFaelle.java` | Umschalt+F6 | Grenzfälle der Ton-, Film- und Dokumentleser (ab 3c): seltene Kodierungen, MP4 nur mit Ton, PDF-Sonderfälle, Sprachangaben |
| Run File auf `test/.../StrukturFaelle.java` | Umschalt+F6 | Beobachter (ab 4c): alle Medien mit und ohne Beobachter gleich, Baum, Lückenlosigkeit, Befunde der Fehlerfälle an ihrer Stelle; Protokoll `doc/pruefung/stufe4c_strukturfaelle.txt` |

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
              BmpLeser, WbmpLeser, TiffLeser + TiffVerzeichnis + TiffDekoder, NetpbmLeser,
              TiffBloecke (Aufbau von TIFF und EXIF fuer den Beobachter),
              TgaLeser, SunLeser; Bildkontext, Inhalt (Kennungen), Metadaten (EXIF/XMP/GPS),
              ImageIoDekoder, Pixelwandler
  ton/        TonLeser (Einstieg, ab 3c), WavLeser + WaveFormat + RiffInfo, AuLeser, AiffLeser
              (AIFF und AIFC); Tonkontext, Abtastwerte (Dekoder PCM, Gleitkomma, G.711), Feldtext
  film/       FilmLeser (Einstieg, Einzelbild), AviLeser (auch OpenDML), AtomLeser (QuickTime, MP4);
              Filmkontext, Filmbild (JPEG ueber ImageIO, DIB, raw, BMP fuer Einzelbilder)
  dokument/   DokumentLeser (Einstieg), PdfDatei + PdfParser (oeffentlich, auch fuer ORD_Studio)
              + PdfLeser + PdfStruktur (Aufbau fuer den Beobachter), Sprache, XmlPruefung
  xml/        MediumXml (comments als XML, Namensraum urn:ordx:medium:1)
  json/       JsonSchreiber (reines ASCII)
  db/         OrdxDb, LobQuelle, BlobSenke - nur in der OJVM, einzige Klassen mit oracle.sql
  werkzeug/   Prueflauf, SqlExport, JsonLeser - nicht in der Datenbank
stub/oracle/sql/  BLOB, BFILE, CLOB: Kompilier-Platzhalter, nicht im JAR, nicht in der DB
test/             ErkennungsFaelle, BildFaelle, MedienFaelle, StrukturFaelle (ohne JUnit)
```

- **Einstieg** ist `Ordx.analysieren(quelle, dateiname, optionen)`. Die Methode wirft nie, jedes Problem wird zum Befund.
- **Ergebnis** als JSON mit denselben Schlüsseln wie `soll` im Manifest (`format`, `mime`, `bytes`, `zeichensatz` …), dazu `status`, `befunde`, `fehlernummer`.
- **Befund-Codes** `ORDX-nnnn` stehen in `Meldung`: 01xx Erkennung, 02xx Bild, 03xx Ton, 04xx Film, 05xx Dokument, 09xx Quelle/Engine. Die Gruppe ergibt die Oracle-Fehlernummer ORA-20701 … 20709.
- **Lesen:** Leser springen über `Quelle` beliebig im Inhalt. In der Datenbank steht eine `PufferQuelle` mit 64-KB-Blöcken vor dem LOB.
- **Bilder (ab 3b):** `tiefe=struktur` liest Kopf, Blockfolge, Prüfsummen und Endmarken; `tiefe=voll` dekodiert zusätzlich und liefert bei verlustfreien Formaten `pixel_sha256` (erstes Einzelbild als RGBA, Regeln in `doc/pruefung/stufe3b.md`). Die Pixel gehen an eine `Senke`: außerhalb der DB rechnet `DigestSenke` die SHA-256, in der DB schreibt `BlobSenke` in einen BLOB und `DBMS_CRYPTO` rechnet.
- **Ton und Film (ab 3c):** `tiefe=struktur` liest Kopf, Blöcke bzw. Atome, Index und Verweise; `tiefe=voll` dekodiert alle Abtastwerte (`ton_sha256` über die Werte als 16 Bit) und alle Einzelbilder (`pixel_sha256` des ersten bei verlustfreien Filmen). Regeln in `doc/pruefung/stufe3c.md`. `FilmLeser.einzelbild` entnimmt ein Einzelbild (JPEG unverändert, sonst BMP).
- **Dokumente (ab 3c):** PDF mit eigenem Parser (Querverweise, Objektströme, Wiederherstellung), Sprache nur aus Angaben im Dokument, XML/GPX auf Wohlgeformtheit (SAX ohne externe Entitäten).
- **Beobachter (ab 4c):** `Ordx.analysieren(quelle, name, optionen, pixel, ton, beobachter)` meldet jeden Block (`ebene`, `kennung`, `versatz`, `länge`, `kopf` = Byte des Kopfes, `text`) und jeden Befund mit seiner Stelle (−1 = ohne Stelle). Ein Block der Ebene n gehört zum letzten gemeldeten Block der Ebene n−1, der ihn enthält. Das Ergebnis ist mit und ohne Beobachter dasselbe; in der Datenbank gibt es keinen. Leser melden Befunde mit `Ergebnis.befundBei(versatz, …)` bzw. `Bildfehler`/`Tonfehler`/`Filmfehler.bei(stelle)`.
- **Versionen:** die dritte Stelle ändert keine Ergebnisse (0.4.0 → 0.4.1 nur der Beobachter). In der Datenbank erneuert `install/ordx_aktualisieren.sql` die Engine ohne Neuinstallation.
- **comments:** `MediumXml.schreiben(ergebnis)` liefert das Ergebnis als XML mit den Metadaten der Datei im Wortlaut; `OrdxDb` schreibt es in einen CLOB.

## Regeln für den Quelltext

Der Export prüft die ersten sechs Regeln und bricht mit `Datei:Zeile` bzw. dem Zyklus ab. Die Gründe stehen in `doc/pruefung/stufe3a.md`.

1. **Reines ASCII.** Texte ohne Umlaute (ae/oe/ue) oder mit `\u00fc`.
2. **Keine Zeile, die mit `@` oder `#` beginnt, und keine Zeile nur mit `/` oder `.`.** SQL*Plus liest `@…` als Skriptaufruf, auch mitten in einem Block. Reine Annotationszeilen wie `@Override` lässt der Export in der Datenbankfassung weg.
3. **Keine Default-Methoden in Interfaces.** Der Quellparser der OJVM lehnt sie ab (ORA-29536). Stattdessen gibt es abstrakte Klassen.
4. **Kein `switch` über Enums.** Die versteckte Hilfsklasse (`Name$1`) legt der Compiler der OJVM nicht ab. Stattdessen `if`; `switch` über String, char und Zahlen ist erlaubt.
5. **Kein `valueOf` auf Enums.** Es sucht per Reflexion und scheitert in der OJVM mit den Rechten des Aufrufers. Stattdessen eine Schleife über `values()` (siehe `Art.aus`).
6. **Eindeutige Klassennamen** im ganzen Projekt, **keine Zyklen** zwischen Quellen. Der Export erkennt Abhängigkeiten am einfachen Namen und ordnet die Quellen danach; brauchen zwei Klassen dasselbe, gehört es in eine dritte (siehe `TiffVerzeichnis`).
   Außerdem prüft der Export, dass die Zeichenfolge `~'` nicht vorkommt: Sie beendet im SQL-Skript ein Quelltextstück.
7. **Nur `OrdxDb` wird von außen aufgerufen.** Nur diese Klasse hat in der Datenbank ein öffentliches Synonym (Aufruferrechte, ORA-29540).
8. **Keine `private` verschachtelten Klassen und keine anonymen Klassen** (Ausnahme: die bekannte in `PufferQuelle`). Beide erzeugen versteckte Hilfsklassen `Name$1`; an einer solchen scheiterte die OJVM in 3a. Verschachtelte Klassen sind paket-sichtbar und benannt (siehe `XmlPruefung.KeinLaden`).

## Platzhalter für oracle.sql

`com.dan.ordx.db` braucht `oracle.sql.BLOB`, `oracle.sql.BFILE` und (ab 3c) `oracle.sql.CLOB`. Damit das Repo keine `ojdbc`-JAR mitschleppen muss, übersetzt `build.xml` vor dem Build kleine Platzhalter aus `stub/` nach `build/stub-classes`. Sie stehen nur auf dem Klassenpfad. In der Datenbank gelten die echten Klassen der OJVM.
