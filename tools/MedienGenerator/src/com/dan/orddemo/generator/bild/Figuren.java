package com.dan.orddemo.generator.bild;

import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.GradientPaint;
import java.awt.Graphics2D;
import java.awt.RadialGradientPaint;
import java.awt.Shape;
import java.awt.geom.AffineTransform;
import java.awt.geom.Arc2D;
import java.awt.geom.Area;
import java.awt.geom.Ellipse2D;
import java.awt.geom.GeneralPath;
import java.awt.geom.Line2D;
import java.awt.geom.Point2D;
import java.awt.geom.Rectangle2D;
import java.awt.geom.RoundRectangle2D;
import java.util.Random;

import static com.dan.orddemo.generator.bild.Stimmung.alpha;
import static com.dan.orddemo.generator.bild.Stimmung.rgb;

/**
 * Gegenstaende der Szenen: Leuchtturm, Haeuser, Robben, Kutter, Dalben,
 * Strandkoerbe und Moewen. Alle Farben laufen durch {@link Stimmung#ton}.
 */
final class Figuren {

    private Figuren() {
    }

    // ------------------------------------------------------------- Leuchtturm

    /** Bauart des Turms. */
    enum Turm { GESTREIFT, ZIEGEL, WEISS_ROT }

    /**
     * Zeichnet einen Leuchtturm; Fusspunkt unten Mitte bei (cx, fuss).
     *
     * @param strahl Winkel des Leuchtfeuers in Grad (0 = nach rechts) oder NaN ohne Strahl
     * @return Mittelpunkt der Laterne
     */
    static Point2D leuchtturm(Graphics2D g, Stimmung st, double cx, double fuss, double hoehe,
                              Turm bauart, double strahl, double tiefe) {
        double bu = hoehe * 0.21;     // Breite unten
        double bo = bu * 0.68;        // Breite oben
        double schaftOben = fuss - hoehe * 0.78;

        GeneralPath schaft = new GeneralPath();
        schaft.moveTo(cx - bu / 2, fuss);
        schaft.lineTo(cx - bo / 2, schaftOben);
        schaft.lineTo(cx + bo / 2, schaftOben);
        schaft.lineTo(cx + bu / 2, fuss);
        schaft.closePath();

        Color rot = st.ton(rgb(0xB3261E), tiefe);
        Color weiss = st.ton(rgb(0xF1ECE2), tiefe);
        Color ziegel = st.ton(rgb(0x9A4A33), tiefe);

        Shape alterClip = g.getClip();
        g.clip(schaft);
        if (bauart == Turm.ZIEGEL) {
            g.setColor(ziegel);
            g.fill(schaft.getBounds2D());
            g.setColor(alpha(st.ton(rgb(0x5E2B1D), tiefe), 90));
            for (double y = fuss; y > schaftOben; y -= hoehe * 0.018) {
                g.draw(new Line2D.Double(cx - bu, y, cx + bu, y));
            }
            g.setColor(weiss);
            g.fill(new Rectangle2D.Double(cx - bu, schaftOben, 2 * bu, hoehe * 0.05));
        } else {
            int baender = bauart == Turm.GESTREIFT ? 6 : 4;
            double bh = (fuss - schaftOben) / baender;
            for (int i = 0; i < baender; i++) {
                boolean istRot = bauart == Turm.GESTREIFT ? (i % 2 == 0) : (i == baender - 1);
                g.setColor(istRot ? rot : weiss);
                g.fill(new Rectangle2D.Double(cx - bu, fuss - (i + 1) * bh - 0.5, 2 * bu, bh + 1));
            }
        }
        // Rundung: links Licht, rechts Schatten
        g.setPaint(new GradientPaint((float) (cx - bu / 2), 0, new Color(255, 255, 255, 50),
                                     (float) (cx + bu / 2), 0, new Color(0, 0, 0, 110)));
        g.fill(schaft.getBounds2D());
        g.setClip(alterClip);

        // Tuer und Fenster
        Color dunkel = st.ton(rgb(0x2A2A2E), tiefe);
        g.setColor(dunkel);
        double tb = bu * 0.22;
        g.fill(new RoundRectangle2D.Double(cx - tb / 2, fuss - hoehe * 0.1, tb, hoehe * 0.1, tb, tb));
        for (int i = 1; i <= 3; i++) {
            double fy = fuss - hoehe * (0.18 + i * 0.15);
            double fb = bu * (0.13 - i * 0.01);
            g.fill(new Rectangle2D.Double(cx - fb / 2 + (i % 2 == 0 ? bu * 0.08 : -bu * 0.08), fy, fb, fb * 1.4));
        }

        // Galerie
        double gb = bo * 1.45;
        double gh = hoehe * 0.025;
        g.setColor(dunkel);
        g.fill(new Rectangle2D.Double(cx - gb / 2, schaftOben - gh, gb, gh));
        g.setStroke(new BasicStroke((float) Math.max(0.6, hoehe * 0.004)));
        double gelaender = hoehe * 0.045;
        g.draw(new Line2D.Double(cx - gb / 2, schaftOben - gh - gelaender, cx + gb / 2, schaftOben - gh - gelaender));
        for (int i = 0; i <= 8; i++) {
            double x = cx - gb / 2 + gb * i / 8.0;
            g.draw(new Line2D.Double(x, schaftOben - gh, x, schaftOben - gh - gelaender));
        }

        // Laterne
        double lb = bo * 0.82;
        double lh = hoehe * 0.09;
        double lOben = schaftOben - gh - lh;
        boolean nacht = st.istNacht();
        Color glas = nacht ? rgb(0xFFE7A0) : st.ton(rgb(0xA9C3D2), tiefe);
        g.setColor(glas);
        g.fill(new Rectangle2D.Double(cx - lb / 2, lOben, lb, lh));
        g.setColor(dunkel);
        for (int i = 0; i <= 3; i++) {
            double x = cx - lb / 2 + lb * i / 3.0;
            g.draw(new Line2D.Double(x, lOben, x, lOben + lh));
        }

        // Dach mit Kugel
        Color dach = bauart == Turm.ZIEGEL ? st.ton(rgb(0x4F7F6E), tiefe) : st.ton(rgb(0x6E1A14), tiefe);
        g.setColor(dach);
        double db = lb * 1.25;
        double dh = hoehe * 0.07;
        g.fill(new Arc2D.Double(cx - db / 2, lOben - dh, db, dh * 2, 0, 180, Arc2D.CHORD));
        double kugel = hoehe * 0.018;
        g.fill(new Ellipse2D.Double(cx - kugel / 2, lOben - dh - kugel * 0.9, kugel, kugel));
        g.draw(new Line2D.Double(cx, lOben - dh - kugel, cx, lOben - dh - kugel * 3));
        g.setStroke(new BasicStroke(1f));

        Point2D laterne = new Point2D.Double(cx, lOben + lh / 2);
        if (nacht) {
            leuchtfeuer(g, laterne, hoehe, strahl);
        }
        return laterne;
    }

