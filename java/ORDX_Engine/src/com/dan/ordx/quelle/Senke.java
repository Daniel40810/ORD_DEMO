package com.dan.ordx.quelle;

import java.io.IOException;

/**
 * Nimmt Bytes fuer eine Pruefsumme auf: die dekodierten Pixel des ersten
 * Einzelbilds (RGBA, Stufe 3b) oder die Abtastwerte eines Klangs (16 Bit,
 * Little-Endian, Kanaele verschraenkt, Stufe 3c).
 *
 * Ausserhalb der Datenbank rechnet DigestSenke die SHA-256 in Java. In der
 * Datenbank schreibt BlobSenke in einen temporaeren BLOB, und DBMS_CRYPTO
 * rechnet die Pruefsumme (SHA-256 in Java ist in der OJVM zu langsam,
 * Rauchtest Stufe 3a). Abstrakte Klasse statt Interface: README Regel 3.
 */
public abstract class Senke {

    /** Haengt Bytes an. */
    public abstract void schreiben(byte[] b, int off, int len) throws IOException;

    /** Verwirft alles Geschriebene, z. B. wenn das Dekodieren abbricht. */
    public abstract void verwerfen() throws IOException;

    /** SHA-256 als 64 Hexziffern; null, wenn sie ausserhalb von Java entsteht (BlobSenke). */
    public abstract String sha256() throws IOException;

    /**
     * Ab 0.5.0 (Bildwerkstatt): true, wenn auch verlustbehaftete Formate (JPEG)
     * ihre Pixel liefern sollen. Fuer Pruefsummen nicht: die gibt es nur bei
     * verlustfreien Formaten.
     */
    public boolean auchVerlustbehaftet() {
        return false;
    }

    /** Ab 0.5.0: Seite eines mehrseitigen Bildes (TIFF), deren Pixel kommen sollen; 0 = erste. */
    public int seite() {
        return 0;
    }
}
