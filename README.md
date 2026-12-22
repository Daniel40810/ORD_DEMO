# ORD_DEMO

Beispielschema für **Oracle Multimedia (ORDSYS)** auf Oracle Database 21c – Datengrundlage für ORD_Studio. **Version 1.0.0** (ORDX 1.0.0, Stufe 9b).

Oracle Multimedia ist seit 19c ohne Support, die Implementierung ist entfernt; in 21c stehen nur noch die ORDSYS-Typen und -Pakete im Dictionary. ORD_DEMO reizt aus, was davon übrig ist, und baut die fehlende Logik im eigenen Code-Schema **ORDX** nach.

## Aufbau

| Schema | Rolle |
|---|---|
| `ORDSYS` | Oracle – liefert die Typen (`ORDImage`, `ORDAudio`, `ORDVideo`, `ORDDoc`, `SI_StillImage` …) |
| `ORDX` | Code – Ersatz-Engine: PL/SQL-API + Java in der OJVM; ohne Anmeldung |
| `ORD_DEMO` | Daten – das Küstenarchiv mit Bildern, Audio, Video und Dokumenten |

## Stand

| Stufe | Inhalt | Stand |
|---|---|---|
| 0 | Prüfung der Datenbank | erledigt |
| 1 | Fundament: Benutzer, Rechte, Kern-Tabellen | erledigt (Selbsttest 24/24) |
| 2 | Medien-Generator Küstenarchiv | erledigt: 42 Bilder, 15 Klänge, 6 Filme, 10 Dokumente, 14 Fehlerfälle (87 Medien, 41 MB); Nachtrag 3b: 20 Prüfbilder in Formatvarianten, Pixel-Prüfsumme; Nachtrag 3c: 22 Prüfdateien für Ton, Film, Dokument, 5 Fehlerfälle, Ton-Prüfsumme (134 Medien, 46 MB); Nachtrag 7a: 9 Prüfbilder für die Metadaten, Sollwerte von getMetadata je Bild (143 Medien); Nachtrag 7b: gültige Zeiten in der GPX-Spur D08, Sollwerte der Spur; Nachtrag 7c: Sollwerte zum Text der Dokumente |
| 3 | ORDX-Kern: Formaterkennung, Eigenschaften | erledigt · 3a: Engine-Fundament und Formaterkennung (Selbsttest 103 OK, 0 Fehler; Manifest-Abgleich 87/87) · 3b erledigt: Bildleser für 12 Formate, Dekoder, Pixel-Prüfsumme, `ORDX_IMAGE` (Selbsttest 92: 124 OK, 0 Fehler, Manifest-Abgleich 107/107; 93: 153/153, 40 Pixel-Prüfsummen gleich) · 3c erledigt: Ton (WAVE, AUFF, AIFF, AIFC), Film (AVI, QuickTime, MP4), Dokument (PDF, Text), `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC`, comments als XML, Engine 0.3.0 (Selbsttest 0 Fehler; Manifest-Abgleich 134/134; 94: 155 OK, 31 Ton- und Pixel-Prüfsummen gleich) |
| 4 | Laden und Befüllen | erledigt · Plan und Entscheidungen in [KONZEPT.md](doc/KONZEPT.md), Abschnitt „Stufe 4“ · 4a gebaut: ORDX 0.4.0 mit `import`, `importFrom`, `export`, Zugriff auf die Quelle und relationaler Schnittstelle (`getProperties`, Pakete `ORD_*`), Directory `ORD_DEMO_EXPORT`, Selbsttest Teil 95 ([stufe4a.md](doc/pruefung/stufe4a.md)) – Selbsttest 0 Fehler · 4b gebaut: Lader `KA_LADEN` (92 Medien, Dubletten, relationale Spur `KA_ROH`, Ladeprotokoll), Selbsttest Teil 96 ([stufe4b.md](doc/pruefung/stufe4b.md)) – 92 Medien in 2,2 s geladen, Selbsttest 0 Fehler (Teil 96 29/29) · 4c gebaut: ORDX 0.4.1 mit Struktur-Beobachter (Blöcke und Befunde an ihrer Stelle, für den Struktur-Inspektor von ORD_Studio C3), gleiche Ergebnisse wie 0.4.0, Erneuern ohne Neuinstallation mit `ordx_aktualisieren.sql` ([stufe4c.md](doc/pruefung/stufe4c.md)) – Strukturfälle 14/14, alle 134 Medien mit und ohne Beobachter gleich; in der Datenbank eingespielt, 92 Medien gleich der Engine außerhalb (ORD_Studio `C3Check`) · 4d gebaut: `KA_LADEN` für den Lade-Leitstand von ORD_Studio D – Abbruchwunsch zwischen zwei Medien, ein Lauf zur Zeit, Auswahl als Vorschau, Medien hinzufügen und entfernen, Selbsttest Teil 97 ([stufe4d.md](doc/pruefung/stufe4d.md)) – eingespielt mit `stufe4d_aktualisieren.sql`, Selbsttest 0 Fehler (Teil 96 29/29, Teil 97 22/22) |
| 5 | Process-Sprache, Thumbnails, Ableitungen | erledigt · Plan und Entscheidungen in [KONZEPT.md](doc/KONZEPT.md), Abschnitt „Stufe 5“ · 5a gebaut: ORDX 0.5.0 mit der Bildwerkstatt – `process`, `processCopy`, die Bildbefehle von `ORD_IMAGE`, Schreiber für alle 12 Bildformate, Selbsttest Teil 98 ([stufe5a.md](doc/pruefung/stufe5a.md)) – außerhalb der Datenbank `WerkstattFaelle` 186/186, Probenlauf 46/46; in der Datenbank eingespielt, Selbsttest 0 Fehler (Teil 98 116 OK; im ersten Lauf behoben: BMP mit RLE und der BMP-Leser von Java 8 in der OJVM) · 5b gebaut: ORDX 0.5.1 mit `applyWatermark` (Text in Hershey-Strichschrift und Bild, alle sechs Formen), `ORD_IMAGE.thumbnail` und dem Paket `ORDX_SI` für die SQL/MM-Thumbnails ([stufe5b.md](doc/pruefung/stufe5b.md)) – außerhalb der Datenbank `WerkstattFaelle` 230/230, Probenlauf 60/60; in der Datenbank eingespielt, Selbsttest 0 Fehler (777 Tests, Teil 98 155 OK) · 5c abgeschlossen: Ableitungsbaum im Küstenarchiv – `KA_ABLEITUNG`, Sicht `KA_ABLEITUNGSBAUM`, Paket `KA_ABLEITEN`, Vorschaubilder und 12 Demo-Ableitungen, Selbsttest Teil 99, ORDX 0.5.2 ([stufe5c.md](doc/pruefung/stufe5c.md)) – Rezeptlauf 12 Rezepte und 52 Vorschaubilder ohne Fehler, Selbsttest ohne Fehler (823 Tests, Teil 99 45/45) |
| 6 | SQL/MM Still Image, Ähnlichkeitssuche | **fertig** · Plan und Entscheidungen in [KONZEPT.md](doc/KONZEPT.md), Abschnitt „Stufe 6“ · 6a: ORDX 0.6.0 mit Durchschnittsfarbe, Farbhistogramm, Farbe nach Position und Textur, Scores und dem vollständigen Paket `ORDX_SI` (alle 39 Funktionen und Prozeduren `SI_…` und die Methoden der Typen), Selbsttest Teil 100 ([stufe6a.md](doc/pruefung/stufe6a.md)) – außerhalb der Datenbank `MerkmalFaelle` 75/75, Merkmallauf 52 Medien und 2704 Vergleiche ohne Fehler; in der Datenbank eingespielt, Selbsttest 0 Fehler (954 Tests, Teil 100 131/131) · 6b: Ähnlichkeit im Küstenarchiv – Merkmale in `KA_BILD.STILLIMAGE` und `KA_VIDEO.STILLIMAGE`, Sicht `KA_BILDMERKMALE`, Paket `KA_AEHNLICH` (Suche nach Medium, fremdem Bild oder Farbe, Farbnamen und Paletten aus COLOR_ADMIN), Selbsttest Teil 101 ([stufe6b.md](doc/pruefung/stufe6b.md)) – in der Datenbank eingespielt, 52 Medien mit Merkmalen, Selbsttest 0 Fehler (988 Tests, Teil 101 34/34) |
| 7 | Metadaten, GPS, Volltext | erledigt · Plan und Entscheidungen in [KONZEPT.md](doc/KONZEPT.md), Abschnitt „Stufe 7“ · Inventar `install/00_pruefung/44_inventar_stufe7.sql` (als SYS), Befunde in [stufe7.md](doc/pruefung/stufe7.md) · Nachläufe `45_nachlauf_stufe7.sql` und `46_nachlauf2_stufe7.sql` (als SYS) · **7a Teil 1** (ORDX 0.7.0, getMetadata, putMetadata, process mit Metadaten): [stufe7a.md](doc/pruefung/stufe7a.md), einspielen mit `install/stufe7a_aktualisieren.sql` (als SYS), dann `stufe7a_ableiten.sql` (als ORD_DEMO) – in der Datenbank eingespielt, Selbsttest 0 Fehler (1017 Tests, Teil 102 29/29) · **7a Teil 2**: Generator-Nachtrag 7a (Prüfbilder P43–P51, Sollwerte von getMetadata im Manifest), `MetadatenFaelle`, Teil 102 gegen die Sollwerte des Generators – Selbsttest 0 Fehler (1059 Tests, Teil 102 44/44) · **7a fertig** · **7b** (Küstenarchiv: `KA_METADATEN`, Positionen, Spur, Suche mit Oracle Spatial, bearbeitetes XMP als Ableitung): [stufe7b.md](doc/pruefung/stufe7b.md), einspielen mit `install/stufe7b_aktualisieren.sql` (als SYS), dann `metadaten.sql` (als ORD_DEMO) – eingespielt, 139 Dokumente, 37 Positionen, 1 Spur; im ersten Selbsttest 4 Fehler (zwei zu `naechste`, zwei in den Prüfungen selbst), berichtigt; zweiter Lauf 0 Fehler (1113 Tests, Teil 103 53 OK, 1 INFO) · **7b fertig** · **7c Teil 1** (ORDX 0.7.1: `ORDX_FORMAT.textauszug` zieht den Text aus TXT, CSV, HTML, RTF, XML, GPX und PDF; Sollwerte vom Generator, Teil 104): [stufe7c.md](doc/pruefung/stufe7c.md), einspielen mit `install/stufe7c_ordx.sql` (als SYS), dann die Messung `47_messung_stufe7c.sql` (als ORD_DEMO) – eingespielt, Selbsttest 0 Fehler (1126 Tests, Teil 104 13/13) · **7c Teil 2** (Text und Sprache je Dokument in `KA_TEXT`, zwei Text-Indizes, `KA_VOLLTEXT`, Suche `KA_SUCHE` mit Ausschnitt und Umkreis): einspielen mit `install/stufe7c_aktualisieren.sql` (als SYS), dann `volltext.sql` (als ORD_DEMO) – eingespielt, 12 Texte und 92 Medien im Index; im ersten Selbsttest 2 Fehler (einer im Test selbst, einer in der Sprachregel), berichtigt; zweiter Lauf 0 Fehler (1173 Tests, Teil 104 60/60) · **7c und Stufe 7 fertig** |
| 8 | Migrationsspur SecureFiles + JSON | **abgeschlossen** · Plan und Entscheidungen in [KONZEPT.md](doc/KONZEPT.md), Abschnitt „Stufe 8“ · Inventar `install/00_pruefung/48_inventar_stufe8.sql` (als SYS, dann ORD_DEMO), Fragen und Befunde in [stufe8.md](doc/pruefung/stufe8.md) · **8a** (Überführen: ORDX 0.7.2 mit `ORDX_MODERN`, `KA_MODERN`, `KA_MODERN_BILD`, `KA_MIGRATION`, Schritt `MODERN`, Selbsttest Teil 105): [stufe8a.md](doc/pruefung/stufe8a.md), einspielen mit `install/stufe8a_aktualisieren.sql` (als SYS), dann `migration.sql` (als ORD_DEMO) – abgeschlossen, 92 Medien und 71 Bilder überführt, SHA-256 gleich, Teil 105 ohne Fehler · **8b** (Vergleichen: `KA_VERGLEICH` mit zehn Fragen, `KA_MODERN_UEBERSICHT`, `KA_PLATZVERGLEICH`, `KA_TROCKENLAUF`, Selbsttest Teil 106): [stufe8b.md](doc/pruefung/stufe8b.md), einspielen mit `install/stufe8b_aktualisieren.sql` (als SYS), dann `vergleich.sql` (als ORD_DEMO) – zehn von zehn Fragen mit derselben Antwort, Selbsttest 1239 Tests, 0 Fehler |
| 9 | Selbsttest, Kompatibilitätsmatrix, Version 1.0 | Plan und Entscheidungen in [KONZEPT.md](doc/KONZEPT.md), Abschnitt „Stufe 9“ · **9a** (Selbsttest als Paket `KA_SELBSTTEST` mit gemerkten Läufen, Matrix `KA_MATRIX`, Teile 107 und 108): [stufe9a.md](doc/pruefung/stufe9a.md), am 22.12.2026 eingespielt, Selbsttest 1313 Tests, 0 Fehler; Matrix 315 Methoden in 412 Fassungen, alle werfen, alle ersetzt, alle in einem Test · **9b** (Version 1.0: ORDX und ORD_DEMO 1.0.0, Selbstauskunft `KA_INFO`, abgelöste Nachträge gelöscht, Protokolle ohne Stufe im Namen): [stufe9b.md](doc/pruefung/stufe9b.md) – **abgeschlossen**: am 22.12.2026 neu installiert und geladen, Selbsttest 1314 Tests, 0 Fehler |

