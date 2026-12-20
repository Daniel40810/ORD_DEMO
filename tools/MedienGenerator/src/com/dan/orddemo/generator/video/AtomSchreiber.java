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
 * Schreibt die Pruef-Filme im QuickTime- und MP4-Format (Nachtrag 3c) - die
 * Varianten, die das Archiv (MovSchreiber) nicht hat:
 *
 * - mdat vor moov (nicht schnellstartfaehig), Editlisten, Tonspur "twos"
 *   (PCM 16 Bit Big-Endian) verschraenkt mit den Bildern, wechselnde
 *   Tonmenge je Block (mehrere stsc-Eintraege)
 * - unkomprimierte Bilder "raw " (RGB 24 Bit) mit 64-Bit-Versaetzen (co64)
 * - MP4 (ftyp isom) mit "mp4v"-Eintrag fuer JPEG-Bilder (esds, Objekttyp 0x6C)
 *   und iTunes-Metadaten (udta/meta/ilst)
 *
 * Dazu die Werte fuer das Manifest: Nutzdaten (Summe der Samples aller Spuren),
 * Ton-Pruefsumme und Pixel-Pruefsumme des ersten Einzelbilds (raw).
 */
public final class AtomSchreiber {

    /** Bildkodierung. */
    public enum Codec {
        JPEG, RAW, MP4V_JPEG
    }

    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset UTF8 = Charset.forName("UTF-8");
    private static final int FILM_ZEITBASIS = 1000;
    private static final int SAMPLE_DAUER = 100;
    private static final int SPRACHE_DEU = (('d' - 0x60) << 10) | (('e' - 0x60) << 5) | ('u' - 0x60);
    private static final int SPRACHE_ORT = 0x15C7;

    private final int breite;
    private final int hoehe;
    private final int bildrate;
    private final Codec codec;
    private final boolean mp4;
    private final boolean mdatVorn;
    private final boolean co64;
    private final boolean editListen;
    private final double[][] ton;
    private final int tonRate;

    private final List<byte[]> bilder = new ArrayList<byte[]>();
    private final List<byte[]> tonBloecke = new ArrayList<byte[]>();
    private final List<Integer> tonWerte = new ArrayList<Integer>();
    private final TonSumme tonSumme = new TonSumme();
    private String pixelSha256;
    private int tonFrames;

