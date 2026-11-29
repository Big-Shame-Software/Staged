import CoreGraphics
import Foundation

/// Stroke-by-stroke drawing (Phase 3 of the 1.0 features). A mark can be drawn part of the way, as if a pen were tracing
/// its outline, and its fill appears when the outline is complete. A mark with trim 1 draws exactly as it always has.
public enum StageTrim {
    /// The first `fraction` (0 to 1) of a path's length, in the order its subpaths were drawn. Curves are sampled.
    public static func prefix(_ path: CGPath, _ fraction: CGFloat) -> CGPath {
        let f = min(1, max(0, fraction))
        var polys: [[CGPoint]] = []
        var cur: [CGPoint] = []
        path.applyWithBlock { el in
            let e = el.pointee
            switch e.type {
            case .moveToPoint:
                if cur.count > 1 { polys.append(cur) }
                cur = [e.points[0]]
            case .addLineToPoint:
                cur.append(e.points[0])
            case .addQuadCurveToPoint:
                let p0 = cur.last ?? e.points[0]
                let c = e.points[0], p = e.points[1]
                for s in 1...12 {
                    let t = CGFloat(s) / 12, mt = 1 - t
                    cur.append(CGPoint(x: mt * mt * p0.x + 2 * mt * t * c.x + t * t * p.x,
                                       y: mt * mt * p0.y + 2 * mt * t * c.y + t * t * p.y))
                }
            case .addCurveToPoint:
                let p0 = cur.last ?? e.points[0]
                let c1 = e.points[0], c2 = e.points[1], p = e.points[2]
                for s in 1...12 {
                    let t = CGFloat(s) / 12, mt = 1 - t
                    let a = mt * mt * mt, b = 3 * mt * mt * t, c = 3 * mt * t * t, d = t * t * t
                    cur.append(CGPoint(x: a * p0.x + b * c1.x + c * c2.x + d * p.x,
                                       y: a * p0.y + b * c1.y + c * c2.y + d * p.y))
                }
            case .closeSubpath:
                if let first = cur.first { cur.append(first) }
                if cur.count > 1 { polys.append(cur) }
                cur = []
            @unknown default:
                break
            }
        }
        if cur.count > 1 { polys.append(cur) }
        var total: CGFloat = 0
        for poly in polys {
            for k in 1..<poly.count { total += hypot(poly[k].x - poly[k - 1].x, poly[k].y - poly[k - 1].y) }
        }
        var budget = total * f
        let out = CGMutablePath()
        for poly in polys {
            guard budget > 0, poly.count > 1 else { break }
            out.move(to: poly[0])
            for k in 1..<poly.count {
                let a = poly[k - 1], b = poly[k]
                let len = hypot(b.x - a.x, b.y - a.y)
                if len <= budget {
                    out.addLine(to: b)
                    budget -= len
                } else {
                    let u = len > 0 ? budget / len : 0
                    out.addLine(to: CGPoint(x: a.x + (b.x - a.x) * u, y: a.y + (b.y - a.y) * u))
                    budget = 0
                    break
                }
            }
        }
        return out
    }
}

/// The house, built from named parts (Phase 3). Each part is drawn from the shape alphabet at the plot anchor, in the
/// order the reel gives. The walls take the place's material: log, plank or stone.
public enum StageHouse {
    /// The parts a house has, in the order they stack (base first, chimney last).
    public static let parts = ["base", "walls", "roof", "door", "window", "chimney", "step", "fence"]
    /// The fraction of a build action spent walking to the plot before the first stroke.
    public static let travelShare = 0.25

    /// The marks of one part at the plot anchor `a`, drawn `t` of the way (0 not yet, 1 complete). A filled part is two
    /// marks: its fill (drawn only when complete) and its outline (traced by `t`).
    public static func marks(_ part: String, at a: CGPoint, material: Ink, trim t: CGFloat,
                             doorOpen: Bool = false, lit: Bool = false) -> [Mark] {
        let complete: CGFloat = t >= 1 ? 1 : 0
        var shape: CGPath
        var ink: Ink? = nil
        switch part {
        case "base":
            shape = rectP(a.x - 170, a.y - 22, 340, 22); ink = .grey
        case "walls":
            // traced from the bottom left, up the left side, across the top and down the right: the bottom edge sits on
            // the base, so it is drawn last and hidden
            shape = polyP([pt(a.x - 130, a.y - 22), pt(a.x - 130, a.y - 372), pt(a.x + 130, a.y - 372), pt(a.x + 130, a.y - 22)])
            ink = material
        case "roof":
            shape = polyP([pt(a.x - 150, a.y - 372), pt(a.x, a.y - 520), pt(a.x + 150, a.y - 372)]); ink = .red
        case "door":
            shape = rectP(a.x - 30, a.y - 204, 60, 182); ink = doorOpen ? .plum : .umber
        case "window":
            shape = rectP(a.x + 40, a.y - 180, 60, 60); ink = lit ? .lit : .sky
        case "chimney":
            shape = rectP(a.x + 70, a.y - 520, 36, 150); ink = .grey
        case "step":
            shape = rectP(a.x - 44, a.y, 88, 10); ink = .grey
        case "fence":
            // posts and a rail, lines only
            let p = CGMutablePath()
            for k in 0..<7 {
                let x = a.x - 300 + CGFloat(k) * 40
                p.move(to: pt(x, a.y)); p.addLine(to: pt(x, a.y - 90))
            }
            p.move(to: pt(a.x - 300, a.y - 70)); p.addLine(to: pt(a.x - 300 + 6 * 40, a.y - 70))
            var outline = M(p, fill: nil, stroke: .plum, layer: 5, sortY: a.y)
            outline.trim = t
            return [outline]
        default:
            return []
        }
        let sortY = a.y - 200
        var outline = M(shape, fill: nil, stroke: .plum, layer: 5, sortY: sortY)
        outline.trim = t
        guard let fill = ink else { return [outline] }
        var body = M(shape, fill: fill, stroke: nil, layer: 5, sortY: sortY)
        body.trim = complete
        return [body, outline]   // the fill is drawn first, so the outline sits on top of it
    }
}

