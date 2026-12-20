package oracle.sql;

import java.io.InputStream;
import java.sql.SQLException;

/**
 * Kompilier-Platzhalter fuer oracle.sql.BLOB (nur die Methoden, die ORDX nutzt).
 *
 * Nur damit NetBeans com.dan.ordx.db ohne ojdbc uebersetzen kann. Wird vor
 * dem eigentlichen Build nach build/stub-classes uebersetzt und kommt weder
 * ins JAR noch in die Datenbank; dort gilt die echte Klasse der OJVM.
 */
public class BLOB {

    public long length() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public byte[] getBytes(long pos, int length) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public InputStream getBinaryStream() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public int setBytes(long pos, byte[] bytes) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public void truncate(long len) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }
}
