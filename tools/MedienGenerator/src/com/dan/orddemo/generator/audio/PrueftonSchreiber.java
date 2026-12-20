package com.dan.orddemo.generator.audio;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;
import java.util.Locale;

import com.dan.orddemo.generator.Pruefton;

/**
 * Schreibt die Prueftoene (Nachtrag 3c) - Formatvarianten, die das Archiv
 * nicht enthaelt - und rechnet dabei die Ton-Pruefsumme aus genau den Werten,
 * die in der Datei stehen (Regeln in TonSumme).
 */
public final class PrueftonSchreiber {

    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset UTF8 = Charset.forName("UTF-8");

    /** IMA-ADPCM: Blockgroesse in Byte (Mono) und Werte je Block. */
    static final int ADPCM_BLOCK = 256;
    static final int ADPCM_WERTE = (ADPCM_BLOCK - 4) * 2 + 1;

    private static final int[] IMA_INDEX = {-1, -1, -1, -1, 2, 4, 6, 8, -1, -1, -1, -1, 2, 4, 6, 8};
    private static final int[] IMA_SCHRITT = {
        7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66,
        73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408,
        449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066,
        2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630,
        9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767
    };

    private static final short[] ALAW_SEGMENTE = {0x1F, 0x3F, 0x7F, 0xFF, 0x1FF, 0x3FF, 0x7FF, 0xFFF};

    /** Datei und Ton-Pruefsumme (null, wenn ORDX nicht dekodiert). */
    public static final class Ergebnis {
        public final byte[] daten;
        public final String tonSha256;
        public final long einzelwerte;

        Ergebnis(byte[] daten, String tonSha256, long einzelwerte) {
            this.daten = daten;
            this.tonSha256 = tonSha256;
            this.einzelwerte = einzelwerte;
        }
    }

    private PrueftonSchreiber() {
    }

    public static Ergebnis kodiere(Pruefton p, double[][] k, AudioMetadaten m) {
        int fs = p.getAbtastrate();
        switch (p) {
            case WAV_24BIT_EXT: return wavPcm(k, fs, 24, true, false, m);
            case WAV_FLOAT:     return wavFloat(k, fs, m);
            case WAV_MULAW:     return wavLaw(k, fs, 7, m);
            case WAV_ALAW:      return wavLaw(k, fs, 6, m);
            case WAV_IMA_ADPCM: return wavAdpcm(k, fs, m);
            case WAV_UNGERADE:  return wavPcm(k, fs, 16, false, true, m);
            case AU_ALAW_OFFEN: return au(k, fs, 27, true, m);
            case AU_LINEAR8:    return au(k, fs, 2, false, m);
            case AIFF_24BIT:    return aiff(k, fs, 24, false, m);
            default:            return aiff(k, fs, 16, true, m);
        }
    }

    // ------------------------------------------------------------------ Werte

    static int pcm24(double x) {
        long v = Math.round(x * 8388607.0);
        return (int) Math.max(-8388608, Math.min(8388607, v));
    }

    static int pcm8s(double x) {
        long v = Math.round(x * 127.0);
        return (int) Math.max(-128, Math.min(127, v));
    }

    /** G.711 A-law aus 16-Bit-Linearwert, wie linear2alaw in g711.c. */
    static int alaw(int pcm) {
        int maske;
        int v = pcm >> 3;
        if (v >= 0) {
            maske = 0xD5;
        } else {
            maske = 0x55;
            v = -v - 1;
        }
        int seg = 0;
        while (seg < 8 && v > ALAW_SEGMENTE[seg]) {
            seg++;
        }
        if (seg >= 8) {
            return (0x7F ^ maske) & 0xFF;
        }
        int a = seg << 4;
        a |= seg < 2 ? (v >> 1) & 0x0F : (v >> seg) & 0x0F;
        return (a ^ maske) & 0xFF;
    }

    // ------------------------------------------------------------------- WAV

    private static byte[] fmtPcm(int tag, int kanaele, int fs, int bits, int blockAlign, boolean mitCb) {
        Lw fmt = new Lw();
        fmt.u16(tag);
        fmt.u16(kanaele);
        fmt.u32(fs);
        fmt.u32(fs * blockAlign);
        fmt.u16(blockAlign);
        fmt.u16(bits);
        if (mitCb) {
            fmt.u16(0);
        }
        return fmt.toByteArray();
    }

