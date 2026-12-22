package com.dan.ordx.metadaten;

import java.io.IOException;
import java.math.BigDecimal;
import java.math.RoundingMode;
import java.nio.charset.StandardCharsets;
import java.util.List;

/**
 * EXIF als Dokument nach Oracles Schema exif (ab 0.7.0): exifMetadata mit
 * TiffIfd, ExifIfd, GpsIfd und InteroperabilityIfd, je Feld das Attribut tag.
 *
 * Gelesen wird, was Oracle las: alle Felder des Schemas ausser denen, die das
 * Schema selbst als nicht gelesen nennt (TransferFunction, WhitePoint,
 * PrimaryChromaticities, YCbCrCoefficients, ReferenceBlackWhite,
 * StripOffsets, RowsPerStrip, StripByteCounts, JPEGInterchangeFormat(Length),
 * ISOSpeedRatings, OECF, SubjectArea, MakerNote, SpatialFrequencyResponse,
 * SubjectLocation, CFAPattern, DeviceSettingDescription, ImageUniqueID) und
 * ohne die Platzhalter TiffField1 usw. Aufzaehlungen werden zum Wort des
 * Schemas. Ein Wert, den das Schema nicht zulaesst (ein Code ohne Wort,
 * eine Breite ueber 90 Grad, ein Datum, das keins ist), fehlt im Dokument
 * und wird zum Hinweis ORDX-0810. Zahlen aus Bruechen: Dezimalzahl mit
 * hoechstens 6 Nachkommastellen, kaufmaennisch gerundet, ohne Nullen am Ende.
 */
final class ExifDokument {

    static final String NS = "http://xmlns.oracle.com/ord/meta/exif";

    private static final int GANZ_POS = 1;
    private static final int GANZ_NN = 2;
    private static final int TEXT = 3;
    private static final int REAL_NN = 4;
    private static final int REAL = 5;
    private static final int ZEIT = 6;
    private static final int DATUM = 7;
    private static final int UHRZEIT = 8;
    private static final int AUSWAHL = 9;
    private static final int BITS = 10;
    private static final int YCBCR = 11;
    private static final int BLITZ = 12;
    private static final int VERSION = 13;
    private static final int KOMPONENTEN = 14;
    private static final int KODIERT = 15;
    private static final int SUBSEC = 16;
    private static final int REF = 17;
    private static final int GRAD = 18;
    private static final int PEILUNG = 19;
    private static final int GPSVERSION = 20;
    private static final int SZENE = 21;
    private static final int ABSTAND = 22;
    private static final int TEXTAUSWAHL = 23;

    /** Ein Feld des Schemas: Name, Tag, Art und bei Aufzaehlungen Codes und Woerter. */
    static final class Regel {
        final String name;
        final int tag;
        final int art;
        final long[] codes;
        final String[] woerter;
        final int grenze;

        Regel(String name, int tag, int art, long[] codes, String[] woerter, int grenze) {
            this.name = name;
            this.tag = tag;
            this.art = art;
            this.codes = codes;
            this.woerter = woerter;
            this.grenze = grenze;
        }
    }

    private static Regel r(String name, int tag, int art) {
        return new Regel(name, tag, art, null, null, 0);
    }

    private static Regel grad(String name, int tag, int grenze) {
        return new Regel(name, tag, GRAD, null, null, grenze);
    }

    private static Regel w(String name, int tag, long[] codes, String... woerter) {
        return new Regel(name, tag, AUSWAHL, codes, woerter, 0);
    }

    /** Aufzaehlung mit den Codes 0, 1, 2 ... */
    private static Regel w0(String name, int tag, String... woerter) {
        long[] c = new long[woerter.length];
        for (int i = 0; i < c.length; i++) {
            c[i] = i;
        }
        return w(name, tag, c, woerter);
    }

    /** Aufzaehlung ueber ein ASCII-Zeichen (GPS-Referenzen); codes = Zeichen. */
    private static Regel ref(String name, int tag, String zeichen, String... woerter) {
        long[] c = new long[zeichen.length()];
        for (int i = 0; i < c.length; i++) {
            c[i] = zeichen.charAt(i);
        }
        return new Regel(name, tag, REF, c, woerter, 0);
    }

    private static long[] c(long... w) {
        return w;
    }

