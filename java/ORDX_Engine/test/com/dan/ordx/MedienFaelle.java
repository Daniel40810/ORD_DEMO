package com.dan.ordx;

import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.xml.MediumXml;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.io.StringReader;
import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;
import javax.xml.parsers.DocumentBuilderFactory;
import org.xml.sax.InputSource;

/**
 * Grenzfaelle der Ton-, Film- und Dokumentleser (Stufe 3c), die weder das
 * Archiv noch die Pruefdateien abdecken: seltene Kodierungen, Textfelder in
 * Latin-1, MP4 nur mit Ton, PDF mit /Count-Abweichung, Verschluesselung,
 * Linearisierung und Seitenbaum-Zyklus, Sprachangaben in HTML, XML, RTF und
 * PDF, externe Entitaeten. Die Dateien entstehen hier im Speicher.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 */
public final class MedienFaelle {

    private static int ok;
    private static int fehler;

    public static void main(String[] args) throws IOException {
        // ------------------------------------------------------------- WAV
        byte[] pcm = new byte[1600];
        for (int i = 0; i < 800; i++) {
            int v = (int) (8000 * Math.sin(i * 0.2));
            pcm[2 * i] = (byte) v;
            pcm[2 * i + 1] = (byte) (v >> 8);
        }
        byte[] fmt16 = cat(le16(1), le16(1), le32(8000), le32(16000), le16(2), le16(16));
        byte[] wav = riff("WAVE", chunk("fmt ", fmt16), chunk("data", pcm));
        fall("WAV PCM 16 Bit, voll", wav, "a.wav", "voll", "OK", null, "kompression=MS_PCM", "einzelwerte=800",
                "dauer_ms=100", "dauer_s=0", "bits=16");
        byte[] info = chunk("LIST", cat(txt("INFO"), chunk("INAM", cat(txt("M"), b(0xF6), txt("we"), b(1, 0)))));
        Ergebnis e = fall("WAV mit LIST/INFO vor fmt (Latin-1, Steuerzeichen)",
                riff("WAVE", info, chunk("fmt ", fmt16), chunk("data", pcm)), "a.wav", "struktur", "OK", null,
                "metadaten=RIFF-INFO", "zeichensatz=ISO-8859-1");
        pruefe("  Textfeld INAM dekodiert", e != null && e.metadaten().size() == 1
                && e.metadaten().get(0).text().startsWith("M\u00f6we"), e == null ? "-" : e.metadaten().toString());
        pruefe("  comments-XML wohlgeformt (Steuerzeichen entfernt)", e != null && wohlgeformt(MediumXml.schreiben(e)),
                e == null ? "-" : MediumXml.schreiben(e));
        byte[] lang = riff("WAVE", chunk("fmt ", fmt16), cat(txt("data"), le32(8000), pcm));
        fall("WAV: data laenger als die Datei", lang, "a.wav", "struktur", "WARNUNG", "ORDX-0302");
        fall("WAV ohne data", riff("WAVE", chunk("fmt ", fmt16)), "a.wav", "struktur", "FEHLER", "ORDX-0303");
        byte[] adpcm = riff("WAVE", chunk("fmt ", cat(le16(2), le16(1), le32(8000), le32(4096), le16(256), le16(4),
                le16(2), le16(500))), chunk("data", new byte[512]));
        fall("WAV MS-ADPCM: Eigenschaften", adpcm, "a.wav", "struktur", "OK", null, "kompression=MS_ADPCM");
        fall("WAV MS-ADPCM voll: nicht dekodiert", adpcm, "a.wav", "voll", "WARNUNG", "ORDX-0305");

        // -------------------------------------------------------------- AU
        byte[] au721 = cat(txt(".snd"), be32(32), be32(400), be32(23), be32(8000), be32(1), txt("titel=x\0"),
                new byte[400]);
        fall("AU G.721: Eigenschaften", au721, "a.au", "struktur", "OK", null, "kompression=ADPCM_G721",
                "metadaten=AU-ANMERKUNG");
        fall("AU G.721 voll: nicht dekodiert", au721, "a.au", "voll", "WARNUNG", "ORDX-0305");
        fall("AU mit Kopf unter 24 Byte", cat(txt(".snd"), be32(16), be32(0), be32(3), be32(8000), be32(1)),
                "a.au", "struktur", "FEHLER", "ORDX-0301");
        fall("AU mit Kodierung 99", cat(txt(".snd"), be32(24), be32(8), be32(99), be32(8000), be32(1),
                new byte[8]), "a.au", "struktur", "FEHLER", "ORDX-0309");

        // ------------------------------------------------------------ AIFF
        byte[] s8 = new byte[400];
        for (int i = 0; i < s8.length; i++) {
            s8[i] = (byte) (i * 7);
        }
        byte[] aiff = form("AIFF", iff("COMM", cat(be16(1), be32(400), be16(8), ext80(11025))),
                iff("SSND", cat(be32(0), be32(0), s8)));
        fall("AIFF 8 Bit, voll", aiff, "a.aif", "voll", "OK", null, "kompression=TWOS", "bits=8", "abtastrate=11025",
                "einzelwerte=400");
        byte[] kurz = form("AIFF", iff("COMM", cat(be16(1), be32(4000), be16(8), ext80(11025))),
                iff("SSND", cat(be32(0), be32(0), s8)));
        fall("AIFF: COMM nennt mehr Rahmen", kurz, "a.aif", "struktur", "WARNUNG", "ORDX-0302");
        byte[] fl32 = form("AIFC", iff("FVER", be32(0xA2805140)),
                iff("COMM", cat(be16(1), be32(100), be16(32), ext80(8000), txt("fl32"), pstr("32-bit float"))),
                iff("SSND", cat(be32(0), be32(0), new byte[400])));
        fall("AIFC fl32, voll", fl32, "a.aifc", "voll", "OK", null, "format=AIFC", "kompression=FL32",
                "kodierung=PCM_FLOAT");
        byte[] ulaw = form("AIFC", iff("FVER", be32(0xA2805140)),
                iff("COMM", cat(be16(1), be32(100), be16(16), ext80(8000), txt("ulaw"), pstr(""))),
                iff("SSND", cat(be32(0), be32(0), new byte[100])));
        fall("AIFC ulaw, voll", ulaw, "a.aifc", "voll", "OK", null, "kompression=ULAW", "einzelwerte=100");

        // ---------------------------------------------------- MP4 nur Ton
        byte[] mp4 = mp4Ton(pcm);
        fall("MP4 nur mit Tonspur: Ton (audio/mp4)", mp4, "a.mp4", "voll", "OK", null, "format=MP4", "art=AUDIO",
                "mime=audio/mp4", "abtastrate=8000", "kanaele=1", "dauer_ms=100");
        fall("MP4 nur Ton, als VIDEO erwartet (ORDX-0104)", mp4, "a.m4a", "struktur;art=VIDEO", "FEHLER", "ORDX-0104");

        // ------------------------------------------------------------- PDF
        fall("PDF minimal", pdf(null, "<< /Type /Pages /Kids [3 0 R] /Count 1 >>", null), "a.pdf", "struktur", "OK",
                null, "seiten=1", "pdf_version=1.4", "fassungen=1", "verschluesselt=false");
        fall("PDF: /Count nennt 2, Seitenbaum hat 1", pdf(null, "<< /Type /Pages /Kids [3 0 R] /Count 2 >>", null),
                "a.pdf", "struktur", "OK", "ORDX-0510", "seiten=1");
        fall("PDF: Seitenbaum mit Zyklus", pdf(null, "<< /Type /Pages /Kids [2 0 R] /Count 1 >>", null), "a.pdf",
                "struktur", "FEHLER", "ORDX-0505");
        fall("PDF verschluesselt", pdf(null, "<< /Type /Pages /Kids [3 0 R] /Count 1 >>",
                "/Encrypt << /Filter /Standard /V 2 /R 3 >>"), "a.pdf", "struktur", "WARNUNG", "ORDX-0507",
                "verschluesselt=true");
        fall("PDF /Lang UTF-16 (en-GB)", pdf("/Lang <FEFF0065006E002D00470042>",
                "<< /Type /Pages /Kids [3 0 R] /Count 1 >>", null), "a.pdf", "struktur", "OK", null, "sprache=en");
        fall("PDF linearisiert: eine Fassung", pdfLinearisiert(), "a.pdf", "struktur", "OK", null, "fassungen=1");
        fall("PDF ohne Querverweise: Objekte gesucht", txt("%PDF-1.4\n1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\n"
                + "endobj\n2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n3 0 obj\n<< /Type /Page "
                + "/Parent 2 0 R >>\nendobj\n"), "a.pdf", "struktur", "WARNUNG", "ORDX-0506", "seiten=1");

        // --------------------------------------------------------- Sprache
        fall("HTML lang=en-GB", txt("<!DOCTYPE html><html lang=\"en-GB\"><body>x</body></html>"), "a.html",
                "struktur", "OK", null, "sprache=en");
        fall("HTML meta content-language", txt("<html><head><meta http-equiv=\"Content-Language\" "
                + "content=\"fr\"></head><body>x</body></html>"), "a.html", "struktur", "OK", null, "sprache=fr");
        fall("XML xml:lang x-default, dann nl-NL", txt("<?xml version=\"1.0\"?><a xml:lang=\"x-default\">"
                + "<b xml:lang=\"nl-NL\">x</b></a>"), "a.xml", "struktur", "OK", null, "sprache=nl");
        fall("RTF \\deflang1043", txt("{\\rtf1\\ansi\\deflang1043 Hallo}"), "a.rtf", "struktur", "OK", null,
                "sprache=nl");
        e = fall("RTF \\lang1024 (keine Sprache)", txt("{\\rtf1\\ansi\\lang1024 x}"), "a.rtf", "struktur", "OK", null);
        pruefe("  ohne Sprache", e != null && e.wert("sprache") == null, e == null ? "-" : e.alsJson());

        // -------------------------------------------------------------- XML
        fall("XML nicht wohlgeformt", txt("<?xml version=\"1.0\"?><a><b></a>"), "a.xml", "struktur", "WARNUNG",
                "ORDX-0508");
        fall("XML mit externer Entitaet (wird nicht geladen)", txt("<?xml version=\"1.0\"?><!DOCTYPE a ["
                + "<!ENTITY x SYSTEM \"file:///etc/passwd\">]><a>&x;</a>"), "a.xml", "struktur", "OK", null);

        System.out.println("----------------------------------------");
        System.out.println("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler);
        System.exit(fehler == 0 ? 0 : 1);
    }

    /** Analysiert; tiefe "struktur"/"voll", optional "...;art=X". Liefert das Ergebnis (null bei Abbruch). */
    private static Ergebnis fall(String titel, byte[] daten, String name, String tiefe, String status, String code,
                                 String... werte) {
        Ergebnis e;
        try {
            e = Ordx.analysieren(new ByteQuelle(daten), name, Optionen.aus("tiefe=" + tiefe));
        } catch (RuntimeException x) {
            pruefe(titel, false, x.toString());
            return null;
        }
        boolean gut = status == null || status.equals(e.status().name());
        boolean codeDa = code == null;
        for (Befund b : e.befunde()) {
            codeDa |= b.code().equals(code);
            gut &= b.meldung() != Meldung.INTERN;
        }
        gut &= codeDa;
        java.util.Map<String, Object> m = e.alsMap();
        for (String w : werte) {
            int p = w.indexOf('=');
            Object ist = m.get(w.substring(0, p));
            gut &= ist != null && ist.toString().equals(w.substring(p + 1));
        }
        pruefe(titel, gut, e.alsJson());
        return e;
    }

    private static void pruefe(String titel, boolean gut, String info) {
        if (gut) {
            ok++;
            System.out.println("OK      " + titel);
        } else {
            fehler++;
            System.out.println("FEHLER  " + titel);
            System.out.println("        " + info);
        }
    }

    private static boolean wohlgeformt(String xml) {
        try {
            DocumentBuilderFactory f = DocumentBuilderFactory.newInstance();
            f.setNamespaceAware(true);
            f.newDocumentBuilder().parse(new InputSource(new StringReader(xml)));
            return true;
        } catch (Exception x) {
            return false;
        }
    }

    // ------------------------------------------------------------- Bauteile

    private static byte[] riff(String typ, byte[]... teile) {
        byte[] inhalt = cat(txt(typ), cat(teile));
        return cat(txt("RIFF"), le32(inhalt.length), inhalt);
    }

    /** RIFF-Block mit Fuellbyte bei ungerader Laenge. */
    private static byte[] chunk(String id, byte[] d) {
        return cat(txt(id), le32(d.length), d, d.length % 2 == 1 ? new byte[1] : new byte[0]);
    }

    private static byte[] form(String typ, byte[]... teile) {
        byte[] inhalt = cat(txt(typ), cat(teile));
        return cat(txt("FORM"), be32(inhalt.length), inhalt);
    }

    private static byte[] iff(String id, byte[] d) {
        return cat(txt(id), be32(d.length), d, d.length % 2 == 1 ? new byte[1] : new byte[0]);
    }

    /** Pascal-String mit Fuellbyte auf gerade Laenge. */
    private static byte[] pstr(String s) {
        byte[] t = txt(s);
        byte[] r = new byte[(t.length + 2) & ~1];
        r[0] = (byte) t.length;
        System.arraycopy(t, 0, r, 1, t.length);
        return r;
    }

    /** 80-Bit-Gleitkommazahl (IEEE extended, big endian) fuer ganze Zahlen > 0. */
    private static byte[] ext80(long wert) {
        int exp = 63 - Long.numberOfLeadingZeros(wert);
        long mantisse = wert << (63 - exp);
        byte[] r = new byte[10];
        int e = exp + 16383;
        r[0] = (byte) (e >> 8);
        r[1] = (byte) e;
        for (int i = 0; i < 8; i++) {
            r[2 + i] = (byte) (mantisse >>> (56 - 8 * i));
        }
        return r;
    }

    private static byte[] atom(String typ, byte[]... teile) {
        byte[] inhalt = cat(teile);
        return cat(be32(8 + inhalt.length), txt(typ), inhalt);
    }

    /** MP4 mit einer Tonspur twos (16 Bit mono, 8000 Hz), mdat vor moov. */
    private static byte[] mp4Ton(byte[] pcmLe) {
        byte[] pcmBe = new byte[pcmLe.length];
        for (int i = 0; i + 1 < pcmLe.length; i += 2) {
            pcmBe[i] = pcmLe[i + 1];
            pcmBe[i + 1] = pcmLe[i];
        }
        int n = pcmBe.length / 2;
        byte[] ftyp = atom("ftyp", txt("isom"), be32(0x200), txt("isommp41"));
        byte[] mdat = atom("mdat", pcmBe);
        int datenLage = ftyp.length + 8;
        byte[] mvhd = atom("mvhd", be32(0), be32(0), be32(0), be32(1000), be32(100), be32(0x10000), be16(0x100),
                new byte[10], matrix(), new byte[24], be32(2));
        byte[] tkhd = atom("tkhd", be32(7), be32(0), be32(0), be32(1), be32(0), be32(100), new byte[8], be16(0),
                be16(0), be16(0x100), be16(0), matrix(), be32(0), be32(0));
        byte[] mdhd = atom("mdhd", be32(0), be32(0), be32(0), be32(8000), be32(n), be16(0x55C4), be16(0));
        byte[] hdlr = atom("hdlr", be32(0), be32(0), txt("soun"), new byte[12], txt("Ton\0"));
        byte[] stsd = atom("stsd", be32(0), be32(1), cat(be32(36), txt("twos"), new byte[6], be16(1), be16(0),
                be16(0), be32(0), be16(1), be16(16), be16(0), be16(0), be32(8000 << 16)));
        byte[] stts = atom("stts", be32(0), be32(1), be32(n), be32(1));
        byte[] stsc = atom("stsc", be32(0), be32(1), be32(1), be32(n), be32(1));
        byte[] stsz = atom("stsz", be32(0), be32(2), be32(n));
        byte[] stco = atom("stco", be32(0), be32(1), be32(datenLage));
        byte[] smhd = atom("smhd", be32(0), be32(0));
        byte[] stbl = atom("stbl", stsd, stts, stsc, stsz, stco);
        byte[] minf = atom("minf", smhd, stbl);
        byte[] trak = atom("trak", tkhd, atom("mdia", mdhd, hdlr, minf));
        return cat(ftyp, mdat, atom("moov", mvhd, trak));
    }

    private static byte[] matrix() {
        return cat(be32(0x10000), be32(0), be32(0), be32(0), be32(0x10000), be32(0), be32(0), be32(0),
                be32(0x40000000));
    }

    /**
     * PDF 1.4 mit Katalog (1), Seitenbaum (2) und Seite (3); katalogZusatz
     * kommt in den Katalog, trailerZusatz in den trailer.
     */
    private static byte[] pdf(String katalogZusatz, String seiten, String trailerZusatz) {
        List<String> objekte = new ArrayList<>();
        objekte.add("<< /Type /Catalog /Pages 2 0 R" + (katalogZusatz == null ? "" : " " + katalogZusatz) + " >>");
        objekte.add(seiten);
        objekte.add("<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 200] >>");
        StringBuilder sb = new StringBuilder("%PDF-1.4\n");
        long[] lagen = new long[objekte.size()];
        for (int i = 0; i < objekte.size(); i++) {
            lagen[i] = sb.length();
            sb.append(i + 1).append(" 0 obj\n").append(objekte.get(i)).append("\nendobj\n");
        }
        long xref = sb.length();
        sb.append("xref\n0 ").append(objekte.size() + 1).append("\n0000000000 65535 f \n");
        for (long l : lagen) {
            sb.append(String.format("%010d 00000 n \n", l));
        }
        sb.append("trailer\n<< /Size ").append(objekte.size() + 1).append(" /Root 1 0 R")
          .append(trailerZusatz == null ? "" : " " + trailerZusatz).append(" >>\nstartxref\n").append(xref)
          .append("\n%%EOF\n");
        return txt(sb.toString());
    }

    /** Linearisiertes PDF im Aufbau: Kennobjekt zuerst, zwei Querverweis-Abschnitte (der erste mit /Prev). */
    private static byte[] pdfLinearisiert() {
        StringBuilder sb = new StringBuilder("%PDF-1.4\n");
        long l4 = sb.length();
        sb.append("4 0 obj\n<< /Linearized 1 /L 0 /N 1 >>\nendobj\n");
        long l1 = sb.length();
        sb.append("1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n");
        long l2 = sb.length();
        sb.append("2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n");
        long l3 = sb.length();
        sb.append("3 0 obj\n<< /Type /Page /Parent 2 0 R >>\nendobj\n");
        long xrefHaupt = sb.length();
        sb.append("xref\n0 4\n0000000000 65535 f \n").append(String.format("%010d 00000 n \n", l1))
          .append(String.format("%010d 00000 n \n", l2)).append(String.format("%010d 00000 n \n", l3))
          .append("trailer\n<< /Size 5 /Root 1 0 R >>\n");
        long xrefErst = sb.length();
        sb.append("xref\n4 1\n").append(String.format("%010d 00000 n \n", l4))
          .append("trailer\n<< /Size 5 /Root 1 0 R /Prev ").append(xrefHaupt).append(" >>\nstartxref\n")
          .append(xrefErst).append("\n%%EOF\n");
        return txt(sb.toString());
    }

    private static byte[] le16(int v) {
        return b(v & 0xFF, (v >> 8) & 0xFF);
    }

    private static byte[] le32(int v) {
        return b(v & 0xFF, (v >> 8) & 0xFF, (v >> 16) & 0xFF, (v >>> 24) & 0xFF);
    }

    private static byte[] be16(int v) {
        return b((v >> 8) & 0xFF, v & 0xFF);
    }

    private static byte[] be32(int v) {
        return b((v >>> 24) & 0xFF, (v >> 16) & 0xFF, (v >> 8) & 0xFF, v & 0xFF);
    }

    private static byte[] txt(String s) {
        return s.getBytes(StandardCharsets.ISO_8859_1);
    }

    private static byte[] b(int... w) {
        byte[] r = new byte[w.length];
        for (int i = 0; i < w.length; i++) {
            r[i] = (byte) w[i];
        }
        return r;
    }

    private static byte[] cat(byte[]... teile) {
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        for (byte[] t : teile) {
            o.write(t, 0, t.length);
        }
        return o.toByteArray();
    }
}
