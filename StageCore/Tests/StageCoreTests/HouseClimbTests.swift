import XCTest
import CoreGraphics
@testable import StageCore

/// Climbing and camera pans in house reels (M5, FORMAT-2 §14, D-0056), against HouseStyle's accepted clips (D-0071):
/// `Tests/house/motion/climb-pan.json` is motion.py's own climb and pan, frame by frame (scripts/house-climb-refs.py).
final class HouseClimbTests: XCTestCase {
    static let refs = HouseGoldenTests.house.appendingPathComponent("motion/climb-pan.json")
    static func ref() throws -> [String: Any] { try JSONSerialization.jsonObject(with: Data(contentsOf: refs)) as! [String: Any] }
    static func recipe(_ key: String) throws -> HouseRecipe { try HouseRigTests.recipe(key) }

    /// The clip's ladder and climber, built by the engine alone.
    static func clipClimber() throws -> (HouseClimb.Climber, [CGPoint]) {
        let lad = try recipe("frankenstein/settings/ladder"), strutt = try recipe("frankenstein/cast/strutt")
        let rungs = HouseClimb.rungs(lad, x: 672, y: 1700, scale: 1.4, lean: 18)
        let c = HouseClimb.Climber(limbs: HouseClimb.Limbs(strutt)!, ladder: HouseClimb.Ladder(rungs: rungs)!, scale: 1)
        return (c, rungs)
    }

    // MARK: the engine against motion.py

    func testTheRungsAreMotionPysRungs() throws {
        let (_, rungs) = try Self.clipClimber()
        let want = ((try Self.ref())["climb"] as! [String: Any])["rungs"] as! [[Double]]
        XCTAssertEqual(rungs.count, want.count)
        for (a, b) in zip(rungs, want) {
            XCTAssertEqual(Double(a.x), b[0], accuracy: 1e-6); XCTAssertEqual(Double(a.y), b[1], accuracy: 1e-6)
        }
    }

    func testEveryFrameOfTheClipIsMotionPys() throws {
        let (c, _) = try Self.clipClimber()
        let cl = (try Self.ref())["climb"] as! [String: Any]
        let frames = cl["frames"] as! [[String: Any]]
        let path = HouseClimb.Path(climber: c, hand0: 3, moves: HouseClimb.moves(from: 3, to: 5), stand: (.zero, HousePose()))
        var worstPos = 0.0, worstJoint = 0.0, misses = 0
        for (i, f) in frames.enumerated() {
            let got = path.at(Double(i) / Double(frames.count))
            worstPos = max(worstPos, abs(Double(got.pos.x) - (f["x"] as! Double)), abs(Double(got.pos.y) - (f["y"] as! Double)))
            let p = f["pose"] as! [String: Double]
            let q = got.pose
            let mine: [String: CGFloat] = ["lean": q.lean, "arm-near": q.arm[.near]!, "elbow-near": q.elbow[.near]!, "arm-far": q.arm[.far]!,
                                           "elbow-far": q.elbow[.far]!, "leg-near": q.leg[.near]!, "knee-near": q.knee[.near]!,
                                           "leg-far": q.leg[.far]!, "knee-far": q.knee[.far]!]
            for (k, v) in p { worstJoint = max(worstJoint, abs(Double(mine[k]!) - v)) }
            if got.miss > HouseClimb.missNote { misses += 1 }
        }
        print("climb against motion.py: worst position \(worstPos), worst joint \(worstJoint) degrees, \(misses) frames with a miss over 3")
        XCTAssertLessThan(worstPos, 1e-6)
        XCTAssertLessThan(worstJoint, 1e-4)
        XCTAssertEqual(misses, cl["misses"] as! Int)
    }

    func testTheMovesGoLimbByLimbAndComeDownBackwards() {
        XCTAssertEqual(HouseClimb.moves(from: 2, to: 3), [.limb(.footNear, 1), .limb(.footFar, 1), .limb(.handNear, 1), .limb(.handFar, 1)])
        XCTAssertEqual(HouseClimb.moves(from: 3, to: 2), [.limb(.handFar, -1), .limb(.handNear, -1), .limb(.footFar, -1), .limb(.footNear, -1)])
        XCTAssertEqual(HouseClimb.moves(from: 2, to: 4).count, 8)
        XCTAssertEqual(HouseClimb.moves(from: 4, to: 4), [])
    }

