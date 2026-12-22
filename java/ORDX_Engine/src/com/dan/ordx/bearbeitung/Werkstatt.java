package com.dan.ordx.bearbeitung;

import com.dan.ordx.Art;
import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.metadaten.Mitnahme;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.schreiber.Ausgabebild;
import com.dan.ordx.schreiber.BildSchreiber;
import com.dan.ordx.schreiber.Schreiboptionen;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Bildwerkstatt (ab 0.5.0): Ersatz fuer ORDImage.process und processCopy und
 * die Prozeduren von ORD_IMAGE (convert, crop, flip, grayscale, mirror, page,
 * rotate, scale); ab 0.5.1 auch applyWatermark (Text und Bild). Thumbnails
 * sind Befehle (maxScale=80 80, fixedScale=w h). Wirft nie: Fehler stehen als
 * Befund im Ergebnis.
 *
 * Ablauf in fester Reihenfolge, gleich wie die Operatoren im Befehl stehen
 * (Plan Stufe 5, Entscheidung 5): Quelle lesen (page) - cut - Skalierung -
 * rotate - mirror - flip - gamma - contrast - sharpen - transparencyFillColor
 * - Wasserzeichen (nur bei applyWatermark) - Inhaltsformat und quantize -
 * schreiben (fileFormat, compressionFormat,
 * compressionQuality, tiled, scanlineOrder). Das Ergebnis wird zum Schluss
 * mit den Lesern von ORDX analysiert; daher kommen die Attribute fuer
 * ORDImage (format, inhaltsformat, kompression, breite, hoehe, bytes).
 *
 * Metadaten der Quelle (EXIF, IPTC, XMP) gehen ab 0.7.0 mit, soweit das
 * Zielformat sie tragen kann (Plan Stufe 7, Entscheidung 5; Regeln in
 * metadaten.Mitnahme). Mit nometadata und wo das Ziel sie nicht tragen kann,
 * nennt der Hinweis ORDX-0611, was fehlt. Bis 0.6.0 gingen sie nie mit.
 */
public final class Werkstatt {

    private Werkstatt() {
    }

    /**
     * Liest das erste Einzelbild als Raster (ab 0.6.0, fuer die Merkmale): dieselben
     * Leser, Grenzen und Fehler wie beim Bearbeiten.
     */
    public static Rasterbild lesen(Quelle q, String name) throws Bearbeitungsfehler {
        return Rasterleser.lesen(q, name, 0);
    }

