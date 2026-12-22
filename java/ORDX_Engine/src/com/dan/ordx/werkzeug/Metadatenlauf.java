package com.dan.ordx.werkzeug;

import com.dan.ordx.Befund;
import com.dan.ordx.Version;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.metadaten.Metadatenwerkstatt;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Pruefsumme;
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
import javax.xml.parsers.DocumentBuilder;
import javax.xml.parsers.DocumentBuilderFactory;
import org.w3c.dom.Element;
import org.w3c.dom.NodeList;
import org.xml.sax.InputSource;

/**
 * Metadatenlauf (ab 0.7.0): liest die Metadaten aller Bilder des Manifests -
 * Archiv, Fehlerfaelle und Pruefbilder - und schreibt media/metadaten.json:
 * je Bild die Arten in der Datei, die Zahl der Dokumente, die SHA-256 des
 * Elements metadaten (UTF-8, so wie die Engine es in der Datenbank in den
 * CLOB schreibt) und die Codes der Befunde. Der Selbsttest Teil 102 liest
 * dieselben Bilder in der Datenbank und vergleicht: Die OJVM muss Byte fuer
 * Byte dasselbe liefern. Jedes Dokument muss ausserdem nach Oracles Schema
 * gueltig sein - das prueft Teil 102 in der Datenbank (isSchemaValid).
 *
 * Ab dem Nachtrag 7a des Generators stehen im Manifest je Bild Sollwerte
 * ("metadaten": dokumente, felder, ausgelassen, kaputt). Der Lauf vergleicht
 * jedes Bild damit (vergleiche); bei einer Abweichung schreibt er
 * metadaten.json nicht.
 *
 * Laeuft mit dem Prueflauf (F6) oder allein: java ... Metadatenlauf [Repo]
 * Protokoll: doc/pruefung/stufe7_metadaten.txt
 */
public final class Metadatenlauf {

    private final StringBuilder protokoll = new StringBuilder();
    private final List<String> fehler = new ArrayList<String>();

    public static void main(String[] args) throws IOException {
        File repo = Prueflauf.repo(args.length > 0 ? new File(args[0]) : new File(System.getProperty("user.dir")));
        System.exit(new Metadatenlauf().laufen(repo) ? 0 : 1);
    }

