import XCTest
import CoreGraphics
@testable import StageCore

/// Seat points (SEAT-S, FORMAT-2 §20): a drawing's `seats` block says where people sit on it, and `sit on` puts the
/// hips at the point, the feet on its `feet` line, facing its `face`, drawn over the piece (or under it when `inside`),
/// sorted at the piece's ground line. The drawings are the fixtures in Tests/house/seat-catalogue/; Staged's
/// Tests/house/catalogue copies carry no seats, so old reels play as before.
final class HouseSeatTests: XCTestCase {
    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static let catalogue = HouseGoldenTests.house.appendingPathComponent("seat-catalogue/recipes")
    static let robin = "stock/cast/robin-the-grown-up", kit = "stock/cast/kit-the-child"
    static let sit: HousePose = try! HousePose(named: "sit")

    // MARK: helpers

    /// A one-scene room reel naming the seat catalogue: pieces as [id: (use, x, y, flip)], actors by name with a start
    /// and their actions.
    func reel(pieces: [(id: String, use: String, x: CGFloat, y: CGFloat, flip: Bool)],
              actors: [(name: String, use: String, start: CGPoint, scale: CGFloat)],
              actions: [[String: Any]], vehicles: [(name: String, use: String, start: CGPoint)] = [], scale: [String: Double] = [:]) throws -> HouseReel {
        var acts: [String: Any] = [:], start: [String: Any] = [:]
        for a in actors {
            acts[a.name] = ["use": a.use, "scale": Double(a.scale)]
            start[a.name] = [Double(a.start.x), Double(a.start.y)]
        }
        for v in vehicles { acts[v.name] = ["use": v.use]; start[v.name] = [Double(v.start.x), Double(v.start.y)] }
        let top: [String: Any] = [
            "format": "staging/2", "title": "Seat points", "needs": "1.0", "catalogue": "../seat-catalogue",
            "places": ["room": ["frame": "room", "time": "day"]],
            "scenes": [[
                "id": "s", "place": "room",
                "pieces": pieces.map { p -> [String: Any] in
                    var d: [String: Any] = ["id": p.id, "use": p.use, "x": Double(p.x), "y": Double(p.y), "flip": p.flip]
                    if let s = scale[p.id] { d["scale"] = s }
                    return d
                },
                "actors": acts, "start": start, "actions": actions,
            ]],
        ]
        return try HouseReel(data: JSONSerialization.data(withJSONObject: top), reelDir: Self.reels)
    }
    /// A sit; actions play one after another per actor, and sits that start together take seats in actor-name order.
    func sit(_ who: String, on: String, seat: Any? = nil, seconds: Double = 2) -> [String: Any] {
        var d: [String: Any] = ["actor": who, "verb": "sit", "on": on, "seconds": seconds]
        if let s = seat { d["seat"] = s }
        return d
    }
    func actor(_ r: HouseReel, _ name: String) -> HouseReel.Actor { r.plans[0].actors.first { $0.name == name }! }
    func drawing(_ use: String) throws -> HouseRecipe { try HouseRecipe(data: Data(contentsOf: Self.catalogue.appendingPathComponent(use + ".json"))) }

    /// Where the actor's hip really is at t, in world units: the middle of the rig's leg pivots, mirrored when it faces left.
    func hipX(_ a: HouseReel.Actor, _ t: Double) -> CGFloat {
        let s = HouseReel.state(a, t)
        let sp = HouseRig.span(a.recipe, variants: a.variants)
        let hx = HouseRig.hip(HouseRig.shown(a.recipe, variants: a.variants).map(\.add))!.x
        return s.pos.x + ((s.flip ? sp.left + sp.right - hx : hx) - sp.left) * a.scale
    }
    /// The drawn left edge of a fixture drawing, in canvas units: its leftmost built placement.
    func left(_ use: String) throws -> CGFloat {
        let r = try drawing(use)
        return HouseRecipeDraw.placements(r).filter { !r.steps[$0.step].variant }.map(\.add.x).min()!
    }
    /// The order HouseScene draws the frame's items in at t (back to front), as indices into the frame's items.
    func order(_ r: HouseReel, _ t: Double) -> [Int] {
        let items = HouseReel.frameItems(r.plans[0], t: t)
        return items.indices.sorted { a, b in
            let la = num(items[a]["layer"]) ?? 0, lb = num(items[b]["layer"]) ?? 0
            return la != lb ? la < lb : HouseScene.sortY(items[a]) < HouseScene.sortY(items[b])
        }
    }
    func pieceIndex(_ r: HouseReel, _ id: String) -> Int { r.plans[0].base.firstIndex { $0["id"] as? String == id }! }
    /// Whether `a` is drawn after (over) `b` at t.
    func over(_ r: HouseReel, _ a: Int, _ b: Int, _ t: Double) -> Bool {
        let o = order(r, t)
        return o.firstIndex(of: a)! > o.firstIndex(of: b)!
    }

