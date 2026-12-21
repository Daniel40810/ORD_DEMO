package com.dan.ordx.bearbeitung;

import com.dan.ordx.schreiber.Ausgabebild;
import java.util.Arrays;
import java.util.HashMap;
import java.util.Map;

/**
 * Bringt ein Rasterbild in das gewaehlte Inhaltsformat (Plan Stufe 5,
 * Entscheidung 8): Grau nach Rec. 601 mit ganzen Zahlen, Schwarzweiss und
 * Paletten mit eigenen, deterministischen Verfahren.
 *
 * Paletten: Hat das Bild hoechstens so viele Farben, wie die Palette fasst,
 * werden sie genau uebernommen (Reihenfolge des ersten Auftretens). Sonst
 * baut Median-Cut die Palette, und quantize bestimmt die Zuordnung:
 * ERRORDIFFUSION (Floyd-Steinberg, Vorgabe), ORDEREDDITHER (Bayer 8 x 8),
 * MEDIANCUT [n] (naechste Farbe ohne Streuung, Palette aus jedem n-ten Pixel).
 * Schwarzweiss: ERRORDIFFUSION, ORDEREDDITHER oder THRESHOLD n (weiss ab n).
 * Wo quantize nicht passt, wirkt es nicht (wie bei Oracle).
 */
final class Farbreduktion {

    /** Bayer-Matrix 8 x 8 (Werte 0 ... 63). */
    private static final int[] BAYER = {
        0, 32, 8, 40, 2, 34, 10, 42, 48, 16, 56, 24, 50, 18, 58, 26,
        12, 44, 4, 36, 14, 46, 6, 38, 60, 28, 52, 20, 62, 30, 54, 22,
        3, 35, 11, 43, 1, 33, 9, 41, 51, 19, 59, 27, 49, 17, 57, 25,
        15, 47, 7, 39, 13, 45, 5, 37, 63, 31, 55, 23, 61, 29, 53, 21
    };

    private Farbreduktion() {
    }

    /** Grauwert nach Rec. 601: (299 R + 587 G + 114 B) / 1000, gerundet. */
    static int grau(int p) {
        return (299 * ((p >> 16) & 0xFF) + 587 * ((p >> 8) & 0xFF) + 114 * (p & 0xFF) + 500) / 1000;
    }

    static Ausgabebild umwandeln(Rasterbild r, Inhaltsziel z, Befehl b) {
        int w = r.breite;
        int h = r.hoehe;
        int n = w * h;
        int[] q = r.argb;
        String verfahren = b.quantize == null ? "ERRORDIFFUSION" : b.quantize;
        if (z.art == Ausgabebild.MONO) {
            int[] g = new int[n];
            for (int i = 0; i < n; i++) {
                g[i] = grau(q[i]);
            }
            return new Ausgabebild(w, h, Ausgabebild.MONO, 1, schwarzweiss(g, w, h, verfahren, b.quantizeWert), null, -1);
        }
        if (z.art == Ausgabebild.GRAU || z.art == Ausgabebild.GRAUA) {
            int k = z.art == Ausgabebild.GRAU ? 1 : 2;
            byte[] p = new byte[n * k];
            for (int i = 0; i < n; i++) {
                p[i * k] = (byte) grau(q[i]);
                if (k == 2) {
                    p[i * k + 1] = (byte) (q[i] >>> 24);
                }
            }
            return new Ausgabebild(w, h, z.art, 8, p, null, -1);
        }
        if (z.art == Ausgabebild.RGB || z.art == Ausgabebild.RGBA) {
            int k = z.art == Ausgabebild.RGB ? 3 : 4;
            byte[] p = new byte[n * k];
            for (int i = 0; i < n; i++) {
                int c = q[i];
                p[i * k] = (byte) (c >> 16);
                p[i * k + 1] = (byte) (c >> 8);
                p[i * k + 2] = (byte) c;
                if (k == 4) {
                    p[i * k + 3] = (byte) (c >>> 24);
                }
            }
            return new Ausgabebild(w, h, z.art, 8, p, null, -1);
        }
        return palette(r, z, verfahren, b.quantizeWert);
    }

