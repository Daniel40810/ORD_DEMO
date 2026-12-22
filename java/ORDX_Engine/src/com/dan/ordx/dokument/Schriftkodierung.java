package com.dan.ordx.dokument;

import java.nio.charset.StandardCharsets;
import java.util.regex.Matcher;
import java.util.regex.Pattern;

/**
 * Die Kodierung, die eine eingebettete Schrift selbst mitbringt (ab 0.7.1):
 * Glyphennamen je Zeichencode aus Type 1 (/FontFile, Klartextteil) und aus CFF
 * (/FontFile3 mit Type1C). PDF-Dateien von LaTeX verlassen sich darauf, wenn
 * sie weder /ToUnicode noch /Encoding schreiben.
 */
final class Schriftkodierung {

    private static final Pattern TYPE1 = Pattern.compile("dup\\s+(\\d{1,3})\\s*/([^\\s/]+)\\s+put");

    /** Die 391 festen Namen von CFF (Adobe Technical Note 5176, Anhang A). */
    private static final String[] FEST = (
        ".notdef space exclam quotedbl numbersign dollar percent ampersand quoteright parenleft "
        + "parenright asterisk plus comma hyphen period slash zero one two three four five six seven eight "
        + "nine colon semicolon less equal greater question at A B C D E F G H I J K L M N O P Q R S T U V "
        + "W X Y Z bracketleft backslash bracketright asciicircum underscore quoteleft a b c d e f g h i j "
        + "k l m n o p q r s t u v w x y z braceleft bar braceright asciitilde exclamdown cent sterling "
        + "fraction yen florin section currency quotesingle quotedblleft guillemotleft guilsinglleft "
        + "guilsinglright fi fl endash dagger daggerdbl periodcentered paragraph bullet quotesinglbase "
        + "quotedblbase quotedblright guillemotright ellipsis perthousand questiondown grave acute "
        + "circumflex tilde macron breve dotaccent dieresis ring cedilla hungarumlaut ogonek caron emdash "
        + "AE ordfeminine Lslash Oslash OE ordmasculine ae dotlessi lslash oslash oe germandbls "
        + "onesuperior logicalnot mu trademark Eth onehalf plusminus Thorn onequarter divide brokenbar "
        + "degree thorn threequarters twosuperior registered minus eth multiply threesuperior copyright "
        + "Aacute Acircumflex Adieresis Agrave Aring Atilde Ccedilla Eacute Ecircumflex Edieresis Egrave "
        + "Iacute Icircumflex Idieresis Igrave Ntilde Oacute Ocircumflex Odieresis Ograve Otilde Scaron "
        + "Uacute Ucircumflex Udieresis Ugrave Yacute Ydieresis Zcaron aacute acircumflex adieresis agrave "
        + "aring atilde ccedilla eacute ecircumflex edieresis egrave iacute icircumflex idieresis igrave "
        + "ntilde oacute ocircumflex odieresis ograve otilde scaron uacute ucircumflex udieresis ugrave "
        + "yacute ydieresis zcaron exclamsmall Hungarumlautsmall dollaroldstyle dollarsuperior "
        + "ampersandsmall Acutesmall parenleftsuperior parenrightsuperior twodotenleader onedotenleader "
        + "zerooldstyle oneoldstyle twooldstyle threeoldstyle fouroldstyle fiveoldstyle sixoldstyle "
        + "sevenoldstyle eightoldstyle nineoldstyle commasuperior threequartersemdash periodsuperior "
        + "questionsmall asuperior bsuperior centsuperior dsuperior esuperior isuperior lsuperior "
        + "msuperior nsuperior osuperior rsuperior ssuperior tsuperior ff ffi ffl parenleftinferior "
        + "parenrightinferior Circumflexsmall hyphensuperior Gravesmall Asmall Bsmall Csmall Dsmall Esmall "
        + "Fsmall Gsmall Hsmall Ismall Jsmall Ksmall Lsmall Msmall Nsmall Osmall Psmall Qsmall Rsmall "
        + "Ssmall Tsmall Usmall Vsmall Wsmall Xsmall Ysmall Zsmall colonmonetary onefitted rupiah "
        + "Tildesmall exclamdownsmall centoldstyle Lslashsmall Scaronsmall Zcaronsmall Dieresissmall "
        + "Brevesmall Caronsmall Dotaccentsmall Macronsmall figuredash hypheninferior Ogoneksmall "
        + "Ringsmall Cedillasmall questiondownsmall oneeighth threeeighths fiveeighths seveneighths "
        + "onethird twothirds zerosuperior foursuperior fivesuperior sixsuperior sevensuperior "
        + "eightsuperior ninesuperior zeroinferior oneinferior twoinferior threeinferior fourinferior "
        + "fiveinferior sixinferior seveninferior eightinferior nineinferior centinferior dollarinferior "
        + "periodinferior commainferior Agravesmall Aacutesmall Acircumflexsmall Atildesmall "
        + "Adieresissmall Aringsmall AEsmall Ccedillasmall Egravesmall Eacutesmall Ecircumflexsmall "
        + "Edieresissmall Igravesmall Iacutesmall Icircumflexsmall Idieresissmall Ethsmall Ntildesmall "
        + "Ogravesmall Oacutesmall Ocircumflexsmall Otildesmall Odieresissmall OEsmall Oslashsmall "
        + "Ugravesmall Uacutesmall Ucircumflexsmall Udieresissmall Yacutesmall Thornsmall Ydieresissmall "
        + "001.000 001.001 001.002 001.003 Black Bold Book Light Medium Regular Roman Semibold ").trim().split(" ");

