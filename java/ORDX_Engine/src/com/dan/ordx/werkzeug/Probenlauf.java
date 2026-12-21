package com.dan.ordx.werkzeug;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Stufe;
import com.dan.ordx.Version;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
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
 * Proben der Bildwerkstatt (Stufe 5a, Plan Entscheidung 14): jede Probe ist
 * ein Medium des Archivs oder ein Pruefbild mit einem Befehl. Ausserhalb der
 * Datenbank laufen alle Proben, ihre Ergebnisse werden mit den Angaben von
 * Hand verglichen (Format, Masse, Inhalts- und Kompressionsformat, Hinweise)
 * und als Sollwerte nach media/bearbeitung.json geschrieben: Pixel-Pruefsumme
 * fuer verlustfreie Formate, bei JPEG die SHA-256 der Datei (der JPEG-Schreiber
 * der OJVM schreibt byte-gleich, Inventar 5a). Der Selbsttest Teil 98 laesst
 * dieselben Proben in der Datenbank laufen und vergleicht.
 *
 * Ab 5b (0.5.1) gibt es weitere Arten von Proben (Feld art im JSON): TEXT
 * und BILD fuer applyWatermark (Text bzw. Bild aus dem Manifest, dazu die
 * Eigenschaften der ORD_STR_LIST), THUMBNAIL (ORD_IMAGE.thumbnail, gleich
 * maxScale=80 80) und SI (SI_GetSizedThmbnl mit Hoehe und Breite, gleich
 * fixedScale=Breite Hoehe). Die bisherigen Proben haben die Art BEFEHL.
 *
 * Laeuft mit dem Prueflauf (F6) oder allein: java ... Probenlauf [Repo]
 * Protokoll: doc/pruefung/stufe5_proben.txt
 */
public final class Probenlauf {