    /// A ladder whose top leans left is climbed from its right, facing left, the torso leaning with it.
    func testALadderLeaningLeftIsClimbedFromTheRight() throws {
        let lad = try Self.recipe("frankenstein/settings/ladder")
        let right = HouseClimb.Ladder(rungs: HouseClimb.rungs(lad, x: 672, y: 1700, scale: 1.4, lean: 18))!
        let left = HouseClimb.Ladder(rungs: HouseClimb.rungs(lad, x: 672, y: 1700, scale: 1.4, lean: -18))!
        let upright = HouseClimb.Ladder(rungs: HouseClimb.rungs(lad, x: 672, y: 1700, scale: 1.4))!
        XCTAssertFalse(right.facesLeft); XCTAssertTrue(left.facesLeft); XCTAssertFalse(upright.facesLeft)
        XCTAssertLessThan(right.back.dx, 0); XCTAssertGreaterThan(left.back.dx, 0)
        XCTAssertLessThan(right.back.dy, 0); XCTAssertLessThan(left.back.dy, 0)          // the upper side, both ways
        XCTAssertEqual(right.lean, 18, accuracy: 1e-9); XCTAssertEqual(left.lean, -18, accuracy: 1e-9)
        let strutt = HouseClimb.Limbs(try Self.recipe("frankenstein/cast/strutt"))!
        XCTAssertEqual(HouseClimb.Climber(limbs: strutt, ladder: left, scale: 1).lean, 18, accuracy: 1e-9)
    }

    // MARK: the climb in a reel (Tests/house/reels/m5-climb-pan.reel)

    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    static func reel(_ n: String) throws -> HouseReel { try HouseReel(path: reels.appendingPathComponent(n + ".reel").path) }
    func plan(_ r: HouseReel, _ id: String) -> HouseReel.Plan { r.plans[r.sceneIDs.firstIndex(of: id)!] }
    func strutt(_ r: HouseReel) -> HouseReel.Actor { plan(r, "climb").actors.first { $0.name == "strutt" }! }
    func segs(_ a: HouseReel.Actor, _ n: Int) -> [HouseReel.Seg] { a.segs.filter { $0.n == n } }
    func person(_ p: HouseReel.ActorPose?) -> HousePose { if case .person(let q)? = p { return q }; return HousePose() }

    /// The ends of the hands (the rig's own hand point) and feet (the ankle), in world units, as drawn at t.
    func ends(_ a: HouseReel.Actor, _ t: Double) -> [HouseClimb.Limb: CGPoint] {
        let s = HouseReel.state(a, t), q = person(s.pose), limbs = HouseClimb.Limbs(a.recipe, variants: a.variants)!
        func world(_ p: CGPoint) -> CGPoint {
            CGPoint(x: s.pos.x + ((s.flip ? a.spanL + a.spanR - p.x : p.x) - a.spanL) * a.scale, y: s.pos.y + (p.y - a.recipe.ground) * a.scale)
        }
        var out: [HouseClimb.Limb: CGPoint] = [:]
        for side in HouseSide.allCases {
            out[side == .near ? .handNear : .handFar] = world(HouseRig.handPoint(a.recipe, side: side, pose: q)!)
            out[side == .near ? .footNear : .footFar] = world(limbs.ankle(side, leg: q.leg[side] ?? 0, knee: q.knee[side] ?? 0))
        }
        return out
    }

    /// Strutt's second climb (rung 4 to the top, 4 seconds) is the clip, frame for frame.
    func testTheReelsClimbIsTheClip() throws {
        let a = strutt(try Self.reel("m5-climb-pan"))
        let s = segs(a, 2)
        XCTAssertEqual(s.count, 1)
        XCTAssertEqual(s[0].t0, 3); XCTAssertEqual(s[0].t1, 7)
        let frames = ((try Self.ref())["climb"] as! [String: Any])["frames"] as! [[String: Any]]
        var worst = 0.0
        for (i, f) in frames.enumerated() {
            let st = HouseReel.state(a, 3 + Double(i) / 24)
            worst = max(worst, abs(Double(st.pos.x) - (f["x"] as! Double)), abs(Double(st.pos.y) - (f["y"] as! Double)))
            let p = f["pose"] as! [String: Double], q = person(st.pose)
            XCTAssertEqual(Double(q.arm[.near]!), p["arm-near"]!, accuracy: 1e-4)
            XCTAssertEqual(Double(q.knee[.far]!), p["knee-far"]!, accuracy: 1e-4)
            XCTAssertFalse(st.flip)
        }
        XCTAssertLessThan(worst, 1e-6)
    }

