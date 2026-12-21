package com.dan.ordx.werkzeug;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.Version;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import com.dan.ordx.film.FilmLeser;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.merkmal.Aehnlichkeit;
import com.dan.ordx.merkmal.Merkmale;
import com.dan.ordx.merkmal.Merkmalsrechner;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.DateiQuelle;
import java.io.File;
import java.io.IOException;
import java.math.BigDecimal;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Collections;
import java.util.Comparator;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * Merkmale des Kuestenarchivs ausserhalb der Datenbank (Stufe 6a): rechnet zu
 * jedem lesbaren Bild und zum Standbild jedes lesbaren Films die vier Merkmale
 * und vergleicht jedes mit jedem. Sollwerte stehen danach in
 * media/merkmale.json fuer den Selbsttest: alle Merkmale, die Scores von sechs
 * Suchbildern gegen das ganze Archiv und zu jedem Medium die fuenf
 * aehnlichsten (Gewichte alle gleich).
 *
 * Laeuft mit dem Prueflauf (F6) oder allein: java ... Merkmallauf [Repo]
 * Protokoll: doc/pruefung/stufe6_merkmale.txt
 */
public final class Merkmallauf {

    /** Suchbilder, deren Scores einzeln in den Sollwerten stehen: verschiedenes Licht, Grau, ein Film. */
    static final String[] SUCHBILDER = {"B01", "B02", "B09", "B07", "B24", "V01"};
    static final int TREFFER = 5;

    /** Ein Medium mit seinen Merkmalen. */
    private static final class Eintrag {
        final String kennung;
        final String datei;
        final String aus;
        final Merkmale merkmale;
        final long ms;

        Eintrag(String kennung, String datei, String aus, Merkmale merkmale, long ms) {
            this.kennung = kennung;
            this.datei = datei;
            this.aus = aus;
            this.merkmale = merkmale;
            this.ms = ms;
        }
    }

    private final StringBuilder protokoll = new StringBuilder();
    private final List<String> fehler = new ArrayList<String>();

    public static void main(String[] args) throws IOException {
        File repo = Prueflauf.repo(args.length > 0 ? new File(args[0]) : new File(System.getProperty("user.dir")));
        System.exit(new Merkmallauf().laufen(repo) ? 0 : 1);
    }

    @SuppressWarnings("unchecked")
    boolean laufen(File repo) throws IOException {
        File media = new File(repo, "media");
        Map<String, Object> manifest = (Map<String, Object>) JsonLeser.lesen(new String(Files.readAllBytes(
                new File(media, "manifest.json").toPath()), StandardCharsets.UTF_8));
        zeile("ORDX Merkmallauf (SQL/MM Still Image) - Engine " + Version.ENGINE + ", Teilstufe "
                + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date()) + " - Java "
                + System.getProperty("java.version"));
        zeile("");
        long t0 = System.nanoTime();
        final List<Eintrag> l = new ArrayList<Eintrag>();
        for (Map<String, Object> m : (List<Map<String, Object>>) manifest.get("medien")) {
            lesen(media, m, l);
        }
        long tm = System.nanoTime();

        // jedes mit jedem
        int n = l.size();
        int[][][] scores = new int[n][n][];
        for (int i = 0; i < n; i++) {
            for (int j = 0; j < n; j++) {
                scores[i][j] = Aehnlichkeit.alle(l.get(i).merkmale, l.get(j).merkmale);
            }
        }
        long ts = System.nanoTime();

