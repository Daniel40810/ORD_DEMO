-- ===========================================================================
-- ORD_DEMO - Stufe 8a / 26a: Paket ORDX_MODERN (BLOB hinein, JSON heraus)
--
-- Die Engine fuer Daten ohne Oracle Multimedia: Inhalte sind BLOBs, Ergebnisse
-- haben den Typ JSON von 21c. Das Paket benutzt nur ORDX_ENGINE, ORDX_INTERN
-- und ORDX_FEHLER und nennt keinen Typ und kein Schema von ORDSYS - faellt
-- ORDIM weg (Upgrade auf 26ai), bleibt es gueltig. Die uebrigen ORDX-Pakete
-- (ORDX_FORMAT, ORDX_IMAGE ...) nehmen ORDSYS-Objekte entgegen und fallen mit.
--
-- Beispiele (als ORD_DEMO):
--   SELECT JSON_SERIALIZE(ordx.ordx_modern.analysieren(inhalt) PRETTY)
--     FROM ka_modern WHERE kennung = 'B01';
--   SELECT ordx.ordx_modern.metadaten(inhalt) FROM ka_modern WHERE kennung = 'V03';
--
-- Ergebnis wie bei ORDX_FORMAT: status OK, WARNUNG oder FEHLER, dazu befunde;
-- keine Funktion wirft wegen eines Inhalts. p_name (Dateiname) hilft bei der
-- Endungspruefung und darf fehlen.
--
-- Metadaten als JSON (auch aus schon gelesenen Dokumenten, exif_json ...):
--   exif   je Verzeichnis (TiffIfd, ExifIfd, GpsIfd ...) ein Objekt mit den
--          Feldnamen aus Oracles Schema. Zahlen und Zeiten nach der festen
--          Feldliste aus diesem Schema (c_zahlen, c_zeiten), nicht nach dem
--          Aussehen: ExifVersion "0232" bleibt Text. Zeitpunkte haben den
--          JSON-Typ timestamp, Tage ohne Uhrzeit date. Was sich nicht wandeln
--          laesst, bleibt Text. Beim Lesen: JSON_VALUE ... RETURNING DATE laesst
--          die Uhrzeit weg, RETURNING TIMESTAMP nicht
--   iptc   die Feldnamen aus Oracles Schema; was dort mehrfach vorkommen darf
--          (keyword, byline ...), ist immer eine Liste
--   xmp    Schluessel mit Praefix wie in der Datei (dc:title). Eine Liste nur,
--          wo XMP eine hat (rdf:Bag, rdf:Seq). Sprachfassungen (rdf:Alt): der
--          Text fuer x-default unter dem Namen, andere Sprachen unter
--          name@sprache. Felder einer Struktur unter name/feld; Strukturen in
--          einer Liste als Text feld=wert; feld=wert
--   sonst  Ton, Film, Dokument: je Quelle in der Datei (QT-UDTA, RIFF-INFO ...)
--          ein Objekt, die Werte als Text wie in der Datei. Ein XMP-Paket
--          (PDF) steht wie bei Bildern unter xmp
-- Felder ohne Inhalt fehlen. Werte ueber 4000 Zeichen sind gekuerzt; welche,
-- steht in der Liste gekuerzt.
--
-- AUTHID CURRENT_USER wie ORDX_FORMAT: Java laeuft mit den Rechten des
-- Aufrufers. Voraussetzung: 20 bis 24.
-- ===========================================================================