    /// Hands and feet are on their rungs (feet a sole above) whenever no limb is moving, through every climb of the
    /// scene, up and down, within the clip's own tolerance: motion.py's near foot misses by up to 5.5 units.
    func testHandsAndFeetAreOnTheirRungs() throws {
        let a = strutt(try Self.reel("m5-climb-pan"))
        var worstHand: CGFloat = 0, worstFoot: CGFloat = 0, checked = 0
        for s in a.segs {
            guard let c = s.climb else { continue }
            let rungs = c.climber.ladder.rungs
            // every boundary between moves where all four limbs hold (not before a mount, not after a dismount)
            for m in 0...c.moves.count {
                if m < c.moves.count, c.moves[m] == .mount { continue }
                if m > 0, c.moves[m - 1] == .dismount { continue }
                let t = s.t0 + (s.t1 - s.t0) * Double(m) / Double(c.moves.count)
                let h = c.holds(before: m)
                for (limb, p) in ends(a, t) {
                    let r = rungs[Int(h[limb]!)]
                    let target = CGPoint(x: r.x, y: r.y - (limb.isHand ? 0 : HouseClimb.sole * a.scale))
                    let d = hypot(p.x - target.x, p.y - target.y)
                    if limb.isHand { worstHand = max(worstHand, d) } else { worstFoot = max(worstFoot, d) }
                }
                checked += 1
            }
        }
        print("rungs: \(checked) holds checked; hands within \(worstHand), feet within \(worstFoot)")
        XCTAssertEqual(checked, 28)              // 5 + 9 + 9 + 5 boundaries in the four climbs
        XCTAssertLessThan(worstHand, 2)          // measured 1.65
        XCTAssertLessThan(worstFoot, 5.6)        // measured 4.40; the clip's own worst is 5.5
    }

    /// One limb moves at a time, in the order near foot, far foot, near hand, far hand going up, and the reverse going
    /// down: over each move the limb that travels farthest is that move's limb, and the others stay within a few units.
    func testOneLimbMovesAtATimeInOrder() throws {
        let a = strutt(try Self.reel("m5-climb-pan"))
        var moves = 0
        for s in a.segs {
            guard let c = s.climb else { continue }
            let dt = (s.t1 - s.t0) / Double(c.moves.count)
            for (m, mv) in c.moves.enumerated() {
                guard case .limb(let limb, _) = mv else { continue }
                let e0 = ends(a, s.t0 + dt * Double(m) + 1e-9), e1 = ends(a, s.t0 + dt * Double(m + 1) - 1e-9)
                let moved = e0.keys.map { k in (k, hypot(e1[k]!.x - e0[k]!.x, e1[k]!.y - e0[k]!.y)) }.sorted { $0.1 > $1.1 }
                XCTAssertEqual(moved[0].0, limb, "move \(m) of the climb from \(s.t0)")
                XCTAssertGreaterThan(moved[0].1, 15)                 // a rung's gap is 41.6 at the ladder's 1.4 scale
                if limb.isHand { XCTAssertLessThan(moved[1].1, 6) }  // the others, held (a foot move lifts the hips, so the hands' fit moves a little)
                moves += 1
            }
        }
        XCTAssertEqual(moves, 4 + 8 + 8 + 4)        // up to 4, up to the top, down to 4, and down before the walk
    }

    /// The climber stays at the top through the say, climbs down to rung 4, and the walk climbs down to the foot first
    /// and then walks: the scene's other actions run on the ladder only as waits.
    func testItStaysAtTheTopAndClimbsDownBeforeTheWalk() throws {
        let r = try Self.reel("m5-climb-pan"), a = strutt(r)
        let top = HouseReel.state(a, 7)
        for t in stride(from: 7.0, through: 9.0, by: 0.25) {
            let s = HouseReel.state(a, t)
            XCTAssertEqual(s.pos, top.pos); XCTAssertEqual(s.pose, top.pose)
        }
        let rungs = segs(a, 2)[0].climb!.climber.ladder.rungs
        let atTop = ends(a, 8)
        XCTAssertLessThan(hypot(atTop[.handNear]!.x - rungs[5].x, atTop[.handNear]!.y - rungs[5].y), 3)     // hands on the top rung
        let down = ends(a, 13)
        XCTAssertLessThan(hypot(down[.handFar]!.x - rungs[3].x, down[.handFar]!.y - rungs[3].y), 3)        // hands back on rung 4
        // the walk: getting off first (4 moves and the step down, at the pace of the climb down), then walking
        let w = segs(a, 5)
        XCTAssertEqual(w.count, 2)
        XCTAssertNotNil(w[0].climb); XCTAssertTrue(w[0].climb!.endsOff)
        XCTAssertEqual(w[0].t1 - w[0].t0, 5 * 0.5, accuracy: 1e-9)
        XCTAssertTrue(w[1].walk)
        XCTAssertEqual(w[1].from, w[0].to)
        XCTAssertEqual(HouseReel.state(a, 20).pos, CGPoint(x: 430, y: 1720))
        // drawn in front of the ladder while on it, and at its own layer once off
        XCTAssertEqual(segs(a, 3)[0].layer, 0.5)
        XCTAssertNil(w[1].layer)
        let f = try r.houseFrame(scene: 0, t: 8)
        XCTAssertFalse(f.marks.isEmpty)
    }

