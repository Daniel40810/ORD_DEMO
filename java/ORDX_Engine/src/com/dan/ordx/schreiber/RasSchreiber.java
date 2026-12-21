package com.dan.ordx.schreiber;

/**
 * Sun Raster (Big-Endian): 1 Bit (1 = schwarz, ohne Farbtabelle), 8 Bit grau
 * ohne Farbtabelle, 8 Bit mit Farbtabelle (erst alle Rot, dann Gruen, Blau),
 * 24 Bit (Typ 1: BGR). Zeilen auf 16 Bit aufgefuellt. SUNRLE = Typ 2
 * (byte-kodiert, Fluchtzeichen 0x80) ueber alle Bilddaten.
 */
final class RasSchreiber {

    private RasSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean rle) {
        int w = a.breite;
        int h = a.hoehe;
        int tiefe = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.RGB ? 24 : 8;
        int zeile = ((w * tiefe + 15) / 16) * 2;
        byte[] daten = new byte[zeile * h];
        int k = a.kanaele();
        for (int y = 0; y < h; y++) {
            int b = y * zeile;
            for (int x = 0; x < w; x++) {
                int q = (y * w + x) * k;
                if (tiefe == 1) {
                    if (a.proben[q] == 0) {
                        daten[b + (x >> 3)] |= (byte) (0x80 >> (x & 7));
                    }
                } else if (tiefe == 8) {
                    daten[b + x] = a.proben[q];
                } else {
                    daten[b + 3 * x] = a.proben[q + 2];
                    daten[b + 3 * x + 1] = a.proben[q + 1];
                    daten[b + 3 * x + 2] = a.proben[q];
                }
            }
        }
        byte[] inhalt = rle ? rle(daten) : daten;
        int[] pal = a.art == Ausgabebild.LUT ? a.palette : null;
        Ausgabepuffer p = new Ausgabepuffer(inhalt.length + 1024, true);
        p.u32(0x59a66a95L).u32(w).u32(h).u32(tiefe).u32(inhalt.length).u32(rle ? 2 : 1);
        p.u32(pal != null ? 1 : 0).u32(pal != null ? 3L * pal.length : 0);
        if (pal != null) {
            for (int s = 16; s >= 0; s -= 8) {
                for (int c : pal) {
                    p.u8(c >> s);
                }
            }
        }
        p.bytes(inhalt);
        return p.fertig();
    }

    /** Byte-Kodierung: Lauf ab 3 gleichen Byte als 80 n v (n+1 mal v), 80 selbst als 80 00 bzw. Lauf. */
    private static byte[] rle(byte[] d) {
        Ausgabepuffer p = new Ausgabepuffer(d.length + 64, true);
        int i = 0;
        while (i < d.length) {
            int lauf = 1;
            while (i + lauf < d.length && lauf < 256 && d[i + lauf] == d[i]) {
                lauf++;
            }
            int v = d[i] & 0xFF;
            if (lauf >= 3 || v == 0x80 && lauf >= 2) {
                p.u8(0x80).u8(lauf - 1).u8(v);
            } else if (v == 0x80) {
                p.u8(0x80).u8(0);
            } else {
                for (int j = 0; j < lauf; j++) {
                    p.u8(v);
                }
            }
            i += lauf;
        }
        return p.fertig();
    }
}