        zeile(String.format(Locale.ROOT, "%-4s %-9s %-6s %6s %5s %5s %5s %5s %5s %4s  %s", "ID", "aus", "Farbe",
                "Farben", "Grob", "Kontr", "Ger.", "Grad", "Kant.", "ms", "am aehnlichsten (Score)"));
        List<String> merkmale = new ArrayList<String>();
        List<String> einzeln = new ArrayList<String>();
        List<String> treffer = new ArrayList<String>();
        for (int i = 0; i < n; i++) {
            Eintrag e = l.get(i);
            Map<String, Object> z = new LinkedHashMap<String, Object>();
            z.put("kennung", e.kennung);
            z.put("datei", e.datei);
            z.put("aus", e.aus);
            z.put("farbe", e.merkmale.farbtext());
            z.put("histogramm", e.merkmale.histogrammtext());
            z.put("positionen", e.merkmale.positionstext());
            z.put("textur", e.merkmale.texturtext());
            merkmale.add(JsonSchreiber.schreiben(z));

            final int[][] s = scores[i];
            List<Integer> folge = new ArrayList<Integer>();
            for (int j = 0; j < n; j++) {
                if (j != i) {
                    folge.add(j);
                }
            }
            // gleiche Scores in der Reihenfolge der Kennung
            Collections.sort(folge, new Comparator<Integer>() {
                @Override
                public int compare(Integer a, Integer b) {
                    int x = Aehnlichkeit.zusammen(s[a], null);
                    int y = Aehnlichkeit.zusammen(s[b], null);
                    return x != y ? x < y ? -1 : 1 : l.get(a).kennung.compareTo(l.get(b).kennung);
                }
            });
            StringBuilder t = new StringBuilder();
            StringBuilder p = new StringBuilder();
            for (int k = 0; k < Math.min(TREFFER, folge.size()); k++) {
                Eintrag x = l.get(folge.get(k));
                t.append(k > 0 ? "," : "").append(x.kennung);
                p.append(k > 0 ? "  " : "").append(x.kennung).append(' ').append(String.format(Locale.ROOT, "%.1f",
                        Aehnlichkeit.zusammen(s[folge.get(k)], null) / 10000.0));
            }
            z = new LinkedHashMap<String, Object>();
            z.put("kennung", e.kennung);
            z.put("treffer", t.toString());
            treffer.add(JsonSchreiber.schreiben(z));
            int[] x = e.merkmale.textur();
            zeile(String.format(Locale.ROOT, "%-4s %-9s %-6s %6d %5.1f %5.1f %5.1f %5.1f %5.1f %4d  %s", e.kennung,
                    e.aus, e.merkmale.farbtext(), e.merkmale.farben().length, x[0] / 1e4, x[1] / 1e4, x[2] / 1e4,
                    x[3] / 1e4, x[4] / 1e4, e.ms, p));
            for (String k : SUCHBILDER) {
                if (k.equals(e.kennung)) {
                    for (int j = 0; j < n; j++) {
                        z = new LinkedHashMap<String, Object>();
                        z.put("gesucht", e.kennung);
                        z.put("bild", l.get(j).kennung);
                        z.put("farbe", zahl(s[j][0]));
                        z.put("histogramm", zahl(s[j][1]));
                        z.put("position", zahl(s[j][2]));
                        z.put("textur", zahl(s[j][3]));
                        z.put("zusammen", zahl(Aehnlichkeit.zusammen(s[j], null)));
                        einzeln.add(JsonSchreiber.schreiben(z));
                    }
                }
            }
        }
        for (int i = 0; i < n; i++) {
            if (Aehnlichkeit.zusammen(scores[i][i], null) != 0) {
                fehler.add(l.get(i).kennung + ": Score mit sich selbst ist nicht 0");
            }
            for (int j = 0; j < i; j++) {
                if (!java.util.Arrays.equals(scores[i][j], scores[j][i])) {
                    fehler.add(l.get(i).kennung + "/" + l.get(j).kennung + ": hin und zurueck verschieden");
                }
            }
        }
        if (einzeln.size() != SUCHBILDER.length * n) {
            fehler.add("nicht alle Suchbilder im Archiv");
        }
        zeile("");
        for (String f : fehler) {
            zeile("FEHLER " + f);
        }
        zeile("Medien " + n + "  Vergleiche " + n * n + "  Fehler " + fehler.size() + "  Zeit " + (tm - t0) / 1000000L
                + " ms Merkmale (mit Dekodieren), " + (ts - tm) / 1000000L + " ms Vergleiche");
        zeile(fehler.isEmpty() ? "-> Merkmallauf bestanden, Sollwerte in media/merkmale.json"
                : "-> Merkmallauf NICHT bestanden (media/merkmale.json bleibt, wie sie war)");

