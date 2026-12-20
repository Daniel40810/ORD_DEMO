package com.dan.ordx.erkennung;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;
import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Formaterkennung am Inhalt (Signaturen), mit der Endung als Gegenprobe.
 *
 * Regeln (doc/KONZEPT.md, Stufe 3):
 * <ol>
 * <li>Der Inhalt gewinnt. Passt die Endung nicht oder fehlt sie: WARNUNG.</li>
 * <li>Starke Signaturen (JPEG, PNG, RIFF ...) gelten immer. Schwache
 *     (TGA ohne Fusszeile, WBMP, PCX, MP3-Rahmen) nur mit passender Endung.</li>
 * <li>Bekannte, aber nicht unterstuetzte Formate (MP3, ZIP ...): FEHLER mit Namen.</li>
 * <li>Ohne Signatur gilt die Text-Erkennung nur bei Text-Endung (txt, csv),
 *     unbekannter Endung oder ganz ohne Endung. Verspricht die Endung ein
 *     Format mit Signatur (z. B. .pdf), ist das ein FEHLER.</li>
 * <li>Bei Textformaten werden Zeichensatz, BOM und Zeilenende bestimmt;
 *     eine Angabe im Dokument (XML-Deklaration, HTML-meta, RTF-ansicpg)
 *     hat Vorrang vor dem Bytemuster.</li>
 * </ol>
 */
public final class Erkennung {

    /** So viele Byte vom Anfang reichen fuer alle Signaturen. */
    static final int KOPF = 4096;

    /** Laenge der TGA-2.0-Fusszeile ("TRUEVISION-XFILE.\0" in den letzten 18 Byte). */
    static final int TGA_FUSS = 26;

    private static final Pattern XML_ENCODING =
            Pattern.compile("<\\?xml[^>]*?encoding\\s*=\\s*[\"']([A-Za-z0-9._:-]+)[\"']");
    private static final Pattern HTML_CHARSET =
            Pattern.compile("<meta[^>]+?charset\\s*=\\s*[\"']?([A-Za-z0-9._:-]+)",
                    Pattern.CASE_INSENSITIVE);
    private static final Pattern RTF_CODEPAGE = Pattern.compile("\\\\ansicpg(\\d+)");

    private Erkennung() {
    }

    /** Dateiendung klein ohne Punkt; "" ohne Endung; null ohne Namen. */
    public static String endungAus(String name) {
        if (name == null || name.trim().isEmpty()) {
            return null;
        }
        String n = name.trim();
        int s = Math.max(n.lastIndexOf('/'), n.lastIndexOf('\\'));
        n = n.substring(s + 1);
        int p = n.lastIndexOf('.');
        if (p <= 0 || p == n.length() - 1) {
            return "";
        }
        return n.substring(p + 1).toLowerCase(Locale.ROOT);
    }

    /**
     * Erkennt das Format und traegt Format, MIME, Groesse, Endung, Textangaben
     * und Befunde in das Ergebnis ein.
     */
    public static void erkennen(Quelle q, String name, Ergebnis e) throws IOException {
        long n = q.laenge();
        String endung = endungAus(name);
        e.bytes(n);
        e.endung(endung);
        if (n == 0) {
            e.befund(Meldung.LEER);
            return;
        }
        byte[] kopf = q.bytes(0, (int) Math.min(n, KOPF));
        byte[] fuss = q.bytes(Math.max(0, n - TGA_FUSS), (int) Math.min(n, TGA_FUSS));

        boolean textartig = kopfIstTextartig(kopf);
        Format f = signatur(kopf, fuss, n, endung);
        if (f == null && textartig) {
            f = textSignatur(q, n, endung);
        }
        if (f != null) {
            e.format(f);
            endungPruefen(e, f, endung);
            if (f.istText()) {
                textAngaben(q, n, f, e);
            } else if (f.art() == com.dan.ordx.Art.DOKUMENT) {
                e.wert("bom", Boolean.FALSE);
            }
            return;
        }

        String fremd = fremdSignatur(kopf, n, endung);
        if (fremd != null) {
            e.erkannt(fremd);
            e.befund(Meldung.NICHT_UNTERSTUETZT, fremd);
            return;
        }

        // keine Signatur: Text?
        TextAnalyse t = textartig ? textAnalyse(q, n) : null;
        if (t == null || !t.istText()) {
            e.befund(Meldung.UNBEKANNT);
            return;
        }
        Format nachEndung = Format.zurEndung(endung);
        Format textFormat;
        if (endung == null) {
            textFormat = Format.TXT;
        } else if (endung.isEmpty()) {
            textFormat = Format.TXT;
            e.befund(Meldung.ENDUNG_FEHLT, Format.TXT.kennung());
        } else if (nachEndung == null) {
            textFormat = Format.TXT;
            e.befund(Meldung.ENDUNG_UNBEKANNT, endung, Format.TXT.kennung());
        } else if (nachEndung.familie() == Format.Familie.TEXT) {
            textFormat = nachEndung;
        } else {
            e.mime(Format.TXT.mime());
            e.befund(Meldung.ENDUNG_OHNE_SIGNATUR, endung, nachEndung.kennung(),
                    "Inhalt ist reiner Text");
            return;
        }
        e.format(textFormat);
        textAngaben(t, textFormat, e);
    }

