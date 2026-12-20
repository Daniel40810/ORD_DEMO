# Stufe 4b – Küstenarchiv laden

Stand 20.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 4“ (Entscheidungen 7–12) und „Stufe 4b“ (neun Entscheidungen zum Plan 4b).

> **Gebaut und statisch geprüft:** Lader `KA_LADEN`, `install/laden.sql`, Tabellen `KA_ROH`, `KA_LADELAUF`, `KA_LADEPROTOKOLL`, Sichten `KA_DUBLETTEN`, `KA_ROH_VERGLEICH`, `KA_LADESTAND`, Selbsttest Teil 96. ORDX bleibt bei 0.4.0.
> **In der Datenbank: bestanden** (zweiter Lauf, 20.12.2026, 16:31): Installation ohne Fehler; Laden in 2,2 s – 92 Medien, 82 ANALYSIERT (8 mit Warnung), 10 FEHLER, 4 Dubletten; Selbsttest **0 Fehler**: Teil 91 24/24, 92 152 OK + 1 INFO, 93 158/158, 94 155 OK + 4 INFO, 95 75 OK + 1 INFO, **96 29/29**. Protokolle: [stufe4b_install.txt](stufe4b_install.txt), [stufe4b_laden.txt](stufe4b_laden.txt), [stufe4b_selbsttest.txt](stufe4b_selbsttest.txt).
> Der erste Lauf (16:13) brach beim 12. Medium mit ORA-03113 ab – siehe „Abbruch im ersten Lauf“.

## Was 4b liefert

| Teil | Inhalt |
|---|---|
| `KA_MEDIUM` | `kennung` (NOT NULL, eindeutig; ohne Angabe vergibt der Trigger `M<medium_id>`), `dublette_von` (Fremdschlüssel auf das Original, ON DELETE SET NULL) |
| `KA_ORT` | `kuerzel` (eindeutig, Großbuchstaben, frei für Orte von Hand), `gemeinde` |
| `KA_ROH` | relationale Spur: `inhalt` (SecureFile-BLOB), `eigenschaften` (binäres XMLType), `mime_type`, `format`, `breite`, `hoehe`, `dauer`, `bytes`, `fehler`; Fremdschlüssel (`medium_id`, `art`) mit CASCADE |
| `KA_LADELAUF` | je Lauf: Zeit, Dauer, Filter, Tiefe, Manifest- und ORDX-Version, Zahlen je Status, Dubletten, Meldung (ORA-22288) |
| `KA_LADEPROTOKOLL` | je Medium und Schritt: Status (OK, WARNUNG, FEHLER), Code (ORA-207xx, ORA-22288, ORDX-nnnn, DUBLETTE, MANIFEST), Meldung, Dauer |
| Sichten | `KA_DUBLETTEN` (Dublette mit Original), `KA_ROH_VERGLEICH` (Objekt- gegen relationale Spur, Spalte `ABWEICHUNG`), `KA_LADESTAND` (letzter Lauf je Medium); `KA_MEDIUM_UEBERSICHT` zeigt jetzt Kennung, Meldung, Prüfsumme und Dublette |
| `KA_LADEN` | `laden(p_filter, p_tiefe)`, `letzter_lauf`; `install/30_ord_demo/34_ka_laden.sql` |
| `install/laden.sql` | Aufruf als ORD_DEMO mit Auswertung, Protokoll `stufe4b_laden.txt` |
| Selbsttest | Teil 96 (`install/90_pruefung/96_selbsttest_stufe4b.sql`), Protokoll `stufe4b_selbsttest.txt` |
| Installation | `34_ka_laden.sql` im Ablauf; Prüfung erwartet 10 KA_-Tabellen und ein gültiges `KA_LADEN`; Protokoll `stufe4b_install.txt` |
| Teil 91 | Testname „Zurueckgerollt, keine Testdaten uebrig“ (das Archiv ist nach dem Laden nicht mehr leer) |

## Ablauf je Medium

