package com.dan.ordx.metadaten;

import java.nio.charset.StandardCharsets;
import java.util.ArrayList;
import java.util.List;

/**
 * IPTC-IIM (ab 0.7.0): Datensaetze aus Photoshop-Ressourcen (JPEG APP13,
 * TIFF-Tag 34377) oder direkt (TIFF-Tag 33723), als Dokument nach Oracles
 * Schema iptc.
 *
 * Wie Oracle: die Datensaetze 2:00 ... 2:135 aus der Liste des Schemas, in
 * dessen Reihenfolge; Text als ISO-8859-1, Zeichen, die XML nicht erlaubt,
 * als Leerzeichen. Dazu, was Oracle nicht konnte: sagt 1:90 UTF-8 an
 * (ESC % G), ist der Text UTF-8. Felder mit einem Wert nehmen den ersten;
 * 2:26/2:27 und 2:80/2:85 werden der Reihe nach zu Paaren. Dringlichkeit 1
 * laesst Oracles Schema nicht zu (2 bis 8): Hinweis ORDX-0810.
 */
final class Iptc {

    static final String NS = "http://xmlns.oracle.com/ord/meta/iptc";

    /** Ein Datensatz: Record, Nummer, Daten. */
    static final class Satz {
        final int record;
        final int nummer;
        final byte[] daten;

        Satz(int record, int nummer, byte[] daten) {
            this.record = record;
            this.nummer = nummer;
            this.daten = daten;
        }
    }

    /** Elemente des Schemas in seiner Reihenfolge: Name und Datensatz (Paare gesondert). */
    private static final Object[][] FELDER = {
        {"objectName", 5}, {"editStatus", 7}, {"urgency", 10}, {"category", 15},
        {"supplementalCategory*", 20}, {"fixtureIdentifier", 22}, {"keyword*", 25},
        {"contentLocation", 26}, {"instructions", 40}, {"dateCreated", 55}, {"timeCreated", 60},
        {"digitalCreationDate", 62}, {"digitalCreationTime", 63}, {"byline", 80}, {"city", 90},
        {"subLocation", 92}, {"provinceState", 95}, {"country", 100}, {"location", 101},
        {"transmissionReference", 103}, {"headline", 105}, {"credit", 110}, {"source", 115},
        {"copyright", 116}, {"contact*", 118}, {"caption", 120}, {"captionWriter*", 122}, {"languageId", 135},
    };

    private Iptc() {
    }

    /** Die IIM-Daten aus Photoshop-Ressourcen ("8BIM", Kennung 0x0404); null, wenn keine. */
    static byte[] ausRessourcen(byte[] b, int off) throws Metadatenfehler {
        int p = off;
        while (p + 12 <= b.length) {
            if (b[p] != '8' || b[p + 1] != 'B' || b[p + 2] != 'I' || b[p + 3] != 'M') {
                throw new Metadatenfehler("Photoshop-Ressource ohne 8BIM bei " + (p - off));
            }
            int id = ((b[p + 4] & 0xFF) << 8) | (b[p + 5] & 0xFF);
            int nl = b[p + 6] & 0xFF;
            int q = p + 6 + ((nl + 2) & ~1);
            if (q + 4 > b.length) {
                throw new Metadatenfehler("Photoshop-Ressource " + id + " abgeschnitten");
            }
            long groesse = TiffStruktur.u32(b, q, true);
            q += 4;
            if (q + groesse > b.length) {
                throw new Metadatenfehler("Photoshop-Ressource " + id + " mit " + groesse + " Byte reicht ueber das Ende");
            }
            if (id == 0x0404) {
                byte[] d = new byte[(int) groesse];
                System.arraycopy(b, q, d, 0, d.length);
                return d;
            }
            p = q + (int) ((groesse + 1) & ~1L);
        }
        return null;
    }

    /** Zerlegt IIM in Datensaetze. */
    static List<Satz> saetze(byte[] b) throws Metadatenfehler {
        List<Satz> l = new ArrayList<Satz>();
        int p = 0;
        while (p < b.length) {
            if (b[p] == 0 && allesNull(b, p)) {
                break;
            }
            if (b[p] != 0x1C) {
                throw new Metadatenfehler("IIM-Datensatz ohne 0x1C bei " + p);
            }
            if (p + 5 > b.length) {
                throw new Metadatenfehler("IIM-Datensatz bei " + p + " abgeschnitten");
            }
            int rec = b[p + 1] & 0xFF;
            int nr = b[p + 2] & 0xFF;
            int len = ((b[p + 3] & 0xFF) << 8) | (b[p + 4] & 0xFF);
            p += 5;
            if ((len & 0x8000) != 0) {
                int k = len & 0x7FFF;
                if (k > 4 || p + k > b.length) {
                    throw new Metadatenfehler("IIM-Laenge mit " + k + " Byte bei " + (p - 5));
                }
                long n = 0;
                for (int i = 0; i < k; i++) {
                    n = (n << 8) | (b[p + i] & 0xFF);
                }
                p += k;
                if (n > Integer.MAX_VALUE) {
                    throw new Metadatenfehler("IIM-Datensatz zu lang");
                }
                len = (int) n;
            }
            if (p + len > b.length) {
                throw new Metadatenfehler("IIM-Datensatz " + rec + ":" + nr + " reicht ueber das Ende");
            }
            byte[] d = new byte[len];
            System.arraycopy(b, p, d, 0, len);
            l.add(new Satz(rec, nr, d));
            p += len;
        }
        return l;
    }

