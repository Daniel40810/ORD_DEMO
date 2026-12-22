-- ===========================================================================
-- ORD_DEMO - 96: Selbsttest Stufe 4b: geladenes Kuestenarchiv
--
-- Ruft den Teil 96 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_96.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 96 Selbsttest Stufe 4b: geladenes Kuestenarchiv ===
BEGIN
  ka_selbsttest.teil(96);
END;
/
