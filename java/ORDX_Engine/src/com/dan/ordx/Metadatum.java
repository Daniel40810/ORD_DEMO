package com.dan.ordx;

/**
 * Ein Feld aus den Metadaten einer Datei, z. B. INAM aus RIFF-INFO oder
 * /Title aus dem PDF-Infoverzeichnis - als Text, im richtigen Zeichensatz
 * dekodiert. Steht im XML fuer comments (Stufe 3c) und spaeter in
 * KA_METADATEN (Stufe 7).
 */
public final class Metadatum {

    private final String quelle;
    private final String id;
    private final String name;
    private final String text;

    /**
     * @param quelle Art der Metadaten (RIFF-INFO, AU-ANMERKUNG, AIFF-TEXT, QT-UDTA, MP4-ILST, PDF-INFO, XMP ...)
     * @param id     Feldkennung in der Datei (INAM, title, NAME, (c)nam, Title ...)
     * @param name   einheitlicher Name (titel, kuenstler, kommentar ...) oder null
     * @param text   Inhalt
     */
    public Metadatum(String quelle, String id, String name, String text) {
        this.quelle = quelle;
        this.id = id;
        this.name = name;
        this.text = text;
    }

    public String quelle() {
        return quelle;
    }

    public String id() {
        return id;
    }

    public String name() {
        return name;
    }

    public String text() {
        return text;
    }
}
