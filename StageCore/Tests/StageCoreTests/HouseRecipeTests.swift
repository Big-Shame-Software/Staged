import XCTest
import CoreGraphics
@testable import StageCore

/// House-style recipes (D-0027): the strict loader, the SVG path parser, the placed-piece transform and the house
/// colour rules. HouseGoldenTests compares whole drawings with HouseStyle's own renders.
final class HouseRecipeTests: XCTestCase {

    // MARK: SVG paths

    func elements(_ p: CGPath) -> [(CGPathElementType, [CGPoint])] {
        var out: [(CGPathElementType, [CGPoint])] = []
        p.applyWithBlock { e in
            let n: Int
            switch e.pointee.type {
            case .moveToPoint, .addLineToPoint: n = 1
            case .addQuadCurveToPoint: n = 2
            case .addCurveToPoint: n = 3
            case .closeSubpath: n = 0
            @unknown default: n = 0
            }
            out.append((e.pointee.type, (0..<n).map { e.pointee.points[$0] }))
        }
        return out
    }
    func points(_ d: String) throws -> [[CGPoint]] { try elements(SVGPath.parse(d)).map(\.1) }
    func assertBox(_ d: String, _ r: CGRect, accuracy: CGFloat = 0.05, file: StaticString = #filePath, line: UInt = #line) throws {
        let b = try SVGPath.parse(d).boundingBoxOfPath
        for (a, e) in [(b.minX, r.minX), (b.minY, r.minY), (b.maxX, r.maxX), (b.maxY, r.maxY)] {
            XCTAssertEqual(a, e, accuracy: accuracy, d, file: file, line: line)
        }
    }

    func testStraightCommandsAbsoluteAndRelative() throws {
        XCTAssertEqual(try points("M0 0H100V100H0Z"), [[CGPoint(x: 0, y: 0)], [CGPoint(x: 100, y: 0)], [CGPoint(x: 100, y: 100)], [CGPoint(x: 0, y: 100)], []])
        XCTAssertEqual(try points("m10 10h5v5l-5 0z"), [[CGPoint(x: 10, y: 10)], [CGPoint(x: 15, y: 10)], [CGPoint(x: 15, y: 15)], [CGPoint(x: 10, y: 15)], []])
        // pairs after M are lines; after m, relative lines; numbers run together as SVG allows
        XCTAssertEqual(try points("M0,0 10,0 10,10"), [[CGPoint(x: 0, y: 0)], [CGPoint(x: 10, y: 0)], [CGPoint(x: 10, y: 10)]])
        XCTAssertEqual(try points("m1 1 2 2"), [[CGPoint(x: 1, y: 1)], [CGPoint(x: 3, y: 3)]])
        XCTAssertEqual(try points("M.5.5L-1-1e1"), [[CGPoint(x: 0.5, y: 0.5)], [CGPoint(x: -1, y: -10)]])
        // after Z the pen is back at the subpath's start
        XCTAssertEqual(try points("M5 5h10zl0 10").last, [CGPoint(x: 5, y: 15)])
    }

    func testCurvesAndReflections() throws {
        let c = try points("M0 0C10 0 20 10 20 20S30 40 40 40")
        XCTAssertEqual(c[2], [CGPoint(x: 20, y: 30), CGPoint(x: 30, y: 40), CGPoint(x: 40, y: 40)])   // first control mirrors (20,10)
        let q = try points("M0 0Q10 0 10 10T20 20")
        XCTAssertEqual(q[2], [CGPoint(x: 10, y: 20), CGPoint(x: 20, y: 20)])                         // control mirrors (10,0)
        let rel = try points("M10 10q10 0 10 10t10 10")
        XCTAssertEqual(rel[1], [CGPoint(x: 20, y: 10), CGPoint(x: 20, y: 20)])
        XCTAssertEqual(rel[2], [CGPoint(x: 20, y: 30), CGPoint(x: 30, y: 30)])
        // S with no curve before it uses the current point as its first control
        XCTAssertEqual(try points("M0 0S10 10 20 0")[1][0], CGPoint(x: 0, y: 0))
    }

