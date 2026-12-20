package com.dan.orddemo.generator.dokument;

import java.io.ByteArrayOutputStream;
import java.util.Arrays;
import java.util.zip.Adler32;
import java.util.zip.DataFormatException;
import java.util.zip.Inflater;

/**
 * Eigener zlib/Deflate-Kodierer fuer FlateDecode in den Pruef-PDFs (Nachtrag 3c):
 * ein Block mit festen Huffman-Codes, LZ77 mit einfacher Hash-Kette.
 *
 * Warum nicht java.util.zip.Deflater? Dessen Ausgabe haengt vom zlib des
 * Betriebssystems ab (wie bei den PNG-Dateien, Stufe 3b). Dieser Kodierer
 * erzeugt auf jedem Rechner dieselben Bytes; jeder Inflate-Dekoder liest sie.
 */
final class Flate {

    private static final int[] LAENGE_BASIS = {3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31,
        35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258};
    private static final int[] LAENGE_EXTRA = {0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3,
        4, 4, 4, 4, 5, 5, 5, 5, 0};
    private static final int[] ABSTAND_BASIS = {1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193,
        257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577};
    private static final int[] ABSTAND_EXTRA = {0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8,
        9, 9, 10, 10, 11, 11, 12, 12, 13, 13};
    private static final int FENSTER = 32768;
    private static final int KETTE = 64;

    private final ByteArrayOutputStream out = new ByteArrayOutputStream();
    private int puffer;
    private int anzahl;

    private Flate() {
    }

    /** zlib-Strom (Kopf 78 01, Deflate, Adler-32) - fuer /FlateDecode. */
    static byte[] zlib(byte[] daten) {
        Flate f = new Flate();
        f.out.write(0x78);
        f.out.write(0x01);
        f.deflate(daten);
        Adler32 a = new Adler32();
        a.update(daten, 0, daten.length);
        long s = a.getValue();
        f.out.write((int) (s >>> 24));
        f.out.write((int) (s >>> 16));
        f.out.write((int) (s >>> 8));
        f.out.write((int) s);
        byte[] z = f.out.toByteArray();
        pruefen(daten, z);
        return z;
    }

    /** Gegenprobe mit dem Inflater des JDK. */
    private static void pruefen(byte[] original, byte[] z) {
        Inflater inf = new Inflater();
        inf.setInput(z);
        byte[] zurueck = new byte[original.length + 16];
        try {
            int n = inf.inflate(zurueck);
            if (n != original.length || !inf.finished()
                || !Arrays.equals(original, Arrays.copyOf(zurueck, n))) {
                throw new IllegalStateException("Flate: Gegenprobe fehlgeschlagen");
            }
        } catch (DataFormatException e) {
            throw new IllegalStateException("Flate: " + e.getMessage(), e);
        } finally {
            inf.end();
        }
    }

    private void deflate(byte[] b) {
        bits(1, 1);                      // BFINAL
        bits(1, 2);                      // BTYPE 01: feste Huffman-Codes
        int n = b.length;
        int[] kopf = new int[1 << 15];
        Arrays.fill(kopf, -1);
        int[] vorher = new int[Math.max(1, n)];
        int i = 0;
        while (i < n) {
            int bestLaenge = 0;
            int bestAbstand = 0;
            if (i + 2 < n) {
                int h = hash(b, i);
                int k = kopf[h];
                int versuche = 0;
                while (k >= 0 && i - k <= FENSTER && versuche++ < KETTE) {
                    int l = 0;
                    while (l < 258 && i + l < n && b[k + l] == b[i + l]) {
                        l++;
                    }
                    if (l > bestLaenge) {
                        bestLaenge = l;
                        bestAbstand = i - k;
                    }
                    k = vorher[k];
                }
            }
            if (bestLaenge >= 3) {
                laenge(bestLaenge);
                abstand(bestAbstand);
                for (int j = 0; j < bestLaenge; j++) {
                    einfuegen(b, i + j, kopf, vorher, n);
                }
                i += bestLaenge;
            } else {
                zeichen(b[i] & 0xFF);
                einfuegen(b, i, kopf, vorher, n);
                i++;
            }
        }
        zeichen(256);
        if (anzahl > 0) {
            out.write(puffer & 0xFF);
        }
    }

    private static int hash(byte[] b, int i) {
        return (((b[i] & 0xFF) << 10) ^ ((b[i + 1] & 0xFF) << 5) ^ (b[i + 2] & 0xFF)) & 0x7FFF;
    }

    private static void einfuegen(byte[] b, int i, int[] kopf, int[] vorher, int n) {
        if (i + 2 < n) {
            int h = hash(b, i);
            vorher[i] = kopf[h];
            kopf[h] = i;
        }
    }

    private void zeichen(int s) {
        if (s < 144) {
            code(0x30 + s, 8);
        } else if (s < 256) {
            code(0x190 + s - 144, 9);
        } else if (s < 280) {
            code(s - 256, 7);
        } else {
            code(0xC0 + s - 280, 8);
        }
    }

    private void laenge(int l) {
        int i = LAENGE_BASIS.length - 1;
        while (LAENGE_BASIS[i] > l) {
            i--;
        }
        zeichen(257 + i);
        bits(l - LAENGE_BASIS[i], LAENGE_EXTRA[i]);
    }

    private void abstand(int d) {
        int i = ABSTAND_BASIS.length - 1;
        while (ABSTAND_BASIS[i] > d) {
            i--;
        }
        code(i, 5);
        bits(d - ABSTAND_BASIS[i], ABSTAND_EXTRA[i]);
    }

    /** Huffman-Code: hoechstes Bit zuerst. */
    private void code(int c, int laenge) {
        int r = 0;
        for (int i = 0; i < laenge; i++) {
            r = (r << 1) | ((c >> i) & 1);
        }
        bits(r, laenge);
    }

    /** Wert mit niedrigstem Bit zuerst. */
    private void bits(int wert, int n) {
        puffer |= wert << anzahl;
        anzahl += n;
        while (anzahl >= 8) {
            out.write(puffer & 0xFF);
            puffer >>>= 8;
            anzahl -= 8;
        }
    }
}