Konzept, Entscheidungen und Stufenplan: [doc/KONZEPT.md](doc/KONZEPT.md)
Was ORDSYS noch kann und was ORDX übernimmt: [doc/KOMPATIBILITAET.md](doc/KOMPATIBILITAET.md), Methode für Methode in `doc/KOMPATIBILITAET_METHODEN.md` (schreibt `install/matrix.sql`)

## Installation

Alle Aufrufe aus dem Repo-Verzeichnis, Protokolle landen in `doc/pruefung/`.

**1. Installieren** – als SYS direkt in der PDB:

```
sqlplus sys@pdborcl as sysdba
@install/install.sql
```

Abgefragt werden: Bestätigung (`JA`), Passwort für ORD_DEMO (verdeckt, steht in keiner Datei), der Medienordner (Enter übernimmt `…\NetBeansProjects\ORD_DEMO\media`) und ab Stufe 4 der Exportordner (Enter übernimmt `…\NetBeansProjects\ORD_DEMO\export`).
**Achtung:** Vorhandene Benutzer ORD_DEMO und ORDX, die öffentlichen Synonyme auf ORDX, die Directories ORD_DEMO_MEDIEN und ORD_DEMO_EXPORT und der Tablespace ORD_DEMO_DATA werden dabei gelöscht und neu angelegt. Alle Verbindungen von ORD_DEMO müssen vorher getrennt sein.

