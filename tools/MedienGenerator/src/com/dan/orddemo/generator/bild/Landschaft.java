package com.dan.orddemo.generator.bild;

import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.LinearGradientPaint;
import java.awt.RadialGradientPaint;
import java.awt.geom.Area;
import java.awt.geom.Ellipse2D;
import java.awt.geom.GeneralPath;
import java.awt.geom.Line2D;
import java.awt.geom.Point2D;
import java.awt.geom.QuadCurve2D;
import java.awt.geom.Rectangle2D;
import java.util.Random;

import com.dan.orddemo.generator.Wetter;

import static com.dan.orddemo.generator.bild.Stimmung.alpha;
import static com.dan.orddemo.generator.bild.Stimmung.mische;
import static com.dan.orddemo.generator.bild.Stimmung.rgb;

/**
 * Grosse Flaechen einer Szene: Himmel, Sterne, Sonne und Mond, Wolken,
 * Regenbogen, Meer mit Wellen und Lichtbahn, Nebel, Regen, Blitz, Vignette.
 */
final class Landschaft {

    private Landschaft() {
    }

    // ----------------------------------------------------------------- Himmel

    static void himmel(Graphics2D g, Stimmung st, int w, int horizont) {
        int h = Math.max(horizont, 2);
        g.setPaint(new LinearGradientPaint(0, 0, 0, h,
            new float[] {0f, 0.62f, 1f},
            new Color[] {st.himmelOben, st.himmelMitte, st.himmelHorizont}));
        g.fill(new Rectangle2D.Double(0, 0, w, horizont + 1));
    }

    static void sterne(Graphics2D g, Random r, int w, int horizont, double s, double dichte) {
        int anzahl = (int) (w * horizont / 1400.0 * dichte);
        for (int i = 0; i < anzahl; i++) {
            double x = r.nextDouble() * w;
            double y = Math.pow(r.nextDouble(), 1.4) * horizont * 0.92;
            double groesse = (0.5 + r.nextDouble() * r.nextDouble() * 1.8) * Math.max(0.6, s);
            int a = 90 + r.nextInt(165);
            g.setColor(new Color(235, 240, 255, a));
            g.fill(new Ellipse2D.Double(x - groesse / 2, y - groesse / 2, groesse, groesse));
        }
    }

    /** Milchstrasse als schraeges Band aus schwachen Punkten. */
    static void milchstrasse(Graphics2D g, Random r, int w, int horizont, double s) {
        int anzahl = (int) (w * horizont / 90.0);
        for (int i = 0; i < anzahl; i++) {
            double t = r.nextDouble();
            double x = t * w;
            double mitte = horizont * (0.85 - 0.7 * t);
            double y = mitte + r.nextGaussian() * horizont * 0.07;
            if (y < 0 || y > horizont) {
                continue;
            }
            double d = (0.4 + r.nextDouble()) * Math.max(0.6, s);
            g.setColor(new Color(220, 225, 255, 18 + r.nextInt(40)));
            g.fill(new Ellipse2D.Double(x, y, d, d));
        }
    }

    /** Sonne bzw. Mond mit Lichthof. */
    static void gestirn(Graphics2D g, Stimmung st, double x, double y, double radius) {
        if (!st.gestirnSichtbar()) {
            return;
        }
        boolean nebel = st.wetter == Wetter.NEBEL;
        boolean wolkig = st.wetter == Wetter.BEWOELKT;
        int hofAlpha = nebel ? 70 : (wolkig ? 90 : 140);
        float hof = (float) (radius * (st.istNacht() ? 5 : 7));
        g.setPaint(new RadialGradientPaint(new Point2D.Double(x, y), hof,
            new float[] {0f, 0.25f, 1f},
            new Color[] {alpha(st.gestirn, hofAlpha), alpha(st.gestirn, hofAlpha / 3), alpha(st.gestirn, 0)}));
        g.fill(new Ellipse2D.Double(x - hof, y - hof, 2 * hof, 2 * hof));

        int scheibe = nebel ? 150 : 245;
        g.setColor(alpha(st.gestirn, scheibe));
        g.fill(new Ellipse2D.Double(x - radius, y - radius, 2 * radius, 2 * radius));

        if (st.istNacht()) {
            // Mondmeere
            g.setColor(new Color(150, 160, 180, nebel ? 30 : 60));
            g.fill(new Ellipse2D.Double(x - radius * 0.45, y - radius * 0.35, radius * 0.5, radius * 0.4));
            g.fill(new Ellipse2D.Double(x + radius * 0.05, y - radius * 0.05, radius * 0.45, radius * 0.5));
            g.fill(new Ellipse2D.Double(x - radius * 0.25, y + radius * 0.3, radius * 0.3, radius * 0.25));
        }
    }

