# ORD_DEMO

Beispielschema für **Oracle Multimedia (ORDSYS)** auf Oracle Database 21c – Datengrundlage für ORD_Studio.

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
| 2 | Medien-Generator Küstenarchiv | erledigt: 42 Bilder, 15 Klänge, 6 Filme, 10 Dokumente, 14 Fehlerfälle (87 Medien, 41 MB); Nachtrag 3b: 20 Prüfbilder in Formatvarianten, Pixel-Prüfsumme; Nachtrag 3c: 22 Prüfdateien für Ton, Film, Dokument, 5 Fehlerfälle, Ton-Prüfsumme (134 Medien, 46 MB) |
| 3 | ORDX-Kern: Formaterkennung, Eigenschaften | 3a erledigt: Engine-Fundament und Formaterkennung (Selbsttest 103 OK, 0 Fehler; Manifest-Abgleich 87/87) · 3b erledigt: Bildleser für 12 Formate, Dekoder, Pixel-Prüfsumme, `ORDX_IMAGE` (Selbsttest 92: 124 OK, 0 Fehler, Manifest-Abgleich 107/107; 93: 153/153, 40 Pixel-Prüfsummen gleich) · 3c gebaut: Ton (WAVE, AUFF, AIFF, AIFC), Film (AVI, QuickTime, MP4), Dokument (PDF, Text), `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC`, comments als XML, Engine 0.3.0 (Prüflauf 134/134; Selbsttest in der DB steht aus) |
| 4 | Laden und Befüllen | offen |
| 5 | Process-Sprache, Thumbnails, Ableitungen | offen |
| 6 | SQL/MM Still Image, Ähnlichkeitssuche | offen |
| 7 | Metadaten, GPS, Volltext | offen |
| 8 | Migrationsspur SecureFiles + JSON | offen |
| 9 | Selbsttest, Kompatibilitätsmatrix, Version 1.0 | offen |

Konzept, Entscheidungen und Stufenplan: [doc/KONZEPT.md](doc/KONZEPT.md)
Was ORDSYS noch kann und was ORDX übernimmt: [doc/KOMPATIBILITAET.md](doc/KOMPATIBILITAET.md)

## Installation

Alle Aufrufe aus dem Repo-Verzeichnis, Protokolle landen in `doc/pruefung/`.

**1. Installieren** – als SYS direkt in der PDB:

```
sqlplus sys@pdborcl as sysdba
@install/install.sql
```

Abgefragt werden: Bestätigung (`JA`), Passwort für ORD_DEMO (verdeckt, steht in keiner Datei) und der Medienordner (Enter übernimmt `…\NetBeansProjects\ORD_DEMO\media`).
**Achtung:** Vorhandene Benutzer ORD_DEMO und ORDX, die öffentlichen Synonyme auf ORDX, das Directory ORD_DEMO_MEDIEN und der Tablespace ORD_DEMO_DATA werden dabei gelöscht und neu angelegt. Alle Verbindungen von ORD_DEMO müssen vorher getrennt sein.

Die Java-Engine kommt als Skript `install/20_ordx/21_ordx_java.sql` mit; es wird beim Build von `java/ORDX_Engine` erzeugt und ist eingecheckt – zum Installieren ist kein Build nötig.

**2. Selbsttest** – als ORD_DEMO (rollt am Ende alles zurück; Teil 92 gleicht alle Medien mit `media/manifest.json` ab, Teil 93 prüft `ORDX_IMAGE` und dekodiert alle Bilder, Teil 94 prüft `ORDX_AUDIO`, `ORDX_VIDEO`, `ORDX_DOC` und dekodiert alle Töne und Filme – die Medien müssen also mit dem aktuellen Generator erzeugt sein):

```
sqlplus ord_demo@pdborcl
@install/selbsttest.sql
```

**Deinstallieren** – als SYS: `@install/deinstall.sql` (die Dateien in `media/` bleiben).

## Verzeichnisse

```
install/
  install.sql, deinstall.sql, selbsttest.sql   Einstiegspunkte
  00_pruefung/    Stufe 0 – nur lesende Prüfskripte
  10_fundament/   Vorabprüfung, Aufräumen, Tablespace, Benutzer, Directory
  20_ordx/        Code-Schema ORDX: Java-Engine (21, erzeugt), PL/SQL-API, Rechte
  30_ord_demo/    Daten-Schema ORD_DEMO: Sequenzen, Tabellen, Trigger, Sichten
  90_pruefung/    Installationsprüfung und Selbsttest
java/
  ORDX_Engine/      NetBeans-Projekt: Java-Engine (com.dan.ordx), Prueflauf, SQL-Export
tools/
  MedienGenerator/  NetBeans-Projekt: erzeugt media/ und media/manifest.json
doc/              Konzept, Kompatibilitätsmatrix
doc/pruefung/     Ergebnisse und Protokolle der Läufe
media/            Medien (erzeugt, nicht eingecheckt)
```


## Medien erzeugen

`tools/MedienGenerator` in NetBeans öffnen und starten (F6). Der Generator schreibt nach `media/` und legt dort `manifest.json` an. Details: [tools/MedienGenerator/README.md](tools/MedienGenerator/README.md)

## ORDX-Engine (ab Stufe 3)

`java/ORDX_Engine` in NetBeans öffnen. **Clean and Build** (Umschalt+F11) übersetzt die Engine und schreibt `install/20_ordx/21_ordx_java.sql` neu; **Run** (F6) startet den Prüflauf gegen `media/manifest.json` (Protokoll `doc/pruefung/stufe3_prueflauf.txt`). Details: [java/ORDX_Engine/README.md](java/ORDX_Engine/README.md)

Beispiele als ORD_DEMO:

```sql
SELECT ordx.ordx_format.erkennen(BFILENAME('ORD_DEMO_MEDIEN', 'bilder/b01_leuchtturm_westerhever_morgen.jpg'))
  FROM dual;
-- {"status":"OK","art":"BILD","format":"JFIF","mime":"image/jpeg","bytes":68876,"endung":"jpg",
--  "breite":1280,"hoehe":720,"inhaltsformat":"24BITRGB","kompression":"JPEG","einzelbilder":1,
--  "exif":true,"xmp":true,"gps":true,"befunde":[],"ordx":"0.3.0"}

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
```

## Prüfung der Datenbank (Stufe 0)

Nur lesend. **0b – als SYS:** `@install/00_pruefung/00_pruefung.sql` · **0c – als normaler Benutzer:** `@install/00_pruefung/10_pruefung_benutzer.sql` (die ORDSYS-Methoden laufen mit den Rechten des Aufrufers und enden unter SYS mit ORA-06598).

## Konventionen

- Oracle 21c, PDB `PDBORCL`, SRID 8307
- IDs über Sequence + Trigger
- Java 8 (`--release 8`); Java-Quellen der Engine reines ASCII, ohne Default-Methoden, ohne `switch` und `valueOf` auf Enums, ohne Zyklen zwischen Quellen und ohne Zeilen, die mit `@` oder `#` beginnen (SQL*Plus, siehe [KONZEPT.md](doc/KONZEPT.md))
- SecureFiles ohne COMPRESS/DEDUPLICATE (die erfordern die Option Advanced Compression)
- SQL-Dateien sind reines ASCII (Umlaute als ae/oe/ue), damit sie in jedem Client gleich laufen
