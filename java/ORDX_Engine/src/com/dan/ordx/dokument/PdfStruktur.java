package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.Collections;
import java.util.List;
import java.util.Map;

/**
 * Meldet den Aufbau einer PDF-Datei an den Beobachter (ab 0.4.1): Kopf, jedes
 * indirekte Objekt mit seinen Stromdaten, die Objekte in Objektstroemen,
 * Querverweistabellen mit Trailer, startxref und %%EOF.
 *
 * Laeuft am Ende von PdfLeser.lesen, nur wenn der Aufbau beobachtet wird, und
 * aendert das Ergebnis nicht: Die Eigenschaften stehen dann schon fest, und
 * jeder Fehler beendet nur die Meldung.
 */
final class PdfStruktur {

    /** Hoechstens so viele Objekte werden gemeldet. */
    private static final int MAX_OBJEKTE = 20000;

    private PdfStruktur() {
    }

    static void melden(PdfDatei d, Ergebnis e) {
        if (!e.beobachtet()) {
            return;
        }
        try {
            kopf(d, e);
            objekte(d, e);
            querverweise(d, e);
            startxref(d, e);
        } catch (IOException | RuntimeException x) {
            // nur die Meldung endet; Befunde gibt PdfLeser
        }
    }

    /** %PDF-x.y und die Kommentarzeilen direkt danach. */
    private static void kopf(PdfDatei d, Ergebnis e) throws IOException {
        byte[] b = d.q.bytes(0, (int) Math.min(1024, d.n));
        if (b.length < 5 || b[0] != '%') {
            return;
        }
        int p = 0;
        while (p < b.length && b[p] == '%') {
            while (p < b.length && b[p] != '\n' && b[p] != '\r') {
                p++;
            }
            while (p < b.length && (b[p] == '\n' || b[p] == '\r')) {
                p++;
            }
        }
        int zeile = 0;
        while (zeile < b.length && b[zeile] != '\n' && b[zeile] != '\r') {
            zeile++;
        }
        e.block(0, "Kopf", 0, p, 0, new String(b, 0, Math.min(zeile, 20), StandardCharsets.ISO_8859_1).trim());
    }

    /** Alle indirekten Objekte an ihrer Stelle, nach Lage geordnet. */
    private static void objekte(PdfDatei d, Ergebnis e) throws IOException {
        List<long[]> lagen = new ArrayList<long[]>();
        for (Map.Entry<Integer, PdfDatei.Eintrag> x : d.eintraege.entrySet()) {
            if (x.getValue().typ == 1 && x.getValue().feld2 >= 0 && x.getValue().feld2 < d.n) {
                lagen.add(new long[] {x.getValue().feld2, x.getKey(), 0});
            }
        }
        if (!d.wiederhergestellt) {
            for (long[] x : d.ersetzt) {
                if (x[1] >= 0 && x[1] < d.n) {
                    lagen.add(new long[] {x[1], x[0], 1});
                }
            }
        }
        Collections.sort(lagen, new LagenVergleich());
        int gemeldet = 0;
        for (long[] l : lagen) {
            if (gemeldet++ >= MAX_OBJEKTE) {
                break;
            }
            try {
                objekt(d, e, l[0], (int) l[1], l[2] == 1);
            } catch (IllegalArgumentException | PdfParser.Ende x) {
                e.block(0, l[1] + " ? obj", l[0], 0, 0, "nicht lesbar: " + x.getMessage());
            }
        }
    }

    /** Ordnet {Lage, Nummer} nach der Lage (benannte Klasse, README Regel 8). */
    static final class LagenVergleich implements java.util.Comparator<long[]> {
        @Override
        public int compare(long[] a, long[] b) {
            return Long.compare(a[0], b[0]);
        }
    }

