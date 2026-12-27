import XCTest
@testable import StageCore

/// Choosing a length (G2): each reel's lengths in pack order with the first as the default, running times in plain
/// words, the "Shows the ending" note only on lengths marked `spoilers: true` and never on a trailer, one-length reels
/// with no choice, and the remembered choice. P2's fixtures are in Tests/packs/. The real four-length Plan 9 is the
/// copy bundled in Resources/Packs/ (D-0067: tests read bundled copies, never HouseStyle's live files); it is copied
/// into a temporary store and never changed. HouseStyle's live pack, when it is beside this repository, is only
/// compared with the bundled copy, and a difference skips rather than fails.
final class ReelLengthsTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let packs = repo.appendingPathComponent("Tests/packs")
    static let plan9 = packs.appendingPathComponent("plan-9.stagedreel")
    static let houseStock = packs.appendingPathComponent("house-stock.stagedreel")
    static let productions = repo.appendingPathComponent("Tests/house/productions")

    /// Plan 9 as Staged bundles it (St-L: HouseStyle's pack version 13, copied byte for byte).
    static let bundledPlan9 = repo.appendingPathComponent("Resources/Packs/Plan 9 from Outer Space.stagedreel")

    /// HouseStyle's live Plan 9 pack, looked for in a `HouseStyle/export/packs/` beside this repository or any folder
    /// above it (a worktree sits deeper than the main checkout). Nil when it isn't there. Only compared, never checked.
    static let livePlan9: URL? = {
        var dir = repo
        for _ in 0..<6 {
            dir = dir.deletingLastPathComponent()
            let u = dir.appendingPathComponent("HouseStyle/export/packs/Plan 9 from Outer Space.stagedreel")
            if FileManager.default.fileExists(atPath: u.appendingPathComponent("pack.json").path) { return u }
        }
        return nil
    }()

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func tempFolder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("lengths-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    /// A temporary store with the given packs installed; returns its root.
    func storeRoot(_ packs: [URL]) throws -> URL {
        let root = try tempFolder().appendingPathComponent("Staged", isDirectory: true)
        let s = try PackStore(root: root)
        for p in packs { try s.install(p) }
        return root
    }

    func item(_ id: String, _ lengths: [(String, Double?, Bool)]) -> ShelfItem {
        let choices = lengths.map { ShelfLength(length: $0.0, word: ReelShelf.lengthWord($0.0),
                                                reel: URL(fileURLWithPath: "/tmp/\($0.0).reel"), seconds: $0.1, spoilers: $0.2) }
        return ShelfItem(id: id, kind: .added, title: id, lengths: choices.map(\.word), reel: choices[0].reel, cover: nil,
                         packID: id, packFolder: nil, version: 1, outside: false, choices: choices)
    }

    // MARK: order and default

    func testTwoLengthPackOffersBothInPackOrderWithTheTrailerFirst() throws {
        let items = ReelShelf.added(storeRoot: try storeRoot([Self.plan9]))
        let plan9 = try XCTUnwrap(items.first)
        XCTAssertTrue(plan9.offersChoice)
        XCTAssertEqual(plan9.choices.map(\.length), ["trailer", "summary"])
        XCTAssertEqual(plan9.choices.map(\.word), ["Trailer", "Summary"])
        XCTAssertEqual(plan9.choices.map(\.time), ["6 s", "12 s"])
        XCTAssertEqual(ReelShelf.defaultChoice(plan9, remembered: nil)?.length, "trailer")
        // the first length is the reel G1 played, and every length's reel is in the installed pack
        XCTAssertEqual(plan9.choices.first?.reel, plan9.reel)
        let folder = try XCTUnwrap(plan9.packFolder).standardizedFileURL.path + "/"
        for c in plan9.choices {
            XCTAssertTrue(c.reel.path.hasPrefix(folder), c.reel.path)
            XCTAssertTrue(c.reel.path.hasSuffix("reels/\(c.length).reel"))
            XCTAssertTrue(FileManager.default.fileExists(atPath: c.reel.path))
        }
    }

    func testOneLengthReelsSkipTheChoice() throws {
        let stock = try XCTUnwrap(ReelShelf.added(storeRoot: try storeRoot([Self.houseStock])).first)
        XCTAssertEqual(stock.choices.count, 1)
        XCTAssertFalse(stock.offersChoice)
        let bundled = ReelShelf.bundled([Self.productions.appendingPathComponent("plan-9.reel")])
        XCTAssertEqual(bundled.count, 1)
        XCTAssertFalse(bundled[0].offersChoice)
        XCTAssertEqual(bundled[0].choices.map(\.word), ["Full"])
        XCTAssertEqual(bundled[0].choices[0].reel, bundled[0].reel)
        XCTAssertNil(bundled[0].choices[0].time, "a bundled reel has no running time to show")
        XCTAssertNil(bundled[0].choices[0].endingNote)
    }

    // MARK: spoiler notes

    func testEndingNoteOnlyOnLengthsMarkedSpoilers() throws {
        let plan9 = try XCTUnwrap(ReelShelf.added(storeRoot: try storeRoot([Self.plan9])).first)
        XCTAssertEqual(plan9.choices.map(\.endingNote), [nil, "Shows the ending"])
        let made = item("x", [("trailer", 60, false), ("summary", 300, false), ("abridged", 400, true), ("full", 800, true)])
        XCTAssertEqual(made.choices.map(\.endingNote), [nil, nil, "Shows the ending", "Shows the ending"])
        XCTAssertEqual(ReelShelf.endingNote, "Shows the ending")
    }

    /// A trailer is never shown as showing the ending: P2 refuses such a pack, and a store edited by hand to mark its
    /// trailer `spoilers: true` keeps that pack off the shelf altogether.
    func testATrailerMarkedSpoilersNeverReachesTheShelf() throws {
        let root = try storeRoot([Self.plan9, Self.houseStock])
        let json = root.appendingPathComponent("Packs/plan-9/pack.json")
        let text = try String(contentsOf: json, encoding: .utf8)
        let edited = text.replacingOccurrences(of: "\"spoilers\": false", with: "\"spoilers\": true")
        XCTAssertNotEqual(text, edited)
        try edited.write(to: json, atomically: true, encoding: .utf8)
        let items = ReelShelf.added(storeRoot: root)
        XCTAssertEqual(items.map(\.id), ["pack:house-stock"])
    }

    func testALengthWhoseReelLeavesThePackIsNotListed() throws {
        let root = try storeRoot([Self.plan9])
        let json = root.appendingPathComponent("Packs/plan-9/pack.json")
        let text = try String(contentsOf: json, encoding: .utf8)
        try text.replacingOccurrences(of: "\"reels/summary.reel\"", with: "\"../../summary.reel\"")
            .write(to: json, atomically: true, encoding: .utf8)
        XCTAssertEqual(ReelShelf.added(storeRoot: root).count, 0)
    }

    // MARK: running time

    func testRunningTimeInPlainWords() {
        let cases: [(Double, String)] = [
            (0, "0 s"), (0.4, "0 s"), (-5, "0 s"), (.nan, "0 s"), (.infinity, "0 s"),
            (6, "6 s"), (23, "23 s"), (59.6, "1 min"), (60, "1 min"), (95, "1 min 35 s"),
            (334, "5 min 34 s"), (460, "7 min 40 s"), (783, "13 min 3 s"),
            (3600, "1 h"), (3723, "1 h 2 min 3 s"), (3605, "1 h 5 s"),
        ]
        for (s, want) in cases { XCTAssertEqual(ReelShelf.runningTime(s), want, "\(s)") }
    }

    // MARK: remembering

    func testRememberedChoiceStartsTheNextChoice() {
        let four = item("pack:p", [("trailer", 23, false), ("summary", 334, true), ("abridged", 460, true), ("full", 783, true)])
        var memory = LengthMemory()
        // never opened: nothing remembered, so the trailer is the default
        XCTAssertNil(memory.last(for: four))
        XCTAssertEqual(ReelShelf.defaultChoice(four, remembered: memory.last(for: four))?.length, "trailer")
        memory.remember("summary", for: four)
        XCTAssertEqual(memory.last(for: four), "summary")
        XCTAssertEqual(ReelShelf.defaultChoice(four, remembered: memory.last(for: four))?.length, "summary")
        // the order offered never changes
        XCTAssertEqual(four.choices.map(\.length), ["trailer", "summary", "abridged", "full"])
        // another reel is not affected
        let other = item("pack:q", [("trailer", 30, false), ("full", 300, true)])
        XCTAssertNil(memory.last(for: other))
        XCTAssertEqual(ReelShelf.defaultChoice(other, remembered: memory.last(for: other))?.length, "trailer")
        // a length the reel doesn't have is ignored, and so is a reel with no choice
        memory.remember("abridged", for: other)
        XCTAssertNil(memory.last(for: other))
        let one = item("pack:r", [("full", 100, true)])
        memory.remember("full", for: one)
        XCTAssertNil(memory.chosen["pack:r"])
        // a remembered length the reel no longer has falls back to the first
        let shrunk = item("pack:p", [("trailer", 23, false), ("full", 783, true)])
        XCTAssertNil(memory.last(for: shrunk))
        XCTAssertEqual(ReelShelf.defaultChoice(shrunk, remembered: memory.chosen["pack:p"])?.length, "trailer")
        // removing a reel forgets it
        memory.forget("pack:p")
        XCTAssertNil(memory.last(for: four))
        XCTAssertEqual(memory, LengthMemory())
    }

    func testPlayKeysKeepTheFirstLengthAsG1SavedIt() {
        let four = item("pack:p", [("trailer", 23, false), ("summary", 334, true), ("abridged", 460, true), ("full", 783, true)])
        let keys = four.choices.map { ReelShelf.playKey(four, $0) }
        XCTAssertEqual(keys, ["pack:p", "pack:p#summary", "pack:p#abridged", "pack:p#full"])
        for (k, c) in zip(keys, four.choices) {
            let hit = ReelShelf.find(key: k, in: [four])
            XCTAssertEqual(hit?.item.id, "pack:p")
            XCTAssertEqual(hit?.length, c)
        }
        XCTAssertNil(ReelShelf.find(key: "pack:p#extended", in: [four]))
        XCTAssertNil(ReelShelf.find(key: "pack:gone", in: [four]))
    }

    // MARK: the real Plan 9 pack, as bundled (read only)

    func testRealPlan9OffersAllFourLengths() throws {
        let source = Self.bundledPlan9
        let before = try listing(source)
        // a copy in a temporary folder, installed into a temporary store: the bundled pack is only read
        let copy = try tempFolder().appendingPathComponent("Plan 9 from Outer Space.stagedreel")
        try FileManager.default.copyItem(at: source, to: copy)
        XCTAssertEqual(ReelPack.check(copy).problems, [])
        let plan9 = try XCTUnwrap(ReelShelf.added(storeRoot: try storeRoot([copy])).first)
        XCTAssertEqual(plan9.title, "Plan 9 from Outer Space")
        XCTAssertEqual(plan9.version, 13)
        XCTAssertEqual(plan9.choices.map(\.word), ["Trailer", "Summary", "Abridged", "Full"])
        XCTAssertEqual(plan9.choices.map(\.time), ["2 min 26 s", "10 min 7 s", "40 min 51 s", "1 h 7 min 30 s"])
        XCTAssertEqual(plan9.choices.map(\.endingNote), [nil, "Shows the ending", "Shows the ending", "Shows the ending"])
        XCTAssertEqual(ReelShelf.defaultChoice(plan9, remembered: nil)?.length, "trailer")
        // the summary is its own reel and opens as one (9 scenes in version 13's cut: Criswell's introduction opens it)
        let summary = plan9.choices[1].reel
        XCTAssertTrue(summary.path.hasSuffix("Packs/plan-9/reels/summary.reel"))
        XCTAssertNoThrow(try HouseReel(path: summary.path))
        let top = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(contentsOf: summary)) as? [String: Any])
        XCTAssertEqual((top["scenes"] as? [Any])?.count, 9)
        XCTAssertEqual(try listing(source), before, "the bundled pack must not change")
    }

    /// HouseStyle's live pack against the bundled copy: equal, or a skip naming both versions (a new HouseStyle pack
    /// waits for a re-copy; it never fails Staged's gate).
    func testHouseStylesLivePlan9MatchesTheBundledCopy() throws {
        guard let live = Self.livePlan9 else { throw XCTSkip("HouseStyle's Plan 9 pack is not beside this repository") }
        // file names and SHA-256s only: the live pack is read, never checked or changed
        if try listing(live) != listing(Self.bundledPlan9) {
            let version = { (u: URL) in ReelPack.check(u).info.map { "version \($0.version)" } ?? "an unreadable version" }
            throw XCTSkip("HouseStyle's live Plan 9 pack (\(version(live))) differs from the bundled copy "
                          + "(\(version(Self.bundledPlan9))); re-copy it to bring Staged up to date")
        }
    }

    func listing(_ root: URL) throws -> [String] {
        var out: [String] = []
        let en = try XCTUnwrap(FileManager.default.enumerator(atPath: root.path))
        for case let rel as String in en { out.append("\(rel) \(ReelPack.sha256(of: root.path + "/" + rel) ?? "-")") }
        return out.sorted()
    }
}
