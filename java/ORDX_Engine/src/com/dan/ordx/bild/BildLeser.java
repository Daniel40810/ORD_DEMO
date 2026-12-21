package com.dan.ordx.bild;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.EOFException;
import java.io.IOException;

/**
 * Einstieg der Bildleser (Stufe 3b): liest ein erkanntes Bild je nach Format.
 *
 * STRUKTUR (Standard): Kopf, Masse, Inhalts- und Kompressionsformat,
 * Einzelbilder, EXIF/XMP/GPS, Blockfolge mit Laengen, Pruefsummen und
 * Endmarken. VOLL: zusaetzlich dekodieren, beim ersten Einzelbild eines
 * verlustfreien Formats mit Pixel-Pruefsumme.
 *
 * Bewusst if statt switch ueber das Format (README Regel 4).
 */
public final class BildLeser {

    private BildLeser() {
    }

    /**
     * Liest das Bild und traegt Eigenschaften und Befunde ins Ergebnis ein.
     * Lesefehler der Quelle (IOException ausser Dateiende) gehen an den Aufrufer.
     *
     * @param senke nimmt in VOLL die Pixel auf; null = keine Pixel-Pruefsumme
     */
    public static void lesen(Quelle q, Ergebnis e, Optionen o, Senke senke) throws IOException {
        Format f = e.format();
        Bildkontext k = new Bildkontext(q, e, o.tiefe() == Optionen.Tiefe.VOLL, senke);
        try {
            if (f == Format.JFIF) {
                JpegLeser.lesen(k);
            } else if (f == Format.PNGF) {
                PngLeser.lesen(k);
            } else if (f == Format.GIFF) {
                GifLeser.lesen(k);
            } else if (f == Format.BMPF) {
                BmpLeser.lesen(k);
            } else if (f == Format.WBMP) {
                WbmpLeser.lesen(k);
            } else if (f == Format.TIFF) {
                TiffLeser.lesen(k);
            } else if (f == Format.PBMF || f == Format.PGMF || f == Format.PPMF || f == Format.PNMF) {
                NetpbmLeser.lesen(k);
            } else if (f == Format.TGAF) {
                TgaLeser.lesen(k);
            } else if (f == Format.RASF) {
                SunLeser.lesen(k);
            }
        } catch (Bildfehler b) {
            k.pixelVerwerfen();
            e.befundBei(b.versatz(), b.meldung(), b.werte());
        } catch (EOFException x) {
            k.pixelVerwerfen();
            e.befundBei(k.n, k.kopfGelesen ? Meldung.DATEN_UNVOLLSTAENDIG : Meldung.KOPF_UNVOLLSTAENDIG,
                        x.getMessage());
        } catch (RuntimeException x) {
            k.pixelVerwerfen();
            if (!k.imDekoder) {
                throw x;
            }
            String m = x.getMessage();
            e.befund(Meldung.DEKODIERFEHLER, x.getClass().getSimpleName() + (m == null ? "" : ": " + m));
        } finally {
            k.abschliessen();
        }
    }
}
