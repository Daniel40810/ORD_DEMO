# Stufe 8a – das Archiv ohne Oracle Multimedia

Stand 22.12.2026: **abgeschlossen** – eingespielt, Archiv überführt, Teil 105 im dritten Lauf ohne Fehler. Weiter mit [stufe8b.md](stufe8b.md). Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 8a“. Grundlage: Inventar in [stufe8.md](stufe8.md).

## Was neu ist

| Teil | Inhalt |
|---|---|
| `ORDX_MODERN` (ORDX 0.7.2) | BLOB hinein, Typ `JSON` heraus: `analysieren`, `metadaten`, `merkmale`, `aehnlichkeit`, `textauszug`, `bearbeiten`, `pruefsumme`; dazu `exif_json`, `iptc_json`, `xmp_json`, `medium_json` für schon gelesene Dokumente. Wirft nicht. Benutzt nur `ORDX_ENGINE`, `ORDX_INTERN`, `ORDX_FEHLER` |
| `ORDX_INFO` | nennt ORDSYS nur noch in dynamischem SQL und bleibt ohne ORDIM gültig |
| Java-Engine | nur die neue Nummer 0.7.2 |
| `KA_MODERN`, `KA_MODERN_BILD` | Inhalt als SecureFile-BLOB, alles übrige als ein Dokument `JSON` |
| `KA_MIGRATION` | `ueberfuehren`, `nachholen`, `aktuell`; Sichten `KA_MODERNQUELLE` und `KA_MODERNSTAND` |
| `KA_LADEN` 8a | Schritt `MODERN` am Ende eines Laufs, bei `hinzufuegen` gleich nach dem Medium |

## So läuft es

1. NetBeans, Projekt `ORDX_Engine`: **Clean and Build**. `21_ordx_java.sql` ist schon neu erzeugt; der Build schreibt dieselbe Datei und bringt das JAR auf 0.7.2. Ein Run ist nicht nötig, die Ergebnisse der Engine ändern sich nicht.
2. ORD_Studio trennen, SQL Developer abmelden. Dann als SYS:

```
sqlplus sys@pdborcl as sysdba
@install/stufe8a_aktualisieren.sql
```

3. Als ORD_DEMO:

```
sqlplus ord_demo@pdborcl
@install/migration.sql
@install/selbsttest.sql
```

Protokolle: `stufe8a_aktualisieren.txt`, `stufe8a_migration.txt`, `stufe8a_selbsttest.txt`.

**Woran es zu erkennen ist:** Schritt 2 zeigt „kein Weg zu Oracle Multimedia“ für vier Objekte und „ORDX jetzt: 0.7.2 (Teilstufe 8a, Java 0.7.2)“. `migration.sql` meldet „Ueberfuehrt: 92 (davon mit Warnung 0)   FEHLER: 0“ (im zweiten Lauf mit dem Grund „Form“); die Abfrage „Nicht aktuell oder mit Hinweis“ bleibt leer, bei den Prüfsummen stehen 92 und 71 als gleich. Ein weiterer Lauf überführt nichts. Der Selbsttest endet in jedem Teil ohne Fehler, neu ist Teil 105.

ORD_Studio meldet danach „erwartet 0.7.1“, bis der Nachtrag 0.16.1 kommt; es läuft weiter.

## Das Dokument

