# Stufe 0a – Komponenten und ORDSYS-Bestand

Lauf vom 20.12.2026, 01:12 · `SYS@PDBORCL` (SYSDBA) · Bericht „SQL 2“ aus Oracle_Developer
(liegt unter `ORD_Studio/docs/SQL 2 2026-12-20 0113.pdf`)

## Komponenten (DBA_REGISTRY)

| Komponente | Version | Status |
|---|---|---|
| ORDIM (Multimedia) | 21.0.0.0.0 | VALID |
| JAVAVM (OJVM) | 21.0.0.0.0 | VALID |
| CATJAVA | 21.0.0.0.0 | VALID |
| XDB | 21.0.0.0.0 | VALID |
| CONTEXT (Oracle Text) | 21.0.0.0.0 | VALID |
| SDO (Spatial) | 21.0.0.0.0 | VALID |

## Objekte im Schema ORDSYS

| Objektart | Anzahl |
|---|---:|
| TYPE | 446 |
| TYPE BODY | 15 |
| PACKAGE | 24 |
| PACKAGE BODY | 18 |
| FUNCTION | 32 |
| PROCEDURE | 7 |
| VIEW | 5 |
| TABLE | 4 |
| INDEX | 3 |
| LIBRARY | 2 |

Alle Objekte VALID. Java-Klassen: keine.

## Deutung

- Alles, was die Ersatz-Engine braucht, ist installiert und gültig: OJVM für die Java-Logik, XDB für XMLType-Metadaten, Oracle Text für die Volltextbrücke, Spatial für GPS-Geometrien.
- ORDIM meldet VALID. Bei 21c sagt das nichts darüber aus, ob Multimedia noch funktioniert.
- ORDSYS enthält das komplette Typsystem, aber keine Java-Klassen mehr. Das Original lief zu großen Teilen als Java in der Datenbank; diese Implementierung ist weg.
- 15 Typ-Bodies und 18 Package-Bodies sind noch da. Ob sie arbeiten oder nur Exceptions werfen, klärt Stufe 0b.
- Damit gilt vorläufig **Weg A**: ORDSYS-Typen als Datenmodell, Logik in ORDX. Voraussetzung ist, dass sich die Typen in Stufe 0b als reine Container bewähren.
