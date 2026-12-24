import CoreGraphics
import Foundation

/// A ride down a slope (SL1, D-0068): a vehicle (a sled) and the people on it moving along a slope's line, speeding
/// up as a sled does, then coming to rest or still going when the scene cuts away. It draws only the motion: no stop
/// against anything, no strike and no hurt.
public enum HouseCoast {
    /// The most points a slope's line may have, and the most coasts in one reel.
    public static let maxPoints = 16, maxCoasts = 200
    /// The share of a `rest` run's time spent speeding up; the rest slows to a stop.
    public static let restShare = 0.75
    /// World units: a sled starting farther than this from its slope's line, or a rider farther than `riderReach`
    /// from the sled when the run starts, gets a note.
    public static let offLine: CGFloat = 20, riderReach: CGFloat = 40
    /// World units of a sled's length each rider needs; fewer gets a note.
    public static let riderRoom: CGFloat = 45
    /// Degrees: a slope steeper than this anywhere gets a note.
    public static let steep: CGFloat = 35

    /// The word, read as written and never by typo.
    static func isCoast(_ verb: String) -> Bool { verb.lowercased().trimmingCharacters(in: .whitespaces) == "coast" }

    /// The share of the run's distance covered at fraction `u` of its time. `cut`: speeding up the whole way
    /// (distance ∝ time², a hill's steady pull). Otherwise speeding up for `restShare` of the time, then slowing to a
    /// stop at the end, the speed continuous where they meet.
    static func share(_ u: Double, cut: Bool) -> CGFloat {
        let u = min(1, max(0, u))
        if cut { return CGFloat(u * u) }
        let r = restShare
        if u <= r { return CGFloat(u * u / r) }
        let v: Double = 1 - u
        return CGFloat(1 - v * v / (1 - r))
    }

    /// A slope's line in world units, top first, with its arc lengths.
    struct Line: Equatable {
        let points: [CGPoint]
        let cum: [CGFloat]

        init?(_ points: [CGPoint]) {
            guard points.count >= 2 else { return nil }
            var c: [CGFloat] = [0]
            for i in 1..<points.count { c.append(c[i - 1] + hypot(points[i].x - points[i - 1].x, points[i].y - points[i - 1].y)) }
            guard c.last! > 0 else { return nil }
            self.points = points; cum = c
        }
        var length: CGFloat { cum.last! }
        var top: CGPoint { points.first! }
        var foot: CGPoint { points.last! }

        /// The point `s` along the line (clamped to its ends).
        func point(_ s: CGFloat) -> CGPoint {
            let s = min(length, max(0, s))
            var i = 1
            while i < cum.count - 1 && cum[i] < s { i += 1 }
            let a = points[i - 1], b = points[i], l = cum[i] - cum[i - 1]
            let k = l > 0 ? (s - cum[i - 1]) / l : 0
            return CGPoint(x: a.x + (b.x - a.x) * k, y: a.y + (b.y - a.y) * k)
        }

        /// The nearest point of the line to `p`: how far along, and how far off.
        func nearest(_ p: CGPoint) -> (s: CGFloat, off: CGFloat) {
            var best = (s: CGFloat(0), off: CGFloat.infinity)
            for i in 1..<points.count {
                let a = points[i - 1], b = points[i]
                let dx = b.x - a.x, dy = b.y - a.y, l2 = dx * dx + dy * dy
                let k = l2 > 0 ? min(1, max(0, ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2)) : 0
                let q = CGPoint(x: a.x + dx * k, y: a.y + dy * k), d = hypot(p.x - q.x, p.y - q.y)
                if d < best.off { best = (cum[i - 1] + (cum[i] - cum[i - 1]) * k, d) }
            }
            return best
        }

        /// How far along the line it first reaches x, at or after `from`; nil when it never does.
        func along(x: CGFloat, from: CGFloat) -> CGFloat? {
            for i in 1..<points.count where cum[i] >= from {
                let a = points[i - 1], b = points[i]
                let lo = min(a.x, b.x), hi = max(a.x, b.x)
                guard x >= lo - 1e-9, x <= hi + 1e-9 else { continue }
                let k = b.x != a.x ? (x - a.x) / (b.x - a.x) : 0
                let s = cum[i - 1] + (cum[i] - cum[i - 1]) * k
                if s >= from - 1e-9 { return s }
            }
            return nil
        }

        /// Whether every step of the line goes down (or level) and keeps one way across, as a hill does.
        var descends: Bool {
            let dir = foot.x >= top.x ? CGFloat(1) : -1
            return (1..<points.count).allSatisfy { i in
                points[i].y >= points[i - 1].y - 1e-9 && (points[i].x - points[i - 1].x) * dir >= -1e-9
            }
        }

