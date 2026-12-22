# Stufe 7b – Metadaten im Archiv: KA_METADATEN, Positionen, Spuren, Suche

Stand 22.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 7“ und „Stufe 7b – Bauplan“ (Entscheidungen 1–7, alle A); Inventar und Nachläufe: [stufe7.md](stufe7.md), Lesen und Schreiben der Metadaten: [stufe7a.md](stufe7a.md).

ORDX bleibt 0.7.0 – 7b baut nur auf der Datenbankseite (ORD_DEMO) und im Medien-Generator.

> **Außerhalb der Datenbank geprüft:** Der Medien-Generator 7b ändert nur D08 (9145 → 9028 Byte; alle 143 anderen Dateien gleich). Die 79 Zeitstempel der Spur sind jetzt gültiges `xsd:dateTime` in UTC (`2026-06-25T05:28:00Z` … `06:07:00Z`, alle 30 s); die Datei bleibt wohlgeformt. Die Sollwerte im Manifest (`spur`: Name, 79 Punkte, 2 Wegpunkte, 3261,9 m, Beginn, Ende) rechnet der Generator selbst (Vincenty auf WGS 84 über die geschriebenen Koordinaten); GeographicLib kommt auf 3261,94 m.
> **In der Datenbank (22.12.2026, erster Lauf):** `stufe7b_aktualisieren.sql` ohne Fehler, 92 Medien unverändert. `metadaten.sql`: D08 neu geladen, 92 Medien gelesen in 3,2 s, 139 Dokumente (alle gültig), 37 Positionen (0 m vom Fundort), 1 Spur (3261,9 m). Selbsttest 1113 Tests, **4 Fehler** ([stufe7b_selbsttest.txt](stufe7b_selbsttest.txt)): Teile 92–102 bestanden, Teil 103 50 von 54, 3 Fehler, 1 INFO; Teil 91 23 von 24.
>
> 1. **`naechste` ging gar nicht** (zwei Tests und die Übersicht in `metadaten.sql`): `SDO_NN` weist `'sdo_batch_size=10 unit=M'` mit ORA-13207 (INVALID UNITS) ab. Das Inventar hatte nur `'sdo_num_res=4 unit=KM'` erprobt. Behoben: Der Operator bekommt keine Einheit mehr, den Abstand rechnet `SDO_GEOM.SDO_DISTANCE` in Metern wie bei `umkreis` und `entlang`.
> 2. **Sollwerte (SOLL)** brachen mit ORA-19112 ab – ein Fehler des Tests, nicht der Ablage: Der Vergleich stand in XQuery und wandelte offenbar auch Zeiten in Zahlen (XQuery darf beide Seiten eines `and` auswerten, `castable` davor schützt nicht). Behoben: XQuery holt nur den Text, verglichen wird in PL/SQL (`gleicher_wert`). Ob die Sollwerte stimmen, zeigt erst der zweite Lauf.
> 3. **SRID-Prüfung in Teil 91:** Eine Geometrie mit SRID 4326 wird weiter abgewiesen, aber jetzt vom Spatial-Index auf `KA_ORT` (ORA-29875 mit ORA-13365), bevor `KA_ORT_SRID_CK` an der Reihe ist. Der Test lässt beides gelten und prüft, dass die Bedingung noch aktiv ist.
>
> Die beiden Meldungen in 103 zeigen jetzt alle Zeilen eines Fehlers. Das Protokoll des Selbsttests heißt ab 7b `stufe7b_selbsttest.txt`; der erste Lauf hatte das von 7a überschrieben (wiederhergestellt, 1059 Tests, 0 Fehler).
> **Zweiter Lauf (22.12.2026): bestanden.** `stufe7b_aktualisieren.sql` ohne Fehler, 4 von 4 Spatial-Indizes, 92 Medien unverändert. Selbsttest 1113 Tests, 1105 OK, **0 Fehler**, 8 INFO; Teil 91 24/24, Teil 103 53 OK und 1 INFO. Die Sollwerte des Generators stimmen: 428 von 428 Feldern an 42 Bildern. `naechste` liefert für B01 und V03 dieselben Medien wie `SDO_DISTANCE` über alle Positionen. **7b ist fertig.**

## Was abgelegt wird

