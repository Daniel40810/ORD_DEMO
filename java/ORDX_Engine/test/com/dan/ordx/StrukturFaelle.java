package com.dan.ordx;

import com.dan.ordx.quelle.ByteQuelle;
import com.dan.ordx.werkzeug.JsonLeser;
import com.dan.ordx.xml.MediumXml;
import java.io.File;
import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.nio.file.Files;
import java.text.SimpleDateFormat;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.Date;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;

/**
 * Pruefung des Beobachters (Stufe 4c, ORDX 0.4.1) an allen Medien aus
 * media/manifest.json:
 *
 * 1. Ohne Wirkung: Mit und ohne Beobachter entstehen dasselbe JSON und
 *    dasselbe XML (comments) - in STRUKTUR und in VOLL.
 * 2. Jeder Befund kommt beim Beobachter an, genau einmal und in derselben
 *    Folge wie im Ergebnis; jede Stelle liegt im Inhalt.
 * 3. Jeder Block liegt im Inhalt (oder es steht ein Befund dabei), hat einen
 *    Eltern-Block nach der Regel in Beobachter und einen Kopf, der in den
 *    Block passt.
 * 4. Bei Formaten mit lueckenloser Blockkette decken die Bloecke der Ebene 0
 *    den Inhalt ohne Luecke und ohne Ueberlappung ab.
 * 5. Die Befunde der Fehlerfaelle stehen an der erwarteten Stelle.
 *
 * Ohne JUnit: in NetBeans mit "Run File" (Umschalt+F6) starten. Protokoll:
 * doc/pruefung/stufe4c_strukturfaelle.txt.
 */
public final class StrukturFaelle {

    /** Formate, deren Bloecke der Ebene 0 den Inhalt lueckenlos abdecken (in VOLL). */
    private static final Set<String> LUECKENLOS = new HashSet<String>(Arrays.asList(
            "JFIF", "PNGF", "GIFF", "BMPF", "WBMP", "PBMF", "PGMF", "PPMF", "PNMF", "TGAF", "RASF",
            "WAVE", "AUFF", "AIFF", "AIFC", "AVI", "MOOV", "MP4", "MP4A",
            "TEXT", "HTML", "XML", "GPX", "CSV", "RTF"));

    private static final StringBuilder PROTOKOLL = new StringBuilder();
    private static int ok;
    private static int fehler;

    /** Ein gemeldeter Block. */
    static final class Block {
        final int ebene;
        final String kennung;
        final long versatz;
        final long laenge;
        final int kopf;
        final String text;
        Block eltern;
        final List<Block> kinder = new ArrayList<Block>();

        Block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
            this.ebene = ebene;
            this.kennung = kennung;
            this.versatz = versatz;
            this.laenge = laenge;
            this.kopf = kopf;
            this.text = text;
        }

