-- ===========================================================================
-- ORD_DEMO - Stufe 3a / 30: OJVM-Rauchtest, Teil 1 (als SYS) - Fassung 5
--
-- Prueft vor dem Bau der Engine, ob der geplante Weg traegt: Java-Quellen
-- in ORDX kompilieren und mit den Rechten des Aufrufers Medien lesen.
--
-- Befunde der Fassungen 1 bis 3 (doc/pruefung/stufe3a.md):
--   - SQL*Plus liest eine Zeile, die mit @ beginnt, als Skriptaufruf - auch in
--     einem Block oder Textliteral - und beendet sich wegen WHENEVER OSERROR.
--     Reine Annotationszeilen (@Override) entfallen deshalb in der DB-Fassung.
--   - Der Quellparser der OJVM kennt keine Default-Methoden (ORA-29536).
--   - Vorwaertsverweise und Zyklen zwischen Quellen uebersetzt die OJVM.
--   - Bei AUTHID CURRENT_USER sucht die OJVM die Java-Klasse im Schema des
--     Aufrufers (ORA-29540), solange sie nicht schon in der Sitzung geladen ist.
-- Fassung 5 prueft zwei Loesungen:
--   S   PUBLIC SYNONYM + EXECUTE fuer die Einstiegsklassen (Rauchtest,
--       Vorwaerts, GrenzeFeld, GrenzeStatisch); Nutzer und ZyklusA ohne
--       (Gegenprobe). Vorwaerts nutzt Spaeter, das kein Synonym hat.
--   D   DEFINER-Java liest ein BFILE, das PL/SQL mit den Rechten des
--       Aufrufers geoeffnet hat (ORDX selbst hat kein READ).
-- Aufbau:
--   M1  kleinste Quelle in der Form aus der Oracle-Doku, direkt in SQL*Plus
--   M2  wie M1, aber mit Schema und Namen in Anfuehrungszeichen
--   K1-K7 per EXECUTE IMMEDIATE aus PL/SQL (Fehler je Quelle abgefangen)
-- Testfaelle K:
--   K1  Rauchtest    alle Java-8-Mittel der Engine, AND COMPILE
--   K2  Nutzer       Verweis auf eine vorher angelegte Klasse, AND COMPILE
--   K3  Vorwaerts    Verweis auf Spaeter, das erst danach angelegt wird;
--                    beide ohne COMPILE, danach nur Vorwaerts kompilieren
--   K4  ZyklusA/B    gegenseitiger Verweis; beide ohne COMPILE, dann A kompilieren
--   K5  GrenzeDefault   Interface mit Default-Methode (erwartet: ORA-29536)
--   K6  GrenzeFeld      Lambda und Methodenreferenz in statischen Feldern
--   K7  GrenzeStatisch  statische Methode in einem Interface
--   Pakete ORDX_RAUCHTEST (AUTHID CURRENT_USER) und ORDX_RAUCHTEST_DEF (DEFINER)
-- Ausserdem:
--   - ORDX verliert das Leserecht auf ORD_DEMO_MEDIEN (wie ab Stufe 3 geplant).
--   - Hilfs-Directories ORD_DEMO_RT_<ORDNER> je Unterordner von media/.
--
-- SET TIMING zeigt die Dauer jedes Schritts.
--
-- Voraussetzung: Installation Stufe 1. Alles hier verschwindet mit der
-- naechsten Installation.
--
-- Aufruf aus dem Repo-Verzeichnis:
--   sqlplus sys@pdborcl as sysdba
--   @install/00_pruefung/30_ojvm_rauchtest.sql
-- Danach als ORD_DEMO:  @install/00_pruefung/31_ojvm_rauchtest_benutzer.sql
-- Protokoll: doc/pruefung/stufe3a_rauchtest_sys.txt
-- ===========================================================================
SET ECHO OFF
SET VERIFY OFF
SET FEEDBACK ON
SET TIMING ON
SET LINESIZE 220
SET PAGESIZE 1000
SET LONG 4000
SET TRIMSPOOL ON
SET SQLBLANKLINES ON
SET SERVEROUTPUT ON SIZE UNLIMITED
SET DEFINE OFF
WHENEVER SQLERROR CONTINUE
WHENEVER OSERROR EXIT FAILURE

SPOOL doc/pruefung/stufe3a_rauchtest_sys.txt

PROMPT
PROMPT === 30.0 Voraussetzungen ===
SELECT SYS_CONTEXT('USERENV', 'CON_NAME') AS container, USER AS benutzer,
       TO_CHAR(SYSDATE, 'DD.MM.YYYY HH24:MI:SS') AS zeitpunkt
  FROM dual;