    // ------------------------------------------------------------- Endung

    private static void endungPruefen(Ergebnis e, Format f, String endung) {
        if (endung == null) {
            return;
        }
        if (endung.isEmpty()) {
            e.befund(Meldung.ENDUNG_FEHLT, f.kennung());
        } else if (!f.passtZuEndung(endung)) {
            if (Format.zurEndung(endung) == null) {
                e.befund(Meldung.ENDUNG_UNBEKANNT, endung, f.kennung());
            } else {
                e.befund(Meldung.ENDUNG_FALSCH, endung, f.kennung());
            }
        }
    }

    // ---------------------------------------------------------- Signaturen

    /** Binaere Signaturen der unterstuetzten Formate; null, wenn keine passt. */
    static Format signatur(byte[] k, byte[] fuss, long n, String endung) {
        if (beginnt(k, 0xFF, 0xD8, 0xFF)) {
            return Format.JFIF;
        }
        if (beginnt(k, 0x89, 'P', 'N', 'G', 0x0D, 0x0A, 0x1A, 0x0A)) {
            return Format.PNGF;
        }
        if (beginnt(k, "GIF87a") || beginnt(k, "GIF89a")) {
            return Format.GIFF;
        }
        if (beginnt(k, "BM") && bmpKopf(k)) {
            return Format.BMPF;
        }
        if (beginnt(k, 'I', 'I', 0x2A, 0x00) || beginnt(k, 'M', 'M', 0x00, 0x2A)) {
            return Format.TIFF;
        }
        if (k.length >= 3 && k[0] == 'P' && k[1] >= '1' && k[1] <= '6' && leerzeichen(k[2])) {
            return netpbm(k[1], endung);
        }
        if (beginnt(k, 0x59, 0xA6, 0x6A, 0x95)) {
            return Format.RASF;
        }
        if (tgaFuss(fuss)) {
            return Format.TGAF;
        }
        if (beginnt(k, "RIFF") && k.length >= 12) {
            String typ = ascii(k, 8, 4);
            if (typ.equals("WAVE")) {
                return Format.WAVE;
            }
            if (typ.equals("AVI ")) {
                return Format.AVI;
            }
        }
        if (beginnt(k, ".snd")) {
            return Format.AUFF;
        }
        if (beginnt(k, "FORM") && k.length >= 12 && ascii(k, 8, 4).equals("AIFF")) {
            return Format.AIFF;
        }
        if (beginnt(k, "FORM") && k.length >= 12 && ascii(k, 8, 4).equals("AIFC")) {
            return Format.AIFC;
        }
        String iso = quicktime(k, n);
        if ("MOOV".equals(iso)) {
            return Format.MOOV;
        }
        if ("MP4".equals(iso)) {
            return Format.MP4;
        }
        if ("M4A".equals(iso)) {
            return Format.MP4A;
        }
        if (beginnt(k, "%PDF-")) {
            return Format.PDF;
        }
        // schwache Signaturen: nur mit passender Endung
        if (Format.TGAF.passtZuEndung(endung) && tgaKopf(k, n)) {
            return Format.TGAF;
        }
        if (Format.WBMP.passtZuEndung(endung) && wbmpKopf(k, n)) {
            return Format.WBMP;
        }
        return null;
    }