    /** Lichthof und - falls Winkel angegeben - Strahlenbuendel des Leuchtfeuers. */
    static void leuchtfeuer(Graphics2D g, Point2D p, double hoehe, double winkel) {
        double staerke = 0.55;
        if (!Double.isNaN(winkel)) {
            double rad = Math.toRadians(winkel);
            double zumBetrachter = Math.max(0, Math.sin(rad));
            staerke = 0.45 + 0.55 * zumBetrachter;
            double seite = Math.cos(rad);
            double laenge = hoehe * 6 * Math.abs(seite);
            if (laenge > hoehe * 0.3) {
                double richtung = Math.signum(seite);
                double spreiz = hoehe * (0.08 + 0.25 * zumBetrachter);
                GeneralPath b = new GeneralPath();
                b.moveTo(p.getX(), p.getY() - hoehe * 0.01);
                b.lineTo(p.getX() + richtung * laenge, p.getY() - spreiz - hoehe * 0.04);
                b.lineTo(p.getX() + richtung * laenge, p.getY() + spreiz - hoehe * 0.04);
                b.lineTo(p.getX(), p.getY() + hoehe * 0.01);
                b.closePath();
                g.setPaint(new GradientPaint((float) p.getX(), 0, new Color(255, 236, 170, 150),
                                             (float) (p.getX() + richtung * laenge), 0, new Color(255, 236, 170, 0)));
                g.fill(b);
            }
        }
        float hof = (float) (hoehe * (0.12 + 0.25 * staerke));
        g.setPaint(new RadialGradientPaint(p, hof, new float[] {0f, 0.2f, 1f},
            new Color[] {new Color(255, 248, 220, (int) (255 * staerke)),
                         new Color(255, 230, 150, (int) (140 * staerke)),
                         new Color(255, 220, 140, 0)}));
        g.fill(new Ellipse2D.Double(p.getX() - hof, p.getY() - hof, 2 * hof, 2 * hof));
    }

