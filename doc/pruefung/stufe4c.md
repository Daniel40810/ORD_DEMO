# Stufe 4c – Struktur-Beobachter (ORDX 0.4.1)

Stand 21.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 4c“. Anlass ist der Struktur-Inspektor von ORD_Studio (Studio-Stufe C3), der zeigt, wie die Engine eine Datei liest.

> **Gebaut und außerhalb der Datenbank geprüft:** ORDX 0.4.1 mit Beobachter, `StrukturFaelle` **14/14** ([stufe4c_strukturfaelle.txt](stufe4c_strukturfaelle.txt)), Prüflauf **134/134** ([stufe3_prueflauf.txt](stufe3_prueflauf.txt)), `ErkennungsFaelle` 43/43, `BildFaelle` 36/36, `MedienFaelle` 33/33. `21_ordx_java.sql` neu erzeugt (70 Quellen).
> **In der Datenbank: eingespielt (21.12.2026, 00:53).** `@install/ordx_aktualisieren.sql` als SYS: 70 Java-Quellen gültig, ORDX und ORD_DEMO ohne ungültige Objekte, „ORDX jetzt: 0.4.1 (Teilstufe 4c, Java 0.4.1)“, 92 Medien vorher und nachher ([stufe4c_aktualisieren.txt](stufe4c_aktualisieren.txt)). Danach ORD_Studio `C3Check` 15/0 als ORD_DEMO: alle 92 Medien – `ordx_format.analysieren` in der Datenbank liefert dasselbe JSON wie die Engine außerhalb.

**Erster Lauf von `ordx_aktualisieren.sql` (21.12.2026, 00:46):** Engine ersetzt – 70 Java-Quellen, alle Klassen gültig, ORDX und ORD_DEMO ohne ungültige Objekte, `ORDX_INFO` 0.4.1/4c, 92 Medien. Abgebrochen ist erst die Schlussprüfung mit ORA-20195 („Java -“): Der Schritt „Vorher“ hatte die alte Engine in derselben Sitzung aufgerufen; nach dem Austausch verwirft Oracle beim nächsten Java-Aufruf einmal den Java-Zustand der Sitzung (ORA-29549), und `ordx_info.engine_version` fängt das als NULL ab. Behoben: „Vorher“ liest nur die PL/SQL-Seite. Der **zweite Lauf** (00:50) ersetzte die Engine erneut fehlerfrei und scheiterte dann am direkten Aufruf von `ORDX_ENGINE` als SYS mit ORA-06598 (Aufruferrechte, kein INHERIT PRIVILEGES von SYS an ORDX). Jetzt fragt „Nachher“ die Java-Version über `ORDX_INFO` (Definer-Rechte) mit einem zweiten Versuch, und die Probe-Analyse entfällt aus dem SYS-Skript.

## Was 4c liefert

- **`com.dan.ordx.Beobachter`** – abstrakte Klasse mit `block(ebene, kennung, versatz, länge, kopf, text)` und `befund(befund, versatz)`. Neue Überladung `Ordx.analysieren(…, Beobachter)`; `Ergebnis.befundBei(versatz, …)` meldet einen Befund mit Stelle.
- **Blöcke je Format:**

| Format | Blöcke |
|---|---|
| JPEG | SOI, jedes Segment mit Text (Bildkopf, Huffman- und Quantisierungstabellen, Scan-Kopf, JFIF, EXIF, XMP, ICC, Adobe), Scan (Entropiedaten), EOI, Rest; EXIF mit TIFF-Kopf, IFD0/IFD1/Exif-/GPS-/Interop-IFD, jeder Eintrag mit Name und Wert, ausgelagerte Werte, Vorschaubild |
| PNG | Signatur, jeder Block mit Text, darunter das CRC-Feld („stimmt“ oder „gespeichert …, berechnet …“), eXIf wie EXIF |
| GIF | Kopf, Bildschirm, Farbtabelle, Erweiterungen, je Bild Beschreibung, Farbtabelle, LZW-Daten, Trailer |
| TIFF | Kopf, jedes Verzeichnis mit Einträgen, Werten und Verweis auf das nächste, Streifen und Kacheln |
| BMP, WBMP, Netpbm, TGA, Sun Raster | Kopf, Farbtabelle, Bilddaten, Fuß/Erweiterung (TGA) |
| WAV, AIFF/AIFC, AU | Container, jeder Block (fmt, data, COMM, SSND …), INFO-Felder mit Wert, Anmerkung (AU) |
| AVI | RIFF (auch AVIX), hdrl mit avih und Stromlisten, INFO, movi mit jedem Einzelbild und Tonblock, idx1 |
| QuickTime, MP4 | jedes Atom bis `stbl` (stsd mit Beschreibung, stts, stsc, stsz, stco/co64), udta/meta; in `mdat` jedes Bild und jeder Tonblock aus der Tabelle |
| PDF | Kopf, jedes Objekt mit Strom, Objekte in Objektströmen (Länge 0), ältere Fassungen ersetzter Objekte, Querverweise und Trailer je Fassung, startxref |
| Text, XML, CSV, RTF | BOM, Text mit Zeichensatz, Zeilenzahl und Zeilenende |