extension StageHouse {
    /// The wall colour for a place's material: log, plank or stone.
    public static func wallInk(_ material: String) -> Ink {
        switch material {
        case "plank": return .wood
        case "stone": return .stone
        default: return .umber   // log, and any other word
        }
    }

    /// Where each part's work spot sits, as an offset from the plot anchor (the builder stands there to work on it).
    public static func spotX(_ part: String) -> CGFloat {
        switch part {
        case "walls": return -130
        case "fence": return -300
        case "window": return 73
        case "chimney": return 88
        case "roof": return 100
        default: return 0          // base, step, door
        }
    }

    /// The builder's walking speed between work spots, in stage units a second.
    public static let walkSpeed: Double = 200

    /// One part's time in a build action (seconds from the action's start): the walk to its spot, then the draw. The first
    /// part draws straight after the walk to the plot; each later part walks from the last spot for up to a quarter of
    /// its share (less if the spots are close), then draws for the rest. A part's draw keeps its own pace.
    public static func schedule(_ parts: [String], seconds dur: Double) -> [(walkStart: Double, walkEnd: Double, drawStart: Double, drawEnd: Double)] {
        let n = Double(parts.count)
        let travel = dur * travelShare
        let share = dur * (1 - travelShare) / n
        var out: [(walkStart: Double, walkEnd: Double, drawStart: Double, drawEnd: Double)] = []
        for k in parts.indices {
            let s0 = travel + Double(k) * share
            if k == 0 {
                out.append((s0, s0, s0, s0 + share))
            } else {
                let dist = Double(abs(spotX(parts[k]) - spotX(parts[k - 1])))
                let walk = min(0.25 * share, dist / walkSpeed)
                out.append((s0, s0 + walk, s0 + walk, s0 + share))
            }
        }
        return out
    }

    /// The builder's place (offset from the plot) at action time t, whether it is walking, and which way it faces.
    /// Before the walk to the plot ends this is not used; the figure drawing handles the travel.
    public static func builder(_ parts: [String], seconds dur: Double, t: Double) -> (x: CGFloat, walking: Bool, facing: CGFloat) {
        let sch = schedule(parts, seconds: dur)
        for k in parts.indices {
            let s = sch[k]
            let cur = spotX(parts[k])
            let prev = k == 0 ? cur : spotX(parts[k - 1])
            let heading: CGFloat = cur - prev < 0 ? -1 : 1
            if s.walkEnd > s.walkStart && t >= s.walkStart && t < s.walkEnd {
                let f = CGFloat((t - s.walkStart) / (s.walkEnd - s.walkStart))
                return (prev + (cur - prev) * f, true, heading)
            }
            if t < s.drawEnd { return (cur, false, k == 0 ? 1 : heading) }
        }
        return (spotX(parts[parts.count - 1]), false, 1)
    }

    /// The spot of the last part: where the builder stands when the action ends.
    public static func endOffset(_ parts: [String]) -> CGFloat {
        spotX(parts.last ?? "base")
    }

    /// The parts a scene's own build actions put up (and any "built" parts it starts with).
    public static func builtBy(_ scene: StageScene) -> Set<String> {
        var out = Set(scene.builtStart)
        for a in scene.actions where StageKit.verbMeaning[a.verb] == "build" || a.verb == "build" {
            if a.what == "house" { out.formUnion(a.parts) }
        }
        return out
    }

    /// How far each part is drawn at scene time t (0 not yet, 1 standing). A part built earlier, or the scene's
    /// "built" parts, stands at 1. Each build action's parts draw on their own schedule (see schedule).
    public static func trims(_ scene: StageScene, t: Double, builtBefore: Set<String>) -> [String: CGFloat] {
        var out: [String: CGFloat] = [:]
        for p in builtBefore.union(scene.builtStart) { out[p] = 1 }
        var clock: [String: Double] = [:]
        for a in scene.actions {
            let start = clock[a.actor] ?? 0
            let dur = max(0.01, a.seconds)
            clock[a.actor] = start + dur
            guard a.what == "house", !a.parts.isEmpty, StageKit.verbMeaning[a.verb] == "build" || a.verb == "build" else { continue }
            let local = t - start
            let steps = schedule(a.parts, seconds: dur)
            for (k, part) in a.parts.enumerated() {
                let s = steps[k]
                let u = CGFloat(min(1, max(0, (local - s.drawStart) / (s.drawEnd - s.drawStart))))
                out[part] = max(out[part] ?? 0, u)
            }
        }
        return out
    }
}
