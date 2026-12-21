package com.dan.ordx.ton;

import com.dan.ordx.Ergebnis;
import java.util.ArrayList;
import java.util.List;

/**
 * Liest einen LIST/INFO-Block (WAV und AVI): Unterbloecke mit Kennung,
 * Laenge und nullterminiertem Text. Der Zeichensatz gilt fuer alle Felder
 * (Feldtext; ohne Byte ueber 0x7F: ISO-8859-1 laut RIFF-Spezifikation).
 */
public final class RiffInfo {

    public static final String QUELLE = "RIFF-INFO";

    private static final String[][] NAMEN = {
        {"INAM", "titel"}, {"IART", "kuenstler"}, {"IPRD", "album"}, {"ICMT", "kommentar"},
        {"ICRD", "datum"}, {"IKEY", "schlagworte"}, {"ICOP", "rechte"}, {"ISFT", "software"},
        {"IGNR", "genre"}, {"ISBJ", "thema"}, {"ISRC", "quelle"}, {"IENG", "ingenieur"},
        {"ITCH", "techniker"}, {"ILNG", "sprache"}, {"IMED", "medium"}, {"ICMS", "auftraggeber"},
        {"ISRF", "quellform"}, {"IDIT", "digitalisiert"}, {"ITRK", "titelnummer"}, {"IPRT", "teil"}
    };

    /** Ergebnis des Lesens: Zeichensatz der Felder, Anzahl, Problem (oder null). */
    public static final class Info {
        public final String zeichensatz;
        public final int felder;
        public final String problem;

        Info(String zeichensatz, int felder, String problem) {
            this.zeichensatz = zeichensatz;
            this.felder = felder;
            this.problem = problem;
        }
    }

    private RiffInfo() {
    }

    /**
     * Meldet die Felder eines LIST/INFO-Blocks an den Beobachter (ab 0.4.1):
     * b wie bei lesen (ab off das erste Feld), basis = Lage von b[0] in der Datei.
     */
    public static void bloecke(Ergebnis e, byte[] b, int off, long basis, int ebene) {
        if (!e.beobachtet()) {
            return;
        }
        List<byte[]> texte = new ArrayList<byte[]>();
        List<int[]> felder = new ArrayList<int[]>();
        int p = off;
        while (p + 8 <= b.length && kennung(b, p)) {
            long len = (b[p + 4] & 0xFFL) | (b[p + 5] & 0xFFL) << 8 | (b[p + 6] & 0xFFL) << 16
                       | (b[p + 7] & 0xFFL) << 24;
            int vorhanden = (int) Math.min(len, b.length - p - 8);
            felder.add(new int[] {p, (int) Math.min(len, Integer.MAX_VALUE), vorhanden});
            byte[] t = new byte[vorhanden];
            System.arraycopy(b, p + 8, t, 0, vorhanden);
            texte.add(t);
            if (p + 8 + len > b.length) {
                break;
            }
            p += 8 + (int) len + (int) (len & 1);
        }
        String zs = Feldtext.erkennen(texte, "ISO-8859-1");
        for (int[] f : felder) {
            String id = new String(b, f[0], 4, java.nio.charset.StandardCharsets.ISO_8859_1);
            String text = Feldtext.dekodieren(b, f[0] + 8, f[2], zs);
            String n = name(id);
            if (text.length() > 60) {
                text = text.substring(0, 60) + "\u2026";
            }
            e.block(ebene, id, basis + f[0], 8L + f[1], 8, (n == null ? "" : n + ": ") + text);
        }
    }

    static String name(String id) {
        for (String[] n : NAMEN) {
            if (n[0].equals(id)) {
                return n[1];
            }
        }
        return null;
    }

    private static boolean kennung(byte[] b, int p) {
        if (p + 4 > b.length) {
            return false;
        }
        for (int i = 0; i < 4; i++) {
            int c = b[p + i] & 0xFF;
            if (c < 0x20 || c > 0x7E) {
                return false;
            }
        }
        return true;
    }

    /**
     * Liest die Felder ab off (erstes Byte nach "INFO") bis zum Ende von b und
     * traegt sie ins Ergebnis ein.
     *
     * Reicht ein Feld ueber das Blockende, zaehlen die Felder davor; das
     * Problem steht in Info.problem (fuer einen Befund des Aufrufers).
     */
    public static Info lesen(byte[] b, int off, Ergebnis e) {
        List<int[]> felder = new ArrayList<int[]>();
        List<byte[]> texte = new ArrayList<byte[]>();
        String problem = null;
        int p = off;
        while (p + 8 <= b.length) {
            if (!kennung(b, p)) {
                problem = "unlesbare Kennung an Stelle " + p;
                break;
            }
            long len = (b[p + 4] & 0xFFL) | (b[p + 5] & 0xFFL) << 8 | (b[p + 6] & 0xFFL) << 16
                       | (b[p + 7] & 0xFFL) << 24;
            if (p + 8 + len > b.length) {
                problem = "Feld " + new String(b, p, 4, java.nio.charset.StandardCharsets.ISO_8859_1)
                          + " reicht ueber das Ende von INFO";
                break;
            }
            felder.add(new int[] {p, (int) len});
            byte[] t = new byte[(int) len];
            System.arraycopy(b, p + 8, t, 0, (int) len);
            texte.add(t);
            p += 8 + (int) len + (int) (len & 1);
        }
        String zs = Feldtext.erkennen(texte, "ISO-8859-1");
        for (int i = 0; i < felder.size(); i++) {
            int[] f = felder.get(i);
            String id = new String(b, f[0], 4, java.nio.charset.StandardCharsets.ISO_8859_1);
            String text = Feldtext.dekodieren(b, f[0] + 8, f[1], zs);
            if (!text.isEmpty()) {
                e.metadatum(QUELLE, id, name(id), text);
            }
        }
        return new Info(zs, felder.size(), problem);
    }
}
