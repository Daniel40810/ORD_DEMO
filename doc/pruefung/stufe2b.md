# Stufe 2b – Medien-Generator: Audio

Stand 20.12.2026. Getestet im Arbeitsbereich von Claude (OpenJDK 21, kompiliert mit `--release 8`); unabhängige Prüfung mit FFmpeg/ffprobe 6.1 und Java Sound (die JDK-eigenen Leser, nicht der Code des Generators).

## Ergebnis

- **15 Klänge, 14,8 MB**; zusammen mit den Bildern 57 Medien, 28,0 MB, Laufzeit rund 4 s
- **ffprobe: alle 15 bestanden** – Container, Codec, Abtastrate, Kanäle, Dauer auf die Millisekunde, Bytes, SHA-256
- **Java Sound: alle 15 gelesen und vollständig dekodiert** – Typ, Kodierung, Abtastrate, Kanäle, Bits und Anzahl Frames wie im Manifest; Spitzenpegel −1,0 dBFS (8-Bit-WAV −1,1 dBFS)
- **Reproduzierbar:** zwei Läufe byte-gleich; ein Lauf nur im Interpreter (`-Xint`, ohne JIT) ebenfalls byte-gleich
- **Bilder unverändert:** alle 42 Bilder byte-gleich zu Stand 2a
- Spektrogramme durchgesehen: Wellenzüge, Nebelhorn mit Nachhall, Zweiton-Gleiten, Möwenrufe und Lachreihen, Robbenstimmen mit Formanten, Glockenschläge, Motortakt, Sturmböen, Donner über Regen

## Katalog

| ID | Titel | Format | Kodierung | Abtastrate | Kanäle | Dauer | Bytes |
|---|---|---|---|---|---|---|---|
| A01 | Brandung am Westerheversand | WAV | PCM 16 Bit | 44.100 Hz | Stereo | 20 s | 3.528.456 |
| A02 | Ostseewellen am Timmendorfer Strand | AIFF | PCM 16 Bit | 44.100 Hz | Stereo | 15 s | 2.646.492 |
| A03 | Nebelhorn im Büsumer Hafen | WAV | PCM 16 Bit | 22.050 Hz | Mono | 12 s | 529.628 |
| A04 | Zweiton-Nebelsignal Westerheversand | AU | µ-law 8 Bit | 8.000 Hz | Mono | 10 s | 80.488 |
| A05 | Nebelsignal Dahmeshöved | AIFF | PCM 16 Bit | 22.050 Hz | Mono | 8 s | 353.282 |
| A06 | Möwenrufe am Niendorfer Hafen | WAV | PCM 16 Bit | 44.100 Hz | Mono | 8 s | 706.036 |
| A07 | Lachende Möwen über Helgoland | AU | PCM 16 Bit | 22.050 Hz | Mono | 6 s | 265.080 |
| A08 | Einzelner Möwenruf (8 Bit) | WAV | PCM 8 Bit | 8.000 Hz | Mono | 3 s | 24.440 |
| A09 | Rufende Heuler in Friedrichskoog | WAV | PCM 16 Bit | 22.050 Hz | Mono | 10 s | 441.440 |
| A10 | Gesang der Kegelrobben auf der Düne | AIFF | PCM 16 Bit | 44.100 Hz | Mono | 12 s | 1.058.872 |
| A11 | Glockenboje vor Travemünde | WAV | PCM 16 Bit | 44.100 Hz | Stereo | 15 s | 2.646.460 |
| A12 | Kutter läuft aus (Niendorf) | AU | µ-law 8 Bit | 8.000 Hz | Mono | 10 s | 80.480 |
| A13 | Sturmwind über Büsum | WAV | PCM 16 Bit | 22.050 Hz | Stereo | 15 s | 1.323.416 |
| A14 | Gewitter über Helgoland | AIFF | PCM 16 Bit | 22.050 Hz | Stereo | 18 s | 1.588.058 |
| A15 | Regen am Strand | AU | PCM 16 Bit | 11.025 Hz | Mono | 10 s | 220.964 |

Bytes: Stand nach dem Nachtrag aus Stufe 2c (= Manifest). In der ersten Fassung dieser Tabelle standen bei elf Klängen 2 bis 4 Bytes mehr; in Stufe 3a angeglichen.

