package com.dan.ordx.schreiber;

/**
 * Netpbm: PBM (P1/P4, 1 = schwarz), PGM (P2/P5, Hoechstwert 255), PPM
 * (P3/P6). ASCII-Zeilen hoechstens 70 Zeichen; RAW-PBM mit auf volle Byte
 * aufgefuellten Zeilen. Welche Variante, bestimmt die Inhaltsart.
 */
final class NetpbmSchreiber {

    private NetpbmSchreiber() {
    }

    static byte[] schreiben(Ausgabebild a, boolean ascii) {
        int w = a.breite;
        int h = a.hoehe;
        int typ = a.art == Ausgabebild.MONO ? 1 : a.art == Ausgabebild.GRAU ? 2 : 3;
        Ausgabepuffer p = new Ausgabepuffer(w * h * (ascii ? 4 * typ : typ) + 32, true);
        p.text("P" + (ascii ? typ : typ + 3) + "\n" + w + " " + h + "\n" + (typ == 1 ? "" : "255\n"));
        if (ascii) {
            int spalte = 0;
            int k = typ == 3 ? 3 : 1;
            for (int i = 0; i < w * h * k; i++) {
                String t;
                if (typ == 1) {
                    t = a.proben[i] != 0 ? "0" : "1";
                } else {
                    t = String.valueOf(a.proben[i] & 0xFF);
                }
                int naechste = spalte == 0 ? t.length() : spalte + 1 + t.length();
                boolean zeilenende = typ == 1 ? (i + 1) % w == 0 : false;
                if (naechste > 70) {
                    p.u8('\n');
                    spalte = 0;
                }
                if (spalte > 0) {
                    p.u8(' ');
                    spalte++;
                }
                p.text(t);
                spalte += t.length();
                if (zeilenende) {
                    p.u8('\n');
                    spalte = 0;
                }
            }
            if (spalte > 0) {
                p.u8('\n');
            }
        } else if (typ == 1) {
            int zeile = (w + 7) / 8;
            byte[] z = new byte[zeile];
            for (int y = 0; y < h; y++) {
                java.util.Arrays.fill(z, (byte) 0);
                for (int x = 0; x < w; x++) {
                    if (a.proben[y * w + x] == 0) {
                        z[x >> 3] |= (byte) (0x80 >> (x & 7));
                    }
                }
                p.bytes(z);
            }
        } else {
            p.bytes(a.proben, 0, w * h * (typ == 3 ? 3 : 1));
        }
        return p.fertig();
    }
}
