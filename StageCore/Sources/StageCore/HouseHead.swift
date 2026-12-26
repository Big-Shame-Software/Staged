import CoreGraphics
import Foundation

// The house head (HouseStyle D-0047, D-0031 here): the front-facing head every house-style person wears in place of
// their drawn head, face, hair and hat. A port of HouseStyle's front_head.py (`head_svg`, `head_for_piece`), which is
// the reference: the same shapes in the same order, in the same colours, with the same line widths. Drawn round a
// head centre at (0, 0) with radius 9.5, facing right (a flip of the whole person mirrors it); the eyes and brows
// move toward the facing side. Hair and hats are the house's black; a fedora or crown may have its own colour and a
// feather's plume is the drawing's colour. A head may have grey hair (hats stay black) and a scar (HouseStyle D-0145,
// D-0066 here). A principal may have their own head, `"top": "own"`, drawn from absolute path shapes in head units,
// and any head may have a short or full beard (HouseStyle D-0160, D-0083 here).

public enum HouseHead {
    /// The head's radius in its own units (Staged's head, Cast.swift).
    public static let r0: CGFloat = 9.5
    /// How far the eyes move toward the facing side, in head units.
    public static let gaze: CGFloat = 1.4
    /// Every top shape, in front_head.py's order. `kerchief` and `straw` are for extras only.
    public static let tops = ["bald", "short", "long", "bob", "bun", "cloud", "pony", "swept", "spikes", "flattop",
                              "brim", "peak", "feather", "kerchief", "straw", "bowler", "tricorn", "fedora", "beanie",
                              "antennae", "crown"]
    /// Grey hair for an older person (`"hair": "grey"`); hats stay the house black.
    public static let grey = HouseRGB(r: 0xb4, g: 0xb2, b: 0xab)
    /// A scar is the head's skin moved 70% toward this: a thin dark rose line.
    public static let scarInk = HouseRGB(r: 0x8c, g: 0x3a, b: 0x3a)
    /// A principal's own head: `"top": "own"` with an `"own": {"shapes": [...]}` block (HouseStyle D-0160).
    public static let own = "own"
    /// The beards, in the hair's ink, below the brows and clear of the eyes: front_head.py's `BEARDS`, verbatim.
    public static let beards: [String: String] = [
        "short": "M-9.3,0.5 Q-9.6,8.6 0,10.8 Q9.6,8.6 9.3,0.5 L7.4,1.6 Q5.6,6.4 0,6.9 Q-5.6,6.4 -7.4,1.6 Z",
        "full": "M-9.5,-0.5 Q-11,11 0,17.5 Q11,11 9.5,-0.5 L7.4,1.4 Q5.6,6.6 0,7 Q-5.6,6.6 -7.4,1.4 Z",
    ]
    static let beardPaths: [String: CGPath] = beards.mapValues { d in
        (try? HouseOwnHead.parse(d).path) ?? CGMutablePath()     // the constants above parse; HouseHeadTests checks both
    }

    /// The colours a head is drawn in, already adjusted for the time of day where there is one.
    public struct Colours: Equatable {
        /// `hair` is the house black, which draws hats always and hair unless the head asks for `grey`.
        public var skin, hair, accent, line, edge, grey: HouseRGB
        public init(skin: HouseRGB, hair: HouseRGB = .ink, accent: HouseRGB, line: HouseRGB = .ink, edge: HouseRGB,
                    grey: HouseRGB = HouseHead.grey) {
            self.skin = skin; self.hair = hair; self.accent = accent; self.line = line; self.edge = edge; self.grey = grey
        }
        /// Plain colours, no time of day: the skin, the house black, and an edge at 55% of the skin.
        public static func plain(skin: HouseRGB, accent: HouseRGB) -> Colours {
            Colours(skin: skin, accent: accent, edge: skin.darker(0.55))
        }
    }

