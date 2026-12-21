package com.dan.ordx.schreiber;

import java.util.Arrays;

/** Wachsender Bytepuffer mit Zahlen in Little- oder Big-Endian (fuer die eigenen Schreiber). */
final class Ausgabepuffer {

    private byte[] d;
    private int n;
    private final boolean bigEndian;

    Ausgabepuffer(int anfang, boolean bigEndian) {
        this.d = new byte[Math.max(64, anfang)];
        this.bigEndian = bigEndian;
    }

    private void platz(int mehr) {
        if (n + mehr > d.length) {
            d = Arrays.copyOf(d, Math.max(n + mehr, d.length * 2));
        }
    }

    int laenge() {
        return n;
    }

    Ausgabepuffer u8(int v) {
        platz(1);
        d[n++] = (byte) v;
        return this;
    }

    Ausgabepuffer u16(int v) {
        platz(2);
        if (bigEndian) {
            d[n++] = (byte) (v >> 8);
            d[n++] = (byte) v;
        } else {
            d[n++] = (byte) v;
            d[n++] = (byte) (v >> 8);
        }
        return this;
    }

    Ausgabepuffer u32(long v) {
        platz(4);
        if (bigEndian) {
            d[n++] = (byte) (v >> 24);
            d[n++] = (byte) (v >> 16);
            d[n++] = (byte) (v >> 8);
            d[n++] = (byte) v;
        } else {
            d[n++] = (byte) v;
            d[n++] = (byte) (v >> 8);
            d[n++] = (byte) (v >> 16);
            d[n++] = (byte) (v >> 24);
        }
        return this;
    }

    Ausgabepuffer bytes(byte[] b) {
        return bytes(b, 0, b.length);
    }

    Ausgabepuffer bytes(byte[] b, int off, int len) {
        platz(len);
        System.arraycopy(b, off, d, n, len);
        n += len;
        return this;
    }

    Ausgabepuffer text(String s) {
        for (int i = 0; i < s.length(); i++) {
            u8(s.charAt(i));
        }
        return this;
    }

    /** Schreibt einen 32-Bit-Wert an eine fruehere Stelle (Verweise nachtragen). */
    void u32An(int pos, long v) {
        int alt = n;
        n = pos;
        u32(v);
        n = alt;
    }

    byte[] fertig() {
        return Arrays.copyOf(d, n);
    }
}
