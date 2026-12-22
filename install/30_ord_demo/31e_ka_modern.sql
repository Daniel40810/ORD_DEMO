-- ===========================================================================
-- ORD_DEMO - Stufe 8a / 31e: das Archiv ohne Oracle Multimedia
--
-- KA_MODERN       eine Zeile je Medium (Plan Stufe 8, Entscheidungen 1 bis 3;
--                 Bauplan 8a Nr. 2, 3, 9): der Inhalt als BLOB, alles uebrige
--                 als ein Dokument vom Typ JSON. Kein Typ von ORDSYS, kein
--                 XML-Schema von Oracle Multimedia.
-- KA_MODERN_BILD  eine Zeile je Bild aus KA_ABLEITUNG (Vorschau, Standbild,
--                 Varianten, Wasserzeichen, bearbeitetes XMP) mit derselben
--                 Nummer; ELTERN_ID baut denselben Baum.
-- Beide schreibt KA_MIGRATION (33g).
--
-- Regeln stehen an echten Spalten (KENNUNG, ART, Verweise), keine am JSON:
-- CHECK, virtuelle Spalte und UNIQUE auf Werte im Dokument lassen sich in 21.3
-- anlegen, das erste INSERT endet dann aber mit ORA-00600 [kkdcsaccc2]
-- (doc/pruefung/stufe8.md). Auch NOT NULL steht deshalb nicht am JSON.
--
-- Woran eine veraltete Zeile zu erkennen ist (Sicht KA_MODERNSTAND, 33):
--   PRUEFSUMME    SHA-256 des Inhalts     gegen KA_MEDIUM.PRUEFSUMME
--   KOPF_STAND    Fingerabdruck des Kopfsatzes mit Sammlung und Ort
--   XMP_FASSUNG   Fassung des bearbeiteten XMP, NULL = keine
--   BILDER_STAND  Zahl und Fingerabdruck der Zeilen in KA_ABLEITUNG
--   ORDX_VERSION  andere erste oder zweite Stelle
--   FORM          Aufbau des Dokuments (Zahl in KA_MODERNQUELLE); steigt, wenn
--                 KA_MIGRATION oder ORDX_MODERN das Dokument anders schreiben
--
-- Das Skript laesst sich wiederholen (install.sql, stufe8a_aktualisieren.sql):
-- Was schon da ist, bleibt.
-- ===========================================================================

PROMPT
PROMPT === 31e ORD_DEMO: KA_MODERN, KA_MODERN_BILD ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

DECLARE
  l_n PLS_INTEGER;

  FUNCTION da(p_tabelle VARCHAR2) RETURN BOOLEAN IS
    l_x PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_x FROM all_tables WHERE owner = 'ORD_DEMO' AND table_name = p_tabelle;
    RETURN l_x > 0;
  END da;

  -- Tabelle mit eigenem Namen fuer den LOB der JSON-Spalte; nimmt die Datenbank
  -- diese Angabe neben der fuer INHALT nicht an, ohne sie
  PROCEDURE anlegen(p_tabelle VARCHAR2, p_ddl VARCHAR2, p_json VARCHAR2) IS
  BEGIN
    EXECUTE IMMEDIATE p_ddl || ' ' || p_json;
    DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || ' angelegt');
  EXCEPTION
    WHEN OTHERS THEN
      DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || ': ' || SUBSTR(SQLERRM, 1, 150) || ' - ohne "' || p_json || '"');
      EXECUTE IMMEDIATE p_ddl;
      DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || ' angelegt (LOB der JSON-Spalte ohne eigenen Namen)');
  END anlegen;
