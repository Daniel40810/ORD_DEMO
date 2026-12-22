-- ===========================================================================
-- ORD_DEMO - Stufe 9b / 30a: Paket KA_INFO, die Selbstauskunft des Schemas
--
-- Was ORDX_INFO fuer die Engine ist, ist KA_INFO fuer das Kuestenarchiv:
-- Version, Stufe und Teilstufe des Schemas und der Stand jedes Pakets.
--
--   SELECT ka_info.version FROM dual;            -- 1.0.0
--   SELECT * FROM TABLE(ka_info.pakete);         -- KA_LADEN 9a, KA_ABLEITEN 7b ...
--
-- Die Version gilt fuer das Schema als Ganzes (Tabellen, Sichten, Pakete,
-- Selbsttest). Der Stand eines Pakets nennt die Teilstufe, in der es zuletzt
-- geaendert wurde; er steht im Paket selbst (stand) und wird hier nur
-- eingesammelt - dynamisch, damit KA_INFO an keinem der Pakete haengt und
-- gueltig bleibt, wenn Oracle Multimedia wegfaellt. Ein Paket, das sich nicht
-- mehr aufrufen laesst, steht dann mit leerem Stand und dem Fehler da.
--
-- AUTHID DEFINER wie KA_LADEN. Wirft nicht.
-- ===========================================================================

PROMPT
PROMPT === 30a ORD_DEMO: Paket KA_INFO ===

ALTER SESSION SET CURRENT_SCHEMA = ORD_DEMO;

CREATE OR REPLACE PACKAGE ka_info AUTHID DEFINER AS
  -- Selbstauskunft des Schemas ORD_DEMO

  c_version   CONSTANT VARCHAR2(20) := '1.0.0';
  c_stufe     CONSTANT PLS_INTEGER  := 9;
  c_teilstufe CONSTANT VARCHAR2(5)  := '9b';

  TYPE t_paket IS RECORD (
    paket  VARCHAR2(128),
    stand  VARCHAR2(10),          -- Teilstufe der letzten Aenderung, z. B. 7b
    status VARCHAR2(7),           -- VALID oder INVALID (Kopf und Rumpf zusammen)
    fehler VARCHAR2(400));        -- warum der Stand fehlt
  TYPE t_pakete IS TABLE OF t_paket;

  -- Version des Schemas, z. B. 1.0.0
  FUNCTION version RETURN VARCHAR2;

  -- Ausbaustufe laut Stufenplan (doc/KONZEPT.md)
  FUNCTION stufe RETURN PLS_INTEGER;

  -- Teilstufe, z. B. 9b
  FUNCTION teilstufe RETURN VARCHAR2;

  -- jedes Paket des Schemas, das einen Stand nennt, nach dem Namen
  FUNCTION pakete RETURN t_pakete PIPELINED;
END ka_info;
/

CREATE OR REPLACE PACKAGE BODY ka_info AS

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

  FUNCTION pakete RETURN t_pakete PIPELINED IS
    z       t_paket;
    l_stand VARCHAR2(200);
  BEGIN
    FOR p IN (SELECT o.object_name AS paket,
                     MIN(CASE WHEN o.status = 'VALID' THEN 'VALID' ELSE 'INVALID' END) AS status
                FROM user_objects o
               WHERE o.object_type IN ('PACKAGE', 'PACKAGE BODY')
                 AND o.object_name LIKE 'KA\_%' ESCAPE '\'
                 AND o.object_name <> 'KA_INFO'
                 AND EXISTS (SELECT 1
                               FROM user_procedures f
                              WHERE f.object_name = o.object_name
                                AND f.procedure_name = 'STAND')
               GROUP BY o.object_name
               ORDER BY o.object_name) LOOP
      z.paket  := p.paket;
      z.status := p.status;
      z.stand  := NULL;
      z.fehler := NULL;
      BEGIN
        EXECUTE IMMEDIATE 'BEGIN :s := ' || DBMS_ASSERT.SIMPLE_SQL_NAME(p.paket) || '.stand; END;'
          USING OUT l_stand;
        z.stand := SUBSTR(l_stand, 1, 10);
      EXCEPTION
        WHEN OTHERS THEN
          z.fehler := SUBSTR(SQLERRM, 1, 400);
      END;
      PIPE ROW (z);
    END LOOP;
    RETURN;
  END pakete;

END ka_info;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
