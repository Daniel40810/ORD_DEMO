package com.dan.ordx.film;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.ton.Abtastwerte;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

/**
 * QuickTime und MP4 (ISO-Basisformat, Big-Endian): Atome mit 32- oder
 * 64-Bit-Laenge; moov mit mvhd, je Spur trak (tkhd, edts, mdia mit mdhd,
 * hdlr und der Beispieltabelle stsd, stts, stsc, stsz, stco/co64), udta mit
 * QuickTime-Texten (\u00a9nam ...) oder iTunes-Metadaten (meta/ilst). mdat darf vor
 * oder hinter moov stehen.
 *
 * Aus stsc, stco/co64 und stsz entsteht die Lage jedes Einzelbilds und jedes
 * Tonblocks; jeder muss in der Datei liegen (sonst FEHLER, F16).
 *
 * Kompression: FourCC aus stsd unveraendert ("jpeg", "raw ", "mp4v" ...), wie
 * bei Oracle. Bildrate aus stts (Zeitbasis/Dauer je Bild), Dauer aus mvhd.
 */
final class AtomLeser {

    private static final int MAX_TIEFE = 12;

    private AtomLeser() {
    }

    /** Eine Spur (trak). */
    static final class Spur {
        String handler;
        long zeitbasis;
        long dauer;
        String format;
        int breite;
        int hoehe;
        int tiefe;
        long hres;
        int esdsObjekttyp = -1;
        int tonVersion;
        int kanaele;
        int bits;
        long rate;
        long bytesJeRahmen;
        long lpcmFlags = -1;
        List<long[]> stts = new ArrayList<long[]>();
        List<long[]> stsc = new ArrayList<long[]>();
        long[] chunks = new long[0];
        long stszGroesse;
        long[] groessen;
        long anzahl;
        int edits;
        /** Stellen fuer Befunde (ab 0.4.1, nur fuer den Beobachter): erste Eintraege von stco/co64 und stsz. */
        long chunksPos = -1;
        int chunksBreite = 4;
        long stszPos = -1;
    }

    /** Zustand des Lesens. */
    static final class Lauf {
        long filmZeitbasis;
        long filmDauer = -1;
        boolean moov;
        final List<Spur> spuren = new ArrayList<Spur>();
        boolean udtaText;
        boolean ilst;
        boolean macRoman;
    }

