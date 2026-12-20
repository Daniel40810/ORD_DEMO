package com.dan.orddemo.generator;

/**
 * Sollwerte eines Films fuer das Manifest (Archiv und Pruef-Filme), mit den
 * Rechenregeln von ORDX (Nachtrag 3c, doc/pruefung/stufe3c.md):
 *
 * dauer_ms   Dauer exakt als Bruch zaehler/nenner Sekunden, auf ms gerundet
 *            (AVI: Bilder * dwScale / dwRate, QuickTime/MP4: mvhd)
 * dauer_s    kaufmaennisch gerundet (ORDVideo.videoDuration)
 * bildrate   dwRate/dwScale gerundet (ORDVideo.frameRate), genau als
 *            gekuerzter Bruch in bildrate_genau ("12", "30000/1001")
 * bitrate    Bild- und Tondaten ohne Blockkoepfe * 8 / Dauer, gerundet
 * farben     Palettengroesse, sonst 2^Farbtiefe (hoechstens 2^24)
 * aufloesung dpi aus der Bildbeschreibung, null ohne Angabe
 *
 * Gerundet wird ganzzahlig "halb auf" - so rechnet auch die Engine.
 */
final class Filmsoll {

    String mime;
    String format;
    String kompression;
    int breite;
    int hoehe;
    int farbtiefe;
    int palette;
    Integer aufloesung;
    long rate;
    long scale;
    int einzelbilder;
    long dauerZaehler;
    long dauerNenner;
    long nutzBytes;
    boolean ton;
    String tonKodierung;
    String tonKompression;
    int tonRate;
    int tonKanaele;
    int tonBits;
    String metadaten;
    String zeichensatz;
    boolean gps;
    String pixelSha256;
    String tonSha256;

    static long halbAuf(long zaehler, long nenner) {
        return (2 * zaehler + nenner) / (2 * nenner);
    }

    static long ggt(long a, long b) {
        return b == 0 ? a : ggt(b, a % b);
    }

    long dauerMs() {
        return halbAuf(dauerZaehler * 1000, dauerNenner);
    }

    void schreiben(Json j, long bytes, String sha256) {
        long g = ggt(rate, scale);
        long dms = dauerMs();
        j.feld("mime").wert(mime);
        j.feld("format").wert(format);
        j.feld("kompression").wert(kompression);
        j.feld("breite").wert(breite);
        j.feld("hoehe").wert(hoehe);
        j.feld("farbtiefe").wert(farbtiefe);
        j.feld("farben").wert(palette > 0 ? palette : 1L << Math.min(farbtiefe, 24));
        j.feld("aufloesung");
        if (aufloesung == null) {
            j.wert((String) null);
        } else {
            j.wert(aufloesung.longValue());
        }
        j.feld("bildrate").wert(halbAuf(rate, scale));
        j.feld("bildrate_genau").wert(scale / g == 1 ? Long.toString(rate / g) : (rate / g) + "/" + (scale / g));
        j.feld("einzelbilder").wert(einzelbilder);
        j.feld("dauer_ms").wert(dms);
        j.feld("dauer_s").wert(halbAuf(dms, 1000));
        j.feld("bitrate").wert(halbAuf(nutzBytes * 8 * dauerNenner, dauerZaehler));
        j.feld("ton").wert(ton);
        if (ton) {
            j.feld("ton_kodierung").wert(tonKodierung);
            j.feld("ton_kompression").wert(tonKompression);
            j.feld("ton_abtastrate").wert(tonRate);
            j.feld("ton_kanaele").wert(tonKanaele);
            j.feld("ton_bits").wert(tonBits);
        }
        j.feld("bytes").wert(bytes);
        j.feld("sha256").wert(sha256);
        j.feld("metadaten").wert(metadaten);
        j.feld("zeichensatz").wert(zeichensatz);
        j.feld("gps").wert(gps);
        if (pixelSha256 != null) {
            j.feld("pixel_sha256").wert(pixelSha256);
        }
        if (tonSha256 != null) {
            j.feld("ton_sha256").wert(tonSha256);
        }
    }
}
