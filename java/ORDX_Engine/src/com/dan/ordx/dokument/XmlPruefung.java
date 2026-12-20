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
            e.befund(Meldung.XML_NICHT_WOHLGEFORMT, "Zeile " + x.getLineNumber() + ", Spalte " + x.getColumnNumber()
                     + ": " + x.getMessage());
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
