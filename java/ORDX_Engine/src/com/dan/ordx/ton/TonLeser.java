package com.dan.ordx.ton;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.Senke;
import java.io.EOFException;
import java.io.IOException;

/**
 * Einstieg der Tonleser (Stufe 3c): liest einen erkannten Klang je nach Format.
 *
 * STRUKTUR (Standard): Kopf, Blockfolge, Kanaele, Abtastrate, Bit, Zahl der
 * Werte, Dauer, Kennungen nach Oracle, Metadaten im richtigen Zeichensatz,
 * angegebene gegen vorhandene Datenlaenge. VOLL: zusaetzlich alle Werte
 * dekodieren und die Ton-Pruefsumme bilden (ton_sha256, Regeln in Abtastwerte).
 *
 * Bei abgeschnittenen Daten gelten die vorhandenen Werte (Entscheidung 3c-7);
 * die Kopfangabe steht im Befund.
 */
public final class TonLeser {

    private TonLeser() {
    }

    /**
     * @param senke nimmt in VOLL die 16-Bit-Werte auf; null = keine Ton-Pruefsumme
     */
    public static void lesen(Quelle q, Ergebnis e, Optionen o, Senke senke) throws IOException {
        Format f = e.format();
        Tonkontext k = new Tonkontext(q, e, o.tiefe() == Optionen.Tiefe.VOLL, senke);
        try {
            if (f == Format.WAVE) {
                WavLeser.lesen(k);
            } else if (f == Format.AUFF) {
                AuLeser.lesen(k);
            } else if (f == Format.AIFF || f == Format.AIFC) {
                AiffLeser.lesen(k);
            }
        } catch (Tonfehler t) {
            verwerfen(k);
            e.befundBei(t.versatz(), t.meldung(), t.werte());
        } catch (EOFException x) {
            verwerfen(k);
            e.befundBei(k.n, k.kopfGelesen ? Meldung.TON_STRUKTUR : Meldung.TON_KOPF, x.getMessage());
        } finally {
            k.abschliessen();
        }
    }

    private static void verwerfen(Tonkontext k) {
        k.e.wert("ton_sha256", null);
        k.e.wert("ton_bytes", null);
    }
}
