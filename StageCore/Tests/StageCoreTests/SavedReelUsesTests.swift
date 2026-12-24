import XCTest
@testable import StageCore

/// What saved reels use (RM5b, D-0070): the ids passed to `PackStore.remove` so a stock drawing a saved reel needs stays.
final class SavedReelUsesTests: XCTestCase {
    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func folder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("savedreeluses-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    func reel(_ ids: [String], padding: Int = 0) -> Data {
        let pieces = ids.map { "{\"use\":\"\($0)\"}" }.joined(separator: ",")
        let pad = padding > 0 ? ",\"note\":\"\(String(repeating: "x", count: padding))\"" : ""
        return Data("{\"format\":\"staging/2\",\"scenes\":[{\"pieces\":[\(pieces)]}]\(pad)}".utf8)
    }

    func write(_ data: Data, _ name: String, in dir: URL) throws -> URL {
        let u = dir.appendingPathComponent(name)
        try FileManager.default.createDirectory(at: u.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: u)
        return u
    }

    func testFilesAndDraftsAreUnioned() throws {
        let d = try folder()
        let a = try write(reel(["stock/a", "stock/b"]), "a.reel", in: d)
        let b = try write(reel(["stock/c"]), "b.reel", in: d)
        let got = SavedReelUses.collect(files: [a, b, a], drafts: [reel(["stock/d"])], excluding: [])
        XCTAssertEqual(got, ["stock/a", "stock/b", "stock/c", "stock/d"])
    }

    func testSkipsMissingOversizedNonJSONFoldersAndExcludedAndFollowsLinks() throws {
        let d = try folder()
        let packs = d.appendingPathComponent("Packs", isDirectory: true)
        let inside = try write(reel(["stock/inside"]), "Packs/x/reels/r.reel", in: d)
        let missing = d.appendingPathComponent("missing.reel")
        let big = try write(reel(["stock/big"], padding: ReelPack.Limits.standard.maxReelBytes), "big.reel", in: d)
        let junk = try write(Data("not json at all".utf8), "junk.reel", in: d)
        let array = try write(Data("[1,2]".utf8), "array.reel", in: d)
        let dir = d.appendingPathComponent("folder.reel", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let ok = try write(reel(["stock/ok"]), "ok.reel", in: d)
        let link = d.appendingPathComponent("link.reel")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: try write(reel(["stock/linked"]), "t/target.reel", in: d))
        let intoPacks = d.appendingPathComponent("into-packs.reel")
        try FileManager.default.createSymbolicLink(at: intoPacks, withDestinationURL: inside)
        let sibling = try write(reel(["stock/sibling"]), "Packs2/s.reel", in: d)
        XCTAssertGreaterThan(try Data(contentsOf: big).count, ReelPack.Limits.standard.maxReelBytes)
        let got = SavedReelUses.collect(files: [inside, missing, big, junk, array, dir, ok, link, intoPacks, sibling],
                                        drafts: [Data("junk".utf8)], excluding: [packs])
        XCTAssertEqual(got, ["stock/ok", "stock/linked", "stock/sibling"],
                       "a link is read where it points, unless that is inside an excluded folder; Packs2 is not Packs")
    }

    func testRemoveKeepsWhatAFileAndADraftUse() throws {
        let d = try folder()
        let file = try write(reel([ReelPackTests.saloonCar]), "mine.reel", in: d)
        let draft = reel([ReelPackTests.television])

        func fresh() throws -> PackStore {
            let s = try PackStore(root: folder().appendingPathComponent("Staged"), bundled: [])
            try s.install(ReelPackTests.plan9)
            return s
        }
        let excluded = [d.appendingPathComponent("Packs")]

        var s = try fresh()
        var r = try s.remove("plan-9", savedReelUses: SavedReelUses.collect(files: [file], drafts: [], excluding: excluded))
        XCTAssertEqual(r.kept, [ReelPackTests.saloonCar])
        XCTAssertEqual(r.dropped, [ReelPackTests.television])

        s = try fresh()
        r = try s.remove("plan-9", savedReelUses: SavedReelUses.collect(files: [file], drafts: [draft], excluding: excluded))
        XCTAssertEqual(r.kept, [ReelPackTests.television, ReelPackTests.saloonCar])
        XCTAssertEqual(r.dropped, [])

        // a reel inside the excluded folder counts for nothing
        s = try fresh()
        let insideDir = d.appendingPathComponent("Packs", isDirectory: true)
        let inside = try write(reel([ReelPackTests.television]), "Packs/p/reels/r.reel", in: d)
        r = try s.remove("plan-9", savedReelUses: SavedReelUses.collect(files: [inside], drafts: [], excluding: [insideDir]))
        XCTAssertEqual(r.kept, [])
        XCTAssertEqual(r.dropped, [ReelPackTests.television, ReelPackTests.saloonCar])
    }
}
