package com.dan.ordx.dokument;

import java.util.HashMap;
import java.util.Locale;
import java.util.Map;

/**
 * Feste Daten fuer den Text einer PDF-Datei (ab 0.7.1): die Kodierungen aus
 * ISO 32000-1, Anhang D, gleich als Unicode, die Unicode-Werte der
 * Glyphennamen fuer /Differences (Auszug aus der Adobe Glyph List) und die
 * Breiten der Standard-14-Schriften fuer ASCII (Adobe AFM), an denen PdfText
 * Wortluecken erkennt. Dieselben Quellen wie im PDF-Renderer von ORD_Studio.
 */
final class Glyphnamen {

    /** Codes 0x20 bis 0xFF; \0 = nicht belegt. */
    static final String STANDARD =
        " !\"#$%&\u2019()*+,-./"
        + "0123456789:;<=>?"
        + "@ABCDEFGHIJKLMNO"
        + "PQRSTUVWXYZ[\\]^_"
        + "\u2018abcdefghijklmno"
        + "pqrstuvwxyz{|}\u007e\0"
        + "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0"
        + "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0"
        + "\0\u00a1\u00a2\u00a3\u2044\u00a5\u0192\u00a7\u00a4'\u201c\u00ab\u2039\u203a\ufb01\ufb02"
        + "\0\u2013\u2020\u2021\u00b7\0\u00b6\u2022\u201a\u201e\u201d\u00bb\u2026\u2030\0\u00bf"
        + "\0`\u00b4\u02c6\u02dc\u00af\u02d8\u02d9\u00a8\0\u02da\u00b8\0\u02dd\u02db\u02c7"
        + "\u2014\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0"
        + "\0\u00c6\0\u00aa\0\0\0\0\u0141\u00d8\u0152\u00ba\0\0\0\0"
        + "\0\u00e6\0\0\0\u0131\0\0\u0142\u00f8\u0153\u00df\0\0\0\0";

    static final String WINANSI =
        " !\"#$%&'()*+,-./"
        + "0123456789:;<=>?"
        + "@ABCDEFGHIJKLMNO"
        + "PQRSTUVWXYZ[\\]^_"
        + "`abcdefghijklmno"
        + "pqrstuvwxyz{|}\u007e\u2022"
        + "\u20ac\u2022\u201a\u0192\u201e\u2026\u2020\u2021\u02c6\u2030\u0160\u2039\u0152\u2022\u017d\u2022"
        + "\u2022\u2018\u2019\u201c\u201d\u2022\u2013\u2014\u02dc\u2122\u0161\u203a\u0153\u2022\u017e\u0178"
        + " \u00a1\u00a2\u00a3\u00a4\u00a5\u00a6\u00a7\u00a8\u00a9\u00aa\u00ab\u00ac-\u00ae\u00af"
        + "\u00b0\u00b1\u00b2\u00b3\u00b4\u00b5\u00b6\u00b7\u00b8\u00b9\u00ba\u00bb\u00bc\u00bd\u00be\u00bf"
        + "\u00c0\u00c1\u00c2\u00c3\u00c4\u00c5\u00c6\u00c7\u00c8\u00c9\u00ca\u00cb\u00cc\u00cd\u00ce\u00cf"
        + "\u00d0\u00d1\u00d2\u00d3\u00d4\u00d5\u00d6\u00d7\u00d8\u00d9\u00da\u00db\u00dc\u00dd\u00de\u00df"
        + "\u00e0\u00e1\u00e2\u00e3\u00e4\u00e5\u00e6\u00e7\u00e8\u00e9\u00ea\u00eb\u00ec\u00ed\u00ee\u00ef"
        + "\u00f0\u00f1\u00f2\u00f3\u00f4\u00f5\u00f6\u00f7\u00f8\u00f9\u00fa\u00fb\u00fc\u00fd\u00fe\u00ff";

