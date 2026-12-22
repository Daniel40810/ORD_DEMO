package com.dan.ordx.metadaten;

/** Ein Metadaten-Block ist kaputt; der Text wird zum Befund ORDX-0210 (oder 0802 beim Schreiben). */
final class Metadatenfehler extends Exception {

    private static final long serialVersionUID = 1L;

    Metadatenfehler(String text) {
        super(text);
    }
}
