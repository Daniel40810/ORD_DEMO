package com.dan.orddemo.generator.dokument;

import java.io.IOException;
import java.nio.charset.Charset;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.time.format.DateTimeFormatter;
import java.time.format.TextStyle;
import java.util.ArrayList;
import java.util.List;
import java.util.Locale;
import java.util.Random;

import com.dan.orddemo.generator.Auftrag;
import com.dan.orddemo.generator.DokumentAuftrag;
import com.dan.orddemo.generator.Ort;
import com.dan.orddemo.generator.Sammlung;
import com.dan.orddemo.generator.Spursoll;
import com.dan.orddemo.generator.Textsoll;

/**
 * Erzeugt die Begleitdokumente des K\u00fcstenarchivs. Alle Inhalte sind erfunden
 * (Logbuch, Gezeiten, Z\u00e4hlungen, Messwerte) und als fiktiv gekennzeichnet.
 * Jeder Text wird zus\u00e4tzlich als sichtbarer Klartext gesammelt; darin m\u00fcssen
 * die Suchbegriffe des Auftrags vorkommen.
 */
public final class Dokumente {

    private static final String ARCHIV = "K\u00fcstenarchiv ORD_DEMO";
    private static final String SOFTWARE = "ORD_DEMO MedienGenerator";
    private static final Locale DE = Locale.GERMANY;
    /** Zeit in GPX: UTC mit Sekunden (Nachtrag 7b). */
    private static final DateTimeFormatter UTC = DateTimeFormatter.ofPattern("yyyy-MM-dd'T'HH:mm:ss'Z'", Locale.ROOT);

    private final DokumentAuftrag d;
    private final List<Auftrag> archiv;
    private final Random r;
    /** Sichtbarer Text des Dokuments, f\u00fcr die Pr\u00fcfung der Suchbegriffe. */
    private final StringBuilder sichtbar = new StringBuilder();
    /**
     * Der ganze Text, den ein Leser aus der Datei herausziehen muss, in der
     * Folge der Datei (Nachtrag 7c): bei HTML mit title und alt, bei XML mit
     * Zahlen und Attributen, die ein Wort ab vier Buchstaben enthalten.
     */
    private final StringBuilder voll = new StringBuilder();

    private Dokumente(DokumentAuftrag d, List<Auftrag> archiv) {
        this.d = d;
        this.archiv = archiv;
        this.r = new Random(d.getStartwert());
    }

    /**
     * @param archiv alle Medien des Archivs (f\u00fcr Verweise und \u00dcbersichten)
     * @param bild   JPEG f\u00fcr Dokumente mit Abbildung, sonst null
     */
    public static byte[] erzeuge(DokumentAuftrag d, List<Auftrag> archiv, byte[] bild, int bildBreite,
                                 int bildHoehe) throws IOException {
        Dokumente x = new Dokumente(d, archiv);
        byte[] daten;
        switch (d.getInhalt()) {
            case LOGBUCH:          daten = x.textdatei(x.ganz(x.logbuch())); break;
            case GEZEITEN:         daten = x.textdatei(x.ganz(x.gezeiten())); break;
            case ROBBENZAEHLUNG:   daten = x.textdatei(x.ganz(x.robbenzaehlung())); break;
            case LEUCHTTURM_SEITE: daten = x.textdatei(x.leuchtturmSeite()); break;
            case STRANDFUEHRER:    daten = x.textdatei(x.strandfuehrer()); break;
            case PROTOKOLL:        daten = x.textdatei(x.protokoll()); break;
            case WETTERDATEN:      daten = x.textdatei(x.wetterdaten()); break;
            case WANDERUNG:        daten = x.textdatei(x.wanderung()); break;
            case MERKBLATT:        daten = x.merkblatt(); break;
            default:               daten = x.postkarte(bild, bildBreite, bildHoehe); break;
        }
        for (String begriff : d.getSuchbegriffe()) {
            if (x.sichtbar.indexOf(begriff) < 0) {
                throw new IOException(d.getId() + ": Suchbegriff fehlt im Text: " + begriff);
            }
            if (x.voll.indexOf(begriff) < 0) {
                throw new IOException(d.getId() + ": Suchbegriff fehlt im ganzen Text: " + begriff);
            }
        }
        d.setTextsoll(new Textsoll(x.voll.toString()));
        return daten;
    }

    // ------------------------------------------------------------ Hilfen

    private byte[] textdatei(List<String> zeilen) throws IOException {
        String nl = d.getZeilenumbruch();
        StringBuilder sb = new StringBuilder();
        for (String z : zeilen) {
            sb.append(z).append(nl);
        }
        Charset cs = Charset.forName(d.getZeichensatz());
        if (!cs.newEncoder().canEncode(sb)) {
            throw new IOException(d.getId() + ": Text passt nicht in " + d.getZeichensatz());
        }
        byte[] text = sb.toString().getBytes(cs);
        if (!d.mitBom()) {
            return text;
        }
        byte[] mit = new byte[text.length + 3];
        mit[0] = (byte) 0xEF;
        mit[1] = (byte) 0xBB;
        mit[2] = (byte) 0xBF;
        System.arraycopy(text, 0, mit, 3, text.length);
        return mit;
    }

    /** Zeile, die auch im sichtbaren Text z\u00e4hlt. */
    private String sicht(String s) {
        sichtbar.append(s).append('\n');
        return t(s);
    }

    /** Text, der beim Herausziehen dazugeh\u00f6rt (Nachtrag 7c). */
    private String t(String s) {
        voll.append(s).append('\n');
        return s;
    }

    /** Reiner Text (TXT, CSV): die ganze Datei z\u00e4hlt, Trennzeichen sind keine W\u00f6rter. */
    private List<String> ganz(List<String> zeilen) {
        voll.setLength(0);
        for (String z : zeilen) {
            t(z);
        }
        return zeilen;
    }

    private static String komma(double v, int stellen) {
        return String.format(DE, "%." + stellen + "f", v);
    }

    /** Eine Nachkommastelle mit Punkt. */
    private static String punkt(double v) {
        return String.format(Locale.ROOT, "%.1f", v);
    }

    private static String html(String s) {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;");
    }

    private List<Auftrag> medienAm(Ort ort) {
        List<Auftrag> l = new ArrayList<Auftrag>();
        for (Auftrag a : archiv) {
            if (a.getOrt() == ort && !a.istFehlerfall() && a != d) {
                l.add(a);
            }
        }
        return l;
    }

