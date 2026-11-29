import CoreGraphics
import Foundation

/// Animal actors and background extras (Phase 4 of the 1.0 features): a dog (one look), a flock of birds, and smoke from
/// a built chimney. Every one is a function of the scene time and the reel clock, so scrubbing agrees with playing.

/// A background extra a scene asks for: "birds" (a flock on a schedule) or "smoke" (from the house chimney).
public struct StageExtra: Equatable {
    public let kind: String      // birds, smoke
    public let count: Int        // birds: birds in each flock
    public let every: Double     // birds: seconds between flocks, on the reel clock
    public let from: String      // smoke: the source (only "chimney" for now)
}

public enum StageDog {
    /// A dog at its anchor (its feet). Poses: stand, walk, sit; the wave pose (the verb wag) swings its tail.
    public static func marks(pose: Pose, anchor: CGPoint, facing: CGFloat, scale: CGFloat, t: Double) -> [Mark] {
        let k = scale * 0.6
        let sitting = pose == .sit
        let walking = pose == .walk
        let wagging = pose == .wave
        let bob: CGFloat = walking ? 1.5 * CGFloat(sin(t * 6)) : 0
        func T(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: anchor.x + facing * x * k, y: anchor.y + (y + bob) * k)
        }
        let stride: CGFloat = walking ? 6 * CGFloat(sin(t * 6)) : 0
        let sortY = anchor.y - 1
        func fill(_ p: CGPath, _ ink: Ink) -> Mark { M(p, fill: ink, stroke: nil, layer: 6, sortY: sortY) }
        func line(_ a: CGPoint, _ b: CGPoint) -> Mark {
            let p = CGMutablePath(); p.move(to: a); p.addLine(to: b)
            return M(p, fill: nil, stroke: .plum, layer: 6, sortY: sortY, line: 1.4)
        }
        var out: [Mark] = []
        // the tail: a line from the rump, swept by the wave pose
        let sweep: CGFloat = wagging ? 10 * CGFloat(sin(t * 9)) : 0
        out.append(line(T(-34, sitting ? -30 : -46), T(-50, (sitting ? -18 : -58) + sweep)))
        // the body: a long low box; a sitting dog's body sits lower, with a haunch
        let body = sitting ? [T(-34, -40), T(30, -40), T(30, -22), T(-34, -22)] : [T(-34, -52), T(30, -52), T(30, -24), T(-34, -24)]
        out.append(fill(polyP(body), .ochre))
        out.append(M(polyP(body), fill: nil, stroke: .plum, layer: 6, sortY: sortY))
        if sitting {
            let c = T(-22, -30)
            out.append(fill(ovalP(c.x, c.y, 16 * k, 14 * k), .ochre))
            out.append(M(ovalP(c.x, c.y, 16 * k, 14 * k), fill: nil, stroke: .plum, layer: 6, sortY: sortY))
            out.append(line(T(22, -22), T(22, 0)))
            out.append(line(T(12, -22), T(12, 0)))
        } else {
            // two pairs of legs; the walk swings each diagonal pair the other way
            out.append(line(T(22, -24), T(22 + stride, 0)))
            out.append(line(T(10, -24), T(10 - stride, 0)))
            out.append(line(T(-24, -24), T(-24 - stride, 0)))
            out.append(line(T(-36, -24), T(-36 + stride, 0)))
        }
        // the head, two ears and an eye
        let head = T(42, sitting ? -46 : -60)
        out.append(fill(ovalP(head.x, head.y, 12 * k, 11 * k), .ochre))
        out.append(M(ovalP(head.x, head.y, 12 * k, 11 * k), fill: nil, stroke: .plum, layer: 6, sortY: sortY))
        let ear = polyP([T(36, sitting ? -54 : -68), T(32, sitting ? -70 : -84), T(46, sitting ? -58 : -72)])
        out.append(fill(ear, .umber))
        out.append(M(ear, fill: nil, stroke: .plum, layer: 6, sortY: sortY))
        let eye = T(48, sitting ? -48 : -62)
        out.append(fill(ovalP(eye.x, eye.y, 1.6 * k, 1.6 * k), .plum))
        return out
    }
}

public enum StageBirds {
    /// The flock's birds, drawn at the reel clock. Each flock leaves every `every` seconds; each bird of a flock leaves
    /// 0.3 seconds after the one before it, and crosses the picture in 12 seconds, flapping as it goes.
    public static func marks(count: Int, every: Double, clock: Double, horizon: CGFloat) -> [Mark] {
        guard count > 0, every > 0, clock >= 0 else { return [] }
        let cross = 12.0, gap = 0.3
        var out: [Mark] = []
        let lowest = Int(floor(max(0, clock - cross - Double(count - 1) * gap) / every))
        let highest = Int(floor(clock / every))
        guard lowest <= highest else { return [] }
        for flock in lowest...highest {
            for j in 0..<count {
                let age = clock - (Double(flock) * every + Double(j) * gap)
                guard age >= 0, age <= cross else { continue }
                let x = CGFloat(-120 + age / cross * 2520)
                let y = horizon - 760 - CGFloat(j) * 34 + CGFloat(14 * sin(age * 3 + Double(j)))
                out += gull(CGPoint(x: x, y: y), flap: CGFloat(9 * sin(age * 10 + Double(j))))
            }
        }
        return out
    }

