package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * Dekoder fuer TIFF-Seiten: Streifen, ein Kanalblock (PlanarConfiguration 1),
 * ohne Kompression, LZW (mit horizontalem Praediktor), Deflate, PackBits;
 * Graustufen (WhiteIsZero, BlackIsZero), RGB, Palette, je mit Alpha;
 * 1, 2, 4, 8 und 16 Bit. Andere Varianten (Kacheln, CCITT, JPEG, CMYK ...)
 * liefern ihre Eigenschaften, werden aber nicht dekodiert (Warnung).
 */
final class TiffDekoder {

    private TiffDekoder() {
    }

    static void seite(Bildkontext k, Leser l, TiffVerzeichnis.Seite s, boolean pixel) throws IOException, Bildfehler {
        int w = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.BREITE, 0);
        int h = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.HOEHE, 0);
        int spp = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KANAELE, 1);
        int bits = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.BITS, 1);
        int kompr = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KOMPRESSION, 1);
        int fm = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.FARBMODELL, spp >= 3 ? 2 : 1);
        int planar = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.PLANAR, 1);
        int praediktor = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.PRAEDIKTOR, 1);
        int zahlenformat = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.ZAHLENFORMAT, 1);
        long zps = TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.ZEILEN, 0xFFFFFFFFL);
        String grund = null;
        if (w <= 0 || h <= 0) {
            grund = "ohne Masse";
        } else if (s.tags.containsKey(TiffVerzeichnis.KACHELN)) {
            grund = "Kacheln";
        } else if (kompr != 1 && kompr != 5 && kompr != 8 && kompr != 32946 && kompr != 32773) {
            grund = "Kompression " + TiffVerzeichnis.kompression(kompr, praediktor);
        } else if (planar != 1 && spp > 1) {
            grund = "Kanaele getrennt (PlanarConfiguration 2)";
        } else if (fm != 0 && fm != 1 && fm != 2 && fm != 3) {
            grund = "Farbmodell " + fm;
        } else if (zahlenformat != 1) {
            grund = "Zahlenformat " + zahlenformat;
        } else if (bits != 1 && bits != 2 && bits != 4 && bits != 8 && bits != 16 || fm == 2 && bits < 8) {
            grund = bits + " Bit je Kanal";
        } else if (praediktor != 1 && praediktor != 2) {
            grund = "Praediktor " + praediktor;
        } else if (TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.FUELLFOLGE, 1) != 1) {
            grund = "Bitfolge umgekehrt (FillOrder 2)";
        } else if (kompr == 5 && altesLzw(k, l, s)) {
            grund = "LZW in der alten Schreibweise (vor TIFF 6.0)";
        }
        int farben = fm == 2 ? 3 : 1;
        if (grund == null && (spp < farben || fm == 3 && spp != 1 && !TiffVerzeichnis.alpha(l, s, spp, fm))) {
            grund = spp + " Kanaele bei Farbmodell " + fm;
        }
        if (grund != null) {
            k.befund(Meldung.NICHT_DEKODIERT, "Seite " + s.nummer + ": " + grund);
            return;
        }
        boolean alpha = TiffVerzeichnis.alpha(l, s, spp, fm);
        boolean bigEndian = l.quelle().bytes(0, 1)[0] == 'M';
        int[] palette = null;
        if (fm == 3) {
            TiffVerzeichnis.Eintrag t = s.tags.get(TiffVerzeichnis.FARBTABELLE);
            int anzahl = 1 << bits;
            if (t == null || t.anzahl < 3L * anzahl) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": Palettenbild ohne vollstaendige ColorMap");
            }
            palette = new int[anzahl];
            for (int i = 0; i < anzahl; i++) {
                int r = (int) TiffVerzeichnis.wert(l, t, i) >> 8;
                int g = (int) TiffVerzeichnis.wert(l, t, anzahl + i) >> 8;
                int b = (int) TiffVerzeichnis.wert(l, t, 2 * anzahl + i) >> 8;
                palette[i] = 0xFF000000 | (r << 16) | (g << 8) | b;
            }
        }

        long[] off = TiffVerzeichnis.werte(l, s.tags.get(TiffVerzeichnis.STREIFEN));
        TiffVerzeichnis.Eintrag lenE = s.tags.get(TiffVerzeichnis.STREIFEN_BYTES);
        long[] len = lenE == null ? null : TiffVerzeichnis.werte(l, lenE);
        int zeile = (int) (((long) w * spp * bits + 7) / 8);
        int zeilenJeStreifen = (int) Math.min(h, Math.max(1, zps));
        int streifen = (h + zeilenJeStreifen - 1) / zeilenJeStreifen;
        if (off.length < streifen) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": " + off.length + " Streifen, "
                    + streifen + " noetig");
        }
        byte[] rgba = new byte[w * 4];
        if (pixel) {
            k.pixelBeginn();
        }
        for (int i = 0; i < streifen; i++) {
            int zeilen = Math.min(zeilenJeStreifen, h - i * zeilenJeStreifen);
            int soll = zeile * zeilen;
            long n = len != null ? len[i] : soll;
            byte[] roh = k.bytes(off[i], (int) Math.min(n, Integer.MAX_VALUE - 8));
            byte[] daten = entpacken(kompr, roh, soll);
            if (daten.length < soll) {
                throw new Bildfehler(Meldung.DEKODIERFEHLER, "Seite " + s.nummer + ", Streifen " + (i + 1) + ": "
                        + daten.length + " statt " + soll + " Byte").bei(off[i]);
            }
            if (praediktor == 2) {
                praediktor(daten, zeilen, zeile, w, spp, bits, bigEndian);
            }
            if (pixel) {
                for (int y = 0; y < zeilen; y++) {
                    zeileWandeln(daten, y * zeile, w, spp, bits, fm, alpha, palette, bigEndian, rgba);
                    k.pixelZeile(rgba, rgba.length);
                }
            }
        }
        if (pixel) {
            k.pixelEnde();
        }
    }

    /** Alte LZW-Schreibweise (LSB zuerst): beginnt mit 00 und gesetztem untersten Bit. */
    private static boolean altesLzw(Bildkontext k, Leser l, TiffVerzeichnis.Seite s) throws IOException {
        TiffVerzeichnis.Eintrag e = s.tags.get(TiffVerzeichnis.STREIFEN);
        if (e == null) {
            return false;
        }
        byte[] b = k.q.bytes(TiffVerzeichnis.wert(l, e, 0), 2);
        return b.length == 2 && b[0] == 0 && (b[1] & 1) != 0;
    }

    static byte[] entpacken(int kompr, byte[] roh, int soll) throws Bildfehler {
        if (kompr == 1) {
            return roh;
        }
        if (kompr == 32773) {
            return packBits(roh, soll);
        }
        if (kompr == 5) {
            return lzw(roh, soll);
        }
        return deflate(roh, soll);
    }

    static byte[] packBits(byte[] ein, int soll) {
        byte[] aus = new byte[soll];
        int p = 0;
        int o = 0;
        while (p < ein.length && o < soll) {
            int n = ein[p++];
            if (n >= 0) {
                int c = Math.min(n + 1, Math.min(soll - o, ein.length - p));
                System.arraycopy(ein, p, aus, o, c);
                p += n + 1;
                o += c;
            } else if (n != -128) {
                if (p >= ein.length) {
                    break;
                }
                byte v = ein[p++];
                int c = Math.min(1 - n, soll - o);
                for (int i = 0; i < c; i++) {
                    aus[o++] = v;
                }
            }
        }
        return o == soll ? aus : java.util.Arrays.copyOf(aus, o);
    }

    private static byte[] deflate(byte[] ein, int soll) throws Bildfehler {
        Inflater inf = new Inflater();
        try {
            inf.setInput(ein);
            byte[] aus = new byte[soll];
            int o = 0;
            while (o < soll && !inf.finished()) {
                int n = inf.inflate(aus, o, soll - o);
                if (n == 0 && (inf.needsInput() || inf.needsDictionary())) {
                    break;
                }
                o += n;
            }
            return o == soll ? aus : java.util.Arrays.copyOf(aus, o);
        } catch (DataFormatException e) {
            throw new Bildfehler(Meldung.DEKODIERFEHLER, "Deflate: " + e.getMessage());
        } finally {
            inf.end();
        }
    }

    /**
     * LZW nach TIFF 6.0 (wie libtiff): Codes ab 9 Bit, hoechstwertiges Bit
     * zuerst; die Breite waechst, sobald der naechste freie Code 511, 1023
     * bzw. 2047 erreicht; ClearCode 256, EndOfInformation 257.
     */
    static byte[] lzw(byte[] ein, int soll) throws Bildfehler {
        int[] praefix = new int[4096];
        byte[] zeichen = new byte[4096];
        byte[] erstes = new byte[4096];
        int[] laenge = new int[4096];
        for (int i = 0; i < 256; i++) {
            zeichen[i] = (byte) i;
            erstes[i] = (byte) i;
            laenge[i] = 1;
        }
        byte[] aus = new byte[soll];
        int o = 0;
        int breite = 9;
        int naechster = 258;
        int alt = -1;
        long puffer = 0;
        int bits = 0;
        int p = 0;
        while (o < soll) {
            while (bits < breite && p < ein.length) {
                puffer = (puffer << 8) | (ein[p++] & 0xFF);
                bits += 8;
            }
            if (bits < breite) {
                break;
            }
            int code = (int) ((puffer >>> (bits - breite)) & ((1 << breite) - 1));
            bits -= breite;
            if (code == 257) {
                break;
            }
            if (code == 256) {
                breite = 9;
                naechster = 258;
                alt = -1;
                continue;
            }
            if (alt == -1) {
                if (code > 255) {
                    throw new Bildfehler(Meldung.DEKODIERFEHLER, "LZW: erster Code " + code);
                }
                aus[o++] = (byte) code;
                alt = code;
                continue;
            }
            int neu;
            if (code < naechster) {
                neu = code;
            } else if (code == naechster) {
                neu = -1;
            } else {
                throw new Bildfehler(Meldung.DEKODIERFEHLER, "LZW: Code " + code + " nicht in der Tabelle");
            }
            if (naechster >= 4096) {
                throw new Bildfehler(Meldung.DEKODIERFEHLER, "LZW: Tabelle voll ohne ClearCode");
            }
            byte anfang = neu >= 0 ? erstes[neu] : erstes[alt];
            praefix[naechster] = alt;
            zeichen[naechster] = anfang;
            erstes[naechster] = erstes[alt];
            laenge[naechster] = laenge[alt] + 1;
            int ausgabe = neu >= 0 ? neu : naechster;
            naechster++;
            int n = laenge[ausgabe];
            int c = ausgabe;
            for (int i = n - 1; i >= 0; i--) {
                if (o + i < soll) {
                    aus[o + i] = zeichen[c];
                }
                c = praefix[c];
            }
            o = Math.min(soll, o + n);
            if (naechster >= (1 << breite) - 1 && breite < 12) {
                breite++;
            }
            alt = ausgabe;
        }
        return o == soll ? aus : java.util.Arrays.copyOf(aus, o);
    }

    /** Horizontaler Praediktor: Werte sind Differenzen zum linken Nachbarn desselben Kanals. */
    private static void praediktor(byte[] d, int zeilen, int zeile, int w, int spp, int bits, boolean be) {
        if (bits == 8) {
            for (int y = 0; y < zeilen; y++) {
                int b = y * zeile;
                for (int i = spp; i < w * spp; i++) {
                    d[b + i] = (byte) (d[b + i] + d[b + i - spp]);
                }
            }
        } else if (bits == 16) {
            for (int y = 0; y < zeilen; y++) {
                int b = y * zeile;
                for (int i = spp; i < w * spp; i++) {
                    int v = u16(d, b + 2 * i, be) + u16(d, b + 2 * (i - spp), be);
                    setze16(d, b + 2 * i, v, be);
                }
            }
        }
    }

    private static int u16(byte[] d, int p, boolean be) {
        return be ? ((d[p] & 0xFF) << 8) | (d[p + 1] & 0xFF) : ((d[p + 1] & 0xFF) << 8) | (d[p] & 0xFF);
    }

    private static void setze16(byte[] d, int p, int v, boolean be) {
        if (be) {
            d[p] = (byte) (v >> 8);
            d[p + 1] = (byte) v;
        } else {
            d[p] = (byte) v;
            d[p + 1] = (byte) (v >> 8);
        }
    }

    /** Abtastwert j (0 ... w*spp-1) einer Zeile. */
    private static int wert(byte[] d, int basis, int j, int bits, boolean be) {
        if (bits == 8) {
            return d[basis + j] & 0xFF;
        }
        if (bits == 16) {
            return u16(d, basis + 2 * j, be);
        }
        int bit = j * bits;
        int b = d[basis + (bit >> 3)] & 0xFF;
        return (b >> (8 - bits - (bit & 7))) & ((1 << bits) - 1);
    }

    private static void zeileWandeln(byte[] d, int basis, int w, int spp, int bits, int fm, boolean alpha,
                                     int[] palette, boolean be, byte[] rgba) {
        int max = (1 << bits) - 1;
        for (int x = 0; x < w; x++) {
            int j = x * spp;
            int r;
            int g;
            int b;
            int a = 255;
            if (fm == 3) {
                int i = wert(d, basis, j, bits, be);
                int c = i < palette.length ? palette[i] : 0;
                r = (c >> 16) & 0xFF;
                g = (c >> 8) & 0xFF;
                b = c & 0xFF;
            } else if (fm == 2) {
                r = Inhalt.achtBit(wert(d, basis, j, bits, be), bits);
                g = Inhalt.achtBit(wert(d, basis, j + 1, bits, be), bits);
                b = Inhalt.achtBit(wert(d, basis, j + 2, bits, be), bits);
                if (alpha) {
                    a = Inhalt.achtBit(wert(d, basis, j + 3, bits, be), bits);
                }
            } else {
                int v = wert(d, basis, j, bits, be);
                if (fm == 0) {
                    v = max - v;
                }
                r = Inhalt.achtBit(v, bits);
                g = r;
                b = r;
                if (alpha) {
                    a = Inhalt.achtBit(wert(d, basis, j + 1, bits, be), bits);
                }
            }
            rgba[4 * x] = (byte) r;
            rgba[4 * x + 1] = (byte) g;
            rgba[4 * x + 2] = (byte) b;
            rgba[4 * x + 3] = (byte) a;
        }
    }
}