    private static String artName(String art) {
        switch (art) {
            case "BILD":  return "Bild";
            case "AUDIO": return "Ton";
            case "VIDEO": return "Film";
            default:      return "Dokument";
        }
    }

    private int[] datum() {
        return d.getAufnahmezeit();
    }

    // ----------------------------------------------------------- Logbuch

    private List<String> logbuch() {
        List<String> z = new ArrayList<String>();
        z.add(sicht("LOGBUCH  Kutter \u201eSeeschwalbe\u201c (fiktiv) \u00b7 Heimathafen B\u00fcsum"));
        z.add("==================================================================");
        z.add(sicht("Fanggebiet: Norderpiep und S\u00fcderpiep \u00b7 Fang: Krabben (Nordseegarnelen)"));
        z.add(sicht("Alle Angaben erfunden \u2013 Beispieltext f\u00fcr das " + ARCHIV + "."));
        z.add("");
        z.add(sicht("Datum       Aus    Ein    Wind   See  Fang (kg)  Bemerkung"));
        z.add("----------  -----  -----  -----  ---  ---------  ------------------------------------");
        String[] richtung = {"W", "SW", "NW", "N", "O", "SO", "S"};
        String[] bemerkung = {"M\u00f6wen folgen dem Kutter beim Sieben", "Seehunde auf der Sandbank gesehen",
                              "Netz geflickt", "Nebel bis 7 Uhr, Nebelhorn geh\u00f6rt", "ruhige Fahrt",
                              "Kegelrobbe am Priel", "Fang gekocht und gesiebt an Bord", "D\u00fcnung aus West"};
        LocalDate tag = LocalDate.of(2026, 6, 1);
        for (int i = 0; i < 16; i++) {
            int bft = 2 + r.nextInt(6);
            String wind = richtung[r.nextInt(richtung.length)] + " " + bft;
            int see = Math.max(1, bft - 2 + r.nextInt(2));
            String zeile;
            if (bft >= 7) {
                zeile = String.format(DE, "%s  --:--  --:--  %-5s  %3d  %9s  %s", tag, wind, see, "-",
                                      "Hafentag wegen Sturm");
            } else {
                int aus = 3 * 60 + 30 + r.nextInt(150);
                int ein = aus + 9 * 60 + r.nextInt(180);
                zeile = String.format(DE, "%s  %02d:%02d  %02d:%02d  %-5s  %3d  %9d  %s", tag, aus / 60, aus % 60,
                                      ein / 60, ein % 60, wind, see, 150 + r.nextInt(330),
                                      bemerkung[r.nextInt(bemerkung.length)]);
            }
            z.add(sicht(zeile));
            tag = tag.plusDays(1 + (r.nextInt(4) == 0 ? 1 : 0));
        }
        z.add("");
        z.add(sicht("Unterschrift Schiffsf\u00fchrer: ___________________   (fiktiv)"));
        return z;
    }

    // ---------------------------------------------------------- Gezeiten

    private List<String> gezeiten() {
        List<String> z = new ArrayList<String>();
        z.add(sicht("Gezeitentafel B\u00fcsum - Juni 2026"));
        z.add(sicht("(fiktiv, vereinfachte Rechnung mit einer Halbtagstide - nicht f\u00fcr die Navigation!)"));
        z.add(sicht("Zeiten in MESZ, H\u00f6hen in Metern \u00fcber einem angenommenen Kartennull"));
        z.add("");
        z.add(sicht("Tag            1. Tide         2. Tide         3. Tide         4. Tide         Hinweis"));
        z.add("-------------  --------------  --------------  --------------  --------------  -----------");
        double periode = 12 * 60 + 25.2;                    // Minuten
        double springAbstand = 14.765 * 24 * 60;
        double ersteHw = 5 * 60 + 12;                       // 1. Juni, 05:12
        double springzeit = 3 * 24 * 60;                    // angenommene Springtide am 4. Juni
        LocalDate tag = LocalDate.of(2026, 6, 1);
        for (int t = 0; t < 30; t++) {
            List<String> ereignisse = new ArrayList<String>();
            double tagesAnfang = t * 24 * 60.0;
            double springPhase = 0;
            int kVon = (int) Math.floor((tagesAnfang - ersteHw) / periode) - 1;
            for (int k = kVon; k < kVon + 5; k++) {
                for (int nw = 0; nw < 2; nw++) {
                    double zeit = ersteHw + k * periode + nw * periode / 2;
                    if (zeit < tagesAnfang || zeit >= tagesAnfang + 24 * 60) {
                        continue;
                    }
                    double phase = Math.cos(2 * Math.PI * (zeit - springzeit) / springAbstand);
                    springPhase = phase;
                    double hoehe = nw == 0 ? 3.3 + 0.35 * phase : 0.3 - 0.25 * phase;
                    int minuten = (int) Math.round(zeit - tagesAnfang);
                    ereignisse.add(String.format(DE, "%s %02d:%02d %s", nw == 0 ? "HW" : "NW",
                                                 minuten / 60, minuten % 60, komma(hoehe, 1)));
                }
            }
            java.util.Collections.sort(ereignisse, (a, b) -> a.substring(3).compareTo(b.substring(3)));
            StringBuilder zeile = new StringBuilder();
            zeile.append(tag.getDayOfWeek().getDisplayName(TextStyle.SHORT, DE).substring(0, 2)).append(' ')
                 .append(String.format(DE, "%02d.%02d.%04d", tag.getDayOfMonth(), tag.getMonthValue(), tag.getYear()));
            for (int k = 0; k < 4; k++) {
                zeile.append("  ").append(String.format(DE, "%-14s", k < ereignisse.size() ? ereignisse.get(k) : ""));
            }
            zeile.append("  ").append(springPhase > 0.9 ? "Springzeit" : springPhase < -0.9 ? "Nippzeit" : "");
            z.add(sicht(zeile.toString().replaceAll("\\s+$", "")));
            tag = tag.plusDays(1);
        }
        z.add("");
        z.add(sicht("HW = Hochwasser, NW = Niedrigwasser. Springzeit: besonders hoher Tidenhub, Nippzeit: geringer."));
        z.add(sicht("Erzeugt f\u00fcr das " + ARCHIV + " - Werte frei erfunden."));
        return z;
    }

    // ------------------------------------------------------ Robbenz\u00e4hlung

