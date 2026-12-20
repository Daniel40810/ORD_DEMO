# Stufe 3a – OJVM-Rauchtest, Engine-Fundament, Formaterkennung

Stand 20.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 3“.

> **Ergebnis: bestanden.** Installation in Ordnung (20 Java-Quellen, Engine 0.3.0-3a), Selbsttest Stufe 1 **24/24**, Stufe 3a **103 OK, 0 FEHLER, 1 INFO**, Manifest-Abgleich in der Datenbank **87 von 87** (538 Vergleiche, 535 ms). Lauf vom 20.12.2026, 05:17. Protokolle: [stufe3a_install.txt](stufe3a_install.txt), [stufe3a_selbsttest.txt](stufe3a_selbsttest.txt)

## Ergebnis

- **Rauchtest (5 Fassungen):** Die OJVM trägt die Engine. Unterwegs traten drei Stolpersteine auf, alle drei sind gelöst. Dazu kommt ein Tempo-Befund (siehe unten).
- **Prüflauf außerhalb der DB:** **87 von 87** Medien bestanden, 538 Vergleiche, 0,2 s. Art, Format, MIME und Größe stimmen überall, bei den 10 Dokumenten auch Zeichensatz, BOM und Zeilenende. Protokoll: [stufe3_prueflauf.txt](stufe3_prueflauf.txt)
- **Grenzfälle der Erkennung:** 38 von 38 (`test/.../ErkennungsFaelle.java`), darunter UTF-16, windows-1252, XHTML, SVG, MP4, WebP, AIFC, TGA ohne Fußzeile, WBMP, PDF mit Vorlauf und die erwartete Art.
- **Installation in der DB, 1. Lauf:** Abbruch in der Java-Prüfung, weil die OJVM die Hilfsklasse eines `switch` über ein Enum nicht ablegen kann (siehe unten). Behoben, und der SQL-Export prüft die Regel jetzt.
- **Installation 2. Lauf:** in Ordnung, 20 Java-Quellen, Engine 0.3.0-3a. **Selbsttest:** Stufe 1 24/24, Stufe 3a 101 von 104. **Manifest-Abgleich in der DB 87 von 87** (538 Vergleiche, 440 ms). Abweichung: `Enum.valueOf` scheitert in der OJVM (siehe unten). Behoben, der SQL-Export prüft auch das.
- **Installation und Selbsttest, 3. Lauf:** bestanden (siehe oben). Die einzige INFO-Zeile listet die Soll-Schlüssel, die erst 3b/3c liefern.

## OJVM-Rauchtest

Skripte: `install/00_pruefung/30_ojvm_rauchtest.sql` (SYS) und `31_ojvm_rauchtest_benutzer.sql` (ORD_DEMO). Protokolle: [stufe3a_rauchtest_sys.txt](stufe3a_rauchtest_sys.txt), [stufe3a_rauchtest_benutzer.txt](stufe3a_rauchtest_benutzer.txt). [stufe3a_rauchtest_sys_diagnose.txt](stufe3a_rauchtest_sys_diagnose.txt) stammt aus Fassung 3.

### Verlauf

| Fassung | Ergebnis | Befund |
|---|---|---|
| 1 | Teil 1 endet ohne Meldung beim ersten Java-Quelltext | (Ursache erst in Fassung 2 sichtbar) |
| 2 | M1/M2 (kleine Quellen direkt in SQL*Plus) ✅, K1 → `BS-Meldung: No such file or directory`, SQL*Plus beendet sich | SQL*Plus liest die Zeile `@Override` als Skriptaufruf `Override.sql` – auch mitten in einem Block oder Textliteral; `WHENEVER OSERROR EXIT` greift |
| 3 | K1 → ORA-29536 `Encountered "default"` (direkt und per `EXECUTE IMMEDIATE` gleich); K3/K4 ✅ | Der Quellparser der OJVM (erwartet `"#sql"`, also aus SQLJ) kennt keine Default-Methoden |
| 4 | Teil 1 alles grün; Teil 2: Unterordner, ImageIO, Java Sound ✅, aber ORA-29540 „Klasse nicht vorhanden“ – je nach Aufrufreihenfolge | Bei `AUTHID CURRENT_USER` sucht die OJVM die Klasse im Schema des Aufrufers, solange sie nicht schon in der Sitzung geladen ist |
| 5 | 23 OK, 2 erwartete Ausfälle, 10 INFO | Lösung S (öffentliches Synonym + EXECUTE) trägt; Lösung D (DEFINER-Java liest vom Aufrufer geöffnete Datei) scheitert an ORA-22285 |

### Befunde im Einzelnen

