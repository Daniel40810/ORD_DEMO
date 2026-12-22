package com.dan.orddemo.generator;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

import com.dan.orddemo.generator.format.Metadatensoll;

/**
 * Gemeinsame Grundlage aller Medienauftraege (Bild, Audio, spaeter Video und
 * Dokument): Kennung, Sammlung, Ort, Tageszeit, Titel, Aufnahmezeit,
 * Schlagworte und fester Startwert fuer den Zufallsgenerator.
 */
public abstract class Auftrag {

    protected final int nummer;
    protected final Sammlung sammlung;
    protected final Ort ort;
    protected final Tageszeit tageszeit;
    protected final String titel;
    private Textsoll textsoll;

    protected Auftrag(int nummer, Sammlung sammlung, Ort ort, Tageszeit tageszeit, String titel) {
        this.nummer = nummer;
        this.sammlung = sammlung;
        this.ort = ort;
        this.tageszeit = tageszeit;
        this.titel = titel;
    }

    /** Art wie in KA_MEDIUM.ART: BILD, AUDIO, VIDEO oder DOKUMENT. */
    public abstract String getArt();

    /** Ein Buchstabe als Kennungs-Praefix, z. B. B fuer Bild. */
    protected abstract char getPraefix();

    /** Relativer Dateiname im Medienordner. */
    public abstract String getDatei();

    /** Beschreibung fuer Manifest und Metadaten. */
    public abstract String getBeschreibung();

    /** Schreibt die formatabhaengigen Sollwerte samt Groesse und SHA-256 ins Manifest. */
    abstract void schreibeSollwerte(Json j, long bytes, String sha256);

    /** Weitere Schlagworte zur Sammlung, zum Ort und zur Tageszeit. */
    protected List<String> weitereSchlagworte() {
        return Collections.emptyList();
    }

    /** Pruefbild einer Formatvariante (Nachtrag 3b), nicht Teil des Archivs? */
    public boolean istVariante() {
        return false;
    }

    /**
     * Sollwerte der Metadaten (Nachtrag 7a) fuer Bilder; null fuer alles
     * andere und fuer Fehlerfaelle. Steht im Manifest als "metadaten" neben "soll".
     */
    public Metadatensoll getMetadatensoll() {
        return null;
    }

    /** Vom Generator beim Schreiben eines Dokuments gesetzt (Nachtrag 7c). */
    public void setTextsoll(Textsoll textsoll) {
        this.textsoll = textsoll;
    }

    /**
     * Sollwerte zum Text (Nachtrag 7c) fuer jedes Dokument, aus dem ORDX Text
     * liest, auch Pruef-Dokumente und Fehlerfaelle; sonst null. Steht im
     * Manifest als "text" neben "soll".
     */
    public Textsoll getTextsoll() {
        return textsoll;
    }

    /** Gezielt fehlerhafte Datei (Stufe 2c)? */
    public boolean istFehlerfall() {
        return false;
    }

    /** Kennung im Manifest, z. B. B07 oder A03. */
    public String getId() {
        return String.format("%c%02d", getPraefix(), nummer);
    }

    public int getNummer() {
        return nummer;
    }

    public Sammlung getSammlung() {
        return sammlung;
    }

    public Ort getOrt() {
        return ort;
    }

    public Tageszeit getTageszeit() {
        return tageszeit;
    }

    public String getTitel() {
        return titel;
    }

    /** Startwert fuer den Zufallsgenerator - fest je Medium, damit jeder Lauf gleich ist. */
    public long getStartwert() {
        long versatz = getPraefix() == 'B' ? 0L : getPraefix() * 1000003L;   // Bilder wie in Stand 2a
        return 20261220L * 31L + nummer * 7919L + versatz;
    }

    /** Aufnahmezeit, fest abgeleitet: Jahr, Monat, Tag, Stunde, Minute. */
    public int[] getAufnahmezeit() {
        int n = nummer + (getPraefix() == 'B' ? 0 : (getPraefix() - 'A' + 1) * 17);   // Bilder wie in Stand 2a
        int monat = 4 + (n * 5) % 6;              // April bis September
        int tag = 1 + (n * 11) % 28;
        int stunde = tageszeit.getStunde();
        int minute = (n * 13) % 60;
        return new int[] {2026, monat, tag, stunde, minute};
    }

    /** Aufnahmezeit im ISO-Format, z. B. 2026-06-21T07:10:00 */
    public String getAufnahmezeitIso() {
        int[] z = getAufnahmezeit();
        return String.format("%04d-%02d-%02dT%02d:%02d:00", z[0], z[1], z[2], z[3], z[4]);
    }

    /** Aufnahmezeit im EXIF-Format, z. B. 2026:06:21 07:10:00 */
    public String getAufnahmezeitExif() {
        int[] z = getAufnahmezeit();
        return String.format("%04d:%02d:%02d %02d:%02d:00", z[0], z[1], z[2], z[3], z[4]);
    }

    /** Aufnahmedatum ohne Zeit, z. B. 2026-06-21 */
    public String getAufnahmedatum() {
        return getAufnahmezeitIso().substring(0, 10);
    }

    public List<String> getSchlagworte() {
        List<String> s = new ArrayList<String>();
        s.add(sammlung.getName());
        s.add(ort.getGemeinde());
        s.add(ort.getRegion());
        s.add(tageszeit.getName());
        s.addAll(weitereSchlagworte());
        return Collections.unmodifiableList(s);
    }

    /** Kleinbuchstaben-Kennung fuer Dateinamen, z. B. b07 */
    protected String dateiPraefix() {
        return getId().toLowerCase();
    }
}
