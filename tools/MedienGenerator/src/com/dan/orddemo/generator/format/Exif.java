package com.dan.orddemo.generator.format;

/**
 * Baut den EXIF-Block (APP1 "Exif\0\0" + TIFF-Struktur) fuer JPEG-Dateien:
 * IFD0 mit Beschreibung, Kamera, Software und Zeit, Exif-IFD mit Aufnahmezeit
 * und Pixelmassen, GPS-IFD mit Position in WGS84.
 *
 * EXIF-Texte sind ASCII; Umlaute werden umschrieben (ae, oe, ue, ss).
 */
final class Exif {

    private static final int TAG_BESCHREIBUNG = 270;
    private static final int TAG_HERSTELLER = 271;
    private static final int TAG_MODELL = 272;
    private static final int TAG_AUSRICHTUNG = 274;
    private static final int TAG_X_AUFLOESUNG = 282;
    private static final int TAG_Y_AUFLOESUNG = 283;
    private static final int TAG_AUFLOESUNG_EINHEIT = 296;
    private static final int TAG_SOFTWARE = 305;
    private static final int TAG_DATUM = 306;
    private static final int TAG_URHEBER = 315;
    private static final int TAG_RECHTE = 33432;
    private static final int TAG_EXIF_IFD = 34665;
    private static final int TAG_GPS_IFD = 34853;

    private static final int TAG_EXIF_VERSION = 36864;
    private static final int TAG_AUFNAHME = 36867;
    private static final int TAG_DIGITALISIERT = 36868;
    private static final int TAG_FARBRAUM = 40961;
    private static final int TAG_PIXEL_X = 40962;
    private static final int TAG_PIXEL_Y = 40963;

    private static final int GPS_VERSION = 0;
    private static final int GPS_BREITE_REF = 1;
    private static final int GPS_BREITE = 2;
    private static final int GPS_LAENGE_REF = 3;
    private static final int GPS_LAENGE = 4;
    private static final int GPS_DATUM = 18;

    static final String SOFTWARE = "ORD_DEMO MedienGenerator";

    private Exif() {
    }

    /** Nutzdaten fuer ein APP1-Segment (ohne Marker und Laengenfeld). */
    static byte[] app1(BildMetadaten m, int breite, int hoehe) {
        Ifd ifd0 = new Ifd()
            .ascii(TAG_BESCHREIBUNG, ascii(m.getTitel()))
            .ascii(TAG_HERSTELLER, "Kuestenarchiv")
            .ascii(TAG_MODELL, SOFTWARE)
            .kurz(TAG_AUSRICHTUNG, 1)
            .rational(TAG_X_AUFLOESUNG, 72, 1)
            .rational(TAG_Y_AUFLOESUNG, 72, 1)
            .kurz(TAG_AUFLOESUNG_EINHEIT, 2)
            .ascii(TAG_SOFTWARE, SOFTWARE)
            .ascii(TAG_DATUM, m.getAufnahmeExif())
            .ascii(TAG_URHEBER, "Kuestenarchiv ORD_DEMO")
            .ascii(TAG_RECHTE, "frei - synthetisch erzeugt")
            .lang(TAG_EXIF_IFD, 0)
            .lang(TAG_GPS_IFD, 0);

        Ifd exif = new Ifd()
            .bytes(TAG_EXIF_VERSION, Ifd.UNDEFINED, "0232".getBytes(Puffer.ASCII))
            .ascii(TAG_AUFNAHME, m.getAufnahmeExif())
            .ascii(TAG_DIGITALISIERT, m.getAufnahmeExif())
            .kurz(TAG_FARBRAUM, 1)
            .lang(TAG_PIXEL_X, breite)
            .lang(TAG_PIXEL_Y, hoehe);

        Ifd gps = new Ifd()
            .bytes(GPS_VERSION, Ifd.BYTE, new byte[] {2, 3, 0, 0})
            .ascii(GPS_BREITE_REF, m.getBreite() >= 0 ? "N" : "S")
            .rational(GPS_BREITE, gradMinSek(Math.abs(m.getBreite())))
            .ascii(GPS_LAENGE_REF, m.getLaenge() >= 0 ? "E" : "W")
            .rational(GPS_LAENGE, gradMinSek(Math.abs(m.getLaenge())))
            .ascii(GPS_DATUM, "WGS-84");

        long offIfd0 = 8;
        long offExif = offIfd0 + ifd0.gesamtGroesse();
        long offGps = offExif + exif.gesamtGroesse();
        ifd0.setzeLang(TAG_EXIF_IFD, offExif);
        ifd0.setzeLang(TAG_GPS_IFD, offGps);

        boolean be = true;                       // "MM" - Motorola-Byteordnung
        Puffer tiff = new Puffer(be, 1024);
        tiff.ascii("MM").u16(42).u32(offIfd0);
        ifd0.schreibe(tiff, offIfd0, 0, be);
        exif.schreibe(tiff, offExif, 0, be);
        gps.schreibe(tiff, offGps, 0, be);

        Puffer app1 = new Puffer(be, tiff.groesse() + 6);
        app1.ascii("Exif").u8(0).u8(0).bytes(tiff.toByteArray());
        return app1.toByteArray();
    }

    /** Grad als drei rationale Zahlen: Grad/1, Minuten/1, Sekunden*100/100. */
    private static long[] gradMinSek(double grad) {
        long g = (long) Math.floor(grad);
        double restMin = (grad - g) * 60.0;
        long min = (long) Math.floor(restMin);
        long sekHundertstel = Math.round((restMin - min) * 60.0 * 100.0);
        if (sekHundertstel >= 6000) {
            sekHundertstel -= 6000;
            min++;
        }
        return new long[] {g, 1, min, 1, sekHundertstel, 100};
    }

    /** Umlaute umschreiben, alles ausserhalb ASCII durch '?' ersetzen. */
    static String ascii(String s) {
        StringBuilder sb = new StringBuilder(s.length() + 8);
        for (char c : s.toCharArray()) {
            switch (c) {
                case '\u00e4': sb.append("ae"); break;
                case '\u00f6': sb.append("oe"); break;
                case '\u00fc': sb.append("ue"); break;
                case '\u00c4': sb.append("Ae"); break;
                case '\u00d6': sb.append("Oe"); break;
                case '\u00dc': sb.append("Ue"); break;
                case '\u00df': sb.append("ss"); break;
                default:
                    sb.append(c < 128 ? c : '?');
            }
        }
        return sb.toString();
    }
}
