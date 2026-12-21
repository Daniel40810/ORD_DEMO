package com.dan.ordx.schreiber;

/**
 * Wie geschrieben wird: Kompressionsformat (Kennung nach Oracle Multimedia,
 * z. B. DEFLATE-ADAM7, LZWHDIFF, BMPRLE), JPEG-Qualitaet, Kacheln (TIFF)
 * und die Zeilenfolge von BMP.
 */
public final class Schreiboptionen {

    /** Kompressionsformat; nie null (die Werkstatt setzt die Vorgabe des Formats ein). */
    public String kompression = "NONE";
    /** JPEG-Qualitaet 0 ... 1 (ImageIO). */
    public float qualitaet = 0.75f;
    /** TIFF mit Kacheln statt Streifen (Operator tiled). */
    public boolean kacheln;
    /** BMP von oben nach unten (scanlineOrder=normal); Vorgabe von BMP ist von unten (inverse). */
    public boolean vonOben;
}
