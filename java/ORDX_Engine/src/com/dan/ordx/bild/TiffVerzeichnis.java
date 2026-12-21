package com.dan.ordx.bild;

import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.HashMap;
import java.util.Map;

/**
 * Datenmodell einer TIFF-Datei, das TiffLeser (Struktur) und TiffDekoder
 * (Pixel) gemeinsam nutzen: Tag-Nummern, Verzeichnis-Eintraege, Seiten und
 * das Lesen ihrer Werte. Eigene Klasse, damit zwischen Leser und Dekoder kein
 * Zyklus entsteht (SqlExport ordnet die Quellen nach Abhaengigkeiten).
 */
final class TiffVerzeichnis {

    static final int BREITE = 256;
    static final int HOEHE = 257;
    static final int BITS = 258;
    static final int KOMPRESSION = 259;
    static final int FARBMODELL = 262;
    static final int FUELLFOLGE = 266;
    static final int STREIFEN = 273;
    static final int KANAELE = 277;
    static final int ZEILEN = 278;
    static final int STREIFEN_BYTES = 279;
    static final int PLANAR = 284;
    static final int PRAEDIKTOR = 317;
    static final int FARBTABELLE = 320;
    static final int KACHEL_BREITE = 322;
    static final int KACHEL_HOEHE = 323;
    static final int KACHELN = 324;
    static final int KACHEL_BYTES = 325;
    static final int TINTENSATZ = 332;
    static final int ZUSATZKANAL = 338;
    static final int ZAHLENFORMAT = 339;
    static final int XMP = 700;
    static final int EXIF = 34665;
    static final int GPS = 34853;

    /** Ein Eintrag eines Verzeichnisses: Typ, Anzahl und Lage der Werte. */
    static final class Eintrag {
        final int typ;
        final long anzahl;
        final long pos;

        Eintrag(int typ, long anzahl, long pos) {
            this.typ = typ;
            this.anzahl = anzahl;
            this.pos = pos;
        }
    }

    /** Eine Seite: die Eintraege ihres Verzeichnisses. */
    static final class Seite {
        final int nummer;
        final Map<Integer, Eintrag> tags = new HashMap<Integer, Eintrag>();
        long naechste;

        Seite(int nummer) {
            this.nummer = nummer;
        }
    }

    private TiffVerzeichnis() {
    }

    /** Groesse eines Werts in Byte nach TIFF-Typ; 0 = unbekannt. */
    static int groesse(int typ) {
        switch (typ) {
            case 1: case 2: case 6: case 7:
                return 1;
            case 3: case 8:
                return 2;
            case 4: case 9: case 11: case 13:
                return 4;
            case 5: case 10: case 12:
                return 8;
            default:
                return 0;
        }
    }

    /** Ganzzahliger Wert i eines Eintrags (BYTE, SHORT, LONG, IFD). */
    static long wert(Leser l, Eintrag e, int i) throws IOException {
        int g = groesse(e.typ);
        l.setzen(e.pos + (long) i * g);
        if (g == 1) {
            return l.u8();
        }
        if (g == 2) {
            return e.typ == 8 ? (short) l.u16() : l.u16();
        }
        return l.u32();
    }

    static long[] werte(Leser l, Eintrag e) throws IOException {
        long[] w = new long[(int) Math.min(e.anzahl, 1 << 24)];
        for (int i = 0; i < w.length; i++) {
            w[i] = wert(l, e, i);
        }
        return w;
    }

    /** Erster Wert eines Tags oder vorgabe. */
    static long zahl(Leser l, Seite s, int tag, long vorgabe) throws IOException {
        Eintrag e = s.tags.get(tag);
        return e == null || e.anzahl < 1 ? vorgabe : wert(l, e, 0);
    }

    static String kompression(int k, int praediktor) {
        switch (k) {
            case 1: return "NONE";
            case 2: return "HUFFMAN3";
            case 3: return "FAX3";
            case 4: return "FAX4";
            case 5: return praediktor == 2 ? "LZWHDIFF" : "LZW";
            case 6:
            case 7: return "JPEG";
            case 8:
            case 32946: return "DEFLATE";
            case 32773: return "PACKBITS";
            default: return "TIFF-" + k;
        }
    }

    /** Ein Zusatzkanal ist Alpha (ExtraSamples 1 = vormultipliziert, 2 = nicht). */
    static boolean alpha(Leser l, Seite s, int spp, int fm) throws IOException {
        int farben = fm == 0 || fm == 1 || fm == 3 ? 1 : fm == 5 ? 4 : 3;
        if (spp <= farben) {
            return false;
        }
        long z = zahl(l, s, ZUSATZKANAL, 0);
        return z == 1 || z == 2;
    }
}
