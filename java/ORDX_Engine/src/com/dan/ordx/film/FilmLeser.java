package com.dan.ordx.film;

import com.dan.ordx.Art;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import com.dan.ordx.ton.Abtastwerte;
import java.awt.image.BufferedImage;
import java.io.EOFException;
import java.io.IOException;
import javax.imageio.ImageReader;

/**
 * Einstieg der Filmleser (Stufe 3c): AVI (AviLeser), QuickTime und MP4
 * (AtomLeser). Ein MP4 ohne Bildspur ist ein Klang (Format MP4A, wie
 * ORDAudio.format MP4).
 *
 * STRUKTUR (Standard): Kopf, Stroeme/Spuren, Lage aller Einzelbilder und
 * Tonbloecke (jeder muss in der Datei liegen), Bildrate, Dauer, Bitrate,
 * Tonspur, Metadaten, Index. VOLL: zusaetzlich alle Einzelbilder dekodieren
 * (JPEG ueber ImageIO, DIB und raw selbst), Pixel-Pruefsumme des ersten
 * Einzelbilds bei verlustfreien Filmen (DIB, raw), Ton-Pruefsumme der Tonspur.
 */
public final class FilmLeser {

    /** Ein entnommenes Einzelbild (ordx_video.einzelbild). */
    public static final class Einzelbild {
        /** Bilddatei (JPEG unveraendert, DIB/raw als BMP) oder null bei FEHLER. */
        public final byte[] daten;
        /** Analyse des Films mit Befunden; dazu format, mime, bytes, breite, hoehe des Einzelbilds. */
        public final Ergebnis ergebnis;

        Einzelbild(byte[] daten, Ergebnis ergebnis) {
            this.daten = daten;
            this.ergebnis = ergebnis;
        }
    }

    private FilmLeser() {
    }

    /**
     * Liest den Film und traegt Eigenschaften und Befunde ins Ergebnis ein.
     *
     * @param pixel Senke fuer das erste Einzelbild (VOLL, verlustfrei) oder null
     * @param ton   Senke fuer die Abtastwerte der Tonspur (VOLL) oder null
     */
    public static void lesen(Quelle q, Ergebnis e, Optionen o, Senke pixel, Senke ton) throws IOException {
        Filmkontext k = new Filmkontext(q, e);
        try {
            einlesen(k);
            if (o.tiefe() == Optionen.Tiefe.VOLL) {
                dekodieren(k, pixel, ton);
            }
        } catch (Filmfehler f) {
            verwerfen(e);
            e.befundBei(f.versatz(), f.meldung(), f.werte());
        } catch (EOFException x) {
            verwerfen(e);
            e.befundBei(k.n, k.kopfGelesen ? Meldung.FILM_STRUKTUR : Meldung.FILM_KOPF, x.getMessage());
        } finally {
            abschliessen(k);
        }
    }

    private static void einlesen(Filmkontext k) throws IOException, Filmfehler {
        Format f = k.e.format();
        if (f == Format.AVI) {
            AviLeser.lesen(k);
        } else {
            AtomLeser.lesen(k);
            if (!k.bildspur && k.ton && (f == Format.MP4 || f == Format.MP4A)) {
                k.e.format(Format.MP4A);
            } else if (k.bildspur && f == Format.MP4A) {
                k.e.format(Format.MP4);
            }
        }
    }

    private static void verwerfen(Ergebnis e) {
        e.wert("pixel_sha256", null);
        e.wert("pixel_bytes", null);
        e.wert("ton_sha256", null);
        e.wert("ton_bytes", null);
    }

    /** Eigenschaften in fester Reihenfolge, die Pruefsummen zuletzt. */
    private static void abschliessen(Filmkontext k) {
        Ergebnis e = k.e;
        Object ps = e.wert("pixel_sha256");
        Object pb = e.wert("pixel_bytes");
        Object ts = e.wert("ton_sha256");
        Object tb = e.wert("ton_bytes");
        verwerfen(e);
        if (e.format() == Format.MP4A) {
            k.alsTon();
        } else {
            k.alsFilm();
        }
        e.wert("pixel_sha256", ps);
        e.wert("pixel_bytes", pb);
        e.wert("ton_sha256", ts);
        e.wert("ton_bytes", tb);
    }

