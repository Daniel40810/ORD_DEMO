package com.dan.ordx.merkmal;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import com.dan.ordx.bearbeitung.Rasterbild;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;

/**
 * Berechnet die vier Merkmale von SQL/MM Still Image (ab 0.6.0) - Ersatz fuer
 * SI_AverageColor, SI_ColorHistogram, SI_PositionalColor und SI_Texture. Wie
 * Oracle gerechnet hat, ist mit der Bibliothek oraordim verschwunden; die
 * Regeln hier sind eigene, nach der Beschreibung im Handbuch (Grundlagen:
 * Plan Stufe 6, Entscheidungen 3 bis 6, doc/pruefung/stufe6a.md).
 *
 * Gemessen wird an der Stichprobe (hoechstens 100 Pixel Kante):
 * - Durchschnittsfarbe: Mittel je Kanal ueber das ganze Bild.
 * - Histogramm: 100 feste Felder im RGB-Wuerfel (4 x 5 x 5); je belegtem Feld
 *   die mittlere Farbe seiner Punkte und ihr Anteil, der groesste zuerst;
 *   zusammen genau 100 Prozent.
 * - Farbe nach Position: 3 x 3 Felder, je Feld die haeufigste Farbe (das
 *   vollste der 100 Farbfelder, davon die mittlere Farbe).
 * - Textur (nach Tamura, Mori, Yamawaki 1978, auf der Helligkeit):
 *   Grobheit, Kontrast, Gerichtetheit 0 bis 100, Richtung der Linien 0 bis
 *   unter 180 Grad, Anteil der Kantenpunkte 0 bis 100.
 *
 * Gerechnet wird ganzzahlig, wo es geht; sonst nur mit den Grundrechenarten,
 * sqrt und StrictMath (strictfp) - die Ergebnisse sind in jeder JVM gleich.
 */
