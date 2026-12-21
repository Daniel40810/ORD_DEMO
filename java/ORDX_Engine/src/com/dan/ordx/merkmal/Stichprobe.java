package com.dan.ordx.merkmal;

import com.dan.ordx.bearbeitung.Rasterbild;

/**
 * Das Bild, an dem die Merkmale gemessen werden: hoechstens 100 Pixel lange
 * Kante, jeder Punkt das Mittel seiner Flaeche im Original (kleinere Bilder
 * bleiben, wie sie sind). So hat dasselbe Bild in anderer Groesse fast
 * dieselben Merkmale, und die Rechnung dauert bei jedem Bild gleich lang.
 *
 * Gemittelt wird genau (Flaechenanteile als ganze Zahlen), gewichtet mit dem
 * Alphawert: Durchsichtiges zaehlt nicht. Ist alles durchsichtig, gilt das
 * Bild ohne Alphakanal.
 */
final class Stichprobe {

    /** Laengste Kante (SQL/MM nennt nur "n samples"). */
    static final int KANTE = 100;

    final int breite;
    final int hoehe;
    /** Farbe je Punkt, 0xRRGGBB. */
    final int[] rgb;
    /** Deckung je Punkt, 0 (zaehlt nicht) bis 255. */
    final int[] deckung;
    /** Mittlere Farbe ueber das ganze Bild. */
    final int mittel;

    Stichprobe(Rasterbild r) {
        int w = r.breite();
        int h = r.hoehe();
        int m = Math.max(w, h);
        breite = m <= KANTE ? w : Math.max(1, (int) ((2L * w * KANTE + m) / (2L * m)));
        hoehe = m <= KANTE ? h : Math.max(1, (int) ((2L * h * KANTE + m) / (2L * m)));
        int n = breite * hoehe;
        long[][] s = summen(r, false);
        long alles = 0;
        for (int i = 0; i < n; i++) {
            alles += s[0][i];
        }
        if (alles == 0) {
            s = summen(r, true);
            alles = 0;
            for (int i = 0; i < n; i++) {
                alles += s[0][i];
            }
        }
        rgb = new int[n];
        deckung = new int[n];
        long flaeche = m <= KANTE ? 1 : (long) w * h;
        // drei Farbsummen ueber das ganze Bild; durch flaeche gekuerzt, damit nichts ueberlaeuft
        double[] g = new double[3];
        for (int i = 0; i < n; i++) {
            long a = s[0][i];
            if (a > 0) {
                int f = 0;
                for (int k = 1; k <= 3; k++) {
                    f = f << 8 | (int) ((2 * s[k][i] + a) / (2 * a));
                    g[k - 1] += (double) s[k][i];
                }
                rgb[i] = f;
                deckung[i] = (int) ((2 * a + flaeche) / (2 * flaeche));
            }
        }
        int f = 0;
        for (int k = 0; k < 3; k++) {
            f = f << 8 | (int) Math.min(255, Math.floor(g[k] / (double) alles + 0.5));
        }
        mittel = f;
    }

    /** Je Punkt die Summen von Alpha, Alpha * R, Alpha * G, Alpha * B ueber seine Flaeche. */
    private long[][] summen(Rasterbild r, boolean ohneAlpha) {
        int w = r.breite();
        int h = r.hoehe();
        int[] px = r.argb();
        long[][] s = new long[4][breite * hoehe];
        boolean gleich = w == breite && h == hoehe;
        long[][] z = new long[4][breite];
        for (int y = 0; y < h; y++) {
            for (int k = 0; k < 4; k++) {
                java.util.Arrays.fill(z[k], 0L);
            }
            int zeile = y * w;
            if (gleich) {
                for (int x = 0; x < w; x++) {
                    punkt(z, x, px[zeile + x], 1, ohneAlpha);
                }
                for (int k = 0; k < 4; k++) {
                    System.arraycopy(z[k], 0, s[k], y * breite, breite);
                }
                continue;
            }
            // Original-Pixel x deckt [x * breite, (x + 1) * breite), Punkt t deckt [t * w, (t + 1) * w)
            int t = 0;
            long ende = w;
            long von = 0;
            for (int x = 0; x < w; x++) {
                long bis = von + breite;
                if (bis <= ende) {
                    punkt(z, t, px[zeile + x], breite, ohneAlpha);
                } else {
                    int links = (int) (ende - von);
                    if (links > 0) {
                        punkt(z, t, px[zeile + x], links, ohneAlpha);
                    }
                    t++;
                    ende += w;
                    punkt(z, t, px[zeile + x], breite - links, ohneAlpha);
                }
                von = bis;
            }
            long oben = (long) y * hoehe;
            long unten = oben + hoehe;
            int zy = (int) (oben / h);
            while (oben < unten) {
                long grenze = Math.min(unten, (long) (zy + 1) * h);
                long anteil = grenze - oben;
                int o = zy * breite;
                for (int k = 0; k < 4; k++) {
                    long[] sk = s[k];
                    long[] zk = z[k];
                    for (int x = 0; x < breite; x++) {
                        sk[o + x] += anteil * zk[x];
                    }
                }
                oben = grenze;
                zy++;
            }
        }
        return s;
    }

    private static void punkt(long[][] z, int t, int p, int anteil, boolean ohneAlpha) {
        long a = (long) (ohneAlpha ? 255 : p >>> 24) * anteil;
        if (a != 0) {
            z[0][t] += a;
            z[1][t] += a * (p >> 16 & 0xFF);
            z[2][t] += a * (p >> 8 & 0xFF);
            z[3][t] += a * (p & 0xFF);
        }
    }
}
