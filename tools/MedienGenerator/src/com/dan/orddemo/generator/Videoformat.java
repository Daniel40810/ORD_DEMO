package com.dan.orddemo.generator;

/**
 * Videoformate des Generators. Format- und Kompressionskennungen wie in
 * ORDVideo: AVI bzw. MOOV (QuickTime), Kompression als FourCC.
 */
public enum Videoformat {

    AVI_MJPG("avi", "video/x-msvideo", "AVI", "MJPG", "RIFF-INFO", "ISO-8859-1"),
    AVI_DIB("avi", "video/x-msvideo", "AVI", "DIB ", "RIFF-INFO", "ISO-8859-1"),
    MOV_JPEG("mov", "video/quicktime", "MOOV", "jpeg", "QT-UDTA", "UTF-8");

    private final String endung;
    private final String mime;
    private final String dateiformat;
    private final String kompression;
    private final String metadaten;
    private final String zeichensatz;

    Videoformat(String endung, String mime, String dateiformat, String kompression,
                String metadaten, String zeichensatz) {
        this.endung = endung;
        this.mime = mime;
        this.dateiformat = dateiformat;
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

    /** ORDVideo-Kennung: AVI oder MOOV. */
    public String getDateiformat() {
        return dateiformat;
    }

    /** Kompression als FourCC: MJPG, "DIB " (unkomprimiert) oder jpeg (QuickTime Photo-JPEG). */
    public String getKompression() {
        return kompression;
    }

    /** RIFF-INFO (AVI) oder QT-UDTA (QuickTime-Benutzerdaten). */
    public String getMetadaten() {
        return metadaten;
    }

    public String getZeichensatz() {
        return zeichensatz;
    }
}
