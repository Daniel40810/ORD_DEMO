-- ===========================================================================
-- ORD_DEMO - Stufe 9a / 31f: Tabellen fuer Selbsttest und Kompatibilitaetsmatrix
--
-- KA_PRUEFLAUF        ein Lauf eines Testteils: Zahlen, Dauer, Status
-- KA_PRUEFZEILE       die einzelnen Tests dazu; gehen mit ihrem Lauf
-- KA_KOMPATIBILITAET  je Methode von Oracle Multimedia, was sie in dieser
--                     Datenbank tut, was sie in ORDX ersetzt und welche
--                     Testteile den Ersatz pruefen
--
-- Ein Testteil laeuft fuer sich (SQL*Plus und ORD_Studio rufen Teil fuer Teil),
-- deshalb ist er die Einheit und nicht der ganze Selbsttest. Geschrieben werden
-- die Tabellen von KA_SELBSTTEST und KA_MATRIX (install/40_selbsttest).
--
-- Keine der drei Tabellen haengt an Oracle Multimedia. Das Skript laesst sich
-- wiederholen: Was schon da ist, bleibt.
-- ===========================================================================

PROMPT
PROMPT === 31f ORD_DEMO: Tabellen KA_PRUEFLAUF, KA_PRUEFZEILE, KA_KOMPATIBILITAET ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

DECLARE
  PROCEDURE anlegen(p_art VARCHAR2, p_name VARCHAR2, p_sql VARCHAR2) IS
    l_n PLS_INTEGER;
  BEGIN
    SELECT COUNT(*) INTO l_n
      FROM all_objects
     WHERE owner = 'ORD_DEMO' AND object_type = p_art AND object_name = p_name;
    IF l_n = 0 THEN
      EXECUTE IMMEDIATE p_sql;
      DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' angelegt');
    ELSE
      DBMS_OUTPUT.PUT_LINE('  ' || p_name || ' schon da');
    END IF;
  END anlegen;
BEGIN
  anlegen('SEQUENCE', 'KA_PRUEFLAUF_SEQ',
          'CREATE SEQUENCE ka_prueflauf_seq START WITH 1 INCREMENT BY 1 NOCACHE');
  anlegen('TABLE', 'KA_PRUEFLAUF', q'[
CREATE TABLE ka_prueflauf (
  lauf_id        NUMBER(10)     NOT NULL,
  teil           NUMBER(3)      NOT NULL,
  titel          VARCHAR2(200)  NOT NULL,
  status         VARCHAR2(12)   NOT NULL,
  tests          NUMBER(6)      DEFAULT 0 NOT NULL,
  anzahl_ok      NUMBER(6)      DEFAULT 0 NOT NULL,
  anzahl_fehler  NUMBER(6)      DEFAULT 0 NOT NULL,
  anzahl_info    NUMBER(6)      DEFAULT 0 NOT NULL,
  dauer_ms       NUMBER(12)     NOT NULL,
  begonnen_am    DATE           NOT NULL,
  ordx_version   VARCHAR2(20),
  programm       VARCHAR2(64),
  fehlertext     VARCHAR2(4000),
  CONSTRAINT ka_prueflauf_pk PRIMARY KEY (lauf_id),
  CONSTRAINT ka_prueflauf_ck CHECK (status IN ('OK', 'FEHLER', 'GESCHEITERT', 'ABGEBROCHEN'))
)]');
  anlegen('INDEX', 'KA_PRUEFLAUF_TEIL_IX',
          'CREATE INDEX ka_prueflauf_teil_ix ON ka_prueflauf (teil, lauf_id)');
  anlegen('TABLE', 'KA_PRUEFZEILE', q'[
CREATE TABLE ka_pruefzeile (
  lauf_id  NUMBER(10)      NOT NULL,
  nr       NUMBER(6)       NOT NULL,
  bereich  VARCHAR2(40)    NOT NULL,
  test     VARCHAR2(400)   NOT NULL,
  status   VARCHAR2(6)     NOT NULL,
  meldung  VARCHAR2(4000),
  CONSTRAINT ka_pruefzeile_pk PRIMARY KEY (lauf_id, nr),
  CONSTRAINT ka_pruefzeile_fk FOREIGN KEY (lauf_id) REFERENCES ka_prueflauf (lauf_id) ON DELETE CASCADE,
  CONSTRAINT ka_pruefzeile_ck CHECK (status IN ('OK', 'FEHLER', 'INFO'))
)]');
  anlegen('TABLE', 'KA_KOMPATIBILITAET', q'[
CREATE TABLE ka_kompatibilitaet (
  quelle            VARCHAR2(30)    NOT NULL,
  methode           VARCHAR2(128)   NOT NULL,
  art               VARCHAR2(8)     NOT NULL,
  anzeige           VARCHAR2(200)   NOT NULL,
  fassungen         NUMBER(4)       NOT NULL,
  wirft             NUMBER(4)       DEFAULT 0 NOT NULL,
  ohne_wirkung      NUMBER(4)       DEFAULT 0 NOT NULL,
  laeuft            NUMBER(4)       DEFAULT 0 NOT NULL,
  nicht_gerufen     NUMBER(4)       DEFAULT 0 NOT NULL,
  fehlercode        NUMBER(6),
  fehlertext        VARCHAR2(1000),
  paket             VARCHAR2(30)    NOT NULL,
  ersatz            VARCHAR2(1000),
  ersatz_fassungen  NUMBER(4)       DEFAULT 0 NOT NULL,
  testteile         VARCHAR2(200),
  hinweis           VARCHAR2(400),
  ordx_version      VARCHAR2(20),
  geprueft_am       DATE            NOT NULL,
  CONSTRAINT ka_kompatibilitaet_pk PRIMARY KEY (quelle, methode),
  CONSTRAINT ka_kompatibilitaet_ck CHECK (art IN ('TYP', 'PAKET', 'FUNKTION'))
)]');
END;
/

CREATE OR REPLACE TRIGGER ka_prueflauf_bi
  BEFORE INSERT ON ka_prueflauf
  FOR EACH ROW
BEGIN
  IF :NEW.lauf_id IS NULL THEN
    :NEW.lauf_id := ka_prueflauf_seq.NEXTVAL;
  END IF;
END ka_prueflauf_bi;
/

COMMENT ON TABLE ka_prueflauf IS
  'Selbsttest: je Zeile ein Lauf eines Testteils (91 bis 108), die letzten 20 je Teil, ab 9a';
COMMENT ON TABLE ka_pruefzeile IS
  'Selbsttest: die einzelnen Tests eines Laufs mit OK, FEHLER oder INFO, ab 9a';
COMMENT ON TABLE ka_kompatibilitaet IS
  'Je Methode von Oracle Multimedia: Verhalten in dieser Datenbank, Ersatz in ORDX, pruefende Testteile (KA_MATRIX.pruefen), ab 9a';

ALTER SESSION SET CURRENT_SCHEMA = SYS;
