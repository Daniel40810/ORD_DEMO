-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 26: Paket ORDX_FORMAT (Stand 7c)
--
-- Formaterkennung und Pruefung fuer BLOB, BFILE und ORDSource. Liefert das
-- Ergebnis als JSON (reines ASCII, hoechstens 32000 Zeichen) und wirft nie;
-- Fehler stehen als Befunde im JSON (Status FEHLER, fehlernummer, fehlertext).
-- Wer eine Ausnahme will, ruft danach ORDX_FEHLER.PRUEFEN.
--
-- Aufbau des JSON (Schluessel wie "soll" im Manifest, doc/KONZEPT.md):
--   status    OK | WARNUNG | FEHLER
--   art       BILD | AUDIO | VIDEO | DOKUMENT
--   format    JFIF, PNGF, WAVE, AIFF, AVI, MOOV, MP4, PDF ... (Kennungen nach
--             Oracle Multimedia)
--   mime, bytes, endung, erkannt (nicht unterstuetztes Format)
--   breite, hoehe, inhaltsformat, kompression, einzelbilder, exif, xmp, gps
--             (Bilder, ab Stufe 3b)
--   kodierung, kompression, kanaele, abtastrate, bits, einzelwerte, dauer_ms,
--   dauer_s, metadaten (Ton, ab 3c; kompression = Oracle-Kennung fuer
--   encoding und compressionType, kodierung = Name nach Java Sound)
--   kompression, breite, hoehe, farbtiefe, farben, aufloesung, bildrate,
--   bildrate_genau, einzelbilder, dauer_ms, dauer_s, bitrate, ton, ton_* (Film, ab 3c)
--   zeichensatz, bom, zeilenende, sprache, seiten, pdf_version, fassungen,
--   verschluesselt (Dokumente; sprache nur aus Angaben im Dokument)
--   sha256    mit pruefsumme=ja
--   pixel_sha256, pixel_bytes (verlustfreie Bilder und Filme mit tiefe=voll)
--   ton_sha256, ton_bytes (Ton und Tonspur mit tiefe=voll, ab 3c)
--   befunde   [{code, stufe, text}], fehlernummer, fehlertext, ordx
--
-- comments (ab 3c): Die Varianten mit p_xml schreiben das Ergebnis zusaetzlich
-- als XML in einen CLOB (Namensraum urn:ordx:medium:1, mit den Metadaten der
-- Datei im Wortlaut) - fuer set_properties(p_set_comments => TRUE).
--
-- Optionen (Text, Trenner ; oder ,):
--   tiefe=struktur|voll   Pruefumfang: voll dekodiert zusaetzlich; bei verlust-
--                         freien Bildern und Filmen mit Pixel-Pruefsumme, bei Ton
--                         mit Ton-Pruefsumme (Java schreibt Pixel und Abtastwerte
--                         in temporaere BLOBs, DBMS_CRYPTO rechnet)
--   pruefsumme=ja         SHA-256 ueber den ganzen Inhalt (rechnet DBMS_CRYPTO,
--                         nicht die Java-Engine: siehe ORDX_INTERN)
--   art=BILD|AUDIO|VIDEO|DOKUMENT   erwartete Art (DOKUMENT nimmt alles)
--
-- Bildwerkstatt (ab 5a): bearbeiten fuehrt einen Befehl der Process-Sprache
-- aus (siehe ORDX_IMAGE.process) und liefert das Ergebnis in einem
-- temporaeren BLOB; befehl_pruefen prueft einen Befehl ohne Bild. Ab 5b
-- bringen wasserzeichen und wasserzeichen_bild einen Text oder ein Bild auf
-- das Bild (applyWatermark). Alle werfen nicht, die oeffentliche API mit
-- Ausnahmen ist ORDX_IMAGE.
--
-- Merkmale (ab 6a): merkmale misst die vier Merkmale von SQL/MM Still Image,
-- aehnlichkeit vergleicht zwei davon (0 = gleich, 100 = voellig verschieden).
-- Die Merkmale stehen als Text im JSON und gehen so auch in den Vergleich:
--   farbe        RRGGBB, Mittel ueber das ganze Bild
--   histogramm   RRGGBB:Prozent ..., hoechstens 100 Farben, zusammen 100, der
--                groesste Anteil zuerst
--   positionen   RRGGBB ..., haeufigste Farbe in 3 x 3 Feldern, zeilenweise
--   textur       Grobheit Kontrast Gerichtetheit (0-100) Richtung (Grad, 0 bis
--                unter 180) Kanten (Prozent)
-- Regeln: doc/pruefung/stufe6a.md. Die Typen dazu fuehrt ORDX_SI.
--
-- Metadaten (ab 7a): metadaten liest EXIF, IPTC und XMP als Dokumente nach
-- Oracles Schemata exif, iptc und xmp; xmp_schreiben setzt XMP in ein Bild
-- (getMetadata, putMetadata - die oeffentliche API mit Ausnahmen ist ORDX_IMAGE).
-- Regeln: doc/pruefung/stufe7a.md.
--
-- Textauszug (ab 7c): textauszug liefert den sichtbaren Text eines Dokuments
-- (TXT, CSV, HTML, RTF, XML, GPX, PDF) als CLOB, fuer den Volltext mit Oracle
-- Text. Regeln: doc/pruefung/stufe7c.md.
--
-- AUTHID CURRENT_USER: Dateien oeffnet dieses Paket mit den Rechten des
-- Aufrufers, bevor die Engine sie liest.
-- ===========================================================================

PROMPT
PROMPT === 26 ORDX: Paket ORDX_FORMAT ===

