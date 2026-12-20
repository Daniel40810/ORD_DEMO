package com.dan.orddemo.generator.audio;

import java.util.Random;

/**
 * Kleine Bausteine der Klangsynthese: Filter, Rauschen, Huellkurven.
 */
final class Dsp {

    private Dsp() {
    }

    /** Tiefpass erster Ordnung. */
    static final class Tiefpass {
        private double a;
        private double y;

        Tiefpass(double grenze, int fs) {
            setze(grenze, fs);
        }

        void setze(double grenze, int fs) {
            a = 1.0 - StrictMath.exp(-2.0 * StrictMath.PI * grenze / fs);
        }

        double f(double x) {
            y += a * (x - y);
            return y;
        }
    }

    /** Bandpass zweiter Ordnung (RBJ, 0 dB Spitzenverstaerkung). */
    static final class Bandpass {
        private double b0, b2, a1, a2;
        private double x1, x2, y1, y2;

        Bandpass(double mitte, double guete, int fs) {
            setze(mitte, guete, fs);
        }

        void setze(double mitte, double guete, int fs) {
            double w0 = 2.0 * StrictMath.PI * StrictMath.min(mitte, fs * 0.45) / fs;
            double alpha = StrictMath.sin(w0) / (2.0 * guete);
            double a0 = 1.0 + alpha;
            b0 = alpha / a0;
            b2 = -alpha / a0;
            a1 = -2.0 * StrictMath.cos(w0) / a0;
            a2 = (1.0 - alpha) / a0;
        }

        double f(double x) {
            double y = b0 * x + b2 * x2 - a1 * y1 - a2 * y2;
            x2 = x1;
            x1 = x;
            y2 = y1;
            y1 = y;
            return y;
        }
    }

    /** Weisses Rauschen im Bereich -1 bis 1. */
    static double rauschen(Random r) {
        return r.nextDouble() * 2.0 - 1.0;
    }

    /** Weicher Uebergang 0 -> 1 zwischen a und b. */
    static double glatt(double a, double b, double x) {
        if (x <= a) {
            return 0;
        }
        if (x >= b) {
            return 1;
        }
        double t = (x - a) / (b - a);
        return t * t * (3 - 2 * t);
    }

    /** Anschlag-Halten-Abklingen-Huellkurve ueber die Zeit t (Sekunden) einer Note der Laenge dauer. */
    static double huelle(double t, double dauer, double anschlag, double abklingen) {
        if (t < 0 || t > dauer) {
            return 0;
        }
        double ein = anschlag <= 0 ? 1 : StrictMath.min(1, t / anschlag);
        double aus = abklingen <= 0 ? 1 : StrictMath.min(1, (dauer - t) / abklingen);
        return ein * aus;
    }

    /** Langsame Zufallsschwankung um 1 (Summe einiger Sinusse mit zufaelliger Phase). */
    static final class Schwankung {
        private final double[] frequenz = new double[4];
        private final double[] phase = new double[4];
        private final double tiefe;

        Schwankung(Random r, double grundfrequenz, double tiefe) {
            for (int i = 0; i < 4; i++) {
                frequenz[i] = grundfrequenz * (0.6 + 0.9 * r.nextDouble()) * (i + 1);
                phase[i] = r.nextDouble() * 2 * StrictMath.PI;
            }
            this.tiefe = tiefe;
        }

        double wert(double t) {
            double s = 0;
            for (int i = 0; i < 4; i++) {
                s += StrictMath.sin(2 * StrictMath.PI * frequenz[i] * t + phase[i]) / (i + 1);
            }
            return 1.0 + tiefe * s / 2.08;
        }
    }
}