    /// The marks of one head with centre `centre` and radius `radius` (canvas units), in the order painted.
    public static func marks(_ spec: HouseHeadSpec, centre: CGPoint, radius: CGFloat, colours: Colours,
                             gaze: CGFloat = HouseHead.gaze) -> [HouseMark] {
        let k = radius / r0
        var t = CGAffineTransform(translationX: centre.x, y: centre.y).scaledBy(x: k, y: k)
        return shapes(spec, colours: colours, gaze: gaze).compactMap { s in
            s.path.copy(using: &t).map { HouseMark(path: $0, paint: s.paint, part: "head", source: nil) }
        }
    }

    /// The head drawn over a person's head piece `a` (canvas units), as HouseStyle places it: centred on the piece
    /// with the piece's radius, a child's 1.25 times bigger growing up from the neck (HouseStyle D-0048).
    public static func marks(_ spec: HouseHeadSpec, over a: HousePlacement, colours: Colours) -> [HouseMark] {
        let R = min(a.w, a.h) / 2, k = spec.child ? HouseRecipeDraw.childHead : 1
        return marks(spec, centre: CGPoint(x: a.x + a.w / 2, y: a.y + a.h / 2 - R * (k - 1)), radius: R * k, colours: colours)
    }

    // MARK: the shapes, in head units

    struct Shape { let path: CGPath; let paint: HouseMark.Paint }

