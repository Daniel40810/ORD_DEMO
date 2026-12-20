# ORD_DEMO – Konzept

Stand: 20.12.2026

## Ziel

Ein Beispielschema, das Oracle Multimedia (ORDSYS) auf Oracle 21c so weit ausreizt, wie es geht – als Datengrundlage für ORD_Studio. Was Oracle entfernt hat, baut ein eigenes Code-Schema nach. Inhalt ist ein **Küstenarchiv** mit Bildern, Tönen, Videos und Dokumenten.

## Ausgangslage

Oracle Multimedia ist seit 19c ohne Support, die Implementierung wurde entfernt. Typen und Pakete stehen weiter im Dictionary, Aufrufe enden in Exceptions. Ganz entfernt wird die Komponente ORDIM erst beim Upgrade auf 26ai.

Befund auf PDBORCL (Details in [pruefung/stufe0a.md](pruefung/stufe0a.md), [pruefung/stufe0b.md](pruefung/stufe0b.md) und [pruefung/stufe0c.md](pruefung/stufe0c.md)):

- ORDIM, JAVAVM, CATJAVA, XML, XDB, CONTEXT und SDO: alle 21.3, VALID
- ORDSYS: 446 Typen, 15 Typ-Bodies, 24 Packages (18 mit Body), keine Java-Klassen
- **Container funktionieren:** ORDSource, ORDImage, ORDAudio, ORDVideo, ORDDoc und SI_StillImage lassen sich anlegen, befüllen und lesen → **Weg A bestätigt**
- OJVM: JDK 1.8.0_301, headless, ImageIO, Java Sound und XML-Parser vorhanden
- PUBLIC hat EXECUTE auf alle ORDSYS-Typen und -Pakete → keine Extra-Rechte nötig
- ORDX ist frei; ORD_DEMO existiert bereits, ist aber leer
- **Keine einzige Methode läuft mehr** (Stufe 0c als ORD_DEMO): alle Konstruktoren mit Logik, alle Lese- und Verarbeitungsmethoden, alle relationalen Pakete und SI-Funktionen werfen `User-Defined Exception` → jede Logik kommt aus ORDX
- Das SQL/MM-Informationsschema (17 Bildformate, Wandlungen, Merkmale, Thumbnail-Formate) ist lesbar und dient ORDX als Katalog

Gegenüberstellung im Detail: [KOMPATIBILITAET.md](KOMPATIBILITAET.md)

## Entscheidungen (20.12.2026)

| Thema | Entscheidung |
|---|---|
| Schemata | getrennt: **ORDX** (Code) und **ORD_DEMO** (Daten), nach dem Muster MDSYS/MDDATA |
| Engine | beides: Kern in der Datenbank (Java in der OJVM + PL/SQL), aufwendige Analysen in ORD_Studio |
| Repo | eigenes Git-Repo `NetBeansProjects/ORD_DEMO` |
| Testdaten | Küstenarchiv (Leuchttürme, Robben, Hafen …), komplett selbst erzeugt |
| DICOM | ausgeklammert |
| Umgebung | Oracle 21c, PDB `PDBORCL`, SRID 8307, IDs per Sequence + Trigger, Java 8 (`--release 8`) |

### Stufe 1 (20.12.2026)

| Thema | Entscheidung |
|---|---|
| Vorhandenes ORD_DEMO | wird bei der Installation gelöscht und mit schlanken Rechten neu angelegt (war leer) |
| Tablespace | eigener Tablespace `ORD_DEMO_DATA` für Tabellen und alle Medien-LOBs |
| Tabellen | eine Tabelle je Medienart + Sicht `ONLINE_MEDIA` im Stil des alten PM-Schemas |
| ORDX | reines Code-Schema ohne Anmeldung (`NO AUTHENTICATION`) |
| Medien | nur der Generator kommt ins Repo, `media/` wird nicht eingecheckt |

Umsetzung dazu:

- Ein Installationslauf als SYS; Objekte in ORDX und ORD_DEMO entstehen über `ALTER SESSION SET CURRENT_SCHEMA`. Kein Passwort steht in einer Datei.
- ORDX ist eine Bibliothek wie ORDSYS: Sie arbeitet auf übergebenen Objekten und kennt die Tabellen von ORD_DEMO nicht.
- Art-Kopplung deklarativ: Jede Detailtabelle hat eine feste Spalte `ART` und einen Fremdschlüssel `(MEDIUM_ID, ART)` auf `KA_MEDIUM`.
- SecureFiles ohne COMPRESS/DEDUPLICATE, weil diese die Option Advanced Compression erfordern.
- Räumliche Metadaten und Indizes für `KA_ORT` folgen erst in Stufe 7.

