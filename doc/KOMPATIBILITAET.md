# Kompatibilitätsmatrix ORDSYS ↔ ORDX

Was bietet Oracle Multimedia auf 21c noch, und was übernimmt ORDX?
Stand: 21.12.2026, Stufe 6a (SQL/MM Still Image mit `ORDX_SI`, ORDX 0.6.0) in der Datenbank mit Teil 100 bestanden (131 OK, 0 Fehler); 6b (Ähnlichkeitssuche im Küstenarchiv) ändert an der API nichts, Selbsttest danach 988 Tests ohne Fehler. Stufe 5b (Wasserzeichen und Thumbnails, ORDX 0.5.1) und 5a (Bildwerkstatt, ORDX 0.5.0) in der Datenbank mit Teil 98 bestanden (155 OK, 0 Fehler); 5c (ORDX 0.5.2: Ableitungsbaum im Küstenarchiv, an der API nur NULL-Angaben in `ORDX_FEHLER` und bei comments) abgeschlossen, Selbsttest 823 Tests ohne Fehler (Teil 99 45/45). Davor Stufe 4 (4a: Selbsttest 0 Fehler, Teil 95 mit allen 134 Medien; 4b: das Küstenarchiv mit 92 Medien über ORDX geladen, Teil 96 29/29). Wird mit jeder Stufe fortgeschrieben; in Stufe 9 erzeugt ein Selbsttest-Paket diese Tabelle automatisch.

Legende: ✅ läuft · ❌ wirft `User-Defined Exception` · ◻ noch nicht geprüft

## API

