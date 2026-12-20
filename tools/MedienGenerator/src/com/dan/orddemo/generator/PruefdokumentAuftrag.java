package com.dan.orddemo.generator;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * Ein Pruef-Dokument (Nachtrag 3c): Dokument in einer Formatvariante, die das
 * Archiv nicht enthaelt. Im Manifest mit "variante": true.
 */
public final class PruefdokumentAuftrag extends Auftrag {

    private final Pruefdokument format;

    PruefdokumentAuftrag(int nummer, Sammlung sammlung, Ort ort, Tageszeit tageszeit, Pruefdokument format) {
        super(nummer, sammlung, ort, tageszeit, "Pr\u00fcfdokument: " + format.getBeschreibung());
        this.format = format;
    }

    @Override
    public String getArt() {
        return "DOKUMENT";
    }

    @Override
    protected char getPraefix() {
        return 'P';
    }

    public Pruefdokument getFormat() {
        return format;
    }

    @Override
    public boolean istVariante() {
        return true;
    }

    @Override
    public String getBeschreibung() {
        return "Pr\u00fcfdokument f\u00fcr den Dokumentleser von ORDX (Stufe 3c): " + format.getBeschreibung()
               + ". Inhalt fiktiv.";
    }

    @Override
    public String getDatei() {
        return "varianten/" + dateiPraefix() + "_" + format.getKurzname() + "." + format.getEndung();
    }

    @Override
    public List<String> getSchlagworte() {
        return Collections.unmodifiableList(Arrays.asList("Pr\u00fcfdokument", format.getKennung()));
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getKennung());
        j.feld("zeichensatz").wert(format.getZeichensatz());
        j.feld("bom").wert(format.mitBom());
        j.feld("zeilenende").wert(format.getZeilenende());
        j.feld("sprache").wert(format.getSprache());
        j.feld("seiten").wert(format.getSeiten());
        if (format.getPdfVersion() != null) {
            j.feld("pdf_version").wert(format.getPdfVersion());
            j.feld("fassungen").wert(format.getFassungen());
        }
        j.feld("suchbegriffe").texte(Arrays.asList(format.getSuchbegriffe()));
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
    }
}
