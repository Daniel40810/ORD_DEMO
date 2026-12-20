package com.dan.orddemo.generator.video;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.Charset;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

import com.dan.orddemo.generator.audio.AudioMetadaten;
import com.dan.orddemo.generator.audio.AudioSchreiber;
import com.dan.orddemo.generator.audio.TonSumme;
import com.dan.orddemo.generator.format.BildSchreiber;

/**
 * Schreibt AVI 1.0 (RIFF) selbst: Motion-JPEG oder unkomprimiertes DIB (24 Bit
 * oder 8 Bit mit Palette, Zeilen von unten nach oben, auf 4 Byte aufgefuellt),
 * optional mit PCM-Tonspur (16 Bit), die je Einzelbild verschraenkt wird.
 *
 * Aufbau: RIFF AVI { LIST hdrl { avih, LIST strl {strh, strf, strn [, indx]} ...
 * [, LIST odml {dmlh}] }, LIST INFO, LIST movi { [01wb] 00dc|00db ... [ix00] },
 * idx1 }
 *
 * Nachtrag 3c: Bildrate als Bruch (dwRate/dwScale, z. B. 30000/1001), 8-Bit-DIB
 * mit Palette, Aufloesung im Kopf (biXPelsPerMeter) und OpenDML-Index (indx,
 * ix00, dmlh) statt idx1. Dazu die Werte fuer das Manifest: Nutzdaten (Bild-
 * und Tondaten ohne Blockkoepfe), Ton-Pruefsumme und Pixel-Pruefsumme des
 * ersten Einzelbilds (DIB). Die Archivfilme bleiben Byte fuer Byte gleich.
 */
public final class AviSchreiber {

    /** Bildkodierung. */
    public enum Modus {
        MJPG, DIB24, DIB8
    }

    static final float JPEG_QUALITAET = 0.82f;
    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset LATIN1 = Charset.forName("ISO-8859-1");

    private static final int AVIF_HASINDEX = 0x10;
    private static final int AVIF_ISINTERLEAVED = 0x100;
    private static final int AVIIF_KEYFRAME = 0x10;
    /** Palette des 8-Bit-DIB: 4 Stufen je Kanal = 64 Farben. */
    static final int PALETTE = 64;

    private final int breite;
    private final int hoehe;
    private final int rate;
    private final int scale;
    private final Modus modus;
    private final boolean odml;
    private final int ppm;
    private final double[][] ton;
    private final int tonRate;

    private final Lw movi = new Lw();
    private final List<int[]> index = new ArrayList<int[]>();
    private final List<String> indexId = new ArrayList<String>();
    private int bilder;
    private int tonFrames;
    private int maxBild;
    private int maxTon;
    private long nutzBytes;
    private final TonSumme tonSumme = new TonSumme();
    private String pixelSha256;

    /**
     * Archivfilme (Stufe 2c): ganzzahlige Bildrate, MJPEG oder DIB 24 Bit.
     *
     * @param ton Abtastwerte je Kanal (-1..1) oder null fuer einen stummen Film
     */
    public AviSchreiber(int breite, int hoehe, int bildrate, boolean dib, double[][] ton, int tonRate) {
        this(breite, hoehe, bildrate, 1, dib ? Modus.DIB24 : Modus.MJPG, false, 0, ton, tonRate);
    }

