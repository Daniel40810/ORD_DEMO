package com.dan.ordx.metadaten;

import com.dan.ordx.Format;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Metadaten der Quelle fuer process (ab 0.7.0, Plan Stufe 7, Entscheidung 5):
 * EXIF, IPTC und XMP gehen in das Ergebnis mit, soweit das Zielformat sie
 * tragen kann. JPEG traegt alle drei, TIFF alle drei, PNG EXIF und XMP, GIF
 * nur XMP; BMP, PNM, TGA, Sun Raster und WBMP keins. Was nicht mitgeht, nennt
 * der Hinweis ORDX-0611.
 *
 * EXIF wird neu geschrieben (Byte-Reihenfolge des Ziels): aus dem ersten
 * Verzeichnis die beschreibenden Felder (ImageDescription, Make, Model,
 * Orientation, Aufloesung, Software, DateTime, Artist, Copyright), dazu die
 * Verzeichnisse EXIF (ohne MakerNote, PixelXDimension/PixelYDimension mit
 * den neuen Massen), Interoperabilitaet und GPS. Das Vorschaubild (zweites
 * Verzeichnis) faellt weg. In TIFF bleiben Aufloesung und Masse die des
 * Schreibers. IPTC und XMP gehen unveraendert mit; XMP in PNG und GIF als
 * UTF-8, in JPEG nur bis 65501 Byte.
 */
public final class Mitnahme {

    private static final int[] BESCHREIBEND = {270, 271, 272, 274, 282, 283, 296, 305, 306, 315, 33432};
    private static final int[] NUR_DATEI = {282, 283, 296};

    private final Fundstellen.Roh roh;

    private Mitnahme(Fundstellen.Roh roh) {
        this.roh = roh;
    }

    /** Liest die Metadaten der Quelle; null, wenn sie keine hat. Wirft nur bei Lesefehlern. */
    public static Mitnahme lesen(Quelle q, Format f) throws IOException {
        Fundstellen.Roh r = Fundstellen.lesen(q, f);
        if (r.leer()) {
            return null;
        }
        if (r.exifIstDatei) {
            // eine TIFF-Datei: EXIF nur, wenn es ausser den Bildangaben etwas zu tragen gibt
            boolean etwas = false;
            for (int t : BESCHREIBEND) {
                boolean nurDatei = false;
                for (int x : NUR_DATEI) {
                    nurDatei |= x == t;
                }
                etwas |= !nurDatei && r.exif0.feld(t) != null;
            }
            etwas |= r.exif0.feld(TiffStruktur.EXIF) != null || r.exif0.feld(TiffStruktur.GPS) != null;
            if (!etwas) {
                r.exif0 = null;
                r.exif = null;
            }
            if (r.leer()) {
                return null;
            }
        }
        return new Mitnahme(r);
    }

    /** "EXIF, IPTC, XMP" - was die Quelle hat. */
    public String arten() {
        return roh.arten();
    }

    /**
     * Setzt die Metadaten in die geschriebene Datei.
     *
     * @param nicht nimmt auf, was nicht mitgeht (Art und Grund)
     */
    public byte[] einbetten(byte[] d, Format ziel, int breite, int hoehe, List<String> nicht) {
        boolean jpeg = ziel == Format.JFIF;
        boolean tiff = ziel == Format.TIFF;
        boolean png = ziel == Format.PNGF;
        boolean gif = ziel == Format.GIFF;
        if (!(jpeg || tiff || png || gif)) {
            nicht.add(arten() + ": " + ziel.name() + " traegt keine Metadaten");
            return d;
        }
        byte[] xmp = roh.xmp;
        if (xmp != null && (png || gif)) {
            try {
                xmp = Xmp.alsUtf8(xmp);
            } catch (Metadatenfehler e) {
                nicht.add("XMP: " + e.getMessage());
                xmp = null;
            }
        }
        if (xmp != null && jpeg && xmp.length > Xmp.JPEG_GRENZE) {
            nicht.add("XMP: " + xmp.length + " Byte, JPEG traegt hoechstens " + Xmp.JPEG_GRENZE);
            xmp = null;
        }
        byte[] iim = roh.iim;
        if (iim != null && (png || gif)) {
            nicht.add("IPTC: " + ziel.name() + " traegt kein IPTC");
            iim = null;
        }
        if (iim != null && jpeg && iim.length + 12 > Einbetten.jpegPlatz(Fundstellen.PS_KOPF)) {
            nicht.add("IPTC: " + iim.length + " Byte, zu gross fuer ein APP13-Segment");
            iim = null;
        }
        boolean exifDa = roh.exif0 != null;
        if (exifDa && gif) {
            nicht.add("EXIF: GIFF traegt kein EXIF");
            exifDa = false;
        }
        try {
            if (tiff) {
                List<IfdSchreiber.Eintrag> neu = new ArrayList<IfdSchreiber.Eintrag>();
                boolean be = Einbetten.tiffBe(d);
                if (exifDa) {
                    IfdSchreiber.Knoten k = exif(be, breite, hoehe, true);
                    neu.addAll(k.eintraege);
                }
                if (iim != null) {
                    neu.add(IfdSchreiber.Eintrag.wert(TiffStruktur.IPTC, 7, iim.length, iim));
                }
                if (xmp != null) {
                    neu.add(IfdSchreiber.Eintrag.wert(TiffStruktur.XMP, 7, xmp.length, xmp));
                }
                return neu.isEmpty() ? d : Einbetten.tiff(d, neu);
            }
            byte[] exif = null;
            if (exifDa) {
                IfdSchreiber.Knoten k = exif(false, breite, hoehe, false);
                if (!k.leer()) {
                    exif = IfdSchreiber.block(k);
                    if (jpeg && exif.length > Einbetten.jpegPlatz(Fundstellen.EXIF_KOPF)) {
                        nicht.add("EXIF: " + exif.length + " Byte, zu gross fuer ein APP1-Segment");
                        exif = null;
                    }
                }
            }
            if (jpeg) {
                return Einbetten.jpeg(d, exif, iim, xmp, true);
            }
            if (png) {
                return Einbetten.png(d, exif, xmp, true);
            }
            return xmp == null ? d : Einbetten.gif(d, xmp, true);
        } catch (Metadatenfehler | IOException e) {
            nicht.add(arten() + ": " + e.getMessage());
            return d;
        }
    }

