import CoreGraphics

// The props the Staged staging uses, drawn from bundled recipes: the fork, the chicken, the bread roll and
// the boot on its plate. Unknown names return nil, and the host draws them. No story content.

public enum StageProps {
    /// The marks for a named prop at its anchor, or nil when this set does not draw that name.
    public static func shape(_ name: String, at p: CGPoint) -> [Mark]? {
        // each prop is a bundled recipe in the group "prop" (Recipes/starter); the names below are the ones it draws
        guard names.contains(name), RecipeBook.has(name) else { return nil }
        return RecipeDraw.draw(RecipePiece(recipe: name, base: p), RecipeContext()).marks
    }

    /// The props this set draws, in the reference's order.
    public static let names = ["fork", "chicken", "roll", "boot"]
}
