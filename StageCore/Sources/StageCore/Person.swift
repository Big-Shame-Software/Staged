import CoreGraphics

// The simple-shape person for the Staged cast: one body and three head styles, with the looks of our own roles. The
// drawing is the same geometry the slice figures use (feet at 0, head near -72, about 77 tall before the figure scale),
// so the Staged figures keep their accepted look. Other roles belong to the host and are drawn there.
public enum StagePerson {
    /// The figure scale: one standing man is this many times the drawn units (the cast figure scale).
    public static let figureScale: CGFloat = 1.75
    /// The world scale of props: the figure scale over 1.25.
    public static var worldScale: CGFloat { figureScale / 1.25 }
    /// The standing height of a role in world units: about 66 drawn units from the feet to the top of the hat, times the scale.
    public static let standingLocal: CGFloat = 66
    public static func standingHeight(_ role: String) -> CGFloat? {
        if let c = CastReel.cast(fromKey: role) {
            return standingLocal * figureScale * c.scale * (c.build == .child ? 0.72 : 1)
        }
        guard let look = looks[role] else { return nil }
        return standingLocal * figureScale * look.scale
    }

    /// How a head is drawn.
    public enum Head { case feather, brimBeard, furBeard }

    /// One role's look: the hair, the tunic, the half-width of the body and the head style.
    public struct Look {
        public let hair: Ink
        public let top: Ink
        public let halfW: CGFloat
        public let head: Head
        public let scale: CGFloat      // the role's own size, relative to the cast's figure scale
    }

    /// Our own roles: a prospector, a partner, a dancer and two others of the hall and the claim.
    public static let looks: [String: Look] = [
        "prospector": Look(hair: .plum, top: .ochre, halfW: 13, head: .brimBeard, scale: 1.0),
        "partner": Look(hair: .plum, top: .grey, halfW: 18, head: .furBeard, scale: 1.6),
        "dolly": Look(hair: .ochre, top: .plum, halfW: 13, head: .feather, scale: 1.0),
        "silas": Look(hair: .plum, top: .grey, halfW: 13, head: .feather, scale: 1.0),
        "dancer": Look(hair: .ochre, top: .blue, halfW: 13, head: .feather, scale: 0.95),
    ]

    public static func has(_ role: String) -> Bool { looks[role] != nil }

