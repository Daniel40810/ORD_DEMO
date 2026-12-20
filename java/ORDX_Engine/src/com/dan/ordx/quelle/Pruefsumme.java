package com.dan.ordx.quelle;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

/** SHA-256 ueber den ganzen Inhalt einer Quelle, in 64-KB-Schritten. */
public final class Pruefsumme {

    private Pruefsumme() {
    }

    /** SHA-256 als 64 Hexziffern in Kleinschrift. */
    public static String sha256(Quelle q) throws IOException {
        MessageDigest md;
        try {
            md = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IOException("SHA-256 nicht verfuegbar", e);
        }
        long n = q.laenge();
        byte[] b = new byte[65536];
        long pos = 0;
        while (pos < n) {
            int r = q.lesen(pos, b, 0, (int) Math.min(b.length, n - pos));
            if (r <= 0) {
                throw new IOException("Quelle endet vorzeitig bei Byte " + pos);
            }
            md.update(b, 0, r);
            pos += r;
        }
        StringBuilder sb = new StringBuilder(64);
        for (byte x : md.digest()) {
            sb.append(String.format(Locale.ROOT, "%02x", x & 0xFF));
        }
        return sb.toString();
    }
}
