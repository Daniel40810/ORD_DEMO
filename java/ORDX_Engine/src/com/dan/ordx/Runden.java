package com.dan.ordx;

/**
 * Ganzzahlige Rechenregeln der Engine (Stufe 3c): gerundet wird "halb auf",
 * Brueche werden gekuerzt. Ganzzahlig, damit Engine, Generator und Selbsttest
 * auf jedem Rechner dieselben Werte liefern.
 */
public final class Runden {

    private Runden() {
    }

    /** zaehler / nenner, kaufmaennisch gerundet (beide nicht negativ, nenner > 0). */
    public static long halbAuf(long zaehler, long nenner) {
        return (2 * zaehler + nenner) / (2 * nenner);
    }

    /** Groesster gemeinsamer Teiler. */
    public static long ggt(long a, long b) {
        while (b != 0) {
            long t = a % b;
            a = b;
            b = t;
        }
        return a;
    }

    /** Bruch gekuerzt als Text: "12" oder "30000/1001". */
    public static String bruch(long zaehler, long nenner) {
        long g = ggt(zaehler, nenner);
        if (g == 0) {
            return null;
        }
        long z = zaehler / g;
        long n = nenner / g;
        return n == 1 ? Long.toString(z) : z + "/" + n;
    }
}
