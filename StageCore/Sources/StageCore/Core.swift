import CoreGraphics
import Foundation

// MARK: - Inks (placeholder values, not from the styleguide)

public enum Ink {
    case paper, plum, red, blue, green, ochre, grey, purple
    // the host-only pale tints for large areas; the lead never uses them
    case meadow, earth, sky, stone, wood
    // the host-only organic inks (Phase 2a): a tuft green a little darker than meadow, a sand ground, a brown motif
    case tuft, sand, umber
    // the host-only dusk tints (Phase 4b): a peach paper and a slightly darker horizon band
    case peach, peachDeep
    // the host-only skin tones for the cast (Phase 2 of the cast plan): five flat inks, numbered, never named by race
    case skin1, skin2, skin3, skin4, skin5
    // the host-only night tints (Phase 2 of the 1.0 features): a deep indigo sky, a darker grass and a warm lit window
    case nightSky, nightHorizon, nightGrass, lit
    public var rgb: (CGFloat, CGFloat, CGFloat) {
        switch self {
        case .paper: return (0xf6, 0xec, 0xd6)
        case .plum:  return (0x2a, 0x16, 0x33)
        case .red:   return (0xc8, 0x40, 0x2f)
        case .blue:  return (0x2f, 0x6f, 0xb0)
        case .green: return (0x5e, 0xa3, 0x4a)
        case .ochre: return (0xd9, 0xa2, 0x3a)
        case .grey:  return (0x9a, 0x9a, 0xa8)
        case .purple: return (0x8a, 0x2b, 0x9c)
        case .meadow: return (0xd2, 0xe8, 0xbe)
        case .earth:  return (0xe8, 0xd6, 0xb8)
        case .sky:    return (0xdc, 0xe9, 0xf6)
        case .stone:  return (0xe4, 0xe4, 0xea)
        case .wood:   return (0xf2, 0xe2, 0xbc)
        case .tuft:   return (0xb8, 0xd6, 0x9c)
        case .sand:   return (0xec, 0xd9, 0xa8)
        case .umber:  return (0x7a, 0x5a, 0x3a)
        case .peach:     return (0xf7, 0xd9, 0xb5)
        case .peachDeep: return (0xec, 0xbf, 0x94)
        case .skin1: return (0xf6, 0xdc, 0xc0)
        case .skin2: return (0xe8, 0xb9, 0x8c)
        case .skin3: return (0xc9, 0x8b, 0x5b)
        case .skin4: return (0x9a, 0x60, 0x38)
        case .skin5: return (0x5c, 0x3a, 0x22)
        case .nightSky:   return (0x1b, 0x17, 0x33)
        case .nightHorizon: return (0x2a, 0x22, 0x4a)
        case .nightGrass: return (0x1f, 0x3d, 0x2c)
        case .lit:        return (0xf7, 0xc8, 0x5a)
        }
    }
    public var cg: CGColor {
        let c = rgb
        return CGColor(srgbRed: c.0 / 255, green: c.1 / 255, blue: c.2 / 255, alpha: 1)
    }
}

public enum PaletteMode: String, CaseIterable, Identifiable {
    case fourInk = "Four inks"
    case brand3 = "Brand 3 + accent"
    public var id: String { rawValue }
}

public func resolve(_ ink: Ink, accent: Bool, _ mode: PaletteMode) -> Ink {
    guard mode == .brand3, !accent else { return ink }
    switch ink {
    case .red: return .ochre
    case .green: return .blue
    default: return ink
    }
}

// MARK: - Marks

public struct Mark {
    public var path: CGPath
    public var fill: Ink?
    public var stroke: Ink?
    public var layer: Int            // 1 terrain 2 water 3 roads 4 buildings 5 props 6 creatures 7 people
    public var detail: Bool
    public var accent: Bool
    public var sortY: CGFloat
    public var minScale: CGFloat
    public var maxScale: CGFloat
    public var lineScale: CGFloat
    public var bounds: CGRect
    public var clip: CGRect? = nil
    public var clipPath: CGPath? = nil   // Phase 2a: a path clip (a lake, a crag); nil for every the lead mark
    public var trim: CGFloat = 1         // Phase 3: how far along its outline it is drawn (0 not at all, 1 whole; the fill waits for 1)
}

public func M(_ path: CGPath, fill: Ink? = nil, stroke: Ink? = .plum, layer: Int, sortY: CGFloat = 0,
       detail: Bool = false, accent: Bool = false, min: CGFloat = 0,
       max: CGFloat = .greatestFiniteMagnitude, line: CGFloat = 1) -> Mark {
    Mark(path: path, fill: fill, stroke: stroke, layer: layer, detail: detail, accent: accent, sortY: sortY,
         minScale: min, maxScale: max, lineScale: line, bounds: path.boundingBoxOfPath)
}