Die Java-Engine kommt als Skript `install/20_ordx/21_ordx_java.sql` mit; es wird beim Build von `java/ORDX_Engine` erzeugt und ist eingecheckt – zum Installieren ist kein Build nötig.

**2. Archiv laden** – als ORD_DEMO (ab Stufe 4b): lädt die 92 Medien aus `media/manifest.json` (73 Archivmedien, 19 Fehlerfälle) über das Paket `KA_LADEN` in die Tabellen, mit Dubletten, relationaler Spur `KA_ROH` und Ladeprotokoll, ab 5c auch mit Vorschaubildern und Demo-Ableitungen (Rezepte aus `media/ableitungen.json`, vom Prüflauf der Engine). Ein erneuter Lauf ersetzt die Medien gleicher Kennung; die Installation (Schritt 1) leert das Archiv wieder.

```
sqlplus ord_demo@pdborcl
@install/laden.sql
```

Teilmengen oder die volle Prüfung direkt: `EXEC ka_laden.laden('F%')`, `EXEC ka_laden.laden(p_tiefe => 'voll')`. Ergebnis je Medium in `KA_MEDIUM` (`status`, `meldung`), Schritte in `KA_LADEPROTOKOLL`, Übersicht in den Sichten `KA_LADESTAND`, `KA_DUBLETTEN`, `KA_ROH_VERGLEICH`.

