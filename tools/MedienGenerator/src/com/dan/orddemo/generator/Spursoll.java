package com.dan.orddemo.generator;

import java.util.List;

/**
 * Sollwerte einer GPX-Spur (Nachtrag 7b): was das Kuestenarchiv aus der Datei
 * lesen muss - Name, Zahl der Spur- und Wegpunkte, Laenge, Beginn und Ende.
 * Steht im Manifest neben "soll" als "spur".
 *
 * Die Laenge rechnet der Generator aus den Koordinaten, wie sie in der Datei
 * stehen (6 Nachkommastellen), Abschnitt fuer Abschnitt nach Vincenty auf dem
 * WGS84-Ellipsoid - so rechnet auch Oracle Spatial mit SRID 8307 (geodaetisch).
 */
public final class Spursoll {

    private final String name;
    private final int punkte;
    private final int wegpunkte;
    private final double laengeM;
    private final String beginn;
    private final String ende;

    public Spursoll(String name, List<double[]> breiteLaenge, int wegpunkte, String beginn, String ende) {
        this.name = name;
        this.punkte = breiteLaenge.size();
        this.wegpunkte = wegpunkte;
        double summe = 0;
        for (int i = 1; i < breiteLaenge.size(); i++) {
            double[] a = breiteLaenge.get(i - 1);
            double[] b = breiteLaenge.get(i);
            summe += vincenty(a[0], a[1], b[0], b[1]);
        }
        this.laengeM = Math.round(summe * 10.0) / 10.0;
        this.beginn = beginn;
        this.ende = ende;
    }

    public String getName() {
        return name;
    }

    public int getPunkte() {
        return punkte;
    }

    public int getWegpunkte() {
        return wegpunkte;
    }

    public double getLaengeM() {
        return laengeM;
    }

    /** UTC, xsd:dateTime mit Z */
    public String getBeginn() {
        return beginn;
    }

    public String getEnde() {
        return ende;
    }

    /** Abstand zweier Punkte auf dem WGS84-Ellipsoid in Metern (Vincenty, inverse Aufgabe). */
    static double vincenty(double lat1, double lon1, double lat2, double lon2) {
        final double a = 6378137.0;
        final double f = 1 / 298.257223563;
        final double b = (1 - f) * a;
        double l = StrictMath.toRadians(lon2 - lon1);
        double u1 = StrictMath.atan((1 - f) * StrictMath.tan(StrictMath.toRadians(lat1)));
        double u2 = StrictMath.atan((1 - f) * StrictMath.tan(StrictMath.toRadians(lat2)));
        double sinU1 = StrictMath.sin(u1);
        double cosU1 = StrictMath.cos(u1);
        double sinU2 = StrictMath.sin(u2);
        double cosU2 = StrictMath.cos(u2);
        double lambda = l;
        double sinSigma = 0;
        double cosSigma = 1;
        double sigma = 0;
        double cos2Alpha = 1;
        double cos2SigmaM = 0;
        for (int i = 0; i < 200; i++) {
            double sinLambda = StrictMath.sin(lambda);
            double cosLambda = StrictMath.cos(lambda);
            sinSigma = StrictMath.sqrt((cosU2 * sinLambda) * (cosU2 * sinLambda)
                    + (cosU1 * sinU2 - sinU1 * cosU2 * cosLambda) * (cosU1 * sinU2 - sinU1 * cosU2 * cosLambda));
            if (sinSigma == 0) {
                return 0;
            }
            cosSigma = sinU1 * sinU2 + cosU1 * cosU2 * cosLambda;
            sigma = StrictMath.atan2(sinSigma, cosSigma);
            double sinAlpha = cosU1 * cosU2 * sinLambda / sinSigma;
            cos2Alpha = 1 - sinAlpha * sinAlpha;
            cos2SigmaM = cos2Alpha == 0 ? 0 : cosSigma - 2 * sinU1 * sinU2 / cos2Alpha;
            double c = f / 16 * cos2Alpha * (4 + f * (4 - 3 * cos2Alpha));
            double vorher = lambda;
            lambda = l + (1 - c) * f * sinAlpha
                     * (sigma + c * sinSigma * (cos2SigmaM + c * cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM)));
            if (StrictMath.abs(lambda - vorher) < 1e-12) {
                break;
            }
        }
        double uSq = cos2Alpha * (a * a - b * b) / (b * b);
        double grossA = 1 + uSq / 16384 * (4096 + uSq * (-768 + uSq * (320 - 175 * uSq)));
        double grossB = uSq / 1024 * (256 + uSq * (-128 + uSq * (74 - 47 * uSq)));
        double deltaSigma = grossB * sinSigma * (cos2SigmaM + grossB / 4 * (cosSigma * (-1 + 2 * cos2SigmaM * cos2SigmaM)
                - grossB / 6 * cos2SigmaM * (-3 + 4 * sinSigma * sinSigma) * (-3 + 4 * cos2SigmaM * cos2SigmaM)));
        return b * grossA * (sigma - deltaSigma);
    }
}
