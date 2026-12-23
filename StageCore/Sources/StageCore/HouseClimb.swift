import CoreGraphics
import Foundation

// Climbing a ladder in a house reel (M5, FORMAT-2 §14.1, D-0056): a port of HouseStyle's motion.py `ladder_rungs`,
// `fit` and `climb_frames` (D-0071), which are the reference. The rungs are a drawing's crossbars; the climber holds
// with both hands on one rung and both feet two rungs below, and each limb in turn (near foot, far foot, near hand,
// far hand) steps up one rung, eased, lifted clear of the rungs as it goes. The hips sit half a leg above the mean of
// the feet, a little off the ladder toward the climber's back, and the torso leans with the ladder. Hands and feet are
// fitted to their rungs by searching the rig's own joints (shoulder and elbow, hip and knee). Climbing down is the
// same moves run backwards.

public enum HouseClimb {
    /// A limb that holds a rung.
    public enum Limb: String, CaseIterable { case footNear = "foot-near", footFar = "foot-far", handNear = "hand-near", handFar = "hand-far"
        var side: HouseSide { self == .footNear || self == .handNear ? .near : .far }
        var isHand: Bool { self == .handNear || self == .handFar }
    }
    /// The order limbs step up in (motion.py), and the order they step down in: the same moves backwards.
    public static let upOrder: [Limb] = [.footNear, .footFar, .handNear, .handFar]
    public static let downOrder: [Limb] = upOrder.reversed()

    /// The climb's numbers, as the accepted clip has them (motion.json's `climb`): the hips this share of a leg above
    /// the feet along the ladder, and `back` world units off its line (at the climber's scale); a moving limb lifts
    /// `lift` units clear of the rungs mid-move; a sole stands `sole` units above its rung's middle. A held limb that
    /// ends farther than `missNote` units from its rung is noted.
    public static let hipShare: CGFloat = 0.5, back: CGFloat = 16, lift: CGFloat = 7, sole: CGFloat = 2, missNote: CGFloat = 3
    /// The lowest hold: hands on the third rung and feet on the first. Rungs are counted from the bottom, from 1.
    public static let firstHold = 3
    /// Seconds a move takes getting off a ladder when the climb that got there made no move of its own: the clip's pace.
    public static let defaultMoveSeconds = 0.5
    /// Moments of climbing the check looks at for a miss in one reel, twelve to a move (the clip's frames at 24 a
    /// second); past that the rest are not looked at, and a note says so.
    public static let maxMissSamples = 3000
    /// Climbs in one reel; the rest are left out and reported (each climb's limbs are fitted again on every frame drawn,
    /// and a reel may be hostile).
    public static let maxClimbs = 200

    // MARK: the rungs

    /// The rungs of a drawing placed in a scene (motion.py `ladder_rungs`): the middle of every crossbar (a piece wider
    /// than twice its height and than half the drawing's width), bottom first, in world units, for the drawing's left
    /// edge at `x`, its ground at `y`, its scale, its flip and its lean (as HouseScene places it).
    public static func rungs(_ r: HouseRecipe, variants: Set<String> = [], skip: Set<Int> = [], x: CGFloat, y: CGFloat,
                             scale: CGFloat = 1, flip: Bool = false, lean: CGFloat = 0) -> [CGPoint] {
        let adds = HouseRig.shown(r, variants: variants, skip: skip).map(\.add)
        guard let left = adds.map(\.x).min(), let right = adds.map({ $0.x + $0.w }).max() else { return [] }
        let rails = right - left
        let bars = adds.enumerated().filter { $0.element.w > $0.element.h * 2 && $0.element.w > 0.5 * rails }
            .sorted { a, b in
                let ya = a.element.y, yb = b.element.y
                return ya != yb ? ya > yb : a.offset < b.offset            // bottom first; a tie keeps the drawing's order
            }.map(\.element)
        let foot = CGPoint(x: (left + right) / 2, y: r.ground)
        return bars.map { a in
            var p = CGPoint(x: a.x + a.w / 2, y: a.y + a.h / 2)
            if flip { p.x = left + right - p.x }
            if lean != 0 { p = p.applying(HouseRig.turn(lean, about: foot)) }
            return CGPoint(x: x + (p.x - left) * scale, y: y + (p.y - r.ground) * scale)
        }
    }

    /// A ladder in the scene: its rungs, the way up it, the gap between rungs, and the side the climber stands on.
    public struct Ladder {
        public let rungs: [CGPoint]
        /// Up the ladder (a unit vector), the distance from one rung to the next, and toward the climber's back.
        public let up: CGVector, gap: CGFloat, back: CGVector
        /// The ladder's lean from upright, degrees (positive: its top to the right).
        public let lean: CGFloat
        /// Whether the climber faces left: a ladder whose top leans left is climbed from its right.
        public let facesLeft: Bool