    static func shapes(_ spec: HouseHeadSpec, colours c: Colours, gaze: CGFloat) -> [Shape] {
        let r = r0, top = spec.top
        let hat = c.hair                                // hats, caps and scarves stay the house black (HouseStyle D-0145)
        let hair = spec.greyHair ? c.grey : c.hair
        var out: [Shape] = []
        // front_head.py's pen: a polygon or polyline (round joins and caps), a circle, and raw path data
        func poly(_ pts: [CGPoint], _ fill: HouseRGB?, closed: Bool = true, w: CGFloat = 2.4, stroke: HouseRGB? = nil) {
            let p = CGMutablePath()
            p.addLines(between: pts)
            if closed { p.closeSubpath() }
            out.append(Shape(path: p, paint: .pen(fill: fill, stroke: stroke ?? c.line, pixels: w, round: true)))
        }
        func circ(_ x: CGFloat, _ y: CGFloat, _ rr: CGFloat, _ fill: HouseRGB, stroke: Bool = true, w: CGFloat = 2.4,
                  edge: HouseRGB? = nil) {
            let p = CGPath(ellipseIn: CGRect(x: x - rr, y: y - rr, width: 2 * rr, height: 2 * rr), transform: nil)
            out.append(Shape(path: p, paint: .pen(fill: fill, stroke: stroke ? (edge ?? c.line) : nil, pixels: w, round: false)))
        }
        func raw(_ p: CGPath, _ fill: HouseRGB) {
            out.append(Shape(path: p, paint: .pen(fill: fill, stroke: c.line, pixels: 2.4, round: false)))
        }
        func P(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        func rad(_ deg: CGFloat) -> CGFloat { deg * .pi / 180 }
        // an own head's shapes, in the hair's ink (grey when the hair is), the hats' black, or the head's own colour
        let own = top == HouseHead.own ? spec.own : nil
        func ownShapes(_ layer: String) {
            for sh in own?.shapes ?? [] where sh.layer == layer {
                raw(sh.path, sh.ink == "hair" ? hair : sh.ink == "hat" ? hat : (spec.colour ?? hat))
            }
        }

        ownShapes("behind")     // an own head's back layer: long hair, a cap's ribbons
        // hair behind the head
        if top == "long" {
            let drop: CGFloat = 16
            poly([P(-r - 2.5, -2), P(-r + 1.5, -2), P(-r + 1.5, drop), P(-r - 2.5, drop)], hair)
            poly([P(r - 1.5, -2), P(r + 2.5, -2), P(r + 2.5, drop), P(r - 1.5, drop)], hair)
        }
        if top == "bob" {
            let rb = 1.1 * r
            poly([P(-0.8 * r, 0.75 * r), P(-rb, 0.6 * r), P(-rb, 0)] + arc(rb, .pi, 0) + [P(rb, 0.6 * r), P(0.8 * r, 0.75 * r)], hair)
        }
        if top == "cloud" {
            for (ang, rr) in [(150, 0.62), (115, 0.6), (80, 0.62), (45, 0.6), (190, 0.5), (-10, 0.5)] as [(CGFloat, CGFloat)] {
                let a = rad(ang)
                circ(r * cos(a), -0.9 * r * sin(a) - 1, rr * r, hair)
            }
        }
        if top == "pony" {      // tied at the back of the crown, falling behind (away from the facing side)
            poly([P(-r + 1, -r + 2), P(-r - 7, -2), P(-r - 6, 10), P(-r - 2, 4), P(-r + 2, -4)], hair)
        }
        // head and face
        circ(0, 0, r, c.skin, w: 2.6, edge: c.edge)
        for ex: CGFloat in [-3, 3] {
            circ(ex + gaze, -1, 1.6, c.line, stroke: false)
            poly([P(ex - 2.2 + gaze * 0.4, -5), P(ex + 2.2 + gaze * 0.4, -5.6)], nil, closed: false, w: 1.6)
        }
        func dome() {
            let p = CGMutablePath()
            p.addLines(between: arc(r, .pi, 0, cy: -1))
            p.addQuadCurve(to: P(-r, -1), control: P(0, -r - 3))
            p.closeSubpath()
            raw(p, hair)
        }
        if ["short", "long", "bob", "pony", "cloud", "swept", "spikes"].contains(top) { dome() }
        if top == "bun" {
            poly(arc(r + 0.3, .pi, 0, cy: -2.5), hair); circ(0, -r - 3.8, 3.8, hair)
        }
        if top == "swept" {
            poly([P(-r + 1, -3), P(-2, -r - 2), P(4, -r - 6.5), P(r + 2, -r - 3), P(r, -4), P(2, -r + 1)], hair)
        }
        if top == "spikes" {
            for ang: CGFloat in [160, 125, 90, 55, 20] {
                let a = rad(ang), b = rad(14)
                poly([P(r * cos(a - b), -1 - r * sin(a - b)), P((r + 5.5) * cos(a), -1 - (r + 5.5) * sin(a)),
                      P(r * cos(a + b), -1 - r * sin(a + b))], hair)
            }
        }
        if top == "flattop" {
            var pts = [P(-r - 1, -3), P(-r - 1, -r - 5), P(r + 1, -r - 5), P(r + 1, -3)]
            for i in stride(from: 6, through: 0, by: -1) {
                pts.append(P(-r - 1 + (2 * r + 2) * CGFloat(i) / 6, -3 - (i % 2 == 1 ? 2.5 : 0)))
            }
            poly(pts, hair)
        }
        if ["brim", "peak", "feather", "bowler", "tricorn", "fedora", "beanie"].contains(top) { dome() }
        if top == "brim" {
            poly([P(-15, -r - 1), P(15, -r - 1), P(15, -r + 2.2), P(-15, -r + 2.2)], hat)
            poly([P(-8, -r - 11), P(8, -r - 11), P(8, -r - 1), P(-8, -r - 1)], hat)
        }
        if top == "crown" {     // a circlet of five points on long hair, in its own colour if given
            dome()
            var pts = [P(-r + 1, -r + 3)]
            for (x, h) in [(-8, 6), (-4, 9), (0, 12), (4, 9), (8, 6)] as [(CGFloat, CGFloat)] {
                pts += [P(x - 2, -r + 0.5), P(x, -r - h), P(x + 2, -r + 0.5)]
            }
            pts.append(P(r - 1, -r + 3))
            poly(pts, spec.colour ?? hat)
        }
        if top == "fedora" {    // a pinched crown and a broad brim, in its own colour if given, with a black band
            let hc = spec.colour ?? hat
            poly([P(-7.5, -r + 1), P(-6.5, -r - 9), P(-2, -r - 7.5), P(2, -r - 9.5), P(6.5, -r - 8), P(7.5, -r + 1)], hc)
            poly([P(-r - 5, -r + 1.5), P(r + 5, -r + 1.5), P(r + 3, -r + 4), P(-r - 3, -r + 4)], hc)
            poly([P(-7.5, -r - 1.2), P(7.5, -r - 1.2), P(7.5, -r + 1.5), P(-7.5, -r + 1.5)], hat)
        }
        if top == "beanie" {    // a knitted watch cap: a rounded crown and a turned-up band to the brows
            poly(arc(r + 1.2, .pi, 0, cy: -6.5), hat)
            poly([P(-r - 1.4, -8.5), P(r + 1.4, -8.5), P(r + 1.2, -5.2), P(-r - 1.2, -5.2)], hat)
        }
        if top == "antennae" {  // an ant's two feelers on short hair
            dome()
            for sgn: CGFloat in [-1, 1] {
                poly([P(sgn * 3, -r + 1), P(sgn * 6, -r - 9), P(sgn * 11, -r - 14)], nil, closed: false, w: 1.6, stroke: hat)
                circ(sgn * 11, -r - 14, 1.9, hat)
            }
        }
        if top == "tricorn" {   // a brim turned up into three points, one to the front
            poly([P(-r - 6, -r + 2), P(-r - 3, -r - 8), P(0, -r - 4), P(r + 3, -r - 8), P(r + 6, -r + 2), P(0, -r + 4.5)], hat)
        }
        if top == "bowler" {    // a low rounded crown on a narrow brim
            poly(arc(9.5, .pi, 0, cy: -r + 1.5), hat)
            poly([P(-r - 3, -r + 0.8), P(r + 3, -r + 0.8), P(r + 2, -r + 3.2), P(-r - 2, -r + 3.2)], hat)
        }
        if top == "peak" {
            poly(arc(r + 1, .pi, 0, cy: -2.5), hat)
            poly([P(r - 1, -4), P(r + 9, -3)], nil, closed: false, w: 3.2, stroke: hat)
        }
        if top == "feather" {
            poly([P(-4, -r - 0.5), P(-r - 2, -r - 9), P(-r - 1, -r - 15), P(-3, -r - 6), P(1, -r)], c.accent)
            poly(arc(r + 1, .pi, 0, cy: -2.5), hat)
        }
        if top == "kerchief" {  // a headscarf down to the brows, knotted at the back
            poly(arc(r + 1, .pi + 0.6, -0.6, cy: -1) + [P(0.8 * r, -5.8), P(-0.8 * r, -5.8)], hat)
            poly([P(-r, 0.5), P(-r - 5, -1.5), P(-r - 4, 4.5)], hat)
            poly([P(-r, 2.5), P(-r - 3.5, 7.5), P(-r + 1.5, 6)], hat)
        }
        if top == "straw" {     // a low round crown on a wide brim that droops at the edges
            dome()
            poly(arc(6.5, .pi, 0, cy: -r + 0.5), hat)
            poly([P(-r - 9, -r + 4), P(-r, -r + 0.5), P(r, -r + 0.5), P(r + 9, -r + 4), P(r + 9, -r + 6),
                  P(r, -r + 2.8), P(-r, -r + 2.8), P(-r - 9, -r + 6)], hat)
        }
        ownShapes("over")       // an own head's front layer: hair on the scalp, a cap, a hat
        if let b = spec.beard, let bp = beardPaths[b] {     // short or full, in the hair's ink (grey when the hair is)
            raw(bp, hair)
        }
        if spec.moustache {
            poly([P(0, -0.5), P(0, 1.6)], nil, closed: false, w: 1.8)
            let m = CGMutablePath()
            m.move(to: P(-4.6, 2.6))
            m.addQuadCurve(to: P(0, 1.9), control: P(-2.6, 0.6))
            m.addQuadCurve(to: P(4.6, 2.6), control: P(2.6, 0.6))
            m.addQuadCurve(to: P(0, 4), control: P(2.6, 4.6))
            m.addQuadCurve(to: P(-4.6, 2.6), control: P(-2.6, 4.6))
            m.closeSubpath()
            raw(m, hair)
        }
        if spec.scar {      // a short scar from under the hairline down across the temple, away from the gaze
            poly([P(-4.4, -2.4), P(-8.4, 1.4)], nil, closed: false, w: 1.6, stroke: mix(c.skin, scarInk, 0.7))
        }
        return out
    }

    /// front_head.py's `_mix`: each channel `round(a·(1−t) + b·t)`, rounding halves to even as Python does.
    static func mix(_ a: HouseRGB, _ b: HouseRGB, _ t: Double) -> HouseRGB {
        func m(_ x: Int, _ y: Int) -> Int { Int((Double(x) * (1 - t) + Double(y) * t).rounded(.toNearestOrEven)) }
        return HouseRGB(r: m(a.r, b.r), g: m(a.g, b.g), b: m(a.b, b.b))
    }

    /// front_head.py's `_arc`: n+1 points on a circle of radius `r` about (0, `cy`), from angle a0 to a1 (y up).
    static func arc(_ r: CGFloat, _ a0: CGFloat, _ a1: CGFloat, cy: CGFloat = 0, n: Int = 24) -> [CGPoint] {
        (0...n).map { k in
            let a = a0 + (a1 - a0) * CGFloat(k) / CGFloat(n)
            return CGPoint(x: r * cos(a), y: cy - r * sin(a))
        }
    }
}

/// A principal's own head (HouseStyle D-0160, FORMAT-2 §19, D-0083 here): up to 8 shapes in the house head's units
/// (centre (0, 0), radius 9.5, facing right), each an absolute path of `M`, `L`, `Q`, `C` and `Z` with at most 48
/// coordinate pairs in all, drawn `behind` the head disc or `over` the face in the `hair`, `hat` or `colour` ink.
/// Read strictly: anything else is refused with a plain message. HouseStyle's `head_check.py` also checks the look
/// (eyes and brows clear, the scalp covered unless `bald`, distinct silhouettes); Staged doesn't repeat those.
public struct HouseOwnHead: Equatable {
    public static let maxShapes = 8, maxPoints = 48
    public static let layers = ["behind", "over"], inks = ["hair", "hat", "colour"]
    /// head_check.py's box: every point of every shape, curves flattened, within x ±24 and y from −32 to 20.
    public static let xLimit: CGFloat = 24, yTop: CGFloat = -32, yFoot: CGFloat = 20