    // ----------------------------------------------------------- Dekodieren

    private static void dekodieren(Filmkontext k, Senke pixel, Senke ton) throws IOException, Filmfehler {
        if (k.bildspur) {
            bilderDekodieren(k, pixel);
        }
        if (k.ton) {
            if (k.tonDarstellung == Abtastwerte.KEINE) {
                k.befund(k.bildspur ? Meldung.TONSPUR_NICHT_DEKODIERT : Meldung.TON_NICHT_DEKODIERT,
                         k.ohneTonDekoder);
            } else if (ton != null) {
                ton.verwerfen();
                long summe = 0;
                for (long[] b : k.tonBloecke) {
                    summe += Abtastwerte.dekodieren(k.q, b[0], b[1], k.tonDarstellung, ton);
                }
                k.e.wert("ton_sha256", ton.sha256());
                k.e.wert("ton_bytes", summe);
            }
        }
    }

    private static void bilderDekodieren(Filmkontext k, Senke pixel) throws IOException, Filmfehler {
        if (k.bildDekoder == Filmkontext.KEIN_DEKODER) {
            k.befund(Meldung.BILDER_NICHT_DEKODIERT, k.ohneBildDekoder);
            return;
        }
        if (k.breite == null || k.hoehe == null || k.breite <= 0 || k.hoehe <= 0) {
            throw new Filmfehler(Meldung.FILM_KOPF, "Bildmasse fehlen");
        }
        if (k.bildDekoder == Filmkontext.JPEG) {
            ImageReader r = Filmbild.jpegLeser();
            if (r == null) {
                k.befund(Meldung.BILDER_NICHT_DEKODIERT, "kein ImageIO-Leser fuer JPEG");
                return;
            }
            Filmbild.Warnungen w = new Filmbild.Warnungen();
            try {
                for (int i = 0; i < k.bilder.size(); i++) {
                    long[] b = k.bilder.get(i);
                    if (b[1] == 0) {
                        continue;
                    }
                    BufferedImage bild;
                    try {
                        bild = Filmbild.jpeg(r, k, b[0], b[1], w);
                    } catch (IOException | RuntimeException x) {
                        String m = x.getMessage();
                        throw new Filmfehler(Meldung.EINZELBILD_FEHLER, "Einzelbild " + (i + 1) + ": "
                                             + x.getClass().getSimpleName() + (m == null ? "" : ": " + m)).bei(b[0]);
                    }
                    if (bild.getWidth() != k.breite || bild.getHeight() != k.hoehe) {
                        throw new Filmfehler(Meldung.EINZELBILD_FEHLER, "Einzelbild " + (i + 1) + " hat "
                                             + bild.getWidth() + " x " + bild.getHeight() + " Pixel, der Kopf nennt "
                                             + k.breite + " x " + k.hoehe).bei(b[0]);
                    }
                }
            } finally {
                r.dispose();
            }
            for (String t : w.texte) {
                k.befund(Meldung.DEKODER_WARNUNG, t);
            }
            return;
        }
        // DIB und raw: Laenge pruefen, erstes Bild in die Pixel-Senke
        if (k.zeile <= 0 && k.bildDekoder == Filmkontext.RAW) {
            k.zeile = k.breite * 3;
        }
        long soll = Filmbild.erwartet(k);
        boolean erstes = true;
        for (int i = 0; i < k.bilder.size(); i++) {
            long[] b = k.bilder.get(i);
            if (b[1] == 0) {
                continue;
            }
            if (b[1] < soll) {
                throw new Filmfehler(Meldung.EINZELBILD_FEHLER, "Einzelbild " + (i + 1) + " hat " + b[1]
                                     + " Byte, erwartet " + soll).bei(b[0]);
            }
            if (erstes && pixel != null) {
                byte[] d = k.q.bytes(b[0], (int) soll);
                pixel.verwerfen();
                long n = Filmbild.rgba(k, d, pixel);
                k.e.wert("pixel_sha256", pixel.sha256());
                k.e.wert("pixel_bytes", n);
            }
            erstes = false;
        }
    }