    /** Gemeinsame Z\u00e4hldaten f\u00fcr CSV und RTF: Datum, Ort, Sandbank, Seehunde, Heuler, Kegelrobben, Bemerkung. */
    private static List<String[]> robbendaten() {
        Random r = new Random(20260801L);
        String[][] baenke = {{"FRIEDRICHSKOOG", "Robbenbank Ost"}, {"FRIEDRICHSKOOG", "Robbenbank West"},
                             {"BUESUM", "Hochsand"}, {"WESTERHEVER", "Au\u00dfensand"}, {"HELGOLAND", "D\u00fcnenriff"}};
        String[] bemerkungen = {"", "", "Sicht gut; leichter Dunst", "Z\u00e4hlung \"vorl\u00e4ufig\"", "", "Boote in der N\u00e4he",
                                "", "Heuler am Sp\u00fclsaum gemeldet", ""};
        List<String[]> l = new ArrayList<String[]>();
        LocalDate tag = LocalDate.of(2026, 4, 6);
        while (tag.getMonthValue() <= 9) {
            for (String[] b : baenke) {
                boolean helgoland = "HELGOLAND".equals(b[0]);
                boolean sommer = tag.getMonthValue() == 6 || tag.getMonthValue() == 7;
                int seehunde = helgoland ? 5 + r.nextInt(20) : 40 + r.nextInt(140);
                int heuler = sommer && !helgoland ? 4 + r.nextInt(26) : 0;
                int kegel = helgoland ? 30 + r.nextInt(90) : r.nextInt(4);
                double dauer = 1.0 + 0.5 * r.nextInt(3);
                String bemerkung = bemerkungen[r.nextInt(bemerkungen.length)];
                if (heuler == 0 && bemerkung.contains("Heuler")) {
                    bemerkung = "";
                }
                l.add(new String[] {tag.toString(), b[0], b[1], String.valueOf(seehunde), String.valueOf(heuler),
                                    String.valueOf(kegel), komma(dauer, 1), bemerkung});
            }
            tag = tag.plusDays(14);
        }
        return l;
    }

    private static String ortName(String kuerzel) {
        return Ort.valueOf(kuerzel).getGemeinde();
    }

    private static String csvFeld(String s) {
        if (s.contains(";") || s.contains("\"") || s.contains("\n")) {
            return "\"" + s.replace("\"", "\"\"") + "\"";
        }
        return s;
    }

    private List<String> robbenzaehlung() {
        List<String> z = new ArrayList<String>();
        z.add(sicht("Datum;Ort;Sandbank;Seehunde;davon Heuler;Kegelrobben;Dauer (h);Bemerkung"));
        for (String[] e : robbendaten()) {
            StringBuilder sb = new StringBuilder();
            String[] felder = {e[0], ortName(e[1]), e[2], e[3], e[4], e[5], e[6], e[7]};
            for (int i = 0; i < felder.length; i++) {
                sb.append(i > 0 ? ";" : "").append(csvFeld(felder[i]));
            }
            z.add(sicht(sb.toString()));
        }
        return z;
    }

    // --------------------------------------------------------- HTML (UTF-8)

    private List<String> leuchtturmSeite() {
        Ort ort = d.getOrt();
        List<String> z = new ArrayList<String>();
        z.add("<!DOCTYPE html>");
        z.add("<html lang=\"de\">");
        z.add("<head>");
        z.add("<meta charset=\"utf-8\">");
        z.add("<title>" + html(t(d.getTitel())) + "</title>");
        z.add("<meta name=\"description\" content=\"Begleittext zum Leuchtturm Westerheversand auf Eiderstedt \u2013 "
              + "fiktiver Beispieltext des K\u00fcstenarchivs.\">");
        z.add("<meta name=\"keywords\" content=\"Leuchtturm, Westerhever, Eiderstedt, Nordsee, Salzwiesen, K\u00fcstenarchiv\">");
        z.add("<meta name=\"author\" content=\"" + ARCHIV + "\">");
        z.add("<meta name=\"generator\" content=\"" + SOFTWARE + "\">");
        z.add(String.format(Locale.ROOT, "<meta name=\"geo.position\" content=\"%.3f;%.3f\">", ort.getBreite(), ort.getLaenge()));
        z.add("<style>");
        z.add("  body { font-family: Georgia, serif; max-width: 46em; margin: 2em auto; padding: 0 1em; color: #1f2a33; background: #f7f4ee; }");
        z.add("  h1 { color: #c81e1e; margin-bottom: .2em; } .unter { color: #5b6b77; margin-top: 0; }");
        z.add("  figure { margin: 1.5em 0; } img { max-width: 100%; height: auto; border: 1px solid #ccc; }");
        z.add("  figcaption { font-size: .9em; color: #5b6b77; } table { border-collapse: collapse; width: 100%; }");
        z.add("  th, td { text-align: left; padding: .3em .5em; border-bottom: 1px solid #d8d2c4; } th { background: #e9e3d6; }");
        z.add("</style>");
        z.add("</head>");
        z.add("<body>");
        z.add("<header>");
        z.add("<h1>" + sichtH("Leuchtturm Westerheversand") + "</h1>");
        z.add("<p class=\"unter\">" + sichtH("Begleittext zum " + ARCHIV + " \u00b7 Sammlung " + d.getSammlung().getName()) + "</p>");
        z.add("</header>");
        Auftrag titelbild = null;
        for (Auftrag a : medienAm(ort)) {
            if ("BILD".equals(a.getArt()) && a.getSammlung() == Sammlung.LEUCHTTURM) {
                titelbild = a;
                break;
            }
        }
        if (titelbild != null) {
            z.add("<figure>");
            z.add("<img src=\"../" + html(titelbild.getDatei()) + "\" alt=\"" + html(t(titelbild.getTitel())) + "\">");
            z.add("<figcaption>" + sichtH(titelbild.getId() + " \u2013 " + titelbild.getTitel()) + "</figcaption>");
            z.add("</figure>");
        }
        z.add("<p>" + sichtH("Der rot-wei\u00df gestreifte Turm steht in den Salzwiesen vor Westerhever auf der Halbinsel "
              + "Eiderstedt, flankiert von zwei W\u00e4rterh\u00e4usern. Bei Ebbe reicht der Blick weit \u00fcber das Watt; "
              + "nachts streicht das Leuchtfeuer \u00fcber Deich, Wiesen und Wasser.") + "</p>");
        z.add("<p>" + sichtH("Im K\u00fcstenarchiv erscheint der Leuchtturm zu allen Tageszeiten: im Morgenlicht, "
              + "bei Nacht mit drehendem Feuer, im Nebel und als kleine Animation. Dazu kommen ein "
              + "Zweiton-Nebelsignal als Tonaufnahme und eine Deichwanderung als GPX-Strecke.") + "</p>");
        z.add("<h2>" + sichtH("Medien vom Westerheversand im Archiv") + "</h2>");
        z.add("<table>");
        t("Kennung Art Titel");
        z.add("<thead><tr><th>Kennung</th><th>Art</th><th>Titel</th></tr></thead>");
        z.add("<tbody>");
        for (Auftrag a : medienAm(ort)) {
            z.add("<tr><td>" + t(a.getId()) + "</td><td>" + t(artName(a.getArt())) + "</td><td><a href=\"../"
                  + html(a.getDatei()) + "\">" + sichtH(a.getTitel()) + "</a></td></tr>");
        }
        z.add("</tbody>");
        z.add("</table>");
        z.add("<h2>" + t("Hinweis") + "</h2>");
        z.add("<p>" + sichtH("Dieser Text ist ein Begleittext f\u00fcr das Beispielarchiv und erhebt keinen Anspruch auf "
              + "Vollst\u00e4ndigkeit. Alle Medien sind synthetisch erzeugt.") + "</p>");
        z.add("<footer><p class=\"unter\">" + sichtH(ARCHIV + " \u00b7 " + d.getAufnahmedatum()) + "</p></footer>");
        z.add("</body>");
        z.add("</html>");
        return z;
    }

