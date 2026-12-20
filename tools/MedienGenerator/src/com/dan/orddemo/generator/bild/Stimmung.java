package com.dan.orddemo.generator.bild;

import java.awt.Color;

import com.dan.orddemo.generator.Tageszeit;
import com.dan.orddemo.generator.Wetter;

/**
 * Farben und Licht einer Szene, abgeleitet aus Tageszeit und Wetter.
 */
final class Stimmung {

    final Tageszeit zeit;
    final Wetter wetter;

    final Color himmelOben;
    final Color himmelMitte;
    final Color himmelHorizont;
    final Color meerFern;
    final Color meerNah;
    final Color gestirn;
    final Color wolkeHell;
    final Color wolkeSchatten;
    final Color nebelFarbe;

    /** Helligkeit fuer Gegenstaende, 0 (Nacht) bis 1 (Mittag). */
    final double licht;
    /** Farbstich fuer Gegenstaende (Abendrot, Morgenlicht, Nachtblau). */
    final Color lichtFarbe;
    /** Anteil des Farbstichs, 0 bis 1. */
    final double stich;

    Stimmung(Tageszeit zeit, Wetter wetter) {
        this.zeit = zeit;
        this.wetter = wetter;

        Color o, m, h, mf, mn, g, wh, ws, lf;
        double li, st;
        switch (zeit) {
            case MORGEN:
                o = rgb(0x4A6FA5); m = rgb(0x9DB4D3); h = rgb(0xF6C9A8);
                mf = rgb(0x7E9DBA); mn = rgb(0x2F5470);
                g = rgb(0xFFE2B0); wh = rgb(0xFFE9DA); ws = rgb(0x9AA6C0);
                li = 0.85; lf = rgb(0xFFD6B0); st = 0.18;
                break;
            case MITTAG:
                o = rgb(0x2C68B0); m = rgb(0x6FA3D6); h = rgb(0xC6E2F5);
                mf = rgb(0x4C8DB5); mn = rgb(0x1D4A68);
                g = rgb(0xFFF8E3); wh = rgb(0xFFFFFF); ws = rgb(0xB9C6D2);
                li = 1.0; lf = rgb(0xFFFFFF); st = 0.0;
                break;
            case ABEND:
                o = rgb(0x2E2552); m = rgb(0xB8546B); h = rgb(0xF8B562);
                mf = rgb(0x8A5A6E); mn = rgb(0x2A2C4C);
                g = rgb(0xFFB55E); wh = rgb(0xFFC9A0); ws = rgb(0x6E4E73);
                li = 0.72; lf = rgb(0xFF9F5A); st = 0.28;
                break;
            default: // NACHT
                o = rgb(0x040817); m = rgb(0x0C1834); h = rgb(0x1E3360);
                mf = rgb(0x142443); mn = rgb(0x050A17);
                g = rgb(0xE9EDF7); wh = rgb(0x34405E); ws = rgb(0x121A2E);
                li = 0.28; lf = rgb(0x5068A8); st = 0.45;
                break;
        }

        Color nebel = mische(rgb(0xC9CFD4), h, 0.25);
        if (zeit == Tageszeit.NACHT) {
            nebel = rgb(0x2A3448);
        }

        switch (wetter) {
            case BEWOELKT:
                o = mische(o, rgb(0x8E9AA6), 0.25);
                m = mische(m, rgb(0xB5BEC7), 0.20);
                li *= 0.92;
                break;
            case NEBEL:
                o = mische(o, nebel, 0.70);
                m = mische(m, nebel, 0.80);
                h = mische(h, nebel, 0.85);
                mf = mische(mf, nebel, 0.70);
                mn = mische(mn, nebel, 0.45);
                wh = nebel;
                ws = nebel;
                li *= 0.85;
                st *= 0.4;
                break;
            case STURM:
                Color sturm = zeit == Tageszeit.NACHT ? rgb(0x10141C) : rgb(0x3B4249);
                o = mische(o, sturm, 0.80);
                m = mische(m, sturm, 0.70);
                h = mische(h, sturm.brighter(), zeit == Tageszeit.ABEND ? 0.30 : 0.55);
                mf = mische(mf, rgb(0x3E4C52), 0.65);
                mn = mische(mn, rgb(0x1E272B), 0.65);
                wh = mische(wh, rgb(0x6B737B), 0.75);
                ws = mische(ws, rgb(0x22272D), 0.80);
                li *= 0.62;
                st *= 0.5;
                break;
            default:
                break;
        }

        this.himmelOben = o;
        this.himmelMitte = m;
        this.himmelHorizont = h;
        this.meerFern = mf;
        this.meerNah = mn;
        this.gestirn = g;
        this.wolkeHell = wh;
        this.wolkeSchatten = ws;
        this.nebelFarbe = nebel;
        this.licht = li;
        this.lichtFarbe = lf;
        this.stich = st;
    }

    boolean istNacht() {
        return zeit == Tageszeit.NACHT;
    }

    boolean gestirnSichtbar() {
        return wetter != Wetter.STURM;
    }

    /** Wendet Licht, Farbstich und Nebel auf die Eigenfarbe eines Gegenstands an. */
    Color ton(Color c) {
        return ton(c, 1.0);
    }

    /**
     * Wie {@link #ton(Color)}; {@code tiefe} 0 (vorn) bis 1 (am Horizont)
     * verstaerkt den Nebel mit der Entfernung.
     */
    Color ton(Color c, double tiefe) {
        double l = licht;
        int r = (int) Math.round(c.getRed() * l);
        int g = (int) Math.round(c.getGreen() * l);
        int b = (int) Math.round(c.getBlue() * l);
        Color t = new Color(klemme(r), klemme(g), klemme(b), c.getAlpha());
        if (stich > 0) {
            Color f = new Color(
                klemme((int) (t.getRed() * lichtFarbe.getRed() / 255.0)),
                klemme((int) (t.getGreen() * lichtFarbe.getGreen() / 255.0)),
                klemme((int) (t.getBlue() * lichtFarbe.getBlue() / 255.0)), c.getAlpha());
            t = mischeAlpha(t, f, stich);
        }
        if (wetter == Wetter.NEBEL) {
            t = mischeAlpha(t, nebelFarbe, 0.25 + 0.6 * tiefe);
        } else if (wetter == Wetter.STURM) {
            t = mischeAlpha(t, rgb(0x3A4148), 0.15 + 0.3 * tiefe);
        } else {
            t = mischeAlpha(t, himmelHorizont, 0.35 * tiefe * tiefe);
        }
        return t;
    }

    // ------------------------------------------------------------------ Hilfen

    static Color rgb(int wert) {
        return new Color(wert);
    }

    static Color mische(Color a, Color b, double t) {
        t = Math.max(0, Math.min(1, t));
        return new Color(
            klemme((int) Math.round(a.getRed() + (b.getRed() - a.getRed()) * t)),
            klemme((int) Math.round(a.getGreen() + (b.getGreen() - a.getGreen()) * t)),
            klemme((int) Math.round(a.getBlue() + (b.getBlue() - a.getBlue()) * t)));
    }

    static Color mischeAlpha(Color a, Color b, double t) {
        Color m = mische(a, b, t);
        return new Color(m.getRed(), m.getGreen(), m.getBlue(), a.getAlpha());
    }

    static Color alpha(Color c, int a) {
        return new Color(c.getRed(), c.getGreen(), c.getBlue(), klemme(a));
    }

    static int klemme(int v) {
        return v < 0 ? 0 : (v > 255 ? 255 : v);
    }
}
