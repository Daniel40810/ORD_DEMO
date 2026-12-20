package com.dan.ordx.werkzeug;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Version;
import com.dan.ordx.quelle.DateiQuelle;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Date;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.TreeMap;

/**
 * Prueflauf ausserhalb der Datenbank: analysiert alle Medien aus
 * media/manifest.json und vergleicht Ist (ORDX) mit Soll (Manifest).
 *
 * Verglichen wird jeder Soll-Schluessel, den ORDX schon liefert; die
 * uebrigen zaehlen als "offen" und kommen mit den naechsten Teilstufen dazu.
 * Bei Fehlerfaellen wird zusaetzlich der Status mit der Erwartung
 * verglichen (OK, WARNUNG, FEHLER), sobald die Teilstufe dafuer erreicht ist.
 *
 * Aufruf: in NetBeans F6 (Hauptklasse des Projekts) oder
 * java -cp ORDX_Engine.jar com.dan.ordx.werkzeug.Prueflauf [Repo-Verzeichnis]
 * Protokoll: doc/pruefung/stufe3_prueflauf.txt
 */
public final class Prueflauf {

    /** Fehlerfaelle, deren Status erst eine spaetere Teilstufe pruefen kann. */
    private static final Map<String, String> SPAETER = new HashMap<>();

    static {
        SPAETER.put("F02", "3b");   // JPEG ohne EOI
        SPAETER.put("F05", "3b");   // PNG mit falscher CRC
        SPAETER.put("F11", "3b");   // GIF nur Kopf
        SPAETER.put("F12", "3b");   // BMP mit falscher Hoehe
        SPAETER.put("F08", "3c");   // WAV abgeschnitten
        SPAETER.put("F10", "3c");   // AVI ohne Index
        SPAETER.put("F14", "4");    // Dublette: braucht den Archivbestand
    }

    /** Soll-Angaben, die nur das Manifest beschreiben und nicht verglichen werden. */
    private static final Set<String> NICHT_VERGLEICHEN = new HashSet<>(Arrays.asList(
            "fehlerart", "erwartung", "quelle", "hinweis", "suchbegriffe", "format", "mime"));

    private final StringBuilder protokoll = new StringBuilder();
    private final Map<String, Integer> offen = new TreeMap<>();
    private int medien;
    private int bestanden;
    private int abweichend;
    private int vergleiche;
    private int statusSpaeter;

    public static void main(String[] args) throws IOException {
        File repo = repo(args.length > 0 ? new File(args[0]) : new File(System.getProperty("user.dir")));
        Prueflauf p = new Prueflauf();
        boolean ok = p.laufen(repo);
        System.exit(ok ? 0 : 1);
    }

    /** Sucht aufwaerts das Verzeichnis mit media/manifest.json. */
    static File repo(File start) {
        File d = start.getAbsoluteFile();
        for (int i = 0; i < 6 && d != null; i++) {
            if (new File(d, "media/manifest.json").isFile()) {
                return d;
            }
            d = d.getParentFile();
        }
        throw new IllegalStateException("media/manifest.json nicht gefunden ab " + start);
    }