    /** HTML-escapter Text, der zugleich in den sichtbaren Text eingeht. */
    private String sichtH(String s) {
        sichtbar.append(s).append('\n');
        return html(t(s));
    }

    // ------------------------------------------------ HTML 4.01 (ISO-8859-1)

    private List<String> strandfuehrer() {
        List<String> z = new ArrayList<String>();
        z.add("<!DOCTYPE HTML PUBLIC \"-//W3C//DTD HTML 4.01 Transitional//EN\" \"http://www.w3.org/TR/html4/loose.dtd\">");
        z.add("<HTML LANG=\"de\">");
        z.add("<HEAD>");
        z.add("<META HTTP-EQUIV=\"Content-Type\" CONTENT=\"text/html; charset=ISO-8859-1\">");
        z.add("<TITLE>" + html(t(d.getTitel())) + "</TITLE>");
        z.add("<META NAME=\"keywords\" CONTENT=\"Strand, Strandkorb, Ostsee, Timmendorfer Strand, K&uuml;stenarchiv\">");
        z.add("<META NAME=\"author\" CONTENT=\"" + ARCHIV + "\">");
        z.add("</HEAD>");
        z.add("<BODY BGCOLOR=\"#F4EFE2\" TEXT=\"#1F2A33\" LINK=\"#1F4E79\">");
        sicht("Strandf\u00fchrer Timmendorfer Strand");
        z.add("<H1>Strandf&uuml;hrer Timmendorfer Strand</H1>");
        // Umlaute teils als Entit\u00e4ten, teils als Bytes in ISO-8859-1 - beides muss ein Leser verstehen
        sicht("Ein kleiner Begleiter f\u00fcr einen Tag an der Ostsee");
        z.add("<P><I>Ein kleiner Begleiter f&uuml;r einen Tag an der Ostsee</I></P>");
        z.add("<H2>" + sichtH("Am Strand") + "</H2>");
        z.add("<P>" + sichtH("Feiner Sand, flaches Wasser und lange Reihen bunter Strandk\u00f6rbe pr\u00e4gen den Strand. "
              + "Wer einen Strandkorb mieten m\u00f6chte, fragt am besten fr\u00fch am Morgen bei der Strandkorbvermietung.") + "</P>");
        z.add("<H2>" + sichtH("Tipps") + "</H2>");
        z.add("<UL>");
        String[] tipps = {"Die Badestelle mit Aufsicht ist durch Flaggen gekennzeichnet.",
                          "Sonnenschutz nicht vergessen - auch bei Wind und Wolken.",
                          "M\u00f6wen bitte nicht f\u00fcttern; sie stibitzen gern Fischbr\u00f6tchen.",
                          "Muscheln und Steine sammeln: sch\u00f6ne Andenken aus der Ostsee.",
                          "Abends lohnt der Blick \u00fcber das Wasser - die Sonne steht dann im Westen."};
        for (String t : tipps) {
            z.add("<LI>" + sichtH(t));
        }
        z.add("</UL>");
        z.add("<H2>" + sichtH("Im Archiv") + "</H2>");
        z.add("<TABLE BORDER=\"1\" CELLPADDING=\"4\" CELLSPACING=\"0\">");
        t("Kennung Art Titel");
        z.add("<TR><TH>Kennung</TH><TH>Art</TH><TH>Titel</TH></TR>");
        for (Auftrag a : medienAm(d.getOrt())) {
            z.add("<TR><TD>" + t(a.getId()) + "</TD><TD>" + t(artName(a.getArt())) + "</TD><TD><A HREF=\"../"
                  + html(a.getDatei()) + "\">" + sichtH(a.getTitel()) + "</A></TD></TR>");
        }
        z.add("</TABLE>");
        z.add("<P><SMALL>" + sichtH("Fiktiver Beispieltext \u00b7 " + ARCHIV) + "</SMALL></P>");
        z.add("</BODY>");
        z.add("</HTML>");
        return z;
    }

    // ---------------------------------------------------------------- RTF

    /** RTF-Text im Dokument: z\u00e4hlt zum sichtbaren und zum ganzen Text. */
    private String rtf(String s) {
        return rtfInfo(t(s));
    }

    /** RTF-Text: Sonderzeichen als \'xx in Windows-1252, Steuerzeichen maskiert; so allein nur in \info. */
    private String rtfInfo(String s) {
        sichtbar.append(s).append('\n');
        StringBuilder sb = new StringBuilder();
        byte[] b = s.getBytes(Charset.forName("windows-1252"));
        for (byte x : b) {
            int c = x & 0xFF;
            if (c == '\\' || c == '{' || c == '}') {
                sb.append('\\').append((char) c);
            } else if (c >= 0x80) {
                sb.append(String.format(Locale.ROOT, "\\'%02x", c));
            } else {
                sb.append((char) c);
            }
        }
        return sb.toString();
    }

