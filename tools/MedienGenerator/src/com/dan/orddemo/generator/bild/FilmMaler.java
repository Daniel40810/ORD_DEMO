package com.dan.orddemo.generator.bild;

import java.awt.BasicStroke;
import java.awt.Color;
import java.awt.Graphics2D;
import java.awt.RenderingHints;
import java.awt.geom.AffineTransform;
import java.awt.geom.GeneralPath;
import java.awt.image.BufferedImage;
import java.io.IOException;
import java.util.Random;

import com.dan.orddemo.generator.BildAuftrag;
import com.dan.orddemo.generator.VideoAuftrag;

import static com.dan.orddemo.generator.bild.Stimmung.alpha;
import static com.dan.orddemo.generator.bild.Stimmung.rgb;

/**
 * Malt die Einzelbilder eines Films. Der Hintergrund kommt vom SzenenMaler
 * (meist einmal gemalt), die Bewegung zeichnet der FilmMaler je Bild darueber.
 * Die Bilder werden einzeln an einen Empfaenger gereicht, damit nie der ganze
 * Film im Speicher liegt.
 */
public final class FilmMaler {

    /** Nimmt die fertigen Einzelbilder entgegen. */
    public interface Empfaenger {
        void bild(int nummer, BufferedImage bild) throws IOException;
    }

    /** Zeitpunkte der Blitze im Gewitterfilm (Sekunden) - der Ton richtet den Donner danach aus. */
    private static final double[] BLITZE = {1.3, 4.4, 6.6};

    private FilmMaler() {
    }

    /** Blitzzeitpunkte eines Films (leer, wenn er keine Blitze hat). */
    public static double[] blitze(VideoAuftrag a) {
        return a.getFilm() == com.dan.orddemo.generator.Film.GEWITTER ? BLITZE.clone() : new double[0];
    }

    public static void male(VideoAuftrag a, Empfaenger e) throws IOException {
        switch (a.getFilm()) {
            case LEUCHTFEUER: leuchtfeuer(a, e); break;
            case BRANDUNG:    brandung(a, e); break;
            case MOEWEN:      moewen(a, e); break;
            case KUTTER:      kutter(a, e); break;
            case GEWITTER:    gewitter(a, e); break;
            default:          robbenZoom(a, e); break;
        }
    }

    // ------------------------------------------------------------ Hilfen

    private static BufferedImage kopie(BufferedImage b) {
        BufferedImage k = new BufferedImage(b.getWidth(), b.getHeight(), BufferedImage.TYPE_INT_RGB);
        int[] px = b.getRGB(0, 0, b.getWidth(), b.getHeight(), null, 0, b.getWidth());
        k.setRGB(0, 0, b.getWidth(), b.getHeight(), px, 0, b.getWidth());
        return k;
    }

    private static Graphics2D zeichner(BufferedImage b) {
        Graphics2D g = b.createGraphics();
        g.setRenderingHint(RenderingHints.KEY_ANTIALIASING, RenderingHints.VALUE_ANTIALIAS_ON);
        g.setRenderingHint(RenderingHints.KEY_RENDERING, RenderingHints.VALUE_RENDER_QUALITY);
        g.setRenderingHint(RenderingHints.KEY_STROKE_CONTROL, RenderingHints.VALUE_STROKE_PURE);
        g.setRenderingHint(RenderingHints.KEY_INTERPOLATION, RenderingHints.VALUE_INTERPOLATION_BILINEAR);
        return g;
    }

    /** Legt die Ebene ueber das Bild, aber nur an den Stellen der Maske (Zeilen ab y0). */
    private static void mitMaske(BufferedImage bild, BufferedImage ebene, boolean[][] maske, int y0) {
        for (int y = 0; y < maske.length; y++) {
            for (int x = 0; x < maske[y].length; x++) {
                if (!maske[y][x]) {
                    continue;
                }
                int e = ebene.getRGB(x, y0 + y);
                int a = e >>> 24;
                if (a == 0) {
                    continue;
                }
                int p = bild.getRGB(x, y0 + y);
                int rr = (((e >> 16) & 0xFF) * a + ((p >> 16) & 0xFF) * (255 - a)) / 255;
                int gg = (((e >> 8) & 0xFF) * a + ((p >> 8) & 0xFF) * (255 - a)) / 255;
                int bb = ((e & 0xFF) * a + (p & 0xFF) * (255 - a)) / 255;
                bild.setRGB(x, y0 + y, (rr << 16) | (gg << 8) | bb);
            }
        }
    }

