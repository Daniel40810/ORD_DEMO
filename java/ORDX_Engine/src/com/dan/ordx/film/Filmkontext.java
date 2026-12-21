package com.dan.ordx.film;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.Runden;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Gemeinsamer Zustand beim Lesen eines Films: Quelle, Ergebnis und das, was
 * die Leser (AviLeser, AtomLeser) finden - Masse, Bildrate, Lage jedes
 * Einzelbilds, Tonspur, Metadaten. FilmLeser macht daraus die Eigenschaften,
 * dekodiert in VOLL und entnimmt Einzelbilder.
 *
 * Rechenregeln (Stufe 3c, ganzzahlig, "halb auf" gerundet):
 * dauer_ms = Dauer (Bruch) auf ms; dauer_s = ORDVideo.videoDuration;
 * bildrate = rate/scale gerundet (ORDVideo.frameRate), genau als Bruch;
 * bitrate = Byte aller Bild- und Tonbloecke * 8 / Dauer;
 * farben = Palettengroesse oder 2^Farbtiefe (hoechstens 2^24);
 * aufloesung = dpi aus der Bildbeschreibung, sonst keine Angabe.
 */
final class Filmkontext {

    /** Bildkodierungen, die ORDX dekodiert. */
    static final int KEIN_DEKODER = 0;
    static final int JPEG = 1;
    static final int DIB = 2;
    static final int RAW = 3;

    final Quelle q;
    final long n;
    final Ergebnis e;

    boolean kopfGelesen;

    // Bild
    boolean bildspur;
    String kompression;
    Integer breite;
    Integer hoehe;
    Integer farbtiefe;
    Long farben;
    Integer aufloesung;
    long rate;
    long scale;
    /** Dauer als Bruch dauerZaehler/dauerNenner Sekunden. */
    long dauerZaehler;
    long dauerNenner;
    /** Lage der Einzelbilder: {Position, Laenge}. */
    final List<long[]> bilder = new ArrayList<long[]>();
    long nutzBytes;
    int bildDekoder;
    String ohneBildDekoder;
    /** DIB: Bit je Pixel, Zeilen von unten, Palette (BGRA je Eintrag) und Zeilenlaenge. */
    int dibBits;
    boolean dibVonUnten = true;
    byte[] palette;
    int zeile;

    // Ton
    boolean ton;
    String tonKodierung;
    String tonKompression;
    Long tonRate;
    Integer tonKanaele;
    Integer tonBits;
    Long tonWerte;
    int tonDarstellung;
    String ohneTonDekoder;
    /** Lage der Tondaten: {Position, Laenge} je Block. */
    final List<long[]> tonBloecke = new ArrayList<long[]>();

    // Metadaten
    String metadaten;
    String zeichensatz;
    boolean gps;

    Filmkontext(Quelle q, Ergebnis e) throws IOException {
        this.q = q;
        this.n = q.laenge();
        this.e = e;
    }

    Leser leser() throws IOException {
        return new Leser(q);
    }

    void befund(Meldung m, Object... werte) {
        e.befund(m, werte);
    }

    /** Befund an einer Stelle (ab 0.4.1; die Stelle sieht nur der Beobachter). */
    void befundBei(long stelle, Meldung m, Object... werte) {
        e.befundBei(stelle, m, werte);
    }

    /** Wird der Aufbau beobachtet (ab 0.4.1)? */
    boolean beobachtet() {
        return e.beobachtet();
    }

    /** Ein Block fuer den Beobachter (siehe com.dan.ordx.Beobachter). */
    void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        e.block(ebene, kennung, versatz, laenge, kopf, text);
    }

    /** Vier Byte an Stelle p sind eine lesbare Kennung (FourCC)? */
    boolean kennung(long p) throws IOException {
        if (p < 0 || p + 4 > n) {
            return false;
        }
        byte[] b = q.bytes(p, 4);
        for (byte x : b) {
            int c = x & 0xFF;
            if (c < 0x20 || c > 0x7E) {
                return false;
            }
        }
        return true;
    }

    /** 2^Bit, hoechstens 2^24. */
    static long farbenAus(int bits) {
        return 1L << Math.max(0, Math.min(bits, 24));
    }

    /** Eigenschaften als Film (Schluessel wie im Manifest). */
    void alsFilm() {
        e.wert("kompression", kompression);
        e.wert("breite", breite);
        e.wert("hoehe", hoehe);
        e.wert("farbtiefe", farbtiefe);
        e.wert("farben", farben);
        e.wert("aufloesung", aufloesung);
        if (rate > 0 && scale > 0) {
            e.wert("bildrate", Runden.halbAuf(rate, scale));
            e.wert("bildrate_genau", Runden.bruch(rate, scale));
        }
        if (kopfGelesen) {
            e.wert("einzelbilder", bilder.size());
        }
        dauer();
        if (dauerZaehler > 0 && dauerNenner > 0) {
            e.wert("bitrate", Runden.halbAuf(nutzBytes * 8 * dauerNenner, dauerZaehler));
        }
        if (kopfGelesen) {
            e.wert("ton", ton);
        }
        if (ton) {
            e.wert("ton_kodierung", tonKodierung);
            e.wert("ton_kompression", tonKompression);
            e.wert("ton_abtastrate", tonRate);
            e.wert("ton_kanaele", tonKanaele);
            e.wert("ton_bits", tonBits);
        }
        e.wert("metadaten", metadaten);
        e.wert("zeichensatz", zeichensatz);
        if (kopfGelesen) {
            e.wert("gps", gps);
        }
    }

    /** Eigenschaften als Klang (MP4 ohne Bildspur, Format MP4A). */
    void alsTon() {
        e.wert("kodierung", tonKodierung);
        e.wert("kompression", tonKompression);
        e.wert("kanaele", tonKanaele);
        e.wert("abtastrate", tonRate);
        e.wert("bits", tonBits);
        e.wert("einzelwerte", tonWerte);
        dauer();
        e.wert("metadaten", metadaten);
        e.wert("zeichensatz", zeichensatz);
    }

    private void dauer() {
        if (dauerZaehler >= 0 && dauerNenner > 0 && kopfGelesen) {
            long ms = Runden.halbAuf(dauerZaehler * 1000, dauerNenner);
            e.wert("dauer_ms", ms);
            e.wert("dauer_s", Runden.halbAuf(ms, 1000));
        }
    }
}
