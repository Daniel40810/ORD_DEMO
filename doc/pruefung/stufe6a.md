# Stufe 6a – SQL/MM Still Image (ORDX 0.6.0, Paket ORDX_SI)

Stand 21.12.2026. Plan: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 6“ (Entscheidungen 1–12, alle Variante A, mit den Festlegungen beim Bau).

> **Gebaut, außerhalb der Datenbank geprüft:** ORDX 0.6.0 – `MerkmalFaelle` 75/75, Merkmallauf 52 Medien und 2704 Vergleiche ohne Fehler; Prüflauf 134/134, Probenlauf 60/60, Rezeptlauf 12 Rezepte und 52 Vorschaubilder (Sollwerte aus Stufe 5 unverändert); `WerkstattFaelle` 230/230, `BildFaelle` 36/36, `ErkennungsFaelle` 43/43, `MedienFaelle` 33/33, `StrukturFaelle` 14/14. `21_ordx_java.sql` neu erzeugt: 98 Quellen.
> **In der Datenbank (21.12.2026, PDBORCL), erster Lauf:** `stufe6_aktualisieren.sql` um 17:53 ohne Übersetzungsfehler – 98 Java-Quellen und alle Objekte gültig, „ORDX jetzt: 0.6.0 (Teilstufe 6a, Java 0.6.0)“, 92 Medien unverändert. Selbsttest: Teile 91–99 mit 823 Tests und 0 Fehlern; Teil 100 mit 47 OK, 5 FEHLER, 1 INFO.
> - Ein Fehler, weil `media/merkmale.json` fehlte (der Prüflauf der Engine war noch nicht gelaufen); damit fielen auch die Bereiche MERKMAL, SCORE, SUCHE und SQL aus.
> - Vier Fehler im Bereich BILD mit einer Ursache: `merkmalstext` schrieb gespeicherte Werte unter 1 ohne führende Null („.4643“), die Engine mit („0.4643“). Die Merkmale selbst und die Scores waren gleich, nur der Text nicht. Behoben in `28e_ordx_si.sql` (Funktion `zahl_text`).
> **Zweiter Lauf (18:05) ohne Fehler:** Selbsttest 91–100 mit 954 Tests, 0 Fehlern; **Teil 100: 131 Tests, 131 OK (15,6 s)**. Alle 52 Medien haben in der OJVM Stelle für Stelle dieselben Merkmale wie außerhalb (Java 21), alle 312 Vergleiche und die sechs Trefferlisten sind gleich. Ein Bild messen dauert 0 bis 150 ms (mit Dekodieren), ein Vergleich etwa 20 ms.
> **Damit ist 6a abgeschlossen.**

## Was 6a liefert

| Teil | Inhalt |
|---|---|
| Engine 0.6.0, Paket `merkmal` | vier Merkmale je Bild (`Merkmalsrechner`), Vergleich zweier Bilder (`Aehnlichkeit`), Textform (`Merkmale`); 98 Quellen in der Datenbank statt 93 |
| `ORDX_FORMAT.merkmale` | Merkmale und Kenndaten eines Bildes als JSON (ORDSource, BLOB, BFILE); wirft nie |
| `ORDX_FORMAT.aehnlichkeit` | vergleicht zwei Merkmale in Textform: „Farbe;Histogramm;Position;Textur“ |
| `ORDX_SI` | alle 32 Funktionen und 7 Prozeduren `SI_…` von ORDSYS, dazu je Methode der sieben SI-Typen ein Gegenstück; eigene: `merkmalsbild`, `merkmalstext`, `vergleichen`, `si_retain_features_nr` |
| `ORDX_VORLAGE` (intern), drei Objekttabellen `ORDX_VORLAGE_…` | Vorlagen für die Merkmalstypen, siehe unten |
| Merkmallauf (Teil von Run, F6) | rechnet das ganze Archiv außerhalb der Datenbank und schreibt die Sollwerte nach `media/merkmale.json`; Protokoll [stufe6_merkmale.txt](stufe6_merkmale.txt) |
| Selbsttest Teil 100 | prüft Merkmale, Scores, `SI_StillImage`, Regeln und Umfang |

## Namen

`SI_ScoreByAvgClr` heißt `ordx_si.si_score_by_avg_clr`; Unterstriche weg, und es ist Oracles Name. Die Reihenfolge der Angaben ist die von Oracle (bei Thumbnails also Höhe vor Breite). Methoden bekommen das Objekt als erste Angabe:

| Oracle | ORDX |
|---|---|
| `SI_StillImage(inhalt)`, `SI_MkStillImage1(inhalt)` | `si_still_image(inhalt)`, `si_mk_still_image1(inhalt)` |
| `bild.SI_InitFeatures()` | `si_init_features(bild)` |
| `SI_AverageColor(bild)`, `SI_FindAvgClr(bild)` | `si_average_color(bild)`, `si_find_avg_clr(bild)` |
| `farbe.SI_Score(bild)`, `SI_ScoreByAvgClr(farbe, bild)` | `si_score(farbe, bild)`, `si_score_by_avg_clr(farbe, bild)` |
| `liste.SI_SetFeature(textur, 0.5)` | `si_set_feature(liste, textur, 0.5)` |

