package com.dan.ordx.merkmal;

import com.dan.ordx.bearbeitung.Bearbeitungsfehler;

/**
 * Vergleicht ein gesuchtes Merkmal mit einem Bild - Ersatz fuer SI_Score und
 * die Funktionen SI_ScoreBy... (ab 0.6.0). Wie bei Oracle: 0 = gleich, 100 =
 * voellig verschieden; die Merkmalsliste ist das mit den Gewichten gewogene
 * Mittel. Die Werte selbst sind eigene (siehe Merkmalsrechner), nicht die von
 * Oracle.
 *
 * - Farbe: Abstand im RGB-Wuerfel, Schwarz zu Weiss = 100.
 * - Histogramm: Farbtransport (wie viel Farbe muesste wie weit verschoben
 *   werden). Ein Histogramm mit weniger als 100 Prozent laesst den Rest offen,
 *   eines mit mehr wird auf 100 Prozent verkleinert.
 * - Position: mittlerer Farbabstand der Felder.
 * - Textur: Mittel der fuenf Unterschiede; die Richtung zaehlt nur so weit,
 *   wie beide Bilder gerichtet sind.
 *
 * Ergebnisse in Zehntausendsteln (1000000 = 100), -1 = nicht vergleichbar
 * (ein Merkmal fehlt).
 */
