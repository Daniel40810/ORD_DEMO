package com.dan.orddemo.generator;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * Ein Pruef-Film (Nachtrag 3c): kurzer Film in einer Formatvariante, die das
 * Archiv nicht enthaelt. Im Manifest mit "variante": true.
 */
public final class PruefFilmAuftrag extends Auftrag {

    private final Prueffilm format;
    private long nutzBytes;
    private long filmDauer;
    private String pixelSha256;
    private String tonSha256;

    PruefFilmAuftrag(int nummer, Prueffilm format) {
        super(nummer, format.getMotiv(), format.getOrt(), format.getTageszeit(),
              "Pr\u00fcffilm: " + format.getBeschreibung());
        this.format = format;
    }

    @Override
    public String getArt() {
        return "VIDEO";
    }

    @Override
    protected char getPraefix() {
        return 'P';
    }

    public Prueffilm getFormat() {
        return format;
    }

    /**
     * Auftrag fuer den Filmmaler. Er malt Bildrate (aufgerundet) mal volle
     * Sekunden; der Schreiber nimmt nur so viele Bilder, wie der Pruef-Film hat.
     */
    public VideoAuftrag maler() {
        int bildrate = (int) ((format.getRate() + format.getScale() - 1) / format.getScale());
        int sekunden = (format.getEinzelbilder() + bildrate - 1) / bildrate;
        return new VideoAuftrag(900 + nummer, sammlung, format.getMotiv(), ort, tageszeit, format.getWetter(),
                                format.getFilm(), format.getBreite(), format.getHoehe(), bildrate, sekunden,
                                Videoformat.AVI_MJPG, format.getTon(), format.getTonRate(),
                                format.getTonKanaele(), getTitel());
    }

    /** Anzahl Tonwerte je Kanal: Dauer der Bilder in der Tonrate, gerundet. */
    public int getTonWerte() {
        return (int) Math.round((double) format.getEinzelbilder() * format.getTonRate() * format.getScale()
                                / format.getRate());
    }

    /** Vom Generator gesetzt: Nutzdaten, Filmdauer (mvhd, ms; nur QuickTime/MP4), Pruefsummen. */
    void setErgebnis(long nutzBytes, long filmDauer, String pixelSha256, String tonSha256) {
        this.nutzBytes = nutzBytes;
        this.filmDauer = filmDauer;
        this.pixelSha256 = pixelSha256;
        this.tonSha256 = tonSha256;
    }

    @Override
    public boolean istVariante() {
        return true;
    }

    @Override
    public String getBeschreibung() {
        return "Pr\u00fcffilm f\u00fcr die Filmleser von ORDX (Stufe 3c): " + format.getBeschreibung()
               + ". Motiv " + format.getFilm().getName() + ", " + ort.getName() + ".";
    }

    @Override
    public String getDatei() {
        return "varianten/" + dateiPraefix() + "_" + format.getKurzname() + "." + format.getEndung();
    }

    @Override
    public List<String> getSchlagworte() {
        return Collections.unmodifiableList(Arrays.asList("Pr\u00fcffilm", format.getDateiformat()));
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        Filmsoll f = new Filmsoll();
        f.mime = format.getMime();
        f.format = format.getDateiformat();
        f.kompression = format.getKompression();
        f.breite = format.getBreite();
        f.hoehe = format.getHoehe();
        f.farbtiefe = format.getFarbtiefe();
        f.palette = format == Prueffilm.AVI_DIB8 ? 64 : 0;
        if (format.istAvi()) {
            f.aufloesung = format == Prueffilm.AVI_DIB8 ? Integer.valueOf(72) : null;
            f.dauerZaehler = (long) format.getEinzelbilder() * format.getScale();
            f.dauerNenner = format.getRate();
        } else {
            f.aufloesung = 72;
            f.dauerZaehler = filmDauer;
            f.dauerNenner = 1000;
        }
        f.rate = format.getRate();
        f.scale = format.getScale();
        f.einzelbilder = format.getEinzelbilder();
        f.nutzBytes = nutzBytes;
        f.ton = format.getTon() != null;
        f.tonKodierung = "PCM_SIGNED";
        f.tonKompression = format.istAvi() ? "MS_PCM" : "TWOS";
        f.tonRate = format.getTonRate();
        f.tonKanaele = format.getTonKanaele();
        f.tonBits = 16;
        f.metadaten = format.getMetadaten();
        f.zeichensatz = format.getZeichensatz();
        f.gps = format.mitGps();
        f.pixelSha256 = pixelSha256;
        f.tonSha256 = tonSha256;
        f.schreiben(j, bytes, sha256);
    }
}