| Tabelle | Inhalt |
|---|---|
| `KA_METADATEN` | eine Zeile je Medium mit Inhalt, wie Oracles Beispieltabelle `photos`: `ORDIMAGE`, `EXIF`, `IPTC`, `XMP` objektrelational an Oracles Schemata, je `CHECK (… IS NULL OR XMLIsValid(…) = 1)`; `MEDIUM` (das `comments`-XML von Ton, Film, Dokument) binär an `urn:ordx:medium:1`; dazu `ARTEN` (Blöcke der Datei), `DOKUMENTE`, `BEFUNDE`, `PRUEFSUMME` des Originals, `ORDX_VERSION`, `GELESEN_AM`; die bearbeitete Fassung `XMP_BEARBEITET` mit `XMP_FASSUNG`, `BEARBEITET_VON`, `BEARBEITET_AM` |
| `KA_POSITION` | eine Zeile je Medium mit Position in der Datei: Punkt (SRID 8307), Quelle, Breite, Länge, Höhe, Abstand EXIF–XMP, Hinweis |
| `KA_SPUR` | je Spur eines GPX-Dokuments die Linie (2002, 8307) mit Name, Typ, Punkten, Länge in Metern, Beginn, Ende, Hinweis |
| `KA_SPURPUNKT` | Spurpunkte (Art `SPUR`, mit Metern ab Start) und Wegpunkte (Art `WEGPUNKT`, mit Namen), je mit Höhe und Zeit |
| Sicht `KA_METADATENSTAND` | je Medium: welche Dokumente (J/N), Fassung, Position, Spuren, `AKTUELL` |
| Sicht `KA_POSITIONEN` | Punkte und Linien mit Fundort laut Manifest und Abstand zu ihm in Metern |

- **Bilder:** EXIF, IPTC und XMP aus der Datei über `ORDX_FORMAT.metadaten` (wirft nicht) – auch bei Fehlerfällen, deren Inhalt geladen ist (F02, F03, F05, F13, F14 haben so ihre Position). `ordImageAttributes` nur bei analysierten Bildern (`ORDX_IMAGE.get_metadata(…, 'ORDIMAGE')` aus den Attributen).
- **Ton, Film, Dokument:** das `comments`-XML, das `set_properties` geschrieben hat.
- **Prüfen vor dem Ablegen:** jedes Dokument wird neu geparst und gegen sein Schema geprüft (`isSchemaValid`). Ein ungültiges bleibt draußen, steht in `BEFUNDE`, und der Schritt `METADATEN` des Laders bekommt eine Warnung. Die Spalten prüfen noch einmal: objektrelational nur die Struktur, deshalb das `CHECK`; binär voll.
- **Aktuell** ist eine Zeile, solange die Prüfsumme des Originals und die ersten beiden Stellen der ORDX-Version gleich sind (`ka_meta.aktuell`, `KA_METADATENSTAND`); `ka_meta.nachholen` liest die anderen.

## Positionen (Entscheidung 4)

| Quelle | woher | Vorrang |
|---|---|:---:|
| `EXIF` | GPS-Verzeichnis: `GPSLatitude`/`GPSLongitude` (Grad), `…Ref` Nord/Süd bzw. Ost/West, `GPSAltitude` | 1 |
| `XMP` | `exif:GPSLatitude`/`exif:GPSLongitude` als Element oder Attribut, `54,22.380000N` oder `54,22,22.8N` | 2 |
| `QUICKTIME` | `comments`-XML, Block `QT-…` oder `MP4-…`, Felder `breite`/`laenge` (Atom ©xyz) | 3 |
| `AU` | `comments`-XML, Block `AU-…`, Felder `breite`/`laenge` | 3 |

- Haben EXIF und XMP beide eine Position, steht ihr Abstand in `ABWEICHUNG_M`; ab 10 m kommt ein Hinweis (EXIF gilt).
- Zahlen aus Text gehen ohne NLS durch (nur Ziffern an `TO_NUMBER`), EXIF-Werte kommen typisiert aus der Spalte.
- Ein GPX-Dokument bekommt keinen Punkt, sondern seine Linie; `KA_POSITIONEN` zeigt beides.
- **Im Archiv erwartet** (Manifest, ohne Fehlerfälle): 32 Positionen – 20 EXIF, 6 XMP (PNG), 2 QUICKTIME (V03, V04), 4 AU (A04, A07, A12, A15). Jede liegt unter 1 m vom Fundort (die Orte haben 3 Nachkommastellen, die Dateien dieselben Werte).

## Spur (Entscheidung 5)