    private static double glatt(double t) {
        t = Math.max(0, Math.min(1, t));
        return t * t * (3 - 2 * t);
    }

    private static Stimmung stimmung(VideoAuftrag a) {
        return new Stimmung(a.getTageszeit(), a.getWetter());
    }

    /** Eine Moewe auf ihrer Bahn: Flug quer durchs Bild mit Auf und Ab und Fluegelschlag. */
    private static void moewe(Graphics2D g, Stimmung st, double t, double x0, double y0, double vx,
                              double hub, double spanne, double schlagFrequenz, double phase, boolean fern,
                              double tiefe) {
        double x = x0 + vx * t;
        double y = y0 + hub * Math.sin(2 * Math.PI * 0.35 * t + phase);
        double schlag = Math.sin(2 * Math.PI * schlagFrequenz * t + phase);
        Figuren.moeweFliegend(g, st, x, y, spanne, schlag, fern, tiefe);
    }

    // ------------------------------------------------------- Leuchtfeuer

    /** Jedes Bild neu gemalt; das Feuer dreht sich alle vier Sekunden einmal. */
    private static void leuchtfeuer(VideoAuftrag a, Empfaenger e) throws IOException {
        BildAuftrag szene = a.szene(a.getBreite(), a.getHoehe());
        for (int i = 0; i < a.getEinzelbilder(); i++) {
            double t = (double) i / a.getBildrate();
            double phase = (t / 4.0) % 1.0;
            e.bild(i, SzenenMaler.filmbild(szene, phase));
        }
    }

    // ---------------------------------------------------------- Brandung

    /** Breites Strandbild, Kamera schwenkt; Brandungslinien laufen auf den Strand zu. */
    private static void brandung(VideoAuftrag a, Empfaenger e) throws IOException {
        int w = a.getBreite();
        int h = a.getHoehe();
        int pw = w * 2;
        BufferedImage pano = SzenenMaler.filmbild(a.szene(pw, h), Double.NaN);
        Stimmung st = stimmung(a);
        double s = Math.min(pw, h) / 720.0;
        double horizont = h * 0.44;
        double ufer = h * 0.6;
        int linien = 5;
        double periode = 2.6;
        // Maske: nur dort Schaum, wo im Hintergrund Wasser ist (nicht ueber den Duenen)
        int y0 = (int) horizont;
        int y1 = Math.min(h, (int) Math.round(ufer + h * 0.03));
        boolean[][] wasser = new boolean[y1 - y0][pw];
        for (int y = y0; y < y1; y++) {
            int probeY = Math.min(y, (int) ufer - 2);
            for (int x = 0; x < pw; x++) {
                int p = pano.getRGB(x, probeY);
                wasser[y - y0][x] = (p & 0xFF) > ((p >> 16) & 0xFF) + 15;
            }
        }
        for (int i = 0; i < a.getEinzelbilder(); i++) {
            double t = (double) i / a.getBildrate();
            BufferedImage b = kopie(pano);
            BufferedImage schaum = new BufferedImage(pw, h, BufferedImage.TYPE_INT_ARGB);
            Graphics2D g = zeichner(schaum);
            for (int k = 0; k < linien; k++) {
                double p = (t / periode + (double) k / linien) % 1.0;
                double y = horizont + (ufer - horizont) * (0.2 + 0.8 * Math.pow(p, 1.6));
                double amp = h * (0.002 + 0.006 * p);
                int deckung = (int) (40 + 170 * Math.pow(Math.sin(Math.PI * p), 0.8));
                g.setStroke(new BasicStroke((float) Math.max(1, (0.8 + 2.4 * p) * s * 2),
                                            BasicStroke.CAP_ROUND, BasicStroke.JOIN_ROUND));
                g.setColor(alpha(st.ton(rgb(0xF4F7F7)), deckung));
                GeneralPath linie = new GeneralPath();
                linie.moveTo(0, y);
                for (double x = 0; x <= pw; x += 12) {
                    linie.lineTo(x, y + amp * Math.sin(x / (40 + 30 * k) + k * 1.9 + t * 0.8));
                }
                g.draw(linie);
            }
            // Schwall: auflaufendes Wasser am Ufer
            double schwall = 0.5 + 0.5 * Math.sin(2 * Math.PI * t / periode);
            g.setColor(alpha(st.ton(rgb(0xE8EEF0)), (int) (60 + 80 * schwall)));
            g.fillRect(0, (int) ufer, pw, (int) Math.round(h * (0.006 + 0.02 * schwall)));
            g.dispose();
            mitMaske(b, schaum, wasser, y0);

            double schwenk = (pw - w) * glatt(t / a.getDauer());
            BufferedImage bild = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
            Graphics2D z = zeichner(bild);
            z.drawImage(b, AffineTransform.getTranslateInstance(-schwenk, 0), null);
            moewe(z, st, t, w * 1.05, h * 0.22, -w * 0.16, h * 0.02, w * 0.09, 2.4, 0.0, false, 0.1);
            moewe(z, st, t, -w * 0.1, h * 0.12, w * 0.11, h * 0.015, w * 0.05, 3.0, 1.3, true, 0.5);
            z.dispose();
            e.bild(i, bild);
        }
    }

