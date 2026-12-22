# Stufe 7c – Volltext: Textauszug, Sprache, zwei Text-Indizes

Stand 22.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 7“ und „Stufe 7c – Bauplan“ (Entscheidungen 1–10, alle A); Inventar und Nachläufe zu Oracle Text: [stufe7.md](stufe7.md).

Zwei Lieferungen:

- **Teil 1 (dieser Stand):** ORDX 0.7.1 mit `ORDX_FORMAT.textauszug`, Sollwerte vom Generator, Selbsttest Teil 104, Messung für Teil 2.
- **Teil 2 (nach grünem Lauf von Teil 1):** `KA_TEXT`, die beiden Indizes, `KA_SUCHE`, Schritt `TEXT` in `KA_LADEN`, `volltext.sql`, Teil 104 erweitert.

> **Außerhalb der Datenbank geprüft:** Textlauf 19 Dokumente, alle 18 mit Sollwerten Wort für Wort gleich, 41 von 41 Suchbegriffen (Archiv 28, Prüfdokumente 13), F09 wie erwartet ohne Text. `TextFaelle` 69/69. Alle übrigen Fallklassen, Prüflauf, Proben, Rezepte, Merkmale und Metadaten liefern mit 0.7.1 dieselben Werte wie mit 0.7.0. Gegenprobe an fremden PDF-Dateien mit `pdftotext`: siehe unten. Der SQL-Export hat 119 Quellen ohne Regelverstoß.
> **Auf dem Rechner des Archivs (22.12.2026):** Generator 7c und Prüflauf bestanden; der Textlauf liefert dort (Java 21) dieselben 19 Texte wie mit Java 8.
> **In der Datenbank:** steht aus. Beim ersten Versuch fehlte Schritt 3 (`stufe7c_ordx.sql` als SYS), ORDX stand noch auf 0.7.0: Teil 104 ließ sich nicht übersetzen, die Messung hatte keine Texte. Die Teile 91 bis 103 sind auch damit bestanden (0 Fehler). Brauchbar aus dem ersten Lauf der Messung ist, was keine Texte braucht – der Abschnitt „Vorab gemessen“. Messung und Teil 104 sagen jetzt vorher, wenn ORDX 0.7.1 fehlt.

## Textauszug (ORDX_FORMAT.textauszug)

```sql
DECLARE
  l_text CLOB;
  l_json VARCHAR2(32767);
BEGIN
  l_json := ordx.ordx_format.textauszug(BFILENAME('ORD_DEMO_MEDIEN', 'dokumente/d09_leuchtturm_dahmeshoeved_merkblatt.pdf'), NULL, l_text);
  DBMS_OUTPUT.PUT_LINE(l_json);
  DBMS_OUTPUT.PUT_LINE(DBMS_LOB.SUBSTR(l_text, 500, 1));
END;
/
```

Drei Formen (BLOB, BFILE, ORDSource). Der Text kommt in einen neuen temporären CLOB, bei Status `FEHLER` ist er `NULL`. Die Funktion wirft nicht. Das JSON ist die Analyse des Dokuments (`format`, `zeichensatz`, `sprache`, `seiten`, Befunde), dazu `text_zeichen` und `text_woerter`. `analysieren` selbst liefert unverändert dasselbe wie in 0.7.0.

**Sieben Formate:** TXT, CSV, HTML, RTF, XML, GPX, PDF (im Plan stand „acht“ – es sind die sieben, die ORDX als Dokument erkennt).

