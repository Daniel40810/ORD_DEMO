# Stufe 6b – Ähnlichkeit im Küstenarchiv (KA_AEHNLICH, KA_LADEN 6b)

Stand 21.12.2026. Plan: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 6“ (Entscheidungen 7 bis 11, alle Variante A, mit den Festlegungen beim Bau).

> **Abgeschlossen am 21.12.2026.** Im ersten Lauf eingespielt, alle Objekte gültig, 92 Medien vorher und nachher. Merkmale: 52 gerechnet, 0 Fehler, 2,4 s. Selbsttest 91–101: 988 Tests, 0 Fehler, Teil 101 34/34. ORDX bleibt 0.6.0 (Teilstufe 6a), an der Engine ändert 6b nichts.

## Was 6b liefert

| Objekt | Inhalt |
|---|---|
| `KA_BILD.STILLIMAGE`, neu `KA_VIDEO.STILLIMAGE` | Merkmale und Kenndaten als `SI_StillImage`, ohne Kopie des Bildes; bei Filmen aus dem Standbild |
| Tabelle `KA_MERKMAL` (`31b_ka_merkmal.sql`) | je Medium: Quelle (BILD, STANDBILD), SHA-256 des Bildes beim Rechnen, ORDX-Version, Dauer, Benutzer, Zeitpunkt |
| Sicht `KA_BILDMERKMALE` | Durchschnittsfarbe, Zahl der Farben, Hauptfarbe mit Anteil, die fünf Texturwerte, Merkmale als Text, `AKTUELL` |
| Paket `KA_AEHNLICH` (`33b_ka_aehnlich.sql`) | Suche, Farben und Paletten, Merkmale rechnen |
| Paket `KA_LADEN` 6b | Schritt MERKMALE je Bild und Film, nach VORSCHAU |
| `install/merkmale.sql` | füllt ein schon geladenes Archiv und zeigt eine Übersicht |

## Suchen

| Aufruf (in `SELECT … FROM TABLE(…)`) | findet |
|---|---|
| `ka_aehnlich.zu_medium('B01')` | was B01 ähnlich ist, alle vier Merkmale gleich gewichtet |
| `ka_aehnlich.zu_medium('B01', p_farbe => 2, p_textur => 0)` | dasselbe mit anderen Gewichten (Zahlen ab 0) |
| `ka_aehnlich.zu_medium('V01', p_sammlung => 'LEUCHTTURM', p_anzahl => 5)` | nur in einer Sammlung, höchstens fünf |
| `ka_aehnlich.zu_bild(blob)` | was einem fremden Bild ähnlich ist (alle 12 Bildformate) |
| `ka_aehnlich.zu_farbe('6484B1')` | im Mittel diese Farbe |
| `ka_aehnlich.zu_farbe('6484B1', 20)` | mindestens 20 Prozent von dieser Farbe: Score 0 |
| `ka_aehnlich.zu_merkmalen(text)` | nach Merkmalen in Textform, Teile dürfen fehlen |
| `ka_aehnlich.farben('B01')` | das Histogramm als Zeilen, mit dem Namen der nächsten Farbe aus COLOR_ADMIN |
| `ka_aehnlich.paletten('B01')` | die Paletten von COLOR_ADMIN, die beste zuerst |

Spalten der Suche: `RANG`, `MEDIUM_ID`, `KENNUNG`, `ART`, `TITEL`, `SAMMLUNG`, `SCORE`, die Einzelscores `FARBE`, `HISTOGRAMM`, `POSITION`, `TEXTUR` und `AKTUELL`.

## Regeln

- **Score:** 0 = gleich, 100 = völlig verschieden; gewogenes Mittel der Einzelscores, auf vier Stellen. Gespeichert wird keiner, jede Suche rechnet neu.
- **Nicht dabei:** Medien ohne Merkmale (Ton, Dokumente, die Fehlerfälle) und das gesuchte Medium selbst; eine Dublette steht mit Score 0 im Ergebnis.
- **Motiv:** Die Merkmale erkennen nicht, was auf dem Bild zu sehen ist (siehe [stufe6a.md](stufe6a.md)). Dafür grenzt `p_sammlung` ein.
- **Aktuell** sind Merkmale, wenn das Bild dieselbe SHA-256 hat wie beim Rechnen und ORDX dieselbe erste und zweite Stelle. `ka_aehnlich.nachholen` rechnet, was fehlt oder veraltet ist, `ka_aehnlich.rechnen('B01')` ein einzelnes.
- **Beim Laden** ist ein Fehler im Schritt MERKMALE eine Warnung; das Medium bleibt ANALYSIERT.
- **Paletten:** Deckung ist der Abstand jeder Bildfarbe zur nächsten Palettenfarbe, nach Anteil gewogen. Nutzung ist der Abstand jeder Palettenfarbe zur nächsten Bildfarbe ab 1 Prozent Anteil. Der Score ist das Mittel aus beiden.
- **COLOR_ADMIN** wird nur gelesen und darf fehlen: Dann sind Farbnamen NULL, `paletten` meldet ORA-20825, `mit_color_admin` liefert 0.
- **Fehler:** ORA-20820 Medium fehlt, 20821 Medium ohne Merkmale oder Bild, 20822 Gewicht, 20823 Farbe, 20824 Anteil oder Anzahl, 20825 COLOR_ADMIN; Fehler von ORDX kommen als ORA-207xx durch.

