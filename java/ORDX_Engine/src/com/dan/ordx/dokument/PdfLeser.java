package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * PDF (Stufe 3c): Version, Querverweise und Fassungen, Katalog, Seitenbaum
 * (gezaehlt, mit /Count verglichen), Infoverzeichnis, XMP, Sprache (/Lang,
 * sonst dc:language im XMP), Verschluesselung.
 *
 * Ergebnis: seiten, pdf_version, fassungen, xmp, verschluesselt, sprache;
 * die Felder des Infoverzeichnisses und das XMP-Paket als Metadaten (XML).
 * Fehlen die Querverweise oder stimmen sie nicht, sucht ORDX die Objekte
 * selbst (WARNUNG ORDX-0506) - poppler und qpdf geben dann auf (F15).
 */
final class PdfLeser {

    static final String INFO = "PDF-INFO";
    static final String XMP = "XMP";

    private static final Pattern VERSION = Pattern.compile("%PDF-(\\d\\.\\d)");
    private static final Pattern DC_SPRACHE = Pattern.compile(
            "<dc:language>\\s*<rdf:(?:Bag|Seq|Alt)>\\s*<rdf:li[^>]*>([^<]+)</rdf:li>", Pattern.DOTALL);
    private static final String[][] INFO_NAMEN = {
        {"Title", "titel"}, {"Author", "autor"}, {"Subject", "thema"}, {"Keywords", "schlagworte"},
        {"Creator", "erstellt_mit"}, {"Producer", "software"}, {"CreationDate", "erstellt"},
        {"ModDate", "geaendert"}, {"Trapped", "ueberfuellung"}
    };

    /** PDFDocEncoding 0x80-0xA0 (ISO 32000-1, Anhang D); sonst wie ISO-8859-1. */
    private static final String PDFDOC_80 = "\u2022\u2020\u2021\u2026\u2014\u2013\u0192\u2044\u2039\u203a\u2212"
        + "\u2030\u201e\u201c\u201d\u2018\u2019\u201a\u2122\ufb01\ufb02\u0141\u0152\u0160\u0178\u017d\u0131"
        + "\u0142\u0153\u0161\u017e\ufffd\u20ac";

    private PdfLeser() {
    }

