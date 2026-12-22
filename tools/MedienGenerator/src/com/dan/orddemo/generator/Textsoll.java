package com.dan.orddemo.generator;

import java.nio.charset.Charset;

/**
 * Sollwerte zum Text eines Dokuments (Nachtrag 7c): wie viele Woerter ORDX aus
 * der Datei herausziehen muss und welche, in ihrer Folge. Steht im Manifest
 * neben "soll" als "text".
 *
 * Ein Wort ist eine Folge von Buchstaben und Ziffern (Unicode); alles andere
 * trennt. Die Pruefsumme geht ueber die Woerter mit je einem Leerzeichen
 * dazwischen, in UTF-8. Damit zaehlen Zeilenumbrueche, Tabulatoren und
 * Trennlinien nicht - wohl aber jedes fehlende, doppelte, zerrissene oder
 * vertauschte Wort.
 *
 * Der Generator sammelt den Text beim Schreiben der Datei, nicht durch
 * Lesen: So prueft er die Engine unabhaengig von ihr.
 */
public final class Textsoll {

    private final int woerter;
    private final String wortfolgeSha256;

    public Textsoll(String text) {
        StringBuilder folge = new StringBuilder(text.length());
        int n = 0;
        boolean imWort = false;
        for (int i = 0; i < text.length();) {
            int c = text.codePointAt(i);
            i += Character.charCount(c);
            if (Character.isLetterOrDigit(c)) {
                if (!imWort) {
                    if (n > 0) {
                        folge.append(' ');
                    }
                    n++;
                }
                folge.appendCodePoint(c);
                imWort = true;
            } else {
                imWort = false;
            }
        }
        this.woerter = n;
        this.wortfolgeSha256 = MedienGenerator.sha256(folge.toString().getBytes(Charset.forName("UTF-8")));
    }

    public int getWoerter() {
        return woerter;
    }

    public String getWortfolgeSha256() {
        return wortfolgeSha256;
    }
}
