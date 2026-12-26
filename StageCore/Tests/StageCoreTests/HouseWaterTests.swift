import XCTest
import CoreGraphics
@testable import StageCore

/// Going into the water in house reels (SW1, FORMAT-2 §18): a vehicle `sink`s (a plunge bow first, or a dive level),
/// ending gone or held at a depth; a person `swim`s (in, a jump or a wade; crawling across or on the spot; rising out
/// before the next move). What is below the surface is not drawn: the items carry a private `_surface`, HouseScene clips
/// their marks above it and draws one wave line. The scenes are `sw1-sink`, `sw1-swim` and `sw1-problems` in
/// Tests/house/reels/, with stock stand-ins from the test catalogue.
final class HouseWaterTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static let catalogue = HouseGoldenTests.house.appendingPathComponent("catalogue")
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func plan(_ r: HouseReel, _ id: String) -> HouseReel.Plan { r.plans[scene(r, id)] }
    func actor(_ r: HouseReel, _ s: String, _ name: String) -> HouseReel.Actor { plan(r, s).actors.first { $0.name == name }! }
    func item(_ p: HouseReel.Plan, _ a: HouseReel.Actor, _ t: Double) -> [String: Any] { HouseReel.frameItems(p, t: t)[a.index] }
    func sink(_ a: HouseReel.Actor) -> HouseWater.Sink { a.segs.first { $0.walk && $0.sink != nil }!.sink! }
    func swims(_ a: HouseReel.Actor) -> [HouseWater.Swim] { a.segs.compactMap(\.swim) }
    func smooth(_ x: Double) -> Double { let u = min(1, max(0, x)); return u * u * (3 - 2 * u) }
    func g(_ d: Double) -> String { String(format: "%g", (d * 10).rounded() / 10) }

    /// A reel written to a temporary file, its catalogue the test catalogue; returns its path.
    var temps: [URL] = []
    override func tearDown() { for t in temps { try? FileManager.default.removeItem(at: t) }; temps = []; super.tearDown() }
    func write(_ d: [String: Any]) throws -> String {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("sw1-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        temps.append(dir)
        var d = d
        d["catalogue"] = Self.catalogue.path
        let p = dir.appendingPathComponent("t.reel")
        try JSONSerialization.data(withJSONObject: d).write(to: p)
        return p.path
    }
    /// A one-scene reel on a sea with a water band, a far pine so a scene is never empty.
    func seaReel(actors: [String: Any], start: [String: Any], actions: [[String: Any]], place: String = "sea", pieces: [[String: Any]] = [], extra: [String: Any] = [:], camera: Bool = true) throws -> HouseReel {
        var scene: [String: Any] = ["id": "s", "place": place, "camera": ["x": 0, "y": 1100, "w": 1800],
                                    "pieces": pieces + [["use": "war-of-the-worlds/settings/pine", "x": 1650, "y": 1720]],
                                    "actors": actors, "start": start, "actions": actions]
        for (k, v) in extra { scene[k] = v }
        if !camera { scene["camera"] = nil }
        let d: [String: Any] = ["format": "staging/2", "title": "t", "credit": "t", "needs": "1.0",
                                "places": ["sea": ["frame": "open", "time": "day", "env": ["water": [1450, 1700]]], "dry": ["frame": "open", "time": "day"]],
                                "scenes": [scene]]
        return try HouseReel(path: try write(d))
    }

    // MARK: 1. a plunge

    func testAPlungeFollowsItsFormulas() throws {
        let r = try reel("sw1-sink")
        XCTAssertEqual(r.problems, [])
        let p = plan(r, "plunge"), s = actor(r, "plunge", "steamer"), k = sink(s)
        let W = Double(s.width), H = Double(-s.top * s.scale)
        XCTAssertEqual(W, 576, accuracy: 1e-6); XCTAssertEqual(H, 144, accuracy: 1e-6)
        XCTAssertEqual(k.t0, 1.5); XCTAssertEqual(k.t1, 13.5)
        XCTAssertTrue(k.plunge); XCTAssertTrue(k.bowRight, "the drawing faces right")
        // gone by default: deep enough that the stern, tipped up 25°, is under the surface too
        let clear = H + (2 * W / 3) * tan(25 * Double.pi / 180)
        XCTAssertEqual(Double(k.to.y - k.surface), clear + 10, accuracy: 1e-6)
        XCTAssertTrue(k.gone)
        XCTAssertEqual(Double(k.surface), 1620)
        for i in 0...24 {
            let t = k.t0 + 12 * Double(i) / 24, u = (t - k.t0) / 12, it = item(p, s, t)
            XCTAssertEqual(it["x"] as! Double, 450 + 0.1 * W * u * u, accuracy: 1e-9, "x drifts ahead as u²")
            XCTAssertEqual(it["y"] as! Double, 1620 + (clear + 10) * u * u, accuracy: 1e-9, "y goes down as u²")
            XCTAssertEqual(it["_surface"] as! Double, 1620)
            XCTAssertEqual(it["_tilt"] as? Double ?? 0, 25 * smooth(u / 0.6), accuracy: 1e-9, "bow-down (clockwise, the right side lower), smoothstep over 60%")
            if u > 0 { XCTAssertEqual((it["_pivot"] as! [Double])[0], 450 + 0.1 * W * u * u + 2 * W / 3, accuracy: 1e-9, "a third of the length from the bow") }
            if u > 0 { XCTAssertEqual((it["_pivot"] as! [Double])[1], 1620, "on the surface") }
            if t < k.t1 { XCTAssertNil(it["_hidden"], "t \(t)") }
        }
        XCTAssertEqual(item(p, s, k.t1)["_tilt"] as! Double, 25, accuracy: 1e-9, "it holds 25° once tipped")
        XCTAssertNotNil(item(p, s, k.t1 + 0.01)["_hidden"], "gone after it ends")
        XCTAssertNotNil(item(p, s, 100)["_hidden"])
        // before it starts: an ordinary item
        let before = item(p, s, 1.0)
        XCTAssertNil(before["_surface"]); XCTAssertNil(before["_tilt"]); XCTAssertNil(before["_hidden"])
    }

    func testAPlungeFacingLeftTipsTheOtherWay() throws {
        let r = try seaReel(actors: ["ship": ["use": "war-of-the-worlds/settings/passenger-steamer", "scale": 0.8]], start: ["ship": [900, 1600]],
                            actions: [["actor": "ship", "verb": "stand", "facing": "left", "seconds": 1], ["actor": "ship", "verb": "sink", "seconds": 8]])
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], s = p.actors[0], k = sink(s), W = Double(s.width)
        XCTAssertFalse(k.bowRight)
        let it = item(p, s, 5), u = 4.0 / 8
        XCTAssertEqual(it["_tilt"] as! Double, -25 * smooth(u / 0.6), accuracy: 1e-9, "left side lower: counter-clockwise")
        let x = 900 - 0.1 * W * u * u
        XCTAssertEqual(it["x"] as! Double, x, accuracy: 1e-9, "it drifts ahead, to the left")
        XCTAssertEqual((it["_pivot"] as! [Double])[0], x + W / 3, accuracy: 1e-9, "a third of the length from the bow, the left end")
    }

    func testAPlungeWithATo() throws {
        let r = try seaReel(actors: ["ship": ["use": "war-of-the-worlds/settings/passenger-steamer", "scale": 0.8]], start: ["ship": [300, 1600]],
                            actions: [["actor": "ship", "verb": "sink", "to": 700, "seconds": 8]])
        let p = r.plans[0], s = p.actors[0]
        for u in [0.25, 0.5, 0.75, 1.0] {
            XCTAssertEqual(item(p, s, 8 * u)["x"] as! Double, 300 + 400 * u * u, accuracy: 1e-9)
        }
    }

    // MARK: 2. a dive

    func testADiveIsEasedAndHeldAtItsDepth() throws {
        let r = try reel("sw1-sink")
        let p = plan(r, "dive-held"), s = actor(r, "dive-held", "thunder-child"), k = sink(s)
        let W = Double(s.width), H = Double(-s.top * s.scale)
        XCTAssertFalse(k.plunge)
        XCTAssertEqual(H, 152, accuracy: 1e-6); XCTAssertFalse(k.gone, "100 deep is less than its 152 high")
        for i in 0...20 {
            let t = 6.0 * Double(i) / 20, u = t / 6, e = 0.5 - 0.5 * cos(Double.pi * u), it = item(p, s, t)
            XCTAssertEqual(it["x"] as! Double, 250 + 550 * e, accuracy: 1e-9, "x eased in and out to the `to`")
            XCTAssertEqual(it["y"] as! Double, 1640 + 100 * e, accuracy: 1e-9, "y eased to the depth")
            XCTAssertEqual(it["_tilt"] as? Double ?? 0, 4 * sin(Double.pi * u), accuracy: 1e-9, "at most 4° bow-down, none at either end")
            if i > 0 && i < 20 { XCTAssertEqual((it["_pivot"] as! [Double])[0], 250 + 550 * e + W / 2, accuracy: 1e-9, "the middle") }
            XCTAssertEqual(it["_surface"] as! Double, 1640)
        }
        // held: the same through the wait after it, clipped, nothing bobbing, never hidden
        let end = item(p, s, 6)
        for t in [6.0, 6.5, 7.9, 100] {
            let it = item(p, s, t)
            XCTAssertEqual(it["x"] as! Double, end["x"] as! Double); XCTAssertEqual(it["y"] as! Double, 1740, accuracy: 1e-9)
            XCTAssertEqual(it["_surface"] as! Double, 1640); XCTAssertNil(it["_hidden"], "t \(t)")
            XCTAssertNil(it["_tilt"], "level again at the end")
        }
        XCTAssertEqual(end["x"] as! Double, 800, accuracy: 1e-9)
    }

    func testADiveThatGoesTheWholeWayIsGone() throws {
        let r = try reel("sw1-sink")
        let p = plan(r, "dive-gone"), s = actor(r, "dive-gone", "thunder-child"), k = sink(s)
        let H = Double(-s.top * s.scale)
        XCTAssertTrue(k.gone)
        XCTAssertEqual(Double(k.to.y - k.surface), H + 10, accuracy: 1e-9, "its height and 10 more")
        XCTAssertNil(item(p, s, 5.9)["_hidden"]); XCTAssertNotNil(item(p, s, 6.0)["_hidden"])
        // a depth as deep as it is high is gone; one less is not
        func gone(_ depth: Int) throws -> Bool {
            let r = try seaReel(actors: ["u": ["use": "war-of-the-worlds/settings/thunder-child", "scale": 0.8]], start: ["u": [300, 1640]],
                                actions: [["actor": "u", "verb": "sink", "how": "dive", "depth": depth, "seconds": 3]])
            return sink(r.plans[0].actors[0]).gone
        }
        XCTAssertTrue(try gone(152)); XCTAssertFalse(try gone(151))
    }

    // MARK: 3. the clip

    /// The marks of an actor's item at scene time t, as HouseScene draws them.
    func marks(_ r: HouseReel, _ sc: String, _ name: String, _ t: Double) throws -> [HouseMark] {
        let p = plan(r, sc), a = actor(r, sc, name)
        return try p.template.item(item(p, a, t), r.recipes[a.use]!, drawing: { r.recipes[$0]! }).0
    }

    func testEveryMarkIsClippedToAboveTheSurface() throws {
        func check(_ r: HouseReel, _ sc: String, _ name: String, _ times: [Double], surface: CGFloat) throws {
            var waves = 0
            for t in times {
                let ms = try marks(r, sc, name, t)
                if ms.isEmpty { continue }
                let body = ms.filter { !($0.part == "world" && $0.source == nil && $0.clip == nil) }
                XCTAssertFalse(body.isEmpty)
                for m in body {
                    let c = try XCTUnwrap(m.clip, "\(sc) \(name) t \(t) \(m.part)")
                    XCTAssertLessThanOrEqual(c.boundingBoxOfPath.isNull ? -1e9 : c.boundingBoxOfPath.maxY, surface + 1e-6, "\(sc) t \(t) \(m.part): the clip is above the surface")
                    if case .stroke = m.paint { } else if case .fill = m.paint { } else { /* pens are fills with an outline */ }
                }
                // what is not the item's own: the splash ring (6 short lines) may come before the wave line, which is last
                let extra = ms.count - body.count
                XCTAssertTrue([0, 1, 7].contains(extra), "one wave line, and a splash ring while it is showing")
                if extra > 0 {
                    waves += 1
                    let w = ms.last!
                    if case .worldStroke(_, let width) = w.paint { XCTAssertEqual(width, 2.5) } else { XCTFail("the wave line is a world stroke") }
                    let b = w.path.boundingBoxOfPath
                    XCTAssertEqual(b.midY, surface, accuracy: 4.01, "its waves rise and fall at most 4 units about the surface")
                    XCTAssertLessThanOrEqual(b.height, 8 + 1e-6)
                }
            }
            XCTAssertGreaterThan(waves, 0, "\(sc) \(name): a wave line when it is part under")
        }
        let sk = try reel("sw1-sink")
        let steps = (0...30).map { 1.5 + 12 * Double($0) / 30 * 0.97 }
        try check(sk, "plunge", "steamer", steps, surface: 1620)
        try check(sk, "dive-held", "thunder-child", (0...20).map { 8.0 * Double($0) / 20 }, surface: 1640)
        let sw = try reel("sw1-swim")
        let pj = plan(sw, "jump"), ned = actor(sw, "jump", "ned")
        let ts = (0...60).map { 1.9 + 9 * Double($0) / 60 }.filter { item(pj, ned, $0)["_surface"] != nil }
        XCTAssertGreaterThan(ts.count, 40)
        try check(sw, "jump", "ned", ts, surface: 1620)
        let pw = plan(sw, "wade"), robin = actor(sw, "wade", "robin")
        try check(sw, "wade", "robin", (0...40).map { 1.0 + 10 * Double($0) / 40 }.filter { item(pw, robin, $0)["_surface"] != nil }, surface: 1600)
    }

    func testTheClipIsAFillRegionAndStrokesStayStrokes() throws {
        // a limb split at its elbow carries its own clip: it is intersected, not replaced; a stroke keeps its paint
        let up = CGPath(rect: CGRect(x: 0, y: 0, width: 100, height: 50), transform: nil)       // a limb half's clip, above y = 50
        let lower = CGPath(rect: CGRect(x: 0, y: 40, width: 100, height: 100), transform: nil)  // a clip reaching below y = 100
        let tall = CGPath(rect: CGRect(x: 10, y: 0, width: 20, height: 200), transform: nil)
        let fill = HouseRGB(hex: "#336699")!, wave = HouseRGB(hex: "#aaccee")!
        let marks = [
            HouseMark(path: tall, paint: .stroke(fill, width: 3), part: "rope", source: nil),
            HouseMark(path: tall, paint: .fill(fill, edge: nil), part: "body", source: nil, clip: lower),
            HouseMark(path: up, paint: .fill(fill, edge: nil), part: "hat", source: nil, clip: up),
        ]
        let out = HouseWater.surfaced(marks, surface: 100, wave: wave)
        XCTAssertEqual(out.count, 4, "three marks and one wave line")
        for m in out.prefix(3) { XCTAssertLessThanOrEqual(m.clip!.boundingBoxOfPath.maxY, 100 + 1e-6) }
        if case .stroke(_, let w) = out[0].paint { XCTAssertEqual(w, 3) } else { XCTFail("a stroke stays a stroke") }
        XCTAssertEqual(out[0].path.boundingBoxOfPath, tall.boundingBoxOfPath, "the stroke's own path is not cut")
        // the intersection of `lower` (y 40 to 140) with above 100 is y 40 to 100
        let c = out[1].clip!.boundingBoxOfPath
        XCTAssertEqual(c.minY, 40, accuracy: 1e-2); XCTAssertEqual(c.maxY, 100, accuracy: 1e-2)
        XCTAssertTrue(out[1].clip!.contains(CGPoint(x: 50, y: 70))); XCTAssertFalse(out[1].clip!.contains(CGPoint(x: 50, y: 120)))
        XCTAssertEqual(out[2].clip!.boundingBoxOfPath, up.boundingBoxOfPath, "a clip already above is kept as it is")
        // and nothing below it: a point below the surface is in no clip
        XCTAssertFalse(out[0].clip!.contains(CGPoint(x: 20, y: 150)))
        XCTAssertTrue(out[0].clip!.contains(CGPoint(x: 20, y: 99)))
    }

    func testTheWaveLineIsDrawnOnlyWhenPartIsAboveAndPartBelow() {
        let wave = HouseRGB(hex: "#aaccee")!
        func box(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> HouseMark {
            HouseMark(path: CGPath(rect: CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0), transform: nil),
                      paint: .fill(wave, edge: nil), part: "body", source: nil)
        }
        func world(_ m: [HouseMark]) -> [HouseMark] { m.filter { $0.part == "world" } }
        // all of it above the surface, or all below: no wave line
        XCTAssertEqual(world(HouseWater.surfaced([box(0, 0, 50, 50)], surface: 100, wave: wave)).count, 0)
        let below = HouseWater.surfaced([box(0, 120, 50, 170)], surface: 100, wave: wave)
        XCTAssertEqual(world(below).count, 0, "nothing above the surface: nothing at all, not even the line")
        XCTAssertLessThanOrEqual(below[0].clip!.boundingBoxOfPath.maxY, 100)
        // across it: one line, from 6 left of what shows to 6 right; a mark wholly below doesn't widen it
        let m = HouseWater.surfaced([box(10, 60, 40, 130), box(200, 120, 300, 160), box(30, 20, 70, 90)], surface: 100, wave: wave)
        let w = world(m)
        XCTAssertEqual(w.count, 1)
        let b = w[0].path.boundingBoxOfPath
        XCTAssertEqual(b.minX, 4, accuracy: 1e-6); XCTAssertEqual(b.maxX, 76, accuracy: 1e-6)
        XCTAssertEqual(b.midY, 100, accuracy: 4.01); XCTAssertLessThanOrEqual(b.height, 8 + 1e-6)
        if case .worldStroke(let c, let width) = w[0].paint { XCTAssertEqual(width, 2.5); XCTAssertEqual(c, wave) } else { XCTFail() }
        XCTAssertTrue(m.last!.part == "world", "it is the last mark, over the item")
    }

    // MARK: pixels

    func rgba(_ img: CGImage) -> [UInt8] {
        var data = [UInt8](repeating: 0, count: img.width * img.height * 4)
        let ctx = CGContext(data: &data, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height))
        return data
    }

    /// Whether the pixels below the surface, in the world columns x0...x1 and the rows from `surface + 5` down `rows`
    /// units, are the same with and without the actor; and whether above the surface they differ (it is drawn).
    func belowIsTheBand(_ with: HouseReel, _ without: HouseReel, t: Double, surface: Double, x0: Double, x1: Double, rows: Double = 70) throws -> (same: Bool, drawnAbove: Bool, drawnBelowBefore: Bool) {
        let a = try XCTUnwrap(with.image(scene: 0, t: t, width: 900)), b = try XCTUnwrap(without.image(scene: 0, t: t, width: 900))
        XCTAssertEqual(a.width, b.width); XCTAssertEqual(a.height, b.height)
        let vb = try with.houseFrame(scene: 0, t: t).viewBox
        let K = Double(a.width) / Double(vb.width)
        func px(_ x: Double) -> Int { Int(((x - Double(vb.minX)) * K).rounded()) }
        func py(_ y: Double) -> Int { Int(((y - Double(vb.minY)) * K).rounded()) }
        let da = rgba(a), db = rgba(b)
        var same = true, above = false
        for y in py(surface + 12)..<py(surface + 12 + rows) {
            for x in max(0, px(x0))..<min(a.width, px(x1)) {
                let i = (y * a.width + x) * 4
                if da[i..<i + 4] != db[i..<i + 4] { same = false }
            }
        }
        for y in max(0, py(surface - 140))..<py(surface - 4) {
            for x in max(0, px(x0))..<min(a.width, px(x1)) {
                let i = (y * a.width + x) * 4
                if da[i..<i + 4] != db[i..<i + 4] { above = true }
            }
        }
        return (same, above, false)
    }

    func testNothingIsDrawnBelowTheSurfaceInTheRenderedPicture() throws {
        func ship(_ use: String, _ x: Double, _ y: Double, _ acts: [[String: Any]]) throws -> (HouseReel, HouseReel) {
            let with = try seaReel(actors: ["v": ["use": use, "scale": 0.8]], start: ["v": [x, y]], actions: acts)
            let without = try seaReel(actors: [:], start: [:], actions: [])
            return (with, without)
        }
        // the steamer mid-plunge and the held submarine; the band below the surface in their columns is the band's
        let (a, b) = try ship("war-of-the-worlds/settings/passenger-steamer", 450, 1620, [["actor": "v", "verb": "sink", "seconds": 12]])
        for t in [4.0, 7.0, 9.0, 10.5] {
            let it = HouseReel.frameItems(a.plans[0], t: t)[a.plans[0].actors[0].index]
            let x = it["x"] as! Double
            let r = try belowIsTheBand(a, b, t: t, surface: 1620, x0: x - 40, x1: x + 640)
            XCTAssertTrue(r.same, "plunge t \(t): the pixels below the surface are the band's")
        }
        let r0 = try belowIsTheBand(a, b, t: 3.0, surface: 1620, x0: 400, x1: 1100)
        XCTAssertTrue(r0.drawnAbove, "it is drawn above the surface")
        let (c, d) = try ship("war-of-the-worlds/settings/thunder-child", 250, 1640, [["actor": "v", "verb": "sink", "how": "dive", "to": 800, "depth": 100, "seconds": 6]])
        for t in [2.0, 4.0, 6.0, 9.0] {
            let r = try belowIsTheBand(c, d, t: t, surface: 1640, x0: 200, x1: 1200, rows: 150)
            XCTAssertTrue(r.same, "dive t \(t)")
        }
        XCTAssertTrue(try belowIsTheBand(c, d, t: 9.0, surface: 1640, x0: 200, x1: 1200).drawnAbove, "the held submarine shows above the surface")
        // a swimmer in the same way: only the head and shoulders show
        let (e, f) = try (seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [600, 1640]],
                                  actions: [["actor": "n", "verb": "swim", "to": 1000, "seconds": 6]]), seaReel(actors: [:], start: [:], actions: []))
        for t in [1.0, 2.5, 4.0, 5.5] {
            let x = HouseReel.frameItems(e.plans[0], t: t)[e.plans[0].actors[0].index]["x"] as! Double
            let r = try belowIsTheBand(e, f, t: t, surface: 1640, x0: x - 10, x1: x + 70, rows: 100)
            XCTAssertTrue(r.same, "swim t \(t)")
        }
        XCTAssertTrue(try belowIsTheBand(e, f, t: 3, surface: 1640, x0: 600, x1: 1100).drawnAbove)
    }

    // MARK: 4. swimming

    func shoulder(_ a: HouseReel.Actor, y: CGFloat) -> CGFloat {
        let s = HouseRig.shown(a.recipe, variants: a.variants).map(\.add)
        return y - (a.recipe.ground - s.first { $0.part == "arm-near" }!.pivot.y) * a.scale
    }
    func person(_ a: HouseReel.Actor, _ t: Double) -> HousePose {
        if case .person(let q)? = HouseReel.state(a, t).pose { return q }
        return HousePose()
    }
    func arm(_ a: HouseReel.Actor, _ t: Double, _ side: HouseSide) -> Double { Double(person(a, t).arm[side] ?? 0) }
    /// The difference of two angles in degrees, in -180 to 180.
    func turn(_ x: Double) -> Double { var d = x.truncatingRemainder(dividingBy: 360); if d > 180 { d -= 360 }; if d <= -180 { d += 360 }; return d }

    func testTheFigureSwimsWithTheSurfaceSixUnitsUnderTheShoulders() throws {
        let r = try reel("sw1-swim")
        XCTAssertEqual(r.problems, [])
        let p = plan(r, "jump"), n = actor(r, "jump", "ned")
        let ws = swims(n), crawl = try XCTUnwrap(ws.first { $0.kind == .crawl })
        XCTAssertEqual(crawl.t0, 2.4, accuracy: 1e-9); XCTAssertEqual(crawl.t1, 7, accuracy: 1e-9)
        for i in 0...30 {
            let t = 2.4 + 4.6 * Double(i) / 30
            let y = HouseReel.state(n, t).pos.y
            let bob = 3 * sin(2 * Double.pi * (t - 2.4) / 1.2)
            XCTAssertEqual(Double(1620 - shoulder(n, y: y)), 6 * Double(n.scale) - bob, accuracy: 1e-6, "t \(t): the surface is 6 units under the shoulders, less the bob")
        }
        // on the beat of the bob it is exactly 6 under
        for t in [2.4, 3.0, 3.6, 4.2] { XCTAssertEqual(Double(1620 - shoulder(n, y: HouseReel.state(n, t).pos.y)), 6, accuracy: 1e-6, "t \(t)") }
        // x goes linearly from where the jump landed to `to`
        for i in 0...10 {
            let t = 2.4 + 4.6 * Double(i) / 10
            XCTAssertEqual(HouseReel.state(n, t).pos.x, 630 + (1000 - 630) * CGFloat((t - 2.4) / 4.6), accuracy: 1e-6)
        }
        XCTAssertEqual(item(p, n, 5)["_surface"] as! Double, 1620)
        XCTAssertFalse(HouseReel.state(n, 5).flip, "facing the way it goes: right")
    }

    func testTheCrawlTurnsTheArmsOverInTurn() throws {
        let r = try reel("sw1-swim")
        let n = actor(r, "jump", "ned")
        for t in [3.0, 3.5, 4.0, 4.7, 5.3] {
            let q = person(n, t)
            XCTAssertEqual(abs(turn(Double((q.arm[.near] ?? 0) - (q.arm[.far] ?? 0)))), 180, accuracy: 1e-6, "t \(t): the far arm half a stroke behind")
            XCTAssertEqual(q.elbow[.near], 20); XCTAssertEqual(q.elbow[.far], 20); XCTAssertEqual(q.lean, 10, "leaning into the travel")
            // a stroke is 1.6 s, the arm's angle falling: up and over behind, forward, then down into the water
            let dt = 0.1, d = turn(arm(n, t + dt, .near) - arm(n, t, .near))
            XCTAssertEqual(d, -360 * dt / 1.6, accuracy: 1e-6, "t \(t)")
            XCTAssertEqual(turn(arm(n, t + 1.6, .near) - arm(n, t, .near)), 0, accuracy: 1e-6, "a stroke every 1.6 s")
        }
        // arm 180 is straight up (over the head); 90 is forward; the arm sweeps forward over the head and into the water
        let t0 = 2.4 + 1.6 * 1.75            // phase 3/4 of the second stroke: -270 = 90, forward
        XCTAssertEqual(turn(arm(n, t0, .near)), 90, accuracy: 1e-6)
        XCTAssertEqual(abs(turn(arm(n, t0 - 0.4, .near))), 180, accuracy: 1e-6, "just before it is over the head")
        XCTAssertEqual(turn(arm(n, t0 + 0.4, .near)), 0, accuracy: 1e-6, "just after it is down in the water")
    }

    func testFacingLeftWhenSwimmingLeftAndOnTheSpotKeepsFacing() throws {
        let r = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [900, 1640]],
                            actions: [["actor": "n", "verb": "swim", "to": 300, "seconds": 6], ["actor": "n", "verb": "swim", "seconds": 3]])
        XCTAssertEqual(r.problems, [])
        let n = r.plans[0].actors[0]
        XCTAssertTrue(HouseReel.state(n, 3).flip)
        XCTAssertEqual(HouseReel.state(n, 3).pos.x, 600, accuracy: 1e-9)
        XCTAssertTrue(HouseReel.state(n, 8).flip, "on the spot it keeps the way it faced")
        XCTAssertEqual(HouseReel.state(n, 8).pos.x, 300, accuracy: 1e-9)
    }

    func testOnTheSpotTheArmsSweepSlowlyAndTheBobGoesOn() throws {
        let r = try reel("sw1-swim")
        let n = actor(r, "jump", "ned")
        let seg = try XCTUnwrap(n.segs.first { $0.swim?.kind == .sweep && $0.n == 4 })     // the tread-water, action 4
        XCTAssertEqual(seg.t0, 9, accuracy: 1e-9); XCTAssertEqual(seg.t1, 12, accuracy: 1e-9)
        XCTAssertEqual(seg.swim!.phaseFrom, 7, "the sweep goes on through the say before it, from where it began at 7 s")
        for t in [9.5, 10.0, 10.5, 11.2, 11.9] {
            let ph = (t - 7) / 2.4, s = sin(2 * Double.pi * ph), q = person(n, t)
            XCTAssertEqual(Double(q.arm[.near]!), 70 + 30 * s, accuracy: 1e-6, "t \(t)")
            XCTAssertEqual(Double(q.arm[.far]!), 70 - 30 * s, accuracy: 1e-6)
            XCTAssertEqual(q.elbow[.near], 30); XCTAssertEqual(q.lean, 0, "no lean on the spot")
            XCTAssertEqual(HouseReel.state(n, t).pos.x, 1000, accuracy: 1e-9)
        }
        // the bob keeps its beat through the say before it: y is the swim height plus 3 sin(2π (t - 2.4) / 1.2)
        let y0 = HouseReel.state(n, 2.4).pos.y
        for t in [7.2, 8.0, 8.7, 9.4, 10.9] {
            XCTAssertEqual(HouseReel.state(n, t).pos.y, y0 + 3 * CGFloat(sin(2 * Double.pi * (t - 2.4) / 1.2)), accuracy: 1e-6, "t \(t)")
        }
        // the say (action 3, 7 s to 9 s) keeps swimming on the spot; the balloon is there
        XCTAssertEqual(r.plans[scene(r, "jump")].balloons.first?.t0 ?? -1, 7, accuracy: 1e-9)
        for t in [7.0, 8.0, 8.99] { XCTAssertNotNil(item(plan(r, "jump"), n, t)["_surface"], "t \(t)") }
    }

    func testAJumpLeapsInAnArcAndGoesDownToTheChinAndBackUp() throws {
        let r = try reel("sw1-swim")
        let p = plan(r, "jump"), n = actor(r, "jump", "ned")
        let arc = try XCTUnwrap(swims(n).first { $0.kind == .arc })
        XCTAssertEqual(arc.t0, 1, accuracy: 1e-9); XCTAssertEqual(arc.t1, 1.8, accuracy: 1e-9, "0.8 s")
        // from where they stand (600, 1520) to 30 ahead on the surface (630, 1620); the peak 40 above the start
        var top = CGFloat.infinity
        for i in 0...200 {
            let t = 1 + 0.8 * Double(i) / 200
            let s = HouseReel.state(n, t)
            top = min(top, s.pos.y)
            XCTAssertEqual(s.pos.x, 600 + 30 * CGFloat((t - 1) / 0.8), accuracy: 1e-6)
        }
        XCTAssertEqual(top, 1480, accuracy: 0.5, "40 units above where they stood")
        XCTAssertEqual(HouseReel.state(n, 1).pos.y, 1520, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(n, 1.8 - 1e-9).pos.y, 1620, accuracy: 1e-5, "feet at the surface when it ends")
        XCTAssertEqual(HouseReel.state(n, 1.8 - 1e-9).pos.x, 630, accuracy: 1e-5)
        // a standing figure, arms up
        let q = person(n, 1.4)
        XCTAssertEqual(q.arm[.near], 160); XCTAssertEqual(q.arm[.far], 150); XCTAssertEqual(q.elbow[.near], 10)
        XCTAssertEqual(q.leg[.near] ?? 0, 0); XCTAssertEqual(q.drop, 0)
        // clipped from the moment their feet reach the surface level, not before
        XCTAssertNil(item(p, n, 1.3)["_surface"], "still in the air, feet above the surface")
        XCTAssertNil(item(p, n, 1.79)["_surface"])
        XCTAssertEqual(item(p, n, 1.8)["_surface"] as? Double, 1620)
        // 0.3 s down until the surface is at the chin, then 0.3 s back up to swim height, eased
        let ch = try XCTUnwrap(swims(n).first { $0.kind == .chin }), up = try XCTUnwrap(swims(n).first { $0.kind == .up })
        XCTAssertEqual(ch.t1 - ch.t0, 0.3, accuracy: 1e-9); XCTAssertEqual(up.t1 - up.t0, 0.3, accuracy: 1e-9)
        let body = try XCTUnwrap(HouseWater.body(n.recipe, variants: n.variants))
        XCTAssertEqual(ch.to.y, body.chinY(surface: 1620, scale: n.scale), accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(n, 2.1).pos.y, ch.to.y, accuracy: 1e-9)
        let mid = HouseReel.state(n, 1.95).pos.y
        XCTAssertEqual(mid, 1620 + (ch.to.y - 1620) * CGFloat(smooth(0.5)), accuracy: 1e-6)
        XCTAssertEqual(up.to.y, body.swimY(surface: 1620, scale: n.scale), accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(n, 2.4).pos.y, up.to.y, accuracy: 1e-9)
        // the chin: the surface is at the head's foot
        let head = HouseRig.shown(n.recipe, variants: n.variants).map(\.add).first { $0.part == "head" }!
        let chinWorld = HouseReel.state(n, 2.1).pos.y - (n.recipe.ground - head.y - head.h) * n.scale
        XCTAssertEqual(chinWorld, 1620, accuracy: 1e-6)
        // a ring of splash lines widens over 0.6 s from the entry
        XCTAssertNil(item(p, n, 1.7)["_splash"])
        let s1 = try XCTUnwrap(item(p, n, 2.1)["_splash"] as? [Double]), s2 = try XCTUnwrap(item(p, n, 2.3)["_splash"] as? [Double])
        XCTAssertEqual(s1[0], 630 + Double(n.width) / 2, accuracy: 1e-9)
        XCTAssertEqual(s1[1], 0.5, accuracy: 1e-9); XCTAssertEqual(s2[1], 0.8333333333, accuracy: 1e-6)
        XCTAssertNil(item(p, n, 2.5)["_splash"])
        // 3 short wave lines either side, at the surface
        let ms = HouseWater.splashMarks(x: 630, progress: 0.5, surface: 1620, wave: HouseRGB(hex: "#ffffff")!)
        XCTAssertEqual(ms.count, 6)
        for m in ms { XCTAssertEqual(m.path.boundingBoxOfPath.minY, 1620, accuracy: 20); XCTAssertLessThanOrEqual(m.path.boundingBoxOfPath.width, 12 + 1e-6) }
    }

    func testAWadeWalksDownIntoTheWater() throws {
        let r = try reel("sw1-swim")
        let p = plan(r, "wade"), n = actor(r, "wade", "robin")
        let body = try XCTUnwrap(HouseWater.body(n.recipe, variants: n.variants))
        let swimY = body.swimY(surface: 1600, scale: n.scale)
        // over the first 1.2 s of the swim (1 s to 2.2 s) they walk, their y going from the shore's to swim height
        let xw = 300 + (900 - 300) * CGFloat(1.2 / 7)
        for i in 0...12 {
            let t = 1 + 1.2 * Double(i) / 12, s = HouseReel.state(n, t), u = CGFloat(i) / 12
            XCTAssertEqual(s.pos.x, 300 + (xw - 300) * u, accuracy: 1e-6)
            XCTAssertEqual(s.pos.y, 1600 + (swimY - 1600) * u, accuracy: 1e-6)
            if i > 0 && i < 12 {
                let q = person(n, t)
                XCTAssertGreaterThan(max(abs(q.leg[.near] ?? 0), abs(q.leg[.far] ?? 0)), 1, "the walk pose, legs swinging")
                XCTAssertEqual(item(p, n, t)["_surface"] as? Double, 1600, "clipped throughout")
            }
        }
        XCTAssertEqual(item(p, n, 0.9)["_surface"] as? Double, nil, "not before it starts")
        // then the crawl to `to`
        for t in [3.0, 5.0, 7.5] {
            XCTAssertEqual(HouseReel.state(n, t).pos.x, xw + (900 - xw) * CGFloat((t - 2.2) / 5.8), accuracy: 1e-6)
            XCTAssertEqual(Double(1600 - shoulder(n, y: HouseReel.state(n, t).pos.y)), 6 * Double(n.scale) - 3 * sin(2 * Double.pi * (t - 2.2) / 1.2), accuracy: 1e-6)
            XCTAssertEqual(item(p, n, t)["_surface"] as? Double, 1600)
        }
    }

    func testTheNextMoveRisesThemOutToTheSurface() throws {
        let r = try reel("sw1-swim")
        let p = plan(r, "jump"), n = actor(r, "jump", "ned")
        // action 6: a walk of 1.8 s after the swim that ends at 14 s: 0.8 s rising, then 1.0 s walking
        let rise = try XCTUnwrap(swims(n).first { $0.kind == .rise })
        XCTAssertEqual(rise.t0, 14, accuracy: 1e-9); XCTAssertEqual(rise.t1, 14.8, accuracy: 1e-9)
        XCTAssertEqual(rise.to.y, 1620, accuracy: 1e-9, "they rise in place to y = the surface")
        XCTAssertEqual(rise.to.x, rise.from.x, accuracy: 1e-9)
        for i in 0...8 {
            let t = 14 + 0.8 * Double(i) / 8
            let s = HouseReel.state(n, t)
            XCTAssertEqual(s.pos.x, rise.from.x, accuracy: 1e-9)
            XCTAssertEqual(s.pos.y, rise.from.y + (1620 - rise.from.y) * CGFloat(smooth((t - 14) / 0.8)), accuracy: 1e-6)
            if i < 8 { XCTAssertEqual(item(p, n, t)["_surface"] as? Double, 1620, "clipped while rising") }
        }
        XCTAssertNil(item(p, n, 14.8)["_surface"], "the clip ends when the rise ends")
        XCTAssertNil(item(p, n, 15.5)["_surface"])
        // the walk then plays from there: from (x, surface) to its target, over the 1.0 s left
        let w = try XCTUnwrap(n.segs.first { $0.walk && $0.t0 > 14 })
        XCTAssertEqual(w.t0, 14.8, accuracy: 1e-9); XCTAssertEqual(w.t1, 15.8, accuracy: 1e-9)
        XCTAssertEqual(w.from.y, 1620, accuracy: 1e-9); XCTAssertEqual(w.to, CGPoint(x: 1210, y: 1590))
        XCTAssertEqual(HouseReel.state(n, 15.8).pos, CGPoint(x: 1210, y: 1590))
        // the arms come down to standing as they rise
        XCTAssertEqual(rise.at(14.8).pose, HousePose())
    }

    func testABoardFromTheWaterTakesThemInWithoutARise() throws {
        let r = try seaReel(actors: ["boat": ["use": "treasure-island/settings/rowboat"], "n": ["use": "stock/cast/ned-the-cook", "layer": 1]],
                            start: ["boat": [800, 1640], "n": [500, 1640]],
                            actions: [["actor": "n", "verb": "swim", "to": 700, "seconds": 4], ["actor": "n", "verb": "board", "into": "boat", "seconds": 3],
                                      ["actor": "n", "verb": "say", "text": "Aboard.", "seconds": 1]])
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], n = p.actors.first { $0.name == "n" }!
        XCTAssertFalse(swims(n).contains { $0.kind == .rise }, "no rise: they go from the water into the boat")
        let b = n.segs.filter { $0.n == 2 }
        XCTAssertFalse(b.isEmpty)
        for sg in b { XCTAssertEqual(sg.surface, 1640, "clipped at the surface through the board") }
        for t in [4.2, 5.0, 6.5] { XCTAssertEqual(item(p, n, t)["_surface"] as? Double, 1640, "t \(t)") }
        XCTAssertNotNil(item(p, n, 7.5)["_hidden"], "inside the boat after it")
        XCTAssertNil(item(p, n, 7.5)["_surface"], "out of the water")
        XCTAssertTrue(p.rides.contains { $0.rider == p.actors.firstIndex { $0.name == "n" }! })
        // and a say keeps swimming; a climb leaves from the water with the clip kept until the ladder
        let r2 = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook", "layer": 1]], start: ["n": [500, 1640]],
                             actions: [["actor": "n", "verb": "swim", "seconds": 3], ["actor": "n", "verb": "say", "text": "Hello.", "seconds": 2],
                                       ["actor": "n", "verb": "stand", "seconds": 2]])
        let n2 = r2.plans[0].actors[0]
        XCTAssertEqual(n2.segs.compactMap { $0.swim?.kind }, [.sweep, .sweep, .sweep], "say and a plain stand are waits: still swimming")
        XCTAssertEqual(HouseReel.state(n2, 6.9).pos.x, 500)
    }

    func testTheWordsAreReadOnlyAsWritten() throws {
        for v in ["swim", "Bathe", " tread-water "] { XCTAssertTrue(HouseWater.isSwim(v), v) }
        for v in ["swimm", "swimming", "tread water", "dive", "sinks", "sunk"] { XCTAssertFalse(HouseWater.isSwim(v), v); XCTAssertFalse(HouseWater.isSink(v), v) }
        XCTAssertTrue(HouseWater.isSink("Sink")); XCTAssertTrue(HouseWater.isSink(" sink "))
        XCTAssertFalse(HouseReel.walks("swim")); XCTAssertFalse(HouseReel.walks("sink"))
        XCTAssertFalse(HouseReel.waitsInside("swim", posed: false)); XCTAssertFalse(HouseReel.waitsInside("sink", posed: false))
        XCTAssertNil(StageKit.verbMeaning["swim"]); XCTAssertNil(StageKit.verbMeaning["sink"])
        // a typo is no swim: it is read as any other word is, and nothing goes in the water
        let r = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [500, 1640]], actions: [["actor": "n", "verb": "swimm", "seconds": 3]])
        XCTAssertTrue(swims(r.plans[0].actors[0]).isEmpty)
        // the aliases play as swim
        let a = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [500, 1640]],
                            actions: [["actor": "n", "verb": "bathe", "seconds": 3], ["actor": "n", "verb": "tread-water", "seconds": 3]])
        XCTAssertEqual(a.problems, [])
        XCTAssertEqual(swims(a.plans[0].actors[0]).count, 2)
    }

    /// The reel maker reads the water words as written, never as a typo of sit (which would mark a swimmer seated).
    func testMakerReadsTheWaterWordsAsWritten() {
        for w in ["sink", "swim", "bathe", "tread-water", " Swim "] {
            XCTAssertEqual(ReelDraft.resolved(w), w.lowercased().trimmingCharacters(in: .whitespaces), w)
        }
        XCTAssertEqual(ReelDraft.resolved("sit"), "sit")
    }

    // MARK: 5. the check

    func testCheckReportsEverySinkAndSwimProblemAndNote() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("sw1-problems.reel").path)
        let expected = [
            "scene person-sinks actor ned action 1: ned is a person; only a vehicle (a ship, a submarine) sinks; it is left out",
            "scene animal-sinks actor cat action 1: cat is an animal; only a vehicle (a ship, a submarine) sinks; it is left out",
            "scene flier-sinks actor saucer action 1: saucer flies (moves_by fly); sink is for a vehicle on the water, such as a ship; it is left out",
            "scene vehicle-swims actor steamer action 1: steamer is a vehicle; only a person swims; it is left out",
            "scene animal-swims actor cat action 1: cat is an animal; only a person swims; it is left out",
            "scene no-water-sink actor steamer action 1: a sink needs water: the place's env needs a \"water\": [top, bottom] band, or write a \"surface\" y; it is left out",
            "scene no-water-swim actor ned action 1: a swim needs water: the place's env needs a \"water\": [top, bottom] band, or write a \"surface\" y; it is left out",
            "scene sink-off-band actor steamer action 1: steamer's ground line is at y 1300, outside the water (the band runs from y 1450 to 1700, with 10 units to spare); put it in the water, or write a \"surface\" y; it is left out",
            "scene swim-off-band actor ned action 1: ned's ground line is at y 1300, outside the water (the band runs from y 1450 to 1700, with 10 units to spare); put it in the water, or write a \"surface\" y; it is left out",
            "scene bad-how actor steamer action 1: a sink's \"how\" must be plunge or dive; it is left out",
            "scene bad-start actor ned action 1: a swim's \"start\" must be in, jump or wade; it is left out",
            "scene bad-depth actor steamer action 1: a sink's \"depth\" must be a number above 0 (world units below the surface); it is left out",
            "scene bad-depth actor steamer action 2: a sink's \"depth\" must be a number above 0 (world units below the surface); it is left out",
            "scene bad-depth actor steamer action 3: a sink's \"depth\" must be a number above 0 (world units below the surface); it is left out",
            "scene bad-surface-and-to actor steamer action 1: a sink's \"surface\" must be a number (the water's y in scene units); it is left out",
            "scene bad-surface-and-to actor steamer action 2: a sink's \"to\" must be an x; it is left out",
            "scene bad-surface-and-to actor ned action 1: a swim's \"surface\" must be a number (the water's y in scene units); it is left out",
            "scene bad-surface-and-to actor ned action 2: a swim's \"to\" must be an x (or an [x, y], whose x is used); it is left out",
            "scene boat-with-someone actor steamer action 2: ned is inside steamer; alight them first; it is left out",
            "scene after-gone actor steamer action 2: steamer has gone under at 5 s, so there is nothing of it to stand; it is left out",
            "scene after-gone actor steamer action 3: steamer has gone under at 5 s, so there is nothing of it to say; it is left out",
            "scene second-sink actor steamer action 2: steamer has already sunk in this scene; a second sink is left out",
            "scene swim-in-boat actor ned action 2: ned is inside boat; only alight, say, think and waits work there; it is left out",
            "scene swim-on-ladder actor ned action 2: ned is on ladder; only climb, walk, say, think and waits work there; it is left out",
            "scene swim-seated actor ned action 2: ned is seated; stand first, then swim; it is left out",
            "scene swim-on-run actor ned action 1: ned rides sled from 0 s; only say, think and waits work from then until the run ends; it is left out",
            "scene fields-on-other-verbs actor ned action 1: \"how\" is for sink; it is ignored",
            "scene fields-on-other-verbs actor ned action 1: \"depth\" is for sink; it is ignored",
            "scene fields-on-other-verbs actor ned action 1: \"start\" is for swim; it is ignored",
            "scene fields-on-other-verbs actor ned action 1: \"surface\" is for sink and swim; it is ignored",
            "scene pose-on-swim-and-sink actor ned action 1: \"pose\" is not used on swim; it is ignored",
            "scene pose-on-swim-and-sink actor steamer action 1: \"pose\" is not used on sink; it is ignored",
            "scene facing-on-sink actor steamer action 1: \"facing\" is not used on sink; it is ignored",
            "scene wade-from-afar actor ned action 1: a wade starts at the water's edge, within 10 units of the surface (y 1600); ned starts at y 1500; it is left out",
            "scene jump-no-surface actor ned action 1: a jump needs a \"surface\": the y of the water ned lands in, below where they stand; it is left out",
        ]
        XCTAssertEqual(Set(c.problems), Set(expected))
        XCTAssertEqual(c.problems.count, expected.count)
        let r = try reel("sw1-problems")
        for n in [
            "note: scene notes actor steamer action 1: a plunge of 2 seconds is quick; a ship going down takes at least 4 seconds to read",
            "note: scene notes actor tc action 1: a sink of 0 seconds puts tc at its end at once",
            "note: scene notes actor ned action 1: ned jumps from 400 units above the water",
            "note: scene notes actor ned action 2: the walk goes to y 1000, 500 units from the water's surface; ned steps out where they are",
            "note: scene more-notes actor ned action 1: a swim of 0 seconds puts ned at its end at once",
            "note: scene more-notes actor ned action 1: ned's feet are 200 units above the water; they drop in",
            "note: scene more-notes actor steamer action 1: depth 200 takes steamer under, but tipped as it is then its stern is still above the water; a depth of 403.8 or more clears it",
        ] { XCTAssertTrue(r.notes.contains(n), n) }
        // the good reels: no problems; the planted ones are left out and nothing else moves
        for f in ["sw1-sink", "sw1-swim"] { XCTAssertEqual(HouseReel.check(Self.reels.appendingPathComponent(f + ".reel").path).problems, [], f) }
        XCTAssertTrue(actor(r, "person-sinks", "ned").segs.allSatisfy { $0.sink == nil && $0.swim == nil })
        XCTAssertTrue(actor(r, "boat-with-someone", "steamer").segs.allSatisfy { $0.sink == nil }, "alight them first: the sink is left out")
        XCTAssertTrue(actor(r, "after-gone", "steamer").segs.count == 1, "the actions after it has gone are left out")
        XCTAssertEqual(actor(r, "second-sink", "steamer").segs.filter { $0.walk && $0.sink != nil }.count, 1)
        XCTAssertTrue(swims(actor(r, "swim-seated", "ned")).isEmpty)
        XCTAssertTrue(swims(actor(r, "swim-on-ladder", "ned")).isEmpty)
        XCTAssertTrue(swims(actor(r, "swim-off-band", "ned")).isEmpty)
        // a sink and a swim with no band, written with `surface`, are fine
        XCTAssertFalse(swims(actor(r, "no-band-ok", "ned")).isEmpty); XCTAssertNotNil(actor(r, "no-band-ok", "steamer").segs.first { $0.sink != nil })
        XCTAssertEqual(sink(actor(r, "no-band-ok", "steamer")).surface, 1620)
        XCTAssertEqual(item(plan(r, "no-band-ok"), actor(r, "no-band-ok", "steamer"), 3)["_surface"] as? Double, 1620)
    }

    func testASwimToWrittenAsAnXAndYSwimsToItsX() throws {
        let r = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [500, 1640]],
                            actions: [["actor": "n", "verb": "swim", "to": [900, 1300], "seconds": 4]])
        XCTAssertEqual(r.problems, [])
        let n = r.plans[0].actors[0]
        XCTAssertEqual(HouseReel.state(n, 2).pos.x, 700, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(n, 4).pos.x, 900, accuracy: 1e-9)
        XCTAssertEqual(swims(n).last?.kind, .crawl)
    }

    func testAClimbFromTheWaterStartsInTheWaterAndNothingBelowTheSurfaceIsDrawn() throws {
        func make(_ climber: Bool) throws -> HouseReel {
            try seaReel(actors: climber ? ["n": ["use": "stock/cast/ned-the-cook", "layer": 1]] : [:], start: climber ? ["n": [640, 1690]] : [:],
                        actions: climber ? [["actor": "n", "verb": "swim", "seconds": 2], ["actor": "n", "verb": "climb", "on": "ladder", "seconds": 6]] : [],
                        pieces: [["id": "ladder", "use": "frankenstein/settings/ladder", "x": 672, "y": 1700, "scale": 1.4, "lean": 18]])
        }
        let r = try make(true), bare = try make(false)
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], n = p.actors.first { $0.name == "n" }!
        XCTAssertNotNil(n.segs.first { $0.climb != nil }, "it climbs")
        let climb = n.segs.filter { $0.n == 2 }
        XCTAssertFalse(climb.contains { $0.swim?.kind == .rise }, "no rise: it climbs from the water")
        for sg in climb { XCTAssertEqual(sg.surface, 1690, "the clip is kept through the whole climb") }
        // it starts where it swam, in the water: at the start of the climb its feet are at swim height, below the surface
        let start = HouseReel.state(n, 2.0)
        XCTAssertGreaterThan(start.pos.y, 1690)
        for t in stride(from: 2.0, through: 8.0, by: 0.25) {
            XCTAssertEqual(item(p, n, t)["_surface"] as? Double, 1690, "t \(t)")
            for m in try p.template.item(item(p, n, t), r.recipes[n.use]!, drawing: { r.recipes[$0]! }).0 where m.part != "world" || m.clip != nil {
                let c = try XCTUnwrap(m.clip)
                XCTAssertLessThanOrEqual(c.boundingBoxOfPath.isNull ? -1e9 : c.boundingBoxOfPath.maxY, 1690 + 1e-6, "t \(t)")
            }
        }
        // the picture: below the surface, in the climber's columns, only the quay and the water, never the climber
        for t in [2.5, 3.5, 5.0] {
            let x = HouseReel.state(n, t).pos.x
            let res = try belowIsTheBand(r, bare, t: t, surface: 1690, x0: Double(x) - 10, x1: Double(x) + 70, rows: 8)
            XCTAssertTrue(res.same, "climb t \(t)")
        }
    }

    func testATiltedItemWithClippedMarksIsStillCutAtTheSurface() throws {
        // No stock vehicle has a mark with a clip of its own (only a limb split at an elbow or knee has), so a person's
        // item is tipped by hand: the same keys a plunging ship carries
        let r = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [600, 1640]], actions: [["actor": "n", "verb": "stand", "seconds": 1]])
        let p = r.plans[0], a = p.actors[0]
        var pose = HousePose(); pose.arm = [.near: 90, .far: 60]; pose.elbow = [.near: 70, .far: 50]; pose.leg = [.near: 20, .far: -20]; pose.knee = [.near: 40, .far: 40]
        var it = item(p, a, 0)
        it["_pose"] = pose
        let raw = try p.template.item(it, r.recipes[a.use]!, drawing: { r.recipes[$0]! }).0
        XCTAssertGreaterThan(raw.filter { $0.clip != nil }.count, 2, "the elbows and knees carry clips of their own")
        it["_tilt"] = 25.0; it["_pivot"] = [630.0, 1600.0]; it["_surface"] = 1600.0
        let cut = try p.template.item(it, r.recipes[a.use]!, drawing: { r.recipes[$0]! }).0
        for m in cut where m.clip != nil || m.part != "world" {
            let c = try XCTUnwrap(m.clip, m.part)
            XCTAssertLessThanOrEqual(c.boundingBoxOfPath.isNull ? -1e9 : c.boundingBoxOfPath.maxY, 1600 + 1e-6, m.part)
        }
        // and what a clipped mark paints below the surface: nothing (a point of its path below the line is outside its clip)
        var checked = 0
        for m in cut where m.part != "world" {
            let b = m.path.boundingBoxOfPath
            guard b.maxY > 1600 + 5, let c = m.clip else { continue }
            for q in stride(from: max(b.minY, 1606), through: b.maxY, by: 4) { XCTAssertFalse(c.contains(CGPoint(x: b.midX, y: q)), m.part); checked += 1 }
        }
        XCTAssertGreaterThan(checked, 5)
    }

    func testTheWaveLineSitsAtTheSurfaceAndCoversWhatShows() throws {
        let r = try reel("sw1-swim")
        let p = plan(r, "jump"), n = actor(r, "jump", "ned")
        var seen = 0
        for t in stride(from: 2.0, through: 14.5, by: 0.37) {
            var bare = item(p, n, t)
            guard let s = bare["_surface"] as? Double else { continue }
            bare["_surface"] = nil; bare["_splash"] = nil
            let rec = r.recipes[n.use]!
            let raw = try p.template.item(bare, rec, drawing: { r.recipes[$0]! }).0
            let cut = try p.template.item(item(p, n, t), rec, drawing: { r.recipes[$0]! }).0
            let above = raw.map { $0.path.boundingBoxOfPath }.filter { !$0.isNull && $0.minY < s }
            let below = raw.contains { $0.path.boundingBoxOfPath.maxY > s }
            // the wave line comes first of the world marks (a splash ring, if showing, is drawn after it)
            guard let w = cut.first(where: { $0.part == "world" && $0.path.boundingBoxOfPath.width > 13 }) else { XCTAssertFalse(!above.isEmpty && below, "a wave line when part is above and part below, t \(t)"); continue }
            XCTAssertTrue(!above.isEmpty && below)
            let b = w.path.boundingBoxOfPath
            XCTAssertLessThanOrEqual(b.maxY, s + 4 + 1e-6); XCTAssertGreaterThanOrEqual(b.minY, s - 4 - 1e-6)
            XCTAssertLessThanOrEqual(Double(b.minX), Double(above.map(\.minX).min()!) - 6 + 1e-6, "t \(t)")
            XCTAssertGreaterThanOrEqual(Double(b.maxX), Double(above.map(\.maxX).max()!) + 6 - 1e-6, "t \(t)")
            XCTAssertGreaterThanOrEqual(Double(b.minX), Double(above.map(\.minX).min()!) - 6 - 4 - 1e-6, "no more than the 4-unit grid wider")
            XCTAssertLessThanOrEqual(Double(b.maxX), Double(above.map(\.maxX).max()!) + 6 + 4 + 1e-6)
            seen += 1
        }
        XCTAssertGreaterThan(seen, 15)
    }

    func testAnExplicitSurfaceWinsOverTheBand() throws {
        let r = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [500, 1500]],
                            actions: [["actor": "n", "verb": "swim", "surface": 1650, "seconds": 3]])
        XCTAssertEqual(r.problems, [])
        XCTAssertEqual(item(r.plans[0], r.plans[0].actors[0], 1)["_surface"] as? Double, 1650)
    }

    func testAtMost200SinksAnd200SwimsInAReel() throws {
        let sinks: [[String: Any]] = Array(repeating: ["actor": "s", "verb": "sink", "how": "dive", "depth": 5, "seconds": 0.01], count: 201)
        let a = try seaReel(actors: ["s": ["use": "war-of-the-worlds/settings/thunder-child", "scale": 0.8]], start: ["s": [300, 1640]], actions: sinks)
        XCTAssertTrue(a.problems.contains("scene s actor s action 201: the reel has more than 200 sinks; this one is left out"), "\(a.problems.prefix(3))")
        XCTAssertFalse(a.problems.contains { $0.contains("action 200:") && $0.contains("200 sinks") })
        let swimsList: [[String: Any]] = Array(repeating: ["actor": "n", "verb": "swim", "seconds": 0.01], count: 201)
        let b = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [300, 1640]], actions: swimsList)
        XCTAssertTrue(b.problems.contains("scene s actor n action 201: the reel has more than 200 swims; this one is left out"), "\(b.problems.prefix(3))")
    }

    func testTheFrameKeepsOneSizeWhileTheyGoUnderAndSwim() throws {
        // no camera in the scene: the frame is laid out from what is in it, at the highest point each reaches
        func views(_ r: HouseReel, _ p: HouseReel.Plan) throws -> [CGRect] {
            try stride(from: 0.0, through: p.duration, by: p.duration / 24).map { try HouseReel.render(p, t: $0, recipes: r.recipes, layoutOnly: true, pans: false).viewBox }
        }
        let sink = try seaReel(actors: ["ship": ["use": "war-of-the-worlds/settings/passenger-steamer", "scale": 0.8]], start: ["ship": [450, 1620]],
                               actions: [["actor": "ship", "verb": "sink", "seconds": 12]], camera: false)
        let swim = try seaReel(actors: ["n": ["use": "stock/cast/ned-the-cook"]], start: ["n": [600, 1520]],
                               actions: [["actor": "n", "verb": "swim", "start": "jump", "surface": 1620, "to": 1000, "seconds": 6], ["actor": "n", "verb": "walk", "to": [1100, 1600], "seconds": 3]],
                               camera: false)
        for r in [sink, swim] {
            let vs = try views(r, r.plans[0])
            XCTAssertGreaterThan(vs.count, 20)
            for v in vs { XCTAssertEqual(v, vs[0], "the view is the same from start to end") }
        }
    }

    // MARK: 6. nothing else changes

    func testNoOtherReelPutsAnythingInTheWater() throws {
        let fm = FileManager.default
        var files = try fm.contentsOfDirectory(atPath: Self.reels.path).filter { $0.hasSuffix(".reel") && !$0.hasPrefix("sw1-") }
            .map { Self.reels.appendingPathComponent($0) }
        let prods = HouseGoldenTests.house.appendingPathComponent("productions")
        files += try fm.contentsOfDirectory(atPath: prods.path).filter { $0.hasSuffix(".reel") }.map { prods.appendingPathComponent($0) }
        files += ReelMakerTests.bundledHouseReels
        XCTAssertGreaterThan(files.count, 40)
        var seen = 0
        for f in Set(files) {
            guard let r = try? HouseReel(path: f.path) else { continue }
            seen += 1
            for p in r.plans {
                for a in p.actors { XCTAssertTrue(a.segs.allSatisfy { $0.sink == nil && $0.swim == nil && $0.surface == nil }, "\(f.lastPathComponent) \(p.id) \(a.name)") }
                for t in [0, p.duration / 3, p.duration / 2, p.duration] {
                    for it in HouseReel.frameItems(p, t: t) {
                        XCTAssertNil(it["_surface"], "\(f.lastPathComponent) \(p.id)"); XCTAssertNil(it["_splash"])
                    }
                }
            }
        }
        XCTAssertGreaterThan(seen, 40)
    }

    // MARK: 7. the web page

    func testTheWebPageIsMadeAndItsSize() throws {
        for name in ["sw1-sink", "sw1-swim"] {
            let dest = FileManager.default.temporaryDirectory.appendingPathComponent("sw1-\(UUID().uuidString).html")
            defer { try? FileManager.default.removeItem(at: dest) }
            let s = try ReelExport.write(try ReelExport.source(Self.reels.appendingPathComponent(name + ".reel"), length: nil), to: dest, options: ReelExport.Options())
            print("sw1: web page \(name): \(s.pageBytes) bytes (data \(s.dataBytes), gzip \(s.gzipBytes)), \(s.shapes) shapes, \(s.tracks) tracks, \(s.keyframes) keyframes")
            XCTAssertGreaterThan(s.pageBytes, 1000)
            XCTAssertLessThan(s.pageBytes, 20_000_000)
        }
    }
}
