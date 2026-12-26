import CoreGraphics
import Foundation

/// Going into the water (SW1): a vehicle `sink`s (a ship going down bow first, a submarine going down level) and a
/// person `swim`s (in the water to the shoulders, in from the edge, a jump or a wade, or on the spot). The water is
/// the scene's `env.water` band, or a `surface` y the action writes. What is below the surface is not drawn: the
/// reel's items carry a private `_surface` and HouseScene clips their marks to the half-plane above it and draws one
/// wave line across them. It draws only the motion: no drowning, no hurt, nobody inside a ship that goes down.
public enum HouseWater {
    /// The most sinks and the most swims in one reel.
    public static let maxSinks = 200, maxSwims = 200
    /// World units: how far outside the water band an actor's ground line may be and still count as in the water.
    public static let slack: CGFloat = 10
    /// Degrees a plunge tips bow-down, over the first `tiltShare` of its time (smoothstep), then holds; and the most a
    /// dive tips (sin of its time). A plunge drifts ahead by `drift` of the drawing's length when it has no `to`.
    public static let plungeTilt: CGFloat = 25, tiltShare = 0.6, diveTilt: CGFloat = 4, drift: CGFloat = 0.1
    /// World units a vessel stays under the surface past its own height when it goes under with no `depth`.
    public static let goneMargin: CGFloat = 10
    /// Seconds: a plunge shorter than this gets a note.
    public static let shortPlunge = 4.0

    /// A swimmer's figure is set so the surface crosses `shoulderBelow` drawing units (times its scale) below the
    /// shoulders; the bob is `bobHeight` world units every `bobSeconds`; one stroke of the crawl takes `crawlSeconds`,
    /// one sweep of the arms on the spot `sweepSeconds`.
    public static let shoulderBelow: CGFloat = 6, bobHeight: CGFloat = 3, bobSeconds = 1.2
    public static let crawlSeconds = 1.6, sweepSeconds = 2.4
    /// A jump: seconds of the arc, how far it lands ahead (world units) and how high it peaks over where they stand;
    /// then seconds down to the chin, and up to swim height. The splash widens over `splashSeconds`.
    public static let jumpSeconds = 0.8, jumpReach: CGFloat = 30, jumpPeak: CGFloat = 40
    public static let chinSeconds = 0.3, upSeconds = 0.3, splashSeconds = 0.6
    /// A wade: seconds walking down into the water; the start may be this far (world units) off the surface.
    public static let wadeSeconds = 1.2, wadeReach: CGFloat = 10
    /// Seconds a swimmer takes to rise out before the next move.
    public static let riseSeconds = 0.8
    /// World units: a jump from higher than this above the surface, a swimmer put in (`start: in`) higher than
    /// `dropNote`, and a walk out to a target farther than `walkOut` from the surface get a note.
    public static let jumpNote: CGFloat = 300, dropNote: CGFloat = 40, walkOut: CGFloat = 200
    /// The wave line's width (the band's own wave arcs), its mix toward white, and its length of one wave.
    static let waveWidth: CGFloat = 2.5, waveMix = 0.45, waveLength: CGFloat = 24, waveRise: CGFloat = 8

    /// The words, read as written and never by typo.
    static func word(_ verb: String) -> String { verb.lowercased().trimmingCharacters(in: .whitespaces) }
    static func isSink(_ verb: String) -> Bool { word(verb) == "sink" }
    static func isSwim(_ verb: String) -> Bool { ["swim", "bathe", "tread-water"].contains(word(verb)) }

    // MARK: a ship going under

    /// One `sink` on the scene's clock: the drawing's left edge and ground line go from `from` to `to` (a plunge
    /// settling as time squared, a dive eased in and out), the whole turned bow-down about a point on the surface.
    struct Sink: Equatable {
        var surface: CGFloat
        var t0: Double, t1: Double
        var from: CGPoint, to: CGPoint
        var plunge: Bool
        /// The drawing's length and height, world units, and whether its bow (the front it faces) is on the right.
        var width: CGFloat, height: CGFloat
        var bowRight: Bool
        /// Out of sight once it has ended (it is hidden after `t1`).
        var gone: Bool

