package com.dan.ordx.bild;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.EOFException;
import java.io.IOException;

/**
 * Gemeinsamer Zustand beim Lesen eines Bildes: Quelle, Ergebnis, Pruefumfang
 * und die gefundenen Eigenschaften. Die Leser setzen die Eigenschaften hier;
 * abschliessen() schreibt sie in fester Reihenfolge ins Ergebnis - auch nach
 * einem Abbruch, damit ORD_Studio zeigen kann, wie weit das Lesen kam.
 */
final class Bildkontext {

    /** Bis zu dieser Pixelzahl wird in VOLL dekodiert (64 Megapixel). */
    static final long MAX_PIXEL = 64L * 1024 * 1024;

    final Quelle q;
    final long n;
    final Ergebnis e;
    final Format format;
    final boolean voll;
    private final Senke senke;

    /** true, sobald Kopf und Masse gelesen sind (fuer die Art des Befunds bei Dateiende). */
    boolean kopfGelesen;
    /** true waehrend des Dekodierens (Laufzeitfehler sind dann Dekodierfehler). */
    boolean imDekoder;

    private Integer breite;
    private Integer hoehe;
    private String inhalt;
    private String kompression;
    private Integer einzelbilder;
    private boolean exif;
    private boolean xmp;
    private boolean gps;

    private boolean pixelLaeuft;
    private long pixelBytes;

    Bildkontext(Quelle q, Ergebnis e, boolean voll, Senke senke) throws IOException {
        this.q = q;
        this.n = q.laenge();
        this.e = e;
        this.format = e.format();
        this.voll = voll;
        this.senke = senke;
    }

    Leser leser() throws IOException {
        return new Leser(q);
    }

    /** Genau len Byte ab pos; wirft EOFException, wenn der Inhalt vorher endet. */
    byte[] bytes(long pos, int len) throws IOException {
        if (pos < 0 || pos + len > n) {
            throw new EOFException("Inhalt endet bei Byte " + n + ", gebraucht bis " + (pos + len));
        }
        byte[] b = q.bytes(pos, len);
        if (b.length < len) {
            throw new EOFException("Inhalt endet bei Byte " + (pos + b.length));
        }
        return b;
    }

    // ------------------------------------------------------- Eigenschaften

    /** Setzt Breite und Hoehe; 0 oder unplausibel grosse Masse brechen ab. */
    void masse(long w, long h) throws Bildfehler {
        if (w <= 0 || h <= 0 || w > Integer.MAX_VALUE || h > Integer.MAX_VALUE) {
            throw new Bildfehler(Meldung.MASSE_UNPLAUSIBEL, w + " x " + h + " Pixel");
        }
        breite = (int) w;
        hoehe = (int) h;
        kopfGelesen = true;
    }

    int breite() {
        return breite == null ? 0 : breite;
    }

    int hoehe() {
        return hoehe == null ? 0 : hoehe;
    }

    void inhalt(String s) {
        inhalt = s;
    }

    void kompression(String s) {
        kompression = s;
    }

    void einzelbilder(int anzahl) {
        einzelbilder = anzahl;
    }

    void exif(boolean b) {
        exif |= b;
    }

    void xmp(boolean b) {
        xmp |= b;
    }

    void gps(boolean b) {
        gps |= b;
    }

    void befund(Meldung m, Object... werte) {
        e.befund(m, werte);
    }

    /** Befund an einer Stelle (ab 0.4.1; die Stelle sieht nur der Beobachter). */
    void befundBei(long stelle, Meldung m, Object... werte) {
        e.befundBei(stelle, m, werte);
    }

    /** Daten hinter dem Ende: Hinweis, wenn es welche gibt; mit Block fuer den Beobachter. */
    void restPruefen(long ende) {
        if (ende < n) {
            if (e.beobachtet()) {
                e.block(0, "Rest", ende, n - ende, 0, "Daten nach dem Ende des Bildes");
            }
            e.befundBei(ende, Meldung.DATEN_NACH_ENDE, n - ende);
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Wird der Aufbau beobachtet (ab 0.4.1)? Nur dann lohnen Blocktexte. */
    boolean beobachtet() {
        return e.beobachtet();
    }

    /** Ein Block fuer den Beobachter (siehe com.dan.ordx.Beobachter). */
    void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        e.block(ebene, kennung, versatz, laenge, kopf, text);
    }

    /** Darf dekodiert werden? Sonst Warnung (zu gross). */
    boolean dekodierbar() {
        if ((long) breite() * hoehe() > MAX_PIXEL) {
            e.befund(Meldung.NICHT_DEKODIERT, "zu gross (" + breite() + " x " + hoehe() + " Pixel)");
            return false;
        }
        return true;
    }

    // ---------------------------------------------------------------- Pixel

    /**
     * Pixel gewuenscht: VOLL, mit Senke, verlustfreies Format - oder (ab 0.5.0)
     * eine Senke der Bildwerkstatt, die auch JPEG-Pixel nimmt.
     */
    boolean pixelGewuenscht() {
        return voll && senke != null && (format != Format.JFIF || senke.auchVerlustbehaftet());
    }

    /** Seite, deren Pixel in die Senke gehen (ab 0.5.0, TIFF); 0 = erste. */
    int seite() {
        return senke == null ? 0 : senke.seite();
    }

    void pixelBeginn() throws IOException {
        if (pixelGewuenscht()) {
            senke.verwerfen();
            pixelLaeuft = true;
            pixelBytes = 0;
        }
    }

    /** Eine Zeile RGBA (len = 4 * Breite). */
    void pixelZeile(byte[] rgba, int len) throws IOException {
        if (pixelLaeuft) {
            senke.schreiben(rgba, 0, len);
            pixelBytes += len;
        }
    }

    /** Erstes Einzelbild vollstaendig: Pruefsumme eintragen. */
    void pixelEnde() throws IOException {
        if (pixelLaeuft) {
            pixelLaeuft = false;
            e.wert("pixel_sha256", senke.sha256());
            e.wert("pixel_bytes", pixelBytes);
        }
    }

    void pixelVerwerfen() {
        if (senke != null && (pixelLaeuft || pixelBytes > 0)) {
            pixelLaeuft = false;
            pixelBytes = 0;
            e.wert("pixel_sha256", null);
            e.wert("pixel_bytes", null);
            try {
                senke.verwerfen();
            } catch (IOException ex) {
                // nichts mehr zu retten; die Pruefsumme fehlt ohnehin
            }
        }
    }

    /** Schreibt die Eigenschaften in fester Reihenfolge (Schluessel wie im Manifest). */
    void abschliessen() {
        Object ps = e.wert("pixel_sha256");
        Object pb = e.wert("pixel_bytes");
        e.wert("pixel_sha256", null);
        e.wert("pixel_bytes", null);
        e.wert("breite", breite);
        e.wert("hoehe", hoehe);
        e.wert("inhaltsformat", inhalt);
        e.wert("kompression", kompression);
        e.wert("einzelbilder", einzelbilder);
        e.wert("exif", exif);
        e.wert("xmp", xmp);
        e.wert("gps", gps);
        e.wert("pixel_sha256", ps);
        e.wert("pixel_bytes", pb);
    }
}
