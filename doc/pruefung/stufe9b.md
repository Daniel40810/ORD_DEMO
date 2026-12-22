# Stufe 9b – Version 1.0

Stand 22.12.2026: **abgeschlossen** – Abnahme im ersten Lauf bestanden, Selbsttest 1314 Tests, 0 Fehler. Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 9“ (8 bis 11).

## Was sich ändert

| Teil | Inhalt |
|---|---|
| ORDX **1.0.0** | `ORDX_INFO` und die Java-Engine nennen 1.0.0, Teilstufe 9b. Gerechnet wird wie in 0.7.2: Der Export der Java-Quellen unterscheidet sich nur in der Klasse `Version`. |
| ORD_DEMO **1.0.0** | neues Paket `KA_INFO`: `version`, `stufe`, `teilstufe` und `pakete` (jedes Paket mit seinem Stand) |
| Selbsttest | die Teile 95, 98, 100, 102, 104 und 105 prüften die Version mit einem Muster für 0.x und lassen jetzt alles ab ihrer Version zu; Teil 91 prüft `KA_INFO` (ein Test mehr) |
| Installation | `install.sql` legt `KA_INFO` an, übersetzt am Ende neu, was ungültig ist, und prüft 18 Testprozeduren und die beiden Versionen |
| `ordx_aktualisieren.sql` | erwartete am Ende noch 0.4.1 und wäre gescheitert. Es erneuert jetzt jede Engine, deren Version sich nur in der dritten Stelle ändert, und bricht sonst ab, bevor es die Java-Quellen anfasst |
| Aufgeräumt | zwölf Skripte gelöscht, siehe unten |
| Protokolle | heißen wie das Skript oder der Lauf, der sie schreibt: `install.txt`, `laden.txt`, `selbsttest.txt`, `matrix.txt`, `prueflauf.txt` … |

Die Stände der Pakete bleiben, wie sie sind (`KA_LADEN` 9a, `KA_ABLEITEN` 7b …): Sie nennen die Teilstufe der letzten Änderung, und 9b ändert keines davon.

## Warum eine neue Installation

Ableitungen, Merkmale, Metadaten, Text und `KA_MODERN` merken sich die Version von ORDX, mit der sie gerechnet wurden. Eine andere erste oder zweite Stelle heißt „veraltet“. Von 0.7.2 nach 1.0.0 gälte also das ganze Archiv als veraltet, obwohl jedes Ergebnis dasselbe ist. Deshalb führt kein Nachtrag auf 1.0.0, sondern nur `install.sql` und `laden.sql` – so war es auch entschieden (Entscheidung 10).

## Gelöscht

| Datei | Grund |
|---|---|
| `stufe4d_`, `stufe5_`, `stufe6_`, `stufe6b_`, `stufe7a_`, `stufe7b_`, `stufe7c_aktualisieren.sql`, `stufe7c_ordx.sql` | die acht abgelösten Nachträge aus Entscheidung 9 |
| `stufe8a_aktualisieren.sql`, `stufe8b_aktualisieren.sql` | seit 9a ebenfalls abgelöst, sie wiesen nur noch auf 9a |
| `stufe9a_aktualisieren.sql` | erwartet 0.7.2 und bräche mit den heutigen Dateien an seiner eigenen Prüfung ab |
| `stufe7a_ableiten.sql` | rechnete nach dem Wechsel auf 0.7.0 alles neu; `ableiten.sql` und `merkmale.sql` tun dasselbe |

Die letzten vier gehen über die Entscheidung hinaus. Alle zwölf stehen in der Versionsgeschichte des Repos.

Die Protokolle der Stufen (`stufe3a_selbsttest.txt` … `stufe9a_matrix.txt`) bleiben als Zeugnis ihrer Stufe. Neue Läufe schreiben in die Dateien ohne Stufe im Namen.

