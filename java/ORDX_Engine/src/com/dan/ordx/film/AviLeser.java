package com.dan.ordx.film;

import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.ton.RiffInfo;
import com.dan.ordx.ton.WaveFormat;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Locale;

/**
 * AVI (RIFF, Little-Endian): hdrl mit avih, je Strom strl (strh, strf, strn,
 * indx), odml/dmlh; LIST INFO; movi mit den Bild- und Tonbloecken (auch in
 * "rec "-Listen); Index idx1 oder OpenDML (indx, ix##); weitere RIFF-AVIX-
 * Abschnitte (OpenDML ueber 1 GB).
 *
 * Gezaehlt wird, was in movi steht (Entscheidung 3c-7); Kopfangaben (avih,
 * dmlh, idx1) werden damit verglichen. Kompression: FourCC aus strf
 * (biCompression) grossgeschrieben wie bei Oracle; unkomprimiert (BI_RGB,
 * BI_BITFIELDS) heisst "DIB ", RLE "RLE8"/"RLE4".
 */
final class AviLeser {

    private AviLeser() {
    }

    /** Zustand des Lesens (Stroeme, Kopfangaben, Index). */
    static final class Lauf {
        int strom = -1;
        int bildStrom = -1;
        int tonStrom = -1;
        long avihBilder = -1;
        long avihMikro;
        long dmlhBilder = -1;
        String handler;
        boolean index;
        long idx1Bilder = -1;
        long moviBasis = -1;
        boolean movi;
        int unvollstaendig;
        /** Stellen fuer Befunde (ab 0.4.1, nur fuer den Beobachter). */
        long unvollstaendigAb = -1;
        long avihPos = -1;
        long dmlhPos = -1;
        long idx1Pos = -1;
    }

    static void lesen(Filmkontext k) throws IOException, Filmfehler {
        Leser l = k.leser().littleEndian();
        if (k.n < 12) {
            throw new Filmfehler(Meldung.FILM_KOPF, "RIFF-Kopf unvollstaendig (" + k.n + " Byte)").bei(0);
        }
        Lauf lauf = new Lauf();
        long riffStart = 0;
        boolean erster = true;
        while (riffStart + 12 <= k.n) {
            l.setzen(riffStart);
            if (!l.kennung().equals("RIFF")) {
                break;
            }
            long riffEnde = riffStart + 8 + l.u32();
            String typ = l.kennung();
            if (!erster && !typ.equals("AVIX")) {
                break;
            }
            if (k.beobachtet()) {
                k.block(0, "RIFF " + typ.trim(), riffStart, riffEnde - riffStart, 12, typ.equals("AVIX")
                        ? "OpenDML-Erweiterung (weiterer RIFF-Abschnitt)" : "RIFF-Container AVI");
            }
            if (riffEnde > k.n) {
                k.befundBei(riffStart + 4, Meldung.CONTAINER_LAENGE, "RIFF-Laenge zeigt " + (riffEnde - k.n)
                         + " Byte ueber das Dateiende");
            }
            abschnitt(k, l, lauf, riffStart + 12, Math.min(riffEnde, k.n));
            erster = false;
            riffStart = riffEnde + (riffEnde & 1);
        }
        if (riffStart < k.n && !erster && riffStart > 12) {
            if (k.beobachtet()) {
                k.block(0, "Rest", riffStart, k.n - riffStart, 0, "Daten nach dem letzten RIFF-Abschnitt");
            }
            k.befundBei(riffStart, Meldung.FILM_NACH_ENDE, k.n - riffStart);
        }
        if (!k.kopfGelesen) {
            throw new Filmfehler(Meldung.FILM_KOPF, "hdrl/avih fehlt");
        }
        if (lauf.bildStrom < 0) {
            throw new Filmfehler(Meldung.FILM_KOPF, "kein Bildstrom (strh vids)");
        }
        if (!lauf.movi) {
            throw new Filmfehler(Meldung.FILM_STRUKTUR, "movi fehlt");
        }
        if (lauf.unvollstaendig > 0) {
            k.befundBei(lauf.unvollstaendigAb, Meldung.CONTAINER_LAENGE, lauf.unvollstaendig
                     + " Block/Bloecke in movi reichen ueber das Dateiende (verworfen)");
        }
        if (!lauf.index) {
            k.befund(Meldung.INDEX_FEHLT, "weder idx1 noch OpenDML-Index; "
                     + k.bilder.size() + " Einzelbilder aus movi gezaehlt");
        }
        long kopf = lauf.dmlhBilder >= 0 ? lauf.dmlhBilder : lauf.avihBilder;
        if (kopf >= 0 && kopf != k.bilder.size()) {
            k.befundBei(lauf.dmlhBilder >= 0 ? lauf.dmlhPos : lauf.avihPos, Meldung.FILM_KOPF_ABWEICHUNG,
                        (lauf.dmlhBilder >= 0 ? "dmlh" : "avih") + " nennt " + kopf
                        + " Einzelbilder, movi enthaelt " + k.bilder.size());
        }
        if (lauf.idx1Bilder >= 0 && lauf.idx1Bilder != k.bilder.size()) {
            k.befundBei(lauf.idx1Pos, Meldung.FILM_KOPF_ABWEICHUNG, "idx1 nennt " + lauf.idx1Bilder
                        + " Einzelbilder, movi enthaelt " + k.bilder.size());
        }
        if (k.rate <= 0 || k.scale <= 0) {
            if (lauf.avihMikro > 0) {
                k.rate = 1000000;
                k.scale = lauf.avihMikro;
            } else {
                throw new Filmfehler(Meldung.FILM_KOPF, "keine Bildrate (strh und avih)");
            }
        }
        k.dauerZaehler = (long) k.bilder.size() * k.scale;
        k.dauerNenner = k.rate;
        if (k.kompression == null && lauf.handler != null) {
            k.kompression = lauf.handler.toUpperCase(Locale.ROOT);
        }
    }