    // ------------------------------------------------------------ Moewen

    private static void moewen(VideoAuftrag a, Empfaenger e) throws IOException {
        int w = a.getBreite();
        int h = a.getHoehe();
        BufferedImage hg = SzenenMaler.filmbild(a.szene(w, h), Double.NaN);
        Stimmung st = stimmung(a);
        Random r = new Random(a.getStartwert());
        int anzahl = 6;
        double[][] bahn = new double[anzahl][];
        for (int k = 0; k < anzahl; k++) {
            double tiefe = (double) k / anzahl;                 // 0 = vorn, gross
            double spanne = w * (0.16 - 0.12 * tiefe);
            boolean rechts = r.nextBoolean();
            double vx = (rechts ? 1 : -1) * w * (0.05 + 0.08 * r.nextDouble()) * (1 - 0.5 * tiefe);
            double x0 = w * (0.1 + 0.8 * r.nextDouble());
            double y0 = h * (0.12 + 0.3 * r.nextDouble());
            bahn[k] = new double[] {x0, y0, vx, h * (0.01 + 0.03 * r.nextDouble()), spanne,
                                    2.2 + 1.2 * r.nextDouble(), r.nextDouble() * 6.28, tiefe};
        }
        for (int i = 0; i < a.getEinzelbilder(); i++) {
            double t = (double) i / a.getBildrate();
            BufferedImage b = kopie(hg);
            Graphics2D g = zeichner(b);
            for (int k = anzahl - 1; k >= 0; k--) {
                double[] m = bahn[k];
                boolean fern = m[4] < w * 0.06;
                moewe(g, st, t, m[0], m[1], m[2], m[3], m[4], m[5], m[6], fern, m[7] * 0.5);
            }
            g.dispose();
            e.bild(i, b);
        }
    }

    // ------------------------------------------------------------ Kutter

