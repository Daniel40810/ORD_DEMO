package com.dan.ordx.text;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.HashMap;
import java.util.Map;

/**
 * Text aus RTF 1.x (ab 0.7.1): Absaetze, Tabellen, Kopf- und Fusszeilen,
 * Fussnoten; Zeichen hexadezimal in der Codepage der Schrift, als Steuerwort
 * u mit Zahl und Ersatzzeichen und als Woerter (emdash, ldblquote ...). Ohne
 * Text bleiben Schrift- und Farbtabelle, Formatvorlagen, Infoverzeichnis,
 * Bilder, Feldbefehle, verborgener Text und jedes Ziel, das mit Stern beginnt.
 */
final class Rtftext {

    /** Ziele ohne sichtbaren Text. */
    private static final String OHNE_TEXT = " fonttbl colortbl stylesheet info pict objdata filetbl listtable "
        + "listoverridetable revtbl rsidtbl themedata colorschememapping datastore latentstyles fldinst generator "
        + "xmlnstbl nonshppict private annotation atnid atnauthor bkmkstart bkmkend tc tcn xe template mmathPr ";
    /** Ziele, deren Text fuer sich steht. */
    private static final String EIGENE_ZEILE = " header headerl headerr headerf footer footerl footerr footerf footnote ";
    private static final String ZEILE = " par line sect page row nestrow column softline ";
    private static final String ZELLE = " tab cell nestcell ";

    /** Zustand einer Gruppe. */
    static final class Gruppe {
        boolean weg;
        boolean schriften;
        boolean verborgen;
        int ersatz = 1;
        Charset zeichensatz;
        boolean symbol;

        Gruppe kopie() {
            Gruppe g = new Gruppe();
            g.weg = weg;
            g.schriften = schriften;
            g.verborgen = verborgen;
            g.ersatz = ersatz;
            g.zeichensatz = zeichensatz;
            g.symbol = symbol;
            return g;
        }
    }

    private final byte[] b;
    private final Textfluss aus = new Textfluss();
    private final Deque<Gruppe> stapel = new ArrayDeque<Gruppe>();
    private final Map<Integer, Integer> schriften = new HashMap<Integer, Integer>();
    private final ByteArrayOutputStream roh = new ByteArrayOutputStream();
    private Gruppe g = new Gruppe();
    private Charset vorgabe = Textkodierung.WINDOWS_1252;
    private int schrift;
    private int auslassen;
    private int pos;

    private Rtftext(byte[] b) {
        this.b = b;
        g.zeichensatz = vorgabe;
    }

    static String lesen(byte[] b) {
        Rtftext r = new Rtftext(b);
        r.lauf();
        return r.aus.toString();
    }

    private void lauf() {
        while (pos < b.length) {
            int c = b[pos] & 0xFF;
            if (c == '{') {
                fertig();
                auslassen = 0;
                stapel.push(g);
                g = g.kopie();
                pos++;
            } else if (c == '}') {
                fertig();
                auslassen = 0;
                if (!stapel.isEmpty()) {
                    g = stapel.pop();
                }
                pos++;
            } else if (c == '\\') {
                pos++;
                befehl();
            } else if (c == '\r' || c == '\n' || c == 0) {
                pos++;
            } else {
                zeichen(c);
                pos++;
            }
        }
        fertig();
    }

    /** Ein Byte im Zeichensatz der Schrift. */
    private void zeichen(int c) {
        if (auslassen > 0) {
            auslassen--;
        } else if (!g.weg && !g.verborgen) {
            roh.write(c);
        }
    }

    /** Dekodiert die gesammelten Byte: mehrere hintereinander koennen ein Zeichen sein (ostasiatisch). */
    private void fertig() {
        if (roh.size() == 0) {
            return;
        }
        byte[] d = roh.toByteArray();
        roh.reset();
        if (g.symbol) {
            for (byte x : d) {
                aus.zeichen((x & 0xFF) == 0xB7 ? '\u2022' : ' ');
            }
        } else {
            aus.text(new String(d, g.zeichensatz));
        }
    }

    private void unicode(int n) {
        fertig();
        if (!g.weg && !g.verborgen) {
            aus.zeichen((char) (n < 0 ? n + 65536 : n));
        }
        auslassen = g.ersatz;
    }

    private void leer(int art) {
        fertig();
        if (!g.weg && !g.verborgen) {
            aus.leer(art);
        }
    }

