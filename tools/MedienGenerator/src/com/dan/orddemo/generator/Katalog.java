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

    /** Stufe 2c: sechs Filme - AVI (Motion-JPEG, unkomprimiert, mit Ton) und QuickTime. */
    public static List<VideoAuftrag> videos() {
        List<VideoAuftrag> v = new ArrayList<VideoAuftrag>();
        v.add(new VideoAuftrag(1, LEUCHTTURM, LEUCHTTURM, WESTERHEVER, NACHT, KLAR, Film.LEUCHTFEUER,
                640, 360, 12, 8, Videoformat.AVI_MJPG, Klang.WELLEN, 22050, 1,
                "Leuchtfeuer Westerheversand bei Nacht"));
        v.add(new VideoAuftrag(2, STRAND, STRAND, WESTERHEVER, MITTAG, KLAR, Film.BRANDUNG,
                320, 240, 15, 6, Videoformat.AVI_MJPG, null, 0, 0,
                "Brandung am Westerheversand"));
        v.add(new VideoAuftrag(3, VOGEL, HAFEN, NIENDORF, MITTAG, KLAR, Film.MOEWEN,
                480, 270, 12, 6, Videoformat.MOV_JPEG, null, 0, 0,
                "M\u00f6wen \u00fcber dem Niendorfer Hafen"));
        v.add(new VideoAuftrag(4, HAFEN, HAFEN, BUESUM, MORGEN, KLAR, Film.KUTTER,
                640, 360, 10, 8, Videoformat.MOV_JPEG, null, 0, 0,
                "Kutter l\u00e4uft aus (B\u00fcsum)"));
        v.add(new VideoAuftrag(5, WETTER, WETTER, HELGOLAND, NACHT, STURM, Film.GEWITTER,
                640, 360, 10, 8, Videoformat.AVI_MJPG, Klang.GEWITTER, 22050, 2,
                "Gewitter \u00fcber Helgoland"));
        v.add(new VideoAuftrag(6, ROBBE, ROBBE, FRIEDRICHSKOOG, MITTAG, KLAR, Film.ROBBEN_ZOOM,
                210, 118, 5, 6, Videoformat.AVI_DIB, null, 0, 0,
                "Seehunde auf der Sandbank (unkomprimiert)"));
        return Collections.unmodifiableList(v);
    }

    /** Stufe 2c: zehn Begleitdokumente in sieben Formaten und vier Zeichensaetzen. */
    public static List<DokumentAuftrag> dokumente() {
        List<DokumentAuftrag> d = new ArrayList<DokumentAuftrag>();
        d.add(new DokumentAuftrag(1, HAFEN, BUESUM, MORGEN, Schriftstueck.LOGBUCH, Dokumentformat.TXT,
                "UTF-8", false, "LF", 0, "Logbuch des Kutters Seeschwalbe (fiktiv)",
                "Seeschwalbe", "Krabben", "Fanggebiet"));
        d.add(new DokumentAuftrag(2, HAFEN, BUESUM, MITTAG, Schriftstueck.GEZEITEN, Dokumentformat.TXT,
                "ISO-8859-1", false, "CRLF", 0, "Gezeitentafel B\u00fcsum, Juni 2026 (fiktiv)",
                "Hochwasser", "Niedrigwasser", "Springzeit"));
        d.add(new DokumentAuftrag(3, ROBBE, FRIEDRICHSKOOG, MITTAG, Schriftstueck.ROBBENZAEHLUNG, Dokumentformat.CSV,
                "UTF-8", true, "CRLF", 0, "Robbenz\u00e4hlung Wattenmeer 2026 (fiktiv)",
                "Seehunde", "Heuler", "Kegelrobben"));
        d.add(new DokumentAuftrag(4, LEUCHTTURM, WESTERHEVER, MITTAG, Schriftstueck.LEUCHTTURM_SEITE, Dokumentformat.HTML,
                "UTF-8", false, "LF", 0, "Leuchtturm Westerheversand - Begleittext",
                "Eiderstedt", "Salzwiesen", "Leuchtfeuer"));
        d.add(new DokumentAuftrag(5, STRAND, TIMMENDORF, MITTAG, Schriftstueck.STRANDFUEHRER, Dokumentformat.HTML,
                "ISO-8859-1", false, "CRLF", 0, "Strandf\u00fchrer Timmendorfer Strand",
                "Strandkorb", "Ostsee", "Badestelle"));
        d.add(new DokumentAuftrag(6, ROBBE, FRIEDRICHSKOOG, ABEND, Schriftstueck.PROTOKOLL, Dokumentformat.RTF,
                "windows-1252", false, "CRLF", 0, "Beobachtungsprotokoll Seehundstation Friedrichskoog",
                "Beobachtungsprotokoll", "Sandbank", "Seehunde"));
        d.add(new DokumentAuftrag(7, WETTER, HELGOLAND, NACHT, Schriftstueck.WETTERDATEN, Dokumentformat.XML,
                "UTF-8", false, "LF", 0, "Wetterbeobachtungen Helgoland (fiktiv)",
                "Gewitter", "Sturmb\u00f6en"));
        d.add(new DokumentAuftrag(8, LEUCHTTURM, WESTERHEVER, MORGEN, Schriftstueck.WANDERUNG, Dokumentformat.GPX,
                "UTF-8", false, "LF", 0, "Deichwanderung zum Leuchtturm Westerheversand",
                "Deichwanderung", "Leuchtturm"));
        d.add(new DokumentAuftrag(9, LEUCHTTURM, DAHMESHOEVED, MITTAG, Schriftstueck.MERKBLATT, Dokumentformat.PDF,
                "windows-1252", false, null, 1, "Merkblatt Leuchtt\u00fcrme im K\u00fcstenarchiv",
                "Merkblatt", "Leuchtturm", "Koordinaten"));
        d.add(new DokumentAuftrag(10, HAFEN, NIENDORF, ABEND, Schriftstueck.POSTKARTE, Dokumentformat.PDF,
                "windows-1252", false, null, 2, "Postkarte vom Niendorfer Hafen",
                "Postkarte", "Niendorf", "Kutter"));
        return Collections.unmodifiableList(d);
    }

    /** Stufe 2c: vierzehn Fehlerfaelle - was ORDX beim Laden erkennen und melden soll. */
    public static List<FehlerAuftrag> fehlerfaelle() {
        List<FehlerAuftrag> f = new ArrayList<FehlerAuftrag>();
        f.add(fehler(1, LEUCHTTURM, WESTERHEVER, Fehlerart.LEER, Eingriff.LEER, 0, null,
                "f01_leer.jpg", "BILD", null, null, "FEHLER", "Leere Datei",
                "Datei ohne Inhalt (0 Bytes) mit der Endung .jpg"));
        f.add(fehler(2, LEUCHTTURM, DAHMESHOEVED, Fehlerart.ABGESCHNITTEN, Eingriff.ABSCHNEIDEN, 0.45, "B05",
                "f02_jpeg_abgeschnitten.jpg", "BILD", "JFIF", "image/jpeg", "FEHLER", "Abgeschnittenes JPEG",
                "JPEG nach 45 % der Daten abgeschnitten, ohne EOI-Marke"));
        f.add(fehler(3, LEUCHTTURM, TRAVEMUENDE, Fehlerart.FALSCHE_ENDUNG, Eingriff.KOPIE, 0, "B04",
                "f03_png_mit_endung_jpg.jpg", "BILD", "PNGF", "image/png", "WARNUNG", "PNG mit Endung .jpg",
                "PNG-Bild mit der Endung .jpg; der Inhalt ist einwandfrei"));
        f.add(fehler(4, HAFEN, BUESUM, Fehlerart.FALSCHE_ENDUNG, Eingriff.KOPIE, 0, "A03",
                "f04_wav_mit_endung_mp3.mp3", "AUDIO", "WAVE", "audio/x-wav", "WARNUNG", "WAV mit Endung .mp3",
                "WAV-Datei mit der Endung .mp3; der Inhalt ist einwandfrei"));
        f.add(fehler(5, ROBBE, FRIEDRICHSKOOG, Fehlerart.BESCHAEDIGT, Eingriff.PNG_PRUEFSUMME, 0, "B11",
                "f05_png_pruefsumme_falsch.png", "BILD", "PNGF", "image/png", "FEHLER", "PNG mit falscher Pr\u00fcfsumme",
                "Ein Byte im ersten IDAT-Block ver\u00e4ndert; die CRC-Pr\u00fcfsumme passt nicht mehr"));
        f.add(fehler(6, WETTER, BUESUM, Fehlerart.UNBEKANNT, Eingriff.ZUFALL, 4096, null,
                "f06_unbekannt.tif", "BILD", null, null, "FEHLER", "Unbekannter Inhalt",
                "4096 Zufallsbytes mit der Endung .tif; kein bekanntes Format"));
        f.add(fehler(7, LEUCHTTURM, DAHMESHOEVED, Fehlerart.GRENZFALL, Eingriff.AIFF_UNGERADE, 0, "A05",
                "f07_aiff_ungerader_block.aif", "AUDIO", "AIFF", "audio/x-aiff", "OK", "AIFF mit ungeradem Block",
                "G\u00fcltig nach AIFF-Spezifikation: NAME-Block ungerader L\u00e4nge mit F\u00fcllbyte. "
                + "FFmpeg liest die Datei, Java Sound lehnt sie ab"));
        f.add(fehler(8, ROBBE, FRIEDRICHSKOOG, Fehlerart.ABGESCHNITTEN, Eingriff.ABSCHNEIDEN, 0.6, "A09",
                "f08_wav_abgeschnitten.wav", "AUDIO", "WAVE", "audio/x-wav", "WARNUNG", "Abgeschnittenes WAV",
                "WAV nach 60 % abgeschnitten; der Kopf nennt mehr Daten als vorhanden"));
        f.add(fehler(9, HAFEN, NIENDORF, Fehlerart.FALSCHE_ENDUNG, Eingriff.TEXT, 0, null,
                "f09_text_mit_endung_pdf.pdf", "DOKUMENT", null, "text/plain", "FEHLER", "Text mit Endung .pdf",
                "Reiner Text mit der Endung .pdf; keine PDF-Signatur"));
        f.add(fehler(10, STRAND, WESTERHEVER, Fehlerart.ABGESCHNITTEN, Eingriff.AVI_OHNE_INDEX, 0, "V02",
                "f10_avi_ohne_index.avi", "VIDEO", "AVI", "video/x-msvideo", "WARNUNG", "AVI ohne Index",
                "AVI vor dem Index (idx1) abgeschnitten; die RIFF-L\u00e4nge zeigt \u00fcber das Dateiende, "
                + "die Einzelbilder sind lesbar"));
        f.add(fehler(11, VOGEL, HELGOLAND, Fehlerart.ABGESCHNITTEN, Eingriff.KOPF, 13, "B40",
                "f11_gif_nur_kopf.gif", "BILD", "GIFF", "image/gif", "FEHLER", "GIF nur mit Kopf",
                "Nur GIF-Signatur und Bildschirmbeschreibung (13 Bytes), keine Bilddaten"));
        f.add(fehler(12, VOGEL, BUESUM, Fehlerart.BESCHAEDIGT, Eingriff.BMP_HOEHE, 0, "B42",
                "f12_bmp_falsche_hoehe.bmp", "BILD", "BMPF", "image/bmp", "FEHLER", "BMP mit falscher H\u00f6he",
                "Der BMP-Kopf nennt die doppelte H\u00f6he; die Bilddaten reichen nicht"));
        f.add(fehler(13, VOGEL, TIMMENDORF, Fehlerart.OHNE_ENDUNG, Eingriff.KOPIE, 0, "B41",
                "f13_jpeg_ohne_endung", "BILD", "JFIF", "image/jpeg", "WARNUNG", "JPEG ohne Endung",
                "JPEG ohne Dateiendung; erkennbar nur am Inhalt"));
        f.add(fehler(14, LEUCHTTURM, WESTERHEVER, Fehlerart.DUBLETTE, Eingriff.KOPIE, 0, "B01",
                "f14_dublette_von_b01.jpg", "BILD", "JFIF", "image/jpeg", "WARNUNG", "Dublette von B01",
                "Byte-gleiche Kopie von B01 (gleicher SHA-256)"));
        // Nachtrag 3c: Ton, Film, Dokument
        f.add(fehler(15, LEUCHTTURM, DAHMESHOEVED, Fehlerart.ABGESCHNITTEN, Eingriff.PDF_OHNE_XREF, 0, "D09",
                "f15_pdf_ohne_querverweise.pdf", "DOKUMENT", "PDF", "application/pdf", "WARNUNG",
                "PDF ohne Querverweise",
                "PDF vor der Querverweistabelle abgeschnitten; alle Objekte sind da, xref, trailer und "
                + "startxref fehlen - ORDX sucht die Objekte selbst"));
        f.add(fehler(16, VOGEL, NIENDORF, Fehlerart.BESCHAEDIGT, Eingriff.MOV_VERWEIS, 0, "V03",
                "f16_mov_verweis_hinter_ende.mov", "VIDEO", "MOOV", "video/quicktime", "FEHLER",
                "QuickTime mit Verweis hinter das Dateiende",
                "Der letzte Eintrag in stco zeigt 4096 Bytes hinter das Dateiende; das letzte Einzelbild fehlt"));
        f.add(fehler(17, LEUCHTTURM, DAHMESHOEVED, Fehlerart.BESCHAEDIGT, Eingriff.AIFF_OHNE_SSND, 0, "A05",
                "f17_aiff_ohne_ssnd.aif", "AUDIO", "AIFF", "audio/x-aiff", "FEHLER", "AIFF ohne Tondaten",
                "Der SSND-Block fehlt; COMM nennt weiter 176400 Tonrahmen"));
        f.add(fehler(18, VOGEL, HELGOLAND, Fehlerart.BESCHAEDIGT, Eingriff.AU_VERSATZ, 0, "A07",
                "f18_au_versatz_hinter_ende.au", "AUDIO", "AUFF", "audio/basic", "FEHLER",
                "AU mit Datenversatz hinter dem Dateiende",
                "Der Kopf nennt einen Datenversatz 64 Bytes hinter dem Dateiende"));
        f.add(fehler(19, WETTER, HELGOLAND, Fehlerart.BESCHAEDIGT, Eingriff.XML_KAPUTT, 0, "D07",
                "f19_xml_nicht_wohlgeformt.xml", "DOKUMENT", "XML", "application/xml", "WARNUNG",
                "XML nicht wohlgeformt",
                "Ein schlie\u00dfendes Element fehlt; das Dokument ist als Text lesbar, aber kein wohlgeformtes XML"));
        return Collections.unmodifiableList(f);
    }

    private static FehlerAuftrag fehler(int nr, Sammlung sammlung, Ort ort, Fehlerart fehlerart, Eingriff eingriff,
                                        double wert, String quelle, String name, String art, String format,
                                        String mime, String erwartung, String titel, String hinweis) {
        return new FehlerAuftrag(nr, sammlung, ort, fehlerart, eingriff, wert, quelle, name, art, format, mime,
                                 erwartung, titel, hinweis);
    }

    private static AudioAuftrag ton(int nr, Sammlung sammlung, Ort ort, Tageszeit zeit, Klang klang,
                                    double dauer, int rate, int kanaele, Audioformat format, String titel) {
        return new AudioAuftrag(nr, sammlung, ort, zeit, klang, dauer, rate, kanaele, format, titel);
    }

    /**
     * Nachtrag 3b: 20 Pruefbilder in Formatvarianten, die das Archiv nicht
     * enthaelt (media/varianten/, im Manifest mit "variante": true). Kleine,
     * oft ungerade Groessen, damit Zeilenauffuellung und Streifen greifen.
     */
    public static List<PruefbildAuftrag> pruefbilder() {
        List<PruefbildAuftrag> p = new ArrayList<PruefbildAuftrag>();
        p.add(pruef(1, LEUCHTTURM, WESTERHEVER, ABEND, KLAR, 320, 200, Pruefformat.JPEG_PROGRESSIV));
        p.add(pruef(2, ROBBE, HELGOLAND, MITTAG, KLAR, 240, 180, Pruefformat.JPEG_GRAU));
        p.add(pruef(3, HAFEN, BUESUM, MORGEN, KLAR, 203, 127, Pruefformat.PNG_ZEILENSPRUNG));
        p.add(pruef(4, STRAND, TIMMENDORF, MITTAG, KLAR, 160, 100, Pruefformat.PNG_16BIT));
        p.add(pruef(5, VOGEL, NIENDORF, MITTAG, BEWOELKT, 150, 100, Pruefformat.PNG_PALETTE));
        p.add(pruef(6, LEUCHTTURM, DAHMESHOEVED, NACHT, KLAR, 180, 120, Pruefformat.PNG_RGBA));
        p.add(pruef(7, WETTER, HELGOLAND, MITTAG, STURM, 160, 120, Pruefformat.GIF_TRANSPARENZ));
        p.add(pruef(8, HAFEN, NIENDORF, ABEND, KLAR, 101, 67, Pruefformat.BMP_PALETTE));
        p.add(pruef(9, HAFEN, NIENDORF, ABEND, KLAR, 101, 67, Pruefformat.BMP_RLE8));
        p.add(pruef(10, ROBBE, FRIEDRICHSKOOG, MORGEN, NEBEL, 99, 65, Pruefformat.BMP_OBEN_UNTEN));
        p.add(pruef(11, STRAND, WESTERHEVER, ABEND, BEWOELKT, 150, 100, Pruefformat.TIFF_LZW));
        p.add(pruef(12, LEUCHTTURM, TRAVEMUENDE, MORGEN, KLAR, 120, 80, Pruefformat.TIFF_MEHRSEITIG));
        p.add(pruef(13, WETTER, BUESUM, ABEND, STURM, 100, 70, Pruefformat.TIFF_16BIT_GRAU));
        p.add(pruef(14, VOGEL, HELGOLAND, MITTAG, KLAR, 64, 40, Pruefformat.PBM_TEXT));
        p.add(pruef(15, ROBBE, HELGOLAND, ABEND, KLAR, 64, 40, Pruefformat.PGM_TEXT));
        p.add(pruef(16, STRAND, TIMMENDORF, ABEND, KLAR, 48, 32, Pruefformat.PPM_TEXT));
        p.add(pruef(17, LEUCHTTURM, WESTERHEVER, NACHT, KLAR, 75, 50, Pruefformat.WBMP));
        p.add(pruef(18, WETTER, TIMMENDORF, MORGEN, NEBEL, 90, 60, Pruefformat.TGA_GRAU));
        p.add(pruef(19, HAFEN, BUESUM, MITTAG, KLAR, 90, 60, Pruefformat.TGA_PALETTE_RLE));
        p.add(pruef(20, VOGEL, TRAVEMUENDE, MORGEN, BEWOELKT, 91, 61, Pruefformat.RAS_PALETTE));
        return Collections.unmodifiableList(p);
    }

    /**
     * Nachtrag 7a: 9 Pruefbilder fuer die Metadaten (P43 ... P51) - was das
     * Archiv nicht hat: IPTC in JPEG und TIFF, XMP in GIF und TIFF, XMP in
     * UTF-16 und an der Grenze des JPEG-Segments, EXIF im PNG, kaputte Bloecke.
     */
    public static List<PruefbildAuftrag> metadatenbilder() {
        List<PruefbildAuftrag> p = new ArrayList<PruefbildAuftrag>();
        p.add(pruef(43, LEUCHTTURM, WESTERHEVER, MORGEN, KLAR, 240, 160, Pruefformat.JPEG_EXIF_IPTC_XMP));
        p.add(pruef(44, HAFEN, BUESUM, ABEND, BEWOELKT, 200, 130, Pruefformat.JPEG_IPTC_LATIN1));
        p.add(pruef(45, STRAND, TIMMENDORF, MITTAG, KLAR, 120, 80, Pruefformat.TIFF_IPTC_XMP));
        p.add(pruef(46, VOGEL, HELGOLAND, MORGEN, KLAR, 150, 100, Pruefformat.GIF_XMP));
        p.add(pruef(47, ROBBE, FRIEDRICHSKOOG, MITTAG, BEWOELKT, 180, 120, Pruefformat.JPEG_XMP_UTF16));
        p.add(pruef(48, WETTER, DAHMESHOEVED, ABEND, STURM, 160, 100, Pruefformat.JPEG_XMP_GRENZE));
        p.add(pruef(49, HAFEN, NIENDORF, NACHT, KLAR, 160, 100, Pruefformat.JPEG_METADATEN_KAPUTT));
        p.add(pruef(50, LEUCHTTURM, TRAVEMUENDE, ABEND, KLAR, 140, 90, Pruefformat.PNG_EXIF_XMP));
        p.add(pruef(51, STRAND, WESTERHEVER, MORGEN, NEBEL, 120, 80, Pruefformat.GIF_XMP_KAPUTT));
        return Collections.unmodifiableList(p);
    }

    /** Nachtrag 3c: 10 Prueftoene in Formatvarianten (P21 ... P30). */
    public static List<PrueftonAuftrag> prueftoene() {
        List<PrueftonAuftrag> p = new ArrayList<PrueftonAuftrag>();
        p.add(new PrueftonAuftrag(21, HAFEN, TRAVEMUENDE, ABEND, Pruefton.WAV_24BIT_EXT));
        p.add(new PrueftonAuftrag(22, HAFEN, BUESUM, MORGEN, Pruefton.WAV_FLOAT));
        p.add(new PrueftonAuftrag(23, VOGEL, TRAVEMUENDE, MITTAG, Pruefton.WAV_MULAW));
        p.add(new PrueftonAuftrag(24, HAFEN, NIENDORF, MORGEN, Pruefton.WAV_ALAW));
        p.add(new PrueftonAuftrag(25, ROBBE, FRIEDRICHSKOOG, MITTAG, Pruefton.WAV_IMA_ADPCM));
        p.add(new PrueftonAuftrag(26, LEUCHTTURM, DAHMESHOEVED, MORGEN, Pruefton.WAV_UNGERADE));
        p.add(new PrueftonAuftrag(27, WETTER, TIMMENDORF, MORGEN, Pruefton.AU_ALAW_OFFEN));
        p.add(new PrueftonAuftrag(28, STRAND, TIMMENDORF, ABEND, Pruefton.AU_LINEAR8));
        p.add(new PrueftonAuftrag(29, STRAND, WESTERHEVER, MITTAG, Pruefton.AIFF_24BIT));
        p.add(new PrueftonAuftrag(30, LEUCHTTURM, DAHMESHOEVED, MORGEN, Pruefton.AIFC_SOWT));
        return Collections.unmodifiableList(p);
    }

    /** Nachtrag 3c: 6 Pruef-Filme in Formatvarianten (P31 ... P36). */
    public static List<PruefFilmAuftrag> prueffilme() {
        List<PruefFilmAuftrag> p = new ArrayList<PruefFilmAuftrag>();
        int nr = 31;
        for (Prueffilm f : Prueffilm.values()) {
            p.add(new PruefFilmAuftrag(nr++, f));
        }
        return Collections.unmodifiableList(p);
    }

    /** Nachtrag 3c: 6 Pruef-Dokumente in Formatvarianten (P37 ... P42). */
    public static List<PruefdokumentAuftrag> pruefdokumente() {
        List<PruefdokumentAuftrag> p = new ArrayList<PruefdokumentAuftrag>();
        p.add(new PruefdokumentAuftrag(37, LEUCHTTURM, WESTERHEVER, MITTAG, Pruefdokument.PDF15));
        p.add(new PruefdokumentAuftrag(38, LEUCHTTURM, DAHMESHOEVED, ABEND, Pruefdokument.PDF_INKREMENTELL));
        p.add(new PruefdokumentAuftrag(39, HAFEN, TRAVEMUENDE, MORGEN, Pruefdokument.TXT_UTF16));
        p.add(new PruefdokumentAuftrag(40, HAFEN, BUESUM, MITTAG, Pruefdokument.XML_LATIN1));
        p.add(new PruefdokumentAuftrag(41, STRAND, TIMMENDORF, MITTAG, Pruefdokument.HTML_1252));
        p.add(new PruefdokumentAuftrag(42, ROBBE, FRIEDRICHSKOOG, ABEND, Pruefdokument.RTF_UNICODE));
        return Collections.unmodifiableList(p);
    }

    private static PruefbildAuftrag pruef(int nr, Sammlung motiv, Ort ort, Tageszeit zeit, Wetter wetter,
                                          int breite, int hoehe, Pruefformat format) {
        return new PruefbildAuftrag(nr, motiv, ort, zeit, wetter, breite, hoehe, format);
    }

    private static BildAuftrag bild(int nr, Sammlung motiv, Ort ort, Tageszeit zeit, Wetter wetter,
                                    int breite, int hoehe, Bildformat format, String variante,
                                    String titel) {
        return new BildAuftrag(nr, motiv, ort, zeit, wetter, breite, hoehe, format, variante, titel);
    }
}
