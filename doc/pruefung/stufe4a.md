# Stufe 4a – import, export, Zugriff auf die Quelle, relationale Schnittstelle (ORDX 0.4.0)

Stand 20.12.2026. Plan und Entscheidungen: [KONZEPT.md](../KONZEPT.md), Abschnitt „Stufe 4“.

> **Inventar: bestanden** (Lauf 20.12.2026, 13:48, [stufe4a_inventar.txt](stufe4a_inventar.txt)).
> **Gebaut und statisch geprüft:** ORDX 0.4.0, Directory `ORD_DEMO_EXPORT`, Selbsttest Teil 95.
> **In der Datenbank: bestanden.** Installation ohne Fehler (alle Objekte gültig, `ORD_DEMO_EXPORT` mit READ, WRITE für ORD_DEMO, Engine 0.4.0 in PL/SQL und Java); Selbsttest **0 Fehler**: Teil 91 24/24, Teil 92 152 OK + 1 INFO, Teil 93 158/158, Teil 94 155 OK + 4 INFO, Teil 95 **75 OK + 1 INFO**. Protokolle: [stufe4a_install.txt](stufe4a_install.txt), [stufe4a_selbsttest.txt](stufe4a_selbsttest.txt).

## Inventar

Skript `install/00_pruefung/40_inventar_stufe4a.sql`, als SYS mit einem Wechsel zu ORD_DEMO. Die Quelltexte von Oracle (Typ- und Paketspezifikationen, XSD) liegen nur lokal in `doc/pruefung/lokal/` und werden nicht eingecheckt.

| Befund | Folge für ORDX |
|---|---|
| Methoden mit Parametern: ORDSource 27, ORDImage 65, ORDAudio 72, ORDVideo 77, ORDDoc 40 (281) | Signaturen nach dem Dictionary, ohne `ctx` |
| `ORDSource.import`/`importFrom` auch mit Ziel-LOB `dlob`, `mimetype`/`format OUT` | `ordx_source.import(quelle, dlob, mime, format)`; MIME und Format bleiben NULL (ORDX_SOURCE kennt keine Formate) |
| Typspezifikation ORDSource: `updateTime` „is not updated when import is called, but importFrom updates“ | Festlegung berichtigt: `import` lässt `updateTime`, `import_from` setzt es |
| `getContentInTempLob(…, duration := 10, cache := TRUE)` | `p_duration DEFAULT 10` (= `DBMS_LOB.SESSION`), `p_cache DEFAULT TRUE` |
| `open`, `close`, `trim` liefern INTEGER; `read`/`write` mit `numBytes IN OUT` | übernommen; `open` 0 = bereit, 1 = Datei fehlt, 2 = Directory nicht lesbar |
| `ORDDoc.import(ctx, set_prop)`, `importFrom(…, set_prop)` | `p_set_prop DEFAULT FALSE` |
| Statische `getProperties`: ORDImage ohne `ctx`, `fileFormat IN OUT`; ORDAudio/ORDVideo/ORDDoc mit `ctx`, XML-Variante mit `format IN`, Attributvariante mit `format IN OUT` | alle Formen ohne `ctx`; eine Formatvorgabe, die nicht zum Inhalt passt: ORA-20707 |
| Pakete `ORD_*`: `getProperties` ohne Vorgabe (`format OUT`), `importFrom(dest, …)`, `export(src, dest_location, dest_name)` **ohne** `source_type` | `export(BLOB, Ort, Name)` als zweite Form, immer FILE |
| `ORD_IMAGE` zusätzlich: `convert`, `crop`, `flip`, `grayscale`, `mirror`, `page`, `process`, `processCopy`, `rotate`, `scale`, `thumbnail`, `applyWatermark`, `getMetadata`, `putMetadata` | Stufe 5 bzw. 7; UMFANG führt sie als „später“ |
| Spezifikationen lesbar, alle Rümpfe verschlüsselt; `ORDDOCEXCEPTIONS` ganz verschlüsselt | Verhalten aus Spezifikation und Doku |
| ORDPLUGINS: nur `ORDX_DEFAULT_AUDIO`, `_DOC`, `_VIDEO` (Format-Plug-ins); das Datei-Plug-in `ORDX_FILE_SOURCE` gibt es nicht mehr | ORDX ist das Datei-Plug-in |
| Schema `ordimage`: Wurzel `ordImageAttributes`, `xsd:all` mit `height`, `width`, `contentLength` (positiveInteger), `fileFormat`, `contentFormat`, `compressionFormat`, `mimeType` (string), alle optional, keine Aufzählungen | Bild-XML aus `get_properties` genau so; leere Werte fehlen |
| Rechte: `UTL_FILE`, `DBMS_LOB`, `UTL_RAW`, `UTL_HTTP` an PUBLIC, `DBMS_CRYPTO` an ORDX | reicht |
| Schreibprobe nach `export/`: SYS ✅, ORD_DEMO ✅ (256 Byte 00–FF, Rundreise als BFILE byte-gleich), über eine ORDX-Prozedur mit Aufruferrechten 100.000 Byte in Stücken zu 32.000 ✅, Überschreiben ✅, `FREMOVE` ✅; `ORD_DEMO_MEDIEN` weist ab (ORA-29289) ✅ | export mit `UTL_FILE`; kein Windows-Recht nachzutragen |

