# Stufe 8 – Inventar: JSON-Typ, Migration, Abhängigkeit von ORDSYS

Stand 22.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 8“ (Entscheidungen 1–12, alle Variante A).

> **Inventar** `install/00_pruefung/48_inventar_stufe8.sql` als SYS, Lauf 22.12.2026 16:25 – [stufe8_inventar.txt](stufe8_inventar.txt). Teile A, B2 bis F3 vollständig, keine Testobjekte übrig. Zwei Lücken: B1 brach beim ersten `INSERT` mit ORA-00600 ab (Befund unten), und der Vergleich „Archiv vorher/nachher“ scheiterte an einem Fehler des Skripts (ORA-00937, inzwischen berichtigt). Dass das Archiv unberührt ist, steht damit nur im Skript – es schreibt ausschließlich in `INVENTAR8_…` –, nicht im Protokoll; der Selbsttest danach bestätigt es (Teil 96: 29 von 29).

## So läuft es

Aus dem Repo-Verzeichnis, vorher einen Ladelauf in ORD_Studio beenden:

```
sqlplus sys@pdborcl as sysdba
@install/00_pruefung/48_inventar_stufe8.sql
```

SQL*Plus fragt einmal nach einem Passwort, dem von ORD_DEMO. Als SYS liest das Skript nur. In ORD_DEMO legt es Testobjekte `INVENTAR8_…` an, darin eine Kopie aller Inhalte (rund 60 MB), und entfernt sie am Ende. Das Protokoll liegt danach in [stufe8_inventar.txt](stufe8_inventar.txt).

Am Ende müssen zwei Zeilen stimmen: `OBJEKT_RESTE 0` und „Archiv nachher: … – wie vorher“. `WIRFT` in einer Probe ist eine Antwort, kein Fehler. Teil B1 endet in 21.3 mit ORA-00600, siehe „Befunde“; das Skript läuft danach weiter.

## Was das Inventar entscheidet

| Teil | Frage | Folge für den Bau |
|---|---|---|
| A3–A5 | Was hängt an Oracle Multimedia, unmittelbar und über Umwege? Was wird ungültig, wo fällt nur der Rumpf aus, was bleibt? | Inhalt der Sicht für den Trockenlauf (Entscheidung 8); welche Pakete `ORDX_MODERN` benutzen darf (Entscheidung 7) |
| A6 | Hängt außer ORDX und ORD_DEMO noch ein Benutzer daran? | Hinweis im Trockenlauf |
| B1 | Wie legt 21c eine JSON-Spalte an, und lassen sich LOB-Name und Tablespace angeben? Greifen `CHECK` und `UNIQUE` auf Werte im Dokument? | Aufbau von `KA_MODERN` und `KA_MODERN_BILD` |
| B2 | Bleiben Zahlen und Zeiten im Dokument Zahlen und Zeiten? Kommt eine Uhrzeit beim Lesen als `DATE` mit? Geht ein Text über 64 KB als ein Wert? | Form des Dokuments (Entscheidung 4), Ablage des bearbeiteten XMP im Wortlaut (Entscheidung 5) |
| B3 | Ändern mit `JSON_TRANSFORM`, Vergleichen mit `JSON_EQUAL` | Nachholen veralteter Zeilen, Selbsttest |
| C1 | Lassen sich EXIF, XMP und `comments` allgemein als Felder lesen, unmittelbar aus der objektrelationalen Spalte oder erst über Text? Kommen Felder mehrfach vor? | Umwandlung in PL/SQL oder in der Engine (Entscheidungen 5 und 7) |
| C2 | Wie lange dauert ein Dokument je Medium, wie groß wird es? Drei Dokumente zum Ansehen (B01, V03, D09) | Dauer des Schritts `MODERN`; die endgültige Form legen wir mit dem Bauplan 8a fest |
| C3 | Dauer der Kopie aus den ORDSYS-Objekten, Byte für Byte gleich? Wie viele Vorschaubilder, Standbilder und Ableitungen? | Umfang von `KA_MODERN_BILD` (Entscheidung 3) |
| D1 | Index auf einen Wert, Multivalue-Index auf die Schlagworte – und in welcher Schreibweise der Abfrage er benutzt wird | Entscheidung 10 |
| D2, D3 | JSON-Suchindex mit und ohne die Vorgaben aus 7c (Umschrift, Wortstamm, `*turm*`); zieht er nach dem `COMMIT` nach? | Entscheidung 10; ob die moderne Suche dieselben Treffer liefern kann wie `KA_SUCHE` |
| D4 | Relationale Sicht über den Dokumenten, Feld für Feld gegen `KA_MEDIUM_UEBERSICHT` | Entscheidungen 10 und 11 |
| E1 | Vier Fragen klassisch und modern: gleiches Ergebnis? Sind die Zeiten bei 92 Medien überhaupt aussagekräftig? | welche der etwa zehn Vergleichsfragen 8b zeigt (Entscheidung 11) |
| F1, F2 | Platz je Tabelle mit LOBs und Indizes, belegt und wirklich benutzt | Sicht zum Platzvergleich |
| F3 | Was sieht ORD_DEMO selbst von den Abhängigkeiten der ORDX-Pakete? | ob die Sicht für den Trockenlauf in ORD_DEMO liegen kann oder ORDX sie bereitstellen muss |

