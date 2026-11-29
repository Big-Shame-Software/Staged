import AppKit
import CoreGraphics
import Foundation

// Printshop, Phase 1 (WALLPAPER-PROPOSAL.md, "Phase 1 brief"): surfaces made by rules and printed in a hand block print.
// Two families: masonry (ashlar, rubble, flagstones) and timber (planks, herringbone, timber framing). Vector marks in Ink,
// deterministic: the same request gives the same marks. the lead and the host's rooms do not call this yet (Phase 2).
// Each ink is a block. A stamp gets a seeded wobble in position, angle and size, uneven ink (paper flecks), an occasional
// missing stamp, and each block sits a little off the others (misregistration).

public enum PrintKind: String { case wall, floor, ground }

/// A surface request: what it is, where, the words that describe it, a seed and a time.
/// Shape is a rectangle in Phase 1 (a path comes later). Time is part of the key: Phase 1 surfaces are still, so the marks
/// do not change with time, but the request carries it for the walls and floors that will move later.
public struct SurfaceRequest {
    public var kind: PrintKind
    public var rect: CGRect
    public var words: [String]
    public var seed: UInt64
    public var time: Double
    public var sortY: CGFloat
    public init(kind: PrintKind, rect: CGRect, words: [String], seed: UInt64, time: Double, sortY: CGFloat) {
        self.kind = kind; self.rect = rect; self.words = words; self.seed = seed; self.time = time; self.sortY = sortY
    }
}

public enum PrintPattern: String, CaseIterable {
    case ashlar, rubble, flags, herringbone, planks, framing
    // Phase 2a, organic: ground and nature (Printshop+Organic, below)
    case grass, earth, sand, strata, ripples, bark, thatch
    // Phase 2b, textile: lattices and bands of Emberley motifs (PrintshopTextile.swift)
    case diaper, stripes, border, fringe, ermine, candy, icing, gumdrops

    public var family: String {
        switch self {
        case .ashlar, .rubble, .flags: return "masonry"
        case .herringbone, .planks, .framing: return "timber"
        case .grass, .earth, .sand, .strata, .ripples, .bark, .thatch: return "organic"
        case .diaper, .stripes, .border, .fringe, .ermine, .candy, .icing, .gumdrops: return "textile"
        }
    }
    public var label: String {
        switch self {
        case .ashlar: return "ashlar (dressed stone)"
        case .rubble: return "rubble (rough stone)"
        case .flags: return "flagstones"
        case .herringbone: return "herringbone"
        case .planks: return "planks (old boards)"
        case .framing: return "timber framing"
        case .grass: return "grass (Emberley tufts)"
        case .earth: return "earth (dots, dashes, pebbles)"
        case .sand: return "sand (stipple, ripples)"
        case .strata: return "strata (rock bands)"
        case .ripples: return "ripples (water arcs)"
        case .bark: return "bark (trunks)"
        case .thatch: return "thatch (roofs)"
        case .diaper: return "diaper (motif lattice)"
        case .stripes: return "stripes (bands, pin line)"
        case .border: return "border (running motifs)"
        case .fringe: return "fringe (short strokes)"
        case .ermine: return "ermine (three-tail spots)"
        case .candy: return "candy (diagonal stripes)"
        case .icing: return "icing (scalloped band)"
        case .gumdrops: return "gumdrops (scattered dots)"
        }
    }
}

/// Knobs a word set can change. Scale multiplies every stamp, density adds or drops stamps, irregularity jitters sizes and
/// courses, wear raises fleck and gap rates and adds chips and moss.
/// Phase 2b: `boardW` and `grains` are the room-scale planks (0 means the swatch size); `motif` names the motif of a textile
/// lattice or border; `inks` are the textile inks (empty means the pattern's default).
public struct PrintKnobs {
    public init() {}
    public var scale: CGFloat = 1
    public var density: CGFloat = 1
    public var irregularity: CGFloat = 0.35
    public var wear: CGFloat = 0
    public var boardW: CGFloat = 0
    public var grains: Int = 2
    public var motif: String = "star"
    public var inks: [Ink] = []

    /// FIXES-1: scale and density never drop below 0.1 (a zero divides in icing and never advances candy's stripe loop).
    /// Every generator entry point calls this, so a knob from any source is safe.
    public func clamped() -> PrintKnobs {
        var k = self
        k.scale = Swift.max(0.1, k.scale)
        k.density = Swift.max(0.1, k.density)
        return k
    }
}

/// A small deterministic generator (SplitMix64). Nothing reads a clock or the system RNG.
public struct PrintRNG {
    public var s: UInt64
    public init(_ seed: UInt64) { s = seed }
    public mutating func next() -> Double {
        s = s &+ 0x9E37_79B9_7F4A_7C15
        var z = s
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        z = z ^ (z >> 31)
        return Double(z >> 11) / 9_007_199_254_740_992.0
    }
    public mutating func range(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * CGFloat(next()) }
    public mutating func chance(_ p: Double) -> Bool { next() < p }
}

public func printMix(_ a: UInt64, _ b: UInt64) -> UInt64 {
    var z = a ^ (b &* 0x9E37_79B9_7F4A_7C15)
    z = (z ^ (z >> 31)) &* 0xD6E8_FEB8_6659_FD93
    return z ^ (z >> 29)
}

public enum Printshop {
    // MARK: request key and cache

    /// FNV-1a over the request's fields, so the same request always gets the same key.
    public static func key(_ r: SurfaceRequest) -> UInt64 {
        let text = "\(r.kind.rawValue)|\(r.rect.origin.x),\(r.rect.origin.y),\(r.rect.width),\(r.rect.height)|"
            + r.words.joined(separator: ",") + "|\(r.seed)|\(r.time.bitPattern)|\(r.sortY.bitPattern)"
        var h: UInt64 = 0xCBF2_9CE4_8422_2325
        for b in text.utf8 { h ^= UInt64(b); h = h &* 0x0000_0100_0000_01B3 }
        return h
    }

    /// Surfaces are generated once per request and reused (proposal, performance budget).
    public static var cache: [UInt64: [Mark]] = [:]

    /// The surface's marks, cached by request.
    public static func surface(_ r: SurfaceRequest) -> [Mark] {
        let k = key(r)
        if let hit = cache[k] { return hit }
        let marks = generate(r)
        cache[k] = marks
        return marks
    }

    // MARK: words choose the family and set the knobs (Phase 1 subset; the full list is Phase 2)

