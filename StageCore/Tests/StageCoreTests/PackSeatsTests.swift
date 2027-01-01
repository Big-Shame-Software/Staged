import XCTest
@testable import StageCore

/// PK2 (D-0102): a pack's copy of a stock drawing that differs from the installed copy only by a `seats` block.
/// The pack with `seats` replaces a plain installed copy; a plain pack keeps a seated installed copy; every other
/// difference is refused exactly as before (D-0042). Every store is a temporary folder.
extension ReelPackTests {
    static let clashMessage = "the stock drawing \(television) is already installed with different contents; a changed drawing needs a new id"
    static let seatsA: [[String: Any]] = [["at": [10, 20], "face": "right", "feet": 40]]
    static let seatsB: [[String: Any]] = [["at": [12, 20], "face": "left", "feet": 40]]

    var tvPath: String { "catalogue/recipes/stock/interiors/television.json" }

    /// A temporary copy of the plan-9 fixture at `version`, with its stock television changed by `edit`.
    func plan9Variant(version: Int, _ edit: (inout [String: Any]) -> Void = { _ in }) throws -> URL {
        let pack = try copyPack(Self.plan9)
        let url = pack.appendingPathComponent(tvPath)
        var recipe = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: url)) as? [String: Any])
        edit(&recipe)
        try JSONSerialization.data(withJSONObject: recipe, options: [.prettyPrinted, .sortedKeys]).write(to: url)
        try setVersion(pack, version)
        return pack
    }

    func storedTV(_ s: PackStore) throws -> Data {
        try Data(contentsOf: s.root.appendingPathComponent("Catalogue/recipes/\(Self.television).json"))
    }

    func indexedSHA(_ s: PackStore, _ id: String = television) -> String? { s.catalogue().first { $0.id == id }?.sha256 }

    func assertClash(_ s: PackStore, _ pack: URL, file: StaticString = #filePath, line: UInt = #line) {
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(pack), file: file, line: line) { e in
            XCTAssertEqual((e as? PackStore.Refused)?.problems, [Self.clashMessage], file: file, line: line)
        }
        XCTAssertEqual(listing(s.root), before, "nothing is copied", file: file, line: line)
    }

    // MARK: the comparison

    func testOnlySeatsIsAdditive() {
        XCTAssertEqual(ReelPack.additiveStockBlocks, ["seats"])
    }

    func testRelationIsJSONWithSeatsRemoved() throws {
        func data(_ o: [String: Any], pretty: Bool = false) throws -> Data {
            try JSONSerialization.data(withJSONObject: o, options: pretty ? [.prettyPrinted, .sortedKeys] : [])
        }
        let plain: [String: Any] = ["name": "x", "size": ["w": 1, "h": 2], "steps": [1, 2, 3]]
        var seated = plain; seated["seats"] = Self.seatsA
        // bytes differ in layout and order; the values are the same
        XCTAssertEqual(ReelPack.stockRelation(installed: try data(plain), incoming: try data(seated, pretty: true)), .incomingAdds)
        XCTAssertEqual(ReelPack.stockRelation(installed: try data(seated, pretty: true), incoming: try data(plain)), .installedRicher)
        var other = seated; other["size"] = ["w": 1, "h": 3]
        XCTAssertEqual(ReelPack.stockRelation(installed: try data(plain), incoming: try data(other)), .differs)
        var foo = plain; foo["foo"] = [1]
        XCTAssertEqual(ReelPack.stockRelation(installed: try data(plain), incoming: try data(foo)), .differs, "only seats counts")
        var seatedB = plain; seatedB["seats"] = Self.seatsB
        XCTAssertEqual(ReelPack.stockRelation(installed: try data(seated), incoming: try data(seatedB)), .differs)
        XCTAssertEqual(ReelPack.stockRelation(installed: try data(seated), incoming: try data(seated)), .differs, "equal is not a relation")
        XCTAssertEqual(ReelPack.stockRelation(installed: Data("[]".utf8), incoming: try data(seated)), .differs)
    }

    // MARK: the store

    func testAPackThatAddsSeatsReplacesThePlainInstalledCopy() throws {
        let s = try store()
        try s.install(Self.plan9)
        let v2 = try plan9Variant(version: 2) { $0["seats"] = Self.seatsA }
        guard case .updated = try s.install(v2) else { return XCTFail("not updated") }
        XCTAssertEqual(try storedTV(s), try Data(contentsOf: v2.appendingPathComponent(tvPath)), "the recipe file is the pack's")
        XCTAssertEqual(indexedSHA(s), try sha(v2.appendingPathComponent(tvPath)), "the index hash is the pack's")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
        XCTAssertEqual(s.list().first { $0.id == "plan-9" }?.version, 2)
    }

    func testTheRicherInstalledCopyIsKeptAndThePlainPackInstalls() throws {
        let s = try store()
        let v2 = try plan9Variant(version: 2) { $0["seats"] = Self.seatsA }
        try s.install(v2)
        let kept = try storedTV(s), keptSHA = indexedSHA(s)
        let v3 = try plan9Variant(version: 3)
        guard case .updated = try s.install(v3) else { return XCTFail("the plain pack should install") }
        XCTAssertEqual(try storedTV(s), kept)
        XCTAssertEqual(indexedSHA(s), keptSHA)
        XCTAssertEqual(s.list().first { $0.id == "plan-9" }?.version, 3)
    }

    func testAChangeOutsideSeatsIsRefusedWithTodaysMessage() throws {
        let s = try store()
        try s.install(Self.plan9)
        assertClash(s, try plan9Variant(version: 2) { $0["size"] = ["w": 51, "h": 45] })
        assertClash(s, try plan9Variant(version: 2) { $0["size"] = ["w": 51, "h": 45]; $0["seats"] = Self.seatsA })
    }

    func testAnAddedBlockOtherThanSeatsIsRefused() throws {
        let s = try store()
        try s.install(Self.plan9)
        assertClash(s, try plan9Variant(version: 2) { $0["foo"] = [1, 2] })
    }

    func testTwoDifferentSeatsBlocksAreRefused() throws {
        let s = try store()
        try s.install(try plan9Variant(version: 2) { $0["seats"] = Self.seatsA })
        assertClash(s, try plan9Variant(version: 3) { $0["seats"] = Self.seatsB })
    }

    // MARK: order of arrival (the startup merge of bundled packs)

    func testABundledPackWithSeatsMeetsAStoreHoldingThePlainCopy() throws {
        let root = try tempFolder().appendingPathComponent("Staged")
        try PackStore(root: root).install(Self.plan9)
        let seated = try plan9Variant(version: 2) { $0["seats"] = Self.seatsA }
        let s = try PackStore(root: root, bundled: [seated])
        XCTAssertEqual(s.bundledProblems, [:])
        XCTAssertEqual(try storedTV(s), try Data(contentsOf: seated.appendingPathComponent(tvPath)), "the seated copy wins")
        XCTAssertEqual(indexedSHA(s), try sha(seated.appendingPathComponent(tvPath)))
    }

    func testABundledPlainPackMeetsAStoreHoldingTheSeatedCopy() throws {
        let root = try tempFolder().appendingPathComponent("Staged")
        let seated = try plan9Variant(version: 2) { $0["seats"] = Self.seatsA }
        try PackStore(root: root).install(seated)
        let s = try PackStore(root: root, bundled: [try plan9Variant(version: 3)])
        XCTAssertEqual(s.bundledProblems, [:])
        XCTAssertEqual(try storedTV(s), try Data(contentsOf: seated.appendingPathComponent(tvPath)), "the seated copy stays")
        XCTAssertEqual(indexedSHA(s), try sha(seated.appendingPathComponent(tvPath)))
    }

    func testABundledPackWithAnotherChangeStillLandsInBundledProblems() throws {
        let root = try tempFolder().appendingPathComponent("Staged")
        try PackStore(root: root).install(Self.plan9)
        let s = try PackStore(root: root, bundled: [try plan9Variant(version: 2) { $0["foo"] = 1 }])
        XCTAssertEqual(s.bundledProblems.values.first, [Self.clashMessage])
    }

    // MARK: the pre-check

    func testThePreCheckTakesASeatsOnlyDifferenceOnlyWhenTheInstalledRecipeIsGiven() throws {
        let s = try store()
        try s.install(Self.plan9)
        let stock = Dictionary(uniqueKeysWithValues: s.catalogue().map { ($0.id, $0.sha256) })
        let seated = try plan9Variant(version: 2) { $0["seats"] = Self.seatsA }
        let with = ReelPack.check(seated, installedStock: stock, installedRecipe: { PackStore.installedRecipe(root: s.root, id: $0) })
        XCTAssertEqual(with.problems, [])
        assertProblem(ReelPack.check(seated, installedStock: stock).problems, contains: Self.clashMessage)
        let other = try plan9Variant(version: 2) { $0["foo"] = 1 }
        assertProblem(ReelPack.check(other, installedStock: stock, installedRecipe: { PackStore.installedRecipe(root: s.root, id: $0) }).problems,
                      contains: Self.clashMessage)
    }

    // MARK: Ethan Frome 3 again

    /// Ethan Frome 3 carries the kitchen chair without `seats`. No copy of that download is in the repository and
    /// nothing is downloaded, so the plain chair is the bundled Street Scene's with `seats` removed: the same JSON as
    /// HouseStyle's kitchen chair before SEAT-H (checked against its git history when PK2 was written).
    func testAPackWithThePlainKitchenChairInstallsOnAStoreWithTheBundledSeatedChair() throws {
        let streetScene = Self.packs.deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Resources/Packs/Street Scene.stagedreel")
        let chairID = "stock/interiors/kitchen-chair"
        let chairURL = streetScene.appendingPathComponent("catalogue/recipes/\(chairID).json")
        let seatedChair = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: chairURL)) as? [String: Any])
        XCTAssertNotNil(seatedChair["seats"], "1.1.x's bundled chair has seats")
        var plain = seatedChair; plain.removeValue(forKey: "seats")

        let pack = try copyPack(Self.plan9)
        let dest = pack.appendingPathComponent("catalogue/recipes/\(chairID).json")
        try FileManager.default.createDirectory(at: dest.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: plain, options: [.prettyPrinted, .sortedKeys]).write(to: dest)
        let catURL = pack.appendingPathComponent("catalogue/catalogue.json")
        var cat = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: catURL)) as? [String: Any])
        var productions = try XCTUnwrap(cat["productions"] as? [[String: Any]])
        var drawings = try XCTUnwrap(productions[0]["drawings"] as? [[String: Any]])
        drawings.append(["name": "Kitchen chair", "kind": "prop", "source": "interiors", "recipe": "recipes/\(chairID).json",
                         "size": seatedChair["size"] ?? [:], "variants": [], "used_in": [], "status": "approved", "share": "stock"])
        productions[0]["drawings"] = drawings
        cat["productions"] = productions
        try JSONSerialization.data(withJSONObject: cat, options: [.prettyPrinted, .sortedKeys]).write(to: catURL)
        try setVersion(pack, 3)
        XCTAssertEqual(ReelPack.check(pack).problems, [], "the fixture is a good pack on its own")

        let s = try store(bundled: [streetScene])
        XCTAssertEqual(s.bundledProblems, [:])
        let seatedSHA = try XCTUnwrap(indexedSHA(s, chairID))
        guard case .installed = try s.install(pack) else { return XCTFail("the pack should install") }
        XCTAssertEqual(indexedSHA(s, chairID), seatedSHA, "the seated chair stays")
        XCTAssertEqual(s.list().first { $0.id == "plan-9" }?.version, 3)
    }

    // MARK: review fixes (true is not 1; null and empty seats are absent; holders; atomicity; rebuild)

    func json(_ text: String) -> Data { Data(text.utf8) }

    func testTrueIsNotOneAndFalseIsNotZero() {
        let seats = "\"seats\": [{\"at\": [1, 2], \"face\": \"left\", \"feet\": 3}]"
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"flag\": true}"), incoming: json("{\"flag\": 1, \(seats)}")), .differs)
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"flag\": 1}"), incoming: json("{\"flag\": true, \(seats)}")), .differs)
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"flag\": false}"), incoming: json("{\"flag\": 0, \(seats)}")), .differs)
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"flag\": true}"), incoming: json("{\"flag\": true, \(seats)}")), .incomingAdds)
    }

    func testNumbersCompareByValue() {
        let seats = "\"seats\": [{\"at\": [1, 2], \"face\": \"left\", \"feet\": 3}]"
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"w\": 50}"), incoming: json("{\"w\": 50.0, \(seats)}")), .incomingAdds)
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"w\": 50}"), incoming: json("{\"w\": 50.5, \(seats)}")), .differs)
    }

    func testANestedChangeInsideAnArrayIsRefused() {
        let seats = "\"seats\": [{\"at\": [1, 2], \"face\": \"left\", \"feet\": 3}]"
        let old = "{\"steps\": [{\"a\": [1, 2]}, {\"b\": \"x\"}]"
        XCTAssertEqual(ReelPack.stockRelation(installed: json(old + "}"), incoming: json(old + ", \(seats)}")), .incomingAdds)
        XCTAssertEqual(ReelPack.stockRelation(installed: json(old + "}"),
                                              incoming: json("{\"steps\": [{\"a\": [1, 3]}, {\"b\": \"x\"}], \(seats)}")), .differs)
        XCTAssertEqual(ReelPack.stockRelation(installed: json(old + "}"),
                                              incoming: json("{\"steps\": [{\"b\": \"x\"}, {\"a\": [1, 2]}], \(seats)}")), .differs, "array order counts")
        XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"n\": null}"), incoming: json("{\"n\": 0, \(seats)}")), .differs)
    }

    func testNullAndEmptySeatsCountAsAbsent() throws {
        let real = "\"seats\": [{\"at\": [1, 2], \"face\": \"left\", \"feet\": 3}]"
        for empty in ["\"seats\": []", "\"seats\": null", "\"seats\": {}"] {
            // plain vs an incoming empty seats: still "plain and equal", so nothing is replaced (it is refused, as any plain difference is)
            XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"a\": 1}"), incoming: json("{\"a\": 1, \(empty)}")), .differs, empty)
            XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"a\": 1, \(empty)}"), incoming: json("{\"a\": 1, \(real)}")), .incomingAdds, empty)
            XCTAssertEqual(ReelPack.stockRelation(installed: json("{\"a\": 1, \(real)}"), incoming: json("{\"a\": 1, \(empty)}")), .installedRicher, empty)
        }
        // in the store: HouseRecipe itself refuses an empty `seats`, so such a pack never reaches the comparison and
        // nothing is replaced or copied
        let s = try store()
        try s.install(Self.plan9)
        let before = listing(s.root)
        XCTAssertThrowsError(try s.install(try plan9Variant(version: 2) { $0["seats"] = [Any]() })) { e in
            XCTAssertTrue((e as? PackStore.Refused)?.problems.contains { $0.contains("bad seats") } ?? false, "\(e)")
        }
        XCTAssertEqual(listing(s.root), before)
    }

    func holders(_ s: PackStore, _ id: String = television) throws -> [String] {
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: s.root.appendingPathComponent("Catalogue/catalogue.json"))) as? [String: Any])
        let list = try XCTUnwrap(top["drawings"] as? [[String: Any]])
        return (list.first { $0["id"] as? String == id }?["packs"] as? [String]) ?? []
    }

    func testAReplaceKeepsTheHoldersList() throws {
        let s = try store()
        try s.install(Self.houseStock)      // holds the same television
        try s.install(Self.plan9)
        XCTAssertEqual(try holders(s), ["house-stock", "plan-9"])
        try s.install(try plan9Variant(version: 2) { $0["seats"] = Self.seatsA })
        XCTAssertEqual(try holders(s), ["house-stock", "plan-9"], "both holders still hold the drawing")
    }

    func testKeepingTheRicherCopyAddsTheNewPacksNameToItsHolders() throws {
        let s = try store()
        try s.install(try plan9Variant(version: 2) { $0["seats"] = Self.seatsA })
        XCTAssertEqual(try holders(s), ["plan-9"])
        let kept = try storedTV(s)
        try s.install(Self.houseStock)      // the plain television
        XCTAssertEqual(try holders(s), ["house-stock", "plan-9"])
        XCTAssertEqual(try storedTV(s), kept)
        // and it is not rewritten again at the next startup
        let again = try PackStore(root: s.root)
        XCTAssertEqual(try holders(again), ["house-stock", "plan-9"])
    }

    func testAPackWithOneSeatsOnlyDrawingAndOneRealClashIsRefusedWhole() throws {
        let s = try store()
        try s.install(Self.plan9)
        let pack = try plan9Variant(version: 2) { $0["seats"] = Self.seatsA }      // A: only adds seats
        let carURL = pack.appendingPathComponent("catalogue/recipes/stock/settings/saloon-car.json")   // B: a real change
        var car = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: carURL)) as? [String: Any])
        car["foo"] = 1
        try JSONSerialization.data(withJSONObject: car, options: [.prettyPrinted, .sortedKeys]).write(to: carURL)
        try rewriteManifest(pack)
        let before = listing(s.root)
        let indexBefore = try Data(contentsOf: s.root.appendingPathComponent("Catalogue/catalogue.json"))
        XCTAssertThrowsError(try s.install(pack)) { e in
            XCTAssertEqual((e as? PackStore.Refused)?.problems,
                           ["the stock drawing \(Self.saloonCar) is already installed with different contents; a changed drawing needs a new id"])
        }
        XCTAssertEqual(listing(s.root), before, "recipes, index and packs are byte-identical")
        XCTAssertEqual(try Data(contentsOf: s.root.appendingPathComponent("Catalogue/catalogue.json")), indexBefore)
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: s.root.appendingPathComponent(".work").path), [])
    }

    // MARK: rebuilding the index from the installed packs, in both orders

    func rebuild(plainID: String, seatedID: String) throws -> PackStore {
        let root = try tempFolder().appendingPathComponent("Staged")
        let s = try PackStore(root: root)
        for (id, seated) in [(plainID, false), (seatedID, true)] {
            let pack = seated ? try plan9Variant(version: 1) { $0["seats"] = Self.seatsA } : try plan9Variant(version: 1)
            let dest = root.appendingPathComponent("Packs/\(id)", isDirectory: true)
            try FileManager.default.copyItem(at: pack, to: dest)
            let info = dest.appendingPathComponent("pack.json")
            var obj = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: info)) as? [String: Any])
            obj["id"] = id
            try JSONSerialization.data(withJSONObject: obj, options: [.sortedKeys]).write(to: info)
        }
        _ = s
        try FileManager.default.removeItem(at: root.appendingPathComponent("Catalogue/catalogue.json"))   // the index can't be read
        return try PackStore(root: root)
    }

    func testRebuildingTheIndexKeepsTheSeatedCopyWhicheverPackComesFirst() throws {
        for (plainID, seatedID) in [("aaa-plain", "zzz-seated"), ("zzz-plain", "aaa-seated")] {
            let s = try rebuild(plainID: plainID, seatedID: seatedID)
            let recipe = try XCTUnwrap(JSONSerialization.jsonObject(with: storedTV(s)) as? [String: Any])
            XCTAssertNotNil(recipe["seats"], "\(plainID) then \(seatedID)")
            XCTAssertEqual(try holders(s), [plainID, seatedID].sorted(), "\(plainID) then \(seatedID)")
        }
    }
}
