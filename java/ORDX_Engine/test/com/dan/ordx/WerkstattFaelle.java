package com.dan.ordx;

import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.quelle.Senke;
import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import javax.imageio.ImageIO;

/**
 * Faelle der Bildwerkstatt (Stufe 5a): Befehlssprache, Rundlauf jedes
 * Schreibers mit jedem Inhalts- und Kompressionsformat (geschrieben, mit den
 * Lesern von ORDX zurueckgelesen und Pixel fuer Pixel verglichen), die
 * Operatoren an kleinen Bildern mit bekanntem Ergebnis und die Fehlerfaelle;
 * ab 5b die Wasserzeichen (Text und Bild) und die Thumbnails.
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten.
 * Protokoll: doc/pruefung/stufe5_werkstattfaelle.txt (bis 5a stufe5a_...)
 */
public final class WerkstattFaelle {

    private static int ok;
    private static int fehler;
    /** BMP mit RLE, die auch der Leser von Java 8 (OJVM) pixelgleich liest. */
    private static int rleJava8;
    private static final StringBuilder PROTOKOLL = new StringBuilder();

    /** Sammelt die Pixel eines Bildes ueber die Leser von ORDX (auch JPEG, jede Seite). */
    static final class Sammler extends Senke {
        final List<byte[]> zeilen = new ArrayList<byte[]>();
        final int seite;
        boolean fertig;

        Sammler(int seite) {
            this.seite = seite;
        }

        @Override
        public void schreiben(byte[] b, int off, int len) {
            byte[] z = new byte[len];
            System.arraycopy(b, off, z, 0, len);
            zeilen.add(z);
        }

        @Override
        public void verwerfen() {
            zeilen.clear();
            fertig = false;
        }

        @Override
        public String sha256() {
            fertig = true;
            return null;
        }

        @Override
        public boolean auchVerlustbehaftet() {
            return true;
        }

        @Override
        public int seite() {
            return seite;
        }

        int[] argb() {
            int w = zeilen.isEmpty() ? 0 : zeilen.get(0).length / 4;
            int[] p = new int[w * zeilen.size()];
            for (int y = 0; y < zeilen.size(); y++) {
                byte[] z = zeilen.get(y);
                for (int x = 0; x < w; x++) {
                    p[y * w + x] = (z[4 * x + 3] & 0xFF) << 24 | (z[4 * x] & 0xFF) << 16 | (z[4 * x + 1] & 0xFF) << 8
                            | (z[4 * x + 2] & 0xFF);
                }
            }
            return p;
        }
    }

    public static void main(String[] args) throws IOException {
        zeile("ORDX Werkstattfaelle - Engine " + Version.ENGINE + ", Java " + System.getProperty("java.version"));
        zeile("");
        befehle();
        rundlauf();
        operatoren();
        fehlerfaelle();
        wasserzeichen();
        thumbnails();
        zeile("----------------------------------------");
        zeile("Faelle: " + (ok + fehler) + "  OK: " + ok + "  FEHLER: " + fehler);
        // doc/pruefung aufwaerts suchen: NetBeans startet im Projektordner java/ORDX_Engine
        File d = new File(".").getAbsoluteFile();
        for (int i = 0; i < 6 && d != null && !new File(d, "doc/pruefung").isDirectory(); i++) {
            d = d.getParentFile();
        }
        if (d != null && new File(d, "doc/pruefung").isDirectory()) {
            File datei = new File(d, "doc/pruefung/stufe5_werkstattfaelle.txt");
            Files.write(datei.toPath(), PROTOKOLL.toString().getBytes(StandardCharsets.UTF_8));
            System.out.println("Protokoll: " + datei.getPath());
        }
        System.exit(fehler == 0 ? 0 : 1);
    }

    // ------------------------------------------------------- Befehlssprache

    private static void befehle() {
        zeile("== Befehlssprache");
        befehl("maxScale=80 80", "maxScale=80 80");
        befehl("fileformat = png  ,  MAXSCALE=200 200, sharpen=0 \"2.0\"",
                "fileFormat=PNGF maxScale=200 200 sharpen=0 2");
        befehl("contentformat=8bitlut quantize = mediancut 2", "contentFormat=8BITLUTRGB quantize=MEDIANCUT 2");
        befehl("contentformat=monochrome quantize = threshold 128",
                "contentFormat=1BITMONOCHROME quantize=THRESHOLD 128");
        befehl("fileFormat=jpeg compressionQuality=highcomp scale=0.5",
                "fileFormat=JFIF scale=0.5 compressionQuality=HIGHCOMP");
        befehl("flip mirror rotate=-45.5 cut=10 20 30 40 page=1",
                "page=1 cut=10 20 30 40 rotate=-45.5 mirror flip");
        befehl("gamma=\"1.8\" contrast=10 240 transparencyFillColor=red",
                "gamma=1.8 contrast=10 240 transparencyFillColor=255 0 0");
        befehl("fileFormat=TIFF tiled compressionFormat=lzwhdiff contentFormat=16bitgrayscalea",
                "fileFormat=TIFF contentFormat=16BITGRAYSCALEA compressionFormat=LZWHDIFF tiled");
        befehl("fileFormat=bmp scanlineOrder=normal xScale=1.5 yScale=0.75",
                "fileFormat=BMPF xScale=1.5 yScale=0.75 scanlineOrder=NORMAL");
        befehl("contentFormat=24bitdrctrgb nometadata contrast=80", "contrast=80 contentFormat=24BITRGB nometadata");
        befehl("", "");
        befehlFehler("maxscale=80", "ORDX-0603");
        befehlFehler("groesse=80 80", "ORDX-0602");
        befehlFehler("scale=0.5 maxScale=80 80", "ORDX-0604");
        befehlFehler("scale=0.5 scale=2", "ORDX-0601");
        befehlFehler("fileFormat=PICT", "ORDX-0605");
        befehlFehler("fileFormat=XYZ", "ORDX-0603");
        befehlFehler("contentFormat=24bitbsqrgb", "ORDX-0605");
        befehlFehler("contentFormat=32bitrgb", "ORDX-0603");
        befehlFehler("contentFormat=4bitgray", "ORDX-0605");
        befehlFehler("compressionFormat=FAX4", "ORDX-0605");
        befehlFehler("channelOrder=RGB", "ORDX-0605");
        befehlFehler("flip=1", "ORDX-0603");
        befehlFehler("rotate=1e3", "ORDX-0603");
        befehlFehler("cut=0 0 0 10", "ORDX-0603");
        befehlFehler("quantize=threshold 128 contentFormat=8bitlut", "ORDX-0604");
        befehlFehler("sharpen=3 1", "ORDX-0603");
        befehlFehler("= 80", "ORDX-0601");
        befehlFehler("scale=\"0.5", "ORDX-0601");
    }

