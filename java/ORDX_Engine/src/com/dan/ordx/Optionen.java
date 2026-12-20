package com.dan.ordx;

import java.util.Locale;

/**
 * Optionen einer Analyse, als Text uebergeben, z. B.
 * {@code "tiefe=voll; pruefsumme=ja; art=BILD"}.
 *
 * tiefe       STRUKTUR (Standard): Kopf, Blockfolge, Laengen, Pruefsummen und
 *             Endmarken des Formats - VOLL: zusaetzlich vollstaendig dekodieren;
 *             bei verlustfreien Bildern mit Pixel-Pruefsumme (pixel_sha256)
 * pruefsumme  ja: SHA-256 ueber den ganzen Inhalt
 * art         erwartete Medienart; ein anderer Inhalt ist ein FEHLER
 *             (DOKUMENT nimmt jeden Inhalt, wie ORDDoc)
 */
public final class Optionen {

    /** Pruefumfang. */
    public enum Tiefe {
        STRUKTUR, VOLL;

        /** Wie Art.aus: ohne valueOf (Reflexion scheitert in der OJVM). */
        static Tiefe aus(String name) {
            String n = name.trim().toUpperCase(Locale.ROOT);
            for (Tiefe t : values()) {
                if (t.name().equals(n)) {
                    return t;
                }
            }
            throw new IllegalArgumentException("Unbekannte Tiefe: " + name);
        }
    }

    private Tiefe tiefe = Tiefe.STRUKTUR;
    private boolean pruefsumme;
    private Art art;

    public static Optionen standard() {
        return new Optionen();
    }

    /** Liest "schluessel=wert; ..." ohne Ruecksicht auf Gross-/Kleinschreibung. */
    public static Optionen aus(String text) {
        Optionen o = new Optionen();
        if (text == null) {
            return o;
        }
        for (String teil : text.split("[;,]")) {
            int p = teil.indexOf('=');
            if (p < 0) {
                continue;
            }
            String k = teil.substring(0, p).trim().toLowerCase(Locale.ROOT);
            String w = teil.substring(p + 1).trim();
            switch (k) {
                case "tiefe":
                    try {
                        o.tiefe = Tiefe.aus(w);
                    } catch (IllegalArgumentException e) {
                        throw new IllegalArgumentException("tiefe=" + w + " (erlaubt: struktur, voll)");
                    }
                    break;
                case "pruefsumme":
                    o.pruefsumme = ja(w);
                    break;
                case "art":
                    try {
                        o.art = Art.aus(w);
                    } catch (IllegalArgumentException e) {
                        throw new IllegalArgumentException("art=" + w + " (erlaubt: BILD, AUDIO, VIDEO, DOKUMENT)");
                    }
                    break;
                default:
                    throw new IllegalArgumentException("Unbekannte Option: " + k);
            }
        }
        return o;
    }

    private static boolean ja(String w) {
        String s = w.toLowerCase(Locale.ROOT);
        return s.equals("ja") || s.equals("true") || s.equals("1") || s.equals("yes");
    }

    public Tiefe tiefe() {
        return tiefe;
    }

    public boolean pruefsumme() {
        return pruefsumme;
    }

    public Art art() {
        return art;
    }

    public Optionen tiefe(Tiefe t) {
        this.tiefe = t;
        return this;
    }

    public Optionen pruefsumme(boolean p) {
        this.pruefsumme = p;
        return this;
    }

    public Optionen art(Art a) {
        this.art = a;
        return this;
    }
}
