package com.dan.orddemo.generator.audio;

import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

/**
 * Ton-Pruefsumme (Nachtrag 3c): SHA-256 ueber alle Abtastwerte, umgerechnet
 * auf 16 Bit mit Vorzeichen, Little-Endian, Kanaele abwechselnd (verschraenkt).
 *
 * Regeln (gleich wie in der ORDX-Engine, doc/pruefung/stufe3c.md):
 * 16 Bit unveraendert - 8 Bit ohne Vorzeichen (v - 128) * 256 - 8 Bit mit
 * Vorzeichen v * 256 - mehr als 16 Bit die oberen 16 Bit (arithmetisch
 * geschoben) - mu-law und A-law nach G.711 (wie g711.c von Sun und FFmpeg) -
 * Gleitkomma: x * 32768, auf die naechste ganze Zahl (bei .5 zur geraden),
 * begrenzt auf -32768 ... 32767.
 *
 * Der Generator rechnet aus genau den Werten, die er in die Datei schreibt.
 * So ergibt derselbe Klang in WAV, AIFF und AIFC dieselbe Pruefsumme.
 */
public final class TonSumme {

    private final MessageDigest md;
    private final byte[] zwei = new byte[2];
    private long werte;

    public TonSumme() {
        try {
            md = MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Haengt einen 16-Bit-Wert an. */
    public void wert(int v16) {
        zwei[0] = (byte) v16;
        zwei[1] = (byte) (v16 >> 8);
        md.update(zwei, 0, 2);
        werte++;
    }

    /** Anzahl Werte (alle Kanaele). */
    public long anzahl() {
        return werte;
    }

    public String sha256() {
        StringBuilder sb = new StringBuilder(64);
        for (byte b : md.digest()) {
            sb.append(String.format(Locale.ROOT, "%02x", b & 0xFF));
        }
        return sb.toString();
    }

    // ------------------------------------------------------------ Umrechnung

    /** G.711 mu-law -> linear (16 Bit), wie ulaw2linear in g711.c. */
    public static int ulawZuLinear(int u) {
        u = ~u & 0xFF;
        int t = ((u & 0x0F) << 3) + 0x84;
        t <<= (u & 0x70) >> 4;
        return (u & 0x80) != 0 ? 0x84 - t : t - 0x84;
    }

    /** G.711 A-law -> linear (16 Bit), wie alaw2linear in g711.c. */
    public static int alawZuLinear(int a) {
        a = (a ^ 0x55) & 0xFF;
        int t = (a & 0x0F) << 4;
        int seg = (a & 0x70) >> 4;
        if (seg == 0) {
            t += 8;
        } else if (seg == 1) {
            t += 0x108;
        } else {
            t += 0x108;
            t <<= seg - 1;
        }
        return (a & 0x80) != 0 ? t : -t;
    }

    /** Gleitkommawert (-1 ... 1) -> 16 Bit: x * 32768, bei .5 zur geraden Zahl, begrenzt. */
    public static int gleitZu16(double x) {
        double v = Math.rint(x * 32768.0);
        if (v > 32767) {
            return 32767;
        }
        if (v < -32768) {
            return -32768;
        }
        return (int) v;
    }
}
