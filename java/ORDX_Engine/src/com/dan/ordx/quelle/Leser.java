package com.dan.ordx.quelle;

import java.io.EOFException;
import java.io.IOException;
import java.nio.charset.StandardCharsets;

/**
 * Lesezeiger ueber einer Quelle mit umschaltbarer Bytereihenfolge.
 *
 * Grundlage aller Formatleser: Ganzzahlen in Little- oder Big-Endian,
 * Kennungen (FourCC), Springen und Positionsangaben. Lesen ueber das Ende
 * hinaus wirft EOFException mit Position - die Leser machen daraus Befunde.
 */
public final class Leser {

    private final Quelle quelle;
    private final long laenge;
    private long pos;
    private boolean bigEndian;
    private final byte[] puffer = new byte[8];

    public Leser(Quelle quelle) throws IOException {
        this.quelle = quelle;
        this.laenge = quelle.laenge();
    }

    public Quelle quelle() {
        return quelle;
    }

    public Leser bigEndian() {
        bigEndian = true;
        return this;
    }

    public Leser littleEndian() {
        bigEndian = false;
        return this;
    }

    public long pos() {
        return pos;
    }

    public long laenge() {
        return laenge;
    }

    /** Byte bis zum Ende ab der aktuellen Position. */
    public long rest() {
        return laenge - pos;
    }

    public Leser setzen(long p) {
        this.pos = p;
        return this;
    }

    public Leser ueberspringen(long n) {
        this.pos += n;
        return this;
    }

    private void fuellen(int n) throws IOException {
        if (pos + n > laenge) {
            throw new EOFException("Inhalt endet bei Byte " + laenge + ", gebraucht bis " + (pos + n));
        }
        int gelesen = 0;
        while (gelesen < n) {
            int r = quelle.lesen(pos + gelesen, puffer, gelesen, n - gelesen);
            if (r <= 0) {
                throw new EOFException("Inhalt endet bei Byte " + (pos + gelesen));
            }
            gelesen += r;
        }
        pos += n;
    }

    public int u8() throws IOException {
        fuellen(1);
        return puffer[0] & 0xFF;
    }

    public int u16() throws IOException {
        fuellen(2);
        int a = puffer[0] & 0xFF;
        int b = puffer[1] & 0xFF;
        return bigEndian ? (a << 8) | b : (b << 8) | a;
    }

    public long u32() throws IOException {
        fuellen(4);
        long a = puffer[0] & 0xFF;
        long b = puffer[1] & 0xFF;
        long c = puffer[2] & 0xFF;
        long d = puffer[3] & 0xFF;
        return bigEndian ? (a << 24) | (b << 16) | (c << 8) | d : (d << 24) | (c << 16) | (b << 8) | a;
    }

    public int s32() throws IOException {
        return (int) u32();
    }

    /** Vier Byte als ASCII-Kennung (FourCC), z. B. "RIFF". */
    public String kennung() throws IOException {
        fuellen(4);
        return new String(puffer, 0, 4, StandardCharsets.ISO_8859_1);
    }

    public byte[] bytes(int n) throws IOException {
        if (pos + n > laenge) {
            throw new EOFException("Inhalt endet bei Byte " + laenge + ", gebraucht bis " + (pos + n));
        }
        byte[] b = quelle.bytes(pos, n);
        if (b.length < n) {
            throw new EOFException("Inhalt endet bei Byte " + (pos + b.length));
        }
        pos += n;
        return b;
    }

    /** n Byte als ISO-8859-1-Text. */
    public String text(int n) throws IOException {
        return new String(bytes(n), StandardCharsets.ISO_8859_1);
    }
}
