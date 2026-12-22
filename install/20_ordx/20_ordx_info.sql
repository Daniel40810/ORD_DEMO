-- ===========================================================================
-- ORD_DEMO - Stufe 1 / 20: ORDX-Grundgeruest, Paket ORDX_INFO (Stand 9b, ORDX 1.0.0)
--
-- ORDX ist eine Bibliothek wie ORDSYS: Sie arbeitet auf uebergebenen
-- Objekten (ORDImage, ORDAudio ...) und kennt die Tabellen von ORD_DEMO
-- nicht. ORDX_INFO liefert die Selbstauskunft der Engine. Es nennt ORDSYS nur
-- in dynamischem SQL (ab 0.7.2) und bleibt gueltig, wenn Oracle Multimedia
-- entfernt wird. Ab 8b nennt es auch die Objekte von ORDX und was woran haengt:
-- KA_VERGLEICH in ORD_DEMO rechnet daraus den Trockenlauf und sieht selbst
-- keine Paketruempfe von ORDX.
-- ===========================================================================

PROMPT
PROMPT === 20 ORDX: Paket ORDX_INFO ===

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

CREATE OR REPLACE PACKAGE ordx_info AUTHID DEFINER AS
  -- Selbstauskunft der ORDX-Engine

  c_version   CONSTANT VARCHAR2(20) := '1.0.0';
  c_stufe     CONSTANT PLS_INTEGER  := 9;
  c_teilstufe CONSTANT VARCHAR2(5)  := '9b';

  -- Versionsnummer der PL/SQL-Seite, z. B. 1.0.0. Die dritte Stelle aendert
  -- keine Ergebnisse (0.4.1 liefert dieselben JSON und comments wie 0.4.0).
  -- Aendert sich die erste oder zweite, gilt im Archiv alles Gerechnete als
  -- veraltet: 1.0.0 liefert dieselben Ergebnisse wie 0.7.2, kommt aber mit
  -- einer neuen Installation.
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

  -- Objekte von ORDX, je Zeile ART|NAME (Rumpf und Schnittstelle eines Pakets
  -- zaehlen als eines), dazu eine Zeile JAVA|Zahl der Java-Quellen
  FUNCTION objekte RETURN SYS.ODCIVARCHAR2LIST;

  -- Was woran haengt, je Zeile ART|NAME|EIGNER|ART|NAME; die Art ist beim Rumpf
  -- PACKAGE BODY. Ohne die Abhaengigkeiten von SYS
  FUNCTION kanten RETURN SYS.ODCIVARCHAR2LIST;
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

  FUNCTION objekte RETURN SYS.ODCIVARCHAR2LIST IS
    l_liste SYS.ODCIVARCHAR2LIST;
  BEGIN
    SELECT z.zeile BULK COLLECT INTO l_liste
      FROM (SELECT o.object_type || '|' || o.object_name AS zeile
              FROM user_objects o
             WHERE o.object_type IN ('TABLE', 'VIEW', 'PACKAGE', 'PROCEDURE', 'FUNCTION', 'TRIGGER', 'TYPE', 'SEQUENCE')
               AND o.generated = 'N'
               AND o.secondary = 'N'
               AND o.object_name NOT LIKE 'SYS\_%' ESCAPE '\'
            UNION ALL
            SELECT 'JAVA|' || COUNT(*)
              FROM user_objects j
             WHERE j.object_type = 'JAVA SOURCE') z
     ORDER BY z.zeile;
    RETURN l_liste;
  END objekte;

  FUNCTION kanten RETURN SYS.ODCIVARCHAR2LIST IS
    l_liste SYS.ODCIVARCHAR2LIST;
  BEGIN
    SELECT DISTINCT d.type || '|' || d.name || '|' || d.referenced_owner || '|' || d.referenced_type || '|' ||
                    d.referenced_name
      BULK COLLECT INTO l_liste
      FROM user_dependencies d
     WHERE d.referenced_owner <> 'SYS';
    RETURN l_liste;
  END kanten;

END ordx_info;
/

GRANT EXECUTE ON ordx.ordx_info TO ord_demo;

ALTER SESSION SET CURRENT_SCHEMA = SYS;
