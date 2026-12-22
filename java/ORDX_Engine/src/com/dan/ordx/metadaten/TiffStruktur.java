package com.dan.ordx.metadaten;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.nio.ByteBuffer;
import java.util.ArrayList;
import java.util.List;

/**
 * Daten im Aufbau von TIFF (ab 0.7.0): ein EXIF-Block aus JPEG (APP1) oder
 * PNG (eXIf) oder eine ganze TIFF-Datei. Liest Kopf und Verzeichnisse; die
 * Werte der Eintraege kommen als Byte in der Reihenfolge der Quelle.
 * Werte ueber 1 MB und Eintraege mit unbekanntem Typ bleiben ohne Wert
 * (wert == null). Jeder Verweis muss im Block liegen.
 */
final class TiffStruktur {

    static final int GRENZE_WERT = 1 << 20;
    static final int GRENZE_FELDER = 1000;

    static final int EXIF = 34665;
    static final int GPS = 34853;
    static final int INTEROP = 40965;
    static final int XMP = 700;
    static final int IPTC = 33723;
    static final int PHOTOSHOP = 34377;

    /** Ein Eintrag eines Verzeichnisses. */
    static final class Feld {
        final int tag;
        final int typ;
        final long anzahl;
        final byte[] wert;
        final boolean be;

        Feld(int tag, int typ, long anzahl, byte[] wert, boolean be) {
            this.tag = tag;
            this.typ = typ;
            this.anzahl = anzahl;
            this.wert = wert;
            this.be = be;
        }

        int groesse() {
            return groesseVon(typ);
        }

        /** Anzahl der Werte, die wirklich da sind. */
        int werte() {
            int g = groesse();
            return wert == null || g == 0 ? 0 : wert.length / g;
        }

        /** Ganze Zahl Nummer i (BYTE, SHORT, LONG, UNDEFINED ohne, SBYTE, SSHORT, SLONG mit Vorzeichen). */
        long zahl(int i) {
            int g = groesse();
            int p = i * g;
            switch (typ) {
                case 1: case 2: case 7:
                    return wert[p] & 0xFF;
                case 6:
                    return wert[p];
                case 3:
                    return u16(wert, p, be);
                case 8:
                    return (short) u16(wert, p, be);
                case 4: case 13:
                    return u32(wert, p, be);
                case 9:
                    return (int) u32(wert, p, be);
                default:
                    throw new IllegalStateException("kein ganzzahliger Typ " + typ);
            }
        }

        boolean ganz() {
            return typ == 1 || typ == 3 || typ == 4 || typ == 6 || typ == 7 || typ == 8 || typ == 9 || typ == 13;
        }

        boolean bruch() {
            return typ == 5 || typ == 10;
        }

        /** Bruch Nummer i: {Zaehler, Nenner}. */
        long[] bruch(int i) {
            int p = i * 8;
            if (typ == 5) {
                return new long[] {u32(wert, p, be), u32(wert, p + 4, be)};
            }
            return new long[] {(int) u32(wert, p, be), (int) u32(wert, p + 4, be)};
        }

        /** ASCII-Text: Teile zwischen NUL mit ", " verbunden, Rand ohne Leerzeichen. */
        String text() {
            if (wert == null) {
                return null;
            }
            StringBuilder sb = new StringBuilder();
            int a = 0;
            for (int i = 0; i <= wert.length; i++) {
                if (i == wert.length || wert[i] == 0) {
                    String t = zeichen(wert, a, i - a).trim();
                    if (t.length() > 0) {
                        sb.append(sb.length() > 0 ? ", " : "").append(t);
                    }
                    a = i + 1;
                }
            }
            return sb.toString();
        }
    }

    /** Ein Verzeichnis (IFD). */
    static final class Verzeichnis {
        final long versatz;
        final List<Feld> felder = new ArrayList<Feld>();
        long naechstes;

        Verzeichnis(long versatz) {
            this.versatz = versatz;
        }

        Feld feld(int tag) {
            for (Feld f : felder) {
                if (f.tag == tag) {
                    return f;
                }
            }
            return null;
        }
    }

    final Quelle q;
    final long basis;
    final long laenge;
    final boolean be;
    final long erstes;

    private TiffStruktur(Quelle q, long basis, long laenge, boolean be, long erstes) {
        this.q = q;
        this.basis = basis;
        this.laenge = laenge;
        this.be = be;
        this.erstes = erstes;
    }