    static void lesen(Filmkontext k) throws IOException, Filmfehler {
        Leser l = k.leser().bigEndian();
        Lauf lauf = new Lauf();
        long pos = 0;
        long letztesEnde = 0;
        while (pos + 8 <= k.n) {
            l.setzen(pos);
            long groesse = l.u32();
            String typ = l.kennung();
            long kopf = 8;
            if (groesse == 1) {
                groesse = u64(l);
                kopf = 16;
            } else if (groesse == 0) {
                groesse = k.n - pos;
            }
            if (groesse < kopf || !k.kennung(pos + 4)) {
                if (lauf.moov) {
                    k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos
                                + " (uebergangen)");
                    break;
                }
                throw new Filmfehler(Meldung.FILM_STRUKTUR, "Atom an Stelle " + pos + " ungueltig").bei(pos);
            }
            long ende = pos + groesse;
            if (k.beobachtet()) {
                melden(k, 0, typ, pos, groesse, (int) kopf);
            }
            if (ende > k.n) {
                if (typ.equals("moov")) {
                    throw new Filmfehler(Meldung.FILM_KOPF, "moov reicht ueber das Dateiende").bei(pos);
                }
                k.befundBei(pos, Meldung.CONTAINER_LAENGE, "Atom '" + typ + "' reicht " + (ende - k.n)
                         + " Byte ueber das Dateiende");
            }
            if (typ.equals("moov")) {
                lauf.moov = true;
                moov(k, l, lauf, pos + kopf, Math.min(ende, k.n));
            }
            letztesEnde = Math.min(ende, k.n);
            pos = ende;
        }
        if (!lauf.moov) {
            throw new Filmfehler(Meldung.FILM_KOPF, "moov fehlt");
        }
        k.kopfGelesen = true;
        auswerten(k, lauf);
        if (k.beobachtet()) {
            for (int i = 0; i < k.bilder.size(); i++) {
                long[] b = k.bilder.get(i);
                k.block(1, "Bild " + (i + 1), b[0], b[1], 0, "Einzelbild " + (i + 1) + ", " + b[1] + " Byte");
            }
            for (int i = 0; i < k.tonBloecke.size(); i++) {
                long[] b = k.tonBloecke.get(i);
                k.block(1, "Ton " + (i + 1), b[0], b[1], 0, "Tonblock " + (i + 1) + ", " + b[1] + " Byte");
            }
        }
    }

    private static long u64(Leser l) throws IOException {
        long hi = l.u32();
        long lo = l.u32();
        return hi << 32 | lo;
    }

    /** Kinder eines Containers: {Position Inhalt, Ende, Kennung als long} je Atom. */
    private static List<Object[]> kinder(Filmkontext k, Leser l, long start, long ende, int ebene)
            throws IOException {
        List<Object[]> liste = new ArrayList<Object[]>();
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            long groesse = l.u32();
            String typ = l.kennung();
            long kopf = 8;
            if (groesse == 1) {
                groesse = u64(l);
                kopf = 16;
            } else if (groesse == 0) {
                groesse = ende - pos;
            }
            if (groesse < kopf || pos + groesse > ende) {
                k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "Atom '" + typ + "' an Stelle " + pos
                         + " passt nicht in den umgebenden Block (uebergangen)");
                break;
            }
            if (ebene >= 0 && k.beobachtet()) {
                melden(k, ebene, typ, pos, groesse, (int) kopf);
            }
            liste.add(new Object[] {typ, pos + kopf, pos + groesse});
            pos += groesse;
        }
        return liste;
    }

    private static void moov(Filmkontext k, Leser l, Lauf lauf, long start, long ende) throws IOException {
        for (Object[] a : kinder(k, l, start, ende, 1)) {
            String typ = (String) a[0];
            long s = (Long) a[1];
            long e = (Long) a[2];
            if (typ.equals("mvhd")) {
                l.setzen(s);
                int version = l.u8();
                l.ueberspringen(3);
                if (version == 1) {
                    l.ueberspringen(16);
                    lauf.filmZeitbasis = l.u32();
                    lauf.filmDauer = u64(l);
                } else {
                    l.ueberspringen(8);
                    lauf.filmZeitbasis = l.u32();
                    lauf.filmDauer = l.u32();
                }
            } else if (typ.equals("trak")) {
                Spur sp = new Spur();
                trak(k, l, lauf, sp, s, e, 0);
                lauf.spuren.add(sp);
            } else if (typ.equals("udta")) {
                udta(k, l, lauf, s, e, 2);
            } else if (typ.equals("meta")) {
                meta(k, l, lauf, s, e, 2);
            }
        }
    }

    /** trak und seine Unterbloecke (mdia, minf, stbl) rekursiv. */
    private static void trak(Filmkontext k, Leser l, Lauf lauf, Spur sp, long start, long ende, int tiefe)
            throws IOException {
        if (tiefe > MAX_TIEFE) {
            return;
        }
        for (Object[] a : kinder(k, l, start, ende, 2 + tiefe)) {
            String typ = (String) a[0];
            long s = (Long) a[1];
            long e = (Long) a[2];
            if (typ.equals("mdia") || typ.equals("minf") || typ.equals("stbl") || typ.equals("edts")) {
                trak(k, l, lauf, sp, s, e, tiefe + 1);
            } else if (typ.equals("tkhd")) {
                l.setzen(s);
                int version = l.u8();
                l.ueberspringen(3 + (version == 1 ? 32 : 20) + 8 + 8 + 36);
                if (l.pos() + 8 <= e) {
                    if (sp.breite == 0) {
                        sp.breite = (int) (l.u32() >> 16);
                        sp.hoehe = (int) (l.u32() >> 16);
                    }
                }
            } else if (typ.equals("elst")) {
                l.setzen(s + 4);
                sp.edits = (int) l.u32();
            } else if (typ.equals("mdhd")) {
                l.setzen(s);
                int version = l.u8();
                l.ueberspringen(3);
                if (version == 1) {
                    l.ueberspringen(16);
                    sp.zeitbasis = l.u32();
                    sp.dauer = u64(l);
                } else {
                    l.ueberspringen(8);
                    sp.zeitbasis = l.u32();
                    sp.dauer = l.u32();
                }
            } else if (typ.equals("hdlr")) {
                l.setzen(s + 8);
                String h = l.kennung();
                if (sp.handler == null || !sp.handler.equals("vide") && !sp.handler.equals("soun")) {
                    sp.handler = h;
                }
            } else if (typ.equals("stsd")) {
                stsd(k, l, sp, s, e, 3 + tiefe);
            } else if (typ.equals("stts")) {
                l.setzen(s + 4);
                long m = l.u32();
                for (long i = 0; i < m && l.pos() + 8 <= e; i++) {
                    sp.stts.add(new long[] {l.u32(), l.u32()});
                }
            } else if (typ.equals("stsc")) {
                l.setzen(s + 4);
                long m = l.u32();
                for (long i = 0; i < m && l.pos() + 12 <= e; i++) {
                    sp.stsc.add(new long[] {l.u32(), l.u32(), l.u32()});
                }
            } else if (typ.equals("stsz")) {
                sp.stszPos = s - 8;
                l.setzen(s + 4);
                sp.stszGroesse = l.u32();
                sp.anzahl = l.u32();
                if (sp.stszGroesse == 0) {
                    int m = (int) Math.min(sp.anzahl, (e - l.pos()) / 4);
                    sp.groessen = new long[m];
                    for (int i = 0; i < m; i++) {
                        sp.groessen[i] = l.u32();
                    }
                }
            } else if (typ.equals("stco") || typ.equals("co64")) {
                l.setzen(s + 4);
                int breite = typ.equals("co64") ? 8 : 4;
                sp.chunksPos = s + 8;
                sp.chunksBreite = breite;
                int m = (int) Math.min(l.u32(), (e - l.pos()) / breite);
                sp.chunks = new long[m];
                for (int i = 0; i < m; i++) {
                    sp.chunks[i] = breite == 8 ? u64(l) : l.u32();
                }
            } else if (typ.equals("udta")) {
                udta(k, l, lauf, s, e, 3 + tiefe);
            }
        }
    }

    /** Erste Beschreibung in stsd (Bild oder Ton). */
    private static void stsd(Filmkontext k, Leser l, Spur sp, long start, long ende, int ebene) throws IOException {
        l.setzen(start + 4);
        long m = l.u32();
        if (m < 1 || l.pos() + 16 > ende) {
            return;
        }
        long epos = l.pos();
        long egroesse = l.u32();
        sp.format = l.kennung();
        long eEnde = Math.min(epos + egroesse, ende);
        if (k.beobachtet()) {
            k.block(ebene, "'" + sp.format + "'", epos, egroesse, 8, "Beschreibung: " + ("vide".equals(sp.handler)
                    ? "Bildformat" : "soun".equals(sp.handler) ? "Tonformat" : "Format") + " '" + sp.format + "'");
        }
        l.setzen(epos + 16);
        if ("vide".equals(sp.handler)) {
            if (epos + 86 > eEnde) {
                return;
            }
            l.ueberspringen(16);
            sp.breite = l.u16();
            sp.hoehe = l.u16();
            sp.hres = l.u32();
            l.u32();
            l.u32();
            l.u16();
            l.ueberspringen(32);
            sp.tiefe = l.u16();
            l.u16();
            // Unteratome der Bildbeschreibung (esds fuer mp4v)
            for (Object[] a : kinder(k, l, epos + 86, eEnde, ebene + 1)) {
                if ("esds".equals(a[0])) {
                    sp.esdsObjekttyp = objekttyp(k.q.bytes((Long) a[1], (int) Math.min((Long) a[2] - (Long) a[1], 256)));
                }
            }
        } else if ("soun".equals(sp.handler)) {
            if (epos + 36 > eEnde) {
                return;
            }
            sp.tonVersion = l.u16();
            l.u16();
            l.u32();
            sp.kanaele = l.u16();
            sp.bits = l.u16();
            l.u16();
            l.u16();
            sp.rate = l.u32() >> 16;
            if (sp.tonVersion == 1 && l.pos() + 16 <= eEnde) {
                l.u32();
                l.u32();
                sp.bytesJeRahmen = l.u32();
            } else if (sp.tonVersion == 2 && l.pos() + 36 <= eEnde) {
                l.u32();
                sp.rate = Math.round(Double.longBitsToDouble(u64(l)));
                sp.kanaele = (int) l.u32();
                l.u32();
                sp.bits = (int) l.u32();
                sp.lpcmFlags = l.u32();
                sp.bytesJeRahmen = l.u32();
            }
        }
    }

    /** objectTypeIndication aus einem esds-Atom (ES_Descriptor -> DecoderConfigDescriptor). */
    private static int objekttyp(byte[] b) {
        int p = 4;
        while (p < b.length) {
            int tag = b[p++] & 0xFF;
            int len = 0;
            for (int i = 0; i < 4 && p < b.length; i++) {
                int c = b[p++] & 0xFF;
                len = (len << 7) | (c & 0x7F);
                if ((c & 0x80) == 0) {
                    break;
                }
            }
            if (tag == 0x03) {
                if (p + 3 > b.length) {
                    return -1;
                }
                int flags = b[p + 2] & 0xFF;
                p += 3;
                if ((flags & 0x80) != 0) {
                    p += 2;
                }
                if ((flags & 0x40) != 0 && p < b.length) {
                    p += 1 + (b[p] & 0xFF);
                }
                if ((flags & 0x20) != 0) {
                    p += 2;
                }
            } else if (tag == 0x04) {
                return p < b.length ? b[p] & 0xFF : -1;
            } else {
                p += len;
            }
        }
        return -1;
    }

    /** udta: QuickTime-Texte (\u00a9xxx) und meta/ilst. */
    private static void udta(Filmkontext k, Leser l, Lauf lauf, long start, long ende, int ebene)
            throws IOException {
        for (Object[] a : kinder(k, l, start, ende, ebene)) {
            String typ = (String) a[0];
            long s = (Long) a[1];
            long e = (Long) a[2];
            if (typ.equals("meta")) {
                meta(k, l, lauf, s, e, ebene + 1);
            } else if (typ.charAt(0) == '\u00a9' && e - s >= 4) {
                byte[] b = k.q.bytes(s, (int) Math.min(e - s, 1 << 16));
                int p = 0;
                while (p + 4 <= b.length) {
                    int len = ((b[p] & 0xFF) << 8) | (b[p + 1] & 0xFF);
                    int sprache = ((b[p + 2] & 0xFF) << 8) | (b[p + 3] & 0xFF);
                    if (p + 4 + len > b.length) {
                        k.befundBei(s + p, Meldung.FILM_METADATEN, "Text in '" + typ + "' reicht ueber das Atomende");
                        break;
                    }
                    byte[] t = java.util.Arrays.copyOfRange(b, p + 4, p + 4 + len);
                    boolean mac = sprache < 0x400 && sprache != 0;
                    lauf.macRoman |= mac;
                    String text = mac ? macRoman(t) : new String(t, StandardCharsets.UTF_8);
                    feld(k, lauf, "QT-UDTA", typ, text.trim());
                    lauf.udtaText = true;
                    p += 4 + len;
                }
            }
        }
    }

    /** meta (mit oder ohne Versionsfeld) mit hdlr und ilst. */
    private static void meta(Filmkontext k, Leser l, Lauf lauf, long start, long ende, int ebene)
            throws IOException {
        long s = start;
        l.setzen(start + 4);
        if (start + 8 <= ende && !l.kennung().equals("hdlr")) {
            s = start + 4;               // Full-Box (ISO): Version und Flags
        }
        for (Object[] a : kinder(k, l, s, ende, ebene)) {
            if (!"ilst".equals(a[0])) {
                continue;
            }
            for (Object[] item : kinder(k, l, (Long) a[1], (Long) a[2], ebene + 1)) {
                for (Object[] d : kinder(k, l, (Long) item[1], (Long) item[2], ebene + 2)) {
                    if (!"data".equals(d[0]) || (Long) d[2] - (Long) d[1] < 8) {
                        continue;
                    }
                    long ds = (Long) d[1];
                    l.setzen(ds);
                    long typNr = l.u32() & 0xFFFFFF;
                    byte[] t = k.q.bytes(ds + 8, (int) Math.min((Long) d[2] - ds - 8, 1 << 16));
                    if (typNr == 1) {
                        feld(k, lauf, "MP4-ILST", (String) item[0], new String(t, StandardCharsets.UTF_8).trim());
                        lauf.ilst = true;
                    }
                }
            }
        }
    }

    private static String name(String typ) {
        String[][] n = {{"nam", "titel"}, {"ART", "kuenstler"}, {"alb", "album"}, {"cmt", "kommentar"},
            {"day", "datum"}, {"xyz", "ort"}, {"key", "schlagworte"}, {"cpy", "rechte"}, {"swr", "software"},
            {"too", "software"}, {"des", "beschreibung"}, {"gen", "genre"}, {"wrt", "autor"}};
        String kurz = typ.length() == 4 ? typ.substring(1) : typ;
        for (String[] e : n) {
            if (e[0].equals(kurz)) {
                return e[1];
            }
        }
        return null;
    }

    private static void feld(Filmkontext k, Lauf lauf, String quelle, String typ, String text) {
        String id = typ.charAt(0) == '\u00a9' ? "(c)" + typ.substring(1) : typ;
        k.e.metadatum(quelle, id, name(typ), text);
        if (typ.endsWith("xyz")) {
            k.gps = true;
            String[] g = iso6709(text);
            if (g != null) {
                k.e.metadatum(quelle, id, "breite", g[0]);
                k.e.metadatum(quelle, id, "laenge", g[1]);
            }
        }
    }

    /** Ort nach ISO 6709 (+54.1270+008.8590/): Breite und Laenge als Text, null wenn nicht lesbar. */
    static String[] iso6709(String s) {
        java.util.regex.Matcher m = java.util.regex.Pattern
            .compile("^([+-]\\d+(?:\\.\\d+)?)([+-]\\d+(?:\\.\\d+)?)").matcher(s.trim());
        if (!m.find()) {
            return null;
        }
        return new String[] {m.group(1), m.group(2)};
    }

    /** Mac Roman (QuickTime-Texte mit Mac-Sprachcode): Bereich 0x80-0xFF ueber eine Tabelle. */
    private static String macRoman(byte[] b) {
        String hoch = "\u00c4\u00c5\u00c7\u00c9\u00d1\u00d6\u00dc\u00e1\u00e0\u00e2\u00e4\u00e3\u00e5\u00e7\u00e9"
            + "\u00e8\u00ea\u00eb\u00ed\u00ec\u00ee\u00ef\u00f1\u00f3\u00f2\u00f4\u00f6\u00f5\u00fa\u00f9\u00fb"
            + "\u00fc\u2020\u00b0\u00a2\u00a3\u00a7\u2022\u00b6\u00df\u00ae\u00a9\u2122\u00b4\u00a8\u2260\u00c6"
            + "\u00d8\u221e\u00b1\u2264\u2265\u00a5\u00b5\u2202\u2211\u220f\u03c0\u222b\u00aa\u00ba\u03a9\u00e6"
            + "\u00f8\u00bf\u00a1\u00ac\u221a\u0192\u2248\u2206\u00ab\u00bb\u2026\u00a0\u00c0\u00c3\u00d5\u0152"
            + "\u0153\u2013\u2014\u201c\u201d\u2018\u2019\u00f7\u25ca\u00ff\u0178\u2044\u20ac\u2039\u203a\ufb01"
            + "\ufb02\u2021\u00b7\u201a\u201e\u2030\u00c2\u00ca\u00c1\u00cb\u00c8\u00cd\u00ce\u00cf\u00cc\u00d3"
            + "\u00d4\uf8ff\u00d2\u00da\u00db\u00d9\u0131\u02c6\u02dc\u00af\u02d8\u02d9\u02da\u00b8\u02dd\u02db"
            + "\u02c7";
        StringBuilder sb = new StringBuilder(b.length);
        for (byte x : b) {
            int c = x & 0xFF;
            sb.append(c < 0x80 ? (char) c : hoch.charAt(c - 0x80));
        }
        return sb.toString();
    }

    // ------------------------------------------------------------ Auswerten

    /** Werte je Block (chunk) aus stsc. */
    private static long werteJeBlock(Spur sp, int block) {
        long w = 0;
        for (long[] e : sp.stsc) {
            if (e[0] <= block) {
                w = e[1];
            } else {
                break;
            }
        }
        return w;
    }

    /**
     * Lage aller Samples einer Spur: bei Bildspuren je Sample, bei Tonspuren
     * je Block (zusammenhaengend). Wirft, wenn ein Block hinter dem Dateiende endet.
     */
    private static List<long[]> lage(Filmkontext k, Spur sp, boolean jeSample, long rahmenBytes)
            throws Filmfehler {
        List<long[]> l = new ArrayList<long[]>();
        long sample = 0;
        for (int c = 0; c < sp.chunks.length && sample < sp.anzahl; c++) {
            long w = werteJeBlock(sp, c + 1);
            long pos = sp.chunks[c];
            long blockStart = pos;
            for (long i = 0; i < w && sample < sp.anzahl; i++) {
                long g = sp.stszGroesse != 0 ? sp.stszGroesse : sample < sp.groessen.length
                         ? sp.groessen[(int) sample] : 0;
                if (rahmenBytes > 0 && sp.stszGroesse == 1) {
                    g = rahmenBytes;
                }
                if (jeSample) {
                    l.add(new long[] {pos, g});
                }
                pos += g;
                sample++;
            }
            if (!jeSample) {
                l.add(new long[] {blockStart, pos - blockStart});
            }
            if (pos > k.n) {
                throw new Filmfehler(Meldung.VERWEIS_HINTER_ENDE, "Spur '" + sp.handler + "', Block " + (c + 1)
                                     + " endet bei Byte " + pos + ", Datei hat " + k.n + " Byte")
                    .bei(sp.chunksPos < 0 ? -1 : sp.chunksPos + (long) c * sp.chunksBreite);
            }
        }
        if (sample < sp.anzahl) {
            k.befundBei(sp.stszPos, Meldung.FILM_KOPF_ABWEICHUNG, "Spur '" + sp.handler + "': stsz nennt " + sp.anzahl
                     + " Samples, die Bloecke fassen " + sample);
        }
        return l;
    }

    private static void auswerten(Filmkontext k, Lauf lauf) throws Filmfehler {
        Spur bild = null;
        Spur ton = null;
        for (Spur s : lauf.spuren) {
            if ("vide".equals(s.handler) && bild == null) {
                bild = s;
            } else if ("soun".equals(s.handler) && ton == null) {
                ton = s;
            }
        }
        // Metadaten
        if (lauf.ilst) {
            k.metadaten = "MP4-ILST";
        } else if (lauf.udtaText) {
            k.metadaten = "QT-UDTA";
        }
        if (k.metadaten != null) {
            // QuickTime-Texte mit ISO-Sprachcode und iTunes-Daten vom Typ 1 sind UTF-8
            k.zeichensatz = lauf.macRoman ? "x-MacRoman" : "UTF-8";
        }

        // Dauer: mvhd, sonst die erste Spur
        if (lauf.filmDauer >= 0 && lauf.filmZeitbasis > 0) {
            k.dauerZaehler = lauf.filmDauer;
            k.dauerNenner = lauf.filmZeitbasis;
        } else if (bild != null && bild.zeitbasis > 0) {
            k.dauerZaehler = bild.dauer;
            k.dauerNenner = bild.zeitbasis;
        }

        if (bild != null) {
            k.bildspur = true;
            k.kompression = bild.format;
            k.breite = bild.breite;
            k.hoehe = bild.hoehe;
            int tiefe = bild.tiefe > 32 ? bild.tiefe - 32 : bild.tiefe;
            k.farbtiefe = bild.tiefe;
            k.farben = Filmkontext.farbenAus(tiefe);
            k.aufloesung = bild.hres > 0 ? Integer.valueOf((int) (bild.hres >> 16)) : null;
            List<long[]> b = lage(k, bild, true, 0);
            k.bilder.addAll(b);
            for (long[] x : b) {
                k.nutzBytes += x[1];
            }
            if (bild.stts.size() == 1 && bild.stts.get(0)[1] > 0) {
                k.rate = bild.zeitbasis;
                k.scale = bild.stts.get(0)[1];
            } else if (bild.dauer > 0) {
                k.rate = (long) k.bilder.size() * bild.zeitbasis;
                k.scale = bild.dauer;
            }
            String f = bild.format == null ? "" : bild.format;
            if (f.equals("jpeg") || f.equals("mjpa") || f.equals("mp4v") && bild.esdsObjekttyp == 0x6C) {
                k.bildDekoder = Filmkontext.JPEG;
            } else if (f.equals("raw ") && bild.tiefe == 24) {
                k.bildDekoder = Filmkontext.RAW;
            } else {
                k.ohneBildDekoder = "Kompression '" + f + "'"
                    + (bild.esdsObjekttyp >= 0 ? " (Objekttyp 0x" + Integer.toHexString(bild.esdsObjekttyp) + ")" : "")
                    + " hat keinen Dekoder in ORDX";
            }
        }
        if (ton != null) {
            k.ton = true;
            String f = ton.format == null ? "    " : ton.format;
            String fl = f.toLowerCase(Locale.ROOT);
            k.tonKanaele = ton.kanaele;
            k.tonRate = ton.rate;
            k.tonBits = ton.bits > 0 ? Integer.valueOf(ton.bits) : null;
            k.tonKompression = f.trim().toUpperCase(Locale.ROOT);
            int bytes = (ton.bits + 7) / 8;
            int d = Abtastwerte.KEINE;
            if (fl.equals("twos") || fl.equals("none")) {
                k.tonKodierung = "PCM_SIGNED";
                d = bytes == 1 ? Abtastwerte.S8 : bytes == 2 ? Abtastwerte.S16BE : bytes == 3 ? Abtastwerte.S24BE
                    : bytes == 4 ? Abtastwerte.S32BE : Abtastwerte.KEINE;
            } else if (fl.equals("sowt")) {
                k.tonKodierung = "PCM_SIGNED";
                d = bytes == 2 ? Abtastwerte.S16LE : bytes == 3 ? Abtastwerte.S24LE : bytes == 4 ? Abtastwerte.S32LE
                    : Abtastwerte.KEINE;
            } else if (fl.equals("raw ")) {
                k.tonKodierung = "PCM_UNSIGNED";
                d = Abtastwerte.U8;
                bytes = 1;
            } else if (fl.equals("in24")) {
                k.tonKodierung = "PCM_SIGNED";
                d = Abtastwerte.S24BE;
                bytes = 3;
            } else if (fl.equals("in32")) {
                k.tonKodierung = "PCM_SIGNED";
                d = Abtastwerte.S32BE;
                bytes = 4;
            } else if (fl.equals("fl32")) {
                k.tonKodierung = "PCM_FLOAT";
                d = Abtastwerte.F32BE;
                bytes = 4;
            } else if (fl.equals("fl64")) {
                k.tonKodierung = "PCM_FLOAT";
                d = Abtastwerte.F64BE;
                bytes = 8;
            } else if (fl.equals("ulaw")) {
                k.tonKodierung = "ULAW";
                d = Abtastwerte.ULAW;
                bytes = 1;
                k.tonBits = 8;
            } else if (fl.equals("alaw")) {
                k.tonKodierung = "ALAW";
                d = Abtastwerte.ALAW;
                bytes = 1;
                k.tonBits = 8;
            } else if (fl.equals("lpcm") && ton.lpcmFlags >= 0) {
                boolean gleit = (ton.lpcmFlags & 1) != 0;
                boolean gross = (ton.lpcmFlags & 2) != 0;
                k.tonKodierung = gleit ? "PCM_FLOAT" : "PCM_SIGNED";
                if (gleit) {
                    d = bytes == 4 ? (gross ? Abtastwerte.F32BE : Abtastwerte.F32LE)
                        : bytes == 8 ? (gross ? Abtastwerte.F64BE : Abtastwerte.F64LE) : Abtastwerte.KEINE;
                } else {
                    d = bytes == 2 ? (gross ? Abtastwerte.S16BE : Abtastwerte.S16LE)
                        : bytes == 3 ? (gross ? Abtastwerte.S24BE : Abtastwerte.S24LE)
                        : bytes == 4 ? (gross ? Abtastwerte.S32BE : Abtastwerte.S32LE) : Abtastwerte.KEINE;
                }
            }
            k.tonDarstellung = d;
            if (d == Abtastwerte.KEINE) {
                k.ohneTonDekoder = "Tonformat '" + f + "' hat keinen Dekoder in ORDX";
            }
            long rahmen = d != Abtastwerte.KEINE ? (long) bytes * Math.max(1, ton.kanaele) : 0;
            if (ton.bytesJeRahmen > 0 && d != Abtastwerte.KEINE) {
                rahmen = ton.bytesJeRahmen;
            }
            List<long[]> bloecke = lage(k, ton, false, rahmen);
            k.tonBloecke.addAll(bloecke);
            for (long[] x : bloecke) {
                k.nutzBytes += x[1];
            }
            if (ton.zeitbasis > 0 && ton.rate > 0) {
                k.tonWerte = ton.dauer * ton.rate / ton.zeitbasis;
            }
        }
        if (bild == null && ton == null) {
            throw new Filmfehler(Meldung.FILM_KOPF, "weder Bild- noch Tonspur");
        }
    }

    // ----------------------------------------------------------- Beobachter

    /** Meldet ein Atom mit kurzem Text. */
    private static void melden(Filmkontext k, int ebene, String typ, long pos, long groesse, int kopf)
            throws IOException {
        String text;
        if (typ.equals("ftyp") && groesse >= 16 && pos + 16 <= k.n) {
            byte[] b = k.q.bytes(pos + 8, 4);
            text = "Dateityp '" + new String(b, StandardCharsets.ISO_8859_1) + "'";
        } else if (typ.equals("moov")) {
            text = "Filmkopf (alle Spuren)";
        } else if (typ.equals("mdat")) {
            text = "Film- und Tondaten";
        } else if (typ.equals("free") || typ.equals("skip") || typ.equals("wide")) {
            text = "Freiraum";
        } else if (typ.equals("mvhd")) {
            text = "Filmkopf: Zeitbasis und Dauer";
        } else if (typ.equals("trak")) {
            text = "Spur";
        } else if (typ.equals("tkhd")) {
            text = "Spurkopf";
        } else if (typ.equals("edts") || typ.equals("elst")) {
            text = "Schnittliste";
        } else if (typ.equals("mdia")) {
            text = "Medium der Spur";
        } else if (typ.equals("mdhd")) {
            text = "Medienkopf: Zeitbasis und Dauer";
        } else if (typ.equals("hdlr") && pos + kopf + 12 <= k.n) {
            byte[] b = k.q.bytes(pos + kopf + 8, 4);
            String h = new String(b, StandardCharsets.ISO_8859_1);
            text = "Art '" + h + "'" + (h.equals("vide") ? " (Bild)" : h.equals("soun") ? " (Ton)" : "");
        } else if (typ.equals("minf")) {
            text = "Medieninformation";
        } else if (typ.equals("vmhd") || typ.equals("smhd") || typ.equals("gmhd")) {
            text = "Medienkopf der Art";
        } else if (typ.equals("dinf") || typ.equals("dref")) {
            text = "Datenverweis";
        } else if (typ.equals("stbl")) {
            text = "Beispieltabelle";
        } else if (typ.equals("stsd")) {
            text = "Beschreibungen";
        } else if (typ.equals("stts")) {
            text = "Dauer je Sample";
        } else if (typ.equals("stsc")) {
            text = "Samples je Block";
        } else if (typ.equals("stsz")) {
            text = "Gr\u00f6\u00dfe je Sample";
        } else if (typ.equals("stco")) {
            text = "Lage der Bl\u00f6cke (32 Bit)";
        } else if (typ.equals("co64")) {
            text = "Lage der Bl\u00f6cke (64 Bit)";
        } else if (typ.equals("stss")) {
            text = "Schl\u00fcsselbilder";
        } else if (typ.equals("udta")) {
            text = "Benutzerdaten";
        } else if (typ.equals("meta")) {
            text = "Metadaten";
        } else if (typ.equals("ilst")) {
            text = "iTunes-Metadaten";
        } else if (typ.equals("data")) {
            text = "Wert";
        } else if (typ.equals("esds")) {
            text = "MPEG-4-Beschreibung";
        } else if (typ.charAt(0) == '\u00a9') {
            String n = name(typ);
            text = "Text" + (n == null ? "" : " (" + n + ")");
        } else {
            text = null;
        }
        k.block(ebene, typ, pos, groesse, kopf, text);
    }
}
