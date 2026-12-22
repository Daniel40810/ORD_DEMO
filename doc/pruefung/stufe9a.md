# Stufe 9a – Selbsttest und Matrix im Schema

Stand 22.12.2026: **abgeschlossen** – im zweiten Lauf eingespielt, Selbsttest 1313 Tests, 0 Fehler. Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 9“.

## Was neu ist

| Teil | Inhalt |
|---|---|
| `KA_SELBSTTEST` | der Rahmen: `teil(93)`, `laufen`, `laufen('91,107')`, `teile` |
| `KA_TEST_91` … `KA_TEST_108` | die Tests als gespeicherte Prozeduren; die Skripte in `90_pruefung` rufen sie nur noch auf |
| `KA_PRUEFLAUF`, `KA_PRUEFZEILE` | die letzten 20 Läufe je Teil mit allen Zeilen |
| `KA_PRUEFSTAND`, `KA_PRUEFVERGLEICH` | der letzte Lauf je Teil; Test für Test gegen den Lauf davor |
| `KA_MATRIX`, `KA_KOMPATIBILITAET`, `KA_MATRIXSTAND` | jede Methode von Oracle Multimedia: Verhalten hier, Ersatz in ORDX, Testteile |
| `KA_ORDX_ABDECKUNG` | jeder öffentliche Name von ORDX mit den Tests, die ihn nennen |
| Teil 107 | 92 Namen von ORDX, die bisher kein Test rief, mit Sollwerten |
| Teil 108 | der Selbsttest selbst und die Matrix |
| `KA_LADEN` 9a | ein abgebrochener Lauf überführt noch, was er geladen hat |
| `set_mime_type` | setzt `updateTime` und lehnt NULL ab (ORA-20707), wie bei Oracle; Bild, Ton, Film, Dokument |

ORDX bleibt 0.7.2, die Java-Engine bleibt unverändert. Das geladene Archiv bleibt, wie es ist.

## So läuft es

1. ORD_Studio trennen. Dann als SYS:

```
sqlplus sys@pdborcl as sysdba
@install/stufe9a_aktualisieren.sql
```

2. Als ORD_DEMO:

```
sqlplus ord_demo@pdborcl
@install/selbsttest.sql
@install/matrix.sql
```

Ein Build in NetBeans ist nicht nötig. Protokolle: `stufe9a_aktualisieren.txt`, `stufe9a_selbsttest.txt`, `stufe9a_matrix.txt`. `matrix.sql` schreibt außerdem [KOMPATIBILITAET_METHODEN.md](../KOMPATIBILITAET_METHODEN.md).

**Woran es zu erkennen ist:** Schritt 1 endet mit „ORDX jetzt: 0.7.2 (Teilstufe 9a, Java 0.7.2), KA_LADEN 9a, KA_SELBSTTEST 9a, KA_MATRIX 9a“, 18 Testprozeduren und „0 davon ohne Eintrag zum Ersatz“. Der Selbsttest zeigt am Ende eine Tabelle mit 18 Zeilen, `TEILE_NICHT_OK` ist 0. In `stufe9a_matrix.txt` steht unter „Was auffällt“ nur, was der Matrix nach zu klären ist.

**Der erste Lauf** hat nichts, womit er sich vergleichen kann: `KA_PRUEFVERGLEICH` sagt überall `ERSTER LAUF`. Ab dem zweiten steht dort, was sich geändert hat.

## Ohne SQL*Plus

```sql
EXEC ka_selbsttest.laufen('107,108')

SELECT teil, titel, status, neu_fehler, wieder_ok FROM ka_pruefstand ORDER BY teil;
SELECT bereich, test, vorher, status, meldung FROM ka_pruefvergleich WHERE wechsel <> 'GLEICH';

SELECT quelle, methode, ersatz, testteile FROM ka_kompatibilitaet WHERE quelle = 'ORDIMAGE' ORDER BY methode;
```

Die Teile 97, 99 und 103 bis 106 schreiben und dürfen nicht neben einem Ladelauf laufen; `TABLE(ka_selbsttest.teile)` nennt sie (`SCHREIBT`, `OHNE_LAUF`).

## Die Matrix

Gezählt werden die Methoden von `ORDSource`, `ORDImage`, `ORDAudio`, `ORDVideo`, `ORDDoc` und der sieben Typen von SQL/MM Still Image, die Prozeduren der Pakete `ORD_IMAGE`, `ORD_AUDIO`, `ORD_VIDEO`, `ORD_DOC` und die Funktionen `SI_…`. Konstruktoren und DICOM zählen nicht.