| Schritt | Was geschieht |
|---|---|
| KOPF | Sammlung und Ort über das Kürzel; ein Medium gleicher Kennung wird ersetzt, seine `medium_id` bleibt |
| LADEN | `ordx_source.import_from` in einen temporären BLOB (`localData`) |
| PRUEFSUMME | SHA-256; Abgleich mit `soll.sha256` (Abweichung = Warnung); Dublette = gleicher SHA-256 wie ein Medium mit kleinerer `medium_id` |
| ANALYSE | `set_properties` – Bild ohne, Ton, Film, Dokument mit comments → ANALYSIERT (Warnungen in `meldung`) oder FEHLER (ORA-207xx, Inhalt bleibt) |
| VOLL | nur mit `p_tiefe => 'voll'`: `ordx_*.pruefen` (dekodiert, Pixel- und Ton-Prüfsumme) |
| STANDBILD | Filme: Bild 1 über `ordx_video.einzelbild`, als ORDImage mit Eigenschaften |
| ROH | `get_properties(BLOB, CLOB, …)` – ohne Dateiname, wie Oracles relationale Schnittstelle; Vergleich mit der Objektspur |
| SPEICHERN | Kopfsatz, Detailzeile und `KA_ROH` in einer Transaktion, Commit je Medium |

Das Protokoll schreibt eine autonome Transaktion. In `KA_MEDIUM` steht der Endstand; NEU und GELADEN stehen als Schritte im Protokoll.

## Erwartung laut Manifest

| | Anzahl |
|---|---|
| Medien | 92 (Bild 51, Ton 20, Film 8, Dokument 13) |
| ANALYSIERT | 82, davon 8 mit Warnung |
| FEHLER | 10 (Inhalt gespeichert, Attribute leer) |
| Dubletten | 4: F14 → B01, F03 → B04, F13 → B41, F04 → A03 |
| Standbilder | 7 (V01–V06, F10; F16 ist FEHLER) |
| `KA_ROH` | 92 Zeilen; Abweichungen in `KA_ROH_VERGLEICH` nur über den Dateinamen (erwartet D03 und F09, im Lauf dazu B35) |
| Platz | geschätzt rund 90 MB; im Lauf 132,7 MB (Inhalt doppelt, dazu der Verschnitt der SecureFile-Blöcke) |

Fehlerfälle:

| Kennung | Status | Meldung (Anfang) |
|---|---|---|
| F01 | FEHLER | ORA-20701 Inhalt leer |
| F02, F05, F11, F12, F16, F17, F18 | FEHLER | ORA-20704 (Endmarke, Prüfsumme, Bildkopf, Bilddaten, Verweis hinter das Ende, SSND fehlt, Versatz) |
| F06, F09 | FEHLER | ORA-20702 (unbekannt; Endung .pdf ohne PDF-Signatur) |
| F03, F13 | ANALYSIERT | Endung falsch bzw. fehlt; Dublette von B04 bzw. B41 |
| F04 | ANALYSIERT | Endung .mp3 bei WAVE; Dublette von A03 |
| F08, F10, F15, F19 | ANALYSIERT | abgeschnitten, Containerlänge, PDF ohne Querverweise, XML nicht wohlgeformt |
| F14 | ANALYSIERT | Dublette von B01 |
| F07 | ANALYSIERT | ohne Meldung (Grenzfall, gültig) |

## Abbruch im ersten Lauf

Installation ohne Fehler; `laden.sql` brach nach 11 Medien ab (ORA-03113, Prozess 38068). Diagnose mit `install/00_pruefung/41_diagnose_laden.sql` ([stufe4b_diagnose.txt](stufe4b_diagnose.txt)) und der Incident-Datei:

| Befund | |
|---|---|
| Ladeprotokoll | B01–B11 vollständig (alle Schritte OK, gespeichert), B12 nur KOPF |
| Alert-Log | ORA-07445 `[kkxlln()+172] [ACCESS_VIOLATION] [ADDR:0xFFFFFFFFFFFFFFFF]`, Incident 3861285 |
| PL/SQL-Aufrufstapel | `SYS.DBMS_LOB.GETLENGTH` ← `ORD_DEMO.KA_LADEN.MEDIUM` Zeile 501 – die Länge von `l_bild.source.localData` direkt nach `ordx_source.import_from` |

Der Locator des temporären LOBs, den `import_from` gerade angelegt hatte, war ungültig: Die Verwaltung der temporären LOBs der Sitzung war nach elf Medien durcheinander. Der erste Lader hielt den Inhalt in temporären LOBs in Objektvariablen, gab sie und den XML-CLOB je Medium mit `FREETEMPORARY` frei und baute ein XMLType aus dem CLOB, den er danach freigab.

