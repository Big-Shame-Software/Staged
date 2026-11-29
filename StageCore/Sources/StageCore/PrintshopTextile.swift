import AppKit
import CoreGraphics
import Foundation

// MARK: - Textile family (Phase 2b): lattices and bands of Emberley motifs, with the block-print wobble of the other families.
//
// Diaper (a half-drop lattice of a motif), stripes (bands, with an optional pin line), border (a running band of small motifs),
// fringe (short strokes), ermine (three-tail spots on a pale ground), candy (diagonal stripes on a pale ground), icing (a
// scalloped band with dots) and gumdrops (scattered dots in several inks). Each print is marks in Ink, deterministic from
// its seed, and clipped to its surface (and to a path when one is given). the host only so far; the lead never calls these.

extension Printshop {
    /// Ink names used by printshop/words.tsv.
    public static let inkNames: [String: Ink] = [
        "paper": .paper, "plum": .plum, "red": .red, "blue": .blue, "green": .green, "ochre": .ochre, "grey": .grey,
        "purple": .purple, "meadow": .meadow, "earth": .earth, "sky": .sky, "stone": .stone, "wood": .wood,
        "tuft": .tuft, "sand": .sand, "umber": .umber,
    ]

    public static func inkNamed(_ s: String) -> Ink? { inkNames[s] }

    /// The default textile ink of a pattern, used when the knobs name none.
    public static func defaultTextileInk(_ p: PrintPattern) -> Ink {
        switch p {
        case .candy, .icing: return .red
        case .diaper, .ermine, .border, .fringe: return .plum
        case .stripes: return .plum
        case .gumdrops: return .red
        default: return .plum
        }
    }

    // MARK: entry points

    /// A textile print on its own surface, on `layer`, clipped to `rect` (and to `clipPath` when given). Used by the rooms and
    /// the cast; `minScale` drops the print below that scale (the overview), as for the organic prints.
    public static func textilePrint(_ p: PrintPattern, rect: CGRect, sy: CGFloat, layer: Int, knobs: PrintKnobs = PrintKnobs(),
                             clipPath: CGPath? = nil, minScale: CGFloat = 0, seed: UInt64 = 1) -> [Mark] {
        let knobs = knobs.clamped()   // FIXES-1: no zero scale or density reaches a generator
        let r = SurfaceRequest(kind: .ground, rect: rect, words: [p.rawValue, knobs.motif], seed: seed, time: 0, sortY: sy)
        var rng = PrintRNG(printMix(printMix(r.seed, key(r)), 0x53))
        let a = pt(rng.range(-1.5, 1.5), rng.range(-1.5, 1.5))
        let b = pt(rng.range(-1.5, 1.5), rng.range(-1.5, 1.5))
        var m: [Mark] = []
        textile(&m, p, rect, layer: layer, knobs, sy: sy, &rng, a, b)
        return m.map { mk -> Mark in
            var k = mk
            k.clip = rect
            k.clipPath = clipPath
            k.minScale = minScale
            return k
        }
    }

    /// A textile pattern in the surface generator (Printshop.generate calls this for the textile cases).
    public static func textile(_ m: inout [Mark], _ p: PrintPattern, _ R: CGRect, layer L: Int, _ k: PrintKnobs, sy: CGFloat,
                        _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let inks = k.inks.isEmpty ? [defaultTextileInk(p)] : k.inks
        switch p {
        case .diaper:
            diaper(&m, R, L, inks, k, sy, &rng, a)
        case .stripes:
            stripes(&m, R, L, inks, k, sy, &rng, a)
        case .border:
            border(&m, R, L, inks, k, sy, &rng, a, b)
        case .fringe:
            fringe(&m, R, L, inks, k, sy, &rng, a)
        case .ermine:
            m.append(M(rectP(R.minX, R.minY, R.width, R.height), fill: .paper, stroke: nil, layer: L, sortY: sy))
            ermine(&m, R, L, inks, k, sy, &rng, a)
        case .candy:
            m.append(M(rectP(R.minX, R.minY, R.width, R.height), fill: .paper, stroke: nil, layer: L, sortY: sy))
            candy(&m, R, L, inks, k, sy, &rng, a)
        case .icing:
            icing(&m, R, L, inks, k, sy, &rng, a)
        case .gumdrops:
            gumdrops(&m, R, L, inks, k, sy, &rng, a)
        default:
            break
        }
    }

