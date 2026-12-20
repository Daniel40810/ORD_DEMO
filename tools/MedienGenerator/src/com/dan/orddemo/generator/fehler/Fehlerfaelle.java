package com.dan.orddemo.generator.fehler;

import java.io.IOException;
import java.nio.charset.Charset;
import java.util.Arrays;
import java.util.Map;
import java.util.Random;

import com.dan.orddemo.generator.FehlerAuftrag;

/**
 * Erzeugt die Fehlerfaelle aus ihren Quellen. Jeder Eingriff ist klein und
 * nachvollziehbar, damit die Erwartung im Manifest eindeutig ist.
 */
public final class Fehlerfaelle {

    private static final Charset ASCII = Charset.forName("US-ASCII");
    private static final Charset UTF8 = Charset.forName("UTF-8");

    private Fehlerfaelle() {
    }

    /**
     * @param quellen bereits erzeugte Medien, nach Kennung
     */
    public static byte[] erzeuge(FehlerAuftrag f, Map<String, byte[]> quellen) throws IOException {
        byte[] q = f.getQuelle() == null ? null : quellen.get(f.getQuelle());
        if (f.getQuelle() != null && q == null) {
            throw new IOException(f.getId() + ": Quelle fehlt: " + f.getQuelle());
        }
        switch (f.getEingriff()) {
            case LEER:
                return new byte[0];
            case KOPIE:
                return q.clone();
            case ABSCHNEIDEN:
                return Arrays.copyOf(q, (int) (q.length * f.getWert()));
            case KOPF:
                return Arrays.copyOf(q, (int) f.getWert());
            case ZUFALL:
                return zufall(f);
            case TEXT:
                return ("Dies ist kein PDF.\n\nDiese Textdatei traegt absichtlich die Endung .pdf. "
                        + "Ein Leser muss am Inhalt erkennen, dass die PDF-Signatur am Dateianfang fehlt.\n\n"
                        + "Fehlerfall " + f.getId() + " - K\u00fcstenarchiv ORD_DEMO\n").getBytes(UTF8);
            case PNG_PRUEFSUMME:
                return pngPruefsumme(q);
            case BMP_HOEHE:
                return bmpHoehe(q);
            case AIFF_UNGERADE:
                return aiffUngerade(q);
            case AVI_OHNE_INDEX:
                return aviOhneIndex(q);
            case PDF_OHNE_XREF:
                return pdfOhneXref(q);
            case MOV_VERWEIS:
                return movVerweis(q);
            case AIFF_OHNE_SSND:
                return aiffOhneSsnd(q);
            case AU_VERSATZ:
                return auVersatz(q);
            default:
                return xmlKaputt(q);
        }
    }

    private static byte[] zufall(FehlerAuftrag f) {
        byte[] b = new byte[(int) f.getWert()];
        new Random(f.getStartwert()).nextBytes(b);
        b[0] = 0x5A;     // sicher keine bekannte Signatur (JPEG FF, PNG 89, GIF 47, BMP 42, TIFF 49/4D ...)
        b[1] = 0x11;
        return b;
    }

    /** Veraendert ein Byte mitten im ersten IDAT-Block; die gespeicherte CRC bleibt. */
    private static byte[] pngPruefsumme(byte[] q) throws IOException {
        byte[] b = q.clone();
        int pos = 8;
        while (pos + 8 <= b.length) {
            int laenge = int32be(b, pos);
            String typ = new String(b, pos + 4, 4, ASCII);
            if ("IDAT".equals(typ)) {
                int ziel = pos + 8 + laenge / 2;
                b[ziel] = (byte) (b[ziel] ^ 0x55);
                return b;
            }
            pos += 12 + laenge;
        }
        throw new IOException("Kein IDAT gefunden");
    }

    /** Verdoppelt die Hoehe im BITMAPINFOHEADER (Versatz 22). */
    private static byte[] bmpHoehe(byte[] q) throws IOException {
        if (q[0] != 'B' || q[1] != 'M') {
            throw new IOException("Kein BMP");
        }
        byte[] b = q.clone();
        int hoehe = int32le(b, 22);
        int neu = hoehe * 2;
        b[22] = (byte) neu;
        b[23] = (byte) (neu >> 8);
        b[24] = (byte) (neu >> 16);
        b[25] = (byte) (neu >> 24);
        return b;
    }

    /** Baut die AIFF-Bloecke neu, NAME mit ungerader Laenge und nicht mitgezaehltem Fuellbyte. */
    private static byte[] aiffUngerade(byte[] q) throws IOException {
        if (!"FORM".equals(new String(q, 0, 4, ASCII)) || !"AIFF".equals(new String(q, 8, 4, ASCII))) {
            throw new IOException("Kein AIFF");
        }
        java.io.ByteArrayOutputStream form = new java.io.ByteArrayOutputStream();
        form.write(q, 8, 4);
        int pos = 12;
        while (pos + 8 <= q.length) {
            String typ = new String(q, pos, 4, ASCII);
            int laenge = int32be(q, pos + 4);
            byte[] inhalt = Arrays.copyOfRange(q, pos + 8, pos + 8 + laenge);
            if ("NAME".equals(typ)) {
                inhalt = "Grenzfall: ungerader NAME-Block".getBytes(ASCII);   // 31 Zeichen
            }
            form.write(q, pos, 4);
            schreibe32be(form, inhalt.length);
            form.write(inhalt, 0, inhalt.length);
            if ((inhalt.length & 1) != 0) {
                form.write(0);
            }
            pos += 8 + laenge + (laenge & 1);
        }
        byte[] f = form.toByteArray();
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        out.write(q, 0, 4);
        schreibe32be(out, f.length);
        out.write(f, 0, f.length);
        return out.toByteArray();
    }

