package com.dan.ordx.ton;

/**
 * Der Inhalt eines fmt-Blocks (WAVEFORMATEX, auch WAVE_FORMAT_EXTENSIBLE) -
 * in WAV und als Tonformat im AVI (strf eines auds-Stroms).
 *
 * Kennungen: kompression() nach Oracles Tabelle der WAV-Kompressionen (MS_PCM,
 * MULAW, ALAW, DVI_ADPCM ...); IEEE_FLOAT und MPEGLAYER3 nennt ORDX selbst,
 * sie fehlen in Oracles Tabelle. kodierung() nach Java Sound.
 */
public final class WaveFormat {

    /** Oracles Tabelle (ORDAudio, WAV) in der Reihenfolge der Formatnummern aus mmreg.h. */
    private static final int[] NUMMER = {0x0000, 0x0001, 0x0002, 0x0003, 0x0005, 0x0006, 0x0007, 0x0010,
        0x0011, 0x0012, 0x0013, 0x0014, 0x0015, 0x0016, 0x0017, 0x0020, 0x0021, 0x0022, 0x0023, 0x0024,
        0x0025, 0x0026, 0x0030, 0x0031, 0x0033, 0x0034, 0x0035, 0x0036, 0x0037, 0x0038, 0x0039, 0x0040,
        0x0050, 0x0055, 0x0200, 0x0202, 0x0203, 0x0300, 0x1000, 0x1001, 0x1002, 0x1003, 0x1004};
    private static final String[] KENNUNG = {"UNKNOWN", "MS_PCM", "MS_ADPCM", "IEEE_FLOAT", "IBM_CVSD", "ALAW",
        "MULAW", "OKI_ADPCM", "DVI_ADPCM", "MEDIASPACE_ADPCM", "SIERRA_ADPCM", "ANTEX_G723_ADPCM", "DIGISTD",
        "DIGIFIX", "DIALOGIC_OKI_ADPCM", "YAMAHA_ADPCM", "SONARC", "DSPGROUP_TRUESPEECH", "ECHOSC1",
        "AUDIOFILE_AF36", "APTX", "AUDIOFILE_AF10", "DOLBY_AC2", "MS_GSM610", "ANTEX_ADPCME",
        "CONTROL_RES_VQLPC", "DIGIREAL", "DIGIADPCM", "CONTROL_RES_CR10", "NMS_VBXADPCM", "CS_IMAADPCM",
        "ANTEX_G721_ADPCM", "MPEG", "MPEGLAYER3", "CREATIVE_ADPCM", "CREATIVE_FASTSPEECH8",
        "CREATIVE_FASTSPEECH10", "FM_TOWNS_SND", "OLIGSM", "OLIADPCM", "OLICELP", "OLISBC", "OLIOPR"};

    /** Formatnummer; bei WAVE_FORMAT_EXTENSIBLE die aus dem SubFormat. */
    public final int nummer;
    public final boolean extensible;
    public final int kanaele;
    public final long abtastrate;
    public final long bytesJeSekunde;
    public final int blockAlign;
    /** Bit je Abtastwert im Container (wBitsPerSample). */
    public final int bits;
    /** Gueltige Bit (Extensible), sonst wie bits. */
    public final int gueltigeBits;
    /** Werte je Block bei ADPCM (cbSize >= 2), sonst 0. */
    public final int werteJeBlock;

    private WaveFormat(int nummer, boolean extensible, int kanaele, long abtastrate, long bytesJeSekunde,
                       int blockAlign, int bits, int gueltigeBits, int werteJeBlock) {
        this.nummer = nummer;
        this.extensible = extensible;
        this.kanaele = kanaele;
        this.abtastrate = abtastrate;
        this.bytesJeSekunde = bytesJeSekunde;
        this.blockAlign = blockAlign;
        this.bits = bits;
        this.gueltigeBits = gueltigeBits;
        this.werteJeBlock = werteJeBlock;
    }

