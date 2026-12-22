-- ===========================================================================
-- ORD_DEMO - 105: Selbsttest Stufe 8a: das Archiv ohne Oracle Multimedia
--
-- Ruft den Teil 105 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_105.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 105 Selbsttest Stufe 8a: das Archiv ohne Oracle Multimedia ===
BEGIN
  ka_selbsttest.teil(105);
END;
/
