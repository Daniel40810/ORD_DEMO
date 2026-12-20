-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 10: Vorabpruefung
-- Wird von install.sql und deinstall.sql aufgerufen.
-- Erwartet die Substitutionsvariable ord_bestaetigung.
-- ===========================================================================

PROMPT
PROMPT === 10 Vorabpruefung ===
DECLARE
  n NUMBER;
BEGIN
  IF NVL(UPPER(TRIM('&ord_bestaetigung')), '-') <> 'JA' THEN
    RAISE_APPLICATION_ERROR(-20100, 'Abgebrochen: nicht mit JA bestaetigt.');
  END IF;

  IF USER <> 'SYS' THEN
    RAISE_APPLICATION_ERROR(-20101, 'Bitte als SYS AS SYSDBA ausfuehren (angemeldet: ' || USER || ').');
  END IF;

  IF SYS_CONTEXT('USERENV', 'CON_NAME') = 'CDB$ROOT' THEN
    RAISE_APPLICATION_ERROR(-20102,
      'Bitte direkt mit der PDB verbinden (z. B. sys@pdborcl), nicht mit CDB$ROOT.');
  END IF;

  SELECT COUNT(*) INTO n
    FROM v$session
   WHERE username IN ('ORD_DEMO', 'ORDX');
  IF n > 0 THEN
    RAISE_APPLICATION_ERROR(-20103,
      'ORD_DEMO oder ORDX hat noch ' || n || ' offene Sitzung(en) - bitte alle ' ||
      'Verbindungen trennen (SQL Developer, NetBeans, ORD_Studio ...).');
  END IF;

  SELECT COUNT(*) INTO n
    FROM dba_types
   WHERE owner = 'ORDSYS'
     AND type_name IN ('ORDSOURCE', 'ORDIMAGE', 'ORDAUDIO', 'ORDVIDEO', 'ORDDOC', 'SI_STILLIMAGE');
  IF n < 6 THEN
    RAISE_APPLICATION_ERROR(-20104, 'ORDSYS-Typen fehlen (gefunden: ' || n || ' von 6).');
  END IF;

  -- Die Sammeltypen in SI_StillImage muessen VARRAYs sein, sonst braeuchte
  -- KA_BILD NESTED-TABLE-Klauseln (31_tabellen.sql).
  SELECT COUNT(*) INTO n
    FROM dba_coll_types
   WHERE owner = 'ORDSYS'
     AND type_name IN ('COLORSLIST', 'COLORFREQUENCIESLIST', 'COLORPOSITIONS', 'TEXTUREENCODING')
     AND coll_type <> 'VARYING ARRAY';
  IF n > 0 THEN
    RAISE_APPLICATION_ERROR(-20105,
      'Sammeltypen von SI_StillImage sind keine VARRAYs - 31_tabellen.sql muss angepasst werden.');
  END IF;

  DBMS_OUTPUT.PUT_LINE('OK: SYS in ' || SYS_CONTEXT('USERENV', 'CON_NAME') ||
                       ', keine offenen Sitzungen, ORDSYS-Typen vorhanden.');
END;
/