- **Befunde an ihrer Stelle** (Fehlerfälle):

| Fall | Code | Stelle |
|---|---|---|
| F02 abgeschnittenes JPEG | ORDX-0202 | Ende (29982), im Scan |
| F05 PNG, falsche Prüfsumme | ORDX-0203 | 34432 – CRC-Feld des ersten IDAT |
| F08 WAV, Tondaten zu kurz | ORDX-0302 | Ende (264864), im data-Block |
| F10 AVI ohne Index | ORDX-0402 | ohne Stelle (Datei) |
| F11 GIF nur Kopf | ORDX-0201 | Ende (13) |
| F12 BMP, Bilddaten zu kurz | ORDX-0204 | Ende (921654) |
| F15 PDF ohne Querverweise | ORDX-0506 | Ende (4597) |
| F16 MOV, Verweis hinter das Ende | ORDX-0404 | 1204 – Eintrag in `stco` |
| F18 AU, Datenversatz zu groß | ORDX-0304 | 4 – im Kopf |
| F19 XML nicht wohlgeformt | ORDX-0508 | 14911 – Zeile 352, Spalte 3 des Parsers |

- **PDF-Leser öffentlich:** `PdfDatei` und `PdfParser` mit den Ergänzungen, die ORD_Studio bisher in einer eigenen Kopie hatte; das Studio benutzt jetzt die Klassen der Engine.
- **Versionsregel:** die dritte Stelle ändert keine Ergebnisse. `ORDX_INFO`: Version 0.4.1, Teilstufe 4c.
- **`install/ordx_aktualisieren.sql`:** als SYS – prüft Benutzer und Container, nennt offene Sitzungen von ORD_DEMO, spielt `20_ordx_info.sql` und `21_ordx_java.sql` ein, löst ungültige Java-Klassen nach, übersetzt ORDX und ORD_DEMO neu (`DBMS_UTILITY.COMPILE_SCHEMA`), verlangt alle Objekte gültig, prüft 0.4.1/4c/Java = PL/SQL; `KA_MEDIUM` vorher und nachher gezählt. Eine Analyse als Probe läuft als ORD_DEMO (Selbsttest, ORD_Studio `C3Check`): `ORDX_FORMAT` und `ORDX_ENGINE` arbeiten mit den Rechten des Aufrufers, und SYS gibt ORDX kein INHERIT PRIVILEGES (ORA-06598) – das bleibt so.

## Prüfung

`StrukturFaelle` (Run File, Protokoll [stufe4c_strukturfaelle.txt](stufe4c_strukturfaelle.txt)):

| # | Prüfung | Ergebnis |
|---|---|---|
| 1 | alle 134 Medien mit und ohne Beobachter, STRUKTUR und VOLL: JSON und XML gleich | 134/134 |
| 2/3 | jeder Befund gemeldet, Stellen und Blöcke im Inhalt, Eltern nach der Regel | 3705 Blöcke, 23 Befunde, 13 mit Stelle |
| 4 | lückenlose Abdeckung bei Blockketten-Formaten | 110 Medien lückenlos; TIFF und PDF dürfen Lücken haben |
| 4 | Aufwand des Beobachters | höchstens das Doppelte (gemessen: ohne 1668 ms, mit 1268 ms für alle) |
| 5 | Befunde der Fehlerfälle an ihrer Stelle | 10/10 (Tabelle oben) |

Bei der Entwicklung gefunden und behoben: Netpbm-Bilddaten reichten ein Byte zu kurz (Leerraum nach den Textdaten), PDF mit zwei Fassungen (P38) hatte Lücken, bis ersetzte Objekte als „ältere Fassung“ gemeldet wurden.

## Dateien

| Datei | Änderung |
|---|---|
| `java/ORDX_Engine/src/com/dan/ordx/Beobachter.java` | neu |
| `…/bild/TiffBloecke.java`, `…/dokument/PdfStruktur.java` | neu |
| `…/Ergebnis.java`, `Ordx.java`, `Version.java` | Beobachter, `befundBei`, 0.4.1/4c |
| Leser in `bild/`, `ton/`, `film/`, `dokument/` | Blöcke melden, Stellen an die Befunde |
| `…/dokument/PdfDatei.java`, `PdfParser.java` | öffentlich, Ergänzungen aus ORD_Studio |
| `java/ORDX_Engine/test/com/dan/ordx/StrukturFaelle.java` | neu |
| `install/20_ordx/20_ordx_info.sql` | 0.4.1, Teilstufe 4c |
| `install/20_ordx/21_ordx_java.sql` | neu erzeugt |
| `install/ordx_aktualisieren.sql` | neu |
| `install/90_pruefung/95_selbsttest_stufe4a.sql` | ENGINE: Version 0.4.x, Teilstufe ab 4a |
| `install/install.sql` | Kopf: ORDX 0.4.1, Hinweis auf `ordx_aktualisieren.sql` |

Die Datenbank-API (Pakete 22–29), die Tabellen und das geladene Archiv ändern sich nicht.
