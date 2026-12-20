package oracle.sql;

import java.io.InputStream;
import java.sql.SQLException;

/**
 * Kompilier-Platzhalter fuer oracle.sql.BFILE (nur die Methoden, die ORDX nutzt).
 * Siehe BLOB: nur fuer den Build in NetBeans, nicht im JAR, nicht in der DB.
 */
public class BFILE {

    public void openFile() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public void closeFile() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public boolean isFileOpen() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public boolean fileExists() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public long length() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public byte[] getBytes(long pos, int length) throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public String getName() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public String getDirAlias() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }

    public InputStream getBinaryStream() throws SQLException {
        throw new UnsupportedOperationException("Platzhalter");
    }
}
