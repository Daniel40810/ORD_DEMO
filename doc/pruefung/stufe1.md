# Stufe 1 – Installation und Selbsttest

> **Ergebnis: bestanden.** Installation fehlerfrei, Selbsttest im zweiten Lauf (20.12.2026, 02:42) **24 von 24**.
> Der Directory-Fehler des ersten Laufs (ORA-22288) trat danach nicht mehr auf – weder in Diagnose 2 noch im Wiederholungslauf. Ursache unbekannt, vermutlich vorübergehend. Beobachten, sobald Stufe 4 Medien über BFILE lädt.

Läufe vom 20.12.2026, 02:21 (Installation als SYS) und 02:22 (Selbsttest als ORD_DEMO), SQL*Plus 21.3.
Protokolle: [stufe1_install.txt](stufe1_install.txt), [stufe1_selbsttest.txt](stufe1_selbsttest.txt)

## Installation – fehlerfrei

| Bereich | Ergebnis |
|---|---|
| Vorabprüfung | SYS in PDBORCL, keine offenen Sitzungen, ORDSYS-Typen vorhanden, SI-Sammeltypen sind VARRAYs |
| Aufräumen | altes ORD_DEMO (leer, weite Rechte) entfernt |
| Tablespace | `ORD_DEMO_DATA` in `C:\ORACLE\DB21C\ORADATA\ORCL\PDBORCL\ORD_DEMO_DATA01.DBF`, 100 MB, wächst bis 4 GB |
| ORDX | `NO AUTHENTICATION` (authentication_type NONE), 5 Systemrechte, Paket `ORDX_INFO` gültig |
| ORD_DEMO | Passwort-Anmeldung, 8 Systemrechte, Kontingent nur auf ORD_DEMO_DATA |
| Directory | `ORD_DEMO_MEDIEN` → `…\NetBeansProjects\ORD_DEMO\media`, READ für ORD_DEMO und ORDX |
| Objekte | 7 Tabellen, 3 Sequenzen, 3 Trigger, 2 Sichten, 28 Indizes – alle gültig |
| LOBs | 14 Segmente, alle SecureFile im Tablespace ORD_DEMO_DATA (10 benannte Medien-LOBs, dazu VARRAY-Speicher von SI_StillImage und die Geometrie-Arrays von KA_ORT) |

## Selbsttest – Lauf 1: 23 von 24 · Lauf 2: 24 von 24

| Bereich | Ergebnis |
|---|---|
| Umgebung | Benutzer/Tablespace ✅, alle Objekte gültig ✅, Directory lesbar: Lauf 1 ❌ (ORA-22288), Lauf 2 ✅ |
| ORDX | Version 0.1.0 / Stufe 1 ✅, JDK 1.8.0_301 ✅, ORDSYS-Methoden aktiv: NEIN ✅ |
| Stammdaten | ID per Trigger ✅, Farbcode-Prüfung weist ab ✅, Ort mit SRID 8307 ✅, SRID 4326 wird abgewiesen ✅ |
| Bild | ORDImage + SI_StillImage speichern ✅, byte-genau zurückgelesen (80 Byte) ✅, SecureFile ✅, SI_StillImage zurückgelesen ✅, Audio an Bild wird abgewiesen (ORA-02291) ✅ |
| Audio, Video, Dokument | speichern und zurücklesen ✅ |
| Sichten | `KA_MEDIUM_UEBERSICHT` 4 Medien ✅, `ONLINE_MEDIA` je 1 Foto/Audio/Video/Dokument ✅ |
| Trigger | `geaendert_am` ✅, ungültiger Status wird abgewiesen ✅ |
| Kaskade | Löschen des Mediums entfernt den Detailsatz ✅ |
| Abschluss | zurückgerollt, Archiv leer ✅ |

Damit ist der letzte offene Punkt aus Stufe 0 erledigt: **Die ORDSYS-Typen funktionieren als Spaltentypen in echten Tabellen**, die Medien liegen byte-genau als SecureFiles.

## Offener Punkt: Zugriff auf den Medienordner

```
FILEEXISTS auf ORD_DEMO_MEDIEN / README.md
ORA-22288: Datei- oder LOB-Vorgang FILEEXISTS nicht erfolgreich
Die Daten sind unzulässig.
```

Ohne diesen Zugriff kann Stufe 4 keine Medien über BFILE laden.

### Diagnose 1 (als SYS) – alles lesbar

[stufe1_directory_diagnose.txt](stufe1_directory_diagnose.txt) · Oracle-Dienst `OracleServiceORCL` läuft als `.\OracleHomeUser1`.

| Ort | Ergebnis als SYS |
|---|---|
| Datendateien der PDB | ✅ |
| `C:\Windows\win.ini` | ✅ |
| `C:\Users\Public\Documents\desktop.ini` | ✅ |
| Repo `README.md` (über Claude geschrieben) | ✅ |
| `doc\Vorab.txt` (selbst angelegt) | ✅ |
| `doc\KONZEPT.md` (über Claude geschrieben) | ✅ |
| `media\README.md` | ✅ – dieselbe Datei, an der ORD_DEMO scheitert |

Folgerung: Die Windows-Rechte von `OracleHomeUser1` reichen; der Datenbankprozess liest für SYS und ORD_DEMO unter demselben Konto. Auch die Herkunft der Dateien spielt keine Rolle. Der Unterschied liegt in Oracles eigener Pfadprüfung, die seit 18c für normale Benutzer prüft, ob im Pfad Verknüpfungen stecken.

### Diagnose 2 (als ORD_DEMO) – an welcher Pfadstufe scheitert es?

`install/00_pruefung/21_directory_diagnose_benutzer.sql` legt für jede Stufe des Pfads (`C:\Users` … `ORD_DEMO`) ein Hilfs-Directory an, prüft als ORD_DEMO und räumt danach auf.
Lauf 20.12.2026, 02:37 · [stufe1_directory_diagnose2.txt](stufe1_directory_diagnose2.txt)

| Directory | Ergebnis als ORD_DEMO |
|---|---|
| `C:\Windows` (win.ini) | ✅ |
| `C:\Users` | ✅ Pfadprüfung bestanden |
| `C:\Users\Dan40810` | ✅ Pfadprüfung bestanden |
| `…\Documents` | ✅ Pfadprüfung bestanden |
| `…\NetBeansProjects` | ✅ Pfadprüfung bestanden |
| `…\ORD_DEMO` (README.md) | ✅ gelesen |
| **`ORD_DEMO_MEDIEN`** (media\README.md) | ✅ **gelesen, 639 Byte** |

Ergebnis: Der Fehler aus dem Selbsttest lässt sich nicht wiederholen. Auch als ORD_DEMO ist jede Pfadebene in Ordnung, und `ORD_DEMO_MEDIEN` ist lesbar. Eine Verknüpfung im Pfad scheidet damit aus. Der ORA-22288 war offenbar vorübergehend; die Ursache bleibt offen.

Wiederholung des Selbsttests (02:42): Directory lesbar ✅, insgesamt 24 von 24. Lauf 1 ist als [stufe1_selbsttest_lauf1.txt](stufe1_selbsttest_lauf1.txt) aufbewahrt, Lauf 2 steht in [stufe1_selbsttest.txt](stufe1_selbsttest.txt).

## Kleinere Korrektur

Die Trennlinie `PROMPT ------…` in `install.sql` und `deinstall.sql` wurde von SQL*Plus als Zeilenfortsetzung gelesen (ein Minus am Zeilenende verlängert einen SQL*Plus-Befehl). Ersetzt durch `=`.