`KA_RAUM.spur_lesen` liest jedes GPX-Dokument (Format `GPX`, MIME `application/gpx+xml` oder Endung `.gpx`) mit `XMLTABLE` – Namen ohne Namensraum, also GPX 1.0 und 1.1. Je `trk` eine Zeile in `KA_SPUR` (alle Segmente zusammen), die Punkte in `KA_SPURPUNKT`; ungültige Koordinaten fallen weg, ungültige Zeiten werden `NULL` (beides als Hinweis). Länge mit `SDO_GEOM.SDO_LENGTH` (geodätisch), Meter ab Start als Summe der `SDO_DISTANCE` zwischen den Punkten. Zwei gleiche Punkte hintereinander gehen nur einmal in die Linie.

## Suche (Entscheidung 6)

Spatial-Metadaten mit Toleranz 0,05 m und Indizes `SPATIAL_INDEX_V2` auf `KA_ORT`, `KA_POSITION`, `KA_SPUR`, `KA_SPURPUNKT` legt `ka_raum.einrichten` an (wiederholbar; ruft 33c, `laden.sql` und `metadaten.sql` auf – das Paket hat die Rechte von ORD_DEMO).

| Funktion | Ergebnis |
|---|---|
| `umkreis(breite, laenge, meter)` | Medien mit Position im Umkreis eines Punkts (`SDO_WITHIN_DISTANCE`) |
| `umkreis_ort(kuerzel, meter)` | … um einen Fundort |
| `umkreis_medium(kennung, meter)` | … um die Position eines Mediums, ohne es selbst |
| `naechste(kennung, anzahl)` | die nächsten (`SDO_NN` mit `sdo_batch_size`, ohne das Medium selbst; Abstand mit `SDO_DISTANCE`, gleicher Abstand nach Kennung) |
| `entlang(kennung, meter)` | Medien bis `meter` neben der Spur eines GPX-Dokuments, mit den Metern ab Start bis zum nächsten Spurpunkt |

Alle liefern Kennung, Art, Titel, Ort, Quelle, Breite, Länge, Abstand in Metern (und bei `entlang` die Strecke). Erwartet im Archiv: 30 km um Büsum finden Büsum und Friedrichskoog (Westerhever liegt 30,85 km weit), entlang D08 finden sich die Medien am Leuchtturm Westerheversand am Ende der Spur.

## Bearbeitetes XMP (Entscheidung 3)

`ka_meta.xmp_setzen(kennung, xmp)` legt eine eigene Fassung in `XMP_BEARBEITET` ab (gültig nach Oracles Schema, nur analysierte JPEG, TIFF, PNG und GIF) und zählt `XMP_FASSUNG` hoch; das XMP aus der Datei bleibt. `ka_meta.in_datei` (= `ka_ableiten.metadaten`) schreibt die Fassung mit `ORDX_FORMAT.xmp_schreiben` in eine Kopie des Originals: Ableitung der neuen Art `METADATEN` (Herkunft `EIGEN`, Spalte `FASSUNG`, je Medium höchstens eine). `KA_ABLEITUNGSBAUM` nennt sie aktuell, solange Original und Fassung gleich bleiben; der Rechenweg heißt `XMP-Fassung n`. Eine neue Fassung macht sie veraltet, `ka_ableiten.erneuern` rechnet neu. `ka_meta.xmp_verwerfen` nimmt Fassung und Ableitung weg (die Nummer zählt weiter). Beim Neuladen eines Mediums bleibt die Fassung stehen.

## Laden (Entscheidung 7)

`KA_LADEN` 7b hat den Schritt `METADATEN` nach `MERKMALE`, bei jedem Medium mit Inhalt (auch Fehlerfällen): `ka_meta.anlegen` legt ab, `KA_RAUM` rechnet Position und Spur. Befunde dazu stehen im Protokoll und in `KA_METADATEN`, nicht in der Meldung des Mediums – Status und Warnungen der Medien bleiben wie in 7a. Beim Neuladen nimmt `ka_meta.leeren` Position, Spur und gelesene Metadaten weg, eine bearbeitete Fassung bleibt.

Für ein vorher geladenes Archiv: `@install/metadaten.sql` (als ORD_DEMO) – Spatial-Indizes, Medien mit geänderter Datei neu laden (bei 7b: D08), dann `ka_meta.nachholen`, dazu eine Übersicht mit Suchen.

**Ältere Selbsttest-Teile:** 96 lässt `METADATEN` im Protokoll zu, 97 und 99 erwarten den Schritt in ihren Läufen, 97/99/101 und `90_install_pruefen` erwarten `KA_LADEN` 7b, 99 `KA_ABLEITEN` 7b; `90_install_pruefen` zählt 16 Tabellen und fünf Pakete.

