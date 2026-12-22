-- ===========================================================================
-- ORD_DEMO - 106: Selbsttest Stufe 8b: klassisch und modern vergleichen
--
-- Ruft den Teil 106 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_106.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 106 Selbsttest Stufe 8b: klassisch und modern vergleichen ===
BEGIN
  ka_selbsttest.teil(106);
END;
/