    public struct Shape: Equatable {
        public let layer: String, ink: String, d: String
        let path: CGPath
        public static func == (a: Shape, b: Shape) -> Bool { a.layer == b.layer && a.ink == b.ink && a.d == b.d }
    }
    public var about: String?
    public var bald: Bool
    public var shapes: [Shape]

    /// The block as JSON, to merge a scene's own fields over (HouseHeadSpec.merging).
    var json: [String: Any] {
        var o: [String: Any] = ["shapes": shapes.map { ["layer": $0.layer, "ink": $0.ink, "d": $0.d] }]
        if let a = about { o["about"] = a }
        if bald { o["bald"] = true }
        return o
    }

    /// Reads an `own` block strictly; `k` names it in messages (`house_head own`).
    init(json v: Any, at k: String) throws {
        func bad(_ s: String) -> HouseRecipeError { .bad("\(k) \(s)") }
        guard let d = v as? [String: Any] else { throw bad("(a block of about, shapes and bald)") }
        for key in d.keys.sorted() where !["about", "shapes", "bald"].contains(key) { throw bad("\(key) (only about, shapes and bald)") }
        if let a = d["about"] {
            guard let s = a as? String else { throw bad("about (text)") }
            about = s
        } else { about = nil }
        if let b = d["bald"] {
            guard let f = b as? Bool, isBool(b) else { throw bad("bald (true or false)") }
            bald = f
        } else { bald = false }
        guard let list = d["shapes"] as? [Any], !list.isEmpty else { throw bad("shapes (a list of {layer, ink, d})") }
        guard list.count <= Self.maxShapes else { throw bad("shapes: \(list.count) shapes; at most \(Self.maxShapes)") }
        var out: [Shape] = [], total = 0
        for (i, o) in list.enumerated() {
            let tag = "shape \(i + 1)"
            guard let sd = o as? [String: Any] else { throw bad("\(tag) (a block of layer, ink and d)") }
            for key in sd.keys.sorted() where !["layer", "ink", "d"].contains(key) { throw bad("\(tag) \(key) (only layer, ink and d)") }
            let layer = sd["layer"] ?? "over", ink = sd["ink"] ?? "hair"
            guard let l = layer as? String, Self.layers.contains(l) else { throw bad("\(tag) layer (\"behind\" or \"over\")") }
            guard let n = ink as? String, Self.inks.contains(n) else { throw bad("\(tag) ink (\"hair\", \"hat\" or \"colour\")") }
            guard let ds = sd["d"] as? String else { throw bad("\(tag) d (path text)") }
            let p: (path: CGPath, pairs: Int, points: [CGPoint])
            do { p = try Self.parse(ds) } catch let e as PathError { throw bad("\(tag) d: \(e.message)") }
            if p.points.contains(where: { abs($0.x) > Self.xLimit || $0.y < Self.yTop || $0.y > Self.yFoot }) {
                throw bad("\(tag) d: goes outside the head's box (x within ±24, y from -32 to 20)")
            }
            total += p.pairs
            out.append(Shape(layer: l, ink: n, d: ds, path: p.path))
        }
        guard total <= Self.maxPoints else { throw bad("shapes: \(total) points in all; at most \(Self.maxPoints)") }
        shapes = out
    }

