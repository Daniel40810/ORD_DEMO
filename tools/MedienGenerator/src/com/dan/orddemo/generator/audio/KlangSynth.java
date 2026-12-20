package com.dan.orddemo.generator.audio;

import java.util.Random;

import com.dan.orddemo.generator.AudioAuftrag;

/**
 * Erzeugt die Klaenge des Kuestenarchivs als Abtastwerte (-1 bis 1) je Kanal.
 * Alle Zufallswerte stammen aus dem festen Startwert des Auftrags. Gerechnet wird
 * mit StrictMath statt Math: Math.sin, exp, tanh ... duerfen je nach JVM im letzten
 * Bit abweichen, StrictMath ist ueberall bitgleich - so liefert jeder Rechner
 * dieselben Bytes.
 */
public final class KlangSynth {

    /** Zielspitzenwert nach dem Normieren (etwa -1 dBFS). */
    private static final double SPITZE = 0.89;

    private final Random r;
    private final int fs;
    private final int n;
    private final double[][] aus;

    /** Zeitpunkte (s) fuer Donner im Film; null = zufaellig wie im Klangarchiv. */
    private double[] ereignisse;

    private KlangSynth(AudioAuftrag a) {
        this(a.getStartwert(), a.getAbtastrate(), a.getEinzelwerte(), a.getKanaele());
    }

    private KlangSynth(long startwert, int fs, int n, int kanaele) {
        this.r = new Random(startwert);
        this.fs = fs;
        this.n = n;
        this.aus = new double[kanaele][n];
    }

    /**
     * Tonspur fuer einen Film. Beim Gewitter liegen die Donnerschlaege kurz nach
     * den angegebenen Blitzzeitpunkten.
     */
    public static double[][] fuerFilm(com.dan.orddemo.generator.Klang klang, long startwert, int fs,
                                      int kanaele, int werte, double[] blitze) {
        KlangSynth s = new KlangSynth(startwert, fs, werte, kanaele);
        switch (klang) {
            case WELLEN:   s.brandung(true); break;
            case BRANDUNG: s.brandung(false); break;
            case GEWITTER:
                s.ereignisse = new double[blitze.length];
                for (int i = 0; i < blitze.length; i++) {
                    s.ereignisse[i] = blitze[i] + 0.35;
                }
                s.regen(0.18, 50);
                s.gewitter();
                break;
            default: throw new IllegalArgumentException("Kein Filmton fuer " + klang);
        }
        s.normiere();
        return s.aus;
    }

    /** Abtastwerte je Kanal, normiert auf etwa -1 dBFS. */
    public static double[][] erzeuge(AudioAuftrag a) {
        KlangSynth s = new KlangSynth(a);
        switch (a.getKlang()) {
            case BRANDUNG:            s.brandung(false); break;
            case WELLEN:              s.brandung(true); break;
            case NEBELHORN:           s.nebelhorn(145, 145, 6.0, 2.6, true); break;
            case NEBELSIGNAL_ZWEITON: s.nebelhorn(210, 150, 5.0, 2.2, false); break;
            case NEBELSIGNAL:         s.nebelhorn(185, 185, 4.0, 1.4, false); break;
            case MOEWE_RUFE:          s.moewenRufe(); break;
            case MOEWE_LACHEN:        s.moewenLachen(); break;
            case MOEWE_KURZ:          s.moewe(0.4, 0.42, 1700, 2150, 1050, 1.0, 0.5); break;
            case SEEHUND:             s.seehunde(); break;
            case KEGELROBBE:          s.kegelrobben(); break;
            case GLOCKENBOJE:         s.glockenboje(); break;
            case KUTTERMOTOR:         s.kuttermotor(); break;
            case STURMWIND:           s.sturmwind(); break;
            case GEWITTER:            s.regen(0.18, 50); s.gewitter(); break;
            default:                  s.regen(0.35, 90); break;
        }
        s.normiere();
        return s.aus;
    }

    // ------------------------------------------------------------- Bausteine