    static final String MACROMAN =
        " !\"#$%&'()*+,-./"
        + "0123456789:;<=>?"
        + "@ABCDEFGHIJKLMNO"
        + "PQRSTUVWXYZ[\\]^_"
        + "`abcdefghijklmno"
        + "pqrstuvwxyz{|}\u007e\0"
        + "\u00c4\u00c5\u00c7\u00c9\u00d1\u00d6\u00dc\u00e1\u00e0\u00e2\u00e4\u00e3\u00e5\u00e7\u00e9\u00e8"
        + "\u00ea\u00eb\u00ed\u00ec\u00ee\u00ef\u00f1\u00f3\u00f2\u00f4\u00f6\u00f5\u00fa\u00f9\u00fb\u00fc"
        + "\u2020\u00b0\u00a2\u00a3\u00a7\u2022\u00b6\u00df\u00ae\u00a9\u2122\u00b4\u00a8\0\u00c6\u00d8"
        + "\0\u00b1\0\0\u00a5\u00b5\0\0\0\0\0\u00aa\u00ba\0\u00e6\u00f8"
        + "\u00bf\u00a1\u00ac\0\u0192\0\0\u00ab\u00bb\u2026 \u00c0\u00c3\u00d5\u0152\u0153"
        + "\u2013\u2014\u201c\u201d\u2018\u2019\u00f7\0\u00ff\u0178\u2044\u00a4\u2039\u203a\ufb01\ufb02"
        + "\u2021\u00b7\u201a\u201e\u2030\u00c2\u00ca\u00c1\u00cb\u00c8\u00cd\u00ce\u00cf\u00cc\u00d3\u00d4"
        + "\0\u00d2\u00da\u00db\u00d9\u0131\u02c6\u02dc\u00af\u02d8\u02d9\u02da\u00b8\u02dd\u02db\u02c7";

    static final String SYMBOL =
        " !\u2200#\u2203%&\u220b()\u2217+,\u2212./"
        + "0123456789:;<=>?"
        + "\u2245\u0391\u0392\u03a7\u2206\u0395\u03a6\u0393\u0397\u0399\u03d1\u039a\u039b\u039c\u039d\u039f"
        + "\u03a0\u0398\u03a1\u03a3\u03a4\u03a5\u03c2\u2126\u039e\u03a8\u0396[\u2234]\u22a5_"
        + "\uf8e5\u03b1\u03b2\u03c7\u03b4\u03b5\u03c6\u03b3\u03b7\u03b9\u03d5\u03ba\u03bb\u00b5\u03bd\u03bf"
        + "\u03c0\u03b8\u03c1\u03c3\u03c4\u03c5\u03d6\u03c9\u03be\u03c8\u03b6{|}\u223c\0"
        + "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0"
        + "\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0"
        + "\u20ac\u03d2\u2032\u2264\u2044\u221e\u0192\u2663\u2666\u2665\u2660\u2194\u2190\u2191\u2192\u2193"
        + "\u00b0\u00b1\u2033\u2265\u00d7\u221d\u2202\u2022\u00f7\u2260\u2261\u2248\u2026\uf8e6\uf8e7\u21b5"
        + "\u2135\u2111\u211c\u2118\u2297\u2295\u2205\u2229\u222a\u2283\u2287\u2284\u2282\u2286\u2208\u2209"
        + "\u2220\u2207\uf6da\uf6d9\uf6db\u220f\u221a\u22c5\u00ac\u2227\u2228\u21d4\u21d0\u21d1\u21d2\u21d3"
        + "\u25ca\u2329\uf8e8\uf8e9\uf8ea\u2211\uf8eb\uf8ec\uf8ed\uf8ee\uf8ef\uf8f0\uf8f1\uf8f2\uf8f3\uf8f4"
        + "\0\u232a\u222b\u2320\uf8f5\u2321\uf8f6\uf8f7\uf8f8\uf8f9\uf8fa\uf8fb\uf8fc\uf8fd\uf8fe\0";

