import XCTest
import CoreGraphics
@testable import StageCore

/// Flying in house reels (M6, D-0057; FORMAT-2 §15.2): a drawing with `moves_by: "fly"` flies to a point or off an
/// edge, eased in and out (cosine), tilting up to 6° into its travel; it hovers 3 units up and down every 2 seconds
/// while it waits in the air; `land` sets it down on the ground with its LANDED variant; riders get in and out only
/// once it has landed. The scenes are `m6-fly` and `m6-problems` in Tests/house/reels/, with Plan 9's saucer.
final class HouseFlyTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func actor(_ r: HouseReel, _ s: String, _ name: String) -> HouseReel.Actor { r.plans[scene(r, s)].actors.first { $0.name == name }! }
    func frame(_ r: HouseReel, _ s: String, _ t: Double) throws -> HouseFrame { try HouseReel.render(r.plans[scene(r, s)], t: t, recipes: r.recipes) }
    /// The share a cosine ease has covered at u.
    func ease(_ u: Double) -> CGFloat { CGFloat(0.5 - 0.5 * cos(Double.pi * u)) }
    /// The saucer's marks in a frame: its body and detail parts within its own span (with room for a tilt).
    func saucer(_ f: HouseFrame, _ a: HouseReel.Actor, _ t: Double) -> [CGRect] {
        let x = HouseReel.state(a, t).pos.x
        return f.marks.filter { ["body", "detail"].contains($0.part) }.map { $0.path.boundingBoxOfPath }
            .filter { $0.minX >= x - 30 && $0.maxX <= x + a.width + 30 }
    }

    // MARK: 1. the path and the ease

    func testAFlyGoesInAStraightLineEasedInAndOut() throws {
        let r = try reel("m6-fly")
        let s = actor(r, "across", "saucer")
        let a = CGPoint(x: -400, y: 1300), b = CGPoint(x: 700, y: 1150)
        XCTAssertEqual(HouseReel.state(s, 0).pos, a)
        XCTAssertEqual(HouseReel.state(s, 5).pos, b)
        for k in 0...50 {
            let t = 5.0 * Double(k) / 50, e = ease(t / 5)
            let p = HouseReel.state(s, t).pos
            XCTAssertEqual(p.x, a.x + (b.x - a.x) * e, accuracy: 1e-6, "t \(t)")
            XCTAssertEqual(p.y, a.y + (b.y - a.y) * e, accuracy: 1e-6, "t \(t): on the straight line, not held to a lane")
        }
        // slow at both ends, fastest in the middle: the first tenth covers far less than an even pace would
        let even = hypot(b.x - a.x, b.y - a.y) / 50
        XCTAssertLessThan(hypot(HouseReel.state(s, 0.1).pos.x - a.x, HouseReel.state(s, 0.1).pos.y - a.y), even / 5)
        XCTAssertGreaterThan(hypot(HouseReel.state(s, 2.55).pos.x - HouseReel.state(s, 2.45).pos.x,
                                   HouseReel.state(s, 2.55).pos.y - HouseReel.state(s, 2.45).pos.y), even * 1.5)
        // no wheels turn and no walk pose: a flier has no pose at all
        XCTAssertNil(HouseReel.state(s, 2.5).pose)
        XCTAssertEqual(HouseReel.rolled(s, 5), 0, "rolled counts only drives")
    }

    func testFliesOffEachEdgeLeaveThePictureWhole() throws {
        let r = try reel("m6-fly")
        // across: off-top from [700, 1150] at 8 s to 12 s; the camera's top is y 900 - 30
        let s = actor(r, "across", "saucer")
        let end = HouseReel.state(s, 12).pos
        XCTAssertEqual(end.x, 700)
        XCTAssertLessThan(end.y, 870 - HouseReel.flyOffMargin + 1e-9, "the ground line (the drawing's foot) is above the picture")
        // land: off-right from [700, 1640] at 9 s to 13 s; the scene's view ends at x 1600
        let l = actor(r, "land", "saucer")
        XCTAssertGreaterThan(HouseReel.state(l, 13).pos.x, 1600 + HouseReel.flyOffMargin - 1e-9, "the drawing's left edge is past the right edge")
        XCTAssertEqual(HouseReel.state(l, 13).pos.y, 1640, "an off-right keeps its height")
        // hover: off-left at 7 s to 11 s; the whole drawing (its right edge) is past x 0
        let h = actor(r, "hover", "saucer")
        XCTAssertLessThan(HouseReel.state(h, 11).pos.x + h.width, -HouseReel.flyOffMargin + 1e-9)
        // the frame keeps one size the whole time a saucer flies (it is laid out at its highest point in the picture)
        for id in ["across", "land", "hover"] {
            let p = r.plans[scene(r, id)]
            let v0 = try HouseReel.render(p, t: 0, recipes: r.recipes, layoutOnly: true).viewBox
            for k in 1...20 {
                let t = p.duration * Double(k) / 20
                XCTAssertEqual(try HouseReel.render(p, t: t, recipes: r.recipes, layoutOnly: true).viewBox, v0, "\(id) t \(t)")
            }
        }
    }

    func testFlyOffTopWithNoCameraLeavesTheLaidOutFrame() throws {
        // a scene with no camera: its frame grows to the highest drawing; off-top must still clear it
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("m6-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let cat = HouseGoldenTests.house.appendingPathComponent("catalogue").path
        let reel: [String: Any] = ["format": "staging/2", "title": "t", "credit": "t", "needs": "1.0", "catalogue": cat,
            "places": ["field": ["frame": "open", "time": "day"]],
            "scenes": [["id": "up", "place": "field",
                        "actors": ["saucer": ["use": "plan-9/settings/flying-saucer", "scale": 0.5]], "start": ["saucer": [300, 1300]],
                        "actions": [["actor": "saucer", "verb": "fly", "to": [600, 900], "seconds": 3],
                                    ["actor": "saucer", "verb": "fly", "to": "off-top", "seconds": 3]]]]]
        let url = dir.appendingPathComponent("up.reel")
        try JSONSerialization.data(withJSONObject: reel).write(to: url)
        let r = try HouseReel(path: url.path)
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0]
        let top = try HouseReel.render(p, t: 0, recipes: r.recipes, layoutOnly: true).viewBox.minY
        XCTAssertLessThan(HouseReel.state(p.actors[0], 6).pos.y, top - HouseReel.flyOffMargin + 1e-9)
        XCTAssertEqual(try HouseReel.render(p, t: 6, recipes: r.recipes, layoutOnly: true).viewBox.minY, top)
        XCTAssertEqual(p.actors[0].layoutY, 900, "laid out at its highest point in the picture")
    }

    /// A one-scene reel written to a temporary folder, from the test catalogue.
    func tempReel(_ scene: [String: Any]) throws -> HouseReel {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("m6-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let reel: [String: Any] = ["format": "staging/2", "title": "t", "credit": "t", "needs": "1.0",
                                   "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
                                   "places": ["field": ["frame": "open", "time": "day"]], "scenes": [scene]]
        let url = dir.appendingPathComponent("t.reel")
        try JSONSerialization.data(withJSONObject: reel).write(to: url)
        return try HouseReel(path: url.path)
    }

    func testAFitCameraFramesTheWholeFlightAtOneSize() throws {
        // fit on the saucer alone: it flies down from the sky, lands far right, then flies off-left
        let r = try tempReel(["id": "fit", "place": "field", "camera": ["fit": ["saucer"]],
            "actors": ["saucer": ["use": "plan-9/settings/flying-saucer", "scale": 0.5]], "start": ["saucer": [200, 1150]],
            "actions": [["actor": "saucer", "verb": "fly", "to": [1300, 1640], "land": true, "seconds": 4],
                        ["actor": "saucer", "verb": "fly", "to": "off-left", "seconds": 4]]])
        XCTAssertEqual(r.problems, [])
        let p = r.plans[0], a = p.actors[0]
        let v0 = try HouseReel.render(p, t: 0, recipes: r.recipes, layoutOnly: true).viewBox
        for k in 1...16 {
            XCTAssertEqual(try HouseReel.render(p, t: 8.0 * Double(k) / 16, recipes: r.recipes, layoutOnly: true).viewBox, v0, "t \(8.0 * Double(k) / 16)")
        }
        // the landing is in the picture, and off-left leaves it whole
        XCTAssertTrue(v0.contains(CGRect(x: 1300, y: 1640 - 60, width: a.width, height: 60)), "\(v0)")
        XCTAssertLessThan(HouseReel.state(a, 8).pos.x + a.width, v0.minX - HouseReel.flyOffMargin + 1e-9)
    }

    func testOffRightLeavesThePictureAfterAPan() throws {
        // the camera pans right to x 2000..3600; an off-right fly afterwards must end past that, not past 1600
        let r = try tempReel(["id": "pan", "place": "field", "camera": ["x": 0, "y": 900, "w": 1600],
            "shots": [["at": 0, "pan": ["x": 2000, "y": 900, "w": 1600], "seconds": 2]],
            "actors": ["saucer": ["use": "plan-9/settings/flying-saucer", "scale": 0.5]], "start": ["saucer": [600, 1200]],
            "actions": [["actor": "saucer", "verb": "fly", "to": "off-right", "seconds": 4]]])
        XCTAssertEqual(r.problems, [])
        XCTAssertGreaterThan(HouseReel.state(r.plans[0].actors[0], 4).pos.x, 3600 + HouseReel.flyOffMargin - 1e-9)
    }

    // MARK: 2. the tilt

    func testTheTiltLeansIntoTheTravelAndNeverPastSixDegrees() throws {
        let r = try reel("m6-fly")
        var most: CGFloat = 0
        for id in ["across", "land", "hover"] {
            let p = r.plans[scene(r, id)], s = p.actors.first { $0.name == "saucer" }!
            for k in 0...400 {
                let t = p.duration * Double(k) / 400
                let tl = HouseReel.tilt(s, t)
                XCTAssertLessThanOrEqual(abs(tl), HouseReel.flyTilt + 1e-9, "\(id) t \(t)")
                most = max(most, abs(tl))
            }
        }
        XCTAssertGreaterThan(most, 5.9, "a level flight across tilts the full 6° at its middle")
        let across = actor(r, "across", "saucer")
        XCTAssertGreaterThan(HouseReel.tilt(across, 2.5), 0, "flying right: turned clockwise, the right side down")
        XCTAssertEqual(HouseReel.tilt(across, 0), 0, accuracy: 1e-9, "level at the start of a move")
        XCTAssertEqual(HouseReel.tilt(across, 6), 0, "level while it waits")
        XCTAssertEqual(HouseReel.tilt(across, 10), 0, accuracy: 1e-9, "straight up: no tilt")
        XCTAssertLessThan(HouseReel.tilt(actor(r, "hover", "saucer"), 9), 0, "flying left: the left side down")
        // the tilt is drawn: the saucer's marks turn about its middle, so the right rim drops below the left mid-flight
        func rims(_ t: Double) throws -> (CGFloat, CGFloat) {
            let body = saucer(try frame(r, "across", t), actor(r, "across", "saucer"), t)
            let all = body.reduce(CGRect.null) { $0.union($1) }
            let left = body.filter { $0.minX < all.minX + 20 }.map { $0.midY }.max()!, right = body.filter { $0.maxX > all.maxX - 20 }.map { $0.midY }.max()!
            return (left, right)
        }
        let level = try rims(6), flying = try rims(2.5)
        XCTAssertEqual(level.0, level.1, accuracy: 3, "level while waiting")
        XCTAssertGreaterThan(flying.1 - flying.0, 10, "mid-flight the right rim is lower")
    }

    // MARK: 3. the hover

    func testItHoversThreeUnitsUpAndDownEveryTwoSecondsWhileItWaitsInTheAir() throws {
        let r = try reel("m6-fly")
        let s = actor(r, "across", "saucer")
        // landed in the air at [700, 1150] at 5 s, waits to 8 s
        XCTAssertEqual(HouseReel.state(s, 5).pos.y, 1150, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(s, 5.5).pos.y, 1147, accuracy: 1e-9, "3 up after half a second")
        XCTAssertEqual(HouseReel.state(s, 6).pos.y, 1150, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(s, 6.5).pos.y, 1153, accuracy: 1e-9, "3 down")
        XCTAssertEqual(HouseReel.state(s, 7).pos.y, 1150, accuracy: 1e-9, "every 2 seconds")
        for k in 0...60 {
            let t = 5 + 3 * Double(k) / 60
            XCTAssertEqual(HouseReel.state(s, t).pos.x, 700)
            XCTAssertLessThanOrEqual(abs(HouseReel.state(s, t).pos.y - 1150), HouseReel.hoverHeight + 1e-9)
        }
        // the hover runs on from a say into a wait without a jump: hover starts in the air and has no fly before 7 s
        let h = actor(r, "hover", "saucer")
        XCTAssertTrue(HouseReel.aloft(h, 0), "it starts above the ground")
        for k in 1...140 {
            let t = 7.0 * Double(k) / 140, dt = 7.0 / 140
            XCTAssertLessThan(abs(HouseReel.state(h, t).pos.y - HouseReel.state(h, t - dt).pos.y), 0.5, "t \(t)")
        }
        XCTAssertEqual(HouseReel.state(h, 3.5).pos.y, 1303, accuracy: 1e-9, "the phase carries over the say's end at 3 s: 1¾ cycles in, 3 down")
        // landed, it doesn't hover
        let l = actor(r, "land", "saucer")
        for t in stride(from: 5.0, through: 9, by: 0.25) { XCTAssertEqual(HouseReel.state(l, t).pos, CGPoint(x: 700, y: 1640)) }
    }

    // MARK: 4. landing

    func testLandingSetsItDownWithItsLandedVariantAndTheNextFlyDropsIt() throws {
        let r = try reel("m6-fly")
        let l = actor(r, "land", "saucer")
        XCTAssertTrue(HouseReel.aloft(l, 4.9))
        XCTAssertFalse(HouseReel.landedLook(l, 4.9), "the legs come down when it lands, not before")
        XCTAssertFalse(HouseReel.aloft(l, 5))
        XCTAssertTrue(HouseReel.landedLook(l, 5))
        XCTAssertTrue(HouseReel.landedLook(l, 8.9))
        XCTAssertTrue(HouseReel.aloft(l, 9.1), "the next fly lifts off")
        XCTAssertFalse(HouseReel.landedLook(l, 9.1), "and drops the variant")
        // drawn: the LANDED legs reach the ground line at y 1640 only while landed
        func foot(_ t: Double) throws -> CGFloat {
            saucer(try frame(r, "land", t), l, t).map(\.maxY).max()!
        }
        XCTAssertEqual(try foot(8.9), 1640, accuracy: 1.5, "eros has walked off to x 1150 by then")
        XCTAssertLessThan(try foot(4.99), 1640 - 0.6 * 60, "in the air, the body's foot is well above its ground line")
        // a land above the ground is moved down to where the ground starts, and noted
        let p = try reel("m6-problems")
        XCTAssertEqual(HouseReel.state(actor(p, "land-in-the-air", "saucer"), 3).pos, CGPoint(x: 800, y: HouseWorld.horizon))
        XCTAssertEqual(HouseReel.state(actor(p, "land-in-a-room", "saucer"), 3).pos, CGPoint(x: 800, y: HouseWorld.wallLine))
        XCTAssertTrue(p.notes.contains("note: scene land-in-the-air actor saucer action 1: there is no ground under [800, 1200]; it lands at y 1450, where the ground starts"))
        XCTAssertTrue(p.notes.contains("note: scene land-in-a-room actor saucer action 1: there is no ground under [800, 1600]; it lands at y 1660, where the ground starts"))
    }

    // MARK: 5. riders

    func testRidersGetOutOnlyOnceItHasLanded() throws {
        let r = try reel("m6-fly")
        XCTAssertEqual(r.problems, [])
        let p = r.plans[scene(r, "land")]
        let eros = p.actors.firstIndex { $0.name == "eros" }!
        // inside (hidden) while it flies in, out at its door once landed at 5 s, then walks to [1150, 1660]
        XCTAssertNotNil(HouseReel.ride(p, eros, 2))
        XCTAssertNil(HouseReel.ride(p, eros, 5.1))
        XCTAssertEqual(HouseReel.state(p.actors[eros], 7).pos, CGPoint(x: 1150, y: 1660))
        // in the air, a board and an alight are refused
        let q = try reel("m6-problems")
        XCTAssertTrue(q.problems.contains("scene board-aloft actor eros action 1: saucer is in the air then; a board needs it landed (a fly with land: true); it is left out"))
        XCTAssertTrue(q.problems.contains("scene board-aloft actor tanna action 1: saucer is in the air then; an alight needs it landed (a fly with land: true); it is left out"))
    }

    // MARK: 6. --check

    func testCheckReportsEveryFlyingProblem() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("m6-problems.reel").path)
        let expected = [
            "scene not-fliers actor car action 1: car (stock/settings/saloon-car) cannot fly: only a vehicle with moves_by fly can (this one has moves_by roll); it is left out",
            "scene not-fliers actor tanna action 1: tanna (plan-9/cast/tanna) cannot fly: only a vehicle with moves_by fly can (this one has moves_by walk); it is left out",
            "scene saucer-drives actor saucer action 1: saucer (plan-9/settings/flying-saucer) flies (moves_by fly): drive is for vehicles that roll; use fly, or wait to stay put; it is left out",
            "scene saucer-drives actor saucer action 2: a flying vehicle can fly, say, think and wait; walk is left out",
            "scene saucer-drives actor saucer action 4: saucer (plan-9/settings/flying-saucer) flies (moves_by fly): park is for vehicles that roll; use fly, or wait to stay put; it is left out",
            "scene board-aloft actor eros action 1: saucer is in the air then; a board needs it landed (a fly with land: true); it is left out",
            "scene board-aloft actor tanna action 1: saucer is in the air then; an alight needs it landed (a fly with land: true); it is left out",
            "scene bad-flies actor saucer action 1: a fly needs a \"to\": an [x, y], off-left, off-right or off-top; it is left out",
            "scene bad-flies actor saucer action 2: a fly's \"to\" names the spot field.landing, but house drawings have no spots yet; use an [x, y]; it is left out",
            "scene bad-flies actor saucer action 3: a fly's \"to\" must be an [x, y], off-left, off-right or off-top; it is left out",
            "scene bad-flies actor saucer action 4: a fly off-top leaves the picture, so it cannot land; land is ignored",
            "scene bad-flies actor saucer action 5: land must be true or false; it is ignored",
            "scene bad-flies actor saucer action 5: \"pose\" is not used on fly; it is ignored",
            "scene bad-flies actor saucer action 6: \"land\" is for fly; it is ignored",
        ]
        XCTAssertEqual(Set(c.problems), Set(expected))
        XCTAssertEqual(c.problems.count, expected.count)
        // a drive by a saucer that never flies in its scene gets the same message as before M6 gave in other words
        let o = try reel("m3-others")
        XCTAssertTrue(o.problems.contains("scene saucer actor saucer action 3: saucer (plan-9/settings/flying-saucer) flies (moves_by fly): drive is for vehicles that roll; use fly, or wait to stay put; it is left out"))
        // fly is read as written, never by meaning or typo, and staging/1's verb table is untouched
        XCTAssertTrue(HouseReel.isFly(" Fly "))
        XCTAssertFalse(HouseReel.isFly("flies"))
        let fly = HouseFlyTests.okCheck("m6-fly")
        XCTAssertEqual(fly.problems, [])
    }
    static func okCheck(_ n: String) -> StageReference.Check { HouseReel.check(reels.appendingPathComponent(n + ".reel").path) }

    // MARK: 7. reels with no fly are as before

    func testAReelWithNoFlyHasNoFlightAndDrawsAsBefore() throws {
        // every house reel but M6's: no actor flies, none is laid out at a flier's height, nothing tilts or swaps a
        // variant, so render() hands HouseScene the items it did before M6 (the still identity is checked by the gate's
        // parity step and the hand-back's StageRender comparison against 5eb6912)
        let fm = FileManager.default
        var dirs = [Self.reels, HouseGoldenTests.house.appendingPathComponent("productions")]
        dirs.removeAll { !fm.fileExists(atPath: $0.path) }
        var checked = 0
        for d in dirs {
            for f in try fm.contentsOfDirectory(atPath: d.path).sorted() where f.hasSuffix(".reel") && !f.hasPrefix("m6-") && !f.hasPrefix("sl1-") && !f.hasPrefix("sw1-") {
                guard let r = try? HouseReel(path: d.appendingPathComponent(f).path) else { continue }
                for p in r.plans {
                    for a in p.actors {
                        XCTAssertNil(a.layoutY, "\(f) \(p.id) \(a.name)")
                        XCTAssertFalse(a.flying, "\(f) \(p.id) \(a.name)")
                    }
                }
                checked += 1
            }
        }
        XCTAssertGreaterThan(checked, 20)
    }
}
