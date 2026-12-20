package com.dan.ordx.werkzeug;

import com.dan.ordx.Version;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.Collections;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Schreibt die Java-Quellen der Engine als SQL-Skript fuer die Installation
 * (install/20_ordx/21_ordx_java.sql). Laeuft nach jedem Build (build.xml,
 * Ziel -post-compile); das Skript ist eingecheckt, die Installation braucht
 * also keinen Build.
 *
 * Jede Quelle wird in einem PL/SQL-Block per EXECUTE IMMEDIATE angelegt
 * (CREATE OR REPLACE AND COMPILE JAVA SOURCE), damit Fehler je Quelle
 * abgefangen und am Ende gesammelt gemeldet werden. Reihenfolge: nach
 * Abhaengigkeiten, verwendete Klassen zuerst; ein Zyklus ist ein Fehler.
 *
 * Pruefungen (Abbruch mit Meldung Datei:Zeile):
 * - nur ASCII (Umlaute in Texten als ae/oe/ue oder \\u00fc),
 * - keine Zeile, die nur "/" oder "." enthaelt (SQL*Plus-Blockende),
 * - keine Zeile, die mit "@" oder "#" beginnt (SQL*Plus liest "@" als
 *   Skriptaufruf und "#" als Sofortbefehl - auch in Bloecken und Literalen).
 *   Ausnahme: Annotationen allein auf einer Zeile (@Override ...) entfallen
 *   in der Datenbankfassung; sie wirken nur beim Uebersetzen.
 * - keine Default-Methoden in Interfaces: Der Quellparser der OJVM (aus
 *   SQLJ-Zeiten) kennt sie nicht und meldet ORA-29536 (Rauchtest Stufe 3a).
 * - kein switch ueber Enums: Die synthetische SwitchMap-Klasse legt der
 *   Compiler der OJVM nicht ab (Installation Stufe 3a).
 * - kein Enum.valueOf: sucht per Reflexion und scheitert in der OJVM mit den
 *   Rechten des Aufrufers (Selbsttest Stufe 3a); stattdessen values().
 * - eindeutige Klassennamen (die Abhaengigkeiten werden ueber den einfachen
 *   Namen erkannt).
 *
 * Das Paket com.dan.ordx.werkzeug gehoert nicht in die Datenbank.
 *
 * Aufruf: SqlExport src-Verzeichnis ziel.sql
 */
public final class SqlExport {

    static final String PAKET = "com/dan/ordx";
    static final String AUSGENOMMEN = "com/dan/ordx/werkzeug/";
    static final String TRENNER = "~";
    static final int STUECK = 20000;

    private static final Pattern ANNOTATION = Pattern.compile("@[A-Za-z][A-Za-z0-9_.]*(\\(.*\\))?");
    private static final Pattern BEZEICHNER = Pattern.compile("[A-Za-z_$][A-Za-z0-9_$]*");
    private static final Pattern DEFAULT_METHODE = Pattern.compile("\\bdefault\\b(?!\\s*:)");
    private static final Pattern ENUM_DEKLARATION = Pattern.compile("\\benum\\s+([A-Za-z_$][A-Za-z0-9_$]*)");
    private static final Pattern VALUE_OF = Pattern.compile("\\b([A-Za-z_$][A-Za-z0-9_$]*)\\s*\\.\\s*valueOf\\s*\\(");
    private static final Pattern VALUE_OF_OHNE = Pattern.compile("(?<![.\\w$])valueOf\\s*\\(");
    private static final Pattern CASE_BEZEICHNER = Pattern.compile("\\bcase\\s+([A-Za-z_$][A-Za-z0-9_$.]*)\\s*:");

    /** Eine Quelldatei. */
    static final class Quelle {
        final String name;      // com/dan/ordx/quelle/Leser
        final String einfach;   // Leser
        final String text;      // fuer die Datenbank aufbereitet
        String originalText;    // wie in der Datei (Zeilennummern fuer Meldungen)
        final Set<String> nutzt = new LinkedHashSet<>();
        int entfernt;

        Quelle(String name, String einfach, String text) {
            this.name = name;
            this.einfach = einfach;
            this.text = text;
        }
    }

    private SqlExport() {
    }