    func testArcs() throws {
        // two half circles: the house "round spot"
        try assertBox("M50 0A50 50 0 1 1 50 100A50 50 0 1 1 50 0Z", CGRect(x: 0, y: 0, width: 100, height: 100))
        // sweep picks the side: clockwise (sweep 1) from the top goes right, anticlockwise goes left
        try assertBox("M50 0A50 50 0 0 1 50 100", CGRect(x: 50, y: 0, width: 50, height: 100))
        try assertBox("M50 0A50 50 0 0 0 50 100", CGRect(x: 0, y: 0, width: 50, height: 100))
        // the large-arc flag: three quarters of a circle round (50,50) rather than one quarter
        try assertBox("M50 0A50 50 0 1 1 0 50", CGRect(x: 0, y: 0, width: 100, height: 100))
        try assertBox("M50 0A50 50 0 0 0 0 50", CGRect(x: 0, y: 0, width: 50, height: 50))
        // radii too small are scaled up to just reach (a half circle)
        try assertBox("M0 50A1 1 0 0 1 100 50", CGRect(x: 0, y: 0, width: 100, height: 50))
        // an ellipse turned 90°: rx 50 along y
        try assertBox("M50 0A50 25 90 0 1 50 100A50 25 90 0 1 50 0", CGRect(x: 25, y: 0, width: 50, height: 100))
        // relative, with the flags run together
        try assertBox("M0 50a25 25 0 0050 0", CGRect(x: 0, y: 50, width: 50, height: 25))
        // a point on the arc lands where the circle is: the end of every segment is on it
        for (_, pts) in elements(try SVGPath.parse("M100 50A50 50 0 1 1 0 50A50 50 0 1 1 100 50")) {
            if let p = pts.last { XCTAssertEqual(hypot(p.x - 50, p.y - 50), 50, accuracy: 1e-9) }
        }
        // zero radius is a line; a zero-length arc draws nothing
        XCTAssertEqual(try points("M0 0A0 10 0 0 1 10 10")[1], [CGPoint(x: 10, y: 10)])
        XCTAssertEqual(try points("M5 5A10 10 0 0 1 5 5").count, 1)
    }

    func testBadPathsAreRefused() {
        XCTAssertThrowsError(try SVGPath.parse("L0 0")) { XCTAssertEqual($0 as? SVGPathError, .noMoveFirst) }
        XCTAssertThrowsError(try SVGPath.parse("M0"))
        XCTAssertThrowsError(try SVGPath.parse("M0 0 X5"))
        XCTAssertThrowsError(try SVGPath.parse("M0 0A5 5 0 2 0 5 5"))          // a flag is 0 or 1
        XCTAssertThrowsError(try SVGPath.parse("M0 0Z 5"))
        XCTAssertThrowsError(try SVGPath.parse("M0 0L1e999 0"))
        // huge numbers, and points relative commands push out of range, are refused before any geometry (an arc
        // with 1e200 in it once reached Int(NaN))
        XCTAssertThrowsError(try SVGPath.parse("M0 0A1 1 0 0 1 1e200 1e200")) { XCTAssertEqual($0 as? SVGPathError, .outOfRange(at: 15)) }
        XCTAssertThrowsError(try SVGPath.parse("M0 0A1e6 1 0 0 1 10 10"))
        XCTAssertThrowsError(try SVGPath.parse("M90000 0l90000 0"))
        XCTAssertThrowsError(try SVGPath.parse("M0 0" + String(repeating: "h50000", count: 3)))
        XCTAssertNoThrow(try SVGPath.parse("M0 0A100000 0.001 45 1 0 100000 -100000"))
        XCTAssertThrowsError(try SVGPath.parse("M0 0" + String(repeating: "L1 1", count: 6000))) {
            XCTAssertEqual($0 as? SVGPathError, .tooLong(4 + 6000 * 4))
        }
    }

    // MARK: the loader

