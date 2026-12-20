import XCTest
import CoreGraphics
@testable import StageCore

/// House reels (A6): `staging/2` reels with framed places, played through StageRunner. The test reels are in
/// Tests/house/reels/ and use the test catalogue; the bad reels are written to a temporary folder.
final class HouseReelTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static func path(_ n: String) -> String { reels.appendingPathComponent(n + ".reel").path }

    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.path(n)) }

    /// More than a few distinct pixels: the frame is not blank.
    func assertDrawn(_ img: CGImage?, _ what: String, file: StaticString = #filePath, line: UInt = #line) {
        guard let img else { return XCTFail("\(what): no image", file: file, line: line) }
        let ctx = HouseGoldenTests.bitmap(img.width, img.height)
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        let p = ctx.data!.assumingMemoryBound(to: UInt8.self)
        var seen = Set<UInt32>()
        for i in stride(from: 0, to: img.width * img.height * 4, by: 4 * 37) {
            seen.insert(UInt32(p[i]) << 16 | UInt32(p[i + 1]) << 8 | UInt32(p[i + 2]))
        }
        XCTAssertGreaterThan(seen.count, 5, "\(what) looks blank", file: file, line: line)
    }

    /// The actors' feet, as one box.
    func actorBox(_ f: HouseFrame) -> CGRect {
        f.marks.filter { $0.part.hasPrefix("foot") }.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
    }

    func testUseReelPlaysAndWalks() throws {
        let ids = try StageRunner.open(Self.path("use"))
        XCTAssertEqual(ids, ["map", "lane"])
        XCTAssertEqual(StageRunner.title(sceneIndex: 0), "The map")
        XCTAssertEqual(StageRunner.castProblems, [])
        XCTAssertEqual(StageRunner.duration(sceneIndex: 0), 6)
        XCTAssertEqual(StageRunner.timeline().total, 6 + 5)
        for i in 0..<2 {
            for t in [0.0, 1.5, 3.0, 4.9] { assertDrawn(StageRunner.image(sceneIndex: i, t: t), "scene \(i) t=\(t)") }
        }
        let img = StageRunner.image(sceneIndex: 0, t: 1)!
        XCTAssertEqual(img.width, 1280)       // the frame's own aspect at 1280 wide
        XCTAssertGreaterThan(img.height, 400)
        // a walking actor moves: the person (scene map) and the animal (scene lane)
        let r = try reel("use")
        let a = try r.houseFrame(scene: 0, t: 1), b = try r.houseFrame(scene: 0, t: 3)
        XCTAssertGreaterThan(actorBox(b).midX - actorBox(a).midX, 20)
        let c = try r.houseFrame(scene: 1, t: 4), d = try r.houseFrame(scene: 1, t: 4.9)
        XCTAssertNotEqual(actorBox(c), actorBox(d))
        XCTAssertEqual(StageRunner.licences, [])
        // reel time goes through the house reel too
        let f = StageRunner.frame(atReelTime: 7)
        XCTAssertEqual(f.scene, 1); assertDrawn(f.image, "reel time 7")
    }

    func testStagingOneOpenResetsHouse() throws {
        // a house reel with a problem, a fallback and a licence
        let top: [String: Any] = ["format": "staging/2", "catalogue": Self.reels.appendingPathComponent("licensed").path,
            "places": ["p": ["frame": "open"]],
            "scenes": [["id": "s", "place": "p",
                        "pieces": [["use": "test/settings/licensed-stone", "x": 400, "y": 1700], ["use": "test/settings/missing", "x": 1, "y": 1]],
                        "actors": ["a": ["use": "test/settings/licensed-stone"]], "start": ["a": [100, 1700]],
                        "actions": [["actor": "a", "verb": "stroll", "to": [200, 1700]]]]]]
        _ = try StageRunner.open(try tempFile(top))
        XCTAssertFalse(StageRunner.castProblems.isEmpty)
        XCTAssertTrue(StageRunner.fallbackLog.contains { $0.contains("stroll") })
        XCTAssertEqual(StageRunner.licences.count, 1)
        let one = HouseGoldenTests.house.deletingLastPathComponent().appendingPathComponent("reels/house-inside.reel").path
        _ = try StageRunner.open(one)
        XCTAssertFalse(StageRunner.castProblems.contains { $0.contains("missing") || $0.contains("licensed") })
        XCTAssertFalse(StageRunner.fallbackLog.contains { $0.contains("stroll") })
        XCTAssertEqual(StageRunner.licences, [])
        XCTAssertNotNil(StageRunner.image(sceneIndex: 0, t: 0.5))
    }

    func testHeldPropSitsAtTheHand() throws {
        let r = try reel("holds")
        let f = try r.houseFrame(scene: 0, t: 1)
        XCTAssertGreaterThan(f.marks.count, 10)
        // the same actors without their props: what is extra is the props, drawn last by each actor
        let bare = try writeReel(r: "holds", edit: { top in
            var sc = (top["scenes"] as! [[String: Any]])[0]
            var actors = sc["actors"] as! [String: [String: Any]]
            for k in actors.keys { actors[k]!["holds"] = nil }
            sc["actors"] = actors; top["scenes"] = [sc]
        })
        let g = try HouseReel(path: bare).houseFrame(scene: 0, t: 1)
        XCTAssertGreaterThan(f.marks.count, g.marks.count)
        // jim holds the map in his near hand: its marks are the ones that are in `f` and not at all in `g`
        func key(_ m: HouseMark) -> String { "\(m.part)|\(m.path.boundingBoxOfPath)" }
        let have = Set(g.marks.map(key))
        let extra = f.marks.filter { !have.contains(key($0)) && $0.part != "world" }
        XCTAssertFalse(extra.isEmpty)
        let jim = try HouseRigTests.recipe("treasure-island/cast/jim-hawkins")
        var pose = try HousePose(joints: ["arm-near": 75, "elbow-near": 20])
        pose.bob = 0
        let hp = try XCTUnwrap(HouseRig.handPoint(jim, side: .near, pose: pose))
        let left = HouseRig.span(jim).left
        let world = CGPoint(x: 500 + hp.x - left, y: 1780 + hp.y - jim.ground)
        // the map's marks (part "prop") cover the hand point
        let map = extra.filter { $0.part == "prop" }.map { $0.path.boundingBoxOfPath }
            .reduce(CGRect.null) { $0.union($1) }
        XCTAssertTrue(map.insetBy(dx: -3, dy: -3).contains(world), "hand \(world) not in the held map \(map)")
    }

    func testStandingOnAPieceHasTheFeetOnItsOutline() throws {
        let r = try reel("on")
        let f = try r.houseFrame(scene: 0, t: 1)
        // the couch's top body piece (418, 938, 164 by 34 in a 980-ground drawing) at x 560, y 1745: its top is at y 1703
        let top = 1745 + (938.0 - 980)
        let feet = f.marks.filter { $0.part.hasPrefix("foot") }.map { $0.path.boundingBoxOfPath.maxY }.max()!
        XCTAssertEqual(Double(feet), top + 2, accuracy: 3)
        assertDrawn(try XCTUnwrap(r.image(scene: 0, t: 1)), "on")
    }

    func testLicencesAreListed() throws {
        _ = try StageRunner.open(Self.path("licence"))
        XCTAssertEqual(StageRunner.licences.count, 1)
        XCTAssertTrue(StageRunner.licences[0].contains("Made-up test licence"))
        assertDrawn(StageRunner.image(sceneIndex: 0, t: 0.5), "licence")
    }

    /// A scene with no actions, from the inn-map items, adds nothing to HouseScene's own frame.
    func testReelPathAddsNothing() throws {
        let src = try JSONSerialization.jsonObject(with: Data(contentsOf: HouseGoldenTests.house.appendingPathComponent("scenes/treasure-island--inn-map.json"))) as! [String: Any]
        var sc = src["scene"] as! [String: Any]
        var items = sc["items"] as! [[String: Any]]
        var pieces: [[String: Any]] = [], actors: [String: Any] = [:], start: [String: Any] = [:]
        for (i, it) in items.enumerated() {
            if (it["use"] as! String).contains("/cast/") {
                var a: [String: Any] = ["use": it["use"]!]
                start["p\(i)"] = [it["x"]!, it["y"]!]
                a["layer"] = 0
                actors["p\(i)"] = a
                items[i] = ["use": it["use"]!, "x": it["x"]!, "y": it["y"]!]     // no pose, flip or holds: the reel has no actions
            } else { pieces.append(it) }
        }
        sc["items"] = items
        let place: [String: Any] = ["frame": sc["frame"]!, "time": sc["time"]!, "room": sc["room"]!]
        let reel: [String: Any] = ["format": "staging/2", "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
            "places": ["inn": place],
            "scenes": [["id": sc["id"]!, "place": "inn", "camera": sc["camera"]!, "pieces": pieces, "actors": actors, "start": start]]]
        let path = try tempFile(reel)
        let r = try HouseReel(path: path)
        XCTAssertEqual(r.problems, [])
        let a = try r.houseFrame(scene: 0, t: 0)
        let b = try HouseScene(json: ["format": "house-scene/1", "scene": sc]).render { try HouseRigTests.recipe($0) }
        XCTAssertEqual(a.size, b.size)
        func bytes(_ f: HouseFrame) -> [UInt8] {
            let c = HouseGoldenTests.bitmap(Int(f.size.width), Int(f.size.height)); f.draw(in: c)
            let n = c.bytesPerRow * c.height
            return Array(UnsafeBufferPointer(start: c.data!.assumingMemoryBound(to: UInt8.self), count: n))
        }
        XCTAssertTrue(bytes(a) == bytes(b), "the reel's frame differs from HouseScene's")
    }

    /// The outline is measured in device pixels: its ink across a known edge is about 2.8 px at scale 1, half at 0.5.
    func testPixelScaleScalesTheOutline() {
        let rect = CGPath(rect: CGRect(x: 20, y: 20, width: 60, height: 60), transform: nil)
        let mark = HouseMark(path: rect, paint: .fill(HouseRGB(r: 255, g: 255, b: 255), edge: HouseRGB(r: 255, g: 255, b: 255).darker(0.55)),
                             part: "x", source: nil)
        let f = HouseFrame(viewBox: CGRect(x: 0, y: 0, width: 100, height: 100), size: CGSize(width: 200, height: 200), marks: [mark])
        func ink(_ scale: CGFloat?) -> Double {
            let c = HouseGoldenTests.bitmap(200, 200)
            c.setFillColor(CGColor(gray: 1, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 200, height: 200))
            if let scale { f.draw(in: c, pixelScale: scale) } else { f.draw(in: c) }
            let p = c.data!.assumingMemoryBound(to: UInt8.self)
            let row = 100 * c.bytesPerRow
            // the left edge is at x = 40 px: add up the darkness (white 255, the edge 140) over the pixels round it
            return (20..<60).reduce(0.0) { $0 + (255 - Double(p[row + $1 * 4])) / (255 - 140) }
        }
        XCTAssertEqual(ink(nil), ink(1), accuracy: 1e-9)
        XCTAssertEqual(ink(1), 2.8, accuracy: 0.4)
        XCTAssertEqual(ink(0.5), 1.4, accuracy: 0.3)
    }

    // MARK: bad reels

    func tempFile(_ top: [String: Any]) throws -> String {
        try tempText(String(data: JSONSerialization.data(withJSONObject: top), encoding: .utf8)!)
    }
    func tempText(_ text: String) throws -> String {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("housereel-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        let p = d.appendingPathComponent("bad.reel")
        try text.write(to: p, atomically: true, encoding: .utf8)
        return p.path
    }
    func writeReel(r name: String, edit: (inout [String: Any]) -> Void) throws -> String {
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: Self.path(name)))) as! [String: Any]
        top["catalogue"] = HouseGoldenTests.house.appendingPathComponent("catalogue").path
        edit(&top)
        return try tempFile(top)
    }

    /// A one-scene reel: a table, and `edit` changes the scene or the reel.
    func bad(_ edit: (inout [String: Any]) -> Void, scene: (inout [String: Any]) -> Void = { _ in }) throws -> HouseReel? {
        var sc: [String: Any] = ["id": "s", "place": "p",
            "pieces": [["id": "table", "use": "treasure-island/interiors/inn-table", "x": 500, "y": 1745]],
            "actors": ["jim": ["use": "treasure-island/cast/jim-hawkins"]], "start": ["jim": [400, 1790]]]
        scene(&sc)
        var top: [String: Any] = ["format": "staging/2", "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
                                  "places": ["p": ["frame": "room", "time": "day"]], "scenes": [sc]]
        edit(&top)
        return try? HouseReel(path: try tempFile(top))
    }

    func testBadReelsAreRefusedOrReported() throws {
        // the reel still opens, and says what was wrong
        func report(_ r: HouseReel?, _ needle: String, _ why: String) {
            guard let r else { return XCTFail("\(why): the reel was refused, but should open with a problem reported") }
            XCTAssertTrue(r.problems.contains { $0.contains(needle) }, "\(why): \(r.problems)")
        }
        func piece(_ extra: [String: Any]) -> (inout [String: Any]) -> Void {
            { sc in sc["pieces"] = [["id": "t", "use": "treasure-island/interiors/inn-table", "x": 500, "y": 1745].merging(extra) { $1 }] }
        }
        func action(_ extra: [String: Any]) -> (inout [String: Any]) -> Void {
            { sc in sc["actions"] = [["actor": "jim", "verb": "walk", "to": [600, 1790]].merging(extra) { $1 }] }
        }
        // the table is the only piece; a bad one leaves it out and the actor still plays
        let base = try XCTUnwrap(bad({ _ in }))
        XCTAssertEqual(base.problems, [])
        XCTAssertNotNil(base.image(scene: 0, t: 0))

        XCTAssertNil(try bad({ ($0["places"] as! [String: Any]).isEmpty ? () : ($0["places"] = ["p": ["frame": "cellar"]]) }), "unknown frame: the only scene is left out")
        XCTAssertNil(try bad({ $0["places"] = ["p": ["frame": "room", "time": "teatime"]] }), "unknown time")
        for u in ["../x/y/z", "/etc/passwd", "Treasure-Island/interiors/inn-table", "treasure-island/interiors/nothing-here", "a/b", "a/b/c/d", "treasure-island/../interiors/inn-table"] {
            let r = try XCTUnwrap(bad({ _ in }, scene: piece(["use": u])))
            XCTAssertFalse(r.problems.isEmpty, u)
            XCTAssertNotNil(r.image(scene: 0, t: 0))
        }
        // a catalogue that doesn't exist: nothing can be drawn
        XCTAssertNil(try bad({ $0["catalogue"] = "/nonexistent-catalogue-folder" }))
        // holds on an animal, holds naming a missing drawing
        report(try bad({ _ in }, scene: { sc in
            sc["actors"] = ["bird": ["use": "treasure-island/animals/silver-s-parrot", "holds": ["use": "treasure-island/interiors/candle"]]]
            sc["start"] = ["bird": [400, 1790]] }), "cannot hold", "holds on an animal")
        report(try bad({ _ in }, scene: { sc in
            sc["actors"] = ["jim": ["use": "treasure-island/cast/jim-hawkins", "holds": ["use": "treasure-island/interiors/no-such-prop"]]] }), "not in the catalogue", "missing held drawing")
        // on naming a missing piece, start on a piece with no outline there
        report(try bad({ _ in }, scene: piece(["on": "ghost"])), "ghost", "on a missing piece")
        report(try bad({ _ in }, scene: { sc in sc["start"] = ["jim": ["on": "table", "x": 5000]] }), "stand on", "no outline at that x")
        report(try bad({ _ in }, scene: { sc in sc["start"] = ["jim": ["on": "ghost"]] }), "not in this scene", "start on a missing piece")
        // _pose in a reel
        report(try bad({ _ in }, scene: piece(["_pose": "x"])), "_pose", "_pose in a piece")
        report(try bad({ _ in }, scene: { sc in sc["actors"] = ["jim": ["use": "treasure-island/cast/jim-hawkins", "_pose": ["arm-near": 90]]] }), "_pose", "_pose in an actor")
        // an unknown pose name, and seconds out of range
        report(try bad({ _ in }, scene: action(["verb": "stand", "pose": "cartwheel"])), "pose", "unknown pose")
        for s in [4000, -1, 1e300, "NaN", "3"] as [Any] {
            report(try bad({ _ in }, scene: action(["seconds": s])), "seconds", "seconds \(s)")
        }
        let zero = try XCTUnwrap(try bad({ _ in }, scene: action(["seconds": 0])))
        XCTAssertEqual(zero.problems, [])          // 0 is allowed: the action takes no time
        report(try bad({ _ in }, scene: piece(["scale": 0])), "scale", "scale 0")
        report(try bad({ _ in }, scene: piece(["scale": 1e-300])), "scale", "tiny scale")
        report(try bad({ _ in }, scene: piece(["scale": 101])), "scale", "huge scale")
        report(try bad({ top in top["needs"] = "one" }), "needs", "needs as a word")
        XCTAssertEqual(try XCTUnwrap(bad({ top in top["needs"] = "1.0" })).problems, [])
        XCTAssertNil(try bad({ $0["places"] = ["p": ["frame": 7]] }), "frame that is not text")
        XCTAssertNil(try bad({ $0["places"] = ["p": ["frame": "room", "time": 5]] }), "time that is not text")
        // two scenes with one id; an actor who isn't in the cast
        let two = try XCTUnwrap(bad({ top in top["scenes"] = [(top["scenes"] as! [Any])[0], (top["scenes"] as! [Any])[0]] }))
        XCTAssertEqual(two.sceneCount, 1); report(two, "used by another scene", "duplicate id")
        report(try bad({ _ in }, scene: action(["actor": "nobody"])), "nobody", "action by a stranger")
        // a licence of the wrong type, in a drawing
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("housecat-\(UUID().uuidString)/recipes/test/settings")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        let src = Self.reels.appendingPathComponent("licensed/recipes/test/settings/licensed-stone.json")
        var rec = try JSONSerialization.jsonObject(with: Data(contentsOf: src)) as! [String: Any]
        rec["licence"] = 42
        try JSONSerialization.data(withJSONObject: rec).write(to: dir.appendingPathComponent("stone.json"))
        let cat = dir.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().path
        let lic = try bad({ $0["catalogue"] = cat }, scene: { sc in sc["pieces"] = [["use": "test/settings/stone", "x": 500, "y": 1745]] })
        XCTAssertNil(lic, "the only drawing is refused, so the scene has nothing to draw")
        XCTAssertThrowsError(try HouseRecipe(json: rec))
        rec["licence"] = ["a": "Credit one", "b": "Terms two", "n": 3]
        XCTAssertEqual(try HouseRecipe(json: rec).licence, "Credit one; Terms two")
        rec["licence"] = nil
        XCTAssertNil(try HouseRecipe(json: rec).licence)
    }

    // MARK: hostile reels

    func testFloodsAreCapped() throws {
        // 600 pieces, all with a bad scale: 500 are read, the problems are capped and counted
        let pieces = (0..<600).map { ["id": "p\($0)", "use": "treasure-island/interiors/inn-table", "x": 1, "y": 1, "scale": -1] as [String: Any] }
        let r = try XCTUnwrap(bad({ _ in }, scene: { $0["pieces"] = pieces }))
        XCTAssertLessThanOrEqual(r.problems.count, HouseReel.maxProblems + 1)
        XCTAssertTrue(r.problems.last!.hasPrefix("and ") && r.problems.last!.hasSuffix("more problem(s)"), r.problems.last ?? "")
        // 41 scenes of 500 pieces is more than 20,000 items: the reel is refused
        let table: [String: Any] = ["use": "treasure-island/interiors/inn-table", "x": 500, "y": 1745]
        let many = (0..<41).map { ["id": "s\($0)", "place": "p", "pieces": Array(repeating: table, count: 500)] as [String: Any] }
        XCTAssertThrowsError(try HouseReel(path: try tempFile(["format": "staging/2", "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
                                                              "places": ["p": ["frame": "open"]], "scenes": many])))
        // start entries and fit names beyond the cap are ignored
        let starts = Dictionary(uniqueKeysWithValues: (0..<700).map { ("ghost\($0)", [1, 1] as [Int]) })
        let st = try XCTUnwrap(bad({ _ in }, scene: { $0["start"] = starts.merging(["jim": [400, 1790]]) { $1 } }))
        XCTAssertLessThanOrEqual(st.problems.count, HouseReel.maxProblems + 1)
        let fit = (0..<700).map { "ghost\($0)" } + ["table"]
        let ft = try XCTUnwrap(bad({ _ in }, scene: { $0["camera"] = ["fit": fit] }))
        XCTAssertLessThanOrEqual(ft.problems.count, HouseReel.maxProblems + 1)
    }

    func testSymlinksAndSpecialFilesAreRefused() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("housesym-\(UUID().uuidString)")
        let outside = root.appendingPathComponent("outside"), cat = root.appendingPathComponent("cat/recipes/test/settings")
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        try fm.createDirectory(at: cat, withIntermediateDirectories: true)
        let good = try Data(contentsOf: Self.reels.appendingPathComponent("licensed/recipes/test/settings/licensed-stone.json"))
        try good.write(to: outside.appendingPathComponent("real.json"))
        try good.write(to: cat.appendingPathComponent("plain.json"))
        try fm.createSymbolicLink(at: cat.appendingPathComponent("escape.json"), withDestinationURL: outside.appendingPathComponent("real.json"))
        try fm.createSymbolicLink(at: cat.appendingPathComponent("inside.json"), withDestinationURL: cat.appendingPathComponent("plain.json"))
        XCTAssertEqual(mkfifo(outside.appendingPathComponent("pipe").path, 0o600), 0)
        try fm.createSymbolicLink(at: cat.appendingPathComponent("fifo.json"), withDestinationURL: outside.appendingPathComponent("pipe"))
        try Data(count: HouseRecipe.maxBytes + 1000).write(to: cat.appendingPathComponent("huge.json"))
        try fm.createSymbolicLink(at: cat.appendingPathComponent("hugelink.json"), withDestinationURL: cat.appendingPathComponent("huge.json"))
        let catalogue = root.appendingPathComponent("cat").path
        func drawn(_ name: String) throws -> HouseReel? {
            try bad({ $0["catalogue"] = catalogue }, scene: { sc in
                sc["pieces"] = [["use": "test/settings/\(name)", "x": 400, "y": 1700]]; sc["actors"] = [:]; sc["start"] = [:] })
        }
        XCTAssertNotNil(try drawn("plain"))
        XCTAssertNotNil(try drawn("inside"), "a link that stays inside the catalogue is fine")
        for n in ["escape", "fifo", "huge", "hugelink"] { XCTAssertNil(try drawn(n), "\(n) must be refused (and must not hang)") }
        // a symlinked reel over 5 MB, and a symlinked reel that is a FIFO
        let big = outside.appendingPathComponent("big.reel")
        try Data(repeating: 0x20, count: HouseReel.maxBytes + 10).write(to: big)
        let link = root.appendingPathComponent("link.reel")
        try fm.createSymbolicLink(at: link, withDestinationURL: big)
        XCTAssertThrowsError(try HouseReel(path: link.path))
        let pl = root.appendingPathComponent("pipe.reel")
        try fm.createSymbolicLink(at: pl, withDestinationURL: outside.appendingPathComponent("pipe"))
        XCTAssertThrowsError(try HouseReel(path: pl.path))
        XCTAssertFalse(HouseReel.peekIsHouseReel(pl.path))
    }

    /// 500 scenes of 40 items (the reel-wide cap binds exactly): StageRunner.open stays cheap.
    func testOpenIsCheapForABigReel() throws {
        let pieces = (0..<39).map { ["use": "treasure-island/interiors/inn-table", "x": 100 + $0 * 20, "y": 1745] as [String: Any] }
        let scenes = (0..<500).map { ["id": "s\($0)", "place": "p", "pieces": pieces,
            "actors": ["jim": ["use": "treasure-island/cast/jim-hawkins"]], "start": ["jim": [400, 1790]],
            "actions": [["actor": "jim", "verb": "walk", "to": [700, 1790]]]] as [String: Any] }
        let path = try tempFile(["format": "staging/2", "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
                                 "places": ["p": ["frame": "room", "time": "dim"]], "scenes": scenes])
        let t0 = Date()
        let ids = try StageRunner.open(path)
        let took = Date().timeIntervalSince(t0)
        print("HOUSE-REEL open of 500 scenes x 40 items: \(took) s")
        XCTAssertEqual(ids.count, 500)
        XCTAssertLessThan(took, 5)
    }

    func testReferenceAndCheckRouteHouseReels() throws {
        let md = StageReference.markdown()
        XCTAssertTrue(md.contains("### House reels (`staging/2`)"))
        XCTAssertTrue(md.contains("`room`") && md.contains("`plead`"))
        let c = StageReference.check(Self.path("use"))
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.scenes, 2)
        XCTAssertEqual(Set(HouseReel.times), HouseScene.times)
        let broken = try tempFile(["format": "staging/2", "places": ["p": ["frame": "room"]], "scenes": [[String: Any]]()])
        XCTAssertFalse(StageReference.check(broken).problems.isEmpty)
    }
}