    /** Textformate mit Signatur in Textform (RTF, XML, GPX, HTML). */
    private static Format textSignatur(Quelle q, long n, String endung) throws IOException {
        TextAnalyse t = textAnalyse(q, n);
        if (!t.istText()) {
            return null;
        }
        String a = t.anfang();
        String s = ohneLeerraum(a);
        String klein = s.toLowerCase(Locale.ROOT);
        if (s.startsWith("{\\rtf")) {
            return Format.RTF;
        }
        if (s.startsWith("<?xml")) {
            return xmlFamilie(s);
        }
        if (klein.startsWith("<!doctype html") || klein.startsWith("<html")) {
            return Format.HTML;
        }
        Format nachEndung = Format.zurEndung(endung);
        if (nachEndung == Format.HTML && (klein.contains("<html") || klein.contains("<body"))) {
            return Format.HTML;
        }
        // XML ohne Deklaration ist eine schwache Signatur: nicht bei Text-Endung (.txt, .csv)
        boolean textEndung = nachEndung != null && nachEndung.familie() == Format.Familie.TEXT;
        if (!textEndung && s.length() > 1 && s.charAt(0) == '<' && Character.isLetter(s.charAt(1))
                && wurzel(s) != null && s.indexOf('>') > 0) {
            return xmlFamilie(s);
        }
        return null;
    }

    /** XML, GPX oder HTML (XHTML) nach dem Wurzelelement. */
    static Format xmlFamilie(String s) {
        String w = wurzel(s);
        if (w == null) {
            return Format.XML;
        }
        int p = w.indexOf(':');
        String lokal = (p >= 0 ? w.substring(p + 1) : w).toLowerCase(Locale.ROOT);
        if (lokal.equals("gpx")) {
            return Format.GPX;
        }
        if (lokal.equals("html")) {
            return Format.HTML;
        }
        return Format.XML;
    }

    /** Name des Wurzelelements nach Prolog, Kommentaren und DOCTYPE; null wenn nicht gefunden. */
    static String wurzel(String s) {
        int i = 0;
        int n = s.length();
        while (i < n) {
            while (i < n && Character.isWhitespace(s.charAt(i))) {
                i++;
            }
            if (i >= n || s.charAt(i) != '<') {
                return null;
            }
            if (s.startsWith("<?", i)) {
                int e = s.indexOf("?>", i);
                if (e < 0) {
                    return null;
                }
                i = e + 2;
            } else if (s.startsWith("<!--", i)) {
                int e = s.indexOf("-->", i);
                if (e < 0) {
                    return null;
                }
                i = e + 3;
            } else if (s.startsWith("<!", i)) {
                int tiefe = 0;
                int j = i + 2;
                for (; j < n; j++) {
                    char c = s.charAt(j);
                    if (c == '[') {
                        tiefe++;
                    } else if (c == ']') {
                        tiefe--;
                    } else if (c == '>' && tiefe <= 0) {
                        break;
                    }
                }
                i = j + 1;
            } else {
                int j = i + 1;
                while (j < n && !Character.isWhitespace(s.charAt(j)) && s.charAt(j) != '>'
                        && s.charAt(j) != '/') {
                    j++;
                }
                return j > i + 1 ? s.substring(i + 1, j) : null;
            }
        }
        return null;
    }

    /** Netpbm: P1/P4 Bitmap, P2/P5 Graustufen, P3/P6 Farbe; mit Endung .pnm immer PNMF. */
    private static Format netpbm(byte typ, String endung) {
        if ("pnm".equals(endung)) {
            return Format.PNMF;
        }
        switch (typ) {
            case '1':
            case '4':
                return Format.PBMF;
            case '2':
            case '5':
                return Format.PGMF;
            default:
                return Format.PPMF;
        }
    }

    /** BMP: Kopflaenge im Infoblock ist eine der bekannten Groessen. */
    private static boolean bmpKopf(byte[] k) {
        if (k.length < 18) {
            return false;
        }
        long kopf = le32(k, 14);
        return kopf == 12 || kopf == 16 || kopf == 40 || kopf == 52 || kopf == 56
                || kopf == 64 || kopf == 108 || kopf == 124;
    }

    /** TGA 2.0: Fusszeile "TRUEVISION-XFILE." mit Nullbyte am Ende. */
    private static boolean tgaFuss(byte[] fuss) {
        if (fuss.length < 18) {
            return false;
        }
        String s = ascii(fuss, fuss.length - 18, 18);
        return s.equals("TRUEVISION-XFILE.\0");
    }