    /** Name=Codepunkt (hex). */
    private static final String NAMEN =
        "A=41 AE=c6 AEacute=1fc Aacute=c1 Abreve=102 Acircumflex=c2 Adieresis=c4 Agrave=c0 Alpha=391 "
        + "Alphatonos=386 Amacron=100 Aogonek=104 Aring=c5 Aringacute=1fa Atilde=c3 B=42 Beta=392 C=43 "
        + "Cacute=106 Ccaron=10c Ccedilla=c7 Ccircumflex=108 Cdotaccent=10a Chi=3a7 D=44 Dcaron=10e Dcroat=110 "
        + "Delta=2206 E=45 Eacute=c9 Ebreve=114 Ecaron=11a Ecircumflex=ca Edieresis=cb Edotaccent=116 "
        + "Egrave=c8 Emacron=112 Eng=14a Eogonek=118 Epsilon=395 Epsilontonos=388 Eta=397 Etatonos=389 Eth=d0 "
        + "Euro=20ac F=46 G=47 Gamma=393 Gbreve=11e Gcaron=1e6 Gcircumflex=11c Gdotaccent=120 H=48 Hbar=126 "
        + "Hcircumflex=124 I=49 IJ=132 Iacute=cd Ibreve=12c Icircumflex=ce Idieresis=cf Idotaccent=130 "
        + "Ifraktur=2111 Igrave=cc Imacron=12a Iogonek=12e Iota=399 Iotadieresis=3aa Iotatonos=38a Itilde=128 "
        + "J=4a Jcircumflex=134 K=4b Kappa=39a L=4c Lacute=139 Lambda=39b Lcaron=13d Ldot=13f Lslash=141 M=4d "
        + "Mu=39c N=4e Nacute=143 Ncaron=147 Ntilde=d1 Nu=39d O=4f OE=152 Oacute=d3 Obreve=14e Ocircumflex=d4 "
        + "Odieresis=d6 Ograve=d2 Ohorn=1a0 Ohungarumlaut=150 Omacron=14c Omega=2126 Omegatonos=38f "
        + "Omicron=39f Omicrontonos=38c Oslash=d8 Oslashacute=1fe Otilde=d5 P=50 Phi=3a6 Pi=3a0 Psi=3a8 Q=51 "
        + "R=52 Racute=154 Rcaron=158 Rfraktur=211c Rho=3a1 S=53 Sacute=15a Scaron=160 Scedilla=15e "
        + "Scircumflex=15c Sigma=3a3 T=54 Tau=3a4 Tbar=166 Tcaron=164 Theta=398 Thorn=de U=55 Uacute=da "
        + "Ubreve=16c Ucircumflex=db Udieresis=dc Ugrave=d9 Uhorn=1af Uhungarumlaut=170 Umacron=16a "
        + "Uogonek=172 Upsilon=3a5 Upsilon1=3d2 Upsilondieresis=3ab Upsilontonos=38e Uring=16e Utilde=168 V=56 "
        + "W=57 Wcircumflex=174 X=58 Xi=39e Y=59 Yacute=dd Ycircumflex=176 Ydieresis=178 Z=5a Zacute=179 "
        + "Zcaron=17d Zdotaccent=17b Zeta=396 a=61 aacute=e1 abreve=103 acircumflex=e2 acute=b4 adieresis=e4 "
        + "ae=e6 aeacute=1fd agrave=e0 aleph=2135 alpha=3b1 alphatonos=3ac amacron=101 ampersand=26 angle=2220 "
        + "angleleft=2329 angleright=232a anoteleia=387 aogonek=105 apple=f8ff approxequal=2248 aring=e5 "
        + "aringacute=1fb arrowboth=2194 arrowdblboth=21d4 arrowdbldown=21d3 arrowdblleft=21d0 "
        + "arrowdblright=21d2 arrowdblup=21d1 arrowdown=2193 arrowhorizex=f8e7 arrowleft=2190 arrowright=2192 "
        + "arrowup=2191 arrowupdn=2195 arrowupdnbse=21a8 arrowvertex=f8e6 asciicircum=5e asciitilde=7e "
        + "asterisk=2a asteriskmath=2217 at=40 atilde=e3 b=62 backslash=5c bar=7c beta=3b2 braceex=f8f4 "
        + "braceleft=7b braceleftbt=f8f3 braceleftmid=f8f2 bracelefttp=f8f1 braceright=7d bracerightbt=f8fe "
        + "bracerightmid=f8fd bracerighttp=f8fc bracketleft=5b bracketleftbt=f8f0 bracketleftex=f8ef "
        + "bracketlefttp=f8ee bracketright=5d bracketrightbt=f8fb bracketrightex=f8fa bracketrighttp=f8f9 "
        + "breve=2d8 brokenbar=a6 bullet=2022 c=63 cacute=107 caron=2c7 carriagereturn=21b5 ccaron=10d "
        + "ccedilla=e7 ccircumflex=109 cdotaccent=10b cedilla=b8 cent=a2 chi=3c7 circlemultiply=2297 "
        + "circleplus=2295 circumflex=2c6 club=2663 colon=3a colonmonetary=20a1 comma=2c congruent=2245 "
        + "copyright=a9 copyrightsans=f8e9 copyrightserif=f6d9 currency=a4 d=64 dagger=2020 daggerdbl=2021 "
        + "dcaron=10f dcroat=111 degree=b0 delta=3b4 diamond=2666 dieresis=a8 dieresistonos=385 divide=f7 "
        + "dollar=24 dong=20ab dotaccent=2d9 dotlessi=131 dotmath=22c5 e=65 eacute=e9 ebreve=115 ecaron=11b "
        + "ecircumflex=ea edieresis=eb edotaccent=117 egrave=e8 eight=38 element=2208 ellipsis=2026 "
        + "emacron=113 emdash=2014 emptyset=2205 endash=2013 eng=14b eogonek=119 epsilon=3b5 epsilontonos=3ad "
        + "equal=3d equivalence=2261 estimated=212e eta=3b7 etatonos=3ae eth=f0 exclam=21 exclamdbl=203c "
        + "exclamdown=a1 existential=2203 f=66 ff=fb00 ffi=fb03 ffl=fb04 fi=fb01 figuredash=2012 five=35 "
        + "fiveeighths=215d fl=fb02 florin=192 four=34 fraction=2044 franc=20a3 g=67 gamma=3b3 gbreve=11f "
        + "gcaron=1e7 gcircumflex=11d gdotaccent=121 germandbls=df gradient=2207 grave=60 greater=3e "
        + "greaterequal=2265 guillemotleft=ab guillemotright=bb guilsinglleft=2039 guilsinglright=203a h=68 "
        + "hbar=127 hcircumflex=125 heart=2665 hungarumlaut=2dd hyphen=2d i=69 iacute=ed ibreve=12d "
        + "icircumflex=ee idieresis=ef igrave=ec ij=133 imacron=12b infinity=221e integral=222b "
        + "integralbt=2321 integralex=f8f5 integraltp=2320 intersection=2229 iogonek=12f iota=3b9 "
        + "iotadieresis=3ca iotadieresistonos=390 iotatonos=3af itilde=129 j=6a jcircumflex=135 k=6b kappa=3ba "
        + "kgreenlandic=138 l=6c lacute=13a lambda=3bb lcaron=13e ldot=140 less=3c lessequal=2264 lira=20a4 "
        + "logicaland=2227 logicalnot=ac logicalor=2228 longs=17f lozenge=25ca lslash=142 m=6d macron=af "
        + "minus=2212 minute=2032 mu=b5 multiply=d7 n=6e nacute=144 napostrophe=149 ncaron=148 nine=39 "
        + "notelement=2209 notequal=2260 notsubset=2284 ntilde=f1 nu=3bd numbersign=23 o=6f oacute=f3 "
        + "obreve=14f ocircumflex=f4 odieresis=f6 oe=153 ogonek=2db ograve=f2 ohorn=1a1 ohungarumlaut=151 "
        + "omacron=14d omega=3c9 omega1=3d6 omegatonos=3ce omicron=3bf omicrontonos=3cc one=31 "
        + "onedotenleader=2024 oneeighth=215b onehalf=bd onequarter=bc onesuperior=b9 onethird=2153 "
        + "ordfeminine=aa ordmasculine=ba orthogonal=221f oslash=f8 oslashacute=1ff otilde=f5 p=70 "
        + "paragraph=b6 parenleft=28 parenleftbt=f8ed parenleftex=f8ec parenlefttp=f8eb parenright=29 "
        + "parenrightbt=f8f8 parenrightex=f8f7 parenrighttp=f8f6 partialdiff=2202 percent=25 period=2e "
        + "periodcentered=b7 perpendicular=22a5 perthousand=2030 peseta=20a7 phi=3c6 phi1=3d5 pi=3c0 plus=2b "
        + "plusminus=b1 prescription=211e product=220f propersubset=2282 propersuperset=2283 proportional=221d "
        + "psi=3c8 q=71 question=3f questiondown=bf quotedbl=22 quotedblbase=201e quotedblleft=201c "
        + "quotedblright=201d quoteleft=2018 quotereversed=201b quoteright=2019 quotesinglbase=201a "
        + "quotesingle=27 r=72 racute=155 radical=221a radicalex=f8e5 rcaron=159 reflexsubset=2286 "
        + "reflexsuperset=2287 registered=ae registersans=f8e8 registerserif=f6da rho=3c1 ring=2da s=73 "
        + "sacute=15b scaron=161 scedilla=15f scircumflex=15d second=2033 section=a7 semicolon=3b seven=37 "
        + "seveneighths=215e sigma=3c3 sigma1=3c2 similar=223c six=36 slash=2f space=20 spade=2660 sterling=a3 "
        + "suchthat=220b summation=2211 t=74 tau=3c4 tbar=167 tcaron=165 therefore=2234 theta=3b8 theta1=3d1 "
        + "thorn=fe three=33 threeeighths=215c threequarters=be threesuperior=b3 tilde=2dc tonos=384 "
        + "trademark=2122 trademarksans=f8ea trademarkserif=f6db two=32 twodotenleader=2025 twosuperior=b2 "
        + "twothirds=2154 u=75 uacute=fa ubreve=16d ucircumflex=fb udieresis=fc ugrave=f9 uhorn=1b0 "
        + "uhungarumlaut=171 umacron=16b underscore=5f underscoredbl=2017 union=222a universal=2200 "
        + "uogonek=173 upsilon=3c5 upsilondieresis=3cb upsilondieresistonos=3b0 upsilontonos=3cd uring=16f "
        + "utilde=169 v=76 w=77 wcircumflex=175 weierstrass=2118 x=78 xi=3be y=79 yacute=fd ycircumflex=177 "
        + "ydieresis=ff yen=a5 z=7a zacute=17a zcaron=17e zdotaccent=17c zero=30 zeta=3b6 ";

