import XCTest
import CoreGraphics
@testable import StageCore

/// Every recipe the app bundles reads and draws without a problem, in every context 0.1.0 places use.
final class BundledRecipeTests: XCTestCase {
    func testEveryBundledRecipeReadsAndDrawsCleanly() {
        recipeProblems.removeAll()
        let names = RecipeBook.names.filter { !$0.hasPrefix("t-") }   // the engine tests add recipes named t-…
        XCTAssertFalse(names.isEmpty)
        for name in names {
            let r = RecipeBook.recipe(name)!
            XCTAssertFalse(r.about.isEmpty, "\(name) has no about")
            var drew = false
            XCTAssertGreaterThan(r.size.width, 0, "\(name) has no size")
            for time in ["day", "dusk", "night"] {
                for ground in ["snow", "earth", "grass"] {
                    for open in ["yes", "no"] {
                        let ctx = RecipeContext(values: ["time": time, "ground": ground, "open": open, "lit": open,
                                                         "material": "log", "wall": "umber"])
                        let out = RecipeDraw.draw(RecipePiece(recipe: name, base: CGPoint(x: 1000, y: 1690)), ctx)
                        drew = drew || !out.marks.isEmpty
                    }
                }
            }
            XCTAssertTrue(drew, "\(name) draws nothing in any context")
        }
        XCTAssertEqual(recipeProblems, [], "problems: \(recipeProblems)")
    }
}
