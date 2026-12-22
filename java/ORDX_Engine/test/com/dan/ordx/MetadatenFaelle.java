package com.dan.ordx;

import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.metadaten.Metadatenwerkstatt;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.werkzeug.JsonLeser;
import com.dan.ordx.werkzeug.Metadatenlauf;
import java.io.File;
import java.io.IOException;
import java.io.StringReader;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import javax.xml.XMLConstants;
import javax.xml.transform.stream.StreamSource;
import javax.xml.validation.SchemaFactory;
import javax.xml.validation.Validator;

/**
 * Faelle der Metadaten (Stufe 7a): jedes Bild des Manifests gegen die
 * Sollwerte des Medien-Generators (ab Nachtrag 7a), jedes Dokument gegen
 * Oracles Schemata (wenn doc/pruefung/lokal/stufe7_ord*.xsd da sind - das
 * Inventar 44 legt sie an, eingecheckt werden sie nicht), dazu die Typen
 * von getMetadata, putMetadata in jedem Format samt Kodierungen, Grenze und
 * Fehlern, und process mit und ohne Metadaten.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 * Protokoll: doc/pruefung/stufe7a_metadatenfaelle.txt
 */
public final class MetadatenFaelle {

    private static int ok;
    private static int fehler;
    private static int info;
    private static final StringBuilder PROTOKOLL = new StringBuilder();
    private static final Map<String, Validator> SCHEMATA = new LinkedHashMap<String, Validator>();
    private static File media;
    private static Map<String, Map<String, Object>> manifest = new LinkedHashMap<String, Map<String, Object>>();

    private static final byte[] XMP_KOPF = "http://ns.adobe.com/xap/1.0/\0".getBytes(StandardCharsets.ISO_8859_1);
    /** Kopf der GIF-Anwendungserweiterung: 21 FF 0B "XMP DataXMP" (der Text allein steht auch in P46s Titel). */
    private static final byte[] GIF_XMP = "\u0021\u00ff\u000bXMP DataXMP".getBytes(StandardCharsets.ISO_8859_1);

    private MetadatenFaelle() {
    }

