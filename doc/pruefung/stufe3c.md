# Stufe 3c – Ton, Film, Dokument, ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC (Engine 0.3.0)

Stand 20.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 3c“.

> **Ergebnis außerhalb der Datenbank: bestanden.** Prüflauf **134 von 134** (1.895 Vergleiche, `tiefe=voll`), auch mit `tiefe=struktur` 134/134; Gegenprobe mit ffmpeg/ffprobe, pdfinfo und qpdf ohne Abweichung; Grenzfälle Ton/Film/Dokument 33/33, Bild 36/36, Erkennung 43/43; Belastungstest 73.226 Läufe ohne internen Fehler.
>
> **In der Datenbank: bestanden.** Installation ohne Fehler (67 Java-Quellen, alle Objekte gültig, Engine 0.3.0); Selbsttest **0 Fehler**: Teil 91 24/24, Teil 92 152 OK + 1 INFO (Manifest-Abgleich 134/134), Teil 93 158/158, Teil 94 155 OK + 4 INFO – mit allen 31 Ton- und Pixel-Prüfsummen der vollen Prüfung gleich dem Soll. Protokolle: [stufe3c_install.txt](stufe3c_install.txt), [stufe3c_selbsttest.txt](stufe3c_selbsttest.txt).

## Was 3c liefert

| Teil | Inhalt |
|---|---|
| Generator-Nachtrag | 10 Prüftöne, 6 Prüffilme, 6 Prüfdokumente (P21–P42) in `media/varianten/`, 5 Fehlerfälle F15–F19; `ton_sha256` für 28 Medien, `pixel_sha256` für 3 verlustfreie Filme; neue Sollschlüssel für Filme (`bildrate_genau`, `farben`, `aufloesung`, `bitrate`, `ton_kompression`) und PDF (`pdf_version`, `fassungen`); `kompression` der Archivklänge nach Oracle berichtigt (siehe unten). Manifest-Stand 3c, 134 Medien |
| Tonleser | Paket `com.dan.ordx.ton`: WAVE (auch WAVE_FORMAT_EXTENSIBLE, `fact`, `LIST/INFO`, ungerade Blöcke ohne Füllbyte), AUFF (Kodierungen 0–27 mit Oracles Kennungen, Länge „unbekannt“, Anmerkung), AIFF und AIFC (80-Bit-Abtastrate, Textblöcke, `sowt`, `fl32`, `fl64`, `ulaw`, `alaw` …) |
| Filmleser | Paket `com.dan.ordx.film`: AVI (`avih`, `strh`/`strf`, `strn`, `LIST/INFO`, `movi` mit `rec`-Listen, `idx1` relativ oder absolut, OpenDML `indx`/`ix00`, `RIFF AVIX`), QuickTime/MP4 (64-Bit-Atome, `mvhd`, `tkhd`, `elst`, `mdhd`, `hdlr`, `stsd` Bild und Ton v0/v1/v2, `esds`, `stts`, `stsc`, `stsz`, `stco`/`co64`, `udta` ©-Texte in Mac Roman, `meta`/`ilst`, ©xyz als GPS) |
| Dokumentleser | Paket `com.dan.ordx.dokument`: PDF (Querverweistabelle und -strom, Objektströme, inkrementelle Fassungen, Linearisierung, Wiederherstellung ohne Querverweise, Seitenbaum, Infoverzeichnis, XMP, Verschlüsselung, Filter Flate mit PNG/TIFF-Prädiktor, ASCIIHex, ASCII85, RunLength), Sprache aus HTML, XML, RTF und PDF, Wohlgeformtheit von XML/GPX (SAX, ohne externe Entitäten) |
| Dekoder | Abtastwerte: PCM 8/16/24/32 Bit (LE/BE, signed/unsigned), Gleitkomma 32/64 Bit, µ-law, A-law; Einzelbilder: JPEG (ImageIO), DIB 8/24/32 Bit, QuickTime `raw ` |
| comments | `com.dan.ordx.xml.MediumXml`: Ergebnis als XML im Namensraum `urn:ordx:medium:1` |
| PL/SQL | neu `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC`, intern `ORDX_KOMMENTAR`; `ORDX_FORMAT` mit Ton-Prüfsumme, XML (`analysieren(…, p_xml)`), `einzelbild`, `wert`; `ORDX_SOURCE.get_content_in_lob`; `ORDX_ENGINE` mit Ablagen für Pixel, Ton und XML und `einzelbild_blob/_bfile`; Sicht `ORDX_FORMATE` mit Spalte `NAME` |
| Befunde | 29 neue Codes `ORDX-0301` … `0309`, `0401` … `0413`, `0505` … `0511` |
| Selbsttest | 92 vergleicht alle Schlüssel aller 134 Medien; 93 kennt F15–F19; neu 94: Ton, Film, Dokument |
| Engine | **0.3.0**, 67 Java-Quellen (vorher 42) |