-- ab 5b: Liste der Wasserzeichen-Eigenschaften (applyWatermark) fuer ORDX und ORD_DEMO
GRANT EXECUTE ON ordsys.ord_str_list TO ordx;
GRANT EXECUTE ON ordsys.ord_str_list TO ord_demo;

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

  -- Wie oben, dazu das Ergebnis als XML in p_xml (ab 3c, fuer comments). Ist
  -- p_xml NULL oder kein temporaerer LOB, legt die Funktion einen temporaeren
  -- CLOB an (Dauer: Sitzung); sonst wird er geleert und neu beschrieben.
  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2,
                       p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2;
  FUNCTION analysieren(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2,
                       p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2;
  FUNCTION analysieren(p_quelle ORDSYS.ORDSource, p_optionen VARCHAR2,
                       p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2;

  -- Volle Pruefung mit Pruefsumme: tiefe=voll; pruefsumme=ja
  FUNCTION pruefen(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;

  -- Einzelbild p_nr (ab 1) eines Films (ab 3c): p_ziel bekommt das Bild als
  -- temporaeren BLOB - JPEG unveraendert, DIB und unkomprimierte QuickTime-
  -- Bilder als BMP. Liefert das JSON (format, mime, bytes, breite, hoehe,
  -- einzelbild, einzelbilder) und wirft nicht; bei FEHLER bleibt p_ziel NULL.
  FUNCTION einzelbild(p_quelle ORDSYS.ORDSource, p_nr NUMBER, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;

  -- Bildwerkstatt (ab 5a): Bild nach p_befehl bearbeiten. p_ziel bekommt das
  -- Ergebnis als neuen temporaeren BLOB (Dauer: Sitzung). Liefert das JSON - die
  -- Analyse des Ergebnisses (format, inhaltsformat, kompression, breite, hoehe,
  -- bytes ...) mit befehl (kanonisch), dauer_ms und den Hinweisen ORDX-0611 bis
  -- 0614 - und wirft nicht; bei FEHLER bleibt p_ziel NULL.
  FUNCTION bearbeiten(p_quelle ORDSYS.ORDSource, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION bearbeiten(p_inhalt BLOB, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION bearbeiten(p_datei BFILE, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;

  -- Befehl ohne Bild pruefen (ab 5a): JSON mit befehl (kanonisch) und zielformat,
  -- bei einem Fehler mit dem Befund (ORDX-0601 ... 0605); wirft nicht
  FUNCTION befehl_pruefen(p_befehl VARCHAR2) RETURN VARCHAR2;

  -- Wasserzeichen (ab 5b, applyWatermark): Text bzw. Bild auf das Bild, Ergebnis
  -- wie bei bearbeiten als neuer temporaerer BLOB in p_ziel (Format, Inhalts- und
  -- Kompressionsformat der Quelle). p_eigenschaften: "name=wert" je Zeile (siehe
  -- eigenschaften). Das JSON hat zusaetzlich wasserzeichen (wirksame
  -- Eigenschaften), schrift (bei Text) und logging (englisch wie bei Oracle, leer
  -- ohne Auffaelligkeit); Hinweise ORDX-0615 ... 0618. Wirft nicht.
  FUNCTION wasserzeichen(p_quelle ORDSYS.ORDSource, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen(p_inhalt BLOB, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen(p_datei BFILE, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_bild(p_quelle ORDSYS.ORDSource, p_bild ORDSYS.ORDSource, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_bild(p_inhalt BLOB, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_bild(p_datei BFILE, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION wasserzeichen_bild(p_datei BFILE, p_name VARCHAR2, p_bild BFILE, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;

  -- Eintraege einer ORD_STR_LIST ("name=wert") als Text, je Eintrag eine Zeile
  -- (fuer p_eigenschaften); NULL bleibt NULL
  FUNCTION eigenschaften(p_liste ORDSYS.ORD_STR_LIST) RETURN VARCHAR2;

  -- Merkmale eines Bildes (ab 6a) als JSON: farbe, histogramm, positionen, textur
  -- (siehe Kopf), dazu format, mime, bytes, breite, hoehe, inhaltsformat,
  -- kompression und dauer_ms; wirft nicht
  FUNCTION merkmale(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION merkmale(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;
  FUNCTION merkmale(p_datei BFILE, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;

  -- Vergleicht zwei Merkmale (ab 6a), jeweils "farbe|histogramm|positionen|textur";
  -- jeder Teil darf leer sein. Ergebnis "Farbe;Histogramm;Position;Textur", je 0 bis
  -- 100 mit Punkt, leer = nicht vergleichbar. Bei einem Fehler das JSON mit dem
  -- Befund (beginnt mit {); wirft nicht
  FUNCTION aehnlichkeit(p_gesucht VARCHAR2, p_bild VARCHAR2) RETURN VARCHAR2;

  -- Metadaten (ab 7a, getMetadata): die Dokumente nach Oracles Schemata xmp, exif
  -- und iptc in einem Element metadaten in p_xml (neuer temporaerer CLOB; NULL bei
  -- FEHLER). p_typ: ALL, ORDIMAGE, EXIF, IPTC, IPTC-IIM oder XMP. JSON mit format,
  -- metadatentyp, metadaten (was die Datei hat), dokumente und den Befunden
  -- (ORDX-0210 kaputter Block, 0810 ausgelassener Wert, 0801 Typ). Wirft nicht.
  FUNCTION metadaten(p_quelle ORDSYS.ORDSource, p_typ VARCHAR2, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2;
  FUNCTION metadaten(p_inhalt BLOB, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2;
  FUNCTION metadaten(p_datei BFILE, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2;

  -- XMP schreiben (ab 7a, putMetadata): p_xmp ein Dokument xmpMetadata nach
  -- Oracles Schema, p_kodierung UTF-8 (NULL), UTF-16, UTF-16BE oder UTF-16LE. Das
  -- Ergebnis als neuer temporaerer BLOB in p_ziel wie bei bearbeiten; JSON die
  -- Analyse des Ergebnisses mit xmp_bytes und kodierung, oder ein Befund (ORDX-0802
  -- bis 0805); bei FEHLER bleibt p_ziel NULL. Wirft nicht.
  FUNCTION xmp_schreiben(p_quelle ORDSYS.ORDSource, p_xmp CLOB, p_kodierung VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION xmp_schreiben(p_inhalt BLOB, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;
  FUNCTION xmp_schreiben(p_datei BFILE, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2;

  -- Textauszug (ab 7c): der sichtbare Text eines Dokuments in p_text (neuer
  -- temporaerer CLOB; NULL bei FEHLER). JSON die Analyse des Dokuments (format,
  -- zeichensatz, sprache, seiten, Befunde ...) mit text_zeichen und text_woerter
  -- (Folgen von Buchstaben und Ziffern); dazu ORDX-0520 kein Text (kein Dokument,
  -- verschluesselt), 0521 Text unvollstaendig, 0522 Zeichen ohne Unicode, 0523 leer.
  -- Wirft nicht.
  FUNCTION textauszug(p_quelle ORDSYS.ORDSource, p_text IN OUT NOCOPY CLOB) RETURN VARCHAR2;
  FUNCTION textauszug(p_inhalt BLOB, p_name VARCHAR2, p_text IN OUT NOCOPY CLOB) RETURN VARCHAR2;
  FUNCTION textauszug(p_datei BFILE, p_name VARCHAR2, p_text IN OUT NOCOPY CLOB) RETURN VARCHAR2;

  -- Ergebnis des letzten Aufrufs in dieser Sitzung (auch nach ORDX_IMAGE.set_properties)
  FUNCTION letztes_ergebnis RETURN VARCHAR2;

  -- Wert eines Schluessels aus einem Ergebnis-JSON als Text (Zahlen und
  -- Wahrheitswerte wie im JSON geschrieben); NULL, wenn er fehlt (ab 3c)
  FUNCTION wert(p_ergebnis VARCHAR2, p_schluessel VARCHAR2) RETURN VARCHAR2;

END ordx_format;
/

CREATE OR REPLACE PACKAGE BODY ordx_format AS

  g_letztes VARCHAR2(32767);

  c_pruefsumme CONSTANT VARCHAR2(100) := '(^|[;,])\s*pruefsumme\s*=\s*[^;,]*';

  -- tiefe=voll in den Optionen?
  FUNCTION mit_voll(p_optionen VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN REGEXP_LIKE(p_optionen, '(^|[;,])\s*tiefe\s*=\s*voll\s*([;,]|$)', 'i');
  END mit_voll;

  -- traegt <p_praefix>_sha256 ein, wenn Java die Daten vollstaendig in den
  -- BLOB geschrieben hat (<p_praefix>_bytes = Laenge des BLOB)
  PROCEDURE summe_eintragen(p_obj IN OUT NOCOPY JSON_OBJECT_T, p_praefix VARCHAR2, p_lob BLOB) IS
  BEGIN
    IF p_lob IS NULL OR NOT p_obj.has(p_praefix || '_bytes') OR p_obj.has(p_praefix || '_sha256')
       OR p_obj.get_number(p_praefix || '_bytes') <> DBMS_LOB.GETLENGTH(p_lob) THEN
      RETURN;
    END IF;
    p_obj.put(p_praefix || '_sha256', ordx_intern.sha256(p_lob));
  END summe_eintragen;

  -- Pixel- und Ton-Pruefsumme nachtragen (tiefe=voll)
  FUNCTION summen_eintragen(p_json VARCHAR2, p_pixel BLOB, p_ton BLOB) RETURN VARCHAR2 IS
    l_obj JSON_OBJECT_T;
  BEGIN
    IF p_pixel IS NULL AND p_ton IS NULL THEN
      RETURN p_json;
    END IF;
    l_obj := JSON_OBJECT_T.parse(p_json);
    summe_eintragen(l_obj, 'pixel', p_pixel);
    summe_eintragen(l_obj, 'ton', p_ton);
    RETURN l_obj.to_string;
  END summen_eintragen;

  PROCEDURE frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  -- temporaerer BLOB fuer Pixel oder Abtastwerte
  FUNCTION neu_blob RETURN BLOB IS
    l_lob BLOB;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_lob, TRUE, DBMS_LOB.SESSION);
    RETURN l_lob;
  END neu_blob;

  -- p_xml beschreibbar machen: ein temporaerer CLOB bleibt (Java leert ihn),
  -- sonst (NULL, Locator einer Tabelle, EMPTY_CLOB) ein neuer temporaerer CLOB
  PROCEDURE xml_vorbereiten(p_xml IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_xml IS NULL OR DBMS_LOB.ISTEMPORARY(p_xml) <> 1 THEN
      p_xml := NULL;
      DBMS_LOB.CREATETEMPORARY(p_xml, TRUE, DBMS_LOB.SESSION);
    END IF;
  END xml_vorbereiten;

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

  -- Aufruf der Engine fuer einen lesbaren BLOB (Laenge > 0 oder temporaer);
  -- p_mit_xml: das XML fuer comments in p_xml schreiben
  FUNCTION blob_analysieren(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2,
                            p_mit_xml BOOLEAN, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_json  VARCHAR2(32767);
    l_pixel BLOB;
    l_ton   BLOB;
  BEGIN
    IF mit_voll(p_optionen) OR p_mit_xml THEN
      IF mit_voll(p_optionen) THEN
        l_pixel := neu_blob;
        l_ton   := neu_blob;
      END IF;
      BEGIN
        l_json := summen_eintragen(
          ordx_engine.analysieren_blob_voll(p_inhalt, p_name, fuer_engine(p_optionen), l_pixel, l_ton, p_xml),
          l_pixel, l_ton);
      EXCEPTION
        WHEN OTHERS THEN
          frei(l_pixel);
          frei(l_ton);
          RAISE;
      END;
      frei(l_pixel);
      frei(l_ton);
    ELSE
      l_json := ordx_engine.analysieren_blob(p_inhalt, p_name, fuer_engine(p_optionen));
    END IF;
    IF mit_pruefsumme(p_optionen) THEN
      l_json := sha_eintragen(l_json, ordx_intern.sha256(p_inhalt));
    END IF;
    RETURN l_json;
  END blob_analysieren;

  FUNCTION blob_lesen(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2,
                      p_mit_xml BOOLEAN, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    IF p_inhalt IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('BLOB ist NULL'));
    END IF;
    -- Ein leerer Locator (EMPTY_BLOB in einer Variablen, z. B. aus ordx_image.init)
    -- laesst sich aus Java nicht lesen ("ungueltiger leerer LOB-Vorgang",
    -- Selbsttest 3b). Die Engine bekommt dann einen leeren temporaeren BLOB und
    -- meldet wie bei jeder leeren Quelle ORDX-0101 (ORA-20701).
    IF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
      l_leer := neu_blob;
      BEGIN
        l_json := blob_analysieren(l_leer, p_name, p_optionen, p_mit_xml, p_xml);
      EXCEPTION
        WHEN OTHERS THEN
          frei(l_leer);
          RAISE;
      END;
      frei(l_leer);
      RETURN merken(l_json);
    END IF;
    RETURN merken(blob_analysieren(p_inhalt, p_name, p_optionen, p_mit_xml, p_xml));
  END blob_lesen;

  FUNCTION bfile_lesen(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2,
                       p_mit_xml BOOLEAN, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_datei  BFILE := p_datei;
    l_dir    VARCHAR2(128);
    l_name   VARCHAR2(4000);
    l_json   VARCHAR2(32767);
    l_offen  BOOLEAN := FALSE;
    l_pixel  BLOB;
    l_ton    BLOB;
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
      IF mit_voll(p_optionen) OR p_mit_xml THEN
        IF mit_voll(p_optionen) THEN
          l_pixel := neu_blob;
          l_ton   := neu_blob;
        END IF;
        l_json := summen_eintragen(ordx_engine.analysieren_bfile_voll(l_datei, NVL(p_name, l_name),
                                     fuer_engine(p_optionen), l_pixel, l_ton, p_xml), l_pixel, l_ton);
      ELSE
        l_json := ordx_engine.analysieren_bfile(l_datei, NVL(p_name, l_name), fuer_engine(p_optionen));
      END IF;
      IF mit_pruefsumme(p_optionen) THEN
        l_json := sha_eintragen(l_json, ordx_source.pruefsumme(l_datei));
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json(SQLERRM);
    END;
    frei(l_pixel);
    frei(l_ton);
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    RETURN merken(l_json);
  END bfile_lesen;

  FUNCTION quelle_lesen(p_quelle ORDSYS.ORDSource, p_optionen VARCHAR2,
                        p_mit_xml BOOLEAN, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN blob_lesen(p_quelle.localData, p_quelle.srcName, p_optionen, p_mit_xml, p_xml);
      WHEN 'FILE' THEN
        RETURN bfile_lesen(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_optionen, p_mit_xml, p_xml);
      WHEN 'HTTP' THEN
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        RETURN merken(ordx_engine.fehler_json('Quelle ohne Inhalt (weder localData noch Datei)'));
    END CASE;
  END quelle_lesen;

  -- ------------------------------------------------------------ oeffentlich

  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2 IS
    l_kein CLOB;
  BEGIN
    RETURN blob_lesen(p_inhalt, p_name, p_optionen, FALSE, l_kein);
  END analysieren;

  FUNCTION analysieren(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2) RETURN VARCHAR2 IS
    l_kein CLOB;
  BEGIN
    RETURN bfile_lesen(p_datei, p_name, p_optionen, FALSE, l_kein);
  END analysieren;

  FUNCTION analysieren(p_quelle ORDSYS.ORDSource, p_optionen VARCHAR2) RETURN VARCHAR2 IS
    l_kein CLOB;
  BEGIN
    RETURN quelle_lesen(p_quelle, p_optionen, FALSE, l_kein);
  END analysieren;

  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2, p_optionen VARCHAR2,
                       p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
  BEGIN
    xml_vorbereiten(p_xml);
    RETURN blob_lesen(p_inhalt, p_name, p_optionen, TRUE, p_xml);
  END analysieren;

  FUNCTION analysieren(p_datei BFILE, p_name VARCHAR2, p_optionen VARCHAR2,
                       p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
  BEGIN
    xml_vorbereiten(p_xml);
    RETURN bfile_lesen(p_datei, p_name, p_optionen, TRUE, p_xml);
  END analysieren;

  FUNCTION analysieren(p_quelle ORDSYS.ORDSource, p_optionen VARCHAR2,
                       p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
  BEGIN
    xml_vorbereiten(p_xml);
    RETURN quelle_lesen(p_quelle, p_optionen, TRUE, p_xml);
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

  FUNCTION einzelbild(p_quelle ORDSYS.ORDSource, p_nr NUMBER, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_art   VARCHAR2(10) := ordx_source.quellart(p_quelle);
    l_datei BFILE;
    l_leer  BLOB;
    l_nr    VARCHAR2(50);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    -- die Nummer geht als Text an die Engine: NULL, 1.5 oder 0 meldet sie als
    -- ORDX-0413 (ORA-20707) mit der Zahl der Einzelbilder
    l_nr := NVL(TO_CHAR(p_nr, 'TM9', 'NLS_NUMERIC_CHARACTERS=''.,'''), 'NULL');
    frei(p_ziel);
    p_ziel := neu_blob;
    BEGIN
      IF l_art = 'LOCAL' AND DBMS_LOB.GETLENGTH(p_quelle.localData) = 0 THEN
        -- leerer Locator: wie bei analysieren ein leerer temporaerer BLOB (ORDX-0101)
        l_leer := neu_blob;
        l_json := ordx_engine.einzelbild_blob(l_leer, p_quelle.srcName, l_nr, p_ziel);
        frei(l_leer);
      ELSIF l_art = 'LOCAL' THEN
        l_json := ordx_engine.einzelbild_blob(p_quelle.localData, p_quelle.srcName, l_nr, p_ziel);
      ELSIF l_art = 'FILE' THEN
        l_datei := ordx_source.get_bfile(p_quelle);
        IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
          DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
          l_offen := TRUE;
        END IF;
        l_json := ordx_engine.einzelbild_bfile(l_datei, p_quelle.srcName, l_nr, p_ziel);
        IF l_offen THEN
          DBMS_LOB.FILECLOSE(l_datei);
          l_offen := FALSE;
        END IF;
      ELSE
        l_json := ordx_engine.fehler_json('einzelbild: Quelle ohne lesbaren Inhalt (' || l_art || ')');
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        IF l_offen THEN
          DBMS_LOB.FILECLOSE(l_datei);
        END IF;
        frei(l_leer);
        l_json := ordx_engine.fehler_json('einzelbild: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END einzelbild;

  -- ------------------------------------------------- Bildwerkstatt (ab 5a)

  FUNCTION bearbeiten(p_inhalt BLOB, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_ziel := neu_blob;
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('bearbeiten: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        -- leerer Locator: wie bei analysieren ein leerer temporaerer BLOB (ORDX-0101)
        l_leer := neu_blob;
        l_json := ordx_engine.bearbeiten_blob(l_leer, p_name, p_befehl, p_ziel);
        frei(l_leer);
      ELSE
        l_json := ordx_engine.bearbeiten_blob(p_inhalt, p_name, p_befehl, p_ziel);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('bearbeiten: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END bearbeiten;

  FUNCTION bearbeiten(p_datei BFILE, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    p_ziel := NULL;
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('bearbeiten: BFILE ist NULL'));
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
    p_ziel := neu_blob;
    BEGIN
      l_json := ordx_engine.bearbeiten_bfile(l_datei, NVL(p_name, l_name), p_befehl, p_ziel);
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json('bearbeiten: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END bearbeiten;

  FUNCTION bearbeiten(p_quelle ORDSYS.ORDSource, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN bearbeiten(p_quelle.localData, p_quelle.srcName, p_befehl, p_ziel);
      WHEN 'FILE' THEN
        RETURN bearbeiten(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_befehl, p_ziel);
      WHEN 'HTTP' THEN
        p_ziel := NULL;
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        p_ziel := NULL;
        RETURN merken(ordx_engine.fehler_json('Quelle ohne Inhalt (weder localData noch Datei)'));
    END CASE;
  END bearbeiten;

  FUNCTION befehl_pruefen(p_befehl VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_engine.befehl_pruefen(p_befehl);
  EXCEPTION
    WHEN OTHERS THEN
      RETURN ordx_engine.fehler_json('befehl_pruefen: ' || SQLERRM);
  END befehl_pruefen;

  -- ------------------------------------------------- Wasserzeichen (ab 5b)

  FUNCTION eigenschaften(p_liste ORDSYS.ORD_STR_LIST) RETURN VARCHAR2 IS
    l_text VARCHAR2(32767);
    l_i    PLS_INTEGER;
  BEGIN
    IF p_liste IS NULL THEN
      RETURN NULL;
    END IF;
    l_i := p_liste.FIRST;
    WHILE l_i IS NOT NULL LOOP
      IF p_liste(l_i) IS NOT NULL THEN
        l_text := SUBSTR(l_text || CASE WHEN l_text IS NOT NULL THEN CHR(10) END
                         || REPLACE(REPLACE(p_liste(l_i), CHR(13), ' '), CHR(10), ' '), 1, 32000);
      END IF;
      l_i := p_liste.NEXT(l_i);
    END LOOP;
    RETURN l_text;
  END eigenschaften;

  -- Datei als temporaerer BLOB (fuer ein Wasserzeichenbild aus einem BFILE); wirft
  FUNCTION datei_laden(p_datei BFILE) RETURN BLOB IS
    l_datei BFILE := p_datei;
    l_lob   BLOB := neu_blob;
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_offen BOOLEAN := FALSE;
  BEGIN
    IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
      DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
      l_offen := TRUE;
    END IF;
    IF DBMS_LOB.GETLENGTH(l_datei) > 0 THEN
      DBMS_LOB.LOADBLOBFROMFILE(l_lob, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    END IF;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    RETURN l_lob;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      frei(l_lob);
      RAISE;
  END datei_laden;

  FUNCTION wasserzeichen(p_inhalt BLOB, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_ziel := neu_blob;
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('wasserzeichen: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_json := ordx_engine.wasserzeichen_text_blob(l_leer, p_name, p_text, p_eigenschaften, p_ziel);
        frei(l_leer);
      ELSE
        l_json := ordx_engine.wasserzeichen_text_blob(p_inhalt, p_name, p_text, p_eigenschaften, p_ziel);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('wasserzeichen: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END wasserzeichen;

  FUNCTION wasserzeichen(p_datei BFILE, p_name VARCHAR2, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    p_ziel := NULL;
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('wasserzeichen: BFILE ist NULL'));
    END IF;
    DBMS_LOB.FILEGETNAME(l_datei, l_dir, l_name);
    BEGIN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN merken(ordx_engine.fehler_json(l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    p_ziel := neu_blob;
    BEGIN
      l_json := ordx_engine.wasserzeichen_text_bfile(l_datei, NVL(p_name, l_name), p_text, p_eigenschaften, p_ziel);
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json('wasserzeichen: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END wasserzeichen;

  FUNCTION wasserzeichen(p_quelle ORDSYS.ORDSource, p_text VARCHAR2, p_eigenschaften VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN wasserzeichen(p_quelle.localData, p_quelle.srcName, p_text, p_eigenschaften, p_ziel);
      WHEN 'FILE' THEN
        RETURN wasserzeichen(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_text, p_eigenschaften, p_ziel);
      WHEN 'HTTP' THEN
        p_ziel := NULL;
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        p_ziel := NULL;
        RETURN merken(ordx_engine.fehler_json('Quelle ohne Inhalt (weder localData noch Datei)'));
    END CASE;
  END wasserzeichen;

  FUNCTION wasserzeichen_bild(p_inhalt BLOB, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_json  VARCHAR2(32767);
    l_leer  BLOB;
    l_leer2 BLOB;
    l_q     BLOB := p_inhalt;
    l_b     BLOB := p_bild;
  BEGIN
    p_ziel := neu_blob;
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('wasserzeichen_bild: BLOB ist NULL');
      ELSIF p_bild IS NULL THEN
        l_json := ordx_engine.fehler_json('wasserzeichen_bild: Wasserzeichenbild ist NULL');
      ELSE
        -- leere Locatoren wie bei analysieren durch leere temporaere BLOBs ersetzen (ORDX-0101)
        IF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
          l_leer := neu_blob;
          l_q := l_leer;
        END IF;
        IF DBMS_LOB.GETLENGTH(p_bild) = 0 THEN
          l_leer2 := neu_blob;
          l_b := l_leer2;
        END IF;
        l_json := ordx_engine.wasserzeichen_bild_blob(l_q, p_name, l_b, p_eigenschaften, p_ziel);
      END IF;
      frei(l_leer);
      frei(l_leer2);
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        frei(l_leer2);
        l_json := ordx_engine.fehler_json('wasserzeichen_bild: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END wasserzeichen_bild;

  FUNCTION wasserzeichen_bild(p_datei BFILE, p_name VARCHAR2, p_bild BLOB, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
    l_leer  BLOB;
    l_b     BLOB := p_bild;
  BEGIN
    p_ziel := NULL;
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('wasserzeichen_bild: BFILE ist NULL'));
    END IF;
    IF p_bild IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('wasserzeichen_bild: Wasserzeichenbild ist NULL'));
    END IF;
    DBMS_LOB.FILEGETNAME(l_datei, l_dir, l_name);
    BEGIN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN merken(ordx_engine.fehler_json(l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    p_ziel := neu_blob;
    BEGIN
      IF DBMS_LOB.GETLENGTH(p_bild) = 0 THEN
        l_leer := neu_blob;
        l_b := l_leer;
      END IF;
      l_json := ordx_engine.wasserzeichen_bild_bfile(l_datei, NVL(p_name, l_name), l_b, p_eigenschaften, p_ziel);
      frei(l_leer);
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('wasserzeichen_bild: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END wasserzeichen_bild;

  FUNCTION wasserzeichen_bild(p_datei BFILE, p_name VARCHAR2, p_bild BFILE, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_bild BLOB;
    l_dir  VARCHAR2(128);
    l_name VARCHAR2(4000);
    l_json VARCHAR2(32767);
  BEGIN
    p_ziel := NULL;
    IF p_bild IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('wasserzeichen_bild: Wasserzeichenbild ist NULL'));
    END IF;
    BEGIN
      l_bild := datei_laden(p_bild);
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_LOB.FILEGETNAME(p_bild, l_dir, l_name);
        RETURN merken(ordx_engine.fehler_json('Wasserzeichenbild ' || l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    l_json := wasserzeichen_bild(p_datei, p_name, l_bild, p_eigenschaften, p_ziel);
    frei(l_bild);
    RETURN l_json;
  END wasserzeichen_bild;

  FUNCTION wasserzeichen_bild(p_quelle ORDSYS.ORDSource, p_bild ORDSYS.ORDSource, p_eigenschaften VARCHAR2,
                              p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_art  VARCHAR2(10) := ordx_source.quellart(p_quelle);
    l_bart VARCHAR2(10) := ordx_source.quellart(p_bild);
    l_bild BLOB;
    l_temp BOOLEAN := FALSE;
    l_json VARCHAR2(32767);
  BEGIN
    p_ziel := NULL;
    IF l_bart = 'LOCAL' THEN
      l_bild := p_bild.localData;
    ELSIF l_bart = 'FILE' THEN
      BEGIN
        l_bild := datei_laden(ordx_source.get_bfile(p_bild));
        l_temp := TRUE;
      EXCEPTION
        WHEN OTHERS THEN
          RETURN merken(ordx_engine.fehler_json('Wasserzeichenbild ' || ordx_source.get_source_information(p_bild)
                 || ': ' || SQLERRM));
      END;
    ELSIF l_bart = 'HTTP' THEN
      RETURN merken(ordx_engine.fehler_json('Wasserzeichenbild: HTTP-Quellen liest ORDX nicht ('
             || ordx_source.get_source_information(p_bild) || ')'));
    ELSE
      RETURN merken(ordx_engine.fehler_json('Wasserzeichenbild: Quelle ohne Inhalt (weder localData noch Datei)'));
    END IF;
    CASE l_art
      WHEN 'LOCAL' THEN
        l_json := wasserzeichen_bild(p_quelle.localData, p_quelle.srcName, l_bild, p_eigenschaften, p_ziel);
      WHEN 'FILE' THEN
        l_json := wasserzeichen_bild(ordx_source.get_bfile(p_quelle), p_quelle.srcName, l_bild, p_eigenschaften,
                                     p_ziel);
      WHEN 'HTTP' THEN
        l_json := merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
                  || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        l_json := merken(ordx_engine.fehler_json('Quelle ohne Inhalt (weder localData noch Datei)'));
    END CASE;
    IF l_temp THEN
      frei(l_bild);
    END IF;
    RETURN l_json;
  END wasserzeichen_bild;

  -- -------------------------------------- Merkmale, Aehnlichkeit (ab 6a)

  FUNCTION merkmale(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('merkmale: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        -- leerer Locator: wie bei analysieren ein leerer temporaerer BLOB (ORDX-0101)
        l_leer := neu_blob;
        l_json := ordx_engine.merkmale_blob(l_leer, p_name);
        frei(l_leer);
      ELSE
        l_json := ordx_engine.merkmale_blob(p_inhalt, p_name);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('merkmale: ' || SQLERRM);
    END;
    RETURN merken(l_json);
  END merkmale;

  FUNCTION merkmale(p_datei BFILE, p_name VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('merkmale: BFILE ist NULL'));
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
      l_json := ordx_engine.merkmale_bfile(l_datei, NVL(p_name, l_name));
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json('merkmale: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    RETURN merken(l_json);
  END merkmale;

  FUNCTION merkmale(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN merkmale(p_quelle.localData, p_quelle.srcName);
      WHEN 'FILE' THEN
        RETURN merkmale(ordx_source.get_bfile(p_quelle), p_quelle.srcName);
      WHEN 'HTTP' THEN
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        RETURN merken(ordx_engine.fehler_json('Quelle ohne Inhalt (weder localData noch Datei)'));
    END CASE;
  END merkmale;

  FUNCTION aehnlichkeit(p_gesucht VARCHAR2, p_bild VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_engine.aehnlichkeit(p_gesucht, p_bild);
  EXCEPTION
    WHEN OTHERS THEN
      RETURN ordx_engine.fehler_json('aehnlichkeit: ' || SQLERRM);
  END aehnlichkeit;

  -- ------------------------------------------------------- Metadaten (ab 7a)

  PROCEDURE frei_clob(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei_clob;

  FUNCTION metadaten(p_inhalt BLOB, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_xml := NULL;
    DBMS_LOB.CREATETEMPORARY(p_xml, TRUE, DBMS_LOB.SESSION);
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('metadaten: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_json := ordx_engine.metadaten_blob(l_leer, p_name, p_typ, p_xml);
        frei(l_leer);
      ELSE
        l_json := ordx_engine.metadaten_blob(p_inhalt, p_name, p_typ, p_xml);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('metadaten: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei_clob(p_xml);
    END IF;
    RETURN merken(l_json);
  END metadaten;

  FUNCTION metadaten(p_datei BFILE, p_name VARCHAR2, p_typ VARCHAR2, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    p_xml := NULL;
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('metadaten: BFILE ist NULL'));
    END IF;
    DBMS_LOB.FILEGETNAME(l_datei, l_dir, l_name);
    BEGIN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN merken(ordx_engine.fehler_json(l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    DBMS_LOB.CREATETEMPORARY(p_xml, TRUE, DBMS_LOB.SESSION);
    BEGIN
      l_json := ordx_engine.metadaten_bfile(l_datei, NVL(p_name, l_name), p_typ, p_xml);
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json('metadaten: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei_clob(p_xml);
    END IF;
    RETURN merken(l_json);
  END metadaten;

  FUNCTION metadaten(p_quelle ORDSYS.ORDSource, p_typ VARCHAR2, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN metadaten(p_quelle.localData, p_quelle.srcName, p_typ, p_xml);
      WHEN 'FILE' THEN
        RETURN metadaten(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_typ, p_xml);
      WHEN 'HTTP' THEN
        p_xml := NULL;
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        p_xml := NULL;
        RETURN merken(ordx_engine.fehler_json('metadaten: Quelle ohne lesbaren Inhalt (' || l_art || ')'));
    END CASE;
  END metadaten;

  FUNCTION xmp_schreiben(p_inhalt BLOB, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_ziel := neu_blob;
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('xmp_schreiben: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_json := ordx_engine.xmp_schreiben_blob(l_leer, p_name, p_xmp, p_kodierung, p_ziel);
        frei(l_leer);
      ELSE
        l_json := ordx_engine.xmp_schreiben_blob(p_inhalt, p_name, p_xmp, p_kodierung, p_ziel);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('xmp_schreiben: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END xmp_schreiben;

  FUNCTION xmp_schreiben(p_datei BFILE, p_name VARCHAR2, p_xmp CLOB, p_kodierung VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    p_ziel := NULL;
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('xmp_schreiben: BFILE ist NULL'));
    END IF;
    DBMS_LOB.FILEGETNAME(l_datei, l_dir, l_name);
    BEGIN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN merken(ordx_engine.fehler_json(l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    p_ziel := neu_blob;
    BEGIN
      l_json := ordx_engine.xmp_schreiben_bfile(l_datei, NVL(p_name, l_name), p_xmp, p_kodierung, p_ziel);
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json('xmp_schreiben: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN merken(l_json);
  END xmp_schreiben;

  FUNCTION xmp_schreiben(p_quelle ORDSYS.ORDSource, p_xmp CLOB, p_kodierung VARCHAR2,
                         p_ziel IN OUT NOCOPY BLOB) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN xmp_schreiben(p_quelle.localData, p_quelle.srcName, p_xmp, p_kodierung, p_ziel);
      WHEN 'FILE' THEN
        RETURN xmp_schreiben(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_xmp, p_kodierung, p_ziel);
      WHEN 'HTTP' THEN
        p_ziel := NULL;
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        p_ziel := NULL;
        RETURN merken(ordx_engine.fehler_json('xmp_schreiben: Quelle ohne lesbaren Inhalt (' || l_art || ')'));
    END CASE;
  END xmp_schreiben;

  -- ------------------------------------------------------ Textauszug (ab 7c)

  FUNCTION textauszug(p_inhalt BLOB, p_name VARCHAR2, p_text IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_text := NULL;
    DBMS_LOB.CREATETEMPORARY(p_text, TRUE, DBMS_LOB.SESSION);
    BEGIN
      IF p_inhalt IS NULL THEN
        l_json := ordx_engine.fehler_json('textauszug: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_json := ordx_engine.text_blob(l_leer, p_name, p_text);
        frei(l_leer);
      ELSE
        l_json := ordx_engine.text_blob(p_inhalt, p_name, p_text);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        frei(l_leer);
        l_json := ordx_engine.fehler_json('textauszug: ' || SQLERRM);
    END;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei_clob(p_text);
    END IF;
    RETURN merken(l_json);
  END textauszug;

  FUNCTION textauszug(p_datei BFILE, p_name VARCHAR2, p_text IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_dir   VARCHAR2(128);
    l_name  VARCHAR2(4000);
    l_offen BOOLEAN := FALSE;
    l_json  VARCHAR2(32767);
  BEGIN
    p_text := NULL;
    IF l_datei IS NULL THEN
      RETURN merken(ordx_engine.fehler_json('textauszug: BFILE ist NULL'));
    END IF;
    DBMS_LOB.FILEGETNAME(l_datei, l_dir, l_name);
    BEGIN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN merken(ordx_engine.fehler_json(l_dir || '/' || l_name || ': ' || SQLERRM));
    END;
    DBMS_LOB.CREATETEMPORARY(p_text, TRUE, DBMS_LOB.SESSION);
    BEGIN
      l_json := ordx_engine.text_bfile(l_datei, NVL(p_name, l_name), p_text);
    EXCEPTION
      WHEN OTHERS THEN
        l_json := ordx_engine.fehler_json('textauszug: ' || SQLERRM);
    END;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
    IF ordx_fehler.status(l_json) = 'FEHLER' THEN
      frei_clob(p_text);
    END IF;
    RETURN merken(l_json);
  END textauszug;

  FUNCTION textauszug(p_quelle ORDSYS.ORDSource, p_text IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_art VARCHAR2(10) := ordx_source.quellart(p_quelle);
  BEGIN
    CASE l_art
      WHEN 'LOCAL' THEN
        RETURN textauszug(p_quelle.localData, p_quelle.srcName, p_text);
      WHEN 'FILE' THEN
        RETURN textauszug(ordx_source.get_bfile(p_quelle), p_quelle.srcName, p_text);
      WHEN 'HTTP' THEN
        p_text := NULL;
        RETURN merken(ordx_engine.fehler_json('HTTP-Quellen liest ORDX nicht ('
               || ordx_source.get_source_information(p_quelle) || ')'));
      ELSE
        p_text := NULL;
        RETURN merken(ordx_engine.fehler_json('textauszug: Quelle ohne lesbaren Inhalt (' || l_art || ')'));
    END CASE;
  END textauszug;

  FUNCTION letztes_ergebnis RETURN VARCHAR2 IS
  BEGIN
    RETURN g_letztes;
  END letztes_ergebnis;

  FUNCTION wert(p_ergebnis VARCHAR2, p_schluessel VARCHAR2) RETURN VARCHAR2 IS
    l_obj JSON_OBJECT_T;
    l_el  JSON_ELEMENT_T;
  BEGIN
    IF p_ergebnis IS NULL OR p_schluessel IS NULL THEN
      RETURN NULL;
    END IF;
    l_obj := JSON_OBJECT_T.parse(p_ergebnis);
    l_el  := l_obj.get(p_schluessel);
    IF l_el IS NULL THEN
      RETURN NULL;
    ELSIF l_el.is_null THEN
      RETURN NULL;
    ELSIF l_el.is_string THEN
      RETURN l_obj.get_string(p_schluessel);
    END IF;
    RETURN l_el.to_string;
  END wert;

END ordx_format;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
