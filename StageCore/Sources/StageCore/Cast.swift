import CoreGraphics
import Foundation

/// A person described by traits (cast plan, Phase 2). Each trait is a closed list, so a reel can only say what the
/// drawing knows. The five roles of the cast are presets: they keep their own drawing (`legacyRole`), so they draw
/// exactly as before. Any other cast is drawn from its traits by `CastDraw`.
///
/// The drawing: a dot head, a triangle or hourglass body, line limbs, and one flat ink per area.
/// Build, hair and bottom are independent: any build can take any hair style
/// and any bottom. Facial hair (the walrus moustache) is offered for `man` and `neutral` only.
public struct Cast: Equatable {
    public enum Build: String, CaseIterable { case man, woman, child, neutral }
    public enum Hair: String, CaseIterable { case bald, short, long, bob, bun }
    public enum Facial: String, CaseIterable { case none, moustache }
    public enum Bottom: String, CaseIterable { case trousers, skirt, dress }
    public enum Hat: String, CaseIterable { case none, brim, cap }
    public enum Skin: String, CaseIterable { case tone1, tone2, tone3, tone4, tone5 }

    public var build: Build
    public var skin: Skin
    public var hair: Hair
    public var hairInk: Ink
    public var facial: Facial
    public var top: Ink
    public var bottom: Bottom
    public var bottomInk: Ink
    public var hat: Hat
    public var hatInk: Ink
    /// The person's own size, relative to the figure scale (as `StagePerson` scale now).
    public var scale: CGFloat
    /// Set only for the five presets: the role whose own drawing is used, so the presets draw as before.
    public var legacyRole: String?

    public init(build: Build = .man, skin: Skin = .tone2, hair: Hair = .short, hairInk: Ink = .plum,
                facial: Facial = .none, top: Ink = .ochre, bottom: Bottom = .trousers, bottomInk: Ink = .plum,
                hat: Hat = .none, hatInk: Ink = .red, scale: CGFloat = 1, legacyRole: String? = nil) {
        self.build = build; self.skin = skin; self.hair = hair; self.hairInk = hairInk; self.facial = facial
        self.top = top; self.bottom = bottom; self.bottomInk = bottomInk; self.hat = hat; self.hatInk = hatInk
        self.scale = scale; self.legacyRole = legacyRole
    }

    public var skinInk: Ink {
        switch skin {
        case .tone1: return .skin1
        case .tone2: return .skin2
        case .tone3: return .skin3
        case .tone4: return .skin4
        case .tone5: return .skin5
        }
    }

    /// The preset for one of the five roles, or nil for any other name. It draws with the role's own drawing.
    public static func preset(_ role: String) -> Cast? {
        guard let look = StagePerson.looks[role] else { return nil }
        var c = Cast(scale: look.scale, legacyRole: role)
        c.hairInk = look.hair
        c.top = look.top
        return c
    }
}