## Prüfdateien (`media/varianten/`, Nachtrag 3c)

| ID | Variante | Format | `compressionType` | Kanäle, Rate, Bit | Prüft |
|---|---|---|---|---|---|
| P21 | WAV, WAVE_FORMAT_EXTENSIBLE | WAVE | MS_PCM | 2, 48.000 Hz, 24 | Unterformat-GUID, 24 Bit |
| P22 | WAV Gleitkomma mit `fact` | WAVE | IEEE_FLOAT | 1, 22.050 Hz, 32 | Gleitkomma → 16 Bit |
| P23 | WAV µ-law | WAVE | MULAW | 1, 8.000 Hz, 8 | G.711 |
| P24 | WAV A-law | WAVE | ALAW | 1, 8.000 Hz, 8 | G.711 |
| P25 | WAV IMA-ADPCM | WAVE | DVI_ADPCM | 1, 22.050 Hz, 4 | Eigenschaften ohne Dekoder; VOLL: WARNUNG (ORDX-0305) |
| P26 | WAV mit ungeradem `LIST` und Füllbyte | WAVE | MS_PCM | 1, 16.000 Hz, 16 | Füllbyte; gleiche Abtastwerte wie P30 |
| P27 | AU A-law, Datenlänge „unbekannt“ (0xFFFFFFFF) | AUFF | ALAW | 1, 8.000 Hz, 8 | Länge bis Dateiende |
| P28 | AU linear 8 Bit Stereo | AUFF | LINEAR | 2, 11.025 Hz, 8 | 8 Bit signed |
| P29 | AIFF 24 Bit | AIFF | TWOS | 2, 44.100 Hz, 24 | 24 Bit big endian |
| P30 | AIFC `sowt` mit FVER | AIFC | SOWT | 1, 16.000 Hz, 16 | little endian in AIFC |

| ID | Variante | Format | `compressionType` | Größe | Bildrate | Prüft |
|---|---|---|---|---|---|---|
| P31 | AVI NTSC-Bildrate mit Ton | AVI | MJPG | 320 × 180 | 30000/1001 → 30 | dwRate/dwScale, Rundung, Ton |
| P32 | AVI DIB 8 Bit mit 64-Farben-Palette, 72 dpi | AVI | `DIB ` | 150 × 90 | 4 | Palette, `numberOfColors` 64, `frameResolution` 72, Pixel-Prüfsumme |
| P33 | AVI mit OpenDML-Index statt `idx1` | AVI | MJPG | 256 × 144 | 10 | `indx`/`ix00` |
| P34 | QuickTime: `mdat` vor `moov`, Ton `twos` Stereo | MOOV | jpeg | 320 × 180 | 12 | Reihenfolge, mehrere `stsc`-Läufe, Edit-Liste |
| P35 | QuickTime `raw ` mit `co64` | MOOV | `raw ` | 128 × 72 | 6 | 64-Bit-Verweise, Pixel-Prüfsumme |
| P36 | MP4 (`isom`) mit `mp4v`/JPEG und iTunes-Metadaten | MP4 | mp4v | 256 × 144 | 12 | `esds`, `meta`/`ilst`, GPS (©xyz) |

