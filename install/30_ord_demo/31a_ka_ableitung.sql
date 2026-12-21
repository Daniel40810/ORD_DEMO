-- ===========================================================================
-- ORD_DEMO - Stufe 5c / 31a: Tabelle KA_ABLEITUNG (Ableitungsbaum)
--
-- Eine Zeile je Bild, das ORDX aus einem Medium gerechnet hat, mit seiner
-- Herkunft: woraus (ELTERN_ID, NULL = das Original), womit (BEFEHL der
-- Process-Sprache oder Text- bzw. Bild-Wasserzeichen) und mit welchem
-- Ergebnis. Die Sicht KA_ABLEITUNGSBAUM (33) zeigt den Baum und ob eine
-- Ableitung noch zu ihren Eltern passt; rechnen laesst das Paket KA_ABLEITEN
-- (33a).
--
-- ART        ABLAGE               wer legt sie an
-- VORSCHAU   KA_BILD.VORSCHAU     KA_LADEN (Bilder)
--            KA_ABLEITUNG         KA_LADEN (Filme, aus dem Standbild)
-- STANDBILD  KA_VIDEO.STANDBILD   KA_LADEN (Bild 1 des Films)
-- VARIANTE   KA_ABLEITUNG         Rezept (DEMO) oder eigene (EIGEN)
-- WASSERZEICHEN  KA_ABLEITUNG     Rezept (DEMO) oder eigene (EIGEN)
-- Vorschau und Standbild behalten ihren Platz aus Stufe 1; die Zeile hier
-- haelt dazu nur Herkunft und Befehl, der Inhalt liegt nicht doppelt.
--
-- Baum: Der Fremdschluessel (ELTERN_ID, MEDIUM_ID) zeigt auf dieselbe
-- Tabelle - ein Kind kann so nur unter einer Ableitung desselben Mediums
-- haengen. Loeschen nimmt den Teilbaum mit (ON DELETE CASCADE).
--
-- Das Skript laesst sich wiederholen (install.sql und
-- stufe5_aktualisieren.sql benutzen es beide): Was schon da ist, bleibt.
-- Es ruestet auch die Spalten aus dem Nachtrag 4d nach (HERKUNFT, QUELLE,
-- GEPLANT, ABBRUCH_AM, SITZUNG), falls die Datenbank ihn nicht hat.
-- ===========================================================================

PROMPT
PROMPT === 31a ORD_DEMO: Tabelle KA_ABLEITUNG ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

DECLARE
  l_n PLS_INTEGER;

  PROCEDURE spalte(p_tabelle VARCHAR2, p_spalte VARCHAR2, p_ddl VARCHAR2) IS
    l_da PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_da
      FROM all_tab_columns
     WHERE owner = 'ORD_DEMO' AND table_name = p_tabelle AND column_name = p_spalte;
    IF l_da = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE ' || p_tabelle || ' ADD (' || p_ddl || ')';
      DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || '.' || p_spalte || ' (aus 4d) angelegt');
    END IF;
  END spalte;

  PROCEDURE regel(p_tabelle VARCHAR2, p_name VARCHAR2, p_ddl VARCHAR2) IS
    l_da PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_da
      FROM all_constraints
     WHERE owner = 'ORD_DEMO' AND table_name = p_tabelle AND constraint_name = p_name;
    IF l_da = 0 THEN
      EXECUTE IMMEDIATE 'ALTER TABLE ' || p_tabelle || ' ADD CONSTRAINT ' || p_name || ' ' || p_ddl;
    END IF;
  END regel;
BEGIN
  spalte('KA_MEDIUM', 'HERKUNFT', 'herkunft VARCHAR2(12) DEFAULT ''MANIFEST'' NOT NULL');
  regel('KA_MEDIUM', 'KA_MEDIUM_HERKUNFT_CK', 'CHECK (herkunft IN (''MANIFEST'', ''HINZUGEFUEGT''))');
  spalte('KA_LADELAUF', 'QUELLE', 'quelle VARCHAR2(12) DEFAULT ''MANIFEST'' NOT NULL');
  spalte('KA_LADELAUF', 'GEPLANT', 'geplant NUMBER(6)');
  spalte('KA_LADELAUF', 'ABBRUCH_AM', 'abbruch_am TIMESTAMP');
  spalte('KA_LADELAUF', 'SITZUNG', 'sitzung VARCHAR2(30)');
  regel('KA_LADELAUF', 'KA_LADELAUF_QUELLE_CK', 'CHECK (quelle IN (''MANIFEST'', ''HINZUGEFUEGT''))');

  SELECT COUNT(*) INTO l_n
    FROM all_sequences
   WHERE sequence_owner = 'ORD_DEMO' AND sequence_name = 'KA_ABLEITUNG_SEQ';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE 'CREATE SEQUENCE ka_ableitung_seq START WITH 1 INCREMENT BY 1 NOCACHE';
    DBMS_OUTPUT.PUT_LINE('  KA_ABLEITUNG_SEQ angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_ABLEITUNG_SEQ schon da');
  END IF;

  SELECT COUNT(*) INTO l_n
    FROM all_tables
   WHERE owner = 'ORD_DEMO' AND table_name = 'KA_ABLEITUNG';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE q'[