    /// Words choose a pattern and its knobs from printshop/words.tsv (PrintshopWords.swift, generated). Rows are in priority
    /// order: the first row that names a pattern decides it, and every matched row's knob values apply. A word tagged
    /// `banned` (out of period for the host's level, host/host-setting.md) makes the request choose nothing (nil). A request with no
    /// matching pattern word is ashlar, as in Phase 1.
    public static func choose(_ words: [String]) -> (PrintPattern, PrintKnobs)? {
        let w = Set(words.map { $0.lowercased() })
        let rows = StageHooks.wordRows().filter { w.contains($0.word) }
        if rows.contains(where: { $0.pattern == "banned" }) { return nil }
        var k = PrintKnobs()
        var p: PrintPattern? = nil
        for row in rows {
            if p == nil, row.pattern != "-" {
                let parts = row.pattern.split(separator: ":", maxSplits: 1).map(String.init)
                if let found = PrintPattern(rawValue: parts[0]) {
                    p = found
                    if parts.count > 1 { k.motif = parts[1] }
                }
            }
            if let v = row.scale { k.scale = CGFloat(v) }
            if let v = row.density { k.density = CGFloat(v) }
            if let v = row.irregularity { k.irregularity = CGFloat(v) }
            if let v = row.wear { k.wear = CGFloat(v) }
            if !row.inks.isEmpty { k.inks = row.inks.compactMap { inkNamed($0) } }
        }
        return (p ?? .ashlar, k)
    }

    /// Room words that override a room's frozen choice (Phase 2b): a host room with the word sweet takes the sweet print, whatever
    /// printshop/choices.tsv says for it (the frozen table is not edited).
    // the room words a host sets for its own rooms (the host registers them in StageHooks.roomWordOverride)

    // MARK: wall prints in the host rooms

    /// Wall marks printed with the room's chosen print, or nil when the room has no print (the drawn wall is used).
    /// Cached by room and rectangle, so a room is not generated again for each frame.
    public static var wallCache: [String: [Mark]] = [:]
    public static func wallPrint(_ room: String, _ origin: CGPoint, w: CGFloat, h: CGFloat, sy: CGFloat, layer: Int) -> [Mark]? {
        guard !room.isEmpty, let found = roomPrint(room) else { return nil }
        let pattern = found.0
        var knobs = found.1
        // Phase 2b: room planks are scaled up to boards about a twelfth of the wall, with three grain lines each
        if pattern == .planks && knobs.boardW == 0 { knobs.boardW = w / 12; knobs.grains = 3 }
        let key = "\(room)|\(origin.x),\(origin.y),\(w),\(h)|\(sy)|\(layer)"
        if let hit = wallCache[key] { return hit }
        let rect = CGRect(x: origin.x, y: origin.y, width: w, height: h)
        let req = SurfaceRequest(kind: .wall, rect: rect, words: [room], seed: 1, time: 0, sortY: sy)
        let marks = generate(req, pattern: pattern, knobs: knobs).map { mk -> Mark in var k = mk; k.layer = layer; return k }
        wallCache[key] = marks
        return marks
    }

    // MARK: the model's choice per room (printshop/options.tsv, scripts/printshop-choose.py)

    /// The print a room uses, from the model's choice table. nil when the room has no choice yet, or the choice is none.
    /// A room word override (roomWordOverride) takes the place of the frozen choice.
    public static func roomPrint(_ room: String) -> (PrintPattern, PrintKnobs)? {
        if let words = StageHooks.roomWordOverride()[room] { return choose(words) }
        guard let o = StageHooks.roomPrint(room), let p = PrintPattern(rawValue: o.pattern) else { return nil }
        var k = PrintKnobs()
        k.irregularity = CGFloat(o.irregularity)
        k.wear = CGFloat(o.wear)
        k.scale = CGFloat(o.scale)
        return (p, k)
    }

    // MARK: generation

    public static func generate(_ r: SurfaceRequest) -> [Mark] {
        guard let (pattern, knobs) = choose(r.words) else { return [] }
        return generate(r, pattern: pattern, knobs: knobs)
    }

    /// The print with a pattern and knobs chosen already (the room table).
    public static func generate(_ r: SurfaceRequest, pattern: PrintPattern, knobs knobsIn: PrintKnobs) -> [Mark] {
        let knobs = knobsIn.clamped()
        var rng = PrintRNG(printMix(printMix(r.seed, key(r)), 0x51))
        // misregistration: each block sits a little off the others, fixed for this print
        let blockA = pt(rng.range(-2.5, 2.5), rng.range(-2.5, 2.5))
        let blockB = pt(rng.range(-2.5, 2.5), rng.range(-2.5, 2.5))
        var m: [Mark] = []
        switch pattern {
        case .ashlar: ashlar(&m, r, knobs, &rng, blockA, blockB)
        case .rubble: rubble(&m, r, knobs, &rng, blockA, blockB)
        case .flags: flags(&m, r, knobs, &rng, blockA, blockB)
        case .herringbone: herringbone(&m, r, knobs, &rng, blockA, blockB)
        case .planks: planks(&m, r, knobs, &rng, blockA, blockB)
        case .framing: framing(&m, r, knobs, &rng, blockA, blockB)
        case .grass, .earth, .sand, .strata, .ripples, .bark, .thatch:
            organic(&m, pattern, r, layer: layerFor(r.kind), ink: organicInk(pattern), &rng, blockA, blockB)
        case .diaper, .stripes, .border, .fringe, .ermine, .candy, .icing, .gumdrops:
            textile(&m, pattern, r.rect, layer: layerFor(r.kind), knobs, sy: r.sortY, &rng, blockA, blockB)
        }
        // every mark stays inside the surface
        return m.map { var k = $0; k.clip = r.rect; return k }
    }

    /// Fleck and missing-stamp rates from the wear knob.
    public static func rates(_ k: PrintKnobs) -> (fleck: Double, missing: Double) {
        (fleck: 0.35 + 0.25 * Double(k.wear), missing: 0.025 + 0.05 * Double(k.wear))
    }

    /// One block-printed stamp: wobble in angle, size and vertices, uneven ink, and sometimes no stamp at all.
    public static func stamp(_ m: inout [Mark], _ pts: [CGPoint], ink: Ink, layer: Int, sy: CGFloat, off: CGPoint,
                      rng: inout PrintRNG, k: PrintKnobs) {
        let (fleckP, missingP) = rates(k)
        if rng.chance(missingP) { return }
        let c = centroid(pts)
        let ang = rng.range(-0.012, 0.012), sc = rng.range(0.985, 1.015)
        var out: [CGPoint] = []
        for p in pts {
            let x = (p.x - c.x) * sc, y = (p.y - c.y) * sc
            let rx = x * cos(ang) - y * sin(ang), ry = x * sin(ang) + y * cos(ang)
            out.append(pt(c.x + rx + off.x + rng.range(-0.7, 0.7), c.y + ry + off.y + rng.range(-0.7, 0.7)))
        }
        m.append(M(polyP(out), fill: ink, stroke: nil, layer: layer, sortY: sy))
        if rng.chance(fleckP) {
            // a paper fleck: uneven coverage inside the stamp
            let fx = rng.range(c.x - 10, c.x + 10), fy = rng.range(c.y - 6, c.y + 6)
            m.append(M(dotP(fx, fy, rng.range(1.5, 4.0)), fill: .paper, stroke: nil, layer: layer, sortY: sy + 0.02))
        }
    }