    /**
     * @param rate  Bildrate als Bruch rate/scale (Bilder je Sekunde)
     * @param odml  OpenDML-Index (indx/ix00/dmlh) statt idx1
     * @param ppm   Aufloesung in Pixeln je Meter (biXPelsPerMeter), 0 = keine Angabe
     */
    public AviSchreiber(int breite, int hoehe, int rate, int scale, Modus modus, boolean odml, int ppm,
                        double[][] ton, int tonRate) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.rate = rate;
        this.scale = scale;
        this.modus = modus;
        this.odml = odml;
        this.ppm = ppm;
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
            int von = (int) Math.round((double) bilder * tonRate * scale / rate);
            int bis = (int) Math.round((double) (bilder + 1) * tonRate * scale / rate);
            bis = Math.min(bis, ton[0].length);
            Lw t = new Lw();
            for (int i = von; i < bis; i++) {
                for (double[] kanal : ton) {
                    int v = AudioSchreiber.pcm16(kanal[i]);
                    t.u16(v);
                    tonSumme.wert(v);
                }
            }
            byte[] daten = t.toByteArray();
            block("01wb", daten);
            tonFrames += bis - von;
            maxTon = Math.max(maxTon, daten.length);
            nutzBytes += daten.length;
        }
        byte[] daten;
        if (modus == Modus.MJPG) {
            daten = BildSchreiber.jpegSchlicht(b, JPEG_QUALITAET);
        } else {
            daten = dib(b, bilder == 0);
        }
        block(modus == Modus.MJPG ? "00dc" : "00db", daten);
        maxBild = Math.max(maxBild, daten.length);
        nutzBytes += daten.length;
        bilder++;
    }

    private void block(String id, byte[] daten) {
        index.add(new int[] {movi.size(), daten.length});
        indexId.add(id);
        movi.block(id, daten);
    }

    /**
     * DIB: unterste Zeile zuerst, jede Zeile auf ein Vielfaches von 4 Byte
     * aufgefuellt; 24 Bit als BGR, 8 Bit als Index in die 64-Farben-Palette.
     * Beim ersten Bild entsteht die Pixel-Pruefsumme (RGBA, Zeilen von oben).
     */
    private byte[] dib(BufferedImage b, boolean erstes) {
        int zeile = zeilenBytes();
        byte[] d = new byte[zeile * hoehe];
        int[] px = new int[breite];
        MessageDigest md = erstes ? sha() : null;
        byte[] rgba = new byte[breite * 4];
        for (int yOben = 0; yOben < hoehe; yOben++) {
            b.getRGB(0, yOben, breite, 1, px, 0, breite);
            int o = (hoehe - 1 - yOben) * zeile;
            for (int x = 0; x < breite; x++) {
                int p = px[x];
                if (modus == Modus.DIB8) {
                    int i = paletteIndex(p);
                    d[o++] = (byte) i;
                    p = paletteFarbe(i);
                } else {
                    d[o++] = (byte) p;
                    d[o++] = (byte) (p >> 8);
                    d[o++] = (byte) (p >> 16);
                }
                rgba[4 * x] = (byte) (p >> 16);
                rgba[4 * x + 1] = (byte) (p >> 8);
                rgba[4 * x + 2] = (byte) p;
                rgba[4 * x + 3] = (byte) 255;
            }
            if (md != null) {
                md.update(rgba);
            }
        }
        if (md != null) {
            pixelSha256 = hex(md.digest());
        }
        return d;
    }

    /** Naechste der 4 Stufen je Kanal (0, 85, 170, 255). */
    private static int stufe(int v) {
        return (v * 3 + 127) / 255;
    }

    static int paletteIndex(int rgb) {
        return stufe((rgb >> 16) & 0xFF) * 16 + stufe((rgb >> 8) & 0xFF) * 4 + stufe(rgb & 0xFF);
    }

    static int paletteFarbe(int i) {
        return ((i / 16) * 85 << 16) | (((i / 4) % 4) * 85 << 8) | ((i % 4) * 85);
    }

    private int bitsJePixel() {
        return modus == Modus.DIB8 ? 8 : 24;
    }

    private int zeilenBytes() {
        return (breite * bitsJePixel() / 8 + 3) / 4 * 4;
    }

    /** Bild- und Tondaten ohne Blockkoepfe und Fuellbytes (fuer die Bitrate). */
    public long nutzBytes() {
        return nutzBytes;
    }

    /** Ton-Pruefsumme der geschriebenen Werte oder null ohne Ton. */
    public String tonSha256() {
        return ton == null ? null : tonSumme.sha256();
    }

    /** Pixel-Pruefsumme des ersten Einzelbilds (nur DIB), sonst null. */
    public String pixelSha256() {
        return pixelSha256;
    }

    public int bilder() {
        return bilder;
    }

    /** Setzt die Datei zusammen. */
    public byte[] fertig(AudioMetadaten m) {
        byte[] info = AudioSchreiber.riffInfo(m);
        // Erst mit Platzhaltern bauen, um die Lage von movi zu kennen (die Laenge aendert sich nicht).
        byte[] hdrl = hdrl(0);
        long moviBasis = 12 + 8 + hdrl.length + 8 + info.length + 8;    // Lage der Kennung "movi"
        if (odml) {
            hdrl = hdrl(moviBasis);
        }

        Lw avi = new Lw();
        avi.ascii("AVI ");
        avi.block("LIST", hdrl);
        avi.block("LIST", info);
        if (odml) {
            avi.block("LIST", moviMitIndex(moviBasis));
        } else {
            avi.block("LIST", movi.toByteArray());
            Lw idx1 = new Lw();
            for (int i = 0; i < index.size(); i++) {
                idx1.ascii(indexId.get(i));
                idx1.u32(AVIIF_KEYFRAME);
                idx1.u32(index.get(i)[0]);
                idx1.u32(index.get(i)[1]);
            }
            avi.block("idx1", idx1.toByteArray());
        }

        Lw datei = new Lw();
        datei.block("RIFF", avi.toByteArray());
        return datei.toByteArray();
    }

    /** OpenDML: Standardindex ix00 der Bildblocke am Ende von movi. */
    private byte[] ix00(long moviBasis) {
        Lw ix = new Lw();
        int n = 0;
        for (String id : indexId) {
            if (id.startsWith("00")) {
                n++;
            }
        }
        ix.u16(2);                          // wLongsPerEntry
        ix.write(0);                        // bIndexSubType
        ix.write(1);                        // bIndexType: AVI_INDEX_OF_CHUNKS
        ix.u32(n);
        ix.ascii(modus == Modus.MJPG ? "00dc" : "00db");
        ix.u64(moviBasis);                  // qwBaseOffset: Lage von "movi"
        ix.u32(0);
        for (int i = 0; i < index.size(); i++) {
            if (indexId.get(i).startsWith("00")) {
                ix.u32(index.get(i)[0] + 8);    // Daten hinter dem Blockkopf, relativ zu movi
                ix.u32(index.get(i)[1]);        // Bit 31 = 0: Schluesselbild
            }
        }
        return ix.toByteArray();
    }

    private byte[] moviMitIndex(long moviBasis) {
        Lw m = new Lw();
        byte[] alt = movi.toByteArray();
        m.write(alt, 0, alt.length);
        m.block("ix00", ix00(moviBasis));
        return m.toByteArray();
    }

    private byte[] hdrl(long moviBasis) {
        int stroeme = ton == null ? 1 : 2;
        int kanaele = ton == null ? 0 : ton.length;
        int blockAlign = kanaele * 2;

        Lw avih = new Lw();
        avih.u32((int) (1000000L * scale / rate));
        avih.u32((int) ((long) maxBild * rate / scale) + tonRate * blockAlign);
        avih.u32(0);
        avih.u32((odml ? 0 : AVIF_HASINDEX) | (ton == null ? 0 : AVIF_ISINTERLEAVED));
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
        strh.ascii(modus == Modus.MJPG ? "MJPG" : "DIB ");
        strh.u32(0);                    // dwFlags
        strh.u16(0);                    // wPriority
        strh.u16(0);                    // wLanguage
        strh.u32(0);                    // dwInitialFrames
        strh.u32(scale);                // dwScale
        strh.u32(rate);                 // dwRate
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
        strf.u16(bitsJePixel());
        if (modus == Modus.MJPG) {
            strf.ascii("MJPG");
            strf.u32(breite * hoehe * 3);
        } else {
            strf.u32(0);                // BI_RGB
            strf.u32(zeilenBytes() * hoehe);
        }
        strf.u32(ppm);                  // biXPelsPerMeter
        strf.u32(ppm);                  // biYPelsPerMeter
        strf.u32(modus == Modus.DIB8 ? PALETTE : 0);    // biClrUsed
        strf.u32(0);                    // biClrImportant
        if (modus == Modus.DIB8) {
            for (int i = 0; i < PALETTE; i++) {
                int f = paletteFarbe(i);
                strf.write(f & 0xFF);
                strf.write((f >> 8) & 0xFF);
                strf.write((f >> 16) & 0xFF);
                strf.write(0);
            }
        }
        strlBild.block("strf", strf.toByteArray());
        strlBild.block("strn", text("K\u00fcstenarchiv Bild"));
        if (odml) {
            Lw indx = new Lw();
            byte[] ix = ix00(moviBasis);
            indx.u16(4);                // wLongsPerEntry
            indx.write(0);
            indx.write(0);              // bIndexType: AVI_INDEX_OF_INDEXES
            indx.u32(1);
            indx.ascii(modus == Modus.MJPG ? "00dc" : "00db");
            indx.u32(0);
            indx.u32(0);
            indx.u32(0);
            indx.u64(moviBasis + movi.size());   // Lage des Blocks ix00 in der Datei
            indx.u32(8 + ix.length);
            indx.u32(bilder);
            strlBild.block("indx", indx.toByteArray());
        }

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
        if (odml) {
            Lw odmlListe = new Lw();
            odmlListe.ascii("odml");
            Lw dmlh = new Lw();
            dmlh.u32(bilder);           // dwTotalFrames
            for (int i = 0; i < 61; i++) {
                dmlh.u32(0);
            }
            odmlListe.block("dmlh", dmlh.toByteArray());
            hdrl.block("LIST", odmlListe.toByteArray());
        }
        return hdrl.toByteArray();
    }

    private static byte[] text(String s) {
        byte[] t = s.getBytes(LATIN1);
        byte[] z = new byte[t.length + 1];
        System.arraycopy(t, 0, z, 0, t.length);
        return z;
    }

    private static MessageDigest sha() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    static String hex(byte[] d) {
        StringBuilder sb = new StringBuilder(64);
        for (byte x : d) {
            sb.append(String.format(Locale.ROOT, "%02x", x & 0xFF));
        }
        return sb.toString();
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

        void u64(long v) {
            u32((int) v);
            u32((int) (v >>> 32));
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
