package com.dan.ordx.ton;

import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.IOException;

/**
 * Dekodiert Abtastwerte in die Form der Ton-Pruefsumme (Stufe 3c): 16 Bit mit
 * Vorzeichen, Little-Endian, Kanaele verschraenkt - so, wie sie in der Datei
 * aufeinander folgen.
 *
 * Regeln: 16 Bit unveraendert; 8 Bit ohne Vorzeichen (v - 128) * 256; 8 Bit
 * mit Vorzeichen v * 256; mehr als 16 Bit die oberen 16 Bit (arithmetisch
 * geschoben); mu-law und A-law nach G.711 (g711.c, wie FFmpeg); Gleitkomma
 * x * 32768, zur naechsten ganzen Zahl (bei .5 zur geraden), begrenzt auf
 * -32768 ... 32767.
 *
 * Darstellungen als int (README Regel 4: kein switch ueber Enums).
 */
public final class Abtastwerte {

    public static final int KEINE = 0;
    public static final int U8 = 1;
    public static final int S8 = 2;
    public static final int S16LE = 3;
    public static final int S16BE = 4;
    public static final int S24LE = 5;
    public static final int S24BE = 6;
    public static final int S32LE = 7;
    public static final int S32BE = 8;
    public static final int F32LE = 9;
    public static final int F32BE = 10;
    public static final int F64LE = 11;
    public static final int F64BE = 12;
    public static final int ULAW = 13;
    public static final int ALAW = 14;

    private static final int BLOCK = 64 * 1024;
    private static final short[] ULAW_TABELLE = new short[256];
    private static final short[] ALAW_TABELLE = new short[256];

    static {
        for (int i = 0; i < 256; i++) {
            ULAW_TABELLE[i] = (short) ulaw(i);
            ALAW_TABELLE[i] = (short) alaw(i);
        }
    }

    private Abtastwerte() {
    }

    /** Byte je Abtastwert (ein Kanal); 0 fuer KEINE. */
    public static int bytes(int d) {
        if (d == U8 || d == S8 || d == ULAW || d == ALAW) {
            return 1;
        }
        if (d == S16LE || d == S16BE) {
            return 2;
        }
        if (d == S24LE || d == S24BE) {
            return 3;
        }
        if (d == S32LE || d == S32BE || d == F32LE || d == F32BE) {
            return 4;
        }
        if (d == F64LE || d == F64BE) {
            return 8;
        }
        return 0;
    }

    /** G.711 mu-law -> linear (ulaw2linear in g711.c). */
    static int ulaw(int u) {
        u = ~u & 0xFF;
        int t = ((u & 0x0F) << 3) + 0x84;
        t <<= (u & 0x70) >> 4;
        return (u & 0x80) != 0 ? 0x84 - t : t - 0x84;
    }

    /** G.711 A-law -> linear (alaw2linear in g711.c). */
    static int alaw(int a) {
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

    private static int gleit(double x) {
        if (x != x) {
            return 0;
        }
        double v = Math.rint(x * 32768.0);
        if (v > 32767) {
            return 32767;
        }
        if (v < -32768) {
            return -32768;
        }
        return (int) v;
    }

    /**
     * Dekodiert laenge Byte ab start und schreibt die 16-Bit-Werte in die Senke.
     * Ein unvollstaendiger letzter Wert zaehlt nicht.
     *
     * @return geschriebene Byte (2 je Wert)
     */
    public static long dekodieren(Quelle q, long start, long laenge, int d, Senke s) throws IOException {
        int bps = bytes(d);
        if (bps == 0) {
            throw new IllegalArgumentException("Darstellung " + d + " ist nicht dekodierbar");
        }
        long werte = laenge / bps;
        long rest = werte * bps;
        int block = BLOCK / bps * bps;
        byte[] aus = new byte[block / bps * 2];
        long pos = start;
        long ende = start + rest;
        long geschrieben = 0;
        while (pos < ende) {
            int len = (int) Math.min(block, ende - pos);
            byte[] b = q.bytes(pos, len);
            int n = b.length / bps;
            if (n == 0) {
                break;
            }
            umrechnen(b, n, d, aus);
            s.schreiben(aus, 0, 2 * n);
            geschrieben += 2L * n;
            pos += (long) n * bps;
            if (b.length < len) {
                break;
            }
        }
        return geschrieben;
    }

    private static void umrechnen(byte[] b, int n, int d, byte[] aus) {
        if (d == S16LE) {
            System.arraycopy(b, 0, aus, 0, 2 * n);
            return;
        }
        for (int i = 0; i < n; i++) {
            int v;
            if (d == S16BE) {
                v = (b[2 * i] << 8) | (b[2 * i + 1] & 0xFF);
            } else if (d == U8) {
                v = ((b[i] & 0xFF) - 128) << 8;
            } else if (d == S8) {
                v = b[i] << 8;
            } else if (d == ULAW) {
                v = ULAW_TABELLE[b[i] & 0xFF];
            } else if (d == ALAW) {
                v = ALAW_TABELLE[b[i] & 0xFF];
            } else if (d == S24LE) {
                v = (b[3 * i + 2] << 8) | (b[3 * i + 1] & 0xFF);
            } else if (d == S24BE) {
                v = (b[3 * i] << 8) | (b[3 * i + 1] & 0xFF);
            } else if (d == S32LE) {
                v = (b[4 * i + 3] << 8) | (b[4 * i + 2] & 0xFF);
            } else if (d == S32BE) {
                v = (b[4 * i] << 8) | (b[4 * i + 1] & 0xFF);
            } else if (d == F32LE || d == F32BE) {
                int o = 4 * i;
                int bits = d == F32LE
                    ? (b[o] & 0xFF) | (b[o + 1] & 0xFF) << 8 | (b[o + 2] & 0xFF) << 16 | (b[o + 3] & 0xFF) << 24
                    : (b[o + 3] & 0xFF) | (b[o + 2] & 0xFF) << 8 | (b[o + 1] & 0xFF) << 16 | (b[o] & 0xFF) << 24;
                v = gleit(Float.intBitsToFloat(bits));
            } else {
                int o = 8 * i;
                long bits = 0;
                for (int k = 0; k < 8; k++) {
                    int idx = d == F64LE ? o + 7 - k : o + k;
                    bits = (bits << 8) | (b[idx] & 0xFF);
                }
                v = gleit(Double.longBitsToDouble(bits));
            }
            aus[2 * i] = (byte) v;
            aus[2 * i + 1] = (byte) (v >> 8);
        }
    }
}
