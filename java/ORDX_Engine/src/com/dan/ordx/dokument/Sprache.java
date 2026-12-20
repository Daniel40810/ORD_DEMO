package com.dan.ordx.dokument;

import java.util.Locale;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Sprache eines Dokuments aus Angaben im Dokument (Stufe 3c, Entscheidung 9):
 * HTML lang/xml:lang am html-Element oder Content-Language im meta-Element,
 * XML xml:lang (erstes Vorkommen, "x-default" zaehlt nicht), RTF \deflang
 * oder \lang (Windows-Sprachkennung), PDF /Lang oder dc:language im XMP.
 * Ergebnis ist die Hauptsprache nach ISO 639 in Kleinbuchstaben ("de").
 * Ohne Angabe gibt es keine Sprache; die Erkennung am Text kommt mit dem
 * Volltext in Stufe 7.
 */
final class Sprache {

    private static final Pattern HTML_TAG = Pattern.compile("<html\\b([^>]*)>", Pattern.CASE_INSENSITIVE);
    private static final Pattern LANG_ATTR = Pattern.compile(
            "(?:^|\\s)(?:xml:)?lang\\s*=\\s*[\"']?([A-Za-z]{1,8}(?:-[A-Za-z0-9]{1,8})*)", Pattern.CASE_INSENSITIVE);
    private static final Pattern META = Pattern.compile("<meta\\b([^>]*)>", Pattern.CASE_INSENSITIVE);
    private static final Pattern META_CL = Pattern.compile("http-equiv\\s*=\\s*[\"']?content-language",
            Pattern.CASE_INSENSITIVE);
    private static final Pattern META_INHALT = Pattern.compile(
            "content\\s*=\\s*[\"']?([A-Za-z]{1,8}(?:-[A-Za-z0-9]{1,8})*)", Pattern.CASE_INSENSITIVE);
    private static final Pattern XML_LANG = Pattern.compile(
            "xml:lang\\s*=\\s*[\"']([A-Za-z]{1,8}(?:-[A-Za-z0-9]{1,8})*)[\"']");
    private static final Pattern RTF_LANG = Pattern.compile("\\\\(deflang|lang)(\\d+)");

    /** Windows-Hauptsprachkennung (LCID & 0x3FF) -> ISO 639-1. */
    private static final int[] LCID = {0x01, 0x02, 0x03, 0x04, 0x05, 0x06, 0x07, 0x08, 0x09, 0x0A, 0x0B, 0x0C,
        0x0D, 0x0E, 0x0F, 0x10, 0x11, 0x12, 0x13, 0x14, 0x15, 0x16, 0x18, 0x19, 0x1A, 0x1B, 0x1D, 0x1F, 0x22,
        0x24, 0x25, 0x26, 0x27, 0x62};
    private static final String[] ISO = {"ar", "bg", "ca", "zh", "cs", "da", "de", "el", "en", "es", "fi", "fr",
        "he", "hu", "is", "it", "ja", "ko", "nl", "no", "pl", "pt", "ro", "ru", "hr", "sk", "sv", "tr", "uk",
        "sl", "et", "lv", "lt", "fy"};

    private Sprache() {
    }

    /** Hauptsprache einer Sprachangabe ("de-DE" -> "de"); null fuer "x-default", "und", "i-..." u. a. */
    static String normieren(String tag) {
        if (tag == null) {
            return null;
        }
        String t = tag.trim().toLowerCase(Locale.ROOT);
        int p = t.indexOf('-');
        if (p < 0) {
            p = t.indexOf('_');
        }
        String haupt = p >= 0 ? t.substring(0, p) : t;
        if (!haupt.matches("[a-z]{2,3}") || haupt.equals("und") || haupt.equals("mul") || haupt.equals("zxx")) {
            return null;
        }
        return haupt;
    }

    static String html(String text) {
        Matcher h = HTML_TAG.matcher(text);
        if (h.find()) {
            Matcher a = LANG_ATTR.matcher(h.group(1));
            while (a.find()) {
                String s = normieren(a.group(1));
                if (s != null) {
                    return s;
                }
            }
        }
        Matcher m = META.matcher(text);
        while (m.find()) {
            String attr = m.group(1);
            if (META_CL.matcher(attr).find()) {
                Matcher c = META_INHALT.matcher(attr);
                if (c.find()) {
                    return normieren(c.group(1));
                }
            }
        }
        return null;
    }

    static String xml(String text) {
        Matcher m = XML_LANG.matcher(text);
        while (m.find()) {
            String s = normieren(m.group(1));
            if (s != null) {
                return s;
            }
        }
        return null;
    }

    static String rtf(String text) {
        Matcher m = RTF_LANG.matcher(text);
        String lang = null;
        while (m.find()) {
            String s = lcid(Integer.parseInt(m.group(2)));
            if (s == null) {
                continue;
            }
            if (m.group(1).equals("deflang")) {
                return s;
            }
            if (lang == null) {
                lang = s;
            }
        }
        return lang;
    }

    /** Windows-Sprachkennung -> ISO 639-1; null fuer 1024 (keine Sprache) und unbekannte. */
    static String lcid(int id) {
        if (id == 1024 || id <= 0) {
            return null;
        }
        int haupt = id & 0x3FF;
        for (int i = 0; i < LCID.length; i++) {
            if (LCID[i] == haupt) {
                return ISO[i];
            }
        }
        return null;
    }
}
