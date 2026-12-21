package com.dan.ordx.bearbeitung;

import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.schreiber.Ausgabebild;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Inhaltsformat eines Ergebnisses: Art (MONO, GRAU, GRAUA, RGB, RGBA, LUT wie
 * im Ausgabebild), Bit je Index, Palette grau, Transparenz der Palette.
 *
 * Liest den Wert des Operators contentFormat (Schreibweisen von Oracle
 * Multimedia: monochrome, 8bitlutrgb, 8bitlut, 8bitlutgray, 8bitgray,
 * 8bitgreyscale, 24bitrgb, 24bitdrctrgb, 32bitrgba, 16bitgrayscalea, mit T
 * oder A; SCALE ohne Wirkung) und das Inhaltsformat aus der Analyse
 * (24BITRGB, 8BITLUTRGBT ...). Welche Formate welchen Inhalt aufnehmen, steht
 * in erlaubt(); ohne contentFormat waehlt vorgabe().
 */
final class Inhaltsziel {

    static final int KEINE = 0;
    static final int FARBE = 1;
    static final int ALPHA = 2;

    private static final Pattern ORACLE = Pattern.compile(
            "(\\d+)bit(lut|drct|bip|bil|bsq)?(rgb|grayscale|greyscale|gray|grey|monochrome)?(a|t)?");
    private static final Pattern ORDX = Pattern.compile(
            "(\\d+)BIT(LUT)?(RGB|GRAYSCALE|GRAY|CMYK|MONOCHROME)(A|T)?");

    final int art;
    final int bits;
    final boolean grau;
    final int transparenz;

    Inhaltsziel(int art, int bits, boolean grau, int transparenz) {
        this.art = art;
        this.bits = art == Ausgabebild.LUT ? bits : art == Ausgabebild.MONO ? 1 : 8;
        this.grau = art == Ausgabebild.LUT ? grau : art == Ausgabebild.MONO || art == Ausgabebild.GRAU
                || art == Ausgabebild.GRAUA;
        this.transparenz = art == Ausgabebild.LUT ? transparenz : KEINE;
    }

    static Inhaltsziel einfach(int art) {
        return new Inhaltsziel(art, 8, false, KEINE);
    }

    static Inhaltsziel lut(int bits, boolean grau, int transparenz) {
        return new Inhaltsziel(Ausgabebild.LUT, bits, grau, transparenz);
    }

    /** Kennung nach ORDX (wie contentFormat aus der Analyse). */
    String kennung() {
        if (art == Ausgabebild.MONO) {
            return "1BITMONOCHROME";
        }
        if (art == Ausgabebild.GRAU) {
            return "8BITGRAYSCALE";
        }
        if (art == Ausgabebild.GRAUA) {
            return "16BITGRAYSCALEA";
        }
        if (art == Ausgabebild.RGB) {
            return "24BITRGB";
        }
        if (art == Ausgabebild.RGBA) {
            return "32BITRGBA";
        }
        return bits + "BITLUT" + (grau ? "GRAY" : "RGB") + (transparenz == FARBE ? "T" : transparenz == ALPHA ? "A" : "");
    }

    /** Dasselbe ohne Transparenz (nach transparencyFillColor). */
    Inhaltsziel ohneAlpha() {
        if (art == Ausgabebild.RGBA) {
            return einfach(Ausgabebild.RGB);
        }
        if (art == Ausgabebild.GRAUA) {
            return einfach(Ausgabebild.GRAU);
        }
        return art == Ausgabebild.LUT ? lut(bits, grau, KEINE) : this;
    }

    boolean mitAlpha() {
        return art == Ausgabebild.GRAUA || art == Ausgabebild.RGBA || transparenz != KEINE;
    }

    @Override
    public boolean equals(Object o) {
        if (!(o instanceof Inhaltsziel)) {
            return false;
        }
        Inhaltsziel z = (Inhaltsziel) o;
        return z.art == art && z.bits == bits && z.grau == grau && z.transparenz == transparenz;
    }

    @Override
    public int hashCode() {
        return kennung().hashCode();
    }

    @Override
    public String toString() {
        return kennung();
    }

    // ------------------------------------------------------------- lesen