    private static void befehl(String text, String kanonisch) {
        Ergebnis e = Werkstatt.pruefen(text);
        pruefe("Befehl '" + text + "'", e.status() == Stufe.OK && kanonisch.equals(e.wert("befehl")),
                e.status() + " " + e.wert("befehl") + " " + e.befunde());
    }

    private static void befehlFehler(String text, String code) {
        Ergebnis e = Werkstatt.pruefen(text);
        Befund f = e.ersterFehler();
        pruefe("Befehl '" + text + "' -> " + code, f != null && f.code().equals(code), String.valueOf(f));
    }

    // ------------------------------------------------------------- Rundlauf

    /** Quelle 1: 12 Farben, teils teiltransparent (PNG RGBA). */
    private static int[] farbig(int w, int h, boolean alpha) {
        int[] pal = {0xFF102030, 0xFFE0C040, 0xFF2080F0, 0xFFFFFFFF, 0xFF000000, 0xFF808080, 0xFFC02020,
            0xFF20A040, 0xFF7F00FF, 0xFF00FFFF, 0xFFFF8000, 0xFF404040};
        int[] p = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int c = pal[((x / 3) + (y / 2) * 5) % pal.length];
                if (alpha) {
                    int a = (x + y) % 4 == 0 ? 0 : (x % 5 == 1 ? 128 : 255);
                    c = (c & 0xFFFFFF) | a << 24;
                }
                p[y * w + x] = c;
            }
        }
        return p;
    }

    private static int[] grauverlauf(int w, int h) {
        int[] p = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                int g = (x * 7 + y * 13) & 0xFF;
                p[y * w + x] = 0xFF000000 | g << 16 | g << 8 | g;
            }
        }
        return p;
    }

    private static int[] schwarzweiss(int w, int h) {
        int[] p = new int[w * h];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                p[y * w + x] = ((x ^ y) & 4) != 0 ? 0xFFFFFFFF : 0xFF000000;
            }
        }
        return p;
    }

    private static void rundlauf() throws IOException {
        zeile("== Rundlauf: schreiben, mit ORDX zuruecklesen, Pixel vergleichen");
        int w = 37;
        int h = 23;
        byte[] rgba = png(farbig(w, h, true), w, h, true);
        byte[] rgb = png(farbig(w, h, false), w, h, false);
        byte[] grau = pngGrau(grauverlauf(w, h), w, h);
        byte[] sw = png(schwarzweiss(w, h), w, h, false);

        // RGBA genau
        for (String z : new String[] {"PNGF", "TIFF", "TGAF"}) {
            for (String k : kompressionen(z)) {
                rund("RGBA -> " + z + " " + k, rgba, "fileFormat=" + z + " contentFormat=32bitrgba compressionFormat="
                        + k, farbig(w, h, true), "32BITRGBA");
            }
        }
        rund("RGBA -> TIFF kacheln", rgba, "fileFormat=TIFF contentFormat=32bitrgba tiled compressionFormat=LZW",
                farbig(w, h, true), "32BITRGBA");
        rund("RGBA -> PNGF Palette A", rgba, "fileFormat=PNGF contentFormat=8bitlutrgba", farbig(w, h, true),
                "8BITLUTRGBA");
        rund("RGBA -> PNGF Palette 4 Bit A (Median-Cut)", rgba, "fileFormat=PNGF contentFormat=4bitlutrgba", null,
                "4BITLUTRGBA");
        // RGB genau
        for (String z : new String[] {"PNGF", "BMPF", "TIFF", "PPMF", "PNMF", "TGAF", "RASF"}) {
            for (String k : kompressionen(z)) {
                rund("RGB -> " + z + " " + k, rgb, "fileFormat=" + z + " contentFormat=24bitrgb compressionFormat=" + k,
                        farbig(w, h, false), "24BITRGB");
            }
        }
        rund("RGB -> TIFF kacheln", rgb, "fileFormat=TIFF tiled compressionFormat=PACKBITS", farbig(w, h, false),
                "24BITRGB");
        // Palette genau (12 Farben passen in 4 und 8 Bit)
        for (String z : new String[] {"PNGF", "GIFF", "BMPF", "TIFF", "TGAF", "RASF"}) {
            int[] bitsListe = z.equals("TGAF") || z.equals("RASF") ? new int[] {8} : new int[] {4, 8};
            for (int bits : bitsListe) {
                for (String k : kompressionen(z)) {
                    rund("RGB -> " + z + " Palette " + bits + " Bit " + k, rgb, "fileFormat=" + z + " contentFormat="
                            + bits + "bitlutrgb compressionFormat=" + k, farbig(w, h, false), bits + "BITLUTRGB");
                }
            }
        }
        rund("RGB -> TIFF Palette 4 Bit kacheln", rgb, "fileFormat=TIFF contentFormat=4bitlutrgb tiled",
                farbig(w, h, false), "4BITLUTRGB");
        rund("RGBA -> GIFF Palette T", rgba, "fileFormat=GIFF", transparent(farbig(w, h, true)), "8BITLUTRGBT");
        // Grau genau
        for (String z : new String[] {"PNGF", "TIFF", "PGMF", "PNMF", "TGAF", "RASF"}) {
            for (String k : kompressionen(z)) {
                rund("Grau -> " + z + " " + k, grau, "fileFormat=" + z + " contentFormat=8bitgray compressionFormat="
                        + k, grauverlauf(w, h), "8BITGRAYSCALE");
            }
        }
        rund("Grau -> GIFF (graue Palette)", grau, "fileFormat=GIFF", grauverlauf(w, h), "8BITLUTGRAY");
        rund("Grau -> BMPF (graue Palette)", grau, "fileFormat=BMPF", grauverlauf(w, h), "8BITLUTGRAY");
        rund("Grau -> JFIF Grau", grau, "fileFormat=JFIF compressionQuality=MAXINTEGRITY", null, "8BITGRAYSCALE");
        rund("RGBA -> TIFF Grau mit Alpha", rgba, "fileFormat=TIFF contentFormat=16bitgrayscalea",
                grauMitAlpha(farbig(w, h, true)), "16BITGRAYSCALEA");
        rund("RGBA -> PNGF Grau mit Alpha", rgba, "fileFormat=PNGF contentFormat=16bitgrayscalea",
                grauMitAlpha(farbig(w, h, true)), "16BITGRAYSCALEA");
        rund("RGBA -> TGAF Grau mit Alpha RLE", rgba, "fileFormat=TGAF contentFormat=16bitgrayscalea "
                + "compressionFormat=TARGARLE", grauMitAlpha(farbig(w, h, true)), "16BITGRAYSCALEA");
        // Schwarzweiss genau
        for (String z : new String[] {"PNGF", "GIFF", "BMPF", "WBMP", "TIFF", "PBMF", "PNMF", "RASF"}) {
            for (String k : kompressionen(z)) {
                if (k.equals("BMPRLE") || k.equals("LZWHDIFF")) {
                    continue;
                }
                rund("SW -> " + z + " " + k, sw, "fileFormat=" + z + " contentFormat=monochrome compressionFormat="
                        + k, schwarzweiss(w, h), "1BITMONOCHROME");
            }
        }
        rund("SW -> TIFF kacheln", sw, "fileFormat=TIFF contentFormat=monochrome tiled", schwarzweiss(w, h),
                "1BITMONOCHROME");
        // gross und unregelmaessig: LZW mit neuem ClearCode, viele Streifen
        int rw = 311;
        int rh = 203;
        int[] rauschen = new int[rw * rh];
        long zufall = 4711;
        for (int i = 0; i < rauschen.length; i++) {
            zufall = zufall * 6364136223846793005L + 1442695040888963407L;
            rauschen[i] = 0xFF000000 | (int) (zufall >>> 40) & 0xFFFFFF;
        }
        byte[] rauschPng = png(rauschen, rw, rh, false);
        for (String k : kompressionen("TIFF")) {
            rund("Rauschen 311x203 -> TIFF " + k, rauschPng, "fileFormat=TIFF compressionFormat=" + k, rauschen,
                    "24BITRGB");
        }
        rund("Rauschen -> TIFF kacheln LZWHDIFF", rauschPng, "fileFormat=TIFF tiled compressionFormat=LZWHDIFF",
                rauschen, "24BITRGB");
        rund("Rauschen -> TGAF TARGARLE", rauschPng, "fileFormat=TGAF compressionFormat=TARGARLE", rauschen, "24BITRGB");
        rund("Rauschen -> RASF SUNRLE", rauschPng, "fileFormat=RASF compressionFormat=SUNRLE", rauschen, "24BITRGB");
        int[] rauschen16 = new int[rw * rh];
        int[] rauschen200 = new int[rw * rh];
        for (int i = 0; i < rauschen.length; i++) {
            int v = (rauschen[i] >> 3) & 15;
            rauschen16[i] = 0xFF000000 | v * 0x101010;
            rauschen200[i] = 0xFF000000 | (((rauschen[i] >> 9) % 200) * 0x010103 & 0xFFFFFF);
            if ((i / 17) % 5 == 0) {
                rauschen16[i] = 0xFF000000;
                rauschen200[i] = 0xFF00FF00;
            }
        }
        rund("Rauschen 16 Farben -> BMPF 4 Bit BMPRLE", png(rauschen16, rw, rh, false),
                "fileFormat=BMPF contentFormat=4bitlutrgb compressionFormat=BMPRLE", rauschen16, "4BITLUTGRAY");
        rund("Rauschen 200 Farben -> BMPF 8 Bit BMPRLE", png(rauschen200, rw, rh, false),
                "fileFormat=BMPF contentFormat=8bitlutrgb compressionFormat=BMPRLE", rauschen200, "8BITLUTRGB");
        // kleine Bilder mit ungerader Breite: kurze und ungerade Laeufe am Zeilenende
        int[][] klein = {{7, 5}, {5, 3}, {1, 9}};
        for (int[] g : klein) {
            int[] k16 = new int[g[0] * g[1]];
            int[] k200 = new int[g[0] * g[1]];
            for (int i = 0; i < k16.length; i++) {
                k16[i] = rauschen16[(i * 37) % rauschen16.length];
                k200[i] = rauschen200[(i * 41) % rauschen200.length];
            }
            String gr = g[0] + "x" + g[1];
            rund("Rauschen 16 Farben " + gr + " -> BMPF 4 Bit BMPRLE", png(k16, g[0], g[1], false),
                    "fileFormat=BMPF contentFormat=4bitlutrgb compressionFormat=BMPRLE", k16, "4BITLUTGRAY");
            rund("Rauschen 200 Farben " + gr + " -> BMPF 8 Bit BMPRLE", png(k200, g[0], g[1], false),
                    "fileFormat=BMPF contentFormat=8bitlutrgb compressionFormat=BMPRLE", k200, "8BITLUTRGB");
        }
        rund("Rauschen 200 Farben -> GIFF 8 Bit genau", png(rauschen200, rw, rh, false), "fileFormat=GIFF",
                rauschen200, "8BITLUTRGB");
        rund("Rauschen -> GIFF (Median-Cut, Fehlerdiffusion)", rauschPng, "fileFormat=GIFF", null, "8BITLUTRGB");
        rund("Rauschen -> PNGF 8 Bit (geordnet)", rauschPng, "contentFormat=8bitlutrgb quantize=ordereddither", null,
                "8BITLUTRGB");
        rund("Rauschen -> BMPF 4 Bit RLE (mediancut 3)", rauschPng,
                "fileFormat=BMPF contentFormat=4bitlutrgb compressionFormat=BMPRLE quantize=mediancut 3", null,
                "4BITLUTRGB");
        rund("RGB -> JFIF progressiv", rgb, "fileFormat=JFIF compressionFormat=JPEG-PROGRESSIVE", null, "24BITRGB");
        rund("RGBA -> JFIF (Alpha verworfen)", rgba, "fileFormat=JFIF", null, "24BITRGB");
        // ohne contentFormat: Quelle behalten oder naechstes
        rund("RGBA -> BMPF (Alpha verworfen)", rgba, "fileFormat=BMPF", deckend(farbig(w, h, true)), "24BITRGB");
        rund("Grau -> PBMF (Fehlerdiffusion)", grau, "fileFormat=PBMF", null, "1BITMONOCHROME");
        pruefe("BMP mit RLE: auch der Leser von Java 8 (OJVM) liest dieselben Pixel", rleJava8 >= 11,
                rleJava8 + " Bilder geprueft");
    }

    /**
     * Dekodiert RLE8/RLE4 so wie BMPImageReader in JDK 8 (die OJVM hat
     * 1.8.0_301) und vergleicht mit den Pixeln, die ORDX gelesen hat. Zwei
     * Eigenheiten von JDK 8, die spaeter behoben wurden: eine Zeile wird nur
     * mit dem Zeilenende 00 00 uebernommen, nicht mit dem Bildende 00 01; und
     * bei RLE4 richtet sich das Fuellbyte nach einem absoluten Lauf mit
     * ungerader Pixelzahl nach end/2 statt nach (end+1)/2. Liefert null, wenn
     * alles gleich ist, sonst die erste Abweichung.
     */
    private static String java8Gleich(byte[] bmp, int[] soll) {
        try {
            int start = u32(bmp, 10);
            int w = u32(bmp, 18);
            int h = u32(bmp, 22);
            int bits = (bmp[28] & 0xFF) | (bmp[29] & 0xFF) << 8;
            int kompr = u32(bmp, 30);
            int laenge = u32(bmp, 34);
            int farben = u32(bmp, 46);
            if (farben == 0) {
                farben = 1 << bits;
            }
            int[] pal = new int[farben];
            for (int i = 0; i < farben; i++) {
                int q = 54 + 4 * i;
                pal[i] = 0xFF000000 | (bmp[q + 2] & 0xFF) << 16 | (bmp[q + 1] & 0xFF) << 8 | (bmp[q] & 0xFF);
            }
            byte[] v = new byte[laenge];
            System.arraycopy(bmp, start, v, 0, laenge);
            byte[] bild = new byte[w * h];      // Zeilen, die nie uebernommen werden, bleiben Index 0
            byte[] val = new byte[kompr == 1 ? w * h : w];
            int count = 0;
            int l = 0;
            int zeile = h - 1;
            boolean ende = false;
            while (count != laenge && !ende) {
                int wert = v[count++] & 0xFF;
                if (wert == 0) {
                    int c = v[count++] & 0xFF;
                    if (c == 0) {
                        if (zeile >= 0 && zeile < h) {
                            System.arraycopy(val, 0, bild, zeile * w, w);
                        }
                        zeile--;
                        l = 0;
                    } else if (c == 1) {
                        ende = true;
                    } else if (c == 2) {
                        return "Versatz (00 02) kommt im Schreiber nicht vor";
                    } else if (kompr == 1) {
                        for (int i = 0; i < c; i++) {
                            val[l++] = v[count++];
                        }
                        if ((c & 1) == 1) {
                            count++;
                        }
                    } else {
                        for (int i = 0; i < c; i++) {
                            val[l++] = (byte) ((i & 1) == 0 ? (v[count] & 0xF0) >> 4 : (v[count++] & 0x0F));
                        }
                        if ((c & 1) == 1) {
                            count++;
                        }
                        if (((c / 2) & 1) == 1) {
                            count++;
                        }
                    }
                } else if (kompr == 1) {
                    for (int i = 0; i < wert; i++) {
                        val[l++] = v[count];
                    }
                    count++;
                } else {
                    int[] wechsel = {(v[count] & 0xF0) >> 4, v[count] & 0x0F};
                    for (int i = 0; i < wert && l < w; i++) {
                        val[l++] = (byte) wechsel[i & 1];
                    }
                    count++;
                }
            }
            if (soll.length != w * h) {
                return soll.length + " Pixel statt " + (w * h);
            }
            for (int y = 0; y < h; y++) {
                for (int x = 0; x < w; x++) {
                    int p = pal[bild[y * w + x] & 0xFF];
                    if (p != soll[y * w + x]) {
                        return String.format(Locale.ROOT, "Pixel %d,%d: %08X statt %08X", x, y, p, soll[y * w + x]);
                    }
                }
            }
            return null;
        } catch (RuntimeException e) {
            return "Ausnahme " + e;
        }
    }

    private static int u32(byte[] b, int i) {
        return (b[i] & 0xFF) | (b[i + 1] & 0xFF) << 8 | (b[i + 2] & 0xFF) << 16 | (b[i + 3] & 0xFF) << 24;
    }

    private static String[] kompressionen(String format) {
        if (format.equals("PNGF")) {
            return new String[] {"DEFLATE", "DEFLATE-ADAM7"};
        }
        if (format.equals("GIFF")) {
            return new String[] {"GIFLZW", "GIFLZW-INTERLACED"};
        }
        if (format.equals("BMPF")) {
            return new String[] {"NONE", "BMPRLE"};
        }
        if (format.equals("TIFF")) {
            return new String[] {"NONE", "PACKBITS", "LZW", "LZWHDIFF", "DEFLATE"};
        }
        if (format.startsWith("P") && format.endsWith("MF")) {
            return new String[] {"RAW", "ASCII"};
        }
        if (format.equals("TGAF")) {
            return new String[] {"NONE", "TARGARLE"};
        }
        if (format.equals("RASF")) {
            return new String[] {"NONE", "SUNRLE"};
        }
        return new String[] {"NONE"};
    }

    /**
     * Rundlauf: bearbeiten, Ergebnis mit ORDX lesen; soll = erwartete Pixel
     * (null: nur Masse und Inhaltsformat pruefen, z. B. JPEG).
     */
    private static void rund(String name, byte[] quelle, String befehl, int[] soll, String inhalt) throws IOException {
        if (befehl.contains("compressionFormat=BMPRLE") && !befehl.contains("bitlut")) {
            return;
        }
        if (befehl.contains("compressionFormat=LZWHDIFF") && (befehl.contains("4bitlut") || befehl.contains("monochrome"))) {
            return;
        }
        Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(quelle), "q.png", befehl);
        if (w.daten == null) {
            pruefe(name, false, "FEHLER " + w.ergebnis.befunde());
            return;
        }
        Sammler s = new Sammler(0);
        Ergebnis e = Ordx.analysieren(new ByteQuelle(w.daten), name(w), Optionen.standard().tiefe(Optionen.Tiefe.VOLL),
                s, null);
        String ist = (String) e.wert("inhaltsformat");
        boolean gleich = true;
        String abw = "";
        if (soll != null) {
            int[] p = s.argb();
            if (!s.fertig || p.length != soll.length) {
                gleich = false;
                abw = "gelesen " + p.length + " Pixel, fertig=" + s.fertig + " " + e.befunde();
            } else {
                for (int i = 0; i < p.length; i++) {
                    if (p[i] != soll[i] && !(p[i] >>> 24 == 0 && soll[i] >>> 24 == 0)) {
                        gleich = false;
                        abw = String.format(Locale.ROOT, "Pixel %d: %08X statt %08X", i, p[i], soll[i]);
                        break;
                    }
                }
            }
        } else {
            gleich = s.fertig && e.status() != Stufe.FEHLER;
        }
        if (gleich && "BMPRLE".equals(w.ergebnis.wert("kompression"))) {
            // in der Datenbank dekodiert der BMP-Leser von Java 8 (ImageIO der OJVM)
            String j8 = java8Gleich(w.daten, s.argb());
            if (j8 != null) {
                gleich = false;
                abw = "Leser von Java 8: " + j8;
            } else {
                rleJava8++;
            }
        }
        boolean inhaltOk = inhalt.equals(ist) && inhalt.equals(w.ergebnis.wert("inhaltsformat"));
        pruefe(name, gleich && inhaltOk && e.status() != Stufe.FEHLER,
                (inhaltOk ? "" : "inhaltsformat=" + ist + " ") + abw + " " + w.daten.length + " Byte "
                + w.ergebnis.wert("kompression") + " " + w.ergebnis.wert("befehl"));
    }

    private static int[] transparent(int[] p) {
        int[] z = new int[p.length];
        for (int i = 0; i < p.length; i++) {
            z[i] = p[i] >>> 24 < 128 ? 0 : p[i] | 0xFF000000;
        }
        return z;
    }

    private static int[] deckend(int[] p) {
        int[] z = new int[p.length];
        for (int i = 0; i < p.length; i++) {
            z[i] = p[i] | 0xFF000000;
        }
        return z;
    }

    private static int[] grauMitAlpha(int[] p) {
        int[] z = new int[p.length];
        for (int i = 0; i < p.length; i++) {
            int c = p[i];
            int g = (299 * ((c >> 16) & 0xFF) + 587 * ((c >> 8) & 0xFF) + 114 * (c & 0xFF) + 500) / 1000;
            z[i] = (c & 0xFF000000) | g << 16 | g << 8 | g;
        }
        return z;
    }

    // ------------------------------------------------------------ Operatoren

    private static void operatoren() throws IOException {
        zeile("== Operatoren");
        int w = 5;
        int h = 4;
        int[] p = new int[w * h];
        for (int i = 0; i < p.length; i++) {
            p[i] = 0xFF000000 | (i * 12) << 16 | (255 - i * 12) << 8 | (i * 7);
        }
        byte[] q = png(p, w, h, false);
        op("cut=1 1 3 2", q, "cut=1 1 3 2", 3, 2, ausschnitt(p, w, 1, 1, 3, 2));
        op("mirror", q, "mirror", 5, 4, gespiegelt(p, w, h));
        op("flip", q, "flip", 5, 4, gekippt(p, w, h));
        op("rotate=90", q, "rotate=90", 4, 5, gedreht90(p, w, h));
        op("rotate=-270 (= 90)", q, "rotate=-270", 4, 5, gedreht90(p, w, h));
        op("rotate=180 = flip mirror", q, "rotate=180", 5, 4, gespiegelt(gekippt(p, w, h), w, h));
        op("rotate=360", q, "rotate=360", 5, 4, p);
        op("gamma=1 und contrast=100", q, "gamma=1 contrast=100", 5, 4, p);
        op("contrast=0 255", q, "contrast=0 255", 5, 4, p);
        op("scale=2 (abtasten)", q, "scale=2", 10, 8, verdoppelt(p, w, h));
        op("scale=0.5 (Flaechenmittel)", png(new int[] {0xFF000000, 0xFF0000FF, 0xFFFFFFFF, 0xFF00FF00}, 2, 2, false),
                "scale=0.5", 1, 1, new int[] {0xFF408080});
        op("maxScale=80 80 (5x4 -> 80x64)", q, "maxScale=80 80", 80, 64, null);
        op("maxScale=2 10 (5x4 -> 2x2)", q, "maxScale=2 10", 2, 2, null);
        op("fixedScale=7 3", q, "fixedScale=7 3", 7, 3, null);
        op("xScale=2", q, "xScale=2", 10, 4, null);
        op("rotate=45 (Groesse)", png(new int[100 * 50], 100, 50, false), "rotate=45", 107, 107, null);
        int[] t = {0x00000000, 0x80FF0000, 0xFF00FF00, 0x00FFFFFF};
        op("transparencyFillColor=blue", png(t, 2, 2, true), "transparencyFillColor=blue", 2, 2,
                new int[] {0xFF0000FF, 0xFF80007F, 0xFF00FF00, 0xFF0000FF});
        op("sharpen auf Flaeche ohne Wirkung", png(new int[] {0xFF808080, 0xFF808080, 0xFF808080, 0xFF808080}, 2, 2,
                false), "sharpen=2 \"3.5\"", 2, 2, new int[] {0xFF808080, 0xFF808080, 0xFF808080, 0xFF808080});
        op("contentFormat=monochrome quantize=threshold 128", png(new int[] {0xFF7F7F7F, 0xFF808080}, 2, 1, false),
                "fileFormat=PNGF contentFormat=monochrome quantize=threshold 128", 2, 1,
                new int[] {0xFF000000, 0xFFFFFFFF});
        op("grayscale (contentFormat=8bitgray)", png(new int[] {0xFFFF0000, 0xFF00FF00, 0xFF0000FF}, 3, 1, false),
                "contentFormat=8bitgray", 3, 1, new int[] {0xFF4C4C4C, 0xFF969696, 0xFF1D1D1D});
        int[] bunt = {0xFFFF0000, 0xFF00FF00, 0xFF0000FF};
        int[] buntGrau = {0xFF4C4C4C, 0xFF969696, 0xFF1D1D1D};
        op("grayscale nach PPMF (RGB mit grauen Pixeln)", png(bunt, 3, 1, false),
                "fileFormat=PPMF contentFormat=8bitgray", 3, 1, buntGrau);
        op("grayscale nach GIFF (graue Palette)", png(bunt, 3, 1, false),
                "fileFormat=GIFF contentFormat=8bitgray", 3, 1, buntGrau);
        // Seiten eines TIFF und Hinweise
        byte[] tiff = Werkstatt.bearbeiten(new ByteQuelle(q), null, "fileFormat=TIFF").daten;
        op("TIFF -> PNG ohne Hinweis", tiff, "fileFormat=PNGF", 5, 4, p);
        Werkstueck g = Werkstatt.bearbeiten(new ByteQuelle(q), null, "fileFormat=JFIF");
        pruefe("JFIF: Befehl kanonisch im Ergebnis", "fileFormat=JFIF".equals(g.ergebnis.wert("befehl")),
                String.valueOf(g.ergebnis.wert("befehl")));
    }

    // ------------------------------------------------- Wasserzeichen (5b)

    private static final int WEISS = 0xFFFFFFFF;

    private static int[] flaeche(int w, int h, int farbe) {
        int[] p = new int[w * h];
        java.util.Arrays.fill(p, farbe);
        return p;
    }

    /** Pixel eines Ergebnisses, gelesen mit ORDX. */
    private static int[] pixel(Werkstueck w) throws IOException {
        Sammler s = new Sammler(0);
        Ordx.analysieren(new ByteQuelle(w.daten), name(w), Optionen.standard().tiefe(Optionen.Tiefe.VOLL), s, null);
        return s.argb();
    }

    /** Rechteck der Pixel, die vom Hintergrund abweichen: x0, y0, x1, y1 (exklusiv) oder null. */
    private static int[] veraendert(int[] p, int w, int grund) {
        int x0 = Integer.MAX_VALUE;
        int y0 = Integer.MAX_VALUE;
        int x1 = -1;
        int y1 = -1;
        for (int i = 0; i < p.length; i++) {
            if (p[i] != grund) {
                int x = i % w;
                int y = i / w;
                x0 = Math.min(x0, x);
                y0 = Math.min(y0, y);
                x1 = Math.max(x1, x + 1);
                y1 = Math.max(y1, y + 1);
            }
        }
        return x1 < 0 ? null : new int[] {x0, y0, x1, y1};
    }

    private static Werkstueck text(byte[] q, String text, String... eig) {
        return Werkstatt.wasserzeichenText(new ByteQuelle(q), "q.png", text, String.join("\n", eig));
    }

    private static String codes(Ergebnis e) {
        StringBuilder h = new StringBuilder();
        for (Befund b : e.befunde()) {
            h.append(h.length() > 0 ? "," : "").append(b.code());
        }
        return h.toString();
    }

    private static void wasserzeichen() throws IOException {
        zeile("== Wasserzeichen (applyWatermark)");
        int w = 300;
        int h = 200;
        byte[] weiss = png(flaeche(w, h, WEISS), w, h, false);

        Werkstueck v = text(weiss, "ORDX \u00a9 2026");
        int[] p = pixel(v);
        int[] r = veraendert(p, w, WEISS);
        boolean nurBlauHalb = true;
        for (int x : p) {
            if (x != WEISS && (((x >> 16) & 0xFF) < 127 || ((x >> 8) & 0xFF) < 127 || (x & 0xFF) != 255)) {
                nurBlauHalb = false;
            }
        }
        pruefe("Vorgaben: blau, halb deckend, mittig, logging leer", r != null && nurBlauHalb
                && Math.abs((r[0] + r[2]) - w) <= 4 && Math.abs((r[1] + r[3]) - h) <= 4 && "".equals(
                v.ergebnis.wert("logging")) && ("TEXT font_name=Arial font_style=PLAIN font_size=30 text_color=blue"
                + " position=middlecenter transparency=0.5").equals(v.ergebnis.wert("wasserzeichen")),
                java.util.Arrays.toString(r) + " " + v.ergebnis.wert("wasserzeichen"));
        pruefe("Schrift: Arial -> Hershey Roman Simplex", "Hershey Roman Simplex".equals(v.ergebnis.wert("schrift")),
                String.valueOf(v.ergebnis.wert("schrift")));
        Werkstueck v2 = text(weiss, "ORDX \u00a9 2026");
        pruefe("gleiche Eingabe, gleiche Bytes", java.util.Arrays.equals(v.daten, v2.daten), "");

        Werkstueck d = text(weiss, "IIII", "text_color=red", "transparency=1", "font_size=60");
        boolean voll = false;
        for (int x : pixel(d)) {
            voll |= x == 0xFFFF0000;
        }
        pruefe("transparency=1: volle Deckung in der Strichmitte", voll, "");
        Werkstueck n = text(weiss, "unsichtbar", "transparency=0");
        pruefe("transparency=0: Bild unveraendert", veraendert(pixel(n), w, WEISS) == null, "");

        String[] pos = {"topleft", "topcenter", "topright", "middleleft", "middlecenter", "middleright", "bottomleft",
            "bottomcenter", "bottomright"};
        for (int i = 0; i < pos.length; i++) {
            int[] b = veraendert(pixel(text(weiss, "Pos", "position=" + pos[i], "font_size=20")), w, WEISS);
            int sx = (b[0] + b[2]) / 2 * 3 / w;
            int sy = (b[1] + b[3]) / 2 * 3 / h;
            pruefe("position=" + pos[i], sx == i % 3 && sy == i / 3, java.util.Arrays.toString(b));
        }
        int[] b = veraendert(pixel(text(weiss, "XY", "position_x=40", "position_y=30", "font_size=20")), w, WEISS);
        pruefe("position_x=40 position_y=30: linke obere Ecke des Rahmens", b[0] >= 40 && b[0] <= 46 && b[1] >= 30
                && b[1] <= 40, java.util.Arrays.toString(b));
        Werkstueck eins = text(weiss, "XY", "position_x=40");
        pruefe("nur position_x: ignoriert, logging und ORDX-0615", "ORDX-0615".equals(codes(eins.ergebnis))
                && String.valueOf(eins.ergebnis.wert("logging")).contains("together")
                && String.valueOf(eins.ergebnis.wert("wasserzeichen")).contains("position=middlecenter"),
                eins.ergebnis.wert("logging") + " " + codes(eins.ergebnis));
        Werkstueck rgb = text(weiss, "III", "text_color_red=10", "text_color_green=20", "text_color_blue=30",
                "text_color=red", "transparency=1", "font_size=60");
        boolean rgbVoll = false;
        for (int x : pixel(rgb)) {
            rgbVoll |= x == 0xFF0A141E;
        }
        pruefe("text_color_red/green/blue zu dritt gehen vor text_color", rgbVoll, "");
        Werkstueck zwei = text(weiss, "III", "text_color_red=10", "text_color_green=20");
        pruefe("text_color_red/green nur zu zweit: ignoriert", "ORDX-0615".equals(codes(zwei.ergebnis))
                && String.valueOf(zwei.ergebnis.wert("wasserzeichen")).contains("text_color=blue"), "");
        Werkstueck falsch = text(weiss, "x", "groesse=3", "font_style=fett", "font_size=0", "transparency=1.5",
                "position=oben", "text_color=lila", "width=-5", "font_size=5000");
        pruefe("unbekannte und ungueltige Eigenschaften: Vorgabe, je ein Hinweis (1000 px: gekuerzt)",
                codes(falsch.ergebnis).equals("ORDX-0615,ORDX-0615,ORDX-0615,ORDX-0615,ORDX-0615,ORDX-0615,"
                        + "ORDX-0615,ORDX-0615,ORDX-0616") && String.valueOf(falsch.ergebnis.wert("wasserzeichen")).startsWith(
                        "TEXT font_name=Arial font_style=PLAIN font_size=1000 text_color=blue position=middlecenter "
                        + "transparency=0.5"), codes(falsch.ergebnis) + " " + falsch.ergebnis.wert("wasserzeichen"));
        Werkstueck gross = text(weiss, "Text, der im kleinen Rahmen nicht ganz Platz hat und gekuerzt wird",
                "width=150", "height=60", "position_x=10", "position_y=10", "font_size=20");
        int[] gb = veraendert(pixel(gross), w, WEISS);
        pruefe("width/height: Umbruch, Kuerzung, nichts ausserhalb des Rahmens", gb != null && gb[0] >= 10
                && gb[1] >= 10 && gb[2] <= 160 && gb[3] <= 70 && "ORDX-0616".equals(codes(gross.ergebnis))
                && "WARNING: text is too long and truncated.".equals(gross.ergebnis.wert("logging")),
                java.util.Arrays.toString(gb) + " " + codes(gross.ergebnis));
        Werkstueck rand = text(weiss, "Rand", "position_x=250", "position_y=150", "font_size=60");
        pruefe("Text ueber den Bildrand: gekuerzt", "ORDX-0616".equals(codes(rand.ergebnis)), codes(rand.ergebnis));
        Werkstueck umlaut = text(weiss, "\u00c4\u00d6\u00dc\u00e4\u00f6\u00fc\u00df\u00a9\u00b0", "font_size=24");
        pruefe("Umlaute, sz, Copyright, Grad haben Glyphen", "".equals(codes(umlaut.ergebnis)), codes(umlaut.ergebnis));
        Werkstueck euro = text(weiss, "5 \u20ac", "font_size=24");
        pruefe("Zeichen ohne Glyphe: ? und ORDX-0617", "ORDX-0617".equals(codes(euro.ergebnis))
                && String.valueOf(euro.ergebnis.wert("logging")).contains("replaced"), codes(euro.ergebnis));
        String[][] stile = {{"font_style=bold"}, {"font_style=italic"}, {"font_name=Times New Roman"},
            {"font_name=Courier New"}};
        java.util.Set<String> verschieden = new java.util.HashSet<String>();
        for (String[] st : stile) {
            Werkstueck x = text(weiss, "Stil", st[0], "font_size=30", "position=topleft");
            int[] sb = veraendert(pixel(x), w, WEISS);
            verschieden.add(java.util.Arrays.toString(pixel(x)).hashCode() + "");
            pruefe("Schrift " + st[0] + ": im Rahmen oben links", sb != null && sb[0] >= 0 && sb[1] >= 0
                    && "".equals(codes(x.ergebnis)), java.util.Arrays.toString(sb) + " " + x.ergebnis.wert("schrift"));
        }
        pruefe("die vier Schriften zeichnen verschieden", verschieden.size() == 4, "");
        Werkstueck leer = text(weiss, "");
        pruefe("leerer Text -> ORDX-0609", leer.daten == null && leer.ergebnis.ersterFehler() != null
                && "ORDX-0609".equals(leer.ergebnis.ersterFehler().code()), String.valueOf(leer.ergebnis.befunde()));

        // Bild-Wasserzeichen: rotes Rechteck 20 x 10, deckend
        byte[] rot = png(flaeche(20, 10, 0xFFFF0000), 20, 10, false);
        Werkstueck bi = Werkstatt.wasserzeichenBild(new ByteQuelle(weiss), null, new ByteQuelle(rot), null,
                "position_x=5\ntransparency=1\nposition_y=7");
        int[] bp = pixel(bi);
        boolean genau = true;
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                boolean drin = x >= 5 && x < 25 && y >= 7 && y < 17;
                genau &= bp[y * w + x] == (drin ? 0xFFFF0000 : WEISS);
            }
        }
        pruefe("Bild: deckend an position_x/position_y, Pixel genau", genau && "".equals(codes(bi.ergebnis)),
                codes(bi.ergebnis));
        Werkstueck halb = Werkstatt.wasserzeichenBild(new ByteQuelle(weiss), null, new ByteQuelle(png(
                flaeche(4, 4, 0x80000000), 4, 4, true)), null, "position=topleft\ntransparency=1");
        // a = 128 * 256 / 255 = 128 -> (255 * 128 + 0 * 128 + 128) >> 8 = 128
        pruefe("Bild mit Alpha 128: gemischt nach Formel", pixel(halb)[0] == 0xFF808080,
                String.format(Locale.ROOT, "%08X", pixel(halb)[0]));
        int[] sb = veraendert(pixel(Werkstatt.wasserzeichenBild(new ByteQuelle(weiss), null, new ByteQuelle(rot),
                null, "width=60\nposition=topleft\ntransparency=1")), w, WEISS);
        pruefe("Bild: nur width -> Seitenverhaeltnis bleibt (60 x 30)", sb != null && sb[2] == 60 && sb[3] == 30,
                java.util.Arrays.toString(sb));
        Werkstueck ab = Werkstatt.wasserzeichenBild(new ByteQuelle(weiss), null, new ByteQuelle(rot), null,
                "position_x=290\nposition_y=195");
        pruefe("Bild ueber den Rand: abgeschnitten, ORDX-0618", "ORDX-0618".equals(codes(ab.ergebnis))
                && "WARNING: watermark image is clipped.".equals(ab.ergebnis.wert("logging")), codes(ab.ergebnis));
        Werkstueck fn = Werkstatt.wasserzeichenBild(new ByteQuelle(weiss), null, new ByteQuelle(rot), null,
                "font_size=20\ntext_color=red");
        pruefe("Bild: font_size und text_color gelten nicht", "ORDX-0615,ORDX-0615".equals(codes(fn.ergebnis)),
                codes(fn.ergebnis));
        Werkstueck kaputt = Werkstatt.wasserzeichenBild(new ByteQuelle(weiss), null, new ByteQuelle(
                "kein Bild".getBytes(StandardCharsets.US_ASCII)), null, null);
        pruefe("Wasserzeichenbild nicht lesbar: Befund mit Zusatz", kaputt.daten == null && kaputt.ergebnis
                .ersterFehler().text().startsWith("Wasserzeichenbild: "), String.valueOf(kaputt.ergebnis.befunde()));

        // Format, Inhalts- und Kompressionsformat der Quelle bleiben
        byte[] gif = Werkstatt.bearbeiten(new ByteQuelle(png(farbig(64, 48, false), 64, 48, false)), null,
                "fileFormat=GIFF compressionFormat=GIFLZW-INTERLACED").daten;
        Werkstueck g = text(gif, "GIF", "font_size=20");
        pruefe("GIF bleibt GIF mit Palette und Zeilensprung", "GIFF".equals(g.ergebnis.format().name())
                && "8BITLUTRGB".equals(g.ergebnis.wert("inhaltsformat"))
                && "GIFLZW-INTERLACED".equals(g.ergebnis.wert("kompression")), g.ergebnis.wert("inhaltsformat") + " "
                + g.ergebnis.wert("kompression"));
        byte[] pgm = Werkstatt.bearbeiten(new ByteQuelle(weiss), null, "fileFormat=PGMF contentFormat=8bitgray").daten;
        Werkstueck gr = text(pgm, "grau", "text_color=red", "transparency=1");
        pruefe("Graustufen bleiben grau (rot wird Grauwert)", "PGMF".equals(gr.ergebnis.format().name())
                && "8BITGRAYSCALE".equals(gr.ergebnis.wert("inhaltsformat")), String.valueOf(gr.ergebnis.wert(
                "inhaltsformat")));
        byte[] jpg = Werkstatt.bearbeiten(new ByteQuelle(weiss), null, "fileFormat=JFIF").daten;
        Werkstueck jj = text(jpg, "JPEG");
        pruefe("JPEG bleibt JPEG", "JFIF".equals(jj.ergebnis.format().name())
                && "JPEG".equals(jj.ergebnis.wert("kompression")), "");
    }

    // ---------------------------------------------------- Thumbnails (5b)

    private static void thumbnails() throws IOException {
        zeile("== Thumbnails (ORD_IMAGE.thumbnail, SI_GetThmbnl, SI_GetSizedThmbnl)");
        // ORD_IMAGE.thumbnail und SI_GetThmbnl sind maxScale=80 80, SI_GetSizedThmbnl(h, w) fixedScale=w h
        Object[][] f = {
            {"thumbnail 400x300 -> 80x60", 400, 300, "maxScale=80 80", 80, 60},
            {"thumbnail 300x400 -> 60x80", 300, 400, "maxScale=80 80", 60, 80},
            {"thumbnail 50x30 -> 80x48 (vergroessert wie maxScale)", 50, 30, "maxScale=80 80", 80, 48},
            {"thumbnail 80x80 bleibt", 80, 80, "maxScale=80 80", 80, 80},
            {"SI_GetSizedThmbnl(h=40, w=100) -> 100x40", 300, 200, "fixedScale=100 40", 100, 40},
        };
        for (Object[] x : f) {
            int w = (Integer) x[1];
            int h = (Integer) x[2];
            op((String) x[0], png(farbig(w, h, false), w, h, false), (String) x[3], (Integer) x[4], (Integer) x[5],
                    null);
        }
        Werkstueck t = Werkstatt.bearbeiten(new ByteQuelle(png(farbig(400, 300, false), 400, 300, false)), null,
                "maxScale=80 80");
        pruefe("thumbnail im Format der Quelle (PNGF)", "PNGF".equals(t.ergebnis.format().name()), "");
    }

    private static void op(String name, byte[] q, String befehl, int bw, int bh, int[] soll) throws IOException {
        Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(q), null, befehl);
        if (w.daten == null) {
            pruefe(name, false, "FEHLER " + w.ergebnis.befunde());
            return;
        }
        Sammler s = new Sammler(0);
        Ordx.analysieren(new ByteQuelle(w.daten), name(w), Optionen.standard().tiefe(Optionen.Tiefe.VOLL), s, null);
        int[] p = s.argb();
        boolean masse = Integer.valueOf(bw).equals(w.ergebnis.wert("breite")) && Integer.valueOf(bh).equals(
                w.ergebnis.wert("hoehe"));
        String abw = "";
        boolean gleich = true;
        if (soll != null) {
            for (int i = 0; i < Math.max(p.length, soll.length); i++) {
                if (i >= p.length || i >= soll.length || p[i] != soll[i]) {
                    gleich = false;
                    abw = i >= p.length || i >= soll.length ? "Laenge " + p.length
                            : String.format(Locale.ROOT, "Pixel %d: %08X statt %08X", i, p[i], soll[i]);
                    break;
                }
            }
        }
        pruefe(name, masse && gleich, w.ergebnis.wert("breite") + "x" + w.ergebnis.wert("hoehe") + " " + abw);
    }

    private static int[] ausschnitt(int[] p, int w, int x0, int y0, int bw, int bh) {
        int[] z = new int[bw * bh];
        for (int y = 0; y < bh; y++) {
            System.arraycopy(p, (y0 + y) * w + x0, z, y * bw, bw);
        }
        return z;
    }

    private static int[] gespiegelt(int[] p, int w, int h) {
        int[] z = new int[p.length];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                z[y * w + x] = p[y * w + w - 1 - x];
            }
        }
        return z;
    }

    private static int[] gekippt(int[] p, int w, int h) {
        int[] z = new int[p.length];
        for (int y = 0; y < h; y++) {
            System.arraycopy(p, (h - 1 - y) * w, z, y * w, w);
        }
        return z;
    }

    /** Im Uhrzeigersinn: Ziel (h-1-y, x) = Quelle (x, y); Zielbreite h. */
    private static int[] gedreht90(int[] p, int w, int h) {
        int[] z = new int[p.length];
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                z[x * h + (h - 1 - y)] = p[y * w + x];
            }
        }
        return z;
    }

    private static int[] verdoppelt(int[] p, int w, int h) {
        int[] z = new int[4 * p.length];
        for (int y = 0; y < 2 * h; y++) {
            for (int x = 0; x < 2 * w; x++) {
                z[y * 2 * w + x] = p[(y / 2) * w + x / 2];
            }
        }
        return z;
    }

    // ------------------------------------------------------------ Fehlerfaelle

    private static void fehlerfaelle() throws IOException {
        zeile("== Fehlerfaelle");
        byte[] q = png(farbig(20, 10, false), 20, 10, false);
        fehler("cut ausserhalb", q, "cut=10 5 20 20", "ORDX-0603");
        fehler("compressionQuality bei PNG", q, "compressionQuality=50", "ORDX-0604");
        fehler("compressionFormat passt nicht", q, "compressionFormat=SUNRLE", "ORDX-0604");
        fehler("BMPRLE mit RGB", q, "fileFormat=BMPF compressionFormat=BMPRLE", "ORDX-0604");
        fehler("page bei PNG", q, "page=1", "ORDX-0604");
        fehler("tiled bei PNG", q, "tiled", "ORDX-0604");
        fehler("scanlineOrder bei PNG", q, "scanlineOrder=normal", "ORDX-0604");
        fehler("RGBA in JFIF", q, "fileFormat=JFIF contentFormat=32bitrgba", "ORDX-0605");
        fehler("Palette A in GIF", q, "fileFormat=GIFF contentFormat=8bitlutrgba", "ORDX-0605");
        fehler("zu gross", q, "fixedScale=65535 65535", "ORDX-0607");
        fehler("kein Bild", "Moin".getBytes(StandardCharsets.US_ASCII), "scale=2", "ORDX-0104");
        fehler("leer", new byte[0], "scale=2", "ORDX-0101");
        byte[] kaputt = java.util.Arrays.copyOf(q, q.length - 20);
        fehler("abgeschnittenes PNG", kaputt, "scale=2", "ORDX-0204");
        Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(q), null, "fileFormat=TIFF");
        byte[] tiff2 = w.daten;
        fehler("page=1 bei einseitigem TIFF", tiff2, "page=1", "ORDX-0608");
    }

    private static void fehler(String name, byte[] q, String befehl, String code) {
        Werkstueck w = Werkstatt.bearbeiten(new ByteQuelle(q), null, befehl);
        Befund f = w.ergebnis.ersterFehler();
        pruefe(name + " -> " + code, w.daten == null && f != null && f.code().equals(code), String.valueOf(f));
    }

    // --------------------------------------------------------------- Hilfen

    /** Dateiname mit der Endung des Ergebnisformats (WBMP erkennt ORDX nur an der Endung). */
    private static String name(Werkstueck w) {
        Format f = w.ergebnis.format();
        return f == null ? null : "ergebnis." + f.endungen().get(0);
    }

    private static byte[] png(int[] p, int w, int h, boolean alpha) throws IOException {
        BufferedImage b = new BufferedImage(w, h, alpha ? BufferedImage.TYPE_INT_ARGB : BufferedImage.TYPE_INT_RGB);
        b.setRGB(0, 0, w, h, p, 0, w);
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        ImageIO.write(b, "png", o);
        return o.toByteArray();
    }

    private static byte[] pngGrau(int[] p, int w, int h) throws IOException {
        BufferedImage b = new BufferedImage(w, h, BufferedImage.TYPE_BYTE_GRAY);
        for (int y = 0; y < h; y++) {
            for (int x = 0; x < w; x++) {
                b.getRaster().setSample(x, y, 0, p[y * w + x] & 0xFF);
            }
        }
        ByteArrayOutputStream o = new ByteArrayOutputStream();
        ImageIO.write(b, "png", o);
        return o.toByteArray();
    }

    private static void pruefe(String name, boolean bestanden, String info) {
        if (bestanden) {
            ok++;
        } else {
            fehler++;
        }
        zeile(String.format(Locale.ROOT, "%-6s %-62s %s", bestanden ? "OK" : "FEHLER", name, bestanden ? ""
                : info));
    }

    private static void zeile(String s) {
        System.out.println(s);
        PROTOKOLL.append(s).append(System.lineSeparator());
    }
}
