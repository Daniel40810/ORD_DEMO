package com.dan.ordx.db;

import com.dan.ordx.quelle.Senke;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BLOB;

/**
 * Schreibt die Pixel (Stufe 3b) oder Abtastwerte (Stufe 3c) in einen
 * temporaeren BLOB, den PL/SQL bereitstellt (ORDX_FORMAT). Die SHA-256
 * darueber rechnet DBMS_CRYPTO in ORDX_INTERN - in der OJVM ist SHA-256 in
 * Java zu langsam (Rauchtest Stufe 3a: 18 s fuer 3,5 MB); ein Bild mit
 * 1280 x 720 Pixeln hat 3,7 MB RGBA, ein Klang mit 20 s Stereo 3,5 MB.
 */
final class BlobSenke extends Senke {

    private static final int BLOCK = 256 * 1024;

    private final BLOB blob;
    private final byte[] puffer = new byte[BLOCK];
    private int gefuellt;
    private long pos = 1;

    BlobSenke(BLOB blob) {
        this.blob = blob;
    }

    @Override
    public void schreiben(byte[] rgba, int off, int len) throws IOException {
        while (len > 0) {
            int n = Math.min(len, BLOCK - gefuellt);
            System.arraycopy(rgba, off, puffer, gefuellt, n);
            gefuellt += n;
            off += n;
            len -= n;
            if (gefuellt == BLOCK) {
                leeren();
            }
        }
    }

    private void leeren() throws IOException {
        if (gefuellt == 0) {
            return;
        }
        byte[] b = puffer;
        if (gefuellt < BLOCK) {
            b = new byte[gefuellt];
            System.arraycopy(puffer, 0, b, 0, gefuellt);
        }
        try {
            blob.setBytes(pos, b);
        } catch (SQLException e) {
            throw new IOException("BLOB schreiben ab Byte " + pos + ": " + e.getMessage(), e);
        }
        pos += gefuellt;
        gefuellt = 0;
    }

    @Override
    public void verwerfen() throws IOException {
        gefuellt = 0;
        pos = 1;
        try {
            blob.truncate(0);
        } catch (SQLException e) {
            throw new IOException("BLOB leeren: " + e.getMessage(), e);
        }
    }

    /** Schreibt den Rest; die Pruefsumme rechnet PL/SQL (null). */
    @Override
    public String sha256() throws IOException {
        leeren();
        return null;
    }
}