| ID | Variante | Format | Zeichensatz, Zeilenende | Sprache aus | Prüft |
|---|---|---|---|---|---|
| P37 | PDF 1.5 mit Objektströmen und Querverweis-Strom | PDF | – | `/Lang (de-DE)` | 3 Seiten, Flate mit PNG-Prädiktor |
| P38 | PDF mit inkrementeller Änderung | PDF | – | `/Lang (de)` in Fassung 2 | `fassungen` 2, `/Prev` |
| P39 | Text UTF-16LE mit BOM | TXT | UTF-16LE, CRLF | – (Stufe 7) | UTF-16 |
| P40 | XML in ISO-8859-1 | XML | ISO-8859-1, LF | `xml:lang="de"` | Deklaration, Sprache |
| P41 | HTML in Windows-1252 | HTML | windows-1252, CRLF | `<html lang="de">` | Sprache |
| P42 | RTF mit `\uN`-Unicode | RTF | windows-1252, CRLF | `\deflang1031` | Windows-Sprachkennung |

## Fehlerfälle F15–F19

| ID | Fall | Erwartung | ORDX |
|---|---|---|---|
| F15 | PDF ohne Querverweistabelle und trailer (vor `xref` abgeschnitten) | WARNUNG | Objekte selbst gesucht (ORDX-0506); poppler und qpdf geben hier auf |
| F16 | QuickTime: letzter `stco`-Eintrag zeigt hinter das Dateiende | FEHLER (ORA-20704) | ORDX-0404 |
| F17 | AIFF ohne `SSND`, `COMM` nennt Tonrahmen | FEHLER (ORA-20704) | ORDX-0303 |
| F18 | AU: Datenversatz hinter dem Dateiende | FEHLER (ORA-20704) | ORDX-0304 |
| F19 | XML mit fehlendem Endelement | WARNUNG | ORDX-0508 (als Text lesbar) |

F08 (WAV abgeschnitten) und F10 (AVI ohne Index) prüfen Prüflauf und Selbsttest jetzt mit ihrem Status (WARNUNG); offen bleibt nur F14 (Dublette, Stufe 4).

## Ton-Prüfsumme

`ton_sha256` = SHA-256 über **alle Abtastwerte als 16 Bit signed little endian**, Kanäle verschränkt (wie in WAV). So hängt die Summe nicht vom Container ab: P26 (WAV) und P30 (AIFC `sowt`) haben dieselbe.

- **mehr als 16 Bit:** die oberen 16 Bit (24 Bit: die beiden höchsten Bytes)
- **8 Bit unsigned** (WAV): (v − 128) · 256; **8 Bit signed** (AU, AIFF): v · 256
- **µ-law, A-law:** nach G.711 (Referenz `g711.c`) zu 16 Bit
- **Gleitkomma:** v · 32768, gerundet (`Math.rint`), auf −32768 … 32767 begrenzt
- **ohne Dekoder** (IMA-ADPCM, G.721 …): keine Summe; VOLL meldet ORDX-0305 (WARNUNG)
- **Filme:** die Tonspur nach denselben Regeln

In der Datenbank schreibt Java die Werte in einen temporären BLOB (`ton_bytes` im JSON), `DBMS_CRYPTO` rechnet. Die Pixel-Prüfsumme der Filme folgt den Regeln von 3b und gilt für das erste Einzelbild verlustfreier Filme (DIB, `raw `).

## comments als XML

