package com.dan.ordx.quelle;

import java.io.Closeable;
import java.io.File;
import java.io.IOException;
import java.io.RandomAccessFile;

/** Quelle ueber einer Datei (Pruefungen ausserhalb der Datenbank, ORD_Studio). */
public final class DateiQuelle extends Quelle implements Closeable {

    private final RandomAccessFile datei;

    public DateiQuelle(File f) throws IOException {
        this.datei = new RandomAccessFile(f, "r");
    }

    @Override
    public long laenge() throws IOException {
        return datei.length();
    }

    @Override
    public int lesen(long pos, byte[] ziel, int off, int len) throws IOException {
        if (pos >= datei.length() || len <= 0) {
            return 0;
        }
        datei.seek(pos);
        int n = datei.read(ziel, off, len);
        return Math.max(n, 0);
    }

    @Override
    public void close() throws IOException {
        datei.close();
    }
}
