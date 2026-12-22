import CoreGraphics
import Foundation

// Drawing a house-style recipe (house-recipe/1, D-0027) as HouseStyle draws it. The reference is HouseStyle's
// render.py, which draws the step strips Staged's golden tests compare with (Tests/house/): the same placed-piece
// transform, the same colours, the same order. Drawing is in two halves so the rig (A3) can move marks before they
// are drawn: `marks` works out every mark in canvas units, `draw` paints them into a context whose user space is the
// recipe's canvas (y down).

/// Which of the house colour rules to apply (D-0028). `.scene` is the look in a scene, and the one `staging/2` reels
/// use (HouseStyle D-0097): far parts darker, no shading for touching. `.strip` is HouseStyle's drawing sheets (its
/// step strips, render.py), which also shade a piece touching an earlier one of its colour to show the build; the
/// golden tests compare it with those sheets.
public struct HouseLook: Equatable {
    /// A coloured piece touching or lying on an earlier piece shown in the same colour is drawn at 72%.
    public var shadeTouching: Bool
    /// Pieces on a `*-far` part are drawn at 72%.
    public var farParts: Bool
    /// The outline round each coloured filled piece, in device pixels (it doesn't scale with the drawing).
    public var outlinePixels: CGFloat
    /// A stroked piece is never thinner than this, in canvas units.
    public var minStroke: CGFloat
    /// When set, a stroke's width is drawn at this many device pixels per unit of its width, whatever the zoom
    /// (HouseStyle's scenes keep their 2× strokes in a close camera shot); otherwise it scales with the drawing.
    public var strokePixelsPerUnit: CGFloat? = nil
    /// The output's device pixels over the pixels the look is written for: the outlines, the head's pens and
    /// `strokePixelsPerUnit` are all multiplied by it. 1 draws as HouseStyle does; a smaller picture uses less.
    public var pixelScale: CGFloat = 1

    public init(shadeTouching: Bool, farParts: Bool, outlinePixels: CGFloat, minStroke: CGFloat = 4) {
        self.shadeTouching = shadeTouching; self.farParts = farParts
        self.outlinePixels = outlinePixels; self.minStroke = minStroke
    }
    /// render.py's step strips, the golden reference: outline 1.6 px at its 2× output.
    public static let strip = HouseLook(shadeTouching: true, farParts: false, outlinePixels: 3.2)
    /// A scene, and every `staging/2` reel: far parts darker, outline 1.4 px at HouseStyle's 2× output.
    public static let scene = HouseLook(shadeTouching: false, farParts: true, outlinePixels: 2.8)
    /// A whole HouseStyle frame (HouseScene): the scene look, its strokes kept at 2 device pixels a unit in a close
    /// shot as compose.py's non-scaling strokes are.
    public static let sceneFrame: HouseLook = {
        var l = HouseLook.scene
        l.strokePixelsPerUnit = 2
        return l
    }()
}

/// One mark ready to paint, in canvas units.
public struct HouseMark {
    public enum Paint: Equatable {
        /// A filled shape, with an outline of `outline` (device pixels) in `edge` when it has one.
        case fill(HouseRGB, edge: HouseRGB?)
        /// A stroke `width` canvas units wide, round caps and joins.
        case stroke(HouseRGB, width: CGFloat)
        /// A mark of the house head: filled in `fill` if any, then stroked in `stroke` if any, `pixels` device pixels
        /// wide whatever the scale (HouseStyle's non-scaling strokes). `round` gives round joins and caps; otherwise
        /// mitred joins (SVG's limit of 4) and butt caps, as SVG's defaults.
        case pen(fill: HouseRGB?, stroke: HouseRGB?, pixels: CGFloat, round: Bool)
        /// A scene's line `width` user units wide (it scales with the camera), SVG's butt caps and mitred joins.
        case worldStroke(HouseRGB, width: CGFloat)
        /// A scene's shape filled, then stroked `width` user units wide (rain, snow).
        case worldPen(fill: HouseRGB, stroke: HouseRGB, width: CGFloat)
    }
    public let path: CGPath
    public let paint: Paint
    public let part: String
    /// The placed piece it came from (`step`, index in the step's `add`), or nil for the house head.
    public let source: (step: Int, index: Int)?
    /// Only what falls inside this shape is painted (a limb split at its elbow or knee, HouseRig).
    public var clip: CGPath? = nil

