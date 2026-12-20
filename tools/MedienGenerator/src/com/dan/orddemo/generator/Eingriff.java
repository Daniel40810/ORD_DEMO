package com.dan.orddemo.generator;

/**
 * Wie ein Fehlerfall aus seiner Quelle entsteht.
 */
public enum Eingriff {
    /** leere Datei */
    LEER,
    /** unveraenderte Kopie der Quelle */
    KOPIE,
    /** nur der Anteil "wert" (0..1) der Quelle */
    ABSCHNEIDEN,
    /** nur die ersten "wert" Bytes der Quelle */
    KOPF,
    /** "wert" Zufallsbytes */
    ZUFALL,
    /** kurzer Klartext */
    TEXT,
    /** ein Byte im ersten IDAT-Block eines PNG veraendert, CRC bleibt alt */
    PNG_PRUEFSUMME,
    /** BMP-Kopf mit doppelter Hoehe */
    BMP_HOEHE,
    /** AIFF mit ungerade langem NAME-Block (spezifikationstreu mit Fuellbyte) */
    AIFF_UNGERADE,
    /** AVI vor dem Index abgeschnitten */
    AVI_OHNE_INDEX
}
