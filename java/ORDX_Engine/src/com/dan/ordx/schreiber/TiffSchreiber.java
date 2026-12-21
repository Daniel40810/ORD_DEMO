package com.dan.ordx.schreiber;

import java.util.zip.Deflater;

/**
 * Schreibt TIFF 6.0 (Little-Endian, eine Seite): Streifen von etwa 8 KB oder
 * Kacheln von 64 x 64 Pixeln (Operator tiled); ohne Kompression, PackBits,
 * LZW, LZW mit horizontalem Praediktor (LZWHDIFF) oder Deflate (Adobe, 8).
 *
 * Inhalt: 1BITMONOCHROME (BlackIsZero, 1 = weiss), Palette mit 1, 2, 4, 8
 * Bit (ColorMap), 8-Bit-Grau, Grau mit Alpha, RGB, RGBA; Alpha als
 * ExtraSamples = 2 (nicht vormultipliziert). Den Praediktor gibt es nur bei
 * 8 Bit je Probe; das prueft die Werkstatt vorher.
 */
final class TiffSchreiber {

    static final int KACHEL = 64;
    private static final int STREIFEN_BYTES = 8192;

    private TiffSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, Schreiboptionen o) {
        int w = a.breite;
        int h = a.hoehe;
        int spp = a.kanaele();
        int bits = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.LUT ? a.bits : 8;
        int kompr = kompressionsnummer(o.kompression);
        boolean praediktor = o.kompression.equals("LZWHDIFF");

        Ausgabepuffer p = new Ausgabepuffer(w * h * spp / 2 + 1024, false);
        p.text("II").u16(42).u32(0);

        long[] off;
        long[] len;
        int rps = 0;
        if (o.kacheln) {
            int quer = (w + KACHEL - 1) / KACHEL;
            int hoch = (h + KACHEL - 1) / KACHEL;
            off = new long[quer * hoch];
            len = new long[quer * hoch];
            int zeile = (KACHEL * spp * bits + 7) / 8;
            for (int ty = 0; ty < hoch; ty++) {
                for (int tx = 0; tx < quer; tx++) {
                    byte[] roh = new byte[zeile * KACHEL];
                    for (int y = 0; y < KACHEL; y++) {
                        int sy = ty * KACHEL + y;
                        if (sy < h) {
                            packen(a, sy, tx * KACHEL, Math.min(KACHEL, w - tx * KACHEL), bits, roh, y * zeile);
                        }
                    }
                    if (praediktor) {
                        differenzen(roh, KACHEL, zeile, KACHEL, spp);
                    }
                    byte[] d = komprimieren(kompr, roh, zeile);
                    int i = ty * quer + tx;
                    off[i] = p.laenge();
                    len[i] = d.length;
                    p.bytes(d);
                    if ((p.laenge() & 1) != 0) {
                        p.u8(0);
                    }
                }
            }
        } else {
            int zeile = (w * spp * bits + 7) / 8;
            rps = Math.max(1, Math.min(h, STREIFEN_BYTES / Math.max(1, zeile)));
            int anzahl = (h + rps - 1) / rps;
            off = new long[anzahl];
            len = new long[anzahl];
            for (int s = 0; s < anzahl; s++) {
                int zeilen = Math.min(rps, h - s * rps);
                byte[] roh = new byte[zeile * zeilen];
                for (int y = 0; y < zeilen; y++) {
                    packen(a, s * rps + y, 0, w, bits, roh, y * zeile);
                }
                if (praediktor) {
                    differenzen(roh, zeilen, zeile, w, spp);
                }
                byte[] d = komprimieren(kompr, roh, zeile);
                off[s] = p.laenge();
                len[s] = d.length;
                p.bytes(d);
                if ((p.laenge() & 1) != 0) {
                    p.u8(0);
                }
            }
        }

        // Werte, die nicht in den Eintrag passen
        int[] bitsJeProbe = new int[spp];
        java.util.Arrays.fill(bitsJeProbe, bits);
        int bitsPos = spp > 2 ? feldShort(p, bitsJeProbe) : -1;
        int aufloesung = p.laenge();
        p.u32(72).u32(1);
        int farbtabelle = -1;
        if (a.art == Ausgabebild.LUT) {
            int[] pal = a.volle(bits);
            int[] t = new int[3 * pal.length];
            for (int i = 0; i < pal.length; i++) {
                t[i] = ((pal[i] >> 16) & 0xFF) * 257;
                t[pal.length + i] = ((pal[i] >> 8) & 0xFF) * 257;
                t[2 * pal.length + i] = (pal[i] & 0xFF) * 257;
            }
            farbtabelle = feldShort(p, t);
        }
        int offPos = off.length > 1 ? feldLong(p, off) : -1;
        int lenPos = len.length > 1 ? feldLong(p, len) : -1;
        if ((p.laenge() & 1) != 0) {
            p.u8(0);
        }

        // Verzeichnis (Eintraege nach Tag aufsteigend)
        int ifd = p.laenge();
        p.u32An(4, ifd);
        boolean alpha = a.art == Ausgabebild.GRAUA || a.art == Ausgabebild.RGBA;
        int foto = a.art == Ausgabebild.LUT ? 3 : a.art == Ausgabebild.RGB || a.art == Ausgabebild.RGBA ? 2 : 1;
        int eintraege = 12 + (praediktor ? 1 : 0) + (farbtabelle >= 0 ? 1 : 0) + (alpha ? 1 : 0)
                + (o.kacheln ? 2 : 1);
        p.u16(eintraege);
        eintrag(p, 256, 4, 1, w);
        eintrag(p, 257, 4, 1, h);
        if (bitsPos >= 0) {
            eintrag(p, 258, 3, spp, bitsPos);
        } else if (spp == 2) {
            p.u16(258).u16(3).u32(2).u16(bits).u16(bits);
        } else {
            eintrag(p, 258, 3, 1, bits);
        }
        eintrag(p, 259, 3, 1, kompr);
        eintrag(p, 262, 3, 1, foto);
        if (!o.kacheln) {
            eintrag(p, 273, 4, off.length, offPos >= 0 ? offPos : off[0]);
        }
        eintrag(p, 277, 3, 1, spp);
        if (!o.kacheln) {
            eintrag(p, 278, 4, 1, rps);
            eintrag(p, 279, 4, len.length, lenPos >= 0 ? lenPos : len[0]);
        }
        eintrag(p, 282, 5, 1, aufloesung);
        eintrag(p, 283, 5, 1, aufloesung);
        eintrag(p, 284, 3, 1, 1);
        eintrag(p, 296, 3, 1, 2);
        if (praediktor) {
            eintrag(p, 317, 3, 1, 2);
        }
        if (farbtabelle >= 0) {
            eintrag(p, 320, 3, 3 * (1 << bits), farbtabelle);
        }
        if (o.kacheln) {
            eintrag(p, 322, 4, 1, KACHEL);
            eintrag(p, 323, 4, 1, KACHEL);
            eintrag(p, 324, 4, off.length, offPos >= 0 ? offPos : off[0]);
            eintrag(p, 325, 4, len.length, lenPos >= 0 ? lenPos : len[0]);
        }
        if (alpha) {
            eintrag(p, 338, 3, 1, 2);
        }
        p.u32(0);
        return p.fertig();
    }

    static int kompressionsnummer(String k) {
        if (k.equals("PACKBITS")) {
            return 32773;
        }
        if (k.equals("LZW") || k.equals("LZWHDIFF")) {
            return 5;
        }
        if (k.equals("DEFLATE")) {
            return 8;
        }
        return 1;
    }

    /** Ein Eintrag; ein SHORT-Wert steht linksbuendig im Wertfeld. */
    private static void eintrag(Ausgabepuffer p, int tag, int typ, long anzahl, long wert) {
        p.u16(tag).u16(typ).u32(anzahl);
        if (typ == 3 && anzahl == 1) {
            p.u16((int) wert).u16(0);
        } else {
            p.u32(wert);
        }
    }

    private static int feldShort(Ausgabepuffer p, int[] werte) {
        int pos = p.laenge();
        for (int v : werte) {
            p.u16(v);
        }
        return pos;
    }

    private static int feldLong(Ausgabepuffer p, long[] werte) {
        if ((p.laenge() & 1) != 0) {
            p.u8(0);
        }
        int pos = p.laenge();
        for (long v : werte) {
            p.u32(v);
        }
        return pos;
    }

    /** Pixel x0 ... x0+anzahl-1 der Zeile y gepackt ab ziel[basis] (hoechstwertiges Bit zuerst). */
    private static void packen(Ausgabebild a, int y, int x0, int anzahl, int bits, byte[] ziel, int basis) {
        int k = a.kanaele();
        int w = a.breite;
        if (bits == 8) {
            System.arraycopy(a.proben, (y * w + x0) * k, ziel, basis, anzahl * k);
            return;
        }
        for (int x = 0; x < anzahl; x++) {
            int v = a.proben[y * w + x0 + x] & 0xFF;
            int bit = x * bits;
            ziel[basis + (bit >> 3)] |= (byte) (v << (8 - bits - (bit & 7)));
        }
    }

    /** Horizontaler Praediktor (8 Bit je Probe): Differenz zum linken Nachbarn desselben Kanals. */
    private static void differenzen(byte[] d, int zeilen, int zeile, int w, int spp) {
        for (int y = 0; y < zeilen; y++) {
            int b = y * zeile;
            for (int i = w * spp - 1; i >= spp; i--) {
                d[b + i] = (byte) (d[b + i] - d[b + i - spp]);
            }
        }
    }

    private static byte[] komprimieren(int kompr, byte[] roh, int zeile) {
        if (kompr == 32773) {
            Ausgabepuffer p = new Ausgabepuffer(roh.length + roh.length / 64 + 16, false);
            for (int z = 0; z < roh.length; z += zeile) {
                packBits(roh, z, Math.min(zeile, roh.length - z), p);
            }
            return p.fertig();
        }
        if (kompr == 5) {
            return lzw(roh);
        }
        if (kompr == 8) {
            Deflater d = new Deflater(6);
            try {
                d.setInput(roh);
                d.finish();
                Ausgabepuffer p = new Ausgabepuffer(roh.length / 2 + 64, false);
                byte[] puffer = new byte[16384];
                while (!d.finished()) {
                    int n = d.deflate(puffer);
                    p.bytes(puffer, 0, n);
                }
                return p.fertig();
            } finally {
                d.end();
            }
        }
        return roh;
    }

    /** PackBits je Zeile: Laeufe ab 3 gleichen Byte, sonst woertlich (je hoechstens 128). */
    static void packBits(byte[] d, int start, int n, Ausgabepuffer p) {
        int i = start;
        int ende = start + n;
        while (i < ende) {
            int lauf = 1;
            while (i + lauf < ende && lauf < 128 && d[i + lauf] == d[i]) {
                lauf++;
            }
            if (lauf >= 3) {
                p.u8(1 - lauf).u8(d[i]);
                i += lauf;
                continue;
            }
            int k = i;
            while (k < ende && k - i < 128) {
                if (k + 2 < ende && d[k] == d[k + 1] && d[k] == d[k + 2]) {
                    break;
                }
                k++;
            }
            p.u8(k - i - 1).bytes(d, i, k - i);
            i = k;
        }
    }

    /**
     * LZW nach TIFF 6.0, passend zum Dekoder von ORDX (TiffDekoder.lzw):
     * ClearCode am Anfang, Codes ab 9 Bit mit dem hoechstwertigen Bit zuerst.
     * Der Dekoder vergroessert die Breite, sobald sein naechster freier Code
     * 2^n - 1 erreicht; er traegt jeden Code einen Schritt spaeter ein als
     * der Kodierer. Der Kodierer vergroessert deshalb bei 2^n und vor EOI
     * schon bei 2^n - 1. Bei 4094 Eintraegen kommt ein neuer ClearCode.
     */
    static byte[] lzw(byte[] d) {
        Ausgabepuffer p = new Ausgabepuffer(d.length / 2 + 64, false);
        int[] schluessel = new int[16384];
        int[] code = new int[16384];
        long puffer = 0;
        int bits = 0;
        int breite = 9;
        int naechster = 258;
        java.util.Arrays.fill(schluessel, -1);
        // ClearCode
        puffer = (puffer << breite) | 256;
        bits += breite;
        if (d.length == 0) {
            puffer = (puffer << breite) | 257;
            bits += breite;
            return ausgeben(p, puffer, bits, true);
        }
        int wort = d[0] & 0xFF;
        for (int i = 1; i < d.length; i++) {
            int c = d[i] & 0xFF;
            int s = (wort << 8) | c;
            int h = (s * 0x9E3779B1) >>> 18;
            while (schluessel[h] != -1 && schluessel[h] != s) {
                h = (h + 1) & 16383;
            }
            if (schluessel[h] == s) {
                wort = code[h];
                continue;
            }
            puffer = (puffer << breite) | wort;
            bits += breite;
            while (bits >= 8) {
                p.u8((int) (puffer >>> (bits - 8)));
                bits -= 8;
            }
            schluessel[h] = s;
            code[h] = naechster++;
            if (naechster >= (1 << breite) && breite < 12) {
                breite++;
            }
            if (naechster >= 4094) {
                puffer = (puffer << breite) | 256;
                bits += breite;
                while (bits >= 8) {
                    p.u8((int) (puffer >>> (bits - 8)));
                    bits -= 8;
                }
                java.util.Arrays.fill(schluessel, -1);
                breite = 9;
                naechster = 258;
            }
            wort = c;
        }
        puffer = (puffer << breite) | wort;
        bits += breite;
        while (bits >= 8) {
            p.u8((int) (puffer >>> (bits - 8)));
            bits -= 8;
        }
        if (naechster + 1 >= (1 << breite) && breite < 12 && naechster > 258) {
            breite++;
        }
        puffer = (puffer << breite) | 257;
        bits += breite;
        return ausgeben(p, puffer, bits, true);
    }

    private static byte[] ausgeben(Ausgabepuffer p, long puffer, int bits, boolean auffuellen) {
        while (bits >= 8) {
            p.u8((int) (puffer >>> (bits - 8)));
            bits -= 8;
        }
        if (auffuellen && bits > 0) {
            p.u8((int) (puffer << (8 - bits)));
        }
        return p.fertig();
    }
}
