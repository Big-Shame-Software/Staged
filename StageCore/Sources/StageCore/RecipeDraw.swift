import CoreGraphics
import Foundation

// Drawing a recipe (D-0024). A piece is a recipe placed on the stage: its base point, traits, flip, scale and seed.
// Shapes are written as [x, up]: the origin is the middle of the piece's base, x runs right, up counts up from the base.
// Each shape draws one mark (two for a traced shape), in the order written, so a recipe draws exactly what the same
// path helpers would.

/// A recipe placed on the stage.
public struct RecipePiece {
    public var recipe: String
    public var base: CGPoint
    public var traits: [String: String] = [:]
    public var flip = false
    public var scale: CGFloat = 1
    public var seed: UInt64 = 0
    /// nil draws every part complete. Otherwise only the parts named, each drawn that far (0 to 1), in recipe order.
    public var trims: [String: CGFloat]? = nil

    public init(recipe: String, base: CGPoint, traits: [String: String] = [:], flip: Bool = false, scale: CGFloat = 1,
                seed: UInt64 = 0, trims: [String: CGFloat]? = nil) {
        self.recipe = recipe; self.base = base; self.traits = traits; self.flip = flip; self.scale = scale
        self.seed = seed; self.trims = trims
    }
}

/// The scene's state a recipe may test with `when` and `unless`, and read with `$name`: the place's time, ground,
/// weather and material, whether its door is open, and the standing height `h` for heights written as `"0.45h"`.
public struct RecipeContext {
    public var values: [String: String]
    public var h: CGFloat
    public var t: Double
    public init(values: [String: String] = [:], h: CGFloat = 115.5, t: Double = 0) { self.values = values; self.h = h; self.t = t }

    /// The context of a place: time, ground, weather, material, and `wall` (the material's wall ink).
    public static func of(_ p: PlaceSpec, doorOpen: Bool = false, t: Double = 0) -> RecipeContext {
        let h = StageHooks.standingHeight("prospector") ?? 115.5
        return RecipeContext(values: ["time": p.time, "ground": p.ground, "weather": p.weather, "material": p.material,
                                      "open": doorOpen ? "yes" : "no", "wall": RecipeDraw.inkName(StageHouse.wallInk(p.material))],
                             h: h, t: t)
    }
}

/// What a piece drew, and what it gives the scene, in stage points.
public struct RecipeOutput {
    public var marks: [Mark] = []
    public var spots: [String: CGPoint] = [:]
    public var seats: [String: (at: CGPoint, face: String)] = [:]
    public var windows: [String: CGRect] = [:]
    public var doors: [String: CGPoint] = [:]
}

public enum RecipeDraw {
    /// The shape keys, in the order a shape is tested for them.
    public static let alphabet = ["rect", "oval", "dome", "poly", "lines", "line", "smooth", "arc", "wave", "ring", "mound",
                                  "asterisk", "use", "repeat"]
    public static let maxDepth = 6
    public static let maxShapes = 4000
    /// Every shape visited counts against this, drawn or not (a `use`, a `repeat`, a shape whose `when` fails), so no
    /// recipe can make a draw run long, however it nests.
    public static let maxWork = 20000

    /// A whole number read from a recipe, held between `low` and `high`.
    static func clampInt(_ v: CGFloat, _ low: Int, _ high: Int) -> Int {
        guard v.isFinite else { return low }
        return Int(min(CGFloat(high), max(CGFloat(low), v.rounded(.towardZero))))
    }

    /// Every ink a recipe may name. The house palette and the host's tints, by their engine names.
    public static let inks: [(String, Ink)] = [
        ("paper", .paper), ("plum", .plum), ("red", .red), ("blue", .blue), ("green", .green), ("ochre", .ochre),
        ("grey", .grey), ("purple", .purple), ("meadow", .meadow), ("earth", .earth), ("sky", .sky), ("stone", .stone),
        ("wood", .wood), ("tuft", .tuft), ("sand", .sand), ("umber", .umber), ("peach", .peach), ("peach-deep", .peachDeep),
        ("skin1", .skin1), ("skin2", .skin2), ("skin3", .skin3), ("skin4", .skin4), ("skin5", .skin5),
        ("night-sky", .nightSky), ("night-horizon", .nightHorizon), ("night-grass", .nightGrass), ("lit", .lit),
    ]
    public static func ink(_ name: String) -> Ink? { inks.first { $0.0 == name }?.1 }
    public static func inkName(_ i: Ink) -> String { inks.first { $0.1 == i }?.0 ?? "plum" }