    static let sample = """
    { "format": "house-recipe/1", "name": "T", "kind": "person", "body_colour": "#b08a5a", "canvas": [1000, 1000],
      "ground": 980, "units": "staged", "size": {"w": 40, "h": 100}, "variants": ["LIT"],
      "pieces": [ { "id": "bar", "name": "block", "path": "M0 0H100V100H0Z", "fill": true, "stroke_width": 0 },
                  { "id": "line", "name": "line", "path": "M0 50H100", "fill": false, "stroke_width": 10 } ],
      "steps": [ { "variant": false, "label": "", "add": [
                   { "piece": "bar", "x": 480, "y": 880, "w": 40, "h": 100, "rotate": 0, "colour": "body", "part": "body", "pivot": {"x": 500, "y": 930} },
                   { "piece": "bar", "x": 490, "y": 850, "w": 20, "h": 20, "rotate": 0, "colour": "body", "part": "head", "pivot": {"x": 500, "y": 860} } ] },
                 { "variant": false, "label": "", "add": [
                   { "piece": "bar", "x": 470, "y": 890, "w": 10, "h": 60, "rotate": 0, "colour": "body", "part": "arm-far", "pivot": {"x": 475, "y": 890} },
                   { "piece": "bar", "x": 700, "y": 100, "w": 10, "h": 10, "rotate": 0, "colour": "body", "part": "detail", "pivot": {"x": 705, "y": 105} },
                   { "piece": "bar", "x": 495, "y": 850, "w": 10, "h": 4, "rotate": 0, "colour": "black", "part": "hat", "pivot": {"x": 500, "y": 852} } ] },
                 { "variant": true, "label": "LIT", "add": [
                   { "piece": "line", "x": 400, "y": 900, "w": 20, "h": 20, "rotate": 90, "colour": "black", "part": "detail", "pivot": {"x": 410, "y": 910} } ] } ],
      "house_head": { "skin": "skin3", "top": "bowler", "child": true } }
    """
    func json(_ edit: (inout [String: Any]) -> Void = { _ in }) -> [String: Any] {
        var o = try! JSONSerialization.jsonObject(with: Data(Self.sample.utf8)) as! [String: Any]
        edit(&o)
        return o
    }

    func testLoaderReadsARecipe() throws {
        let r = try HouseRecipe(json: json())
        XCTAssertEqual(r.name, "T"); XCTAssertTrue(r.isPerson)
        XCTAssertEqual(r.bodyColour, HouseRGB(r: 0xb0, g: 0x8a, b: 0x5a))
        XCTAssertEqual(r.steps.count, 3); XCTAssertEqual(r.steps[2].label, "LIT")
        XCTAssertEqual(r.houseHead, HouseHeadSpec(skin: "skin3", top: "bowler", moustache: false, child: true))
        XCTAssertEqual(r.pieceOrder, ["bar", "line"])
    }