| Bereich | Befund | Folge für ORDX |
|---|---|---|
| SQL*Plus | Zeilen, die (nach Leerraum) mit `@` beginnen, sind Skriptaufrufe – überall, auch in Blöcken und Literalen | `SqlExport` lässt reine Annotationszeilen weg und lehnt sonst `@`/`#` am Zeilenanfang ab |
| Kompilieren | M1 3,4 s beim ersten Mal in der PDB, danach 0,02 s; Java direkt und per `EXECUTE IMMEDIATE` verhalten sich gleich | Export per `EXECUTE IMMEDIATE` – Fehler je Quelle abfangbar |
| Quellparser | Default-Methoden: ORA-29536. Lambdas, Streams, Methodenreferenzen (auch in Feldern), try-with-resources, Multi-Catch, Binärliterale, `switch` über String: ✅ | keine Default-Methoden; `SqlExport` prüft das |
| Auflösung | Vorwärtsverweise (K3) und Zyklen (K4) zwischen Quellen: ✅ | Export ordnet trotzdem nach Abhängigkeiten |
| Aufrufspezifikation | Statische Interface-Methode als Einstieg: ORA-29531 (K7) | Einstieg nur über Klassen (`OrdxDb`) |
| Aufruferrechte | `AUTHID CURRENT_USER` → Klassensuche im Schema des Aufrufers (ORA-29540). Mit öffentlichem Synonym und EXECUTE nur für die Einstiegsklasse: ✅; deren interne Verweise brauchen nichts (K3) | `29_ordx_rechte.sql`: Synonym `com/dan/ordx/db/OrdxDb` + EXECUTE an ORD_DEMO; `11_aufraeumen.sql` entfernt öffentliche Synonyme auf ORDX |
| Rechte auf Dateien | ORDX ohne READ: eigenes Öffnen ORA-22285, auch `FILEISOPEN` auf eine vom Aufrufer geöffnete Datei | Entscheidung 7 wie geplant: Engine mit Aufruferrechten, ORDX ohne READ |
| Pfade | `bilder/b01…` und `bilder\b01…` lesbar | ein Directory für alle Medien |
| LOB | BFILE als Strom, in 64- und 8-KB-Blöcken und als BLOB: SHA-256 stimmt mit dem Manifest | `PufferQuelle` mit 64-KB-Blöcken |
| Tempo | SHA-256 in Java: rund 18,5 s für 3,5 MB, unabhängig von der Leseart. Die SHA-Klasse läuft interpretiert | Prüfsumme über `DBMS_CRYPTO` (`ORDX_INTERN`) |
| Übersetzter Code | ImageIO-JPEG: 1,4 s beim ersten Lauf, in der nächsten Sitzung 42 ms. Die OJVM speichert übersetzten Code dauerhaft | häufige Pfade werden schnell |
| ImageIO | JPEG, PNG, GIF (animiert), BMP lesen; verkleinern mit Graphics2D; JPEG und PNG schreiben; auch mit Plattencache | Grundlage für 3b und Stufe 5 |
| Java Sound | WAV, AU (µ-law), AIFF ✅; F07 (AIFF mit ungeradem Block) → `EOFException` | eigene Leser in 3c, wie geplant |
| Fehlerfälle | ImageIO liest das abgeschnittene JPEG F02 ohne Meldung | EOI-Prüfung in 3b, wie geplant |
| Rückgabe | VARCHAR2 aus Java bis 32.767 Byte; 34.000 Byte → ORA-24345 | JSON reines ASCII, höchstens 32.000 Zeichen |
| Umgebung | JDK 1.8.0_301, headless, `file.encoding` UTF-8, Speicher praktisch unbegrenzt | – |

## Installation, 1. Lauf

Das Protokoll dieses Laufs ist vom 3. Lauf überschrieben; die Meldung ist unten wiedergegeben.

17 von 20 Quellen übersetzten sofort. `Erkennung` scheiterte, und damit auch `Ordx` und `OrdxDb`, die davon abhängen. Die Meldung des Compilers lautet:

```
com.dan.ordx.erkennung.Erkennung:573: error: error while writing <anonymous com.dan.ordx.erkennung.Erkennung$1>:
destination for com.dan.ordx.erkennung.Erkennung$1
```

In Zeile 573 stand das Ende eines `switch (f)` über das Enum `Format`. Für einen solchen `switch` erzeugt javac eine versteckte Hilfsklasse `Erkennung$1` mit einer Tabelle (SwitchMap), und genau die legt der Compiler der OJVM nicht ab. Echte anonyme Klassen (`Rauchtest$1`, `PufferQuelle$1`), benannte innere Klassen und Enums sowie `switch` über String, char und Zahlen sind dagegen unproblematisch.

Folge: Der `switch` ist durch `if` ersetzt. `SqlExport` lehnt jede `case`-Marke ab, die ein Bezeichner ist (also ein Enum-Wert), und meldet dabei Datei und Zeile.

## Selbsttest, 2. Lauf

Das Protokoll dieses Laufs ist vom 3. Lauf überschrieben.

