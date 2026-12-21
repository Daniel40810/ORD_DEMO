package com.dan.ordx.dokument;

import com.dan.ordx.Ergebnis;
import com.dan.ordx.Meldung;
import com.dan.ordx.quelle.Quelle;
import com.dan.ordx.quelle.QuellenStrom;
import java.io.IOException;
import java.io.StringReader;
import javax.xml.parsers.SAXParser;
import javax.xml.parsers.SAXParserFactory;
import org.xml.sax.EntityResolver;
import org.xml.sax.InputSource;
import org.xml.sax.SAXException;
import org.xml.sax.SAXParseException;
import org.xml.sax.helpers.DefaultHandler;

/**
 * Prueft XML und GPX auf Wohlgeformtheit (SAX, mit Namensraeumen). Externe
 * Entitaeten und DTDs werden nicht geladen. Nicht wohlgeformt ist eine
 * WARNUNG (ORDX-0508): Der Inhalt ist als Text lesbar. Einen Zeichensatz, den
 * der Parser nicht kennt, hat die Erkennung schon gemeldet (ORDX-0502); dann
 * bleibt es bei einem Hinweis.
 */
final class XmlPruefung {

    /** Laedt nichts von aussen (benannte Klasse, README Regel 4). */
    static final class KeinLaden extends DefaultHandler implements EntityResolver {
        @Override
        public InputSource resolveEntity(String publicId, String systemId) {
            return new InputSource(new StringReader(""));
        }
    }

    private XmlPruefung() {
    }

    private static void merkmal(SAXParserFactory f, String name, boolean wert) {
        try {
            f.setFeature(name, wert);
        } catch (Exception e) {
            // Parser kennt das Merkmal nicht (z. B. in der OJVM) - der EntityResolver sichert trotzdem ab
        }
    }

    /**
     * Byte-Stelle zu Zeile und Spalte des Parsers (fuer den Beobachter, ab 0.4.1):
     * Zeilen enden mit LF, CR oder CRLF; Spalten zaehlen Zeichen. Bei UTF-8 gelten
     * Folgebytes nicht als Zeichen; UTF-16 und UTF-32 bleiben ohne Stelle (-1).
     */
    static long stelle(Quelle q, Ergebnis e, int zeile, int spalte) {
        try {
            Object zs = e.wert("zeichensatz");
            String z = zs == null ? "UTF-8" : zs.toString().toUpperCase(java.util.Locale.ROOT);
            if (zeile < 1 || z.startsWith("UTF-16") || z.startsWith("UTF-32")) {
                return -1;
            }
            boolean utf8 = z.equals("UTF-8");
            long n = q.laenge();
            byte[] b = q.bytes(0, (int) Math.min(n, 64L * 1024 * 1024));
            int p = b.length >= 3 && (b[0] & 0xFF) == 0xEF && (b[1] & 0xFF) == 0xBB && (b[2] & 0xFF) == 0xBF ? 3 : 0;
            int nr = 1;
            while (nr < zeile && p < b.length) {
                if (b[p] == '\n') {
                    nr++;
                } else if (b[p] == '\r') {
                    if (p + 1 >= b.length || b[p + 1] != '\n') {
                        nr++;
                    }
                }
                p++;
            }
            int zeichen = 1;
            while (zeichen < spalte && p < b.length && b[p] != '\n' && b[p] != '\r') {
                p++;
                while (utf8 && p < b.length && (b[p] & 0xC0) == 0x80) {
                    p++;
                }
                zeichen++;
            }
            return Math.min(p, Math.max(0, n - 1));
        } catch (IOException | RuntimeException x) {
            return -1;
        }
    }

    static void pruefen(Quelle q, Ergebnis e) throws IOException {
        SAXParserFactory f = SAXParserFactory.newInstance();
        f.setNamespaceAware(true);
        f.setValidating(false);
        merkmal(f, "http://xml.org/sax/features/external-general-entities", false);
        merkmal(f, "http://xml.org/sax/features/external-parameter-entities", false);
        merkmal(f, "http://apache.org/xml/features/nonvalidating/load-external-dtd", false);
        KeinLaden h = new KeinLaden();
        try {
            SAXParser p = f.newSAXParser();
            org.xml.sax.XMLReader r = p.getXMLReader();
            r.setEntityResolver(h);
            r.setContentHandler(h);
            r.setErrorHandler(h);
            r.parse(new InputSource(new QuellenStrom(q, 0)));
        } catch (SAXParseException x) {
            long stelle = e.beobachtet() ? stelle(q, e, x.getLineNumber(), x.getColumnNumber()) : -1;
            e.befundBei(stelle, Meldung.XML_NICHT_WOHLGEFORMT, "Zeile " + x.getLineNumber() + ", Spalte "
                        + x.getColumnNumber() + ": " + x.getMessage());
        } catch (SAXException x) {
            e.befund(Meldung.XML_NICHT_WOHLGEFORMT, String.valueOf(x.getMessage()));
        } catch (java.io.UnsupportedEncodingException x) {
            // die Erkennung meldet den unbekannten Zeichensatz schon (ORDX-0502)
            e.befund(Meldung.DOKUMENT_KOPF_ABWEICHUNG, "XML nicht geprueft: Zeichensatz " + x.getMessage()
                     + " kennt der Parser nicht");
        } catch (java.io.CharConversionException x) {
            // Bytes passen nicht zum erklaerten Zeichensatz: nach XML 1.0 ein schwerer Fehler
            e.befund(Meldung.XML_NICHT_WOHLGEFORMT, "Zeichen passen nicht zum Zeichensatz: " + x.getMessage());
        } catch (javax.xml.parsers.ParserConfigurationException x) {
            e.befund(Meldung.DOKUMENT_KOPF_ABWEICHUNG, "XML-Parser nicht verfuegbar: " + x.getMessage());
        }
    }
}
