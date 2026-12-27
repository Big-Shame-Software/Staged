import CoreGraphics
import Foundation

// The `horns` mark (FORMAT-2 §3.6, Staged D-0023, D-0058): two small red horns on the house head, the in-the-moment
// callout for a bigoted line. They are drawn in the head's own units (centre (0, 0), radius 9.5, y down), so they
// take the head's every move: its lean and bob, a seated drop, a flip, a child's bigger head, and a head in a
// vehicle's window. Red is the accent ink (`#c8402f`), outlined in the head's line colour.

public enum HouseHorns {
    /// The mark names a reel may write: the one mark of 1.0, and the two names it is also read as.
    public static let names = ["horns", "devil-ears", "anti-halo"]
    /// The mark a name is read as, or nil for a name that isn't a mark.
    public static func resolve(_ name: String) -> String? {
        names.contains(name.lowercased().trimmingCharacters(in: .whitespaces)) ? "horns" : nil
    }
    /// The accent red (the house's red ink).
    public static let red = HouseRGB(r: 0xc8, g: 0x40, b: 0x2f)

    /// The horns' shapes in head units, for a head drawn in `colours` (their accent is the red as shown): the owner's
    /// pick, "swept" (deck horns-designs-2026-12-22): taller horns swept up and in, their tips toward each other.
    static func shapes(colours c: HouseHead.Colours) -> [HouseHead.Shape] {
        let r = HouseHead.r0
        func on(_ deg: CGFloat) -> CGPoint {          // a point just inside the head's circle, `deg` from the top
            let a = deg * .pi / 180
            return CGPoint(x: 0.92 * r * sin(a), y: -0.92 * r * cos(a))
        }
        func horn(_ mirror: Bool) -> CGPath {
            let p = CGMutablePath()
            var t = mirror ? CGAffineTransform(scaleX: -1, y: 1) : .identity
            p.move(to: on(26))
            p.addQuadCurve(to: CGPoint(x: 4.0, y: -19.0), control: CGPoint(x: 6.4, y: -14.8))
            p.addQuadCurve(to: on(56), control: CGPoint(x: 12.6, y: -15.4))
            p.closeSubpath()
            return p.copy(using: &t) ?? p
        }
        let paint = HouseMark.Paint.pen(fill: c.accent, stroke: c.line, pixels: 2.0, round: true)
        return [HouseHead.Shape(path: horn(true), paint: paint), HouseHead.Shape(path: horn(false), paint: paint)]
    }

    /// The horns' marks for a head with centre `centre` and radius `radius` (canvas units), as HouseHead.marks places a head.
    static func marks(centre: CGPoint, radius: CGFloat, colours: HouseHead.Colours, part: String = "horns") -> [HouseMark] {
        let k = radius / HouseHead.r0
        var t = CGAffineTransform(translationX: centre.x, y: centre.y).scaledBy(x: k, y: k)
        return shapes(colours: colours).compactMap { s in s.path.copy(using: &t).map { HouseMark(path: $0, paint: s.paint, part: part, source: nil) } }
    }

    /// The horns over a person's head piece `a`, where HouseHead.marks(_:over:colours:) puts the head.
    static func marks(over a: HousePlacement, child: Bool, colours: HouseHead.Colours) -> [HouseMark] {
        let R = min(a.w, a.h) / 2, k = child ? HouseRecipeDraw.childHead : 1
        return marks(centre: CGPoint(x: a.x + a.w / 2, y: a.y + a.h / 2 - R * (k - 1)), radius: R * k, colours: colours)
    }

    /// How far the horns' tips stand above the top of the head, in head units (radius 9.5).
    static var rise: CGFloat {
        let c = HouseHead.Colours.plain(skin: red, accent: red)
        let top = shapes(colours: c).map { $0.path.boundingBoxOfPath.minY }.min() ?? -HouseHead.r0
        return max(0, -top - HouseHead.r0)
    }

    /// How far the horns stand above the top of a person's drawing (drawing units, 0 if they don't), for the
    /// balloon's tail to point over them.
    static func lift(_ r: HouseRecipe, variants: Set<String>) -> CGFloat {
        let shown = HouseRig.shown(r, variants: variants).map(\.add)
        guard let h = shown.first(where: { $0.part == "head" }), let top = shown.map(\.y).min() else { return 0 }
        let child = (r.houseHead ?? HouseHeadSpec()).child
        let R = min(h.w, h.h) / 2, k = child ? HouseRecipeDraw.childHead : 1
        let headTop = h.y + h.h / 2 - R * (k - 1) - R * k
        return max(0, top - (headTop - rise * R * k / HouseHead.r0))
    }

    /// The horns on a marked speaker's balloon whose body is `r` (world units, y down), with the text's letter size
    /// `letter`: the owner's pick, "corners" (deck balloon-horns-2026-12-22). The head's left and right horns, 1.3
    /// letters high-ish, one at each end of the top edge (1.8 letters in from each side, or the middle of a narrow
    /// balloon), their feet across the edge so the body covers them.
    static func balloonHorns(_ r: CGRect, letter L: CGFloat) -> [CGPath] {
        let c = HouseHead.Colours.plain(skin: red, accent: red)
        let pair = shapes(colours: c).map(\.path)                  // [left, right], head units, centre (0, 0)
        let k = 1.3 * L / HouseHead.r0
        let inset = min(r.width / 2, 1.8 * L)
        return pair.enumerated().compactMap { i, p in
            var t = CGAffineTransform(translationX: i == 0 ? r.minX + inset : r.maxX - inset, y: r.minY + 6.4 * k)
                .scaledBy(x: k, y: k)
                .translatedBy(x: i == 0 ? 5.5 : -5.5, y: 0)        // each horn's own middle on its spot
            return p.copy(using: &t)
        }
    }

    /// Plain colours for the horns: the red, and the house line.
    static func colours(_ adjust: ((HouseHead.Colours) -> HouseHead.Colours)?) -> HouseHead.Colours {
        let plain = HouseHead.Colours.plain(skin: red, accent: red)
        return adjust?(plain) ?? plain
    }
}

/// An item's horns showing now (HouseReel to HouseScene): a value no scene or reel file can write.
struct HouseHornsOn {}

/// The ground line an item is sorted at when it isn't its `y` (HouseReel to HouseScene): a sitter on a drawing's seat
/// point is sorted at its seat piece's line (FORMAT-2 §20.1, SEAT-S). A value no scene or reel file can write.
struct HouseDepth { var y: CGFloat }