    /// A running border along a polyline (or around a closed one): small motifs every `step`, each `size` across. Used for
    /// rug rings, the carpet's edges and hems. The motif is the knob's motif (dots, triangles or scallops).
    public static func borderPrint(_ pts: [CGPoint], closed: Bool, motif: String, ink: Ink, size: CGFloat, step: CGFloat,
                            layer: Int, sy: CGFloat, clip: CGRect, clipPath: CGPath? = nil, minScale: CGFloat = 0,
                            seed: UInt64 = 1) -> [Mark] {
        let r = SurfaceRequest(kind: .ground, rect: clip, words: ["border", motif], seed: seed, time: 0, sortY: sy)
        var rng = PrintRNG(printMix(printMix(r.seed, key(r)), 0x54))
        let a = pt(rng.range(-1.2, 1.2), rng.range(-1.2, 1.2))
        var m: [Mark] = []
        for c in alongPolyline(pts, closed: closed, step: step) {
            for poly in motifPolys(motif, c, size / 2) { dab(&m, poly, ink: ink, layer: layer, sy: sy, off: a, rng: &rng) }
        }
        return m.map { mk -> Mark in
            var k = mk
            k.clip = clip
            k.clipPath = clipPath
            k.minScale = minScale
            return k
        }
    }

    // MARK: motifs (all in unit s = half the motif's width)

    /// The polygons of one motif centred on c. Filled with the motif ink; the stems and petals are thin polygons.
    public static func motifPolys(_ name: String, _ c: CGPoint, _ s: CGFloat) -> [[CGPoint]] {
        switch name {
        case "fleur":
            return [rectPts(c.x - 0.16 * s, c.y - 0.9 * s, 0.32 * s, 1.8 * s),                 // the stem
                    ellipsePts(c.x, c.y - 1.0 * s, 0.36 * s, 0.8 * s, 7),                      // the middle petal
                    ellipsePts(c.x - 0.62 * s, c.y - 0.2 * s, 0.26 * s, 0.55 * s, 6),          // the side petals
                    ellipsePts(c.x + 0.62 * s, c.y - 0.2 * s, 0.26 * s, 0.55 * s, 6)]
        case "quatrefoil":
            return [ellipsePts(c.x, c.y - 0.5 * s, 0.42 * s, 0.42 * s, 6), ellipsePts(c.x + 0.5 * s, c.y, 0.42 * s, 0.42 * s, 6),
                    ellipsePts(c.x, c.y + 0.5 * s, 0.42 * s, 0.42 * s, 6), ellipsePts(c.x - 0.5 * s, c.y, 0.42 * s, 0.42 * s, 6)]
        case "star":
            return [(0..<10).map { i -> CGPoint in
                let r = i % 2 == 0 ? s : 0.42 * s
                let t = -CGFloat.pi / 2 + CGFloat(i) * CGFloat.pi / 5
                return pt(c.x + r * cos(t), c.y + r * sin(t))
            }]
        case "flower":
            var out: [[CGPoint]] = [ellipsePts(c.x, c.y, 0.3 * s, 0.3 * s, 6)]                // the centre dot
            for i in 0..<5 {
                let t = -CGFloat.pi / 2 + CGFloat(i) * 2 * CGFloat.pi / 5
                out.append(ellipsePts(c.x + 0.62 * s * cos(t), c.y + 0.62 * s * sin(t), 0.28 * s, 0.28 * s, 6))
            }
            return out
        case "triangles":
            return [[pt(c.x - s, c.y + s * 0.8), pt(c.x + s, c.y + s * 0.8), pt(c.x, c.y - s * 0.8)]]
        case "scallops":
            // a half-disc hanging below its centre line, flat edge on top
            return [(0...8).map { i -> CGPoint in
                let t = CGFloat.pi * CGFloat(i) / 8
                return pt(c.x - s * cos(t), c.y + s * 0.8 * sin(t) - s * 0.3)
            }]
        default:
            return [ellipsePts(c.x, c.y, 0.5 * s, 0.5 * s, 7)]                          // dots
        }
    }

