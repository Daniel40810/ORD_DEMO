package com.dan.ordx.dokument;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

/**
 * Eine Schrift einer PDF-Seite, soweit der Text sie braucht (ab 0.7.1; ISO
 * 32000-1, 9.6 bis 9.10): welcher Unicode hinter einem Zeichencode steht und
 * wie breit das Zeichen ist. Unicode kommt aus /ToUnicode, sonst aus der
 * Kodierung samt /Differences, ohne beides aus der Kodierung der
 * eingebetteten Schrift; zusammengesetzte Schriften (Type0) ohne
 * /ToUnicode nur bei den Unicode-CMaps (Uni...-UCS2, Uni...-UTF16).
 */
final class PdfTextschrift {

    private static final int MAX_BEREICH = 65536;

    final String name;
    /** Zwei Byte je Zeichen (Type0). */
    final boolean zweiByte;
    private final boolean direkt;
    private final int standard;
    private final String[] uni = new String[256];
    private final double[] breite = new double[256];
    private final Map<Integer, String> toUnicode = new HashMap<Integer, String>();
    private final Map<Integer, Double> cidBreiten = new HashMap<Integer, Double>();
    private double vorgabe = -1;

    private PdfTextschrift(String name, boolean zweiByte, boolean direkt) {
        this.name = name == null ? "?" : name;
        this.zweiByte = zweiByte;
        this.direkt = direkt;
        this.standard = Glyphnamen.schrift(name);
        Arrays.fill(breite, -1);
    }

    static PdfTextschrift lesen(PdfDatei d, Map<String, Object> f) throws IOException {
        String typ = PdfDatei.name(d.aufloesen(f.get("Subtype")));
        String basis = PdfDatei.name(d.aufloesen(f.get("BaseFont")));
        if ("Type0".equals(typ)) {
            String cmap = PdfDatei.name(d.aufloesen(f.get("Encoding")));
            boolean direkt = cmap != null && cmap.startsWith("Uni")
                && (cmap.contains("UCS2") || cmap.contains("UTF16"));
            PdfTextschrift s = new PdfTextschrift(basis, true, direkt);
            s.cidBreiten(d, f);
            s.toUnicodeLesen(d, f);
            return s;
        }
        PdfTextschrift s = new PdfTextschrift(basis, false, false);
        s.kodierung(d, f, typ);
        s.breiten(d, f, typ);
        s.toUnicodeLesen(d, f);
        return s;
    }

    static double zahl(Object o, double sonst) {
        return o instanceof Number ? ((Number) o).doubleValue() : sonst;
    }

    private void kodierung(PdfDatei d, Map<String, Object> f, String typ) throws IOException {
        String tabelle = standard == 7 ? Glyphnamen.SYMBOL : standard == 8 ? null
            : "TrueType".equals(typ) ? Glyphnamen.WINANSI : Glyphnamen.STANDARD;
        Object e = d.aufloesen(f.get("Encoding"));
        Object unterschiede = null;
        String benannt = null;
        if (e instanceof PdfParser.Name) {
            benannt = ((PdfParser.Name) e).wert;
        } else if (e instanceof Map) {
            benannt = PdfDatei.name(d.aufloesen(((Map<?, ?>) e).get("BaseEncoding")));
            unterschiede = d.aufloesen(((Map<?, ?>) e).get("Differences"));
        }
        if (Glyphnamen.kodierung(benannt) != null) {
            tabelle = Glyphnamen.kodierung(benannt);
        }
        String[] eigene = Glyphnamen.kodierung(benannt) != null || "TrueType".equals(typ) ? null
            : eingebaut(d, d.verzeichnis(f.get("FontDescriptor")));
        for (int c = 0; c < 0x100; c++) {
            if (eigene != null) {
                uni[c] = Glyphnamen.unicode(eigene[c]);
            } else if (tabelle != null && c >= 0x20) {
                char u = tabelle.charAt(c - 0x20);
                uni[c] = u == 0 ? null : String.valueOf(u);
            }
        }
        if (unterschiede instanceof List) {
            int code = 0;
            for (Object o : (List<?>) unterschiede) {
                Object a = d.aufloesen(o);
                if (a instanceof Number) {
                    code = ((Number) a).intValue();
                } else if (a instanceof PdfParser.Name) {
                    if (code >= 0 && code < 256) {
                        String glyph = ((PdfParser.Name) a).wert;
                        uni[code] = Glyphnamen.unicode(glyph);
                        if (uni[code] == null && "Type3".equals(typ)) {
                            uni[code] = Glyphnamen.tex(glyph);
                        }
                    }
                    code++;
                }
            }
        }
    }

