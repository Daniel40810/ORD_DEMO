-- ===========================================================================
-- ORD_DEMO - 103: Selbsttest Stufe 7b: Metadaten, Positionen, Spur, Suche
--
-- Ruft den Teil 103 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_103.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 103 Selbsttest Stufe 7b: Metadaten, Positionen, Spur, Suche ===
BEGIN
  ka_selbsttest.teil(103);
END;
/