    /// A gull: two wings meeting at the body, the tips lifted or lowered by `flap`.
    public static func gull(_ c: CGPoint, flap: CGFloat) -> [Mark] {
        let p = CGMutablePath()
        p.move(to: pt(c.x - 14, c.y - flap))
        p.addQuadCurve(to: c, control: pt(c.x - 7, c.y - 8))
        p.addQuadCurve(to: pt(c.x + 14, c.y - flap), control: pt(c.x + 7, c.y - 8))
        return [M(p, fill: nil, stroke: .plum, layer: 6, sortY: 4000, line: 2)]
    }
}

public enum StageSmoke {
    /// Puffs rising from a chimney: one every 0.9 seconds on the reel clock, each living 7 seconds, drifting on a sine and
    /// growing as it rises. A puff is a paper disc with a plum outline (the picture is flat, so it cannot fade).
    public static func marks(source: CGPoint, clock: Double) -> [Mark] {
        guard clock >= 0 else { return [] }
        let every = 0.9, life = 7.0
        var out: [Mark] = []
        let lowest = Int(floor(max(0, clock - life) / every))
        let highest = Int(floor(clock / every))
        guard lowest <= highest else { return [] }
        for k in lowest...highest {
            let age = clock - Double(k) * every
            guard age >= 0, age <= life else { continue }
            let x = source.x + CGFloat(10 * sin(age * 1.3 + Double(k)))
            let y = source.y - CGFloat(age * 38)
            let r = CGFloat(6 + age * 2.2)
            out.append(M(ovalP(x, y, r, r), fill: .paper, stroke: .plum, layer: 6, sortY: 4000, line: 1.2))
        }
        return out
    }
}

extension StagePlay {
    public static let maxBirds = 50                 // birds in a flock, over all of a scene's birds entries
    public static let minBirdInterval = 1.0         // seconds between flocks

    /// Reads a scene's extras. An unknown kind is matched to a close one (a typo, logged as a fallback) or reported as a
    /// problem; a bad count or interval, or a smoke source other than the chimney, is a problem. Only good extras are kept.
    public static func parseExtras(_ raw: [[String: Any]], scene id: String) -> [StageExtra] {
        let kinds = ["birds", "smoke"]
        var out: [StageExtra] = []
        for e in raw {
            let written = e["kind"] as? String ?? ""
            var kind = written
            if !kinds.contains(written) {
                guard let near = StageKit.typoNearest(written, in: kinds) else {
                    stageCastProblems.append("scene \(id): extra \"\(written)\" is not one of \(kinds.joined(separator: ", ")); it is not drawn")
                    continue
                }
                kind = near
                stageFallbackLog.append("fallback: extra \"\(written)\" read as \(near) (scene \(id))")
            }
            if kind == "birds" {
                guard let count = e["count"] as? Int, count > 0 else {
                    stageCastProblems.append("scene \(id): birds need a count of 1 or more; the flock is not drawn")
                    continue
                }
                guard let every = e["every"] as? Double, every > 0 else {
                    stageCastProblems.append("scene \(id): birds need an every of more than 0 seconds; the flock is not drawn")
                    continue
                }
                // limits: every bird is drawn on every frame, so too many birds or a tiny interval would stall the app.
                // The most birds is for the whole scene, shared by all its birds entries.
                let room = maxBirds - out.reduce(0) { $0 + $1.count }
                if count > room { stageFallbackLog.append("fallback: birds count \(count) -> \(room); a scene draws at most \(maxBirds) birds a flock (scene \(id))") }
                guard room > 0 else { continue }
                if every < minBirdInterval { stageFallbackLog.append("fallback: birds every \(every) -> \(Int(minBirdInterval)), the shortest interval (scene \(id))") }
                out.append(StageExtra(kind: kind, count: min(count, room), every: max(every, minBirdInterval), from: ""))
            } else {
                let from = e["from"] as? String ?? ""
                guard from == "chimney" else {
                    stageCastProblems.append("scene \(id): smoke comes from \"chimney\", not \"\(from)\"; the smoke is not drawn")
                    continue
                }
                guard !out.contains(where: { $0.kind == "smoke" }) else {
                    stageFallbackLog.append("fallback: a second smoke is dropped; a scene has one (scene \(id))")
                    continue
                }
                out.append(StageExtra(kind: kind, count: 0, every: 0, from: from))
            }
        }
        return out
    }

    /// Smoke needs a chimney: a scene with smoke must come after (or be) a scene at the same place that builds one.
    static func checkExtras(_ scenes: [StageScene]) {
        for (i, sc) in scenes.enumerated() where sc.extras.contains(where: { $0.kind == "smoke" }) {
            let chimney = scenes[0...i].contains { $0.place.name == sc.place.name && StageHouse.builtBy($0).contains("chimney") }
            if !chimney {
                stageCastProblems.append("scene \(sc.id): smoke needs a chimney built at this place by this scene or before; the smoke is not drawn")
            }
        }
    }
}