    /** TGA ohne Fusszeile: Plausibilitaet des 18-Byte-Kopfs. */
    private static boolean tgaKopf(byte[] k, long n) {
        if (k.length < 18) {
            return false;
        }
        int farbtabelle = k[1] & 0xFF;
        int typ = k[2] & 0xFF;
        int breite = le16(k, 12);
        int hoehe = le16(k, 14);
        int tiefe = k[16] & 0xFF;
        boolean typOk = typ == 1 || typ == 2 || typ == 3 || typ == 9 || typ == 10 || typ == 11;
        boolean tiefeOk = tiefe == 8 || tiefe == 15 || tiefe == 16 || tiefe == 24 || tiefe == 32;
        return farbtabelle <= 1 && typOk && tiefeOk && breite > 0 && hoehe > 0 && n > 18;
    }

    /** WBMP Typ 0: Typ 0, Kopf 0, Breite und Hoehe als Mehrbyte-Zahlen, Groesse passt. */
    private static boolean wbmpKopf(byte[] k, long n) {
        if (k.length < 4 || k[0] != 0 || k[1] != 0) {
            return false;
        }
        int[] pos = {2};
        long b = mehrbyte(k, pos);
        long h = mehrbyte(k, pos);
        if (b <= 0 || h <= 0) {
            return false;
        }
        return pos[0] + ((b + 7) / 8) * h == n;
    }

    private static long mehrbyte(byte[] k, int[] pos) {
        long w = 0;
        for (int i = 0; i < 4 && pos[0] < k.length; i++) {
            int c = k[pos[0]++] & 0xFF;
            w = (w << 7) | (c & 0x7F);
            if ((c & 0x80) == 0) {
                return w;
            }
        }
        return -1;
    }

    /**
     * QuickTime/ISO-BMFF: "MOOV" fuer QuickTime, "MP4" bzw. "M4A" (Marke M4A,
     * M4B, M4P) fuer MP4 (ab 3c unterstuetzt), sonst Name eines nicht
     * unterstuetzten Verwandten (3GP, HEIF ...), null wenn kein Atom-Kopf.
     */
    static String quicktime(byte[] k, long n) {
        if (k.length < 12) {
            return null;
        }
        long groesse = be32(k, 0);
        String typ = ascii(k, 4, 4);
        if (typ.equals("ftyp")) {
            String marke = ascii(k, 8, 4);
            if (marke.equals("qt  ")) {
                return "MOOV";
            }
            int ende = (int) Math.min(Math.min(groesse, k.length), 64);
            for (int i = 16; i + 4 <= ende; i += 4) {
                if (ascii(k, i, 4).equals("qt  ")) {
                    return "MOOV";
                }
            }
            if (marke.startsWith("hei") || marke.startsWith("mif") || marke.startsWith("msf")
                    || marke.startsWith("avi")) {
                return "HEIF/AVIF";
            }
            if (marke.startsWith("3g")) {
                return "3GP";
            }
            if (marke.equals("M4A ") || marke.equals("M4B ") || marke.equals("M4P ")) {
                return "M4A";
            }
            return "MP4";
        }
        boolean atom = typ.equals("moov") || typ.equals("mdat") || typ.equals("wide")
                || typ.equals("free") || typ.equals("skip") || typ.equals("pnot");
        if (atom && (groesse == 0 || groesse == 1 || groesse >= 8 && groesse <= n)) {
            return "MOOV";
        }
        return null;
    }

