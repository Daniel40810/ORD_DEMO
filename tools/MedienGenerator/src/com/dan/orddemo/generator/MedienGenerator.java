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
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Locale;

import com.dan.orddemo.generator.audio.AudioMetadaten;
import com.dan.orddemo.generator.audio.AudioSchreiber;
import com.dan.orddemo.generator.audio.KlangSynth;
import com.dan.orddemo.generator.audio.PrueftonSchreiber;
import com.dan.orddemo.generator.bild.FilmMaler;
import com.dan.orddemo.generator.dokument.Dokumente;
import com.dan.orddemo.generator.dokument.Pruefdokumente;
import com.dan.orddemo.generator.fehler.Fehlerfaelle;
import com.dan.orddemo.generator.bild.SzenenMaler;
import com.dan.orddemo.generator.format.BildMetadaten;
import com.dan.orddemo.generator.format.BildSchreiber;
import com.dan.orddemo.generator.format.Metadatensoll;
import com.dan.orddemo.generator.format.PixelSumme;
import com.dan.orddemo.generator.format.PruefbildSchreiber;
import com.dan.orddemo.generator.video.AtomSchreiber;
import com.dan.orddemo.generator.video.AviSchreiber;
import com.dan.orddemo.generator.video.MovSchreiber;

/**
 * Medien-Generator des Kuestenarchivs (ORD_DEMO, Stufe 2): Bilder (2a), Klaenge (2b),
 * Filme, Dokumente und Fehlerfaelle (2c); Nachtrag 3b: Pruefbilder in
 * Formatvarianten und die Pixel-Pruefsumme der verlustfreien Bilder;
 * Nachtrag 3c: Prueftoene, Pruef-Filme und Pruef-Dokumente, fuenf weitere
 * Fehlerfaelle, Ton-Pruefsumme, Bitrate und Kennungen nach Oracle.
 * Nachtrag 7a: neun Pruefbilder fuer die Metadaten (P43 ... P51) und je Bild
 * die Sollwerte von getMetadata ("metadaten" im Manifest).
 * Nachtrag 7b: Zeitstempel der GPX-Spur (D08) berichtigt, ihre Sollwerte
 * ("spur" im Manifest).
 * Nachtrag 7c: je Dokument Wortzahl und Pruefsumme der Wortfolge ("text" im
 * Manifest); keine Datei aendert sich.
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
    public static final String VERSION = "7c";

    /**
     * Software-Angabe in den Medien - ohne Stand, damit sich die Dateien nicht
     * mit jedem Stand des Generators aendern (wie bei den Bildern).
     */
    public static final String SOFTWARE = "ORD_DEMO MedienGenerator";

    private static final Charset UTF8 = Charset.forName("UTF-8");

    private final File ziel;
    private final List<Ergebnis> ergebnisse = new ArrayList<Ergebnis>();
    /** Bereits erzeugte Medien nach Kennung - Quellen fuer die Fehlerfaelle. */
    private final Map<String, byte[]> erzeugt = new HashMap<String, byte[]>();
    /** Sollwerte zum Text nach Kennung, fuer Fehlerfaelle aus einem Dokument (Nachtrag 7c). */
    private final Map<String, Textsoll> texte = new HashMap<String, Textsoll>();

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
        System.out.println();
        System.out.println("Video");
        for (VideoAuftrag a : Katalog.videos()) {
            erzeugeVideo(a);
        }
        List<Auftrag> alle = new ArrayList<Auftrag>();
        alle.addAll(Katalog.bilder());
        alle.addAll(Katalog.audio());
        alle.addAll(Katalog.videos());
        alle.addAll(Katalog.dokumente());
        // Das Merkblatt (D09) zaehlt den Bestand von Stufe 2c; die Fehlerfaelle aus Nachtrag 3c
        // (F15 ...) bleiben aussen vor, damit die Archivdokumente Byte fuer Byte gleich bleiben.
        for (FehlerAuftrag f : Katalog.fehlerfaelle()) {
            if (f.getNummer() <= 14) {
                alle.add(f);
            }
        }
        System.out.println();
        System.out.println("Dokumente");
        for (DokumentAuftrag a : Katalog.dokumente()) {
            erzeugeDokument(a, alle);
        }
        System.out.println();
        System.out.println("Fehlerfaelle");
        for (FehlerAuftrag a : Katalog.fehlerfaelle()) {
            // F15 (PDF ohne Querverweise) und F19 (ein schliessendes Element fehlt): der Text der Quelle bleibt lesbar
            if (a.getEingriff() == Eingriff.PDF_OHNE_XREF || a.getEingriff() == Eingriff.XML_KAPUTT) {
                a.setTextsoll(texte.get(a.getQuelle()));
            }
            ablegen(a, Fehlerfaelle.erzeuge(a, erzeugt));
        }
        System.out.println();
        System.out.println("Pruefbilder (Formatvarianten)");
        for (PruefbildAuftrag a : Katalog.pruefbilder()) {
            erzeugePruefbild(a);
        }
        System.out.println();
        System.out.println("Prueftoene, Pruef-Filme, Pruef-Dokumente (Formatvarianten)");
        for (PrueftonAuftrag a : Katalog.prueftoene()) {
            erzeugePruefton(a);
        }
        for (PruefFilmAuftrag a : Katalog.prueffilme()) {
            erzeugePrueffilm(a);
        }
        for (PruefdokumentAuftrag a : Katalog.pruefdokumente()) {
            ablegen(a, Pruefdokumente.erzeuge(a));
        }
        System.out.println();
        System.out.println("Pruefbilder fuer die Metadaten (Nachtrag 7a)");
        for (PruefbildAuftrag a : Katalog.metadatenbilder()) {
            erzeugePruefbild(a);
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
        a.setPixelSha256(PixelSumme.archiv(a.getFormat(), bilder, daten));
        a.setMetadatensoll(Metadatensoll.archiv(a.getFormat(), m, bilder.get(0).getWidth(),
                                                bilder.get(0).getHeight()));
        ablegen(a, daten);
    }

    private void erzeugePruefbild(PruefbildAuftrag a) throws IOException {
        BildAuftrag motiv = a.motiv();
        BufferedImage bild = SzenenMaler.male(motiv).get(0);
        BildMetadaten m = new BildMetadaten(a.getTitel(), a.getBeschreibung(), a.getSchlagworte(),
                                            a.getAufnahmezeitIso(), a.getAufnahmezeitExif(),
                                            a.getOrt().getGemeinde(), a.getOrt().getBreite(),
                                            a.getOrt().getLaenge());
        PruefbildSchreiber.Pruefbild p = PruefbildSchreiber.kodiere(a.getFormat(), bild, m);
        a.setPixelSha256(p.pixelSha256);
        a.setMetadatensoll(p.metadaten);
        ablegen(a, p.daten);
    }

    private void erzeugeAudio(AudioAuftrag a) throws IOException {
        double[][] kanaele = KlangSynth.erzeuge(a);
        AudioMetadaten m = metadaten(a);
        byte[] daten = AudioSchreiber.kodiere(a.getFormat(), kanaele, a.getAbtastrate(), m);
        a.setTonSha256(AudioSchreiber.tonSha256(a.getFormat(), kanaele));
        ablegen(a, daten);
    }

    private void erzeugePruefton(PrueftonAuftrag a) throws IOException {
        double[][] kanaele = KlangSynth.erzeuge(a.klang());
        PrueftonSchreiber.Ergebnis e = PrueftonSchreiber.kodiere(a.getFormat(), kanaele, metadaten(a));
        a.setErgebnis(a.getFormat().dekodierbar() ? e.tonSha256 : null, e.einzelwerte);
        ablegen(a, e.daten);
    }

    private void erzeugePrueffilm(PruefFilmAuftrag a) throws IOException {
        final Prueffilm f = a.getFormat();
        VideoAuftrag maler = a.maler();
        double[][] ton = f.getTon() == null ? null
            : KlangSynth.fuerFilm(f.getTon(), a.getStartwert() + 1, f.getTonRate(), f.getTonKanaele(),
                                  a.getTonWerte(), FilmMaler.blitze(maler));
        final int n = f.getEinzelbilder();
        byte[] daten;
        if (f.istAvi()) {
            AviSchreiber.Modus modus = f == Prueffilm.AVI_DIB8 ? AviSchreiber.Modus.DIB8 : AviSchreiber.Modus.MJPG;
            final AviSchreiber avi = new AviSchreiber(f.getBreite(), f.getHoehe(), f.getRate(), f.getScale(), modus,
                                                      f == Prueffilm.AVI_ODML, f == Prueffilm.AVI_DIB8 ? 2835 : 0,
                                                      ton, f.getTonRate());
            FilmMaler.male(maler, (nr, bild) -> {
                if (nr < n) {
                    avi.bild(bild);
                }
            });
            daten = avi.fertig(metadaten(a));
            a.setErgebnis(avi.nutzBytes(), 0, avi.pixelSha256(), avi.tonSha256());
        } else {
            AtomSchreiber.Codec codec = f == Prueffilm.MOV_RAW_CO64 ? AtomSchreiber.Codec.RAW
                : f == Prueffilm.MP4_JPEG ? AtomSchreiber.Codec.MP4V_JPEG : AtomSchreiber.Codec.JPEG;
            final AtomSchreiber mov = new AtomSchreiber(f.getBreite(), f.getHoehe(), f.getRate() / f.getScale(),
                                                        codec, f == Prueffilm.MP4_JPEG,
                                                        f == Prueffilm.MOV_MDAT_VORN, f == Prueffilm.MOV_RAW_CO64,
                                                        f == Prueffilm.MOV_MDAT_VORN, ton, f.getTonRate());
            FilmMaler.male(maler, (nr, bild) -> {
                if (nr < n) {
                    mov.bild(bild);
                }
            });
            daten = mov.fertig(metadaten(a), quicktimeZeit(a));
            a.setErgebnis(mov.nutzBytes(), mov.filmDauer(), mov.pixelSha256(), mov.tonSha256());
        }
        ablegen(a, daten);
    }

    /** Aufnahmezeit in Sekunden seit 1904-01-01 (QuickTime-Zeitrechnung). */
    private static long quicktimeZeit(Auftrag a) {
        int[] z = a.getAufnahmezeit();
        return java.time.LocalDateTime.of(z[0], z[1], z[2], z[3], z[4])
                   .toEpochSecond(java.time.ZoneOffset.UTC) + 2082844800L;
    }

    private static AudioMetadaten metadaten(Auftrag a) {
        return new AudioMetadaten(a.getTitel(), a.getSammlung().getName(), a.getBeschreibung(),
                                  a.getSchlagworte(), a.getAufnahmedatum(), a.getOrt().getName(),
                                  a.getOrt().getBreite(), a.getOrt().getLaenge(),
                                  SOFTWARE);
    }

    private void erzeugeVideo(VideoAuftrag a) throws IOException {
        double[][] ton = a.getTon() == null ? null
            : KlangSynth.fuerFilm(a.getTon(), a.getStartwert() + 1, a.getTonRate(), a.getTonKanaele(),
                                  a.getTonWerte(), FilmMaler.blitze(a));
        byte[] daten;
        if (a.getFormat() == Videoformat.MOV_JPEG) {
            final MovSchreiber mov = new MovSchreiber(a.getBreite(), a.getHoehe(), a.getBildrate());
            FilmMaler.male(a, (nr, bild) -> mov.bild(bild));
            daten = mov.fertig(metadaten(a), quicktimeZeit(a));
            a.setErgebnis(mov.nutzBytes(), null, null);
        } else {
            final AviSchreiber avi = new AviSchreiber(a.getBreite(), a.getHoehe(), a.getBildrate(),
                                                      a.getFormat() == Videoformat.AVI_DIB, ton, a.getTonRate());
            FilmMaler.male(a, (nr, bild) -> avi.bild(bild));
            daten = avi.fertig(metadaten(a));
            a.setErgebnis(avi.nutzBytes(), avi.pixelSha256(), avi.tonSha256());
        }
        ablegen(a, daten);
    }

    private void erzeugeDokument(DokumentAuftrag a, List<Auftrag> alle) throws IOException {
        byte[] bild = null;
        int bw = 1200;
        int bh = 800;
        if (a.getInhalt() == Schriftstueck.POSTKARTE) {
            BufferedImage b = SzenenMaler.male(a.bild(bw, bh)).get(0);
            bild = BildSchreiber.jpegSchlicht(b, 0.85f);
        }
        ablegen(a, Dokumente.erzeuge(a, alle, bild, bw, bh));
        texte.put(a.getId(), a.getTextsoll());
    }

    private void ablegen(Auftrag a, byte[] daten) throws IOException {
        File datei = new File(ziel, a.getDatei().replace('/', File.separatorChar));
        schreibe(datei, daten);
        ergebnisse.add(new Ergebnis(a, daten.length, sha256(daten)));
        erzeugt.put(a.getId(), daten);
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
            j.feld("fehlerfall").wert(a.istFehlerfall());
            j.feld("variante").wert(a.istVariante());
            j.feld("soll").objektAuf();
            a.schreibeSollwerte(j, e.bytes, e.sha256);
            j.objektZu();
            if (a.getMetadatensoll() != null) {
                schreibeMetadaten(j, a.getMetadatensoll());
            }
            if (a.getTextsoll() != null) {
                j.feld("text").objektAuf();
                j.feld("woerter").wert(a.getTextsoll().getWoerter());
                j.feld("wortfolge_sha256").wert(a.getTextsoll().getWortfolgeSha256());
                j.objektZu();
            }
            if (a instanceof DokumentAuftrag && ((DokumentAuftrag) a).getSpursoll() != null) {
                Spursoll s = ((DokumentAuftrag) a).getSpursoll();
                j.feld("spur").objektAuf();
                j.feld("name").wert(s.getName());
                j.feld("punkte").wert(s.getPunkte());
                j.feld("wegpunkte").wert(s.getWegpunkte());
                j.feld("laenge_m").wert(s.getLaengeM());
                j.feld("beginn").wert(s.getBeginn());
                j.feld("ende").wert(s.getEnde());
                j.objektZu();
            }
            j.objektZu();
        }
        j.listeZu();
        j.objektZu();

        schreibe(new File(ziel, "manifest.json"), j.toString().getBytes(UTF8));
    }

    /** Nachtrag 7a: was getMetadata liefern muss (siehe Metadatensoll). */
    private static void schreibeMetadaten(Json j, Metadatensoll s) {
        j.feld("metadaten").objektAuf();
        j.feld("dokumente").texte(s.getDokumente());
        j.feld("felder").listeAuf();
        for (Metadatensoll.Feld f : s.getFelder()) {
            j.objektAuf();
            j.feld("dokument").wert(f.dokument);
            j.feld("feld").wert(f.name);
            j.feld("nr").wert(f.nr);
            j.feld("wert").wert(f.wert);
            j.objektZu();
        }
        j.listeZu();
        j.feld("ausgelassen").texte(s.getAusgelassen());
        j.feld("kaputt").texte(s.getKaputt());
        j.objektZu();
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
