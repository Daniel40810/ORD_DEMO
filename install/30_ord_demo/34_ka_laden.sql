-- ===========================================================================
-- ORD_DEMO - Stufe 4b / 34: Paket KA_LADEN (Kuestenarchiv laden), Stand 9a
--
-- Laedt die Medien aus media/manifest.json (ohne die Pruefvarianten) ueber
-- ORDX in das Archiv. Aufruf als ORD_DEMO, ueblich ueber @install/laden.sql:
--   EXEC ka_laden.laden                       -- alle 92 Medien
--   EXEC ka_laden.laden('F%')                 -- nur die Fehlerfaelle
--   EXEC ka_laden.laden(p_tiefe => 'voll')    -- zusaetzlich dekodieren
--
-- Ab 4d (fuer den Lade-Leitstand von ORD_Studio):
--   ka_laden.auswahl('F%'), ka_laden.anzahl('F%')  -- Kennungen bzw. Zahl vorab
--   EXEC ka_laden.abbrechen                   -- laufenden Lauf abbrechen: er
--                                             -- endet vor dem naechsten Medium
--   ka_laden.hinzufuegen(blob, 'datei.jpg', 'Titel', 'LEUCHTTURM')
--                                             -- Datei ohne Manifest laden,
--                                             -- Kennung M<medium_id>
--   EXEC ka_laden.entfernen('M101')           -- nur hinzugefuegte Medien
-- Ein Lauf merkt sich seine Sitzung (DBMS_SESSION.UNIQUE_SESSION_ID); ein
-- zweiter Lauf startet nicht, solange die Sitzung eines LAEUFT-Laufs lebt
-- (ORA-20805), und ein LAEUFT ohne lebende Sitzung wird ABGEBROCHEN.
--
-- Ab 5c legt der Lader Ableitungen an (Paket KA_ABLEITEN, Tabelle
-- KA_ABLEITUNG): je Bild und Film ein Vorschaubild und nach dem letzten
-- Medium die Demo-Ableitungen der Medien dieses Laufs. Geht dabei etwas
-- nicht, ist das eine Warnung - das Medium bleibt ANALYSIERT. Ab 6b rechnet
-- er je Bild und Film auch die Merkmale fuer die Aehnlichkeitssuche (Paket
-- KA_AEHNLICH, Spalten STILLIMAGE), ebenso nur mit Warnung bei Fehlern. Ab 7b
-- legt er je Medium die Metadaten ab (Paket KA_META, Tabelle KA_METADATEN)
-- und rechnet Position und Spur (KA_RAUM); Befunde dazu stehen nur im
-- Protokoll und in KA_METADATEN, nicht in der Meldung des Mediums. Ab 7c
-- legt er zu jedem Dokument Text und Sprache ab (Paket KA_VOLLTEXT, Tabelle
-- KA_TEXT); Oracle Text zieht beide Indizes beim COMMIT nach. Ab 8a
-- ueberfuehrt er am Ende jedes Medium nach KA_MODERN (Paket KA_MIGRATION):
-- Inhalt als BLOB, alles uebrige als JSON, ohne Oracle Multimedia. Ab 9a
-- gilt das auch fuer einen abgebrochenen Lauf: Was bis dahin geladen ist, wird
-- noch ueberfuehrt.
--
-- Schritte je Medium (KA_LADEPROTOKOLL), Endstand in KA_MEDIUM:
--   KOPF        Sammlung und Ort aus dem Manifest; ein Medium gleicher Kennung
--               wird ersetzt, seine medium_id bleibt
--   LADEN       Kopfsatz (NEU) und Detailzeile mit EMPTY_BLOB(), LOB mit
--               SELECT ... FOR UPDATE, ordx_source.import_from in diesen LOB,
--               Objekt frisch lesen                                -> GELADEN
--   PRUEFSUMME  SHA-256; Abgleich mit dem Manifest (Abweichung = Warnung);
--               Dublette = gleicher SHA-256 wie ein zuvor geladenes Medium
--               (kleinere medium_id), Warnung "Dublette von B01"
--   ANALYSE     set_properties (Ton, Film, Dokument mit comments), UPDATE
--               -> ANALYSIERT (Warnungen in meldung) oder FEHLER (ORA-207xx)
--   VOLL        nur mit p_tiefe => 'voll': ordx_*.pruefen (dekodiert)
--   STANDBILD   Filme: Bild 1 ueber ordx_video.einzelbild als ORDImage
--   VORSCHAU    ab 5c, Bilder und Filme mit Standbild: Vorschaubild mit
--               hoechstens 160 Pixel Kante (KA_BILD.VORSCHAU, bei Filmen in
--               KA_ABLEITUNG)
--   MERKMALE    ab 6b, Bilder und Filme mit Standbild: Farbe, Histogramm,
--               Position und Textur nach STILLIMAGE, Herkunft in KA_MERKMAL
--   METADATEN   ab 7b, jedes Medium mit Inhalt (auch Fehlerfaelle): EXIF,
--               IPTC, XMP und ordImageAttributes bzw. das comments-XML nach
--               KA_METADATEN, Position nach KA_POSITION, bei GPX die Spur
--               nach KA_SPUR und KA_SPURPUNKT. WARNUNG, wenn ein Dokument
--               nicht abgelegt werden konnte
--   TEXT        ab 7c, jedes Dokument mit Inhalt: der sichtbare Text und
--               seine Sprache nach KA_TEXT. Ein Dokument ohne Text (F09) ist
--               kein Fehler, der Befund steht im Protokoll und in KA_TEXT
--   ROH         relationale Spur: get_properties(BLOB) mit XML -> KA_ROH;
--               Vergleich mit der Objektspur (Warnung bei Abweichung)
--   SPEICHERN   Status, Meldung, Pruefsumme, Dublette in den Kopfsatz, Commit.
--               Alles je Medium ist eine Transaktion; bricht sie ab, wird
--               zurueckgerollt und der Kopfsatz mit FEHLER (ohne Inhalt)
--               gesichert
-- Nach dem letzten Medium (ABLEITEN nur bei laden, nicht bei hinzufuegen):
--   ABLEITEN    ab 5c, je Medium dieses Laufs mit Rezepten: seine Demo-
--               Ableitungen (media/ableitungen.json). Erst am Ende, weil ein
--               Wasserzeichenbild ein spaeteres Medium sein kann
--   MODERN      ab 8a, jedes Medium dieses Laufs, auch mit FEHLER: Inhalt,
--               Bilder und Dokument nach KA_MODERN und KA_MODERN_BILD, je
--               Medium eine eigene Transaktion. Zuletzt, damit die Ableitungen
--               dabei sind; bei hinzufuegen gleich nach dem Medium. Geht es
--               nicht, ist das eine WARNUNG im Protokoll, das Medium bleibt, wie
--               es ist (ka_migration.nachholen holt es nach). Ab 9a auch nach
--               einem Abbruchwunsch, dann fuer die Medien, die geladen sind; ein
--               Abbruchwunsch haelt diesen Schritt nicht mehr auf
-- Der Inhalt liegt nie in einem temporaeren LOB (Muster von Oracle Multimedia:
-- EMPTY_BLOB, FOR UPDATE, laden, set_properties, UPDATE); KA_LADEN gibt keinen
-- LOB eines Objekts von Hand frei. Der erste Lauf mit temporaeren LOBs brach
-- beim 12. Medium mit ORA-07445 [kkxlln] in DBMS_LOB.GETLENGTH ab.
-- Bei FEHLER aus der Analyse bleibt der Inhalt in localData; die Attribute
-- bleiben leer. Das Protokoll schreibt eine autonome Transaktion. ORA-22288
-- (Datei nicht lesbar, offen seit Stufe 1) bekommt im Protokoll einen eigenen
-- Code und wird nicht wiederholt.
--
-- AUTHID DEFINER: laeuft mit den Rechten von ORD_DEMO (Tabellen, Directory
-- ORD_DEMO_MEDIEN, EXECUTE auf die ORDX-Pakete).
-- ===========================================================================

PROMPT
PROMPT === 34 ORD_DEMO: Paket KA_LADEN ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_laden AUTHID DEFINER AS

  -- Laedt die Medien des Manifests. p_filter: LIKE-Muster auf die Kennung
  -- (NULL = alle), p_tiefe: 'struktur' (Standard) oder 'voll'. Gibt je Medium
  -- eine Zeile per DBMS_OUTPUT aus; der Lauf steht in KA_LADELAUF.
  PROCEDURE laden(p_filter VARCHAR2 DEFAULT NULL, p_tiefe VARCHAR2 DEFAULT 'struktur');

  -- lauf_id des letzten Laufs in dieser Sitzung (NULL vor dem ersten Lauf)
  FUNCTION letzter_lauf RETURN NUMBER;

  -- ------------------------------------------------------------- ab 4d

  -- Stand des Pakets: '9a' (vorher '4d', '5c', '6b', '7b', '7c', '8a'; aeltere Pakete kennen stand nicht)
  FUNCTION stand RETURN VARCHAR2;

  -- Kennungen, die laden(p_filter) laden wuerde, kommagetrennt in
  -- Ladereihenfolge (liest das Manifest)
  FUNCTION auswahl(p_filter VARCHAR2 DEFAULT NULL) RETURN VARCHAR2;

  -- Zahl der Medien, die laden(p_filter) laden wuerde
  FUNCTION anzahl(p_filter VARCHAR2 DEFAULT NULL) RETURN NUMBER;

  -- Abbruchwunsch fuer den laufenden Lauf (p_lauf NULL: jeder Lauf mit Status
  -- LAEUFT), in eigener Transaktion festgeschrieben. Der Lauf prueft ihn vor
  -- jedem Medium und endet dann mit ABGEBROCHEN; das Medium, das gerade
  -- laedt, wird noch fertig, und was geladen ist, kommt noch nach KA_MODERN.
  PROCEDURE abbrechen(p_lauf NUMBER DEFAULT NULL);

  -- Laedt einen Inhalt ohne Manifest - dieselben Schritte wie laden (KOPF ...
  -- SPEICHERN) in einem eigenen Lauf mit Quelle HINZUGEFUEGT. Die Art erkennt
  -- ORDX (sonst DOKUMENT); p_sammlung und p_ort sind Kuerzel. Liefert die
  -- Kennung (M<medium_id>); Herkunft HINZUGEFUEGT.
  FUNCTION hinzufuegen(p_inhalt       BLOB,
                       p_dateiname    VARCHAR2,
                       p_titel        VARCHAR2,
                       p_sammlung     VARCHAR2,
                       p_ort          VARCHAR2 DEFAULT NULL,
                       p_aufgenommen  DATE     DEFAULT NULL,
                       p_schlagworte  VARCHAR2 DEFAULT NULL,
                       p_beschreibung VARCHAR2 DEFAULT NULL,
                       p_tiefe        VARCHAR2 DEFAULT 'struktur') RETURN VARCHAR2;

  -- Entfernt ein hinzugefuegtes Medium mit Inhalt, relationaler Spur und
  -- seinen Ableitungen
  -- (Medien des Manifests: ORA-20806 - ein Lauf laedt sie neu)
  PROCEDURE entfernen(p_kennung VARCHAR2);

