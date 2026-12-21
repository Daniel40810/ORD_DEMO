package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;

/**
 * WAP-Bitmap Typ 0: Mehrbyte-Zahlen fuer Typ, Breite, Hoehe; 1 Bit je Pixel,
 * 1 = weiss, Zeilen auf ganze Byte aufgefuellt. Dekoder in ORDX selbst.
 */
final class WbmpLeser {

    private WbmpLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser();
        long typ = mehrbyte(l);
        int kopf = l.u8();
        if (typ != 0 || (kopf & 0x9F) != 0) {
            throw new Bildfehler(Meldung.VARIANTE_UNBEKANNT, "WBMP Typ " + typ + " mit Kopfangabe " + kopf);
        }
        long w = mehrbyte(l);
        long h = mehrbyte(l);
        int zeile = (int) ((w + 7) / 8);
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, l.pos(), 0, "Typ 0, " + w + " \u00d7 " + h + " Pixel (Mehrbyte-Zahlen)");
            k.block(0, "Bilddaten", l.pos(), (long) zeile * h, 0, h + " Zeilen zu " + zeile + " Byte, 1 Bit je Pixel");
        }
        k.masse(w, h);
        k.inhalt("1BITMONOCHROME");
        k.kompression("NONE");
        k.einzelbilder(1);
        long ende = l.pos() + (long) zeile * h;
        if (ende > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, (ende - k.n) + " Byte fehlen").bei(k.n);
        }
        k.restPruefen(ende);

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            int bw = (int) w;
            byte[] rgba = new byte[bw * 4];
            k.pixelBeginn();
            long p = l.pos();
            for (int y = 0; y < h; y++) {
                byte[] z = k.bytes(p, zeile);
                p += zeile;
                for (int x = 0; x < bw; x++) {
                    int v = ((z[x >> 3] >> (7 - (x & 7))) & 1) == 1 ? 255 : 0;
                    rgba[4 * x] = (byte) v;
                    rgba[4 * x + 1] = (byte) v;
                    rgba[4 * x + 2] = (byte) v;
                    rgba[4 * x + 3] = (byte) 255;
                }
                k.pixelZeile(rgba, rgba.length);
            }
            k.pixelEnde();
            k.imDekoder = false;
        }
    }

    private static long mehrbyte(Leser l) throws IOException {
        long v = 0;
        for (int i = 0; i < 5; i++) {
            int c = l.u8();
            v = (v << 7) | (c & 0x7F);
            if ((c & 0x80) == 0) {
                return v;
            }
        }
        return -1;
    }
}