    private int kanaele() {
        return aus.length;
    }

    private double dauer() {
        return (double) n / fs;
    }

    /** Addiert einen Wert mit Panorama (0 = links, 1 = rechts). */
    private void addiere(int i, double wert, double pan) {
        if (i < 0 || i >= n) {
            return;
        }
        if (kanaele() == 1) {
            aus[0][i] += wert;
        } else {
            aus[0][i] += wert * StrictMath.sqrt(1 - pan);
            aus[1][i] += wert * StrictMath.sqrt(pan);
        }
    }

    private void normiere() {
        double max = 1e-9;
        for (double[] k : aus) {
            for (double v : k) {
                max = StrictMath.max(max, StrictMath.abs(v));
            }
        }
        double f = SPITZE / max;
        for (double[] k : aus) {
            for (int i = 0; i < n; i++) {
                k[i] *= f;
            }
        }
    }

    /** Harmonischer Ton mit gleitender Frequenz; Obertonamplituden als Liste. */
    private void ton(double start, double laenge, double fStart, double fEnde, double gleitAb,
                     double[] obertoene, double amp, double vibrato, double vibTiefe,
                     double anschlag, double abklingen, double pan) {
        double phase = 0;
        int i0 = (int) (start * fs);
        int anz = (int) (laenge * fs);
        for (int k = 0; k < anz; k++) {
            double t = (double) k / fs;
            double gleit = Dsp.glatt(gleitAb * laenge, laenge, t);
            double f = fStart + (fEnde - fStart) * gleit;
            f *= 1.0 + vibTiefe * StrictMath.sin(2 * StrictMath.PI * vibrato * t);
            phase += 2 * StrictMath.PI * f / fs;
            double s = 0;
            for (int h = 0; h < obertoene.length; h++) {
                if (f * (h + 1) < fs * 0.45) {
                    s += obertoene[h] * StrictMath.sin((h + 1) * phase);
                }
            }
            addiere(i0 + k, s * amp * Dsp.huelle(t, laenge, anschlag, abklingen), pan);
        }
    }

    // ---------------------------------------------------------------- Meer

    private void brandung(boolean sanft) {
        double dauer = dauer();
        // Grundrauschen der fernen See
        for (int c = 0; c < kanaele(); c++) {
            Dsp.Tiefpass lp = new Dsp.Tiefpass(sanft ? 450 : 260, fs);
            Dsp.Schwankung sw = new Dsp.Schwankung(r, 0.05, 0.4);
            for (int i = 0; i < n; i++) {
                aus[c][i] += lp.f(Dsp.rauschen(r)) * (sanft ? 0.10 : 0.22) * sw.wert((double) i / fs);
            }
        }
        // einzelne Wellen
        double t = r.nextDouble() * 1.2;
        while (t < dauer) {
            double laenge = sanft ? 2.2 + 1.4 * r.nextDouble() : 4.5 + 3.0 * r.nextDouble();
            double staerke = sanft ? 0.30 + 0.25 * r.nextDouble() : 0.75 + 0.35 * r.nextDouble();
            double pan = 0.2 + 0.6 * r.nextDouble();
            double anstieg = sanft ? 0.35 : 0.22;
            int i0 = (int) (t * fs);
            int anz = (int) (laenge * fs);
            Dsp.Tiefpass[] lp = new Dsp.Tiefpass[kanaele()];
            for (int c = 0; c < lp.length; c++) {
                lp[c] = new Dsp.Tiefpass(400, fs);
            }
            for (int k = 0; k < anz && i0 + k < n; k++) {
                double u = (double) k / anz;
                double huelle = u < anstieg ? Dsp.glatt(0, anstieg, u) : StrictMath.exp(-(u - anstieg) * (sanft ? 3.0 : 2.4));
                if ((k & 31) == 0) {
                    double grenze = (sanft ? 600 : 350) + (sanft ? 2600 : 4200) * huelle;
                    for (Dsp.Tiefpass f : lp) {
                        f.setze(grenze, fs);
                    }
                }
                for (int c = 0; c < kanaele(); c++) {
                    double y = lp[c].f(Dsp.rauschen(r)) * huelle * staerke;
                    double gewicht = kanaele() == 1 ? 1 : (c == 0 ? 1.2 - pan * 0.8 : 0.4 + pan * 0.8);
                    aus[c][i0 + k] += y * gewicht;
                }
            }
            t += (sanft ? 2.6 + 1.8 * r.nextDouble() : 5.0 + 3.5 * r.nextDouble()) * 0.85;
        }
    }