    public static void main(String[] args) throws IOException {
        if (args.length != 2) {
            System.err.println("Aufruf: SqlExport <src-Verzeichnis> <ziel.sql>");
            System.exit(2);
        }
        List<String> fehler = new ArrayList<>();
        List<Quelle> quellen = einlesen(new File(args[0]), fehler);
        List<Quelle> folge = fehler.isEmpty() ? reihenfolge(quellen, fehler) : quellen;
        if (!fehler.isEmpty()) {
            for (String f : fehler) {
                System.err.println("SqlExport: " + f);
            }
            System.exit(1);
        }
        String sql = skript(folge);
        File ziel = new File(args[1]);
        byte[] neu = sql.getBytes(StandardCharsets.US_ASCII);
        if (ziel.isFile() && java.util.Arrays.equals(Files.readAllBytes(ziel.toPath()), neu)) {
            System.out.println("SqlExport: " + folge.size() + " Quellen, " + ziel + " unveraendert");
            return;
        }
        Files.write(ziel.toPath(), neu);
        System.out.println("SqlExport: " + folge.size() + " Quellen -> " + ziel);
    }

    // ------------------------------------------------------------ einlesen

    static List<Quelle> einlesen(File src, List<String> fehler) throws IOException {
        List<File> dateien = new ArrayList<>();
        sammeln(new File(src, PAKET), dateien);
        Collections.sort(dateien);
        List<Quelle> quellen = new ArrayList<>();
        Map<String, String> namen = new HashMap<>();
        for (File f : dateien) {
            String rel = src.toURI().relativize(f.toURI()).getPath();
            if (rel.startsWith(AUSGENOMMEN)) {
                continue;
            }
            byte[] b = Files.readAllBytes(f.toPath());
            String name = rel.substring(0, rel.length() - ".java".length());
            String einfach = name.substring(name.lastIndexOf('/') + 1);
            Quelle q = aufbereiten(rel, einfach, name, b, fehler);
            if (q == null) {
                continue;
            }
            String frueher = namen.put(einfach, name);
            if (frueher != null) {
                fehler.add(rel + ": Klassenname " + einfach + " auch in " + frueher);
            }
            quellen.add(q);
        }
        for (Quelle q : quellen) {
            abhaengigkeiten(q, namen.keySet());
        }
        enumValueOf(quellen, fehler);
        return quellen;
    }

    private static void sammeln(File d, List<File> aus) {
        File[] liste = d.listFiles();
        if (liste == null) {
            return;
        }
        for (File f : liste) {
            if (f.isDirectory()) {
                sammeln(f, aus);
            } else if (f.getName().endsWith(".java")) {
                aus.add(f);
            }
        }
    }

    /** Prueft die Zeilenregeln und entfernt reine Annotationszeilen. */
    static Quelle aufbereiten(String rel, String einfach, String name, byte[] b, List<String> fehler) {
        for (int i = 0; i < b.length; i++) {
            if ((b[i] & 0xFF) > 0x7E || (b[i] < 0x20 && b[i] != '\n' && b[i] != '\r' && b[i] != '\t')) {
                fehler.add(rel + ":" + zeileZu(b, i) + ": Zeichen 0x" + Integer.toHexString(b[i] & 0xFF)
                        + " - Java-Quellen muessen reines ASCII sein");
                return null;
            }
        }
        String text = new String(b, StandardCharsets.US_ASCII).replace("\r\n", "\n").replace('\t', ' ');
        StringBuilder sb = new StringBuilder(text.length());
        String[] zeilen = text.split("\n", -1);
        int entfernt = 0;
        for (int i = 0; i < zeilen.length; i++) {
            String z = zeilen[i];
            String s = z.trim();
            String ort = rel + ":" + (i + 1) + ": ";
            if (s.equals("/") || s.equals(".")) {
                fehler.add(ort + "Zeile nur mit '" + s + "' beendet in SQL*Plus den Block");
            } else if (s.startsWith("#")) {
                fehler.add(ort + "'#' am Zeilenanfang ist in SQL*Plus ein Sofortbefehl");
            } else if (s.startsWith("@")) {
                if (ANNOTATION.matcher(s).matches()) {
                    entfernt++;
                    continue;
                }
                fehler.add(ort + "'@' am Zeilenanfang ist in SQL*Plus ein Skriptaufruf");
            }
            if (z.contains(TRENNER + "'")) {
                fehler.add(ort + "Zeichenfolge " + TRENNER + "' ist der Trenner im SQL-Skript");
            }
            sb.append(z);
            if (i < zeilen.length - 1) {
                sb.append('\n');
            }
        }
        String t = sb.toString();
        while (t.endsWith("\n")) {
            t = t.substring(0, t.length() - 1);
        }
        Quelle q = new Quelle(name, einfach, t);
        q.entfernt = entfernt;
        q.originalText = text;
        sprachgrenzen(rel, q, fehler);
        return q;
    }