        public init?(rungs: [CGPoint]) {
            guard rungs.count >= 2, let a = rungs.first, let b = rungs.last else { return nil }
            let lx = b.x - a.x, ly = b.y - a.y, span = hypot(lx, ly)
            guard span > 0, span.isFinite, ly < 0 else { return nil }          // the top rung is above the bottom one
            self.rungs = rungs
            up = CGVector(dx: lx / span, dy: ly / span)
            gap = span / CGFloat(rungs.count - 1)
            // the climber's back: across the ladder, on its upper side (for an upright ladder, the left, as motion.py)
            var n = CGVector(dx: up.dy, dy: -up.dx)
            if n.dy > 0 || (n.dy == 0 && n.dx > 0) { n = CGVector(dx: -n.dx, dy: -n.dy) }
            back = n
            facesLeft = n.dx > 0
            lean = atan2(lx, -ly) * 180 / .pi
        }

        /// The point on the ladder's line at rung position `r` (0 is the bottom rung; between rungs is in between).
        public func along(_ r: CGFloat) -> CGPoint {
            CGPoint(x: rungs[0].x + up.dx * gap * r, y: rungs[0].y + up.dy * gap * r)
        }
    }

    // MARK: the limbs

    /// A person's arms and legs, ready to say where a hand or an ankle goes for two joint angles (HouseRig's own
    /// joints, worked out once, so the fit can ask many times).
    public struct Limbs {
        struct Arm { let c: CGPoint, p: CGPoint, end: CGPoint }
        struct Leg { let p: CGPoint, knee: CGPoint, ankle: CGPoint }
        let arms: [HouseSide: Arm], legs: [HouseSide: Leg]
        let hip: CGPoint
        /// The drawing's left and right edges, its ground, and its hip's height above the ground (L), drawing units.
        public let left: CGFloat, right: CGFloat, ground: CGFloat, legLength: CGFloat

        public init?(_ r: HouseRecipe, variants: Set<String> = []) {
            let s = HouseRig.shown(r, variants: variants).map(\.add)
            guard let hip = HouseRig.hip(s), r.ground > hip.y else { return nil }
            var arms: [HouseSide: Arm] = [:], legs: [HouseSide: Leg] = [:]
            for side in HouseSide.allCases {
                guard let arm = s.first(where: { $0.part == "arm-\(side.rawValue)" }),
                      let leg = s.first(where: { $0.part == "leg-\(side.rawValue)" }) else { return nil }
                let c = CGPoint(x: arm.x + arm.w / 2, y: arm.y + arm.h / 2), p = arm.pivot
                let own = HouseRig.turn(arm.rotate, about: c)
                let ends = [CGPoint(x: c.x, y: arm.y + arm.h).applying(own), CGPoint(x: c.x, y: arm.y).applying(own)]
                func d2(_ e: CGPoint) -> CGFloat { (e.x - p.x) * (e.x - p.x) + (e.y - p.y) * (e.y - p.y) }
                arms[side] = Arm(c: c, p: p, end: d2(ends[1]) > d2(ends[0]) ? ends[1] : ends[0])
                legs[side] = Leg(p: leg.pivot, knee: CGPoint(x: leg.pivot.x, y: leg.y + leg.h / 2), ankle: CGPoint(x: leg.pivot.x, y: r.ground))
            }
            self.arms = arms; self.legs = legs; self.hip = hip
            let sp = HouseRig.span(r, variants: variants)
            left = sp.left; right = sp.right; ground = r.ground; legLength = r.ground - hip.y
        }

        /// The hand, posed as HouseRig poses it (the elbow at the arm's middle, then the shoulder, then the lean), in
        /// drawing units.
        func hand(_ side: HouseSide, arm: CGFloat, elbow: CGFloat, lean: CGFloat) -> CGPoint {
            let a = arms[side]!
            var e = a.end
            if elbow != 0 { e = e.applying(HouseRig.turn(-elbow, about: a.c)) }
            e = e.applying(HouseRig.turn(-arm, about: a.p))
            if lean != 0 { e = e.applying(HouseRig.turn(lean, about: hip)) }
            return e
        }

        /// The bottom of the leg (the ankle over the sole), posed as HouseRig poses it (the knee, then the hip).
        func ankle(_ side: HouseSide, leg: CGFloat, knee: CGFloat) -> CGPoint {
            let l = legs[side]!
            var e = l.ankle
            if knee != 0 { e = e.applying(HouseRig.turn(knee, about: l.knee)) }
            return e.applying(HouseRig.turn(-leg, about: l.p))
        }
    }