    private List<String> protokoll() {
        int[] z0 = datum();
        List<String> z = new ArrayList<String>();
        z.add("{\\rtf1\\ansi\\ansicpg1252\\deff0\\deflang1031");
        z.add("{\\fonttbl{\\f0\\fswiss\\fcharset0 Arial;}{\\f1\\fmodern\\fcharset0 Courier New;}}");
        z.add("{\\colortbl;\\red31\\green78\\blue121;\\red110\\green127\\blue128;\\red200\\green30\\blue30;}");
        z.add("{\\info{\\title " + rtfInfo(d.getTitel()) + "}{\\subject "
              + rtfInfo("Robbenz\u00e4hlung " + d.getOrt().getName())
              + "}{\\author " + rtfInfo(ARCHIV) + "}{\\keywords " + rtfInfo("Seehunde, Heuler, Kegelrobben, Wattenmeer")
              + "}{\\comment " + rtfInfo("Fiktiver Beispieltext") + "}"
              + String.format(Locale.ROOT, "{\\creatim\\yr%d\\mo%d\\dy%d\\hr%d\\min%d}}", z0[0], z0[1], z0[2], z0[3], z0[4]));
        z.add("\\paperw11906\\paperh16838\\margl1417\\margr1417\\margt1417\\margb1134");
        z.add("\\pard\\sa120\\f0\\fs36\\b\\cf1 " + rtf("Beobachtungsprotokoll") + "\\b0\\cf0\\par");
        z.add("\\pard\\sa240\\fs22\\cf2 " + rtf(d.getOrt().getName() + " \u00b7 Saison 2026 \u00b7 fiktive Werte") + "\\cf0\\par");
        z.add("\\pard\\sa160\\fs22 " + rtf("Gez\u00e4hlt wurden die Tiere auf den Sandb\u00e4nken vor der Station bei "
              + "Niedrigwasser. Jungtiere (Heuler) sind gesondert ausgewiesen.") + "\\par");
        z.add("\\pard\\sa60\\tx1900\\tx4300\\tx5700\\tx7000\\b " + rtf("Datum") + "\\tab " + rtf("Sandbank")
              + "\\tab " + rtf("Seehunde") + "\\tab " + rtf("Heuler") + "\\tab " + rtf("Kegelrobben") + "\\b0\\par");
        int summe = 0;
        int summeHeuler = 0;
        for (String[] e : robbendaten()) {
            if (!d.getOrt().name().equals(e[1])) {
                continue;
            }
            z.add("\\pard\\sa20\\tx1900\\tx4300\\tx5700\\tx7000\\f1\\fs20 " + rtf(e[0]) + "\\tab " + rtf(e[2])
                  + "\\tab " + rtf(e[3]) + "\\tab " + rtf(e[4]) + "\\tab " + rtf(e[5]) + "\\f0\\fs22\\par");
            summe += Integer.parseInt(e[3]);
            summeHeuler += Integer.parseInt(e[4]);
        }
        z.add("\\pard\\sb200\\sa120\\b " + rtf("Summe aller Z\u00e4hlungen: " + summe + " Seehunde, davon "
              + summeHeuler + " Heuler.") + "\\b0\\par");
        z.add("\\pard\\sa120\\i " + rtf("Hinweis: Alle Zahlen sind erfunden und dienen nur als Beispiel f\u00fcr das "
              + ARCHIV + ".") + "\\i0\\par");
        z.add("}");
        return z;
    }

    // ---------------------------------------------------------------- XML

    private List<String> wetterdaten() {
        Ort ort = d.getOrt();
        List<String> z = new ArrayList<String>();
        LocalDateTime start = LocalDateTime.of(2026, 9, 25, 0, 0);
        z.add("<?xml version=\"1.0\" encoding=\"UTF-8\"?>");
        z.add("<!-- " + d.getTitel() + " - fiktiv, synthetisch erzeugt fuer das " + ARCHIV + " -->");
        z.add("<wetterdaten xmlns=\"urn:ord-demo:kuestenarchiv:wetter:1\" version=\"1.0\" erzeugt_von=\"" + t(SOFTWARE) + "\">");
        t("HELG");
        z.add(String.format(Locale.ROOT, "  <station kennung=\"HELG\" name=\"%s\" breite=\"%.3f\" laenge=\"%.3f\" hoehe_m=\"4\"/>",
                            sicht(ort.getName()), ort.getBreite(), ort.getLaenge()));
        z.add("  <zeitraum von=\"" + start + ":00\" bis=\"" + start.plusHours(47) + ":00\" schritt=\"PT1H\"/>");
        z.add("  <hinweis>" + sicht("Fiktive Messreihe: Ein Sturmtief zieht am zweiten Tag mit Gewitter durch.") + "</hinweis>");
        String[] richtungen = {"S", "SSW", "SW", "WSW", "W", "WNW", "NW"};
        for (int h = 0; h < 48; h++) {
            double front = Math.exp(-Math.pow((h - 38) / 5.0, 2));      // Durchzug um Stunde 38
            double druck = 1012 - 16 * (1 / (1 + Math.exp(-(h - 34) / 4.0))) + 9 * (1 / (1 + Math.exp(-(h - 42) / 3.0)))
                           + 0.4 * Math.sin(h * 0.7);
            double temp = 14.5 + 2.2 * Math.sin((h % 24 - 9) / 24.0 * 2 * Math.PI) - 3 * front;
            int bft = (int) Math.round(3 + 6 * front + (h > 30 ? 1 : 0) + r.nextInt(2) * 0.5);
            int boeen = (int) Math.round(bft * bft * 1.9 + 10 + 25 * front);
            String richtung = richtungen[Math.min(richtungen.length - 1, h / 7)];
            double regen = front > 0.3 ? 2 + 9 * front * r.nextDouble() : (r.nextInt(8) == 0 ? 0.2 : 0.0);
            int sicht = (int) Math.round(Math.max(1, 25 - 22 * front));
            z.add("  <messung zeit=\"" + start.plusHours(h) + ":00\">");
            z.add("    <temperatur einheit=\"\u00b0C\">" + t(punkt(temp)) + "</temperatur>");
            z.add(String.format(Locale.ROOT, "    <wind richtung=\"%s\" staerke_bft=\"%d\" boeen_kmh=\"%d\"/>", richtung, bft, boeen));
            z.add("    <luftdruck einheit=\"hPa\">" + t(punkt(druck)) + "</luftdruck>");
            z.add("    <niederschlag einheit=\"mm\">" + t(punkt(regen)) + "</niederschlag>");
            z.add("    <sicht einheit=\"km\">" + t(String.valueOf(sicht)) + "</sicht>");
            if (h == 37 || h == 38) {
                z.add("    <bemerkung>" + sicht("Gewitter mit Starkregen und Sturmb\u00f6en") + "</bemerkung>");
            } else if (bft >= 8) {
                z.add("    <bemerkung>" + sicht("Sturmb\u00f6en aus " + richtung) + "</bemerkung>");
            }
            z.add("  </messung>");
        }
        z.add("</wetterdaten>");
        return z;
    }

