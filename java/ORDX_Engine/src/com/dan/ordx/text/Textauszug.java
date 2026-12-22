package com.dan.ordx.text;

import com.dan.ordx.Art;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Stufe;
import com.dan.ordx.dokument.DokumentLeser;
import com.dan.ordx.dokument.PdfText;
import com.dan.ordx.erkennung.Erkennung;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;

/**
 * Der sichtbare Text eines Dokuments (ab 0.7.1), fuer den Volltext: TXT, CSV,
 * HTML, RTF, XML, GPX und PDF. Wirft nie: Fehler stehen als Befund im
 * Ergebnis, der Text ist dann null.
 *
 * Das Ergebnis ist die Analyse des Dokuments (Zeichensatz, Sprache, Seiten,
 * Befunde wie bei Ordx.analysieren), dazu text_zeichen (UTF-16-Einheiten, so
 * zaehlt auch DBMS_LOB.GETLENGTH in einer Unicode-Datenbank) und text_woerter
 * (Folgen von Buchstaben und Ziffern, wie im Manifest des Generators).
 *
 * Der Text ist bereinigt: Zeilen enden mit LF und ohne Leerraum, hoechstens
 * eine Leerzeile hintereinander, geschuetzte Leerzeichen sind Leerzeichen,
 * weiche Trennstriche fallen weg, Ligaturen sind aufgeloest (sonst faende
 * niemand das "fi" in "Schiff"), Steuerzeichen gibt es nicht.
 */
public final class Textauszug {

    /** Groessere Dokumente liest ORDX nicht als Text (Speicher der Sitzung). */
    static final long MAX_BYTE = 64L * 1024 * 1024;

    private static final String[] LIGATUREN = {"ff", "fi", "fl", "ffi", "ffl", "st", "st"};

    /** Ergebnis und Text. */
    public static final class Lesung {
        public final Ergebnis ergebnis;
        /** null, wenn das Ergebnis den Status FEHLER hat. */
        public final String text;

        Lesung(Ergebnis ergebnis, String text) {
            this.ergebnis = ergebnis;
            this.text = text;
        }
    }

    private Textauszug() {
    }

    /** @param name Dateiname fuer die Endungspruefung oder null */
    public static Lesung lesen(Quelle q, String name) {
        Ergebnis e = new Ergebnis();
        String t = null;
        try {
            Erkennung.erkennen(q, name, e);
            Format f = e.format();
            if (f == null) {
                return new Lesung(e, null);
            }
            if (e.art() != Art.DOKUMENT) {
                e.befund(Meldung.KEIN_TEXT, "Inhalt ist " + e.art() + " (" + f + "), Text haben nur Dokumente");
                return new Lesung(e, null);
            }
            DokumentLeser.lesen(q, e, Optionen.standard());
            if (e.status() == Stufe.FEHLER) {
                return new Lesung(e, null);
            }
            if (q.laenge() > MAX_BYTE) {
                e.befund(Meldung.KEIN_TEXT, "Dokument zu gross (" + q.laenge() + " Byte, hoechstens " + MAX_BYTE + ")");
                return new Lesung(e, null);
            }
            t = roh(q, e, f);
            if (t == null) {
                return new Lesung(e, null);
            }
            t = bereinigen(t);
            e.wert("text_zeichen", t.length());
            e.wert("text_woerter", woerter(t));
            if (t.isEmpty()) {
                e.befund(Meldung.TEXT_LEER, f == Format.PDF ? " (PDF vielleicht nur mit Bildern)" : "");
            }
        } catch (IOException x) {
            e.befund(Meldung.LESEFEHLER, x.getClass().getSimpleName() + ": " + x.getMessage());
            t = null;
        } catch (OutOfMemoryError x) {
            e.befund(Meldung.KEIN_TEXT, "Speicher der Java-Sitzung reicht nicht");
            t = null;
        } catch (RuntimeException x) {
            e.befund(Meldung.INTERN, x.getClass().getSimpleName() + (x.getMessage() == null ? "" : ": "
                                                                       + x.getMessage()));
            t = null;
        }
        return new Lesung(e, t);
    }

    private static String roh(Quelle q, Ergebnis e, Format f) throws IOException {
        if (f == Format.PDF) {
            return PdfText.lesen(q, e);
        }
        byte[] b = q.bytes(0, (int) q.laenge());
        if (f == Format.RTF) {
            return Rtftext.lesen(b);
        }
        String t = new String(b, Textkodierung.aus(e.wert("zeichensatz")));
        if (t.length() > 0 && t.charAt(0) == 0xFEFF) {
            t = t.substring(1);
        }
        if (f == Format.HTML) {
            return Markuptext.lesen(t, Markuptext.HTML);
        }
        if (f == Format.XML) {
            return Markuptext.lesen(t, Markuptext.XML);
        }
        if (f == Format.GPX) {
            return Markuptext.lesen(t, Markuptext.GPX);
        }
        return f == Format.CSV ? csv(t) : t;
    }

