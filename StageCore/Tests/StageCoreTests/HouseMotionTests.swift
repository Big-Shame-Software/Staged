import XCTest
import CoreGraphics
@testable import StageCore

/// House reels in motion (M1): poses that hold and ease, sit, take and give, and the notes `--check` prints. The
/// scenes are the `m1-*` reels in Tests/house/reels/ (test catalogue); each test samples a scene over time.
final class HouseMotionTests: XCTestCase {
    // MARK: tolerances, each measured first and then set just above what was measured (the measurement is in the comment)

    /// World units. A held prop's grip is this near the hand through a walk, a pose change and a give. Measured: the
    /// largest distance was 0.05 units (the drawing's pieces are placed to one decimal).
    let gripNearHand: CGFloat = 0.1
    /// World units. A sitter's ground line is this near the seat piece's ground line. Measured: 0 (it is the same number).
    let seatY: CGFloat = 0.5
    /// Seconds between samples.
    let dt = 1.0 / 30

    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static func path(_ n: String) -> String { reels.appendingPathComponent(n + ".reel").path }
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.path(n)) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func actor(_ r: HouseReel, _ s: String, _ name: String) -> HouseReel.Actor { r.plans[scene(r, s)].actors.first { $0.name == name }! }
    func times(_ from: Double, _ to: Double) -> [Double] { stride(from: from, to: to, by: dt).map { $0 } }

    func person(_ p: HouseReel.ActorPose?) -> HousePose {
        if case .person(let q)? = p { return q }
        return HousePose()
    }
    func recipe(_ r: HouseReel, _ use: String) -> HouseRecipe { r.recipes[use]! }

    /// Where an actor's hip is, in world units, at a time: the middle of the leg pivots, mirrored when it faces left.
    func hipX(_ r: HouseReel, _ a: HouseReel.Actor, _ t: Double) -> CGFloat {
        let s = HouseReel.state(a, t)
        let sp = HouseRig.span(a.recipe, variants: a.variants)
        let hx = HouseRig.hip(HouseRig.shown(a.recipe, variants: a.variants).map(\.add))!.x
        return s.pos.x + ((s.flip ? sp.left + sp.right - hx : hx) - sp.left) * a.scale
    }

    /// A seat piece's left edge, ground line and width, as the reel wrote them (the test reels give `y` for every piece).
    func piece(_ r: HouseReel, _ s: String, _ id: String) -> (x: CGFloat, y: CGFloat, w: CGFloat, flip: Bool) {
        let it = r.plans[scene(r, s)].base.first { $0["id"] as? String == id }!
        let rc = recipe(r, it["use"] as! String)
        return (num(it["x"])!, num(it["y"])!, HouseReel.Loader.width(rc, variant: nil, scale: num(it["scale"]) ?? 1), (it["flip"] as? Bool) ?? false)
    }

    func box(_ f: HouseFrame, _ part: String) -> CGRect {
        f.marks.filter { $0.part == part }.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
    }

    // MARK: 1. feet planted

    // The feet are checked by stance in HouseWalkTests (M2): M1's check here allowed the creep (`walk-foot-creep`).

    // MARK: 2. a held prop stays in the hand

    /// The hand, in world units, of the actor holding at time t, and the grip of the prop drawn in the frame.
    func handAndGrip(_ r: HouseReel, _ s: String, _ holder: String, _ t: Double, prop: String) throws -> (hand: CGPoint, grip: CGPoint) {
        let a = actor(r, s, holder), st = HouseReel.state(a, t)
        let pose = person(st.pose)
        let sp = HouseRig.span(a.recipe, variants: a.variants)
        let hp = HouseRig.handPoint(a.recipe, side: .near, pose: pose, variants: a.variants)!
        let fx = st.flip ? sp.left + sp.right - hp.x : hp.x
        let hand = CGPoint(x: st.pos.x + (fx - sp.left) * a.scale, y: st.pos.y + (hp.y - a.recipe.ground + pose.drop) * a.scale)
        // the prop's grip: its offset from the corner of the prop's own drawing, taken from the drawing standing alone
        let pr = recipe(r, prop)
        let alone = HouseRig.marks(pr).map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
        let g = HouseRecipeDraw.placements(pr).map(\.add).first { $0.part == "grip" }!
        let off = CGPoint(x: g.x + g.w / 2 - alone.minX, y: g.y + g.h / 2 - alone.minY)
        let shown = box(try r.houseFrame(scene: scene(r, s), t: t), "prop")
        let grip = CGPoint(x: st.flip ? shown.maxX - off.x * a.scale : shown.minX + off.x * a.scale, y: shown.minY + off.y * a.scale)
        return (hand, grip)
    }

    func testHeldPropStaysInTheHand() throws {
        let r = try reel("m1-take")
        let i = scene(r, "pass")
        let gun = "turk-street/interiors/revolver"
        let tai = actor(r, "pass", "tai"), elvira = actor(r, "pass", "elvira")
        let takeAt = tai.holdsAt.first!.t, giveAt = tai.holdsAt.last!.t
        XCTAssertEqual(takeAt, 3.5, accuracy: 1e-9)       // the last second of the 4 s take is the reach: its middle
        XCTAssertEqual(giveAt, 11.5, accuracy: 1e-9)
        XCTAssertEqual(tai.holdsAt.map { ($0.holds?["use"] as? String) }, [gun, nil])
        XCTAssertEqual(elvira.holdsAt.map { ($0.holds?["use"] as? String) }, [gun])
        // before the middle of the reach the prop is still where it stood, and nothing is in the hand
        for t in times(0, takeAt - 0.05) {
            let f = try r.houseFrame(scene: i, t: t)
            XCTAssertEqual(f.marks.filter { $0.part == "prop" }.count, 0, "t=\(t)")
            XCTAssertGreaterThan(f.marks.filter { $0.part == "grip" }.count, 0, "the piece is drawn at t=\(t)")
        }
        // after it: the piece is gone, and the grip stays at the hand: through the walk, the pose change and the give
        for t in times(takeAt + 0.05, giveAt - 0.05) {
            let f = try r.houseFrame(scene: i, t: t)
            XCTAssertEqual(f.marks.filter { $0.part == "grip" }.count, 0, "the piece is hidden at t=\(t)")
            let (hand, grip) = try handAndGrip(r, "pass", "tai", t, prop: gun)
            let d = hypot(hand.x - grip.x, hand.y - grip.y)
            XCTAssertLessThan(d, gripNearHand, "tai t=\(t)")
        }
        for t in times(giveAt + 0.05, r.duration(scene: i) - 0.05) {          // in elvira's hand, through her walk and her pose
            let (hand, grip) = try handAndGrip(r, "pass", "elvira", t, prop: gun)
            let d = hypot(hand.x - grip.x, hand.y - grip.y)
            XCTAssertLessThan(d, gripNearHand, "elvira t=\(t)")
        }
        // after the give there is still one prop, in elvira's hand
        XCTAssertGreaterThan(try r.houseFrame(scene: i, t: giveAt + 0.5).marks.filter { $0.part == "prop" }.count, 0)
    }

    // MARK: 3. actors end where told

    func testActorsEndWhereTold() throws {
        let r = try reel("m1-take")
        let end = r.duration(scene: scene(r, "pass")) + 1
        XCTAssertEqual(HouseReel.state(actor(r, "pass", "tai"), end).pos, CGPoint(x: 820, y: 1775))
        XCTAssertEqual(person(HouseReel.state(actor(r, "pass", "tai"), end).pose), try HousePose(named: "point"))
        XCTAssertEqual(HouseReel.state(actor(r, "pass", "elvira"), end).pos, CGPoint(x: 1300, y: 1775))
        XCTAssertEqual(person(HouseReel.state(actor(r, "pass", "elvira"), end).pose), try HousePose(named: "plead"))
        let w = try reel("m1-walk")
        XCTAssertEqual(HouseReel.state(actor(w, "walk-jim", "jim"), 20).pos, CGPoint(x: 700, y: 1790))
        XCTAssertEqual(person(HouseReel.state(actor(w, "walk-jim", "jim"), 20).pose), try HousePose(named: "plead"))
        XCTAssertEqual(HouseReel.state(actor(w, "walk-tai", "tai"), 20).pos, CGPoint(x: 900, y: 1760))
        XCTAssertNil(HouseReel.state(actor(w, "walk-tai", "tai"), 20).pose)           // a walk ends standing
        let s = try reel("m1-sit")
        XCTAssertEqual(HouseReel.state(actor(s, "rise", "thomas"), 99).pos, CGPoint(x: 1200, y: 1775))
        // one that sits ends at its seat spot, in the sit pose; one that never acts stays where it starts
        let a = actor(s, "seats", "elvira"), pc = piece(s, "seats", "armchair")
        let st = HouseReel.state(a, 99)
        XCTAssertEqual(person(st.pose), try HousePose(named: "sit"))
        XCTAssertEqual(hipX(s, a, 99), pc.x + pc.w / 2, accuracy: 1e-6)
        let g = actor(s, "ground", "tai")
        XCTAssertEqual(HouseReel.state(g, 99).pos, CGPoint(x: 600, y: 1775))      // on the ground, where it was, and stood up again
        XCTAssertNil(HouseReel.state(g, 99).pose)
    }

    // MARK: 4. sit and seat

    func testSitOnEachSeat() throws {
        let r = try reel("m1-sit")
        let sit = try HousePose(named: "sit")
        for (who, seat, facesLeft) in [("mrs", "chair", false), ("elvira", "armchair", false), ("hook", "settee", true)] {
            let a = actor(r, "seats", who), pc = piece(r, "seats", seat)
            for t in [4.5, 5.0, 8.0] {
                let st = HouseReel.state(a, t)
                XCTAssertEqual(st.pos.y, pc.y, accuracy: seatY, "\(who) on the \(seat) at \(t)")
                let h = hipX(r, a, t)
                XCTAssertGreaterThanOrEqual(h, pc.x, "\(who) hip left of the \(seat)")
                XCTAssertLessThanOrEqual(h, pc.x + pc.w, "\(who) hip right of the \(seat)")
                XCTAssertEqual(h, pc.x + pc.w / 2, accuracy: 1e-6, "hips over the middle of the \(seat)")
                XCTAssertEqual(person(st.pose), sit)
                XCTAssertEqual(st.flip, facesLeft, "\(who) faces as the \(seat) does")
            }
        }
        // a second sitter on the chair sits on the ground in front of it, and it is noted
        let tai = actor(r, "seats", "tai"), chair = piece(r, "seats", "chair")
        let st = HouseReel.state(tai, 9)
        XCTAssertEqual(st.pos.y, chair.y + 25, accuracy: seatY)
        XCTAssertEqual(hipX(r, tai, 9), chair.x + chair.w / 2, accuracy: 1e-6)
        XCTAssertEqual(person(st.pose), sit)
        XCTAssertEqual(r.notes, ["note: scene seats actor tai action 2: seat chair is taken by mrs; sits on the ground in front of it"])
        XCTAssertEqual(r.problems, [])
        // a sit at time 0 that needs no walk is there at once, as any pose at time 0 is
        XCTAssertEqual(person(HouseReel.state(actor(r, "ground", "tai"), 0).pose), sit)
        // the first sitter keeps the chair, at the chair's own ground line
        XCTAssertEqual(HouseReel.state(actor(r, "seats", "mrs"), 9).pos.y, chair.y, accuracy: seatY)
    }

    // MARK: 5. a pose eases

    func testPoseEases() throws {
        let r = try reel("m1-walk")
        let tai = actor(r, "ease", "tai"), jim = actor(r, "ease", "jim")
        let point = try HousePose(named: "point")
        // a pose at time 0 is the target at time 0
        XCTAssertEqual(person(HouseReel.state(jim, 0).pose), point)
        XCTAssertEqual(person(HouseReel.state(jim, 1.5).pose), point)
        // tai changes pose at 1 s: nothing, then point; a fifth of a second in it is between, and 0.4 s in it is there
        XCTAssertEqual(person(HouseReel.state(tai, 0.99).pose), HousePose())
        let arm = { (t: Double) in self.person(HouseReel.state(tai, t).pose).arm[.near] ?? 0 }
        XCTAssertEqual(arm(1.0), 0, accuracy: 1e-9)
        XCTAssertGreaterThan(arm(1.2), 1)
        XCTAssertLessThan(arm(1.2), point.arm[.near]! - 1)
        XCTAssertEqual(arm(1.2), point.arm[.near]! / 2, accuracy: 1e-6)             // smoothstep at the middle is a half
        XCTAssertEqual(person(HouseReel.state(tai, 1.4).pose), point)
        XCTAssertEqual(person(HouseReel.state(tai, 1.4001).pose), point)
        // it is monotone through the ease
        var last: CGFloat = -1
        for t in times(1.0, 1.4) { let a = arm(t); XCTAssertGreaterThanOrEqual(a, last); last = a }
        // a posed action followed by a `use` with no pose keeps the pose; a later `stand` with none eases back
        XCTAssertEqual(person(HouseReel.state(tai, 3.5).pose), point)
        XCTAssertEqual(person(HouseReel.state(tai, 4.99).pose), point)
        XCTAssertEqual(person(HouseReel.state(tai, 5.0).pose), point)
        XCTAssertLessThan(arm(5.2), point.arm[.near]!)
        XCTAssertGreaterThan(arm(5.2), 0)
        XCTAssertEqual(person(HouseReel.state(tai, 5.5).pose), HousePose())
        // another verb with a pose changes it, with the ease
        let listen = try HousePose(named: "listen")
        XCTAssertEqual(person(HouseReel.state(jim, 3.0).pose), point)
        XCTAssertNotEqual(person(HouseReel.state(jim, 3.2).pose), point)
        XCTAssertNotEqual(person(HouseReel.state(jim, 3.2).pose), listen)
        XCTAssertEqual(person(HouseReel.state(jim, 3.4).pose), listen)
        // the blend itself: the ends are the poses themselves, the middle is a mix, and a missing joint counts as 0
        let a = try HousePose(named: "point"), b = try HousePose(named: "plead")
        XCTAssertEqual(HousePose.blend(a, b, 0), a)
        XCTAssertEqual(HousePose.blend(a, b, 1), b)
        XCTAssertEqual(HousePose.blend(a, b, -3), a)
        XCTAssertEqual(HousePose.blend(a, b, 7), b)
        XCTAssertEqual(HousePose.blend(a, b, 0.5).lean, (a.lean + b.lean) / 2)
        XCTAssertEqual(HousePose.blend(a, b, 0.5).leg[.far], (b.leg[.far]! + 0) / 2)
    }

    // MARK: 6. a seated actor who walks stands up first

    func testStandUpBeforeWalking() throws {
        let r = try reel("m1-sit")
        let a = actor(r, "rise", "thomas"), pc = piece(r, "rise", "armchair")
        let spot = HouseReel.state(a, 2.99).pos
        XCTAssertEqual(spot.y, pc.y, accuracy: seatY)
        XCTAssertEqual(person(HouseReel.state(a, 2.999).pose).drop, 19, accuracy: 0.05)       // seated (the last of the ease into it)
        // the first 0.4 s: where the seat spot is, easing out of the sit pose toward standing
        var lastDrop: CGFloat = 99
        for t in times(3.0, 3.39) {
            let st = HouseReel.state(a, t)
            XCTAssertEqual(st.pos, spot, "t=\(t)")
            let d = person(st.pose).drop
            XCTAssertLessThanOrEqual(d, lastDrop); lastDrop = d
        }
        let mid = person(HouseReel.state(a, 3.2).pose).drop
        XCTAssertGreaterThan(mid, 0); XCTAssertLessThan(mid, 19)
        // then it moves, in a stride, and reaches the walk's end at the action's end
        XCTAssertGreaterThan(HouseReel.state(a, 4.0).pos.x, spot.x + 20)
        XCTAssertNotEqual(person(HouseReel.state(a, 4.0).pose), HousePose())
        XCTAssertEqual(HouseReel.state(a, 6.999).pos.x, 1200, accuracy: 1)
        XCTAssertEqual(HouseReel.state(a, 7).pos, CGPoint(x: 1200, y: 1775))
        var x = spot.x
        for t in times(3.4, 7) { let nx = HouseReel.state(a, t).pos.x; XCTAssertGreaterThanOrEqual(nx, x); x = nx }
    }

    // MARK: 7. give, and the problems

    func testGivesAndProblems() throws {
        let r = try reel("m1-take")
        XCTAssertEqual(r.problems, [
            "scene far actor tai action 1: is too far to give to elvira (596 units; within 80); it stays a gesture",
            "scene walking actor tai action 1: elvira is walking; it stays a gesture",
        ])
        // in "far" the starting hold stays with the giver
        XCTAssertEqual(actor(r, "far", "tai").holdsAt.count, 0)
        XCTAssertEqual(actor(r, "far", "elvira").holdsAt.count, 0)
        // a seated actor's reach: it takes what is within reach and stays seated
        let seated = actor(r, "seated", "tai")
        XCTAssertEqual(seated.holdsAt.count, 1)
        XCTAssertEqual(person(HouseReel.state(seated, 4.0).pose), try HousePose(named: "sit"))
        XCTAssertNotEqual(person(HouseReel.state(seated, 4.5).pose).arm[.near] ?? 0, 0)          // the arm is out
        XCTAssertEqual(r.plans[scene(r, "seated")].hidden.count, 1)

        let p = try reel("m1-problems").problems
        func has(_ s: String, file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertTrue(p.contains { $0.contains(s) }, "no problem with \"\(s)\" in \(p)", file: file, line: line)
        }
        has("scene bad actor b action 3: has nothing to give")
        has("scene bad actor a action 1: what names nothing-here, which is not a piece in this scene")
        has("scene bad actor a action 2: what names statue, which cannot be picked up")
        has("scene bad actor a action 3: candle cannot be picked up yet; it has a variant")
        has("scene bad actor c action 2: gun is held by a")
        has("scene bad actor d action 1: already holds turk-street/interiors/pistol")
        has("scene bad actor b action 1: to names ghost, who is not an actor in this scene")
        has("scene bad actor b action 2: cannot give to themself")
        has("scene bad actor b action 4: on names statue, which is not a seat")
        has("scene bad actor b action 5: on names nowhere, which is not a piece in this scene")
        has("scene bad actor b action 6: \"on\" is for sit; it is ignored")
        has("scene bad actor b action 7: \"what\" is for take; it is ignored")
        has("scene bad actor d action 2: is too far to give to a (350 units; within 80)")
        has("scene setting actor e action 1: on names hill, which is not a seat")      // plan-9/settings, kind prop
        XCTAssertEqual(p.count, 14)
    }

    func testGiveMovesThePropAtTheMiddle() throws {
        let r = try reel("m1-take")
        let i = scene(r, "pass"), gun = "turk-street/interiors/revolver"
        let alone = HouseRig.marks(recipe(r, gun)).map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
        func dist(_ p: (hand: CGPoint, grip: CGPoint)) -> CGFloat { hypot(p.hand.x - p.grip.x, p.hand.y - p.grip.y) }
        // exactly one prop is drawn: its marks are as wide as one revolver (two would be wider or apart)
        func oneProp(_ t: Double) throws {
            let f = try r.houseFrame(scene: i, t: t)
            XCTAssertEqual(box(f, "prop").width, alone.width * actor(r, "pass", "tai").scale, accuracy: 0.5, "t=\(t)")
        }
        for t in [11.0, 11.3, 11.45] {            // before the middle of the give: in tai's hand, and not in elvira's
            try oneProp(t)
            XCTAssertLessThan(dist(try handAndGrip(r, "pass", "tai", t, prop: gun)), gripNearHand, "tai t=\(t)")
            XCTAssertGreaterThan(dist(try handAndGrip(r, "pass", "elvira", t, prop: gun)), 3 * gripNearHand, "elvira t=\(t)")
        }
        for t in [11.55, 11.8, 12.5, 14, 16] {    // after it: in elvira's hand (through her walk and pose), and not in tai's
            try oneProp(t)
            XCTAssertLessThan(dist(try handAndGrip(r, "pass", "elvira", t, prop: gun)), gripNearHand, "elvira t=\(t)")
            XCTAssertGreaterThan(dist(try handAndGrip(r, "pass", "tai", t, prop: gun)), 3 * gripNearHand, "tai t=\(t)")
        }
        let tai = actor(r, "pass", "tai"), elvira = actor(r, "pass", "elvira")
        XCTAssertEqual(tai.holdsAt.last!.t, 11.5, accuracy: 1e-9)
        XCTAssertEqual(elvira.holdsAt.first!.t, 11.5, accuracy: 1e-9)
    }

    // MARK: take reaches to the prop, give meets in the middle

    /// The near hand at time t, in world units, by the rig's own hand point.
    func hand(_ r: HouseReel, _ s: String, _ who: String, _ t: Double) -> CGPoint {
        let a = actor(r, s, who), st = HouseReel.state(a, t), pose = person(st.pose)
        let sp = HouseRig.span(a.recipe, variants: a.variants)
        let hp = HouseRig.handPoint(a.recipe, side: .near, pose: pose, variants: a.variants)!
        let fx = st.flip ? sp.left + sp.right - hp.x : hp.x
        return CGPoint(x: st.pos.x + (fx - sp.left) * a.scale, y: st.pos.y + (hp.y - a.recipe.ground + pose.drop) * a.scale)
    }
    func gap(_ p: CGPoint, _ q: CGPoint) -> CGFloat { hypot(p.x - q.x, p.y - q.y) }

    /// World units. At the middle of a take's reach the near hand is this near where the prop's grip lay. The solver's
    /// goal is 15 (it notes a miss beyond); measured: 0.2 for the table, 5.0 for the chair. The drawn prop's grip moves by the same amount across the hand-over (the prop is drawn where the hand is).
    let handOnGrip: CGFloat = 6
    /// World units. A give's two near hands, at its middle, are this near each other. Measured: 0.4 (the drawn grip's jump across the hand-over: 0.5).
    let handsMeet: CGFloat = 10

    func testTakeReachesTheGripAndTheHandOverDoesNotJump() throws {
        let r = try reel("m1-take")
        let gun = "turk-street/interiors/revolver", cup = "frankenstein/interiors/cup"
        // a revolver on the floor (after a walk to it), a cup on a table, and a revolver reached for from a chair
        // (the floor is the hard case: the actor kneels and bows, with the lean up to `reachLeanMax`)
        for (s, prop, use, tol) in [("pass", "gun", gun, handOnGrip), ("table", "cup", cup, handOnGrip), ("seated", "gun", gun, handOnGrip)] {
            let i = scene(r, s), tai = actor(r, s, "tai")
            let tm = tai.holdsAt.first!.t, e = 1.0 / 60
            let alone = HouseRig.marks(recipe(r, use)).map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
            let before = try r.houseFrame(scene: i, t: tm - e), after = try r.houseFrame(scene: i, t: tm + e)
            let lay = box(before, "grip")
            XCTAssertFalse(lay.isNull, "\(s): the piece is drawn before the hand-over")
            let layGrip = CGPoint(x: lay.midX, y: lay.midY)
            let h = hand(r, s, "tai", tm)
            XCTAssertLessThan(gap(h, layGrip), tol, "\(s) \(prop): the hand is \(gap(h, layGrip)) from where the grip lay")
            // the prop does not jump: its grip drawn after is where the grip lay, and it is as wide as it was
            let drawn = try handAndGrip(r, s, "tai", tm + e, prop: use).grip
            XCTAssertLessThan(gap(drawn, layGrip), tol, "\(s) \(prop): the grip jumped \(gap(drawn, layGrip))")
            XCTAssertEqual(box(after, "prop").width, alone.width * tai.scale, accuracy: 1, "\(s): the prop changed size")
            XCTAssertEqual(box(after, "prop").width, alone.width, accuracy: 1, "\(s): the piece is at the actor's size")
            XCTAssertEqual(box(after, "grip").isNull, true, "\(s): the piece is gone")
        }
    }

    func testGiveBothReachAndTheHandsMeet() throws {
        let r = try reel("m1-take")
        let gun = "turk-street/interiors/revolver"
        let tm = 11.5, e = 1.0 / 60
        // at the middle of the give the two near hands are together
        XCTAssertLessThan(gap(hand(r, "pass", "tai", tm), hand(r, "pass", "elvira", tm)), handsMeet)
        // the prop's grip, drawn in the giver's hand just before and in the receiver's just after, hardly moves
        let a = try handAndGrip(r, "pass", "tai", tm - e, prop: gun).grip, b = try handAndGrip(r, "pass", "elvira", tm + e, prop: gun).grip
        XCTAssertLessThan(gap(a, b), handsMeet, "the prop jumped \(gap(a, b))")
        // afterwards it stays at elvira's near hand
        for t in times(tm + 0.05, 17) {
            let (h, g) = try handAndGrip(r, "pass", "elvira", t, prop: gun)
            XCTAssertLessThan(gap(h, g), gripNearHand, "t=\(t)")
        }
        // elvira (who stood facing right) faces tai for the reach, and keeps it until her next action
        let el = actor(r, "pass", "elvira")
        XCTAssertFalse(HouseReel.state(el, 10.9).flip)
        for t in times(11.0 + 0.02, 11.98) { XCTAssertTrue(HouseReel.state(el, t).flip, "t=\(t)") }
        XCTAssertFalse(HouseReel.state(el, 12.5).flip)       // she walks right at 12
        XCTAssertGreaterThan(HouseReel.state(el, 12.5).pos.x, 860)
        // and both reached: elvira's arm is out toward the hand-off at the middle, and was not before
        XCTAssertNotEqual(person(HouseReel.state(el, tm).pose).arm[.near] ?? 0, 0)
        XCTAssertEqual(person(HouseReel.state(el, 10.9).pose), HousePose())
    }

    func testNotesForSizeAndForAReachThatMisses() throws {
        let r = try reel("m1-take")
        XCTAssertEqual(r.notes.filter { $0.contains("drawn at") }, [
            "note: scene size actor tai action 1: big-gun is drawn at tai's size once held (piece scale 2, actor scale 1)",
            "note: scene cast-b actor who action 1: cup is drawn at who's size once held (piece scale 1, actor scale 1.5)",
        ])
        let miss = r.notes.filter { $0.contains("can only reach within") }
        XCTAssertEqual(miss.count, 1, "\(miss)")
        XCTAssertTrue(miss[0].hasPrefix("note: scene high actor tai action 1: can only reach within "), miss[0])
        XCTAssertTrue(miss[0].hasSuffix(" units of gun"), miss[0])
        // a prop within reach (on the floor, on a table, from a chair) gets no note, and none is a problem
        XCTAssertEqual(r.problems.filter { $0.contains("reach") }, [])
    }

    // MARK: a big reel opens in bounded time

    /// Seconds. A reel of 5000 takes and gives, each reaching somewhere else, opens within this (debug build). The same budget as
    /// `testOpenIsCheapForABigReel`. Measured: 0.9 s.
    let bigReelBudget = 5.0

    /// Seconds of CPU the test process has used, all its threads together. Unlike the wall clock it doesn't run on while
    /// other jobs hold the cores, so a busy Mac doesn't fail a work budget measured with it (VT1).
    static func cpuSeconds() -> Double {
        var t = timespec()
        clock_gettime(CLOCK_PROCESS_CPUTIME_ID, &t)
        return Double(t.tv_sec) + Double(t.tv_nsec) / 1e9
    }

    /// CPU seconds the big reel may take to open (debug build). Measured: 1.14 to 1.19 s, at load 41 to 52 (VT1). It is the guard against work
    /// that grows faster than the reel (a loop over every earlier action for each action, as the gives once copied every
    /// segment): such work on 5000 actions costs many times this. Generous, as CPU time still grows on a loaded Mac
    /// (slower cores, shared caches); the reaches themselves are counted, not timed.
    let bigReelCPUBudget = 5.0

    func testReachesAreBoundedForABigReel() throws {
        // 498 props in a row, one scene, 2 actors: tai takes them in a different order each time round (2500 takes), and elvira
        // gives to tai 2500 times; every take is somewhere new to reach to
        let props = (0..<498).map { ["id": "p\($0)", "use": "turk-street/interiors/revolver", "x": 40 + $0 * 3, "y": 1770 - ($0 % 7) * 4] as [String: Any] }
        var actions: [[String: Any]] = []
        for i in 0..<2500 {
            actions.append(["actor": "tai", "verb": "take", "what": "p\((i * (2 * (i / 498) + 1)) % 498)", "seconds": 2])
            actions.append(["actor": "elvira", "verb": "give", "to": "tai", "seconds": 2])
        }
        let top: [String: Any] = ["format": "staging/2", "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
            "places": ["p": ["frame": "room", "time": "dim"]],
            "scenes": [["id": "big", "place": "p", "pieces": props,
                        "actors": ["tai": ["use": "turk-street/cast/tai"], "elvira": ["use": "turk-street/cast/elvira"]],
                        "start": ["tai": [300, 1775], "elvira": [340, 1775]], "actions": actions]]]
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("m1-big-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: d) }
        let path = d.appendingPathComponent("big.reel").path
        try JSONSerialization.data(withJSONObject: top).write(to: URL(fileURLWithPath: path))
        let t0 = Self.cpuSeconds()
        let r = try HouseReel(path: path)
        let took = Self.cpuSeconds() - t0
        print("BIG-REEL reaches: \(r.reachSolves) searches, \(took) CPU s")
        // the reaches are bounded by count: the cap is reached and no search runs past it
        XCTAssertEqual(r.reachSolves, HouseReel.maxReachSolves, "reach searches run")
        XCTAssertLessThan(took, bigReelCPUBudget, "CPU seconds to open")
        // past the cap it is a note, not a problem, once
        XCTAssertEqual(r.notes.filter { $0.contains("reaches to work out") },
                       ["note: the reel has more than \(HouseReel.maxReachSolves) reaches to work out; the rest reach straight out"])
        XCTAssertFalse(r.problems.contains { $0.contains("reaches to work out") })
    }

    /// Two actors pass one revolver to each other 2500 times, every give succeeding: opens in the same budget. Measured: 0.08 s
    /// (it was 5.8 s while every give copied all the segments and rebuilt the rig).
    func testPingPongGivesAreBounded() throws {
        var actions: [[String: Any]] = []
        for _ in 0..<1250 {
            actions += [["actor": "tai", "verb": "give", "to": "elvira", "seconds": 2], ["actor": "tai", "verb": "stand", "seconds": 2]]
            actions += [["actor": "elvira", "verb": "stand", "seconds": 2], ["actor": "elvira", "verb": "give", "to": "tai", "seconds": 2]]
        }
        let top: [String: Any] = ["format": "staging/2", "catalogue": HouseGoldenTests.house.appendingPathComponent("catalogue").path,
            "places": ["p": ["frame": "room", "time": "dim"]],
            "scenes": [["id": "pp", "place": "p",
                        "actors": ["tai": ["use": "turk-street/cast/tai", "holds": ["use": "turk-street/interiors/revolver"]],
                                   "elvira": ["use": "turk-street/cast/elvira"]],
                        "start": ["tai": [300, 1775], "elvira": [340, 1775]], "actions": actions]]]
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("m1-pp-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: d) }
        let path = d.appendingPathComponent("pp.reel").path
        try JSONSerialization.data(withJSONObject: top).write(to: URL(fileURLWithPath: path))
        let t0 = Date()
        let r = try HouseReel(path: path)
        let took = Date().timeIntervalSince(t0)
        XCTAssertLessThan(took, bigReelBudget)
        let changes = r.plans[0].actors.map { $0.holdsAt.count }.reduce(0, +)
        XCTAssertGreaterThan(changes, 4800, "most gives really happen (\(changes) changes of hands out of 5000)")
        XCTAssertEqual(r.problems, [])
    }

    /// The reach memo is reel-wide: another scene with the same pieces and starts but another cast (another drawing, another
    /// scale) must work out its own reach, not take the first scene's.
    func testReachMemoDoesNotCrossCasts() throws {
        let r = try reel("m1-take")
        for s in ["cast-a", "cast-b"] {
            let i = scene(r, s), who = actor(r, s, "who")
            let tm = who.holdsAt.first!.t
            let lay = box(try r.houseFrame(scene: i, t: tm - 1.0 / 60), "grip")
            XCTAssertFalse(lay.isNull)
            let h = hand(r, s, "who", tm)
            XCTAssertLessThan(gap(h, CGPoint(x: lay.midX, y: lay.midY)), handOnGrip, "\(s): the hand is off the grip")
        }
        XCTAssertNotEqual(person(HouseReel.state(actor(r, "cast-a", "who"), 2.5).pose), person(HouseReel.state(actor(r, "cast-b", "who"), 2.5).pose))
    }

    /// A give with no time reaches for nothing and turns nobody, but the prop still changes hands.
    func testAnEmptyGiveWindowAddsNoReach() throws {
        let r = try reel("m1-take")
        XCTAssertEqual(actor(r, "instant", "tai").overlays.count, 0)
        XCTAssertEqual(actor(r, "instant", "elvira").overlays.count, 0)
        XCTAssertEqual(actor(r, "instant", "elvira").holdsAt.count, 1)
        XCTAssertFalse(HouseReel.state(actor(r, "instant", "elvira"), 1).flip)
    }

    // MARK: a walk shorter than the stand-up

    func testShortWalkFromAPoseStillWalks() throws {
        let r = try reel("m1-walk")
        let a = actor(r, "short", "jim")
        let from = CGPoint(x: 100, y: 1790), to = CGPoint(x: 160, y: 1790)
        XCTAssertEqual(HouseReel.state(a, 1.999).pos, from)       // still standing in its pose until the walk's action starts
        XCTAssertLessThan(HouseReel.state(a, 2.3).pos.x, 160)
        XCTAssertGreaterThan(HouseReel.state(a, 2.3).pos.x, 100)  // 0.3 s into a 0.4 s walk: on the way
        for t in times(2.0, 2.399) { XCTAssertLessThan(HouseReel.state(a, t).pos.x, to.x, "t=\(t)") }
        XCTAssertEqual(HouseReel.state(a, 2.4).pos, to)
    }

    // MARK: 8. the crossing note

    func testCrossingNote() throws {
        let path = Self.path("m1-cross")
        let r = try HouseReel(path: path)
        XCTAssertEqual(r.problems, [])
        // one walk goes through the chair on its ground line (and one through an unnamed settee, the other way)
        XCTAssertEqual(r.notes.filter { !Self.isPaceNote($0) }, [
            "note: scene through actor tai action 1: the walk passes through chair (frankenstein/interiors/chair) on the same ground line",
            "note: scene back actor tai action 1: the walk passes through piece 1 (turk-street/interiors/settee) on the same ground line",
        ])
        // up to the chair, behind it (40 units of ground away) and in another layer: no note
        for id in ["up-to", "other-line", "other-layer"] { XCTAssertFalse(r.notes.contains { $0.contains("scene \(id) ") && !Self.isPaceNote($0) }, id) }
        // the check carries the notes, and they are no problems and no fallbacks
        let c = HouseReel.check(path)
        XCTAssertEqual(c.notes, r.notes)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.fallbacks, [])
        XCTAssertEqual(c.scenes, 5)
        XCTAssertEqual(StageReference.check(path).notes, r.notes)
        // a reel with nothing to note, and a staging/1 reel, have none
        XCTAssertEqual(try reel("use").notes.filter { !Self.isPaceNote($0) }, [])
        XCTAssertEqual(StageReference.check(HouseGoldenTests.house.deletingLastPathComponent().appendingPathComponent("reels/the-last-roll.reel").path).notes, [])
    }

    // MARK: 8b. the pace note (M4b): a walk or an enter far from the house pace of 80 units a second

    static func isPaceNote(_ n: String) -> Bool { n.contains(" units a second, ") }

    func testPaceNote() throws {
        let path = Self.path("m4-pace")
        let r = try HouseReel(path: path)
        XCTAssertEqual(r.problems, [])
        XCTAssertEqual(r.notes.sorted(), [
            "note: scene enter-exit actor jim action 1: walks 850 units in 40 seconds, 21.3 units a second, slow against the house pace of about 80 (10.6 seconds would match it)",
            "note: scene enter-exit actor tai action 1: walks 750 units in 2 seconds, 375 units a second, fast against the house pace of about 80 (9.4 seconds would match it)",
            "note: scene fast actor tai action 1: walks 700 units in 2 seconds, 350 units a second, fast against the house pace of about 80 (8.8 seconds would match it)",
            "note: scene slow actor jim action 1: walks 600 units in 30 seconds, 20 units a second, slow against the house pace of about 80 (7.5 seconds would match it)",
        ])
        // at the pace, and a one-second walk with almost nowhere to go (HouseStyle's shortest): no note
        XCTAssertFalse(r.notes.contains { $0.contains("scene at-pace ") })
        // a note, never a problem: the check passes and the walk is played as written
        let c = HouseReel.check(path)
        XCTAssertEqual(c.notes, r.notes)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.scenes, 4)
        let fast = try XCTUnwrap(r.plans.first { $0.id == "fast" }?.actors.first)
        XCTAssertEqual(HouseReel.state(fast, 2).pos.x, 900, accuracy: 0.5)
        // the edges: half and double the pace are within it
        XCTAssertNil(HouseReel.paceNote("x", distance: 400, seconds: 10))     // 40
        XCTAssertNil(HouseReel.paceNote("x", distance: 320, seconds: 2))      // 160
        XCTAssertNotNil(HouseReel.paceNote("x", distance: 390, seconds: 10))
        XCTAssertNotNil(HouseReel.paceNote("x", distance: 330, seconds: 2))
        XCTAssertNil(HouseReel.paceNote("x", distance: 10, seconds: 1))       // the one-second floor
    }

    func testPaceNoteIsSilentOnPlan9() throws {
        let pack = StarterSetTests.bundled.appendingPathComponent("reels")
        let files = try FileManager.default.contentsOfDirectory(atPath: pack.path).filter { $0.hasSuffix(".reel") }.sorted()
        XCTAssertEqual(files, ["abridged.reel", "full.reel", "summary.reel", "trailer.reel"])
        for f in files {
            let c = HouseReel.check(pack.appendingPathComponent(f).path)
            XCTAssertEqual(c.problems, [], f)
            XCTAssertEqual(c.notes.filter(Self.isPaceNote), [], f)
        }
    }

    // MARK: 9. Plan 9's skeleton (not in this repository: HouseStyle keeps it)

    func testPlan9Skeleton() throws {
        // look beside this repository (or the checkout this worktree belongs to) for HouseStyle
        var dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent()
        var found: URL? = nil
        for _ in 0..<12 {
            dir = dir.deletingLastPathComponent()
            let u = dir.deletingLastPathComponent().appendingPathComponent("HouseStyle/productions/plan-9/script-draft-ocr-0.2/skeleton.reel")
            if FileManager.default.fileExists(atPath: u.path) { found = u; break }
        }
        guard let skeleton = found else { throw XCTSkip("Plan 9's skeleton is not beside this repository") }
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("m1-skeleton-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: tmp) }
        try FileManager.default.createDirectory(at: tmp.appendingPathComponent("productions"), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: HouseGoldenTests.house.appendingPathComponent("catalogue"), to: tmp.appendingPathComponent("catalogue"))
        let copy = tmp.appendingPathComponent("productions/skeleton.reel")
        try FileManager.default.copyItem(at: skeleton, to: copy)
        let c = HouseReel.check(copy.path)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.fallbacks, [])
        XCTAssertEqual(c.scenes, 52)
        // its sit and take actors reach their sit pose and their reach gesture
        let r = try HouseReel(path: copy.path)
        var sits = 0, reaches = 0
        let sit = try HousePose(named: "sit")
        for plan in r.plans {
            for a in plan.actors where a.recipe.kind != "animal" {
                var sat = false, reached = false
                for s in a.segs where !s.walk {
                    if case .person(let q)? = s.pose, q == sit {
                        sat = true
                        if s.t1 > s.e1 { XCTAssertEqual(person(HouseReel.state(a, (s.e1 + s.t1) / 2).pose), sit, "\(plan.id) \(a.name)") }
                    }
                    if let rc = s.reach, rc.to > rc.from {
                        reached = true
                        XCTAssertGreaterThan(person(HouseReel.state(a, (rc.from + rc.to) / 2).pose).arm[.near] ?? 0, 70, "\(plan.id) \(a.name)")
                    }
                }
                if sat { sits += 1 }
                if reached { reaches += 1 }
            }
        }
        XCTAssertGreaterThan(sits, 0)
        XCTAssertGreaterThan(reaches, 0)
    }

    // MARK: 10. the stills do not change

    func testSingleStandsComeOutAsBefore() throws {
        let dir = HouseGoldenTests.house.appendingPathComponent("productions")
        let files = try FileManager.default.contentsOfDirectory(atPath: dir.path).filter { $0.hasSuffix(".reel") }.sorted()
        XCTAssertEqual(files.count, 10)   // nine productions and the house stock (D-0041)
        var actors = 0
        for f in files {
            let path = dir.appendingPathComponent(f).path
            let r = try HouseReel(path: path)
            let top = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: path))) as! [String: Any]
            for (i, plan) in r.plans.enumerated() {
                let scene = (top["scenes"] as! [[String: Any]]).first { $0["id"] as? String == plan.id }!
                let list = (scene["actions"] as? [[String: Any]]) ?? []
                for a in plan.actors {
                    let mine = list.filter { $0["actor"] as? String == a.name }
                    XCTAssertLessThanOrEqual(mine.count, 1, "\(f) \(plan.id) \(a.name)")
                    // the old rule: a single stand shows its pose as parsed (or none), in the place it starts, facing as asked
                    var expected: HouseReel.ActorPose? = nil
                    var flip = false
                    if let d = mine.first {
                        XCTAssertEqual(StagePlay.resolveVerb(d["verb"] as! String).0, "stand", "\(f) \(plan.id) \(a.name)")
                        var l = HouseReel.Loader(reelDir: dir)
                        if let pv = d["pose"] { expected = l.pose(pv, recipe: a.recipe, label: "x") }
                        if let fs = d["facing"] as? String { flip = fs == "left" }
                    }
                    for t in [0, r.duration(scene: i) / 2] {
                        let s = HouseReel.state(a, t)
                        XCTAssertEqual(s.pos, a.start, "\(f) \(plan.id) \(a.name) t=\(t)")
                        XCTAssertEqual(s.flip, mine.isEmpty ? false : flip, "\(f) \(plan.id) \(a.name) t=\(t)")
                        XCTAssertTrue(s.pose == expected, "\(f) \(plan.id) \(a.name) t=\(t)")
                    }
                    actors += 1
                }
            }
        }
        XCTAssertGreaterThan(actors, 100)
    }
}