    /** Glyphennamen je Code aus dem eingebetteten Schriftprogramm; null, wenn es keine nennt. */
    private static String[] eingebaut(PdfDatei d, Map<String, Object> beschreibung) throws IOException {
        if (beschreibung == null) {
            return null;
        }
        try {
            Object s = d.aufloesen(beschreibung.get("FontFile"));
            if (s instanceof PdfParser.Strom) {
                return Schriftkodierung.type1(d.daten((PdfParser.Strom) s));
            }
            s = d.aufloesen(beschreibung.get("FontFile3"));
            if (s instanceof PdfParser.Strom
                    && "Type1C".equals(PdfDatei.name(d.aufloesen(((PdfParser.Strom) s).dict.get("Subtype"))))) {
                return Schriftkodierung.cff(d.daten((PdfParser.Strom) s));
            }
        } catch (IllegalArgumentException e) {
            return null;                   // Schriftprogramm nicht lesbar: es bleibt bei der Tabelle
        }
        return null;
    }

    private void breiten(PdfDatei d, Map<String, Object> f, String typ) throws IOException {
        double faktor = 1;
        if ("Type3".equals(typ)) {
            Object m = d.aufloesen(f.get("FontMatrix"));
            if (m instanceof List && !((List<?>) m).isEmpty()) {
                faktor = zahl(d.aufloesen(((List<?>) m).get(0)), 0.001) * 1000;
            }
        }
        Map<String, Object> beschreibung = d.verzeichnis(f.get("FontDescriptor"));
        if (beschreibung != null) {
            vorgabe = zahl(d.aufloesen(beschreibung.get("MissingWidth")), -1);
        }
        long erstes = d.zahl(f.get("FirstChar"), 0);
        Object w = d.aufloesen(f.get("Widths"));
        if (w instanceof List) {
            for (int i = 0; i < ((List<?>) w).size(); i++) {
                long code = erstes + i;
                if (code >= 0 && code < 256) {
                    breite[(int) code] = zahl(d.aufloesen(((List<?>) w).get(i)), 0) * faktor;
                }
            }
        }
    }

    /** /DW und /W: "c [w1 w2 ...]" oder "c1 c2 w". */
    private void cidBreiten(PdfDatei d, Map<String, Object> f) throws IOException {
        vorgabe = 1000;
        Object nach = d.aufloesen(f.get("DescendantFonts"));
        Map<String, Object> cid = nach instanceof List && !((List<?>) nach).isEmpty()
            ? d.verzeichnis(((List<?>) nach).get(0)) : null;
        if (cid == null) {
            return;
        }
        vorgabe = zahl(d.aufloesen(cid.get("DW")), 1000);
        Object w = d.aufloesen(cid.get("W"));
        if (!(w instanceof List)) {
            return;
        }
        List<?> l = (List<?>) w;
        int i = 0;
        while (i + 1 < l.size()) {
            long c1 = d.zahl(l.get(i), -1);
            Object zweites = d.aufloesen(l.get(i + 1));
            if (zweites instanceof List) {
                List<?> ws = (List<?>) zweites;
                for (int k = 0; k < ws.size(); k++) {
                    cidBreiten.put((int) c1 + k, zahl(d.aufloesen(ws.get(k)), 0));
                }
                i += 2;
            } else if (i + 2 < l.size()) {
                long c2 = d.zahl(l.get(i + 1), -1);
                double b = zahl(d.aufloesen(l.get(i + 2)), 0);
                for (long c = c1; c <= c2 && c - c1 < MAX_BEREICH; c++) {
                    cidBreiten.put((int) c, b);
                }
                i += 3;
            } else {
                break;
            }
        }
    }