    private void befehl() {
        if (pos >= b.length) {
            return;
        }
        int c = b[pos] & 0xFF;
        if (!(c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z')) {
            pos++;
            symbol(c);
            return;
        }
        int a = pos;
        while (pos < b.length && (b[pos] >= 'a' && b[pos] <= 'z' || b[pos] >= 'A' && b[pos] <= 'Z')) {
            pos++;
        }
        String wort = new String(b, a, pos - a, StandardCharsets.US_ASCII);
        int z = pos;
        if (z < b.length && b[z] == '-') {
            z++;
        }
        int ziffern = z;
        while (z < b.length && b[z] >= '0' && b[z] <= '9' && z - ziffern < 10) {
            z++;
        }
        boolean mitZahl = z > ziffern;
        int zahl = 0;
        if (mitZahl) {
            zahl = (int) Long.parseLong(new String(b, pos, z - pos, StandardCharsets.US_ASCII));
            pos = z;
        }
        if (pos < b.length && b[pos] == ' ') {
            pos++;
        }
        auslassen = 0;
        wort(wort, mitZahl, zahl);
    }

    /** Backslash mit einem Zeichen, das kein Buchstabe ist. */
    private void symbol(int c) {
        if (c == '\'') {
            if (pos + 1 < b.length) {
                int h = Character.digit(b[pos], 16);
                int l = Character.digit(b[pos + 1], 16);
                if (h >= 0 && l >= 0) {
                    zeichen(h * 16 + l);
                    pos += 2;
                }
            }
        } else if (c == '\\' || c == '{' || c == '}') {
            zeichen(c);
        } else if (c == 0x7E) {           // Tilde: geschuetztes Leerzeichen
            leer(Textfluss.LEERZEICHEN);
        } else if (c == '_') {
            zeichen('-');
        } else if (c == '*') {
            g.weg = true;                 // ein Ziel, das ein Leser weglassen darf
        } else if (c == '\n' || c == '\r') {
            leer(Textfluss.ZEILE);
        }
        // Trennstelle (-), Formelzeichen (|) und Untereintrag (:) tragen keinen Text
    }

    private void wort(String w, boolean mitZahl, int zahl) {
        if (w.equals("u") && mitZahl) {
            unicode(zahl);
        } else if (w.equals("uc") && mitZahl) {
            g.ersatz = Math.max(0, zahl);
        } else if (w.equals("bin") && mitZahl) {
            pos = (int) Math.min(b.length, (long) pos + Math.max(0, zahl));
        } else if (in(ZEILE, w)) {
            leer(Textfluss.ZEILE);
        } else if (in(ZELLE, w)) {
            leer(Textfluss.TABULATOR);
        } else if (w.equals("f") && mitZahl) {
            fertig();
            schrift = zahl;
            if (!g.schriften) {
                schriftWaehlen();
            }
        } else if (w.equals("fcharset") && g.schriften) {
            schriften.put(schrift, zahl);
        } else if (w.equals("plain")) {
            fertig();
            g.verborgen = false;
            g.zeichensatz = vorgabe;
            g.symbol = false;
        } else if (w.equals("v")) {
            fertig();
            g.verborgen = !mitZahl || zahl != 0;
        } else if (w.equals("ansicpg") && mitZahl) {
            vorgabe(Textkodierung.codepage(zahl));
        } else if (w.equals("mac")) {
            vorgabe(Textkodierung.codepage(10000));
        } else if (w.equals("pc")) {
            vorgabe(Textkodierung.codepage(437));
        } else if (w.equals("pca")) {
            vorgabe(Textkodierung.codepage(850));
        } else if (in(OHNE_TEXT, w)) {
            g.weg = true;
            g.schriften = w.equals("fonttbl");
        } else if (in(EIGENE_ZEILE, w)) {
            leer(Textfluss.ZEILE);
        } else {
            einZeichen(w);
        }
    }

    private void einZeichen(String w) {
        char c;
        switch (w) {
            case "emdash":
                c = '\u2014';
                break;
            case "endash":
                c = '\u2013';
                break;
            case "lquote":
                c = '\u2018';
                break;
            case "rquote":
                c = '\u2019';
                break;
            case "ldblquote":
                c = '\u201c';
                break;
            case "rdblquote":
                c = '\u201d';
                break;
            case "bullet":
                c = '\u2022';
                break;
            case "emspace":
            case "enspace":
            case "qmspace":
                c = ' ';
                break;
            default:
                return;                    // Formatierung
        }
        fertig();
        if (!g.weg && !g.verborgen) {
            aus.zeichen(c);
        }
    }

    private void vorgabe(Charset c) {
        fertig();
        vorgabe = c;
        g.zeichensatz = c;
    }

    private void schriftWaehlen() {
        Integer fc = schriften.get(schrift);
        Charset c = fc == null ? vorgabe : Textkodierung.fcharset(fc, vorgabe);
        g.symbol = c == null;
        g.zeichensatz = c == null ? vorgabe : c;
    }

    private static boolean in(String liste, String w) {
        return liste.contains(" " + w + " ");
    }
}