    /// A joint or grain line in the second block (stroked, misregistered).
    public static func line(_ m: inout [Mark], _ a: CGPoint, _ b: CGPoint, layer: Int, sy: CGFloat, off: CGPoint, w: CGFloat = 0.7) {
        m.append(M(lineP(pt(a.x + off.x, a.y + off.y), pt(b.x + off.x, b.y + off.y)), fill: nil, stroke: .plum,
                   layer: layer, sortY: sy, line: w))
    }

    public static func centroid(_ pts: [CGPoint]) -> CGPoint {
        var x: CGFloat = 0, y: CGFloat = 0
        for p in pts { x += p.x; y += p.y }
        let n = CGFloat(max(pts.count, 1))
        return pt(x / n, y / n)
    }

    public static func rectPts(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> [CGPoint] {
        [pt(x, y), pt(x + w, y), pt(x + w, y + h), pt(x, y + h)]
    }

    public static func layerFor(_ kind: PrintKind) -> Int { kind == .wall ? 4 : 1 }

    // MARK: masonry

    /// Ashlar: dressed stone in real courses. Stones of long and short lengths, a course at a time, with the
    /// mortar as the paper showing between them, so the joints are uneven and visible at the middle shot. Wear chips the
    /// corners, darkens some stones and drops a few mortar joints.
    public static func ashlar(_ m: inout [Mark], _ r: SurfaceRequest, _ k: PrintKnobs, _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let L = layerFor(r.kind), R = r.rect
        let courseH = 34 * k.scale
        let lengths: [CGFloat] = [60, 96, 140, 190]
        var y = R.minY
        var row = 0
        while y < R.maxY {
            let h = courseH * (1 + k.irregularity * rng.range(-0.12, 0.12))
            var x = R.minX - rng.range(0, 120) * k.scale
            while x < R.maxX {
                let pick = lengths[Int(rng.next() * CGFloat(lengths.count)) % lengths.count]
                let w = pick * k.scale * (1 + k.irregularity * rng.range(-0.1, 0.1)) * k.density
                let inset: CGFloat = 2.2 * k.scale                     // the mortar gap
                let sx = x + inset, sy0 = y + inset, sw = w - 2 * inset, sh = h - 2 * inset
                let darker = k.wear >= 0.5 && rng.chance(0.18)
                stamp(&m, rectPts(sx, sy0, sw, sh), ink: darker ? .grey : .stone, layer: L, sy: r.sortY, off: a, rng: &rng, k: k)
                // the outline of each stone in the second block, thin and low contrast
                for (p, q) in [(pt(sx, sy0), pt(sx + sw, sy0)), (pt(sx + sw, sy0), pt(sx + sw, sy0 + sh)),
                               (pt(sx + sw, sy0 + sh), pt(sx, sy0 + sh)), (pt(sx, sy0 + sh), pt(sx, sy0))] {
                    if k.wear >= 0.5 && rng.chance(0.08) { continue }   // a lost mortar joint
                    line(&m, p, q, layer: L, sy: r.sortY + 0.5, off: b, w: 0.5)
                }
                if k.wear >= 0.4 && rng.chance(0.3) {
                    stamp(&m, [pt(sx + sw - 9 * k.scale, sy0), pt(sx + sw, sy0), pt(sx + sw, sy0 + 7 * k.scale)],
                          ink: .paper, layer: L, sy: r.sortY + 0.03, off: a, rng: &rng, k: k)    // a chipped corner
                }
                x += w
            }
            y += h
            row += 1
        }
    }

    /// Rubble: rounded field stones packed so they touch, with no courses. Each stone is a rounded outline
    /// with its own tint of ink, and the stones fill the surface.
    public static func rubble(_ m: inout [Mark], _ r: SurfaceRequest, _ k: PrintKnobs, _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let L = layerFor(r.kind), R = r.rect
        let rad: CGFloat = 26 * k.scale
        let rowH = rad * 1.7
        var y = R.minY - rad
        var row = 0
        while y < R.maxY + rad {
            var x = R.minX - rad - (row % 2 == 0 ? 0 : rad)
            while x < R.maxX + rad {
                let rr = rad * rng.range(0.94, 1.04) * (1 + k.irregularity * 0.2) * k.density
                var pts: [CGPoint] = []
                let n = 11
                for i in 0..<n {
                    let ang = CGFloat(i) / CGFloat(n) * 2 * .pi + rng.range(-0.15, 0.15)
                    let q = rr * rng.range(0.93, 1.05)
                    pts.append(pt(x + q * cos(ang), y + q * sin(ang) * 0.86))
                }
                let darker = k.wear >= 0.5 && rng.chance(0.2)
                stamp(&m, pts, ink: darker ? .grey : .stone, layer: L, sy: r.sortY, off: a, rng: &rng, k: k)
                for i in 0..<pts.count { line(&m, pts[i], pts[(i + 1) % pts.count], layer: L, sy: r.sortY + 0.5, off: b, w: 0.5) }
                x += rad * 2 * 0.96
            }
            y += rowH
            row += 1
        }
    }

    /// Flagstones: large slabs, close to rectangles, laid in rows of mixed length.
    public static func flags(_ m: inout [Mark], _ r: SurfaceRequest, _ k: PrintKnobs, _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let L = layerFor(r.kind), R = r.rect
        var y = R.minY
        while y < R.maxY {
            let h = 64 * k.scale * (1 + k.irregularity * rng.range(-0.2, 0.2))
            var x = R.minX - rng.range(0, 120) * k.scale
            while x < R.maxX {
                let w = 120 * k.scale * (1 + k.irregularity * rng.range(-0.35, 0.35)) * k.density
                var pts = rectPts(x, y, w, h)
                for i in 0..<4 { pts[i].x += rng.range(-2, 2); pts[i].y += rng.range(-2, 2) }
                stamp(&m, pts, ink: .stone, layer: L, sy: r.sortY, off: a, rng: &rng, k: k)
                for i in 0..<4 { line(&m, pts[i], pts[(i + 1) % 4], layer: L, sy: r.sortY + 0.5, off: b, w: 0.7) }
                x += w
            }
            y += h
        }
    }

    // MARK: timber

    /// Planks: boards a board wide, each with grain inside its own edges that bends around knots, nail heads
    /// at each end. Wear darkens some boards, and drops a few joints between them.
    public static func planks(_ m: inout [Mark], _ r: SurfaceRequest, _ k: PrintKnobs, _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let L = layerFor(r.kind), R = r.rect
        var x = R.minX
        while x < R.maxX {
            let bw = (k.boardW > 0 ? k.boardW : 40 * k.scale) * (1 + k.irregularity * rng.range(-0.1, 0.1)) * k.density
            let darker = k.wear >= 0.5 && rng.chance(0.3)
            stamp(&m, rectPts(x, R.minY, bw, R.height), ink: darker ? .earth : .wood, layer: L, sy: r.sortY, off: a, rng: &rng, k: k)
            // a knot, sometimes: the grain goes round it
            var knot: CGPoint? = nil
            var kr: CGFloat = 0
            if rng.chance(0.4) {
                knot = pt(x + bw * rng.range(0.3, 0.7), R.minY + rng.range(0.2, 0.8) * R.height)
                kr = rng.range(4, 6.5) * k.scale
                m.append(M(ovalP(knot!.x, knot!.y, kr, kr * 1.4), fill: nil, stroke: .earth, layer: L, sortY: r.sortY + 0.3, line: 0.7))
            }
            // grain: two lines inside the board, low contrast (earth ink)
            for g in 0..<k.grains {
                let gx = x + bw * CGFloat(g + 1) / CGFloat(k.grains + 1) + rng.range(-2, 2)
                var pts: [CGPoint] = []
                var yy = R.minY
                while yy <= R.maxY {
                    var px = gx + bw * 0.06 * sin(yy * 0.025 + CGFloat(g) * 1.7)
                    if let kn = knot, abs(yy - kn.y) < kr * 2.4 {
                        let dx = px - kn.x
                        let reach = kr * 2.4 - abs(dx)
                        if reach > 0 { px += (dx >= 0 ? 1 : -1) * reach * 0.9 }
                    }
                    px = min(max(px, x + 3), x + bw - 3)
                    pts.append(pt(px, yy))
                    yy += 16
                }
                m.append(M(smoothP(pts), fill: nil, stroke: .ochre, layer: L, sortY: r.sortY + 0.5, min: 0.6, line: 1.2))   // no grain at the wide shot (it turned to noise)
            }
            // nail heads near each end of the board
            for ny in [R.minY + 16, R.maxY - 16] {
                m.append(M(dotP(x + bw * 0.5, ny, 2.4 * k.scale), fill: .plum, stroke: nil, layer: L, sortY: r.sortY + 0.6))
            }
            // the joint on the board's left edge, in the second block; wear drops some
            if !(k.wear >= 0.5 && rng.chance(0.15)) {
                line(&m, pt(x, R.minY), pt(x, R.maxY), layer: L, sy: r.sortY + 0.5, off: b, w: 1.0)
            }
            x += bw
        }
    }

    /// Herringbone: blocks laid end to end in a zigzag, each one turned a quarter against the last, so the ends meet the sides
    /// of their neighbours without overlap. Rows step down and sit half a block out of step.
    public static func herringbone(_ m: inout [Mark], _ r: SurfaceRequest, _ k: PrintKnobs, _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let L = layerFor(r.kind), R = r.rect
        let W = 20 * k.scale, Lb = 74 * k.scale
        let u = 0.7071067811865476                      // cos and sin of 45 degrees
        let step = Lb * u                               // along the zigzag: consecutive blocks share an end
        let rowStep = Lb * 0.5
        var j = 0
        var y = R.minY - Lb
        while y < R.maxY + Lb {
            var i = -2
            var x = R.minX - Lb + CGFloat(j % 2) * step * 0.5
            while x < R.maxX + Lb {
                let up = i % 2 == 0
                let ang: CGFloat = up ? -0.7853981633974483 : 0.7853981633974483
                let c = pt(x, y)
                let cs = cos(ang), sn = sin(ang)
                var pts: [CGPoint] = []
                for (dx, dy) in [(-Lb / 2, -W / 2), (Lb / 2, -W / 2), (Lb / 2, W / 2), (-Lb / 2, W / 2)] as [(CGFloat, CGFloat)] {
                    pts.append(pt(c.x + dx * cs - dy * sn, c.y + dx * sn + dy * cs))
                }
                stamp(&m, pts, ink: .wood, layer: L, sy: r.sortY, off: a, rng: &rng, k: k)
                for q in 0..<4 { line(&m, pts[q], pts[(q + 1) % 4], layer: L, sy: r.sortY + 0.5, off: b, w: 0.6) }
                x += step
                i += 1
            }
            y += rowStep
            j += 1
        }
    }

    /// Timber framing: a few thick posts and rails on pale plaster. Braces in alternate panels only, so it
    /// never reads as a lattice. Panels are large enough to read at the middle shot.
    public static func framing(_ m: inout [Mark], _ r: SurfaceRequest, _ k: PrintKnobs, _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let L = layerFor(r.kind), R = r.rect
        let post = 16 * k.scale, rail = 12 * k.scale
        let panelW = 220 * k.scale * k.density, panelH = 180 * k.scale
        var y = R.minY, row = 0
        while y < R.maxY {
            var x = R.minX, col = 0
            while x < R.maxX {
                let w = panelW * (1 + k.irregularity * rng.range(-0.06, 0.06))
                stamp(&m, rectPts(x, y, w, panelH), ink: .stone, layer: L, sy: r.sortY, off: a, rng: &rng, k: k)
                if (row + col * 2) % 4 == 0 {
                    let p1 = pt(x + post, y + panelH - rail), p2 = pt(x + w - post, y + rail + 4)
                    m.append(M(strokedPath([pt(p1.x + b.x, p1.y + b.y), pt(p2.x + b.x, p2.y + b.y)], width: 9 * k.scale),
                               fill: .plum, stroke: nil, layer: L, sortY: r.sortY + 0.5))
                }
                x += w
                col += 1
            }
            y += panelH
            row += 1
        }
        // rails and posts, in the second block, thick plum
        y = R.minY
        while y < R.maxY + panelH {
            m.append(M(rectP(R.minX + b.x, y + b.y, R.width, rail), fill: .plum, stroke: nil, layer: L, sortY: r.sortY + 0.6))
            y += panelH
        }
        var x = R.minX
        while x < R.maxX + panelW {
            m.append(M(rectP(x + b.x, R.minY + b.y, post, R.height), fill: .plum, stroke: nil, layer: L, sortY: r.sortY + 0.6))
            x += panelW
        }
    }

    // MARK: room sheet (headless: --printshop-rooms <out.png>)

    /// A sheet of the rooms that have a print: each room's chosen print at the middle shot, with its name under it.
    public static func writeRoomSheet(to path: String) -> Bool {
        let cellW = 320, cellH = 336, gap = 8, cols = 4
        let rooms = StageHooks.roomKeys().sorted().filter { roomPrint($0) != nil }
        let rows = max(1, (rooms.count + cols - 1) / cols)
        let W = cols * (cellW + gap) + gap, H = rows * (cellH + gap + 24) + gap + 40
        guard let sheet = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        sheet.setFillColor(Ink.paper.cg)
        sheet.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let surfaceRect = CGRect(x: 1240, y: 1400, width: 660, height: 720)
        let cam = Camera(cx: 1550, cy: 1760, w: 900)
        for (i, room) in rooms.enumerated() {
            guard let (pattern, knobs) = roomPrint(room) else { continue }
            let req = SurfaceRequest(kind: .wall, rect: surfaceRect, words: [room], seed: 1, time: 0, sortY: 1800)
            let marks = generate(req, pattern: pattern, knobs: knobs)
            guard let ctx = makeBitmap(width: cellW, height: cellH, aa: true) else { return false }
            render(ctx, size: CGSize(width: cellW, height: cellH), cam: cam, marks: marks,
                   opts: RenderOptions(stage: 9, palette: .fourInk, aa: true))
            guard let img = ctx.makeImage() else { return false }
            let col = i % cols, row = i / cols
            let x = gap + col * (cellW + gap)
            let y = H - 40 - (row + 1) * (cellH + gap + 24) + 24
            sheet.draw(img, in: CGRect(x: x, y: y, width: cellW, height: cellH))
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: sheet, flipped: false)
            let font: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 15), .foregroundColor: NSColor(cgColor: Ink.plum.cg)!]
            NSAttributedString(string: room.replacingOccurrences(of: "-", with: " ") + " · " + pattern.rawValue, attributes: font)
                .draw(at: NSPoint(x: x, y: y - 22))
            NSGraphicsContext.restoreGraphicsState()
        }
        guard let out = sheet.makeImage() else { return false }
        writePNG(out, to: path)
        return true
    }

    // MARK: swatches (headless: --printshop-swatches <out.png>)

    /// The swatch sheet: each pattern at the middle and close shots, two seeds each. Rows are patterns; the columns are
    /// middle seed 1, middle seed 2, close seed 1, close seed 2. Returns false if the file cannot be written.
    public static func writeSwatches(to path: String) -> Bool {
        let cellW = 320, cellH = 336, gap = 8, labelW = 300, headH = 56
        let patterns = PrintPattern.allCases.filter { $0.family == "masonry" || $0.family == "timber" }   // organic and textile have their own sheets
        let W = labelW + 4 * (cellW + gap), H = headH + patterns.count * (cellH + gap)
        guard let sheet = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        sheet.setFillColor(Ink.paper.cg)
        sheet.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let wordsFor: [PrintPattern: [String]] = [
            .ashlar: ["dressed", "stone"], .rubble: ["rough", "stone"], .flags: ["flagstones"],
            .herringbone: ["herringbone"], .planks: ["old", "planks"], .framing: ["timber", "framing"],
        ]
        let surfaceRect = CGRect(x: -100, y: -200, width: 1200, height: 1100)
        let shots: [(Camera)] = [Camera(cx: 500, cy: 320, w: 900), Camera(cx: 250, cy: 170, w: 300)]
        for (row, p) in patterns.enumerated() {
            for (col, spec) in [(0, (0, 1)), (1, (0, 2)), (2, (1, 1)), (3, (1, 2))] as [(Int, (Int, UInt64))] {
                let cam = shots[spec.0]
                let req = SurfaceRequest(kind: .wall, rect: surfaceRect, words: wordsFor[p]!, seed: spec.1, time: 0, sortY: 1800)
                let marks = surface(req)
                guard let ctx = makeBitmap(width: cellW, height: cellH, aa: true) else { return false }
                render(ctx, size: CGSize(width: cellW, height: cellH), cam: cam, marks: marks,
                       opts: RenderOptions(stage: 9, palette: .fourInk, aa: true))
                guard let img = ctx.makeImage() else { return false }
                let x = labelW + col * (cellW + gap)
                let y = H - headH - (row + 1) * (cellH + gap) + gap
                sheet.draw(img, in: CGRect(x: x, y: y, width: cellW, height: cellH))
            }
        }
        // labels (Core Graphics text through AppKit)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: sheet, flipped: false)
        let title: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 20, weight: .semibold), .foregroundColor: NSColor(cgColor: Ink.plum.cg)!]
        let small: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: NSColor(cgColor: Ink.plum.cg)!]
        NSAttributedString(string: "Printshop, Phase 1: middle shot (seeds 1, 2) and close shot (seeds 1, 2)", attributes: title)
            .draw(at: NSPoint(x: 12, y: H - 36))
        for (row, p) in patterns.enumerated() {
            let y = H - headH - (row + 1) * (cellH + gap) + gap + cellH / 2
            NSAttributedString(string: p.label, attributes: title).draw(at: NSPoint(x: 12, y: y + 8))
            NSAttributedString(string: "family: \(p.family)", attributes: small).draw(at: NSPoint(x: 12, y: y - 20))
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let out = sheet.makeImage() else { return false }
        writePNG(out, to: path)
        return true
    }
}