    private static void objekt(PdfDatei d, Ergebnis e, long pos, int nr, boolean alt) throws IOException {
        int laenge = 4096;
        PdfParser p;
        Object[] io;
        while (true) {
            int len = (int) Math.min(laenge, d.n - pos);
            p = new PdfParser(d.q.bytes(pos, len), pos, pos + len >= d.n);
            try {
                io = p.indirekt();
                break;
            } catch (PdfParser.Ende x) {
                if (pos + len >= d.n || laenge >= 4 * 1024 * 1024) {
                    throw new IllegalArgumentException("Objekt endet nicht");
                }
                laenge *= 4;
            }
        }
        PdfParser.Ref r = (PdfParser.Ref) io[0];
        Object w = io[1];
        int kopf = kopflaenge(p.b);
        String vorher = alt ? "\u00e4ltere Fassung, ersetzt: " : "";
        if (w instanceof PdfParser.Strom) {
            PdfParser.Strom s = (PdfParser.Strom) w;
            long roh = d.rohlaenge(s);
            long datenEnde = roh < 0 ? d.n : s.start + roh;
            long ende = endobj(d, datenEnde);
            e.block(0, r.nr + " " + r.gen + " obj", pos, ende - pos, kopf, vorher + beschreibung(d, s.dict, true)
                    + ", " + (roh < 0 ? "endet nicht" : roh + " Byte"));
            e.block(1, "stream", s.start, roh < 0 ? d.n - s.start : roh, 0, "Stromdaten" + filter(d, s.dict));
            if (!alt && "ObjStm".equals(PdfDatei.name(d.aufloesen(s.dict.get("Type"))))) {
                List<int[]> drin = new ArrayList<int[]>();
                for (Map.Entry<Integer, PdfDatei.Eintrag> x : d.eintraege.entrySet()) {
                    if (x.getValue().typ == 2 && x.getValue().feld2 == r.nr) {
                        drin.add(new int[] {(int) x.getValue().feld3, x.getKey()});
                    }
                }
                Collections.sort(drin, new IndexVergleich());
                for (int[] o : drin) {
                    e.block(2, o[1] + " 0 obj", s.start, 0, 0, "im Objektstrom (Index " + o[0] + "), komprimiert");
                }
            }
        } else {
            long ende = endobj(d, pos + p.pos);
            e.block(0, r.nr + " " + r.gen + " obj", pos, ende - pos, kopf, vorher + (w instanceof Map
                    ? beschreibung(d, verzeichnis(w), false) : wert(w)));
        }
    }

    /** Ordnet {Index, Nummer} nach dem Index (benannte Klasse, README Regel 8). */
    static final class IndexVergleich implements java.util.Comparator<int[]> {
        @Override
        public int compare(int[] a, int[] b) {
            return Integer.compare(a[0], b[0]);
        }
    }

    @SuppressWarnings("unchecked")
    private static Map<String, Object> verzeichnis(Object w) {
        return (Map<String, Object>) w;
    }

    /** Laenge von "n g obj" am Anfang (bis nach "obj"). */
    private static int kopflaenge(byte[] b) {
        String t = new String(b, 0, Math.min(b.length, 40), StandardCharsets.ISO_8859_1);
        int i = t.indexOf("obj");
        return i < 0 ? 0 : i + 3;
    }

    /** Stelle nach "endobj" ab ab (hoechstens 64 Byte weiter, sonst ab selbst). */
    private static long endobj(PdfDatei d, long ab) throws IOException {
        if (ab >= d.n) {
            return d.n;
        }
        String t = new String(d.q.bytes(ab, (int) Math.min(64, d.n - ab)), StandardCharsets.ISO_8859_1);
        int i = t.indexOf("endobj");
        return i < 0 ? ab : ab + i + 6;
    }

    /** /Type, /Subtype und einige Schluessel als kurzer Text. */
    private static String beschreibung(PdfDatei d, Map<String, Object> m, boolean strom) throws IOException {
        StringBuilder sb = new StringBuilder(strom ? "Strom" : "Verzeichnis");
        String typ = PdfDatei.name(d.aufloesen(m.get("Type")));
        String sub = PdfDatei.name(d.aufloesen(m.get("Subtype")));
        if (typ != null) {
            sb.append(" /").append(typ);
        }
        if (sub != null) {
            sb.append(" /").append(sub);
        }
        if ("XRef".equals(typ)) {
            sb.append(" (Querverweis-Strom)");
        } else if ("ObjStm".equals(typ)) {
            sb.append(" (Objektstrom mit ").append(d.zahl(m.get("N"), 0)).append(" Objekten)");
        } else if ("Catalog".equals(typ)) {
            sb.append(" (Katalog)");
        } else if ("Pages".equals(typ)) {
            sb.append(" (Seitenbaum, ").append(d.zahl(m.get("Count"), 0)).append(" Seiten)");
        } else if ("Page".equals(typ)) {
            sb.append(" (Seite)");
        } else if ("Font".equals(typ)) {
            String bf = PdfDatei.name(d.aufloesen(m.get("BaseFont")));
            sb.append(bf == null ? " (Schrift)" : " (Schrift " + bf + ")");
        } else if ("Image".equals(sub)) {
            sb.append(" (Bild ").append(d.zahl(m.get("Width"), 0)).append(" \u00d7 ")
                .append(d.zahl(m.get("Height"), 0)).append(')');
        } else if (typ == null && sub == null && (m.containsKey("Producer") || m.containsKey("Creator")
                || m.containsKey("Title"))) {
            sb.append(" (Infoverzeichnis)");
        } else if (typ == null && sub == null) {
            int i = 0;
            for (String k : m.keySet()) {
                if (i++ == 4) {
                    sb.append(" \u2026");
                    break;
                }
                sb.append(" /").append(k);
            }
        }
        return sb.toString();
    }