`set_properties(…, p_set_comments => TRUE)` schreibt nach `comments`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<medium xmlns="urn:ordx:medium:1" ordx="0.3.0" status="OK">
  <art>AUDIO</art>
  <format>WAVE</format>
  <mime>audio/x-wav</mime>
  <bytes>3528456</bytes>
  <endung>wav</endung>
  <eigenschaften>
    <eigenschaft name="kodierung">PCM_SIGNED</eigenschaft>
    <eigenschaft name="kompression">MS_PCM</eigenschaft>
    <eigenschaft name="kanaele">2</eigenschaft>
    <eigenschaft name="abtastrate">44100</eigenschaft>
    <eigenschaft name="bits">16</eigenschaft>
    <eigenschaft name="einzelwerte">882000</eigenschaft>
    <eigenschaft name="dauer_ms">20000</eigenschaft>
    <eigenschaft name="dauer_s">20</eigenschaft>
    <eigenschaft name="metadaten">RIFF-INFO</eigenschaft>
    <eigenschaft name="zeichensatz">ISO-8859-1</eigenschaft>
  </eigenschaften>
  <metadaten quelle="RIFF-INFO" zeichensatz="ISO-8859-1">
    <feld id="INAM" name="titel">Brandung am Westerheversand</feld>
    <feld id="IART" name="kuenstler">Küstenarchiv ORD_DEMO</feld>
    <feld id="IPRD" name="album">Strand und Dünen</feld>
    …
    <feld id="ISFT" name="software">ORD_DEMO MedienGenerator</feld>
  </metadaten>