    // -------------------------------------------------------- Nebelsignale

    /**
     * Nebelhorn bzw. Nebelsignal mit Nachhall.
     *
     * @param f0 Anfangsfrequenz; f1 Endfrequenz (Zweiton: tiefer)
     * @param takt Abstand der Signale in Sekunden; laenge Dauer eines Signals
     */
    private void nebelhorn(double f0, double f1, double takt, double laenge, boolean rauh) {
        double[] obertoene = rauh
            ? new double[] {1.0, 0.85, 0.7, 0.55, 0.42, 0.3, 0.22, 0.15, 0.1}
            : new double[] {1.0, 0.55, 0.35, 0.22, 0.12, 0.07};
        double t = 0.4;
        while (t + laenge < dauer()) {
            double gleitAb = f0 == f1 ? 1.0 : 0.55;
            ton(t, laenge, f0, f1, gleitAb, obertoene, 0.5, 4.5, 0.004, 0.15, 0.45, 0.5);
            // Nachhall: abgeschwaechte, verzoegerte Kopien
            ton(t + 0.38, laenge, f0, f1, gleitAb, obertoene, 0.16, 4.5, 0.004, 0.25, 0.8, 0.3);
            ton(t + 1.05, laenge, f0, f1, gleitAb, obertoene, 0.07, 4.5, 0.004, 0.35, 1.0, 0.7);
            t += takt;
        }
        // leises Wasser im Hintergrund
        for (int c = 0; c < kanaele(); c++) {
            Dsp.Tiefpass lp = new Dsp.Tiefpass(300, fs);
            for (int i = 0; i < n; i++) {
                aus[c][i] += lp.f(Dsp.rauschen(r)) * 0.05;
            }
        }
        // weich saettigen wie ein echtes Horn
        for (double[] k : aus) {
            for (int i = 0; i < n; i++) {
                k[i] = StrictMath.tanh(1.6 * k[i]);
            }
        }
    }

    // ------------------------------------------------------------- Moewen

    /** Ein Moewenruf: Glissando hinauf und wieder herab, obertonreich, etwas behaucht. */
    private void moewe(double start, double laenge, double fStart, double fSpitze, double fEnde,
                       double amp, double pan) {
        double phase = 0;
        int i0 = (int) (start * fs);
        int anz = (int) (laenge * fs);
        Dsp.Bandpass bp = new Dsp.Bandpass(fSpitze, 6, fs);
        for (int k = 0; k < anz; k++) {
            double u = (double) k / anz;
            double f = u < 0.25
                ? fStart + (fSpitze - fStart) * Dsp.glatt(0, 0.25, u)
                : fSpitze + (fEnde - fSpitze) * StrictMath.pow((u - 0.25) / 0.75, 0.8);
            phase += 2 * StrictMath.PI * f / fs;
            double s = 0;
            for (int h = 1; h <= 6; h++) {
                if (f * h < fs * 0.45) {
                    s += StrictMath.sin(h * phase) / StrictMath.pow(h, 1.1);
                }
            }
            if ((k & 63) == 0) {
                bp.setze(f, 6, fs);
            }
            s += bp.f(Dsp.rauschen(r)) * 0.8;
            double h = Dsp.huelle(u * laenge, laenge, 0.025, laenge * 0.45);
            addiere(i0 + k, s * amp * h * 0.35, pan);
        }
    }