    public static void main(String[] args) throws Exception {
        zeile("ORDX Metadatenfaelle - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE + ", Java "
                + System.getProperty("java.version"));
        zeile("");
        File d = new File(".").getAbsoluteFile();
        for (int i = 0; i < 6 && d != null && !new File(d, "doc/pruefung").isDirectory(); i++) {
            d = d.getParentFile();
        }
        if (d == null || !new File(d, "media/manifest.json").isFile()) {
            zeile("FEHLER media/manifest.json nicht gefunden");
            System.exit(1);
        }
        media = new File(d, "media");
        manifestLaden();
        schemata(new File(d, "doc/pruefung/lokal"));
        bilder();
        typen();
        schreiben();
        process();
        zeile("----------------------------------------");
        zeile("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler + (info > 0 ? "  INFO: " + info : ""));
        File datei = new File(d, "doc/pruefung/stufe7a_metadatenfaelle.txt");
        Files.write(datei.toPath(), PROTOKOLL.toString().getBytes(StandardCharsets.UTF_8));
        System.out.println("Protokoll: " + datei.getPath());
        System.exit(fehler == 0 ? 0 : 1);
    }

    @SuppressWarnings("unchecked")
    private static void manifestLaden() throws IOException {
        Map<String, Object> m = (Map<String, Object>) JsonLeser.lesen(new String(Files.readAllBytes(
                new File(media, "manifest.json").toPath()), StandardCharsets.UTF_8));
        for (Map<String, Object> x : (List<Map<String, Object>>) m.get("medien")) {
            manifest.put((String) x.get("id"), x);
        }
    }

    private static void schemata(File lokal) {
        zeile("== Oracles Schemata (doc/pruefung/lokal)");
        String[] arten = {"xmp", "exif", "iptc"};
        for (String a : arten) {
            File f = new File(lokal, "stufe7_ord" + a + ".xsd");
            if (!f.isFile()) {
                continue;
            }
            try {
                SchemaFactory sf = SchemaFactory.newInstance(XMLConstants.W3C_XML_SCHEMA_NS_URI);
                SCHEMATA.put(a, sf.newSchema(f).newValidator());
            } catch (Exception e) {
                pruefe("Schema " + f.getName() + " lesbar", false, e.getMessage());
            }
        }
        if (SCHEMATA.isEmpty()) {
            hinweis("keine Schemata: die Gueltigkeit prueft dann nur Teil 102 in der Datenbank "
                    + "(Inventar 44 legt sie an)");
        } else {
            pruefe("Schemata geladen: " + SCHEMATA.keySet(), SCHEMATA.size() == 3, "");
        }
    }

    // -------------------------------------------------------------- Bilder

    /** Jedes Bild des Manifests: Sollwerte des Generators, Schemata. */
    private static void bilder() throws IOException {
        zeile("");
        zeile("== Bilder des Manifests gegen die Sollwerte des Generators");
        int mitSoll = 0;
        int dokumente = 0;
        List<String> ungueltig = new ArrayList<String>();
        for (Map<String, Object> m : manifest.values()) {
            if (!"BILD".equals(m.get("art"))) {
                continue;
            }
            String id = (String) m.get("id");
            Metadatenwerkstatt.Lesung l = lesen(id);
            for (String[] dok : dokumente(l)) {
                dokumente++;
                String f = gueltig(dok[0], dok[1]);
                if (f != null) {
                    ungueltig.add(id + " " + dok[0] + ": " + f);
                }
            }
            @SuppressWarnings("unchecked")
            Map<String, Object> soll = (Map<String, Object>) m.get("metadaten");
            if (soll == null) {
                continue;
            }
            mitSoll++;
            List<String> abw = Metadatenlauf.vergleiche(l, soll);
            if (Boolean.TRUE.equals(m.get("variante")) || !abw.isEmpty()) {
                pruefe(id + " " + kurz((String) m.get("datei")) + ": " + soll.get("dokumente"), abw.isEmpty(),
                        String.join("; ", abw));
            } else {
                ok++;
            }
        }
        if (mitSoll == 0) {
            pruefe("Sollwerte im Manifest (Medien-Generator ab Nachtrag 7a)", false, "keine");
        } else {
            zeile(String.format(Locale.ROOT, "       ... und %d Archivbilder wie im Soll", archivMitSoll()));
        }
        if (!SCHEMATA.isEmpty()) {
            pruefe("jedes Dokument nach Oracles Schema gueltig (" + dokumente + ")", ungueltig.isEmpty(),
                    String.join("; ", ungueltig));
        }
    }

    private static int archivMitSoll() {
        int n = 0;
        for (Map<String, Object> m : manifest.values()) {
            if ("BILD".equals(m.get("art")) && m.get("metadaten") != null && !Boolean.TRUE.equals(m.get("variante"))) {
                n++;
            }
        }
        return n;
    }

    /** Ergebnis der Pruefung gegen das Schema der Art; null, wenn gueltig oder ohne Schema. */
    private static String gueltig(String art, String xml) {
        Validator v = SCHEMATA.get(art);
        if (v == null) {
            return null;
        }
        try {
            v.validate(new StreamSource(new StringReader(xml)));
            return null;
        } catch (Exception e) {
            return e.getMessage();
        }
    }

    private static List<String[]> dokumente(Metadatenwerkstatt.Lesung l) {
        List<String[]> r = new ArrayList<String[]>();
        if (l.xmp != null) {
            r.add(new String[] {"xmp", l.xmp});
        }
        if (l.exif != null) {
            r.add(new String[] {"exif", l.exif});
        }
        if (l.iptc != null) {
            r.add(new String[] {"iptc", l.iptc});
        }
        return r;
    }

    // --------------------------------------------------------------- Typen

    private static void typen() throws IOException {
        zeile("");
        zeile("== Typen von getMetadata (P43: EXIF, IPTC, XMP)");
        byte[] p43 = inhalt("P43");
        String[][] faelle = {{"ALL", "xmp exif iptc"}, {"XMP", "xmp"}, {"EXIF", "exif"}, {"IPTC", "iptc"},
                             {"IPTC-IIM", "iptc"}, {"iptc-iim", "iptc"}, {"ORDIMAGE", ""}, {null, "xmp exif iptc"}};
        for (String[] f : faelle) {
            Metadatenwerkstatt.Lesung l = Metadatenwerkstatt.lesen(new ByteQuelle(p43), "p43.jpg", f[0]);
            gleich("Typ " + f[0], f[1], arten(l));
        }
        Metadatenwerkstatt.Lesung foo = Metadatenwerkstatt.lesen(new ByteQuelle(p43), "p43.jpg", "FOO");
        gleich("Typ FOO: ORDX-0801, Status FEHLER", "ORDX-0801 FEHLER", codes(foo.ergebnis) + " " + foo.ergebnis.status());
        Metadatenwerkstatt.Lesung ton = Metadatenwerkstatt.lesen(new ByteQuelle(inhalt("A01")), "a01.wav", "ALL");
        gleich("ein Ton hat keine Bild-Metadaten", "0", Integer.toString(ton.anzahl()));
        Metadatenwerkstatt.Lesung bmp = Metadatenwerkstatt.lesen(new ByteQuelle(inhalt("B20")), "b20.bmp", "ALL");
        gleich("BMP: keine Metadaten, kein Befund", "0 []", bmp.anzahl() + " " + codes(bmp.ergebnis));
    }

    // ----------------------------------------------------------- Schreiben

    private static void schreiben() throws IOException {
        zeile("");
        zeile("== putMetadata (XMP schreiben)");
        byte[] b01 = inhalt("B01");
        Metadatenwerkstatt.Lesung vor = Metadatenwerkstatt.lesen(new ByteQuelle(b01), "b01.jpg", "ALL");
        String neu = vor.xmp.replace(">Westerhever</photoshop:City>", ">Hallig Hooge</photoshop:City>");
        pruefe("Vorlage: B01 mit City Westerhever", !neu.equals(vor.xmp), "");

        Werkstueck w = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", neu, "UTF-8");
        Metadatenwerkstatt.Lesung nach = lesen(w);
        pruefe("JPEG: XMP neu, wieder gelesen gleich", neu.equals(nach.xmp), nach.xmp);
        pruefe("  EXIF unveraendert", vor.exif.equals(nach.exif), "");
        gleich("  ein XMP-Segment", "1", Integer.toString(zaehle(w.daten, XMP_KOPF)));
        gleich("  Analyse: Format und Masse", "JFIF 1280x720", w.ergebnis.format() + " " + w.ergebnis.wert("breite")
                + "x" + w.ergebnis.wert("hoehe"));
        Werkstueck w2 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(w.daten), "b01.jpg", vor.xmp, "UTF-8");
        gleich("JPEG zweimal: ersetzt, nicht angehaengt", "1", Integer.toString(zaehle(w2.daten, XMP_KOPF)));
        gleich("  zurueck zum alten XMP: gleiche Laenge wie nach dem ersten Schreiben + Ortsname",
                Integer.toString(w.daten.length - "Hallig Hooge".length() + "Westerhever".length()),
                Integer.toString(w2.daten.length));
        for (String k : new String[] {"UTF-16", "UTF-16BE", "UTF-16LE"}) {
            Werkstueck u = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", neu, k);
            pruefe("JPEG in " + k + ": liest sich gleich", neu.equals(lesen(u).xmp), codes(u.ergebnis));
        }
        Werkstueck zw = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", neu, "UTF-32");
        gleich("Kodierung UTF-32: ORDX-0804", "ORDX-0804", codes(zw.ergebnis));

        String p48 = lesen("P48").xmp;
        Werkstueck wg = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", p48, "UTF-8");
        pruefe("XMP aus P48 (Paket an der Grenze) in B01: passt ohne Leerraum", p48.equals(lesen(wg).xmp),
                codes(wg.ergebnis));
        StringBuilder lang = new StringBuilder(70000);
        for (int i = 0; i < 7000; i++) {
            lang.append("Wattenmeer");
        }
        String gross = vor.xmp.replace(">Westerhever</photoshop:City>", ">" + lang + "</photoshop:City>");
        Werkstueck wz = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", gross, "UTF-8");
        gleich("JPEG mit 70 KB XMP: ORDX-0803", "ORDX-0803", codes(wz.ergebnis));
        Werkstueck wp = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(inhalt("B04")), "b04.png",
                gross.replace("Westerhever", "x"), "UTF-8");
        pruefe("PNG mit 70 KB XMP: geht (keine Grenze)", wp.ergebnis.status() != Stufe.FEHLER
                && lesen(wp).xmp.contains(lang), codes(wp.ergebnis));

