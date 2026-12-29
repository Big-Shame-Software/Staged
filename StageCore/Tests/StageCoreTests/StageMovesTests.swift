import XCTest
@testable import StageCore

/// The one list of moves (RB3-S, D-0086): `StageKit.allMoves` holds every word `--check` accepts as written, the
/// checker reads its words from it, and `StageRender --moves` prints it as `stagerender-moves/1` for HouseStyle's
/// adaptation engine and ReelBacklot.
final class StageMovesTests: XCTestCase {
    var savedCatalogues: [URL] = []
    override func setUp() {
        savedCatalogues = HouseReel.catalogues
        HouseReel.catalogues = HouseReel.macCatalogues(resources: ReelMakerTests.house, store: nil)
    }
    override func tearDown() { HouseReel.catalogues = savedCatalogues }

    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    /// HouseStyle's hand-copied fallback (`adapt/steps.py` STAGED_MOVES, HouseStyle D-0169), as of RB3 part A.
    static let houseStyleFallback = ["walk", "enter", "eat", "stand", "use", "take", "give", "fight", "build", "wag",
                                     "sit", "leave", "window", "carry", "put", "drive", "stop", "park", "board", "alight",
                                     "say", "think", "climb", "pan", "fly", "land", "coast", "sink", "swim", "bathe",
                                     "tread-water"]

    // MARK: the output

