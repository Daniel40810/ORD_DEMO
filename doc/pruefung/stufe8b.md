# Stufe 8b – klassisch und modern vergleichen

Stand 22.12.2026: **abgeschlossen** – im ersten Lauf eingespielt, alle zehn Fragen mit derselben Antwort, Teil 106 ohne Fehler. Damit ist auch Stufe 8 abgeschlossen. Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 8b“. Grundlage: [stufe8a.md](stufe8a.md), Inventar in [stufe8.md](stufe8.md).

## Was neu ist

| Teil | Inhalt |
|---|---|
| `KA_MODERN_UEBERSICHT` | die Spalten von `KA_MEDIUM_UEBERSICHT` aus dem Dokument, ohne `QUELLE`; `ANGELEGT_AM` und `GEAENDERT_AM` aus `KA_MEDIUM` |
| `KA_VERGLEICH` | `fragen`, `vergleichen`, `antwort`, `platz`, `trockenlauf` |
| `KA_PLATZVERGLEICH` | belegte und benutzte MB je Spur und Tabelle |
| `KA_TROCKENLAUF` | jedes Objekt von ORD_DEMO und ORDX: Wirkung, Weg, Ersatz |
| drei Indizes auf `KA_MODERN` | `KA_MODERN_BREITE_IX`, `KA_MODERN_WORT_IX` (Multivalue), `KA_MODERN_SUCH_IX` (JSON-Suchindex, aktuell nach jedem COMMIT) |
| `ORDX_INFO` | `objekte` und `kanten`; ORDX bleibt 0.7.2, Teilstufe 8b, die Java-Engine bleibt unverändert |

## So läuft es

1. ORD_Studio trennen. Dann als SYS:

```
sqlplus sys@pdborcl as sysdba
@install/stufe8b_aktualisieren.sql
```

2. Als ORD_DEMO:

```
sqlplus ord_demo@pdborcl
@install/vergleich.sql
@install/selbsttest.sql
```

Ein Build in NetBeans ist nicht nötig. Protokolle: `stufe8b_aktualisieren.txt`, `stufe8b_vergleich.txt`, `stufe8b_selbsttest.txt`.

**Woran es zu erkennen ist:** Schritt 1 endet mit „ORDX jetzt: 0.7.2 (Teilstufe 8b, Java 0.7.2), KA_VERGLEICH Stand 8b“ und einer Zeile zum Trockenlauf ohne offene Einträge („0 davon ohne Eintrag zum Ersatz“). `vergleich.sql` zeigt drei gültige Indizes, zehn Fragen mit `GLEICH` = `JA` und keine Zeile unter „Wo die Antworten sich unterscheiden“. Der Selbsttest endet in jedem Teil ohne Fehler, neu ist Teil 106.

Steht irgendwo `NEIN`, ist das kein Abbruch: Der Vergleich nennt die Zeilen, die nur eine Seite hat.

## Die zehn Fragen

| Nr. | Frage | klassisch | modern |
|---|---|---|---|
| 1 | Bilder breiter als 1000 Pixel | Attribut von `ORDImage` | `JSON_VALUE` mit Index |
| 2 | Schlagwort „Nordsee“ | `LIKE` im Text mit Kommas | `JSON_EXISTS`, Multivalue-Index |
| 3 | EXIF-Hersteller „Kuestenarchiv“ | `XMLEXISTS` | `JSON_EXISTS` |
| 4 | Byte aller Filme je Format | `ORDVideo` | `JSON_VALUE` |
| 5 | Medien bis 30 km um Büsum | `KA_RAUM`, Spatial-Index | `SDO_DISTANCE` aus dem Dokument |
| 6 | Aufnahmen zwischen 5 und 8 Uhr (EXIF) | `XMLTABLE` | Zeitpunkt im Dokument |
| 7 | Volltext „Kutter“ | `KA_SUCHE` | Suchindex und `KA_TEXT` |
| 8 | die fünf ähnlichsten Bilder zu B01 | `KA_AEHNLICH` | `ORDX_MODERN.aehnlichkeit` |
| 9 | der Ableitungsbaum von B01 | `KA_ABLEITUNGSBAUM` | `CONNECT BY` über `KA_MODERN_BILD` |
| 10 | XMP-Titel mit „Leuchtturm“ | `KA_SUCHE`, Pfad `//dc:title` | Suchindex, Pfad `dc:title` |