| Bereich | Oracle 21c | ORDX-Ersatz | Stufe |
|---|:---:|---|:---:|
| Typen als Datencontainer (Attribut-Konstruktor, Attribute lesen/schreiben) | ✅ | wird direkt genutzt | 1 |
| Ablage in Tabellen (Objektspalten, LOB im ORDSource, SecureFile) | ✅ | wird direkt genutzt (Selbsttest Stufe 1) | 1 |
| Konstruktoren mit Logik (`ORDImage()`, `ORDImage(BLOB)`, `init()` …) | ❌ | ORDSource: `ordx_source.init`, `aus_blob` ✅ (3a) · Bild: `ordx_image.init`, `init(src_type, …, p_set_properties)`, `aus_blob` ✅ (3b) · Ton, Film, Dokument: `ordx_audio`/`ordx_video`/`ordx_doc.init`, `init(…)`, `aus_blob` (3c) | 3a / 3b / 3c |
| Lese- und Setzmethoden (`getMimeType`, `getWidth`, `isLocal`, `getContent`, `setFormat` …) | ❌ | ORDSource: `ordx_source.is_local`, `get_source_name`, `get_content_length` … ✅ (3a) · Bild: `ordx_image.get_height` … ✅ (3b) · Ton, Film, Dokument: alle `get…`/`set…` von ORDAudio, ORDVideo, ORDDoc, auch `setKnownAttributes`, `getFrameSize`; Setzmethoden setzen `updateTime` und lehnen NULL ab wie Oracle (3c) | 3a / 3b / 3c |
| `setProperties`, `checkProperties` (Bild, Audio, Video, Dokument) | ❌ | Formaterkennung `ordx_format.erkennen` ✅ (3a, Manifest-Abgleich 87/87 in der DB) · Bild: `ordx_image.set_properties`, `check_properties` ✅ (3b, 12 Formate, 62/62 Bilder in der DB) · Ton, Film, Dokument: `ordx_audio`/`ordx_video.set_properties`, `check_properties`, `ordx_doc.set_properties` (3c; Prüflauf 134/134) | 3a / 3b / 3c |
| `setProperties(ctx, setComments => TRUE)`: Eigenschaften als XML in `comments` | ❌ | XML im Namensraum `urn:ordx:medium:1` mit den Metadaten der Datei; Schema-Registrierung in Stufe 7 | 3c / 7 |
| `getAllAttributes`, `getAttribute`, `getContentInLob`, `getContentLength(ctx)` | ❌ | `get_all_attributes` („Name=Wert, …“ in Oracles Reihenfolge), `get_attribute` (anders als Oracle für alle Formate: Oracle-Name oder JSON-Schlüssel), `get_content_in_lob`, `get_content_length` | 3c |
| comment-Methoden von ORDAudio/ORDVideo (`appendToComments` … `getCommentLength`, seit 9.0.1 abgekündigt) | ❌ | alle elf in `ordx_audio`/`ordx_video`; fehlende Angaben (NULL) melden ab 5c ORA-20707 | 3c |
| `getProperties` (statische „relationale Schnittstelle“: Eigenschaften eines BLOB/BFILE ohne Objekt, als XML-CLOB oder OUT-Parameter) | ❌ | `ordx_*.get_properties` je BLOB und BFILE: XML (Bild nach Oracles Schema `ordimage`, sonst ORDX-XML), Attribute einzeln, beides; Formatvorgabe wie bei Oracle ✅ (4a, 134 Medien gleich `setProperties`) | 4a |
| `processAudioCommand`, `processVideoCommand`, `processSourceCommand` (Format- und Quellen-Plugins) | ❌ | nicht vorgesehen: wirft ORA-20706 | – |
| `setProperties(description)` für Fremdbilder (Rohpixel ohne Kopf) | ❌ | nicht vorgesehen bis Stufe 9 | – |
| Lesen über BFILE und Directory `ORD_DEMO_MEDIEN` (Datenbankfunktion, nicht ORDSYS) | ✅ | Grundlage für FILE-Quellen | 1 |
| `import`, `importFrom`, `export` (FILE-Quellen) | ◻ | `ordx_source`/`ordx_*.import`, `import_from`, `export`: Laden über BFILE, Schreiben mit `UTL_FILE` nach `ORD_DEMO_EXPORT`; Bild mit `setProperties` danach, Dokument mit `set_prop`, Ton/Film mit `p_set_properties` (ORDX-Zusatz) ✅ (4a, Rundreisen byte-gleich) | 4a |
| Zugriff auf die Quelle (`openSource`, `closeSource`, `readFromSource`, `writeToSource`, `trimSource`; ORDSource `open` … `write`, `getSourceAddress`, `getContentInTempLob`, `deleteLocalContent`) | ◻ | ohne ctx; lokal lesen und schreiben, FILE nur lesen (wie Oracles Datei-Plug-in); ein LOB der Tabelle ohne Sperre wird durch eine temporäre Kopie ersetzt ✅ (4a) | 4a |
| Relationale Pakete `ORD_IMAGE`, `ORD_AUDIO`, `ORD_VIDEO`, `ORD_DOC` | ❌ | `getProperties`, `importFrom`, `export` als Überladungen in `ORDX_IMAGE` … ✅ (4a); `ORD_IMAGE.process`, `processCopy`, `convert`, `crop`, `flip`, `grayscale`, `mirror`, `page`, `rotate`, `scale` je für BLOB an Ort und Stelle, BFILE → BLOB und BLOB → BLOB (5a), `applyWatermark` (BLOB/Text, BLOB/BLOB, BFILE/Text, BFILE/BFILE) und `thumbnail` in drei Formen (5b), `getMetadata`, `putMetadata` mit Stufe 7 | 4a / 5 / 7 |
| `process`, `processCopy` | ❌ | `ordx_image.process` (lokale Daten), `process_copy` (LOCAL und FILE → neues oder vorhandenes ORDImage), statisch mit und ohne Angaben zur Quelle; Process-Sprache vollständig bis auf die Rohpixel-Operatoren (`channelOrder`, `pixelOrder`, `inputChannels` → ORA-20706); `ordx_format.bearbeiten` wirft nie, `ordx_format.befehl_pruefen`/`ordx_image.befehl` zeigen die kanonische Form (5a) | 5a |
| `applyWatermark` (Methode und statisch, Text und Bild) | ❌ | `ordx_image.apply_watermark` in allen sechs Formen mit `logging` und `ORD_STR_LIST`; alle Eigenschaften aus Tabelle D-2, ungültige werden ignoriert (logging); Text in Hershey-Strichschrift (die OJVM hat keine Schriften), Bild mit Alphakanal; nie werfend `ordx_format.wasserzeichen`/`wasserzeichen_bild` (5b) | 5b |
| `SI_StillImage(…)`, `SI_MkStillImage1/2`, `ORA_SI_MkStillImage`, `SI_ChgContent`, `SI_ConvertFormat`, `SI_InitFeatures`, `SI_ClearFeatures`, `SI_Get…` | ❌ (Lesefunktionen ◻, mit NULL laufen sie) | `ordx_si.si_still_image`, `si_mk_still_image1` … unter Oracles Namen mit Unterstrichen, Methoden mit dem Objekt als erster Angabe (6a) | 6a |
| Merkmale `SI_AverageColor`, `SI_ColorHistogram`, `SI_PositionalColor`, `SI_Texture`, Liste `SI_FeatureList`; `SI_Find…`, `SI_Mk…`, `SI_ArrayClrHstgr`, `SI_AppendClrHstgr` | ❌ auch der Attribut-Konstruktor von `SI_AverageColor`, `SI_ColorHistogram`, `SI_FeatureList` (Vorlage in einer Objekttabelle geht) | Merkmalsberechnung in Java für alle 12 Bildformate, `ordx_si.si_find_…`, `si_mk_…` (6a); eigene Rechenregeln, siehe [stufe6a.md](pruefung/stufe6a.md) | 6a |
| Thumbnails `SI_GetThmbnl`, `SI_GetSizedThmbnl`, `SI_Thumbnail` | ❌ / ◻ | `ordx_si.si_get_thmbnl`, `si_get_sized_thmbnl(image, height, width)` für BLOB, BFILE und ORDImage (5b), für `SI_StillImage` (6a), auch in SQL | 5b / 6a |
| Ähnlichkeit `SI_ScoreBy…`, `SI_Score` | ◻ (mit NULL laufen sie) | `ordx_si.si_score_by_…`, `si_score`, auch in SQL; `vergleichen` liefert alle vier auf einmal. 0 = gleich, 100 = völlig verschieden wie bei Oracle, die Zahlen selbst sind nicht vergleichbar (6a) | 6a |
| `getMetadata`, `putMetadata` (EXIF, IPTC, XMP) | ❌ | Metadaten lesen; Schreiben offen | 7 |
| SQL/MM-Informationsschema (`SI_VALUES`, Formate, Wandlungen, Merkmale, Thumbnail-Formate) | ✅ | als Katalog genutzt: Sicht `ORDX_FORMATE` gleicht die Bildformate ab; `SI_IMAGE_FORMAT_CONVERSIONS` (240 Paare): 132 Paare zwischen den 12 Formaten von ORDX kann die Werkstatt, 36 haben ein Ziel, das ORDX nicht schreibt (CALS, PICT, RPIX), 72 eine Quelle, die ORDX nicht liest; `SI_THUMBNAIL_FORMATS` (15): aus 12 macht ORDX Thumbnails, CALS, PICT, RPIX ohne Ersatz (Teil 98); `SI_IMAGE_FORMAT_FEATURES` (68 Paare aus Format und Merkmal): 48 kann ORDX, ohne Ersatz CALS, FPIX, PCXF, PICT, RPIX; Grenzen aus `SI_VALUES` gelten auch in ORDX (Teil 100) | 3a / 5a / 5b / 6a |
| OJVM: JDK 1.8.0_301, headless, ImageIO, Java Sound, XML | ✅ | Grundlage der Engine; Rauchtest 3a: ImageIO lesen/schreiben, Graphics2D, Java Sound, BLOB/BFILE, Java 8 ohne Default-Methoden | 3a |
| Java-Klassen mit Aufruferrechten (`AUTHID CURRENT_USER`) | – | Einstiegsklasse über öffentliches Synonym sichtbar (sonst ORA-29540) | 3a |
| Prüfsumme | – | `ordx_source.pruefsumme` über `DBMS_CRYPTO` (SHA-256); Java-SHA-256 in der OJVM zu langsam | 3a |
| Pixel-Prüfsumme (dekodierte Pixel, unabhängig von Kompression und Kodierer) | – | `ordx_image.pruefen`, `ordx_format.analysieren(…, 'tiefe=voll')`: Java schreibt RGBA in einen BLOB, `DBMS_CRYPTO` rechnet; ab 3c auch für das erste Einzelbild verlustfreier Filme | 3b / 3c |
| Ton-Prüfsumme (alle Abtastwerte als 16 Bit, unabhängig vom Container) | – | `ordx_audio.pruefen`, `ordx_video.pruefen` (Tonspur) | 3c |
| Einzelbild aus einem Film | – | `ordx_video.einzelbild(film, nr)`: JPEG unverändert, DIB/raw als BMP | 3c |

