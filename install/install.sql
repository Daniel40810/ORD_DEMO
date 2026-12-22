-- ===========================================================================
-- ORD_DEMO - Installation (Stand: Stufe 4b - Lader KA_LADEN, Ladeprotokoll;
-- KA_LADEN fuer den Lade-Leitstand seit 4d; ORDX 0.5 mit der Bildwerkstatt
-- seit Stufe 5a, Wasserzeichen und Thumbnails seit 5b, Ableitungsbaum mit
-- KA_ABLEITEN seit 5c: 0.5.2; SQL/MM Still Image mit ORDX_SI seit 6a: 0.6.0;
-- Aehnlichkeitssuche KA_AEHNLICH und KA_LADEN 6b seit 6b; Metadaten mit
-- getMetadata, putMetadata und dem Schema urn:ordx:medium:1 seit 7a: 0.7.0;
-- Metadaten, Positionen und Spuren im Archiv mit KA_META, KA_RAUM und
-- Oracle Spatial seit 7b; Textauszug aus Dokumenten seit 7c: ORDX 0.7.1;
-- Volltextsuche mit Oracle Text seit 7c; das Archiv ohne Oracle Multimedia
-- mit KA_MODERN und KA_MIGRATION seit 8a: ORDX 0.7.2 mit ORDX_MODERN; der
-- Vergleich beider Archive mit KA_VERGLEICH seit 8b; Selbsttest und
-- Kompatibilitaetsmatrix im Schema mit KA_SELBSTTEST und KA_MATRIX seit 9a)
--
-- Aufruf als SYS AS SYSDBA direkt in der PDB, aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/install.sql
--
-- ACHTUNG: Vorhandene Benutzer ORD_DEMO und ORDX (mit allen Objekten), die
-- oeffentlichen Synonyme auf ORDX, die Directories ORD_DEMO_MEDIEN und
-- ORD_DEMO_EXPORT und der Tablespace ORD_DEMO_DATA werden geloescht und neu
-- angelegt. Die Dateien in media/ und export/ bleiben unberuehrt.
--
-- Abgefragt werden: Bestaetigung, Passwort fuer ORD_DEMO (verdeckt, steht in
-- keiner Datei), der Medienordner und der Exportordner.
-- Protokoll: doc/pruefung/stufe4b_install.txt
-- Danach als ORD_DEMO das Archiv laden (@install/laden.sql) und den Selbsttest
-- ausfuehren (@install/selbsttest.sql). Die Installation legt ORD_DEMO neu an:
-- ein geladenes Archiv ist danach leer und wird mit laden.sql neu geladen.
--
-- Nur die Engine erneuern (ohne Neuinstallation, das Archiv bleibt geladen):
--   @install/ordx_aktualisieren.sql  (ebenfalls als SYS in der PDB)
-- Einen Stand vor 8a hebt kein Nachtrag mehr an: neu installieren und laden.
-- Stufe 9a auf einer Installation mit Stand 8a oder 8b:
--   @install/stufe9a_aktualisieren.sql
--
-- Alle Unterskripte werden relativ zum Repo-Verzeichnis aufgerufen
-- (@install/...); SQL*Plus muss deshalb dort gestartet werden. Fehlt ein
-- Unterskript, bricht der Lauf sofort ab (WHENEVER OSERROR).
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET LINESIZE 200
SET PAGESIZE 1000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE ON

PROMPT
PROMPT ORD_DEMO - Installation Stufe 9a (Fundament + ORDX 0.7.2 + KA_LADEN, KA_ABLEITEN, KA_AEHNLICH, KA_RAUM, KA_META, KA_VOLLTEXT, KA_SUCHE, KA_MIGRATION, KA_VERGLEICH, KA_SELBSTTEST, KA_MATRIX)
PROMPT ===========================================
PROMPT Vorhandene Benutzer ORD_DEMO und ORDX, die oeffentlichen Synonyme auf ORDX,
PROMPT die Directories ORD_DEMO_MEDIEN und ORD_DEMO_EXPORT und der Tablespace
PROMPT ORD_DEMO_DATA werden geloescht und neu angelegt.
PROMPT
ACCEPT ord_bestaetigung CHAR PROMPT 'Fortfahren? (JA eingeben): '
ACCEPT ord_pw           CHAR PROMPT 'Passwort fuer ORD_DEMO: ' HIDE
ACCEPT ord_medien       CHAR DEFAULT 'C:\Users\Dan40810\Documents\NetBeansProjects\ORD_DEMO\media' -
                        PROMPT 'Medienordner (Enter = ...\NetBeansProjects\ORD_DEMO\media): '
