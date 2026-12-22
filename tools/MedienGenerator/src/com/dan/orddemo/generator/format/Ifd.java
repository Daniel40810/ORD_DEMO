package com.dan.orddemo.generator.format;

import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.List;

/**
 * Ein Image File Directory nach TIFF 6.0 - gemeinsame Grundlage fuer den
 * TIFF-Schreiber und den EXIF-Block im JPEG.
 *
 * Werte bis 4 Byte stehen direkt im Eintrag, groessere im Datenbereich, der
 * unmittelbar auf das Verzeichnis folgt. Die Groesse haengt nur von Anzahl und
 * Laenge der Eintraege ab, nicht von den Werten - so lassen sich Zeiger auf
 * spaetere Bereiche nachtragen, nachdem das Layout berechnet ist.
 */
final class Ifd {

    static final int BYTE = 1;
    static final int ASCII = 2;
    static final int SHORT = 3;
    static final int LONG = 4;
    static final int RATIONAL = 5;
    static final int UNDEFINED = 7;

    private static final class Eintrag {
        final int tag;
        final int typ;
        final int anzahl;
        Object werte;      // byte[], int[] (SHORT), long[] (LONG), long[] Paare (RATIONAL)
        boolean roh;       // werte sind die Bytes der Datei (Nachtrag 7a: IPTC als LONG)

        Eintrag(int tag, int typ, int anzahl, Object werte) {
            this.tag = tag;
            this.typ = typ;
            this.anzahl = anzahl;
            this.werte = werte;
        }

        int laenge() {
            switch (typ) {
                case SHORT:    return 2 * anzahl;
                case LONG:     return 4 * anzahl;
                case RATIONAL: return 8 * anzahl;
                default:       return anzahl;
            }
        }
    }

    private final List<Eintrag> eintraege = new ArrayList<Eintrag>();

    Ifd ascii(int tag, String text) {
        byte[] b = (text + "\0").getBytes(Puffer.ASCII);
        return add(new Eintrag(tag, ASCII, b.length, b));
    }

    Ifd bytes(int tag, int typ, byte[] b) {
        return add(new Eintrag(tag, typ, b.length, b.clone()));
    }

    /**
     * Rohe Bytes unter einem beliebigen Typ: in der Datei stehen genau diese
     * Bytes, unabhaengig von der Byte-Reihenfolge (Nachtrag 7a: IPTC-IIM unter
     * Tag 33723 als LONG, wie Photoshop es schreibt).
     */
    Ifd roh(int tag, int typ, byte[] b) {
        int g = typ == SHORT ? 2 : typ == LONG ? 4 : typ == RATIONAL ? 8 : 1;
        if (b.length % g != 0) {
            throw new IllegalArgumentException("Tag " + tag + ": " + b.length + " Byte passen nicht zu Typ " + typ);
        }
        Eintrag e = new Eintrag(tag, typ, b.length / g, b.clone());
        e.roh = true;
        return add(e);
    }

    Ifd kurz(int tag, int... werte) {
        return add(new Eintrag(tag, SHORT, werte.length, werte.clone()));
    }

    Ifd lang(int tag, long... werte) {
        return add(new Eintrag(tag, LONG, werte.length, werte.clone()));
    }

    /** Rationale Werte als Paare: zaehler1, nenner1, zaehler2, nenner2 ... */
    Ifd rational(int tag, long... paare) {
        return add(new Eintrag(tag, RATIONAL, paare.length / 2, paare.clone()));
    }

    /** Setzt den Wert eines LONG-Eintrags nachtraeglich (z. B. Zeiger). */
    void setzeLang(int tag, long... werte) {
        for (Eintrag e : eintraege) {
            if (e.tag == tag) {
                if (e.typ != LONG || e.anzahl != werte.length) {
                    throw new IllegalStateException("Tag " + tag + " passt nicht");
                }
                e.werte = werte.clone();
                return;
            }
        }
        throw new IllegalStateException("Tag " + tag + " fehlt");
    }

    private Ifd add(Eintrag e) {
        for (Eintrag vorhanden : eintraege) {
            if (vorhanden.tag == e.tag) {
                throw new IllegalArgumentException("Tag doppelt: " + e.tag);
            }
        }
        eintraege.add(e);
        return this;
    }

    /** Groesse des Verzeichnisses ohne Datenbereich. */
    int verzeichnisGroesse() {
        return 2 + 12 * eintraege.size() + 4;
    }

    /** Groesse des Datenbereichs (Werte ueber 4 Byte, je auf gerade Laenge aufgefuellt). */
    int datenGroesse() {
        int n = 0;
        for (Eintrag e : eintraege) {
            int l = e.laenge();
            if (l > 4) {
                n += l + (l & 1);
            }
        }
        return n;
    }

    int gesamtGroesse() {
        return verzeichnisGroesse() + datenGroesse();
    }

    /**
     * Schreibt Verzeichnis und Datenbereich.
     *
     * @param p         Zielpuffer; seine aktuelle Groesse muss dem Offset entsprechen
     * @param offset    Position dieses Verzeichnisses relativ zum TIFF-Kopf
     * @param naechstes Offset des naechsten Verzeichnisses oder 0
     */
    void schreibe(Puffer p, long offset, long naechstes, boolean bigEndian) {
        List<Eintrag> sortiert = new ArrayList<Eintrag>(eintraege);
        Collections.sort(sortiert, new Comparator<Eintrag>() {
            @Override
            public int compare(Eintrag a, Eintrag b) {
                return Integer.compare(a.tag, b.tag);
            }
        });

        long datenOffset = offset + verzeichnisGroesse();
        Puffer daten = new Puffer(bigEndian);

        p.u16(sortiert.size());
        for (Eintrag e : sortiert) {
            byte[] wert = kodiere(e, bigEndian);
            p.u16(e.tag).u16(e.typ).u32(e.anzahl);
            if (wert.length <= 4) {
                p.bytes(wert);
                for (int i = wert.length; i < 4; i++) {
                    p.u8(0);
                }
            } else {
                p.u32(datenOffset + daten.groesse());
                daten.bytes(wert);
                if ((wert.length & 1) == 1) {
                    daten.u8(0);
                }
            }
        }
        p.u32(naechstes);
        p.bytes(daten.toByteArray());
    }

    private static byte[] kodiere(Eintrag e, boolean bigEndian) {
        if (e.roh) {
            return (byte[]) e.werte;
        }
        Puffer p = new Puffer(bigEndian, 32);
        switch (e.typ) {
            case SHORT:
                for (int v : (int[]) e.werte) {
                    p.u16(v);
                }
                break;
            case LONG:
            case RATIONAL:
                for (long v : (long[]) e.werte) {
                    p.u32(v);
                }
                break;
            default:
                p.bytes((byte[]) e.werte);
        }
        return p.toByteArray();
    }
}
