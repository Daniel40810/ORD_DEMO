package com.dan.ordx.werkzeug;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.Version;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.film.FilmLeser;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.DateiQuelle;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * Ableitungen des Kuestenarchivs ausserhalb der Datenbank (Stufe 5c, Plan
 * Entscheidung 9). Liest die Rezepte der Demo-Ableitungen aus
 * java/ORDX_Engine/rezepte/demo_ableitungen.json, rechnet sie in ihrer
 * Reihenfolge (jedes aus dem Ergebnis seiner Eltern) und dazu die
 * Vorschaubilder aller lesbaren Bilder und Filme des Archivs - mit denselben
 * Befehlen wie das Paket KA_ABLEITEN. Rezepte und Sollwerte stehen danach in
 * media/ableitungen.json: KA_ABLEITEN liest dort die Rezepte, der Selbsttest
 * Teil 99 vergleicht die Ergebnisse (JPEG: SHA-256 und Laenge der Datei,
 * sonst Pixel-Pruefsumme).
 *
 * Laeuft mit dem Prueflauf (F6) oder allein: java ... Rezeptlauf [Repo]
 * Protokoll: doc/pruefung/stufe5_rezepte.txt
 */
public final class Rezeptlauf {

    /** Kante der Vorschaubilder (wie c_kante in KA_ABLEITEN). */
    static final int KANTE = 160;
    static final String STANDBILD = "STANDBILD";
    static final String REZEPTE = "java/ORDX_Engine/rezepte/demo_ableitungen.json";

    /** Ein gerechnetes Bild: Inhalt und Name, wie KA_ABLEITEN ihn vergibt. */
    private static final class Bild {
        final byte[] daten;
        final String name;

        Bild(byte[] daten, String name) {
            this.daten = daten;
            this.name = name;
        }
    }

    private final StringBuilder protokoll = new StringBuilder();
    private final List<String> fehler = new ArrayList<String>();
    /** Ergebnisse der Rezepte (fuer Rezepte, die darauf aufbauen, und zum Ansehen). */
    final Map<String, byte[]> ergebnisse = new LinkedHashMap<String, byte[]>();

    public static void main(String[] args) throws IOException {
        File repo = Prueflauf.repo(args.length > 0 ? new File(args[0]) : new File(System.getProperty("user.dir")));
        boolean ok = new Rezeptlauf().laufen(repo);
        System.exit(ok ? 0 : 1);
    }

    @SuppressWarnings("unchecked")
    boolean laufen(File repo) throws IOException {
        File media = new File(repo, "media");
        Map<String, Object> manifest = (Map<String, Object>) lesen(new File(media, "manifest.json"));
        Map<String, Object> vorgabe = (Map<String, Object>) lesen(new File(repo, REZEPTE));
        Map<String, Map<String, Object>> medien = new LinkedHashMap<String, Map<String, Object>>();
        for (Map<String, Object> m : (List<Map<String, Object>>) manifest.get("medien")) {
            medien.put((String) m.get("id"), m);
        }
        zeile("ORDX Rezeptlauf (Ableitungen des Archivs) - Engine " + Version.ENGINE + ", Teilstufe "
                + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date()) + " - Java "
                + System.getProperty("java.version"));
        zeile("");
        long t0 = System.nanoTime();
        List<String> rezepte = rezepte(media, medien, (List<Map<String, Object>>) vorgabe.get("rezepte"));
        zeile("");
        List<String> vorschauen = vorschauen(media, medien);
        long ms = (System.nanoTime() - t0) / 1000000L;
        zeile("");
        for (String f : fehler) {
            zeile("FEHLER " + f);
        }
        zeile("Rezepte " + rezepte.size() + "  Vorschaubilder " + vorschauen.size() + "  Fehler " + fehler.size()
                + "  Zeit " + ms + " ms");
        zeile(fehler.isEmpty() ? "-> Rezeptlauf bestanden, Rezepte und Sollwerte in media/ableitungen.json"
                : "-> Rezeptlauf NICHT bestanden (media/ableitungen.json bleibt, wie sie war)");

