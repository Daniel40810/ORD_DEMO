package com.dan.orddemo.generator.video;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.Charset;
import java.util.ArrayList;
import java.util.List;

import com.dan.orddemo.generator.audio.AudioMetadaten;
import com.dan.orddemo.generator.audio.AudioSchreiber;
import com.dan.orddemo.generator.format.BildSchreiber;

/**
 * Schreibt AVI 1.0 (RIFF) selbst: Motion-JPEG oder unkomprimiertes DIB (24 Bit,
 * Zeilen von unten nach oben, auf 4 Byte aufgefuellt), optional mit PCM-Tonspur
 * (16 Bit), die je Einzelbild verschraenkt wird.
 *
 * Aufbau: RIFF AVI { LIST hdrl { avih, LIST strl {strh, strf, strn} ... },
 * LIST INFO, LIST movi { [01wb] 00dc|00db ... }, idx1 }
 */
public final class AviSchreiber {

    static final float JPEG_QUALITAET = 0.82f;
    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset LATIN1 = Charset.forName("ISO-8859-1");

    private static final int AVIF_HASINDEX = 0x10;
    private static final int AVIF_ISINTERLEAVED = 0x100;
    private static final int AVIIF_KEYFRAME = 0x10;

    private final int breite;
    private final int hoehe;
    private final int bildrate;
    private final boolean dib;
    private final double[][] ton;
    private final int tonRate;

    private final Lw movi = new Lw();
    private final List<int[]> index = new ArrayList<int[]>();
    private final List<String> indexId = new ArrayList<String>();
    private int bilder;
    private int tonFrames;
    private int maxBild;
    private int maxTon;

