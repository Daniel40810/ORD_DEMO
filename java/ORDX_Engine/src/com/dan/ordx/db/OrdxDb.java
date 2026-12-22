package com.dan.ordx.db;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Version;
import com.dan.ordx.bearbeitung.Bearbeitungsfehler;
import com.dan.ordx.bearbeitung.Werkstatt;
import com.dan.ordx.bearbeitung.Werkstueck;
import com.dan.ordx.film.FilmLeser;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.merkmal.Aehnlichkeit;
import com.dan.ordx.merkmal.Merkmalsrechner;
import com.dan.ordx.metadaten.Metadatenwerkstatt;
import com.dan.ordx.quelle.PufferQuelle;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.text.Textauszug;
import com.dan.ordx.xml.MediumXml;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BFILE;
import oracle.sql.BLOB;
import oracle.sql.CLOB;

/**
 * Einstieg aus PL/SQL (Aufrufspezifikationen im Paket ORDX_ENGINE).
 * Einzige Klasse, die von aussen aufgerufen wird.
 *
 * Alle Methoden liefern Text und werfen nicht: Die Analyse kommt als JSON
 * zurueck (Schluessel wie im Manifest, siehe Ergebnis), Fehler als Befund mit
 * Status FEHLER. PL/SQL entscheidet, ob daraus eine Ausnahme wird.
 * Ein BFILE wird hier geoeffnet und wieder geschlossen, falls der Aufrufer
 * es nicht schon geoeffnet hat.
 *
 * Pruefsummen ueber Pixel und Abtastwerte (tiefe=voll) schreibt Java in
 * temporaere BLOBs von ORDX_FORMAT; DBMS_CRYPTO rechnet. Das XML fuer comments
 * (Stufe 3c) schreibt Java in einen temporaeren CLOB, ein entnommenes
 * Einzelbild in einen temporaeren BLOB.
 */
public final class OrdxDb {

    /** Obergrenze fuer die Rueckgabe als VARCHAR2 (32767 Byte, JSON ist ASCII). */
    static final int MAX_JSON = 32000;
    /** Schreibbloecke fuer CLOB (Zeichen) und BLOB (Byte). */
    private static final int BLOCK = 32000;

    private OrdxDb() {
    }

    /** Engine-Version, z. B. 0.3.0. */
    public static String version() {
        return Version.ENGINE;
    }

    // ------------------------------------------------------------- Analyse

    /** Analyse eines BLOB; name = Dateiname fuer die Endungspruefung (darf NULL sein). */
    public static String analysierenBlob(BLOB inhalt, String name, String optionen) {
        return blob(inhalt, name, optionen, null, null, null);
    }

    /** Analyse eines BFILE (Quellart FILE); name wie oben, sonst der Dateiname des BFILE. */
    public static String analysierenBfile(BFILE datei, String name, String optionen) {
        return bfile(datei, name, optionen, null, null, null);
    }

    /**
     * Analyse mit Ablagen fuer PL/SQL: mit tiefe=voll gehen die Pixel des
     * ersten Einzelbilds (RGBA) in pixel[0] und die Abtastwerte (16 Bit) in
     * ton[0] - temporaere BLOBs von ORDX_FORMAT; das JSON nennt dann
     * pixel_bytes bzw. ton_bytes, und PL/SQL traegt die Pruefsummen nach
     * (DBMS_CRYPTO). Das XML fuer comments (Stufe 3c) geht in xml[0], einen
     * temporaeren CLOB. Jede Ablage darf NULL sein: ohne Pixel- oder Ton-BLOB
     * rechnet Java diese Pruefsumme selbst (langsam), ohne CLOB gibt es kein XML.
     */
    public static String analysierenBlobVoll(BLOB inhalt, String name, String optionen, BLOB[] pixel, BLOB[] ton,
                                             CLOB[] xml) {
        return blob(inhalt, name, optionen, senke(pixel), senke(ton), xml);
    }

    /** Wie analysierenBlobVoll fuer ein BFILE. */
    public static String analysierenBfileVoll(BFILE datei, String name, String optionen, BLOB[] pixel, BLOB[] ton,
                                              CLOB[] xml) {
        return bfile(datei, name, optionen, senke(pixel), senke(ton), xml);
    }

    private static BlobSenke senke(BLOB[] b) {
        return b == null || b.length == 0 || b[0] == null ? null : new BlobSenke(b[0]);
    }

