package com.dan.ordx.bearbeitung;

import com.dan.ordx.Ergebnis;

/**
 * Ergebnis der Bildwerkstatt: die geschriebene Datei (null bei FEHLER) und
 * ihre Analyse mit dem Befehl in kanonischer Form und den Hinweisen der
 * Bearbeitung (Befunde der Stufe OK, ORDX-0611 ... 0614).
 */
public final class Werkstueck {

    public final byte[] daten;
    public final Ergebnis ergebnis;

    public Werkstueck(byte[] daten, Ergebnis ergebnis) {
        this.daten = daten;
        this.ergebnis = ergebnis;
    }
}
