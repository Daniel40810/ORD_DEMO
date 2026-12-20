package com.dan.orddemo.generator;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

/**
 * Ein Pruefton (Nachtrag 3c): kurzer Klang in einer Formatvariante, die das
 * Archiv nicht enthaelt. Im Manifest mit "variante": true.
 */
public final class PrueftonAuftrag extends Auftrag {

    private final Pruefton format;
    private String tonSha256;
    private long einzelwerte;

    PrueftonAuftrag(int nummer, Sammlung sammlung, Ort ort, Tageszeit tageszeit, Pruefton format) {
        super(nummer, sammlung, ort, tageszeit, "Pr\u00fcfton: " + format.getBeschreibung());
        this.format = format;
    }

    @Override
    public String getArt() {
        return "AUDIO";
    }

    @Override
    protected char getPraefix() {
        return 'P';
    }

    public Pruefton getFormat() {
        return format;
    }

    /** Klangauftrag fuer die Synthese - gleiche Klangnummer, gleicher Klang. */
    public AudioAuftrag klang() {
        return new AudioAuftrag(format.getKlangNummer(), sammlung, ort, tageszeit, format.getKlang(),
                                format.getDauer(), format.getAbtastrate(), format.getKanaele(),
                                Audioformat.WAV_PCM16, getTitel());
    }

    /** Vom Generator gesetzt: Ton-Pruefsumme (null, wenn ORDX nicht dekodiert) und Anzahl Werte je Kanal. */
    void setErgebnis(String tonSha256, long einzelwerte) {
        this.tonSha256 = tonSha256;
        this.einzelwerte = einzelwerte;
    }

    @Override
    public boolean istVariante() {
        return true;
    }

    @Override
    public String getBeschreibung() {
        return "Pr\u00fcfton f\u00fcr die Tonleser von ORDX (Stufe 3c): " + format.getBeschreibung()
               + ". Klang " + format.getKlang().getName() + ", " + ort.getName() + ".";
    }

    @Override
    public String getDatei() {
        return "varianten/" + dateiPraefix() + "_" + format.getKurzname() + "." + format.getEndung();
    }

    @Override
    public List<String> getSchlagworte() {
        return Collections.unmodifiableList(Arrays.asList("Pr\u00fcfton", format.getDateiformat()));
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        long ms = Math.round(einzelwerte * 1000.0 / format.getAbtastrate());
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getDateiformat());
        j.feld("kodierung").wert(format.getKodierung());
        j.feld("kompression").wert(format.getKompression());
        j.feld("kanaele").wert(format.getKanaele());
        j.feld("abtastrate").wert(format.getAbtastrate());
        j.feld("bits").wert(format.getBits());
        j.feld("einzelwerte").wert(einzelwerte);
        j.feld("dauer_ms").wert(ms);
        j.feld("dauer_s").wert(Math.round(ms / 1000.0));
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("metadaten").wert(format.getMetadaten());
        j.feld("zeichensatz").wert(format.getZeichensatz());
        if (tonSha256 != null) {
            j.feld("ton_sha256").wert(tonSha256);
        } else {
            // Kodierung ohne Dekoder (IMA-ADPCM): Eigenschaften ja, Abtastwerte nein -
            // mit tiefe=voll meldet ORDX das als WARNUNG (ORDX-0305), sonst OK
            j.feld("erwartung_voll").wert("WARNUNG");
        }
    }
}
