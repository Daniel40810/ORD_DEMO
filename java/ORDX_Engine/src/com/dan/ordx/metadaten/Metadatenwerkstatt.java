package com.dan.ordx.metadaten;

import com.dan.ordx.Art;
import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * Metadaten von Bildern (ab 0.7.0): Ersatz fuer getMetadata (lesen) und
 * putMetadata (xmpSchreiben) von ORDImage und ORD_IMAGE. Wirft nie: Fehler
 * stehen als Befund im Ergebnis.
 *
 * Lesen liefert die Dokumente nach Oracles Schemata exif, iptc und xmp in
 * der Reihenfolge XMP, EXIF, IPTC (Oracle: ORDIMAGE, XMP, EXIF, IPTC-IIM;
 * ordImageAttributes setzt die Datenbank davor, sie kennt die Eigenschaften
 * schon). Ein Dokument gibt es nur, wenn die Datei die Art enthaelt und
 * mindestens ein Feld des Schemas darin vorkommt.
 */
public final class Metadatenwerkstatt {

    /** Ergebnis des Lesens: die Dokumente einzeln und zusammen. */
    public static final class Lesung {
        public final Ergebnis ergebnis;
        public final String xmp;
        public final String exif;
        public final String iptc;

        Lesung(Ergebnis ergebnis, String xmp, String exif, String iptc) {
            this.ergebnis = ergebnis;
            this.xmp = xmp;
            this.exif = exif;
            this.iptc = iptc;
        }

        /** Alle Dokumente in einem Element metadaten (ohne Namensraum), je mit seinem eigenen. */
        public String xml() {
            StringBuilder sb = new StringBuilder("<metadaten>\n");
            for (String d : new String[] {xmp, exif, iptc}) {
                if (d != null) {
                    sb.append(d);
                }
            }
            return sb.append("</metadaten>\n").toString();
        }

        public int anzahl() {
            return (xmp != null ? 1 : 0) + (exif != null ? 1 : 0) + (iptc != null ? 1 : 0);
        }
    }

    private Metadatenwerkstatt() {
    }

    /** Normalisiert den Metadatentyp; null = gibt es nicht. IPTC-IIM und IPTC sind dasselbe. */
    public static String typ(String t) {
        String u = t == null ? "ALL" : t.trim().toUpperCase(Locale.ROOT);
        if (u.isEmpty()) {
            return "ALL";
        }
        if (u.equals("IPTC-IIM")) {
            return "IPTC";
        }
        if (u.equals("ALL") || u.equals("ORDIMAGE") || u.equals("EXIF") || u.equals("IPTC") || u.equals("XMP")) {
            return u;
        }
        return null;
    }

