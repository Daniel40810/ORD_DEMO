# Stufe 5c – Ableitungsbaum im Küstenarchiv (ORDX 0.5.2, KA_LADEN und KA_ABLEITEN 5c)

Stand 21.12.2026. Plan: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 5“ (Entscheidungen 12 und 13) und „Stufe 5c“ (Entscheidungen 1–12, alle Variante A, mit den Festlegungen beim Bau).

> **Gebaut, außerhalb der Datenbank geprüft:** ORDX 0.5.2 mit dem Rezeptlauf – 12 Rezepte und 52 Vorschaubilder ohne Fehler; Prüflauf 134/134, Probenlauf 60/60 (Sollwerte unverändert), `WerkstattFaelle` 230/230, `BildFaelle` 36/36, `ErkennungsFaelle` 43/43, `MedienFaelle` 33/33, `StrukturFaelle` 14/14. `21_ordx_java.sql` neu erzeugt: 93 Quellen wie bisher, geändert ist nur `Version`.
> **In der Datenbank (21.12.2026, PDBORCL):** im ersten Lauf ohne Übersetzungsfehler eingespielt – 93 Java-Quellen und alle Objekte gültig, ORDX 0.5.2 (Java 0.5.2), `KA_LADEN` und `KA_ABLEITEN` 5c, 92 Medien unverändert. `ableiten.sql`: 52 Vorschaubilder und 12 Demo-Ableitungen, 0 Fehler, 31,7 s (erster Lauf, die OJVM übersetzt dabei); ohne Vorschau nur die sieben Fehlerfälle. Selbsttest 91–99: 823 Tests, 816 OK, 0 FEHLER, 7 INFO; **Teil 99 45/45** in 1,0 s, Teil 98 155 OK und 1 INFO in 17,3 s (vorher 76,4 s).
> **Damit ist Stufe 5 abgeschlossen.** Alle 52 Vorschaubilder und die JPEG-Ergebnisse der Rezepte sind Byte für Byte gleich mit Java 21 außerhalb der Datenbank; GIF, PNG und TIFF gleichen sich in den Pixeln.

## Was 5c liefert

**Datenbank, ORD_DEMO:**

| Objekt | Inhalt |
|---|---|
| Tabelle `KA_ABLEITUNG` (`31a_ka_ableitung.sql`) | eine Zeile je abgeleitetem Bild: Eltern, Art (VORSCHAU, STANDBILD, VARIANTE, WASSERZEICHEN), Herkunft (LADER, DEMO, EIGEN), Befehl oder Wasserzeichen, Hinweise, ORDX-Version, Dauer, SHA-256 von Ergebnis, Eltern und Wasserzeichenbild |
| Sicht `KA_ABLEITUNGSBAUM` | je Medium das Original (EBENE 0) und darunter der Baum, `ORDER BY folge`; mit Rechenweg, Kenndaten und `AKTUELL` |
| Paket `KA_ABLEITEN` (`33a_ka_ableiten.sql`) | `ableiten`, `wasserzeichen_text`, `wasserzeichen_bild`, `erneuern`, `entfernen`, `inhalt`, `nachholen`; für den Lader `vorschau_anlegen`, `lader_leeren`, `lader_aufraeumen`, `demo_medien`, `demo` |
| Paket `KA_LADEN` 5c | Schritt VORSCHAU je Bild und Film, Schritt ABLEITEN nach dem letzten Medium; eine ID je hinzugefügtem Medium; Kennungsspalte der Ausgabe mit 9 Stellen |
| Trigger `KA_ABLEITUNG_BI`, Sequenz `KA_ABLEITUNG_SEQ` | ID wie bei den anderen Tabellen |

**ORDX 0.5.2:** `ordx_fehler.status(NULL)` liefert NULL, `pruefen(NULL)` ist ORA-20707; die comments-Methoden melden eine fehlende Menge, Position oder einen fehlenden Text als ORA-20707 statt mit Fehlern von `DBMS_LOB`.

**Engine:** `Rezeptlauf` (Teil von Run, F6) liest `java/ORDX_Engine/rezepte/demo_ableitungen.json`, rechnet die Demo-Ableitungen und alle Vorschaubilder und schreibt Rezepte und Sollwerte nach `media/ableitungen.json`; Protokoll [stufe5_rezepte.txt](stufe5_rezepte.txt).

