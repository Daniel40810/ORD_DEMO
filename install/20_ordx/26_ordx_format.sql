-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 26: Paket ORDX_FORMAT
--
-- Formaterkennung und Pruefung fuer BLOB, BFILE und ORDSource. Liefert das
-- Ergebnis als JSON (reines ASCII, hoechstens 32000 Zeichen) und wirft nie;
-- Fehler stehen als Befunde im JSON (Status FEHLER, fehlernummer, fehlertext).
-- Wer eine Ausnahme will, ruft danach ORDX_FEHLER.PRUEFEN.
--
-- Aufbau des JSON (Schluessel wie "soll" im Manifest, doc/KONZEPT.md):
--   status    OK | WARNUNG | FEHLER
--   art       BILD | AUDIO | VIDEO | DOKUMENT
--   format    JFIF, PNGF ... (Kennungen nach Oracle Multimedia)
--   mime, bytes, endung, erkannt (nicht unterstuetztes Format)
--   zeichensatz, bom, zeilenende (Dokumente), sha256 (mit pruefsumme=ja)
--   befunde   [{code, stufe, text}], fehlernummer, fehlertext, ordx
--
-- Optionen (Text, Trenner ; oder ,):
--   tiefe=struktur|voll   Pruefumfang (voll dekodiert zusaetzlich, ab Stufe 3b)
--   pruefsumme=ja         SHA-256 ueber den ganzen Inhalt (rechnet DBMS_CRYPTO,
--                         nicht die Java-Engine: siehe ORDX_INTERN)
--   art=BILD|AUDIO|VIDEO|DOKUMENT   erwartete Art (DOKUMENT nimmt alles)
--
-- AUTHID CURRENT_USER: Dateien oeffnet dieses Paket mit den Rechten des
-- Aufrufers, bevor die Engine sie liest.
-- ===========================================================================

PROMPT
PROMPT === 26 ORDX: Paket ORDX_FORMAT ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_format AUTHID CURRENT_USER AS

  -- Erkennung mit Standardpruefung (Struktur, ohne Pruefsumme)
  FUNCTION erkennen(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;
  -- p_name NULL: Dateiname des BFILE
  FUNCTION erkennen(p_datei BFILE, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;
  FUNCTION erkennen(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;

  -- Analyse mit Optionen (siehe Kopf)
  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2;
  FUNCTION analysieren(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2;
  FUNCTION analysieren(p_quelle ORDSYS.ORDSource, p_optionen VARCHAR2) RETURN VARCHAR2;

  -- Volle Pruefung mit Pruefsumme: tiefe=voll; pruefsumme=ja
  FUNCTION pruefen(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;

  -- Ergebnis des letzten Aufrufs in dieser Sitzung (auch fuer set_properties ab 3b)
  FUNCTION letztes_ergebnis RETURN VARCHAR2;

END ordx_format;
/

CREATE OR REPLACE PACKAGE BODY ordx_format AS

  g_letztes VARCHAR2(32767);

  c_pruefsumme CONSTANT VARCHAR2(100) := '(^|[;,])\s*pruefsumme\s*=\s*[^;,]*';

  FUNCTION merken(p_json VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    g_letztes := p_json;
    RETURN p_json;
  END merken;

  -- pruefsumme=ja in den Optionen?
  FUNCTION mit_pruefsumme(p_optionen VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN REGEXP_LIKE(p_optionen,
                       '(^|[;,])\s*pruefsumme\s*=\s*(ja|true|1|yes)\s*([;,]|$)', 'i');
  END mit_pruefsumme;

  -- Optionen fuer die Java-Engine: ohne pruefsumme (die rechnet DBMS_CRYPTO)
  FUNCTION fuer_engine(p_optionen VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REGEXP_REPLACE(p_optionen, c_pruefsumme, '\1', 1, 0, 'i');
  END fuer_engine;

  -- traegt sha256 in ein Ergebnis ein, wenn die Quelle gelesen werden konnte
  FUNCTION sha_eintragen(p_json VARCHAR2, p_sha VARCHAR2) RETURN VARCHAR2 IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    IF p_sha IS NULL OR l_obj.get('bytes') IS NULL OR l_obj.get('bytes').is_null() THEN
      RETURN p_json;
    END IF;
    l_obj.put('sha256', p_sha);
    RETURN l_obj.to_string;
  END sha_eintragen;

  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_inhalt IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('BLOB ist NULL'));
    END IF;
    IF mit_pruefsumme(p_optionen) THEN
      RETURN merken(sha_eintragen(
        ordx_engine.analysieren_blob(p_inhalt, p_name, fuer_engine(p_optionen)),
        ordx_intern.sha256(p_inhalt)));
    END IF;
    RETURN merken(ordx_engine.analysieren_blob(p_inhalt, p_name, p_optionen));
  END analysieren;

  FUNCTION analysieren(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2 IS
    l_datei  BFILE := p_datei;
    l_dir    VARCHAR2(128);
    l_name   VARCHAR2(4000);
    l_json   VARCHAR2(32767);
    l_offen  BOOLEAN := FALSE;
  BEGIN
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('BFILE ist NULL'));
    END IF;
    DBMS_LOB.FILEGETNAME(l_datei, l_dir, l_name);
    -- mit den Rechten des Aufrufers oeffnen; Fehler (Recht, fehlt) werden zum Befund
    BEGIN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN merken(ordx_engine.fehler_json(l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    BEGIN
      l_json := ordx_engine.analysieren_bfile(l_datei, NVL(p_name, l_name), fuer_engine(p_optionen));
      IF mit_pruefsumme(p_optionen) THEN
        l_json := sha_eintragen(l_json, ordx_source.pruefsumme(l_datei));
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json(SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    RETURN merken(l_json);
  END analysieren;

  FUNCTION analysieren(p_quelle ORDSYS.ORDSource, p_optionen VARCHAR2) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN analysieren(p_quelle.localData, p_quelle.srcName, p_optionen);
      WHEN 'FILE' THEN
        RETURN analysieren(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_optionen);
      WHEN 'HTTP' THEN
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        RETURN merken(ordx_engine.fehler_json('Quelle ohne Inhalt (weder localData noch Datei)'));
    END CASE;
  END analysieren;

  FUNCTION erkennen(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
  BEGIN
    RETURN analysieren(p_inhalt, p_name, NULL);
  END erkennen;

  FUNCTION erkennen(p_datei BFILE, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
  BEGIN
    RETURN analysieren(p_datei, p_name, NULL);
  END erkennen;

  FUNCTION erkennen(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN analysieren(p_quelle, NULL);
  END erkennen;

  FUNCTION pruefen(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN analysieren(p_quelle, 'tiefe=voll; pruefsumme=ja');
  END pruefen;

  FUNCTION letztes_ergebnis RETURN VARCHAR2 IS
  BEGIN
    RETURN g_letztes;
  END letztes_ergebnis;

END ordx_format;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
