import CoreGraphics
import CoreText
import Foundation

// Text on screen in house reels (D1): speech and thought balloons, captions and title cards. Everything here is pure
// until `draw`: reading time, the split of a long text, and the layout (which takes the view's rectangle and what is
// said, and returns rectangles and points in world units, y down, with no CGContext). `draw` paints that same layout,
// measured with the same CoreText face, so a test that checks the geometry checks what is drawn.

/// A title card: a scene's `card`, or the reel's `opening`.
struct HouseCard: Equatable {
    var title: String
    var lines: [String] = []
    var seconds: Double = HouseText.defaultCardSeconds
    /// A reel's `rights` notice, under the lines (the opening card only; D-0058).
    var notice: String? = nil
}

enum HouseText {
    enum Side: String { case left, right }
    enum Attach { case bottom, left, right }
    enum Face { case regular, italic }

    // MARK: constants

    /// Paper `#f6ecd6` and plum `#2a1633`: flat, no shadow and no gradient (D-0024).
    static let paper = CGColor(srgbRed: 246 / 255, green: 236 / 255, blue: 214 / 255, alpha: 1)
    static let plum = CGColor(srgbRed: 42 / 255, green: 22 / 255, blue: 51 / 255, alpha: 1)
    static let maxBalloonChars = 140
    static let defaultCardSeconds = 4.0
    static let cardSeconds: ClosedRange<Double> = 0.5...60
    /// The paper header band every house frame keeps at the top, in world units (see HouseScene).
    static let headerBand: CGFloat = 30
    /// At most this many balloons and captions are laid out at one moment, and this many wrapped lines of one text are
    /// drawn (a hostile reel could ask for thousands).
    static let maxBalloons = 12, maxCaptions = 3, maxLines = 8
    /// One text makes at most this many balloons.
    static let maxPieces = 40
    /// A balloon in a picture too short for it is laid out again with the letter scaled down in steps, to this fraction at the least.
    static let minBalloonScale: CGFloat = 0.6
    static let balloonScales: [CGFloat] = [0.9, 0.8, 0.7, 0.6]
    /// What a caption, a card's title and a card's lines hold at a 16:9 view (measured with the wrap: a caption of 4
    /// lines at 0.8 of the width, a title fitted to the card (below), and a line of 3 lines at its size, each with room
    /// to spare), and the most lines a card has.
    static let maxCaptionChars = 200, maxTitleChars = 160, maxCardLineChars = 80, maxCardLines = 3
    /// A title of at most this many characters (the limit before CT1) is laid out exactly as before: at its own size,
    /// in at most 4 lines, and never fitted. A longer one (to `maxTitleChars`) wraps to at most `maxLongTitleLines`
    /// and is fitted to the card (D-0064).
    static let shortTitleChars = 60, maxLongTitleLines = 12
    /// The sizes a long title tries, as fractions of its own size, largest first, until the card fits; the last is the
    /// size of a card's lines (1.3 letters), so a title is never smaller than its lines.
    static let titleScales: [CGFloat] = [1, 0.95, 0.9, 0.85, 0.8, 0.75, 0.7, 0.65, 0.6, 0.55, 0.5]
    /// A rights notice on the opening card wraps to at most this many lines (D-0058): 400 characters take about 8.
    static let maxNoticeLines = 9
    /// Characters of one text that are drawn.
    static let maxDrawn = 300

    // MARK: reading time and the split

    /// Seconds to read a text: 1.5 plus 1 for every 14 characters of the trimmed text, and at least 2 (continuous).
    static func readingSeconds(_ text: String) -> Double {
        let n = text.trimmingCharacters(in: .whitespacesAndNewlines).count
        return max(2, 1.5 + Double(n) / 14)
    }