// MARK: - Organic family (Phase 2a): ground and nature
//
// Seven patterns for the the host rooms: grass, earth and sand (ground), strata (rock and caves), ripples (water), bark
// (trunks) and thatch (roofs). Each is one motif ink over a pale base, with the same block-print wobble as the other
// families, but small and sparse: a ground print must not turn the meadow into a carpet. the host only; the lead never calls these.

extension Printshop {
    /// The ground word of each room: the host's table (the host registers it in StageHooks.groundWords).
    public static var groundWords: [String: String] { StageHooks.groundWords() }

    /// The ground word's print, or nil for "none" and unknown words.
    public static func groundPattern(_ word: String) -> PrintPattern? {
        switch word {
        case "grass": return .grass
        case "sand": return .sand
        case "earth": return .earth
        default: return nil
        }
    }

    /// The flat tint under a room's ground: grass is meadow, sand is sand, earth is earth.
    public static func groundTint(_ room: String) -> Ink {
        switch groundWords[room] ?? "grass" {
        case "sand": return .sand
        case "earth": return .earth
        default: return .meadow
        }
    }

    /// The motif ink each organic pattern uses by default.
    public static func organicInk(_ p: PrintPattern) -> Ink {
        switch p {
        case .grass: return .tuft
        case .earth, .sand, .bark: return .umber
        case .strata: return .stone
        case .ripples: return .sky
        case .thatch: return .ochre
        default: return .plum
        }
    }