    /** Breiten fuer 0x20 bis 0x7E in 1/1000 Geviert. */
    private static final int[][] BREITEN = {
        // Helvetica
        {278, 278, 355, 556, 556, 889, 667, 191, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556,
            556, 556, 556, 556, 556, 556, 278, 278, 584, 584, 584, 556, 1015, 667, 667, 722, 722,
            667, 611, 778, 722, 278, 500, 667, 556, 833, 722, 778, 667, 778, 722, 667, 611, 722,
            667, 944, 667, 667, 611, 278, 278, 278, 469, 556, 333, 556, 556, 500, 556, 556, 278,
            556, 556, 222, 222, 500, 222, 833, 556, 556, 556, 556, 333, 500, 278, 556, 500, 722,
            500, 500, 500, 334, 260, 334, 584},
        // Helvetica-Bold
        {278, 333, 474, 556, 556, 889, 722, 238, 333, 333, 389, 584, 278, 333, 278, 278, 556, 556, 556, 556,
            556, 556, 556, 556, 556, 556, 333, 333, 584, 584, 584, 611, 975, 722, 722, 722, 722,
            667, 611, 778, 722, 278, 556, 722, 611, 833, 722, 778, 667, 778, 722, 667, 611, 722,
            667, 944, 667, 667, 611, 333, 278, 333, 584, 556, 333, 556, 611, 556, 611, 556, 333,
            611, 611, 278, 278, 556, 278, 889, 611, 611, 611, 611, 389, 556, 333, 611, 556, 778,
            556, 556, 500, 389, 280, 389, 584},
        // Times-Roman
        {250, 333, 408, 500, 500, 833, 778, 180, 333, 333, 500, 564, 250, 333, 250, 278, 500, 500, 500, 500,
            500, 500, 500, 500, 500, 500, 278, 278, 564, 564, 564, 444, 921, 722, 667, 667, 722,
            611, 556, 722, 722, 333, 389, 722, 611, 889, 722, 722, 556, 722, 667, 556, 611, 722,
            722, 944, 722, 722, 611, 333, 278, 333, 469, 500, 333, 444, 500, 444, 500, 444, 333,
            500, 500, 278, 278, 500, 278, 778, 500, 500, 500, 500, 333, 389, 278, 500, 500, 722,
            500, 500, 444, 480, 200, 480, 541},
        // Times-Bold
        {250, 333, 555, 500, 500, 1000, 833, 278, 333, 333, 500, 570, 250, 333, 250, 278, 500, 500, 500, 500,
            500, 500, 500, 500, 500, 500, 333, 333, 570, 570, 570, 500, 930, 722, 667, 722, 722,
            667, 611, 778, 778, 389, 500, 778, 667, 944, 722, 778, 611, 778, 722, 556, 667, 722,
            722, 1000, 722, 722, 667, 333, 278, 333, 581, 500, 333, 500, 556, 444, 556, 444, 333,
            500, 556, 278, 333, 556, 278, 833, 556, 500, 556, 556, 444, 389, 333, 556, 500, 722,
            500, 500, 444, 394, 220, 394, 520},
        // Times-Italic
        {250, 333, 420, 500, 500, 833, 778, 214, 333, 333, 500, 675, 250, 333, 250, 278, 500, 500, 500, 500,
            500, 500, 500, 500, 500, 500, 333, 333, 675, 675, 675, 500, 920, 611, 611, 667, 722,
            611, 611, 722, 722, 333, 444, 667, 556, 833, 667, 722, 611, 722, 611, 500, 556, 722,
            611, 833, 611, 556, 556, 389, 278, 389, 422, 500, 333, 500, 500, 444, 500, 444, 278,
            500, 500, 278, 278, 444, 278, 722, 500, 500, 500, 500, 389, 389, 278, 500, 444, 667,
            444, 444, 389, 400, 275, 400, 541},
        // Times-BoldItalic
        {250, 389, 555, 500, 500, 833, 778, 278, 333, 333, 500, 570, 250, 333, 250, 278, 500, 500, 500, 500,
            500, 500, 500, 500, 500, 500, 333, 333, 570, 570, 570, 500, 832, 667, 667, 667, 722,
            667, 667, 722, 778, 389, 500, 667, 611, 889, 722, 722, 611, 722, 667, 556, 611, 722,
            667, 889, 667, 611, 611, 333, 278, 333, 570, 500, 333, 500, 500, 444, 500, 444, 333,
            500, 556, 278, 278, 500, 278, 778, 556, 500, 500, 500, 389, 389, 278, 556, 444, 667,
            500, 444, 389, 348, 220, 348, 570}
    };