    // ----------------------------------------------------------------- CSV

    /** Felder ohne Anfuehrungszeichen, mit Tabulator getrennt; ein Umbruch im Feld wird ein Leerzeichen. */
    static String csv(String t) {
        char trenner = trenner(t);
        StringBuilder sb = new StringBuilder(t.length());
        boolean zitat = false;
        boolean feldanfang = true;
        for (int i = 0; i < t.length(); i++) {
            char c = t.charAt(i);
            if (zitat) {
                if (c == '"') {
                    if (i + 1 < t.length() && t.charAt(i + 1) == '"') {
                        sb.append('"');
                        i++;
                    } else {
                        zitat = false;
                    }
                } else {
                    sb.append(c == '\n' || c == '\r' ? ' ' : c);
                }
            } else if (c == '"' && feldanfang) {
                zitat = true;
                feldanfang = false;
            } else if (c == trenner) {
                sb.append('\t');
                feldanfang = true;
            } else {
                sb.append(c);
                feldanfang = c == '\n' || c == '\r';
            }
        }
        return sb.toString();
    }

    /** Das haeufigste der ueblichen Trennzeichen in der ersten Zeile, ausserhalb von Anfuehrungszeichen. */
    private static char trenner(String t) {
        String kandidaten = ";,\t|";
        int[] zahl = new int[kandidaten.length()];
        boolean zitat = false;
        for (int i = 0; i < t.length(); i++) {
            char c = t.charAt(i);
            if (c == '"') {
                zitat = !zitat;
            } else if (!zitat && c == '\n') {
                break;
            } else if (!zitat && kandidaten.indexOf(c) >= 0) {
                zahl[kandidaten.indexOf(c)]++;
            }
        }
        int bester = 0;
        for (int k = 1; k < zahl.length; k++) {
            if (zahl[k] > zahl[bester]) {
                bester = k;
            }
        }
        return kandidaten.charAt(bester);
    }

    // ----------------------------------------------------------- Bereinigen

    static String bereinigen(String t) {
        StringBuilder sb = new StringBuilder(t.length());
        int leerzeilen = 0;
        int n = t.length();
        for (int i = 0; i < n; i++) {
            char c = t.charAt(i);
            if (c == '\r' && i + 1 < n && t.charAt(i + 1) == '\n') {
                continue;
            }
            if (c == '\n' || c == '\r' || c == 0x0C || c == 0x0B || c == 0x85 || c == 0x2028
                    || c == 0x2029) {
                int k = sb.length();
                while (k > 0 && (sb.charAt(k - 1) == ' ' || sb.charAt(k - 1) == '\t')) {
                    k--;
                }
                sb.setLength(k);
                leerzeilen = k > 0 && sb.charAt(k - 1) == '\n' ? leerzeilen + 1 : 0;
                if (k > 0 && leerzeilen <= 1) {
                    sb.append('\n');
                }
            } else if (c == 0xAD || c == 0xFEFF || c == 0x200B || c == 0x2060) {
                continue;                  // unsichtbar: weicher Trennstrich, BOM, Leerzeichen ohne Breite
            } else if (c == '\t') {
                sb.append(c);
            } else if (c < ' ' || c >= 0x7F && c < 0xA0 || c == 0xA0 || c == 0x202F || c >= 0x2000
                       && c <= 0x200A) {
                sb.append(' ');
            } else if (c >= 0xFB00 && c <= 0xFB06) {
                sb.append(LIGATUREN[c - 0xFB00]);
            } else if (Character.isHighSurrogate(c)) {
                if (i + 1 < n && Character.isLowSurrogate(t.charAt(i + 1))) {
                    sb.append(c).append(t.charAt(++i));
                } else {
                    sb.append('\ufffd');
                }
            } else if (Character.isLowSurrogate(c) || c >= 0xFFFE) {
                sb.append('\ufffd');
            } else {
                sb.append(c);
            }
        }
        return sb.toString().trim();
    }

    /** Folgen von Buchstaben und Ziffern. */
    public static int woerter(String t) {
        int zahl = 0;
        boolean imWort = false;
        for (int i = 0; i < t.length();) {
            int c = t.codePointAt(i);
            i += Character.charCount(c);
            boolean w = Character.isLetterOrDigit(c);
            if (w && !imWort) {
                zahl++;
            }
            imWort = w;
        }
        return zahl;
    }
}