    private static Ergebnis wavPcm(double[][] k, int fs, int bits, boolean extensible, boolean ungerade,
                                   AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        int bpw = bits / 8;
        int blockAlign = kanaele * bpw;
        TonSumme t = new TonSumme();
        Lw daten = new Lw();
        for (int i = 0; i < n; i++) {
            for (double[] kanal : k) {
                if (bits == 24) {
                    int v = pcm24(kanal[i]);
                    daten.write(v);
                    daten.write(v >> 8);
                    daten.write(v >> 16);
                    t.wert(v >> 8);
                } else {
                    int v = AudioSchreiber.pcm16(kanal[i]);
                    daten.u16(v);
                    t.wert(v);
                }
            }
        }
        byte[] fmt;
        if (extensible) {
            Lw f = new Lw();
            f.u16(0xFFFE);
            f.u16(kanaele);
            f.u32(fs);
            f.u32(fs * blockAlign);
            f.u16(blockAlign);
            f.u16(bits);
            f.u16(22);                       // cbSize
            f.u16(bits);                     // wValidBitsPerSample
            f.u32(kanaele == 2 ? 3 : 4);     // dwChannelMask: links+rechts bzw. Mitte
            // KSDATAFORMAT_SUBTYPE_PCM 00000001-0000-0010-8000-00AA00389B71
            f.write(new byte[] {1, 0, 0, 0, 0, 0, 0x10, 0, (byte) 0x80, 0, 0, (byte) 0xAA, 0, 0x38,
                                (byte) 0x9B, 0x71}, 0, 16);
            fmt = f.toByteArray();
        } else {
            fmt = fmtPcm(1, kanaele, fs, bits, blockAlign, false);
        }
        Lw riff = new Lw();
        riff.ascii("WAVE");
        riff.block("fmt ", fmt);
        byte[] info = AudioSchreiber.riffInfo(m);
        if (ungerade) {
            // Der letzte INFO-Unterblock (ISFT) ist ungerade lang und endet mit seinem
            // Fuellbyte. Ohne dieses Byte hat LIST eine ungerade Laenge; block() haengt
            // das Fuellbyte dann wieder an - spezifikationstreu, gleiche Bytes.
            int isft = m.getSoftware().getBytes(Charset.forName("ISO-8859-1")).length + 1;
            if ((isft & 1) == 0 || (info.length & 1) != 0) {
                throw new IllegalStateException("ISFT ist nicht ungerade lang - kein Fuellbyte am Ende von INFO");
            }
            byte[] kurz = new byte[info.length - 1];
            System.arraycopy(info, 0, kurz, 0, kurz.length);
            info = kurz;
        }
        riff.block("LIST", info);
        riff.block("data", daten.toByteArray());
        return new Ergebnis(riff("RIFF", riff), t.sha256(), n);
    }

    private static Ergebnis wavFloat(double[][] k, int fs, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        TonSumme t = new TonSumme();
        Lw daten = new Lw();
        for (int i = 0; i < n; i++) {
            for (double[] kanal : k) {
                float f = (float) kanal[i];
                daten.u32(Float.floatToIntBits(f));
                t.wert(TonSumme.gleitZu16(f));
            }
        }
        Lw fact = new Lw();
        fact.u32(n);
        Lw riff = new Lw();
        riff.ascii("WAVE");
        riff.block("fmt ", fmtPcm(3, kanaele, fs, 32, kanaele * 4, true));
        riff.block("fact", fact.toByteArray());
        riff.block("LIST", AudioSchreiber.riffInfo(m));
        riff.block("data", daten.toByteArray());
        return new Ergebnis(riff("RIFF", riff), t.sha256(), n);
    }

    private static Ergebnis wavLaw(double[][] k, int fs, int tag, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        TonSumme t = new TonSumme();
        Lw daten = new Lw();
        for (int i = 0; i < n; i++) {
            for (double[] kanal : k) {
                int v = AudioSchreiber.pcm16(kanal[i]);
                if (tag == 7) {
                    int u = AudioSchreiber.ulaw(v);
                    daten.write(u);
                    t.wert(TonSumme.ulawZuLinear(u));
                } else {
                    int a = alaw(v);
                    daten.write(a);
                    t.wert(TonSumme.alawZuLinear(a));
                }
            }
        }
        Lw fact = new Lw();
        fact.u32(n);
        Lw riff = new Lw();
        riff.ascii("WAVE");
        riff.block("fmt ", fmtPcm(tag, kanaele, fs, 8, kanaele, true));
        riff.block("fact", fact.toByteArray());
        riff.block("LIST", AudioSchreiber.riffInfo(m));
        riff.block("data", daten.toByteArray());
        return new Ergebnis(riff("RIFF", riff), t.sha256(), n);
    }