    /** Grundbuchstaben zu 0xC0 bis 0xFF, fuer die Breite. */
    private static final String GRUND = "AAAAAAACEEEEIIIIDNOOOOOxOUUUUYPsaaaaaaaceeeeiiiidnooooo+ouuuuypy";

    private static final Map<String, String> TABELLE = new HashMap<String, String>();

    static {
        for (String t : NAMEN.trim().split(" ")) {
            int g = t.indexOf('=');
            TABELLE.put(t.substring(0, g), new String(Character.toChars(Integer.parseInt(t.substring(g + 1), 16))));
        }
    }

    private Glyphnamen() {
    }

    /** Kodierung nach ihrem Namen in PDF; null, wenn ORDX sie nicht kennt. */
    static String kodierung(String name) {
        if ("StandardEncoding".equals(name)) {
            return STANDARD;
        }
        if ("WinAnsiEncoding".equals(name)) {
            return WINANSI;
        }
        if ("MacRomanEncoding".equals(name)) {
            return MACROMAN;
        }
        return null;
    }

    /**
     * Unicode eines Glyphennamens: Adobe Glyph List, uniXXXX, uXXXX bis uXXXXXX,
     * Endungen (a.sc) und Ligaturen (f_i); null, wenn der Name nichts sagt
     * (g123, cid45).
     */
    static String unicode(String glyph) {
        if (glyph == null || glyph.isEmpty()) {
            return null;
        }
        String u = TABELLE.get(glyph);
        if (u != null) {
            return u;
        }
        int punkt = glyph.indexOf('.');
        if (punkt > 0) {
            return unicode(glyph.substring(0, punkt));
        }
        if (glyph.indexOf('_') > 0) {
            StringBuilder sb = new StringBuilder();
            for (String t : glyph.split("_")) {
                String x = unicode(t);
                if (x == null) {
                    return null;
                }
                sb.append(x);
            }
            return sb.toString();
        }
        try {
            if (glyph.startsWith("uni") && glyph.length() >= 7 && (glyph.length() - 3) % 4 == 0) {
                StringBuilder sb = new StringBuilder();
                for (int i = 3; i < glyph.length(); i += 4) {
                    sb.append((char) Integer.parseInt(glyph.substring(i, i + 4), 16));
                }
                return sb.toString();
            }
            if (glyph.startsWith("u") && glyph.length() >= 5 && glyph.length() <= 7) {
                return new String(Character.toChars(Integer.parseInt(glyph.substring(1), 16)));
            }
        } catch (IllegalArgumentException e) {
            return null;
        }
        return null;
    }

