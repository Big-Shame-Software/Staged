import XCTest
@testable import StageCore

// RT1: the Debug reading test's lines, picture and file.
final class ReadingTestTests: XCTestCase {
    static let packs: [URL] = {
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Resources/Packs")
        return ["Plan 9 from Outer Space", "Street Scene"].map { root.appendingPathComponent("\($0).stagedreel") }
    }()

    func testFortyLinesFromEveryBandAndPack() {
        let lines = ReadingTest.lines(packs: Self.packs, seed: 7)
        XCTAssertEqual(lines.count, 40)
        XCTAssertEqual(Set(lines.map(\.text)).count, 40, "no text twice")
        for b in ReadingTest.bands { XCTAssertEqual(lines.filter { b.contains($0.characters) }.count, 5, "band \(b)") }
        XCTAssertEqual(Set(lines.map(\.pack)), ["Plan 9 from Outer Space", "Street Scene"])
        let captions = lines.filter { $0.kind == "caption" || $0.kind == "sound" }
        XCTAssertGreaterThanOrEqual(captions.count, 4, "one caption in each band the packs have captions for (Street Scene's, since Ethan Frome left the bundle in P5)")
        XCTAssertTrue(captions.allSatisfy { $0.pack != "Plan 9 from Outer Space" }, "Plan 9 has no captions")
        XCTAssertTrue(lines.allSatisfy { $0.characters <= 140 || $0.kind != "balloon" }, "a balloon is one piece of at most 140")
        for l in lines { XCTAssertEqual(l.formulaSeconds, HouseText.readingSeconds(l.text), accuracy: 1e-12) }
    }

    func testTheSeedGivesTheSameTestAndAnotherSeedAnother() {
        let a = ReadingTest.lines(packs: Self.packs, seed: 42), b = ReadingTest.lines(packs: Self.packs, seed: 42)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a.map(\.text), ReadingTest.lines(packs: Self.packs, seed: 43).map(\.text))
        // the order is shuffled, not by length
        XCTAssertNotEqual(a.map(\.characters), a.map(\.characters).sorted())
    }

    func testPickWithFewCandidatesTakesWhatThereIs() {
        let few = ["Hi.", "A somewhat longer line of words, more than forty characters long."].map { ReadingTest.line($0, pack: "x", kind: "balloon") }
        XCTAssertEqual(ReadingTest.pick(few, count: 40, seed: 1).count, 2)
        XCTAssertEqual(ReadingTest.pick([], count: 40, seed: 1), [])
    }

    func testCandidatesSplitLongTextAsThePlayerDoes() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rt1-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let long = String(repeating: "This is a sentence of words. ", count: 10)
        let reel: [String: Any] = ["scenes": [["actions": [["actor": "a", "verb": "say", "text": long],
                                                           ["actor": "a", "verb": "walk", "text": "not words"],
                                                           ["actor": "a", "verb": "think", "text": "..."]],
                                               "captions": [["text": String(repeating: "c", count: 260)], ["text": "a bell rings", "sound": true]]]]]
        let url = dir.appendingPathComponent("r.reel")
        try JSONSerialization.data(withJSONObject: reel).write(to: url)
        let c = ReadingTest.candidates(reel: url, pack: "p")
        XCTAssertEqual(c.filter { $0.kind == "balloon" }.map(\.text), HouseText.split(long))
        XCTAssertEqual(c.filter { $0.kind == "caption" }.map(\.characters), [200])
        XCTAssertEqual(c.filter { $0.kind == "sound" }.map(\.text), ["a bell rings"])
        XCTAssertFalse(c.contains { $0.text == "..." }, "a line with no letters is left out")
    }

    func testThePictureIsSixteenByNine() throws {
        for kind in ["balloon", "caption", "sound"] {
            let img = try XCTUnwrap(ReadingTest.image(ReadingTest.line("Is the kettle on?", pack: "", kind: kind), width: 640))
            XCTAssertEqual(img.width, 640); XCTAssertEqual(img.height, 360)
        }
    }

    func testTheFileRoundTripsWithAUTCName() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("rt1-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let start = ReadingTest.stamp(Date(timeIntervalSince1970: 1_798_000_000))
        XCTAssertEqual(start, "2026-12-23T04:26:40Z")
        let l = ReadingTest.line("Hello there.", pack: "p", kind: "balloon")
        let r = ReadingTest.Result(started: start, finished: start, seed: 9, complete: false, lines: [.init(line: l, seconds: 1.25)])
        let url = try ReadingTest.write(r, to: dir)
        XCTAssertEqual(url.lastPathComponent, "reading-test-20261223T042640Z.json")
        XCTAssertEqual(try JSONDecoder().decode(ReadingTest.Result.self, from: Data(contentsOf: url)), r)
        XCTAssertEqual(r.format, "staged-reading-test/1")
    }
}
