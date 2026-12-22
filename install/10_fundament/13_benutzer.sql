-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 13: Benutzer ORDX und ORD_DEMO
--
-- ORDX      Code-Schema der Ersatz-Engine. Ohne Anmeldung (NO AUTHENTICATION),
--           wie Oracles eigene Schemata. Objekte legt SYS ueber
--           ALTER SESSION SET CURRENT_SCHEMA an.
-- ORD_DEMO  Daten-Schema des Kuestenarchivs. Normale Anmeldung (ORD_Studio),
--           nur die Rechte, die es braucht; Kontingent nur auf ORD_DEMO_DATA.
--
-- ORDX braucht kein Leserecht auf ORD_DEMO_MEDIEN: Die Engine liest Dateien
-- mit den Rechten des Aufrufers (Stufe 3a, 14_directory.sql).
-- Rechte an ORDSYS sind nicht noetig: PUBLIC hat EXECUTE auf alle ORDSYS-Typen
-- und -Pakete, und INHERIT PRIVILEGES auf neue Benutzer geht standardmaessig
-- an PUBLIC (Stufe 0c).
-- CTXAPP (ab 7c): Vorgaben und Indizes fuer Oracle Text legt ORD_DEMO selbst an
-- (35_volltextindex.sql, Entscheidung 11 der Stufe 7).
-- Zwei Sichten von Oracle Text (ab 9a) lesen die Testprozeduren KA_TEST_104 und
-- KA_TEST_106. In gespeicherten Prozeduren zaehlen Rechte aus Rollen nicht, deshalb
-- gehen sie ausdruecklich an ORD_DEMO.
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

-- Pruefsummen (SHA-256) rechnet ORDX nativ ueber DBMS_CRYPTO statt in Java
-- (Stufe 3a: Java-SHA-256 brauchte in der OJVM 18 s fuer 3,5 MB). Nur ORDX
-- braucht das Recht; aufgerufen wird es im DEFINER-Paket ORDX_INTERN.
GRANT EXECUTE ON sys.dbms_crypto TO ordx;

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

GRANT CTXAPP TO ord_demo;
GRANT SELECT ON ctxsys.ctx_user_pending      TO ord_demo;
GRANT SELECT ON ctxsys.ctx_user_index_errors TO ord_demo;
