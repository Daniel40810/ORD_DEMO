# ORDX_Engine

Java-Engine von ORDX, dem Ersatz für die Logik von Oracle Multimedia (ORDSYS) auf Oracle 21c. Sie erkennt Medien am Inhalt und liest ihre Eigenschaften. In der Datenbank läuft sie in der OJVM (Schema ORDX). Außerhalb läuft sie als gewöhnliches JAR, später auch in ORD_Studio.

NetBeans-Projekt (Ant), Java-8-kompatibel (`--release 8`), ohne fremde Bibliotheken.

## Bedienen

| Aktion | NetBeans | Wirkung |
|---|---|---|
| Clean and Build | Umschalt+F11 | übersetzt die Engine und schreibt `install/20_ordx/21_ordx_java.sql` neu |
| Run | F6 | Prüflauf: alle Medien aus `media/manifest.json` gegen ORDX, Protokoll `doc/pruefung/stufe3_prueflauf.txt` |
| Run File auf `test/.../ErkennungsFaelle.java` | Umschalt+F6 | Grenzfälle der Erkennung, die das Archiv nicht abdeckt |

Vor dem ersten Build zeigt der Editor im Paket `com.dan.ordx.db` rote Marken. Die verschwinden nach Clean and Build, denn erst dann gibt es `build/stub-classes` (siehe unten).

## Aufbau

```
src/com/dan/ordx/
  Ordx, Ergebnis, Format, Art, Stufe, Meldung, Befund, Optionen, Version
  quelle/     Quelle (abstrakt), ByteQuelle, DateiQuelle, PufferQuelle, Leser, Pruefsumme
  erkennung/  Erkennung (Signaturen, Endungsregel), TextAnalyse (Zeichensatz, BOM, Zeilenende)
  json/       JsonSchreiber (reines ASCII)
  db/         OrdxDb, LobQuelle - nur in der OJVM, einzige Klasse mit oracle.sql
  werkzeug/   Prueflauf, SqlExport, JsonLeser - nicht in der Datenbank
stub/oracle/sql/  BLOB, BFILE: Kompilier-Platzhalter, nicht im JAR, nicht in der DB
test/             ErkennungsFaelle (ohne JUnit)
```

- **Einstieg** ist `Ordx.analysieren(quelle, dateiname, optionen)`. Die Methode wirft nie, jedes Problem wird zum Befund.
- **Ergebnis** als JSON mit denselben Schlüsseln wie `soll` im Manifest (`format`, `mime`, `bytes`, `zeichensatz` …), dazu `status`, `befunde`, `fehlernummer`.
- **Befund-Codes** `ORDX-nnnn` stehen in `Meldung`: 01xx Erkennung, 02xx Bild, 03xx Ton, 04xx Film, 05xx Dokument, 09xx Quelle/Engine. Die Gruppe ergibt die Oracle-Fehlernummer ORA-20701 … 20709.
- **Lesen:** Leser springen über `Quelle` beliebig im Inhalt. In der Datenbank steht eine `PufferQuelle` mit 64-KB-Blöcken vor dem LOB.

## Regeln für den Quelltext

Der Export prüft die ersten fünf Regeln und bricht mit `Datei:Zeile` ab. Die Gründe stehen in `doc/pruefung/stufe3a.md`.

1. **Reines ASCII.** Texte ohne Umlaute (ae/oe/ue) oder mit `\u00fc`.
2. **Keine Zeile, die mit `@` oder `#` beginnt, und keine Zeile nur mit `/` oder `.`.** SQL*Plus liest `@…` als Skriptaufruf, auch mitten in einem Block. Reine Annotationszeilen wie `@Override` lässt der Export in der Datenbankfassung weg.
3. **Keine Default-Methoden in Interfaces.** Der Quellparser der OJVM lehnt sie ab (ORA-29536). Stattdessen gibt es abstrakte Klassen.
4. **Kein `switch` über Enums.** Die versteckte Hilfsklasse (`Name$1`) legt der Compiler der OJVM nicht ab. Stattdessen `if`; `switch` über String, char und Zahlen ist erlaubt.
5. **Kein `valueOf` auf Enums.** Es sucht per Reflexion und scheitert in der OJVM mit den Rechten des Aufrufers. Stattdessen eine Schleife über `values()` (siehe `Art.aus`).
6. **Eindeutige Klassennamen** im ganzen Projekt. Der Export erkennt Abhängigkeiten am einfachen Namen und ordnet die Quellen danach.
7. **Nur `OrdxDb` wird von außen aufgerufen.** Nur diese Klasse hat in der Datenbank ein öffentliches Synonym (Aufruferrechte, ORA-29540).

## Platzhalter für oracle.sql

`com.dan.ordx.db` braucht `oracle.sql.BLOB` und `oracle.sql.BFILE`. Damit das Repo keine `ojdbc`-JAR mitschleppen muss, übersetzt `build.xml` vor dem Build kleine Platzhalter aus `stub/` nach `build/stub-classes`. Sie stehen nur auf dem Klassenpfad. In der Datenbank gelten die echten Klassen der OJVM.