    /** IMA-ADPCM, Mono: je Block Kopf (Startwert, Schrittindex) und 504 Nibbles. */
    private static Ergebnis wavAdpcm(double[][] k, int fs, AudioMetadaten m) {
        if (k.length != 1) {
            throw new IllegalArgumentException("IMA-ADPCM nur Mono");
        }
        double[] x = k[0];
        int n = x.length;
        int bloecke = (n + ADPCM_WERTE - 1) / ADPCM_WERTE;
        Lw daten = new Lw();
        int index = 0;
        for (int b = 0; b < bloecke; b++) {
            int start = b * ADPCM_WERTE;
            int vorhersage = start < n ? AudioSchreiber.pcm16(x[start]) : 0;
            daten.u16(vorhersage);
            daten.write(index);
            daten.write(0);
            int nibbleVorher = -1;
            for (int i = 1; i < ADPCM_WERTE; i++) {
                int pos = start + i;
                int ziel = pos < n ? AudioSchreiber.pcm16(x[pos]) : 0;
                int schritt = IMA_SCHRITT[index];
                int diff = ziel - vorhersage;
                int nibble = 0;
                if (diff < 0) {
                    nibble = 8;
                    diff = -diff;
                }
                int delta = schritt >> 3;
                if (diff >= schritt) {
                    nibble |= 4;
                    diff -= schritt;
                    delta += schritt;
                }
                if (diff >= schritt >> 1) {
                    nibble |= 2;
                    diff -= schritt >> 1;
                    delta += schritt >> 1;
                }
                if (diff >= schritt >> 2) {
                    nibble |= 1;
                    delta += schritt >> 2;
                }
                vorhersage += (nibble & 8) != 0 ? -delta : delta;
                vorhersage = Math.max(-32768, Math.min(32767, vorhersage));
                index = Math.max(0, Math.min(88, index + IMA_INDEX[nibble]));
                if (nibbleVorher < 0) {
                    nibbleVorher = nibble;
                } else {
                    daten.write(nibbleVorher | (nibble << 4));
                    nibbleVorher = -1;
                }
            }
        }
        Lw fmt = new Lw();
        fmt.u16(0x11);
        fmt.u16(1);
        fmt.u32(fs);
        fmt.u32((int) ((long) fs * ADPCM_BLOCK / ADPCM_WERTE));
        fmt.u16(ADPCM_BLOCK);
        fmt.u16(4);
        fmt.u16(2);                          // cbSize
        fmt.u16(ADPCM_WERTE);                // wSamplesPerBlock
        Lw fact = new Lw();
        fact.u32(n);
        Lw riff = new Lw();
        riff.ascii("WAVE");
        riff.block("fmt ", fmt.toByteArray());
        riff.block("fact", fact.toByteArray());
        riff.block("LIST", AudioSchreiber.riffInfo(m));
        riff.block("data", daten.toByteArray());
        return new Ergebnis(riff("RIFF", riff), null, n);
    }

    private static byte[] riff(String id, Lw inhalt) {
        Lw datei = new Lw();
        datei.block(id, inhalt.toByteArray());
        return datei.toByteArray();
    }

    // -------------------------------------------------------------------- AU

    private static Ergebnis au(double[][] k, int fs, int kodierung, boolean laengeOffen, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        TonSumme t = new TonSumme();
        Bw daten = new Bw();
        for (int i = 0; i < n; i++) {
            for (double[] kanal : k) {
                if (kodierung == 27) {
                    int a = alaw(AudioSchreiber.pcm16(kanal[i]));
                    daten.write(a);
                    t.wert(TonSumme.alawZuLinear(a));
                } else {
                    int v = pcm8s(kanal[i]);
                    daten.write(v);
                    t.wert(v << 8);
                }
            }
        }
        StringBuilder sb = new StringBuilder();
        sb.append("title=").append(m.getTitel()).append('\n');
        sb.append("artist=").append(AudioMetadaten.KUENSTLER).append('\n');
        sb.append("album=").append(m.getSammlung()).append('\n');
        sb.append("comment=").append(m.getBeschreibung()).append('\n');
        sb.append("date=").append(m.getDatum()).append('\n');
        sb.append("location=").append(m.getOrt()).append('\n');
        sb.append(String.format(Locale.ROOT, "latitude=%.3f\nlongitude=%.3f\n", m.getBreite(), m.getLaenge()));
        sb.append("encoder=").append(m.getSoftware()).append('\n');
        byte[] anmerkung = sb.toString().getBytes(UTF8);
        int kopf = (24 + anmerkung.length + 1 + 7) / 8 * 8;
        Bw datei = new Bw();
        datei.ascii(".snd");
        datei.u32(kopf);
        datei.u32(laengeOffen ? 0xFFFFFFFF : daten.size());
        datei.u32(kodierung);
        datei.u32(fs);
        datei.u32(kanaele);
        datei.write(anmerkung, 0, anmerkung.length);
        while (datei.size() < kopf) {
            datei.write(0);
        }
        byte[] d = daten.toByteArray();
        datei.write(d, 0, d.length);
        return new Ergebnis(datei.toByteArray(), t.sha256(), n);
    }