    /// The pale base each organic pattern sits on. The swatch sheet draws it; a room draws its own base.
    public static func organicBase(_ p: PrintPattern) -> Ink {
        switch p {
        case .grass: return .meadow
        case .earth: return .earth
        case .sand: return .sand
        case .strata: return .grey
        case .ripples: return .blue
        case .bark: return .ochre
        case .thatch: return .wood
        default: return .paper
        }
    }

    /// The motifs are a few units across, so at the overview scale they would turn to noise. They show from the middle shot.
    public static let organicMinScale: CGFloat = 0.6

    /// Ground prints, cached by room and rectangle.
    public static var groundCache: [String: [Mark]] = [:]

    /// The room's ground print on layer 1 (above the flat tint, below everything else), from its ground word. nil when the
    /// word has no print. `ink` overrides the pattern's default motif ink.
    public static func groundPrint(room: String, rect: CGRect, ink: Ink? = nil, sy: CGFloat) -> [Mark]? {
        guard let p = groundPattern(groundWords[room] ?? "none") else { return nil }
        // Phase 6: grass and water move with the frame's time, so only their layout is cached, not their marks
        if p == .grass || p == .ripples {
            return organicPrint(p, rect: rect, sy: sy, layer: 1, ink: ink ?? organicInk(p))
        }
        let key = "\(room)|\(rect.origin.x),\(rect.origin.y),\(rect.width),\(rect.height)|\(sy)|\(ink.map { "\($0)" } ?? "")"
        if let hit = groundCache[key] { return hit }
        let marks = organicPrint(p, rect: rect, sy: sy, layer: 1, ink: ink ?? organicInk(p))
        groundCache[key] = marks
        return marks
    }

