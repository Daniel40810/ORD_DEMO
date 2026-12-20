-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 13: Benutzer ORDX und ORD_DEMO
--
-- ORDX      Code-Schema der Ersatz-Engine. Ohne Anmeldung (NO AUTHENTICATION),
--           wie Oracles eigene Schemata. Objekte legt SYS ueber
--           ALTER SESSION SET CURRENT_SCHEMA an.
-- ORD_DEMO  Daten-Schema des Kuestenarchivs. Normale Anmeldung (ORD_Studio),
--           nur die Rechte, die es braucht; Kontingent nur auf ORD_DEMO_DATA.
--
-- Rechte an ORDSYS sind nicht noetig: PUBLIC hat EXECUTE auf alle ORDSYS-Typen
-- und -Pakete, und INHERIT PRIVILEGES auf neue Benutzer geht standardmaessig
-- an PUBLIC (Stufe 0c).
-- Erwartet die Substitutionsvariable ord_pw.
-- ===========================================================================

PROMPT
PROMPT === 13 Benutzer ===

CREATE USER ordx NO AUTHENTICATION
  DEFAULT TABLESPACE ord_demo_data
  QUOTA UNLIMITED ON ord_demo_data;

GRANT CREATE PROCEDURE,
      CREATE TYPE,
      CREATE TABLE,
      CREATE VIEW,
      CREATE SEQUENCE
   TO ordx;

CREATE USER ord_demo IDENTIFIED BY "&ord_pw"
  DEFAULT TABLESPACE ord_demo_data
  QUOTA UNLIMITED ON ord_demo_data;

GRANT CREATE SESSION,
      CREATE TABLE,
      CREATE VIEW,
      CREATE SEQUENCE,
      CREATE TRIGGER,
      CREATE PROCEDURE,
      CREATE TYPE,
      CREATE SYNONYM
   TO ord_demo;