    /**
     * id, Quelle (Manifest-ID), Befehl, Format, Breite, Hoehe, Inhaltsformat,
     * Kompression, erwartete Hinweise (Codes durch Komma). Leere Breite/Hoehe:
     * aus dem Lauf (z. B. nach einer Drehung um einen krummen Winkel).
     * Statt eines Befehls TEXT (dann Text, Eigenschaften...), BILD (dann
     * Manifest-ID des Wasserzeichens, Eigenschaften...), THUMBNAIL oder SI
     * (dann "Hoehe Breite").
     */
    static final String[][] PROBEN = {
        {"W01", "B04", "maxScale=160 160 fileFormat=JFIF", "JFIF", "160", "120", "24BITRGB", "JPEG", "ORDX-0611"},
        {"W02", "B01", "fileFormat=PNGF", "PNGF", "1280", "720", "24BITRGB", "DEFLATE", "ORDX-0611"},
        {"W03", "B01", "cut=100 50 400 300 fileFormat=TIFF compressionFormat=LZW", "TIFF", "400", "300", "24BITRGB",
            "LZW", "ORDX-0611"},
        {"W04", "B02", "scale=0.25", "JFIF", "480", "270", "24BITRGB", "JPEG", "ORDX-0611"},
        {"W05", "B03", "rotate=90 fileFormat=PNGF", "PNGF", "800", "600", "24BITRGB", "DEFLATE", "ORDX-0611"},
        {"W06", "B05", "maxScale=320 320 rotate=17 fileFormat=PNGF", "PNGF", "", "", "24BITRGB", "DEFLATE",
            "ORDX-0611"},
        {"W07", "B06", "fileFormat=GIFF", "GIFF", "800", "600", "8BITLUTRGB", "GIFLZW", ""},
        {"W08", "B07", "fileFormat=JFIF compressionQuality=MAXINTEGRITY", "JFIF", "640", "480", "8BITGRAYSCALE",
            "JPEG", ""},
        {"W09", "B08", "fileFormat=PNGF", "PNGF", "320", "240", "8BITLUTRGB", "DEFLATE", "ORDX-0613"},
        {"W10", "B09", "mirror flip contentFormat=8bitgray fileFormat=TIFF", "TIFF", "1280", "720", "8BITGRAYSCALE",
            "NONE", "ORDX-0611"},
        {"W11", "B11", "fileFormat=BMPF contentFormat=8bitlutrgb compressionFormat=BMPRLE", "BMPF", "1024", "768",
            "8BITLUTRGB", "BMPRLE", "ORDX-0611"},
        {"W12", "B12", "maxScale=400 400 fileFormat=BMPF contentFormat=4bitlutrgb quantize=ordereddither", "BMPF",
            "400", "300", "4BITLUTRGB", "NONE", "ORDX-0611"},
        {"W13", "B13", "fileFormat=TGAF compressionFormat=TARGARLE", "TGAF", "640", "480", "24BITRGB", "TARGARLE",
            ""},
        {"W14", "B14", "fileFormat=RASF compressionFormat=SUNRLE", "RASF", "640", "480", "24BITRGB", "SUNRLE", ""},
        {"W15", "B15", "maxScale=540 540 fileFormat=PBMF", "PBMF", "540", "540", "1BITMONOCHROME", "RAW",
            "ORDX-0611"},
        {"W16", "B16", "maxScale=64 64 fileFormat=PGMF compressionFormat=ASCII", "PGMF", "64", "36",
            "8BITGRAYSCALE", "ASCII", "ORDX-0611"},
        {"W17", "B18", "gamma=1.8 fileFormat=PPMF", "PPMF", "1024", "768", "24BITRGB", "RAW", "ORDX-0611"},
        {"W18", "B19", "contrast=80 sharpen=1 1.5", "JFIF", "800", "600", "24BITRGB", "JPEG", "ORDX-0611"},
        {"W19", "B20", "fileFormat=WBMP contentFormat=monochrome quantize=threshold 128", "WBMP", "800", "600",
            "1BITMONOCHROME", "NONE", ""},
        {"W20", "B21", "fileFormat=PNMF", "PNMF", "640", "480", "24BITRGB", "RAW", ""},
        {"W21", "B22", "fileFormat=TIFF tiled compressionFormat=DEFLATE", "TIFF", "640", "480", "24BITRGB",
            "DEFLATE", ""},
        {"W22", "B24", "xScale=0.5 yScale=0.25 fileFormat=TIFF compressionFormat=LZWHDIFF", "TIFF", "640", "180",
            "24BITRGB", "LZWHDIFF", "ORDX-0611"},
        {"W23", "B27", "fileFormat=TIFF compressionFormat=PACKBITS", "TIFF", "640", "480", "8BITLUTRGB",
            "PACKBITS", ""},
        {"W24", "B28", "fixedScale=200 100 fileFormat=GIFF compressionFormat=GIFLZW-INTERLACED", "GIFF", "200",
            "100", "8BITLUTRGB", "GIFLZW-INTERLACED", ""},
        {"W25", "B29", "fileFormat=TIFF compressionFormat=LZW", "TIFF", "640", "480", "1BITMONOCHROME", "LZW", ""},
        {"W26", "B32", "contentFormat=8bitlutrgb quantize=mediancut 4 compressionFormat=DEFLATE-ADAM7", "PNGF",
            "1280", "720", "8BITLUTRGB", "DEFLATE-ADAM7", "ORDX-0611"},
        {"W27", "B34", "fileFormat=TGAF", "TGAF", "800", "600", "8BITGRAYSCALE", "NONE", ""},
        {"W28", "B35", "rotate=180 fileFormat=JFIF compressionFormat=JPEG-PROGRESSIVE", "JFIF", "640", "480",
            "24BITRGB", "JPEG-PROGRESSIVE", ""},
        {"W29", "B36", "fileFormat=BMPF scanlineOrder=normal", "BMPF", "640", "480", "24BITRGB", "NONE", ""},
        {"W30", "B40", "maxScale=100 100 fileFormat=PNGF contentFormat=32bitrgba", "PNGF", "100", "75",
            "32BITRGBA", "DEFLATE", ""},
        {"W31", "B41", "scale=2 fileFormat=PNGF", "PNGF", "320", "240", "24BITRGB", "DEFLATE", "ORDX-0611"},
        {"W32", "P05", "fileFormat=GIFF", "GIFF", "150", "100", "8BITLUTRGBT", "GIFLZW", "ORDX-0612"},
        {"W33", "P06", "fileFormat=TIFF", "TIFF", "180", "120", "32BITRGBA", "NONE", ""},
        {"W34", "P06", "transparencyFillColor=white fileFormat=JFIF", "JFIF", "180", "120", "24BITRGB", "JPEG", ""},
        {"W35", "P12", "page=1 fileFormat=PNGF", "PNGF", "60", "40", "32BITRGBA", "DEFLATE", "ORDX-0611,ORDX-0613"},
        {"W36", "P13", "fileFormat=PNGF", "PNGF", "100", "70", "8BITGRAYSCALE", "DEFLATE", ""},
        {"W37", "P04", "fileFormat=TIFF", "TIFF", "160", "100", "24BITRGB", "NONE", ""},
        {"W38", "P17", "scale=2 fileFormat=GIFF", "GIFF", "150", "100", "1BITMONOCHROME", "GIFLZW", ""},
        {"W39", "P10", "fileFormat=PNGF", "PNGF", "99", "65", "24BITRGB", "DEFLATE", ""},
        {"W40", "P19", "fileFormat=RASF", "RASF", "90", "60", "8BITLUTRGB", "NONE", ""},
        {"W41", "P20", "fileFormat=TGAF compressionFormat=TARGARLE", "TGAF", "91", "61", "8BITLUTRGB", "TARGARLE",
            ""},
        {"W42", "B10", "maxScale=320 320 contentFormat=8bitlutgray compressionFormat=DEFLATE-ADAM7 fileFormat=PNGF",
            "PNGF", "320", "180", "8BITLUTGRAY", "DEFLATE-ADAM7", "ORDX-0611"},
        {"W43", "B33", "contrast=10 245 gamma=0.8 compressionQuality=30", "JFIF", "1024", "768", "24BITRGB", "JPEG",
            "ORDX-0611"},
        {"W44", "P07", "fileFormat=PNGF", "PNGF", "160", "120", "8BITLUTRGBT", "DEFLATE", ""},
        {"W45", "B17", "maxScale=480 480 fileFormat=GIFF quantize=ordereddither", "GIFF", "480", "270",
            "8BITLUTRGB", "GIFLZW", "ORDX-0611"},
        {"W46", "B38", "cut=200 100 500 400 maxScale=250 250 sharpen=2 0.8 fileFormat=PNGF", "PNGF", "250", "200",
            "24BITRGB", "DEFLATE", "ORDX-0611"},
        // ab 5b: Wasserzeichen und Thumbnails
        {"W47", "B04", "TEXT", "PNGF", "1024", "768", "24BITRGB", "DEFLATE", "ORDX-0611",
            "K\u00fcstenarchiv \u00a9 2026"},
        {"W48", "B01", "TEXT", "JFIF", "1280", "720", "24BITRGB", "JPEG", "ORDX-0611", "Westerhever",
            "font_name=Times New Roman", "font_style=bold", "font_size=60", "text_color=red", "position=bottomright",
            "transparency=0.7"},
        {"W49", "B27", "TEXT", "GIFF", "640", "480", "8BITLUTRGB", "GIFLZW-INTERLACED", "", "Timmendorfer Strand",
            "font_style=italic", "font_size=40", "text_color=white", "position=topleft", "transparency=1"},
        {"W50", "B07", "TEXT", "PGMF", "640", "480", "8BITGRAYSCALE", "RAW", "", "Nebel 07:15",
            "font_name=Courier New", "font_size=24", "text_color_red=255", "text_color_green=200",
            "text_color_blue=0", "position_x=20", "position_y=400", "transparency=0.9"},
        {"W51", "B20", "TEXT", "BMPF", "800", "600", "24BITRGB", "NONE", "ORDX-0616",
            "Hafen Niendorf, Ostsee - ein langer Text, der im Rahmen umbricht und am Ende gekuerzt wird.",
            "font_size=32", "text_color=yellow", "width=360", "height=110", "position=middlecenter",
            "transparency=0.8"},
        {"W52", "B29", "TEXT", "PBMF", "640", "480", "1BITMONOCHROME", "RAW", "", "Timmendorf",
            "font_size=72", "text_color=black", "position=bottomcenter", "transparency=1"},
        {"W53", "B13", "TEXT", "TGAF", "640", "480", "24BITRGB", "NONE", "ORDX-0615,ORDX-0615,ORDX-0617",
            "\u00c4\u00d6\u00dc \u00e4\u00f6\u00fc \u00df 12\u00b0 \u20ac", "font_size=36", "foo=bar",
            "transparency=1.5", "text_color=magenta", "position=topcenter"},
        {"W54", "P06", "TEXT", "PNGF", "180", "120", "32BITRGBA", "DEFLATE", "", "RGBA", "font_size=40",
            "text_color=green", "transparency=1"},
        {"W55", "B04", "BILD", "PNGF", "1024", "768", "24BITRGB", "DEFLATE", "ORDX-0611", "P06",
            "position=bottomright", "transparency=0.8"},
        {"W56", "B01", "BILD", "JFIF", "1280", "720", "24BITRGB", "JPEG", "ORDX-0611", "B04", "width=320",
            "position=topleft", "transparency=0.5"},
        {"W57", "B22", "BILD", "TIFF", "640", "480", "24BITRGB", "PACKBITS", "ORDX-0618", "P05", "width=300",
            "height=100", "position_x=500", "position_y=420"},
        {"W58", "B04", "THUMBNAIL", "PNGF", "80", "60", "24BITRGB", "DEFLATE", "ORDX-0611"},
        {"W59", "B36", "THUMBNAIL", "RASF", "80", "60", "24BITRGB", "SUNRLE", ""},
        {"W60", "B17", "SI", "JFIF", "100", "60", "24BITRGB", "JPEG", "ORDX-0611", "60 100"},
    };