    /** Bekannte Formate, die ORDX nicht unterstuetzt; Name oder null. */
    static String fremdSignatur(byte[] k, long n, String endung) {
        String q = quicktime(k, n);
        if (q != null && !q.equals("MOOV") && !q.equals("MP4") && !q.equals("M4A")) {
            return q;
        }
        if (beginnt(k, "ID3")) {
            return "MP3";
        }
        if ("mp3".equals(endung) && k.length >= 2 && (k[0] & 0xFF) == 0xFF && (k[1] & 0xE0) == 0xE0) {
            return "MP3";
        }
        if (beginnt(k, "OggS")) {
            return "Ogg";
        }
        if (beginnt(k, "fLaC")) {
            return "FLAC";
        }
        if (beginnt(k, "MThd")) {
            return "MIDI";
        }
        if (beginnt(k, 'P', 'K', 3, 4) || beginnt(k, 'P', 'K', 5, 6)) {
            return "ZIP (auch Office/OpenDocument)";
        }
        if (beginnt(k, 0x1F, 0x8B)) {
            return "GZIP";
        }
        if (beginnt(k, "BZh")) {
            return "BZIP2";
        }
        if (beginnt(k, '7', 'z', 0xBC, 0xAF, 0x27, 0x1C)) {
            return "7-Zip";
        }
        if (beginnt(k, "Rar!")) {
            return "RAR";
        }
        if (beginnt(k, 0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1)) {
            return "OLE2 (Office 97-2003, FlashPix)";
        }
        if (beginnt(k, "8BPS")) {
            return "Photoshop (PSD)";
        }
        if (beginnt(k, 0x00, 0x00, 0x00, 0x0C, 'j', 'P', ' ', ' ') || beginnt(k, 0xFF, 0x4F, 0xFF, 0x51)) {
            return "JPEG 2000";
        }
        if (beginnt(k, 0x1A, 0x45, 0xDF, 0xA3)) {
            return "Matroska/WebM";
        }
        if (beginnt(k, 0x30, 0x26, 0xB2, 0x75, 0x8E, 0x66, 0xCF, 0x11)) {
            return "ASF/WMV";
        }
        if (beginnt(k, 0x00, 0x00, 0x01, 0xBA) || beginnt(k, 0x00, 0x00, 0x01, 0xB3)) {
            return "MPEG";
        }
        if (beginnt(k, "FLV")) {
            return "FLV";
        }
        if (beginnt(k, "%!PS")) {
            return "PostScript";
        }
        if (beginnt(k, 'I', 'I', 0x2B, 0x00) || beginnt(k, 'M', 'M', 0x00, 0x2B)) {
            return "BigTIFF";
        }
        if (k.length >= 132 && ascii(k, 128, 4).equals("DICM")) {
            return "DICOM";
        }
        if (k.length >= 7 && k[0] == 'P' && k[1] == '7' && leerzeichen(k[2])) {
            return "PAM (Netpbm)";
        }
        if (beginnt(k, "RIFF") && k.length >= 12) {
            String typ = ascii(k, 8, 4);
            return typ.equals("WEBP") ? "WebP" : "RIFF/" + typ.trim();
        }
        if (beginnt(k, "FORM") && k.length >= 12) {
            String typ = ascii(k, 8, 4);
            return "IFF/" + typ.trim();
        }
        if ("pcx".equals(endung) && k.length >= 4 && k[0] == 0x0A && (k[1] & 0xFF) <= 5
                && (k[2] & 0xFF) <= 1 && (k[3] == 1 || k[3] == 2 || k[3] == 4 || k[3] == 8)) {
            return "PCX";
        }
        return null;
    }

    // --------------------------------------------------------- Textangaben

    private static TextAnalyse textAnalyse(Quelle q, long n) throws IOException {
        int fenster = (int) Math.min(n, TextAnalyse.FENSTER);
        byte[] b = q.bytes(0, fenster);
        return TextAnalyse.pruefen(b, b.length, b.length >= n);
    }

    private static void textAngaben(Quelle q, long n, Format f, Ergebnis e) throws IOException {
        textAngaben(textAnalyse(q, n), f, e);
    }

    /** Zeichensatz, BOM und Zeilenende; Angabe im Dokument vor Bytemuster. */
    private static void textAngaben(TextAnalyse t, Format f, Ergebnis e) {
        String angabe = angegebenerZeichensatz(t, f);
        String zeichensatz = t.zeichensatz();
        if (angabe != null) {
            String kanonisch = kanonisch(angabe);
            if (kanonisch == null) {
                e.befund(Meldung.ZEICHENSATZ_UNBEKANNT, angabe);
                kanonisch = angabe;
            } else {
                widerspruch(t, kanonisch, e);
            }
            zeichensatz = kanonisch;
        } else if (f == Format.XML || f == Format.GPX) {
            // XML ohne Angabe: UTF-8 (oder UTF-16 nach BOM)
            zeichensatz = t.hatBom() ? t.bomZeichensatz() : "UTF-8";
            widerspruch(t, zeichensatz, e);
        }
        if (!t.vollstaendig()) {
            e.befund(Meldung.ZEICHENSATZ_TEILWEISE, t.geprueft());
        }
        e.wert("zeichensatz", zeichensatz);
        e.wert("bom", t.hatBom());
        e.wert("zeilenende", t.zeilenende());
    }