## Demo-Ableitungen

| Rezept | Medium | aus | Rechenweg | Ergebnis |
|---|---|---|---|---|
| R01 Webfassung | B01 | Original | `maxScale=640 640` | JFIF 640×360 |
| R02 Webfassung mit Schriftzug | B01 | R01 | Text „Küstenarchiv © 2026“, unten rechts | JFIF 640×360 |
| R03 Kleines GIF | B01 | R02 | `fileFormat=GIFF maxScale=320 320` | GIFF 320×180 |
| R04 Graustufen | B01 | Original | `contentFormat=8BITGRAYSCALE` | JFIF 1280×720 |
| R05 Graustufen mit mehr Kontrast | B01 | R04 | `contrast=30 215` | JFIF 1280×720 |
| R06 Ausschnitt | B17 | Original | `cut=620 380 1000 620` | JFIF 1000×620 |
| R07 Ausschnitt, geschärft | B17 | R06 | `sharpen=1 1.5` | JFIF 1000×620 |
| R08 Mit Möwe als Wasserzeichen | B23 | Original | Bild B41, oben rechts, 240 Pixel breit | JFIF 1280×720 |
| R09 Sturmnacht, aufgehellt | B06 | Original | `fileFormat=JFIF gamma=1.8` | JFIF 800×600 |
| R10 Palettenbild | B24 | Original | `maxScale=480 480 contentFormat=8BITLUTRGB` | PNGF 480×270 |
| R11 Schwarzweiß als TIFF | B37 | Original | `fileFormat=TIFF contentFormat=1BITMONOCHROME compressionFormat=LZW` | TIFF 1024×768 |
| R12 Titelbild | V01 | Standbild | Text „Leuchtfeuer Westerheversand“, unten Mitte | JFIF 640×360 |

Ein Rezept ändern: in `rezepte/demo_ableitungen.json`, dann `ORDX_Engine` Run (F6), dann `@install/ableiten.sql` oder ein Ladelauf.

## Regeln

- **Vorschau:** höchstens 160 Pixel Kante, kleinere Bilder werden nicht vergrößert; JPEG, bei Transparenz (die Werkstatt meldet dann ORDX-0612) PNG mit Alphakanal. Im Archiv hat kein Medium Transparenz; Teil 99 prüft den Fall mit einer hinzugefügten Kopie von P06. Filme bekommen die Vorschau aus dem Standbild.
- **Aktuell** ist eine Ableitung, wenn ihr Inhalt da ist, die SHA-256 der Eltern und des Wasserzeichenbilds noch stimmen und auch die Eltern aktuell sind. `ka_ableiten.erneuern` rechnet veraltete neu, Eltern vor Kindern.
- **Neu laden:** Vorschau, Standbild und Demo behalten ihre `ABLEITUNG_ID` und werden darin neu gerechnet; eigene Ableitungen bleiben stehen. Ist ein Medium nach dem Neuladen nicht mehr lesbar, verschwinden Vorschau und Standbild – hängen eigene Ableitungen daran, bleibt die Zeile ohne Inhalt (`PRUEFSUMME` NULL, nicht aktuell).
- **Fehler:** Eine fehlende Vorschau ist eine Warnung des Mediums, eine fehlende Demo-Ableitung eine Warnung im Protokoll (Schritt ABLEITEN). ORA-20810 Medium fehlt, 20811 kein lesbares Bild, 20812 Ableitung fehlt oder gehört zu einem anderen Medium, 20813 Angabe fehlt, 20814 `media/ableitungen.json` nicht lesbar, 20815 Rezept nicht rechenbar, 20816 Vorschau und Standbild lassen sich nicht einzeln entfernen, 20817 Wasserzeichenbild fehlt; Fehler der Werkstatt kommen als ORA-207xx durch.
- **LOB-Muster** wie in `KA_LADEN`: Zeile mit `EMPTY_BLOB()`, `SELECT … FOR UPDATE`, `DBMS_LOB.COPY`; ein temporärer BLOB liegt nie in einem Objekt.

