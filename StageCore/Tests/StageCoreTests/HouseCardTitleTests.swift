import XCTest
import CoreGraphics
@testable import StageCore

/// Long card titles, all one size (CT1, D-0064). A title of at most 60 characters is laid out and drawn exactly as
/// before; a longer one, to 160, wraps at the title's size and only that size steps down, as far as it must, until the
/// card fits one letter inside its border. The player, the stills, the reel maker and the web export all take
/// `HouseText.cardLayout`, so these tests check that layout, its pixels, the check, and the web page's words.
final class HouseCardTitleTests: XCTestCase {
    static let wide = CGRect(x: 0, y: 0, width: 1600, height: 900)
    static let views = [wide, CGRect(x: 0, y: 0, width: 1200, height: 900), CGRect(x: 0, y: 0, width: 3200, height: 620)]

    /// The Plan 9 bridge the owner saw split in two sizes (89 characters).
    static let plan9 = "That same night, pilot Jeff and co-pilot Danny are flying a routine trip over the valley."
    static let t61 = "The house on the corner stands empty and the street is quiet."
    static let t120 = "Long after the last tram has gone by, the lamps along the avenue are still lit, and a lonely man walks home in the rain."
    static let t160 = "That same night, pilot Jeff and co-pilot Danny are flying a routine trip over the valley when a light in the sky shakes the plane, and their radio dies at once."

    func testTheTestTitlesAreTheirLengths() {
        XCTAssertEqual(Self.t61.count, 61)
        XCTAssertEqual(Self.t120.count, 120)
        XCTAssertEqual(Self.t160.count, 160)
        XCTAssertEqual(HouseText.maxTitleChars, 160)
    }

    // MARK: nothing old changes

    /// Each of these cards (a 60-character title with three 80-character lines, the Plan 9 card as HouseStyle split it
    /// before CT1, a short title, and an opening with a rights notice), at 16:9, 4:3 and a far-wide view, drawn 640
    /// wide: the FNV-1a hash of its pixels is the one `a81bf3f` (before CT1) gives.
    func testShortTitlesDrawAsBefore() {
        let cards: [HouseCard] = [
            HouseCard(title: String(repeating: "W", count: 60), lines: Array(repeating: String(repeating: "w", count: 80), count: 3)),
            HouseCard(title: "That same night, pilot Jeff and co-pilot Danny are flying a", lines: ["routine trip over the valley."]),
            HouseCard(title: "Act One"),
            HouseCard(title: "A Made-Up Street", lines: ["From an invented play"], notice: String(repeating: "Notice words here. ", count: 12)),
        ]
        let before: [UInt64] = [
            12752598803719812910, 15352724168684931590, 2826078983851222131, 13306302677430660515,
            15195208371764738926, 9699027911193759430, 2876144186578855539, 10644802067277372771,
            5580539746773915098, 9463002208991209438, 1911710648889773075, 18358456932311903686,
        ]
        var k = 0
        for v in Self.views {
            for c in cards {
                XCTAssertLessThanOrEqual(c.title.count, HouseText.shortTitleChars)
                XCTAssertEqual(Self.hash(HouseText.cardLayout(view: v, card: c), view: v), before[k], "\(c.title) at \(v.size)")
                k += 1
            }
        }
    }

    /// A short title takes the old layout's path: at its own size with no notice, whatever the card holds, and with a
    /// notice D-0058's uniform scales (which `fittedCardLayout` would not give).
    func testAShortTitleIsNeverFitted() {
        let c = HouseCard(title: String(repeating: "W", count: 60), lines: Array(repeating: String(repeating: "w", count: 80), count: 3))
        let n = HouseCard(title: String(repeating: "W", count: 60), lines: ["One"], notice: String(repeating: "Notice words here. ", count: 20))
        let wide = CGRect(x: 0, y: 0, width: 3200, height: 620)
        let a = HouseText.cardLayout(view: wide, card: n), f = HouseText.fittedCardLayout(view: wide, card: n)
        XCTAssertEqual(Set(a.lines.filter { $0.part == .title }.map(\.size)).count, 1)
        XCTAssertLessThan(a.lines[0].size, 2.6 * HouseText.Metrics(view: wide).letter, "the notice's scales apply")
        XCTAssertNotEqual(a.lines.map(\.size), f.lines.map(\.size), "not the long title's fitting")
        for v in Self.views {
            let a = HouseText.cardLayout(view: v, card: c), b = HouseText.cardLayout(view: v, card: c, scale: 1).layout
            XCTAssertEqual(a.lines.map(\.rect), b.lines.map(\.rect))
            XCTAssertEqual(a.lines.map(\.size), b.lines.map(\.size))
            XCTAssertTrue(a.fits)
        }
    }