        boolean enthaelt(long p) {
            return p >= versatz && p < versatz + Math.max(1, laenge);
        }
    }

    /** Nimmt alles auf und baut den Baum nach der Regel in Beobachter. */
    static final class Aufnahme extends Beobachter {
        final List<Block> bloecke = new ArrayList<Block>();
        final List<Befund> befunde = new ArrayList<Befund>();
        final List<Long> stellen = new ArrayList<Long>();
        final List<String> regelbrueche = new ArrayList<String>();
        final Map<Integer, List<Block>> jeEbene = new LinkedHashMap<Integer, List<Block>>();

        @Override
        public void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
            Block b = new Block(ebene, kennung, versatz, laenge, kopf, text);
            if (ebene > 0) {
                List<Block> oben = jeEbene.get(ebene - 1);
                if (oben == null || oben.isEmpty()) {
                    regelbrueche.add(kennung + " auf Ebene " + ebene + " ohne Block der Ebene " + (ebene - 1));
                } else {
                    Block e = null;
                    for (int i = oben.size() - 1; i >= 0 && e == null; i--) {
                        if (oben.get(i).enthaelt(versatz)) {
                            e = oben.get(i);
                        }
                    }
                    b.eltern = e != null ? e : oben.get(oben.size() - 1);
                    b.eltern.kinder.add(b);
                }
            }
            List<Block> l = jeEbene.get(ebene);
            if (l == null) {
                l = new ArrayList<Block>();
                jeEbene.put(ebene, l);
            }
            l.add(b);
            bloecke.add(b);
        }

        @Override
        public void befund(Befund b, long versatz) {
            befunde.add(b);
            stellen.add(versatz);
        }

        long stelle(String code) {
            for (int i = 0; i < befunde.size(); i++) {
                if (befunde.get(i).code().equals(code)) {
                    return stellen.get(i);
                }
            }
            return Long.MIN_VALUE;
        }

        /** Kennung des innersten Blocks, der p enthaelt (kleinste Laenge), oder null. */
        Block innerster(long p) {
            Block best = null;
            for (Block b : bloecke) {
                if (b.laenge > 0 && b.enthaelt(p) && (best == null || b.laenge < best.laenge)) {
                    best = b;
                }
            }
            return best;
        }
    }

    private StrukturFaelle() {
    }

    public static void main(String[] args) throws IOException {
        File repo = repo(new File("."));
        File media = new File(repo, "media");
        String text = new String(Files.readAllBytes(new File(media, "manifest.json").toPath()), StandardCharsets.UTF_8);
        @SuppressWarnings("unchecked")
        Map<String, Object> manifest = (Map<String, Object>) JsonLeser.lesen(text);
        @SuppressWarnings("unchecked")
        List<Map<String, Object>> liste = (List<Map<String, Object>>) manifest.get("medien");
        zeile("ORDX StrukturFaelle - Engine " + Version.ENGINE + ", Teilstufe " + Version.TEILSTUFE);
        zeile("Lauf " + new SimpleDateFormat("dd.MM.yyyy HH:mm:ss", Locale.ROOT).format(new Date()) + " - Java "
                + System.getProperty("java.version") + " - " + liste.size() + " Medien");
        zeile("");

        int gleich = 0;
        int bloecke = 0;
        int befunde = 0;
        int mitStelle = 0;
        int lueckenlos = 0;
        long zeitOhne = 0;
        long zeitMit = 0;
        List<String> abweichend = new ArrayList<String>();
        List<String> regel = new ArrayList<String>();
        List<String> luecken = new ArrayList<String>();
        Map<String, Aufnahme> aufnahmen = new LinkedHashMap<String, Aufnahme>();
        Map<String, Integer> laengen = new LinkedHashMap<String, Integer>();
        zeile(String.format(Locale.ROOT, "%-4s %-6s %-8s %7s %6s %8s  %s", "ID", "Format", "Status", "Bloecke",
                "Ebenen", "Befunde", "Abdeckung Ebene 0"));
        for (Map<String, Object> m : liste) {
            String id = (String) m.get("id");
            String datei = (String) m.get("datei");
            byte[] d = Files.readAllBytes(new File(media, datei).toPath());
            String name = new File(datei).getName();
            laengen.put(id, d.length);
            boolean alleGleich = true;
            Aufnahme voll = null;
            for (String tiefe : new String[] {"tiefe=struktur", "tiefe=voll"}) {
                long t0 = System.nanoTime();
                Ergebnis ohne = Ordx.analysieren(new ByteQuelle(d), name, Optionen.aus(tiefe));
                long t1 = System.nanoTime();
                Aufnahme a = new Aufnahme();
                Ergebnis mit = Ordx.analysieren(new ByteQuelle(d), name, Optionen.aus(tiefe), null, null, a);
                long t2 = System.nanoTime();
                zeitOhne += t1 - t0;
                zeitMit += t2 - t1;
                boolean g = ohne.alsJson().equals(mit.alsJson()) && MediumXml.schreiben(ohne).equals(MediumXml.schreiben(mit));
                if (!g) {
                    alleGleich = false;
                    abweichend.add(id + " (" + tiefe + "): " + ohne.alsJson() + " <> " + mit.alsJson());
                }
                // Befunde vollstaendig, in Folge, Stellen im Inhalt
                List<String> codesE = new ArrayList<String>();
                for (Befund b : mit.befunde()) {
                    codesE.add(b.code());
                }
                List<String> codesB = new ArrayList<String>();
                for (Befund b : a.befunde) {
                    codesB.add(b.code());
                }
                if (!codesE.equals(codesB)) {
                    regel.add(id + " (" + tiefe + "): Befunde im Ergebnis " + codesE + ", beim Beobachter " + codesB);
                }
                for (int i = 0; i < a.stellen.size(); i++) {
                    long s = a.stellen.get(i);
                    if (s < -1 || s > d.length) {
                        regel.add(id + ": Befund " + a.befunde.get(i).code() + " an Stelle " + s + " ausserhalb (0.."
                                + d.length + ")");
                    }
                }
                if (tiefe.endsWith("voll")) {
                    voll = a;
                    regel.addAll(praefix(id, a.regelbrueche));
                    pruefeBloecke(id, d.length, mit, a, regel);
                }
            }
            if (alleGleich) {
                gleich++;
            }
            aufnahmen.put(id, voll);
            bloecke += voll.bloecke.size();
            befunde += voll.befunde.size();
            for (long s : voll.stellen) {
                if (s >= 0) {
                    mitStelle++;
                }
            }
            Ergebnis e = Ordx.analysieren(new ByteQuelle(d), name, Optionen.aus("tiefe=voll"));
            String format = e.format() == null ? "-" : e.format().kennung();
            boolean kette = LUECKENLOS.contains(format);
            String abdeckung = abdeckung(voll, d.length, kette);
            if (kette && e.status() != Stufe.FEHLER && d.length > 0) {
                if (abdeckung.startsWith("lueckenlos")) {
                    lueckenlos++;
                } else {
                    luecken.add(id + " " + format + ": " + abdeckung);
                }
            }
            int ebenen = 0;
            for (Block b : voll.bloecke) {
                ebenen = Math.max(ebenen, b.ebene + 1);
            }
            zeile(String.format(Locale.ROOT, "%-4s %-6s %-8s %7d %6d %8d  %s", id, format, e.status(),
                    voll.bloecke.size(), ebenen, voll.befunde.size(), abdeckung));
        }
        zeile("");
        int n = liste.size();
        pruefe("1 Mit und ohne Beobachter dasselbe JSON und XML (STRUKTUR und VOLL)", gleich == n,
                gleich + " von " + n + (abweichend.isEmpty() ? "" : "; " + abweichend.get(0)));
        pruefe("2/3 Befunde vollstaendig, Stellen und Bloecke im Inhalt, Eltern nach der Regel", regel.isEmpty(),
                regel.isEmpty() ? bloecke + " Bloecke, " + befunde + " Befunde, davon " + mitStelle + " mit Stelle"
                : regel.size() + " Verstoesse, z. B. " + regel.subList(0, Math.min(5, regel.size())));
        pruefe("4 Lueckenlose Abdeckung bei Blockketten-Formaten", luecken.isEmpty(),
                lueckenlos + " Medien lueckenlos" + (luecken.isEmpty() ? "" : "; Luecken: " + luecken));
        pruefe("  Beobachter kostet hoechstens das Doppelte", zeitMit <= 2 * zeitOhne + 2_000_000_000L,
                String.format(Locale.ROOT, "ohne %d ms, mit %d ms", zeitOhne / 1_000_000, zeitMit / 1_000_000));

        zeile("");
        zeile("5 Befunde der Fehlerfaelle an ihrer Stelle");
        stelle(aufnahmen, laengen, "F02", "ORDX-0202", "Ende", "SOI/Scan bis zum Ende");
        stelle(aufnahmen, laengen, "F05", "ORDX-0203", "CRC", "CRC-Feld des Blocks");
        stelle(aufnahmen, laengen, "F08", "ORDX-0302", "Ende", "Ende der abgeschnittenen Tondaten");
        stelle(aufnahmen, laengen, "F10", "ORDX-0402", "ohne", "Index fehlt: ohne Stelle");
        stelle(aufnahmen, laengen, "F11", "ORDX-0201", "Ende", "GIF nur Kopf: Farbtabelle fehlt am Ende");
        stelle(aufnahmen, laengen, "F12", "ORDX-0204", "Ende", "BMP: Bilddaten enden zu frueh");
        stelle(aufnahmen, laengen, "F15", "ORDX-0506", "Ende", "PDF: startxref fehlt am Ende");
        stelle(aufnahmen, laengen, "F16", "ORDX-0404", "stco", "Verweis im stco-Eintrag");
        stelle(aufnahmen, laengen, "F18", "ORDX-0304", "Kopf", "AU: Datenversatz im Kopf");
        stelle(aufnahmen, laengen, "F19", "ORDX-0508", "Text", "XML: Stelle des Fehlers im Text");

        zeile("");
        zeile("Aufbau einiger Medien (gekuerzt)");
        for (String id : new String[] {"B01", "B04", "A01", "V01", "V03", "F05", "F16"}) {
            Aufnahme a = aufnahmen.get(id);
            if (a != null) {
                zeile("  " + id + ":");
                List<Block> wurzeln = new ArrayList<Block>();
                for (Block b : a.bloecke) {
                    if (b.eltern == null) {
                        wurzeln.add(b);
                    }
                }
                int[] z = {0};
                baum(wurzeln, z);
            }
        }

        zeile("");
        zeile(ok + " bestanden, " + fehler + " fehlgeschlagen");
        File doc = new File(repo, "doc/pruefung");
        if (doc.isDirectory()) {
            File aus = new File(doc, "stufe4c_strukturfaelle.txt");
            Files.write(aus.toPath(), PROTOKOLL.toString().getBytes(StandardCharsets.UTF_8));
            System.out.println("Protokoll: " + aus);
        }
        if (fehler > 0) {
            System.exit(1);
        }
    }

    /** Baum nach Versatz geordnet, wie ORD_Studio ihn zeigt (hoechstens 16 Zeilen je Medium). */
    private static void baum(List<Block> l, int[] z) {
        List<Block> sortiert = new ArrayList<Block>(l);
        sortiert.sort((x, y) -> Long.compare(x.versatz, y.versatz));
        for (Block b : sortiert) {
            if (z[0] >= 16) {
                if (z[0]++ == 16) {
                    zeile("    ...");
                }
                return;
            }
            z[0]++;
            zeile(String.format(Locale.ROOT, "    %s%-14s %8d %8d  %s", einzug(b.ebene), b.kennung, b.versatz,
                    b.laenge, b.text == null ? "" : b.text));
            baum(b.kinder, z);
        }
    }

    private static List<String> praefix(String id, List<String> l) {
        List<String> r = new ArrayList<String>();
        for (String s : l) {
            r.add(id + ": " + s);
        }
        return r;
    }

    private static String einzug(int ebene) {
        StringBuilder sb = new StringBuilder();
        for (int i = 0; i < ebene; i++) {
            sb.append("  ");
        }
        return sb.toString();
    }

    /** Invarianten der Bloecke eines Mediums. */
    private static void pruefeBloecke(String id, long n, Ergebnis e, Aufnahme a, List<String> regel) {
        boolean ueber = false;
        for (Block b : a.bloecke) {
            if (b.versatz < 0 || b.laenge < 0 || b.versatz > n || b.ebene < 0 || b.ebene > 16) {
                regel.add(id + ": Block " + b.kennung + " bei " + b.versatz + " mit Laenge " + b.laenge + " auf Ebene "
                        + b.ebene);
            }
            if (b.kopf < 0 || b.kopf > Math.max(b.laenge, 0) && b.versatz + b.kopf <= n) {
                regel.add(id + ": Block " + b.kennung + " mit Kopf " + b.kopf + " bei Laenge " + b.laenge);
            }
            if (b.versatz + b.laenge > n) {
                ueber = true;
            }
            if (b.kennung == null || b.kennung.isEmpty()) {
                regel.add(id + ": Block ohne Kennung bei " + b.versatz);
            }
        }
        if (ueber && e.befunde().isEmpty()) {
            regel.add(id + ": ein Block reicht ueber das Ende, aber es gibt keinen Befund");
        }
        if (n > 0 && e.format() != null && a.bloecke.isEmpty() && e.erkannt() == null) {
            regel.add(id + ": keine Bloecke gemeldet (" + e.format().kennung() + ")");
        }
    }

    /** Abdeckung des Inhalts: Kette = durch die Bloecke der Ebene 0, sonst durch alle Bloecke. */
    private static String abdeckung(Aufnahme a, long n, boolean kette) {
        List<Block> l = kette ? a.jeEbene.get(0) : a.bloecke;
        if (l == null || l.isEmpty()) {
            return n == 0 ? "leer" : "keine Bloecke";
        }
        List<long[]> z = new ArrayList<long[]>();
        for (Block b : l) {
            if (b.laenge > 0) {
                z.add(new long[] {b.versatz, Math.min(n, b.versatz + b.laenge)});
            }
        }
        z.sort((x, y) -> Long.compare(x[0], y[0]));
        long pos = 0;
        long luecke = 0;
        long doppelt = 0;
        for (long[] x : z) {
            if (x[0] > pos) {
                luecke += x[0] - pos;
            } else if (x[0] < pos && kette) {
                doppelt += Math.max(0, Math.min(pos, x[1]) - x[0]);
            }
            pos = Math.max(pos, x[1]);
        }
        luecke += Math.max(0, n - pos);
        if (luecke == 0 && doppelt == 0) {
            return "lueckenlos";
        }
        return String.format(Locale.ROOT, "%.1f %% %s(Luecken %d, doppelt %d Byte)",
                100.0 * (n - luecke) / Math.max(1, n), kette ? "Kette " : "alle Ebenen ", luecke, doppelt);
    }

    /** Erwartete Stelle eines Befunds: am Ende, ohne Stelle, oder im Block mit dieser Kennung. */
    private static void stelle(Map<String, Aufnahme> aufnahmen, Map<String, Integer> laengen, String id, String code,
            String wo, String was) {
        Aufnahme a = aufnahmen.get(id);
        if (a == null) {
            pruefe(id + " " + code + ": " + was, false, "Medium fehlt");
            return;
        }
        long s = a.stelle(code);
        long n = laengen.get(id);
        if (s == Long.MIN_VALUE) {
            pruefe(id + " " + code + ": " + was, false, "Befund fehlt; Befunde " + codes(a));
            return;
        }
        boolean passt;
        String ist;
        if (wo.equals("Ende")) {
            passt = s == n;
            ist = "Stelle " + s + " von " + n;
        } else if (wo.equals("ohne")) {
            passt = s == -1;
            ist = "Stelle " + s;
        } else {
            Block b = a.innerster(Math.min(s, n - 1));
            Block k = b;
            while (k != null && !k.kennung.equals(wo) && !k.kennung.startsWith(wo)) {
                k = k.eltern;
            }
            passt = s >= 0 && k != null;
            ist = "Stelle " + s + (b == null ? "" : " in " + b.kennung + (b.text == null ? "" : " (" + b.text + ")"));
        }
        pruefe(id + " " + code + ": " + was, passt, ist);
    }

    private static String codes(Aufnahme a) {
        List<String> l = new ArrayList<String>();
        for (Befund b : a.befunde) {
            l.add(b.code());
        }
        return l.toString();
    }

    static File repo(File start) {
        File d = start.getAbsoluteFile();
        for (int i = 0; i < 6 && d != null; i++) {
            if (new File(d, "media/manifest.json").isFile()) {
                return d;
            }
            d = d.getParentFile();
        }
        throw new IllegalStateException("media/manifest.json nicht gefunden ab " + start);
    }

    private static void pruefe(String was, boolean bedingung, String info) {
        if (bedingung) {
            ok++;
        } else {
            fehler++;
        }
        zeile((bedingung ? "OK      " : "FEHLER  ") + was + (info == null ? "" : " - " + info));
    }

    private static void zeile(String s) {
        System.out.println(s);
        PROTOKOLL.append(s).append('\n');
    }
}
