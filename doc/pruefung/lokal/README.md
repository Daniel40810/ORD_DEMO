# doc/pruefung/lokal/

Ablage für Protokolle, die Quelltexte von Oracle enthalten (Typ- und Paketspezifikationen aus
ORDSYS und ORDPLUGINS, XML-Schemata aus XML DB). Sie dienen nur als Nachschlagewerk beim Bau
von ORDX und werden nicht eingecheckt (`.gitignore`); eingecheckt ist nur diese README.

| Datei | erzeugt von |
|---|---|
| `stufe4a_oracle_quellen.txt` | `install/00_pruefung/40_inventar_stufe4a.sql`, Teil B |
| `stufe7_ordimage.xsd`, `stufe7_ordexif.xsd`, `stufe7_ordiptc.xsd`, `stufe7_ordxmp.xsd` | `install/00_pruefung/44_inventar_stufe7.sql`, Teil A5 – die Metadaten-Schemata von ORDSYS; ab 7a prüft `MetadatenFaelle` der Engine damit, wenn sie da sind |
