package oracle.sql;

import java.sql.SQLException;

/**
 * Kompilier-Platzhalter fuer oracle.sql.CLOB (nur die Methoden, die ORDX nutzt).
 *
 * Wie BLOB und BFILE: nur fuer das Uebersetzen ohne ojdbc, kommt weder ins
 * JAR noch in die Datenbank; dort gilt die echte Klasse der OJVM.
 */
public class CLOB {

    public long length() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public String getSubString(long pos, int length) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public int setString(long pos, String str) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public void truncate(long len) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }
}
