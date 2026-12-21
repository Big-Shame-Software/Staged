import XCTest
import CryptoKit
@testable import StageCore

/// Reel packs (`reel-pack/1`, FORMAT-2 13): the checks and the pack store. The fixtures are in Tests/packs/ (generated
/// by scripts/make-pack-fixtures.py); the stores and the changed copies are made under the temporary folder.
final class ReelPackTests: XCTestCase {
    static let packs = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        .appendingPathComponent("Tests/packs")
    static let plan9 = packs.appendingPathComponent("plan-9.stagedreel")
    static let houseStock = packs.appendingPathComponent("house-stock.stagedreel")
    static func broken(_ n: String) -> URL { packs.appendingPathComponent("broken/\(n).stagedreel") }

    static let television = "stock/interiors/television"
    static let saloonCar = "stock/settings/saloon-car"

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func tempFolder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("reelpack-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    func store(bundled: [URL] = [], limits: ReelPack.Limits = .standard) throws -> PackStore {
        try PackStore(root: tempFolder().appendingPathComponent("Staged"), bundled: bundled, limits: limits)
    }

    /// Every path under a folder with its SHA-256 (folders and links marked), for "nothing changed" comparisons.
    func listing(_ root: URL) -> [String] {
        var out: [String] = []
        let base = root.path
        guard let en = FileManager.default.enumerator(atPath: base) else { return out }
        for case let rel as String in en {
            let p = base + "/" + rel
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

    func setVersion(_ pack: URL, _ v: Int) throws {
        let url = pack.appendingPathComponent("pack.json")
        var obj = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        obj["version"] = v
        try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]).write(to: url)
        try rewriteManifest(pack)
    }

    func assertProblem(_ problems: [String], contains s: String, file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertTrue(problems.contains { $0.contains(s) }, "no problem containing \"\(s)\" in \(problems)", file: file, line: line)
    }

    // MARK: good packs

    func testGoodPacksCheckOK() {
        for pack in [Self.plan9, Self.houseStock] {
            let r = ReelPack.check(pack)
            XCTAssertEqual(r.problems, [], pack.lastPathComponent)
            XCTAssertTrue(r.ok)
            XCTAssertNotNil(r.info)
        }
        let r = ReelPack.check(Self.plan9)
        XCTAssertEqual(r.info?.id, "plan-9")
        XCTAssertEqual(r.info?.lengths.map(\.length), ["trailer", "summary"])
        XCTAssertEqual(r.drawings.filter { $0.share == .stock }.map(\.id), [Self.television, Self.saloonCar])
        XCTAssertGreaterThan(r.drawings.filter { $0.share == .specific }.count, 10)
        XCTAssertTrue(r.drawings.filter { $0.share == .specific }.allSatisfy { $0.id.hasPrefix("plan-9/") })
        XCTAssertEqual(r.drawings.first { $0.id == Self.television }?.path, "catalogue/recipes/stock/interiors/television.json")
        XCTAssertEqual(r.drawings.first { $0.id == Self.television }?.sha256,
                       try sha(Self.plan9.appendingPathComponent("catalogue/recipes/stock/interiors/television.json")))
    }

    func testDSStoreIsIgnored() throws {
        let pack = try copyPack(Self.houseStock)
        try Data("x".utf8).write(to: pack.appendingPathComponent(".DS_Store"))
        try Data("x".utf8).write(to: pack.appendingPathComponent("reels/.DS_Store"))
        XCTAssertEqual(ReelPack.check(pack).problems, [])
        let s = try store()
        try s.install(pack)
        XCTAssertEqual(listing(s.root).filter { $0.contains("DS_Store") }, [])
    }

    func testOddFilesAndNamesAreProblems() throws {
        let pack = try copyPack(Self.houseStock)
        XCTAssertEqual(mkfifo(pack.appendingPathComponent("pipe").path, 0o600), 0)
        try Data("x".utf8).write(to: pack.appendingPathComponent("bad name.txt"))
        try Data("x".utf8).write(to: pack.appendingPathComponent(".hidden"))
        let r = ReelPack.check(pack)
        assertProblem(r.problems, contains: "pipe: is not a plain file")
        assertProblem(r.problems, contains: "bad name.txt: the name may use only")
        assertProblem(r.problems, contains: ".hidden: the name may use only")
    }