    private void hintergrundWasser(double staerke) {
        for (int c = 0; c < kanaele(); c++) {
            Dsp.Tiefpass lp = new Dsp.Tiefpass(350, fs);
            Dsp.Schwankung sw = new Dsp.Schwankung(r, 0.12, 0.6);
            for (int i = 0; i < n; i++) {
                aus[c][i] += lp.f(Dsp.rauschen(r)) * staerke * sw.wert((double) i / fs);
            }
        }
    }

    private void moewenRufe() {
        hintergrundWasser(0.08);
        double t = 0.3;
        while (t < dauer() - 0.6) {
            double laenge = 0.28 + 0.2 * r.nextDouble();
            double f = 1500 + 400 * r.nextDouble();
            moewe(t, laenge, f, f * 1.25, f * 0.62, 0.6 + 0.4 * r.nextDouble(), r.nextDouble());
            t += laenge + (r.nextInt(3) == 0 ? 0.9 + r.nextDouble() : 0.12 + 0.2 * r.nextDouble());
        }
    }

    private void moewenLachen() {
        hintergrundWasser(0.06);
        double t = 0.3;
        while (t < dauer() - 1.5) {
            int rufe = 6 + r.nextInt(5);
            double abstand = 0.21;
            double f = 1450 + 150 * r.nextDouble();
            double pan = r.nextDouble();
            for (int i = 0; i < rufe && t < dauer() - 0.2; i++) {
                moewe(t, 0.11, f, f * 1.12, f * 0.85, 0.9, pan);
                t += abstand;
                abstand *= 0.93;
                f *= 0.975;
            }
            t += 0.8 + 0.8 * r.nextDouble();
        }
    }

    // ------------------------------------------------------------- Robben

    /** Stimme mit Formanten: harmonische Quelle durch zwei Bandpaesse. */
    private void stimme(double start, double laenge, double fStart, double fEnde, double vibrato,
                        double vibTiefe, double formant1, double formant2, double amp, double pan) {
        double phase = 0;
        int i0 = (int) (start * fs);
        int anz = (int) (laenge * fs);
        Dsp.Bandpass b1 = new Dsp.Bandpass(formant1, 4, fs);
        Dsp.Bandpass b2 = new Dsp.Bandpass(formant2, 5, fs);
        for (int k = 0; k < anz; k++) {
            double t = (double) k / fs;
            double f = fStart + (fEnde - fStart) * (t / laenge);
            f *= 1 + vibTiefe * StrictMath.sin(2 * StrictMath.PI * vibrato * t);
            phase += 2 * StrictMath.PI * f / fs;
            double quelle = 0;
            for (int h = 1; h <= 12; h++) {
                if (f * h < fs * 0.45) {
                    quelle += StrictMath.sin(h * phase) / h;
                }
            }
            double s = quelle * 0.25 + b1.f(quelle) * 1.6 + b2.f(quelle) * 1.1;
            addiere(i0 + k, s * amp * Dsp.huelle(t, laenge, 0.1, laenge * 0.35), pan);
        }
    }

    private void seehunde() {
        hintergrundWasser(0.07);
        double t = 0.4;
        while (t < dauer() - 1.5) {
            double laenge = 0.8 + 0.6 * r.nextDouble();
            double f = 430 + 120 * r.nextDouble();
            stimme(t, laenge, f, f * 0.82, 6 + 2 * r.nextDouble(), 0.03, 850, 1350, 0.5, r.nextDouble());
            t += laenge + 0.5 + 1.4 * r.nextDouble();
        }
    }

    private void kegelrobben() {
        brandungLeise();
        double t = 0.5;
        while (t < dauer() - 2.5) {
            double laenge = 1.8 + 1.0 * r.nextDouble();
            double f = 170 + 70 * r.nextDouble();
            stimme(t, laenge, f, f * 0.85, 3 + r.nextDouble(), 0.025, 520, 880, 0.45, r.nextDouble());
            if (r.nextBoolean()) {
                // zweite Robbe antwortet versetzt
                stimme(t + laenge * 0.5, laenge * 0.9, f * 1.3, f * 1.1, 3.5, 0.03, 600, 950, 0.3, r.nextDouble());
            }
            t += laenge + 0.6 + 1.2 * r.nextDouble();
        }
    }

