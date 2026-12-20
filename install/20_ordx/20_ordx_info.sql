-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 20: ORDX-Grundgeruest, Paket ORDX_INFO
--
-- ORDX ist eine Bibliothek wie ORDSYS: Sie arbeitet auf uebergebenen
-- Objekten (ORDImage, ORDAudio ...) und kennt die Tabellen von ORD_DEMO
-- nicht. ORDX_INFO liefert die Selbstauskunft der Engine.
-- ===========================================================================

PROMPT
PROMPT === 20 ORDX: Paket ORDX_INFO ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_info AUTHID DEFINER AS
  -- Selbstauskunft der ORDX-Engine

  c_version CONSTANT VARCHAR2(20) := '0.1.0';
  c_stufe   CONSTANT PLS_INTEGER  := 1;

  -- Versionsnummer der Engine, z. B. 0.1.0
  FUNCTION version RETURN VARCHAR2;

  -- Ausbaustufe laut Stufenplan (doc/KONZEPT.md)
  FUNCTION stufe RETURN PLS_INTEGER;

  -- Java-Version der OJVM, NULL wenn nicht ermittelbar
  FUNCTION jdk_version RETURN VARCHAR2;

  -- 'JA', wenn die Original-Methoden von ORDSYS noch arbeiten, sonst 'NEIN'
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
    l_bild ORDSYS.ORDImage;
  BEGIN
    l_bild := ORDSYS.ORDImage.init();
    RETURN 'JA';
  EXCEPTION
    WHEN OTHERS THEN
      RETURN 'NEIN';
  END ordsys_methoden_aktiv;

END ordx_info;
/

GRANT EXECUTE ON ordx.ordx_info TO ord_demo;

ALTER SESSION SET CURRENT_SCHEMA = SYS;