Das genaue SQL: `SELECT * FROM TABLE(ka_vergleich.fragen)`.

**Zeiten** sind Größenordnungen. 92 Medien passen in den Speicher, die Uhr unter Windows misst grob, und der erste Ruf enthält das Übersetzen des SQL. Aussagen über große Archive tragen sie nicht.

## Platz

| Spur | Tabellen |
|---|---|
| `KLASSISCH` | `KA_BILD`, `KA_AUDIO`, `KA_VIDEO`, `KA_DOKUMENT`, `KA_ABLEITUNG`, `KA_METADATEN`, `KA_MERKMAL`, `KA_SUCHTEXT` mit Index |
| `RELATIONAL` | `KA_ROH` |
| `MODERN` | `KA_MODERN`, `KA_MODERN_BILD` mit Indizes |
| `GEMEINSAM` | `KA_MEDIUM`, Sammlungen, Orte, Positionen, Spuren, `KA_TEXT` mit Index, Ladeprotokoll |

„Benutzt“ kommt aus `DBMS_SPACE`. Wo Oracle es nicht aufschlüsselt, zählt die belegte Größe; wie viel das ist, steht in `UNGEMESSEN_MB`. Die Spatial-Indizes (`MDRT_…`) fehlen in der Rechnung, sie gehören keiner Spur allein.

## Trockenlauf

`KA_TROCKENLAUF` rechnet aus den Abhängigkeiten, was beim Entfernen von Oracle Multimedia mit jedem Objekt geschieht – dieselbe Rechnung wie im Inventar (A5), jetzt jederzeit abfragbar. Es wird nichts entfernt.

| Wirkung | Bedeutung |
|---|---|
| `UNGUELTIG` | lässt sich nicht mehr übersetzen; eine Tabelle verliert ihre Spalten |
| `RUMPF` | die Schnittstelle des Pakets bleibt, der Rumpf nicht |
| `LAUFZEIT` | bleibt gültig, ruft aber etwas mit kaputtem Rumpf |
| `BLEIBT` | kein Weg zu Oracle Multimedia |

**Was heute noch keinen Ersatz hat** (Spalte `ERSATZ` = `NEIN` oder `TEILS`): ein Lader unmittelbar nach `KA_MODERN`, Wasserzeichen und Verwaltung des Ableitungsbaums, Farben und Paletten, XMP bearbeiten und in die Datei schreiben, Positionen und Spuren neu lesen, Rangfolge, Ausschnitt und unscharfe Suche.

Die Spalten `ERSATZ` und `ERSATZ_DURCH` sind von Hand gepflegt, nicht gerechnet.

## Außerhalb der Datenbank geprüft

- Alle neuen und geänderten Skripte: Klammern, Blöcke, Anführungszeichen, ASCII; alle Aufrufe `@install/…` zeigen auf vorhandene Dateien.
- Die XMP-Titel in den Dateien unter `media/`: „Leuchtturm“ steht in B01, B04, B05 und in den Fehlerfällen F02, F03 und F14. Das ist die erwartete Antwort auf Frage 10.
- Indizes, Suchindex, `JSON_EXISTS`, `JSON_TEXTCONTAINS`, `EXPLAIN PLAN`, die Platzrechnung und die Rechnung der Abhängigkeiten stammen aus dem Inventar und liefen dort auf dieser Datenbank.

**Zum ersten Mal lief hier:** `ORDX_MODERN.aehnlichkeit` innerhalb von `JSON_TABLE` (Frage 8), der Wortstamm `$Kutter` in `JSON_TEXTCONTAINS` (Fragen 7 und 10) und `DBMS_SPACE` für Tabellen und Indizes. Alle drei arbeiten.

## Ergebnis

### Erster Lauf (22.12.2026)