</medium>
```

Quellen der Metadaten: `RIFF-INFO`, `AU-ANMERKUNG`, `AIFF-TEXT`, `AVI-STRN`, `QT-UDTA`, `MP4-ILST`, `PDF-INFO`, `XMP`. Die Texte stehen im richtigen Zeichensatz dekodiert; Zeichen, die XML 1.0 nicht erlaubt, fallen weg. Ohne `p_set_comments` und bei Status FEHLER bleibt `comments` unverändert. Ein `comments` aus einer Tabelle (ohne Sperre) ersetzt `set_properties` durch einen temporären CLOB; gespeichert wird wie bei allen Attributen erst mit `UPDATE`.

## Kennungen und Einheiten

| Attribut | WAVE | AUFF | AIFF/AIFC | AVI | MOOV/MP4 |
|---|---|---|---|---|---|
| `format` | WAVE | AUFF | AIFF, AIFC | AVI | MOOV, MP4 |
| `encoding` = `compressionType` (Ton) | MS_PCM, IEEE_FLOAT, MULAW, ALAW, DVI_ADPCM, MS_ADPCM … | LINEAR, MULAW, ALAW, FLOAT, DOUBLE, ADPCM_G721 … (Codes 0–27) | TWOS; AIFC: Kennung in Großbuchstaben (NONE, SOWT, FL32, ULAW …) | – | Ton (nur MP4/M4A ohne Bild): Kennung aus `stsd` in Großbuchstaben |
| `compressionType` (Film) | – | – | – | FourCC aus `strf`, groß (MJPG, `DIB `) | Kennung aus `stsd` (jpeg, `raw `, mp4v) |

Dauer in ganzen Sekunden (kaufmännisch gerundet), genau in `dauer_ms`; Bildrate gerundet, genau in `bildrate_genau`; `bitRate` aus der Summe der Datenblöcke aller Spuren geteilt durch die Dauer. Die Kodierung nach Java Sound (`PCM_SIGNED`, `PCM_FLOAT`, `ULAW` …) steht als `kodierung` im JSON und im XML.

## Neue Befunde

| Code | Stufe | ORA | Bedeutung |
|---|---|---|---|
| ORDX-0301 | FEHLER | 20704 | Tonkopf unvollständig oder ungültig |
| ORDX-0302 | WARNUNG | – | Tondaten kürzer als angegeben (abgeschnitten) |
| ORDX-0303 | FEHLER | 20704 | Tondaten fehlen (`data`/`SSND`) |
| ORDX-0304 | FEHLER | 20704 | Struktur fehlerhaft (Verweise, Längen) |
| ORDX-0305 | WARNUNG | – | Tondaten nicht dekodiert (Kodierung ohne Dekoder) |
| ORDX-0306 | WARNUNG | – | Metadaten fehlerhaft |
| ORDX-0307 | OK (Hinweis) | – | Kopfangabe weicht ab (z. B. `fact`) |
| ORDX-0308 | OK (Hinweis) | – | Daten nach dem Ende der Tondaten |
| ORDX-0309 | FEHLER | 20706 | Variante nicht unterstützt |
| ORDX-0401 | FEHLER | 20704 | Filmkopf unvollständig oder ungültig |
| ORDX-0402 | WARNUNG | – | Index fehlt (Bilder aus `movi` gezählt) |
| ORDX-0403 | WARNUNG | – | Containerlänge zeigt über das Dateiende |
| ORDX-0404 | FEHLER | 20704 | Verweis hinter das Dateiende |
| ORDX-0405 | OK (Hinweis) | – | Kopfangabe weicht ab (z. B. Bildzahl in `avih`) |
| ORDX-0406 | WARNUNG | – | Einzelbilder nicht dekodiert (Kompression ohne Dekoder) |
| ORDX-0407 | FEHLER | 20704 | Einzelbild nicht dekodierbar |
| ORDX-0408 | WARNUNG | – | Metadaten fehlerhaft |
| ORDX-0409 | OK (Hinweis) | – | Daten nach dem Ende |
| ORDX-0410 | FEHLER | 20704 | Struktur fehlerhaft |
| ORDX-0411 | WARNUNG | – | Tonspur nicht dekodiert |
| ORDX-0412 | FEHLER | 20706 | Variante nicht unterstützt |
| ORDX-0413 | FEHLER | 20707 | Einzelbild n gibt es nicht (1 bis Anzahl) |
| ORDX-0505 | FEHLER | 20704 | PDF-Struktur unbrauchbar (Katalog fehlt, Seitenbaum mit Zyklus …) |
| ORDX-0506 | WARNUNG | – | Querverweise fehlen oder sind fehlerhaft, Objekte selbst gesucht |
| ORDX-0507 | WARNUNG | – | PDF verschlüsselt: Eigenschaften gelesen, Inhalt nicht |
| ORDX-0508 | WARNUNG | – | XML nicht wohlgeformt |
| ORDX-0509 | OK (Hinweis) | – | PDF mit n Fassungen (inkrementelle Änderungen) |
| ORDX-0510 | OK (Hinweis) | – | Kopfangabe weicht ab (z. B. `/Count`, `%%EOF` fehlt) |
| ORDX-0511 | WARNUNG | – | Metadaten fehlerhaft (Infoverzeichnis, XMP) |

## Prüfungen außerhalb der Datenbank (Container)

| Prüfung | Ergebnis |
|---|---|
| Generator 3c | 134 Medien, 46,3 MB; die 107 Medien aus 3b Byte für Byte gleich (die Archivfilme ebenfalls) |
| Gegenprobe Ton mit **ffmpeg/ffprobe** (alle Klänge, Prüftöne, Filmtonspuren) | Eigenschaften ohne Abweichung; ffmpeg-dekodiertes s16le ergibt **28 von 28** `ton_sha256` (µ-law, A-law, Gleitkomma, 24 Bit, AU 8 Bit, AIFC `sowt`, Filmton); P25 dekodiert ffmpeg (ORDX nur Eigenschaften) |
| Gegenprobe Film mit ffprobe | Größe, Bildzahl, Bildrate, Dauer, Ton ohne Abweichung; erstes Einzelbild als RGBA = `pixel_sha256` bei V06, P32, P35; P36 dekodiert als MJPEG |
| Gegenprobe Dokumente | pdfinfo/qpdf: P37 (3 Seiten, 1.5), P38 (Fassung 2), D09, D10 in Ordnung; F15 bei beiden nicht lesbar; `file`/xmllint: Zeichensätze P39–P42 bestätigt, F19 nicht wohlgeformt; pandoc liest P42 (€ richtig) |
| Prüflauf `Prueflauf` (F6), `tiefe=voll`, Java 21 | **134 von 134**, 1.895 Vergleiche, 2 s. Nicht verglichen: `sprache` bei 8 Dokumenten ohne Sprachangabe (Stufe 7); Status von F14 (Stufe 4) |
| Prüflauf mit `tiefe=struktur` (wie Teil 92) | 134 von 134, 1.824 Vergleiche, nichts offen |
| Grenzfälle Ton/Film/Dokument `test/.../MedienFaelle.java` | **33 von 33**: WAV mit INFO vor `fmt`, Latin-1 und Steuerzeichen, zu lange `data`, MS-ADPCM, AU G.721 und Kodierung 99, AIFF 8 Bit, AIFC fl32/ulaw, MP4 nur mit Ton (`audio/mp4`), PDF mit `/Count`-Abweichung, Seitenbaum-Zyklus, Verschlüsselung, `/Lang` in UTF-16, Linearisierung, ohne Querverweise; Sprache aus HTML, XML (`x-default` übersprungen), RTF; XML mit externer Entität |
| Grenzfälle Bild `BildFaelle.java` | 36 von 36 |
| Grenzfälle Erkennung `ErkennungsFaelle.java` | **43 von 43**. Drei Fälle aus 3a nutzten Signatur-Stummel (MP4, AIFC, WAV) mit der Erwartung „nicht unterstützt“ bzw. OK; seit 3c sind die Formate unterstützt und die Stummel beschädigt – die Fälle prüfen das jetzt, dazu ein gültiges Kleinst-WAV, M4A und 3GP |
| Belastungstest: 63 Ton-, Film- und Dokumentdateien (Archiv, Prüfdateien, Fehlerfälle) je bis zu 124-mal abgeschnitten und 400-mal mit zufällig veränderten Bytes (Schwerpunkt Kopf), STRUKTUR und VOLL, bei Filmen zusätzlich `einzelbild` | **73.226 Läufe, kein interner Fehler, keine Ausnahme, keiner über 3 s**; jedes `comments`-XML wohlgeformt. Zwei frühere Läufe fanden zwei Lücken (siehe unten) |
| SQL-Export | 67 Quellen, Regeln eingehalten; aus dem erzeugten SQL zurückgewonnen und übersetzt: dieselben 90 Klassen; keine versteckten Hilfsklassen (`Name$1`) außer der bekannten in `PufferQuelle` |

Nicht im Container möglich: ein Lauf unter Java 8 (kein JDK 8 erreichbar) und das Übersetzen gegen das echte `ojdbc11.jar` (Maven Central gesperrt). Die Engine wird mit `--release 8` gebaut; die Methoden von `oracle.sql.CLOB`, die ORDX nutzt (`setString`, `truncate`), gibt es dort seit 10g. Den Java-8-Lauf übernimmt die OJVM beim Selbsttest.

## Berichtigungen am Manifest

Die Archivklänge bekommen in `kompression` Oracles Kennung statt der Kodierung nach Java Sound; die Dateien bleiben gleich:

| Klänge | vorher | jetzt |
|---|---|---|
| A01, A03, A06, A08, A09, A11, A13 (WAV) | NONE | **MS_PCM** |
| A02, A05, A10, A14 (AIFF) | NONE | **TWOS** |
| A04, A12 (AU µ-law) | ULAW | **MULAW** |
| A07, A15 (AU PCM) | NONE | **LINEAR** |

Neu im Soll der Archivmedien: `ton_sha256` (15 Klänge, V01, V05), `pixel_sha256` (V06), bei Filmen `bildrate_genau`, `farben`, `bitrate`, `ton_kompression` und `aufloesung` (QuickTime 72 dpi), bei PDF `pdf_version` und `fassungen`.

## Befunde beim Bau

| Befund | Folge |
|---|---|
| Java Sound kennt kein WAVE_FORMAT_EXTENSIBLE mit 24 Bit, liest keine Metadaten und meldet ein abgeschnittenes WAV nicht | eigene Leser und Dekoder; Java Sound wird nicht gebraucht |
| Der Generator zählte für das Merkblatt-PDF (D09) die Fehlerfälle – mit F15–F19 hätte sich D09 geändert | D09 zählt nur F01–F14; alle 107 alten Medien bleiben gleich |
| poppler und qpdf lesen F15 nicht („Couldn’t find trailer dictionary“) | ORDX sucht `n 0 obj` blockweise (1 MB, 64 Byte Überlappung), nimmt Objektströme mit und findet Katalog und Infoverzeichnis |
| Die Zeichenfolge `~'` beendet im SQL-Skript ein Quelltextstück | Export lehnt sie ab (`PdfDatei`, Zeile 391); ASCII85-Ende als Zahl 0x7E |
| Private verschachtelte Klassen (`AtomLeser.Spur`, `.Lauf`, `AviLeser.Lauf`) erzeugen eine versteckte Hilfsklasse `Name$1` | vorsorglich ohne `private` – die OJVM scheiterte in 3a an einer solchen Klasse |
| Belastungstest, 1. Lauf: XML mit erklärtem, aber unbekanntem Zeichensatz (`ISO-8849-1`) ergab ORDX-0902 (Lesefehler) | `UnsupportedEncodingException` ist kein Lesefehler: Hinweis ORDX-0510 (die Erkennung meldet den Zeichensatz schon mit ORDX-0502); `CharConversionException` → ORDX-0508 |
| Belastungstest, 2. Lauf: beschädigter Objektstrom im PDF ergab ORDX-0909 (interner Fehler) | Parser-Ende auch in Objektströmen abgefangen, `/N` und `/First` geprüft; ein unlesbares Infofeld ist ORDX-0511 (WARNUNG), nicht das ganze PDF |
| Drei Fälle der Erkennung aus 3a erwarteten „nicht unterstützt“ für MP4 und AIFC | Fälle auf 3c umgestellt (siehe oben) |
| Ein Prüfton ohne Dekoder (P25) ist mit `tiefe=voll` WARNUNG, mit `tiefe=struktur` OK | Manifest-Schlüssel `erwartung_voll` für den Prüflauf (VOLL) und Teil 94; Teil 92 (STRUKTUR) erwartet OK |

