package com.dan.ordx.quelle;

import java.io.IOException;
import java.util.LinkedHashMap;
import java.util.Map;

/**
 * Blockpuffer vor einer langsamen Quelle (LOB in der Datenbank).
 *
 * Liest in festen Bloecken (Standard 64 KB) und haelt die zuletzt benutzten
 * Bloecke vor (Standard 16, also 1 MB). Leser springen so beliebig im Inhalt,
 * ohne dass ein grosses Medium ganz in den Speicher muss.
 */
public final class PufferQuelle extends Quelle {

    public static final int BLOCK = 64 * 1024;
    public static final int BLOECKE = 16;

    private final Quelle innen;
    private final int block;
    private final long laenge;
    private final Map<Long, byte[]> puffer;
    private long zugriffe;
    private long nachgeladen;

    public PufferQuelle(Quelle innen) throws IOException {
        this(innen, BLOCK, BLOECKE);
    }

    public PufferQuelle(Quelle innen, int block, final int bloecke) throws IOException {
        this.innen = innen;
        this.block = block;
        this.laenge = innen.laenge();
        this.puffer = new LinkedHashMap<Long, byte[]>(bloecke * 2, 0.75f, true) {
            private static final long serialVersionUID = 1L;

            @Override
            protected boolean removeEldestEntry(Map.Entry<Long, byte[]> eldest) {
                return size() > bloecke;
            }
        };
    }

    @Override
    public long laenge() {
        return laenge;
    }

    @Override
    public int lesen(long pos, byte[] ziel, int off, int len) throws IOException {
        if (pos >= laenge || len <= 0) {
            return 0;
        }
        int gesamt = 0;
        while (len > 0 && pos < laenge) {
            long nr = pos / block;
            byte[] b = block(nr);
            int inBlock = (int) (pos - nr * block);
            int n = Math.min(len, b.length - inBlock);
            if (n <= 0) {
                break;
            }
            System.arraycopy(b, inBlock, ziel, off, n);
            pos += n;
            off += n;
            len -= n;
            gesamt += n;
        }
        return gesamt;
    }

    private byte[] block(long nr) throws IOException {
        zugriffe++;
        byte[] b = puffer.get(nr);
        if (b == null) {
            nachgeladen++;
            long start = nr * block;
            int n = (int) Math.min(block, laenge - start);
            b = new byte[n];
            int gelesen = 0;
            while (gelesen < n) {
                int r = innen.lesen(start + gelesen, b, gelesen, n - gelesen);
                if (r <= 0) {
                    throw new IOException("Quelle endet vorzeitig bei Byte " + (start + gelesen));
                }
                gelesen += r;
            }
            puffer.put(nr, b);
        }
        return b;
    }

    /** Statistik fuer Pruefungen: Blockzugriffe und davon nachgeladen. */
    public String statistik() {
        return zugriffe + " Zugriffe, " + nachgeladen + " Bloecke geladen";
    }
}