| Abschnitt | Inhalt |
|---|---|
| Kopf | `kennung`, `art`, `titel`, `beschreibung`, `sammlung` {`kuerzel`, `name`}, `ort` {`kuerzel`, `name`, `gemeinde`, `region`}, `aufgenommen_am`, `schlagworte` [ ], `herkunft`, `status`, `meldung`, `dublette_von` |
| `datei` | `name`, `mime`, `format`, `bytes`, `sha256` |
| `technik` | die Eigenschaften der Engine mit ihren Typen: `breite`, `hoehe`, `inhaltsformat`, `kompression`, `dauer_s`, `bildrate`, `abtastrate`, `seiten` … |
| `metadaten` | Bilder: `exif`, `iptc`, `xmp`, `xmp_bearbeitet`; sonst je Quelle in der Datei ein Objekt (`QT-UDTA`, `RIFF-INFO`, `PDF-INFO` …), das XMP eines PDF ebenfalls unter `xmp` |
| `position` | `breite`, `laenge`, `hoehe`, `quelle` |
| `merkmale` | `farbe`, `histogramm`, `positionen`, `textur` in der Textform von ORDX |
| `text` | `sprache`, `quelle`, `zeichen`, `woerter`; der Text selbst bleibt in `KA_TEXT` |
| `befunde` | [ {`code`, `stufe`, `text`} ] |

Was fehlt, steht nicht im Dokument (kein `null`). Ansehen: `SELECT JSON_SERIALIZE(dok PRETTY ORDERED) FROM ka_modern WHERE kennung = 'B01'`.

**Typen in EXIF** nach einer festen Liste aus Oracles Schema `ord/meta/exif`: 33 Felder mit `xsd:float`, 21 ganzzahlige, `DateTime…` als `timestamp`, `GPSDateStamp` als `date`. `ExifVersion` „0232“ bleibt Text, ebenso `GPSTimeStamp`. Lässt sich ein Wert nicht wandeln, bleibt er Text.

**XMP:** `rdf:Bag` und `rdf:Seq` als Liste, `rdf:Alt` als einfacher Wert (`dc:title`), andere Sprachen unter `dc:title@en-US`, Felder einer Struktur unter `name/feld`, Strukturen in einer Liste als Text `feld=wert; feld=wert`.

**`xmp_bearbeitet`:** `fassung`, `von`, `am`, `felder` und `wortlaut` (das ganze XML). Das XMP aus der Datei steht daneben unter `xmp`.

**`KA_MODERN_BILD.DOK`:** `art`, `bezeichnung`, `herkunft`, `rezept`, `befehl`, `wasserzeichen` {`text` oder `medium`, `eigenschaften` [ ]}, `xmp_fassung`, `datei`, `technik`, `hinweise` [ ], `gerechnet_am`.

## Außerhalb der Datenbank geprüft

- Die sechs XQuery-Ausdrücke aus `26a_ordx_modern.sql` liefen mit Saxon über die Metadaten von 18 Medien, die die Engine aus den echten Dateien gelesen hat (JPEG, TIFF, PNG, WAV, AIFF, AU, AVI, MOV, PDF, HTML, RTF, GPX, Fehlerfälle), dazu zwei von Hand gebaute Dokumente mit Sprachfassungen, Strukturen, Kurzform, Streifen, Blitz und einem Verzeichnis im Verzeichnis. Dabei fiel auf: Das XMP-Paket von D10 (PDF) kam nur als roher Text – es wird jetzt wie bei Bildern zerlegt.
- `SqlExport` schreibt aus den geänderten Quellen genau die eingecheckte `21_ordx_java.sql`; gegenüber 0.7.1 ändern sich nur die Zeilen aus `Version.java` und der Kopf.
- Alle neuen und geänderten Skripte: Klammern, Blöcke, Anführungszeichen, ASCII; alle Aufrufe `@install/…` zeigen auf vorhandene Dateien.

Ob Oracle die Pakete übersetzt und die XQuery-Ausdrücke genauso auswertet, zeigte erst der Lauf: beides ja.

## Ergebnis

### Erster Lauf (22.12.2026, 17:07 bis 17:12)

- **Einspielen** ohne Fehler, alle Objekte gültig, die vier geprüften Objekte ohne Weg zu Oracle Multimedia ([Protokoll](stufe8a_aktualisieren.txt)).
- **Überführen:** 92 von 92 Medien in 1,8 s, keine Warnung; 92 Inhalte (44 665 047 Byte) und 71 Bilder (873 995 Byte) mit gleicher SHA-256 ([Protokoll](stufe8a_migration.txt)).
- **Selbsttest:** 1206 Tests, Teile 91 bis 104 ohne Fehler, **Teil 105 mit 8 Fehlern** (24 OK, 1 INFO; [Protokoll](stufe8a_selbsttest.txt)).

