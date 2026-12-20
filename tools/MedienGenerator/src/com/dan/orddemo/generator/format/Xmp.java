package com.dan.orddemo.generator.format;

import java.util.Locale;

/**
 * Baut ein XMP-Paket (RDF/XML, UTF-8) mit Titel, Beschreibung, Schlagworten,
 * Urheber, Rechten, Aufnahmezeit, Ort und GPS-Position.
 */
final class Xmp {

    /** Kennung des XMP-Namensraums am Anfang eines JPEG-APP1-Segments. */
    static final String JPEG_KENNUNG = "http://ns.adobe.com/xap/1.0/";

    /** Schluesselwort des PNG-iTXt-Blocks fuer XMP. */
    static final String PNG_SCHLUESSEL = "XML:com.adobe.xmp";

    private Xmp() {
    }

    static String paket(BildMetadaten m) {
        StringBuilder sb = new StringBuilder(2048);
        sb.append("<?xpacket begin=\"\uFEFF\" id=\"W5M0MpCehiHzreSzNTczkc9d\"?>\n");
        sb.append("<x:xmpmeta xmlns:x=\"adobe:ns:meta/\" x:xmptk=\"").append(Exif.SOFTWARE).append("\">\n");
        sb.append(" <rdf:RDF xmlns:rdf=\"http://www.w3.org/1999/02/22-rdf-syntax-ns#\">\n");
        sb.append("  <rdf:Description rdf:about=\"\"\n");
        sb.append("    xmlns:dc=\"http://purl.org/dc/elements/1.1/\"\n");
        sb.append("    xmlns:xmp=\"http://ns.adobe.com/xap/1.0/\"\n");
        sb.append("    xmlns:photoshop=\"http://ns.adobe.com/photoshop/1.0/\"\n");
        sb.append("    xmlns:exif=\"http://ns.adobe.com/exif/1.0/\">\n");
        sb.append("   <dc:title><rdf:Alt><rdf:li xml:lang=\"x-default\">")
          .append(xml(m.getTitel())).append("</rdf:li></rdf:Alt></dc:title>\n");
        sb.append("   <dc:description><rdf:Alt><rdf:li xml:lang=\"x-default\">")
          .append(xml(m.getBeschreibung())).append("</rdf:li></rdf:Alt></dc:description>\n");
        sb.append("   <dc:subject><rdf:Bag>");
        for (String s : m.getSchlagworte()) {
            sb.append("<rdf:li>").append(xml(s)).append("</rdf:li>");
        }
        sb.append("</rdf:Bag></dc:subject>\n");
        sb.append("   <dc:creator><rdf:Seq><rdf:li>K\u00fcstenarchiv ORD_DEMO</rdf:li></rdf:Seq></dc:creator>\n");
        sb.append("   <dc:rights><rdf:Alt><rdf:li xml:lang=\"x-default\">frei, synthetisch erzeugt</rdf:li></rdf:Alt></dc:rights>\n");
        sb.append("   <xmp:CreateDate>").append(m.getAufnahmeIso()).append("</xmp:CreateDate>\n");
        sb.append("   <xmp:CreatorTool>").append(Exif.SOFTWARE).append("</xmp:CreatorTool>\n");
        sb.append("   <photoshop:City>").append(xml(m.getGemeinde())).append("</photoshop:City>\n");
        sb.append("   <photoshop:State>Schleswig-Holstein</photoshop:State>\n");
        sb.append("   <photoshop:Country>Deutschland</photoshop:Country>\n");
        sb.append("   <exif:GPSLatitude>").append(gps(m.getBreite(), 'N', 'S')).append("</exif:GPSLatitude>\n");
        sb.append("   <exif:GPSLongitude>").append(gps(m.getLaenge(), 'E', 'W')).append("</exif:GPSLongitude>\n");
        sb.append("   <exif:GPSMapDatum>WGS-84</exif:GPSMapDatum>\n");
        sb.append("  </rdf:Description>\n");
        sb.append(" </rdf:RDF>\n");
        sb.append("</x:xmpmeta>\n");
        sb.append("<?xpacket end=\"w\"?>");
        return sb.toString();
    }

    /** XMP-GPS-Schreibweise "GGG,MM.mmmmmmR", z. B. 54,22.380000N */
    private static String gps(double grad, char positiv, char negativ) {
        double a = Math.abs(grad);
        int g = (int) Math.floor(a);
        double min = (a - g) * 60.0;
        return String.format(Locale.ROOT, "%d,%.6f%c", g, min, grad >= 0 ? positiv : negativ);
    }

    private static String xml(String s) {
        return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;").replace("\"", "&quot;");
    }
}