    @SuppressWarnings("unchecked")
    boolean laufen(File repo) throws IOException {
        File media = new File(repo, "media");
        String text = new String(Files.readAllBytes(new File(media, "manifest.json").toPath()),
                StandardCharsets.UTF_8);
        Map<String, Object> manifest = (Map<String, Object>) JsonLeser.lesen(text);
        List<Map<String, Object>> liste = (List<Map<String, Object>>) manifest.get("medien");

        zeile("ORDX Prueflauf - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date())
                + " - Java " + System.getProperty("java.version"));
        zeile("Manifest " + manifest.get("version") + " - " + liste.size() + " Medien - " + media);
        zeile("");
        zeile(String.format(Locale.ROOT, "%-4s %-44s %-5s %-8s %-26s %-8s %s",
                "ID", "Datei", "Art", "Format", "MIME", "Status", "Ergebnis"));
        zeile(strich());

        long t0 = System.nanoTime();
        for (Map<String, Object> m : liste) {
            pruefen(media, m);
        }
        long ms = (System.nanoTime() - t0) / 1_000_000L;

        zeile(strich());
        zeile(String.format(Locale.ROOT, "Medien %d  bestanden %d  abweichend %d  Vergleiche %d  Zeit %d ms",
                medien, bestanden, abweichend, vergleiche, ms));
        if (statusSpaeter > 0) {
            zeile("Status-Erwartung spaeter geprueft: " + statusSpaeter + " Fehlerfaelle " + SPAETER);
        }
        if (!offen.isEmpty()) {
            zeile("Noch nicht geliefert (offen, kommt mit den naechsten Teilstufen): " + offen);
        }
        zeile(abweichend == 0 ? "-> Prueflauf bestanden" : "-> Prueflauf NICHT bestanden");

        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            File aus = new File(doc, "stufe3_prueflauf.txt");
            Files.write(aus.toPath(), protokoll.toString().getBytes(StandardCharsets.UTF_8));
            System.out.println("Protokoll: " + aus);
        }
        return abweichend == 0;
    }

    @SuppressWarnings("unchecked")
    private void pruefen(File media, Map<String, Object> m) throws IOException {
        medien++;
        String id = (String) m.get("id");
        String datei = (String) m.get("datei");
        Map<String, Object> soll = (Map<String, Object>) m.get("soll");
        boolean fehlerfall = Boolean.TRUE.equals(m.get("fehlerfall"));

        Ergebnis e;
        try (DateiQuelle q = new DateiQuelle(new File(media, datei))) {
            e = Ordx.analysieren(q, datei, Optionen.standard().pruefsumme(true));
        }
        Map<String, Object> ist = e.alsMap();
        List<String> abw = new ArrayList<>();

        vergleiche(abw, "format", soll.get("format"), ist.get("format"));
        vergleiche(abw, "mime", soll.get("mime"), ist.get("mime"));
        if (soll.get("format") != null) {
            vergleiche(abw, "art", m.get("art"), ist.get("art"));
        }
        for (Map.Entry<String, Object> s : soll.entrySet()) {
            String k = s.getKey();
            if (NICHT_VERGLEICHEN.contains(k) || s.getValue() == null) {
                continue;
            }
            if (ist.containsKey(k)) {
                vergleiche(abw, k, s.getValue(), ist.get(k));
            } else {
                offen.merge(k, 1, Integer::sum);
            }
        }

        String status = (String) ist.get("status");
        String erwartung = fehlerfall ? (String) soll.get("erwartung") : "OK";
        String ergebnis;
        if (fehlerfall && SPAETER.containsKey(id)) {
            statusSpaeter++;
        } else {
            vergleiche(abw, "status", erwartung, status);
        }
        if (abw.isEmpty()) {
            bestanden++;
            ergebnis = "ok" + (fehlerfall && SPAETER.containsKey(id)
                    ? " (Status " + erwartung + " ab " + SPAETER.get(id) + ")" : "");
        } else {
            abweichend++;
            ergebnis = "ABWEICHUNG " + String.join("; ", abw);
        }
        String name = datei.substring(datei.indexOf('/') + 1);
        zeile(String.format(Locale.ROOT, "%-4s %-44s %-5s %-8s %-26s %-8s %s", id,
                name.length() > 44 ? name.substring(0, 43) + "~" : name,
                kurz(ist.get("art")), ist.get("format") == null ? "-" : ist.get("format"),
                ist.get("mime") == null ? "-" : ist.get("mime"), status, ergebnis));
        for (Befund b : e.befunde()) {
            zeile("       " + b);
        }
    }

    private void vergleiche(List<String> abw, String k, Object soll, Object ist) {
        vergleiche++;
        if (!gleich(soll, ist)) {
            abw.add(k + " soll=" + soll + " ist=" + ist);
        }
    }

    static boolean gleich(Object a, Object b) {
        if (a == null || b == null) {
            return a == b;
        }
        if (a instanceof Number && b instanceof Number) {
            double x = ((Number) a).doubleValue();
            double y = ((Number) b).doubleValue();
            return Math.abs(x - y) <= 1e-9 * Math.max(1, Math.abs(x));
        }
        return a.equals(b);
    }

    private static String kurz(Object art) {
        if (art == null) {
            return "-";
        }
        String s = art.toString();
        return s.length() > 5 ? s.substring(0, 5) : s;
    }

    private static String strich() {
        char[] c = new char[150];
        Arrays.fill(c, '-');
        return new String(c);
    }

    private void zeile(String s) {
        System.out.println(s);
        protokoll.append(s).append(System.lineSeparator());
    }
}