## ORDX-API (Stand 4a)

| Paket | Ersetzt | Inhalt |
|---|---|---|
| `ORDX_INFO` | – | Version (PL/SQL und Java), Stufe, Teilstufe, JDK; ab 0.7.2 ohne feste Abhängigkeit von ORDSYS; ab 8b `objekte` und `kanten` (was in ORDX woran hängt, für den Trockenlauf) |
| `ORDX_SOURCE` | Methoden von `ORDSource` | `init`, `init(src_type, src_location, src_name)`, `aus_blob`, `is_local`, `get_local_content`, `get_source_type`, `get_source_location`, `get_source_name`, `get_source_information`, `get_update_time`, `get_bfile`, `get_content_length`, `set_local`, `clear_local`, `set_source_information`, `set_update_time` · ab 4a `import` (auch mit Ziel-LOB), `import_from`, `export`, `get_source_address`, `get_content_in_temp_lob`, `delete_local_content`, `open`, `close`, `trim`, `read`, `write`, `process_command` (ORA-20706) · neu: `quellart`, `pruefsumme`, ab 3c `get_content_in_lob`, ab 4a `import_from(BLOB, …)` und `export(BLOB, …)` |
| `ORDX_FORMAT` | Formaterkennung von `setProperties` | `erkennen`, `analysieren` (mit Optionen), `pruefen`, `letztes_ergebnis` – für BLOB, BFILE und ORDSource; Ergebnis als JSON, wirft nie. Ab 3b mit Bildeigenschaften und, bei `tiefe=voll`, Pixel-Prüfsumme; ab 3c alle Arten, Ton-Prüfsumme, `analysieren(…, p_xml)` (Ergebnis zusätzlich als XML), `einzelbild`, `wert` (ein Schlüssel aus dem JSON) |
| `ORDX_IMAGE` | Methoden von `ORDImage` | `init`, `init(src_type, src_location, src_name, p_set_properties)`, `aus_blob`, `set_properties` (auch ohne Ausnahme mit `p_ergebnis`), `check_properties`, `check_properties_nr` (für SQL), `get_height`, `get_width`, `get_content_length`, `get_file_format`, `get_content_format`, `get_compression_format`, `get_mime_type`, `get_content`, `get_bfile`, `get_source`, `get_source_type`, `get_source_location`, `get_source_name`, `get_update_time`, `is_local`, `set_mime_type`, `set_source`, `set_local`, `clear_local`, `set_update_time`, `delete_content` · ab 4a: `import`, `import_from`, `export`, `open_source`, `close_source`, `trim_source`, `read_from_source`, `write_to_source`, `copy`, `process_source_command` (ORA-20706); relational: `import_from(BLOB, …)`, `export(BLOB, …)`, `get_properties` (BLOB/BFILE; XML, Attribute, beides) · neu: `pruefen` (volle Prüfung mit Pixel-Prüfsumme) |
| `ORDX_AUDIO` | Methoden von `ORDAudio` | `init`, `init(…, p_set_properties)`, `aus_blob`, `set_properties` (mit `p_set_comments`; ohne Ausnahme mit `p_ergebnis`), `check_properties`, `check_properties_nr`, `get_all_attributes`, `get_attribute`, `get_description`, `get_format`, `get_encoding`, `get_number_of_channels`, `get_sampling_rate`, `get_sample_size`, `get_compression_type`, `get_audio_duration`, `get_mime_type`, `get_content_length`, `get_content_in_lob`, `get_content`, `get_bfile`, `get_source…`, `get_update_time`, `is_local`, `set_description`, `set_format`, `set_encoding`, `set_number_of_channels`, `set_sampling_rate`, `set_sample_size`, `set_compression_type`, `set_audio_duration`, `set_known_attributes`, `set_mime_type`, `set_source`, `set_local`, `clear_local`, `set_update_time`, `delete_content`, die elf comment-Methoden, `process_audio_command`/`process_source_command` (ORA-20706) · ab 4a: `import`, `import_from` (mit `p_set_properties`), `export`, die fünf `*_source`-Methoden; relational wie `ORDX_IMAGE` · neu: `pruefen` (mit Ton-Prüfsumme) |
| `ORDX_VIDEO` | Methoden von `ORDVideo` | wie `ORDX_AUDIO` mit den Filmattributen: `get_frame_size`, `get_frame_resolution`, `get_frame_rate`, `get_video_duration`, `get_number_of_frames`, `get_number_of_colors`, `get_bit_rate` und die `set_…` dazu, `set_known_attributes` (10 Werte), `process_video_command` (ORA-20706) · ab 4a wie `ORDX_AUDIO`, dazu `get_source_object` · neu: `pruefen` (Pixel- und Ton-Prüfsumme), `einzelbild` |
| `ORDX_DOC` | Methoden von `ORDDoc` | `init`, `init(…)`, `aus_blob`, `set_properties` (format, mimeType, contentLength; mit `p_set_comments`), `get_format`, `get_mime_type`, `get_content_length`, `get_content_in_lob`, `get_content`, `get_bfile`, `get_source…`, `get_update_time`, `is_local`, `set_format`, `set_mime_type`, `set_source`, `set_local`, `clear_local`, `set_update_time`, `delete_content`, `process_source_command` (ORA-20706) · ab 4a: `import`, `import_from` (mit `p_set_prop`), `export`, die fünf `*_source`-Methoden; relational wie `ORDX_IMAGE` · neu: `pruefen` |
| `ORDX_FEHLER` | Ausnahmen von `ORDImageExceptions` … | ORA-20701 leer · 20702 unbekannt · 20703 falsche Art · 20704 beschädigt · 20705 Quelle · 20706 nicht unterstützt · 20707 Aufruf · 20709 Engine; `pruefen(ergebnis)` löst aus, ab 4a `ausloesen(nummer, text)`; ab 5c `status(NULL)` = NULL, `pruefen(NULL)` = ORA-20707 |
| Sicht `ORDX_FORMATE` | `SI_IMAGE_FORMATS` | 27 Formate der Engine (Spalte `NAME` eindeutig, `FORMAT` = Kennung; MP4 als Ton und als Film) mit Abgleich gegen den SQL/MM-Katalog |

