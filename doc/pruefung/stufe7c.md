# Stufe 7c – Volltext: Textauszug, Sprache, zwei Text-Indizes

Stand 22.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 7“ und „Stufe 7c – Bauplan“ (Entscheidungen 1–10, alle A); Inventar und Nachläufe zu Oracle Text: [stufe7.md](stufe7.md).

Zwei Lieferungen:

- **Teil 1 (fertig):** ORDX 0.7.1 mit `ORDX_FORMAT.textauszug`, Sollwerte vom Generator, Selbsttest Teil 104, Messung für Teil 2.
- **Teil 2 (fertig):** `KA_TEXT` und `KA_SUCHTEXT`, zwei Text-Indizes, `KA_VOLLTEXT`, `KA_SUCHE`, Schritt `TEXT` in `KA_LADEN`, `volltext.sql`, Teil 104 erweitert.

> **Teil 1 außerhalb der Datenbank geprüft:** Textlauf 19 Dokumente, alle 18 mit Sollwerten Wort für Wort gleich, 41 von 41 Suchbegriffen (Archiv 28, Prüfdokumente 13), F09 wie erwartet ohne Text. `TextFaelle` 69/69. Alle übrigen Fallklassen, Prüflauf, Proben, Rezepte, Merkmale und Metadaten liefern mit 0.7.1 dieselben Werte wie mit 0.7.0. Der Textlauf liefert mit Java 8 und Java 21 dieselben Texte.
> **Teil 1 in der Datenbank (22.12.2026): bestanden.** `stufe7c_ordx.sql` ohne Fehler, 119 Java-Quellen gültig, Archiv unverändert. Selbsttest 1126 Tests, **0 Fehler**; Teil 104 13/13, alle 19 Texte Zeichen für Zeichen wie außerhalb. Ein Dokument braucht in der OJVM 0 bis 64 ms. (Beim ersten Versuch fehlte der Schritt als SYS; Messung und Teil 104 sagen das seither vorher.)
> **Teil 2 in der Datenbank (22.12.2026, erster Lauf):** `stufe7c_aktualisieren.sql` und `volltext.sql` ohne Fehler, beide Indizes gültig, 92 Medien und 13 Dokumente (12 mit Text) im Index, alle 12 Sprachen richtig. Selbsttest 1156 Tests, **2 Fehler**, beide in Teil 104 (41 von 43):
>
> 1. **SUCHE** brach mit ORA-40556 ab – ein Fehler des Tests: 21c lehnt ein `JSON_TABLE` auf der Spalte eines anderen ab. Behoben mit `NESTED PATH`. Die Prüfungen der Suche selbst liefen deshalb noch nicht; die Beispiele in `volltext.sql` zeigen aber, was erwartet wird (Kutter: D01, D10, A12, B16, V04, B20; bis 30 km um Büsum: D01, B16, V04).
> 2. **Ein englischer Text blieb unbestimmt** (american 91, danish 90): Am Wortschatz allein fehlt Englisch der Vorsprung, weil dort die häufigen kleinen Wörter nur einmal zählen. Behoben: `KA_VOLLTEXT` misst jetzt zweimal, am Wortschatz und am ganzen Text, und nimmt das deutlichere Ergebnis.
>
> **Zweiter Lauf (22.12.2026): bestanden.** Selbsttest 1173 Tests, **0 Fehler**, Teil 104 60/60. Alle 28 Suchbegriffe finden ihr Dokument, alle 12 Texte des Archivs werden auch ohne Angabe als deutsch erkannt, der englische Prüftext als englisch; Titel und bearbeitetes XMP sind nach dem `COMMIT` in der Suche. **7c ist fertig, damit Stufe 7.**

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

## Messung (47_messung_stufe7c.sql, 22.12.2026)

Protokoll [stufe7c_messung.txt](stufe7c_messung.txt), an den Texten aller 16 Dokumente mit Suchbegriffen und an den Angaben der 92 Medien.

