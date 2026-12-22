package com.dan.ordx;

import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.text.Textauszug;
import com.dan.ordx.werkzeug.JsonLeser;
import com.dan.ordx.werkzeug.Textlauf;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.zip.Deflater;

/**
 * Faelle des Textauszugs (Stufe 7c, ab 0.7.1): jedes Dokument des Manifests
 * gegen die Sollwerte des Medien-Generators und die Suchbegriffe, dazu
 * Einzelfaelle je Format - Zeichenverweise, Auslassungen, Kodierungen,
 * kaputtes Markup, Wortluecken und Schriften in PDF, Fehler.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 * Protokoll: doc/pruefung/stufe7c_textfaelle.txt
 */
public final class TextFaelle {

    private static int ok;
    private static int fehler;
    private static final StringBuilder PROTOKOLL = new StringBuilder();

    private TextFaelle() {
    }

    public static void main(String[] args) throws Exception {
        zeile("ORDX Textfaelle - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE + ", Java "
                + System.getProperty("java.version"));
        File d = new File(".").getAbsoluteFile();
        for (int i = 0; i < 6 && d != null && !new File(d, "doc/pruefung").isDirectory(); i++) {
            d = d.getParentFile();
        }
        if (d == null || !new File(d, "media/manifest.json").isFile()) {
            zeile("FEHLER media/manifest.json nicht gefunden");
            System.exit(1);
        }
        manifest(new File(d, "media"));
        text();
        csv();
        html();
        xml();
        rtf();
        pdf();
        fehlerfaelle();
        zeile("----------------------------------------");
        zeile("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler);
        File datei = new File(d, "doc/pruefung/stufe7c_textfaelle.txt");
        Files.write(datei.toPath(), PROTOKOLL.toString().getBytes(StandardCharsets.UTF_8));
        System.out.println("Protokoll: " + datei.getPath());
        System.exit(fehler == 0 ? 0 : 1);
    }

    // ------------------------------------------------------------ Manifest

    @SuppressWarnings("unchecked")
    private static void manifest(File media) throws IOException {
        kapitel("Dokumente des Manifests gegen die Sollwerte des Generators");
        Map<String, Object> m = (Map<String, Object>) JsonLeser.lesen(new String(Files.readAllBytes(
                new File(media, "manifest.json").toPath()), StandardCharsets.UTF_8));
        int mitSoll = 0;
        for (Map<String, Object> x : (List<Map<String, Object>>) m.get("medien")) {
            if (!(x.get("text") instanceof Map)) {
                continue;
            }
            mitSoll++;
            String datei = (String) x.get("datei");
            Textauszug.Lesung l = Textauszug.lesen(new ByteQuelle(Files.readAllBytes(new File(media, datei).toPath())),
                    datei.substring(datei.lastIndexOf('/') + 1));
            List<String> abw = Textlauf.vergleiche(l.text, (Map<String, Object>) x.get("text"));
            pruefe(x.get("id") + " " + l.ergebnis.format() + ", " + l.ergebnis.wert("text_woerter") + " Woerter",
                    abw.isEmpty(), String.join("; ", abw));
        }
        pruefe("alle Dokumente mit Text haben Sollwerte", mitSoll == 18, mitSoll + " statt 18 (Medien-Generator ab 7c?)");
    }

    // ------------------------------------------------------------ Formate

    private static void text() {
        kapitel("TXT");
        gleich("Zeilenenden, Leerzeilen, Seitenvorschub", "a.txt", utf8("\r\n\r\nEins  \r\n\r\n\r\n\r\nZwei\fDrei\r\n"),
                "Eins\n\nZwei\nDrei");
        StringBuilder lang = new StringBuilder();
        for (int i = 0; i < 60; i++) {
            lang.append("Welle ");
        }
        gleich("Steuerzeichen wird Leerraum", "a.txt", utf8(lang + "Ebbe\u0007Flut\n"), lang + "Ebbe Flut");
        gleich("Innere Abstaende bleiben (Tabellen)", "a.txt", utf8("Tag    Hoehe\tm\n1      2\t3\n"),
                "Tag    Hoehe\tm\n1      2\t3");
        gleich("BOM, geschuetztes Leerzeichen, weicher Trennstrich, Ligatur", "a.txt",
                utf8("\ufeffSchi\ufb00\u00a0Fahr\u00adt \ufb01n\n"), "Schiff Fahrt fin");
        gleich("windows-1252 trotz Angabe ISO-8859-1", "a.html", ("<html><head><meta charset=\"ISO-8859-1\"></head><body>"
                + "10 \u20ac \u201eb\u201c \u2013 gr\u00fcn</body></html>").getBytes(cs("windows-1252")),
                "10 \u20ac \u201eb\u201c \u2013 gr\u00fcn");
        gleich("Zeichen ausserhalb der BMP", "a.txt", utf8("Welle \ud83c\udf0a hoch\n"), "Welle \ud83c\udf0a hoch");
        pruefe("Woerter zaehlen: Buchstaben und Ziffern", Textauszug.woerter("Nord-Ostsee 3,50 \u20ac (a_b)") == 6,
                "" + Textauszug.woerter("Nord-Ostsee 3,50 \u20ac (a_b)"));
    }

    private static void csv() {
        kapitel("CSV");
        gleich("Semikolon, Anfuehrungszeichen, Umbruch im Feld", "a.csv",
                utf8("Ort;Bemerkung;kg\r\nB\u00fcsum;\"viel; \"\"sehr\"\"\r\nviel\";3,5\r\nHusum;;4\r\n"),
                "Ort\tBemerkung\tkg\nB\u00fcsum\tviel; \"sehr\"  viel\t3,5\nHusum\t\t4");
        gleich("Komma als Trenner", "a.csv", utf8("a,b,c\n1,\"2,5\",3\n4,5,6\n"), "a\tb\tc\n1\t2,5\t3\n4\t5\t6");
    }

    private static void html() {
        kapitel("HTML");
        gleich("Woerter ueber Inline-Elemente, Bloecke, Zellen", "a.html",
                utf8("<html><head><title>T</title></head><body><p><b>Leucht</b>turm\n an <i>See</i></p><div>x<br>y</div>"
                     + "<table><tr><td>1</td><td>2</td></tr><tr><td>3</td></tr></table></body></html>"),
                "T\nLeuchtturm an See\nx\ny\n1\t2\n3");
        gleich("ohne script, style, Kommentar, meta; mit alt", "a.html",
                utf8("<html><head><meta name=\"k\" content=\"geheim\"><style>p { color: red }</style></head><body>"
                     + "<script>if (a < b) { document.write('<p>nein</p>'); }</script><!-- <p>nein</p> -->"
                     + "<img src=x.png alt=\"Der &Uuml;bersichtsplan\">ja</body></html>"),
                "Der \u00dcbersichtsplan ja");
        gleich("Zeichenverweise: Namen, Zahlen, windows-1252, unbekannt", "a.html",
                utf8("<html><body>K&uuml;ste &#8364; &#x20AC; &#150; &amp;amp; &quatsch; A&B &nbsp;x</body></html>"),
                "K\u00fcste \u20ac \u20ac \u2013 &amp; &quatsch; A&B x");
        gleich("Kleiner-Zeichen im Text, offene Elemente", "a.html",
                utf8("<html><body><ul><li>3 < 4<li>zwei</ul>Ende"), "3 < 4\nzwei\nEnde");
        gleich("pre behaelt Zeilen", "a.html", utf8("<html><body><pre>a\nb   c</pre></body></html>"), "a\nb c");
        gleich("Attribut mit > im Wert", "a.html",
                utf8("<html><body><a title=\"a > b\" href='x'>Link</a></body></html>"), "Link");
    }

    private static void xml() {
        kapitel("XML und GPX");
        gleich("Elemente je Zeile, Attribute mit Wort, ohne Verweise", "a.xml",
                utf8("<?xml version=\"1.0\"?><a xmlns=\"urn:x\" name=\"Helgoland\" art=\"WSW\" href=\"seite\" id=\"kennung\" "
                     + "quelle=\"http://example.org/pfad\"><b>Eins</b><b einheit=\"Meter\">2.5</b></a>"),
                "Helgoland\nEins\nMeter\n2.5");
        gleich("CDATA, eigene Entitaet, Kommentar", "a.xml",
                utf8("<?xml version=\"1.0\"?><!DOCTYPE a [<!ENTITY amt \"Amt f\u00fcr K\u00fcste\"><!-- > ] -->]><a><![CDATA[1 < 2 & 3]]>"
                     + "<b>&amt;</b><!-- nein --></a>"), "1 < 2 & 3\nAmt f\u00fcr K\u00fcste");
        gleich("nicht wohlgeformt: Text trotzdem", "a.xml", utf8("<?xml version=\"1.0\"?><a><b>Eins</b><c>Zwei</a>"),
                "Eins\nZwei");
        Textauszug.Lesung l = lesen("a.xml", utf8("<?xml version=\"1.0\"?><a><b>Eins</b><c>Zwei</a>"));
        pruefe("... mit Warnung ORDX-0508", l.ergebnis.status() == Stufe.WARNUNG, l.ergebnis.befunde().toString());
        gleich("GPX: Namen ja, Hoehen, Zeiten und Attribute nein", "a.gpx",
                utf8("<?xml version=\"1.0\"?><gpx version=\"1.1\" creator=\"Programm\" xmlns=\"http://www.topografix.com/GPX/1/1\">"
                     + "<wpt lat=\"54\" lon=\"8\"><ele>3</ele><time>2026-06-25T05:28:00Z</time><name>Deich 7</name></wpt></gpx>"),
                "Deich 7");
    }

    private static void rtf() {
        kapitel("RTF");
        gleich("Absaetze, Tabulator, Tabelle, Klammern", "a.rtf",
                ascii("{\\rtf1\\ansi Eins\\par Zwei\\tab drei\\par a\\cell b\\cell\\row \\{x\\} \\\\y}"),
                "Eins\nZwei\tdrei\na\tb\n{x} \\y");
        gleich("\\'hh, \\u mit Ersatz, \\uc0, negative Zahl", "a.rtf",
                ascii("{\\rtf1\\ansi\\ansicpg1252 K\\'fcste \\u8364? {\\uc0\\u8211 }{\\uc2\\u-10179 xx\\u-8694 xx} Ende}"),
                "K\u00fcste \u20ac \u2013\ud83d\ude0a Ende");
        gleich("Schrift mit eigener Codepage (fcharset238, fcharset204)", "a.rtf",
                ascii("{\\rtf1\\ansi\\ansicpg1252{\\fonttbl{\\f0\\fcharset0 A;}{\\f1\\fcharset238 B;}{\\f2\\fcharset204 C;}}"
                      + "\\f0 \\'e6 \\f1 \\'e6 {\\f2 \\'cc\\'ee\\'f0\\'e5} \\'e6}"),
                "\u00e6 \u0107 \u041c\u043e\u0440\u0435 \u0107");
        gleich("ohne Info, Vorlagen, Bild, Feldbefehl, verborgenen Text, \\*", "a.rtf",
                ascii("{\\rtf1\\ansi{\\stylesheet{\\s1 Kopf;}}{\\info{\\title nein}}{\\*\\generator Word;}{\\pict\\wmetafile8 00ff}"
                      + "ja {\\field{\\*\\fldinst HYPERLINK x}{\\fldrslt Verweis}}{\\v geheim} doch}"), "ja Verweis doch");
        gleich("Woerter fuer Zeichen, \\bin", "a.rtf",
                ascii("{\\rtf1\\ansi \\ldblquote Moin\\rdblquote\\emdash\\bullet{\\pict\\bin3 }}}}ok\\~da\\-mit}"),
                "\u201cMoin\u201d\u2014\u2022ok damit");
    }

    // ----------------------------------------------------------------- PDF

    private static final String HELV = "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>";

    private static void pdf() throws IOException {
        kapitel("PDF");
        gleich("Zeilen und Woerter nach dem Ort", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 50 700 Td (Eins) Tj 60 0 Td (Zwei) Tj 0 -14 Td (Drei) Tj ET"), "Eins\tZwei\nDrei");
        gleich("TJ: Unterschneidung trennt nicht, Luecke schon", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 50 700 Td [(W) 80 (asser) -300 (stand)] TJ ET"), "Wasser stand");
        gleich("Sperrsatz (Tc) bleibt ein Wort, Tw macht keinen Tabulator", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 3 Tc 5 Tw 50 700 Td (Ebbe Flut) Tj ET"), "Ebbe Flut");
        gleich("Zeilenbefehle T*, ' und \"", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 12 TL 50 700 Td (a) Tj T* (b) Tj (c) ' 0 0 (d) \" ET"), "a\nb\nc\nd");
        gleich("Groesse in der Textmatrix, gedreht", "a.pdf",
                pdf(HELV, "BT /F 1 Tf 0 12 -12 0 300 300 Tm (Hoch) Tj 0 -1.2 Td (kant) Tj ET"), "Hoch\nkant");
        gleich("Hochgestelltes bleibt in der Zeile", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 50 700 Td (m) Tj /F 6 Tf 4 Ts 8.33 4 Td (2) Tj /F 10 Tf 0 Ts 6 -4 Td (Watt) Tj ET"),
                "m2 Watt");
        gleich("WinAnsi, Escapes, Hex", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 50 700 Td (K\\374ste \\(\\200\\)) Tj <204D6565 72> Tj ET"), "K\u00fcste (\u20ac) Meer");
        gleich("Trennung am Zeilenende, Ergaenzungsstrich", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 12 TL 50 700 Td (Leucht-) Tj T* (turm an Nord-) Tj T* (und Ostsee) Tj ET"),
                "Leuchtturm an Nord-\nund Ostsee");
        gleich("Differences mit Glyphennamen und Ligatur", "a.pdf",
                pdf("<< /Type /Font /Subtype /Type1 /BaseFont /X /Encoding << /Differences [65 /ff /uni00E4 /germandbls /g17] >> >>",
                    "BT /F 10 Tf 50 700 Td (iABC) Tj ET"), "iff\u00e4\u00df");
        gleich("ToUnicode bei zwei Byte je Zeichen", "a.pdf", pdfMehr(new String[] {
            "<< /Type /Font /Subtype /Type0 /BaseFont /X /Encoding /Identity-H /DescendantFonts [<< /Type /Font /Subtype "
                + "/CIDFontType2 /BaseFont /X /DW 500 /W [1 [600 600]] >>] /ToUnicode 6 0 R >>",
            strom("", "1 beginbfchar <0001> <0057> endbfchar 1 beginbfrange <0002> <0004> <0061> endbfrange "
                      + "1 beginbfrange <0005> <0006> [<00660066> <D83CDF0A>] endbfrange")},
            "BT /F 10 Tf 50 700 Td <000100020003000500060007> Tj ET"), "Wabff\ud83c\udf0a");
        Textauszug.Lesung l = lesen("a.pdf", pdfMehr(new String[] {
            "<< /Type /Font /Subtype /Type0 /BaseFont /Stumm /Encoding /Identity-H /DescendantFonts [<< /DW 500 >>] >>"},
            "BT /F 10 Tf 50 700 Td <00010002> Tj ET"));
        pruefe("ohne Unicode: Hinweis ORDX-0522 und 0523", "".equals(l.text)
                && l.ergebnis.befunde().toString().contains("ORDX-0522 OK: 2 Zeichen ohne Unicode-Zuordnung ausgelassen (Stumm)")
                && l.ergebnis.befunde().toString().contains("ORDX-0523"), l.text + " " + l.ergebnis.befunde());
        gleich("Kodierung aus dem Type-1-Programm", "a.pdf", pdfMehr(new String[] {
            "<< /Type /Font /Subtype /Type1 /BaseFont /CM /FontDescriptor << /FontFile 6 0 R >> >>",
            strom("", "%!PS-AdobeFont\n/Encoding 256 array\n0 1 255 {1 index exch /.notdef put} for\ndup 11 /ff put\n"
                      + "dup 25 /germandbls put\ndup 97 /a put\nreadonly def\ncurrentfile eexec dup 97 /b put")},
            "BT /F 10 Tf 50 700 Td (a\\013a\\031) Tj ET"), "affa\u00df");
        gleich("Kodierung aus dem CFF-Programm", "a.pdf", pdfMehr(new String[] {
            "<< /Type /Font /Subtype /Type1 /BaseFont /CM /FontDescriptor << /FontFile3 6 0 R >> >>",
            strom("/Subtype /Type1C /Filter /ASCIIHexDecode", hex(cff()) + ">")},
            "BT /F 10 Tf 50 700 Td (\\001\\002) Tj ET"), "A\u00df");
        gleich("Type 3 von TeX (a65)", "a.pdf",
                pdf("<< /Type /Font /Subtype /Type3 /FontMatrix [0.01 0 0 0.01 0 0] /FirstChar 27 /Widths [50] /Encoding "
                    + "<< /Differences [27 /a27 65 /a65 /a66 255 /a255] >> >>",
                    "BT /F 10 Tf 50 700 Td (A\\033B\\377) Tj ET"), "AffB\u00df");
        gleich("ActualText geht vor", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 50 700 Td (a) Tj /Span << /ActualText (\\376\\377\\000\\344) >> BDC (xyz) Tj EMC (b) Tj ET"),
                "a\u00e4b");
        gleich("Form-XObject mit eigenen Mitteln", "a.pdf", pdfMehr(new String[] {HELV,
            strom("/Type /XObject /Subtype /Form /BBox [0 0 9 9] /Matrix [1 0 0 1 0 -50] /Resources << /Font << /G 5 0 R >> >>",
                    "BT /G 10 Tf 50 700 Td (im Formular) Tj ET")},
            "BT /F 10 Tf 50 700 Td (davor) Tj ET q /X Do Q BT /F 10 Tf 50 600 Td (danach) Tj ET"),
            "davor\nim Formular\ndanach");
        gleich("Inline-Bild wird uebersprungen", "a.pdf",
                pdf(HELV, "BT /F 10 Tf 50 700 Td (vor) Tj ET BI /W 1 /H 1 /BPC 8 /CS /G ID (Tj EI x) EI BT /F 10 Tf 50 680 Td (nach) Tj ET"),
                "vor\nnach");
        gleich("Unsinn im Inhalt haelt nicht auf", "a.pdf",
                pdf(HELV, "BT /F 10 Tf ) > } 50 700 Td (gut) Tj ET"), "gut");
        gleich("Seite mit komprimiertem Inhalt in zwei Stroemen", "a.pdf", pdfZweiStroeme(), "ein Wort");
        byte[] ohne = pdf(HELV, "BT /F 10 Tf 50 700 Td (gerettet) Tj ET");
        gleich("ohne Querverweise (wie F15)", "a.pdf",
                java.util.Arrays.copyOf(ohne, new String(ohne, StandardCharsets.ISO_8859_1).indexOf("xref")), "gerettet");
    }

    private static void fehlerfaelle() throws IOException {
        kapitel("Fehler");
        Textauszug.Lesung l = lesen("a.gif", "GIF89a\1\0\1\0\0\0\0;".getBytes(StandardCharsets.ISO_8859_1));
        pruefe("Bild: ORDX-0520, ORA-20706", l.text == null && l.ergebnis.ersterFehler() != null
                && l.ergebnis.ersterFehler().code().equals("ORDX-0520")
                && l.ergebnis.ersterFehler().meldung().gruppe().oraFehler() == 20706, l.ergebnis.befunde().toString());
        l = lesen("leer.txt", new byte[0]);
        pruefe("leerer Inhalt: ORDX-0101", l.text == null && l.ergebnis.befunde().toString().contains("ORDX-0101"),
                l.ergebnis.befunde().toString());
        l = lesen("a.html", utf8("<html><body><img src=x></body></html>"));
        pruefe("HTML ohne Text: leer, Hinweis ORDX-0523", "".equals(l.text) && l.ergebnis.status() == Stufe.OK
                && l.ergebnis.befunde().toString().contains("ORDX-0523"), l.text + " " + l.ergebnis.befunde());
        String t = new String(pdf(HELV, "BT /F 10 Tf (x) Tj ET"), StandardCharsets.ISO_8859_1)
            .replace("/Root 1 0 R", "/Root 1 0 R /Encrypt << /Filter /Standard /V 2 /R 3 >>");
        l = lesen("a.pdf", t.getBytes(StandardCharsets.ISO_8859_1));
        pruefe("verschluesseltes PDF: ORDX-0520", l.text == null && l.ergebnis.befunde().toString().contains("ORDX-0520"),
                l.ergebnis.befunde().toString());
        Ergebnis a = Ordx.analysieren(new ByteQuelle(utf8("Moin\n")), "a.txt");
        pruefe("die Analyse kennt text_woerter nicht (JSON wie 0.7.0)", !a.alsJson().contains("text_"), a.alsJson());
    }

    // --------------------------------------------------------- PDF bauen

    /** Eine Seite, Schrift /F als Objekt 5. */
    private static byte[] pdf(String schrift, String inhalt) throws IOException {
        return pdfMehr(new String[] {schrift}, inhalt);
    }

    /** Objekte ab 5: das erste ist die Schrift /F, das zweite auch das XObject /X. */
    private static byte[] pdfMehr(String[] ab5, String inhalt) throws IOException {
        String[] o = new String[4 + ab5.length];
        o[0] = "<< /Type /Catalog /Pages 2 0 R >>";
        o[1] = "<< /Type /Pages /Kids [3 0 R] /Count 1 >>";
        o[2] = "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents 4 0 R /Resources << /Font << /F 5 0 R >>"
            + (ab5.length > 1 ? " /XObject << /X 6 0 R >>" : "") + " >> >>";
        o[3] = strom("", inhalt);
        System.arraycopy(ab5, 0, o, 4, ab5.length);
        return datei(o);
    }

    private static byte[] pdfZweiStroeme() throws IOException {
        String a = new String(zlib("BT /F 10 Tf 50 700 Td (ein) Tj"), StandardCharsets.ISO_8859_1);
        String b = new String(zlib("( Wort) Tj ET"), StandardCharsets.ISO_8859_1);
        return datei(new String[] {"<< /Type /Catalog /Pages 2 0 R >>",
            "<< /Type /Pages /Kids [3 0 R] /Count 1 /Resources << /Font << /F 5 0 R >> >> >>",
            "<< /Type /Page /Parent 2 0 R /MediaBox [0 0 595 842] /Contents [4 0 R 6 0 R] >>",
            strom("/Filter /FlateDecode", a), HELV, strom("/Filter /FlateDecode", b)});
    }

    private static byte[] datei(String[] o) throws IOException {
        StringBuilder sb = new StringBuilder("%PDF-1.4\n");
        int[] lage = new int[o.length];
        for (int i = 0; i < o.length; i++) {
            lage[i] = sb.length();
            sb.append(i + 1).append(" 0 obj\n").append(o[i]).append("\nendobj\n");
        }
        int xref = sb.length();
        sb.append("xref\n0 ").append(o.length + 1).append("\n0000000000 65535 f \n");
        for (int l : lage) {
            sb.append(String.format(Locale.ROOT, "%010d 00000 n \n", l));
        }
        sb.append("trailer\n<< /Size ").append(o.length + 1).append(" /Root 1 0 R >>\nstartxref\n").append(xref)
            .append("\n%%EOF\n");
        return sb.toString().getBytes(StandardCharsets.ISO_8859_1);
    }

    private static String strom(String dict, String daten) {
        return "<< /Length " + daten.length() + " " + dict + " >>\nstream\n" + daten + "\nendstream";
    }

    private static byte[] zlib(String s) {
        Deflater d = new Deflater();
        d.setInput(s.getBytes(StandardCharsets.ISO_8859_1));
        d.finish();
        byte[] b = new byte[1000];
        return java.util.Arrays.copyOf(b, d.deflate(b));
    }

    /** Kleinstes CFF: drei Glyphen, charset 0 (A, germandbls), Encoding 0 (Codes 1 und 2). */
    private static byte[] cff() {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        int[] kopf = {1, 0, 4, 1, 0, 1, 1, 1, 2, 'X', 0, 1, 1, 1, 10};
        // Top DICT (9 Byte): charset 15, Encoding 16, CharStrings 17 mit Stellen als 28 hi lo
        int dict = kopf.length;
        int nachDict = dict + 12 + 2 + 2;             // String INDEX leer, Global Subr INDEX leer
        int charset = nachDict;
        int kodierung = charset + 5;
        int zeichen = kodierung + 4;
        kopf[14] = 13;
        int[] top = {28, charset >> 8, charset & 0xFF, 15, 28, kodierung >> 8, kodierung & 0xFF, 16, 28, zeichen >> 8,
            zeichen & 0xFF, 17};
        int[] rest = {0, 0, 0, 0, 0, 0, 34, 0, 149, 0, 2, 1, 2, 0, 3, 1, 1, 2, 3, 4, 14, 14, 14};
        for (int[] teil : new int[][] {kopf, top, rest}) {
            for (int x : teil) {
                o.write(x);
            }
        }
        return o.toByteArray();
    }

    private static String hex(byte[] b) {
        StringBuilder sb = new StringBuilder();
        for (byte x : b) {
            sb.append(String.format(Locale.ROOT, "%02X", x & 0xFF));
        }
        return sb.toString();
    }

    // -------------------------------------------------------------- Hilfen

    private static Textauszug.Lesung lesen(String name, byte[] b) {
        return Textauszug.lesen(new ByteQuelle(b), name);
    }

    private static void gleich(String fall, String name, byte[] b, String soll) {
        Textauszug.Lesung l = lesen(name, b);
        pruefe(fall, soll.equals(l.text), "soll [" + sichtbar(soll) + "] ist [" + sichtbar(l.text) + "] "
                + l.ergebnis.befunde());
    }

    private static String sichtbar(String s) {
        return s == null ? "null" : s.replace("\n", "\\n").replace("\t", "\\t");
    }

    private static byte[] utf8(String s) {
        return s.getBytes(StandardCharsets.UTF_8);
    }

    private static byte[] ascii(String s) {
        return s.getBytes(StandardCharsets.US_ASCII);
    }

    private static Charset cs(String name) {
        return Charset.forName(name);
    }

    private static void kapitel(String s) {
        zeile("");
        zeile("== " + s);
    }

    private static void pruefe(String fall, boolean gut, String info) {
        if (gut) {
            ok++;
            zeile("OK     " + fall);
        } else {
            fehler++;
            zeile("FEHLER " + fall + " - " + info);
        }
    }

    private static void zeile(String s) {
        System.out.println(s);
        PROTOKOLL.append(s).append(System.lineSeparator());
    }
}
