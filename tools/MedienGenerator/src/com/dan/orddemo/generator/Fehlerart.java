package com.dan.orddemo.generator;

/**
 * Art eines Fehlerfalls.
 */
public enum Fehlerart {
    /** Datei ohne Inhalt. */
    LEER,
    /** Datei endet vor dem Ende der Daten. */
    ABGESCHNITTEN,
    /** Endung passt nicht zum Inhalt. */
    FALSCHE_ENDUNG,
    /** Dateiname ohne Endung - Erkennung nur ueber den Inhalt. */
    OHNE_ENDUNG,
    /** Inhalt verfaelscht (Pruefsumme, Kopfangaben). */
    BESCHAEDIGT,
    /** Kein bekanntes Format. */
    UNBEKANNT,
    /** Gueltig nach Spezifikation, aber manche Leser scheitern. */
    GRENZFALL,
    /** Inhalt identisch mit einem anderen Medium. */
    DUBLETTE
}