    /// The person's marks: legs by stride or by seat, the tunic, the head, and the arms by pose.
    public static func draw(role: String, pose: Pose, anchor: CGPoint, facing: CGFloat, dist: CGFloat, t: Double, scale: CGFloat) -> [Mark] {
        let look = looks[role] ?? Look(hair: .ochre, top: .red, halfW: 13, head: .feather, scale: 1.0)
        let s = scale
        let tf = CGAffineTransform(a: facing * s, b: 0, c: 0, d: s, tx: anchor.x, ty: anchor.y)
        var out: [Mark] = []
        func add(_ p: CGPath, fill: Ink? = nil, line: CGFloat = 1.4, layer: Int = 7) {
            out.append(M(transformed(p, tf), fill: fill, stroke: .plum, layer: layer, sortY: anchor.y, line: line))
        }
        let legInk: Ink = .plum
        let halfW = look.halfW
        // a stride for walking and running (the phase at dist / 6s, so the back foot keeps pace with the ground), a lean
        // for bending and bowing, arms by pose
        let step: CGFloat = (pose == .walk || pose == .run) ? sin(dist / (6 * s)) * 6 : 0
        let lean: CGFloat = pose == .bend ? 0.9 : (pose == .bow ? 0.35 : 0)
        // seated (sit, eat): the hips sit on a stool seat about 18 units up, the shoulders lower, the legs bent forward
        let seated = false   // no sitting: a sit or an eat stands, the arm up to the mouth for eating (the owner dropped all sitting)
        let hipX: CGFloat = 0, hipY: CGFloat = seated ? -18 : -30
        let shX = lean * 30, shY: CGFloat = seated ? -52 : -62
        // legs
        if seated {
            add(polyP([pt(hipX - 5, hipY), pt(hipX + 5, hipY), pt(hipX + 17, hipY + 3), pt(hipX + 11, hipY + 9)]), fill: legInk, line: 1)
            add(polyP([pt(hipX + 9, hipY + 2), pt(hipX + 19, hipY + 2), pt(hipX + 19, 0), pt(hipX + 9, 0)]), fill: legInk, line: 1)
        } else {
            add(polyP([pt(hipX - 5 + step, 0), pt(hipX - 1 + step, 0), pt(hipX - 1, hipY), pt(hipX - 5, hipY)]), fill: legInk, line: 1)
            add(polyP([pt(hipX + 1 - step, 0), pt(hipX + 5 - step, 0), pt(hipX + 5, hipY), pt(hipX + 1, hipY)]), fill: legInk, line: 1)
        }
        // tunic
        add(polyP([pt(shX - halfW, shY), pt(shX + halfW, shY), pt(hipX + halfW + 1, hipY + 2), pt(hipX - halfW - 1, hipY + 2)]), fill: look.top)
        // head, hair and hat
        let hc = pt(shX + 2, shY - 12)
        add(ovalP(hc.x, hc.y, 10, 11), fill: .paper)
        add(domeP(hc.x, hc.y - 4, 11, 0.7), fill: look.hair)
        switch look.head {
        case .brimBeard:
            add(rectP(hc.x - 16, hc.y - 8, 32, 4), fill: .ochre)                        // a battered brim
            add(rectP(hc.x - 8, hc.y - 19, 16, 12), fill: .ochre)                       // the crown of the hat
            add(polyP([pt(hc.x - 6, hc.y + 2), pt(hc.x + 6, hc.y + 2), pt(hc.x, hc.y + 10)]), fill: .plum)   // a short beard
        case .furBeard:
            add(rectP(hc.x - 11, hc.y - 18, 22, 10), fill: .grey)                       // a fur-style cap
            add(polyP([pt(hc.x - 8, hc.y + 2), pt(hc.x + 8, hc.y + 2), pt(hc.x, hc.y + 14)]), fill: .grey)   // a thick beard
        case .feather:
            add(polyP([pt(hc.x - 11, hc.y - 6), pt(hc.x + 11, hc.y - 6), pt(hc.x, hc.y - 22)]), fill: .red)    // a cap with a point
            add(polyP([pt(hc.x, hc.y - 20), pt(hc.x + 11, hc.y - 32), pt(hc.x + 3, hc.y - 19)]), fill: .blue)   // a feather on the cap
        }
        // arms: by pose
        let sh = pt(shX + 12, shY + 6), shL = pt(shX - 12, shY + 6)
        var armR = pt(sh.x + 8, shY + 36), armL = pt(shL.x - 8, shY + 36)
        var elbowR: CGPoint? = nil
        switch pose {
        case .wave, .swing: armR = pt(sh.x + 16, shY - 22)
        case .carry:        armR = pt(sh.x + 30, shY + 16); armL = pt(shL.x + 26, shY + 18)
        case .wind:         armR = pt(sh.x - 18, shY - 6)
        case .run:          armR = pt(sh.x + 14, shY + 14); armL = pt(shL.x - 14, shY + 20)
        case .sit:          armR = pt(sh.x + 26, -30); armL = pt(shL.x + 26, -30)     // forearms on the table
        case .eat:          armR = pt(sh.x - 4, -60); elbowR = pt(sh.x + 24, -40); armL = pt(shL.x + 22, -30)   // a bent arm: the elbow out, the hand up to the mouth
        default: break
        }
        if let e = elbowR { add(polyP([sh, e, armR], closed: false), fill: nil, line: 2.6) } else { add(lineP(sh, armR), fill: nil, line: 2.2) }
        add(lineP(shL, armL), fill: nil, line: 2.2)
        return out
    }
}
