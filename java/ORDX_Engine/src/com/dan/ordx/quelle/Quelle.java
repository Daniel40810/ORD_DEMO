package com.dan.ordx.quelle;

import java.io.IOException;

/**
 * Wahlfreier, nur lesender Zugriff auf einen Medieninhalt.
 *
 * Umsetzungen: ByteQuelle (Speicher), DateiQuelle (Datei),
 * PufferQuelle (Blockpuffer vor einer langsamen Quelle, z. B. einem LOB).
 * Positionen zaehlen ab 0.
 *
 * Abstrakte Klasse statt Interface mit Default-Methode: Default-Methoden
 * versteht der Quellparser der OJVM nicht (ORA-29536, Rauchtest Stufe 3a).
 */
public abstract class Quelle {

    /** Laenge des Inhalts in Byte. */
    public abstract long laenge() throws IOException;

    /**
     * Liest bis zu len Byte ab pos nach ziel[off...].
     *
     * @return Anzahl gelesener Byte; 0 nur, wenn pos am oder hinter dem Ende liegt
     */
    public abstract int lesen(long pos, byte[] ziel, int off, int len) throws IOException;

    /** Liest genau len Byte ab pos oder weniger, wenn das Ende vorher erreicht ist. */
    public byte[] bytes(long pos, int len) throws IOException {
        long rest = Math.max(0, laenge() - pos);
        int n = (int) Math.min(len, rest);
        byte[] b = new byte[n];
        int gelesen = 0;
        while (gelesen < n) {
            int r = lesen(pos + gelesen, b, gelesen, n - gelesen);
            if (r <= 0) {
                break;
            }
            gelesen += r;
        }
        if (gelesen < n) {
            byte[] k = new byte[gelesen];
            System.arraycopy(b, 0, k, 0, gelesen);
            return k;
        }
        return b;
    }
}