Oracles Ausnahmen in ORDX:

| Oracle | ORDX |
|---|---|
| `NULL_SOURCE` (Objekt, Quelle oder localData NULL) | ORA-20707 (Objekt/Quelle) bzw. ORA-20705 (localData) |
| `INCOMPLETE_SOURCE_INFORMATION` (srcType NULL) | ORA-20707 |
| `METHOD_NOT_SUPPORTED`, `INVALID_SOURCE_TYPE` (HTTP, Schreiben in FILE, Plug-in-Befehle) | ORA-20706 |
| `IO_ERROR`, `EMPTY_SOURCE` (Datei fehlt, nicht lesbar, nicht schreibbar) | ORA-20705 mit der Originalmeldung |

## Was 4a liefert

| Teil | Inhalt |
|---|---|
| `ORDX_SOURCE` | `import` (auch mit Ziel-LOB), `import_from` (beide), `export`, `get_source_address`, `get_content_in_temp_lob`, `delete_local_content`, `open`, `close`, `trim`, `read`, `write`, `process_command` (ORA-20706); neu `import_from(BLOB, …)` und `export(BLOB, …)` als Grundlage der relationalen Schnittstelle |
| `ORDX_IMAGE` | `import` (mit `set_properties` danach, außer `fileFormat` beginnt mit OTHER), `import_from`, `export`, `open_source`, `close_source`, `trim_source`, `read_from_source`, `write_to_source`, `copy`, `process_source_command`; relational `import_from` (2), `export` (2), `get_properties` (6: BLOB/BFILE × XML/Attribute/beides) |
| `ORDX_AUDIO`, `ORDX_VIDEO` | `import`, `import_from` (mit `p_set_properties`), `export`, die fünf `*_source`-Methoden, Film dazu `get_source_object`; relational wie Bild (XML im Namensraum `urn:ordx:medium:1`, Formatvorgabe) |
| `ORDX_DOC` | wie Ton, mit `p_set_prop` wie bei Oracle |
| `ORDX_FEHLER` | `ausloesen(nummer, text)` |
| Installation | Directory `ORD_DEMO_EXPORT` (READ, WRITE für ORD_DEMO), Abfrage des Exportordners, Aufräumen und Deinstallation mit beiden Directories, Installationsprüfung prüft die Rechte; Version 0.4.0 (PL/SQL und Java), Teilstufe 4a |
| Selbsttest | Teil 95 (`install/90_pruefung/95_selbsttest_stufe4a.sql`), Protokoll `stufe4a_selbsttest.txt` |

### Regeln für localData

| Methode | Verhalten |
|---|---|
| `import`, `import_from` | prüft erst die Datei (fehlt sie, bleibt das Objekt unverändert), lädt dann direkt in einen temporären BLOB in `localData` (ein schon temporärer wird geleert und weiterverwendet). In die Tabelle kommt er mit `UPDATE` – eine Zeilensperre braucht es nicht |
| `import` mit Ziel-LOB, statisches `import_from` | schreibt in den übergebenen LOB wie Oracle: NULL → temporär, sonst geleert (ein LOB der Tabelle braucht die Sperre) |
| `write`, `trim` (`write_to_source`, `trim_source`) | schreiben in den LOB, wie er ist: mit Zeilensperre direkt in die Tabelle; ohne Sperre (ORA-22920) oder als `EMPTY_BLOB()` aus einer Variablen über eine temporäre Kopie – gespeichert wird dann mit `UPDATE`. Beide setzen `updateTime` |
| `export` | schreibt `localData` mit `UTL_FILE` (Stücke zu 32.000 Byte) und überschreibt eine vorhandene Datei; `localData` und `local` bleiben, die Quellangaben zeigen danach auf die Datei |

## Prüfungen außerhalb der Datenbank