    // MARK: long titles

    /// 61, 88 (Plan 9), 120 and 160 characters, with no lines, two lines, and three 80-character lines, at 16:9 and 4:3:
    /// the whole title is drawn, in lines at one size between the lines' size and its own, each line inside 0.8 of the
    /// width; the card's lines keep their size; and the block lies one letter inside the border.
    func testLongTitlesWrapAtOneSizeAndFit() {
        let lineSets: [[String]] = [[], ["The valley", "Night"], Array(repeating: String(repeating: "w", count: 80), count: 3)]
        for v in Self.views.prefix(2) {
            let L = HouseText.Metrics(view: v).letter
            for t in [Self.t61, Self.plan9, Self.t120, Self.t160] {
                for ls in lineSets {
                    let what = "\(t.count) characters, \(ls.count) lines, at \(v.size)"
                    let lay = HouseText.cardLayout(view: v, card: HouseCard(title: t, lines: ls))
                    XCTAssertTrue(lay.fits, what)
                    let title = lay.lines.filter { $0.part == .title }, lines = lay.lines.filter { $0.part == .line }
                    XCTAssertEqual(title.map(\.text).joined(separator: " "), t, "the whole title: \(what)")
                    XCTAssertEqual(Set(title.map(\.size)).count, 1, "one size: \(what)")
                    let ts = title[0].size
                    XCTAssertLessThanOrEqual(ts, 2.6 * L + 1e-9, what)
                    XCTAssertGreaterThanOrEqual(ts, 1.3 * L - 1e-9, what)
                    XCTAssertTrue(lines.allSatisfy { abs($0.size - 1.3 * L) < 1e-9 }, "the lines keep their size: \(what)")
                    XCTAssertEqual(lines.map(\.text).joined(), ls.joined(), what)
                    for l in lay.lines {
                        XCTAssertLessThanOrEqual(HouseText.width(l.text, HouseText.font(.regular, size: l.size)), 0.8 * v.width + 1e-6, what)
                    }
                    let block = lay.lines.map(\.rect).reduce(CGRect.null) { $0.union($1) }
                    XCTAssertGreaterThanOrEqual(block.minY, lay.border.minY + L - 1e-6, what)
                    XCTAssertLessThanOrEqual(block.maxY, lay.border.maxY - L + 1e-6, what)
                    XCTAssertEqual(block.midY, v.midY, accuracy: 1e-6, "centred: \(what)")
                }
            }
        }
    }

    /// The title steps down only as far as it must: a title that fits at its own size keeps it, and one that is
    /// stepped down would not have fitted one step larger.
    func testTheTitleStepsDownOnlyAsFarAsItMust() {
        let v = Self.wide, L = HouseText.Metrics(view: v).letter, room = HouseText.cardRoom(view: v)
        let roomy = HouseText.cardLayout(view: v, card: HouseCard(title: Self.t61))
        XCTAssertEqual(roomy.lines.first?.size, 2.6 * L, "61 characters on their own fit at the title's own size")
        var stepped = 0
        for t in [Self.t61, Self.plan9, Self.t120, Self.t160] {
            for ls in [[], ["The valley", "Night"], Array(repeating: String(repeating: "w", count: 80), count: 3)] {
                let c = HouseCard(title: t, lines: ls)
                let size = HouseText.cardLayout(view: v, card: c).lines[0].size
                let k = size / (2.6 * L)
                guard let i = HouseText.titleScales.firstIndex(where: { abs($0 - k) < 1e-9 }) else { return XCTFail("\(k) is not a step") }
                if i > 0 {
                    stepped += 1
                    let larger = HouseText.cardLayout(view: v, card: c, scale: 1, titleScale: HouseText.titleScales[i - 1])
                    XCTAssertGreaterThan(larger.height, room, "\(t.count) characters, \(ls.count) lines: one step larger doesn't fit")
                }
            }
        }
        XCTAssertGreaterThan(stepped, 0, "some of these are stepped down")
        let full = HouseText.cardLayout(view: v, card: HouseCard(title: Self.t160, lines: Array(repeating: String(repeating: "w", count: 80), count: 3)))
        XCTAssertEqual(full.lines[0].size / (2.6 * L), 0.55, accuracy: 1e-9, "the fullest card at 16:9 lands one step above the smallest (D-0064)")
    }

