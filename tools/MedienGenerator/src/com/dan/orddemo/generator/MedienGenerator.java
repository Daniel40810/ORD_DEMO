package com.dan.orddemo.generator;

import java.awt.image.BufferedImage;
import java.io.File;
import java.io.IOException;
import java.io.OutputStream;
import java.nio.charset.Charset;
import java.nio.file.Files;
import java.security.MessageDigest;
import java.security.NoSuchAlgorithmException;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;

import com.dan.orddemo.generator.audio.AudioMetadaten;
import com.dan.orddemo.generator.audio.AudioSchreiber;
import com.dan.orddemo.generator.audio.KlangSynth;
import com.dan.orddemo.generator.bild.SzenenMaler;
import com.dan.orddemo.generator.format.BildMetadaten;
import com.dan.orddemo.generator.format.BildSchreiber;

/**
 * Medien-Generator des Kuestenarchivs (ORD_DEMO, Stufe 2): Bilder (2a) und Klaenge (2b).
 *
 * Erzeugt alle Medien reproduzierbar - gleicher Stand, gleiche Dateien - und
 * schreibt das Manifest media/manifest.json mit den Sollwerten jeder Datei.
 *
 * Aufruf:
 *   MedienGenerator [--ziel ORDNER]
 *
 * Ohne --ziel sucht der Generator ab dem Arbeitsverzeichnis aufwaerts das
 * Repo ORD_DEMO (erkennbar an install/install.sql) und schreibt nach media/.
 * Vorhandene Dateien gleichen Namens werden ueberschrieben, andere bleiben.
 */
public final class MedienGenerator {

    /** Stand des Generators; steht im Manifest. */
    public static final String VERSION = "2b";

    private static final Charset UTF8 = Charset.forName("UTF-8");

    private final File ziel;
    private final List<Ergebnis> ergebnisse = new ArrayList<Ergebnis>();

    private MedienGenerator(File ziel) {
        this.ziel = ziel;
    }

    public static void main(String[] args) {
        try {
            File ziel = null;
            for (int i = 0; i < args.length; i++) {
                if ("--ziel".equals(args[i]) && i + 1 < args.length) {
                    ziel = new File(args[++i]);
                } else {
                    System.err.println("Unbekannter Parameter: " + args[i]);
                    System.err.println("Aufruf: MedienGenerator [--ziel ORDNER]");
                    System.exit(2);
                }
            }
            if (ziel == null) {
                ziel = sucheMedienordner();
            }
            new MedienGenerator(ziel.getAbsoluteFile()).lauf();
        } catch (Exception e) {
            System.err.println("FEHLER: " + e.getMessage());
            e.printStackTrace();
            System.exit(1);
        }
    }

    private void lauf() throws IOException {
        System.out.println("Kuestenarchiv - Medien-Generator " + VERSION);
        System.out.println("Ziel: " + ziel);
        long start = System.currentTimeMillis();

        System.out.println();
        System.out.println("Bilder");
        for (BildAuftrag a : Katalog.bilder()) {
            erzeugeBild(a);
        }
        System.out.println();
        System.out.println("Audio");
        for (AudioAuftrag a : Katalog.audio()) {
            erzeugeAudio(a);
        }
        schreibeManifest();

        long summe = 0;
        for (Ergebnis e : ergebnisse) {
            summe += e.bytes;
        }
        System.out.println();
        System.out.printf(Locale.ROOT, "%d Medien, %.1f MB, %.1f s%n", ergebnisse.size(),
                          summe / 1048576.0, (System.currentTimeMillis() - start) / 1000.0);
        System.out.println("Manifest: " + new File(ziel, "manifest.json"));
    }

    private void erzeugeBild(BildAuftrag a) throws IOException {
        List<BufferedImage> bilder = SzenenMaler.male(a);
        BildMetadaten m = new BildMetadaten(a.getTitel(), a.getBeschreibung(), a.getSchlagworte(),
                                            a.getAufnahmezeitIso(), a.getAufnahmezeitExif(),
                                            a.getOrt().getGemeinde(), a.getOrt().getBreite(),
                                            a.getOrt().getLaenge());
        byte[] daten = BildSchreiber.kodiere(a.getFormat(), bilder, m);
        ablegen(a, daten);
    }

    private void erzeugeAudio(AudioAuftrag a) throws IOException {
        double[][] kanaele = KlangSynth.erzeuge(a);
        AudioMetadaten m = new AudioMetadaten(a.getTitel(), a.getSammlung().getName(),
                                              a.getBeschreibung(), a.getSchlagworte(),
                                              a.getAufnahmedatum(), a.getOrt().getName(),
                                              a.getOrt().getBreite(), a.getOrt().getLaenge(),
                                              "ORD_DEMO MedienGenerator " + VERSION);
        byte[] daten = AudioSchreiber.kodiere(a.getFormat(), kanaele, a.getAbtastrate(), m);
        ablegen(a, daten);
    }