    public init(path: CGPath, paint: Paint, part: String, source: (step: Int, index: Int)?, clip: CGPath? = nil) {
        self.path = path; self.paint = paint; self.part = part; self.source = source; self.clip = clip
    }
}

public enum HouseRecipeDraw {
    /// The parts the house head replaces on a person (HouseStyle D-0047).
    public static let faceParts: Set<String> = ["face", "hair", "hair-back", "hat"]
    /// The house head's skins (HouseStyle front_head.py).
    public static let skins: [String: HouseRGB] = [
        "skin1": HouseRGB(hex: "#f6dcc0")!, "skin2": HouseRGB(hex: "#e8b98c")!, "skin3": HouseRGB(hex: "#c98b5b")!,
        "skin4": HouseRGB(hex: "#9a6038")!, "skin5": HouseRGB(hex: "#5c3a22")!,
    ]
    /// A child's house head is this much bigger, growing up from the neck (HouseStyle D-0048).
    public static let childHead: CGFloat = 1.25

    // MARK: which pieces

    /// The placed pieces of the finished drawing, in step order: every build step, and the variant steps whose label
    /// is in `variants`. Each comes with its step and index.
    public static func placements(_ r: HouseRecipe, variants: Set<String> = []) -> [(step: Int, index: Int, add: HousePlacement)] {
        var out: [(Int, Int, HousePlacement)] = []
        for (si, s) in r.steps.enumerated() where !s.variant || variants.contains(s.label) {
            for (ai, a) in s.add.enumerated() { out.append((si, ai, a)) }
        }
        return out.map { (step: $0.0, index: $0.1, add: $0.2) }
    }

    /// Drawing order: hair behind the head first, then legs and feet and a vehicle's far wheels (FORMAT-2 §15.3) (behind garments, HouseStyle D-0086), then the
    /// rest, then the near arm over the body and its garments (HouseStyle D-0126), each group in the order drawn.
    static func rank(_ part: String) -> Int {
        switch part {
        case "hair-back": return 0
        case "leg-near", "leg-far", "foot-near", "foot-far", "wheel-far": return 1
        case "arm-near", "garment-arm-near", "hand-near": return 3
        default: return 2
        }
    }

    // MARK: geometry (render.py's path_box and bbox, which the shade rule measures with)

    /// The part of the 100 by 100 box a piece's path covers. As in render.py, only paths of absolute straight
    /// segments are measured; curves, arcs and relative commands count as the whole box.
    public static func pathBox(_ p: HousePiece) -> CGRect { p.box }

    static let token = try! NSRegularExpression(pattern: "[A-Za-z]|-?\\d*\\.?\\d+(?:e-?\\d+)?")

    static func pathBox(_ d: String, fill: Bool, strokeWidth: CGFloat) -> CGRect {
        let whole = CGRect(x: 0, y: 0, width: 100, height: 100)
        let noE = d.replacingOccurrences(of: "e", with: "")
        if noE.range(of: "[a-zACSQT]", options: .regularExpression) != nil { return whole }
        var xs: [CGFloat] = [], ys: [CGFloat] = [], cmd: Character? = nil, nums: [CGFloat] = []
        for m in token.matches(in: d, range: NSRange(d.startIndex..., in: d)) {
            let tok = String(d[Range(m.range, in: d)!])
            if tok.count == 1, let c = tok.first, c.isLetter { cmd = Character(c.uppercased()); continue }
            guard let v = Double(tok) else { continue }
            nums.append(CGFloat(v))
            switch cmd {
            case "H": xs.append(nums.removeLast())
            case "V": ys.append(nums.removeLast())
            case "M", "L":
                if nums.count == 2 { xs.append(nums[0]); ys.append(nums[1]); nums = [] }
            default: break
            }
        }
        guard let x0 = xs.min(), let x1 = xs.max(), let y0 = ys.min(), let y1 = ys.max() else { return whole }
        let pad = fill ? 0 : strokeWidth / 2
        let l = max(0, x0 - pad), t = max(0, y0 - pad), rr = min(100, x1 + pad), b = min(100, y1 + pad)
        return CGRect(x: l, y: t, width: rr - l, height: b - t)
    }

