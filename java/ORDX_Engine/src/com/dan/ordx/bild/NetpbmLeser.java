package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import java.io.IOException;

/**
 * Netpbm: P1-P3 als Text (ASCII), P4-P6 binaer (RAW). Kopf mit Kommentaren;
 * binaer folgt genau ein Leerzeichen auf den letzten Kopfwert. Binaere
 * Dateien duerfen weitere Bilder anhaengen (Einzelbilder). Hoechstwert bis
 * 65535 (dann 2 Byte je Wert, Big-Endian). Dekoder in ORDX selbst:
 * Hoechstwert 255 unveraendert, 65535 obere 8 Bit, sonst gerundet gestreckt;
 * bei PBM ist 1 schwarz.
 */
final class NetpbmLeser {

    /** Kopf eines Netpbm-Bildes. */
    static final class Kopf {
        int typ;
        long breite;
        long hoehe;
        int max;
        long datenStart;
    }

    private NetpbmLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Text t = new Text(k, 0);
        Kopf kopf = kopf(t, k);
        if (k.beobachtet()) {
            k.block(0, "Kopf", 0, kopf.datenStart, 2, "P" + kopf.typ + ", " + kopf.breite + " \u00d7 " + kopf.hoehe
                    + (kopf.typ == 1 || kopf.typ == 4 ? "" : ", H\u00f6chstwert " + kopf.max));
        }
        k.masse(kopf.breite, kopf.hoehe);
        int typ = kopf.typ;
        if (typ == 1 || typ == 4) {
            k.inhalt("1BITMONOCHROME");
        } else if (typ == 2 || typ == 5) {
            k.inhalt(Inhalt.grau(Inhalt.bitsFuer(kopf.max)));
        } else {
            k.inhalt(Inhalt.rgb(3 * Inhalt.bitsFuer(kopf.max)));
        }
        k.kompression(typ <= 3 ? "ASCII" : "RAW");

