import XCTest
@testable import StageCore

/// The reading-speed note (RM7, D-0076): a say, a think, a caption or a card given its own `seconds` faster than 20
/// characters a second, counted by the balloons it splits into, is a note in `--check` and the reel maker's list: never
/// a problem, and no timing changes. Words timed by the reading formula never go past 14 a second, so they are never
/// noted, and no bundled reel or pack is.
final class ReadingSpeedNoteTests: XCTestCase {
    var savedCatalogues: [URL] = []
    override func setUp() {
        savedCatalogues = HouseReel.catalogues
        HouseReel.catalogues = HouseReel.macCatalogues(resources: ReelMakerTests.house, store: nil)
    }
    override func tearDown() { HouseReel.catalogues = savedCatalogues }

    static func isReadingNote(_ n: String) -> Bool { n.contains(" a second most people can read") }

    // MARK: the rule

    func testTheNoteNamesTheCharactersTheSecondsTheRateAndWhatWouldDo() {
        let words = String(repeating: "a", count: 140)
        XCTAssertEqual(HouseText.readingNote("scene x actor kai action 1", balloons: [.init(text: words, from: 0, to: 2)]),
                       "note: scene x actor kai action 1: 140 characters in 2 seconds, 70 a second, faster than the 20 a second most people can read; 7 seconds would do")
        // exactly 20 a second is fine; just over it is noted
        XCTAssertNil(HouseText.readingNote("l", balloons: [.init(text: String(repeating: "a", count: 40), from: 0, to: 2)]))
        XCTAssertNotNil(HouseText.readingNote("l", balloons: [.init(text: String(repeating: "a", count: 41), from: 0, to: 2)]))
        // white space around the words isn't counted
        XCTAssertNil(HouseText.readingNote("l", balloons: [.init(text: "  " + String(repeating: "a", count: 40) + "  ", from: 0, to: 2)]))
        // a text that would need more than it may have is told to shorten its words
        XCTAssertEqual(HouseText.readingNote("card", balloons: [.init(text: String(repeating: "a", count: 1500), from: 0, to: 0.5)], most: 60),
                       "note: card: 1500 characters in 0.5 seconds, 3000 a second, faster than the 20 a second most people can read; even 60 seconds, the most it may have, is too fast: shorten the words")
        // no time at all: noted, with no rate
        XCTAssertEqual(HouseText.readingNote("l", balloons: [.init(text: "Hello", from: 0, to: 0)]),
                       "note: l: 5 characters in 0 seconds, faster than the 20 a second most people can read")
    }

    func testASplitTextIsCountedBalloonByBalloonAndTheFastestNamed() {
        // two sentences of 120 and 30 characters over 6 seconds: the seconds are shared by reading time
        let long = String(repeating: "word ", count: 23) + "word."          // 120 characters
        let short = String(repeating: "x", count: 29) + "."                   // 30
        let ps = HouseText.pieces(long + " " + short, seconds: 6)
        XCTAssertEqual(ps.count, 2)
        let rates = ps.map { Double($0.text.count) / ($0.to - $0.from) }
        XCTAssertGreaterThan(rates[0], 20)
        let note = try? XCTUnwrap(HouseText.readingNote("l", balloons: ps))
        XCTAssertTrue(note?.hasPrefix("note: l: balloon 1 of 2 has 120 characters in ") ?? false, note ?? "")
        XCTAssertTrue(note?.hasSuffix(" seconds for the whole text would do") ?? false, note ?? "")
        // the seconds it names bring the fastest balloon to 20 or under
        let need = Double(note!.components(separatedBy: "; ").last!.split(separator: " ").first!)!
        let fixed = HouseText.pieces(long + " " + short, seconds: need)
        XCTAssertNil(HouseText.readingNote("l", balloons: fixed))
        XCTAssertLessThanOrEqual(fixed.map { Double($0.text.count) / ($0.to - $0.from) }.max()!, 20)
    }

    func testTheReadingFormulaNeverGoesPastTwenty() {
        for n in [1, 10, 14, 50, 100, 139, 140, 141, 300, 2000] {
            let ps = HouseText.pieces(String(repeating: "a", count: n))
            XCTAssertNil(HouseText.readingNote("l", balloons: ps), "\(n) characters at their reading time")
        }
    }

    // MARK: in the check

