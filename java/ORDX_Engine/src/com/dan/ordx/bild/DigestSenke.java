package com.dan.ordx.bild;

import java.io.IOException;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

/** Pixel-Pruefsumme in Java (ausserhalb der Datenbank, z. B. Prueflauf und ORD_Studio). */
public final class DigestSenke extends PixelSenke {

    private MessageDigest md;

    public DigestSenke() throws IOException {
        verwerfen();
    }

    @Override
    public void schreiben(byte[] rgba, int off, int len) {
        md.update(rgba, off, len);
    }

    @Override
    public void verwerfen() throws IOException {
        try {
            md = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IOException("SHA-256 nicht verfuegbar", e);
        }
    }

    @Override
    public String sha256() {
        StringBuilder sb = new StringBuilder(64);
        for (byte x : md.digest()) {
            sb.append(String.format(Locale.ROOT, "%02x", x & 0xFF));
        }
        return sb.toString();
    }
}
