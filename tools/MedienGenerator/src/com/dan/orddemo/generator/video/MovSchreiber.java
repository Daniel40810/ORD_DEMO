package com.dan.orddemo.generator.video;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.nio.charset.Charset;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

import com.dan.orddemo.generator.audio.AudioMetadaten;
import com.dan.orddemo.generator.format.BildSchreiber;

/**
 * Schreibt QuickTime (MOV) selbst: eine Videospur "Photo - JPEG" (jpeg), jedes
 * Einzelbild ein Sample. moov steht vor mdat ("schneller Start"), Benutzerdaten
 * (udta) mit Titel, Archiv, Sammlung, Kommentar, Datum, Ort (ISO 6709) und
 * Software in UTF-8 mit Sprachcode "deu".
 *
 * Aufbau: ftyp, moov { mvhd, trak { tkhd, mdia { mdhd, hdlr, minf { vmhd, hdlr,
 * dinf { dref }, stbl { stsd, stts, stsc, stsz, stco } } } }, udta }, mdat
 */
public final class MovSchreiber {

    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset UTF8 = Charset.forName("UTF-8");

    /** Zeitbasis des Films (Einheiten je Sekunde). */
    private static final int FILM_ZEITBASIS = 1000;
    /** Dauer eines Samples in der Zeitbasis der Spur (Spur-Zeitbasis = Bildrate * 100). */
    private static final int SAMPLE_DAUER = 100;
    /** Packed ISO-639-2 "deu". */
    private static final int SPRACHE_DEU = (('d' - 0x60) << 10) | (('e' - 0x60) << 5) | ('u' - 0x60);
    /** Sprachcode, den QuickTime fuer den Ort verwendet ("und" ohne Sprache). */
    private static final int SPRACHE_ORT = 0x15C7;

    private final int breite;
    private final int hoehe;
    private final int bildrate;
    private final List<byte[]> samples = new ArrayList<byte[]>();

    public MovSchreiber(int breite, int hoehe, int bildrate) {
        this.breite = breite;
        this.hoehe = hoehe;
        this.bildrate = bildrate;
    }

    public void bild(BufferedImage b) throws IOException {
        if (b.getWidth() != breite || b.getHeight() != hoehe) {
            throw new IOException("Einzelbild hat falsche Groesse");
        }
        samples.add(BildSchreiber.jpegSchlicht(b, AviSchreiber.JPEG_QUALITAET));
    }

    /** Bilddaten ohne Atomkoepfe (fuer die Bitrate im Manifest, Nachtrag 3c). */
    public long nutzBytes() {
        long summe = 0;
        for (byte[] s : samples) {
            summe += s.length;
        }
        return summe;
    }

    /**
     * @param zeit Aufnahmezeit in Sekunden seit 1904-01-01 (QuickTime-Zeitrechnung)
     */
    public byte[] fertig(AudioMetadaten m, long zeit) {
        Bw ftyp = new Bw();
        ftyp.ascii("qt  ");
        ftyp.u32(0x20050300);
        ftyp.ascii("qt  ");
        byte[] ftypAtom = atom("ftyp", ftyp.toByteArray());

        // moov zweimal bauen: erst mit Basis 0, um die Groesse zu kennen; die Groesse aendert sich nicht.
        byte[] moov = moov(m, zeit, 0);
        long basis = ftypAtom.length + moov.length + 8;
        moov = moov(m, zeit, basis);

        Bw datei = new Bw();
        datei.raw(ftypAtom);
        datei.raw(moov);
        long mdatGroesse = 8;
        for (byte[] s : samples) {
            mdatGroesse += s.length;
        }
        datei.u32((int) mdatGroesse);
        datei.ascii("mdat");
        for (byte[] s : samples) {
            datei.raw(s);
        }
        return datei.toByteArray();
    }

