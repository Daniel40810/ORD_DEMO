package com.dan.ordx.db;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Format;
import com.dan.ordx.Meldung;
import com.dan.ordx.Optionen;
import com.dan.ordx.Ordx;
import com.dan.ordx.Version;
import com.dan.ordx.json.JsonSchreiber;
import com.dan.ordx.quelle.PufferQuelle;
import com.dan.ordx.quelle.Pruefsumme;
import com.dan.ordx.quelle.Quelle;
import java.io.IOException;
import java.sql.SQLException;
import oracle.sql.BFILE;
import oracle.sql.BLOB;

/**
 * Einstieg aus PL/SQL (Aufrufspezifikationen im Paket ORDX_ENGINE).
 * Einzige Klasse, die von aussen aufgerufen wird.
 *
 * Alle Methoden liefern Text und werfen nicht: Die Analyse kommt als JSON
 * zurueck (Schluessel wie im Manifest, siehe Ergebnis), Fehler als Befund mit
 * Status FEHLER. PL/SQL entscheidet, ob daraus eine Ausnahme wird.
 * Ein BFILE wird hier geoeffnet und wieder geschlossen, falls der Aufrufer
 * es nicht schon geoeffnet hat.
 */
public final class OrdxDb {

    /** Obergrenze fuer die Rueckgabe als VARCHAR2 (32767 Byte, JSON ist ASCII). */
    static final int MAX_JSON = 32000;

    private OrdxDb() {
    }

    /** Engine-Version, z. B. 0.3.0-3b. */
    public static String version() {
        return Version.ENGINE;
    }

    /** Analyse eines BLOB; name = Dateiname fuer die Endungspruefung (darf NULL sein). */
    public static String analysierenBlob(BLOB inhalt, String name, String optionen) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        try {
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(inhalt)), name, o));
        } catch (IOException | RuntimeException e) {
            return intern(e);
        }
    }

    /**
     * Analyse mit tiefe=voll: die Pixel des ersten Einzelbilds (RGBA) gehen in
     * pixel[0], einen temporaeren BLOB von ORDX_FORMAT; das JSON nennt dann
     * pixel_bytes, und PL/SQL traegt pixel_sha256 nach (DBMS_CRYPTO).
     * Ist pixel[0] NULL, rechnet Java die Pruefsumme selbst.
     */
    public static String analysierenBlobVoll(BLOB inhalt, String name, String optionen, BLOB[] pixel) {
        if (inhalt == null) {
            return fehlt("BLOB ist NULL");
        }
        Optionen o = optionen(optionen);
        if (o == null) {
            return option(optionen);
        }
        try {
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(inhalt)), name, o, senke(pixel)));
        } catch (IOException | RuntimeException e) {
            return intern(e);
        }
    }

    /** Wie analysierenBlobVoll fuer ein BFILE (siehe analysierenBfile). */
    public static String analysierenBfileVoll(BFILE datei, String name, String optionen, BLOB[] pixel) {
        return bfile(datei, name, optionen, senke(pixel));
    }

    private static BlobSenke senke(BLOB[] pixel) {
        return pixel == null || pixel.length == 0 || pixel[0] == null ? null : new BlobSenke(pixel[0]);
    }

    /** Analyse eines BFILE (Quellart FILE); name wie oben, sonst der Dateiname des BFILE. */
    public static String analysierenBfile(BFILE datei, String name, String optionen) {
        return bfile(datei, name, optionen, null);
    }

    private static String bfile(BFILE datei, String name, String optionen, BlobSenke senke) {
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
            return json(Ordx.analysieren(new PufferQuelle(new LobQuelle(datei)), n, o, senke));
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

    /** Ergebnis mit Status FEHLER fuer eine fehlende oder unlesbare Quelle (fuer PL/SQL). */
    public static String fehlerJson(String text) {
        return fehlt(text);
    }

    /** Formatkatalog als JSON-Liste: format, art, mime, endungen, text. */
    public static String katalog() {
        java.util.List<java.util.Map<String, Object>> l = new java.util.ArrayList<>();
        for (Format f : Format.values()) {
            java.util.Map<String, Object> m = new java.util.LinkedHashMap<>();
            m.put("format", f.name());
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
