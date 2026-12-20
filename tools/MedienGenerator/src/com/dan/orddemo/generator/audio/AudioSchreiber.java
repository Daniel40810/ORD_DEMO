package com.dan.orddemo.generator.audio;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;
import java.util.Locale;

import com.dan.orddemo.generator.Audioformat;

/**
 * Eigene Schreiber fuer WAV (RIFF), AU (Sun/NeXT) und AIFF - ohne Java Sound,
 * damit Aufbau und Metadaten genau festliegen.
 *
 * WAV:  RIFF/WAVE, fmt (PCM), LIST/INFO, data - little-endian.
 * AU:   .snd-Kopf, Anmerkung (schluessel=wert-Zeilen, UTF-8, Schluessel wie bei
 *       FFmpeg: title, artist, album, ...), Daten - big-endian.
 * AIFF: FORM/AIFF, COMM (80-Bit-Abtastrate), NAME, AUTH, (c), ANNO, SSND - big-endian.
 */
public final class AudioSchreiber {

    private static final Charset LATIN1 = Charset.forName("ISO-8859-1");
    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset UTF8 = Charset.forName("UTF-8");

    private AudioSchreiber() {
    }

    /** Kodiert die Abtastwerte (-1..1 je Kanal) im gewuenschten Format. */
    public static byte[] kodiere(Audioformat f, double[][] kanaele, int abtastrate, AudioMetadaten m) {
        switch (f) {
            case WAV_PCM16:  return wav(kanaele, abtastrate, 16, m);
            case WAV_PCM8:   return wav(kanaele, abtastrate, 8, m);
            case AU_PCM16:   return au(kanaele, abtastrate, false, m);
            case AU_ULAW:    return au(kanaele, abtastrate, true, m);
            case AIFF_PCM16: return aiff(kanaele, abtastrate, m);
            default: throw new IllegalArgumentException("Format nicht unterstuetzt: " + f);
        }
    }

    /**
     * Ton-Pruefsumme (Nachtrag 3c) der Werte, die kodiere() fuer dieses Format
     * schreibt - Regeln in TonSumme.
     */
    public static String tonSha256(Audioformat f, double[][] k) {
        TonSumme t = new TonSumme();
        int n = k[0].length;
        for (int i = 0; i < n; i++) {
            for (double[] kanal : k) {
                int v = pcm16(kanal[i]);
                if (f == Audioformat.WAV_PCM8) {
                    t.wert((pcm8u(kanal[i]) - 128) << 8);
                } else if (f == Audioformat.AU_ULAW) {
                    t.wert(TonSumme.ulawZuLinear(ulaw(v)));
                } else {
                    t.wert(v);
                }
            }
        }
        return t.sha256();
    }

    // ---------------------------------------------------------------- Werte

    /** Abtastwert -1..1 als vorzeichenbehafteter 16-Bit-Wert (gerundet, begrenzt). */
    public static int pcm16(double x) {
        long v = Math.round(x * 32767.0);
        return (int) Math.max(-32768, Math.min(32767, v));
    }

    /** Abtastwert -1..1 als 8-Bit-Wert ohne Vorzeichen (gerundet, begrenzt). */
    public static int pcm8u(double x) {
        long v = Math.round(x * 127.0) + 128;
        return (int) Math.max(0, Math.min(255, v));
    }

    /** G.711 mu-law aus 16-Bit-Linearwert (Standardverfahren mit Bias 0x84). */
    public static int ulaw(int pcm) {
        final int bias = 0x84;
        final int clip = 32635;
        int vorzeichen = (pcm >> 8) & 0x80;
        if (vorzeichen != 0) {
            pcm = -pcm;
        }
        if (pcm > clip) {
            pcm = clip;
        }
        pcm += bias;
        int exponent = 7;
        for (int maske = 0x4000; (pcm & maske) == 0 && exponent > 0; maske >>= 1) {
            exponent--;
        }
        int mantisse = (pcm >> (exponent + 3)) & 0x0F;
        return ~(vorzeichen | (exponent << 4) | mantisse) & 0xFF;
    }

    // ------------------------------------------------------------------ WAV

