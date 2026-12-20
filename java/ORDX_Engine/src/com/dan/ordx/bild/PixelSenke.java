package com.dan.ordx.bild;

import java.io.IOException;

/**
 * Nimmt die dekodierten Pixel des ersten Einzelbilds auf: RGBA mit 8 Bit je
 * Kanal, 4 Byte je Pixel, Zeilen von oben nach unten (doc/KONZEPT.md, Stufe 3b).
 *
 * Ausserhalb der Datenbank rechnet DigestSenke die SHA-256 in Java. In der
 * Datenbank schreibt BlobSenke die Pixel in einen temporaeren BLOB, und
 * DBMS_CRYPTO rechnet die Pruefsumme (SHA-256 in Java ist in der OJVM zu
 * langsam, Rauchtest Stufe 3a). Abstrakte Klasse statt Interface: Regel 3.
 */
public abstract class PixelSenke {

    /** Haengt Pixel an (len ist ein Vielfaches von 4). */
    public abstract void schreiben(byte[] rgba, int off, int len) throws IOException;

    /** Verwirft alles Geschriebene, z. B. wenn das Dekodieren abbricht. */
    public abstract void verwerfen() throws IOException;

    /** SHA-256 als 64 Hexziffern; null, wenn sie ausserhalb von Java entsteht (BlobSenke). */
    public abstract String sha256() throws IOException;
}
