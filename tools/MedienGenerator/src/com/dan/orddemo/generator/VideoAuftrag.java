package com.dan.orddemo.generator;

import java.util.ArrayList;
import java.util.List;

/**
 * Ein zu erzeugender Film: Bewegung, Szene, Groesse, Bildrate, Dauer, Format, Ton.
 */
public final class VideoAuftrag extends Auftrag {

    private final Film film;
    private final Sammlung motiv;
    private final Wetter wetter;
    private final int breite;
    private final int hoehe;
    private final int bildrate;
    private final int dauer;
    private final Videoformat format;
    private final Klang ton;
    private final int tonRate;
    private final int tonKanaele;

    VideoAuftrag(int nummer, Sammlung sammlung, Sammlung motiv, Ort ort, Tageszeit tageszeit, Wetter wetter,
                 Film film, int breite, int hoehe, int bildrate, int dauer, Videoformat format,
                 Klang ton, int tonRate, int tonKanaele, String titel) {
        super(nummer, sammlung, ort, tageszeit, titel);
        this.film = film;
        this.motiv = motiv;
        this.wetter = wetter;
        this.breite = breite;
        this.hoehe = hoehe;
        this.bildrate = bildrate;
        this.dauer = dauer;
        this.format = format;
        this.ton = ton;
        this.tonRate = tonRate;
        this.tonKanaele = tonKanaele;
    }

    @Override
    public String getArt() {
        return "VIDEO";
    }

    @Override
    protected char getPraefix() {
        return 'V';
    }

    public Film getFilm() {
        return film;
    }

    public Wetter getWetter() {
        return wetter;
    }

    public int getBreite() {
        return breite;
    }

    public int getHoehe() {
        return hoehe;
    }

    /** Bilder je Sekunde (ganzzahlig). */
    public int getBildrate() {
        return bildrate;
    }

    /** Dauer in Sekunden. */
    public int getDauer() {
        return dauer;
    }

    public int getEinzelbilder() {
        return bildrate * dauer;
    }

    public Videoformat getFormat() {
        return format;
    }

    /** Klang der Tonspur oder null fuer einen stummen Film. */
    public Klang getTon() {
        return ton;
    }

    public int getTonRate() {
        return tonRate;
    }

    public int getTonKanaele() {
        return tonKanaele;
    }

    /** Anzahl Abtastwerte je Kanal in der Tonspur. */
    public int getTonWerte() {
        return tonRate * dauer;
    }

    /**
     * Die Szene als Bildauftrag in der gewuenschten Groesse - Grundlage fuer
     * den Filmmaler. Eigener Startwert, damit sich Film und Fotos unterscheiden.
     */
    public BildAuftrag szene(int w, int h) {
        return new BildAuftrag(500 + nummer, motiv, ort, tageszeit, wetter, w, h, Bildformat.JPEG, "", titel);
    }

    @Override
    public String getBeschreibung() {
        StringBuilder sb = new StringBuilder();
        sb.append(film.getName()).append(", ").append(ort.getName())
          .append(" (").append(ort.getRegion()).append("), ").append(tageszeit.getName());
        if (wetter != Wetter.KLAR) {
            sb.append(", ").append(wetter.getName());
        }
        sb.append(ton == null ? ", ohne Ton" : ", mit Ton");
        sb.append(". Synthetisch erzeugt f\u00fcr das K\u00fcstenarchiv.");
        return sb.toString();
    }

    /** Relativer Dateiname, z. B. video/v01_leuchtturm_westerhever_nacht.avi */
    @Override
    public String getDatei() {
        StringBuilder sb = new StringBuilder("video/");
        sb.append(dateiPraefix()).append('_')
          .append(sammlung.getKuerzel().toLowerCase()).append('_')
          .append(ort.getKuerzel().toLowerCase()).append('_')
          .append(tageszeit.name().toLowerCase());
        if (wetter != Wetter.KLAR) {
            sb.append('_').append(wetter.name().toLowerCase());
        }
        if (format == Videoformat.AVI_DIB) {
            sb.append("_unkomprimiert");
        }
        sb.append('.').append(format.getEndung());
        return sb.toString();
    }

    @Override
    protected List<String> weitereSchlagworte() {
        List<String> s = new ArrayList<String>();
        if (wetter != Wetter.KLAR) {
            s.add(wetter.getName());
        }
        s.add("Film");
        if (ton != null) {
            s.add(ton.getName());
        }
        return s;
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        long ms = dauer * 1000L;
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getDateiformat());
        j.feld("kompression").wert(format.getKompression());
        j.feld("breite").wert(breite);
        j.feld("hoehe").wert(hoehe);
        j.feld("farbtiefe").wert(24);
        j.feld("bildrate").wert(bildrate);
        j.feld("einzelbilder").wert(getEinzelbilder());
        j.feld("dauer_ms").wert(ms);
        j.feld("dauer_s").wert(dauer);
        j.feld("ton").wert(ton != null);
        if (ton != null) {
            j.feld("ton_kodierung").wert("PCM_SIGNED");
            j.feld("ton_abtastrate").wert(tonRate);
            j.feld("ton_kanaele").wert(tonKanaele);
            j.feld("ton_bits").wert(16);
        }
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("metadaten").wert(format.getMetadaten());
        j.feld("zeichensatz").wert(format.getZeichensatz());
        j.feld("gps").wert(format == Videoformat.MOV_JPEG);
    }
}