        if (typ >= 4) {
            long ende = kopf.datenStart + datenLaenge(kopf);
            if (k.beobachtet()) {
                k.block(0, "Bilddaten", kopf.datenStart, datenLaenge(kopf), 0, "bin\u00e4r, " + kopf.hoehe + " Zeilen");
            }
            if (ende > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, String.format(
                        "Kopf nennt %d x %d Pixel (%d Byte), vorhanden sind %d Byte",
                        kopf.breite, kopf.hoehe, datenLaenge(kopf), k.n - kopf.datenStart)).bei(k.n);
            }
            int bilder = 1;
            while (ende + 3 <= k.n) {
                byte[] b = k.q.bytes(ende, 2);
                if (b[0] != 'P' || b[1] != '0' + typ) {
                    break;
                }
                Kopf weiterer = kopf(new Text(k, ende), k);
                long e2 = weiterer.datenStart + datenLaenge(weiterer);
                if (k.beobachtet()) {
                    k.block(0, "Bild " + (bilder + 1), ende, e2 - ende, 0, "weiteres Einzelbild, " + weiterer.breite
                            + " \u00d7 " + weiterer.hoehe);
                    k.block(1, "Kopf", ende, weiterer.datenStart - ende, 2, "P" + weiterer.typ);
                    k.block(1, "Bilddaten", weiterer.datenStart, datenLaenge(weiterer), 0, "bin\u00e4r");
                }
                if (e2 > k.n) {
                    throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, "Einzelbild " + (bilder + 1) + " abgeschnitten")
                        .bei(k.n);
                }
                bilder++;
                ende = e2;
            }
            k.einzelbilder(bilder);
            k.restPruefen(ende);
        } else {
            k.einzelbilder(1);
            Text daten = new Text(k, kopf.datenStart);
            long werte = kopf.breite * kopf.hoehe * (typ == 3 ? 3 : 1);
            long bis;
            try {
                bis = textDurchlaufen(k, daten, kopf, werte, null);
            } catch (Bildfehler x) {
                if (k.beobachtet()) {
                    k.block(0, "Bilddaten", kopf.datenStart, k.n - kopf.datenStart, 0, "Text, unvollst\u00e4ndig");
                }
                throw x;
            }
            daten.leerraum();
            if (k.beobachtet()) {
                long bild = daten.amEnde() ? k.n : Math.max(bis, daten.pos());
                k.block(0, "Bilddaten", kopf.datenStart, bild - kopf.datenStart, 0, "Text, " + werte + " Werte");
            }
            if (!daten.amEnde()) {
                if (k.beobachtet()) {
                    k.block(0, "Rest", daten.pos(), k.n - daten.pos(), 0, "Daten nach dem Ende des Bildes");
                }
                k.befundBei(daten.pos(), Meldung.DATEN_NACH_ENDE, k.n - daten.pos());
            }
        }

        if (k.voll && k.dekodierbar() && k.pixelGewuenscht()) {
            k.imDekoder = true;
            if (typ >= 4) {
                binaer(k, kopf);
            } else {
                k.pixelBeginn();
                textDurchlaufen(k, new Text(k, kopf.datenStart), kopf,
                        kopf.breite * kopf.hoehe * (typ == 3 ? 3 : 1), new byte[(int) kopf.breite * 4]);
                k.pixelEnde();
            }
            k.imDekoder = false;
        }
    }

    private static long datenLaenge(Kopf k) {
        int bps = k.max < 256 ? 1 : 2;
        long zeile;
        if (k.typ == 4) {
            zeile = (k.breite + 7) / 8;
        } else if (k.typ == 5) {
            zeile = k.breite * bps;
        } else {
            zeile = 3 * k.breite * bps;
        }
        return zeile * k.hoehe;
    }

    private static Kopf kopf(Text t, Bildkontext k) throws IOException, Bildfehler {
        Kopf kopf = new Kopf();
        int p = t.zeichen();
        int z = t.zeichen();
        if (p != 'P' || z < '1' || z > '6') {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein Netpbm-Kopf");
        }
        kopf.typ = z - '0';
        kopf.breite = t.zahl();
        kopf.hoehe = t.zahl();
        if (kopf.typ != 1 && kopf.typ != 4) {
            long max = t.zahl();
            if (max < 1 || max > 65535) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Hoechstwert " + max + " (erlaubt 1 bis 65535)");
            }
            kopf.max = (int) max;
        } else {
            kopf.max = 1;
        }
        if (kopf.breite <= 0 || kopf.hoehe <= 0) {
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, kopf.breite + " x " + kopf.hoehe + " Pixel");
        }
        if (kopf.typ >= 4) {
            int c = t.zeichen();          // genau ein Leerraumzeichen nach dem letzten Kopfwert
            if (!Text.leer(c)) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein Leerzeichen vor den Bilddaten");
            }
        }
        kopf.datenStart = t.pos();
        return kopf;
    }

    /**
     * Textdaten durchlaufen: anzahl Werte, jeder hoechstens max. Mit zeile
     * (RGBA-Puffer) werden die Pixel ausgegeben. Liefert die Position nach
     * dem letzten Wert.
     */
    private static long textDurchlaufen(Bildkontext k, Text t, Kopf kopf, long anzahl, byte[] zeile)
            throws IOException, Bildfehler {
        int w = (int) Math.min(kopf.breite, Integer.MAX_VALUE);
        int kanaele = kopf.typ == 3 ? 3 : 1;
        int x = 0;
        int kanal = 0;
        for (long i = 0; i < anzahl; i++) {
            long v;
            if (kopf.typ == 1) {
                t.leerraum();
                int c = t.zeichen();
                if (c != '0' && c != '1') {
                    throw fehlt(k, t, i, anzahl, c);
                }
                v = c - '0';
            } else {
                v = t.zahlOderMinus();
                if (v < 0) {
                    throw fehlt(k, t, i, anzahl, -1);
                }
                if (v > kopf.max) {
                    throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Wert " + v + " ueber dem Hoechstwert " + kopf.max)
                        .bei(t.pos());
                }
            }
            if (zeile != null) {
                int o = 4 * x;
                if (kopf.typ == 1) {
                    int g = v == 1 ? 0 : 255;
                    zeile[o] = (byte) g;
                    zeile[o + 1] = (byte) g;
                    zeile[o + 2] = (byte) g;
                } else if (kanaele == 1) {
                    int g = Inhalt.achtBitMax((int) v, kopf.max);
                    zeile[o] = (byte) g;
                    zeile[o + 1] = (byte) g;
                    zeile[o + 2] = (byte) g;
                } else {
                    zeile[o + kanal] = (byte) Inhalt.achtBitMax((int) v, kopf.max);
                }
                zeile[o + 3] = (byte) 255;
            }
            kanal++;
            if (kanal == kanaele) {
                kanal = 0;
                x++;
                if (x == w) {
                    x = 0;
                    if (zeile != null) {
                        k.pixelZeile(zeile, zeile.length);
                    }
                }
            }
        }
        return t.pos();
    }

    private static Bildfehler fehlt(Bildkontext k, Text t, long i, long anzahl, int c) {
        if (t.amEnde()) {
            return new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, i + " von " + anzahl + " Werten vorhanden").bei(k.n);
        }
        return new Bildfehler(Meldung.STRUKTUR_FEHLER, "unerwartetes Zeichen bei Byte " + (t.pos() - 1))
            .bei(t.pos() - 1);
    }

    private static void binaer(Bildkontext k, Kopf kopf) throws IOException {
        int w = (int) kopf.breite;
        int bps = kopf.max < 256 ? 1 : 2;
        int zeile = kopf.typ == 4 ? (w + 7) / 8 : (kopf.typ == 5 ? w : 3 * w) * bps;
        byte[] rgba = new byte[w * 4];
        long p = kopf.datenStart;
        k.pixelBeginn();
        for (int y = 0; y < kopf.hoehe; y++) {
            byte[] z = k.bytes(p, zeile);
            p += zeile;
            for (int x = 0; x < w; x++) {
                int o = 4 * x;
                if (kopf.typ == 4) {
                    int g = ((z[x >> 3] >> (7 - (x & 7))) & 1) == 1 ? 0 : 255;
                    rgba[o] = (byte) g;
                    rgba[o + 1] = (byte) g;
                    rgba[o + 2] = (byte) g;
                } else if (kopf.typ == 5) {
                    int g = Inhalt.achtBitMax(abtast(z, x, bps), kopf.max);
                    rgba[o] = (byte) g;
                    rgba[o + 1] = (byte) g;
                    rgba[o + 2] = (byte) g;
                } else {
                    for (int c = 0; c < 3; c++) {
                        rgba[o + c] = (byte) Inhalt.achtBitMax(abtast(z, 3 * x + c, bps), kopf.max);
                    }
                }
                rgba[o + 3] = (byte) 255;
            }
            k.pixelZeile(rgba, rgba.length);
        }
        k.pixelEnde();
    }

    private static int abtast(byte[] z, int i, int bps) {
        return bps == 1 ? z[i] & 0xFF : ((z[2 * i] & 0xFF) << 8) | (z[2 * i + 1] & 0xFF);
    }

    /** Zeichenweises Lesen mit Blockpuffer; Kommentare (# bis Zeilenende) zaehlen als Leerraum. */
    static final class Text {
        private final Bildkontext k;
        private long pos;
        private byte[] block = new byte[0];
        private long blockStart;

        Text(Bildkontext k, long start) {
            this.k = k;
            this.pos = start;
        }

        long pos() {
            return pos;
        }

        boolean amEnde() {
            return pos >= k.n;
        }

        /** Naechstes Zeichen oder -1 am Ende. */
        int zeichen() throws IOException {
            if (pos >= k.n) {
                pos++;
                return -1;
            }
            if (pos < blockStart || pos >= blockStart + block.length) {
                blockStart = pos;
                block = k.q.bytes(pos, (int) Math.min(65536, k.n - pos));
            }
            return block[(int) (pos++ - blockStart)] & 0xFF;
        }

        static boolean leer(int c) {
            return c == ' ' || c == '\t' || c == '\n' || c == '\r' || c == 0x0B || c == 0x0C;
        }

        /** Leerraum und Kommentare ueberspringen. */
        void leerraum() throws IOException {
            while (pos < k.n) {
                int c = zeichen();
                if (c == '#') {
                    while (pos < k.n) {
                        int d = zeichen();
                        if (d == '\n' || d == '\r') {
                            break;
                        }
                    }
                } else if (!leer(c)) {
                    pos--;
                    return;
                }
            }
        }

        /** Dezimalzahl nach Leerraum; Fehler, wenn keine kommt. */
        long zahl() throws IOException, Bildfehler {
            long v = zahlOderMinus();
            if (v < 0) {
                throw new Bildfehler(amEnde() ? Meldung.KOPF_UNVOLLSTAENDIG : Meldung.STRUKTUR_FEHLER,
                        "Zahl erwartet bei Byte " + pos).bei(pos);
            }
            return v;
        }

        /** Dezimalzahl nach Leerraum oder -1. Das Zeichen nach der Zahl bleibt ungelesen. */
        long zahlOderMinus() throws IOException {
            leerraum();
            long v = -1;
            while (pos < k.n) {
                int c = zeichen();
                if (c < '0' || c > '9') {
                    pos--;
                    break;
                }
                v = (v < 0 ? 0 : v * 10) + (c - '0');
                if (v > Integer.MAX_VALUE) {
                    return Long.MAX_VALUE;
                }
            }
            return v;
        }
    }
}
