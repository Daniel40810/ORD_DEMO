-- ===========================================================================
-- ORD_DEMO - Stufe 7c / 31d: Text der Dokumente, Suchzeilen aller Medien
--
-- KA_TEXT       eine Zeile je Dokument (Bauplan 7c Nr. 4): der sichtbare Text,
--               wie ihn ORDX_FORMAT.textauszug liefert, Zeichen und Woerter,
--               die Sprache mit ihrer Herkunft, die Befunde, dazu Pruefsumme
--               des Originals und ORDX-Version. Ein Dokument, das keinen Text
--               hergibt (F09), hat eine Zeile mit leerem TEXT und dem Befund.
--               Schreibt KA_VOLLTEXT.
-- KA_SUCHTEXT   eine Zeile je Medium (Bauplan 7c Nr. 6): der Anker fuer den
--               Index ueber Titel, Schlagworte und Metadaten. SUCHE traegt
--               keinen Inhalt; der Index liest das Dokument eines Mediums mit
--               der Prozedur KA_SUCHTEXT_DOK (USER_DATASTORE) aus KA_MEDIUM,
--               KA_ORT und KA_METADATEN. Oracle Text zieht nach, sobald ein
--               UPDATE die Spalte nennt, auch mit demselben Wert (Nachlauf B7)
--               - das machen die Trigger in 32.
--
-- Eine eigene Tabelle statt einer Spalte in KA_MEDIUM: Eine Aenderung an den
-- Metadaten fasst so den Kopfsatz nicht an (GEAENDERT_AM), und ein gestoerter
-- Index sperrt nur diese Tabelle (ORA-29861), nicht das Archiv.
--
-- Die beiden Indizes legt 35_volltextindex.sql als ORD_DEMO an (CTX_DDL
-- braucht die Rolle CTXAPP, und eine Rolle gilt nicht in gespeichertem Code).
--
-- Das Skript laesst sich wiederholen (install.sql, stufe7c_aktualisieren.sql):
-- Was schon da ist, bleibt.
-- ===========================================================================

PROMPT
PROMPT === 31d ORD_DEMO: KA_TEXT, KA_SUCHTEXT ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

DECLARE
  l_n PLS_INTEGER;

  FUNCTION da(p_tabelle VARCHAR2) RETURN BOOLEAN IS
    l_x PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_x FROM all_tables WHERE owner = 'ORD_DEMO' AND table_name = p_tabelle;
    RETURN l_x > 0;
  END da;
BEGIN
  IF NOT da('KA_TEXT') THEN
    EXECUTE IMMEDIATE q'[
CREATE TABLE ka_text (
  medium_id        NUMBER(10)     NOT NULL,
  text             CLOB,
  zeichen          NUMBER(12),
  woerter          NUMBER(12),
  sprache          VARCHAR2(10),
  sprache_quelle   VARCHAR2(10)   DEFAULT 'UNBESTIMMT' NOT NULL,
  sprache_abstand  NUMBER(3),
  sprachen         VARCHAR2(200),
  befunde          VARCHAR2(4000),
  pruefsumme       VARCHAR2(64),
  ordx_version     VARCHAR2(20)   NOT NULL,
  dauer_ms         NUMBER(12),
  gelesen_am       DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_text_pk         PRIMARY KEY (medium_id),
  CONSTRAINT ka_text_medium_fk  FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE,
  CONSTRAINT ka_text_quelle_ck  CHECK (sprache_quelle IN ('DATEI', 'ERKANNT', 'UNBESTIMMT')),
  CONSTRAINT ka_text_sprache_ck CHECK ((sprache_quelle = 'UNBESTIMMT' AND sprache IS NULL)
                                    OR (sprache_quelle <> 'UNBESTIMMT' AND sprache IS NOT NULL))
)
LOB (text) STORE AS SECUREFILE ka_text_text_lob (TABLESPACE ord_demo_data)]';
    DBMS_OUTPUT.PUT_LINE('  KA_TEXT angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_TEXT schon da');
  END IF;

  IF NOT da('KA_SUCHTEXT') THEN
    EXECUTE IMMEDIATE q'[