ACCEPT ord_export       CHAR DEFAULT 'C:\Users\Dan40810\Documents\NetBeansProjects\ORD_DEMO\export' -
                        PROMPT 'Exportordner (Enter = ...\NetBeansProjects\ORD_DEMO\export): '

WHENEVER SQLERROR EXIT SQL.SQLCODE ROLLBACK
WHENEVER OSERROR EXIT FAILURE ROLLBACK
SPOOL doc/pruefung/stufe4b_install.txt

PROMPT
PROMPT Start: Installation Stufe 9a
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt,
       '&ord_medien' AS medienordner,
       '&ord_export' AS exportordner
  FROM dual;

@install/10_fundament/10_vorab.sql
@install/10_fundament/11_aufraeumen.sql
@install/10_fundament/12_tablespace.sql
@install/10_fundament/13_benutzer.sql
@install/10_fundament/14_directory.sql

-- ab hier keine Ersetzungsvariablen mehr: Java-Quellen enthalten '&'
SET DEFINE OFF

@install/20_ordx/20_ordx_info.sql
@install/20_ordx/21_ordx_java.sql
@install/20_ordx/22_ordx_engine.sql
@install/20_ordx/23_ordx_fehler.sql
@install/20_ordx/24_ordx_intern.sql
@install/20_ordx/24a_ordx_vorlage.sql
@install/20_ordx/25_ordx_source.sql
@install/20_ordx/26_ordx_format.sql
@install/20_ordx/26a_ordx_modern.sql
@install/20_ordx/27_ordx_formate.sql
@install/20_ordx/28_ordx_image.sql
@install/20_ordx/28a_ordx_kommentar.sql
@install/20_ordx/28b_ordx_audio.sql
@install/20_ordx/28c_ordx_video.sql
@install/20_ordx/28d_ordx_doc.sql
@install/20_ordx/28e_ordx_si.sql
@install/20_ordx/29_ordx_rechte.sql
@install/20_ordx/29a_ordx_schema.sql
@install/30_ord_demo/30_sequenzen.sql
@install/30_ord_demo/31_tabellen.sql
@install/30_ord_demo/31a_ka_ableitung.sql
@install/30_ord_demo/31b_ka_merkmal.sql
@install/30_ord_demo/31c_ka_metadaten.sql
@install/30_ord_demo/31d_ka_text.sql
@install/30_ord_demo/31e_ka_modern.sql
@install/30_ord_demo/31f_ka_pruefung.sql
@install/30_ord_demo/32_trigger.sql
@install/30_ord_demo/33_sichten.sql
@install/30_ord_demo/33a_ka_ableiten.sql
@install/30_ord_demo/33b_ka_aehnlich.sql
@install/30_ord_demo/33c_ka_raum.sql
@install/30_ord_demo/33d_ka_meta.sql
@install/30_ord_demo/33e_ka_volltext.sql
@install/30_ord_demo/33f_ka_suche.sql
@install/30_ord_demo/33g_ka_migration.sql
@install/30_ord_demo/33h_ka_vergleich.sql
@install/30_ord_demo/34_ka_laden.sql
@install/40_selbsttest/40_ka_selbsttest.sql
@install/40_selbsttest/41_ka_matrix.sql
@install/40_selbsttest/ka_test_91.sql
@install/40_selbsttest/ka_test_92.sql
@install/40_selbsttest/ka_test_93.sql
@install/40_selbsttest/ka_test_94.sql
@install/40_selbsttest/ka_test_95.sql
@install/40_selbsttest/ka_test_96.sql
@install/40_selbsttest/ka_test_97.sql
@install/40_selbsttest/ka_test_98.sql
@install/40_selbsttest/ka_test_99.sql
@install/40_selbsttest/ka_test_100.sql
@install/40_selbsttest/ka_test_101.sql
@install/40_selbsttest/ka_test_102.sql
@install/40_selbsttest/ka_test_103.sql
@install/40_selbsttest/ka_test_104.sql
@install/40_selbsttest/ka_test_105.sql
@install/40_selbsttest/ka_test_106.sql
@install/40_selbsttest/ka_test_107.sql
@install/40_selbsttest/ka_test_108.sql

ALTER SESSION SET CURRENT_SCHEMA = SYS;

@install/90_pruefung/90_install_pruefen.sql

PROMPT
PROMPT Installation Stufe 9a abgeschlossen.
PROMPT Naechste Schritte als ORD_DEMO:  @install/laden.sql  und dann  @install/selbsttest.sql

SPOOL OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR CONTINUE
UNDEFINE ord_pw
UNDEFINE ord_bestaetigung
UNDEFINE ord_medien
UNDEFINE ord_export
