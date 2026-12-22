-- ===========================================================================
-- ORD_DEMO - 91: Selbsttest Stufe 1
--
-- Ruft den Teil 91 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_91.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 91 Selbsttest Stufe 1 ===
BEGIN
  ka_selbsttest.teil(91);
END;
/
