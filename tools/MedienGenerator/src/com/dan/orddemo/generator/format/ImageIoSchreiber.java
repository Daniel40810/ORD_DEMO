package com.dan.orddemo.generator.format;

import java.awt.image.BufferedImage;
import java.io.ByteArrayOutputStream;
import java.io.IOException;
import java.util.Iterator;
import java.util.List;
import java.util.zip.CRC32;

import javax.imageio.IIOImage;
import javax.imageio.ImageIO;
import javax.imageio.ImageTypeSpecifier;
import javax.imageio.ImageWriteParam;
import javax.imageio.ImageWriter;
import javax.imageio.metadata.IIOMetadata;
import javax.imageio.metadata.IIOMetadataNode;
import javax.imageio.stream.ImageOutputStream;

/**
 * Formate, die Java 8 von Haus aus schreibt: JPEG, PNG, GIF und BMP.
 * JPEG erhaelt danach EXIF und XMP als APP1-Segmente, PNG ein XMP-iTXt.
 */
final class ImageIoSchreiber {

    private static final float JPEG_QUALITAET = 0.88f;

    private ImageIoSchreiber() {
    }

    // ------------------------------------------------------------------ JPEG

    static byte[] jpeg(BufferedImage bild, BildMetadaten m) throws IOException {
        ImageWriter w = writer("jpeg");
        ImageWriteParam p = w.getDefaultWriteParam();
        p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
        p.setCompressionQuality(JPEG_QUALITAET);
        byte[] roh = schreibe(w, bild, p);

        byte[] exif = Exif.app1(m, bild.getWidth(), bild.getHeight());
        byte[] xmpKopf = (Xmp.JPEG_KENNUNG + "\0").getBytes(Puffer.ASCII);
        byte[] xmpText = Xmp.paket(m).getBytes(Puffer.UTF8);
        byte[] xmp = new byte[xmpKopf.length + xmpText.length];
        System.arraycopy(xmpKopf, 0, xmp, 0, xmpKopf.length);
        System.arraycopy(xmpText, 0, xmp, xmpKopf.length, xmpText.length);

        // Einfuegen hinter SOI und dem JFIF-APP0-Segment
        if ((roh[0] & 0xFF) != 0xFF || (roh[1] & 0xFF) != 0xD8) {
            throw new IOException("JPEG ohne SOI");
        }
        int pos = 2;
        if ((roh[2] & 0xFF) == 0xFF && (roh[3] & 0xFF) == 0xE0) {
            pos = 4 + (((roh[4] & 0xFF) << 8) | (roh[5] & 0xFF));
        }
        Puffer out = new Puffer(true, roh.length + exif.length + xmp.length + 16);
        out.bytes(roh, 0, pos);
        segment(out, 0xE1, exif);
        segment(out, 0xE1, xmp);
        out.bytes(roh, pos, roh.length - pos);
        return out.toByteArray();
    }

    /** JPEG ohne Metadaten (Einzelbild fuer Motion-JPEG oder PDF). */
    static byte[] jpegSchlicht(BufferedImage bild, float qualitaet) throws IOException {
        ImageWriter w = writer("jpeg");
        ImageWriteParam p = w.getDefaultWriteParam();
        p.setCompressionMode(ImageWriteParam.MODE_EXPLICIT);
        p.setCompressionQuality(qualitaet);
        return schreibe(w, bild, p);
    }

    private static void segment(Puffer out, int marker, byte[] nutzdaten) throws IOException {
        if (nutzdaten.length + 2 > 0xFFFF) {
            throw new IOException("APP-Segment zu gross: " + nutzdaten.length);
        }
        out.u8(0xFF).u8(marker).u16(nutzdaten.length + 2).bytes(nutzdaten);
    }

    // ------------------------------------------------------------------- PNG

    static byte[] png(BufferedImage bild, BildMetadaten m) throws IOException {
        byte[] roh = schreibe(writer("png"), bild, null);

        // iTXt: Schluessel \0 Kompression(0) Methode(0) Sprache \0 Uebersetzung \0 Text
        Puffer itxt = new Puffer(true, 2048);
        itxt.ascii(Xmp.PNG_SCHLUESSEL).u8(0).u8(0).u8(0).u8(0).u8(0)
            .bytes(Xmp.paket(m).getBytes(Puffer.UTF8));
        byte[] daten = itxt.toByteArray();

        // hinter IHDR einfuegen: Signatur (8) + IHDR-Block (4 + 4 + 13 + 4)
        int pos = 8 + 25;
        Puffer out = new Puffer(true, roh.length + daten.length + 16);
        out.bytes(roh, 0, pos);
        block(out, "iTXt", daten);
        out.bytes(roh, pos, roh.length - pos);
        return out.toByteArray();
    }