    /** /ToUnicode: bfchar und bfrange; was dort steht, gilt vor der Kodierung. */
    private void toUnicodeLesen(PdfDatei d, Map<String, Object> f) throws IOException {
        Object t = d.aufloesen(f.get("ToUnicode"));
        if (!(t instanceof PdfParser.Strom)) {
            return;
        }
        byte[] b;
        try {
            b = d.daten((PdfParser.Strom) t);
        } catch (IllegalArgumentException e) {
            return;
        }
        PdfParser p = new PdfParser(b, 0, true);
        List<Object> puffer = new ArrayList<Object>();
        boolean sammeln = false;
        while (true) {
            p.leerraum();
            if (p.pos >= b.length) {
                break;
            }
            int vor = p.pos;
            Object o;
            try {
                o = p.element();
            } catch (IllegalArgumentException x) {
                p.pos = Math.max(p.pos, vor + 1);
                continue;
            } catch (PdfParser.Ende x) {
                break;
            }
            if (o instanceof PdfParser.Wort && o != PdfParser.NULL) {
                String w = ((PdfParser.Wort) o).wert;
                if (w.equals("endbfchar")) {
                    for (int i = 0; i + 1 < puffer.size(); i += 2) {
                        eintragen(puffer.get(i), puffer.get(i), puffer.get(i + 1));
                    }
                } else if (w.equals("endbfrange")) {
                    for (int i = 0; i + 2 < puffer.size(); i += 3) {
                        eintragen(puffer.get(i), puffer.get(i + 1), puffer.get(i + 2));
                    }
                }
                sammeln = w.equals("beginbfchar") || w.equals("beginbfrange");
                puffer.clear();
            } else if (sammeln) {
                puffer.add(o);
            }
        }
    }

    /** Codes von bis; das Ziel ist ein Text (letztes Zeichen zaehlt hoch) oder eine Liste von Texten. */
    private void eintragen(Object von, Object bis, Object ziel) {
        if (!(von instanceof byte[]) || !(bis instanceof byte[])) {
            return;
        }
        int a = code((byte[]) von);
        int e = code((byte[]) bis);
        for (int c = a; c <= e && c - a < MAX_BEREICH; c++) {
            String u = null;
            if (ziel instanceof byte[]) {
                char[] ch = utf16((byte[]) ziel).toCharArray();
                if (ch.length > 0) {
                    ch[ch.length - 1] += (char) (c - a);
                }
                u = new String(ch);
            } else if (ziel instanceof List && c - a < ((List<?>) ziel).size()
                       && ((List<?>) ziel).get(c - a) instanceof byte[]) {
                u = utf16((byte[]) ((List<?>) ziel).get(c - a));
            }
            if (u != null) {
                toUnicode.put(c, u);
            }
        }
    }

    private static int code(byte[] b) {
        int v = 0;
        for (byte x : b) {
            v = v << 8 | x & 0xFF;
        }
        return v;
    }

    private static String utf16(byte[] b) {
        return b.length == 1 ? String.valueOf((char) (b[0] & 0xFF)) : new String(b, StandardCharsets.UTF_16BE);
    }

    /** Unicode eines Codes; null, wenn die Datei ihn nicht nennt. */
    String unicode(int code) {
        String u = toUnicode.get(code);
        if (u != null) {
            return u;
        }
        if (zweiByte) {
            return direkt ? String.valueOf((char) code) : null;
        }
        return code >= 0 && code < 256 ? uni[code] : null;
    }

    /** Breite in 1/1000 Geviert. */
    double breite(int code) {
        if (zweiByte) {
            Double b = cidBreiten.get(code);
            return b != null ? b : vorgabe;
        }
        if (code >= 0 && code < 256 && breite[code] >= 0) {
            return breite[code];
        }
        if (standard >= 0 && code >= 0 && code < 256) {
            return Glyphnamen.breite(standard, uni[code]);
        }
        return vorgabe >= 0 ? vorgabe : 500;
    }
}