    func reel(actions: String = "", captions: String = "", card: String = "", opening: String = "") -> Data {
        Data("""
        {
          "format": "staging/2",
          "title": "Words",
          \(opening)
          "places": { "room": { "frame": "open" } },
          "scenes": [
            {
              "id": "talk",
              "place": "room",
              \(card)
              "actors": { "kit": { "use": "stock/cast/kit-the-child" } },
              "start": { "kit": [900, 1400] },
              "actions": [
                { "actor": "kit", "verb": "stand", "seconds": 20 }\(actions)
              ]\(captions)
            }
          ]
        }
        """.utf8)
    }
    func check(_ d: Data) -> StageReference.Check { HouseReel.check(data: d, reelDir: FileManager.default.temporaryDirectory) }

    func testAFastSayThinkCaptionAndCardAreNotesNotProblems() {
        let line = String(repeating: "a", count: 100), short = String(repeating: "b", count: 60)
        let c = check(reel(
            actions: """
            ,
                { "actor": "kit", "verb": "say", "text": "\(line)", "seconds": 2 },
                { "actor": "kit", "verb": "think", "text": "\(line)", "seconds": 4 }
            """,
            captions: #", "captions": [ { "text": "\#(line)", "at": 1, "seconds": 3 } ]"#,
            card: #""card": { "title": "A Very Long Title", "lines": ["\#(short)"], "seconds": 2 },"#,
            opening: #""opening": { "title": "Words", "lines": ["\#(short)"], "seconds": 1 },"#))
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.notes.filter(Self.isReadingNote).sorted(), [
            "note: opening: 66 characters in 1 seconds, 66 a second, faster than the 20 a second most people can read; 3.3 seconds would do",
            "note: scene talk actor kit action 2: 100 characters in 2 seconds, 50 a second, faster than the 20 a second most people can read; 5 seconds would do",
            "note: scene talk actor kit action 3: 100 characters in 4 seconds, 25 a second, faster than the 20 a second most people can read; 5 seconds would do",
            "note: scene talk caption 1: 100 characters in 3 seconds, 33.3 a second, faster than the 20 a second most people can read; 5 seconds would do",
            "note: scene talk: card: 78 characters in 2 seconds, 39 a second, faster than the 20 a second most people can read; 3.9 seconds would do",
        ].sorted())
    }

    func testWordsAtTheirReadingTimeOrGivenEnoughTimeAreNotNoted() {
        let line = String(repeating: "a", count: 100)
        let c = check(reel(
            actions: """
            ,
                { "actor": "kit", "verb": "say", "text": "\(line)" },
                { "actor": "kit", "verb": "say", "text": "\(line)", "seconds": 5 },
                { "actor": "kit", "verb": "stand", "say": "\(line)", "seconds": 1 }
            """,
            captions: #", "captions": [ { "text": "\#(line)", "at": 1 }, { "text": "Hi", "at": 2, "seconds": 0.5 }, { "text": "\#(line)", "at": 500, "seconds": 1 } ]"#,
            card: #""card": { "title": "A Title" },"#))
        XCTAssertEqual(c.problems.count, 1, "the caption past the scene's end is left out, with a problem and no note")
        XCTAssertEqual(c.notes.filter(Self.isReadingNote), [], "a say on another verb shows for its reading time, not the action's seconds")
    }

    func testTheNoteChangesNoTiming() throws {
        let line = String(repeating: "a", count: 100)
        let data = reel(actions: #", { "actor": "kit", "verb": "say", "text": "\#(line)", "seconds": 2 }"#)
        let r = try HouseReel(data: data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertTrue(r.notes.contains(where: Self.isReadingNote))
        XCTAssertEqual(r.ownLength(scene: 0), 22, accuracy: 1e-9, "the say keeps its 2 seconds")
    }

    // MARK: no bundled reel

    func testNoBundledReelOrPackIsNoted() throws {
        let fm = FileManager.default
        var reels = try fm.contentsOfDirectory(at: StarterSetTests.productions, includingPropertiesForKeys: nil).filter { $0.pathExtension == "reel" }
        let packs = StarterSetTests.resources.appendingPathComponent("Packs")
        for p in try fm.contentsOfDirectory(at: packs, includingPropertiesForKeys: nil) where p.pathExtension == "stagedreel" {
            let all = fm.enumerator(at: p, includingPropertiesForKeys: nil)?.allObjects as? [URL] ?? []
            reels += all.filter { $0.pathExtension == "reel" }
        }
        XCTAssertGreaterThanOrEqual(reels.count, 18, "the ten house productions and the two bundled packs' lengths")
        for u in reels {
            let c = HouseReel.check(u.path)
            XCTAssertEqual(c.problems, [], u.lastPathComponent)
            XCTAssertEqual(c.notes.filter(Self.isReadingNote), [], u.lastPathComponent)
        }
    }
}