// MARK: - Path helpers

public func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }

public func rectP(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
    CGPath(rect: CGRect(x: x, y: y, width: w, height: h), transform: nil)
}
public func polyP(_ pts: [CGPoint], closed: Bool = true) -> CGPath {
    let p = CGMutablePath(); p.addLines(between: pts); if closed { p.closeSubpath() }; return p
}
public func dotP(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil)
}
public func ovalP(_ cx: CGFloat, _ cy: CGFloat, _ rx: CGFloat, _ ry: CGFloat) -> CGPath {
    CGPath(ellipseIn: CGRect(x: cx - rx, y: cy - ry, width: 2 * rx, height: 2 * ry), transform: nil)
}
/// Half circle sitting on a flat base at cy (dome above).
public func domeP(_ cx: CGFloat, _ cy: CGFloat, _ r: CGFloat, _ squash: CGFloat = 1) -> CGPath {
    var pts: [CGPoint] = []
    for i in 0...20 {
        let a = CGFloat.pi * CGFloat(i) / 20
        pts.append(pt(cx + r * cos(a), cy - r * squash * sin(a)))
    }
    return polyP(pts)
}
public func lineP(_ a: CGPoint, _ b: CGPoint) -> CGPath { polyP([a, b], closed: false) }

public func smoothP(_ pts: [CGPoint]) -> CGPath { polyP(smoothPts(pts), closed: false) }

public func smoothPts(_ pts: [CGPoint]) -> [CGPoint] {
    guard pts.count > 2 else { return pts }
    var out: [CGPoint] = []
    for i in 0..<(pts.count - 1) {
        let p0 = pts[Swift.max(i - 1, 0)], p1 = pts[i], p2 = pts[i + 1], p3 = pts[Swift.min(i + 2, pts.count - 1)]
        for s in 0..<8 {
            let t = CGFloat(s) / 8, t2 = t * t, t3 = t2 * t
            let x = 0.5 * ((2 * p1.x) + (-p0.x + p2.x) * t + (2 * p0.x - 5 * p1.x + 4 * p2.x - p3.x) * t2 + (-p0.x + 3 * p1.x - 3 * p2.x + p3.x) * t3)
            let y = 0.5 * ((2 * p1.y) + (-p0.y + p2.y) * t + (2 * p0.y - 5 * p1.y + 4 * p2.y - p3.y) * t2 + (-p0.y + 3 * p1.y - 3 * p2.y + p3.y) * t3)
            out.append(pt(x, y))
        }
    }
    out.append(pts.last!)
    return out
}

public func wavyP(_ x: CGFloat, _ y: CGFloat, len: CGFloat, amp: CGFloat, waves: Int) -> CGPath {
    var pts: [CGPoint] = []
    let n = waves * 8
    for i in 0...n {
        let u = CGFloat(i) / CGFloat(n)
        pts.append(pt(x + len * u, y + amp * sin(u * CGFloat(waves) * 2 * .pi)))
    }
    return polyP(pts, closed: false)
}

public func transformed(_ p: CGPath, _ t: CGAffineTransform) -> CGPath {
    var t = t
    return p.copy(using: &t) ?? p
}

public func strokedPath(_ pts: [CGPoint], width: CGFloat) -> CGPath {
    polyP(pts, closed: false).copy(strokingWithWidth: width, lineCap: .round, lineJoin: .round, miterLimit: 2)
}

public func distToSeg(_ p: CGPoint, _ a: CGPoint, _ b: CGPoint) -> CGFloat {
    let dx = b.x - a.x, dy = b.y - a.y
    let l2 = dx * dx + dy * dy
    var t: CGFloat = l2 == 0 ? 0 : ((p.x - a.x) * dx + (p.y - a.y) * dy) / l2
    t = Swift.max(0, Swift.min(1, t))
    return hypot(p.x - (a.x + t * dx), p.y - (a.y + t * dy))
}

public struct RNG {
    public var s: UInt64
    public init(s: UInt64) { self.s = s }
    public mutating func next() -> CGFloat {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return CGFloat((s >> 33) & 0xFFFFFF) / CGFloat(0xFFFFFF)
    }
    public mutating func range(_ a: CGFloat, _ b: CGFloat) -> CGFloat { a + (b - a) * next() }
}

// MARK: - Camera and renderer

public struct Camera {
    public var cx: CGFloat
    public var cy: CGFloat
    public var w: CGFloat
    public init(cx: CGFloat, cy: CGFloat, w: CGFloat) { self.cx = cx; self.cy = cy; self.w = w }
}

public struct RenderOptions {
    public var stage: Int = 9      // 0 blank ... 7 people, 8 fill ink, 9 detail ink
    public var palette: PaletteMode = .fourInk
    public var aa: Bool = true
    public init(stage: Int = 9, palette: PaletteMode = .fourInk, aa: Bool = true) {
        self.stage = stage; self.palette = palette; self.aa = aa
    }
}

