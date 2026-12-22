package com.dan.orddemo.generator.format;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;

/**
 * IPTC-IIM (Information Interchange Model) fuer die Pruefbilder (Nachtrag 7a):
 * Datensaetze 0x1C, Record, Nummer, Laenge (2 Byte, oder mit gesetztem
 * oberstem Bit die Anzahl der folgenden Laengenbytes), Daten. Dazu die
 * Photoshop-Ressource 0x0404, in der JPEG (APP13) und TIFF (Tag 34377) IIM
 * tragen.
 */
final class Iim {

    static final Charset LATIN1 = Charset.forName("ISO-8859-1");

    private final ByteArrayOutputStream out = new ByteArrayOutputStream(1024);
    private final Charset zeichensatz;

    /** @param utf8 sagt in 1:90 UTF-8 an (ESC % G); sonst ISO-8859-1 */
    Iim(boolean utf8) {
        zeichensatz = utf8 ? Puffer.UTF8 : LATIN1;
        if (utf8) {
            satz(1, 90, new byte[] {0x1B, 0x25, 0x47}, false);
        }
        satz(2, 0, new byte[] {0, 4}, false);                   // recordVersion 4
    }

    Iim text(int nummer, String text) {
        return text(nummer, text, false);
    }

    /** @param lang Laenge in der erweiterten Form (0x8004 + 4 Byte), auch wenn sie kurz ist */
    Iim text(int nummer, String text, boolean lang) {
        byte[] b = text.getBytes(zeichensatz);
        if (!new String(b, zeichensatz).equals(text)) {
            throw new IllegalArgumentException("IPTC 2:" + nummer + " nicht in " + zeichensatz + ": " + text);
        }
        return satz(2, nummer, b, lang);
    }

    /** Ein Datensatz mit Laengenangabe, die mehr Daten verspricht, als folgen (kaputt). */
    Iim abgeschnitten(int nummer, String text, int versprochen) {
        byte[] b = text.getBytes(zeichensatz);
        out.write(0x1C);
        out.write(2);
        out.write(nummer);
        out.write(versprochen >> 8);
        out.write(versprochen);
        out.write(b, 0, b.length);
        return this;
    }

    private Iim satz(int record, int nummer, byte[] daten, boolean lang) {
        out.write(0x1C);
        out.write(record);
        out.write(nummer);
        if (lang || daten.length > 0x7FFF) {
            out.write(0x80);
            out.write(0x04);
            out.write(daten.length >>> 24);
            out.write(daten.length >>> 16);
            out.write(daten.length >>> 8);
            out.write(daten.length);
        } else {
            out.write(daten.length >> 8);
            out.write(daten.length);
        }
        out.write(daten, 0, daten.length);
        return this;
    }

    byte[] bytes() {
        return out.toByteArray();
    }

    /** Photoshop-Ressource "8BIM", Kennung 0x0404, leerer Name, Daten auf gerade Laenge aufgefuellt. */
    static byte[] ressource(byte[] iim) {
        Puffer p = new Puffer(true, iim.length + 16);
        p.ascii("8BIM").u16(0x0404).u8(0).u8(0).u32(iim.length).bytes(iim);
        if ((iim.length & 1) == 1) {
            p.u8(0);
        }
        return p.toByteArray();
    }
}
