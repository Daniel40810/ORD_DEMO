package com.dan.orddemo.generator;

/**
 * Formatvarianten der Pruef-Dokumente (Nachtrag 3c, P37 ... P42).
 *
 * Die Archiv-PDFs sind PDF 1.4 mit klassischer Querverweistabelle und
 * unkomprimierten Stroemen. Die Pruef-Dokumente decken die uebrigen Zweige
 * des ORDX-Dokumentlesers ab: PDF 1.5 mit Querverweis-Strom, Objektstroemen,
 * FlateDecode und verschachteltem Seitenbaum; PDF mit inkrementeller
 * Aenderung; Text in UTF-16; XML, HTML und RTF mit Sprach- und
 * Zeichensatzangaben, die das Archiv nicht hat.
 */
public enum Pruefdokument {

    PDF15("pdf", "pdf15_objektstroeme", "application/pdf", "PDF", null, false, null, "de", 3, "1.5", 1,
            "PDF 1.5 mit Querverweis-Strom (Praediktor 12), Objektstroemen, FlateDecode, "
            + "verschachteltem Seitenbaum und /Lang", "Querverweis", "Objektstrom", "Seitenbaum"),
    PDF_INKREMENTELL("pdf", "pdf_inkrementell", "application/pdf", "PDF", null, false, null, "de", 1, "1.4", 2,
            "PDF 1.4 mit inkrementeller \u00c4nderung: neuer Katalog mit /Lang und neues "
            + "Infoverzeichnis im zweiten Querverweis-Abschnitt (/Prev)", "Fassung", "Leuchtfeuer"),
    TXT_UTF16("txt", "txt_utf16le", "text/plain", "TXT", "UTF-16LE", true, "CRLF", "de", 0, null, 0,
            "Text in UTF-16 Little-Endian mit BOM, CRLF", "Seezeichen", "Tonne"),
    XML_LATIN1("xml", "xml_latin1_lang", "application/xml", "XML", "ISO-8859-1", false, "LF", "de", 0, null, 0,
            "XML in ISO-8859-1 (Deklaration) mit xml:lang am Wurzelelement", "Pegelstand", "Hochwasser"),
    HTML_1252("html", "html_windows1252", "text/html", "HTML", "windows-1252", false, "CRLF", "de", 0, null, 0,
            "HTML mit meta charset windows-1252 und Content-Language statt lang", "Kurtaxe", "Strandkorbmiete"),
    RTF_UNICODE("rtf", "rtf_unicode_lang", "application/rtf", "RTF", "windows-1252", false, "CRLF", "de", 0,
            null, 0, "RTF mit \\uN-Zeichen und \\lang1031 im Text (ohne \\deflang)", "Robbenstation",
            "Aufzuchtbecken");

    private final String endung;
    private final String kurzname;
    private final String mime;
    private final String kennung;
    private final String zeichensatz;
    private final boolean bom;
    private final String zeilenende;
    private final String sprache;
    private final int seiten;
    private final String pdfVersion;
    private final int fassungen;
    private final String beschreibung;
    private final String[] suchbegriffe;

    Pruefdokument(String endung, String kurzname, String mime, String kennung, String zeichensatz, boolean bom,
                  String zeilenende, String sprache, int seiten, String pdfVersion, int fassungen,
                  String beschreibung, String... suchbegriffe) {
        this.endung = endung;
        this.kurzname = kurzname;
        this.mime = mime;
        this.kennung = kennung;
        this.zeichensatz = zeichensatz;
        this.bom = bom;
        this.zeilenende = zeilenende;
        this.sprache = sprache;
        this.seiten = seiten;
        this.pdfVersion = pdfVersion;
        this.fassungen = fassungen;
        this.beschreibung = beschreibung;
        this.suchbegriffe = suchbegriffe;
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

    public String getKennung() {
        return kennung;
    }

    public String getZeichensatz() {
        return zeichensatz;
    }

    public boolean mitBom() {
        return bom;
    }

    public String getZeilenende() {
        return zeilenende;
    }

    /** Sprache des Inhalts (ORDX liest sie in 3c nur aus Angaben im Dokument). */
    public String getSprache() {
        return sprache;
    }

    public int getSeiten() {
        return seiten;
    }

    public String getPdfVersion() {
        return pdfVersion;
    }

    public int getFassungen() {
        return fassungen;
    }

    public String getBeschreibung() {
        return beschreibung;
    }

    public String[] getSuchbegriffe() {
        return suchbegriffe.clone();
    }
}