| Frage | Ergebnis | Folge |
|---|---|---|
| Sprache am ganzen Text | 15 von 16 deutsch; D02 (Gezeitentafel) dänisch = schwedisch 84, deutsch auf Rang 8 | wiederholte Wörter führen Oracle irre |
| Sprache ohne Zahlen | dasselbe Ergebnis | Zahlen stören nicht, die Wiederholung tut es |
| **Jedes Wort nur einmal** | **16 von 16 deutsch**, D02 mit 91 vor 89; Vorsprung 2 bis 5 Punkte | so wird erkannt, Mindestvorsprung 2 (seit dem ersten Lauf zusammen mit dem ganzen Text) |
| Kontrolltexte | Deutsch, Englisch, Niederländisch, Französisch, Polnisch richtig; Dänisch gleichauf mit Bokmål und Nynorsk (91) | Bokmål und Nynorsk zählen als eine Sprache; Dänisch gegen Norwegisch bleibt offen |
| Lexer | alle drei Fassungen finden 41 von 41 Suchbegriffen. Mit `BASE_LETTER` findet auch „Busum“ „Büsum“ und `%turm%` „Leuchttürme“; `OVERRIDE_BASE_LETTER` nimmt das wieder weg | Fassung 2 |
| Stamm, unscharf | `$Seehund` findet „Seehunde“; `fuzzy(Kuter)` „Kutter“, daneben Fernes (P41, P42) | unscharf nur, wenn genau nichts da ist |
| Wortteile | `%turm%` findet „Leuchtturm“ und „Sturmböen“; „Protokoll“ und „Wanderung“ ohne Platzhalter finden die Zusammensetzungen nicht | Stern in der Eingabe |
| Eingaben | in geschweiften Klammern bricht nur `{}`; ohne Klammern werfen `Kutter)` und `Kutter AND`. Ein Füllwort allein findet nichts, neben anderen stört es nicht | `KA_SUCHE` baut die Anfrage selbst |
| Ausschnitt | `CTX_DOC.SNIPPET` geht aus gespeichertem Code und aus SQL | Spalte `AUSSCHNITT` |
| Metadaten | 92 Medien in 0,65 s, 0 Fehler, 1037 Tokens; Pfade treffen | wie geplant |
| Nachziehen beim `COMMIT` | 10 Texte 350 ms, 10 Medien 457 ms | rund 40 ms je Medium, beim Laden vertretbar |

## Text und Sprache im Archiv (KA_TEXT, KA_VOLLTEXT)

`KA_TEXT` hat eine Zeile je Dokument mit Inhalt: Text, Zeichen, Wörter, Sprache und ihre Herkunft, Befunde, Prüfsumme des Originals, ORDX-Version. F09 gibt keinen Text her und hat eine Zeile mit leerem Text und dem Befund ORDX-0112. Aktuell ist eine Zeile, solange Prüfsumme und die ersten beiden Stellen der ORDX-Version gleich sind (`KA_TEXTSTAND.AKTUELL`).

**Sprache:** Die Angabe im Dokument gilt (`SPRACHE_QUELLE` = `DATEI`). Ohne sie erkennt Oracle Text die Sprache (`ERKANNT`) mit zwei Messungen: am Wortschatz (jedes Wort ab drei Buchstaben einmal) und am ganzen Text. Die Tabelle D02 braucht die erste, ein englischer Text die zweite; es gilt die mit dem größeren Vorsprung. Nötig sind mindestens 10 verschiedene Wörter und 2 Punkte Vorsprung vor der nächsten anderen Sprache, und die andere Messung darf nicht mit Vorsprung widersprechen. Sonst `UNBESTIMMT` mit leerer `SPRACHE`; `SPRACHEN` nennt die ersten vier mit ihren Punkten.

| Aufruf | Wirkung |
|---|---|
| `ka_volltext.nachholen(p_alles)` | fehlende und veraltete Texte lesen |
| `ka_volltext.lesen('D09')` | ein Dokument neu lesen, liefert die Meldung |
| `ka_volltext.sprache_von(clob)` | Sprache eines Textes, `NULL` = unbestimmt |
| `ka_volltext.angaben('B01')` | was der Index der Angaben von einem Medium kennt, lesbar in einer Zeile |

## Indizes

