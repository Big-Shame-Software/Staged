import XCTest
import CoreGraphics
import CoreText
@testable import StageCore

/// Words on signs (SG1, FORMAT-2 §17, D-0072): a drawing names its sign boards, a reel's piece gives a board its words,
/// and they are lettered in Courier Prime, fitted to the board, ink or paper by contrast, never mirrored, just over the
/// piece. The fixtures are Tests/signs/: copies of house drawings with the sign block HouseStyle is to add, and the
/// reels `sg1-signs` and `sg1-problems`.
final class HouseSignTests: XCTestCase {
    static let signs = HouseGoldenTests.house.deletingLastPathComponent().appendingPathComponent("signs")
    static let recipes = signs.appendingPathComponent("catalogue/recipes")
    static let reels = signs.appendingPathComponent("reels")

    func recipe(_ use: String) throws -> HouseRecipe {
        try HouseRecipe(data: Data(contentsOf: Self.recipes.appendingPathComponent(use + ".json")))
    }
    func recipeJSON(_ use: String) throws -> [String: Any] {
        try JSONSerialization.jsonObject(with: Data(contentsOf: Self.recipes.appendingPathComponent(use + ".json"))) as! [String: Any]
    }
    func reel(_ n: String) throws -> HouseReel { try HouseReel(path: Self.reels.appendingPathComponent(n + ".reel").path) }

    /// One item drawn by HouseScene on its own, in a street scene at `time`.
    func itemMarks(_ item: [String: Any], time: String = "day") throws -> [HouseMark] {
        let sc = try HouseScene(json: ["format": "house-scene/1", "scene": ["id": "t", "time": time, "frame": "street", "items": [item]]])
        let r = try recipe(item["use"] as! String)
        return try sc.item(item, r) { try self.recipe($0) }.0
    }
    func signMarks(_ m: [HouseMark]) -> [HouseMark] { m.filter { $0.part == "sign" } }
    func box(_ m: [HouseMark]) -> CGRect { m.map { $0.path.boundingBoxOfPath }.reduce(CGRect.null) { $0.union($1) } }
    func points(_ p: CGPath) -> [CGPoint] {
        var out: [CGPoint] = []
        p.applyWithBlock { e in
            let n: Int
            switch e.pointee.type {
            case .moveToPoint, .addLineToPoint: n = 1
            case .addQuadCurveToPoint: n = 2
            case .addCurveToPoint: n = 3
            default: n = 0
            }
            for k in 0..<n { out.append(e.pointee.points[k]) }
        }
        return out
    }
    static let grocer: [String: Any] = ["use": "stock/settings/grocer-s-shop", "x": 300, "y": 1450, "sign": "Hartley's Grocer"]

    // MARK: 1. the recipe block

    func testTheBoardsAreReadFromTheRecipe() throws {
        let g = try recipe("stock/settings/grocer-s-shop")
        XCTAssertEqual(g.signBoards, [HouseSignBoard(box: CGRect(x: 326, y: 696, width: 348, height: 48), colour: .body)])
        let two = try recipe("sg1/settings/two-boards")
        XCTAssertEqual(two.signBoards?.map(\.colour), [.body, .black])
        XCTAssertNil(try recipe("stock/settings/shop-door").signBoards, "a drawing without the block has no boards")
    }

