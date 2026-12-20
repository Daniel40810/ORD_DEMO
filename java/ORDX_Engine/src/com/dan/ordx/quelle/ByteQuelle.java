package com.dan.ordx.quelle;

/** Quelle ueber einem Byte-Feld im Speicher. */
public final class ByteQuelle extends Quelle {

    private final byte[] daten;

    public ByteQuelle(byte[] daten) {
        this.daten = daten;
    }

    @Override
    public long laenge() {
        return daten.length;
    }

    @Override
    public int lesen(long pos, byte[] ziel, int off, int len) {
        if (pos >= daten.length || len <= 0) {
            return 0;
        }
        int n = (int) Math.min(len, daten.length - pos);
        System.arraycopy(daten, (int) pos, ziel, off, n);
        return n;
    }
}