Ab 8a: `ORDX_MODERN` (BLOB hinein, Typ `JSON` heraus: `analysieren`, `metadaten`, `merkmale`, `aehnlichkeit`, `textauszug`, `bearbeiten`, `pruefsumme`; wirft nie) – der Weg für die Zeit nach Oracle Multimedia. Das Paket nennt nichts von ORDSYS und bleibt gültig, wenn ORDIM beim Upgrade auf 26ai entfernt wird; `ORDX_FORMAT`, `ORDX_IMAGE` und die übrigen Pakete mit ORDSYS-Typen fallen dann.

Ab 7c: `ORDX_FORMAT.textauszug` (ORDSource, BLOB, BFILE; der sichtbare Text eines Dokuments in einem temporären CLOB, JSON mit `text_zeichen` und `text_woerter`, wirft nie) – dafür gibt es bei Oracle Multimedia kein Gegenstück; dort las Oracle Text die Dokumente mit `AUTO_FILTER`.

Ab 6a: `ORDX_FORMAT.merkmale` (ORDSource, BLOB, BFILE; JSON mit `farbe`, `histogramm`, `positionen`, `textur`) und `aehnlichkeit` (zwei Merkmale in Textform; beide werfen nie); `ORDX_SI` vollständig: alle 32 Funktionen und 7 Prozeduren `SI_…` von ORDSYS und die Methoden der sieben SI-Typen, dazu `merkmalsbild`, `merkmalstext`, `vergleichen`, `si_retain_features_nr`.

