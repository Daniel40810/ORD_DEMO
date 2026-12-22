-- ===========================================================================
-- ORD_DEMO - 100: Selbsttest Stufe 6a: SQL/MM Still Image (ORDX_SI)
--
-- Ruft den Teil 100 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_100.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 100 Selbsttest Stufe 6a: SQL/MM Still Image (ORDX_SI) ===
BEGIN
  ka_selbsttest.teil(100);
END;
/