    /// motion.py `fit`: the two joint angles whose limb end comes nearest `target`: a 25 × 25 grid over the ranges,
    /// then three finer grids around the best, each spanning four steps of the one before. The distance left is the miss.
    static func fit(_ f: (CGFloat, CGFloat) -> CGPoint, _ target: CGPoint, _ ra: ClosedRange<CGFloat>, _ rb: ClosedRange<CGFloat>) -> (a: CGFloat, b: CGFloat, miss: CGFloat) {
        var a0 = ra.lowerBound, a1 = ra.upperBound, b0 = rb.lowerBound, b1 = rb.upperBound
        var best: (d: CGFloat, a: CGFloat, b: CGFloat)? = nil
        let n: CGFloat = 24
        for _ in 0..<4 {
            for i in 0...24 {
                let a = a0 + (a1 - a0) * CGFloat(i) / n
                for j in 0...24 {
                    let b = b0 + (b1 - b0) * CGFloat(j) / n
                    let p = f(a, b)
                    let d = (p.x - target.x) * (p.x - target.x) + (p.y - target.y) * (p.y - target.y)
                    if best == nil || d < best!.d { best = (d, a, b) }
                }
            }
            let da = (a1 - a0) / n * 2, db = (b1 - b0) / n * 2
            (a0, a1, b0, b1) = (best!.a - da, best!.a + da, best!.b - db, best!.b + db)
        }
        return (best!.a, best!.b, best!.d.squareRoot())
    }
    static let armRange: ClosedRange<CGFloat> = -40...200, elbowRange: ClosedRange<CGFloat> = -10...150
    static let legRange: ClosedRange<CGFloat> = -30...130, kneeRange: ClosedRange<CGFloat> = 0...150

    // MARK: a climb over time

    /// One move of a climb: a limb one rung up or down, getting onto the ladder from its foot, or off it there.
    public enum Move: Equatable { case limb(Limb, Int), mount, dismount }

    /// Where every limb holds, by rung position (0 is the bottom rung): hands on `hand`, feet two rungs below.
    public static func hold(hand: Int) -> [Limb: CGFloat] {
        [.handNear: CGFloat(hand), .handFar: CGFloat(hand), .footNear: CGFloat(hand - 2), .footFar: CGFloat(hand - 2)]
    }

    /// The moves from hands on rung position `from` to `to` (0 is the bottom): whole rounds of four limbs, up or down.
    public static func moves(from: Int, to: Int) -> [Move] {
        let up = to >= from
        return (0..<abs(to - from)).flatMap { _ in (up ? upOrder : downOrder).map { Move.limb($0, up ? 1 : -1) } }
    }

    /// A climber at one moment: where the drawing stands (its left edge and ground line), its pose, and the farthest
    /// a hand or foot ends from where it should be (the fit's miss, world units; motion.py prints the same), and which.
    public struct Frame {
        public var pos: CGPoint, pose: HousePose, miss: CGFloat
        public var missLimb: Limb? = nil
    }

    /// A climber on a ladder: the person's limbs and size, and the ladder.
    public struct Climber {
        public let limbs: Limbs, ladder: Ladder, scale: CGFloat
        /// The hip's x from the drawing's left and right edges, world units.
        let hipL: CGFloat, hipR: CGFloat
        public var flip: Bool { ladder.facesLeft }
        /// The torso's lean in the climber's own frame: forward, with the ladder.
        public var lean: CGFloat { ladder.facesLeft ? -ladder.lean : ladder.lean }

        public init(limbs: Limbs, ladder: Ladder, scale: CGFloat) {
            self.limbs = limbs; self.ladder = ladder; self.scale = scale
            hipL = (limbs.hip.x - limbs.left) * scale; hipR = (limbs.right - limbs.hip.x) * scale
        }