## Befunde

| Frage | Befund | Folge |
|---|---|---|
| Datenbank (A1, A2) | 21.3 Enterprise, `compatible` 21.0.0, `max_string_size` STANDARD. Tablespace 300 MB, wächst bis 4 GB | Platz reicht; Texte über 4000 Byte aus dem JSON nur als CLOB |
| Was fällt in ORD_DEMO (A5) | 23 von 50 Objekten. Die sechs Tabellen wie erwartet, sieben Sichten, dazu `KA_ABLEITEN`, `KA_AEHNLICH`, `KA_LADEN`, `KA_META`, `KA_RAUM`, `KA_VOLLTEXT` (Rumpf) und `KA_SUCHE` (ruft `KA_VOLLTEXT`). Es bleiben unter anderem `KA_MEDIUM`, `KA_ORT`, `KA_SAMMLUNG`, `KA_ROH`, `KA_TEXT`, `KA_POSITION`, `KA_SPUR` | `KA_MODERN` darf auf `KA_MEDIUM` verweisen. Auch Volltext, Umkreis und Karte brauchen einen modernen Weg; der Text selbst bleibt in `KA_TEXT` |
| Was fällt in ORDX (A5) | 13 von 17. Es bleiben `ORDX_ENGINE`, `ORDX_FEHLER`, `ORDX_INTERN`, `ORDX_KOMMENTAR`; an der Java-Engine hängt nichts. **`ORDX_INFO`** fällt im Rumpf, weil `ordsys_methoden_aktiv` `ORDSYS.ORDImage` fest nennt | `ORDX_MODERN` nur auf diesen vier Paketen; `ORDX_INFO` fragt ORDSYS künftig dynamisch und bleibt dann auch |
| Andere Benutzer (A6) | keiner | – |
| JSON-Spalte (B1) | geht ohne Angaben und mit `JSON (dok) STORE AS name (TABLESPACE …)`; `LOB (dok) STORE AS` dagegen ORA-00904. Liegt in der Zeile (SecureFile, `IN ROW`) | die Form mit eigenem LOB-Namen |
| **Regeln im Dokument (B1)** | `CHECK` mit `JSON_EXISTS` und `JSON_VALUE`, eine virtuelle Spalte aus dem Dokument und `UNIQUE` darauf lassen sich anlegen. Das erste gültige `INSERT` endet dann mit **ORA-00600 [kkdcsaccc2]**. Welche der Regeln es auslöst, ist nicht geklärt; die fünf Einfügeproben fehlen | Regeln an echte Spalten (`KENNUNG`, `ART`), keine am JSON |
| Zahlen und Zeiten (B2) | bleiben `number`, `date`, `timestamp`; in dieser Probe kam eine Uhrzeit auch mit `RETURNING DATE` mit, aus der Tabelle gelesen dagegen nicht (Läufe 8a): Zeitpunkte immer mit `RETURNING TIMESTAMP` lesen. 54.373 und 1E-7 genau, Umlaute und 🌊 gleich | Entscheidung 4 geht wie geplant |
| Lange Texte (B2) | 73 000 Zeichen als ein Wert, über SQL und über `JSON_OBJECT_T` | bearbeitetes XMP im Wortlaut ins Dokument (Entscheidung 5) |
| Doppelte Schlüssel (B2) | ORA-40473 | im Archiv kommt kein EXIF-Feld doppelt vor (C1); die Umwandlung muss den Fall trotzdem abfangen |
| Ändern, Vergleichen (B3) | `JSON_TRANSFORM`, `JSON_MERGEPATCH`, `JSON_EQUAL` mit dem Typ JSON. `JSON_SERIALIZE … ORDERED` geht entgegen der Erwartung auch in 21c. Aus der Tabelle gelesen kommen die Schlüssel in anderer Folge | Anzeige und Vergleich mit `ORDERED` |
| EXIF, XMP, `comments` als Felder (C1) | ein `XMLTABLE` liest alle drei, unmittelbar aus der Spalte oder über Text (65 und 73 ms beim ersten Ruf). Alle Werte kommen als Text: `PixelXDimension` „1280“, aber auch `ExifVersion` „0232“ | Umwandlung in PL/SQL, keine Änderung an der Engine; Zahlen nach einer Feldliste aus Oracles Schema, nicht nach dem Aussehen – aus „0232“ würde sonst 232 |
| Dokumente (C2) | 92 in 532 ms, im Mittel 1,2 KB, größtes 2,4 KB (OSON). Dem Entwurf fehlen `comments` (V03 hat dort 27 Angaben), Merkmale und Status; im XMP steht jeder Wert in einer Liste | die Form legt der Bauplan 8a fest |
| Inhalte (C3) | 44,7 MB in 1,2 s kopiert, 92 von 92 Byte für Byte gleich, F-Medium ohne Inhalt mitgezählt. Dazu 45 Vorschaubilder, 7 Standbilder, 19 Ableitungen (0,9 MB) | `KA_MODERN_BILD` bekommt 71 Zeilen |
| Wert-Index (D1) | wird in allen drei Schreibweisen benutzt, auch durch die Sicht hindurch (D4) | wie geplant |
| Multivalue-Index (D1) | beide Formen lassen sich anlegen; benutzt wird nur die mit `JSON_TABLE`, auch wenn der Hinweis die andere nennt. „Leuchttürme“: 14 Medien wie klassisch | die Form mit `JSON_TABLE` |
| Suchindex (D2, D3) | geht mit Lexer, Wortliste und Stoppliste aus 7c; nur damit findet „Kuestenarchiv“ auch „Küstenarchiv“ (78 statt 23 Medien). Hilft auch bei Feldern ohne eigenen Index. Nach dem `COMMIT` sofort aktuell, ohne Trigger | mit den Vorgaben aus 7c |
| Sicht (D4) | 11 Spalten, 92 Medien, keine Abweichung von `KA_MEDIUM_UEBERSICHT` | Entscheidung 10 |
| Fragen klassisch und modern (E1) | alle vier Paare gleich. Zeiten zwischen 0 und 3 ms je Ruf, nahe an der Auflösung der Uhr | 8b zeigt Ergebnis und Zugriffsweg; Zeiten nur als Größenordnung |
| Platz (F1, F2) | Segmente täuschen: `KA_ROH` belegt 101 MB, benutzt 45,7 MB – der Rest sind alte Fassungen vom Neuladen. `KA_METADATEN` belegt objektrelational 51 MB für 92 Zeilen; alle Dokumente mit vier Indizes 0,8 MB (kleinerer Umfang, siehe C2) | der Platzvergleich nennt belegt **und** benutzt |
| Sicht von ORD_DEMO aus (F3) | eigene Objekte vollständig, von ORDX nur die Schnittstellen der neun freigegebenen Pakete | den Teil für ORDX liefert ein Paket von ORDX mit eigenen Rechten, die Sicht in ORD_DEMO fügt beides zusammen |
