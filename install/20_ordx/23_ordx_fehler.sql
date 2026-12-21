-- ===========================================================================
-- ORD_DEMO - Stufe 3 / 23: Paket ORDX_FEHLER (Stand 4a)
--
-- Fehlernummern der ORDX-Engine und das Ausloesen aus einem Ergebnis-JSON.
-- Jeder Befund der Stufe FEHLER gehoert zu einer Gruppe; die Gruppe ergibt
-- die Oracle-Fehlernummer (Java: Meldung.Gruppe). Der Fehlertext beginnt mit
-- dem Befund-Code, z. B. "ORDX-0102: Format nicht erkannt ...".
-- ===========================================================================

PROMPT
PROMPT === 23 ORDX: Paket ORDX_FEHLER ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_fehler AUTHID DEFINER AS

  c_leer               CONSTANT PLS_INTEGER := -20701;  -- Inhalt leer (0 Byte)
  c_unbekannt          CONSTANT PLS_INTEGER := -20702;  -- Format nicht erkannt
  c_art                CONSTANT PLS_INTEGER := -20703;  -- falsche Medienart fuer den Typ
  c_beschaedigt        CONSTANT PLS_INTEGER := -20704;  -- Struktur beschaedigt, abgeschnitten
  c_quelle             CONSTANT PLS_INTEGER := -20705;  -- Quelle fehlt oder ist nicht lesbar
  c_nicht_unterstuetzt CONSTANT PLS_INTEGER := -20706;  -- bekanntes Format, von ORDX nicht unterstuetzt
  c_aufruf             CONSTANT PLS_INTEGER := -20707;  -- ungueltiger Aufruf (Parameter, Quellart)
  c_engine             CONSTANT PLS_INTEGER := -20709;  -- interner Fehler der Engine

  e_leer               EXCEPTION;
  e_unbekannt          EXCEPTION;
  e_art                EXCEPTION;
  e_beschaedigt        EXCEPTION;
  e_quelle             EXCEPTION;
  e_nicht_unterstuetzt EXCEPTION;
  e_aufruf             EXCEPTION;
  e_engine             EXCEPTION;
  PRAGMA EXCEPTION_INIT(e_leer,               -20701);
  PRAGMA EXCEPTION_INIT(e_unbekannt,          -20702);
  PRAGMA EXCEPTION_INIT(e_art,                -20703);
  PRAGMA EXCEPTION_INIT(e_beschaedigt,        -20704);
  PRAGMA EXCEPTION_INIT(e_quelle,             -20705);
  PRAGMA EXCEPTION_INIT(e_nicht_unterstuetzt, -20706);
  PRAGMA EXCEPTION_INIT(e_aufruf,             -20707);
  PRAGMA EXCEPTION_INIT(e_engine,             -20709);

  -- Status eines Ergebnis-JSON: OK, WARNUNG oder FEHLER; NULL bei NULL (ab 5c)
  FUNCTION status(p_ergebnis VARCHAR2) RETURN VARCHAR2;

  -- Loest bei Status FEHLER die passende Ausnahme aus; sonst nichts. Ein
  -- fehlendes Ergebnis (NULL) ist ein Aufruffehler (ORA-20707, ab 5c)
  PROCEDURE pruefen(p_ergebnis VARCHAR2);

  -- Loest einen Aufruffehler (ORA-20707) aus
  PROCEDURE aufruf(p_text VARCHAR2);

  -- Loest ORA-p_nummer (c_leer ... c_engine) mit dem Text "ORDX: p_text" aus;
  -- andere Nummern werden zu c_engine (ab Stufe 4)
  PROCEDURE ausloesen(p_nummer PLS_INTEGER, p_text VARCHAR2);

END ordx_fehler;
/

CREATE OR REPLACE PACKAGE BODY ordx_fehler AS

  FUNCTION status(p_ergebnis VARCHAR2) RETURN VARCHAR2 IS
  BEGIN
    IF p_ergebnis IS NULL THEN
      RETURN NULL;
    END IF;
    RETURN JSON_OBJECT_T.parse(p_ergebnis).get_string('status');
  END status;

  PROCEDURE pruefen(p_ergebnis VARCHAR2) IS
    l_json   JSON_OBJECT_T;
    l_nummer PLS_INTEGER;
  BEGIN
    IF p_ergebnis IS NULL THEN
      RAISE_APPLICATION_ERROR(c_aufruf, 'ORDX: pruefen: kein Ergebnis (NULL)');
    END IF;
    l_json := JSON_OBJECT_T.parse(p_ergebnis);
    IF l_json.get_string('status') = 'FEHLER' THEN
      l_nummer := NVL(l_json.get_number('fehlernummer'), 20709);
      IF l_nummer NOT BETWEEN 20701 AND 20709 THEN
        l_nummer := 20709;
      END IF;
      RAISE_APPLICATION_ERROR(-l_nummer,
        NVL(SUBSTR(l_json.get_string('fehlertext'), 1, 2000), 'ORDX: unbekannter Fehler'));
    END IF;
  END pruefen;

  PROCEDURE aufruf(p_text VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(c_aufruf, 'ORDX: ' || p_text);
  END aufruf;

  PROCEDURE ausloesen(p_nummer PLS_INTEGER, p_text VARCHAR2) IS
  BEGIN
    RAISE_APPLICATION_ERROR(CASE WHEN p_nummer BETWEEN -20709 AND -20701 THEN p_nummer ELSE c_engine END,
                            SUBSTR('ORDX: ' || p_text, 1, 2000));
  END ausloesen;

END ordx_fehler;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
