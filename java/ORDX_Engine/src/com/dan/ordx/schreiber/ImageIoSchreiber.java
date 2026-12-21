package com.dan.ordx.schreiber;

import java.awt.Transparency;
import java.awt.color.ColorSpace;
import java.awt.image.BufferedImage;
import java.awt.image.ComponentColorModel;
import java.awt.image.DataBuffer;
import java.awt.image.IndexColorModel;
import java.awt.image.WritableRaster;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Iterator;
import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.stream.MemoryCacheImageOutputStream;

/**
 * Schreibt JPEG, PNG, GIF und WBMP mit ImageIO (Inventar 5a: die Schreiber
 * gibt es in der OJVM; JPEG schreibt sie byte-gleich wie Java 21). Die Pixel kommen fertig aus der Werkstatt:
 * Paletten baut ORDX selbst, ImageIO quantisiert nie. Ohne Plattencache.
 */
final class ImageIoSchreiber {

    private ImageIoSchreiber() {
    }

    /**
     * @param format jpeg, png, gif oder wbmp
     */
    static byte[] schreiben(Ausgabebild a, String format, Schreiboptionen o) throws IOException {
        ImageIO.setUseCache(false);
        BufferedImage b = bild(a);
        Iterator<ImageWriter> it = ImageIO.getImageWritersByFormatName(format);
        if (!it.hasNext()) {
            throw new IOException("kein ImageIO-Schreiber fuer " + format);
        }
        ImageWriter w = it.next();
        try {
            ImageWriteParam p = w.getDefaultWriteParam();
            String k = o.kompression;
            if (format.equals("jpeg")) {
                p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
                p.setCompressionQuality(o.qualitaet);
                p.setProgressiveMode(k.equals("JPEG-PROGRESSIVE")
                        ? ImageWriteParam.MODE_DEFAULT : ImageWriteParam.MODE_DISABLED);
            } else if (format.equals("png")) {
                p.setProgressiveMode(k.equals("DEFLATE-ADAM7")
                        ? ImageWriteParam.MODE_DEFAULT : ImageWriteParam.MODE_DISABLED);
            } else if (format.equals("gif")) {
                p.setProgressiveMode(k.equals("GIFLZW-INTERLACED")
                        ? ImageWriteParam.MODE_DEFAULT : ImageWriteParam.MODE_DISABLED);
            }
            ByteArrayOutputStream bos = new ByteArrayOutputStream();
            MemoryCacheImageOutputStream out = new MemoryCacheImageOutputStream(bos);
            try {
                w.setOutput(out);
                w.write(null, new IIOImage(b, null, null), p);
            } finally {
                out.close();
            }
            return bos.toByteArray();
        } finally {
            w.dispose();
        }
    }

    /** Das Ausgabebild als BufferedImage im passenden Typ. */
    static BufferedImage bild(Ausgabebild a) {
        int w = a.breite;
        int h = a.hoehe;
        if (a.art == Ausgabebild.MONO || a.art == Ausgabebild.LUT) {
            int bits = a.art == Ausgabebild.MONO ? 1 : a.bits;
            IndexColorModel cm = a.art == Ausgabebild.MONO ? schwarzWeiss() : palette(a, bits);
            BufferedImage b = bits == 8 ? new BufferedImage(w, h, BufferedImage.TYPE_BYTE_INDEXED, cm)
                    : new BufferedImage(w, h, BufferedImage.TYPE_BYTE_BINARY, cm);
            WritableRaster r = b.getRaster();
            int[] zeile = new int[w];
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    zeile[x] = a.proben[y * w + x] & 0xFF;
                }
                r.setSamples(0, y, w, 1, 0, zeile);
            }
            return b;
        }
        if (a.art == Ausgabebild.GRAU) {
            BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_GRAY);
            proben(b.getRaster(), a, 1);
            return b;
        }
        if (a.art == Ausgabebild.GRAUA) {
            ComponentColorModel cm = new ComponentColorModel(ColorSpace.getInstance(ColorSpace.CS_GRAY), true, false,
                    Transparency.TRANSLUCENT, DataBuffer.TYPE_BYTE);
            WritableRaster r = cm.createCompatibleWritableRaster(w, h);
            proben(r, a, 2);
            return new BufferedImage(cm, r, false, null);
        }
        if (a.art == Ausgabebild.RGB) {
            BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_3BYTE_BGR);
            proben(b.getRaster(), a, 3);
            return b;
        }
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_4BYTE_ABGR);
        proben(b.getRaster(), a, 4);
        return b;
    }

    /** Proben zeilenweise ins Raster; die Baender stehen in der Reihenfolge R, G, B, A bzw. Grau, A. */
    private static void proben(WritableRaster r, Ausgabebild a, int k) {
        int w = a.breite;
        int[] zeile = new int[w * k];
        for (int y = 0; y < a.hoehe; y++) {
            int basis = y * w * k;
            for (int i = 0; i < w * k; i++) {
                zeile[i] = a.proben[basis + i] & 0xFF;
            }
            r.setPixels(0, y, w, 1, zeile);
        }
    }

    private static IndexColorModel schwarzWeiss() {
        byte[] v = {0, (byte) 255};
        return new IndexColorModel(1, 2, v, v, v);
    }

    private static IndexColorModel palette(Ausgabebild a, int bits) {
        int[] p = a.volle(bits);
        int n = p.length;
        byte[] r = new byte[n];
        byte[] g = new byte[n];
        byte[] b = new byte[n];
        byte[] al = new byte[n];
        for (int i = 0; i < n; i++) {
            r[i] = (byte) (p[i] >> 16);
            g[i] = (byte) (p[i] >> 8);
            b[i] = (byte) p[i];
            al[i] = (byte) (p[i] >>> 24);
        }
        if (a.transparent >= 0) {
            return new IndexColorModel(bits, n, r, g, b, a.transparent);
        }
        return a.paletteMitAlpha() ? new IndexColorModel(bits, n, r, g, b, al) : new IndexColorModel(bits, n, r, g, b);
    }
}
