import XCTest
import CoreGraphics
@testable import StageCore

/// The walk of HouseStyle's accepted motion clips (M2, D-0054; HouseStyle D-0071, D-0072): the planted foot stays where
/// it landed, leg garments bend by where they sit, a long dress keeps its hem on the floor, and a held torch stays
/// upright with its arm kept up. The scenes are `m2-motion` in Tests/house/reels/ (the clips' scenes, people, cameras
/// and distances), and M1's `m1-walk`.
final class HouseWalkTests: XCTestCase {
    // MARK: tolerances, each measured first and then set just above what was measured (the measurement is in the comment)

    /// World units. Over one stance the planted foot's drawn middle moves by at most this. It is not 0 because the
    /// foot's pieces turn about the hip with the leg: only the ankle is exactly still. Measured over 136 stances: 1.24
    /// (the Monster, the biggest), 0.98 (Tai), 0.82 (Jim). The walk before M2 slid it by about a whole stride.
    let plantedSpread: CGFloat = 1.4
    /// World units. Between samples 1/240 s apart the planted foot moves by at most this. Measured: 0.12.
    let plantedStep: CGFloat = 0.2
    /// Drawing units. The lowest point of the drawn feet is this near the ground line through a walk. Measured: 2e-13.
    let soleOnGround: CGFloat = 0.6
    /// Drawing units. A floor-length dress's hem stays this near where it stands. Measured: 1e-13.
    let hemStill: CGFloat = 0.6
    /// World units. A held torch's drawn width and height change by at most this through a walk (it is moved, never
    /// turned). Measured: 2e-13.
    let torchSize: CGFloat = 0.01
    /// Degrees. A raised arm that holds something stays this near its angle through a walk: half the most a leg
    /// turns (the swing plus the swinging thigh's lift, 11.5 + 20, by half). Measured: 10.67 off 115.
    let heldArmSway: CGFloat = 0.5 * (11.5 + 20) + 0.01
    let dt = 1.0 / 240