    private static byte[] wav(double[][] k, int fs, int bits, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        int blockAlign = kanaele * bits / 8;
        Lw daten = new Lw();
        for (int i = 0; i < n; i++) {
            for (int c = 0; c < kanaele; c++) {
                if (bits == 16) {
                    daten.u16(pcm16(k[c][i]));
                } else {
                    daten.u8(pcm8u(k[c][i]));
                }
            }
        }

        Lw fmt = new Lw();
        fmt.u16(1);                      // PCM
        fmt.u16(kanaele);
        fmt.u32(fs);
        fmt.u32(fs * blockAlign);
        fmt.u16(blockAlign);
        fmt.u16(bits);

        Lw riff = new Lw();
        riff.ascii("WAVE");
        riff.block("fmt ", fmt.bytes());
        riff.block("LIST", riffInfo(m));
        riff.block("data", daten.bytes());

        Lw datei = new Lw();
        datei.block("RIFF", riff.bytes());
        return datei.bytes();
    }

    /**
     * Inhalt eines RIFF-Blocks LIST/INFO (beginnt mit "INFO") - fuer WAV und AVI.
     * Texte in ISO-8859-1, nullterminiert, auf gerade Laenge aufgefuellt.
     */
    public static byte[] riffInfo(AudioMetadaten m) {
        Lw info = new Lw();
        info.ascii("INFO");
        infoFeld(info, "INAM", m.getTitel());
        infoFeld(info, "IART", AudioMetadaten.KUENSTLER);
        infoFeld(info, "IPRD", m.getSammlung());
        infoFeld(info, "ICMT", m.getBeschreibung());
        infoFeld(info, "ICRD", m.getDatum());
        infoFeld(info, "IKEY", m.getSchlagworteText());
        infoFeld(info, "ICOP", AudioMetadaten.RECHTE);
        infoFeld(info, "ISFT", m.getSoftware());
        return info.bytes();
    }

    /** INFO-Unterblock: nullterminierter Text in ISO-8859-1, auf gerade Laenge aufgefuellt. */
    private static void infoFeld(Lw info, String id, String text) {
        byte[] t = text.getBytes(LATIN1);
        byte[] z = new byte[t.length + 1];
        System.arraycopy(t, 0, z, 0, t.length);
        info.block(id, z);
    }

    // ------------------------------------------------------------------- AU

    private static byte[] au(double[][] k, int fs, boolean ulaw, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;
        Bw daten = new Bw();
        for (int i = 0; i < n; i++) {
            for (int c = 0; c < kanaele; c++) {
                int v = pcm16(k[c][i]);
                if (ulaw) {
                    daten.u8(ulaw(v));
                } else {
                    daten.u16(v);
                }
            }
        }

        // title, artist und album liest auch FFmpeg; die weiteren Schluessel folgen demselben Muster
        StringBuilder sb = new StringBuilder();
        sb.append("title=").append(m.getTitel()).append('\n');
        sb.append("artist=").append(AudioMetadaten.KUENSTLER).append('\n');
        sb.append("album=").append(m.getSammlung()).append('\n');
        sb.append("comment=").append(m.getBeschreibung()).append('\n');
        sb.append("date=").append(m.getDatum()).append('\n');
        sb.append("location=").append(m.getOrt()).append('\n');
        sb.append(String.format(Locale.ROOT, "latitude=%.3f\nlongitude=%.3f\n", m.getBreite(), m.getLaenge()));
        sb.append("keywords=").append(m.getSchlagworteText()).append('\n');
        sb.append("copyright=").append(AudioMetadaten.RECHTE).append('\n');
        sb.append("encoder=").append(m.getSoftware()).append('\n');
        byte[] anmerkung = sb.toString().getBytes(UTF8);
        // mindestens eine Null als Abschluss, Kopf auf Vielfache von 8 auffuellen
        int kopf = 24 + anmerkung.length + 1;
        kopf = (kopf + 7) / 8 * 8;

        Bw datei = new Bw();
        datei.ascii(".snd");
        datei.u32(kopf);
        datei.u32(daten.size());
        datei.u32(ulaw ? 1 : 3);         // 1 = mu-law 8 Bit, 3 = linear 16 Bit
        datei.u32(fs);
        datei.u32(kanaele);
        datei.raw(anmerkung);
        while (datei.size() < kopf) {
            datei.u8(0);
        }
        datei.raw(daten.bytes());
        return datei.bytes();
    }

    // ----------------------------------------------------------------- AIFF