    /// Three-tail spot (ermine): a round body with three short tails pointing out at 120 degrees.
    public static func ermineSpotPolys(_ c: CGPoint, _ s: CGFloat) -> [[CGPoint]] {
        var out: [[CGPoint]] = [ellipsePts(c.x, c.y, 0.6 * s, 0.6 * s, 6)]
        for i in 0..<3 {
            let t = -CGFloat.pi / 2 + CGFloat(i) * 2 * CGFloat.pi / 3
            let d = pt(cos(t), sin(t)), n = pt(-d.y, d.x)
            let b1 = pt(c.x + d.x * 0.4 * s + n.x * 0.3 * s, c.y + d.y * 0.4 * s + n.y * 0.3 * s)
            let b2 = pt(c.x + d.x * 0.4 * s - n.x * 0.3 * s, c.y + d.y * 0.4 * s - n.y * 0.3 * s)
            let tip = pt(c.x + d.x * 1.9 * s, c.y + d.y * 1.9 * s)
            out.append([b1, tip, b2])
        }
        return out
    }

    /// Points along a polyline (or round a closed one), one every `step`, starting half a step in.
    public static func alongPolyline(_ pts: [CGPoint], closed: Bool, step: CGFloat) -> [CGPoint] {
        guard pts.count > 1, step > 0 else { return [] }
        let path = closed ? pts + [pts[0]] : pts
        var out: [CGPoint] = []
        var carry = step / 2
        for i in 0..<(path.count - 1) {
            let a = path[i], b = path[i + 1]
            let len = hypot(b.x - a.x, b.y - a.y)
            if len == 0 { continue }
            var d = carry
            while d <= len {
                let t = d / len
                out.append(pt(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t))
                d += step
            }
            carry = d - len
        }
        return out
    }

    // MARK: the patterns

    /// Half-drop lattice: a motif in each cell, every other row shifted half a cell.
    public static func diaper(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                       _ rng: inout PrintRNG, _ a: CGPoint) {
        let cell = 30 * k.scale / k.density
        let s = cell * 0.17
        var j = 0
        var y = R.minY
        while y < R.maxY + cell {
            var x = R.minX - cell + (j % 2 == 0 ? 0 : cell / 2)
            while x < R.maxX + cell {
                let c = pt(x + rng.range(-0.5, 0.5), y + rng.range(-0.5, 0.5))
                for poly in motifPolys(k.motif, c, s) { dab(&m, poly, ink: inks[0], layer: L, sy: sy, off: a, rng: &rng) }
                x += cell
            }
            y += cell * 0.5
            j += 1
        }
    }

    /// Bands of two widths (wide, narrow), each a block-printed stamp. Motif "pin" adds a thin pin line down each wide band.
    public static func stripes(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                        _ rng: inout PrintRNG, _ a: CGPoint) {
        let wide = 26 * k.scale / k.density, narrow = 9 * k.scale / k.density, gap = 5 * k.scale / k.density
        var x = R.minX
        var isWide = true
        while x < R.maxX {
            let w = isWide ? wide : narrow
            stamp(&m, rectPts(x, R.minY, w, R.height), ink: inks[0], layer: L, sy: sy, off: a, rng: &rng, k: k)
            if isWide && k.motif == "pin" {
                let pinInk = inks.count > 1 ? inks[1] : Ink.paper
                inkLine(&m, [pt(x + w / 2, R.minY), pt(x + w / 2, R.maxY)], ink: pinInk, layer: L, sy: sy, off: a, w: 0.6)
            }
            x += w + gap
            isWide.toggle()
        }
    }