| Format | Was Text ist |
|---|---|
| TXT, CSV | der Inhalt im erkannten Zeichensatz; bei CSV Felder ohne Anführungszeichen |
| HTML | Titel, sichtbarer Text, `alt` von Bildern; ohne `script`, `style`, `template`, Kommentare und `meta`. Blockelemente beginnen eine Zeile, Auszeichnungen im Wort trennen nicht (`<b>Leucht</b>turm` ist ein Wort) |
| XML | der Inhalt aller Elemente, dazu Attribute mit einem Wort ab vier Buchstaben (`name="Helgoland"`), ohne Verweise, Kennungen und Namensräume. Auch nicht wohlgeformtes XML gibt Text (F19) |
| GPX | nur Inhalte mit Buchstaben (Namen, Beschreibungen, Schlagworte); Höhen und Zeiten sind Messwerte und stehen in `KA_SPURPUNKT` |
| RTF | Absätze, Tabellen, Kopf- und Fußzeilen, Fußnoten; ohne Schrift- und Farbtabelle, Formatvorlagen, Infoverzeichnis, Bilder und verborgenen Text |
| PDF | die Zeichen der Inhaltsströme in ihrer Folge, auch aus Form-XObjects. Unicode aus `/ToUnicode`, sonst aus der Kodierung samt `/Differences`, sonst aus der eingebetteten Schrift (Type 1, CFF). Leerzeichen und Zeilen aus den Orten der Zeichen; Trennung am Zeilenende wird zusammengefügt. Liest auch F15 (ohne Querverweise), an dem `AUTO_FILTER` scheitert |

**Bereinigt** wird überall gleich: Zeilen enden mit LF und ohne Leerraum, höchstens eine Leerzeile hintereinander, geschützte Leerzeichen sind Leerzeichen, weiche Trennstriche fallen weg, Ligaturen sind aufgelöst, Steuerzeichen gibt es nicht. Ein Wort ist eine Folge von Buchstaben und Ziffern.

| Befund | Stufe | Bedeutung |
|---|---|---|
| ORDX-0520 | FEHLER, ORA-20706 | kein Text: Inhalt ist kein Dokument, verschlüsselt oder größer als 64 MB |
| ORDX-0521 | WARNUNG | Text unvollständig (ein Teil war nicht lesbar) |
| ORDX-0522 | Hinweis | Zeichen ohne Unicode-Zuordnung ausgelassen (Anzahl) |
| ORDX-0523 | Hinweis | Dokument ohne Text |

**Bekannte Grenzen:** Zusammengesetzte Schriften in PDF ohne `/ToUnicode` geben nur Text, wenn ihre CMap selbst Unicode ist; eingescannte Seiten haben keinen Text (keine Texterkennung). Spalten werden in der Folge gelesen, in der die Datei sie setzt.

### Gegenprobe an fremden PDF-Dateien

| Datei | Ergebnis gegen `pdftotext` |
|---|---|
| LibreOffice, reportlab, cairo, SQL-Handout aus ORD_Studio | dieselben Wörter |
| LaTeX ohne `/ToUnicode` | vollständiger als `pdftotext` (Ligaturen `ff`, `fi` richtig: „Schifffahrt“, „Offiziell“) |
| KOMA-Script-Handbuch (175.133 Wörter) | 19 Zeichen ohne Zuordnung |
| Datei mit japanischen CID-Schriften ohne `/ToUnicode` | diese Schriften bleiben ohne Text, Hinweis ORDX-0522 |

## Version 0.7.1

Die dritte Stelle: Ableitungen, Merkmale und Metadaten im Archiv gelten weiter, weil sie an den ersten beiden Stellen hängen (Entscheidung 2). Geändert sind `ORDX_INFO` (20), die Java-Quellen (21, jetzt 119), `ORDX_ENGINE` (22) und `ORDX_FORMAT` (26).

## Sollwerte

- **Vom Generator** (Nachtrag 7c): im Manifest je Dokument `"text": {"woerter": …, "wortfolge_sha256": …}` – gezählt aus dem, was der Generator selbst geschrieben hat, nicht aus der Engine. Die Mediendateien ändern sich nicht.
- **Vom Textlauf der Engine:** `media/texte.json` mit Zeichen, Wörtern, SHA-256 des Textes und Befunden je Dokument. Der Textlauf vergleicht vorher mit den Sollwerten des Generators und schreibt die Datei nur, wenn alles stimmt.

## Selbsttest Teil 104 (Teil 1)