    private static int u16(byte[] b, int p) {
        return (b[p] & 0xFF) | (b[p + 1] & 0xFF) << 8;
    }

    private static long u32(byte[] b, int p) {
        return ((long) u16(b, p + 2) << 16) | u16(b, p);
    }

    /** Liest den Inhalt eines fmt-Blocks; IllegalArgumentException, wenn er zu kurz ist. */
    public static WaveFormat lesen(byte[] b) {
        if (b.length < 14) {
            throw new IllegalArgumentException("fmt-Block hat nur " + b.length + " Byte");
        }
        int tag = u16(b, 0);
        int kanaele = u16(b, 2);
        long rate = u32(b, 4);
        long bps = u32(b, 8);
        int align = u16(b, 12);
        int bits = b.length >= 16 ? u16(b, 14) : 8;
        int cb = b.length >= 18 ? u16(b, 16) : 0;
        int gueltig = bits;
        int werteJeBlock = 0;
        boolean ext = false;
        if (tag == 0xFFFE && b.length >= 40 && cb >= 22) {
            ext = true;
            int vb = u16(b, 18);
            if (vb > 0) {
                gueltig = vb;
            }
            // SubFormat-GUID xxxxxxxx-0000-0010-8000-00AA00389B71: die ersten zwei Byte sind die Formatnummer
            tag = u16(b, 24);
        } else if (cb >= 2 && b.length >= 20) {
            werteJeBlock = u16(b, 18);
        }
        return new WaveFormat(tag, ext, kanaele, rate, bps, align, bits, gueltig, werteJeBlock);
    }

    /** Oracle-Kennung (compressionType = encoding). */
    public String kompression() {
        for (int i = 0; i < NUMMER.length; i++) {
            if (NUMMER[i] == nummer) {
                return KENNUNG[i];
            }
        }
        return "UNKNOWN";
    }

    /** Kodierung der Abtastwerte nach Java Sound; null, wenn es dafuer keinen Namen gibt. */
    public String kodierung() {
        if (nummer == 1) {
            return bits == 8 ? "PCM_UNSIGNED" : "PCM_SIGNED";
        }
        if (nummer == 3) {
            return "PCM_FLOAT";
        }
        if (nummer == 6) {
            return "ALAW";
        }
        if (nummer == 7) {
            return "ULAW";
        }
        if (nummer == 2) {
            return "MS_ADPCM";
        }
        if (nummer == 0x11) {
            return "IMA_ADPCM";
        }
        return null;
    }

    /** Bit je Abtastwert fuer ORDAudio.sampleSize (gueltige Bit). */
    public int bitsAngabe() {
        return gueltigeBits;
    }

    /** Darstellung fuer Abtastwerte; KEINE, wenn ORDX das Format nicht dekodiert. */
    public int darstellung() {
        int bpw = kanaele > 0 ? blockAlign / kanaele : 0;
        if (nummer == 1) {
            if (bpw == 1) {
                return Abtastwerte.U8;
            }
            if (bpw == 2) {
                return Abtastwerte.S16LE;
            }
            if (bpw == 3) {
                return Abtastwerte.S24LE;
            }
            if (bpw == 4) {
                return Abtastwerte.S32LE;
            }
        } else if (nummer == 3) {
            if (bpw == 4) {
                return Abtastwerte.F32LE;
            }
            if (bpw == 8) {
                return Abtastwerte.F64LE;
            }
        } else if (nummer == 6 && bpw == 1) {
            return Abtastwerte.ALAW;
        } else if (nummer == 7 && bpw == 1) {
            return Abtastwerte.ULAW;
        }
        return Abtastwerte.KEINE;
    }

    /** Jeder Block enthaelt genau einen Wert je Kanal (PCM, Gleitkomma, A-law, mu-law)? */
    public boolean festeGroesse() {
        return darstellung() != Abtastwerte.KEINE && blockAlign == kanaele * Abtastwerte.bytes(darstellung());
    }
}