    /// A running band of small motifs along the middle of the surface, with a rule along each side.
    public static func border(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                       _ rng: inout PrintRNG, _ a: CGPoint, _ b: CGPoint) {
        let h = min(R.height * 0.6, 8 * k.scale)
        let step = h * 1.6 / k.density
        inkLine(&m, [pt(R.minX, R.minY + 0.5), pt(R.maxX, R.minY + 0.5)], ink: inks[0], layer: L, sy: sy, off: b, w: 0.5)
        inkLine(&m, [pt(R.minX, R.maxY - 0.5), pt(R.maxX, R.maxY - 0.5)], ink: inks[0], layer: L, sy: sy, off: b, w: 0.5)
        var x = R.minX + step / 2
        while x < R.maxX {
            for poly in motifPolys(k.motif, pt(x, R.midY), h / 2) { dab(&m, poly, ink: inks[0], layer: L, sy: sy, off: a, rng: &rng) }
            x += step
        }
    }

    /// Short parallel strokes down a strip (a fringe along a hem or a banner's foot).
    public static func fringe(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                       _ rng: inout PrintRNG, _ a: CGPoint) {
        let sp = 3.2 * k.scale / k.density
        var x = R.minX + sp / 2
        while x < R.maxX {
            let lean = rng.range(-0.8, 0.8) * k.scale
            inkLine(&m, [pt(x, R.minY), pt(x + lean, R.maxY)], ink: inks[0], layer: L, sy: sy, off: a, w: 0.9)
            x += sp * rng.range(0.8, 1.2)
        }
    }

    /// Three-tail spots on a half-drop lattice, on the pale ground the caller has drawn.
    public static func ermine(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                       _ rng: inout PrintRNG, _ a: CGPoint) {
        let cell = 12 * k.scale / k.density
        let s = cell * 0.22
        var j = 0
        var y = R.minY
        while y < R.maxY + cell {
            var x = R.minX - cell + (j % 2 == 0 ? 0 : cell / 2)
            while x < R.maxX + cell {
                for poly in ermineSpotPolys(pt(x + rng.range(-0.4, 0.4), y + rng.range(-0.4, 0.4)), s) {
                    dab(&m, poly, ink: inks[0], layer: L, sy: sy, off: a, rng: &rng)
                }
                x += cell
            }
            y += cell * 0.5
            j += 1
        }
    }

    /// Wide diagonal stripes (45 degrees), alternating ink and the pale ground.
    public static func candy(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                      _ rng: inout PrintRNG, _ a: CGPoint) {
        let w = 12 * k.scale / k.density, H = R.height
        var x0 = R.minX - H
        var i = 0
        while x0 < R.maxX {
            if i % 2 == 0 {
                let poly = [pt(x0, R.minY), pt(x0 + w, R.minY), pt(x0 + w + H, R.maxY), pt(x0 + H, R.maxY)]
                stamp(&m, poly, ink: inks[0], layer: L, sy: sy, off: a, rng: &rng, k: k)
            }
            x0 += w
            i += 1
        }
    }