    /// The climb starts with a walk to the ladder's foot at the house pace, then the step up onto it.
    func testItWalksToTheFootFirst() throws {
        let a = strutt(try Self.reel("m5-climb-pan"))
        let s = segs(a, 1)
        XCTAssertEqual(s.count, 2)
        XCTAssertTrue(s[0].walk); XCTAssertEqual(s[0].t0, 0)
        XCTAssertEqual(s[0].t1, Double(s[0].length / HouseReel.pace), accuracy: 1e-9)
        XCTAssertEqual(s[1].climb?.moves.first, .mount)
        XCTAssertEqual(s[1].climb?.moves.count, 1 + 4)
        XCTAssertEqual(s[0].layer, 0.5); XCTAssertEqual(s[1].layer, 0.5)      // in front of the ladder from the walk up
        XCTAssertEqual(s[1].t1, 3)
    }

    // MARK: the pan

    /// The pan scene's camera, at every frame of the clip, is motion.py's: eased (cosine) from -400 to 900 over 8 s.
    /// The clip's frame f of 192 is at the ease's f / 191, so it is compared at that time. The 30% rule holds at every
    /// frame: w never goes below the narrower end (both 1400 here, so a grown-up is 14.6% of the picture).
    func testThePanIsTheClipsPan() throws {
        let r = try Self.reel("m5-climb-pan"), p = plan(r, "pan")
        XCTAssertEqual(p.pans.count, 1)
        let pan = ((try Self.ref())["pan"] as! [String: Any])
        let cams = pan["cameras"] as! [[String: Double]]
        var worst = 0.0
        for (f, c) in cams.enumerated() {
            let t = 8 * Double(f) / Double(cams.count - 1)
            let mine = HouseReel.panCamera(p, t)!
            worst = max(worst, abs(Double(mine.x) - c["x"]!), abs(Double(mine.y) - c["y"]!), abs(Double(mine.w) - c["w"]!))
            XCTAssertGreaterThanOrEqual(mine.w, min(p.pans[0].from.w, p.pans[0].to.w) - 1e-9)
            XCTAssertGreaterThanOrEqual(mine.w, HouseReel.leastWidth)
        }
        XCTAssertLessThan(worst, 1e-9)
        // the drawn frame's view: start, middle and end
        for (t, x) in [(0.0, -400.0), (4.0, 250.0), (8.0, 900.0), (8.5, 900.0)] {
            let f = try r.houseFrame(scene: 1, t: t)
            XCTAssertEqual(Double(f.viewBox.minX), x, accuracy: 0.05, "t \(t)")
            XCTAssertEqual(Double(f.viewBox.width), 1400, accuracy: 0.05)
            XCTAssertEqual(Double(f.viewBox.minY), 1100 - 30, accuracy: 0.05)
        }
    }

    /// A move that also changes w keeps D-0060's rule at every moment when both ends keep it: w is eased from one end
    /// to the other, never past either.
    func testAZoomingPanNeverGoesNarrowerThanItsEnds() {
        let pan = HouseReel.Pan(at: 0, seconds: 3, from: (0, 1100, 1400), to: (300, 1300, 700))
        var least = CGFloat.infinity
        for i in 0...3000 { least = min(least, pan.camera(Double(i) / 3000).w) }
        XCTAssertEqual(least, 700, accuracy: 1e-9)
        XCTAssertGreaterThan(least, HouseReel.leastWidth)
        XCTAssertEqual(HouseReel.leastWidth, 681.48, accuracy: 0.01)
    }

