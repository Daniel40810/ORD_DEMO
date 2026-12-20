package com.dan.ordx.bild;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.io.InputStream;

/** Liest eine Quelle der Reihe nach, fuer ImageIO. */
final class QuellenStrom extends InputStream {

    private final Quelle quelle;
    private final long laenge;
    private long pos;
    private final byte[] eins = new byte[1];

    QuellenStrom(Quelle quelle, long start) throws IOException {
        this.quelle = quelle;
        this.laenge = quelle.laenge();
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
        if (pos >= laenge) {
            return -1;
        }
        int n = quelle.lesen(pos, b, off, (int) Math.min(len, laenge - pos));
        if (n <= 0) {
            return -1;
        }
        pos += n;
        return n;
    }

    @Override
    public long skip(long n) {
        long s = Math.max(0, Math.min(n, laenge - pos));
        pos += s;
        return s;
    }

    @Override
    public int available() {
        return (int) Math.min(Integer.MAX_VALUE, laenge - pos);
    }
}