Ab 5b: `ORDX_FORMAT.wasserzeichen` und `wasserzeichen_bild` (werfen nie, JSON mit `wasserzeichen`, `schrift`, `logging`), `eigenschaften(ORD_STR_LIST)`; `ORDX_IMAGE.apply_watermark` (6 Formen) und `thumbnail` (3 Formen); neues Paket `ORDX_SI` mit `si_get_thmbnl` und `si_get_sized_thmbnl` (BLOB, BFILE, ORDImage).

Ab 5a (Bildwerkstatt): `ORDX_FORMAT.bearbeiten` (ORDSource, BLOB, BFILE; Ergebnis in einem temporären BLOB, JSON mit `befehl` in kanonischer Form und Hinweisen ORDX-061x, wirft nie), `befehl_pruefen`; `ORDX_IMAGE.process`, `process_copy`, `befehl` und die statischen Formen samt `convert`, `crop`, `flip`, `grayscale`, `mirror`, `page`, `rotate`, `scale` (siehe API oben).

Intern (ohne Recht für Anwendungen): `ORDX_ENGINE` (Aufrufe der Java-Engine), `ORDX_INTERN` (SHA-256 über `DBMS_CRYPTO`), `ORDX_KOMMENTAR` (comments-CLOB), ab 6a `ORDX_VORLAGE` (Vorlagen der Merkmalstypen). Seit 4a fehlen gegenüber ORDSYS nur noch `process`, `processCopy`, `applyWatermark` und die Bildbefehle von `ORD_IMAGE` (Stufe 5; seit 5b vollständig) sowie `getMetadata`, `putMetadata` (Stufe 7); `ORDVideo.getSourceObject` (undokumentiert) liefert die Quelle. Den Abgleich aller fünf Typen und der vier Pakete `ORD_*` mit dem Dictionary macht Teil 95 des Selbsttests (UMFANG).