    func testTheBlockIsReadStrictly() throws {
        let base = try recipeJSON("stock/settings/grocer-s-shop")
        let board: [String: Any] = ["box": [326, 696, 348, 48]]
        let refused: [(Any, String)] = [
            ("boards", "not an object"),
            (["boards": [board], "extra": 1], "a key but boards"),
            (["boards": []], "no boards"),
            (["boards": Array(repeating: board, count: 5)], "five boards"),
            (["boards": [1]], "a board that isn't an object"),
            (["boards": [["box": [326, 696, 348, 48], "font": "x"]]], "a key but box and colour"),
            (["boards": [["colour": "body"]]], "no box"),
            (["boards": [["box": [326, 696, 348]]]], "three numbers"),
            (["boards": [["box": [326, 696, 348, "48"]]]], "a number as text"),
            (["boards": [["box": [326, 696, 348, true]]]], "true as a number"),
            (["boards": [["box": [326, 696, 348, 9]]]], "under 10 high"),
            (["boards": [["box": [326, 696, 40, 48]]]], "narrower than high"),
            (["boards": [["box": [-1, 696, 348, 48]]]], "left of the canvas"),
            (["boards": [["box": [700, 696, 348, 48]]]], "past the canvas's right"),
            (["boards": [["box": [326, 696, 348, 48], "colour": "red"]]], "a colour that isn't body, accent or black"),
        ]
        for (block, why) in refused {
            var o = base; o["sign"] = block
            XCTAssertThrowsError(try HouseRecipe(json: o), why)
        }
        var o = base; o["sign"] = ["boards": [["box": [0, 0, 1000, 1000], "colour": "accent"]]]
        XCTAssertNoThrow(try HouseRecipe(json: o), "a box the whole canvas, accent")
    }

    // MARK: 2. the words

    func testAStringLettersTheFirstBoardAndAListEachInTurn() throws {
        let two = try recipe("sg1/settings/two-boards").signBoards
        XCTAssertEqual(HouseSign.read("Corbury", boards: two).words, ["Corbury", nil])
        XCTAssertEqual(HouseSign.read(["", "Fresh"], boards: two).words, [nil, "Fresh"])
        XCTAssertEqual(HouseSign.read(["Corbury Bakery", "Fresh"], boards: two).words, ["Corbury Bakery", "Fresh"])
        XCTAssertEqual(HouseSign.read(["A", "B", "C"], boards: two).problems, ["sign has words for 3 boards, but its drawing has 2"])
        XCTAssertEqual(HouseSign.read("Door", boards: nil).problems, ["sign: its drawing has no sign boards"])
    }

    func testTheCharactersAreAllInCourierPrime() throws {
        let f = HouseText.font(.regular, size: 2048)
        XCTAssertTrue(HouseText.bundledFaceLoaded)
        for c in HouseSign.allowed {
            var u = Array(String(UnicodeScalar(c)!).utf16), g = [CGGlyph](repeating: 0, count: u.count)
            XCTAssertTrue(CTFontGetGlyphsForCharacters(f, &u, &g, u.count) && g[0] != 0, String(format: "U+%04X", c))
        }
        XCTAssertEqual(HouseSign.allowed.count, 95 + 223 - 4 + 7)
        for c: UInt32 in [0x09, 0x0a, 0xad, 0x138, 0x149, 0x17f, 0x1f600] { XCTAssertFalse(HouseSign.allowed.contains(c)) }
    }

    func testTheMetricsAreCourierPrimes() throws {
        let f = HouseText.font(.regular, size: 2048)
        XCTAssertEqual(CTFontGetUnitsPerEm(f), 2048)
        XCTAssertEqual(CTFontGetCapHeight(f), HouseSign.capRatio * 2048, accuracy: 0.5)
        for s in ["A", "i", "W", " ", "é", "\u{2019}", "&"] {
            var u = Array(s.utf16), g = [CGGlyph](repeating: 0, count: 1), adv = CGSize.zero
            XCTAssertTrue(CTFontGetGlyphsForCharacters(f, &u, &g, 1))
            CTFontGetAdvancesForGlyphs(f, .horizontal, &g, &adv, 1)
            XCTAssertEqual(adv.width, HouseSign.advanceRatio * 2048, accuracy: 0.01, "every glyph advances alike: \(s)")
        }
    }

    // MARK: 3. fit and size