    func testLoaderIsStrict() {
        func refuses(_ edit: @escaping (inout [String: Any]) -> Void, _ why: String) {
            XCTAssertThrowsError(try HouseRecipe(json: json(edit)), why)
        }
        refuses({ $0["format"] = "house-recipe/2" }, "unknown format")
        refuses({ $0["format"] = "recipe/1" }, "Staged's own format")
        refuses({ $0.removeValue(forKey: "format") }, "no format")
        refuses({ $0["body_colour"] = "brown" }, "colour not #rrggbb")
        refuses({ $0["body_colour"] = "#abc" }, "short hex")
        refuses({ $0["ground"] = true }, "a boolean is not a number")
        refuses({ $0.removeValue(forKey: "pieces") }, "no pieces")
        refuses({ o in var p = o["pieces"] as! [[String: Any]]; p[0]["path"] = "Q1"; o["pieces"] = p }, "bad path")
        refuses({ o in var p = o["pieces"] as! [[String: Any]]; p[1]["id"] = "bar"; o["pieces"] = p }, "id used twice")
        refuses({ o in var p = o["pieces"] as! [[String: Any]]; p[0]["fill"] = 1; o["pieces"] = p }, "fill not a boolean")
        func editAdd(_ f: @escaping (inout [String: Any]) -> Void) -> (inout [String: Any]) -> Void {
            { o in
                var s = o["steps"] as! [[String: Any]]; var a = s[0]["add"] as! [[String: Any]]
                f(&a[0]); s[0]["add"] = a; o["steps"] = s
            }
        }
        refuses(editAdd { $0["piece"] = "nope" }, "unknown piece")
        refuses(editAdd { $0["colour"] = "red" }, "unknown colour")
        refuses(editAdd { $0.removeValue(forKey: "pivot") }, "no pivot")
        refuses(editAdd { $0["w"] = "40" }, "a number as a string")
        refuses(editAdd { $0["w"] = 0 }, "no width")
        refuses(editAdd { $0["h"] = -5 }, "negative height")
        refuses(editAdd { $0["x"] = 1e200 }, "far off the canvas")
        refuses({ o in var p = o["pieces"] as! [[String: Any]]; p[1]["stroke_width"] = 1e9; o["pieces"] = p }, "a stroke wider than its box")
        XCTAssertThrowsError(try HouseRecipe(data: Data(count: HouseRecipe.maxBytes + 1))) { XCTAssertEqual($0 as? HouseRecipeError, .tooBig("bytes")) }
        XCTAssertThrowsError(try HouseRecipe(data: Data("[1]".utf8))) { XCTAssertEqual($0 as? HouseRecipeError, .notJSON) }
        XCTAssertThrowsError(try HouseRecipe(json: json { $0["format"] = "house-recipe/2" })) {
            XCTAssertEqual($0 as? HouseRecipeError, .unknownFormat("house-recipe/2"))
        }
    }