    @SuppressWarnings("unchecked")
    boolean laufen(File repo) throws IOException {
        File media = new File(repo, "media");
        Map<String, Object> manifest = (Map<String, Object>) JsonLeser.lesen(new String(Files.readAllBytes(
                new File(media, "manifest.json").toPath()), StandardCharsets.UTF_8));
        zeile("ORDX Metadatenlauf (EXIF, IPTC, XMP) - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date()) + " - Java "
                + System.getProperty("java.version"));
        zeile("");
        zeile(String.format(Locale.ROOT, "%-4s %-48s %-15s %4s  %-16s %-8s %s", "ID", "Datei", "in der Datei",
                "Dok.", "SHA-256", "Soll", "Befunde"));
        long t0 = System.nanoTime();
        int sollwerte = 0;
        List<String> bilder = new ArrayList<String>();
        int dokumente = 0;
        for (Map<String, Object> m : (List<Map<String, Object>>) manifest.get("medien")) {
            if (!"BILD".equals(m.get("art"))) {
                continue;
            }
            String kennung = (String) m.get("id");
            String datei = (String) m.get("datei");
            String name = datei.substring(datei.lastIndexOf('/') + 1);
            byte[] inhalt = Files.readAllBytes(new File(media, datei).toPath());
            Metadatenwerkstatt.Lesung l = Metadatenwerkstatt.lesen(new ByteQuelle(inhalt), name, "ALL");
            String xml = l.xml();
            String sha = Pruefsumme.sha256(new ByteQuelle(xml.getBytes(StandardCharsets.UTF_8)));
            List<String> codes = new ArrayList<String>();
            for (Befund b : l.ergebnis.befunde()) {
                codes.add(b.code());
            }
            Object arten = l.ergebnis.wert("metadaten");
            Object soll = m.get("metadaten");
            String vergleich = "-";
            if (soll instanceof Map) {
                sollwerte++;
                List<String> abw = vergleiche(l, (Map<String, Object>) soll);
                vergleich = abw.isEmpty() ? "Soll ok" : "ABWEICHUNG " + String.join("; ", abw);
                if (!abw.isEmpty()) {
                    fehler.add(kennung + ": " + String.join("; ", abw));
                }
            }
            Map<String, Object> z = new LinkedHashMap<String, Object>();
            z.put("kennung", kennung);
            z.put("datei", datei);
            z.put("arten", arten == null ? "" : arten.toString());
            z.put("dokumente", l.anzahl());
            z.put("xml_sha256", sha);
            z.put("xml_zeichen", xml.length());
            z.put("befunde", codes);
            bilder.add(JsonSchreiber.schreiben(z));
            dokumente += l.anzahl();
            zeile(String.format(Locale.ROOT, "%-4s %-48s %-15s %4d  %-16s %-8s %s", kennung,
                    datei.length() > 48 ? datei.substring(0, 47) + "~" : datei,
                    arten == null ? "-" : arten, l.anzahl(), sha.substring(0, 16), vergleich, codes));
            if (l.ergebnis.status() == com.dan.ordx.Stufe.FEHLER && !Boolean.TRUE.equals(m.get("fehlerfall"))) {
                fehler.add(kennung + ": " + l.ergebnis.befunde());
            }
        }
        zeile("");
        for (String f : fehler) {
            zeile("FEHLER " + f);
        }
        zeile("Bilder " + bilder.size() + "  Dokumente " + dokumente + "  mit Sollwerten des Generators " + sollwerte
                + "  Fehler " + fehler.size() + "  Zeit " + (System.nanoTime() - t0) / 1000000L + " ms");
        if (sollwerte == 0) {
            zeile("Hinweis: das Manifest hat keine Sollwerte \"metadaten\" - den Medien-Generator ab Nachtrag 7a "
                    + "laufen lassen");
        }
        zeile(fehler.isEmpty() ? "-> Metadatenlauf bestanden, Sollwerte in media/metadaten.json"
                : "-> Metadatenlauf NICHT bestanden (media/metadaten.json bleibt, wie sie war)");
        if (fehler.isEmpty()) {
            StringBuilder json = new StringBuilder();
            json.append("{\n\"art\": \"ORD_DEMO, Metadaten der Bilder: Sollwerte\",\n");
            json.append("\"engine\": ").append(JsonSchreiber.schreiben(Version.ENGINE)).append(",\n");
            json.append("\"java\": ").append(JsonSchreiber.schreiben(System.getProperty("java.version")))
                    .append(",\n");
            json.append("\"hinweis\": \"Erzeugt vom Metadatenlauf (ORDX_Engine, Run). xml_sha256: SHA-256 des "
                    + "Elements metadaten in UTF-8, wie es ORDX_FORMAT.metadaten in den CLOB schreibt.\",\n");
            json.append("\"bilder\": [\n");
            for (int i = 0; i < bilder.size(); i++) {
                json.append(bilder.get(i)).append(i + 1 < bilder.size() ? ",\n" : "\n");
            }
            json.append("]\n}\n");
            Files.write(new File(media, "metadaten.json").toPath(), json.toString().getBytes(StandardCharsets.US_ASCII));
        }
        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            Files.write(new File(doc, "stufe7_metadaten.txt").toPath(),
                    protokoll.toString().getBytes(StandardCharsets.UTF_8));
        }
        return fehler.isEmpty();
    }

    // ------------------------------------------------------------ Sollwerte

    /**
     * Vergleicht eine Lesung mit den Sollwerten des Generators: die
     * Dokumente in Oracles Folge (xmp, exif, iptc), jedes Feld (Element mit
     * diesem Namen ohne Namensraum, das nr-te im Dokument, sein Text), die
     * ausgelassenen Felder (je ein ORDX-0810, der den Namen nennt) und die
     * kaputten Bloecke (je ein ORDX-0210, der mit der Art beginnt). Andere
     * Befunde darf es nicht geben.
     *
     * @return Abweichungen; leer, wenn alles stimmt
     */
    @SuppressWarnings("unchecked")
    public static List<String> vergleiche(Metadatenwerkstatt.Lesung l, Map<String, Object> soll) {
        List<String> abw = new ArrayList<String>();
        List<String> ist = new ArrayList<String>();
        Map<String, String> dok = new LinkedHashMap<String, String>();
        if (l.xmp != null) {
            ist.add("xmp");
            dok.put("xmp", l.xmp);
        }
        if (l.exif != null) {
            ist.add("exif");
            dok.put("exif", l.exif);
        }
        if (l.iptc != null) {
            ist.add("iptc");
            dok.put("iptc", l.iptc);
        }
        Object d = soll.get("dokumente");
        if (!ist.equals(d)) {
            abw.add("dokumente soll " + d + " ist " + ist);
        }
        Map<String, Element> wurzeln = new LinkedHashMap<String, Element>();
        try {
            DocumentBuilderFactory f = DocumentBuilderFactory.newInstance();
            f.setNamespaceAware(true);
            f.setFeature("http://apache.org/xml/features/disallow-doctype-decl", true);
            DocumentBuilder b = f.newDocumentBuilder();
            for (Map.Entry<String, String> e : dok.entrySet()) {
                wurzeln.put(e.getKey(), b.parse(new InputSource(new java.io.StringReader(e.getValue())))
                                         .getDocumentElement());
            }
        } catch (Exception e) {
            abw.add("Dokument nicht lesbar: " + e.getMessage());
            return abw;
        }
        Object felder = soll.get("felder");
        if (felder instanceof List) {
            for (Map<String, Object> fd : (List<Map<String, Object>>) felder) {
                String art = (String) fd.get("dokument");
                String name = (String) fd.get("feld");
                int nr = ((Number) fd.get("nr")).intValue();
                String wert = (String) fd.get("wert");
                Element w = wurzeln.get(art);
                String text = null;
                if (w != null) {
                    NodeList n = w.getElementsByTagNameNS("*", name);
                    if (n.getLength() >= nr) {
                        text = n.item(nr - 1).getTextContent();
                    }
                }
                if (!wert.equals(text)) {
                    abw.add(art + " " + name + (nr > 1 ? "[" + nr + "]" : "") + " soll \"" + wert + "\" ist "
                            + (text == null ? "fehlt" : "\"" + text + "\""));
                }
            }
        }
        List<String> hinweise = new ArrayList<String>();
        List<String> kaputt = new ArrayList<String>();
        for (Befund b : l.ergebnis.befunde()) {
            if ("ORDX-0810".equals(b.code())) {
                hinweise.add(b.text());
            } else if ("ORDX-0210".equals(b.code())) {
                kaputt.add(b.text());
            } else {
                abw.add("Befund " + b);
            }
        }
        List<String> aus = (List<String>) soll.get("ausgelassen");
        if (aus != null) {
            if (aus.size() != hinweise.size()) {
                abw.add("ausgelassen soll " + aus + " ist " + hinweise);
            } else {
                for (String a : aus) {
                    if (!nennt(hinweise, a, false)) {
                        abw.add("ausgelassen " + a + " fehlt in " + hinweise);
                    }
                }
            }
        }
        List<String> kap = (List<String>) soll.get("kaputt");
        if (kap != null) {
            if (kap.size() != kaputt.size()) {
                abw.add("kaputt soll " + kap + " ist " + kaputt);
            } else {
                for (String a : kap) {
                    if (!nennt(kaputt, a, true)) {
                        abw.add("kaputt " + a + " fehlt in " + kaputt);
                    }
                }
            }
        }
        return abw;
    }

    /** Nennt ein Befundtext den Namen (als ganzes Wort) bzw. beginnt er mit der Art? */
    private static boolean nennt(List<String> texte, String name, boolean amAnfang) {
        for (String t : texte) {
            String rest = t.substring(t.indexOf(':') + 1).trim();          // ohne "Metadatum ausgelassen:"
            if (amAnfang ? rest.startsWith(name) : rest.matches("(?s).*\\b" + java.util.regex.Pattern.quote(name)
                                                                 + "\\b.*")) {
                return true;
            }
        }
        return false;
    }

    private void zeile(String s) {
        System.out.println(s);
        protokoll.append(s).append(System.lineSeparator());
    }
}
