package com.dan.ordx.bearbeitung;

import com.dan.ordx.Meldung;

/**
 * Die Bildoperationen der Werkstatt (Plan Stufe 5, Entscheidungen 2 und 5):
 * Ausschnitt, Skalierung, Drehung, Spiegeln, Gamma, Kontrast, Schaerfen und
 * Fuellfarbe fuer Transparenz. Eigener Code ohne Graphics2D: Ganzzahlen,
 * Grundrechenarten und StrictMath geben in der OJVM (Java 8) und ausserhalb
 * (Java 21) dieselben Pixel (Inventar 5a: gleiche Pruefwerte).
 *
 * Farben werden mit Alpha gewichtet gemittelt (vormultipliziert), damit
 * transparente Pixel keine Farbsaeume hinterlassen.
 */
final class Bildoperationen {

    private Bildoperationen() {
    }

    static void grenze(long w, long h, String was) throws Bearbeitungsfehler {
        if (w * h > Rasterbild.MAX_PIXEL) {
            throw new Bearbeitungsfehler(Meldung.ZU_GROSS, was + " ergaebe " + w + " x " + h + " Pixel (hoechstens "
                    + Rasterbild.MAX_PIXEL + ")");
        }
    }

    // ---------------------------------------------------------------- cut

    static Rasterbild ausschnitt(Rasterbild r, int x0, int y0, int w, int h) throws Bearbeitungsfehler {
        if ((long) x0 + w > r.breite || (long) y0 + h > r.hoehe) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "cut", x0 + " " + y0 + " " + w + " " + h
                    + " (das Fenster liegt nicht im Bild mit " + r.breite + " x " + r.hoehe + " Pixeln)");
        }
        int[] z = new int[w * h];
        for (int y = 0; y < h; y++) {
            System.arraycopy(r.argb, (y0 + y) * r.breite + x0, z, y * w, w);
        }
        return r.mit(w, h, z);
    }

    // ---------------------------------------------------------- Skalierung

    /** Groesse nach scale, xScale/yScale, fixedScale oder maxScale; mindestens 1 x 1. */
    static int[] zielgroesse(Befehl b, int w, int h) {
        long zw = w;
        long zh = h;
        if (b.scale > 0) {
            zw = runde(w * b.scale);
            zh = runde(h * b.scale);
        } else if (b.xScale > 0 || b.yScale > 0) {
            zw = b.xScale > 0 ? runde(w * b.xScale) : w;
            zh = b.yScale > 0 ? runde(h * b.yScale) : h;
        } else if (b.fixedScale != null) {
            zw = b.fixedScale[0];
            zh = b.fixedScale[1];
        } else if (b.maxScale != null) {
            long mw = b.maxScale[0];
            long mh = b.maxScale[1];
            // Seitenverhaeltnis bleibt; eine Seite erreicht ihre Grenze
            if (w * mh >= h * mw) {
                zw = mw;
                zh = (h * mw * 2 + w) / (2L * w);
            } else {
                zh = mh;
                zw = (w * mh * 2 + h) / (2L * h);
            }
        }
        return new int[] {(int) Math.max(1, Math.min(Integer.MAX_VALUE, zw)),
            (int) Math.max(1, Math.min(Integer.MAX_VALUE, zh))};
    }

    private static long runde(double d) {
        return (long) Math.floor(d + 0.5);
    }

    /**
     * Skaliert nach der Regel von Oracle: Abtasten (naechster Pixel) bei der
     * Qualitaet MAXCOMPRATIO oder HIGHCOMP und beim Vergroessern in beiden
     * Richtungen (bei xScale/yScale nur nach der Qualitaet), sonst Mitteln
     * ueber die ueberdeckte Flaeche.
     */
    static Rasterbild skalieren(Rasterbild r, Befehl b) throws Bearbeitungsfehler {
        int[] g = zielgroesse(b, r.breite, r.hoehe);
        int zw = g[0];
        int zh = g[1];
        if (zw == r.breite && zh == r.hoehe) {
            return r;
        }
        grenze(zw, zh, "die Skalierung");
        boolean abtasten = b.grobeQualitaet();
        if (!abtasten && b.xScale <= 0 && b.yScale <= 0) {
            abtasten = zw >= r.breite && zh >= r.hoehe;
        }
        return r.mit(zw, zh, abtasten ? abtasten(r, zw, zh) : mitteln(r, zw, zh));
    }

    static int[] abtasten(Rasterbild r, int zw, int zh) {
        int w = r.breite;
        int h = r.hoehe;
        int[] sx = new int[zw];
        for (int x = 0; x < zw; x++) {
            sx[x] = (int) (((2L * x + 1) * w) / (2L * zw));
        }
        int[] z = new int[zw * zh];
        for (int y = 0; y < zh; y++) {
            int sy = (int) (((2L * y + 1) * h) / (2L * zh));
            zeileAbtasten(r.argb, sy * w, sx, z, y * zw);
        }
        return z;
    }

    private static void zeileAbtasten(int[] q, int basis, int[] sx, int[] z, int ziel) {
        for (int x = 0; x < sx.length; x++) {
            z[ziel + x] = q[basis + sx[x]];
        }
    }

    /**
     * Flaechenmittel: Zielpixel x deckt [x*w, (x+1)*w) in Einheiten von 1/zw
     * Quellpixel ab; jeder Quellpixel zaehlt mit der ueberdeckten Flaeche.
     * Erst die Spalten (je Quellzeile), dann die Zeilen - beides mit ganzen
     * Zahlen, vormultipliziert mit Alpha.
     */
    static int[] mitteln(Rasterbild r, int zw, int zh) {
        int w = r.breite;
        int h = r.hoehe;
        // Gewichte je Zielspalte: erste Quellspalte, Anzahl, Gewichte (Summe = w)
        int[][] sp = gewichte(w, zw);
        int[][] ze = gewichte(h, zh);
        // vormultipliziert, je Kanal ein long-Feld fuer eine Zwischenzeile
        long[] zwischenA = new long[zw * h];
        long[] zwischenR = new long[zw * h];
        long[] zwischenG = new long[zw * h];
        long[] zwischenB = new long[zw * h];
        for (int y = 0; y < h; y++) {
            spalten(r.argb, y * w, sp, zw, zwischenA, zwischenR, zwischenG, zwischenB, y * zw);
        }
        int[] z = new int[zw * zh];
        long nenner = (long) w * h;
        for (int y = 0; y < zh; y++) {
            zeilen(ze[y], zw, zwischenA, zwischenR, zwischenG, zwischenB, nenner, z, y * zw);
        }
        return z;
    }

    /** Je Zielposition: [erste Quellposition, Gewichte...]; Gewichte summieren sich zu n. */
    static int[][] gewichte(int n, int zn) {
        int[][] g = new int[zn][];
        for (int i = 0; i < zn; i++) {
            long a = (long) i * n;
            long e = a + n;
            int erste = (int) (a / zn);
            int letzte = (int) ((e - 1) / zn);
            int[] t = new int[letzte - erste + 2];
            t[0] = erste;
            for (int s = erste; s <= letzte; s++) {
                long von = Math.max(a, (long) s * zn);
                long bis = Math.min(e, (long) (s + 1) * zn);
                t[s - erste + 1] = (int) (bis - von);
            }
            g[i] = t;
        }
        return g;
    }

    private static void spalten(int[] q, int basis, int[][] sp, int zw, long[] za, long[] zr, long[] zg, long[] zb,
                                int ziel) {
        for (int x = 0; x < zw; x++) {
            int[] t = sp[x];
            long a = 0;
            long rr = 0;
            long gg = 0;
            long bb = 0;
            for (int i = 1; i < t.length; i++) {
                int p = q[basis + t[0] + i - 1];
                long f = t[i];
                long al = (p >>> 24) * f;
                a += al;
                rr += al * ((p >> 16) & 0xFF);
                gg += al * ((p >> 8) & 0xFF);
                bb += al * (p & 0xFF);
            }
            za[ziel + x] = a;
            zr[ziel + x] = rr;
            zg[ziel + x] = gg;
            zb[ziel + x] = bb;
        }
    }

    private static void zeilen(int[] t, int zw, long[] za, long[] zr, long[] zg, long[] zb, long nenner, int[] z,
                               int ziel) {
        for (int x = 0; x < zw; x++) {
            long a = 0;
            long rr = 0;
            long gg = 0;
            long bb = 0;
            for (int i = 1; i < t.length; i++) {
                int k = (t[0] + i - 1) * zw + x;
                long f = t[i];
                a += za[k] * f;
                rr += zr[k] * f;
                gg += zg[k] * f;
                bb += zb[k] * f;
            }
            int al = (int) ((a + nenner / 2) / nenner);
            int r = a == 0 ? 0 : (int) ((rr + a / 2) / a);
            int g = a == 0 ? 0 : (int) ((gg + a / 2) / a);
            int b = a == 0 ? 0 : (int) ((bb + a / 2) / a);
            z[ziel + x] = al << 24 | r << 16 | g << 8 | b;
        }
    }

    // ------------------------------------------------------------ Drehung

    /**
     * Dreht um den Winkel (positiv im Uhrzeigersinn). 90, 180 und 270 Grad
     * kopieren die Pixel um; andere Winkel rechnen bilinear mit Festkomma
     * (16 Bit Nachkomma, Sinus und Kosinus aus StrictMath). Das Ergebnis
     * umschliesst das gedrehte Bild; was frei bleibt, ist schwarz (wie Oracle).
     */
    static Rasterbild drehen(Rasterbild r, double winkel) throws Bearbeitungsfehler {
        double a = winkel % 360.0;
        if (a < 0) {
            a += 360.0;
        }
        int w = r.breite;
        int h = r.hoehe;
        if (a == 0) {
            return r;
        }
        if (a == 90 || a == 270) {
            int[] z = new int[w * h];
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    int zx = a == 90 ? h - 1 - y : y;
                    int zy = a == 90 ? x : w - 1 - x;
                    z[zy * h + zx] = r.argb[y * w + x];
                }
            }
            return r.mit(h, w, z);
        }
        if (a == 180) {
            int n = w * h;
            int[] z = new int[n];
            for (int i = 0; i < n; i++) {
                z[i] = r.argb[n - 1 - i];
            }
            return r.mit(w, h, z);
        }
        double bogen = StrictMath.toRadians(a);
        long cos = Math.round(StrictMath.cos(bogen) * 65536.0);
        long sin = Math.round(StrictMath.sin(bogen) * 65536.0);
        // Groesse aus den gedrehten Ecken (Festkomma, aufgerundet)
        long zw2 = Math.abs(w * cos) + Math.abs(h * sin);
        long zh2 = Math.abs(w * sin) + Math.abs(h * cos);
        int zw = (int) Math.max(1, (zw2 + 65535 - 64) >> 16);
        int zh = (int) Math.max(1, (zh2 + 65535 - 64) >> 16);
        grenze(zw, zh, "die Drehung");
        int[] z = new int[zw * zh];
        for (int y = 0; y < zh; y++) {
            zeileDrehen(r.argb, w, h, z, y, zw, zh, cos, sin);
        }
        return r.mit(zw, zh, z);
    }

    /**
     * Eine Zielzeile: Zielpixel (x, y) kommt von der Quellstelle
     * cos*dx + sin*dy, -sin*dx + cos*dy um die Mitte (in halben Pixeln).
     */
    private static void zeileDrehen(int[] q, int w, int h, int[] z, int y, int zw, int zh, long cos, long sin) {
        long dy = 2L * y + 1 - zh;
        for (int x = 0; x < zw; x++) {
            long dx = 2L * x + 1 - zw;
            // Quellkoordinate in 1/65536 Pixel, Pixelmitte bei ganzen Zahlen
            long sx = (cos * dx + sin * dy + (long) (w - 1) * 65536) >> 1;
            long sy = (-sin * dx + cos * dy + (long) (h - 1) * 65536) >> 1;
            int ix = (int) (sx >> 16);
            int iy = (int) (sy >> 16);
            if (ix < -1 || iy < -1 || ix >= w || iy >= h) {
                z[y * zw + x] = 0xFF000000;
                continue;
            }
            int fx = (int) ((sx & 0xFFFF) >> 8);
            int fy = (int) ((sy & 0xFFFF) >> 8);
            int p00 = pixel(q, w, h, ix, iy);
            int p10 = pixel(q, w, h, ix + 1, iy);
            int p01 = pixel(q, w, h, ix, iy + 1);
            int p11 = pixel(q, w, h, ix + 1, iy + 1);
            z[y * zw + x] = bilinear(p00, p10, p01, p11, fx, fy);
        }
    }

    /** Pixel oder Schwarz ausserhalb des Bildes. */
    private static int pixel(int[] q, int w, int h, int x, int y) {
        return x < 0 || y < 0 || x >= w || y >= h ? 0xFF000000 : q[y * w + x];
    }

    /** Bilinear mit Gewichten 0 ... 256, vormultipliziert mit Alpha. */
    static int bilinear(int p00, int p10, int p01, int p11, int fx, int fy) {
        int w00 = (256 - fx) * (256 - fy);
        int w10 = fx * (256 - fy);
        int w01 = (256 - fx) * fy;
        int w11 = fx * fy;
        long a00 = (long) (p00 >>> 24) * w00;
        long a10 = (long) (p10 >>> 24) * w10;
        long a01 = (long) (p01 >>> 24) * w01;
        long a11 = (long) (p11 >>> 24) * w11;
        long a = a00 + a10 + a01 + a11;
        if (a == 0) {
            return 0;
        }
        int al = (int) ((a + 32768) >> 16);
        int v = al << 24;
        for (int s = 16; s >= 0; s -= 8) {
            long c = a00 * ((p00 >> s) & 0xFF) + a10 * ((p10 >> s) & 0xFF) + a01 * ((p01 >> s) & 0xFF)
                    + a11 * ((p11 >> s) & 0xFF);
            v |= (int) ((c + a / 2) / a) << s;
        }
        return v;
    }

    // --------------------------------------------------- Spiegeln, Kippen

    /** mirror: Spalten von links nach rechts vertauscht. */
    static Rasterbild spiegeln(Rasterbild r) {
        int w = r.breite;
        int[] z = new int[r.argb.length];
        for (int y = 0; y < r.hoehe; y++) {
            int b = y * w;
            for (int x = 0; x < w; x++) {
                z[b + x] = r.argb[b + w - 1 - x];
            }
        }
        return r.mit(w, r.hoehe, z);
    }

    /** flip: Zeilen von oben nach unten vertauscht. */
    static Rasterbild kippen(Rasterbild r) {
        int w = r.breite;
        int h = r.hoehe;
        int[] z = new int[r.argb.length];
        for (int y = 0; y < h; y++) {
            System.arraycopy(r.argb, (h - 1 - y) * w, z, y * w, w);
        }
        return r.mit(w, h, z);
    }

    // ------------------------------------------------- Tonwerte (Tabellen)

    /** gamma = g [g g]: aus = 255 * (ein/255)^(1/g); g ueber 1 hellt auf. */
    static Rasterbild gamma(Rasterbild r, double[] g) {
        int[][] t = new int[3][256];
        for (int k = 0; k < 3; k++) {
            double gk = g[g.length == 3 ? k : 0];
            for (int v = 0; v < 256; v++) {
                t[k][v] = (int) Math.floor(255.0 * StrictMath.pow(v / 255.0, 1.0 / gk) + 0.5);
            }
        }
        return tabellen(r, t);
    }

    /**
     * contrast: Prozent (der mittlere Teil des Eingabebereichs wird auf 0 ...
     * 255 gestreckt, der Rest wird schwarz bzw. weiss) oder Grenzen (unten,
     * oben) je Kanal.
     */
    static Rasterbild kontrast(Rasterbild r, double[] prozent, int[] grenzen) {
        int[][] t = new int[3][256];
        for (int k = 0; k < 3; k++) {
            double unten;
            double oben;
            if (prozent != null) {
                double p = prozent[prozent.length == 3 ? k : 0];
                unten = 127.5 - 127.5 * p / 100.0;
                oben = 127.5 + 127.5 * p / 100.0;
            } else {
                int i = grenzen.length == 6 ? 2 * k : 0;
                unten = grenzen[i];
                oben = grenzen[i + 1];
            }
            for (int v = 0; v < 256; v++) {
                double x = (v - unten) * 255.0 / (oben - unten);
                t[k][v] = (int) Math.max(0, Math.min(255, Math.floor(x + 0.5)));
            }
        }
        return tabellen(r, t);
    }

    private static Rasterbild tabellen(Rasterbild r, int[][] t) {
        int[] z = new int[r.argb.length];
        for (int i = 0; i < z.length; i++) {
            int p = r.argb[i];
            z[i] = (p & 0xFF000000) | t[0][(p >> 16) & 0xFF] << 16 | t[1][(p >> 8) & 0xFF] << 8 | t[2][p & 0xFF];
        }
        return r.mit(r.breite, r.hoehe, z);
    }

    // ------------------------------------------------------------ Schaerfen

    /**
     * sharpen = kern verstaerkung: aus = c + verstaerkung * d mit
     * 0 (Mittelwert) d = c - Mittel der 3x3-Umgebung,
     * 1 (Laplace) d = (4c - Summe der 4 Nachbarn) / 2,
     * 2 (erweitert) d = (8c - Summe der 8 Nachbarn) / 2.
     * Am Rand zaehlt der naechste Pixel im Bild; Alpha bleibt.
     */
    static Rasterbild schaerfen(Rasterbild r, int kern, double verstaerkung) {
        int w = r.breite;
        int h = r.hoehe;
        int[] z = new int[r.argb.length];
        long g = Math.round(verstaerkung * 1024.0);
        for (int y = 0; y < h; y++) {
            zeileSchaerfen(r.argb, w, h, y, kern, g, z);
        }
        return r.mit(w, h, z);
    }

    private static void zeileSchaerfen(int[] q, int w, int h, int y, int kern, long g, int[] z) {
        int yo = Math.max(0, y - 1);
        int yu = Math.min(h - 1, y + 1);
        for (int x = 0; x < w; x++) {
            int xl = Math.max(0, x - 1);
            int xr = Math.min(w - 1, x + 1);
            int c = q[y * w + x];
            int v = c & 0xFF000000;
            for (int s = 16; s >= 0; s -= 8) {
                int m = (c >> s) & 0xFF;
                int n4 = ((q[yo * w + x] >> s) & 0xFF) + ((q[yu * w + x] >> s) & 0xFF)
                        + ((q[y * w + xl] >> s) & 0xFF) + ((q[y * w + xr] >> s) & 0xFF);
                long d18;   // Detail in 1/18
                if (kern == 1) {
                    d18 = 9L * (4 * m - n4);
                } else {
                    int ecken = ((q[yo * w + xl] >> s) & 0xFF) + ((q[yo * w + xr] >> s) & 0xFF)
                            + ((q[yu * w + xl] >> s) & 0xFF) + ((q[yu * w + xr] >> s) & 0xFF);
                    int n8 = n4 + ecken;
                    d18 = kern == 0 ? 2L * (8 * m - n8) : 9L * (8 * m - n8);
                }
                long neu = (long) m * 18 * 1024 + d18 * g;
                long e = Math.floorDiv(neu + 9 * 1024, 18 * 1024);
                v |= (int) Math.max(0, Math.min(255, e)) << s;
            }
            z[y * w + x] = v;
        }
    }

    // ---------------------------------------------------------------- Grau

    /** Grau nach Rec. 601 (wie Farbreduktion.grau), Alpha bleibt. */
    static Rasterbild grau(Rasterbild r) {
        int[] z = new int[r.argb.length];
        for (int i = 0; i < z.length; i++) {
            int p = r.argb[i];
            int g = Farbreduktion.grau(p);
            z[i] = (p & 0xFF000000) | g << 16 | g << 8 | g;
        }
        return r.mit(r.breite, r.hoehe, z);
    }

    // --------------------------------------------------------- Fuellfarbe

    /** transparencyFillColor: transparente Bereiche auf die Farbe legen; das Ergebnis ist deckend. */
    static Rasterbild fuellen(Rasterbild r, int farbe) {
        int[] z = new int[r.argb.length];
        int fr = (farbe >> 16) & 0xFF;
        int fg = (farbe >> 8) & 0xFF;
        int fb = farbe & 0xFF;
        for (int i = 0; i < z.length; i++) {
            int p = r.argb[i];
            int a = p >>> 24;
            int rr = (((p >> 16) & 0xFF) * a + fr * (255 - a) + 127) / 255;
            int gg = (((p >> 8) & 0xFF) * a + fg * (255 - a) + 127) / 255;
            int bb = ((p & 0xFF) * a + fb * (255 - a) + 127) / 255;
            z[i] = 0xFF000000 | rr << 16 | gg << 8 | bb;
        }
        return r.mit(r.breite, r.hoehe, z);
    }
}
