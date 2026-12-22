package com.dan.orddemo.generator.dokument;

import java.io.ByteArrayOutputStream;
import java.nio.charset.Charset;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.Locale;

import com.dan.orddemo.generator.PruefdokumentAuftrag;
import com.dan.orddemo.generator.Textsoll;

/**
 * Erzeugt die Pruef-Dokumente (Nachtrag 3c). Die Inhalte sind kurz und
 * erfunden; die Suchbegriffe des Auftrags stehen im sichtbaren Text. Ab
 * Nachtrag 7c steht hier auch der Text, den ORDX herausziehen muss - neben der
 * Datei von Hand geschrieben, nicht aus ihr gelesen.
 */
public final class Pruefdokumente {

    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset LATIN1 = Charset.forName("ISO-8859-1");
    private static final Charset WIN1252 = Charset.forName("windows-1252");
    private static final Charset UTF16LE = Charset.forName("UTF-16LE");
    private static final String SOFTWARE = "ORD_DEMO MedienGenerator";

    private Pruefdokumente() {
    }

    public static byte[] erzeuge(PruefdokumentAuftrag a) {
        switch (a.getFormat()) {
            case PDF15:            return pdf15(a);
            case PDF_INKREMENTELL: return pdfInkrementell(a);
            case TXT_UTF16:        return txtUtf16(a);
            case XML_LATIN1:       return xmlLatin1(a);
            case HTML_1252:        return html1252(a);
            default:               return rtfUnicode(a);
        }
    }

    // ------------------------------------------------------------ PDF 1.5

    /** Seiteninhalt: Ueberschrift und Zeilen in Helvetica (WinAnsi); der Text geht auch nach voll. */
    private static byte[] seite(StringBuilder voll, String titel, String... zeilen) {
        voll.append(titel).append('\n');
        for (String z : zeilen) {
            voll.append(z).append('\n');
        }
        StringBuilder sb = new StringBuilder();
        sb.append("BT /F1 18 Tf 62 770 Td (").append(PdfSchreiber.pdfText(titel)).append(") Tj ET\n");
        double y = 735;
        for (String z : zeilen) {
            sb.append("BT /F1 11 Tf 62 ").append((int) y).append(" Td (").append(PdfSchreiber.pdfText(z))
              .append(") Tj ET\n");
            y -= 16;
        }
        return sb.toString().getBytes(LATIN1);
    }

