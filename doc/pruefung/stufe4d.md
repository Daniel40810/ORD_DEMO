# Stufe 4d – KA_LADEN für den Lade-Leitstand

Stand 21.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 4d“. Anlass ist der Lade-Leitstand von ORD_Studio (Studio-Stufe D: D1 Leitstand und Läufe, D2 Hinzufügen, Entfernen, Exportieren). Alles, was D in der Datenbank braucht, kommt in diesem einen Nachtrag; ORDX bleibt 0.4.1.

> **In der Datenbank eingespielt (21.12.2026, 02:11)** mit `@install/stufe4d_aktualisieren.sql` als ORD_DEMO: fünf Spalten und zwei Prüfregeln angelegt, Sichten und `KA_LADEN` neu, alle Objekte gültig, Stand 4d; Probe „92 Medien im Manifest, 19 Fehlerfälle“; 92 Medien, 1 Lauf, 560 Protokollzeilen vorher und nachher ([stufe4d_aktualisieren.txt](stufe4d_aktualisieren.txt)).
> **Selbsttest (02:14, [stufe4d_selbsttest.txt](stufe4d_selbsttest.txt)):** 0 Fehler in allen Teilen – Teil 96 **29/29** (die neuen Spalten stören nichts), Teil 97 **22/22**, die Teile 91–95 wie bisher.

**Erster Lauf von `stufe4d_aktualisieren.sql` (02:08):** abgebrochen schon bei der Zählung „vorher“ mit ORA-00937 – `COUNT(*)` neben Unterabfragen ohne `GROUP BY`. Geändert war bis dahin nichts. Behoben: jede Zahl als eigene Unterabfrage `FROM dual` (vorher und nachher); der zweite Lauf ging durch.

## Was 4d liefert

| Teil | Inhalt |
|---|---|
| `KA_MEDIUM` | Spalte `herkunft` (MANIFEST oder HINZUGEFUEGT, Vorgabe MANIFEST, mit Prüfregel); auch in `KA_MEDIUM_UEBERSICHT` |
| `KA_LADELAUF` | `quelle` (MANIFEST oder HINZUGEFUEGT), `geplant` (Zahl der Medien, sobald die Auswahl steht), `abbruch_am` (Abbruchwunsch), `sitzung` (`DBMS_SESSION.UNIQUE_SESSION_ID` der ladenden Sitzung) |
| `ka_laden.stand` | `'4d'` – daran erkennt ORD_Studio den Nachtrag |
| `ka_laden.auswahl(p_filter)`, `anzahl(p_filter)` | was `laden(p_filter)` laden würde: Kennungen mit Komma in Ladereihenfolge bzw. ihre Zahl (Vorschau im Dialog „Neuer Lauf“) |
| `ka_laden.abbrechen(p_lauf)` | Abbruchwunsch in eigener Transaktion (NULL: jeder laufende Lauf); der Lauf prüft ihn vor jedem Medium und endet mit ABGEBROCHEN „vom Benutzer abgebrochen nach n von m Medien“ |
| Ein Lauf zur Zeit | lebt die Sitzung eines Laufs auf LAEUFT, scheitert ein neuer mit ORA-20805; verwaiste Läufe (Sitzung beendet) schließt der nächste als ABGEBROCHEN ab („Lauf ohne Abschluss: die Sitzung endete vorher“) |
| `ka_laden.hinzufuegen(p_inhalt BLOB, …)` | ein Inhalt ohne Manifest: dieselben Schritte KOPF … SPEICHERN in einem eigenen Lauf (Quelle HINZUGEFUEGT, Filter = Dateiname), Art aus `ordx_format.erkennen` (sonst DOKUMENT), Kennung `M<medium_id>`, Herkunft HINZUGEFUEGT, Quelle LOCAL ohne Directory. Für ORD_Studio D2 |
| `ka_laden.entfernen(p_kennung)` | nur hinzugefügte Medien (ORA-20806 für Medien des Manifests, ORA-20809 für unbekannte); Detailzeile und `KA_ROH` gehen mit |
| `install/stufe4d_aktualisieren.sql` | als ORD_DEMO: Spalten nachrüsten (idempotent), `33_sichten.sql` und `34_ka_laden.sql` neu, Schema übersetzen, alles gültig, `ka_laden.stand = '4d'`, Probe mit `anzahl` und `auswahl`, Medien vorher und nachher gezählt |
| `install/install.sql` | legt gleich den Stand 4d an |
| Teil 96 | prüft die Medien des Manifests jeweils mit ihrem letzten Lauf; die Zahlen von `KA_LADELAUF` gegen den letzten vollständigen Lauf (ohne Filter); Teilläufe, abgebrochene Läufe und hinzugefügte Medien stören nicht |
| Teil 97 (neu) | die neuen Teile von `KA_LADEN`, siehe unten |

