import XCTest
@testable import StageCore

/// The Catalogue window's data source (G3, D-0044): the bundled house stock by kind, the stock that installed packs
/// added (by pack, never a pack's specific drawings), the house productions as examples, search, and the store reader
/// `PackStore.stockByPack(root:)`, which must leave the store untouched.
final class CatalogueBrowserTests: XCTestCase {
    static let repo = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let house = repo.appendingPathComponent("Tests/house")
    static let packs = repo.appendingPathComponent("Tests/packs")
    static let plan9 = packs.appendingPathComponent("plan-9.stagedreel")
    static let houseStock = packs.appendingPathComponent("house-stock.stagedreel")

    var temps: [URL] = []
    override func tearDown() {
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
        super.tearDown()
    }

    func tempFolder() throws -> URL {
        let u = FileManager.default.temporaryDirectory.appendingPathComponent("catalogue-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: u, withIntermediateDirectories: true)
        temps.append(u)
        return u
    }

    /// A store in a temporary folder with the given fixture packs installed.
    func store(_ packs: [URL]) throws -> URL {
        let root = try tempFolder().appendingPathComponent("Staged", isDirectory: true)
        let s = try PackStore(root: root)
        for p in packs { try s.install(p) }
        return root
    }

    func listing(_ root: URL) -> [String] {
        var out: [String] = []
        guard let en = FileManager.default.enumerator(atPath: root.path) else { return out }
        for case let rel as String in en {
            let p = root.path + "/" + rel
            switch ReelPack.kind(of: p) {
            case .file: out.append("\(rel) \(ReelPack.sha256(of: p) ?? "?")")
            case .folder: out.append("\(rel)/")
            default: out.append("\(rel) (other)")
            }
        }
        return out.sorted()
    }

    /// Every specific drawing id in a fixture pack's own catalogue.json.
    func specificIDs(_ pack: URL) throws -> Set<String> {
        let top = try JSONSerialization.jsonObject(with: Data(contentsOf: pack.appendingPathComponent("catalogue/catalogue.json"))) as! [String: Any]
        var out: Set<String> = []
        for p in top["productions"] as! [[String: Any]] {
            for d in p["drawings"] as! [[String: Any]] where d["share"] as? String != "stock" {
                out.insert(String((d["recipe"] as! String).dropFirst("recipes/".count).dropLast(".json".count)))
            }
        }
        return out
    }

    // MARK: the bundled catalogue

    func testBundledGroupsAndCounts() {
        let b = CatalogueBrowser.load(house: Self.house, store: nil)
        let stock = b.groups(in: .houseStock)
        XCTAssertEqual(stock.map(\.title), ["Cast", "Settings", "Interiors", "Animals"])
        XCTAssertEqual(stock.map(\.drawings.count), [11, 43, 48, 6])
        XCTAssertEqual(b.count(in: .houseStock), 108)
        // the stock people (HouseStyle HS8, D-0052; HS9, D-0141; HS10, D-0142): Robin, Kit, the Home household and Main Street and Farm's three, offered for reels you make
        XCTAssertEqual(Set(stock.first { $0.title == "Cast" }!.drawings.map(\.drawingID)),
                       ["stock/cast/robin-the-grown-up", "stock/cast/kit-the-child",
                        "stock/cast/alex-the-parent", "stock/cast/jo-the-parent", "stock/cast/sam-the-older-child",
                        "stock/cast/pip-the-little-child", "stock/cast/ada-the-grandparent", "stock/cast/len-the-grandparent",
                        "stock/cast/ray-the-shopkeeper", "stock/cast/meg-the-farmer", "stock/cast/ned-the-cook"])
        XCTAssertEqual(b.count(in: .fromReels), 0)
        XCTAssertTrue(b.groups(in: .fromReels).isEmpty)
        let made = b.groups(in: .productions)
        XCTAssertEqual(made.count, 9)
        XCTAssertEqual(b.count(in: .productions), 491 - 108)
        XCTAssertFalse(made.contains { $0.id == "production:stock" })
        XCTAssertTrue(made.map(\.title).contains("Plan 9 from Outer Space"))
        // sections in order: house stock, from reels, the productions
        XCTAssertEqual(b.groups.map(\.section.rawValue), b.groups.map(\.section.rawValue).sorted())
    }

    func testStockIsForMakingAndProductionsAreExamples() {
        let b = CatalogueBrowser.load(house: Self.house, store: nil)
        for d in b.groups(in: .houseStock).flatMap(\.drawings) {
            XCTAssertTrue(d.drawingID.hasPrefix("stock/"), d.drawingID)
            XCTAssertEqual(d.use, .stock)
        }
        for g in b.groups(in: .productions) {
            for d in g.drawings {
                XCTAssertEqual(d.use, .example(production: g.title))
                XCTAssertFalse(d.drawingID.hasPrefix("stock/"), d.drawingID)
            }
        }
        // a production lists its kinds in order: cast, settings, interiors, animals
        let plan9 = b.groups.first { $0.id == "production:plan-9" }!
        let order = plan9.drawings.map { CatalogueBrowser.sources.firstIndex(of: $0.source)! }
        XCTAssertEqual(order, order.sorted())
        XCTAssertEqual(plan9.drawings.first?.source, "cast")
    }

    func testEveryDrawingHasANameASizeAndAReadableRecipe() {
        let b = CatalogueBrowser.load(house: Self.house, store: nil)
        let all = b.groups.flatMap(\.drawings)
        XCTAssertEqual(all.count, 491)
        XCTAssertEqual(Set(all.map(\.id)).count, all.count)
        for d in all {
            XCTAssertFalse(d.name.isEmpty, d.drawingID)
            XCTAssertNotNil(d.size, d.drawingID)
            let r = CatalogueBrowser.readRecipe(d.file)
            XCTAssertNotNil(r, d.drawingID)
            XCTAssertEqual(r?.name, d.name, d.drawingID)
        }
    }

    func testSearchFiltersByName() {
        let b = CatalogueBrowser.load(house: Self.house, store: nil)
        XCTAssertEqual(b.search(""), b.groups)
        XCTAssertEqual(b.search("   "), b.groups)
        let tv = b.search("TELEVISION")
        XCTAssertFalse(tv.isEmpty)
        for g in tv { for d in g.drawings { XCTAssertTrue(d.name.lowercased().contains("television"), d.name) } }
        XCTAssertTrue(tv.contains { $0.section == .houseStock })
        XCTAssertEqual(b.search("no drawing is called this").count, 0)
        // a group with no match is dropped, and the match count is right
        let names = b.groups.flatMap(\.drawings).filter { $0.name.range(of: "chair", options: .caseInsensitive) != nil }
        XCTAssertEqual(b.search("chair").flatMap(\.drawings).count, names.count)
    }

    // MARK: the pack store

    func testStockFromPacksAppearsUnderItsPackAndSpecificNeverDoes() throws {
        let root = try store([Self.plan9, Self.houseStock])
        let b = CatalogueBrowser.load(house: Self.house, store: root)
        let reels = b.groups(in: .fromReels)
        XCTAssertEqual(reels.map(\.id), ["pack:house-stock", "pack:plan-9"])
        XCTAssertEqual(reels.map(\.title), ["House stock", "Plan 9 from Outer Space"])
        let plan9 = reels[1].drawings
        XCTAssertEqual(Set(plan9.map(\.drawingID)), ["stock/interiors/television", "stock/settings/saloon-car"])
        XCTAssertEqual(reels[0].drawings.count, 20)
        for d in reels.flatMap(\.drawings) {
            XCTAssertTrue(d.drawingID.hasPrefix("stock/"), d.drawingID)
            XCTAssertEqual(d.use, .stock)
            XCTAssertTrue(d.file.path.hasPrefix(root.appendingPathComponent("Catalogue").path), d.file.path)
            XCTAssertNotNil(CatalogueBrowser.readRecipe(d.file), d.drawingID)
        }
        // no specific drawing of Plan 9's pack is offered anywhere but as one of the bundled production's examples
        let specific = try specificIDs(Self.plan9)
        XCTAssertEqual(specific.count, 21)
        let offered = b.groups.filter { $0.section != .productions }.flatMap(\.drawings).map(\.drawingID)
        XCTAssertTrue(specific.isDisjoint(with: offered))
        // the bundled sections are as they were without a store
        let bare = CatalogueBrowser.load(house: Self.house, store: nil)
        XCTAssertEqual(b.groups.filter { $0.section != .fromReels }, bare.groups)
    }

    func testAnEmptyOrMissingStoreGivesNoReels() throws {
        XCTAssertTrue(CatalogueBrowser.load(house: Self.house, store: try store([])).groups(in: .fromReels).isEmpty)
        let missing = try tempFolder().appendingPathComponent("nothing-here")
        XCTAssertTrue(CatalogueBrowser.load(house: Self.house, store: missing).groups(in: .fromReels).isEmpty)
        XCTAssertFalse(FileManager.default.fileExists(atPath: missing.path))
    }

    func testRemovingAPackRemovesItsGroup() throws {
        let root = try store([Self.plan9, Self.houseStock])
        try PackStore(root: root).remove("plan-9")
        let reels = CatalogueBrowser.load(house: Self.house, store: root).groups(in: .fromReels)
        XCTAssertEqual(reels.map(\.id), ["pack:house-stock"])
    }

    /// Even if a specific drawing ever reached the store's index, the window would not offer it.
    func testASpecificIDInTheIndexIsNeverShown() throws {
        let root = try store([Self.plan9])
        let index = root.appendingPathComponent("Catalogue/catalogue.json")
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: index)) as! [String: Any]
        var list = top["drawings"] as! [[String: Any]]
        list.append(["id": "plan-9/cast/eros", "sha256": String(repeating: "0", count: 64), "packs": ["plan-9"]])
        top["drawings"] = list
        try JSONSerialization.data(withJSONObject: top).write(to: index)
        let dir = root.appendingPathComponent("Catalogue/recipes/plan-9/cast", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Self.plan9.appendingPathComponent("catalogue/recipes/plan-9/cast/eros.json"),
                                         to: dir.appendingPathComponent("eros.json"))
        XCTAssertTrue(PackStore.stockByPack(root: root)!.first!.drawings.contains("plan-9/cast/eros"))
        let reels = CatalogueBrowser.load(house: Self.house, store: root).groups(in: .fromReels)
        XCTAssertEqual(Set(reels.flatMap(\.drawings).map(\.drawingID)), ["stock/interiors/television", "stock/settings/saloon-car"])
    }

    /// Only `stock/<kind>/<name>` and `house/<kind>/<name>` count as drawings to make with; nothing that could leave
    /// `Catalogue/recipes` or name a pack's own drawing gets through.
    func testOnlyStockAndHouseIDsCount() {
        for ok in ["stock/interiors/television", "house/animals/red-garden-hen"] { XCTAssertTrue(CatalogueBrowser.isStockID(ok), ok) }
        for bad in ["plan-9/cast/eros", "stock/interiors", "stock/a/b/c", "stock/../x", "stock/../../x", "../stock/a/b",
                    "stock//television", "Stock/interiors/television", "stock/interiors/TV", "house/x/y.json", ""] {
            XCTAssertFalse(CatalogueBrowser.isStockID(bad), bad)
        }
    }

    func testStockByPackReadsOnly() throws {
        let root = try store([Self.plan9, Self.houseStock])
        let before = listing(root)
        let packs = try XCTUnwrap(PackStore.stockByPack(root: root))
        XCTAssertEqual(packs.map(\.id), ["house-stock", "plan-9"])
        XCTAssertEqual(packs.map(\.title), ["House stock", "Plan 9 from Outer Space"])
        XCTAssertEqual(packs[1].drawings, ["stock/interiors/television", "stock/settings/saloon-car"])
        // the shared drawings are listed under both packs
        XCTAssertTrue(Set(packs[0].drawings).isSuperset(of: packs[1].drawings))
        _ = CatalogueBrowser.load(house: Self.house, store: root)
        XCTAssertEqual(listing(root), before)
        // no store: nil, and nothing is made
        let empty = try tempFolder()
        XCTAssertNil(PackStore.stockByPack(root: empty))
        XCTAssertNil(PackStore.stockByPack(root: empty.appendingPathComponent("missing")))
        XCTAssertEqual(listing(empty), [])
        // a broken index: nil
        try Data("not json".utf8).write(to: root.appendingPathComponent("Catalogue/catalogue.json"))
        XCTAssertNil(PackStore.stockByPack(root: root))
    }

    // MARK: pictures

    func testPictureIsTheAskedSizeAndHasInk() throws {
        let b = CatalogueBrowser.load(house: Self.house, store: nil)
        for id in ["stock/interiors/television", "plan-9/cast/the-narrator", "stock/animals/heron"] {
            guard let d = b.groups.flatMap(\.drawings).first(where: { $0.drawingID == id }) else { XCTFail("no \(id)"); continue }
            let r = try XCTUnwrap(CatalogueBrowser.readRecipe(d.file))
            let img = try XCTUnwrap(CatalogueBrowser.picture(r, pixels: CGSize(width: 240, height: 200)), id)
            XCTAssertEqual([img.width, img.height], [240, 200])
            let ctx = CGContext(data: nil, width: 240, height: 200, bitsPerComponent: 8, bytesPerRow: 0,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            ctx.draw(img, in: CGRect(x: 0, y: 0, width: 240, height: 200))
            let px = ctx.data!.assumingMemoryBound(to: UInt8.self)
            var inked = 0
            for i in 0..<(240 * 200) where px[i * 4 + 3] > 0 { inked += 1 }
            XCTAssertGreaterThan(inked, 240 * 200 / 50, id)        // more than 2% of the tile is drawing
            XCTAssertLessThan(inked, 240 * 200, id)                // and the margin stays clear
        }
        let r = try XCTUnwrap(CatalogueBrowser.readRecipe(b.groups[0].drawings[0].file))
        XCTAssertNil(CatalogueBrowser.picture(r, pixels: .zero))
        XCTAssertNil(CatalogueBrowser.picture(r, pixels: CGSize(width: 9000, height: 10)))
    }
}
