-- ===========================================================================
-- ORD_DEMO - 101: Selbsttest Stufe 6b: Aehnlichkeit im Archiv (KA_AEHNLICH)
--
-- Ruft den Teil 101 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_101.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 101 Selbsttest Stufe 6b: Aehnlichkeit im Archiv (KA_AEHNLICH) ===
BEGIN
  ka_selbsttest.teil(101);
END;
/
