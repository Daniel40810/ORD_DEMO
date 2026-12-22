-- ===========================================================================
-- ORD_DEMO - 94: Selbsttest Stufe 3c: Ton, Film, Dokument (ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC)
--
-- Ruft den Teil 94 des Selbsttests auf, ueblich ueber @install/selbsttest.sql
-- (als ORD_DEMO). Was er prueft, steht in install/40_selbsttest/ka_test_94.sql.
-- ===========================================================================
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF

PROMPT
PROMPT === 94 Selbsttest Stufe 3c: Ton, Film, Dokument (ORDX_AUDIO, ORDX_VIDEO, ORDX_DOC) ===
BEGIN
  ka_selbsttest.teil(94);
END;
/
