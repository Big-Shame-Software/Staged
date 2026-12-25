import XCTest
import CryptoKit
@testable import StageCore

/// The starter set (P3, D-0048; chunk 7b, D-0058; St-K): Plan 9's, Street Scene's and Ethan Frome's packs, bundled in Resources/Packs and
/// read in place; the shelf showing them with Staged 1.0's three reels and no house reels; and scripts/bundle-packs.py, which refuses licensed packs and manifest
/// mismatches. Changed copies and stores are made under the temporary folder; the bundled pack is never written.
final class StarterSetTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let resources = repo.appendingPathComponent("Resources")
    static let bundled = resources.appendingPathComponent("Packs/Plan 9 from Outer Space.stagedreel")
    static let fixtures = repo.appendingPathComponent("Tests/packs")
    static let productions = repo.appendingPathComponent("Tests/house/productions")
    static let script = repo.appendingPathComponent("scripts/bundle-packs.py")
    static let streetScene = resources.appendingPathComponent("Packs/Street Scene.stagedreel")
    static let ethanFrome = resources.appendingPathComponent("Packs/Ethan Frome.stagedreel")
    static let starterTitles = ["Ethan Frome", "Plan 9 from Outer Space", "Street Scene", "The Cabin on the Cliff", "The Last Roll", "The Window"]
    static let starterPacks = ["Ethan Frome.stagedreel", "Plan 9 from Outer Space.stagedreel", "Street Scene.stagedreel"]

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func tempFolder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("starter-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    /// Every path under a folder with its SHA-256, for "nothing changed" comparisons.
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

    /// A copy of a pack with pack.json changed by `edit` and MANIFEST.json brought up to date, so only the edit differs.
    func editedCopy(_ src: URL, in folder: URL, name: String, _ edit: (inout [String: Any]) -> Void) throws -> URL {
        let dst = folder.appendingPathComponent(name)
        try FileManager.default.copyItem(at: src, to: dst)
        let infoURL = dst.appendingPathComponent("pack.json")
        var info = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: infoURL)) as? [String: Any])
        edit(&info)
        try JSONSerialization.data(withJSONObject: info, options: [.prettyPrinted, .sortedKeys]).write(to: infoURL)
        let manURL = dst.appendingPathComponent("MANIFEST.json")
        var man = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: manURL)) as? [String: Any])
        var files = try XCTUnwrap(man["files"] as? [String: String])
        files["pack.json"] = try XCTUnwrap(ReelPack.sha256(of: infoURL.path))
        man["files"] = files
        try JSONSerialization.data(withJSONObject: man, options: [.prettyPrinted, .sortedKeys]).write(to: manURL)
        return dst
    }

    /// The app's Resources folder as the built app lays it out: the three 1.0 reels, Packs/, and the house productions.
    func appResources() throws -> URL {
        let r = try tempFolder().appendingPathComponent("Resources", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: r, withIntermediateDirectories: true)
        for name in try fm.contentsOfDirectory(atPath: Self.resources.path) where name.hasSuffix(".reel") {
            try fm.copyItem(at: Self.resources.appendingPathComponent(name), to: r.appendingPathComponent(name))
        }
        try fm.copyItem(at: Self.resources.appendingPathComponent("Packs"), to: r.appendingPathComponent("Packs"))
        try fm.copyItem(at: Self.productions, to: r.appendingPathComponent("productions"))
        return r
    }

    /// Runs bundle-packs.py; its exit status and what it printed (stdout and stderr together).
    func runScript(_ args: [String]) throws -> (status: Int32, output: String) {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/env")
        p.arguments = ["python3", Self.script.path] + args
        let pipe = Pipe()
        p.standardOutput = pipe
        p.standardError = pipe
        try p.run()
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        return (p.terminationStatus, String(decoding: data, as: UTF8.self))
    }

    // MARK: the bundled pack

    func testTheBundledPackPassesEveryCheckAndCarriesNoLicence() throws {
        let report = ReelPack.check(Self.bundled)
        XCTAssertTrue(report.ok, report.problems.joined(separator: "; "))
        let info = try XCTUnwrap(report.info)
        XCTAssertEqual(info.id, "plan-9")
        XCTAssertEqual(info.version, 12)
        XCTAssertEqual(info.lengths.map(\.length), ["trailer", "summary", "abridged", "full"])
        XCTAssertEqual(info.lengths.first?.spoilers, false)
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.bundled.appendingPathComponent("pack.json"))) as? [String: Any])
        XCTAssertTrue(top["licence"] is NSNull, "the bundled pack must say \"licence\": null")
        XCTAssertEqual(report.drawings.count, 25)
        // Ethan Frome, Plan 9 and Street Scene ship in the app: Resources/Packs holds exactly these three packs
        let names = try FileManager.default.contentsOfDirectory(atPath: Self.bundled.deletingLastPathComponent().path)
            .filter { !$0.hasPrefix(".") }.sorted()
        XCTAssertEqual(names, Self.starterPacks)
    }

    /// Street Scene (chunk 7, D-0021 to D-0023): unlicensed, four lengths, every reel with D-0022's notice, and its
    /// stock the app's own house stock byte for byte.
    func testStreetSceneIsBundledUnlicensedWithItsNotice() throws {
        let report = ReelPack.check(Self.streetScene)
        XCTAssertTrue(report.ok, report.problems.joined(separator: "; "))
        let info = try XCTUnwrap(report.info)
        XCTAssertEqual(info.id, "street-scene")
        XCTAssertEqual(info.version, 4)
        XCTAssertNil(info.licence)
        XCTAssertEqual(info.lengths.map(\.length), ["trailer", "summary", "abridged", "full"])
        XCTAssertEqual(info.lengths.map(\.spoilers), [false, true, true, true])
        XCTAssertEqual(report.drawings.count, 39)
        for l in info.lengths {
            let r = try HouseReel(path: Self.streetScene.appendingPathComponent(l.reel).path)
            XCTAssertEqual(r.problems, [], l.length)
            XCTAssertEqual(r.rightsNotice, Self.d22, l.length)
            XCTAssertEqual(r.plans[0].opening?.notice, Self.d22, l.length)
            XCTAssertEqual(r.plans[0].opening?.title, "Street Scene", l.length)
            XCTAssertEqual(r.plans[0].opening?.lines, ["This 1929 play has bigoted remarks of its time.", "Each is marked with red horns on the speaker."], l.length)
        }
        XCTAssertEqual(ReelCredits.entry(pack: Self.streetScene)?.notice, Self.d22)
        // the trailer, with its opening card timed as Staged times it, stays within a trailer's 120 s
        let trailer = try HouseReel(path: Self.streetScene.appendingPathComponent("reels/trailer.reel").path)
        XCTAssertLessThanOrEqual((0..<trailer.sceneCount).map { trailer.duration(scene: $0) }.reduce(0, +), 120)
        let house = Self.repo.appendingPathComponent("Tests/house/catalogue/recipes")
        for d in report.drawings where d.share == .stock {
            XCTAssertEqual(try Data(contentsOf: Self.streetScene.appendingPathComponent("catalogue/recipes/\(d.id).json")),
                           try Data(contentsOf: house.appendingPathComponent("\(d.id).json")), d.id)
        }
    }

    /// Ethan Frome (St-K; HouseStyle AD3 and HS13): unlicensed, four lengths, no rights notice on any reel, and an
    /// opening card that carries its content warning; its stock the app's own house stock byte for byte.
    func testEthanFromeIsBundledUnlicensedWithItsContentWarning() throws {
        let report = ReelPack.check(Self.ethanFrome)
        XCTAssertTrue(report.ok, report.problems.joined(separator: "; "))
        let info = try XCTUnwrap(report.info)
        XCTAssertEqual(info.id, "ethan-frome")
        XCTAssertEqual(info.version, 3)
        XCTAssertNil(info.licence)
        XCTAssertEqual(info.lengths.map(\.length), ["trailer", "summary", "abridged", "full"])
        XCTAssertEqual(info.lengths.map(\.spoilers), [false, true, true, true])
        XCTAssertEqual(report.drawings.count, 81)
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: Self.ethanFrome.appendingPathComponent("pack.json"))) as? [String: Any])
        XCTAssertTrue(top["licence"] is NSNull, "the bundled pack must say \"licence\": null")
        for l in info.lengths {
            let url = Self.ethanFrome.appendingPathComponent(l.reel)
            let r = try HouseReel(path: url.path)
            XCTAssertEqual(r.problems, [], l.length)
            XCTAssertNil(r.rightsNotice, l.length)
            let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
            XCTAssertNil(json["rights"], "\(l.length) has no rights block")
            XCTAssertNil(r.plans[0].opening?.notice, l.length)
            XCTAssertEqual(r.plans[0].opening?.title, "Ethan Frome", l.length)
            XCTAssertEqual(r.plans[0].opening?.lines, ["Content warning: this story includes a suicide attempt.", "It comes from Edith Wharton's original 1911 novel."], l.length)
        }
        XCTAssertNil(ReelCredits.entry(pack: Self.ethanFrome)?.notice)
        // the trailer, with its opening card timed as Staged times it, stays within a trailer's 120 s
        let trailer = try HouseReel(path: Self.ethanFrome.appendingPathComponent("reels/trailer.reel").path)
        XCTAssertLessThanOrEqual((0..<trailer.sceneCount).map { trailer.duration(scene: $0) }.reduce(0, +), 120)
        let house = Self.repo.appendingPathComponent("Tests/house/catalogue/recipes")
        for d in report.drawings where d.share == .stock {
            XCTAssertEqual(try Data(contentsOf: Self.ethanFrome.appendingPathComponent("catalogue/recipes/\(d.id).json")),
                           try Data(contentsOf: house.appendingPathComponent("\(d.id).json")), d.id)
        }
    }

    /// A bundled pack's stock is the app's own house stock, byte for byte (§13.3: one drawing per stock id), and no
    /// file names HouseStyle's tools.
    func testTheBundledPacksStockIsTheHouseStockByteForByte() throws {
        let report = ReelPack.check(Self.bundled)
        let stock = report.drawings.filter { $0.share == .stock }
        XCTAssertFalse(stock.isEmpty)
        let house = Self.repo.appendingPathComponent("Tests/house/catalogue/recipes")
        for d in stock {
            let mine = Self.bundled.appendingPathComponent("catalogue/recipes/\(d.id).json")
            let theirs = house.appendingPathComponent("\(d.id).json")
            XCTAssertEqual(try Data(contentsOf: mine), try Data(contentsOf: theirs), d.id)
        }
        for line in listing(Self.bundled) where !line.hasSuffix("/") {
            let rel = String(line.split(separator: " ").dropLast().joined(separator: " "))
            let text = String(decoding: try Data(contentsOf: Self.bundled.appendingPathComponent(rel)), as: UTF8.self)
            XCTAssertFalse(["emberley/", "api-test/", "emberley\\/", "api-test\\/"].contains { text.contains($0) }, rel)
        }
    }

    func testTheBundledPackIsReadInPlaceAndCantBeRemoved() throws {
        let before = listing(Self.bundled)
        let root = try tempFolder().appendingPathComponent("Staged", isDirectory: true)
        let store = try PackStore(root: root, bundled: [Self.bundled])
        XCTAssertEqual(store.bundledProblems, [:])
        let entry = try XCTUnwrap(store.list().first { $0.id == "plan-9" })
        XCTAssertTrue(entry.readInPlace)
        XCTAssertEqual(entry.url, Self.bundled)
        XCTAssertEqual(entry.version, 12)
        // its own drawings resolve inside the app's copy; nothing was copied into the store's Packs/
        let drawing = try XCTUnwrap(store.resolve("plan-9/cast/the-narrator", pack: "plan-9"))
        XCTAssertTrue(drawing.path.hasPrefix(Self.bundled.path + "/"), drawing.path)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("Packs").path), [])
        XCTAssertThrowsError(try store.remove("plan-9")) { e in
            XCTAssertTrue((e as? PackStore.Refused)?.problems.contains { $0.contains("bundled with Staged") } ?? false, "\(e)")
        }
        // an older Plan 9 from a file is already covered by the bundled one
        guard case .alreadyInstalled(let covering) = try store.install(Self.fixtures.appendingPathComponent("plan-9.stagedreel")) else {
            return XCTFail("installing version 1 over the bundled version 12 should report already installed")
        }
        XCTAssertTrue(covering.readInPlace)
        XCTAssertEqual(listing(Self.bundled), before, "reading the bundled pack must not change it")
    }

    // MARK: the shelf

    /// The owner kept House stock on the shelf as a showcase (P3 deck): the app's shelf is Plan 9, Street Scene, the three 1.0 reels
    /// and House stock, and no other house reel.
    func testTheAppsShelfIsPlan9StreetSceneThe1_0ReelsAndHouseStock() throws {
        let r = try appResources()
        XCTAssertEqual(ReelShelf.showcase, ["stock.reel"])
        let (reels, packs) = ReelShelf.starter(resources: r)
        XCTAssertEqual(reels.map(\.lastPathComponent), ["the-cabin-on-the-cliff.reel", "the-last-roll.reel", "the-window.reel", "stock.reel"])
        XCTAssertEqual(packs.map(\.lastPathComponent), Self.starterPacks)
        let shelf = ReelShelf.load(bundledReels: reels, bundledPacks: packs, storeRoot: nil)
        XCTAssertEqual(shelf.map(\.title), ["Ethan Frome", "House stock"] + Self.starterTitles.dropFirst())
        XCTAssertEqual(shelf.filter { $0.reel.path.contains("/productions/") }.map(\.reel.lastPathComponent), ["stock.reel"])
        XCTAssertTrue(shelf.allSatisfy { $0.kind == .bundled && !$0.removable && !$0.outside })
    }

    func testWithoutAShowcaseTheShelfIsThePacksAndThe1_0ReelsOnly() throws {
        let r = try appResources()
        let (reels, packs) = ReelShelf.starter(resources: r, showcase: [])
        XCTAssertEqual(reels.map(\.lastPathComponent), ["the-cabin-on-the-cliff.reel", "the-last-roll.reel", "the-window.reel"])
        XCTAssertEqual(packs.map(\.lastPathComponent), Self.starterPacks)
        let shelf = ReelShelf.load(bundledReels: reels, bundledPacks: packs, storeRoot: nil)
        XCTAssertEqual(shelf.map(\.title), Self.starterTitles)
        XCTAssertFalse(shelf.contains { $0.reel.path.contains("/productions/") }, "no house reel is on the shelf")
        XCTAssertTrue(shelf.allSatisfy { $0.kind == .bundled && !$0.removable && !$0.outside })

        let plan9 = try XCTUnwrap(shelf.first { $0.id == "pack:plan-9" })
        XCTAssertEqual(plan9.id, "pack:plan-9")
        XCTAssertEqual(plan9.lengths, ["Trailer", "Summary", "Abridged", "Full"])
        XCTAssertTrue(plan9.offersChoice)
        XCTAssertEqual(plan9.choices.map(\.spoilers), [false, true, true, true])
        XCTAssertEqual(plan9.choices.map(\.seconds), [78, 539, 2383, 4050])
        XCTAssertEqual(plan9.version, 12)
        let folder = try XCTUnwrap(plan9.packFolder).standardizedFileURL.path + "/"
        XCTAssertTrue(folder.hasPrefix(r.standardizedFileURL.path + "/Packs/"), "read in place, from the app's Resources")
        XCTAssertTrue(plan9.choices.allSatisfy { $0.reel.path.hasPrefix(folder) })
        XCTAssertEqual(plan9.cover?.lastPathComponent, "cover.png")
        // every length opens as a house reel from inside the pack
        for c in plan9.choices { XCTAssertTrue(HouseReel.peekIsHouseReel(c.reel.path), c.length) }

        // Ethan Frome (St-K) is on the shelf with its four lengths, read in place
        let ethan = try XCTUnwrap(shelf.first { $0.id == "pack:ethan-frome" })
        XCTAssertEqual(ethan.title, "Ethan Frome")
        XCTAssertEqual(ethan.lengths, ["Trailer", "Summary", "Abridged", "Full"])
        XCTAssertEqual(ethan.choices.map(\.spoilers), [false, true, true, true])
        XCTAssertEqual(ethan.choices.map(\.seconds), [104, 498, 3290, 4097])
        XCTAssertEqual(ethan.version, 3)
        XCTAssertTrue(try XCTUnwrap(ethan.packFolder).standardizedFileURL.path.hasPrefix(r.standardizedFileURL.path + "/Packs/"))
        for c in ethan.choices { XCTAssertTrue(HouseReel.peekIsHouseReel(c.reel.path), c.length) }
    }

    func testAShowcaseKeepsTheStockReelOnTheShelf() throws {
        let r = try appResources()
        let (reels, packs) = ReelShelf.starter(resources: r, showcase: ["stock.reel", "no-such.reel"])
        XCTAssertEqual(reels.map(\.lastPathComponent), ["the-cabin-on-the-cliff.reel", "the-last-roll.reel", "the-window.reel", "stock.reel"])
        let shelf = ReelShelf.load(bundledReels: reels, bundledPacks: packs, storeRoot: nil)
        XCTAssertEqual(shelf.map(\.title).sorted(), (Self.starterTitles + ["House stock"]).sorted())
    }

    func testAnAddedPlan9IsListedOnceTheNewerCopyWins() throws {
        let tmp = try tempFolder()
        let root = tmp.appendingPathComponent("Staged", isDirectory: true)
        let store = try PackStore(root: root)
        try store.install(Self.fixtures.appendingPathComponent("plan-9.stagedreel"))   // version 1
        var shelf = ReelShelf.load(bundledReels: [], bundledPacks: [Self.bundled], storeRoot: root)
        XCTAssertEqual(shelf.filter { $0.packID == "plan-9" }.count, 1)
        XCTAssertEqual(shelf.first?.kind, .bundled)
        XCTAssertEqual(shelf.first?.version, 12)

        let v13 = try editedCopy(Self.bundled, in: tmp, name: "v13.stagedreel") { $0["version"] = 13 }
        guard case .updated = try PackStore(root: root, bundled: [Self.bundled]).install(v13) else {
            return XCTFail("version 13 should update the store's copy")
        }
        shelf = ReelShelf.load(bundledReels: [], bundledPacks: [Self.bundled], storeRoot: root)
        XCTAssertEqual(shelf.filter { $0.packID == "plan-9" }.count, 1)
        XCTAssertEqual(shelf.first?.kind, .added)
        XCTAssertEqual(shelf.first?.version, 13)
        XCTAssertTrue(shelf.first?.removable ?? false)
    }

    // MARK: the bundling script

    func testTheScriptCopiesAnUnlicensedPackUnchanged() throws {
        let to = try tempFolder()
        let r = try runScript(["--from", Self.fixtures.path, "--to", to.path, "plan-9"])
        XCTAssertEqual(r.status, 0, r.output)
        XCTAssertTrue(r.output.contains("bundled: plan-9.stagedreel"), r.output)
        XCTAssertEqual(listing(to.appendingPathComponent("plan-9.stagedreel")), listing(Self.fixtures.appendingPathComponent("plan-9.stagedreel")))
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: to.path), ["plan-9.stagedreel"], "no work folder left")
    }

    func testTheScriptRefusesALicensedPack() throws {
        let tmp = try tempFolder()
        let from = tmp.appendingPathComponent("from", isDirectory: true), to = tmp.appendingPathComponent("to", isDirectory: true)
        try FileManager.default.createDirectory(at: from, withIntermediateDirectories: true)
        _ = try editedCopy(Self.fixtures.appendingPathComponent("plan-9.stagedreel"), in: from, name: "plan-9.stagedreel") {
            $0["licence"] = "CC BY-NC-SA 4.0"
        }
        let r = try runScript(["--from", from.path, "--to", to.path, "plan-9"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("pack.json names a licence (CC BY-NC-SA 4.0)"), r.output)
        XCTAssertTrue(r.output.contains("refused: plan-9.stagedreel"), r.output)
        XCTAssertFalse(FileManager.default.fileExists(atPath: to.appendingPathComponent("plan-9.stagedreel").path))
    }

    func testTheScriptRefusesAPackNamingHouseStylesTools() throws {
        let tmp = try tempFolder()
        let from = tmp.appendingPathComponent("from", isDirectory: true), to = tmp.appendingPathComponent("to", isDirectory: true)
        try FileManager.default.createDirectory(at: from, withIntermediateDirectories: true)
        _ = try editedCopy(Self.fixtures.appendingPathComponent("plan-9.stagedreel"), in: from, name: "plan-9.stagedreel") {
            $0["source"] = ["run": "emberley/api-test/runs/2026-12-20-settings"]
        }
        let r = try runScript(["--from", from.path, "--to", to.path, "plan-9"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("pack.json: names a path in HouseStyle's tools (emberley/)"), r.output)
        XCTAssertFalse(FileManager.default.fileExists(atPath: to.appendingPathComponent("plan-9.stagedreel").path))
    }

    func testTheScriptRefusesALicensedDrawing() throws {
        let to = try tempFolder()
        let r = try runScript(["--from", Self.fixtures.appendingPathComponent("broken").path, "--to", to.path, "licensed-stock"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("catalogue/recipes/stock/interiors/television.json names a licence"), r.output)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: to.path), [])
    }

    func testTheScriptRefusesAManifestMismatch() throws {
        let to = try tempFolder()
        let r = try runScript(["--from", Self.fixtures.appendingPathComponent("broken").path, "--to", to.path, "manifest"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("reels/summary.reel: does not match MANIFEST.json"), r.output)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: to.path), [])
    }

    func testARefusedPackLeavesTheBundledCopyAsItWas() throws {
        let tmp = try tempFolder()
        let to = tmp.appendingPathComponent("to", isDirectory: true)
        XCTAssertEqual(try runScript(["--from", Self.fixtures.path, "--to", to.path, "plan-9"]).status, 0)
        let before = listing(to)
        let from = tmp.appendingPathComponent("from", isDirectory: true)
        try FileManager.default.createDirectory(at: from, withIntermediateDirectories: true)
        let bad = try editedCopy(Self.fixtures.appendingPathComponent("plan-9.stagedreel"), in: from, name: "plan-9.stagedreel") { $0["version"] = 9 }
        try Data("{}".utf8).write(to: bad.appendingPathComponent("extra.json"))            // a file the manifest doesn't list
        let r = try runScript(["--from", from.path, "--to", to.path, "plan-9"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("extra.json: is not in MANIFEST.json"), r.output)
        XCTAssertEqual(listing(to), before)
    }

    /// A copy of a pack with one reel changed by `edit` (and pack.json by `info`), MANIFEST.json brought up to date.
    func editedReelCopy(_ src: URL, in folder: URL, name: String, reel: String, info: (inout [String: Any]) -> Void = { _ in },
                        _ edit: (inout [String: Any]) -> Void) throws -> URL {
        let dst = try editedCopy(src, in: folder, name: name, info)
        let reelURL = dst.appendingPathComponent(reel)
        var top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: reelURL)) as? [String: Any])
        edit(&top)
        try JSONSerialization.data(withJSONObject: top, options: [.prettyPrinted, .sortedKeys]).write(to: reelURL)
        let manURL = dst.appendingPathComponent("MANIFEST.json")
        var man = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: manURL)) as? [String: Any])
        var files = try XCTUnwrap(man["files"] as? [String: String])
        files[reel] = try XCTUnwrap(ReelPack.sha256(of: reelURL.path))
        man["files"] = files
        try JSONSerialization.data(withJSONObject: man, options: [.prettyPrinted, .sortedKeys]).write(to: manURL)
        return dst
    }

    static let d22 = "Adapted from Street Scene (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel."

    func testTheScriptSparesOnlyAReelsOwnRightsNotice() throws {
        // D-0058: a reel's top-level rights.notice may say "copyright" (D-0022's wording); nothing else may
        let tmp = try tempFolder()
        let from = tmp.appendingPathComponent("from", isDirectory: true), to = tmp.appendingPathComponent("to", isDirectory: true)
        try FileManager.default.createDirectory(at: from, withIntermediateDirectories: true)
        let src = Self.fixtures.appendingPathComponent("plan-9.stagedreel"), reel = "reels/trailer.reel"
        _ = try editedReelCopy(src, in: from, name: "notice.stagedreel", reel: reel) { $0["rights"] = ["notice": Self.d22] }
        var r = try runScript(["--from", from.path, "--to", to.path, "notice"])
        XCTAssertEqual(r.status, 0, r.output)
        XCTAssertTrue(r.output.contains("bundled: notice.stagedreel"), r.output)

        // the same notice, and "copyright" in another field of the same reel: refused
        _ = try editedReelCopy(src, in: from, name: "elsewhere.stagedreel", reel: reel) {
            $0["rights"] = ["notice": Self.d22]; $0["notes"] = "Copyright 2026 somebody."
        }
        r = try runScript(["--from", from.path, "--to", to.path, "elsewhere"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("\(reel): mentions a licence or rights (\"copyright\")"), r.output)

        // the notice's own text a second time, elsewhere: one copy is spared, the other is still read
        _ = try editedReelCopy(src, in: from, name: "twice.stagedreel", reel: reel) {
            $0["rights"] = ["notice": Self.d22]; $0["notes"] = Self.d22
        }
        XCTAssertEqual(try runScript(["--from", from.path, "--to", to.path, "twice"]).status, 1)

        // a rights block anywhere but the top of the reel is not spared
        _ = try editedReelCopy(src, in: from, name: "nested.stagedreel", reel: reel) {
            var sc = $0["scenes"] as! [[String: Any]]; sc[0]["rights"] = ["notice": Self.d22]; $0["scenes"] = sc
        }
        XCTAssertEqual(try runScript(["--from", from.path, "--to", to.path, "nested"]).status, 1)

        // the word in pack.json is still refused, notice or not
        _ = try editedReelCopy(src, in: from, name: "packjson.stagedreel", reel: reel, info: { $0["credit"] = "Copyright elsewhere." }) {
            $0["rights"] = ["notice": Self.d22]
        }
        r = try runScript(["--from", from.path, "--to", to.path, "packjson"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("pack.json: mentions a licence or rights (\"copyright\")"), r.output)

        // and a pack with a licence is still refused, notice or not
        _ = try editedReelCopy(src, in: from, name: "licensed.stagedreel", reel: reel, info: { $0["licence"] = "CC BY-NC-SA 4.0" }) {
            $0["rights"] = ["notice": Self.d22]
        }
        r = try runScript(["--from", from.path, "--to", to.path, "licensed"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("pack.json names a licence (CC BY-NC-SA 4.0)"), r.output)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: to.path), ["notice.stagedreel"], "only the first was bundled")
    }

    func testTheScriptRefusesALicenceNamedInWordsOrAHiddenDuplicateKey() throws {
        let tmp = try tempFolder()
        let from = tmp.appendingPathComponent("from", isDirectory: true), to = tmp.appendingPathComponent("to", isDirectory: true)
        try FileManager.default.createDirectory(at: from, withIntermediateDirectories: true)
        _ = try editedCopy(Self.fixtures.appendingPathComponent("plan-9.stagedreel"), in: from, name: "words.stagedreel") {
            $0["credit"] = "Drawn by someone, CC BY-NC 4.0."
        }
        var r = try runScript(["--from", from.path, "--to", to.path, "words"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("pack.json: mentions a licence or rights (\"cc by\")"), r.output)

        // "licence" twice in one object: a JSON reader keeps the last (null), so the first must not slip through
        let dup = try editedCopy(Self.fixtures.appendingPathComponent("plan-9.stagedreel"), in: from, name: "dup.stagedreel") { _ in }
        let info = dup.appendingPathComponent("pack.json")
        var text = try String(contentsOf: info, encoding: .utf8)
        text = text.replacingOccurrences(of: "\"licence\" : null", with: "\"licence\" : \"X\", \"licence\" : null")
        try text.write(to: info, atomically: true, encoding: .utf8)
        let man = dup.appendingPathComponent("MANIFEST.json")
        var m = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: man)) as? [String: Any])
        var files = try XCTUnwrap(m["files"] as? [String: String])
        files["pack.json"] = try XCTUnwrap(ReelPack.sha256(of: info.path))
        m["files"] = files
        try JSONSerialization.data(withJSONObject: m).write(to: man)
        r = try runScript(["--from", from.path, "--to", to.path, "dup"])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains("pack.json: can't be read"), r.output)
        XCTAssertFalse(FileManager.default.fileExists(atPath: to.path), "a refusal makes no destination folder")
    }

    func testVerifyRefusesALeftoverWorkFolderAndAPathAsAName() throws {
        let to = try tempFolder()
        XCTAssertEqual(try runScript(["--from", Self.fixtures.path, "--to", to.path, "plan-9"]).status, 0)
        XCTAssertEqual(try runScript(["--verify", "--to", to.path]).status, 0)
        try FileManager.default.copyItem(at: to.appendingPathComponent("plan-9.stagedreel"),
                                         to: to.appendingPathComponent(".plan-9.stagedreel.new-1"))
        let r = try runScript(["--verify", "--to", to.path])
        XCTAssertEqual(r.status, 1, r.output)
        XCTAssertTrue(r.output.contains(".plan-9.stagedreel.new-1: is not a .stagedreel pack"), r.output)
        XCTAssertEqual(try runScript(["--from", Self.fixtures.path, "--to", to.path, "../plan-9"]).status, 2)
    }

    func testAnAddedCopyOfTheSameVersionGivesWayToTheBundledOne() throws {
        // the store refuses to install a tie, so the store is laid out by hand: Packs/plan-9 holds the same version 12
        let root = try tempFolder().appendingPathComponent("Staged", isDirectory: true)
        let fm = FileManager.default
        try fm.createDirectory(at: root.appendingPathComponent("Catalogue"), withIntermediateDirectories: true)
        try fm.createDirectory(at: root.appendingPathComponent("Packs"), withIntermediateDirectories: true)
        try fm.copyItem(at: Self.bundled, to: root.appendingPathComponent("Packs/plan-9"))
        XCTAssertEqual(ReelShelf.added(storeRoot: root).map(\.version), [12])
        let shelf = ReelShelf.load(bundledReels: [], bundledPacks: [Self.bundled], storeRoot: root)
        XCTAssertEqual(shelf.map(\.id), ["pack:plan-9"])
        XCTAssertEqual(shelf.first?.kind, .bundled)
        XCTAssertFalse(shelf.first?.removable ?? true)
    }

    func testTheRepositorysBundledPacksVerify() throws {
        let r = try runScript(["--verify"])
        XCTAssertEqual(r.status, 0, r.output)
        XCTAssertTrue(r.output.contains("verify: 3 pack(s), 0 refused"), r.output)
    }
}
