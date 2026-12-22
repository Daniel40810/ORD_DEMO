package com.dan.ordx.werkzeug;

import com.dan.ordx.Befund;
import com.dan.ordx.Version;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.text.Textauszug;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Date;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;

/**
 * Textlauf (ab 0.7.1): zieht den Text aus allen Dokumenten des Manifests -
 * Archiv, Fehlerfaelle und Pruef-Dokumente - und schreibt media/texte.json: je
 * Dokument Zeichen, Woerter, die SHA-256 des Textes (UTF-8) und die Codes der
 * Befunde. Der Selbsttest Teil 104 liest dieselben Dokumente in der Datenbank
 * und vergleicht: Die OJVM muss Zeichen fuer Zeichen dasselbe liefern.
 *
 * Ab dem Nachtrag 7c des Generators stehen im Manifest je Dokument Sollwerte
 * ("text": woerter, wortfolge_sha256) und schon seit 2c die Suchbegriffe.
 * Der Lauf vergleicht beides; bei einer Abweichung schreibt er texte.json nicht.
 *
 * Laeuft mit dem Prueflauf (F6) oder allein: java ... Textlauf [Repo]
 * Protokoll: doc/pruefung/stufe7_texte.txt
 */
public final class Textlauf {

    private final StringBuilder protokoll = new StringBuilder();
    private final List<String> fehler = new ArrayList<String>();

    public static void main(String[] args) throws IOException {
        File repo = Prueflauf.repo(args.length > 0 ? new File(args[0]) : new File(System.getProperty("user.dir")));
        System.exit(new Textlauf().laufen(repo) ? 0 : 1);
    }

