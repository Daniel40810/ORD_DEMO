package com.dan.ordx.merkmal;

/**
 * Abstand zweier Farbhistogramme als Transport (Earth Mover's Distance): wie
 * viel Farbe muss wie weit verschoben werden, damit aus dem einen das andere
 * wird? Ueber die ganze Menge gemittelt, also 0 bis 100 wie der Farbabstand.
 *
 * Hat die gesuchte Verteilung weniger als 100 Prozent (etwa nur "30 Prozent
 * Blau"), ist der Rest offen: gesucht wird die guenstigste Teilmenge.
 *
 * Genaue Loesung mit ganzen Zahlen (kuerzeste Wege mit Potentialen), damit
 * jede JVM auf denselben Wert kommt.
 */
final class Farbtransport {

    private static final long WEIT = Long.MAX_VALUE / 4;

    private Farbtransport() {
    }

    /**
     * @param menge  gesuchte Mengen, zusammen hoechstens so viel wie angebot
     * @param angebot vorhandene Mengen
     * @param kosten je Paar (gesucht, vorhanden), ab 0
     * @return Summe aus Menge mal Kosten der guenstigsten Verschiebung
     */
    static long kosten(long[] menge, long[] angebot, int[][] kosten) {
        int n = menge.length;
        int m = angebot.length;
        long[] offen = menge.clone();
        long[] frei = angebot.clone();
        long[][] fluss = new long[n][m];
        long[] pz = new long[n];
        long[] ps = new long[m];
        long summe = 0;
        long[] dz = new long[n];
        long[] ds = new long[m];
        boolean[] fz = new boolean[n];
        boolean[] fs = new boolean[m];
        int[] vonSpalte = new int[n];
        int[] vonZeile = new int[m];
        while (true) {
            // Dijkstra von allen Zeilen mit offener Menge
            boolean rest = false;
            for (int i = 0; i < n; i++) {
                fz[i] = false;
                vonSpalte[i] = -1;
                dz[i] = offen[i] > 0 ? -pz[i] : WEIT;
                rest |= offen[i] > 0;
            }
            if (!rest) {
                return summe;
            }
            for (int j = 0; j < m; j++) {
                fs[j] = false;
                vonZeile[j] = -1;
                ds[j] = WEIT;
            }
            int ziel = -1;
            long zielweg = WEIT;
            while (true) {
                int b = -1;
                long d = WEIT;
                for (int i = 0; i < n; i++) {
                    if (!fz[i] && dz[i] < d) {
                        d = dz[i];
                        b = i;
                    }
                }
                for (int j = 0; j < m; j++) {
                    if (!fs[j] && ds[j] < d) {
                        d = ds[j];
                        b = n + j;
                    }
                }
                if (b < 0) {
                    break;
                }
                if (b < n) {
                    fz[b] = true;
                    for (int j = 0; j < m; j++) {
                        long x = d + kosten[b][j] + pz[b] - ps[j];
                        if (!fs[j] && x < ds[j]) {
                            ds[j] = x;
                            vonZeile[j] = b;
                        }
                    }
                } else {
                    int j = b - n;
                    fs[j] = true;
                    if (frei[j] > 0 && d + ps[j] < zielweg) {
                        zielweg = d + ps[j];
                        ziel = j;
                    }
                    for (int i = 0; i < n; i++) {
                        long x = d - kosten[i][j] + ps[j] - pz[i];
                        if (fluss[i][j] > 0 && !fz[i] && x < dz[i]) {
                            dz[i] = x;
                            vonSpalte[i] = j;
                        }
                    }
                }
            }
            for (int i = 0; i < n; i++) {
                pz[i] += dz[i] < WEIT ? dz[i] : 0;
            }
            for (int j = 0; j < m; j++) {
                ps[j] += ds[j] < WEIT ? ds[j] : 0;
            }
            // Engstelle auf dem Weg zurueck, dann verschieben
            long d = frei[ziel];
            int j = ziel;
            while (true) {
                int i = vonZeile[j];
                if (vonSpalte[i] < 0) {
                    d = Math.min(d, offen[i]);
                    break;
                }
                d = Math.min(d, fluss[i][vonSpalte[i]]);
                j = vonSpalte[i];
            }
            frei[ziel] -= d;
            j = ziel;
            while (true) {
                int i = vonZeile[j];
                fluss[i][j] += d;
                summe += d * kosten[i][j];
                if (vonSpalte[i] < 0) {
                    offen[i] -= d;
                    break;
                }
                j = vonSpalte[i];
                fluss[i][j] -= d;
                summe -= d * kosten[i][j];
            }
        }
    }
}