## Prüfung in der Datenbank

Teil 101 (neu, als ORD_DEMO): SCHEMA, MERKMAL (52 Medien gegen `media/merkmale.json`, ohne Inhalt, aktuell, veraltet nach geänderter Prüfsumme), SUCHE (sechs Suchbilder gegen die Trefferlisten von außerhalb, Gewichte, Sammlung, Anzahl, fremdes Bild, Farbe), FARBEN, PALETTE (in SQL nachgerechnet), FEHLER (11 ungültige Aufrufe).

| Teil | geändert |
|---|---|
| 96 | lässt den Schritt MERKMALE zu |
| 97 | `KA_LADEN` Stand 6b, Schritt MERKMALE beim Hinzufügen |
| 99 | Schritt MERKMALE beim Neuladen von B41 und B06 |

## Ergebnis in PDBORCL (21.12.2026)

| Prüfung | Ergebnis |
|---|---|
| `stufe6b_aktualisieren.sql` | alle Objekte gültig; KA_LADEN 6b, KA_ABLEITEN 5c, KA_AEHNLICH 6b |
| `merkmale.sql` | 52 gerechnet (45 Bilder, 7 Filme aus dem Standbild), 0 Fehler, 2,4 s; ohne Merkmale nur F01, F02, F05, F06, F11, F12, F16 |
| Teil 101 | 34/34 in 1,3 s; alle 52 Merkmale gleich denen außerhalb der Datenbank, alle sechs Trefferlisten gleich |
| Teile 91–100 | 954 Tests, 0 Fehler; 96, 97 und 99 mit dem Schritt MERKMALE |
| Dauer einer Suche | 34 bis 81 ms über 52 Medien; alle 12 Paletten zu einem Bild 16 ms |

Aufgefallen, kein Fehler von 6b:

- **Farbnamen:** `farbname` nimmt die nächste von allen benannten Farben in COLOR_ADMIN. Darunter sind auch Arbeitsnamen wie `Hallo_7`, `Test_3` und `ATOMMODEL Metalle`; sie stehen deshalb bei 20 von 52 Durchschnittsfarben.
- **Paletten:** Im Mittel je Sammlung gewinnt überall `Urban_Classes`: Die Palette hat zehn gedämpfte Farben, und die liegen dem Archiv am nächsten. Unterschiede zeigt erst die Liste je Bild.

## Einspielen und prüfen

1. Alle Verbindungen von ORD_DEMO trennen, als SYS: `@install/stufe6b_aktualisieren.sql` – erwartet alle Objekte gültig, „KA_LADEN Stand 6b, KA_ABLEITEN Stand 5c, KA_AEHNLICH Stand 6b“, 92 Medien vorher und nachher. ORDX und Java bleiben unberührt.
2. Als ORD_DEMO: `@install/merkmale.sql` – erwartet 52 gerechnet, 0 Fehler; ohne Merkmale bleiben nur die sieben Fehlerfälle F01, F02, F05, F06, F11, F12 und F16.
3. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe6b_selbsttest.txt`) – Teile 91–101 ohne Fehler.
4. NetBeans, `ORD_Studio`: **Clean and Build** (holt die Engine 0.6.0) – Studio 0.11.1 erwartet ORDX 0.6.0 und kennt den Schritt MERKMALE.

Ein voller Ladelauf (`@install/laden.sql`) ist nicht nötig, geht aber auch und rechnet die Merkmale selbst.

## Dateien

| Datei | Änderung |
|---|---|
| `install/30_ord_demo/31b_ka_merkmal.sql`, `33b_ka_aehnlich.sql` | neu |
| `install/30_ord_demo/33_sichten.sql`, `34_ka_laden.sql` | `KA_BILDMERKMALE`, Schritt MERKMALE, Stand 6b |
| `install/stufe6b_aktualisieren.sql`, `install/merkmale.sql` | neu |
| `install/stufe6_aktualisieren.sql`, `install.sql`, `laden.sql`, `selbsttest.sql`, `90_pruefung/90_install_pruefen.sql` | Stand 6b, 12 Tabellen, Teil 101 |
| `install/90_pruefung/101_selbsttest_stufe6b.sql` | neu; `96_…`, `97_…`, `99_…` angepasst |