    static func num(_ any: Any?, _ ctx: RecipeContext) -> CGFloat { RecipeNumber.read(any)?.value(h: ctx.h) ?? 0 }

    /// Draws a piece. Unknown recipes draw nothing (the miss is in recipeProblems).
    public static func draw(_ piece: RecipePiece, _ ctx: RecipeContext) -> RecipeOutput {
        var out = RecipeOutput()
        guard let r = RecipeBook.recipe(piece.recipe) else { return out }
        var budget = maxShapes
        var work = maxWork
        var values = ctx.values
        for (k, v) in resolvedTraits(r, piece) { values[k] = v }
        let c = RecipeContext(values: values, h: ctx.h, t: ctx.t)
        let scale = piece.scale.isFinite ? min(20, max(0.05, piece.scale)) : 1
        let frame = Frame(base: piece.base, sx: piece.flip ? -scale : scale, s: scale)
        for part in r.parts {
            var trim: CGFloat = 1
            if let trims = piece.trims {
                guard let t = trims[part.name] else { continue }
                trim = t
            }
            drawShapes(part.shapes, frame, c, trim: trim, depth: 0, stack: [r.name], budget: &budget, work: &work, into: &out.marks)
        }
        for (k, p) in r.spots { out.spots[k] = frame.point(p[0].value(h: c.h), p[1].value(h: c.h)) }
        for (k, s) in r.seats { out.seats[k] = (frame.point(s.at[0].value(h: c.h), s.at[1].value(h: c.h)), s.face) }
        for (k, p) in r.doors { out.doors[k] = frame.point(p[0].value(h: c.h), p[1].value(h: c.h)) }
        for (k, w) in r.windows {
            let v = w.map { $0.value(h: c.h) }
            out.windows[k] = frame.rect(v[0], v[1], v[2], v[3])
        }
        if budget <= 0 || work <= 0 { noteRecipeProblem("recipe \(r.name) draws more than \(maxShapes) shapes or nests too far; the rest are left out") }
        return out
    }

    /// The piece's trait values: what it set (when the recipe declares that trait), else the default; "vary" is picked
    /// from the seed. A value the trait does not allow is recorded and the default is used.
    static func resolvedTraits(_ r: Recipe, _ piece: RecipePiece) -> [String: String] {
        var out: [String: String] = [:]
        var rng = RNG(s: piece.seed &+ 0x9E3779B97F4A7C15)
        for k in r.traits.keys.sorted() {
            let t = r.traits[k]!
            var v = piece.traits[k] ?? t.fallback
            if let given = piece.traits[k], !allows(t, given) {
                noteRecipeProblem("recipe \(r.name): \(k) \"\(given)\" is not allowed; \(t.fallback) is used")
                v = t.fallback
            }
            if v == "vary" {
                switch t.kind {
                case .choice(let w): v = w.isEmpty ? "" : w[min(w.count - 1, Int(rng.next() * CGFloat(w.count)))]
                case .ink: v = inks[min(7, Int(rng.next() * 8))].0
                case .range(let a, let b): v = String(a + min(b - a, Int(rng.next() * CGFloat(b - a + 1))))
                case .number(let a, let b): v = String(Double(rng.range(CGFloat(a), CGFloat(b))))
                }
            }
            out[k] = v
        }
        return out
    }

    static func allows(_ t: RecipeTrait, _ v: String) -> Bool {
        if v == "vary" { return true }
        switch t.kind {
        case .choice(let w): return w.contains(v)
        case .ink: return ink(v) != nil
        case .range(let a, let b): return Int(v).map { $0 >= a && $0 <= b } ?? false
        case .number(let a, let b): return Double(v).map { $0 >= a && $0 <= b } ?? false
        }
    }