    // ------------------------------------------------------------ AIFF/AIFC

    private static Ergebnis aiff(double[][] k, int fs, int bits, boolean aifcSowt, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        TonSumme t = new TonSumme();
        Bw ssnd = new Bw();
        ssnd.u32(0);
        ssnd.u32(0);
        for (int i = 0; i < n; i++) {
            for (double[] kanal : k) {
                if (bits == 24) {
                    int v = pcm24(kanal[i]);
                    ssnd.write(v >> 16);
                    ssnd.write(v >> 8);
                    ssnd.write(v);
                    t.wert(v >> 8);
                } else {
                    int v = AudioSchreiber.pcm16(kanal[i]);
                    ssnd.write(v);              // sowt: Little-Endian
                    ssnd.write(v >> 8);
                    t.wert(v);
                }
            }
        }
        Bw comm = new Bw();
        comm.u16(kanaele);
        comm.u32(n);
        comm.u16(bits);
        byte[] rate = AudioSchreiber.extended80(fs);
        comm.write(rate, 0, rate.length);
        if (aifcSowt) {
            comm.ascii("sowt");
            byte[] name = "little endian".getBytes(ASCII);
            comm.write(name.length);
            comm.write(name, 0, name.length);
            if ((name.length + 1) % 2 != 0) {
                comm.write(0);                 // Pascal-String auf gerade Laenge
            }
        }
        Bw form = new Bw();
        form.ascii(aifcSowt ? "AIFC" : "AIFF");
        if (aifcSowt) {
            Bw fver = new Bw();
            fver.u32(0xA2805140);              // AIFC Version 1
            form.block("FVER", fver.toByteArray());
        }
        form.block("COMM", comm.toByteArray());
        form.block("NAME", AudioSchreiber.text(m.getTitel()));
        form.block("AUTH", AudioSchreiber.text(AudioMetadaten.KUENSTLER));
        form.block("(c) ", AudioSchreiber.text(AudioMetadaten.RECHTE));
        form.block("ANNO", AudioSchreiber.text(m.getBeschreibung() + " Software: " + m.getSoftware()));
        form.block("SSND", ssnd.toByteArray());
        Bw datei = new Bw();
        datei.block("FORM", form.toByteArray());
        return new Ergebnis(datei.toByteArray(), t.sha256(), n);
    }

    // ------------------------------------------------------------- Puffer

    static final class Lw extends ByteArrayOutputStream {
        void u16(int v) {
            write(v & 0xFF);
            write((v >> 8) & 0xFF);
        }

        void u32(int v) {
            u16(v);
            u16(v >>> 16);
        }

        void ascii(String s) {
            byte[] b = s.getBytes(ASCII);
            write(b, 0, b.length);
        }

        void block(String id, byte[] inhalt) {
            ascii(id);
            u32(inhalt.length);
            write(inhalt, 0, inhalt.length);
            if ((inhalt.length & 1) != 0) {
                write(0);
            }
        }
    }

    static final class Bw extends ByteArrayOutputStream {
        void u16(int v) {
            write((v >> 8) & 0xFF);
            write(v & 0xFF);
        }

        void u32(int v) {
            u16(v >>> 16);
            u16(v);
        }

        void ascii(String s) {
            byte[] b = s.getBytes(ASCII);
            write(b, 0, b.length);
        }

        void block(String id, byte[] inhalt) {
            ascii(id);
            u32(inhalt.length);
            write(inhalt, 0, inhalt.length);
            if ((inhalt.length & 1) != 0) {
                write(0);
            }
        }
    }
}
