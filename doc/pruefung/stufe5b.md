# Stufe 5b – Wasserzeichen und Thumbnails (ORDX 0.5.1)

Stand 21.12.2026. Plan: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 5“ (Entscheidungen 10 und 11) und „Stufe 5b“ (Entscheidungen 1–12, alle Variante A, mit den Festlegungen beim Bau).

> **Gebaut und außerhalb der Datenbank geprüft:** ORDX 0.5.1 mit Wasserzeichen (Text und Bild) und Thumbnails, `WerkstattFaelle` **230/230** ([stufe5_werkstattfaelle.txt](stufe5_werkstattfaelle.txt)), Probenlauf **60/60** (46 Proben aus 5a, 14 neue; [stufe5_proben.txt](stufe5_proben.txt)), Prüflauf 134/134, `BildFaelle` 36/36, `ErkennungsFaelle` 43/43, `MedienFaelle` 33/33, `StrukturFaelle` 14/14. `21_ordx_java.sql` neu erzeugt (93 Quellen, vorher 90).
> **In der Datenbank (21.12.2026), erster Lauf ohne Fehler:** `@install/stufe5_aktualisieren.sql` als SYS um 13:58 – von 0.5.0/5a auf „ORDX jetzt: 0.5.1 (Teilstufe 5b, Java 0.5.1)“, 93 Java-Quellen gültig, ORDX und ORD_DEMO ohne ungültige Objekte, 92 Medien vorher und nachher ([stufe5_aktualisieren.txt](stufe5_aktualisieren.txt)). Selbsttest ([stufe5b_selbsttest.txt](stufe5b_selbsttest.txt)): Teile 91–98 mit 777 Tests, 770 OK, **0 FEHLER**, 7 INFO; **Teil 98: 156 Tests, 155 OK, 0 Fehler, 1 INFO (76,4 s)** – alle 60 Proben gleich den Sollwerten von außerhalb, alle Formen von Wasserzeichen und Thumbnails, `SI_THUMBNAIL_FORMATS` 12 von 15.
> **Laufzeit:** die Proben brauchten 61,6 s, davon 42 s für W07 (GIF, 15,3 s) und W11 (BMP mit Palette, 26,8 s). Das ist wie in 5a der erste Lauf nach dem Einspielen, bevor die OJVM die Fehlerdiffusion übersetzt hat (5a: erster Lauf 61,6 s, zweiter 28,4 s). Wasserzeichen 59–485 ms je Bild, Thumbnails 18–129 ms.

## Was 5b liefert

**Engine** (`com.dan.ordx.bearbeitung`):

- `Werkstatt.wasserzeichenText(quelle, name, text, eigenschaften)` und `Werkstatt.wasserzeichenBild(quelle, name, bild, bildName, eigenschaften)`: dieselbe Kette wie `process` ohne Befehl, das Wasserzeichen kommt nach der Füllfarbe und vor dem Inhaltsformat. Das Ergebnis-JSON hat `wasserzeichen` (wirksame Eigenschaften in fester Reihenfolge), `schrift` (bei Text) und `logging`.
- `Wasserzeichen`: Eigenschaften, Lage, Rahmen, Umbruch, Rasterer, Mischen. `Strichschrift` und `HersheyDaten`: die Glyphen.
- Neue Codes: 0609 Wasserzeichen fehlt (leerer Text, ORA-20707); Hinweise 0615 Eigenschaft ignoriert, 0616 Text gekürzt, 0617 Zeichen ohne Glyphe, 0618 Wasserzeichenbild abgeschnitten.
- `Befund.mitText` für Befunde mit vorangestelltem Zusammenhang („Wasserzeichenbild: …“).

**Datenbank:**

| Paket | neu |
|---|---|
| `ORDX_ENGINE` (intern) | `wasserzeichen_text_blob/_bfile`, `wasserzeichen_bild_blob/_bfile` |
| `ORDX_FORMAT` | `wasserzeichen` (ORDSource, BLOB, BFILE) und `wasserzeichen_bild` (ORDSource/ORDSource, BLOB/BLOB, BFILE/BLOB, BFILE/BFILE) – werfen nie; `eigenschaften(ORD_STR_LIST)` |
| `ORDX_IMAGE` | `apply_watermark` in allen sechs Formen von Oracle (ORDImage mit Text oder Bild; statisch BLOB/Text, BLOB/BLOB, BFILE/Text, BFILE/BFILE) mit `p_logging` und `p_watermark_properties ORDSYS.ORD_STR_LIST DEFAULT NULL`; `thumbnail` in drei Formen |
| `ORDX_SI` (neu, `28e_ordx_si.sql`) | `si_get_thmbnl` und `si_get_sized_thmbnl(image, height, width)` für BLOB, BFILE und ORDImage |
| `ORDX_INFO` | 0.5.1, Teilstufe 5b |
| Rechte | EXECUTE auf `ORDSYS.ORD_STR_LIST` für ORDX und ORD_DEMO (in `26_ordx_format.sql`), auf `ORDX_SI` für ORD_DEMO |

## Regeln