    /**
     * @param q    Bild
     * @param name Dateiname oder null
     * @param typ  ALL, ORDIMAGE, EXIF, IPTC (auch IPTC-IIM) oder XMP; null = ALL
     */
    public static Lesung lesen(Quelle q, String name, String typ) {
        Ergebnis e = new Ergebnis();
        String t = typ(typ);
        if (t == null) {
            e.befund(Meldung.METADATENTYP_UNBEKANNT, typ);
            return new Lesung(e, null, null, null);
        }
        e.wert("metadatentyp", t);
        String xmp = null;
        String exif = null;
        String iptc = null;
        try {
            Erkennung.erkennen(q, name, e);
            Format f = e.format();
            if (f == null || f.art() != Art.BILD || t.equals("ORDIMAGE")) {
                return new Lesung(e, null, null, null);
            }
            Fundstellen.Roh r = Fundstellen.lesen(q, f);
            List<String> hinweise = new ArrayList<String>();
            List<String> fehler = new ArrayList<String>(r.fehler);
            if (r.xmp != null && (t.equals("ALL") || t.equals("XMP"))) {
                try {
                    xmp = Xmp.dokument(r.xmp);
                } catch (Metadatenfehler x) {
                    fehler.add(x.getMessage());
                }
            }
            if (r.exif0 != null && (t.equals("ALL") || t.equals("EXIF"))) {
                exif = ExifDokument.dokument(r.exif, r.exif0, hinweise, fehler);
            }
            if (r.iim != null && (t.equals("ALL") || t.equals("IPTC"))) {
                try {
                    iptc = Iptc.dokument(Iptc.saetze(r.iim), hinweise);
                } catch (Metadatenfehler x) {
                    fehler.add("IPTC: " + x.getMessage());
                }
            }
            if (!r.leer()) {
                e.wert("metadaten", r.arten());
            }
            for (String x : fehler) {
                e.befund(Meldung.METADATEN_FEHLER, x);
            }
            for (String x : hinweise) {
                e.befund(Meldung.METADATUM_AUSGELASSEN, x);
            }
        } catch (IOException x) {
            e.befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage());
        } catch (RuntimeException x) {
            e.befund(Meldung.INTERN, x.getClass().getSimpleName() + (x.getMessage() == null ? "" : ": "
                                                                       + x.getMessage()));
        }
        Lesung l = new Lesung(e, xmp, exif, iptc);
        e.wert("dokumente", l.anzahl());
        return l;
    }

    /**
     * Schreibt XMP in ein Bild (putMetadata, nur XMP wie bei Oracle): JPEG,
     * TIFF, PNG und GIF; vorhandenes XMP wird ersetzt, alles andere bleibt.
     * Das Werkstueck traegt die neue Datei und ihre Analyse (dazu xmp_bytes und
     * kodierung) oder einen Befund mit Status FEHLER und keine Daten.
     *
     * @param xmpDokument ein Dokument xmpMetadata nach Oracles Schema xmp
     * @param kodierung   UTF-8 (Vorgabe), UTF-16 (= UTF-16BE), UTF-16BE oder UTF-16LE; PNG und GIF nur UTF-8
     */
    public static Werkstueck xmpSchreiben(Quelle q, String name, String xmpDokument, String kodierung) {
        Ergebnis e0 = new Ergebnis();
        try {
            String rdf;
            try {
                rdf = Xmp.rdfAusDokument(xmpDokument == null ? "" : xmpDokument);
            } catch (Metadatenfehler f) {
                return fehler(new Befund(Meldung.XMP_UNGUELTIG, f.getMessage()));
            }
            Charset cs = Xmp.kodierung(kodierung);
            if (cs == null) {
                return fehler(new Befund(Meldung.KODIERUNG_UNGUELTIG, kodierung,
                                         "nur UTF-8, UTF-16, UTF-16BE oder UTF-16LE"));
            }
            Erkennung.erkennen(q, name, e0);
            Format f = e0.format();
            if (f == null) {
                return new Werkstueck(null, e0);
            }
            if (f != Format.JFIF && f != Format.TIFF && f != Format.PNGF && f != Format.GIFF) {
                return fehler(new Befund(Meldung.XMP_NICHT_SCHREIBBAR, f.name()));
            }
            if ((f == Format.PNGF || f == Format.GIFF) && cs != StandardCharsets.UTF_8) {
                return fehler(new Befund(Meldung.KODIERUNG_UNGUELTIG, kodierung, f.name() + " traegt XMP nur in UTF-8"));
            }
            byte[] paket = Xmp.paket(rdf, cs);
            if (f == Format.JFIF && paket.length > Xmp.JPEG_GRENZE) {
                return fehler(new Befund(Meldung.XMP_ZU_GROSS, "JFIF", paket.length, Xmp.JPEG_GRENZE));
            }
            long n = q.laenge();
            if (n > Integer.MAX_VALUE - (1 << 20)) {
                return fehler(new Befund(Meldung.ZU_GROSS, n + " Byte"));
            }
            byte[] d = q.bytes(0, (int) n);
            byte[] neu;
            try {
                if (f == Format.JFIF) {
                    neu = Einbetten.jpeg(d, null, null, paket, true);
                } else if (f == Format.PNGF) {
                    neu = Einbetten.png(d, null, paket, true);
                } else if (f == Format.GIFF) {
                    neu = Einbetten.gif(d, paket, true);
                } else {
                    java.util.List<IfdSchreiber.Eintrag> l = new ArrayList<IfdSchreiber.Eintrag>();
                    l.add(IfdSchreiber.Eintrag.wert(TiffStruktur.XMP, 7, paket.length, paket));
                    neu = Einbetten.tiff(d, l);
                }
            } catch (Metadatenfehler x) {
                return fehler(new Befund(Meldung.STRUKTUR_FEHLER, x.getMessage()));
            }
            Ergebnis e = Ordx.analysieren(new ByteQuelle(neu), name, Optionen.standard().art(Art.BILD));
            if (e.status() == Stufe.FEHLER) {
                Befund b = e.ersterFehler();
                return fehler(new Befund(Meldung.INTERN, "das geschriebene " + f.name() + " liest ORDX nicht: "
                                                         + b.code() + " " + b.text()));
            }
            e.wert("xmp_bytes", paket.length);
            e.wert("kodierung", cs.name());
            return new Werkstueck(neu, e);
        } catch (IOException x) {
            return fehler(new Befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage()));
        } catch (OutOfMemoryError x) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"));
        } catch (RuntimeException x) {
            return fehler(new Befund(Meldung.INTERN, x.getClass().getSimpleName()
                                                     + (x.getMessage() == null ? "" : ": " + x.getMessage())));
        }
    }

    private static Werkstueck fehler(Befund b) {
        Ergebnis e = new Ergebnis();
        e.befund(b);
        return new Werkstueck(null, e);
    }
}