Umbau (`KA_LADEN`): das Muster von Oracle Multimedia – Kopfsatz und Detailzeile mit `EMPTY_BLOB()` anlegen, den LOB mit `SELECT … FOR UPDATE` holen, `ordx_source.import_from(BLOB, …)` lädt direkt in den LOB der Tabelle, Objekt frisch lesen, `set_properties`, `UPDATE`. `KA_ROH` entsteht mit `INSERT … SELECT` aus der Detailzeile, das XMLType erst im INSERT aus einem einzigen, von ORDX wiederverwendeten CLOB. `KA_LADEN` gibt keinen LOB eines Objekts mehr frei; freigegeben werden nur noch Manifest und XML-CLOB am Ende des Laufs. Ein Lauf, dessen Sitzung abbrach, wird beim nächsten Lauf als ABGEBROCHEN markiert.

## Prüfungen außerhalb der Datenbank

| Prüfung | Ergebnis |
|---|---|
| Spezifikation und Rumpf (`KA_LADEN`, alle Skripte in `30_ord_demo/`, `90_install_pruefen`): gleiche Unterprogramme, Parameter, Vorgaben; private Unterprogramme vor ihrer Verwendung | ohne Befund |
| ASCII, Zeilenenden, SQL*Plus-Regeln für alle Skripte unter `install/` | in Ordnung |
| Blockbilanz `KA_LADEN` und Teil 96 (BEGIN/CASE/END, IF, LOOP, Klammern) | ausgeglichen |
| Java-Engine im Container: 29 Dateien (Dokumente, Fehlerfälle, TGA) mit und ohne Dateiname analysiert | Unterschiede bei Format oder Status nur D03 (CSV → TXT) und F09 (FEHLER → TXT); F03, F04, F13 nur im Status (Warnung zur Endung), Attribute gleich |
| Java-Engine: Einzelbild 1 von F10 und F16 | F10 liefert ein JPEG (320×240), F16 FEHLER ORA-20704 |

Nach dem Umbau erneut: Spezifikation und Rumpf ohne Befund, Blockbilanz ausgeglichen, ASCII.

Nicht im Container möglich: Übersetzen und Laufen in der Datenbank.

## In der Datenbank

**1. Installation** – als SYS (legt ORD_DEMO neu an):

```
sqlplus sys@pdborcl as sysdba
@install/install.sql
```

**2. Archiv laden** – als ORD_DEMO:

```
sqlplus ord_demo@pdborcl
@install/laden.sql
```

**3. Selbsttest** – als ORD_DEMO (Teile 91–96):

```
@install/selbsttest.sql
```

Ergebnis (zweiter Lauf, 20.12.2026, 16:31): bestanden.

| Prüfung | Ergebnis |
|---|---|
| Laden | 92 Medien in 2,2 s; je Art: Bild 45 + 6 FEHLER, Ton 18 + 2, Film 7 + 1, Dokument 12 + 1; Status und Meldungen genau wie erwartet (Tabelle oben) |
| Dubletten | F03 → B04, F04 → A03, F13 → B41, F14 → B01, Prüfsumme jeweils gleich |
| Standbilder | 7 (V01–V06, F10), Größe wie der Film |
| `KA_ROH_VERGLEICH` | drei Abweichungen, alle über den Dateinamen erklärt: D03 (CSV → TXT), F09 (FEHLER → TXT) und **B35** – eine PNM-Datei heißt mit Endung `.pnm` PNMF, ohne Endung erkennt ORDX sie am Inhalt als PPMF. B35 fehlte in der Vorprüfung, die nur Dokumente, Fehlerfälle und TGA umfasste; Teil 96 prüft deshalb nicht gegen eine feste Liste, sondern rechnet jede Abweichung mit und ohne Dateinamen nach |
| Ladeprotokoll | alle Schritte je Medium; ORA-22288 nicht aufgetreten |
| Platz | 132,7 MB in `ORD_DEMO_DATA`, davon `KA_ROH` 56,6 MB |
| Teil 96 | 29/29 in 0,7 s |

Nach dem Lauf nur Kosmetik: Zeitangaben unter einer Sekunde mit führender Null (Teil 96 schrieb „(,7 s)“).
