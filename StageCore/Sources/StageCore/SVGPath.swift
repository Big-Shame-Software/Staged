import CoreGraphics
import Foundation

// SVG path data (the `d` attribute) to a CGPath, for house-style recipes (house-recipe/1, D-0027). Every command of
// SVG 1.1 is read: M L H V C S Q T A Z and their relative (lower-case) forms, with implicit repeats, S and T
// reflecting the previous control point, and elliptical arcs converted to cubic Béziers by the SVG spec's own method
// (appendix F.6). Input from outside the app is bounded: a path longer than `maxLength` characters, or a number or
// point beyond `maxCoordinate`, is refused, so nothing infinite or NaN reaches the geometry or Core Graphics.

public enum SVGPathError: Error, Equatable, CustomStringConvertible {
    case tooLong(Int)
    case unexpected(Character, at: Int)
    case missingNumber(command: Character, at: Int)
    case noMoveFirst
    case notFinite(at: Int)
    case outOfRange(at: Int)

    public var description: String {
        switch self {
        case .tooLong(let n): return "path data is \(n) characters, over the limit"
        case .unexpected(let c, let i): return "unexpected '\(c)' at \(i)"
        case .missingNumber(let c, let i): return "command \(c) is missing a number at \(i)"
        case .noMoveFirst: return "path data must start with M or m"
        case .notFinite(let i): return "number at \(i) is not finite"
        case .outOfRange(let i): return "number or point at \(i) is out of range"
        }
    }
}

public enum SVGPath {
    public static let maxLength = 20_000
    /// No number, and no point a relative command reaches, may be further than this from 0 (a piece's box is 100).
    public static let maxCoordinate: CGFloat = 100_000

    /// Parses SVG path data into a CGPath in the path's own coordinates (y down, as in SVG).
    public static func parse(_ d: String) throws -> CGPath {
        let path = CGMutablePath()
        var s = Scanner(Array(d.utf8))
        guard s.bytes.count <= maxLength else { throw SVGPathError.tooLong(s.bytes.count) }
        var cur = CGPoint.zero, start = CGPoint.zero
        var lastCubic: CGPoint? = nil, lastQuad: CGPoint? = nil      // the control point S and T reflect
        var cmd: UInt8 = 0
        var first = true
        s.skipSpace()
        while !s.atEnd {
            if let c = s.command() {
                cmd = c
            } else if cmd == 0 || cmd == UInt8(ascii: "z") || cmd == UInt8(ascii: "Z") {
                throw SVGPathError.unexpected(Character(UnicodeScalar(s.bytes[s.i])), at: s.i)
            }   // otherwise a number: the previous command repeats
            if first && cmd != UInt8(ascii: "M") && cmd != UInt8(ascii: "m") { throw SVGPathError.noMoveFirst }
            first = false
            let rel = cmd >= UInt8(ascii: "a")
            let C = Character(UnicodeScalar(cmd))
            func num() throws -> CGFloat { try s.number(for: C) }
            func pt() throws -> CGPoint {
                let at = s.i
                let x = try num(), y = try num()
                let p = rel ? CGPoint(x: cur.x + x, y: cur.y + y) : CGPoint(x: x, y: y)
                guard abs(p.x) <= maxCoordinate, abs(p.y) <= maxCoordinate else { throw SVGPathError.outOfRange(at: at) }
                return p
            }
            var keepCubic: CGPoint? = nil, keepQuad: CGPoint? = nil
            switch C.uppercased() {
            case "M":
                cur = try pt(); start = cur
                path.move(to: cur)
                cmd = rel ? UInt8(ascii: "l") : UInt8(ascii: "L")      // further pairs are lines
            case "L":
                cur = try pt(); path.addLine(to: cur)
            case "H":
                let at = s.i, x = try num(); cur.x = rel ? cur.x + x : x
                guard abs(cur.x) <= maxCoordinate else { throw SVGPathError.outOfRange(at: at) }
                path.addLine(to: cur)
            case "V":
                let at = s.i, y = try num(); cur.y = rel ? cur.y + y : y
                guard abs(cur.y) <= maxCoordinate else { throw SVGPathError.outOfRange(at: at) }
                path.addLine(to: cur)
            case "C":
                let c1 = try pt(), c2 = try pt(), e = try pt()
                path.addCurve(to: e, control1: c1, control2: c2); cur = e; keepCubic = c2
            case "S":
                let c1 = lastCubic.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let c2 = try pt(), e = try pt()
                path.addCurve(to: e, control1: c1, control2: c2); cur = e; keepCubic = c2
            case "Q":
                let c = try pt(), e = try pt()
                path.addQuadCurve(to: e, control: c); cur = e; keepQuad = c
            case "T":
                let c = lastQuad.map { CGPoint(x: 2 * cur.x - $0.x, y: 2 * cur.y - $0.y) } ?? cur
                let e = try pt()
                path.addQuadCurve(to: e, control: c); cur = e; keepQuad = c
            case "A":
                let rx = try num(), ry = try num(), rot = try num()
                let large = try s.flag(for: C), sweep = try s.flag(for: C)
                let e = try pt()
                arc(path, from: cur, to: e, rx: rx, ry: ry, rotation: rot, large: large, sweep: sweep)
                cur = e
            case "Z":
                path.closeSubpath(); cur = start
            default:
                throw SVGPathError.unexpected(C, at: s.i)
            }
            lastCubic = keepCubic; lastQuad = keepQuad
            s.skipSpace(); s.skipComma()
        }
        return path
    }

