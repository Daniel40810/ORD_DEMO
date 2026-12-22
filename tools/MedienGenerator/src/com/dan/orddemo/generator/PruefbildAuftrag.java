package com.dan.orddemo.generator;

import java.util.Arrays;
import java.util.Collections;
import java.util.List;

import com.dan.orddemo.generator.format.Metadatensoll;

/**
 * Ein Pruefbild (Nachtrag 3b): kleines Bild in einer Formatvariante, die das
 * Archiv nicht enthaelt. Im Manifest mit "variante": true - es gehoert nicht
 * zum Kuestenarchiv, sondern prueft die Bildleser von ORDX.
 *
 * Das Motiv malt der SzenenMaler wie bei den Archivbildern; der Startwert
 * unterscheidet sich (Kennung P statt B), die Szenen also auch.
 */
public final class PruefbildAuftrag extends Auftrag {

    private final Wetter wetter;
    private final int breite;
    private final int hoehe;
    private final Pruefformat format;
    private String pixelSha256;
    private Metadatensoll metadaten;

    PruefbildAuftrag(int nummer, Sammlung motiv, Ort ort, Tageszeit tageszeit, Wetter wetter,
                     int breite, int hoehe, Pruefformat format) {
        super(nummer, motiv, ort, tageszeit, "Pr\u00fcfbild: " + format.getBeschreibung());
        this.wetter = wetter;
        this.breite = breite;
        this.hoehe = hoehe;
        this.format = format;
    }

    @Override
    public String getArt() {
        return "BILD";
    }

    @Override
    protected char getPraefix() {
        return 'P';
    }

    public Pruefformat getFormat() {
        return format;
    }

    public int getBreite() {
        return breite;
    }

    public int getHoehe() {
        return hoehe;
    }

    /** Auftrag fuer den SzenenMaler: gleiches Motiv in der Groesse des Pruefbilds. */
    public BildAuftrag motiv() {
        return new BildAuftrag(100 + nummer, sammlung, ort, tageszeit, wetter, breite, hoehe,
                               Bildformat.PNG, "", getTitel());
    }

    /** Vom Generator nach dem Schreiben gesetzt; null fuer JPEG. */
    void setPixelSha256(String pixelSha256) {
        this.pixelSha256 = pixelSha256;
    }

    /** Vom Generator nach dem Schreiben gesetzt (Nachtrag 7a). */
    void setMetadatensoll(Metadatensoll metadaten) {
        this.metadaten = metadaten;
    }

    @Override
    public Metadatensoll getMetadatensoll() {
        return metadaten;
    }

    @Override
    public boolean istVariante() {
        return true;
    }

    @Override
    public String getBeschreibung() {
        return "Pr\u00fcfbild f\u00fcr " + ("7a".equals(format.getNachtrag()) ? "die Metadaten" : "die Bildleser")
               + " von ORDX (" + ("7a".equals(format.getNachtrag()) ? "Nachtrag 7a" : "Stufe 3b") + "): "
               + format.getBeschreibung()
               + ". Motiv " + sammlung.getName() + ", " + ort.getName() + ".";
    }

    @Override
    public String getDatei() {
        return "varianten/" + dateiPraefix() + "_" + format.getKurzname() + "." + format.getEndung();
    }

    @Override
    public List<String> getSchlagworte() {
        return Collections.unmodifiableList(Arrays.asList("Pr\u00fcfbild", format.getDateiformat()));
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getDateiformat());
        j.feld("inhaltsformat").wert(format.getInhaltsformat());
        j.feld("kompression").wert(format.getKompression());
        j.feld("breite").wert(breite);
        j.feld("hoehe").wert(hoehe);
        j.feld("einzelbilder").wert(format.getEinzelbilder());
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("exif").wert(format.hatExif());
        j.feld("xmp").wert(format.hatXmp());
        j.feld("gps").wert(format.hatGps());
        if (pixelSha256 != null) {
            j.feld("pixel_sha256").wert(pixelSha256);
        }
        if (format.getErwartung() != null) {
            j.feld("erwartung").wert(format.getErwartung());        // Status in jeder Tiefe (P49)
        }
    }
}
