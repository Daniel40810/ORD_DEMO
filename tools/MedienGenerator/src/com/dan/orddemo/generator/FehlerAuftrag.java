package com.dan.orddemo.generator;

import java.util.Collections;
import java.util.List;

/**
 * Ein gezielt fehlerhaftes Medium, abgeleitet aus einem anderen Medium (Quelle)
 * oder frei erzeugt. Das Manifest haelt fest, was ORDX erkennen soll.
 */
public final class FehlerAuftrag extends Auftrag {

    private final Fehlerart fehlerart;
    private final String quelle;
    private final String name;
    private final String art;
    private final String format;
    private final String mime;
    private final String erwartung;
    private final String hinweis;
    private final Eingriff eingriff;
    private final double wert;

    /**
     * @param quelle    Kennung des Ausgangsmediums oder null
     * @param name      Dateiname im Ordner fehlerfaelle/ (ggf. ohne Endung)
     * @param art       Art, die der Name nahelegt: BILD, AUDIO, VIDEO, DOKUMENT
     * @param format    Format, das die Inhaltserkennung finden soll, oder null
     * @param mime      MIME-Typ nach Inhalt oder null
     * @param erwartung OK, WARNUNG oder FEHLER - was ORDX melden soll
     */
    FehlerAuftrag(int nummer, Sammlung sammlung, Ort ort, Fehlerart fehlerart, Eingriff eingriff, double wert,
                  String quelle, String name, String art, String format, String mime, String erwartung,
                  String titel, String hinweis) {
        super(nummer, sammlung, ort, Tageszeit.MITTAG, titel);
        this.fehlerart = fehlerart;
        this.quelle = quelle;
        this.name = name;
        this.art = art;
        this.format = format;
        this.mime = mime;
        this.erwartung = erwartung;
        this.hinweis = hinweis;
        this.eingriff = eingriff;
        this.wert = wert;
    }

    public Eingriff getEingriff() {
        return eingriff;
    }

    /** Zahl zum Eingriff (Anteil, Bytezahl) oder 0. */
    public double getWert() {
        return wert;
    }

    @Override
    public String getArt() {
        return art;
    }

    @Override
    protected char getPraefix() {
        return 'F';
    }

    @Override
    public boolean istFehlerfall() {
        return true;
    }

    public Fehlerart getFehlerart() {
        return fehlerart;
    }

    /** Kennung des Ausgangsmediums oder null. */
    public String getQuelle() {
        return quelle;
    }

    public String getHinweis() {
        return hinweis;
    }

    @Override
    public String getBeschreibung() {
        return "Fehlerfall: " + hinweis;
    }

    @Override
    public String getDatei() {
        return "fehlerfaelle/" + name;
    }

    @Override
    public List<String> getSchlagworte() {
        return Collections.singletonList("Fehlerfall");
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        j.feld("fehlerart").wert(fehlerart.name());
        j.feld("erwartung").wert(erwartung);
        j.feld("quelle").wert(quelle);
        j.feld("mime").wert(mime);
        j.feld("format").wert(format);
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("hinweis").wert(hinweis);
    }
}
