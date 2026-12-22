-- ===========================================================================
-- ORD_DEMO - Stufe 4d / 97: Selbsttest KA_LADEN fuer den Lade-Leitstand
-- (als ORD_DEMO)
--
-- SCHEMA     neue Spalten (HERKUNFT, QUELLE, GEPLANT, ABBRUCH_AM, SITZUNG),
--            ka_laden.stand = 8a, Medien des Manifests mit HERKUNFT MANIFEST
-- AUSWAHL    anzahl und auswahl gegen das Manifest (alle, F0%, nichts)
-- HINZU      eine Kopie von B01 als hinzugefuegtes Bild: Kennung M<id>,
--            HERKUNFT, Art aus ORDX, ANALYSIERT, Dublette von B01, Quelle
--            ohne Typ mit Dateiname, Attribute wie B01, KA_ROH, eigener Lauf
--            (Quelle HINZUGEFUEGT, geplant 1, Schritte); genau eine ID aus
--            KA_MEDIUM_SEQ je Medium (ab 5c); ein Text als
--            Dokument; Fehler: Sammlung unbekannt (ORA-20802, kein Lauf),
--            kein Inhalt (ORA-20807), Tiefe (ORA-20800)
-- LAUF       abbrechen ohne laufenden Lauf aendert nichts; abbrechen setzt
--            ABBRUCH_AM; ein LAEUFT ohne lebende Sitzung (und einer der
--            eigenen Sitzung) wird beim naechsten Lauf ABGEBROCHEN
-- ENTFERNEN  Medium des Manifests: ORA-20806, bleibt; hinzugefuegtes:
--            weg mit Detailzeile, KA_ROH und Ableitungen; zweimal: ORA-20809
-- AUFRAEUMEN alles, was der Teil anlegt, ist danach wieder weg (Medien,
--            Laeufe, Protokoll) - Zaehlung vorher = nachher
--
-- KA_LADEN schreibt fest (wie ein Lauf). Der Teil beginnt deshalb mit
-- ROLLBACK und raeumt am Ende selbst auf. Waehrenddessen darf kein Lauf in
-- einer anderen Sitzung laufen (dann ORA-20805). Ohne geladenes Archiv
-- (kein B01) entfallen die Bild-Tests mit einer INFO-Zeile.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 97 Selbsttest Stufe 4d: KA_LADEN fuer den Lade-Leitstand ===
DECLARE
  c_sep     CONSTANT VARCHAR2(1)  := CHR(31);
  c_dir     CONSTANT VARCHAR2(30) := 'ORD_DEMO_MEDIEN';
  c_bild    CONSTANT VARCHAR2(40) := 'teil97_b01_kopie.jpg';
  c_text    CONSTANT VARCHAR2(40) := 'teil97_notiz.txt';
  c_tot     CONSTANT VARCHAR2(30) := 'ORD97TOT';

  l_zeilen   SYS.ODCIVARCHAR2LIST := SYS.ODCIVARCHAR2LIST();
  l_ok       PLS_INTEGER := 0;
  l_fehl     PLS_INTEGER := 0;
  l_info     PLS_INTEGER := 0;
  l_cur      SYS_REFCURSOR;
  l_manifest CLOB;
  l_t0       TIMESTAMP;
  l_text     VARCHAR2(4000);
  l_soll     VARCHAR2(4000);
  l_n        NUMBER;
  l_n2       NUMBER;
  l_n3       NUMBER;
  l_seq      NUMBER;

  -- Zaehlung vorher
  v_medien   NUMBER;
  v_laeufe   NUMBER;
  v_prot     NUMBER;
  v_lauf_max NUMBER;

  -- B01 als Vorlage
  b_id       NUMBER;
  b_samml    VARCHAR2(30);
  b_ort      VARCHAR2(30);
  b_sha      VARCHAR2(64);
  b_breite   NUMBER;
  b_hoehe    NUMBER;

  -- angelegt von diesem Teil (zum Aufraeumen)
  k_bild     VARCHAR2(20);
  k_text     VARCHAR2(20);
  f_tot      NUMBER;
  f_eigen    NUMBER;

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

  PROCEDURE manifest_laden IS
    l_ziel  INTEGER := 1;
    l_quell INTEGER := 1;
    l_ctx   INTEGER := DBMS_LOB.DEFAULT_LANG_CTX;
    l_warn  INTEGER;
    l_datei BFILE := BFILENAME(c_dir, 'manifest.json');
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_manifest, TRUE);
    DBMS_LOB.FILEOPEN(l_datei, DBMS_LOB.FILE_READONLY);
    DBMS_LOB.LOADCLOBFROMFILE(l_manifest, l_datei, DBMS_LOB.LOBMAXSIZE, l_ziel, l_quell,
                              NLS_CHARSET_ID('AL32UTF8'), l_ctx, l_warn);
    DBMS_LOB.FILECLOSE(l_datei);
  END manifest_laden;

  -- Kennungen des Manifests (ohne Pruefvarianten) zu einem LIKE-Muster
  FUNCTION soll_auswahl(p_filter VARCHAR2) RETURN VARCHAR2 IS
    l VARCHAR2(32767);
  BEGIN
    FOR m IN (SELECT j.id
                FROM JSON_TABLE(l_manifest, '$.medien[*]'
                       COLUMNS (nr       FOR ORDINALITY,
                                id       VARCHAR2(20) PATH '$.id',
                                variante VARCHAR2(5)  PATH '$.variante')) j
               WHERE NVL(j.variante, 'false') = 'false'
                 AND (p_filter IS NULL OR j.id LIKE UPPER(p_filter))
               ORDER BY j.nr) LOOP
      l := l || CASE WHEN l IS NOT NULL THEN ',' END || m.id;
    END LOOP;
    RETURN l;
  END soll_auswahl;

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

  -- hinzugefuegtes Medium entfernen (beim Aufraeumen; Fehler zaehlen nicht)
  PROCEDURE weg(p_kennung VARCHAR2) IS
  BEGIN
    IF p_kennung IS NOT NULL THEN
      ka_laden.entfernen(p_kennung);
    END IF;
  EXCEPTION
    WHEN OTHERS THEN
      NULL;
  END weg;