    private byte[] moov(AudioMetadaten m, long zeit, long basis) {
        int n = samples.size();
        int spurZeitbasis = bildrate * SAMPLE_DAUER;
        int filmDauer = (int) ((long) n * FILM_ZEITBASIS / bildrate);

        Bw mvhd = new Bw();
        mvhd.u32(0);                        // Version, Flags
        mvhd.u32((int) zeit);
        mvhd.u32((int) zeit);
        mvhd.u32(FILM_ZEITBASIS);
        mvhd.u32(filmDauer);
        mvhd.u32(0x00010000);               // Abspielrate 1.0
        mvhd.u16(0x0100);                   // Lautstaerke 1.0
        mvhd.nullen(10);
        matrix(mvhd);
        mvhd.nullen(24);                    // Vorschau, Poster, Auswahl, aktuelle Zeit
        mvhd.u32(2);                        // naechste Spurnummer

        Bw tkhd = new Bw();
        tkhd.u32(0x0000000F);               // aktiv, im Film, Vorschau, Poster
        tkhd.u32((int) zeit);
        tkhd.u32((int) zeit);
        tkhd.u32(1);                        // Spurnummer
        tkhd.u32(0);
        tkhd.u32(filmDauer);
        tkhd.nullen(8);
        tkhd.u16(0);                        // Ebene
        tkhd.u16(0);                        // Alternativgruppe
        tkhd.u16(0);                        // Lautstaerke (Video)
        tkhd.u16(0);
        matrix(tkhd);
        tkhd.u32(breite << 16);
        tkhd.u32(hoehe << 16);

        Bw mdhd = new Bw();
        mdhd.u32(0);
        mdhd.u32((int) zeit);
        mdhd.u32((int) zeit);
        mdhd.u32(spurZeitbasis);
        mdhd.u32(n * SAMPLE_DAUER);
        mdhd.u16(SPRACHE_DEU);
        mdhd.u16(0);                        // Qualitaet

        byte[] hdlrMedien = hdlr("mhlr", "vide", "ORD_DEMO Video");
        byte[] hdlrDaten = hdlr("dhlr", "alis", "ORD_DEMO Daten");

        Bw vmhd = new Bw();
        vmhd.u32(0x00000001);
        vmhd.u16(0x0040);                   // Grafikmodus "dither copy"
        vmhd.u16(0x8000);
        vmhd.u16(0x8000);
        vmhd.u16(0x8000);

        Bw dref = new Bw();
        dref.u32(0);
        dref.u32(1);
        dref.u32(12);
        dref.ascii("alis");
        dref.u32(0x00000001);               // Daten in derselben Datei
        byte[] dinf = atom("dinf", atom("dref", dref.toByteArray()));

        Bw eintrag = new Bw();
        eintrag.nullen(6);
        eintrag.u16(1);                     // Datenverweis
        eintrag.u16(0);                     // Version
        eintrag.u16(0);                     // Revision
        eintrag.u32(0);                     // Hersteller
        eintrag.u32(0);                     // zeitliche Qualitaet
        eintrag.u32(0x00000200);            // raeumliche Qualitaet (normal)
        eintrag.u16(breite);
        eintrag.u16(hoehe);
        eintrag.u32(0x00480000);            // 72 dpi
        eintrag.u32(0x00480000);
        eintrag.u32(0);
        eintrag.u16(1);                     // Bilder je Sample
        byte[] name = "Photo - JPEG".getBytes(ASCII);
        eintrag.u8(name.length);
        eintrag.raw(name);
        eintrag.nullen(31 - name.length);
        eintrag.u16(24);                    // Farbtiefe
        eintrag.u16(0xFFFF);                // keine Farbtabelle
        Bw stsd = new Bw();
        stsd.u32(0);
        stsd.u32(1);
        stsd.raw(atom("jpeg", eintrag.toByteArray()));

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
        Bw stco = new Bw();
        stco.u32(0);
        stco.u32(n);
        long pos = basis;
        for (byte[] s : samples) {
            stsz.u32(s.length);
            stco.u32((int) pos);
            pos += s.length;
        }

        byte[] stbl = atom("stbl", atom("stsd", stsd.toByteArray()), atom("stts", stts.toByteArray()),
                           atom("stsc", stsc.toByteArray()), atom("stsz", stsz.toByteArray()),
                           atom("stco", stco.toByteArray()));
        byte[] minf = atom("minf", atom("vmhd", vmhd.toByteArray()), hdlrDaten, dinf, stbl);
        byte[] mdia = atom("mdia", atom("mdhd", mdhd.toByteArray()), hdlrMedien, minf);
        byte[] trak = atom("trak", atom("tkhd", tkhd.toByteArray()), mdia);

        String ort = String.format(Locale.ROOT, "%+08.4f%+09.4f/", m.getBreite(), m.getLaenge());
        byte[] udta = atom("udta",
            text("nam", m.getTitel(), SPRACHE_DEU),
            text("ART", AudioMetadaten.KUENSTLER, SPRACHE_DEU),
            text("alb", m.getSammlung(), SPRACHE_DEU),
            text("cmt", m.getBeschreibung(), SPRACHE_DEU),
            text("day", m.getDatum(), SPRACHE_DEU),
            text("xyz", ort, SPRACHE_ORT),
            text("key", m.getSchlagworteText(), SPRACHE_DEU),
            text("cpy", AudioMetadaten.RECHTE, SPRACHE_DEU),
            text("swr", m.getSoftware(), SPRACHE_DEU));

        return atom("moov", atom("mvhd", mvhd.toByteArray()), trak, udta);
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

    private static byte[] hdlr(String art, String unterart, String name) {
        Bw b = new Bw();
        b.u32(0);
        b.ascii(art);
        b.ascii(unterart);
        b.u32(0);
        b.u32(0);
        b.u32(0);
        byte[] n = name.getBytes(ASCII);
        b.u8(n.length);                     // QuickTime: Name als Pascal-String
        b.raw(n);
        return atom("hdlr", b.toByteArray());
    }

    /** Benutzerdaten-Text: Typ (c)xxx, Laenge, Sprache, Text in UTF-8. */
    private static byte[] text(String kuerzel, String text, int sprache) {
        byte[] t = text.getBytes(UTF8);
        Bw b = new Bw();
        b.u16(t.length);
        b.u16(sprache);
        b.raw(t);
        byte[] typ = new byte[4];
        typ[0] = (byte) 0xA9;
        System.arraycopy(kuerzel.getBytes(ASCII), 0, typ, 1, 3);
        return atom(typ, b.toByteArray());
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

    /** Big-endian-Puffer. */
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