    // ---------------------------------------------------------------- GPX

    private List<String> wanderung() {
        Ort ziel = d.getOrt();
        int[] z0 = datum();
        // Aufnahmezeit ist Ortszeit (MESZ); GPX verlangt UTC
        LocalDateTime start = LocalDateTime.of(z0[0], z0[1], z0[2], z0[3], z0[4]).minusHours(2);
        double[][] wegpunkte = {
            {54.3772, 8.6905, 3}, {54.3768, 8.6800, 7}, {54.3761, 8.6690, 7}, {54.3752, 8.6580, 7},
            {54.3744, 8.6520, 3}, {54.3738, 8.6470, 2}, {ziel.getBreite(), ziel.getLaenge(), 2}};
        List<double[]> punkte = new ArrayList<double[]>();
        for (int i = 0; i < wegpunkte.length - 1; i++) {
            double[] a = wegpunkte[i];
            double[] b = wegpunkte[i + 1];
            double dy = (b[0] - a[0]) * 111320;
            double dx = (b[1] - a[1]) * 111320 * Math.cos(Math.toRadians(a[0]));
            int schritte = Math.max(1, (int) Math.round(Math.hypot(dx, dy) / 42));   // 30 s bei 1,4 m/s
            for (int k = 0; k < schritte; k++) {
                double t = (double) k / schritte;
                double wackeln = (r.nextDouble() - 0.5) * 0.00006;
                punkte.add(new double[] {a[0] + (b[0] - a[0]) * t + wackeln, a[1] + (b[1] - a[1]) * t + wackeln,
                                         a[2] + (b[2] - a[2]) * t});
            }
        }
        punkte.add(wegpunkte[wegpunkte.length - 1]);
        double minB = 90, maxB = -90, minL = 180, maxL = -180;
        for (double[] p : punkte) {
            minB = Math.min(minB, p[0]);
            maxB = Math.max(maxB, p[0]);
            minL = Math.min(minL, p[1]);
            maxL = Math.max(maxL, p[1]);
        }
        List<String> z = new ArrayList<String>();
        z.add("<?xml version=\"1.0\" encoding=\"UTF-8\"?>");
        z.add("<gpx version=\"1.1\" creator=\"" + SOFTWARE + "\" xmlns=\"http://www.topografix.com/GPX/1/1\"");
        z.add("     xmlns:xsi=\"http://www.w3.org/2001/XMLSchema-instance\"");
        z.add("     xsi:schemaLocation=\"http://www.topografix.com/GPX/1/1 http://www.topografix.com/GPX/1/1/gpx.xsd\">");
        z.add("  <metadata>");
        z.add("    <name>" + sicht(d.getTitel()) + "</name>");
        z.add("    <desc>" + sicht("Fiktive Deichwanderung vom Parkplatz \u00fcber den Deich und durch die Salzwiesen "
              + "zum Leuchtturm. Koordinaten ungef\u00e4hr.") + "</desc>");
        z.add("    <author><name>" + t(ARCHIV) + "</name></author>");
        z.add("    <time>" + UTC.format(start) + "</time>");
        z.add("    <keywords>" + t("Deichwanderung, Leuchtturm, Westerhever, Eiderstedt") + "</keywords>");
        z.add(String.format(Locale.ROOT, "    <bounds minlat=\"%.6f\" minlon=\"%.6f\" maxlat=\"%.6f\" maxlon=\"%.6f\"/>",
                            minB, minL, maxB, maxL));
        z.add("  </metadata>");
        z.add(String.format(Locale.ROOT, "  <wpt lat=\"%.6f\" lon=\"%.6f\"><ele>3</ele><name>%s</name><sym>%s</sym></wpt>",
                            wegpunkte[0][0], wegpunkte[0][1], sicht("Parkplatz am Deich (fiktiv)"), t("Parking Area")));
        z.add(String.format(Locale.ROOT, "  <wpt lat=\"%.6f\" lon=\"%.6f\"><ele>2</ele><name>%s</name><sym>%s</sym></wpt>",
                            ziel.getBreite(), ziel.getLaenge(), sicht(ziel.getName()), t("Lighthouse")));
        z.add("  <trk>");
        z.add("    <name>" + sicht("Deichwanderung") + "</name>");
        z.add("    <type>" + t("Wanderung") + "</type>");
        z.add("    <trkseg>");
        // Nachtrag 7b: bis 7a stand hier start.plusSeconds(30 * i) + ":00Z" - LocalDateTime
        // laesst bei vollen Minuten die Sekunden weg, bei halben stand "05:28:30:00Z" (ungueltig)
        List<double[]> geschrieben = new ArrayList<double[]>();
        for (int i = 0; i < punkte.size(); i++) {
            double[] p = punkte.get(i);
            String breite = String.format(Locale.ROOT, "%.6f", p[0]);
            String laenge = String.format(Locale.ROOT, "%.6f", p[1]);
            z.add(String.format(Locale.ROOT, "      <trkpt lat=\"%s\" lon=\"%s\"><ele>%.1f</ele><time>%s</time></trkpt>",
                                breite, laenge, p[2], UTC.format(start.plusSeconds(30L * i))));
            geschrieben.add(new double[] {Double.parseDouble(breite), Double.parseDouble(laenge)});
        }
        d.setSpursoll(new Spursoll("Deichwanderung", geschrieben, 2, UTC.format(start),
                                   UTC.format(start.plusSeconds(30L * (punkte.size() - 1)))));
        z.add("    </trkseg>");
        z.add("  </trk>");
        z.add("</gpx>");
        return z;
    }

    // ----------------------------------------------------------- Merkblatt

