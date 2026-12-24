import CoreGraphics
import Foundation

// The reel maker's stage (RM2, D-0062): where a scene's pieces lie in the picture, so a click finds the piece under it
// and a drop lands where it was let go. It reads what the drawing code makes and changes none of it: each piece's own
// marks come from the same HouseScene item drawing the frame is painted with, in the same order (layer, then ground
// line, then the file's order), and the view is the frame's own. The selection outline the window draws from it is the
// window's overlay; nothing here is ever painted into a picture.
//
// The bands (FORMAT-2 §2.2) are the maker's words for where on the ground a thing stands. A house reel writes a piece's
// place as `x` and `y` only, so a band is never written: it is read from `y`, and choosing one moves `y`.

/// A strip of the ground, in world y (larger is nearer the front).
public struct StageBand: Equatable {
    /// The format's name for it (FORMAT-2 §2.2): `back`, `walk`, `kerb`, `road`; `wall`, `back`, `floor`; `far`,
    /// `ground`, `near`.
    public let name: String
    /// Its back and front edges.
    public let top: CGFloat, bottom: CGFloat
    /// The line things on this band stand on, when it is a line rather than a strip (a street's back line and kerb, a
    /// room's floor line, the open country's horizon).
    public let line: CGFloat?

    public var middle: CGFloat { line ?? ((top + bottom) / 2).rounded() }
    public func contains(_ y: CGFloat) -> Bool { y >= top && y < bottom }
}

public enum StageBands {
    /// The front of the world: nothing stands nearer than this.
    public static let front: CGFloat = HouseWorld.worldBottom

    /// A frame's bands, back to front. Each starts where the one before it ends.
    public static func bands(frame: String) -> [StageBand] {
        switch frame {
        case "street":
            return [StageBand(name: "back", top: 1000, bottom: 1455, line: 1450),        // the row: building fronts
                    StageBand(name: "walk", top: 1455, bottom: 1685, line: nil),         // the sidewalk
                    StageBand(name: "kerb", top: 1685, bottom: 1695, line: 1690),        // lamps, hydrants, signs
                    StageBand(name: "road", top: 1695, bottom: front + 1, line: nil)]
        case "room":
            return [StageBand(name: "wall", top: 1300, bottom: 1652, line: nil),         // hung on the back wall
                    StageBand(name: "back", top: 1652, bottom: 1668, line: HouseWorld.wallLine),   // against the wall
                    StageBand(name: "floor", top: 1668, bottom: front + 1, line: nil)]
        default:
            return [StageBand(name: "far", top: 1000, bottom: 1460, line: HouseWorld.horizon),   // on the horizon
                    StageBand(name: "ground", top: 1460, bottom: 1695, line: nil),
                    StageBand(name: "near", top: 1695, bottom: front + 1, line: nil)]
        }
    }

    /// The band a ground line `y` is on: the one holding it, the back one above them all, the front one below.
    public static func band(frame: String, y: CGFloat) -> StageBand {
        let bs = bands(frame: frame)
        if let b = bs.first(where: { $0.contains(y) }) { return b }
        return y < bs[0].top ? bs[0] : bs[bs.count - 1]
    }

    /// Where a thing dropped or dragged with its foot at `y` stands: on the band under it; a line band puts it on the
    /// line, a strip keeps the y. Above the frame's back band it goes onto that band (a room's wall keeps its height),
    /// and nothing stands nearer than the front of the world.
    public static func place(frame: String, y: CGFloat) -> CGFloat {
        let b = band(frame: frame, y: y)
        if let l = b.line { return l }
        return min(max(y, b.top), front)
    }

    /// The y a piece at `y` gets when it is moved to band `b` (the inspector's Band menu): the band's line, or the same
    /// y if it is already on the strip, or the strip's middle.
    public static func y(moving y: CGFloat, to b: StageBand) -> CGFloat {
        if let l = b.line { return l }
        return b.contains(y) ? y : b.middle
    }

    /// Where something put on the stage without a point goes (Add to Stage): a street's sidewalk, a room's floor, the
    /// open country's ground, a little behind the front.
    public static func main(frame: String) -> CGFloat {
        switch frame {
        case "street": return 1600
        case "room": return 1760
        default: return 1690
        }
    }
}

/// Where one scene's pieces lie at one moment, in world units, and how the picture maps onto the world.
public struct StageLayout {
    /// The part of the world the picture shows (the frame's viewBox, a pan's camera included).
    public let viewBox: CGRect
    /// HouseStyle's size of the frame in pixels: the picture's shape. The view is fitted in it, meet and centred.
    public let size: CGSize
    public let frame: String

    /// One drawn piece.
    public struct Box: Equatable {
        /// Its place in the scene's `pieces` as written.
        public let piece: Int
        /// The bounds of everything it draws, in world units.
        public let rect: CGRect
        /// Its ground line, `on` resolved.
        public let ground: CGFloat
        let shapes: [Shape]
        struct Shape: Equatable { let path: CGPath; let stroke: CGFloat? }
    }
    /// The drawn pieces, back to front (the order they are painted in).
    public let boxes: [Box]

    /// The world point at `u`, a point of the picture in fractions of its width and height (0 to 1, y down).
    public func world(unit u: CGPoint) -> CGPoint {
        let k = scale
        let ox = (size.width - viewBox.width * k) / 2, oy = (size.height - viewBox.height * k) / 2
        return CGPoint(x: viewBox.minX + (u.x * size.width - ox) / k, y: viewBox.minY + (u.y * size.height - oy) / k)
    }