    private void brandungLeise() {
        for (int c = 0; c < kanaele(); c++) {
            Dsp.Tiefpass lp = new Dsp.Tiefpass(500, fs);
            Dsp.Schwankung sw = new Dsp.Schwankung(r, 0.15, 0.8);
            for (int i = 0; i < n; i++) {
                aus[c][i] += lp.f(Dsp.rauschen(r)) * 0.08 * sw.wert((double) i / fs);
            }
        }
    }

    // ------------------------------------------------------------- Hafen

    private void glockenboje() {
        brandungLeise();
        double[] verhaeltnis = {0.5, 1.0, 1.183, 1.506, 2.0, 2.514, 2.662, 3.011, 4.166};
        double[] staerke = {0.35, 1.0, 0.6, 0.4, 0.5, 0.25, 0.2, 0.15, 0.1};
        double[] abkling = {6.0, 4.0, 3.0, 2.5, 2.0, 1.5, 1.2, 1.0, 0.7};
        double grund = 520;
        double t = 0.3;
        while (t < dauer() - 0.5) {
            double kraft = 0.5 + 0.5 * r.nextDouble();
            double pan = 0.35 + 0.3 * r.nextDouble();
            int i0 = (int) (t * fs);
            int anz = StrictMath.min(n - i0, (int) (6.0 * fs));
            for (int k = 0; k < anz; k++) {
                double tt = (double) k / fs;
                double s = 0;
                for (int p = 0; p < verhaeltnis.length; p++) {
                    double f = grund * verhaeltnis[p];
                    if (f < fs * 0.45) {
                        s += staerke[p] * StrictMath.exp(-tt / abkling[p]) * StrictMath.sin(2 * StrictMath.PI * f * tt);
                    }
                }
                double klick = tt < 0.004 ? Dsp.rauschen(r) * (1 - tt / 0.004) * 0.6 : 0;
                addiere(i0 + k, (s * 0.25 + klick) * kraft, pan);
            }
            t += r.nextInt(4) == 0 ? 0.25 + 0.1 * r.nextDouble() : 1.3 + 2.0 * r.nextDouble();
        }
    }

    private void kuttermotor() {
        double dauer = dauer();
        double takt = 1.0 / 7.4;
        double t = 0;
        Dsp.Tiefpass lpKlopf = new Dsp.Tiefpass(420, fs);
        while (t < dauer) {
            double vorbei = Dsp.glatt(0, dauer * 0.45, t) * (1 - Dsp.glatt(dauer * 0.6, dauer, t));
            double lautstaerke = 0.15 + 0.85 * vorbei;
            int i0 = (int) (t * fs);
            int anz = (int) (0.09 * fs);
            for (int k = 0; k < anz && i0 + k < n; k++) {
                double tt = (double) k / fs;
                double bum = StrictMath.sin(2 * StrictMath.PI * 58 * tt) * StrictMath.exp(-tt / 0.035);
                double zisch = lpKlopf.f(Dsp.rauschen(r)) * StrictMath.exp(-tt / 0.018) * 1.4;
                addiere(i0 + k, (bum + zisch) * 0.5 * lautstaerke, 0.5);
            }
            t += takt * (0.97 + 0.06 * r.nextDouble());
        }
        // Plaetschern an der Bordwand
        Dsp.Bandpass bp = new Dsp.Bandpass(650, 1.2, fs);
        Dsp.Schwankung sw = new Dsp.Schwankung(r, 0.7, 0.9);
        for (int i = 0; i < n; i++) {
            addiere(i, bp.f(Dsp.rauschen(r)) * 0.12 * sw.wert((double) i / fs), 0.5);
        }
    }

    // ------------------------------------------------------------ Wetter