    private static final Regel[] TIFF_IFD = {
        r("ImageWidth", 256, GANZ_POS),
        r("ImageLength", 257, GANZ_POS),
        r("BitsPerSample", 258, BITS),
        w("Compression", 259, c(1, 6, 7), "uncompressed", "JPEG", "JPEG"),
        w("PhotometricInterpretation", 262, c(2, 6), "RGB", "YCbCr"),
        w("Orientation", 274, c(1, 2, 3, 4, 5, 6, 7, 8), "top left", "top right", "bottom right", "bottom left",
          "left top", "right top", "right bottom", "left bottom"),
        r("SamplesPerPixel", 277, GANZ_POS),
        w("PlanarConfiguration", 284, c(1, 2), "chunky", "planar"),
        r("YCbCrSubSampling", 530, YCBCR),
        w("YCbCrPositioning", 531, c(1, 2), "centered", "co-sited"),
        r("XResolution", 282, REAL_NN),
        r("YResolution", 283, REAL_NN),
        w("ResolutionUnit", 296, c(2, 3), "inches", "centimeters"),
        r("DateTime", 306, ZEIT),
        r("ImageDescription", 270, TEXT),
        r("Make", 271, TEXT),
        r("Model", 272, TEXT),
        r("Software", 305, TEXT),
        r("Artist", 315, TEXT),
        r("Copyright", 33432, TEXT),
    };

    private static final Regel[] EXIF_IFD = {
        r("ExifVersion", 36864, VERSION),
        r("FlashpixVersion", 40960, VERSION),
        w("ColorSpace", 40961, c(1, 65535), "sRGB", "Uncalibrated"),
        r("ComponentsConfiguration", 37121, KOMPONENTEN),
        r("CompressedBitsPerPixel", 37122, REAL_NN),
        r("PixelXDimension", 40962, GANZ_NN),
        r("PixelYDimension", 40963, GANZ_NN),
        r("UserComment", 37510, KODIERT),
        r("RelatedSoundFile", 40964, TEXT),
        r("DateTimeOriginal", 36867, ZEIT),
        r("DateTimeDigitized", 36868, ZEIT),
        r("SubSecTime", 37520, SUBSEC),
        r("SubSecTimeOriginal", 37521, SUBSEC),
        r("SubSecTimeDigitized", 37522, SUBSEC),
        r("ExposureTime", 33434, REAL_NN),
        r("FNumber", 33437, REAL_NN),
        w0("ExposureProgram", 34850, "Not defined", "Manual", "Normal program", "Aperture priority",
           "Shutter priority", "Creative program", "Action program", "Portrait mode", "Landscape mode"),
        r("SpectralSensitivity", 34852, TEXT),
        r("ShutterSpeedValue", 37377, REAL),
        r("ApertureValue", 37378, REAL_NN),
        r("BrightnessValue", 37379, REAL),
        r("ExposureBiasValue", 37380, REAL),
        r("MaxApertureValue", 37381, REAL_NN),
        r("SubjectDistance", 37382, ABSTAND),
        w("MeteringMode", 37383, c(0, 1, 2, 3, 4, 5, 6, 255), "unknown", "Average", "Center Weighted Average",
          "Spot", "MultiSpot", "Pattern", "Partial", "other"),
        w("LightSource", 37384, c(0, 1, 2, 3, 4, 9, 10, 11, 12, 13, 14, 17, 18, 19, 20, 21, 22, 23, 24, 255),
          "unknown", "Daylight", "Fluorescent", "Tungsten", "Flash", "Fine weather", "Cloudy weather", "Shade",
          "Daylight fluorescent", "Day white fluorescent", "Cool white fluorescent", "Standard light A",
          "Standard light B", "Standard light C", "D55", "D65", "D75", "D50", "ISO studio tungsten",
          "other light source"),
        r("Flash", 37385, BLITZ),
        r("FocalLength", 37386, REAL_NN),
        r("FlashEnergy", 41483, REAL_NN),
        r("FocalPlaneXResolution", 41486, REAL_NN),
        r("FocalPlaneYResolution", 41487, REAL_NN),
        w("FocalPlaneResolutionUnit", 41488, c(2, 3), "inches", "centimeters"),
        r("ExposureIndex", 41493, REAL_NN),
        w("SensingMethod", 41495, c(1, 2, 3, 4, 5, 7, 8), "Not defined", "One-chip color area",
          "Two-chip color area", "Three-chip color area", "Color-sequential area", "Trilinear",
          "Color sequential linear"),
        w0("FileSource", 41728, "others", "scanner of transparent type", "scanner of reflex type", "DSC"),
        r("SceneType", 41729, SZENE),
        w0("CustomRendered", 41985, "Normal process", "Custom process"),
        w0("ExposureMode", 41986, "Auto exposure", "Manual exposure", "Auto bracket"),
        w0("WhiteBalance", 41987, "Auto", "Manual"),
        r("DigitalZoomRatio", 41988, REAL_NN),
        r("FocalLengthIn35mmFilm", 41989, GANZ_POS),
        w0("SceneCaptureType", 41990, "Standard", "Landscape", "Portrait", "Night scene"),
        w0("GainControl", 41991, "None", "Low gain up", "High gain up", "Low gain down", "High gain down"),
        w0("Contrast", 41992, "Normal", "Soft", "Hard"),
        w0("Saturation", 41993, "Normal", "Low saturation", "High saturation"),
        w0("Sharpness", 41994, "Normal", "Soft", "Hard"),
        w0("SubjectDistanceRange", 41996, "unknown", "Macro", "Close view", "Distant view"),
        r("Gamma", 42240, REAL_NN),
    };

