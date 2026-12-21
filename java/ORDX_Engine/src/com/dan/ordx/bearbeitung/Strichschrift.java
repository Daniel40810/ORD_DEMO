package com.dan.ordx.bearbeitung;

/**
 * Strichschrift fuer Text-Wasserzeichen (Stufe 5b, Entscheidung 3): die
 * Hershey-Schriften aus HersheyDaten, ausgepackt in Zahlen. Die OJVM hat
 * keine Schriften (Inventar 5a), deshalb zeichnet ORDX Text aus Strichen.
 *
 * Eine Glyphe ist ein int[][]: Zeile 0 = {links, rechts} (Grenzen fuer den
 * Vorschub), jede weitere Zeile ein Strich als x0, y0, x1, y1, ... in
 * Hershey-Einheiten (y nach unten, Grundlinie bei 9, Zeile von -16 bis 16).
 *
 * Zeichen: 32 bis 126 aus den Schriftdaten, dazu Umlaute (Grundzeichen mit
 * zwei Punkten), sz, Copyright und Grad (eigene Zeichen in HersheyDaten).
 */
final class Strichschrift {

    static final int SERIFENLOS = 0;
    static final int SERIFEN = 1;

    /** Grundlinie und Zeilenhoehe in Hershey-Einheiten. */
    static final int GRUNDLINIE = 9;
    static final int OBEN = -16;
    static final int ZEILE = 32;

    private static int[][][] serifenlos;
    private static int[][][] serifen;

    private Strichschrift() {
    }

    /** Gibt es fuer das Zeichen eine Glyphe? */
    static boolean hat(char c) {
        return c >= 32 && c <= 126 || "\u00c4\u00d6\u00dc\u00e4\u00f6\u00fc\u00df\u00a9\u00b0".indexOf(c) >= 0;
    }

    /** Glyphe eines Zeichens, null ohne Glyphe. */
    static int[][] glyphe(int schrift, char c) {
        int[][][] satz = satz(schrift);
        if (c >= 32 && c <= 126) {
            return satz[c - 32];
        }
        switch (c) {
            case '\u00c4':
                return mitPunkten(satz['A' - 32], -16, 4);
            case '\u00d6':
                return mitPunkten(satz['O' - 32], -16, 4);
            case '\u00dc':
                return mitPunkten(satz['U' - 32], -16, 4);
            case '\u00e4':
                return mitPunkten(satz['a' - 32], -8, 3);
            case '\u00f6':
                return mitPunkten(satz['o' - 32], -8, 3);
            case '\u00fc':
                return mitPunkten(satz['u' - 32], -8, 3);
            case '\u00df':
                return lesen(HersheyDaten.SZ);
            case '\u00a9':
                return lesen(HersheyDaten.COPYRIGHT);
            case '\u00b0':
                return lesen(HersheyDaten.GRAD);
            default:
                return null;
        }
    }

    private static synchronized int[][][] satz(int schrift) {
        if (schrift == SERIFEN) {
            if (serifen == null) {
                serifen = auspacken(HersheyDaten.COMPLEX);
            }
            return serifen;
        }
        if (serifenlos == null) {
            serifenlos = auspacken(HersheyDaten.SIMPLEX);
        }
        return serifenlos;
    }

    private static int[][][] auspacken(String[] daten) {
        int[][][] g = new int[daten.length][][];
        for (int i = 0; i < daten.length; i++) {
            g[i] = lesen(daten[i]);
        }
        return g;
    }

    /** Eine Glyphe aus der jhf-Kodierung: Grenzpaar, dann Punkte, " R" hebt den Stift. */
    static int[][] lesen(String d) {
        int striche = 0;
        boolean imStrich = false;
        for (int i = 2; i + 1 < d.length(); i += 2) {
            if (d.charAt(i) == ' ' && d.charAt(i + 1) == 'R') {
                imStrich = false;
            } else if (!imStrich) {
                striche++;
                imStrich = true;
            }
        }
        int[][] g = new int[striche + 1][];
        g[0] = new int[] {d.charAt(0) - 'R', d.charAt(1) - 'R'};
        int k = 0;
        int i = 2;
        while (i + 1 < d.length()) {
            if (d.charAt(i) == ' ' && d.charAt(i + 1) == 'R') {
                i += 2;
                continue;
            }
            int n = 0;
            int j = i;
            while (j + 1 < d.length() && !(d.charAt(j) == ' ' && d.charAt(j + 1) == 'R')) {
                n++;
                j += 2;
            }
            int[] s = new int[2 * n];
            for (int p = 0; p < n; p++) {
                s[2 * p] = d.charAt(i + 2 * p) - 'R';
                s[2 * p + 1] = d.charAt(i + 2 * p + 1) - 'R';
            }
            g[++k] = s;
            i = j;
        }
        return g;
    }

    /** Grundzeichen mit zwei Punkten (Rauten mit Radius 1) bei x = -dx und +dx, Hoehe y. */
    private static int[][] mitPunkten(int[][] basis, int y, int dx) {
        int[][] g = new int[basis.length + 2][];
        System.arraycopy(basis, 0, g, 0, basis.length);
        g[basis.length] = raute(-dx, y);
        g[basis.length + 1] = raute(dx, y);
        return g;
    }

    private static int[] raute(int x, int y) {
        return new int[] {x, y - 1, x - 1, y, x, y + 1, x + 1, y, x, y - 1};
    }
}