| Bereich | Prüfung |
|---|---|
| ENGINE | ORDX ab 0.7.1, Teilstufe ab 7c, Java = PL/SQL |
| LESEN | jedes Dokument Zeichen für Zeichen wie außerhalb der Datenbank (SHA-256, Zeichen, Wörter, Status, Befunde gegen `texte.json`) |
| SOLL | Wortzahl wie vom Generator geschrieben; jeder der 41 Suchbegriffe steht im Text |
| QUELLE | D09 aus BFILE, BLOB, ORDSource (lokal, Datei) und aus dem Archiv: derselbe Text |
| JSON | `analysieren` bleibt ohne `text_…` |
| FEHLER | Bild (20706), leer (20701), NULL und fehlende Datei (20705), Text mit Endung `.pdf` (20702): Status `FEHLER`, Text `NULL`, keine Ausnahme |

## Messung für Teil 2 (47_messung_stufe7c.sql)

Der Nachlauf zum Inventar hat gezeigt, dass Oracles Spracherkennung knapp entscheidet (2 bis 4 Punkte Abstand) und D02 und D08 nicht als deutsch erkennt. Bevor die Regel feststeht, misst dieses Skript an den echten Texten:

- **Sprache:** ganzer Text, nur Worte ohne Zahlen, jedes Wort einmal; dazu der Anteil an Funktionswörtern und Kontrolltexte in sechs Sprachen. Daraus folgen Mindestabstand und Fassung für „unbestimmt“ (Entscheidung 7).
- **Index:** drei Fassungen des deutschen Lexers (Umschrift; dazu `BASE_LETTER`; dazu `OVERRIDE_BASE_LETTER`) mit allen Suchbegriffen, Stamm, unscharfer Suche und Platzhaltern (Entscheidung 5).
- **Suchsprache und Ausschnitt:** welche Eingaben eine Anfrage brechen, `CTX_DOC.SNIPPET` aus gespeichertem Code (Entscheidung 8).
- **Metadaten:** ein Probe-Index über alle Medien aus `KA_MEDIUM` und `KA_METADATEN` (Entscheidung 6).

Das Skript legt nur Testobjekte `M7C_…` und das Paket `MESSUNG7C` an und entfernt sie am Ende. Das Archiv liest es nur. Zeilen mit `WIRFT` sind Messwerte.

### Vorab gemessen (erster Lauf, ohne Texte)

- **Sprache an Kontrolltexten:** Deutsch, Englisch, Niederländisch, Französisch und Polnisch richtig, mit 3 bis 19 Punkten Abstand. Dänisch liegt gleichauf mit den beiden norwegischen Sprachen (91, 91, 91) – ein Mindestabstand allein genügt also nicht, verwandte Sprachen brauchen eine eigene Regel.
- **Metadaten-Index:** 92 Medien in 0,5 s, 0 Fehler, 1037 verschiedene Tokens; die fünf gezeigten Dokumente sind wohlgeformt. Pfade treffen wie erwartet (`{Buesum} INPATH(//photoshop:City)`: B16, B19), `Buesum` findet „Büsum“, `$Seehund` 7 Medien, `fuzzy(Kuter)` die Kutter. Mit Gewichten je Feld stehen Medien mit dem Wort im Titel oben.
- **Vorgaben der Datenbank** passen nicht: Stoppliste, Wortstamm und unscharfe Suche sind englisch bzw. allgemein eingestellt. Teil 2 bringt eigene Vorgaben mit.

## Reihenfolge zum Einspielen (Teil 1)

1. NetBeans **MedienGenerator**: Run (Manifest 7c, keine Mediendatei ändert sich).
2. NetBeans **ORDX_Engine**: Clean and Build, dann Run (Prüflauf, zuletzt der Textlauf: schreibt `media/texte.json`).
3. Als SYS in der PDB: `@install/stufe7c_ordx.sql` (Protokoll `stufe7c_ordx.txt`).
4. Als ORD_DEMO: `@install/00_pruefung/47_messung_stufe7c.sql` (Protokoll `stufe7c_messung.txt`).
5. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe7c_selbsttest.txt`).