    static let reels = HouseGoldenTests.house.appendingPathComponent("reels")
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }
    func scene(_ r: HouseReel, _ id: String) -> Int { r.sceneIDs.firstIndex(of: id)! }
    func actor(_ r: HouseReel, _ s: String, _ name: String) -> HouseReel.Actor { r.plans[scene(r, s)].actors.first { $0.name == name }! }
    func box(_ f: HouseFrame, _ part: String) -> CGRect {
        f.marks.filter { $0.part == part }.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
    }
    func person(_ p: HouseReel.ActorPose?) -> HousePose {
        if case .person(let q)? = p { return q }
        return HousePose()
    }
    /// The walk segment an actor is in at t, and the distance walked then, in drawing units; nil when not walking.
    func walking(_ a: HouseReel.Actor, _ t: Double) -> (seg: Int, distance: CGFloat)? {
        guard let k = HouseReel.lastSeg(a.segs, t), a.segs[k].walk, t < a.segs[k].t1, a.segs[k].t1 > a.segs[k].t0 else { return nil }
        let s = a.segs[k], u = CGFloat((t - s.t0) / (s.t1 - s.t0))
        return (k, s.dist0 + u * s.length / a.scale)
    }
    static func recipe(_ key: String) throws -> HouseRecipe { try HouseRigTests.recipe(key) }

    // MARK: 1. the planted foot stays planted

    /// By stance, as the rig counts them (`HouseRig.stance`): through each half-stride the planted foot, as drawn in the
    /// frame, stays on one spot. Before M2 it crept forward by up to twice the body's speed (`walk-foot-creep`).
    func testThePlantedFootNeverSlides() throws {
        var stances = 0, worstSpread: CGFloat = 0, worstStep: CGFloat = 0
        let cases: [(String, String, String, Double, Double)] = [
            ("m1-walk", "walk-tai", "tai", 0, 5), ("m1-walk", "walk-jim", "jim", 2, 7.4),
            ("m2-motion", "walk-trousers", "julio", 0, 3), ("m2-motion", "walk-skirts", "lisetta", 0, 3),
            ("m2-motion", "walk-skirts", "rosaura", 0, 3), ("m2-motion", "torch", "the-monster", 0.5, 3.5),
        ]
        for (file, id, who, from, to) in cases {
            let r = try reel(file), i = scene(r, id), a = actor(r, id, who)
            var key = "", xs: [CGFloat] = []
            func close() {
                guard xs.count >= 4 else { return }
                stances += 1
                let spread = xs.max()! - xs.min()!
                worstSpread = max(worstSpread, spread)
                XCTAssertLessThanOrEqual(spread, plantedSpread, "\(id) \(who): a stance's planted foot moved \(spread)")
            }
            for t in stride(from: from, to: to, by: dt) {
                guard let w = walking(a, t), let st = HouseRig.stance(a.recipe, distance: w.distance, variants: a.variants) else { continue }
                let k = "\(w.seg)-\(st.side)-\(Int((w.distance / HouseRig.swingStep(a.recipe, variants: a.variants)!).rounded(.down)))"
                let foot = box(try r.houseFrame(scene: i, t: t), "foot-\(st.side.rawValue)")
                if k != key { close(); xs = []; key = k }
                if let last = xs.last {
                    let d = abs(foot.midX - last)
                    worstStep = max(worstStep, d)
                    XCTAssertLessThanOrEqual(d, plantedStep, "\(id) \(who) t=\(t): the planted foot moved \(d)")
                }
                xs.append(foot.midX)
            }
            close()
        }
        XCTAssertGreaterThanOrEqual(stances, 100)
    }

    /// The rig's law itself: through a stance the ankle (the leg's pivot plus its length, turned by the leg's angle)
    /// stays at one world x while the body goes forward evenly; the near leg is planted first, at +swing; the
    /// swinging leg's thigh and knee lift most at mid-swing; the lowest sole meets the ground.
    func testTheWalkMatchesTheAcceptedClip() throws {
        let r = try Self.recipe("treasure-island/cast/jim-hawkins")
        let adds = HouseRig.shown(r, variants: []).map(\.add)
        let hip = HouseRig.hip(adds)!, L = r.ground - hip.y
        let step = HouseRig.swingStep(r)!
        XCTAssertEqual(step, 2 * L * sin(HouseRig.swing * .pi / 180), accuracy: 1e-9)
        let w0 = HouseRig.walk(r, distance: 0)
        XCTAssertEqual(w0.leg[.near]!, HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(w0.leg[.far]!, -HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(w0.knee[.far] ?? 0, 0, accuracy: 1e-9)
        XCTAssertEqual(w0.arm[.near]!, -HouseRig.armSwing * HouseRig.swing, accuracy: 1e-9)
        XCTAssertEqual(w0.elbow[.far]!, HouseRig.armElbow, accuracy: 1e-9)
        let mid = HouseRig.walk(r, distance: step / 2)
        XCTAssertEqual(mid.leg[.near]!, 0, accuracy: 1e-9)
        XCTAssertEqual(mid.leg[.far]!, HouseRig.hipLift, accuracy: 1e-9)
        XCTAssertEqual(mid.knee[.far]!, HouseRig.kneeLift, accuracy: 1e-9)
        let next = HouseRig.walk(r, distance: step * 1.000001)
        XCTAssertEqual(next.leg[.far]!, HouseRig.swing, accuracy: 1e-3, "the far leg is planted next")
        XCTAssertEqual(HouseRig.stance(r, distance: step * 1.5)!.side, .far)
        // the ankle of the planted leg, in world x (the body at `d`), never moves through the stance
        let near = adds.first { $0.part == "leg-near" }!
        func ankle(_ d: CGFloat) -> CGFloat { d + near.pivot.x + L * sin(HouseRig.walk(r, distance: d).leg[.near]! * .pi / 180) }
        let a0 = ankle(0)
        for i in 1...20 { XCTAssertEqual(ankle(step * CGFloat(i) / 20.0001), a0, accuracy: 1e-6) }
        // the lowest drawn sole is on the ground line
        var worst: CGFloat = 0
        for i in 0..<40 {
            let d = step * 2 * CGFloat(i) / 40, p = HouseRig.walk(r, distance: d)
            let marks = HouseRig.marks(r, pose: p).filter { $0.part.hasPrefix("foot-") }
            let low = marks.map { $0.path.boundingBoxOfPath.maxY }.max()!
            worst = max(worst, abs(low - r.ground))
        }
        XCTAssertLessThanOrEqual(worst, soleOnGround)
        // a figure without legs stands; a hostile distance stands
        XCTAssertEqual(HouseRig.walk(r, distance: .nan), HousePose())
        XCTAssertEqual(HouseRig.walk(r, distance: -1), HousePose())
    }

    // MARK: 2. leg garments by where they sit (D-0072)

    /// With the knee bent, a garment wholly below the knee (Julio's boot shaft) turns with the shin, one wholly above it
    /// (Frankenstein's breeches) stays with the thigh, and one across it (Jim's trousers) bends at the knee.
    func testLegGarmentsBendByWhereTheySit() throws {
        var bent = HousePose(); bent.knee[.near] = 35
        for (key, kind) in [("frankenstein/cast/julio", "below"), ("frankenstein/cast/frankenstein", "above"), ("treasure-island/cast/jim-hawkins", "across")] {
            let r = try Self.recipe(key)
            let leg = HouseRig.shown(r, variants: []).map(\.add).first { $0.part == "leg-near" }!
            let knee = CGPoint(x: leg.pivot.x, y: leg.y + leg.h / 2)
            let straight = HouseRig.marks(r).filter { $0.part == "garment-leg-near" }
            let folded = HouseRig.marks(r, pose: bent).filter { $0.part == "garment-leg-near" }
            XCTAssertFalse(straight.isEmpty, key)
            let b0 = straight.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
            let b1 = folded.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
            switch kind {
            case "above":
                XCTAssertEqual(folded.count, straight.count, key)
                XCTAssertEqual(b1, b0, "\(key): breeches stay with the thigh")
            case "below":
                var t = HouseRig.turn(35, about: knee)
                let turned = straight.compactMap { $0.path.copy(using: &t)?.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) }
                XCTAssertEqual(folded.count, straight.count, key)
                XCTAssertEqual(b1.minX, turned.minX, accuracy: 1e-6, "\(key): a boot shaft turns with the shin")
                XCTAssertEqual(b1.maxY, turned.maxY, accuracy: 1e-6, key)
            default:
                XCTAssertGreaterThan(folded.count, straight.count, "\(key): trousers are split at the knee")
                XCTAssertEqual(b1.minY, b0.minY, accuracy: 1e-6, "\(key): the top stays at the hip")
                XCTAssertNotEqual(b1, b0, key)
            }
        }
    }

    /// Through the walk, the floor-length dress (Rosaura's, the clip's gliding dress, kept as it is) keeps its hem on
    /// one line while the legs go on beneath it.
    func testAFloorLengthDressKeepsItsHemOnTheFloor() throws {
        let r = try reel("m2-motion"), a = actor(r, "walk-skirts", "rosaura")
        func hem(_ p: HousePose) -> CGFloat {
            HouseRig.marks(a.recipe, pose: p, variants: a.variants).filter { $0.part == "garment-body" }.map { $0.path.boundingBoxOfPath.maxY }.max()!
        }
        let hem0 = hem(HousePose())
        var worst: CGFloat = 0, samples = 0
        for t in stride(from: 0.0, to: 3, by: 1.0 / 30) where walking(a, t) != nil {
            samples += 1
            worst = max(worst, abs(hem(person(HouseReel.state(a, t).pose)) - hem0))
        }
        XCTAssertGreaterThan(samples, 60)
        XCTAssertLessThanOrEqual(worst, hemStill)
    }

    // MARK: 3. a held torch stays upright

    /// The Monster walks with the torch held up (torch.mp4): the torch is never turned, its grip stays at the hand, the
    /// raised arm stays within half a leg's turn of its angle, and the free arm swings.
    func testATorchStaysUprightWhileWalking() throws {
        let r = try reel("m2-motion"), i = scene(r, "torch"), a = actor(r, "torch", "the-monster")
        let size0 = box(try r.houseFrame(scene: i, t: 0.5), "prop").size
        var worstSize: CGFloat = 0, worstArm: CGFloat = 0, farMax: CGFloat = 0, samples = 0
        for t in stride(from: 0.5, to: 3.5, by: 1.0 / 30) {
            guard walking(a, t) != nil else { continue }
            samples += 1
            let p = person(HouseReel.state(a, t).pose)
            let s = box(try r.houseFrame(scene: i, t: t), "prop").size
            worstSize = max(worstSize, abs(s.width - size0.width), abs(s.height - size0.height))
            worstArm = max(worstArm, abs((p.arm[.near] ?? 0) - 115))
            farMax = max(farMax, abs(p.arm[.far] ?? 0))
        }
        XCTAssertGreaterThan(samples, 60)
        XCTAssertLessThanOrEqual(worstSize, torchSize)
        XCTAssertLessThanOrEqual(worstArm, heldArmSway)
        XCTAssertGreaterThan(worstArm, 1, "the held arm sways a little")
        XCTAssertGreaterThan(farMax, 10, "the free arm swings")
        // and the arm is still up when the walk has ended
        XCTAssertEqual(person(HouseReel.state(a, 3.6).pose).arm[.near] ?? 0, 115, accuracy: 1e-9)
    }

    /// From a pose with a lean and the far arm out, the stand-up before the walk straightens the rest but keeps the
    /// torch arm and its elbow; a later stand with no pose lowers it.
    func testTheStandUpKeepsTheTorchArm() throws {
        let r = try reel("m2-motion"), a = actor(r, "torch-stand-up", "the-monster")
        for t in stride(from: 0.0, to: 4.0, by: 1.0 / 30) {
            let p = person(HouseReel.state(a, t).pose)
            XCTAssertEqual(p.elbow[.near] ?? 0, 20, accuracy: 1e-9, "t=\(t)")
            if t < 1.4 { XCTAssertEqual(p.arm[.near] ?? 0, 115, accuracy: 1e-9, "t=\(t)") }
            else { XCTAssertLessThanOrEqual(abs((p.arm[.near] ?? 0) - 115), heldArmSway, "t=\(t)") }
        }
        let up = person(HouseReel.state(a, 1.4 - 1e-6).pose)        // the end of the stand-up, just before the walk
        XCTAssertEqual(up.lean, 0, accuracy: 1e-3, "the lean has eased out")
        XCTAssertEqual(up.arm[.far] ?? 0, 0, accuracy: 1e-3, "the far arm has come down")
        XCTAssertEqual(person(HouseReel.state(a, 4.9).pose).arm[.near] ?? 0, 0, accuracy: 1e-9, "the stand with no pose lowers it")
    }

    /// A torch held at the side sways by half a leg's turn, not the free arm's swing.
    func testATorchAtTheSideSwaysLess() throws {
        let r = try reel("m2-motion"), a = actor(r, "torch-low", "the-monster")
        var worst: CGFloat = 0
        for t in stride(from: 0.0, to: 3, by: 1.0 / 30) {
            let p = person(HouseReel.state(a, t).pose)
            worst = max(worst, abs(p.arm[.near] ?? 0))
            XCTAssertEqual(p.arm[.near] ?? 0, -HouseRig.heldSway * (p.leg[.near] ?? 0), accuracy: 1e-9)
        }
        XCTAssertLessThanOrEqual(worst, heldArmSway)
    }

    /// A give that stays a gesture (the receiver is too far) leaves the torch with the giver, so its arm stays up through
    /// the walk after it; a torch really handed over goes with its arm to the receiver, and the giver's arm swings free.
    func testTheTorchArmFollowsWhereTheTorchIs() throws {
        let r = try reel("m2-gives")
        let giver = actor(r, "torch-gesture", "the-monster")
        var samples = 0
        for t in stride(from: 0.0, to: 5, by: 1.0 / 30) where walking(giver, t) != nil {
            samples += 1
            let p = person(HouseReel.state(giver, t).pose)
            XCTAssertLessThanOrEqual(abs((p.arm[.near] ?? 0) - 115), heldArmSway, "gesture t=\(t)")
        }
        XCTAssertGreaterThan(samples, 60)
        let m = actor(r, "torch-handed", "the-monster"), rz = actor(r, "torch-handed", "ritzberg")
        XCTAssertNotNil(rz.holdsAt.last?.holds, "the torch was handed over")
        var gave = 0, took = 0
        for t in stride(from: 0.0, to: 6, by: 1.0 / 30) {
            if walking(m, t) != nil {
                gave += 1
                let p = person(HouseReel.state(m, t).pose)
                XCTAssertEqual(p.arm[.near] ?? 0, -HouseRig.armSwing * (p.leg[.near] ?? 0), accuracy: 1e-9, "giver t=\(t)")
            }
            if walking(rz, t) != nil {
                took += 1
                let p = person(HouseReel.state(rz, t).pose)
                XCTAssertLessThanOrEqual(abs((p.arm[.near] ?? 0) - 100), heldArmSway, "receiver t=\(t)")
            }
        }
        XCTAssertGreaterThan(gave, 60); XCTAssertGreaterThan(took, 60)
    }
}