    // ----------------------------------------------------------------- Wolken

    /** Haufenwolke aus ueberlagerten Ellipsen mit flacher Unterseite. */
    static void wolke(Graphics2D g, Stimmung st, Random r, double cx, double cy,
                      double breite, int deckkraft) {
        Area a = new Area();
        int teile = 6 + r.nextInt(5);
        double hoehe = breite * (0.32 + r.nextDouble() * 0.12);
        for (int i = 0; i < teile; i++) {
            double t = (double) i / (teile - 1);
            double ex = cx - breite / 2 + t * breite;
            double rad = breite * (0.13 + 0.16 * Math.sin(Math.PI * t) + r.nextDouble() * 0.07);
            double ey = cy - rad * (0.6 + 0.6 * Math.sin(Math.PI * t)) + r.nextGaussian() * rad * 0.1;
            a.add(new Area(new Ellipse2D.Double(ex - rad, ey - rad * 0.5, 2 * rad, rad * 1.6)));
        }
        a.subtract(new Area(new Rectangle2D.Double(cx - breite, cy + hoehe * 0.12, breite * 2, breite)));
        Rectangle2D rahmen = a.getBounds2D();
        g.setPaint(new GradientPaint(0, (float) rahmen.getMinY(), alpha(st.wolkeHell, deckkraft),
                                     0, (float) rahmen.getMaxY(), alpha(st.wolkeSchatten, deckkraft)));
        g.fill(a);
    }

    /** Wolkendecke je nach Wetter; KLAR = hoechstens zwei kleine Wolken. */
    static void wolken(Graphics2D g, Stimmung st, Random r, int w, int horizont, double s) {
        switch (st.wetter) {
            case KLAR: {
                if (st.istNacht()) {
                    return;
                }
                int n = r.nextInt(3);
                for (int i = 0; i < n; i++) {
                    wolke(g, st, r, w * (0.15 + 0.7 * r.nextDouble()), horizont * (0.25 + 0.4 * r.nextDouble()),
                          w * (0.10 + 0.08 * r.nextDouble()), 200);
                }
                break;
            }
            case BEWOELKT: {
                int n = 6 + r.nextInt(4);
                for (int i = 0; i < n; i++) {
                    double tiefe = (double) i / n;
                    double y = horizont * (0.15 + 0.75 * tiefe);
                    double b = w * (0.28 - 0.17 * tiefe) * (0.8 + 0.4 * r.nextDouble());
                    wolke(g, st, r, w * r.nextDouble(), y, b, 235);
                }
                break;
            }
            case STURM: {
                // geschlossene Decke mit dunklen Ballen
                g.setPaint(new GradientPaint(0, 0, alpha(st.wolkeSchatten, 235),
                                             0, (float) (horizont * 0.8), alpha(st.wolkeHell, 120)));
                g.fill(new Rectangle2D.Double(0, 0, w, horizont * 0.8));
                int n = 10 + r.nextInt(6);
                for (int i = 0; i < n; i++) {
                    double tiefe = (double) i / n;
                    wolke(g, st, r, w * r.nextDouble(), horizont * (0.1 + 0.6 * tiefe),
                          w * (0.35 - 0.2 * tiefe), 210);
                }
                break;
            }
            default:
                break; // Nebel: keine Wolkenformen
        }
    }

