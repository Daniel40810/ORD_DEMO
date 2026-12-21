package com.dan.ordx.bearbeitung;

import com.dan.ordx.quelle.Senke;
import java.io.IOException;

/**
 * Nimmt die Pixel eines Bildes als Zeilen auf (RGBA, 8 Bit je Kanal, Zeilen
 * von oben) und legt sie als ARGB-Feld ab - der Weg der Bildleser in die
 * Bildwerkstatt. Anders als die Senken der Pruefsumme nimmt sie auch JPEG
 * und eine beliebige Seite eines TIFF.
 *
 * Jeder Aufruf von schreiben ist eine Zeile (so rufen alle Leser die Senke
 * auf); die Breite ergibt sich aus der ersten Zeile. Fertig ist das Bild,
 * wenn der Leser die Pruefsumme abfragt (Bildkontext.pixelEnde); bricht er
 * ab, verwirft er alles.
 */
final class RasterSenke extends Senke {

    private final int seite;
    private int breite = -1;
    private int hoehe;
    private int[] argb = new int[0];
    private boolean fertig;
    private boolean zuGross;

    RasterSenke(int seite) {
        this.seite = seite;
    }

    @Override
    public void schreiben(byte[] b, int off, int len) throws IOException {
        if (len % 4 != 0 || breite >= 0 && len != 4 * breite) {
            throw new IOException("Zeile mit " + len + " Byte passt nicht zur Breite " + breite);
        }
        if (breite < 0) {
            breite = len / 4;
        }
        long noetig = (long) (hoehe + 1) * breite;
        if (noetig > Rasterbild.MAX_PIXEL) {
            zuGross = true;
            throw new IOException("mehr als " + Rasterbild.MAX_PIXEL + " Pixel");
        }
        if (noetig > argb.length) {
            int neu = (int) Math.min(Rasterbild.MAX_PIXEL, Math.max(noetig, Math.max(256L * breite, 2L * argb.length)));
            argb = java.util.Arrays.copyOf(argb, neu);
        }
        int z = hoehe * breite;
        for (int x = 0; x < breite; x++) {
            int p = off + 4 * x;
            argb[z + x] = (b[p + 3] & 0xFF) << 24 | (b[p] & 0xFF) << 16 | (b[p + 1] & 0xFF) << 8 | (b[p + 2] & 0xFF);
        }
        hoehe++;
    }

    @Override
    public void verwerfen() {
        breite = -1;
        hoehe = 0;
        argb = new int[0];
        fertig = false;
    }

    /** Der Leser ist am Ende des Bildes: das Raster ist vollstaendig. */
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

    boolean fertig() {
        return fertig && breite > 0 && hoehe > 0;
    }

    /** Hat das Bild mehr Pixel als Rasterbild.MAX_PIXEL? Dann brach der Leser ab. */
    boolean zuGross() {
        return zuGross;
    }

    int breite() {
        return breite;
    }

    int hoehe() {
        return hoehe;
    }

    /** Das Feld in genau der Groesse des Bildes. */
    int[] argb() {
        int n = breite * hoehe;
        return argb.length == n ? argb : java.util.Arrays.copyOf(argb, n);
    }
}