    private byte[] merkblatt() {
        PdfSchreiber pdf = new PdfSchreiber();
        pdf.neueSeite();
        double x = PdfSchreiber.RAND;
        double breite = PdfSchreiber.BREITE - 2 * PdfSchreiber.RAND;
        double[] y = {PdfSchreiber.HOEHE - 72};

        pdf.farbe(0.784, 0.118, 0.118);
        pdf.rechteck(0, PdfSchreiber.HOEHE - 18, PdfSchreiber.BREITE, 18);
        pdf.text(x, y[0], 20, true, sichtP("Merkblatt: Leuchtt\u00fcrme im K\u00fcstenarchiv"));
        y[0] -= 20;
        pdf.farbe(0.36, 0.42, 0.47);
        pdf.text(x, y[0], 10, false, sichtP(ARCHIV + " \u00b7 Sammlung " + d.getSammlung().getName()
                                            + " \u00b7 Stand " + d.getAufnahmedatum()));
        y[0] -= 12;
        pdf.linie(x, y[0], x + breite, y[0], 0.8);
        y[0] -= 26;

        ueberschrift(pdf, x, y, "Wozu dieses Merkblatt?");
        absatz(pdf, x, y, breite, "Das K\u00fcstenarchiv ist ein Beispielbestand f\u00fcr Oracle Multimedia (ORDSYS). Alle "
               + "Bilder, T\u00f6ne, Filme und Dokumente sind synthetisch erzeugt. Dieses Merkblatt fasst zusammen, welche "
               + "Leuchtt\u00fcrme im Archiv vorkommen und welche Medien zu ihnen geh\u00f6ren.");

        ueberschrift(pdf, x, y, "Die Leuchtt\u00fcrme im Archiv");
        Ort[] tuerme = {Ort.WESTERHEVER, Ort.TRAVEMUENDE, Ort.DAHMESHOEVED};
        String[] darstellung = {"rot-wei\u00df gestreifter Turm mit zwei W\u00e4rterh\u00e4usern in den Salzwiesen",
                                "Turm aus Backstein am Ostseeufer", "wei\u00dfer Turm mit roten B\u00e4ndern \u00fcber der Ostsee"};
        for (int i = 0; i < tuerme.length; i++) {
            Ort o = tuerme[i];
            pdf.farbe(0.12, 0.31, 0.47);
            pdf.text(x, y[0], 11.5, true, sichtP(o.getName()));
            y[0] -= 14;
            pdf.farbe(0.12, 0.16, 0.2);
            StringBuilder ids = new StringBuilder();
            for (Auftrag a : archiv) {
                if (a.getOrt() == o && a.getSammlung() == Sammlung.LEUCHTTURM && !a.istFehlerfall()) {
                    ids.append(ids.length() > 0 ? ", " : "").append(a.getId());
                }
            }
            absatz(pdf, x + 12, y, breite - 12, "\u2022 " + o.getRegion() + ", Gemeinde " + o.getGemeinde()
                   + " \u00b7 Koordinaten " + komma(o.getBreite(), 3) + "\u00b0 N / " + komma(o.getLaenge(), 3) + "\u00b0 O");
            absatz(pdf, x + 12, y, breite - 12, "\u2022 Darstellung im Archiv: " + darstellung[i]);
            absatz(pdf, x + 12, y, breite - 12, "\u2022 Medien: " + ids);
            y[0] -= 4;
        }

        ueberschrift(pdf, x, y, "Das Archiv in Zahlen");
        int[] zahl = new int[5];
        for (Auftrag a : archiv) {
            if (a.istFehlerfall()) {
                zahl[4]++;
            } else {
                switch (a.getArt()) {
                    case "BILD":  zahl[0]++; break;
                    case "AUDIO": zahl[1]++; break;
                    case "VIDEO": zahl[2]++; break;
                    default:      zahl[3]++; break;
                }
            }
        }
        String[] namen = {"Bilder", "T\u00f6ne", "Filme", "Dokumente", "Fehlerf\u00e4lle"};
        String[] formate = {"JPEG, PNG, GIF, BMP, TIFF, Netpbm, TGA, Sun Raster", "WAV, AU, AIFF",
                            "AVI (Motion-JPEG, unkomprimiert), QuickTime", "TXT, CSV, HTML, RTF, XML, GPX, PDF",
                            "leer, abgeschnitten, falsche Endung, besch\u00e4digt ..."};
        for (int i = 0; i < namen.length; i++) {
            pdf.text(x + 12, y[0], 10.5, true, sichtP(namen[i]));
            pdf.text(x + 100, y[0], 10.5, false, sichtP(String.valueOf(zahl[i])));
            pdf.text(x + 140, y[0], 10.5, false, sichtP(formate[i]));
            y[0] -= 15;
        }
        y[0] -= 8;

        ueberschrift(pdf, x, y, "Hinweis");
        absatz(pdf, x, y, breite, "Die Koordinaten sind gerundet und nur ungef\u00e4hr. Beschreibungen beziehen sich auf "
               + "die Darstellung im Archiv, nicht auf die Bauwerke selbst. Bezugssystem WGS 84 (SRID 8307).");

        fuss(pdf, 1, 1);
        if (y[0] < 70) {
            throw new IllegalStateException("Merkblatt passt nicht auf eine Seite");
        }
        t(pdf.gesetzterText());
        return pdf.fertig(info(), null);
    }

    private void ueberschrift(PdfSchreiber pdf, double x, double[] y, String text) {
        pdf.farbe(0.784, 0.118, 0.118);
        pdf.text(x, y[0], 13, true, sichtP(text));
        pdf.farbe(0.12, 0.16, 0.2);
        y[0] -= 18;
    }

    private void absatz(PdfSchreiber pdf, double x, double[] y, double breite, String text) {
        sichtbar.append(text).append('\n');
        for (String zeile : PdfSchreiber.umbrechen(text, 10.5, breite)) {
            pdf.text(x, y[0], 10.5, false, zeile);
            y[0] -= 14;
        }
        y[0] -= 6;
    }

    private void fuss(PdfSchreiber pdf, int seite, int von) {
        pdf.farbe(0.36, 0.42, 0.47);
        pdf.linie(PdfSchreiber.RAND, 52, PdfSchreiber.BREITE - PdfSchreiber.RAND, 52, 0.5);
        pdf.text(PdfSchreiber.RAND, 38, 8.5, false, ARCHIV + " \u00b7 erzeugt mit " + SOFTWARE + " \u00b7 Seite " + seite + " von " + von);
    }

    private String sichtP(String s) {
        sichtbar.append(s).append('\n');
        return s;
    }