    /** Feine, gestreckte Schleierwolken (fuer Abendhimmel). */
    static void schleier(Graphics2D g, Stimmung st, Random r, int w, int horizont, double s) {
        int n = 5 + r.nextInt(5);
        for (int i = 0; i < n; i++) {
            double y = horizont * (0.2 + 0.65 * r.nextDouble());
            double x = w * r.nextDouble();
            double b = w * (0.15 + 0.3 * r.nextDouble());
            double h = (2 + 6 * r.nextDouble()) * s;
            g.setColor(alpha(mische(st.wolkeHell, st.gestirn, 0.4), 70 + r.nextInt(70)));
            g.fill(new Ellipse2D.Double(x - b / 2, y - h / 2, b, h));
        }
    }

    static void regenbogen(Graphics2D g, double cx, double cy, double radius, double s) {
        Color[] farben = {
            new Color(230, 60, 60), new Color(240, 140, 50), new Color(240, 220, 60),
            new Color(80, 190, 90), new Color(60, 130, 220), new Color(110, 80, 200)
        };
        float breite = (float) (radius * 0.022);
        for (int i = 0; i < farben.length; i++) {
            double rad = radius - i * breite;
            g.setStroke(new BasicStroke(breite + 0.5f));
            g.setColor(alpha(farben[i], 70));
            g.draw(new java.awt.geom.Arc2D.Double(cx - rad, cy - rad, 2 * rad, 2 * rad, 0, 180,
                                                  java.awt.geom.Arc2D.OPEN));
        }
        g.setStroke(new BasicStroke(1f));
    }

    // ------------------------------------------------------------------- Meer