    private static byte[] pdf15(PruefdokumentAuftrag a) {
        // Objekte 1-8 liegen im Objektstrom 12, 9-11 sind Inhaltsstroeme, 13 der Querverweis-Strom.
        String[] imStrom = {
            "<< /Type /Catalog /Pages 2 0 R /Lang (de-DE) >>",
            "<< /Type /Pages /Kids [3 0 R 6 0 R] /Count 3 >>",
            "<< /Type /Pages /Parent 2 0 R /Kids [4 0 R 5 0 R] /Count 2 >>",
            seitenObjekt(3, 9),
            seitenObjekt(3, 10),
            seitenObjekt(2, 11),
            "<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica /Encoding /WinAnsiEncoding >>",
            "<< /Title (" + PdfSchreiber.pdfText("Pr\u00fcfdokument PDF 1.5 (Objektstr\u00f6me)")
                + ") /Author (" + PdfSchreiber.pdfText("K\u00fcstenarchiv ORD_DEMO")
                + ") /Subject (" + PdfSchreiber.pdfText("Querverweis-Strom, Objektstr\u00f6me, FlateDecode")
                + ") /Keywords (Querverweis; Objektstrom; Seitenbaum) /Producer (" + SOFTWARE
                + ") /CreationDate (D:20261220064000+01'00') >>"
        };
        StringBuilder voll = new StringBuilder();
        byte[][] inhalte = {
            seite(voll, "Seite 1: Querverweis", "Dieses Pr\u00fcfdokument (fiktiv) hat keinen klassischen Querverweis.",
                  "Der Querverweis steht als Strom mit Pr\u00e4diktor 12 am Ende der Datei."),
            seite(voll, "Seite 2: Objektstrom", "Katalog, Seitenbaum, Seiten, Schrift und Infoverzeichnis",
                  "liegen gemeinsam in einem Objektstrom (Typ ObjStm)."),
            seite(voll, "Seite 3: Seitenbaum", "Der Seitenbaum ist verschachtelt: zwei Seiten unter einem",
                  "eigenen Knoten, die dritte direkt unter der Wurzel.")
        };

        a.setTextsoll(new Textsoll(voll.toString()));

        Out out = new Out();
        out.ascii("%PDF-1.5\n");
        out.raw(new byte[] {'%', (byte) 0xE2, (byte) 0xE3, (byte) 0xCF, (byte) 0xD3, '\n'});
        long[] versatz = new long[14];
        for (int i = 0; i < 3; i++) {
            byte[] z = Flate.zlib(inhalte[i]);
            versatz[9 + i] = out.size();
            out.ascii((9 + i) + " 0 obj\n<< /Length " + z.length + " /Filter /FlateDecode >>\nstream\n");
            out.raw(z);
            out.ascii("\nendstream\nendobj\n");
        }
        // Objektstrom: Kopf "Nummer Versatz ..." und die Objekte
        StringBuilder kopf = new StringBuilder();
        StringBuilder rumpf = new StringBuilder();
        for (int i = 0; i < imStrom.length; i++) {
            kopf.append(i + 1).append(' ').append(rumpf.length()).append(' ');
            rumpf.append(imStrom[i]).append('\n');
        }
        String k = kopf.toString().trim() + "\n";
        byte[] objStm = Flate.zlib((k + rumpf).getBytes(LATIN1));
        versatz[12] = out.size();
        out.ascii("12 0 obj\n<< /Type /ObjStm /N " + imStrom.length + " /First " + k.length()
                  + " /Length " + objStm.length + " /Filter /FlateDecode >>\nstream\n");
        out.raw(objStm);
        out.ascii("\nendstream\nendobj\n");

        // Querverweis-Strom: W [1 3 2], Praediktor 12 (PNG "Up") mit 6 Spalten
        versatz[13] = out.size();
        byte[] zeilen = new byte[14 * 7];
        byte[] vorige = new byte[6];
        for (int nr = 0; nr < 14; nr++) {
            byte[] e = new byte[6];
            if (nr == 0) {
                e[4] = (byte) 0xFF;
                e[5] = (byte) 0xFF;
            } else if (nr <= 8) {
                e[0] = 2;
                e[3] = 12;              // Objektstrom 12
                e[5] = (byte) (nr - 1);  // Stelle im Objektstrom
            } else {
                e[0] = 1;
                e[1] = (byte) (versatz[nr] >> 16);
                e[2] = (byte) (versatz[nr] >> 8);
                e[3] = (byte) versatz[nr];
            }
            zeilen[nr * 7] = 2;
            for (int s = 0; s < 6; s++) {
                zeilen[nr * 7 + 1 + s] = (byte) (e[s] - vorige[s]);
            }
            vorige = e;
        }
        byte[] xref = Flate.zlib(zeilen);
        String id = kennung(out.toByteArray());
        out.ascii("13 0 obj\n<< /Type /XRef /Size 14 /W [1 3 2] /Root 1 0 R /Info 8 0 R /ID [<" + id + "> <" + id
                  + ">] /Filter /FlateDecode /DecodeParms << /Columns 6 /Predictor 12 >> /Length " + xref.length
                  + " >>\nstream\n");
        out.raw(xref);
        out.ascii("\nendstream\nendobj\nstartxref\n" + versatz[13] + "\n%%EOF\n");
        return out.toByteArray();
    }

    private static String seitenObjekt(int eltern, int inhalt) {
        return "<< /Type /Page /Parent " + eltern + " 0 R /MediaBox [0 0 595.28 841.89] /Resources << /Font << /F1 7"
               + " 0 R >> /ProcSet [/PDF /Text] >> /Contents " + inhalt + " 0 R >>";
    }

    // --------------------------------------------------- PDF inkrementell

