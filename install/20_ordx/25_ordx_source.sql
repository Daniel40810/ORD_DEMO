-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 25: Paket ORDX_SOURCE (Stand 4a)
--
-- Ersatz fuer die Methoden von ORDSYS.ORDSource, die auf 21c nur noch
-- werfen (Stufe 0c): Fabrikfunktionen statt Konstruktoren mit Logik,
-- Lese- und Setzmethoden, Laenge und Pruefsumme des Inhalts.
-- Namen wie bei Oracle (isLocal -> is_local ...); neu sind aus_blob und
-- pruefsumme, ab 3c get_content_in_lob (fuer ORDAudio, ORDVideo und ORDDoc
-- .getContentInLob). Ab 4a alle uebrigen Methoden von ORDSource: import,
-- importFrom, export, getContentInTempLob, deleteLocalContent,
-- getSourceAddress, open, close, trim, read, write, processCommand -
-- ohne ctx, Signaturen nach dem Inventar (doc/pruefung/stufe4a.md).
--
-- Quellarten:
--   local = 1     Inhalt in localData (BLOB)
--   srcType FILE  Datei: srcLocation = Directory, srcName = Dateiname,
--                 auch mit Unterordner ('bilder/b01.jpg', Rauchtest 3a)
--   srcType HTTP  nur als Verweis; ORDX liest keine HTTP-Quellen (ORA-20706)
--
-- Schreiben in localData (ab 4a):
--   import        legt den Inhalt immer in einen neuen temporaeren BLOB
--                 (oder einen schon temporaeren); in die Tabelle kommt er
--                 wie jedes Attribut mit UPDATE - eine Sperre braucht es nicht
--   write, trim   schreiben in den LOB, wie er ist: ein LOB der Tabelle mit
--                 Zeilensperre (SELECT ... FOR UPDATE) direkt; ohne Sperre
--                 (ORA-22920) oder als EMPTY_BLOB() in einer Variablen wird er
--                 durch eine temporaere Kopie ersetzt, gespeichert wird dann
--                 mit UPDATE (Entscheidung 4 der Stufe 4)
--   export        schreibt mit UTL_FILE in ein Directory; der Aufrufer braucht
--                 WRITE darauf (ORD_DEMO: ORD_DEMO_EXPORT)
--
-- AUTHID CURRENT_USER wie ORDSYS: Dateien werden mit den Rechten des
-- Aufrufers gelesen und geschrieben.
--
-- Achtung im Rumpf: Das Paket hat eine Funktion trim (wie ORDSource.trim);
-- die eingebaute Funktion TRIM ist hier deshalb verdeckt - LTRIM/RTRIM nehmen.
-- ===========================================================================