- **Einspielen** ohne Fehler, alle Objekte gültig; Trockenlauf: 38 von 78 Objekten hängen an Oracle Multimedia, jedes mit Angabe zum Ersatz ([Protokoll](stufe8b_aktualisieren.txt)).
- **Indizes:** Breite 22 ms, Schlagworte unter der Messgrenze, Suchindex 840 ms ([Protokoll](stufe8b_vergleich.txt)).
- **Selbsttest:** 1239 Tests in allen Teilen, 0 Fehler; Teil 106 mit 31 OK und 1 INFO ([Protokoll](stufe8b_selbsttest.txt)).

| Nr. | Frage | Treffer (beide) | klassisch, Median ms | modern, Median ms |
|---|---|:---:|---:|---:|
| 1 | Bilder breiter als 1000 Pixel | 22 | < 16 | < 16 |
| 2 | Schlagwort „Nordsee“ | 31 | < 16 | < 16 |
| 3 | EXIF-Hersteller | 23 | < 16 | < 16 |
| 4 | Byte aller Filme je Format | 3 | < 16 | < 16 |
| 5 | bis 30 km um Büsum | 6 | < 16 | 16 |
| 6 | zwischen 5 und 8 Uhr | 6 | 24 | < 16 |
| 7 | Volltext „Kutter“ | 6 | 31 | < 16 |
| 8 | ähnlichste Bilder zu B01 | 5 | 47 | 61 |
| 9 | Ableitungsbaum von B01 | 6 | < 16 | < 16 |
| 10 | XMP-Titel „Leuchtturm“ | 6 | 272 | 79 |

**Wie die Zeiten zu lesen sind:** Die Uhr springt in Schritten von etwa 16 ms; im Protokoll steht für alles darunter meist 0. Bei den Fragen 7 und 10 ist der Vergleich nicht gerecht: `KA_SUCHE` rechnet zu jedem Treffer auch Punkte und Ausschnitt, das moderne SQL liefert nur die Kennung. Bei Frage 5 nutzt klassisch den Spatial-Index, modern rechnet jede Position. Dass modern schneller sei, belegen die Zahlen also nicht.

**Zugriffswege:** Breite, Schlagworte und Volltext laufen modern über ihren Index. Auch Frage 3 (EXIF-Hersteller) nimmt den Suchindex, obwohl das Feld keinen eigenen Index hat. Die Fragen 4, 5 und 6 lesen die ganze Tabelle.

**Platz:**

| Spur | belegt MB | benutzt MB | davon Inhalte (LOB) |
|---|---:|---:|---:|
| klassisch | 176,4 | 47,9 | 44,4 |
| relational | 96,9 | 43,7 | 43,6 |
| modern | 113,2 | 47,2 | 44,7 |
| gemeinsam | 7,3 | 0,7 | 0,0 |

Benutzt nehmen sich klassisch und modern fast nichts: Die Inhalte bestimmen den Platz, und die sind dieselben. Die belegten Zahlen sagen wenig über das Verfahren. `KA_METADATEN` belegt 51 MB für 0,4 MB Daten, weil das objektrelationale XML 328 Segmente anlegt; `KA_MODERN` belegt 105 MB für 44 MB, nachdem jede Zeile mehrfach überführt wurde.

**Trockenlauf:** Es fallen 26 von 59 Objekten in ORD_DEMO und 12 von 19 in ORDX. Von den 38 sind 10 ersetzt, 16 teilweise, 10 entfallen, und zwei haben keinen Ersatz: `KA_LADEN` und die Sicht `ORDX_FORMATE`.

**Grenze des Trockenlaufs:** Er kennt nur Abhängigkeiten aus dem Data Dictionary. Ein Fall ist bekannt, den er nicht zeigt: Der klassische Index `KA_SUCHTEXT_CTX` ruft beim Nachziehen die Prozedur `KA_SUCHTEXT_DOK` auf, und die fällt. `KA_SUCHTEXT` und der Trigger `KA_MEDIUM_SUCHE` stehen auf `BLEIBT`, wären danach aber ohne Nutzen. Vor einem Upgrade gehören Index, Tabelle und Trigger entfernt.
