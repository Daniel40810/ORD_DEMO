package com.dan.ordx;

import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.merkmal.Aehnlichkeit;
import com.dan.ordx.merkmal.Merkmale;
import com.dan.ordx.merkmal.Merkmalsrechner;
import com.dan.ordx.quelle.ByteQuelle;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.List;
import java.util.Locale;
import java.util.Random;
import javax.imageio.ImageIO;

/**
 * Faelle der Merkmale und der Aehnlichkeit (Stufe 6a): Bilder mit bekanntem
 * Ergebnis, Transparenz, Groesse, Textform, der Farbtransport gegen alle
 * Zuordnungen durchgerechnet, Rechenregeln (symmetrisch, Dreiecksungleichung),
 * Gewichte, Fehlerfaelle; mit media/ dazu jedes Archivbild gegen veraenderte
 * Fassungen von sich selbst.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 * Protokoll: doc/pruefung/stufe6_merkmalfaelle.txt
 */
public final class MerkmalFaelle {

    private static int ok;
    private static int fehler;
    private static final StringBuilder PROTOKOLL = new StringBuilder();

    private MerkmalFaelle() {
    }

    public static void main(String[] args) throws Exception {
        zeile("ORDX Merkmalfaelle - Engine " + Version.ENGINE + ", Java " + System.getProperty("java.version"));
        zeile("");
        bilder();
        textform();
        abstaende();
        transport();
        gewichte();
        fehlerfaelle();
        File d = new File(".").getAbsoluteFile();
        for (int i = 0; i < 6 && d != null && !new File(d, "doc/pruefung").isDirectory(); i++) {
            d = d.getParentFile();
        }
        fassungen(d == null ? null : new File(d, "media/bilder"));
        zeile("----------------------------------------");
        zeile("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler);
        if (d != null) {
            File datei = new File(d, "doc/pruefung/stufe6_merkmalfaelle.txt");
            Files.write(datei.toPath(), PROTOKOLL.toString().getBytes(StandardCharsets.UTF_8));
            System.out.println("Protokoll: " + datei.getPath());
        }
        System.exit(fehler == 0 ? 0 : 1);
    }

    // -------------------------------------------------------------- Bilder

    /** Ein kleines Bild aus einer Regel. */
    interface Maler {
        int argb(int x, int y);
    }

    private static Merkmale merkmale(int w, int h, Maler m) throws IOException, Bearbeitungsfehler {
        return Merkmalsrechner.rechnen(Werkstatt.lesen(new ByteQuelle(png(w, h, m)), null));
    }

    private static void bilder() throws IOException, Bearbeitungsfehler {
        zeile("== Bilder mit bekanntem Ergebnis");
        Merkmale e = merkmale(60, 40, (x, y) -> 0xFF336699);
        gleich("eine Farbe", "336699|336699:100|" + mal(9, "336699") + "|100 0 0 0 0", e.text());

        Merkmale s = merkmale(100, 100, (x, y) -> x < 50 ? 0xFF000000 : 0xFFFFFFFF);
        gleich("halb Schwarz, halb Weiss: Farbe und Histogramm", "808080 000000:50 FFFFFF:50",
                s.farbtext() + " " + s.histogrammtext());
        gleich("  Kontrast 100, ganz gerichtet, Linie senkrecht (90 Grad), 2 von 98 Spalten Kante",
                "100 100 90 2.0408", werte(s, 1, 2, 3, 4));
        gleich("  Position: oben links Schwarz, oben rechts Weiss",
                "000000 FFFFFF", s.positionstext().substring(0, 6) + " " + s.positionstext().substring(14, 20));
        Merkmale q = merkmale(100, 100, (x, y) -> y < 50 ? 0xFF000000 : 0xFFFFFFFF);
        gleich("waagerechte Kante: 0 Grad", "0", werte(q, 3));
        Merkmale d1 = merkmale(100, 100, (x, y) -> x + y < 100 ? 0xFF000000 : 0xFFFFFFFF);
        gleich("Kante von unten links nach oben rechts: 45 Grad", "45", werte(d1, 3));
        Merkmale d2 = merkmale(100, 100, (x, y) -> x - y < 0 ? 0xFF000000 : 0xFFFFFFFF);
        gleich("Kante von oben links nach unten rechts: 135 Grad", "135", werte(d2, 3));

        Merkmale fein = merkmale(100, 100, (x, y) -> ((x / 2 + y / 2) & 1) == 0 ? 0xFF404040 : 0xFFC0C0C0);
        Merkmale grob = merkmale(100, 100, (x, y) -> ((x / 16 + y / 16) & 1) == 0 ? 0xFF404040 : 0xFFC0C0C0);
        pruefe("Schachbrett: 2 Punkte fein, 16 Punkte grob (" + werte(fein, 0) + " < " + werte(grob, 0) + ")",
                fein.textur()[0] < 200000 && grob.textur()[0] > 400000, "");
        pruefe("  beide ungerichtet", fein.textur()[2] < 50000 && grob.textur()[2] < 50000, fein.texturtext() + " / "
                + grob.texturtext());

        Merkmale h = merkmale(40, 40, (x, y) -> x < 20 ? 0xFFFF0000 : 0x0000FF00);
        gleich("rechte Haelfte durchsichtig: zaehlt nicht", "FF0000 FF0000:100", h.farbtext() + " "
                + h.histogrammtext());
        Merkmale a = merkmale(40, 40, (x, y) -> x < 20 ? 0xFFFF0000 : 0x550000FF);
        gleich("halb durchsichtig zaehlt mit seinem Alphawert (85 von 255)", "BF0040 FF0000:75 0000FF:25",
                a.farbtext() + " " + a.histogrammtext());
        Merkmale g = merkmale(30, 30, (x, y) -> 0x0000FF00);
        gleich("ganz durchsichtig: gilt ohne Alphakanal", "00FF00", g.farbtext());
        gleich("ein Pixel", "0A0B0C|0A0B0C:100|" + mal(9, "0A0B0C") + "|100 0 0 0 0",
                merkmale(1, 1, (x, y) -> 0xFF0A0B0C).text());
        gleich("sehr schmal (1000 x 2)", "FFFFFF|FFFFFF:100|" + mal(9, "FFFFFF") + "|100 0 0 0 0",
                merkmale(1000, 2, (x, y) -> 0xFFFFFFFF).text());

        Maler neun = (x, y) -> 0xFF000000 | (x / 30 * 100 + 27) << 16 | (y / 30 * 100 + 27) << 8 | 0x40;
        Merkmale gross = merkmale(90, 90, neun);
        gleich("Farbe nach Position: neun Felder zeilenweise", "1B1B40 7F1B40 E31B40 1B7F40 7F7F40 E37F40 1BE340 "
                + "7FE340 E3E340", gross.positionstext());
        Maler vier = (x, y) -> (x < 160 ? y < 120 ? 0xFF204060 : 0xFF806040 : y < 120 ? 0xFFE0E0C0 : 0xFF105010);
        Merkmale v4 = merkmale(400, 300, vier);
        Merkmale v1 = merkmale(100, 75, (x, y) -> vier.argb(4 * x, 4 * y));
        gleich("viermal so gross: dieselben Merkmale", v1.text(), v4.text());
        Merkmale krumm = merkmale(237, 171, (x, y) -> vier.argb(x * 400 / 237, y * 300 / 171));
        int[] k = Aehnlichkeit.alle(v4, krumm);
        pruefe("krumme Groesse (237 x 171): Score unter 2 " + scores(k), Aehnlichkeit.zusammen(k, null) < 20000, "");
        int summe = 0;
        for (int x : krumm.anteile()) {
            summe += x;
        }
        pruefe("Anteile ergeben genau 100 Prozent", summe == 1000000, String.valueOf(summe));

        Ergebnis j = Merkmalsrechner.ergebnis(new ByteQuelle(png(60, 40, (x, y) -> 0xFF336699)), "x.png");
        gleich("als Ergebnis: Format, Masse, Merkmale", "OK PNGF 60x40 24BITRGB 336699", j.status() + " "
                + j.format() + " " + j.wert("breite") + "x" + j.wert("hoehe") + " " + j.wert("inhaltsformat") + " "
                + j.wert("farbe"));
    }

    // ------------------------------------------------------------ Textform

    private static void textform() throws Bearbeitungsfehler {
        zeile("== Textform");
        String t = "8D9598|6484B1:25.1429 A0AFC6:0.5|6383B2 6384B2|54.8237 21.4723 46.0299 179.9999 28";
        gleich("lesen und schreiben", t, Merkmale.lesen(t).text());
        gleich("alles darf fehlen", "|||", Merkmale.lesen("|||").text());
        gleich("null = alles fehlt", "|||", Merkmale.lesen(null).text());
        gleich("klein geschrieben, mehr Stellen, Leerraum", "ABCDEF|ABCDEF:12.3457||",
                Merkmale.lesen(" abcdef | abcdef:12.34565  ||").text());
        gleich("ganze Zahlen und .5", "|000000:100 FFFFFF:0.5||", Merkmale.lesen("|000000:100 FFFFFF:.5||").text());
        gleich("Richtung 180 Grad = 0", "|||1 1 1 0 1", Merkmale.lesen("|||1 1 1 180 1").text());
        for (String f : new String[] {"8D9598", "8D959|||", "8D959G|||", "|8D9598|||", "|8D9598:||", "|8D9598:-1||",
            "|8D9598:1,5||", "|8D9598:1e3||", "||" + mal(10, "000000") + "|", "|||1 2 3", "|||1 2 3 4 5 6",
            "|" + mal(101, "000000:1") + "||", "|000000:99999999999||"}) {
            String c = "kein Fehler";
            try {
                Merkmale.lesen(f);
            } catch (Bearbeitungsfehler x) {
                c = x.befund().code();
            }
            gleich("falsch: " + (f.length() > 40 ? f.substring(0, 37) + "..." : f), "ORDX-0701", c);
        }
    }

    // ----------------------------------------------------------- Abstaende

    private static void abstaende() throws Bearbeitungsfehler {
        zeile("== Abstaende");
        gleich("Schwarz zu Weiss", "100", zahl(Aehnlichkeit.farbabstand(0x000000, 0xFFFFFF)));
        gleich("Rot zu Schwarz: 1 durch Wurzel 3", "57.735", zahl(Aehnlichkeit.farbabstand(0xFF0000, 0)));
        gleich("gleich", "0", zahl(Aehnlichkeit.farbabstand(0x123456, 0x123456)));
        gleich("alle vier Merkmale gleich", "0;0;0;0", Aehnlichkeit.text(
                "8D9598|6484B1:25 A0AFC6:75|6383B2 6384B2|50 20 40 170 30",
                "8D9598|6484B1:25 A0AFC6:75|6383B2 6384B2|50 20 40 170 30"));
        gleich("fehlende Merkmale bleiben leer", "57.735;;;", Aehnlichkeit.text("FF0000|FF0000:100||1 2 3 4 5",
                "000000|||"));
        gleich("Position: Mittel der Felder", ";;50;", Aehnlichkeit.text("||000000 000000|", "||000000 FFFFFF|"));
        gleich("Textur: Mittel der fuenf Unterschiede", ";;;6", Aehnlichkeit.text("|||50 20 0 0 30",
                "|||60 10 0 90 40"));
        gleich("Textur: 90 Grad zaehlen ganz, wenn beide gerichtet sind", ";;;20", Aehnlichkeit.text(
                "|||50 20 100 0 30", "|||50 20 100 90 30"));
        gleich("Textur: 175 und 5 Grad liegen 10 Grad auseinander", ";;;2.2222", Aehnlichkeit.text(
                "|||50 20 100 175 30", "|||50 20 100 5 30"));
        gleich("Textur: Richtung wiegt wie die kleinere Gerichtetheit", ";;;12", Aehnlichkeit.text(
                "|||50 20 60 0 30", "|||50 20 40 90 30"));
    }

    // ----------------------------------------------------------- Transport

    private static void transport() throws Bearbeitungsfehler {
        zeile("== Farbtransport (Histogramm)");
        gleich("Schwarz nach Weiss", "100", hist("000000:100", "FFFFFF:100"));
        gleich("halb Schwarz, halb Weiss gegen Schwarz", "50", hist("000000:50 FFFFFF:50", "000000:100"));
        gleich("andere Reihenfolge", "0", hist("000000:50 FFFFFF:50", "FFFFFF:50 000000:50"));
        gleich("Nachbarfeld kostet wenig", "0.3922", hist("7F7F7F:100", "808080:100"));
        gleich("Teilsuche: 30 Prozent Rot, das Bild hat 40", "0", hist("FF0000:30", "FF0000:40 0000FF:60"));
        gleich("Teilsuche: 60 Prozent Rot, das Bild hat 30 Rot und 70 Schwarz", "28.8675",
                hist("FF0000:60", "FF0000:30 000000:70"));
        gleich("mehr als 100 Prozent: wird verkleinert", "0", hist("FF0000:100 0000FF:100", "FF0000:50 0000FF:50"));
        gleich("auch das Bild ist nur ein Teil", "50", hist("000000:100", "000000:20 FFFFFF:20"));
        gleich("Histogramm ohne Anteile: nicht vergleichbar", "", hist("000000:0", "000000:100"));

        // gegen alle 40320 Zuordnungen von je acht Achteln
        Random z = new Random(6);
        int gut = 0;
        String erster = "";
        int n = 60;
        for (int t = 0; t < n; t++) {
            int[] a = new int[8];
            int[] b = new int[8];
            for (int i = 0; i < 8; i++) {
                a[i] = z.nextInt(0x1000000);
                b[i] = z.nextInt(0x1000000);
            }
            int ist = Aehnlichkeit.histogramm(achtel(a), achtel(b));
            long soll = guenstigste(a, b, 0, new boolean[8]);
            if (Math.abs(ist - soll / 8.0) <= 0.5) {
                gut++;
            } else if (erster.isEmpty()) {
                erster = ist + " statt " + soll / 8.0;
            }
        }
        pruefe(n + " zufaellige Paare: so gut wie die beste von 40320 Zuordnungen", gut == n, gut + "; " + erster);

        int sym = 0;
        int drei = 0;
        n = 400;
        for (int t = 0; t < n; t++) {
            Merkmale a = zufall(z);
            Merkmale b = zufall(z);
            Merkmale c = zufall(z);
            int ab = Aehnlichkeit.histogramm(a, b);
            sym += ab == Aehnlichkeit.histogramm(b, a) ? 1 : 0;
            drei += ab <= Aehnlichkeit.histogramm(a, c) + Aehnlichkeit.histogramm(c, b) + 2 ? 1 : 0;
        }
        pruefe(n + " Paare: hin und zurueck gleich", sym == n, String.valueOf(sym));
        pruefe(n + " Dreiecke: kein Umweg ist kuerzer", drei == n, String.valueOf(drei));
        Merkmale[] g = new Merkmale[2];
        for (int k = 0; k < 2; k++) {
            StringBuilder b = new StringBuilder("|");
            for (int i = 0; i < 100; i++) {
                b.append(i > 0 ? " " : "").append(String.format(Locale.ROOT, "%06X:1", z.nextInt(0x1000000)));
            }
            g[k] = Merkmale.lesen(b.append("||").toString());
        }
        long t0 = System.nanoTime();
        int s = Aehnlichkeit.histogramm(g[0], g[1]);
        long ms = (System.nanoTime() - t0) / 1000000L;
        pruefe("zwei Histogramme mit 100 Farben: " + zahl(s) + " in " + ms + " ms", s > 0 && ms < 3000, "");
    }

    private static Merkmale achtel(int[] farben) throws Bearbeitungsfehler {
        StringBuilder b = new StringBuilder("|");
        for (int f : farben) {
            b.append(String.format(Locale.ROOT, "%06X:12.5 ", f));
        }
        return Merkmale.lesen(b.append("||").toString());
    }

    private static long guenstigste(int[] a, int[] b, int i, boolean[] weg) {
        if (i == a.length) {
            return 0;
        }
        long m = Long.MAX_VALUE;
        for (int j = 0; j < b.length; j++) {
            if (!weg[j]) {
                weg[j] = true;
                m = Math.min(m, Aehnlichkeit.farbabstand(a[i], b[j]) + guenstigste(a, b, i + 1, weg));
                weg[j] = false;
            }
        }
        return m;
    }

    /** Histogramm mit bis zu 30 Farben, zusammen 100 Prozent. */
    private static Merkmale zufall(Random z) throws Bearbeitungsfehler {
        int n = 1 + z.nextInt(30);
        int rest = 1000000;
        StringBuilder b = new StringBuilder("|");
        for (int i = 0; i < n; i++) {
            int a = i == n - 1 ? rest : z.nextInt(rest / 2 + 1);
            rest -= a;
            b.append(String.format(Locale.ROOT, "%06X:%d.%04d ", z.nextInt(0x1000000), a / 10000, a % 10000));
        }
        return Merkmale.lesen(b.append("||").toString());
    }

    private static String hist(String a, String b) throws Bearbeitungsfehler {
        return Aehnlichkeit.text("|" + a + "||", "|" + b + "||").replace(";", "");
    }

    // ------------------------------------------------------------ Gewichte

    private static void gewichte() {
        zeile("== Gewichte (SI_FeatureList)");
        int[] s = {100000, 200000, 300000, 400000};
        gleich("alle gleich", "25", zahl(Aehnlichkeit.zusammen(s, null)));
        gleich("0.5 / 0.5 / 0 / 0", "15", zahl(Aehnlichkeit.zusammen(s, new double[] {0.5, 0.5, 0, 0})));
        gleich("nur das Verhaeltnis zaehlt", "35", zahl(Aehnlichkeit.zusammen(s, new double[] {0, 0, 0.1, 0.1})));
        gleich("ein Merkmal fehlt", "30", zahl(Aehnlichkeit.zusammen(new int[] {-1, 200000, 300000, 400000}, null)));
        gleich("Summe der Gewichte 0", "-1", String.valueOf(Aehnlichkeit.zusammen(s, new double[4])));
    }

    // -------------------------------------------------------- Fehlerfaelle

    private static void fehlerfaelle() throws IOException {
        zeile("== Fehlerfaelle (wie die Werkstatt)");
        fehlerfall("kein Bild", "Moin".getBytes(StandardCharsets.US_ASCII), "ORDX-0104");
        fehlerfall("leer", new byte[0], "ORDX-0101");
        byte[] q = png(50, 50, (x, y) -> 0xFF000000 | x * y);
        fehlerfall("abgeschnittenes PNG", Arrays.copyOf(q, q.length - 20), "ORDX-0204");
    }

    private static void fehlerfall(String name, byte[] daten, String code) {
        Ergebnis e = Merkmalsrechner.ergebnis(new ByteQuelle(daten), null);
        Befund f = e.ersterFehler();
        gleich(name, code + " null", (f == null ? "-" : f.code()) + " " + e.wert("farbe"));
    }

    // ------------------------------------------- Archivbilder, veraendert

    private static void fassungen(File ordner) throws IOException, Bearbeitungsfehler {
        zeile("== Archivbilder gegen veraenderte Fassungen von sich selbst");
        File[] f = ordner == null ? null : ordner.listFiles();
        if (f == null || f.length == 0) {
            zeile("INFO   media/bilder nicht da (Medien-Generator), Abschnitt uebersprungen");
            return;
        }
        Arrays.sort(f);
        List<byte[]> inhalt = new ArrayList<byte[]>();
        List<Merkmale> original = new ArrayList<Merkmale>();
        long t0 = System.nanoTime();
        for (File x : f) {
            byte[] b = Files.readAllBytes(x.toPath());
            inhalt.add(b);
            original.add(Merkmalsrechner.rechnen(Werkstatt.lesen(new ByteQuelle(b), x.getName())));
        }
        zeile("INFO   " + f.length + " Bilder in " + (System.nanoTime() - t0) / 1000000L + " ms (mit Dekodieren)");
        // Name, Befehl, so viele Originale mindestens auf Platz 1, unter den ersten fuenf, Score hoechstens im Mittel
        fassung(f, inhalt, original, "halbe Groesse", "scale=0.5", f.length, f.length, 1.0);
        fassung(f, inhalt, original, "Vorschau (160 Pixel)", "maxScale=160 160 fileFormat=JFIF", f.length, f.length,
                1.5);
        fassung(f, inhalt, original, "stark komprimiert", "fileFormat=JFIF compressionQuality=15", f.length, f.length,
                2.0);
        fassung(f, inhalt, original, "gespiegelt", "mirror", f.length, f.length, 1.5);
        fassung(f, inhalt, original, "Graustufen", "contentFormat=8bitgray fileFormat=PNGF", f.length / 2,
                f.length * 4 / 5, 8.0);
        fassung(f, inhalt, original, "heller (gamma 1.4)", "gamma=1.4", f.length / 4, f.length * 4 / 5, 10.0);
    }

    private static void fassung(File[] f, List<byte[]> inhalt, List<Merkmale> original, String name, String befehl,
                                int erster, int fuenf, double score) throws Bearbeitungsfehler {
        int p1 = 0;
        int p5 = 0;
        long summe = 0;
        int max = 0;
        for (int i = 0; i < f.length; i++) {
            Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(inhalt.get(i)), f[i].getName(), befehl);
            if (w.daten == null) {
                pruefe(name + " " + f[i].getName(), false, String.valueOf(w.ergebnis.befunde()));
                return;
            }
            Merkmale m = Merkmalsrechner.rechnen(Werkstatt.lesen(new ByteQuelle(w.daten), "x."
                    + w.ergebnis.format().endungen().get(0)));
            int eigen = Aehnlichkeit.zusammen(Aehnlichkeit.alle(m, original.get(i)), null);
            int platz = 1;
            for (int j = 0; j < f.length; j++) {
                platz += j != i && Aehnlichkeit.zusammen(Aehnlichkeit.alle(m, original.get(j)), null) < eigen ? 1 : 0;
            }
            p1 += platz == 1 ? 1 : 0;
            p5 += platz <= 5 ? 1 : 0;
            summe += eigen;
            max = Math.max(max, eigen);
        }
        pruefe(String.format(Locale.ROOT, "%-21s Score %5.2f im Mittel, %5.2f hoechstens; Platz 1: %d von %d, unter 5: %d",
                name, summe / (double) f.length / 10000, max / 10000.0, p1, f.length, p5),
                p1 >= erster && p5 >= fuenf && summe / (double) f.length / 10000 <= score, "erwartet Platz 1 ab "
                        + erster + ", unter 5 ab " + fuenf + ", Mittel bis " + score);
    }

