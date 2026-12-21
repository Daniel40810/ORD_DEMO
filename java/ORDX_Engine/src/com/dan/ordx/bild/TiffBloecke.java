package com.dan.ordx.bild;

import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Set;

/**
 * Meldet den Aufbau einer TIFF-Struktur an den Beobachter (ab 0.4.1): Kopf,
 * Verzeichnisse (IFD0, IFD1 ..., Exif-, GPS-, Interop-IFD), jeden Eintrag mit
 * Namen und Wert, Werte ausserhalb des Eintrags, Streifen und Kacheln einer
 * TIFF-Datei, das Vorschaubild im EXIF. Gebraucht fuer TIFF-Dateien und fuer
 * EXIF in JPEG (APP1) und PNG (eXIf).
 *
 * Laeuft nur, wenn der Aufbau beobachtet wird, und aendert das Ergebnis nie:
 * Fehler in der Struktur sind Sache der Leser (TiffLeser, Metadaten); hier
 * endet die Meldung dann einfach.
 */
final class TiffBloecke {

    /** Hoechstens so viele Verzeichnisse, Eintraege je Verzeichnis und Streifen werden gemeldet. */
    private static final int MAX_IFD = 64;
    private static final int MAX_EINTRAEGE = 1000;
    private static final int MAX_STREIFEN = 4096;

    private static final int HAUPT = 0;
    private static final int EXIF = 1;
    private static final int GPS = 2;
    private static final int INTEROP = 3;

    /** Die Bytes einer TIFF-Struktur: ein Feld (EXIF-Block) oder die Quelle (TIFF-Datei). */
    static final class Daten {
        final byte[] b;
        final int off;
        final Quelle q;
        final long basis;
        final long laenge;
        boolean be;

        Daten(byte[] b, int off, long basis) {
            this.b = b;
            this.off = off;
            this.q = null;
            this.basis = basis;
            this.laenge = b.length - off;
        }

        Daten(Quelle q, long laenge) {
            this.b = null;
            this.off = 0;
            this.q = q;
            this.basis = 0;
            this.laenge = laenge;
        }

        /** n Byte ab rel (relativ zum TIFF-Kopf) oder null, wenn sie nicht ganz da sind. */
        byte[] bytes(long rel, int n) throws IOException {
            if (rel < 0 || n < 0 || rel + n > laenge) {
                return null;
            }
            if (b != null) {
                byte[] r = new byte[n];
                System.arraycopy(b, off + (int) rel, r, 0, n);
                return r;
            }
            byte[] r = q.bytes(rel, n);
            return r.length == n ? r : null;
        }

        long zahl(byte[] d, int p, int g) {
            long v = 0;
            for (int i = 0; i < g; i++) {
                int x = d[p + (be ? i : g - 1 - i)] & 0xFF;
                v = (v << 8) | x;
            }
            return v;
        }
    }

    /** Ein Verzeichnis, das noch gemeldet werden soll. */
    static final class Offen {
        final long rel;
        final String name;
        final int art;

        Offen(long rel, String name, int art) {
            this.rel = rel;
            this.name = name;
            this.art = art;
        }
    }

    private TiffBloecke() {
    }

    /**
     * EXIF in einem Block: d[off] ist der TIFF-Kopf ("II" oder "MM"), basis seine Lage in der Datei.
     */
    static void exif(Bildkontext k, byte[] d, int off, long basis, int ebene) {
        if (!k.beobachtet() || off < 0 || off + 8 > d.length) {
            return;
        }
        try {
            melden(k, new Daten(d, off, basis), ebene, false);
        } catch (IOException | RuntimeException x) {
            // nur die Meldung endet; Befunde zum EXIF gibt Metadaten.gpsInExif
        }
    }

    /** Eine TIFF-Datei (ab Byte 0). */
    static void datei(Bildkontext k) {
        if (!k.beobachtet()) {
            return;
        }
        try {
            melden(k, new Daten(k.q, k.n), 0, true);
        } catch (IOException | RuntimeException x) {
            // nur die Meldung endet; Befunde gibt TiffLeser
        }
    }