    /// An organic print: one pattern in one motif ink, on `layer`, sorted by `sy`. The marks stay inside `rect`, and inside
    /// `clipPath` when one is given (a lake, a crag, a roof).
    public static func organicPrint(_ p: PrintPattern, rect: CGRect, sy: CGFloat, layer: Int, ink: Ink, clipPath: CGPath? = nil,
                             seed: UInt64 = 1) -> [Mark] {
        let r = SurfaceRequest(kind: .ground, rect: rect, words: [p.rawValue], seed: seed, time: 0, sortY: sy)
        var rng = PrintRNG(printMix(printMix(r.seed, key(r)), 0x52))
        let blockA = pt(rng.range(-1.5, 1.5), rng.range(-1.5, 1.5))
        let blockB = pt(rng.range(-1.5, 1.5), rng.range(-1.5, 1.5))
        var m: [Mark] = []
        organic(&m, p, r, layer: layer, ink: ink, &rng, blockA, blockB)
        return m.map { mk -> Mark in
            var k = mk
            k.clip = rect
            k.clipPath = clipPath
            k.minScale = organicMinScale
            return k
        }
    }

    /// Dispatch for the organic patterns. `a` offsets the dabs (the first block), `b` the lines (the second block).
    public static func organic(_ m: inout [Mark], _ p: PrintPattern, _ r: SurfaceRequest, layer L: Int, ink: Ink,
                        _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let R = r.rect, sy = r.sortY
        switch p {
        case .grass:   grassTufts(&m, R, L, ink, sy, &rng, a, b)
        case .earth:   earthMotifs(&m, R, L, ink, sy, &rng, a, b)
        case .sand:    sandStipple(&m, R, L, ink, sy, &rng, a, b)
        case .strata:  strataBands(&m, R, L, ink, sy, &rng, a, b)
        case .ripples: ripples(&m, R, L, ink, sy, &rng, a, b)
        case .bark:    bark(&m, R, L, ink, sy, &rng, a, b)
        case .thatch:  thatch(&m, R, L, ink, sy, &rng, a, b)
        default: break
        }
    }

    // MARK: small helpers

    /// A coloured stroke in the second block's offset (low contrast, thin).
    public static func inkLine(_ m: inout [Mark], _ pts: [CGPoint], ink: Ink, layer: Int, sy: CGFloat, off: CGPoint, w: CGFloat) {
        m.append(M(polyP(pts.map { pt($0.x + off.x, $0.y + off.y) }, closed: false), fill: nil, stroke: ink,
                   layer: layer, sortY: sy, line: w))
    }

    /// A block-printed dab for a small motif: wobble and a few missing, but no paper fleck (a fleck would swamp a dot this small).
    public static func dab(_ m: inout [Mark], _ pts: [CGPoint], ink: Ink, layer: Int, sy: CGFloat, off: CGPoint, rng: inout PrintRNG) {
        if rng.chance(0.04) { return }
        var out: [CGPoint] = []
        for p in pts {
            let jx = rng.range(-0.3, 0.3), jy = rng.range(-0.3, 0.3)
            out.append(pt(p.x + off.x + jx, p.y + off.y + jy))
        }
        m.append(M(polyP(out), fill: ink, stroke: nil, layer: layer, sortY: sy))
    }

    public static func ellipsePts(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ n: Int = 7) -> [CGPoint] {
        (0..<n).map { i in
            let a = CGFloat(i) / CGFloat(n) * 2 * .pi
            return pt(cx + rx * cos(a), cy + ry * sin(a))
        }
    }

    // MARK: grass

    /// One tuft: a fan of three strokes leaning up from the base, the middle one longest.
    public static func tuft(_ m: inout [Mark], _ base: CGPoint, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG, _ off: CGPoint) {
        let h = rng.range(6, 10), lean = rng.range(-0.22, 0.22)
        let spreads: [CGFloat] = [-0.42, 0, 0.42]
        for (i, spread) in spreads.enumerated() {
            let ang = -CGFloat.pi / 2 + spread + lean
            let len = i == 1 ? h : h * rng.range(0.7, 0.9)
            let tip = pt(base.x + cos(ang) * len, base.y + sin(ang) * len)
            inkLine(&m, [base, tip], ink: ink, layer: L, sy: sy, off: off, w: 0.9)
        }
    }

    // MARK: earth

    /// Earth: small dots and short dashes on a loose grid, with a sparse pebble (a thin oval) now and then.
    public static func earthMotifs(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                            _ a: CGPoint, _ b: CGPoint) {
        let cell: CGFloat = 36                  // Phase 2b: about 3x the Phase 2a density (cell 46 at 42%)
        var cy = R.minY
        while cy < R.maxY {
            var cx = R.minX
            while cx < R.maxX {
                if rng.chance(0.8) {
                    let x = cx + rng.range(4, cell - 4), y = cy + rng.range(4, cell - 4)
                    let kind = rng.next()
                    if kind < 0.6 {
                        let rx = rng.range(1.4, 2.4), ry = rng.range(1.2, 2.0)
                        dab(&m, ellipsePts(x, y, rx, ry), ink: ink, layer: L, sy: sy, off: a, rng: &rng)
                    } else if kind < 0.9 {
                        let ang = rng.range(-0.5, 0.5), len = rng.range(6, 10)
                        inkLine(&m, [pt(x, y), pt(x + cos(ang) * len, y + sin(ang) * len)], ink: ink, layer: L, sy: sy, off: b, w: 0.8)
                    } else {
                        let rx = rng.range(3.5, 5.5), ry = rng.range(2.4, 3.4)
                        m.append(M(ovalP(x, y, rx, ry), fill: nil, stroke: ink, layer: L, sortY: sy, line: 0.7))
                    }
                }
                cx += cell
            }
            cy += cell
        }
    }

    // MARK: sand