    private static int zeileZu(byte[] b, int pos) {
        int z = 1;
        for (int i = 0; i < pos; i++) {
            if (b[i] == '\n') {
                z++;
            }
        }
        return z;
    }

    /** Verweise auf andere Klassen der Engine: einfache Namen im Code ohne Kommentare und Texte. */
    static void abhaengigkeiten(Quelle q, Set<String> alle) {
        Matcher m = BEZEICHNER.matcher(nurCode(q.text));
        while (m.find()) {
            String w = m.group();
            if (!w.equals(q.einfach) && alle.contains(w)) {
                q.nutzt.add(w);
            }
        }
    }

    /** Entfernt Kommentare, Zeichenketten und Zeichen aus Java-Text. */
    static String nurCode(String t) {
        StringBuilder sb = new StringBuilder(t.length());
        int i = 0;
        int n = t.length();
        while (i < n) {
            char c = t.charAt(i);
            if (c == '/' && i + 1 < n && t.charAt(i + 1) == '/') {
                while (i < n && t.charAt(i) != '\n') {
                    i++;
                }
            } else if (c == '/' && i + 1 < n && t.charAt(i + 1) == '*') {
                int e = t.indexOf("*/", i + 2);
                int bis = e < 0 ? n : e + 2;
                sb.append(' ').append(zeilenumbrueche(t, i, bis));
                i = bis;
            } else if (c == '"' || c == '\'') {
                int a = i;
                i++;
                while (i < n && t.charAt(i) != c) {
                    if (t.charAt(i) == '\\') {
                        i++;
                    }
                    i++;
                }
                i++;
                sb.append(' ').append(zeilenumbrueche(t, a, Math.min(i, n)));
            } else {
                sb.append(c);
                i++;
            }
        }
        return sb.toString();
    }

    /** Die Zeilenumbrueche eines entfernten Abschnitts, damit Zeilennummern stimmen. */
    private static String zeilenumbrueche(String t, int von, int bis) {
        StringBuilder sb = new StringBuilder();
        for (int i = von; i < bis; i++) {
            if (t.charAt(i) == '\n') {
                sb.append('\n');
            }
        }
        return sb.toString();
    }

    /**
     * Sprachgrenzen der OJVM:
     * Default-Methoden (und Annotation-Defaults) lehnt der Quellparser ab (ORA-29536);
     * ein switch ueber ein Enum erzeugt eine synthetische Klasse (Name$1 mit der
     * SwitchMap), die der Compiler der OJVM nicht ablegen kann ("error while
     * writing ... destination for ..."). Erkannt an case-Marken, die Bezeichner
     * sind; switch ueber String, char und Zahlen (Literale) ist erlaubt.
     */
    static void sprachgrenzen(String rel, Quelle q, List<String> fehler) {
        String[] zeilen = nurCode(q.originalText).split("\n", -1);
        for (int i = 0; i < zeilen.length; i++) {
            if (DEFAULT_METHODE.matcher(zeilen[i]).find()) {
                fehler.add(rel + ":" + (i + 1) + ": 'default' ausserhalb von switch - Default-Methoden"
                        + " versteht der Quellparser der OJVM nicht (ORA-29536)");
            }
            Matcher m = CASE_BEZEICHNER.matcher(zeilen[i]);
            if (m.find()) {
                fehler.add(rel + ":" + (i + 1) + ": 'case " + m.group(1) + ":' - switch ueber ein Enum"
                        + " erzeugt eine Hilfsklasse, die die OJVM nicht ablegt; if/else verwenden");
            }
        }
    }

