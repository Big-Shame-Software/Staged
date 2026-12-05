import XCTest
import CoreGraphics
@testable import StageCore

/// The recipe engine (D-0024): each shape draws the same path as the engine's own helper, heights in standing heights
/// follow the host's figure, and the rules for traits, conditions, reuse and traced parts hold.
final class RecipeTests: XCTestCase {
    func add(_ json: String) -> Recipe? {
        let o = try! JSONSerialization.jsonObject(with: Data(json.utf8)) as! [String: Any]
        return RecipeBook.add(json: o)
    }
    func draw(_ name: String, at p: CGPoint = CGPoint(x: 1000, y: 1690), traits: [String: String] = [:], flip: Bool = false,
              ctx: RecipeContext = RecipeContext(), trims: [String: CGFloat]? = nil) -> RecipeOutput {
        RecipeDraw.draw(RecipePiece(recipe: name, base: p, traits: traits, flip: flip, trims: trims), ctx)
    }

    func testShapesDrawTheHelpersPaths() {
        add("""
        { "format": "recipe/1", "name": "t-shapes", "parts": [ { "part": "all", "shapes": [
          { "rect": [-150, 0, 300, 14], "fill": "ochre", "layer": 4, "sort": 14 },
          { "oval": [10, 44, 26, 18], "fill": "paper", "layer": 6 },
          { "poly": [[0, 0], [20, 30], [40, 0]], "fill": "red", "accent": true, "sortY": 1400 },
          { "line": [[0, 0], [0, 34]], "weight": 2, "stroke": "ochre" }
        ] } ] }
        """)
        let m = draw("t-shapes").marks
        XCTAssertEqual(m.count, 4)
        XCTAssertEqual(m[0].path, rectP(850, 1676, 300, 14))
        XCTAssertEqual(m[0].fill, .ochre); XCTAssertEqual(m[0].stroke, .plum); XCTAssertEqual(m[0].layer, 4)
        XCTAssertEqual(m[0].sortY, 1676)
        XCTAssertEqual(m[1].path, ovalP(1010, 1646, 26, 18))
        XCTAssertEqual(m[1].sortY, 1690)
        XCTAssertEqual(m[2].path, polyP([pt(1000, 1690), pt(1020, 1660), pt(1040, 1690)]))
        XCTAssertTrue(m[2].accent); XCTAssertEqual(m[2].sortY, 1400)
        XCTAssertEqual(m[3].path, polyP([pt(1000, 1690), pt(1000, 1656)], closed: false))
        XCTAssertNil(m[3].fill); XCTAssertEqual(m[3].stroke, .ochre); XCTAssertEqual(m[3].lineScale, 2)
    }

    func testFlipMirrorsAboutTheBase() {
        add("""
        { "name": "t-flip", "parts": [ { "part": "a", "shapes": [ { "rect": [10, 0, 30, 20] } ] } ] }
        """)
        XCTAssertEqual(draw("t-flip", flip: true).marks[0].path, rectP(960, 1670, 30, 20))
    }

    func testHeightsFollowTheStandingHeight() {
        XCTAssertEqual(RecipeNumber.read("0.45h-14"), .heights(0.45, -14))
        XCTAssertEqual(RecipeNumber.read("h"), .heights(1, 0))
        XCTAssertEqual(RecipeNumber.read("-2"), .plain(-2))
        XCTAssertNil(RecipeNumber.read("0.45x"))
        add("""
        { "name": "t-h", "parts": [ { "part": "a", "shapes": [ { "rect": [0, "0.5h", 10, 10] } ] } ], "spots": { "top": [0, "h"] } }
        """)
        let out = draw("t-h", ctx: RecipeContext(h: 100))
        XCTAssertEqual(out.marks[0].path, rectP(1000, 1630, 10, 10))
        XCTAssertEqual(out.spots["top"], CGPoint(x: 1000, y: 1590))
    }