END ka_laden;
/

CREATE OR REPLACE PACKAGE BODY ka_laden AS

  c_dir CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';

  g_lauf       NUMBER;
  g_tiefe      VARCHAR2(10);
  g_version    VARCHAR2(20);
  g_manifest   CLOB;
  g_xml        CLOB;          -- XML der relationalen Spur, von ORDX wiederverwendet
  g_anzahl     PLS_INTEGER := 0;
  g_analysiert PLS_INTEGER := 0;
  g_warnung    PLS_INTEGER := 0;
  g_fehler     PLS_INTEGER := 0;
  g_dubletten  PLS_INTEGER := 0;
  g_22288      PLS_INTEGER := 0;
  -- ab 4d: Quelle des Laufs und medium_id beim Hinzufuegen (der Inhalt geht
  -- als IN-Parameter an medium: eine Zuweisung kopierte einen temporaeren LOB)
  g_quelle     VARCHAR2(12) := 'MANIFEST';
  g_neue_id    NUMBER;
  -- ab 5c: in diesem Lauf analysierte Medien (Kennung -> medium_id) fuer
  -- ABLEITEN, Zahl der Vorschaubilder und Demo-Ableitungen
  TYPE t_fertig IS TABLE OF NUMBER INDEX BY VARCHAR2(20);
  g_fertig     t_fertig;
  g_vorschau   PLS_INTEGER := 0;
  g_merkmale   PLS_INTEGER := 0;   -- ab 6b
  g_metadaten  PLS_INTEGER := 0;   -- ab 7b
  g_texte      PLS_INTEGER := 0;   -- ab 7c
  g_abgeleitet PLS_INTEGER := 0;
  g_modern     PLS_INTEGER := 0;   -- ab 8a

  -- Medien des Manifests ohne Pruefvarianten, in der Reihenfolge der Datei
  CURSOR c_medien(p_manifest CLOB, p_filter VARCHAR2) IS
    SELECT j.nr, j.kennung, j.art, j.datei, j.titel, j.beschreibung, j.sammlung, j.ort,
           j.aufgenommen_am, j.schlagworte, j.sha256
      FROM JSON_TABLE(p_manifest, '$.medien[*]'
             COLUMNS (nr             FOR ORDINALITY,
                      kennung        VARCHAR2(20)   PATH '$.id',
                      art            VARCHAR2(10)   PATH '$.art',
                      datei          VARCHAR2(400)  PATH '$.datei',
                      titel          VARCHAR2(200)  PATH '$.titel',
                      beschreibung   VARCHAR2(4000) PATH '$.beschreibung',
                      sammlung       VARCHAR2(30)   PATH '$.sammlung',
                      ort            VARCHAR2(30)   PATH '$.ort',
                      aufgenommen_am VARCHAR2(30)   PATH '$.aufgenommen_am',
                      schlagworte    VARCHAR2(4000) FORMAT JSON PATH '$.schlagworte',
                      variante       VARCHAR2(5)    PATH '$.variante',
                      sha256         VARCHAR2(64)   PATH '$.soll.sha256')) j
     WHERE NVL(j.variante, 'false') = 'false'
       AND (p_filter IS NULL OR j.kennung LIKE UPPER(p_filter))
     ORDER BY j.nr;

  TYPE t_medien IS TABLE OF c_medien%ROWTYPE;

  -- ------------------------------------------------------------- Hilfen

  -- auf p_bytes Byte kuerzen (Spalten sind in Byte bemessen)
  FUNCTION kurz(p_text VARCHAR2, p_bytes PLS_INTEGER DEFAULT 4000) RETURN VARCHAR2 IS
  BEGIN
    RETURN SUBSTRB(p_text, 1, p_bytes);
  END kurz;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  -- NULL-sicherer Vergleich
  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(a = b, FALSE) OR (a IS NULL AND b IS NULL);
  END gleich;

  -- Code fuer das Protokoll; ORA-22288 auch dann, wenn ORDX ihn einpackt
  FUNCTION code_von(p_code NUMBER, p_text VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF INSTR(p_text, 'ORA-22288') > 0 THEN
      RETURN 'ORA-22288';
    END IF;
    RETURN 'ORA-' || TO_CHAR(ABS(p_code), 'FM00000');
  END code_von;

  -- Wert aus einem ORDX-Ergebnis (JSON) als Text, NULL wenn er fehlt
  FUNCTION feld(p_ergebnis VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l JSON_OBJECT_T := JSON_OBJECT_T.parse(p_ergebnis);
  BEGIN
    IF NOT l.has(p_name) OR l.get(p_name).is_null() THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN l.get(p_name).is_string() THEN l.get_string(p_name)
                ELSE l.get(p_name).to_string() END;
  END feld;

  -- JSON-Array von Texten als kommagetrennte Liste
  FUNCTION liste(p_json VARCHAR2) RETURN VARCHAR2 IS
    l_arr  JSON_ARRAY_T;
    l_text VARCHAR2(32767);
  BEGIN
    IF p_json IS NULL THEN
      RETURN NULL;
    END IF;
    l_arr := JSON_ARRAY_T.parse(p_json);
    FOR i IN 0 .. l_arr.get_size() - 1 LOOP
      l_text := l_text || CASE WHEN i > 0 THEN ', ' END || l_arr.get_string(i);
    END LOOP;
    RETURN kurz(l_text, 1000);
  END liste;

  -- Warnungen (durch CHR(10) getrennt) in p_liste aufnehmen, ohne Doppelte
  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_neu VARCHAR2) IS
    l_rest VARCHAR2(32767) := p_neu;
    l_teil VARCHAR2(32767);
    l_pos  PLS_INTEGER;
  BEGIN
    WHILE l_rest IS NOT NULL LOOP
      l_pos := INSTR(l_rest, CHR(10));
      IF l_pos = 0 THEN
        l_teil := l_rest;
        l_rest := NULL;
      ELSE
        l_teil := SUBSTR(l_rest, 1, l_pos - 1);
        l_rest := SUBSTR(l_rest, l_pos + 1);
      END IF;
      IF l_teil IS NOT NULL
         AND INSTR(CHR(10) || p_liste || CHR(10), CHR(10) || l_teil || CHR(10)) = 0 THEN
        p_liste := kurz(p_liste || CASE WHEN p_liste IS NOT NULL THEN CHR(10) END || l_teil, 8000);
      END IF;
    END LOOP;
  END dazu;

  FUNCTION lesbar(p_liste VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    RETURN REPLACE(p_liste, CHR(10), '; ');
  END lesbar;

  -- Ergebnis von ORDX auswerten: Status, Fehler ("ORA-207xx: ORDX-nnnn: ..."),
  -- erster Code und die Warnungen (Code: Text, durch CHR(10) getrennt)
  PROCEDURE bewerten(p_ergebnis  VARCHAR2,
                     p_status    OUT VARCHAR2,
                     p_fehler    OUT VARCHAR2,
                     p_code      OUT VARCHAR2,
                     p_warnungen OUT VARCHAR2) IS
    l_json JSON_OBJECT_T := JSON_OBJECT_T.parse(p_ergebnis);
    l_bef  JSON_ARRAY_T;
    l_b    JSON_OBJECT_T;
    l_w    VARCHAR2(32767);
  BEGIN
    p_status := l_json.get_string('status');
    l_bef := l_json.get_array('befunde');
    IF l_bef IS NOT NULL THEN
      FOR i IN 0 .. l_bef.get_size() - 1 LOOP
        l_b := TREAT(l_bef.get(i) AS JSON_OBJECT_T);
        IF l_b.get_string('stufe') = 'WARNUNG' THEN
          dazu(l_w, l_b.get_string('code') || ': ' || l_b.get_string('text'));
          IF p_code IS NULL THEN
            p_code := l_b.get_string('code');
          END IF;
        END IF;
      END LOOP;
    END IF;
    p_warnungen := l_w;
    IF p_status = 'FEHLER' THEN
      p_code   := 'ORA-' || NVL(l_json.get_number('fehlernummer'), 20709);
      p_fehler := kurz(p_code || ': ' || NVL(l_json.get_string('fehlertext'), 'ORDX: unbekannter Fehler'),
                       2000);
    END IF;
  END bewerten;

  PROCEDURE frei_c(p_lob IN OUT NOCOPY CLOB) IS
  BEGIN
    IF p_lob IS NOT NULL AND DBMS_LOB.ISTEMPORARY(p_lob) = 1 THEN
      DBMS_LOB.FREETEMPORARY(p_lob);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      NULL;
  END frei_c;

  -- ------------------------------------------------- Protokoll und Lauf

  PROCEDURE schritt(p_kennung VARCHAR2,
                    p_medium  NUMBER,
                    p_schritt VARCHAR2,
                    p_status  VARCHAR2,
                    p_code    VARCHAR2,
                    p_meldung VARCHAR2,
                    p_t0      TIMESTAMP) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_code    VARCHAR2(20)   := kurz(p_code, 20);
    l_meldung VARCHAR2(4000) := kurz(p_meldung);
    l_ms      NUMBER;
  BEGIN
    IF p_t0 IS NOT NULL THEN
      l_ms := ms_seit(p_t0);
    END IF;
    IF l_code = 'ORA-22288' THEN
      g_22288 := g_22288 + 1;
    END IF;
    INSERT INTO ka_ladeprotokoll (protokoll_id, lauf_id, kennung, medium_id, schritt, status,
                                  code, meldung, dauer_ms)
    VALUES (ka_ladeprotokoll_seq.NEXTVAL, g_lauf, p_kennung, p_medium, p_schritt, p_status,
            l_code, l_meldung, l_ms);
    COMMIT;
  END schritt;

  -- Lebt die Sitzung eines Laufs noch? Die eigene Sitzung zaehlt nicht: sie
  -- laedt gerade nichts anderes. Ohne Antwort von DBMS_SESSION: nein.
  FUNCTION lebt(p_sitzung VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    IF p_sitzung IS NULL OR p_sitzung = DBMS_SESSION.UNIQUE_SESSION_ID THEN
      RETURN FALSE;
    END IF;
    RETURN DBMS_SESSION.IS_SESSION_ALIVE(p_sitzung);
  EXCEPTION
    WHEN OTHERS THEN
      RETURN FALSE;
  END lebt;

  PROCEDURE lauf_beginnen(p_filter VARCHAR2) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_filter  VARCHAR2(100) := kurz(p_filter, 100);
    l_version VARCHAR2(20);
  BEGIN
    -- ein Lauf zur Zeit: lebt die Sitzung eines LAEUFT-Laufs, startet keiner
    FOR r IN (SELECT lauf_id, sitzung FROM ka_ladelauf WHERE status = 'LAEUFT') LOOP
      IF lebt(r.sitzung) THEN
        ROLLBACK;
        RAISE_APPLICATION_ERROR(-20805, 'KA_LADEN: Lauf ' || r.lauf_id ||
                                        ' laeuft noch in einer anderen Sitzung - abwarten oder' ||
                                        ' ka_laden.abbrechen(' || r.lauf_id || ')');
      END IF;
    END LOOP;
    BEGIN
      l_version := kurz(ordx.ordx_info.version, 20);
    EXCEPTION
      WHEN OTHERS THEN
        l_version := NULL;
    END;
    -- Laeufe, deren Sitzung abbrach (ORA-03113), stehen noch auf LAEUFT
    UPDATE ka_ladelauf
       SET status     = 'ABGEBROCHEN',
           beendet_am = NVL(beendet_am, SYSTIMESTAMP),
           meldung    = 'Lauf ohne Abschluss: die Sitzung endete vorher'
     WHERE status = 'LAEUFT';
    g_lauf := ka_ladelauf_seq.NEXTVAL;
    INSERT INTO ka_ladelauf (lauf_id, filter, tiefe, ordx_version, quelle, sitzung)
    VALUES (g_lauf, l_filter, g_tiefe, l_version, g_quelle, DBMS_SESSION.UNIQUE_SESSION_ID);
    COMMIT;
  END lauf_beginnen;

  -- Zahl der Medien, die der Lauf laden will (nach dem Lesen des Manifests)
  PROCEDURE lauf_planen(p_geplant NUMBER) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE ka_ladelauf SET geplant = p_geplant WHERE lauf_id = g_lauf;
    COMMIT;
  END lauf_planen;

  -- Hat jemand ka_laden.abbrechen fuer diesen Lauf gerufen? (festgeschrieben
  -- in einer anderen Sitzung, deshalb hier sichtbar)
  FUNCTION abbruch_gewuenscht RETURN BOOLEAN IS
    l_am TIMESTAMP;
  BEGIN
    SELECT abbruch_am INTO l_am FROM ka_ladelauf WHERE lauf_id = g_lauf;
    RETURN l_am IS NOT NULL;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN FALSE;
  END abbruch_gewuenscht;

  PROCEDURE lauf_beenden(p_status VARCHAR2, p_meldung VARCHAR2, p_t0 TIMESTAMP) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
    l_meldung VARCHAR2(4000) := kurz(p_meldung);
    l_ms      NUMBER         := ms_seit(p_t0);
    l_version VARCHAR2(20)   := kurz(g_version, 20);
  BEGIN
    UPDATE ka_ladelauf
       SET beendet_am       = SYSTIMESTAMP,
           dauer_ms         = l_ms,
           status           = p_status,
           manifest_version = l_version,
           anzahl           = g_anzahl,
           analysiert       = g_analysiert,
           mit_warnung      = g_warnung,
           fehler           = g_fehler,
           dubletten        = g_dubletten,
           meldung          = l_meldung
     WHERE lauf_id = g_lauf;
    COMMIT;
  END lauf_beenden;

  PROCEDURE ausgabe(p_kennung VARCHAR2, p_art VARCHAR2, p_status VARCHAR2, p_format VARCHAR2,
                    p_bytes NUMBER, p_t0 TIMESTAMP, p_meldung VARCHAR2) IS
  BEGIN
    -- Kennung mit 9 Stellen: M<medium_id> braucht mehr Platz als B01
    DBMS_OUTPUT.PUT_LINE(RPAD(NVL(p_kennung, '-'), 9) || RPAD(NVL(p_art, '-'), 9) ||
                         RPAD(NVL(p_status, '-'), 11) || RPAD(NVL(p_format, '-'), 6) ||
                         LPAD(NVL(TO_CHAR(p_bytes), '-'), 9) || LPAD(ms_seit(p_t0), 7) || ' ms  ' ||
                         SUBSTR(lesbar(p_meldung), 1, 150));
  END ausgabe;

  -- ------------------------------------------------- Manifest, Stammdaten

  PROCEDURE manifest_laden IS
    l_datei BFILE   := BFILENAME(c_dir, 'manifest.json');
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
  BEGIN
    frei_c(g_manifest);
    g_manifest := NULL;
    DBMS_LOB.CREATETEMPORARY(g_manifest, TRUE, DBMS_LOB.SESSION);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(g_manifest, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  EXCEPTION
    WHEN OTHERS THEN
      IF DBMS_LOB.FILEISOPEN(l_datei) = 1 THEN
        DBMS_LOB.FILECLOSE(l_datei);
      END IF;
      RAISE;
  END manifest_laden;

  -- Sammlungen und Orte aus dem Manifest (MERGE ueber das Kuerzel)
  PROCEDURE stammdaten IS
    l_t0 TIMESTAMP := SYSTIMESTAMP;
    l_s  PLS_INTEGER;
    l_o  PLS_INTEGER;
  BEGIN
    MERGE INTO ka_sammlung z
    USING (SELECT j.kuerzel, j.name, j.beschreibung, j.farbe, j.reihenfolge
             FROM JSON_TABLE(g_manifest, '$.sammlungen[*]'
                    COLUMNS (kuerzel      VARCHAR2(30)   PATH '$.kuerzel',
                             name         VARCHAR2(100)  PATH '$.name',
                             beschreibung VARCHAR2(4000) PATH '$.beschreibung',
                             farbe        VARCHAR2(7)    PATH '$.farbe',
                             reihenfolge  NUMBER         PATH '$.reihenfolge')) j) q
       ON (z.kuerzel = q.kuerzel)
     WHEN MATCHED THEN
       UPDATE SET z.name         = q.name,
                  z.beschreibung = q.beschreibung,
                  z.farbe        = q.farbe,
                  z.reihenfolge  = NVL(q.reihenfolge, 0)
     WHEN NOT MATCHED THEN
       INSERT (kuerzel, name, beschreibung, farbe, reihenfolge)
       VALUES (q.kuerzel, q.name, q.beschreibung, q.farbe, NVL(q.reihenfolge, 0));
    l_s := SQL%ROWCOUNT;

    MERGE INTO ka_ort z
    USING (SELECT j.kuerzel, j.name, j.region, j.gemeinde, j.breite, j.laenge
             FROM JSON_TABLE(g_manifest, '$.orte[*]'
                    COLUMNS (kuerzel  VARCHAR2(30)  PATH '$.kuerzel',
                             name     VARCHAR2(200) PATH '$.name',
                             region   VARCHAR2(100) PATH '$.region',
                             gemeinde VARCHAR2(100) PATH '$.gemeinde',
                             breite   NUMBER        PATH '$.breite',
                             laenge   NUMBER        PATH '$.laenge')) j) q
       ON (z.kuerzel = q.kuerzel)
     WHEN MATCHED THEN
       UPDATE SET z.name      = q.name,
                  z.region    = q.region,
                  z.gemeinde  = q.gemeinde,
                  z.geometrie = MDSYS.SDO_GEOMETRY(2001, 8307,
                                  MDSYS.SDO_POINT_TYPE(q.laenge, q.breite, NULL), NULL, NULL)
     WHEN NOT MATCHED THEN
       INSERT (kuerzel, name, region, gemeinde, geometrie)
       VALUES (q.kuerzel, q.name, q.region, q.gemeinde,
               MDSYS.SDO_GEOMETRY(2001, 8307,
                 MDSYS.SDO_POINT_TYPE(q.laenge, q.breite, NULL), NULL, NULL));
    l_o := SQL%ROWCOUNT;
    COMMIT;
    schritt(NULL, NULL, 'STAMMDATEN', 'OK', NULL,
            l_s || ' Sammlungen, ' || l_o || ' Orte aus dem Manifest ' || g_version, l_t0);
  END stammdaten;

  FUNCTION sammlung_von(p_kuerzel VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    SELECT sammlung_id INTO l_id FROM ka_sammlung WHERE kuerzel = p_kuerzel;
    RETURN l_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20802, 'KA_LADEN: Sammlung ' || NVL(p_kuerzel, '(leer)') ||
                                      ' steht nicht in KA_SAMMLUNG');
  END sammlung_von;

  FUNCTION ort_von(p_kuerzel VARCHAR2) RETURN NUMBER IS
    l_id NUMBER;
  BEGIN
    IF p_kuerzel IS NULL THEN
      RETURN NULL;
    END IF;
    SELECT ort_id INTO l_id FROM ka_ort WHERE kuerzel = p_kuerzel;
    RETURN l_id;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RAISE_APPLICATION_ERROR(-20803, 'KA_LADEN: Ort ' || p_kuerzel || ' steht nicht in KA_ORT');
  END ort_von;

  -- ------------------------------------------------------- ein Medium
  -- Muster von Oracle Multimedia: Zeile mit EMPTY_BLOB() anlegen, den LOB mit
  -- SELECT ... FOR UPDATE holen, die Datei hineinladen, das Objekt lesen,
  -- set_properties, UPDATE. Der Inhalt liegt so nie in einem temporaeren
  -- LOB, und KA_LADEN gibt keinen LOB eines Objekts von Hand frei (Stand 4b,
  -- nach dem Abbruch ORA-07445 [kkxlln] im ersten Lauf).

  PROCEDURE medium(p c_medien%ROWTYPE, p_inhalt BLOB DEFAULT NULL) IS
    l_tm         TIMESTAMP := SYSTIMESTAMP;
    l_t0         TIMESTAMP;
    l_id         NUMBER;
    l_neu        BOOLEAN := TRUE;
    l_sammlung   NUMBER;
    l_ort        NUMBER;
    l_aufgenommen DATE;
    l_schlagworte VARCHAR2(1000);
    l_lob        BLOB;
    l_typ        VARCHAR2(10);
    l_ort_dir    VARCHAR2(30);
    l_bild       ORDSYS.ORDImage;
    l_audio      ORDSYS.ORDAudio;
    l_video      ORDSYS.ORDVideo;
    l_doc        ORDSYS.ORDDoc;
    l_standbild  ORDSYS.ORDImage;
    l_jpg        BLOB;
    l_geladen    BOOLEAN := FALSE;
    l_status     VARCHAR2(12) := 'NEU';
    l_fehler     VARCHAR2(2000);
    l_warn       VARCHAR2(32767);   -- Warnungen des Mediums, CHR(10)-getrennt
    l_sha        VARCHAR2(64);
    l_bytes      NUMBER;
    l_dublette   NUMBER;
    l_original   VARCHAR2(20);
    l_erg        VARCHAR2(32767);
    l_st         VARCHAR2(10);
    l_f          VARCHAR2(2000);
    l_c          VARCHAR2(40);
    l_w          VARCHAR2(32767);
    l_mime       VARCHAR2(4000);
    l_fmt        VARCHAR2(4000);
    l_text       VARCHAR2(32767);
    l_meldung    VARCHAR2(32767);
    l_meld       VARCHAR2(4000);
    -- relationale Spur
    r_xml_len    NUMBER := 0;
    r_mime       VARCHAR2(4000);
    r_fmt        VARCHAR2(4000);
    r_cf         VARCHAR2(4000);
    r_comp       VARCHAR2(4000);
    r_enc        VARCHAR2(4000);
    r_ct         VARCHAR2(4000);
    r_breite     NUMBER;
    r_hoehe      NUMBER;
    r_dauer      NUMBER;
    r_len        NUMBER;
    r_ch         NUMBER;
    r_rate       NUMBER;
    r_size       NUMBER;
    r_res        NUMBER;
    r_frate      NUMBER;
    r_nfr        NUMBER;
    r_ncol       NUMBER;
    r_brate      NUMBER;
    r_fehler     VARCHAR2(2000);

    -- Kopfsatz schreiben; ein vorhandenes Medium verliert Detailzeile und KA_ROH
    PROCEDURE kopf_schreiben(p_status VARCHAR2, p_meldung VARCHAR2, p_dublette NUMBER) IS
      l_m VARCHAR2(4000) := kurz(p_meldung);
    BEGIN
      IF l_neu THEN
        INSERT INTO ka_medium (medium_id, kennung, art, titel, beschreibung, sammlung_id, ort_id,
                               aufgenommen_am, dateiname, schlagworte, pruefsumme, dublette_von,
                               status, meldung, herkunft)
        VALUES (l_id, p.kennung, p.art, p.titel, p.beschreibung, l_sammlung, l_ort,
                l_aufgenommen, p.datei, l_schlagworte, l_sha, p_dublette,
                p_status, l_m, g_quelle);
      ELSE
        -- Vorschau und Standbild behalten ihre Zeile in KA_ABLEITUNG (eigene
        -- Ableitungen koennen daran haengen), gelten bis zum Schritt VORSCHAU
        -- aber als leer
        ka_ableiten.lader_leeren(l_id);
        ka_meta.leeren(l_id);   -- ab 7b; eine bearbeitete Fassung des XMP bleibt
        ka_volltext.leeren(l_id);   -- ab 7c
        DELETE FROM ka_merkmal  WHERE medium_id = l_id;
        DELETE FROM ka_roh      WHERE medium_id = l_id;
        DELETE FROM ka_bild     WHERE medium_id = l_id;
        DELETE FROM ka_audio    WHERE medium_id = l_id;
        DELETE FROM ka_video    WHERE medium_id = l_id;
        DELETE FROM ka_dokument WHERE medium_id = l_id;
        UPDATE ka_medium
           SET art            = p.art,
               titel          = p.titel,
               beschreibung   = p.beschreibung,
               sammlung_id    = l_sammlung,
               ort_id         = l_ort,
               aufgenommen_am = l_aufgenommen,
               dateiname      = p.datei,
               schlagworte    = l_schlagworte,
               pruefsumme     = l_sha,
               dublette_von   = p_dublette,
               status         = p_status,
               meldung        = l_m
         WHERE medium_id = l_id;
      END IF;
    END kopf_schreiben;

    -- nach einem Abbruch: zurueckrollen, Kopfsatz mit FEHLER ohne Inhalt sichern
    PROCEDURE notfall(p_meldung VARCHAR2) IS
    BEGIN
      ROLLBACK;
      l_status   := 'FEHLER';
      l_dublette := NULL;
      l_geladen  := FALSE;
      l_meldung  := kurz(p_meldung, 4000);
      BEGIN
        kopf_schreiben('FEHLER', l_meldung, NULL);
        ka_ableiten.lader_aufraeumen(l_id);
        COMMIT;
      EXCEPTION
        WHEN OTHERS THEN
          ROLLBACK;
          l_meldung := kurz(l_meldung || '; auch der Kopfsatz fehlt: ' || SQLERRM, 4000);
      END;
    END notfall;

  BEGIN
    g_anzahl := g_anzahl + 1;

    -- ================================================================ KOPF
    l_t0 := SYSTIMESTAMP;
    BEGIN
      IF p.art IS NULL OR p.art NOT IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT') THEN
        RAISE_APPLICATION_ERROR(-20801, 'KA_LADEN: Art ' || NVL(p.art, '(leer)') ||
                                        ' gibt es nicht (BILD, AUDIO, VIDEO, DOKUMENT)');
      END IF;
      l_sammlung    := sammlung_von(p.sammlung);
      l_ort         := ort_von(p.ort);
      -- Manifest: JSON-Array; hinzugefuegt: schon kommagetrennt
      l_schlagworte := CASE WHEN g_quelle = 'MANIFEST' THEN liste(p.schlagworte)
                            ELSE kurz(p.schlagworte, 1000) END;
      BEGIN
        l_aufgenommen := TO_DATE(SUBSTR(p.aufgenommen_am, 1, 19), 'YYYY-MM-DD"T"HH24:MI:SS');
      EXCEPTION
        WHEN OTHERS THEN
          l_aufgenommen := NULL;
          dazu(l_warn, 'aufgenommen_am nicht lesbar: ' || p.aufgenommen_am);
      END;
      BEGIN
        SELECT medium_id INTO l_id FROM ka_medium WHERE kennung = p.kennung;
        l_neu := FALSE;
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          -- IF statt NVL: NVL wertet beide Seiten aus und zoege auch beim
          -- Hinzufuegen eine zweite ID
          IF g_neue_id IS NOT NULL THEN
            l_id := g_neue_id;
          ELSE
            l_id := ka_medium_seq.NEXTVAL;
          END IF;
      END;
      schritt(p.kennung, l_id, 'KOPF', 'OK', NULL,
              CASE WHEN g_quelle = 'HINZUGEFUEGT' THEN 'hinzugefuegt'
                   WHEN l_neu THEN 'neu' ELSE 'ersetzt' END || ', medium_id ' || l_id ||
              ', Sammlung ' || p.sammlung || ', Ort ' || NVL(p.ort, '-'), l_t0);
    EXCEPTION
      WHEN OTHERS THEN
        l_meldung := SQLERRM;
        l_c       := code_von(SQLCODE, l_meldung);
        schritt(p.kennung, l_id, 'KOPF', 'FEHLER', l_c, l_meldung, l_t0);
        g_fehler := g_fehler + 1;
        ausgabe(p.kennung, p.art, 'FEHLER', NULL, NULL, l_tm, l_meldung);
        RETURN;
    END;

    -- =============================================================== LADEN
    -- Kopfsatz (NEU) und Detailzeile mit leerem localData anlegen, die Datei
    -- in den LOB der Zeile laden, dann das Objekt frisch lesen. Hinzugefuegt
    -- (ab 4d): Quelle ohne Typ und Ort, srcName = Dateiname, Inhalt p_inhalt
    l_t0 := SYSTIMESTAMP;
    BEGIN
      kopf_schreiben('NEU', NULL, NULL);
      IF g_quelle = 'MANIFEST' THEN
        l_typ := 'FILE';
        l_ort_dir := c_dir;
      ELSE
        l_typ := NULL;
        l_ort_dir := NULL;
      END IF;
      CASE p.art
        WHEN 'BILD' THEN
          INSERT INTO ka_bild (medium_id, bild)
          VALUES (l_id, ORDSYS.ORDImage(ORDSYS.ORDSource(EMPTY_BLOB(), l_typ, l_ort_dir, p.datei, SYSDATE, 1),
                                        NULL, NULL, NULL, NULL, NULL, NULL, NULL));
          SELECT b.bild.source.localData INTO l_lob
            FROM ka_bild b WHERE b.medium_id = l_id FOR UPDATE;
        WHEN 'AUDIO' THEN
          INSERT INTO ka_audio (medium_id, audio)
          VALUES (l_id, ORDSYS.ORDAudio(NULL,
                                        ORDSYS.ORDSource(EMPTY_BLOB(), l_typ, l_ort_dir, p.datei, SYSDATE, 1),
                                        NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL, NULL));
          SELECT a.audio.source.localData INTO l_lob
            FROM ka_audio a WHERE a.medium_id = l_id FOR UPDATE;
        WHEN 'VIDEO' THEN
          INSERT INTO ka_video (medium_id, video)
          VALUES (l_id, ORDSYS.ORDVideo(NULL,
                                        ORDSYS.ORDSource(EMPTY_BLOB(), l_typ, l_ort_dir, p.datei, SYSDATE, 1),
                                        NULL, NULL, NULL, NULL, NULL, NULL, NULL,
                                        NULL, NULL, NULL, NULL, NULL));
          SELECT v.video.source.localData INTO l_lob
            FROM ka_video v WHERE v.medium_id = l_id FOR UPDATE;
        ELSE
          INSERT INTO ka_dokument (medium_id, dokument)
          VALUES (l_id, ORDSYS.ORDDoc(ORDSYS.ORDSource(EMPTY_BLOB(), l_typ, l_ort_dir, p.datei, SYSDATE, 1),
                                      NULL, NULL, NULL, NULL));
          SELECT d.dokument.source.localData INTO l_lob
            FROM ka_dokument d WHERE d.medium_id = l_id FOR UPDATE;
      END CASE;

      IF g_quelle = 'MANIFEST' THEN
        ordx.ordx_source.import_from(l_lob, 'FILE', c_dir, p.datei);
      ELSIF NVL(DBMS_LOB.GETLENGTH(p_inhalt), 0) > 0 THEN
        DBMS_LOB.COPY(l_lob, p_inhalt, DBMS_LOB.GETLENGTH(p_inhalt));
      END IF;
      l_bytes := DBMS_LOB.GETLENGTH(l_lob);

      CASE p.art
        WHEN 'BILD' THEN
          SELECT b.bild INTO l_bild FROM ka_bild b WHERE b.medium_id = l_id FOR UPDATE;
        WHEN 'AUDIO' THEN
          SELECT a.audio INTO l_audio FROM ka_audio a WHERE a.medium_id = l_id FOR UPDATE;
        WHEN 'VIDEO' THEN
          SELECT v.video INTO l_video FROM ka_video v WHERE v.medium_id = l_id FOR UPDATE;
        ELSE
          SELECT d.dokument INTO l_doc FROM ka_dokument d WHERE d.medium_id = l_id FOR UPDATE;
      END CASE;
      l_geladen := TRUE;
      l_status  := 'GELADEN';
      schritt(p.kennung, l_id, 'LADEN', 'OK', NULL,
              l_bytes || ' Byte ' ||
              CASE WHEN g_quelle = 'MANIFEST' THEN 'aus ' || c_dir || '/' || p.datei
                   ELSE 'hochgeladen (' || p.datei || ')' END, l_t0);
    EXCEPTION
      WHEN OTHERS THEN
        l_meldung := SQLERRM;
        l_c       := code_von(SQLCODE, l_meldung);
        l_status  := 'FEHLER';
        l_fehler  := kurz(l_meldung, 2000);
        schritt(p.kennung, l_id, 'LADEN', 'FEHLER', l_c, l_meldung, l_t0);
        -- Detailzeile ohne Inhalt wieder entfernen; der Kopfsatz bleibt
        BEGIN
          DELETE FROM ka_bild     WHERE medium_id = l_id;
          DELETE FROM ka_audio    WHERE medium_id = l_id;
          DELETE FROM ka_video    WHERE medium_id = l_id;
          DELETE FROM ka_dokument WHERE medium_id = l_id;
        EXCEPTION
          WHEN OTHERS THEN
            NULL;
        END;
    END;

    -- ========================================================== PRUEFSUMME
    IF l_geladen THEN
      l_t0 := SYSTIMESTAMP;
      l_w  := NULL;
      l_c  := NULL;
      BEGIN
        l_sha := CASE p.art
                   WHEN 'BILD'  THEN ordx.ordx_source.pruefsumme(l_bild.source)
                   WHEN 'AUDIO' THEN ordx.ordx_source.pruefsumme(l_audio.source)
                   WHEN 'VIDEO' THEN ordx.ordx_source.pruefsumme(l_video.source)
                   ELSE ordx.ordx_source.pruefsumme(l_doc.source)
                 END;
        IF p.sha256 IS NOT NULL AND LOWER(p.sha256) <> l_sha THEN
          l_c := 'MANIFEST';
          dazu(l_w, 'Datei weicht vom Manifest ab: SHA-256 ' || SUBSTR(l_sha, 1, 12) ||
                    '..., im Manifest ' || SUBSTR(LOWER(p.sha256), 1, 12) || '...');
        END IF;
        BEGIN
          SELECT medium_id, kennung
            INTO l_dublette, l_original
            FROM (SELECT medium_id, kennung
                    FROM ka_medium
                   WHERE pruefsumme = l_sha
                     AND medium_id < l_id
                   ORDER BY medium_id)
           WHERE ROWNUM = 1;
          l_c := NVL(l_c, 'DUBLETTE');
          dazu(l_w, 'Dublette von ' || l_original);
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            l_dublette := NULL;
        END;
        dazu(l_warn, l_w);
        schritt(p.kennung, l_id, 'PRUEFSUMME', CASE WHEN l_w IS NULL THEN 'OK' ELSE 'WARNUNG' END, l_c,
                'SHA-256 ' || l_sha || CASE WHEN l_w IS NOT NULL THEN ' - ' || lesbar(l_w) END, l_t0);
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'Pruefsumme nicht berechnet: ' || l_meldung);
          schritt(p.kennung, l_id, 'PRUEFSUMME', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- ============================================================= ANALYSE
    -- set_properties auf dem Objekt mit dem LOB der Tabelle, dann UPDATE
    -- (comments legt ORDX als temporaeren CLOB an; das UPDATE uebernimmt ihn)
    IF l_geladen THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        CASE p.art
          WHEN 'BILD' THEN
            ordx.ordx_image.set_properties(l_bild, l_erg);
            UPDATE ka_bild SET bild = l_bild WHERE medium_id = l_id;
          WHEN 'AUDIO' THEN
            ordx.ordx_audio.set_properties(l_audio, TRUE, l_erg);
            UPDATE ka_audio SET audio = l_audio WHERE medium_id = l_id;
          WHEN 'VIDEO' THEN
            ordx.ordx_video.set_properties(l_video, TRUE, l_erg);
            UPDATE ka_video SET video = l_video WHERE medium_id = l_id;
          ELSE
            ordx.ordx_doc.set_properties(l_doc, TRUE, l_erg);
            UPDATE ka_dokument SET dokument = l_doc WHERE medium_id = l_id;
        END CASE;
        bewerten(l_erg, l_st, l_f, l_c, l_w);
        dazu(l_warn, l_w);
        IF l_st = 'FEHLER' THEN
          l_status := 'FEHLER';
          l_fehler := l_f;
          schritt(p.kennung, l_id, 'ANALYSE', 'FEHLER', l_c, l_f, l_t0);
        ELSE
          l_status := 'ANALYSIERT';
          l_text := feld(l_erg, 'format') || ' ' || feld(l_erg, 'mime') ||
                    CASE WHEN feld(l_erg, 'breite') IS NOT NULL
                         THEN ' ' || feld(l_erg, 'breite') || 'x' || feld(l_erg, 'hoehe') END;
          schritt(p.kennung, l_id, 'ANALYSE', CASE WHEN l_w IS NULL THEN 'OK' ELSE 'WARNUNG' END, l_c,
                  l_text || CASE WHEN l_w IS NOT NULL THEN ' - ' || lesbar(l_w) END, l_t0);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'Analyse abgebrochen: ' || l_meldung);
          schritt(p.kennung, l_id, 'ANALYSE', 'FEHLER', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- ================================================================ VOLL
    IF l_geladen AND g_tiefe = 'VOLL' AND l_status = 'ANALYSIERT' THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        l_erg := CASE p.art
                   WHEN 'BILD'  THEN ordx.ordx_image.pruefen(l_bild)
                   WHEN 'AUDIO' THEN ordx.ordx_audio.pruefen(l_audio)
                   WHEN 'VIDEO' THEN ordx.ordx_video.pruefen(l_video)
                   ELSE ordx.ordx_doc.pruefen(l_doc)
                 END;
        bewerten(l_erg, l_st, l_f, l_c, l_w);
        dazu(l_warn, l_w);
        IF l_st = 'FEHLER' THEN
          l_status := 'FEHLER';
          l_fehler := l_f;
          schritt(p.kennung, l_id, 'VOLL', 'FEHLER', l_c, l_f, l_t0);
        ELSE
          l_text := NVL(feld(l_erg, 'pixel_sha256'), feld(l_erg, 'ton_sha256'));
          schritt(p.kennung, l_id, 'VOLL', CASE WHEN l_w IS NULL THEN 'OK' ELSE 'WARNUNG' END, l_c,
                  'dekodiert' ||
                  CASE WHEN l_text IS NOT NULL THEN ', Pruefsumme ' || SUBSTR(l_text, 1, 16) || '...' END ||
                  CASE WHEN l_w IS NOT NULL THEN ' - ' || lesbar(l_w) END, l_t0);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'volle Pruefung abgebrochen: ' || l_meldung);
          schritt(p.kennung, l_id, 'VOLL', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- =========================================================== STANDBILD
    IF l_geladen AND p.art = 'VIDEO' AND l_status = 'ANALYSIERT' THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        l_jpg := ordx.ordx_video.einzelbild(l_video, 1, l_erg);
        IF l_jpg IS NULL OR ordx.ordx_fehler.status(l_erg) = 'FEHLER' THEN
          bewerten(l_erg, l_st, l_f, l_c, l_w);
          dazu(l_warn, 'kein Standbild: ' || NVL(l_f, 'Einzelbild 1 fehlt'));
          schritt(p.kennung, l_id, 'STANDBILD', 'WARNUNG', l_c, NVL(l_f, 'Einzelbild 1 fehlt'), l_t0);
        ELSE
          l_standbild := ordx.ordx_image.aus_blob(l_jpg, NULL, FALSE);
          ordx.ordx_image.set_properties(l_standbild, l_erg);
          bewerten(l_erg, l_st, l_f, l_c, l_w);
          IF l_st = 'FEHLER' THEN
            l_standbild := NULL;
            dazu(l_warn, 'kein Standbild: ' || l_f);
            schritt(p.kennung, l_id, 'STANDBILD', 'WARNUNG', l_c, l_f, l_t0);
          ELSE
            UPDATE ka_video SET standbild = l_standbild WHERE medium_id = l_id;
            schritt(p.kennung, l_id, 'STANDBILD', 'OK', NULL,
                    'Bild 1: ' || l_standbild.fileFormat || ' ' || l_standbild.width || 'x' ||
                    l_standbild.height || ', ' || l_standbild.contentLength || ' Byte', l_t0);
          END IF;
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'kein Standbild: ' || l_meldung);
          schritt(p.kennung, l_id, 'STANDBILD', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- ============================================================ VORSCHAU
    -- ab 5c: rechnet KA_ABLEITEN aus dem Original bzw. dem Standbild, in der
    -- Transaktion dieses Mediums. Ohne Standbild (schon gewarnt) entfaellt es
    IF l_geladen AND l_status = 'ANALYSIERT'
       AND (p.art = 'BILD' OR (p.art = 'VIDEO' AND l_standbild IS NOT NULL)) THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        ka_ableiten.vorschau_anlegen(l_id, l_sha, l_text);
        g_vorschau := g_vorschau + 1;
        schritt(p.kennung, l_id, 'VORSCHAU', 'OK', NULL, l_text, l_t0);
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'keine Vorschau: ' || l_meldung);
          schritt(p.kennung, l_id, 'VORSCHAU', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- ============================================================ MERKMALE
    -- ab 6b: rechnet KA_AEHNLICH aus demselben Bild, in der Transaktion dieses
    -- Mediums
    IF l_geladen AND l_status = 'ANALYSIERT'
       AND (p.art = 'BILD' OR (p.art = 'VIDEO' AND l_standbild IS NOT NULL)) THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        ka_aehnlich.merkmale_anlegen(l_id, l_sha, l_text);
        g_merkmale := g_merkmale + 1;
        schritt(p.kennung, l_id, 'MERKMALE', 'OK', NULL, l_text, l_t0);
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'keine Merkmale: ' || l_meldung);
          schritt(p.kennung, l_id, 'MERKMALE', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- =========================================================== METADATEN
    -- ab 7b: KA_META legt die Metadaten ab, KA_RAUM rechnet Position und Spur
    -- - bei jedem Medium mit Inhalt, in der Transaktion dieses Mediums. Was
    -- dabei nicht abgelegt werden konnte, ist eine Warnung des Schritts; die
    -- Meldung des Mediums bleibt davon frei
    IF l_geladen THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        ka_meta.anlegen(l_id, l_sha, l_text, l_w);
        g_metadaten := g_metadaten + 1;
        IF l_w IS NULL THEN
          schritt(p.kennung, l_id, 'METADATEN', 'OK', NULL, l_text, l_t0);
        ELSE
          schritt(p.kennung, l_id, 'METADATEN', 'WARNUNG', NULL, kurz(l_w || ' - ' || l_text), l_t0);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          schritt(p.kennung, l_id, 'METADATEN', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- ================================================================ TEXT
    -- ab 7c: KA_VOLLTEXT legt Text und Sprache eines Dokuments ab, in der
    -- Transaktion dieses Mediums. Was dabei nicht ging, ist eine Warnung des
    -- Schritts; die Meldung des Mediums bleibt davon frei
    IF l_geladen AND p.art = 'DOKUMENT' THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        ka_volltext.anlegen(l_id, l_sha, l_text, l_w);
        g_texte := g_texte + 1;
        IF l_w IS NULL THEN
          schritt(p.kennung, l_id, 'TEXT', 'OK', NULL, l_text, l_t0);
        ELSE
          schritt(p.kennung, l_id, 'TEXT', 'WARNUNG', NULL, kurz(l_w || ' - ' || l_text), l_t0);
        END IF;
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          schritt(p.kennung, l_id, 'TEXT', 'WARNUNG', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- Kenndaten der Objektspur (fuer ROH und die Ausgabe)
    IF l_geladen THEN
      l_mime := CASE p.art WHEN 'BILD'  THEN l_bild.mimeType  WHEN 'AUDIO' THEN l_audio.mimeType
                           WHEN 'VIDEO' THEN l_video.mimeType ELSE l_doc.mimeType END;
      l_fmt  := CASE p.art WHEN 'BILD'  THEN l_bild.fileFormat WHEN 'AUDIO' THEN l_audio.format
                           WHEN 'VIDEO' THEN l_video.format    ELSE l_doc.format END;
    END IF;

    -- ================================================================= ROH
    -- get_properties auf dem LOB der Tabelle; das XML schreibt ORDX in den
    -- wiederverwendeten CLOB g_xml, XMLTYPE entsteht erst im INSERT
    IF l_geladen THEN
      l_t0 := SYSTIMESTAMP;
      BEGIN
        r_fmt := NULL;
        CASE p.art
          WHEN 'BILD' THEN
            ordx.ordx_image.get_properties(l_bild.source.localData, g_xml, r_mime, r_breite, r_hoehe,
                                           r_fmt, r_cf, r_comp, r_len);
          WHEN 'AUDIO' THEN
            ordx.ordx_audio.get_properties(l_audio.source.localData, g_xml, r_mime, r_fmt, r_enc,
                                           r_ch, r_rate, r_size, r_ct, r_dauer);
          WHEN 'VIDEO' THEN
            ordx.ordx_video.get_properties(l_video.source.localData, g_xml, r_mime, r_fmt, r_breite,
                                           r_hoehe, r_res, r_frate, r_dauer, r_nfr, r_ct, r_ncol,
                                           r_brate);
          ELSE
            ordx.ordx_doc.get_properties(l_doc.source.localData, g_xml, r_mime, r_fmt, r_len);
        END CASE;
        r_xml_len := NVL(DBMS_LOB.GETLENGTH(g_xml), 0);
      EXCEPTION
        WHEN OTHERS THEN
          r_fehler  := kurz(SQLERRM, 2000);
          r_xml_len := 0;
          r_mime    := NULL;
          r_fmt     := NULL;
          r_breite  := NULL;
          r_hoehe   := NULL;
          r_dauer   := NULL;
      END;
      BEGIN
        CASE p.art
          WHEN 'BILD' THEN
            INSERT INTO ka_roh (medium_id, art, inhalt, eigenschaften, mime_type, format, breite, hoehe,
                                dauer, bytes, fehler)
            SELECT l_id, p.art, b.bild.source.localData,
                   CASE WHEN r_xml_len > 0 THEN XMLTYPE(g_xml) END,
                   r_mime, r_fmt, r_breite, r_hoehe, r_dauer, l_bytes, r_fehler
              FROM ka_bild b WHERE b.medium_id = l_id;
          WHEN 'AUDIO' THEN
            INSERT INTO ka_roh (medium_id, art, inhalt, eigenschaften, mime_type, format, breite, hoehe,
                                dauer, bytes, fehler)
            SELECT l_id, p.art, a.audio.source.localData,
                   CASE WHEN r_xml_len > 0 THEN XMLTYPE(g_xml) END,
                   r_mime, r_fmt, r_breite, r_hoehe, r_dauer, l_bytes, r_fehler
              FROM ka_audio a WHERE a.medium_id = l_id;
          WHEN 'VIDEO' THEN
            INSERT INTO ka_roh (medium_id, art, inhalt, eigenschaften, mime_type, format, breite, hoehe,
                                dauer, bytes, fehler)
            SELECT l_id, p.art, v.video.source.localData,
                   CASE WHEN r_xml_len > 0 THEN XMLTYPE(g_xml) END,
                   r_mime, r_fmt, r_breite, r_hoehe, r_dauer, l_bytes, r_fehler
              FROM ka_video v WHERE v.medium_id = l_id;
          ELSE
            INSERT INTO ka_roh (medium_id, art, inhalt, eigenschaften, mime_type, format, breite, hoehe,
                                dauer, bytes, fehler)
            SELECT l_id, p.art, d.dokument.source.localData,
                   CASE WHEN r_xml_len > 0 THEN XMLTYPE(g_xml) END,
                   r_mime, r_fmt, r_breite, r_hoehe, r_dauer, l_bytes, r_fehler
              FROM ka_dokument d WHERE d.medium_id = l_id;
        END CASE;
        -- Vergleich mit der Objektspur; die relationale Schnittstelle kennt
        -- keinen Dateinamen, Unterschiede ueber die Endung sind moeglich
        l_text := NULL;
        IF l_status = 'FEHLER' THEN
          IF r_fehler IS NULL THEN
            l_text := 'relational ohne Fehler (' || NVL(r_fmt, '-') || ' ' || NVL(r_mime, '-') ||
                      '), Objekt ' || SUBSTR(l_fehler, 1, 9);
          ELSIF SUBSTR(r_fehler, 1, 9) <> SUBSTR(l_fehler, 1, 9) THEN
            l_text := 'relational ' || SUBSTR(r_fehler, 1, 9) || ', Objekt ' || SUBSTR(l_fehler, 1, 9);
          END IF;
        ELSIF r_fehler IS NOT NULL THEN
          l_text := 'relational ' || r_fehler || ', Objekt ' || l_status;
        ELSIF NOT gleich(r_fmt, l_fmt) OR NOT gleich(r_mime, l_mime) THEN
          l_text := 'relational ' || NVL(r_fmt, '-') || ' ' || NVL(r_mime, '-') ||
                    ', Objekt ' || NVL(l_fmt, '-') || ' ' || NVL(l_mime, '-');
        END IF;
        schritt(p.kennung, l_id, 'ROH', CASE WHEN l_text IS NULL THEN 'OK' ELSE 'WARNUNG' END,
                CASE WHEN r_fehler IS NOT NULL THEN SUBSTR(r_fehler, 1, 9) END,
                CASE WHEN l_text IS NOT NULL
                     THEN l_text || ' (die relationale Schnittstelle kennt keinen Dateinamen)'
                     WHEN r_fehler IS NOT NULL THEN 'wie die Objektspur: ' || r_fehler
                     ELSE NVL(r_fmt, '-') || ' ' || NVL(r_mime, '-') ||
                          CASE WHEN r_xml_len > 0 THEN ', XML ' || r_xml_len || ' Zeichen' END
                END, l_t0);
      EXCEPTION
        WHEN OTHERS THEN
          l_meldung := SQLERRM;
          l_c       := code_von(SQLCODE, l_meldung);
          dazu(l_warn, 'keine Zeile in KA_ROH: ' || l_meldung);
          schritt(p.kennung, l_id, 'ROH', 'FEHLER', l_c, l_meldung, l_t0);
      END;
    END IF;

    -- =========================================================== SPEICHERN
    l_t0 := SYSTIMESTAMP;
    l_meld := kurz(l_fehler || CASE WHEN l_fehler IS NOT NULL AND l_warn IS NOT NULL THEN '; ' END ||
                   lesbar(l_warn), 4000);
    l_meldung := l_meld;
    BEGIN
      UPDATE ka_medium
         SET pruefsumme   = l_sha,
             dublette_von = l_dublette,
             status       = l_status,
             meldung      = l_meld
       WHERE medium_id = l_id;
      IF SQL%ROWCOUNT = 0 THEN
        RAISE_APPLICATION_ERROR(-20804, 'KA_LADEN: Kopfsatz ' || p.kennung || ' fehlt');
      END IF;
      IF NOT l_neu THEN
        ka_ableiten.lader_aufraeumen(l_id);
      END IF;
      COMMIT;
      schritt(p.kennung, l_id, 'SPEICHERN', 'OK', NULL,
              'Status ' || l_status ||
              CASE WHEN l_geladen THEN ', Inhalt und KA_ROH gespeichert' ELSE ', ohne Inhalt' END ||
              CASE WHEN l_standbild IS NOT NULL THEN ', mit Standbild' END, l_t0);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
        l_c    := code_von(SQLCODE, l_text);
        schritt(p.kennung, l_id, 'SPEICHERN', 'FEHLER', l_c, l_text, l_t0);
        notfall('Speichern: ' || l_text);
    END;

    IF l_status = 'ANALYSIERT' THEN
      g_fertig(p.kennung) := l_id;
      g_analysiert := g_analysiert + 1;
      IF l_warn IS NOT NULL THEN
        g_warnung := g_warnung + 1;
      END IF;
    ELSIF l_status = 'FEHLER' THEN
      g_fehler := g_fehler + 1;
    END IF;
    IF l_dublette IS NOT NULL THEN
      g_dubletten := g_dubletten + 1;
    END IF;
    ausgabe(p.kennung, p.art, l_status, l_fmt, l_bytes, l_tm, l_meldung);
  EXCEPTION
    WHEN OTHERS THEN
      l_text := SQLERRM;
      l_c    := code_von(SQLCODE, l_text);
      schritt(p.kennung, l_id, 'SPEICHERN', 'FEHLER', l_c, 'unerwartet: ' || l_text, NULL);
      notfall('unerwartet: ' || l_text);
      g_fehler := g_fehler + 1;
      ausgabe(p.kennung, p.art, 'FEHLER', NULL, NULL, l_tm, l_meldung);
  END medium;

  -- ------------------------------------------------------------ ABLEITEN
  -- ab 5c: Demo-Ableitungen der Medien, die dieser Lauf analysiert hat, in der
  -- Reihenfolge der Rezepte. Fehler sind Warnungen im Protokoll. p_abbruch:
  -- Text, wenn zwischen zwei Medien ein Abbruchwunsch kam, sonst NULL.

  PROCEDURE demo_ableiten(p_abbruch OUT VARCHAR2) IS
    l_t0      TIMESTAMP := SYSTIMESTAMP;
    l_tm      TIMESTAMP;
    l_rest    VARCHAR2(4000);
    l_kennung VARCHAR2(20);
    l_pos     PLS_INTEGER;
    l_n       NUMBER;
    l_text    VARCHAR2(4000);
    l_fehler  VARCHAR2(4000);
    l_c       VARCHAR2(40);
  BEGIN
    IF g_fertig.COUNT = 0 THEN
      RETURN;
    END IF;
    BEGIN
      l_rest := ka_ableiten.demo_medien;
    EXCEPTION
      WHEN OTHERS THEN
        l_fehler := SQLERRM;
        l_c      := code_von(SQLCODE, l_fehler);
        schritt(NULL, NULL, 'ABLEITEN', 'WARNUNG', l_c, l_fehler, l_t0);
        DBMS_OUTPUT.PUT_LINE('KA_LADEN: ohne Demo-Ableitungen - ' || SUBSTR(l_fehler, 1, 200));
        RETURN;
    END;
    WHILE l_rest IS NOT NULL LOOP
      l_pos     := INSTR(l_rest || ',', ',');
      l_kennung := SUBSTR(l_rest, 1, l_pos - 1);
      l_rest    := SUBSTR(l_rest, l_pos + 1);
      IF g_fertig.EXISTS(l_kennung) THEN
        IF abbruch_gewuenscht THEN
          p_abbruch := 'vom Benutzer abgebrochen bei den Demo-Ableitungen vor ' || l_kennung ||
                       ' (alle Medien sind geladen)';
          EXIT;
        END IF;
        l_tm := SYSTIMESTAMP;
        ka_ableiten.demo(l_kennung, l_n, l_text, l_fehler);
        g_abgeleitet := g_abgeleitet + l_n;
        IF l_fehler IS NULL THEN
          schritt(l_kennung, g_fertig(l_kennung), 'ABLEITEN', 'OK', NULL, l_n || ' Demo-Ableitungen: ' || l_text,
                  l_tm);
        ELSE
          schritt(l_kennung, g_fertig(l_kennung), 'ABLEITEN', 'WARNUNG',
                  REGEXP_SUBSTR(l_fehler, 'ORA-[0-9]+'),
                  l_n || ' Demo-Ableitungen; nicht: ' || l_fehler, l_tm);
          DBMS_OUTPUT.PUT_LINE('KA_LADEN: ' || l_kennung || ' Demo-Ableitungen unvollstaendig - ' ||
                               SUBSTR(l_fehler, 1, 200));
        END IF;
      END IF;
    END LOOP;
  END demo_ableiten;

  -- -------------------------------------------------------------- MODERN
  -- ab 8a: ein Medium nach KA_MODERN ueberfuehren, in eigener Transaktion nach
  -- SPEICHERN und ABLEITEN. Fehler sind Warnungen im Protokoll

  PROCEDURE modern(p_kennung VARCHAR2) IS
    l_t0   TIMESTAMP := SYSTIMESTAMP;
    l_id   NUMBER;
    l_text VARCHAR2(4000);
    l_w    VARCHAR2(4000);
    l_c    VARCHAR2(40);
  BEGIN
    BEGIN
      SELECT medium_id INTO l_id FROM ka_medium WHERE kennung = p_kennung;
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RETURN;                      -- schon KOPF gescheitert, es gibt kein Medium
    END;
    ka_migration.anlegen(l_id, l_text, l_w);
    COMMIT;
    g_modern := g_modern + 1;
    IF l_w IS NULL THEN
      schritt(p_kennung, l_id, 'MODERN', 'OK', NULL, l_text, l_t0);
    ELSE
      schritt(p_kennung, l_id, 'MODERN', 'WARNUNG', NULL, kurz(l_w || ' - ' || l_text), l_t0);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      l_text := SQLERRM;
      l_c    := code_von(SQLCODE, l_text);
      ROLLBACK;
      schritt(p_kennung, l_id, 'MODERN', 'WARNUNG', l_c, l_text, l_t0);
      DBMS_OUTPUT.PUT_LINE('KA_LADEN: ' || p_kennung || ' nicht nach KA_MODERN - ' || SUBSTR(l_text, 1, 200));
  END modern;

  -- ------------------------------------------------------------ oeffentlich

  PROCEDURE laden(p_filter VARCHAR2 DEFAULT NULL, p_tiefe VARCHAR2 DEFAULT 'struktur') IS
    l_t0     TIMESTAMP := SYSTIMESTAMP;
    l_tiefe  VARCHAR2(100) := UPPER(LTRIM(RTRIM(NVL(p_tiefe, 'struktur'))));
    l_medien t_medien;
    l_text   VARCHAR2(4000);
    l_abbruch VARCHAR2(200);
    l_geladen PLS_INTEGER := 0;    -- ab 9a: so viele Medien hat der Lauf erreicht
  BEGIN
    IF l_tiefe NOT IN ('STRUKTUR', 'VOLL') THEN
      RAISE_APPLICATION_ERROR(-20800, 'KA_LADEN: Tiefe ' || p_tiefe ||
                                      ' gibt es nicht (struktur oder voll)');
    END IF;
    g_tiefe      := l_tiefe;
    g_version    := NULL;
    g_anzahl     := 0;
    g_analysiert := 0;
    g_warnung    := 0;
    g_fehler     := 0;
    g_dubletten  := 0;
    g_22288      := 0;
    g_quelle     := 'MANIFEST';
    g_neue_id    := NULL;
    g_fertig.DELETE;
    g_vorschau   := 0;
    g_merkmale   := 0;
    g_metadaten  := 0;
    g_texte      := 0;
    g_abgeleitet := 0;
    g_modern     := 0;
    lauf_beginnen(p_filter);

    DBMS_OUTPUT.PUT_LINE('KA_LADEN: Lauf ' || g_lauf || ', Filter ' || NVL(p_filter, '(alle)') ||
                         ', Tiefe ' || LOWER(g_tiefe));
    DBMS_OUTPUT.PUT_LINE(RPAD('ID', 9) || RPAD('ART', 9) || RPAD('STATUS', 11) || RPAD('FORMAT', 6) ||
                         LPAD('BYTE', 9) || LPAD('ZEIT', 10) || '  MELDUNG');
    BEGIN
      manifest_laden;
      SELECT JSON_VALUE(g_manifest, '$.version') INTO g_version FROM dual;
      stammdaten;
      OPEN c_medien(g_manifest, p_filter);
      FETCH c_medien BULK COLLECT INTO l_medien;
      CLOSE c_medien;
      lauf_planen(l_medien.COUNT);
      FOR i IN 1 .. l_medien.COUNT LOOP
        -- Abbruchwunsch (ab 4d) zwischen zwei Medien
        IF abbruch_gewuenscht THEN
          l_abbruch := 'vom Benutzer abgebrochen nach ' || (i - 1) || ' von ' || l_medien.COUNT || ' Medien';
          EXIT;
        END IF;
        medium(l_medien(i));
        l_geladen := i;
      END LOOP;
      IF l_abbruch IS NULL THEN
        demo_ableiten(l_abbruch);
      END IF;
      -- ab 9a auch nach einem Abbruchwunsch: Sonst bliebe KA_MODERN hinter den
      -- Medien zurueck, die dieser Lauf schon ersetzt hat
      FOR i IN 1 .. l_geladen LOOP
        modern(l_medien(i).kennung);
      END LOOP;
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
        ROLLBACK;
        IF c_medien%ISOPEN THEN
          CLOSE c_medien;
        END IF;
        lauf_beenden('ABGEBROCHEN', l_text, l_t0);
        frei_c(g_manifest);
        frei_c(g_xml);
        g_manifest := NULL;
        g_xml      := NULL;
        RAISE;
    END;

    lauf_beenden(CASE WHEN l_abbruch IS NULL THEN 'FERTIG' ELSE 'ABGEBROCHEN' END,
                 l_abbruch ||
                 CASE WHEN l_abbruch IS NOT NULL AND g_22288 > 0 THEN '; ' END ||
                 CASE WHEN g_22288 > 0 THEN 'ORA-22288 (Datei nicht lesbar): ' || g_22288 || ' mal' END,
                 l_t0);
    IF l_abbruch IS NOT NULL THEN
      DBMS_OUTPUT.PUT_LINE('KA_LADEN: ' || l_abbruch);
    END IF;
    frei_c(g_manifest);
    frei_c(g_xml);
    g_manifest := NULL;
    g_xml      := NULL;

    DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
    DBMS_OUTPUT.PUT_LINE('Medien: ' || g_anzahl || '   ANALYSIERT: ' || g_analysiert ||
                         ' (davon mit Warnung ' || g_warnung || ')   FEHLER: ' || g_fehler ||
                         CASE WHEN g_anzahl - g_analysiert - g_fehler > 0
                              THEN '   ohne Analyse: ' || (g_anzahl - g_analysiert - g_fehler) END ||
                         '   Dubletten: ' || g_dubletten ||
                         CASE WHEN g_22288 > 0 THEN '   ORA-22288: ' || g_22288 END ||
                         '   Dauer: ' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s');
    DBMS_OUTPUT.PUT_LINE('Vorschaubilder: ' || g_vorschau || '   Merkmale: ' || g_merkmale ||
                         '   Metadaten: ' || g_metadaten || '   Texte: ' || g_texte ||
                         '   Demo-Ableitungen: ' || g_abgeleitet || '   KA_MODERN: ' || g_modern);
  END laden;

  FUNCTION letzter_lauf RETURN NUMBER IS
  BEGIN
    RETURN g_lauf;
  END letzter_lauf;

  -- ------------------------------------------------------------- ab 4d

  FUNCTION stand RETURN VARCHAR2 IS
  BEGIN
    RETURN '9a';
  END stand;

  FUNCTION auswahl(p_filter VARCHAR2 DEFAULT NULL) RETURN VARCHAR2 IS
    l_medien t_medien;
    l_text   VARCHAR2(32767);
  BEGIN
    manifest_laden;
    OPEN c_medien(g_manifest, p_filter);
    FETCH c_medien BULK COLLECT INTO l_medien;
    CLOSE c_medien;
    frei_c(g_manifest);
    g_manifest := NULL;
    FOR i IN 1 .. l_medien.COUNT LOOP
      l_text := l_text || CASE WHEN i > 1 THEN ',' END || l_medien(i).kennung;
    END LOOP;
    RETURN l_text;
  EXCEPTION
    WHEN OTHERS THEN
      IF c_medien%ISOPEN THEN
        CLOSE c_medien;
      END IF;
      frei_c(g_manifest);
      g_manifest := NULL;
      RAISE;
  END auswahl;

  FUNCTION anzahl(p_filter VARCHAR2 DEFAULT NULL) RETURN NUMBER IS
    l_text VARCHAR2(32767) := auswahl(p_filter);
  BEGIN
    IF l_text IS NULL THEN
      RETURN 0;
    END IF;
    RETURN LENGTH(l_text) - LENGTH(REPLACE(l_text, ',')) + 1;
  END anzahl;

  PROCEDURE abbrechen(p_lauf NUMBER DEFAULT NULL) IS
    PRAGMA AUTONOMOUS_TRANSACTION;
  BEGIN
    UPDATE ka_ladelauf
       SET abbruch_am = SYSTIMESTAMP
     WHERE status = 'LAEUFT'
       AND abbruch_am IS NULL
       AND (p_lauf IS NULL OR lauf_id = p_lauf);
    COMMIT;
  END abbrechen;

  FUNCTION hinzufuegen(p_inhalt       BLOB,
                       p_dateiname    VARCHAR2,
                       p_titel        VARCHAR2,
                       p_sammlung     VARCHAR2,
                       p_ort          VARCHAR2 DEFAULT NULL,
                       p_aufgenommen  DATE     DEFAULT NULL,
                       p_schlagworte  VARCHAR2 DEFAULT NULL,
                       p_beschreibung VARCHAR2 DEFAULT NULL,
                       p_tiefe        VARCHAR2 DEFAULT 'struktur') RETURN VARCHAR2 IS
    l_t0    TIMESTAMP := SYSTIMESTAMP;
    l_tiefe VARCHAR2(100) := UPPER(LTRIM(RTRIM(NVL(p_tiefe, 'struktur'))));
    l_name  VARCHAR2(400);
    l_erk   VARCHAR2(32767);
    l_id    NUMBER;
    l_s     NUMBER;
    l_o     NUMBER;
    l_text  VARCHAR2(4000);
    p       c_medien%ROWTYPE;
  BEGIN
    IF l_tiefe NOT IN ('STRUKTUR', 'VOLL') THEN
      RAISE_APPLICATION_ERROR(-20800, 'KA_LADEN: Tiefe ' || p_tiefe ||
                                      ' gibt es nicht (struktur oder voll)');
    END IF;
    IF p_inhalt IS NULL THEN
      RAISE_APPLICATION_ERROR(-20807, 'KA_LADEN: kein Inhalt (BLOB ist NULL)');
    END IF;
    -- nur der Dateiname, ohne Ordner
    l_name := kurz(REGEXP_SUBSTR(NVL(p_dateiname, 'ohne_name'), '[^/\\]+$'), 400);
    -- Stammdaten vorab: eine unbekannte Sammlung oder ein unbekannter Ort
    -- bricht ab, bevor ein Lauf entsteht (ORA-20802, ORA-20803)
    l_s := sammlung_von(p_sammlung);
    l_o := ort_von(p_ort);

    -- Art erkennt ORDX; was keine Art hat, nimmt ORDDoc
    BEGIN
      l_erk := ordx.ordx_format.erkennen(p_inhalt, l_name);
      p.art := feld(l_erk, 'art');
    EXCEPTION
      WHEN OTHERS THEN
        p.art := NULL;
    END;
    IF p.art IS NULL OR p.art NOT IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT') THEN
      p.art := 'DOKUMENT';
    END IF;

    g_tiefe      := l_tiefe;
    g_version    := NULL;
    g_anzahl     := 0;
    g_analysiert := 0;
    g_warnung    := 0;
    g_fehler     := 0;
    g_dubletten  := 0;
    g_22288      := 0;
    g_fertig.DELETE;
    g_vorschau   := 0;
    g_merkmale   := 0;
    g_metadaten  := 0;
    g_texte      := 0;
    g_abgeleitet := 0;
    g_modern     := 0;
    g_quelle     := 'HINZUGEFUEGT';
    l_id         := ka_medium_seq.NEXTVAL;
    g_neue_id    := l_id;

    p.nr             := 1;
    p.kennung        := 'M' || l_id;
    p.datei          := l_name;
    p.titel          := kurz(NVL(p_titel, l_name), 200);
    p.beschreibung   := kurz(p_beschreibung, 4000);
    p.sammlung       := p_sammlung;
    p.ort            := p_ort;
    p.aufgenommen_am := TO_CHAR(p_aufgenommen, 'YYYY-MM-DD"T"HH24:MI:SS');
    p.schlagworte    := p_schlagworte;
    p.sha256         := NULL;

    lauf_beginnen(l_name);
    BEGIN
      lauf_planen(1);
      medium(p, p_inhalt);
      modern(p.kennung);
    EXCEPTION
      WHEN OTHERS THEN
        l_text := SQLERRM;
        ROLLBACK;
        lauf_beenden('ABGEBROCHEN', l_text, l_t0);
        g_quelle  := 'MANIFEST';
        g_neue_id := NULL;
        RAISE;
    END;
    lauf_beenden('FERTIG', NULL, l_t0);
    frei_c(g_xml);
    g_xml     := NULL;
    g_quelle  := 'MANIFEST';
    g_neue_id := NULL;
    RETURN p.kennung;
  EXCEPTION
    WHEN OTHERS THEN
      g_quelle  := 'MANIFEST';
      g_neue_id := NULL;
      RAISE;
  END hinzufuegen;

  PROCEDURE entfernen(p_kennung VARCHAR2) IS
    l_id       NUMBER;
    l_herkunft VARCHAR2(12);
  BEGIN
    BEGIN
      SELECT medium_id, herkunft INTO l_id, l_herkunft
        FROM ka_medium
       WHERE kennung = UPPER(p_kennung);
    EXCEPTION
      WHEN NO_DATA_FOUND THEN
        RAISE_APPLICATION_ERROR(-20809, 'KA_LADEN: Medium ' || NVL(p_kennung, '(leer)') || ' gibt es nicht');
    END;
    IF l_herkunft <> 'HINZUGEFUEGT' THEN
      RAISE_APPLICATION_ERROR(-20806, 'KA_LADEN: ' || UPPER(p_kennung) || ' stammt aus dem Manifest -' ||
                                      ' entfernen geht nur bei hinzugefuegten Medien, ein Lauf laedt es neu');
    END IF;
    -- Detailzeilen, KA_ROH, KA_MODERN und Ableitungen haengen mit ON DELETE CASCADE am Kopfsatz,
    -- Dubletten dieses Mediums verlieren ihren Verweis (ON DELETE SET NULL)
    DELETE FROM ka_medium WHERE medium_id = l_id;
    COMMIT;
  END entfernen;

END ka_laden;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
