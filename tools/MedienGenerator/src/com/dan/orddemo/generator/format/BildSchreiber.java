package com.dan.orddemo.generator.format;

import java.awt.image.BufferedImage;
import java.io.IOException;
import java.util.List;

import com.dan.orddemo.generator.Bildformat;

/**
 * Einstieg fuer das Schreiben eines Bildes in einem der Generator-Formate.
 */
public final class BildSchreiber {

    /** Verzoegerung je Einzelbild im animierten GIF, in Hundertstelsekunden. */
    public static final int GIF_VERZOEGERUNG = 12;

    private BildSchreiber() {
    }

    /** Schlichtes JPEG ohne EXIF/XMP, z. B. als Einzelbild eines Films oder fuer ein PDF. */
    public static byte[] jpegSchlicht(BufferedImage bild, float qualitaet) throws IOException {
        return ImageIoSchreiber.jpegSchlicht(bild, qualitaet);
    }

    /**
     * Kodiert die Einzelbilder im gewuenschten Format. Ausser beim animierten
     * GIF wird nur das erste Einzelbild verwendet.
     */
    public static byte[] kodiere(Bildformat format, List<BufferedImage> bilder, BildMetadaten m)
            throws IOException {
        BufferedImage bild = bilder.get(0);
        switch (format) {
            case JPEG:          return ImageIoSchreiber.jpeg(bild, m);
            case PNG:           return ImageIoSchreiber.png(bild, m);
            case GIF:           return ImageIoSchreiber.gif(bild);
            case GIF_ANIMIERT:  return ImageIoSchreiber.gifAnimiert(bilder, GIF_VERZOEGERUNG);
            case BMP:           return ImageIoSchreiber.bmp(bild);
            case TIFF:          return RohSchreiber.tiff(bild, m, false, false);
            case TIFF_PACKBITS: return RohSchreiber.tiff(bild, m, false, true);
            case TIFF_GRAU:     return RohSchreiber.tiff(bild, m, true, false);
            case PBM:           return RohSchreiber.pbm(bild);
            case PGM:           return RohSchreiber.pgm(bild);
            case PPM:
            case PNM:           return RohSchreiber.ppm(bild);
            case TGA:           return RohSchreiber.tga(bild, false);
            case TGA_RLE:       return RohSchreiber.tga(bild, true);
            case RAS:           return RohSchreiber.sunRaster(bild, false);
            case RAS_RLE:       return RohSchreiber.sunRaster(bild, true);
            default:
                throw new IOException("Format nicht unterstuetzt: " + format);
        }
    }
}