    // MARK: 1. the block in the drawing

    func testTheSeatsBlockIsReadAndRefusedAsFormatTwoSaysTwentyOne() throws {
        let sofa = try drawing("fixture/interiors/horsehair-sofa")
        XCTAssertEqual(sofa.seats, [HouseSeat(at: CGPoint(x: 459, y: 945)), HouseSeat(at: CGPoint(x: 541, y: 945))], "numbered in the order written")
        let boat = try drawing("fixture/settings/rowboat")
        XCTAssertEqual(boat.seats?.map(\.inside), [true, true, true])
        XCTAssertEqual(boat.seats?.first?.feet, 968)
        XCTAssertEqual(try drawing("fixture/interiors/bunk").seats?.last?.facesLeft, true)
        XCTAssertNil(try drawing("stock/interiors/kitchen-chair").seats, "no block: no seats")

        let base = try JSONSerialization.jsonObject(with: Data(contentsOf: Self.catalogue.appendingPathComponent("fixture/interiors/kitchen-chair.json"))) as! [String: Any]
        func refused(_ block: Any, _ why: String, file: StaticString = #filePath, line: UInt = #line) {
            var o = base; o["seats"] = block
            XCTAssertThrowsError(try HouseRecipe(json: o), "\(block)", file: file, line: line) { e in
                XCTAssertTrue("\(e)".contains(why), "\(e) should say \(why)", file: file, line: line)
            }
        }
        let ok: [String: Any] = ["at": [505, 950]]
        refused(ok, "a list of 1 to 8")
        refused([] as [Any], "a list of 1 to 8")
        refused(Array(repeating: ok, count: 9), "a list of 1 to 8")
        refused([ok, "chair"], "seat 2: not an object")
        refused([["at": [505, 950], "height": 3]], "seat 1 height: only at, face, feet, inside and step")
        refused([["face": "right"]], "seat 1 at")
        refused([["at": [505]]], "seat 1 at")
        refused([["at": ["505", 950]]], "seat 1 at")
        refused([["at": [true, 950]]], "seat 1 at")
        refused([["at": [1001, 950]]], "outside the canvas")
        refused([["at": [505, -1]]], "outside the canvas")
        refused([["at": [505, 950], "face": "front"]], "front is not supported yet")
        refused([["at": [505, 950], "face": "up"]], "seat 1 face: left or right")
        refused([["at": [505, 950], "feet": 940]], "above the seat")
        refused([["at": [505, 950], "feet": 1200]], "outside the canvas")
        refused([["at": [505, 950], "feet": "980"]], "seat 1 feet")
        refused([["at": [505, 950], "inside": "yes"]], "inside: true or false")
        refused([["at": [505, 950], "inside": 1]], "inside: true or false")
        refused([["at": [505, 950], "feet": 970, "step": "yes"]], "seat 1 step: true or false")
        refused([["at": [505, 950], "feet": 970, "step": 1]], "seat 1 step: true or false")
        refused([["at": [505, 950], "step": true]], "seat 1 step: true needs feet")
        // the edges are inside: a point on the canvas's edge, feet level with the seat, eight seats
        var o = base
        o["seats"] = [["at": [0, 1000], "feet": 1000, "inside": false, "face": "left"]] + Array(repeating: ok, count: 7)
        XCTAssertEqual(try HouseRecipe(json: o).seats?.count, 8)
        // step (§20.7): false is the default, and is fine with or without feet; true needs feet
        o["seats"] = [["at": [505, 950], "step": false], ["at": [505, 950], "feet": 970, "step": true], ["at": [505, 950], "feet": 970]]
        XCTAssertEqual(try HouseRecipe(json: o).seats?.map(\.step), [false, true, false])
    }

    func testCheckNamesADrawingWhoseSeatsAreRefusedAndSaysFrontIsNotSupportedYet() throws {
        let r = try reel(pieces: [("chair", "fixture/interiors/front-chair", 1000, 1500, false), ("ok", "fixture/interiors/kitchen-chair", 1300, 1500, false)],
                         actors: [("robin", Self.robin, CGPoint(x: 900, y: 1500), 1)],
                         actions: [sit("robin", on: "chair")])
        XCTAssertTrue(r.problems.contains { $0.contains("the drawing fixture/interiors/front-chair is refused: bad seat 1 face: front is not supported yet") }, "\(r.problems)")
    }