    @SuppressWarnings("unchecked")
    boolean laufen(File repo) throws IOException {
        File media = new File(repo, "media");
        Map<String, Object> manifest = (Map<String, Object>) JsonLeser.lesen(new String(Files.readAllBytes(
                new File(media, "manifest.json").toPath()), StandardCharsets.UTF_8));
        zeile("ORDX Textlauf (Text der Dokumente) - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date()) + " - Java "
                + System.getProperty("java.version"));
        zeile("");
        zeile(String.format(Locale.ROOT, "%-4s %-56s %-5s %7s %7s  %-16s %-8s %s", "ID", "Datei", "Form.", "Zeichen",
                "Woerter", "SHA-256", "Soll", "Befunde"));
        long t0 = System.nanoTime();
        int sollwerte = 0;
        int begriffe = 0;
        List<String> dokumente = new ArrayList<String>();
        for (Map<String, Object> m : (List<Map<String, Object>>) manifest.get("medien")) {
            if (!"DOKUMENT".equals(m.get("art"))) {
                continue;
            }
            String kennung = (String) m.get("id");
            String datei = (String) m.get("datei");
            byte[] inhalt = Files.readAllBytes(new File(media, datei).toPath());
            Textauszug.Lesung l = Textauszug.lesen(new ByteQuelle(inhalt), datei.substring(datei.lastIndexOf('/') + 1));
            List<String> codes = new ArrayList<String>();
            for (Befund b : l.ergebnis.befunde()) {
                codes.add(b.code());
            }
            List<String> abw = new ArrayList<String>();
            Object soll = m.get("text");
            if (soll instanceof Map) {
                sollwerte++;
                abw.addAll(vergleiche(l.text, (Map<String, Object>) soll));
            } else if (l.text != null && !Boolean.TRUE.equals(m.get("fehlerfall"))) {
                abw.add("keine Sollwerte im Manifest");
            }
            Object s = ((Map<String, Object>) m.get("soll")).get("suchbegriffe");
            if (s instanceof List) {
                for (Object begriff : (List<?>) s) {
                    begriffe++;
                    if (l.text == null || !l.text.contains((String) begriff)) {
                        abw.add("Suchbegriff " + begriff + " fehlt");
                    }
                }
            }
            if (!abw.isEmpty()) {
                fehler.add(kennung + ": " + String.join("; ", abw));
            }
            String sha = l.text == null ? null
                : Pruefsumme.sha256(new ByteQuelle(l.text.getBytes(StandardCharsets.UTF_8)));
            Map<String, Object> z = new LinkedHashMap<String, Object>();
            z.put("kennung", kennung);
            z.put("datei", datei);
            z.put("status", l.ergebnis.status().name());
            z.put("zeichen", l.text == null ? null : l.text.length());
            z.put("woerter", l.ergebnis.wert("text_woerter"));
            z.put("text_sha256", sha);
            z.put("befunde", codes);
            dokumente.add(JsonSchreiber.schreiben(z));
            zeile(String.format(Locale.ROOT, "%-4s %-56s %-5s %7s %7s  %-16s %-8s %s", kennung,
                    datei.length() > 56 ? datei.substring(0, 55) + "+" : datei,
                    l.ergebnis.format() == null ? "-" : l.ergebnis.format(), l.text == null ? "-" : l.text.length(),
                    l.text == null ? "-" : l.ergebnis.wert("text_woerter"), sha == null ? "-" : sha.substring(0, 16),
                    !abw.isEmpty() ? "ABWEICHUNG" : soll instanceof Map ? "Soll ok" : "-", codes));
        }
        zeile("");
        for (String f : fehler) {
            zeile("FEHLER " + f);
        }
        zeile("Dokumente " + dokumente.size() + "  mit Sollwerten des Generators " + sollwerte + "  Suchbegriffe "
                + begriffe + "  Fehler " + fehler.size() + "  Zeit " + (System.nanoTime() - t0) / 1000000L + " ms");
        if (sollwerte == 0) {
            zeile("Hinweis: das Manifest hat keine Sollwerte \"text\" - erst den Medien-Generator ab Nachtrag 7c "
                    + "laufen lassen (NetBeans, MedienGenerator: Run)");
        }
        zeile(fehler.isEmpty() ? "-> Textlauf bestanden, Sollwerte in media/texte.json"
                : "-> Textlauf NICHT bestanden (media/texte.json bleibt, wie sie war)");
        if (fehler.isEmpty()) {
            StringBuilder json = new StringBuilder();
            json.append("{\n\"art\": \"ORD_DEMO, Text der Dokumente: Sollwerte\",\n");
            json.append("\"engine\": ").append(JsonSchreiber.schreiben(Version.ENGINE)).append(",\n");
            json.append("\"java\": ").append(JsonSchreiber.schreiben(System.getProperty("java.version")))
                    .append(",\n");
            json.append("\"hinweis\": \"Erzeugt vom Textlauf (ORDX_Engine, Run). text_sha256: SHA-256 des Textes "
                    + "in UTF-8, wie ihn ORDX_FORMAT.textauszug in den CLOB schreibt.\",\n");
            json.append("\"dokumente\": [\n");
            for (int i = 0; i < dokumente.size(); i++) {
                json.append(dokumente.get(i)).append(i + 1 < dokumente.size() ? ",\n" : "\n");
            }
            json.append("]\n}\n");
            Files.write(new File(media, "texte.json").toPath(), json.toString().getBytes(StandardCharsets.US_ASCII));
        }
        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            Files.write(new File(doc, "stufe7_texte.txt").toPath(), protokoll.toString().getBytes(StandardCharsets.UTF_8));
        }
        return fehler.isEmpty();
    }

    /** Vergleicht einen Text mit den Sollwerten des Generators: Wortzahl und Wortfolge. */
    public static List<String> vergleiche(String text, Map<String, Object> soll) throws IOException {
        List<String> abw = new ArrayList<String>();
        if (text == null) {
            abw.add("kein Text");
            return abw;
        }
        long woerter = ((Number) soll.get("woerter")).longValue();
        if (Textauszug.woerter(text) != woerter) {
            abw.add("Woerter soll " + woerter + " ist " + Textauszug.woerter(text));
        }
        String sha = Pruefsumme.sha256(new ByteQuelle(wortfolge(text).getBytes(StandardCharsets.UTF_8)));
        if (!sha.equals(soll.get("wortfolge_sha256"))) {
            abw.add("Wortfolge anders");
        }
        return abw;
    }

    /** Die Woerter mit je einem Leerzeichen dazwischen. */
    public static String wortfolge(String text) {
        StringBuilder sb = new StringBuilder(text.length());
        boolean imWort = false;
        for (int i = 0; i < text.length();) {
            int c = text.codePointAt(i);
            i += Character.charCount(c);
            if (Character.isLetterOrDigit(c)) {
                if (!imWort && sb.length() > 0) {
                    sb.append(' ');
                }
                sb.appendCodePoint(c);
                imWort = true;
            } else {
                imWort = false;
            }
        }
        return sb.toString();
    }

    private void zeile(String s) {
        System.out.println(s);
        protokoll.append(s).append(System.lineSeparator());
    }
}