        /// The steepest part of the line, in degrees from level.
        var steepest: CGFloat {
            (1..<points.count).map { i in
                let dx = abs(points[i].x - points[i - 1].x), dy = abs(points[i].y - points[i - 1].y)
                return atan2(dy, dx) * 180 / .pi
            }.max() ?? 0
        }
    }

    /// Where a rider sits on the sled: `d` world units from the sled's middle toward its front, and the rider's own
    /// placement from that point (the left edge from the hip, and the ground line below the sled's ground).
    struct Seat: Equatable {
        var d: CGFloat
        var hipOffset: CGFloat
        var lift: CGFloat
    }

    /// One run down a slope, on the scene's clock, as the sled and each rider play it.
    struct Run: Equatable {
        var line: Line
        var s0: CGFloat, s1: CGFloat
        var t0: Double, t1: Double
        var cut: Bool
        /// The sled's drawn width, world units, and whether it travels right.
        var width: CGFloat
        var right: Bool
        /// The layer the sled is drawn at through the run and after it (riders a quarter above, so they sit on it).
        var layer: CGFloat = 0
        /// The rider's seat; nil for the sled itself.
        var seat: Seat? = nil
        /// The riders (actor indexes) and their seats, on the sled's own run.
        var riders: [Int] = []
        var seats: [Seat] = []

        /// The sled's middle on the line (where its runners touch) at scene time t, and its slant in degrees
        /// (positive: turned clockwise on the screen, its right side down): the line's slant across the sled's
        /// length there. Held at the end after t1.
        func at(_ t: Double) -> (anchor: CGPoint, angle: CGFloat) {
            let u = t1 > t0 ? (t - t0) / (t1 - t0) : 1
            let s = s0 + (s1 - s0) * HouseCoast.share(u, cut: cut)
            let h = width / 2
            let a = line.point(s - h), b = line.point(s + h)
            let (l, r) = a.x <= b.x ? (a, b) : (b, a)
            let angle = r.x - l.x > 1e-9 || abs(r.y - l.y) > 1e-9 ? atan2(r.y - l.y, r.x - l.x) * 180 / .pi : 0
            return (line.point(s), angle)
        }

        /// Where the item stands at t (its left edge and ground line, before the slant): the sled's, or a rider's.
        func pos(_ t: Double) -> CGPoint {
            let c = at(t).anchor
            if let st = seat { return CGPoint(x: c.x + (right ? st.d : -st.d) - st.hipOffset, y: c.y + st.lift) }
            return CGPoint(x: c.x - width / 2, y: c.y)
        }
    }

    /// A slope's line from its piece: the drawing's `slope` points placed as the scene places the piece (its left
    /// edge at x, its ground line at y, scaled, flipped across its own span).
    static func line(of pc: HouseReel.PieceInfo) -> Line? {
        guard let pts = pc.recipe.slope else { return nil }
        let sp = HouseRig.span(pc.recipe, variants: pc.variant.map { [$0] } ?? [], skip: pc.skip)
        return Line(pts.map { p in
            CGPoint(x: pc.x + ((pc.flip ? sp.left + sp.right - p.x : p.x) - sp.left) * pc.scale, y: pc.y + (p.y - pc.recipe.ground) * pc.scale)
        })
    }

    /// The height of a seated thigh's underside above the ground line, in drawing units: the hips (the legs'
    /// pivots), lowered by the sit pose's drop, plus half the leg's width. Nil for a drawing with no legs.
    static func thighHeight(_ r: HouseRecipe, variants: Set<String>) -> CGFloat? {
        let s = HouseRig.shown(r, variants: variants).map(\.add)
        guard let hip = HouseRig.hip(s) else { return nil }
        let legW = s.filter { $0.part == "leg-near" || $0.part == "leg-far" }.map { min($0.w, $0.h) }.max() ?? 0
        let drop = (try? HousePose(named: "sit"))?.drop ?? 0
        return r.ground - (hip.y + drop + legW / 2)
    }

    /// The top of a drawing above its ground line, in drawing units (what a rider sits on).
    static func topHeight(_ r: HouseRecipe, variants: Set<String>) -> CGFloat {
        let s = HouseRig.shown(r, variants: variants).map(\.add)
        return r.ground - (s.map(\.y).min() ?? r.ground)
    }

    /// The seats for `n` riders along a sled `width` world units long: spaced evenly, front first, the front rider's
    /// hip a quarter of a space back from the front so the legs stay on the sled.
    static func seatOffsets(_ n: Int, width: CGFloat) -> [CGFloat] {
        guard n > 0 else { return [] }
        let space = width / (CGFloat(n) + 0.5)
        return (0..<n).map { k in width / 2 - (CGFloat(k) + 0.75) * space }
    }
}