    /**
     * Enum.valueOf sucht per Reflexion und scheitert in der OJVM mit den Rechten
     * des Aufrufers (IllegalArgumentException, Selbsttest Stufe 3a). Gesucht
     * wird X.valueOf( fuer jedes Enum X der Engine und Enum.valueOf(.
     */
    static void enumValueOf(List<Quelle> quellen, List<String> fehler) {
        Set<String> enums = new LinkedHashSet<>();
        for (Quelle q : quellen) {
            Matcher m = ENUM_DEKLARATION.matcher(nurCode(q.originalText));
            while (m.find()) {
                enums.add(m.group(1));
            }
        }
        enums.add("Enum");
        for (Quelle q : quellen) {
            String code = nurCode(q.originalText);
            boolean hatEnum = ENUM_DEKLARATION.matcher(code).find();
            String[] zeilen = code.split("\n", -1);
            for (int i = 0; i < zeilen.length; i++) {
                if (hatEnum && VALUE_OF_OHNE.matcher(zeilen[i]).find()) {
                    fehler.add(q.name + ".java:" + (i + 1) + ": valueOf( in einer Quelle mit Enum - scheitert in"
                            + " der OJVM (Reflexion); Schleife ueber values() verwenden");
                }
                Matcher m = VALUE_OF.matcher(zeilen[i]);
                while (m.find()) {
                    if (enums.contains(m.group(1))) {
                        fehler.add(q.name + ".java:" + (i + 1) + ": " + m.group(1) + ".valueOf - scheitert in der"
                                + " OJVM (Reflexion); Schleife ueber values() verwenden");
                    }
                }
            }
        }
    }

    // --------------------------------------------------------- Reihenfolge

    /** Topologische Ordnung (verwendete Klassen zuerst), bei Gleichstand nach Name. */
    static List<Quelle> reihenfolge(List<Quelle> quellen, List<String> fehler) {
        Map<String, Quelle> nachName = new TreeMap<>();
        for (Quelle q : quellen) {
            nachName.put(q.einfach, q);
        }
        Map<String, Integer> offen = new LinkedHashMap<>();
        for (Quelle q : quellen) {
            offen.put(q.einfach, q.nutzt.size());
        }
        List<Quelle> folge = new ArrayList<>();
        Set<String> fertig = new LinkedHashSet<>();
        while (folge.size() < quellen.size()) {
            Quelle naechste = null;
            for (Quelle q : sortiert(quellen)) {
                if (!fertig.contains(q.einfach) && fertig.containsAll(q.nutzt)) {
                    naechste = q;
                    break;
                }
            }
            if (naechste == null) {
                List<String> rest = new ArrayList<>();
                for (Quelle q : quellen) {
                    if (!fertig.contains(q.einfach)) {
                        Set<String> fehlt = new LinkedHashSet<>(q.nutzt);
                        fehlt.removeAll(fertig);
                        rest.add(q.einfach + " -> " + fehlt);
                    }
                }
                fehler.add("Zyklus zwischen Quellen: " + rest);
                return quellen;
            }
            folge.add(naechste);
            fertig.add(naechste.einfach);
        }
        return folge;
    }

    private static List<Quelle> sortiert(List<Quelle> quellen) {
        List<Quelle> l = new ArrayList<>(quellen);
        l.sort((a, b) -> a.name.compareTo(b.name));
        return l;
    }

    // ---------------------------------------------------------------- SQL