    /// An SVG elliptical arc from `p0` to `p1` (SVG 1.1 F.6.5 and F.6.6: endpoint to centre form, radii scaled up when
    /// too small), appended as cubic Béziers of at most 90° each.
    static func arc(_ path: CGMutablePath, from p0: CGPoint, to p1: CGPoint, rx rx0: CGFloat, ry ry0: CGFloat,
                    rotation: CGFloat, large: Bool, sweep: Bool) {
        if p0 == p1 { return }
        var rx = abs(rx0), ry = abs(ry0)
        if rx == 0 || ry == 0 { path.addLine(to: p1); return }
        let phi = rotation * .pi / 180, cp = cos(phi), sp = sin(phi)
        let dx = (p0.x - p1.x) / 2, dy = (p0.y - p1.y) / 2
        let x1 = cp * dx + sp * dy, y1 = -sp * dx + cp * dy
        let lambda = (x1 * x1) / (rx * rx) + (y1 * y1) / (ry * ry)
        if lambda > 1 { let r = sqrt(lambda); rx *= r; ry *= r }
        let num = rx * rx * ry * ry - rx * rx * y1 * y1 - ry * ry * x1 * x1
        let den = rx * rx * y1 * y1 + ry * ry * x1 * x1
        var k = den == 0 ? 0 : sqrt(max(0, num / den))
        if large == sweep { k = -k }
        let cx1 = k * rx * y1 / ry, cy1 = -k * ry * x1 / rx
        let cx = cp * cx1 - sp * cy1 + (p0.x + p1.x) / 2
        let cy = sp * cx1 + cp * cy1 + (p0.y + p1.y) / 2
        func angle(_ ux: CGFloat, _ uy: CGFloat, _ vx: CGFloat, _ vy: CGFloat) -> CGFloat {
            atan2(ux * vy - uy * vx, ux * vx + uy * vy)
        }
        let ux = (x1 - cx1) / rx, uy = (y1 - cy1) / ry, vx = (-x1 - cx1) / rx, vy = (-y1 - cy1) / ry
        let theta = angle(1, 0, ux, uy)
        var delta = angle(ux, uy, vx, vy)
        if !sweep && delta > 0 { delta -= 2 * .pi } else if sweep && delta < 0 { delta += 2 * .pi }
        // inputs are bounded, so this can't happen; if it ever does, a line is safer than a trap in Int(_:)
        guard theta.isFinite, delta.isFinite, cx.isFinite, cy.isFinite, rx.isFinite, ry.isFinite else { path.addLine(to: p1); return }
        let n = min(4, max(1, Int(ceil(abs(delta) / (.pi / 2) - 1e-9))))
        let step = delta / CGFloat(n)
        let t = 4 / 3 * tan(step / 4)
        func onEllipse(_ a: CGFloat) -> (CGPoint, CGPoint) {      // the point and its derivative
            let ca = cos(a), sa = sin(a)
            let p = CGPoint(x: cx + rx * ca * cp - ry * sa * sp, y: cy + rx * ca * sp + ry * sa * cp)
            let d = CGPoint(x: -rx * sa * cp - ry * ca * sp, y: -rx * sa * sp + ry * ca * cp)
            return (p, d)
        }
        var a = theta
        for i in 0..<n {
            let (pa, da) = onEllipse(a)
            let b = a + step
            let (onB, db) = onEllipse(b)
            let pb = i == n - 1 ? p1 : onB                              // land exactly on the endpoint
            path.addCurve(to: pb, control1: CGPoint(x: pa.x + t * da.x, y: pa.y + t * da.y),
                          control2: CGPoint(x: onB.x - t * db.x, y: onB.y - t * db.y))
            a = b
        }
    }