    /// The Shot control set to a shot holds the scene's own camera through its pans; "Scene's own" plays them.
    func testAShotHoldsTheScenesOwnCamera() throws {
        let r = try Self.reel("m5-climb-pan")
        XCTAssertEqual(Double(try r.houseFrame(scene: 1, t: 4, pans: false).viewBox.minX), -400, accuracy: 0.05)
        XCTAssertEqual(Double(try r.houseFrame(scene: 1, t: 4, pans: true).viewBox.minX), 250, accuracy: 0.05)
        XCTAssertNotNil(r.image(scene: 1, t: 4, width: 320, pans: false))
    }

    // MARK: --check

    func testCheckReportsEveryProblemAndNote() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("m5-problems.reel").path)
        let all = (c.problems + c.notes).joined(separator: "\n")
        for want in [
            "goat action 1: an animal cannot climb",
            "action 1: on names nowhere, which is not a piece in this scene",
            "action 2: a climb needs an \"on\" naming a ladder piece",
            "torch (frankenstein/settings/torch) has no rungs",
            "lantern (frankenstein/settings/lantern-on-a-post) has 2 rungs; a climb needs at least 3",
            "action 5: a climb's \"to\" must be a rung, a whole number",
            "action 6: to 1 is below the lowest hold",
            "action 7: to 9 is past the top of ladder (rung 6); the top is used",
            "action 7: \"pose\" is not used on climb",
            "action 7: the near foot misses its rung by up to 5.5 units",
            "action 8: strutt is on ladder; only climb, walk, say, think and waits work there",
            "shot 1: pan w must be at least 10",
            "shot 2: house reels have no cuts between shots yet",
            "shot 3: needs a pan",
            "shot 4: starts after the scene's actions end",
            "shot 5: \"ease\" is not used here",
            "shot 5: the pan is 600 wide at its narrowest, so a grown-up takes up 34.1%",
            "shot 6: runs past the end of the scene (to 9 seconds; the scene's actions last 6)",
            "shot 6: the pan shows x 300 to 1800, past where the scene's pieces stop",
            "scene pan-no-camera shot 1: a pan needs the scene to have a camera",
            "lisetta action 1: flat-ladder (frankenstein/settings/ladder) has rungs, but they don't go up",
        ] { XCTAssertTrue(all.contains(want), "missing: \(want)") }
        XCTAssertEqual(c.problems.count, 17)
        XCTAssertFalse(all.contains("action 9"))            // a say on the ladder is a wait
        let ok = HouseReel.check(Self.reels.appendingPathComponent("m5-climb-pan.reel").path)
        XCTAssertEqual(ok.problems, [])
    }

    // MARK: nothing else changes

    /// staging/1 still reads `climb` as a walk; only a house reel has the word.
    func testStagingOneStillReadsClimbAsAWalk() {
        XCTAssertEqual(StagePlay.resolveVerb("climb").0, "walk")
        XCTAssertFalse(HouseReel.walks("climb")); XCTAssertFalse(HouseReel.walks(" Climb "))
        XCTAssertTrue(HouseReel.walks("walk")); XCTAssertTrue(HouseReel.walks("stroll"))
        XCTAssertFalse(HouseReel.waitsInside("climb", posed: false))
    }

    /// No other house reel climbs or pans, so none of the new code draws any of their frames: no segment has a climb
    /// or a layer of its own, and no scene a pan. (The stills themselves are compared byte for byte in M5's hand-back.)
    func testReelsWithoutClimbOrPanTakeNoNewPath() throws {
        let fm = FileManager.default
        var reels = try fm.contentsOfDirectory(atPath: Self.reels.path).filter { $0.hasSuffix(".reel") && !$0.hasPrefix("m5-") && !$0.hasPrefix("sl1-") && !$0.hasPrefix("sw1-") }
            .map { Self.reels.appendingPathComponent($0).path }
        let prods = HouseGoldenTests.house.appendingPathComponent("productions")
        reels += try fm.contentsOfDirectory(atPath: prods.path).filter { $0.hasSuffix(".reel") }.map { prods.appendingPathComponent($0).path }
        var scenes = 0
        for path in reels {
            guard let r = try? HouseReel(path: path) else { continue }
            for p in r.plans {
                scenes += 1
                XCTAssertTrue(p.pans.isEmpty, path)
                for a in p.actors { for s in a.segs { XCTAssertNil(s.climb, path); XCTAssertNil(s.layer, path) } }
            }
        }
        XCTAssertGreaterThan(scenes, 100)
    }
}