public enum CastDraw {
    /// The person's marks, as `StagePerson.draw`: `anchor` is the feet, `facing` is ±1, `scale` is the figure scale.
    /// A preset draws with its role's own drawing; any other cast is drawn from its traits.
    public static func marks(_ c: Cast, pose: Pose, anchor: CGPoint, facing: CGFloat, dist: CGFloat, t: Double,
                             scale: CGFloat) -> [Mark] {
        if let role = c.legacyRole {
            return StagePerson.draw(role: role, pose: pose, anchor: anchor, facing: facing, dist: dist, t: t, scale: scale)
        }
        // a child is the man's proportions at 0.72: the same head ratio, so the scale reads true
        let k = (c.build == .child ? 0.72 : 1) * scale * c.scale
        let tf = CGAffineTransform(a: facing * k, b: 0, c: 0, d: k, tx: anchor.x, ty: anchor.y)
        var out: [Mark] = []
        var tip = CGAffineTransform.identity         // set while drawing what a bend tips forward: all above the hips
        func add(_ p: CGPath, fill: Ink? = nil, stroke: Ink? = .plum, line: CGFloat = 1.4) {
            // a line is its study width in units, drawn at the figure's size; the renderer's base stroke is 3.5 px
            out.append(M(transformed(transformed(p, tip), tf), fill: fill, stroke: stroke, layer: 7, sortY: anchor.y, line: line * k / 3.5))
        }

        let hw: CGFloat
        let r: CGFloat
        switch c.build {
        case .woman: hw = 9; r = 9
        case .child, .man, .neutral: hw = 11; r = 9.5
        }
        let hipY: CGFloat = -30, shY: CGFloat = -58
        let hc = pt(0, shY - r - 2)
        // a stride for walking and running, feet apart for a fight, feet at 0 otherwise. A foot is 6 drawn units, so
        // 6k stage units, from the hips at the stride's end: the phase runs at dist / 6k so the back foot keeps pace with the ground
        let step: CGFloat = (pose == .walk || pose == .run) ? sin(dist / (6 * k)) * 6 : (pose == .swing ? -4 : 0)
        let bending = pose == .bend

        // legs, then the bottom that covers them
        if c.bottom == .trousers {
            add(lineP(pt(-4, hipY), pt(-6 + step, 0)), fill: nil, stroke: c.bottomInk, line: 4.2)
            add(lineP(pt(4, hipY), pt(6 - step, 0)), fill: nil, stroke: c.bottomInk, line: 4.2)
        } else {
            add(lineP(pt(-4, hipY), pt(-6 + step, 0)), fill: nil, line: 2.2)
            add(lineP(pt(4, hipY), pt(6 - step, 0)), fill: nil, line: 2.2)
        }
        if c.bottom == .skirt {
            add(polyP([pt(-hw, hipY - 2), pt(hw, hipY - 2), pt(hw + 8, -6), pt(-hw - 8, -6)]), fill: c.bottomInk)
        }
        if c.bottom == .dress && !bending {
            add(polyP([pt(-hw * 0.7, shY), pt(hw * 0.7, shY), pt(hw + 9, -4), pt(-hw - 9, -4)]), fill: c.bottomInk)
        }
        // a bend: the legs and any skirt stay, and everything above the hips turns forward about them
        let hipTurn = CGAffineTransform(translationX: 0, y: hipY).rotated(by: 46 * .pi / 180).translatedBy(x: 0, y: -hipY)
        if bending {
            if c.bottom == .dress {
                add(polyP([pt(-hw, hipY - 2), pt(hw, hipY - 2), pt(hw + 9, -4), pt(-hw - 9, -4)]), fill: c.bottomInk)
            }
            if c.bottom == .trousers {                // the seat, so the tipped body stays joined to the legs
                add(polyP([pt(-hw * 0.75, hipY - 5), pt(hw * 0.75, hipY - 5), pt(7, hipY + 4), pt(-7, hipY + 4)]), fill: c.bottomInk)
            }
            tip = hipTurn
            if c.bottom == .dress {
                add(polyP([pt(-hw * 0.7, shY), pt(hw * 0.7, shY), pt(hw, hipY), pt(-hw, hipY)]), fill: c.bottomInk)
            }
        }

        // the top: a rounded yoke and sloped shoulders for a woman, a plain tunic otherwise
        if c.bottom == .dress {
            add(polyP([pt(-hw, shY), pt(hw, shY), pt(hw * 0.7, shY + 2), pt(-hw * 0.7, shY + 2)]), fill: c.top)
        } else if c.build == .woman {
            add(polyP([pt(-hw * 0.45, shY), pt(hw * 0.45, shY), pt(hw * 0.95, shY + 5), pt(hw * 0.6, shY + 14),
                       pt(hw * 1.3, hipY + 2), pt(-hw * 1.3, hipY + 2), pt(-hw * 0.6, shY + 14), pt(-hw * 0.95, shY + 5)]),
                fill: c.top)
        } else {
            add(polyP([pt(-hw, shY), pt(hw, shY), pt(hw + 1, hipY + 2), pt(-hw - 1, hipY + 2)]), fill: c.top)
        }

        // arms: each is a shoulder, perhaps an elbow, and a hand. An action pose puts them in front, drawn last.
        let shL = pt(-hw + 1, shY + 4), shR = pt(hw - 1, shY + 4)
        let mouth = pt(5, shY - r + 3)
        var posed: [[CGPoint]] = []
        switch pose {
        case .eat:                                    // one hand to the mouth, the other held across the body
            posed = [[shR, pt(shR.x + 17, shY + 11), mouth], [shL, pt(shL.x - 3, shY + 19), pt(shR.x + 9, shY + 17)]]
        case .carry:                                  // both forearms forward, holding or handing over
            posed = [[shR, pt(shR.x + 5, shY + 17), pt(shR.x + 22, shY + 9)], [shL, pt(shL.x + 4, shY + 21), pt(shR.x + 19, shY + 14)]]
        case .swing:                                  // both fists up in front
            posed = [[shR, pt(shR.x + 11, shY + 11), pt(shR.x + 23, shY - 1)], [pt(2, shY + 8), pt(shR.x + 5, shY + 19), pt(shR.x + 16, shY - 8)]]
        case .bend:                                   // the arms hang straight down from the tipped shoulders
            let a = shL.applying(hipTurn), b = shR.applying(hipTurn)
            posed = [[a, pt(a.x + 2, a.y + 22)], [b, pt(b.x + 3, b.y + 23)]]
        default:
            add(lineP(shL, pt(shL.x - 7, hipY + 6)), fill: nil, line: 2.2)
            add(lineP(shR, pt(shR.x + 7, hipY + 6)), fill: nil, line: 2.2)
        }

        // hair behind the head
        switch c.hair {
        case .long:
            let drop = (shY + 8) - (hc.y - 2)
            add(rectP(hc.x - r - 2.5, hc.y - 2, 4, drop), fill: c.hairInk, line: 1.0)
            add(rectP(hc.x + r - 1.5, hc.y - 2, 4, drop), fill: c.hairInk, line: 1.0)
        case .bob:
            add(bobPath(hc, r), fill: c.hairInk, line: 1.0)
        default:
            break
        }

        // head, eyes and brows
        add(ovalP(hc.x, hc.y, r, r), fill: c.skinInk, line: 1.4)
        for ex in [CGFloat(-3), CGFloat(3)] {
            add(ovalP(hc.x + ex, hc.y - 1, 1.5, 1.5), fill: .plum, stroke: nil, line: 0)
            add(lineP(pt(hc.x + ex - 2.2, hc.y - 5), pt(hc.x + ex + 2.2, hc.y - 5.6)), fill: nil, line: 1.0)
        }

        // hair on the top of the head
        switch c.hair {
        case .short, .long, .bob:
            add(domePath(hc, r), fill: c.hairInk, line: 1.2)
        case .bun:
            add(halfDisc(hc, r), fill: c.hairInk, line: 1.2)
            add(ovalP(hc.x, hc.y - r - 3, 3.6, 3.6), fill: c.hairInk, line: 1.2)
        case .bald:
            break
        }

        // facial hair, for men and neutral only: the walrus moustache, chosen for 1.0 (round 9). A nose stroke, then a
        // filled moustache under it, wider than the mouth, with drooping ends. Line weight as the brows.
        if c.build == .man || c.build == .neutral, c.facial == .moustache {
            let nose = CGMutablePath()
            nose.move(to: pt(hc.x, hc.y - 0.5)); nose.addLine(to: pt(hc.x, hc.y + 1.6))
            add(nose, fill: nil, line: 1.2)
            let m = CGMutablePath()
            m.move(to: pt(hc.x - 4.6, hc.y + 2.6))
            m.addQuadCurve(to: pt(hc.x, hc.y + 1.9), control: pt(hc.x - 2.6, hc.y + 0.6))
            m.addQuadCurve(to: pt(hc.x + 4.6, hc.y + 2.6), control: pt(hc.x + 2.6, hc.y + 0.6))
            m.addQuadCurve(to: pt(hc.x, hc.y + 4.0), control: pt(hc.x + 2.6, hc.y + 4.6))
            m.addQuadCurve(to: pt(hc.x - 4.6, hc.y + 2.6), control: pt(hc.x - 2.6, hc.y + 4.6))
            m.closeSubpath()
            add(m, fill: c.hairInk, line: 1.2)
        }

        // hats
        switch c.hat {
        case .brim:
            add(rectP(hc.x - 15, hc.y - r - 1, 30, 3.2), fill: c.hatInk)
            add(rectP(hc.x - 8, hc.y - r - 11, 16, 11), fill: c.hatInk)
        case .cap:
            add(halfDisc(pt(hc.x, hc.y), r + 1), fill: c.hatInk, line: 1.2)
            add(lineP(pt(hc.x + r - 1, hc.y - 4), pt(hc.x + r + 9, hc.y - 3)), fill: nil, stroke: c.hatInk, line: 2)
        case .none:
            break
        }
        tip = .identity                               // the posed arms are already placed
        for points in posed {
            add(polyP(points, closed: false), fill: nil, line: 2.2)
            if let hand = points.last { add(ovalP(hand.x, hand.y, 2.4, 2.4), fill: .plum, stroke: nil, line: 0) }
        }
        return out
    }

