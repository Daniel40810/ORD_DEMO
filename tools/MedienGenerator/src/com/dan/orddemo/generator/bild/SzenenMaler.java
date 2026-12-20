package com.dan.orddemo.generator.bild;

import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.geom.Ellipse2D;
import java.awt.geom.GeneralPath;
import java.awt.geom.Line2D;
import java.awt.geom.Point2D;
import java.awt.geom.QuadCurve2D;
import java.awt.geom.Rectangle2D;
import java.awt.image.BufferedImage;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Random;

import com.dan.orddemo.generator.BildAuftrag;
import com.dan.orddemo.generator.Ort;
import com.dan.orddemo.generator.Tageszeit;
import com.dan.orddemo.generator.Wetter;

import static com.dan.orddemo.generator.bild.Stimmung.alpha;
import static com.dan.orddemo.generator.bild.Stimmung.mische;
import static com.dan.orddemo.generator.bild.Stimmung.rgb;

/**
 * Malt die Szene eines Bildauftrags in Java2D. Gleicher Auftrag = gleiches Bild:
 * alle Zufallswerte stammen aus dem festen Startwert des Auftrags.
 */
public final class SzenenMaler {

    private SzenenMaler() {
    }

    /** Alle Einzelbilder des Auftrags (beim animierten GIF zwoelf, sonst eines). */
    public static List<BufferedImage> male(BildAuftrag a) {
        int n = a.getEinzelbilder();
        List<BufferedImage> bilder = new ArrayList<BufferedImage>(n);
        for (int i = 0; i < n; i++) {
            double phase = n == 1 ? Double.NaN : (double) i / n;
            bilder.add(einzelbild(a, phase));
        }
        return Collections.unmodifiableList(bilder);
    }

    /**
     * Einzelbild fuer einen Film. Ohne die Teile, die der Filmmaler je Bild selbst
     * zeichnet: Blitz und Regen beim Sturm, den Dalben im Vordergrund des Hafens.
     *
     * @param phase Stellung des Leuchtfeuers 0..1 oder NaN fuer die Vorgabe
     */
    public static BufferedImage filmbild(BildAuftrag a, double phase) {
        return einzelbild(a, phase, true);
    }

    private static BufferedImage einzelbild(BildAuftrag a, double phase) {
        return einzelbild(a, phase, false);
    }