### Stufe 2 (20.12.2026)

| Thema | Entscheidung |
|---|---|
| Projektform | eigenes NetBeans-Projekt `tools/MedienGenerator`, Paket `com.dan.orddemo.generator`, Kommandozeile, ohne FStyle, Java 8 |
| Manifest | `media/manifest.json` mit Sammlungen, Orten und je Medium den Sollwerten (MIME, Format, Inhalts-/Kompressionsformat, Maße, Bytes, SHA-256, Metadaten) |
| Sonderformate | TIFF, Netpbm, TGA und Sun Raster werden mit erzeugt, damit die ORDX-Leser Prüffälle haben |
| Metadaten | EXIF mit GPS (JPEG) und XMP (JPEG, PNG); kein IPTC |
| Orte | acht Orte mit gerundeten Koordinaten (siehe `Ort.java`) |
| Teilstufen | 2a Grundgerüst, Manifest, Bilder · 2b Audio · 2c Video, Dokumente, Fehlerfälle |

Umsetzung dazu:

- Alle Zufallswerte stammen aus einem festen Startwert je Medium; zwei Läufe erzeugen byte-gleiche Dateien.
- Format-, Inhalts- und Kompressionskennungen folgen Oracle Multimedia (`JFIF`, `PNGF`, `24BITRGB`, `PACKBITS` …).
- EXIF-Texte sind ASCII (Umlaute umschrieben), XMP ist UTF-8.
- Audio (2b): 15 Klänge in WAV, AU und AIFF, eigene Schreiber; Metadaten als RIFF-INFO (ISO-8859-1), AU-Anmerkung (UTF-8) und AIFF-Textblöcke (ASCII). Der Zeichensatz steht im Manifest.
- AIFF-Textblöcke werden auf gerade Länge gebracht, weil Java Sound das Füllbyte sonst nicht überspringt; die spezifikationstreue Variante kommt in 2c als Grenzfall dazu.
- Die Klangsynthese rechnet mit `StrictMath`, damit die Bytes auf jedem Rechner gleich sind. PNG-Bytes können zwischen Java-Installationen abweichen (zlib), Pixel und Metadaten nicht.
- Video (2c): 6 Filme, AVI und QuickTime selbst geschrieben – Motion-JPEG, unkomprimiertes DIB (24 Bit, Zeilen auf 4 Byte aufgefüllt) und zwei AVIs mit PCM-Tonspur; beim Gewitter liegen die Donner im Ton hinter den Blitzen im Bild. Metadaten: RIFF-INFO (AVI), QuickTime-Benutzerdaten mit Ort nach ISO 6709 (MOV).
- Dokumente (2c): 10 Begleittexte in TXT, CSV, HTML, RTF, XML, GPX und PDF, in UTF-8 (mit und ohne BOM), ISO-8859-1 und Windows-1252, mit LF und CRLF. Inhalte fiktiv und als fiktiv gekennzeichnet. Je Dokument stehen Suchbegriffe im Manifest – für den Volltexttest in Stufe 7. PDFs selbst geschrieben, Ströme unkomprimiert (gleiche Bytes überall).
- Fehlerfälle (2c): 14 Dateien, jede mit Fehlerart und Erwartung (`OK`, `WARNUNG`, `FEHLER`) im Manifest – das ist der Prüfmaßstab für die Formaterkennung in Stufe 3 und das Laden in Stufe 4.
- Software-Angabe in allen Medien ohne Stand („ORD_DEMO MedienGenerator“), damit sich Dateien nicht mit jedem Generator-Stand ändern.

## Architektur

```
                 ┌──────────────┐
                 │  ORD_Studio  │  Swing im F-Style, JDBC mit eigenem SQLData-Mapping
                 └──────┬───────┘
              liest     │     ruft auf
          ┌─────────────┴─────────────┐
          ▼                           ▼
   ┌────────────┐    EXECUTE    ┌────────────┐
   │  ORD_DEMO  │ ────────────► │    ORDX    │  PL/SQL-API + Java in der OJVM
   │   Daten    │               │   Engine   │
   └─────┬──────┘               └─────┬──────┘
         │ Spaltentypen               │ füllt und verarbeitet
         ▼                            ▼
   ┌──────────────────────────────────────────┐
   │  ORDSYS (Oracle): ORDImage, ORDAudio,    │
   │  ORDVideo, ORDDoc, ORDSource, SI_*       │
   └──────────────────────────────────────────┘
```

- **Weg A (erwartet):** ORD_DEMO nutzt die ORDSYS-Typen als Spaltentypen. ORDX füllt deren Attribute und übernimmt die Verarbeitung.
- **Weg B (Rückfall):** Taugen die Typen nicht mehr als Container, stellt ORDX eigene Typen mit gleichen Signaturen bereit. Am Aufbau ändert sich nichts.