    func testTheWordsFitTheBoardAndStopAtTheSmallestSize() {
        let b = CGRect(x: 326, y: 696, width: 348, height: 48)
        let f4 = HouseSign.size(characters: 4, box: b)
        XCTAssertEqual(f4.largest, 0.5 * 48 / HouseSign.capRatio, accuracy: 1e-9)
        XCTAssertEqual(f4.size, f4.largest, "short words stand at the largest size: capitals half the board")
        XCTAssertEqual(f4.smallest, f4.largest / 2, accuracy: 1e-9)
        let f16 = HouseSign.size(characters: 16, box: b)
        XCTAssertEqual(f16.size * HouseSign.advanceRatio * 16, 348 - 24, accuracy: 1e-9, "a longer line fills the board less a quarter-height at each end")
        XCTAssertEqual(HouseSign.most(b), 26)
        XCTAssertEqual(HouseSign.read("A" + String(repeating: "b", count: 25), boards: [HouseSignBoard(box: b, colour: .body)]).problems, [])
        XCTAssertEqual(HouseSign.read(String(repeating: "b", count: 27), boards: [HouseSignBoard(box: b, colour: .body)]).problems,
                       ["sign is too long for its board even at the smallest size: at most 26 characters fit"])
        XCTAssertEqual(HouseSign.most(CGRect(x: 326, y: 686, width: 348, height: 38)), 33, "the café's panel")
        XCTAssertEqual(HouseSign.most(CGRect(x: 356, y: 772, width: 288, height: 28)), 37, "the brick store's board")
    }

    func testTheLettersSitInsideTheBoardCentred() throws {
        let m = signMarks(try itemMarks(Self.grocer))
        XCTAssertEqual(m.count, 1)
        let board = CGRect(x: 326, y: 1166, width: 348, height: 48)         // the drawing's left edge is 300, its ground 980
        let b = box(m)
        XCTAssertTrue(board.contains(b), "\(b) inside \(board)")
        XCTAssertEqual(b.midX, board.midX, accuracy: 3, "centred across")
        // the capitals of a line of capitals stand centred on the board's middle
        var item = Self.grocer; item["sign"] = "HARTLEY"
        let caps = box(signMarks(try itemMarks(item)))
        XCTAssertEqual(caps.midY, board.midY, accuracy: 0.6)
        XCTAssertEqual(caps.height, board.height / 2, accuracy: 0.6, "capitals half the board")
    }

    // MARK: 4. colour

    func testInkOrPaperByContrastWithTheBoardNeverBlackOnBlack() throws {
        func letters(_ use: String, _ i: Int = 0) throws -> HouseRGB {
            let r = try recipe(use); return HouseSign.letters(on: r.signBoards![i], body: r.bodyColour)
        }
        XCTAssertEqual(try letters("stock/settings/grocer-s-shop"), HouseSign.ink)
        XCTAssertEqual(try letters("stock/settings/bakery"), HouseSign.ink)
        XCTAssertEqual(try letters("stock/settings/cafe-front"), HouseSign.ink)
        XCTAssertEqual(try letters("ethan-frome/settings/brick-store"), HouseSign.paper)
        XCTAssertEqual(try letters("sg1/settings/black-board"), HouseSign.paper, "a black board takes paper letters")
        XCTAssertEqual(try letters("sg1/settings/two-boards", 1), HouseSign.paper)
        XCTAssertEqual(try letters("sg1/settings/signed-van"), HouseSign.paper)
        for grey in 0...255 {
            let c = HouseRGB(r: grey, g: grey, b: grey)
            let l = HouseSign.letters(on: HouseSignBoard(box: .zero, colour: .body), body: c)
            XCTAssertGreaterThanOrEqual(HouseSign.contrast(l, c), max(HouseSign.contrast(HouseSign.ink, c), HouseSign.contrast(HouseSign.paper, c)) - 1e-12)
        }
    }

    func testTheLettersTakeTheScenesLightAsTheBoardDoes() throws {
        for time in ["day", "night", "dawn", "dim", "storm", "sunset"] {
            for (use, glow) in [("stock/settings/grocer-s-shop", false), ("ethan-frome/settings/brick-store", false), ("ethan-frome/settings/brick-store", true)] {
                let r = try recipe(use)
                var item: [String: Any] = ["use": use, "x": 300, "y": 1450, "sign": "Eady's"]
                if glow { item["glow"] = true }
                let m = signMarks(try itemMarks(item, time: time))
                let want = HouseWorld.env(HouseSign.letters(on: r.signBoards![0], body: r.bodyColour), time: time, glowing: glow, actor: false)
                XCTAssertEqual(m.first?.paint, .fill(want, edge: nil), "\(use) \(time) glow \(glow)")
            }
        }
        // a LIT variant doesn't light the words
        let lit = signMarks(try itemMarks(["use": "ethan-frome/settings/brick-store", "x": 300, "y": 1450, "variant": "LIT", "sign": "Eady's"], time: "night"))
        XCTAssertEqual(lit.first?.paint, .fill(HouseWorld.env(HouseSign.paper, time: "night", glowing: false, actor: false), edge: nil))
    }