## Bildformate (Stand 3b, Schreiben ab 5a)

Oracle führt 17 Formate. ORDX liest 12 davon mit eigenem Strukturleser (Kopf, Blockfolge, Endmarke, Prüfsumme); dekodiert wird mit ImageIO oder einem eigenen Dekoder. Prüffälle: Archivbilder (B), Prüfbilder (P, `media/varianten/`), Fehlerfälle (F). Ab 5a schreibt die Werkstatt alle 12 Formate (Spalte „Schreiben“).

| Format | Oracle | ORDX | Dekoder | Schreiben (5a): Kompressionen, Vorgabe zuerst | Varianten mit Prüffall |
|---|:---:|:---:|---|---|---|
| JFIF (JPEG) | ✅ Katalog | ✅ 3b | ImageIO | ImageIO: JPEG, JPEG-PROGRESSIVE; `compressionQuality` | Baseline mit EXIF/GPS/XMP (B), progressiv, Graustufen (P), ohne EOI (F02) |
| PNGF | ✅ Katalog | ✅ 3b | ImageIO; tRNS selbst | ImageIO: DEFLATE, DEFLATE-ADAM7 | RGB mit XMP (B), Zeilensprung, 16 Bit, Palette + tRNS, RGBA (P), falsche CRC (F05) |
| GIFF | ✅ Katalog | ✅ 3b | ImageIO | ImageIO: GIFLZW, GIFLZW-INTERLACED | mit Zeilensprung, animiert (B), transparent ohne Zeilensprung (P), nur Kopf (F11) |
| BMPF | ✅ Katalog | ✅ 3b | ImageIO (in der DB das von JDK 8) | eigener: NONE, BMPRLE (4/8-Bit-Palette, so geschrieben, dass auch JDK 8 es richtig liest); `scanlineOrder` | 24 Bit (B), 8-Bit-Palette, RLE8, von oben nach unten (P), falsche Höhe (F12) |
| WBMP | ✅ Katalog | ✅ 3b | eigener | ImageIO: NONE | P17 |
| TIFF | ✅ Katalog | ✅ 3b | eigener: ohne Kompression, PackBits, LZW (+ Prädiktor), Deflate; ab 5a Kacheln und CMYK | eigener: NONE, PACKBITS, LZW, LZWHDIFF, DEFLATE; Streifen oder Kacheln (`tiled`) | RGB, PackBits, Graustufen (B), LZW mit Prädiktor, mehrseitig mit EXIF/GPS/XMP, 16 Bit (P); CCITT und JPEG nur Eigenschaften |
| PBMF, PGMF, PPMF, PNMF (Netpbm) | ✅ Katalog | ✅ 3b | eigener | eigener: RAW, ASCII | binär (B), Text P1–P3 (P), mehrere Bilder |
| TGAF | ✅ Katalog | ✅ 3b | eigener | eigener: NONE, TARGARLE | roh, RLE (B), Graustufen ohne Fußzeile, Farbtabelle RLE (P) |
| RASF (Sun Raster) | ✅ Katalog | ✅ 3b | eigener | eigener: NONE, SUNRLE | roh, RLE (B), Farbtabelle (P) |
| PCXF | ✅ Katalog | ◻ | – | – | erkannt, nicht unterstützt (ORDX-0103) |
| RPIX (Oracle Raw Pixel) | ✅ Katalog | ◻ | – | – (ORDX-0605) | optional, Oracles eigenes Rohformat |
| CALS, FPIX, PICT | ✅ Katalog | – | – | – (ORDX-0605) | nicht vorgesehen |

