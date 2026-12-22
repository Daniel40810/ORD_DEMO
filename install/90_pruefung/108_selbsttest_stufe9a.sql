-- ===========================================================================
-- ORD_DEMO - 108: Selbsttest Stufe 9a: Selbsttest und Kompatibilitaetsmatrix
--
-- Ruft den Teil 108 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_108.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 108 Selbsttest Stufe 9a: Selbsttest und Kompatibilitaetsmatrix ===
BEGIN
  ka_selbsttest.teil(108);
END;
/
