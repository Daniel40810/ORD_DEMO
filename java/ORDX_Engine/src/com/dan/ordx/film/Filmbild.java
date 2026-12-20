package com.dan.ordx.film;

import com.dan.ordx.quelle.QuellenStrom;
import com.dan.ordx.quelle.Senke;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayList;
import java.util.Iterator;
import java.util.List;
import javax.imageio.ImageIO;
import javax.imageio.ImageReader;
import javax.imageio.event.IIOReadWarningListener;
import javax.imageio.stream.ImageInputStream;
import javax.imageio.stream.MemoryCacheImageInputStream;

/**
 * Einzelbilder eines Films: JPEG ueber ImageIO dekodieren, unkomprimierte
 * Bilder (DIB aus AVI, raw aus QuickTime) als RGBA-Zeilen von oben in eine
 * Senke schreiben (Pixel-Pruefsumme wie bei Bildern, Stufe 3b) und als
 * BMP-Datei ausgeben (Einzelbild-Entnahme).
 */
final class Filmbild {

    /** Sammelt Warnungen von ImageIO (benannte Klasse statt anonymer, README Regel 4). */
    static final class Warnungen implements IIOReadWarningListener {
        final List<String> texte = new ArrayList<String>();

        @Override
        public void warningOccurred(ImageReader quelle, String warnung) {
            if (texte.size() < 3) {
                texte.add(warnung);
            }
        }
    }

    private Filmbild() {
    }

    /** JPEG-Leser von ImageIO; null, wenn es keinen gibt. */
    static ImageReader jpegLeser() {
        ImageIO.setUseCache(false);
        Iterator<ImageReader> it = ImageIO.getImageReadersByFormatName("jpeg");
        return it.hasNext() ? it.next() : null;
    }

    /** Dekodiert ein JPEG-Einzelbild aus dem Ausschnitt [pos, pos + len) der Quelle. */
    static BufferedImage jpeg(ImageReader r, Filmkontext k, long pos, long len, Warnungen w) throws IOException {
        ImageInputStream in = new MemoryCacheImageInputStream(new QuellenStrom(k.q, pos, len));
        try {
            r.setInput(in, true, true);
            r.removeAllIIOReadWarningListeners();
            r.addIIOReadWarningListener(w);
            return r.read(0);
        } finally {
            in.close();
        }
    }

    /** Byte, die ein unkomprimiertes Einzelbild mindestens hat. */
    static long erwartet(Filmkontext k) {
        return (long) k.zeile * k.hoehe;
    }

    /** Farbe aus der DIB-Palette (BGRA je Eintrag) als 0xRRGGBB. */
    private static int palette(Filmkontext k, int i) {
        int p = 4 * i;
        if (k.palette == null || p + 3 > k.palette.length) {
            return 0;
        }
        return (k.palette[p + 2] & 0xFF) << 16 | (k.palette[p + 1] & 0xFF) << 8 | (k.palette[p] & 0xFF);
    }

    /** Zeile y (von oben) eines unkomprimierten Bilds als RGBA. */
    private static void zeile(Filmkontext k, byte[] d, int y, byte[] rgba) {
        int w = k.breite;
        if (k.bildDekoder == Filmkontext.RAW) {
            int o = y * k.zeile;
            for (int x = 0; x < w; x++) {
                rgba[4 * x] = d[o + 3 * x];
                rgba[4 * x + 1] = d[o + 3 * x + 1];
                rgba[4 * x + 2] = d[o + 3 * x + 2];
                rgba[4 * x + 3] = (byte) 255;
            }
            return;
        }
        int zeileImSpeicher = k.dibVonUnten ? k.hoehe - 1 - y : y;
        int o = zeileImSpeicher * k.zeile;
        for (int x = 0; x < w; x++) {
            int rgb;
            if (k.dibBits == 8) {
                rgb = palette(k, d[o + x] & 0xFF);
            } else {
                int bpp = k.dibBits / 8;
                int p = o + bpp * x;
                rgb = (d[p + 2] & 0xFF) << 16 | (d[p + 1] & 0xFF) << 8 | (d[p] & 0xFF);
            }
            rgba[4 * x] = (byte) (rgb >> 16);
            rgba[4 * x + 1] = (byte) (rgb >> 8);
            rgba[4 * x + 2] = (byte) rgb;
            rgba[4 * x + 3] = (byte) 255;
        }
    }

    /** Schreibt ein unkomprimiertes Bild als RGBA (Zeilen von oben) in die Senke; liefert die Byte. */
    static long rgba(Filmkontext k, byte[] d, Senke s) throws IOException {
        byte[] z = new byte[4 * k.breite];
        long summe = 0;
        for (int y = 0; y < k.hoehe; y++) {
            zeile(k, d, y, z);
            s.schreiben(z, 0, z.length);
            summe += z.length;
        }
        return summe;
    }

    /** Ein unkomprimiertes Einzelbild als BMP-Datei (24 Bit oder 8 Bit mit Palette, von unten). */
    static byte[] bmp(Filmkontext k, byte[] d) {
        boolean palette = k.bildDekoder == Filmkontext.DIB && k.dibBits == 8;
        int w = k.breite;
        int h = k.hoehe;
        int zeile = palette ? (w + 3) / 4 * 4 : (w * 3 + 3) / 4 * 4;
        int farben = palette ? k.palette.length / 4 : 0;
        int kopf = 14 + 40 + 4 * farben;
        ByteArrayOutputStream o = new ByteArrayOutputStream(kopf + zeile * h);
        o.write('B');
        o.write('M');
        le32(o, kopf + zeile * h);
        le32(o, 0);
        le32(o, kopf);
        le32(o, 40);
        le32(o, w);
        le32(o, h);
        le16(o, 1);
        le16(o, palette ? 8 : 24);
        le32(o, 0);
        le32(o, zeile * h);
        le32(o, k.aufloesung == null ? 0 : (int) Math.round(k.aufloesung / 0.0254));
        le32(o, k.aufloesung == null ? 0 : (int) Math.round(k.aufloesung / 0.0254));
        le32(o, farben);
        le32(o, 0);
        if (palette) {
            o.write(k.palette, 0, 4 * farben);
        }
        byte[] rgba = new byte[4 * w];
        byte[] aus = new byte[zeile];
        for (int yUnten = 0; yUnten < h; yUnten++) {
            int y = h - 1 - yUnten;
            if (palette) {
                int z = k.dibVonUnten ? yUnten : y;
                System.arraycopy(d, z * k.zeile, aus, 0, w);
            } else {
                zeile(k, d, y, rgba);
                for (int x = 0; x < w; x++) {
                    aus[3 * x] = rgba[4 * x + 2];
                    aus[3 * x + 1] = rgba[4 * x + 1];
                    aus[3 * x + 2] = rgba[4 * x];
                }
            }
            o.write(aus, 0, zeile);
        }
        return o.toByteArray();
    }

    private static void le16(ByteArrayOutputStream o, int v) {
        o.write(v & 0xFF);
        o.write((v >> 8) & 0xFF);
    }

    private static void le32(ByteArrayOutputStream o, int v) {
        le16(o, v);
        le16(o, v >>> 16);
    }
}