    /// The Plan 9 card the owner saw is one size now: its whole sentence as the title, in title-size lines.
    func testThePlan9CardIsOneSize() {
        let lay = HouseText.cardLayout(view: Self.wide, card: HouseCard(title: Self.plan9))
        XCTAssertEqual(lay.lines.map(\.part), Array(repeating: .title, count: lay.lines.count))
        XCTAssertEqual(Set(lay.lines.map(\.size)), [2.6 * HouseText.Metrics(view: Self.wide).letter], "at the title's own size")
        XCTAssertEqual(lay.lines.map(\.text).joined(separator: " "), Self.plan9)
    }

    /// A long title on an opening with a rights notice fits too; the title steps first, then the letters as before.
    func testALongTitleWithANoticeFits() {
        let notice = "Adapted from Street Scene (1929) by Elmer Rice, which is in the public domain in the United States. It may still be under copyright elsewhere, including the UK and the EU, until the end of 2037. Check its status where you live before you share or show this reel."
        for v in Self.views.prefix(2) {
            let lay = HouseText.cardLayout(view: v, card: HouseCard(title: Self.t160, lines: ["By Elmer Rice"], notice: notice))
            XCTAssertTrue(lay.fits)
            let block = lay.lines.map(\.rect).reduce(CGRect.null) { $0.union($1) }
            XCTAssertLessThanOrEqual(block.maxY, lay.border.maxY, "\(v.size)")
            XCTAssertTrue(lay.lines.filter { $0.part == .notice }.map(\.text).joined(separator: " ").hasSuffix("show this reel."))
            XCTAssertEqual(Set(lay.lines.filter { $0.part == .title }.map(\.size)).count, 1)
        }
    }

    /// Beyond the smallest step (a frame far wider than tall), the card says it doesn't fit and is drawn at that step.
    func testACardThatCannotFitSaysSo() {
        let v = CGRect(x: 0, y: 0, width: 3200, height: 620), L = HouseText.Metrics(view: v).letter
        let lay = HouseText.cardLayout(view: v, card: HouseCard(title: Self.t160, lines: ["The valley", "Night"]))
        XCTAssertFalse(lay.fits)
        XCTAssertTrue(lay.lines.filter { $0.part == .title }.allSatisfy { abs($0.size - 1.3 * L) < 1e-9 }, "at the smallest step")
        XCTAssertEqual(lay.lines.filter { $0.part == .title }.map(\.text).joined(separator: " "), Self.t160, "nothing left out")
    }

    /// A title of one unbroken run in a narrow, tall frame: no step that cuts it at the 12-line cap is taken.
    func testAStepThatCutsTheTitleIsNotTaken() {
        let v = CGRect(x: 0, y: 0, width: 400, height: 1600), t = String(repeating: "W", count: 160)
        let lay = HouseText.cardLayout(view: v, card: HouseCard(title: t))
        let title = lay.lines.filter { $0.part == .title }.map(\.text).joined()
        XCTAssertTrue(title == t || !lay.fits, "either the whole title, or a note that it doesn't fit: \(title.count) of 160 at \(lay.lines[0].size)")
    }

    // MARK: the check

