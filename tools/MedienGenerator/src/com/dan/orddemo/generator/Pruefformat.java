package com.dan.orddemo.generator;

/**
 * Formatvarianten der Pruefbilder (Nachtrag 3b).
 *
 * Das Archiv enthaelt je Format nur ein, zwei Varianten. Die Pruefbilder
 * decken die uebrigen Zweige der ORDX-Bildleser ab: progressives JPEG,
 * PNG mit Zeilensprung, 16 Bit, Palette mit Transparenz und RGBA, BMP mit
 * Palette, RLE8 und von oben nach unten, TIFF mit LZW, mehrseitig und
 * 16 Bit, Netpbm als Text, WBMP, TGA und Sun Raster mit Palette.
 * Kennungen nach Oracle Multimedia wie bei Bildformat.
 */
public enum Pruefformat {

    JPEG_PROGRESSIV("jpg", "jpeg_progressiv", "image/jpeg", "JFIF", "24BITRGB", "JPEG-PROGRESSIVE",
            "Progressives JPEG (SOF2), mehrere Scans"),
    JPEG_GRAU("jpg", "jpeg_grau", "image/jpeg", "JFIF", "8BITGRAYSCALE", "JPEG",
            "JPEG mit einer Komponente (Graustufen)"),
    PNG_ZEILENSPRUNG("png", "png_zeilensprung", "image/png", "PNGF", "24BITRGB", "DEFLATE-ADAM7",
            "PNG mit Zeilensprung (Adam7)"),
    PNG_16BIT("png", "png_16bit", "image/png", "PNGF", "48BITRGB", "DEFLATE",
            "PNG mit 16 Bit je Kanal; Zeilenfilter 0 bis 4 im Wechsel"),
    PNG_PALETTE("png", "png_palette_transparenz", "image/png", "PNGF", "8BITLUTRGBA", "DEFLATE",
            "PNG mit Palette und Transparenz (tRNS kuerzer als die Palette)"),
    PNG_RGBA("png", "png_rgba", "image/png", "PNGF", "32BITRGBA", "DEFLATE",
            "PNG mit Alphakanal (Verlauf von links nach rechts)"),
    GIF_TRANSPARENZ("gif", "gif_transparenz", "image/gif", "GIFF", "8BITLUTRGBT", "GIFLZW",
            "GIF ohne Zeilensprung mit transparenter Farbe"),
    BMP_PALETTE("bmp", "bmp_palette", "image/bmp", "BMPF", "8BITLUTRGB", "NONE",
            "BMP mit 8-Bit-Palette, Zeilen aufgefuellt"),
    BMP_RLE8("bmp", "bmp_rle8", "image/bmp", "BMPF", "8BITLUTRGB", "BMPRLE",
            "BMP mit 8-Bit-Palette, RLE8-komprimiert"),
    BMP_OBEN_UNTEN("bmp", "bmp_oben_unten", "image/bmp", "BMPF", "24BITRGB", "NONE",
            "BMP mit 24 Bit, Zeilen von oben nach unten (negative Hoehe)"),
    TIFF_LZW("tif", "tiff_lzw", "image/tiff", "TIFF", "24BITRGB", "LZWHDIFF",
            "TIFF mit LZW und horizontalem Praediktor, Streifen zu 16 Zeilen"),
    TIFF_MEHRSEITIG("tif", "tiff_mehrseitig", "image/tiff", "TIFF", "32BITRGBA", "DEFLATE",
            "TIFF Big-Endian mit zwei Seiten: RGBA mit Deflate, EXIF, GPS und XMP; "
            + "dann 4-Bit-Palette mit PackBits"),
    TIFF_16BIT_GRAU("tif", "tiff_16bit_grau", "image/tiff", "TIFF", "16BITGRAYSCALE", "NONE",
            "TIFF mit 16-Bit-Graustufen"),
    PBM_TEXT("pbm", "pbm_text", "image/x-portable-bitmap", "PBMF", "1BITMONOCHROME", "ASCII",
            "PBM als Text (P1)"),
    PGM_TEXT("pgm", "pgm_text", "image/x-portable-graymap", "PGMF", "4BITGRAYSCALE", "ASCII",
            "PGM als Text (P2) mit Hoechstwert 15"),
    PPM_TEXT("ppm", "ppm_text", "image/x-portable-pixmap", "PPMF", "24BITRGB", "ASCII",
            "PPM als Text (P3)"),
    WBMP("wbmp", "wbmp", "image/vnd.wap.wbmp", "WBMP", "1BITMONOCHROME", "NONE",
            "WAP-Bitmap (Typ 0)"),
    TGA_GRAU("tga", "tga_grau", "image/x-tga", "TGAF", "8BITGRAYSCALE", "NONE",
            "TGA mit 8-Bit-Graustufen, Ursprung unten links, ohne TGA-2.0-Fuss"),
    TGA_PALETTE_RLE("tga", "tga_palette_rle", "image/x-tga", "TGAF", "8BITLUTRGB", "TARGARLE",
            "TGA mit Farbtabelle, RLE-komprimiert, Ursprung oben links"),
    RAS_PALETTE("ras", "ras_palette", "image/x-sun-raster", "RASF", "8BITLUTRGB", "NONE",
            "Sun Raster mit Farbtabelle, ungerade Breite (Zeilen aufgefuellt)");

    private final String endung;
    private final String kurzname;
    private final String mime;
    private final String dateiformat;
    private final String inhaltsformat;
    private final String kompression;
    private final String beschreibung;

    Pruefformat(String endung, String kurzname, String mime, String dateiformat, String inhaltsformat,
                String kompression, String beschreibung) {
        this.endung = endung;
        this.kurzname = kurzname;
        this.mime = mime;
        this.dateiformat = dateiformat;
        this.inhaltsformat = inhaltsformat;
        this.kompression = kompression;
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

    public String getInhaltsformat() {
        return inhaltsformat;
    }

    public String getKompression() {
        return kompression;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    /** Anzahl Einzelbilder bzw. Seiten. */
    public int getEinzelbilder() {
        return this == TIFF_MEHRSEITIG ? 2 : 1;
    }

    /** Nur das mehrseitige TIFF traegt EXIF, GPS und XMP. */
    public boolean mitMetadaten() {
        return this == TIFF_MEHRSEITIG;
    }

    /** Verlustfrei: Pixel-Pruefsumme im Manifest (alles ausser JPEG). */
    public boolean istVerlustfrei() {
        return this != JPEG_PROGRESSIV && this != JPEG_GRAU;
    }
}