**3. Selbsttest** – als ORD_DEMO (rollt am Ende alles zurück; ab 5a prüft Teil 98 die Bildwerkstatt mit den Sollwerten aus `media/bearbeitung.json`, die der Prüflauf der Engine schreibt – vorher also in NetBeans `ORDX_Engine` mit Run (F6) laufen lassen; Teil 92 gleicht alle Medien mit `media/manifest.json` ab, Teil 93 prüft `ORDX_IMAGE` und dekodiert alle Bilder, Teil 94 prüft `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC` und dekodiert alle Töne und Filme, Teil 95 prüft `import`, `export`, den Zugriff auf die Quelle und die relationale Schnittstelle auf allen Medien – die Medien müssen also mit dem aktuellen Generator erzeugt sein; Teil 95 schreibt kurz nach `export/` und räumt danach auf; Teil 96 prüft das geladene Archiv gegen das Manifest und meldet ohne geladenes Archiv nur eine INFO-Zeile; ab 4d prüft Teil 97 die neuen Teile von `KA_LADEN` – er lädt und entfernt dabei zwei Medien und räumt seine Läufe wieder ab, während des Selbsttests darf also kein Ladelauf laufen; ab 5c prüft Teil 99 den Ableitungsbaum gegen `media/ableitungen.json`, lädt dabei B41 und B06 neu und räumt ebenso auf; ab 6a prüft Teil 100 die Merkmale und Scores von `ORDX_SI` gegen `media/merkmale.json`, ebenfalls vom Prüflauf der Engine; ab 6b prüft Teil 101 die Merkmale im Archiv und die Suche mit `KA_AEHNLICH`; ab 7a prüft Teil 102 `getMetadata`, `putMetadata` und `process` mit Metadaten gegen `media/metadaten.json` und die Sollwerte des Generators im Manifest – also vorher den Medien-Generator ab Nachtrag 7a laufen lassen; ab 7b prüft Teil 103 die Metadaten im Archiv, Positionen, die Spur von D08 (Manifest ab 7b) und die Suche mit `KA_RAUM`, und legt dabei eine Kopie von B01 an und entfernt sie wieder; ab 9a stehen die Tests als Prozeduren im Schema, das Ergebnis bleibt in `KA_PRUEFLAUF`, und am Ende zeigt `KA_PRUEFSTAND` den Stand je Teil):

```
sqlplus ord_demo@pdborcl
@install/selbsttest.sql
```

**Nur die Engine erneuern** – als SYS: ersetzt `ORDX_INFO` und die Java-Quellen und übersetzt ORDX und ORD_DEMO neu; das geladene Archiv bleibt, `laden.sql` muss nicht erneut laufen. Für Versionen, die sich nur in der dritten Stelle unterscheiden (1.0.0 → 1.0.1: dieselben Ergebnisse); ändert sich die erste oder zweite, bricht das Skript ab, bevor es die Java-Quellen anfasst. Vorher alle Verbindungen von ORD_DEMO trennen (ORD_Studio, SQL Developer). Protokoll `doc/pruefung/ordx_aktualisieren.txt`.

```
sqlplus sys@pdborcl as sysdba
@install/ordx_aktualisieren.sql
```