| Index | auf | Inhalt |
|---|---|---|
| `KA_TEXT_CTX` | `KA_TEXT.TEXT` | Text der Dokumente |
| `KA_SUCHTEXT_CTX` | `KA_SUCHTEXT.SUCHE` | je Medium ein XML-Dokument aus der Prozedur `KA_SUCHTEXT_DOK`: `/ka/kennung`, `titel`, `schlagworte`, `beschreibung`, `ort`, `gemeinde`, `region`, `datei`, `aufgenommen`, dazu XMP (die bearbeitete Fassung vor dem Original), IPTC, EXIF und das `comments`-XML |

- **Eigene Ankertabelle** `KA_SUCHTEXT` statt einer Spalte in `KA_MEDIUM`: Eine Änderung an den Metadaten fasst den Kopfsatz nicht an, und ein gestörter Index sperrt nicht das Archiv (ORA-29861).
- **Nachziehen:** beide mit `SYNC (ON COMMIT)`. Drei Trigger (`KA_MEDIUM_SUCHE`, `KA_METADATEN_SUCHE`, `KA_ORT_SUCHE`) fassen die Zeile in `KA_SUCHTEXT` an, wenn sich Angaben, Metadaten oder der Ort ändern.
- **Anlegen nur als ORD_DEMO** (`30_ord_demo/35_volltextindex.sql`, aus `laden.sql` und `volltext.sql`): `CTX_DDL` braucht die Rolle `CTXAPP`, und eine Rolle gilt nicht in gespeichertem Code. Ein Index, der beim Anlegen scheitert, wird sofort entfernt.
- **Vorgaben:** `KA_LEXER` (Umschrift, `BASE_LETTER`), `KA_WORTLISTE` (Stamm und unscharf deutsch, Teilwort-Index), `KA_STOPPLISTE` (deutsche Füllwörter), `KA_DATASTORE`, Richtlinien `KA_SPRACHE` und `KA_ANGABEN`. Punkt und Komma in Zahlen sind fest gesetzt, sonst hinge der Index an den NLS-Einstellungen der Sitzung, die ihn anlegt.

## Suche (KA_SUCHE)

```sql
SELECT kennung, titel, punkte, fundstelle, ausschnitt FROM TABLE(ka_suche.suche('Kutter Krabben'));
SELECT kennung, titel, abstand_m FROM TABLE(ka_suche.suche_umkreis('Kutter', 'BUESUM', 30000));
SELECT kennung, titel FROM TABLE(ka_suche.suche_feld('Büsum', '//photoshop:City'));
```

| Eingabe | findet |
|---|---|
| `Kutter Krabben` | Medien mit allen Wörtern, egal ob im Text oder in den Angaben |
| `"Kutter Seeschwalbe"` | genau diese Folge |
| `*turm*`, `Strand*` | Teile von Wörtern, mindestens zwei Buchstaben |
| `-Sturm` | ohne dieses Wort |

- **Ein Wort** findet auch seine Beugungen; der genaue Treffer zählt mehr. Umlaut, Umschrift und Umlaut ohne Punkte sind gleich. Füllwörter zählen nicht.
- **Unscharf** (`p_unscharf`): `AUTO` sucht erst genau und nur, wenn gar nichts passt, unscharf; `JA`, `NEIN`. Die Spalte `UNSCHARF` sagt es je Treffer.
- **Punkte** 1 bis 100: je Wort der bessere der beiden Indizes, Titel vor Schlagworten vor dem Rest, gemittelt über die Wörter. `FUNDSTELLE` ist `TEXT`, `ANGABEN` oder `BEIDE`.
- **Umkreis:** Abstand zur Position in der Datei, ohne sie zum Fundort laut Manifest. Dokumente tragen keine Position und kommen so trotzdem vor.
- **Ausschnitt:** Fundworte in eckigen Klammern, aus dem Text, sonst aus den Angaben.
- **Sicherheit:** Die Eingabe geht nie als Suchsprache an Oracle Text; Sonderzeichen trennen Wörter oder fallen weg.

| Paket | Nummer | Bedeutung |
|---|---|---|
| KA_SUCHE | ORA-20850 | kein Suchwort (leer, nur Füllwörter, nur mit Minus) |
| | ORA-20851 | Angabe ungültig (Muster zu kurz, über zwölf Wörter, `p_unscharf`, `p_art`, `p_anzahl`, Feld) |
| | ORA-20852 | Oracle Text lehnt die Anfrage ab |
| | ORA-20853 | Text-Index fehlt oder ist gestört |
| | ORA-20854 | Ort oder Meter ungültig |
| | ORA-20855 | Medium gibt es nicht |
| KA_VOLLTEXT | ORA-20860 | Medium gibt es nicht |
| | ORA-20861 | kein Dokument |