| Spalte | Bedeutung |
|---|---|
| `WIRFT` | Fassungen, die abbrechen; `FEHLERCODE` 1 ist Oracles eigene Ausnahme |
| `OHNE_WIRKUNG` | Fassungen, die ohne Fehler laufen und NULL liefern |
| `LAEUFT` | Fassungen, die ohne Fehler laufen und etwas liefern oder kein Ergebnis haben |
| `NICHT_GERUFEN` | Fassungen, für die sich kein Aufruf bauen ließ; `FEHLERTEXT` sagt, warum |
| `ERSATZ`, `ERSATZ_FASSUNGEN` | die Namen in ORDX mit der Zahl ihrer Fassungen |
| `TESTTEILE` | welche Teile den Ersatz nennen |

**Grenze:** „Geprüft“ heißt, dass der Name in einem Test steht. Ob jede einzelne Fassung läuft, sagt die Matrix nicht. Welche Fassung mit anderen Angaben fehlt (Rohpixel, Plug-ins, HTTP), steht als Hinweis dabei und ist von Hand gepflegt.

## Außerhalb der Datenbank geprüft

- Alle neuen und geänderten Skripte: Klammern, Blöcke, Anführungszeichen, ASCII; alle Aufrufe `@install/…` zeigen auf vorhandene Dateien.
- Jeder Aufruf eines Pakets von ORDX oder ORD_DEMO in den 18 Prozeduren gegen die Schnittstellen: Name, Zahl der Angaben, benannte Angaben.
- Abdeckung: 362 Namen in den zehn Paketen, die ORD_DEMO sieht, jeder in mindestens einem Test.
- ORD_Studio: der Prüfstand liest und startet die 18 Teile ohne Änderung am Programm; alle SmokeTests laufen gegen den neuen Stand.

**Zum ersten Mal läuft hier:** die 16 bisherigen Teile als gespeicherte Prozeduren (dort zählen Rechte aus Rollen nicht), der Aufruf jeder einzelnen Methode von Oracle Multimedia und Teil 107.

## Ergebnis

### Erster Lauf (22.12.2026, 21:32)

Abgebrochen beim Prüfen am Ende des Nachtrags: Der Rumpf von `KA_SELBSTTEST` ließ sich nicht übersetzen (ORA-00984, `COUNT` einer Sammlung innerhalb eines `INSERT`). Alle übrigen Objekte waren gültig, auch die 18 Testprozeduren und `KA_MATRIX`. Berichtigt; der Nachtrag läuft einfach noch einmal.

### Zweiter Lauf (22.12.2026, 21:35)

- **Einspielen** ohne Fehler: alle Objekte gültig, „ORDX jetzt: 0.7.2 (Teilstufe 9a, Java 0.7.2), KA_LADEN 9a, KA_SELBSTTEST 9a, KA_MATRIX 9a“, 18 Testprozeduren; Trockenlauf 55 von 107 Objekten hängen an Oracle Multimedia, keines ohne Eintrag zum Ersatz ([Protokoll](stufe9a_aktualisieren.txt)).
- **Selbsttest** im ersten Lauf als Paket: 18 Teile, 1313 Tests, 1303 OK, **0 Fehler**, 10 INFO, kein Teil nicht OK ([Protokoll](stufe9a_selbsttest.txt)). Teil 107 56/56, Teil 108 18/18. Alle 16 bisherigen Teile laufen als gespeicherte Prozeduren wie vorher als Skript.
- **Matrix:** 315 Methoden von Oracle Multimedia in 412 Fassungen, jede gerufen, **alle 412 werfen**; alle 315 haben einen Ersatz in ORDX, alle 315 stehen in einem Test. „Was auffällt“ ist leer. ORDX: 362 Namen in 495 Fassungen, jeder in mindestens einem Test ([Zahlen](stufe9a_matrix.txt), [Methode für Methode](../KOMPATIBILITAET_METHODEN.md)).
- **ORD_Studio** ohne Änderung am Programm: `E2Check` 36/0, `DCheck` 34/0, `I2Check` 39/0.

Damit ist 9a abgeschlossen. Weiter mit [9b](stufe9b.md) (Version 1.0).