Einzelne Teile gehen auch ohne Skript, in jeder Sitzung von ORD_DEMO: `EXEC ka_selbsttest.laufen('93,107')`. Was sich gegenüber dem Lauf davor geändert hat: `SELECT * FROM ka_pruefvergleich WHERE wechsel <> 'GLEICH'`.

**Von einem älteren Stand** (0.x, Stufen 1 bis 9a) führt nur die Installation auf 1.0.0: neu installieren und laden (Schritte 1 und 2). Die Nachträge der Stufen (`stufe4d_` bis `stufe9a_aktualisieren.sql`) gibt es seit 1.0.0 nicht mehr; sie stehen in der Versionsgeschichte des Repos. Der Grund: Was im Archiv gerechnet ist, merkt sich die Version von ORDX, und mit einer neuen ersten Stelle gälte alles als veraltet.

**Welche Version?** – in jeder Sitzung von ORD_DEMO:

```sql
SELECT ka_info.version, ka_info.teilstufe, ordx.ordx_info.version, ordx.ordx_info.engine_version FROM dual;
SELECT paket, stand, status FROM TABLE(ka_info.pakete);
```

**Kompatibilitätsmatrix** – als ORD_DEMO: `@install/matrix.sql` ruft jede Methode von Oracle Multimedia einmal und schreibt `doc/KOMPATIBILITAET_METHODEN.md` neu (Zahlen in `doc/pruefung/matrix.txt`).

**Vergleichen** – als ORD_DEMO: `@install/vergleich.sql` lässt sich jederzeit wiederholen. Einzeln: `SELECT * FROM TABLE(ka_vergleich.vergleichen(7))`, `SELECT * FROM TABLE(ka_vergleich.antwort(7, 'MODERN'))`, `SELECT * FROM ka_trockenlauf WHERE wirkung <> 'BLEIBT'`.

**Überführen nachholen** – als ORD_DEMO: `@install/migration.sql` oder `EXEC ka_migration.nachholen` zieht nach, was sich seit dem Laden geändert hat (Titel, bearbeitetes XMP, Ableitungen). Was veraltet ist und warum, zeigt `SELECT kennung, grund FROM ka_modernstand WHERE aktuell = 'NEIN'`.

**Merkmale nachholen** – als ORD_DEMO, für ein geladenes Archiv, dem Merkmale fehlen oder veraltet sind: rechnet Farbe, Histogramm, Position und Textur aller lesbaren Bilder und Standbilder und zeigt eine Übersicht mit ein paar Suchen. Protokoll `doc/pruefung/merkmale.txt`.

```
sqlplus ord_demo@pdborcl
@install/merkmale.sql
```

**Ableitungen nachholen** – als ORD_DEMO, für ein geladenes Archiv: rechnet fehlende oder veraltete Vorschaubilder und Demo-Ableitungen und zeigt den Baum. Protokoll `doc/pruefung/ableiten.txt`.

```
sqlplus ord_demo@pdborcl
@install/ableiten.sql
```

Danach aus ORD_Studio (Modul Laden, Strg+L) oder hier: `EXEC ka_laden.abbrechen` (bricht jeden laufenden Lauf vor dem nächsten Medium ab), `SELECT ka_laden.auswahl('F1%') FROM dual`.

**Deinstallieren** – als SYS: `@install/deinstall.sql` (die Dateien in `media/` und `export/` bleiben).

## Verzeichnisse

```
install/
  install.sql, laden.sql, selbsttest.sql, deinstall.sql   Einstiegspunkte
  ordx_aktualisieren.sql (SYS)                             Engine erneuern ohne Neuinstallation (nur dritte Stelle)
  ableiten.sql, merkmale.sql, metadaten.sql,
  volltext.sql, migration.sql, vergleich.sql
  (ORD_DEMO)                                               Ableitungen, Merkmale, Metadaten, Volltext, KA_MODERN, Vergleich für ein geladenes Archiv
  matrix.sql (ORD_DEMO)                                    Kompatibilitätsmatrix, schreibt doc/KOMPATIBILITAET_METHODEN.md
  00_pruefung/    Prüfskripte, Inventare und Messungen (legen höchstens Testobjekte an und räumen sie weg)
  10_fundament/   Vorabprüfung, Aufräumen, Tablespace, Benutzer, Directory
  20_ordx/        Code-Schema ORDX: Java-Engine (21, erzeugt), PL/SQL-API, Rechte
  30_ord_demo/    Daten-Schema ORD_DEMO: Sequenzen, Selbstauskunft KA_INFO, Tabellen, Trigger, Sichten,
                  Lader KA_LADEN, Ableitungen KA_ABLEITEN, Ähnlichkeit KA_AEHNLICH,
                  Metadaten KA_META, Raum KA_RAUM, Text KA_VOLLTEXT, Suche KA_SUCHE,
                  ohne Oracle Multimedia KA_MIGRATION, Vergleich KA_VERGLEICH;
                  35 (Text-Indizes) und 36 (Indizes auf KA_MODERN) laufen als ORD_DEMO
  40_selbsttest/  Selbsttest im Schema: Rahmen KA_SELBSTTEST, je Teil eine Prozedur
                  KA_TEST_nn, Matrix KA_MATRIX
  90_pruefung/    Installationsprüfung; die Skripte 91–108 rufen je einen Teil des Selbsttests
java/
  ORDX_Engine/      NetBeans-Projekt: Java-Engine (com.dan.ordx), Prueflauf, SQL-Export
tools/
  MedienGenerator/  NetBeans-Projekt: erzeugt media/ und media/manifest.json
doc/              Konzept, Kompatibilitätsmatrix
doc/pruefung/     Ergebnisse und Protokolle: stufeN… je Stufe, ohne Stufe im Namen der letzte Lauf jedes Skripts (lokal/: Oracle-Quelltexte, nicht eingecheckt)
media/            Medien (erzeugt, nicht eingecheckt); ab 5a auch bearbeitung.json (Sollwerte der Werkstatt), ab 5c ableitungen.json (Rezepte und Sollwerte), ab 6a merkmale.json (Merkmale und Scores), ab 7a metadaten.json, ab 7c texte.json (Text der Dokumente), alle vom Prüflauf
export/           Ziel von export (Directory ORD_DEMO_EXPORT, ab Stufe 4; Inhalt nicht eingecheckt)
```


