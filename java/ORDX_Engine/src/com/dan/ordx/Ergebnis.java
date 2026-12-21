package com.dan.ordx;

import com.dan.ordx.json.JsonSchreiber;
import java.util.ArrayList;
import java.util.Collections;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Ergebnis einer Analyse: Status, Art, Format, MIME, Groesse, Befunde und
 * die Eigenschaften des Formats.
 *
 * Die Schluessel der Eigenschaften sind dieselben wie unter "soll" im
 * Manifest des Kuestenarchivs (breite, hoehe, zeichensatz ...). So vergleicht
 * der Selbsttest Soll und Ist ohne Sonderfaelle, und das JSON ist zugleich
 * das Format der Migrationsspur (Stufe 8).
 *
 * Ab 3c sammelt das Ergebnis zusaetzlich die Metadatenfelder der Datei; sie
 * stehen nur im XML (comments), nicht im JSON.
 *
 * Ab 0.4.1 reicht es Bloecke und Befunde mit Stelle an einen Beobachter weiter
 * (Struktur-Inspektor von ORD_Studio); auf JSON und XML hat das keine Wirkung.
 */
public final class Ergebnis {

    private Art art;
    private Format format;
    private String mime;
    private long bytes = -1;
    private String endung;
    private String erkannt;
    private final Map<String, Object> werte = new LinkedHashMap<>();
    private final List<Befund> befunde = new ArrayList<>();
    private final List<Metadatum> metadaten = new ArrayList<>();
    private Beobachter beobachter;

    // ------------------------------------------------------------ Kopfdaten

    public Art art() {
        return art;
    }

    public Format format() {
        return format;
    }

    public String mime() {
        return mime;
    }

    public long bytes() {
        return bytes;
    }

    /** Dateiendung klein und ohne Punkt; "" ohne Endung; null wenn kein Name bekannt. */
    public String endung() {
        return endung;
    }

    /** Name eines erkannten, aber nicht unterstuetzten Formats (z. B. MP3). */
    public String erkannt() {
        return erkannt;
    }

    /** Setzt Format, Art und MIME zusammen. */
    public void format(Format f) {
        this.format = f;
        this.art = f == null ? null : f.art();
        this.mime = f == null ? null : f.mime();
    }

    public void mime(String m) {
        this.mime = m;
    }

    public void bytes(long b) {
        this.bytes = b;
    }

    public void endung(String e) {
        this.endung = e;
    }

    public void erkannt(String name) {
        this.erkannt = name;
    }

    // --------------------------------------------------------- Eigenschaften

    /** Setzt eine Eigenschaft (Schluessel wie im Manifest); null entfernt sie. */
    public void wert(String schluessel, Object wert) {
        if (wert == null) {
            werte.remove(schluessel);
        } else {
            werte.put(schluessel, wert);
        }
    }

    public Object wert(String schluessel) {
        return werte.get(schluessel);
    }

    public Map<String, Object> werte() {
        return Collections.unmodifiableMap(werte);
    }

    // ------------------------------------------------------------- Metadaten

    /**
     * Ein Feld aus den Metadaten der Datei (RIFF-INFO, AU-Anmerkung, AIFF-Text,
     * QuickTime-Benutzerdaten, PDF-Infoverzeichnis ...). Nicht im JSON - zu lang
     * fuer VARCHAR2 -, sondern im XML fuer comments (com.dan.ordx.xml.MediumXml).
     */
    public void metadatum(String quelle, String id, String name, String text) {
        if (text != null) {
            metadaten.add(new Metadatum(quelle, id, name, text));
        }
    }

    public List<Metadatum> metadaten() {
        return Collections.unmodifiableList(metadaten);
    }

    // ------------------------------------------------------------ Beobachter

    /** Setzt den Beobachter des Aufbaus (ab 0.4.1); null = keiner (in der Datenbank immer). */
    public void beobachter(Beobachter b) {
        this.beobachter = b;
    }

    /** Wird der Aufbau beobachtet? Die Leser bauen Blocktexte nur dann. */
    public boolean beobachtet() {
        return beobachter != null;
    }

    /** Meldet einen Block an den Beobachter (siehe Beobachter.block); ohne Beobachter nichts. */
    public void block(int ebene, String kennung, long versatz, long laenge, int kopf, String text) {
        if (beobachter != null) {
            beobachter.block(ebene, kennung, versatz, laenge, kopf, text);
        }
    }

    // --------------------------------------------------------------- Befunde

    public void befund(Meldung m, Object... w) {
        befundBei(-1, m, w);
    }

    /**
     * Ein Befund an einer Stelle des Inhalts (ab 0.4.1). Die Stelle geht nur an
     * den Beobachter; JSON und XML bleiben wie ohne Stelle.
     *
     * @param versatz Stelle im Inhalt, -1 = ohne
     */
    public void befundBei(long versatz, Meldung m, Object... w) {
        Befund b = new Befund(m, w);
        befunde.add(b);
        if (beobachter != null) {
            beobachter.befund(b, versatz);
        }
    }

    /** Uebernimmt einen fertigen Befund (z. B. aus einer anderen Analyse). */
    public void befund(Befund b) {
        befunde.add(b);
    }

    public List<Befund> befunde() {
        return Collections.unmodifiableList(befunde);
    }

    /** Gesamtstatus: schwerster Befund, OK ohne Befunde. */
    public Stufe status() {
        Stufe s = Stufe.OK;
        for (Befund b : befunde) {
            s = s.max(b.stufe());
        }
        return s;
    }

    /** Erster Befund der Stufe FEHLER oder null. */
    public Befund ersterFehler() {
        for (Befund b : befunde) {
            if (b.stufe() == Stufe.FEHLER) {
                return b;
            }
        }
        return null;
    }

    // ------------------------------------------------------------------ JSON

    /** Ergebnis als geordnete Map (Grundlage fuer JSON). */
    public Map<String, Object> alsMap() {
        Map<String, Object> m = new LinkedHashMap<>();
        Stufe status = status();
        m.put("status", status.name());
        m.put("art", art == null ? null : art.name());
        m.put("format", format == null ? null : format.kennung());
        m.put("mime", mime);
        m.put("bytes", bytes < 0 ? null : bytes);
        m.put("endung", endung);
        if (erkannt != null) {
            m.put("erkannt", erkannt);
        }
        m.putAll(werte);
        List<Map<String, Object>> bl = new ArrayList<>();
        for (Befund b : befunde) {
            Map<String, Object> e = new LinkedHashMap<>();
            e.put("code", b.code());
            e.put("stufe", b.stufe().name());
            e.put("text", b.text());
            bl.add(e);
        }
        m.put("befunde", bl);
        Befund f = ersterFehler();
        if (f != null) {
            m.put("fehlernummer", f.meldung().gruppe().oraFehler());
            m.put("fehlertext", f.code() + ": " + f.text());
        }
        m.put("ordx", Version.ENGINE);
        return m;
    }

    public String alsJson() {
        return JsonSchreiber.schreiben(alsMap());
    }

    @Override
    public String toString() {
        return alsJson();
    }
}