## Fehlernummern

| Paket | Nummer | Bedeutung |
|---|---|---|
| KA_META | ORA-20830 | Medium gibt es nicht |
| | ORA-20831 | Medium ohne Inhalt |
| | ORA-20832 | XMP ungültig (keine `xmpMetadata`, nicht gültig nach Oracles Schema) |
| | ORA-20833 | Medium kann kein XMP tragen (kein Bild, nicht analysiert, kein JPEG/TIFF/PNG/GIF) |
| | ORA-20834 | keine bearbeitete Fassung |
| KA_RAUM | ORA-20840 | Medium gibt es nicht |
| | ORA-20841 | Medium ohne Position |
| | ORA-20842 | Ort gibt es nicht oder ohne Geometrie |
| | ORA-20843 | keine Spur |
| | ORA-20844 | Angabe ungültig (Meter, Anzahl, Breite, Länge) |
| | ORA-20845 | Spatial-Metadaten nicht bei ORD_DEMO eingetragen |
| KA_ABLEITEN | ORA-20813 | ab 7b auch: keine bearbeitete Fassung des XMP |

## Selbsttest Teil 103

| Bereich | Prüfung |
|---|---|
| SCHEMA | Tabellen, Sichten, Sequenz, Pakete gültig, Stand 7b; Speicherung der sechs XMLType-Spalten (`USER_XML_TAB_COLS`), fünf `CHECK XMLIsValid`; Spatial-Metadaten (8307, 0,05 m) und vier Indizes |
| ABLAGE | jedes Medium mit Inhalt hat eine aktuelle Zeile; jedes Dokument gültig, keines ausgelassen; Bilder mit denselben Blöcken wie der Metadatenlauf der Engine (`media/metadaten.json`); `ordImageAttributes` = Attribute; Ton/Film/Dokument mit `MEDIUM`; `ka_meta.lesen('D08')` |
| SOLL | jedes Feld der Sollwerte des Generators (`metadaten.felder`) in den gespeicherten Spalten – Werte typisiert verglichen, denn objektrelational kommt eine Zeit als `…T07:13:00.000000` zurück |
| POSITION | Quelle je Medium wie erwartet, Fehlerfälle als INFO; jede Position unter 1 m vom Fundort; EXIF und XMP unter 1 m auseinander, kein Hinweis; D08 ohne Punkt, mit Linie bis zum Fundort |
| SPUR | D08 gegen `spur`: eine Spur, Name, 79 Punkte, Länge auf 0,5 %, Beginn und Ende, jede Zeit gültig, Zeit und Strecke steigen, 2 Wegpunkte, Linie gültig; letzter Lauf mit Schritt `METADATEN` |
| SUCHE | `umkreis_ort`, `umkreis`, `umkreis_medium` gegen die Positionen je Ort, `naechste` gegen `SDO_DISTANCE` über alle Positionen, `entlang` D08; ORA-20840 … 20844 |
| FASSUNG | an einer Kopie von B01 (`hinzufuegen`): Schritt `METADATEN`, Position EXIF; Fassung 1, `in_datei` (neues XMP in der Datei, EXIF Byte für Byte gleich, 1280×720), Fassung 2 macht die Ableitung veraltet, `erneuern`, `in_datei` noch einmal in derselben Zeile, `xmp_verwerfen`; ORA-20832, 20833, 20834, 20813 |
| REGELN | EXIF mit Breite 95 (ORA-02290), `MEDIUM` ohne Pflichtattribute (binär, voll), Ableitung `METADATEN` ohne Fassung (ORA-02290) |
| AUFRÄUMEN | Kopie entfernt mit allen Zeilen (ON DELETE CASCADE); Medien, Läufe und Protokoll wie vorher |

## Reihenfolge zum Einspielen

1. NetBeans **MedienGenerator**: Run (Manifest 7b; nur D08 ändert sich).
2. NetBeans **ORDX_Engine**: Clean and Build, dann Run (Prüflauf; die Engine selbst ist unverändert).
3. Als SYS in der PDB: `@install/stufe7b_aktualisieren.sql`.
4. Als ORD_DEMO: `@install/metadaten.sql`.
5. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe7b_selbsttest.txt`).

**Nach dem ersten Lauf** (Korrektur vom 22.12.2026) genügten Schritt 3 und 5: `KA_RAUM` ist geändert, das Archiv und seine Metadaten bleiben. Das Einspiel-Skript läuft auch mit ORDX 0.7.1.