    static TiffStruktur oeffnen(Quelle q, long basis, long laenge) throws Metadatenfehler, IOException {
        byte[] k = q.bytes(basis, 8);
        if (k.length < 8 || laenge < 8) {
            throw new Metadatenfehler("TIFF-Kopf zu kurz");
        }
        boolean be;
        if (k[0] == 'I' && k[1] == 'I') {
            be = false;
        } else if (k[0] == 'M' && k[1] == 'M') {
            be = true;
        } else {
            throw new Metadatenfehler("ohne TIFF-Kopf (II oder MM)");
        }
        if (u16(k, 2, be) != 42) {
            throw new Metadatenfehler("TIFF-Kennung " + u16(k, 2, be) + " statt 42");
        }
        return new TiffStruktur(q, basis, laenge, be, u32(k, 4, be));
    }

    /** Liest das Verzeichnis ab versatz (vom Anfang des Blocks). */
    Verzeichnis lesen(long versatz) throws Metadatenfehler, IOException {
        if (versatz < 8 || versatz + 2 > laenge) {
            throw new Metadatenfehler("Verzeichnis bei " + versatz + " ausserhalb des Blocks (" + laenge + " Byte)");
        }
        int n = u16(q.bytes(basis + versatz, 2), 0, be);
        if (n == 0 || n > GRENZE_FELDER) {
            throw new Metadatenfehler("Verzeichnis bei " + versatz + " mit " + n + " Eintraegen");
        }
        if (versatz + 2 + 12L * n > laenge) {
            throw new Metadatenfehler("Verzeichnis bei " + versatz + " reicht ueber das Ende des Blocks");
        }
        byte[] e = q.bytes(basis + versatz + 2, 12 * n + 4);
        Verzeichnis v = new Verzeichnis(versatz);
        for (int i = 0; i < n; i++) {
            int p = 12 * i;
            int tag = u16(e, p, be);
            int typ = u16(e, p + 2, be);
            long anzahl = u32(e, p + 4, be);
            int g = groesseVon(typ);
            byte[] wert = null;
            if (g > 0 && anzahl > 0 && anzahl <= GRENZE_WERT / g) {
                int gesamt = (int) (anzahl * g);
                if (gesamt <= 4) {
                    wert = new byte[gesamt];
                    System.arraycopy(e, p + 8, wert, 0, gesamt);
                } else {
                    long ort = u32(e, p + 8, be);
                    if (ort + gesamt <= laenge) {
                        wert = q.bytes(basis + ort, gesamt);
                        if (wert.length < gesamt) {
                            wert = null;
                        }
                    }
                }
            }
            v.felder.add(new Feld(tag, typ, anzahl, wert, be));
        }
        v.naechstes = e.length >= 12 * n + 4 ? u32(e, 12 * n, be) : 0;
        return v;
    }

    /** Unterverzeichnis, auf das ein Eintrag zeigt (EXIF, GPS, Interoperabilitaet); null, wenn keins. */
    Verzeichnis unter(Verzeichnis v, int tag) throws Metadatenfehler, IOException {
        Feld f = v == null ? null : v.feld(tag);
        if (f == null) {
            return null;
        }
        if (!f.ganz() || f.werte() < 1) {
            throw new Metadatenfehler("Verweis " + tag + " ohne Wert");
        }
        long ort = f.zahl(0);
        if (ort == v.versatz) {
            throw new Metadatenfehler("Verweis " + tag + " zeigt auf sein eigenes Verzeichnis");
        }
        return lesen(ort);
    }

    static int groesseVon(int typ) {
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

    static int u16(byte[] b, int p, boolean be) {
        int a = b[p] & 0xFF;
        int c = b[p + 1] & 0xFF;
        return be ? (a << 8) | c : (c << 8) | a;
    }

    static long u32(byte[] b, int p, boolean be) {
        long a = b[p] & 0xFF;
        long c = b[p + 1] & 0xFF;
        long d = b[p + 2] & 0xFF;
        long e = b[p + 3] & 0xFF;
        return be ? (a << 24) | (c << 16) | (d << 8) | e : (e << 24) | (d << 16) | (c << 8) | a;
    }

    /** Text aus Byte: UTF-8, wenn die Byte gueltiges UTF-8 sind, sonst ISO-8859-1. */
    static String zeichen(byte[] b, int off, int len) {
        try {
            return StandardCharsets.UTF_8.newDecoder()
                    .onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(b, off, len)).toString();
        } catch (CharacterCodingException e) {
            return new String(b, off, len, StandardCharsets.ISO_8859_1);
        }
    }
}