BEGIN
  IF NOT da('KA_MODERN') THEN
    anlegen('KA_MODERN', q'[
CREATE TABLE ka_modern (
  medium_id       NUMBER(10)     NOT NULL,
  kennung         VARCHAR2(20)   NOT NULL,
  art             VARCHAR2(10)   NOT NULL,
  inhalt          BLOB,
  dok             JSON,
  pruefsumme      VARCHAR2(64),
  kopf_stand      VARCHAR2(400)  NOT NULL,
  xmp_fassung     NUMBER(10),
  bilder_stand    VARCHAR2(60)   NOT NULL,
  ordx_version    VARCHAR2(20)   NOT NULL,
  hinweise        VARCHAR2(4000),
  dauer_ms        NUMBER(12),
  ueberfuehrt_am  DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_modern_pk         PRIMARY KEY (medium_id),
  CONSTRAINT ka_modern_kennung_uk UNIQUE (kennung),
  CONSTRAINT ka_modern_medium_fk  FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_modern_kennung_ck CHECK (kennung = UPPER(kennung)),
  CONSTRAINT ka_modern_art_ck     CHECK (art IN ('BILD', 'AUDIO', 'VIDEO', 'DOKUMENT'))
)
LOB (inhalt) STORE AS SECUREFILE ka_modern_inhalt_lob (TABLESPACE ord_demo_data)]',
            'JSON (dok) STORE AS ka_modern_dok_lob (TABLESPACE ord_demo_data)');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_MODERN schon da');
  END IF;

  IF NOT da('KA_MODERN_BILD') THEN
    anlegen('KA_MODERN_BILD', q'[
CREATE TABLE ka_modern_bild (
  ableitung_id    NUMBER(10)     NOT NULL,
  medium_id       NUMBER(10)     NOT NULL,
  eltern_id       NUMBER(10),
  art             VARCHAR2(13)   NOT NULL,
  inhalt          BLOB,
  dok             JSON,
  pruefsumme      VARCHAR2(64),
  CONSTRAINT ka_modern_bild_pk        PRIMARY KEY (ableitung_id),
  CONSTRAINT ka_modern_bild_medium_uk UNIQUE (ableitung_id, medium_id),
  CONSTRAINT ka_modern_bild_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_modern (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_modern_bild_eltern_fk FOREIGN KEY (eltern_id, medium_id)
    REFERENCES ka_modern_bild (ableitung_id, medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_modern_bild_eltern_ck CHECK (eltern_id <> ableitung_id),
  CONSTRAINT ka_modern_bild_art_ck    CHECK (art IN ('VORSCHAU', 'STANDBILD', 'VARIANTE', 'WASSERZEICHEN',
                                                     'METADATEN'))
)
LOB (inhalt) STORE AS SECUREFILE ka_modern_bild_inhalt_lob (TABLESPACE ord_demo_data)]',
            'JSON (dok) STORE AS ka_modern_bild_dok_lob (TABLESPACE ord_demo_data)');
    EXECUTE IMMEDIATE 'CREATE INDEX ka_modern_bild_medium_ix ON ka_modern_bild (medium_id)';
    EXECUTE IMMEDIATE 'CREATE INDEX ka_modern_bild_eltern_ix ON ka_modern_bild (eltern_id, medium_id)';
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_MODERN_BILD schon da');
  END IF;

  -- Aufbau des Dokuments (Nachtrag zum ersten Lauf); vorhandene Zeilen haben 1
  SELECT COUNT(*) INTO l_n
    FROM all_tab_columns
   WHERE owner = 'ORD_DEMO' AND table_name = 'KA_MODERN' AND column_name = 'FORM';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE ka_modern ADD (form NUMBER(3) DEFAULT 1)';
    DBMS_OUTPUT.PUT_LINE('  KA_MODERN.FORM angelegt');
  END IF;

  -- KA_LADEN kennt ab 8a den Schritt MODERN
  SELECT COUNT(*) INTO l_n
    FROM all_constraints
   WHERE owner = 'ORD_DEMO' AND constraint_name = 'KA_LADEPROTOKOLL_SCHRITT_CK'
     AND search_condition_vc LIKE '%''MODERN''%';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE ka_ladeprotokoll DROP CONSTRAINT ka_ladeprotokoll_schritt_ck';
    EXECUTE IMMEDIATE q'[ALTER TABLE ka_ladeprotokoll ADD CONSTRAINT ka_ladeprotokoll_schritt_ck
      CHECK (schritt IN ('STAMMDATEN', 'KOPF', 'LADEN', 'PRUEFSUMME', 'ANALYSE', 'VOLL', 'STANDBILD',
                         'VORSCHAU', 'MERKMALE', 'METADATEN', 'TEXT', 'ROH', 'SPEICHERN', 'ABLEITEN', 'MODERN'))]';
    DBMS_OUTPUT.PUT_LINE('  KA_LADEPROTOKOLL: Schritt MODERN erlaubt');
  END IF;