    func testTheOutputIsStageRenderMovesOneInTheListsOrderWithNoDuplicates() throws {
        let text = StageKit.movesJSON()
        XCTAssertTrue(text.hasSuffix("}\n"))
        XCTAssertTrue(text.unicodeScalars.allSatisfy(\.isASCII), "plain ASCII on stdout")
        let top = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any])
        XCTAssertEqual(Set(top.keys), ["format", "moves"])
        XCTAssertEqual(top["format"] as? String, "stagerender-moves/1")
        let moves = try XCTUnwrap(top["moves"] as? [[String: Any]])
        let word = try NSRegularExpression(pattern: "^[a-z][a-z-]*$")
        var words: [String] = []
        for m in moves {
            let w = try XCTUnwrap(m["move"] as? String)
            // `keys` is optional, listed where a move's own keys are (SEAT-S: sit's on and seat), and only action keys
            XCTAssertEqual(Set(m.keys).subtracting(["keys"]), ["move", "kinds", "spec"], w)
            if let ks = m["keys"] {
                let list = try XCTUnwrap(ks as? [String], w)
                XCTAssertFalse(list.isEmpty, w)
                XCTAssertTrue(Set(list).isSubset(of: HouseReel.actionKeys), "\(w): \(list)")
            }
            XCTAssertNotNil(word.firstMatch(in: w, range: NSRange(w.startIndex..., in: w)), "\(w) is a plain word")
            let kinds = try XCTUnwrap(m["kinds"] as? [String], w)
            XCTAssertFalse(kinds.isEmpty, w)
            XCTAssertTrue(Set(kinds).isSubset(of: ["person", "animal", "vehicle", "still", "flier", "voice"]), w)
            XCTAssertTrue((m["spec"] as? String)?.hasPrefix("FORMAT-2 §") ?? false, w)     // decoded from \u00a7
            words.append(w)
        }
        XCTAssertEqual(words.count, Set(words).count, "no duplicates")
        XCTAssertEqual(words, StageKit.allMoves.map(\.move), "the order Staged declares them in")
        XCTAssertEqual(StageKit.movesJSON(), text, "the same every time")
        // a sit's seat number (FORMAT-2 §20.3) is on the one list
        XCTAssertEqual(moves.first { $0["move"] as? String == "sit" }?["keys"] as? [String], ["on", "seat"])
    }

    // MARK: parity with the checker

    /// One house reel whose person does each word in turn; the words the check resolved some other way (a fallback
    /// line `fallback: verb <word> -> …`) are returned.
    func notAsWritten(_ words: [String]) -> Set<String> {
        let actions = words.map { #"{ "actor": "kit", "verb": "\#($0)", "seconds": 1 }"# }.joined(separator: ",\n")
        let reel = Data("""
        {
          "format": "staging/2",
          "title": "Moves",
          "places": { "room": { "frame": "open" } },
          "scenes": [
            {
              "id": "moves",
              "place": "room",
              "actors": { "kit": { "use": "stock/cast/kit-the-child" } },
              "start": { "kit": [900, 1400] },
              "actions": [
                \(actions)
              ]
            }
          ]
        }
        """.utf8)
        let c = HouseReel.check(data: reel, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertFalse(c.problems.contains { $0.contains("cannot be read") || $0.contains("could not be drawn") }, "\(c.problems)")
        return Set(words.filter { w in c.fallbacks.contains { $0.hasPrefix("fallback: verb \(w) -> ") } })
    }

    /// Every verb written in a reel that comes with Staged or its tests, each lowercased and trimmed.
    func everyWrittenVerb() -> Set<String> {
        var out = Set<String>()
        func walk(_ v: Any) {
            if let d = v as? [String: Any] {
                if let s = d["verb"] as? String { out.insert(s.lowercased().trimmingCharacters(in: .whitespaces)) }
                d.values.forEach(walk)
            } else if let a = v as? [Any] { a.forEach(walk) }
        }
        for dir in ["Examples", "Resources", "Tests"] {
            guard let e = FileManager.default.enumerator(at: Self.repo.appendingPathComponent(dir), includingPropertiesForKeys: nil) else { continue }
            for case let u as URL in e where u.pathExtension == "reel" {
                if let d = FileManager.default.contents(atPath: u.path), let j = try? JSONSerialization.jsonObject(with: d) { walk(j) }
            }
        }
        return out
    }

    func testEveryListedWordPassesTheCheckAsWritten() {
        let words = StageKit.allMoves.map(\.move)
        XCTAssertEqual(notAsWritten(words), [], "every listed move is read as written")
        // and as a reel may write it: capitalised, with spaces around
        XCTAssertEqual(notAsWritten(words.map { " " + $0.capitalized + " " }), [])
    }

    func testEveryWordTheCheckAcceptsAsWrittenIsListed() {
        // the words a reel might write: the verb table, the reel maker's menus, HouseStyle's list, FORMAT-2's aliases,
        // every verb in a reel that comes with Staged or its tests, and near misses of the listed words
        var candidates = Set(StageKit.verbMeaning.keys).union(Self.houseStyleFallback).union(everyWrittenVerb())
        for k in [TimelineRow.Kind.person, .animal, .vehicle, .still, .flier, .voice, .notDrawn] {
            candidates.formUnion(ReelDraft.addVerbs(k))
        }
        candidates.formUnion(["look-out", "lean-out", "appear", "run", "swims", "drives", "flying", "tread", "water",
                              "treadwater", "tread water", "coasts", "sinks", "climbs", "says", "thinks", "hover", "jump",
                              "wade", "plunge", "dive", "ride", "sled", "hold", "holds", "keep"])
        let words = candidates.sorted()
        let refused = notAsWritten(words)
        let accepted = Set(words).subtracting(refused)
        XCTAssertEqual(accepted, Set(words.filter { StageKit.houseMove($0) != nil }),
                       "the check accepts as written exactly the listed words")
        XCTAssertTrue(Set(StageKit.allMoves.map(\.move)).isSubset(of: accepted))
        XCTAssertGreaterThan(words.count, 80, "a real spread of words was tried")
    }

    func testTheCheckersOwnListsComeFromTheOneListUnchanged() {
        // the order of knownVerbs matters: the typo match takes the first nearest
        XCTAssertEqual(StageKit.knownVerbs, ["walk", "enter", "sit", "eat", "stand", "use", "take", "give", "fight", "build", "wag"])
        XCTAssertEqual(HouseReel.vehicleVerbs, ["drive", "stop", "park"])
        XCTAssertEqual(HouseReel.riderVerbs, ["board", "alight"])
        XCTAssertEqual(ReelDraft.textVerbs, ["say", "think"])
        XCTAssertEqual(StageKit.moveWords(.swim), ["swim", "bathe", "tread-water"])
        for (w, yes) in [("climb", HouseReel.isClimb), ("fly", HouseReel.isFly), ("coast", HouseCoast.isCoast), ("sink", HouseWater.isSink)] {
            XCTAssertTrue(yes(w)); XCTAssertTrue(yes(" " + w.uppercased())); XCTAssertFalse(yes(w + "s"))
        }
        XCTAssertTrue(HouseWater.isSwim("Tread-Water")); XCTAssertFalse(HouseWater.isSwim("tread water"))
        // staging/1 and plain staging/2 reels still read only the 0.1.0 verbs as written
        XCTAssertNotEqual(StagePlay.resolveVerb("swim").1, "as written")
        XCTAssertNotEqual(StagePlay.resolveVerb("say").1, "as written")
        XCTAssertEqual(StagePlay.resolveVerb("wag").1, "as written")
    }

    func testTheReelMakersMenusOfferOnlyListedMovesForTheirKind() {
        for k in [TimelineRow.Kind.person, .animal, .vehicle, .still, .flier, .voice, .notDrawn] {
            let kind = k == .notDrawn ? "person" : k.rawValue
            for v in ReelDraft.addVerbs(k) {
                XCTAssertTrue(StageKit.houseMove(v)?.kinds.contains(kind) ?? false, "\(v) is listed for \(kind)")
            }
        }
    }

    // MARK: HouseStyle's fallback

    func testHouseStylesFallbackWordsAreListedButTheSixThatAreNotMoves() {
        let listed = Set(StageKit.allMoves.map(\.move))
        let missing = Self.houseStyleFallback.filter { !listed.contains($0) }
        // leave, window, carry and put are FORMAT-2 §4 verbs Staged doesn't play yet: the check walks them, or reads
        // them as typos, and says so. pan is a camera move in a scene's shots (§14.2), and land a fly's field (§15.2),
        // not a verb. So none is a move a reel's action can name today.
        XCTAssertEqual(missing, ["leave", "window", "carry", "put", "pan", "land"])
        XCTAssertEqual(notAsWritten(missing), Set(missing), "the check doesn't read them as written")
    }

    // MARK: StageRender --moves

    func stageRender(_ args: [String]) throws -> (status: Int32, out: String, err: String) {
        // the test bundle sits beside the package's products
        let dir = Bundle(for: Self.self).bundleURL.deletingLastPathComponent()
        let bin = dir.appendingPathComponent("StageRender")
        guard FileManager.default.isExecutableFile(atPath: bin.path) else {
            throw XCTSkip("StageRender isn't built beside the tests (\(dir.lastPathComponent)); the gate builds it")
        }
        let p = Process()
        p.executableURL = bin
        p.arguments = args
        let o = Pipe(), e = Pipe()
        p.standardOutput = o; p.standardError = e
        try p.run()
        let od = o.fileHandleForReading.readDataToEndOfFile(), ed = e.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: od, as: UTF8.self), String(decoding: ed, as: UTF8.self))
    }

    func testStageRenderMovesPrintsTheListAndNothingElse() throws {
        let r = try stageRender(["--moves"])
        XCTAssertEqual(r.status, 0)
        XCTAssertEqual(r.out, StageKit.movesJSON())
        XCTAssertEqual(r.err, "")
        let bad = try stageRender(["--moves", "extra"])
        XCTAssertEqual(bad.status, 2)
        XCTAssertEqual(bad.out, "")
        XCTAssertTrue(bad.err.contains("usage: StageRender --moves"), bad.err)
        let none = try stageRender([])
        XCTAssertEqual(none.status, 2)
        XCTAssertTrue(none.err.contains("StageRender --moves"), "the usage line lists --moves")
    }
}
