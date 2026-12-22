-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 32: Trigger (Stand 7c)
--
-- IDs aus Sequenzen, Aenderungszeitpunkt; ab 4b vergibt ka_medium_biu die
-- Kennung M<medium_id>, wenn keine angegeben ist (Testzeilen, spaeter
-- Uploads aus ORD_Studio). Medien aus dem Manifest bringen ihre Kennung mit.
--
-- Ab 7c halten drei Trigger den Index KA_SUCHTEXT_CTX nach: Aendern sich die
-- Angaben eines Mediums, seine Metadaten oder die Angaben seines Ortes, fassen
-- sie seine Zeile in KA_SUCHTEXT an, und Oracle Text liest das Medium beim
-- COMMIT neu. Ist der Index gestoert (ORA-29861), geht das Speichern trotzdem:
-- 35_volltextindex.sql baut ihn neu und traegt fehlende Zeilen nach; so lange
-- meldet KA_SUCHE ORA-20853.
-- ===========================================================================

PROMPT
PROMPT === 32 ORD_DEMO: Trigger ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE TRIGGER ka_sammlung_bi
  BEFORE INSERT ON ka_sammlung
  FOR EACH ROW
BEGIN
  IF :NEW.sammlung_id IS NULL THEN
    :NEW.sammlung_id := ka_sammlung_seq.NEXTVAL;
  END IF;
END ka_sammlung_bi;
/

CREATE OR REPLACE TRIGGER ka_ort_bi
  BEFORE INSERT ON ka_ort
  FOR EACH ROW
BEGIN
  IF :NEW.ort_id IS NULL THEN
    :NEW.ort_id := ka_ort_seq.NEXTVAL;
  END IF;
END ka_ort_bi;
/

CREATE OR REPLACE TRIGGER ka_medium_biu
  BEFORE INSERT OR UPDATE ON ka_medium
  FOR EACH ROW
BEGIN
  IF INSERTING THEN
    IF :NEW.medium_id IS NULL THEN
      :NEW.medium_id := ka_medium_seq.NEXTVAL;
    END IF;
    IF :NEW.kennung IS NULL THEN
      :NEW.kennung := 'M' || :NEW.medium_id;
    END IF;
  ELSE
    :NEW.geaendert_am := SYSDATE;
  END IF;
END ka_medium_biu;
/

CREATE OR REPLACE TRIGGER ka_ableitung_bi
  BEFORE INSERT ON ka_ableitung
  FOR EACH ROW
BEGIN
  IF :NEW.ableitung_id IS NULL THEN
    :NEW.ableitung_id := ka_ableitung_seq.NEXTVAL;
  END IF;
END ka_ableitung_bi;
/

CREATE OR REPLACE TRIGGER ka_medium_suche
  AFTER INSERT OR UPDATE OF kennung, titel, beschreibung, schlagworte, dateiname, ort_id, aufgenommen_am ON ka_medium
  FOR EACH ROW
DECLARE
  e_index_gestoert EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_index_gestoert, -29861);
BEGIN
  UPDATE ka_suchtext SET suche = suche WHERE medium_id = :NEW.medium_id;
  IF SQL%ROWCOUNT = 0 THEN
    INSERT INTO ka_suchtext (medium_id) VALUES (:NEW.medium_id);
  END IF;
EXCEPTION
  WHEN e_index_gestoert THEN
    NULL;   -- siehe Kopf: der Index wird ohnehin neu gebaut
END ka_medium_suche;
/

-- nicht bei DELETE: Entfernt wird eine Zeile nur beim Neuladen (danach kommt
-- ein INSERT) oder mit dem Medium, und dann verschwindet auch die Suchzeile
CREATE OR REPLACE TRIGGER ka_metadaten_suche
  AFTER INSERT OR UPDATE ON ka_metadaten
  FOR EACH ROW
DECLARE
  e_index_gestoert EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_index_gestoert, -29861);
BEGIN
  UPDATE ka_suchtext SET suche = suche WHERE medium_id = :NEW.medium_id;
EXCEPTION
  WHEN e_index_gestoert THEN
    NULL;
END ka_metadaten_suche;
/

CREATE OR REPLACE TRIGGER ka_ort_suche
  AFTER UPDATE OF name, region, gemeinde ON ka_ort
  FOR EACH ROW
  WHEN (NVL(OLD.name, '-') <> NVL(NEW.name, '-') OR NVL(OLD.region, '-') <> NVL(NEW.region, '-')
        OR NVL(OLD.gemeinde, '-') <> NVL(NEW.gemeinde, '-'))
DECLARE
  e_index_gestoert EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_index_gestoert, -29861);
BEGIN
  UPDATE ka_suchtext SET suche = suche
   WHERE medium_id IN (SELECT m.medium_id FROM ka_medium m WHERE m.ort_id = :NEW.ort_id);
EXCEPTION
  WHEN e_index_gestoert THEN
    NULL;
END ka_ort_suche;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
