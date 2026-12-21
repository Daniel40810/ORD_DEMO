package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;

/**
 * GIF87a/89a. STRUKTUR: Bildschirmbeschreibung, Farbtabellen, alle Bloecke
 * bis zum Trailer (3B), Einzelbilder zaehlen, Zeilensprung des ersten Bildes,
 * Transparenz (Grafiksteuerung), XMP ("XMP DataXMP"). VOLL: alle Einzelbilder
 * mit ImageIO, Pixel-Pruefsumme des ersten in seiner eigenen Groesse.
 */
final class GifLeser {

    private GifLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().littleEndian();
        l.setzen(6);
        int w = l.u16();
        int h = l.u16();
        int gepackt = l.u8();
        l.u8();     // Hintergrundfarbe
        l.u8();     // Seitenverhaeltnis
        int[] global = null;
        int globalBits = 0;
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, 6, 6, "Signatur " + new String(k.bytes(0, 6), "ISO-8859-1"));
            k.block(0, "Bildschirm", 6, 7, 0, "Logischer Bildschirm " + w + " \u00d7 " + h
                    + ((gepackt & 0x80) != 0 ? ", globale Farbtabelle mit " + (1 << ((gepackt & 7) + 1)) + " Farben"
                    : ", ohne globale Farbtabelle"));
            if ((gepackt & 0x80) != 0) {
                k.block(0, "Farbtabelle", 13, 3L * (1 << ((gepackt & 7) + 1)), 0, "globale Farbtabelle");
            }
        }
        if ((gepackt & 0x80) != 0) {
            globalBits = (gepackt & 7) + 1;
            global = farben(l.bytes(3 * (1 << globalBits)));
        }
        k.masse(w, h);

        int bilder = 0;
        boolean transparent = false;
        boolean zeilensprung = false;
        int[] palette = global;
        int paletteBits = globalBits;
        while (true) {
            if (l.rest() == 0) {
                if (bilder == 0) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "keine Bilddaten").bei(k.n);
                }
                throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "Trailer (3B) nach " + bilder + " Einzelbild(ern)")
                    .bei(k.n);
            }
            long pos = l.pos();
            int b = l.u8();
            if (b == 0x3B) {
                k.block(0, "Trailer", pos, 1, 1, "Dateiende (3B)");
                break;
            }
            if (b == 0x21) {
                int etikett = l.u8();
                if (etikett == 0xF9) {
                    byte[] gce = unterbloecke(l, true, k);
                    if (gce.length >= 1 && (gce[0] & 1) != 0) {
                        transparent = true;
                    }
                    if (k.beobachtet()) {
                        k.block(0, "Erweiterung F9", pos, l.pos() - pos, 2, "Grafiksteuerung"
                                + (gce.length >= 3 ? ", Pause " + (((gce[2] & 0xFF) << 8 | (gce[1] & 0xFF)) * 10) + " ms"
                                : "") + (gce.length >= 1 && (gce[0] & 1) != 0 ? ", transparente Farbe" : ""));
                    }
                } else if (etikett == 0xFF) {
                    byte[] app = unterbloecke(l, true, k);
                    if (app.length >= 11 && new String(app, 0, 11, "ISO-8859-1").equals("XMP DataXMP")) {
                        k.xmp(true);
                        k.gps(Metadaten.gpsInXmp(app, 11, app.length - 11));
                    }
                    if (k.beobachtet()) {
                        k.block(0, "Erweiterung FF", pos, l.pos() - pos, 2, "Anwendung "
                                + JpegLeser.lesbar(app, 0, Math.min(11, app.length)));
                    }
                } else {
                    unterbloecke(l, false, k);
                    if (k.beobachtet()) {
                        k.block(0, String.format("Erweiterung %02X", etikett), pos, l.pos() - pos, 2,
                                etikett == 0xFE ? "Kommentar" : etikett == 0x01 ? "Klartext" : "Erweiterung");
                    }
                }
            } else if (b == 0x2C) {
                int bx = l.u16();
                int by = l.u16();
                int bw = l.u16();
                int bh = l.u16();
                int g = l.u8();
                if (bw == 0 || bh == 0) {
                    throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, "Einzelbild " + (bilder + 1) + " mit "
                            + bw + " x " + bh + " Pixel").bei(pos);
                }
                int[] lokal = null;
                int lokalBits = 0;
                if ((g & 0x80) != 0) {
                    lokalBits = (g & 7) + 1;
                    lokal = farben(l.bytes(3 * (1 << lokalBits)));
                }
                long lzwPos = l.pos();
                int lzw = l.u8();
                if (lzw < 1 || lzw > 11) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "LZW-Startbreite " + lzw + " (Byte " + l.pos() + ")")
                        .bei(lzwPos);
                }
                try {
                    unterbloecke(l, false, k);
                } catch (java.io.EOFException x) {
                    if (k.beobachtet()) {
                        k.block(0, "Bild " + (bilder + 1), pos, k.n - pos, 0, bw + " \u00d7 " + bh
                                + ", Daten abgeschnitten");
                    }
                    throw x;
                }
                if (k.beobachtet()) {
                    k.block(0, "Bild " + (bilder + 1), pos, l.pos() - pos, 0, bw + " \u00d7 " + bh + " an " + bx + ", "
                            + by + ((g & 0x40) != 0 ? ", Zeilensprung" : ""));
                    k.block(1, "Bildbeschreibung", pos, 10, 1, "Lage und Gr\u00f6\u00dfe, Merker "
                            + String.format("%02X", g));
                    if (lokal != null) {
                        k.block(1, "Farbtabelle", pos + 10, 3L * (1 << lokalBits), 0, "lokale Farbtabelle mit "
                                + (1 << lokalBits) + " Farben");
                    }
                    k.block(1, "LZW-Daten", lzwPos, l.pos() - lzwPos, 1, "Startbreite " + lzw + " Bit, Unterbl\u00f6cke");
                }
                bilder++;
                if (bilder == 1) {
                    zeilensprung = (g & 0x40) != 0;
                    if (lokal != null) {
                        palette = lokal;
                        paletteBits = lokalBits;
                    }
                }
            } else {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, String.format("unbekannter Block %02X bei Byte %d", b, pos))
                    .bei(pos);
            }
        }
        if (bilder == 0) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "keine Bilddaten vor dem Trailer");
        }
        k.einzelbilder(bilder);
        k.kompression(zeilensprung ? "GIFLZW-INTERLACED" : "GIFLZW");
        int bits = palette == null ? 8 : paletteBits;
        k.inhalt(Inhalt.lut(bits, palette, palette == null ? 0 : palette.length,
                transparent ? Inhalt.TRANSPARENTE_FARBE : Inhalt.KEINE_TRANSPARENZ));
        k.restPruefen(l.pos());

        if (k.voll && k.dekodierbar()) {
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "gif", bilder);
            if (b != null && k.pixelGewuenscht()) {
                Pixelwandler.zeilen(b, k, null);
            }
            k.imDekoder = false;
        }
    }

    private static int[] farben(byte[] d) {
        int[] f = new int[d.length / 3];
        for (int i = 0; i < f.length; i++) {
            f[i] = ((d[3 * i] & 0xFF) << 16) | ((d[3 * i + 1] & 0xFF) << 8) | (d[3 * i + 2] & 0xFF);
        }
        return f;
    }

    /**
     * Unterbloecke bis zum Nullblock. Mit behalten: Inhalt zurueck (bei XMP
     * samt Laengenbytes, die dort Teil des Textes sind; hoechstens 1 MB).
     */
    private static byte[] unterbloecke(Leser l, boolean behalten, Bildkontext k) throws IOException {
        ByteArrayOutputStream out = behalten ? new ByteArrayOutputStream() : null;
        while (true) {
            int n = l.u8();
            if (n == 0) {
                break;
            }
            if (out != null && out.size() < (1 << 20)) {
                if (out.size() > 0) {
                    out.write(n);
                }
                byte[] b = l.bytes(n);
                out.write(b, 0, b.length);
            } else {
                if (l.pos() + n > k.n) {
                    throw new java.io.EOFException("Unterblock bei Byte " + (l.pos() - 1) + " endet hinter dem Dateiende");
                }
                l.ueberspringen(n);
            }
        }
        return out == null ? new byte[0] : out.toByteArray();
    }
}