    // --------------------------------------------------------------- Hilfen

    private static String werte(Merkmale m, int... welche) {
        StringBuilder b = new StringBuilder();
        for (int i : welche) {
            b.append(b.length() > 0 ? " " : "").append(zahl(m.textur()[i]));
        }
        return b.toString();
    }

    private static String scores(int[] s) {
        StringBuilder b = new StringBuilder("(");
        for (int x : s) {
            b.append(b.length() > 1 ? "; " : "").append(zahl(x));
        }
        return b.append(")").toString();
    }

    private static String zahl(int v) {
        if (v < 0) {
            return "-";
        }
        return new java.math.BigDecimal(v).movePointLeft(4).stripTrailingZeros().toPlainString();
    }

    private static String mal(int n, String s) {
        StringBuilder b = new StringBuilder(s);
        for (int i = 1; i < n; i++) {
            b.append(' ').append(s);
        }
        return b.toString();
    }

    private static byte[] png(int w, int h, Maler m) throws IOException {
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_INT_ARGB);
        boolean alpha = false;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int p = m.argb(x, y);
                alpha |= p >>> 24 != 255;
                b.setRGB(x, y, p);
            }
        }
        if (!alpha) {
            BufferedImage o = new BufferedImage(w, h, BufferedImage.TYPE_INT_RGB);
            o.setRGB(0, 0, w, h, b.getRGB(0, 0, w, h, null, 0, w), 0, w);
            b = o;
        }
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        ImageIO.write(b, "png", o);
        return o.toByteArray();
    }

    private static void gleich(String name, String soll, String ist) {
        pruefe(name, soll.equals(ist), "soll " + soll + ", ist " + ist);
    }

    private static void pruefe(String name, boolean bestanden, String info) {
        if (bestanden) {
            ok++;
        } else {
            fehler++;
        }
        zeile(String.format(Locale.ROOT, "%-6s %-62s %s", bestanden ? "OK" : "FEHLER", name, bestanden ? "" : info)
                .replaceAll("\\s+$", ""));
    }

    private static void zeile(String s) {
        System.out.println(s);
        PROTOKOLL.append(s).append(System.lineSeparator());
    }
}
