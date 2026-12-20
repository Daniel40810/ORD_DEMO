package com.dan.orddemo.generator;

/**
 * Die Bewegung eines Films: was sich von Einzelbild zu Einzelbild aendert.
 */
public enum Film {

    /** Drehendes Leuchtfeuer bei Nacht; jedes Bild neu gemalt. */
    LEUCHTFEUER("Drehendes Leuchtfeuer"),
    /** Kameraschwenk ueber den Strand, Brandungslinien laufen an, Moewen ziehen vorbei. */
    BRANDUNG("Schwenk \u00fcber die Brandung"),
    /** Kreisende Moewen mit Fluegelschlag vor dem Hafen. */
    MOEWEN("Kreisende M\u00f6wen"),
    /** Ein Kutter legt ab und laeuft aus, mit Heckwelle. */
    KUTTER("Auslaufender Kutter"),
    /** Gewitter mit Regen und Blitzen, Donner im Ton passend zu den Blitzen. */
    GEWITTER("Blitze und Regen"),
    /** Langsame Fahrt auf die Robben (Zoom). */
    ROBBEN_ZOOM("Zoom auf die Sandbank");

    private final String name;

    Film(String name) {
        this.name = name;
    }

    public String getName() {
        return name;
    }
}
