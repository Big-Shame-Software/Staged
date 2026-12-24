import CoreGraphics
import Foundation

// The house head (HouseStyle D-0047, D-0031 here): the front-facing head every house-style person wears in place of
// their drawn head, face, hair and hat. A port of HouseStyle's front_head.py (`head_svg`, `head_for_piece`), which is
// the reference: the same shapes in the same order, in the same colours, with the same line widths. Drawn round a
// head centre at (0, 0) with radius 9.5, facing right (a flip of the whole person mirrors it); the eyes and brows
// move toward the facing side. Hair and hats are the house's black; a fedora or crown may have its own colour and a
// feather's plume is the drawing's colour. A head may have grey hair (hats stay black) and a scar (HouseStyle D-0145,
// D-0066 here).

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