    /// The piece's placement: stage x = base.x + sx·x, stage y = base.y − s·up.
    struct Frame {
        let base: CGPoint
        let sx: CGFloat
        let s: CGFloat
        func point(_ x: CGFloat, _ up: CGFloat) -> CGPoint { CGPoint(x: base.x + sx * x, y: base.y - s * up) }
        func rect(_ x: CGFloat, _ up: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGRect {
            let a = base.x + sx * x, b = base.x + sx * (x + w)
            return CGRect(x: min(a, b), y: base.y - s * (up + h), width: abs(b - a), height: s * h)
        }
        func inner(_ x: CGFloat, _ up: CGFloat, scale: CGFloat, flip: Bool) -> Frame {
            Frame(base: point(x, up), sx: sx * scale * (flip ? -1 : 1), s: s * scale)
        }
    }

    /// Whether a shape's `when` and `unless` hold.
    static func applies(_ raw: [String: Any], _ c: RecipeContext) -> Bool {
        func matches(_ cond: [String: Any]) -> Bool {
            cond.allSatisfy { k, want in
                let have = c.values[k] ?? ""
                if let list = want as? [String] { return list.contains(have) }
                if let w = want as? String { return w == have }
                if let n = want as? NSNumber { return n.stringValue == have }
                return false
            }
        }
        if let w = raw["when"] as? [String: Any], !matches(w) { return false }
        if let u = raw["unless"] as? [String: Any], !u.isEmpty, matches(u) { return false }
        return true
    }

    static func drawShapes(_ shapes: [RecipeShape], _ f: Frame, _ c: RecipeContext, trim: CGFloat, depth: Int, stack: [String],
                           budget: inout Int, work: inout Int, into m: inout [Mark]) {
        for s in shapes {
            work -= 1
            guard budget > 0, work > 0 else { return }
            guard applies(s.raw, c) else { continue }
            drawShape(s, f, c, trim: trim, depth: depth, stack: stack, budget: &budget, work: &work, into: &m)
        }
    }