    func testPackThatIsALinkIsRefused() throws {
        let link = try tempFolder().appendingPathComponent("link.stagedreel")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: Self.plan9)
        XCTAssertEqual(ReelPack.check(link).problems, ["the pack is a symlink"])
        let s = try store()
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(link)) { XCTAssertEqual(($0 as? PackStore.Refused)?.problems, ["the pack is a symlink"]) }
        XCTAssertEqual(listing(s.root), before)
    }

    // MARK: broken packs

    static let expected: [(fault: String, text: String)] = [
        ("symlink", "catalogue/recipes/plan-9/cast/jeff-trent.json: is a symlink"),
        ("escape", "the trailer's reel \"../../plan-9.stagedreel/reels/trailer.reel\" leaves the pack"),
        ("manifest", "reels/summary.reel: does not match MANIFEST.json"),
        ("spoilers", "the trailer must be spoiler-free (\"spoilers\": false)"),
        ("missing-drawing", "plan-9/interiors/bookcase, which is not in the pack"),
        ("licensed-stock", "the stock drawing stock/interiors/television carries a licence; stock is free of licences"),
        ("over-cap", "catalogue/recipes/plan-9/interiors/bookcase.json: 2000001 bytes; the limit for a drawing is 2000000"),
    ]

    func testCheckNamesEachFault() {
        for (fault, text) in Self.expected {
            let r = ReelPack.check(Self.broken(fault))
            XCTAssertFalse(r.ok, fault)
            assertProblem(r.problems, contains: text)
        }
    }

    func testStockClashNeedsTheInstalledStock() throws {
        let alone = ReelPack.check(Self.broken("stock-clash"))
        XCTAssertEqual(alone.problems, [])
        let s = try store()
        try s.install(Self.plan9)
        let stock = Dictionary(uniqueKeysWithValues: s.catalogue().map { ($0.id, $0.sha256) })
        XCTAssertEqual(Set(stock.keys), [Self.television, Self.saloonCar])
        let r = ReelPack.check(Self.broken("stock-clash"), installedStock: stock)
        assertProblem(r.problems, contains: "the stock drawing \(Self.television) is already installed with different contents")
        XCTAssertEqual(ReelPack.check(Self.plan9, installedStock: stock).problems, [])
    }

    func testInstallRefusesEachBrokenPackAndChangesNothing() throws {
        for (fault, text) in Self.expected {
            let s = try store()
            try s.install(Self.houseStock)
            let before = listing(s.root)
            XCTAssertThrowsError(try s.install(Self.broken(fault)), fault) { e in
                guard let r = e as? PackStore.Refused else { return XCTFail("\(fault): \(e)") }
                self.assertProblem(r.problems, contains: text)
            }
            XCTAssertEqual(listing(s.root), before, fault)
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [], fault)
        }
        // stock-clash: plan-9 first, then the clash
        let s = try store()
        try s.install(Self.plan9)
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(Self.broken("stock-clash"))) { e in
            self.assertProblem((e as? PackStore.Refused)?.problems ?? [], contains: "the stock drawing \(Self.television) is already installed")
        }
        XCTAssertEqual(listing(s.root), before)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
    }

    // MARK: install, update

    func testInstallAndList() throws {
        let s = try store()
        guard case .installed(let e) = try s.install(Self.plan9) else { return XCTFail("not installed") }
        XCTAssertEqual(e.id, "plan-9")
        XCTAssertEqual(e.version, 1)
        XCTAssertFalse(e.readInPlace)
        XCTAssertEqual(s.list().map(\.id), ["plan-9"])
        XCTAssertEqual(s.list().first?.title, "Plan 9 from Outer Space")
        XCTAssertEqual(s.list().first?.lengths.map(\.length), ["trailer", "summary"])
        XCTAssertEqual(s.catalogue().map(\.id), [Self.television, Self.saloonCar])
        // the installed copy is the same files, and passes the same checks
        XCTAssertEqual(listing(e.url), listing(Self.plan9))
        XCTAssertEqual(ReelPack.check(e.url).problems, [])
        // the stock drawings are in Catalogue/, the specific ones are not
        let rec = s.root.appendingPathComponent("Catalogue/recipes")
        XCTAssertTrue(FileManager.default.fileExists(atPath: rec.appendingPathComponent("\(Self.television).json").path))
        XCTAssertFalse(FileManager.default.fileExists(atPath: rec.appendingPathComponent("plan-9").path))
        // a second store on the same root sees it
        XCTAssertEqual(try PackStore(root: s.root).list().map(\.id), ["plan-9"])
    }

    func testUpdateAndAlreadyInstalled() throws {
        let s = try store()
        try s.install(Self.plan9)
        let v2 = try copyPack(Self.plan9)
        try setVersion(v2, 2)
        guard case .updated(let e, let from) = try s.install(v2) else { return XCTFail("not updated") }
        XCTAssertEqual(from, 1)
        XCTAssertEqual(e.version, 2)
        XCTAssertEqual(s.list().first?.version, 2)
        XCTAssertEqual(s.catalogue().count, 2)   // an update never drops stock
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])

        let before = listing(s.root)
        for pack in [v2, Self.plan9] {
            guard case .alreadyInstalled(let a) = try s.install(pack) else { return XCTFail("not already installed") }
            XCTAssertEqual(a.version, 2)
        }
        XCTAssertEqual(listing(s.root), before)
    }

    // MARK: remove

    func testRemoveKeepsStockAnotherPackHolds() throws {
        let s = try store()
        try s.install(Self.plan9)
        try s.install(Self.houseStock)
        let r = try s.remove("plan-9")
        XCTAssertEqual(r.kept, [Self.television, Self.saloonCar])
        XCTAssertEqual(r.dropped, [])
        XCTAssertEqual(s.list().map(\.id), ["house-stock"])
        XCTAssertTrue(s.catalogue().contains { $0.id == Self.television })
        XCTAssertFalse(FileManager.default.fileExists(atPath: s.root.appendingPathComponent("Packs/plan-9").path))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
    }

    func testRemoveDropsStockNobodyHolds() throws {
        let s = try store()
        try s.install(Self.plan9)
        let r = try s.remove("plan-9")
        XCTAssertEqual(r.kept, [])
        XCTAssertEqual(r.dropped, [Self.television, Self.saloonCar])
        XCTAssertEqual(s.catalogue().map(\.id), [])
        XCTAssertEqual(s.list(), [])
        XCTAssertEqual(listing(s.root.appendingPathComponent("Catalogue")), ["catalogue.json " + (try sha(s.root.appendingPathComponent("Catalogue/catalogue.json"))), "recipes/"])
    }

    func testRemoveKeepsStockASavedReelUses() throws {
        let s = try store()
        try s.install(Self.plan9)
        let r = try s.remove("plan-9", savedReelUses: [Self.television])
        XCTAssertEqual(r.kept, [Self.television])
        XCTAssertEqual(r.dropped, [Self.saloonCar])
        XCTAssertEqual(s.catalogue().map(\.id), [Self.television])
        XCTAssertNotNil(s.resolve(Self.television, pack: nil))
        XCTAssertNil(s.resolve(Self.saloonCar, pack: nil))
    }

    func testRemoveRefusals() throws {
        let s = try store(bundled: [Self.plan9])
        for (id, text) in [("nothing", "nothing is not installed"), ("plan-9", "plan-9 is bundled with Staged and can't be removed"),
                           ("../x", "../x is not installed")] {
            XCTAssertThrowsError(try s.remove(id)) { XCTAssertEqual(($0 as? PackStore.Refused)?.problems, [text]) }
        }
    }

    // MARK: resolve

    func testResolveOrder() throws {
        let s = try store()
        try s.install(Self.plan9)
        try s.install(Self.houseStock)
        let packs = s.root.path + "/Packs/plan-9/"
        let cat = s.root.path + "/Catalogue/"
        XCTAssertTrue(s.resolve(Self.television, pack: "plan-9")?.path.hasPrefix(packs) == true)
        XCTAssertTrue(s.resolve(Self.television, pack: nil)?.path.hasPrefix(cat) == true)
        // a stock drawing only house-stock has: plan-9's pack lacks it, so Catalogue/ answers
        let ids = Set(ReelPack.check(Self.houseStock).drawings.map(\.id)).subtracting(ReelPack.check(Self.plan9).drawings.map(\.id))
        let only = try XCTUnwrap(ids.sorted().first)
        XCTAssertTrue(s.resolve(only, pack: "plan-9")?.path.hasPrefix(cat) == true)
        // a specific drawing is found nowhere outside its own pack
        XCTAssertNotNil(s.resolve("plan-9/cast/eros", pack: "plan-9"))
        XCTAssertNil(s.resolve("plan-9/cast/eros", pack: nil))
        XCTAssertNil(s.resolve("plan-9/cast/eros", pack: "house-stock"))
        XCTAssertNil(s.resolve("plan-9/cast/eros", pack: "no-such-pack"))
        XCTAssertNil(s.resolve("../../Packs/plan-9/pack", pack: nil))
    }

    // MARK: read in place

    func testBundledPackIsReadInPlace() throws {
        let before = listing(Self.plan9)
        let s = try store(bundled: [Self.plan9])
        XCTAssertEqual(s.bundledProblems, [:])
        let e = try XCTUnwrap(s.list().first)
        XCTAssertEqual(s.list().count, 1)
        XCTAssertEqual(e.id, "plan-9")
        XCTAssertTrue(e.readInPlace)
        XCTAssertEqual(e.url, Self.plan9)
        XCTAssertEqual(s.catalogue().map(\.id), [Self.television, Self.saloonCar])
        XCTAssertTrue(s.resolve(Self.television, pack: nil)?.path.hasPrefix(s.root.path + "/Catalogue/") == true)
        XCTAssertTrue(s.resolve("plan-9/cast/eros", pack: "plan-9")?.path.hasPrefix(Self.plan9.path) == true)
        XCTAssertFalse(FileManager.default.fileExists(atPath: s.root.appendingPathComponent("Packs/plan-9").path))
        XCTAssertThrowsError(try s.remove("plan-9"))
        // the same version, or an older one, is already there
        guard case .alreadyInstalled(let a) = try s.install(Self.plan9) else { return XCTFail("not already installed") }
        XCTAssertTrue(a.readInPlace)
        XCTAssertEqual(listing(Self.plan9), before)
        // a second start finds the stock merged once
        XCTAssertEqual(try PackStore(root: s.root, bundled: [Self.plan9]).catalogue().count, 2)
    }

    func testBundledStockStaysWhileInstalledPackIsRemoved() throws {
        let s = try store(bundled: [Self.plan9])
        try s.install(Self.houseStock)
        let r = try s.remove("house-stock")
        XCTAssertEqual(r.kept, [Self.television, Self.saloonCar])   // the bundled Plan 9 still holds these two
        XCTAssertFalse(r.dropped.isEmpty)                           // the rest of house-stock's stock goes
        XCTAssertTrue(Set(r.dropped).isDisjoint(with: r.kept))
        XCTAssertTrue(r.kept.contains(Self.television))
        XCTAssertTrue(s.catalogue().contains { $0.id == Self.television })
    }

    func testBrokenBundledPackIsRefusedWithTheSameChecks() throws {
        let s = try store(bundled: [Self.broken("manifest"), Self.plan9])
        XCTAssertEqual(s.list().map(\.id), ["plan-9"])
        assertProblem(s.bundledProblems["manifest.stagedreel"] ?? [], contains: "reels/summary.reel: does not match MANIFEST.json")
    }

    // MARK: caps and links

    func testCapsAreNamed() {
        var l = ReelPack.Limits(); l.maxFiles = 10
        assertProblem(ReelPack.check(Self.plan9, limits: l).problems, contains: "the pack has 11 files and folders; the limit is 10")
        l = ReelPack.Limits(); l.maxPackBytes = 1000
        assertProblem(ReelPack.check(Self.plan9, limits: l).problems, contains: "bytes; the limit is 1000")
        l = ReelPack.Limits(); l.maxDrawingBytes = 100
        assertProblem(ReelPack.check(Self.plan9, limits: l).problems, contains: "the limit for a drawing is 100")
        l = ReelPack.Limits(); l.maxReelBytes = 100
        assertProblem(ReelPack.check(Self.plan9, limits: l).problems, contains: "the limit for a reel is 100")
        l = ReelPack.Limits(); l.maxSmallFileBytes = 100
        assertProblem(ReelPack.check(Self.plan9, limits: l).problems, contains: "pack.json: ")
    }

    func testCapsStopTheCopyToo() throws {
        var l = ReelPack.Limits(); l.maxFiles = 10
        let s = try store(limits: l)
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(Self.plan9)) { assertProblem(($0 as? PackStore.Refused)?.problems ?? [], contains: "the pack has 11 files and folders; the limit is 10") }
        XCTAssertEqual(listing(s.root), before)
        l = ReelPack.Limits(); l.maxPackBytes = 1000
        let s2 = try store(limits: l)
        let before2 = listing(s2.root)
        XCTAssertThrowsError(try s2.install(Self.plan9)) { assertProblem(($0 as? PackStore.Refused)?.problems ?? [], contains: "the limit is 1000") }
        XCTAssertEqual(listing(s2.root), before2)
    }

    func testSymlinkPlantedInACopyIsRefusedAtCopyTime() throws {
        let pack = try copyPack(Self.houseStock)
        try FileManager.default.createSymbolicLink(atPath: pack.appendingPathComponent("catalogue/planted.json").path,
                                                   withDestinationPath: "../pack.json")
        XCTAssertFalse(ReelPack.check(pack).ok)
        let s = try store()
        try s.install(Self.plan9)
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(pack)) { e in
            self.assertProblem((e as? PackStore.Refused)?.problems ?? [], contains: "catalogue/planted.json: is a symlink")
        }
        XCTAssertEqual(listing(s.root), before)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
    }

    func testLeftoversInWorkAreClearedOnOpen() throws {
        let s = try store()
        let junk = s.root.appendingPathComponent(".work/left-over/pack")
        try FileManager.default.createDirectory(at: junk, withIntermediateDirectories: true)
        _ = try PackStore(root: s.root)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
    }

    // MARK: review fixes

    func testReelMustBeAtReelsLengthDotReel() throws {
        // in a folder under reels/, with a catalogue of its own beside it
        let nested = try copyPack(Self.houseStock)
        try FileManager.default.createDirectory(at: nested.appendingPathComponent("reels/a"), withIntermediateDirectories: true)
        try FileManager.default.moveItem(at: nested.appendingPathComponent("reels/full.reel"), to: nested.appendingPathComponent("reels/a/full.reel"))
        try FileManager.default.createDirectory(at: nested.appendingPathComponent("reels/catalogue/recipes"), withIntermediateDirectories: true)
        try retarget(nested, to: "reels/a/full.reel")
        // at the root of the pack
        let rooted = try copyPack(Self.houseStock)
        try FileManager.default.moveItem(at: rooted.appendingPathComponent("reels/full.reel"), to: rooted.appendingPathComponent("full.reel"))
        try retarget(rooted, to: "full.reel")
        for pack in [nested, rooted] {
            let r = ReelPack.check(pack)
            assertProblem(r.problems, contains: "the full's reel must be \"reels/full.reel\"")
            XCTAssertNil(r.info)
            let s = try store()
            let before = listing(s.root)
            XCTAssertThrowsError(try s.install(pack)) { assertProblem(($0 as? PackStore.Refused)?.problems ?? [], contains: "must be \"reels/full.reel\"") }
            XCTAssertEqual(listing(s.root), before)
        }
    }

    /// pack.json names another reel path, and the manifest is written again.
    func retarget(_ pack: URL, to path: String) throws {
        let url = pack.appendingPathComponent("pack.json")
        var obj = try JSONSerialization.jsonObject(with: Data(contentsOf: url)) as! [String: Any]
        var lengths = obj["lengths"] as! [[String: Any]]
        lengths[0]["reel"] = path
        obj["lengths"] = lengths
        try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]).write(to: url)
        try rewriteManifest(pack)
    }

    func testJunkInPacksFolderRefusesInstallAndRemoveClearsIt() throws {
        let s = try store()
        try s.install(Self.houseStock)
        let junk = s.root.appendingPathComponent("Packs/plan-9")
        try FileManager.default.createDirectory(at: junk, withIntermediateDirectories: true)
        try Data("not a pack".utf8).write(to: junk.appendingPathComponent("x"))
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(Self.plan9)) {
            XCTAssertEqual(($0 as? PackStore.Refused)?.problems, ["Packs/plan-9 is there but isn't a readable pack; remove it first"])
        }
        XCTAssertEqual(listing(s.root), before)
        _ = try s.remove("plan-9")
        XCTAssertFalse(FileManager.default.fileExists(atPath: junk.path))
        XCTAssertEqual(s.list().map(\.id), ["house-stock"])
        try s.install(Self.plan9)
        XCTAssertEqual(s.list().map(\.id), ["house-stock", "plan-9"])
    }

    func testReadOnlyHelpersWriteNothing() throws {
        let s = try store()
        try s.install(Self.plan9)
        let before = listing(s.root)
        XCTAssertTrue(PackStore.isStore(s.root))
        XCTAssertEqual(PackStore.installedStock(root: s.root), Dictionary(uniqueKeysWithValues: s.catalogue().map { ($0.id, $0.sha256) }))
        XCTAssertEqual(listing(s.root), before)
        let empty = try tempFolder()
        XCTAssertFalse(PackStore.isStore(empty))
        XCTAssertNil(PackStore.installedStock(root: empty))
        XCTAssertNil(PackStore.installedStock(root: empty.appendingPathComponent("nothing")))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: empty.path), [])
        XCTAssertFalse(FileManager.default.fileExists(atPath: empty.appendingPathComponent("nothing").path))
        try Data("junk".utf8).write(to: s.root.appendingPathComponent("Catalogue/catalogue.json"))
        let broken = listing(s.root)
        XCTAssertNil(PackStore.installedStock(root: s.root))
        XCTAssertEqual(listing(s.root), broken)
    }

    func testFoldersCountAgainstTheCap() throws {
        let pack = try copyPack(Self.houseStock)
        for i in 0..<30 { try FileManager.default.createDirectory(at: pack.appendingPathComponent("empty\(i)"), withIntermediateDirectories: true) }
        var l = ReelPack.Limits(); l.maxFiles = 10
        assertProblem(ReelPack.check(pack, limits: l).problems, contains: "files and folders; the limit is 10")
        let s = try store(limits: l)
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(pack)) { assertProblem(($0 as? PackStore.Refused)?.problems ?? [], contains: "files and folders; the limit is 10") }
        XCTAssertEqual(listing(s.root), before)
    }

    func testCorruptIndexIsRebuiltFromThePacks() throws {
        let s = try store(bundled: [Self.houseStock])
        try s.install(Self.plan9)
        let want = s.catalogue().map(\.id)
        XCTAssertFalse(want.isEmpty)
        for damage in ["{ not json", ""] {
            try Data(damage.utf8).write(to: s.root.appendingPathComponent("Catalogue/catalogue.json"))
            let again = try PackStore(root: s.root, bundled: [Self.houseStock])
            XCTAssertEqual(again.catalogue().map(\.id), want)
            XCTAssertNotNil(again.resolve(Self.television, pack: nil))
            XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
        }
        let again = try PackStore(root: s.root)
        XCTAssertEqual(again.list().map(\.id), ["plan-9"])
        let v2 = try copyPack(Self.plan9)
        try setVersion(v2, 2)
        guard case .updated = try again.install(v2) else { return XCTFail("not updated") }
        // the index file removed altogether
        try FileManager.default.removeItem(at: s.root.appendingPathComponent("Catalogue/catalogue.json"))
        XCTAssertEqual(try PackStore(root: s.root).catalogue().map(\.id), [Self.television, Self.saloonCar])
    }

    func testCoverIsCapped() {
        var l = ReelPack.Limits()
        let size = (try? FileManager.default.attributesOfItem(atPath: Self.plan9.appendingPathComponent("cover.png").path)[.size] as? Int) ?? 0
        l.maxSmallFileBytes = size - 1
        assertProblem(ReelPack.check(Self.plan9, limits: l).problems, contains: "cover.png: \(size) bytes; the limit is \(size - 1)")
    }

    func testPlantedFolderLinkIsRefused() throws {
        let pack = try copyPack(Self.houseStock)
        try FileManager.default.createSymbolicLink(atPath: pack.appendingPathComponent("elsewhere").path, withDestinationPath: "/tmp")
        assertProblem(ReelPack.check(pack).problems, contains: "elsewhere: is a symlink")
        let s = try store()
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(pack)) { assertProblem(($0 as? PackStore.Refused)?.problems ?? [], contains: "elsewhere: is a symlink") }
        XCTAssertEqual(listing(s.root), before)
    }

    func testApplicationSupportRootIsNotCreated() {
        let u = PackStore.applicationSupportRoot()
        XCTAssertEqual(u?.lastPathComponent, "Staged")
    }
}
