-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 24: Paket ORDX_INTERN
--
-- Hilfen, die mit den Rechten von ORDX laufen muessen (AUTHID DEFINER).
-- Nur fuer die ORDX-Pakete, kein Recht an Anwendungen.
--
-- sha256: ueber DBMS_CRYPTO (nativ). SHA-256 in Java brauchte in der OJVM
-- 18 s fuer 3,5 MB (Rauchtest Stufe 3a); DBMS_CRYPTO ist um Groessen-
-- ordnungen schneller. ORDX hat dafuer EXECUTE auf DBMS_CRYPTO
-- (13_benutzer.sql); Anwendungen brauchen das Recht nicht.
-- ===========================================================================

PROMPT
PROMPT === 24 ORDX: Paket ORDX_INTERN ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_intern AUTHID DEFINER AS
  -- SHA-256 eines BLOB als 64 Hexziffern in Kleinschrift; leerer Inhalt
  -- ergibt den SHA-256 der leeren Folge
  FUNCTION sha256(p_inhalt BLOB) RETURN VARCHAR2;
END ordx_intern;
/

CREATE OR REPLACE PACKAGE BODY ordx_intern AS

  c_leer CONSTANT VARCHAR2(64) :=
    'e3b0c44298fc1c149afbf4c8996fb92427ae41e4649b934ca495991b7852b855';

  FUNCTION sha256(p_inhalt BLOB) RETURN VARCHAR2 IS
  BEGIN
    IF p_inhalt IS NULL THEN
      RETURN NULL;
    END IF;
    IF DBMS_LOB.GETLENGTH(p_inhalt) = 0 THEN
      RETURN c_leer;
    END IF;
    RETURN LOWER(RAWTOHEX(DBMS_CRYPTO.HASH(p_inhalt, DBMS_CRYPTO.HASH_SH256)));
  END sha256;

END ordx_intern;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