    static func drawShape(_ s: RecipeShape, _ f: Frame, _ c: RecipeContext, trim: CGFloat, depth: Int, stack: [String],
                          budget: inout Int, work: inout Int, into m: inout [Mark]) {
        guard depth <= maxDepth else {
            noteRecipeProblem("recipe \(stack.last ?? ""): shapes nest more than \(maxDepth) deep; not drawn")
            return
        }
        let raw = s.raw
        func n(_ a: Any?) -> CGFloat { num(a, c) }
        func list(_ key: String) -> [CGFloat] { (raw[key] as? [Any] ?? []).map { n($0) } }
        func points(_ key: String) -> [CGPoint] {
            (raw[key] as? [Any] ?? []).compactMap { p in
                guard let a = p as? [Any], a.count == 2 else { return nil }
                return f.point(n(a[0]), n(a[1]))
            }
        }
        var path: CGPath?
        switch s.key {
        case "rect":
            let v = list("rect"); guard v.count == 4 else { return bad(s, stack) }
            path = CGPath(rect: f.rect(v[0], v[1], v[2], v[3]), transform: nil)
        case "oval":
            let v = list("oval"); guard v.count == 4 else { return bad(s, stack) }
            let p = f.point(v[0], v[1])
            path = ovalP(p.x, p.y, abs(f.sx) * v[2], f.s * v[3])
        case "dome":
            let v = list("dome"); guard v.count >= 3 else { return bad(s, stack) }
            let p = f.point(v[0], v[1])
            path = domeP(p.x, p.y, f.s * v[2], v.count > 3 ? v[3] : 1)
        case "poly":
            let p = points("poly"); guard p.count >= 2 else { return bad(s, stack) }
            path = polyP(p)
        case "line":
            let p = points("line"); guard p.count >= 2 else { return bad(s, stack) }
            path = polyP(p, closed: false)
        case "lines":
            let g = CGMutablePath()
            for seg in raw["lines"] as? [[Any]] ?? [] {
                let p = seg.compactMap { q -> CGPoint? in
                    guard let a = q as? [Any], a.count == 2 else { return nil }
                    return f.point(n(a[0]), n(a[1]))
                }
                guard p.count >= 2 else { continue }
                g.move(to: p[0]); for q in p.dropFirst() { g.addLine(to: q) }
            }
            path = g
        case "smooth":
            let p = points("smooth"); guard p.count >= 2 else { return bad(s, stack) }
            path = smoothP(p)
        case "arc":
            let v = list("arc"); guard v.count == 5 else { return bad(s, stack) }
            let ctr = f.point(v[0], v[1]), r = f.s * v[2]
            var pts: [CGPoint] = []
            for i in 0...24 {
                let a = (v[3] + (v[4] - v[3]) * CGFloat(i) / 24) * .pi / 180
                pts.append(CGPoint(x: ctr.x + (f.sx < 0 ? -1 : 1) * r * cos(a), y: ctr.y - r * sin(a)))
            }
            path = polyP(pts, closed: false)
        case "wave":
            let v = list("wave"); guard v.count == 5 else { return bad(s, stack) }
            let p = f.point(v[0], v[1])
            path = wavyP(p.x, p.y, len: f.sx * v[2], amp: f.s * v[3], waves: clampInt(v[4], 1, 200))
        case "ring":
            let v = list("ring"); guard v.count == 4 else { return bad(s, stack) }
            let p = f.point(v[0], v[1])
            path = annulusP(p.x, p.y, f.s * v[2], f.s * v[3])
        case "mound":
            // a quadratic hump from (x, up) to (x + w, up), peaking 2·h above at its control point (StageKit.mound)
            let v = list("mound"); guard v.count == 4 else { return bad(s, stack) }
            let a = f.point(v[0], v[1]), b = f.point(v[0] + v[2], v[1]), top = f.point(v[0] + v[2] / 2, v[1] + 2 * v[3])
            let g = CGMutablePath(); g.move(to: a); g.addQuadCurve(to: b, control: top); g.closeSubpath()
            path = g
        case "asterisk":
            // [x, up, r, arms]: one mark per arm, each a line through the centre at k·180°/arms (the kit's snowflake)
            let v = list("asterisk"); guard v.count == 4 else { return bad(s, stack) }
            let ctr = f.point(v[0], v[1])
            let arms = clampInt(v[3], 1, 64)
            for k in 0..<arms where budget > 0 {
                let a = CGFloat(k) * .pi / CGFloat(arms)
                let dx = cos(a) * f.s * v[2], dy = sin(a) * f.s * v[2]
                emit(polyP([CGPoint(x: ctr.x - dx, y: ctr.y - dy), CGPoint(x: ctr.x + dx, y: ctr.y + dy)], closed: false),
                     raw, f, c, trim: trim, budget: &budget, into: &m)
            }
            return
        case "use":
            guard let name = raw["use"] as? String else { return bad(s, stack) }
            guard depth < maxDepth, !stack.contains(name) else {
                noteRecipeProblem("recipe \(stack.last ?? ""): use \(name) loops or nests more than \(maxDepth) deep; not drawn")
                return
            }
            guard let inner = RecipeBook.recipe(name) else { return }
            let at = (raw["at"] as? [Any]).map { $0.map { n($0) } } ?? [0, 0]
            let inner_scale = raw["scale"] == nil ? 1 : min(20, max(0.05, n(raw["scale"])))
            let sub = f.inner(at.count == 2 ? at[0] : 0, at.count == 2 ? at[1] : 0,
                              scale: inner_scale, flip: raw["flip"] as? Bool ?? false)
            var given: [String: String] = [:]
            for (k, v) in raw["traits"] as? [String: Any] ?? [:] {
                let text = (v as? String) ?? (v as? NSNumber)?.stringValue ?? ""
                given[k] = text.hasPrefix("$") ? (c.values[String(text.dropFirst())] ?? "") : text
            }
            var values = c.values
            for (k, v) in resolvedTraits(inner, RecipePiece(recipe: name, base: .zero, traits: given)) { values[k] = v }
            let ic = RecipeContext(values: values, h: c.h, t: c.t)
            for part in inner.parts {
                drawShapes(part.shapes, sub, ic, trim: trim, depth: depth + 1, stack: stack + [name], budget: &budget, work: &work, into: &m)
            }
            return
        case "repeat":
            guard let body = raw["repeat"] as? [String: Any] else { return bad(s, stack) }
            var countValue = n(raw["count"])
            if let word = raw["count"] as? String, word.hasPrefix("$") {
                countValue = Double(c.values[String(word.dropFirst())] ?? "").map { CGFloat($0) } ?? 0
            }
            let count = clampInt(countValue, 0, maxShapes)
            let step = list("step"), at = list("at")
            guard step.count == 2, count > 0 else { return bad(s, stack) }
            guard let key = alphabet.first(where: { body[$0] != nil }) else { return bad(s, stack) }
            for i in 0..<count where budget > 0 && work > 0 {
                work -= 1
                let x = (at.count == 2 ? at[0] : 0) + CGFloat(i) * step[0], up = (at.count == 2 ? at[1] : 0) + CGFloat(i) * step[1]
                var ic = c; ic.values["#"] = String(i + 1)
                if applies(body, ic) {
                    drawShape(RecipeShape(key: key, raw: body), f.inner(x, up, scale: 1, flip: false), ic, trim: trim, depth: depth + 1,
                              stack: stack, budget: &budget, work: &work, into: &m)
                }
            }
            return
        default:
            return bad(s, stack)
        }
        if let p = path { emit(p, raw, f, c, trim: trim, budget: &budget, into: &m) }
    }