    /// Sand: fine stipple dots over the whole ground, and a few long gentle ripple arcs.
    public static func sandStipple(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                            _ a: CGPoint, _ b: CGPoint) {
        let cell: CGFloat = 18
        var cy = R.minY
        while cy < R.maxY {
            var cx = R.minX
            while cx < R.maxX {
                if rng.chance(0.5) {
                    let x = cx + rng.range(0, cell), y = cy + rng.range(0, cell)
                    let r = rng.range(0.7, 1.2)
                    dab(&m, ellipsePts(x, y, r, r, 6), ink: ink, layer: L, sy: sy, off: a, rng: &rng)
                }
                cx += cell
            }
            cy += cell
        }
        let n = Int(R.width * R.height / 200_000) + 1
        for _ in 0..<n {
            let x0 = R.minX + rng.range(0, R.width * 0.8), y0 = R.minY + rng.range(0, R.height)
            let len = rng.range(90, 180), sag = rng.range(2.5, 5)
            var pts: [CGPoint] = []
            for i in 0...8 {
                let t = CGFloat(i) / 8
                pts.append(pt(x0 + len * t, y0 + sag * sin(t * .pi)))
            }
            m.append(M(smoothP(pts), fill: nil, stroke: ink, layer: L, sortY: sy, line: 0.7))
        }
    }

    // MARK: rock and caves

    /// Strata: horizontal bands of slightly wavy lines, a few gaps, and a few short cracks.
    public static func strataBands(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                            _ a: CGPoint, _ b: CGPoint) {
        var y = R.minY + rng.range(0, 10)
        while y < R.maxY + 4 {
            if !rng.chance(0.15) {
                let amp = rng.range(0.8, 2.2), ph = rng.range(0, 6.28)
                var pts: [CGPoint] = []
                var x = R.minX
                while x <= R.maxX + 14 {
                    pts.append(pt(x, y + amp * sin(x * 0.03 + ph)))
                    x += 14
                }
                inkLine(&m, pts, ink: ink, layer: L, sy: sy, off: b, w: 0.8)
            }
            y += 22 * rng.range(0.85, 1.15)
        }
        let n = Int(R.width * R.height / 9000) + 1
        for _ in 0..<n {
            var x = R.minX + rng.range(0, R.width), y2 = R.minY + rng.range(0, R.height)
            var pts = [pt(x, y2)]
            let ang0 = rng.range(0.6, 1.1)
            for _ in 0..<3 {
                let ang = ang0 + rng.range(-0.5, 0.5), len = rng.range(7, 12)
                x += cos(ang) * len
                y2 += sin(ang) * len
                pts.append(pt(x, y2))
            }
            inkLine(&m, pts, ink: ink, layer: L, sy: sy, off: b, w: 0.7)
        }
    }

    // MARK: water

    // MARK: motion (Phase 6)

    /// The time the frame is drawn at. The the host frame builder sets it; still prints do not read it.
    public static var motionTime: Double = 0

    /// One water arc: its rest place, its drift, its bob and its fade (1 in 6 arcs fade out and back in).
    public struct RippleArc {
        var x0: CGFloat, y0: CGFloat, rr: CGFloat, angs: [CGFloat]
        var vx: CGFloat, bobA: CGFloat, bobP: CGFloat, bobPh: CGFloat
        var fades: Bool, fadeP: CGFloat, fadePh: CGFloat
    }
    /// One grass tuft: its base, its lean and the three stroke lengths.
    public struct TuftLayout { public var base: CGPoint; public var lean: CGFloat; public var lens: [CGFloat] }

    public static var rippleLayouts: [String: [RippleArc]] = [:]
    public static var tuftLayouts: [String: (tufts: [TuftLayout], gusts: [Double])] = [:]

    /// The arcs of a water area, from the rng (the same rng state always gives the same layout).
    public static func rippleLayout(_ R: CGRect, _ rng: inout PrintRNG) -> [RippleArc] {
        let rowH: CGFloat = 16, colW: CGFloat = 26
        var arcs: [RippleArc] = []
        var j = 0
        var y = R.minY + 4
        while y < R.maxY {
            var x = R.minX - (j % 2 == 0 ? 0 : colW / 2)
            while x < R.maxX {
                if !rng.chance(0.3) {
                    let rr = rng.range(7, 9.5)
                    var angs: [CGFloat] = []
                    for i in 0...6 { angs.append(CGFloat.pi * (1.15 + 0.7 * CGFloat(i) / 6)) }
                    arcs.append(RippleArc(x0: x + colW / 2, y0: y, rr: rr, angs: angs,
                                          vx: rng.range(6, 10), bobA: rng.range(1, 2), bobP: rng.range(2, 4),
                                          bobPh: rng.range(0, 2 * .pi),
                                          fades: rng.chance(1.0 / 6.0), fadeP: rng.range(3, 5), fadePh: rng.range(0, 2 * .pi)))
                }
                x += colW
            }
            y += rowH
            j += 1
        }
        return arcs
    }

    /// Water: arcs drift along the water (wrapping inside its rectangle), bob a little, and some fade. Calm.
    public static func ripples(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                        _ a: CGPoint, _ b: CGPoint) {
        let key = "\(R)|\(sy)|\(L)|\(rng.s)"
        let arcs: [RippleArc]
        if let hit = rippleLayouts[key] { arcs = hit } else {
            arcs = rippleLayout(R, &rng)
            rippleLayouts[key] = arcs
        }
        let t = CGFloat(motionTime), W = R.width
        for arc in arcs {
            if arc.fades && sin(2 * .pi * t / arc.fadeP + arc.fadePh) < -0.3 { continue }
            var u = (arc.x0 - R.minX + arc.vx * t).truncatingRemainder(dividingBy: W)
            if u < 0 { u += W }
            let cx = R.minX + u
            let cy = arc.y0 + arc.bobA * sin(2 * .pi * t / arc.bobP + arc.bobPh)
            var pts: [CGPoint] = []
            for ang in arc.angs { pts.append(pt(cx + arc.rr * cos(ang), cy + arc.rr * 0.6 * sin(ang))) }
            inkLine(&m, pts, ink: ink, layer: L, sy: sy, off: b, w: 0.9)
        }
    }

    /// Gust start times (seconds) for a meadow, from a seed: one every 8 to 12 s.
    public static func gustSchedule(seed: UInt64) -> [Double] {
        var rng = PrintRNG(printMix(seed, 0x67))
        var out: [Double] = []
        var g = Double(rng.range(3, 6))
        while g < 1200 {
            out.append(g)
            g += Double(rng.range(8, 12))
        }
        return out
    }

    /// The bend of a stem at x and time t, in radians: a slow travelling sine (wavelength 600, two waves per 10 s,
    /// 3.5 degrees at most) plus any gust front that has reached x (a bump 4.5 degrees high, moving 120 units/s).
    public static func windBend(x: CGFloat, minX: CGFloat, t: Double, gusts: [Double]) -> CGFloat {
        let T = CGFloat(t)
        var bend = (3.5 * CGFloat.pi / 180) * sin(2 * .pi * (x / 600 - 0.2 * T))
        for g in gusts where t >= g && t - g < 12 {
            let front = minX + CGFloat(t - g) * 120
            let d = (x - front) / 150
            bend += (4.5 * CGFloat.pi / 180) * exp(-d * d)
        }
        return bend
    }