## Medien erzeugen

`tools/MedienGenerator` in NetBeans öffnen und starten (F6). Der Generator schreibt nach `media/` und legt dort `manifest.json` an. Details: [tools/MedienGenerator/README.md](tools/MedienGenerator/README.md)

## ORDX-Engine (ab Stufe 3)

`java/ORDX_Engine` in NetBeans öffnen. **Clean and Build** (Umschalt+F11) übersetzt die Engine und schreibt `install/20_ordx/21_ordx_java.sql` neu; **Run** (F6) startet den Prüflauf gegen `media/manifest.json` (Protokoll `doc/pruefung/prueflauf.txt`) und ab 5a den Probenlauf der Bildwerkstatt (`media/bearbeitung.json`, Protokoll `doc/pruefung/probenlauf.txt`), ab 5c den Rezeptlauf der Ableitungen (`media/ableitungen.json`, Protokoll `doc/pruefung/rezeptlauf.txt`). Details: [java/ORDX_Engine/README.md](java/ORDX_Engine/README.md)

Beispiele als ORD_DEMO:

```sql
SELECT ordx.ordx_format.erkennen(BFILENAME('ORD_DEMO_MEDIEN', 'bilder/b01_leuchtturm_westerhever_morgen.jpg'))
  FROM dual;
-- {"status":"OK","art":"BILD","format":"JFIF","mime":"image/jpeg","bytes":68876,"endung":"jpg",
--  "breite":1280,"hoehe":720,"inhaltsformat":"24BITRGB","kompression":"JPEG","einzelbilder":1,
--  "exif":true,"xmp":true,"gps":true,"befunde":[],"ordx":"0.5.0"}

DECLARE
  l_bild ORDSYS.ORDImage := ordx.ordx_image.init('FILE', 'ORD_DEMO_MEDIEN',
                                                 'bilder/b04_leuchtturm_travemuende_mittag.png');
BEGIN
  ordx.ordx_image.set_properties(l_bild);        -- wirft ORA-2070x, wenn es kein lesbares Bild ist
  DBMS_OUTPUT.PUT_LINE(l_bild.width || 'x' || l_bild.height || ' ' || l_bild.contentFormat);
  DBMS_OUTPUT.PUT_LINE(ordx.ordx_image.pruefen(l_bild));   -- volle Pruefung mit pixel_sha256
END;
/

DECLARE
  l_ton  ORDSYS.ORDAudio := ordx.ordx_audio.init('FILE', 'ORD_DEMO_MEDIEN',
                                                 'audio/a01_strand_westerhever_brandung.wav');
  l_film ORDSYS.ORDVideo := ordx.ordx_video.init('FILE', 'ORD_DEMO_MEDIEN',
                                                 'video/v01_leuchtturm_westerhever_nacht.avi');
  l_bild BLOB;
BEGIN
  ordx.ordx_audio.set_properties(l_ton, p_set_comments => TRUE);   -- comments: XML mit RIFF-INFO
  DBMS_OUTPUT.PUT_LINE(l_ton.encoding || ' ' || l_ton.samplingRate || ' Hz ' || l_ton.audioDuration || ' s');
  ordx.ordx_video.set_properties(l_film);
  l_bild := ordx.ordx_video.einzelbild(l_film, 1);                  -- JPEG des ersten Einzelbilds
  DBMS_OUTPUT.PUT_LINE(l_film.width || 'x' || l_film.height || ', ' || l_film.numberOfFrames || ' Bilder, ' ||
                       DBMS_LOB.GETLENGTH(l_bild) || ' Byte fuer Bild 1');
  DBMS_LOB.FREETEMPORARY(l_bild);
END;
/

-- ab Stufe 4: import, export und die relationale Schnittstelle
DECLARE
  l_bild ORDSYS.ORDImage := ordx.ordx_image.init;
  l_blob BLOB;
  l_xml  CLOB;
BEGIN
  ordx.ordx_image.import_from(l_bild, 'FILE', 'ORD_DEMO_MEDIEN',
                              'bilder/b01_leuchtturm_westerhever_morgen.jpg');   -- laedt und liest die Eigenschaften
  ordx.ordx_image.export(l_bild, 'FILE', 'ORD_DEMO_EXPORT', 'b01_kopie.jpg');   -- schreibt nach export/
  ordx.ordx_image.import_from(l_blob, 'FILE', 'ORD_DEMO_MEDIEN', 'bilder/b04_leuchtturm_travemuende_mittag.png');
  ordx.ordx_image.get_properties(l_blob, l_xml);                                 -- <ordImageAttributes ...> wie ORD_IMAGE
  DBMS_OUTPUT.PUT_LINE(l_xml);
END;
/

-- ab Stufe 5a: die Bildwerkstatt (Process-Sprache von Oracle)
DECLARE
  l_bild  ORDSYS.ORDImage := ordx.ordx_image.init('FILE', 'ORD_DEMO_MEDIEN',
                                                  'bilder/b04_leuchtturm_travemuende_mittag.png');
  l_klein ORDSYS.ORDImage;
  l_blob  BLOB;
BEGIN
  ordx.ordx_image.process_copy(l_bild, 'maxScale=160 160 fileFormat=JFIF', l_klein);  -- neues lokales Bild
  DBMS_OUTPUT.PUT_LINE(l_klein.fileFormat || ' ' || l_klein.width || 'x' || l_klein.height);   -- JFIF 160x120
  ordx.ordx_image.process(l_klein, 'rotate=90');                                         -- an Ort und Stelle
  ordx.ordx_image.convert(BFILENAME('ORD_DEMO_MEDIEN', 'bilder/b04_leuchtturm_travemuende_mittag.png'),
                          'GIFF', l_blob);                                               -- wie ORD_IMAGE.convert
  DBMS_OUTPUT.PUT_LINE(ordx.ordx_image.befehl('MAXSCALE=80 80, fileformat=png'));        -- fileFormat=PNGF maxScale=80 80
  DBMS_LOB.FREETEMPORARY(l_klein.source.localData);
  DBMS_LOB.FREETEMPORARY(l_blob);
END;
/

-- ab Stufe 5b: Wasserzeichen (wie ORDImage.applyWatermark) und Thumbnails
DECLARE
  l_bild ORDSYS.ORDImage := ordx.ordx_image.init('FILE', 'ORD_DEMO_MEDIEN',
                                                 'bilder/b04_leuchtturm_travemuende_mittag.png');
  l_ziel ORDSYS.ORDImage;
  l_klein ORDSYS.ORDImage;
  l_log  VARCHAR2(4000);
  l_tn   BLOB;
BEGIN
  ordx.ordx_image.apply_watermark(l_bild, 'Küstenarchiv © 2026', l_ziel, l_log,
                                  ORDSYS.ORD_STR_LIST('font_name=Times New Roman', 'font_style=bold',
                                                      'font_size=48', 'text_color=red',
                                                      'position=bottomright', 'transparency=0.7'));
  DBMS_OUTPUT.PUT_LINE(l_ziel.fileFormat || ' ' || NVL(l_log, '(logging leer)'));   -- PNGF (logging leer)
  l_klein := ordx.ordx_si.si_get_thmbnl(l_bild);                                       -- ORDImage, 80x60
  l_tn := ordx.ordx_si.si_get_sized_thmbnl(BFILENAME('ORD_DEMO_MEDIEN',
            'bilder/b04_leuchtturm_travemuende_mittag.png'), 40, 100);                -- Hoehe, Breite: 100x40
  DBMS_OUTPUT.PUT_LINE(l_klein.width || 'x' || l_klein.height || ', ' || DBMS_LOB.GETLENGTH(l_tn) || ' Byte');
  DBMS_LOB.FREETEMPORARY(l_ziel.source.localData);
  DBMS_LOB.FREETEMPORARY(l_klein.source.localData);
  DBMS_LOB.FREETEMPORARY(l_tn);
END;
/

-- ab Stufe 6b: aehnliche Medien im Archiv
SELECT rang, kennung, titel, score, farbe, histogramm, position, textur
  FROM TABLE(ka_aehnlich.zu_medium('B01', p_anzahl => 5));
SELECT rang, kennung, titel, score                          -- Farbe doppelt, Textur gar nicht, nur Leuchttuerme
  FROM TABLE(ka_aehnlich.zu_medium('B01', p_farbe => 2, p_textur => 0, p_sammlung => 'LEUCHTTURM'));
SELECT kennung, titel, score FROM TABLE(ka_aehnlich.zu_farbe('6484B1', 20)) WHERE score = 0;
                                                            -- mindestens 20 Prozent von diesem Blau
SELECT nr, farbe, anteil, name FROM TABLE(ka_aehnlich.farben('B01'));
SELECT rang, name, score FROM TABLE(ka_aehnlich.paletten('B01'));   -- braucht COLOR_ADMIN

-- ab Stufe 6a: Merkmale und Aehnlichkeit, 0 = gleich, 100 = voellig verschieden
DECLARE
  l_a      ORDSYS.SI_StillImage := ordx.ordx_si.merkmalsbild(BFILENAME('ORD_DEMO_MEDIEN',
                                     'bilder/b01_leuchtturm_westerhever_morgen.jpg'));
  l_b      ORDSYS.SI_StillImage := ordx.ordx_si.merkmalsbild(BFILENAME('ORD_DEMO_MEDIEN',
                                     'bilder/b04_leuchtturm_travemuende_mittag.png'));
  l_blau   ORDSYS.SI_ColorHistogram;
  l_suche  ORDSYS.SI_FeatureList;
BEGIN
  l_suche := ordx.ordx_si.si_mk_ftr_list(ordx.ordx_si.si_find_avg_clr(l_a), 1,
                                         ordx.ordx_si.si_find_clr_hstgr(l_a), 2, NULL, 0, NULL, 0);
  DBMS_OUTPUT.PUT_LINE('B04 zu B01: ' || ordx.ordx_si.si_score_by_ftr_list(l_suche, l_b));
  -- mindestens 20 Prozent von diesem Blau? 0 = ja
  l_blau := ordx.ordx_si.si_mk_clr_hstgr(ordx.ordx_si.si_mk_rgb_clr(100, 132, 177), 20);
  DBMS_OUTPUT.PUT_LINE('Blau in B01: ' || ordx.ordx_si.si_score_by_clr_hstgr(l_blau, l_a));
END;
/

-- ab Stufe 5c: Ableitungen im Archiv
DECLARE
  l_id NUMBER;
BEGIN
  l_id := ka_ableiten.ableiten('B05', 'maxScale=400 400 fileFormat=PNGF', 'Klein als PNG');
  l_id := ka_ableiten.wasserzeichen_text('B05', 'Dahmeshöved', 'position=topleft' || CHR(10) || 'text_color=white',
                                         p_eltern => l_id);
  DBMS_OUTPUT.PUT_LINE('neu gerechnet: ' || ka_ableiten.erneuern);   -- alles, was veraltet ist
END;
/
SELECT LPAD(' ', 2 * ebene) || bezeichnung AS baum, rechenweg, format, breite, hoehe, aktuell
  FROM ka_ableitungsbaum WHERE kennung = 'B05' ORDER BY folge;

-- ab Stufe 4b: das geladene Archiv
SELECT kennung, art, status, format, breite, hoehe, dublette_von, meldung
  FROM ka_medium_uebersicht
 ORDER BY kennung;
SELECT kennung, original_kennung FROM ka_dubletten;
SELECT kennung, abweichung FROM ka_roh_vergleich WHERE abweichung IS NOT NULL;
```