    private static byte[] pdfInkrementell(PruefdokumentAuftrag a) {
        PdfSchreiber p = new PdfSchreiber();
        p.neueSeite();
        p.text(62, 770, 18, true, "Pr\u00fcfdokument mit inkrementeller \u00c4nderung");
        p.text(62, 735, 11, false, "Fassung 1 hatte keinen Sprachvermerk und einen anderen Titel.");
        p.text(62, 719, 11, false, "Fassung 2 h\u00e4ngt einen neuen Katalog (mit /Lang) und ein neues");
        p.text(62, 703, 11, false, "Infoverzeichnis an. Thema der Seite: das Leuchtfeuer (fiktiv).");
        String[][] info = {
            {"Title", "Pr\u00fcfdokument inkrementell (Fassung 1)"},
            {"Author", "K\u00fcstenarchiv ORD_DEMO"},
            {"Producer", SOFTWARE},
            {"CreationDate", "D:20261220064000+01'00'"}
        };
        a.setTextsoll(new Textsoll(p.gesetzterText()));
        byte[] basis = p.fertig(info, null);
        String text = new String(basis, LATIN1);
        int sx = text.lastIndexOf("startxref\n");
        long alteXref = Long.parseLong(text.substring(sx + 10, text.indexOf('\n', sx + 10)).trim());
        int size = Integer.parseInt(text.substring(text.indexOf("/Size ") + 6, text.indexOf(' ', text.indexOf("/Size ") + 6)));
        String idAlt = text.substring(text.indexOf("/ID [<") + 6, text.indexOf('>', text.indexOf("/ID [<")));

        Out out = new Out();
        out.raw(basis);
        long v1 = out.size();
        out.ascii("1 0 obj\n<< /Type /Catalog /Pages 2 0 R /Lang (de) >>\nendobj\n");
        long v5 = out.size();
        out.raw(("5 0 obj\n<< /Title (" + PdfSchreiber.pdfText("Pr\u00fcfdokument inkrementell (Fassung 2)")
                 + ") /Author (" + PdfSchreiber.pdfText("K\u00fcstenarchiv ORD_DEMO") + ") /Producer (" + SOFTWARE
                 + ") /CreationDate (D:20261220064000+01'00') /ModDate (D:20261220064500+01'00') >>\nendobj\n")
                .getBytes(LATIN1));
        long xref = out.size();
        out.ascii("xref\n0 2\n0000000000 65535 f \n" + String.format(Locale.ROOT, "%010d 00000 n \n", v1)
                  + "5 1\n" + String.format(Locale.ROOT, "%010d 00000 n \n", v5));
        String idNeu = kennung(out.toByteArray());
        out.ascii("trailer\n<< /Size " + size + " /Root 1 0 R /Info 5 0 R /Prev " + alteXref + " /ID [<" + idAlt
                  + "> <" + idNeu + ">] >>\nstartxref\n" + xref + "\n%%EOF\n");
        return out.toByteArray();
    }

    // ------------------------------------------------------------- Texte

    private static byte[] txtUtf16(PruefdokumentAuftrag a) {
        String t = "Seezeichen im K\u00fcstenarchiv (fiktiv)\r\n"
                 + "====================================\r\n"
                 + "\r\n"
                 + "Eine gr\u00fcne Tonne markiert die Steuerbordseite des Fahrwassers,\r\n"
                 + "eine rote Tonne die Backbordseite \u2013 jeweils in Fahrtrichtung vom Meer.\r\n"
                 + "Leuchtt\u00fcrme, Baken und Tonnen hei\u00dfen zusammen Seezeichen.\r\n"
                 + "\r\n"
                 + "Diese Datei ist UTF-16 (Little-Endian) mit Byte-Order-Mark.\r\n";
        a.setTextsoll(new Textsoll(t));
        byte[] b = t.getBytes(UTF16LE);
        byte[] d = new byte[b.length + 2];
        d[0] = (byte) 0xFF;
        d[1] = (byte) 0xFE;
        System.arraycopy(b, 0, d, 2, b.length);
        return d;
    }

    private static byte[] xmlLatin1(PruefdokumentAuftrag a) {
        String t = "<?xml version=\"1.0\" encoding=\"ISO-8859-1\"?>\n"
                 + "<!-- Pegelstaende Buesum (fiktiv) - Pruefdokument fuer ORDX, Stufe 3c -->\n"
                 + "<pegel xmlns=\"urn:ord-demo:kuestenarchiv:pegel:1\" xml:lang=\"de\" station=\"B\u00fcsum\">\n"
                 + "  <titel>Pegelstand am B\u00fcsumer Hafen (fiktiv)</titel>\n"
                 + "  <messung zeit=\"2026-06-15T06:10:00\" art=\"Hochwasser\" cm=\"512\"/>\n"
                 + "  <messung zeit=\"2026-06-15T12:25:00\" art=\"Niedrigwasser\" cm=\"161\"/>\n"
                 + "  <messung zeit=\"2026-06-15T18:35:00\" art=\"Hochwasser\" cm=\"498\"/>\n"
                 + "  <hinweis xml:lang=\"en\">Sample data, not for navigation.</hinweis>\n"
                 + "  <hinweis>Fiktive Werte, nicht f\u00fcr die Schifffahrt. Gr\u00f6\u00dfter Pegelstand: 512 cm.</hinweis>\n"
                 + "</pegel>\n";
        // Attribute mit einem Wort ab vier Buchstaben (station, art), sonst der Text der Elemente
        a.setTextsoll(new Textsoll("B\u00fcsum Pegelstand am B\u00fcsumer Hafen (fiktiv) Hochwasser Niedrigwasser Hochwasser "
                 + "Sample data, not for navigation. "
                 + "Fiktive Werte, nicht f\u00fcr die Schifffahrt. Gr\u00f6\u00dfter Pegelstand: 512 cm."));
        return t.getBytes(LATIN1);
    }