    private static final Regel[] GPS_IFD = {
        r("GPSVersionID", 0, GPSVERSION),
        ref("GPSLatitudeRef", 1, "NS", "North latitude", "South latitude"),
        grad("GPSLatitude", 2, 90),
        ref("GPSLongitudeRef", 3, "EW", "East longitude", "West longitude"),
        grad("GPSLongitude", 4, 180),
        w0("GPSAltitudeRef", 5, "Sea level", "Sea level reference"),
        r("GPSAltitude", 6, REAL_NN),
        r("GPSTimeStamp", 7, UHRZEIT),
        r("GPSSatellites", 8, TEXT),
        ref("GPSStatus", 9, "AV", "Measurement in progress", "Measurement interoperability"),
        ref("GPSMeasureMode", 10, "23", "2-dimensional measurement", "3-dimensional measurement"),
        r("GPSDOP", 11, REAL_NN),
        ref("GPSSpeedRef", 12, "KMN", "Kilometers per hour", "Miles per hour", "Knots"),
        r("GPSSpeed", 13, REAL_NN),
        ref("GPSTrackRef", 14, "TM", "True direction", "Magnetic direction"),
        r("GPSTrack", 15, PEILUNG),
        ref("GPSImgDirectionRef", 16, "TM", "True direction", "Magnetic direction"),
        r("GPSImgDirection", 17, PEILUNG),
        r("GPSMapDatum", 18, TEXT),
        ref("GPSDestLatitudeRef", 19, "NS", "North latitude", "South latitude"),
        grad("GPSDestLatitude", 20, 90),
        ref("GPSDestLongitudeRef", 21, "EW", "East longitude", "West longitude"),
        grad("GPSDestLongitude", 22, 180),
        ref("GPSDestBearingRef", 23, "TM", "True direction", "Magnetic direction"),
        r("GPSDestBearing", 24, PEILUNG),
        ref("GPSDestDistanceRef", 25, "KMN", "Kilometers", "Miles", "Knots"),
        r("GPSDestDistance", 26, REAL_NN),
        r("GPSProcessingMethod", 27, KODIERT),
        r("GPSAreaInformation", 28, KODIERT),
        r("GPSDateStamp", 29, DATUM),
        w0("GPSDifferential", 30, "Measurement without differential correction", "Differential correction applied"),
    };

    private static final Regel[] INTEROP_IFD = {
        new Regel("InteroperabilityIndex", 1, TEXTAUSWAHL, null, new String[] {"R98", "THM", "R03"}, 0),
    };

    private ExifDokument() {
    }