    private static void melden(Bildkontext k, Daten t, int ebene, boolean datei) throws IOException {
        byte[] kopf = t.bytes(0, 8);
        if (kopf == null || !(kopf[0] == 'I' && kopf[1] == 'I' || kopf[0] == 'M' && kopf[1] == 'M')) {
            return;
        }
        t.be = kopf[0] == 'M';
        long ifd0 = t.zahl(kopf, 4, 4);
        k.block(ebene, "TIFF-Kopf", t.basis, 8, 0, (t.be ? "MM, Big-Endian" : "II, Little-Endian")
                + ", erstes Verzeichnis bei " + ifd0);
        List<Offen> liste = new ArrayList<Offen>();
        liste.add(new Offen(ifd0, datei ? "IFD0 (Seite 1)" : "IFD0", HAUPT));
        Set<Long> gesehen = new HashSet<Long>();
        int haupt = 0;
        for (int i = 0; i < liste.size() && i < MAX_IFD; i++) {
            Offen o = liste.get(i);
            if (o.rel < 8 || !gesehen.add(o.rel)) {
                continue;
            }
            byte[] z = t.bytes(o.rel, 2);
            if (z == null) {
                continue;
            }
            int anzahl = (int) t.zahl(z, 0, 2);
            long groesse = 2 + 12L * anzahl + 4;
            k.block(ebene, o.name, t.basis + o.rel, groesse, 2, anzahl + " Eintr\u00e4ge");
            long naechstes = verzeichnis(k, t, o, anzahl, ebene + 1, datei, liste);
            if (o.art == HAUPT && naechstes > 0) {
                haupt++;
                liste.add(new Offen(naechstes, datei ? "IFD" + haupt + " (Seite " + (haupt + 1) + ")"
                        : "IFD" + haupt + (haupt == 1 ? " (Vorschaubild)" : ""), HAUPT));
            }
        }
    }

    /** Eintraege eines Verzeichnisses; liefert den Verweis auf das naechste (0 = keins). */
    private static long verzeichnis(Bildkontext k, Daten t, Offen o, int anzahl, int ebene, boolean datei,
                                     List<Offen> liste) throws IOException {
        long[] streifen = null;
        long[] laengen = null;
        boolean kacheln = false;
        long vorschau = -1;
        long vorschauLaenge = -1;
        int n = Math.min(anzahl, MAX_EINTRAEGE);
        for (int i = 0; i < n; i++) {
            long p = o.rel + 2 + 12L * i;
            byte[] e = t.bytes(p, 12);
            if (e == null) {
                return 0;
            }
            int tag = (int) t.zahl(e, 0, 2);
            int typ = (int) t.zahl(e, 2, 2);
            long zahl = t.zahl(e, 4, 4);
            int g = TiffVerzeichnis.groesse(typ);
            long bytes = zahl * g;
            boolean drin = g > 0 && bytes <= 4;
            long wertRel = drin ? p + 8 : t.zahl(e, 8, 4);
            String name = tagName(tag, o.art);
            String wert = g == 0 ? "Typ " + typ + " (unbekannt)" : wert(t, tag, typ, zahl, wertRel, o.art);
            k.block(ebene, "Tag " + tag, t.basis + p, 12, 0, (name == null ? "" : name + " = ") + wert);
            if (g > 0 && !drin && bytes > 0) {
                k.block(ebene + 1, "Werte", t.basis + wertRel, bytes, 0, zahl + " \u00d7 " + typName(typ)
                        + (wertRel + bytes > t.laenge ? " (reicht \u00fcber das Ende)" : ""));
            }
            if (o.art == HAUPT && g > 0) {
                if (tag == TiffVerzeichnis.EXIF) {
                    liste.add(new Offen(erster(t, typ, wertRel), "Exif-IFD", EXIF));
                } else if (tag == TiffVerzeichnis.GPS) {
                    liste.add(new Offen(erster(t, typ, wertRel), "GPS-IFD", GPS));
                } else if (tag == TiffVerzeichnis.STREIFEN || tag == TiffVerzeichnis.KACHELN) {
                    streifen = alle(t, typ, zahl, wertRel);
                    kacheln = tag == TiffVerzeichnis.KACHELN;
                } else if (tag == TiffVerzeichnis.STREIFEN_BYTES || tag == TiffVerzeichnis.KACHEL_BYTES) {
                    laengen = alle(t, typ, zahl, wertRel);
                } else if (tag == 513) {
                    vorschau = erster(t, typ, wertRel);
                } else if (tag == 514) {
                    vorschauLaenge = erster(t, typ, wertRel);
                }
            } else if (o.art == EXIF && tag == 40965 && g > 0) {
                liste.add(new Offen(erster(t, typ, wertRel), "Interop-IFD", INTEROP));
            }
        }
        long weiter = o.rel + 2 + 12L * anzahl;
        byte[] v = t.bytes(weiter, 4);
        long naechstes = v == null ? 0 : t.zahl(v, 0, 4);
        if (v != null) {
            k.block(ebene, "n\u00e4chstes", t.basis + weiter, 4, 0, naechstes == 0 ? "kein weiteres Verzeichnis"
                    : "n\u00e4chstes Verzeichnis bei " + naechstes);
        }
        if (streifen != null && datei) {
            String art = kacheln ? "Kachel " : "Streifen ";
            for (int i = 0; i < streifen.length && i < MAX_STREIFEN; i++) {
                long len = laengen != null && i < laengen.length ? laengen[i] : 0;
                k.block(ebene, art + (i + 1), streifen[i], len, 0, len + " Byte Bilddaten");
            }
        }
        if (vorschau > 0 && vorschauLaenge > 0) {
            k.block(ebene, "Vorschaubild", t.basis + vorschau, vorschauLaenge, 0, "JPEG, " + vorschauLaenge + " Byte");
        }
        return naechstes;
    }

