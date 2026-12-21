-- ===========================================================================
-- ORD_DEMO - Stufe 3c / 28a: Paket ORDX_KOMMENTAR (intern)
--
-- Die Arbeit an comments (CLOB) fuer ORDX_AUDIO, ORDX_VIDEO und ORDX_DOC:
-- die Comment-Methoden von ORDAudio und ORDVideo (bei Oracle seit 9.0.1
-- abgekuendigt, aber bis zuletzt vorhanden) und das Uebernehmen des
-- XML aus set_properties(p_set_comments => TRUE).
--
-- Regeln fuer den CLOB (p_lob ist immer das Attribut comments):
--   NULL              schreibende Methoden legen einen temporaeren CLOB an
--                     (Dauer: Sitzung); er kommt mit UPDATE in die Tabelle
--   temporaer         wird beschrieben
--   aus einer Tabelle wird beschrieben wie bei Oracle - das braucht die
--                     Zeilensperre (SELECT ... FOR UPDATE), sonst ORA-22920
--   lesende Methoden  liefern bei NULL den Wert NULL (Laenge: 0)
-- Fehlt eine noetige Angabe (Menge, Position, Text, neue Laenge), ist das ein
-- Aufruffehler (ORA-20707, ab 5c; vorher kamen die Fehler von DBMS_LOB durch).
-- Ausnahme: set_properties ersetzt einen CLOB aus einer Tabelle durch einen
-- temporaeren (xml_uebernehmen) - wie bei allen anderen Attributen wird das
-- Ergebnis erst mit UPDATE gespeichert, und es braucht keine Sperre.
--
-- Nur fuer die ORDX-Pakete, kein Recht an Anwendungen. AUTHID CURRENT_USER:
-- load_comments_from_file liest die Datei mit den Rechten des Aufrufers.
-- ===========================================================================

PROMPT
PROMPT === 28a ORDX: Paket ORDX_KOMMENTAR ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_kommentar AUTHID CURRENT_USER AS

  -- Inhalt von p_xml nach p_lob uebernehmen (set_properties mit comments)
  PROCEDURE xml_uebernehmen(p_lob IN OUT NOCOPY CLOB, p_xml CLOB);

  -- p_lob mit p_text fuellen (getAllAttributes); p_lob NULL: temporaerer CLOB
  PROCEDURE text_setzen(p_lob IN OUT NOCOPY CLOB, p_text VARCHAR2);

  -- Comment-Methoden nach Oracle (Namen wie dort, p_lob = comments)
  PROCEDURE append_to_comments(p_lob IN OUT NOCOPY CLOB, p_amount BINARY_INTEGER, p_buffer VARCHAR2);
  PROCEDURE write_to_comments(p_lob IN OUT NOCOPY CLOB, p_offset INTEGER,
                              p_amount BINARY_INTEGER, p_buffer VARCHAR2);
  FUNCTION read_from_comments(p_lob CLOB, p_offset INTEGER,
                              p_amount BINARY_INTEGER DEFAULT 32767) RETURN VARCHAR2;
  FUNCTION locate_in_comments(p_lob CLOB, p_pattern VARCHAR2, p_offset INTEGER DEFAULT 1,
                              p_occurrence INTEGER DEFAULT 1) RETURN INTEGER;
  PROCEDURE trim_comments(p_lob IN OUT NOCOPY CLOB, p_newlen INTEGER);
  PROCEDURE erase_from_comments(p_lob IN OUT NOCOPY CLOB, p_amount IN OUT NOCOPY INTEGER,
                                p_offset INTEGER DEFAULT 1);
  PROCEDURE delete_comments(p_lob IN OUT NOCOPY CLOB);
  PROCEDURE load_comments_from_file(p_lob IN OUT NOCOPY CLOB, p_fileobj BFILE, p_amount INTEGER,
                                    p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1);
  PROCEDURE copy_comments_out(p_lob CLOB, p_dest IN OUT NOCOPY CLOB, p_amount INTEGER,
                              p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1);
  FUNCTION compare_comments(p_lob CLOB, p_compare_with_lob CLOB,
                            p_amount INTEGER DEFAULT 4294967295,
                            p_starting_pos_in_comment INTEGER DEFAULT 1,
                            p_starting_pos_in_compare INTEGER DEFAULT 1) RETURN INTEGER;
  FUNCTION get_comment_length(p_lob CLOB) RETURN INTEGER;

