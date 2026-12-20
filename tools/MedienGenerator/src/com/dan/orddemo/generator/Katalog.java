package com.dan.orddemo.generator;

import java.util.ArrayList;
import java.util.Collections;
import java.util.List;

import static com.dan.orddemo.generator.Bildformat.*;
import static com.dan.orddemo.generator.Ort.*;
import static com.dan.orddemo.generator.Sammlung.*;
import static com.dan.orddemo.generator.Tageszeit.*;
import static com.dan.orddemo.generator.Wetter.*;

/**
 * Der Inhalt des Kuestenarchivs: welche Medien in welchem Format entstehen.
 * Aendern sich hier Eintraege, aendern sich Dateien und Manifest beim naechsten Lauf.
 */
public final class Katalog {

    private Katalog() {
    }

    /** Stufe 2a: 42 Bilder ueber alle sechs Sammlungen und 16 Formatvarianten. */
    public static List<BildAuftrag> bilder() {
        List<BildAuftrag> b = new ArrayList<BildAuftrag>();

        // ------------------------------------------------------------ Leuchttuerme
        b.add(bild(1, LEUCHTTURM, WESTERHEVER, MORGEN, KLAR, 1280, 720, JPEG, "",
                "Leuchtturm Westerheversand im Morgenlicht"));
        b.add(bild(2, LEUCHTTURM, WESTERHEVER, NACHT, KLAR, 1920, 1080, JPEG, "",
                "Leuchtfeuer Westerheversand bei Nacht"));
        b.add(bild(3, LEUCHTTURM, WESTERHEVER, ABEND, BEWOELKT, 600, 800, JPEG, "",
                "Westerheversand, Wolken am Abend (Hochformat)"));
        b.add(bild(4, LEUCHTTURM, TRAVEMUENDE, MITTAG, KLAR, 1024, 768, PNG, "",
                "Alter Leuchtturm Travem\u00fcnde am Mittag"));
        b.add(bild(5, LEUCHTTURM, DAHMESHOEVED, ABEND, KLAR, 1280, 720, JPEG, "",
                "Leuchtturm Dahmesh\u00f6ved im Abendrot"));
        b.add(bild(6, LEUCHTTURM, DAHMESHOEVED, NACHT, STURM, 800, 600, TIFF, "",
                "Dahmesh\u00f6ved in einer Sturmnacht"));
        b.add(bild(7, LEUCHTTURM, WESTERHEVER, MORGEN, NEBEL, 640, 480, PGM, "",
                "Westerheversand im Morgennebel (Graustufen)"));
        b.add(bild(8, LEUCHTTURM, WESTERHEVER, NACHT, KLAR, 320, 240, GIF_ANIMIERT, "",
                "Drehendes Leuchtfeuer (animiert)"));

        // ------------------------------------------------------------------ Robben
        b.add(bild(9, ROBBE, FRIEDRICHSKOOG, MITTAG, KLAR, 1280, 720, JPEG, "",
                "Seehunde auf der Sandbank vor Friedrichskoog"));
        b.add(bild(10, ROBBE, HELGOLAND, MORGEN, BEWOELKT, 1280, 720, JPEG, "",
                "Kegelrobben am Strand der D\u00fcne"));
        b.add(bild(11, ROBBE, FRIEDRICHSKOOG, ABEND, KLAR, 1024, 768, PNG, "",
                "Seehunde im Abendlicht"));
        b.add(bild(12, ROBBE, HELGOLAND, MITTAG, NEBEL, 800, 600, JPEG, "",
                "Kegelrobben im Nebel"));
        b.add(bild(13, ROBBE, FRIEDRICHSKOOG, MITTAG, BEWOELKT, 640, 480, TGA, "",
                "Seehundbank bei Wolken"));
        b.add(bild(14, ROBBE, HELGOLAND, ABEND, KLAR, 640, 480, PPM, "",
                "Kegelrobben vor dem Sonnenuntergang"));
        b.add(bild(15, ROBBE, HELGOLAND, MITTAG, KLAR, 1080, 1080, JPEG, "",
                "Kegelrobben auf der D\u00fcne (quadratisch)"));

        // ------------------------------------------------------------------- Hafen
        b.add(bild(16, HAFEN, BUESUM, MORGEN, KLAR, 1280, 720, JPEG, "",
                "Kutter im B\u00fcsumer Hafen am Morgen"));
        b.add(bild(17, HAFEN, NIENDORF, ABEND, KLAR, 1920, 1080, JPEG, "",
                "Niendorfer Hafen im Abendlicht"));
        b.add(bild(18, HAFEN, NIENDORF, NACHT, KLAR, 1024, 768, PNG, "",
                "Niendorfer Hafen bei Nacht"));
        b.add(bild(19, HAFEN, BUESUM, MITTAG, STURM, 800, 600, JPEG, "",
                "Sturm \u00fcber dem B\u00fcsumer Hafen"));
        b.add(bild(20, HAFEN, NIENDORF, MITTAG, BEWOELKT, 800, 600, BMP, "",
                "Kutter an der Kaimauer"));
        b.add(bild(21, HAFEN, BUESUM, MORGEN, NEBEL, 640, 480, RAS, "",
                "Hafen im Fr\u00fchnebel"));
        b.add(bild(22, HAFEN, NIENDORF, MITTAG, KLAR, 640, 480, TIFF_PACKBITS, "",
                "Fischkutter am Mittag"));

        // ------------------------------------------------------------------ Strand
        b.add(bild(23, STRAND, TIMMENDORF, MITTAG, KLAR, 1280, 720, JPEG, "",
                "Strandk\u00f6rbe am Timmendorfer Strand"));
        b.add(bild(24, STRAND, TIMMENDORF, ABEND, KLAR, 1280, 720, PNG, "",
                "Strandk\u00f6rbe im Abendlicht"));
        b.add(bild(25, STRAND, TIMMENDORF, MORGEN, NEBEL, 1024, 768, JPEG, "",
                "Morgennebel am Strand"));
        b.add(bild(26, STRAND, WESTERHEVER, MITTAG, BEWOELKT, 800, 600, JPEG, "",
                "D\u00fcnen bei Westerhever"));
        b.add(bild(27, STRAND, TIMMENDORF, MITTAG, BEWOELKT, 640, 480, GIF, "",
                "Strandk\u00f6rbe unter Wolken"));
        b.add(bild(28, STRAND, TIMMENDORF, ABEND, KLAR, 640, 480, TGA_RLE, "",
                "Abend am Strand"));
        b.add(bild(29, STRAND, TIMMENDORF, MITTAG, KLAR, 640, 480, PBM, "",
                "Strandk\u00f6rbe (Schwarzweiss)"));

        // ------------------------------------------------------------------ Wetter
        b.add(bild(30, WETTER, WESTERHEVER, ABEND, KLAR, 1920, 1080, JPEG, "",
                "Sonnenuntergang \u00fcber dem Wattenmeer"));
        b.add(bild(31, WETTER, HELGOLAND, MITTAG, STURM, 1280, 720, JPEG, "",
                "Gewitter \u00fcber Helgoland"));
        b.add(bild(32, WETTER, DAHMESHOEVED, NACHT, KLAR, 1280, 720, PNG, "",
                "Sternenhimmel \u00fcber der Ostsee"));
        b.add(bild(33, WETTER, TIMMENDORF, MORGEN, NEBEL, 1024, 768, JPEG, "",
                "Nebelb\u00e4nke \u00fcber der L\u00fcbecker Bucht"));
        b.add(bild(34, WETTER, NIENDORF, MITTAG, BEWOELKT, 800, 600, TIFF_GRAU, "",
                "Regenbogen \u00fcber der Ostsee (Graustufen)"));
        b.add(bild(35, WETTER, BUESUM, ABEND, STURM, 640, 480, PNM, "",
                "Sturmwolken am Abend"));
        b.add(bild(36, WETTER, TRAVEMUENDE, NACHT, STURM, 640, 480, RAS_RLE, "",
                "Blitz \u00fcber Travem\u00fcnde"));

        // ------------------------------------------------------------------ Voegel
        b.add(bild(37, VOGEL, NIENDORF, MITTAG, KLAR, 1024, 768, JPEG, "nah",
                "M\u00f6we auf dem Dalben"));
        b.add(bild(38, VOGEL, WESTERHEVER, ABEND, KLAR, 1280, 720, JPEG, "",
                "M\u00f6wenschwarm im Abendlicht"));
        b.add(bild(39, VOGEL, TRAVEMUENDE, MORGEN, BEWOELKT, 800, 600, PNG, "",
                "M\u00f6wen \u00fcber der Trave-M\u00fcndung"));
        b.add(bild(40, VOGEL, HELGOLAND, MITTAG, KLAR, 320, 240, GIF, "",
                "M\u00f6wen vor Helgoland (klein)"));
        b.add(bild(41, VOGEL, TIMMENDORF, MITTAG, KLAR, 160, 120, JPEG, "nah",
                "M\u00f6we (Miniatur)"));
        b.add(bild(42, VOGEL, BUESUM, MITTAG, STURM, 640, 480, BMP, "",
                "M\u00f6wen im Sturm"));

        return Collections.unmodifiableList(b);
    }