    func testEveryExportedRecipeLoads() throws {
        let root = HouseGoldenTests.house.appendingPathComponent("catalogue/recipes")
        let files = FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)!
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "json" }
        XCTAssertEqual(files.count, 504)                           // 491 production drawings (108 of them stock) and 13 house examples
        for f in files { XCTAssertNoThrow(try HouseRecipe(data: Data(contentsOf: f)), f.lastPathComponent) }
    }

    // MARK: placing and colouring

    func testPlacedPieceTransform() {
        // the SVG: translate(x,y) rotate(r, w/2, h/2) scale(w/100, h/100)
        let a = HousePlacement(piece: "bar", x: 100, y: 200, w: 40, h: 20, rotate: 90, colour: .body, part: "body", pivot: .zero)
        let t = a.transform
        func near(_ p: CGPoint, _ q: CGPoint) { XCTAssertEqual(p.x, q.x, accuracy: 1e-9); XCTAssertEqual(p.y, q.y, accuracy: 1e-9) }
        near(CGPoint(x: 50, y: 50).applying(t), CGPoint(x: 120, y: 210))               // the box centre stays put
        near(CGPoint(x: 0, y: 0).applying(t), CGPoint(x: 130, y: 190))                 // y down: +90° turns clockwise
        near(CGPoint(x: 100, y: 0).applying(t), CGPoint(x: 130, y: 230))
        let flat = HousePlacement(piece: "bar", x: 10, y: 20, w: 50, h: 30, rotate: 0, colour: .body, part: "body", pivot: .zero)
        near(CGPoint(x: 100, y: 100).applying(flat.transform), CGPoint(x: 60, y: 50))
    }

    func testColourRulesAndOrder() throws {
        let r = try HouseRecipe(json: json())
        let body = r.bodyColour, shade = body.darker(0.72)
        XCTAssertEqual(shade, HouseRGB(r: 126, g: 99, b: 64))                         // each channel × 0.72, rounded down
        // strips: the head touches the body but they are in one step, so neither is shaded; the far arm touches the
        // body drawn before it and takes the shade; the detail touches nothing; black is never shaded
        let strip = HouseRecipeDraw.colours(r, look: .strip)
        XCTAssertEqual(strip[0], [body, body])
        XCTAssertEqual(strip[1], [shade, body, .ink])
        // scenes: far parts darker, nothing shaded for touching
        XCTAssertEqual(HouseRecipeDraw.colours(r, look: .scene)[1], [shade, body, .ink])
        // the scene look (staging/2, HouseStyle D-0097) is the default: a near arm touching the body keeps the body
        // colour there, where a strip shades it
        var o = json()
        var st = o["steps"] as! [[String: Any]]; var ad = st[1]["add"] as! [[String: Any]]
        ad[0]["part"] = "arm-near"; st[1]["add"] = ad; o["steps"] = st
        let near = try HouseRecipe(json: o)
        XCTAssertEqual(HouseRecipeDraw.colours(near, look: .scene)[1][0], body)
        XCTAssertEqual(HouseRecipeDraw.colours(near, look: .strip)[1][0], shade)
        XCTAssertEqual(HouseRecipeDraw.marks(near)[1].paint, .fill(body, edge: body.darker(0.55)))
        XCTAssertEqual(HouseRecipeDraw.colours(r, look: HouseLook(shadeTouching: false, farParts: false, outlinePixels: 1))[1],
                       [body, body, .ink])

        let m = HouseRecipeDraw.marks(r)
        // the person's head piece and hat are left out; the house head (a bowler: the head, two eyes, two brows, the
        // hair under the hat, its crown and brim) is painted last
        XCTAssertEqual(m.map(\.part), ["body", "arm-far", "detail"] + Array(repeating: "head", count: 8))
        XCTAssertEqual(m[0].paint, .fill(body, edge: body.darker(0.55)))
        XCTAssertTrue(m[3...].allSatisfy { $0.source == nil })
        // a child's head is 1.25 times bigger, growing up from the neck: radius 12.5, centre 2.5 higher
        let disc = m[3].path.boundingBoxOfPath
        for (got, want) in zip([disc.minX, disc.minY, disc.width, disc.height], [487.5, 845, 25, 25] as [CGFloat]) {
            XCTAssertEqual(got, want, accuracy: 1e-9)
        }
        let skin = HouseRecipeDraw.skins["skin3"]!
        XCTAssertEqual(m[3].paint, .pen(fill: skin, stroke: skin.darker(0.55), pixels: 2.6, round: false))
        // a variant is drawn only when asked for; a stroke is never thinner than 4
        let lit = HouseRecipeDraw.marks(r, variants: ["LIT"])
        XCTAssertEqual(lit.count, 4 + 8)
        XCTAssertEqual(lit[3].paint, .stroke(.ink, width: 4))
        XCTAssertEqual(HouseRecipeDraw.marks(r, variants: ["FIRE"]).count, 3 + 8)
    }

    func testLegsGoBehindAndNonPeopleKeepTheirHeads() throws {
        var o = json()
        o["kind"] = "animal"
        var s = o["steps"] as! [[String: Any]]
        var a = s[1]["add"] as! [[String: Any]]
        a[1]["part"] = "leg-near"
        s[1]["add"] = a; o["steps"] = s
        let r = try HouseRecipe(json: o)
        // legs and feet first, then the rest in the order drawn; an animal keeps its own head and hat
        XCTAssertEqual(HouseRecipeDraw.marks(r).map(\.part), ["leg-near", "body", "head", "arm-far", "hat"])
    }

    func testPathBoxMeasuresOnlyStraightAbsolutePaths() {
        func piece(_ d: String, fill: Bool = true, sw: CGFloat = 0) -> HousePiece {
            try! HousePiece(id: "p", name: "p", pathData: d, fill: fill, strokeWidth: sw)
        }
        XCTAssertEqual(HouseRecipeDraw.pathBox(piece("M20 10H80V60H20Z")), CGRect(x: 20, y: 10, width: 60, height: 50))
        XCTAssertEqual(HouseRecipeDraw.pathBox(piece("M20 50H80", fill: false, sw: 10)), CGRect(x: 15, y: 45, width: 70, height: 10))
        XCTAssertEqual(HouseRecipeDraw.pathBox(piece("M20 10Q50 0 80 10Z")), CGRect(x: 0, y: 0, width: 100, height: 100))
        XCTAssertEqual(HouseRecipeDraw.pathBox(piece("M20 10h10v10z")), CGRect(x: 0, y: 0, width: 100, height: 100))
    }
}
