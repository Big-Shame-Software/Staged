import CoreGraphics

/// How the player fits a scene's picture in the space it has (G2, D-0047). Pure functions, so they are tested
/// without drawing.
public enum PictureFit {
    /// The aspect used before a picture exists (and for one with no size): Staged 1.0's 4:3.
    public static let fallbackAspect: CGFloat = 4.0 / 3.0
    /// The widest house frame StageRender and the player will draw (X1s's limit).
    public static let maxWidth = 8192
    /// The widest the player asks for (PM, 2026-12-21): about 35 ms a Plan 9 frame on this Mac, under half the 83 ms a
    /// frame has at 12 frames a second. Twice the old 1280. A render queue that owns the engine could lift it later.
    public static let playerCap = 2560

    /// The largest box with the picture's own shape that fits in `space`: it fills the space's width or its height,
    /// and is never stretched. A picture with no size uses 4:3. Empty space gives an empty box.
    public static func box(space: CGSize, image: CGSize?) -> CGSize {
        guard space.width > 0, space.height > 0, space.width.isFinite, space.height.isFinite else { return .zero }
        var aspect = fallbackAspect
        if let i = image, i.width > 0, i.height > 0, i.width.isFinite, i.height.isFinite { aspect = i.width / i.height }
        let w = min(space.width, space.height * aspect)
        return CGSize(width: w, height: w / aspect)
    }

    /// The width in pixels to draw a house frame at: the box's width in points times the window's backing scale,
    /// rounded up, from 1 to `cap` (at most 8192). Nil when there is no box yet, so the engine's default is used.
    public static func renderWidth(boxWidth: CGFloat, scale: CGFloat, cap: Int = maxWidth) -> Int? {
        guard boxWidth > 0, boxWidth.isFinite, scale > 0, scale.isFinite else { return nil }
        let px = (boxWidth * scale).rounded(.up)
        return max(1, min(min(cap, maxWidth), Int(min(px, CGFloat(maxWidth)))))
    }
}
