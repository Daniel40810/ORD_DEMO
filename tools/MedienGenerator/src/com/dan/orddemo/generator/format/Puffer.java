package com.dan.orddemo.generator.format;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;

/**
 * Wachsender Bytepuffer mit Schreibmethoden fuer Little- und Big-Endian.
 */
final class Puffer {

    static final Charset ASCII = Charset.forName("US-ASCII");
    static final Charset UTF8 = Charset.forName("UTF-8");

    private final ByteArrayOutputStream daten;
    private final boolean bigEndian;

    Puffer(boolean bigEndian) {
        this(bigEndian, 1024);
    }

    Puffer(boolean bigEndian, int kapazitaet) {
        this.daten = new ByteArrayOutputStream(kapazitaet);
        this.bigEndian = bigEndian;
    }

    Puffer u8(int v) {
        daten.write(v & 0xFF);
        return this;
    }

    Puffer u16(int v) {
        if (bigEndian) {
            daten.write((v >>> 8) & 0xFF);
            daten.write(v & 0xFF);
        } else {
            daten.write(v & 0xFF);
            daten.write((v >>> 8) & 0xFF);
        }
        return this;
    }

    Puffer u32(long v) {
        if (bigEndian) {
            daten.write((int) ((v >>> 24) & 0xFF));
            daten.write((int) ((v >>> 16) & 0xFF));
            daten.write((int) ((v >>> 8) & 0xFF));
            daten.write((int) (v & 0xFF));
        } else {
            daten.write((int) (v & 0xFF));
            daten.write((int) ((v >>> 8) & 0xFF));
            daten.write((int) ((v >>> 16) & 0xFF));
            daten.write((int) ((v >>> 24) & 0xFF));
        }
        return this;
    }

    Puffer bytes(byte[] b) {
        daten.write(b, 0, b.length);
        return this;
    }

    Puffer bytes(byte[] b, int von, int anzahl) {
        daten.write(b, von, anzahl);
        return this;
    }

    Puffer ascii(String s) {
        return bytes(s.getBytes(ASCII));
    }

    /** Liest 16 Bit Little-Endian aus einem Feld (fuer Kontrollen). */
    static int le16(byte[] b, int p) {
        return (b[p] & 0xFF) | ((b[p + 1] & 0xFF) << 8);
    }

    /** Liest 32 Bit Little-Endian (vorzeichenbehaftet) aus einem Feld. */
    static int le32(byte[] b, int p) {
        return (b[p] & 0xFF) | ((b[p + 1] & 0xFF) << 8) | ((b[p + 2] & 0xFF) << 16) | ((b[p + 3] & 0xFF) << 24);
    }

    int groesse() {
        return daten.size();
    }

    byte[] toByteArray() {
        return daten.toByteArray();
    }
}
