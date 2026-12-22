-- ===========================================================================
-- ORD_DEMO - 97: Selbsttest Stufe 4d: KA_LADEN fuer den Lade-Leitstand
--
-- Ruft den Teil 97 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_97.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 97 Selbsttest Stufe 4d: KA_LADEN fuer den Lade-Leitstand ===
BEGIN
  ka_selbsttest.teil(97);
END;
/
