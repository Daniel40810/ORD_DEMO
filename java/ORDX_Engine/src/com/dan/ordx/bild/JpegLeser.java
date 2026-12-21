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
        k.block(0, "SOI", 0, 2, 2, "Bildanfang (Start of Image)");
        int sof = -1;
        long scanStart;
        while (true) {
            long markePos = l.pos();
            int b = l.u8();
            if (b != 0xFF) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Marke erwartet bei Byte " + markePos).bei(markePos);
            }
            int m = l.u8();
            while (m == 0xFF) {
                m = l.u8();
            }
            if (m == 0x01 || m >= 0xD0 && m <= 0xD7) {
                k.block(0, name(m), markePos, l.pos() - markePos, (int) (l.pos() - markePos), "Marke ohne Daten");
                continue;
            }
            if (m == EOI || m == 0xD8 || m == 0x00) {
                k.block(0, name(m), markePos, l.pos() - markePos, (int) (l.pos() - markePos), null);
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Marke FF%02X vor den Bilddaten (Byte %d)", m, markePos)).bei(markePos);
            }
            int laenge = l.u16();
            if (laenge < 2) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER,
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, markePos)).bei(markePos);
            }
            long ende = l.pos() + laenge - 2;
            if (k.beobachtet()) {
                segment(k, m, markePos, ende, laenge);
            }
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
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Hoehe 0 (DNL-Marke wird nicht unterstuetzt)")
                        .bei(markePos);
                }
                k.masse(breite, hoehe);
                k.inhalt(inhalt(komponenten, praezision));
                k.kompression(kompression(m));
            } else if (m == APP1) {
                app1(k, k.bytes(l.pos(), laenge - 2), l.pos());
            } else if (m == SOS) {
                if (sof < 0) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Scan ohne Bildkopf (SOF)").bei(markePos);
                }
                scanStart = ende;
                break;
            }
            l.setzen(ende);
        }
        k.einzelbilder(1);

        long eoi = k.voll ? scansDurchlaufen(k, scanStart) : eoiSuchen(k, scanStart);
        if (eoi < 0) {
            if (k.beobachtet() && !k.voll) {
                k.block(0, "Scan", scanStart, k.n - scanStart, 0, "Bilddaten (Entropiedaten) ohne Endmarke");
            }
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "EOI (FFD9) nach den Bilddaten").bei(k.n);
        }
        if (k.beobachtet()) {
            if (!k.voll) {
                k.block(0, "Scan", scanStart, eoi - scanStart, 0, "Bilddaten (Entropiedaten) bis EOI");
            }
            k.block(0, "EOI", eoi, 2, 2, "Bildende (End of Image)");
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
                // nur fuer die Bildwerkstatt (ab 0.5.0): JPEG hat keine Pixel-Pruefsumme
                if (k.pixelGewuenscht()) {
                    Pixelwandler.zeilen(b, k, null);
                }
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

    private static void app1(Bildkontext k, byte[] d, long pos) {
        if (beginnt(d, EXIF)) {
            k.exif(true);
            if (k.beobachtet()) {
                k.block(1, "Exif", pos, EXIF.length, 0, "Kennung Exif\\0\\0");
                TiffBloecke.exif(k, d, EXIF.length, pos + EXIF.length, 1);
            }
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
        int scan = 1;
        while (true) {
            long marke = naechsteMarke(k, pos);
            if (k.beobachtet()) {
                long bis = marke < 0 ? k.n : marke;
                if (bis > pos) {
                    k.block(0, "Scan", pos, bis - pos, 0, "Bilddaten von Scan " + scan + " (Entropiedaten"
                            + (marke < 0 ? ", ohne Endmarke)" : ")"));
                }
            }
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
                        String.format("Segment FF%02X mit Laenge %d (Byte %d)", m, laenge, marke)).bei(marke);
            }
            pos = marke + 2 + laenge;
            if (k.beobachtet()) {
                segment(k, m, marke, pos, laenge);
            }
            if (m == SOS) {
                scan++;
            }
            if (pos > k.n) {
                return -1;
            }
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Name einer Marke nach ITU T.81 (SOF0, DHT, APP1 ...). */
    static String name(int m) {
        if (m >= 0xC0 && m <= 0xCF && m != 0xC4 && m != 0xC8 && m != 0xCC) {
            return "SOF" + (m - 0xC0);
        }
        if (m >= 0xD0 && m <= 0xD7) {
            return "RST" + (m - 0xD0);
        }
        if (m >= 0xE0 && m <= 0xEF) {
            return "APP" + (m - 0xE0);
        }
        if (m >= 0xF0 && m <= 0xFD) {
            return "JPG" + (m - 0xF0);
        }
        switch (m) {
            case 0x01: return "TEM";
            case 0xC4: return "DHT";
            case 0xC8: return "JPG";
            case 0xCC: return "DAC";
            case 0xD8: return "SOI";
            case 0xD9: return "EOI";
            case 0xDA: return "SOS";
            case 0xDB: return "DQT";
            case 0xDC: return "DNL";
            case 0xDD: return "DRI";
            case 0xDE: return "DHP";
            case 0xDF: return "EXP";
            case 0xFE: return "COM";
            default: return String.format("FF%02X", m);
        }
    }

    /** Meldet ein Segment mit Laenge (Marke, Laengenfeld, Daten) und einem kurzen Text. */
    private static void segment(Bildkontext k, int m, long marke, long ende, int laenge) throws IOException {
        long datenPos = marke + 4;
        int n = (int) Math.max(0, Math.min(Math.min(laenge - 2, 64), k.n - datenPos));
        byte[] d = n > 0 ? k.q.bytes(datenPos, n) : new byte[0];
        String text;
        if (istSof(m)) {
            text = d.length >= 6 ? "Bildkopf: " + (((d[3] & 0xFF) << 8) | (d[4] & 0xFF)) + " \u00d7 "
                + (((d[1] & 0xFF) << 8) | (d[2] & 0xFF)) + " Pixel, " + (d[5] & 0xFF) + " Komponente(n), "
                + (d[0] & 0xFF) + " Bit, " + sofArt(m) : "Bildkopf";
        } else if (m == 0xC4) {
            text = "Huffman-Tabelle(n)";
        } else if (m == 0xDB) {
            text = "Quantisierungstabelle(n)";
        } else if (m == SOS) {
            text = "Scan-Kopf" + (d.length >= 1 ? ": " + (d[0] & 0xFF) + " Komponente(n)" : "");
        } else if (m == 0xDD) {
            text = d.length >= 2 ? "Neustart-Intervall " + (((d[0] & 0xFF) << 8) | (d[1] & 0xFF)) : "Neustart-Intervall";
        } else if (m == 0xFE) {
            text = "Kommentar: " + lesbar(d, 0, d.length);
        } else if (m == 0xE0 && beginnt(d, new byte[] {'J', 'F', 'I', 'F', 0}) && d.length >= 7) {
            text = "JFIF " + (d[5] & 0xFF) + "." + String.format("%02d", d[6] & 0xFF);
        } else if (m == 0xE0 && beginnt(d, new byte[] {'J', 'F', 'X', 'X', 0})) {
            text = "JFIF-Erweiterung (Vorschaubild)";
        } else if (m == APP1 && beginnt(d, EXIF)) {
            text = "EXIF";
        } else if (m == APP1 && beginnt(d, XMP)) {
            text = "XMP-Paket";
        } else if (m == APP1 && d.length >= 29 && beginnt(d, java.util.Arrays.copyOf(XMP_ERW, 29))) {
            text = "XMP-Erweiterung";
        } else if (m == 0xE2 && beginnt(d, "ICC_PROFILE".getBytes(StandardCharsets.US_ASCII))) {
            text = "ICC-Farbprofil";
        } else if (m == 0xEE && beginnt(d, "Adobe".getBytes(StandardCharsets.US_ASCII))) {
            text = "Adobe (Farbtransformation)";
        } else if (m >= 0xE0 && m <= 0xEF) {
            text = "Anwendungsdaten" + (d.length > 0 ? ": " + lesbar(d, 0, Math.min(d.length, 16)) : "");
        } else {
            text = null;
        }
        k.block(0, name(m), marke, ende - marke, 4, text);
    }

    private static String sofArt(int m) {
        int art = (m - 0xC0) & 3;
        String a = art == 2 ? "progressiv" : art == 3 ? "verlustfrei" : m == 0xC0 ? "Baseline" : "sequentiell";
        return m >= 0xC9 ? a + ", arithmetisch" : m >= 0xC5 && m != 0xC8 ? a + ", hierarchisch" : a;
    }

    /** Druckbarer Anfang eines Textes (bis zur ersten Null, hoechstens 60 Zeichen). */
    static String lesbar(byte[] d, int off, int len) {
        StringBuilder sb = new StringBuilder();
        for (int i = off; i < off + len && sb.length() < 60; i++) {
            int c = d[i] & 0xFF;
            if (c == 0) {
                break;
            }
            sb.append(c >= 0x20 && c < 0x7F ? (char) c : '.');
        }
        return sb.toString();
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
