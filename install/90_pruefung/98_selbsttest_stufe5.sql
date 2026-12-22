-- ===========================================================================
-- ORD_DEMO - 98: Selbsttest Stufe 5: Bildwerkstatt (process)
--
-- Ruft den Teil 98 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_98.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 98 Selbsttest Stufe 5: Bildwerkstatt (process) ===
BEGIN
  ka_selbsttest.teil(98);
END;
/
