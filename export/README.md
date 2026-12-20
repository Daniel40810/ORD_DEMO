# export/

Ziel des Directory-Objekts `ORD_DEMO_EXPORT` (ab Stufe 4). Hierher schreibt `export` von ORDX
(`ordx_image.export`, `ordx_audio.export` …) mit `UTL_FILE` und den Rechten des Aufrufers;
eine vorhandene Datei wird überschrieben.

Eingecheckt ist nur diese README, der Inhalt ist Laufzeitausgabe (`.gitignore`). Der Selbsttest
schreibt hier Dateien mit dem Präfix `selbsttest_` und entfernt sie wieder.

Der Oracle-Dienst (`OracleServiceORCL`, Konto `.\OracleHomeUser1`) muss in diesen Ordner
schreiben dürfen. Fehlt das Recht, endet `export` mit ORA-29283; abhelfen lässt es sich mit

```
icacls "C:\Users\Dan40810\Documents\NetBeansProjects\ORD_DEMO\export" /grant OracleHomeUser1:(OI)(CI)M
```
