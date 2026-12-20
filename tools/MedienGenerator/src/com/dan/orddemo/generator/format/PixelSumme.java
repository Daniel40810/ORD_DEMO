package com.dan.orddemo.generator.format;

import java.awt.image.BufferedImage;
import java.awt.image.IndexColorModel;
import java.awt.image.Raster;
import java.io.ByteArrayInputStream;
import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Iterator;
import java.util.List;

import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.stream.ImageInputStream;

import com.dan.orddemo.generator.Bildformat;

/**
 * Pixel-Pruefsumme (Stufe 3b): SHA-256 ueber die Pixel des ersten Einzelbilds
 * als RGBA mit 8 Bit je Kanal, 4 Byte je Pixel, Zeilen von oben nach unten.
 *
 * Gerechnet wird aus genau den Werten, die der Generator schreibt - nicht aus
 * dem gemalten Bild: Graustufen nach BT.601, PBM nach dem Dithering, GIF mit
 * der Palette, die ImageIO beim Schreiben gewaehlt hat. Ohne Alpha ist A = 255.
 * Mehr als 8 Bit je Kanal (16-Bit-PNG, -TIFF) zaehlen mit den oberen 8 Bit.
 * Nur fuer verlustfreie Formate; JPEG hat keine Pixel-Pruefsumme.
 */
public final class PixelSumme {

    private PixelSumme() {
    }

    /** Pixel-Pruefsumme eines Archivbildes; null fuer JPEG. */
    public static String archiv(Bildformat format, List<BufferedImage> bilder, byte[] daten) throws IOException {
        if (!format.istVerlustfrei()) {
            return null;
        }
        BufferedImage b = bilder.get(0);
        int w = b.getWidth();
        int h = b.getHeight();
        int[] argb = new int[w * h];
        if (format == Bildformat.GIF || format == Bildformat.GIF_ANIMIERT) {
            return sha256(erstesBildGelesen(daten, "gif"));
        }
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int rgb = b.getRGB(x, y);
                int v;
                if (format == Bildformat.PBM) {
                    v = RohSchreiber.pbmSchwarz(rgb, x, y) ? 0x000000 : 0xFFFFFF;
                } else if (format.istGrau()) {
                    int g = RohSchreiber.helligkeit(rgb);
                    v = (g << 16) | (g << 8) | g;
                } else {
                    v = rgb & 0xFFFFFF;
                }
                argb[y * w + x] = 0xFF000000 | v;
            }
        }
        return sha256(argb);
    }

    /**
     * Liest das erste Einzelbild einer eben geschriebenen Datei zurueck (nur
     * fuer Paletten-Bilder, deren Farben der Schreiber gewaehlt hat).
     * Die Palette wird direkt gelesen, nicht ueber getRGB.
     */
    static int[] erstesBildGelesen(byte[] daten, String format) throws IOException {
        Iterator<ImageReader> it = ImageIO.getImageReadersByFormatName(format);
        ImageReader r = it.next();
        ImageInputStream in = ImageIO.createImageInputStream(new ByteArrayInputStream(daten));
        try {
            r.setInput(in);
            BufferedImage b = r.read(0);
            if (!(b.getColorModel() instanceof IndexColorModel)) {
                throw new IOException("Kein Palettenbild: " + format);
            }
            IndexColorModel icm = (IndexColorModel) b.getColorModel();
            Raster ra = b.getRaster();
            int w = b.getWidth();
            int h = b.getHeight();
            int[] argb = new int[w * h];
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    int i = ra.getSample(x, y, 0);
                    argb[y * w + x] = (icm.getAlpha(i) << 24) | (icm.getRed(i) << 16)
                                      | (icm.getGreen(i) << 8) | icm.getBlue(i);
                }
            }
            return argb;
        } finally {
            in.close();
            r.dispose();
        }
    }

    /** SHA-256 ueber ARGB-Werte, geschrieben als R, G, B, A. */
    public static String sha256(int[] argb) {
        try {
            MessageDigest md = MessageDigest.getInstance("SHA-256");
            byte[] b = new byte[4096];
            int n = 0;
            for (int v : argb) {
                b[n++] = (byte) (v >> 16);
                b[n++] = (byte) (v >> 8);
                b[n++] = (byte) v;
                b[n++] = (byte) (v >>> 24);
                if (n == b.length) {
                    md.update(b, 0, n);
                    n = 0;
                }
            }
            md.update(b, 0, n);
            StringBuilder sb = new StringBuilder(64);
            for (byte x : md.digest()) {
                sb.append(String.format("%02x", x & 0xFF));
            }
            return sb.toString();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }
}