## In der Datenbank (Daniels Rechner, Oracle 21c, PDB PDBORCL)

| Schritt | Ergebnis |
|---|---|
| Generator (F6) | 134 Medien, 46,2 MB, 9,9 s |
| Prüflauf (Java 21) | **134 von 134**, 1.895 Vergleiche, 1,9 s; später verglichen: Status von F14 (Stufe 4), `sprache` bei 8 Dokumenten (Stufe 7) |
| Installation | ohne Fehler: 67 Java-Quellen und 91 Java-Klassen gültig, 11 Pakete mit Rumpf, alle Objekte gültig, alle Medien-LOBs SecureFile, Engine 0.3.0 = PL/SQL 0.3.0 |
| 91 Stufe 1 | 24 von 24 |
| 92 ORDX-Kern | 152 OK, 0 Fehler, 1 INFO: Formatkatalog 27 Einträge (12 im SQL/MM-Katalog), Manifest 3c, **Manifest-Abgleich 134 von 134** (1.824 Vergleiche, 2,2 s), nichts offen; INFO: `sprache` bei 8 Dokumenten erst mit Stufe 7 |
| 93 Bilder | **158 von 158**, auch F15–F19 mit der erwarteten ORA-Nummer |
| 94 Ton, Film, Dokument | **155 OK, 0 Fehler, 4 INFO** (siehe unten) |