    /** Kleines Haus mit Satteldach; Fuss unten links bei (x, fuss). */
    static void haus(Graphics2D g, Stimmung st, double x, double fuss, double breite, double tiefe,
                     Color wand, Color dachFarbe) {
        double h = breite * 0.55;
        g.setColor(st.ton(wand, tiefe));
        g.fill(new Rectangle2D.Double(x, fuss - h, breite, h));
        GeneralPath dach = new GeneralPath();
        dach.moveTo(x - breite * 0.06, fuss - h);
        dach.lineTo(x + breite / 2, fuss - h - breite * 0.42);
        dach.lineTo(x + breite * 1.06, fuss - h);
        dach.closePath();
        g.setColor(st.ton(dachFarbe, tiefe));
        g.fill(dach);
        Color fenster = st.istNacht() ? rgb(0xF5C66B) : st.ton(rgb(0x3A4450), tiefe);
        g.setColor(fenster);
        double fb = breite * 0.14;
        g.fill(new Rectangle2D.Double(x + breite * 0.15, fuss - h * 0.7, fb, fb));
        g.fill(new Rectangle2D.Double(x + breite * 0.7, fuss - h * 0.7, fb, fb));
        g.setColor(st.ton(rgb(0x4A3A30), tiefe));
        g.fill(new Rectangle2D.Double(x + breite * 0.44, fuss - h * 0.55, fb, h * 0.55));
    }

    // ------------------------------------------------------------------ Robben

