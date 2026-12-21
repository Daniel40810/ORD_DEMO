-- ===========================================================================
-- ORD_DEMO - Stufe 6b / 31b: Tabelle KA_MERKMAL, Spalte KA_VIDEO.STILLIMAGE
--
-- Merkmale nach SQL/MM Still Image (Farbe, Histogramm, Farbe nach Position,
-- Textur) stehen als SI_StillImage neben dem Bild, zu dem sie gehoeren:
--   KA_BILD.STILLIMAGE    seit Stufe 1 vorgesehen, gerechnet aus KA_BILD.BILD
--   KA_VIDEO.STILLIMAGE   neu, gerechnet aus KA_VIDEO.STANDBILD
-- Beide enthalten nur Merkmale und Kenndaten, keine Kopie des Bildes
-- (Plan Stufe 6, Entscheidungen 7 und 8; ORDX_SI.merkmalsbild).
--
-- KA_MERKMAL haelt je Medium fest, woraus und womit gerechnet wurde: die
-- SHA-256 des Bildes, die ORDX-Version und die Dauer. Daraus ergibt sich, ob
-- die Merkmale noch gelten (Sicht KA_BILDMERKMALE, Spalte AKTUELL). Rechnen
-- laesst das Paket KA_AEHNLICH (33b), beim Laden der Schritt MERKMALE.
--
-- Das Skript laesst sich wiederholen (install.sql, stufe6_aktualisieren.sql
-- und stufe6b_aktualisieren.sql benutzen es): Was schon da ist, bleibt.
-- ===========================================================================

PROMPT
PROMPT === 31b ORD_DEMO: Tabelle KA_MERKMAL, Spalte KA_VIDEO.STILLIMAGE ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

DECLARE
  l_n PLS_INTEGER;
  c_spalte CONSTANT VARCHAR2(200) := 'ALTER TABLE ka_video ADD (stillimage ORDSYS.SI_StillImage)';
BEGIN
  SELECT COUNT(*) INTO l_n
    FROM all_tab_columns
   WHERE owner = 'ORD_DEMO' AND table_name = 'KA_VIDEO' AND column_name = 'STILLIMAGE';
  IF l_n = 0 THEN
    BEGIN
      EXECUTE IMMEDIATE c_spalte || ' LOB (stillimage.content_SI.localData)'
                        || ' STORE AS SECUREFILE ka_video_still_lob (TABLESPACE ord_demo_data)';
      DBMS_OUTPUT.PUT_LINE('  KA_VIDEO.STILLIMAGE angelegt');
    EXCEPTION
      WHEN OTHERS THEN
        -- ohne Angaben zum LOB: Er bleibt ohnehin leer (nur Merkmale, kein Inhalt)
        DBMS_OUTPUT.PUT_LINE('  mit LOB-Angaben: ' || SQLERRM);
        EXECUTE IMMEDIATE c_spalte;
        DBMS_OUTPUT.PUT_LINE('  KA_VIDEO.STILLIMAGE ohne eigene LOB-Angaben angelegt');
    END;
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_VIDEO.STILLIMAGE schon da');
  END IF;

  SELECT COUNT(*) INTO l_n
    FROM all_tables
   WHERE owner = 'ORD_DEMO' AND table_name = 'KA_MERKMAL';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE q'[
CREATE TABLE ka_merkmal (
  medium_id     NUMBER(10)     NOT NULL,
  quelle        VARCHAR2(9)    NOT NULL,
  pruefsumme    VARCHAR2(64)   NOT NULL,
  ordx_version  VARCHAR2(20)   NOT NULL,
  dauer_ms      NUMBER(12),
  benutzer      VARCHAR2(128)  DEFAULT USER NOT NULL,
  gerechnet_am  DATE           DEFAULT SYSDATE NOT NULL,
  CONSTRAINT ka_merkmal_pk        PRIMARY KEY (medium_id),
  CONSTRAINT ka_merkmal_quelle_ck CHECK (quelle IN ('BILD', 'STANDBILD')),
  CONSTRAINT ka_merkmal_medium_fk FOREIGN KEY (medium_id)
    REFERENCES ka_medium (medium_id) ON DELETE CASCADE
)]';
    DBMS_OUTPUT.PUT_LINE('  KA_MERKMAL angelegt');
  ELSE
    DBMS_OUTPUT.PUT_LINE('  KA_MERKMAL schon da');
  END IF;

  -- KA_LADEN kennt ab 6b den Schritt MERKMALE
  SELECT COUNT(*) INTO l_n
    FROM all_constraints
   WHERE owner = 'ORD_DEMO' AND constraint_name = 'KA_LADEPROTOKOLL_SCHRITT_CK'
     AND search_condition_vc LIKE '%MERKMALE%';
  IF l_n = 0 THEN
    EXECUTE IMMEDIATE 'ALTER TABLE ka_ladeprotokoll DROP CONSTRAINT ka_ladeprotokoll_schritt_ck';
    EXECUTE IMMEDIATE q'[ALTER TABLE ka_ladeprotokoll ADD CONSTRAINT ka_ladeprotokoll_schritt_ck
      CHECK (schritt IN ('STAMMDATEN', 'KOPF', 'LADEN', 'PRUEFSUMME', 'ANALYSE', 'VOLL', 'STANDBILD',
                         'VORSCHAU', 'MERKMALE', 'ROH', 'SPEICHERN', 'ABLEITEN'))]';
    DBMS_OUTPUT.PUT_LINE('  KA_LADEPROTOKOLL: Schritt MERKMALE erlaubt');
  END IF;
END;
/

COMMENT ON COLUMN ka_bild.stillimage         IS 'SQL/MM Still Image: Merkmale und Kenndaten des Originals, ohne Inhalt (ab 6b, KA_AEHNLICH)';
COMMENT ON COLUMN ka_video.stillimage        IS 'SQL/MM Still Image: Merkmale und Kenndaten des Standbilds, ohne Inhalt (ab 6b, KA_AEHNLICH)';
COMMENT ON TABLE  ka_merkmal                 IS 'Kuestenarchiv: Herkunft der Merkmale in STILLIMAGE - woraus und womit gerechnet (ab 6b)';
COMMENT ON COLUMN ka_merkmal.quelle          IS 'BILD (KA_BILD.BILD) oder STANDBILD (KA_VIDEO.STANDBILD)';
COMMENT ON COLUMN ka_merkmal.pruefsumme      IS 'SHA-256 des Bildes beim Rechnen - weicht sie ab, sind die Merkmale veraltet';
COMMENT ON COLUMN ka_merkmal.ordx_version    IS 'ORDX beim Rechnen; andere erste oder zweite Stelle = veraltet';
COMMENT ON COLUMN ka_ladeprotokoll.schritt   IS 'STAMMDATEN, KOPF, LADEN, PRUEFSUMME, ANALYSE, VOLL, STANDBILD, VORSCHAU (ab 5c), MERKMALE (ab 6b), ROH, SPEICHERN, ABLEITEN (ab 5c)';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