    /** Ein RIFF-Abschnitt (AVI oder AVIX) von start bis ende. */
    private static void abschnitt(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                if (lauf.movi) {
                    k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "unlesbare Daten ab Stelle " + pos + " (uebergangen)");
                    return;
                }
                throw new Filmfehler(Meldung.FILM_STRUKTUR, "keine Blockkennung an Stelle " + pos).bei(pos);
            }
            long blockEnde = Math.min(daten + len, k.n);
            if (k.beobachtet()) {
                melden(k, 1, id, pos, len, -1);
            }
            if (id.equals("LIST") && len >= 4) {
                l.setzen(daten);
                String typ = l.kennung();
                if (typ.equals("hdrl")) {
                    hdrl(k, l, lauf, daten + 4, blockEnde);
                } else if (typ.equals("INFO")) {
                    byte[] b = k.q.bytes(daten, (int) Math.min(blockEnde - daten, 1 << 20));
                    RiffInfo.bloecke(k.e, b, 4, daten, 2);
                    RiffInfo.Info info = RiffInfo.lesen(b, 4, k.e);
                    if (info.felder > 0) {
                        k.metadaten = RiffInfo.QUELLE;
                        k.zeichensatz = info.zeichensatz;
                    }
                    if (info.problem != null) {
                        k.befundBei(daten, Meldung.FILM_METADATEN, info.problem);
                    }
                } else if (typ.equals("movi")) {
                    lauf.movi = true;
                    if (lauf.moviBasis < 0) {
                        lauf.moviBasis = daten;
                    }
                    movi(k, l, lauf, daten + 4, blockEnde, 2);
                }
            } else if (id.equals("idx1")) {
                lauf.idx1Pos = pos;
                idx1(k, l, lauf, daten, blockEnde);
            }
            if (daten + len > k.n) {
                return;
            }
            pos = daten + len + (len & 1);
        }
    }

    private static void hdrl(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (k.beobachtet()) {
                melden(k, 2, id, pos, len, -1);
            }
            if (daten + len > ende) {
                throw new Filmfehler(Meldung.FILM_KOPF, "Block '" + id.trim() + "' in hdrl reicht ueber das Ende")
                    .bei(pos);
            }
            if (id.equals("avih")) {
                if (len < 40) {
                    throw new Filmfehler(Meldung.FILM_KOPF, "avih hat nur " + len + " Byte").bei(pos);
                }
                lauf.avihPos = daten + 16;
                l.setzen(daten);
                lauf.avihMikro = l.u32();
                l.u32();
                l.u32();
                l.u32();
                lauf.avihBilder = l.u32();
                l.u32();
                l.u32();
                l.u32();
                long w = l.u32();
                long h = l.u32();
                if (k.breite == null && w > 0) {
                    k.breite = (int) w;
                    k.hoehe = (int) h;
                }
                k.kopfGelesen = true;
            } else if (id.equals("LIST") && len >= 4) {
                l.setzen(daten);
                String typ = l.kennung();
                if (typ.equals("strl")) {
                    lauf.strom++;
                    strl(k, l, lauf, daten + 4, daten + len);
                } else if (typ.equals("odml")) {
                    odml(k, l, lauf, daten + 4, daten + len);
                }
            }
            pos = daten + len + (len & 1);
        }
    }

    private static void odml(Filmkontext k, Leser l, Lauf lauf, long start, long ende) throws IOException {
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            if (k.beobachtet()) {
                melden(k, 3, id, pos, len, -1);
            }
            if (id.equals("dmlh") && len >= 4) {
                lauf.dmlhPos = pos + 8;
                lauf.dmlhBilder = l.u32();
            }
            pos += 8 + len + (len & 1);
        }
    }

    private static void strl(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        String art = null;
        long scale = 0;
        long rate = 0;
        long pos = start;
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (k.beobachtet()) {
                melden(k, 3, id, pos, len, -1);
            }
            if (id.equals("strh") && len >= 48) {
                l.setzen(daten);
                art = l.kennung();
                String handler = l.kennung();
                l.setzen(daten + 20);
                scale = l.u32();
                rate = l.u32();
                if (art.equals("vids") && lauf.bildStrom < 0) {
                    lauf.bildStrom = lauf.strom;
                    lauf.handler = handler;
                    k.bildspur = true;
                    k.rate = rate;
                    k.scale = scale;
                } else if (art.equals("auds") && lauf.tonStrom < 0) {
                    lauf.tonStrom = lauf.strom;
                }
            } else if (id.equals("strf") && art != null) {
                byte[] b = k.q.bytes(daten, (int) Math.min(len, 1 << 16));
                if (art.equals("vids") && lauf.bildStrom == lauf.strom) {
                    try {
                        bildformat(k, b);
                    } catch (Filmfehler f) {
                        throw f.bei(pos);
                    }
                } else if (art.equals("auds") && lauf.tonStrom == lauf.strom) {
                    tonformat(k, b, pos);
                }
            } else if (id.equals("indx")) {
                lauf.index = true;
                superindex(k, l, daten, len);
            } else if (id.equals("strn") && art != null) {
                byte[] b = k.q.bytes(daten, (int) Math.min(len, 1 << 12));
                String t = new String(b, StandardCharsets.ISO_8859_1).trim();
                int nul = t.indexOf('\u0000');
                k.e.metadatum("AVI-STRN", "strn" + lauf.strom, "strom", nul >= 0 ? t.substring(0, nul) : t);
            }
            pos = daten + len + (len & 1);
        }
    }

    private static int le16(byte[] b, int p) {
        return (b[p] & 0xFF) | (b[p + 1] & 0xFF) << 8;
    }

    private static long le32(byte[] b, int p) {
        return (b[p] & 0xFFL) | (b[p + 1] & 0xFFL) << 8 | (b[p + 2] & 0xFFL) << 16 | (b[p + 3] & 0xFFL) << 24;
    }

    /** BITMAPINFOHEADER (strf des Bildstroms) mit Palette. */
    private static void bildformat(Filmkontext k, byte[] b) throws Filmfehler {
        if (b.length < 40) {
            throw new Filmfehler(Meldung.FILM_KOPF, "strf (BITMAPINFOHEADER) hat nur " + b.length + " Byte");
        }
        long groesse = le32(b, 0);
        int w = (int) le32(b, 4);
        int h = (int) le32(b, 8);
        int bits = le16(b, 14);
        long komp = le32(b, 16);
        long ppm = le32(b, 24);
        long clrUsed = le32(b, 32);
        k.breite = Math.abs(w);
        k.hoehe = Math.abs(h);
        k.dibVonUnten = h > 0;
        k.farbtiefe = bits;
        if (komp == 0 || komp == 3) {
            k.kompression = "DIB ";
            k.bildDekoder = Filmkontext.DIB;
        } else if (komp == 1) {
            k.kompression = "RLE8";
        } else if (komp == 2) {
            k.kompression = "RLE4";
        } else {
            k.kompression = new String(b, 16, 4, StandardCharsets.ISO_8859_1).toUpperCase(Locale.ROOT);
            if (k.kompression.equals("MJPG") || k.kompression.equals("JPEG") || k.kompression.equals("AVRN")) {
                k.bildDekoder = Filmkontext.JPEG;
            }
        }
        if (k.bildDekoder == Filmkontext.KEIN_DEKODER) {
            k.ohneBildDekoder = "Kompression " + k.kompression.trim() + " hat keinen Dekoder in ORDX";
        }
        if (bits <= 8 && bits > 0) {
            long eintraege = clrUsed > 0 ? clrUsed : 1L << bits;
            k.farben = eintraege;
            int start = (int) Math.min(groesse, b.length);
            int len = (int) Math.min(eintraege * 4, Math.max(0, b.length - start));
            k.palette = java.util.Arrays.copyOfRange(b, start, start + len);
        } else {
            k.farben = Filmkontext.farbenAus(bits);
        }
        if (k.bildDekoder == Filmkontext.DIB) {
            k.dibBits = bits;
            k.zeile = (int) (((long) k.breite * bits + 31) / 32 * 4);
            if (bits != 8 && bits != 24 && bits != 32 || komp == 3) {
                k.bildDekoder = Filmkontext.KEIN_DEKODER;
                k.ohneBildDekoder = "DIB mit " + bits + " Bit" + (komp == 3 ? " (BI_BITFIELDS)" : "")
                                    + " hat keinen Dekoder in ORDX";
            }
        }
        k.aufloesung = ppm > 0 ? Integer.valueOf((int) ((ppm * 254 + 5000) / 10000)) : null;
    }

    /** WAVEFORMATEX (strf des Tonstroms). */
    private static void tonformat(Filmkontext k, byte[] b, long pos) {
        WaveFormat wf;
        try {
            wf = WaveFormat.lesen(b);
        } catch (IllegalArgumentException x) {
            k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "Tonformat: " + x.getMessage());
            return;
        }
        k.ton = true;
        k.tonKodierung = wf.kodierung();
        k.tonKompression = wf.kompression();
        k.tonRate = wf.abtastrate;
        k.tonKanaele = wf.kanaele;
        k.tonBits = wf.bitsAngabe();
        k.tonDarstellung = wf.darstellung();
        if (k.tonDarstellung == 0) {
            k.ohneTonDekoder = "Tonformat " + wf.kompression() + " hat keinen Dekoder in ORDX";
        }
    }

    /** OpenDML-Superindex: Eintraege muessen in der Datei liegen. */
    private static void superindex(Filmkontext k, Leser l, long daten, long len) throws IOException, Filmfehler {
        if (len < 24) {
            return;
        }
        l.setzen(daten);
        int langWorte = l.u16();
        l.u8();
        int typ = l.u8();
        long anzahl = l.u32();
        if (typ != 0 || langWorte != 4) {
            return;
        }
        for (long i = 0; i < anzahl && 24 + (i + 1) * 16 <= len; i++) {
            l.setzen(daten + 24 + i * 16);
            long lo = l.u32();
            long hi = l.u32();
            long versatz = hi << 32 | lo;
            long groesse = l.u32();
            if (versatz + groesse > k.n) {
                throw new Filmfehler(Meldung.VERWEIS_HINTER_ENDE, "indx-Eintrag " + (i + 1) + " zeigt auf Byte "
                                     + versatz + " bis " + (versatz + groesse) + ", Datei hat " + k.n + " Byte")
                    .bei(daten + 24 + i * 16);
            }
        }
    }

    /** Bild- und Tonbloecke in movi (auch in "rec "-Listen). */
    private static void movi(Filmkontext k, Leser l, Lauf lauf, long start, long ende, int ebene)
            throws IOException {
        long pos = start;
        String bildNr = lauf.bildStrom >= 0 ? String.format(Locale.ROOT, "%02d", lauf.bildStrom) : "--";
        String tonNr = lauf.tonStrom >= 0 ? String.format(Locale.ROOT, "%02d", lauf.tonStrom) : "--";
        while (pos + 8 <= ende) {
            l.setzen(pos);
            String id = l.kennung();
            long len = l.u32();
            long daten = pos + 8;
            if (!k.kennung(pos)) {
                k.befundBei(pos, Meldung.FILM_KOPF_ABWEICHUNG, "unlesbare Daten in movi ab Stelle " + pos
                            + " (uebergangen)");
                return;
            }
            if (daten + len > k.n) {
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "reicht \u00fcber das Dateiende (verworfen)");
                }
                if (lauf.unvollstaendig == 0) {
                    lauf.unvollstaendigAb = pos;
                }
                lauf.unvollstaendig++;
                return;
            }
            if (id.equals("LIST") && len >= 4) {
                if (k.beobachtet()) {
                    melden(k, ebene, id, pos, len, -1);
                }
                movi(k, l, lauf, daten + 4, daten + len, ebene + 1);
            } else if (id.startsWith("ix")) {
                lauf.index = true;
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "OpenDML-Standardindex");
                }
            } else if (id.startsWith(bildNr) && (id.endsWith("dc") || id.endsWith("db"))) {
                k.bilder.add(new long[] {daten, len});
                k.nutzBytes += len;
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "Einzelbild " + k.bilder.size() + ", " + len + " Byte");
                }
            } else if (id.startsWith(tonNr) && id.endsWith("wb")) {
                k.tonBloecke.add(new long[] {daten, len});
                k.nutzBytes += len;
                if (k.beobachtet()) {
                    k.block(ebene, id, pos, 8 + len, 8, "Tonblock " + k.tonBloecke.size() + ", " + len + " Byte");
                }
            } else if (k.beobachtet()) {
                melden(k, ebene, id, pos, len, -1);
            }
            pos = daten + len + (len & 1);
        }
    }

    /**
     * idx1: Eintraege (Kennung, Flags, Versatz, Laenge); Versatz relativ zu
     * "movi" oder - bei manchen Schreibern - zum Dateianfang.
     */
    private static void idx1(Filmkontext k, Leser l, Lauf lauf, long start, long ende)
            throws IOException, Filmfehler {
        lauf.index = true;
        long anzahl = (ende - start) / 16;
        if (anzahl == 0 || lauf.moviBasis < 0) {
            return;
        }
        l.setzen(start + 8);
        long erster = l.u32();
        long basis = erster >= lauf.moviBasis ? 0 : lauf.moviBasis;
        String bildNr = String.format(Locale.ROOT, "%02d", Math.max(0, lauf.bildStrom));
        long bilder = 0;
        for (long i = 0; i < anzahl; i++) {
            l.setzen(start + i * 16);
            String id = l.kennung();
            l.u32();
            long versatz = l.u32();
            long len = l.u32();
            long datenEnde = basis + versatz + 8 + len;
            if (datenEnde > k.n) {
                throw new Filmfehler(Meldung.VERWEIS_HINTER_ENDE, "idx1-Eintrag " + (i + 1) + " (" + id
                                     + ") endet bei Byte " + datenEnde + ", Datei hat " + k.n + " Byte")
                    .bei(start + i * 16);
            }
            if (id.startsWith(bildNr) && (id.endsWith("dc") || id.endsWith("db"))) {
                bilder++;
            }
        }
        lauf.idx1Bilder = bilder;
    }

    // ----------------------------------------------------------- Beobachter

    /** Meldet einen RIFF-Block mit kurzem Text (LIST mit ihrem Typ). */
    private static void melden(Filmkontext k, int ebene, String id, long pos, long len, int nr) throws IOException {
        String kennung = id.trim();
        String text;
        int kopf = 8;
        if (id.equals("LIST") && len >= 4 && pos + 12 <= k.n) {
            String typ = new String(k.q.bytes(pos + 8, 4), StandardCharsets.ISO_8859_1);
            kennung = "LIST " + typ.trim();
            kopf = 12;
            text = typ.equals("hdrl") ? "Kopfliste" : typ.equals("strl") ? "Stromliste" : typ.equals("movi")
                ? "Film- und Tondaten" : typ.equals("INFO") ? "Metadaten (RIFF-INFO)" : typ.equals("odml")
                ? "OpenDML-Kopf" : typ.equals("rec ") ? "Gruppe" : "Liste";
        } else if (id.equals("avih") && len >= 40 && pos + 48 <= k.n) {
            byte[] b = k.q.bytes(pos + 8, 40);
            text = "Hauptkopf: " + le32(b, 16) + " Einzelbilder, " + le32(b, 32) + " \u00d7 " + le32(b, 36) + ", "
                + le32(b, 0) + " \u00b5s je Bild, " + le32(b, 24) + " Str\u00f6me";
        } else if (id.equals("strh") && len >= 48 && pos + 56 <= k.n) {
            byte[] b = k.q.bytes(pos + 8, 48);
            text = "Stromkopf: " + new String(b, 0, 4, StandardCharsets.ISO_8859_1) + " "
                + new String(b, 4, 4, StandardCharsets.ISO_8859_1).trim() + ", Rate " + le32(b, 24) + "/" + le32(b, 20)
                + ", L\u00e4nge " + le32(b, 32);
        } else if (id.equals("strf")) {
            text = "Stromformat (BITMAPINFOHEADER oder WAVEFORMATEX)";
        } else if (id.equals("strn")) {
            text = "Stromname";
        } else if (id.equals("strd")) {
            text = "Stromdaten des Kodierers";
        } else if (id.equals("indx")) {
            text = "OpenDML-Superindex";
        } else if (id.equals("dmlh")) {
            text = "Gesamtzahl der Einzelbilder";
        } else if (id.equals("idx1")) {
            text = "Index, " + len / 16 + " Eintr\u00e4ge";
        } else if (id.equals("JUNK")) {
            text = "F\u00fcllung";
        } else {
            text = "Zusatzblock";
        }
        k.block(ebene, kennung, pos, 8 + len, kopf, text);
    }
}