    /**
     * Liegende Robbe. (x, y) = Bauchmitte am Boden, laenge in Pixeln.
     *
     * @param kegelrobbe groesser, dunkler, mit langer Schnauze; sonst Seehund mit Tupfen
     */
    static void robbe(Graphics2D g, Stimmung st, Random r, double x, double y, double laenge,
                      boolean nachRechts, boolean kegelrobbe, double tiefe) {
        AffineTransform alt = g.getTransform();
        g.translate(x, y);
        if (!nachRechts) {
            g.scale(-1, 1);
        }
        double L = laenge;
        double H = L * 0.30;

        // Schatten
        g.setColor(new Color(0, 0, 0, 55));
        g.fill(new Ellipse2D.Double(-L * 0.5, -H * 0.12, L * 1.05, H * 0.35));

        Area koerper = new Area(new Ellipse2D.Double(-L * 0.45, -H, L * 0.82, H));
        koerper.add(new Area(new Ellipse2D.Double(L * 0.18, -H * 1.25, L * 0.30, H * 0.95)));
        double kopfB = kegelrobbe ? L * 0.26 : L * 0.20;
        double kopfH = kegelrobbe ? L * 0.15 : L * 0.17;
        double kopfX = L * 0.33;
        double kopfY = -H * 1.45;
        koerper.add(new Area(new Ellipse2D.Double(kopfX, kopfY, kopfB, kopfH)));
        // Hinterflossen
        Shape flosse = new Ellipse2D.Double(-L * 0.58, -H * 0.45, L * 0.18, H * 0.28);
        koerper.add(new Area(AffineTransform.getRotateInstance(-0.35, -L * 0.48, -H * 0.3).createTransformedShape(flosse)));
        koerper.add(new Area(AffineTransform.getRotateInstance(0.25, -L * 0.48, -H * 0.3).createTransformedShape(flosse)));
        // flacher Bauch
        koerper.subtract(new Area(new Rectangle2D.Double(-L, 0, 2 * L, H)));

        Color basis = kegelrobbe ? rgb(0x5C6166) : rgb(0x8E8B80);
        Color bauch = kegelrobbe ? rgb(0x3E4246) : rgb(0x6A675E);
        Rectangle2D rahmen = koerper.getBounds2D();
        g.setPaint(new GradientPaint(0, (float) rahmen.getMinY(), st.ton(basis.brighter(), tiefe),
                                     0, (float) rahmen.getMaxY(), st.ton(bauch, tiefe)));
        g.fill(koerper);

        // Tupfen bzw. Flecken
        Shape altClip = g.getClip();
        g.clip(koerper);
        int flecken = kegelrobbe ? 9 : 26;
        Color fleck = kegelrobbe ? rgb(0x8C9196) : rgb(0x4E4C45);
        for (int i = 0; i < flecken; i++) {
            double fx = -L * 0.45 + r.nextDouble() * L * 0.8;
            double fy = -H * 1.2 + r.nextDouble() * H * 1.1;
            double fg = (kegelrobbe ? 0.05 + 0.06 * r.nextDouble() : 0.012 + 0.02 * r.nextDouble()) * L;
            g.setColor(alpha(st.ton(fleck, tiefe), kegelrobbe ? 110 : 150));
            g.fill(new Ellipse2D.Double(fx, fy, fg * 1.4, fg));
        }
        g.setClip(altClip);

        // Vorderflosse
        g.setColor(st.ton(bauch, tiefe));
        g.fill(new Ellipse2D.Double(L * 0.08, -H * 0.32, L * 0.16, H * 0.3));

        // Auge, Nase, Barthaare
        double augeX = kopfX + kopfB * 0.62;
        double augeY = kopfY + kopfH * 0.32;
        double auge = L * 0.035;
        g.setColor(st.ton(rgb(0x111111), tiefe));
        g.fill(new Ellipse2D.Double(augeX, augeY, auge, auge));
        g.setColor(new Color(255, 255, 255, 140));
        g.fill(new Ellipse2D.Double(augeX + auge * 0.55, augeY + auge * 0.15, auge * 0.3, auge * 0.3));
        g.setColor(st.ton(rgb(0x222222), tiefe));
        double nase = L * 0.02;
        g.fill(new Ellipse2D.Double(kopfX + kopfB - nase * 1.6, kopfY + kopfH * 0.45, nase, nase * 0.8));
        g.setStroke(new BasicStroke((float) Math.max(0.5, L * 0.004)));
        g.setColor(alpha(st.ton(rgb(0xE8E4D8), tiefe), 170));
        double sx = kopfX + kopfB * 0.92;
        double sy = kopfY + kopfH * 0.72;
        for (int i = -1; i <= 1; i++) {
            g.draw(new Line2D.Double(sx, sy, sx + L * 0.07, sy + i * L * 0.025));
        }
        g.setStroke(new BasicStroke(1f));
        g.setTransform(alt);
    }

    /** Robbenkopf, der aus dem Wasser schaut, mit Ringwellen. */
    static void robbenKopf(Graphics2D g, Stimmung st, double x, double y, double groesse, boolean kegelrobbe) {
        g.setStroke(new BasicStroke((float) Math.max(0.6, groesse * 0.04)));
        for (int i = 1; i <= 3; i++) {
            g.setColor(alpha(st.ton(rgb(0xDDE6EE)), 90 - i * 22));
            double rw = groesse * (0.9 + i * 0.7);
            g.draw(new Ellipse2D.Double(x - rw, y - rw * 0.18, 2 * rw, rw * 0.36));
        }
        g.setStroke(new BasicStroke(1f));
        Color c = kegelrobbe ? rgb(0x585C60) : rgb(0x7E7B70);
        g.setColor(st.ton(c));
        g.fill(new Ellipse2D.Double(x - groesse / 2, y - groesse * 0.9, groesse, groesse));
        g.setColor(st.ton(rgb(0x111111)));
        g.fill(new Ellipse2D.Double(x + groesse * 0.05, y - groesse * 0.6, groesse * 0.14, groesse * 0.14));
        g.fill(new Ellipse2D.Double(x + groesse * 0.38, y - groesse * 0.45, groesse * 0.08, groesse * 0.06));
    }

