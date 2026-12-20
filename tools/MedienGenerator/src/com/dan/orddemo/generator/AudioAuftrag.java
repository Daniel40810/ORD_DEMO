package com.dan.orddemo.generator;

import java.util.ArrayList;
import java.util.List;

/**
 * Ein zu erzeugender Klang: Klangart, Ort, Dauer, Abtastrate, Kanaele, Format.
 */
public final class AudioAuftrag extends Auftrag {

    private final Klang klang;
    private final double dauer;
    private final int abtastrate;
    private final int kanaele;
    private final Audioformat format;
    private String tonSha256;

    AudioAuftrag(int nummer, Sammlung sammlung, Ort ort, Tageszeit tageszeit, Klang klang,
                 double dauer, int abtastrate, int kanaele, Audioformat format, String titel) {
        super(nummer, sammlung, ort, tageszeit, titel);
        this.klang = klang;
        this.dauer = dauer;
        this.abtastrate = abtastrate;
        this.kanaele = kanaele;
        this.format = format;
    }

    @Override
    public String getArt() {
        return "AUDIO";
    }

    @Override
    protected char getPraefix() {
        return 'A';
    }

    public Klang getKlang() {
        return klang;
    }

    /** Dauer in Sekunden. */
    public double getDauer() {
        return dauer;
    }

    public int getAbtastrate() {
        return abtastrate;
    }

    public int getKanaele() {
        return kanaele;
    }

    public Audioformat getFormat() {
        return format;
    }

    /** Vom Generator gesetzt (Nachtrag 3c): Ton-Pruefsumme der geschriebenen Werte. */
    void setTonSha256(String tonSha256) {
        this.tonSha256 = tonSha256;
    }

    /** Anzahl Abtastwerte je Kanal. */
    public int getEinzelwerte() {
        return (int) Math.round(dauer * abtastrate);
    }

    @Override
    public String getBeschreibung() {
        return klang.getBeschreibung() + ", " + ort.getName() + " (" + ort.getRegion() + "), "
             + tageszeit.getName() + ". Synthetisch erzeugt f\u00fcr das K\u00fcstenarchiv.";
    }

    /** Relativer Dateiname, z. B. audio/a01_strand_westerhever_brandung.wav */
    @Override
    public String getDatei() {
        return "audio/" + dateiPraefix() + '_'
             + sammlung.getKuerzel().toLowerCase() + '_'
             + ort.getKuerzel().toLowerCase() + '_'
             + klang.name().toLowerCase() + '.' + format.getEndung();
    }

    @Override
    protected List<String> weitereSchlagworte() {
        List<String> s = new ArrayList<String>();
        s.add(klang.getName());
        s.add("Ton");
        return s;
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        int werte = getEinzelwerte();
        long ms = Math.round(werte * 1000.0 / abtastrate);
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getDateiformat());
        j.feld("kodierung").wert(format.getKodierung());
        j.feld("kompression").wert(format.getKompression());
        j.feld("kanaele").wert(kanaele);
        j.feld("abtastrate").wert(abtastrate);
        j.feld("bits").wert(format.getBits());
        j.feld("einzelwerte").wert(werte);
        j.feld("dauer_ms").wert(ms);
        j.feld("dauer_s").wert(Math.round(ms / 1000.0));
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("metadaten").wert(format.getMetadaten());
        j.feld("zeichensatz").wert(format.getZeichensatz());
        if (tonSha256 != null) {
            j.feld("ton_sha256").wert(tonSha256);
        }
    }
}