    struct PathError: Error { let message: String }

    /// An own head's path text, read as SVG reads it but only with absolute `M`, `L`, `Q`, `C` and `Z`: the path,
    /// the number of coordinate pairs it is written with, and its points with each curve flattened to 8 steps (as
    /// head_check.py flattens them, for the box). Numbers after a command repeat it, and numbers after `M` are lines.
    static func parse(_ d: String) throws -> (path: CGPath, pairs: Int, points: [CGPoint]) {
        let b = Array(d.utf8)
        var i = 0, cmd: UInt8? = nil, pairs = 0, open = false, waiting = false     // waiting: a command with no numbers yet
        var cur = CGPoint.zero
        var pts: [CGPoint] = []
        let path = CGMutablePath()
        func fail(_ s: String) -> PathError { PathError(message: s) }
        func skip() { while i < b.count, [0x20, 0x09, 0x0a, 0x0d, 0x2c].contains(b[i]) { i += 1 } }
        func isDigit(_ c: UInt8) -> Bool { c >= 0x30 && c <= 0x39 }
        func startsNumber(_ c: UInt8) -> Bool { isDigit(c) || c == 0x2e || c == 0x2d || c == 0x2b }
        func number() throws -> CGFloat {
            skip()
            let s = i
            if i < b.count, !startsNumber(b[i]), !((b[i] | 0x20) >= 0x61 && (b[i] | 0x20) <= 0x7a) {
                throw fail("unexpected character at \(i + 1); only absolute M, L, Q, C and Z, numbers, spaces and commas")
            }
            if i < b.count, b[i] == 0x2d || b[i] == 0x2b { i += 1 }
            var digits = 0
            while i < b.count, isDigit(b[i]) { i += 1; digits += 1 }
            if i < b.count, b[i] == 0x2e { i += 1; while i < b.count, isDigit(b[i]) { i += 1; digits += 1 } }
            guard digits > 0 else { throw fail("a number is expected at character \(s + 1)") }
            if i < b.count, b[i] == 0x65 || b[i] == 0x45 {
                var j = i + 1
                if j < b.count, b[j] == 0x2d || b[j] == 0x2b { j += 1 }
                let e0 = j
                while j < b.count, isDigit(b[j]) { j += 1 }
                guard j > e0 else { throw fail("a number's exponent has no digits at character \(s + 1)") }
                i = j
            }
            guard let v = Double(String(decoding: b[s..<i], as: UTF8.self)), v.isFinite else {
                throw fail("a number is expected at character \(s + 1)")
            }
            return CGFloat(v)
        }
        func needs() -> PathError {
            let k = cmd ?? 0x4c, n = k == 0x51 ? 4 : k == 0x43 ? 6 : 2
            return fail("`\(String(UnicodeScalar(k)))` needs \(n) numbers")
        }
        func flatten(_ f: (CGFloat) -> CGPoint) { pts += (1...8).map { f(CGFloat($0) / 8) } }
        while true {
            skip()
            guard i < b.count else { break }
            let c = b[i]
            if (c >= 0x41 && c <= 0x5a) || (c >= 0x61 && c <= 0x7a) {
                if waiting { throw needs() }
                let ch = String(UnicodeScalar(c))
                if "MLQCZ".contains(ch) {
                    i += 1
                    if c == 0x5a {         // Z
                        guard open else { throw fail("Z closes nothing; a path starts with M") }
                        path.closeSubpath(); open = false; cmd = c
                    } else {
                        guard c == 0x4d || open else { throw fail("a path must start with M") }
                        cmd = c; waiting = true
                    }
                    continue
                }
                if "mlqczhvsta".contains(ch) { throw fail("relative coordinates (`\(ch)`) are not allowed; use absolute M, L, Q, C and Z") }
                throw fail("unknown path command `\(ch)`; only absolute M, L, Q, C and Z")
            }
            guard startsNumber(c) else { throw fail("unexpected character at \(i + 1); only absolute M, L, Q, C and Z, numbers, spaces and commas") }
            guard let k = cmd else { throw fail("a path must start with M") }
            guard k != 0x5a else { throw fail("numbers after Z; start a new shape with M") }
            waiting = false
            switch k {
            case 0x4d:      // M, then lines
                let p = CGPoint(x: try number(), y: try number())
                path.move(to: p); cur = p; pts.append(p); pairs += 1; open = true; cmd = 0x4c
            case 0x4c:      // L
                let p = CGPoint(x: try number(), y: try number())
                path.addLine(to: p); cur = p; pts.append(p); pairs += 1
            case 0x51:      // Q
                let q = CGPoint(x: try number(), y: try number()), p = CGPoint(x: try number(), y: try number())
                let p0 = cur
                path.addQuadCurve(to: p, control: q)
                flatten { t in CGPoint(x: (1 - t) * (1 - t) * p0.x + 2 * t * (1 - t) * q.x + t * t * p.x,
                                       y: (1 - t) * (1 - t) * p0.y + 2 * t * (1 - t) * q.y + t * t * p.y) }
                cur = p; pairs += 2
            default:        // C
                let a = CGPoint(x: try number(), y: try number()), c2 = CGPoint(x: try number(), y: try number())
                let p = CGPoint(x: try number(), y: try number()), p0 = cur
                path.addCurve(to: p, control1: a, control2: c2)
                flatten { t in
                    let u = 1 - t
                    return CGPoint(x: u * u * u * p0.x + 3 * t * u * u * a.x + 3 * t * t * u * c2.x + t * t * t * p.x,
                                   y: u * u * u * p0.y + 3 * t * u * u * a.y + 3 * t * t * u * c2.y + t * t * t * p.y)
                }
                cur = p; pairs += 3
            }
        }
        if waiting { throw needs() }
        guard pairs > 0 else { throw fail("an empty path") }
        return (path, pairs, pts)
    }
}