    // ------------------------------------------------------------ Einzelbild

    /**
     * Entnimmt Einzelbild nr (ab 1): JPEG unveraendert (JFIF), DIB und raw als
     * BMP (BMPF). Ohne Ausnahme: Probleme stehen als Befund im Ergebnis.
     */
    public static Einzelbild einzelbild(Quelle q, String name, int nr) {
        return einzelbild(q, name, Integer.toString(nr));
    }

    /**
     * Wie oben; die Nummer als Text (aus PL/SQL: auch 1.5 oder leer, dann
     * ORDX-0413 mit dem Text, wie er kam).
     */
    public static Einzelbild einzelbild(Quelle q, String name, String nummer) {
        String text = nummer == null ? "NULL" : nummer.trim();
        int nr;
        try {
            nr = Integer.parseInt(text);
        } catch (NumberFormatException x) {
            nr = 0;
        }
        Ergebnis e = new Ergebnis();
        try {
            Erkennung.erkennen(q, name, e);
            Format f = e.format();
            if (f == null) {
                return new Einzelbild(null, e);
            }
            if (f != Format.AVI && f != Format.MOOV && f != Format.MP4 && f != Format.MP4A) {
                e.befund(Meldung.ART_FALSCH, e.art(), f, Art.VIDEO);
                return new Einzelbild(null, e);
            }
            Filmkontext k = new Filmkontext(q, e);
            try {
                einlesen(k);
            } catch (Filmfehler x) {
                e.befund(x.meldung(), x.werte());
                return new Einzelbild(null, e);
            }
            if (!k.bildspur || k.bilder.isEmpty()) {
                e.befund(Meldung.EINZELBILD_NUMMER, text, 0);
                return new Einzelbild(null, e);
            }
            if (nr < 1 || nr > k.bilder.size()) {
                e.befund(Meldung.EINZELBILD_NUMMER, text, k.bilder.size());
                return new Einzelbild(null, e);
            }
            long[] b = k.bilder.get(nr - 1);
            byte[] daten;
            Format bildformat;
            if (k.bildDekoder == Filmkontext.JPEG) {
                daten = k.q.bytes(b[0], (int) b[1]);
                bildformat = Format.JFIF;
            } else if (k.bildDekoder == Filmkontext.DIB || k.bildDekoder == Filmkontext.RAW) {
                if (k.zeile <= 0) {
                    k.zeile = k.breite * 3;
                }
                long soll = Filmbild.erwartet(k);
                if (b[1] < soll) {
                    e.befund(Meldung.EINZELBILD_FEHLER, "Einzelbild " + nr + " hat " + b[1] + " Byte, erwartet " + soll);
                    return new Einzelbild(null, e);
                }
                daten = Filmbild.bmp(k, k.q.bytes(b[0], (int) soll));
                bildformat = Format.BMPF;
            } else {
                e.befund(Meldung.BILDER_NICHT_DEKODIERT, k.ohneBildDekoder);
                return new Einzelbild(null, e);
            }
            Ergebnis bild = new Ergebnis();
            bild.format(bildformat);
            bild.bytes(daten.length);
            bild.wert("film", f.kennung());
            bild.wert("einzelbild", nr);
            bild.wert("einzelbilder", k.bilder.size());
            bild.wert("breite", k.breite);
            bild.wert("hoehe", k.hoehe);
            for (com.dan.ordx.Befund x : e.befunde()) {
                bild.befund(x);
            }
            return new Einzelbild(daten, bild);
        } catch (IOException x) {
            e.befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage());
        } catch (RuntimeException x) {
            e.befund(Meldung.INTERN, x.getClass().getSimpleName() + ": " + x.getMessage());
        }
        return new Einzelbild(null, e);
    }
}