    private final StringBuilder protokoll = new StringBuilder();
    private int bestanden;
    private int abweichend;

    public static void main(String[] args) throws IOException {
        File repo = Prueflauf.repo(args.length > 0 ? new File(args[0]) : new File(System.getProperty("user.dir")));
        boolean ok = new Probenlauf().laufen(repo);
        System.exit(ok ? 0 : 1);
    }

    @SuppressWarnings("unchecked")
    boolean laufen(File repo) throws IOException {
        File media = new File(repo, "media");
        String text = new String(Files.readAllBytes(new File(media, "manifest.json").toPath()),
                StandardCharsets.UTF_8);
        Map<String, Object> manifest = (Map<String, Object>) JsonLeser.lesen(text);
        Map<String, String> dateien = new HashMap<String, String>();
        for (Map<String, Object> m : (List<Map<String, Object>>) manifest.get("medien")) {
            dateien.put((String) m.get("id"), (String) m.get("datei"));
        }
        zeile("ORDX Probenlauf (Bildwerkstatt) - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date()) + " - Java "
                + System.getProperty("java.version"));
        zeile("");
        zeile(String.format(Locale.ROOT, "%-4s %-4s %-6s %-11s %-18s %-18s %6s %s", "ID", "Q", "Format", "Masse",
                "Inhalt", "Kompression", "ms", "Ergebnis"));
        long t0 = System.nanoTime();
        List<String> eintraege = new ArrayList<String>();
        for (String[] p : PROBEN) {
            eintraege.add(probe(media, dateien, p));
        }
        long ms = (System.nanoTime() - t0) / 1000000L;
        zeile("");
        zeile("Proben " + PROBEN.length + "  bestanden " + bestanden + "  abweichend " + abweichend + "  Zeit " + ms
                + " ms");
        zeile(abweichend == 0 ? "-> Probenlauf bestanden, Sollwerte in media/bearbeitung.json"
                : "-> Probenlauf NICHT bestanden (bearbeitung.json trotzdem geschrieben)");

        StringBuilder json = new StringBuilder();
        json.append("{\n\"art\": \"ORDX-Bildwerkstatt, Sollwerte\",\n");
        json.append("\"engine\": ").append(JsonSchreiber.schreiben(Version.ENGINE)).append(",\n");
        json.append("\"java\": ").append(JsonSchreiber.schreiben(System.getProperty("java.version"))).append(",\n");
        json.append("\"hinweis\": \"Erzeugt vom Probenlauf (ORDX_Engine, Run). Pixel-Pruefsumme bei verlustfreien "
                + "Formaten, SHA-256 der Datei bei JPEG.\",\n");
        json.append("\"proben\": [\n");
        for (int i = 0; i < eintraege.size(); i++) {
            json.append(eintraege.get(i)).append(i + 1 < eintraege.size() ? ",\n" : "\n");
        }
        json.append("]\n}\n");
        Files.write(new File(media, "bearbeitung.json").toPath(), json.toString().getBytes(StandardCharsets.US_ASCII));
        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            Files.write(new File(doc, "stufe5_proben.txt").toPath(), protokoll.toString().getBytes(StandardCharsets.UTF_8));
        }
        return abweichend == 0;
    }

    private String probe(File media, Map<String, String> dateien, String[] p) throws IOException {
        String id = p[0];
        String datei = dateien.get(p[1]);
        List<String> abw = new ArrayList<String>();
        Map<String, Object> eintrag = new LinkedHashMap<String, Object>();
        String art = p[2].equals("TEXT") || p[2].equals("BILD") || p[2].equals("THUMBNAIL") || p[2].equals("SI")
                ? p[2] : "BEFEHL";
        String befehl = art.equals("BEFEHL") ? p[2] : null;
        List<String> eig = new ArrayList<String>();
        for (int i = 10; i < p.length; i++) {
            eig.add(p[i]);
        }
        eintrag.put("id", id);
        eintrag.put("art", art);
        eintrag.put("quelle", p[1]);
        eintrag.put("datei", datei);
        if (art.equals("THUMBNAIL")) {
            befehl = "maxScale=80 80";
        } else if (art.equals("SI")) {
            String[] hw = p[9].split(" ");
            befehl = "fixedScale=" + hw[1] + " " + hw[0];
            List<Long> groesse = new ArrayList<Long>();
            groesse.add(Long.valueOf(hw[0]));
            groesse.add(Long.valueOf(hw[1]));
            eintrag.put("groesse", groesse);
        }
        if (befehl != null) {
            eintrag.put("befehl", befehl);
        }
        String zusatz = null;
        if (art.equals("TEXT")) {
            eintrag.put("text", p[9]);
            eintrag.put("eigenschaften", eig);
        } else if (art.equals("BILD")) {
            zusatz = dateien.get(p[9]);
            eintrag.put("zusatz", zusatz);
            eintrag.put("eigenschaften", eig);
        }
        Map<String, Object> soll = new LinkedHashMap<String, Object>();
        String ergebnis;
        if (datei == null || art.equals("BILD") && zusatz == null) {
            abw.add("Quelle " + p[1] + (art.equals("BILD") ? " oder " + p[9] : "") + " nicht im Manifest");
            ergebnis = "ABWEICHUNG " + abw;
            abweichend++;
            zeile(String.format(Locale.ROOT, "%-4s %-4s %s", id, p[1], ergebnis));
            eintrag.put("soll", soll);
            return JsonSchreiber.schreiben(eintrag);
        }
        Werkstueck w;
        String name = datei.substring(datei.lastIndexOf('/') + 1);
        try (DateiQuelle q = new DateiQuelle(new File(media, datei))) {
            if (art.equals("TEXT")) {
                w = Werkstatt.wasserzeichenText(q, name, p[9], String.join("\n", eig));
            } else if (art.equals("BILD")) {
                try (DateiQuelle z = new DateiQuelle(new File(media, zusatz))) {
                    w = Werkstatt.wasserzeichenBild(q, name, z, null, String.join("\n", eig));
                }
            } else {
                w = Werkstatt.bearbeiten(q, name, befehl);
            }
        }
        Ergebnis e = w.ergebnis;
        boolean wasserzeichen = art.equals("TEXT") || art.equals("BILD");
        if (!art.equals("THUMBNAIL") && !art.equals("SI")) {
            eintrag.put("kanonisch", e.wert(wasserzeichen ? "wasserzeichen" : "befehl"));
        }
        if (w.daten == null) {
            abw.add("FEHLER " + e.befunde());
        } else {
            String format = e.format() == null ? null : e.format().kennung();
            vergleiche(abw, "format", p[3], format);
            vergleiche(abw, "breite", p[4], e.wert("breite"));
            vergleiche(abw, "hoehe", p[5], e.wert("hoehe"));
            vergleiche(abw, "inhaltsformat", p[6], e.wert("inhaltsformat"));
            vergleiche(abw, "kompression", p[7], e.wert("kompression"));
            StringBuilder h = new StringBuilder();
            for (Befund b : e.befunde()) {
                h.append(h.length() > 0 ? "," : "").append(b.code());
            }
            vergleiche(abw, "hinweise", p[8], h.toString());
            // zurueckgelesen, voll und mit Pruefsumme (wie Teil 98 in der Datenbank)
            Ergebnis r = Ordx.analysieren(new ByteQuelle(w.daten), "ergebnis." + e.format().endungen().get(0),
                    Optionen.standard().tiefe(Optionen.Tiefe.VOLL).pruefsumme(true));
            if (r.status() != Stufe.OK) {
                abw.add("zurueckgelesen " + r.status() + " " + r.befunde());
            }
            soll.put("format", format);
            soll.put("breite", e.wert("breite"));
            soll.put("hoehe", e.wert("hoehe"));
            soll.put("inhaltsformat", e.wert("inhaltsformat"));
            soll.put("kompression", e.wert("kompression"));
            soll.put("hinweise", h.toString());
            if (wasserzeichen) {
                soll.put("logging", e.wert("logging"));
            }
            if ("JFIF".equals(format)) {
                soll.put("bytes", (long) w.daten.length);
                soll.put("sha256", r.wert("sha256"));
            } else {
                soll.put("pixel_sha256", r.wert("pixel_sha256"));
                if (r.wert("pixel_sha256") == null) {
                    abw.add("keine Pixel-Pruefsumme");
                }
            }
        }
        eintrag.put("soll", soll);
        if (abw.isEmpty()) {
            bestanden++;
            ergebnis = "ok";
        } else {
            abweichend++;
            ergebnis = "ABWEICHUNG " + String.join("; ", abw);
        }
        zeile(String.format(Locale.ROOT, "%-4s %-4s %-6s %-11s %-18s %-18s %6s %s", id, p[1],
                e.format() == null ? "-" : e.format().kennung(), e.wert("breite") + "x" + e.wert("hoehe"),
                e.wert("inhaltsformat"), e.wert("kompression"), e.wert("dauer_ms"), ergebnis));
        return JsonSchreiber.schreiben(eintrag);
    }

    private static void vergleiche(List<String> abw, String k, String soll, Object ist) {
        if (soll == null || soll.isEmpty() && !k.equals("hinweise")) {
            return;
        }
        String i = ist == null ? "" : String.valueOf(ist);
        if (!soll.equals(i)) {
            abw.add(k + " soll=" + soll + " ist=" + i);
        }
    }

    private void zeile(String s) {
        System.out.println(s);
        protokoll.append(s).append(System.lineSeparator());
    }
}