    /// The canvas box a placed piece's ink covers after its turn (render.py's bbox).
    public static func box(_ a: HousePlacement, in r: HouseRecipe) -> CGRect {
        let pb = r.pieces[a.piece]?.box ?? CGRect(x: 0, y: 0, width: 100, height: 100)
        let pts = [CGPoint(x: pb.minX, y: pb.minY), CGPoint(x: pb.maxX, y: pb.minY),
                   CGPoint(x: pb.maxX, y: pb.maxY), CGPoint(x: pb.minX, y: pb.maxY)].map { $0.applying(a.transform) }
        let xs = pts.map(\.x), ys = pts.map(\.y)
        return CGRect(x: xs.min()!, y: ys.min()!, width: xs.max()! - xs.min()!, height: ys.max()! - ys.min()!)
    }

    /// The drawing's ink box down to the ground line (render.py's extent): every step when `everything`, else the
    /// finished drawing's build steps.
    public static func extent(_ r: HouseRecipe, everything: Bool = true) -> CGRect {
        let adds = r.steps.filter { everything || !$0.variant }.flatMap(\.add)
        guard !adds.isEmpty else { return CGRect(x: 0, y: 0, width: r.canvas.width, height: r.ground) }
        var u = adds.map { box($0, in: r) }.reduce(CGRect.null) { $0.union($1) }
        if u.maxY < r.ground { u.size.height = r.ground - u.minY }
        return u
    }

    // MARK: colour

    static func base(_ a: HousePlacement, _ r: HouseRecipe) -> HouseRGB {
        a.colour == .black ? .ink : r.bodyColour
    }

    /// Each placed piece's shown colour, keyed by (step, index), for every step whether drawn or not. Walks the
    /// drawing in step order; a coloured piece whose box touches (within canvas/200) an earlier build step's piece
    /// shown in the same colour takes the 72% shade, so neighbours alternate (render.py's shade_map).
    public static func colours(_ r: HouseRecipe, look: HouseLook) -> [[HouseRGB]] {
        var out: [[HouseRGB]] = []
        var drawn: [(CGRect, HouseRGB)] = []
        let g = r.canvas.width / 200
        for s in r.steps {
            var row: [HouseRGB] = []
            for a in s.add {
                var c = base(a, r)
                if c != .ink {
                    if look.farParts && a.part.hasSuffix("-far") { c = c.darker(0.72) }
                    if look.shadeTouching {
                        let b = box(a, in: r)
                        let hit = drawn.contains { q, qc in
                            qc == c && b.minX <= q.maxX + g && q.minX <= b.maxX + g && b.minY <= q.maxY + g && q.minY <= b.maxY + g
                        }
                        if hit { c = c.darker(0.72) }
                    }
                }
                row.append(c)
            }
            if !s.variant { drawn += zip(s.add, row).map { (box($0.0, in: r), $0.1) } }
            out.append(row)
        }
        return out
    }

    // MARK: marks and drawing

    /// Every mark of the drawing in the order painted, in canvas units. A person's first `head` piece becomes the
    /// house head (HouseHead), painted last over the arms, and their `face`, `hair`, `hair-back` and `hat` pieces are
    /// left out. The head follows the first variant drawn that gives it its own (`house_head.variants`).
    ///
    /// `place` gives each placed piece's box-to-canvas transform; the default is the piece's own (`transform`). The
    /// rig (A3) moves pieces through it, and the golden test uses it to copy the reference's printed precision.
    public static func marks(_ r: HouseRecipe, look: HouseLook = .scene, variants: Set<String> = [],
                             place: (HousePlacement) -> CGAffineTransform = { $0.transform }) -> [HouseMark] {
        let shown = placements(r, variants: variants)
        let colour = colours(r, look: look)
        let head = r.isPerson ? shown.first { $0.add.part == "head" } : nil
        var out: [HouseMark] = []
        let layered = shown.enumerated().sorted { (l, rr) in
            let a = rank(l.element.add.part), b = rank(rr.element.add.part)
            return a != b ? a < b : l.offset < rr.offset
        }.map(\.element)
        for e in layered {
            let a = e.add
            if r.isPerson && (faceParts.contains(a.part) || (head.map { $0.step == e.step && $0.index == e.index } ?? false)) { continue }
            guard let p = r.pieces[a.piece] else { continue }
            var t = place(a)
            guard let path = p.path.copy(using: &t) else { continue }
            out.append(HouseMark(path: path, paint: paint(p, a, colour[e.step][e.index], look: look), part: a.part,
                                 source: (e.step, e.index)))
        }
        if let h = head?.add {
            let spec = (r.houseHead ?? HouseHeadSpec()).resolved(variants: r.variants.filter(variants.contains))
            let skin = skins[spec.skin] ?? skins["skin2"]!
            // the head follows wherever `place` puts the head piece (the rig, A3); unmoved, this is the identity
            var t = h.transform.inverted().concatenating(place(h))
            out += HouseHead.marks(spec, over: h, colours: .plain(skin: skin, accent: r.bodyColour)).compactMap { m in
                t.isIdentity ? m : m.path.copy(using: &t).map { HouseMark(path: $0, paint: m.paint, part: m.part, source: nil) }
            }
        }
        return out
    }

