package com.dan.orddemo.generator;

/**
 * Dokumentformate des Generators (Inhalt fuer ORDDoc).
 */
public enum Dokumentformat {

    TXT("txt", "text/plain", "TXT"),
    CSV("csv", "text/csv", "CSV"),
    HTML("html", "text/html", "HTML"),
    RTF("rtf", "application/rtf", "RTF"),
    XML("xml", "application/xml", "XML"),
    GPX("gpx", "application/gpx+xml", "GPX"),
    PDF("pdf", "application/pdf", "PDF");

    private final String endung;
    private final String mime;
    private final String kennung;

    Dokumentformat(String endung, String mime, String kennung) {
        this.endung = endung;
        this.mime = mime;
        this.kennung = kennung;
    }

    public String getEndung() {
        return endung;
    }

    public String getMime() {
        return mime;
    }

    public String getKennung() {
        return kennung;
    }
}
