package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.QuellenStrom;
import java.awt.image.BufferedImage;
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
 * Dekodiert mit ImageIO (JPEG, PNG, GIF, BMP). Ohne Plattencache: In der OJVM
 * soll ImageIO keine Dateien anlegen. Warnungen des Dekoders werden Befunde.
 */
final class ImageIoDekoder {

    /** Sammelt Warnungen von ImageIO (benannte Klasse statt anonymer, siehe README Regel 4). */
    static final class Warnungen implements IIOReadWarningListener {
        final List<String> texte = new ArrayList<String>();

        @Override
        public void warningOccurred(ImageReader quelle, String warnung) {
            if (texte.size() < 5) {
                texte.add(warnung);
            }
        }
    }

    private ImageIoDekoder() {
    }

    /**
     * Liest alle Einzelbilder (hoechstens max) und gibt das erste zurueck.
     *
     * @param erwartet erwartete Zahl der Einzelbilder (0 = nicht pruefen)
     */
    static BufferedImage lesen(Bildkontext k, String format, int erwartet) throws IOException, Bildfehler {
        ImageIO.setUseCache(false);
        Iterator<ImageReader> it = ImageIO.getImageReadersByFormatName(format);
        if (!it.hasNext()) {
            k.befund(Meldung.NICHT_DEKODIERT, "kein ImageIO-Leser fuer " + format);
            return null;
        }
        ImageReader r = it.next();
        ImageInputStream in = new MemoryCacheImageInputStream(new QuellenStrom(k.q, 0));
        Warnungen w = new Warnungen();
        try {
            r.setInput(in, false, true);
            r.addIIOReadWarningListener(w);
            BufferedImage erstes = r.read(0);
            int anzahl = 1;
            if (erwartet > 1) {
                while (anzahl < erwartet) {
                    r.read(anzahl);
                    anzahl++;
                }
            }
            for (String t : w.texte) {
                k.befund(Meldung.DEKODER_WARNUNG, t);
            }
            return erstes;
        } catch (IOException | RuntimeException ex) {
            String m = ex.getMessage();
            throw new Bildfehler(Meldung.DEKODIERFEHLER,
                    ex.getClass().getSimpleName() + (m == null ? "" : ": " + m));
        } finally {
            r.dispose();
            in.close();
        }
    }

    /** Dekodiertes Bild muss die Masse aus dem Kopf haben. */
    static void massePruefen(Bildkontext k, BufferedImage b, int w, int h) throws Bildfehler {
        if (b.getWidth() != w || b.getHeight() != h) {
            throw new Bildfehler(Meldung.DEKODIERFEHLER, "dekodiert " + b.getWidth() + " x " + b.getHeight()
                    + ", Kopf nennt " + w + " x " + h);
        }
    }
}