    private final byte[] b;
    private final int basis;

    private Schriftkodierung(byte[] b, int basis) {
        this.b = b;
        this.basis = basis;
    }

    /** 256 Namen aus einem Type-1-Programm; null, wenn es die Standardkodierung nennt oder keine da ist. */
    static String[] type1(byte[] b) {
        String t = new String(b, 0, Math.min(b.length, 1 << 18), StandardCharsets.ISO_8859_1);
        int krypto = t.indexOf("eexec");
        if (krypto > 0) {
            t = t.substring(0, krypto);
        }
        int i = t.indexOf("/Encoding");
        if (i < 0) {
            return null;
        }
        String[] namen = new String[256];
        int zahl = 0;
        Matcher m = TYPE1.matcher(t.substring(i));
        while (m.find()) {
            int code = Integer.parseInt(m.group(1));
            if (code < 256) {
                namen[code] = m.group(2);
                zahl++;
            }
        }
        return zahl == 0 ? null : namen;
    }

    /** 256 Namen aus einem CFF-Programm; null bei der Standardkodierung, bei CID-Schriften und kaputten Daten. */
    static String[] cff(byte[] b) {
        if (b.length < 4) {
            return null;
        }
        try {
            return new Schriftkodierung(b, 0).lesen();
        } catch (ArrayIndexOutOfBoundsException e) {
            return null;
        }
    }

    private int u8(int p) {
        return b[basis + p] & 0xFF;
    }

    private int u16(int p) {
        return u8(p) << 8 | u8(p + 1);
    }

    private int zahl(int p, int byteZahl) {
        int v = 0;
        for (int i = 0; i < byteZahl; i++) {
            v = v << 8 | u8(p + i);
        }
        return v;
    }

    /** Lage der Eintraege eines INDEX: count + 1 Stellen; die letzte ist das Ende. */
    private int[] index(int p) {
        int n = u16(p);
        if (n == 0) {
            return new int[] {p + 2};
        }
        int gr = u8(p + 2);
        int daten = p + 3 + (n + 1) * gr - 1;
        int[] l = new int[n + 1];
        for (int i = 0; i <= n; i++) {
            l[i] = daten + zahl(p + 3 + i * gr, gr);
        }
        return l;
    }