## Prüfung der Datenbank (Stufe 0)

Nur lesend. **0b – als SYS:** `@install/00_pruefung/00_pruefung.sql` · **0c – als normaler Benutzer:** `@install/00_pruefung/10_pruefung_benutzer.sql` (die ORDSYS-Methoden laufen mit den Rechten des Aufrufers und enden unter SYS mit ORA-06598).

**Inventar 6 – als SYS, meldet sich selbst als ORD_DEMO an:** `@install/00_pruefung/43_inventar_stufe6.sql` – SI-Typen, Funktionen und COLOR_ADMIN; legt kurz Hilfstabellen an und entfernt sie wieder.

**Inventar 4a – als SYS:** `@install/00_pruefung/40_inventar_stufe4a.sql` – Signaturen aller ORDSYS-Methoden und der Pakete `ORD_*`, Schema `ordimage`, Schreibprobe für den Exportordner (legt kurz ein Hilfs-Directory und eine Hilfsprozedur an und entfernt sie wieder).

**Inventar 5a – als ORD_DEMO:** `@install/00_pruefung/42_inventar_stufe5.sql` – was die OJVM für die Bildwerkstatt kann: Speichergrenzen, ImageIO-Schreiber, Schriften, Laufzeiten der Pixelschleifen, Bildgrößen im Archiv (legt kurz eine Java-Klasse an und entfernt sie wieder).

## Konventionen

- Oracle 21c, PDB `PDBORCL`, SRID 8307
- IDs über Sequence + Trigger
- Java 8 (`--release 8`); Java-Quellen der Engine reines ASCII, ohne Default-Methoden, ohne `switch` und `valueOf` auf Enums, ohne Zyklen zwischen Quellen und ohne Zeilen, die mit `@` oder `#` beginnen (SQL*Plus, siehe [KONZEPT.md](doc/KONZEPT.md))
- SecureFiles ohne COMPRESS/DEDUPLICATE (die erfordern die Option Advanced Compression)
- SQL-Dateien sind reines ASCII (Umlaute als ae/oe/ue), damit sie in jedem Client gleich laufen
