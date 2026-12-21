package com.dan.ordx.bearbeitung;

import com.dan.ordx.Art;
import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.quelle.Quelle;

/**
 * Liest ein Bild fuer die Werkstatt: dieselben Leser wie die Analyse (tiefe
 * voll, art=BILD), die Pixel gehen in eine RasterSenke. Ein Bild, das ORDX
 * nicht lesen kann, bricht mit dem Befund der Analyse ab (dieselbe
 * Fehlernummer wie bei set_properties); eines, das ORDX beschreibt, aber
 * nicht dekodiert (CCITT, JPEG im TIFF, verlustfreies JPEG ...), mit ORDX-0606.
 */
final class Rasterleser {

    private Rasterleser() {
    }

    /**
     * @param seite Seite (TIFF) bzw. Einzelbild, ab 0; nur TIFF kennt mehr als 0
     */
    static Rasterbild lesen(Quelle q, String name, int seite) throws Bearbeitungsfehler {
        RasterSenke s = new RasterSenke(seite);
        Optionen o = Optionen.standard().tiefe(Optionen.Tiefe.VOLL).art(Art.BILD);
        Ergebnis e = Ordx.analysieren(q, name, o, s, null);
        if (s.zuGross()) {
            throw new Bearbeitungsfehler(Meldung.ZU_GROSS, "die Quelle hat mehr als " + Rasterbild.MAX_PIXEL
                    + " Pixel");
        }
        if (e.status() == Stufe.FEHLER) {
            throw new Bearbeitungsfehler(e.ersterFehler());
        }
        int bilder = zahl(e.wert("einzelbilder"), 1);
        if (seite > 0 && e.format() != Format.TIFF) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "page gilt nur fuer TIFF, die Quelle ist " + e.format());
        }
        if (seite >= bilder) {
            throw new Bearbeitungsfehler(Meldung.SEITE_FEHLT, seite, bilder - 1);
        }
        if (!s.fertig()) {
            String grund = "nicht dekodiert";
            for (Befund b : e.befunde()) {
                if (b.meldung() == Meldung.NICHT_DEKODIERT || b.meldung() == Meldung.DEKODER_WARNUNG) {
                    grund = b.text();
                    break;
                }
            }
            throw new Bearbeitungsfehler(Meldung.QUELLE_NICHT_BEARBEITBAR, e.format() + ": " + grund);
        }
        Rasterbild r = new Rasterbild(s.breite(), s.hoehe(), s.argb());
        r.format = e.format();
        r.inhalt = (String) e.wert("inhaltsformat");
        r.kompression = (String) e.wert("kompression");
        r.einzelbilder = bilder;
        r.seite = seite;
        StringBuilder m = new StringBuilder();
        if (Boolean.TRUE.equals(e.wert("exif"))) {
            m.append("EXIF");
        }
        if (Boolean.TRUE.equals(e.wert("xmp"))) {
            m.append(m.length() > 0 ? ", " : "").append("XMP");
        }
        if (Boolean.TRUE.equals(e.wert("gps"))) {
            m.append(m.length() > 0 ? ", " : "").append("GPS");
        }
        r.metadaten = m.length() > 0 ? m.toString() : null;
        return r;
    }

    private static int zahl(Object o, int vorgabe) {
        return o instanceof Number ? ((Number) o).intValue() : vorgabe;
    }
}
