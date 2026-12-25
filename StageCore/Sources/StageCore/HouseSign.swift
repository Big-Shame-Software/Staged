import CoreGraphics
import CoreText
import Foundation

// Words on signs (FORMAT-2 §17, chunk SG1, D-0072). A drawing still carries no words: it names its sign boards (the
// recipe's `sign` block), and a reel's piece gives a board its words (`"sign": "Hartley's Grocer"`). The words are
// lettered here as Courier Prime glyph outlines, filled marks drawn just over the piece's own marks, so the player,
// StageRender's stills and the web export all draw the same shapes. HouseStyle's composer letters frames by the same
// rule (17.3), from the same font file.

/// One sign board in a drawing (§17.1): the panel the words go in, in canvas units, and the board's own colour.
public struct HouseSignBoard: Equatable {
    public var box: CGRect
    public var colour: HouseColour
}

public enum HouseSign {
    public static let maxBoards = 4
    public static let maxCharacters = 40
    /// Courier Prime Regular's metrics (unitsPerEm 2048): every glyph advances 1228, capitals stand 1187. No kerning.
    public static let capRatio: CGFloat = 1187.0 / 2048.0
    public static let advanceRatio: CGFloat = 1228.0 / 2048.0
    /// A sign whose capitals are shorter than this in scene units gets a note (it may not read).
    public static let readableCap: CGFloat = 8
    /// The house ink and the frame paper: the letters are whichever stands out more from the board.
    public static let ink = HouseRGB.ink
    public static let paper = HouseRGB(hex: "#f4efe1")!

    /// The characters a sign may use (§17.3), all of which Courier Prime Regular has: printable ASCII, U+00A1 to
    /// U+017F but the soft hyphen and the three Courier Prime lacks (ĸ, ŉ, ſ), and ‘ ’ “ ” – — €.
    public static let allowed: Set<UInt32> = {
        var s = Set<UInt32>(0x20...0x7e)
        for c in UInt32(0xa1)...0x17f where ![0xad, 0x138, 0x149, 0x17f].contains(c) { s.insert(c) }
        for c: UInt32 in [0x2018, 0x2019, 0x201c, 0x201d, 0x2013, 0x2014, 0x20ac] { s.insert(c) }
        return s
    }()

    // MARK: the recipe block (§17.1)

    /// Reads a `sign` block strictly; an error for anything §17.1 refuses.
    static func boards(json v: Any, canvas: CGSize) throws -> [HouseSignBoard] {
        guard let d = v as? [String: Any], d.keys.allSatisfy({ $0 == "boards" }) else { throw HouseRecipeError.bad("sign") }
        guard let list = d["boards"] as? [Any], (1...maxBoards).contains(list.count) else { throw HouseRecipeError.bad("sign boards") }
        return try list.enumerated().map { i, e in
            let at = "sign board \(i + 1)"
            guard let b = e as? [String: Any], b.keys.allSatisfy({ ["box", "colour"].contains($0) }) else { throw HouseRecipeError.bad(at) }
            guard let a = b["box"] as? [Any], a.count == 4 else { throw HouseRecipeError.bad("\(at) box") }
            let n = try a.map { x -> CGFloat in
                guard let v = x as? NSNumber, CFGetTypeID(v) != CFBooleanGetTypeID(), v.doubleValue.isFinite else {
                    throw HouseRecipeError.bad("\(at) box")
                }
                return CGFloat(v.doubleValue)
            }
            let box = CGRect(x: n[0], y: n[1], width: n[2], height: n[3])
            guard box.height >= 10, box.width >= box.height else { throw HouseRecipeError.bad("\(at) box size") }
            guard box.minX >= 0, box.minY >= 0, box.maxX <= canvas.width, box.maxY <= canvas.height else {
                throw HouseRecipeError.bad("\(at) box: outside the canvas")
            }
            var colour = HouseColour.body
            if let c = b["colour"] {
                guard let s = c as? String, let hc = HouseColour(rawValue: s) else { throw HouseRecipeError.bad("\(at) colour") }
                colour = hc
            }
            return HouseSignBoard(box: box, colour: colour)
        }
    }

    // MARK: the words (§17.2, §17.4)

    /// The fitted size for `n` characters in a box, and the largest and smallest sizes (§17.3).
    public static func size(characters n: Int, box: CGRect) -> (size: CGFloat, largest: CGFloat, smallest: CGFloat) {
        let largest = 0.5 * box.height / capRatio
        let fit = n > 0 ? (box.width - 0.5 * box.height) / (advanceRatio * CGFloat(n)) : largest
        return (min(largest, fit), largest, largest / 2)
    }

    /// The most characters a board takes at the smallest size.
    public static func most(_ box: CGRect) -> Int {
        let s = size(characters: 1, box: box).smallest
        return max(0, Int(((box.width - 0.5 * box.height) / (advanceRatio * s)) + 1e-9))
    }