CREATE TABLE ka_ableitung (
  ableitung_id      NUMBER(10)     NOT NULL,
  medium_id         NUMBER(10)     NOT NULL,
  eltern_id         NUMBER(10),
  art               VARCHAR2(13)   NOT NULL,
  bezeichnung       VARCHAR2(200)  NOT NULL,
  herkunft          VARCHAR2(6)    DEFAULT 'EIGEN' NOT NULL,
  rezept            VARCHAR2(10),
  befehl            VARCHAR2(4000),
  wz_text           VARCHAR2(1000),
  wz_medium_id      NUMBER(10),
  wz_eigenschaften  VARCHAR2(4000),
  ablage            VARCHAR2(20)   DEFAULT 'KA_ABLEITUNG' NOT NULL,
  bild              ORDSYS.ORDImage,
  pruefsumme        VARCHAR2(64),
  eltern_pruefsumme VARCHAR2(64),
  wz_pruefsumme     VARCHAR2(64),
  hinweise          VARCHAR2(4000),
  wz_logging        VARCHAR2(4000),
  ordx_version      VARCHAR2(20),
  dauer_ms          NUMBER(12),
  benutzer          VARCHAR2(128)  DEFAULT USER NOT NULL,
  angelegt_am       DATE           DEFAULT SYSDATE NOT NULL,
  gerechnet_am      DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_ableitung_pk          PRIMARY KEY (ableitung_id),
  CONSTRAINT ka_ableitung_medium_uk   UNIQUE (ableitung_id, medium_id),
  CONSTRAINT ka_ableitung_rezept_uk   UNIQUE (rezept),
  CONSTRAINT ka_ableitung_medium_fk   FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_ableitung_eltern_fk   FOREIGN KEY (eltern_id, medium_id)
    REFERENCES ka_ableitung (ableitung_id, medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_ableitung_wz_fk       FOREIGN KEY (wz_medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE SET NULL,
  CONSTRAINT ka_ableitung_eltern_ck   CHECK (eltern_id <> ableitung_id),
  CONSTRAINT ka_ableitung_art_ck      CHECK (art IN ('VORSCHAU', 'STANDBILD', 'VARIANTE', 'WASSERZEICHEN')),
  CONSTRAINT ka_ableitung_herkunft_ck CHECK (
       (art IN ('VORSCHAU', 'STANDBILD') AND herkunft = 'LADER' AND rezept IS NULL)
    OR (art IN ('VARIANTE', 'WASSERZEICHEN') AND herkunft = 'EIGEN' AND rezept IS NULL)
    OR (art IN ('VARIANTE', 'WASSERZEICHEN') AND herkunft = 'DEMO' AND rezept IS NOT NULL)),
  CONSTRAINT ka_ableitung_ablage_ck   CHECK (
       (art = 'STANDBILD' AND ablage = 'KA_VIDEO.STANDBILD')
    OR (art = 'VORSCHAU' AND ablage IN ('KA_BILD.VORSCHAU', 'KA_ABLEITUNG'))
    OR (art IN ('VARIANTE', 'WASSERZEICHEN') AND ablage = 'KA_ABLEITUNG')),
  CONSTRAINT ka_ableitung_befehl_ck   CHECK (
       (art IN ('VORSCHAU', 'VARIANTE') AND befehl IS NOT NULL AND wz_text IS NULL AND wz_pruefsumme IS NULL)
    OR (art = 'STANDBILD' AND befehl IS NULL AND wz_text IS NULL AND wz_pruefsumme IS NULL)
    OR (art = 'WASSERZEICHEN' AND befehl IS NULL AND wz_text IS NOT NULL AND wz_pruefsumme IS NULL)
    OR (art = 'WASSERZEICHEN' AND befehl IS NULL AND wz_text IS NULL AND wz_pruefsumme IS NOT NULL))
)
LOB (bild.source.localData) STORE AS SECUREFILE ka_ableitung_bild_lob (TABLESPACE ord_demo_data)]';
    EXECUTE IMMEDIATE 'CREATE INDEX ka_ableitung_medium_ix ON ka_ableitung (medium_id)';
    EXECUTE IMMEDIATE 'CREATE INDEX ka_ableitung_eltern_ix ON ka_ableitung (eltern_id, medium_id)';
    EXECUTE IMMEDIATE 'CREATE INDEX ka_ableitung_wz_ix     ON ka_ableitung (wz_medium_id)';
    -- je Medium hoechstens eine Vorschau und ein Standbild
    EXECUTE IMMEDIATE q'[CREATE UNIQUE INDEX ka_ableitung_vorschau_uk
      ON ka_ableitung (CASE WHEN art = 'VORSCHAU' THEN medium_id END)]';
    EXECUTE IMMEDIATE q'[CREATE UNIQUE INDEX ka_ableitung_standbild_uk
      ON ka_ableitung (CASE WHEN art = 'STANDBILD' THEN medium_id END)]';
    DBMS_OUTPUT.PUT_LINE('  KA_ABLEITUNG angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_ABLEITUNG schon da');
  END IF;

  -- KA_LADEN kennt ab 5c die Schritte VORSCHAU und ABLEITEN
  SELECT COUNT(*) INTO l_n
    FROM all_constraints
   WHERE owner = 'ORD_DEMO' AND constraint_name = 'KA_LADEPROTOKOLL_SCHRITT_CK'
     AND search_condition_vc LIKE '%VORSCHAU%';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE ka_ladeprotokoll DROP CONSTRAINT ka_ladeprotokoll_schritt_ck';
    EXECUTE IMMEDIATE q'[ALTER TABLE ka_ladeprotokoll ADD CONSTRAINT ka_ladeprotokoll_schritt_ck
      CHECK (schritt IN ('STAMMDATEN', 'KOPF', 'LADEN', 'PRUEFSUMME', 'ANALYSE', 'VOLL', 'STANDBILD',
                         'VORSCHAU', 'ROH', 'SPEICHERN', 'ABLEITEN'))]';
    DBMS_OUTPUT.PUT_LINE('  KA_LADEPROTOKOLL: Schritte VORSCHAU und ABLEITEN erlaubt');
  END IF;
