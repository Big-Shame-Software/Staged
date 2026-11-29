import CoreGraphics

// The props the Staged staging uses, drawn by the engine in Emberley shapes: the fork, the chicken, the bread roll and
// the boot on its plate. Unknown names return nil, and the host draws them. No story content.

public enum StageProps {
    /// The marks for a named prop at its anchor, or nil when this set does not draw that name.
    public static func shape(_ name: String, at p: CGPoint) -> [Mark]? {
        let x = p.x, y = p.y
        switch name {
        case "fork":   // a fork: a handle and three tines, standing on the table at its anchor
            return [M(lineP(pt(x, y), pt(x, y - 34)), layer: 5, sortY: y + 0.3, line: 2),
                    M(polyP([pt(x - 5, y - 34), pt(x - 5, y - 44)], closed: false), layer: 5, sortY: y + 0.3, line: 2),
                    M(polyP([pt(x, y - 34), pt(x, y - 44)], closed: false), layer: 5, sortY: y + 0.3, line: 2),
                    M(polyP([pt(x + 5, y - 34), pt(x + 5, y - 44)], closed: false), layer: 5, sortY: y + 0.3, line: 2)]
        case "chicken":   // an Emberley chicken, about a man's height: a round body, a comb, a wattle, a short beak, a
                          // stubby wing, two thin legs, and Wilf's brim hat on its head, so it is still him
            return [M(ovalP(x, y - 44, 26, 18), fill: .paper, layer: 6, sortY: y),                 // the body
                    M(polyP([pt(x + 22, y - 52), pt(x + 40, y - 46), pt(x + 24, y - 40)]), fill: .paper, layer: 6, sortY: y), // the tail
                    M(polyP([pt(x - 6, y - 52), pt(x + 14, y - 60), pt(x + 18, y - 40), pt(x - 4, y - 36)]), fill: .paper, layer: 7, sortY: y), // a wing
                    M(ovalP(x + 26, y - 74, 12, 11), fill: .paper, layer: 7, sortY: y),                 // the head
                    M(polyP([pt(x + 36, y - 76), pt(x + 46, y - 72), pt(x + 36, y - 70)]), fill: .ochre, layer: 7, sortY: y), // the beak
                    M(ovalP(x + 22, y - 86, 5, 4), fill: .plum, layer: 7, sortY: y),                    // the comb
                    M(ovalP(x + 32, y - 66, 3, 4), fill: .plum, layer: 7, sortY: y),                    // the wattle
                    M(polyP([pt(x + 14, y - 26), pt(x + 12, y)], closed: false), fill: nil, stroke: .ochre, layer: 6, sortY: y, line: 2),
                    M(polyP([pt(x + 22, y - 26), pt(x + 24, y)], closed: false), fill: nil, stroke: .ochre, layer: 6, sortY: y, line: 2),
                    M(rectP(x + 14, y - 96, 26, 4), fill: .ochre, layer: 8, sortY: y),                  // Wilf's brim
                    M(rectP(x + 19, y - 104, 16, 9), fill: .ochre, layer: 8, sortY: y)]                 // the crown
        case "roll":   // a bread roll: a small ochre oval on the table
            return [M(ovalP(x, y - 7, 10, 7), fill: .ochre, layer: 5, sortY: y)]
        case "boot":   // a boot on a plate: the sole and the shaft in ochre, the plate flat under it
            return [M(ovalP(x, y + 4, 24, 6), fill: .paper, layer: 5, sortY: y),
                    M(polyP([pt(x - 12, y - 24), pt(x + 2, y - 24), pt(x + 4, y - 6), pt(x + 16, y - 2), pt(x + 16, y + 2), pt(x - 12, y + 2)]),
                      fill: .ochre, layer: 5, sortY: y + 0.2)]
        default:
            return nil
        }
    }
}
