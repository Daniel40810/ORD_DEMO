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
