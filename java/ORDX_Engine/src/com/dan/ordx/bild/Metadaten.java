package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import java.nio.charset.StandardCharsets;

/**
 * Metadaten-Merkmale fuer Stufe 3b: Gibt es EXIF, XMP, GPS? Die Inhalte
 * liest ORDX erst in Stufe 7. GPS gilt als vorhanden, wenn ein GPS-Verzeichnis
 * im EXIF Eintraege hat oder das XMP-Paket exif:GPSLatitude nennt.
 */
final class Metadaten {

    private static final byte[] XMP_GPS = "GPSLatitude".getBytes(StandardCharsets.US_ASCII);

    private Metadaten() {
    }

    /** XMP-Paket nennt eine GPS-Position? */
    static boolean gpsInXmp(byte[] b, int off, int len) {
        int ende = off + len - XMP_GPS.length;
        for (int i = off; i <= ende; i++) {
            int k = 0;
            while (k < XMP_GPS.length && b[i + k] == XMP_GPS[k]) {
                k++;
            }
            if (k == XMP_GPS.length) {
                return true;
            }
        }
        return false;
    }

    /**
     * EXIF-Block in TIFF-Struktur ("II*" oder "MM*") ab off: hat das erste
     * Verzeichnis ein GPS-Verzeichnis mit Eintraegen? Fehler werden zur Warnung.
     */
    static boolean gpsInExif(byte[] b, int off, int len, Bildkontext k) {
        try {
            if (len < 8) {
                throw new IllegalArgumentException("zu kurz");
            }
            boolean be;
            if (b[off] == 'I' && b[off + 1] == 'I') {
                be = false;
            } else if (b[off] == 'M' && b[off + 1] == 'M') {
                be = true;
            } else {
                throw new IllegalArgumentException("ohne TIFF-Kopf");
            }
            long ifd0 = u32(b, off + 4, be);
            int anzahl = u16(b, off + (int) ifd0, be);
            for (int i = 0; i < anzahl; i++) {
                int p = off + (int) ifd0 + 2 + 12 * i;
                if (u16(b, p, be) == 34853) {
                    long gps = u32(b, p + 8, be);
                    if (gps <= 0 || gps + 2 > len) {
                        throw new IllegalArgumentException("GPS-Verzeichnis ausserhalb des Blocks");
                    }
                    return u16(b, off + (int) gps, be) > 0;
                }
            }
            return false;
        } catch (RuntimeException ex) {
            k.befund(Meldung.METADATEN_FEHLER, "EXIF " + ex.getMessage());
            return false;
        }
    }

    static int u16(byte[] b, int p, boolean be) {
        if (p < 0 || p + 2 > b.length) {
            throw new IllegalArgumentException("Verweis ausserhalb des Blocks");
        }
        int a = b[p] & 0xFF;
        int c = b[p + 1] & 0xFF;
        return be ? (a << 8) | c : (c << 8) | a;
    }

    static long u32(byte[] b, int p, boolean be) {
        if (p < 0 || p + 4 > b.length) {
            throw new IllegalArgumentException("Verweis ausserhalb des Blocks");
        }
        long a = b[p] & 0xFF;
        long c = b[p + 1] & 0xFF;
        long d = b[p + 2] & 0xFF;
        long f = b[p + 3] & 0xFF;
        return be ? (a << 24) | (c << 16) | (d << 8) | f : (f << 24) | (d << 16) | (c << 8) | a;
    }
}