| Prüfung | Ergebnis |
|---|---|
| Statische Prüfung aller 14 Skripte in `install/20_ordx/` (Spezifikation und Rumpf: gleiche Unterprogramme mit gleichen Parametern und Vorgaben; private Unterprogramme vor ihrer Verwendung; keine Überladungen mit gleichen Typen) | ohne Befund; der Prüfer erkennt eingebaute Fehler (Gegenprobe) |
| ASCII, Zeilenenden, SQL*Plus-Regeln (keine Zeile mit `@`/`#` am Anfang, kein `&` außer in den Abfragen der Installation, keine Zeile nur mit `/` oder `.` in Blöcken) | alle SQL-Dateien in Ordnung |
| SQL-Export der Java-Engine nach dem Versionswechsel (`SqlExport`, Java 21, `--release 8`) | 67 Quellen; nur die vier Versionszeilen geändert, sonst byte-gleich |
| Teil 95: Klammern, BEGIN/CASE/END, IF/END IF, LOOP/END LOOP | ausgeglichen |

Nicht im Container möglich: das Übersetzen der Pakete in der Datenbank. Darauf achtet der Prüfer besonders: Das Paket `ORDX_SOURCE` hat eine Funktion `trim` (wie `ORDSource.trim`), die im eigenen Rumpf die eingebaute Funktion `TRIM` verdeckt – dort steht deshalb `LTRIM(RTRIM(…))`.

## In der Datenbank

**1. Installation** – als SYS (fragt zusätzlich nach dem Exportordner, Enter übernimmt `…\ORD_DEMO\export`):

```
sqlplus sys@pdborcl as sysdba
@install/install.sql
```

**2. Selbsttest** – als ORD_DEMO (Teile 91–95):

```
sqlplus ord_demo@pdborcl
@install/selbsttest.sql
```

Ergebnis (Lauf 20.12.2026, 14:26): bestanden, 0 Fehler.

| Bereich in Teil 95 | Tests | Befund |
|---|:---:|---|
| ENGINE | 3 | Version 0.4.0 in PL/SQL und Java, Rechte auf `ORD_DEMO_EXPORT`, Manifest 3c gelesen |
| QUELLE | 29 | `import` lässt Quellangaben und `updateTime`, `import_from` setzt beide; Rundreise `import` → `export` byte-gleich; `read` blockweise aus Datei und `localData` mit gleicher SHA-256; `write`/`trim` mit Lücke aus Nullbytes; alle Fehlerwege mit der erwarteten Nummer (20705 Datei fehlt bzw. `ORD_DEMO_MEDIEN` nicht schreibbar – ORA-29289 im Text, 20706 HTTP und Schreiben in FILE, 20707 Aufruf) |
| MEDIEN | 16 | alle vier Typen: `import`/`import_from` mit und ohne Eigenschaften, `export` byte-gleich, `open`/`read`/`write`/`trim`/`close_source`; Bild `copy`, Film `get_source_object` |
| REL | 10 + 1 INFO | alle 134 Medien (Bild 71, Ton 30, Film 14, Dokument 19) über statisches `import_from`, BFILE, BLOB und XML gleich `set_properties`; Fehlerfälle mit derselben Nummer; Bild-XML gegen Oracles Schema `ordimage` gültig; Laufzeit 134 Medien in 2,5 s (INFO) |
| TABELLE | 4 | ohne Sperre: temporäre Kopie, Tabelle unverändert; mit `FOR UPDATE`: direkt in die Tabelle, `ROLLBACK TO` stellt sie wieder her |
| UMFANG | 9 | ORDSource 25/25, ORDAudio 61/61, ORDVideo 66/66, ORDDoc 31/31, `ORD_AUDIO`/`ORD_VIDEO`/`ORD_DOC` je 3/3; ORDImage 35/40 und `ORD_IMAGE` 3/17 – es fehlt nur, was für Stufe 5 und 7 vorgesehen ist |
| ENDE | 1 | 7 Exportdateien entfernt, keine übrig |

Nach dem Lauf nur Kosmetik in Teil 95 (wirkt beim nächsten Selbsttest): Testnamen auf höchstens 49 Zeichen gekürzt (acht waren in der Spalte abgeschnitten), Bereich `ENDE` statt `ABSCHLUSS` (sprengte die Spalte), UMFANG listet das Fehlende nach Stufen – die Liste für `ORD_IMAGE` war bei 170 Zeichen abgeschnitten, `ROTATE`, `SCALE` und `THUMBNAIL` standen deshalb nicht im Protokoll.
