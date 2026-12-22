package com.dan.orddemo.generator;

import java.util.ArrayList;
import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * Ein zu erzeugendes Dokument: Inhalt, Format, Zeichensatz, Zeilenende,
 * Seitenzahl (PDF) und Suchbegriffe fuer die Volltextpruefung.
 */
public final class DokumentAuftrag extends Auftrag {

    private final Schriftstueck inhalt;
    private final Dokumentformat format;
    private final String zeichensatz;
    private final boolean bom;
    private final String zeilenende;
    private final int seiten;
    private final List<String> suchbegriffe;
    private Spursoll spursoll;

    DokumentAuftrag(int nummer, Sammlung sammlung, Ort ort, Tageszeit tageszeit, Schriftstueck inhalt,
                    Dokumentformat format, String zeichensatz, boolean bom, String zeilenende, int seiten,
                    String titel, String... suchbegriffe) {
        super(nummer, sammlung, ort, tageszeit, titel);
        this.inhalt = inhalt;
        this.format = format;
        this.zeichensatz = zeichensatz;
        this.bom = bom;
        this.zeilenende = zeilenende;
        this.seiten = seiten;
        this.suchbegriffe = Collections.unmodifiableList(Arrays.asList(suchbegriffe));
    }

    @Override
    public String getArt() {
        return "DOKUMENT";
    }

    @Override
    protected char getPraefix() {
        return 'D';
    }

    public Schriftstueck getInhalt() {
        return inhalt;
    }

    public Dokumentformat getFormat() {
        return format;
    }

    /** Java-Name des Zeichensatzes, z. B. UTF-8, ISO-8859-1, windows-1252. */
    public String getZeichensatz() {
        return zeichensatz;
    }

    /** UTF-8 mit Byte-Order-Mark am Anfang. */
    public boolean mitBom() {
        return bom;
    }

    /** LF oder CRLF (bei PDF ohne Bedeutung: null). */
    public String getZeilenende() {
        return zeilenende;
    }

    public String getZeilenumbruch() {
        return "CRLF".equals(zeilenende) ? "\r\n" : "\n";
    }

    /** Seitenzahl (nur PDF), sonst 0. */
    public int getSeiten() {
        return seiten;
    }

    /** Woerter, die im sichtbaren Text vorkommen - fuer den Volltexttest in Stufe 7. */
    public List<String> getSuchbegriffe() {
        return suchbegriffe;
    }

    /** Bild fuer Dokumente mit Abbildung (Postkarte). */
    public BildAuftrag bild(int w, int h) {
        return new BildAuftrag(700 + nummer, sammlung, ort, tageszeit, Wetter.KLAR, w, h, Bildformat.JPEG, "", titel);
    }

    @Override
    public String getBeschreibung() {
        return format.getKennung() + "-Dokument zu " + sammlung.getName() + ", " + ort.getName()
             + " (" + ort.getRegion() + "). Inhalt fiktiv, synthetisch erzeugt f\u00fcr das K\u00fcstenarchiv.";
    }

    @Override
    public String getDatei() {
        return "dokumente/" + dateiPraefix() + '_' + sammlung.getKuerzel().toLowerCase() + '_'
             + ort.getKuerzel().toLowerCase() + '_' + inhalt.name().toLowerCase() + '.' + format.getEndung();
    }

    @Override
    protected List<String> weitereSchlagworte() {
        List<String> s = new ArrayList<String>();
        s.add("Dokument");
        s.add(format.getKennung());
        return s;
    }

    /** Vom Generator beim Schreiben einer GPX-Spur gesetzt (Nachtrag 7b). */
    public void setSpursoll(Spursoll spursoll) {
        this.spursoll = spursoll;
    }

    /** Sollwerte der Spur (GPX), sonst null. */
    public Spursoll getSpursoll() {
        return spursoll;
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getKennung());
        j.feld("zeichensatz").wert(format == Dokumentformat.PDF ? null : zeichensatz);
        j.feld("bom").wert(bom);
        j.feld("zeilenende").wert(zeilenende);
        j.feld("sprache").wert("de");
        j.feld("seiten").wert(seiten);
        if (format == Dokumentformat.PDF) {
            j.feld("pdf_version").wert("1.4");
            j.feld("fassungen").wert(1);
        }
        j.feld("suchbegriffe").texte(suchbegriffe);
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
    }
}