    /// A scalloped band along the top of the surface, one scallop per step, with a dot in each (the second ink, or paper).
    public static func icing(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                      _ rng: inout PrintRNG, _ a: CGPoint) {
        let rx = 5 * k.scale / k.density
        let n = max(1, Int((R.width / (2 * rx)).rounded()))
        let step = R.width / CGFloat(n)
        let ry = R.height * 0.4
        let dotInk = inks.count > 1 ? inks[1] : Ink.paper
        for i in 0..<n {
            let cx = R.minX + step * (CGFloat(i) + 0.5)
            var poly: [CGPoint] = []
            for j in 0...8 {
                let t = CGFloat.pi * CGFloat(j) / 8
                poly.append(pt(cx - step / 2 * cos(t), R.minY + ry * sin(t)))
            }
            stamp(&m, poly, ink: inks[0], layer: L, sy: sy, off: a, rng: &rng, k: k)
            dab(&m, ellipsePts(cx, R.minY + ry * 0.4, ry * 0.16, ry * 0.16, 6), ink: dotInk, layer: L, sy: sy, off: a, rng: &rng)
        }
    }

    /// Small round dots scattered over the surface, the inks in turn.
    public static func gumdrops(_ m: inout [Mark], _ R: CGRect, _ L: Int, _ inks: [Ink], _ k: PrintKnobs, _ sy: CGFloat,
                         _ rng: inout PrintRNG, _ a: CGPoint) {
        let n = max(1, Int(R.width * R.height / 500 * k.density))
        for i in 0..<n {
            let c = pt(R.minX + rng.range(0, R.width), R.minY + rng.range(0, R.height))
            let r = rng.range(2.0, 3.2) * k.scale
            dab(&m, ellipsePts(c.x, c.y, r, r * 0.9, 7), ink: inks[i % inks.count], layer: L, sy: sy, off: a, rng: &rng)
        }
    }

    // MARK: checks (headless: --printshop-check)

    /// The Phase 1 words keep their Phase 1 answers, and the banned words choose nothing. Returns the failures (empty = pass).
    public static func checkWords() -> [String] {
        var fails: [String] = []
        func expect(_ words: [String], _ pattern: PrintPattern, irr: CGFloat, wear: CGFloat) {
            guard let (p, k) = choose(words) else { fails.append("\(words): chose nothing"); return }
            if p != pattern || k.irregularity != irr || k.wear != wear || k.scale != 1 {
                fails.append("\(words): got \(p.rawValue) irr \(k.irregularity) wear \(k.wear) scale \(k.scale)")
            }
        }
        expect(["dressed", "stone"], .ashlar, irr: 0.08, wear: 0)
        expect(["rough", "stone"], .rubble, irr: 0.9, wear: 0)
        expect(["old", "planks"], .planks, irr: 0.35, wear: 0.8)
        expect(["timber", "framing"], .framing, irr: 0.35, wear: 0)
        expect(["flagstones"], .flags, irr: 0.35, wear: 0)
        expect(["herringbone"], .herringbone, irr: 0.35, wear: 0)
        expect(["stone"], .ashlar, irr: 0.35, wear: 0)
        for banned in ["road", "gull", "boat"] where choose([banned, "stone"]) != nil {
            fails.append("\(banned): a banned word chose a print")
        }
        return fails
    }

    // MARK: textile swatches (headless: --printshop-swatches-textile <out.png>)