| Skript oder Lauf | Protokoll bisher | jetzt |
|---|---|---|
| `install.sql` | `stufe4b_install.txt` | `install.txt` |
| `laden.sql` | `stufe4b_laden.txt` | `laden.txt` |
| `selbsttest.sql` | `stufe9a_selbsttest.txt` | `selbsttest.txt` |
| `matrix.sql` | `stufe9a_matrix.txt` | `matrix.txt` |
| `ableiten.sql`, `merkmale.sql`, `metadaten.sql`, `volltext.sql`, `migration.sql`, `vergleich.sql` | `stufe5c_ableiten.txt` … `stufe8b_vergleich.txt` | `ableiten.txt`, `merkmale.txt`, `metadaten.txt`, `volltext.txt`, `migration.txt`, `vergleich.txt` |
| `ordx_aktualisieren.sql` | `stufe4c_aktualisieren.txt` | `ordx_aktualisieren.txt` |
| Engine, Run (F6) | `stufe3_prueflauf.txt`, `stufe5_proben.txt`, `stufe5_rezepte.txt`, `stufe6_merkmale.txt`, `stufe7_metadaten.txt`, `stufe7_texte.txt` | `prueflauf.txt`, `probenlauf.txt`, `rezeptlauf.txt`, `merkmallauf.txt`, `metadatenlauf.txt`, `textlauf.txt` |
| Engine, Fälle | `stufe4c_strukturfaelle.txt` … `stufe7c_textfaelle.txt` | `strukturfaelle.txt`, `werkstattfaelle.txt`, `merkmalfaelle.txt`, `metadatenfaelle.txt`, `textfaelle.txt` |

## Außerhalb der Datenbank geprüft

- **Engine 1.0.0:** übersetzt mit `--release 8`; `21_ordx_java.sql` neu geschrieben, 119 Quellen, Unterschied zum bisherigen nur in `Version`.
- **Sollwerte:** Prüflauf 143/143, Probenlauf 60/60, Rezeptlauf 12 Rezepte und 52 Vorschaubilder, Merkmallauf 52 Medien und 2704 Vergleiche, Metadatenlauf 80 Bilder, Textlauf 19 Dokumente – alle ohne Fehler. `bearbeitung.json`, `ableitungen.json`, `merkmale.json`, `metadaten.json` und `texte.json` sind bis auf die Kopfzeilen (`engine`, `java`) Byte für Byte dieselben wie vorher.
- **Fälle der Engine:** Erkennung 43/43, Bild 36/36, Medien 33/33, Struktur 14/14, Werkstatt 230/230, Merkmale 75/75, Metadaten 131/131, Text 69/69.
- **Skripte:** ASCII, Zeichenketten, Klammern, Blockenden; alle Aufrufe `@install/…` zeigen auf vorhandene Dateien; kein Skript nennt mehr eine gelöschte Datei.
- **Reihenfolge der Installation:** Kein Objekt nennt eines, das `install.sql` erst später anlegt (423 Anweisungen, 102 Objekte). Das zählt, weil die letzte vollständige Installation die von 4b war – alles Spätere kam über Nachträge.
- **Rechte:** Was die Nachträge je vergeben haben (`CTXAPP`, zwei Sichten von Oracle Text, die Rechte an den Paketen von ORDX), steht auch in `13_benutzer.sql` und `29_ordx_rechte.sql`.

**Zum ersten Mal läuft bei der Abnahme:** `install.sql` mit allem seit 4b, darin das Aufräumen eines Schemas mit Spatial-Metadaten, Text-Indizes und dem XML-Schema `urn:ordx:medium:1`; das Paket `KA_INFO`; der neue Test in Teil 91; die sechs geänderten Versionsprüfungen.

## Abnahme

1. ORD_Studio trennen, alle Sitzungen von ORD_DEMO schließen. Als SYS:

```
sqlplus sys@pdborcl as sysdba
@install/install.sql
```

2. Als ORD_DEMO:

```
sqlplus ord_demo@pdborcl
@install/laden.sql
@install/selbsttest.sql
@install/matrix.sql
```

Ein Build von `ORDX_Engine` in NetBeans ist nicht nötig: `21_ordx_java.sql`, die Sollwerte in `media/` und `dist/ORDX_Engine.jar` sind schon 1.0.0.

**Woran es zu erkennen ist:**