    // MARK: 2. sit on a piece with seats

    func testTheHipsGoAtTheSeatPointAndTheFeetOnTheGround() throws {
        let r = try reel(pieces: [("chair", "fixture/interiors/kitchen-chair", 1000, 1500, false)],
                         actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 1)],
                         actions: [sit("robin", on: "chair")])
        XCTAssertEqual(r.problems, [])
        XCTAssertEqual(r.notes.filter { $0.contains("seat") }, [], "the chair's point is within 12 of the pose's thighs")
        let a = actor(r, "robin"), x0 = try left("fixture/interiors/kitchen-chair")
        let st = HouseReel.state(a, 2)
        XCTAssertEqual(st.pose, .person(Self.sit))
        XCTAssertEqual(hipX(a, 2), 1000 + (505 - x0), accuracy: 1e-6, "the hip on the seat point, not the drawing's middle")
        XCTAssertNotEqual(hipX(a, 2), 1000 + HouseReel.Loader.width(try drawing("fixture/interiors/kitchen-chair"), variant: nil, scale: 1) / 2)
        XCTAssertEqual(st.pos.y, 1500, accuracy: 1e-9, "no feet: the drawing's ground")
        XCTAssertFalse(st.flip, "face right as drawn")
        // drawn over the chair, sorted at its line
        XCTAssertTrue(over(r, a.index, pieceIndex(r, "chair"), 2))
        XCTAssertEqual(r.plans[0].pieceSeats, [true])
    }

    func testAScaledFlippedPieceMirrorsItsSeatsAndKeepsTheirNumbers() throws {
        let r = try reel(pieces: [("sofa", "fixture/interiors/horsehair-sofa", 1000, 1500, true)],
                         actors: [("robin", Self.robin, CGPoint(x: 700, y: 1500), 1), ("tai", Self.kit, CGPoint(x: 1500, y: 1500), 1)],
                         actions: [sit("robin", on: "sofa"), sit("tai", on: "sofa")])
        XCTAssertEqual(r.problems, [])
        let sofa = try drawing("fixture/interiors/horsehair-sofa")
        let sp = HouseRig.span(sofa)
        let robin = actor(r, "robin"), kit = actor(r, "tai")
        // seat 1 (459 as drawn, on the left) is on the right once flipped
        XCTAssertEqual(hipX(robin, 3), 1000 + (sp.left + sp.right - 459 - sp.left), accuracy: 1e-6)
        XCTAssertEqual(hipX(kit, 3), 1000 + (sp.left + sp.right - 541 - sp.left), accuracy: 1e-6)
        XCTAssertGreaterThan(hipX(robin, 3), hipX(kit, 3))
        XCTAssertTrue(HouseReel.state(robin, 3).flip, "a flipped piece flips the seat's face")
        XCTAssertTrue(HouseReel.state(kit, 3).flip)
    }

    func testTheActionsFacingWinsOverTheSeats() throws {
        var act = sit("robin", on: "chair"); act["facing"] = "left"
        let r = try reel(pieces: [("chair", "fixture/interiors/kitchen-chair", 1000, 1500, false)],
                         actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 1)], actions: [act])
        let a = actor(r, "robin")
        XCTAssertTrue(HouseReel.state(a, 2).flip)
        XCTAssertEqual(hipX(a, 2), 1000 + (505 - (try left("fixture/interiors/kitchen-chair"))), accuracy: 1e-6, "still on the point")
    }

    // MARK: 3. feet, depth and inside

    func testTheRulerHasHisFeetOnTheStepAndIsDrawnInFrontOfTheThrone() throws {
        let r = try reel(pieces: [("throne", "fixture/interiors/ruler-s-seat", 1000, 1500, false)],
                         actors: [("robin", Self.robin, CGPoint(x: 1000, y: 1500), 1)],
                         actions: [sit("robin", on: "throne"), ["actor": "robin", "verb": "say", "text": "Hello.", "seconds": 2],
                                   ["actor": "robin", "verb": "stand", "seconds": 1], ["actor": "robin", "verb": "walk", "to": [700, 1500], "seconds": 3]])
        XCTAssertEqual(r.problems, [])
        let a = actor(r, "robin"), throne = pieceIndex(r, "throne")
        for t in [1.9, 3.0, 4.5] {
            let st = HouseReel.state(a, t)
            XCTAssertEqual(st.pos.y, 1500 + (962 - 980), accuracy: 1e-9, "t \(t): the feet on the step, 18 up")
            XCTAssertLessThan(st.pos.y, 1500, "lifted above the throne's own ground line: sorted by the feet, they'd go behind it")
            XCTAssertTrue(over(r, a.index, throne, t), "t \(t): drawn over the throne all the same")
        }
        XCTAssertTrue(over(r, a.index, throne, 4.5), "standing up on the step: still in front")
        let gone = HouseReel.frameItems(r.plans[0], t: 8)[a.index]
        XCTAssertNil(gone["_depth"], "walked away: sorted by its own feet again")
    }

    // MARK: 3b. standing up from a raised seat (SU1, FORMAT-2 §20.7)

    /// The bunk's upper seat has its feet 50 up. Robin walks in and sits there for 4 s (so he's seated from 3.9 s on),
    /// then `after` happens, from 4 s.
    func raised(_ after: [[String: Any]], use: String = "fixture/interiors/bunk", seat: Int? = 2) throws -> HouseReel {
        try reel(pieces: [("bunk", use, 1000, 1500, false)],
                 actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 1)],
                 actions: [sit("robin", on: "bunk", seat: seat, seconds: 4)] + after)
    }
    func stand(_ s: Double) -> [String: Any] { ["actor": "robin", "verb": "stand", "seconds": s] }
    func walk(_ x: Double, _ s: Double) -> [String: Any] { ["actor": "robin", "verb": "walk", "to": [x, 1500], "seconds": s] }
    /// The walk away after the sit (the first walk is the one into the seat).
    func walkAway(_ a: HouseReel.Actor) -> HouseReel.Seg { a.segs.first { $0.walk && $0.t0 >= 4 }! }

    func testStandingFromARaisedSeatEasesDownToTheGroundAtTheSameX() throws {
        let r = try raised([stand(3)])
        XCTAssertEqual(r.problems, [])
        let a = actor(r, "robin"), up = HouseReel.state(a, 3.9)
        XCTAssertEqual(up.pos.y, 1450, accuracy: 1e-9, "seated: the feet 50 up, as before")
        let mid = HouseReel.state(a, 4 + HouseReel.poseEase / 2), end = HouseReel.state(a, 4 + HouseReel.poseEase + 0.1)
        XCTAssertEqual(mid.pos.y, 1475, accuracy: 1e-6, "halfway through a smoothstep: on the way down, not a jump")
        XCTAssertEqual(end.pos.y, 1500, accuracy: 1e-9, "the drawing's ground")
        XCTAssertEqual(end.pos.x, up.pos.x, accuracy: 1e-9, "straight down")
        XCTAssertEqual(HouseReel.state(a, 6.5).pos.y, 1500, accuracy: 1e-9, "and it stays there")
    }

    func testAWalkAfterStandingFromARaisedSeatStartsOnTheGround() throws {
        let r = try raised([walk(600, 4)])      // no stand: the walk stands them up first
        let a = actor(r, "robin"), w = walkAway(a)
        XCTAssertEqual(HouseReel.state(a, 3.9).pos.y, 1450, accuracy: 1e-9)
        XCTAssertEqual(w.from.y, 1500, accuracy: 1e-9, "the walk starts from the ground line")
        XCTAssertEqual(HouseReel.state(a, w.t0 - 0.2).pos.y, 1475, accuracy: 1e-6, "eased down in the stand-up before it")
        // and after an explicit stand, the walk starts there too
        let r2 = try raised([stand(1), walk(600, 4)])
        XCTAssertEqual(walkAway(actor(r2, "robin")).from.y, 1500, accuracy: 1e-9)
    }

    func testASeatWhoseFeetAreOnTheGroundIsUnchangedAndSoIsAPieceWithNoSeats() throws {
        for (use, seat) in [("fixture/interiors/level-bench", nil), ("fixture/interiors/bunk", 1), ("stock/interiors/kitchen-chair", nil)] as [(String, Int?)] {
            let r = try raised([stand(3), walk(600, 3)], use: use, seat: seat)
            let a = actor(r, "robin")
            XCTAssertFalse(a.segs.contains { $0.drop != nil }, "\(use): nothing eases down")
            for t in [3.9, 4.1, 4.3, 5] { XCTAssertEqual(HouseReel.state(a, t).pos.y, 1500, accuracy: 1e-9, "\(use) t \(t)") }
        }
    }

    func testAStepSeatKeepsTheStanderOnItsFeetLine() throws {
        let ruler = "fixture/interiors/ruler-s-seat"
        let r = try raised([stand(1), walk(600, 3)], use: ruler, seat: nil)
        let a = actor(r, "robin")
        XCTAssertFalse(a.segs.contains { $0.drop != nil })
        for t in [3.9, 4.2, 4.6, 4.99] { XCTAssertEqual(HouseReel.state(a, t).pos.y, 1482, accuracy: 1e-9, "t \(t): on the step, 18 up") }
        XCTAssertEqual(walkAway(a).from.y, 1482, accuracy: 1e-9, "the walk starts from the step")
        // the stand-up before a walk does the same
        let r2 = try raised([walk(600, 4)], use: ruler, seat: nil)
        XCTAssertEqual(walkAway(actor(r2, "robin")).from.y, 1482, accuracy: 1e-9)
    }

    func testAWalkUpToARaisedSeatIsDrawnInFrontOfThePieceTheWholeWay() throws {
        let r = try raised([])
        XCTAssertEqual(r.problems, [])
        let a = actor(r, "robin"), bunk = pieceIndex(r, "bunk"), w = a.segs.first { $0.walk }!
        XCTAssertGreaterThan(w.from.y - w.to.y, 40, "it does climb to the seat's feet line (50 up)")
        for t in stride(from: w.t0 + 0.1, to: w.t1, by: 0.4) { XCTAssertTrue(over(r, a.index, bunk, t), "walking in, t \(t): in front of the bunk") }
        XCTAssertTrue(over(r, a.index, bunk, 3.95), "and seated")
    }

    func testSittingAgainOnARaisedSeatWalksUpInFrontAndEndsSeated() throws {
        let r = try raised([stand(3), sit("robin", on: "bunk", seat: 2, seconds: 4)])
        XCTAssertEqual(r.problems, [])
        let a = actor(r, "robin"), bunk = pieceIndex(r, "bunk")
        let up = a.segs.first { $0.walk && $0.t0 >= 7 }!        // stood from 4 s, the sit again from 7 s
        XCTAssertEqual(up.from.y, 1500, accuracy: 1e-9, "from the floor under the seat")
        XCTAssertEqual(up.to.y, 1450, accuracy: 1e-9, "to the seat")
        for t in stride(from: up.t0 + 0.1, to: up.t1, by: 0.4) { XCTAssertTrue(over(r, a.index, bunk, t), "climbing back, t \(t): in front") }
        XCTAssertEqual(HouseReel.state(a, 10.9).pos.y, 1450, accuracy: 1e-9, "ends seated on the seat")
        XCTAssertTrue(over(r, a.index, bunk, 10.9))
    }

    func testTheWalkAwayFromARaisedSeatStartsOnTheFloorInFront() throws {
        let r = try raised([walk(600, 4)])
        let a = actor(r, "robin"), bunk = pieceIndex(r, "bunk"), w = walkAway(a)
        XCTAssertEqual(w.from.y, 1500, accuracy: 1e-9, "on the floor line")
        XCTAssertNil(w.depth, "a walk out of a seat carries no seat depth")
        XCTAssertTrue(over(r, a.index, bunk, w.t0 + 1), "drawn in front of the piece (not behind it as the feet-line walk was)")
    }

    func testAWalkThatDoesNotEndOnASeatIsUnchanged() throws {
        let r = try raised([stand(1), walk(600, 3)])
        for s in actor(r, "robin").segs where s.walk && s.t0 >= 4 { XCTAssertNil(s.depth) }
        let level = try raised([], use: "fixture/interiors/level-bench", seat: nil)
        XCTAssertNil(actor(level, "robin").segs.first { $0.walk }!.depth, "a seat on the floor: the walk in is as before")
    }

    func testThreeSitInsideTheBoatUnderItsSideTheirFeetOnItsFloor() throws {
        let r = try reel(pieces: [("boat", "fixture/settings/rowboat", 1000, 1500, false)],
                         actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 850, y: 1500), 1),
                                  ("c", Self.robin, CGPoint(x: 900, y: 1500), 1)],
                         actions: [sit("a", on: "boat"), sit("b", on: "boat"), sit("c", on: "boat")])
        XCTAssertEqual(r.problems, [], "a settings vehicle with seats is a seat")
        XCTAssertEqual(r.plans[0].pieceSeats, [true])
        let x0 = try left("fixture/settings/rowboat"), boat = pieceIndex(r, "boat")
        for (name, px) in [("a", 405.0), ("b", 465), ("c", 525)] as [(String, CGFloat)] {
            let a = actor(r, name)
            XCTAssertEqual(hipX(a, 4), 1000 + (px - x0), accuracy: 1e-6, "\(name): seats 1, 2, 3 in the order they sat")
            XCTAssertEqual(HouseReel.state(a, 4).pos.y, 1500 + (968 - 980), accuracy: 1e-9, "\(name): feet on the boat's floor")
            XCTAssertFalse(over(r, a.index, boat, 4), "\(name): inside, drawn under the boat's side")
        }
        XCTAssertEqual(r.notes.filter { $0.contains("taken") }, [])
    }

    func testTheUpperBunksFeetDangleAndItFacesAsDrawn() throws {
        let r = try reel(pieces: [("bunk", "fixture/interiors/bunk", 1000, 1500, false)],
                         actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 1)],
                         actions: [sit("robin", on: "bunk", seat: 2)])
        XCTAssertEqual(r.problems, [])
        let a = actor(r, "robin"), st = HouseReel.state(a, 2)
        XCTAssertEqual(st.pos.y, 1500 + (930 - 980), accuracy: 1e-9, "the feet in the air, 50 up")
        XCTAssertEqual(hipX(a, 2), 1000 + (500 - (try left("fixture/interiors/bunk"))), accuracy: 1e-6)
        XCTAssertTrue(st.flip, "the upper seat faces left as drawn")
        XCTAssertTrue(over(r, a.index, pieceIndex(r, "bunk"), 2))
    }

    func testCriswellOnAChairSixBehindTheDeskIsDrawnBehindIt() throws {
        let r = try reel(pieces: [("desk", "stock/interiors/narrator-s-desk", 900, 1500, false), ("chair", "fixture/interiors/desk-chair", 960, 1494, false)],
                         actors: [("criswell", Self.robin, CGPoint(x: 700, y: 1500), 1)],
                         actions: [sit("criswell", on: "chair")])
        XCTAssertEqual(r.problems, [])
        let a = actor(r, "criswell")
        XCTAssertEqual(HouseReel.state(a, 2).pos.y, 1494, accuracy: 1e-9)
        XCTAssertTrue(over(r, a.index, pieceIndex(r, "chair"), 2), "over the chair")
        XCTAssertFalse(over(r, a.index, pieceIndex(r, "desk"), 2), "behind the desk, which hides the legs")
    }

    // MARK: 4. which seat

    func testTheNextSitterTakesTheNextFreeSeatThenTheFloor() throws {
        let r = try reel(pieces: [("sofa", "fixture/interiors/horsehair-sofa", 1000, 1500, false)],
                         actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1400, y: 1500), 1),
                                  ("c", Self.robin, CGPoint(x: 1600, y: 1500), 1)],
                         actions: [sit("a", on: "sofa"), sit("b", on: "sofa"), sit("c", on: "sofa")])
        XCTAssertEqual(r.problems, [])
        let x0 = try left("fixture/interiors/horsehair-sofa")
        XCTAssertEqual(hipX(actor(r, "a"), 5), 1000 + (459 - x0), accuracy: 1e-6, "seat 1")
        XCTAssertEqual(hipX(actor(r, "b"), 5), 1000 + (541 - x0), accuracy: 1e-6, "the next free seat")
        let c = HouseReel.state(actor(r, "c"), 5)
        XCTAssertEqual(c.pos.y, 1525, accuracy: 1e-9, "every seat taken: on the floor in front")
        XCTAssertEqual(c.pose, .person(Self.sit))
        XCTAssertEqual(r.notes.filter { $0.contains("taken") }, ["note: scene s actor c action 1: every seat of sofa is taken (by a, b); sits on the ground in front of it"])
    }

    func testASeatNumberIsTakenAndATakenOneMovesToTheNextFree() throws {
        let r = try reel(pieces: [("sofa", "fixture/interiors/horsehair-sofa", 1000, 1500, false)],
                         actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1400, y: 1500), 1)],
                         actions: [sit("a", on: "sofa", seat: 2), sit("b", on: "sofa", seat: 2)])
        XCTAssertEqual(r.problems, [])
        let x0 = try left("fixture/interiors/horsehair-sofa")
        XCTAssertEqual(hipX(actor(r, "a"), 5), 1000 + (541 - x0), accuracy: 1e-6, "seat 2 as asked")
        XCTAssertEqual(hipX(actor(r, "b"), 5), 1000 + (459 - x0), accuracy: 1e-6, "seat 2 taken: the next free, seat 1")
        XCTAssertEqual(r.notes.filter { $0.contains("taken") }, ["note: scene s actor b action 1: seat 2 of sofa is taken by a; sits in seat 1"])
    }

    func testASeatIsFreeAgainOnceItsSitterStands() throws {
        let r = try reel(pieces: [("chair", "fixture/interiors/kitchen-chair", 1000, 1500, false)],
                         actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1400, y: 1500), 1)],
                         actions: [sit("a", on: "chair"), ["actor": "a", "verb": "walk", "to": [600, 1500], "seconds": 2],
                                   ["actor": "b", "verb": "stand", "seconds": 5], sit("b", on: "chair")])
        XCTAssertEqual(r.notes.filter { $0.contains("taken") }, [])
        XCTAssertEqual(hipX(actor(r, "b"), 8), 1000 + (505 - (try left("fixture/interiors/kitchen-chair"))), accuracy: 1e-6)
    }

    func testASecondSitOnTheSameSeatStaysInIt() throws {
        // b is in seat 2; sitting there again, with no seat named or with it named, keeps it, and the build settles
        for again in [sit("b", on: "sofa"), sit("b", on: "sofa", seat: 2)] {
            let r = try reel(pieces: [("sofa", "fixture/interiors/horsehair-sofa", 1000, 1500, false)],
                             actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1400, y: 1500), 1)],
                             actions: [sit("a", on: "sofa"), sit("b", on: "sofa"), ["actor": "b", "verb": "say", "text": "Well.", "seconds": 2], again])
            XCTAssertEqual(r.problems, [])
            let b = actor(r, "b"), x = 1000 + (541 - (try left("fixture/interiors/horsehair-sofa")))
            for t in [2.0, 3.0, 4.5, 6.0] { XCTAssertEqual(hipX(b, t), x, accuracy: 1e-6, "\(again) t \(t): still in seat 2") }
            XCTAssertFalse(b.segs.contains { $0.walk && $0.t0 >= 2 }, "no walk across the sofa")
            XCTAssertEqual(r.notes.filter { $0.contains("taken") }, [])
        }
        // asking for seat 2 and then sitting with no seat named stays in seat 2 too
        let r = try reel(pieces: [("sofa", "fixture/interiors/horsehair-sofa", 1000, 1500, false)],
                         actors: [("b", Self.kit, CGPoint(x: 1400, y: 1500), 1)],
                         actions: [sit("b", on: "sofa", seat: 2), sit("b", on: "sofa")])
        XCTAssertEqual(hipX(actor(r, "b"), 3.5), 1000 + (541 - (try left("fixture/interiors/horsehair-sofa"))), accuracy: 1e-6)
    }

    func testAScaledPieceScalesItsSeatAndFeet() throws {
        let r = try reel(pieces: [("throne", "fixture/interiors/ruler-s-seat", 1000, 1500, true)],
                         actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 1)], actions: [sit("robin", on: "throne")],
                         scale: ["throne": 1.5])
        let a = actor(r, "robin")
        XCTAssertEqual(HouseReel.state(a, 2).pos.y, 1500 + (962 - 980) * 1.5, accuracy: 1e-9, "the step 27 up at 1.5")
        let sp = HouseRig.span(try drawing("fixture/interiors/ruler-s-seat"))
        XCTAssertEqual(hipX(a, 2), 1000 + (sp.left + sp.right - 500 - sp.left) * 1.5, accuracy: 1e-6)
    }

    // MARK: 5. what --check reports

    func testCheckReportsASeatThatCannotBeUsedAndPlaysTheSitWithoutIt() throws {
        let r = try reel(pieces: [("sofa", "fixture/interiors/horsehair-sofa", 1000, 1500, false), ("old", "stock/interiors/kitchen-chair", 1400, 1500, false)],
                         actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1300, y: 1500), 1),
                                  ("c", Self.robin, CGPoint(x: 1700, y: 1500), 1), ("d", Self.kit, CGPoint(x: 2000, y: 1500), 1)],
                         actions: [sit("a", on: "sofa", seat: 3), sit("b", on: "old", seat: 1),
                                   ["actor": "c", "verb": "sit", "seat": 1], sit("d", on: "ground", seat: 1),
                                   sit("c", on: "sofa", seat: 0), sit("d", on: "sofa", seat: 1.5),
                                   ["actor": "b", "verb": "stand", "seat": 2]])
        let want = [
            "scene s actor a action 1: seat 3 is not a seat of sofa (fixture/interiors/horsehair-sofa has 2); it is ignored",
            "scene s actor b action 1: seat 1 names a seat of old, but stock/interiors/kitchen-chair has no seats; it is ignored",
            "scene s actor c action 1: \"seat\" needs an \"on\" naming a piece with seats; it is ignored",
            "scene s actor d action 1: \"seat\" needs an \"on\" naming a piece with seats; it is ignored",
            "scene s actor c action 2: seat must be a whole number from 1 to the drawing's seat count; it is ignored",
            "scene s actor d action 2: seat must be a whole number from 1 to the drawing's seat count; it is ignored",
            "scene s actor b action 2: \"seat\" is for sit; it is ignored",
        ]
        for w in want { XCTAssertTrue(r.problems.contains(w), "missing: \(w)\nhave: \(r.problems)") }
        // the ignored seat plays as no seat: a takes seat 1; the old chair seats b at its middle, as today
        let x0 = try left("fixture/interiors/horsehair-sofa")
        XCTAssertEqual(hipX(actor(r, "a"), 1.9), 1000 + (459 - x0), accuracy: 1e-6)
        let old = HouseReel.Loader.width(try drawing("stock/interiors/kitchen-chair"), variant: nil, scale: 1)
        XCTAssertEqual(hipX(actor(r, "b"), 1.9), 1400 + old / 2, accuracy: 1e-6)
    }

    func testCheckRefusesASitOnSomethingThatDrives() throws {
        let r = try reel(pieces: [], actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 1)],
                         actions: [sit("robin", on: "car")],
                         vehicles: [("car", "fixture/settings/rowboat", CGPoint(x: 1000, y: 1500))])
        XCTAssertTrue(r.problems.contains { $0.hasPrefix("scene s actor robin action 1: on names car, a vehicle actor") && $0.contains("isn't supported yet") }, "\(r.problems)")
    }

    func testCheckNotesASeatFarFromWhereThePosePutsTheThighs() throws {
        // a big sitter on a small chair: the pose's thighs end up well above the seat's top
        let r = try reel(pieces: [("chair", "fixture/interiors/kitchen-chair", 1000, 1500, false)],
                         actors: [("robin", Self.robin, CGPoint(x: 800, y: 1500), 2.5)], actions: [sit("robin", on: "chair")])
        let a = actor(r, "robin")
        let th = try XCTUnwrap(HouseCoast.thighHeight(a.recipe, variants: a.variants)) * 2.5
        let off = (1500 - th) - (1500 + (950 - 980))
        XCTAssertGreaterThan(abs(off), HouseReel.seatTolerance)
        XCTAssertEqual(r.notes.filter { $0.contains("where the sit pose puts") },
                       ["note: scene s actor robin action 1: seat 1 of chair (fixture/interiors/kitchen-chair) is \(String(format: "%g", (Double(abs(off)) * 10).rounded() / 10)) units \(off > 0 ? "above" : "below") where the sit pose puts robin's thighs"])
    }

    // MARK: 6. unchanged

    func testAPieceWithNoSeatsSitsAsBefore() throws {
        let r = try reel(pieces: [("chair", "stock/interiors/kitchen-chair", 1000, 1500, false)],
                         actors: [("a", Self.robin, CGPoint(x: 800, y: 1500), 1), ("b", Self.kit, CGPoint(x: 1400, y: 1500), 1)],
                         actions: [sit("a", on: "chair"), sit("b", on: "chair")])
        XCTAssertEqual(r.problems, [])
        let w = HouseReel.Loader.width(try drawing("stock/interiors/kitchen-chair"), variant: nil, scale: 1)
        XCTAssertEqual(hipX(actor(r, "a"), 4), 1000 + w / 2, accuracy: 1e-6, "the drawing's middle")
        XCTAssertEqual(HouseReel.state(actor(r, "a"), 4).pos.y, 1500, accuracy: 1e-9)
        XCTAssertEqual(HouseReel.state(actor(r, "b"), 4).pos.y, 1525, accuracy: 1e-9, "one sitter: the second on the floor")
        XCTAssertEqual(r.notes, ["note: scene s actor b action 1: seat chair is taken by a; sits on the ground in front of it"])
        XCTAssertNil(HouseReel.frameItems(r.plans[0], t: 4)[actor(r, "a").index]["_depth"], "sorted by its own feet, as before")
    }
}