    func testWhenUnlessAndTraitInks() {
        add("""
        { "name": "t-cond", "traits": { "body": { "ink": true, "default": "grey" }, "cap": { "one of": ["none", "snow"] } },
          "parts": [ { "part": "a", "shapes": [
            { "rect": [0, 0, 10, 10], "fill": "$body" },
            { "when": { "time": "night" }, "rect": [0, 0, 1, 1], "fill": "lit" },
            { "unless": { "time": "night" }, "rect": [0, 0, 1, 1], "fill": "paper" },
            { "when": { "cap": "snow" }, "rect": [0, 0, 2, 2] }
        ] } ] }
        """)
        let night = draw("t-cond", traits: ["body": "red"], ctx: RecipeContext(values: ["time": "night"])).marks
        XCTAssertEqual(night.map { $0.fill }, [.red, .lit])
        let day = draw("t-cond", traits: ["cap": "snow"]).marks
        XCTAssertEqual(day.map { $0.fill }, [.grey, .paper, nil])
        recipeProblems.removeAll()
        _ = draw("t-cond", traits: ["cap": "hail"])
        XCTAssertTrue(recipeProblems.contains { $0.contains("cap \"hail\"") })
    }

    func testTracedShapeIsAFillThenAnOutline() {
        add("""
        { "name": "t-traced", "parts": [ { "part": "roof", "shapes": [ { "poly": [[0, 0], [10, 10], [20, 0]], "fill": "red", "traced": true, "layer": 5, "sort": 200 } ] },
                                         { "part": "door", "shapes": [ { "rect": [0, 0, 5, 5], "fill": "umber", "traced": true } ] } ] }
        """)
        let half = draw("t-traced", trims: ["roof": 0.5]).marks
        XCTAssertEqual(half.count, 2)
        XCTAssertEqual(half[0].fill, .red); XCTAssertNil(half[0].stroke); XCTAssertEqual(half[0].trim, 0)
        XCTAssertNil(half[1].fill); XCTAssertEqual(half[1].stroke, .plum); XCTAssertEqual(half[1].trim, 0.5)
        XCTAssertEqual(half[0].sortY, 1490)
        let whole = draw("t-traced").marks
        XCTAssertEqual(whole.count, 4)
        XCTAssertEqual(whole[0].trim, 1)
    }

    func testUseRepeatAndLoops() {
        add("""
        { "name": "t-pane", "traits": { "ink": { "ink": true, "default": "sky" } }, "parts": [ { "part": "a", "shapes": [ { "rect": [0, 0, 10, 10], "fill": "$ink" } ] } ] }
        """)
        add("""
        { "name": "t-row", "traits": { "n": { "range": [1, 6], "default": "3" }, "glass": { "ink": true, "default": "blue" } },
          "parts": [ { "part": "a", "shapes": [ { "repeat": { "use": "t-pane", "traits": { "ink": "$glass" } }, "count": "$n", "step": [20, 0], "at": [0, 5] } ] } ] }
        """)
        let m = draw("t-row", traits: ["n": "4"]).marks
        XCTAssertEqual(m.count, 4)
        XCTAssertEqual(m[3].path, rectP(1060, 1675, 10, 10))
        XCTAssertEqual(m[3].fill, .blue)
        add("""
        { "name": "t-loop", "parts": [ { "part": "a", "shapes": [ { "use": "t-loop" } ] } ] }
        """)
        recipeProblems.removeAll()
        XCTAssertTrue(draw("t-loop").marks.isEmpty)
        XCTAssertTrue(recipeProblems.contains { $0.contains("loops") })
    }

    func testABundledNameCannotBeTaken() {
        add("""
        { "name": "t-once", "parts": [ { "part": "a", "shapes": [ { "rect": [0, 0, 1, 1] } ] } ] }
        """)
        recipeProblems.removeAll()
        XCTAssertNil(add("""
        { "name": "t-once", "parts": [ { "part": "a", "shapes": [ { "rect": [0, 0, 2, 2] } ] } ] }
        """))
        XCTAssertFalse(recipeProblems.isEmpty)
    }

    func testVaryIsPickedFromTheSeedAndRepeats() {
        add("""
        { "name": "t-vary", "traits": { "c": { "one of": ["a", "b", "c", "d", "e", "f"], "default": "vary" } },
          "parts": [ { "part": "a", "shapes": [ { "when": { "c": "a" }, "rect": [0, 0, 1, 1] } ] } ] }
        """)
        let r = RecipeBook.recipe("t-vary")!
        let picks = (0..<40).map { RecipeDraw.resolvedTraits(r, RecipePiece(recipe: "t-vary", base: .zero, seed: UInt64($0)))["c"]! }
        XCTAssertGreaterThan(Set(picks).count, 2)
        XCTAssertEqual(picks, (0..<40).map { RecipeDraw.resolvedTraits(r, RecipePiece(recipe: "t-vary", base: .zero, seed: UInt64($0)))["c"]! })
    }