    func testTheCheckTakes160AndRefuses161() throws {
        let ok = try HouseReel(path: variant("t160") { top in
            top["opening"] = ["title": Self.t160, "lines": ["One", "Two"]]
            var sc = scenes(top); sc[0]["card"] = ["title": Self.t120]; top["scenes"] = sc
        })
        XCTAssertFalse(ok.problems.contains { $0.contains("title") }, "\(ok.problems)")
        XCTAssertFalse(ok.notes.contains { $0.contains("border") }, "\(ok.notes)")
        XCTAssertEqual(ok.plans[0].opening?.title, Self.t160)
        XCTAssertEqual(ok.plans[0].card?.title, Self.t120)

        let long = try HouseReel(path: variant("t161") { top in
            top["opening"] = ["title": Self.t160 + "!"]
            var sc = scenes(top); sc[0]["card"] = ["title": Self.t160 + " Then"]; top["scenes"] = sc
        })
        XCTAssertTrue(long.problems.contains("opening title is longer than 160 characters; the rest is left out"), "\(long.problems)")
        XCTAssertTrue(long.problems.contains("scene talk: card title is longer than 160 characters; the rest is left out"), "\(long.problems)")
        XCTAssertEqual(long.plans[0].opening?.title, Self.t160)
    }

    /// The check's note, on a scene with no camera whose frame is far wider than tall: the card can't fit even with
    /// the title at its smallest size. The same title on a framed (16:9) scene gets no note.
    func testTheCheckNotesACardThatCannotFit() throws {
        let three = Array(repeating: String(repeating: "w", count: 80), count: 3)
        let r = try HouseReel(path: variant("nofit") { top in
            top["opening"] = nil
            var sc = scenes(top)
            sc[0]["camera"] = nil
            sc[0]["card"] = ["title": Self.t160, "lines": three]
            sc[1]["card"] = ["title": Self.t160, "lines": three]
            top["scenes"] = sc
        })
        let vb = try HouseReel.render(r.plans[0], t: 0, recipes: r.recipes, layoutOnly: true).viewBox
        XCTAssertGreaterThan(vb.width / vb.height, 2.5, "a frame far wider than tall")
        XCTAssertFalse(HouseText.cardLayout(view: vb, card: try XCTUnwrap(r.plans[0].card)).fits)
        XCTAssertEqual(r.notes.filter { $0.contains("border") },
                       ["note: scene talk: card does not fit inside its border, even with the title at the size of its lines; it may run past the border, so shorten the title or the lines"])
        XCTAssertTrue(r.problems.isEmpty || !r.problems.contains { $0.contains("card") }, "a note, not a problem: \(r.problems)")
    }

    // MARK: drawing

    /// The player and the stills draw what the layout says: a long card drawn by `HouseReel.image` is the layout's own
    /// drawing, and every title line is in it.
    func testAReelDrawsTheFittedCard() throws {
        let r = try HouseReel(path: variant("draw") { top in
            top["opening"] = nil
            var sc = scenes(top); sc[0]["card"] = ["title": Self.t160, "lines": ["The valley", "Night"], "seconds": 3]; top["scenes"] = sc
        })
        let img = try XCTUnwrap(r.image(scene: 0, t: 1, width: 640))
        let vb = try HouseReel.render(r.plans[0], t: 0, recipes: r.recipes, layoutOnly: true).viewBox
        let lay = HouseText.cardLayout(view: vb, card: try XCTUnwrap(r.plans[0].card))
        XCTAssertTrue(lay.fits)
        XCTAssertEqual(Self.hash(img), Self.hash(lay, view: vb, width: img.width, height: img.height))
    }

    // MARK: the web export