    /// The textile swatch sheet: every textile pattern (and each motif) at the middle and close shots, seeds 1 and 2. Rows
    /// are patterns; the columns are middle seed 1, middle seed 2, close seed 1, close seed 2. Returns false if the file
    /// cannot be written.
    public static func writeSwatchesTextile(to path: String) -> Bool {
        let cellW = 320, cellH = 336, gap = 8, labelW = 300, headH = 56
        let rows: [(String, PrintPattern, PrintKnobs)] = [
            ("diaper: fleur", .diaper, knobs(motif: "fleur", inks: [.ochre])),
            ("diaper: quatrefoil", .diaper, knobs(motif: "quatrefoil", inks: [.ochre])),
            ("diaper: star (gown)", .diaper, knobs(motif: "star", scale: 0.5, inks: [.purple])),
            ("diaper: flower", .diaper, knobs(motif: "flower", inks: [.ochre])),
            ("stripes (two widths)", .stripes, knobs(inks: [.ochre])),
            ("stripes with pin line", .stripes, knobs(motif: "pin", inks: [.red, .paper])),
            ("border: dots", .border, knobs(motif: "dots", scale: 1.6, inks: [.plum])),
            ("border: triangles", .border, knobs(motif: "triangles", scale: 1.6, inks: [.ochre])),
            ("border: scallops", .border, knobs(motif: "scallops", scale: 1.6, inks: [.red])),
            ("fringe", .fringe, knobs(scale: 1.6, inks: [.ochre])),
            ("ermine (king)", .ermine, knobs(inks: [.plum])),
            ("candy (sweet house)", .candy, knobs(inks: [.red])),
            ("icing (scalloped band)", .icing, knobs(scale: 1.6, inks: [.red, .paper])),
            ("gumdrops", .gumdrops, knobs(inks: [.red, .blue, .ochre, .green])),
        ]
        let W = labelW + 4 * (cellW + gap), H = headH + rows.count * (cellH + gap)
        guard let sheet = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: 0,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
        sheet.setFillColor(Ink.paper.cg)
        sheet.fill(CGRect(x: 0, y: 0, width: W, height: H))
        let surface = CGRect(x: -100, y: -200, width: 1200, height: 1100)
        let shots = [Camera(cx: 500, cy: 320, w: 300), Camera(cx: 250, cy: 170, w: 100)]
        // the band patterns are strips, so they get a strip in the view (the surface is the same width)
        let band = CGRect(x: -100, y: 170, width: 1200, height: 50)
        for (row, spec) in rows.enumerated() {
            let area = [.border, .fringe, .icing].contains(spec.1) ? band : surface
            for (col, sh) in [(0, (0, 1)), (1, (0, 2)), (2, (1, 1)), (3, (1, 2))] as [(Int, (Int, UInt64))] {
                let cam = shots[sh.0]
                var marks: [Mark] = [M(rectP(surface.minX, surface.minY, surface.width, surface.height), fill: .paper,
                                        stroke: nil, layer: 1, sortY: -1e6)]
                let req = SurfaceRequest(kind: .ground, rect: area, words: [spec.1.rawValue], seed: sh.1, time: 0, sortY: 1800)
                var rng = PrintRNG(printMix(printMix(req.seed, key(req)), 0x55))
                let a = pt(rng.range(-1.5, 1.5), rng.range(-1.5, 1.5)), bb = pt(rng.range(-1.5, 1.5), rng.range(-1.5, 1.5))
                var m: [Mark] = []
                textile(&m, spec.1, area, layer: 1, spec.2, sy: 1800, &rng, a, bb)
                marks += m.map { mk -> Mark in var k = mk; k.clip = area; return k }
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
        NSAttributedString(string: "Printshop, Phase 2b textile: middle shot (seeds 1, 2) and close shot (seeds 1, 2)", attributes: title)
            .draw(at: NSPoint(x: 12, y: H - 36))
        for (row, spec) in rows.enumerated() {
            let y = H - headH - (row + 1) * (cellH + gap) + gap + cellH / 2
            NSAttributedString(string: spec.0, attributes: title).draw(at: NSPoint(x: 12, y: y + 8))
            NSAttributedString(string: "family: textile", attributes: small).draw(at: NSPoint(x: 12, y: y - 20))
        }
        NSGraphicsContext.restoreGraphicsState()
        guard let out = sheet.makeImage() else { return false }
        writePNG(out, to: path)
        return true
    }

    /// Knobs for a swatch or a print written in code.
    public static func knobs(motif: String = "star", scale: CGFloat = 1, density: CGFloat = 1, inks: [Ink] = []) -> PrintKnobs {
        var k = PrintKnobs()
        k.motif = motif
        k.scale = scale
        k.density = density
        k.inks = inks
        return k.clamped()
    }
}