public func render(_ cg: CGContext, size: CGSize, cam: Camera, marks: [Mark], opts: RenderOptions) {
    cg.saveGState()
    defer { cg.restoreGState() }
    cg.setShouldAntialias(opts.aa)
    cg.setFillColor(Ink.paper.cg)
    cg.fill(CGRect(origin: .zero, size: size))
    let scale = size.width / cam.w
    let viewH = cam.w * size.height / size.width
    cg.translateBy(x: size.width / 2, y: size.height / 2)
    cg.scaleBy(x: scale, y: scale)
    cg.translateBy(x: -cam.cx, y: -cam.cy)
    let view = CGRect(x: cam.cx - cam.w / 2, y: cam.cy - viewH / 2, width: cam.w, height: viewH)

    var vis: [(Double, Int, Mark)] = []
    vis.reserveCapacity(1024)
    for (i, m) in marks.enumerated() {
        if m.layer > opts.stage { continue }
        if m.detail && opts.stage < 9 { continue }
        if scale < m.minScale || scale > m.maxScale { continue }
        if !m.bounds.insetBy(dx: -30, dy: -30).intersects(view) { continue }
        if let c = m.clip, !c.intersects(view) { continue }
        let key: Double = m.layer <= 3 ? Double(m.layer) * 10 - 100000 : Double(m.sortY)
        vis.append((key, i, m))
    }
    vis.sort { $0.0 != $1.0 ? $0.0 < $1.0 : $0.1 < $1.1 }

    cg.setLineCap(.round)
    cg.setLineJoin(.round)
    for (_, _, m) in vis {
        if m.trim <= 0 { continue }
        let clipped = m.clip != nil || m.clipPath != nil
        if clipped { cg.saveGState() }
        defer { if clipped { cg.restoreGState() } }
        if let c = m.clip { cg.clip(to: c) }
        if let cp = m.clipPath { cg.addPath(cp); cg.clip() }
        if let f = m.fill, opts.stage >= 8, m.trim >= 1 {
            cg.addPath(m.path)
            cg.setFillColor(resolve(f, accent: m.accent, opts.palette).cg)
            cg.fillPath()
        }
        if let s = m.stroke {
            cg.addPath(m.trim < 1 ? StageTrim.prefix(m.path, m.trim) : m.path)
            cg.setStrokeColor(resolve(s, accent: m.accent, opts.palette).cg)
            cg.setLineWidth(Swift.max(3.5, 1.4 / scale) * m.lineScale)
            cg.strokePath()
        }
    }
}

public func makeBitmap(width: Int, height: Int, aa: Bool) -> CGContext? {
    guard let ctx = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                              space: CGColorSpace(name: CGColorSpace.sRGB)!,
                              bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
    ctx.setAllowsAntialiasing(aa)
    ctx.interpolationQuality = aa ? .default : .none
    ctx.translateBy(x: 0, y: CGFloat(height))
    ctx.scaleBy(x: 1, y: -1)           // y-down
    return ctx
}

/// Road ribbon from a centreline: fill polygon plus two edge lines, built from offset points (no stroke-outline artifacts).
public func ribbonPaths(_ centre: [CGPoint], width: CGFloat, smooth: Bool) -> (fill: CGPath, left: CGPath, right: CGPath) {
    let pts = smooth ? smoothPts(centre) : centre
    var L: [CGPoint] = [], R: [CGPoint] = []
    for i in 0..<pts.count {
        let a = pts[Swift.max(i - 1, 0)], b = pts[Swift.min(i + 1, pts.count - 1)]
        var tx = b.x - a.x, ty = b.y - a.y
        let len = Swift.max(hypot(tx, ty), 0.001)
        tx /= len; ty /= len
        L.append(pt(pts[i].x - ty * width / 2, pts[i].y + tx * width / 2))
        R.append(pt(pts[i].x + ty * width / 2, pts[i].y - tx * width / 2))
    }
    return (polyP(L + R.reversed()), polyP(L, closed: false), polyP(R, closed: false))
}

public func annulusP(_ cx: CGFloat, _ cy: CGFloat, _ r1: CGFloat, _ r2: CGFloat) -> CGPath {
    var outer: [CGPoint] = [], inner: [CGPoint] = []
    for i in 0...48 {
        let a = CGFloat(i) / 48 * 2 * .pi
        outer.append(pt(cx + r2 * cos(a), cy + r2 * sin(a)))
        inner.append(pt(cx + r1 * cos(a), cy + r1 * sin(a)))
    }
    let p = CGMutablePath()
    p.addLines(between: outer); p.closeSubpath()
    p.addLines(between: inner.reversed()); p.closeSubpath()
    return p
}
