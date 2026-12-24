import XCTest
import CryptoKit
@testable import StageCore

/// The shelf's data source (G1): the added packs under a store, the bundled reels, the origins file, the reads that
/// must leave the store untouched, and the first scene drawn without StageRunner. The fixtures are in the repository's
/// Tests/packs/ and Tests/house/; the stores and changed copies are made under the temporary folder.
final class ReelShelfTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let packs = repo.appendingPathComponent("Tests/packs")
    static let plan9 = packs.appendingPathComponent("plan-9.stagedreel")
    static let houseStock = packs.appendingPathComponent("house-stock.stagedreel")
    static let stockClash = packs.appendingPathComponent("broken/stock-clash.stagedreel")
    static let resources = repo.appendingPathComponent("Resources")
    static let productions = repo.appendingPathComponent("Tests/house/productions")

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func tempFolder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("shelf-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    /// A store (`Staged/` in a temporary folder) with the given packs installed through PackStore.
    func store(_ packs: [URL] = []) throws -> PackStore {
        let s = try PackStore(root: tempFolder().appendingPathComponent("Staged", isDirectory: true))
        for p in packs { try s.install(p) }
        return s
    }

    /// Every path under a folder with its SHA-256 (folders and links marked), for "nothing changed" comparisons.
    func listing(_ root: URL) -> [String] {
        var out: [String] = []
        guard let en = FileManager.default.enumerator(atPath: root.path) else { return out }
        for case let rel as String in en {
            let p = root.path + "/" + rel
            switch ReelPack.kind(of: p) {
            case .file: out.append("\(rel) \(ReelPack.sha256(of: p) ?? "?")")
            case .folder: out.append("\(rel)/")
            default: out.append("\(rel) (link or other)")
            }
        }
        return out.sorted()
    }

    func sha(_ url: URL) throws -> String {
        SHA256.hash(data: try Data(contentsOf: url)).map { String(format: "%02x", $0) }.joined()
    }

    /// A temporary copy of a pack, links kept as links.
    func copyPack(_ src: URL, as name: String = "pack.stagedreel") throws -> URL {
        let dst = try tempFolder().appendingPathComponent(name)
        try FileManager.default.copyItem(at: src, to: dst)
        return dst
    }

    /// MANIFEST.json written again from the files as they are.
    func rewriteManifest(_ pack: URL) throws {
        var files: [String: String] = [:]
        let en = FileManager.default.enumerator(atPath: pack.path)!
        for case let rel as String in en where rel != "MANIFEST.json" {
            if case .file = ReelPack.kind(of: pack.path + "/" + rel) { files[rel] = try sha(pack.appendingPathComponent(rel)) }
        }
        let data = try JSONSerialization.data(withJSONObject: ["format": "reel-pack-manifest/1", "files": files], options: [.sortedKeys])
        try data.write(to: pack.appendingPathComponent("MANIFEST.json"))
    }

    /// A copy of plan-9 with its version raised, its manifest made valid again.
    func plan9Version(_ v: Int) throws -> URL {
        let pack = try copyPack(Self.plan9)
        let url = pack.appendingPathComponent("pack.json")
        var obj = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        obj["version"] = v
        try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]).write(to: url)
        try rewriteManifest(pack)
        return pack
    }

    /// The reel files of the bundled set: the three in Resources/ and the nine house productions (12 in all).
    var bundledReels: [URL] {
        let fm = FileManager.default
        let a = (try? fm.contentsOfDirectory(at: Self.resources, includingPropertiesForKeys: nil)) ?? []
        let b = (try? fm.contentsOfDirectory(at: Self.productions, includingPropertiesForKeys: nil)) ?? []
        return (a + b).filter { $0.pathExtension == "reel" }.sorted { $0.path < $1.path }
    }

    /// The PNG bytes of an image, written to the temporary folder.
    func pngBytes(_ image: CGImage?) throws -> Data {
        let img = try XCTUnwrap(image)
        let path = try tempFolder().appendingPathComponent("frame.png").path
        writePNG(img, to: path)
        return try Data(contentsOf: URL(fileURLWithPath: path))
    }

    func writeOrigins(_ root: URL, _ text: String) throws {
        try text.write(to: root.appendingPathComponent("origins.json"), atomically: true, encoding: .utf8)
    }

    // MARK: empty

    func testNoStoreGivesNoAddedItems() throws {
        XCTAssertEqual(ReelShelf.added(storeRoot: nil), [])
        let notAStore = try tempFolder()
        XCTAssertEqual(ReelShelf.added(storeRoot: notAStore), [])
        let fresh = try store().root
        XCTAssertEqual(ReelShelf.added(storeRoot: fresh), [])
    }

    func testBundledOnlyShelfIsSortedAndNotRemovable() throws {
        XCTAssertEqual(bundledReels.count, 13)
        let shelf = ReelShelf.load(bundledReels: bundledReels, storeRoot: nil)
        XCTAssertEqual(shelf.count, 13)
        XCTAssertTrue(shelf.allSatisfy { $0.kind == .bundled })
        XCTAssertTrue(shelf.allSatisfy { $0.lengths == ["Full"] })
        XCTAssertTrue(shelf.allSatisfy { !$0.removable })
        XCTAssertTrue(shelf.allSatisfy { $0.cover == nil && $0.packID == nil && $0.packFolder == nil && $0.version == nil })
        // the anchor: the thirteen titles in title order (the three Resources reels and the ten house productions)
        XCTAssertEqual(shelf.map(\.title), [
            "Ethan Frome", "Frankenstein", "House stock", "Plan 9 from Outer Space", "Street Scene", "The Cabin on the Cliff", "The House in Turk Street",
            "The Last Roll", "The Snow Queen", "The Town Musicians of Bremen", "The War of the Worlds", "The Window",
            "Treasure Island",
        ])
        XCTAssertEqual(shelf.map(\.id), shelf.map { "bundled:" + $0.reel.lastPathComponent })
    }

    // MARK: added

    func testAddedPacksListedBeforeBundledInTitleOrder() throws {
        let s = try store([Self.plan9, Self.houseStock])
        let shelf = ReelShelf.load(bundledReels: bundledReels, storeRoot: s.root)
        XCTAssertEqual(shelf.count, 15)
        XCTAssertEqual(shelf.prefix(2).map(\.title), ["House stock", "Plan 9 from Outer Space"])
        XCTAssertTrue(shelf.prefix(2).allSatisfy { $0.kind == .added })
        XCTAssertTrue(shelf.dropFirst(2).allSatisfy { $0.kind == .bundled })

        let plan = try XCTUnwrap(shelf.first { $0.packID == "plan-9" })
        XCTAssertEqual(plan.id, "pack:plan-9")
        XCTAssertEqual(plan.lengthsLine, "Trailer · Summary")
        XCTAssertEqual(plan.lengths, ["Trailer", "Summary"])
        XCTAssertTrue(plan.reel.path.hasSuffix("reels/trailer.reel"))
        XCTAssertTrue(FileManager.default.fileExists(atPath: plan.reel.path))
        let cover = try XCTUnwrap(plan.cover)
        XCTAssertEqual(cover.lastPathComponent, "cover.png")
        XCTAssertTrue(FileManager.default.fileExists(atPath: cover.path))
        XCTAssertEqual(plan.version, 1)
        XCTAssertTrue(plan.removable)
        XCTAssertFalse(plan.outside)
        XCTAssertEqual(plan.packFolder, s.root.appendingPathComponent("Packs/plan-9", isDirectory: true))

        let house = try XCTUnwrap(shelf.first { $0.packID == "house-stock" })
        XCTAssertEqual(house.lengths, ["Full"])
    }

    func testPackStoreCatalogueDoesNotAddShelfItems() throws {
        // the stock a pack adds to Catalogue/ is not a reel: only Packs/ is listed
        let s = try store([Self.plan9])
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root).map(\.packID), ["plan-9"])
    }

    // MARK: following the store

    func testInstallRefuseUpdateAndRemoveFollowTheStore() throws {
        let s = try store()
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root), [])

        // install
        guard case .installed = try s.install(Self.plan9) else { return XCTFail("plan-9 was not installed") }
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root).count, 1)

        // the same again: already there, the shelf unchanged
        let before = ReelShelf.added(storeRoot: s.root)
        guard case .alreadyInstalled = try s.install(Self.plan9) else { return XCTFail("plan-9 was installed twice") }
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root), before)

        // a pack the store refuses: the store and the shelf are as they were
        let storeBefore = listing(s.root)
        XCTAssertThrowsError(try s.install(Self.stockClash)) { error in
            guard let refused = error as? PackStore.Refused else { return XCTFail("not a refusal: \(error)") }
            XCTAssertFalse(refused.problems.isEmpty)
        }
        XCTAssertEqual(listing(s.root), storeBefore)
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root), before)

        // an update: version 2 replaces version 1 and the shelf shows it
        let v2 = try plan9Version(2)
        guard case .updated(_, let from) = try s.install(v2) else { return XCTFail("plan-9 v2 was not an update") }
        XCTAssertEqual(from, 1)
        let updated = ReelShelf.added(storeRoot: s.root)
        XCTAssertEqual(updated.count, 1)
        XCTAssertEqual(updated.first?.version, 2)

        // remove: no added items
        try s.remove("plan-9")
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root), [])
    }

    // MARK: no bundled pack is offered from the store

    func testPackReadInPlaceIsNotOnTheShelf() throws {
        let s = try PackStore(root: tempFolder().appendingPathComponent("Staged", isDirectory: true), bundled: [Self.plan9])
        XCTAssertTrue(s.list().contains { $0.id == "plan-9" && $0.readInPlace })
        XCTAssertEqual(ReelShelf.added(storeRoot: s.root), [])
        XCTAssertFalse(ReelShelf.load(bundledReels: bundledReels, storeRoot: s.root).contains { $0.packID == "plan-9" })
    }

    // MARK: origins

    func testOutsideMarksOnlyTheNamedPack() throws {
        let s = try store([Self.plan9, Self.houseStock])
        try writeOrigins(s.root, #"{"format": "staged-origins/1", "outside": {"house-stock": "Someone Else"}}"#)
        let shelf = ReelShelf.added(storeRoot: s.root)
        XCTAssertEqual(shelf.first { $0.packID == "house-stock" }?.outside, true)
        XCTAssertEqual(shelf.first { $0.packID == "plan-9" }?.outside, false)
        XCTAssertEqual(ReelShelf.outsidePacks(storeRoot: s.root), ["house-stock"])
    }

    func testBadOriginsMarkNothing() throws {
        let s = try store([Self.plan9, Self.houseStock])
        let cases = [
            #"{"format": "staged-origins/2", "outside": {"house-stock": "x", "plan-9": "x"}}"#,   // wrong format
            #"{"format": "staged-origins/1", "outside": {"house-stock": "x""#,                   // bad JSON
            #"{"format": "staged-origins/1", "outside": {"House Stock": "x", "Plan 9": "x"}}"#,   // not slugs
            #"["staged-origins/1"]"#,                                                               // not a block
        ]
        for text in cases {
            try writeOrigins(s.root, text)
            XCTAssertEqual(ReelShelf.outsidePacks(storeRoot: s.root), [], text)
            XCTAssertTrue(ReelShelf.added(storeRoot: s.root).allSatisfy { !$0.outside }, text)
        }
        try FileManager.default.removeItem(at: s.root.appendingPathComponent("origins.json"))
        XCTAssertEqual(ReelShelf.outsidePacks(storeRoot: s.root), [])
    }

    // MARK: reads only

    func testReadsChangeNothingInTheStore() throws {
        let s = try store([Self.plan9, Self.houseStock])
        try writeOrigins(s.root, #"{"format": "staged-origins/1", "outside": {"house-stock": "x"}}"#)
        let before = listing(s.root)
        _ = ReelShelf.added(storeRoot: s.root)
        XCTAssertEqual(listing(s.root), before)
        _ = ReelShelf.outsidePacks(storeRoot: s.root)
        XCTAssertEqual(listing(s.root), before)
        _ = ReelShelf.load(bundledReels: bundledReels, storeRoot: s.root)
        XCTAssertEqual(listing(s.root), before)
    }

    // MARK: skips junk

    func testJunkFoldersAreNotListed() throws {
        let s = try store([Self.plan9])
        let packs = s.root.appendingPathComponent("Packs", isDirectory: true)
        // a folder with no pack.json
        try FileManager.default.createDirectory(at: packs.appendingPathComponent("junk"), withIntermediateDirectories: true)
        // a valid pack under a name that is not a slug
        try FileManager.default.copyItem(at: packs.appendingPathComponent("plan-9"), to: packs.appendingPathComponent("Bad Name"))
        // a valid pack whose folder name is not its id
        try FileManager.default.copyItem(at: packs.appendingPathComponent("plan-9"), to: packs.appendingPathComponent("plan-nine"))
        // a link to a valid pack
        try FileManager.default.createSymbolicLink(atPath: packs.appendingPathComponent("linked").path,
                                                   withDestinationPath: packs.appendingPathComponent("plan-9").path)
        // a file
        try Data("x".utf8).write(to: packs.appendingPathComponent("notes"))

        XCTAssertEqual(ReelShelf.added(storeRoot: s.root).map(\.packID), ["plan-9"])
    }

    // MARK: first scene

    func testFirstSceneMatchesStageRunnerForStagingReels() throws {
        for reel in [Self.resources.appendingPathComponent("the-window.reel"), Self.resources.appendingPathComponent("the-cabin-on-the-cliff.reel")] {
            _ = try StageRunner.open(reel.path)
            let fromRunner = try pngBytes(StageRunner.image(sceneIndex: 0, t: 0, clock: 0))
            let fromShelf = try pngBytes(ReelShelf.firstScene(of: reel, width: 640))
            XCTAssertEqual(fromShelf, fromRunner, reel.lastPathComponent)
        }
    }

    func testFirstSceneMatchesStageRunnerForHouseReel() throws {
        let reel = Self.productions.appendingPathComponent("plan-9.reel")
        _ = try StageRunner.open(reel.path)
        let fromRunner = try pngBytes(StageRunner.image(sceneIndex: 0, t: 0, width: 640))
        let fromShelf = try pngBytes(ReelShelf.firstScene(of: reel, width: 640))
        XCTAssertEqual(fromShelf, fromRunner)
    }

    func testFirstSceneLeavesThePlayersReelAlone() throws {
        let a = Self.resources.appendingPathComponent("the-window.reel")
        let b = Self.resources.appendingPathComponent("the-cabin-on-the-cliff.reel")
        _ = try StageRunner.open(a.path)
        let first = try pngBytes(StageRunner.image(sceneIndex: 0, t: 0))
        let count = StageRunner.timeline().count
        let fallbacks = StageRunner.fallbackLog
        let problems = StageRunner.castProblems

        _ = ReelShelf.firstScene(of: b, width: 640)
        _ = ReelShelf.firstScene(of: Self.productions.appendingPathComponent("plan-9.reel"), width: 640)

        XCTAssertEqual(try pngBytes(StageRunner.image(sceneIndex: 0, t: 0)), first)
        XCTAssertEqual(StageRunner.timeline().count, count)
        XCTAssertEqual(StageRunner.fallbackLog, fallbacks)
        XCTAssertEqual(StageRunner.castProblems, problems)
    }
}