    private static boolean allesNull(byte[] b, int p) {
        for (int i = p; i < b.length; i++) {
            if (b[i] != 0) {
                return false;
            }
        }
        return true;
    }

    /** Das Dokument; null, wenn kein Datensatz des Schemas vorkommt. */
    static String dokument(List<Satz> saetze, List<String> hinweise) {
        boolean utf8 = false;
        for (Satz s : saetze) {
            if (s.record == 1 && s.nummer == 90 && s.daten.length >= 3 && s.daten[0] == 0x1B
                && s.daten[1] == 0x25 && s.daten[2] == 0x47) {
                utf8 = true;
            }
        }
        StringBuilder sb = new StringBuilder(1024);
        int n = 0;
        List<byte[]> rv = alle(saetze, 0);
        if (!rv.isEmpty()) {
            byte[] d = rv.get(0);
            if (d.length == 2) {
                Xmltext.element(sb, "  ", "recordVersion", null, Integer.toString(((d[0] & 0xFF) << 8) | (d[1] & 0xFF)));
                n++;
            } else {
                hinweise.add("IPTC 2:00 recordVersion mit " + d.length + " statt 2 Byte");
            }
        }
        for (Object[] f : FELDER) {
            String name = (String) f[0];
            int nr = (Integer) f[1];
            boolean mehrere = name.endsWith("*");
            if (mehrere) {
                name = name.substring(0, name.length() - 1);
            }
            if (nr == 26) {
                n += paare(sb, "contentLocation", "code", "name", alle(saetze, 26), alle(saetze, 27), utf8, true);
                continue;
            }
            if (nr == 80) {
                n += paare(sb, "byline", "author", "authorTitle", alle(saetze, 80), alle(saetze, 85), utf8, false);
                continue;
            }
            List<byte[]> werte = alle(saetze, nr);
            for (int i = 0; i < werte.size() && (mehrere || i == 0); i++) {
                String t = text(werte.get(i), utf8);
                if (nr == 10) {
                    t = t.trim();
                    if (!t.matches("[2-8]")) {
                        hinweise.add("IPTC 2:10 urgency \"" + t + "\" (das Schema erlaubt 2 bis 8)");
                        continue;
                    }
                } else if (nr == 55 || nr == 62) {
                    String d = datum(t.trim());
                    if (d == null) {
                        hinweise.add("IPTC 2:" + nr + " " + name + " \"" + t + "\" ist kein Datum (JJJJMMTT)");
                        continue;
                    }
                    t = d;
                }
                Xmltext.element(sb, "  ", name, null, t);
                n++;
            }
        }
        if (n == 0) {
            return null;
        }
        return "<iptcMetadata xmlns=\"" + NS + "\">\n" + sb + "</iptcMetadata>\n";
    }

    private static int paare(StringBuilder sb, String name, String erstes, String zweites, List<byte[]> a,
                             List<byte[]> b, boolean utf8, boolean zweitesPflicht) {
        int n = Math.max(a.size(), b.size());
        for (int i = 0; i < n; i++) {
            sb.append("  <").append(name).append(">\n");
            Xmltext.element(sb, "    ", erstes, null, i < a.size() ? text(a.get(i), utf8) : "");
            if (i < b.size()) {
                Xmltext.element(sb, "    ", zweites, null, text(b.get(i), utf8));
            } else if (zweitesPflicht) {
                Xmltext.element(sb, "    ", zweites, null, "");
            }
            sb.append("  </").append(name).append(">\n");
        }
        return n;
    }

    private static List<byte[]> alle(List<Satz> saetze, int nr) {
        List<byte[]> l = new ArrayList<byte[]>();
        for (Satz s : saetze) {
            if (s.record == 2 && s.nummer == nr) {
                l.add(s.daten);
            }
        }
        return l;
    }

    private static String text(byte[] d, boolean utf8) {
        return utf8 ? new String(d, StandardCharsets.UTF_8) : new String(d, StandardCharsets.ISO_8859_1);
    }

    /** JJJJMMTT als xsd:date; null, wenn es keins ist. */
    static String datum(String s) {
        if (!s.matches("[0-9]{8}")) {
            return null;
        }
        try {
            return ExifDokument.datum(s.substring(0, 4) + ":" + s.substring(4, 6) + ":" + s.substring(6, 8));
        } catch (Exception e) {
            return null;
        }
    }
}
