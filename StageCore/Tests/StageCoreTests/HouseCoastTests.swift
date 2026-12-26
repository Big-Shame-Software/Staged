import XCTest
import CoreGraphics
@testable import StageCore

/// A ride down a slope in house reels (SL1, D-0068): a vehicle `coast`s down a slope's line (a piece's `slope` block,
/// or a written line), speeding up, then coming to rest (`rest`) or still going as the scene cuts away (`cut`); its
/// riders sit on it (the house sit pose), turned with it to the slope's slant. The scenes are `sl1-coast` and
/// `sl1-problems` in Tests/house/reels/, with the Snow Queen's little sled and Plan 9's cemetery hill.
final class HouseCoastTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static let line: [CGPoint] = [[1150, 1353], [1260, 1353], [1300, 1371], [1340, 1405], [1380, 1424], [1460, 1456], [1540, 1500],
                                  [1620, 1539], [1680, 1595], [1710, 1660], [1740, 1696], [1820, 1700]]
        .map { CGPoint(x: $0[0], y: $0[1]) }
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func plan(_ r: HouseReel, _ id: String) -> HouseReel.Plan { r.plans[scene(r, id)] }
    func actor(_ r: HouseReel, _ s: String, _ name: String) -> HouseReel.Actor { plan(r, s).actors.first { $0.name == name }! }
    func run(_ a: HouseReel.Actor) -> HouseCoast.Run { a.segs.first { $0.walk && $0.coast != nil }!.coast! }
    func item(_ p: HouseReel.Plan, _ a: HouseReel.Actor, _ t: Double) -> [String: Any] { HouseReel.frameItems(p, t: t)[a.index] }
    static let sit: HousePose = try! HousePose(named: "sit")

    // MARK: 1. the speed

    func testTheRunSpeedsUpThenComesToRestOrKeepsGoing() {
        // cut: distance ∝ time², speeding up the whole way
        for k in 0...20 { let u = Double(k) / 20; XCTAssertEqual(HouseCoast.share(u, cut: true), CGFloat(u * u), accuracy: 1e-12) }
        // rest: speeding up for three quarters of the time, then slowing to a stop, the speed continuous
        let f = { (u: Double) in Double(HouseCoast.share(u, cut: false)) }
        XCTAssertEqual(f(0), 0); XCTAssertEqual(f(1), 1, accuracy: 1e-12)
        let h = 1e-6, r = HouseCoast.restShare
        XCTAssertEqual((f(r) - f(r - h)) / h, (f(r + h) - f(r)) / h, accuracy: 1e-4, "no jolt where speeding up meets slowing down")
        XCTAssertEqual((f(1) - f(1 - h)) / h, 0, accuracy: 1e-4, "at rest at the end")
        XCTAssertEqual((f(h) - f(0)) / h, 0, accuracy: 1e-4, "from rest at the start")
        var last = 0.0, lastSpeed = 0.0
        for k in 1...400 {
            let u = Double(k) / 400, v = f(u), speed = v - last
            XCTAssertGreaterThan(v, last, "always moving forward, u \(u)")
            if u <= r { XCTAssertGreaterThan(speed, lastSpeed - 1e-12, "speeding up, u \(u)") } else { XCTAssertLessThan(speed, lastSpeed + 1e-12, "slowing, u \(u)") }
            last = v; lastSpeed = speed
        }
    }

    // MARK: 2. the path

    func testTheSledRunsAlongTheLineFromWhereItStartsToTheFoot() throws {
        let r = try reel("sl1-coast")
        XCTAssertEqual(r.problems, [])
        let s = actor(r, "rest", "sled"), rn = run(s)
        let line = try XCTUnwrap(HouseCoast.Line(Self.line))
        XCTAssertEqual(rn.line, line)
        XCTAssertEqual(rn.t0, 0); XCTAssertEqual(rn.t1, 5)
        XCTAssertEqual(rn.s0, 0, accuracy: 1e-9, "the start is the top")
        XCTAssertEqual(rn.s1, line.length, accuracy: 1e-9, "no to: the foot")
        XCTAssertTrue(rn.right)
        for k in 0...50 {
            let t = 5.0 * Double(k) / 50
            let p = HouseReel.state(s, t).pos
            let mid = CGPoint(x: p.x + s.width / 2, y: p.y)
            let want = line.point(line.length * HouseCoast.share(t / 5, cut: false))
            XCTAssertEqual(mid.x, want.x, accuracy: 1e-6, "t \(t)")
            XCTAssertEqual(mid.y, want.y, accuracy: 1e-6, "t \(t): the runners' middle is on the line")
            XCTAssertLessThan(line.nearest(mid).off, 1e-6)
        }
        XCTAssertEqual(HouseReel.state(s, 0).pos.x + s.width / 2, 1150, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(s, 5).pos.x + s.width / 2, 1820, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(s, 5).pos.y, 1700, accuracy: 1e-9)
        XCTAssertNil(HouseReel.state(s, 2).pose, "a sled has no pose")
    }

    func testTheSledTurnsToTheSlopeAndTheFrameKeepsOneSize() throws {
        let r = try reel("sl1-coast")
        let p = plan(r, "rest"), s = actor(r, "rest", "sled"), rn = run(s)
        let line = rn.line
        for k in 0...20 {
            let t = 5.0 * Double(k) / 20, g = rn.at(t)
            // the slant is the line's across the sled's length there
            let sAt = line.length * HouseCoast.share(t / 5, cut: false)
            let a = line.point(sAt - s.width / 2), b = line.point(sAt + s.width / 2)
            XCTAssertEqual(g.angle, atan2(b.y - a.y, b.x - a.x) * 180 / .pi, accuracy: 1e-9)
            XCTAssertGreaterThanOrEqual(g.angle, 0, "downhill to the right: turned clockwise, the front (right) lower; level on the hill's flat top")
            let it = item(p, s, t)
            XCTAssertEqual(it["_tilt"] as? Double ?? 0, Double(g.angle), accuracy: 1e-9)
            XCTAssertEqual(it["_pivot"] as? [Double], g.angle == 0 ? nil : [Double(g.anchor.x), Double(g.anchor.y)], "a pivot only when turned")
        }
        XCTAssertGreaterThan(rn.at(3).angle, 20, "turned down the hill's side")
        let v0 = try HouseReel.render(p, t: 0, recipes: r.recipes, layoutOnly: true).viewBox
        for k in 1...20 {
            let t = p.duration * Double(k) / 20
            XCTAssertEqual(try HouseReel.render(p, t: t, recipes: r.recipes, layoutOnly: true).viewBox, v0, "t \(t)")
        }
        // the turned drawing: the sled's marks lie along the slope, the right end lower than the left
        let f = try HouseReel.render(p, t: 2.5, recipes: r.recipes)
        let x0 = HouseReel.state(s, 2.5).pos.x
        let boxes = f.marks.map { $0.path.boundingBoxOfPath }.filter { $0.minX >= x0 - 20 && $0.maxX <= x0 + s.width + 20 && $0.height < 80 }
        XCTAssertFalse(boxes.isEmpty)
    }

    // MARK: 3. the riders

    func testTheRidersSitOnTheSledTurnedWithIt() throws {
        let r = try reel("sl1-coast")
        let p = plan(r, "rest"), s = actor(r, "rest", "sled"), rn = run(s)
        XCTAssertEqual(rn.riders.map { p.actors[$0].name }, ["kai", "gerda"], "front first")
        let topH = HouseCoast.topHeight(s.recipe, variants: s.variants) * s.scale
        for (k, name) in ["kai", "gerda"].enumerated() {
            let a = actor(r, "rest", name)
            let th = try XCTUnwrap(HouseCoast.thighHeight(a.recipe, variants: a.variants)) * a.scale
            let d = HouseCoast.seatOffsets(2, width: s.width)[k]
            for i in 0...40 {
                let t = 5.0 * Double(i) / 40
                let st = HouseReel.state(a, t), g = rn.at(t)
                XCTAssertEqual(st.pose, .person(Self.sit), "\(name) t \(t): seated")
                XCTAssertFalse(st.flip, "\(name) faces the way the sled goes")
                // before the turn: the hip over its seat, the thigh's underside on the sled's top
                XCTAssertEqual(st.pos.x + a.hipL, g.anchor.x + d, accuracy: 1e-6, "\(name) t \(t)")
                XCTAssertEqual(st.pos.y - th, g.anchor.y - topH, accuracy: 1e-6, "\(name) t \(t)")
                // turned with the sled, about the same point, and drawn over it
                let it = item(p, a, t), si = item(p, s, t)
                XCTAssertEqual(it["_tilt"] as? Double ?? 0, si["_tilt"] as? Double ?? 0, accuracy: 1e-12)
                XCTAssertEqual(it["_pivot"] as? [Double], si["_pivot"] as? [Double])
                XCTAssertGreaterThan(it["layer"] as? Double ?? 0, si["layer"] as? Double ?? 0, "\(name) is drawn over the sled")
            }
        }
        XCTAssertGreaterThan(HouseCoast.seatOffsets(2, width: s.width)[0], 0, "Kai sits toward the front")
        // drawn: each rider's marks are over the sled, not left behind on the hill
        let f = try HouseReel.render(p, t: 3, recipes: r.recipes)
        let x0 = HouseReel.state(s, 3).pos.x
        let near = f.marks.filter { $0.part.hasPrefix("leg") }.map { $0.path.boundingBoxOfPath }
            .filter { $0.midX > x0 - 40 && $0.midX < x0 + s.width + 40 }
        XCTAssertGreaterThanOrEqual(near.count, 4, "both riders' legs are on the sled")
    }

    func testTheEndHoldsStillAndARiderGetsOffToWalk() throws {
        let r = try reel("sl1-coast")
        let p = plan(r, "rest"), s = actor(r, "rest", "sled")
        let end = HouseReel.state(s, 5)
        let tilt5 = item(p, s, 5)["_tilt"] as? Double
        for t in stride(from: 5.0, through: p.duration, by: 0.25) {
            XCTAssertEqual(HouseReel.state(s, t).pos, end.pos, "t \(t): the sled holds still")
            XCTAssertEqual(item(p, s, t)["_tilt"] as? Double, tilt5, "t \(t): still turned as the slope is there")
        }
        // Gerda has no actions: seated on it to the end of the scene
        let g = actor(r, "rest", "gerda"), g5 = HouseReel.state(g, 5)
        for t in stride(from: 5.0, through: p.duration, by: 0.25) {
            XCTAssertEqual(HouseReel.state(g, t).pos, g5.pos); XCTAssertEqual(HouseReel.state(g, t).pose, .person(Self.sit))
        }
        // Kai: seated through the wait and the say, then stands up where the sled stopped and walks
        let k = actor(r, "rest", "kai")
        let say = try XCTUnwrap(p.balloons.first { $0.text == "Again!" })
        XCTAssertEqual(say.t0, 5, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(k, say.t0 + 0.5).pose, .person(Self.sit), "seated while speaking")
        XCTAssertEqual(HouseReel.state(k, say.t0 + 0.5).pos, HouseReel.state(k, 5).pos)
        let walk = try XCTUnwrap(k.segs.first { $0.walk && $0.coast == nil })
        XCTAssertNil(item(p, k, walk.t0 + 0.1)["_tilt"], "off the sled: not turned")
        XCTAssertEqual(HouseReel.state(k, p.duration).pos, CGPoint(x: 1700, y: 1700))
        XCTAssertEqual(walk.t1, p.duration, accuracy: 1e-9)
    }

    /// A one-scene reel written to a temporary folder: the little sled at `sled`, Kai and Gerda, these actions.
    func generated(_ actions: [[String: Any]], sled: [CGFloat], riders: [String: [CGFloat]] = [:], layer: Int = 0) throws -> HouseReel {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sl1-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        var actors: [String: Any] = ["sled": ["use": "snow-queen/settings/little-sled", "scale": 1.6, "layer": layer]]
        var start: [String: Any] = ["sled": sled.map(Double.init)]
        for (n, at) in riders { actors[n] = ["use": "snow-queen/cast/\(n)"]; start[n] = at.map(Double.init) }
        let reel: [String: Any] = ["format": "staging/2", "title": "t", "credit": "t", "needs": "1.0",
            "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
            "places": ["hill": ["frame": "open", "time": "day", "env": ["snow": true]]],
            "scenes": [["id": "g", "place": "hill", "camera": ["x": 0, "y": 1000, "w": 1800],
                        "actors": actors, "start": start, "actions": actions]]]
        let path = dir.appendingPathComponent("g.reel")
        try JSONSerialization.data(withJSONObject: reel).write(to: path)
        return try HouseReel(path: path.path)
    }

    /// The marks one item of a plan draws at t, every other item left out.
    func marks(_ r: HouseReel, _ p: HouseReel.Plan, only index: Int, _ t: Double) throws -> [HouseMark] {
        func draw(_ keep: Int?) throws -> [HouseMark] {
            var sc = p.template
            var items = HouseReel.frameItems(p, t: t)
            for i in items.indices where i != keep { items[i]["_hidden"] = HouseHiddenItem() }
            sc.items = items
            return try sc.render({ k in r.recipes[k]! }).marks
        }
        // the item's own marks: what the frame draws with it and not without it (the background before, the frame's
        // header after, are the same either way)
        let bare = try draw(nil), all = try draw(index)
        func same(_ a: HouseMark, _ b: HouseMark) -> Bool { a.path.boundingBoxOfPath == b.path.boundingBoxOfPath && a.part == b.part }
        var head = 0
        while head < bare.count, same(bare[head], all[head]) { head += 1 }
        var tail = 0
        while tail < bare.count - head, same(bare[bare.count - 1 - tail], all[all.count - 1 - tail]) { tail += 1 }
        return Array(all[head..<(all.count - tail)])
    }

    func testDrawnTheThighRestsOnTheSledsTop() throws {
        // a near-level line, so the turn is a few hundredths of a degree: what is drawn shows where the riders sit
        let r = try generated([["actor": "sled", "verb": "coast", "down": [[400, 1500], [1500, 1501]], "riders": ["kai", "gerda"], "seconds": 4]],
                              sled: [317, 1500], riders: ["kai": [420, 1500], "gerda": [380, 1500]])
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], s = p.actors.first { $0.name == "sled" }!
        for t in [0.0, 2, 4] {
            let x0 = HouseReel.state(s, t).pos.x
            let sled = try marks(r, p, only: s.index, t).map { $0.path.boundingBoxOfPath }
            let top = try XCTUnwrap(sled.map(\.minY).min())
            XCTAssertEqual(try XCTUnwrap(sled.map(\.maxY).max()), HouseReel.state(s, t).pos.y, accuracy: 2.5, "t \(t): the sled stands on the line")
            for name in ["kai", "gerda"] {
                let a = p.actors.first { $0.name == name }!
                let body = try marks(r, p, only: a.index, t).map { $0.path.boundingBoxOfPath }
                let lowest = try XCTUnwrap(body.map(\.maxY).max()), highest = try XCTUnwrap(body.map(\.minY).min())
                // over the sled, sitting on it: its top within the seated figure, the figure not floating above it
                let mid = (try XCTUnwrap(body.map(\.minX).min()) + (try XCTUnwrap(body.map(\.maxX).max()))) / 2
                XCTAssertTrue(mid > x0 && mid < x0 + s.width, "\(name) t \(t): over the sled")
                XCTAssertGreaterThan(lowest, top, "\(name) t \(t): reaches down past the sled's top (sitting on it, legs over its front)")
                XCTAssertLessThan(highest, top - 40, "\(name) t \(t): the body is above the sled")
            }
            // the thighs: of all a rider's marks, the ones near the sled's top; the seat rests within a thigh's width of it
            let k = p.actors.first { $0.name == "kai" }!
            let legs = try marks(r, p, only: k.index, t).filter { $0.part.hasPrefix("leg") || $0.part.hasPrefix("garment-leg") }.map { $0.path.boundingBoxOfPath }
            // the thighs lie level across the sled (wider than tall); the seat rests on the sled's top
            let thighs = legs.filter { $0.width > 2 * $0.height && $0.width > 20 }
            XCTAssertFalse(thighs.isEmpty, "t \(t): Kai's thighs lie across the sled")
            for th in thighs { XCTAssertEqual(th.maxY, top, accuracy: 4, "t \(t): a thigh's underside is on the sled's top") }
        }
    }

    func testARunDownToTheLeft() throws {
        let r = try generated([["actor": "sled", "verb": "coast", "down": [[1400, 1400], [400, 1600]], "riders": ["kai"], "seconds": 4]],
                              sled: [1316.8, 1400], riders: ["kai": [1300, 1400]], layer: 1)
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], s = p.actors.first { $0.name == "sled" }!, k = p.actors.first { $0.name == "kai" }!, rn = run(s)
        XCTAssertFalse(rn.right)
        let d = HouseCoast.seatOffsets(1, width: s.width)[0]
        for t in [0.5, 2, 3.5] {
            let g = rn.at(t), st = HouseReel.state(s, t), kt = HouseReel.state(k, t)
            XCTAssertTrue(st.flip, "the sled (drawn facing right) is flipped to go left")
            XCTAssertTrue(kt.flip, "Kai faces left, the way it goes")
            XCTAssertLessThan(g.angle, 0, "down to the left: turned anticlockwise, the left end lower")
            XCTAssertEqual(g.angle, atan2(-200, 1000) * 180 / .pi, accuracy: 1e-6, "a straight line: its own slant")
            XCTAssertEqual(kt.pos.x + k.hipR, g.anchor.x - d, accuracy: 1e-6, "the seat counted toward the front, which is the left")
            XCTAssertLessThan(st.pos.x, 1316.8 - 1, "it has moved left by \(t)")
        }
        XCTAssertEqual(HouseReel.state(s, 4).pos.x + s.width / 2, 400, accuracy: 1e-6)
        // two riders: the front one is the one farther left
        let two = try generated([["actor": "sled", "verb": "coast", "down": [[1400, 1400], [400, 1600]], "riders": ["kai", "gerda"], "seconds": 4]],
                                sled: [1316.8, 1400], riders: ["kai": [1300, 1400], "gerda": [1340, 1400]])
        let p2 = two.plans[0]
        let kx = HouseReel.state(p2.actors.first { $0.name == "kai" }!, 2).pos.x, gx = HouseReel.state(p2.actors.first { $0.name == "gerda" }!, 2).pos.x
        XCTAssertLessThan(kx, gx - 20, "Kai, named first, sits at the front")
    }

    func testOneWaitOverTwoRunsRidesBoth() throws {
        // the review's case: the sled runs twice and a rider's one wait spans both
        let line: [[Double]] = [[400, 1400], [1500, 1600]]
        let r = try generated([["actor": "sled", "verb": "coast", "down": line, "riders": ["kai"], "to": 900, "seconds": 3],
                               ["actor": "sled", "verb": "stand", "seconds": 1],
                               ["actor": "sled", "verb": "coast", "down": line, "riders": ["kai"], "seconds": 4],
                               ["actor": "kai", "verb": "stand", "seconds": 10]],
                              sled: [316.8, 1400], riders: ["kai": [420, 1400]])
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], s = p.actors.first { $0.name == "sled" }!, k = p.actors.first { $0.name == "kai" }!
        let runs = s.segs.compactMap { $0.walk ? $0.coast : nil }
        XCTAssertEqual(runs.count, 2)
        for t in stride(from: 0.0, through: 10, by: 0.25) {
            let g = (t < runs[1].t0 ? runs[0] : runs[1]).at(t)
            let d = HouseCoast.seatOffsets(1, width: s.width)[0]
            XCTAssertEqual(HouseReel.state(k, t).pos.x + k.hipL, g.anchor.x + d, accuracy: 1e-6, "t \(t): Kai is on the sled")
            XCTAssertEqual(HouseReel.state(k, t).pose, .person(Self.sit))
        }
    }

    // MARK: 4. the cut

    func testACutEndsTheSceneStillGoing() throws {
        let r = try reel("sl1-coast")
        let p = plan(r, "cut"), s = actor(r, "cut", "sled"), rn = run(s)
        XCTAssertTrue(rn.cut)
        XCTAssertEqual(p.duration, rn.t1, accuracy: 1e-9, "the coast is the last thing in the scene: it ends there")
        XCTAssertEqual(HouseReel.state(s, 3).pos.x + s.width / 2, 1600, accuracy: 1e-6, "to: the x it ends at")
        // still speeding up on the last frame: the last tenth of a second covers the most ground
        func at(_ t: Double) -> CGPoint { HouseReel.state(s, t).pos }
        let last = hypot(at(3).x - at(2.9).x, at(3).y - at(2.9).y), before = hypot(at(2.9).x - at(2.8).x, at(2.9).y - at(2.8).y)
        XCTAssertGreaterThan(last, before)
        XCTAssertGreaterThan(last, 0)
        // no other house reel has a coast: their drawing and playback are unchanged
        XCTAssertEqual(HouseCoastTests.coasting(in: "sl1-coast"), 2)
    }

    // MARK: 5. a piece's slope

    func testAPiecesSlopeIsPlacedAsThePieceIs() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sl1-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: dir) }
        let cat = HouseGoldenTests.house.appendingPathComponent("catalogue/recipes")
        let rec = dir.appendingPathComponent("catalogue/recipes")
        for u in ["snow-queen/settings/little-sled", "snow-queen/cast/kai", "snow-queen/cast/gerda"] {
            let to = rec.appendingPathComponent(u + ".json")
            try FileManager.default.createDirectory(at: to.deletingLastPathComponent(), withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: cat.appendingPathComponent(u + ".json"), to: to)
        }
        // the hill with a slope block: the written line, back in canvas units for the piece at x -300, y 1700, scale 2.2
        var hills = try JSONSerialization.jsonObject(with: Data(contentsOf: cat.appendingPathComponent("plan-9/settings/cemetery-hill.json"))) as! [String: Any]
        let hr = try HouseRecipe(json: hills), sp = HouseRig.span(hr)
        hills["slope"] = ["line": Self.line.map { [Double(($0.x + 300) / 2.2 + sp.left), Double(($0.y - 1700) / 2.2 + hr.ground)] }]
        let hp = rec.appendingPathComponent("sl1/settings/hill.json")
        try FileManager.default.createDirectory(at: hp.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONSerialization.data(withJSONObject: hills).write(to: hp)
        XCTAssertEqual(try HouseRecipe(json: hills).slope?.count, Self.line.count)
        // the test reel's rest scene, with down naming the piece
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.reels.appendingPathComponent("sl1-coast.reel"))) as! [String: Any]
        var scenes = top["scenes"] as! [[String: Any]]
        var sc = scenes[0]
        var pieces = sc["pieces"] as! [[String: Any]]
        pieces[0]["use"] = "sl1/settings/hill"
        sc["pieces"] = pieces
        var acts = sc["actions"] as! [[String: Any]]
        acts[0]["down"] = "hill"
        sc["actions"] = acts
        var actors = sc["actors"] as! [String: Any]
        actors["sled"] = ["use": "snow-queen/settings/little-sled", "scale": 1.6]       // no layer: the slope's piece sets it
        sc["actors"] = actors
        // and the same mirrored: the piece flipped, the sled starting at the mirrored top
        var flipped = sc
        flipped["id"] = "flipped"
        var fp = pieces
        fp[0]["flip"] = true
        flipped["pieces"] = fp
        scenes = [sc, flipped]
        top["scenes"] = scenes
        top["catalogue"] = dir.appendingPathComponent("catalogue").path
        let path = dir.appendingPathComponent("hill.reel")
        try JSONSerialization.data(withJSONObject: top).write(to: path)
        let r = try HouseReel(path: path.path)
        XCTAssertEqual(r.problems, [])
        let written = try reel("sl1-coast")
        let a = run(actor(r, "rest", "sled")), b = run(actor(written, "rest", "sled"))
        XCTAssertEqual(a.line.points.count, b.line.points.count)
        for (p, q) in zip(a.line.points, b.line.points) { XCTAssertEqual(p.x, q.x, accuracy: 1e-6); XCTAssertEqual(p.y, q.y, accuracy: 1e-6) }
        XCTAssertEqual(a.layer, 0.5, "drawn in front of its slope's piece (layer 0)")
        for t in [0.0, 1.3, 2.5, 4.9, 5] { XCTAssertEqual(HouseReel.state(actor(r, "rest", "sled"), t).pos.y, HouseReel.state(actor(written, "rest", "sled"), t).pos.y, accuracy: 1e-6) }
        // flipped: the line mirrored across the piece's span, so it now runs down to the left
        let f = run(actor(r, "flipped", "sled"))
        let pc = plan(r, "flipped").template.items[0]
        let x0 = CGFloat((pc["x"] as! NSNumber).doubleValue), w = (sp.right - sp.left) * 2.2
        for (p, q) in zip(f.line.points, b.line.points) { XCTAssertEqual(p.x, x0 + w - (q.x - x0), accuracy: 1e-6); XCTAssertEqual(p.y, q.y, accuracy: 1e-6) }
        XCTAssertTrue(r.notes.contains { $0.contains("scene flipped actor sled action 1") && $0.contains("off the slope") }, "the unmoved start is now off the mirrored line")
    }

    func testARecipesSlopeIsReadStrictly() throws {
        let base = try JSONSerialization.jsonObject(with: Data(contentsOf: HouseGoldenTests.house.appendingPathComponent("catalogue/recipes/frankenstein/settings/hills.json"))) as! [String: Any]
        func read(_ slope: Any) -> HouseRecipe? { var o = base; o["slope"] = slope; return try? HouseRecipe(json: o) }
        XCTAssertEqual(read(["line": [[0, 700], [1000, 980]]])?.slope, [CGPoint(x: 0, y: 700), CGPoint(x: 1000, y: 980)])
        XCTAssertNil(try HouseRecipe(json: base).slope, "no block: no slope")
        XCTAssertNil(read(["line": [[0, 700]]]), "one point")
        XCTAssertNil(read(["line": (0...16).map { [$0 * 10, 700 + $0] }]), "17 points")
        XCTAssertNil(read(["line": [[0, 700], [1000, "980"]]]), "not a number")
        XCTAssertNil(read(["line": [[0, 700], [1000, 980, 1]]]), "three numbers")
        XCTAssertNil(read(["line": [[0, 700], [1000, 980]], "top": [0, 700]]), "a key it doesn't know")
        XCTAssertNil(read([[0, 700], [1000, 980]]), "a bare list, not a block")
        XCTAssertNotNil(read(["line": (0...15).map { [$0 * 10, 700 + $0] }]), "16 points")
    }

    // MARK: 6. the check

    func testCheckReportsEveryCoastProblemAndNote() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("sl1-problems.reel").path)
        let expected = [
            "scene person-coasts actor kai action 1: only a vehicle (a sled) can coast; people ride it, named in its riders; it is left out",
            "scene flier-coasts actor saucer action 1: saucer (plan-9/settings/flying-saucer) flies (moves_by fly); coast is for a vehicle on the ground, such as a sled; it is left out",
            "scene no-down actor sled action 1: a coast needs a \"down\": a piece whose drawing has a slope, or a line [[x, y], …] top first; it is left out",
            "scene bad-down actor sled action 1: a coast's \"down\" must name a piece, or be a line of 2 to 16 points [x, y]; it is left out",
            "scene bad-points actor sled action 1: a coast's \"down\" line must be points of [x, y]; it is left out",
            "scene not-a-piece actor sled action 1: down names nothing, which is not a piece in this scene; it is left out",
            "scene no-slope actor sled action 1: hills (frankenstein/settings/hills) has no slope in its drawing; write the line as \"down\": [[x, y], …], top first; it is left out",
            "scene uphill actor sled action 1: the slope doesn't go down: its last point (the foot) must be lower on the screen than its first (the top); it is left out",
            "scene to-off actor sled action 1: to 5000 is not on the slope below where sled starts (the slope runs from x 300 to 1500); it is left out",
            "scene to-behind actor sled action 1: to 100 is not on the slope below where sled starts (the slope runs from x 300 to 1500); it is left out",
            "scene bad-to actor sled action 1: a coast's \"to\" must be an x on the slope; it is left out",
            "scene bad-riders actor sled action 1: a coast's \"riders\" must be a list of actors' names; it is left out",
            "scene riders actor sled action 1: kai is named twice in riders; once is kept",
            "scene riders actor sled action 1: riders names nobody, who is not an actor in this scene; they are left out",
            "scene riders actor sled action 1: car is not a person; only people ride; they are left out",
            "scene bad-ends actor sled action 1: ends must be rest or cut; rest is used",
            "scene cut-not-last actor sled action 1: a coast that ends with cut must be the last thing in its scene, so the scene cuts away while it is still going; it ends at 3 s and the scene goes on to 5 s",
            "scene pose-and-fields actor kai action 1: \"down\" is for coast; it is ignored",
            "scene pose-and-fields actor kai action 1: \"riders\" is for coast; it is ignored",
            "scene pose-and-fields actor kai action 1: \"ends\" is for coast; it is ignored",
            "scene pose-and-fields actor sled action 1: \"pose\" is not used on coast; it is ignored",
            "scene drive-while-coasting actor sled action 2: a vehicle that coasts in a scene can coast, say, think and wait; walk is left out",
            "scene rider-walks actor gerda action 1: gerda rides sled from 0 s; only say, think and waits work from then until the run ends; it is left out",
            "scene rider-walks actor kai action 2: kai rides the sled until 3 s; only say, think and waits work until the run ends; it is left out",
            "scene two-sleds actor kai: kai rides sled until 3 s, so they can't ride sled-2 from 0 s; they are left off it",
            "scene rider-drives actor kai: kai is inside car when sled's coast starts (0 s); they are left off it",
            "scene no-length actor sled action 1: the down line has no length; it is left out",
            "scene rider-pose actor kai action 1: a rider on a sled keeps the sit pose; \"pose\" is ignored",
            "scene rider-pose actor kai action 2: a rider on a sled keeps the sit pose; \"pose\" is ignored",
        ]
        XCTAssertEqual(Set(c.problems), Set(expected))
        XCTAssertEqual(c.problems.count, expected.count)
        let r = try reel("sl1-problems")
        for n in [
            "note: scene notes actor sled action 1: the slope is 52.9° at its steepest, steeper than 35°",
            "note: scene notes actor sled action 1: sled starts 415.7 units off the slope; it is put on it",
            "note: scene notes actor sled action 1: 3 riders have 34.7 units of sled each; about 45 fit a rider",
            "note: scene notes actor gerda: gerda is 973.2 units from sled when its coast starts; they are put on it (walk them there first)",
            "note: scene more-notes actor sled action 1: a coast of 0 seconds puts sled at its end at once",
            "note: scene more-notes actor sled action 1: the slope's line goes back up or back across between its top and its foot; sled follows it as written",
        ] { XCTAssertTrue(r.notes.contains(n), n) }
        // the test reel itself: ok, with the steep note only
        let ok = HouseReel.check(Self.reels.appendingPathComponent("sl1-coast.reel").path)
        XCTAssertEqual(ok.problems, [])
        // the problems left out are left out: the uphill sled never moves
        let up = actor(r, "uphill", "sled")
        XCTAssertTrue(up.segs.allSatisfy { $0.coast == nil })
        // a rider who is inside a car stays in it, not on the sled
        XCTAssertTrue(actor(r, "rider-drives", "kai").segs.allSatisfy { $0.coast == nil })
    }

    func testAtMost200CoastsInAReel() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sl1-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let act: [String: Any] = ["actor": "sled", "verb": "coast", "down": [[300, 1500], [1500, 1600]], "seconds": 0.01]
        let reel: [String: Any] = ["format": "staging/2", "title": "t", "credit": "t", "needs": "1.0",
            "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
            "places": ["hill": ["frame": "open", "time": "day"]],
            "scenes": [["id": "many", "place": "hill", "camera": ["x": 0, "y": 1000, "w": 1800],
                        "actors": ["sled": ["use": "snow-queen/settings/little-sled"]], "start": ["sled": [250, 1495]],
                        "actions": Array(repeating: act, count: 201)]]]
        let p = dir.appendingPathComponent("many.reel")
        try JSONSerialization.data(withJSONObject: reel).write(to: p)
        let c = HouseReel.check(p.path)
        XCTAssertTrue(c.problems.contains("scene many actor sled action 201: the reel has more than 200 coasts; this one is left out"), "\(c.problems.prefix(3))")
    }

    // MARK: 7. nothing else changes

    /// How many sleds coast in a test reel's scenes.
    static func coasting(in name: String) -> Int {
        guard let r = try? HouseReel(path: reels.appendingPathComponent(name + ".reel").path) else { return -1 }
        return r.plans.reduce(0) { n, p in n + p.actors.filter { $0.segs.contains { $0.walk && $0.coast != nil } }.count }
    }

    func testNoOtherHouseReelCoastsOrTurns() throws {
        let fm = FileManager.default
        var files = try fm.contentsOfDirectory(atPath: Self.reels.path).filter { $0.hasSuffix(".reel") && !$0.hasPrefix("sl1-") && !$0.hasPrefix("sw1-") }
            .map { Self.reels.appendingPathComponent($0) }
        let prods = HouseGoldenTests.house.appendingPathComponent("productions")
        files += try fm.contentsOfDirectory(atPath: prods.path).filter { $0.hasSuffix(".reel") }.map { prods.appendingPathComponent($0) }
        XCTAssertGreaterThan(files.count, 30)
        for f in files {
            guard let r = try? HouseReel(path: f.path) else { continue }
            for p in r.plans {
                for a in p.actors {
                    XCTAssertTrue(a.segs.allSatisfy { $0.coast == nil }, "\(f.lastPathComponent) \(p.id) \(a.name)")
                }
                for t in [0, p.duration / 2, p.duration] {
                    XCTAssertTrue(HouseReel.frameItems(p, t: t).allSatisfy { $0["_pivot"] == nil }, "\(f.lastPathComponent) \(p.id)")
                }
            }
        }
        // staging/1 never reads coast: the verb table is unchanged
        XCTAssertNil(StageKit.verbMeaning["coast"])
    }
}
