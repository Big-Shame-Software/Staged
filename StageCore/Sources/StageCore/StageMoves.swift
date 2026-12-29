import Foundation

/// One move a reel's action can name in its `verb`, read as written (RB3-S, D-0086).
public struct StageMove: Equatable, Sendable {
    /// Which code reads the word. `everyReel` words are the 0.1.0 verbs: every reel reads them as written, and the
    /// verb table and typo match resolve other words to them (StagePlay.resolveVerb). The rest are house-reel words,
    /// read as written and never by typo, each by its own code: say and think (HouseText), the vehicle and rider words
    /// (M3), climb (M5), fly (M6), coast (SL1), sink and swim (SW1), hold (HL1).
    public enum Family: Sendable { case everyReel, text, vehicle, rider, climb, fly, coast, sink, swim, hold }

    public let move: String
    public let family: Family
    /// Who the move is for, by the reel maker's actor kinds (person, animal, vehicle, still, flier, voice). Said for
    /// people and ReelBacklot; the check itself doesn't read it.
    public let kinds: [String]
    /// Where FORMAT-2 describes it.
    public let spec: String
    /// The action keys of the move's own that people and ReelBacklot most need to know, when listed (SEAT-S: `sit`'s
    /// `on` and `seat`, FORMAT-2 §20.3); empty for a move whose keys aren't listed here yet. The check doesn't read it.
    public var keys: [String] = []

    public init(move: String, family: Family, kinds: [String], spec: String, keys: [String] = []) {
        self.move = move; self.family = family; self.kinds = kinds; self.spec = spec; self.keys = keys
    }
}

extension StageKit {
    /// Every move `StageRender --check` accepts as written, in the order Staged declares them, with no duplicates.
    /// The checker reads its words from here (knownVerbs, HouseReel.vehicleVerbs and riderVerbs, the climb, fly,
    /// coast, sink, swim and hold words, and say and think), and `StageRender --moves` prints it (`stagerender-moves/1`).
    /// A new move lands here first; then its own code draws it.
    public static let allMoves: [StageMove] = [
        // the 0.1.0 verbs, in knownVerbs' order (the typo match takes the first nearest)
        StageMove(move: "walk", family: .everyReel, kinds: ["person", "animal"], spec: "FORMAT-2 §4.7"),
        StageMove(move: "enter", family: .everyReel, kinds: ["person", "animal"], spec: "FORMAT-2 §4.7"),
        StageMove(move: "sit", family: .everyReel, kinds: ["person", "animal"], spec: "FORMAT-2 §4.1", keys: ["on", "seat"]),
        StageMove(move: "eat", family: .everyReel, kinds: ["person"], spec: "FORMAT-2 §4.7"),
        StageMove(move: "stand", family: .everyReel, kinds: ["person", "animal", "still", "flier"], spec: "FORMAT-2 §4.1"),
        StageMove(move: "use", family: .everyReel, kinds: ["person"], spec: "FORMAT-2 §4.7"),
        StageMove(move: "take", family: .everyReel, kinds: ["person"], spec: "FORMAT-2 §4.4"),
        StageMove(move: "give", family: .everyReel, kinds: ["person"], spec: "FORMAT-2 §4.4"),
        StageMove(move: "fight", family: .everyReel, kinds: ["person"], spec: "FORMAT-2 §4.7"),
        StageMove(move: "build", family: .everyReel, kinds: ["person"], spec: "FORMAT-2 §4.7"),
        StageMove(move: "wag", family: .everyReel, kinds: ["animal"], spec: "FORMAT-2 §4.7"),
        // house reels' own words
        StageMove(move: "say", family: .text, kinds: ["person", "vehicle", "still", "flier", "voice"], spec: "FORMAT-2 §4.6"),
        StageMove(move: "think", family: .text, kinds: ["person", "still", "voice"], spec: "FORMAT-2 §4.6"),
        StageMove(move: "drive", family: .vehicle, kinds: ["vehicle"], spec: "FORMAT-2 §4.5"),
        StageMove(move: "stop", family: .vehicle, kinds: ["vehicle"], spec: "FORMAT-2 §4.5"),
        StageMove(move: "park", family: .vehicle, kinds: ["vehicle"], spec: "FORMAT-2 §4.5"),
        StageMove(move: "board", family: .rider, kinds: ["person"], spec: "FORMAT-2 §4.5"),
        StageMove(move: "alight", family: .rider, kinds: ["person"], spec: "FORMAT-2 §4.5"),
        StageMove(move: "climb", family: .climb, kinds: ["person"], spec: "FORMAT-2 §14.1"),
        StageMove(move: "fly", family: .fly, kinds: ["flier"], spec: "FORMAT-2 §15.2"),
        StageMove(move: "coast", family: .coast, kinds: ["vehicle", "still"], spec: "FORMAT-2 §16.1"),
        StageMove(move: "sink", family: .sink, kinds: ["vehicle"], spec: "FORMAT-2 §18.2"),
        StageMove(move: "swim", family: .swim, kinds: ["person"], spec: "FORMAT-2 §18.3"),
        StageMove(move: "bathe", family: .swim, kinds: ["person"], spec: "FORMAT-2 §18.3"),
        StageMove(move: "tread-water", family: .swim, kinds: ["person"], spec: "FORMAT-2 §18.3"),
        // a wait that keeps the pose they are in: seated stays seated (HL1, D-0094)
        StageMove(move: "hold", family: .hold, kinds: ["person", "animal", "vehicle", "still", "flier"], spec: "FORMAT-2 §21"),
    ]

    /// The words of one family, in the list's order.
    public static func moveWords(_ family: StageMove.Family) -> [String] {
        allMoves.filter { $0.family == family }.map(\.move)
    }

    /// The move a word names as written in a house reel (lowercased, trimmed), or nil when it isn't one.
    public static func houseMove(_ verb: String) -> StageMove? {
        movesByWord[verb.lowercased().trimmingCharacters(in: .whitespaces)]
    }
    /// The list by word, built once: the checks call houseMove for every action, several times.
    static let movesByWord = Dictionary(uniqueKeysWithValues: allMoves.map { ($0.move, $0) })

    /// The format `StageRender --moves` prints.
    public static let movesFormat = "stagerender-moves/1"

    /// `StageRender --moves`: `{"format": "stagerender-moves/1", "moves": [{"move", "kinds", "spec"}, …]}`, in the
    /// list's order, ending in a newline. A move with `keys` lists them too (`"keys": [...]`, after `spec`).
    public static func movesJSON() -> String {
        func q(_ s: String) -> String {
            // the words, kinds and specs are plain text with no quote, backslash or control character; JSON-escape anyway
            // and anything past ASCII (the § in a spec) as \uXXXX, so stdout is plain ASCII whatever a reader's locale
            let d = try! JSONSerialization.data(withJSONObject: [s], options: [.withoutEscapingSlashes])
            let json = String(String(decoding: d, as: UTF8.self).dropFirst().dropLast())
            return json.utf16.map { $0 < 0x80 ? String(UnicodeScalar(UInt8($0))) : String(format: "\\u%04x", $0) }.joined()
        }
        let rows = allMoves.map { m in
            "    {\"move\": \(q(m.move)), \"kinds\": [\(m.kinds.map(q).joined(separator: ", "))], \"spec\": \(q(m.spec))"
                + (m.keys.isEmpty ? "" : ", \"keys\": [\(m.keys.map(q).joined(separator: ", "))]") + "}"
        }
        return "{\"format\": \(q(movesFormat)),\n \"moves\": [\n" + rows.joined(separator: ",\n") + "\n ]}\n"
    }
}
