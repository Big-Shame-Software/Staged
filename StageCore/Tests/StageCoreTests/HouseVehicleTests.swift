import XCTest
import CoreGraphics
@testable import StageCore

/// Vehicles in house reels (M3, D-0055; FORMAT-2 §4.5, §15.1): a vehicle drives along its lane with turning wheels,
/// parks at the kerb and stops; people board and alight, and inside they show only as heads in the windows the
/// drawing's `vehicle` block names. The scenes are `m3-vehicles`, `m3-still` and `m3-problems` in Tests/house/reels/;
/// the cars with windows are fixtures in Tests/house/m3-catalogue/ (HouseStyle's stock saloon car with a block).
final class HouseVehicleTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func actor(_ r: HouseReel, _ s: String, _ name: String) -> HouseReel.Actor { r.plans[scene(r, s)].actors.first { $0.name == name }! }
    func index(_ r: HouseReel, _ s: String, _ name: String) -> Int { r.plans[scene(r, s)].actors.firstIndex { $0.name == name }! }
    func frame(_ r: HouseReel, _ s: String, _ t: Double) throws -> HouseFrame { try HouseReel.render(r.plans[scene(r, s)], t: t, recipes: r.recipes) }
    func box(_ f: HouseFrame, _ part: String) -> CGRect {
        f.marks.filter { $0.part == part }.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
    }
    /// Whether any person is drawn whole in the frame (people have legs; cars don't).
    func legs(_ f: HouseFrame) -> Int { f.marks.filter { $0.part.hasPrefix("leg-") }.count }
    static func fixture(_ key: String) throws -> HouseRecipe {
        try HouseRecipe(data: Data(contentsOf: HouseGoldenTests.house.appendingPathComponent("m3-catalogue/recipes/\(key).json")))
    }

    // MARK: 1. driving: along the lane, speeding up and slowing down, the wheels turning

    func testADriveKeepsToItsLaneAndEndsWhereTold() throws {
        let r = try reel("m3-vehicles")
        let car = actor(r, "drive-park", "car")
        // drive to x 500 over 4 s: the lane (y 1840) is kept the whole way, x only grows
        var last = -CGFloat.infinity
        for k in 0...80 {
            let t = 4.0 * Double(k) / 80
            let s = HouseReel.state(car, t)
            XCTAssertEqual(s.pos.y, 1840, accuracy: 1e-9, "t \(t)")
            XCTAssertGreaterThanOrEqual(s.pos.x, last, "t \(t)")
            last = s.pos.x
        }
        XCTAssertEqual(HouseReel.state(car, 4).pos.x, 500, accuracy: 1e-9)
        // it speeds up and slows down: the first and last tenths of a second cover less than an even pace would
        let even = (500.0 - -400.0) / 4 * 0.1
        XCTAssertLessThan(HouseReel.state(car, 0.1).pos.x - -400, CGFloat(even) / 2)
        XCTAssertLessThan(500 - HouseReel.state(car, 3.9).pos.x, CGFloat(even) / 2)
        XCTAssertFalse(HouseReel.state(car, 2).flip, "the drawing faces right and drives right")
    }

    func testTheWheelsTurnByTheDistanceRolled() throws {
        let r = try reel("m3-vehicles")
        let car = actor(r, "drive-park", "car")
        // the roll is the distance covered, in drawing units
        XCTAssertEqual(HouseReel.rolled(car, 0), 0)
        XCTAssertEqual(HouseReel.rolled(car, 4), 900, accuracy: 1e-9)
        for t in stride(from: 0.0, through: 4, by: 0.25) {
            XCTAssertEqual(HouseReel.rolled(car, t), HouseReel.state(car, t).pos.x + 400, accuracy: 1e-6, "t \(t)")
        }
        // the rig turns each wheel piece about its pivot by roll / radius: a quarter turn moves the hub dot of the
        // saloon's back wheel (pivot 411, 956; dot centred at 417.5, 950.5) a quarter of the way round
        let recipe = try Self.fixture("fixture/settings/saloon-with-windows")
        let rad = HouseRig.wheelRadii(HouseRig.shown(recipe, variants: []).map(\.add))[HouseRig.wheelKey(CGPoint(x: 411, y: 956))]!
        XCTAssertEqual(rad, 24)
        func hub(_ roll: CGFloat) -> CGPoint {
            var st = HouseItemStyle(); st.roll = roll
            let m = HouseRig.marks(recipe, style: st).filter { $0.part == "wheel" }.map { $0.path.boundingBoxOfPath }
            let dot = m.filter { $0.width < 8 && $0.minX > 405 && $0.maxX < 430 }.first!
            return CGPoint(x: dot.midX, y: dot.midY)
        }
        let p0 = hub(0), p1 = hub(rad * .pi / 2)
        // clockwise on screen (y down) for a car going right: (dx, dy) -> (-dy, dx)
        let d0 = CGPoint(x: p0.x - 411, y: p0.y - 956), d1 = CGPoint(x: p1.x - 411, y: p1.y - 956)
        XCTAssertEqual(d1.x, -d0.y, accuracy: 0.01)
        XCTAssertEqual(d1.y, d0.x, accuracy: 0.01)
        // and the frame shows it: the back wheel's marks differ between two times while driving
        let a = box(try frame(r, "drive-park", 1), "wheel"), b = box(try frame(r, "drive-park", 1.1), "wheel")
        XCTAssertNotEqual(a.width, 0)
        XCTAssertNotEqual(a, b)
    }

    func testAVehicleFacingLeftFlipsToDriveRightAndTurnsItsWheelsTheOtherWay() throws {
        let r = try reel("m3-vehicles")
        let car = actor(r, "facing-left", "car")
        XCTAssertFalse(HouseReel.state(car, 1.5).flip, "drawn facing left, driving left: as drawn")
        XCTAssertTrue(HouseReel.state(car, 4.5).flip, "driving right: mirrored")
        let recipe = try Self.fixture("fixture/settings/saloon-facing-left")
        XCTAssertEqual(recipe.vehicle?.facesLeft, true)
        // a drawing facing left turns its wheels anticlockwise for the same roll
        func wheels(_ left: Bool) -> [CGRect] {
            var st = HouseItemStyle(); st.roll = 10; st.facesLeft = left
            return HouseRig.marks(recipe, style: st).filter { $0.part == "wheel" }.map { $0.path.boundingBoxOfPath }
        }
        func back(_ left: Bool) -> [CGRect] {
            var st = HouseItemStyle(); st.roll = -10; st.facesLeft = left
            return HouseRig.marks(recipe, style: st).filter { $0.part == "wheel" }.map { $0.path.boundingBoxOfPath }
        }
        XCTAssertEqual(wheels(true), back(false))
    }

    func testFarWheelsAreDrawnBehindTheBodyAndNearWheelsInFront() throws {
        // FORMAT-2 §15.3: the fixture's far wheels are `wheel-far` (steps 4 and 5, after the body in step order)
        let r = try Self.fixture("fixture/settings/saloon-with-windows")
        let order = HouseRig.shown(r, variants: []).map(\.add.part)
        let body = order.firstIndex(of: "body")!
        XCTAssertEqual(order.filter { $0 == "wheel-far" }.count, 4)
        XCTAssertTrue(order.indices.filter { order[$0] == "wheel-far" }.allSatisfy { $0 < body }, "\(order)")
        XCTAssertTrue(order.indices.filter { order[$0] == "wheel" }.allSatisfy { $0 > body }, "\(order)")
        // the drawing sheet's order agrees, and far wheels turn too
        XCTAssertEqual(HouseRecipeDraw.rank("wheel-far"), HouseRecipeDraw.rank("leg-far"))
        func far(_ roll: CGFloat) -> [CGRect] {
            var st = HouseItemStyle(); st.roll = roll
            return HouseRig.marks(r, style: st).filter { $0.part == "wheel-far" }.map { $0.path.boundingBoxOfPath }
        }
        XCTAssertNotEqual(far(0), far(12))
        // in the frame, the first car marks are the far wheels, and the near wheels come after the body
        let f = try frame(try reel("m3-vehicles"), "drive-park", 2)
        let parts = f.marks.map(\.part).filter { ["wheel-far", "wheel", "body"].contains($0) }
        XCTAssertEqual(parts.first, "wheel-far")
        XCTAssertEqual(parts.last, "wheel")
    }

    // MARK: 2. parking and stopping

    func testParkPullsInToTheKerbAndStopHolds() throws {
        let r = try reel("m3-vehicles")
        let car = actor(r, "drive-park", "car")
        // park to x 700 over 4 to 6 s: the street's road is 1700 to 1880, so the kerb place is 1720
        let end = HouseReel.state(car, 6).pos
        XCTAssertEqual(end.x, 700, accuracy: 1e-9)
        XCTAssertEqual(end.y, 1720, accuracy: 1e-9)
        let mid = HouseReel.state(car, 5).pos
        XCTAssertTrue(mid.y < 1840 && mid.y > 1720, "it pulls in on the way")
        // stop holds it, and the wheels stop turning
        XCTAssertEqual(HouseReel.state(car, 6.9).pos, end)
        XCTAssertEqual(HouseReel.rolled(car, 6.9), HouseReel.rolled(car, 6))
        XCTAssertEqual(r.plans[scene(r, "drive-park")].duration, 7, accuracy: 1e-9)
    }

    func testADriveAfterParkingGoesBackToItsLaneAndOffThePicture() throws {
        let r = try reel("m3-vehicles")
        let car = actor(r, "board", "car")
        // parked at 1720 at the start; road-right is past the camera's right edge (x 100 + w 1200), in its lane
        let start = HouseReel.state(car, 0).pos
        XCTAssertEqual(start.y, 1720)
        let end = HouseReel.state(car, 7.5).pos
        XCTAssertEqual(end.x, 1340, accuracy: 1e-9)
        XCTAssertEqual(end.y, 1720, accuracy: 1e-9, "it started parked in the road band, so 1720 is its lane")
    }

    // MARK: 3. board and alight, with the head in the window

    func testBoardHidesThePersonAndShowsTheHeadInTheBackWindow() throws {
        let r = try reel("m3-vehicles")
        let p = r.plans[scene(r, "board")]
        let kit = index(r, "board", "kit"), car = index(r, "board", "car"), robin = index(r, "board", "robin")
        // the driver is inside the whole time, in the front window; Kit gets in at the end of the board (3 s)
        let fixture = try Self.fixture("fixture/settings/saloon-with-windows")
        let front = fixture.vehicle!.windows.first { $0.name == "front" }!.box, back = fixture.vehicle!.windows.first { $0.name == "back" }!.box
        let rd = p.rides.first { $0.rider == robin }!, rk = p.rides.first { $0.rider == kit }!
        XCTAssertEqual(rd.vehicle, car); XCTAssertEqual(rd.t0, 0); XCTAssertEqual(rd.window, front)
        XCTAssertEqual(rk.t0, 3, accuracy: 1e-9); XCTAssertEqual(rk.window, back)
        XCTAssertEqual(rk.t1, .infinity)
        // before: Kit walks to the door, drawn whole; after: no person is drawn whole, and two heads sit in windows
        let before = try frame(r, "board", 1), after = try frame(r, "board", 3.2)
        XCTAssertGreaterThan(legs(before), 0)
        XCTAssertEqual(legs(after), 0)
        XCTAssertGreaterThan(after.marks.filter { $0.part == "rider" }.count, 0)
        // each head is clipped to its window, in the world: the window boxes placed where the car is
        let a = actor(r, "board", "car"), s = HouseReel.state(a, 3.2)
        for m in after.marks where m.part == "rider" {
            let c = m.clip!.boundingBoxOfPath
            let w0 = a.world(CGPoint(x: front.minX, y: front.minY), pos: s.pos, flip: s.flip)
            let b0 = a.world(CGPoint(x: back.minX, y: back.minY), pos: s.pos, flip: s.flip)
            XCTAssertTrue(abs(c.minX - w0.x) < 0.01 || abs(c.minX - b0.x) < 0.01, "clip \(c)")
        }
        // Kit stood at the door, just behind the car's ground line, before getting in
        let k = actor(r, "board", "kit"), ks = HouseReel.state(k, 2.8)
        let door = a.world(fixture.vehicle!.door!, pos: HouseReel.state(a, 2.8).pos, flip: false)
        XCTAssertEqual(ks.pos.y, door.y - HouseReel.doorBehind, accuracy: 1e-9)
        XCTAssertEqual(ks.pos.x + (ks.flip ? k.hipR : k.hipL), door.x, accuracy: 1e-9)
        // the heads ride with the car as it drives off
        let later = try frame(r, "board", 6)
        XCTAssertGreaterThan(box(later, "rider").minX, box(after, "rider").minX + 50)
    }

    func testAlightStartsInsideStepsOutAtTheDoorAndWalksToTo() throws {
        let r = try reel("m3-vehicles")
        let p = r.plans[scene(r, "alight")]
        let kit = index(r, "alight", "kit")
        // Kit has no start: a first action (after a wait) that is an alight starts them inside, at the door
        let rk = p.rides.first { $0.rider == kit }!
        XCTAssertEqual(rk.t0, 0); XCTAssertEqual(rk.t1, 1, accuracy: 1e-9)
        XCTAssertNotNil(rk.window)
        let k = actor(r, "alight", "kit"), car = actor(r, "alight", "car")
        let door = car.world(car.doorPoint, pos: car.start, flip: false)
        let out = HouseReel.state(k, 1.2)
        XCTAssertEqual(out.pos.y, door.y - HouseReel.doorBehind, accuracy: 1e-9)
        XCTAssertEqual(out.pos.x + (out.flip ? k.hipR : k.hipL), door.x, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(k, 4).pos, CGPoint(x: 900, y: 1600))
        // drawn whole only once out: robin (the driver) stays inside
        XCTAssertEqual(legs(try frame(r, "alight", 0.5)), 0)
        XCTAssertGreaterThan(legs(try frame(r, "alight", 2)), 0)
        XCTAssertEqual(r.problems.filter { $0.contains("alight") }, [])
    }

    func testABalloonFromInsidePointsAtTheHeadInTheWindow() throws {
        let r = try reel("m3-vehicles")
        let p = r.plans[scene(r, "alight")]
        let car = actor(r, "alight", "car")
        let fixture = try Self.fixture("fixture/settings/saloon-with-windows")
        let front = fixture.vehicle!.windows.first { $0.name == "front" }!.box
        // robin says "Mind the step." from the driver's seat, 0 to 2 s
        let f = try frame(r, "alight", 0.5)
        let lay = HouseReel.textLayout(p, at: 0.5, view: f.viewBox)
        XCTAssertEqual(lay.balloons.count, 1)
        let l = car.world(CGPoint(x: front.minX, y: front.minY), pos: car.start, flip: false)
        let rr = car.world(CGPoint(x: front.maxX, y: front.maxY), pos: car.start, flip: false)
        let tip = lay.balloons[0].spec.head!
        XCTAssertTrue(tip.x > l.x && tip.x < rr.x, "the balloon's tail points into the driver's window")
        XCTAssertTrue(tip.y >= l.y - 1 && tip.y < rr.y)
    }

    func testWithNoWindowsRidersAreHiddenAndTheCheckSaysSo() throws {
        let r = try reel("m3-vehicles")
        let p = r.plans[scene(r, "no-windows")]
        XCTAssertTrue(r.notes.contains("note: scene no-windows actor car: its drawing has no windows; people inside it are not shown"))
        XCTAssertNil(p.rides.first!.window)
        let inside = try frame(r, "no-windows", 4.5)
        XCTAssertEqual(legs(inside), 0)
        XCTAssertEqual(inside.marks.filter { $0.part == "rider" }.count, 0)
        // Kit steps out at the drawing's middle once the car has stopped (6 s) and walks to [1200, 1600]
        XCTAssertGreaterThan(legs(try frame(r, "no-windows", 8)), 0)
        XCTAssertEqual(HouseReel.state(actor(r, "no-windows", "kit"), 12).pos, CGPoint(x: 1200, y: 1600))
        XCTAssertTrue(r.notes.contains { $0.contains("y 1500 is off the road; the vehicle keeps to the lane at 1760") })
    }

    // MARK: 4. a vehicle that never moves draws as it did

    func testAVehicleThatNeverMovesDrawsByteIdentically() throws {
        let r = try reel("m3-still")
        XCTAssertEqual(r.problems, [])
        func pixels(_ s: String, _ t: Double) -> Data {
            let im = r.image(scene: scene(r, s), t: t, width: 1100)!
            return im.dataProvider!.data! as Data
        }
        let piece = pixels("piece", 0.5)
        XCTAssertEqual(pixels("actor", 0.5), piece)
        XCTAssertEqual(pixels("actor-stops", 0.5), piece)
        XCTAssertEqual(pixels("actor-stops", 2.9), piece)
    }

    // MARK: 5. the words, read as written, and the check's problems

    func testTheVehicleWordsAreReadAsWritten() throws {
        let r = try reel("m3-vehicles")
        XCTAssertEqual(r.fallbacks, [])
        XCTAssertEqual(r.problems, [])
        // "park" is two edits from "walk" and "drive" two from "give": neither falls back to them
        XCTAssertTrue(HouseReel.waitsInside("stand", posed: false))
        XCTAssertFalse(HouseReel.waitsInside("park", posed: false))
        XCTAssertFalse(HouseReel.waitsInside("walk", posed: false))
        XCTAssertFalse(HouseReel.waitsInside("stand", posed: true))
    }

    func testTheCheckReportsVehicleMistakes() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("m3-problems.reel").path)
        let expected = [
            "scene no-road actor car action 1: a drive needs a road: a street place, or a place whose env has a road with y0 and y1; it is left out",
            "scene board-a-person actor kit action 1: into names robin, which is not a vehicle in this scene; it is left out",
            "scene alight-nowhere actor robin action 1: an alight needs a \"to\" of [x, y], where the person walks once out; it is left out",
            "scene person-drives actor robin action 1: only a vehicle can drive; it is left out",
            "scene person-drives actor robin action 2: only a vehicle can park; it is left out",
            "scene car-walks actor car action 1: a vehicle can drive, stop, park, say, think and wait; walk is left out",
            "scene car-walks actor car action 2: a drive needs a \"to\": an x, an [x, y], road-left or road-right; it is left out",
            "scene board-moving actor kit action 1: car is moving then; it is left out",
            "scene bad-driver actor car: driver must name another actor in this scene; it is ignored",
            "scene inside-walks actor robin action 1: robin is inside car; only alight, say, think and waits work there; it is left out",
        ]
        XCTAssertEqual(Set(c.problems), Set(expected))
        XCTAssertEqual(c.problems.count, expected.count)
        XCTAssertEqual(c.fallbacks, [])
    }

    func testAVehicleThatDoesNotRollActsAsBeforeAndACarMayTalk() throws {
        let r = try reel("m3-others")
        // a saucer (moves_by fly) walks and speaks as any actor did before M3; only drive is refused
        let saucer = actor(r, "saucer", "saucer")
        XCTAssertEqual(HouseReel.state(saucer, 3).pos, CGPoint(x: 900, y: 1300))
        XCTAssertEqual(r.plans[scene(r, "saucer")].balloons.count, 1)
        // a car may say and wait, keeping its place; a walk is refused
        let car = actor(r, "car-talks", "car")
        XCTAssertEqual(r.plans[scene(r, "car-talks")].balloons.count, 1)
        XCTAssertEqual(HouseReel.state(car, 2.5).pos, CGPoint(x: 520, y: 1840))
        XCTAssertEqual(HouseReel.state(car, 5).pos, CGPoint(x: 800, y: 1840), "the drive after the refused walk")
        XCTAssertEqual(Set(r.problems), [
            "scene saucer actor saucer action 3: saucer (plan-9/settings/flying-saucer) flies (moves_by fly): drive is for vehicles that roll; use fly, or wait to stay put; it is left out",
            "scene car-talks actor car action 3: a vehicle can drive, stop, park, say, think and wait; walk is left out"])
        // a word near a vehicle verb is not one: it falls back as before, never to drive
        XCTAssertNotEqual(StagePlay.resolveVerb("drve").0, "drive")
        XCTAssertFalse(HouseReel.vehicleVerbs.contains("drives"))
    }

    // MARK: 6. the recipe's vehicle block

    func testTheVehicleBlockIsReadStrictly() throws {
        let base = try JSONSerialization.jsonObject(with: Data(contentsOf: HouseGoldenTests.house
            .appendingPathComponent("m3-catalogue/recipes/fixture/settings/saloon-with-windows.json"))) as! [String: Any]
        let ok = try HouseRecipe(json: base)
        XCTAssertEqual(ok.vehicle?.windows.map(\.name), ["front", "back"], "front-most first")
        XCTAssertEqual(ok.vehicle?.driverWindow, "front")
        XCTAssertEqual(ok.vehicle?.door, CGPoint(x: 473, y: 980))
        XCTAssertTrue(ok.rolls)
        func bad(_ block: Any) {
            var o = base; o["vehicle"] = block
            XCTAssertThrowsError(try HouseRecipe(json: o), "\(block)")
        }
        bad(["faces": "up"])
        bad(["windows": ["a": [1, 2, 3]]])
        bad(["windows": ["a": [1, 2, 0, 4]]])
        bad(["windows": ["a": [1, 2, 3, 4]], "driver": "b"])
        bad(["door": [1]])
        bad(["seats": 4])
        bad("front")
        // the driver's window defaults to the front-most; with no block a vehicle still rolls
        var o = base; o["vehicle"] = ["windows": ["a": [400, 880, 20, 20], "b": [500, 880, 20, 20]]]
        XCTAssertEqual(try HouseRecipe(json: o).vehicle?.driverWindow, "b")
        o["vehicle"] = nil
        XCTAssertNil(try HouseRecipe(json: o).vehicle)
        // a block on something that isn't a vehicle is not read
        o["kind"] = "prop"; o["vehicle"] = ["faces": "up"]
        XCTAssertNil(try HouseRecipe(json: o).vehicle)
        // what rolls: a vehicle that says roll, or says nothing and has wheels; a saucer flies
        let saucer = try HouseRigTests.recipe("plan-9/settings/flying-saucer")
        XCTAssertFalse(saucer.rolls)
        XCTAssertTrue(try HouseRigTests.recipe("stock/settings/saloon-car").rolls)
        XCTAssertTrue(try HouseRigTests.recipe("examples/pip-the-little-coupe").rolls)
    }
}