    /** Stufe 2b: 15 Klaenge in WAV, AU und AIFF mit unterschiedlichen Raten und Kanaelen. */
    public static List<AudioAuftrag> audio() {
        List<AudioAuftrag> a = new ArrayList<AudioAuftrag>();
        a.add(ton(1, STRAND, WESTERHEVER, MITTAG, Klang.BRANDUNG, 20, 44100, 2, Audioformat.WAV_PCM16,
                "Brandung am Westerheversand"));
        a.add(ton(2, STRAND, TIMMENDORF, ABEND, Klang.WELLEN, 15, 44100, 2, Audioformat.AIFF_PCM16,
                "Ostseewellen am Timmendorfer Strand"));
        a.add(ton(3, HAFEN, BUESUM, MORGEN, Klang.NEBELHORN, 12, 22050, 1, Audioformat.WAV_PCM16,
                "Nebelhorn im B\u00fcsumer Hafen"));
        a.add(ton(4, LEUCHTTURM, WESTERHEVER, NACHT, Klang.NEBELSIGNAL_ZWEITON, 10, 8000, 1, Audioformat.AU_ULAW,
                "Zweiton-Nebelsignal Westerheversand"));
        a.add(ton(5, LEUCHTTURM, DAHMESHOEVED, MORGEN, Klang.NEBELSIGNAL, 8, 22050, 1, Audioformat.AIFF_PCM16,
                "Nebelsignal Dahmesh\u00f6ved"));
        a.add(ton(6, VOGEL, NIENDORF, MITTAG, Klang.MOEWE_RUFE, 8, 44100, 1, Audioformat.WAV_PCM16,
                "M\u00f6wenrufe am Niendorfer Hafen"));
        a.add(ton(7, VOGEL, HELGOLAND, MORGEN, Klang.MOEWE_LACHEN, 6, 22050, 1, Audioformat.AU_PCM16,
                "Lachende M\u00f6wen \u00fcber Helgoland"));
        a.add(ton(8, VOGEL, TRAVEMUENDE, MITTAG, Klang.MOEWE_KURZ, 3, 8000, 1, Audioformat.WAV_PCM8,
                "Einzelner M\u00f6wenruf (8 Bit)"));
        a.add(ton(9, ROBBE, FRIEDRICHSKOOG, MITTAG, Klang.SEEHUND, 10, 22050, 1, Audioformat.WAV_PCM16,
                "Rufende Heuler in Friedrichskoog"));
        a.add(ton(10, ROBBE, HELGOLAND, ABEND, Klang.KEGELROBBE, 12, 44100, 1, Audioformat.AIFF_PCM16,
                "Gesang der Kegelrobben auf der D\u00fcne"));
        a.add(ton(11, HAFEN, TRAVEMUENDE, ABEND, Klang.GLOCKENBOJE, 15, 44100, 2, Audioformat.WAV_PCM16,
                "Glockenboje vor Travem\u00fcnde"));
        a.add(ton(12, HAFEN, NIENDORF, MORGEN, Klang.KUTTERMOTOR, 10, 8000, 1, Audioformat.AU_ULAW,
                "Kutter l\u00e4uft aus (Niendorf)"));
        a.add(ton(13, WETTER, BUESUM, MITTAG, Klang.STURMWIND, 15, 22050, 2, Audioformat.WAV_PCM16,
                "Sturmwind \u00fcber B\u00fcsum"));
        a.add(ton(14, WETTER, HELGOLAND, NACHT, Klang.GEWITTER, 18, 22050, 2, Audioformat.AIFF_PCM16,
                "Gewitter \u00fcber Helgoland"));
        a.add(ton(15, WETTER, TIMMENDORF, MORGEN, Klang.REGEN, 10, 11025, 1, Audioformat.AU_PCM16,
                "Regen am Strand"));
        return Collections.unmodifiableList(a);
    }

    private static AudioAuftrag ton(int nr, Sammlung sammlung, Ort ort, Tageszeit zeit, Klang klang,
                                    double dauer, int rate, int kanaele, Audioformat format, String titel) {
        return new AudioAuftrag(nr, sammlung, ort, zeit, klang, dauer, rate, kanaele, format, titel);
    }

    private static BildAuftrag bild(int nr, Sammlung motiv, Ort ort, Tageszeit zeit, Wetter wetter,
                                    int breite, int hoehe, Bildformat format, String variante,
                                    String titel) {
        return new BildAuftrag(nr, motiv, ort, zeit, wetter, breite, hoehe, format, variante, titel);
    }
}