    public AtomSchreiber(int breite, int hoehe, int bildrate, Codec codec, boolean mp4, boolean mdatVorn,
                         boolean co64, boolean editListen, double[][] ton, int tonRate) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.bildrate = bildrate;
        this.codec = codec;
        this.mp4 = mp4;
        this.mdatVorn = mdatVorn;
        this.co64 = co64;
        this.editListen = editListen;
        this.ton = ton;
        this.tonRate = tonRate;
        if (codec == Codec.RAW && (breite * 3) % 4 != 0) {
            throw new IllegalArgumentException("raw: Zeilenlaenge muss durch 4 teilbar sein");
        }
    }

    public void bild(BufferedImage b) throws IOException {
        if (b.getWidth() != breite || b.getHeight() != hoehe) {
            throw new IOException("Einzelbild hat falsche Groesse");
        }
        int nr = bilder.size();
        if (codec == Codec.RAW) {
            bilder.add(raw(b, nr == 0));
        } else {
            bilder.add(BildSchreiber.jpegSchlicht(b, AviSchreiber.JPEG_QUALITAET));
        }
        if (ton != null) {
            int von = (int) Math.round((double) nr * tonRate / bildrate);
            int bis = Math.min((int) Math.round((double) (nr + 1) * tonRate / bildrate), ton[0].length);
            Bw t = new Bw();
            for (int i = von; i < bis; i++) {
                for (double[] kanal : ton) {
                    int v = AudioSchreiber.pcm16(kanal[i]);
                    t.u16(v);
                    tonSumme.wert(v);
                }
            }
            tonBloecke.add(t.toByteArray());
            tonWerte.add(bis - von);
            tonFrames += bis - von;
        }
    }

    /** RGB 24 Bit, Zeilen von oben; beim ersten Bild die Pixel-Pruefsumme (RGBA). */
    private byte[] raw(BufferedImage b, boolean erstes) {
        byte[] d = new byte[breite * hoehe * 3];
        int[] px = new int[breite];
        MessageDigest md = erstes ? sha() : null;
        byte[] rgba = new byte[breite * 4];
        int o = 0;
        for (int y = 0; y < hoehe; y++) {
            b.getRGB(0, y, breite, 1, px, 0, breite);
            for (int x = 0; x < breite; x++) {
                int p = px[x];
                d[o++] = (byte) (p >> 16);
                d[o++] = (byte) (p >> 8);
                d[o++] = (byte) p;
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
            pixelSha256 = AviSchreiber.hex(md.digest());
        }
        return d;
    }

    /** Summe aller Samples beider Spuren in Byte. */
    public long nutzBytes() {
        long s = 0;
        for (byte[] b : bilder) {
            s += b.length;
        }
        for (byte[] b : tonBloecke) {
            s += b.length;
        }
        return s;
    }

    public String tonSha256() {
        return ton == null ? null : tonSumme.sha256();
    }

    public String pixelSha256() {
        return pixelSha256;
    }

    public int filmDauer() {
        return bilder.size() * FILM_ZEITBASIS / bildrate;
    }

    /**
     * @param zeit Aufnahmezeit in Sekunden seit 1904-01-01
     */
    public byte[] fertig(AudioMetadaten m, long zeit) {
        byte[] ftyp = ftyp();
        Bw mdat = new Bw();
        List<Long> bildPos = new ArrayList<Long>();
        List<Long> tonPos = new ArrayList<Long>();
        for (int i = 0; i < bilder.size(); i++) {
            bildPos.add((long) mdat.size());
            mdat.raw(bilder.get(i));
            if (ton != null) {
                tonPos.add((long) mdat.size());
                mdat.raw(tonBloecke.get(i));
            }
        }
        byte[] mdatInhalt = mdat.toByteArray();
        long basis;
        byte[] moov;
        if (mdatVorn) {
            basis = ftyp.length + 8;
            moov = moov(m, zeit, basis, bildPos, tonPos);
        } else {
            byte[] probe = moov(m, zeit, 0, bildPos, tonPos);
            basis = ftyp.length + probe.length + 8;
            moov = moov(m, zeit, basis, bildPos, tonPos);
        }
        Bw datei = new Bw();
        datei.raw(ftyp);
        if (!mdatVorn) {
            datei.raw(moov);
        }
        datei.u32(8 + mdatInhalt.length);
        datei.ascii("mdat");
        datei.raw(mdatInhalt);
        if (mdatVorn) {
            datei.raw(moov);
        }
        return datei.toByteArray();
    }

    private byte[] ftyp() {
        Bw f = new Bw();
        if (mp4) {
            f.ascii("isom");
            f.u32(0x200);
            f.ascii("isom");
            f.ascii("iso2");
            f.ascii("mp41");
        } else {
            f.ascii("qt  ");
            f.u32(0x20050300);
            f.ascii("qt  ");
        }
        return atom("ftyp", f.toByteArray());
    }

    private byte[] moov(AudioMetadaten m, long zeit, long basis, List<Long> bildPos, List<Long> tonPos) {
        int dauer = filmDauer();
        Bw mvhd = new Bw();
        mvhd.u32(0);
        mvhd.u32((int) zeit);
        mvhd.u32((int) zeit);
        mvhd.u32(FILM_ZEITBASIS);
        mvhd.u32(dauer);
        mvhd.u32(0x00010000);
        mvhd.u16(0x0100);
        mvhd.nullen(10);
        matrix(mvhd);
        mvhd.nullen(24);
        mvhd.u32(ton == null ? 2 : 3);

        List<byte[]> teile = new ArrayList<byte[]>();
        teile.add(atom("mvhd", mvhd.toByteArray()));
        teile.add(bildSpur(zeit, dauer, basis, bildPos));
        if (ton != null) {
            teile.add(tonSpur(zeit, dauer, basis, tonPos));
        }
        teile.add(mp4 ? udtaMp4(m) : udtaQt(m));
        return atom("moov", teile.toArray(new byte[0][]));
    }

    private byte[] tkhd(long zeit, int id, int dauer, boolean bild) {
        Bw t = new Bw();
        t.u32(mp4 ? 0x00000003 : 0x0000000F);
        t.u32((int) zeit);
        t.u32((int) zeit);
        t.u32(id);
        t.u32(0);
        t.u32(dauer);
        t.nullen(8);
        t.u16(0);
        t.u16(bild ? 0 : 1);
        t.u16(bild ? 0 : 0x0100);
        t.u16(0);
        matrix(t);
        t.u32(bild ? breite << 16 : 0);
        t.u32(bild ? hoehe << 16 : 0);
        return atom("tkhd", t.toByteArray());
    }

    private byte[] edts(int dauer) {
        Bw e = new Bw();
        e.u32(0);
        e.u32(1);
        e.u32(dauer);                   // Segmentdauer in der Film-Zeitbasis
        e.u32(0);                       // Medienzeit
        e.u32(0x00010000);              // Rate 1.0
        return atom("edts", atom("elst", e.toByteArray()));
    }

    private byte[] mdhd(long zeit, int zeitbasis, int dauer) {
        Bw b = new Bw();
        b.u32(0);
        b.u32((int) zeit);
        b.u32((int) zeit);
        b.u32(zeitbasis);
        b.u32(dauer);
        b.u16(SPRACHE_DEU);
        b.u16(0);
        return atom("mdhd", b.toByteArray());
    }

    private byte[] hdlr(String unterart, String name) {
        Bw b = new Bw();
        b.u32(0);
        if (mp4) {
            b.u32(0);
            b.ascii(unterart);
            b.nullen(12);
            b.raw(name.getBytes(ASCII));
            b.u8(0);
        } else {
            b.ascii("mhlr");
            b.ascii(unterart);
            b.nullen(12);
            byte[] n = name.getBytes(ASCII);
            b.u8(n.length);
            b.raw(n);
        }
        return atom("hdlr", b.toByteArray());
    }

    private byte[] dinf() {
        Bw d = new Bw();
        d.u32(0);
        d.u32(1);
        d.u32(12);
        d.ascii(mp4 ? "url " : "alis");
        d.u32(0x00000001);
        return atom("dinf", atom("dref", d.toByteArray()));
    }

    private byte[] chunkVersaetze(long basis, List<Long> pos) {
        Bw b = new Bw();
        b.u32(0);
        b.u32(pos.size());
        for (long p : pos) {
            if (co64) {
                b.u64(basis + p);
            } else {
                b.u32((int) (basis + p));
            }
        }
        return atom(co64 ? "co64" : "stco", b.toByteArray());
    }

    private byte[] bildSpur(long zeit, int dauer, long basis, List<Long> pos) {
        int n = bilder.size();
        Bw eintrag = new Bw();
        eintrag.nullen(6);
        eintrag.u16(1);
        eintrag.u16(0);
        eintrag.u16(0);
        eintrag.u32(0);
        eintrag.u32(0);
        eintrag.u32(mp4 ? 0 : 0x00000200);
        eintrag.u16(breite);
        eintrag.u16(hoehe);
        eintrag.u32(0x00480000);
        eintrag.u32(0x00480000);
        eintrag.u32(0);
        eintrag.u16(1);
        String kname = codec == Codec.RAW ? "Uncompressed RGB" : codec == Codec.JPEG ? "Photo - JPEG" : "";
        byte[] name = kname.getBytes(ASCII);
        eintrag.u8(name.length);
        eintrag.raw(name);
        eintrag.nullen(31 - name.length);
        eintrag.u16(24);
        eintrag.u16(0xFFFF);
        byte[] beschreibung;
        if (codec == Codec.MP4V_JPEG) {
            eintrag.raw(esds());
            beschreibung = atom("mp4v", eintrag.toByteArray());
        } else {
            beschreibung = atom(codec == Codec.RAW ? "raw " : "jpeg", eintrag.toByteArray());
        }
        Bw stsd = new Bw();
        stsd.u32(0);
        stsd.u32(1);
        stsd.raw(beschreibung);

        Bw stts = new Bw();
        stts.u32(0);
        stts.u32(1);
        stts.u32(n);
        stts.u32(SAMPLE_DAUER);
        Bw stsc = new Bw();
        stsc.u32(0);
        stsc.u32(1);
        stsc.u32(1);
        stsc.u32(1);
        stsc.u32(1);
        Bw stsz = new Bw();
        stsz.u32(0);
        stsz.u32(0);
        stsz.u32(n);
        for (byte[] b : bilder) {
            stsz.u32(b.length);
        }
        byte[] stbl = atom("stbl", atom("stsd", stsd.toByteArray()), atom("stts", stts.toByteArray()),
                           atom("stsc", stsc.toByteArray()), atom("stsz", stsz.toByteArray()),
                           chunkVersaetze(basis, pos));
        Bw vmhd = new Bw();
        vmhd.u32(0x00000001);
        vmhd.u16(0x0040);
        vmhd.u16(0x8000);
        vmhd.u16(0x8000);
        vmhd.u16(0x8000);
        byte[] minf = atom("minf", atom("vmhd", vmhd.toByteArray()), dinf(), stbl);
        byte[] mdia = atom("mdia", mdhd(zeit, bildrate * SAMPLE_DAUER, n * SAMPLE_DAUER),
                           hdlr("vide", mp4 ? "VideoHandler" : "ORD_DEMO Video"), minf);
        return editListen ? atom("trak", tkhd(zeit, 1, dauer, true), edts(dauer), mdia)
                          : atom("trak", tkhd(zeit, 1, dauer, true), mdia);
    }

    /** esds fuer JPEG in mp4v: ES-Deskriptor mit Objekttyp 0x6C (ISO/IEC 10918-1). */
    private byte[] esds() {
        Bw b = new Bw();
        b.u32(0);
        b.u8(0x03);                      // ES_Descriptor
        b.u8(21);
        b.u16(1);                        // ES_ID
        b.u8(0);
        b.u8(0x04);                      // DecoderConfigDescriptor
        b.u8(13);
        b.u8(0x6C);                      // objectTypeIndication: JPEG
        b.u8((0x04 << 2) | 1);           // streamType visuell
        int groesste = 0;
        for (byte[] x : bilder) {
            groesste = Math.max(groesste, x.length);
        }
        b.u8(groesste >> 16);
        b.u16(groesste);
        long rate = nutzBytes() * 8 * bildrate / Math.max(1, bilder.size());
        b.u32((int) rate);
        b.u32((int) rate);
        b.u8(0x06);                      // SLConfigDescriptor
        b.u8(1);
        b.u8(2);
        return atom("esds", b.toByteArray());
    }

    private byte[] tonSpur(long zeit, int dauer, long basis, List<Long> pos) {
        int kanaele = ton.length;
        int bpf = kanaele * 2;
        Bw eintrag = new Bw();
        eintrag.nullen(6);
        eintrag.u16(1);
        eintrag.u16(0);                  // Version 0
        eintrag.u16(0);
        eintrag.u32(0);
        eintrag.u16(kanaele);
        eintrag.u16(16);
        eintrag.u16(0);
        eintrag.u16(0);
        eintrag.u32(tonRate << 16);
        Bw stsd = new Bw();
        stsd.u32(0);
        stsd.u32(1);
        stsd.raw(atom("twos", eintrag.toByteArray()));
        Bw stts = new Bw();
        stts.u32(0);
        stts.u32(1);
        stts.u32(tonFrames);
        stts.u32(1);
        // stsc: Laeufe gleicher Tonmenge je Block
        List<int[]> laeufe = new ArrayList<int[]>();
        for (int i = 0; i < tonWerte.size(); i++) {
            int w = tonWerte.get(i);
            if (laeufe.isEmpty() || laeufe.get(laeufe.size() - 1)[1] != w) {
                laeufe.add(new int[] {i + 1, w});
            }
        }
        Bw stsc = new Bw();
        stsc.u32(0);
        stsc.u32(laeufe.size());
        for (int[] l : laeufe) {
            stsc.u32(l[0]);
            stsc.u32(l[1]);
            stsc.u32(1);
        }
        Bw stsz = new Bw();
        stsz.u32(0);
        stsz.u32(bpf);                   // jedes Sample (Tonrahmen) gleich gross
        stsz.u32(tonFrames);
        byte[] stbl = atom("stbl", atom("stsd", stsd.toByteArray()), atom("stts", stts.toByteArray()),
                           atom("stsc", stsc.toByteArray()), atom("stsz", stsz.toByteArray()),
                           chunkVersaetze(basis, pos));
        Bw smhd = new Bw();
        smhd.u32(0);
        smhd.u16(0);
        smhd.u16(0);
        byte[] minf = atom("minf", atom("smhd", smhd.toByteArray()), dinf(), stbl);
        byte[] mdia = atom("mdia", mdhd(zeit, tonRate, tonFrames),
                           hdlr("soun", mp4 ? "SoundHandler" : "ORD_DEMO Ton"), minf);
        return editListen ? atom("trak", tkhd(zeit, 2, dauer, false), edts(dauer), mdia)
                          : atom("trak", tkhd(zeit, 2, dauer, false), mdia);
    }

    private static String ort(AudioMetadaten m) {
        return String.format(Locale.ROOT, "%+08.4f%+09.4f/", m.getBreite(), m.getLaenge());
    }

    private static byte[] udtaQt(AudioMetadaten m) {
        return atom("udta",
            qtText("nam", m.getTitel(), SPRACHE_DEU),
            qtText("ART", AudioMetadaten.KUENSTLER, SPRACHE_DEU),
            qtText("cmt", m.getBeschreibung(), SPRACHE_DEU),
            qtText("day", m.getDatum(), SPRACHE_DEU),
            qtText("xyz", ort(m), SPRACHE_ORT),
            qtText("swr", m.getSoftware(), SPRACHE_DEU));
    }

    /** MP4: iTunes-Metadaten (meta/ilst mit data-Atomen), Ort als QuickTime-Text ©xyz. */
    private static byte[] udtaMp4(AudioMetadaten m) {
        Bw hd = new Bw();
        hd.u32(0);
        hd.u32(0);
        hd.ascii("mdir");
        hd.ascii("appl");
        hd.u32(0);
        hd.u32(0);
        hd.u8(0);
        Bw meta = new Bw();
        meta.u32(0);                     // Version, Flags (Full-Box)
        meta.raw(atom("hdlr", hd.toByteArray()));
        meta.raw(atom("ilst",
            ilst("nam", m.getTitel()),
            ilst("ART", AudioMetadaten.KUENSTLER),
            ilst("alb", m.getSammlung()),
            ilst("cmt", m.getBeschreibung()),
            ilst("day", m.getDatum()),
            ilst("too", m.getSoftware())));
        return atom("udta", atom("meta", meta.toByteArray()), qtText("xyz", ort(m), SPRACHE_ORT));
    }

    private static byte[] ilst(String kuerzel, String text) {
        Bw d = new Bw();
        d.u32(1);                        // Typ 1: UTF-8
        d.u32(0);                        // Gebietsschema
        d.raw(text.getBytes(UTF8));
        return atom(copyright(kuerzel), atom("data", d.toByteArray()));
    }

    private static byte[] qtText(String kuerzel, String text, int sprache) {
        byte[] t = text.getBytes(UTF8);
        Bw b = new Bw();
        b.u16(t.length);
        b.u16(sprache);
        b.raw(t);
        return atom(copyright(kuerzel), b.toByteArray());
    }

    private static byte[] copyright(String kuerzel) {
        byte[] typ = new byte[4];
        typ[0] = (byte) 0xA9;
        System.arraycopy(kuerzel.getBytes(ASCII), 0, typ, 1, 3);
        return typ;
    }

    private static void matrix(Bw b) {
        b.u32(0x00010000);
        b.u32(0);
        b.u32(0);
        b.u32(0);
        b.u32(0x00010000);
        b.u32(0);
        b.u32(0);
        b.u32(0);
        b.u32(0x40000000);
    }

    private static byte[] atom(String typ, byte[]... inhalte) {
        return atom(typ.getBytes(ASCII), inhalte);
    }

    private static byte[] atom(byte[] typ, byte[]... inhalte) {
        int laenge = 8;
        for (byte[] i : inhalte) {
            laenge += i.length;
        }
        Bw b = new Bw();
        b.u32(laenge);
        b.raw(typ);
        for (byte[] i : inhalte) {
            b.raw(i);
        }
        return b.toByteArray();
    }

    private static MessageDigest sha() {
        try {
            return MessageDigest.getInstance("SHA-256");
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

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

        void u64(long v) {
            u32((int) (v >>> 32));
            u32((int) v);
        }

        void ascii(String s) {
            raw(s.getBytes(ASCII));
        }

        void raw(byte[] b) {
            write(b, 0, b.length);
        }

        void nullen(int anzahl) {
            for (int i = 0; i < anzahl; i++) {
                write(0);
            }
        }
    }
}
