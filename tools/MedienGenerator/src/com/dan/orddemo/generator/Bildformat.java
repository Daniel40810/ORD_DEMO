package com.dan.orddemo.generator;

/**
 * Bildformate, die der Generator schreibt.
 *
 * Format-, Inhalts- und Kompressionskennungen folgen den Bezeichnungen von
 * Oracle Multimedia (ORDImage.fileFormat, contentFormat, compressionFormat
 * bzw. SI_IMAGE_FORMATS). Sie sind die Sollwerte, gegen die ORDX in Stufe 3
 * seine Formaterkennung prueft. Nachtrag 3b: GIF mit Zeilensprung heisst
 * GIFLZW-INTERLACED, binaeres Netpbm RAW (Oracle-Tabelle der Bildformate).
 */
public enum Bildformat {

    JPEG("jpg", "image/jpeg", "JFIF", "24BITRGB", "JPEG"),
    PNG("png", "image/png", "PNGF", "24BITRGB", "DEFLATE"),
    // ImageIO schreibt GIF mit Zeilensprung (interlaced); Oracle: GIFLZW-INTERLACED (Nachtrag 3b)
    GIF("gif", "image/gif", "GIFF", "8BITLUTRGB", "GIFLZW-INTERLACED"),
    GIF_ANIMIERT("gif", "image/gif", "GIFF", "8BITLUTRGB", "GIFLZW-INTERLACED"),
    BMP("bmp", "image/bmp", "BMPF", "24BITRGB", "NONE"),
    TIFF("tif", "image/tiff", "TIFF", "24BITRGB", "NONE"),
    TIFF_PACKBITS("tif", "image/tiff", "TIFF", "24BITRGB", "PACKBITS"),
    TIFF_GRAU("tif", "image/tiff", "TIFF", "8BITGRAYSCALE", "NONE"),
    // Netpbm binaer heisst bei Oracle RAW, als Text ASCII (Nachtrag 3b)
    PBM("pbm", "image/x-portable-bitmap", "PBMF", "1BITMONOCHROME", "RAW"),
    PGM("pgm", "image/x-portable-graymap", "PGMF", "8BITGRAYSCALE", "RAW"),
    PPM("ppm", "image/x-portable-pixmap", "PPMF", "24BITRGB", "RAW"),
    PNM("pnm", "image/x-portable-anymap", "PNMF", "24BITRGB", "RAW"),
    TGA("tga", "image/x-tga", "TGAF", "24BITRGB", "NONE"),
    TGA_RLE("tga", "image/x-tga", "TGAF", "24BITRGB", "TARGARLE"),
    RAS("ras", "image/x-sun-raster", "RASF", "24BITRGB", "NONE"),
    RAS_RLE("ras", "image/x-sun-raster", "RASF", "24BITRGB", "SUNRLE");

    private final String endung;
    private final String mime;
    private final String dateiformat;
    private final String inhaltsformat;
    private final String kompression;

    Bildformat(String endung, String mime, String dateiformat, String inhaltsformat, String kompression) {
        this.endung = endung;
        this.mime = mime;
        this.dateiformat = dateiformat;
        this.inhaltsformat = inhaltsformat;
        this.kompression = kompression;
    }

    public String getEndung() {
        return endung;
    }

    public String getMime() {
        return mime;
    }

    /** Oracle-Kennung des Dateiformats, z. B. JFIF, PNGF, TIFF. */
    public String getDateiformat() {
        return dateiformat;
    }

    /** Oracle-Kennung des Inhalts, z. B. 24BITRGB, 8BITGRAYSCALE. */
    public String getInhaltsformat() {
        return inhaltsformat;
    }

    /** Oracle-Kennung der Kompression, z. B. JPEG, DEFLATE, PACKBITS, NONE. */
    public String getKompression() {
        return kompression;
    }

    /** Ob der Generator in dieses Format EXIF schreibt (mit GPS). */
    public boolean mitExif() {
        return this == JPEG;
    }

    /** Ob der Generator in dieses Format ein XMP-Paket schreibt. */
    public boolean mitXmp() {
        return this == JPEG || this == PNG;
    }

    /** Verlustfrei gespeichert: Pixel-Pruefsumme im Manifest (alles ausser JPEG). */
    public boolean istVerlustfrei() {
        return this != JPEG;
    }

    /** Ob das Format nur Graustufen bzw. Schwarzweiss speichert. */
    public boolean istGrau() {
        return this == TIFF_GRAU || this == PGM || this == PBM;
    }
}