        if (fehler.isEmpty()) {
            StringBuilder json = new StringBuilder();
            json.append("{\n\"art\": \"ORD_DEMO, Ableitungen: Rezepte und Sollwerte\",\n");
            json.append("\"engine\": ").append(JsonSchreiber.schreiben(Version.ENGINE)).append(",\n");
            json.append("\"java\": ").append(JsonSchreiber.schreiben(System.getProperty("java.version")))
                    .append(",\n");
            json.append("\"hinweis\": \"Erzeugt vom Rezeptlauf (ORDX_Engine, Run) aus rezepte/demo_ableitungen.json. "
                    + "SHA-256 der Datei bei JPEG, sonst Pixel-Pruefsumme.\",\n");
            liste(json, "rezepte", rezepte);
            json.append(",\n");
            liste(json, "vorschauen", vorschauen);
            json.append("\n}\n");
            Files.write(new File(media, "ableitungen.json").toPath(),
                    json.toString().getBytes(StandardCharsets.US_ASCII));
        }
        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            Files.write(new File(doc, "stufe5_rezepte.txt").toPath(),
                    protokoll.toString().getBytes(StandardCharsets.UTF_8));
        }
        return fehler.isEmpty();
    }

    // ------------------------------------------------------------- Rezepte

    @SuppressWarnings("unchecked")
    private List<String> rezepte(File media, Map<String, Map<String, Object>> medien,
                                 List<Map<String, Object>> rezepte) throws IOException {
        zeile(String.format(Locale.ROOT, "%-4s %-4s %-10s %-31s %-6s %-9s %-15s %8s %6s", "ID", "Q", "Eltern",
                "Bezeichnung", "Format", "Masse", "Inhalt", "Byte", "ms"));
        Map<String, Bild> bilder = new HashMap<String, Bild>();
        Map<String, String> kennungen = new HashMap<String, String>();
        List<String> eintraege = new ArrayList<String>();
        for (Map<String, Object> r : rezepte) {
            String id = (String) r.get("id");
            String kennung = (String) r.get("kennung");
            String eltern = (String) r.get("eltern");
            String befehl = (String) r.get("befehl");
            String text = (String) r.get("text");
            String bild = (String) r.get("bild");
            List<Object> eig = r.get("eigenschaften") == null ? new ArrayList<Object>()
                    : (List<Object>) r.get("eigenschaften");
            Map<String, Object> medium = medien.get(kennung);
            if (id == null || kennungen.containsKey(id) || medium == null) {
                fehler.add(id + ": Kennung fehlt, ist doppelt oder steht nicht im Manifest (" + kennung + ")");
                continue;
            }
            kennungen.put(id, kennung);
            boolean wasserzeichen = "WASSERZEICHEN".equals(r.get("art"));
            if (!wasserzeichen && !"VARIANTE".equals(r.get("art"))
                    || wasserzeichen && (text == null) == (bild == null) || !wasserzeichen && befehl == null
                    || r.get("bezeichnung") == null) {
                fehler.add(id + ": art, bezeichnung oder befehl/text/bild unvollstaendig");
                continue;
            }
            Bild q;
            if (eltern == null) {
                q = "BILD".equals(medium.get("art")) ? original(media, medium) : null;
            } else if (eltern.equals(STANDBILD)) {
                q = "VIDEO".equals(medium.get("art")) ? standbild(media, medium) : null;
            } else {
                q = kennung.equals(kennungen.get(eltern)) ? bilder.get(eltern) : null;
            }
            if (q == null) {
                fehler.add(id + ": Eltern " + (eltern == null ? "(Original)" : eltern) + " von " + kennung
                        + " gibt es nicht (vor dem Rezept, gleiches Medium)");
                continue;
            }
            Werkstueck w;
            if (!wasserzeichen) {
                w = Werkstatt.bearbeiten(new ByteQuelle(q.daten), q.name, befehl);
            } else if (text != null) {
                w = Werkstatt.wasserzeichenText(new ByteQuelle(q.daten), q.name, text, zeilen(eig));
            } else {
                Map<String, Object> zeichen = medien.get(bild);
                if (zeichen == null || !"BILD".equals(zeichen.get("art"))) {
                    fehler.add(id + ": Wasserzeichenbild " + bild + " ist kein Bild des Manifests");
                    continue;
                }
                w = Werkstatt.wasserzeichenBild(new ByteQuelle(q.daten), q.name,
                        new ByteQuelle(original(media, zeichen).daten), null, zeilen(eig));
            }
            if (w.daten == null) {
                fehler.add(id + ": " + w.ergebnis.befunde());
                continue;
            }
            Map<String, Object> e = new LinkedHashMap<String, Object>(r);
            e.put("kanonisch", w.ergebnis.wert(wasserzeichen ? "wasserzeichen" : "befehl"));
            e.put("soll", soll(id, w));
            eintraege.add(JsonSchreiber.schreiben(e));
            bilder.put(id, new Bild(w.daten, id.toLowerCase(Locale.ROOT) + "."
                    + w.ergebnis.format().endungen().get(0)));
            ergebnisse.put(id, w.daten);
            zeile(String.format(Locale.ROOT, "%-4s %-4s %-10s %-31s %-6s %-9s %-15s %8d %6s", id, kennung,
                    eltern == null ? "Original" : eltern, r.get("bezeichnung"), w.ergebnis.format().kennung(),
                    w.ergebnis.wert("breite") + "x" + w.ergebnis.wert("hoehe"), w.ergebnis.wert("inhaltsformat"),
                    w.daten.length, w.ergebnis.wert("dauer_ms")));
        }
        return eintraege;
    }

    // ------------------------------------------------------- Vorschaubilder

    private List<String> vorschauen(File media, Map<String, Map<String, Object>> medien) throws IOException {
        zeile(String.format(Locale.ROOT, "%-4s %-10s %-9s %-6s %-9s %-15s %6s  %s", "Q", "aus", "Quelle", "Format",
                "Masse", "Inhalt", "Byte", "Befehl"));
        List<String> eintraege = new ArrayList<String>();
        for (Map.Entry<String, Map<String, Object>> x : medien.entrySet()) {
            Map<String, Object> m = x.getValue();
            Object art = m.get("art");
            if (Boolean.TRUE.equals(m.get("variante")) || !"BILD".equals(art) && !"VIDEO".equals(art)) {
                continue;
            }
            // wie KA_LADEN: nur was die Analyse (Struktur) ohne FEHLER liest
            Bild o = original(media, m);
            Ergebnis a = Ordx.analysieren(new ByteQuelle(o.daten), o.name);
            if (a.status() == Stufe.FEHLER) {
                continue;
            }
            Bild q = "BILD".equals(art) ? o : standbild(media, m);
            if (q == null) {
                fehler.add(x.getKey() + ": kein Standbild");
                continue;
            }
            Ergebnis b = "BILD".equals(art) ? a : Ordx.analysieren(new ByteQuelle(q.daten), q.name);
            long breite = ((Number) b.wert("breite")).longValue();
            long hoehe = ((Number) b.wert("hoehe")).longValue();
            String befehl = vorschaubefehl(breite, hoehe, false);
            Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(q.daten), q.name, befehl);
            if (w.daten != null && codes(w.ergebnis).contains("ORDX-0612")) {
                befehl = vorschaubefehl(breite, hoehe, true);
                w = Werkstatt.bearbeiten(new ByteQuelle(q.daten), q.name, befehl);
            }
            if (w.daten == null) {
                fehler.add(x.getKey() + ": Vorschau " + w.ergebnis.befunde());
                continue;
            }
            Map<String, Object> e = new LinkedHashMap<String, Object>();
            e.put("kennung", x.getKey());
            e.put("aus", "BILD".equals(art) ? "ORIGINAL" : STANDBILD);
            e.put("kanonisch", w.ergebnis.wert("befehl"));
            e.put("soll", soll(x.getKey(), w));
            eintraege.add(JsonSchreiber.schreiben(e));
            ergebnisse.put("VORSCHAU_" + x.getKey(), w.daten);
            zeile(String.format(Locale.ROOT, "%-4s %-10s %-9s %-6s %-9s %-15s %6d  %s", x.getKey(), e.get("aus"),
                    breite + "x" + hoehe, w.ergebnis.format().kennung(),
                    w.ergebnis.wert("breite") + "x" + w.ergebnis.wert("hoehe"), w.ergebnis.wert("inhaltsformat"),
                    w.daten.length, w.ergebnis.wert("befehl")));
        }
        return eintraege;
    }

    /**
     * Befehl eines Vorschaubilds, gleich wie in KA_ABLEITEN: hoechstens 160
     * Pixel Kante, kleinere Bilder werden nicht vergroessert; JPEG, bei
     * Transparenz PNG mit Alphakanal.
     */
    static String vorschaubefehl(long breite, long hoehe, boolean transparent) {
        return (breite > KANTE || hoehe > KANTE ? "maxScale=" + KANTE + " " + KANTE + " " : "")
                + (transparent ? "fileFormat=PNGF contentFormat=32BITRGBA" : "fileFormat=JFIF") + " nometadata";
    }

    // --------------------------------------------------------------- Hilfen

    /** Sollwerte eines Ergebnisses; es muss sich fehlerfrei zuruecklesen lassen. */
    private Map<String, Object> soll(String id, Werkstueck w) {
        Ergebnis e = w.ergebnis;
        String format = e.format().kennung();
        Ergebnis r = Ordx.analysieren(new ByteQuelle(w.daten), "ergebnis." + e.format().endungen().get(0),
                Optionen.standard().tiefe(Optionen.Tiefe.VOLL).pruefsumme(true));
        if (r.status() != Stufe.OK) {
            fehler.add(id + ": zurueckgelesen " + r.status() + " " + r.befunde());
        }
        Map<String, Object> s = new LinkedHashMap<String, Object>();
        s.put("format", format);
        s.put("breite", e.wert("breite"));
        s.put("hoehe", e.wert("hoehe"));
        s.put("inhaltsformat", e.wert("inhaltsformat"));
        s.put("kompression", e.wert("kompression"));
        s.put("hinweise", codes(e));
        if ("JFIF".equals(format)) {
            s.put("bytes", (long) w.daten.length);
            s.put("sha256", r.wert("sha256"));
        } else {
            s.put("pixel_sha256", r.wert("pixel_sha256"));
            if (r.wert("pixel_sha256") == null) {
                fehler.add(id + ": keine Pixel-Pruefsumme");
            }
        }
        return s;
    }

    private static String codes(Ergebnis e) {
        StringBuilder h = new StringBuilder();
        for (Befund b : e.befunde()) {
            h.append(h.length() > 0 ? "," : "").append(b.code());
        }
        return h.toString();
    }

    private static Bild original(File media, Map<String, Object> m) throws IOException {
        String datei = (String) m.get("datei");
        return new Bild(Files.readAllBytes(new File(media, datei).toPath()),
                datei.substring(datei.lastIndexOf('/') + 1));
    }

    /** Bild 1 eines Films, wie ordx_video.einzelbild es liefert. */
    private static Bild standbild(File media, Map<String, Object> m) throws IOException {
        String datei = (String) m.get("datei");
        try (DateiQuelle q = new DateiQuelle(new File(media, datei))) {
            FilmLeser.Einzelbild b = FilmLeser.einzelbild(q, datei.substring(datei.lastIndexOf('/') + 1), 1);
            return b.daten == null ? null : new Bild(b.daten, null);
        }
    }

    private static String zeilen(List<Object> l) {
        StringBuilder b = new StringBuilder();
        for (Object o : l) {
            b.append(b.length() > 0 ? "\n" : "").append(o);
        }
        return b.toString();
    }

    private static Object lesen(File f) throws IOException {
        return JsonLeser.lesen(new String(Files.readAllBytes(f.toPath()), StandardCharsets.UTF_8));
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