    private void sturmwind() {
        for (int c = 0; c < kanaele(); c++) {
            Dsp.Tiefpass lp = new Dsp.Tiefpass(1100, fs);
            Dsp.Bandpass heulen = new Dsp.Bandpass(400, 14, fs);
            Dsp.Schwankung boeen = new Dsp.Schwankung(r, 0.11, 0.85);
            Dsp.Schwankung tonhoehe = new Dsp.Schwankung(r, 0.07, 0.6);
            for (int i = 0; i < n; i++) {
                double t = (double) i / fs;
                double b = StrictMath.max(0.05, boeen.wert(t));
                if ((i & 63) == 0) {
                    heulen.setze(330 + 260 * tonhoehe.wert(t) * b, 14, fs);
                }
                double x = Dsp.rauschen(r);
                aus[c][i] += lp.f(x) * 0.35 * b + heulen.f(x) * 2.2 * b * b;
            }
        }
    }

    /** Regen: Rauschen im Hochtonbereich und einzelne Tropfen. */
    private void regen(double staerke, int tropfenJeSekunde) {
        for (int c = 0; c < kanaele(); c++) {
            Dsp.Tiefpass hoch = new Dsp.Tiefpass(StrictMath.min(5000, fs * 0.4), fs);
            Dsp.Tiefpass tief = new Dsp.Tiefpass(700, fs);
            for (int i = 0; i < n; i++) {
                double x = Dsp.rauschen(r);
                aus[c][i] += (hoch.f(x) - tief.f(x)) * staerke;
            }
        }
        int tropfen = (int) (dauer() * tropfenJeSekunde);
        for (int k = 0; k < tropfen; k++) {
            int i0 = r.nextInt(n);
            double f = StrictMath.min(fs * 0.4, 1800 + 3000 * r.nextDouble());
            double amp = 0.05 + 0.1 * r.nextDouble();
            double pan = r.nextDouble();
            int anz = (int) (0.012 * fs);
            for (int j = 0; j < anz; j++) {
                double tt = (double) j / fs;
                addiere(i0 + j, StrictMath.sin(2 * StrictMath.PI * f * tt) * StrictMath.exp(-tt / 0.0025) * amp, pan);
            }
        }
    }

    private void gewitter() {
        double[] zeitpunkte = ereignisse != null ? ereignisse
            : new double[] {1.5 + r.nextDouble(), 7.5 + r.nextDouble() * 1.5, 12.5 + r.nextDouble() * 2};
        for (double t0 : zeitpunkte) {
            if (ereignisse == null ? t0 > dauer() - 3 : t0 >= dauer()) {
                continue;
            }
            double pan = 0.2 + 0.6 * r.nextDouble();
            // Krachen
            Dsp.Tiefpass lpKrach = new Dsp.Tiefpass(3000, fs);
            int i0 = (int) (t0 * fs);
            int anz = (int) (0.25 * fs);
            for (int k = 0; k < anz; k++) {
                double tt = (double) k / fs;
                addiere(i0 + k, lpKrach.f(Dsp.rauschen(r)) * StrictMath.exp(-tt / 0.06) * 1.4, pan);
            }
            // Grollen
            Dsp.Tiefpass lp1 = new Dsp.Tiefpass(140, fs);
            Dsp.Tiefpass lp2 = new Dsp.Tiefpass(140, fs);
            Dsp.Schwankung sw = new Dsp.Schwankung(r, 1.3, 0.9);
            int start = i0 + (int) (0.08 * fs);
            int laenge = (int) ((4.5 + 1.5 * r.nextDouble()) * fs);
            for (int k = 0; k < laenge; k++) {
                double tt = (double) k / fs;
                double h = Dsp.glatt(0, 0.35, tt) * StrictMath.exp(-tt / 1.6) * StrictMath.max(0, sw.wert(tt));
                addiere(start + k, lp2.f(lp1.f(Dsp.rauschen(r))) * h * 9.0, pan);
            }
        }
    }
}