    /**
     * Type-3-Schriften von TeX (Pixelschriften) nennen ihre Glyphen nach dem
     * Code: a65 ist A. In der ueblichen Kodierung T1 stehen die Ligaturen bei
     * 27 bis 31 und das scharfe s bei 255, sonst gilt ISO-8859-1.
     */
    static String tex(String glyph) {
        if (glyph.length() < 2 || glyph.length() > 4 || glyph.charAt(0) != 'a') {
            return null;
        }
        int c = 0;
        for (int i = 1; i < glyph.length(); i++) {
            char z = glyph.charAt(i);
            if (z < '0' || z > '9') {
                return null;
            }
            c = c * 10 + z - '0';
        }
        if (c >= 27 && c <= 31) {
            return new String[] {"ff", "fi", "fl", "ffi", "ffl"}[c - 27];
        }
        if (c == 21 || c == 127) {
            return c == 21 ? "\u2013" : "-";
        }
        if (c == 255) {
            return "\u00df";
        }
        return c > 32 && c < 127 || c >= 0xC0 && c < 255 ? String.valueOf((char) c) : null;
    }

    /**
     * Standard-14-Schrift zu einem /BaseFont: 0 bis 5 Zeile in BREITEN, 6
     * Courier, 7 Symbol, 8 ZapfDingbats; -1 = keine. Auch die ueblichen Namen
     * unter Windows (Arial, TimesNewRoman, CourierNew).
     */
    static int schrift(String baseFont) {
        if (baseFont == null) {
            return -1;
        }
        String k = baseFont.length() > 7 && baseFont.charAt(6) == '+' ? baseFont.substring(7) : baseFont;
        k = k.replace(" ", "").toLowerCase(Locale.ROOT);
        boolean fett = k.contains("bold") || k.contains("black");
        boolean kursiv = k.contains("italic") || k.contains("oblique");
        if (k.startsWith("helvetica") || k.startsWith("arial")) {
            return fett ? 1 : 0;
        }
        if (k.startsWith("times")) {
            return fett ? (kursiv ? 5 : 3) : (kursiv ? 4 : 2);
        }
        if (k.startsWith("courier")) {
            return 6;
        }
        if (k.startsWith("symbol")) {
            return 7;
        }
        if (k.startsWith("zapfdingbats")) {
            return 8;
        }
        return -1;
    }

    /** Breite eines Zeichens in einer Standard-14-Schrift, in 1/1000 Geviert. */
    static double breite(int schrift, String zeichen) {
        if (schrift == 6) {
            return 600;
        }
        if (schrift < 0 || schrift > 5 || zeichen == null || zeichen.isEmpty()) {
            return 500;
        }
        char c = zeichen.charAt(0);
        if (c >= 0xC0 && c <= 0xFF) {
            c = GRUND.charAt(c - 0xC0);
        }
        return c >= 0x20 && c <= 0x7E ? BREITEN[schrift][c - 0x20] : 556;
    }
}