public final strictfp class Merkmalsrechner {

    /** Fensterweiten der Grobheit: 2, 4, 8, 16 Punkte. */
    private static final int STUFEN = 4;
    /** Unterschied der Fenstermittel, ab dem eine Struktur zaehlt (Tausendstel Helligkeit). */
    private static final int SICHTBAR = 1000;
    /** Betrag des Gradienten, ab dem ein Punkt Kante ist (Tausendstel Helligkeit). */
    private static final int KANTE = 12000;

    private Merkmalsrechner() {
    }

    /**
     * Merkmale eines Bildes als Ergebnis fuer JSON: format, mime, bytes, breite,
     * hoehe, inhaltsformat, kompression, farbe, histogramm, positionen, textur
     * (Textform wie in Merkmale) und dauer_ms. Wirft nie; ein unlesbares Bild
     * ergibt den Befund der Werkstatt.
     */
    public static Ergebnis ergebnis(Quelle q, String name) {
        long t0 = System.nanoTime();
        Ergebnis e = new Ergebnis();
        try {
            Rasterbild r = Werkstatt.lesen(q, name);
            Merkmale m = rechnen(r);
            e.format(r.format());
            e.bytes(q.laenge());
            e.wert("breite", (long) r.breite());
            e.wert("hoehe", (long) r.hoehe());
            e.wert("inhaltsformat", r.inhalt());
            e.wert("kompression", r.kompression());
            e.wert("farbe", m.farbtext());
            e.wert("histogramm", m.histogrammtext());
            e.wert("positionen", m.positionstext());
            e.wert("textur", m.texturtext());
            e.wert("dauer_ms", (System.nanoTime() - t0) / 1000000L);
        } catch (Bearbeitungsfehler f) {
            e.befund(f.befund());
        } catch (OutOfMemoryError f) {
            e.befund(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"));
        } catch (IOException | RuntimeException f) {
            String t = f.getMessage();
            e.befund(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (t == null ? "" : ": " + t)));
        }
        return e;
    }

    /** Die vier Merkmale eines Rasters. */
    public static Merkmale rechnen(Rasterbild r) {
        Stichprobe s = new Stichprobe(r);
        Merkmale m = new Merkmale();
        m.farbe = s.mittel;
        histogramm(s, m);
        m.positionen = positionen(s);
        m.textur = textur(s);
        return m;
    }

    /** Eines der 100 Felder im RGB-Wuerfel: 4 Stufen Rot, je 5 Gruen und Blau. */
    static int feld(int rgb) {
        return ((rgb >> 16 & 0xFF) * 4 >> 8) * 25 + ((rgb >> 8 & 0xFF) * 5 >> 8) * 5 + ((rgb & 0xFF) * 5 >> 8);
    }

    /** Summen je Farbfeld (Gewicht, R, G, B) ueber einen Ausschnitt der Stichprobe. */
    private static long[][] felder(Stichprobe s, int x0, int y0, int x1, int y1) {
        long[][] f = new long[Merkmale.MAX_FARBEN][4];
        for (int y = y0; y < y1; y++) {
            for (int x = x0; x < x1; x++) {
                int i = y * s.breite + x;
                int g = s.deckung[i];
                if (g > 0) {
                    int p = s.rgb[i];
                    long[] z = f[feld(p)];
                    z[0] += g;
                    z[1] += (long) g * (p >> 16 & 0xFF);
                    z[2] += (long) g * (p >> 8 & 0xFF);
                    z[3] += (long) g * (p & 0xFF);
                }
            }
        }
        return f;
    }

    private static int mittel(long[] z) {
        int f = 0;
        for (int k = 1; k <= 3; k++) {
            f = f << 8 | (int) ((2 * z[k] + z[0]) / (2 * z[0]));
        }
        return f;
    }

    private static void histogramm(Stichprobe s, Merkmale m) {
        long[][] f = felder(s, 0, 0, s.breite, s.hoehe);
        long summe = 0;
        for (long[] z : f) {
            summe += z[0];
        }
        // Anteile in Zehntausendstel Prozent; der Rest geht an die groessten Reste, Summe genau 100 Prozent
        long[] anteil = new long[f.length];
        long[] rest = new long[f.length];
        long offen = Merkmale.GANZ;
        for (int i = 0; i < f.length; i++) {
            anteil[i] = f[i][0] * Merkmale.GANZ / summe;
            rest[i] = f[i][0] * Merkmale.GANZ % summe;
            offen -= anteil[i];
        }
        while (offen > 0) {
            int b = 0;
            for (int i = 1; i < f.length; i++) {
                if (rest[i] > rest[b]) {
                    b = i;
                }
            }
            anteil[b]++;
            rest[b] = -1;
            offen--;
        }
        int n = 0;
        for (long a : anteil) {
            n += a > 0 ? 1 : 0;
        }
        m.farben = new int[n];
        m.anteile = new int[n];
        for (int k = 0; k < n; k++) {
            int b = -1;
            for (int i = 0; i < f.length; i++) {
                if (anteil[i] > 0 && (b < 0 || anteil[i] > anteil[b])) {
                    b = i;
                }
            }
            m.farben[k] = mittel(f[b]);
            m.anteile[k] = (int) anteil[b];
            anteil[b] = 0;
        }
    }

    private static int[] positionen(Stichprobe s) {
        int[] p = new int[Merkmale.FELDER];
        for (int i = 0; i < p.length; i++) {
            int x0 = i % 3 * s.breite / 3;
            int y0 = i / 3 * s.hoehe / 3;
            long[][] f = felder(s, x0, y0, Math.max(x0 + 1, (i % 3 + 1) * s.breite / 3),
                    Math.max(y0 + 1, (i / 3 + 1) * s.hoehe / 3));
            int b = 0;
            for (int k = 1; k < f.length; k++) {
                if (f[k][0] > f[b][0]) {
                    b = k;
                }
            }
            // ganz durchsichtiges Feld: die Durchschnittsfarbe
            p[i] = f[b][0] == 0 ? s.mittel : mittel(f[b]);
        }
        return p;
    }

    // -------------------------------------------------------------- Textur

    private static int[] textur(Stichprobe s) {
        int w = s.breite;
        int h = s.hoehe;
        // Helligkeit in Tausendsteln; wo nichts deckt, die mittlere
        int grund = hell(s.mittel);
        int[] y = new int[w * h];
        for (int i = 0; i < y.length; i++) {
            y[i] = s.deckung[i] > 0 ? hell(s.rgb[i]) : grund;
        }
        int[] t = new int[Merkmale.TEXTURWERTE];
        t[Merkmale.GROBHEIT] = grobheit(y, w, h);
        t[Merkmale.KONTRAST] = kontrast(y, s.deckung);
        kanten(y, s.deckung, w, h, t);
        return t;
    }

    private static int hell(int rgb) {
        return 299 * (rgb >> 16 & 0xFF) + 587 * (rgb >> 8 & 0xFF) + 114 * (rgb & 0xFF);
    }

    /**
     * Je Punkt die groesste Fensterweite (2 bis 16), bei der sich benachbarte
     * Fenster fast am staerksten (ab 90 Prozent) unterscheiden. Mittel ueber die Punkte mit sichtbarem
     * Unterschied, 16 = 100; ein Bild ganz ohne Struktur hat 100. Glatte
     * Flaechen zaehlen nicht mit (wie viel davon da ist, sagt der Anteil der
     * Kantenpunkte).
     */
    private static int grobheit(int[] y, int w, int h) {
        long[] s = new long[(w + 1) * (h + 1)];
        for (int j = 0; j < h; j++) {
            for (int i = 0; i < w; i++) {
                s[(j + 1) * (w + 1) + i + 1] = s[j * (w + 1) + i + 1] + s[(j + 1) * (w + 1) + i]
                        - s[j * (w + 1) + i] + y[j * w + i];
            }
        }
        long summe = 0;
        long n = 0;
        long[] e = new long[STUFEN + 1];
        for (int j = 0; j < h; j++) {
            for (int i = 0; i < w; i++) {
                long bester = 0;
                int stufen = 0;
                for (int k = 1; k <= STUFEN; k++) {
                    int a = 1 << k - 1;     // halbe Fensterweite
                    if (i < 2 * a || j < 2 * a || i + 2 * a > w || j + 2 * a > h) {
                        break;
                    }
                    long quer = Math.abs(fenster(s, w, i, j - a, 2 * a) - fenster(s, w, i - 2 * a, j - a, 2 * a));
                    long hoch = Math.abs(fenster(s, w, i - a, j, 2 * a) - fenster(s, w, i - a, j - 2 * a, 2 * a));
                    // auf das groesste Fenster (16 x 16) hochgerechnet, damit ganzzahlig verglichen wird
                    e[k] = Math.max(quer, hoch) << 2 * (STUFEN - k);
                    bester = Math.max(bester, e[k]);
                    stufen = k;
                }
                if (bester >= (long) SICHTBAR << 2 * STUFEN) {
                    while (10 * e[stufen] < 9 * bester) {
                        stufen--;
                    }
                    summe += 1L << stufen;
                    n++;
                }
            }
        }
        if (n == 0) {
            return Merkmale.GANZ;
        }
        return (int) ((2 * summe * Merkmale.GANZ + n * (1L << STUFEN)) / (2 * n * (1L << STUFEN)));
    }

    /** Summe der Helligkeit im Quadrat ab (x, y) mit der Kante a. */
    private static long fenster(long[] s, int w, int x, int y, int a) {
        int z = w + 1;
        return s[(y + a) * z + x + a] - s[y * z + x + a] - s[(y + a) * z + x] + s[y * z + x];
    }

    /**
     * Kontrast nach Tamura: Standardabweichung durch die vierte Wurzel der
     * Woelbung; halb Schwarz, halb Weiss ergibt 100.
     */
    private static int kontrast(int[] y, int[] deckung) {
        double n = 0;
        double summe = 0;
        for (int i = 0; i < y.length; i++) {
            n += deckung[i];
            summe += (double) deckung[i] * y[i];
        }
        double mittel = summe / n;
        double m2 = 0;
        double m4 = 0;
        for (int i = 0; i < y.length; i++) {
            double d = (y[i] - mittel) / 1000.0;
            double q = d * d;
            m2 += deckung[i] * q;
            m4 += deckung[i] * (q * q);
        }
        m2 /= n;
        m4 /= n;
        if (m2 < 1e-6) {
            return 0;
        }
        double woelbung = m4 / (m2 * m2);
        return rund(Math.sqrt(m2) / Math.sqrt(Math.sqrt(woelbung)) / 1.275, 100);
    }

    /** Gerichtetheit, Richtung und Kantenanteil aus den Gradienten (Prewitt). */
    private static void kanten(int[] y, int[] deckung, int w, int h, int[] t) {
        double c = 0;
        double s = 0;
        long kanten = 0;
        long punkte = 0;
        for (int j = 1; j < h - 1; j++) {
            for (int i = 1; i < w - 1; i++) {
                int p = j * w + i;
                if (!gedeckt(deckung, p, w)) {
                    continue;
                }
                punkte++;
                long gx = (long) y[p - w + 1] + y[p + 1] + y[p + w + 1] - y[p - w - 1] - y[p - 1] - y[p + w - 1];
                long gy = (long) y[p + w - 1] + y[p + w] + y[p + w + 1] - y[p - w - 1] - y[p - w] - y[p - w + 1];
                if (Math.abs(gx) + Math.abs(gy) < 2L * KANTE) {
                    continue;
                }
                kanten++;
                double q = (double) (gx * gx + gy * gy);
                c += (gx * gx - gy * gy) / q;
                s += 2.0 * gx * gy / q;
            }
        }
        if (kanten == 0) {
            return;
        }
        t[Merkmale.GERICHTET] = rund(Math.sqrt(c * c + s * s) / kanten * 100.0, 100);
        // Winkel des Gradienten (y nach unten) -> Richtung der Linie (y nach oben)
        double grad = 90.0 - StrictMath.atan2(s, c) * 90.0 / 3.141592653589793;
        int r = rund(grad < 0 ? grad + 180.0 : grad, 180);
        t[Merkmale.RICHTUNG] = r >= 180 * Merkmale.EINHEIT ? r - 180 * Merkmale.EINHEIT : r;
        t[Merkmale.KANTEN] = (int) ((2 * kanten * Merkmale.GANZ + punkte) / (2 * punkte));
    }

    private static boolean gedeckt(int[] deckung, int p, int w) {
        for (int j = -w; j <= w; j += w) {
            if (deckung[p + j - 1] == 0 || deckung[p + j] == 0 || deckung[p + j + 1] == 0) {
                return false;
            }
        }
        return true;
    }

    private static int rund(double d, int hoechstens) {
        return (int) Math.min((long) hoechstens * Merkmale.EINHEIT, (long) Math.floor(d * Merkmale.EINHEIT + 0.5));
    }
}
