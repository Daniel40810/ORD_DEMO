-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 20: ORDX-Grundgeruest, Paket ORDX_INFO (Stand 8a)
--
-- ORDX ist eine Bibliothek wie ORDSYS: Sie arbeitet auf uebergebenen
-- Objekten (ORDImage, ORDAudio ...) und kennt die Tabellen von ORD_DEMO
-- nicht. ORDX_INFO liefert die Selbstauskunft der Engine. Es nennt ORDSYS nur
-- in dynamischem SQL (ab 0.7.2) und bleibt gueltig, wenn Oracle Multimedia
-- entfernt wird.
-- ===========================================================================

PROMPT
PROMPT === 20 ORDX: Paket ORDX_INFO ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_info AUTHID DEFINER AS
  -- Selbstauskunft der ORDX-Engine

  c_version   CONSTANT VARCHAR2(20) := '0.7.2';
  c_stufe     CONSTANT PLS_INTEGER  := 8;
  c_teilstufe CONSTANT VARCHAR2(5)  := '8a';

  -- Versionsnummer der PL/SQL-Seite, z. B. 0.3.0. Die dritte Stelle aendert
  -- keine Ergebnisse (0.4.1 liefert dieselben JSON und comments wie 0.4.0).
  FUNCTION version RETURN VARCHAR2;

  -- Ausbaustufe laut Stufenplan (doc/KONZEPT.md); 3 = Stufe 3 in Arbeit oder fertig
  FUNCTION stufe RETURN PLS_INTEGER;

  -- Teilstufe, z. B. 3c
  FUNCTION teilstufe RETURN VARCHAR2;

  -- Version der Java-Engine in der OJVM (com.dan.ordx.Version); NULL, wenn
  -- die Engine nicht geladen ist. Muss mit version() uebereinstimmen.
  FUNCTION engine_version RETURN VARCHAR2;

  -- Java-Version der OJVM, NULL wenn nicht ermittelbar
  FUNCTION jdk_version RETURN VARCHAR2;

  -- 'JA', wenn die Original-Methoden von ORDSYS noch arbeiten, sonst 'NEIN' -
  -- auch dann, wenn es ORDSYS nicht mehr gibt
  -- (auf 21c erwartungsgemaess 'NEIN', siehe doc/KOMPATIBILITAET.md)
  FUNCTION ordsys_methoden_aktiv RETURN VARCHAR2;
END ordx_info;
/

CREATE OR REPLACE PACKAGE BODY ordx_info AS

  FUNCTION version RETURN VARCHAR2 IS
  BEGIN
    RETURN c_version;
  END version;

  FUNCTION stufe RETURN PLS_INTEGER IS
  BEGIN
    RETURN c_stufe;
  END stufe;

  FUNCTION teilstufe RETURN VARCHAR2 IS
  BEGIN
    RETURN c_teilstufe;
  END teilstufe;

  FUNCTION engine_version RETURN VARCHAR2 IS
    l_wert VARCHAR2(200);
  BEGIN
    -- dynamisch: ORDX_INFO entsteht vor der Engine (20 vor 21/22)
    EXECUTE IMMEDIATE 'BEGIN :v := ordx.ordx_engine.version; END;' USING OUT l_wert;
    RETURN l_wert;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END engine_version;

  FUNCTION jdk_version RETURN VARCHAR2 IS
    l_wert VARCHAR2(200);
  BEGIN
    -- dynamisch, damit das Paket auch ohne DBMS_JAVA gueltig bleibt
    EXECUTE IMMEDIATE
      'SELECT dbms_java.get_ojvm_property(''java.version'') FROM dual'
      INTO l_wert;
    RETURN l_wert;
  EXCEPTION
    WHEN OTHERS THEN
      RETURN NULL;
  END jdk_version;

  FUNCTION ordsys_methoden_aktiv RETURN VARCHAR2 IS
  BEGIN
    -- dynamisch: sonst hinge das Paket an ORDSYS (Inventar Stufe 8, A5)
    EXECUTE IMMEDIATE 'DECLARE l_bild ORDSYS.ORDImage; BEGIN l_bild := ORDSYS.ORDImage.init(); END;';
    RETURN 'JA';
  EXCEPTION
    WHEN OTHERS THEN
      RETURN 'NEIN';
  END ordsys_methoden_aktiv;

END ordx_info;
/

GRANT EXECUTE ON ordx.ordx_info TO ord_demo;

ALTER SESSION SET CURRENT_SCHEMA = SYS;