## Audioformate (Stand 3c)

Java Sound steckt auch in der OJVM, kennt aber kein WAVE_FORMAT_EXTENSIBLE mit 24 Bit, liest keine Metadaten, scheitert an spezifikationstreuen AIFF-Dateien mit ungerade langen Blöcken ([stufe2b.md](pruefung/stufe2b.md)) und meldet ein abgeschnittenes WAV nicht. ORDX liest und dekodiert deshalb selbst; Java Sound bleibt für die Wiedergabe in ORD_Studio. Prüffälle: Archiv (A), Prüftöne (P), Fehlerfälle (F).

| Format (`ORDAudio.format`) | ORDX | `encoding`/`compressionType` | dekodiert (VOLL, `ton_sha256`) | Prüffälle |
|---|:---:|---|---|---|
| WAVE (RIFF) | ✅ 3c | MS_PCM, IEEE_FLOAT, MULAW, ALAW, DVI_ADPCM, MS_ADPCM … | PCM 8–32 Bit, Gleitkomma, µ-law, A-law | PCM 16/8 Bit (A), 24 Bit Extensible, Gleitkomma, µ-law, A-law, IMA-ADPCM (nur Eigenschaften), ungerader Block (P21–P26), abgeschnitten (F08), Endung .mp3 (F04) |
| AUFF (Sun/NeXT) | ✅ 3c | Oracles Codes 0–27: LINEAR, MULAW, ALAW, FLOAT, DOUBLE, ADPCM_G721 … | PCM 8–32 Bit, Gleitkomma, µ-law, A-law | PCM 16 Bit, µ-law (A), A-law mit offener Länge, 8 Bit Stereo (P27, P28), Versatz hinter dem Ende (F18) |
| AIFF | ✅ 3c | TWOS | PCM 8–32 Bit | PCM 16 Bit (A), 24 Bit (P29), ungerader Block (F07), ohne SSND (F17) |
| AIFC | ✅ 3c | Kennung aus COMM, groß: NONE, SOWT, FL32, FL64, ULAW, ALAW … | PCM, Gleitkomma, µ-law, A-law | `sowt` (P30) |
| MP4 (nur Ton, M4A) | ✅ 3c | Kennung aus `stsd`, groß (TWOS, SOWT …) | PCM | Grenzfall im Test (`MedienFaelle`) |
| MP3, AAC, Ogg | – | – | – | nicht vorgesehen; MP3 erkannt, nicht unterstützt |