END ordx_kommentar;
/

CREATE OR REPLACE PACKAGE BODY ordx_kommentar AS

  -- noetige Angabe fehlt: ORA-20707
  PROCEDURE pflicht(p_fehlt BOOLEAN, p_methode VARCHAR2, p_angabe VARCHAR2) IS
  BEGIN
    IF p_fehlt THEN
      ordx_fehler.aufruf(p_methode || ': ' || p_angabe || ' ist NULL');
    END IF;
  END pflicht;

  -- NULL: temporaeren CLOB anlegen; sonst bleibt der Locator
  PROCEDURE bereit(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_lob, TRUE, DBMS_LOB.SESSION);
    END IF;
  END bereit;

  PROCEDURE xml_uebernehmen(p_lob IN OUT NOCOPY CLOB, p_xml CLOB) IS
  BEGIN
    IF p_lob IS NULL OR DBMS_LOB.ISTEMPORARY(p_lob) <> 1 THEN
      p_lob := NULL;
      DBMS_LOB.CREATETEMPORARY(p_lob, TRUE, DBMS_LOB.SESSION);
    ELSE
      DBMS_LOB.TRIM(p_lob, 0);
    END IF;
    IF p_xml IS NOT NULL AND DBMS_LOB.GETLENGTH(p_xml) > 0 THEN
      DBMS_LOB.APPEND(p_lob, p_xml);
    END IF;
  END xml_uebernehmen;

  PROCEDURE text_setzen(p_lob IN OUT NOCOPY CLOB, p_text VARCHAR2) IS
  BEGIN
    IF p_lob IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_lob, TRUE, DBMS_LOB.SESSION);
    ELSE
      DBMS_LOB.TRIM(p_lob, 0);
    END IF;
    IF p_text IS NOT NULL THEN
      DBMS_LOB.WRITEAPPEND(p_lob, LENGTH(p_text), p_text);
    END IF;
  END text_setzen;

  PROCEDURE append_to_comments(p_lob IN OUT NOCOPY CLOB, p_amount BINARY_INTEGER, p_buffer VARCHAR2) IS
  BEGIN
    pflicht(p_amount IS NULL, 'append_to_comments', 'amount');
    pflicht(p_buffer IS NULL, 'append_to_comments', 'buffer');
    bereit(p_lob);
    DBMS_LOB.WRITEAPPEND(p_lob, p_amount, p_buffer);
  END append_to_comments;

  PROCEDURE write_to_comments(p_lob IN OUT NOCOPY CLOB, p_offset INTEGER,
                              p_amount BINARY_INTEGER, p_buffer VARCHAR2) IS
  BEGIN
    pflicht(p_offset IS NULL, 'write_to_comments', 'offset');
    pflicht(p_amount IS NULL, 'write_to_comments', 'amount');
    pflicht(p_buffer IS NULL, 'write_to_comments', 'buffer');
    bereit(p_lob);
    DBMS_LOB.WRITE(p_lob, p_amount, p_offset, p_buffer);
  END write_to_comments;

  FUNCTION read_from_comments(p_lob CLOB, p_offset INTEGER,
                              p_amount BINARY_INTEGER DEFAULT 32767) RETURN VARCHAR2 IS
    l_menge  BINARY_INTEGER := p_amount;
    l_puffer VARCHAR2(32767);
  BEGIN
    IF p_lob IS NULL THEN
      RETURN NULL;
    END IF;
    pflicht(p_offset IS NULL, 'read_from_comments', 'offset');
    pflicht(p_amount IS NULL, 'read_from_comments', 'amount');
    DBMS_LOB.READ(p_lob, l_menge, p_offset, l_puffer);
    RETURN l_puffer;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      -- hinter dem Ende: nichts zu lesen
      RETURN NULL;
  END read_from_comments;

  FUNCTION locate_in_comments(p_lob CLOB, p_pattern VARCHAR2, p_offset INTEGER DEFAULT 1,
                              p_occurrence INTEGER DEFAULT 1) RETURN INTEGER IS
  BEGIN
    IF p_lob IS NULL THEN
      RETURN 0;
    END IF;
    RETURN DBMS_LOB.INSTR(p_lob, p_pattern, p_offset, p_occurrence);
  END locate_in_comments;

  PROCEDURE trim_comments(p_lob IN OUT NOCOPY CLOB, p_newlen INTEGER) IS
  BEGIN
    pflicht(p_newlen IS NULL, 'trim_comments', 'newlen');
    bereit(p_lob);
    DBMS_LOB.TRIM(p_lob, p_newlen);
  END trim_comments;

  PROCEDURE erase_from_comments(p_lob IN OUT NOCOPY CLOB, p_amount IN OUT NOCOPY INTEGER,
                                p_offset INTEGER DEFAULT 1) IS
  BEGIN
    pflicht(p_amount IS NULL, 'erase_from_comments', 'amount');
    pflicht(p_offset IS NULL, 'erase_from_comments', 'offset');
    bereit(p_lob);
    DBMS_LOB.ERASE(p_lob, p_amount, p_offset);
  END erase_from_comments;

  PROCEDURE delete_comments(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
    p_lob := NULL;
  END delete_comments;

  PROCEDURE load_comments_from_file(p_lob IN OUT NOCOPY CLOB, p_fileobj BFILE, p_amount INTEGER,
                                    p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1) IS
    l_datei   BFILE := p_fileobj;
    l_ziel    INTEGER := p_to_loc;
    l_quelle  INTEGER := p_from_loc;
    l_sprache INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warnung INTEGER;
    l_offen   BOOLEAN := FALSE;
  BEGIN
    IF l_datei IS NULL THEN
      ordx_fehler.aufruf('load_comments_from_file: BFILE ist NULL');
    END IF;
    pflicht(p_amount IS NULL, 'load_comments_from_file', 'amount');
    pflicht(p_from_loc IS NULL, 'load_comments_from_file', 'from_loc');
    pflicht(p_to_loc IS NULL, 'load_comments_from_file', 'to_loc');
    bereit(p_lob);
    IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
      DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
      l_offen := TRUE;
    END IF;
    -- Text der Datei im Zeichensatz der Datenbank (wie LOADFROMFILE bei Oracle)
    DBMS_LOB.LOADCLOBFROMFILE(p_lob, l_datei, p_amount, l_ziel, l_quelle,
                              DBMS_LOB.DEFAULT_CSID, l_sprache, l_warnung);
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      RAISE;
  END load_comments_from_file;

  PROCEDURE copy_comments_out(p_lob CLOB, p_dest IN OUT NOCOPY CLOB, p_amount INTEGER,
                              p_from_loc INTEGER DEFAULT 1, p_to_loc INTEGER DEFAULT 1) IS
  BEGIN
    IF p_lob IS NULL THEN
      ordx_fehler.aufruf('copy_comments_out: comments ist NULL');
    END IF;
    pflicht(p_amount IS NULL, 'copy_comments_out', 'amount');
    pflicht(p_from_loc IS NULL, 'copy_comments_out', 'from_loc');
    pflicht(p_to_loc IS NULL, 'copy_comments_out', 'to_loc');
    IF p_dest IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_dest, TRUE, DBMS_LOB.SESSION);
    END IF;
    DBMS_LOB.COPY(p_dest, p_lob, p_amount, p_to_loc, p_from_loc);
  END copy_comments_out;

  FUNCTION compare_comments(p_lob CLOB, p_compare_with_lob CLOB,
                            p_amount INTEGER DEFAULT 4294967295,
                            p_starting_pos_in_comment INTEGER DEFAULT 1,
                            p_starting_pos_in_compare INTEGER DEFAULT 1) RETURN INTEGER IS
  BEGIN
    IF p_lob IS NULL OR p_compare_with_lob IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN DBMS_LOB.COMPARE(p_lob, p_compare_with_lob, p_amount,
                            p_starting_pos_in_comment, p_starting_pos_in_compare);
  END compare_comments;

  FUNCTION get_comment_length(p_lob CLOB) RETURN INTEGER IS
  BEGIN
    IF p_lob IS NULL THEN
      RETURN 0;
    END IF;
    RETURN DBMS_LOB.GETLENGTH(p_lob);
  END get_comment_length;

END ordx_kommentar;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