    /**
     * Das Dokument zu einem Block im Aufbau von TIFF; null, wenn kein Feld
     * des Schemas vorkommt. Kaputte Unterverzeichnisse kommen in fehler, der
     * Rest wird trotzdem gelesen.
     */
    static String dokument(TiffStruktur t, TiffStruktur.Verzeichnis ifd0, List<String> hinweise,
                           List<String> fehler) throws IOException {
        TiffStruktur.Verzeichnis exif = null;
        TiffStruktur.Verzeichnis gps = null;
        TiffStruktur.Verzeichnis interop = null;
        try {
            exif = t.unter(ifd0, TiffStruktur.EXIF);
        } catch (Metadatenfehler f) {
            fehler.add("EXIF-Verzeichnis: " + f.getMessage());
        }
        try {
            gps = t.unter(ifd0, TiffStruktur.GPS);
        } catch (Metadatenfehler f) {
            fehler.add("GPS-Verzeichnis: " + f.getMessage());
        }
        try {
            interop = t.unter(exif, TiffStruktur.INTEROP);
        } catch (Metadatenfehler f) {
            fehler.add("Interoperabilitaets-Verzeichnis: " + f.getMessage());
        }
        StringBuilder sb = new StringBuilder(2048);
        int n = 0;
        n += teil(sb, "TiffIfd", null, ifd0, TIFF_IFD, hinweise);
        n += teil(sb, "ExifIfd", "34665", exif, EXIF_IFD, hinweise);
        n += teil(sb, "GpsIfd", "34853", gps, GPS_IFD, hinweise);
        n += teil(sb, "InteroperabilityIfd", "40965", interop, INTEROP_IFD, hinweise);
        if (n == 0) {
            return null;
        }
        return "<exifMetadata xmlns=\"" + NS + "\">\n" + sb + "</exifMetadata>\n";
    }

    private static int teil(StringBuilder sb, String name, String tag, TiffStruktur.Verzeichnis v, Regel[] regeln,
                            List<String> hinweise) {
        if (v == null) {
            return 0;
        }
        StringBuilder t = new StringBuilder();
        int n = 0;
        for (Regel r : regeln) {
            TiffStruktur.Feld f = v.feld(r.tag);
            if (f == null) {
                continue;
            }
            if (f.wert == null) {
                hinweise.add("EXIF " + r.name + ": Wert nicht lesbar (Typ " + f.typ + ", " + f.anzahl + " Werte)");
                continue;
            }
            try {
                if (r.art == BLITZ) {
                    if (blitz(t, f)) {
                        n++;
                    }
                    continue;
                }
                String w = wert(r, f);
                if (w != null) {
                    Xmltext.element(t, "    ", r.name, Integer.toString(r.tag), w);
                    n++;
                }
            } catch (Ausgelassen a) {
                hinweise.add("EXIF " + r.name + ": " + a.getMessage());
            } catch (RuntimeException e) {
                hinweise.add("EXIF " + r.name + ": Typ " + f.typ + " passt nicht");
            }
        }
        if (n > 0) {
            sb.append("  <").append(name);
            if (tag != null) {
                sb.append(" tag=\"").append(tag).append('"');
            }
            sb.append(">\n").append(t).append("  </").append(name).append(">\n");
        }
        return n;
    }

    /** Wert ist da, aber das Schema laesst ihn nicht zu. */
    static final class Ausgelassen extends Exception {
        private static final long serialVersionUID = 1L;

        Ausgelassen(String text) {
            super(text);
        }
    }