COLUMN comp_id FORMAT A10
COLUMN version_full FORMAT A14
COLUMN status FORMAT A10
SELECT comp_id, version_full, status
  FROM dba_registry
 WHERE comp_id IN ('JAVAVM', 'CATJAVA')
 ORDER BY comp_id;

COLUMN username FORMAT A10
COLUMN account_status FORMAT A16
SELECT username, account_status, authentication_type
  FROM dba_users
 WHERE username IN ('ORDX', 'ORD_DEMO')
 ORDER BY username;

COLUMN name FORMAT A32
COLUMN value FORMAT A20
SELECT name, value
  FROM v$parameter
 WHERE name IN ('java_pool_size', 'java_max_sessionspace_size',
                'java_soft_sessionspace_limit', 'java_jit_enabled')
 ORDER BY name;

PROMPT Java-Objekte, die ORDX schon hat (z. B. aus Fassung 1):
COLUMN java_name FORMAT A50
COLUMN object_type FORMAT A12
SELECT dbms_java.longname(object_name) AS java_name, object_type, status
  FROM dba_objects
 WHERE owner = 'ORDX'
   AND object_type LIKE 'JAVA%'
 ORDER BY 1, 2;

PROMPT
PROMPT === 30.1 Leserecht von ORDX auf ORD_DEMO_MEDIEN entziehen ===
BEGIN
  EXECUTE IMMEDIATE 'REVOKE READ ON DIRECTORY ord_demo_medien FROM ordx';
  DBMS_OUTPUT.PUT_LINE('  READ fuer ORDX entzogen');
EXCEPTION
  WHEN OTHERS THEN
    IF SQLCODE = -1927 THEN
      DBMS_OUTPUT.PUT_LINE('  ORDX hat kein READ - nichts zu tun');
    ELSE
      RAISE;
    END IF;
END;
/

PROMPT
PROMPT === 30.2 Hilfs-Directories je Unterordner (nur fuer den Rauchtest) ===
DECLARE
  l_pfad VARCHAR2(4000);
  TYPE t_liste IS TABLE OF VARCHAR2(30);
  l_ordner t_liste := t_liste('bilder', 'audio', 'video', 'dokumente', 'fehlerfaelle');