    static void meer(Graphics2D g, Stimmung st, Random r, int w, int horizont, int unten, double s) {
        g.setPaint(new GradientPaint(0, horizont, st.meerFern, 0, unten, st.meerNah));
        g.fill(new Rectangle2D.Double(0, horizont, w, unten - horizont));

        // Horizontlinie
        g.setColor(alpha(mische(st.meerFern, st.himmelHorizont, 0.5), 160));
        g.fill(new Rectangle2D.Double(0, horizont, w, Math.max(1, s)));

        boolean sturm = st.wetter == Wetter.STURM;
        Color hell = alpha(mische(st.meerFern, st.himmelHorizont, 0.6), sturm ? 110 : 80);
        Color dunkel = alpha(mische(st.meerNah, Color.BLACK, 0.3), 70);
        int reihen = (int) ((unten - horizont) / Math.max(1.5, 2.2 * s)) + 10;
        for (int i = 0; i < reihen; i++) {
            double t = (double) i / reihen;
            double y = horizont + (unten - horizont) * Math.pow(t, 1.7) + 1;
            int wellen = (int) (4 + 18 * (1 - t) + w / 160.0);
            double laenge = (6 + 70 * t) * s * (sturm ? 0.8 : 1.0);
            double dicke = (0.4 + 2.2 * t) * Math.max(0.5, s);
            for (int k = 0; k < wellen; k++) {
                double x = r.nextDouble() * w;
                double hub = laenge * (sturm ? 0.25 : 0.12);
                g.setStroke(new BasicStroke((float) dicke, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
                g.setColor(r.nextInt(3) == 0 ? dunkel : hell);
                g.draw(new QuadCurve2D.Double(x, y, x + laenge / 2, y - hub, x + laenge, y));
                if (sturm && r.nextInt(4) == 0) {
                    g.setColor(new Color(235, 240, 240, 150));
                    g.draw(new QuadCurve2D.Double(x + laenge * 0.4, y - hub * 0.6,
                                                  x + laenge * 0.6, y - hub * 1.1, x + laenge * 0.8, y - hub * 0.5));
                }
            }
        }
        g.setStroke(new BasicStroke(1f));
    }

    /** Lichtbahn von Sonne oder Mond auf dem Wasser. */
    static void lichtbahn(Graphics2D g, Stimmung st, Random r, double gx, int horizont, int unten, double s) {
        if (!st.gestirnSichtbar() || st.wetter == Wetter.NEBEL) {
            return;
        }
        int reihen = (int) ((unten - horizont) / Math.max(1.2, 1.6 * s));
        for (int i = 0; i < reihen; i++) {
            double t = (double) i / Math.max(1, reihen);
            double y = horizont + 1 + (unten - horizont) * Math.pow(t, 1.5);
            double breite = (8 + 140 * t) * s;
            int striche = 2 + (int) (6 * t);
            for (int k = 0; k < striche; k++) {
                double x = gx + r.nextGaussian() * breite * 0.5;
                double l = (3 + 22 * t) * s * (0.5 + r.nextDouble());
                int a = (int) (180 * (1 - 0.6 * t) * (st.wetter == Wetter.BEWOELKT ? 0.6 : 1));
                g.setColor(alpha(st.gestirn, a));
                g.fill(new Rectangle2D.Double(x - l / 2, y, l, Math.max(1, (0.6 + 1.4 * t) * s)));
            }
        }
    }

    // ------------------------------------------------------------- Wetterlagen

    static void nebel(Graphics2D g, Stimmung st, Random r, int w, int h, int horizont) {
        Color n = st.nebelFarbe;
        g.setPaint(new LinearGradientPaint(0, 0, 0, h,
            new float[] {0f, (float) horizont / h * 0.8f, (float) horizont / h, 1f},
            new Color[] {alpha(n, 60), alpha(n, 135), alpha(n, 160), alpha(n, 70)}));
        g.fillRect(0, 0, w, h);
        int baenke = 5 + r.nextInt(4);
        for (int i = 0; i < baenke; i++) {
            double y = horizont + (r.nextDouble() - 0.6) * h * 0.35;
            double b = w * (0.6 + r.nextDouble());
            double x = w * r.nextDouble() - b / 2;
            double hh = h * (0.04 + 0.06 * r.nextDouble());
            g.setPaint(new GradientPaint(0, (float) (y - hh), alpha(n, 0), 0, (float) y, alpha(n, 90), true));
            g.fill(new Ellipse2D.Double(x, y - hh, b, 2 * hh));
        }
    }

    static void regen(Graphics2D g, Random r, int w, int h, double s, Color farbe) {
        int anzahl = w * h / 700;
        double winkel = Math.toRadians(14);
        g.setStroke(new BasicStroke((float) Math.max(0.6, 0.9 * s)));
        for (int i = 0; i < anzahl; i++) {
            double x = r.nextDouble() * (w + h * 0.3) - h * 0.15;
            double y = r.nextDouble() * h;
            double l = (12 + 26 * r.nextDouble()) * s;
            g.setColor(alpha(farbe, 35 + r.nextInt(55)));
            g.draw(new Line2D.Double(x, y, x - Math.sin(winkel) * l, y + Math.cos(winkel) * l));
        }
        g.setStroke(new BasicStroke(1f));
    }

    /** Verzweigter Blitz von der Wolkenunterseite bis zum Horizont. */
    static void blitz(Graphics2D g, Random r, double x0, double y0, double y1, double s, int w, int h) {
        g.setColor(new Color(230, 235, 255, 28));
        g.fillRect(0, 0, w, h);                       // Aufhellung
        GeneralPath haupt = new GeneralPath();
        haupt.moveTo(x0, y0);
        double x = x0;
        double y = y0;
        int schritte = 14;
        double dy = (y1 - y0) / schritte;
        java.util.List<double[]> aeste = new java.util.ArrayList<double[]>();
        for (int i = 0; i < schritte; i++) {
            x += r.nextGaussian() * 18 * s;
            y += dy * (0.7 + 0.6 * r.nextDouble());
            haupt.lineTo(x, y);
            if (i > 2 && i < 10 && r.nextInt(3) == 0) {
                aeste.add(new double[] {x, y});
            }
        }
        for (float breite = (float) (14 * s); breite >= 1; breite /= 2.2f) {
            g.setStroke(new BasicStroke(breite, BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            g.setColor(new Color(200, 210, 255, breite > 3 * s ? 40 : 230));
            g.draw(haupt);
            for (double[] a : aeste) {
                GeneralPath ast = new GeneralPath();
                ast.moveTo(a[0], a[1]);
                double ax = a[0];
                double ay = a[1];
                Random rr = new Random((long) (a[0] * 31 + a[1]));
                double richtung = rr.nextBoolean() ? 1 : -1;
                for (int k = 0; k < 5; k++) {
                    ax += richtung * (10 + rr.nextDouble() * 18) * s;
                    ay += dy * 0.6;
                    ast.lineTo(ax, ay);
                }
                g.draw(ast);
            }
        }
        g.setStroke(new BasicStroke(1f));
    }

    static void vignette(Graphics2D g, int w, int h, int staerke) {
        float rad = (float) (Math.max(w, h) * 0.78);
        g.setPaint(new RadialGradientPaint(new Point2D.Double(w / 2.0, h / 2.0), rad,
            new float[] {0f, 0.62f, 1f},
            new Color[] {new Color(0, 0, 0, 0), new Color(0, 0, 0, 0), new Color(0, 0, 0, staerke)}));
        g.fillRect(0, 0, w, h);
    }

    /**
     * Flache Landzunge, Deich oder Duene als weiche Silhouette: abwechselnd
     * Kuppen und Senken, verbunden durch eine glatte Catmull-Rom-Kurve.
     */
    static GeneralPath huegel(Random r, double x0, double x1, double basis, double hoehe, int buckel) {
        int n = buckel * 2 + 1;
        double[] xs = new double[n];
        double[] ys = new double[n];
        for (int i = 0; i < n; i++) {
            xs[i] = x0 + (x1 - x0) * i / (n - 1);
            boolean kuppe = i % 2 == 1;
            ys[i] = basis - hoehe * (kuppe ? 0.72 + 0.28 * r.nextDouble() : 0.38 + 0.2 * r.nextDouble());
        }
        ys[0] = basis - hoehe * 0.12;
        ys[n - 1] = basis - hoehe * 0.25;

        GeneralPath p = new GeneralPath();
        p.moveTo(x0, basis);
        p.lineTo(xs[0], ys[0]);
        for (int i = 0; i < n - 1; i++) {
            int a = Math.max(0, i - 1);
            int d = Math.min(n - 1, i + 2);
            double c1x = xs[i] + (xs[i + 1] - xs[a]) / 6.0;
            double c1y = ys[i] + (ys[i + 1] - ys[a]) / 6.0;
            double c2x = xs[i + 1] - (xs[d] - xs[i]) / 6.0;
            double c2y = ys[i + 1] - (ys[d] - ys[i]) / 6.0;
            p.curveTo(c1x, c1y, c2x, c2y, xs[i + 1], ys[i + 1]);
        }
        p.lineTo(x1, basis);
        p.closePath();
        return p;
    }

    /** Grasbueschel (Strandhafer) an zufaelligen Punkten innerhalb einer Flaeche. */
    static void grasbueschel(Graphics2D g, Stimmung st, Random r, java.awt.Shape flaeche,
                             int anzahl, double s, double tiefe) {
        Rectangle2D b = flaeche.getBounds2D();
        g.setStroke(new BasicStroke((float) Math.max(0.6, 1.1 * s), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
        int gesetzt = 0;
        for (int versuch = 0; versuch < anzahl * 20 && gesetzt < anzahl; versuch++) {
            double x = b.getMinX() + r.nextDouble() * b.getWidth();
            double y = b.getMinY() + Math.pow(r.nextDouble(), 0.7) * b.getHeight() * 0.8;
            if (!flaeche.contains(x, y + 2 * s)) {
                continue;
            }
            gesetzt++;
            int halme = 5 + r.nextInt(5);
            double l = (9 + 12 * r.nextDouble()) * s;
            for (int k = 0; k < halme; k++) {
                double winkel = Math.toRadians(-90 + (k - halme / 2.0) * 11 + r.nextGaussian() * 5);
                double hl = l * (0.6 + 0.5 * r.nextDouble());
                double ex = x + Math.cos(winkel) * hl;
                double ey = y + Math.sin(winkel) * hl;
                g.setColor(alpha(st.ton(k % 3 == 0 ? rgb(0xB3A46A) : rgb(0x7E8B4F), tiefe), 230));
                g.draw(new QuadCurve2D.Double(x, y, (x + ex) / 2 + (ex - x) * 0.1, (y + ey) / 2, ex, ey));
            }
        }
        g.setStroke(new BasicStroke(1f));
    }

}
