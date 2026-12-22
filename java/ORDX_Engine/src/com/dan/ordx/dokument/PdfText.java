package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.text.Textfluss;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.ArrayDeque;
import java.util.ArrayList;
import java.util.Deque;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.Set;
import java.util.TreeSet;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Text einer PDF-Datei (ab 0.7.1): fuehrt die Inhaltsstroeme der Seiten aus,
 * soweit sie Text setzen (ISO 32000-1, 9.4), auch in Form-XObjects, und nimmt
 * die Zeichen in dieser Folge. PDF kennt keine Woerter und Zeilen, nur Orte:
 * Eine Luecke ab 0,18 Geviert ist ein Leerzeichen, ab 2 Geviert ein
 * Tabulator, ein Sprung der Grundlinie um mehr als eine halbe Schriftgroesse
 * oder zurueck eine neue Zeile. /ActualText geht vor den Zeichen, die es
 * ersetzt. Ein Wort, das am Zeilenende getrennt ist, wird zusammengefuegt.
 *
 * Liest auch Dateien ohne brauchbare Querverweise (F15), an denen AUTO_FILTER
 * von Oracle Text scheitert. Verschluesselte Dateien geben keinen Text.
 */
public final class PdfText {

    private static final int MAX_TIEFE = 12;
    private static final int MAX_BEFEHLE = 5000000;
    private static final double WORT = 0.18;
    private static final double SPALTE = 2;
    private static final double[] EINHEIT = {1, 0, 0, 1, 0, 0};
    private static final Pattern GETRENNT = Pattern.compile("(\\p{L})-\\n(\\p{Ll}+)");
    /** Vor diesen Woertern steht ein Ergaenzungsstrich ("Nord- und Ostsee"), keine Trennung. */
    private static final String NACH_STRICH = " und oder bis sowie bzw beziehungsweise and or to ";

    /** Grafik- und Textzustand (q und Q). */
    static final class Zustand {
        double[] ctm = EINHEIT;
        PdfTextschrift schrift;
        double groesse = 1;
        double zeichenabstand;
        double wortabstand;
        double skalierung = 1;
        double zeilenabstand;

        Zustand kopie() {
            Zustand z = new Zustand();
            z.ctm = ctm;
            z.schrift = schrift;
            z.groesse = groesse;
            z.zeichenabstand = zeichenabstand;
            z.wortabstand = wortabstand;
            z.skalierung = skalierung;
            z.zeilenabstand = zeilenabstand;
            return z;
        }
    }

    private final PdfDatei d;
    private final Ergebnis e;
    private final Textfluss aus = new Textfluss();
    private final Map<Object, PdfTextschrift> schriften = new HashMap<Object, PdfTextschrift>();
    private final Set<Object> offeneFormen = new HashSet<Object>();
    private final Set<String> stumm = new TreeSet<String>();
    private final Deque<Boolean> markiert = new ArrayDeque<Boolean>();
    private int ohneUnicode;
    private int befehle;
    private int defekt;
    private String grund;

    private Zustand z = new Zustand();
    private double[] tm = EINHEIT;
    private double[] tlm = EINHEIT;

    /** Ende des letzten Zeichens: Ort auf der Seite, Matrix und Groesse; null am Anfang einer Seite. */
    private double[] vorher;
    private double vorGroesse;

    /** ActualText eines markierten Bereichs, bis er ausgegeben ist; Bereiche mit ActualText unterdruecken Zeichen. */
    private String ersatz;
    private int ersatzTiefe;

    private PdfText(PdfDatei d, Ergebnis e) {
        this.d = d;
        this.e = e;
    }

