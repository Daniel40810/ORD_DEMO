-- ===========================================================================
-- ORD_DEMO - 99: Selbsttest Stufe 5c: Ableitungsbaum
--
-- Ruft den Teil 99 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_99.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 99 Selbsttest Stufe 5c: Ableitungsbaum ===
BEGIN
  ka_selbsttest.teil(99);
END;
/
