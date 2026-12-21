package com.dan.ordx;

/**
 * Nimmt den Aufbau eines Mediums auf, waehrend die Leser es lesen (ab 0.4.1,
 * fuer den Struktur-Inspektor von ORD_Studio, Stufe C3): jeden Block mit
 * Ebene, Versatz, Laenge und Kopflaenge, dazu jeden Befund an seiner Stelle.
 *
 * Reihenfolge: Ein Block der Ebene n gehoert zum zuletzt gemeldeten Block der
 * Ebene n - 1, der ihn enthaelt; enthaelt ihn keiner (Werte eines TIFF-
 * Verzeichnisses liegen anderswo in der Datei), zum zuletzt gemeldeten Block
 * der Ebene n - 1. Ebene 0 liegt direkt in der Datei. Geschwister duerfen in
 * beliebiger Folge kommen; ORD_Studio ordnet sie nach dem Versatz.
 *
 * Ohne Wirkung auf das Ergebnis: Mit und ohne Beobachter entsteht dasselbe
 * JSON und dasselbe XML (Pruefung StrukturFaelle). In der Datenbank gibt es
 * keinen Beobachter - OrdxDb uebergibt keinen, und die Leser fragen
 * Ergebnis.beobachtet(), bevor sie Texte fuer Bloecke bauen.
 *
 * Abstrakte Klasse statt Interface: README Regel 3.
 */
public abstract class Beobachter {

    /**
     * Ein Block des Mediums.
     *
     * @param ebene   0 = direkt in der Datei, 1 = darin ...
     * @param kennung kurze Kennung: Marke, Blocktyp, FourCC, Atom, Objekt
     *                (z. B. "APP1", "IHDR", "LIST movi", "moov", "12 0 obj")
     * @param versatz erstes Byte im Inhalt
     * @param laenge  Laenge in Byte samt Kopf; zeigt sie ueber das Ende des
     *                Inhalts hinaus, steht ein Befund dabei
     * @param kopf    so viele Byte am Anfang sind Kopf (Marke, Laenge, Typ); 0 = keiner
     * @param text    kurze Beschreibung oder null
     */
    public abstract void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text);

    /**
     * Ein Befund, sobald er entsteht.
     *
     * @param versatz Stelle im Inhalt, auf die sich der Befund bezieht; -1 = ohne Stelle
     */
    public abstract void befund(Befund b, long versatz);
}