    /**
     * @param ton Abtastwerte je Kanal (-1..1) oder null fuer einen stummen Film
     */
    public AviSchreiber(int breite, int hoehe, int bildrate, boolean dib, double[][] ton, int tonRate) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.bildrate = bildrate;
        this.dib = dib;
        this.ton = ton;
        this.tonRate = tonRate;
        movi.ascii("movi");
    }

    /** Haengt ein Einzelbild an (vorher den Tonanteil dieses Bildes). */
    public void bild(BufferedImage b) throws IOException {
        if (b.getWidth() != breite || b.getHeight() != hoehe) {
            throw new IOException("Einzelbild hat falsche Groesse");
        }
        if (ton != null) {
            int von = (int) Math.round((double) bilder * tonRate / bildrate);
            int bis = (int) Math.round((double) (bilder + 1) * tonRate / bildrate);
            bis = Math.min(bis, ton[0].length);
            Lw t = new Lw();
            for (int i = von; i < bis; i++) {
                for (double[] kanal : ton) {
                    t.u16(AudioSchreiber.pcm16(kanal[i]));
                }
            }
            byte[] daten = t.toByteArray();
            block("01wb", daten);
            tonFrames += bis - von;
            maxTon = Math.max(maxTon, daten.length);
        }
        byte[] daten = dib ? dib(b) : BildSchreiber.jpegSchlicht(b, JPEG_QUALITAET);
        block(dib ? "00db" : "00dc", daten);
        maxBild = Math.max(maxBild, daten.length);
        bilder++;
    }

    private void block(String id, byte[] daten) {
        index.add(new int[] {movi.size(), daten.length});
        indexId.add(id);
        movi.block(id, daten);
    }

    /** BGR, unterste Zeile zuerst, jede Zeile auf ein Vielfaches von 4 Byte aufgefuellt. */
    private byte[] dib(BufferedImage b) {
        int zeile = zeilenBytes();
        byte[] d = new byte[zeile * hoehe];
        int[] px = new int[breite];
        for (int y = 0; y < hoehe; y++) {
            b.getRGB(0, hoehe - 1 - y, breite, 1, px, 0, breite);
            int o = y * zeile;
            for (int x = 0; x < breite; x++) {
                int p = px[x];
                d[o++] = (byte) p;
                d[o++] = (byte) (p >> 8);
                d[o++] = (byte) (p >> 16);
            }
        }
        return d;
    }

    private int zeilenBytes() {
        return (breite * 3 + 3) / 4 * 4;
    }

    /** Setzt die Datei zusammen. */
    public byte[] fertig(AudioMetadaten m) {
        int stroeme = ton == null ? 1 : 2;
        int kanaele = ton == null ? 0 : ton.length;
        int blockAlign = kanaele * 2;

        Lw avih = new Lw();
        avih.u32(1000000 / bildrate);
        avih.u32(maxBild * bildrate + tonRate * blockAlign);
        avih.u32(0);
        avih.u32(AVIF_HASINDEX | (ton == null ? 0 : AVIF_ISINTERLEAVED));
        avih.u32(bilder);
        avih.u32(0);
        avih.u32(stroeme);
        avih.u32(Math.max(maxBild, maxTon) + 8);
        avih.u32(breite);
        avih.u32(hoehe);
        for (int i = 0; i < 4; i++) {
            avih.u32(0);
        }

        Lw strlBild = new Lw();
        strlBild.ascii("strl");
        Lw strh = new Lw();
        strh.ascii("vids");
        strh.ascii(dib ? "DIB " : "MJPG");
        strh.u32(0);                    // dwFlags
        strh.u16(0);                    // wPriority
        strh.u16(0);                    // wLanguage
        strh.u32(0);                    // dwInitialFrames
        strh.u32(1);                    // dwScale
        strh.u32(bildrate);             // dwRate
        strh.u32(0);                    // dwStart
        strh.u32(bilder);               // dwLength
        strh.u32(maxBild);              // dwSuggestedBufferSize
        strh.u32(-1);                   // dwQuality
        strh.u32(0);                    // dwSampleSize
        strh.u16(0);
        strh.u16(0);
        strh.u16(breite);
        strh.u16(hoehe);
        strlBild.block("strh", strh.toByteArray());
        Lw strf = new Lw();
        strf.u32(40);
        strf.u32(breite);
        strf.u32(hoehe);                // positiv = von unten nach oben
        strf.u16(1);
        strf.u16(24);
        if (dib) {
            strf.u32(0);                // BI_RGB
            strf.u32(zeilenBytes() * hoehe);
        } else {
            strf.ascii("MJPG");
            strf.u32(breite * hoehe * 3);
        }
        strf.u32(0);
        strf.u32(0);
        strf.u32(0);
        strf.u32(0);
        strlBild.block("strf", strf.toByteArray());
        strlBild.block("strn", text("K\u00fcstenarchiv Bild"));

        Lw hdrl = new Lw();
        hdrl.ascii("hdrl");
        hdrl.block("avih", avih.toByteArray());
        hdrl.block("LIST", strlBild.toByteArray());

        if (ton != null) {
            Lw strlTon = new Lw();
            strlTon.ascii("strl");
            Lw th = new Lw();
            th.ascii("auds");
            th.u32(0);                  // fccHandler
            th.u32(0);
            th.u16(0);
            th.u16(0);
            th.u32(0);
            th.u32(blockAlign);         // dwScale
            th.u32(tonRate * blockAlign); // dwRate (Bytes je Sekunde)
            th.u32(0);
            th.u32(tonFrames);          // dwLength in Bloecken
            th.u32(maxTon);
            th.u32(-1);
            th.u32(blockAlign);         // dwSampleSize
            th.u16(0);
            th.u16(0);
            th.u16(0);
            th.u16(0);
            strlTon.block("strh", th.toByteArray());
            Lw wf = new Lw();
            wf.u16(1);                  // PCM
            wf.u16(kanaele);
            wf.u32(tonRate);
            wf.u32(tonRate * blockAlign);
            wf.u16(blockAlign);
            wf.u16(16);
            wf.u16(0);                  // cbSize
            strlTon.block("strf", wf.toByteArray());
            strlTon.block("strn", text("K\u00fcstenarchiv Ton"));
            hdrl.block("LIST", strlTon.toByteArray());
        }

        Lw idx1 = new Lw();
        for (int i = 0; i < index.size(); i++) {
            idx1.ascii(indexId.get(i));
            idx1.u32(AVIIF_KEYFRAME);
            idx1.u32(index.get(i)[0]);
            idx1.u32(index.get(i)[1]);
        }

        Lw avi = new Lw();
        avi.ascii("AVI ");
        avi.block("LIST", hdrl.toByteArray());
        avi.block("LIST", AudioSchreiber.riffInfo(m));
        avi.block("LIST", movi.toByteArray());
        avi.block("idx1", idx1.toByteArray());

        Lw datei = new Lw();
        datei.block("RIFF", avi.toByteArray());
        return datei.toByteArray();
    }

    private static byte[] text(String s) {
        byte[] t = s.getBytes(LATIN1);
        byte[] z = new byte[t.length + 1];
        System.arraycopy(t, 0, z, 0, t.length);
        return z;
    }

    /** Little-endian-Puffer. */
    static final class Lw extends ByteArrayOutputStream {
        Lw() {
            super(1 << 16);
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