    private static long erster(Daten t, int typ, long rel) throws IOException {
        int g = TiffVerzeichnis.groesse(typ);
        byte[] b = g > 0 ? t.bytes(rel, g) : null;
        return b == null ? -1 : t.zahl(b, 0, g);
    }

    private static long[] alle(Daten t, int typ, long zahl, long rel) throws IOException {
        int g = TiffVerzeichnis.groesse(typ);
        int n = (int) Math.min(zahl, MAX_STREIFEN);
        byte[] b = g > 0 ? t.bytes(rel, n * g) : null;
        if (b == null) {
            return new long[0];
        }
        long[] w = new long[n];
        for (int i = 0; i < n; i++) {
            w[i] = t.zahl(b, i * g, g);
        }
        return w;
    }

    /** Der Wert eines Eintrags als kurzer Text. */
    private static String wert(Daten t, int tag, int typ, long zahl, long rel, int art) throws IOException {
        int g = TiffVerzeichnis.groesse(typ);
        if (typ == 2) {
            byte[] b = t.bytes(rel, (int) Math.min(zahl, 64));
            if (b == null) {
                return zahl + " Zeichen (au\u00dferhalb)";
            }
            StringBuilder sb = new StringBuilder("\"");
            for (byte x : b) {
                int c = x & 0xFF;
                if (c == 0) {
                    break;
                }
                sb.append(c >= 0x20 && c < 0x7F ? (char) c : '.');
            }
            return sb.append(zahl > 64 ? "\u2026\"" : "\"").toString();
        }
        if (typ == 7) {
            if ((tag == 36864 || tag == 40960 || art == INTEROP && tag == 2) && zahl == 4) {
                byte[] b = t.bytes(rel, 4);
                return b == null ? "4 Byte" : "\"" + new String(b, StandardCharsets.ISO_8859_1) + "\"";
            }
            return zahl + " Byte";
        }
        int zeigen = (int) Math.min(zahl, typ == 5 || typ == 10 ? 4 : 6);
        byte[] b = t.bytes(rel, zeigen * g);
        if (b == null) {
            return zahl + " \u00d7 " + typName(typ) + " (au\u00dferhalb)";
        }
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < zeigen; i++) {
            if (i > 0) {
                sb.append(", ");
            }
            int p = i * g;
            if (typ == 5 || typ == 10) {
                long z = t.zahl(b, p, 4);
                long nn = t.zahl(b, p + 4, 4);
                if (typ == 10) {
                    z = (int) z;
                    nn = (int) nn;
                }
                sb.append(nn == 0 ? z + "/0" : zahlText((double) z / nn));
            } else if (typ == 11) {
                sb.append(zahlText(Float.intBitsToFloat((int) t.zahl(b, p, 4))));
            } else if (typ == 12) {
                sb.append(zahlText(Double.longBitsToDouble(t.zahl(b, p, 8))));
            } else {
                long v = t.zahl(b, p, g);
                if (typ == 6) {
                    v = (byte) v;
                } else if (typ == 8) {
                    v = (short) v;
                } else if (typ == 9) {
                    v = (int) v;
                }
                sb.append(v);
            }
        }
        if (zahl > zeigen) {
            sb.append(", \u2026 (").append(zahl).append(')');
        }
        return sb.toString();
    }

    private static String zahlText(double d) {
        if (d == Math.rint(d) && Math.abs(d) < 1e15) {
            return Long.toString((long) d);
        }
        String s = String.format(Locale.ROOT, "%.6f", d);
        while (s.endsWith("0")) {
            s = s.substring(0, s.length() - 1);
        }
        return s;
    }

    static String typName(int typ) {
        switch (typ) {
            case 1: return "BYTE";
            case 2: return "ASCII";
            case 3: return "SHORT";
            case 4: return "LONG";
            case 5: return "RATIONAL";
            case 6: return "SBYTE";
            case 7: return "UNDEFINED";
            case 8: return "SSHORT";
            case 9: return "SLONG";
            case 10: return "SRATIONAL";
            case 11: return "FLOAT";
            case 12: return "DOUBLE";
            case 13: return "IFD";
            default: return "Typ " + typ;
        }
    }

    /** Name eines Tags nach TIFF 6.0, EXIF 2.3 und dem GPS-Verzeichnis; null = unbekannt. */
    static String tagName(int tag, int art) {
        if (art == GPS) {
            switch (tag) {
                case 0: return "GPSVersionID";
                case 1: return "GPSLatitudeRef";
                case 2: return "GPSLatitude";
                case 3: return "GPSLongitudeRef";
                case 4: return "GPSLongitude";
                case 5: return "GPSAltitudeRef";
                case 6: return "GPSAltitude";
                case 7: return "GPSTimeStamp";
                case 8: return "GPSSatellites";
                case 12: return "GPSSpeedRef";
                case 13: return "GPSSpeed";
                case 16: return "GPSImgDirectionRef";
                case 17: return "GPSImgDirection";
                case 18: return "GPSMapDatum";
                case 27: return "GPSProcessingMethod";
                case 29: return "GPSDateStamp";
                default: return null;
            }
        }
        if (art == INTEROP) {
            switch (tag) {
                case 1: return "InteroperabilityIndex";
                case 2: return "InteroperabilityVersion";
                default: return null;
            }
        }
        switch (tag) {
            case 254: return "NewSubfileType";
            case 256: return "ImageWidth";
            case 257: return "ImageLength";
            case 258: return "BitsPerSample";
            case 259: return "Compression";
            case 262: return "PhotometricInterpretation";
            case 266: return "FillOrder";
            case 270: return "ImageDescription";
            case 271: return "Make";
            case 272: return "Model";
            case 273: return "StripOffsets";
            case 274: return "Orientation";
            case 277: return "SamplesPerPixel";
            case 278: return "RowsPerStrip";
            case 279: return "StripByteCounts";
            case 282: return "XResolution";
            case 283: return "YResolution";
            case 284: return "PlanarConfiguration";
            case 296: return "ResolutionUnit";
            case 305: return "Software";
            case 306: return "DateTime";
            case 315: return "Artist";
            case 317: return "Predictor";
            case 320: return "ColorMap";
            case 322: return "TileWidth";
            case 323: return "TileLength";
            case 324: return "TileOffsets";
            case 325: return "TileByteCounts";
            case 330: return "SubIFDs";
            case 338: return "ExtraSamples";
            case 339: return "SampleFormat";
            case 513: return "JPEGInterchangeFormat";
            case 514: return "JPEGInterchangeFormatLength";
            case 529: return "YCbCrCoefficients";
            case 530: return "YCbCrSubSampling";
            case 531: return "YCbCrPositioning";
            case 532: return "ReferenceBlackWhite";
            case 700: return "XMP";
            case 33432: return "Copyright";
            case 33434: return "ExposureTime";
            case 33437: return "FNumber";
            case 34665: return "ExifIFD";
            case 34850: return "ExposureProgram";
            case 34853: return "GPSInfo";
            case 34855: return "ISOSpeedRatings";
            case 36864: return "ExifVersion";
            case 36867: return "DateTimeOriginal";
            case 36868: return "DateTimeDigitized";
            case 37121: return "ComponentsConfiguration";
            case 37377: return "ShutterSpeedValue";
            case 37378: return "ApertureValue";
            case 37380: return "ExposureBiasValue";
            case 37381: return "MaxApertureValue";
            case 37383: return "MeteringMode";
            case 37385: return "Flash";
            case 37386: return "FocalLength";
            case 37500: return "MakerNote";
            case 37510: return "UserComment";
            case 40960: return "FlashpixVersion";
            case 40961: return "ColorSpace";
            case 40962: return "PixelXDimension";
            case 40963: return "PixelYDimension";
            case 40965: return "InteroperabilityIFD";
            case 41495: return "SensingMethod";
            case 41728: return "FileSource";
            case 41729: return "SceneType";
            case 41985: return "CustomRendered";
            case 41986: return "ExposureMode";
            case 41987: return "WhiteBalance";
            case 41989: return "FocalLengthIn35mmFilm";
            case 41990: return "SceneCaptureType";
            case 42016: return "ImageUniqueID";
            case 42033: return "BodySerialNumber";
            case 42035: return "LensMake";
            case 42036: return "LensModel";
            default: return null;
        }
    }
}
