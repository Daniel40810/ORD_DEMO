package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.zip.CRC32;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * PNG. STRUKTUR: Blockkette mit CRC jedes Blocks, IHDR zuerst, PLTE/tRNS,
 * IDAT zusammenhaengend, IEND als Ende; XMP (iTXt, auch komprimiert), EXIF
 * (eXIf), Einzelbilder bei APNG (acTL). VOLL: Dekodieren mit ImageIO, Pixel-
 * Pruefsumme; tRNS bei Graustufen und RGB wendet ORDX selbst an, weil sich
 * ImageIO darin je nach Java-Version unterscheidet.
 */
final class PngLeser {

    /** Kleine Bloecke werden ganz gelesen, grosse nur fuer die CRC durchlaufen. */
    private static final int BEHALTEN = 1 << 20;

    private static final String XMP_SCHLUESSEL = "XML:com.adobe.xmp";

    private PngLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser().bigEndian();
        l.setzen(8);
        k.block(0, "Signatur", 0, 8, 8, "PNG-Signatur 89 50 4E 47 0D 0A 1A 0A");
        CRC32 crc = new CRC32();
        byte[] puffer = new byte[65536];

        int farbtyp = -1;
        int tiefe = 0;
        int[] palette = null;
        int paletteAnzahl = 0;
        byte[] trns = null;
        boolean idat = false;
        boolean idatZuende = false;
        boolean iend = false;
        int einzelbilder = 1;