## Prüfung in der Datenbank

| Teil | geändert |
|---|---|
| 96 | akzeptiert die Schritte VORSCHAU und ABLEITEN (vor 5c geladene Medien haben sie nicht) |
| 97 | Stand 5c, Schritt VORSCHAU beim Hinzufügen, genau eine ID aus `KA_MEDIUM_SEQ`, Ableitungen gehen beim Entfernen mit; ein Test mehr (23) |
| 99 (neu) | SCHEMA, SOLL, VORSCHAU (52 gegen die Sollwerte), STANDBILD, DEMO (12 Rezepte), BAUM, REGELN (die Tabelle weist falsche Zeilen ab), EIGEN (Kette aus drei Ableitungen, veraltet, erneuern, entfernen; Vorschau bei Transparenz), FEHLER, LADEN (B41 und B06 neu laden), AUFRAEUMEN |

Teil 99 fügt zwei Testmedien hinzu und lädt B41 und B06 neu; er räumt Medien, Läufe und Ableitungen wieder weg.

## Einspielen und prüfen

1. NetBeans, `ORDX_Engine`: **Clean and Build**, dann **Run** (F6) – Prüflauf 134/134, Probenlauf 60/60, Rezeptlauf 12 Rezepte und 52 Vorschaubilder; schreibt `media/bearbeitung.json` und `media/ableitungen.json`.
2. Alle Verbindungen von ORD_DEMO trennen, als SYS: `@install/stufe5_aktualisieren.sql` – erwartet 93 Java-Quellen und alle Objekte gültig, „ORDX jetzt: 0.5.2 (Teilstufe 5c, Java 0.5.2)“, „KA_LADEN Stand 5c, KA_ABLEITEN Stand 5c, 0 Ableitungen“, 92 Medien.
3. Als ORD_DEMO: `@install/ableiten.sql` – erwartet 52 Vorschaubilder, 12 Demo-Ableitungen, 0 Fehler; ohne Vorschau bleiben nur die sieben Fehlerfälle F01, F02, F05, F06, F11, F12 und F16.
4. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe5c_selbsttest.txt`) – Teile 91–99 ohne Fehler.
5. NetBeans, `ORD_Studio`: **Clean and Build** (holt die Engine 0.5.2) – Studio 0.9.1; ältere Fassungen starten mit `KA_LADEN` 5c keine Läufe.

Ein voller Ladelauf (`@install/laden.sql`) ist nicht nötig, geht aber auch und legt alle Ableitungen selbst an. Danach steht im Umgebungscheck des Studios auch der letzte Ladelauf auf ORDX 0.5.2.

## Dateien

| Datei | Änderung |
|---|---|
| `install/30_ord_demo/31a_ka_ableitung.sql`, `33a_ka_ableiten.sql` | neu |
| `install/30_ord_demo/31_tabellen.sql`, `32_trigger.sql`, `33_sichten.sql`, `34_ka_laden.sql` | Schritte, Trigger, Baum, KA_LADEN 5c |
| `install/20_ordx/20_ordx_info.sql`, `21_ordx_java.sql` (erzeugt), `23_ordx_fehler.sql`, `28a_ordx_kommentar.sql` | 0.5.2/5c, NULL-Angaben |
| `install/ableiten.sql` | neu: Ableitungen für ein geladenes Archiv nachholen |
| `install/stufe5_aktualisieren.sql`, `install.sql`, `laden.sql`, `selbsttest.sql`, `90_pruefung/90_install_pruefen.sql` | Stand 5c, 11 Tabellen, Übersetzungsfehler im Protokoll |
| `install/stufe4d_aktualisieren.sql` | abgelöst: weist nur noch auf `stufe5_aktualisieren.sql`, das die Spalten aus 4d mitbringt |
| `install/90_pruefung/96_…`, `97_…`, `99_selbsttest_stufe5c.sql` | angepasst bzw. neu |
| `java/ORDX_Engine/rezepte/demo_ableitungen.json`, `…/werkzeug/Rezeptlauf.java` | neu |
| `java/ORDX_Engine/…/Version.java`, `werkzeug/Prueflauf.java` | 0.5.2/5c, Rezeptlauf bei Run |