    private static void block(Puffer out, String typ, byte[] daten) {
        byte[] t = typ.getBytes(Puffer.ASCII);
        CRC32 crc = new CRC32();
        crc.update(t);
        crc.update(daten);
        out.u32(daten.length).bytes(t).bytes(daten).u32(crc.getValue());
    }

    // ------------------------------------------------------------------- BMP

    static byte[] bmp(BufferedImage bild) throws IOException {
        return schreibe(writer("bmp"), bild, null);
    }

    // ------------------------------------------------------------------- GIF

    static byte[] gif(BufferedImage bild) throws IOException {
        return schreibe(writer("gif"), bild, null);
    }

    /** Animiertes GIF mit Endlosschleife; Verzoegerung je Bild in Hundertstelsekunden. */
    static byte[] gifAnimiert(List<BufferedImage> bilder, int verzoegerung) throws IOException {
        ImageWriter w = writer("gif");
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        ImageOutputStream ios = ImageIO.createImageOutputStream(bos);
        try {
            w.setOutput(ios);
            w.prepareWriteSequence(null);
            boolean erstes = true;
            for (BufferedImage b : bilder) {
                ImageWriteParam p = w.getDefaultWriteParam();
                IIOMetadata md = w.getDefaultImageMetadata(ImageTypeSpecifier.createFromRenderedImage(b), p);
                String fmt = md.getNativeMetadataFormatName();
                IIOMetadataNode wurzel = (IIOMetadataNode) md.getAsTree(fmt);

                IIOMetadataNode gce = kind(wurzel, "GraphicControlExtension");
                gce.setAttribute("disposalMethod", "none");
                gce.setAttribute("userInputFlag", "FALSE");
                gce.setAttribute("transparentColorFlag", "FALSE");
                gce.setAttribute("delayTime", Integer.toString(verzoegerung));
                gce.setAttribute("transparentColorIndex", "0");

                if (erstes) {
                    IIOMetadataNode apps = kind(wurzel, "ApplicationExtensions");
                    IIOMetadataNode app = new IIOMetadataNode("ApplicationExtension");
                    app.setAttribute("applicationID", "NETSCAPE");
                    app.setAttribute("authenticationCode", "2.0");
                    app.setUserObject(new byte[] {1, 0, 0});   // Schleife, 0 = endlos
                    apps.appendChild(app);
                    erstes = false;
                }
                md.setFromTree(fmt, wurzel);
                w.writeToSequence(new IIOImage(b, null, md), p);
            }
            w.endWriteSequence();
        } finally {
            ios.close();
            w.dispose();
        }
        return bos.toByteArray();
    }

    private static IIOMetadataNode kind(IIOMetadataNode wurzel, String name) {
        for (int i = 0; i < wurzel.getLength(); i++) {
            if (wurzel.item(i).getNodeName().equalsIgnoreCase(name)) {
                return (IIOMetadataNode) wurzel.item(i);
            }
        }
        IIOMetadataNode n = new IIOMetadataNode(name);
        wurzel.appendChild(n);
        return n;
    }

    // ------------------------------------------------------------- allgemein

    private static ImageWriter writer(String format) throws IOException {
        Iterator<ImageWriter> it = ImageIO.getImageWritersByFormatName(format);
        if (!it.hasNext()) {
            throw new IOException("Kein ImageIO-Schreiber fuer " + format);
        }
        return it.next();
    }

    private static byte[] schreibe(ImageWriter w, BufferedImage bild, ImageWriteParam p) throws IOException {
        ByteArrayOutputStream bos = new ByteArrayOutputStream();
        ImageOutputStream ios = ImageIO.createImageOutputStream(bos);
        try {
            w.setOutput(ios);
            w.write(null, new IIOImage(bild, null, null), p);
        } finally {
            ios.close();
            w.dispose();
        }
        return bos.toByteArray();
    }
}