PROMPT
PROMPT === 25 ORDX: Paket ORDX_SOURCE ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_source AUTHID CURRENT_USER AS

  -- ------------------------------------------------------ Fabrikfunktionen

  -- Leere lokale Quelle (localData = EMPTY_BLOB, local = 1), wie ORDImage.init()
  FUNCTION init RETURN ORDSYS.ORDSource;

  -- Quelle ausserhalb der Datenbank (local = 0), wie init(srcType, srcLocation, srcName);
  -- fuer FILE wird das Directory grossgeschrieben
  FUNCTION init(p_src_type VARCHAR2, p_src_location VARCHAR2, p_src_name VARCHAR2)
    RETURN ORDSYS.ORDSource;

  -- Lokale Quelle aus einem BLOB; p_name bleibt als srcName fuer die Endungspruefung
  FUNCTION aus_blob(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN ORDSYS.ORDSource;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION is_local(p_quelle ORDSYS.ORDSource) RETURN BOOLEAN;
  FUNCTION get_local_content(p_quelle ORDSYS.ORDSource) RETURN BLOB;
  FUNCTION get_source_type(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION get_source_location(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION get_source_name(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  -- srcType://srcLocation/srcName (Oracle-Schreibweise)
  FUNCTION get_source_information(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  FUNCTION get_update_time(p_quelle ORDSYS.ORDSource) RETURN DATE;
  -- BFILE einer FILE-Quelle (wirft ORA-20707 bei anderen Quellarten)
  FUNCTION get_bfile(p_quelle ORDSYS.ORDSource) RETURN BFILE;
  -- Laenge des Inhalts in Byte; NULL, wenn keiner da ist
  FUNCTION get_content_length(p_quelle ORDSYS.ORDSource) RETURN INTEGER;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource);
  PROCEDURE clear_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource);
  PROCEDURE set_source_information(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                                   p_src_type     VARCHAR2,
                                   p_src_location VARCHAR2,
                                   p_src_name     VARCHAR2);
  PROCEDURE set_update_time(p_quelle IN OUT NOCOPY ORDSYS.ORDSource,
                            p_zeit   DATE DEFAULT SYSDATE);

  -- ------------------------------------------------- import, export (ab 4a)

  -- Inhalt der Quelle (srcType FILE) nach localData holen; danach local = 1.
  -- Quellangaben und updateTime bleiben (laut Typspezifikation von ORDSource
  -- setzt import updateTime nicht). p_mime_type und p_format: ORDX_SOURCE
  -- kennt keine Formate (die erkennt ORDX_FORMAT), beide bleiben NULL.
  -- Fehler: srcType NULL ORA-20707, HTTP und andere ORA-20706, Datei fehlt
  -- oder nicht lesbar ORA-20705.
  PROCEDURE import(p_quelle    IN OUT NOCOPY ORDSYS.ORDSource,
                   p_mime_type OUT VARCHAR2,
                   p_format    OUT VARCHAR2);

  -- Wie oben, schreibt aber nach p_dlob (NULL: temporaerer BLOB; sonst wird er
  -- geleert - ein LOB einer Tabelle braucht dafuer die Zeilensperre);
  -- localData zeigt danach auf p_dlob
  PROCEDURE import(p_quelle    IN OUT NOCOPY ORDSYS.ORDSource,
                   p_dlob      IN OUT NOCOPY BLOB,
                   p_mime_type OUT VARCHAR2,
                   p_format    OUT VARCHAR2);

  -- Quellangaben setzen, updateTime setzen, dann import
  PROCEDURE import_from(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                        p_mime_type    OUT VARCHAR2,
                        p_format       OUT VARCHAR2,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2);
  PROCEDURE import_from(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                        p_dlob         IN OUT NOCOPY BLOB,
                        p_mime_type    OUT VARCHAR2,
                        p_format       OUT VARCHAR2,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2);

  -- localData in eine Datei schreiben (nur srcType FILE); eine vorhandene
  -- Datei wird ueberschrieben. localData und local bleiben, die Quellangaben
  -- zeigen danach auf die Datei, updateTime wird gesetzt.
  -- Fehler: Typ NULL oder Ort/Name fehlt ORA-20707, nicht FILE ORA-20706,
  -- kein lokaler Inhalt oder Datei nicht schreibbar ORA-20705.
  PROCEDURE export(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2);

  -- --------------------------------------------------- Inhalt (ab 4a)

  -- Adresse der Quelle: FILE - voller Pfad (Directory aus ALL_DIRECTORIES,
  -- NULL, wenn es der Aufrufer nicht sieht), HTTP - http://srcLocation/srcName,
  -- lokal NULL. p_user_data wie bei Oracle; ORDX braucht ihn nicht.
  FUNCTION get_source_address(p_quelle ORDSYS.ORDSource, p_user_data VARCHAR2 DEFAULT NULL)
    RETURN VARCHAR2;

  -- Ganzer Inhalt in einen temporaeren BLOB: ist p_temp_lob schon temporaer,
  -- wird er geleert, sonst neu angelegt (Dauer p_duration, Vorgabe wie bei
  -- Oracle 10 = DBMS_LOB.SESSION). p_mime_type und p_format bleiben NULL.
  PROCEDURE get_content_in_temp_lob(p_quelle    ORDSYS.ORDSource,
                                    p_temp_lob  IN OUT NOCOPY BLOB,
                                    p_mime_type OUT VARCHAR2,
                                    p_format    OUT VARCHAR2,
                                    p_duration  PLS_INTEGER DEFAULT 10,
                                    p_cache     BOOLEAN     DEFAULT TRUE);

  -- localData leeren (EMPTY_BLOB); local und updateTime bleiben
  PROCEDURE delete_local_content(p_quelle IN OUT NOCOPY ORDSYS.ORDSource);

  -- --------------------------------------------- Zugriff, wie das Plug-in (ab 4a)
  -- Ohne ctx. Lokal (local = 1) arbeiten alle auf localData; FILE ist nur
  -- lesbar (write, trim: ORA-20706, wie bei Oracle); HTTP und andere
  -- Quellarten ORA-20706; localData NULL ORA-20705; Quelle NULL oder
  -- nicht lokal ohne srcType ORA-20707.

  -- 0 = bereit, 1 = kein Inhalt (Datei fehlt), 2 = Directory nicht lesbar
  FUNCTION open(p_quelle ORDSYS.ORDSource, p_user_arg RAW DEFAULT NULL) RETURN INTEGER;
  -- immer 0 (ORDX haelt zwischen den Aufrufen nichts offen)
  FUNCTION close(p_quelle ORDSYS.ORDSource) RETURN INTEGER;
  -- localData auf p_newlen Byte kuerzen (setzt updateTime); 0 = gekuerzt
  FUNCTION trim(p_quelle IN OUT NOCOPY ORDSYS.ORDSource, p_newlen INTEGER) RETURN INTEGER;
  -- Bis zu p_num_bytes Byte (hoechstens 32767) ab p_start_pos (ab 1) lesen;
  -- p_num_bytes bringt die gelesene Anzahl zurueck - 0 hinter dem Ende,
  -- p_buffer ist dann NULL
  PROCEDURE read(p_quelle    ORDSYS.ORDSource,
                 p_start_pos INTEGER,
                 p_num_bytes IN OUT INTEGER,
                 p_buffer    OUT RAW);
  -- p_num_bytes Byte aus p_buffer ab p_start_pos schreiben (NULL oder mehr
  -- als der Puffer: der ganze Puffer); setzt updateTime; p_num_bytes bringt
  -- die geschriebene Anzahl zurueck
  PROCEDURE write(p_quelle    IN OUT NOCOPY ORDSYS.ORDSource,
                  p_start_pos INTEGER,
                  p_num_bytes IN OUT INTEGER,
                  p_buffer    RAW);
  -- Quellen-Plug-ins gibt es nicht: wirft immer ORA-20706
  FUNCTION process_command(p_quelle  IN OUT NOCOPY ORDSYS.ORDSource,
                           p_command VARCHAR2,
                           p_arglist VARCHAR2,
                           p_result  OUT RAW) RETURN RAW;

  -- ----------------------------------------------------------------- neu

  -- 'LOCAL', 'FILE', 'HTTP' oder 'LEER' (kein Inhalt und keine Datei)
  FUNCTION quellart(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;

  -- SHA-256 des Inhalts als 64 Hexziffern (DBMS_CRYPTO ueber ORDX_INTERN)
  FUNCTION pruefsumme(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2;
  -- SHA-256 einer Datei; liest sie mit den Rechten des Aufrufers
  FUNCTION pruefsumme(p_datei BFILE) RETURN VARCHAR2;

  -- Kopiert den ganzen Inhalt nach p_ziel (ab 3c). Ist p_ziel NULL, entsteht
  -- ein temporaerer BLOB (Dauer: Sitzung); ein vorhandener wird vorher
  -- geleert (ein BLOB einer Tabelle braucht wie bei Oracle die Zeilensperre).
  -- Wie bei Oracle darf p_ziel nicht localData derselben Quelle sein (das
  -- Leeren vorab traefe sonst den Inhalt selbst).
  PROCEDURE get_content_in_lob(p_quelle ORDSYS.ORDSource, p_ziel IN OUT NOCOPY BLOB);

  -- Relationale Grundlage fuer die statischen Methoden und die Pakete ORD_*
  -- (ab 4a): Datei nach p_ziel (NULL: temporaerer BLOB, sonst geleert) und
  -- BLOB in eine Datei. Fehler wie import und export.
  PROCEDURE import_from(p_ziel         IN OUT NOCOPY BLOB,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2);
  PROCEDURE export(p_inhalt       BLOB,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2);

END ordx_source;
/

CREATE OR REPLACE PACKAGE BODY ordx_source AS

  -- LOB-Fehler, nach denen write/trim auf eine temporaere Kopie ausweichen
  e_ohne_sperre    EXCEPTION;   -- ORA-22920: Zeile mit dem LOB ist nicht gesperrt
  e_locator        EXCEPTION;   -- ORA-22275: ungueltiger LOB-Locator (EMPTY_BLOB in einer Variablen)
  e_ohne_trans     EXCEPTION;   -- ORA-22292: LOB ohne Transaktion zum Schreiben geoeffnet
  e_ueber_trans    EXCEPTION;   -- ORA-22990: Locator aus einer anderen Transaktion
  PRAGMA EXCEPTION_INIT(e_ohne_sperre, -22920);
  PRAGMA EXCEPTION_INIT(e_locator,     -22275);
  PRAGMA EXCEPTION_INIT(e_ohne_trans,  -22292);
  PRAGMA EXCEPTION_INIT(e_ueber_trans, -22990);

  c_stueck CONSTANT PLS_INTEGER := 32000;

  -- srcType in Grossbuchstaben ohne Leerzeichen (TRIM ist hier verdeckt)
  FUNCTION norm_typ(p_typ VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN UPPER(LTRIM(RTRIM(p_typ)));
  END norm_typ;

  -- Fehler aus einem Ausnahmeteil weiterreichen: ORDX-Nummern (ORA-20701 ...
  -- ORA-20709) unveraendert, alle anderen als p_nummer mit dem Originaltext.
  -- SQLCODE und SQLERRM uebergibt der Ausnahmeteil, bevor er aufraeumt.
  PROCEDURE weiter(p_nummer PLS_INTEGER, p_text VARCHAR2, p_code PLS_INTEGER, p_meldung VARCHAR2) IS
  BEGIN
    IF p_code BETWEEN -20709 AND -20701 THEN
      RAISE_APPLICATION_ERROR(p_code, SUBSTR(p_meldung, 12, 2000));
    END IF;
    ordx_fehler.ausloesen(p_nummer, p_text || ': ' || p_meldung);
  END weiter;

  -- neuer temporaerer BLOB fuer einen ganzen neuen Inhalt; ein schon
  -- temporaerer wird geleert und weiterverwendet
  PROCEDURE neues_ziel(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.TRIM(p_lob, 0);
    ELSE
      p_lob := NULL;
      DBMS_LOB.CREATETEMPORARY(p_lob, TRUE, DBMS_LOB.SESSION);
    END IF;
  END neues_ziel;

  -- vom Aufrufer gegebenes Ziel: NULL -> temporaer, sonst leeren (wie Oracle)
  PROCEDURE ziel_leeren(p_lob IN OUT NOCOPY BLOB) IS
  BEGIN
    IF p_lob IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_lob, TRUE, DBMS_LOB.SESSION);
    ELSE
      DBMS_LOB.TRIM(p_lob, 0);
    END IF;
  END ziel_leeren;

  -- p_lob (ein LOB der Tabelle oder EMPTY_BLOB) durch eine temporaere Kopie
  -- seines Inhalts ersetzen; der temporaere LOB entsteht direkt in p_lob
  PROCEDURE als_kopie(p_lob IN OUT NOCOPY BLOB) IS
    l_alt    BLOB := p_lob;
    l_laenge INTEGER := 0;
  BEGIN
    p_lob := NULL;
    DBMS_LOB.CREATETEMPORARY(p_lob, TRUE, DBMS_LOB.SESSION);
    IF l_alt IS NOT NULL THEN
      l_laenge := NVL(DBMS_LOB.GETLENGTH(l_alt), 0);
      IF l_laenge > 0 THEN
        DBMS_LOB.COPY(p_lob, l_alt, l_laenge, 1, 1);
      END IF;
    END IF;
  END als_kopie;

  -- Gibt es die Datei, und ist das Directory lesbar? Sonst ORA-20705
  PROCEDURE datei_pruefen(p_ort VARCHAR2, p_name VARCHAR2, p_methode VARCHAR2) IS
    l_da PLS_INTEGER;
  BEGIN
    BEGIN
      l_da := DBMS_LOB.FILEEXISTS(BFILENAME(p_ort, p_name));
    EXCEPTION
      WHEN OTHERS THEN
        ordx_fehler.ausloesen(ordx_fehler.c_quelle,
          p_methode || ': ' || p_ort || '/' || p_name || ' nicht lesbar: ' || SQLERRM);
    END;
    IF l_da <> 1 THEN
      ordx_fehler.ausloesen(ordx_fehler.c_quelle,
        p_methode || ': Datei ' || p_ort || '/' || p_name || ' gibt es nicht');
    END IF;
  END datei_pruefen;

  -- Datei p_ort/p_name ganz nach p_ziel laden (p_ziel ist leer und beschreibbar)
  PROCEDURE datei_laden(p_ort VARCHAR2, p_name VARCHAR2, p_ziel IN OUT NOCOPY BLOB,
                        p_methode VARCHAR2) IS
    l_datei   BFILE := BFILENAME(p_ort, p_name);
    l_ziel    INTEGER := 1;
    l_quell   INTEGER := 1;
    l_offen   BOOLEAN := FALSE;
    l_code    PLS_INTEGER;
    l_meldung VARCHAR2(4000);
  BEGIN
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    l_offen := TRUE;
    IF DBMS_LOB.GETLENGTH(l_datei) > 0 THEN
      DBMS_LOB.LOADBLOBFROMFILE(p_ziel, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    END IF;
    DBMS_LOB.FILECLOSE(l_datei);
    l_offen := FALSE;
  EXCEPTION
    WHEN OTHERS THEN
      l_code    := SQLCODE;
      l_meldung := SQLERRM;
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      weiter(ordx_fehler.c_quelle, p_methode || ': ' || p_ort || '/' || p_name || ' nicht lesbar',
             l_code, l_meldung);
  END datei_laden;

  -- p_inhalt mit UTL_FILE nach p_ort/p_name schreiben (ueberschreibt)
  PROCEDURE datei_schreiben(p_inhalt BLOB, p_ort VARCHAR2, p_name VARCHAR2, p_methode VARCHAR2) IS
    l_datei  UTL_FILE.FILE_TYPE;
    l_laenge INTEGER := NVL(DBMS_LOB.GETLENGTH(p_inhalt), 0);
    l_pos    INTEGER := 1;
    l_menge  INTEGER;
    l_puffer RAW(32767);
    l_code    PLS_INTEGER;
    l_meldung VARCHAR2(4000);
  BEGIN
    l_datei := UTL_FILE.FOPEN(p_ort, p_name, 'wb', 32767);
    WHILE l_pos <= l_laenge LOOP
      l_menge := LEAST(c_stueck, l_laenge - l_pos + 1);
      DBMS_LOB.READ(p_inhalt, l_menge, l_pos, l_puffer);
      UTL_FILE.PUT_RAW(l_datei, l_puffer, TRUE);
      l_pos := l_pos + l_menge;
    END LOOP;
    UTL_FILE.FCLOSE(l_datei);
  EXCEPTION
    WHEN OTHERS THEN
      l_code    := SQLCODE;
      l_meldung := SQLERRM;
      IF UTL_FILE.IS_OPEN(l_datei) THEN
        UTL_FILE.FCLOSE(l_datei);
      END IF;
      weiter(ordx_fehler.c_quelle, p_methode || ': ' || p_ort || '/' || p_name || ' nicht schreibbar',
             l_code, l_meldung);
  END datei_schreiben;

  -- Pflichtangaben fuer import und export pruefen; liefert das Directory
  FUNCTION datei_ziel(p_typ VARCHAR2, p_ort VARCHAR2, p_name VARCHAR2, p_methode VARCHAR2)
    RETURN VARCHAR2 IS
  BEGIN
    IF p_typ IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Quellart (srcType) fehlt');
    ELSIF norm_typ(p_typ) <> 'FILE' THEN
      ordx_fehler.ausloesen(ordx_fehler.c_nicht_unterstuetzt,
        p_methode || ': Quellart ' || norm_typ(p_typ) ||
        ' wird nicht unterstuetzt - ORDX liest und schreibt nur FILE (HTTP nur als Verweis)');
    ELSIF p_ort IS NULL OR p_name IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Directory oder Dateiname fehlt');
    END IF;
    RETURN UPPER(p_ort);
  END datei_ziel;

  -- Quellart fuer open, read, write, trim; wirft, wo der Zugriff nicht geht
  FUNCTION zugriff(p_quelle ORDSYS.ORDSource, p_methode VARCHAR2, p_schreiben BOOLEAN)
    RETURN VARCHAR2 IS
    l_typ VARCHAR2(4000);
  BEGIN
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Quelle ist NULL');
    END IF;
    IF NVL(p_quelle.local, 0) = 1 THEN
      IF p_quelle.localData IS NULL THEN
        ordx_fehler.ausloesen(ordx_fehler.c_quelle, p_methode || ': localData ist NULL');
      END IF;
      RETURN 'LOCAL';
    END IF;
    l_typ := norm_typ(p_quelle.srcType);
    IF l_typ IS NULL THEN
      ordx_fehler.aufruf(p_methode || ': Quelle ist nicht lokal und hat keinen srcType');
    ELSIF l_typ = 'FILE' THEN
      IF p_schreiben THEN
        ordx_fehler.ausloesen(ordx_fehler.c_nicht_unterstuetzt,
          p_methode || ': eine FILE-Quelle ist nur lesbar (erst import, dann schreiben)');
      END IF;
      RETURN 'FILE';
    ELSE
      ordx_fehler.ausloesen(ordx_fehler.c_nicht_unterstuetzt,
        p_methode || ': Quellart ' || l_typ || ' wird nicht unterstuetzt (HTTP nur als Verweis)');
    END IF;
    RETURN NULL;
  END zugriff;

  -- ------------------------------------------------------ Fabrikfunktionen

  FUNCTION init RETURN ORDSYS.ORDSource IS
  BEGIN
    -- localData, srcType, srcLocation, srcName, updateTime, local
    RETURN ORDSYS.ORDSource(EMPTY_BLOB(), NULL, NULL, NULL, SYSDATE, 1);
  END init;

  FUNCTION init(p_src_type VARCHAR2, p_src_location VARCHAR2, p_src_name VARCHAR2)
    RETURN ORDSYS.ORDSource IS
    l_typ VARCHAR2(4000) := norm_typ(p_src_type);
  BEGIN
    RETURN ORDSYS.ORDSource(NULL, l_typ,
                            CASE WHEN l_typ = 'FILE' THEN UPPER(p_src_location) ELSE p_src_location END,
                            p_src_name, SYSDATE, 0);
  END init;

  FUNCTION aus_blob(p_inhalt BLOB, p_name VARCHAR2 DEFAULT NULL) RETURN ORDSYS.ORDSource IS
  BEGIN
    RETURN ORDSYS.ORDSource(p_inhalt, NULL, NULL, p_name, SYSDATE, 1);
  END aus_blob;

  -- ---------------------------------------------------------- Lesemethoden

  FUNCTION is_local(p_quelle ORDSYS.ORDSource) RETURN BOOLEAN IS
  BEGIN
    RETURN p_quelle IS NOT NULL AND NVL(p_quelle.local, 0) = 1;
  END is_local;

  FUNCTION get_local_content(p_quelle ORDSYS.ORDSource) RETURN BLOB IS
  BEGIN
    RETURN p_quelle.localData;
  END get_local_content;

  FUNCTION get_source_type(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_quelle.srcType;
  END get_source_type;

  FUNCTION get_source_location(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_quelle.srcLocation;
  END get_source_location;

  FUNCTION get_source_name(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    RETURN p_quelle.srcName;
  END get_source_name;

  FUNCTION get_source_information(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    IF p_quelle.srcType IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN LOWER(p_quelle.srcType) || '://' || p_quelle.srcLocation || '/' || p_quelle.srcName;
  END get_source_information;

  FUNCTION get_update_time(p_quelle ORDSYS.ORDSource) RETURN DATE IS
  BEGIN
    RETURN p_quelle.updateTime;
  END get_update_time;

  FUNCTION get_bfile(p_quelle ORDSYS.ORDSource) RETURN BFILE IS
  BEGIN
    IF UPPER(p_quelle.srcType) <> 'FILE' OR p_quelle.srcType IS NULL THEN
      ordx_fehler.aufruf('get_bfile: Quelle ist keine Datei (srcType ' ||
                         NVL(p_quelle.srcType, 'NULL') || ')');
    END IF;
    RETURN BFILENAME(UPPER(p_quelle.srcLocation), p_quelle.srcName);
  END get_bfile;

  FUNCTION quellart(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    IF p_quelle IS NULL THEN
      RETURN 'LEER';
    ELSIF NVL(p_quelle.local, 0) = 1 THEN
      RETURN CASE WHEN p_quelle.localData IS NULL THEN 'LEER' ELSE 'LOCAL' END;
    ELSIF UPPER(p_quelle.srcType) IN ('FILE', 'HTTP') THEN
      RETURN UPPER(p_quelle.srcType);
    ELSE
      RETURN 'LEER';
    END IF;
  END quellart;

  FUNCTION get_content_length(p_quelle ORDSYS.ORDSource) RETURN INTEGER IS
  BEGIN
    CASE quellart(p_quelle)
      WHEN 'LOCAL' THEN
        RETURN DBMS_LOB.GETLENGTH(p_quelle.localData);
      WHEN 'FILE' THEN
        RETURN DBMS_LOB.GETLENGTH(get_bfile(p_quelle));
      ELSE
        RETURN NULL;
    END CASE;
  END get_content_length;

  -- --------------------------------------------------------- Setzmethoden

  PROCEDURE set_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource) IS
  BEGIN
    p_quelle.local := 1;
  END set_local;

  PROCEDURE clear_local(p_quelle IN OUT NOCOPY ORDSYS.ORDSource) IS
  BEGIN
    p_quelle.local := 0;
  END clear_local;

  PROCEDURE set_source_information(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                                   p_src_type     VARCHAR2,
                                   p_src_location VARCHAR2,
                                   p_src_name     VARCHAR2) IS
  BEGIN
    p_quelle.srcType     := norm_typ(p_src_type);
    p_quelle.srcLocation := CASE WHEN norm_typ(p_src_type) = 'FILE'
                                 THEN UPPER(p_src_location) ELSE p_src_location END;
    p_quelle.srcName     := p_src_name;
  END set_source_information;

  PROCEDURE set_update_time(p_quelle IN OUT NOCOPY ORDSYS.ORDSource,
                            p_zeit   DATE DEFAULT SYSDATE) IS
  BEGIN
    p_quelle.updateTime := p_zeit;
  END set_update_time;

  -- ------------------------------------------------- import, export (ab 4a)

  PROCEDURE import(p_quelle    IN OUT NOCOPY ORDSYS.ORDSource,
                   p_mime_type OUT VARCHAR2,
                   p_format    OUT VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    p_mime_type := NULL;
    p_format    := NULL;
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf('import: Quelle ist NULL');
    END IF;
    l_ort := datei_ziel(p_quelle.srcType, p_quelle.srcLocation, p_quelle.srcName, 'import');
    -- erst pruefen, dann localData anfassen: fehlt die Datei, bleibt das Objekt,
    -- wie es war. Geladen wird direkt in localData (keine Kopie des LOB).
    datei_pruefen(l_ort, p_quelle.srcName, 'import');
    neues_ziel(p_quelle.localData);
    datei_laden(l_ort, p_quelle.srcName, p_quelle.localData, 'import');
    p_quelle.local := 1;
  END import;

  PROCEDURE import(p_quelle    IN OUT NOCOPY ORDSYS.ORDSource,
                   p_dlob      IN OUT NOCOPY BLOB,
                   p_mime_type OUT VARCHAR2,
                   p_format    OUT VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    p_mime_type := NULL;
    p_format    := NULL;
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf('import: Quelle ist NULL');
    END IF;
    l_ort := datei_ziel(p_quelle.srcType, p_quelle.srcLocation, p_quelle.srcName, 'import');
    datei_pruefen(l_ort, p_quelle.srcName, 'import');
    ziel_leeren(p_dlob);
    datei_laden(l_ort, p_quelle.srcName, p_dlob, 'import');
    p_quelle.localData := p_dlob;
    p_quelle.local     := 1;
  END import;

  PROCEDURE import_from(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                        p_mime_type    OUT VARCHAR2,
                        p_format       OUT VARCHAR2,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf('import_from: Quelle ist NULL');
    END IF;
    -- vor dem Umstellen pruefen, damit ein Fehler das Objekt nicht veraendert
    l_ort := datei_ziel(p_src_type, p_src_location, p_src_name, 'import_from');
    datei_pruefen(l_ort, p_src_name, 'import_from');
    set_source_information(p_quelle, p_src_type, l_ort, p_src_name);
    set_update_time(p_quelle);
    import(p_quelle, p_mime_type, p_format);
  END import_from;

  PROCEDURE import_from(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                        p_dlob         IN OUT NOCOPY BLOB,
                        p_mime_type    OUT VARCHAR2,
                        p_format       OUT VARCHAR2,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf('import_from: Quelle ist NULL');
    END IF;
    l_ort := datei_ziel(p_src_type, p_src_location, p_src_name, 'import_from');
    datei_pruefen(l_ort, p_src_name, 'import_from');
    set_source_information(p_quelle, p_src_type, l_ort, p_src_name);
    set_update_time(p_quelle);
    import(p_quelle, p_dlob, p_mime_type, p_format);
  END import_from;

  PROCEDURE export(p_quelle       IN OUT NOCOPY ORDSYS.ORDSource,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf('export: Quelle ist NULL');
    END IF;
    l_ort := datei_ziel(p_src_type, p_src_location, p_src_name, 'export');
    IF quellart(p_quelle) <> 'LOCAL' THEN
      ordx_fehler.ausloesen(ordx_fehler.c_quelle,
        'export: kein lokaler Inhalt (localData) - erst import, dann export');
    END IF;
    datei_schreiben(p_quelle.localData, l_ort, p_src_name, 'export');
    set_source_information(p_quelle, 'FILE', l_ort, p_src_name);
    set_update_time(p_quelle);
  END export;

  -- --------------------------------------------------- Inhalt (ab 4a)

  FUNCTION get_source_address(p_quelle ORDSYS.ORDSource, p_user_data VARCHAR2 DEFAULT NULL)
    RETURN VARCHAR2 IS
    l_pfad  VARCHAR2(4000);
    l_name  VARCHAR2(4000);
    l_trenn VARCHAR2(1);
  BEGIN
    IF p_quelle IS NULL OR p_quelle.srcType IS NULL THEN
      RETURN NULL;
    END IF;
    CASE norm_typ(p_quelle.srcType)
      WHEN 'FILE' THEN
        BEGIN
          SELECT directory_path INTO l_pfad
            FROM all_directories
           WHERE directory_name = UPPER(p_quelle.srcLocation);
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            RETURN NULL;
        END;
        l_trenn := CASE WHEN INSTR(l_pfad, '\') > 0 THEN '\' ELSE '/' END;
        l_name  := CASE WHEN l_trenn = '\' THEN REPLACE(p_quelle.srcName, '/', '\')
                        ELSE p_quelle.srcName END;
        RETURN RTRIM(l_pfad, l_trenn) || l_trenn || l_name;
      WHEN 'HTTP' THEN
        RETURN CASE WHEN LOWER(p_quelle.srcLocation) LIKE 'http%://%' THEN ''
                    ELSE 'http://' END ||
               RTRIM(p_quelle.srcLocation, '/') || '/' || p_quelle.srcName;
      ELSE
        RETURN NULL;
    END CASE;
  END get_source_address;

  PROCEDURE get_content_in_temp_lob(p_quelle    ORDSYS.ORDSource,
                                    p_temp_lob  IN OUT NOCOPY BLOB,
                                    p_mime_type OUT VARCHAR2,
                                    p_format    OUT VARCHAR2,
                                    p_duration  PLS_INTEGER DEFAULT 10,
                                    p_cache     BOOLEAN     DEFAULT TRUE) IS
  BEGIN
    p_mime_type := NULL;
    p_format    := NULL;
    IF p_temp_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_temp_lob) = 1 THEN
      DBMS_LOB.TRIM(p_temp_lob, 0);
    ELSE
      p_temp_lob := NULL;
      DBMS_LOB.CREATETEMPORARY(p_temp_lob, NVL(p_cache, TRUE), NVL(p_duration, DBMS_LOB.SESSION));
    END IF;
    get_content_in_lob(p_quelle, p_temp_lob);
  END get_content_in_temp_lob;

  PROCEDURE delete_local_content(p_quelle IN OUT NOCOPY ORDSYS.ORDSource) IS
  BEGIN
    IF p_quelle IS NULL THEN
      ordx_fehler.aufruf('delete_local_content: Quelle ist NULL');
    END IF;
    p_quelle.localData := EMPTY_BLOB();
  END delete_local_content;

  -- --------------------------------------------- Zugriff, wie das Plug-in (ab 4a)

  FUNCTION open(p_quelle ORDSYS.ORDSource, p_user_arg RAW DEFAULT NULL) RETURN INTEGER IS
  BEGIN
    IF zugriff(p_quelle, 'open', FALSE) = 'LOCAL' THEN
      RETURN 0;
    END IF;
    BEGIN
      RETURN CASE WHEN DBMS_LOB.FILEEXISTS(get_bfile(p_quelle)) = 1 THEN 0 ELSE 1 END;
    EXCEPTION
      WHEN OTHERS THEN
        RETURN 2;
    END;
  END open;

  FUNCTION close(p_quelle ORDSYS.ORDSource) RETURN INTEGER IS
    l_art VARCHAR2(10);
  BEGIN
    l_art := zugriff(p_quelle, 'close', FALSE);
    RETURN 0;
  END close;

  FUNCTION trim(p_quelle IN OUT NOCOPY ORDSYS.ORDSource, p_newlen INTEGER) RETURN INTEGER IS
    l_art VARCHAR2(10);
  BEGIN
    l_art := zugriff(p_quelle, 'trim', TRUE);
    IF p_newlen IS NULL OR p_newlen < 0 THEN
      ordx_fehler.aufruf('trim: neue Laenge ' || NVL(TO_CHAR(p_newlen), 'NULL') || ' ist ungueltig');
    END IF;
    IF DBMS_LOB.ISTEMPORARY(p_quelle.localData) = 0
       AND NVL(DBMS_LOB.GETLENGTH(p_quelle.localData), 0) = 0 THEN
      als_kopie(p_quelle.localData);       -- EMPTY_BLOB() aus einer Variablen
    END IF;
    BEGIN
      DBMS_LOB.TRIM(p_quelle.localData, p_newlen);
    EXCEPTION
      WHEN e_ohne_sperre OR e_locator OR e_ohne_trans OR e_ueber_trans THEN
        als_kopie(p_quelle.localData);
        DBMS_LOB.TRIM(p_quelle.localData, p_newlen);
    END;
    set_update_time(p_quelle);
    RETURN 0;
  END trim;

  PROCEDURE read(p_quelle    ORDSYS.ORDSource,
                 p_start_pos INTEGER,
                 p_num_bytes IN OUT INTEGER,
                 p_buffer    OUT RAW) IS
    l_art     VARCHAR2(10);
    l_datei   BFILE;
    l_offen   BOOLEAN := FALSE;
    l_menge   INTEGER;
    l_code    PLS_INTEGER;
    l_meldung VARCHAR2(4000);
  BEGIN
    p_buffer := NULL;
    l_art := zugriff(p_quelle, 'read', FALSE);
    IF p_start_pos IS NULL OR p_start_pos < 1 THEN
      ordx_fehler.aufruf('read: Startposition ' || NVL(TO_CHAR(p_start_pos), 'NULL') || ' ist ungueltig (ab 1)');
    END IF;
    l_menge := LEAST(NVL(p_num_bytes, 32767), 32767);
    IF l_menge <= 0 THEN
      p_num_bytes := 0;
      RETURN;
    END IF;
    IF l_art = 'LOCAL' THEN
      IF p_start_pos > NVL(DBMS_LOB.GETLENGTH(p_quelle.localData), 0) THEN
        l_menge := 0;                     -- hinter dem Ende (auch EMPTY_BLOB)
      ELSE
        BEGIN
          DBMS_LOB.READ(p_quelle.localData, l_menge, p_start_pos, p_buffer);
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            l_menge  := 0;
            p_buffer := NULL;
        END;
      END IF;
    ELSE
      l_datei := get_bfile(p_quelle);
      BEGIN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
        BEGIN
          DBMS_LOB.READ(l_datei, l_menge, p_start_pos, p_buffer);
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            l_menge  := 0;
            p_buffer := NULL;
        END;
        DBMS_LOB.FILECLOSE(l_datei);
        l_offen := FALSE;
      EXCEPTION
        WHEN OTHERS THEN
          l_code    := SQLCODE;
          l_meldung := SQLERRM;
          IF l_offen THEN
            DBMS_LOB.FILECLOSE(l_datei);
          END IF;
          weiter(ordx_fehler.c_quelle, 'read: ' || p_quelle.srcLocation || '/' || p_quelle.srcName ||
                 ' nicht lesbar', l_code, l_meldung);
      END;
    END IF;
    p_num_bytes := l_menge;
  END read;

  PROCEDURE write(p_quelle    IN OUT NOCOPY ORDSYS.ORDSource,
                  p_start_pos INTEGER,
                  p_num_bytes IN OUT INTEGER,
                  p_buffer    RAW) IS
    l_art   VARCHAR2(10);
    l_menge INTEGER;
  BEGIN
    l_art := zugriff(p_quelle, 'write', TRUE);
    IF p_start_pos IS NULL OR p_start_pos < 1 THEN
      ordx_fehler.aufruf('write: Startposition ' || NVL(TO_CHAR(p_start_pos), 'NULL') || ' ist ungueltig (ab 1)');
    END IF;
    l_menge := NVL(UTL_RAW.LENGTH(p_buffer), 0);
    IF p_num_bytes IS NOT NULL AND p_num_bytes < l_menge THEN
      l_menge := GREATEST(p_num_bytes, 0);
    END IF;
    IF l_menge = 0 THEN
      p_num_bytes := 0;
      RETURN;
    END IF;
    IF DBMS_LOB.ISTEMPORARY(p_quelle.localData) = 0
       AND NVL(DBMS_LOB.GETLENGTH(p_quelle.localData), 0) = 0 THEN
      als_kopie(p_quelle.localData);       -- EMPTY_BLOB() aus einer Variablen
    END IF;
    BEGIN
      DBMS_LOB.WRITE(p_quelle.localData, l_menge, p_start_pos, p_buffer);
    EXCEPTION
      WHEN e_ohne_sperre OR e_locator OR e_ohne_trans OR e_ueber_trans THEN
        als_kopie(p_quelle.localData);
        DBMS_LOB.WRITE(p_quelle.localData, l_menge, p_start_pos, p_buffer);
    END;
    set_update_time(p_quelle);
    p_num_bytes := l_menge;
  END write;

  FUNCTION process_command(p_quelle  IN OUT NOCOPY ORDSYS.ORDSource,
                           p_command VARCHAR2,
                           p_arglist VARCHAR2,
                           p_result  OUT RAW) RETURN RAW IS
  BEGIN
    p_result := NULL;
    ordx_fehler.ausloesen(ordx_fehler.c_nicht_unterstuetzt,
      'process_command gibt es nicht - ORDX hat keine Quellen-Plugins');
    RETURN NULL;   -- nie erreicht
  END process_command;

  -- ----------------------------------------------------------------- neu

  FUNCTION pruefsumme(p_datei BFILE) RETURN VARCHAR2 IS
    l_datei BFILE := p_datei;
    l_blob  BLOB;
    l_wert  VARCHAR2(64);
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_offen BOOLEAN := FALSE;
  BEGIN
    IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
      DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
      l_offen := TRUE;
    END IF;
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE, DBMS_LOB.CALL);
    IF DBMS_LOB.GETLENGTH(l_datei) > 0 THEN
      DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
    END IF;
    IF l_offen THEN
      DBMS_LOB.FILECLOSE(l_datei);
      l_offen := FALSE;
    END IF;
    l_wert := ordx_intern.sha256(l_blob);
    DBMS_LOB.FREETEMPORARY(l_blob);
    RETURN l_wert;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      IF l_blob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_blob) = 1 THEN
        DBMS_LOB.FREETEMPORARY(l_blob);
      END IF;
      RAISE;
  END pruefsumme;

  FUNCTION pruefsumme(p_quelle ORDSYS.ORDSource) RETURN VARCHAR2 IS
  BEGIN
    CASE quellart(p_quelle)
      WHEN 'LOCAL' THEN
        RETURN ordx_intern.sha256(p_quelle.localData);
      WHEN 'FILE' THEN
        RETURN pruefsumme(get_bfile(p_quelle));
      ELSE
        ordx_fehler.aufruf('pruefsumme: Quelle ohne lesbaren Inhalt (' || quellart(p_quelle) || ')');
    END CASE;
    RETURN NULL;
  END pruefsumme;

  PROCEDURE get_content_in_lob(p_quelle ORDSYS.ORDSource, p_ziel IN OUT NOCOPY BLOB) IS
    l_art   VARCHAR2(10) := quellart(p_quelle);
    l_datei BFILE;
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_offen BOOLEAN := FALSE;
  BEGIN
    IF l_art NOT IN ('LOCAL', 'FILE') THEN
      ordx_fehler.aufruf('get_content_in_lob: Quelle ohne lesbaren Inhalt (' || l_art || ')');
    END IF;
    IF p_ziel IS NULL THEN
      DBMS_LOB.CREATETEMPORARY(p_ziel, TRUE, DBMS_LOB.SESSION);
    ELSE
      DBMS_LOB.TRIM(p_ziel, 0);
    END IF;
    IF l_art = 'LOCAL' THEN
      IF DBMS_LOB.GETLENGTH(p_quelle.localData) > 0 THEN
        DBMS_LOB.COPY(p_ziel, p_quelle.localData, DBMS_LOB.GETLENGTH(p_quelle.localData), 1, 1);
      END IF;
    ELSE
      l_datei := get_bfile(p_quelle);
      IF DBMS_LOB.FILEISOPEN(l_datei) = 0 THEN
        DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
        l_offen := TRUE;
      END IF;
      IF DBMS_LOB.GETLENGTH(l_datei) > 0 THEN
        DBMS_LOB.LOADBLOBFROMFILE(p_ziel, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
      END IF;
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
        l_offen := FALSE;
      END IF;
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      IF l_offen THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      RAISE;
  END get_content_in_lob;

  PROCEDURE import_from(p_ziel         IN OUT NOCOPY BLOB,
                        p_src_type     VARCHAR2,
                        p_src_location VARCHAR2,
                        p_src_name     VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    l_ort := datei_ziel(p_src_type, p_src_location, p_src_name, 'import_from');
    datei_pruefen(l_ort, p_src_name, 'import_from');
    ziel_leeren(p_ziel);
    datei_laden(l_ort, p_src_name, p_ziel, 'import_from');
  END import_from;

  PROCEDURE export(p_inhalt       BLOB,
                   p_src_type     VARCHAR2,
                   p_src_location VARCHAR2,
                   p_src_name     VARCHAR2) IS
    l_ort VARCHAR2(4000);
  BEGIN
    l_ort := datei_ziel(p_src_type, p_src_location, p_src_name, 'export');
    IF p_inhalt IS NULL THEN
      ordx_fehler.ausloesen(ordx_fehler.c_quelle, 'export: der BLOB ist NULL');
    END IF;
    datei_schreiben(p_inhalt, l_ort, p_src_name, 'export');
  END export;

END ordx_source;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