        func u(_ t: Double) -> Double { t1 > t0 ? min(1, max(0, (t - t0) / (t1 - t0))) : 1 }

        /// The share of the way covered at fraction `u` of the time.
        func share(_ u: Double) -> CGFloat { plunge ? CGFloat(u * u) : HouseReel.flyEase(u) }

        /// The tilt in degrees at fraction `u` (positive: turned clockwise on the screen, its right side down).
        func angle(_ u: Double) -> CGFloat {
            let a: CGFloat = plunge ? HouseWater.plungeTilt * HouseReel.smoothstep(u / HouseWater.tiltShare)
                                    : HouseWater.diveTilt * CGFloat(sin(Double.pi * u))
            return bowRight ? a : -a
        }

        /// Where the drawing is at t (held at its end after `t1`), how it is tipped, and the point on the surface it
        /// turns about (a plunge: a third of the length from the bow; a dive: the middle).
        func at(_ t: Double) -> (pos: CGPoint, angle: CGFloat, pivot: CGPoint) {
            let u = self.u(t), k = share(u)
            let p = CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)
            let along: CGFloat = plunge ? (bowRight ? 2 * width / 3 : width / 3) : width / 2
            return (p, angle(u), CGPoint(x: p.x + along, y: surface))
        }

        /// The tilt at the end and the shallowest depth that leaves nothing of the drawing above the surface then.
        var finalAngle: CGFloat { angle(1) }
        static func clearDepth(width: CGFloat, height: CGFloat, bowRight: Bool, plunge: Bool) -> CGFloat {
            let th = Double(plunge ? (bowRight ? plungeTilt : -plungeTilt) : 0) * Double.pi / 180
            let along = plunge ? (bowRight ? 2 * width / 3 : width / 3) : width / 2
            // the drawing's top corners, left and right of the pivot: below the surface once
            // dx sin(th) + (depth - height) cos(th) >= 0
            return [-along, width - along].map { dx in height - dx * CGFloat(tan(th)) }.max() ?? height
        }
    }

    // MARK: a person in the water

    /// What a swimmer's drawing gives: the shoulders' and the chin's height and the ground line, in drawing units.
    struct Body: Equatable {
        var shoulder: CGFloat, chin: CGFloat, ground: CGFloat
        /// The ground line (world y) that sets the surface `shoulderBelow` units under the shoulders.
        func swimY(surface: CGFloat, scale: CGFloat) -> CGFloat { surface + (ground - shoulder - shoulderBelow) * scale }
        /// The ground line that puts the surface at the chin.
        func chinY(surface: CGFloat, scale: CGFloat) -> CGFloat { surface + (ground - chin) * scale }
    }

    /// The shoulders (the near arm's pivot) and the chin (the foot of the head's box) of a person's drawing; nil when
    /// it has no arm to swim with.
    static func body(_ r: HouseRecipe, variants: Set<String>) -> Body? {
        let s = HouseRig.shown(r, variants: variants).map(\.add)
        guard let arm = s.first(where: { $0.part == "arm-near" }) else { return nil }
        let chin = s.first(where: { $0.part == "head" }).map { $0.y + $0.h } ?? arm.pivot.y - 6
        return Body(shoulder: arm.pivot.y, chin: min(chin, arm.pivot.y), ground: r.ground)
    }

    /// The crawl's arms at `ph` strokes (one a stroke, the far arm half a stroke on): each arm comes up behind, over
    /// the head, forward and down into the water (the angle falls: 0 is hanging, 90 forward, 180 up), the elbow bent a
    /// little, leaning 10° into the travel.
    static func crawlPose(_ ph: Double) -> HousePose {
        var p = HousePose()
        let a = CGFloat(-360 * (ph - ph.rounded(.down)))
        p.arm = [.near: a, .far: a + 180]
        p.elbow = [.near: 20, .far: 20]
        p.lean = 10
        return p
    }

    /// The arms on the spot at `ph` sweeps: both swing slowly at the sides, the far arm against the near.
    static func sweepPose(_ ph: Double) -> HousePose {
        var p = HousePose()
        let s = CGFloat(sin(2 * Double.pi * ph))
        p.arm = [.near: 70 + 30 * s, .far: 70 - 30 * s]
        p.elbow = [.near: 30, .far: 30]
        return p
    }

    /// The arms up of a jump, still standing.
    static let armsUp: HousePose = {
        var p = HousePose()
        p.arm = [.near: 160, .far: 150]
        p.elbow = [.near: 10, .far: 10]
        return p
    }()

    /// One stretch of a swimmer on the scene's clock. `from` and `to` are the drawing's left edge and ground line (a
    /// swim keeps the height `from.y` and bobs on it). The arms ease from `poseFrom` to the stretch's own over the
    /// pose ease; the bob and the arms count their phase from `bobFrom` and `phaseFrom`.
    struct Swim: Equatable {
        enum Kind: Equatable {
            case arc        // a jump's leap, out and down to the surface
            case chin       // down until the surface is at the chin
            case up         // back up to swim height
            case crawl      // swimming along, the arms over in turn
            case sweep      // on the spot, the arms sweeping
            case rise       // out of the water to stand at the surface
        }
        var kind: Kind
        var t0: Double, t1: Double
        var from: CGPoint, to: CGPoint
        var surface: CGFloat
        var bobFrom = 0.0, phaseFrom = 0.0
        var poseFrom = HousePose()
        /// The entry's splash: where (the middle of the figure) and when the feet reached the surface.
        var splashX: CGFloat? = nil
        var splashT = 0.0

        func bob(_ t: Double) -> CGFloat { bobHeight * CGFloat(sin(2 * Double.pi * (t - bobFrom) / bobSeconds)) }

        /// Where the figure is at t (held at its end after `t1`), its pose, whether it is in the water (so clipped at
        /// the surface), and how far the entry's splash has spread (0 to 1) if it is showing.
        func at(_ t: Double) -> (pos: CGPoint, pose: HousePose, clip: Bool, splash: Double?) {
            let tt = min(max(t, t0), max(t0, t1))
            let u = t1 > t0 ? (tt - t0) / (t1 - t0) : 1
            let k = CGFloat(u)
            let x = from.x + (to.x - from.x) * k
            func eased(_ target: HousePose) -> HousePose { HousePose.blend(poseFrom, target, HouseReel.smoothstep((tt - t0) / HouseReel.poseEase)) }
            var splash: Double? = nil
            if splashX != nil, kind == .chin || kind == .up {
                let p = (tt - splashT) / splashSeconds
                if p > 0 && p <= 1 { splash = p }
            }
            switch kind {
            case .arc:
                // a parabola from where they stand to the surface, peaking `jumpPeak` over the start
                let d = to.y - from.y, h = max(jumpPeak, 20 - d)
                let b = (d + 2 * h) + 2 * (h * (h + d)).squareRoot(), a = d - b
                let y = from.y + a * k + b * k * k
                return (CGPoint(x: x, y: y), eased(armsUp), y >= surface - 1e-9, nil)
            case .chin, .up:
                return (CGPoint(x: x, y: from.y + (to.y - from.y) * HouseReel.smoothstep(u)), eased(armsUp), true, splash)
            case .crawl:
                let ph = (tt - phaseFrom) / crawlSeconds
                return (CGPoint(x: x, y: from.y + bob(tt)), eased(crawlPose(ph)), true, nil)
            case .sweep:
                let ph = (tt - phaseFrom) / sweepSeconds
                return (CGPoint(x: x, y: from.y + bob(tt)), eased(sweepPose(ph)), true, nil)
            case .rise:
                let e = HouseReel.smoothstep(u)
                return (CGPoint(x: x, y: from.y + (to.y - from.y) * e), HousePose.blend(poseFrom, HousePose(), e), true, nil)
            }
        }
    }

    // MARK: drawing what is above the surface

    /// An item's marks cut at the surface `s` (world y): each mark's clip becomes what it had, within the half-plane
    /// above `s` (clips are fill regions; a stroke stays a stroke), and, when the item reaches both sides of the
    /// surface, one wave line across it in `wave`, a gentle line from 6 units left of what shows to 6 units right.
    static func surfaced(_ marks: [HouseMark], surface s: CGFloat, wave: HouseRGB) -> [HouseMark] {
        // the half-plane above the surface, kept moderate: 10000 units either side of the item (on a 1000-unit grid) and as
        // many up; its size never changes, so the web page stores it once
        let big: CGFloat = 10_000
        var all = CGRect.null
        for m in marks { let b = m.path.boundingBoxOfPath; if !b.isNull { all = all.union(b) } }
        let cx = all.isNull ? 0 : ((all.midX / 1000).rounded()) * 1000      // on a coarse grid: it hardly ever moves
        let half = CGPath(rect: CGRect(x: cx - big, y: s - big, width: 2 * big, height: big), transform: nil)
        var minX = CGFloat.infinity, maxX = -CGFloat.infinity, above = false, below = false
        var out: [HouseMark] = []
        out.reserveCapacity(marks.count + 1)
        for m in marks {
            let b = m.path.boundingBoxOfPath
            if !b.isNull {
                if b.minY < s { above = true; minX = min(minX, b.minX); maxX = max(maxX, b.maxX) }
                if b.maxY > s { below = true }
            }
            var c = m
            if let cl = m.clip {
                if cl.boundingBoxOfPath.maxY <= s { c.clip = cl }
                else if b.isNull || b.minY >= s { c.clip = CGPath(rect: CGRect(x: cx - big, y: s - big, width: 1, height: 1), transform: nil) }   // wholly under: nothing shows
                else {
                    // a clip with nothing left of it is a speck far off, not an empty path (which clips nothing)
                    let cut = cl.intersection(half)
                    c.clip = cut.isEmpty ? CGPath(rect: CGRect(x: cx - big, y: s - big, width: 1, height: 1), transform: nil) : cut
                }
            } else { c.clip = half }
            out.append(c)
        }
        if above && below {
            // on a 4-unit grid, so a swimmer bobbing in place draws the same line again and the web page keeps one shape
            let x0 = ((minX - 6) / 4).rounded(.down) * 4, x1 = ((maxX + 6) / 4).rounded(.up) * 4
            out.append(waveLine(from: x0, to: x1, y: s, wave: wave))
        }
        return out
    }

    /// A gentle wave line along y from `x0` to `x1`: waves at most `waveLength` long, rising and falling 4 units.
    static func waveLine(from x0: CGFloat, to x1: CGFloat, y: CGFloat, wave: HouseRGB) -> HouseMark {
        let n = max(1, Int(((x1 - x0) / waveLength).rounded(.up))), step = (x1 - x0) / CGFloat(n)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: y))
        for i in 0..<n {
            let a = x0 + step * CGFloat(i)
            p.addQuadCurve(to: CGPoint(x: a + step, y: y), control: CGPoint(x: a + step / 2, y: y + (i % 2 == 0 ? -waveRise : waveRise)))
        }
        return HouseMark(path: p, paint: .worldStroke(wave, width: waveWidth), part: "world", source: nil)
    }

    /// The ring of an entry's splash, `p` (0 to 1) of the way spread: three short wave lines either side of `x`, at
    /// the surface, each farther out as it widens.
    static func splashMarks(x: CGFloat, progress p: Double, surface s: CGFloat, wave: HouseRGB) -> [HouseMark] {
        var out: [HouseMark] = []
        for k in 0..<3 {
            let reach = 6 + CGFloat(p) * (14 + 16 * CGFloat(k)), y = s + 3 * CGFloat(k)
            for side in [CGFloat(-1), 1] {
                let a = side < 0 ? x - reach - 12 : x + reach
                out.append(waveLine(from: a, to: a + 12, y: y, wave: wave))
            }
        }
        return out
    }
}