    private static BufferedImage einzelbild(BildAuftrag a, double phase, boolean film) {
        int w = a.getBreite();
        int h = a.getHoehe();
        BufferedImage bild = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
        Graphics2D g = bild.createGraphics();
        try {
            g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
            g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
            g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE);
            g.setRenderingHint(RenderingHints.KEY_COLOR_RENDERING, RenderingHints.VALUE_COLOR_RENDER_QUALITY);

            Szene s = new Szene(g, a, phase, film);
            switch (a.getMotiv()) {
                case LEUCHTTURM: s.leuchtturm(); break;
                case ROBBE:      s.robben(); break;
                case HAFEN:      s.hafen(); break;
                case STRAND:     s.strand(); break;
                case WETTER:     s.wetter(); break;
                default:         s.voegel(); break;
            }
            s.abschluss();
        } finally {
            g.dispose();
        }
        return bild;
    }

    /** Zustand einer einzelnen Szene. */
    private static final class Szene {

        final Graphics2D g;
        final BildAuftrag a;
        final Stimmung st;
        final Random r;
        final int w;
        final int h;
        final double s;
        final double phase;
        final boolean film;
        int horizont;
        double gestirnX;

        Szene(Graphics2D g, BildAuftrag a, double phase, boolean film) {
            this.g = g;
            this.a = a;
            this.st = new Stimmung(a.getTageszeit(), a.getWetter());
            this.r = new Random(a.getStartwert());
            this.w = a.getBreite();
            this.h = a.getHoehe();
            this.s = Math.min(w, h) / 720.0;
            this.phase = phase;
            this.film = film;
        }

        boolean hochformat() {
            return h > w;
        }

        // ------------------------------------------------------ Grundaufbau

        void himmelUndMeer(double horizontAnteil, double meerBis) {
            himmelUndMeer(horizontAnteil, meerBis, Double.NaN);
        }

        /** @param gestirnAnteil waagerechte Lage von Sonne/Mond (0..1) oder NaN fuer die Vorgabe */
        void himmelUndMeer(double horizontAnteil, double meerBis, double gestirnAnteil) {
            horizont = (int) Math.round(h * horizontAnteil);
            Landschaft.himmel(g, st, w, horizont);
            if (st.istNacht() && st.wetter == Wetter.KLAR) {
                Landschaft.sterne(g, r, w, horizont, s, 1.0);
            }
            double gx;
            double gy;
            double rad;
            switch (st.zeit) {
                case MORGEN: gx = w * 0.24; gy = horizont - h * 0.13; rad = 0.045; break;
                case MITTAG: gx = w * 0.72; gy = h * 0.14; rad = 0.042; break;
                case ABEND:  gx = w * 0.68; gy = horizont - h * 0.07; rad = 0.06; break;
                default:     gx = w * 0.80; gy = h * 0.17; rad = 0.034; break;
            }
            if (!Double.isNaN(gestirnAnteil)) {
                gx = w * gestirnAnteil;
            }
            gestirnX = gx;
            Landschaft.gestirn(g, st, gx, gy, Math.min(w, h) * rad);
            Landschaft.wolken(g, st, r, w, horizont, s);
            if (st.zeit == Tageszeit.ABEND && st.wetter == Wetter.KLAR) {
                Landschaft.schleier(g, st, r, w, horizont, s);
            }
            int unten = (int) Math.round(h * meerBis);
            Landschaft.meer(g, st, r, w, horizont, unten, s);
            Landschaft.lichtbahn(g, st, r, gx, horizont, unten, s);
        }

        void abschluss() {
            if (st.wetter == Wetter.STURM && !film) {
                Landschaft.regen(g, r, w, h, s, st.istNacht() ? rgb(0x9AA7C0) : rgb(0xD0D8E0));
            }
            if (st.wetter == Wetter.NEBEL) {
                Landschaft.nebel(g, st, r, w, h, horizont);
            }
            Landschaft.vignette(g, w, h, st.istNacht() ? 90 : 55);
        }

        Color sand() {
            return st.ton(rgb(0xDCC795));
        }

        Color gras() {
            return st.ton(rgb(0x6F7F45));
        }

        // ------------------------------------------------------- Leuchtturm

        void leuchtturm() {
            boolean sonneUeberMeer = st.zeit == Tageszeit.MORGEN || st.zeit == Tageszeit.ABEND;
            himmelUndMeer(hochformat() ? 0.64 : 0.62, 1.0, sonneUeberMeer ? 0.12 : Double.NaN);
            Ort ort = a.getOrt();
            Figuren.Turm bauart = ort == Ort.TRAVEMUENDE ? Figuren.Turm.ZIEGEL
                                : ort == Ort.DAHMESHOEVED ? Figuren.Turm.WEISS_ROT : Figuren.Turm.GESTREIFT;

            double turmX = w * (hochformat() ? 0.6 : 0.62);
            double fuss = horizont + h * 0.05;
            double turmH = h * (hochformat() ? 0.5 : 0.46);

            // Kueste: schraeg in die Tiefe laufend, links Meer, rechts Land
            double kuesteOben = w * (hochformat() ? 0.3 : 0.26);
            double kuesteUnten = w * (hochformat() ? 0.18 : 0.12);
            double landOben = horizont + h * 0.012;

            GeneralPath strand = new GeneralPath();
            strand.moveTo(kuesteOben - w * 0.01, landOben);
            strand.curveTo(kuesteOben - w * 0.05, h * 0.75, kuesteUnten - w * 0.04, h * 0.9, kuesteUnten - w * 0.1, h);
            strand.lineTo(w, h);
            strand.lineTo(w, landOben);
            strand.closePath();
            g.setPaint(new GradientPaint(0, (float) landOben, st.ton(rgb(0xCDB98A), 0.3), 0, h, sand()));
            g.fill(strand);

            // Brandungssaum an der Wasserkante
            g.setStroke(new BasicStroke((float) Math.max(1, 2 * s), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            g.setColor(alpha(st.ton(rgb(0xF4F7F7)), 170));
            GeneralPath saum = new GeneralPath();
            saum.moveTo(kuesteOben - w * 0.01, landOben);
            saum.curveTo(kuesteOben - w * 0.05, h * 0.75, kuesteUnten - w * 0.04, h * 0.9, kuesteUnten - w * 0.1, h);
            g.draw(saum);
            g.setStroke(new BasicStroke(1f));

            // Salzwiese mit Warft
            GeneralPath land = new GeneralPath();
            land.moveTo(kuesteOben, landOben);
            land.curveTo(kuesteOben - w * 0.02, h * 0.75, kuesteUnten + w * 0.02, h * 0.9, kuesteUnten, h);
            land.lineTo(w, h);
            land.lineTo(w, landOben);
            land.closePath();
            g.setPaint(new GradientPaint(0, (float) landOben, st.ton(rgb(0x8A9760), 0.3), 0, h, st.ton(rgb(0x55633A))));
            g.fill(land);
            GeneralPath ferne = Landschaft.huegel(r, kuesteOben, w * 1.02, landOben + 1, h * 0.022, 4);
            g.setColor(st.ton(rgb(0x7C8B55), 0.4));
            g.fill(ferne);
            g.setColor(st.ton(rgb(0x667544), 0.1));
            g.fill(new Ellipse2D.Double(turmX - turmH * 0.5, fuss - h * 0.028, turmH, h * 0.07));

            // Graeser im Vordergrund
            grashalme(kuesteUnten + w * 0.08, w, h * 0.84, h, 160);

            if (bauart == Figuren.Turm.GESTREIFT) {
                double hb = turmH * 0.28;
                Figuren.haus(g, st, turmX - turmH * 0.42, fuss + h * 0.01, hb, 0.1, rgb(0xF0EBE2), rgb(0x8E3B2A));
                Figuren.haus(g, st, turmX + turmH * 0.16, fuss + h * 0.01, hb, 0.1, rgb(0xF0EBE2), rgb(0x8E3B2A));
            }
            double strahl = Double.isNaN(phase) ? 168 : phase * 360.0;
            Figuren.leuchtturm(g, st, turmX, fuss, turmH, bauart, strahl, 0.05);
        }

        void grashalme(double x0, double x1, double y0, double y1, int anzahl) {
            g.setStroke(new BasicStroke((float) Math.max(0.6, 1.3 * s), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            for (int i = 0; i < anzahl; i++) {
                double x = x0 + r.nextDouble() * (x1 - x0);
                double y = y0 + r.nextDouble() * (y1 - y0);
                double l = (10 + 26 * r.nextDouble()) * s * (y / h);
                double neig = (r.nextDouble() - 0.3) * l * 0.6;
                g.setColor(alpha(st.ton(i % 3 == 0 ? rgb(0xA49A62) : rgb(0x7D8A4E)), 220));
                g.draw(new QuadCurve2D.Double(x, y, x + neig * 0.3, y - l * 0.6, x + neig, y - l));
            }
            g.setStroke(new BasicStroke(1f));
        }

        // ------------------------------------------------------------ Robben

        void robben() {
            himmelUndMeer(0.42, 1.0);
            boolean kegel = a.getOrt() == Ort.HELGOLAND;

            // Sandbank
            double top = h * 0.6;
            GeneralPath bank = new GeneralPath();
            bank.moveTo(-w * 0.05, h * 0.92);
            bank.curveTo(w * 0.1, top + h * 0.02, w * 0.3, top - h * 0.02, w * 0.5, top);
            bank.curveTo(w * 0.7, top + h * 0.01, w * 0.95, top - h * 0.03, w * 1.05, top + h * 0.06);
            bank.lineTo(w * 1.05, h * 1.05);
            bank.lineTo(-w * 0.05, h * 1.05);
            bank.closePath();
            g.setColor(st.ton(rgb(0xB7A77E), 0.15));
            g.fill(bank);
            Rectangle2D rb = bank.getBounds2D();
            g.setPaint(new GradientPaint(0, (float) rb.getMinY(), sand(), 0, h, st.ton(rgb(0xC4AF7E))));
            java.awt.geom.Area innen = new java.awt.geom.Area(bank);
            innen.subtract(new java.awt.geom.Area(new Rectangle2D.Double(0, rb.getMinY(), w, h * 0.012)));
            g.fill(innen);
            // Priele und Pfuetzen
            for (int i = 0; i < 6; i++) {
                double px = w * r.nextDouble();
                double py = top + h * (0.08 + 0.3 * r.nextDouble());
                double pb = w * (0.05 + 0.1 * r.nextDouble());
                g.setColor(alpha(mische(st.meerFern, st.himmelHorizont, 0.4), 150));
                g.fill(new Ellipse2D.Double(px, py, pb, pb * 0.12));
            }
            // Robben von hinten nach vorn
            int anzahl = 3 + r.nextInt(3);
            double basisLaenge = w * (kegel ? 0.24 : 0.2) * Math.min(1.4, (double) h / w * 1.6);
            List<double[]> plaetze = new ArrayList<double[]>();
            for (int versuch = 0; versuch < 200 && plaetze.size() < anzahl; versuch++) {
                double px = w * (0.1 + 0.8 * r.nextDouble());
                double py = top + h * (0.08 + 0.28 * r.nextDouble());
                boolean frei = true;
                for (double[] p : plaetze) {
                    if (Math.abs(p[0] - px) < basisLaenge * 0.95 && Math.abs(p[1] - py) < h * 0.09) {
                        frei = false;
                        break;
                    }
                }
                if (frei) {
                    plaetze.add(new double[] {px, py});
                }
            }
            Collections.sort(plaetze, (p1, p2) -> Double.compare(p1[1], p2[1]));
            for (double[] p : plaetze) {
                double tiefe = 1 - (p[1] - top) / (h - top);
                double laenge = basisLaenge * (0.55 + 0.6 * (1 - tiefe));
                Figuren.robbe(g, st, r, p[0], p[1], laenge, r.nextBoolean(), kegel, tiefe * 0.3);
            }
            // ein, zwei Koepfe im Wasser
            int koepfe = 1 + r.nextInt(2);
            for (int i = 0; i < koepfe; i++) {
                double y = horizont + (top - horizont) * (0.35 + 0.5 * r.nextDouble());
                Figuren.robbenKopf(g, st, w * (0.1 + 0.8 * r.nextDouble()), y, h * 0.03, kegel);
            }
        }

        // ------------------------------------------------------------- Hafen

        void hafen() {
            himmelUndMeer(0.5, 1.0);
            double tiefe = 0.85;

            // gegenueberliegendes Ufer mit Haeusern
            g.setColor(st.ton(rgb(0x5E6B55), tiefe));
            g.fill(new Rectangle2D.Double(0, horizont - h * 0.012, w, h * 0.016));
            double x = w * 0.02;
            while (x < w) {
                double hb = w * (0.025 + 0.02 * r.nextDouble());
                Color wand = r.nextBoolean() ? rgb(0xE8E2D6) : rgb(0xB65A3C);
                Figuren.haus(g, st, x, horizont - h * 0.004, hb, tiefe, wand, rgb(0x6B3A2C));
                x += hb * (1.2 + r.nextDouble() * 1.5);
            }

            // Mole links im Vordergrund
            GeneralPath mole = new GeneralPath();
            mole.moveTo(0, h * 0.6);
            mole.lineTo(w * 0.22, h * 0.6);
            mole.lineTo(w * 0.42, h);
            mole.lineTo(0, h);
            mole.closePath();
            g.setPaint(new GradientPaint(0, (float) (h * 0.6), st.ton(rgb(0x9A958C), 0.3), 0, h, st.ton(rgb(0x6F6B64))));
            g.fill(mole);
            GeneralPath kante = new GeneralPath();
            kante.moveTo(w * 0.22, h * 0.6);
            kante.lineTo(w * 0.42, h);
            kante.lineTo(w * 0.45, h);
            kante.lineTo(w * 0.235, h * 0.6);
            kante.closePath();
            g.setColor(st.ton(rgb(0x4A4741)));
            g.fill(kante);
            g.setColor(alpha(st.ton(rgb(0x55524C)), 120));
            for (int i = 1; i < 12; i++) {
                double t = i / 12.0;
                double y = h * 0.6 + (h * 0.4) * t * t;
                g.draw(new Line2D.Double(0, y, w * 0.22 + w * 0.2 * (y - h * 0.6) / (h * 0.4), y));
            }
            // Poller
            for (int i = 0; i < 3; i++) {
                double t = 0.25 + i * 0.28;
                double py = h * 0.6 + h * 0.4 * t;
                double px = w * 0.22 + w * 0.2 * t - w * 0.02;
                double pb = w * 0.012 * (0.6 + t);
                g.setColor(st.ton(rgb(0x2E2E30)));
                g.fill(new Rectangle2D.Double(px - pb / 2, py - pb * 1.4, pb, pb * 1.4));
                g.fill(new Ellipse2D.Double(px - pb * 0.75, py - pb * 1.7, pb * 1.5, pb * 0.6));
            }
            // Laterne auf der Mole
            double lx = w * 0.12;
            double ly = h * 0.62;
            g.setStroke(new BasicStroke((float) Math.max(1, 2.5 * s)));
            g.setColor(st.ton(rgb(0x2B2B2D)));
            g.draw(new Line2D.Double(lx, ly, lx, ly - h * 0.2));
            g.fill(new Rectangle2D.Double(lx - w * 0.008, ly - h * 0.22, w * 0.016, h * 0.025));
            g.setStroke(new BasicStroke(1f));
            if (st.istNacht()) {
                Figuren.licht(g, new Point2D.Double(lx, ly - h * 0.21), h * 0.09, rgb(0xFFD98A));
                Figuren.licht(g, new Point2D.Double(lx, ly - h * 0.21), h * 0.03, rgb(0xFFF6DD));
            }

            // Dalben und Kutter
            Figuren.dalben(g, st, w * 0.9, h * 0.66, h * 0.16, 0.3);
            Color[] rumpf = {rgb(0x2F5D8A), rgb(0xA63D32), rgb(0x3F6E4E), rgb(0x2D2D35)};
            int kutter = 2 + r.nextInt(2);
            for (int i = 0; i < kutter; i++) {
                double t = (double) i / kutter;
                double wy = h * (0.58 + 0.25 * t) + r.nextDouble() * h * 0.03;
                double laenge = w * (0.18 + 0.16 * t);
                double kx = w * (0.38 + 0.45 * r.nextDouble()) - laenge / 2;
                Figuren.kutter(g, st, r, kx, wy, laenge, rumpf[(i + a.getNummer()) % rumpf.length],
                               r.nextBoolean(), 0.4 * (1 - t));
            }
            if (!film) {
                Figuren.dalben(g, st, w * 0.62, h * 0.98, h * 0.3, 0.0);
            }
        }

        // ------------------------------------------------------------ Strand

        void strand() {
            boolean ostsee = "Ostsee".equals(a.getOrt().getRegion());
            himmelUndMeer(0.44, 0.62);
            double ufer = h * 0.6;

            // Strand
            g.setPaint(new GradientPaint(0, (float) ufer, st.ton(rgb(0xBFAE86)), 0, h, sand()));
            g.fill(new Rectangle2D.Double(0, ufer, w, h - ufer));
            // nasser Saum und Schaum
            g.setColor(alpha(st.ton(rgb(0x9C8F6F)), 150));
            g.fill(new Rectangle2D.Double(0, ufer, w, h * 0.025));
            g.setStroke(new BasicStroke((float) Math.max(1, 2.2 * s), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            for (int k = 0; k < 2; k++) {
                GeneralPath schaum = new GeneralPath();
                double y0 = ufer + h * (0.004 + k * 0.012);
                schaum.moveTo(0, y0);
                for (double xx = 0; xx <= w; xx += w / 18.0) {
                    schaum.quadTo(xx + w / 36.0, y0 + (r.nextDouble() - 0.5) * h * 0.012, xx + w / 18.0, y0);
                }
                g.setColor(alpha(st.ton(rgb(0xF5F7F7)), k == 0 ? 210 : 120));
                g.draw(schaum);
            }
            g.setStroke(new BasicStroke(1f));

            // Duenen rechts mit Strandhafer
            GeneralPath duene = Landschaft.huegel(r, w * 0.6, w * 1.04, ufer + h * 0.05, h * 0.16, 3);
            g.setPaint(new GradientPaint(0, (float) (ufer - h * 0.12), st.ton(rgb(0xE6D6A8), 0.1), 0,
                                         (float) (ufer + h * 0.05), st.ton(rgb(0xC7B283))));
            g.fill(duene);
            // Schattenseite der Duenen
            g.setPaint(new GradientPaint((float) (w * 0.6), 0, new Color(0, 0, 0, 0),
                                         (float) w, 0, new Color(60, 40, 20, 45)));
            g.fill(duene);
            Landschaft.grasbueschel(g, st, r, duene, 45, s, 0.1);

            if (!ostsee) {
                // Nordsee: Buhne aus Pfaehlen statt Strandkoerben
                for (int i = 0; i < 14; i++) {
                    double t = i / 14.0;
                    double px = w * (0.12 + 0.28 * t);
                    double py = ufer + h * 0.02 - h * 0.12 * t;
                    double ph = h * 0.05 * (1 - 0.6 * t);
                    g.setColor(st.ton(rgb(0x3F3326), 0.3 * t));
                    g.fill(new Rectangle2D.Double(px, py - ph, w * 0.008 * (1 - 0.5 * t), ph));
                }
                return;
            }

            // Ostsee: Strandkoerbe in zwei Reihen
            Color[] streifen = {rgb(0x2F6DB5), rgb(0x2E8A5A), rgb(0xC8463C), rgb(0x2F6DB5), rgb(0xE0A030)};
            double schatten = st.zeit == Tageszeit.ABEND ? -1 : (st.zeit == Tageszeit.MORGEN ? 1 : 0.4);
            int[] reihen = {4 + r.nextInt(2), 2 + r.nextInt(2)};
            for (int reihe = 0; reihe < reihen.length; reihe++) {
                double boden = h * (reihe == 0 ? 0.71 : 0.86);
                double breite = w * (reihe == 0 ? 0.055 : 0.085);
                double startX = w * (reihe == 0 ? 0.08 : 0.15);
                for (int i = 0; i < reihen[reihe]; i++) {
                    double x = startX + i * breite * (2.1 + r.nextDouble() * 0.8);
                    if (x > w * 0.68) {
                        break;
                    }
                    Figuren.strandkorb(g, st, x, boden + r.nextDouble() * h * 0.01, breite,
                                       streifen[(i + reihe * 2 + a.getNummer()) % streifen.length],
                                       reihe == 0 ? 0.2 : 0.0, schatten);
                }
            }
        }

        // ------------------------------------------------------------ Wetter

        void wetter() {
            horizont = (int) Math.round(h * 0.78);
            Landschaft.himmel(g, st, w, horizont);
            if (st.istNacht() && st.wetter == Wetter.KLAR) {
                Landschaft.milchstrasse(g, r, w, horizont, s);
                Landschaft.sterne(g, r, w, horizont, s, 2.2);
            }
            double gx = st.zeit == Tageszeit.ABEND ? w * 0.5 : (st.istNacht() ? w * 0.82 : w * 0.3);
            double gy = st.zeit == Tageszeit.ABEND ? horizont - h * 0.05 : h * 0.18;
            gestirnX = gx;
            Landschaft.gestirn(g, st, gx, gy, Math.min(w, h) * (st.zeit == Tageszeit.ABEND ? 0.085 : 0.04));
            if (st.wetter == Wetter.BEWOELKT && !st.istNacht()) {
                // Sonnenstrahlen hinter den Wolken
                for (int i = 0; i < 7; i++) {
                    double winkel = Math.toRadians(40 + i * 15 + r.nextDouble() * 6);
                    GeneralPath strahl = new GeneralPath();
                    strahl.moveTo(gx, gy);
                    strahl.lineTo(gx + Math.cos(winkel) * w, gy + Math.sin(winkel) * w);
                    strahl.lineTo(gx + Math.cos(winkel + 0.05) * w, gy + Math.sin(winkel + 0.05) * w);
                    strahl.closePath();
                    g.setPaint(new GradientPaint((float) gx, (float) gy, new Color(255, 250, 230, 70),
                                                 (float) (gx + w * 0.4), (float) (gy + w * 0.4), new Color(255, 250, 230, 0)));
                    g.fill(strahl);
                }
            }
            Landschaft.wolken(g, st, r, w, horizont, s);
            if (st.zeit == Tageszeit.ABEND && st.wetter == Wetter.KLAR) {
                Landschaft.schleier(g, st, r, w, horizont, s);
            }
            if (st.wetter == Wetter.BEWOELKT && !st.istNacht()) {
                Landschaft.regenbogen(g, w * 0.62, horizont, Math.min(w, h * 1.4) * 0.48, s);
            }
            if (st.wetter == Wetter.STURM && st.zeit == Tageszeit.ABEND) {
                // glimmender Streifen unter der Wolkendecke
                g.setPaint(new GradientPaint(0, (float) (horizont - h * 0.12), new Color(255, 140, 60, 0),
                                             0, horizont, new Color(255, 150, 70, 150)));
                g.fill(new Rectangle2D.Double(0, horizont - h * 0.12, w, h * 0.12));
            }
            int unten = (int) Math.round(h * 0.9);
            Landschaft.meer(g, st, r, w, horizont, unten, s);
            Landschaft.lichtbahn(g, st, r, gx, horizont, unten, s);

            if (st.istNacht() && st.wetter == Wetter.KLAR) {
                // ferner Leuchtturm am Horizont
                Figuren.leuchtturm(g, st, w * 0.18, horizont + h * 0.005, h * 0.08,
                                   Figuren.Turm.WEISS_ROT, 190, 0.6);
            }
            if (st.wetter == Wetter.STURM && !film) {
                double bx = w * (0.3 + 0.4 * r.nextDouble());
                Landschaft.blitz(g, r, bx, h * 0.18, horizont, s, w, h);
            }

            // Deich im Vordergrund mit Zaunpfaehlen
            GeneralPath deich = new GeneralPath();
            deich.moveTo(0, h * 0.9);
            deich.quadTo(w * 0.5, h * 0.865, w, h * 0.9);
            deich.lineTo(w, h);
            deich.lineTo(0, h);
            deich.closePath();
            g.setPaint(new GradientPaint(0, (float) (h * 0.87), st.ton(rgb(0x5E6E3E)), 0, h, st.ton(rgb(0x34401F))));
            g.fill(deich);
            g.setStroke(new BasicStroke((float) Math.max(1, 1.8 * s)));
            g.setColor(st.ton(rgb(0x3A2F25)));
            double zaunY = h * 0.905;
            for (double x = w * 0.04; x < w; x += w * 0.06) {
                g.draw(new Line2D.Double(x, zaunY, x, zaunY - h * 0.045));
            }
            g.draw(new Line2D.Double(0, zaunY - h * 0.03, w, zaunY - h * 0.03));
            g.setStroke(new BasicStroke(1f));
            grashalme(0, w, h * 0.92, h, 200);
        }

        // ----------------------------------------------------------- Voegel

        void voegel() {
            boolean nah = "nah".equals(a.getVariante());
            himmelUndMeer(nah ? 0.6 : 0.7, 1.0);
            if (nah) {
                // ferne Moewen, Dalben mit Moewe im Vordergrund
                for (int i = 0; i < 5; i++) {
                    Figuren.moeweFliegend(g, st, w * r.nextDouble(), horizont * (0.2 + 0.6 * r.nextDouble()),
                                          w * 0.025, r.nextDouble() * 2 - 1, true, 0.6);
                }
                double dx = w * 0.42;
                double fuss = h * 0.98;
                double dh = h * 0.55;
                Figuren.dalben(g, st, dx, fuss, dh, 0.0);
                Figuren.moeweStehend(g, st, dx, fuss - dh - h * 0.005, h * 0.36);
                return;
            }
            // Schwarm: hinten klein und dunkel, vorn gross und hell
            int anzahl = 8 + r.nextInt(7);
            for (int i = 0; i < anzahl; i++) {
                double t = (double) i / anzahl;
                double spanne = w * (0.03 + 0.17 * t * t);
                double x = w * (0.05 + 0.9 * r.nextDouble());
                double y = horizont * (0.15 + 0.75 * r.nextDouble());
                boolean fern = spanne < w * 0.06;
                Figuren.moeweFliegend(g, st, x, y, spanne, Math.sin(i * 1.7) * 0.9, fern, 0.5 * (1 - t));
            }
        }
    }
}