        /// The climber holding at `holds` (rung positions), with `mover` (if any) a fraction `u` of the way through its
        /// move, lifted clear of the rungs (motion.py `climb_frames`, one frame).
        public func frame(_ holds: [Limb: CGFloat], mover: Limb? = nil, u: CGFloat = 0) -> Frame {
            let s = scale, L = limbs.legLength
            let feet = ((holds[.footNear] ?? 0) + (holds[.footFar] ?? 0)) / 2
            let hipR0 = feet + HouseClimb.hipShare * L * s / ladder.gap
            var h = ladder.along(hipR0)
            h.x += ladder.back.dx * HouseClimb.back * s; h.y += ladder.back.dy * HouseClimb.back * s
            let pos = CGPoint(x: h.x - (flip ? hipR : hipL), y: h.y + L * s)
            var pose = HousePose()
            pose.lean = lean
            var worst: CGFloat = 0, worstLimb: Limb? = nil
            for limb in HouseClimb.upOrder {
                var t = ladder.along(holds[limb] ?? 0)
                if limb == mover && u > 0 && u < 1 {
                    let k = HouseClimb.lift * s * CGFloat(sin(Double.pi * Double(u)))
                    t.x += ladder.back.dx * k; t.y += ladder.back.dy * k
                }
                if !limb.isHand { t.y -= HouseClimb.sole * s }
                var d = CGPoint(x: (t.x - pos.x) / s + limbs.left, y: (t.y - pos.y) / s + limbs.ground)
                if flip { d.x = limbs.left + limbs.right - d.x }
                let side = limb.side
                if limb.isHand {
                    let r = HouseClimb.fit({ limbs.hand(side, arm: $0, elbow: $1, lean: pose.lean) }, d, HouseClimb.armRange, HouseClimb.elbowRange)
                    pose.arm[side] = r.a; pose.elbow[side] = r.b
                    if r.miss * s > worst { worst = r.miss * s; worstLimb = limb }
                } else {
                    let r = HouseClimb.fit({ limbs.ankle(side, leg: $0, knee: $1) }, d, HouseClimb.legRange, HouseClimb.kneeRange)
                    pose.leg[side] = r.a; pose.knee[side] = r.b
                    if r.miss * s > worst { worst = r.miss * s; worstLimb = limb }
                }
            }
            return Frame(pos: pos, pose: pose, miss: worst, missLimb: worstLimb)
        }

        /// Where the climber stands at the ladder's foot: the lowest hold's hip x, on the ladder's ground.
        public func foot(ground y: CGFloat) -> CGPoint {
            let f = frame(HouseClimb.hold(hand: HouseClimb.firstHold - 1))
            return CGPoint(x: f.pos.x, y: y)
        }
    }

    /// A climb's moves laid over a stretch of time: each move takes an equal share, eased in and out (cosine), as
    /// motion.py's. `stand` is where and how the climber stands at the ladder's foot, for a mount or a dismount.
    public final class Path {
        public let climber: Climber
        /// The hands' rung position before the first limb move, and the moves in order.
        public let hand0: Int
        public let moves: [Move]
        public let stand: (pos: CGPoint, pose: HousePose)

        public init(climber: Climber, hand0: Int, moves: [Move], stand: (pos: CGPoint, pose: HousePose)) {
            self.climber = climber; self.hand0 = hand0; self.moves = moves; self.stand = stand
        }

        /// The hands' rung position once every move is made.
        public var hand1: Int { hand0 + moves.reduce(0) { n, m in if case .limb(let l, let d) = m, l == .handNear { return n + d }; return n } }
        /// Whether the climb ends off the ladder, at its foot.
        public var endsOff: Bool { moves.last == .dismount }

        /// The holds before move `m` (only limb moves change them).
        func holds(before m: Int) -> [Limb: CGFloat] {
            var h = HouseClimb.hold(hand: hand0)
            for mv in moves.prefix(m) { if case .limb(let l, let d) = mv { h[l]! += CGFloat(d) } }
            return h
        }

        /// The climber a fraction `f` (0 to 1) of the way through the path.
        public func at(_ f: Double) -> Frame {
            guard !moves.isEmpty else { return climber.frame(holds(before: 0)) }
            let k = Double(moves.count), x = min(1, max(0, f.isFinite ? f : 0)) * k
            let m = min(moves.count - 1, Int(x.rounded(.down))), u = min(1, x - Double(m))
            let e = CGFloat(0.5 - 0.5 * cos(Double.pi * u))
            switch moves[m] {
            case .mount, .dismount:
                let on = climber.frame(holds(before: m))
                let (a, b): ((CGPoint, HousePose), (CGPoint, HousePose)) = moves[m] == .mount ? ((stand.pos, stand.pose), (on.pos, on.pose)) : ((on.pos, on.pose), (stand.pos, stand.pose))
                return Frame(pos: CGPoint(x: a.0.x + (b.0.x - a.0.x) * e, y: a.0.y + (b.0.y - a.0.y) * e), pose: HousePose.blend(a.1, b.1, e), miss: 0)
            case .limb(let l, let d):
                var h = holds(before: m)
                h[l]! += CGFloat(d) * e
                return climber.frame(h, mover: u > 0 && u < 1 ? l : nil, u: CGFloat(u))
            }
        }

        /// The climber once the path is done: on the ladder at its last hold, or standing at its foot.
        public var end: Frame {
            endsOff ? Frame(pos: stand.pos, pose: stand.pose, miss: 0) : climber.frame(holds(before: moves.count))
        }
    }
}
