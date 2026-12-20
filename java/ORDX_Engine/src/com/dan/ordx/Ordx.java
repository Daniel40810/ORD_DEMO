package com.dan.ordx;

import com.dan.ordx.bild.BildLeser;
import com.dan.ordx.bild.DigestSenke;
import com.dan.ordx.bild.PixelSenke;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;

/**
 * Einstieg in die ORDX-Engine: erkennt ein Medium und liest seine Eigenschaften.
 *
 * Wirft nie: Jeder Fehler wird zum Befund, das Ergebnis traegt dann den
 * Status FEHLER. Die Datenbank-Seite (com.dan.ordx.db) und ORD_Studio rufen
 * nur diese Klasse auf.
 *
 * Ausbau: 3a Erkennung und Textangaben - 3b Bildleser (Struktur, Dekoder,
 * Pixel-Pruefsumme) - 3c Ton, Film, Dokument.
 */
public final class Ordx {

    private Ordx() {
    }

    /** Analyse mit Standardoptionen (Struktur, ohne Pruefsumme, ohne erwartete Art). */
    public static Ergebnis analysieren(Quelle q, String name) {
        return analysieren(q, name, Optionen.standard());
    }

    /**
     * @param q    Inhalt
     * @param name Dateiname fuer die Endungspruefung (ORDSource.srcName); null = unbekannt
     * @param o    Optionen
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o) {
        return analysieren(q, name, o, null);
    }

    /**
     * Wie oben, mit eigener Senke fuer die Pixel (in der Datenbank ein BLOB,
     * siehe com.dan.ordx.db). Ohne Senke rechnet Java die Pixel-Pruefsumme.
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o, PixelSenke senke) {
        Ergebnis e = new Ergebnis();
        try {
            Erkennung.erkennen(q, name, e);
            if (e.format() != null && e.art() == Art.BILD) {
                PixelSenke s = senke;
                if (s == null && o.tiefe() == Optionen.Tiefe.VOLL) {
                    s = new DigestSenke();
                }
                BildLeser.lesen(q, e, o, s);
            }
            artPruefen(e, o);
            if (o.pruefsumme()) {
                e.wert("sha256", Pruefsumme.sha256(q));
            }
        } catch (IOException ex) {
            e.befund(Meldung.LESEFEHLER, nachricht(ex));
        } catch (RuntimeException ex) {
            e.befund(Meldung.INTERN, nachricht(ex));
        }
        return e;
    }

    /** Erwartete Art: ein anderer Inhalt ist ein FEHLER; DOKUMENT nimmt alles (wie ORDDoc). */
    private static void artPruefen(Ergebnis e, Optionen o) {
        Art soll = o.art();
        if (soll == null || soll == Art.DOKUMENT || e.format() == null) {
            return;
        }
        if (e.art() != soll) {
            e.befund(Meldung.ART_FALSCH, e.art(), e.format(), soll);
        }
    }

    private static String nachricht(Throwable t) {
        String m = t.getMessage();
        return t.getClass().getSimpleName() + (m == null ? "" : ": " + m);
    }
}
