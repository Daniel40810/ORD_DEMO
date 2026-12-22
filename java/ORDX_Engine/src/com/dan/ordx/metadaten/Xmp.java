package com.dan.ordx.metadaten;

import com.dan.ordx.Version;
import java.io.StringReader;
import java.nio.ByteBuffer;
import java.nio.charset.CharacterCodingException;
import java.nio.charset.Charset;
import java.nio.charset.CodingErrorAction;
import java.nio.charset.StandardCharsets;
import java.util.ArrayDeque;
import java.util.Deque;
import java.util.HashMap;
import java.util.LinkedHashMap;
import java.util.Map;
import javax.xml.parsers.SAXParserFactory;
import org.xml.sax.Attributes;
import org.xml.sax.EntityResolver;
import org.xml.sax.InputSource;
import org.xml.sax.SAXParseException;
import org.xml.sax.XMLReader;
import org.xml.sax.helpers.DefaultHandler;

/**
 * XMP (ab 0.7.0): Pakete lesen und schreiben.
 *
 * Lesen: Die Kodierung bestimmt ORDX selbst (BOM, sonst die Lage der Nullbyte
 * vor dem ersten Zeichen, sonst UTF-8), danach liest SAX den Text - der Parser
 * der OJVM sieht also immer Zeichen. Ins Dokument nach Oracles Schema xmp kommt
 * das erste rdf:RDF mit allem darin, mit allen Namensraeumen, die dort gelten;
 * Kommentare und Verarbeitungsanweisungen darin fallen weg. DOCTYPE und
 * Entitaeten von aussen gibt es nicht.
 *
 * Schreiben: ein Paket mit xpacket-Rahmen und x:xmpmeta, ohne Polster, in
 * UTF-8, UTF-16 (= UTF-16BE) oder UTF-16LE wie bei Oracle.
 */
final class Xmp {

    static final String NS = "http://xmlns.oracle.com/ord/meta/xmp";
    static final String RDF = "http://www.w3.org/1999/02/22-rdf-syntax-ns#";

    /** Groesstes XMP-Paket in JPEG (APP1, Oracle: unter 65502 Byte). */
    static final int JPEG_GRENZE = 65501;

    private Xmp() {
    }

    // ------------------------------------------------------------- Kodierung

    /** Text eines Pakets; ein BOM am Anfang faellt weg. */
    static String dekodieren(byte[] b) throws Metadatenfehler {
        int n = b.length;
        Charset cs;
        int off = 0;
        if (n >= 4 && b[0] == 0 && b[1] == 0 && (b[2] & 0xFF) == 0xFE && (b[3] & 0xFF) == 0xFF) {
            cs = Charset.forName("UTF-32BE");
            off = 4;
        } else if (n >= 4 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE && b[2] == 0 && b[3] == 0) {
            cs = Charset.forName("UTF-32LE");
            off = 4;
        } else if (n >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF) {
            cs = StandardCharsets.UTF_8;
            off = 3;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFE && (b[1] & 0xFF) == 0xFF) {
            cs = StandardCharsets.UTF_16BE;
            off = 2;
        } else if (n >= 2 && (b[0] & 0xFF) == 0xFF && (b[1] & 0xFF) == 0xFE) {
            cs = StandardCharsets.UTF_16LE;
            off = 2;
        } else if (n >= 4 && b[0] == 0 && b[1] == 0 && b[2] == 0 && b[3] != 0) {
            cs = Charset.forName("UTF-32BE");
        } else if (n >= 4 && b[0] != 0 && b[1] == 0 && b[2] == 0 && b[3] == 0) {
            cs = Charset.forName("UTF-32LE");
        } else if (n >= 2 && b[0] == 0 && b[1] != 0) {
            cs = StandardCharsets.UTF_16BE;
        } else if (n >= 2 && b[0] != 0 && b[1] == 0) {
            cs = StandardCharsets.UTF_16LE;
        } else {
            cs = StandardCharsets.UTF_8;
        }
        try {
            String s = cs.newDecoder().onMalformedInput(CodingErrorAction.REPORT)
                    .onUnmappableCharacter(CodingErrorAction.REPORT)
                    .decode(ByteBuffer.wrap(b, off, n - off)).toString();
            while (s.length() > 0 && s.charAt(0) == '\uFEFF') {
                s = s.substring(1);
            }
            int e = s.length();
            while (e > 0 && s.charAt(e - 1) == 0) {
                e--;
            }
            return s.substring(0, e);
        } catch (CharacterCodingException e) {
            throw new Metadatenfehler("XMP ist kein gueltiges " + cs.name());
        }
    }