    private String[] lesen() {
        int[] namen = index(u8(2));
        int[] dicts = index(namen[namen.length - 1]);
        int[] texte = index(dicts[dicts.length - 1]);
        if (dicts.length < 2) {
            return null;
        }
        int charset = 0;
        int kodierung = 0;
        int zeichen = 0;
        int wert = 0;
        int p = dicts[0];
        while (p < dicts[1]) {
            int c = u8(p);
            if (c == 28) {
                wert = (short) u16(p + 1);
                p += 3;
            } else if (c == 29) {
                wert = zahl(p + 1, 4);
                p += 5;
            } else if (c == 30) {
                p++;
                while ((u8(p) & 0x0F) != 0x0F && u8(p) >> 4 != 0x0F) {
                    p++;
                }
                p++;
            } else if (c >= 32 && c <= 246) {
                wert = c - 139;
                p++;
            } else if (c >= 247 && c <= 250) {
                wert = (c - 247) * 256 + u8(p + 1) + 108;
                p += 2;
            } else if (c >= 251 && c <= 254) {
                wert = -(c - 251) * 256 - u8(p + 1) - 108;
                p += 2;
            } else if (c == 12) {
                if (u8(p + 1) == 30) {
                    return null;                     // CID-Schrift: Codes sind keine Zeichen
                }
                p += 2;
            } else {
                if (c == 15) {
                    charset = wert;
                } else if (c == 16) {
                    kodierung = wert;
                } else if (c == 17) {
                    zeichen = wert;
                }
                p++;
            }
        }
        if (kodierung <= 1 || zeichen == 0) {
            return null;
        }
        int glyphen = u16(zeichen);
        int[] sid = charset(charset, glyphen);
        String[] aus = new String[256];
        int format = u8(kodierung);
        int n = u8(kodierung + 1);
        p = kodierung + 2;
        int gid = 1;
        if ((format & 0x7F) == 0) {
            for (int i = 0; i < n; i++) {
                setzen(aus, u8(p++), gid++, sid, texte);
            }
        } else {
            for (int i = 0; i < n; i++) {
                int erster = u8(p++);
                int rest = u8(p++);
                for (int k = 0; k <= rest; k++) {
                    setzen(aus, erster + k, gid++, sid, texte);
                }
            }
        }
        if ((format & 0x80) != 0) {
            int m = u8(p++);
            for (int i = 0; i < m; i++) {
                aus[u8(p)] = name(u16(p + 1), texte);
                p += 3;
            }
        }
        return aus;
    }

    /** Namensnummer (SID) je Glyphe. */
    private int[] charset(int p, int glyphen) {
        int[] sid = new int[glyphen];
        if (p <= 2) {
            for (int i = 0; i < glyphen; i++) {
                sid[i] = p == 0 ? i : 0;             // 0 = ISOAdobe; die Expertensaetze (1, 2) haben kaum Text
            }
            return sid;
        }
        int format = u8(p++);
        int i = 1;
        while (i < glyphen) {
            int s = u16(p);
            p += 2;
            int rest = 0;
            if (format == 1) {
                rest = u8(p++);
            } else if (format == 2) {
                rest = u16(p);
                p += 2;
            }
            for (int k = 0; k <= rest && i < glyphen; k++) {
                sid[i++] = s + k;
            }
        }
        return sid;
    }

    private void setzen(String[] aus, int code, int gid, int[] sid, int[] texte) {
        if (code < 256 && gid < sid.length) {
            aus[code] = name(sid[gid], texte);
        }
    }

    private String name(int sid, int[] texte) {
        if (sid <= 0) {
            return null;
        }
        if (sid < FEST.length) {
            return FEST[sid];
        }
        int i = sid - FEST.length;
        return i + 1 < texte.length ? new String(b, basis + texte[i], texte[i + 1] - texte[i],
                                                 StandardCharsets.ISO_8859_1) : null;
    }
}