    // ------------------------------------------------------------------ Kutter

    /**
     * Fischkutter. (x, wasser) = Heck an der Wasserlinie, laenge in Pixeln.
     */
    static void kutter(Graphics2D g, Stimmung st, Random r, double x, double wasser, double laenge,
                       Color rumpfFarbe, boolean nachLinks, double tiefe) {
        AffineTransform alt = g.getTransform();
        g.translate(x, wasser);
        if (nachLinks) {
            g.translate(laenge, 0);
            g.scale(-1, 1);
        }
        double L = laenge;
        GeneralPath rumpf = new GeneralPath();
        rumpf.moveTo(0, -L * 0.10);
        rumpf.lineTo(L * 0.96, -L * 0.17);
        rumpf.quadTo(L * 0.98, L * 0.02, L * 0.84, L * 0.06);
        rumpf.lineTo(L * 0.08, L * 0.06);
        rumpf.quadTo(0, L * 0.03, 0, -L * 0.10);
        rumpf.closePath();

        // Spiegelung
        AffineTransform spiegel = AffineTransform.getScaleInstance(1, -0.7);
        spiegel.translate(0, -L * 0.08);
        g.setColor(alpha(st.ton(rumpfFarbe, tiefe), 70));
        g.fill(spiegel.createTransformedShape(rumpf));

        g.setColor(st.ton(rumpfFarbe, tiefe));
        g.fill(rumpf);
        Shape altClip = g.getClip();
        g.clip(rumpf);
        g.setColor(st.ton(rgb(0xF2F0EA), tiefe));
        g.fill(new Rectangle2D.Double(0, -L * 0.2, L, L * 0.065));
        g.setColor(st.ton(rgb(0x7A2620), tiefe));
        g.fill(new Rectangle2D.Double(0, L * 0.02, L, L * 0.06));
        g.setClip(altClip);

        // Ruderhaus
        Color weiss = st.ton(rgb(0xEDEBE5), tiefe);
        double hx = L * 0.22;
        double hb = L * 0.24;
        double hh = L * 0.17;
        double deck = -L * 0.12;
        g.setColor(weiss);
        g.fill(new Rectangle2D.Double(hx, deck - hh, hb, hh));
        g.setColor(st.ton(rgb(0x4A4A4A), tiefe));
        g.fill(new Rectangle2D.Double(hx - L * 0.01, deck - hh - L * 0.02, hb + L * 0.02, L * 0.025));
        Color fenster = st.istNacht() ? rgb(0xF6CF77) : st.ton(rgb(0x2E3A46), tiefe);
        g.setColor(fenster);
        for (int i = 0; i < 3; i++) {
            g.fill(new Rectangle2D.Double(hx + L * 0.025 + i * L * 0.07, deck - hh * 0.8, L * 0.05, hh * 0.35));
        }

        // Mast, Baum, Takelage, Wimpel
        double mx = L * 0.62;
        double mh = L * 0.62;
        g.setStroke(new BasicStroke((float) Math.max(1, L * 0.012)));
        g.setColor(st.ton(rgb(0x3A3A3A), tiefe));
        g.draw(new Line2D.Double(mx, deck, mx, deck - mh));
        g.draw(new Line2D.Double(mx - L * 0.12, deck - mh * 0.55, mx + L * 0.12, deck - mh * 0.55));
        g.setStroke(new BasicStroke((float) Math.max(0.5, L * 0.004)));
        g.draw(new Line2D.Double(mx, deck - mh, L * 0.95, deck - L * 0.04));
        g.draw(new Line2D.Double(mx, deck - mh, L * 0.05, deck + L * 0.01));
        g.draw(new Line2D.Double(mx - L * 0.12, deck - mh * 0.55, mx - L * 0.2, deck));
        GeneralPath wimpel = new GeneralPath();
        wimpel.moveTo(mx, deck - mh);
        wimpel.lineTo(mx - L * 0.09, deck - mh + L * 0.02);
        wimpel.lineTo(mx, deck - mh + L * 0.04);
        wimpel.closePath();
        g.setColor(st.ton(rgb(0xC8322A), tiefe));
        g.fill(wimpel);
        g.setStroke(new BasicStroke(1f));

        if (st.istNacht()) {
            Figuren.licht(g, new Point2D.Double(mx, deck - mh * 0.9), L * 0.12, new Color(255, 245, 220));
            Figuren.licht(g, new Point2D.Double(L * 0.95, deck - L * 0.06), L * 0.06, new Color(120, 255, 140));
        }
        g.setTransform(alt);
    }