- `install.txt` endet mit „Installation in Ordnung: ORD_DEMO 1.0.0, ORDX 1.0.0 (Java 1.0.0).“ und darunter 23 Tabellen, 18 Testprozeduren, 119 Java-Quellen. Davor steht „0 Objekte waren nach dem Anlegen ungueltig.“ – eine andere Zahl ist kein Fehler, aber ein Hinweis auf die Reihenfolge der Skripte.
- `laden.txt`: 92 Medien, kein Lauf mit Status FEHLER.
- `selbsttest.txt` beginnt mit ORD_DEMO 1.0.0, Teilstufe 9b, ORDX 1.0.0, Java 1.0.0 und endet mit 18 Teilen, **1314 Tests** (einer mehr als in 9a), 0 Fehler, `TEILE_NICHT_OK` 0. Teil 91 hat 25 Tests; die neue Zeile nennt elf Pakete mit ihrem Stand.
- `matrix.txt`: 315 Methoden, 412 Fassungen, alle werfen, alle ersetzt, alle geprüft; `KOMPATIBILITAET_METHODEN.md` nennt im Kopf ORDX 1.0.0.

`KA_PRUEFVERGLEICH` sagt im ersten Lauf überall `ERSTER LAUF`, weil die Installation auch die gemerkten Läufe neu anlegt.

## Ohne SQL*Plus

```sql
SELECT ka_info.version, ka_info.teilstufe, ordx.ordx_info.version, ordx.ordx_info.engine_version FROM dual;
SELECT paket, stand, status, fehler FROM TABLE(ka_info.pakete);
```

## Ergebnis

### Abnahme (22.12.2026, 22:43 bis 22:49), erster Lauf

- **Installation** ohne Fehler ([Protokoll](install.txt)): Das Aufräumen entfernte Synonym, ORD_DEMO, das XML-Schema `urn:ordx:medium:1`, ORDX, beide Directories und den Tablespace. „0 Objekte waren nach dem Anlegen ungueltig.“ – die Reihenfolge der Skripte stimmt also auch in der Datenbank. Am Ende „Installation in Ordnung: ORD_DEMO 1.0.0, ORDX 1.0.0 (Java 1.0.0).“, 23 Tabellen, 18 Testprozeduren, 119 Java-Quellen.
- **Laden** ([Protokoll](laden.txt)): Lauf 1 `FERTIG` mit ORDX 1.0.0, 92 Medien, 82 analysiert (8 mit Warnung), 10 Fehler (die Fehlerfälle), 4 Dubletten; 52 Vorschaubilder, 52 Merkmale, 92 Metadaten, 13 Texte, 12 Demo-Ableitungen, 92 Zeilen in `KA_MODERN`, alles aktuell. Dauer 64,4 s – der erste Lauf nach einer Installation, in dem die OJVM alle Klassen der Engine zum ersten Mal lädt.
- **Selbsttest** ([Protokoll](selbsttest.txt)): ORD_DEMO 1.0.0, Teilstufe 9b, ORDX 1.0.0, Java 1.0.0. 18 Teile, **1314 Tests, 1304 OK, 0 Fehler**, 10 INFO, kein Teil nicht OK. Teil 91 25/25, die neue Zeile: „ORD_DEMO 1.0.0, Stufe 9 (9b), 11 von 11 Paketen“ mit dem Stand jedes Pakets. Die sechs Teile mit geänderter Versionsprüfung sind OK. Trockenlauf: 55 von 108 Objekten hängen an Oracle Multimedia (eines mehr als in 9a: `KA_INFO`, es bleibt).
- **Matrix** ([Zahlen](matrix.txt)): 315 Methoden in 412 Fassungen, alle werfen, alle ersetzt, alle in einem Test; „Was auffällt“ ist leer. `KOMPATIBILITAET_METHODEN.md` nennt ORDX 1.0.0.
- **ORD_Studio 0.18.1** gegen diese Datenbank: `A1Check` 49/0, `E2Check` 36/0 (Selbsttest aus dem Studio: 1314 Tests, 0 FEHLER), `E1Check` 42/0, `I2Check` 39/0, `DCheck` 34/0.

Damit ist Stufe 9 fertig und ORD_DEMO in Version 1.0.0. Als Nächstes ORD_Studio J (Dashboard).
