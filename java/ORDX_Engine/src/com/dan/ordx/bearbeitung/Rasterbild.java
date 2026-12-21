package com.dan.ordx.bearbeitung;

import com.dan.ordx.Format;

/**
 * Ein Bild in der Bildwerkstatt: ARGB je Pixel (nicht vormultipliziert,
 * 8 Bit je Kanal, Zeilen von oben) und die Herkunft aus der Quelle (Format,
 * Inhalts- und Kompressionsformat, Einzelbilder, Metadaten). Die Operationen
 * liefern neue Rasterbilder mit derselben Herkunft.
 */
public final class Rasterbild {

    /**
     * Hoechstens so viele Pixel hat ein Bild in der Werkstatt, auch jedes
     * Zwischenergebnis (Plan Stufe 5, Entscheidung 2): 40 Millionen, je
     * Pixel 4 Byte, also 160 MB je Feld.
     */
    public static final long MAX_PIXEL = 40000000L;

    final int breite;
    final int hoehe;
    final int[] argb;

    // Herkunft (aus der Analyse der Quelle)
    Format format;
    String inhalt;
    String kompression;
    int einzelbilder = 1;
    int seite;
    String metadaten;

    Rasterbild(int breite, int hoehe, int[] argb) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.argb = argb;
    }

    /** Neues Raster mit derselben Herkunft. */
    Rasterbild mit(int w, int h, int[] px) {
        Rasterbild r = new Rasterbild(w, h, px);
        r.format = format;
        r.inhalt = inhalt;
        r.kompression = kompression;
        r.einzelbilder = einzelbilder;
        r.seite = seite;
        r.metadaten = metadaten;
        return r;
    }

    public int breite() {
        return breite;
    }

    public int hoehe() {
        return hoehe;
    }

    /** Format der Quelle oder null. */
    public Format format() {
        return format;
    }

    /** Inhaltsformat der Quelle (Kennung wie in ORDImage) oder null. */
    public String inhalt() {
        return inhalt;
    }

    /** Kompressionsformat der Quelle oder null. */
    public String kompression() {
        return kompression;
    }

    /** Pixel als ARGB, Zeilen von oben (das Feld selbst, nicht kopiert). */
    public int[] argb() {
        return argb;
    }

    /** Gibt es einen Pixel mit Alpha unter 255? */
    boolean hatAlpha() {
        for (int p : argb) {
            if (p >>> 24 != 255) {
                return true;
            }
        }
        return false;
    }

    /** Gibt es einen Pixel mit Alpha zwischen 1 und 254 (Teiltransparenz)? */
    boolean hatTeiltransparenz() {
        for (int p : argb) {
            int a = p >>> 24;
            if (a != 0 && a != 255) {
                return true;
            }
        }
        return false;
    }

    /** Sind alle Pixel grau (R = G = B)? */
    boolean istGrau() {
        for (int p : argb) {
            int r = (p >> 16) & 0xFF;
            if (r != ((p >> 8) & 0xFF) || r != (p & 0xFF)) {
                return false;
            }
        }
        return true;
    }
}