    /// A piece's `sign` read against its drawing's boards: the words board by board (nil for a blank board), or the
    /// problems that keep it from being drawn. `problems` are phrased without a label; the caller adds one.
    public static func read(_ v: Any, boards: [HouseSignBoard]?) -> (words: [String?], problems: [String]) {
        var list: [String]
        if let s = v as? String {
            if s.isEmpty { return ([], ["sign is empty"]) }
            list = [s]
        } else if let a = v as? [Any], !a.isEmpty, a.allSatisfy({ $0 is String }) {
            list = a.map { $0 as! String }
        } else { return ([], ["sign must be words, or a list of words"]) }
        guard let bs = boards, !bs.isEmpty else { return ([], ["sign: its drawing has no sign boards"]) }
        if list.count > bs.count {
            return ([], ["sign has words for \(list.count) boards, but its drawing has \(bs.count)"])
        }
        var problems: [String] = []
        for (i, w) in list.enumerated() where !w.isEmpty {
            let at = bs.count > 1 || list.count > 1 ? "sign board \(i + 1)" : "sign"
            let scalars = Array(w.unicodeScalars)
            if scalars.count > maxCharacters { problems.append("\(at) has \(scalars.count) characters, more than \(maxCharacters)"); continue }
            if let c = scalars.first(where: { !allowed.contains($0.value) }) {
                let unseen: Set<Unicode.GeneralCategory> = [.control, .format, .nonspacingMark, .enclosingMark, .spacingMark, .spaceSeparator, .lineSeparator, .paragraphSeparator]
                let shown = unseen.contains(c.properties.generalCategory) ? String(format: "U+%04X", c.value) : "\"\(Character(c))\""
                problems.append("\(at) has \(shown), a character a sign can't use"); continue
            }
            if w.hasPrefix(" ") || w.hasSuffix(" ") || w.contains("  ") {
                problems.append("\(at) has a space at an end, or two in a row"); continue
            }
            let f = size(characters: scalars.count, box: bs[i].box)
            if f.size < f.smallest - 1e-9 {
                problems.append("\(at) is too long for its board even at the smallest size: at most \(most(bs[i].box)) characters fit")
            }
        }
        if !problems.isEmpty { return ([], problems) }
        var out: [String?] = list.map { $0.isEmpty ? nil : $0 }
        while out.count < bs.count { out.append(nil) }
        return (out, [])
    }

    // MARK: drawing (§17.3)

    /// WCAG relative luminance of an sRGB colour.
    static func luminance(_ c: HouseRGB) -> Double {
        func lin(_ v: Int) -> Double { let x = Double(v) / 255; return x <= 0.04045 ? x / 12.92 : pow((x + 0.055) / 1.055, 2.4) }
        return 0.2126 * lin(c.r) + 0.7152 * lin(c.g) + 0.0722 * lin(c.b)
    }
    static func contrast(_ a: HouseRGB, _ b: HouseRGB) -> Double {
        let la = luminance(a), lb = luminance(b)
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// The letters' colour before the scene's light: ink or paper, whichever has the higher contrast with the board's
    /// own colour; a tie takes ink.
    public static func letters(on board: HouseSignBoard, body: HouseRGB) -> HouseRGB {
        let c = board.colour == .black ? HouseRGB.ink : body
        return contrast(paper, c) > contrast(ink, c) ? paper : ink
    }

    private static let em: CGFloat = 2048
    private static let font: CTFont = HouseText.font(.regular, size: em)

    /// The outline of one line of words, set at `size` with its first advance starting at `x` and its baseline at
    /// `baseline`, in a y-down space. Spaces have no outline.
    static func outline(_ words: String, size: CGFloat, x: CGFloat, baseline: CGFloat) -> CGPath {
        let out = CGMutablePath()
        let k = size / em, adv = advanceRatio * size
        for (i, sc) in words.unicodeScalars.enumerated() {
            var units = Array(String(sc).utf16), glyphs = [CGGlyph](repeating: 0, count: units.count)
            guard CTFontGetGlyphsForCharacters(font, &units, &glyphs, units.count), let g = glyphs.first,
                  let p = CTFontCreatePathForGlyph(font, g, nil) else { continue }
            let t = CGAffineTransform(a: k, b: 0, c: 0, d: -k, tx: x + CGFloat(i) * adv, ty: baseline)
            out.addPath(p, transform: t)
        }
        return out
    }

    /// The lettered marks of a piece's sign, in canvas units, ready for the same placing as the drawing's own marks.
    /// `mirror` maps the drawing's canvas as its marks were mapped before placing (the flip, then a lean): each box
    /// is mirrored with the drawing, but the words are laid out again in it, so they are never mirrored.
    static func marks(_ words: [String?], boards: [HouseSignBoard], body: HouseRGB, flip: Bool, span: (left: CGFloat, right: CGFloat),
                      after: CGAffineTransform, tint: (HouseRGB) -> HouseRGB) -> [HouseMark] {
        var out: [HouseMark] = []
        guard HouseText.bundledFaceLoaded else { return out }       // never another face (§17.3)
        for (i, w) in words.enumerated() {
            guard let w, i < boards.count else { continue }
            let b = boards[i]
            var box = b.box
            if flip { box.origin.x = span.left + span.right - box.maxX }
            let n = w.unicodeScalars.count
            let s = size(characters: n, box: box).size
            let lineW = advanceRatio * s * CGFloat(n)
            let baseline = box.midY + capRatio * s / 2
            var p = outline(w, size: s, x: box.midX - lineW / 2, baseline: baseline) as CGPath
            if !after.isIdentity { var t = after; p = p.copy(using: &t) ?? p }
            out.append(HouseMark(path: p, paint: .fill(tint(letters(on: b, body: body)), edge: nil), part: "sign", source: nil))
        }
        return out
    }
}