Teil 94 im Einzelnen:

| Bereich | Ergebnis |
|---|---|
| AUDIO | `init`, `aus_blob`, Lese- und Setzmethoden, `set_format(NULL)` → ORA-20707, `check_properties_nr` in SQL (1/0), `get_all_attributes` wie erwartet, `get_attribute` (Oracle-Name und JSON-Schlüssel), `get_content_in_lob` (SHA-256 = Soll), alle comment-Methoden einschließlich `load_comments_from_file`, `process_audio_command` → ORA-20706 |
| VIDEO | dasselbe für Filme; `einzelbild` 1 und 96 aus V01 (JPEG, von `ordx_image` als JFIF 640 × 360 gelesen), Nummern 0, 97 und 1.5 → ORA-20707; Einzelbild 1 von V06, P32, P35 als BMP mit **derselben Pixel-Prüfsumme wie der Film**; MP4 aus einem BLOB (P36) |
| DOK | `init`, `set_properties`, `set_format`, `get_content_in_lob`, `pruefen` (PDF: 1 Seite, 1.4, SHA-256 = Soll) |
| XML | comments von A01: Wurzel `medium`, Namensraum `urn:ordx:medium:1`, 8 Metadatenfelder, 1.550 Zeichen; bleibt ohne `p_set_comments` und nach FEHLER (F17) unverändert; V01 mit Bildrate und Tonkompression; D09 mit Titel aus dem PDF-Infoverzeichnis; P42 mit Sprache `de` und Zeichensatz windows-1252 |
| EIGENSCH | ORDAudio 25 von 25 (96 ms), ORDVideo 12 von 12 (106 ms), ORDDoc **134 von 134** Medien aller Arten (414 ms) |
| FEHLER | alle 19 Fehlerfälle für ORDAudio und ORDVideo mit der erwarteten ORA-Nummer; `set_properties` mit `p_ergebnis` wirft nicht |
| VOLL | **53 von 53** Medien, alle Ton- und Pixel-Prüfsummen gleich dem Soll (28 Töne bzw. Tonspuren, 3 Filme), P25 erwartungsgemäß WARNUNG; 6,2 s zusammen, der längste Film (V01, 96 Bilder JPEG mit Ton) 1,1 s; Ton-Prüfsumme auch aus einem BLOB (A01) |

