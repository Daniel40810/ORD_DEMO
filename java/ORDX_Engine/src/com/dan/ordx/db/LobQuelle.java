package com.dan.ordx.db;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BFILE;
import oracle.sql.BLOB;

/**
 * Quelle ueber einem BLOB oder BFILE der Datenbank (nur in der OJVM).
 *
 * Liest ueber getBytes (Positionen ab 1). Davor gehoert immer eine
 * PufferQuelle, damit jeder LOB-Zugriff einen ganzen Block holt.
 * Ein BFILE muss vor dem Lesen geoeffnet sein (siehe OrdxDb).
 */
final class LobQuelle extends Quelle {

    private final BLOB blob;
    private final BFILE bfile;
    private final long laenge;

    LobQuelle(BLOB blob) throws IOException {
        this.blob = blob;
        this.bfile = null;
        try {
            this.laenge = blob.length();
        } catch (SQLException e) {
            throw new IOException("BLOB-Laenge: " + e.getMessage(), e);
        }
    }

    LobQuelle(BFILE bfile) throws IOException {
        this.blob = null;
        this.bfile = bfile;
        try {
            this.laenge = bfile.length();
        } catch (SQLException e) {
            throw new IOException("BFILE-Laenge: " + e.getMessage(), e);
        }
    }

    @Override
    public long laenge() {
        return laenge;
    }

    @Override
    public int lesen(long pos, byte[] ziel, int off, int len) throws IOException {
        if (pos >= laenge || len <= 0) {
            return 0;
        }
        int n = (int) Math.min(len, laenge - pos);
        byte[] b;
        try {
            b = blob != null ? blob.getBytes(pos + 1, n) : bfile.getBytes(pos + 1, n);
        } catch (SQLException e) {
            throw new IOException("LOB lesen ab Byte " + pos + ": " + e.getMessage(), e);
        }
        if (b == null) {
            return 0;
        }
        System.arraycopy(b, 0, ziel, off, b.length);
        return b.length;
    }
}