Zum Namen: Oracle hat seine Quell-Plug-ins früher als `ORDPLUGINS.ORDX_*` geführt (z. B. `ORDX_FILE_SOURCE`). ORDX passt also ins Bild; der Name ist frei (Stufe 0b).

## Funktionsumfang

1. **Typen vollständig:** ORDImage, ORDAudio, ORDVideo, ORDDoc über ORDSource mit den Quellarten LOCAL (BLOB) und FILE (BFILE über DIRECTORY); HTTP nur als Verweis.
2. **Zwei Schnittstellen:** objektbasiert (Methoden der Typen) und relational (BLOB + Pakete im Stil von `ORD_IMAGE`, `ORD_AUDIO` …) nebeneinander.
3. **SQL/MM Still Image:** `SI_StillImage` mit `SI_AverageColor`, `SI_ColorHistogram`, `SI_PositionalColor`, `SI_Texture`; Ähnlichkeitssuche; Abgleich der Farbhistogramme mit den COLOR_ADMIN-Paletten.
4. **Process-Sprache:** Teilmenge der ORDImage-Befehle (scale, rotate, cut, mirror, flip, fileFormat, contentFormat, quantize …) plus Wasserzeichen; Thumbnails; jede Ableitung mit Herkunft und Befehl, daraus ein Ableitungsbaum.
5. **Metadaten:** EXIF, IPTC und XMP als XMLType; GPS-Position als `SDO_GEOMETRY` (8307); CTX-Index auf die Metadaten als Brücke zu CTX Studio.
6. **Migrationsspur:** jedes Medium zusätzlich als SecureFile-BLOB mit Metadaten im JSON-Typ von 21c; Vergleichssichten „klassisch – modern“.
7. **Kompatibilitätsmatrix:** Selbsttest über alle ORDSYS-Methoden mit dem Ergebnis läuft / wirft (mit Fehlercode) / durch ORDX ersetzt.

## Engine-Aufteilung

| In der Datenbank (ORDX) | In ORD_Studio |
|---|---|
| Formaterkennung über Magic Bytes | Wiedergabe von Audio und Video |
| Eigenschaften aller vier Medienarten | Wellenform und Spektrum |
| Thumbnails, Process-Befehle, Wasserzeichen | tiefe Analyse von Videocontainern |
| Farbmerkmale, Textur, Ähnlichkeit | interaktive Vorher/Nachher-Ansichten |
| Metadaten lesen (EXIF, IPTC, XMP) | |

Ob die OJVM Bilder ohne Bildschirm (headless) lesen und schreiben kann, wird zu Beginn von Stufe 3 geprüft. Java 8 bringt keinen TIFF-Reader/-Writer mit; TIFF behandelt ORDX deshalb selbst.

## Küstenarchiv

Sammlungen: Leuchttürme · Robben (Seehund, Kegelrobbe) · Hafen und Schiffe · Strand und Dünen · Wetter und Himmel · Möwen und Seevögel

Alle Medien erzeugt ein eigener Generator (Stufe 2) – reproduzierbar und frei von fremden Rechten.

| Art | Formate | Erzeugung |
|---|---|---|
| Bilder | JPEG (mit EXIF und GPS), PNG, GIF, TIFF, BMP | in Java2D gemalt, maritimer Stil; TIFF und EXIF selbst geschrieben |
| Audio | WAV, AU, AIFF | synthetisch: Brandung, Nebelhorn, Nebelsignal, Möwen, Robben, Glockenboje, Kutter, Sturm, Gewitter, Regen |
| Video | AVI (Motion-JPEG, unkomprimiert, mit Ton), QuickTime | Leuchtfeuer, Brandung, Möwen, Kutter, Gewitter, Robben-Zoom; Container selbst geschrieben |
| Dokumente | TXT, CSV, HTML, RTF, XML, GPX, PDF | Logbuch, Gezeitentafel, Robbenzählung, Begleittexte, Protokoll, Wetterdaten, Wanderstrecke, Merkblatt, Postkarte |
| Fehlerfälle | leer, abgeschnitten, falsche/fehlende Endung, beschädigt, unbekannt, Grenzfall, Dublette | aus Archivmedien abgeleitet |

Umfang mit Stufe 2: 87 Medien (42 Bilder, 15 Klänge, 6 Filme, 10 Dokumente, 14 Fehlerfälle), zusammen 41 MB.

## Datenmodell

### Seit Stufe 1