    private void ablegen(Auftrag a, byte[] daten) throws IOException {
        File datei = new File(ziel, a.getDatei().replace('/', File.separatorChar));
        schreibe(datei, daten);
        ergebnisse.add(new Ergebnis(a, daten.length, sha256(daten)));
        System.out.printf(Locale.ROOT, "  %-4s %-60s %9d Byte%n", a.getId(), a.getDatei(), daten.length);
    }

    // ---------------------------------------------------------------- Manifest

    private void schreibeManifest() throws IOException {
        Json j = new Json();
        j.objektAuf();
        j.feld("archiv").wert("K\u00fcstenarchiv ORD_DEMO");
        j.feld("generator").wert("ORD_DEMO MedienGenerator");
        j.feld("version").wert(VERSION);
        j.feld("hinweis").wert("Alle Medien synthetisch erzeugt und frei verwendbar. "
            + "Koordinaten gerundet und ungefaehr. Formatkennungen nach Oracle Multimedia.");

        j.feld("sammlungen").listeAuf();
        for (Sammlung s : Sammlung.values()) {
            j.objektAuf();
            j.feld("kuerzel").wert(s.getKuerzel());
            j.feld("name").wert(s.getName());
            j.feld("beschreibung").wert(s.getBeschreibung());
            j.feld("farbe").wert(s.getFarbe());
            j.feld("reihenfolge").wert(s.getReihenfolge());
            j.objektZu();
        }
        j.listeZu();

        j.feld("orte").listeAuf();
        for (Ort o : Ort.values()) {
            j.objektAuf();
            j.feld("kuerzel").wert(o.getKuerzel());
            j.feld("name").wert(o.getName());
            j.feld("region").wert(o.getRegion());
            j.feld("gemeinde").wert(o.getGemeinde());
            j.feld("breite").wert(o.getBreite());
            j.feld("laenge").wert(o.getLaenge());
            j.feld("srid").wert(8307);
            j.objektZu();
        }
        j.listeZu();

        j.feld("medien").listeAuf();
        for (Ergebnis e : ergebnisse) {
            Auftrag a = e.auftrag;
            j.objektAuf();
            j.feld("id").wert(a.getId());
            j.feld("art").wert(a.getArt());
            j.feld("datei").wert(a.getDatei());
            j.feld("titel").wert(a.getTitel());
            j.feld("beschreibung").wert(a.getBeschreibung());
            j.feld("sammlung").wert(a.getSammlung().getKuerzel());
            j.feld("ort").wert(a.getOrt().getKuerzel());
            j.feld("aufgenommen_am").wert(a.getAufnahmezeitIso());
            j.feld("schlagworte").texte(a.getSchlagworte());
            j.feld("fehlerfall").wert(false);
            j.feld("soll").objektAuf();
            a.schreibeSollwerte(j, e.bytes, e.sha256);
            j.objektZu();
            j.objektZu();
        }
        j.listeZu();
        j.objektZu();

        schreibe(new File(ziel, "manifest.json"), j.toString().getBytes(UTF8));
    }

    // ------------------------------------------------------------------ Hilfen

    private static void schreibe(File datei, byte[] daten) throws IOException {
        File ordner = datei.getParentFile();
        if (ordner != null && !ordner.isDirectory() && !ordner.mkdirs()) {
            throw new IOException("Ordner nicht anlegbar: " + ordner);
        }
        OutputStream out = Files.newOutputStream(datei.toPath());
        try {
            out.write(daten);
        } finally {
            out.close();
        }
    }

    static String sha256(byte[] daten) {
        try {
            byte[] d = MessageDigest.getInstance("SHA-256").digest(daten);
            StringBuilder sb = new StringBuilder(64);
            for (byte b : d) {
                sb.append(String.format("%02x", b & 0xFF));
            }
            return sb.toString();
        } catch (NoSuchAlgorithmException e) {
            throw new IllegalStateException(e);
        }
    }

    /** Sucht ab dem Arbeitsverzeichnis aufwaerts das Repo (install/install.sql) und liefert media/. */
    private static File sucheMedienordner() throws IOException {
        File d = new File(System.getProperty("user.dir")).getAbsoluteFile();
        while (d != null) {
            if (new File(d, "install" + File.separator + "install.sql").isFile()) {
                return new File(d, "media");
            }
            d = d.getParentFile();
        }
        throw new IOException("Repo ORD_DEMO nicht gefunden (install/install.sql). "
            + "Bitte aus dem Repo heraus starten oder --ziel angeben.");
    }

    private static final class Ergebnis {
        final Auftrag auftrag;
        final long bytes;
        final String sha256;

        Ergebnis(Auftrag auftrag, long bytes, String sha256) {
            this.auftrag = auftrag;
            this.bytes = bytes;
            this.sha256 = sha256;
        }
    }
}
