package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Optionen;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.nio.charset.Charset;

/**
 * Einstieg des Dokumentlesers (Stufe 3c). Zeichensatz, BOM und Zeilenende
 * bestimmt schon die Erkennung (Stufe 3a). Hier: PDF (Seiten, Version,
 * Fassungen, Infoverzeichnis, XMP, Verschluesselung), XML/GPX
 * (Wohlgeformtheit), und fuer alle die Sprache aus Angaben im Dokument.
 *
 * Ergebnis: sprache (nur mit Angabe), seiten (PDF: gezaehlt, sonst 0).
 */
public final class DokumentLeser {

    /** So viel Text am Anfang wird nach Sprachangaben durchsucht. */
    private static final int FENSTER = 256 * 1024;

    private DokumentLeser() {
    }

    public static void lesen(Quelle q, Ergebnis e, Optionen o) throws IOException {
        Format f = e.format();
        if (f == Format.PDF) {
            PdfLeser.lesen(q, e);
            return;
        }
        if (e.beobachtet()) {
            textbloecke(q, e);
        }
        String text = anfang(q, e);
        String sprache = null;
        if (f == Format.HTML) {
            sprache = Sprache.html(text);
        } else if (f == Format.XML || f == Format.GPX) {
            sprache = Sprache.xml(text);
        } else if (f == Format.RTF) {
            sprache = Sprache.rtf(text);
        }
        e.wert("sprache", sprache);
        e.wert("seiten", 0);
        if (f == Format.XML || f == Format.GPX) {
            XmlPruefung.pruefen(q, e);
        }
    }

    /**
     * Fuer den Beobachter (ab 0.4.1): Byte-Reihenfolge-Marke und Text mit
     * Zeichensatz, Zeilenende und Zahl der Zeilen.
     */
    private static void textbloecke(Quelle q, Ergebnis e) throws IOException {
        long n = q.laenge();
        byte[] b = q.bytes(0, (int) Math.min(4, n));
        int bom = 0;
        String art = null;
        if (b.length >= 4 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE && b[2] == 0 && b[3] == 0
                || b.length >= 4 && b[0] == 0 && b[1] == 0 && (b[2] & 0xFF) == 0xFE && (b[3] & 0xFF) == 0xFF) {
            bom = 4;
            art = "UTF-32";
        } else if (b.length >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            bom = 3;
            art = "UTF-8";
        } else if (b.length >= 2 && ((b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF
                || (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE)) {
            bom = 2;
            art = (b[0] & 0xFF) == 0xFE ? "UTF-16BE" : "UTF-16LE";
        }
        if (bom > 0) {
            e.block(0, "BOM", 0, bom, 0, "Byte-Reihenfolge-Marke " + art);
        }
        long zeilen = 0;
        int breite = art != null && art.startsWith("UTF-16") ? 2 : art != null && art.startsWith("UTF-32") ? 4 : 1;
        boolean gross = art != null && (art.endsWith("BE") || art.equals("UTF-32") && bom == 4 && b[0] == 0);
        for (long p = bom; p < n; p += 1 << 16) {
            byte[] t = q.bytes(p, (int) Math.min(1 << 16, n - p));
            for (int i = 0; i < t.length; i += breite) {
                int stelle = breite == 1 ? i : gross ? i + breite - 1 : i;
                if (stelle < t.length && t[stelle] == '\n') {
                    zeilen++;
                }
            }
        }
        Object zs = e.wert("zeichensatz");
        Object ze = e.wert("zeilenende");
        e.block(0, "Text", bom, n - bom, 0, (zs == null ? "Text" : zs.toString()) + ", " + (zeilen + 1) + " Zeilen"
                + (ze == null ? "" : ", Zeilenende " + ze));
    }

    /** Der Anfang als Text im erkannten Zeichensatz (ohne BOM). */
    private static String anfang(Quelle q, Ergebnis e) throws IOException {
        byte[] b = q.bytes(0, (int) Math.min(FENSTER, q.laenge()));
        Object zs = e.wert("zeichensatz");
        Charset cs;
        try {
            cs = Charset.forName(zs == null ? "ISO-8859-1" : zs.toString());
        } catch (RuntimeException x) {
            cs = Charset.forName("ISO-8859-1");
        }
        String t = new String(b, cs);
        return t.length() > 0 && t.charAt(0) == '\ufeff' ? t.substring(1) : t;
    }
}