    private static byte[] html1252(PruefdokumentAuftrag a) {
        String t = "<!DOCTYPE html>\r\n"
                 + "<html>\r\n"
                 + "<head>\r\n"
                 + "<meta charset=\"windows-1252\">\r\n"
                 + "<meta http-equiv=\"Content-Language\" content=\"de\">\r\n"
                 + "<title>Kurtaxe und Strandkorbmiete (fiktiv)</title>\r\n"
                 + "</head>\r\n"
                 + "<body>\r\n"
                 + "<h1>Kurtaxe und Strandkorbmiete am Timmendorfer Strand</h1>\r\n"
                 + "<p>\u201eStrandkorb am Meer\u201c \u2013 Preise 2026 (fiktiv):</p>\r\n"
                 + "<ul>\r\n"
                 + "<li>Kurtaxe je Tag: 3,50 \u20ac</li>\r\n"
                 + "<li>Strandkorbmiete je Tag: 14,00 \u20ac, je Woche 75,00 \u20ac</li>\r\n"
                 + "</ul>\r\n"
                 + "<p>Pr\u00fcfdokument f\u00fcr ORDX: Zeichensatz windows-1252, Sprache nur im "
                 + "Content-Language-Vermerk.</p>\r\n"
                 + "</body>\r\n"
                 + "</html>\r\n";
        a.setTextsoll(new Textsoll("Kurtaxe und Strandkorbmiete (fiktiv) "
                 + "Kurtaxe und Strandkorbmiete am Timmendorfer Strand "
                 + "\u201eStrandkorb am Meer\u201c \u2013 Preise 2026 (fiktiv): "
                 + "Kurtaxe je Tag: 3,50 \u20ac Strandkorbmiete je Tag: 14,00 \u20ac, je Woche 75,00 \u20ac "
                 + "Pr\u00fcfdokument f\u00fcr ORDX: Zeichensatz windows-1252, Sprache nur im Content-Language-Vermerk."));
        return t.getBytes(WIN1252);
    }

    private static byte[] rtfUnicode(PruefdokumentAuftrag a) {
        String t = "{\\rtf1\\ansi\\ansicpg1252\\deff0{\\fonttbl{\\f0\\fswiss Helvetica;}}\r\n"
                 + "{\\info{\\title Robbenstation (fiktiv)}{\\author K\\'fcstenarchiv ORD_DEMO}}\r\n"
                 + "\\pard\\plain\\lang1031\\f0\\fs28\\b Robbenstation Friedrichskoog (fiktiv)\\b0\\par\r\n"
                 + "\\fs22 Im Aufzuchtbecken schwimmen heute vier Heuler. Die Pflege kostet \\u8364? 12 je Tag "
                 + "(fiktiv).\\par\r\n"
                 + "Gr\\'fc\\'dfe von der K\\'fcste \\u8211? Pr\\'fcfdokument f\\'fcr ORDX (\\\\uN-Zeichen).\\par\r\n"
                 + "}\r\n";
        a.setTextsoll(new Textsoll("Robbenstation Friedrichskoog (fiktiv) "
                 + "Im Aufzuchtbecken schwimmen heute vier Heuler. Die Pflege kostet \u20ac 12 je Tag (fiktiv). "
                 + "Gr\u00fc\u00dfe von der K\u00fcste \u2013 Pr\u00fcfdokument f\u00fcr ORDX (\\uN-Zeichen)."));
        return t.getBytes(ASCII);
    }

    // ------------------------------------------------------------- Hilfen

    private static String kennung(byte[] inhalt) {
        try {
            byte[] d = MessageDigest.getInstance("SHA-256").digest(inhalt);
            StringBuilder sb = new StringBuilder();
            for (int i = 0; i < 16; i++) {
                sb.append(String.format(Locale.ROOT, "%02X", d[i] & 0xFF));
            }
            return sb.toString();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    private static final class Out extends ByteArrayOutputStream {
        void ascii(String s) {
            raw(s.getBytes(ASCII));
        }

        void raw(byte[] b) {
            write(b, 0, b.length);
        }
    }
}