    private static String blob(BLOB inhalt, String name, String optionen, BlobSenke pixel, BlobSenke ton,
                               CLOB[] xml) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        try {
            return ausgeben(Ordx.analysieren(new PufferQuelle(new LobQuelle(inhalt)), name, o, pixel, ton), xml);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    private static String bfile(BFILE datei, String name, String optionen, BlobSenke pixel, BlobSenke ton,
                                CLOB[] xml) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        boolean selbstGeoeffnet = false;
        try {
            // In der Regel hat PL/SQL (ORDX_FORMAT) die Datei schon mit den Rechten
            // des Aufrufers geoeffnet; nur sonst wird hier geprueft und geoeffnet.
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return ausgeben(Ordx.analysieren(new PufferQuelle(new LobQuelle(datei)), n, o, pixel, ton), xml);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // Schliessen ist best effort; die Sitzung schliesst offene BFILEs ohnehin
                }
            }
        }
    }

    /** JSON zurueck, XML (falls gewuenscht) in den CLOB. */
    private static String ausgeben(Ergebnis e, CLOB[] xml) throws SQLException {
        if (xml != null && xml.length > 0 && xml[0] != null) {
            schreiben(xml[0], MediumXml.schreiben(e));
        }
        return json(e);
    }

    /** Schreibt Text blockweise in einen CLOB (vorher geleert). */
    static void schreiben(CLOB ziel, String text) throws SQLException {
        ziel.truncate(0);
        long pos = 1;
        int i = 0;
        while (i < text.length()) {
            int ende = Math.min(text.length(), i + BLOCK);
            if (ende < text.length() && Character.isHighSurrogate(text.charAt(ende - 1))) {
                ende--;                    // ein Zeichen aus zwei Einheiten nicht zerschneiden
            }
            ziel.setString(pos, text.substring(i, ende));
            pos += ende - i;
            i = ende;
        }
    }

    /** Schreibt Byte blockweise in einen BLOB (vorher geleert). */
    static void schreiben(BLOB ziel, byte[] daten) throws SQLException {
        ziel.truncate(0);
        for (int i = 0; i < daten.length; i += BLOCK) {
            int len = Math.min(BLOCK, daten.length - i);
            byte[] stueck = new byte[len];
            System.arraycopy(daten, i, stueck, 0, len);
            ziel.setBytes(i + 1, stueck);
        }
    }

    // ---------------------------------------------------------- Einzelbild

    /**
     * Entnimmt Einzelbild nr (ab 1) eines Films nach ziel[0] (temporaerer BLOB):
     * JPEG unveraendert, DIB/raw als BMP. Das JSON nennt format, mime, bytes,
     * breite, hoehe, einzelbild und einzelbilder (oder Befunde, Status FEHLER).
     * Die Nummer kommt als Text, damit auch 1.5 oder NULL eine klare Meldung
     * ergeben (ORDX-0413, ORA-20707).
     */
    public static String einzelbildBlob(BLOB inhalt, String name, String nr, BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return einzelbild(new PufferQuelle(new LobQuelle(inhalt)), name, nr, ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie einzelbildBlob fuer ein BFILE. */
    public static String einzelbildBfile(BFILE datei, String name, String nr, BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            return einzelbild(new PufferQuelle(new LobQuelle(datei)), name != null ? name : datei.getName(), nr, ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    private static String einzelbild(Quelle q, String name, String nr, BLOB[] ziel) throws SQLException {
        FilmLeser.Einzelbild b = FilmLeser.einzelbild(q, name, nr);
        if (b.daten != null && ziel != null && ziel.length > 0 && ziel[0] != null) {
            schreiben(ziel[0], b.daten);
        }
        return json(b.ergebnis);
    }

    // -------------------------------------------- Bildwerkstatt (ab 0.5.0)

    /**
     * Bearbeitet ein Bild nach einem Befehl der Process-Sprache (ORDImage.
     * process/processCopy) und schreibt das Ergebnis nach ziel[0] (einen
     * temporaeren BLOB; PL/SQL kopiert es, wohin es gehoert). Das JSON ist die
     * Analyse des Ergebnisses mit befehl (kanonisch), dauer_ms und den
     * Hinweisen der Bearbeitung - oder ein Befund mit Status FEHLER; dann
     * bleibt ziel[0] unberuehrt.
     */
    public static String bearbeitenBlob(BLOB inhalt, String name, String befehl, BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return werkstueck(Werkstatt.bearbeiten(new PufferQuelle(new LobQuelle(inhalt)), name, befehl), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie bearbeitenBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String bearbeitenBfile(BFILE datei, String name, String befehl, BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Werkstatt.bearbeiten(new PufferQuelle(new LobQuelle(datei)), n, befehl), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    // ------------------------------------------- Wasserzeichen (ab 0.5.1)

    /**
     * Text-Wasserzeichen (applyWatermark mit added_text). eigenschaften: die
     * Eintraege der ORD_STR_LIST, je einer pro Zeile (PL/SQL fuegt sie mit
     * CHR(10) zusammen). Das JSON enthaelt wasserzeichen (wirksame
     * Eigenschaften), schrift und logging; Ergebnis wie bearbeitenBlob.
     */
    public static String wasserzeichenTextBlob(BLOB inhalt, String name, String text, String eigenschaften,
                                               BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return werkstueck(Werkstatt.wasserzeichenText(new PufferQuelle(new LobQuelle(inhalt)), name, text,
                    eigenschaften), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie wasserzeichenTextBlob fuer ein BFILE. */
    public static String wasserzeichenTextBfile(BFILE datei, String name, String text, String eigenschaften,
                                                BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Werkstatt.wasserzeichenText(new PufferQuelle(new LobQuelle(datei)), n, text,
                    eigenschaften), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    /**
     * Bild-Wasserzeichen (applyWatermark mit added_image): das Wasserzeichen
     * kommt immer als BLOB (PL/SQL laedt ein BFILE vorher in einen temporaeren
     * BLOB).
     */
    public static String wasserzeichenBildBlob(BLOB inhalt, String name, BLOB bild, String eigenschaften,
                                               BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        if (bild == null) {
            return fehlt("Wasserzeichenbild ist NULL");
        }
        try {
            return werkstueck(Werkstatt.wasserzeichenBild(new PufferQuelle(new LobQuelle(inhalt)), name,
                    new PufferQuelle(new LobQuelle(bild)), null, eigenschaften), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie wasserzeichenBildBlob fuer eine Quelle im BFILE. */
    public static String wasserzeichenBildBfile(BFILE datei, String name, BLOB bild, String eigenschaften,
                                                BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        if (bild == null) {
            return fehlt("Wasserzeichenbild ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Werkstatt.wasserzeichenBild(new PufferQuelle(new LobQuelle(datei)), n,
                    new PufferQuelle(new LobQuelle(bild)), null, eigenschaften), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    private static void schliessen(BFILE datei, boolean selbstGeoeffnet) {
        if (selbstGeoeffnet) {
            try {
                datei.closeFile();
            } catch (SQLException e) {
                // best effort
            }
        }
    }

    /** Prueft einen Befehl ohne Bild: JSON mit befehl (kanonisch) und zielformat oder dem Befund. */
    public static String befehlPruefen(String befehl) {
        return json(Werkstatt.pruefen(befehl));
    }

    // ------------------------------------- Merkmale, Aehnlichkeit (ab 0.6.0)

    /**
     * Die vier Merkmale von SQL/MM Still Image (Durchschnittsfarbe, Histogramm,
     * Farbe nach Position, Textur) als JSON: farbe, histogramm, positionen und
     * textur in der Textform von Merkmale, dazu format, mime, bytes, breite,
     * hoehe, inhaltsformat, kompression, dauer_ms - oder ein Befund mit Status
     * FEHLER.
     */
    public static String merkmaleBlob(BLOB inhalt, String name) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return json(Merkmalsrechner.ergebnis(new PufferQuelle(new LobQuelle(inhalt)), name));
        } catch (IOException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie merkmaleBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String merkmaleBfile(BFILE datei, String name) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return json(Merkmalsrechner.ergebnis(new PufferQuelle(new LobQuelle(datei)), n));
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    /**
     * Vergleicht zwei Merkmale in Textform (gesucht, Bild): vier Werte 0 bis 100
     * mit Semikolon dazwischen, Farbe;Histogramm;Position;Textur, leer = nicht
     * vergleichbar. Kein JSON, weil eine Suche das je Bild einmal ruft; nur ein
     * Fehler kommt als JSON (beginnt mit einer geschweiften Klammer).
     */
    public static String aehnlichkeit(String gesucht, String bild) {
        try {
            return Aehnlichkeit.text(gesucht, bild);
        } catch (Bearbeitungsfehler f) {
            Ergebnis e = new Ergebnis();
            e.befund(f.befund());
            return json(e);
        } catch (RuntimeException e) {
            return intern(e);
        }
    }

    private static String werkstueck(Werkstueck w, BLOB[] ziel) throws SQLException {
        if (w.daten != null && ziel != null && ziel.length > 0 && ziel[0] != null) {
            schreiben(ziel[0], w.daten);
        }
        return json(w.ergebnis);
    }

    // --------------------------------------------- Metadaten (ab 0.7.0)

    /**
     * Metadaten eines Bilds (getMetadata). typ: ALL, ORDIMAGE, EXIF, IPTC,
     * IPTC-IIM oder XMP. Die Dokumente nach Oracles Schemata xmp, exif und iptc
     * gehen in einem Element metadaten nach xml[0] (temporaerer CLOB; PL/SQL
     * zerlegt es und setzt ordImageAttributes davor). Das JSON nennt format,
     * metadatentyp, metadaten (was die Datei hat), dokumente und die Befunde
     * (ORDX-0210 kaputter Block, 0810 ausgelassener Wert, 0801 Typ unbekannt).
     */
    public static String metadatenBlob(BLOB inhalt, String name, String typ, CLOB[] xml) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return metadatenAusgeben(Metadatenwerkstatt.lesen(new PufferQuelle(new LobQuelle(inhalt)), name, typ), xml);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie metadatenBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String metadatenBfile(BFILE datei, String name, String typ, CLOB[] xml) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return metadatenAusgeben(Metadatenwerkstatt.lesen(new PufferQuelle(new LobQuelle(datei)), n, typ), xml);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    private static String metadatenAusgeben(Metadatenwerkstatt.Lesung l, CLOB[] xml) throws SQLException {
        if (xml != null && xml.length > 0 && xml[0] != null) {
            schreiben(xml[0], l.xml());
        }
        return json(l.ergebnis);
    }

    /**
     * XMP in ein Bild schreiben (putMetadata): xmp ist ein Dokument
     * xmpMetadata nach Oracles Schema, kodierung UTF-8 (Vorgabe), UTF-16,
     * UTF-16BE oder UTF-16LE. Die neue Datei geht nach ziel[0] wie bei
     * bearbeitenBlob; das JSON ist ihre Analyse mit xmp_bytes und kodierung -
     * oder ein Befund mit Status FEHLER (0802 XMP ungueltig, 0803 zu gross,
     * 0804 Kodierung, 0805 Format ohne XMP); dann bleibt ziel[0] unberuehrt.
     */
    public static String xmpSchreibenBlob(BLOB inhalt, String name, CLOB xmp, String kodierung, BLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return werkstueck(Metadatenwerkstatt.xmpSchreiben(new PufferQuelle(new LobQuelle(inhalt)), name,
                                                               text(xmp), kodierung), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie xmpSchreibenBlob fuer ein BFILE. */
    public static String xmpSchreibenBfile(BFILE datei, String name, CLOB xmp, String kodierung, BLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return werkstueck(Metadatenwerkstatt.xmpSchreiben(new PufferQuelle(new LobQuelle(datei)), n, text(xmp),
                                                               kodierung), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            if (selbstGeoeffnet) {
                try {
                    datei.closeFile();
                } catch (SQLException e) {
                    // best effort
                }
            }
        }
    }

    // --------------------------------------------- Textauszug (ab 0.7.1)

    /**
     * Der sichtbare Text eines Dokuments nach ziel[0] (temporaerer CLOB). Das
     * JSON ist die Analyse des Dokuments mit text_zeichen und text_woerter -
     * oder ein Befund mit Status FEHLER (ORDX-0520 kein Dokument, verschluesselt
     * ...); dann bleibt ziel[0] unberuehrt.
     */
    public static String textBlob(BLOB inhalt, String name, CLOB[] ziel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        try {
            return textAusgeben(Textauszug.lesen(new PufferQuelle(new LobQuelle(inhalt)), name), ziel);
        } catch (IOException | SQLException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie textBlob fuer ein BFILE (PL/SQL hat es in der Regel schon geoeffnet). */
    public static String textBfile(BFILE datei, String name, CLOB[] ziel) {
        if (datei == null) {
            return fehlt("BFILE ist NULL");
        }
        boolean selbstGeoeffnet = false;
        try {
            if (!datei.isFileOpen()) {
                if (!datei.fileExists()) {
                    return fehlt("Datei " + datei.getDirAlias() + "/" + datei.getName() + " nicht gefunden");
                }
                datei.openFile();
                selbstGeoeffnet = true;
            }
            String n = name != null ? name : datei.getName();
            return textAusgeben(Textauszug.lesen(new PufferQuelle(new LobQuelle(datei)), n), ziel);
        } catch (SQLException | IOException | RuntimeException e) {
            return intern(e);
        } finally {
            schliessen(datei, selbstGeoeffnet);
        }
    }

    private static String textAusgeben(Textauszug.Lesung l, CLOB[] ziel) throws SQLException {
        if (l.text != null && ziel != null && ziel.length > 0 && ziel[0] != null) {
            schreiben(ziel[0], l.text);
        }
        return json(l.ergebnis);
    }

    /** Inhalt eines CLOB als Text; null bei NULL. */
    private static String text(CLOB c) throws SQLException {
        if (c == null) {
            return null;
        }
        long n = c.length();
        if (n > 16L * 1024 * 1024) {
            throw new SQLException("CLOB mit " + n + " Zeichen ist zu lang");
        }
        StringBuilder sb = new StringBuilder((int) n);
        for (long p = 1; p <= n; p += BLOCK) {
            sb.append(c.getSubString(p, (int) Math.min(BLOCK, n - p + 1)));
        }
        return sb.toString();
    }

    // --------------------------------------------------------- Pruefsummen

    /** SHA-256 eines BLOB als 64 Hexziffern. */
    public static String pruefsummeBlob(BLOB inhalt) throws IOException {
        return Pruefsumme.sha256(new PufferQuelle(new LobQuelle(inhalt)));
    }

    /** SHA-256 eines BFILE als 64 Hexziffern. */
    public static String pruefsummeBfile(BFILE datei) throws IOException, SQLException {
        boolean selbstGeoeffnet = !datei.isFileOpen();
        if (selbstGeoeffnet) {
            datei.openFile();
        }
        try {
            return Pruefsumme.sha256(new PufferQuelle(new LobQuelle(datei)));
        } finally {
            if (selbstGeoeffnet) {
                datei.closeFile();
            }
        }
    }

    // --------------------------------------------------------------- Hilfen

    /** Ergebnis mit Status FEHLER fuer eine fehlende oder unlesbare Quelle (fuer PL/SQL). */
    public static String fehlerJson(String text) {
        return fehlt(text);
    }

    /**
     * Formatkatalog als JSON-Liste: name (Eintrag), format (Kennung wie in
     * fileFormat/format), art, mime, endungen, text. Die Kennung ist nicht
     * eindeutig: MP4 gibt es als Ton (Eintrag MP4A) und als Film (MP4).
     */
    public static String katalog() {
        java.util.List<java.util.Map<String, Object>> l = new java.util.ArrayList<>();
        for (Format f : Format.values()) {
            java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
            m.put("name", f.name());
            m.put("format", f.kennung());
            m.put("art", f.art().name());
            m.put("mime", f.mime());
            m.put("endungen", String.join(",", f.endungen()));
            m.put("text", f.istText());
            l.add(m);
        }
        return JsonSchreiber.schreiben(l);
    }

    private static String json(Ergebnis e) {
        String j = e.alsJson();
        if (j.length() > MAX_JSON) {
            Ergebnis k = new Ergebnis();
            k.befund(Meldung.INTERN, "Ergebnis zu lang fuer VARCHAR2 (" + j.length() + " Zeichen)");
            return k.alsJson();
        }
        return j;
    }

    /** Optionen lesen; null, wenn sie ungueltig sind. */
    private static Optionen optionen(String text) {
        try {
            return Optionen.aus(text);
        } catch (IllegalArgumentException e) {
            return null;
        }
    }

    private static String option(String text) {
        Ergebnis e = new Ergebnis();
        String grund;
        try {
            Optionen.aus(text);
            grund = text;
        } catch (IllegalArgumentException ex) {
            grund = ex.getMessage();
        }
        e.befund(Meldung.OPTION_UNGUELTIG, grund + " (in '" + text + "')");
        return e.alsJson();
    }

    private static String fehlt(String text) {
        Ergebnis e = new Ergebnis();
        e.befund(Meldung.QUELLE_FEHLT, text);
        return e.alsJson();
    }

    private static String intern(Throwable t) {
        Ergebnis e = new Ergebnis();
        String m = t.getMessage();
        e.befund(t instanceof IOException || t instanceof SQLException ? Meldung.LESEFEHLER : Meldung.INTERN,
                t.getClass().getSimpleName() + (m == null ? "" : ": " + m));
        return e.alsJson();
    }
}