- **Eigenschaften** nach Oracles Tabelle D-2, Vorgaben wie dort: `font_name` Arial, `font_style` PLAIN, `font_size` 30 (Pixel pro Geviert, höchstens 1000), `text_color` blue, `position` middlecenter, `transparency` 0.5 (0 unsichtbar, 1 deckend), `width`/`height` die eigene Größe. `position_x`/`position_y` gelten nur zu zweit, `text_color_red/green/blue` nur zu dritt, dann vor `position` bzw. `text_color`. Farbnamen und -werte wie bei `transparencyFillColor` (5a). Ungültiges, Unbekanntes und Schrift-Eigenschaften bei Bild-Wasserzeichen: ignoriert, Eintrag im logging, Hinweis 0615.
- **Schrift:** Hershey Roman Simplex (serifenlos) und Roman Complex (Serifen, für font_name mit Times, Serif, Georgia, Garamond, Book, Roman); Courier, Mono, Consol → Simplex mit fester Laufweite. Versalhöhe 0,7 × font_size, Zeilenhöhe 32/30 × font_size. BOLD: Strich 0,14 Geviert (Complex 0,09), sonst 0,08 (Complex 0,05); ITALIC: 12° geneigt (17/80). Zeichen: ASCII 32–126, ÄÖÜäöüß (Punkte bzw. eigenes ß), © und °.
- **Rasterer:** Striche als Kapseln, Endpunkte in 1/16 Pixel, je Pixel 4 × 4 Proben als Bitmaske, Abdeckung = gesetzte Proben/16. Deckkraft = Abdeckung × transparency in 1/256, beim Bild × Alpha/255. Mischen: Farbe `(q·(256−a) + w·a + 128) >> 8`, Alpha `qa + ((255−qa)·a + 128) >> 8`. Alles ganzzahlig.
- **Rahmen:** ohne `width` so breit wie die längste Zeile plus Ränder für Strich, Neigung und Überhang (Umlautpunkte, Klammern), ohne `height` so hoch wie alle Zeilen. Mit `width` Umbruch an Leerzeichen; ein Wort, das allein nicht passt, wird zwischen Zeichen getrennt. Zeilen, die nicht ganz in `height` passen, entfallen; Tinte außerhalb von Rahmen oder Bild wird abgeschnitten. In beiden Fällen: `WARNING: text is too long and truncated.` (Oracles Wortlaut) und 0616.
- **Bild-Wasserzeichen:** erstes Einzelbild mit Alphakanal; skaliert wie Entscheidung 6 (Flächenmittel, beim Vergrößern in beiden Richtungen abgetastet); was über den Bildrand ragt, wird abgeschnitten: `WARNING: watermark image is clipped.` und 0618.
- **Ergebnis:** Format, Inhalts- und Kompressionsformat der Quelle (eine Palette wird neu bestimmt, Graustufen bleiben grau, JPEG wird neu kodiert), Metadaten nicht (0611).
- **Thumbnails:** `thumbnail` = `SI_GetThmbnl` = `maxScale=80 80`, `SI_GetSizedThmbnl(h, w)` = `fixedScale=w h`, im Format der Quelle.

Außerhalb der Datenbank (Java 21) braucht ein Text-Wasserzeichen auf einem Bild mit 1024 × 768 Pixeln 50–90 ms, der erste Aufruf einer JVM gut 200 ms.

## Prüfung außerhalb der Datenbank

`WerkstattFaelle` – neue Abschnitte (Protokoll jetzt [stufe5_werkstattfaelle.txt](stufe5_werkstattfaelle.txt); das Protokoll aus 5a bleibt als [stufe5a_werkstattfaelle.txt](stufe5a_werkstattfaelle.txt)):

| Bereich | Fälle | Ergebnis |
|---|---|---|
| Wasserzeichen: Vorgaben, gleiche Bytes bei gleicher Eingabe, Deckkraft 0 und 1, neun Positionen, position_x/y, Paare und Tripel, ungültige Eigenschaften, Rahmen mit Umbruch und Kürzung, Bildrand, Umlaute und ©/°, Zeichen ohne Glyphe, vier Schriften, leerer Text; Bild pixelgenau, mit Alpha nach Formel, Skalierung nur mit width, Abschneiden, Schrift-Eigenschaften beim Bild, unlesbares Bild; GIF, Graustufen und JPEG bleiben in ihrem Format | 38 | 38/38 |
| Thumbnails: Hoch- und Querformat, Vergrößern kleiner Bilder, quadratisch, SI_GetSizedThmbnl, Format der Quelle | 6 | 6/6 |
| bisherige Abschnitte (Befehlssprache, Rundlauf, Operatoren, Fehlerfälle) | 186 | 186/186 |

