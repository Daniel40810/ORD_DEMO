package com.dan.orddemo.generator;

/**
 * Audioformate, die der Generator schreibt. Format und Kompression nach
 * Oracle Multimedia (ORDAudio.format: WAVE, AUFF, AIFF; compressionType und
 * encoding: MS_PCM, LINEAR, MULAW, TWOS - Oracles Tabellen der Audioformate,
 * Nachtrag 3c), die Kodierung der Abtastwerte nach Java Sound (PCM_SIGNED,
 * PCM_UNSIGNED, ULAW) fuer die Wiedergabe in ORD_Studio.
 */
public enum Audioformat {

    WAV_PCM16("wav", "audio/x-wav", "WAVE", "PCM_SIGNED", 16, "MS_PCM", "RIFF-INFO", "ISO-8859-1"),
    WAV_PCM8("wav", "audio/x-wav", "WAVE", "PCM_UNSIGNED", 8, "MS_PCM", "RIFF-INFO", "ISO-8859-1"),
    AU_PCM16("au", "audio/basic", "AUFF", "PCM_SIGNED", 16, "LINEAR", "AU-ANMERKUNG", "UTF-8"),
    AU_ULAW("au", "audio/basic", "AUFF", "ULAW", 8, "MULAW", "AU-ANMERKUNG", "UTF-8"),
    AIFF_PCM16("aif", "audio/x-aiff", "AIFF", "PCM_SIGNED", 16, "TWOS", "AIFF-TEXT", "US-ASCII");

    private final String endung;
    private final String mime;
    private final String dateiformat;
    private final String kodierung;
    private final int bits;
    private final String kompression;
    private final String metadaten;
    private final String zeichensatz;

    Audioformat(String endung, String mime, String dateiformat, String kodierung, int bits,
                String kompression, String metadaten, String zeichensatz) {
        this.endung = endung;
        this.mime = mime;
        this.dateiformat = dateiformat;
        this.kodierung = kodierung;
        this.bits = bits;
        this.kompression = kompression;
        this.metadaten = metadaten;
        this.zeichensatz = zeichensatz;
    }

    public String getEndung() {
        return endung;
    }

    public String getMime() {
        return mime;
    }

    /** Oracle-Kennung des Formats: WAVE, AUFF oder AIFF. */
    public String getDateiformat() {
        return dateiformat;
    }

    /** Kodierung der Abtastwerte: PCM_SIGNED, PCM_UNSIGNED oder ULAW. */
    public String getKodierung() {
        return kodierung;
    }

    /** Bits je Abtastwert und Kanal. */
    public int getBits() {
        return bits;
    }

    /** Oracle-Kennung: MS_PCM (WAV), LINEAR oder MULAW (AU), TWOS (AIFF). */
    public String getKompression() {
        return kompression;
    }

    /** Wie Titel und Beschreibung in der Datei stehen: RIFF-INFO, AU-ANMERKUNG, AIFF-TEXT. */
    public String getMetadaten() {
        return metadaten;
    }

    /**
     * Zeichensatz der Texte in der Datei: WAV-INFO wie unter Windows ueblich
     * ISO-8859-1, AIFF-Textbloecke laut Spezifikation reines ASCII (Umlaute
     * umschrieben), AU-Anmerkung als UTF-8 (das Format legt nichts fest).
     */
    public String getZeichensatz() {
        return zeichensatz;
    }
}