    /** Zeichensatz zum Schreiben; null, wenn es die Kodierung nicht gibt. */
    static Charset kodierung(String k) {
        String u = k == null ? "UTF-8" : k.trim().toUpperCase(java.util.Locale.ROOT);
        if (u.isEmpty() || u.equals("UTF-8") || u.equals("UTF8")) {
            return StandardCharsets.UTF_8;
        }
        if (u.equals("UTF-16") || u.equals("UTF-16BE")) {
            return StandardCharsets.UTF_16BE;
        }
        if (u.equals("UTF-16LE")) {
            return StandardCharsets.UTF_16LE;
        }
        return null;
    }

    /** Ein vollstaendiges Paket um rdf:RDF (Text des Elements mit seinen Namensraeumen). */
    static byte[] paket(String rdf, Charset cs) {
        String t = "<?xpacket begin=\"\uFEFF\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>\n"
                   + "<x:xmpmeta xmlns:x=\"adobe:ns:meta/\" x:xmptk=\"ORDX " + Version.ENGINE + "\">\n"
                   + rdf + "\n</x:xmpmeta>\n<?xpacket end=\"w\"?>";
        return t.getBytes(cs);
    }

    /** Dasselbe Paket in UTF-8 (fuer GIF, das nur UTF-8 traegt). */
    static byte[] alsUtf8(byte[] paket) throws Metadatenfehler {
        return dekodieren(paket).getBytes(StandardCharsets.UTF_8);
    }

    // ------------------------------------------------------------- Lesen

    /** Dokument nach Oracles Schema xmp aus einem Paket. */
    static String dokument(byte[] paket) throws Metadatenfehler {
        String rdf = ausschnitt(dekodieren(paket), false);
        return "<xmpMetadata xmlns=\"" + NS + "\">\n" + rdf + "\n</xmpMetadata>\n";
    }

    /**
     * rdf:RDF aus einem Dokument xmpMetadata (fuer putMetadata): Die Wurzel muss
     * xmpMetadata im Namensraum von Oracles Schema sein, ihr einziges Element
     * rdf:RDF.
     */
    static String rdfAusDokument(String xml) throws Metadatenfehler {
        return ausschnitt(xml, true);
    }

    private static String ausschnitt(String text, boolean dokument) throws Metadatenfehler {
        Ausschnitt h = new Ausschnitt(dokument);
        try {
            SAXParserFactory f = SAXParserFactory.newInstance();
            f.setNamespaceAware(true);
            merkmal(f, "http://xml.org/sax/features/namespace-prefixes", true);
            merkmal(f, "http://apache.org/xml/features/disallow-doctype-decl", true);
            merkmal(f, "http://xml.org/sax/features/external-general-entities", false);
            merkmal(f, "http://xml.org/sax/features/external-parameter-entities", false);
            XMLReader r = f.newSAXParser().getXMLReader();
            r.setContentHandler(h);
            r.setEntityResolver(h);
            r.setErrorHandler(h);
            r.parse(new InputSource(new StringReader(text)));
        } catch (SAXParseException e) {
            throw new Metadatenfehler("XMP nicht wohlgeformt (Zeile " + e.getLineNumber() + ", Spalte "
                                      + e.getColumnNumber() + "): " + e.getMessage());
        } catch (Exception e) {
            if (e.getCause() instanceof Metadatenfehler) {
                throw (Metadatenfehler) e.getCause();
            }
            throw new Metadatenfehler("XMP nicht lesbar: " + e);
        }
        if (h.fehler != null) {
            throw new Metadatenfehler(h.fehler);
        }
        if (h.ergebnis == null) {
            throw new Metadatenfehler(dokument ? "xmpMetadata ohne rdf:RDF" : "XMP ohne rdf:RDF");
        }
        return h.ergebnis;
    }

    private static void merkmal(SAXParserFactory f, String name, boolean wert) {
        try {
            f.setFeature(name, wert);
        } catch (Exception e) {
            // der Parser kennt das Merkmal nicht - der EntityResolver sichert trotzdem ab
        }
    }

    /** Schreibt das erste rdf:RDF samt Inhalt als Text (benannte Klasse, README Regel 4). */
    static final class Ausschnitt extends DefaultHandler implements EntityResolver {
        private final boolean dokument;
        private final Deque<Map<String, String>> stapel = new ArrayDeque<Map<String, String>>();
        private Map<String, String> neu = new LinkedHashMap<String, String>();
        private StringBuilder aus;
        private int tiefe;
        private int ebene;
        String ergebnis;
        String fehler;