    /**
     * Zeichensatz laut Dokument: XML-Deklaration, HTML-meta, RTF-Codepage.
     * Bewusst if statt switch: Ein switch ueber ein Enum erzeugt eine
     * synthetische Klasse (Erkennung$1), die die OJVM nicht ablegen kann
     * (Installation Stufe 3a); SqlExport prueft das.
     */
    private static String angegebenerZeichensatz(TextAnalyse t, Format f) {
        String a = t.anfang();
        Matcher m;
        if (f == Format.XML || f == Format.GPX) {
            m = XML_ENCODING.matcher(a);
            return m.find() ? m.group(1) : null;
        }
        if (f == Format.HTML) {
            m = XML_ENCODING.matcher(a);
            if (m.find()) {
                return m.group(1);
            }
            m = HTML_CHARSET.matcher(a);
            return m.find() ? m.group(1) : null;
        }
        if (f == Format.RTF) {
            m = RTF_CODEPAGE.matcher(a);
            if (m.find()) {
                return "windows-" + m.group(1);
            }
            if (a.startsWith("{\\rtf1\\mac")) {
                return "x-MacRoman";
            }
            if (a.startsWith("{\\rtf1\\pca")) {
                return "IBM850";
            }
            if (a.startsWith("{\\rtf1\\pc")) {
                return "IBM437";
            }
            return "windows-1252";
        }
        return null;
    }

    /** Kanonischer Java-Name oder null, wenn Java den Zeichensatz nicht kennt. */
    static String kanonisch(String name) {
        try {
            return Charset.forName(name).name();
        } catch (RuntimeException e) {
            return null;
        }
    }

    /** Prueft eine Zeichensatz-Angabe gegen das Bytemuster. */
    private static void widerspruch(TextAnalyse t, String angabe, Ergebnis e) {
        if (t.hatBom() && !t.bomZeichensatz().equalsIgnoreCase(angabe)) {
            e.befund(Meldung.ZEICHENSATZ_WIDERSPRUCH, angabe, "BOM " + t.bomZeichensatz());
            return;
        }
        if (t.hatBom()) {
            return;
        }
        boolean utf8Angabe = angabe.equalsIgnoreCase("UTF-8");
        boolean einByte = angabe.equalsIgnoreCase("ISO-8859-1") || angabe.equalsIgnoreCase("US-ASCII")
                || angabe.toLowerCase(Locale.ROOT).startsWith("windows-");
        if (utf8Angabe && !t.utf8Gueltig()) {
            e.befund(Meldung.ZEICHENSATZ_WIDERSPRUCH, angabe, "kein gueltiges UTF-8");
        } else if (einByte && t.utf8Gueltig() && t.mehrbyte() > 0) {
            e.befund(Meldung.ZEICHENSATZ_WIDERSPRUCH, angabe, "Inhalt ist gueltiges UTF-8");
        } else if (angabe.equalsIgnoreCase("ISO-8859-1") && t.c1() > 0) {
            e.befund(Meldung.STEUERZEICHEN_C1);
        }
    }

    // ------------------------------------------------------------ Helfer

    /** Erste Byte sehen nach Text aus (fuer Signaturen in Textform)? */
    private static boolean kopfIstTextartig(byte[] k) {
        TextAnalyse t = TextAnalyse.pruefen(k, k.length, false);
        return t.istText();
    }

    private static String ohneLeerraum(String s) {
        int i = 0;
        while (i < s.length() && Character.isWhitespace(s.charAt(i))) {
            i++;
        }
        return s.substring(i);
    }

    private static boolean leerzeichen(byte b) {
        return b == ' ' || b == '\t' || b == '\n' || b == '\r';
    }

    static boolean beginnt(byte[] k, String s) {
        if (k.length < s.length()) {
            return false;
        }
        for (int i = 0; i < s.length(); i++) {
            if (k[i] != (byte) s.charAt(i)) {
                return false;
            }
        }
        return true;
    }

    static boolean beginnt(byte[] k, int... werte) {
        if (k.length < werte.length) {
            return false;
        }
        for (int i = 0; i < werte.length; i++) {
            if ((k[i] & 0xFF) != (werte[i] & 0xFF)) {
                return false;
            }
        }
        return true;
    }

    static String ascii(byte[] k, int von, int n) {
        if (von + n > k.length) {
            return "";
        }
        return new String(k, von, n, StandardCharsets.ISO_8859_1);
    }

    static long le32(byte[] k, int p) {
        return (k[p] & 0xFFL) | (k[p + 1] & 0xFFL) << 8 | (k[p + 2] & 0xFFL) << 16 | (k[p + 3] & 0xFFL) << 24;
    }

    static long be32(byte[] k, int p) {
        return (k[p] & 0xFFL) << 24 | (k[p + 1] & 0xFFL) << 16 | (k[p + 2] & 0xFFL) << 8 | (k[p + 3] & 0xFFL);
    }

    static int le16(byte[] k, int p) {
        return (k[p] & 0xFF) | (k[p + 1] & 0xFF) << 8;
    }
}
