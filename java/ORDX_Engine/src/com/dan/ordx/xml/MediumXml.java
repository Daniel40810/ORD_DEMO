package com.dan.ordx.xml;

import com.dan.ordx.Befund;
import com.dan.ordx.Ergebnis;
import com.dan.ordx.Metadatum;
import com.dan.ordx.Version;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Map;

/**
 * Das Ergebnis einer Analyse als XML - der Inhalt von comments (ORDAudio,
 * ORDVideo, ORDDoc) bei set_properties mit p_set_comments = TRUE (Stufe 3c,
 * Entscheidung 5). Oracle schrieb dort "format and application properties in
 * XML form" ohne festes Schema; ORDX hat einen eigenen Namensraum:
 *
 * <pre>
 * &lt;medium xmlns="urn:ordx:medium:1" ordx="0.4.0" status="OK"&gt;
 *   &lt;art&gt;AUDIO&lt;/art&gt; &lt;format&gt;WAVE&lt;/format&gt; &lt;mime&gt;...&lt;/mime&gt; &lt;bytes&gt;...&lt;/bytes&gt;
 *   &lt;eigenschaften&gt;&lt;eigenschaft name="kanaele"&gt;2&lt;/eigenschaft&gt; ...&lt;/eigenschaften&gt;
 *   &lt;metadaten quelle="RIFF-INFO"&gt;&lt;feld id="INAM" name="titel"&gt;...&lt;/feld&gt; ...&lt;/metadaten&gt;
 *   &lt;befunde&gt;&lt;befund code="ORDX-0302" stufe="WARNUNG"&gt;...&lt;/befund&gt;&lt;/befunde&gt;
 * &lt;/medium&gt;
 * </pre>
 *
 * Die Metadaten stehen so, wie sie in der Datei stehen (im richtigen
 * Zeichensatz dekodiert) - Grundlage fuer KA_METADATEN und den CTX-Index
 * (Stufe 7). Das XML ist ein Java-String; Zeichen, die XML 1.0 nicht erlaubt,
 * werden ausgelassen.
 */
public final class MediumXml {

    public static final String NAMENSRAUM = "urn:ordx:medium:1";

    private MediumXml() {
    }

    public static String schreiben(Ergebnis e) {
        StringBuilder sb = new StringBuilder(4096);
        sb.append("<?xml version=\"1.0\" encoding=\"UTF-8\"?>\n");
        sb.append("<medium xmlns=\"").append(NAMENSRAUM).append("\" ordx=\"").append(Version.ENGINE)
          .append("\" status=\"").append(e.status().name()).append("\">\n");
        element(sb, "  ", "art", e.art() == null ? null : e.art().name());
        element(sb, "  ", "format", e.format() == null ? null : e.format().kennung());
        element(sb, "  ", "mime", e.mime());
        element(sb, "  ", "bytes", e.bytes() < 0 ? null : Long.toString(e.bytes()));
        element(sb, "  ", "endung", e.endung());
        element(sb, "  ", "erkannt", e.erkannt());
        if (!e.werte().isEmpty()) {
            sb.append("  <eigenschaften>\n");
            for (Map.Entry<String, Object> w : e.werte().entrySet()) {
                if (w.getValue() == null) {
                    continue;
                }
                sb.append("    <eigenschaft name=\"");
                text(sb, w.getKey(), true);
                sb.append("\">");
                text(sb, String.valueOf(w.getValue()), false);
                sb.append("</eigenschaft>\n");
            }
            sb.append("  </eigenschaften>\n");
        }
        Map<String, List<Metadatum>> gruppen = new LinkedHashMap<String, List<Metadatum>>();
        for (Metadatum m : e.metadaten()) {
            List<Metadatum> l = gruppen.get(m.quelle());
            if (l == null) {
                l = new ArrayList<Metadatum>();
                gruppen.put(m.quelle(), l);
            }
            l.add(m);
        }
        for (Map.Entry<String, List<Metadatum>> g : gruppen.entrySet()) {
            sb.append("  <metadaten quelle=\"");
            text(sb, g.getKey(), true);
            sb.append('"');
            Object zs = e.wert("zeichensatz");
            if (zs != null && g.getKey().equals(e.wert("metadaten"))) {
                sb.append(" zeichensatz=\"");
                text(sb, zs.toString(), true);
                sb.append('"');
            }
            sb.append(">\n");
            for (Metadatum m : g.getValue()) {
                sb.append("    <feld id=\"");
                text(sb, m.id(), true);
                sb.append('"');
                if (m.name() != null) {
                    sb.append(" name=\"");
                    text(sb, m.name(), true);
                    sb.append('"');
                }
                sb.append('>');
                text(sb, m.text(), false);
                sb.append("</feld>\n");
            }
            sb.append("  </metadaten>\n");
        }
        if (!e.befunde().isEmpty()) {
            sb.append("  <befunde>\n");
            for (Befund b : e.befunde()) {
                sb.append("    <befund code=\"").append(b.code()).append("\" stufe=\"").append(b.stufe().name())
                  .append("\">");
                text(sb, b.text(), false);
                sb.append("</befund>\n");
            }
            sb.append("  </befunde>\n");
        }
        sb.append("</medium>\n");
        return sb.toString();
    }

    private static void element(StringBuilder sb, String einzug, String name, String wert) {
        if (wert == null) {
            return;
        }
        sb.append(einzug).append('<').append(name).append('>');
        text(sb, wert, false);
        sb.append("</").append(name).append(">\n");
    }

    /** Maskiert &amp; &lt; &gt; (und in Attributen &quot;); laesst in XML 1.0 verbotene Zeichen aus. */
    static void text(StringBuilder sb, String s, boolean attribut) {
        for (int i = 0; i < s.length(); i++) {
            char c = s.charAt(i);
            if (c == '&') {
                sb.append("&amp;");
            } else if (c == '<') {
                sb.append("&lt;");
            } else if (c == '>') {
                sb.append("&gt;");
            } else if (c == '"' && attribut) {
                sb.append("&quot;");
            } else if (c == '\n' || c == '\r' || c == '\t') {
                sb.append(attribut ? "&#" + (int) c + ";" : String.valueOf(c));
            } else if (c < 0x20 || c == 0xFFFE || c == 0xFFFF) {
                continue;
            } else if (Character.isHighSurrogate(c)) {
                if (i + 1 < s.length() && Character.isLowSurrogate(s.charAt(i + 1))) {
                    sb.append(c).append(s.charAt(++i));
                }
            } else if (Character.isLowSurrogate(c)) {
                continue;
            } else {
                sb.append(c);
            }
        }
    }
}