    // --------------------------------------------------------- Schwarzweiss

    /** Proben 0 (schwarz) oder 1 (weiss). */
    static byte[] schwarzweiss(int[] g, int w, int h, String verfahren, int wert) {
        byte[] p = new byte[w * h];
        if (verfahren.equals("THRESHOLD")) {
            for (int i = 0; i < p.length; i++) {
                p[i] = (byte) (g[i] >= wert ? 1 : 0);
            }
        } else if (verfahren.equals("ORDEREDDITHER")) {
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    int schwelle = BAYER[(y & 7) * 8 + (x & 7)] * 4 + 2;
                    p[y * w + x] = (byte) (g[y * w + x] > schwelle ? 1 : 0);
                }
            }
        } else {
            int[] f = new int[2 * (w + 2)];
            for (int y = 0; y < h; y++) {
                int a = (y & 1) * (w + 2);
                int nz = ((y + 1) & 1) * (w + 2);
                Arrays.fill(f, nz, nz + w + 2, 0);
                for (int x = 0; x < w; x++) {
                    int v = g[y * w + x] + (f[a + x + 1] >> 4);
                    int ziel = v >= 128 ? 255 : 0;
                    p[y * w + x] = (byte) (ziel == 255 ? 1 : 0);
                    int e = v - ziel;
                    f[a + x + 2] += 7 * e;
                    f[nz + x] += 3 * e;
                    f[nz + x + 1] += 5 * e;
                    f[nz + x + 2] += e;
                }
            }
        }
        return p;
    }

    // ------------------------------------------------------------ Paletten

    private static Ausgabebild palette(Rasterbild r, Inhaltsziel z, String verfahren, int wert) {
        int w = r.breite;
        int h = r.hoehe;
        int n = w * h;
        int platz = 1 << z.bits;
        // Farben, wie sie in die Palette sollen: ohne Alpha deckend, mit T transparent = 0
        int[] f = new int[n];
        boolean transparente = false;
        for (int i = 0; i < n; i++) {
            int c = r.argb[i];
            if (z.grau) {
                int g = grau(c);
                c = (c & 0xFF000000) | g << 16 | g << 8 | g;
            }
            if (z.transparenz == Inhaltsziel.KEINE) {
                c |= 0xFF000000;
            } else if (z.transparenz == Inhaltsziel.FARBE) {
                if (c >>> 24 < 128) {
                    c = 0;
                    transparente = true;
                } else {
                    c |= 0xFF000000;
                }
            }
            f[i] = c;
        }
        int frei = transparente ? platz - 1 : platz;
        int[] genau = genaue(f, frei, z.transparenz == Inhaltsziel.FARBE);
        byte[] p = new byte[n];
        int[] pal;
        if (genau != null) {
            Map<Integer, Integer> index = new HashMap<Integer, Integer>();
            for (int i = 0; i < genau.length; i++) {
                index.put(genau[i], i);
            }
            int t = genau.length;
            for (int i = 0; i < n; i++) {
                Integer k = index.get(f[i]);
                p[i] = (byte) (k == null ? t : k);
            }
            pal = transparente ? Arrays.copyOf(genau, genau.length + 1) : genau;
        } else {
            boolean mitAlpha = z.transparenz == Inhaltsziel.ALPHA;
            int[] basis;
            if (z.grau) {
                basis = graustufen(frei);
            } else {
                int rate = verfahren.equals("MEDIANCUT") && wert > 0 ? wert : 1;
                basis = medianCut(f, rate, frei, mitAlpha);
            }
            Palettensuche s = new Palettensuche(basis, mitAlpha);
            int t = basis.length;
            if (verfahren.equals("ORDEREDDITHER")) {
                geordnet(f, w, h, s, basis.length, p, t);
            } else if (verfahren.equals("MEDIANCUT")) {
                for (int i = 0; i < n; i++) {
                    p[i] = (byte) (f[i] == 0 && transparente ? t : s.naechste(f[i]));
                }
            } else {
                streuen(f, w, h, s, basis, mitAlpha, transparente, p, t);
            }
            pal = transparente ? Arrays.copyOf(basis, basis.length + 1) : basis;
        }
        return new Ausgabebild(w, h, Ausgabebild.LUT, z.bits, p, pal, transparente ? pal.length - 1 : -1);
    }

    /** Die Farben des Bildes, wenn es hoechstens platz sind (ohne die transparente); sonst null. */
    private static int[] genaue(int[] f, int platz, boolean ohneTransparente) {
        Map<Integer, Integer> gesehen = new HashMap<Integer, Integer>();
        int[] liste = new int[platz];
        int anzahl = 0;
        for (int c : f) {
            if (ohneTransparente && c == 0) {
                continue;
            }
            if (!gesehen.containsKey(c)) {
                if (anzahl == platz) {
                    return null;
                }
                gesehen.put(c, anzahl);
                liste[anzahl++] = c;
            }
        }
        return Arrays.copyOf(liste, Math.max(1, anzahl));
    }

    /** Gleichmaessig verteilte Graustufen. */
    private static int[] graustufen(int anzahl) {
        int n = Math.max(2, anzahl);
        int[] g = new int[n];
        for (int i = 0; i < n; i++) {
            int v = (i * 255 * 2 + (n - 1)) / (2 * (n - 1));
            g[i] = 0xFF000000 | v << 16 | v << 8 | v;
        }
        return g;
    }

    /**
     * Median-Cut: Kasten mit der groessten Spannweite (in einem Kanal) am
     * gewichteten Median teilen, bis es so viele Kaesten wie Farben gibt;
     * jede Farbe ist das gewichtete Mittel ihres Kastens. Ganzzahlig und
     * mit fester Sortierung, also ueberall gleich.
     */
    static int[] medianCut(int[] f, int rate, int anzahl, boolean mitAlpha) {
        int m = 0;
        int[] probe = new int[(f.length + rate - 1) / rate];
        for (int i = 0; i < f.length; i += rate) {
            if (mitAlpha || f[i] != 0) {
                probe[m++] = f[i];
            }
        }
        probe = Arrays.copyOf(probe, m);
        Arrays.sort(probe);
        int[] farbe = new int[m];
        int[] zahl = new int[m];
        int u = 0;
        for (int i = 0; i < m; i++) {
            if (u > 0 && farbe[u - 1] == probe[i]) {
                zahl[u - 1]++;
            } else {
                farbe[u] = probe[i];
                zahl[u] = 1;
                u++;
            }
        }
        if (u == 0) {
            return new int[] {0xFF000000};
        }
        Map<Integer, Integer> anzahlJeFarbe = new HashMap<Integer, Integer>();
        for (int i = 0; i < u; i++) {
            anzahlJeFarbe.put(farbe[i], zahl[i]);
        }
        int kanaele = mitAlpha ? 4 : 3;
        int[] von = new int[anzahl];
        int[] bis = new int[anzahl];
        int[] spanne = new int[anzahl];
        int[] achse = new int[anzahl];
        int kaesten = 1;
        von[0] = 0;
        bis[0] = u;
        vermessen(farbe, 0, u, kanaele, spanne, achse, 0);
        long[] schluessel = new long[u];
        while (kaesten < anzahl) {
            int best = -1;
            for (int k = 0; k < kaesten; k++) {
                if (bis[k] - von[k] >= 2 && spanne[k] > 0 && (best < 0 || spanne[k] > spanne[best])) {
                    best = k;
                }
            }
            if (best < 0) {
                break;
            }
            int bestKanal = achse[best];
            int a = von[best];
            int e = bis[best];
            for (int i = a; i < e; i++) {
                schluessel[i] = ((long) kanal(farbe[i], bestKanal) << 32) | (farbe[i] & 0xFFFFFFFFL);
            }
            Arrays.sort(schluessel, a, e);
            long summe = 0;
            for (int i = a; i < e; i++) {
                farbe[i] = (int) schluessel[i];
                zahl[i] = anzahlJeFarbe.get(farbe[i]);
                summe += zahl[i];
            }
            long lauf = 0;
            int teil = a + 1;
            for (int i = a; i < e - 1; i++) {
                lauf += zahl[i];
                teil = i + 1;
                if (2 * lauf >= summe) {
                    break;
                }
            }
            von[kaesten] = teil;
            bis[kaesten] = e;
            bis[best] = teil;
            vermessen(farbe, a, teil, kanaele, spanne, achse, best);
            vermessen(farbe, teil, e, kanaele, spanne, achse, kaesten);
            kaesten++;
        }
        int[] pal = new int[kaesten];
        for (int k = 0; k < kaesten; k++) {
            long s = 0;
            long[] t = new long[4];
            for (int i = von[k]; i < bis[k]; i++) {
                s += zahl[i];
                for (int c = 0; c < 4; c++) {
                    t[c] += (long) zahl[i] * kanal(farbe[i], c);
                }
            }
            int al = mitAlpha ? (int) ((t[3] + s / 2) / s) : 255;
            pal[k] = al << 24 | (int) ((t[0] + s / 2) / s) << 16 | (int) ((t[1] + s / 2) / s) << 8
                    | (int) ((t[2] + s / 2) / s);
        }
        return pal;
    }

    /** Groesste Spannweite eines Kastens und ihr Kanal (bei Gleichstand der erste). */
    private static void vermessen(int[] farbe, int a, int e, int kanaele, int[] spanne, int[] achse, int k) {
        int best = -1;
        int bestKanal = 0;
        for (int c = 0; c < kanaele; c++) {
            int lo = 255;
            int hi = 0;
            for (int i = a; i < e; i++) {
                int v = kanal(farbe[i], c);
                if (v < lo) {
                    lo = v;
                }
                if (v > hi) {
                    hi = v;
                }
            }
            if (hi - lo > best) {
                best = hi - lo;
                bestKanal = c;
            }
        }
        spanne[k] = Math.max(0, best);
        achse[k] = bestKanal;
    }

    /** Kanal 0 = Rot, 1 = Gruen, 2 = Blau, 3 = Alpha. */
    static int kanal(int c, int k) {
        return k == 3 ? c >>> 24 : (c >> (16 - 8 * k)) & 0xFF;
    }

    /** Floyd-Steinberg; Fehler in 1/16, zwei Zeilen Puffer je Kanal. */
    private static void streuen(int[] f, int w, int h, Palettensuche s, int[] pal, boolean mitAlpha,
                                boolean transparente, byte[] p, int t) {
        int k = mitAlpha ? 4 : 3;
        int breite = (w + 2) * k;
        int[] fe = new int[2 * breite];
        int[] v = new int[4];
        for (int y = 0; y < h; y++) {
            int a = (y & 1) * breite;
            int nz = ((y + 1) & 1) * breite;
            Arrays.fill(fe, nz, nz + breite, 0);
            for (int x = 0; x < w; x++) {
                int c = f[y * w + x];
                if (transparente && c == 0) {
                    p[y * w + x] = (byte) t;
                    continue;
                }
                for (int i = 0; i < k; i++) {
                    v[i] = Math.max(0, Math.min(255, kanal(c, i) + (fe[a + (x + 1) * k + i] >> 4)));
                }
                int gesucht = (mitAlpha ? v[3] : 255) << 24 | v[0] << 16 | v[1] << 8 | v[2];
                int idx = s.naechste(gesucht);
                p[y * w + x] = (byte) idx;
                int g = pal[idx];
                for (int i = 0; i < k; i++) {
                    int e = v[i] - kanal(g, i);
                    fe[a + (x + 2) * k + i] += 7 * e;
                    fe[nz + x * k + i] += 3 * e;
                    fe[nz + (x + 1) * k + i] += 5 * e;
                    fe[nz + (x + 2) * k + i] += e;
                }
            }
        }
    }

    /** Geordnete Streuung: Bayer-Schwelle als Versatz je Kanal, dann naechste Farbe. */
    private static void geordnet(int[] f, int w, int h, Palettensuche s, int anzahl, byte[] p, int t) {
        int spanne = anzahl >= 128 ? 32 : anzahl >= 16 ? 64 : 128;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int c = f[y * w + x];
                if (c == 0 && s.mitTransparenz(t)) {
                    p[y * w + x] = (byte) t;
                    continue;
                }
                int d = (BAYER[(y & 7) * 8 + (x & 7)] * 2 - 63) * spanne / 128;
                int r = Math.max(0, Math.min(255, ((c >> 16) & 0xFF) + d));
                int g = Math.max(0, Math.min(255, ((c >> 8) & 0xFF) + d));
                int b = Math.max(0, Math.min(255, (c & 0xFF) + d));
                p[y * w + x] = (byte) s.naechste((c & 0xFF000000) | r << 16 | g << 8 | b);
            }
        }
    }

    /**
     * Naechste Palettenfarbe (kleinster quadratischer Abstand, bei Gleichstand
     * die zuerst gefundene). Die Palette ist nach Gruen sortiert; gesucht wird
     * von der passenden Stelle nach beiden Seiten, bis der Abstand im Gruen
     * allein groesser ist als der beste.
     */
    static final class Palettensuche {
        private final int[] gruen;
        private final int[] farbe;
        private final int[] index;
        private final boolean mitAlpha;
        private final int laenge;

        Palettensuche(int[] pal, boolean mitAlpha) {
            this.mitAlpha = mitAlpha;
            this.laenge = pal.length;
            long[] s = new long[pal.length];
            for (int i = 0; i < pal.length; i++) {
                s[i] = ((long) ((pal[i] >> 8) & 0xFF) << 40) | ((long) i << 32) | (pal[i] & 0xFFFFFFFFL);
            }
            Arrays.sort(s);
            gruen = new int[pal.length];
            farbe = new int[pal.length];
            index = new int[pal.length];
            for (int i = 0; i < s.length; i++) {
                gruen[i] = (int) (s[i] >>> 40);
                index[i] = (int) ((s[i] >>> 32) & 0xFF);
                farbe[i] = (int) s[i];
            }
        }

        /** Gibt es einen Index fuer die transparente Farbe (hinter der Palette)? */
        boolean mitTransparenz(int t) {
            return t >= laenge;
        }

        int naechste(int c) {
            int g = (c >> 8) & 0xFF;
            int lo = 0;
            int hi = gruen.length;
            while (lo < hi) {
                int m = (lo + hi) >>> 1;
                if (gruen[m] < g) {
                    lo = m + 1;
                } else {
                    hi = m;
                }
            }
            int best = -1;
            long bestD = Long.MAX_VALUE;
            int i = lo;
            int j = lo - 1;
            while (i < gruen.length || j >= 0) {
                if (i < gruen.length) {
                    long dg = gruen[i] - g;
                    if (dg * dg > bestD) {
                        i = gruen.length;
                    } else {
                        long d = abstand(farbe[i], c);
                        if (d < bestD || d == bestD && index[i] < best) {
                            bestD = d;
                            best = index[i];
                        }
                        i++;
                    }
                }
                if (j >= 0) {
                    long dg = g - gruen[j];
                    if (dg * dg > bestD) {
                        j = -1;
                    } else {
                        long d = abstand(farbe[j], c);
                        if (d < bestD || d == bestD && index[j] < best) {
                            bestD = d;
                            best = index[j];
                        }
                        j--;
                    }
                }
            }
            return best;
        }

        private long abstand(int a, int b) {
            long dr = ((a >> 16) & 0xFF) - ((b >> 16) & 0xFF);
            long dg = ((a >> 8) & 0xFF) - ((b >> 8) & 0xFF);
            long db = (a & 0xFF) - (b & 0xFF);
            long d = dr * dr + dg * dg + db * db;
            if (mitAlpha) {
                long da = (a >>> 24) - (b >>> 24);
                d += da * da;
            }
            return d;
        }
    }
}