    /** Wert des Operators contentFormat. */
    static Inhaltsziel ausBefehl(String wert) throws Bearbeitungsfehler {
        String v = wert.toLowerCase(Locale.ROOT);
        if (v.equals("monochrome")) {
            return einfach(Ausgabebild.MONO);
        }
        if (v.endsWith("scale") && !v.endsWith("grayscale") && !v.endsWith("greyscale")) {
            v = v.substring(0, v.length() - 5);
        }
        Matcher m = ORACLE.matcher(v);
        if (!m.matches()) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat", wert);
        }
        int n = Integer.parseInt(m.group(1));
        String ordnung = m.group(2);
        String farbe = m.group(3);
        String zusatz = m.group(4);
        if ("bip".equals(ordnung) || "bil".equals(ordnung) || "bsq".equals(ordnung)) {
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + wert
                    + ": die Pixelanordnung gibt es nur bei Raw Pixel (RPIX), das ORDX nicht schreibt");
        }
        boolean istGrau = farbe != null && (farbe.startsWith("gr"));
        if ("monochrome".equals(farbe)) {
            if (n != 1 || ordnung != null || zusatz != null) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat", wert);
            }
            return einfach(Ausgabebild.MONO);
        }
        if ("lut".equals(ordnung)) {
            if (n != 1 && n != 2 && n != 4 && n != 8) {
                throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat",
                        wert + " (Paletten mit 1, 2, 4 oder 8 Bit)");
            }
            int t = zusatz == null ? KEINE : zusatz.equals("t") ? FARBE : ALPHA;
            return lut(n, istGrau, t);
        }
        if (istGrau) {
            if (n == 1 && zusatz == null) {
                return einfach(Ausgabebild.MONO);
            }
            if (n == 8 && zusatz == null) {
                return einfach(Ausgabebild.GRAU);
            }
            if (n == 16 && zusatz != null) {
                return einfach(Ausgabebild.GRAUA);
            }
            throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + wert
                    + ": ORDX schreibt Graustufen mit 8 Bit, mit Alpha 16 Bit");
        }
        if (farbe == null && n != 24 && n != 32) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat", wert);
        }
        if (n == 24 && zusatz == null) {
            return einfach(Ausgabebild.RGB);
        }
        if (n == 32 && zusatz != null) {
            return einfach(Ausgabebild.RGBA);
        }
        if (n == 32 || n == 24) {
            throw new Bearbeitungsfehler(Meldung.WERT_UNGUELTIG, "contentFormat",
                    wert + " (32 Bit RGB nur mit A, 24 Bit ohne)");
        }
        throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + wert
                + ": ORDX schreibt Farbe mit 24 Bit, mit Alpha 32 Bit");
    }

    /** Inhaltsformat aus der Analyse; null, wenn unbekannt. */
    static Inhaltsziel ausKennung(String k) {
        if (k == null) {
            return null;
        }
        Matcher m = ORDX.matcher(k);
        if (!m.matches()) {
            return null;
        }
        int n = Integer.parseInt(m.group(1));
        boolean lut = m.group(2) != null;
        String farbe = m.group(3);
        String zusatz = m.group(4);
        if (farbe.equals("MONOCHROME")) {
            return einfach(Ausgabebild.MONO);
        }
        if (lut) {
            int b = n == 1 || n == 2 || n == 4 ? n : 8;
            int t = zusatz == null ? KEINE : zusatz.equals("T") ? FARBE : ALPHA;
            return lut(b, farbe.startsWith("GRAY"), t);
        }
        if (farbe.startsWith("GRAY")) {
            return einfach(zusatz != null ? Ausgabebild.GRAUA : Ausgabebild.GRAU);
        }
        if (farbe.equals("CMYK")) {
            return einfach(Ausgabebild.RGB);
        }
        return einfach(zusatz != null ? Ausgabebild.RGBA : Ausgabebild.RGB);
    }

    // ------------------------------------------------------ was wohin passt

    /** Nimmt das Dateiformat diesen Inhalt auf? */
    boolean erlaubt(Format f) {
        if (art == Ausgabebild.MONO) {
            return f == Format.PNGF || f == Format.GIFF || f == Format.BMPF || f == Format.WBMP || f == Format.TIFF
                    || f == Format.PBMF || f == Format.PNMF || f == Format.RASF;
        }
        if (art == Ausgabebild.GRAU) {
            return f == Format.JFIF || f == Format.PNGF || f == Format.TIFF || f == Format.PGMF || f == Format.PNMF
                    || f == Format.TGAF || f == Format.RASF;
        }
        if (art == Ausgabebild.GRAUA || art == Ausgabebild.RGBA) {
            return f == Format.PNGF || f == Format.TIFF || f == Format.TGAF;
        }
        if (art == Ausgabebild.RGB) {
            return f == Format.JFIF || f == Format.PNGF || f == Format.BMPF || f == Format.TIFF || f == Format.PPMF
                    || f == Format.PNMF || f == Format.TGAF || f == Format.RASF;
        }
        if (f == Format.PNGF) {
            return true;
        }
        if (f == Format.GIFF) {
            return transparenz != ALPHA;
        }
        if (transparenz != KEINE) {
            return false;
        }
        if (f == Format.BMPF) {
            return bits != 2;
        }
        if (f == Format.TIFF) {
            return true;
        }
        return (f == Format.TGAF || f == Format.RASF) && bits == 8;
    }

    /**
     * Ein ausdruecklich verlangtes Inhaltsformat, das das Ziel nicht kennt:
     * 8-Bit-Grau (auch ORD_IMAGE.grayscale) wird in GIF und BMP zur grauen
     * Palette, in PPM zu RGB mit grauen Pixeln, in WBMP und PBM zu
     * Schwarzweiss; sonst null (Fehler ORDX-0605).
     */
    Inhaltsziel ersatz(Format f) {
        if (art != Ausgabebild.GRAU) {
            return null;
        }
        if (f == Format.GIFF || f == Format.BMPF) {
            return lut(8, true, KEINE);
        }
        if (f == Format.PPMF) {
            return einfach(Ausgabebild.RGB);
        }
        if (f == Format.WBMP || f == Format.PBMF) {
            return einfach(Ausgabebild.MONO);
        }
        return null;
    }

    /**
     * Ohne contentFormat: das Inhaltsformat der Quelle, wenn das Ziel es
     * aufnimmt (wie bei Oracle), sonst das naechste, das es aufnimmt.
     *
     * @param quelle Inhaltsformat der Quelle oder null (dann aus dem Raster)
     */
    static Inhaltsziel vorgabe(Format f, Inhaltsziel quelle, boolean rasterGrau, boolean rasterAlpha) {
        Inhaltsziel b = quelle;
        if (b == null) {
            b = einfach(rasterGrau ? (rasterAlpha ? Ausgabebild.GRAUA : Ausgabebild.GRAU)
                    : (rasterAlpha ? Ausgabebild.RGBA : Ausgabebild.RGB));
        }
        if (b.erlaubt(f)) {
            return b;
        }
        boolean g = b.grau;
        boolean a = b.mitAlpha();
        if (f == Format.JFIF) {
            return einfach(g ? Ausgabebild.GRAU : Ausgabebild.RGB);
        }
        if (f == Format.GIFF) {
            if (b.art == Ausgabebild.LUT) {
                return lut(b.bits, g, FARBE);
            }
            return lut(8, g, a ? FARBE : KEINE);
        }
        if (f == Format.BMPF) {
            if (b.art == Ausgabebild.LUT) {
                return lut(b.bits == 2 ? 4 : b.bits, g, KEINE);
            }
            return g ? lut(8, true, KEINE) : einfach(Ausgabebild.RGB);
        }
        if (f == Format.WBMP || f == Format.PBMF) {
            return einfach(Ausgabebild.MONO);
        }
        if (f == Format.PGMF) {
            return einfach(Ausgabebild.GRAU);
        }
        if (f == Format.PPMF) {
            return einfach(Ausgabebild.RGB);
        }
        if (f == Format.PNMF) {
            return einfach(g ? Ausgabebild.GRAU : Ausgabebild.RGB);
        }
        if (f == Format.TIFF) {
            return einfach(g ? Ausgabebild.GRAUA : Ausgabebild.RGBA);
        }
        if (f == Format.TGAF) {
            if (b.art == Ausgabebild.MONO) {
                return einfach(Ausgabebild.GRAU);
            }
            if (b.art == Ausgabebild.LUT && !a) {
                return lut(8, g, KEINE);
            }
            return einfach(g ? Ausgabebild.GRAUA : Ausgabebild.RGBA);
        }
        if (f == Format.RASF) {
            if (b.art == Ausgabebild.LUT) {
                return lut(8, g, KEINE);
            }
            return einfach(g ? Ausgabebild.GRAU : Ausgabebild.RGB);
        }
        return einfach(Ausgabebild.RGBA);
    }
}