    /** Das erste Verzeichnis fuer das Ziel samt Unterverzeichnissen. */
    private IfdSchreiber.Knoten exif(boolean be, int breite, int hoehe, boolean fuerTiff) throws IOException {
        TiffStruktur t = roh.exif;
        TiffStruktur.Verzeichnis v0 = roh.exif0;
        IfdSchreiber.Knoten k = new IfdSchreiber.Knoten();
        for (int tag : BESCHREIBEND) {
            boolean nurDatei = false;
            for (int x : NUR_DATEI) {
                nurDatei |= x == tag;
            }
            if (fuerTiff && nurDatei) {
                continue;
            }
            kopieren(k, v0.feld(tag), be);
        }
        TiffStruktur.Verzeichnis exif = unter(t, v0, TiffStruktur.EXIF);
        if (exif != null) {
            IfdSchreiber.Knoten e = new IfdSchreiber.Knoten();
            for (TiffStruktur.Feld f : exif.felder) {
                if (f.tag != 37500 && f.tag != TiffStruktur.INTEROP && f.tag != 40962 && f.tag != 40963) {
                    kopieren(e, f, be);
                }
            }
            e.setzen(IfdSchreiber.Eintrag.wert(40962, 4, 1, IfdSchreiber.lang(breite, be)));
            e.setzen(IfdSchreiber.Eintrag.wert(40963, 4, 1, IfdSchreiber.lang(hoehe, be)));
            TiffStruktur.Verzeichnis io = unter(t, exif, TiffStruktur.INTEROP);
            if (io != null) {
                IfdSchreiber.Knoten i = new IfdSchreiber.Knoten();
                for (TiffStruktur.Feld f : io.felder) {
                    kopieren(i, f, be);
                }
                if (!i.leer()) {
                    e.setzen(IfdSchreiber.Eintrag.verweis(TiffStruktur.INTEROP, i));
                }
            }
            k.setzen(IfdSchreiber.Eintrag.verweis(TiffStruktur.EXIF, e));
        }
        TiffStruktur.Verzeichnis gps = unter(t, v0, TiffStruktur.GPS);
        if (gps != null) {
            IfdSchreiber.Knoten g = new IfdSchreiber.Knoten();
            for (TiffStruktur.Feld f : gps.felder) {
                kopieren(g, f, be);
            }
            if (!g.leer()) {
                k.setzen(IfdSchreiber.Eintrag.verweis(TiffStruktur.GPS, g));
            }
        }
        return k;
    }

    private static TiffStruktur.Verzeichnis unter(TiffStruktur t, TiffStruktur.Verzeichnis v, int tag)
            throws IOException {
        try {
            return t.unter(v, tag);
        } catch (Metadatenfehler e) {
            return null;
        }
    }

    private static void kopieren(IfdSchreiber.Knoten k, TiffStruktur.Feld f, boolean be) {
        if (f == null || f.wert == null || f.groesse() == 0) {
            return;
        }
        k.setzen(IfdSchreiber.Eintrag.wert(f.tag, f.typ, f.wert.length / f.groesse(), IfdSchreiber.umdrehen(f, be)));
    }
}
