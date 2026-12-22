package com.dan.ordx.text;

import java.nio.charset.Charset;
import java.nio.charset.StandardCharsets;

/**
 * Zeichensaetze beim Herausziehen von Text (ab 0.7.1). Faellt auf windows-1252
 * zurueck, wenn es einen Zeichensatz in der Java-Umgebung nicht gibt (in der
 * OJVM fehlen einige); ein falsches Zeichen ist besser als gar kein Text.
 */
final class Textkodierung {

    static final Charset WINDOWS_1252 = gibtEs("windows-1252") ? Charset.forName("windows-1252")
            : StandardCharsets.ISO_8859_1;

    private Textkodierung() {
    }

    private static boolean gibtEs(String name) {
        try {
            return Charset.isSupported(name);
        } catch (IllegalArgumentException e) {
            return false;
        }
    }

    /**
     * Zeichensatz nach dem Namen aus der Erkennung. ISO-8859-1 und US-ASCII
     * lesen wir als windows-1252: dieselben Zeichen, dazu 0x80 bis 0x9F, die
     * Texte mit dieser Angabe oft trotzdem enthalten (ORDX-0504).
     */
    static Charset aus(Object name) {
        if (name == null || !gibtEs(name.toString())) {
            return WINDOWS_1252;
        }
        Charset c = Charset.forName(name.toString());
        return c.equals(StandardCharsets.ISO_8859_1) || c.equals(StandardCharsets.US_ASCII) ? WINDOWS_1252 : c;
    }

    /** Zu einer Codepage (RTF ansicpg, cpg). */
    static Charset codepage(int nr) {
        if (nr == 65001) {
            return StandardCharsets.UTF_8;
        }
        if (nr == 10000) {
            return aus("x-MacRoman");
        }
        String[] namen = {"windows-" + nr, "Cp" + nr, "IBM" + nr, "MS" + nr};
        for (String n : namen) {
            if (gibtEs(n)) {
                return Charset.forName(n);
            }
        }
        return WINDOWS_1252;
    }

    /** Zu einer Zeichentabelle (RTF fcharset); null fuer Symbolschriften. */
    static Charset fcharset(int nr, Charset vorgabe) {
        switch (nr) {
            case 0:
            case 1:
                return vorgabe;
            case 2:
                return null;
            case 77:
                return codepage(10000);
            case 128:
                return codepage(932);
            case 129:
                return codepage(949);
            case 134:
                return codepage(936);
            case 136:
                return codepage(950);
            case 161:
                return codepage(1253);
            case 162:
                return codepage(1254);
            case 163:
                return codepage(1258);
            case 177:
                return codepage(1255);
            case 178:
                return codepage(1256);
            case 186:
                return codepage(1257);
            case 204:
                return codepage(1251);
            case 222:
                return codepage(874);
            case 238:
                return codepage(1250);
            default:
                return vorgabe;
        }
    }
}