| Fehler in Teil 105 | Ursache | Berichtigt |
|---|---|---|
| bearbeitetes XMP (JZN-00091) und fünf Folgefehler an derselben Kopie | `KA_MIGRATION`: im `SELECT JSON_OBJECT(…)` stand dieselbe Variable vom Typ `JSON` als Wert und hinter `INTO`. Ein Medium mit bearbeitetem XMP ließ sich so nicht überführen; im Archiv gab es beim Lauf keines | getrennte Variablen |
| Metadaten frisch aus dem BLOB: 51 von 88 gleich | `ORDX_MODERN.metadaten` lieferte für alle 37 Töne, Filme und Dokumente `NULL`: dasselbe Muster bei `JSON_MERGEPATCH`, das Fehler von sich aus verschweigt (`NULL ON ERROR`). Die Dokumente in `KA_MODERN` betraf das nicht, sie kommen über `medium_json` | ohne `JSON_MERGEPATCH` zusammengesetzt |
| B01: Aufnahme ohne Uhrzeit | zuerst dem JSON-Typ `date` zugeschrieben – das war falsch, siehe zweiter Lauf | Zeitpunkte in EXIF als `timestamp`, wie `aufgenommen_am` |

Dass die doppelt benutzte Variable die Ursache ist, folgt aus dem Bild: Es sind genau die beiden Stellen im Code mit diesem Muster, und genau sie scheiterten. Der zweite Lauf bestätigt es: Beide sind weg.

**Neu: `KA_MODERN.FORM`.** Die Berichtigung ändert den Aufbau der Dokumente, ohne dass sich eines der fünf Merkmale aus dem Bauplan ändert. `KA_MODERNQUELLE` zählt deshalb den Aufbau (jetzt 2); ältere Zeilen gelten mit dem Grund „Form“ als veraltet, und `migration.sql` zieht sie nach.

### Zweiter Lauf (22.12.2026, 17:29 bis 17:37)

- **Überführen:** 92 von 92 Medien mit dem Grund „Form“ in 2,1 s, keine Warnung, 92 Inhalte und 71 Bilder mit gleicher SHA-256.
- **Selbsttest:** 1207 Tests, Teile 91 bis 104 ohne Fehler, Teil 105 mit 32 OK, 1 INFO und **1 Fehler**. Bearbeitetes XMP, neue Ableitung, andere Version, andere Form und anderer Inhalt werden erkannt und überführt; 88 von 88 Metadaten sind frisch gelesen dieselben.

**Der verbliebene Fehler** ist wieder „B01: Aufnahme mit Uhrzeit“, obwohl `DateTimeOriginal` jetzt ein `timestamp` ist und im Dokument „2026-09-12T07:13:00“ steht. Die Ursache ist also nicht der Typ, sondern die Abfrage im Selbsttest: `JSON_VALUE … RETURNING DATE` lässt die Uhrzeit laut SQL Reference von sich aus weg, sie bleibt nur mit `RETURNING DATE PRESERVE TIME` oder `RETURNING TIMESTAMP`. Die Daten waren in beiden Läufen richtig. Teil 105 liest jetzt mit `TIMESTAMP` und zeigt `PRESERVE TIME` daneben. Dass eine Probe im Inventar (B2) die Uhrzeit auch ohne Zusatz bekam, dort aus einer PL/SQL-Variablen statt aus der Tabelle, bleibt ungeklärt; darauf ist kein Verlass.

Zeitpunkte bleiben `timestamp`: derselbe Typ wie `aufgenommen_am`.

### Dritter Lauf, nur Teil 105 (22.12.2026)

34 Tests, 33 OK, 1 INFO, 0 Fehler ([Protokoll](stufe8a_teil105.txt)). Damit ist 8a abgeschlossen.