END;
/

COMMENT ON TABLE  ka_modern                  IS 'Kuestenarchiv ohne Oracle Multimedia: Inhalt als BLOB, alles uebrige als JSON (KA_MIGRATION), ab 8a';
COMMENT ON COLUMN ka_modern.medium_id        IS 'Medium in KA_MEDIUM; mit ihm verschwindet die Zeile';
COMMENT ON COLUMN ka_modern.inhalt           IS 'das Original, Byte fuer Byte; NULL, wenn das Medium keinen Inhalt hat';
COMMENT ON COLUMN ka_modern.dok              IS 'alles ueber das Medium: Kopf, datei, technik, metadaten, position, merkmale, text, befunde (doc/pruefung/stufe8a.md)';
COMMENT ON COLUMN ka_modern.pruefsumme       IS 'SHA-256 von INHALT, nach dem Kopieren gerechnet und mit dem Original verglichen';
COMMENT ON COLUMN ka_modern.kopf_stand       IS 'Fingerabdruck des Kopfsatzes beim Ueberfuehren (Sicht KA_MODERNQUELLE)';
COMMENT ON COLUMN ka_modern.xmp_fassung      IS 'Fassung des bearbeiteten XMP beim Ueberfuehren; NULL = keine';
COMMENT ON COLUMN ka_modern.bilder_stand     IS 'Zahl und Fingerabdruck der Ableitungen beim Ueberfuehren (Sicht KA_MODERNQUELLE)';
COMMENT ON COLUMN ka_modern.ordx_version     IS 'ORDX beim Ueberfuehren; andere erste oder zweite Stelle = veraltet';
COMMENT ON COLUMN ka_modern.form             IS 'Aufbau des Dokuments beim Ueberfuehren (Sicht KA_MODERNQUELLE)';
COMMENT ON COLUMN ka_modern.hinweise         IS 'was beim Ueberfuehren auffiel; NULL = nichts';
COMMENT ON TABLE  ka_modern_bild             IS 'Kuestenarchiv ohne Oracle Multimedia: Vorschau, Standbild und Ableitungen als BLOB mit JSON, ab 8a';
COMMENT ON COLUMN ka_modern_bild.ableitung_id IS 'dieselbe Nummer wie in KA_ABLEITUNG';
COMMENT ON COLUMN ka_modern_bild.eltern_id   IS 'Bild, aus dem dieses gerechnet ist; NULL = das Original';
COMMENT ON COLUMN ka_modern_bild.dok         IS 'bezeichnung, herkunft, rezept, befehl, wasserzeichen, datei, technik, hinweise';
COMMENT ON COLUMN ka_modern_bild.pruefsumme  IS 'SHA-256 von INHALT, nach dem Kopieren gerechnet; NULL = ohne Inhalt';
COMMENT ON COLUMN ka_ladeprotokoll.schritt   IS 'STAMMDATEN, KOPF, LADEN, PRUEFSUMME, ANALYSE, VOLL, STANDBILD, VORSCHAU (ab 5c), MERKMALE (ab 6b), METADATEN (ab 7b), TEXT (ab 7c), ROH, SPEICHERN, ABLEITEN (ab 5c), MODERN (ab 8a)';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