public final strictfp class Aehnlichkeit {

    /** Laenge der Raumdiagonale des RGB-Wuerfels, zum Quadrat. */
    private static final double DIAGONALE2 = 3.0 * 255 * 255;

    private Aehnlichkeit() {
    }

    /** Abstand zweier Farben 0xRRGGBB: 0 bis 1000000. */
    public static int farbabstand(int a, int b) {
        int r = (a >> 16 & 0xFF) - (b >> 16 & 0xFF);
        int g = (a >> 8 & 0xFF) - (b >> 8 & 0xFF);
        int d = (a & 0xFF) - (b & 0xFF);
        return (int) Math.floor(Math.sqrt((r * r + g * g + d * d) / DIAGONALE2) * Merkmale.GANZ + 0.5);
    }

    public static int farbe(Merkmale gesucht, Merkmale bild) {
        return gesucht.farbe < 0 || bild.farbe < 0 ? -1 : farbabstand(gesucht.farbe, bild.farbe);
    }

    public static int histogramm(Merkmale gesucht, Merkmale bild) {
        if (gesucht.farben == null || bild.farben == null) {
            return -1;
        }
        long[] menge = hoechstensGanz(gesucht.anteile);
        long[] angebot = hoechstensGanz(bild.anteile);
        long m = summe(menge);
        long a = summe(angebot);
        if (m == 0 || a == 0) {
            return -1;
        }
        if (a < m) {
            // auch das Bild ist nur ein Teil (selbst gebautes Histogramm): beide auf dieselbe Menge
            for (int i = 0; i < menge.length; i++) {
                menge[i] *= a;
            }
            for (int j = 0; j < angebot.length; j++) {
                angebot[j] *= m;
            }
            m *= a;
        }
        int[][] k = new int[menge.length][angebot.length];
        for (int i = 0; i < menge.length; i++) {
            for (int j = 0; j < angebot.length; j++) {
                k[i][j] = farbabstand(gesucht.farben[i], bild.farben[j]);
            }
        }
        return (int) teilen(Farbtransport.kosten(menge, angebot, k), m);
    }

    public static int positionen(Merkmale gesucht, Merkmale bild) {
        if (gesucht.positionen == null || bild.positionen == null) {
            return -1;
        }
        int n = Math.min(gesucht.positionen.length, bild.positionen.length);
        long s = 0;
        for (int i = 0; i < n; i++) {
            s += farbabstand(gesucht.positionen[i], bild.positionen[i]);
        }
        return n == 0 ? -1 : (int) teilen(s, n);
    }

    public static int textur(Merkmale gesucht, Merkmale bild) {
        int[] a = gesucht.textur;
        int[] b = bild.textur;
        if (a == null || b == null) {
            return -1;
        }
        long s = unterschied(a, b, Merkmale.GROBHEIT) + unterschied(a, b, Merkmale.KONTRAST)
                + unterschied(a, b, Merkmale.GERICHTET) + unterschied(a, b, Merkmale.KANTEN);
        // Richtung: 90 Grad Unterschied = 100, gewogen mit der kleineren Gerichtetheit
        long d = Math.abs((long) a[Merkmale.RICHTUNG] - b[Merkmale.RICHTUNG]);
        d = Math.min(d, 180L * Merkmale.EINHEIT - d);
        long g = Math.min(Merkmale.GANZ, Math.min(a[Merkmale.GERICHTET], b[Merkmale.GERICHTET]));
        s += teilen(d * g, 90L * Merkmale.EINHEIT);
        return (int) Math.min(Merkmale.GANZ, teilen(s, Merkmale.TEXTURWERTE));
    }

    private static long unterschied(int[] a, int[] b, int i) {
        return Math.min(Merkmale.GANZ, Math.abs((long) a[i] - b[i]));
    }

    /**
     * Gewogenes Mittel wie SI_FeatureList.SI_Score: Merkmale ohne Wert (-1) oder
     * ohne Gewicht zaehlen nicht.
     *
     * @param scores   Farbe, Histogramm, Position, Textur
     * @param gewichte dazu, ab 0 (null = alle gleich)
     * @return 0 bis 1000000 oder -1, wenn nichts zaehlt
     */
    public static int zusammen(int[] scores, double[] gewichte) {
        double s = 0;
        double g = 0;
        for (int i = 0; i < scores.length; i++) {
            double w = gewichte == null ? 1.0 : gewichte[i];
            if (scores[i] >= 0 && w > 0) {
                s += w * scores[i];
                g += w;
            }
        }
        return g > 0 ? (int) Math.floor(s / g + 0.5) : -1;
    }

    /** Alle vier Werte: Farbe, Histogramm, Position, Textur. */
    public static int[] alle(Merkmale gesucht, Merkmale bild) {
        return new int[] {farbe(gesucht, bild), histogramm(gesucht, bild), positionen(gesucht, bild),
            textur(gesucht, bild)};
    }

    /**
     * Fuer PL/SQL: zwei Merkmale in Textform, vier Werte mit Semikolon
     * dazwischen (Farbe;Histogramm;Position;Textur), leer = nicht vergleichbar.
     */
    public static String text(String gesucht, String bild) throws Bearbeitungsfehler {
        int[] s = alle(Merkmale.lesen(gesucht), Merkmale.lesen(bild));
        StringBuilder b = new StringBuilder();
        for (int i = 0; i < s.length; i++) {
            b.append(i > 0 ? ";" : "").append(s[i] < 0 ? "" : Merkmale.zahl(s[i]));
        }
        return b.toString();
    }

    // -------------------------------------------------------------- Hilfen

    /** Mengen, bei mehr als 100 Prozent auf 100 Prozent verkleinert (Summe dann genau 100). */
    private static long[] hoechstensGanz(int[] anteile) {
        long[] m = new long[anteile.length];
        long s = 0;
        for (int i = 0; i < m.length; i++) {
            m[i] = anteile[i];
            s += m[i];
        }
        if (s > Merkmale.GANZ) {
            long rest = Merkmale.GANZ;
            long bisher = 0;
            long vergeben = 0;
            for (int i = 0; i < m.length; i++) {
                bisher += anteile[i];
                long bis = bisher * Merkmale.GANZ / s;
                m[i] = bis - vergeben;
                vergeben = bis;
                rest -= m[i];
            }
            m[m.length - 1] += rest;
        }
        return m;
    }

    private static long summe(long[] m) {
        long s = 0;
        for (long x : m) {
            s += x;
        }
        return s;
    }

    /** Kaufmaennisch gerundet, beide ab 0. */
    private static long teilen(long a, long b) {
        return a / b + (a % b * 2 >= b ? 1 : 0);
    }
}