        Ausschnitt(boolean dokument) {
            this.dokument = dokument;
            stapel.push(new HashMap<String, String>());
        }

        @Override
        public InputSource resolveEntity(String publicId, String systemId) {
            return new InputSource(new StringReader(""));
        }

        @Override
        public void startPrefixMapping(String prefix, String uri) {
            neu.put(prefix == null ? "" : prefix, uri == null ? "" : uri);
        }

        @Override
        public void startElement(String uri, String local, String qName, Attributes atts) {
            Map<String, String> gilt = new HashMap<String, String>(stapel.peek());
            gilt.putAll(neu);
            stapel.push(gilt);
            ebene++;
            if (dokument && ebene == 1 && !(NS.equals(uri) && "xmpMetadata".equals(local))) {
                fehler = fehler != null ? fehler : "Wurzel ist " + name(uri, local) + " statt xmpMetadata im Namensraum "
                                                   + NS;
            }
            if (dokument && ebene == 2 && aus == null && ergebnis == null
                && !(RDF.equals(uri) && "RDF".equals(local))) {
                fehler = fehler != null ? fehler : "in xmpMetadata steht " + name(uri, local) + " statt rdf:RDF";
            }
            if (dokument && ebene == 2 && ergebnis != null) {
                fehler = fehler != null ? fehler : "xmpMetadata enthaelt mehr als ein Element";
            }
            if (aus == null && ergebnis == null && RDF.equals(uri) && "RDF".equals(local)
                && (!dokument || ebene == 2)) {
                aus = new StringBuilder(4096);
                tiefe = 0;
                beginn(uri, local, qName, atts, gilt, true);
            } else if (aus != null) {
                tiefe++;
                beginn(uri, local, qName, atts, gilt, false);
            }
            neu = new LinkedHashMap<String, String>();
        }

        private void beginn(String uri, String local, String qName, Attributes atts, Map<String, String> gilt,
                            boolean wurzel) {
            aus.append('<').append(qn(uri, local, qName, gilt));
            Map<String, String> dekl = wurzel ? new java.util.TreeMap<String, String>(gilt) : neu;
            if (wurzel && dokument && NS.equals(dekl.get(""))) {
                // der Standard-Namensraum von xmpMetadata gilt im Paket nicht mehr
                dekl.remove("");
            } else if (wurzel && !gilt.containsKey("")) {
                // im Dokument xmpMetadata gilt sonst dessen Standard-Namensraum
                aus.append(" xmlns=\"\"");
            }
            for (Map.Entry<String, String> d : dekl.entrySet()) {
                aus.append(d.getKey().isEmpty() ? " xmlns" : " xmlns:" + d.getKey()).append("=\"");
                Xmltext.anhaengen(aus, d.getValue(), true);
                aus.append('"');
            }
            for (int i = 0; i < atts.getLength(); i++) {
                String q = atts.getQName(i);
                if (q != null && (q.equals("xmlns") || q.startsWith("xmlns:"))) {
                    continue;
                }
                aus.append(' ').append(qn(atts.getURI(i), atts.getLocalName(i), q, gilt)).append("=\"");
                Xmltext.anhaengen(aus, atts.getValue(i), true);
                aus.append('"');
            }
            aus.append('>');
        }

        @Override
        public void characters(char[] ch, int start, int length) {
            if (aus != null) {
                Xmltext.anhaengen(aus, new String(ch, start, length), false);
            }
        }

        @Override
        public void ignorableWhitespace(char[] ch, int start, int length) {
            characters(ch, start, length);
        }

        @Override
        public void endElement(String uri, String local, String qName) {
            Map<String, String> gilt = stapel.pop();
            ebene--;
            if (aus != null) {
                aus.append("</").append(qn(uri, local, qName, gilt)).append('>');
                if (tiefe == 0) {
                    ergebnis = aus.toString();
                    aus = null;
                } else {
                    tiefe--;
                }
            }
        }

        /** qName vom Parser, sonst aus dem Praefix, das fuer uri gilt. */
        private static String qn(String uri, String local, String qName, Map<String, String> gilt) {
            if (qName != null && !qName.isEmpty()) {
                return qName;
            }
            if (uri == null || uri.isEmpty()) {
                return local;
            }
            for (Map.Entry<String, String> e : gilt.entrySet()) {
                if (uri.equals(e.getValue())) {
                    return e.getKey().isEmpty() ? local : e.getKey() + ":" + local;
                }
            }
            return local;
        }

        private static String name(String uri, String local) {
            return uri == null || uri.isEmpty() ? local : "{" + uri + "}" + local;
        }
    }
}