    // MARK: 5. never mirrored

    func testAFlippedPieceMirrorsTheBoardButNeverTheWords() throws {
        let item: [String: Any] = ["use": "stock/settings/bakery", "x": 720, "y": 1450, "sign": "Eady's"]
        var flipped = item; flipped["flip"] = true
        let a = signMarks(try itemMarks(item)), b = signMarks(try itemMarks(flipped))
        let r = try recipe("stock/settings/bakery"), sp = HouseRig.span(r)
        let board = r.signBoards![0].box
        let dx = (sp.left + sp.right - board.maxX) - board.minX                     // the box mirrored across the drawing
        let pa = points(a[0].path), pb = points(b[0].path)
        XCTAssertEqual(pa.count, pb.count)
        for (p, q) in zip(pa, pb) {
            XCTAssertEqual(q.x, p.x + dx, accuracy: 1e-6, "the same letters, moved, not mirrored")
            XCTAssertEqual(q.y, p.y, accuracy: 1e-6)
        }
        // a vehicle facing away from its drawing: the same rule
        let v: [String: Any] = ["use": "sg1/settings/signed-van", "x": 500, "y": 1640, "sign": "Frome & Sons"]
        var vf = v; vf["flip"] = true
        let va = points(signMarks(try itemMarks(v))[0].path), vb = points(signMarks(try itemMarks(vf))[0].path)
        let dxs = zip(va, vb).map { $1.x - $0.x }
        XCTAssertEqual((dxs.max() ?? 0) - (dxs.min() ?? 0), 0, accuracy: 1e-6, "every point moved alike: no mirror")
        // a scaled piece: the letters scale with it
        var big = item; big["scale"] = 2
        XCTAssertEqual(box(signMarks(try itemMarks(big))).width, 2 * box(a).width, accuracy: 0.01)
    }

    func testALeanTurnsTheWordsWithTheBoard() throws {
        let item: [String: Any] = ["use": "stock/settings/cafe-front", "x": 1140, "y": 1450, "sign": "Cafe"]
        var leaning = item; leaning["lean"] = 10
        let a = points(signMarks(try itemMarks(item))[0].path), b = points(signMarks(try itemMarks(leaning))[0].path)
        let r = try recipe("stock/settings/cafe-front"), sp = HouseRig.span(r)
        let pivot = CGPoint(x: 1140 + (sp.right - sp.left) / 2, y: 1450)
        let turn = CGAffineTransform(translationX: pivot.x, y: pivot.y).rotated(by: 10 * .pi / 180).translatedBy(x: -pivot.x, y: -pivot.y)
        for (p, q) in zip(a, b) {
            let t = p.applying(turn)
            XCTAssertEqual(q.x, t.x, accuracy: 1e-3); XCTAssertEqual(q.y, t.y, accuracy: 1e-3)
        }
    }

    // MARK: 6. the layer

    func testTheWordsAreDrawnRightAfterThePiecesOwnMarks() throws {
        let m = try itemMarks(Self.grocer)
        XCTAssertEqual(m.last?.part, "sign", "the last of the piece's marks")
        XCTAssertEqual(m.filter { $0.part == "sign" }.count, 1)
        // in a scene, the walker drawn after the fronts covers the words; the words are drawn before any of the walker
        let r = try reel("sg1-signs")
        let f = try HouseReel.render(r.plans[0], t: 0, recipes: r.recipes)
        let firstSign = f.marks.firstIndex { $0.part == "sign" }!, lastSign = f.marks.lastIndex { $0.part == "sign" }!
        XCTAssertEqual(f.marks.filter { $0.part == "sign" }.count, 3)
        XCTAssertLessThan(firstSign, lastSign)
        let walkerMarks = f.marks.indices.filter { i in f.marks[i].part.hasPrefix("leg") || f.marks[i].part.hasPrefix("arm") }
        XCTAssertFalse(walkerMarks.isEmpty)
        XCTAssertGreaterThan(walkerMarks.min()!, lastSign, "the walker is drawn over the signs")
    }