BEGIN
  SELECT directory_path INTO l_pfad
    FROM dba_directories
   WHERE directory_name = 'ORD_DEMO_MEDIEN';
  FOR i IN 1 .. l_ordner.COUNT LOOP
    EXECUTE IMMEDIATE 'CREATE OR REPLACE DIRECTORY ord_demo_rt_' || l_ordner(i) ||
                      ' AS ''' || RTRIM(l_pfad, '\/') || '\' || l_ordner(i) || '''';
    EXECUTE IMMEDIATE 'GRANT READ ON DIRECTORY ord_demo_rt_' || l_ordner(i) || ' TO ord_demo';
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('  ' || l_ordner.COUNT || ' Hilfs-Directories angelegt');
END;
/

COLUMN grantee FORMAT A10
COLUMN table_name FORMAT A26
COLUMN privilege FORMAT A10
SELECT grantee, table_name, privilege
  FROM dba_tab_privs
 WHERE table_name LIKE 'ORD\_DEMO\_%' ESCAPE '\'
   AND type = 'DIRECTORY'
 ORDER BY table_name, grantee;

ALTER SESSION SET CURRENT_SCHEMA = ORDX;

PROMPT
PROMPT === 30.3 Fruehere Rauchtest-Objekte entfernen ===
DECLARE
  l_anzahl PLS_INTEGER := 0;
BEGIN
  FOR o IN (SELECT dbms_java.longname(object_name) AS name
              FROM dba_objects
             WHERE owner = 'ORDX'
               AND object_type = 'JAVA SOURCE') LOOP
    EXECUTE IMMEDIATE 'DROP JAVA SOURCE ordx."' || o.name || '"';
    l_anzahl := l_anzahl + 1;
  END LOOP;
  FOR s IN (SELECT synonym_name
              FROM dba_synonyms
             WHERE owner = 'PUBLIC'
               AND table_owner = 'ORDX') LOOP
    EXECUTE IMMEDIATE 'DROP PUBLIC SYNONYM "' || s.synonym_name || '"';
    l_anzahl := l_anzahl + 1;
  END LOOP;
  FOR o IN (SELECT object_name
              FROM dba_objects
             WHERE owner = 'ORDX'
               AND object_type = 'PACKAGE'
               AND object_name IN ('ORDX_RAUCHTEST', 'ORDX_RAUCHTEST_DEF')) LOOP
    EXECUTE IMMEDIATE 'DROP PACKAGE ordx.' || o.object_name;
    l_anzahl := l_anzahl + 1;
  END LOOP;
  DBMS_OUTPUT.PUT_LINE('  ' || l_anzahl || ' Objekte entfernt');
END;
/

PROMPT
PROMPT === 30.4 M1: kleinste Java-Quelle, direkt in SQL*Plus (Form der Oracle-Doku) ===
PROMPT     Der erste Kompilerlauf in der PDB kann dauern - bitte abwarten.
CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED RauchMini AS
public class RauchMini {
    public static String hallo() {
        return "Moin";
    }
};
/

PROMPT
PROMPT === 30.5 M2: wie M1, mit Schema und Namen in Anfuehrungszeichen ===
CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/Mini2" AS
package com.dan.ordx.rauchtest;

public class Mini2 {
    public static String hallo() {
        return "Moin";
    }
}
/

PROMPT
PROMPT === 30.6 K1-K7: Testquellen per EXECUTE IMMEDIATE ===
PROMPT K1 Rauchtest (AND COMPILE, Java 8, Annotation entfernt)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/Rauchtest" AS
package com.dan.ordx.rauchtest;

import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.image.BufferedImage;
import java.io.BufferedInputStream;
import java.io.ByteArrayInputStream;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.InputStream;
import java.security.MessageDigest;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;
import java.util.TreeMap;
import java.util.stream.Collectors;
import javax.imageio.ImageIO;
import javax.sound.sampled.AudioFileFormat;
import javax.sound.sampled.AudioSystem;
import oracle.sql.BFILE;
import oracle.sql.BLOB;

/**
 * OJVM-Rauchtest fuer Stufe 3a.
 *
 * Prueft, ob Java im Schema ORDX mit den Rechten eines normalen Benutzers
 * BLOBs und BFILEs lesen, Bilder dekodieren und schreiben und Toene lesen
 * kann, und welche Java-8-Sprachmittel der Compiler der OJVM annimmt.
 * Jede Methode liefert eine kurze Text-Antwort; Fehler kommen als
 * ORA-29532 mit der Java-Ausnahme beim Aufrufer an.
 */
public class Rauchtest {

    private Rauchtest() {
    }

    /** Umgebung der OJVM als Liste "schluessel=wert; ...". */
    public static String umgebung() {
        StringBuilder sb = new StringBuilder();
        eigenschaft(sb, "java.version");
        eigenschaft(sb, "java.vendor");
        eigenschaft(sb, "java.awt.headless");
        eigenschaft(sb, "os.name");
        eigenschaft(sb, "file.encoding");
        eigenschaft(sb, "java.io.tmpdir");
        Runtime rt = Runtime.getRuntime();
        sb.append("max_mb=").append(rt.maxMemory() / (1024 * 1024)).append("; ");
        sb.append("total_mb=").append(rt.totalMemory() / (1024 * 1024)).append("; ");
        try {
            sb.append("imageio_leser=").append(namen(ImageIO.getReaderFormatNames())).append("; ");
            sb.append("imageio_schreiber=").append(namen(ImageIO.getWriterFormatNames())).append("; ");
            sb.append("imageio_cache=").append(ImageIO.getUseCache()).append("; ");
        } catch (Throwable t) {
            sb.append("imageio=FEHLER ").append(t).append("; ");
        }
        try {
            AudioFileFormat.Type[] typen = AudioSystem.getAudioFileTypes();
            String[] s = new String[typen.length];
            for (int i = 0; i < typen.length; i++) {
                s[i] = typen[i].getExtension();
            }
            sb.append("audio_typen=").append(namen(s)).append("; ");
        } catch (Throwable t) {
            sb.append("audio=FEHLER ").append(t).append("; ");
        }
        return sb.toString();
    }

    private static void eigenschaft(StringBuilder sb, String name) {
        String wert;
        try {
            wert = System.getProperty(name);
        } catch (SecurityException e) {
            wert = "(verweigert)";
        }
        sb.append(name).append('=').append(wert).append("; ");
    }

    private static String namen(String[] roh) {
        return Arrays.stream(roh)
                .map(s -> s.toLowerCase(Locale.ROOT))
                .distinct()
                .sorted()
                .collect(Collectors.joining(","));
    }

    /** BLOB als Strom lesen: Laenge, SHA-256, Zeit. */
    public static String blobLesen(BLOB blob) throws Exception {
        long t0 = System.nanoTime();
        try (InputStream in = blob.getBinaryStream()) {
            return pruefsumme(in, blob.length(), t0);
        }
    }

    /** BFILE als Strom lesen: Laenge, SHA-256, Zeit. */
    public static String bfileLesen(BFILE datei) throws Exception {
        long t0 = System.nanoTime();
        datei.openFile();
        try (InputStream in = datei.getBinaryStream()) {
            return pruefsumme(in, datei.length(), t0);
        } finally {
            datei.closeFile();
        }
    }

    /**
     * BFILE lesen, das der Aufrufer schon geoeffnet hat (oeffnet nur, wenn
     * noetig): zeigt, ob Java mit ORDX-Rechten eine vom Aufrufer geoeffnete
     * Datei lesen darf.
     */
    public static String bfileOffenLesen(BFILE datei) throws Exception {
        long t0 = System.nanoTime();
        boolean offen = datei.isFileOpen();
        if (!offen) {
            datei.openFile();
        }
        try {
            long n = datei.length();
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            long pos = 1;
            while (pos <= n) {
                byte[] b = datei.getBytes(pos, (int) Math.min(65536, n - pos + 1));
                if (b == null || b.length == 0) {
                    break;
                }
                md.update(b, 0, b.length);
                pos += b.length;
            }
            return "war_offen=" + offen + "; bytes=" + (pos - 1) + "; sha256=" + hex(md.digest())
                    + "; ms=" + ms(t0);
        } finally {
            if (!offen) {
                datei.closeFile();
            }
        }
    }

    /** BFILE blockweise ueber getBytes lesen (wahlfreier Zugriff). */
    public static String bfileBloecke(BFILE datei, int block) throws Exception {
        long t0 = System.nanoTime();
        datei.openFile();
        try {
            long n = datei.length();
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            long pos = 1;
            int bloecke = 0;
            while (pos <= n) {
                int len = (int) Math.min(block, n - pos + 1);
                byte[] b = datei.getBytes(pos, len);
                if (b == null || b.length == 0) {
                    break;
                }
                md.update(b, 0, b.length);
                pos += b.length;
                bloecke++;
            }
            return "bytes=" + (pos - 1) + "; bloecke=" + bloecke
                    + "; sha256=" + hex(md.digest()) + "; ms=" + ms(t0);
        } finally {
            datei.closeFile();
        }
    }

    /** Bild mit ImageIO dekodieren; cache=1 schaltet den Plattencache ein. */
    public static String bildLesen(BFILE datei, int cache) throws Exception {
        long t0 = System.nanoTime();
        ImageIO.setUseCache(cache == 1);
        datei.openFile();
        try (InputStream in = new BufferedInputStream(datei.getBinaryStream(), 65536)) {
            BufferedImage bild = ImageIO.read(in);
            if (bild == null) {
                return "kein Leser";
            }
            int rgb = bild.getRGB(bild.getWidth() / 2, bild.getHeight() / 2);
            return bild.getWidth() + "x" + bild.getHeight() + "; typ=" + bild.getType()
                    + "; mitte=#" + String.format(Locale.ROOT, "%06X", rgb & 0xFFFFFF)
                    + "; ms=" + ms(t0);
        } finally {
            datei.closeFile();
            ImageIO.setUseCache(false);
        }
    }

    /** Bild lesen, mit Graphics2D verkleinern, als JPEG und PNG schreiben. */
    public static String bildSchreiben(BFILE datei, int breite) throws Exception {
        long t0 = System.nanoTime();
        ImageIO.setUseCache(false);
        BufferedImage bild;
        datei.openFile();
        try (InputStream in = new BufferedInputStream(datei.getBinaryStream(), 65536)) {
            bild = ImageIO.read(in);
        } finally {
            datei.closeFile();
        }
        int hoehe = Math.max(1, bild.getHeight() * breite / bild.getWidth());
        BufferedImage klein = new BufferedImage(breite, hoehe, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = klein.createGraphics();
        try {
            g.setRenderingHint(RenderingHints.KEY_INTERPOLATION,
                    RenderingHints.VALUE_INTERPOLATION_BILINEAR);
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING,
                    RenderingHints.VALUE_ANTIALIAS_ON);
            g.drawImage(bild, 0, 0, breite, hoehe, null);
            g.drawLine(0, 0, breite - 1, hoehe - 1);
        } finally {
            g.dispose();
        }
        ByteArrayOutputStream jpeg = new ByteArrayOutputStream();
        boolean j = ImageIO.write(klein, "jpeg", jpeg);
        ByteArrayOutputStream png = new ByteArrayOutputStream();
        boolean p = ImageIO.write(klein, "png", png);
        return breite + "x" + hoehe + "; jpeg=" + (j ? jpeg.size() + " Byte" : "kein Schreiber")
                + "; png=" + (p ? png.size() + " Byte" : "kein Schreiber") + "; ms=" + ms(t0);
    }

    /** Ton-Kopf mit Java Sound lesen. */
    public static String tonLesen(BFILE datei) throws Exception {
        datei.openFile();
        try (InputStream in = new BufferedInputStream(datei.getBinaryStream(), 65536)) {
            AudioFileFormat aff = AudioSystem.getAudioFileFormat(in);
            return aff.getType() + "; " + aff.getFormat() + "; frames=" + aff.getFrameLength();
        } finally {
            datei.closeFile();
        }
    }

    /** Java-8-Sprachmittel, die die Engine verwenden will. */
    public static String java8() {
        List<String> orte = Arrays.asList("Westerhever", "Helgoland", "Buesum", "Niendorf");
        String r = orte.stream()
                .filter(s -> s.length() > 6)
                .map(String::toUpperCase)
                .sorted()
                .collect(Collectors.joining(","));
        Optional<String> erster = orte.stream().findFirst();
        Runnable lauf = () -> { };
        lauf.run();
        switch (erster.orElse("")) {
            case "Westerhever":
                r += "; switch=ok";
                break;
            default:
                r += "; switch=?";
        }
        Map<String, Integer> karte = new TreeMap<>();
        karte.merge("a", 1, Integer::sum);
        karte.merge("a", 1, Integer::sum);
        int bits = 0b1010_1010;
        int gelesen;
        try (ByteArrayInputStream x = new ByteArrayInputStream(new byte[] {42})) {
            gelesen = x.read();
        } catch (IOException | RuntimeException e) {
            gelesen = -1;
        }
        Gruss gruss = new Gruss() {
            public String name() {
                return "Seehund";
            }
        };
        return r + "; merge=" + karte.get("a") + "; bits=" + bits + "; twr=" + gelesen
                + "; default=" + gruss.hallo();
    }

    /**
     * Abstrakte Klasse statt Interface mit Default-Methode: Default-Methoden
     * versteht der Quellparser der OJVM nicht (ORA-29536, Fassung 3; siehe K5).
     */
    public abstract static class Gruss {
        public abstract String name();

        public String hallo() {
            return "Moin " + name();
        }
    }

    /** n Zeichen Text; umlaut=1 nimmt ein 2-Byte-Zeichen (UTF-8). */
    public static String text(int n, int umlaut) {
        char c = umlaut == 1 ? '\u00e4' : 'x';
        char[] z = new char[n];
        Arrays.fill(z, c);
        return new String(z);
    }

    /** JSON mit Sonderzeichen fuer die Rundreise Java -> VARCHAR2 -> JSON_OBJECT_T. */
    public static String json() {
        return "{\"archiv\":\"K\u00fcstenarchiv\",\"zahl\":42,\"liste\":[1,2,3],"
                + "\"zeichen\":\"\u20ac \u00df \u201eAnf\u00fchrung\u201c\"}";
    }

    private static String pruefsumme(InputStream in, long laenge, long t0) throws Exception {
        MessageDigest md = MessageDigest.getInstance("SHA-256");
        byte[] puffer = new byte[65536];
        long gelesen = 0;
        int n;
        while ((n = in.read(puffer)) > 0) {
            md.update(puffer, 0, n);
            gelesen += n;
        }
        return "bytes=" + gelesen + "; laenge=" + laenge + "; sha256=" + hex(md.digest())
                + "; ms=" + ms(t0);
    }

    private static String hex(byte[] b) {
        StringBuilder sb = new StringBuilder(b.length * 2);
        for (byte x : b) {
            sb.append(String.format(Locale.ROOT, "%02x", x & 0xFF));
        }
        return sb.toString();
    }

    private static long ms(long t0) {
        return (System.nanoTime() - t0) / 1_000_000L;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K2 Nutzer (AND COMPILE, Verweis auf vorhandene Klasse)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/Nutzer" AS
package com.dan.ordx.rauchtest;

/** K2: ruft eine Klasse, die vorher angelegt wurde. */
public class Nutzer {
    public static String hallo() {
        return "Nutzer -> " + Rauchtest.class.getSimpleName() + " (" + Rauchtest.java8().length() + " Zeichen)";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K3a Vorwaerts (ohne COMPILE)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/Vorwaerts" AS
package com.dan.ordx.rauchtest;

/** K3: verweist auf eine Klasse, deren Quelle erst danach angelegt wird. */
public class Vorwaerts {
    public static String hallo() {
        return "Vorwaerts -> " + Spaeter.wert() + " / Konstante " + Spaeter.KONSTANTE;
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K3b Spaeter (ohne COMPILE), danach Vorwaerts kompilieren
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/Spaeter" AS
package com.dan.ordx.rauchtest;

/** K3: wird nach Vorwaerts angelegt. */
public class Spaeter {
    public static final int KONSTANTE = 7;

    public static String wert() {
        return "Spaeter";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  EXECUTE IMMEDIATE 'ALTER JAVA SOURCE ordx."com/dan/ordx/rauchtest/Vorwaerts" COMPILE';
  DBMS_OUTPUT.PUT_LINE('  kompiliert: ' || 'ALTER JAVA SOURCE ordx."com/dan/ordx/rauchtest/Vorwaerts" COMPILE');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K4a ZyklusA (ohne COMPILE)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/ZyklusA" AS
package com.dan.ordx.rauchtest;

/** K4: gegenseitiger Verweis mit ZyklusB. */
public class ZyklusA {
    public static String hallo() {
        return "A -> " + ZyklusB.name();
    }

    static String name() {
        return "A";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K4b ZyklusB (ohne COMPILE), danach ZyklusA kompilieren
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/ZyklusB" AS
package com.dan.ordx.rauchtest;

/** K4: gegenseitiger Verweis mit ZyklusA. */
public class ZyklusB {
    public static String hallo() {
        return "B -> " + ZyklusA.name();
    }

    static String name() {
        return "B";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  EXECUTE IMMEDIATE 'ALTER JAVA SOURCE ordx."com/dan/ordx/rauchtest/ZyklusA" COMPILE';
  DBMS_OUTPUT.PUT_LINE('  kompiliert: ' || 'ALTER JAVA SOURCE ordx."com/dan/ordx/rauchtest/ZyklusA" COMPILE');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K5 GrenzeDefault (Interface mit Default-Methode)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/GrenzeDefault" AS
package com.dan.ordx.rauchtest;

/** K5: Interface mit Default-Methode (Fassung 3: ORA-29536 im Quellparser). */
public interface GrenzeDefault {
    String name();

    default String hallo() {
        return "Default " + name();
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K6 GrenzeFeld (Lambda und Methodenreferenz im Feld)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/GrenzeFeld" AS
package com.dan.ordx.rauchtest;

import java.util.Comparator;
import java.util.function.Function;

/** K6: Lambda und Methodenreferenz in Feldern (ausserhalb von Methodenrumpf). */
public class GrenzeFeld {
    static final Comparator<String> NACH_LAENGE = (a, b) -> a.length() - b.length();
    static final Function<String, String> GROSS = String::toUpperCase;

    public static String hallo() {
        return GROSS.apply("moin") + " " + NACH_LAENGE.compare("a", "bb");
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT K7 GrenzeStatisch (statische Interface-Methode)
DECLARE
  l_ddl CLOB;
  l_t0  TIMESTAMP := SYSTIMESTAMP;
  PROCEDURE teil(p VARCHAR2) IS
  BEGIN
    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);
  END teil;
BEGIN
  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);
  teil(q'~CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx."com/dan/ordx/rauchtest/GrenzeStatisch" AS
package com.dan.ordx.rauchtest;

/** K7: statische Methode in einem Interface (Java 8). */
public interface GrenzeStatisch {
    static String hallo() {
        return "statisch im Interface";
    }
}
~');
  EXECUTE IMMEDIATE l_ddl;
  DBMS_OUTPUT.PUT_LINE('  angelegt in ' ||
    TO_CHAR(EXTRACT(SECOND FROM (SYSTIMESTAMP - l_t0)) + 60 * EXTRACT(MINUTE FROM (SYSTIMESTAMP - l_t0)), 'FM990.00') || ' s');
  DBMS_LOB.FREETEMPORARY(l_ddl);
EXCEPTION
  WHEN OTHERS THEN
    DBMS_OUTPUT.PUT_LINE('  FEHLER: ' || SQLERRM);
END;
/

PROMPT
PROMPT === 30.7 Aufrufpakete ===
CREATE OR REPLACE PACKAGE ordx_rauchtest AUTHID CURRENT_USER AS
  -- Aufrufe des OJVM-Rauchtests mit den Rechten des Aufrufers
  FUNCTION umgebung RETURN VARCHAR2;
  FUNCTION blob_lesen(p_inhalt BLOB) RETURN VARCHAR2;
  FUNCTION bfile_lesen(p_datei BFILE) RETURN VARCHAR2;
  FUNCTION bfile_bloecke(p_datei BFILE, p_block NUMBER) RETURN VARCHAR2;
  FUNCTION bild_lesen(p_datei BFILE, p_cache NUMBER) RETURN VARCHAR2;
  FUNCTION bild_schreiben(p_datei BFILE, p_breite NUMBER) RETURN VARCHAR2;
  FUNCTION ton_lesen(p_datei BFILE) RETURN VARCHAR2;
  FUNCTION java8 RETURN VARCHAR2;
  FUNCTION text_probe(p_n NUMBER, p_umlaut NUMBER) RETURN VARCHAR2;
  FUNCTION json_probe RETURN VARCHAR2;
  FUNCTION nutzer RETURN VARCHAR2;
  FUNCTION vorwaerts RETURN VARCHAR2;
  FUNCTION zyklus RETURN VARCHAR2;
  FUNCTION grenze_feld RETURN VARCHAR2;
  FUNCTION grenze_statisch RETURN VARCHAR2;
END ordx_rauchtest;
/

CREATE OR REPLACE PACKAGE BODY ordx_rauchtest AS
  FUNCTION umgebung RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.umgebung() return java.lang.String';
  FUNCTION blob_lesen(p_inhalt BLOB) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.blobLesen(oracle.sql.BLOB) return java.lang.String';
  FUNCTION bfile_lesen(p_datei BFILE) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.bfileLesen(oracle.sql.BFILE) return java.lang.String';
  FUNCTION bfile_bloecke(p_datei BFILE, p_block NUMBER) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.bfileBloecke(oracle.sql.BFILE, int) return java.lang.String';
  FUNCTION bild_lesen(p_datei BFILE, p_cache NUMBER) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.bildLesen(oracle.sql.BFILE, int) return java.lang.String';
  FUNCTION bild_schreiben(p_datei BFILE, p_breite NUMBER) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.bildSchreiben(oracle.sql.BFILE, int) return java.lang.String';
  FUNCTION ton_lesen(p_datei BFILE) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.tonLesen(oracle.sql.BFILE) return java.lang.String';
  FUNCTION java8 RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.java8() return java.lang.String';
  FUNCTION text_probe(p_n NUMBER, p_umlaut NUMBER) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.text(int, int) return java.lang.String';
  FUNCTION json_probe RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.json() return java.lang.String';
  FUNCTION nutzer RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Nutzer.hallo() return java.lang.String';
  FUNCTION vorwaerts RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Vorwaerts.hallo() return java.lang.String';
  FUNCTION zyklus RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.ZyklusA.hallo() return java.lang.String';
  FUNCTION grenze_feld RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.GrenzeFeld.hallo() return java.lang.String';
  FUNCTION grenze_statisch RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.GrenzeStatisch.hallo() return java.lang.String';
END ordx_rauchtest;
/

CREATE OR REPLACE PACKAGE ordx_rauchtest_def AUTHID DEFINER AS
  -- Gegenprobe: derselbe BFILE-Zugriff mit den Rechten von ORDX
  FUNCTION bfile_lesen(p_datei BFILE) RETURN VARCHAR2;
  -- liest ein BFILE, das der Aufrufer schon geoeffnet hat
  FUNCTION bfile_offen_lesen(p_datei BFILE) RETURN VARCHAR2;
END ordx_rauchtest_def;
/

CREATE OR REPLACE PACKAGE BODY ordx_rauchtest_def AS
  FUNCTION bfile_lesen(p_datei BFILE) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.bfileLesen(oracle.sql.BFILE) return java.lang.String';
  FUNCTION bfile_offen_lesen(p_datei BFILE) RETURN VARCHAR2 AS LANGUAGE JAVA
    NAME 'com.dan.ordx.rauchtest.Rauchtest.bfileOffenLesen(oracle.sql.BFILE) return java.lang.String';
END ordx_rauchtest_def;
/

GRANT EXECUTE ON ordx.ordx_rauchtest TO ord_demo;
GRANT EXECUTE ON ordx.ordx_rauchtest_def TO ord_demo;

PROMPT
PROMPT === 30.8 Loesung S: Einstiegsklassen fuer Aufrufer sichtbar (PUBLIC SYNONYM + EXECUTE) ===
PROMPT     Rauchtest, Vorwaerts, GrenzeFeld, GrenzeStatisch - nicht: Nutzer, ZyklusA (Gegenprobe)
DECLARE
  l_klassen SYS.ODCIVARCHAR2LIST :=
    SYS.ODCIVARCHAR2LIST('Rauchtest', 'Vorwaerts', 'GrenzeFeld', 'GrenzeStatisch');
  l_name VARCHAR2(200);
BEGIN
  FOR i IN 1 .. l_klassen.COUNT LOOP
    l_name := 'com/dan/ordx/rauchtest/' || l_klassen(i);
    BEGIN
      EXECUTE IMMEDIATE 'CREATE OR REPLACE PUBLIC SYNONYM "' || l_name || '" FOR ordx."' || l_name || '"';
      EXECUTE IMMEDIATE 'GRANT EXECUTE ON ordx."' || l_name || '" TO ord_demo';
      DBMS_OUTPUT.PUT_LINE('  ' || l_name || ': Synonym und EXECUTE');
    EXCEPTION
      WHEN OTHERS THEN
        DBMS_OUTPUT.PUT_LINE('  ' || l_name || ': FEHLER ' || SQLERRM);
    END;
  END LOOP;
END;
/

COLUMN synonym_name FORMAT A48
COLUMN table_name FORMAT A48
SELECT synonym_name, table_owner, table_name
  FROM dba_synonyms
 WHERE owner = 'PUBLIC'
   AND table_owner = 'ORDX'
 ORDER BY synonym_name;

ALTER SESSION SET CURRENT_SCHEMA = SYS;

PROMPT
PROMPT === 30.9 Ergebnis: Java-Objekte in ORDX ===
SELECT dbms_java.longname(object_name) AS java_name, object_type, status
  FROM dba_objects
 WHERE owner = 'ORDX'
   AND object_type LIKE 'JAVA%'
 ORDER BY 1, 2;

PROMPT Pakete:
SELECT object_name AS java_name, object_type, status
  FROM dba_objects
 WHERE owner = 'ORDX'
   AND object_name LIKE 'ORDX\_RAUCHTEST%' ESCAPE '\'
 ORDER BY 1, 2;

PROMPT Fehlermeldungen des Compilers (leer = keine):
COLUMN text FORMAT A120
SELECT dbms_java.longname(name) AS java_name, line, text
  FROM dba_errors
 WHERE owner = 'ORDX'
 ORDER BY name, sequence;

PROMPT
PROMPT === 30.10 Zusammenfassung ===
DECLARE
  PROCEDURE zeige(p_fall VARCHAR2, p_muster VARCHAR2) IS
    l_quellen PLS_INTEGER;
    l_gueltig PLS_INTEGER;
    l_klassen PLS_INTEGER;
  BEGIN
    SELECT COUNT(CASE WHEN object_type = 'JAVA SOURCE' THEN 1 END),
           COUNT(CASE WHEN object_type = 'JAVA CLASS' AND status = 'VALID' THEN 1 END),
           COUNT(CASE WHEN object_type = 'JAVA CLASS' THEN 1 END)
      INTO l_quellen, l_gueltig, l_klassen
      FROM dba_objects
     WHERE owner = 'ORDX'
       AND object_type IN ('JAVA SOURCE', 'JAVA CLASS')
       AND REGEXP_LIKE(dbms_java.longname(object_name), p_muster);
    DBMS_OUTPUT.PUT_LINE(RPAD(p_fall, 44) || 'Quellen ' || l_quellen ||
                         ', Klassen ' || l_klassen || ', davon gueltig ' || l_gueltig);
  END zeige;
BEGIN
  zeige('M1 RauchMini (direkt, Doku-Form)',    '^RauchMini$');
  zeige('M2 Mini2 (direkt, Schema + Name)',    '^com/dan/ordx/rauchtest/Mini2$');
  zeige('K1 Rauchtest (dynamisch, Java 8)',    '^com/dan/ordx/rauchtest/Rauchtest(\$.*)?$');
  zeige('K2 Nutzer (Reihenfolge passt)',       '^com/dan/ordx/rauchtest/Nutzer$');
  zeige('K3 Vorwaerts/Spaeter (vorwaerts)',    '^com/dan/ordx/rauchtest/(Vorwaerts|Spaeter)$');
  zeige('K4 ZyklusA/ZyklusB (Zyklus)',         '^com/dan/ordx/rauchtest/Zyklus(A|B)$');
  zeige('K5 Default-Methode (erwartet: keine)', '^com/dan/ordx/rauchtest/GrenzeDefault$');
  zeige('K6 Lambda/Methodenreferenz im Feld',  '^com/dan/ordx/rauchtest/GrenzeFeld$');
  zeige('K7 statische Interface-Methode',      '^com/dan/ordx/rauchtest/GrenzeStatisch$');
END;
/

PROMPT
PROMPT Teil 1 ist fertig. Weiter als ORD_DEMO:  @install/00_pruefung/31_ojvm_rauchtest_benutzer.sql
SPOOL OFF