    // MARK: recipes from outside the app (D-0024: user-extensible) must never crash or hang

    func testBadNumbersAreRefusedNotFatal() {
        XCTAssertNil(RecipeNumber.read("nan")); XCTAssertNil(RecipeNumber.read("inf")); XCTAssertNil(RecipeNumber.read("infh"))
        XCTAssertNil(RecipeNumber.read(true))
        add("""
        { "name": "t-wild", "parts": [ { "part": "a", "shapes": [
          { "wave": [0, 0, 100, 5, 1e12] }, { "wave": [0, 0, 100, 5, -3] }, { "asterisk": [0, 0, 5, -2] },
          { "asterisk": [0, 0, 5, 1e30] }, { "repeat": { "rect": [0, 0, 1, 1] }, "count": 1e19, "step": [1, 0] },
          { "repeat": { "rect": [0, 0, 1, 1] }, "count": -5, "step": [1, 0] }, { "rect": [0, 0, "nan", 1] }
        ] } ] }
        """)
        let m = draw("t-wild").marks
        XCTAssertLessThanOrEqual(m.count, RecipeDraw.maxShapes)
    }

    func testNestedRepeatsAndUsesStopAtTheWorkLimit() {
        // 4000³ visits if nothing stopped it; the leaf is a bad shape, so it never draws a mark
        add("""
        { "name": "t-cube", "parts": [ { "part": "a", "shapes": [
          { "repeat": { "repeat": { "repeat": { "rect": [1] }, "count": 4000, "step": [1, 0] }, "count": 4000, "step": [1, 0] }, "count": 4000, "step": [1, 0] }
        ] } ] }
        """)
        add("""
        { "name": "t-fan1", "parts": [ { "part": "a", "shapes": [ { "repeat": { "use": "t-fan2" }, "count": 4000, "step": [0, 0] } ] } ] }
        """)
        add("""
        { "name": "t-fan2", "parts": [ { "part": "a", "shapes": [ { "repeat": { "use": "t-fan3" }, "count": 4000, "step": [0, 0] } ] } ] }
        """)
        add("""
        { "name": "t-fan3", "parts": [ { "part": "a", "shapes": [ { "repeat": { "when": { "x": "y" }, "rect": [0, 0, 1, 1] }, "count": 4000, "step": [0, 0] } ] } ] }
        """)
        let start = Date()
        _ = draw("t-cube"); _ = draw("t-fan1")
        XCTAssertLessThan(Date().timeIntervalSince(start), 2)
    }

    func testBadTraitsAreRefused() {
        recipeProblems.removeAll()
        add("""
        { "name": "t-traits", "traits": { "e": { "one of": [], "default": "vary" }, "r": { "range": [5, 1] },
          "big": { "range": [-9000000000000000000, 9000000000000000000] } },
          "parts": [ { "part": "a", "shapes": [ { "rect": [0, 0, 1, 1] } ] } ] }
        """)
        let r = RecipeBook.recipe("t-traits")!
        XCTAssertTrue(r.traits.isEmpty)
        XCTAssertEqual(draw("t-traits", traits: ["e": "vary"]).marks.count, 1)
        XCTAssertEqual(recipeProblems.filter { $0.contains("t-traits") }.count, 3)
    }

    func testAProblemIsRecordedOnce() {
        recipeProblems.removeAll()
        for _ in 0..<50 { _ = draw("t-not-there") }
        XCTAssertEqual(recipeProblems.filter { $0.contains("t-not-there") }.count, 1)
    }

    func testNegativeScaleIsHeldPositive() {
        add("""
        { "name": "t-scaled", "parts": [ { "part": "a", "shapes": [ { "use": "t-flip", "scale": -3 } ] } ] }
        """)
        add("""
        { "name": "t-flip", "parts": [ { "part": "a", "shapes": [ { "rect": [10, 0, 30, 20] } ] } ] }
        """)
        let b = draw("t-scaled").marks.first!.bounds
        XCTAssertGreaterThan(b.width, 0); XCTAssertGreaterThan(b.height, 0)
    }
}