    // MARK: 7. no sign, a bad sign

    func testAPieceWithoutWordsOrWithBadWordsDrawsAsBefore() throws {
        var plain = Self.grocer; plain["sign"] = nil
        let before = try itemMarks(plain)
        XCTAssertTrue(signMarks(before).isEmpty)
        for bad: Any in ["", 12, ["A", "B"], String(repeating: "x", count: 41), " Eady's", "Tab\there", String(repeating: "x", count: 30)] {
            var it = Self.grocer; it["sign"] = bad
            let m = try itemMarks(it)
            XCTAssertEqual(m.count, before.count, "\(bad): nothing drawn")
        }
        // words on a drawing with no boards draw nothing
        let door = try itemMarks(["use": "stock/settings/shop-door", "x": 330, "y": 1450, "sign": "Door"])
        XCTAssertTrue(signMarks(door).isEmpty)
    }

    // MARK: 8. the check

    func testTheReelChecksOk() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("sg1-signs.reel").path)
        XCTAssertEqual(c.problems, [])
        XCTAssertEqual(c.scenes, 3)
        XCTAssertEqual(c.notes, [])
    }

    func testTheChecksProblemsAndNotes() throws {
        let c = HouseReel.check(Self.reels.appendingPathComponent("sg1-problems.reel").path)
        let p = "scene problems piece "
        XCTAssertEqual(c.problems, [
            p + "p1: sign must be words, or a list of words; it is not drawn",
            p + "p2: sign is empty; it is not drawn",
            p + "p3: sign has words for 2 boards, but its drawing has 1; it is not drawn",
            p + "p4: sign: its drawing has no sign boards; it is not drawn",
            p + "p5: sign has 41 characters, more than 40; it is not drawn",
            p + "p6: sign has U+0009, a character a sign can't use; it is not drawn",
            p + "p7: sign has \"😀\", a character a sign can't use; it is not drawn",
            p + "p8: sign has a space at an end, or two in a row; it is not drawn",
            p + "p9: sign has a space at an end, or two in a row; it is not drawn",
            p + "p10: sign is too long for its board even at the smallest size: at most 33 characters fit; it is not drawn",
            p + "p11: sign must be words, or a list of words; it is not drawn",
            p + "p12: sign board 2 is too long for its board even at the smallest size: at most 15 characters fit; it is not drawn",
            "scene problems actor ray: \"sign\" is not used here; it is ignored",
        ])
        XCTAssertEqual(c.notes, [
            "scene notes piece p13: sign's capitals are 4.8 units tall in the scene; it may not read",
            "scene notes piece p14: every sign board is left blank",
        ])
    }

    func testACharacterThatDoesntShowIsNamedByNumber() {
        let b = [HouseSignBoard(box: CGRect(x: 0, y: 0, width: 348, height: 48), colour: .body)]
        XCTAssertEqual(HouseSign.read("Cafe\u{0301}", boards: b).problems, ["sign has U+0301, a character a sign can't use"], "a combining accent (é typed in two parts)")
        XCTAssertEqual(HouseSign.read("A\u{00A0}B", boards: b).problems, ["sign has U+00A0, a character a sign can't use"], "a no-break space")
        XCTAssertEqual(HouseSign.read("Caf\u{00E9}", boards: b).problems, [], "é as one character")
    }

    // MARK: 9. the reel maker: the round trip

    func testTheReelMakerWritesTheSignAsTheFormatHasIt() throws {
        let url = Self.reels.appendingPathComponent("sg1-signs.reel")
        let start = try ReelDraft(data: Data(contentsOf: url))
        XCTAssertEqual(start.piece(0, 0)?.sign, ["Hartley's Grocer"])
        XCTAssertEqual(start.piece(2, 1)?.sign, ["Corbury Bakery", "Fresh"])
        XCTAssertEqual(start.piece(0, 1)?.sign, [], "a piece with no sign")
        XCTAssertFalse(start.piece(0, 0)!.keptKeys.contains("sign"), "the inspector shows it")

        var d = start
        XCTAssertFalse(d.setSign(0, 0, ["Hartley's Grocer", ""]), "the same words, a blank board after: no edit")
        XCTAssertTrue(d.setSign(0, 0, ["Hartley & Son"]))
        XCTAssertTrue(String(decoding: d.data, as: UTF8.self).contains("\"sign\": \"Hartley & Son\""))
        XCTAssertEqual(d.piece(0, 0)?.sign, ["Hartley & Son"])
        // only the one line changed
        let a = String(decoding: start.data, as: UTF8.self).split(separator: "\n"), b = String(decoding: d.data, as: UTF8.self).split(separator: "\n")
        XCTAssertEqual(a.count, b.count)
        XCTAssertEqual(zip(a, b).filter { $0 != $1 }.count, 1)

        // two boards: a list, a blank board between as ""
        XCTAssertTrue(d.setSign(2, 1, ["", "Fresh"]))
        XCTAssertEqual(d.piece(2, 1)?.sign, ["", "Fresh"])
        XCTAssertTrue(d.setSign(2, 1, ["Corbury", ""]), "the blank last board is dropped: a string")
        XCTAssertEqual(d.piece(2, 1)?.sign, ["Corbury"])
        // words on a piece that had none: placed among the format's keys; all blank removes the key
        XCTAssertTrue(d.setSign(0, 3, ["Door"]))
        XCTAssertEqual(d.piece(0, 3)?.sign, ["Door"])
        XCTAssertTrue(String(decoding: d.data, as: UTF8.self).contains("\"sign\": \"Door\""))
        XCTAssertTrue(d.setSign(0, 3, ["", ""]))
        XCTAssertNil(d.piece(0, 3)?.sign.first)
        XCTAssertFalse(d.setSign(0, 3, []), "nothing to remove")
        XCTAssertEqual(HouseReel.check(data: d.data, reelDir: Self.reels).problems, [], "it saves a reel that checks ok")

        // quotes and backslashes are written escaped and read back as typed, and the reel checks ok
        var q = start
        XCTAssertTrue(q.setSign(0, 0, ["\"Joe's\" \\ Sons"]))
        XCTAssertEqual(q.piece(0, 0)?.sign, ["\"Joe's\" \\ Sons"])
        XCTAssertTrue(String(decoding: q.data, as: UTF8.self).contains(#""sign": "\"Joe's\" \\ Sons""#))
        XCTAssertEqual(HouseReel.check(data: q.data, reelDir: Self.reels).problems, [])
        // undo is the draft before: the same bytes
        var e = start
        XCTAssertTrue(e.setSign(0, 0, ["X"]))
        e = start
        XCTAssertEqual(e.data, start.data)
        // a sign the format can't letter is written as typed and reported by the check
        var f = start
        XCTAssertTrue(f.setSign(0, 0, [String(repeating: "W", count: 30)]))
        XCTAssertEqual(HouseReel.check(data: f.data, reelDir: Self.reels).problems,
                       ["scene names piece grocer: sign is too long for its board even at the smallest size: at most 26 characters fit; it is not drawn"])
        // a sign that isn't words shows as blank and an edit replaces it
        var g = try ReelDraft(data: Data(String(decoding: start.data, as: UTF8.self).replacingOccurrences(of: "\"sign\": \"Eady's\"", with: "\"sign\": 7").utf8))
        XCTAssertEqual(g.piece(0, 2)?.sign, [])
        XCTAssertTrue(g.setSign(0, 2, ["Eady's"]))
        XCTAssertEqual(g.data, start.data)
    }
}
