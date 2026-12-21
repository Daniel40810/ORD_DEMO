package com.dan.ordx.ton;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.Runden;
import com.dan.ordx.quelle.Leser;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.IOException;
import java.util.ArrayList;
import java.util.List;

/**
 * Gemeinsamer Zustand beim Lesen eines Klangs: Quelle, Ergebnis, Pruefumfang
 * und die gefundenen Eigenschaften. abschliessen() schreibt sie in fester
 * Reihenfolge ins Ergebnis (Schluessel wie im Manifest) - auch nach einem
 * Abbruch, damit ORD_Studio zeigen kann, wie weit das Lesen kam.
 *
 * Dauer: einzelwerte * 1000 / abtastrate, auf ms gerundet (dauer_ms); daraus
 * dauer_s fuer ORDAudio.audioDuration (ganze Sekunden, kaufmaennisch gerundet).
 */
final class Tonkontext {

    final Quelle q;
    final long n;
    final Ergebnis e;
    final boolean voll;
    private final Senke senke;

    boolean kopfGelesen;

    String kodierung;
    String kompression;
    Integer kanaele;
    Long abtastrate;
    Integer bits;
    Long einzelwerte;
    String metadaten;
    String zeichensatz;

    /** Lage der Tondaten (vorhandene Byte) und ihre Darstellung; KEINE = nicht dekodierbar. */
    long datenStart = -1;
    long datenLaenge;
    int darstellung;
    String ohneDekoder;

    /** Texte fuer die Zeichensatzbestimmung (AU, AIFF). */
    final List<byte[]> texte = new ArrayList<byte[]>();
    /** Textfelder (Kennung, Name, Byte), eingetragen, sobald der Zeichensatz feststeht (AIFF). */
    final List<Object[]> textfelder = new ArrayList<Object[]>();

    Tonkontext(Quelle q, Ergebnis e, boolean voll, Senke senke) throws IOException {
        this.q = q;
        this.n = q.laenge();
        this.e = e;
        this.voll = voll;
        this.senke = senke;
    }

    Leser leser() throws IOException {
        return new Leser(q);
    }

    void befund(Meldung m, Object... werte) {
        e.befund(m, werte);
    }

    /** Befund an einer Stelle (ab 0.4.1; die Stelle sieht nur der Beobachter). */
    void befundBei(long stelle, Meldung m, Object... werte) {
        e.befundBei(stelle, m, werte);
    }

    /** Wird der Aufbau beobachtet (ab 0.4.1)? */
    boolean beobachtet() {
        return e.beobachtet();
    }

    /** Ein Block fuer den Beobachter (siehe com.dan.ordx.Beobachter). */
    void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        e.block(ebene, kennung, versatz, laenge, kopf, text);
    }

    /** Daten hinter dem Ende des Containers: Block und Hinweis an ihrer Stelle. */
    void rest(long ende) {
        if (e.beobachtet()) {
            e.block(0, "Rest", ende, n - ende, 0, "Daten nach dem Ende des Containers");
        }
        e.befundBei(ende, Meldung.TON_NACH_ENDE, n - ende);
    }

    /** Vier Byte an Stelle p sind eine lesbare Kennung (FourCC)? */
    boolean kennung(long p) throws IOException {
        if (p < 0 || p + 4 > n) {
            return false;
        }
        byte[] b = q.bytes(p, 4);
        for (byte x : b) {
            int c = x & 0xFF;
            if (c < 0x20 || c > 0x7E) {
                return false;
            }
        }
        return true;
    }

    /**
     * Naechster Block nach einem Block ungerader Laenge: normalerweise mit
     * Fuellbyte. Fehlt das Fuellbyte (die Kennung steht ein Byte frueher),
     * wird das toleriert und als Hinweis vermerkt.
     */
    long naechster(long daten, long len, long ende, String id) throws IOException {
        long mit = daten + len + (len & 1);
        if ((len & 1) == 1 && mit + 8 <= ende && !kennung(mit) && kennung(daten + len)) {
            befundBei(daten + len, Meldung.TON_KOPF_ABWEICHUNG, "Fuellbyte nach Block '" + id.trim()
                      + "' fehlt (toleriert)");
            return daten + len;
        }
        return mit;
    }

    /** VOLL: Tondaten dekodieren und die Ton-Pruefsumme bilden. */
    void dekodieren() throws IOException {
        if (!voll || datenStart < 0) {
            return;
        }
        if (darstellung == Abtastwerte.KEINE) {
            befund(Meldung.TON_NICHT_DEKODIERT, ohneDekoder != null ? ohneDekoder
                   : "Kodierung " + kompression + " hat keinen Dekoder in ORDX");
            return;
        }
        if (senke == null) {
            return;
        }
        senke.verwerfen();
        long b = Abtastwerte.dekodieren(q, datenStart, datenLaenge, darstellung, senke);
        e.wert("ton_sha256", senke.sha256());
        e.wert("ton_bytes", b);
    }

    /** Schreibt die Eigenschaften in fester Reihenfolge. */
    void abschliessen() {
        Object ts = e.wert("ton_sha256");
        Object tb = e.wert("ton_bytes");
        e.wert("ton_sha256", null);
        e.wert("ton_bytes", null);
        e.wert("kodierung", kodierung);
        e.wert("kompression", kompression);
        e.wert("kanaele", kanaele);
        e.wert("abtastrate", abtastrate);
        e.wert("bits", bits);
        e.wert("einzelwerte", einzelwerte);
        if (einzelwerte != null && abtastrate != null && abtastrate > 0) {
            long ms = Runden.halbAuf(einzelwerte * 1000, abtastrate);
            e.wert("dauer_ms", ms);
            e.wert("dauer_s", Runden.halbAuf(ms, 1000));
        }
        e.wert("metadaten", metadaten);
        e.wert("zeichensatz", zeichensatz);
        e.wert("ton_sha256", ts);
        e.wert("ton_bytes", tb);
    }
}