END;
/

COMMENT ON TABLE  ka_ableitung                   IS 'Kuestenarchiv: Ableitungen (Vorschau, Standbild, Varianten, Wasserzeichen) mit Herkunft und Befehl, als Baum je Medium (ab 5c)';
COMMENT ON COLUMN ka_ableitung.eltern_id         IS 'Ableitung, aus der diese gerechnet ist; NULL = das Original. Immer dasselbe Medium';
COMMENT ON COLUMN ka_ableitung.art               IS 'VORSCHAU, STANDBILD (Bild 1 eines Films), VARIANTE (Process-Befehl) oder WASSERZEICHEN';
COMMENT ON COLUMN ka_ableitung.herkunft          IS 'LADER (KA_LADEN), DEMO (Rezept aus media/ableitungen.json) oder EIGEN';
COMMENT ON COLUMN ka_ableitung.rezept            IS 'Kennung des Rezepts (R01 ...) bei DEMO';
COMMENT ON COLUMN ka_ableitung.befehl            IS 'Befehl der Process-Sprache in kanonischer Form (VORSCHAU, VARIANTE)';
COMMENT ON COLUMN ka_ableitung.wz_text           IS 'Text des Wasserzeichens';
COMMENT ON COLUMN ka_ableitung.wz_medium_id      IS 'Medium, dessen Bild das Wasserzeichen ist; NULL, wenn es geloescht wurde';
COMMENT ON COLUMN ka_ableitung.wz_eigenschaften  IS 'Eigenschaften des Wasserzeichens, name=wert je Zeile (wie ORD_STR_LIST)';
COMMENT ON COLUMN ka_ableitung.ablage            IS 'Wo der Inhalt liegt: KA_ABLEITUNG (Spalte BILD), KA_BILD.VORSCHAU oder KA_VIDEO.STANDBILD';
COMMENT ON COLUMN ka_ableitung.bild              IS 'Ergebnis als ORDImage; NULL, wenn ABLAGE woanders ist';
COMMENT ON COLUMN ka_ableitung.pruefsumme        IS 'SHA-256 des Ergebnisses; NULL = Inhalt fehlt (Medium neu geladen und nicht mehr ableitbar)';
COMMENT ON COLUMN ka_ableitung.eltern_pruefsumme IS 'SHA-256 der Eltern beim Rechnen - weicht sie ab, ist die Ableitung veraltet';
COMMENT ON COLUMN ka_ableitung.wz_pruefsumme     IS 'SHA-256 des Wasserzeichenbilds beim Rechnen';
COMMENT ON COLUMN ka_ableitung.hinweise          IS 'Hinweise von ORDX (ORDX-06xx: Text), eine Zeile je Hinweis';
COMMENT ON COLUMN ka_ableitung.wz_logging        IS 'logging von applyWatermark, NULL ohne Auffaelligkeit';
COMMENT ON COLUMN ka_ableitung.gerechnet_am      IS 'Zuletzt gerechnet (erneuern, neuer Ladelauf)';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