### Befunde aus dem Selbsttest

| Befund | Folge |
|---|---|
| UMFANG (INFO): Von den Methoden in `ALL_TYPE_METHODS` fehlen außer den Stufe-4-Methoden (`import`, `importFrom`, `export`, `openSource`, `closeSource`, `readFromSource`, `writeToSource`, `trimSource`) bei allen drei Typen **`getProperties`** und bei ORDVideo **`getSourceObject`**. `getProperties` ist die statische „relationale Schnittstelle“: Eigenschaften eines BLOB oder BFILE ohne Objekt, als XML in einen CLOB oder in OUT-Parameter (ORDAudio 61, ORDVideo 66, ORDDoc 31 Methoden; vorhanden 52, 56, 22) | offen: `getProperties` gehört zur ORDX-API (Vorschlag: mit Stufe 4); `getSourceObject` ist undokumentiert |
| SCHEMA (INFO): ORDSYS hat 20 XML-Schemata in XML DB – 15 für DICOM und `ord/meta/` `dicomImage`, `exif`, `iptc`, `ordimage`, `xmp`. Für Ton, Film und Dokument gibt es keines | der eigene Namensraum `urn:ordx:medium:1` für comments ist richtig; Schema-Registrierung bleibt Stufe 7 |
| In der Datenbank liegen 91 Java-Klassen, `javac` im Container erzeugt aus denselben 67 Quellen 90 | alle gültig; die OJVM übersetzt selbst und legt eine Klasse mehr an. Beobachten, nichts zu tun |
| Testmeldung: Bei F04, F07, F08 zeigte Teil 94 für ORDAudio „OK FEHLER“ – der Status kam aus dem *nächsten* Aufruf (ORDVideo, ORA-20703), der `letztes_ergebnis` überschrieben hatte. Bewertet wurde richtig | Teil 94 merkt sich den Status der Ton-Analyse vor dem Film-Aufruf; zwei Testnamen über 50 Zeichen gekürzt |