    /// Reads the bytes of a path's data: commands, numbers in SVG's grammar (sign, fraction, exponent, and a second
    /// `.` starting a new number), and the single-digit arc flags that may run together ("a5 5 0 1010 10").
    struct Scanner {
        let bytes: [UInt8]
        var i = 0
        init(_ b: [UInt8]) { bytes = b }
        var atEnd: Bool { i >= bytes.count }
        mutating func skipSpace() {
            while i < bytes.count, [0x20, 0x09, 0x0A, 0x0D, 0x0C].contains(bytes[i]) { i += 1 }
        }
        mutating func skipComma() {
            if i < bytes.count, bytes[i] == UInt8(ascii: ",") { i += 1; skipSpace() }
        }
        mutating func command() -> UInt8? {
            guard i < bytes.count else { return nil }
            let c = bytes[i]
            guard "MmLlHhVvCcSsQqTtAaZz".utf8.contains(c) else { return nil }
            i += 1; skipSpace()
            return c
        }
        mutating func flag(for cmd: Character) throws -> Bool {
            skipSpace()
            guard i < bytes.count, bytes[i] == UInt8(ascii: "0") || bytes[i] == UInt8(ascii: "1") else {
                throw SVGPathError.missingNumber(command: cmd, at: i)
            }
            let v = bytes[i] == UInt8(ascii: "1"); i += 1
            skipSpace(); skipComma()
            return v
        }
        mutating func number(for cmd: Character) throws -> CGFloat {
            skipSpace()
            let s = i
            func digits() -> Bool { let b = i; while i < bytes.count, bytes[i] >= 0x30, bytes[i] <= 0x39 { i += 1 }; return i > b }
            if i < bytes.count, bytes[i] == UInt8(ascii: "+") || bytes[i] == UInt8(ascii: "-") { i += 1 }
            var any = digits()
            if i < bytes.count, bytes[i] == UInt8(ascii: ".") { i += 1; any = digits() || any }
            guard any else { i = s; throw SVGPathError.missingNumber(command: cmd, at: s) }
            if i < bytes.count, bytes[i] == UInt8(ascii: "e") || bytes[i] == UInt8(ascii: "E") {
                let e = i; i += 1
                if i < bytes.count, bytes[i] == UInt8(ascii: "+") || bytes[i] == UInt8(ascii: "-") { i += 1 }
                if !digits() { i = e }                                  // an "e" with no exponent is not ours
            }
            guard let v = Double(String(decoding: bytes[s..<i], as: UTF8.self)), v.isFinite else {
                throw SVGPathError.notFinite(at: s)
            }
            guard abs(v) <= Double(SVGPath.maxCoordinate) else { throw SVGPathError.outOfRange(at: s) }
            skipSpace(); skipComma()
            return CGFloat(v)
        }
    }
}