    /** Ein Kutter legt an der Mole ab und laeuft beschleunigend nach rechts aus. */
    private static void kutter(VideoAuftrag a, Empfaenger e) throws IOException {
        int w = a.getBreite();
        int h = a.getHoehe();
        BufferedImage hg = SzenenMaler.filmbild(a.szene(w, h), Double.NaN);
        Stimmung st = stimmung(a);
        double laenge = w * 0.34;
        double wasser = h * 0.88;
        Color rumpf = rgb(0x2F5D8A);
        for (int i = 0; i < a.getEinzelbilder(); i++) {
            double t = (double) i / a.getBildrate();
            double u = t / a.getDauer();
            double x = w * 0.4 + w * 0.8 * u * u;
            double wy = wasser + h * 0.004 * Math.sin(2 * Math.PI * t / 1.7);
            BufferedImage b = kopie(hg);
            Graphics2D g = zeichner(b);
            // Heckwelle hinter dem Heck (links), waechst mit der Fahrt
            double fahrt = Math.min(1, u * 2.5);
            g.setStroke(new BasicStroke((float) Math.max(1, h * 0.004), BasicStroke.CAP_ROUND,
                                        BasicStroke.JOIN_ROUND));
            for (int k = 0; k < 3; k++) {
                double l = laenge * (0.3 + 0.5 * fahrt) * (1 - k * 0.25);
                double spreiz = h * (0.006 + 0.012 * k) * fahrt;
                g.setColor(alpha(st.ton(rgb(0xF2F6F7)), (int) (160 * fahrt * (1 - k * 0.3))));
                GeneralPath welle = new GeneralPath();
                welle.moveTo(x, wy - h * 0.002);
                welle.quadTo(x - l * 0.5, wy - spreiz * 0.4, x - l, wy - spreiz);
                welle.moveTo(x, wy + h * 0.002);
                welle.quadTo(x - l * 0.5, wy + spreiz * 0.6, x - l, wy + spreiz * 1.4);
                g.draw(welle);
            }
            Figuren.kutter(g, st, new Random(a.getStartwert() + 77), x, wy, laenge, rumpf, false, 0.0);
            Figuren.dalben(g, st, w * 0.62, h * 0.98, h * 0.3, 0.0);
            g.dispose();
            e.bild(i, b);
        }
    }

    // ---------------------------------------------------------- Gewitter

    private static void gewitter(VideoAuftrag a, Empfaenger e) throws IOException {
        int w = a.getBreite();
        int h = a.getHoehe();
        BufferedImage hg = SzenenMaler.filmbild(a.szene(w, h), Double.NaN);
        double s = Math.min(w, h) / 720.0;
        double horizont = h * 0.78;
        int[] aufhellung = {120, 35, 85, 15};
        Color regen = rgb(0x9AA7C0);
        for (int i = 0; i < a.getEinzelbilder(); i++) {
            double t = (double) i / a.getBildrate();
            BufferedImage b = kopie(hg);
            Graphics2D g = zeichner(b);
            for (int k = 0; k < BLITZE.length; k++) {
                int seit = (int) Math.floor((t - BLITZE[k]) * a.getBildrate() + 1e-9);
                if (seit >= 0 && seit < aufhellung.length) {
                    g.setColor(new Color(225, 230, 255, aufhellung[seit]));
                    g.fillRect(0, 0, w, h);
                    if (seit < 3) {
                        Random rb = new Random(a.getStartwert() * 13 + k);
                        double bx = w * (0.2 + 0.6 * rb.nextDouble());
                        Landschaft.blitz(g, rb, bx, h * 0.15, horizont, s, w, h);
                    }
                }
            }
            Landschaft.regen(g, new Random(a.getStartwert() * 31 + i), w, h, s, regen);
            g.dispose();
            e.bild(i, b);
        }
    }

    // -------------------------------------------------------- Robbenzoom

    /** Grosses Bild einmal gemalt, dann langsame Fahrt auf die Sandbank. */
    private static void robbenZoom(VideoAuftrag a, Empfaenger e) throws IOException {
        int w = a.getBreite();
        int h = a.getHoehe();
        int fw = w * 2;
        int fh = h * 2;
        BufferedImage gross = SzenenMaler.filmbild(a.szene(fw, fh), Double.NaN);
        double zielX = fw * 0.5;
        double zielY = fh * 0.74;
        for (int i = 0; i < a.getEinzelbilder(); i++) {
            double u = glatt((double) i / (a.getEinzelbilder() - 1));
            double anteil = 1.0 - 0.45 * u;                 // sichtbarer Anteil des grossen Bildes
            double bw = fw * anteil;
            double bh = fh * anteil;
            double mx = fw / 2.0 + (zielX - fw / 2.0) * u;
            double my = fh / 2.0 + (zielY - fh / 2.0) * u;
            double x0 = Math.max(0, Math.min(fw - bw, mx - bw / 2));
            double y0 = Math.max(0, Math.min(fh - bh, my - bh / 2));
            double faktor = w / bw;
            BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
            Graphics2D g = zeichner(b);
            AffineTransform tf = AffineTransform.getScaleInstance(faktor, faktor);
            tf.translate(-x0, -y0);
            g.drawImage(gross, tf, null);
            g.dispose();
            e.bild(i, b);
        }
    }
}