    /** Dalben: Buendel aus drei Pfaehlen, Fuss bei (x, wasser). */
    static void dalben(Graphics2D g, Stimmung st, double x, double wasser, double hoehe, double tiefe) {
        double b = hoehe * 0.09;
        Color holz = st.ton(rgb(0x4B3A2C), tiefe);
        Color hell = st.ton(rgb(0x6E5844), tiefe);
        for (int i = -1; i <= 1; i++) {
            double px = x + i * b * 0.85;
            double ph = hoehe * (i == 0 ? 1.0 : 0.88);
            g.setPaint(new GradientPaint((float) (px - b / 2), 0, hell, (float) (px + b / 2), 0, holz));
            g.fill(new Rectangle2D.Double(px - b / 2, wasser - ph, b, ph));
            g.setColor(st.ton(rgb(0x2C2520), tiefe));
            g.fill(new Ellipse2D.Double(px - b / 2, wasser - ph - b * 0.15, b, b * 0.3));
        }
        g.setColor(st.ton(rgb(0x2D2D2D), tiefe));
        g.fill(new Rectangle2D.Double(x - b * 1.4, wasser - hoehe * 0.55, b * 2.8, b * 0.25));
        g.setColor(alpha(st.ton(rgb(0x2C3D2A), tiefe), 160));
        g.fill(new Rectangle2D.Double(x - b * 1.4, wasser - hoehe * 0.12, b * 2.8, hoehe * 0.12));
    }

    /** Lichtpunkt mit Hof. */
    static void licht(Graphics2D g, Point2D p, double radius, Color farbe) {
        float r = (float) Math.max(2, radius);
        g.setPaint(new RadialGradientPaint(p, r, new float[] {0f, 0.25f, 1f},
            new Color[] {alpha(farbe, 255), alpha(farbe, 110), alpha(farbe, 0)}));
        g.fill(new Ellipse2D.Double(p.getX() - r, p.getY() - r, 2 * r, 2 * r));
    }

    // -------------------------------------------------------------- Strandkorb

    /** Strandkorb von vorn; (x, boden) = Mitte unten, breite in Pixeln. */
    static void strandkorb(Graphics2D g, Stimmung st, double x, double boden, double breite,
                           Color streifen, double tiefe, double schattenRichtung) {
        double B = breite;
        double H = B * 1.3;
        double links = x - B / 2;

        // Schatten
        g.setColor(new Color(0, 0, 0, st.istNacht() ? 30 : 60));
        GeneralPath schatten = new GeneralPath();
        schatten.moveTo(links, boden);
        schatten.lineTo(links + B, boden);
        schatten.lineTo(links + B + schattenRichtung * B * 0.9, boden + B * 0.18);
        schatten.lineTo(links + schattenRichtung * B * 0.9, boden + B * 0.18);
        schatten.closePath();
        g.fill(schatten);

        // Korbgeflecht unten
        Color korb = st.ton(rgb(0xC8A26A), tiefe);
        Color korbDunkel = st.ton(rgb(0x8E6E42), tiefe);
        double unten = H * 0.42;
        g.setColor(korb);
        g.fill(new Rectangle2D.Double(links, boden - unten, B, unten));
        g.setColor(alpha(korbDunkel, 160));
        g.setStroke(new BasicStroke((float) Math.max(0.5, B * 0.012)));
        for (double y = boden - unten; y < boden; y += B * 0.06) {
            g.draw(new Line2D.Double(links, y, links + B, y));
        }

        // Haube mit Streifen
        GeneralPath haube = new GeneralPath();
        haube.moveTo(links, boden - unten);
        haube.lineTo(links, boden - H * 0.82);
        haube.quadTo(links + B / 2, boden - H * 1.12, links + B, boden - H * 0.82);
        haube.lineTo(links + B, boden - unten);
        haube.closePath();
        Shape altClip = g.getClip();
        g.setColor(st.ton(rgb(0xF4F1EA), tiefe));
        g.fill(haube);
        g.clip(haube);
        g.setColor(st.ton(streifen, tiefe));
        double sb = B / 9;
        for (int i = 0; i < 9; i += 2) {
            g.fill(new Rectangle2D.Double(links + i * sb, boden - H * 1.2, sb, H));
        }
        g.setClip(altClip);

        // Sitznische
        g.setColor(st.ton(rgb(0x3B3530), tiefe));
        double nb = B * 0.74;
        g.fill(new RoundRectangle2D.Double(x - nb / 2, boden - H * 0.78, nb, H * 0.42, B * 0.3, B * 0.3));
        g.setColor(st.ton(streifen.darker(), tiefe));
        g.fill(new Rectangle2D.Double(x - nb / 2, boden - H * 0.42, nb, H * 0.07));
        g.setColor(korbDunkel);
        g.draw(haube);
        g.setStroke(new BasicStroke(1f));
    }

