import CoreGraphics
import Foundation

/// The reel-level sky block (staging/1.2, Phase 2 of the 1.0 features): one object, a moon, drawn behind every outdoor
/// scene it covers and moving along a short arc across the whole reel. Its place on the arc comes from the reel clock,
/// so it keeps moving across scene cuts. A reel without a sky block draws exactly as before.
public struct StageSky: Equatable {
    public let object: String   // "moon"
    public let shape: String    // full, half, crescent
    public let from: String     // a spot: low-left, low-right, high-left, high-right
    public let to: String
    public let over: [String]?  // nil: every scene in the reel ("reel"); else the ids of the scenes it is drawn in
}

public enum StageSkyBlock {
    /// The reel format a reel names when it has a sky block.
    public static let format = "staging/1"
    /// The older names of the same format: reels written with them keep reading.
    public static let aliases = ["staging/1.1", "staging/1.2"]
    /// Whether a reel's format name is this format or one of its aliases.
    public static func accepts(_ name: String?) -> Bool {
        guard let n = name else { return false }
        return n == format || aliases.contains(n)
    }
    public static let objects = ["moon"]
    public static let shapes = ["full", "half", "crescent"]
    public static let spots = ["low-left", "low-right", "high-left", "high-right"]
    /// The radius of the moon, in stage units.
    static let radius: CGFloat = 120

    /// The point of a spot in the picture (stage units). The spots sit in the sky above the peaks (their tops are at 860 to
    /// 980); hills and the slope are drawn in front of the moon, so a moon behind them is hidden, as it would be in a picture.
    public static func spot(_ name: String) -> CGPoint? {
        switch name {
        case "low-left": return pt(360, 700)
        case "low-right": return pt(1800, 700)
        case "high-left": return pt(360, 320)
        case "high-right": return pt(1800, 320)
        default: return nil
        }
    }

    /// Where the object is on its arc at reel time `clock`, out of `reelTotal` seconds (clamped to the reel).
    public static func position(_ s: StageSky, clock: Double, reelTotal: Double) -> CGPoint? {
        guard let a = spot(s.from), let b = spot(s.to) else { return nil }
        let f = reelTotal > 0 ? CGFloat(min(1, max(0, clock / reelTotal))) : 0
        return pt(a.x + (b.x - a.x) * f, a.y + (b.y - a.y) * f)
    }

    /// One word of a sky block, read against its known words: the word itself, a near word (a typo, logged as a fallback),
    /// or nil (a problem: the object is not drawn).
    static func word(_ value: String, in known: [String]) -> (word: String, typo: Bool)? {
        if known.contains(value) { return (value, false) }
        if let near = StageKit.typoNearest(value, in: known) { return (near, true) }
        return nil
    }

    /// Reads the sky block of a reel. Returns the objects, the problems and the fallbacks. A near word (a typo) is read as
    /// its nearest known word and logged as a fallback; a word with no near match is a problem and that object is not
    /// drawn (a shape with no match is drawn full). A block that is not a list, or a reel that is not in staging/1.2, is
    /// ignored and is a problem. The reel still plays either way.
    public static func parse(_ top: [String: Any]) -> (skies: [StageSky], problems: [String], fallbacks: [String]) {
        guard let raw = top["sky"] else { return ([], [], []) }
        guard accepts(top["format"] as? String) else {
            return ([], ["the sky block needs format \(format) (or \(aliases.joined(separator: ", "))); it is not drawn"], [])
        }
        guard let list = raw as? [[String: Any]] else { return ([], ["sky must be a list of objects; it is not drawn"], []) }
        var out: [StageSky] = []
        var problems: [String] = []
        var fallbacks: [String] = []
        for d in list {
            let rawObject = d["object"] as? String ?? "moon"
            guard let object = word(rawObject, in: objects) else {
                problems.append("sky object \"\(rawObject)\" is not one of \(objects.joined(separator: ", ")); it is not drawn")
                continue
            }
            if object.typo { fallbacks.append("fallback: sky object \"\(rawObject)\" read as \(object.word)") }

            let rawShape = d["shape"] as? String ?? "full"
            var shape = "full"
            if let s = word(rawShape, in: shapes) {
                shape = s.word
                if s.typo { fallbacks.append("fallback: sky shape \"\(rawShape)\" read as \(s.word)") }
            } else {
                problems.append("sky shape \"\(rawShape)\" is not one of \(shapes.joined(separator: ", ")); the moon is drawn full")
            }

            let rawFrom = d["from"] as? String ?? "low-left"
            let rawTo = d["to"] as? String ?? "low-right"
            guard let from = word(rawFrom, in: spots), let to = word(rawTo, in: spots) else {
                problems.append("sky spot \"\(rawFrom)\" or \"\(rawTo)\" is not one of \(spots.joined(separator: ", ")); the \(object.word) is not drawn")
                continue
            }
            if from.typo { fallbacks.append("fallback: sky spot \"\(rawFrom)\" read as \(from.word)") }
            if to.typo { fallbacks.append("fallback: sky spot \"\(rawTo)\" read as \(to.word)") }

            var over: [String]? = nil
            if let ids = d["over"] as? [String] { over = ids }
            out.append(StageSky(object: object.word, shape: shape, from: from.word, to: to.word, over: over))
        }
        return (out, problems, fallbacks)
    }

    /// The marks of a moon at `c`. A crescent is a disc with a disc of the sky's colour laid over part of it.
    public static func marks(_ s: StageSky, at c: CGPoint, ink: Ink, sky: Ink) -> [Mark] {
        let r = radius
        switch s.shape {
        case "half":
            let p = CGMutablePath()
            p.move(to: pt(c.x, c.y - r))
            p.addArc(center: c, radius: r, startAngle: -.pi / 2, endAngle: .pi / 2, clockwise: false)
            p.closeSubpath()
            return [M(p, fill: ink, stroke: nil, layer: 0, sortY: -9e5)]
        case "crescent":
            return [M(ovalP(c.x, c.y, r, r), fill: ink, stroke: nil, layer: 0, sortY: -9e5),
                    M(ovalP(c.x + r * 0.38, c.y - r * 0.12, r * 0.9, r * 0.9), fill: sky, stroke: nil, layer: 0, sortY: -9e5 + 1)]
        default:
            return [M(ovalP(c.x, c.y, r, r), fill: ink, stroke: nil, layer: 0, sortY: -9e5)]
        }
    }

    /// The night band: a darker band of sky along the horizon, drawn after the sky and before the hills. Night only.
    public static func nightBand(_ p: PlaceSpec) -> [Mark] {
        guard p.time == "night" else { return [] }
        return [M(rectP(-200, StageKit.horizon - 320, 2600, 320), fill: .nightHorizon, stroke: nil, layer: 0, sortY: -999_990)]
    }
}

extension StageKit {
    /// The sky's colour for a place: the night indigo at night, the host dusk peach at dusk, the day sky otherwise.
    public static func skyInk(_ p: PlaceSpec) -> Ink {
        switch p.time {
        case "night": return .nightSky
        case "dusk": return .peach
        default: return .sky
        }
    }
}