CREATE TABLE ka_suchtext (
  medium_id  NUMBER(10)  NOT NULL,
  suche      VARCHAR2(1) DEFAULT 'X' NOT NULL,
  CONSTRAINT ka_suchtext_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_suchtext_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE
)]';
    DBMS_OUTPUT.PUT_LINE('  KA_SUCHTEXT angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_SUCHTEXT schon da');
  END IF;

  -- Medien, die vor 7c geladen wurden (dynamisch: beim ersten Lauf gibt es die
  -- Tabelle beim Uebersetzen dieses Blocks noch nicht)
  EXECUTE IMMEDIATE q'[INSERT INTO ka_suchtext (medium_id)
    SELECT m.medium_id FROM ka_medium m
     WHERE NOT EXISTS (SELECT 1 FROM ka_suchtext s WHERE s.medium_id = m.medium_id)]';
  DBMS_OUTPUT.PUT_LINE('  KA_SUCHTEXT: ' || SQL%ROWCOUNT || ' Medien nachgetragen');
  COMMIT;

  -- KA_LADEN kennt ab 7c den Schritt TEXT
  SELECT COUNT(*) INTO l_n
    FROM all_constraints
   WHERE owner = 'ORD_DEMO' AND constraint_name = 'KA_LADEPROTOKOLL_SCHRITT_CK'
     AND search_condition_vc LIKE '%''TEXT''%';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE ka_ladeprotokoll DROP CONSTRAINT ka_ladeprotokoll_schritt_ck';
    EXECUTE IMMEDIATE q'[ALTER TABLE ka_ladeprotokoll ADD CONSTRAINT ka_ladeprotokoll_schritt_ck
      CHECK (schritt IN ('STAMMDATEN', 'KOPF', 'LADEN', 'PRUEFSUMME', 'ANALYSE', 'VOLL', 'STANDBILD',
                         'VORSCHAU', 'MERKMALE', 'METADATEN', 'TEXT', 'ROH', 'SPEICHERN', 'ABLEITEN'))]';
    DBMS_OUTPUT.PUT_LINE('  KA_LADEPROTOKOLL: Schritt TEXT erlaubt');
  END IF;
END;
/

COMMENT ON TABLE  ka_text                 IS 'Kuestenarchiv: sichtbarer Text je Dokument mit Sprache (ORDX_FORMAT.textauszug, KA_VOLLTEXT), ab 7c';
COMMENT ON COLUMN ka_text.text            IS 'Text ohne Auszeichnung; leer, wenn das Dokument keinen hergibt (siehe BEFUNDE)';
COMMENT ON COLUMN ka_text.zeichen         IS 'Laenge des Textes';
COMMENT ON COLUMN ka_text.woerter         IS 'Folgen von Buchstaben und Ziffern';
COMMENT ON COLUMN ka_text.sprache         IS 'ISO 639-1 (de, en ...); leer = unbestimmt';
COMMENT ON COLUMN ka_text.sprache_quelle  IS 'DATEI (Angabe im Dokument), ERKANNT (Oracle Text) oder UNBESTIMMT';
COMMENT ON COLUMN ka_text.sprache_abstand IS 'bei der Erkennung: Punkte Vorsprung vor der naechsten anderen Sprache';
COMMENT ON COLUMN ka_text.sprachen        IS 'bei der Erkennung: die ersten vier Sprachen von Oracle Text mit ihren Punkten (die deutlichere der zwei Messungen)';
COMMENT ON COLUMN ka_text.befunde         IS 'Befunde von ORDX beim Textauszug, je Zeile einer';
COMMENT ON COLUMN ka_text.pruefsumme      IS 'SHA-256 des Originals beim Lesen - weicht sie ab, ist der Text veraltet';
COMMENT ON COLUMN ka_text.ordx_version    IS 'ORDX beim Lesen; andere erste oder zweite Stelle = veraltet';
COMMENT ON TABLE  ka_suchtext             IS 'Kuestenarchiv: Anker des Text-Index ueber Titel, Schlagworte und Metadaten aller Medien (KA_SUCHTEXT_DOK), ab 7c';
COMMENT ON COLUMN ka_suchtext.suche       IS 'indizierte Spalte ohne Inhalt; ein UPDATE darauf laesst Oracle Text das Medium neu lesen';
COMMENT ON COLUMN ka_ladeprotokoll.schritt IS 'STAMMDATEN, KOPF, LADEN, PRUEFSUMME, ANALYSE, VOLL, STANDBILD, VORSCHAU (ab 5c), MERKMALE (ab 6b), METADATEN (ab 7b), TEXT (ab 7c), ROH, SPEICHERN, ABLEITEN (ab 5c)';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