        // TIFF P45: IPTC, EXIF und Pixel bleiben
        byte[] p45 = inhalt("P45");
        Metadatenwerkstatt.Lesung t0 = lesen("P45");
        String tneu = t0.xmp.replace(">Timmendorfer Strand</photoshop:City>", ">Scharbeutz</photoshop:City>");
        for (String k : new String[] {"UTF-8", "UTF-16LE"}) {
            Werkstueck wt = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(p45), "p45.tif", tneu, k);
            Metadatenwerkstatt.Lesung t1 = lesen(wt);
            pruefe("TIFF " + k + ": XMP neu, IPTC und EXIF gleich", tneu.equals(t1.xmp) && t0.iptc.equals(t1.iptc)
                    && t0.exif.equals(t1.exif), codes(wt.ergebnis));
            gleich("  Pixel gleich", pixel(p45, "p45.tif"), pixel(wt.daten, "p45.tif"));
        }

        // PNG B04 (mit XMP) und P50 (eXIf, komprimiertes iTXt)
        for (String id : new String[] {"B04", "P50"}) {
            byte[] png = inhalt(id);
            Metadatenwerkstatt.Lesung p0 = lesen(id);
            String pneu = p0.xmp.replace("</photoshop:City>", " (neu)</photoshop:City>");
            Werkstueck wpng = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(png), id + ".png", pneu, "UTF-8");
            Metadatenwerkstatt.Lesung p1 = lesen(wpng);
            pruefe("PNG " + id + ": XMP ersetzt, EXIF gleich", pneu.equals(p1.xmp)
                    && (p0.exif == null ? p1.exif == null : p0.exif.equals(p1.exif)), codes(wpng.ergebnis));
            gleich("  Pixel gleich", pixel(png, id + ".png"), pixel(wpng.daten, id + ".png"));
            gleich("  ein XMP-Block", "1", Integer.toString(zaehle(wpng.daten,
                    "XML:com.adobe.xmp".getBytes(StandardCharsets.ISO_8859_1))));
        }
        Werkstueck wu = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(inhalt("B04")), "b04.png", neu, "UTF-16");
        gleich("PNG in UTF-16: ORDX-0804", "ORDX-0804", codes(wu.ergebnis));

        // GIF: P46 ersetzen, B08 animiert, B27 ohne XMP
        byte[] p46 = inhalt("P46");
        String gneu = lesen("P46").xmp.replace("</photoshop:City>", " (neu)</photoshop:City>");
        Werkstueck wg1 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(p46), "p46.gif", gneu, "UTF-8");
        Werkstueck wg2 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(wg1.daten), "p46.gif", gneu, "UTF-8");
        pruefe("GIF P46: XMP ersetzt, zweimal geschrieben eine Erweiterung", gneu.equals(lesen(wg2).xmp)
                && zaehle(wg2.daten, GIF_XMP) == 1, codes(wg2.ergebnis));
        gleich("  Pixel gleich", pixel(p46, "p46.gif"), pixel(wg2.daten, "p46.gif"));
        byte[] b08 = inhalt("B08");
        Werkstueck wa = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b08), "b08.gif", neu, "UTF-8");
        gleich("GIF B08 (animiert): 12 Einzelbilder bleiben", "12",
                String.valueOf(Ordx.analysieren(new ByteQuelle(wa.daten), "b08.gif").wert("einzelbilder")));
        Werkstueck wgu = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(p46), "p46.gif", gneu, "UTF-16LE");
        gleich("GIF in UTF-16LE: ORDX-0804", "ORDX-0804", codes(wgu.ergebnis));

        // Fehler
        Werkstueck f1 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", vor.exif, "UTF-8");
        gleich("EXIF-Dokument statt XMP: ORDX-0802", "ORDX-0802", codes(f1.ergebnis));
        Werkstueck f2 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg", "<xmpMetadata", "UTF-8");
        gleich("nicht wohlgeformt: ORDX-0802", "ORDX-0802", codes(f2.ergebnis));
        Werkstueck f3 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(b01), "b01.jpg",
                "<xmpMetadata xmlns=\"http://xmlns.oracle.com/ord/meta/xmp\"/>", "UTF-8");
        gleich("xmpMetadata ohne rdf:RDF: ORDX-0802", "ORDX-0802", codes(f3.ergebnis));
        Werkstueck f4 = Metadatenwerkstatt.xmpSchreiben(new ByteQuelle(inhalt("B20")), "b20.bmp", neu, "UTF-8");
        gleich("BMP: ORDX-0805 (ORA-20706)", "ORDX-0805 20706", codes(f4.ergebnis) + " "
                + f4.ergebnis.alsMap().get("fehlernummer"));
        pruefe("  ohne Daten", f4.daten == null || f4.daten.length == 0, "");
    }

    // ------------------------------------------------------------- process

    private static void process() throws IOException {
        zeile("");
        zeile("== process nimmt Metadaten mit (P43: EXIF, IPTC, XMP)");
        byte[] p43 = inhalt("P43");
        Metadatenwerkstatt.Lesung q = lesen("P43");
        Object[][] faelle = {
            {"maxScale=120 80", "xmp exif iptc", ""},
            {"fileFormat=TIFF", "xmp exif iptc", ""},
            {"fileFormat=PNGF", "xmp exif", "IPTC"},
            {"fileFormat=GIFF", "xmp", "EXIF|IPTC"},
            {"fileFormat=BMPF", "", "EXIF, IPTC, XMP"},
            {"maxScale=120 80 nometadata", "", "EXIF, IPTC, XMP: nometadata"},
        };
        for (Object[] f : faelle) {
            Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(p43), "p43.jpg", (String) f[0]);
            Metadatenwerkstatt.Lesung l = lesen(w);
            String hinweis = "";
            for (Befund b : w.ergebnis.befunde()) {
                if ("ORDX-0611".equals(b.code())) {
                    hinweis += b.text() + " ";
                }
            }
            boolean hinweisOk = ((String) f[2]).isEmpty() ? hinweis.isEmpty() : true;
            for (String teil : ((String) f[2]).split("\\|")) {
                hinweisOk &= teil.isEmpty() || hinweis.contains(teil);
            }
            pruefe(String.format(Locale.ROOT, "%-28s -> %s", f[0], ((String) f[1]).isEmpty() ? "keine" : f[1]),
                    arten(l).equals(f[1]) && hinweisOk, arten(l) + " | " + hinweis);
            if (l.iptc != null) {
                pruefe("  IPTC unveraendert", q.iptc.equals(l.iptc), l.iptc);
            }
            if (l.xmp != null) {
                pruefe("  XMP unveraendert", q.xmp.equals(l.xmp), "");
            }
            if (f[0].equals("maxScale=120 80")) {
                gleich("  EXIF mit neuen Massen", "120x80 Kuestenarchiv", feld(l.exif, "PixelXDimension") + "x"
                        + feld(l.exif, "PixelYDimension") + " " + feld(l.exif, "Make"));
            }
        }
    }

    // -------------------------------------------------------------- Hilfen

    private static String feld(String xml, String name) {
        int a = xml.indexOf("<" + name + " ");
        if (a < 0) {
            return null;
        }
        a = xml.indexOf('>', a) + 1;
        return xml.substring(a, xml.indexOf('<', a));
    }

    private static String pixel(byte[] d, String name) {
        Ergebnis e = Ordx.analysieren(new ByteQuelle(d), name,
                Optionen.standard().pruefsumme(true).tiefe(Optionen.Tiefe.VOLL));
        return String.valueOf(e.wert("pixel_sha256"));
    }

    private static int zaehle(byte[] d, byte[] muster) {
        int n = 0;
        for (int i = 0; i + muster.length <= d.length; i++) {
            int k = 0;
            while (k < muster.length && d[i + k] == muster[k]) {
                k++;
            }
            if (k == muster.length) {
                n++;
            }
        }
        return n;
    }

    private static String arten(Metadatenwerkstatt.Lesung l) {
        StringBuilder sb = new StringBuilder();
        for (String[] d : dokumente(l)) {
            sb.append(sb.length() > 0 ? " " : "").append(d[0]);
        }
        return sb.toString();
    }

    private static String codes(Ergebnis e) {
        List<String> c = new ArrayList<String>();
        for (Befund b : e.befunde()) {
            c.add(b.code());
        }
        return c.size() == 1 ? c.get(0) : c.toString();
    }

    private static byte[] inhalt(String id) throws IOException {
        Map<String, Object> m = manifest.get(id);
        if (m == null) {
            throw new IOException(id + " fehlt im Manifest - Medien-Generator ab Nachtrag 7a laufen lassen");
        }
        return Files.readAllBytes(new File(media, (String) m.get("datei")).toPath());
    }

    private static Metadatenwerkstatt.Lesung lesen(String id) throws IOException {
        String datei = (String) manifest.get(id).get("datei");
        return Metadatenwerkstatt.lesen(new ByteQuelle(inhalt(id)), datei.substring(datei.lastIndexOf('/') + 1), "ALL");
    }

    private static Metadatenwerkstatt.Lesung lesen(Werkstueck w) {
        if (w.daten == null) {
            return Metadatenwerkstatt.lesen(new ByteQuelle(new byte[0]), null, "ALL");
        }
        return Metadatenwerkstatt.lesen(new ByteQuelle(w.daten), null, "ALL");
    }

    private static String kurz(String datei) {
        String n = datei.substring(datei.lastIndexOf('/') + 1);
        return n.length() > 34 ? n.substring(0, 33) + "~" : n;
    }

    private static void gleich(String name, String soll, String ist) {
        pruefe(name, soll.equals(ist), "soll " + soll + ", ist " + ist);
    }

    private static void hinweis(String text) {
        info++;
        zeile(String.format(Locale.ROOT, "%-6s %s", "INFO", text));
    }

    private static void pruefe(String name, boolean bestanden, String info) {
        if (bestanden) {
            ok++;
        } else {
            fehler++;
        }
        zeile(String.format(Locale.ROOT, "%-6s %-70s %s", bestanden ? "OK" : "FEHLER", name, bestanden ? "" : info)
                .replaceAll("\\s+$", ""));
    }

    private static void zeile(String s) {
        System.out.println(s);
        PROTOKOLL.append(s).append(System.lineSeparator());
    }
}