    static String skript(List<Quelle> folge) {
        StringBuilder sb = new StringBuilder(256 * 1024);
        int zeilen = 0;
        int entfernt = 0;
        for (Quelle q : folge) {
            zeilen += q.text.split("\n", -1).length;
            entfernt += q.entfernt;
        }
        z(sb, "-- ===========================================================================");
        z(sb, "-- ORD_DEMO - Stufe 3 / 21: Java-Quellen der ORDX-Engine");
        z(sb, "--");
        z(sb, "-- ERZEUGT von com.dan.ordx.werkzeug.SqlExport (java/ORDX_Engine, nach jedem");
        z(sb, "-- Build). Nicht von Hand aendern - die Quellen liegen in");
        z(sb, "-- java/ORDX_Engine/src/com/dan/ordx.");
        z(sb, "--");
        z(sb, "-- Engine " + Version.ENGINE + ": " + folge.size() + " Quellen, " + zeilen + " Zeilen.");
        z(sb, "-- Jede Quelle wird per EXECUTE IMMEDIATE angelegt und uebersetzt; die");
        z(sb, "-- Reihenfolge folgt den Abhaengigkeiten. Reine Annotationszeilen (" + entfernt + ")");
        z(sb, "-- entfallen, weil SQL*Plus eine Zeile mit @ am Anfang als Skriptaufruf liest.");
        z(sb, "-- Am Ende bricht ein Pruefblock ab, wenn eine Java-Klasse in ORDX ungueltig ist.");
        z(sb, "-- Aufruf aus install.sql als SYS.");
        z(sb, "-- ===========================================================================");
        z(sb, "");
        z(sb, "PROMPT");
        z(sb, "PROMPT === 21 ORDX: Java-Quellen der Engine (" + folge.size() + ") ===");
        z(sb, "SET DEFINE OFF");
        z(sb, "SET SQLBLANKLINES ON");
        z(sb, "ALTER SESSION SET CURRENT_SCHEMA = ORDX;");
        z(sb, "");
        for (Quelle q : folge) {
            block(sb, q);
        }
        z(sb, "PROMPT Pruefung der Java-Klassen");
        z(sb, "DECLARE");
        z(sb, "  l_quellen   PLS_INTEGER;");
        z(sb, "  l_ungueltig PLS_INTEGER;");
        z(sb, "BEGIN");
        z(sb, "  SELECT COUNT(CASE WHEN object_type = 'JAVA SOURCE' THEN 1 END),");
        z(sb, "         COUNT(CASE WHEN status <> 'VALID' THEN 1 END)");
        z(sb, "    INTO l_quellen, l_ungueltig");
        z(sb, "    FROM dba_objects");
        z(sb, "   WHERE owner = 'ORDX'");
        z(sb, "     AND object_type IN ('JAVA SOURCE', 'JAVA CLASS');");
        z(sb, "  IF l_ungueltig > 0 THEN");
        z(sb, "    FOR f IN (SELECT dbms_java.longname(name) AS name, line, text");
        z(sb, "                FROM dba_errors");
        z(sb, "               WHERE owner = 'ORDX' AND type LIKE 'JAVA%'");
        z(sb, "               ORDER BY name, sequence) LOOP");
        z(sb, "      DBMS_OUTPUT.PUT_LINE('  ' || f.name || ':' || f.line || ' ' || SUBSTR(f.text, 1, 200));");
        z(sb, "    END LOOP;");
        z(sb, "    RAISE_APPLICATION_ERROR(-20193, l_ungueltig || ' ungueltige Java-Objekte in ORDX.');");
        z(sb, "  END IF;");
        z(sb, "  DBMS_OUTPUT.PUT_LINE('  ' || l_quellen || ' Java-Quellen, alle Klassen gueltig (erwartet "
                + folge.size() + ").');");
        z(sb, "END;");
        z(sb, "/");
        z(sb, "");
        z(sb, "ALTER SESSION SET CURRENT_SCHEMA = SYS;");
        return sb.toString();
    }

    private static void block(StringBuilder sb, Quelle q) {
        z(sb, "PROMPT   " + q.name + (q.nutzt.isEmpty() ? "" : "  (nutzt " + String.join(", ", q.nutzt) + ")"));
        z(sb, "DECLARE");
        z(sb, "  l_ddl CLOB;");
        z(sb, "  PROCEDURE teil(p VARCHAR2) IS");
        z(sb, "  BEGIN");
        z(sb, "    DBMS_LOB.WRITEAPPEND(l_ddl, LENGTH(p), p);");
        z(sb, "  END teil;");
        z(sb, "BEGIN");
        z(sb, "  DBMS_LOB.CREATETEMPORARY(l_ddl, TRUE);");
        String ddl = "CREATE OR REPLACE AND COMPILE JAVA SOURCE NAMED ordx.\"" + q.name + "\" AS\n" + q.text + "\n";
        for (String st : stuecke(ddl)) {
            z(sb, "  teil(q'" + TRENNER + st + TRENNER + "');");
        }
        z(sb, "  EXECUTE IMMEDIATE l_ddl;");
        z(sb, "  DBMS_LOB.FREETEMPORARY(l_ddl);");
        z(sb, "EXCEPTION");
        z(sb, "  WHEN OTHERS THEN");
        z(sb, "    DBMS_OUTPUT.PUT_LINE('  FEHLER " + q.name + ": ' || SQLERRM);");
        z(sb, "END;");
        z(sb, "/");
        z(sb, "");
    }

    /** Teilt an Zeilengrenzen in Stuecke unter dem Limit eines PL/SQL-Literals. */
    static List<String> stuecke(String text) {
        List<String> teile = new ArrayList<>();
        StringBuilder akt = new StringBuilder();
        for (String z : text.split("\n", -1)) {
            if (akt.length() + z.length() + 1 > STUECK && akt.length() > 0) {
                teile.add(akt.toString());
                akt.setLength(0);
            }
            akt.append(z).append('\n');
        }
        String rest = akt.toString();
        if (rest.endsWith("\n\n")) {
            rest = rest.substring(0, rest.length() - 1);
        }
        if (!rest.isEmpty()) {
            teile.add(rest);
        }
        return teile;
    }

    private static void z(StringBuilder sb, String s) {
        sb.append(s).append('\n');
    }
}
