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
    AVI_OHNE_INDEX,
    /** PDF vor der Querverweistabelle abgeschnitten (Nachtrag 3c) */
    PDF_OHNE_XREF,
    /** QuickTime: letzter Eintrag in stco zeigt hinter das Dateiende (Nachtrag 3c) */
    MOV_VERWEIS,
    /** AIFF ohne SSND-Block, COMM nennt weiter Tonrahmen (Nachtrag 3c) */
    AIFF_OHNE_SSND,
    /** AU: Datenversatz im Kopf zeigt hinter das Dateiende (Nachtrag 3c) */
    AU_VERSATZ,
    /** XML: erstes schliessendes hinweis-Element entfernt (Nachtrag 3c) */
    XML_KAPUTT
}