BEGIN
  l_t0 := SYSTIMESTAMP;
  ROLLBACK;   -- KA_LADEN schreibt fest: nichts aus frueheren Teilen mitnehmen

  SELECT COUNT(*) INTO v_medien FROM ka_medium;
  SELECT COUNT(*), NVL(MAX(lauf_id), 0) INTO v_laeufe, v_lauf_max FROM ka_ladelauf;
  SELECT COUNT(*) INTO v_prot FROM ka_ladeprotokoll;

  -- ------------------------------------------------------------- SCHEMA
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM user_tab_columns
     WHERE (table_name, column_name) IN (('KA_MEDIUM', 'HERKUNFT'), ('KA_LADELAUF', 'QUELLE'),
                                         ('KA_LADELAUF', 'GEPLANT'), ('KA_LADELAUF', 'ABBRUCH_AM'),
                                         ('KA_LADELAUF', 'SITZUNG'));
    SELECT COUNT(*) INTO l_n2
      FROM user_objects
     WHERE object_name = 'KA_LADEN' AND object_type IN ('PACKAGE', 'PACKAGE BODY') AND status = 'VALID';
    l_text := ka_laden.stand;
    melde('SCHEMA', 'Spalten aus 4d, KA_LADEN mit Stand 8a', l_n = 5 AND l_n2 = 2 AND gleich(l_text, '8a'),
          l_n || ' von 5 Spalten, Paket gueltig ' || l_n2 || '/2, Stand ' || l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'Spalten aus 4d, KA_LADEN mit Stand 8a', FALSE, SQLERRM);
  END;

  BEGIN
    SELECT COUNT(CASE WHEN herkunft = 'MANIFEST' THEN 1 END),
           COUNT(CASE WHEN herkunft = 'HINZUGEFUEGT' THEN 1 END),
           COUNT(CASE WHEN herkunft = 'HINZUGEFUEGT' AND kennung NOT LIKE 'M%' THEN 1 END)
      INTO l_n, l_n2, l_n3
      FROM ka_medium;
    melde('SCHEMA', 'HERKUNFT: Manifest oder hinzugefuegt (M...)', l_n3 = 0,
          l_n || ' aus dem Manifest, ' || l_n2 || ' hinzugefuegt');
  EXCEPTION
    WHEN OTHERS THEN
      melde('SCHEMA', 'HERKUNFT: Manifest oder hinzugefuegt (M...)', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------ AUSWAHL
  BEGIN
    manifest_laden;
    l_soll := soll_auswahl(NULL);
    l_text := ka_laden.auswahl;
    melde('AUSWAHL', 'auswahl/anzahl: alle Medien des Manifests',
          gleich(l_text, l_soll) AND ka_laden.anzahl = LENGTH(l_soll) - LENGTH(REPLACE(l_soll, ',')) + 1,
          ka_laden.anzahl || ' Medien, ' || SUBSTR(l_text, 1, 60) || ' ...');
    l_soll := soll_auswahl('F0%');
    l_text := ka_laden.auswahl('f0%');
    melde('AUSWAHL', 'auswahl(''f0%''): Kennungen in Ladereihenfolge', gleich(l_text, l_soll),
          NVL(l_text, '(leer)') || CASE WHEN NOT gleich(l_text, l_soll) THEN ', soll ' || l_soll END);
    melde('AUSWAHL', 'auswahl/anzahl ohne Treffer', ka_laden.auswahl('XYZ%') IS NULL
          AND ka_laden.anzahl('XYZ%') = 0, 'NULL und 0');
  EXCEPTION
    WHEN OTHERS THEN
      melde('AUSWAHL', 'auswahl und anzahl', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------- LAUF (1)
  BEGIN
    SELECT COUNT(*) INTO l_n FROM ka_ladelauf WHERE abbruch_am IS NOT NULL;
    ka_laden.abbrechen;
    SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf WHERE abbruch_am IS NOT NULL;
    melde('LAUF', 'abbrechen ohne laufenden Lauf aendert nichts', l_n = l_n2,
          l_n2 || ' Laeufe mit Abbruchwunsch');
  EXCEPTION
    WHEN OTHERS THEN
      melde('LAUF', 'abbrechen ohne laufenden Lauf aendert nichts', FALSE, SQLERRM);
  END;

  -- zwei Laeufe, die nur noch auf dem Papier laufen: einer einer Sitzung, die
  -- es nicht gibt, einer dieser Sitzung
  BEGIN
    f_tot := ka_ladelauf_seq.NEXTVAL;
    INSERT INTO ka_ladelauf (lauf_id, filter, tiefe, status, quelle, sitzung)
    VALUES (f_tot, 'TEIL97', 'STRUKTUR', 'LAEUFT', 'MANIFEST', c_tot);
    f_eigen := ka_ladelauf_seq.NEXTVAL;
    INSERT INTO ka_ladelauf (lauf_id, filter, tiefe, status, quelle, sitzung)
    VALUES (f_eigen, 'TEIL97', 'STRUKTUR', 'LAEUFT', 'MANIFEST', DBMS_SESSION.UNIQUE_SESSION_ID);
    COMMIT;
    ka_laden.abbrechen(f_tot);
    SELECT COUNT(*) INTO l_n FROM ka_ladelauf WHERE lauf_id = f_tot AND abbruch_am IS NOT NULL;
    SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf WHERE lauf_id = f_eigen AND abbruch_am IS NOT NULL;
    melde('LAUF', 'abbrechen(lauf): nur dieser Lauf', l_n = 1 AND l_n2 = 0,
          'Lauf ' || f_tot || ' ABBRUCH_AM gesetzt, Lauf ' || f_eigen || ' nicht');
  EXCEPTION
    WHEN OTHERS THEN
      ROLLBACK;
      melde('LAUF', 'abbrechen(lauf): nur dieser Lauf', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------- HINZU
  BEGIN
    SELECT k.medium_id, s.kuerzel, o.kuerzel, k.pruefsumme, b.bild.width, b.bild.height
      INTO b_id, b_samml, b_ort, b_sha, b_breite, b_hoehe
      FROM ka_medium k
      JOIN ka_sammlung s ON s.sammlung_id = k.sammlung_id
      LEFT JOIN ka_ort o ON o.ort_id = k.ort_id
      JOIN ka_bild b     ON b.medium_id = k.medium_id
     WHERE k.kennung = 'B01';
  EXCEPTION
    WHEN NO_DATA_FOUND THEN
      b_id := NULL;
  END;

  IF b_id IS NULL THEN
    melde('HINZU', 'Bild hinzufuegen (Kopie von B01)', NULL,
          'B01 nicht geladen - erst @install/laden.sql; Bild-Tests entfallen');
  ELSE
    DECLARE
      l_blob  BLOB;
      l_id    NUMBER;
      l_art   VARCHAR2(10);
      l_st    VARCHAR2(12);
      l_her   VARCHAR2(12);
      l_dub   NUMBER;
      l_meld  VARCHAR2(4000);
      l_sha   VARCHAR2(64);
      l_bild  ORDSYS.ORDImage;
      l_roh   NUMBER;
      l_lauf  ka_ladelauf%ROWTYPE;
      l_sch   VARCHAR2(4000);
    BEGIN
      DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
      SELECT DBMS_LOB.GETLENGTH(b.bild.source.localData) INTO l_n FROM ka_bild b WHERE b.medium_id = b_id;
      FOR q IN (SELECT b.bild.source.localData AS d FROM ka_bild b WHERE b.medium_id = b_id) LOOP
        DBMS_LOB.COPY(l_blob, q.d, l_n);
      END LOOP;
      -- NOCACHE: LAST_NUMBER ist die naechste Nummer
      SELECT last_number INTO l_seq FROM user_sequences WHERE sequence_name = 'KA_MEDIUM_SEQ';
      k_bild := ka_laden.hinzufuegen(l_blob, 'C:\irgendwo\' || c_bild, 'Selbsttest 97: Kopie von B01',
                                     b_samml, b_ort, DATE '2026-12-21', 'Selbsttest, Kopie',
                                     'angelegt und entfernt von Teil 97');
      DBMS_LOB.FREETEMPORARY(l_blob);
      SELECT last_number - l_seq INTO l_n FROM user_sequences WHERE sequence_name = 'KA_MEDIUM_SEQ';
      melde('HINZU', 'genau eine ID aus KA_MEDIUM_SEQ', l_n = 1, l_n || ' Nummern verbraucht');

      SELECT k.medium_id, k.art, k.status, k.herkunft, k.dublette_von, k.meldung, k.pruefsumme
        INTO l_id, l_art, l_st, l_her, l_dub, l_meld, l_sha
        FROM ka_medium k
       WHERE k.kennung = k_bild;
      melde('HINZU', 'Kennung M<medium_id>, HERKUNFT HINZUGEFUEGT',
            gleich(k_bild, 'M' || l_id) AND gleich(l_her, 'HINZUGEFUEGT'),
            k_bild || ', medium_id ' || l_id || ', Herkunft ' || l_her);
      melde('HINZU', 'Art aus ORDX (BILD), Status ANALYSIERT', gleich(l_art, 'BILD') AND gleich(l_st, 'ANALYSIERT'),
            l_art || ', ' || l_st);
      melde('HINZU', 'Dublette von B01 (gleicher SHA-256)',
            ja(l_dub = b_id) AND gleich(l_sha, b_sha) AND INSTR(l_meld, 'Dublette von B01') > 0,
            'dublette_von ' || l_dub || ', Meldung: ' || l_meld);

      SELECT b.bild INTO l_bild FROM ka_bild b WHERE b.medium_id = l_id;
      melde('HINZU', 'Quelle ohne Typ, srcName = Dateiname, lokal',
            l_bild.source.srcType IS NULL AND l_bild.source.srcLocation IS NULL
            AND gleich(l_bild.source.srcName, c_bild) AND ja(l_bild.source.local = 1),
            'srcType ' || NVL(l_bild.source.srcType, 'NULL') || ', srcName ' || l_bild.source.srcName ||
            ', local ' || l_bild.source.local);
      melde('HINZU', 'Attribute wie B01, Inhalt in KA_ROH',
            ja(l_bild.width = b_breite) AND ja(l_bild.height = b_hoehe),
            l_bild.width || 'x' || l_bild.height || ' ' || l_bild.fileFormat);
      SELECT COUNT(*) INTO l_roh FROM ka_roh WHERE medium_id = l_id;
      IF l_roh <> 1 THEN
        melde('HINZU', 'KA_ROH: eine Zeile', FALSE, l_roh || ' Zeilen');
      END IF;

      SELECT * INTO l_lauf
        FROM ka_ladelauf
       WHERE lauf_id = (SELECT MAX(lauf_id) FROM ka_ladelauf WHERE quelle = 'HINZUGEFUEGT' AND filter = c_bild);
      SELECT LISTAGG(schritt, ',') WITHIN GROUP (ORDER BY protokoll_id) INTO l_sch
        FROM ka_ladeprotokoll WHERE lauf_id = l_lauf.lauf_id;
      melde('HINZU', 'eigener Lauf: HINZUGEFUEGT, geplant 1, FERTIG',
            gleich(l_lauf.status, 'FERTIG') AND ja(l_lauf.geplant = 1) AND ja(l_lauf.anzahl = 1)
            AND ja(l_lauf.dubletten = 1) AND l_lauf.sitzung IS NOT NULL
            AND gleich(l_sch, 'KOPF,LADEN,PRUEFSUMME,ANALYSE,VORSCHAU,MERKMALE,METADATEN,ROH,SPEICHERN,MODERN'),
            'Lauf ' || l_lauf.lauf_id || ' ' || l_lauf.status || ', Filter ' || l_lauf.filter || ', geplant ' ||
            l_lauf.geplant || ', Schritte ' || l_sch);
    EXCEPTION
      WHEN OTHERS THEN
        melde('HINZU', 'Bild hinzufuegen (Kopie von B01)', FALSE, SQLERRM);
    END;
  END IF;

  -- Text als Dokument; der Lauf dazu raeumt die beiden Papier-Laeufe ab
  DECLARE
    l_blob BLOB;
    l_raw  RAW(200) := UTL_RAW.CAST_TO_RAW('Moewen ueber dem Watt bei Westerhever.' || CHR(10) ||
                                           'Notiz aus dem Selbsttest 97.' || CHR(10));
    l_art  VARCHAR2(10);
    l_st   VARCHAR2(12);
    l_dok  NUMBER;
  BEGIN
    DBMS_LOB.CREATETEMPORARY(l_blob, TRUE);
    DBMS_LOB.WRITEAPPEND(l_blob, UTL_RAW.LENGTH(l_raw), l_raw);
    SELECT kuerzel INTO l_text FROM (SELECT kuerzel FROM ka_sammlung ORDER BY reihenfolge, sammlung_id)
     WHERE ROWNUM = 1;
    k_text := ka_laden.hinzufuegen(l_blob, c_text, NULL, l_text);
    DBMS_LOB.FREETEMPORARY(l_blob);
    SELECT k.art, k.status, (SELECT COUNT(*) FROM ka_dokument d WHERE d.medium_id = k.medium_id), k.titel
      INTO l_art, l_st, l_dok, l_text
      FROM ka_medium k WHERE k.kennung = k_text;
    melde('HINZU', 'Text: Art DOKUMENT, Titel = Dateiname',
          gleich(l_art, 'DOKUMENT') AND gleich(l_st, 'ANALYSIERT') AND l_dok = 1 AND gleich(l_text, c_text),
          k_text || ': ' || l_art || ', ' || l_st);
  EXCEPTION
    WHEN OTHERS THEN
      melde('HINZU', 'Text: Art DOKUMENT, Titel = Dateiname', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------- LAUF (2)
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM ka_ladelauf
     WHERE lauf_id IN (f_tot, f_eigen) AND status = 'ABGEBROCHEN'
       AND meldung LIKE 'Lauf ohne Abschluss%' AND beendet_am IS NOT NULL;
    melde('LAUF', 'LAEUFT ohne lebende Sitzung -> ABGEBROCHEN', l_n = 2,
          l_n || ' von 2 (fremde Sitzung ' || c_tot || ', eigene Sitzung)');
  EXCEPTION
    WHEN OTHERS THEN
      melde('LAUF', 'LAEUFT ohne lebende Sitzung -> ABGEBROCHEN', FALSE, SQLERRM);
  END;

  -- ------------------------------------------------------------- Fehler
  DECLARE
    l_wirft BOOLEAN;
  BEGIN
    SELECT COUNT(*) INTO l_n FROM ka_ladelauf;
    l_wirft := wirft('DECLARE k VARCHAR2(20); b BLOB; BEGIN DBMS_LOB.CREATETEMPORARY(b, TRUE); ' ||
                     'DBMS_LOB.WRITEAPPEND(b, 2, HEXTORAW(''4142'')); ' ||
                     'k := ka_laden.hinzufuegen(b, ''x.txt'', ''x'', ''GIBTESNICHT''); END;', -20802, l_text);
    SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf;
    melde('HINZU', 'Sammlung unbekannt: ORA-20802, kein Lauf', l_wirft AND l_n = l_n2, l_text);
  EXCEPTION
    WHEN OTHERS THEN
      melde('HINZU', 'Sammlung unbekannt: ORA-20802, kein Lauf', FALSE, SQLERRM);
  END;
  melde('HINZU', 'ohne Inhalt: ORA-20807',
        wirft('DECLARE k VARCHAR2(20); BEGIN k := ka_laden.hinzufuegen(NULL, ''x.txt'', ''x'', ''X''); END;',
              -20807, l_text), l_text);
  melde('HINZU', 'Tiefe unbekannt: ORA-20800',
        wirft('DECLARE k VARCHAR2(20); b BLOB; BEGIN DBMS_LOB.CREATETEMPORARY(b, TRUE); ' ||
              'k := ka_laden.hinzufuegen(b, ''x.txt'', ''x'', ''X'', p_tiefe => ''tief''); END;', -20800, l_text),
        l_text);

  -- ---------------------------------------------------------- ENTFERNEN
  IF b_id IS NOT NULL THEN
    DECLARE
      l_wirft BOOLEAN;
    BEGIN
      l_wirft := wirft('BEGIN ka_laden.entfernen(''b01''); END;', -20806, l_text);
      SELECT COUNT(*) INTO l_n FROM ka_medium WHERE kennung = 'B01';
      melde('ENTFERNEN', 'Medium des Manifests: ORA-20806, bleibt', l_wirft AND l_n = 1, l_text);
    END;
  END IF;
  IF k_bild IS NOT NULL THEN
    BEGIN
      SELECT medium_id INTO l_n FROM ka_medium WHERE kennung = k_bild;
      ka_laden.entfernen(LOWER(k_bild));
      SELECT (SELECT COUNT(*) FROM ka_medium WHERE medium_id = l_n) +
             (SELECT COUNT(*) FROM ka_bild WHERE medium_id = l_n) +
             (SELECT COUNT(*) FROM ka_roh WHERE medium_id = l_n) +
             (SELECT COUNT(*) FROM ka_ableitung WHERE medium_id = l_n)
        INTO l_n2 FROM dual;
      melde('ENTFERNEN', 'hinzugefuegtes Medium: weg mit Detail und KA_ROH', l_n2 = 0,
            k_bild || ' entfernt, ' || l_n2 || ' Zeilen uebrig');
      melde('ENTFERNEN', 'noch einmal: ORA-20809',
            wirft('BEGIN ka_laden.entfernen(''' || k_bild || '''); END;', -20809, l_text), l_text);
      k_bild := NULL;
    EXCEPTION
      WHEN OTHERS THEN
        melde('ENTFERNEN', 'hinzugefuegtes Medium: weg mit Detail und KA_ROH', FALSE, SQLERRM);
    END;
  END IF;

  -- --------------------------------------------------------- AUFRAEUMEN
  ROLLBACK;
  weg(k_bild);
  weg(k_text);
  DELETE FROM ka_ladelauf
   WHERE lauf_id > v_lauf_max
     AND (lauf_id IN (f_tot, f_eigen) OR (quelle = 'HINZUGEFUEGT' AND filter IN (c_bild, c_text)));
  COMMIT;
  SELECT COUNT(*) INTO l_n FROM ka_medium;
  SELECT COUNT(*) INTO l_n2 FROM ka_ladelauf;
  SELECT COUNT(*) INTO l_n3 FROM ka_ladeprotokoll;
  melde('AUFRAEUMEN', 'Medien, Laeufe, Protokoll wie vorher',
        l_n = v_medien AND l_n2 = v_laeufe AND l_n3 = v_prot,
        l_n || ' Medien, ' || l_n2 || ' Laeufe, ' || l_n3 || ' Protokollzeilen (vorher ' || v_medien ||
        ', ' || v_laeufe || ', ' || v_prot || ')');

  DBMS_OUTPUT.PUT_LINE(RPAD('-', 110, '-'));
  DBMS_OUTPUT.PUT_LINE('Tests: ' || (l_ok + l_fehl + l_info) || '   OK: ' || l_ok ||
                       '   FEHLER: ' || l_fehl || '   INFO: ' || l_info ||
                       '   (' || TO_CHAR(ms_seit(l_t0) / 1000, 'FM99990D0') || ' s)' ||
                       CASE WHEN l_fehl = 0 THEN '   -> Teil 97 bestanden' END);

  OPEN l_cur FOR
    SELECT ROWNUM AS nr,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 1) AS bereich,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 2) AS test,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 3) AS status,
           REGEXP_SUBSTR(column_value, '[^' || CHR(31) || ']+', 1, 4) AS meldung
      FROM TABLE(l_zeilen);
  DBMS_SQL.RETURN_RESULT(l_cur);

  IF l_manifest IS NOT NULL AND DBMS_LOB.ISTEMPORARY(l_manifest) = 1 THEN
    DBMS_LOB.FREETEMPORARY(l_manifest);
  END IF;
EXCEPTION
  WHEN OTHERS THEN
    ROLLBACK;
    weg(k_bild);
    weg(k_text);
    RAISE;
END;
/