- Stufe 1: 24 von 24.
- Stufe 3a: 101 OK, 1 FEHLER, 2 INFO. Engine-Version, Formatkatalog (24 Formate, 12 im SQL/MM-Katalog), `ORDX_SOURCE` (auch `DBMS_CRYPTO` mit 0 ms für 69 KB), fehlende Datei, HTTP-Quelle und ungültige Option verhalten sich wie geplant. **Manifest-Abgleich 87 von 87**: dieselben 538 Vergleiche wie der Prüflauf außerhalb der Datenbank, in 440 ms.
- **Befund:** `tiefe=voll` und `art=AUDIO` wurden als ungültig abgewiesen. Beide Optionen lasen ihren Wert mit `Enum.valueOf`. Das sucht die Konstanten per Reflexion und scheitert in der OJVM mit den Rechten des Aufrufers. `values()` dagegen funktioniert, der Formatkatalog nutzt es. Jetzt suchen `Art.aus` und `Tiefe.aus` mit einer Schleife über `values()`, und der SQL-Export lehnt `X.valueOf(` für Enums der Engine, `Enum.valueOf(` und ein nacktes `valueOf(` in Quellen mit Enum ab.
- Die Prüfung von `pruefen` war nur als INFO durchgerutscht, weil ihr Vergleich NULL ergab. Pflichtprüfungen zählen ein NULL jetzt als FEHLER.

## Engine (java/ORDX_Engine)

- 20 Quellen in der Datenbank (Kern, Erkennung, Quelle, JSON, DB-Adapter), dazu die Werkzeuge `Prueflauf`, `SqlExport` und `JsonLeser`, die nicht in die Datenbank gehen.
- **Erkennung:** starke Signaturen für alle 24 Formate, schwache (TGA ohne Fußzeile, WBMP, PCX, MP3-Rahmen) nur mit passender Endung. Rund 25 bekannte Fremdformate (MP3, MP4, ZIP, WebP, DICOM …) werden mit Namen als „nicht unterstützt“ gemeldet.
- **Endungsregel:** Der Inhalt gewinnt. Eine falsche, fehlende oder unbekannte Endung ist eine WARNUNG. Verspricht die Endung ein Format mit Signatur und der Inhalt ist nur Text, ist das ein FEHLER (F09). Allgemeine Familien-Endungen passen zu jedem Mitglied (`.pnm` zu jedem Netpbm-Bild, `.xml` zu GPX), spezielle nur zum eigenen Format.
- **Text:** BOM (UTF-8/16/32), Steuerzeichen, strenge UTF-8-Prüfung. Bei 8 Bit entscheiden Bytes 0x80–0x9F zwischen windows-1252 und ISO-8859-1. Eine Angabe im Dokument (XML-Deklaration, HTML-meta, RTF `\ansicpg`) hat Vorrang und wird gegen das Bytemuster geprüft.
- **SQL-Export:** prüft ASCII, die SQL*Plus-Regeln, Default-Methoden, `switch` über Enums, `valueOf` auf Enums und eindeutige Namen. Ein Probelauf aus dem erzeugten Skript ergab 20 Quellen, die fehlerfrei übersetzen.

## PL/SQL (Schema ORDX)

| Skript | Inhalt |
|---|---|
| `20_ordx_info.sql` | `ORDX_INFO`: Version 0.3.0-3a, Stufe 3, Teilstufe 3a, Version der Java-Engine |
| `21_ordx_java.sql` | erzeugt: 20 Java-Quellen, Prüfblock auf ungültige Klassen |
| `22_ordx_engine.sql` | `ORDX_ENGINE`: Aufrufe der Java-Engine (intern) |
| `23_ordx_fehler.sql` | `ORDX_FEHLER`: ORA-20701 … 20709, `pruefen(ergebnis)` |
| `24_ordx_intern.sql` | `ORDX_INTERN` (DEFINER): SHA-256 über `DBMS_CRYPTO` |
| `25_ordx_source.sql` | `ORDX_SOURCE`: Fabrik-, Lese- und Setzmethoden von ORDSource, Prüfsumme |
| `26_ordx_format.sql` | `ORDX_FORMAT`: `erkennen`, `analysieren`, `pruefen` für BLOB, BFILE, ORDSource |
| `27_ordx_formate.sql` | Sicht `ORDX_FORMATE` mit Abgleich gegen `SI_IMAGE_FORMATS` |
| `29_ordx_rechte.sql` | öffentliches Synonym der Einstiegsklasse, Rechte an ORD_DEMO |

Weitere Änderungen: ORDX hat kein READ mehr auf `ORD_DEMO_MEDIEN` (`14_directory.sql`), ORDX darf `DBMS_CRYPTO` nutzen (`13_benutzer.sql`), und das Aufräumen entfernt öffentliche Synonyme auf ORDX sowie die Hilfs-Directories des Rauchtests.

## Nächster Schritt

Teilstufe 3b: Bildleser für alle 12 Bildformate mit Strukturprüfung (EOI, CRC, Einzelbilder, Datenlänge), Dekoder für TIFF, Netpbm, TGA und Sun Raster, Pixel-Prüfsumme im Manifest (Generator-Nachtrag), Paket `ORDX_IMAGE` mit `set_properties`/`check_properties`. Damit kommen die Fehlerfälle F02, F05, F11 und F12 in den Abgleich.

## Nebenbei erledigt

- Abgleich des Generator-Laufs aus Stufe 2: Alle 87 Dateien passen zu ihrem Manifest. Filme, Dokumente und Fehlerfälle haben dieselben Größen wie in [stufe2c.md](stufe2c.md).
- Die Byte-Angaben der Klänge in [stufe2b.md](stufe2b.md) sind an den Nachtrag aus 2c angeglichen.