    private String[][] info() {
        int[] z = datum();
        String zeit = String.format(Locale.ROOT, "D:%04d%02d%02d%02d%02d00", z[0], z[1], z[2], z[3], z[4]);
        StringBuilder schlagworte = new StringBuilder();
        for (String s : d.getSchlagworte()) {
            schlagworte.append(schlagworte.length() > 0 ? ", " : "").append(s);
        }
        return new String[][] {
            {"Title", d.getTitel()}, {"Author", ARCHIV}, {"Subject", d.getBeschreibung()},
            {"Keywords", schlagworte.toString()}, {"Creator", SOFTWARE}, {"Producer", SOFTWARE},
            {"CreationDate", zeit}, {"ModDate", zeit}};
    }

    // ----------------------------------------------------------- Postkarte

    private byte[] postkarte(byte[] bild, int bildBreite, int bildHoehe) {
        PdfSchreiber pdf = new PdfSchreiber();
        double x = PdfSchreiber.RAND;
        double breite = PdfSchreiber.BREITE - 2 * PdfSchreiber.RAND;

        // Seite 1: Bildseite
        pdf.neueSeite();
        pdf.farbe(0.12, 0.31, 0.47);
        pdf.text(x, PdfSchreiber.HOEHE - 90, 24, true, sichtP("Gr\u00fc\u00dfe vom Niendorfer Hafen"));
        double bh = breite * bildHoehe / bildBreite;
        double by = PdfSchreiber.HOEHE - 120 - bh;
        pdf.bild(bild, bildBreite, bildHoehe, x, by, breite, bh);
        pdf.farbe(0.36, 0.42, 0.47);
        pdf.text(x, by - 18, 10, false, sichtP("Kutter im Niendorfer Hafen am Abend \u00b7 Postkarte aus dem " + ARCHIV));
        fuss(pdf, 1, 2);

        // Seite 2: Schreibseite
        pdf.neueSeite();
        double oben = PdfSchreiber.HOEHE - 90;
        double mitte = x + breite * 0.56;
        pdf.farbe(0.12, 0.31, 0.47);
        pdf.text(x, oben, 16, true, sichtP("Postkarte"));
        pdf.farbe(0.6, 0.62, 0.64);
        pdf.linie(mitte, oben - 20, mitte, oben - 330, 0.8);
        pdf.rechteck(PdfSchreiber.BREITE - PdfSchreiber.RAND - 62, oben - 78, 62, 74);
        pdf.farbe(1, 1, 1);
        pdf.rechteck(PdfSchreiber.BREITE - PdfSchreiber.RAND - 59, oben - 75, 56, 68);
        pdf.farbe(0.6, 0.62, 0.64);
        pdf.text(PdfSchreiber.BREITE - PdfSchreiber.RAND - 50, oben - 44, 8, false, "Briefmarke");
        pdf.farbe(0.12, 0.16, 0.2);
        double[] y = {oben - 40};
        String[] text = {"Moin aus Niendorf!",
                         "Heute Abend lagen die Kutter dicht an dicht im Hafen, die M\u00f6wen sa\u00dfen auf den Dalben und "
                         + "warteten auf die Fischbr\u00f6tchen. Sp\u00e4ter ging die Sonne rot \u00fcber der Ostsee unter.",
                         "Morgen geht es mit dem Rad nach Timmendorfer Strand.",
                         "Herzliche Gr\u00fc\u00dfe von der K\u00fcste"};
        for (String t : text) {
            absatz(pdf, x, y, mitte - x - 18, t);
        }
        String[] anschrift = {"An das", ARCHIV, "Am Archivdeich 1", "00000 K\u00fcstenort (fiktiv)"};
        double ay = oben - 150;
        for (String a : anschrift) {
            pdf.text(mitte + 16, ay, 11, false, sichtP(a));
            pdf.farbe(0.6, 0.62, 0.64);
            pdf.linie(mitte + 16, ay - 6, PdfSchreiber.BREITE - PdfSchreiber.RAND, ay - 6, 0.5);
            pdf.farbe(0.12, 0.16, 0.2);
            ay -= 34;
        }
        fuss(pdf, 2, 2);
        t(pdf.gesetzterText());
        return pdf.fertig(info(), xmp());
    }

    private String xmp() {
        int[] z = datum();
        String zeit = String.format(Locale.ROOT, "%04d-%02d-%02dT%02d:%02d:00", z[0], z[1], z[2], z[3], z[4]);
        StringBuilder sb = new StringBuilder();
        sb.append("<?xpacket begin=\"\uFEFF\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>\n");
        sb.append("<x:xmpmeta xmlns:x=\"adobe:ns:meta/\" x:xmptk=\"").append(SOFTWARE).append("\">\n");
        sb.append(" <rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\">\n");
        sb.append("  <rdf:Description rdf:about=\"\"\n");
        sb.append("    xmlns:dc=\"http://purl.org/dc/elements/1.1/\"\n");
        sb.append("    xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\"\n");
        sb.append("    xmlns:pdf=\"http://ns.adobe.com/pdf/1.3/\">\n");
        sb.append("   <dc:format>application/pdf</dc:format>\n");
        sb.append("   <dc:title><rdf:Alt><rdf:li xml:lang=\"x-default\">").append(html(d.getTitel()))
          .append("</rdf:li></rdf:Alt></dc:title>\n");
        sb.append("   <dc:creator><rdf:Seq><rdf:li>").append(ARCHIV).append("</rdf:li></rdf:Seq></dc:creator>\n");
        sb.append("   <dc:description><rdf:Alt><rdf:li xml:lang=\"x-default\">").append(html(d.getBeschreibung()))
          .append("</rdf:li></rdf:Alt></dc:description>\n");
        sb.append("   <dc:subject><rdf:Bag>\n");
        for (String s : d.getSchlagworte()) {
            sb.append("    <rdf:li>").append(html(s)).append("</rdf:li>\n");
        }
        sb.append("   </rdf:Bag></dc:subject>\n");
        sb.append("   <xmp:CreateDate>").append(zeit).append("</xmp:CreateDate>\n");
        sb.append("   <xmp:CreatorTool>").append(SOFTWARE).append("</xmp:CreatorTool>\n");
        sb.append("   <pdf:Producer>").append(SOFTWARE).append("</pdf:Producer>\n");
        sb.append("  </rdf:Description>\n");
        sb.append(" </rdf:RDF>\n");
        sb.append("</x:xmpmeta>\n");
        sb.append("<?xpacket end=\"r\"?>");
        return sb.toString();
    }
}
