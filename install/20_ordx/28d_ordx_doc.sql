-- ===========================================================================
-- ORD_DEMO - Stufe 3c / 28d: Paket ORDX_DOC
--
-- Ersatz fuer die Methoden von ORDSYS.ORDDoc, die auf 21c nur noch werfen
-- (Stufe 0c). ORDDoc nimmt jedes Medium auf - Bild, Ton, Film oder
-- Dokument -, die Logik steckt hier: Methode m(ctx, ...) wird zu
-- ordx_doc.m(dok, ...) ohne ctx. import/importFrom/export folgen mit
-- Stufe 4; processSourceCommand (Plugins) gibt es nicht: ORA-20706.
--
-- set_properties liest den Inhalt (ORDX-Engine, tiefe=struktur, jede Art)
-- und setzt wie Oracle nur format, mimeType und contentLength; mit
-- p_set_comments => TRUE kommt das ganze Ergebnis als XML nach comments -
-- bei einem Ton etwa Abtastrate und Kanaele, bei einem PDF Seiten, Version,
-- Sprache und das Infoverzeichnis. Oracle kannte fuer ORDDoc kein
-- checkProperties; neu ist pruefen (volle Pruefung als JSON).
--
-- format ist die Kennung der Engine (JFIF, WAVE, AVI, PDF, TXT ...),
-- mimeType der MIME-Typ, contentLength die Laenge in Byte.
--
-- AUTHID CURRENT_USER wie ORDSYS: Dateien werden mit den Rechten des
-- Aufrufers gelesen.
-- ===========================================================================