    // ------------------------------------------------------------------ Moewen

    /**
     * Fliegende Moewe von vorn/seitlich; (x, y) = Koerpermitte, spanne = Fluegelspannweite.
     *
     * @param schlag Fluegelstellung -1 (unten) bis 1 (oben)
     * @param fern   nur dunkle Silhouette
     */
    static void moeweFliegend(Graphics2D g, Stimmung st, double x, double y, double spanne,
                              double schlag, boolean fern, double tiefe) {
        double S = spanne / 2;
        double hub = S * 0.35 * schlag;
        if (fern) {
            g.setStroke(new BasicStroke((float) Math.max(0.8, spanne * 0.05),
                                        BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
            g.setColor(alpha(st.ton(rgb(0x2B3036), tiefe), 200));
            GeneralPath m = new GeneralPath();
            m.moveTo(x - S, y + hub * 0.3);
            m.quadTo(x - S * 0.45, y - hub - S * 0.15, x, y);
            m.quadTo(x + S * 0.45, y - hub - S * 0.15, x + S, y + hub * 0.3);
            g.draw(m);
            g.setStroke(new BasicStroke(1f));
            return;
        }
        Color fluegel = st.ton(rgb(0xBFC7CF), tiefe);
        Color weiss = st.ton(rgb(0xFAFAF8), tiefe);
        Color schwarz = st.ton(rgb(0x1E1E1E), tiefe);
        for (int seite = -1; seite <= 1; seite += 2) {
            GeneralPath f = new GeneralPath();
            f.moveTo(x, y - S * 0.04);
            f.quadTo(x + seite * S * 0.35, y - hub - S * 0.22, x + seite * S * 0.55, y - hub * 0.9 - S * 0.12);
            f.quadTo(x + seite * S * 0.8, y - hub * 0.4, x + seite * S, y + S * 0.05 - hub * 0.1);
            f.quadTo(x + seite * S * 0.7, y - hub * 0.35 + S * 0.05, x + seite * S * 0.5, y - hub * 0.6 + S * 0.02);
            f.quadTo(x + seite * S * 0.25, y - hub * 0.2 + S * 0.08, x, y + S * 0.06);
            f.closePath();
            g.setColor(fluegel);
            g.fill(f);
            Shape altClip = g.getClip();
            g.clip(f);
            g.setColor(schwarz);
            double sx = seite > 0 ? x + S * 0.78 : x - S * 1.05;
            g.fill(new Rectangle2D.Double(sx, y - S, S * 0.27, S * 2));
            g.setClip(altClip);
        }
        g.setColor(weiss);
        g.fill(new Ellipse2D.Double(x - S * 0.1, y - S * 0.12, S * 0.2, S * 0.34));
        g.fill(new Ellipse2D.Double(x - S * 0.07, y - S * 0.2, S * 0.14, S * 0.14));
        g.setColor(st.ton(rgb(0xF2C230), tiefe));
        g.fill(new Ellipse2D.Double(x - S * 0.02, y - S * 0.1, S * 0.04, S * 0.07));
    }

    /** Stehende Silbermoewe im Profil, nach links blickend; (x, fuss) = Fuesse. */
    static void moeweStehend(Graphics2D g, Stimmung st, double x, double fuss, double hoehe) {
        double H = hoehe;
        Color weiss = st.ton(rgb(0xFBFBF9));
        Color schatten = st.ton(rgb(0xD9DDE0));
        Color grau = st.ton(rgb(0xA6B0B9));
        Color schwarz = st.ton(rgb(0x1C1C1C));
        Color gelb = st.ton(rgb(0xF3C531));
        Color rosa = st.ton(rgb(0xE3A99A));

        // Beine
        g.setStroke(new BasicStroke((float) Math.max(1, H * 0.025), BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
        g.setColor(rosa);
        g.draw(new Line2D.Double(x - H * 0.05, fuss, x - H * 0.02, fuss - H * 0.22));
        g.draw(new Line2D.Double(x + H * 0.06, fuss, x + H * 0.04, fuss - H * 0.22));
        g.setStroke(new BasicStroke(1f));

        // Koerper
        Ellipse2D koerper = new Ellipse2D.Double(x - H * 0.32, fuss - H * 0.62, H * 0.62, H * 0.42);
        g.setPaint(new GradientPaint(0, (float) (fuss - H * 0.62), weiss, 0, (float) (fuss - H * 0.2), schatten));
        g.fill(koerper);

        // Fluegel mit schwarzer Spitze und weissen Tupfen
        GeneralPath fluegel = new GeneralPath();
        fluegel.moveTo(x - H * 0.22, fuss - H * 0.58);
        fluegel.quadTo(x + H * 0.15, fuss - H * 0.66, x + H * 0.34, fuss - H * 0.46);
        fluegel.lineTo(x + H * 0.58, fuss - H * 0.36);
        fluegel.quadTo(x + H * 0.3, fuss - H * 0.28, x - H * 0.05, fuss - H * 0.36);
        fluegel.quadTo(x - H * 0.2, fuss - H * 0.42, x - H * 0.22, fuss - H * 0.58);
        fluegel.closePath();
        g.setColor(grau);
        g.fill(fluegel);
        Shape altClip = g.getClip();
        g.clip(fluegel);
        g.setColor(schwarz);
        g.fill(new Rectangle2D.Double(x + H * 0.33, fuss - H * 0.6, H * 0.4, H * 0.4));
        g.setClip(altClip);
        g.setColor(weiss);
        g.fill(new Ellipse2D.Double(x + H * 0.46, fuss - H * 0.42, H * 0.03, H * 0.02));
        g.fill(new Ellipse2D.Double(x + H * 0.38, fuss - H * 0.43, H * 0.025, H * 0.02));

        // Hals und Kopf
        g.setColor(weiss);
        g.fill(new Ellipse2D.Double(x - H * 0.36, fuss - H * 0.86, H * 0.24, H * 0.34));
        g.fill(new Ellipse2D.Double(x - H * 0.42, fuss - H * 0.95, H * 0.24, H * 0.2));

        // Schnabel mit rotem Fleck
        GeneralPath schnabel = new GeneralPath();
        schnabel.moveTo(x - H * 0.39, fuss - H * 0.86);
        schnabel.lineTo(x - H * 0.58, fuss - H * 0.85);
        schnabel.quadTo(x - H * 0.6, fuss - H * 0.82, x - H * 0.56, fuss - H * 0.81);
        schnabel.lineTo(x - H * 0.39, fuss - H * 0.81);
        schnabel.closePath();
        g.setColor(gelb);
        g.fill(schnabel);
        g.setColor(st.ton(rgb(0xD6332A)));
        g.fill(new Ellipse2D.Double(x - H * 0.53, fuss - H * 0.835, H * 0.03, H * 0.025));

        // Auge
        g.setColor(st.ton(rgb(0xE9D27A)));
        g.fill(new Ellipse2D.Double(x - H * 0.355, fuss - H * 0.905, H * 0.04, H * 0.04));
        g.setColor(schwarz);
        g.fill(new Ellipse2D.Double(x - H * 0.345, fuss - H * 0.895, H * 0.02, H * 0.02));
    }

}