    static void lesen(Quelle q, Ergebnis e) throws IOException {
        PdfDatei d = new PdfDatei(q);
        String kopf = new String(q.bytes(0, (int) Math.min(1024, d.n)), StandardCharsets.ISO_8859_1);
        Matcher mv = VERSION.matcher(kopf);
        String version = mv.find() ? mv.group(1) : null;

        Integer seiten = null;
        Integer fassungen = null;
        boolean xmp = false;
        boolean verschluesselt = false;
        String sprache = null;
        try {
            d.querverweise();
            Map<String, Object> katalog = null;
            if (d.problem == null) {
                try {
                    katalog = d.verzeichnis(d.trailer.get("Root"));
                } catch (IllegalArgumentException x) {
                    d.problem = x.getMessage();
                }
                if (katalog == null && d.problem == null) {
                    d.problem = "Katalog (/Root) nicht lesbar";
                }
            }
            if (d.problem != null) {
                String grund = d.problem;
                d.wiederherstellen();
                e.befundBei(d.n, Meldung.PDF_WIEDERHERGESTELLT, grund);
                katalog = d.verzeichnis(d.trailer.get("Root"));
            } else {
                fassungen = d.fassungen - (linearisiert(d) ? 1 : 0);
                if (fassungen > 1) {
                    e.befund(Meldung.PDF_FASSUNGEN, fassungen);
                }
                if (d.eofFehlt) {
                    e.befundBei(d.n, Meldung.DOKUMENT_KOPF_ABWEICHUNG, "%%EOF fehlt nach startxref");
                }
            }
            Object verschl = d.trailer.get("Encrypt");
            if (verschl != null && verschl != PdfParser.NULL) {
                verschluesselt = true;
                Map<String, Object> v = sicher(d, verschl);
                e.befund(Meldung.PDF_VERSCHLUESSELT, v == null ? "?" : "Filter " + PdfDatei.name(v.get("Filter"))
                         + ", V " + d.zahl(v.get("V"), 0) + ", R " + d.zahl(v.get("R"), 0));
            }
            if (katalog == null) {
                if (!verschluesselt) {
                    e.befund(Meldung.PDF_STRUKTUR, "Katalog (/Root) nicht gefunden");
                }
            } else {
                String kv = PdfDatei.name(d.aufloesen(katalog.get("Version")));
                if (kv != null && version != null && kv.matches("\\d\\.\\d") && kv.compareTo(version) > 0) {
                    version = kv;
                }
                seiten = seiten(d, e, katalog);
                if (!verschluesselt) {
                    info(d, e);
                    Object lang = d.aufloesen(katalog.get("Lang"));
                    if (lang instanceof byte[]) {
                        sprache = Sprache.normieren(text((byte[]) lang));
                    }
                }
                String paket = xmp(d, e, katalog);
                if (paket != null) {
                    xmp = true;
                    if (sprache == null) {
                        Matcher m = DC_SPRACHE.matcher(paket);
                        if (m.find()) {
                            sprache = Sprache.normieren(m.group(1));
                        }
                    }
                }
            }
        } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
            e.befund(Meldung.PDF_STRUKTUR, x.getMessage());
        }
        e.wert("sprache", sprache);
        e.wert("seiten", seiten);
        e.wert("pdf_version", version);
        e.wert("fassungen", fassungen);
        e.wert("xmp", xmp);
        e.wert("verschluesselt", verschluesselt);
        PdfStruktur.melden(d, e);
    }

    private static Map<String, Object> sicher(PdfDatei d, Object o) {
        try {
            return d.verzeichnis(o);
        } catch (IOException | RuntimeException e) {
            return null;
        }
    }

    /** Linearisiert: das erste Objekt traegt /Linearized (dann zaehlt der erste Querverweis nicht als Fassung). */
    private static boolean linearisiert(PdfDatei d) throws IOException {
        String t = new String(d.q.bytes(0, (int) Math.min(1024, d.n)), StandardCharsets.ISO_8859_1);
        return t.contains("/Linearized");
    }

    /** Seiten zaehlen: Blaetter des Seitenbaums (Zyklen und zu tiefe Baeume brechen ab). */
    private static Integer seiten(PdfDatei d, Ergebnis e, Map<String, Object> katalog) throws IOException {
        Object wurzel = katalog.get("Pages");
        Map<String, Object> w = d.verzeichnis(wurzel);
        if (w == null) {
            e.befund(Meldung.PDF_STRUKTUR, "Seitenbaum (/Pages) fehlt");
            return null;
        }
        Set<Object> gesehen = new HashSet<Object>();
        int[] zahl = new int[1];
        boolean ok = zaehlen(d, wurzel, gesehen, zahl, 0);
        long count = d.zahl(w.get("Count"), -1);
        if (!ok) {
            e.befund(Meldung.PDF_STRUKTUR, "Seitenbaum fehlerhaft (Zyklus, zu tief oder Seite fehlt)");
            return count >= 0 ? Integer.valueOf((int) count) : null;
        }
        if (count >= 0 && count != zahl[0]) {
            e.befund(Meldung.DOKUMENT_KOPF_ABWEICHUNG, "/Count nennt " + count + " Seiten, der Seitenbaum hat "
                     + zahl[0]);
        }
        return zahl[0];
    }

    private static boolean zaehlen(PdfDatei d, Object knoten, Set<Object> gesehen, int[] zahl, int tiefe)
            throws IOException {
        if (tiefe > 64 || knoten instanceof PdfParser.Ref && !gesehen.add(knoten)) {
            return false;
        }
        Map<String, Object> k = d.verzeichnis(knoten);
        if (k == null) {
            return false;
        }
        Object kids = d.aufloesen(k.get("Kids"));
        String typ = PdfDatei.name(k.get("Type"));
        if ("Page".equals(typ) || kids == null || kids == PdfParser.NULL) {
            zahl[0]++;
            return true;
        }
        if (!(kids instanceof List)) {
            return false;
        }
        for (Object kind : (List<?>) kids) {
            if (!zaehlen(d, kind, gesehen, zahl, tiefe + 1)) {
                return false;
            }
        }
        return true;
    }

    /** Text einer PDF-Zeichenkette: UTF-16BE (FE FF), UTF-8 (EF BB BF) oder PDFDocEncoding. */
    static String text(byte[] b) {
        if (b.length >= 2 && (b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF) {
            return new String(b, 2, b.length - 2, StandardCharsets.UTF_16BE);
        }
        if (b.length >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            return new String(b, 3, b.length - 3, StandardCharsets.UTF_8);
        }
        StringBuilder sb = new StringBuilder(b.length);
        for (byte x : b) {
            int c = x & 0xFF;
            sb.append(c >= 0x80 && c <= 0xA0 ? PDFDOC_80.charAt(c - 0x80) : (char) c);
        }
        return sb.toString();
    }

    private static void info(PdfDatei d, Ergebnis e) throws IOException {
        Map<String, Object> info;
        try {
            info = d.verzeichnis(d.trailer.get("Info"));
        } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
            e.befund(Meldung.DOKUMENT_METADATEN, "Infoverzeichnis: " + x.getMessage());
            return;
        }
        if (info == null) {
            return;
        }
        for (Map.Entry<String, Object> f : info.entrySet()) {
            Object v;
            try {
                v = d.aufloesen(f.getValue());
            } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
                e.befund(Meldung.DOKUMENT_METADATEN, "Infofeld " + f.getKey() + ": " + x.getMessage());
                continue;
            }
            String t = v instanceof byte[] ? text((byte[]) v) : v instanceof PdfParser.Name
                ? ((PdfParser.Name) v).wert : null;
            if (t == null || t.trim().isEmpty()) {
                continue;
            }
            String name = null;
            for (String[] n : INFO_NAMEN) {
                if (n[0].equals(f.getKey())) {
                    name = n[1];
                }
            }
            e.metadatum(INFO, f.getKey(), name, t.trim());
        }
    }

    /** XMP-Paket aus /Metadata des Katalogs (UTF-8); null ohne. */
    private static String xmp(PdfDatei d, Ergebnis e, Map<String, Object> katalog) throws IOException {
        Object m = d.aufloesen(katalog.get("Metadata"));
        if (!(m instanceof PdfParser.Strom)) {
            return null;
        }
        try {
            byte[] b = d.daten((PdfParser.Strom) m);
            String t = new String(b, StandardCharsets.UTF_8);
            e.metadatum(XMP, "Metadata", "xmp", t);
            return t;
        } catch (IllegalArgumentException | PdfParser.Ende x) {
            e.befund(Meldung.DOKUMENT_METADATEN, "XMP: " + x.getMessage());
            return null;
        }
    }
}