    /**
     * @param q      Quelle (ein Bild in einem Format, das ORDX liest)
     * @param name   Dateiname fuer die Endungspruefung oder null
     * @param befehl Befehl der Process-Sprache (null oder leer: unveraendert neu schreiben)
     */
    public static Werkstueck bearbeiten(Quelle q, String name, String befehl) {
        long t0 = System.nanoTime();
        Befehl b = null;
        try {
            b = Befehl.lesen(befehl);
            Rasterbild r = Rasterleser.lesen(q, name, b.seite());
            return bearbeiten(r, b, t0, null, mitnahme(q, r));
        } catch (Bearbeitungsfehler f) {
            return fehler(f.befund(), b);
        } catch (OutOfMemoryError f) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"), b);
        } catch (IOException | RuntimeException f) {
            String m = f.getMessage();
            return fehler(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (m == null ? "" : ": " + m)), b);
        }
    }

    /**
     * Text-Wasserzeichen (applyWatermark mit added_text, ab 0.5.1).
     *
     * @param eigenschaften Eintraege der ORD_STR_LIST ("name=wert"), je einer pro Zeile; null fuer keine
     */
    public static Werkstueck wasserzeichenText(Quelle q, String name, String text, String eigenschaften) {
        long t0 = System.nanoTime();
        try {
            Wasserzeichen w = Wasserzeichen.text(text, eigenschaften);
            Rasterbild r = Rasterleser.lesen(q, name, 0);
            return bearbeiten(r, Befehl.lesen(null), t0, w, mitnahme(q, r));
        } catch (Bearbeitungsfehler f) {
            return fehler(f.befund(), null);
        } catch (OutOfMemoryError f) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"), null);
        } catch (IOException | RuntimeException f) {
            String m = f.getMessage();
            return fehler(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (m == null ? "" : ": " + m)),
                    null);
        }
    }

    /**
     * Bild-Wasserzeichen (applyWatermark mit added_image, ab 0.5.1): das erste
     * Einzelbild von bild, mit seinem Alphakanal.
     */
    public static Werkstueck wasserzeichenBild(Quelle q, String name, Quelle bild, String bildName,
                                               String eigenschaften) {
        long t0 = System.nanoTime();
        try {
            Rasterbild zeichen;
            try {
                zeichen = Rasterleser.lesen(bild, bildName, 0);
            } catch (Bearbeitungsfehler f) {
                Befund b = f.befund();
                throw new Bearbeitungsfehler(Befund.mitText(b.meldung(), "Wasserzeichenbild: " + b.text()));
            }
            Wasserzeichen w = Wasserzeichen.bild(zeichen, eigenschaften);
            Rasterbild r = Rasterleser.lesen(q, name, 0);
            return bearbeiten(r, Befehl.lesen(null), t0, w, mitnahme(q, r));
        } catch (Bearbeitungsfehler f) {
            return fehler(f.befund(), null);
        } catch (OutOfMemoryError f) {
            return fehler(new Befund(Meldung.ZU_GROSS, "Speicher der Java-Sitzung reicht nicht"), null);
        } catch (IOException | RuntimeException f) {
            String m = f.getMessage();
            return fehler(new Befund(Meldung.INTERN, f.getClass().getSimpleName() + (m == null ? "" : ": " + m)),
                    null);
        }
    }

    /** Prueft einen Befehl ohne Bild: Ergebnis mit befehl (kanonisch) oder dem Befund. */
    public static Ergebnis pruefen(String befehl) {
        Ergebnis e = new Ergebnis();
        try {
            Befehl b = Befehl.lesen(befehl);
            e.wert("befehl", b.kanonisch());
            if (b.zielformat() != null) {
                e.wert("zielformat", b.zielformat().name());
            }
        } catch (Bearbeitungsfehler f) {
            e.befund(f.befund());
        }
        return e;
    }

    private static Werkstueck fehler(Befund b, Befehl befehl) {
        Ergebnis e = new Ergebnis();
        if (befehl != null) {
            e.wert("befehl", befehl.kanonisch());
        }
        e.befund(b);
        return new Werkstueck(null, e);
    }

    /** Metadaten der Quelle zum Mitnehmen; null, wenn keine (oder nicht lesbar - dann gehen sie eben nicht mit). */
    private static Mitnahme mitnahme(Quelle q, Rasterbild r) {
        try {
            return Mitnahme.lesen(q, r.format);
        } catch (IOException | RuntimeException e) {
            return null;
        }
    }

    static Werkstueck bearbeiten(Rasterbild r, Befehl b, long t0, Wasserzeichen wz, Mitnahme mit)
            throws Bearbeitungsfehler, IOException {
        List<Befund> hinweise = new ArrayList<Befund>();
        Format quellformat = r.format;
        Format ziel = b.zielformat() != null ? b.zielformat() : quellformat;
        String quellInhalt = r.inhalt;
        String quellKompression = r.kompression;

        if (b.cut != null) {
            r = Bildoperationen.ausschnitt(r, b.cut[0], b.cut[1], b.cut[2], b.cut[3]);
        }
        if (b.skaliert()) {
            r = Bildoperationen.skalieren(r, b);
        }
        if (b.mitRotate) {
            r = Bildoperationen.drehen(r, b.rotate);
        }
        if (b.mirror) {
            r = Bildoperationen.spiegeln(r);
        }
        if (b.flip) {
            r = Bildoperationen.kippen(r);
        }
        if (b.gamma != null) {
            r = Bildoperationen.gamma(r, b.gamma);
        }
        if (b.contrastProzent != null || b.contrastGrenzen != null) {
            r = Bildoperationen.kontrast(r, b.contrastProzent, b.contrastGrenzen);
        }
        if (b.sharpenKern >= 0) {
            r = Bildoperationen.schaerfen(r, b.sharpenKern, b.sharpenVerstaerkung);
        }
        if (b.fuellfarbe >= 0) {
            r = Bildoperationen.fuellen(r, b.fuellfarbe);
        }
        if (wz != null) {
            r = wz.auftragen(r);
            hinweise.addAll(wz.hinweise());
        }

        // Inhaltsformat
        Inhaltsziel z;
        if (b.contentFormat != null) {
            z = b.contentFormat;
            if (!z.erlaubt(ziel)) {
                Inhaltsziel e = z.ersatz(ziel);
                if (e == null) {
                    throw new Bearbeitungsfehler(Meldung.ZIEL_NICHT_UNTERSTUETZT, "contentFormat=" + z.kennung()
                            + " in fileFormat=" + ziel.name());
                }
                hinweise.add(new Befund(Meldung.INHALT_ANGEPASST, z.kennung(), e.kennung()));
                z = e;
            }
            if (b.contentFormat.grau && b.contentFormat.art != Ausgabebild.MONO) {
                // Grau bleibt grau, auch wenn das Ziel es als RGB oder Palette schreibt
                r = Bildoperationen.grau(r);
            }
        } else {
            Inhaltsziel quelle = Inhaltsziel.ausKennung(quellInhalt);
            if (b.fuellfarbe >= 0 && quelle != null) {
                quelle = quelle.ohneAlpha();
            }
            boolean alpha = r.hatAlpha();
            z = Inhaltsziel.vorgabe(ziel, quelle, quelle == null && r.istGrau(), alpha);
        }
        if (r.hatAlpha() && !z.mitAlpha()) {
            hinweise.add(new Befund(Meldung.TRANSPARENZ_REDUZIERT, ziel.name() + " mit " + z.kennung()
                    + " hat keinen Alphakanal, die Transparenz ist verworfen"));
        } else if (z.transparenz == Inhaltsziel.FARBE && r.hatTeiltransparenz()) {
            hinweise.add(new Befund(Meldung.TRANSPARENZ_REDUZIERT,
                    "Teiltransparenz auf eine transparente Farbe reduziert (" + z.kennung() + ")"));
        }

        // Kompression und Schreibangaben
        String k = kompression(b, ziel, quellformat, quellKompression, z);
        if (b.qualitaet >= 0 && !k.startsWith("JPEG")) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "compressionQuality gilt nur fuer JPEG ("
                    + ziel.name() + " mit " + k + ")");
        }
        if (b.tiled && ziel != Format.TIFF) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "tiled gilt nur fuer TIFF, nicht fuer "
                    + ziel.name());
        }
        if (b.scanlineOrder != null && ziel != Format.BMPF) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "scanlineOrder gilt bei ORDX nur fuer BMPF");
        }
        if ("NORMAL".equals(b.scanlineOrder) && k.equals("BMPRLE")) {
            throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                    "BMP mit BMPRLE steht immer von unten nach oben (scanlineOrder=normal geht nicht)");
        }
        Schreiboptionen o = new Schreiboptionen();
        o.kompression = k;
        o.qualitaet = b.jpegQualitaet();
        o.kacheln = b.tiled;
        o.vonOben = "NORMAL".equals(b.scanlineOrder);

        Ausgabebild a = Farbreduktion.umwandeln(r, z, b);
        byte[] d = BildSchreiber.schreiben(a, ziel, o);
        if (mit != null) {
            if (b.nometadata) {
                hinweise.add(new Befund(Meldung.METADATEN_NICHT_UEBERNOMMEN, mit.arten() + ": nometadata"));
            } else {
                List<String> nicht = new ArrayList<String>();
                d = mit.einbetten(d, ziel, r.breite, r.hoehe, nicht);
                for (String x : nicht) {
                    hinweise.add(new Befund(Meldung.METADATEN_NICHT_UEBERNOMMEN, x));
                }
            }
        }

        // mit der Endung des Formats: WBMP hat keine Signatur, ORDX erkennt es an der Endung
        Ergebnis e = Ordx.analysieren(new ByteQuelle(d), "ergebnis." + ziel.endungen().get(0),
                Optionen.standard().art(Art.BILD));
        if (e.status() == Stufe.FEHLER) {
            Befund f = e.ersterFehler();
            throw new Bearbeitungsfehler(Meldung.INTERN, "das geschriebene " + ziel.name()
                    + " liest ORDX nicht: " + f.code() + " " + f.text());
        }
        if (wz == null) {
            e.wert("befehl", b.kanonisch());
        } else {
            e.wert("wasserzeichen", (wz.istText ? "TEXT " : "BILD ") + wz.kanonisch());
            if (wz.istText) {
                e.wert("schrift", wz.schrift());
            }
            e.wert("logging", wz.logging());
        }
        if (r.einzelbilder > 1) {
            hinweise.add(new Befund(Meldung.NICHT_ERSTES_EINZELBILD, r.einzelbilder, r.seite));
        }
        for (Befund h : hinweise) {
            e.befund(h);
        }
        e.wert("dauer_ms", (System.nanoTime() - t0) / 1000000L);
        return new Werkstueck(d, e);
    }

    /**
     * Kompressionsformat: das verlangte (muss zum Format passen), sonst das
     * der Quelle, wenn das Format bleibt und es passt (wie Oracle), sonst die
     * Vorgabe des Formats. BMPRLE braucht eine Palette mit 4 oder 8 Bit,
     * LZWHDIFF Proben mit 8 Bit.
     */
    private static String kompression(Befehl b, Format ziel, Format quelle, String quellKompression, Inhaltsziel z)
            throws Bearbeitungsfehler {
        boolean rleGeht = z.art == Ausgabebild.LUT && (z.bits == 4 || z.bits == 8);
        boolean praediktorGeht = z.art != Ausgabebild.MONO && !(z.art == Ausgabebild.LUT && z.bits < 8);
        String k = b.compressionFormat;
        if (k != null) {
            if (!BildSchreiber.passt(ziel, k)) {
                StringBuilder m = new StringBuilder();
                for (String x : BildSchreiber.kompressionen(ziel)) {
                    m.append(m.length() > 0 ? ", " : "").append(x);
                }
                throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH, "compressionFormat=" + k
                        + " gibt es bei " + ziel.name() + " nicht (moeglich: " + m + ")");
            }
            if (k.equals("BMPRLE") && !rleGeht) {
                throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                        "BMPRLE braucht eine Palette mit 4 oder 8 Bit, das Ergebnis ist " + z.kennung());
            }
            if (k.equals("LZWHDIFF") && !praediktorGeht) {
                throw new Bearbeitungsfehler(Meldung.OPERATOREN_WIDERSPRUCH,
                        "LZWHDIFF braucht 8 Bit je Probe, das Ergebnis ist " + z.kennung());
            }
            return k;
        }
        if (ziel == quelle && quellKompression != null && BildSchreiber.passt(ziel, quellKompression)) {
            if (quellKompression.equals("BMPRLE") && !rleGeht) {
                return "NONE";
            }
            if (quellKompression.equals("LZWHDIFF") && !praediktorGeht) {
                return "LZW";
            }
            return quellKompression;
        }
        return BildSchreiber.kompressionen(ziel)[0];
    }
}
