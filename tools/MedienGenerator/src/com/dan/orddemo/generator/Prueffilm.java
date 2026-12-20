package com.dan.orddemo.generator;

/**
 * Formatvarianten der Pruef-Filme (Nachtrag 3c, P31 ... P36).
 *
 * Das Archiv hat AVI mit ganzzahliger Bildrate und idx1 sowie QuickTime mit
 * moov vor mdat ohne Ton. Die Pruef-Filme decken die uebrigen Zweige der
 * ORDX-Filmleser ab: Bildrate als Bruch (30000/1001), 8-Bit-DIB mit Palette
 * und Aufloesung, OpenDML-Index, mdat vor moov mit Tonspur und Editlisten,
 * unkomprimiertes raw mit 64-Bit-Versaetzen und MP4 mit iTunes-Metadaten.
 *
 * Kennungen wie ORDVideo: format AVI, MOOV, MP4; kompression als FourCC
 * (bei AVI grossgeschrieben aus strf, bei QuickTime/MP4 aus stsd).
 */
public enum Prueffilm {

    AVI_NTSC("avi", "avi_mjpg_29_97", "video/x-msvideo", "AVI", "MJPG", 320, 180, 30000, 1001, 89, 24,
            Film.BRANDUNG, Sammlung.STRAND, Ort.TIMMENDORF, Tageszeit.MITTAG, Wetter.KLAR,
            Klang.WELLEN, 22050, 1, "RIFF-INFO", "ISO-8859-1", false,
            "AVI Motion-JPEG mit 30000/1001 Bildern je Sekunde und PCM-Ton"),
    AVI_DIB8("avi", "avi_dib8_palette", "video/x-msvideo", "AVI", "DIB ", 150, 90, 4, 1, 8, 8,
            Film.ROBBEN_ZOOM, Sammlung.ROBBE, Ort.HELGOLAND, Tageszeit.MORGEN, Wetter.KLAR,
            null, 0, 0, "RIFF-INFO", "ISO-8859-1", false,
            "AVI unkomprimiert, 8 Bit mit 64-Farben-Palette, 72 dpi, Zeilen aufgefuellt"),
    AVI_ODML("avi", "avi_opendml_index", "video/x-msvideo", "AVI", "MJPG", 256, 144, 10, 1, 20, 24,
            Film.MOEWEN, Sammlung.VOGEL, Ort.BUESUM, Tageszeit.ABEND, Wetter.KLAR,
            null, 0, 0, "RIFF-INFO", "ISO-8859-1", false,
            "AVI mit OpenDML-Index (indx, ix00, dmlh) statt idx1"),
    MOV_MDAT_VORN("mov", "mov_mdat_vorn_ton", "video/quicktime", "MOOV", "jpeg", 320, 180, 12, 1, 24, 24,
            Film.KUTTER, Sammlung.HAFEN, Ort.NIENDORF, Tageszeit.MITTAG, Wetter.KLAR,
            Klang.WELLEN, 22050, 2, "QT-UDTA", "UTF-8", true,
            "QuickTime mit mdat vor moov, Editlisten und PCM-Tonspur (twos, Stereo)"),
    MOV_RAW_CO64("mov", "mov_raw_co64", "video/quicktime", "MOOV", "raw ", 128, 72, 6, 1, 12, 24,
            Film.LEUCHTFEUER, Sammlung.LEUCHTTURM, Ort.DAHMESHOEVED, Tageszeit.NACHT, Wetter.KLAR,
            null, 0, 0, "QT-UDTA", "UTF-8", true,
            "QuickTime unkomprimiert (raw, RGB 24 Bit) mit 64-Bit-Versaetzen (co64)"),
    MP4_JPEG("mp4", "mp4_jpeg_itunes", "video/mp4", "MP4", "mp4v", 256, 144, 12, 1, 24, 24,
            Film.MOEWEN, Sammlung.VOGEL, Ort.TRAVEMUENDE, Tageszeit.MORGEN, Wetter.KLAR,
            null, 0, 0, "MP4-ILST", "UTF-8", true,
            "MP4 (isom) mit JPEG-Bildern (mp4v, Objekttyp 0x6C) und iTunes-Metadaten");

    private final String endung;
    private final String kurzname;
    private final String mime;
    private final String dateiformat;
    private final String kompression;
    private final int breite;
    private final int hoehe;
    private final int rate;
    private final int scale;
    private final int einzelbilder;
    private final int farbtiefe;
    private final Film film;
    private final Sammlung motiv;
    private final Ort ort;
    private final Tageszeit tageszeit;
    private final Wetter wetter;
    private final Klang ton;
    private final int tonRate;
    private final int tonKanaele;
    private final String metadaten;
    private final String zeichensatz;
    private final boolean gps;
    private final String beschreibung;

    Prueffilm(String endung, String kurzname, String mime, String dateiformat, String kompression, int breite,
              int hoehe, int rate, int scale, int einzelbilder, int farbtiefe, Film film, Sammlung motiv, Ort ort,
              Tageszeit tageszeit, Wetter wetter, Klang ton, int tonRate, int tonKanaele, String metadaten,
              String zeichensatz, boolean gps, String beschreibung) {
        this.endung = endung;
        this.kurzname = kurzname;
        this.mime = mime;
        this.dateiformat = dateiformat;
        this.kompression = kompression;
        this.breite = breite;
        this.hoehe = hoehe;
        this.rate = rate;
        this.scale = scale;
        this.einzelbilder = einzelbilder;
        this.farbtiefe = farbtiefe;
        this.film = film;
        this.motiv = motiv;
        this.ort = ort;
        this.tageszeit = tageszeit;
        this.wetter = wetter;
        this.ton = ton;
        this.tonRate = tonRate;
        this.tonKanaele = tonKanaele;
        this.metadaten = metadaten;
        this.zeichensatz = zeichensatz;
        this.gps = gps;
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

    public String getKompression() {
        return kompression;
    }

    public int getBreite() {
        return breite;
    }

    public int getHoehe() {
        return hoehe;
    }

    /** Bildrate als Bruch rate/scale. */
    public int getRate() {
        return rate;
    }

    public int getScale() {
        return scale;
    }

    public int getEinzelbilder() {
        return einzelbilder;
    }

    public int getFarbtiefe() {
        return farbtiefe;
    }

    public Film getFilm() {
        return film;
    }

    public Sammlung getMotiv() {
        return motiv;
    }

    public Ort getOrt() {
        return ort;
    }

    public Tageszeit getTageszeit() {
        return tageszeit;
    }

    public Wetter getWetter() {
        return wetter;
    }

    /** Klang der Tonspur oder null. */
    public Klang getTon() {
        return ton;
    }

    public int getTonRate() {
        return tonRate;
    }

    public int getTonKanaele() {
        return tonKanaele;
    }

    public String getMetadaten() {
        return metadaten;
    }

    public String getZeichensatz() {
        return zeichensatz;
    }

    public boolean mitGps() {
        return gps;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    public boolean istAvi() {
        return "AVI".equals(dateiformat);
    }
}