    /// Grass: Emberley tufts (the layout is cached; each frame bends them with the wind). The base stays planted.
    public static func grassTufts(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                           _ a: CGPoint, _ b: CGPoint) {
        let key = "\(R)|\(sy)|\(L)|\(rng.s)"
        let layout: (tufts: [TuftLayout], gusts: [Double])
        if let hit = tuftLayouts[key] { layout = hit } else {
            var tufts: [TuftLayout] = []
            let cell: CGFloat = 150
            var cy = R.minY
            while cy < R.maxY {
                var cx = R.minX
                while cx < R.maxX {
                    if rng.chance(0.6) {
                        let x0 = cx + rng.range(0, cell), y0 = cy + rng.range(0, cell)
                        let n = 6 + Int(rng.next() * 9)
                        for _ in 0..<n {
                            let bx = x0 + rng.range(-40, 40), by = y0 + rng.range(-24, 24)
                            let h = rng.range(6, 10), lean = rng.range(-0.22, 0.22)
                            let l0 = h * rng.range(0.7, 0.9), l2 = h * rng.range(0.7, 0.9)
                            tufts.append(TuftLayout(base: pt(bx, by), lean: lean, lens: [l0, h, l2]))
                        }
                    }
                    cx += cell
                }
                cy += cell
            }
            layout = (tufts, gustSchedule(seed: rng.s ^ 0x9e37))
            tuftLayouts[key] = layout
        }
        let spreads: [CGFloat] = [-0.42, 0, 0.42]
        let t = motionTime
        for tuft in layout.tufts {
            let bend = windBend(x: tuft.base.x, minX: R.minX, t: t, gusts: layout.gusts)
            for i in 0..<3 {
                let ang = -CGFloat.pi / 2 + spreads[i] + tuft.lean + bend
                let len = tuft.lens[i]
                let tip = pt(tuft.base.x + cos(ang) * len, tuft.base.y + sin(ang) * len)
                inkLine(&m, [tuft.base, tip], ink: ink, layer: L, sy: sy, off: b, w: 0.9)
            }
        }
    }

    // MARK: trunks and roofs

    /// Bark: vertical wavy lines, a few finger-widths apart, with an occasional knot oval.
    public static func bark(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                     _ a: CGPoint, _ b: CGPoint) {
        // Phase 2b: fewer lines, thinner and lower in contrast than Phase 2a (which was too dense and dark)
        var x = R.minX + 8
        while x < R.maxX - 4 {
            let ph = rng.range(0, 6.28), amp = rng.range(0.6, 1.2)
            var pts: [CGPoint] = []
            var y = R.minY
            while y <= R.maxY {
                pts.append(pt(x + amp * sin(y * 0.06 + ph), y))
                y += 14
            }
            inkLine(&m, pts, ink: ink, layer: L, sy: sy, off: b, w: 0.45)
            if rng.chance(0.06) {
                let ky = rng.range(R.minY + 10, R.maxY - 10)
                m.append(M(ovalP(x, ky, 2.6, 4.2), fill: nil, stroke: ink, layer: L, sortY: sy, line: 0.7))
            }
            x += 17 * rng.range(0.8, 1.25)
        }
    }

    /// Thatch: rows of short downward strokes. The caller draws the straw base and clips to the roof.
    public static func thatch(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ ink: Ink, _ sy: CGFloat, _ rng: inout PrintRNG,
                       _ a: CGPoint, _ b: CGPoint) {
        let rowH: CGFloat = 12
        var j = 0
        var y = R.minY
        while y < R.maxY {
            var x = R.minX - (j % 2 == 0 ? 0 : 4.5)
            while x < R.maxX {
                let len = rng.range(7, 10), lean = rng.range(-1.2, 1.2)
                if !rng.chance(0.2) {
                    inkLine(&m, [pt(x, y), pt(x + lean, y + len)], ink: ink, layer: L, sy: sy, off: b, w: 0.8)
                }
                x += 9 * rng.range(0.85, 1.15)
            }
            y += rowH
            j += 1
        }
    }

    // MARK: organic swatches (headless: --printshop-swatches-organic <out.png>)

    /// The organic swatch sheet: each organic pattern on its pale base; rows are patterns, columns are middle seed 1, middle
    /// seed 2, close seed 1, close seed 2. The cells run at the still's own pixels per unit (middle 1.07, close 3.2), so the
    /// motifs print at the size they do in a the host still. Returns false if the file cannot be written.
    public static func writeSwatchesOrganic(to path: String) -> Bool {
        let cellW = 320, cellH = 336, gap = 8, labelW = 300, headH = 56
        let patterns = PrintPattern.allCases.filter { $0.family == "organic" }
        let W = labelW + 4 * (cellW + gap), H = headH + patterns.count * (cellH + gap)
        guard let sheet = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        sheet.setFillColor(Ink.paper.cg)
        sheet.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let surface = CGRect(x: -100, y: -200, width: 1200, height: 1100)
        let shots = [Camera(cx: 500, cy: 320, w: 300), Camera(cx: 250, cy: 170, w: 100)]
        for (row, p) in patterns.enumerated() {
            for (col, spec) in [(0, (0, 1)), (1, (0, 2)), (2, (1, 1)), (3, (1, 2))] as [(Int, (Int, UInt64))] {
                let cam = shots[spec.0]
                var marks: [Mark] = [M(rectP(surface.minX, surface.minY, surface.width, surface.height), fill: organicBase(p),
                                        stroke: nil, layer: 1, sortY: -1e6)]
                marks += organicPrint(p, rect: surface, sy: 1800, layer: 1, ink: organicInk(p), seed: spec.1)
                guard let ctx = makeBitmap(width: cellW, height: cellH, aa: true) else { return false }
                render(ctx, size: CGSize(width: cellW, height: cellH), cam: cam, marks: marks,
                       opts: RenderOptions(stage: 9, palette: .fourInk, aa: true))
                guard let img = ctx.makeImage() else { return false }
                let x = labelW + col * (cellW + gap)
                let y = H - headH - (row + 1) * (cellH + gap) + gap
                sheet.draw(img, in: CGRect(x: x, y: y, width: cellW, height: cellH))
            }
        }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: sheet, flipped: false)
        let title: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 20, weight: .semibold), .foregroundColor: NSColor(cgColor: Ink.plum.cg)!]
        let small: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 16), .foregroundColor: NSColor(cgColor: Ink.plum.cg)!]
        NSAttributedString(string: "Printshop, Phase 2a organic: middle shot (seeds 1, 2) and close shot (seeds 1, 2)", attributes: title)
            .draw(at: NSPoint(x: 12, y: H - 36))
        for (row, p) in patterns.enumerated() {
            let y = H - headH - (row + 1) * (cellH + gap) + gap + cellH / 2
            NSAttributedString(string: p.label, attributes: title).draw(at: NSPoint(x: 12, y: y + 8))
            NSAttributedString(string: "family: organic", attributes: small).draw(at: NSPoint(x: 12, y: y - 20))
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let out = sheet.makeImage() else { return false }
        writePNG(out, to: path)
        return true
    }
}
