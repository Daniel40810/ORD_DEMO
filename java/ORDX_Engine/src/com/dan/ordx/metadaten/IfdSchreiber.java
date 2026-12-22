package com.dan.ordx.metadaten;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

/**
 * Schreibt Verzeichnisse im Aufbau von TIFF (ab 0.7.0): fuer einen
 * EXIF-Block (JPEG APP1, PNG eXIf) oder angehaengt an eine TIFF-Datei.
 * Ein Verzeichnis kommt zuerst, dahinter seine Werte ueber 4 Byte (jeweils
 * auf gerade Stelle), dahinter seine Unterverzeichnisse.
 */
final class IfdSchreiber {

    /** Ein Eintrag: Wert in der Byte-Reihenfolge des Ziels, ein Unterverzeichnis oder 4 Byte wie gelesen. */
    static final class Eintrag {
        final int tag;
        final int typ;
        final long anzahl;
        final byte[] wert;
        final Knoten kind;
        final byte[] roh4;

        private Eintrag(int tag, int typ, long anzahl, byte[] wert, Knoten kind, byte[] roh4) {
            this.tag = tag;
            this.typ = typ;
            this.anzahl = anzahl;
            this.wert = wert;
            this.kind = kind;
            this.roh4 = roh4;
        }

        static Eintrag wert(int tag, int typ, long anzahl, byte[] wert) {
            return new Eintrag(tag, typ, anzahl, wert, null, null);
        }

        static Eintrag verweis(int tag, Knoten kind) {
            return new Eintrag(tag, 4, 1, null, kind, null);
        }

        /** Eintrag einer vorhandenen Datei: die 4 Byte bleiben (Verweise bleiben gueltig, weil nur angehaengt wird). */
        static Eintrag roh(int tag, int typ, long anzahl, byte[] roh4) {
            return new Eintrag(tag, typ, anzahl, null, null, roh4);
        }

        int laenge() {
            return wert == null ? 0 : wert.length;
        }
    }

    /** Ein Verzeichnis. */
    static final class Knoten {
        final List<Eintrag> eintraege = new ArrayList<Eintrag>();
        long naechstes;

        void setzen(Eintrag e) {
            for (int i = 0; i < eintraege.size(); i++) {
                if (eintraege.get(i).tag == e.tag) {
                    eintraege.set(i, e);
                    return;
                }
            }
            eintraege.add(e);
        }

        void entfernen(int tag) {
            for (int i = eintraege.size() - 1; i >= 0; i--) {
                if (eintraege.get(i).tag == tag) {
                    eintraege.remove(i);
                }
            }
        }

        boolean leer() {
            return eintraege.isEmpty();
        }
    }

    private IfdSchreiber() {
    }

    /** EXIF-Block: Kopf II*, erstes Verzeichnis ab 8. */
    static byte[] block(Knoten wurzel) {
        byte[] r = region(wurzel, false, 8);
        byte[] b = new byte[8 + r.length];
        b[0] = 'I';
        b[1] = 'I';
        b[2] = 42;
        b[4] = 8;
        System.arraycopy(r, 0, b, 8, r.length);
        return b;
    }

    static long groesse(Knoten k) {
        long g = 2 + 12L * k.eintraege.size() + 4;
        for (Eintrag e : k.eintraege) {
            if (e.wert != null && e.laenge() > 4) {
                g += (e.laenge() + 1) & ~1;
            }
        }
        for (Eintrag e : k.eintraege) {
            if (e.kind != null) {
                g += groesse(e.kind);
            }
        }
        return g;
    }

    /** Die Byte eines Verzeichnisses samt Werten und Unterverzeichnissen, das an Stelle basis (gerade) beginnt. */
    static byte[] region(Knoten k, boolean be, long basis) {
        byte[] out = new byte[(int) groesse(k)];
        schreiben(k, be, basis, out, 0);
        return out;
    }

    private static void schreiben(Knoten k, boolean be, long basis, byte[] out, int p) {
        List<Eintrag> l = new ArrayList<Eintrag>(k.eintraege);
        Collections.sort(l, new NachTag());
        int n = l.size();
        long werte = basis + p + 2 + 12L * n + 4;
        long kinder = werte;
        for (Eintrag e : l) {
            if (e.wert != null && e.laenge() > 4) {
                kinder += (e.laenge() + 1) & ~1;
            }
        }
        u16(out, p, n, be);
        int q = p + 2;
        long w = werte;
        long c = kinder;
        for (Eintrag e : l) {
            u16(out, q, e.tag, be);
            u16(out, q + 2, e.typ, be);
            u32(out, q + 4, e.anzahl, be);
            if (e.roh4 != null) {
                System.arraycopy(e.roh4, 0, out, q + 8, 4);
            } else if (e.kind != null) {
                u32(out, q + 8, c, be);
                schreiben(e.kind, be, basis, out, (int) (c - basis));
                c += groesse(e.kind);
            } else if (e.laenge() <= 4) {
                System.arraycopy(e.wert, 0, out, q + 8, e.laenge());
            } else {
                u32(out, q + 8, w, be);
                System.arraycopy(e.wert, 0, out, (int) (w - basis), e.laenge());
                w += (e.laenge() + 1) & ~1;
            }
            q += 12;
        }
        u32(out, q, k.naechstes, be);
    }

    /** Ordnet Eintraege nach Tag (benannte Klasse, README Regel 4). */
    static final class NachTag implements Comparator<Eintrag> {
        @Override
        public int compare(Eintrag a, Eintrag b) {
            return Integer.compare(a.tag, b.tag);
        }
    }

    /** Werte eines gelesenen Feldes in die Byte-Reihenfolge des Ziels. */
    static byte[] umdrehen(TiffStruktur.Feld f, boolean zielBe) {
        byte[] w = f.wert.clone();
        if (f.be == zielBe) {
            return w;
        }
        int g = f.groesse();
        int teil = (f.typ == 5 || f.typ == 10) ? 4 : g;
        if (teil <= 1) {
            return w;
        }
        for (int i = 0; i + teil <= w.length; i += teil) {
            for (int a = i, b = i + teil - 1; a < b; a++, b--) {
                byte t = w[a];
                w[a] = w[b];
                w[b] = t;
            }
        }
        return w;
    }

    static byte[] lang(long v, boolean be) {
        byte[] b = new byte[4];
        u32(b, 0, v, be);
        return b;
    }

    static void u16(byte[] b, int p, int v, boolean be) {
        if (be) {
            b[p] = (byte) (v >> 8);
            b[p + 1] = (byte) v;
        } else {
            b[p] = (byte) v;
            b[p + 1] = (byte) (v >> 8);
        }
    }

    static void u32(byte[] b, int p, long v, boolean be) {
        if (be) {
            b[p] = (byte) (v >> 24);
            b[p + 1] = (byte) (v >> 16);
            b[p + 2] = (byte) (v >> 8);
            b[p + 3] = (byte) v;
        } else {
            b[p] = (byte) v;
            b[p + 1] = (byte) (v >> 8);
            b[p + 2] = (byte) (v >> 16);
            b[p + 3] = (byte) (v >> 24);
        }
    }
}