## Videoformate (Stand 3c)

Java kennt von sich aus kein Videoformat. ORDX liest die Container selbst; Einzelbilder aus Motion-JPEG und Photo-JPEG dekodiert ImageIO, DIB und QuickTime `raw ` dekodiert ORDX.

| Format (`ORDVideo.format`) | Kompression | ORDX | Prüffälle |
|---|---|:---:|---|
| AVI | `MJPG` (Motion-JPEG) | ✅ 3c | 3 im Archiv, davon 2 mit PCM-Ton; NTSC-Bildrate 30000/1001 mit Ton (P31); OpenDML-Index (P33); ohne Index (F10) |
| AVI | `DIB ` (unkomprimiert, 8/24/32 Bit) | ✅ 3c | 24 Bit (V06), 8 Bit mit Palette und 72 dpi (P32); Pixel-Prüfsumme |
| MOOV (QuickTime) | `jpeg` (Photo-JPEG), `raw ` | ✅ 3c | 2 im Archiv; `mdat` vor `moov` mit Ton `twos` (P34); `raw ` mit `co64` (P35); Verweis hinter dem Ende (F16) |
| MP4 | `mp4v` mit JPEG (ObjectType 0x6C) | ✅ 3c | P36 mit iTunes-Metadaten und GPS |
| MP4 | H.264 (`avc1`), H.265, MPEG-4 Visual | Eigenschaften | VOLL warnt (ORDX-0406); keine Prüfdatei (der Generator schreibt keinen Videokodierer) |
| MPEG-PS, ASF, RealMedia, 3GP, HEIF | – | – | nicht vorgesehen; 3GP und HEIF erkannt, nicht unterstützt |

## Dokumente (Stand 3c)

ORDDoc nimmt beliebige Inhalte auf; `ordx_doc.set_properties` setzt wie Oracle format, mimeType und contentLength, das XML in `comments` trägt alles Weitere. Den sichtbaren Text für den Volltext liefert ab 7c `ordx_format.textauszug` (alle Formate der Tabelle, Regeln in [stufe7c.md](pruefung/stufe7c.md)).

| Format | ORDX 3c | Prüffälle |
|---|---|---|
| TXT, CSV | Zeichensatz (BOM, Bytemuster), Zeilenende | Archiv (UTF-8, ISO-8859-1, Windows-1252), UTF-16LE mit BOM (P39) |
| HTML | Zeichensatz aus `meta`, Sprache aus `lang`/`xml:lang`/Content-Language | Archiv, Windows-1252 mit `lang` (P41) |
| RTF | Zeichensatz aus `\ansicpg`, Sprache aus `\deflang`/`\lang` | Archiv, Unicode `\uN` mit `\deflang1031` (P42) |
| XML, GPX | Zeichensatz aus der Deklaration, Wohlgeformtheit (ohne externe Entitäten), Sprache aus `xml:lang` | Archiv, ISO-8859-1 mit `xml:lang` (P40), nicht wohlgeformt (F19) |
| PDF | Version, Seiten (Seitenbaum, mit `/Count` verglichen), Fassungen, Infoverzeichnis, XMP, Sprache, Verschlüsselung; Querverweistabelle und -strom, Objektströme, Wiederherstellung ohne Querverweise | Archiv (1.4), 1.5 mit Objektströmen (P37), inkrementell (P38), ohne Querverweise (F15), Text mit Endung .pdf (F09) |