## Die Merkmale

Wie Oracle gerechnet hat, steht nirgends und ist mit der Bibliothek verschwunden. Die Regeln hier sind eigene; **die Zahlen sind mit denen eines alten Oracle nicht vergleichbar**, die Bedeutung (0 = gleich, 100 = völlig verschieden) ist dieselbe.

- **Stichprobe:** Jedes Bild wird zuerst auf höchstens 100 Pixel Kante gemittelt (exakte Flächenmittel, Alpha als Gewicht).
- **Durchschnittsfarbe:** Mittel je Kanal über das ganze Bild.
- **Histogramm:** 100 feste Farbfelder (4 Stufen Rot, je 5 Grün und Blau); je belegtem Feld die mittlere Farbe und ihr Anteil, der größte zuerst, zusammen genau 100 Prozent.
- **Farbe nach Position:** 3 × 3 Felder, je Feld die häufigste Farbe, zeilenweise von oben links.
- **Textur** (nach Tamura, auf der Helligkeit): Grobheit, Kontrast, Gerichtetheit (je 0 bis 100), Hauptrichtung der Linien (0 bis unter 180 Grad), Anteil der Kantenpunkte (0 bis 100).

Alle Werte haben höchstens vier Nachkommastellen und stehen genau so in den Objekten. Gerechnet wird ganzzahlig oder mit `strictfp`; die OJVM muss auf dieselben Stellen kommen, und Teil 100 prüft das für alle 52 Bilder.

## Die Scores

| Merkmal | Score |
|---|---|
| Farbe | Abstand im RGB-Würfel, Schwarz zu Weiß = 100 |
| Histogramm | Farbtransport: wie viel Farbe müsste wie weit verschoben werden, damit aus dem einen Bild das andere wird |
| Position | mittlerer Farbabstand der neun Felder |
| Textur | Mittel der fünf Unterschiede; die Richtung zählt nur so weit, wie beide Bilder gerichtet sind |
| Merkmalsliste | gewogenes Mittel der Merkmale mit Gewicht über 0 |

**Teil eines Histogramms:** Ein selbst gebautes Histogramm mit weniger als 100 Prozent lässt den Rest offen. „30 Prozent dieses Blau“ hat den Score 0 bei jedem Bild, das mindestens 30 Prozent davon hat. Über 100 Prozent zusammen wird auf 100 verkleinert.

**Wie gut es trifft** (Küstenarchiv, 45 Bilder und 7 Standbilder; Anteil der fünf ähnlichsten mit derselben Eigenschaft):

| | Farbe | Histogramm | Position | Textur | alle vier | Zufall |
|---|---:|---:|---:|---:|---:|---:|
| gleiche Tageszeit | 76 % | 80 % | 71 % | 46 % | 78 % | 28 % |
| gleiches Motiv | 18 % | 22 % | 25 % | 23 % | 22 % | 15 % |

Die Merkmale finden also Licht und Stimmung, **nicht das Motiv**: Ein Leuchtturm am Morgen ähnelt einem Hafen am Morgen mehr als demselben Leuchtturm bei Nacht. Dafür erkennen sie Fassungen desselben Bildes sicher: halbe Größe, Vorschaubild, starke Kompression und Spiegelung stehen bei allen 42 Bildern auf Platz 1 (Graustufen bei 26, Gamma 1,4 bei 17).

## Regeln

- **Ohne Wert:** Der Score ist NULL, wenn Bild, Merkmal oder Inhalt fehlt oder ORDX das Format nicht liest. In einer Merkmalsliste zählt so ein Merkmal nicht mit; bleibt keines übrig, ist auch ihr Score NULL.
- **Fehlende Objekte:** Abfragen und Scores mit NULL liefern NULL, die Prozeduren für Histogramm und Merkmalsliste tun mit einem NULL-Objekt nichts (so verhalten sich auch die Reste der ORDSYS-Funktionen, Inventar Teil D). Wer ein Objekt anlegt oder ändert und etwas weglässt, bekommt ORA-20707.
- **Gewichte** sind Zahlen ab 0; ein Merkmal NULL bekommt immer das Gewicht 0.
- **Farben** je Kanal 0 bis 255, **Anteile** 0 bis 100, höchstens 100 Farben im Histogramm.
- **Gespeicherte Merkmale:** Mit `retainFeatures_SI = 1` gelten die Merkmale im Objekt, auch wenn der Inhalt fehlt; sonst wird bei jedem Vergleich neu gerechnet. `si_set_content` und `si_change_format` rechnen gespeicherte Merkmale neu.
- **Format:** Mit angegebenem Format muss der Inhalt dazu passen. `ora_si_mk_still_image` nimmt auch Formate, die ORDX nicht liest (z. B. FPIX); dann gelten die angegebene Höhe und Breite, und das Bild hat keine Merkmale.
- **`merkmalsbild`** liefert ein `SI_StillImage` mit Kenndaten und Merkmalen, aber ohne Inhalt. So kommt es in 6b nach `KA_BILD.STILLIMAGE`, denn das Bild steht schon daneben.