    /** Text des Elements; null = still weglassen (leer, unbekannt). */
    private static String wert(Regel r, TiffStruktur.Feld f) throws Ausgelassen {
        int a = r.art;
        if (a == GANZ_POS || a == GANZ_NN) {
            long v = ganz(f);
            if (v == 0 && r.art == GANZ_POS) {
                return null;
            }
            if (v < 0) {
                throw new Ausgelassen(v + " ist negativ");
            }
            return Long.toString(v);
        }
        if (a == TEXT) {
            String s = f.text();
            return s == null || s.isEmpty() ? null : s;
        }
        if (a == REAL_NN || a == REAL || a == PEILUNG) {
            BigDecimal v = real(f, 0);
            if (v == null) {
                return null;
            }
            if (r.art != REAL && v.signum() < 0) {
                throw new Ausgelassen(dezimal(v) + " ist negativ");
            }
            if (r.art == PEILUNG && v.compareTo(BigDecimal.valueOf(360)) >= 0) {
                throw new Ausgelassen(dezimal(v) + " Grad (das Schema erlaubt 0 bis unter 360)");
            }
            return dezimal(v);
        }
        if (a == ZEIT) {
            return zeit(f.text());
        }
        if (a == DATUM) {
            return datum(f.text());
        }
        if (a == UHRZEIT) {
            return uhrzeit(f);
        }
        if (a == AUSWAHL) {
            long v = ganz(f);
            return wort(r, v, Long.toString(v));
        }
        if (a == REF) {
            String s = f.text();
            if (s == null || s.isEmpty()) {
                return null;
            }
            return wort(r, s.charAt(0), "\"" + s + "\"");
        }
        if (a == TEXTAUSWAHL) {
            String s = f.text();
            if (s == null || s.isEmpty()) {
                return null;
            }
            for (String x : r.woerter) {
                if (x.equals(s)) {
                    return s;
                }
            }
            throw new Ausgelassen("\"" + s + "\" (das Schema kennt " + String.join(", ", r.woerter) + ")");
        }
        if (a == BITS) {
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < f.werte(); i++) {
                b.append(i > 0 ? "," : "").append(f.zahl(i));
            }
            String s = b.toString();
            if (s.equals("8,8,8") || s.equals("16,16,16")) {
                return s;
            }
            throw new Ausgelassen(s + " (das Schema kennt 8,8,8 und 16,16,16)");
        }
        if (a == YCBCR) {
            if (f.werte() < 2) {
                throw new Ausgelassen("zwei Werte erwartet");
            }
            long h = f.zahl(0);
            long v = f.zahl(1);
            if (h == 2 && v == 1) {
                return "4:2:2";
            }
            if (h == 2 && v == 2) {
                return "4:2:0";
            }
            throw new Ausgelassen(h + "," + v + " (das Schema kennt 4:2:2 und 4:2:0)");
        }
        if (a == VERSION) {
            StringBuilder b = new StringBuilder();
            boolean druckbar = true;
            for (int i = 0; i < f.wert.length; i++) {
                int c = f.wert[i] & 0xFF;
                if (c == 0) {
                    break;
                }
                druckbar &= c >= 0x20 && c < 0x7F;
                b.append((char) c);
            }
            if (!druckbar) {
                b.setLength(0);
                for (int i = 0; i < f.wert.length; i++) {
                    b.append(i > 0 ? "." : "").append(f.wert[i] & 0xFF);
                }
            }
            return b.length() == 0 ? null : b.toString();
        }
        if (a == KOMPONENTEN) {
            String[] namen = {"", "Y", "Cb", "Cr", "R", "G", "B"};
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < f.wert.length; i++) {
                int c = f.wert[i] & 0xFF;
                if (c >= namen.length) {
                    throw new Ausgelassen("Komponente " + c + " gibt es nicht");
                }
                b.append(namen[c]);
            }
            return b.length() == 0 ? null : b.toString();
        }
        if (a == KODIERT) {
            return kodiert(f);
        }
        if (a == SUBSEC) {
            String s = f.text();
            if (s == null || s.isEmpty()) {
                return null;
            }
            if (!s.matches("[0-9]+")) {
                throw new Ausgelassen("\"" + s + "\" ist keine Zahl");
            }
            return s;
        }
        if (a == GRAD) {
            return grad(r, f);
        }
        if (a == GPSVERSION) {
            StringBuilder b = new StringBuilder();
            for (int i = 0; i < f.wert.length; i++) {
                b.append(i > 0 ? "." : "").append(f.wert[i] & 0xFF);
            }
            return b.toString();
        }
        if (a == SZENE) {
            long v = ganz(f);
            return v == 1 ? "directly photographed" : Long.toString(v);
        }
        if (a == ABSTAND) {
            if (!f.bruch() || f.werte() < 1) {
                throw new Ausgelassen("Typ " + f.typ + " statt RATIONAL");
            }
            long[] b = f.bruch(0);
            if (b[0] == 0xFFFFFFFFL) {
                return "infinity";
            }
            if (b[0] == 0) {
                return "unknown";
            }
            if (b[1] == 0) {
                throw new Ausgelassen("Nenner 0");
            }
            return dezimal(BigDecimal.valueOf(b[0]).divide(BigDecimal.valueOf(b[1]), 10, RoundingMode.HALF_UP));
        }
        throw new IllegalStateException("Art " + r.art);
    }

    private static String wort(Regel r, long code, String anzeige) throws Ausgelassen {
        for (int i = 0; i < r.codes.length; i++) {
            if (r.codes[i] == code) {
                return r.woerter[i];
            }
        }
        StringBuilder m = new StringBuilder();
        for (String x : r.woerter) {
            if (m.indexOf(x) < 0) {
                m.append(m.length() > 0 ? ", " : "").append(x);
            }
        }
        throw new Ausgelassen(anzeige + " (das Schema kennt " + m + ")");
    }

    private static long ganz(TiffStruktur.Feld f) throws Ausgelassen {
        if (!f.ganz() || f.werte() < 1) {
            throw new Ausgelassen("Typ " + f.typ + " statt ganzer Zahl");
        }
        return f.zahl(0);
    }

    /** Wert i als Dezimalzahl: aus einem Bruch oder einer ganzen Zahl; null bei 0/0. */
    private static BigDecimal real(TiffStruktur.Feld f, int i) throws Ausgelassen {
        if (f.werte() <= i) {
            throw new Ausgelassen("zu wenige Werte");
        }
        if (f.ganz()) {
            return BigDecimal.valueOf(f.zahl(i));
        }
        if (!f.bruch()) {
            throw new Ausgelassen("Typ " + f.typ + " statt RATIONAL");
        }
        long[] b = f.bruch(i);
        if (b[1] == 0) {
            if (b[0] == 0) {
                return null;
            }
            throw new Ausgelassen(b[0] + "/0");
        }
        return BigDecimal.valueOf(b[0]).divide(BigDecimal.valueOf(b[1]), 10, RoundingMode.HALF_UP);
    }

    /** Dezimalzahl mit hoechstens 6 Nachkommastellen, kaufmaennisch gerundet, ohne Nullen am Ende. */
    static String dezimal(BigDecimal v) {
        BigDecimal r = v.setScale(6, RoundingMode.HALF_UP);
        if (r.signum() == 0) {
            return "0";
        }
        return r.stripTrailingZeros().toPlainString();
    }

    private static String grad(Regel r, TiffStruktur.Feld f) throws Ausgelassen {
        BigDecimal g = real(f, 0);
        if (g == null) {
            return null;
        }
        if (f.werte() >= 2) {
            BigDecimal m = real(f, 1);
            if (m != null) {
                g = g.add(m.divide(BigDecimal.valueOf(60), 12, RoundingMode.HALF_UP));
            }
        }
        if (f.werte() >= 3) {
            BigDecimal s = real(f, 2);
            if (s != null) {
                g = g.add(s.divide(BigDecimal.valueOf(3600), 12, RoundingMode.HALF_UP));
            }
        }
        if (g.signum() < 0 || g.compareTo(BigDecimal.valueOf(r.grenze)) > 0) {
            throw new Ausgelassen(dezimal(g) + " Grad (das Schema erlaubt 0 bis " + r.grenze + ")");
        }
        return dezimal(g);
    }

    /** "JJJJ:MM:TT hh:mm:ss" als xsd:dateTime; leer oder nur Nullen: unbekannt. */
    static String zeit(String s) throws Ausgelassen {
        if (s == null || s.replace(" ", "").replace(":", "").replace("0", "").isEmpty()) {
            return null;
        }
        if (!s.matches("[0-9]{4}:[0-9]{2}:[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}")) {
            throw new Ausgelassen("\"" + s + "\" ist keine Zeit nach EXIF (JJJJ:MM:TT hh:mm:ss)");
        }
        String d = datumTeil(s.substring(0, 10), s);
        int h = Integer.parseInt(s.substring(11, 13));
        int m = Integer.parseInt(s.substring(14, 16));
        int x = Integer.parseInt(s.substring(17, 19));
        if (h > 23 || m > 59 || x > 59) {
            throw new Ausgelassen("\"" + s + "\" ist keine gueltige Uhrzeit");
        }
        return d + "T" + s.substring(11, 19);
    }

    /** "JJJJ:MM:TT" als xsd:date. */
    static String datum(String s) throws Ausgelassen {
        if (s == null || s.replace(" ", "").replace(":", "").replace("0", "").isEmpty()) {
            return null;
        }
        if (!s.matches("[0-9]{4}:[0-9]{2}:[0-9]{2}")) {
            throw new Ausgelassen("\"" + s + "\" ist kein Datum nach EXIF (JJJJ:MM:TT)");
        }
        return datumTeil(s, s);
    }

    private static String datumTeil(String d, String ganz) throws Ausgelassen {
        int j = Integer.parseInt(d.substring(0, 4));
        int mo = Integer.parseInt(d.substring(5, 7));
        int t = Integer.parseInt(d.substring(8, 10));
        int[] tage = {31, (j % 4 == 0 && (j % 100 != 0 || j % 400 == 0)) ? 29 : 28, 31, 30, 31, 30, 31, 31, 30, 31,
                      30, 31};
        if (j < 1 || mo < 1 || mo > 12 || t < 1 || t > tage[mo - 1]) {
            throw new Ausgelassen("\"" + ganz + "\" ist kein gueltiges Datum");
        }
        return d.substring(0, 4) + "-" + d.substring(5, 7) + "-" + d.substring(8, 10);
    }

    /** GPSTimeStamp: drei Brueche (Stunde, Minute, Sekunde) als xsd:time. */
    private static String uhrzeit(TiffStruktur.Feld f) throws Ausgelassen {
        if (f.werte() < 3) {
            throw new Ausgelassen("drei Werte erwartet");
        }
        BigDecimal h = real(f, 0);
        BigDecimal m = real(f, 1);
        BigDecimal s = real(f, 2);
        if (h == null || m == null || s == null) {
            return null;
        }
        if (h.stripTrailingZeros().scale() > 0 || m.stripTrailingZeros().scale() > 0) {
            throw new Ausgelassen("Stunde und Minute muessen ganz sein");
        }
        int hh = h.intValue();
        int mm = m.intValue();
        if (hh < 0 || hh > 23 || mm < 0 || mm > 59 || s.signum() < 0 || s.compareTo(BigDecimal.valueOf(60)) >= 0) {
            throw new Ausgelassen(dezimal(h) + ":" + dezimal(m) + ":" + dezimal(s) + " ist keine Uhrzeit");
        }
        String sek = dezimal(s);
        if (s.compareTo(BigDecimal.TEN) < 0) {
            sek = "0" + sek;
        }
        return (hh < 10 ? "0" : "") + hh + ":" + (mm < 10 ? "0" : "") + mm + ":" + sek;
    }

    /** UserComment, GPSProcessingMethod, GPSAreaInformation: 8 Byte Zeichensatz, dann der Text. */
    private static String kodiert(TiffStruktur.Feld f) throws Ausgelassen {
        byte[] b = f.wert;
        if (f.typ == 2) {
            String s = f.text();
            return s == null || s.isEmpty() ? null : s;
        }
        if (b.length < 8) {
            throw new Ausgelassen("kuerzer als die 8 Byte fuer den Zeichensatz");
        }
        String kopf = new String(b, 0, 8, StandardCharsets.ISO_8859_1);
        String s;
        if (kopf.startsWith("UNICODE")) {
            int n = (b.length - 8) / 2 * 2;
            s = new String(b, 8, n, f.be ? StandardCharsets.UTF_16BE : StandardCharsets.UTF_16LE);
        } else if (kopf.startsWith("ASCII") || kopf.equals("\0\0\0\0\0\0\0\0")) {
            s = TiffStruktur.zeichen(b, 8, b.length - 8);
        } else if (kopf.startsWith("JIS")) {
            throw new Ausgelassen("Zeichensatz JIS liest ORDX nicht");
        } else {
            throw new Ausgelassen("Zeichensatz \"" + kopf.trim() + "\" unbekannt");
        }
        int e = s.length();
        while (e > 0 && (s.charAt(e - 1) == 0 || s.charAt(e - 1) == ' ')) {
            e--;
        }
        s = s.substring(0, e).replace('\0', ' ').trim();
        return s.isEmpty() ? null : s;
    }

    private static boolean blitz(StringBuilder sb, TiffStruktur.Feld f) throws Ausgelassen {
        long v = ganz(f);
        sb.append("    <Flash tag=\"37385\">\n");
        sb.append("      <Fired>").append((v & 1) != 0 ? "Yes" : "No").append("</Fired>\n");
        int ret = (int) ((v >> 1) & 3);
        String[] r = {"No strobe return function", null, "Strobe return not detected", "Strobe return detected"};
        if (r[ret] != null) {
            sb.append("      <Return>").append(r[ret]).append("</Return>\n");
        }
        String[] m = {"unknown", "Compulsory firing", "Compulsory suppression", "Auto"};
        sb.append("      <Mode>").append(m[(int) ((v >> 3) & 3)]).append("</Mode>\n");
        sb.append("      <Function>").append((v & 0x20) != 0 ? "No" : "Yes").append("</Function>\n");
        sb.append("      <RedEyeReduction>").append((v & 0x40) != 0 ? "Yes" : "No").append("</RedEyeReduction>\n");
        sb.append("    </Flash>\n");
        return true;
    }
}