    /// How a placed piece is painted in colour `c`: filled and outlined at 55% (black isn't outlined), or a stroke
    /// never thinner than the look's minimum.
    static func paint(_ p: HousePiece, _ a: HousePlacement, _ c: HouseRGB, look: HouseLook) -> HouseMark.Paint {
        p.fill ? .fill(c, edge: c == .ink ? nil : c.darker(0.55))
               : .stroke(c, width: max(p.strokeWidth * min(a.w, a.h) / 100, look.minStroke))
    }

    /// Paints marks into `ctx`, whose user space is the recipe's canvas (y down). Outlines are `look.outlinePixels`
    /// device pixels wide whatever the scale.
    public static func draw(_ marks: [HouseMark], in ctx: CGContext, look: HouseLook = .scene) {
        let m = ctx.userSpaceToDeviceSpaceTransform
        let pxPerUnit = sqrt(abs(m.a * m.d - m.b * m.c))
        let outline = pxPerUnit > 0 ? look.outlinePixels * look.pixelScale / pxPerUnit : 0
        ctx.saveGState()
        ctx.setLineJoin(.round)
        for mark in marks {
            if let clip = mark.clip { ctx.saveGState(); ctx.addPath(clip); ctx.clip() }
            defer { if mark.clip != nil { ctx.restoreGState() } }
            switch mark.paint {
            case .fill(let c, let edge):
                ctx.addPath(mark.path)
                ctx.setFillColor(c.cgColor)
                ctx.fillPath()
                if let e = edge, outline > 0 {
                    ctx.addPath(mark.path)
                    ctx.setLineCap(.butt)
                    ctx.setLineWidth(outline)
                    ctx.setStrokeColor(e.cgColor)
                    ctx.strokePath()
                }
            case .stroke(let c, let w):
                ctx.addPath(mark.path)
                ctx.setLineCap(.round)
                ctx.setLineWidth(look.strokePixelsPerUnit.map { pxPerUnit > 0 ? w * ($0 * look.pixelScale) / pxPerUnit : w } ?? w)
                ctx.setStrokeColor(c.cgColor)
                ctx.strokePath()
            case .pen(let fill, let stroke, let px, let round):
                if let f = fill {
                    ctx.addPath(mark.path)
                    ctx.setFillColor(f.cgColor)
                    ctx.fillPath()
                }
                if let s = stroke, pxPerUnit > 0 {
                    ctx.addPath(mark.path)
                    ctx.setLineJoin(round ? .round : .miter)
                    ctx.setMiterLimit(4)
                    ctx.setLineCap(round ? .round : .butt)
                    ctx.setLineWidth(px * look.pixelScale / pxPerUnit)
                    ctx.setStrokeColor(s.cgColor)
                    ctx.strokePath()
                    ctx.setLineJoin(.round)
                }
            case .worldStroke(let c, let w):
                ctx.addPath(mark.path)
                ctx.setLineJoin(.miter); ctx.setMiterLimit(4); ctx.setLineCap(.butt)
                ctx.setLineWidth(w); ctx.setStrokeColor(c.cgColor); ctx.strokePath()
                ctx.setLineJoin(.round)
            case .worldPen(let f, let c, let w):
                ctx.addPath(mark.path); ctx.setFillColor(f.cgColor); ctx.fillPath()
                ctx.addPath(mark.path)
                ctx.setLineJoin(.miter); ctx.setMiterLimit(4); ctx.setLineCap(.butt)
                ctx.setLineWidth(w); ctx.setStrokeColor(c.cgColor); ctx.strokePath()
                ctx.setLineJoin(.round)
            }
        }
        ctx.restoreGState()
    }

    /// The finished drawing (with the variants asked for) painted into `ctx` (canvas units, y down).
    public static func draw(_ r: HouseRecipe, in ctx: CGContext, look: HouseLook = .scene, variants: Set<String> = []) {
        draw(marks(r, look: look, variants: variants), in: ctx, look: look)
    }
}
