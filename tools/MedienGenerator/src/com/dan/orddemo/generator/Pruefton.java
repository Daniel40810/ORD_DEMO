package com.dan.orddemo.generator;

/**
 * Formatvarianten der Prueftoene (Nachtrag 3c, P21 ... P30).
 *
 * Das Archiv hat nur PCM 8/16 Bit und mu-law. Die Prueftoene decken die
 * uebrigen Zweige der ORDX-Tonleser ab: WAVE_FORMAT_EXTENSIBLE mit 24 Bit,
 * Gleitkomma, mu-law und A-law in WAV, IMA-ADPCM (nur Eigenschaften),
 * ein ungerade langer Block mit Fuellbyte, AU mit offener Datenlaenge und
 * 8-Bit-PCM, AIFF mit 24 Bit und AIFC mit Little-Endian-PCM (sowt).
 *
 * Kennungen: format, kompression nach Oracle Multimedia (ORDAudio.format,
 * compressionType = encoding; bei AIFC der FourCC grossgeschrieben),
 * kodierung nach Java Sound (fuer die Wiedergabe in ORD_Studio).
 * IEEE_FLOAT steht nicht in Oracles Tabelle; ORDX nennt Format 3 so.
 */
public enum Pruefton {

    WAV_24BIT_EXT("wav", "wav_24bit_extensible", "audio/x-wav", "WAVE", "PCM_SIGNED", "MS_PCM", 24,
            48000, 2, 2.0, Klang.GLOCKENBOJE, 921,
            "WAV mit WAVE_FORMAT_EXTENSIBLE (PCM), 24 Bit, 48 kHz Stereo"),
    WAV_FLOAT("wav", "wav_float32", "audio/x-wav", "WAVE", "PCM_FLOAT", "IEEE_FLOAT", 32,
            22050, 1, 2.0, Klang.NEBELHORN, 922,
            "WAV mit 32-Bit-Gleitkomma (Format 3) und fact-Block"),
    WAV_MULAW("wav", "wav_mulaw", "audio/x-wav", "WAVE", "ULAW", "MULAW", 8,
            8000, 1, 3.0, Klang.MOEWE_KURZ, 923,
            "WAV mit mu-law (Format 7) und fact-Block"),
    WAV_ALAW("wav", "wav_alaw", "audio/x-wav", "WAVE", "ALAW", "ALAW", 8,
            8000, 1, 3.0, Klang.KUTTERMOTOR, 924,
            "WAV mit A-law (Format 6) und fact-Block"),
    WAV_IMA_ADPCM("wav", "wav_ima_adpcm", "audio/x-wav", "WAVE", "IMA_ADPCM", "DVI_ADPCM", 4,
            22050, 1, 2.0, Klang.SEEHUND, 925,
            "WAV mit IMA-ADPCM (Format 0x11, 505 Werte je Block); ORDX liest nur die Eigenschaften"),
    WAV_UNGERADE("wav", "wav_ungerader_block", "audio/x-wav", "WAVE", "PCM_SIGNED", "MS_PCM", 16,
            16000, 1, 2.5, Klang.NEBELSIGNAL, 926,
            "WAV, 2,5 s, LIST-Block ungerader Laenge mit Fuellbyte"),
    AU_ALAW_OFFEN("au", "au_alaw_laenge_offen", "audio/basic", "AUFF", "ALAW", "ALAW", 8,
            8000, 1, 2.0, Klang.REGEN, 927,
            "AU mit A-law, Datenlaenge im Kopf offen (0xFFFFFFFF)"),
    AU_LINEAR8("au", "au_linear8_stereo", "audio/basic", "AUFF", "PCM_SIGNED", "LINEAR", 8,
            11025, 2, 2.0, Klang.WELLEN, 928,
            "AU mit 8-Bit-PCM (Kodierung 2), Stereo"),
    AIFF_24BIT("aif", "aiff_24bit", "audio/x-aiff", "AIFF", "PCM_SIGNED", "TWOS", 24,
            44100, 2, 2.0, Klang.BRANDUNG, 929,
            "AIFF mit 24 Bit, Stereo"),
    AIFC_SOWT("aifc", "aifc_sowt", "audio/x-aiff", "AIFC", "PCM_SIGNED", "SOWT", 16,
            16000, 1, 2.5, Klang.NEBELSIGNAL, 926,
            "AIFC mit Little-Endian-PCM (sowt); derselbe Klang wie P26 - gleiche Ton-Pruefsumme");

    private final String endung;
    private final String kurzname;
    private final String mime;
    private final String dateiformat;
    private final String kodierung;
    private final String kompression;
    private final int bits;
    private final int abtastrate;
    private final int kanaele;
    private final double dauer;
    private final Klang klang;
    private final int klangNummer;
    private final String beschreibung;

    Pruefton(String endung, String kurzname, String mime, String dateiformat, String kodierung,
             String kompression, int bits, int abtastrate, int kanaele, double dauer, Klang klang,
             int klangNummer, String beschreibung) {
        this.endung = endung;
        this.kurzname = kurzname;
        this.mime = mime;
        this.dateiformat = dateiformat;
        this.kodierung = kodierung;
        this.kompression = kompression;
        this.bits = bits;
        this.abtastrate = abtastrate;
        this.kanaele = kanaele;
        this.dauer = dauer;
        this.klang = klang;
        this.klangNummer = klangNummer;
        this.beschreibung = beschreibung;
    }

    public String getEndung() {
        return endung;
    }

    public String getKurzname() {
        return kurzname;
    }

    public String getMime() {
        return mime;
    }

    public String getDateiformat() {
        return dateiformat;
    }

    public String getKodierung() {
        return kodierung;
    }

    public String getKompression() {
        return kompression;
    }

    public int getBits() {
        return bits;
    }

    public int getAbtastrate() {
        return abtastrate;
    }

    public int getKanaele() {
        return kanaele;
    }

    public double getDauer() {
        return dauer;
    }

    public Klang getKlang() {
        return klang;
    }

    /** Nummer fuer den Startwert der Klangsynthese; gleiche Nummer = gleicher Klang. */
    public int getKlangNummer() {
        return klangNummer;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    /** Metadaten-Art in der Datei. */
    public String getMetadaten() {
        if ("WAVE".equals(dateiformat)) {
            return "RIFF-INFO";
        }
        return "AUFF".equals(dateiformat) ? "AU-ANMERKUNG" : "AIFF-TEXT";
    }

    /** Zeichensatz der Metadaten (wie im Archiv). */
    public String getZeichensatz() {
        if ("WAVE".equals(dateiformat)) {
            return "ISO-8859-1";
        }
        return "AUFF".equals(dateiformat) ? "UTF-8" : "US-ASCII";
    }

    /** Dekodiert ORDX die Abtastwerte (Ton-Pruefsumme)? IMA-ADPCM nicht. */
    public boolean dekodierbar() {
        return this != WAV_IMA_ADPCM;
    }
}