Abgedeckt: 3 Container, 4 Kodierungen (PCM 16 Bit little- und big-endian, PCM 8 Bit unsigned, µ-law), 5 Abtastraten von 8.000 bis 44.100 Hz, Mono und Stereo.

## Metadaten in den Dateien

| Format | Ort in der Datei | Felder | Zeichensatz |
|---|---|---|---|
| WAV | `LIST`/`INFO` zwischen `fmt` und `data` | INAM Titel, IART Archiv, IPRD Sammlung, ICMT Beschreibung, ICRD Datum, IKEY Schlagworte, ICOP Rechte, ISFT Software | ISO-8859-1 |
| AU | Anmerkung im Kopf, `schlüssel=wert`-Zeilen | title, artist, album, comment, date, location, latitude, longitude, keywords, copyright, encoder | UTF-8 |
| AIFF | Textblöcke vor `SSND` | NAME, AUTH, `(c) `, zwei ANNO (Beschreibung; Datum, Ort, Koordinaten, Schlagworte, Software) | ASCII, Umlaute umschrieben |

Der Zeichensatz steht je Medium im Manifest (`soll.zeichensatz`), damit die ORDX-Leser in Stufe 3 richtig dekodieren können.

## Befunde

**1. Java Sound liest AIFF mit ungerade langen Blöcken nicht.** Laut AIFF-Spezifikation zählt das Füllbyte nach einem ungerade langen Block nicht zur Blocklänge. Der `AiffFileReader` des JDK überspringt es nicht und meldet dann `UnsupportedAudioFileException` – mit einer Minimaldatei nachgestellt. Der Generator bringt die Textblöcke deshalb mit einem angehängten Leerzeichen auf gerade Länge. ORD_Studio spielt über Java Sound ab, deshalb ist das für das Archiv die richtige Wahl. **Für 2c:** Eine spezifikationstreue AIFF mit ungeradem NAME-Block kommt als Grenzfall zu den Fehlerfällen – lesbar für FFmpeg und für den eigenen ORDX-Leser, nicht für Java Sound.

**2. µ-law.** Der eigene Kodierer (G.711, Bias 0x84) liefert im Bereich |x| ≤ 32.635 für alle Werte dasselbe wie Java Sound. Darüber übersteuert der Java-Sound-Kodierer und springt auf Werte nahe null; der Generator begrenzt korrekt. Im Archiv kommt das nicht vor, weil alle Klänge bei −1 dBFS enden (höchstens etwa 29.160).

**3. WAV-INFO in ISO-8859-1.** So lesen Windows und der Explorer die Felder richtig. ffprobe erwartet UTF-8 und zeigt die Umlaute deshalb als Ersatzzeichen – das liegt an ffprobe, die Datei ist korrekt.

**4. Stille im 8-Bit-WAV.** A08 enthält vor und nach dem Ruf echte digitale Stille (Bytewert 128). Ein guter Prüffall für Pegel- und Stilleerkennung in ORD_Studio.

**5. Bitgleichheit über Rechner hinweg.** Die Klangsynthese rechnet mit `StrictMath` statt `Math`. `Math.sin`, `exp`, `tanh` usw. dürfen je nach JVM im letzten Bit abweichen, und bei Millionen gerundeter Abtastwerte schlägt das irgendwann auf ein Byte durch. `StrictMath` ist überall bitgleich. Audio ist unkomprimiert, die SHA-256-Werte der Klänge sollten auf deinem Rechner also genau stimmen.

## Noch offen in Stufe 2

- 2c: Video (AVI/Motion-JPEG), Dokumente, Fehlerfälle
- Lauf des Generators auf deinem Rechner über NetBeans (F6) mit Stand 2b

## Nachtrag aus Stufe 2c

Die Software-Angabe in den Klängen lautet jetzt „ORD_DEMO MedienGenerator“ ohne Stand – wie bei den Bildern –, damit sich die Dateien nicht mit jedem Generator-Stand ändern. Dadurch haben sich die Bytes und SHA-256 aller 15 Klänge einmalig geändert (Größe 0 bis 4 Bytes kleiner); die Abtastwerte sind unverändert (FFmpeg-MD5 der dekodierten Daten gleich).