    private static String filter(PdfDatei d, Map<String, Object> m) throws IOException {
        Object f = d.aufloesen(m.get("Filter"));
        if (f instanceof PdfParser.Name) {
            return ", /" + ((PdfParser.Name) f).wert;
        }
        if (f instanceof List) {
            StringBuilder sb = new StringBuilder(",");
            for (Object o : (List<?>) f) {
                String n = PdfDatei.name(d.aufloesen(o));
                if (n != null) {
                    sb.append(" /").append(n);
                }
            }
            return sb.toString();
        }
        return ", ungefiltert";
    }

    private static String wert(Object w) {
        if (w instanceof byte[]) {
            byte[] b = (byte[]) w;
            return "Zeichenkette, " + b.length + " Byte";
        }
        if (w instanceof List) {
            return "Feld mit " + ((List<?>) w).size() + " Elementen";
        }
        if (w instanceof PdfParser.Name) {
            return "Name /" + ((PdfParser.Name) w).wert;
        }
        return w == PdfParser.NULL ? "null" : "Wert " + w;
    }

    /** Querverweistabellen mit ihrem Trailer (Querverweis-Stroeme sind Objekte). */
    private static void querverweise(PdfDatei d, Ergebnis e) throws IOException {
        for (long[] a : d.abschnitte) {
            if (a[2] != 0 || a[1] <= a[0]) {
                continue;
            }
            String t = new String(d.q.bytes(a[0], (int) Math.min(a[1] - a[0], 1 << 22)), StandardCharsets.ISO_8859_1);
            int tr = t.lastIndexOf("trailer");
            long trailer = tr < 0 ? a[1] : a[0] + tr;
            e.block(0, "xref", a[0], trailer - a[0], 4, "Querverweistabelle (Fassung " + a[3] + ")");
            if (tr >= 0) {
                e.block(0, "trailer", trailer, a[1] - trailer, 7, "Trailer der Fassung " + a[3]);
            }
        }
    }

    /** Jedes "startxref n %%EOF" am Ende einer Fassung. */
    private static void startxref(PdfDatei d, Ergebnis e) throws IOException {
        int block = 1 << 20;
        for (long pos = 0; pos < d.n; pos += block - 32) {
            int len = (int) Math.min(block, d.n - pos);
            String t = new String(d.q.bytes(pos, len), StandardCharsets.ISO_8859_1);
            int i = t.indexOf("startxref");
            while (i >= 0) {
                if (pos == 0 || i >= 32) {
                    int eof = t.indexOf("%%EOF", i);
                    int ende = eof < 0 ? Math.min(t.length(), i + 40) : eof + 5;
                    while (ende < t.length() && (t.charAt(ende) == '\n' || t.charAt(ende) == '\r')) {
                        ende++;
                    }
                    String zahl = t.substring(i + 9, Math.min(t.length(), i + 40)).trim();
                    int z = 0;
                    while (z < zahl.length() && Character.isDigit(zahl.charAt(z))) {
                        z++;
                    }
                    e.block(0, "startxref", pos + i, ende - i, 9, "Querverweise bei " + zahl.substring(0, z)
                            + (eof < 0 ? ", ohne %%EOF" : ", %%EOF"));
                }
                i = t.indexOf("startxref", i + 9);
            }
            if (len < block) {
                break;
            }
        }
    }
}