PROMPT
PROMPT === 26a ORDX: Paket ORDX_MODERN ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_modern AUTHID CURRENT_USER AS

  -- Version der Java-Engine
  FUNCTION version RETURN VARCHAR2;

  -- SHA-256 eines BLOB, 64 Hexziffern in Kleinschrift; NULL bei NULL
  FUNCTION pruefsumme(p_inhalt BLOB) RETURN VARCHAR2;

  -- Format und Eigenschaften, wie ORDX_FORMAT.analysieren (Struktur)
  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN JSON;

  -- Metadaten der Datei: status, art, format, befunde und je nach Datei exif,
  -- iptc, xmp oder die Quellen von Ton, Film und Dokument
  FUNCTION metadaten(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN JSON;

  -- Merkmale eines Bilds: farbe, histogramm, positionen, textur (Textform der
  -- Engine), dazu format, breite, hoehe
  FUNCTION merkmale(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN JSON;

  -- Zwei Merkmale (Objekte mit farbe, histogramm, positionen, textur; jedes
  -- darf fehlen) vergleichen: farbe, histogramm, position, textur, je 0
  -- (gleich) bis 100, null = nicht vergleichbar
  FUNCTION aehnlichkeit(p_gesucht JSON, p_bild JSON) RETURN JSON;

  -- Sichtbarer Text eines Dokuments in p_text (neuer temporaerer CLOB; NULL bei
  -- FEHLER), wie ORDX_FORMAT.textauszug
  FUNCTION textauszug(p_inhalt BLOB, p_name VARCHAR2, p_text IN OUT NOCOPY CLOB) RETURN JSON;

  -- Bild nach p_befehl (Process-Sprache) bearbeiten, Ergebnis in p_ziel (neuer
  -- temporaerer BLOB; NULL bei FEHLER), wie ORDX_FORMAT.bearbeiten
  FUNCTION bearbeiten(p_inhalt BLOB, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN JSON;

  -- ------------------------------------- schon gelesene Dokumente als JSON
  -- exifMetadata, iptcMetadata, xmpMetadata nach Oracles Schemata; medium das
  -- comments-XML (urn:ordx:medium:1). Es zaehlt nur der Aufbau, die Schemata
  -- muessen nicht registriert sein. NULL bei NULL
  FUNCTION exif_json(p_exif XMLTYPE) RETURN JSON;
  FUNCTION iptc_json(p_iptc XMLTYPE) RETURN JSON;
  FUNCTION xmp_json(p_xmp XMLTYPE) RETURN JSON;
  FUNCTION medium_json(p_medium XMLTYPE) RETURN JSON;

END ordx_modern;
/

CREATE OR REPLACE PACKAGE BODY ordx_modern AS

  -- Felder, die Oracles Schema exif als Zahl fuehrt (xsd:float, positiveInteger,
  -- nonNegativeInteger; doc/pruefung/lokal/stufe7_ordexif.xsd)
  c_zahlen CONSTANT VARCHAR2(2000) :=
    ' ApertureValue BrightnessValue Coefficient_1 Coefficient_2 Coefficient_3 CompressedBitsPerPixel'
    || ' DigitalZoomRatio ExposureBiasValue ExposureIndex ExposureTime FNumber FlashEnergy FocalLength'
    || ' FocalPlaneXResolution FocalPlaneYResolution GPSAltitude GPSDOP GPSDestBearing GPSDestDistance'
    || ' GPSDestLatitude GPSDestLongitude GPSImgDirection GPSLatitude GPSLongitude GPSSpeed GPSTrack Gamma'
    || ' MaxApertureValue ShutterSpeedValue X XResolution Y YResolution'
    || ' CenterX CenterY ISOSpeedRatings Index PixelXDimension PixelYDimension SubSecTime SubSecTimeDigitized'
    || ' SubSecTimeOriginal'
    || ' Bytes Diameter FocalLengthIn35mmFilm Height ImageLength ImageWidth JPEGInterChangeFormat'
    || ' JPEGInterChangeFormatLength Offset RowsPerStrip SamplesPerPixel Width ';
  -- xsd:dateTime und xsd:date; GPSTimeStamp (xsd:time) bleibt Text
  c_zeiten CONSTANT VARCHAR2(200) :=
    ' DateTime DateTimeOriginal DateTimeDigitized GPSDateStamp ';
  -- Schema iptc: Zahlen, Zeiten und was mehrfach vorkommen darf
  c_iptc_zahlen CONSTANT VARCHAR2(100) := ' recordVersion urgency ';
  c_iptc_zeiten CONSTANT VARCHAR2(100) := ' dateCreated digitalCreationDate ';
  c_iptc_listen CONSTANT VARCHAR2(200) :=
    ' keyword supplementalCategory captionWriter byline contact contentLocation ';

  c_rdf CONSTANT VARCHAR2(60) := 'http://www.w3.org/1999/02/22-rdf-syntax-ns#';
  c_xml CONSTANT VARCHAR2(60) := 'http://www.w3.org/XML/1998/namespace';

  -- --------------------------------------------------------------- Hilfen

  PROCEDURE frei(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  PROCEDURE frei_clob(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei_clob;

  FUNCTION neu_blob RETURN BLOB IS
    l_lob BLOB;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_lob, TRUE, DBMS_LOB.SESSION);
    RETURN l_lob;
  END neu_blob;

  FUNCTION als_json(p_text VARCHAR2) RETURN JSON IS
  BEGIN
    RETURN JSON_OBJECT_T.parse(p_text).to_json;
  END als_json;

  FUNCTION enthaelt(p_liste VARCHAR2, p_name VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN INSTR(p_liste, ' ' || p_name || ' ') > 0;
  END enthaelt;

  -- eigenstaendiges Dokument aus einem Knoten von XMLTABLE
  FUNCTION dokument(p_x XMLTYPE) RETURN XMLTYPE IS
    l_c CLOB;
    l_d XMLTYPE;
  BEGIN
    l_c := p_x.getClobVal();
    l_d := XMLTYPE(l_c);
    frei_clob(l_c);
    RETURN l_d;
  END dokument;

  -- Zahl aus Text ohne NLS: gelesen wie in JSON. Fuehrende Nullen fallen weg.
  -- Aus der objektrelationalen Ablage kommen xsd:float-Werte manchmal mit
  -- Exponent und Rundungsrest zurueck (5.43730011E+001 statt 54.373): dann
  -- gelten sieben Stellen, die Genauigkeit von xsd:float. NULL, wenn es keine
  -- Zahl ist
  FUNCTION zahl(p_text VARCHAR2) RETURN NUMBER IS
    l_t VARCHAR2(200) := SUBSTR(TRIM(p_text), 1, 200);
    l_a JSON_ARRAY_T;
    l_n NUMBER;
  BEGIN
    IF l_t IS NULL OR NOT REGEXP_LIKE(l_t, '^-?[0-9]+([.][0-9]+)?([eE][+-]?[0-9]+)?$') THEN
      RETURN NULL;
    END IF;
    l_t := REGEXP_REPLACE(l_t, '^(-?)0+([0-9])', '\1\2');
    l_a := JSON_ARRAY_T.parse('[' || l_t || ']');
    l_n := l_a.get_number(0);
    IF INSTR(UPPER(l_t), 'E') > 0 AND l_n <> 0 THEN
      l_n := ROUND(l_n, 6 - FLOOR(LOG(10, ABS(l_n))));
    END IF;
    RETURN l_n;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END zahl;

  -- Zeitpunkt aus xsd:dateTime (Bruchteile und Zone fallen weg); NULL, wenn es
  -- keiner ist
  FUNCTION zeitpunkt(p_text VARCHAR2) RETURN TIMESTAMP IS
  BEGIN
    IF REGEXP_LIKE(p_text, '^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}') THEN
      RETURN TO_TIMESTAMP(SUBSTR(p_text, 1, 10) || ' ' || SUBSTR(p_text, 12, 8), 'YYYY-MM-DD HH24:MI:SS');
    END IF;
    RETURN NULL;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END zeitpunkt;

  -- Tag aus xsd:date; NULL, wenn es keiner ist
  FUNCTION tag(p_text VARCHAR2) RETURN DATE IS
  BEGIN
    IF REGEXP_LIKE(p_text, '^[0-9]{4}-[0-9]{2}-[0-9]{2}([^T]|$)') THEN
      RETURN TO_DATE(SUBSTR(p_text, 1, 10), 'YYYY-MM-DD');
    END IF;
    RETURN NULL;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END tag;

  -- p_text unter p_name eintragen. p_typ: Z Zahl, D Zeit, T Text; was sich nicht
  -- wandeln laesst, bleibt Text. p_liste: immer als Liste; sonst wird erst der
  -- zweite Wert unter demselben Namen zur Liste (doppelte Schluessel nimmt der
  -- Typ JSON nicht an, ORA-40473)
  PROCEDURE setze(p_o IN OUT NOCOPY JSON_OBJECT_T, p_name VARCHAR2, p_typ VARCHAR2, p_text VARCHAR2,
                  p_liste BOOLEAN DEFAULT FALSE) IS
    l_a JSON_ARRAY_T;
    l_n NUMBER;
    l_t TIMESTAMP;
    l_d DATE;
    l_z PLS_INTEGER;
  BEGIN
    IF p_text IS NULL THEN
      RETURN;                        -- ein Feld ohne Inhalt fehlt im Dokument
    END IF;
    IF p_typ = 'Z' THEN
      l_n := zahl(p_text);
    ELSIF p_typ = 'D' THEN
      l_t := zeitpunkt(p_text);
      l_d := tag(p_text);
    END IF;
    IF NOT p_liste AND NOT p_o.has(p_name) THEN
      IF l_n IS NOT NULL THEN
        p_o.put(p_name, l_n);
      ELSIF l_t IS NOT NULL THEN
        p_o.put(p_name, l_t);
      ELSIF l_d IS NOT NULL THEN
        p_o.put(p_name, l_d);
      ELSE
        p_o.put(p_name, p_text);
      END IF;
      RETURN;
    END IF;
    IF p_o.has(p_name) AND p_o.get(p_name).is_array() THEN
      l_a := p_o.get_array(p_name);
    ELSE
      l_a := JSON_ARRAY_T();
      IF p_o.has(p_name) THEN
        l_a.append(p_o.get(p_name));
      END IF;
    END IF;
    l_z := l_a.get_size();
    IF l_n IS NOT NULL THEN
      l_a.append(l_n);
    ELSIF l_t IS NOT NULL THEN
      l_a.append(l_t);
    ELSIF l_d IS NOT NULL THEN
      l_a.append(l_d);
    ELSE
      l_a.append(p_text);
    END IF;
    -- get_array liefert einen Verweis: dann steht der Wert schon im Objekt
    IF NOT (l_z > 0 AND p_o.get(p_name).is_array() AND p_o.get_array(p_name).get_size() = l_z + 1) THEN
      p_o.put(p_name, l_a);
    END IF;
  END setze;

  -- dasselbe fuer ein fertiges Objekt
  PROCEDURE setze_objekt(p_o IN OUT NOCOPY JSON_OBJECT_T, p_name VARCHAR2, p_wert JSON_OBJECT_T, p_liste BOOLEAN) IS
    l_a JSON_ARRAY_T;
    l_z PLS_INTEGER;
  BEGIN
    IF NOT p_liste AND NOT p_o.has(p_name) THEN
      p_o.put(p_name, p_wert);
      RETURN;
    END IF;
    IF p_o.has(p_name) AND p_o.get(p_name).is_array() THEN
      l_a := p_o.get_array(p_name);
    ELSE
      l_a := JSON_ARRAY_T();
      IF p_o.has(p_name) THEN
        l_a.append(p_o.get(p_name));
      END IF;
    END IF;
    l_z := l_a.get_size();
    l_a.append(p_wert);
    IF NOT (l_z > 0 AND p_o.get(p_name).is_array() AND p_o.get_array(p_name).get_size() = l_z + 1) THEN
      p_o.put(p_name, l_a);
    END IF;
  END setze_objekt;

  PROCEDURE gekuerzt(p_o IN OUT NOCOPY JSON_OBJECT_T, p_name VARCHAR2, p_laenge NUMBER) IS
  BEGIN
    IF p_laenge > 4000 THEN
      setze(p_o, 'gekuerzt', 'T', p_name, TRUE);
    END IF;
  END gekuerzt;

  -- ------------------------------------------------- Dokumente nach JSON
  -- Jeder Wert kommt in vier Stuecken zu 1000 Zeichen: Eine Spalte von XMLTABLE
  -- fasst 4000 Byte (max_string_size STANDARD), ein Zeichen bis zu vier

  FUNCTION exif_json(p_exif XMLTYPE) RETURN JSON IS
    l_alles JSON_OBJECT_T := JSON_OBJECT_T();
    l_ifd   JSON_OBJECT_T;
    l_feld  JSON_OBJECT_T;           -- ein Feld mit eigenen Teilen (Flash ...)
    l_ifd_n  VARCHAR2(100);
    l_feld_n VARCHAR2(100);
    k_feld   VARCHAR2(100);
    k_teil   VARCHAR2(210);

    PROCEDURE feld_fertig IS
    BEGIN
      IF l_feld_n IS NOT NULL THEN
        l_ifd.put(l_feld_n, l_feld);
        l_feld_n := NULL;
      END IF;
    END feld_fertig;

    PROCEDURE ifd_fertig IS
    BEGIN
      IF l_ifd_n IS NOT NULL THEN
        feld_fertig;
        l_alles.put(l_ifd_n, l_ifd);
        l_ifd_n := NULL;
      END IF;
    END ifd_fertig;
  BEGIN
    IF p_exif IS NULL THEN
      RETURN NULL;
    END IF;
    FOR r IN (SELECT x.nr, x.ifd, x.oben, x.eltern, x.feld, x.laenge, x.a, x.b, x.c, x.d
                FROM XMLTABLE('for $e in $d//*[not(*)]
                               return <f i="{local-name(($e/ancestor::*[contains(local-name(.), "Ifd")])[last()])}"
                                         o="{local-name($e/../..)}" p="{local-name($e/..)}" n="{local-name($e)}"
                                         z="{string-length(string($e))}"><a>{substring(string($e), 1, 1000)}</a>
                                       <b>{substring(string($e), 1001, 1000)}</b>
                                       <c>{substring(string($e), 2001, 1000)}</c>
                                       <d>{substring(string($e), 3001, 1000)}</d></f>'
                              PASSING p_exif AS "d"
                              COLUMNS nr     FOR ORDINALITY,
                                      ifd    VARCHAR2(100)  PATH '@i',
                                      oben   VARCHAR2(100)  PATH '@o',
                                      eltern VARCHAR2(100)  PATH '@p',
                                      feld   VARCHAR2(100)  PATH '@n',
                                      laenge NUMBER         PATH '@z',
                                      a      VARCHAR2(4000) PATH 'a',
                                      b      VARCHAR2(4000) PATH 'b',
                                      c      VARCHAR2(4000) PATH 'c',
                                      d      VARCHAR2(4000) PATH 'd') x
               WHERE x.ifd IS NOT NULL
               ORDER BY x.ifd, x.nr) LOOP
      -- Lage: Verzeichnis/Feld, Verzeichnis/Feld/Teil oder Verzeichnis/Feld/Gruppe/Teil.
      -- Nach Verzeichnis geordnet, denn eines kann in einem anderen stehen
      IF r.eltern = r.ifd THEN
        k_feld := r.feld;
        k_teil := NULL;
      ELSIF r.oben = r.ifd THEN
        k_feld := r.eltern;
        k_teil := r.feld;
      ELSE
        k_feld := r.oben;
        k_teil := r.eltern || '.' || r.feld;
      END IF;
      IF r.feld NOT LIKE '%Ifd' THEN      -- ein leeres Verzeichnis zaehlt nicht
        IF l_ifd_n IS NULL OR l_ifd_n <> r.ifd THEN
          ifd_fertig;
          l_ifd   := JSON_OBJECT_T();
          l_ifd_n := r.ifd;
        END IF;
        IF k_teil IS NULL THEN
          feld_fertig;
          setze(l_ifd, k_feld,
                CASE WHEN enthaelt(c_zahlen, k_feld) THEN 'Z' WHEN enthaelt(c_zeiten, k_feld) THEN 'D' ELSE 'T' END,
                r.a || r.b || r.c || r.d);
          gekuerzt(l_alles, r.ifd || '.' || k_feld, r.laenge);
        ELSE
          IF l_feld_n IS NULL OR l_feld_n <> k_feld THEN
            feld_fertig;
            l_feld   := JSON_OBJECT_T();
            l_feld_n := k_feld;
          END IF;
          setze(l_feld, k_teil, CASE WHEN enthaelt(c_zahlen, r.feld) THEN 'Z' ELSE 'T' END,
                r.a || r.b || r.c || r.d);
        END IF;
      END IF;
    END LOOP;
    ifd_fertig;
    RETURN l_alles.to_json;
  END exif_json;

  FUNCTION iptc_json(p_iptc XMLTYPE) RETURN JSON IS
    l_alles  JSON_OBJECT_T := JSON_OBJECT_T();
    l_gruppe JSON_OBJECT_T;
    l_offen  PLS_INTEGER := 0;        -- so viele Teile der Gruppe kommen noch

    FUNCTION typ(p_feld VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
      RETURN CASE WHEN enthaelt(c_iptc_zahlen, p_feld) THEN 'Z' WHEN enthaelt(c_iptc_zeiten, p_feld) THEN 'D'
                  ELSE 'T' END;
    END typ;
  BEGIN
    IF p_iptc IS NULL THEN
      RETURN NULL;
    END IF;
    FOR r IN (SELECT x.nr, x.gruppe, x.teile, x.feld, x.laenge, x.a, x.b, x.c, x.d
                FROM XMLTABLE('for $g in $d/*/*
                               for $w in (if ($g/*) then $g/* else $g)
                               return <f g="{local-name($g)}" k="{count($g/*)}" n="{local-name($w)}"
                                         z="{string-length(string($w))}"><a>{substring(string($w), 1, 1000)}</a>
                                       <b>{substring(string($w), 1001, 1000)}</b>
                                       <c>{substring(string($w), 2001, 1000)}</c>
                                       <d>{substring(string($w), 3001, 1000)}</d></f>'
                              PASSING p_iptc AS "d"
                              COLUMNS nr     FOR ORDINALITY,
                                      gruppe VARCHAR2(100)  PATH '@g',
                                      teile  NUMBER         PATH '@k',
                                      feld   VARCHAR2(100)  PATH '@n',
                                      laenge NUMBER         PATH '@z',
                                      a      VARCHAR2(4000) PATH 'a',
                                      b      VARCHAR2(4000) PATH 'b',
                                      c      VARCHAR2(4000) PATH 'c',
                                      d      VARCHAR2(4000) PATH 'd') x
               ORDER BY x.nr) LOOP
      IF r.teile = 0 THEN
        setze(l_alles, r.gruppe, typ(r.gruppe), r.a || r.b || r.c || r.d, enthaelt(c_iptc_listen, r.gruppe));
      ELSE
        -- die Teile einer Gruppe (byline: author, authorTitle) folgen aufeinander
        IF l_offen = 0 THEN
          l_gruppe := JSON_OBJECT_T();
          l_offen  := r.teile;
        END IF;
        setze(l_gruppe, r.feld, typ(r.feld), r.a || r.b || r.c || r.d);
        l_offen := l_offen - 1;
        IF l_offen = 0 THEN
          setze_objekt(l_alles, r.gruppe, l_gruppe, enthaelt(c_iptc_listen, r.gruppe));
        END IF;
      END IF;
      gekuerzt(l_alles, r.gruppe, r.laenge);
    END LOOP;
    RETURN l_alles.to_json;
  END iptc_json;

  FUNCTION xmp_json(p_xmp XMLTYPE) RETURN JSON IS
    l_alles JSON_OBJECT_T := JSON_OBJECT_T();
    l_wert  VARCHAR2(16000);
    l_name  VARCHAR2(300);
  BEGIN
    IF p_xmp IS NULL THEN
      RETURN NULL;
    END IF;
    -- Eigenschaften als Elemente; je Listenpunkt, Sprache oder Teil eine Zeile
    FOR r IN (SELECT x.nr, x.feld, x.sprachen, x.punkte, x.teile, x.teil, x.sprache, x.verweis, x.laenge,
                     x.a, x.b, x.c, x.d
                FROM XMLTABLE('declare namespace rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";
                               for $p in $d//rdf:RDF/rdf:Description/*
                               for $w in (if ($p/*/rdf:li) then $p/*/rdf:li
                                          else (if ($p/*) then $p//*[not(*)] else $p))
                               let $z := (for $k in $w/@* return
                                          if (namespace-uri($k) = "http://www.w3.org/1999/02/22-rdf-syntax-ns#"
                                              or namespace-uri($k) = "http://www.w3.org/XML/1998/namespace")
                                          then () else concat(name($k), "=", string($k)))
                               let $t := (if ($w/*)
                                          then string-join(for $k in $w//*[not(*)]
                                                           return concat(name($k), "=", string($k)), "; ")
                                          else (if (count($z) > 0) then string-join($z, "; ") else string($w)))
                               return <f n="{name($p)}" s="{count($p/rdf:Alt)}" l="{count($p/*/rdf:li)}"
                                         k="{count($p/*)}"
                                         t="{if (name($w) = "rdf:li") then name($w/../..) else name($w)}"
                                         x="{string($w/@xml:lang)}" r="{string($w/@rdf:resource)}"
                                         z="{string-length($t)}"><a>{substring($t, 1, 1000)}</a>
                                       <b>{substring($t, 1001, 1000)}</b>
                                       <c>{substring($t, 2001, 1000)}</c>
                                       <d>{substring($t, 3001, 1000)}</d></f>'
                              PASSING p_xmp AS "d"
                              COLUMNS nr       FOR ORDINALITY,
                                      feld     VARCHAR2(100)  PATH '@n',
                                      sprachen NUMBER         PATH '@s',
                                      punkte   NUMBER         PATH '@l',
                                      teile    NUMBER         PATH '@k',
                                      teil     VARCHAR2(100)  PATH '@t',
                                      sprache  VARCHAR2(40)   PATH '@x',
                                      verweis  VARCHAR2(1000) PATH '@r',
                                      laenge   NUMBER         PATH '@z',
                                      a        VARCHAR2(4000) PATH 'a',
                                      b        VARCHAR2(4000) PATH 'b',
                                      c        VARCHAR2(4000) PATH 'c',
                                      d        VARCHAR2(4000) PATH 'd') x
               ORDER BY x.nr) LOOP
      l_wert := NVL(r.a || r.b || r.c || r.d, r.verweis);
      IF r.punkte > 0 AND r.sprachen = 0 THEN
        setze(l_alles, r.feld, 'T', l_wert, TRUE);
      ELSE
        l_name := CASE
                    WHEN r.sprachen > 0 AND r.sprache IS NOT NULL AND r.sprache <> 'x-default'
                      THEN r.feld || '@' || r.sprache
                    WHEN r.punkte = 0 AND r.teile > 0 THEN r.feld || '/' || r.teil
                    ELSE r.feld
                  END;
        setze(l_alles, l_name, 'T', l_wert);
      END IF;
      gekuerzt(l_alles, r.feld, r.laenge);
    END LOOP;
    -- Kurzform: Eigenschaften als Attribute von rdf:Description
    FOR r IN (SELECT x.feld, x.raum, x.wert
                FROM XMLTABLE('declare namespace rdf = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";
                               for $a in $d//rdf:RDF/rdf:Description/@*
                               return <f n="{name($a)}" r="{namespace-uri($a)}">{substring(string($a), 1, 1000)}</f>'
                              PASSING p_xmp AS "d"
                              COLUMNS feld VARCHAR2(100)  PATH '@n',
                                      raum VARCHAR2(400)  PATH '@r',
                                      wert VARCHAR2(4000) PATH '.') x) LOOP
      IF NVL(r.raum, '-') NOT IN (c_rdf, c_xml, '-') THEN
        setze(l_alles, r.feld, 'T', r.wert);
      END IF;
    END LOOP;
    RETURN l_alles.to_json;
  END xmp_json;

  FUNCTION medium_json(p_medium XMLTYPE) RETURN JSON IS
    l_alles  JSON_OBJECT_T := JSON_OBJECT_T();
    l_quelle JSON_OBJECT_T;
    l_name   VARCHAR2(100);
    l_xmp    CLOB;

    PROCEDURE quelle_fertig IS
    BEGIN
      IF l_name IS NOT NULL THEN
        l_alles.put(l_name, l_quelle);
        l_name := NULL;
      END IF;
    END quelle_fertig;
  BEGIN
    IF p_medium IS NULL THEN
      RETURN NULL;
    END IF;
    -- XMP-Paket einer PDF-Datei: ganz, nicht nur die ersten 4000 Zeichen. Ist es
    -- kein XML, bleibt es unten als Text unter XMP stehen
    BEGIN
      SELECT XMLCAST(XMLQUERY('string(($d//*[local-name(.) = "metadaten"][@quelle = "XMP"]/*)[1])'
                              PASSING p_medium AS "d" RETURNING CONTENT) AS CLOB)
        INTO l_xmp
        FROM dual;
      IF l_xmp IS NOT NULL AND DBMS_LOB.INSTR(l_xmp, 'RDF') > 0 THEN
        l_alles.put('xmp', JSON_OBJECT_T(xmp_json(XMLTYPE(l_xmp))));
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        NULL;
    END;
    FOR r IN (SELECT x.nr, x.quelle, x.id, x.feld, x.laenge, x.a, x.b, x.c, x.d
                FROM XMLTABLE('for $m in $d//*[local-name(.) = "metadaten"]
                               for $w in $m/*[local-name(.) = "feld"]
                               return <f q="{string($m/@quelle)}" i="{string($w/@id)}" n="{string($w/@name)}"
                                         z="{string-length(string($w))}"><a>{substring(string($w), 1, 1000)}</a>
                                       <b>{substring(string($w), 1001, 1000)}</b>
                                       <c>{substring(string($w), 2001, 1000)}</c>
                                       <d>{substring(string($w), 3001, 1000)}</d></f>'
                              PASSING p_medium AS "d"
                              COLUMNS nr     FOR ORDINALITY,
                                      quelle VARCHAR2(100)  PATH '@q',
                                      id     VARCHAR2(200)  PATH '@i',
                                      feld   VARCHAR2(200)  PATH '@n',
                                      laenge NUMBER         PATH '@z',
                                      a      VARCHAR2(4000) PATH 'a',
                                      b      VARCHAR2(4000) PATH 'b',
                                      c      VARCHAR2(4000) PATH 'c',
                                      d      VARCHAR2(4000) PATH 'd') x
               ORDER BY x.quelle, x.nr) LOOP
      IF r.quelle <> 'XMP' OR NOT l_alles.has('xmp') THEN
        IF l_name IS NULL OR l_name <> r.quelle THEN
          quelle_fertig;
          l_quelle := JSON_OBJECT_T();
          l_name   := r.quelle;
        END IF;
        setze(l_quelle, COALESCE(r.feld, r.id, 'ohne_namen'), 'T', r.a || r.b || r.c || r.d);
        gekuerzt(l_alles, r.quelle || '.' || COALESCE(r.feld, r.id), r.laenge);
      END IF;
    END LOOP;
    quelle_fertig;
    RETURN l_alles.to_json;
  END medium_json;

  -- ------------------------------------------------------------ oeffentlich

  FUNCTION version RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_engine.version;
  END version;

  FUNCTION pruefsumme(p_inhalt BLOB) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_intern.sha256(p_inhalt);
  END pruefsumme;

  -- Analyse als Text; p_mit_xml: das comments-XML nach p_xml
  FUNCTION analyse(p_inhalt BLOB, p_name VARCHAR2, p_mit_xml BOOLEAN, p_xml IN OUT NOCOPY CLOB) RETURN VARCHAR2 IS
    l_json VARCHAR2(32767);
    l_leer BLOB;
    l_p    BLOB;
    l_t    BLOB;
  BEGIN
    IF p_inhalt IS NULL THEN
      RETURN ordx_engine.fehler_json('BLOB ist NULL');
    END IF;
    -- einen leeren Locator liest Java nicht: ein leerer temporaerer BLOB (ORDX-0101)
    IF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
      l_leer := neu_blob;
      l_json := ordx_engine.analysieren_blob(l_leer, p_name, NULL);
      frei(l_leer);
    ELSIF p_mit_xml THEN
      p_xml := NULL;
      DBMS_LOB.CREATETEMPORARY(p_xml, TRUE, DBMS_LOB.SESSION);
      l_json := ordx_engine.analysieren_blob_voll(p_inhalt, p_name, NULL, l_p, l_t, p_xml);
    ELSE
      l_json := ordx_engine.analysieren_blob(p_inhalt, p_name, NULL);
    END IF;
    RETURN l_json;
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_leer);
      RETURN ordx_engine.fehler_json('analysieren: ' || SQLERRM);
  END analyse;

  FUNCTION analysieren(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN JSON IS
    l_xml CLOB;
  BEGIN
    RETURN als_json(analyse(p_inhalt, p_name, FALSE, l_xml));
  END analysieren;

  FUNCTION metadaten(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN JSON IS
    l_text  VARCHAR2(32767);
    l_kopf  JSON_OBJECT_T;
    l_xml   CLOB;
    l_art   VARCHAR2(20);
    l_exif  JSON;
    l_iptc  JSON;
    l_xmp   JSON;
    l_mehr  JSON;
    l_r     JSON;
    l_o     JSON_OBJECT_T;
    l_bef   CLOB;
    l_st    VARCHAR2(20);
    l_fmt   VARCHAR2(20);
    l_mime  VARCHAR2(200);
    l_fn    NUMBER;
    l_ft    VARCHAR2(4000);

    -- Text aus dem Ergebnis, NULL wenn er fehlt oder null ist
    FUNCTION wert(p_name VARCHAR2) RETURN VARCHAR2 IS
    BEGIN
      IF l_kopf.has(p_name) AND l_kopf.get(p_name).is_string() THEN
        RETURN SUBSTRB(l_kopf.get_string(p_name), 1, 4000);
      END IF;
      RETURN NULL;
    END wert;
  BEGIN
    l_text := analyse(p_inhalt, p_name, FALSE, l_xml);
    l_kopf := JSON_OBJECT_T.parse(l_text);
    l_art  := wert('art');
    IF l_art = 'BILD' THEN
      DBMS_LOB.CREATETEMPORARY(l_xml, TRUE, DBMS_LOB.SESSION);
      l_text := ordx_engine.metadaten_blob(p_inhalt, p_name, 'ALL', l_xml);
    ELSIF l_art IS NOT NULL THEN
      l_text := analyse(p_inhalt, p_name, TRUE, l_xml);
    END IF;
    IF l_xml IS NOT NULL AND DBMS_LOB.GETLENGTH(l_xml) > 0 THEN
      IF l_art = 'BILD' THEN
        FOR d IN (SELECT x.dok, x.name
                    FROM XMLTABLE('/metadaten/*' PASSING XMLTYPE(l_xml)
                           COLUMNS dok  XMLTYPE      PATH '.',
                                   name VARCHAR2(40) PATH 'local-name(.)') x) LOOP
          IF d.name = 'exifMetadata' THEN
            l_exif := exif_json(dokument(d.dok));
          ELSIF d.name = 'iptcMetadata' THEN
            l_iptc := iptc_json(dokument(d.dok));
          ELSIF d.name = 'xmpMetadata' THEN
            l_xmp := xmp_json(dokument(d.dok));
          END IF;
        END LOOP;
      ELSE
        l_mehr := medium_json(XMLTYPE(l_xml));
      END IF;
    END IF;
    frei_clob(l_xml);
    -- vom Ergebnis der Engine nur Status, Art, Format, MIME und Befunde
    l_kopf := JSON_OBJECT_T.parse(l_text);
    IF l_kopf.has('befunde') THEN
      l_bef := l_kopf.get_array('befunde').to_clob;
    END IF;
    l_st   := wert('status');
    l_fmt  := wert('format');
    l_mime := wert('mime');
    l_ft   := wert('fehlertext');
    IF l_kopf.has('fehlernummer') THEN
      l_fn := l_kopf.get_number('fehlernummer');
    END IF;
    IF l_mehr IS NOT NULL THEN
      -- Ton, Film, Dokument: die Quellen der Datei, dazu der Kopf
      l_o := JSON_OBJECT_T(l_mehr);
      setze(l_o, 'status', 'T', l_st);
      setze(l_o, 'art', 'T', l_art);
      setze(l_o, 'format', 'T', l_fmt);
      setze(l_o, 'mime', 'T', l_mime);
      setze(l_o, 'fehlertext', 'T', l_ft);
      IF l_fn IS NOT NULL THEN
        l_o.put('fehlernummer', l_fn);
      END IF;
      IF l_bef IS NOT NULL THEN
        l_o.put('befunde', JSON_ARRAY_T.parse(l_bef));
      END IF;
      RETURN l_o.to_json;
    END IF;
    -- Bild: in SQL zusammengesetzt, Zahlen und Zeiten behalten ihren JSON-Typ.
    -- Die Variable hinter INTO darf nicht zugleich im SELECT stehen: beim Typ
    -- JSON kam dabei NULL oder JZN-00091 heraus (erster Lauf 8a)
    SELECT JSON_OBJECT('status'       VALUE l_st,
                       'art'          VALUE l_art,
                       'format'       VALUE l_fmt,
                       'mime'         VALUE l_mime,
                       'befunde'      VALUE l_bef FORMAT JSON,
                       'fehlernummer' VALUE l_fn,
                       'fehlertext'   VALUE l_ft,
                       'exif'         VALUE l_exif,
                       'iptc'         VALUE l_iptc,
                       'xmp'          VALUE l_xmp
                       ABSENT ON NULL RETURNING JSON)
      INTO l_r
      FROM dual;
    RETURN l_r;
  EXCEPTION
    WHEN OTHERS THEN
      l_text := ordx_engine.fehler_json('metadaten: ' || SQLERRM);
      frei_clob(l_xml);
      RETURN als_json(l_text);
  END metadaten;

  FUNCTION merkmale(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN JSON IS
    l_text VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    BEGIN
      IF p_inhalt IS NULL THEN
        l_text := ordx_engine.fehler_json('merkmale: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_text := ordx_engine.merkmale_blob(l_leer, p_name);
        frei(l_leer);
      ELSE
        l_text := ordx_engine.merkmale_blob(p_inhalt, p_name);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_text := ordx_engine.fehler_json('merkmale: ' || SQLERRM);
        frei(l_leer);
    END;
    RETURN als_json(l_text);
  END merkmale;

  FUNCTION aehnlichkeit(p_gesucht JSON, p_bild JSON) RETURN JSON IS
    l_text VARCHAR2(32767);
    l_r    JSON_OBJECT_T := JSON_OBJECT_T();

    -- Teil p_nr von "Farbe;Histogramm;Position;Textur", leer = nicht vergleichbar
    PROCEDURE teil_nach(p_name VARCHAR2, p_nr PLS_INTEGER) IS
      l_t VARCHAR2(4000) := ';' || l_text || ';';
      l_v PLS_INTEGER := INSTR(l_t, ';', 1, p_nr);
      l_b PLS_INTEGER := INSTR(l_t, ';', 1, p_nr + 1);
      l_n NUMBER;
    BEGIN
      IF l_b > l_v THEN
        l_n := zahl(SUBSTR(l_t, l_v + 1, l_b - l_v - 1));
      END IF;
      IF l_n IS NULL THEN
        l_r.put_null(p_name);
      ELSE
        l_r.put(p_name, l_n);
      END IF;
    END teil_nach;

    -- Textform der Engine: farbe|histogramm|positionen|textur
    FUNCTION textform(p JSON) RETURN VARCHAR2 IS
      l_o JSON_OBJECT_T;

      FUNCTION teil(p_name VARCHAR2) RETURN VARCHAR2 IS
      BEGIN
        IF l_o.has(p_name) AND l_o.get(p_name).is_string() THEN
          RETURN l_o.get_string(p_name);
        END IF;
        RETURN NULL;
      END teil;
    BEGIN
      IF p IS NULL THEN
        RETURN '|||';
      END IF;
      l_o := JSON_OBJECT_T(p);
      RETURN teil('farbe') || '|' || teil('histogramm') || '|' || teil('positionen') || '|' || teil('textur');
    END textform;
  BEGIN
    BEGIN
      l_text := ordx_engine.aehnlichkeit(textform(p_gesucht), textform(p_bild));
      IF l_text NOT LIKE '{%' THEN
        teil_nach('farbe', 1);
        teil_nach('histogramm', 2);
        teil_nach('position', 3);
        teil_nach('textur', 4);
        RETURN l_r.to_json;
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_text := ordx_engine.fehler_json('aehnlichkeit: ' || SQLERRM);
    END;
    RETURN als_json(l_text);
  END aehnlichkeit;

  FUNCTION textauszug(p_inhalt BLOB, p_name VARCHAR2, p_text IN OUT NOCOPY CLOB) RETURN JSON IS
    l_text VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_text := NULL;
    DBMS_LOB.CREATETEMPORARY(p_text, TRUE, DBMS_LOB.SESSION);
    BEGIN
      IF p_inhalt IS NULL THEN
        l_text := ordx_engine.fehler_json('textauszug: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_text := ordx_engine.text_blob(l_leer, p_name, p_text);
        frei(l_leer);
      ELSE
        l_text := ordx_engine.text_blob(p_inhalt, p_name, p_text);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_text := ordx_engine.fehler_json('textauszug: ' || SQLERRM);
        frei(l_leer);
    END;
    IF ordx_fehler.status(l_text) = 'FEHLER' THEN
      frei_clob(p_text);
    END IF;
    RETURN als_json(l_text);
  END textauszug;

  FUNCTION bearbeiten(p_inhalt BLOB, p_name VARCHAR2, p_befehl VARCHAR2, p_ziel IN OUT NOCOPY BLOB) RETURN JSON IS
    l_text VARCHAR2(32767);
    l_leer BLOB;
  BEGIN
    p_ziel := neu_blob;
    BEGIN
      IF p_inhalt IS NULL THEN
        l_text := ordx_engine.fehler_json('bearbeiten: BLOB ist NULL');
      ELSIF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
        l_leer := neu_blob;
        l_text := ordx_engine.bearbeiten_blob(l_leer, p_name, p_befehl, p_ziel);
        frei(l_leer);
      ELSE
        l_text := ordx_engine.bearbeiten_blob(p_inhalt, p_name, p_befehl, p_ziel);
      END IF;
    EXCEPTION
      WHEN OTHERS THEN
        l_text := ordx_engine.fehler_json('bearbeiten: ' || SQLERRM);
        frei(l_leer);
    END;
    IF ordx_fehler.status(l_text) = 'FEHLER' THEN
      frei(p_ziel);
    END IF;
    RETURN als_json(l_text);
  END bearbeiten;

END ordx_modern;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