    /** Schneidet ein AVI direkt vor dem idx1-Block ab; die RIFF-Laenge bleibt unveraendert. */
    private static byte[] aviOhneIndex(byte[] q) throws IOException {
        int pos = 12;
        while (pos + 8 <= q.length) {
            String typ = new String(q, pos, 4, ASCII);
            int laenge = int32le(q, pos + 4);
            if ("idx1".equals(typ)) {
                return Arrays.copyOf(q, pos);
            }
            pos += 8 + laenge + (laenge & 1);
        }
        throw new IOException("Kein idx1 gefunden");
    }

    /** Schneidet ein PDF direkt vor der Querverweistabelle ab: alle Objekte bleiben, xref/trailer fehlen. */
    private static byte[] pdfOhneXref(byte[] q) throws IOException {
        String t = new String(q, Charset.forName("ISO-8859-1"));
        int pos = t.lastIndexOf("\nxref\n");
        if (pos < 0) {
            throw new IOException("Keine Querverweistabelle gefunden");
        }
        return Arrays.copyOf(q, pos + 1);
    }

    /** Setzt den letzten Eintrag in stco hinter das Dateiende (+4096). */
    private static byte[] movVerweis(byte[] q) throws IOException {
        byte[] b = q.clone();
        String t = new String(b, Charset.forName("ISO-8859-1"));
        int pos = t.indexOf("stco");
        if (pos < 4) {
            throw new IOException("Kein stco gefunden");
        }
        int anzahl = int32be(b, pos + 8);
        int letzter = pos + 12 + 4 * (anzahl - 1);
        schreibe32be(b, letzter, b.length + 4096);
        return b;
    }

    /** Laesst den SSND-Block weg; die FORM-Laenge wird angepasst, COMM bleibt. */
    private static byte[] aiffOhneSsnd(byte[] q) throws IOException {
        if (!"FORM".equals(new String(q, 0, 4, ASCII)) || !"AIFF".equals(new String(q, 8, 4, ASCII))) {
            throw new IOException("Kein AIFF");
        }
        java.io.ByteArrayOutputStream form = new java.io.ByteArrayOutputStream();
        form.write(q, 8, 4);
        int pos = 12;
        boolean gefunden = false;
        while (pos + 8 <= q.length) {
            String typ = new String(q, pos, 4, ASCII);
            int laenge = int32be(q, pos + 4);
            int ganz = 8 + laenge + (laenge & 1);
            if ("SSND".equals(typ)) {
                gefunden = true;
            } else {
                form.write(q, pos, Math.min(ganz, q.length - pos));
            }
            pos += ganz;
        }
        if (!gefunden) {
            throw new IOException("Kein SSND gefunden");
        }
        byte[] f = form.toByteArray();
        java.io.ByteArrayOutputStream out = new java.io.ByteArrayOutputStream();
        out.write(q, 0, 4);
        schreibe32be(out, f.length);
        out.write(f, 0, f.length);
        return out.toByteArray();
    }

    /** AU: Datenversatz (Kopflaenge) = Dateilaenge + 64. */
    private static byte[] auVersatz(byte[] q) throws IOException {
        if (!".snd".equals(new String(q, 0, 4, ASCII))) {
            throw new IOException("Kein AU");
        }
        byte[] b = q.clone();
        schreibe32be(b, 4, b.length + 64);
        return b;
    }

    /** XML: entfernt das erste schliessende hinweis-Element - nicht mehr wohlgeformt. */
    private static byte[] xmlKaputt(byte[] q) throws IOException {
        String t = new String(q, UTF8);
        String ende = "</hinweis>";
        int pos = t.indexOf(ende);
        if (pos < 0) {
            throw new IOException("Kein </hinweis> gefunden");
        }
        return (t.substring(0, pos) + t.substring(pos + ende.length())).getBytes(UTF8);
    }

    private static void schreibe32be(byte[] b, int p, int v) {
        b[p] = (byte) (v >>> 24);
        b[p + 1] = (byte) (v >>> 16);
        b[p + 2] = (byte) (v >>> 8);
        b[p + 3] = (byte) v;
    }

    private static int int32be(byte[] b, int p) {
        return ((b[p] & 0xFF) << 24) | ((b[p + 1] & 0xFF) << 16) | ((b[p + 2] & 0xFF) << 8) | (b[p + 3] & 0xFF);
    }

    private static int int32le(byte[] b, int p) {
        return (b[p] & 0xFF) | ((b[p + 1] & 0xFF) << 8) | ((b[p + 2] & 0xFF) << 16) | ((b[p + 3] & 0xFF) << 24);
    }

    private static void schreibe32be(java.io.ByteArrayOutputStream o, int v) {
        o.write(v >>> 24);
        o.write(v >>> 16);
        o.write(v >>> 8);
        o.write(v);
    }
}