    /// The web page's card words are the player's layout: each line's words, size and baseline, read back from the
    /// page's SVG, match `HouseText.cardLayout` (and so the player) for a long title with two lines.
    func testTheWebExportLaysOutALongTitleAsThePlayerDoes() throws {
        let path = try variant("web") { top in
            top["opening"] = nil
            var sc = scenes(top); sc[0]["card"] = ["title": Self.t160, "lines": ["The valley", "Night"], "seconds": 2]; top["scenes"] = sc
        }
        let reel = try HouseReel(path: path)
        let vb = try HouseReel.render(reel.plans[0], t: 0, recipes: reel.recipes, layoutOnly: true).viewBox
        let lay = HouseText.cardLayout(view: vb, card: try XCTUnwrap(reel.plans[0].card))

        var o = ReelExport.Options()
        o.fps = 4
        let page = scratch().appendingPathComponent("page.html")
        _ = try ReelExport.write(try ReelExport.source(URL(fileURLWithPath: path), length: nil), to: page, options: o)
        let data = try ReelExportTests.data(try String(contentsOf: page, encoding: .utf8))
        let first = ((data["lengths"] as! [[String: Any]])[0]["scenes"] as! [[String: Any]])[0]
        let tx = first["tx"] as! [Int]
        XCTAssertEqual(tx[0], 0, "the card shows from the start")
        let svg = (data["texts"] as! [String])[tx[1]]
        XCTAssertTrue(svg.contains("tborder"))
        // each <text x=".." y=".." font-size="..">words</text>, in order
        let pattern = try NSRegularExpression(pattern: "<text x=\"([-0-9.]+)\" y=\"([-0-9.]+)\" font-size=\"([0-9.]+)\">([^<]*)</text>")
        let found = pattern.matches(in: svg, range: NSRange(svg.startIndex..., in: svg)).map { m -> (String, Double, Double) in
            func g(_ i: Int) -> String { String(svg[Range(m.range(at: i), in: svg)!]) }
            return (g(4), Double(g(2))!, Double(g(3))!)
        }
        XCTAssertEqual(found.map(\.0), lay.lines.map { ReelExport.J.xml($0.text) })
        for (f, l) in zip(found, lay.lines) {
            XCTAssertEqual(f.2, Double(l.size), accuracy: 0.001, "the size of \(l.text)")
            let font = HouseText.font(.regular, size: l.size)
            let base = Double(l.rect.minY + (l.rect.height - (CTFontGetAscent(font) + CTFontGetDescent(font))) / 2 + CTFontGetAscent(font))
            XCTAssertEqual(f.1, base, accuracy: 0.01, "the baseline of \(l.text)")
        }
        XCTAssertEqual(Set(found.prefix(lay.lines.filter { $0.part == .title }.count).map(\.2)).count, 1, "the title at one size on the page")
    }

    // MARK: helpers

    /// A folder removed when the test ends.
    func scratch() -> URL {
        let d = FileManager.default.temporaryDirectory.appendingPathComponent("ct1-tests-\(UUID().uuidString)")
        try? FileManager.default.createDirectory(at: d, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: d) }
        return d
    }

    /// HouseTextTests' fixture (`d1-text.reel`), changed by `edit`, written with an absolute catalogue; its path.
    func variant(_ name: String, _ edit: (inout [String: Any]) -> Void) throws -> String {
        var top = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: HouseTextTests.textPath))) as! [String: Any]
        top["catalogue"] = HouseGoldenTests.house.appendingPathComponent("catalogue").path
        edit(&top)
        let url = scratch().appendingPathComponent("\(name).reel")
        try JSONSerialization.data(withJSONObject: top).write(to: url)
        return url.path
    }
    func scenes(_ top: [String: Any]) -> [[String: Any]] { top["scenes"] as! [[String: Any]] }

    /// FNV-1a of a card's pixels, drawn `width` wide (or `width` by `height`).
    static func hash(_ lay: HouseText.CardLayout, view v: CGRect, width W: Int = 640, height: Int? = nil) -> UInt64 {
        let H = height ?? Int(CGFloat(W) * v.height / v.width)
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        HouseText.withWorld(ctx, size: CGSize(width: W, height: H), viewBox: v) { HouseText.drawCard(lay, view: v, in: ctx) }
        return fnv(ctx.data!.assumingMemoryBound(to: UInt8.self), W * H * 4)
    }

    static func hash(_ img: CGImage) -> UInt64 {
        let W = img.width, H = img.height
        let ctx = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.draw(img, in: CGRect(x: 0, y: 0, width: W, height: H))
        return fnv(ctx.data!.assumingMemoryBound(to: UInt8.self), W * H * 4)
    }

    static func fnv(_ p: UnsafeMutablePointer<UInt8>, _ n: Int) -> UInt64 {
        var h: UInt64 = 14695981039346656037
        for i in 0..<n { h = (h ^ UInt64(p[i])) &* 1099511628211 }
        return h
    }
}
