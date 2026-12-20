package com.dan.ordx.quelle;

import java.io.IOException;
import java.io.InputStream;

/**
 * Liest eine Quelle der Reihe nach, fuer ImageIO und den XML-Parser; optional
 * nur einen Ausschnitt (Einzelbild im Film, Strom im PDF).
 */
public final class QuellenStrom extends InputStream {

    private final Quelle quelle;
    private final long ende;
    private long pos;
    private final byte[] eins = new byte[1];

    /** Ab start bis zum Ende der Quelle. */
    public QuellenStrom(Quelle quelle, long start) throws IOException {
        this(quelle, start, quelle.laenge() - start);
    }

    /** Nur laenge Byte ab start (begrenzt auf das Ende der Quelle). */
    public QuellenStrom(Quelle quelle, long start, long laenge) throws IOException {
        this.quelle = quelle;
        this.ende = Math.min(quelle.laenge(), start + Math.max(0, laenge));
        this.pos = start;
    }

    @Override
    public int read() throws IOException {
        int n = read(eins, 0, 1);
        return n <= 0 ? -1 : eins[0] & 0xFF;
    }

    @Override
    public int read(byte[] b, int off, int len) throws IOException {
        if (len == 0) {
            return 0;
        }
        if (pos >= ende) {
            return -1;
        }
        int n = quelle.lesen(pos, b, off, (int) Math.min(len, ende - pos));
        if (n <= 0) {
            return -1;
        }
        pos += n;
        return n;
    }

    @Override
    public long skip(long n) {
        long s = Math.max(0, Math.min(n, ende - pos));
        pos += s;
        return s;
    }

    @Override
    public int available() {
        return (int) Math.min(Integer.MAX_VALUE, ende - pos);
    }
}
