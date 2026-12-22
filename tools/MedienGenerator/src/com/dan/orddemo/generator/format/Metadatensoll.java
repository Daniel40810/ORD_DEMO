package com.dan.orddemo.generator.format;

import java.math.BigDecimal;
import java.math.RoundingMode;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Locale;

import com.dan.orddemo.generator.Bildformat;

/**
 * Sollwerte der Metadaten eines Bildes (Nachtrag 7a): was getMetadata nach
 * Oracles Schemata liefern muss. Der Generator schreibt sie aus dem, was er
 * selbst in die Datei gelegt hat - nicht aus einer Analyse der Engine.
 *
 * <ul>
 * <li>dokumente: die Dokumente in Oracles Folge (xmp, exif, iptc), ohne
 * ordImageAttributes</li>
 * <li>felder: Dokument, Name des Elements (ohne Namensraum), das wievielte
 * gleichnamige Element (ab 1) und sein Text</li>
 * <li>ausgelassen: Felder, deren Wert Oracles Schema nicht zulaesst (ORDX-0810)</li>
 * <li>kaputt: Bloecke, die nicht lesbar sind (EXIF, IPTC, XMP; ORDX-0210)</li>
 * </ul>
 *
 * Regeln von Oracles Schemata, die hier eingehen: EXIF-Zeiten als
 * xsd:dateTime, GPS-Grad als Dezimalzahl (hoechstens 6 Stellen), Aufzaehlungen
 * als Wort; BitsPerSample nur 8,8,8 oder 16,16,16, Compression nur
 * uncompressed oder JPEG, PhotometricInterpretation nur RGB oder YCbCr;
 * IPTC-Dringlichkeit 2 bis 8, Datum JJJJMMTT als xsd:date, 2:100 heisst
 * country und 2:101 location.
 */
public final class Metadatensoll {

    /** Ein erwartetes Feld. */
    public static final class Feld {
        public final String dokument;
        public final String name;
        public final int nr;
        public final String wert;

        Feld(String dokument, String name, int nr, String wert) {
            this.dokument = dokument;
            this.name = name;
            this.nr = nr;
            this.wert = wert;
        }
    }

    private final List<String> dokumente = new ArrayList<String>();
    private final List<Feld> felder = new ArrayList<Feld>();
    private final List<String> ausgelassen = new ArrayList<String>();
    private final List<String> kaputt = new ArrayList<String>();

    /** Ein Bild ohne Metadaten (keine Dokumente). */
    public Metadatensoll() {
    }

    public List<String> getDokumente() {
        return Collections.unmodifiableList(dokumente);
    }

    public List<Feld> getFelder() {
        return Collections.unmodifiableList(felder);
    }

    public List<String> getAusgelassen() {
        return Collections.unmodifiableList(ausgelassen);
    }

    public List<String> getKaputt() {
        return Collections.unmodifiableList(kaputt);
    }

    Metadatensoll dokumente(String... d) {
        dokumente.clear();
        Collections.addAll(dokumente, d);
        return this;
    }

    Metadatensoll feld(String dokument, String name, String wert) {
        return feld(dokument, name, 1, wert);
    }

    Metadatensoll feld(String dokument, String name, int nr, String wert) {
        felder.add(new Feld(dokument, name, nr, wert));
        return this;
    }

    Metadatensoll ausgelassen(String... namen) {
        Collections.addAll(ausgelassen, namen);
        return this;
    }

    Metadatensoll kaputt(String... arten) {
        Collections.addAll(kaputt, arten);
        return this;
    }

    // ------------------------------------------------------------- Bausteine

    /** Die Felder des XMP-Pakets von Xmp.paket. */
    Metadatensoll xmpFelder(BildMetadaten m) {
        feld("xmp", "title", m.getTitel());
        feld("xmp", "CreateDate", m.getAufnahmeIso());
        feld("xmp", "City", m.getGemeinde());
        feld("xmp", "GPSLatitude", Xmp.gps(m.getBreite(), 'N', 'S'));
        return this;
    }