    /// The bob (style A of the study): one flat shape behind the head. Crown arc about 1.1 r wide, sides straight
    /// down to about 0.75 r, corners rounded at 0.25 r, a short level hem in to about 0.8 r. Nothing under the chin.
    static func bobPath(_ c: CGPoint, _ r: CGFloat) -> CGPath {
        let R = 1.1 * r
        let p = CGMutablePath()
        p.move(to: pt(c.x - 0.8 * r, c.y + 0.75 * r))
        p.addLine(to: pt(c.x - 0.85 * r, c.y + 0.75 * r))
        p.addQuadCurve(to: pt(c.x - R, c.y + 0.5 * r), control: pt(c.x - R, c.y + 0.75 * r))
        p.addLine(to: pt(c.x - R, c.y))
        for k in 1...24 {
            let a = CGFloat.pi - CGFloat.pi * CGFloat(k) / 24
            p.addLine(to: pt(c.x + R * cos(a), c.y - R * sin(a)))
        }
        p.addLine(to: pt(c.x + R, c.y + 0.5 * r))
        p.addQuadCurve(to: pt(c.x + 0.85 * r, c.y + 0.75 * r), control: pt(c.x + R, c.y + 0.75 * r))
        p.addLine(to: pt(c.x + 0.8 * r, c.y + 0.75 * r))
        p.closeSubpath()
        return p
    }

    /// The hair over the top of the head: the upper arc, closed by a curve (short, long and bob).
    static func domePath(_ c: CGPoint, _ r: CGFloat) -> CGPath {
        let cy = c.y - 1
        let p = CGMutablePath()
        p.move(to: pt(c.x - r, cy))
        for k in 1...24 {
            let a = CGFloat.pi - CGFloat.pi * CGFloat(k) / 24
            p.addLine(to: pt(c.x + r * cos(a), cy - r * sin(a)))
        }
        p.addQuadCurve(to: pt(c.x - r, cy), control: pt(c.x, c.y - r - 3))
        p.closeSubpath()
        return p
    }

    /// A half disc above a line through the centre: the flat-topped hair of a bun, and the crown of a cap.
    static func halfDisc(_ c: CGPoint, _ r: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: pt(c.x - r, c.y))
        for k in 1...24 {
            let a = CGFloat.pi - CGFloat.pi * CGFloat(k) / 24
            p.addLine(to: pt(c.x + r * cos(a), c.y - r * sin(a)))
        }
        p.closeSubpath()
        return p
    }
}