        while (l.rest() > 0) {
            long start = l.pos();
            if (l.rest() < 12) {
                if (k.beobachtet()) {
                    k.block(0, "Rest", start, l.rest(), 0, "abgeschnittener Block");
                }
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Block bei Byte " + start + " abgeschnitten")
                    .bei(start);
            }
            long laenge = l.u32();
            byte[] typBytes = l.bytes(4);
            String typ = new String(typBytes, StandardCharsets.ISO_8859_1);
            if (!blockname(typBytes) || laenge > Integer.MAX_VALUE) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein gueltiger Block bei Byte " + start).bei(start);
            }
            if (k.beobachtet()) {
                k.block(0, typ, start, 12 + laenge, 8, blocktext(k, typ, start + 8, laenge));
            }
            if (farbtyp < 0 && !typ.equals("IHDR")) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "erster Block ist " + typ + ", nicht IHDR").bei(start);
            }
            if (laenge + 4 > l.rest()) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                        "Block " + typ + " (Byte " + start + ") endet hinter dem Dateiende").bei(start);
            }
            crc.reset();
            crc.update(typBytes, 0, 4);
            byte[] d = null;
            if (laenge <= BEHALTEN && behalten(typ)) {
                d = l.bytes((int) laenge);
                crc.update(d, 0, d.length);
            } else {
                long rest = laenge;
                long p = l.pos();
                while (rest > 0) {
                    int n = k.q.lesen(p, puffer, 0, (int) Math.min(puffer.length, rest));
                    if (n <= 0) {
                        throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Block " + typ + " abgeschnitten").bei(start);
                    }
                    crc.update(puffer, 0, n);
                    p += n;
                    rest -= n;
                }
                l.setzen(p);
            }
            long gespeichert = l.u32();
            if (k.beobachtet()) {
                k.block(1, "CRC", start + 8 + laenge, 4, 0, gespeichert == crc.getValue()
                        ? String.format("CRC %08x stimmt", gespeichert)
                        : String.format("CRC gespeichert %08x, berechnet %08x", gespeichert, crc.getValue()));
            }
            if (gespeichert != crc.getValue()) {
                throw new Bildfehler(Meldung.PRUEFSUMME_FALSCH, String.format(
                        "Block %s bei Byte %d: CRC gespeichert %08x, berechnet %08x",
                        typ, start, gespeichert, crc.getValue())).bei(start + 8 + laenge);
            }

            if (d == null && behalten(typ)) {
                if (typ.equals("IHDR") || typ.equals("PLTE") || typ.equals("tRNS")) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Block " + typ + " mit " + laenge + " Byte").bei(start);
                }
                d = new byte[0];        // sehr grosser Zusatzblock: Inhalt wird nicht ausgewertet
            }
            if (typ.equals("IHDR")) {
                if (farbtyp >= 0 || d.length != 13) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IHDR doppelt oder nicht 13 Byte lang").bei(start);
                }
                long w = Metadaten.u32(d, 0, true);
                long h = Metadaten.u32(d, 4, true);
                tiefe = d[8] & 0xFF;
                farbtyp = d[9] & 0xFF;
                if (!gueltig(farbtyp, tiefe) || d[10] != 0 || d[11] != 0 || (d[12] & 0xFF) > 1) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IHDR mit Farbtyp " + farbtyp + ", Tiefe " + tiefe
                            + ", Kompression " + d[10] + ", Filter " + d[11] + ", Zeilensprung " + d[12]).bei(start);
                }
                k.masse(w, h);
                k.kompression(d[12] == 1 ? "DEFLATE-ADAM7" : "DEFLATE");
            } else if (typ.equals("PLTE")) {
                if (d.length % 3 != 0 || d.length / 3 > 256 || idat) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "PLTE mit " + d.length + " Byte oder nach IDAT")
                        .bei(start);
                }
                paletteAnzahl = d.length / 3;
                palette = new int[paletteAnzahl];
                for (int i = 0; i < paletteAnzahl; i++) {
                    palette[i] = ((d[3 * i] & 0xFF) << 16) | ((d[3 * i + 1] & 0xFF) << 8) | (d[3 * i + 2] & 0xFF);
                }
            } else if (typ.equals("tRNS")) {
                trns = d;
            } else if (typ.equals("IDAT")) {
                if (idatZuende) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "IDAT-Bloecke nicht zusammenhaengend").bei(start);
                }
                idat = true;
            } else if (typ.equals("IEND")) {
                iend = true;
                break;
            } else if (typ.equals("iTXt") || typ.equals("tEXt") || typ.equals("zTXt")) {
                text(k, typ, d, start);
            } else if (typ.equals("eXIf")) {
                k.exif(true);
                TiffBloecke.exif(k, d, 0, start + 8, 1);
                k.gps(Metadaten.gpsInExif(d, 0, d.length, k));
            } else if (typ.equals("acTL") && d.length >= 8) {
                einzelbilder = (int) Math.max(1, Metadaten.u32(d, 0, true));
            } else if (Character.isUpperCase(typ.charAt(0))) {
                throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "unbekannter kritischer Block " + typ).bei(start);
            }
            if (idat && !typ.equals("IDAT")) {
                idatZuende = true;
            }
        }
        if (!iend) {
            throw new Bildfehler(Meldung.ENDMARKE_FEHLT, "IEND-Block").bei(k.n);
        }
        if (!idat) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "kein IDAT-Block");
        }
        if (farbtyp == 3 && palette == null) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Palettenbild ohne PLTE");
        }
        k.einzelbilder(einzelbilder);
        k.restPruefen(l.pos());

        int[] schluessel = null;
        if (farbtyp == 0) {
            k.inhalt(tiefe == 1 && trns == null ? "1BITMONOCHROME" : Inhalt.grau(tiefe));
            if (trns != null && trns.length >= 2) {
                schluessel = new int[] {Metadaten.u16(trns, 0, true)};
            }
        } else if (farbtyp == 2) {
            k.inhalt(Inhalt.rgb(3 * tiefe));
            if (trns != null && trns.length >= 6) {
                schluessel = new int[] {Metadaten.u16(trns, 0, true), Metadaten.u16(trns, 2, true),
                    Metadaten.u16(trns, 4, true)};
            }
        } else if (farbtyp == 3) {
            int t = Inhalt.KEINE_TRANSPARENZ;
            if (trns != null) {
                if (trns.length > paletteAnzahl) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "tRNS laenger als die Palette");
                }
                t = Inhalt.TRANSPARENTE_FARBE;
                for (byte a : trns) {
                    int v = a & 0xFF;
                    if (v != 0 && v != 255) {
                        t = Inhalt.ALPHA;
                    }
                }
            }
            k.inhalt(Inhalt.lut(tiefe, palette, paletteAnzahl, t));
        } else if (farbtyp == 4) {
            k.inhalt(Inhalt.grauAlpha(2 * tiefe));
        } else {
            k.inhalt(Inhalt.rgba(4 * tiefe));
        }

        if (k.voll && k.dekodierbar()) {
            k.imDekoder = true;
            BufferedImage b = ImageIoDekoder.lesen(k, "png", 1);
            if (b != null) {
                ImageIoDekoder.massePruefen(k, b, k.breite(), k.hoehe());
                if (k.pixelGewuenscht()) {
                    Pixelwandler.zeilen(b, k, schluessel);
                }
            }
            k.imDekoder = false;
        }
    }

    private static boolean behalten(String typ) {
        return !typ.equals("IDAT") && !typ.equals("fdAT");
    }

    private static boolean blockname(byte[] t) {
        for (byte b : t) {
            if (!(b >= 'A' && b <= 'Z' || b >= 'a' && b <= 'z')) {
                return false;
            }
        }
        return true;
    }

    private static boolean gueltig(int farbtyp, int tiefe) {
        switch (farbtyp) {
            case 0:
                return tiefe == 1 || tiefe == 2 || tiefe == 4 || tiefe == 8 || tiefe == 16;
            case 3:
                return tiefe == 1 || tiefe == 2 || tiefe == 4 || tiefe == 8;
            case 2:
            case 4:
            case 6:
                return tiefe == 8 || tiefe == 16;
            default:
                return false;
        }
    }

    /** XMP in iTXt (auch komprimiert), tEXt oder zTXt mit dem Schluessel XML:com.adobe.xmp. */
    private static void text(Bildkontext k, String typ, byte[] d, long start) {
        int nul = 0;
        while (nul < d.length && d[nul] != 0) {
            nul++;
        }
        String schluessel = new String(d, 0, nul, StandardCharsets.ISO_8859_1);
        if (schluessel.equals("Raw profile type exif") || schluessel.equals("Raw profile type APP1")) {
            k.exif(true);
            return;
        }
        if (!schluessel.equals(XMP_SCHLUESSEL)) {
            return;
        }
        k.xmp(true);
        try {
            int p = nul + 1;
            boolean komprimiert;
            if (typ.equals("iTXt")) {
                komprimiert = d[p] == 1;
                p += 2;
                while (d[p] != 0) {
                    p++;            // Sprache
                }
                p++;
                while (d[p] != 0) {
                    p++;            // uebersetzter Schluessel
                }
                p++;
            } else {
                komprimiert = typ.equals("zTXt");
                if (komprimiert) {
                    p++;
                }
            }
            byte[] text = komprimiert ? inflate(d, p) : d;
            int off = komprimiert ? 0 : p;
            k.gps(Metadaten.gpsInXmp(text, off, text.length - off));
        } catch (RuntimeException | DataFormatException ex) {
            k.befundBei(start, Meldung.METADATEN_FEHLER, "XMP im Block " + typ + " nicht lesbar");
        }
    }

    private static byte[] inflate(byte[] d, int off) throws DataFormatException {
        Inflater inf = new Inflater();
        try {
            inf.setInput(d, off, d.length - off);
            ByteArrayOutputStream out = new ByteArrayOutputStream();
            byte[] b = new byte[8192];
            while (!inf.finished() && out.size() < 16 * 1024 * 1024) {
                int n = inf.inflate(b);
                if (n == 0 && (inf.needsInput() || inf.needsDictionary())) {
                    break;
                }
                out.write(b, 0, n);
            }
            return out.toByteArray();
        } finally {
            inf.end();
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Kurzer Text zu einem Block fuer den Beobachter; liest hoechstens 80 Byte. */
    private static String blocktext(Bildkontext k, String typ, long daten, long laenge) throws IOException {
        int n = (int) Math.max(0, Math.min(Math.min(laenge, 80), k.n - daten));
        byte[] d = n > 0 ? k.q.bytes(daten, n) : new byte[0];
        if (typ.equals("IHDR") && d.length >= 13) {
            int ft = d[9] & 0xFF;
            String art = ft == 0 ? "Grau" : ft == 2 ? "RGB" : ft == 3 ? "Palette" : ft == 4 ? "Grau mit Alpha"
                : ft == 6 ? "RGBA" : "Farbtyp " + ft;
            return "Bildkopf: " + Metadaten.u32(d, 0, true) + " \u00d7 " + Metadaten.u32(d, 4, true) + " Pixel, "
                + (d[8] & 0xFF) + " Bit, " + art + (d[12] == 1 ? ", Zeilensprung (Adam7)" : "");
        }
        if (typ.equals("PLTE")) {
            return "Palette mit " + laenge / 3 + " Farben";
        }
        if (typ.equals("tRNS")) {
            return "Transparenz (" + laenge + " Byte)";
        }
        if (typ.equals("IDAT")) {
            return "Bilddaten (zlib), " + laenge + " Byte";
        }
        if (typ.equals("IEND")) {
            return "Bildende";
        }
        if (typ.equals("tEXt") || typ.equals("zTXt") || typ.equals("iTXt")) {
            return (typ.equals("tEXt") ? "Text" : typ.equals("zTXt") ? "Text, komprimiert" : "Text (UTF-8)") + ": "
                + JpegLeser.lesbar(d, 0, d.length);
        }
        if (typ.equals("eXIf")) {
            return "EXIF";
        }
        if (typ.equals("acTL") && d.length >= 8) {
            return "Animation: " + Metadaten.u32(d, 0, true) + " Einzelbilder";
        }
        if (typ.equals("fcTL")) {
            return "Einzelbild-Steuerung";
        }
        if (typ.equals("fdAT")) {
            return "Einzelbild-Daten";
        }
        if (typ.equals("gAMA") && d.length >= 4) {
            return "Gamma " + Metadaten.u32(d, 0, true) / 100000.0;
        }
        if (typ.equals("sRGB")) {
            return "sRGB-Farbraum";
        }
        if (typ.equals("iCCP")) {
            return "ICC-Profil: " + JpegLeser.lesbar(d, 0, d.length);
        }
        if (typ.equals("cHRM")) {
            return "Prim\u00e4rfarben";
        }
        if (typ.equals("pHYs") && d.length >= 9) {
            return "Pixelma\u00dfe " + Metadaten.u32(d, 0, true) + " \u00d7 " + Metadaten.u32(d, 4, true)
                + (d[8] == 1 ? " je Meter" : " (Verh\u00e4ltnis)");
        }
        if (typ.equals("tIME") && d.length >= 7) {
            return String.format(java.util.Locale.ROOT, "Zeit %04d-%02d-%02d %02d:%02d:%02d",
                    Metadaten.u16(d, 0, true), d[2], d[3], d[4], d[5], d[6]);
        }
        if (typ.equals("bKGD")) {
            return "Hintergrundfarbe";
        }
        return Character.isUpperCase(typ.charAt(0)) ? "kritischer Block" : "Zusatzblock";
    }
}