    /** Die Felder des EXIF-Blocks von Exif.app1 (JPEG). */
    Metadatensoll exifJpegFelder(BildMetadaten m, int breite, int hoehe) {
        feld("exif", "ImageDescription", Exif.ascii(m.getTitel()));
        feld("exif", "Make", "Kuestenarchiv");
        feld("exif", "Orientation", "top left");
        feld("exif", "ResolutionUnit", "inches");
        feld("exif", "DateTime", m.getAufnahmeIso());
        feld("exif", "DateTimeOriginal", m.getAufnahmeIso());
        feld("exif", "ColorSpace", "sRGB");
        feld("exif", "PixelXDimension", Integer.toString(breite));
        feld("exif", "PixelYDimension", Integer.toString(hoehe));
        return gpsFelder(m);
    }

    /** GPS-Verzeichnis von Exif.app1 und dem mehrseitigen TIFF. */
    Metadatensoll gpsFelder(BildMetadaten m) {
        feld("exif", "GPSVersionID", "2.3.0.0");
        feld("exif", "GPSLatitudeRef", m.getBreite() >= 0 ? "North latitude" : "South latitude");
        feld("exif", "GPSLatitude", grad(Exif.gradMinSek(Math.abs(m.getBreite()))));
        feld("exif", "GPSLongitudeRef", m.getLaenge() >= 0 ? "East longitude" : "West longitude");
        feld("exif", "GPSLongitude", grad(Exif.gradMinSek(Math.abs(m.getLaenge()))));
        feld("exif", "GPSMapDatum", "WGS-84");
        return this;
    }

    /** Grad, Minuten, Sekunden als drei Brueche -> Dezimalzahl, 6 Stellen, ohne Nullen am Ende. */
    static String grad(long[] gms) {
        BigDecimal g = BigDecimal.valueOf(gms[0]).divide(BigDecimal.valueOf(gms[1]), 20, RoundingMode.HALF_UP);
        BigDecimal m = BigDecimal.valueOf(gms[2]).divide(BigDecimal.valueOf(gms[3] * 60L), 20, RoundingMode.HALF_UP);
        BigDecimal s = BigDecimal.valueOf(gms[4]).divide(BigDecimal.valueOf(gms[5] * 3600L), 20, RoundingMode.HALF_UP);
        return dezimal(g.add(m).add(s));
    }

    static String dezimal(BigDecimal v) {
        BigDecimal r = v.setScale(6, RoundingMode.HALF_UP).stripTrailingZeros();
        return r.scale() < 0 ? r.setScale(0).toPlainString() : r.toPlainString();
    }

    // -------------------------------------------------------------- Archiv

    /** Sollwerte eines Archivbilds - so, wie BildSchreiber es schreibt. */
    public static Metadatensoll archiv(Bildformat f, BildMetadaten m, int breite, int hoehe) {
        Metadatensoll s = new Metadatensoll();
        switch (f) {
            case JPEG:
                return s.dokumente("xmp", "exif").xmpFelder(m).exifJpegFelder(m, breite, hoehe);
            case PNG:
                return s.dokumente("xmp").xmpFelder(m);
            case TIFF:
            case TIFF_PACKBITS:
            case TIFF_GRAU:
                s.dokumente("exif");
                s.feld("exif", "ImageWidth", Integer.toString(breite));
                s.feld("exif", "ImageLength", Integer.toString(hoehe));
                s.feld("exif", "ImageDescription", Exif.ascii(m.getTitel()));
                s.feld("exif", "Software", Exif.SOFTWARE);
                s.feld("exif", "DateTime", m.getAufnahmeIso());
                s.feld("exif", "XResolution", "72");
                if (f == Bildformat.TIFF_PACKBITS) {
                    s.ausgelassen("Compression");                            // 32773
                } else {
                    s.feld("exif", "Compression", "uncompressed");
                }
                if (f == Bildformat.TIFF_GRAU) {
                    s.ausgelassen("BitsPerSample", "PhotometricInterpretation");   // 8 und 1
                } else {
                    s.feld("exif", "BitsPerSample", "8,8,8");
                    s.feld("exif", "PhotometricInterpretation", "RGB");
                }
                return s;
            default:
                return s;
        }
    }

    @Override
    public String toString() {
        return String.format(Locale.ROOT, "%s, %d Felder, ausgelassen %s, kaputt %s", dokumente, felder.size(),
                             ausgelassen, kaputt);
    }
}
