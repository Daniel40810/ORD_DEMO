package com.dan.ordx.bild;

import java.awt.image.BufferedImage;
import java.awt.image.ColorModel;
import java.awt.image.IndexColorModel;
import java.awt.image.Raster;
import java.io.IOException;

/**
 * Bringt ein von ImageIO dekodiertes Bild in die Form der Pixel-Pruefsumme:
 * RGBA, 8 Bit je Kanal, Zeilen von oben.
 *
 * Gelesen werden die Abtastwerte des Rasters und die Palette, nicht getRGB:
 * getRGB rechnet Graustufen ueber den linearen Farbraum um und skaliert
 * 16 Bit gerundet statt ueber die oberen 8 Bit.
 */
final class Pixelwandler {

    private Pixelwandler() {
    }

    /**
     * @param schluessel tRNS-Farbe bei PNG-Graustufen/RGB in Abtastwerten
     *                   (1 oder 3 Werte) oder null; dann bestimmt ORDX das
     *                   Alpha selbst und ignoriert ein Alpha des Dekoders
     */
    static void zeilen(BufferedImage b, Bildkontext k, int[] schluessel) throws IOException {
        int w = b.getWidth();
        int h = b.getHeight();
        Raster r = b.getRaster();
        ColorModel cm = b.getColorModel();
        byte[] z = new byte[w * 4];
        k.pixelBeginn();
        if (cm instanceof IndexColorModel) {
            IndexColorModel icm = (IndexColorModel) cm;
            int m = icm.getMapSize();
            byte[] rot = new byte[m];
            byte[] gruen = new byte[m];
            byte[] blau = new byte[m];
            byte[] alpha = new byte[m];
            icm.getReds(rot);
            icm.getGreens(gruen);
            icm.getBlues(blau);
            icm.getAlphas(alpha);
            int[] px = new int[w];
            for (int y = 0; y < h; y++) {
                r.getSamples(0, y, w, 1, 0, px);
                for (int x = 0; x < w; x++) {
                    int i = px[x] < m ? px[x] : 0;
                    z[4 * x] = rot[i];
                    z[4 * x + 1] = gruen[i];
                    z[4 * x + 2] = blau[i];
                    z[4 * x + 3] = alpha[i];
                }
                k.pixelZeile(z, z.length);
            }
        } else {
            int baender = r.getNumBands();
            int farben = cm.getNumColorComponents();
            boolean alphaDekoder = cm.hasAlpha() && schluessel == null && baender > farben;
            int[] bits = new int[baender];
            for (int i = 0; i < baender; i++) {
                bits[i] = r.getSampleModel().getSampleSize(i);
            }
            int[] px = new int[w * baender];
            for (int y = 0; y < h; y++) {
                r.getPixels(0, y, w, 1, px);
                for (int x = 0; x < w; x++) {
                    int p = x * baender;
                    int rot;
                    int gruen;
                    int blau;
                    if (farben == 1) {
                        rot = Inhalt.achtBit(px[p], bits[0]);
                        gruen = rot;
                        blau = rot;
                    } else {
                        rot = Inhalt.achtBit(px[p], bits[0]);
                        gruen = Inhalt.achtBit(px[p + 1], bits[1]);
                        blau = Inhalt.achtBit(px[p + 2], bits[2]);
                    }
                    int a = 255;
                    if (schluessel != null) {
                        boolean gleich = px[p] == schluessel[0];
                        if (farben > 1) {
                            gleich = gleich && px[p + 1] == schluessel[1] && px[p + 2] == schluessel[2];
                        }
                        a = gleich ? 0 : 255;
                    } else if (alphaDekoder) {
                        a = Inhalt.achtBit(px[p + farben], bits[farben]);
                    }
                    z[4 * x] = (byte) rot;
                    z[4 * x + 1] = (byte) gruen;
                    z[4 * x + 2] = (byte) blau;
                    z[4 * x + 3] = (byte) a;
                }
                k.pixelZeile(z, z.length);
            }
        }
        k.pixelEnde();
    }
}