PROMPT
PROMPT === 28d ORDX: Paket ORDX_DOC ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_doc AUTHID CURRENT_USER AS

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Leeres lokales Dokument wie ORDDoc.init(): localData = EMPTY_BLOB, sonst NULL
  FUNCTION init RETURN ORDSYS.ORDDoc;

  -- Dokument aus einer Quelle ausserhalb der Datenbank, wie init(srcType, srcLocation, srcName);
  -- p_set_properties TRUE: gleich die Eigenschaften lesen
  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDDoc;

  -- Dokument aus einem BLOB; p_name bleibt als srcName fuer die Endungspruefung
  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDDoc;

  -- --------------------------------------------------------- Eigenschaften

  -- Liest den Inhalt und setzt format, mimeType und contentLength; wirft bei
  -- FEHLER (ORA-2070x). p_set_comments TRUE: das Ergebnis als XML nach comments
  PROCEDURE set_properties(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_set_comments BOOLEAN DEFAULT FALSE);

  -- Wie oben, wirft aber nicht: p_ergebnis = JSON der Analyse; bei Status
  -- FEHLER bleiben Attribute und comments unveraendert (fuer ORD_Studio)
  PROCEDURE set_properties(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_ergebnis OUT VARCHAR2);
  PROCEDURE set_properties(p_doc          IN OUT NOCOPY ORDSYS.ORDDoc,
                           p_set_comments BOOLEAN,
                           p_ergebnis     OUT VARCHAR2);

  -- Volle Pruefung als JSON (dekodieren, SHA-256, Pixel- und Ton-Pruefsumme
  -- je nach Art); wirft nicht
  FUNCTION pruefen(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_format(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;
  FUNCTION get_mime_type(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;
  -- Laenge des Inhalts in der Quelle (Byte) - nicht das Attribut contentLength
  FUNCTION get_content_length(p_doc ORDSYS.ORDDoc) RETURN INTEGER;
  -- Kopiert den Inhalt nach p_dest_lob (NULL: temporaerer BLOB); dazu mimeType und format
  PROCEDURE get_content_in_lob(p_doc       ORDSYS.ORDDoc,
                               p_dest_lob  IN OUT NOCOPY BLOB,
                               p_mime_type OUT VARCHAR2,
                               p_format    OUT VARCHAR2);
  FUNCTION get_content(p_doc ORDSYS.ORDDoc) RETURN BLOB;
  -- BFILE einer FILE-Quelle (wirft ORA-20707 bei anderen Quellarten)
  FUNCTION get_bfile(p_doc ORDSYS.ORDDoc) RETURN BFILE;
  -- srcType://srcLocation/srcName, wie getSource
  FUNCTION get_source(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;
  FUNCTION get_source_type(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;
  FUNCTION get_source_location(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;
  FUNCTION get_source_name(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2;
  FUNCTION get_update_time(p_doc ORDSYS.ORDDoc) RETURN DATE;
  FUNCTION is_local(p_doc ORDSYS.ORDDoc) RETURN BOOLEAN;

  -- --------------------------------------------------------- Setzmethoden

  -- Wie bei Oracle: setzt updateTime, NULL ergibt ORA-20707
  PROCEDURE set_format(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_format VARCHAR2);
  PROCEDURE set_mime_type(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_mime VARCHAR2);
  -- Quelle ausserhalb der Datenbank setzen; wie setSource mit clearLocal und setUpdateTime
  PROCEDURE set_source(p_doc          IN OUT NOCOPY ORDSYS.ORDDoc,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2);
  PROCEDURE set_local(p_doc IN OUT NOCOPY ORDSYS.ORDDoc);
  PROCEDURE clear_local(p_doc IN OUT NOCOPY ORDSYS.ORDDoc);
  PROCEDURE set_update_time(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_zeit DATE DEFAULT SYSDATE);
  -- Inhalt in localData leeren (EMPTY_BLOB) und updateTime setzen
  PROCEDURE delete_content(p_doc IN OUT NOCOPY ORDSYS.ORDDoc);

  -- ------------------------------------------------------ nicht in ORDX

  -- Quellen-Plugins gibt es nicht: wirft immer ORA-20706
  FUNCTION process_source_command(p_doc       IN OUT NOCOPY ORDSYS.ORDDoc,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW;

END ordx_doc;
/

CREATE OR REPLACE PACKAGE BODY ordx_doc AS

  c_struktur CONSTANT VARCHAR2(40) := 'art=DOKUMENT';
  c_voll     CONSTANT VARCHAR2(60) := 'tiefe=voll; pruefsumme=ja; art=DOKUMENT';

  PROCEDURE pflicht(p_doc ORDSYS.ORDDoc, p_methode VARCHAR2) IS
  BEGIN
    IF p_doc IS NULL OR p_doc.source IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Dokument oder Quelle ist NULL');
    END IF;
  END pflicht;

  PROCEDURE frei(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END frei;

  PROCEDURE uebernehmen(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_json VARCHAR2) IS
    l_obj JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    p_doc.format        := l_obj.get_string('format');
    p_doc.mimeType      := l_obj.get_string('mime');
    p_doc.contentLength := l_obj.get_number('bytes');
  END uebernehmen;

  PROCEDURE lesen(p_doc          IN OUT NOCOPY ORDSYS.ORDDoc,
                  p_set_comments BOOLEAN,
                  p_ergebnis     OUT VARCHAR2) IS
    l_xml CLOB;
  BEGIN
    IF NVL(p_set_comments, FALSE) THEN
      p_ergebnis := ordx_format.analysieren(p_doc.source, c_struktur, l_xml);
    ELSE
      p_ergebnis := ordx_format.analysieren(p_doc.source, c_struktur);
    END IF;
    IF ordx_fehler.status(p_ergebnis) <> 'FEHLER' THEN
      uebernehmen(p_doc, p_ergebnis);
      IF NVL(p_set_comments, FALSE) THEN
        ordx_kommentar.xml_uebernehmen(p_doc.comments, l_xml);
      END IF;
    END IF;
    frei(l_xml);
  EXCEPTION
    WHEN OTHERS THEN
      frei(l_xml);
      RAISE;
  END lesen;

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Attributwert-Konstruktor: source, format, mimeType, contentLength, comments
  FUNCTION neu(p_quelle ORDSYS.ORDSource) RETURN ORDSYS.ORDDoc IS
  BEGIN
    RETURN ORDSYS.ORDDoc(p_quelle, NULL, NULL, NULL, NULL);
  END neu;

  FUNCTION init RETURN ORDSYS.ORDDoc IS
  BEGIN
    RETURN neu(ordx_source.init);
  END init;

  FUNCTION init(p_src_type       VARCHAR2,
                p_src_location   VARCHAR2,
                p_src_name       VARCHAR2,
                p_set_properties BOOLEAN DEFAULT FALSE) RETURN ORDSYS.ORDDoc IS
    l_doc ORDSYS.ORDDoc := neu(ordx_source.init(p_src_type, p_src_location, p_src_name));
  BEGIN
    IF p_set_properties THEN
      set_properties(l_doc);
    END IF;
    RETURN l_doc;
  END init;

  FUNCTION aus_blob(p_inhalt         BLOB,
                    p_name           VARCHAR2 DEFAULT NULL,
                    p_set_properties BOOLEAN  DEFAULT FALSE) RETURN ORDSYS.ORDDoc IS
    l_doc ORDSYS.ORDDoc := neu(ordx_source.aus_blob(p_inhalt, p_name));
  BEGIN
    IF p_set_properties THEN
      set_properties(l_doc);
    END IF;
    RETURN l_doc;
  END aus_blob;

  -- --------------------------------------------------------- Eigenschaften

  PROCEDURE set_properties(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_set_comments BOOLEAN DEFAULT FALSE) IS
    l_json VARCHAR2(32767);
  BEGIN
    pflicht(p_doc, 'set_properties');
    lesen(p_doc, p_set_comments, l_json);
    ordx_fehler.pruefen(l_json);
  END set_properties;

  PROCEDURE set_properties(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_ergebnis OUT VARCHAR2) IS
  BEGIN
    set_properties(p_doc, FALSE, p_ergebnis);
  END set_properties;

  PROCEDURE set_properties(p_doc          IN OUT NOCOPY ORDSYS.ORDDoc,
                           p_set_comments BOOLEAN,
                           p_ergebnis     OUT VARCHAR2) IS
  BEGIN
    IF p_doc IS NULL OR p_doc.source IS NULL THEN
      p_ergebnis := ordx_engine.fehler_json('set_properties: Dokument oder Quelle ist NULL');
      RETURN;
    END IF;
    lesen(p_doc, p_set_comments, p_ergebnis);
  END set_properties;

  FUNCTION pruefen(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    IF p_doc IS NULL OR p_doc.source IS NULL THEN
      RETURN ordx_engine.fehler_json('pruefen: Dokument oder Quelle ist NULL');
    END IF;
    RETURN ordx_format.analysieren(p_doc.source, c_voll);
  END pruefen;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION get_format(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_doc.format;
  END get_format;

  FUNCTION get_mime_type(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_doc.mimeType;
  END get_mime_type;

  FUNCTION get_content_length(p_doc ORDSYS.ORDDoc) RETURN INTEGER IS
  BEGIN
    pflicht(p_doc, 'get_content_length');
    RETURN ordx_source.get_content_length(p_doc.source);
  END get_content_length;

  PROCEDURE get_content_in_lob(p_doc       ORDSYS.ORDDoc,
                               p_dest_lob  IN OUT NOCOPY BLOB,
                               p_mime_type OUT VARCHAR2,
                               p_format    OUT VARCHAR2) IS
  BEGIN
    pflicht(p_doc, 'get_content_in_lob');
    ordx_source.get_content_in_lob(p_doc.source, p_dest_lob);
    p_mime_type := p_doc.mimeType;
    p_format    := p_doc.format;
  END get_content_in_lob;

  FUNCTION get_content(p_doc ORDSYS.ORDDoc) RETURN BLOB IS
  BEGIN
    RETURN ordx_source.get_local_content(p_doc.source);
  END get_content;

  FUNCTION get_bfile(p_doc ORDSYS.ORDDoc) RETURN BFILE IS
  BEGIN
    pflicht(p_doc, 'get_bfile');
    RETURN ordx_source.get_bfile(p_doc.source);
  END get_bfile;

  FUNCTION get_source(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_information(p_doc.source);
  END get_source;

  FUNCTION get_source_type(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_type(p_doc.source);
  END get_source_type;

  FUNCTION get_source_location(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_location(p_doc.source);
  END get_source_location;

  FUNCTION get_source_name(p_doc ORDSYS.ORDDoc) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx_source.get_source_name(p_doc.source);
  END get_source_name;

  FUNCTION get_update_time(p_doc ORDSYS.ORDDoc) RETURN DATE IS
  BEGIN
    RETURN ordx_source.get_update_time(p_doc.source);
  END get_update_time;

  FUNCTION is_local(p_doc ORDSYS.ORDDoc) RETURN BOOLEAN IS
  BEGIN
    RETURN ordx_source.is_local(p_doc.source);
  END is_local;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_format(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_format VARCHAR2) IS
  BEGIN
    pflicht(p_doc, 'set_format');
    IF p_format IS NULL THEN
      ordx_fehler.aufruf('set_format: Wert ist NULL');
    END IF;
    p_doc.format := p_format;
    ordx_source.set_update_time(p_doc.source);
  END set_format;

  PROCEDURE set_mime_type(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_mime VARCHAR2) IS
  BEGIN
    pflicht(p_doc, 'set_mime_type');
    p_doc.mimeType := p_mime;
  END set_mime_type;

  PROCEDURE set_source(p_doc          IN OUT NOCOPY ORDSYS.ORDDoc,
                       p_src_type     VARCHAR2,
                       p_src_location VARCHAR2,
                       p_src_name     VARCHAR2) IS
  BEGIN
    pflicht(p_doc, 'set_source');
    ordx_source.set_source_information(p_doc.source, p_src_type, p_src_location, p_src_name);
    ordx_source.clear_local(p_doc.source);
    ordx_source.set_update_time(p_doc.source);
  END set_source;

  PROCEDURE set_local(p_doc IN OUT NOCOPY ORDSYS.ORDDoc) IS
  BEGIN
    pflicht(p_doc, 'set_local');
    ordx_source.set_local(p_doc.source);
  END set_local;

  PROCEDURE clear_local(p_doc IN OUT NOCOPY ORDSYS.ORDDoc) IS
  BEGIN
    pflicht(p_doc, 'clear_local');
    ordx_source.clear_local(p_doc.source);
  END clear_local;

  PROCEDURE set_update_time(p_doc IN OUT NOCOPY ORDSYS.ORDDoc, p_zeit DATE DEFAULT SYSDATE) IS
  BEGIN
    pflicht(p_doc, 'set_update_time');
    ordx_source.set_update_time(p_doc.source, p_zeit);
  END set_update_time;

  PROCEDURE delete_content(p_doc IN OUT NOCOPY ORDSYS.ORDDoc) IS
  BEGIN
    pflicht(p_doc, 'delete_content');
    p_doc.source.localData := EMPTY_BLOB();
    ordx_source.set_update_time(p_doc.source);
  END delete_content;

  -- ------------------------------------------------------ nicht in ORDX

  FUNCTION process_source_command(p_doc       IN OUT NOCOPY ORDSYS.ORDDoc,
                                  p_cmd       VARCHAR2,
                                  p_arguments VARCHAR2,
                                  p_result    OUT RAW) RETURN RAW IS
  BEGIN
    RAISE_APPLICATION_ERROR(ordx_fehler.c_nicht_unterstuetzt,
      'ORDX: process_source_command gibt es nicht - ORDX hat keine Quellen-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_source_command;

END ordx_doc;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