    /// The mark (or, for a traced shape, the fill mark then the outline mark) for one path.
    static func emit(_ p: CGPath, _ raw: [String: Any], _ f: Frame, _ c: RecipeContext, trim: CGFloat, budget: inout Int,
                     into m: inout [Mark]) {
        func inkOf(_ any: Any?, _ fallback: Ink?) -> Ink? {
            guard let word = any as? String else { return fallback }
            if word == "none" { return nil }
            let name = word.hasPrefix("$") ? (c.values[String(word.dropFirst())] ?? "") : word
            if let i = ink(name) { return i }
            noteRecipeProblem("recipe ink \(word) is not known; plum is used")
            return .plum
        }
        let fill = inkOf(raw["fill"], nil), stroke = inkOf(raw["stroke"], .plum)
        let layer = (raw["layer"] as? NSNumber)?.intValue ?? 5
        let sortY: CGFloat
        if let abs = raw["sortY"] { sortY = num(abs, c) }
        else if let rel = raw["sort"] { sortY = f.base.y - f.s * num(rel, c) }
        else { sortY = f.base.y }
        let weight = raw["weight"] == nil ? 1 : num(raw["weight"], c)
        var mk = M(p, fill: fill, stroke: stroke, layer: layer, sortY: sortY, detail: raw["detail"] as? Bool ?? false,
                   accent: raw["accent"] as? Bool ?? false, line: weight)
        if raw["traced"] as? Bool == true, let fl = fill {
            // a traced shape: the fill appears whole when the outline is complete; the outline is drawn `trim` of the way
            var body = M(p, fill: fl, stroke: nil, layer: layer, sortY: sortY, detail: mk.detail, accent: mk.accent, line: weight)
            body.trim = trim >= 1 ? 1 : 0
            mk.fill = nil
            mk.trim = trim
            m.append(body); m.append(mk); budget -= 2
            return
        }
        mk.trim = trim
        m.append(mk); budget -= 1
    }

    static func bad(_ s: RecipeShape, _ stack: [String]) {
        noteRecipeProblem("recipe \(stack.last ?? ""): a \(s.key) shape has the wrong numbers; not drawn")
    }
}
