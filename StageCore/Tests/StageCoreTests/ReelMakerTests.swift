import XCTest
@testable import StageCore

/// The reel maker's first chunk (RM1, D-0061): the reel's text kept as written, the scene-level edits and their undo,
/// a new reel's defaults, the Mac's catalogues, staging/1's refusal, and the live check off the main thread.
final class ReelMakerTests: XCTestCase {
    static let root = ReelExportTests.root
    static let house = root.appendingPathComponent("Tests/house")

    /// Every house reel that comes with Staged: the house productions, the starter packs' lengths, the example.
    static var bundledHouseReels: [URL] {
        let fm = FileManager.default
        var out = ((try? fm.contentsOfDirectory(at: house.appendingPathComponent("productions"), includingPropertiesForKeys: nil)) ?? [])
        let packs = (try? fm.contentsOfDirectory(at: root.appendingPathComponent("Resources/Packs"), includingPropertiesForKeys: nil)) ?? []
        for p in packs { out += (try? fm.contentsOfDirectory(at: p.appendingPathComponent("reels"), includingPropertiesForKeys: nil)) ?? [] }
        out.append(root.appendingPathComponent("Examples/house/the-heron-on-the-high-road.reel"))
        return out.filter { $0.pathExtension == "reel" }.sorted { $0.path < $1.path }
    }

    var temps: [URL] = []
    var savedCatalogues: [URL] = []
    /// New reels draw from the Mac's catalogues; here that is the bundled house stock, as the app sets it.
    override func setUp() {
        savedCatalogues = HouseReel.catalogues
        HouseReel.catalogues = HouseReel.macCatalogues(resources: Self.house, store: nil)
    }
    override func tearDown() {
        HouseReel.catalogues = savedCatalogues
        for t in temps { try? FileManager.default.removeItem(at: t) }
        temps = []
    }