    /// A world point as a point of the picture, in fractions (0 to 1, y down).
    public func unit(world p: CGPoint) -> CGPoint {
        let k = scale
        let ox = (size.width - viewBox.width * k) / 2, oy = (size.height - viewBox.height * k) / 2
        return CGPoint(x: (ox + (p.x - viewBox.minX) * k) / size.width, y: (oy + (p.y - viewBox.minY) * k) / size.height)
    }

    /// A world rectangle as a rectangle of the picture, in fractions.
    public func unit(world r: CGRect) -> CGRect {
        let a = unit(world: CGPoint(x: r.minX, y: r.minY)), b = unit(world: CGPoint(x: r.maxX, y: r.maxY))
        return CGRect(x: a.x, y: a.y, width: b.x - a.x, height: b.y - a.y)
    }

    var scale: CGFloat { min(size.width / viewBox.width, size.height / viewBox.height) }

    /// The topmost piece at world point `p`: of the pieces whose drawing covers the point (or comes within `slop` of
    /// it), the one painted last; if none does, the topmost whose bounds, grown by `slop` world units, hold it. Nil when there is none.
    public func hit(_ p: CGPoint, slop: CGFloat = 0) -> Int? {
        for b in boxes.reversed() where b.rect.insetBy(dx: -slop, dy: -slop).contains(p) {
            if b.shapes.contains(where: { s in
                if let w = s.stroke { return s.path.copy(strokingWithWidth: max(w, 2 * slop), lineCap: .round, lineJoin: .round, miterLimit: 4).contains(p) }
                // a thin filled shape (a lamp post's pole) is hit within `slop` of its edge too
                return s.path.contains(p) || (slop > 0 && s.path.copy(strokingWithWidth: 2 * slop, lineCap: .round, lineJoin: .round, miterLimit: 4).contains(p))
            }) { return b.piece }
        }
        return boxes.last { $0.rect.insetBy(dx: -slop, dy: -slop).contains(p) }?.piece
    }

    /// The box of piece k of the scene, when it is drawn.
    public func box(_ piece: Int) -> Box? { boxes.first { $0.piece == piece } }
}

extension HouseReel {
    /// Scene i's pieces at time t (the scene's own clock, as `image(scene:t:)` takes it), laid out as `image` draws
    /// them. Nil while a card shows instead of the scene, or when the scene can't be laid out.
    public func layout(scene i: Int, t: Double, pans: Bool = true) -> StageLayout? {
        guard plans.indices.contains(i) else { return nil }
        let p = plans[i]
        let tt = t.isFinite ? t : 0
        guard tt >= p.lead else { return nil }
        let local = max(0, tt - p.lead)
        guard let f = try? Self.render(p, t: local, recipes: recipes, layoutOnly: true, pans: pans) else { return nil }
        // the pieces as the frame draws them: `on` resolved, picked-up pieces hidden
        var items = p.base
        for (k, y) in p.pieceGrounds.enumerated() where items.indices.contains(k) { items[k]["y"] = Double(y) }
        for h in p.hidden where local >= h.from && items.indices.contains(h.index) { items[h.index]["skip"] = h.skip }
        let n = min(p.pieceSources.count, items.count)
        let rs = recipes
        func drawing(_ key: String) throws -> HouseRecipe {
            guard let r = rs[key] else { throw HouseRecipeError.bad("drawing \(key)") }
            return r
        }
        // HouseScene's order: layer, then ground line; equal ones in the file's order
        let order = (0..<n).sorted { a, b in
            let la = num(items[a]["layer"]) ?? 0, lb = num(items[b]["layer"]) ?? 0
            if la != lb { return la < lb }
            let ya = num(items[a]["y"]) ?? 0, yb = num(items[b]["y"]) ?? 0
            return ya != yb ? ya < yb : a < b
        }
        var boxes: [StageLayout.Box] = []
        for k in order {
            guard let use = items[k]["use"] as? String, let r = rs[use],
                  let (marks, _) = try? p.template.item(items[k], r, drawing: drawing) else { continue }
            var shapes: [StageLayout.Box.Shape] = []
            var rect = CGRect.null
            for m in marks {
                let path = m.clip.map { c in m.path.intersection(c) } ?? m.path
                guard !path.isEmpty else { continue }
                var stroke: CGFloat? = nil
                if case .stroke(_, let w) = m.paint { stroke = w }
                let b = stroke.map { path.boundingBoxOfPath.insetBy(dx: -$0 / 2, dy: -$0 / 2) } ?? path.boundingBoxOfPath
                rect = rect.union(b)
                shapes.append(.init(path: path, stroke: stroke))
            }
            guard !rect.isNull, !shapes.isEmpty else { continue }
            boxes.append(StageLayout.Box(piece: p.pieceSources[k], rect: rect, ground: num(items[k]["y"]) ?? 0, shapes: shapes))
        }
        return StageLayout(viewBox: f.viewBox, size: f.size, frame: p.template.frame, boxes: boxes)
    }

    /// A drawing the reel uses, as it read it (the inspector's variants).
    public func recipe(_ use: String) -> HouseRecipe? { recipes[use] }

    /// The width of a drawing in world units, as a scene lays it out (a drop centres a piece on the point).
    public static func width(_ r: HouseRecipe, variant: String?, scale: CGFloat = 1) -> CGFloat {
        Loader.width(r, variant: variant, scale: scale)
    }

    /// The looks a drawing has besides its plain one, for a piece's `variant`: its variant steps (LIT, ON, FIRE…) in
    /// the drawing's order, then a person's clothes (its house head's variants), sorted.
    public static func variants(_ r: HouseRecipe) -> [String] {
        var out: [String] = []
        for s in r.steps where s.variant && !out.contains(s.label) { out.append(s.label) }
        for v in (r.houseHead?.variants.keys.sorted() ?? []) where !out.contains(v) { out.append(v) }
        return out
    }
}
