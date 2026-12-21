-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 32: Trigger (Stand 5c)
--
-- IDs aus Sequenzen, Aenderungszeitpunkt; ab 4b vergibt ka_medium_biu die
-- Kennung M<medium_id>, wenn keine angegeben ist (Testzeilen, spaeter
-- Uploads aus ORD_Studio). Medien aus dem Manifest bringen ihre Kennung mit.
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

ALTER SESSION SET CURRENT_SCHEMA = SYS;
