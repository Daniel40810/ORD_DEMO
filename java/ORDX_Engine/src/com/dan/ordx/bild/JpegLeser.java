package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.EOFException;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * JPEG (JFIF, EXIF). STRUKTUR: Segmentkette bis zum ersten Scan, Bildkopf
 * (SOFn), APP1 mit EXIF und XMP, Endmarke EOI am Ende der Daten. VOLL:
 * zusaetzlich alle Scans bis EOI durchlaufen und mit ImageIO dekodieren
 * (verlustbehaftet: ohne Pixel-Pruefsumme).
 */
final class JpegLeser {

    private static final int SOS = 0xDA;
    private static final int EOI = 0xD9;
    private static final int APP1 = 0xE1;

    private static final byte[] EXIF = {'E', 'x', 'i', 'f', 0, 0};
    private static final byte[] XMP = "http://ns.adobe.com/xap/1.0/\0".getBytes(StandardCharsets.US_ASCII);
    private static final byte[] XMP_ERW = "http://ns.adobe.com/xmp/extension/\0".getBytes(StandardCharsets.US_ASCII);

    private JpegLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().bigEndian();
        l.setzen(2);
        int sof = -1;
        long scanStart;
        while (true) {
            long markePos = l.pos();
            int b = l.u8();
            if (b != 0xFF) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Marke erwartet bei Byte " + markePos);
            }
            int m = l.u8();
            while (m == 0xFF) {
                m = l.u8();
            }
            if (m == 0x01 || m >= 0xD0 && m <= 0xD7) {
                continue;
            }
            if (m == EOI || m == 0xD8 || m == 0x00) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Marke FF%02X vor den Bilddaten (Byte %d)", m, markePos));
            }
            int laenge = l.u16();
            if (laenge < 2) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, markePos));
            }
            long ende = l.pos() + laenge - 2;
            if (ende > k.n) {
                throw new EOFException(String.format("Segment FF%02X endet hinter dem Dateiende", m));
            }
            if (istSof(m) && sof < 0) {
                sof = m;
                int praezision = l.u8();
                int hoehe = l.u16();
                int breite = l.u16();
                int komponenten = l.u8();
                if (hoehe == 0) {
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Hoehe 0 (DNL-Marke wird nicht unterstuetzt)");
                }
                k.masse(breite, hoehe);
                k.inhalt(inhalt(komponenten, praezision));
                k.kompression(kompression(m));
            } else if (m == APP1) {
                app1(k, k.bytes(l.pos(), laenge - 2));
            } else if (m == SOS) {
                if (sof < 0) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Scan ohne Bildkopf (SOF)");
                }
                scanStart = ende;
                break;
            }
            l.setzen(ende);
        }
        k.einzelbilder(1);

        long eoi = k.voll ? scansDurchlaufen(k, scanStart) : eoiSuchen(k, scanStart);
        if (eoi < 0) {
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "EOI (FFD9) nach den Bilddaten");
        }
        k.restPruefen(eoi + 2);

        if (k.voll && k.dekodierbar()) {
            if (sof != 0xC0 && sof != 0xC1 && sof != 0xC2) {
                k.befund(Meldung.NICHT_DEKODIERT, String.format("JPEG-Variante SOF%d", sof - 0xC0));
                return;
            }
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "jpeg", 1);
            if (b != null) {
                ImageIoDekoder.massePruefen(k, b, k.breite(), k.hoehe());
            }
            k.imDekoder = false;
        }
    }

    private static boolean istSof(int m) {
        return m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC;
    }

    /** Kompression nach SOF-Marke: sequentiell, progressiv oder verlustfrei (auch arithmetisch, hierarchisch). */
    static String kompression(int sof) {
        int art = (sof - 0xC0) & 3;
        if (art == 2) {
            return "JPEG-PROGRESSIVE";
        }
        if (art == 3) {
            return "JPEG-LOSSLESS";
        }
        return "JPEG";
    }

    private static String inhalt(int komponenten, int praezision) {
        if (komponenten == 1) {
            return Inhalt.grau(praezision);
        }
        if (komponenten == 3) {
            return Inhalt.rgb(3 * praezision);
        }
        if (komponenten == 4) {
            return Inhalt.cmyk(4 * praezision);
        }
        return null;
    }

    private static void app1(Bildkontext k, byte[] d) {
        if (beginnt(d, EXIF)) {
            k.exif(true);
            k.gps(Metadaten.gpsInExif(d, EXIF.length, d.length - EXIF.length, k));
        } else if (beginnt(d, XMP)) {
            k.xmp(true);
            k.gps(Metadaten.gpsInXmp(d, XMP.length, d.length - XMP.length));
        } else if (beginnt(d, XMP_ERW)) {
            k.xmp(true);
        }
    }

    private static boolean beginnt(byte[] d, byte[] p) {
        if (d.length < p.length) {
            return false;
        }
        for (int i = 0; i < p.length; i++) {
            if (d[i] != p[i]) {
                return false;
            }
        }
        return true;
    }

    /** STRUKTUR: EOI von hinten suchen, hoechstens bis zum Beginn des ersten Scans. */
    private static long eoiSuchen(Bildkontext k, long grenze) throws IOException {
        int block = 65536;
        long ende = k.n;
        while (ende - 2 >= grenze) {
            long start = Math.max(grenze, ende - block);
            byte[] b = k.q.bytes(start, (int) (ende - start));
            for (int i = b.length - 2; i >= 0; i--) {
                if ((b[i] & 0xFF) == 0xFF && (b[i + 1] & 0xFF) == EOI) {
                    return start + i;
                }
            }
            if (start == grenze) {
                break;
            }
            ende = start + 1;      // ein Byte Ueberlappung fuer FF am Blockende
        }
        return -1;
    }

    /**
     * VOLL: Entropiedaten aller Scans durchlaufen. Im Datenstrom steht FF nur
     * als FF00 (Stopfbyte) oder als Neustartmarke FFD0-FFD7; jede andere Marke
     * beendet den Scan. Liefert die Position von EOI oder -1.
     */
    private static long scansDurchlaufen(Bildkontext k, long pos) throws IOException, Bildfehler {
        while (true) {
            long marke = naechsteMarke(k, pos);
            if (marke < 0) {
                return -1;
            }
            int m = k.q.bytes(marke + 1, 1)[0] & 0xFF;
            if (m == EOI) {
                return marke;
            }
            byte[] l = k.q.bytes(marke + 2, 2);
            if (l.length < 2) {
                return -1;
            }
            int laenge = ((l[0] & 0xFF) << 8) | (l[1] & 0xFF);
            if (laenge < 2) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, marke));
            }
            pos = marke + 2 + laenge;
            if (pos > k.n) {
                return -1;
            }
        }
    }

    /** Position der naechsten echten Marke (FF, dann weder 00 noch D0-D7 noch FF) ab pos, sonst -1. */
    private static long naechsteMarke(Bildkontext k, long pos) throws IOException {
        int block = 65536;
        boolean ff = false;
        while (pos < k.n) {
            byte[] b = k.q.bytes(pos, (int) Math.min(block, k.n - pos));
            for (int i = 0; i < b.length; i++) {
                int c = b[i] & 0xFF;
                if (ff) {
                    if (c != 0x00 && c != 0xFF && (c < 0xD0 || c > 0xD7)) {
                        return pos + i - 1;
                    }
                    ff = c == 0xFF;
                } else {
                    ff = c == 0xFF;
                }
            }
            pos += b.length;
        }
        return -1;
    }
}