    private static byte[] aiff(double[][] k, int fs, AudioMetadaten m) {
        int kanaele = k.length;
        int n = k[0].length;

        Bw comm = new Bw();
        comm.u16(kanaele);
        comm.u32(n);
        comm.u16(16);
        comm.raw(extended80(fs));

        Bw ssnd = new Bw();
        ssnd.u32(0);                     // offset
        ssnd.u32(0);                     // blockSize
        for (int i = 0; i < n; i++) {
            for (int c = 0; c < kanaele; c++) {
                ssnd.u16(pcm16(k[c][i]));
            }
        }

        Bw form = new Bw();
        form.ascii("AIFF");
        form.block("COMM", comm.bytes());
        form.block("NAME", text(m.getTitel()));
        form.block("AUTH", text(AudioMetadaten.KUENSTLER));
        form.block("(c) ", text(AudioMetadaten.RECHTE));
        form.block("ANNO", text(m.getBeschreibung()));
        form.block("ANNO", text("Aufgenommen " + m.getDatum() + " in " + m.getOrt()
                                 + String.format(Locale.ROOT, " (%.3f N, %.3f O)", m.getBreite(), m.getLaenge())
                                 + ". Schlagworte: " + m.getSchlagworteText()
                                 + ". Software: " + m.getSoftware()));
        form.block("SSND", ssnd.bytes());

        Bw datei = new Bw();
        datei.block("FORM", form.bytes());
        return datei.bytes();
    }

    /**
     * Text fuer einen AIFF-Textblock, auf gerade Laenge gebracht. Laut Spezifikation
     * duerfte der Block ungerade lang sein (mit nicht mitgezaehltem Fuellbyte), aber
     * Java Sound (AiffFileReader) ueberspringt dieses Fuellbyte nicht und lehnt die
     * Datei dann ab. Deshalb wird ein Leerzeichen angehaengt und mitgezaehlt.
     */
    public static byte[] text(String s) {
        byte[] b = ascii(s);
        if ((b.length & 1) == 0) {
            return b;
        }
        byte[] g = new byte[b.length + 1];
        System.arraycopy(b, 0, g, 0, b.length);
        g[b.length] = ' ';
        return g;
    }

    /** Text als reines ASCII: Umlaute umschreiben, alles andere ausserhalb ASCII durch ? ersetzen. */
    static byte[] ascii(String s) {
        String t = s.replace("\u00e4", "ae").replace("\u00f6", "oe").replace("\u00fc", "ue")
                    .replace("\u00c4", "Ae").replace("\u00d6", "Oe").replace("\u00dc", "Ue")
                    .replace("\u00df", "ss").replace("\u012b", "i");
        return t.getBytes(ASCII);
    }

    /** Abtastrate als 80-Bit-IEEE-754-Gleitkommazahl (extended), wie COMM sie verlangt. */
    public static byte[] extended80(int wert) {
        byte[] b = new byte[10];
        if (wert <= 0) {
            return b;
        }
        int e = 31 - Integer.numberOfLeadingZeros(wert);
        long mantisse = ((long) wert) << (63 - e);
        int exponent = 16383 + e;
        b[0] = (byte) (exponent >> 8);
        b[1] = (byte) exponent;
        for (int i = 0; i < 8; i++) {
            b[2 + i] = (byte) (mantisse >>> (56 - 8 * i));
        }
        return b;
    }

    // ------------------------------------------------------------- Puffer

    /** Little-endian-Puffer (RIFF). */
    private static final class Lw extends ByteArrayOutputStream {
        void u8(int v) {
            write(v & 0xFF);
        }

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

        /** Block mit Kennung, Laenge und Inhalt; ungerade Laengen bekommen ein Fuellbyte. */
        void block(String id, byte[] inhalt) {
            ascii(id);
            u32(inhalt.length);
            write(inhalt, 0, inhalt.length);
            if ((inhalt.length & 1) != 0) {
                write(0);
            }
        }

        byte[] bytes() {
            return toByteArray();
        }
    }

    /** Big-endian-Puffer (AU, AIFF). */
    private static final class Bw extends ByteArrayOutputStream {
        void u8(int v) {
            write(v & 0xFF);
        }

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

        void raw(byte[] b) {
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

        byte[] bytes() {
            return toByteArray();
        }
    }
}