Fehlercodes von `KA_LADEN` ab 4d: ORA-20800 Tiefe unbekannt, ORA-20802 Sammlung unbekannt, ORA-20803 Ort unbekannt, ORA-20805 ein Lauf läuft schon, ORA-20806 nur hinzugefügte Medien lassen sich entfernen, ORA-20807 kein Inhalt, ORA-20809 Kennung unbekannt.

## Prüfung

**Teil 97** (im Selbsttest, als ORD_DEMO; Protokoll `stufe4d_selbsttest.txt`). KA_LADEN schreibt fest; der Teil beginnt mit ROLLBACK und räumt am Ende selbst auf. Während des Selbsttests darf kein Ladelauf in einer anderen Sitzung laufen.

| Bereich | Prüfung |
|---|---|
| SCHEMA | neue Spalten da, `ka_laden.stand = '4d'`, Paket gültig, Medien des Manifests mit Herkunft MANIFEST |
| AUSWAHL | `anzahl` und `auswahl` gegen das Manifest (alle, `F0%`, kein Treffer) |
| HINZU | Kopie von B01 als hinzugefügtes Bild: Kennung `M<id>`, Herkunft, ANALYSIERT, Dublette von B01, Quelle ohne Typ mit Dateiname, Maße wie B01, `KA_ROH`, eigener Lauf (FERTIG, geplant 1, Schritte KOPF … SPEICHERN); ein Text als Dokument mit dem Dateinamen als Titel; Fehler ORA-20802 (ohne Lauf), ORA-20807, ORA-20800 |
| LAUF | `abbrechen` ohne laufenden Lauf ändert nichts; ein Abbruchwunsch wird vermerkt; ein LAEUFT ohne lebende Sitzung (und einer der eigenen) wird beim nächsten Lauf ABGEBROCHEN |
| ENTFERNEN | Medium des Manifests: ORA-20806, bleibt; hinzugefügtes: weg mit Detailzeile und `KA_ROH`; zweimal: ORA-20809 |
| AUFRAEUMEN | Medien, Läufe, Protokoll wie vorher |

Ergebnis 21.12.2026: 22/22. Das hinzugefügte Bild bekam M1111 (Dublette von B01, 1280 × 720 JFIF, eigener Lauf FERTIG mit KOPF, LADEN, PRUEFSUMME, ANALYSE, ROH, SPEICHERN), der Text M1113 (DOKUMENT, TXT); beide waren am Ende wieder weg, Zählung 92 Medien, 1 Lauf, 560 Protokollzeilen wie vorher.

Nebenbei: `hinzufuegen` schreibt wie `laden` eine Zeile je Medium per DBMS_OUTPUT; die Spalte für die Kennung ist 5 Zeichen breit, eine Kennung wie M1111 stößt deshalb an die Art („M1111BILD“). Nur ein Schönheitsfehler der SQL*Plus-Ausgabe; die Spalte wird beim nächsten Nachtrag breiter. Ebenso harmlos, gefunden mit dem D2 Check des Studios (21.12.2026): `medium` nimmt die ID mit `NVL(g_neue_id, ka_medium_seq.NEXTVAL)`; PL/SQL wertet beide Argumente von `NVL` aus, jedes `hinzufuegen` zieht deshalb eine Nummer zu viel (M1115, dann M1117). Beim nächsten Nachtrag `COALESCE`, das erst bei Bedarf auswertet. Der Testname „abbrechen(lauf): …“ in Teil 97 war für die Spalte zu lang und ist gekürzt.

**ORD_Studio `DCheck`** (Stufe D1) prüft den Leitstand gegen PDBORCL – **34/0 am 21.12.2026, 02:27**: Lauf `F1%` aus dem Studio (FERTIG in 288 ms, 10 geplant, die zehn Medien danach wie vorher), ein Lauf über alle Medien mit Abbruchwunsch (ABGEBROCHEN „nach 32 von 92“, alle Medien danach wie vorher), ein Lauf einer fremden, lebenden Sitzung (mitgelesen, ORA-20805 für einen zweiten Aufruf, Abbruchwunsch vermerkt); am Ende löscht er seine Läufe wieder. PDBORCL lädt im Schnitt ein Bild in etwa 16 ms.
