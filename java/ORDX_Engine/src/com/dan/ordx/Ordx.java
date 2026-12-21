package com.dan.ordx;

import com.dan.ordx.bild.BildLeser;
import com.dan.ordx.dokument.DokumentLeser;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.film.FilmLeser;
import com.dan.ordx.quelle.DigestSenke;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import com.dan.ordx.ton.TonLeser;
import java.io.IOException;

/**
 * Einstieg in die ORDX-Engine: erkennt ein Medium und liest seine Eigenschaften.
 *
 * Wirft nie: Jeder Fehler wird zum Befund, das Ergebnis traegt dann den
 * Status FEHLER. Die Datenbank-Seite (com.dan.ordx.db) und ORD_Studio rufen
 * nur diese Klasse auf.
 *
 * Ausbau: 3a Erkennung und Textangaben - 3b Bildleser (Struktur, Dekoder,
 * Pixel-Pruefsumme) - 3c Ton (WAV, AU, AIFF/AIFC), Film (AVI, QuickTime,
 * MP4), Dokument (PDF, Sprache, XML), Ton-Pruefsumme - 4c (0.4.1) Beobachter
 * fuer den Aufbau (Bloecke, Befunde an ihrer Stelle).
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
        return analysieren(q, name, o, null, null);
    }

    /**
     * Wie oben, mit eigenen Senken fuer die Pruefsummen in VOLL (in der
     * Datenbank je ein BLOB, siehe com.dan.ordx.db): pixel nimmt das erste
     * Einzelbild als RGBA auf (Bilder, verlustfreie Filme), ton die Abtastwerte
     * (Klaenge, Tonspuren). Ohne Senke rechnet Java die Pruefsumme selbst.
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o, Senke pixel, Senke ton) {
        return analysieren(q, name, o, pixel, ton, null);
    }

    /**
     * Wie oben, dazu ein Beobachter, der den Aufbau des Mediums aufnimmt
     * (ab 0.4.1, Struktur-Inspektor von ORD_Studio): jeden Block mit Ebene,
     * Versatz und Laenge, jeden Befund an seiner Stelle. Das Ergebnis ist mit
     * und ohne Beobachter dasselbe. In der Datenbank gibt es keinen (null).
     */
    public static Ergebnis analysieren(Quelle q, String name, Optionen o, Senke pixel, Senke ton,
                                       Beobachter beobachter) {
        Ergebnis e = new Ergebnis();
        e.beobachter(beobachter);
        try {
            Erkennung.erkennen(q, name, e);
            boolean voll = o.tiefe() == Optionen.Tiefe.VOLL;
            Senke p = pixel == null && voll ? new DigestSenke() : pixel;
            Senke t = ton == null && voll ? new DigestSenke() : ton;
            if (e.format() != null) {
                if (e.art() == Art.BILD) {
                    BildLeser.lesen(q, e, o, p);
                } else if (e.format() == Format.MOOV || e.format() == Format.MP4 || e.format() == Format.MP4A
                           || e.format() == Format.AVI) {
                    FilmLeser.lesen(q, e, o, p, t);
                } else if (e.art() == Art.AUDIO) {
                    TonLeser.lesen(q, e, o, t);
                } else if (e.art() == Art.DOKUMENT) {
                    DokumentLeser.lesen(q, e, o);
                }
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