## Vorlagen statt Konstruktoren

Das Inventar ([43_inventar_stufe6.sql](../../install/00_pruefung/43_inventar_stufe6.sql)) hat gezeigt: `SI_AverageColor`, `SI_ColorHistogram` und `SI_FeatureList` lassen sich auf 21c mit keinem Konstruktor mehr anlegen. Oracle hatte eigene Konstruktoren mit denselben Angaben geschrieben; sie verdecken den eingebauten und werfen nur noch. Ein `INSERT` in eine Objekttabelle ruft dagegen keinen Konstruktor. Deshalb liegt je Typ eine Zeile in einer Objekttabelle von ORDX (`24a_ordx_vorlage.sql`); `ORDX_VORLAGE` liest sie einmal je Sitzung, und `ORDX_SI` setzt in der Kopie die Attribute.

Im selben Inventar brach `JSON_VALUE … RETURNING` mit einem SI-Typ mit ORA-00600 [kope2_readstr232] ab. ORDX benutzt diesen Weg nicht.

## Prüfung in der Datenbank

Teil 100 (neu, als ORD_DEMO):

| Bereich | prüft |
|---|---|
| ENGINE | 0.6.x, Teilstufe ab 6a, Java = PL/SQL |
| MERKMAL | 52 Medien: alle vier Merkmale Stelle für Stelle wie außerhalb |
| SCORE | sechs Suchbilder gegen das ganze Archiv (312 Vergleiche), die fünf ähnlichsten, die Funktionen und Konstruktoren des Standards |
| BILD | anlegen, lesen, Inhalt tauschen, Format wandeln, Merkmale speichern und löschen, Thumbnails |
| SUCHE | Farbe, Teil eines Histogramms und Merkmalsliste als Vorgabe, von Hand nachgerechnet |
| SQL | Scores in Abfragen, `SI_StillImage` in `KA_BILD` schreiben, lesen, als Zeilen, sortieren (wird zurückgerollt; ohne geladenes Archiv eine INFO-Zeile) |
| LEER, FEHLER | NULL-Regeln und 22 ungültige Aufrufe |
| KATALOG | `SI_VALUES`; `SI_IMAGE_FORMAT_FEATURES`: 48 von 68 Paaren, ohne Ersatz CALS, FPIX, PCXF, PICT, RPIX |
| UMFANG | 39 von 39 Funktionen und Prozeduren, alle Methoden der sieben Typen |

Die Teile 95 und 98 lassen jetzt auch die Version 0.6.x zu, sonst sind die alten Teile unverändert.

## Einspielen und prüfen

1. NetBeans, `ORDX_Engine`: **Clean and Build**, dann **Run** (F6) – vier Läufe; der letzte, der Merkmallauf, schreibt `media/merkmale.json` (52 Medien, 2704 Vergleiche, 0 Fehler).
2. Alle Verbindungen von ORD_DEMO trennen, als SYS: `@install/stufe6_aktualisieren.sql` – erwartet 98 Java-Quellen und alle Objekte gültig, „ORDX jetzt: 0.6.0 (Teilstufe 6a, Java 0.6.0)“, 92 Medien vorher und nachher.
3. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe6a_selbsttest.txt`) – Teile 91–100 ohne Fehler. Der erste Lauf dauert länger, bis die OJVM den neuen Code übersetzt hat.

ORD_Studio 0.11.0 läuft mit ORDX 0.6.0 weiter, erwartet aber 0.5.2: Umgebungscheck und Statuszeile zeigen Gelb. Der Nachtrag 0.11.1 kommt mit 6b ([stufe6b.md](stufe6b.md)).

## Dateien

| Datei | Änderung |
|---|---|
| `java/ORDX_Engine/src/com/dan/ordx/merkmal/` (5 Klassen), `werkzeug/Merkmallauf.java`, `test/…/MerkmalFaelle.java` | neu |
| `java/ORDX_Engine/…/Meldung`, `Version`, `bearbeitung/Rasterbild`, `bearbeitung/Werkstatt`, `db/OrdxDb`, `werkzeug/Prueflauf` | ORDX-0701, 0.6.0, Einstiege für die Datenbank, Merkmallauf bei Run |
| `install/20_ordx/24a_ordx_vorlage.sql` | neu |
| `install/20_ordx/28e_ordx_si.sql` | vollständig |
| `install/20_ordx/20_…`, `21_…` (erzeugt), `22_…`, `26_…`, `29_…` | 0.6.0, Aufrufe der Engine, `merkmale`, `aehnlichkeit` |
| `install/stufe6_aktualisieren.sql` | neu; `stufe5_aktualisieren.sql` und `stufe4d_aktualisieren.sql` weisen nur noch dorthin |
| `install/install.sql`, `selbsttest.sql`, `ordx_aktualisieren.sql`, `ableiten.sql`, `30_ord_demo/31a_…` | Stand 6a, Teil 100, Verweise |
| `install/90_pruefung/100_selbsttest_stufe6a.sql` | neu; `95_…`, `98_…`: Version 0.6.x |
| `install/00_pruefung/43_inventar_stufe6.sql` | neu (Inventar) |
