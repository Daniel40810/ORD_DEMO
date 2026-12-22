-- ===========================================================================
-- ORD_DEMO - 92: Selbsttest Stufe 3: ORDX-Kern
--
-- Ruft den Teil 92 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_92.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 92 Selbsttest Stufe 3: ORDX-Kern ===
BEGIN
  ka_selbsttest.teil(92);
END;
/
