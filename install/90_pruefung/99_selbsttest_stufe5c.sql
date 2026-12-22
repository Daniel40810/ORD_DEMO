-- ===========================================================================
-- ORD_DEMO - Stufe 5c / 99: Selbsttest Ableitungsbaum (als ORD_DEMO)
--
-- Prueft KA_ABLEITUNG, KA_ABLEITUNGSBAUM, KA_ABLEITEN und die Schritte
-- VORSCHAU und ABLEITEN von KA_LADEN gegen die Sollwerte aus
-- media/ableitungen.json (Rezeptlauf der Engine ausserhalb der Datenbank).
--
-- SCHEMA    Tabelle, Sicht, Sequenz, Paket gueltig mit Stand 7b (ab 7b mit Art METADATEN)
-- SOLL      media/ableitungen.json gelesen
-- VORSCHAU  jedes lesbare Bild und jeder Film hat genau ein Vorschaubild, aus
--           den aktuellen Originalen, Format, Masse und SHA-256 wie ausserhalb;
--           Fehlerfaelle haben keines; Ablage KA_BILD bzw. KA_ABLEITUNG
-- STANDBILD Zeile je analysiertem Film, Pruefsumme = KA_VIDEO.STANDBILD
-- DEMO      jedes Rezept: Medium, Eltern, Art, Befehl, Format, Masse, SHA-256
--           (JPEG) bzw. Pixel-Pruefsumme, Pruefsumme neu gerechnet
-- BAUM      Zahl der Zeilen, Tiefe, Folge (Eltern vor Kindern), alles aktuell
-- REGELN    die Tabelle weist ab: Eltern eines anderen Mediums, zweite
--           Vorschau, Variante ohne Befehl
-- EIGEN     Vorschau eines Bilds mit Transparenz (Kopie von P06) als PNG;
--           an einem hinzugefuegten Medium (Kopie von B41): ableiten, Text-
--           und Bild-Wasserzeichen als Kette, inhalt, Kennzeichen veraltet,
--           erneuern (einzeln und alle), entfernen mit Teilbaum
-- FEHLER    ORA-20810 bis 20813, 20816, 20817, ORA-20707 aus der Werkstatt
-- LADEN     B41 und B06 neu laden: Vorschau und Demo behalten ihre
--           ABLEITUNG_ID, eine eigene Ableitung bleibt stehen, Schritte
--           VORSCHAU und ABLEITEN im Protokoll
-- AUFRAEUMEN alles, was der Teil anlegt, ist danach wieder weg
--
-- KA_LADEN und KA_ABLEITEN schreiben fest; der Teil raeumt selbst auf.
-- Waehrenddessen darf kein Ladelauf laufen. Ist das Archiv noch nicht
-- geladen oder noch ohne Ableitungen (@install/ableiten.sql), entfallen die
-- Vergleiche mit einer INFO-Zeile.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 99 Selbsttest Stufe 5c: Ableitungsbaum ===
DECLARE
  c_sep     CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir     CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';
  c_datei   CONSTANT VARCHAR2(40) := 'teil99_b41_kopie.jpg';
  c_png     CONSTANT VARCHAR2(40) := 'teil99_p06_kopie.png';
  c_name    CONSTANT VARCHAR2(20) := 'Teil 99';

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_soll     CLOB;
  l_t0       TIMESTAMP;
  l_text     VARCHAR2(4000);
  l_abw      VARCHAR2(3000);
  l_n        NUMBER;
  l_n2       NUMBER;
  l_n3       NUMBER;
  l_archiv   BOOLEAN := FALSE;     -- B41 geladen
  l_abgel    BOOLEAN := FALSE;     -- Archiv mit Ableitungen

  -- Zaehlung vorher
  v_medien   NUMBER;
  v_laeufe   NUMBER;
  v_prot     NUMBER;
  v_abl      NUMBER;
  v_lauf_max NUMBER;

  -- angelegt von diesem Teil
  k_kopie    VARCHAR2(20);
  k_png      VARCHAR2(20);
  id_1       NUMBER;
  id_2       NUMBER;
  id_3       NUMBER;
  id_b41     NUMBER;

  PROCEDURE melde(p_bereich VARCHAR2, p_test VARCHAR2, p_ok BOOLEAN, p_info VARCHAR2) IS
    l_status VARCHAR2(10) := CASE WHEN p_ok THEN 'OK' WHEN NOT p_ok THEN 'FEHLER' ELSE 'INFO' END;
    l_rest   VARCHAR2(3000) :=
      SUBSTR(NVL(REPLACE(REPLACE(p_info, CHR(10), ' '), c_sep, ' '), '-'), 1, 3000);
  BEGIN
    IF p_ok THEN
      l_ok := l_ok + 1;
    ELSIF NOT p_ok THEN
      l_fehl := l_fehl + 1;
    ELSE
      l_info := l_info + 1;
    END IF;
    l_zeilen.EXTEND;
    l_zeilen(l_zeilen.COUNT) :=
      p_bereich || c_sep || p_test || c_sep || l_status || c_sep || l_rest;
    DBMS_OUTPUT.PUT_LINE(RPAD(p_bereich, 11) || RPAD(p_test, 50) ||
                         RPAD(l_status, 8) || SUBSTR(l_rest, 1, 170));
  END melde;

  FUNCTION ja(p BOOLEAN) RETURN BOOLEAN IS
  BEGIN
    RETURN NVL(p, FALSE);
  END ja;

  FUNCTION gleich(a VARCHAR2, b VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    RETURN ja(a = b) OR (a IS NULL AND b IS NULL);
  END gleich;

  FUNCTION ms_seit(p_t0 TIMESTAMP) RETURN NUMBER IS
    l_d INTERVAL DAY(3) TO SECOND(3) := SYSTIMESTAMP - p_t0;
  BEGIN
    RETURN ROUND((((EXTRACT(DAY FROM l_d) * 24 + EXTRACT(HOUR FROM l_d)) * 60
                   + EXTRACT(MINUTE FROM l_d)) * 60 + EXTRACT(SECOND FROM l_d)) * 1000);
  END ms_seit;

  FUNCTION feld(p_json VARCHAR2, p_name VARCHAR2) RETURN VARCHAR2 IS
    l JSON_OBJECT_T := JSON_OBJECT_T.parse(p_json);
  BEGIN
    IF NOT l.has(p_name) OR l.get(p_name).is_null() THEN
      RETURN NULL;
    END IF;
    RETURN CASE WHEN l.get(p_name).is_string() THEN l.get_string(p_name)
                ELSE l.get(p_name).to_string() END;
  END feld;

  -- Befund an eine Liste haengen (Liste bleibt unter 3000 Zeichen)
  PROCEDURE dazu(p_liste IN OUT NOCOPY VARCHAR2, p_text VARCHAR2) IS
  BEGIN
    IF NVL(LENGTH(p_liste), 0) < 2500 THEN
      p_liste := p_liste || CASE WHEN p_liste IS NOT NULL THEN '; ' END || SUBSTR(p_text, 1, 400);
    END IF;
  END dazu;

  -- Abweichung vom Soll merken
  PROCEDURE v(p_liste IN OUT NOCOPY VARCHAR2, p_wer VARCHAR2, p_was VARCHAR2, p_ist VARCHAR2, p_soll VARCHAR2) IS
  BEGIN
    IF NOT gleich(p_ist, p_soll) THEN
      dazu(p_liste, p_wer || ' ' || p_was || ' soll=' || NVL(p_soll, '-') || ' ist=' || NVL(p_ist, '-'));
    END IF;
  END v;

  FUNCTION sha(p_lob BLOB) RETURN VARCHAR2 IS
  BEGIN
    RETURN ordx.ordx_source.pruefsumme(ordx.ordx_source.aus_blob(p_lob));
  END sha;

  PROCEDURE soll_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_bf    BFILE := BFILENAME(c_dir, 'ableitungen.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_soll, TRUE);
    DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_soll, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_bf);
  END soll_laden;

  -- erwarteter Fehler: TRUE, wenn p_block mit genau p_code wirft
  FUNCTION wirft(p_block VARCHAR2, p_code NUMBER, p_meldung OUT VARCHAR2) RETURN BOOLEAN IS
  BEGIN
    EXECUTE IMMEDIATE p_block;
    p_meldung := 'kein Fehler';
    RETURN FALSE;
  EXCEPTION
    WHEN OTHERS THEN
      p_meldung := SUBSTR(SQLERRM, 1, 300);
      RETURN SQLCODE = p_code;
  END wirft;

  -- Aufruf einer Funktion von KA_ABLEITEN, der werfen soll
  PROCEDURE fehler(p_test VARCHAR2, p_ausdruck VARCHAR2, p_code NUMBER) IS
    l_wirft BOOLEAN;
    l_m     VARCHAR2(400);
  BEGIN
    l_wirft := wirft('DECLARE n NUMBER; BEGIN n := ' || p_ausdruck || '; END;', p_code, l_m);
    melde('FEHLER', p_test || ': ORA' || p_code, l_wirft, l_m);
  END fehler;

  FUNCTION aktuell(p_id NUMBER) RETURN VARCHAR2 IS
    l_a VARCHAR2(4);
  BEGIN
    SELECT b.aktuell INTO l_a FROM ka_ableitungsbaum b WHERE b.ableitung_id = p_id;
    RETURN l_a;
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      RETURN 'WEG';
  END aktuell;

  -- alles entfernen, was dieser Teil angelegt hat (Fehler zaehlen nicht)
  PROCEDURE aufraeumen IS
  BEGIN
    ROLLBACK;
    IF k_kopie IS NOT NULL THEN
      BEGIN
        ka_laden.entfernen(k_kopie);
      EXCEPTION
        WHEN OTHERS THEN
          NULL;
      END;
    END IF;
    IF k_png IS NOT NULL THEN
      BEGIN
        ka_laden.entfernen(k_png);
      EXCEPTION
        WHEN OTHERS THEN
          NULL;
      END;
    END IF;
    DELETE FROM ka_ableitung WHERE herkunft = 'EIGEN' AND bezeichnung LIKE c_name || '%';
    DELETE FROM ka_ladelauf
     WHERE lauf_id > v_lauf_max
       AND filter IN (c_datei, c_png, 'B41', 'B06');
    COMMIT;
  END aufraeumen;

BEGIN
  l_t0 := SYSTIMESTAMP;
  ROLLBACK;   -- KA_LADEN schreibt fest: nichts aus frueheren Teilen mitnehmen

  SELECT COUNT(*) INTO v_medien FROM ka_medium;
  SELECT COUNT(*), NVL(MAX(lauf_id), 0) INTO v_laeufe, v_lauf_max FROM ka_ladelauf;
  SELECT COUNT(*) INTO v_prot FROM ka_ladeprotokoll;
  SELECT COUNT(*) INTO v_abl FROM ka_ableitung;

  -- ------------------------------------------------------------- SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_objects
     WHERE (object_name, object_type) IN (('KA_ABLEITUNG', 'TABLE'), ('KA_ABLEITUNG_SEQ', 'SEQUENCE'),
                                          ('KA_ABLEITUNG_BI', 'TRIGGER'), ('KA_ABLEITUNGSBAUM', 'VIEW'),
                                          ('KA_ABLEITEN', 'PACKAGE'), ('KA_ABLEITEN', 'PACKAGE BODY'))
       AND status = 'VALID';
    l_text := ka_ableiten.stand;
    melde('SCHEMA', 'Tabelle, Sicht, Paket KA_ABLEITEN (Stand 7b)', l_n = 6 AND gleich(l_text, '7b'),
          l_n || ' von 6 Objekten gueltig, Stand ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Tabelle, Sicht, Paket KA_ABLEITEN (Stand 7b)', FALSE, SQLERRM);
  END;

  -- --------------------------------------------------------------- SOLL
  SELECT COUNT(*) INTO l_n FROM ka_medium WHERE kennung = 'B41' AND status = 'ANALYSIERT';
  l_archiv := l_n = 1;
  SELECT COUNT(*) INTO l_n FROM ka_ableitung a JOIN ka_medium m ON m.medium_id = a.medium_id
   WHERE a.herkunft = 'LADER' AND m.herkunft = 'MANIFEST';
  l_abgel := l_n > 0;
  BEGIN
    soll_laden;
    SELECT COUNT(*) INTO l_n
      FROM JSON_TABLE(l_soll, '$.rezepte[*]' COLUMNS (id VARCHAR2(10) PATH '$.id'));
    SELECT COUNT(*) INTO l_n2
      FROM JSON_TABLE(l_soll, '$.vorschauen[*]' COLUMNS (kennung VARCHAR2(20) PATH '$.kennung'));
    SELECT JSON_VALUE(l_soll, '$.engine') || ' unter Java ' || JSON_VALUE(l_soll, '$.java')
      INTO l_text FROM dual;
    melde('SOLL', 'media/ableitungen.json gelesen', l_n > 0 AND l_n2 > 0,
          l_n || ' Rezepte, ' || l_n2 || ' Vorschaubilder, Sollwerte von Engine ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SOLL', 'media/ableitungen.json gelesen', FALSE,
            SQLERRM || ' - erst den Prueflauf der Engine laufen lassen (NetBeans: Run, F6)');
      l_abgel := FALSE;
  END;

  IF NOT l_archiv THEN
    melde('VORSCHAU', 'Archiv mit Ableitungen', NULL, 'Archiv nicht geladen - erst @install/laden.sql');
    l_abgel := FALSE;
  ELSIF NOT l_abgel THEN
    melde('VORSCHAU', 'Archiv mit Ableitungen', NULL, 'noch keine Ableitungen - erst @install/ableiten.sql');
  END IF;

  IF l_abgel THEN
    -- --------------------------------------------------------- VORSCHAU
    DECLARE
      b        ka_ableitungsbaum%ROWTYPE;
      l_gut    PLS_INTEGER := 0;
      l_alle   PLS_INTEGER := 0;
      l_ablage VARCHAR2(3000);
      l_art    VARCHAR2(10);
      l_r      VARCHAR2(32767);
      l_vor    PLS_INTEGER;
    BEGIN
      l_abw := NULL;
      FOR s IN (SELECT j.*
                  FROM JSON_TABLE(l_soll, '$.vorschauen[*]'
                         COLUMNS (kennung    VARCHAR2(20)   PATH '$.kennung',
                                  aus        VARCHAR2(10)   PATH '$.aus',
                                  kanonisch  VARCHAR2(4000) PATH '$.kanonisch',
                                  s_format   VARCHAR2(10)   PATH '$.soll.format',
                                  s_breite   NUMBER         PATH '$.soll.breite',
                                  s_hoehe    NUMBER         PATH '$.soll.hoehe',
                                  s_inhalt   VARCHAR2(40)   PATH '$.soll.inhaltsformat',
                                  s_bytes    NUMBER         PATH '$.soll.bytes',
                                  s_sha      VARCHAR2(64)   PATH '$.soll.sha256',
                                  s_pixel    VARCHAR2(64)   PATH '$.soll.pixel_sha256')) j) LOOP
        l_alle := l_alle + 1;
        l_vor  := NVL(LENGTH(l_abw), 0);
        BEGIN
          SELECT x.* INTO b FROM ka_ableitungsbaum x WHERE x.kennung = s.kennung AND x.art = 'VORSCHAU';
          v(l_abw, s.kennung, 'aktuell', b.aktuell, 'JA');
          v(l_abw, s.kennung, 'format', b.format, s.s_format);
          v(l_abw, s.kennung, 'breite', TO_CHAR(b.breite), TO_CHAR(s.s_breite));
          v(l_abw, s.kennung, 'hoehe', TO_CHAR(b.hoehe), TO_CHAR(s.s_hoehe));
          v(l_abw, s.kennung, 'inhaltsformat', b.inhaltsformat, s.s_inhalt);
          v(l_abw, s.kennung, 'befehl', b.rechenweg, s.kanonisch);
          IF s.s_sha IS NOT NULL THEN
            v(l_abw, s.kennung, 'bytes', TO_CHAR(b.bytes), TO_CHAR(s.s_bytes));
            v(l_abw, s.kennung, 'sha256', b.pruefsumme, s.s_sha);
          ELSE
            l_r := ordx.ordx_format.analysieren(ka_ableiten.inhalt(b.ableitung_id), 'vorschau.png',
                                                'tiefe=voll; pruefsumme=ja');
            v(l_abw, s.kennung, 'pixel_sha256', feld(l_r, 'pixel_sha256'), s.s_pixel);
          END IF;
          SELECT art INTO l_art FROM ka_medium WHERE kennung = s.kennung;
          v(l_ablage, s.kennung, 'ablage', b.ablage,
            CASE l_art WHEN 'BILD' THEN 'KA_BILD.VORSCHAU' ELSE 'KA_ABLEITUNG' END);
          IF NVL(LENGTH(l_abw), 0) = l_vor THEN
            l_gut := l_gut + 1;
          END IF;
        EXCEPTION
          WHEN NO_DATA_FOUND THEN
            dazu(l_abw, s.kennung || ' ohne Vorschau');
          WHEN OTHERS THEN
            dazu(l_abw, s.kennung || ': ' || SUBSTR(SQLERRM, 1, 150));
        END;
      END LOOP;
      melde('VORSCHAU', 'Vorschaubilder wie ausserhalb der Datenbank', l_abw IS NULL AND l_gut = l_alle,
            l_gut || ' von ' || l_alle || ' gleich (Format, Masse, Befehl, SHA-256)' ||
            CASE WHEN l_abw IS NOT NULL THEN ': ' || l_abw END);
      melde('VORSCHAU', 'Ablage: Bilder in KA_BILD, Filme in KA_ABLEITUNG', l_ablage IS NULL,
            NVL(l_ablage, 'KA_BILD.VORSCHAU bzw. KA_ABLEITUNG.BILD unter dem Standbild'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('VORSCHAU', 'Vorschaubilder wie ausserhalb der Datenbank', FALSE, SQLERRM);
    END;

    BEGIN
      SELECT COUNT(*),
             COUNT(CASE WHEN m.status = 'ANALYSIERT' AND a.ableitung_id IS NULL THEN 1 END),
             COUNT(CASE WHEN m.status <> 'ANALYSIERT' AND a.ableitung_id IS NOT NULL THEN 1 END)
        INTO l_n, l_n2, l_n3
        FROM ka_medium m
        LEFT JOIN ka_ableitung a ON a.medium_id = m.medium_id AND a.art = 'VORSCHAU'
       WHERE m.art IN ('BILD', 'VIDEO');
      melde('VORSCHAU', 'alle lesbaren Bilder und Filme, keine Fehlerfaelle', l_n2 = 0 AND l_n3 = 0,
            l_n || ' Bilder und Filme, ' || l_n2 || ' lesbare ohne, ' || l_n3 || ' Fehlerfaelle mit Vorschau');
    EXCEPTION
      WHEN OTHERS THEN
        melde('VORSCHAU', 'alle lesbaren Bilder und Filme, keine Fehlerfaelle', FALSE, SQLERRM);
    END;

    -- -------------------------------------------------------- STANDBILD
    BEGIN
      l_abw := NULL;
      l_n   := 0;
      FOR f IN (SELECT m.medium_id, m.kennung, m.pruefsumme AS film_sha, a.ableitung_id, a.pruefsumme,
                       a.eltern_pruefsumme, x.standbild.source.localData AS inhalt
                  FROM ka_medium m
                  JOIN ka_video x           ON x.medium_id = m.medium_id
                  LEFT JOIN ka_ableitung a  ON a.medium_id = m.medium_id AND a.art = 'STANDBILD'
                 WHERE m.status = 'ANALYSIERT') LOOP
        l_n := l_n + 1;
        IF f.ableitung_id IS NULL THEN
          dazu(l_abw, f.kennung || ' ohne Zeile');
        ELSE
          v(l_abw, f.kennung, 'pruefsumme', f.pruefsumme, sha(f.inhalt));
          v(l_abw, f.kennung, 'eltern_pruefsumme', f.eltern_pruefsumme, f.film_sha);
        END IF;
      END LOOP;
      melde('STANDBILD', 'Zeile je Film, Pruefsumme = KA_VIDEO.STANDBILD', l_n > 0 AND l_abw IS NULL,
            NVL(l_abw, l_n || ' Filme'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('STANDBILD', 'Zeile je Film, Pruefsumme = KA_VIDEO.STANDBILD', FALSE, SQLERRM);
    END;

    -- ------------------------------------------------------------- DEMO
    FOR s IN (SELECT j.*
                FROM JSON_TABLE(l_soll, '$.rezepte[*]'
                       COLUMNS (nr          FOR ORDINALITY,
                                id          VARCHAR2(10)   PATH '$.id',
                                kennung     VARCHAR2(20)   PATH '$.kennung',
                                eltern      VARCHAR2(10)   PATH '$.eltern',
                                art         VARCHAR2(13)   PATH '$.art',
                                bezeichnung VARCHAR2(200)  PATH '$.bezeichnung',
                                kanonisch   VARCHAR2(4000) PATH '$.kanonisch',
                                s_format    VARCHAR2(10)   PATH '$.soll.format',
                                s_breite    NUMBER         PATH '$.soll.breite',
                                s_hoehe     NUMBER         PATH '$.soll.hoehe',
                                s_inhalt    VARCHAR2(40)   PATH '$.soll.inhaltsformat',
                                s_hinweise  VARCHAR2(400)  PATH '$.soll.hinweise',
                                s_bytes     NUMBER         PATH '$.soll.bytes',
                                s_sha       VARCHAR2(64)   PATH '$.soll.sha256',
                                s_pixel     VARCHAR2(64)   PATH '$.soll.pixel_sha256')) j
               ORDER BY j.nr) LOOP
      DECLARE
        b        ka_ableitungsbaum%ROWTYPE;
        l_eltern VARCHAR2(20);
        l_lob    BLOB;
        l_name   VARCHAR2(400);
        l_r      VARCHAR2(32767);
        l_titel  VARCHAR2(200) := SUBSTR(s.id || ' ' || s.kennung || ' ' || s.bezeichnung, 1, 49);
      BEGIN
        l_abw := NULL;
        SELECT x.* INTO b FROM ka_ableitungsbaum x WHERE x.rezept = s.id;
        IF b.eltern_id IS NOT NULL THEN
          SELECT NVL(e.rezept, e.art) INTO l_eltern FROM ka_ableitung e WHERE e.ableitung_id = b.eltern_id;
        END IF;
        v(l_abw, 'Medium', '', b.kennung, s.kennung);
        v(l_abw, 'Eltern', '', l_eltern, s.eltern);
        v(l_abw, 'Art', '', b.art, s.art);
        v(l_abw, 'Bezeichnung', '', b.bezeichnung, s.bezeichnung);
        v(l_abw, 'aktuell', '', b.aktuell, 'JA');
        IF s.art = 'VARIANTE' THEN
          v(l_abw, 'Befehl', '', b.rechenweg, s.kanonisch);
        END IF;
        v(l_abw, 'Format', '', b.format, s.s_format);
        v(l_abw, 'Masse', '', b.breite || 'x' || b.hoehe, s.s_breite || 'x' || s.s_hoehe);
        v(l_abw, 'Inhaltsformat', '', b.inhaltsformat, s.s_inhalt);
        -- Hinweise stehen als "CODE: Text" je Zeile, im Soll nur die Codes
        v(l_abw, 'Hinweise', '',
          REPLACE(REGEXP_REPLACE(b.hinweise, '^(ORDX-[0-9]{4}):.*$', '\1', 1, 0, 'm'), CHR(10), ','),
          s.s_hinweise);
        l_lob := ka_ableiten.inhalt(b.ableitung_id);
        v(l_abw, 'Pruefsumme neu', '', sha(l_lob), b.pruefsumme);
        IF s.s_sha IS NOT NULL THEN
          v(l_abw, 'bytes', '', TO_CHAR(b.bytes), TO_CHAR(s.s_bytes));
          v(l_abw, 'sha256', '', b.pruefsumme, s.s_sha);
        ELSE
          SELECT a.bild.source.srcName INTO l_name FROM ka_ableitung a WHERE a.ableitung_id = b.ableitung_id;
          l_r := ordx.ordx_format.analysieren(l_lob, l_name, 'tiefe=voll; pruefsumme=ja');
          v(l_abw, 'pixel_sha256', '', feld(l_r, 'pixel_sha256'), s.s_pixel);
        END IF;
        melde('DEMO', l_titel, l_abw IS NULL,
              NVL(l_abw, b.format || ' ' || b.breite || 'x' || b.hoehe || ' ' || b.inhaltsformat || ', ' ||
                         b.bytes || ' Byte, aus ' || NVL(l_eltern, 'dem Original') || ', ' || b.dauer_ms || ' ms'));
      EXCEPTION
        WHEN NO_DATA_FOUND THEN
          melde('DEMO', l_titel, FALSE, 'keine Zeile fuer dieses Rezept');
        WHEN OTHERS THEN
          melde('DEMO', l_titel, FALSE, SQLERRM);
      END;
    END LOOP;

    -- ------------------------------------------------------------- BAUM
    BEGIN
      SELECT COUNT(*), COUNT(ableitung_id), COUNT(CASE WHEN aktuell <> 'JA' THEN 1 END)
        INTO l_n, l_n2, l_n3 FROM ka_ableitungsbaum;
      SELECT COUNT(DISTINCT medium_id) + COUNT(*) INTO l_text FROM ka_ableitung;
      melde('BAUM', 'jede Ableitung einmal, je Medium ein Original', l_n = TO_NUMBER(l_text) AND l_n2 = v_abl,
            l_n || ' Zeilen, davon ' || l_n2 || ' Ableitungen (Tabelle ' || v_abl || ')');
      melde('BAUM', 'alle Ableitungen aktuell', l_n3 = 0, l_n3 || ' veraltet');
      SELECT COUNT(*) INTO l_n
        FROM ka_ableitungsbaum k
        JOIN ka_ableitungsbaum e ON e.medium_id = k.medium_id AND NVL(e.ableitung_id, 0) = NVL(k.eltern_id, 0)
       WHERE k.ebene > 0 AND (e.folge >= k.folge OR e.ebene <> k.ebene - 1);
      SELECT MAX(CASE WHEN rezept = 'R03' THEN ebene || ' ' || pfad END) INTO l_text FROM ka_ableitungsbaum;
      melde('BAUM', 'Folge: Eltern vor Kindern, eine Ebene darueber', l_n = 0,
            l_n || ' Abweichungen; R03 auf Ebene ' || NVL(l_text, '-'));
    EXCEPTION
      WHEN OTHERS THEN
        melde('BAUM', 'Sicht KA_ABLEITUNGSBAUM', FALSE, SQLERRM);
    END;
  END IF;

  IF l_archiv THEN
    -- ------------------------------------------------------------ EIGEN
    DECLARE
      l_blob  BLOB;
      l_len   NUMBER;
      l_samml VARCHAR2(30);
      l_sha   VARCHAR2(64);
      b       ka_ableitungsbaum%ROWTYPE;
    BEGIN
      SELECT s.kuerzel, DBMS_LOB.GETLENGTH(k.bild.source.localData)
        INTO l_samml, l_len
        FROM ka_medium m
        JOIN ka_sammlung s ON s.sammlung_id = m.sammlung_id
        JOIN ka_bild k     ON k.medium_id = m.medium_id
       WHERE m.kennung = 'B41';
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      FOR q IN (SELECT k.bild.source.localData AS d
                  FROM ka_bild k JOIN ka_medium m ON m.medium_id = k.medium_id WHERE m.kennung = 'B41') LOOP
        DBMS_LOB.COPY(l_blob, q.d, l_len);
      END LOOP;
      k_kopie := ka_laden.hinzufuegen(l_blob, c_datei, 'Selbsttest 99: Kopie von B41', l_samml);
      DBMS_LOB.FREETEMPORARY(l_blob);
      SELECT x.* INTO b FROM ka_ableitungsbaum x WHERE x.kennung = k_kopie AND x.art = 'VORSCHAU';
      melde('EIGEN', 'hinzufuegen legt die Vorschau an, ohne zu vergroessern',
            gleich(b.format || ' ' || b.breite || 'x' || b.hoehe, 'JFIF 160x120') AND gleich(b.aktuell, 'JA')
            AND gleich(b.rechenweg, 'fileFormat=JFIF nometadata'),
            k_kopie || ': ' || b.format || ' ' || b.breite || 'x' || b.hoehe || ', ' || b.rechenweg);

      id_1 := ka_ableiten.ableiten(LOWER(k_kopie), 'maxscale=80 80, fileformat=png', c_name || ' klein');
      SELECT x.* INTO b FROM ka_ableitungsbaum x WHERE x.ableitung_id = id_1;
      melde('EIGEN', 'ableiten: Befehl kanonisch, PNG 80x60, Ebene 1',
            gleich(b.format || ' ' || b.breite || 'x' || b.hoehe, 'PNGF 80x60') AND b.ebene = 1
            AND gleich(b.rechenweg, 'fileFormat=PNGF maxScale=80 80') AND gleich(b.herkunft, 'EIGEN'),
            b.format || ' ' || b.breite || 'x' || b.hoehe || ', ' || b.rechenweg || ', Ebene ' || b.ebene);

      id_2 := ka_ableiten.wasserzeichen_text(k_kopie, 'Test 99', 'font_size=16' || CHR(10) || 'text_color=white',
                                             c_name || ' mit Text', id_1);
      id_3 := ka_ableiten.wasserzeichen_bild(k_kopie, 'b41', 'width=30' || CHR(10) || 'position=topleft',
                                             c_name || ' mit Text und Bild', id_2);
      SELECT x.* INTO b FROM ka_ableitungsbaum x WHERE x.ableitung_id = id_3;
      melde('EIGEN', 'Wasserzeichen als Kette bis Ebene 3', b.ebene = 3 AND gleich(b.aktuell, 'JA')
            AND gleich(b.format || ' ' || b.breite || 'x' || b.hoehe, 'PNGF 80x60')
            AND gleich(b.rechenweg, 'Wasserzeichen B41'), b.pfad);

      SELECT pruefsumme INTO l_sha FROM ka_ableitung WHERE ableitung_id = id_3;
      melde('EIGEN', 'inhalt(id) = PRUEFSUMME', gleich(sha(ka_ableiten.inhalt(id_3)), l_sha),
            SUBSTR(l_sha, 1, 16) || '...');

      -- so tun, als waere id_1 aus einem anderen Original gerechnet
      SELECT COUNT(*) INTO l_n2 FROM ka_ableitungsbaum WHERE aktuell = 'NEIN';
      UPDATE ka_ableitung SET eltern_pruefsumme = RPAD('0', 64, '0') WHERE ableitung_id = id_1;
      COMMIT;
      l_text := aktuell(id_1) || ' ' || aktuell(id_2) || ' ' || aktuell(id_3);
      melde('EIGEN', 'veraltete Eltern machen den Teilbaum veraltet', gleich(l_text, 'NEIN NEIN NEIN'),
            'aktuell: ' || l_text);
      l_n := ka_ableiten.erneuern;
      l_text := aktuell(id_1) || ' ' || aktuell(id_2) || ' ' || aktuell(id_3);
      melde('EIGEN', 'erneuern (alle veralteten)', gleich(l_text, 'JA JA JA') AND l_n >= 3 AND l_n <= 3 + l_n2,
            l_n || ' neu gerechnet (vorher schon veraltet: ' || l_n2 || '), aktuell: ' || l_text);
      l_n := ka_ableiten.erneuern(id_1);
      SELECT COUNT(*) INTO l_n2 FROM ka_ableitung WHERE ableitung_id = id_3 AND pruefsumme = l_sha;
      melde('EIGEN', 'erneuern(id): dasselbe Ergebnis, Kinder bleiben', l_n = 1 AND l_n2 = 1,
            l_n || ' neu gerechnet, Pruefsumme von Ebene 3 ' || CASE l_n2 WHEN 1 THEN 'gleich' ELSE 'anders' END);

      -- ---------------------------------------------------------- REGELN
      SELECT medium_id INTO l_n FROM ka_medium WHERE kennung = 'B41';
      melde('REGELN', 'Eltern eines anderen Mediums: ORA-02291',
            wirft('INSERT INTO ka_ableitung (medium_id, eltern_id, art, bezeichnung, befehl) VALUES (' || l_n || ', ' ||
                  id_1 || ', ''VARIANTE'', ''' || c_name || ''', ''scale=2'')', -2291, l_text), l_text);
      ROLLBACK;
      SELECT medium_id INTO l_n FROM ka_medium WHERE kennung = k_kopie;
      melde('REGELN', 'zweite Vorschau: ORA-00001',
            wirft('INSERT INTO ka_ableitung (medium_id, art, bezeichnung, herkunft, befehl, ablage) VALUES (' || l_n ||
                  ', ''VORSCHAU'', ''' || c_name || ''', ''LADER'', ''scale=2'', ''KA_ABLEITUNG'')', -1, l_text), l_text);
      ROLLBACK;
      melde('REGELN', 'Variante ohne Befehl: ORA-02290',
            wirft('INSERT INTO ka_ableitung (medium_id, art, bezeichnung) VALUES (' || l_n || ', ''VARIANTE'', ''' ||
                  c_name || ''')', -2290, l_text), l_text);
      ROLLBACK;

      -- ---------------------------------------------------------- FEHLER
      fehler('unbekanntes Medium', 'ka_ableiten.ableiten(''X99'', ''scale=2'')', -20810);
      fehler('Medium mit Status FEHLER (F02)', 'ka_ableiten.ableiten(''F02'', ''scale=2'')', -20811);
      fehler('Ton (A01)', 'ka_ableiten.ableiten(''A01'', ''scale=2'')', -20811);
      fehler('Eltern eines anderen Mediums', 'ka_ableiten.ableiten(''B41'', ''scale=2'', NULL, ' || id_1 || ')', -20812);
      fehler('leerer Befehl', 'ka_ableiten.ableiten(''B41'', '' '')', -20813);
      fehler('ungueltiger Befehl', 'ka_ableiten.ableiten(''B41'', ''groesse=2'')', -20707);
      fehler('Wasserzeichen aus einem Ton', 'ka_ableiten.wasserzeichen_bild(''B41'', ''A01'')', -20817);
      SELECT ableitung_id INTO l_n FROM ka_ableitung WHERE medium_id = l_n AND art = 'VORSCHAU';
      melde('FEHLER', 'Vorschau entfernen: ORA-20816',
            wirft('BEGIN ka_ableiten.entfernen(' || l_n || '); END;', -20816, l_text), l_text);

      -- ------------------------------------------------------- entfernen
      ka_ableiten.entfernen(id_2);
      l_text := aktuell(id_1) || ' ' || aktuell(id_2) || ' ' || aktuell(id_3);
      melde('EIGEN', 'entfernen nimmt den Teilbaum mit', gleich(l_text, 'JA WEG WEG'), 'danach: ' || l_text);
    EXCEPTION
      WHEN OTHERS THEN
        melde('EIGEN', 'eigene Ableitungen an einer Kopie von B41', FALSE, SQLERRM);
    END;

    -- Kein Medium des Archivs hat Transparenz: die Pruefvariante P06 hinzufuegen
    DECLARE
      l_blob  BLOB;
      l_bf    BFILE   := BFILENAME(c_dir, 'varianten/p06_png_rgba.png');
      l_ziel  INTEGER := 1;
      l_quell INTEGER := 1;
      l_samml VARCHAR2(30);
      b       ka_ableitungsbaum%ROWTYPE;
    BEGIN
      SELECT s.kuerzel INTO l_samml
        FROM ka_medium m JOIN ka_sammlung s ON s.sammlung_id = m.sammlung_id
       WHERE m.kennung = 'B41';
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      DBMS_LOB.FILEOPEN(l_bf, DBMS_LOB.FILE_READONLY);
      DBMS_LOB.LOADBLOBFROMFILE(l_blob, l_bf, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell);
      DBMS_LOB.FILECLOSE(l_bf);
      k_png := ka_laden.hinzufuegen(l_blob, c_png, 'Selbsttest 99: Kopie von P06', l_samml);
      DBMS_LOB.FREETEMPORARY(l_blob);
      SELECT x.* INTO b FROM ka_ableitungsbaum x WHERE x.kennung = k_png AND x.art = 'VORSCHAU';
      melde('EIGEN', 'Transparenz: Vorschau als PNG mit Alphakanal',
            gleich(b.format || ' ' || b.breite || 'x' || b.hoehe || ' ' || b.inhaltsformat, 'PNGF 160x107 32BITRGBA')
            AND gleich(b.rechenweg, 'fileFormat=PNGF maxScale=160 160 contentFormat=32BITRGBA nometadata')
            AND gleich(b.aktuell, 'JA'),
            k_png || ': ' || b.format || ' ' || b.breite || 'x' || b.hoehe || ' ' || b.inhaltsformat || ', ' ||
            b.rechenweg);
    EXCEPTION
      WHEN OTHERS THEN
        melde('EIGEN', 'Transparenz: Vorschau als PNG mit Alphakanal', FALSE, SQLERRM);
    END;
  END IF;

  IF l_abgel THEN
    -- ------------------------------------------------------------ LADEN
    DECLARE
      l_vorher  NUMBER;
      l_nachher NUMBER;
      l_demo_v  NUMBER;
      l_demo_n  NUMBER;
      l_lauf    NUMBER;
      l_sch     VARCHAR2(400);
      l_sha_v   VARCHAR2(64);
      l_sha_n   VARCHAR2(64);
    BEGIN
      SELECT a.ableitung_id INTO l_vorher
        FROM ka_ableitung a JOIN ka_medium m ON m.medium_id = a.medium_id
       WHERE m.kennung = 'B41' AND a.art = 'VORSCHAU';
      id_b41 := ka_ableiten.ableiten('B41', 'mirror', c_name || ' gespiegelt');
      ka_laden.laden('B41');
      l_lauf := ka_laden.letzter_lauf;
      SELECT a.ableitung_id INTO l_nachher
        FROM ka_ableitung a JOIN ka_medium m ON m.medium_id = a.medium_id
       WHERE m.kennung = 'B41' AND a.art = 'VORSCHAU';
      SELECT LISTAGG(schritt || CASE WHEN status <> 'OK' THEN '=' || status END, ',')
               WITHIN GROUP (ORDER BY protokoll_id) INTO l_sch
        FROM ka_ladeprotokoll WHERE lauf_id = l_lauf AND kennung = 'B41';
      melde('LADEN', 'B41 neu laden: Vorschau in derselben Zeile',
            l_vorher = l_nachher AND gleich(aktuell(l_nachher), 'JA')
            AND gleich(l_sch, 'KOPF,LADEN,PRUEFSUMME,ANALYSE,VORSCHAU,MERKMALE,METADATEN,ROH,SPEICHERN,MODERN'),
            'ABLEITUNG_ID ' || l_vorher || ' -> ' || l_nachher || ', Schritte ' || l_sch);
      melde('LADEN', 'eigene Ableitung bleibt beim Neuladen stehen', gleich(aktuell(id_b41), 'JA'),
            'Ableitung ' || id_b41 || ' aktuell: ' || aktuell(id_b41));

      SELECT a.ableitung_id, a.pruefsumme INTO l_demo_v, l_sha_v FROM ka_ableitung a WHERE a.rezept = 'R09';
      ka_laden.laden('B06');
      l_lauf := ka_laden.letzter_lauf;
      SELECT a.ableitung_id, a.pruefsumme INTO l_demo_n, l_sha_n FROM ka_ableitung a WHERE a.rezept = 'R09';
      SELECT LISTAGG(schritt || CASE WHEN status <> 'OK' THEN '=' || status END, ',')
               WITHIN GROUP (ORDER BY protokoll_id) INTO l_sch
        FROM ka_ladeprotokoll WHERE lauf_id = l_lauf AND kennung = 'B06';
      melde('LADEN', 'B06 neu laden: Demo-Ableitung R09 in derselben Zeile',
            l_demo_v = l_demo_n AND gleich(l_sha_v, l_sha_n) AND gleich(aktuell(l_demo_n), 'JA')
            AND gleich(l_sch, 'KOPF,LADEN,PRUEFSUMME,ANALYSE,VORSCHAU,MERKMALE,METADATEN,ROH,SPEICHERN,ABLEITEN,MODERN'),
            'ABLEITUNG_ID ' || l_demo_v || ' -> ' || l_demo_n || ', Schritte ' || l_sch);
    EXCEPTION
      WHEN OTHERS THEN
        melde('LADEN', 'B41 und B06 neu laden', FALSE, SQLERRM);
    END;
  END IF;

  -- --------------------------------------------------------- AUFRAEUMEN
  aufraeumen;
  SELECT COUNT(*) INTO l_n FROM ka_medium;
  SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf;
  SELECT COUNT(*) INTO l_n3 FROM ka_ladeprotokoll;
  SELECT TO_CHAR(COUNT(*)) INTO l_text FROM ka_ableitung;
  melde('AUFRAEUMEN', 'Medien, Laeufe, Protokoll, Ableitungen wie vorher',
        l_n = v_medien AND l_n2 = v_laeufe AND l_n3 = v_prot AND TO_NUMBER(l_text) = v_abl,
        l_n || ' Medien, ' || l_n2 || ' Laeufe, ' || l_n3 || ' Protokollzeilen, ' || l_text || ' Ableitungen (vorher ' ||
        v_medien || ', ' || v_laeufe || ', ' || v_prot || ', ' || v_abl || ')');

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 99 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_soll IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_soll) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_soll);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    aufraeumen;
    RAISE;
END;
/
