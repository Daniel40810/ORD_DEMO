package com.dan.orddemo.generator;

import java.util.ArrayList;
import java.util.List;

import com.dan.orddemo.generator.format.Metadatensoll;

/**
 * Ein zu erzeugendes Bild: Motiv, Ort, Stimmung, Groesse und Format.
 * Titel, Dateiname, Aufnahmezeit und Schlagworte werden daraus abgeleitet.
 */
public final class BildAuftrag extends Auftrag {

    private final Wetter wetter;
    private final int breite;
    private final int hoehe;
    private final Bildformat format;
    private final String variante;
    private String pixelSha256;
    private Metadatensoll metadaten;

    BildAuftrag(int nummer, Sammlung motiv, Ort ort, Tageszeit tageszeit, Wetter wetter,
                int breite, int hoehe, Bildformat format, String variante, String titel) {
        super(nummer, motiv, ort, tageszeit, titel);
        this.wetter = wetter;
        this.breite = breite;
        this.hoehe = hoehe;
        this.format = format;
        this.variante = variante;
    }

    @Override
    public String getArt() {
        return "BILD";
    }

    @Override
    protected char getPraefix() {
        return 'B';
    }

    /** Das Motiv entspricht der Sammlung. */
    public Sammlung getMotiv() {
        return sammlung;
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

    public Bildformat getFormat() {
        return format;
    }

    /** Motivvariante, z. B. "nah" fuer die Nahaufnahme; sonst leer. */
    public String getVariante() {
        return variante == null ? "" : variante;
    }

    /** Vom Generator nach dem Schreiben gesetzt (Nachtrag 3b); null fuer JPEG. */
    /** Vom Generator nach dem Schreiben gesetzt (Nachtrag 7a). */
    void setMetadatensoll(Metadatensoll metadaten) {
        this.metadaten = metadaten;
    }

    @Override
    public Metadatensoll getMetadatensoll() {
        return metadaten;
    }

    void setPixelSha256(String pixelSha256) {
        this.pixelSha256 = pixelSha256;
    }

    /** Anzahl Einzelbilder (nur beim animierten GIF groesser 1). */
    public int getEinzelbilder() {
        return format == Bildformat.GIF_ANIMIERT ? 12 : 1;
    }

    @Override
    public String getBeschreibung() {
        StringBuilder sb = new StringBuilder();
        sb.append(sammlung.getName()).append(", ").append(ort.getName())
          .append(" (").append(ort.getRegion()).append("), ")
          .append(tageszeit.getName());
        if (wetter != Wetter.KLAR) {
            sb.append(", ").append(wetter.getName());
        }
        sb.append(". Synthetisch erzeugt f\u00fcr das K\u00fcstenarchiv.");
        return sb.toString();
    }

    /** Relativer Dateiname im Medienordner, z. B. bilder/b01_leuchtturm_westerhever_morgen.jpg */
    @Override
    public String getDatei() {
        StringBuilder sb = new StringBuilder("bilder/");
        sb.append(dateiPraefix()).append('_')
          .append(sammlung.getKuerzel().toLowerCase()).append('_')
          .append(ort.getKuerzel().toLowerCase()).append('_')
          .append(tageszeit.name().toLowerCase());
        if (wetter != Wetter.KLAR) {
            sb.append('_').append(wetter.name().toLowerCase());
        }
        if (!getVariante().isEmpty()) {
            sb.append('_').append(getVariante());
        }
        if (format == Bildformat.GIF_ANIMIERT) {
            sb.append("_animiert");
        } else if (format == Bildformat.TIFF_PACKBITS || format == Bildformat.TGA_RLE
                   || format == Bildformat.RAS_RLE) {
            sb.append("_rle");
        } else if (format == Bildformat.TIFF_GRAU) {
            sb.append("_grau");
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
        if (sammlung == Sammlung.ROBBE) {
            s.add(ort == Ort.HELGOLAND ? "Kegelrobbe" : "Seehund");
        }
        if (sammlung == Sammlung.STRAND && ort.getRegion().equals("Ostsee")) {
            s.add("Strandkorb");
        }
        if (sammlung == Sammlung.VOGEL) {
            s.add("M\u00f6we");
        }
        return s;
    }

    @Override
    void schreibeSollwerte(Json j, long bytes, String sha256) {
        j.feld("mime").wert(format.getMime());
        j.feld("format").wert(format.getDateiformat());
        j.feld("inhaltsformat").wert(format.getInhaltsformat());
        j.feld("kompression").wert(format.getKompression());
        j.feld("breite").wert(breite);
        j.feld("hoehe").wert(hoehe);
        j.feld("einzelbilder").wert(getEinzelbilder());
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("exif").wert(format.mitExif());
        j.feld("xmp").wert(format.mitXmp());
        j.feld("gps").wert(format.mitExif() || format.mitXmp());
        if (pixelSha256 != null) {
            j.feld("pixel_sha256").wert(pixelSha256);
        }
    }
}