## Laden

`KA_LADEN` 7c hat den Schritt `TEXT` nach `METADATEN`, bei jedem Dokument mit Inhalt, in der Transaktion des Mediums. Ein Dokument ohne Text ist kein Fehler; der Befund steht im Protokoll und in `KA_TEXT`, Status und Meldung der Medien bleiben wie in 7b. `laden.sql` richtet vorher die Indizes ein. Für ein schon geladenes Archiv: `@install/volltext.sql`.

**Ältere Selbsttest-Teile:** 96 lässt `TEXT` im Protokoll zu; 97, 101, 103 und `90_install_pruefen` erwarten `KA_LADEN` 7c, `90_install_pruefen` zählt 18 Tabellen und sieben Pakete. `stufe7b_aktualisieren.sql` ruft nur noch `stufe7c_aktualisieren.sql` auf.

## Selbsttest Teil 104

| Bereich | Prüfung |
|---|---|
| ENGINE | ORDX ab 0.7.1, Teilstufe ab 7c, Java = PL/SQL |
| LESEN | jedes Dokument Zeichen für Zeichen wie außerhalb der Datenbank (SHA-256, Zeichen, Wörter, Status, Befunde gegen `texte.json`) |
| SOLL | Wortzahl wie vom Generator geschrieben; jeder der 41 Suchbegriffe steht im Text |
| QUELLE | D09 aus BFILE, BLOB, ORDSource (lokal, Datei) und aus dem Archiv: derselbe Text |
| JSON | `analysieren` bleibt ohne `text_…` |
| FEHLER | Bild (20706), leer (20701), NULL und fehlende Datei (20705), Text mit Endung `.pdf` (20702): Status `FEHLER`, Text `NULL`, keine Ausnahme |
| SCHEMA | Tabellen, Sicht, Trigger, Pakete, Stand 7c; beide Indizes gültig, ohne Fehlerzeilen |
| ABLAGE | jedes Dokument mit Inhalt hat eine aktuelle Zeile, jeder Text wie in `texte.json`; jedes Medium hat seine Suchzeile |
| SPRACHE | Sprache wie im Manifest, keine falsche; Erkennung an jedem Text des Archivs, auch wo die Datei die Sprache nennt; Kontrolltexte in sechs Sprachen; vier Wörter genügen nicht |
| SUCHE | alle 28 Suchbegriffe finden ihr Dokument; alle Wörter, über Text und Angaben hinweg, Folge, Muster, Minus, Beugung, Umschrift, unscharf, Art, Feld, Anzahl, Umkreis gegen `SDO_DISTANCE`, Ausschnitt |
| EINGABE | 33 Eingaben mit Sonderzeichen brechen keine Suche; ORA-20850, 20851, 20854, 20855, 20860, 20861 |
| NACHZUG | an einer Kopie von B01: gefunden nach dem Laden, nach neuem Titel, nach bearbeitetem XMP, wieder nach dem Verwerfen, weg nach dem Entfernen; ein neuer englischer Text: Schritt `TEXT`, Sprache `en`, im Text gefunden |

## Reihenfolge zum Einspielen

**Teil 1** (ORDX 0.7.1, erledigt): NetBeans MedienGenerator Run, ORDX_Engine Clean and Build und Run; als SYS `@install/stufe7c_ordx.sql`; als ORD_DEMO `@install/00_pruefung/47_messung_stufe7c.sql`.

**Teil 2:**

1. Als SYS in der PDB: `@install/stufe7c_aktualisieren.sql` (Protokoll `stufe7c_aktualisieren.txt`).
2. Als ORD_DEMO: `@install/volltext.sql` (Protokoll `stufe7c_volltext.txt`).
3. Als ORD_DEMO: `@install/selbsttest.sql` (Protokoll `stufe7c_selbsttest.txt`).

**Nach dem ersten Lauf** (Korrektur vom 22.12.2026) genügen Schritt 1 und 3: Nur `KA_VOLLTEXT` ist geändert, Indizes und Texte bleiben.
