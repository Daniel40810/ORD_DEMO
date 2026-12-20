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
| 2 | Medien-Generator Küstenarchiv | erledigt: 42 Bilder, 15 Klänge, 6 Filme, 10 Dokumente, 14 Fehlerfälle (87 Medien, 41 MB) |
| 3 | ORDX-Kern: Formaterkennung, Eigenschaften | offen |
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
**Achtung:** Vorhandene Benutzer ORD_DEMO und ORDX, das Directory ORD_DEMO_MEDIEN und der Tablespace ORD_DEMO_DATA werden dabei gelöscht und neu angelegt. Alle Verbindungen von ORD_DEMO müssen vorher getrennt sein.

**2. Selbsttest** – als ORD_DEMO (rollt am Ende alles zurück):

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
  20_ordx/        Code-Schema ORDX
  30_ord_demo/    Daten-Schema ORD_DEMO: Sequenzen, Tabellen, Trigger, Sichten
  90_pruefung/    Installationsprüfung und Selbsttest
tools/
  MedienGenerator/  NetBeans-Projekt: erzeugt media/ und media/manifest.json
doc/              Konzept, Kompatibilitätsmatrix
doc/pruefung/     Ergebnisse und Protokolle der Läufe
media/            Medien (erzeugt, nicht eingecheckt)
```

`java/` (ORDX-Engine) kommt mit Stufe 3 dazu.

## Medien erzeugen

`tools/MedienGenerator` in NetBeans öffnen und starten (F6). Der Generator schreibt nach `media/` und legt dort `manifest.json` an. Details: [tools/MedienGenerator/README.md](tools/MedienGenerator/README.md)

## Prüfung der Datenbank (Stufe 0)

Nur lesend. **0b – als SYS:** `@install/00_pruefung/00_pruefung.sql` · **0c – als normaler Benutzer:** `@install/00_pruefung/10_pruefung_benutzer.sql` (die ORDSYS-Methoden laufen mit den Rechten des Aufrufers und enden unter SYS mit ORA-06598).

## Konventionen

- Oracle 21c, PDB `PDBORCL`, SRID 8307
- IDs über Sequence + Trigger
- Java 8 (`--release 8`)
- SecureFiles ohne COMPRESS/DEDUPLICATE (die erfordern die Option Advanced Compression)
- SQL-Dateien sind reines ASCII (Umlaute als ae/oe/ue), damit sie in jedem Client gleich laufen
