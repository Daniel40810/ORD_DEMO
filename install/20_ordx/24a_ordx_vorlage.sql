-- ===========================================================================
-- ORD_DEMO - Stufe 6 / 24a: Vorlagen fuer die Merkmalstypen von ORDSYS (Stand 6a)
--
-- SI_AverageColor, SI_ColorHistogram und SI_FeatureList haben Konstruktoren
-- von Oracle mit denselben Namen und Parametern wie die Attribute. Sie
-- verdecken den Attribut-Konstruktor und werfen auf 21c nur noch - ein Objekt
-- dieser drei Typen laesst sich also nicht mehr mit einem Konstruktor anlegen
-- (Inventar 6, doc/pruefung/stufe6_inventar.txt). Ein INSERT in eine
-- Objekttabelle nennt dagegen die Attribute und ruft keinen Konstruktor. Je
-- Typ steht deshalb eine Zeile in einer Objekttabelle; ORDX_VORLAGE liest sie
-- einmal je Sitzung und gibt Kopien davon heraus, deren Attribute ORDX_SI
-- dann setzt. SI_Color, SI_PositionalColor, SI_Texture und SI_StillImage
-- brauchen das nicht, ihr Attribut-Konstruktor geht.
--
-- AUTHID DEFINER: nur ORDX liest die Tabellen. Nur fuer die ORDX-Pakete, kein
-- Recht an Anwendungen. Das Skript laesst sich wiederholen.
-- ===========================================================================

PROMPT
PROMPT === 24a ORDX: Vorlagen der Merkmalstypen, Paket ORDX_VORLAGE ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

DECLARE
  PROCEDURE anlegen(p_tabelle VARCHAR2, p_typ VARCHAR2, p_werte VARCHAR2) IS
    l_n PLS_INTEGER;
  BEGIN
    -- Objekttabellen stehen nicht in DBA_TABLES
    SELECT COUNT(*) INTO l_n
      FROM dba_objects
     WHERE owner = 'ORDX' AND object_type = 'TABLE' AND object_name = p_tabelle;
    IF l_n = 0 THEN
      EXECUTE IMMEDIATE 'CREATE TABLE ordx.' || p_tabelle || ' OF ORDSYS.' || p_typ;
    END IF;
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ordx.' || p_tabelle INTO l_n;
    IF l_n = 0 THEN
      EXECUTE IMMEDIATE 'INSERT INTO ordx.' || p_tabelle || ' VALUES (' || p_werte || ')';
    END IF;
    DBMS_OUTPUT.PUT_LINE('  ' || p_tabelle || ' (' || p_typ || ')');
  END anlegen;
BEGIN
  anlegen('ORDX_VORLAGE_FARBE', 'SI_AverageColor', 'ORDSYS.SI_Color(0, 0, 0)');
  anlegen('ORDX_VORLAGE_HISTOGRAMM', 'SI_ColorHistogram',
          'ORDSYS.colorsList(ORDSYS.SI_Color(0, 0, 0)), ORDSYS.colorFrequenciesList(100)');
  anlegen('ORDX_VORLAGE_LISTE', 'SI_FeatureList', 'NULL, 0, NULL, 0, NULL, 0, NULL, 0');
  COMMIT;
END;
/

CREATE OR REPLACE PACKAGE ordx_vorlage AUTHID DEFINER AS
  -- je ein Objekt zum Ausfuellen; die Werte darin sind ohne Bedeutung
  FUNCTION farbe RETURN ORDSYS.SI_AverageColor;
  FUNCTION histogramm RETURN ORDSYS.SI_ColorHistogram;
  -- alle Merkmale NULL, alle Gewichte 0
  FUNCTION liste RETURN ORDSYS.SI_FeatureList;
END ordx_vorlage;
/

CREATE OR REPLACE PACKAGE BODY ordx_vorlage AS

  g_farbe      ORDSYS.SI_AverageColor;
  g_histogramm ORDSYS.SI_ColorHistogram;
  g_liste      ORDSYS.SI_FeatureList;

  FUNCTION farbe RETURN ORDSYS.SI_AverageColor IS
  BEGIN
    IF g_farbe IS NULL THEN
      SELECT VALUE(t) INTO g_farbe FROM ordx_vorlage_farbe t WHERE ROWNUM = 1;
    END IF;
    RETURN g_farbe;
  END farbe;

  FUNCTION histogramm RETURN ORDSYS.SI_ColorHistogram IS
  BEGIN
    IF g_histogramm IS NULL THEN
      SELECT VALUE(t) INTO g_histogramm FROM ordx_vorlage_histogramm t WHERE ROWNUM = 1;
    END IF;
    RETURN g_histogramm;
  END histogramm;

  FUNCTION liste RETURN ORDSYS.SI_FeatureList IS
  BEGIN
    IF g_liste IS NULL THEN
      SELECT VALUE(t) INTO g_liste FROM ordx_vorlage_liste t WHERE ROWNUM = 1;
    END IF;
    RETURN g_liste;
  END liste;

END ordx_vorlage;
/

ALTER SESSION SET CURRENT_SCHEMA = SYS;
