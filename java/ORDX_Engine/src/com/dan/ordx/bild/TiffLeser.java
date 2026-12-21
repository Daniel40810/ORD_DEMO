package com.dan.ordx.bild;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import java.io.IOException;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

/**
 * TIFF 6.0 (klassisch, II und MM). STRUKTUR: Kette der Verzeichnisse (IFD)
 * = Seiten, Pflichtangaben der ersten Seite, Lage aller Streifen und Kacheln
 * innerhalb der Datei, EXIF-, GPS-Verzeichnis und XMP (Tag 700).
 * VOLL: Dekodieren aller Seiten mit TiffDekoder, Pixel-Pruefsumme der ersten.
 */
final class TiffLeser {

    private static final int MAX_SEITEN = 65535;

    private TiffLeser() {
    }

    static void lesen(Bildkontext k) throws IOException, Bildfehler {
        Leser l = k.leser();
        if (k.q.bytes(0, 1)[0] == 'M') {
            l.bigEndian();
        } else {
            l.littleEndian();
        }
        l.setzen(4);
        long ifd = l.u32();
        TiffBloecke.datei(k);
        List<TiffVerzeichnis.Seite> seiten = new ArrayList<TiffVerzeichnis.Seite>();
        Set<Long> gesehen = new HashSet<Long>();
        while (ifd != 0) {
            if (ifd < 8 || ifd + 2 > k.n) {
                throw new Bildfehler(seiten.isEmpty() ? Meldung.STRUKTUR_FEHLER : Meldung.DATEN_UNVOLLSTAENDIG,
                        "Verzeichnis " + (seiten.size() + 1) + " bei Byte " + ifd + " liegt ausserhalb der Datei")
                    .bei(Math.min(ifd, k.n));
            }
            if (!gesehen.add(ifd)) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Verzeichniskette laeuft im Kreis (Byte " + ifd + ")")
                    .bei(ifd);
            }
            if (seiten.size() >= MAX_SEITEN) {
                throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "mehr als " + MAX_SEITEN + " Seiten");
            }
            TiffVerzeichnis.Seite s = verzeichnis(k, l, ifd, seiten.size() + 1);
            seiten.add(s);
            ifd = s.naechste;
        }
        if (seiten.isEmpty()) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "kein Verzeichnis (IFD)");
        }

        TiffVerzeichnis.Seite erste = seiten.get(0);
        long w = TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.BREITE, -1);
        long h = TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.HOEHE, -1);
        if (w < 0 || h < 0) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Pflichtangabe ImageWidth/ImageLength fehlt");
        }
        k.masse(w, h);
        k.einzelbilder(seiten.size());
        int kompr = (int) TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.KOMPRESSION, 1);
        k.kompression(TiffVerzeichnis.kompression(kompr, (int) TiffVerzeichnis.zahl(l, erste, TiffVerzeichnis.PRAEDIKTOR, 1)));
        k.inhalt(inhalt(l, erste));

        for (TiffVerzeichnis.Seite s : seiten) {
            datenPruefen(k, l, s);
        }

        TiffVerzeichnis.Eintrag exif = erste.tags.get(TiffVerzeichnis.EXIF);
        if (exif != null) {
            k.exif(true);
            long off = TiffVerzeichnis.wert(l, exif, 0);
            if (off < 8 || off + 2 > k.n) {
                k.befund(Meldung.METADATEN_FEHLER, "EXIF-Verzeichnis ausserhalb der Datei");
            }
        }
        TiffVerzeichnis.Eintrag gps = erste.tags.get(TiffVerzeichnis.GPS);
        if (gps != null) {
            long off = TiffVerzeichnis.wert(l, gps, 0);
            if (off < 8 || off + 2 > k.n) {
                k.befund(Meldung.METADATEN_FEHLER, "GPS-Verzeichnis ausserhalb der Datei");
            } else {
                l.setzen(off);
                k.gps(l.u16() > 0);
            }
        }
        TiffVerzeichnis.Eintrag xmp = erste.tags.get(TiffVerzeichnis.XMP);
        if (xmp != null) {
            k.xmp(true);
            long laenge = xmp.anzahl * TiffVerzeichnis.groesse(xmp.typ);
            if (xmp.pos + laenge > k.n || laenge > 16L * 1024 * 1024) {
                k.befund(Meldung.METADATEN_FEHLER, "XMP-Paket ausserhalb der Datei");
            } else {
                byte[] b = k.bytes(xmp.pos, (int) laenge);
                k.gps(Metadaten.gpsInXmp(b, 0, b.length));
            }
        }

        if (k.voll && k.dekodierbar()) {
            k.imDekoder = true;
            for (TiffVerzeichnis.Seite s : seiten) {
                // Pixel der gewuenschten Seite: fuer die Pruefsumme die erste, fuer
                // die Bildwerkstatt (ab 0.5.0) die mit page=n gewaehlte
                TiffDekoder.seite(k, l, s, s.nummer - 1 == k.seite() && k.pixelGewuenscht());
            }
            k.imDekoder = false;
        }
    }

    /** Liest ein Verzeichnis: Eintraege und Verweis auf das naechste. */
    private static TiffVerzeichnis.Seite verzeichnis(Bildkontext k, Leser l, long ifd, int nummer) throws IOException, Bildfehler {
        l.setzen(ifd);
        int anzahl = l.u16();
        if (ifd + 2 + 12L * anzahl + 4 > k.n) {
            throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                    "Verzeichnis " + nummer + " (" + anzahl + " Eintraege) endet hinter dem Dateiende").bei(ifd);
        }
        TiffVerzeichnis.Seite s = new TiffVerzeichnis.Seite(nummer);
        for (int i = 0; i < anzahl; i++) {
            long p = ifd + 2 + 12L * i;
            l.setzen(p);
            int tag = l.u16();
            int typ = l.u16();
            long n = l.u32();
            int g = TiffVerzeichnis.groesse(typ);
            long wertPos;
            if (g == 0) {
                continue;               // unbekannter Typ: Eintrag wird uebergangen (TIFF 6.0)
            }
            if (n * g <= 4) {
                wertPos = p + 8;
            } else {
                wertPos = l.u32();
                if (wertPos + n * g > k.n) {
                    if (tag == TiffVerzeichnis.STREIFEN || tag == TiffVerzeichnis.STREIFEN_BYTES || tag == TiffVerzeichnis.KACHELN || tag == TiffVerzeichnis.KACHEL_BYTES
                            || tag == TiffVerzeichnis.BITS || tag == TiffVerzeichnis.FARBTABELLE) {
                        throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG,
                                "Werte von Tag " + tag + " (Seite " + nummer + ") liegen hinter dem Dateiende").bei(p);
                    }
                    k.befundBei(p, Meldung.METADATEN_FEHLER, "Werte von Tag " + tag + " (Seite " + nummer
                            + ") liegen hinter dem Dateiende");
                    continue;
                }
            }
            s.tags.put(tag, new TiffVerzeichnis.Eintrag(typ, n, wertPos));
        }
        l.setzen(ifd + 2 + 12L * anzahl);
        s.naechste = l.u32();
        return s;
    }






    private static String inhalt(Leser l, TiffVerzeichnis.Seite s) throws IOException {
        int spp = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KANAELE, 1);
        int bits = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.BITS, 1);
        int fm = (int) TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.FARBMODELL, spp >= 3 ? 2 : 1);
        boolean alpha = TiffVerzeichnis.alpha(l, s, spp, fm);
        if (fm == 0 || fm == 1) {
            return alpha ? Inhalt.grauAlpha(2 * bits) : Inhalt.grau(bits);
        }
        if (fm == 2 || fm == 6) {
            return alpha ? Inhalt.rgba(4 * bits) : Inhalt.rgb(3 * bits);
        }
        if (fm == 3) {
            TiffVerzeichnis.Eintrag t = s.tags.get(TiffVerzeichnis.FARBTABELLE);
            int anzahl = 1 << Math.min(bits, 16);
            int[] pal = null;
            if (t != null && t.anzahl >= 3L * anzahl && anzahl <= 256) {
                pal = new int[anzahl];
                for (int i = 0; i < anzahl; i++) {
                    int r = (int) TiffVerzeichnis.wert(l, t, i) >> 8;
                    int g = (int) TiffVerzeichnis.wert(l, t, anzahl + i) >> 8;
                    int b = (int) TiffVerzeichnis.wert(l, t, 2 * anzahl + i) >> 8;
                    pal[i] = (r << 16) | (g << 8) | b;
                }
            }
            return Inhalt.lut(bits, pal, anzahl, Inhalt.KEINE_TRANSPARENZ);
        }
        if (fm == 5) {
            return Inhalt.cmyk(spp * bits);
        }
        return null;
    }


    /** Streifen oder Kacheln einer Seite muessen in der Datei liegen. */
    private static void datenPruefen(Bildkontext k, Leser l, TiffVerzeichnis.Seite s) throws IOException, Bildfehler {
        boolean kacheln = s.tags.containsKey(TiffVerzeichnis.KACHELN);
        TiffVerzeichnis.Eintrag off = s.tags.get(kacheln ? TiffVerzeichnis.KACHELN : TiffVerzeichnis.STREIFEN);
        TiffVerzeichnis.Eintrag len = s.tags.get(kacheln ? TiffVerzeichnis.KACHEL_BYTES : TiffVerzeichnis.STREIFEN_BYTES);
        if (off == null) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + " ohne "
                    + (kacheln ? "TileOffsets" : "StripOffsets"));
        }
        long[] o = TiffVerzeichnis.werte(l, off);
        long[] n = len == null ? null : TiffVerzeichnis.werte(l, len);
        if (n == null && TiffVerzeichnis.zahl(l, s, TiffVerzeichnis.KOMPRESSION, 1) != 1) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + " ohne "
                    + (kacheln ? "TileByteCounts" : "StripByteCounts"));
        }
        if (n != null && n.length != o.length) {
            throw new Bildfehler(Meldung.STRUKTUR_FEHLER, "Seite " + s.nummer + ": " + o.length + " Verweise, "
                    + n.length + " Laengen");
        }
        for (int i = 0; i < o.length; i++) {
            long ende = o[i] + (n == null ? 0 : n[i]);
            if (o[i] > k.n || ende > k.n) {
                throw new Bildfehler(Meldung.DATEN_UNVOLLSTAENDIG, (kacheln ? "Kachel " : "Streifen ") + (i + 1)
                        + " von Seite " + s.nummer + " endet hinter dem Dateiende (Byte " + ende + ")")
                    .bei(Math.min(o[i], k.n));
            }
        }
    }
}
