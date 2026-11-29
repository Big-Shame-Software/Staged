import CoreGraphics

// The general pattern vocabulary of the block prints: which word chooses which pattern, and the knobs each word sets.
// Rows are in priority order: the first row that names a pattern decides the pattern; every matched row's knob values
// apply. This is the engine's default table. A host may replace it, or add its own
// rows, which stay with that host.

public enum StageWordTable {
    /// Word, pattern, scale, density, irregularity, wear, inks.
    public static let rows: [(word: String, pattern: String, scale: Double?, density: Double?, irregularity: Double?,
                              wear: Double?, inks: [String])] = [
        ("herringbone", "herringbone", nil, nil, nil, nil, []),
        ("flagstones", "flags", nil, nil, nil, nil, []),
        ("flags", "flags", nil, nil, nil, nil, []),
        ("rough", "rubble", nil, nil, 0.9, nil, []),
        ("rubble", "rubble", nil, nil, nil, nil, []),
        ("dressed", "-", nil, nil, 0.08, nil, []),
        ("stone", "ashlar", nil, nil, nil, nil, []),
        ("ashlar", "ashlar", nil, nil, nil, nil, []),
        ("old", "-", nil, nil, nil, 0.8, []),
        ("worn", "-", nil, nil, nil, 0.8, []),
        ("new", "-", nil, nil, nil, 0, []),
        ("large", "-", 1.4, nil, nil, nil, []),
        ("fine", "-", 0.75, nil, nil, nil, []),
        ("plain", "-", nil, nil, 0.1, nil, []),
        ("dark", "-", nil, nil, nil, 0.5, []),
        ("poor", "-", nil, nil, nil, 0.8, []),
        ("grand", "-", 1.2, nil, nil, nil, []),
        ("planks", "planks", nil, nil, nil, nil, []),
        ("plank", "planks", nil, nil, nil, nil, []),
        ("boards", "planks", nil, nil, nil, nil, []),
        ("board", "planks", nil, nil, nil, nil, []),
        ("cosy", "planks", nil, nil, 0.3, 0.3, []),
        ("timber", "framing", nil, nil, nil, nil, []),
        ("frame", "framing", nil, nil, nil, nil, []),
        ("framing", "framing", nil, nil, nil, nil, []),
        ("plaster", "framing", nil, nil, 0.3, nil, []),
        ("thatch", "thatch", nil, nil, nil, nil, []),
        ("grass", "grass", nil, nil, nil, nil, []),
        ("earth", "earth", nil, nil, nil, nil, []),
        ("sand", "sand", nil, nil, nil, nil, []),
        ("rock", "strata", nil, nil, nil, nil, []),
        ("water", "ripples", nil, nil, nil, nil, []),
        ("bark", "bark", nil, nil, nil, nil, []),
        ("royal", "diaper:fleur", nil, nil, nil, 0.2, []),
        ("rich", "diaper:quatrefoil", nil, nil, nil, 0.2, []),
        ("regal", "ermine", nil, nil, nil, nil, []),
        ("witch", "diaper:star", 0.5, nil, nil, nil, []),
        ("magic", "diaper:star", 0.5, nil, nil, nil, []),
        ("sweet", "candy", nil, nil, nil, nil, []),
        ("candy", "candy", nil, nil, nil, nil, []),
        ("gumdrops", "gumdrops", nil, nil, nil, nil, []),
    ]
}