    /**
     * @param e Ergebnis der Analyse (DokumentLeser); bekommt die Befunde zum Text
     * @return der Text, vielleicht leer; null, wenn die Datei keinen hergibt (dann steht der Grund im Ergebnis)
     */
    public static String lesen(Quelle q, Ergebnis e) throws IOException {
        if (Boolean.TRUE.equals(e.wert("verschluesselt"))) {
            e.befund(Meldung.KEIN_TEXT, "PDF ist verschluesselt");
            return null;
        }
        PdfDatei d = new PdfDatei(q);
        try {
            Map<String, Object> katalog = oeffnen(d);
            if (katalog == null) {
                e.befund(Meldung.KEIN_TEXT, "Katalog der PDF-Datei nicht gefunden");
                return null;
            }
            PdfText t = new PdfText(d, e);
            t.seiten(katalog.get("Pages"), new HashMap<String, Object>(), new HashSet<Object>(), 0);
            t.befunde();
            return zusammenfuegen(t.aus.toString());
        } catch (IllegalArgumentException | ClassCastException | PdfParser.Ende x) {
            e.befund(Meldung.KEIN_TEXT, "PDF nicht lesbar: " + x.getMessage());
            return null;
        }
    }

    /** Wie PdfLeser: Querverweise, sonst Objekte selbst suchen. */
    private static Map<String, Object> oeffnen(PdfDatei d) throws IOException {
        d.querverweise();
        Map<String, Object> katalog = null;
        if (d.problem == null) {
            try {
                katalog = d.verzeichnis(d.trailer.get("Root"));
            } catch (IllegalArgumentException x) {
                katalog = null;
            }
        }
        if (katalog == null) {
            d.wiederherstellen();
            katalog = d.verzeichnis(d.trailer.get("Root"));
        }
        return katalog;
    }

    private void befunde() {
        if (ohneUnicode > 0) {
            e.befund(Meldung.TEXT_OHNE_UNICODE, ohneUnicode, String.join(", ", stumm));
        }
        if (defekt > 0) {
            e.befund(Meldung.TEXT_UNVOLLSTAENDIG, grund + (defekt > 1 ? " (und " + (defekt - 1) + " weitere)" : ""));
        }
    }

    private void defekt(String text) {
        if (defekt++ == 0) {
            grund = text;
        }
    }

    // ------------------------------------------------------------- Seiten

    private void seiten(Object knoten, Map<String, Object> geerbt, Set<Object> gesehen, int tiefe) throws IOException {
        if (tiefe > 64 || knoten instanceof PdfParser.Ref && !gesehen.add(knoten)) {
            defekt("Seitenbaum fehlerhaft");
            return;
        }
        Map<String, Object> k = d.verzeichnis(knoten);
        if (k == null) {
            defekt("Seite fehlt");
            return;
        }
        Map<String, Object> mittel = d.verzeichnis(k.get("Resources"));
        if (mittel == null) {
            mittel = geerbt;
        }
        Object kinder = d.aufloesen(k.get("Kids"));
        if (kinder instanceof List && !"Page".equals(PdfDatei.name(d.aufloesen(k.get("Type"))))) {
            for (Object kind : (List<?>) kinder) {
                seiten(kind, mittel, gesehen, tiefe + 1);
            }
            return;
        }
        byte[] inhalt = inhalt(d.aufloesen(k.get("Contents")));
        z = new Zustand();
        vorher = null;
        ersatz = null;
        ersatzTiefe = 0;
        markiert.clear();
        aus.leer(Textfluss.LEERZEILE);
        ausfuehren(inhalt, mittel, 0);
    }

    /** /Contents: ein Strom oder mehrere, die zusammen einer sind. */
    private byte[] inhalt(Object c) throws IOException {
        List<Object> stroeme = new ArrayList<Object>();
        if (c instanceof List) {
            for (Object o : (List<?>) c) {
                stroeme.add(d.aufloesen(o));
            }
        } else {
            stroeme.add(c);
        }
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (Object s : stroeme) {
            if (s instanceof PdfParser.Strom) {
                try {
                    byte[] b = d.daten((PdfParser.Strom) s);
                    o.write(b, 0, b.length);
                    o.write('\n');
                } catch (IllegalArgumentException x) {
                    defekt("Inhalt einer Seite nicht lesbar: " + x.getMessage());
                }
            }
        }
        return o.toByteArray();
    }

    // ------------------------------------------------------------ Befehle