```
KA_SAMMLUNG 1 ──< KA_MEDIUM >── 0..1 KA_ORT
                     │ (MEDIUM_ID, ART)
      ┌──────────────┼───────────────┬────────────────┐
   KA_BILD       KA_AUDIO        KA_VIDEO        KA_DOKUMENT
   ART='BILD'    ART='AUDIO'     ART='VIDEO'     ART='DOKUMENT'
```

| Tabelle | Inhalt |
|---|---|
| `KA_SAMMLUNG` | Themen (Leuchttürme, Robben, Hafen …) mit Kürzel und Kennfarbe |
| `KA_ORT` | Fundorte mit `SDO_GEOMETRY`, geprüft auf Punkt und SRID 8307 |
| `KA_MEDIUM` | Kopfsatz: Art, Titel, Sammlung, Ort, Aufnahmezeit, Dateiname, Prüfsumme, Status |
| `KA_BILD` | `bild` und `vorschau` (ORDImage), `stillimage` (SI_StillImage) |
| `KA_AUDIO` | `audio` (ORDAudio) |
| `KA_VIDEO` | `video` (ORDVideo), `standbild` (ORDImage) |
| `KA_DOKUMENT` | `dokument` (ORDDoc) |
| Sicht `KA_MEDIUM_UEBERSICHT` | alle Medien flach, Kenndaten direkt aus den ORDSYS-Attributen |
| Sicht `ONLINE_MEDIA` | eine Zeile je Medium mit allen Objektspalten, im Stil von `PM.ONLINE_MEDIA` |

Status eines Mediums: `NEU` → `GELADEN` → `ANALYSIERT` oder `FEHLER`.

### Spätere Stufen

| Tabelle | Inhalt | Stufe |
|---|---|:---:|
| `KA_ROH` | dieselben Medien als nackte BLOBs (relationale Schnittstelle) | 4 |
| `KA_ABLEITUNG` | Herkunft und Process-Befehl jeder Variante | 5 |
| `KA_METADATEN` | EXIF, IPTC, XMP als `XMLType` | 7 |
| `KA_MODERN` | SecureFile-BLOB + `JSON` (Migrationsspur) | 8 |

Offen für Stufe 6: Ob `stillimage` eine Kopie des Bildinhalts trägt oder nur die Merkmale.

## Stufenplan

| Stufe | Inhalt | Ergebnis |
|---|---|---|
| 0 | Prüfung: Komponenten (0a), Inventar und Container-Test als SYS (0b), Methoden-Test als normaler Benutzer (0c) | Ausgangslage, erste Kompatibilitätsmatrix |
| 1 | Fundament: Benutzer ORDX und ORD_DEMO, Rechte, DIRECTORY, Kern-Tabellen, Installations- und Deinstallationsgerüst | leeres, installierbares Schema |
| 2 | Medien-Generator (Java 8, außerhalb der Datenbank) | Küstenarchiv-Medien in `media/` |
| 3 | ORDX-Kern: OJVM-Test, Formaterkennung, Eigenschaften für Bild, Audio, Video, Dokument | Ersatz für `setProperties` |
| 4 | Laden und Befüllen: Import über BFILE, Objekt- und relationale Spur | gefülltes Küstenarchiv |
| 5 | Process-Sprache, Thumbnails, Wasserzeichen, Ableitungsbaum | Ersatz für `process` |
| 6 | SQL/MM Still Image: Merkmale, Ähnlichkeitssuche, COLOR_ADMIN-Brücke | „finde ähnliche Bilder“ |
| 7 | Metadaten: EXIF/IPTC/XMP, GPS als Geometrie, CTX-Index | Karte und Volltext |
| 8 | Migrationsspur: SecureFiles + JSON, Vergleichssichten | klassisch und modern nebeneinander |
| 9 | Selbsttest als Paket, Kompatibilitätsmatrix, Dokumentation | Version 1.0 |

ORD_Studio bekommt einen eigenen Stufenplan, sobald Stufe 4 steht – dann gibt es etwas zu zeigen.

## Offene Punkte

- Stufe 1 ist abgeschlossen (24/24). Ein einmaliger ORA-22288 beim Lesen des Medienordners ließ sich nicht wiederholen – beim Laden in Stufe 4 im Blick behalten.
- Stufe 6: Inhalt von `stillimage` – Kopie des Bildes oder nur Merkmale?
- Stufe 3: Der Sun-Raster-Leser muss die Zeilenauffüllung bei RLE beachten; die Audio-Leser müssen den Zeichensatz der Metadaten je Format beachten und AIFF-Füllbytes überspringen.
- Stufe 3: Java selbst meldet ein abgeschnittenes JPEG (ImageIO) und ein abgeschnittenes WAV (Java Sound) nicht – ORDX muss EOI-Marke bzw. Datenlänge selbst prüfen (Fehlerfälle F02, F08).