    func temp(_ name: String) -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("rm1-\(UUID().uuidString)", isDirectory: true)
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        temps.append(d)
        return d.appendingPathComponent(name)
    }

    /// A reel written by hand: tabs, keys on one line, a blank line, a key the format doesn't have, escapes, a float
    /// written oddly, and no newline at the end.
    static let handWritten = """
    {\t"format":"staging/2",  "title" : "Caf\\u00e9 \\"night\\"",
    \t"x-mine": {"keep": [1, 2.50, -0e+1, true, null]},
    \t"places": { "road": {"frame": "street", "time": "night"}, "flat": {"frame": "room"} },

    \t"scenes": [
    \t\t{"id": "a", "place": "road", "x-note": "keep me", "pieces": []},
    \t\t{"id": "b", "title": "Indoors", "place": "flat", "time": "lit"}
    \t]
    }
    """

    // MARK: the round trip

    func testEveryBundledHouseReelRoundTripsByteForByte() throws {
        let reels = Self.bundledHouseReels
        XCTAssertGreaterThanOrEqual(reels.count, 18, "the productions, both packs' four lengths and the example")
        for url in reels {
            let data = try Data(contentsOf: url)
            XCTAssertEqual(try ReelSource(data: data).data, data, url.lastPathComponent)
            let draft = try ReelDraft(data: data)
            XCTAssertEqual(draft.data, data, url.lastPathComponent)
        }
    }

    func testAHandWrittenReelRoundTripsByteForByte() throws {
        let data = Data(Self.handWritten.utf8)
        XCTAssertEqual(try ReelDraft(data: data).data, data)
        XCTAssertEqual(try ReelDraft(data: data).title, "Café \"night\"")
    }

    func testTheSourceReadsWhatJSONSerializationReads() throws {
        let data = Data(Self.handWritten.utf8)
        let s = try ReelSource(data: data)
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(s.root.members?.map(\.key).sorted(), top.keys.sorted())
        XCTAssertEqual(s.root["scenes"]?.elements?.count, 2)
        for bad in ["", "{", "{\"a\": }", "{\"a\": 01}", "[1,]", "{\"a\" 1}", "{} x", "\"\\q\""] {
            XCTAssertThrowsError(try ReelSource(data: Data(bad.utf8)), bad)
        }
    }

    func testTheTextModelsEdgeCases() throws {
        // a byte-order mark, Windows line endings, a surrogate pair, U+007F, a duplicate key (a lone surrogate is
        // refused by JSONSerialization, so no reel has one)
        let crlf = "\u{FEFF}{\r\n  \"format\": \"staging/2\",\r\n  \"title\": \"\\ud83c\\udfac \u{7F}\",\r\n  \"title\": \"Two\",\r\n"
            + "  \"places\": {\"p\": {\"frame\": \"open\"}},\r\n  \"scenes\": [{\"id\": \"a\", \"place\": \"p\"}]\r\n}\r\n"
        let data = Data(crlf.utf8)
        let src = try ReelSource(data: data)
        XCTAssertEqual(src.data, data, "kept byte for byte")
        XCTAssertEqual(src.style.newline, "\r\n")
        XCTAssertEqual(src.style.unit, "  ", "the indent is read through the CRLF")
        XCTAssertEqual(src.root["title"]?.string, "Two", "a key written twice reads as its last, as JSONSerialization does")
        XCTAssertEqual(src.root.members?.first { $0.key == "title" }?.value.string, "\u{1F3AC} \u{7F}", "surrogates decoded")
        var d = try ReelDraft(data: data)
        XCTAssertEqual(d.data, data)
        XCTAssertTrue(d.setTitle("Three"))
        let t = String(decoding: d.data, as: UTF8.self)
        XCTAssertTrue(t.contains("\"title\": \"\\ud83c\\udfac \u{7F}\""), "only the last title changed")
        XCTAssertTrue(t.contains("\"title\": \"Three\""))
        _ = try XCTUnwrap(d.addScene(after: 0))
        let t2 = String(decoding: d.data, as: UTF8.self)
        XCTAssertFalse(t2.replacingOccurrences(of: "\r\n", with: "").contains("\n"), "new lines use the file's CRLF")
        XCTAssertTrue(t2.hasPrefix("\u{FEFF}{"))
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: d.data))

        // escapes as Python writes them
        XCTAssertEqual(ReelSource.quoted("a\u{7F}\u{e9}\u{1F3AC}\u{01}\n\"\\/", ascii: true), "\"a\u{7F}\\u00e9\\ud83c\\udfac\\u0001\\n\\\"\\\\/\"")
        XCTAssertEqual(ReelSource.quoted("\u{e9}", ascii: false), "\"\u{e9}\"")

        // empty containers, and a one-line file's ends
        var one = try ReelSource(data: Data(#"{"a": [], "b": {}, "c": [1, 2]}"#.utf8))
        XCTAssertNil(one.style.unit)
        XCTAssertTrue(one.insert(.scalar("1"), at: 0, in: [.key("a")]))
        XCTAssertTrue(one.set("k", .string("v"), in: [.key("b")]))
        XCTAssertTrue(one.insert(.scalar("0"), at: 0, in: [.key("c")]))
        XCTAssertTrue(one.insert(.scalar("3"), at: 3, in: [.key("c")]))
        XCTAssertEqual(one.text, #"{"a": [1], "b": {"k": "v"}, "c": [0, 1, 2, 3]}"#)
        XCTAssertTrue(one.removeElement(at: 0, in: [.key("a")]))
        XCTAssertTrue(one.remove("k", in: [.key("b")]))
        XCTAssertTrue(one.removeElement(at: 3, in: [.key("c")]))
        XCTAssertTrue(one.removeElement(at: 0, in: [.key("c")]))
        XCTAssertEqual(one.text, #"{"a": [], "b": {}, "c": [1, 2]}"#)

        // too deep
        let deep = String(repeating: "[", count: ReelSource.maxDepth + 1) + String(repeating: "]", count: ReelSource.maxDepth + 1)
        XCTAssertThrowsError(try ReelSource(data: Data(deep.utf8)))
    }

    // MARK: edits keep everything else

    func testAnEditKeepsUnknownKeysOrderAndTheRestOfTheText() throws {
        var d = try ReelDraft(data: Data(Self.handWritten.utf8))
        XCTAssertTrue(d.setTime(1, "dim"))
        let text = String(decoding: d.data, as: UTF8.self)
        XCTAssertEqual(text, Self.handWritten.replacingOccurrences(of: "\"time\": \"lit\"", with: "\"time\": \"dim\""),
                       "only the one value changed")
        XCTAssertTrue(d.setTitle("Night"))
        let t2 = String(decoding: d.data, as: UTF8.self)
        XCTAssertTrue(t2.contains("\"x-mine\": {\"keep\": [1, 2.50, -0e+1, true, null]}"))
        XCTAssertTrue(t2.contains("\"x-note\": \"keep me\""))
        XCTAssertTrue(t2.hasPrefix("{\t\"format\":\"staging/2\",  \"title\" : \"Night\","))
        XCTAssertFalse(t2.hasSuffix("\n"))
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: d.data) as? [String: Any])
        XCTAssertNotNil(top["x-mine"])
    }

    func testNewValuesFollowTheFilesStyle() throws {
        let url = Self.house.appendingPathComponent("productions/street-scene.reel")
        let data = try Data(contentsOf: url)
        var d = try ReelDraft(data: data)
        XCTAssertTrue(d.setSceneTitle(0, "Caf\u{e9}"))
        let text = String(decoding: d.data, as: UTF8.self)
        XCTAssertTrue(text.contains("\n   \"title\": \"Caf\\u00e9\",\n"), "indent 1, Python's escapes, as HouseStyle writes it")
        let at = try XCTUnwrap(d.addScene(after: 0))
        XCTAssertEqual(at, 1)
        let t2 = String(decoding: d.data, as: UTF8.self)
        XCTAssertTrue(t2.contains("  },\n  {\n   \"id\": \"scene-\(d.scenes.count)\",\n   \"place\": \"front-day\",\n   \"camera\": {\n    \"x\": 170,"),
                      "a new scene is laid out as its neighbours, on the same set")
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: d.data) as? [String: Any])
        let scenes = try XCTUnwrap(top["scenes"] as? [[String: Any]])
        XCTAssertEqual(scenes[1].keys.sorted(), ["camera", "id", "pieces", "place"], "the set's camera and pieces, nothing else")
        XCTAssertEqual((scenes[1]["pieces"] as? [Any])?.count, (scenes[0]["pieces"] as? [Any])?.count)
        let c = HouseReel.check(data: d.data, reelDir: url.deletingLastPathComponent())
        XCTAssertEqual(c.problems, [], "the added scene draws")
        XCTAssertNoThrow(try JSONSerialization.jsonObject(with: d.data))
    }

    // MARK: each scene edit and its undo

    /// Applies an edit through an undo manager, as the window does, then undoes and redoes it.
    func undoable(_ d: inout ReelDraft, _ edit: (inout ReelDraft) -> Bool) -> (before: Data, after: Data, undone: Data, redone: Data) {
        let um = UndoManager()
        um.groupsByEvent = false
        final class Box { var d: ReelDraft; init(_ d: ReelDraft) { self.d = d } }
        let box = Box(d)
        func set(_ new: ReelDraft) {
            let old = box.d
            um.registerUndo(withTarget: box) { _ in set(old) }
            box.d = new
        }
        let before = box.d.data
        var copy = box.d
        um.beginUndoGrouping()
        if edit(&copy) { set(copy) }
        um.endUndoGrouping()
        let after = box.d.data
        um.undo()
        let undone = box.d.data
        um.redo()
        let redone = box.d.data
        d = box.d
        return (before, after, undone, redone)
    }

    func testEachSceneEditAndItsUndo() throws {
        let base = try ReelDraft(data: Data(Self.handWritten.utf8))
        let edits: [(String, (inout ReelDraft) -> Bool, (ReelDraft) -> Bool)] = [
            ("title", { $0.setTitle("New") }, { $0.title == "New" }),
            ("add", { $0.addScene(after: 0) != nil }, { $0.scenes.count == 3 && $0.scenes[1].place == "road" }),
            ("duplicate", { $0.duplicateScene(1) != nil }, { $0.scenes.map(\.id) == ["a", "b", "b-copy"] && $0.scenes[2].title == "Indoors" }),
            ("remove", { $0.removeScene(0) }, { $0.scenes.map(\.id) == ["b"] }),
            ("reorder", { $0.moveScene(from: 1, to: 0) }, { $0.scenes.map(\.id) == ["b", "a"] }),
            ("place", { $0.setPlace(0, "flat") }, { $0.scenes[0].place == "flat" && $0.scenes[0].frame == "room" }),
            ("time", { $0.setTime(0, "storm") }, { $0.scenes[0].time == "storm" }),
            ("time back to the place's", { $0.setTime(1, nil) }, { $0.scenes[1].ownTime == nil && $0.scenes[1].time == "day" }),
            ("name", { $0.setSceneTitle(0, "Outside") }, { $0.scenes[0].title == "Outside" }),
            ("name removed", { $0.setSceneTitle(1, "") }, { $0.scenes[1].title == "" }),
            ("new place", { d in d.addPlace(frame: "open").map { d.setPlace(0, $0) } ?? false }, { $0.scenes[0].frame == "open" && $0.places.count == 3 }),
        ]
        for (name, edit, check) in edits {
            var d = base
            let r = undoable(&d, edit)
            XCTAssertNotEqual(r.after, r.before, name)
            XCTAssertTrue(check(try ReelDraft(data: r.after)), name)
            XCTAssertEqual(r.undone, r.before, "\(name): undo gives the same bytes")
            XCTAssertEqual(r.redone, r.after, "\(name): redo")
            XCTAssertNoThrow(try JSONSerialization.jsonObject(with: r.after), name)
            XCTAssertTrue(String(decoding: r.after, as: UTF8.self).contains("\"x-note\": \"keep me\"") || name == "remove", name)
        }
    }

    func testEditsThatCantBeDoneChangeNothing() throws {
        var d = ReelDraft.newReel()
        let before = d.data
        XCTAssertFalse(d.removeScene(0), "the last scene stays")
        XCTAssertFalse(d.setPlace(0, "nowhere"))
        XCTAssertFalse(d.setTime(0, "noon"))
        XCTAssertFalse(d.moveScene(from: 0, to: 3))
        XCTAssertNil(d.addPlace(frame: "castle"))
        XCTAssertFalse(d.setTitle(d.title))
        XCTAssertEqual(d.data, before)
    }

    func testRemovingAndMovingKeepTheGaps() throws {
        let url = Self.house.appendingPathComponent("productions/bremen.reel")
        let data = try Data(contentsOf: url)
        var d = try ReelDraft(data: data)
        let n = d.scenes.count
        XCTAssertTrue(d.moveScene(from: 0, to: n - 1))
        XCTAssertTrue(d.moveScene(from: n - 1, to: 0))
        XCTAssertEqual(d.data, data, "moving there and back gives the same bytes")
        let last = try XCTUnwrap(d.duplicateScene(n - 1))
        XCTAssertTrue(d.removeScene(last))
        XCTAssertEqual(d.data, data, "a copy added at the end and removed gives the same bytes")
        let first = try XCTUnwrap(d.addScene(after: -1))
        XCTAssertEqual(first, 0)
        XCTAssertTrue(d.removeScene(0))
        XCTAssertEqual(d.data, data, "a scene added at the front and removed gives the same bytes")
    }

    // MARK: a new reel

    func testANewReelPassesTheCheckAndDraws() throws {
        let d = ReelDraft.newReel()
        XCTAssertEqual(d.title, "Untitled Reel")
        XCTAssertEqual(d.scenes.count, 1)
        XCTAssertEqual(d.scenes[0].frame, "street")
        XCTAssertEqual(d.scenes[0].time, "day")
        let top = try XCTUnwrap(JSONSerialization.jsonObject(with: d.data) as? [String: Any])
        XCTAssertEqual(top["format"] as? String, "staging/2")
        XCTAssertNil(top["catalogue"], "a new reel draws from the Mac's catalogues")
        let c = HouseReel.check(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.fallbacks, [])
        let r = try HouseReel(data: d.data, reelDir: FileManager.default.temporaryDirectory)
        XCTAssertNotNil(r.image(scene: 0, t: 0.5, width: 640))
        XCTAssertEqual(try ReelSource(data: d.data).data, d.data)
        XCTAssertTrue(String(decoding: d.data, as: UTF8.self).hasPrefix("{\n \"format\": \"staging/2\",\n \"title\": \"Untitled Reel\","))
    }

    func testANewReelSavedAndReopenedStillPassesAndPlays() throws {
        var d = ReelDraft.newReel(title: "Mine")
        _ = d.addScene(after: 0)
        let url = temp("mine.reel")
        try d.data.write(to: url)
        XCTAssertEqual(HouseReel.check(url.path).problems, [])
        let ids = try StageRunner.open(url.path)
        XCTAssertEqual(ids, ["scene-1", "scene-2"])
        XCTAssertNotNil(StageRunner.image(sceneIndex: 1, t: 0.5))
        XCTAssertEqual(try ReelDraft(data: try Data(contentsOf: url)).data, d.data)
    }

    // MARK: the Mac's catalogues

    func testAReelWithNoCatalogueUsesTheMacsCatalogues() throws {
        let saved = HouseReel.catalogues
        defer { HouseReel.catalogues = saved }
        let store = temp("store")
        let list = HouseReel.macCatalogues(resources: Self.house, store: store)
        XCTAssertEqual(list, [Self.house.appendingPathComponent("catalogue", isDirectory: true),
                              store.appendingPathComponent("Catalogue", isDirectory: true)],
                       "the bundled house stock first, then the pack store's, even before the store exists")
        XCTAssertEqual(HouseReel.macCatalogues(resources: nil, store: nil), [])

        let d = ReelDraft.newReel()
        XCTAssertTrue(String(decoding: d.data, as: UTF8.self).contains("\"use\": \"stock/settings/lamp-post\""))
        let dir = FileManager.default.temporaryDirectory
        HouseReel.catalogues = []
        XCTAssertTrue(HouseReel.check(data: d.data, reelDir: dir).problems.contains { $0.contains("not in the catalogue") },
                      "with no catalogues set, house stock isn't found (the old ht1-catalogues-unset)")
        HouseReel.catalogues = list
        XCTAssertEqual(HouseReel.check(data: d.data, reelDir: dir).problems, [], "with the Mac's catalogues, house stock is found")
    }

    func testTheAppSetsTheCataloguesInOnePlace() throws {
        let sources = Self.root.appendingPathComponent("Sources")
        var setters: [String] = []
        for name in try FileManager.default.contentsOfDirectory(atPath: sources.path) where name.hasSuffix(".swift") {
            let text = try String(contentsOf: sources.appendingPathComponent(name), encoding: .utf8)
            if text.contains("HouseReel.catalogues =") { setters.append(name) }
            if text.contains("HouseReel.catalogues = HouseReel.macCatalogues(") { XCTAssertEqual(name, "StagedApp.swift") }
        }
        XCTAssertEqual(setters, ["StagedApp.swift"], "the app sets HouseReel.catalogues once, at launch")
    }

    // MARK: reels in a pack or the app save as a copy

    func testReelsInAPackOrTheAppSaveOnlyAsACopy() throws {
        let pack = Self.root.appendingPathComponent("Resources/Packs/Street Scene.stagedreel/reels/abridged.reel")
        XCTAssertTrue(ReelDraft.savesAsCopy(pack, appBundle: nil), "a bundled pack's reel")
        let app = temp("Staged.app")
        let inApp = app.appendingPathComponent("Contents/Resources/productions/stock.reel")
        try FileManager.default.createDirectory(at: inApp.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("{}".utf8).write(to: inApp)
        XCTAssertTrue(ReelDraft.savesAsCopy(inApp, appBundle: app), "a reel inside the app")
        let link = temp("link.reel")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: pack)
        XCTAssertTrue(ReelDraft.savesAsCopy(link, appBundle: app), "a link into a pack counts as the pack")
        let mine = temp("mine.reel")
        try Data("{}".utf8).write(to: mine)
        XCTAssertFalse(ReelDraft.savesAsCopy(mine, appBundle: app), "a reel of your own saves in place")
        XCTAssertFalse(ReelDraft.savesAsCopy(app.deletingLastPathComponent().appendingPathComponent("Staged.app.reel"), appBundle: app),
                       "a name that only starts like the app's isn't inside it")
    }

    // MARK: staging/1

    func testAStaging1ReelIsRefusedWithAPlainLine() throws {
        for name in ["the-window.reel", "the-last-roll.reel", "the-cabin-on-the-cliff.reel"] {
            let data = try Data(contentsOf: Self.root.appendingPathComponent("Resources/\(name)"))
            XCTAssertThrowsError(try ReelDraft(data: data), name) { e in
                let m = (e as? ReelDraft.NotEditable)?.message ?? ""
                XCTAssertTrue(m.contains("staging/1") && m.contains("File ▸ Open…"), m)
            }
        }
        XCTAssertThrowsError(try ReelDraft(data: Data("[1]".utf8)))
        XCTAssertThrowsError(try ReelDraft(data: Data(#"{"format": "staging/2", "places": {"p": {}}, "scenes": []}"#.utf8)),
                             "staging/2 with no framed place isn't a house reel")
    }

    // MARK: problems point at scenes

    func testAProblemSelectsItsScene() throws {
        let d = try ReelDraft(data: Data(Self.handWritten.utf8))
        XCTAssertEqual(d.scene(forProblem: "scene b: \"x\" is not used here; it is ignored"), 1)
        XCTAssertEqual(d.scene(forProblem: "scene a piece 1: use \"x\" is not a catalogue path"), 0)
        XCTAssertEqual(d.scene(forProblem: "place flat: \"y\" is not used here"), 1)
        XCTAssertNil(d.scene(forProblem: "the reel has a field \"x-mine\" that is not used"))
        XCTAssertNil(d.scene(forProblem: "scene ab: no such scene"))
        XCTAssertEqual(d.scene(forProblem: "note: scene b actor x action 3: the text is split into 2 balloons"), 1, "a note points at its scene too")
    }

    // MARK: the live check

    func testTheLiveCheckRunsOffTheMainThreadAndTheNewestWins() throws {
        let delivered = DispatchQueue(label: "rm1.delivered")
        let started = DispatchSemaphore(value: 0), release = DispatchSemaphore(value: 0)
        var threads: [Bool] = []
        let lock = NSLock()
        let q = ReelCheckQueue(deliverOn: delivered) { data, dir in
            lock.lock(); threads.append(Thread.isMainThread); lock.unlock()
            if String(decoding: data, as: UTF8.self).contains("slow") { started.signal(); release.wait() }
            return HouseReel.checked(data: data, reelDir: dir)
        }
        var results: [ReelCheckQueue.Result] = []
        let got = expectation(description: "the newest result")
        let dir = FileManager.default.temporaryDirectory
        let slow = ReelDraft.newReel(title: "slow").data
        var bad = ReelDraft.newReel(title: "middle"); _ = bad.setTitle("middle")
        let middle = Data(String(decoding: bad.data, as: UTF8.self).replacingOccurrences(of: "\"day\"", with: "\"noon\"").utf8)
        let newest = ReelDraft.newReel(title: "newest").data
        q.submit(slow, reelDir: dir) { r in lock.lock(); results.append(r); lock.unlock() }
        started.wait()
        q.submit(middle, reelDir: dir) { r in lock.lock(); results.append(r); lock.unlock() }
        let g = q.submit(newest, reelDir: dir) { r in lock.lock(); results.append(r); lock.unlock(); got.fulfill() }
        release.signal()
        wait(for: [got], timeout: 30)
        delivered.sync {}
        lock.lock(); defer { lock.unlock() }
        XCTAssertEqual(results.map(\.generation), [g], "only the newest request's result arrives")
        XCTAssertEqual(results.first?.problems, [])
        XCTAssertEqual(threads.count, 2, "the replaced middle request never ran")
        XCTAssertEqual(threads, [false, false], "the check runs off the main thread")
    }

    func testTheLiveCheckReportsAProblemAndTheReelStillSaves() throws {
        var d = ReelDraft.newReel()
        let text = String(decoding: d.data, as: UTF8.self).replacingOccurrences(of: "\"place\": \"street\",\n", with: "\"place\": \"street\",\n   \"x-mine\": 1,\n")
        d = try ReelDraft(data: Data(text.utf8))
        let q = ReelCheckQueue(deliverOn: DispatchQueue(label: "rm1.check"))
        let got = expectation(description: "checked")
        var problems: [String] = []
        q.submit(d.data, reelDir: FileManager.default.temporaryDirectory) { r in problems = r.problems; got.fulfill() }
        wait(for: [got], timeout: 30)
        XCTAssertEqual(problems, ["scene scene-1: \"x-mine\" is not used here; it is ignored"])
        XCTAssertEqual(problems.first.flatMap { d.scene(forProblem: $0) }, 0)
        let url = temp("problem.reel")
        try d.data.write(to: url)
        XCTAssertEqual(try Data(contentsOf: url), d.data)
    }
}
