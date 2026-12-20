package com.dan.ordx;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;
import java.util.Locale;

/**
 * Formatkatalog der Engine.
 *
 * Kennungen folgen Oracle Multimedia (ORDImage.fileFormat, ORDAudio.format,
 * ORDVideo.format); die Bildformate stehen so auch im SQL/MM-Katalog
 * ORDSYS.SI_IMAGE_FORMATS. Die Dokumentformate sind ORDX-eigene Kennungen.
 * Die Familie fasst Formate zusammen, deren Endungen sich gegenseitig
 * vertragen (z. B. .pnm fuer jedes Netpbm-Bild, .xml fuer GPX).
 */
public enum Format {

    // ---------------------------------------------------------------- Bild
    JFIF(Art.BILD, "image/jpeg", Familie.EINZELN, false, "jpg jpeg jpe jfif"),
    PNGF(Art.BILD, "image/png", Familie.EINZELN, false, "png"),
    GIFF(Art.BILD, "image/gif", Familie.EINZELN, false, "gif"),
    BMPF(Art.BILD, "image/bmp", Familie.EINZELN, false, "bmp dib"),
    WBMP(Art.BILD, "image/vnd.wap.wbmp", Familie.EINZELN, false, "wbmp"),
    TIFF(Art.BILD, "image/tiff", Familie.EINZELN, false, "tif tiff"),
    PBMF(Art.BILD, "image/x-portable-bitmap", Familie.NETPBM, false, "pbm"),
    PGMF(Art.BILD, "image/x-portable-graymap", Familie.NETPBM, false, "pgm"),
    PPMF(Art.BILD, "image/x-portable-pixmap", Familie.NETPBM, false, "ppm"),
    PNMF(Art.BILD, "image/x-portable-anymap", Familie.NETPBM, false, "pnm"),
    TGAF(Art.BILD, "image/x-tga", Familie.EINZELN, false, "tga tpic icb vda vst"),
    RASF(Art.BILD, "image/x-sun-raster", Familie.EINZELN, false, "ras sun rs"),

    // ----------------------------------------------------------------- Ton
    WAVE(Art.AUDIO, "audio/x-wav", Familie.EINZELN, false, "wav wave"),
    AUFF(Art.AUDIO, "audio/basic", Familie.EINZELN, false, "au snd"),
    AIFF(Art.AUDIO, "audio/x-aiff", Familie.EINZELN, false, "aif aiff"),

    // ---------------------------------------------------------------- Film
    AVI(Art.VIDEO, "video/x-msvideo", Familie.EINZELN, false, "avi"),
    MOOV(Art.VIDEO, "video/quicktime", Familie.EINZELN, false, "mov qt"),

    // ------------------------------------------------------------ Dokument
    TXT(Art.DOKUMENT, "text/plain", Familie.TEXT, true, "txt text log"),
    CSV(Art.DOKUMENT, "text/csv", Familie.TEXT, true, "csv"),
    HTML(Art.DOKUMENT, "text/html", Familie.EINZELN, true, "html htm xhtml"),
    RTF(Art.DOKUMENT, "application/rtf", Familie.EINZELN, true, "rtf"),
    XML(Art.DOKUMENT, "application/xml", Familie.XML, true, "xml"),
    GPX(Art.DOKUMENT, "application/gpx+xml", Familie.XML, true, "gpx"),
    PDF(Art.DOKUMENT, "application/pdf", Familie.EINZELN, false, "pdf");

    /** Formate, deren Endungen gegenseitig passen. */
    public enum Familie {
        EINZELN, NETPBM, TEXT, XML
    }

    private final Art art;
    private final String mime;
    private final Familie familie;
    private final boolean text;
    private final List<String> endungen;

    Format(Art art, String mime, Familie familie, boolean text, String endungen) {
        this.art = art;
        this.mime = mime;
        this.familie = familie;
        this.text = text;
        this.endungen = Collections.unmodifiableList(Arrays.asList(endungen.split(" ")));
    }

    public Art art() {
        return art;
    }

    public String mime() {
        return mime;
    }

    public Familie familie() {
        return familie;
    }

    /** true fuer Textformate (Zeichensatz, BOM, Zeilenende werden bestimmt). */
    public boolean istText() {
        return text;
    }

    /** Uebliche Endungen, kleingeschrieben; die erste ist die bevorzugte. */
    public List<String> endungen() {
        return endungen;
    }

    /** Format zu einer Endung (ohne Punkt), null wenn unbekannt. */
    public static Format zurEndung(String endung) {
        if (endung == null || endung.isEmpty()) {
            return null;
        }
        String e = endung.toLowerCase(Locale.ROOT);
        for (Format f : values()) {
            if (f.endungen.contains(e)) {
                return f;
            }
        }
        return null;
    }

    /**
     * true, wenn die Endung zu diesem Format passt: die eigene Endung oder die
     * allgemeine Endung der Familie (.pnm fuer jedes Netpbm-Bild, .xml fuer
     * GPX, .txt fuer CSV). Eine spezielle Endung (.ppm, .gpx) passt nur zum
     * eigenen Format.
     */
    public boolean passtZuEndung(String endung) {
        Format f = zurEndung(endung);
        if (f == null) {
            return false;
        }
        if (f == this) {
            return true;
        }
        return familie != Familie.EINZELN && f.familie == familie && f.istAllgemein();
    }

    /** Allgemeines Format seiner Familie (PNMF, XML, TXT). */
    public boolean istAllgemein() {
        return this == PNMF || this == XML || this == TXT;
    }
}