**Probenlauf:** 14 neue Proben W47–W60 – Text auf PNG, JPEG (Times fett), GIF (kursiv, weiß), PGM (Courier, RGB-Tripel, position_x/y), BMP (Rahmen mit Umbruch und Kürzung), PBM (Fehlerdiffusion), TGA (Umlaute, ß, °, € ohne Glyphe, unbekannte und ungültige Eigenschaft), RGBA-PNG; Bild-Wasserzeichen RGBA auf PNG, PNG auf JPEG mit width, Palette mit Transparenz auf TIFF (abgeschnitten); zwei Thumbnails (PNG, Sun Raster mit RLE) und SI_GetSizedThmbnl auf JPEG. `bearbeitung.json` hat dafür die Felder `art`, `text`, `eigenschaften`, `zusatz` und `groesse`, die Sollwerte zusätzlich `logging`.

Ansicht der Ergebnisse bei der Entwicklung: Umlautpunkte über Versalien anfangs zu nah (jetzt eine Einheit höher) und die fette Serifenschrift zu schwer (Strich verringert); der Rahmen berücksichtigt jetzt den Überhang der Glyphen nach oben – vorher meldete ein Text mit Ä oben links fälschlich „gekürzt“.

## Teil 98 (erweitert)

| Bereich | neu in 5b |
|---|---|
| ENGINE | Teilstufe ab 5b |
| PROBE | Arten TEXT und BILD über `ordx_format.wasserzeichen`/`wasserzeichen_bild` (vergleicht wirksame Eigenschaften und logging), THUMBNAIL über `ordx_image.thumbnail`, SI über `ordx_si.si_get_sized_thmbnl` |
| WASSERZ. | ORDImage mit Text (Ziel NULL) und mit Bild (Ziel `init()`), dieselben Bytes wie statisch aus dem BFILE, BLOB/Text mit Kürzung, BLOB/BLOB mit Vorgaben, BFILE/Text auf JPEG, BFILE/BFILE abgeschnitten, unbekannte Eigenschaft, leerer Text (ORA-20707, ORDX-0609), Wasserzeichen kein Bild (ORA-20703), fehlende Datei (ORA-20705) |
| THUMBNAIL | `thumbnail` in drei Formen, gleich `process_copy('maxScale=80 80')` Byte für Byte; `si_get_thmbnl` und `si_get_sized_thmbnl` für BLOB, BFILE und ORDImage, in SQL; Höhe 0 → ORA-20707 |
| KATALOG | `SI_THUMBNAIL_FORMATS`: 15 Formate, 12 macht ORDX zu Thumbnails, ohne Ersatz CALS, PICT, RPIX |
| UMFANG | `APPLYWATERMARK` und `THUMBNAIL` in ORDX_IMAGE, beide SI-Funktionen in ORDX_SI (die INFO-Zeile aus 5a ist jetzt eine Prüfung) |

## Einspielen und prüfen

1. NetBeans, `ORDX_Engine`: **Clean and Build**, dann **Run** (F6) – Prüflauf 134/134 und Probenlauf 60/60, schreibt `media/bearbeitung.json` neu. Optional **Run File** auf `WerkstattFaelle.java` (230/230).
2. Alle Verbindungen von ORD_DEMO trennen, als SYS: `@install/stufe5_aktualisieren.sql` – erwartet 93 Java-Quellen gültig, alle Objekte gültig, „ORDX jetzt: 0.5.1 (Teilstufe 5b, Java 0.5.1)“, 92 Medien.
3. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe5b_selbsttest.txt`) – Teile 91–98 ohne Fehler. Der erste Lauf nach dem Einspielen ist langsamer.

## Dateien

| Datei | Änderung |
|---|---|
| `java/ORDX_Engine/src/com/dan/ordx/bearbeitung/Wasserzeichen.java`, `Strichschrift.java`, `HersheyDaten.java` | neu (HersheyDaten mit der Danksagung der Hershey-Schriften) |
| `…/bearbeitung/Werkstatt.java`, `Befehl.java` | wasserzeichenText/-Bild, Farbtabelle paketweit |
| `…/Meldung.java`, `Befund.java`, `Version.java`, `…/db/OrdxDb.java` | 0609, 0615–0618, `mitText`, 0.5.1/5b, vier Einstiege |
| `…/werkzeug/Probenlauf.java` | Arten TEXT, BILD, THUMBNAIL, SI; W47–W60 |
| `java/ORDX_Engine/test/com/dan/ordx/WerkstattFaelle.java` | Abschnitte Wasserzeichen und Thumbnails, Protokollname |
| `install/20_ordx/20_ordx_info.sql`, `21_ordx_java.sql` (erzeugt), `22_ordx_engine.sql`, `26_ordx_format.sql`, `28_ordx_image.sql`, `29_ordx_rechte.sql` | 0.5.1/5b, Wasserzeichen, Thumbnails, Rechte |
| `install/20_ordx/28e_ordx_si.sql` | neu |
| `install/90_pruefung/98_selbsttest_stufe5.sql` | erweitert |
| `install/stufe5_aktualisieren.sql`, `install.sql`, `selbsttest.sql`, `ordx_aktualisieren.sql` | 28e, 0.5.1/5b, Protokollname, Zahl der Quellen |
| `README.md`, `doc/KONZEPT.md`, `doc/KOMPATIBILITAET.md`, `java/ORDX_Engine/README.md` | Stand 5b |