    private void ausfuehren(byte[] b, Map<String, Object> mittel, int tiefe) throws IOException {
        PdfParser p = new PdfParser(b, 0, true);
        List<Object> operanden = new ArrayList<Object>();
        Deque<Zustand> stapel = new ArrayDeque<Zustand>();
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
            if (!(o instanceof PdfParser.Wort) || o == PdfParser.NULL) {
                operanden.add(o);
                continue;
            }
            if (++befehle > MAX_BEFEHLE) {
                defekt("mehr als " + MAX_BEFEHLE + " Befehle");
                return;
            }
            String w = ((PdfParser.Wort) o).wert;
            if (w.equals("q")) {
                stapel.push(z.kopie());
            } else if (w.equals("Q")) {
                if (!stapel.isEmpty()) {
                    z = stapel.pop();
                }
            } else if (w.equals("BI")) {
                bildUeberspringen(p);
            } else if (w.equals("Do")) {
                form(operanden, mittel, tiefe);
            } else {
                befehl(w, operanden, mittel);
            }
            operanden.clear();
        }
    }

    private void befehl(String w, List<Object> o, Map<String, Object> mittel) throws IOException {
        switch (w) {
            case "cm":
                if (o.size() >= 6) {
                    z.ctm = mal(matrix(o), z.ctm);
                }
                break;
            case "BT":
                tm = EINHEIT;
                tlm = EINHEIT;
                break;
            case "Tf":
                if (o.size() >= 2) {
                    z.schrift = schrift(o.get(0), mittel);
                    z.groesse = zahl(o, 1);
                }
                break;
            case "Tc":
                z.zeichenabstand = zahl(o, 0);
                break;
            case "Tw":
                z.wortabstand = zahl(o, 0);
                break;
            case "Tz":
                z.skalierung = zahl(o, 0) / 100;
                break;
            case "TL":
                z.zeilenabstand = zahl(o, 0);
                break;
            case "Td":
                weiter(zahl(o, 0), zahl(o, 1));
                break;
            case "TD":
                z.zeilenabstand = -zahl(o, 1);
                weiter(zahl(o, 0), zahl(o, 1));
                break;
            case "Tm":
                if (o.size() >= 6) {
                    tm = matrix(o);
                    tlm = tm;
                }
                break;
            case "T*":
                weiter(0, -z.zeilenabstand);
                break;
            case "Tj":
                zeigen(letzter(o));
                break;
            case "'":
                weiter(0, -z.zeilenabstand);
                zeigen(letzter(o));
                break;
            case "\"":
                z.wortabstand = zahl(o, 0);
                z.zeichenabstand = zahl(o, 1);
                weiter(0, -z.zeilenabstand);
                zeigen(letzter(o));
                break;
            case "TJ":
                if (letzter(o) instanceof List) {
                    for (Object x : (List<?>) letzter(o)) {
                        if (x instanceof Number) {
                            ruecken(-((Number) x).doubleValue() / 1000 * z.groesse * z.skalierung);
                        } else {
                            zeigen(x);
                        }
                    }
                }
                break;
            case "BMC":
                markiert.push(Boolean.FALSE);
                break;
            case "BDC":
                bereich(letzter(o), mittel);
                break;
            case "EMC":
                bereichEnde();
                break;
            default:
                break;                     // malt oder stellt etwas ein, das den Text nicht aendert
        }
    }

    private static Object letzter(List<Object> o) {
        return o.isEmpty() ? null : o.get(o.size() - 1);
    }

    private static double zahl(List<Object> o, int i) {
        return i < o.size() ? PdfTextschrift.zahl(o.get(i), 0) : 0;
    }

    private static double[] matrix(List<Object> o) {
        double[] m = new double[6];
        for (int i = 0; i < 6; i++) {
            m[i] = zahl(o, i);
        }
        return m;
    }

    /** a mal b (erst a, dann b). */
    private static double[] mal(double[] a, double[] b) {
        return new double[] {
            a[0] * b[0] + a[1] * b[2], a[0] * b[1] + a[1] * b[3],
            a[2] * b[0] + a[3] * b[2], a[2] * b[1] + a[3] * b[3],
            a[4] * b[0] + a[5] * b[2] + b[4], a[4] * b[1] + a[5] * b[3] + b[5]};
    }

    private void weiter(double x, double y) {
        tlm = mal(new double[] {1, 0, 0, 1, x, y}, tlm);
        tm = tlm;
    }

    private void ruecken(double x) {
        tm = mal(new double[] {1, 0, 0, 1, x, 0}, tm);
    }

    private PdfTextschrift schrift(Object name, Map<String, Object> mittel) throws IOException {
        Map<String, Object> alle = mittel == null ? null : d.verzeichnis(mittel.get("Font"));
        Object o = alle == null || !(name instanceof PdfParser.Name) ? null : alle.get(((PdfParser.Name) name).wert);
        if (o == null) {
            return null;
        }
        PdfTextschrift s = schriften.get(o);
        if (s == null) {
            Map<String, Object> f = d.verzeichnis(o);
            if (f == null) {
                return null;
            }
            s = PdfTextschrift.lesen(d, f);
            schriften.put(o, s);
        }
        return s;
    }

    /** Inline-Bild: hinter "ID", ein Leerzeichen und die Daten bis "EI" zwischen Leerraum. */
    private static void bildUeberspringen(PdfParser p) {
        byte[] b = p.b;
        while (p.pos + 1 < b.length) {
            if (b[p.pos] == 'I' && b[p.pos + 1] == 'D' && p.pos > 0 && PdfParser.leer(b[p.pos - 1] & 0xFF)
                    && (p.pos + 2 >= b.length || PdfParser.leer(b[p.pos + 2] & 0xFF))) {
                p.pos += 3;
                break;
            }
            p.pos++;
        }
        while (p.pos + 2 < b.length) {
            if (PdfParser.leer(b[p.pos] & 0xFF) && b[p.pos + 1] == 'E' && b[p.pos + 2] == 'I'
                    && (p.pos + 3 >= b.length || PdfParser.leer(b[p.pos + 3] & 0xFF))) {
                p.pos += 3;
                return;
            }
            p.pos++;
        }
        p.pos = b.length;
    }

    private void form(List<Object> operanden, Map<String, Object> mittel, int tiefe) throws IOException {
        Object name = letzter(operanden);
        Map<String, Object> alle = mittel == null ? null : d.verzeichnis(mittel.get("XObject"));
        Object verweis = alle == null || !(name instanceof PdfParser.Name) ? null
            : alle.get(((PdfParser.Name) name).wert);
        Object x = d.aufloesen(verweis);
        if (!(x instanceof PdfParser.Strom)
                || !"Form".equals(PdfDatei.name(d.aufloesen(((PdfParser.Strom) x).dict.get("Subtype"))))) {
            return;
        }
        if (tiefe >= MAX_TIEFE || !offeneFormen.add(verweis)) {
            return;
        }
        PdfParser.Strom s = (PdfParser.Strom) x;
        Zustand davor = z;
        double[] tmDavor = tm;
        double[] tlmDavor = tlm;
        z = z.kopie();
        Object m = d.aufloesen(s.dict.get("Matrix"));
        if (m instanceof List && ((List<?>) m).size() >= 6) {
            z.ctm = mal(matrix(new ArrayList<Object>((List<?>) m)), z.ctm);
        }
        Map<String, Object> eigene = d.verzeichnis(s.dict.get("Resources"));
        try {
            ausfuehren(d.daten(s), eigene == null ? mittel : eigene, tiefe + 1);
        } catch (IllegalArgumentException f) {
            defekt("Formular im Inhalt nicht lesbar: " + f.getMessage());
        }
        z = davor;
        tm = tmDavor;
        tlm = tlmDavor;
        offeneFormen.remove(verweis);
    }

    // ------------------------------------------------- markierte Bereiche

    private void bereich(Object eigenschaften, Map<String, Object> mittel) throws IOException {
        Object v = eigenschaften;
        if (v instanceof PdfParser.Name && mittel != null) {
            Map<String, Object> alle = d.verzeichnis(mittel.get("Properties"));
            v = alle == null ? null : alle.get(((PdfParser.Name) v).wert);
        }
        Map<String, Object> m = d.verzeichnis(v);
        Object t = m == null ? null : d.aufloesen(m.get("ActualText"));
        boolean mitText = t instanceof byte[];
        if (mitText) {
            if (ersatzTiefe == 0) {
                ersatz = PdfLeser.text((byte[]) t);
            }
            ersatzTiefe++;
        }
        markiert.push(mitText);
    }

    private void bereichEnde() {
        if (markiert.isEmpty() || !markiert.pop()) {
            return;
        }
        ersatzTiefe--;
        if (ersatzTiefe == 0 && ersatz != null) {
            aus.text(ersatz);              // ein Bereich ohne Zeichen
            ersatz = null;
        }
    }

    // --------------------------------------------------------------- Text

    private void zeigen(Object o) {
        if (!(o instanceof byte[]) || z.schrift == null) {
            if (o instanceof byte[] && ((byte[]) o).length > 0) {
                ohneUnicode += ((byte[]) o).length;
                stumm.add("Schrift fehlt");
            }
            return;
        }
        byte[] b = (byte[]) o;
        PdfTextschrift f = z.schrift;
        int schritt = f.zweiByte ? 2 : 1;
        for (int i = 0; i + schritt <= b.length; i += schritt) {
            int code = f.zweiByte ? (b[i] & 0xFF) << 8 | b[i + 1] & 0xFF : b[i] & 0xFF;
            String u = f.unicode(code);
            setzen(u, f);
            double w = f.breite(code) / 1000 * z.groesse + z.zeichenabstand
                + (code == 32 && !f.zweiByte ? z.wortabstand : 0);
            ruecken(w * z.skalierung);
            vorher = mal(tm, z.ctm);
            vorGroesse = Math.abs(z.groesse);
        }
    }

    /** Gibt ein Zeichen aus, davor den Leerraum, den sein Ort ergibt. */
    private void setzen(String u, PdfTextschrift f) {
        if (ersatzTiefe > 0) {
            if (ersatz != null) {
                abstand();
                aus.text(ersatz);
                ersatz = null;
            }
            return;
        }
        if (u == null) {
            ohneUnicode++;
            stumm.add(f.name);
            return;
        }
        abstand();
        aus.text(u);
    }

    /** Vergleicht den Ort mit dem Ende des letzten Zeichens, gemessen im Textraum des letzten. */
    private void abstand() {
        if (vorher == null) {
            return;
        }
        double[] hier = mal(tm, z.ctm);
        double dx = hier[4] - vorher[4];
        double dy = hier[5] - vorher[5];
        double det = vorher[0] * vorher[3] - vorher[1] * vorher[2];
        double g = Math.max(1e-6, vorGroesse);
        if (Math.abs(det) < 1e-12) {
            aus.leer(Textfluss.ZEILE);
            return;
        }
        double quer = (dx * vorher[3] - dy * vorher[2]) / det;
        double hoch = (dy * vorher[0] - dx * vorher[1]) / det;
        // die groessere der beiden Schriften zaehlt: nach einer hochgestellten Zahl geht es in derselben Zeile weiter
        double jetzt = Math.abs(z.groesse) * Math.sqrt(Math.abs((hier[0] * hier[3] - hier[1] * hier[2]) / det));
        if (Math.abs(hoch) > 0.5 * Math.max(g, jetzt) || quer < -1.5 * g) {
            aus.leer(Textfluss.ZEILE);
        } else if (quer > SPALTE * g) {
            aus.leer(Textfluss.TABULATOR);
        } else if (quer > WORT * g) {
            aus.leer(Textfluss.LEERZEICHEN);
        }
    }

    /** Trennungen am Zeilenende aufheben: weiche immer, Striche nur vor einem kleinen Buchstaben. */
    static String zusammenfuegen(String t) {
        String s = t.replace("\u00ad\n", "");
        if (s.indexOf("-\n") < 0) {
            return s;
        }
        Matcher m = GETRENNT.matcher(s);
        StringBuffer sb = new StringBuffer(s.length());
        while (m.find()) {
            boolean ergaenzung = NACH_STRICH.contains(" " + m.group(2) + " ");
            m.appendReplacement(sb, Matcher.quoteReplacement(ergaenzung ? m.group() : m.group(1) + m.group(2)));
        }
        m.appendTail(sb);
        return sb.toString();
    }
}