    /// A text as balloons of at most `limit` characters. Within the limit, it is one. Longer text splits at sentence
    /// ends (`.`, `!`, `?` or `…` followed by white space), packed greedily up to the limit; a single sentence over the
    /// limit splits at the last white space at or before the limit (the rest going on from there, and packing with the
    /// sentences after it), and a run with no white space is cut at the limit. A sentence over the limit never packs
    /// with the sentences before it. Pieces are trimmed; an empty text gives none.
    static func split(_ raw: String, limit: Int = maxBalloonChars) -> [String] {
        let chars = Array(raw.trimmingCharacters(in: .whitespacesAndNewlines))
        guard !chars.isEmpty else { return [] }
        guard chars.count > limit else { return [String(chars)] }
        var sentences: [Range<Int>] = []
        var start = 0, i = 0
        while i < chars.count {
            if ".!?…".contains(chars[i]), i + 1 == chars.count || chars[i + 1].isWhitespace {
                sentences.append(start..<(i + 1))
                var j = i + 1
                while j < chars.count, chars[j].isWhitespace { j += 1 }
                start = j; i = j
            } else { i += 1 }
        }
        if start < chars.count { sentences.append(start..<chars.count) }
        var out: [String] = []
        var cur: Range<Int>? = nil
        func flush() {
            if let c = cur {
                let s = String(chars[c]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !s.isEmpty { out.append(s) }
                cur = nil
            }
        }
        for s in sentences {
            if s.count > limit {
                flush()
                var rest = s
                while rest.count > limit {
                    var k = rest.lowerBound + limit
                    while k > rest.lowerBound, !chars[k].isWhitespace { k -= 1 }
                    let piece: Range<Int>, next: Int
                    if k > rest.lowerBound {
                        piece = rest.lowerBound..<k
                        var j = k
                        while j < rest.upperBound, chars[j].isWhitespace { j += 1 }
                        next = j
                    } else { piece = rest.lowerBound..<(rest.lowerBound + limit); next = piece.upperBound }
                    let t = String(chars[piece]).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !t.isEmpty { out.append(t) }
                    rest = next..<rest.upperBound
                }
                if !rest.isEmpty { cur = rest }
            } else if let c = cur, s.upperBound - c.lowerBound <= limit {
                cur = c.lowerBound..<s.upperBound
            } else { flush(); cur = s }
        }
        flush()
        return out
    }

    /// One balloon of a text, on the action's own clock (seconds from its start).
    struct Piece: Equatable { var text: String; var from: Double; var to: Double }

    /// Characters a second: words given their own `seconds` faster than this are noted by `--check` (RM7, D-0076). The
    /// subtitle guides' adult limit (Netflix's English is 20); the reading formula above never goes past 14.
    static let fastReadingRate = 20.0

    /// The note for words shown for their own written seconds, or nil when no balloon goes faster than
    /// `fastReadingRate`. `balloons` are the pieces as shown (one for a caption or a card), each with its own span; the
    /// fastest is named, with the seconds for the whole text that would bring it to the rate (the pieces share the
    /// seconds in proportion, so every balloon goes as fast as the fastest's rate over the same factor).
    /// `most` is the most seconds the text may be given; a text that would need more is told to shorten its words.
    static func readingNote(_ label: String, balloons: [Piece], most: Double = StagePlay.maxActionSeconds) -> String? {
        let total = balloons.reduce(0) { $0 + max(0, $1.to - $1.from) }
        func g(_ x: Double) -> String { String(format: "%g", (x * 10).rounded() / 10) }
        var fastest: (k: Int, chars: Int, secs: Double, rate: Double)? = nil
        for (k, b) in balloons.enumerated() {
            let n = b.text.trimmingCharacters(in: .whitespacesAndNewlines).count, d = max(0, b.to - b.from)
            guard n > 0 else { continue }
            let r = d > 0 ? Double(n) / d : .infinity
            if r > fastReadingRate, r > (fastest?.rate ?? 0) { fastest = (k, n, d, r) }
        }
        guard let f = fastest else { return nil }
        let which = balloons.count > 1 ? "balloon \(f.k + 1) of \(balloons.count) has " : ""
        let need = f.rate.isFinite ? (total * f.rate / fastReadingRate * 10).rounded(.up) / 10 : nil
        let speed = f.rate.isFinite ? ", \(g(f.rate)) a second" : ""
        let whole = balloons.count > 1 ? " for the whole text" : ""
        let fix = need.map { $0 <= most ? "; \(g($0)) seconds\(whole) would do" : "; even \(g(most)) seconds\(whole), the most it may have, is too fast: shorten the words" } ?? ""
        return "note: \(label): \(which)\(f.chars) characters in \(g(f.secs)) seconds\(speed), faster than the "
            + "\(Int(fastReadingRate)) a second most people can read\(fix)"
    }

    /// The pieces of a text, following one another, each for its own reading time. With `seconds`, that is the total,
    /// shared in proportion to the pieces' reading times.
    static func pieces(_ text: String, seconds: Double? = nil) -> [Piece] {
        let parts = Array(split(text).prefix(maxPieces))
        let reads = parts.map(readingSeconds)
        let total = reads.reduce(0, +)
        let k = seconds.map { total > 0 ? $0 / total : 0 } ?? 1
        var t = 0.0
        var out: [Piece] = []
        for (p, r) in zip(parts, reads) {
            out.append(Piece(text: p, from: t, to: t + r * k))
            t += r * k
        }
        return out
    }

    // MARK: the face

    /// Courier Prime from the bundle, by descriptor (no global registration); nil if it cannot be loaded.
    private static let descriptors: [Face: CTFontDescriptor] = {
        var out: [Face: CTFontDescriptor] = [:]
        for (face, name) in [(Face.regular, "CourierPrime-Regular"), (.italic, "CourierPrime-Italic")] {
            guard let url = Bundle.module.url(forResource: name, withExtension: "ttf", subdirectory: "Fonts"),
                  let list = CTFontManagerCreateFontDescriptorsFromURL(url as CFURL) as? [CTFontDescriptor],
                  let d = list.first else { continue }
            out[face] = d
        }
        return out
    }()

    /// True when the bundled face loaded (otherwise the system's monospaced font is used).
    static var bundledFaceLoaded: Bool { descriptors[.regular] != nil }

    static func font(_ face: Face, size: CGFloat) -> CTFont {
        let s = size.isFinite && size > 0 ? size : 1
        if let d = descriptors[face] { return CTFontCreateWithFontDescriptor(d, s, nil) }
        return CTFontCreateUIFontForLanguage(.userFixedPitch, s, nil) ?? CTFontCreateWithName("Menlo" as CFString, s, nil)
    }

    private static func line(_ s: String, _ font: CTFont) -> CTLine {
        CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [NSAttributedString.Key(kCTFontAttributeName as String): font]))
    }

    static func width(_ s: String, _ font: CTFont) -> CGFloat {
        CGFloat(CTLineGetTypographicBounds(line(s, font), nil, nil, nil))
    }

    /// A text wrapped to `maxWidth`: greedy by words; a word wider than the line is cut. At most `maxLines` lines.
    static func wrap(_ text: String, width maxWidth: CGFloat, font: CTFont, maxLines: Int = maxLines, drawn: Int = maxDrawn) -> [String] {
        let words = String(text.prefix(drawn)).split(whereSeparator: { $0.isWhitespace }).map(String.init)
        var lines: [String] = []
        var cur = ""
        for w in words {
            let trial = cur.isEmpty ? w : cur + " " + w
            if width(trial, font) <= maxWidth { cur = trial; continue }
            if !cur.isEmpty { lines.append(cur); cur = "" }
            var word = Substring(w)
            while word.count > 1, width(String(word), font) > maxWidth {
                var n = word.count - 1
                while n > 1, width(String(word.prefix(n)), font) > maxWidth { n -= 1 }
                lines.append(String(word.prefix(n)))
                word = word.dropFirst(n)
            }
            cur = String(word)
        }
        if !cur.isEmpty { lines.append(cur) }
        if lines.count > maxLines { lines = Array(lines.prefix(maxLines)) }
        return lines.isEmpty ? [""] : lines
    }

    // MARK: layout (pure)

    /// What is said: the text, whether it is thought, and where from: the speaker's head (its x and the top of its
    /// head, world units) or an edge of the picture.
    struct BalloonSpec: Equatable {
        var text: String
        var thought = false
        var head: CGPoint? = nil
        var side: Side? = nil
        /// The speaker wears the horns mark (D-0058): the balloon wears them too.
        var horns = false
    }

    struct CaptionSpec: Equatable {
        var text: String
        var sound = false
    }

    struct PlacedBalloon {
        var spec: BalloonSpec
        var lines: [String]
        var rect: CGRect
        var attach: Attach
        /// Where along the balloon's edge the tail's base is centred (x for the bottom, y for a side).
        var tailBase: CGFloat
        /// Where the tail ends: just above the head, or the picture's edge.
        var tip: CGPoint
        /// A thought balloon's rings (their bounding squares), from the balloon toward the tip.
        var rings: [CGRect]
        /// Inside the usable area, and clear of the balloons placed before it.
        var inside: Bool
        var clear: Bool
        /// The letter this balloon is drawn with, as a fraction of the picture's letter (1, or down to `minBalloonScale`).
        var scale: CGFloat = 1
    }

    struct PlacedCaption {
        var spec: CaptionSpec
        var lines: [String]
        var rect: CGRect
    }

    struct Layout {
        var letter: CGFloat
        var usable: CGRect
        var band: CGRect?
        var captions: [PlacedCaption]
        var balloons: [PlacedBalloon]
        /// Every balloon is inside the usable area and clear of the others.
        var fits: Bool
    }

    struct Metrics {
        let width: CGFloat
        var letter: CGFloat { 0.024 * width }
        var line: CGFloat { 1.25 * letter }
        var pad: CGFloat { 0.9 * letter }
        var textWidth: CGFloat { 0.36 * width }
        var outline: CGFloat { 0.004 * width }
        var margin: CGFloat { 0.5 * letter }
        init(view: CGRect) { width = view.width }
    }

    static func overlaps(_ a: CGRect, _ b: CGRect) -> Bool {
        a.minX < b.maxX - 1e-6 && b.minX < a.maxX - 1e-6 && a.minY < b.maxY - 1e-6 && b.minY < a.maxY - 1e-6
    }
    private static func overlapArea(_ a: CGRect, _ b: CGRect) -> CGFloat {
        let i = a.intersection(b)
        return i.isNull ? 0 : i.width * i.height
    }

    /// The balloons and captions of one moment laid out in `view` (the view's rectangle in world units, y down), the
    /// balloons in the order they started. Captions are a band along the bottom (two at once stack, the earlier above)
    /// and shrink the usable area. A balloon sits centred over its speaker's head, its bottom 1.6 letters above the
    /// head's top, and is moved to stay inside the usable area. One that would overlap an earlier one (each inflated by
    /// 0.4 letter) moves up to sit just above it; if that leaves the top it goes beside the one it hit (left, then
    /// right); if nothing fits, the position with the least overlap is kept and `fits` is false.
    static func layout(view: CGRect, balloons specs: [BalloonSpec], captions capSpecs: [CaptionSpec]) -> Layout {
        let M = Metrics(view: view)
        let L = M.letter
        let regular = font(.regular, size: L)
        let italic = font(.italic, size: L)

        // the caption band: each caption its own strip, the earlier above
        var caps: [PlacedCaption] = []
        let capPad = 0.7 * L
        var wrapped: [(CaptionSpec, [String], CGFloat)] = []
        for c in capSpecs.prefix(maxCaptions) {
            let text = c.sound ? "[" + c.text + "]" : c.text
            let lines = wrap(text, width: 0.8 * view.width, font: c.sound ? italic : regular, maxLines: 4)
            wrapped.append((c, lines, CGFloat(lines.count) * M.line + 2 * capPad))
        }
        let bandH = wrapped.reduce(0) { $0 + $1.2 }
        var cy = view.maxY - bandH
        for (c, lines, h) in wrapped {
            caps.append(PlacedCaption(spec: c, lines: lines, rect: CGRect(x: view.minX, y: cy, width: view.width, height: h)))
            cy += h
        }
        let band: CGRect? = bandH > 0 ? CGRect(x: view.minX, y: view.maxY - bandH, width: view.width, height: bandH) : nil

        let top = view.minY + headerBand + M.margin
        let usable = CGRect(x: view.minX + M.margin, y: top, width: max(0, view.width - 2 * M.margin),
                            height: max(0, view.maxY - bandH - M.margin - top))
        func clamp(_ r: CGRect) -> CGRect {
            var o = r
            o.origin.x = min(max(o.minX, usable.minX), max(usable.minX, usable.maxX - o.width))
            o.origin.y = min(max(o.minY, usable.minY), max(usable.minY, usable.maxY - o.height))
            return o
        }
        func inside(_ r: CGRect) -> Bool {
            r.minX >= usable.minX - 1e-6 && r.maxX <= usable.maxX + 1e-6 && r.minY >= usable.minY - 1e-6 && r.maxY <= usable.maxY + 1e-6
        }
        let gap = 0.8 * L, inflate = 0.4 * L
        /// Every drawn part of a balloon stays inside the view inset by the outline's width.
        let box = view.insetBy(dx: M.outline, dy: M.outline)

        var placed: [PlacedBalloon] = []
        for spec in specs.prefix(maxBalloons) {
            func hit(_ r: CGRect) -> PlacedBalloon? {
                placed.first { overlaps($0.rect.insetBy(dx: -inflate, dy: -inflate), r.insetBy(dx: -inflate, dy: -inflate)) }
            }
            func cost(_ r: CGRect) -> CGFloat { placed.reduce(0) { $0 + overlapArea($1.rect, r) } }
            func attempt(_ textW: CGFloat, _ sc: CGFloat) -> (lines: [String], chosen: CGRect, ok: Bool) {
                let Ls = L * sc
                let fnt = sc == 1 ? regular : font(.regular, size: Ls)
                let lines = wrap(spec.text, width: textW, font: fnt)
                let w = (lines.map { width($0, fnt) }.max() ?? 0) + 2 * M.pad * sc
                let h = CGFloat(lines.count) * M.line * sc + 2 * M.pad * sc
                var chosen: CGRect
                var ok: Bool
                if let side = spec.side {
                    // an offstage voice stays against its edge, from the top of the usable area; on overlap it moves down below what it hits
                    let x = side == .left ? view.minX + 1.6 * Ls : view.maxX - 1.6 * Ls - w          // 1.6 letters in from the picture's edge, as far as a balloon is above a head
                    var rect = CGRect(x: x, y: usable.minY, width: w, height: h)
                    var ys: [CGFloat] = [rect.minY]
                    var n = 0
                    while let p = hit(rect), n < 64 { rect.origin.y = p.rect.maxY + gap; ys.append(rect.minY); n += 1 }
                    ok = hit(rect) == nil && inside(rect)
                    chosen = rect
                    if !ok {
                        let cands = ys.map { CGRect(x: x, y: min(max($0, usable.minY), max(usable.minY, usable.maxY - h)), width: w, height: h) }
                        chosen = cands.min { cost($0) < cost($1) } ?? rect
                    }
                } else {
                    let hd = spec.head ?? CGPoint(x: view.midX, y: view.midY)
                    let start = clamp(CGRect(x: hd.x - w / 2, y: hd.y - 1.6 * Ls - h, width: w, height: h))
                    var rect = start
                    var last: PlacedBalloon? = nil
                    var n = 0
                    while let p = hit(rect), n < 64 { last = p; rect.origin.y = p.rect.minY - gap - h; n += 1 }
                    chosen = rect
                    ok = hit(rect) == nil && inside(rect)
                    if !ok {
                        var options: [CGRect] = []
                        if let p = last {
                            // beside the one it hit, left and then right; if that meets another balloon, beside that one, and so on
                            for dir in [CGFloat(-1), 1] where options.isEmpty {
                                var q = p
                                for _ in 0...placed.count {
                                    let x = dir < 0 ? q.rect.minX - gap - w : q.rect.maxX + gap
                                    let r = CGRect(x: x, y: start.minY, width: w, height: h)
                                    if !inside(r) { break }
                                    guard let next = hit(r) else { options.append(r); break }
                                    q = next
                                }
                            }
                        }
                        if let first = options.first { chosen = first; ok = true }
                        else {
                            // nothing fits: keep the candidate with the least overlap
                            var cands = [start, clamp(CGRect(x: start.minX, y: usable.minY, width: w, height: h))]
                            if let p = last { cands += [clamp(CGRect(x: p.rect.minX - gap - w, y: start.minY, width: w, height: h)),
                                                        clamp(CGRect(x: p.rect.maxX + gap, y: start.minY, width: w, height: h))] }
                            chosen = cands.min { cost($0) < cost($1) } ?? start
                        }
                    }
                }
                return (lines, chosen, ok)
            }
            /// The balloon at one scale of the letter, widened if an on-head balloon would come below its tail's tip.
            func solve(_ sc: CGFloat) -> (res: (lines: [String], chosen: CGRect, ok: Bool), tooLow: Bool) {
                var result = attempt(M.textWidth, sc)
                var tooLow = false
                if spec.side == nil, let hd = spec.head {
                    let tipY = hd.y - 0.4 * L * sc
                    func low(_ r: (lines: [String], chosen: CGRect, ok: Bool)) -> Bool { r.chosen.maxY > tipY + 1e-6 || !r.ok }
                    if low(result) {
                        for f in [CGFloat(0.5), 0.64] { result = attempt(f * view.width, sc); if !low(result) { break } }
                        tooLow = low(result)
                    }
                }
                return (result, tooLow)
            }
            /// Not inside the usable height (or, over a head, below the tail's tip): the letter is scaled down.
            func tooTall(_ r: (lines: [String], chosen: CGRect, ok: Bool), _ sc: CGFloat) -> Bool {
                if !inside(r.chosen) { return true }
                if spec.side == nil, let hd = spec.head { return r.chosen.maxY > hd.y - 0.4 * L * sc + 1e-6 }
                return false
            }
            var scale: CGFloat = 1
            var (result, tooLow) = solve(1)
            if tooTall(result, 1) {
                for sc in balloonScales {
                    let r = solve(sc)
                    result = r.res; tooLow = r.tooLow; scale = sc
                    if !tooTall(result, sc) { break }
                }
                if tooTall(result, scale) {
                    // too short even at the least letter: placed inside the picture anyway, top first, and not clear
                    var r = result.chosen
                    r.origin.y = max(box.minY, min(usable.minY, box.maxY - r.height))
                    r.origin.x = max(box.minX, min(r.minX, box.maxX - r.width))
                    result.chosen = r
                    tooLow = true
                }
            }
            placed.append(tail(spec, lines: result.lines, rect: result.chosen, view: view, box: box, M: M, scale: scale, inside: inside(result.chosen), clear: !tooLow && (result.ok || hit(result.chosen) == nil)))
        }
        // a tail or a ring that meets another balloon's body is no fit either
        for i in placed.indices { for j in placed.indices where i != j && tailMeets(placed[i], placed[j].rect, letter: L) { placed[i].clear = false; placed[j].clear = false } }
        let fits = placed.allSatisfy { $0.inside && $0.clear }
        return Layout(letter: L, usable: usable, band: band, captions: caps, balloons: placed, fits: fits)
    }

    /// The tail's triangle points (base left, tip, base right), or none for a thought balloon.
    static func tailTriangle(_ b: PlacedBalloon, letter L: CGFloat) -> [CGPoint]? {
        guard !b.spec.thought else { return nil }
        let hw = 0.6 * L * b.scale
        switch b.attach {
        case .bottom: return [CGPoint(x: b.tailBase - hw, y: b.rect.maxY), b.tip, CGPoint(x: b.tailBase + hw, y: b.rect.maxY)]
        case .left: return [CGPoint(x: b.rect.minX, y: b.tailBase - hw), b.tip, CGPoint(x: b.rect.minX, y: b.tailBase + hw)]
        case .right: return [CGPoint(x: b.rect.maxX, y: b.tailBase - hw), b.tip, CGPoint(x: b.rect.maxX, y: b.tailBase + hw)]
        }
    }

    /// Whether the balloon's tail triangle, or one of its rings, meets `r` (another balloon's body).
    static func tailMeets(_ b: PlacedBalloon, _ r: CGRect, letter L: CGFloat) -> Bool {
        for ring in b.rings {
            let c = CGPoint(x: ring.midX, y: ring.midY), rad = ring.width / 2
            let dx = max(r.minX - c.x, 0, c.x - r.maxX), dy = max(r.minY - c.y, 0, c.y - r.maxY)
            if dx * dx + dy * dy < rad * rad { return true }
        }
        guard let tri = tailTriangle(b, letter: L) else { return false }
        // an edge through the rectangle (Liang-Barsky), or the rectangle inside the triangle
        func segmentHits(_ p: CGPoint, _ q: CGPoint) -> Bool {
            var t0: CGFloat = 0, t1: CGFloat = 1
            let d = CGPoint(x: q.x - p.x, y: q.y - p.y)
            for (pp, qq) in [(-d.x, p.x - r.minX), (d.x, r.maxX - p.x), (-d.y, p.y - r.minY), (d.y, r.maxY - p.y)] {
                if pp == 0 { if qq < 0 { return false } }
                else { let t = qq / pp; if pp < 0 { t0 = max(t0, t) } else { t1 = min(t1, t) } }
            }
            return t0 < t1 - 1e-9
        }
        for k in 0..<3 where segmentHits(tri[k], tri[(k + 1) % 3]) {
            // an edge lying along the balloon's own edge is not another balloon's body: the test is against `r` only
            return true
        }
        let c = CGPoint(x: r.midX, y: r.midY)
        func side(_ a: CGPoint, _ b: CGPoint) -> CGFloat { (b.x - a.x) * (c.y - a.y) - (b.y - a.y) * (c.x - a.x) }
        let s = [side(tri[0], tri[1]), side(tri[1], tri[2]), side(tri[2], tri[0])]
        return s.allSatisfy { $0 >= 0 } || s.allSatisfy { $0 <= 0 }
    }

    private static func tail(_ spec: BalloonSpec, lines: [String], rect: CGRect, view: CGRect, box: CGRect, M: Metrics, scale: CGFloat, inside: Bool, clear: Bool) -> PlacedBalloon {
        let L = M.letter * scale
        let hw = 0.6 * L
        var attach = Attach.bottom
        var base: CGFloat
        var tip: CGPoint
        var rings: [CGRect] = []
        let r = spec.thought ? min(rect.width, rect.height) / 2 : min(0.9 * L, min(rect.width, rect.height) / 2)
        func within(_ p: CGPoint) -> CGPoint { CGPoint(x: min(max(p.x, box.minX), box.maxX), y: min(max(p.y, box.minY), box.maxY)) }
        if let side = spec.side {
            attach = side == .left ? .left : .right
            base = rect.midY
            // the arrow points off the side but stops 0.4 letter short of the edge, so it is not cut off
            tip = within(CGPoint(x: side == .left ? view.minX + 0.4 * L : view.maxX - 0.4 * L, y: rect.midY))
        } else {
            let hd = spec.head ?? CGPoint(x: view.midX, y: view.midY)
            tip = within(CGPoint(x: hd.x, y: hd.y - 0.4 * L))
            let lo = rect.minX + r + hw, hi = rect.maxX - r - hw
            base = lo <= hi ? min(max(tip.x, lo), hi) : rect.midX
        }
        if spec.thought {
            let from: CGPoint
            switch attach {
            case .bottom: from = CGPoint(x: min(max(tip.x, rect.minX + r), max(rect.minX + r, rect.maxX - r)), y: rect.maxY)
            case .left: from = CGPoint(x: rect.minX, y: rect.midY)
            case .right: from = CGPoint(x: rect.maxX, y: rect.midY)
            }
            let d = hypot(tip.x - from.x, tip.y - from.y)
            if spec.side != nil {
                // across the gap to the arrow's tip: three rings one after another, shrinking, scaled to fill it exactly
                let radii: [CGFloat] = [0.45, 0.33, 0.22]
                let k = min(1, d / (2 * L * radii.reduce(0, +) + 0.4 * L))
                let gapBetween = (d - 2 * L * k * radii.reduce(0, +)) / 2
                let dir: CGFloat = tip.x < from.x ? -1 : 1
                var at: CGFloat = 0
                for rr in radii {
                    let rad = rr * L * k
                    let cx = from.x + dir * (at + rad)
                    rings.append(CGRect(x: cx - rad, y: from.y - rad, width: 2 * rad, height: 2 * rad))
                    at += 2 * rad + gapBetween
                }
            } else {
                let shrink = min(1, d / (6 * L))
                for (u, rr) in [(0.2, 0.45), (0.5, 0.33), (0.8, 0.22)] as [(CGFloat, CGFloat)] {
                    let c = CGPoint(x: from.x + (tip.x - from.x) * u, y: from.y + (tip.y - from.y) * u)
                    let rad = rr * L * shrink
                    rings.append(CGRect(x: c.x - rad, y: c.y - rad, width: 2 * rad, height: 2 * rad))
                }
            }
            // nothing sticks out of the picture
            rings = rings.map { q in
                var o = q
                o.origin.x = min(max(o.minX, box.minX), max(box.minX, box.maxX - o.width))
                o.origin.y = min(max(o.minY, box.minY), max(box.minY, box.maxY - o.height))
                return o
            }
        }
        return PlacedBalloon(spec: spec, lines: lines, rect: rect, attach: attach, tailBase: base, tip: tip, rings: rings, inside: inside, clear: clear, scale: scale)
    }

    // MARK: cards (pure)

    enum CardPart: Equatable { case title, line, notice }
    struct PlacedCardLine { var text: String; var size: CGFloat; var rect: CGRect; var part: CardPart = .line }
    /// `fits` is false only for a long title (over `shortTitleChars`) whose card is too full even at the smallest
    /// title size; it is then laid out at that size anyway, centred, and may run past the border.
    struct CardLayout { var border: CGRect; var lines: [PlacedCardLine]; var fits = true }

    /// A card: the whole picture is paper, with a plum border inset 0.02 of the width; the title at 2.6 letters,
    /// centred, and the lines at 1.3 letters below it. The block is centred in the picture.
    ///
    /// A title of at most `shortTitleChars` is laid out as it always was (D1, D-0058). A longer one (CT1, D-0064) is
    /// fitted: its block (title, lines and any notice) must lie one letter inside the border, top and bottom. The
    /// title's size alone steps down through `titleScales`, the same size for each of its lines, and the lines keep
    /// theirs. A card with a rights notice that still doesn't fit then scales its lines and notice as before
    /// (`noticeScales`), the title trying its steps again at each.
    static func cardLayout(view: CGRect, card: HouseCard) -> CardLayout {
        guard card.title.count <= shortTitleChars else { return fittedCardLayout(view: view, card: card) }
        let first = cardLayout(view: view, card: card, scale: 1)
        guard card.notice != nil else { return first.layout }
        // a card with a rights notice (D-0058) scales its letters down in steps until the block fits inside the border
        let room = view.height - 2 * 0.02 * view.width
        if first.height <= room { return first.layout }
        var last = first.layout
        for k in noticeScales {
            let l = cardLayout(view: view, card: card, scale: k)
            last = l.layout
            if l.height <= room { break }
        }
        return last
    }

    /// The scales a card with a notice tries, in order, when it doesn't fit at its own size.
    static let noticeScales: [CGFloat] = [0.9, 0.8, 0.7, 0.6, 0.5, 0.45, 0.4, 0.35, 0.3]

    /// The height a long title's card block may take: inside the border, one letter clear of it top and bottom.
    static func cardRoom(view: CGRect) -> CGFloat {
        view.height - 2 * 0.02 * view.width - 2 * Metrics(view: view).letter
    }

    /// A long title's card (over `shortTitleChars`), fitted as `cardLayout(view:card:)` says.
    static func fittedCardLayout(view: CGRect, card: HouseCard) -> CardLayout {
        let room = cardRoom(view: view)
        let words = String(card.title.prefix(maxDrawn).filter { !$0.isWhitespace })
        var last: CardLayout? = nil
        for k in [1] + (card.notice == nil ? [] : noticeScales) {
            for ts in titleScales {
                let l = cardLayout(view: view, card: card, scale: k, titleScale: ts)
                // a step that fits but cut words at the line cap (a narrow frame) doesn't count
                let whole = l.layout.lines.filter { $0.part == .title }.map(\.text).joined().filter { !$0.isWhitespace } == words
                if whole, l.height <= room + 1e-6 { return l.layout }
                last = l.layout
            }
        }
        var out = last ?? cardLayout(view: view, card: card, scale: 1).layout
        out.fits = false
        return out
    }

    static func cardLayout(view: CGRect, card: HouseCard, scale: CGFloat, titleScale: CGFloat = 1) -> (layout: CardLayout, height: CGFloat) {
        let M = Metrics(view: view), L = M.letter * scale
        let ts = 2.6 * L * titleScale, ls = 1.3 * L
        let maxW = 0.8 * view.width
        let titleLines = card.title.count <= shortTitleChars ? 4 : maxLongTitleLines
        let items: [(String, CGFloat)] = wrap(card.title, width: maxW, font: font(.regular, size: ts), maxLines: titleLines).map { ($0, ts) }
        let gap = L
        let heights = items.map { $0.1 * 1.25 }
        var total = heights.reduce(0, +)
        var lineItems: [(String, CGFloat)] = []
        for l in card.lines.prefix(maxCardLines) { for w in wrap(l, width: maxW, font: font(.regular, size: ls), maxLines: 3) { lineItems.append((w, ls)) } }
        if !lineItems.isEmpty { total += gap + CGFloat(lineItems.count) * ls * 1.25 }
        // a reel's rights notice (D-0058): under the lines, at the letter size, up to `maxNoticeLines` lines
        let ns = L
        let noticeItems: [(String, CGFloat)] = card.notice.map { wrap($0, width: maxW, font: font(.regular, size: ns), maxLines: maxNoticeLines, drawn: HouseReel.maxNoticeChars).map { ($0, ns) } } ?? []
        if !noticeItems.isEmpty { total += 1.5 * gap + CGFloat(noticeItems.count) * ns * 1.25 }
        var y = view.midY - total / 2
        var out: [PlacedCardLine] = []
        for (i, it) in items.enumerated() {
            out.append(PlacedCardLine(text: it.0, size: it.1, rect: CGRect(x: view.minX, y: y, width: view.width, height: heights[i]), part: .title))
            y += heights[i]
        }
        if !lineItems.isEmpty { y += gap }
        for it in lineItems {
            let h = it.1 * 1.25
            out.append(PlacedCardLine(text: it.0, size: it.1, rect: CGRect(x: view.minX, y: y, width: view.width, height: h), part: .line))
            y += h
        }
        if !noticeItems.isEmpty { y += 1.5 * gap }
        for it in noticeItems {
            let h = it.1 * 1.25
            out.append(PlacedCardLine(text: it.0, size: it.1, rect: CGRect(x: view.minX, y: y, width: view.width, height: h), part: .notice))
            y += h
        }
        return (CardLayout(border: view.insetBy(dx: 0.02 * view.width, dy: 0.02 * view.width), lines: out), total)
    }

    // MARK: drawing

    /// Sets `ctx` (a bitmap of `size` pixels, y up) to the view's world units, y down, as HouseFrame.draw does, and
    /// runs `body`.
    static func withWorld(_ ctx: CGContext, size: CGSize, viewBox vb: CGRect, _ body: () -> Void) {
        ctx.saveGState()
        let W = size.width, H = size.height
        ctx.translateBy(x: 0, y: H); ctx.scaleBy(x: 1, y: -1)
        let k = min(W / vb.width, H / vb.height)
        ctx.translateBy(x: (W - vb.width * k) / 2, y: (H - vb.height * k) / 2)
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: -vb.minX, y: -vb.minY)
        ctx.setLineJoin(.round); ctx.setLineCap(.round)
        body()
        ctx.restoreGState()
    }

    /// One line of text centred on `centreX` in a box from `top`, `lineHeight` tall (the context is y down).
    private static func drawLine(_ s: String, font: CTFont, centreX: CGFloat, top: CGFloat, lineHeight: CGFloat, in ctx: CGContext) {
        let l = line(s, font)
        var asc: CGFloat = 0, desc: CGFloat = 0
        let w = CGFloat(CTLineGetTypographicBounds(l, &asc, &desc, nil))
        ctx.saveGState()
        ctx.setFillColor(plum)
        ctx.textMatrix = CGAffineTransform(scaleX: 1, y: -1)
        ctx.textPosition = CGPoint(x: centreX - w / 2, y: top + (lineHeight - (asc + desc)) / 2 + asc)
        CTLineDraw(l, ctx)
        ctx.restoreGState()
    }

    static func balloonPath(_ b: PlacedBalloon, letter L: CGFloat, withTail: Bool = true) -> CGPath {
        let r = b.rect, hw = withTail ? 0.6 * L * b.scale : 0
        let rad = b.spec.thought ? min(r.width, r.height) / 2 : min(0.9 * L * b.scale, min(r.width, r.height) / 2)
        let p = CGMutablePath()
        p.move(to: CGPoint(x: r.minX + rad, y: r.minY))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.minY), tangent2End: CGPoint(x: r.maxX, y: r.minY + rad), radius: rad)
        if withTail && b.attach == .right && !b.spec.thought {
            p.addLine(to: CGPoint(x: r.maxX, y: b.tailBase - hw)); p.addLine(to: b.tip); p.addLine(to: CGPoint(x: r.maxX, y: b.tailBase + hw))
        }
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.maxX - rad, y: r.maxY), radius: rad)
        if withTail && b.attach == .bottom && !b.spec.thought {
            p.addLine(to: CGPoint(x: b.tailBase + hw, y: r.maxY)); p.addLine(to: b.tip); p.addLine(to: CGPoint(x: b.tailBase - hw, y: r.maxY))
        }
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY - rad), radius: rad)
        if withTail && b.attach == .left && !b.spec.thought {
            p.addLine(to: CGPoint(x: r.minX, y: b.tailBase + hw)); p.addLine(to: b.tip); p.addLine(to: CGPoint(x: r.minX, y: b.tailBase - hw))
        }
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.minY), tangent2End: CGPoint(x: r.minX + rad, y: r.minY), radius: rad)
        p.closeSubpath()
        return p
    }

    /// Paints the captions and balloons of a layout into `ctx` (already in world units, y down).
    static func drawText(_ lay: Layout, view: CGRect, in ctx: CGContext) {
        let M = Metrics(view: view), L = M.letter
        let regular = font(.regular, size: L), italic = font(.italic, size: L)
        ctx.setLineWidth(M.outline)
        for c in lay.captions {
            ctx.setFillColor(paper)
            ctx.fill(c.rect)
            ctx.setStrokeColor(plum)
            ctx.move(to: CGPoint(x: c.rect.minX, y: c.rect.minY)); ctx.addLine(to: CGPoint(x: c.rect.maxX, y: c.rect.minY)); ctx.strokePath()
            let pad = (c.rect.height - CGFloat(c.lines.count) * M.line) / 2
            for (i, s) in c.lines.enumerated() {
                drawLine(s, font: c.spec.sound ? italic : regular, centreX: c.rect.midX, top: c.rect.minY + pad + CGFloat(i) * M.line, lineHeight: M.line, in: ctx)
            }
        }
        ctx.setFillColor(paper); ctx.setStrokeColor(plum)
        // a marked speaker's balloon (D-0058) has a red ring outside its plum outline (the owner's pick, deck
        // balloon-border-2026-12-22): a wide red stroke that the tail and body then cover inside
        for b in lay.balloons where b.spec.horns {
            ctx.saveGState()
            ctx.setStrokeColor(HouseHorns.red.cgColor); ctx.setLineWidth(3 * M.outline)
            ctx.addPath(balloonPath(b, letter: L)); ctx.strokePath()
            for ring in b.rings { ctx.addEllipse(in: ring); ctx.strokePath() }
            ctx.restoreGState()
        }
        // tails and rings first, then every body (covering any tail that runs under it), then the words
        for b in lay.balloons {
            if let t = tailTriangle(b, letter: L) {
                ctx.move(to: t[0]); ctx.addLine(to: t[1]); ctx.addLine(to: t[2]); ctx.closePath(); ctx.drawPath(using: .fillStroke)
            }
            for ring in b.rings { ctx.addEllipse(in: ring); ctx.drawPath(using: .fillStroke) }
        }
        // a marked speaker's balloon wears horns on its top edge, drawn before the body so their feet are under it,
        // and kept below the header band (D-0058)
        if lay.balloons.contains(where: \.spec.horns) {
            ctx.saveGState()
            ctx.clip(to: CGRect(x: view.minX, y: view.minY + headerBand, width: view.width, height: view.height - headerBand))
            ctx.setFillColor(HouseHorns.red.cgColor)
            for b in lay.balloons where b.spec.horns {
                for h in HouseHorns.balloonHorns(b.rect, letter: L) { ctx.addPath(h); ctx.drawPath(using: .fillStroke) }
            }
            ctx.restoreGState()
            ctx.setFillColor(paper); ctx.setStrokeColor(plum)
        }
        for b in lay.balloons {
            ctx.addPath(balloonPath(b, letter: L, withTail: false)); ctx.drawPath(using: .fillStroke)
            // the body's outline runs across the tail's base: paper over that stretch
            if let t = tailTriangle(b, letter: L) {
                let ow = M.outline
                let patch: CGRect
                switch b.attach {
                case .bottom: patch = CGRect(x: t[0].x + ow, y: b.rect.maxY - ow, width: t[2].x - t[0].x - 2 * ow, height: 2 * ow)
                case .left: patch = CGRect(x: b.rect.minX - ow, y: t[0].y + ow, width: 2 * ow, height: t[2].y - t[0].y - 2 * ow)
                case .right: patch = CGRect(x: b.rect.maxX - ow, y: t[0].y + ow, width: 2 * ow, height: t[2].y - t[0].y - 2 * ow)
                }
                ctx.fill(patch)
            }
        }
        for b in lay.balloons {
            let f = b.scale == 1 ? regular : font(.regular, size: L * b.scale)
            for (i, s) in b.lines.enumerated() {
                drawLine(s, font: f, centreX: b.rect.midX, top: b.rect.minY + M.pad * b.scale + CGFloat(i) * M.line * b.scale, lineHeight: M.line * b.scale, in: ctx)
            }
        }
    }

    /// Paints a card over the whole view.
    static func drawCard(_ lay: CardLayout, view: CGRect, in ctx: CGContext) {
        ctx.setFillColor(paper)
        ctx.fill(view.insetBy(dx: -1, dy: -1))
        ctx.setStrokeColor(plum); ctx.setLineWidth(0.006 * view.width)
        ctx.stroke(lay.border)
        for l in lay.lines { drawLine(l.text, font: font(.regular, size: l.size), centreX: l.rect.midX, top: l.rect.minY, lineHeight: l.rect.height, in: ctx) }
    }
}
