-- ===========================================================================
-- ORD_DEMO - Stufe 0c / Teil 1: der pruefende Benutzer
-- Wer bin ich, was liegt schon im Schema, welche Rechte gibt es?
-- Nur lesend. Als normaler Benutzer (z. B. ORD_DEMO) im Container PDBORCL.
-- ===========================================================================

PROMPT
PROMPT === 11.1 Verbindung ===
SELECT USER                                     AS benutzer,
       SYS_CONTEXT('USERENV', 'CON_NAME')       AS container,
       SYS_CONTEXT('USERENV', 'CURRENT_SCHEMA') AS akt_schema
  FROM dual;

PROMPT
PROMPT === 11.2 Eigene Objekte (ist das Schema leer?) ===
SELECT object_type, COUNT(*) AS anzahl
  FROM user_objects
 GROUP BY object_type
 ORDER BY object_type;

PROMPT
PROMPT === 11.3 Systemrechte und Rollen ===
SELECT privilege
  FROM session_privs
 ORDER BY privilege;

SELECT granted_role, default_role
  FROM user_role_privs
 ORDER BY granted_role;

PROMPT
PROMPT === 11.4 INHERIT PRIVILEGES auf diesen Benutzer (noetig fuer ORDSYS-Methoden) ===
SELECT grantee, owner, table_name, privilege
  FROM user_tab_privs
 WHERE privilege = 'INHERIT PRIVILEGES';

PROMPT
PROMPT === 11.5 Tablespace-Kontingente ===
SELECT tablespace_name, bytes, max_bytes
  FROM user_ts_quotas
 ORDER BY tablespace_name;