        if (fehler.isEmpty()) {
            StringBuilder json = new StringBuilder();
            json.append("{\n\"art\": \"ORD_DEMO, Merkmale und Scores: Sollwerte\",\n");
            json.append("\"engine\": ").append(JsonSchreiber.schreiben(Version.ENGINE)).append(",\n");
            json.append("\"java\": ").append(JsonSchreiber.schreiben(System.getProperty("java.version")))
                    .append(",\n");
            json.append("\"hinweis\": \"Erzeugt vom Merkmallauf (ORDX_Engine, Run). Merkmale in der Textform der "
                    + "Engine; Scores 0 = gleich bis 100; treffer mit gleichen Gewichten.\",\n");
            liste(json, "merkmale", merkmale);
            json.append(",\n");
            liste(json, "scores", einzeln);
            json.append(",\n");
            liste(json, "treffer", treffer);
            json.append("\n}\n");
            Files.write(new File(media, "merkmale.json").toPath(),
                    json.toString().getBytes(StandardCharsets.US_ASCII));
        }
        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            Files.write(new File(doc, "stufe6_merkmale.txt").toPath(),
                    protokoll.toString().getBytes(StandardCharsets.UTF_8));
        }
        return fehler.isEmpty();
    }

    /** Merkmale eines Mediums, wenn es im Archiv steht und sich lesen laesst (wie beim Vorschaubild). */
    private void lesen(File media, Map<String, Object> m, List<Eintrag> l) throws IOException {
        String art = (String) m.get("art");
        if (Boolean.TRUE.equals(m.get("variante")) || !"BILD".equals(art) && !"VIDEO".equals(art)) {
            return;
        }
        String kennung = (String) m.get("id");
        String datei = (String) m.get("datei");
        String name = datei.substring(datei.lastIndexOf('/') + 1);
        byte[] inhalt = Files.readAllBytes(new File(media, datei).toPath());
        if (Ordx.analysieren(new ByteQuelle(inhalt), name).status() == Stufe.FEHLER) {
            return;
        }
        if ("VIDEO".equals(art)) {
            try (DateiQuelle q = new DateiQuelle(new File(media, datei))) {
                inhalt = FilmLeser.einzelbild(q, name, 1).daten;
            }
            name = null;
            if (inhalt == null) {
                fehler.add(kennung + ": kein Standbild");
                return;
            }
        }
        long t0 = System.nanoTime();
        Ergebnis e = Merkmalsrechner.ergebnis(new ByteQuelle(inhalt), name);
        long ms = (System.nanoTime() - t0) / 1000000L;
        if (e.status() == Stufe.FEHLER) {
            fehler.add(kennung + ": " + e.befunde());
            return;
        }
        try {
            // ueber die Textform, so wie in der Datenbank
            Merkmale k = Merkmale.lesen(e.wert("farbe") + "|" + e.wert("histogramm") + "|" + e.wert("positionen")
                    + "|" + e.wert("textur"));
            l.add(new Eintrag(kennung, datei, "BILD".equals(art) ? "ORIGINAL" : "STANDBILD", k, ms));
        } catch (Bearbeitungsfehler f) {
            fehler.add(kennung + ": " + f.getMessage());
        }
    }

    /** Zehntausendstel als Dezimalzahl fuer JSON. */
    private static BigDecimal zahl(int v) {
        BigDecimal d = new BigDecimal(v).movePointLeft(4).stripTrailingZeros();
        return d.scale() < 0 ? d.setScale(0) : d;
    }

    private static void liste(StringBuilder json, String name, List<String> eintraege) {
        json.append("\"").append(name).append("\": [\n");
        for (int i = 0; i < eintraege.size(); i++) {
            json.append(eintraege.get(i)).append(i + 1 < eintraege.size() ? ",\n" : "\n");
        }
        json.append("]");
    }

    private void zeile(String s) {
        System.out.println(s);
        protokoll.append(s).append(System.lineSeparator());
    }
}
