import CoreGraphics
import Foundation

// The house people rig (D-0032): a house-style person posed as HouseStyle poses one in its scenes. A port of
// stage_people.py's `_item_svg` and `hand_point` (with stage_draw.py's `split_limb`) and of motion.py's walk (D-0071),
// which are the reference. Parts and pivots come from the recipe: arms turn at the shoulder and legs at the hip (the
// piece's pivot); elbows and knees bend at the middle of the limb, which is split across its axis there with a
// round joint over the seam; hands and feet ride the forearm and shin; leg garments follow the knee by where they
// sit (D-0072); the torso leans about the hip while the legs stay planted; `drop` lowers the figure so a knee or
// seat meets the floor and shortens a long skirt to match. Pieces are drawn far side first (BACK_FIRST, D-0086), the
// near arm over the body and its garments (D-0126), the house head over the arms, and a held prop last, its grip at
// the hand.

/// A person's near side (toward the viewer) or far side.
public enum HouseSide: String, CaseIterable { case near, far }

/// A pose: joint angles in degrees for a person facing right (a flip mirrors it). `arm`: forward and up from
/// hanging, at the shoulder; `elbow`: the forearm turned further forward and up; `leg`: forward from hanging, at the
/// hip; `knee`: the shin folded back; `lean`: the torso, arms and head tilted forward about the hips (negative leans
/// back); `drop`: the figure lowered this far, in drawing units; `bob`: everything above the legs raised (negative)
/// or lowered (the walk used it until M2; it now lowers the whole figure by `drop`, as motion.py does).
public struct HousePose: Equatable {
    public var lean: CGFloat = 0, drop: CGFloat = 0, bob: CGFloat = 0
    public var arm: [HouseSide: CGFloat] = [:], elbow: [HouseSide: CGFloat] = [:]
    public var leg: [HouseSide: CGFloat] = [:], knee: [HouseSide: CGFloat] = [:]

    public init() {}

    /// HouseStyle's named poses (stage_people.py `POSES`, D-0057, D-0064, D-0092). Standing is no pose at all.
    public static let named: [String: [String: Double]] = [
        "recoil": ["lean": -12, "arm-near": 95, "elbow-near": 45, "arm-far": 70, "elbow-far": 55, "leg-far": 14, "leg-near": -12],
        "plead": ["lean": 14, "arm-near": 75, "elbow-near": 30, "arm-far": 60, "elbow-far": 40, "leg-far": 8, "leg-near": -10],
        "threaten": ["lean": 8, "arm-near": 150, "elbow-near": 25, "arm-far": 125, "elbow-far": 30, "leg-far": 12, "leg-near": -12],
        "shelter": ["lean": 6, "arm-far": 65, "elbow-far": 70, "arm-near": -35, "elbow-near": 0, "leg-far": 10, "leg-near": -10],
        "advance": ["lean": 10, "arm-near": 35, "elbow-near": 20, "arm-far": -25, "elbow-far": 15, "leg-far": 20, "leg-near": -18],
        "point": ["lean": 5, "arm-near": 90, "elbow-near": 0, "arm-far": 10, "elbow-far": 35],
        "listen": ["lean": 8, "arm-near": 20, "elbow-near": 75, "arm-far": 5, "elbow-far": 10],
        "climb": ["lean": 6, "arm-near": 160, "elbow-near": 20, "arm-far": 135, "elbow-far": 35, "leg-far": 40, "leg-near": -4],
        "kneel": ["lean": 8, "arm-near": 75, "elbow-near": 30, "arm-far": 60, "elbow-far": 40,
                  "leg-far": 90, "knee-far": 90, "knee-near": 90, "drop": 20],
        "sit": ["arm-near": 25, "elbow-near": 45, "arm-far": 20, "elbow-far": 45,
                "leg-far": 90, "knee-far": 90, "leg-near": 85, "knee-near": 85, "drop": 19],
    ]

    /// The joints a pose may name.
    public static let jointNames: Set<String> = Set(["lean", "drop"] + ["arm", "elbow", "leg", "knee"].flatMap { j in
        HouseSide.allCases.map { "\(j)-\($0.rawValue)" } })

    /// A pose from joint values (`"arm-near": 90`, `"lean": 8`…). An unknown joint or a number that isn't finite is
    /// an error; angles are kept within ±360 and a drop within ±1000.
    public init(joints: [String: Double]) throws {
        for (k, v) in joints {
            guard Self.jointNames.contains(k) else { throw HouseRecipeError.bad("pose joint \(k)") }
            guard v.isFinite, abs(v) <= (k == "drop" ? 1000 : 360) else { throw HouseRecipeError.bad("pose \(k)") }
            let parts = k.split(separator: "-").map(String.init)
            let d = CGFloat(v)
            if k == "lean" { lean = d; continue }
            if k == "drop" { drop = d; continue }
            let side = HouseSide(rawValue: parts[1])!
            switch parts[0] {
            case "arm": arm[side] = d
            case "elbow": elbow[side] = d
            case "leg": leg[side] = d
            default: knee[side] = d
            }
        }
    }

    /// Every joint is a finite number (the vars can be set without `init(joints:)`'s checks).
    public var isFinite: Bool {
        ([lean, drop, bob] + [arm, elbow, leg, knee].flatMap(\.values)).allSatisfy(\.isFinite)
    }

    /// A named pose with some joints changed (`{"name": "plead", "elbow-near": 20}` in a scene).
    public init(named name: String, joints: [String: Double] = [:]) throws {
        guard let base = Self.named[name] else { throw HouseRecipeError.bad("pose \(name)") }
        try self.init(joints: base.merging(joints) { $1 })
    }

    /// The pose `u` of the way from `a` to `b`, joint by joint, in a straight line (the caller shapes `u`, for example
    /// with smoothstep). A joint one pose doesn't name counts as 0. `u` is kept within 0 to 1; at 0 the result is `a`
    /// itself and at 1 it is `b` itself, not a computed copy.
    public static func blend(_ a: HousePose, _ b: HousePose, _ u: CGFloat) -> HousePose {
        guard u > 0 else { return a }
        guard u < 1 else { return b }
        func mix(_ x: CGFloat, _ y: CGFloat) -> CGFloat { x + (y - x) * u }
        func mixed(_ x: [HouseSide: CGFloat], _ y: [HouseSide: CGFloat]) -> [HouseSide: CGFloat] {
            var out: [HouseSide: CGFloat] = [:]
            for k in Set(x.keys).union(y.keys) { out[k] = mix(x[k] ?? 0, y[k] ?? 0) }
            return out
        }
        var p = HousePose()
        p.lean = mix(a.lean, b.lean); p.drop = mix(a.drop, b.drop); p.bob = mix(a.bob, b.bob)
        p.arm = mixed(a.arm, b.arm); p.elbow = mixed(a.elbow, b.elbow)
        p.leg = mixed(a.leg, b.leg); p.knee = mixed(a.knee, b.knee)
        return p
    }
}

/// A prop held in one hand: drawn upright with its grip at the hand.
public struct HouseHold {
    public let recipe: HouseRecipe
    public let hand: HouseSide
    public init(_ recipe: HouseRecipe, hand: HouseSide = .near) { self.recipe = recipe; self.hand = hand }
}

/// How a scene draws one item beyond its pose (stage_people.py's item keys and its colouring under the scene's sky).
public struct HouseItemStyle {
    /// Build pieces left out, by their order in the drawing (`skip`, e.g. lightning on most clouds).
    public var skip: Set<Int> = []
    /// A stroked `body` piece is filled, so a landform hides what is behind it (`solid`).
    public var solid = false
    /// The whole item turned this many degrees about the middle of its foot, after a flip (`lean`).
    public var lean: CGFloat = 0
    /// A piece's colour as shown: given its step, the placement and its house colour, the fill and, if it isn't the
    /// usual 55% outline, the outline's colour.
    public var tint: ((Int, HousePlacement, HouseRGB) -> (HouseRGB, HouseRGB?))? = nil
    /// The house head's colours as shown.
    public var headColours: ((HouseHead.Colours) -> HouseHead.Colours)? = nil
    /// A held prop's piece colour as shown (fill and outline override).
    public var propTint: ((HouseRGB) -> (HouseRGB, HouseRGB?))? = nil
    /// Head fields that change for this item alone (a scene's `head`), over the drawing's own house head.
    public var head: [String: Any] = [:]
    /// A person whose drawing has no house head keeps their drawn head, face, hair and hat (a scene's people
    /// without a heads entry); otherwise they get the default house head, as on drawing sheets.
    public var drawnHeadWithoutHouseHead = false
    /// A vehicle's distance rolled, in drawing units (M3, D-0055): each `wheel` piece turns about its pivot by this over
    /// its wheel's radius, forward for the way the drawing faces. 0 draws the wheels as drawn.
    public var roll: CGFloat = 0
    /// Which way the vehicle's drawing faces (its `vehicle` block), for the wheels' sense and the riders' heads.
    public var facesLeft = false
    /// Heads shown in a vehicle's windows, drawn over the vehicle and clipped to their windows.
    public var riders: [HouseRider] = []
    /// The `horns` mark on the house head (FORMAT-2 §3.6, D-0058): drawn over the head, taking its every move.
    public var horns = false
    public init() {}
}

/// A person inside a vehicle, shown only as a head in a window (FORMAT-2 §4.5, §15.1): the house head, its centre
/// and radius in the vehicle's canvas units, clipped to the window's box.
public struct HouseRider {
    public var spec: HouseHeadSpec
    public var colours: HouseHead.Colours
    public var window: CGRect
    public var radius: CGFloat
    /// The `horns` mark on this head (D-0058), in the horns' own colours.
    public var horns: HouseHead.Colours? = nil
    public init(spec: HouseHeadSpec, colours: HouseHead.Colours, window: CGRect, radius: CGFloat, horns: HouseHead.Colours? = nil) {
        self.spec = spec; self.colours = colours; self.window = window; self.radius = radius; self.horns = horns
    }
    /// The head's centre: the window's middle, its chin on the window's foot.
    public var centre: CGPoint { CGPoint(x: window.midX, y: window.maxY - radius) }
}

public enum HouseRig {
    /// The paint for a piece in a colour, with an outline override and `solid`.
    static func paint(_ p: HousePiece, _ a: HousePlacement, _ c: HouseRGB, edge: HouseRGB?, solid: Bool, look: HouseLook) -> HouseMark.Paint {
        if p.fill || (solid && a.part == "body") { return .fill(c, edge: c == .ink ? nil : (edge ?? c.darker(0.55))) }
        return HouseRecipeDraw.paint(p, a, c, look: look)
    }

    /// The drawing order in a scene (stage_people.py `BACK_FIRST` through layer_order.py `layered`): hair behind the
    /// head, then far limbs and a vehicle's far wheels (FORMAT-2 §15.3), then near legs and feet (behind body
    /// garments, D-0086), then the rest, then the near arm over the body and every garment, a cape too (HouseStyle
    /// D-0126), each group in the order drawn. The house head and a held prop are drawn after all of these.
    static let backFirst: [String: Double] = [
        "hair-back": 0, "arm-far": 1, "leg-far": 1, "foot-far": 1, "garment-arm-far": 1, "garment-leg-far": 1,
        "hand-far": 1, "wheel-far": 1, "leg-near": 1.5, "foot-near": 1.5,
        "arm-near": 3, "garment-arm-near": 3, "hand-near": 3]
    static let armParts: [HouseSide: [String]] = [.near: ["arm-near", "hand-near", "garment-arm-near"],
                                                 .far: ["arm-far", "hand-far", "garment-arm-far"]]
    static let legParts: [HouseSide: [String]] = [.near: ["leg-near", "foot-near", "garment-leg-near"],
                                                 .far: ["leg-far", "foot-far", "garment-leg-far"]]

    /// The pieces shown, in scene drawing order: the build steps' pieces, then the variants' (stage_people.py's
    /// `adds + extra`), sorted by BACK_FIRST keeping that order within a rank.
    public static func shown(_ r: HouseRecipe, variants: Set<String>, skip: Set<Int> = []) -> [(step: Int, index: Int, add: HousePlacement)] {
        let all = HouseRecipeDraw.placements(r, variants: variants)
        let build = all.filter { !r.steps[$0.step].variant }.enumerated().filter { !skip.contains($0.offset) }.map(\.element)
        let built = build + all.filter { r.steps[$0.step].variant }
        return built.enumerated().sorted { l, rr in
            let a = backFirst[l.element.add.part] ?? 2, b = backFirst[rr.element.add.part] ?? 2
            return a != b ? a < b : l.offset < rr.offset
        }.map(\.element)
    }

    /// The left and right edges of the drawing's boxes (every piece shown, its head and hair included): a flip
    /// mirrors the figure between them, and a scene places the left edge.
    public static func span(_ r: HouseRecipe, variants: Set<String> = [], skip: Set<Int> = []) -> (left: CGFloat, right: CGFloat) {
        let s = shown(r, variants: variants, skip: skip).map(\.add)
        return (s.map(\.x).min() ?? 0, s.map { $0.x + $0.w }.max() ?? 0)
    }

    /// The hips: the middle of the leg pieces' pivots, or nil when there are no legs.
    static func hip(_ shown: [HousePlacement]) -> CGPoint? {
        let p = shown.filter { $0.part == "leg-near" || $0.part == "leg-far" }.map(\.pivot)
        guard !p.isEmpty else { return nil }
        return CGPoint(x: p.map(\.x).reduce(0, +) / CGFloat(p.count), y: p.map(\.y).reduce(0, +) / CGFloat(p.count))
    }

    /// Turned `deg` degrees about `c`, SVG's sense (clockwise on screen, y down).
    static func turn(_ deg: CGFloat, about c: CGPoint) -> CGAffineTransform {
        CGAffineTransform(translationX: c.x, y: c.y).rotated(by: deg * .pi / 180).translatedBy(x: -c.x, y: -c.y)
    }

    /// The end of the arm on `side` once posed (stage_people.py `hand_point`): the end of the arm piece's long axis
    /// farther from the shoulder, bent at the elbow, turned at the shoulder and leaned with the torso.
    public static func handPoint(_ r: HouseRecipe, side: HouseSide, pose: HousePose, variants: Set<String> = [],
                                 skip: Set<Int> = []) -> CGPoint? {
        let s = shown(r, variants: variants, skip: skip).map(\.add)
        guard let arm = s.first(where: { $0.part == "arm-\(side.rawValue)" }) else { return nil }
        let c = CGPoint(x: arm.x + arm.w / 2, y: arm.y + arm.h / 2), p = arm.pivot
        let own = turn(arm.rotate, about: c)
        let ends = [CGPoint(x: c.x, y: arm.y + arm.h).applying(own), CGPoint(x: c.x, y: arm.y).applying(own)]
        func d2(_ e: CGPoint) -> CGFloat { (e.x - p.x) * (e.x - p.x) + (e.y - p.y) * (e.y - p.y) }
        var e = d2(ends[1]) > d2(ends[0]) ? ends[1] : ends[0]
        if let el = pose.elbow[side], el != 0 { e = e.applying(turn(-el, about: c)) }
        e = e.applying(turn(-(pose.arm[side] ?? 0), about: p))
        if pose.lean != 0, let h = hip(s) { e = e.applying(turn(pose.lean, about: h)) }
        return CGPoint(x: e.x, y: e.y + pose.bob)
    }

    /// One mark on its way through the rig.
    struct Draft {
        var path: CGPath, clip: CGPath?
        let paint: HouseMark.Paint, part: String, source: (step: Int, index: Int)?
        mutating func apply(_ t: CGAffineTransform) {
            var t = t
            path = path.copy(using: &t) ?? path
            if let c = clip { clip = c.copy(using: &t) ?? c }
        }
        var mark: HouseMark { HouseMark(path: path, paint: paint, part: part, source: source, clip: clip) }
    }

    /// stage_draw.py's `split_limb`: the limb cut across its axis at `joint`; the half toward the shoulder stays, the
    /// other half and a round joint (the limb's colour, no outline) turn `deg` degrees (SVG sense) about the joint.
    static func split(_ d: Draft, shoulder: CGPoint, joint: CGPoint, deg: CGFloat, colour: HouseRGB, width: CGFloat) -> [Draft] {
        var ux = joint.x - shoulder.x, uy = joint.y - shoulder.y
        let L = hypot(ux, uy) > 0 ? hypot(ux, uy) : 1
        ux /= L; uy /= L
        let nx = -uy, ny = ux, e = joint
        func half(_ sign: CGFloat) -> CGPath {
            let p = CGMutablePath()
            p.addLines(between: [CGPoint(x: e.x + 400 * nx, y: e.y + 400 * ny), CGPoint(x: e.x - 400 * nx, y: e.y - 400 * ny),
                                 CGPoint(x: e.x - 400 * nx + sign * 400 * ux, y: e.y - 400 * ny + sign * 400 * uy),
                                 CGPoint(x: e.x + 400 * nx + sign * 400 * ux, y: e.y + 400 * ny + sign * 400 * uy)])
            p.closeSubpath()
            return p
        }
        var a = d; a.clip = half(-1)
        var b = d; b.clip = half(1)
        let r = width / 2
        var disc = Draft(path: CGPath(ellipseIn: CGRect(x: e.x - r, y: e.y - r, width: 2 * r, height: 2 * r), transform: nil),
                         clip: nil, paint: .pen(fill: colour, stroke: nil, pixels: 0, round: false), part: d.part, source: d.source)
        let t = turn(-deg, about: e)
        b.apply(t); disc.apply(t)
        return [a, b, disc]
    }

    /// Every mark of a posed person (or any drawing: one without arms or legs is drawn as it stands, in scene
    /// order), in canvas units with the figure standing on the recipe's ground line, lowered by the pose's drop.
    /// `flip` mirrors it between its left and right edges (`span`). `place` gives each piece's own transform (the
    /// golden test uses it to copy the reference's printed precision).
    public static func marks(_ r: HouseRecipe, pose: HousePose = HousePose(), variants: Set<String> = [],
                             holds: HouseHold? = nil, flip: Bool = false, look: HouseLook = .scene,
                             style: HouseItemStyle = HouseItemStyle(),
                             place: (HousePlacement) -> CGAffineTransform = { $0.transform }) -> [HouseMark] {
        let pose = pose.isFinite ? pose : HousePose()      // a pose set by hand with NaN or infinity stands
        let all = shown(r, variants: variants, skip: style.skip)
        let adds = all.map(\.add)
        let colour = HouseRecipeDraw.colours(r, look: look)
        let houseHead = r.isPerson && !(style.drawnHeadWithoutHouseHead && r.houseHead == nil)
        let headPiece = houseHead ? all.first { $0.add.part == "head" } : nil
        let hipPoint = hip(adds)
        func first(_ part: String) -> HousePlacement? { adds.first { $0.part == part } }
        func isLeg(_ part: String) -> Bool { part.hasPrefix("leg-") || part.hasPrefix("foot-") || part.hasPrefix("garment-leg-") }
        func planted(_ a: HousePlacement) -> Bool {
            if legParts.values.contains(where: { $0.contains(a.part) }) { return true }
            guard a.part == "garment-body", let h = hipPoint else { return false }
            return a.y + a.h / 2 > h.y
        }
        var out: [Draft] = []
        let wheelR = style.roll != 0 && style.roll.isFinite ? wheelRadii(adds) : [:]
        for e in all {
            let a = e.add
            if houseHead && (HouseRecipeDraw.faceParts.contains(a.part) || (headPiece.map { $0.step == e.step && $0.index == e.index } ?? false)) { continue }
            guard let p = r.pieces[a.piece] else { continue }
            var t0 = place(a)
            guard let path = p.path.copy(using: &t0) else { continue }
            let (c, edge) = style.tint?(e.step, a, colour[e.step][e.index]) ?? (colour[e.step][e.index], nil)
            var drafts = [Draft(path: path, clip: nil, paint: paint(p, a, c, edge: edge, solid: style.solid, look: look),
                                part: a.part, source: (e.step, e.index))]
            func each(_ t: CGAffineTransform) { for i in drafts.indices { drafts[i].apply(t) } }
            let width = min(a.w, a.h)
            if let side = HouseSide.allCases.first(where: { armParts[$0]!.contains(a.part) }) {
                if let el = pose.elbow[side], el != 0, let arm = first("arm-\(side.rawValue)") {
                    let joint = CGPoint(x: arm.x + arm.w / 2, y: arm.y + arm.h / 2)
                    if a.part.hasPrefix("arm-") || a.part.hasPrefix("garment-arm-") {
                        drafts = split(drafts[0], shoulder: arm.pivot, joint: joint, deg: el, colour: c, width: width)
                    } else {
                        each(turn(-el, about: joint))           // the hand rides the forearm
                    }
                }
                if let deg = pose.arm[side], let arm = first("arm-\(side.rawValue)") { each(turn(-deg, about: arm.pivot)) }
            }
            let lside = HouseSide.allCases.first(where: { legParts[$0]!.contains(a.part) })
            if let side = lside, let k = pose.knee[side], k != 0, let leg = first("leg-\(side.rawValue)") {
                let knee = CGPoint(x: leg.pivot.x, y: leg.y + leg.h / 2)
                // a leg garment goes by where it sits (D-0072): wholly below the knee it rides the shin, wholly
                // above it stays with the thigh, across the knee it bends
                let garment = a.part.hasPrefix("garment-leg-")
                let below = garment && a.y >= knee.y - 2, above = garment && a.y + a.h <= knee.y + 3
                if a.part.hasPrefix("leg-") || (garment && !below && !above) {
                    drafts = split(drafts[0], shoulder: leg.pivot, joint: knee, deg: -k, colour: c, width: width)
                } else if a.part.hasPrefix("foot-") || below {
                    each(turn(k, about: knee))
                }
            }
            if pose.drop != 0 && a.part == "garment-body" && planted(a) {     // a long skirt shortens, staying on the floor
                let k = max(0.2, (a.h - pose.drop) / a.h)
                each(CGAffineTransform(translationX: 0, y: a.y).scaledBy(x: 1, y: k).translatedBy(x: 0, y: -a.y))
            }
            if let side = lside, let deg = pose.leg[side], deg != 0, let leg = first("leg-\(side.rawValue)") {
                each(turn(-deg, about: leg.pivot))
            }
            if Self.wheelParts.contains(a.part), let rad = wheelR[wheelKey(a.pivot)], rad > 0 {
                each(turn((style.facesLeft ? -1 : 1) * style.roll / rad * 180 / .pi, about: a.pivot))
            }
            if pose.lean != 0, let h = hipPoint, !planted(a) { each(turn(pose.lean, about: h)) }
            if pose.bob != 0 && !isLeg(a.part) { each(CGAffineTransform(translationX: 0, y: pose.bob)) }
            out += drafts
        }
        // the house head, over the arms, leaning and bobbing with the torso
        if let h = headPiece?.add {
            var spec = (r.houseHead ?? HouseHeadSpec()).resolved(variants: r.variants.filter(variants.contains))
            if !style.head.isEmpty, let s = try? spec.merging(json: style.head) { spec = s }
            let skin = HouseRecipeDraw.skins[spec.skin] ?? HouseRecipeDraw.skins["skin2"]!
            let plain = HouseHead.Colours.plain(skin: skin, accent: r.bodyColour)
            let colours = style.headColours?(plain) ?? plain
            var t = h.transform.inverted().concatenating(place(h))
            if pose.lean != 0, let hp = hipPoint { t = t.concatenating(turn(pose.lean, about: hp)) }
            if pose.bob != 0 { t = t.concatenating(CGAffineTransform(translationX: 0, y: pose.bob)) }
            var head = HouseHead.marks(spec, over: h, colours: colours)
            if style.horns { head += HouseHorns.marks(over: h, child: spec.child, colours: HouseHorns.colours(style.headColours)) }
            for m in head {
                var d = Draft(path: m.path, clip: nil, paint: m.paint, part: m.part, source: nil)
                if !t.isIdentity { d.apply(t) }
                out.append(d)
            }
        }
        // a held prop: upright, its grip (or a fifth of the way up from its foot) at the hand
        if let hold = holds, let hp = handPoint(r, side: hold.hand, pose: pose, variants: variants, skip: style.skip) {
            let pr = hold.recipe
            let padds = HouseRecipeDraw.placements(pr)
            if !padds.isEmpty {
                let xs0 = padds.map(\.add.x).min()!, xs1 = padds.map { $0.add.x + $0.add.w }.max()!
                let top = padds.map(\.add.y).min()!
                let g = padds.first { $0.add.part == "grip" }?.add
                let grip = g.map { CGPoint(x: $0.x + $0.w / 2, y: $0.y + $0.h / 2) }
                    ?? CGPoint(x: (xs0 + xs1) / 2, y: pr.ground - 0.2 * (pr.ground - top))
                let shift = CGAffineTransform(translationX: hp.x - grip.x, y: hp.y - grip.y)
                for e in padds {
                    guard let p = pr.pieces[e.add.piece] else { continue }
                    var t = place(e.add).concatenating(shift)
                    guard let path = p.path.copy(using: &t) else { continue }
                    let (c, edge) = style.propTint?(HouseRecipeDraw.base(e.add, pr)) ?? (HouseRecipeDraw.base(e.add, pr), nil)
                    out.append(Draft(path: path, clip: nil, paint: paint(p, e.add, c, edge: edge, solid: false, look: look),
                                     part: "prop", source: nil))
                }
            }
        }
        // riders' heads in a vehicle's windows, over the drawing, each clipped to its window; a drawing that faces
        // left mirrors them so they look the way it goes
        for rd in style.riders where rd.radius > 0 && rd.radius.isFinite {
            let c = rd.centre
            var t = CGAffineTransform.identity
            if style.facesLeft { t = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: 2 * c.x, ty: 0) }
            let clip = CGPath(rect: rd.window, transform: nil)
            for m in HouseHead.marks(rd.spec, centre: c, radius: rd.radius, colours: rd.colours) {
                var d = Draft(path: m.path, clip: nil, paint: m.paint, part: "rider", source: nil)
                if !t.isIdentity { d.apply(t) }
                d.clip = clip
                out.append(d)
            }
            // the horns stand up out of the window: clipped only at the window's sides and foot
            if let hc = rd.horns {
                let w = rd.window, up = 3 * rd.radius
                let hornClip = CGPath(rect: CGRect(x: w.minX, y: w.minY - up, width: w.width, height: w.height + up), transform: nil)
                for m in HouseHorns.marks(centre: c, radius: rd.radius, colours: hc) {
                    var d = Draft(path: m.path, clip: nil, paint: m.paint, part: "horns", source: nil)
                    if !t.isIdentity { d.apply(t) }
                    d.clip = hornClip
                    out.append(d)
                }
            }
        }
        var whole = CGAffineTransform.identity
        let sp = span(r, variants: variants, skip: style.skip)
        if flip { whole = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: sp.left + sp.right, ty: 0) }
        if style.lean != 0 && style.lean.isFinite { whole = whole.concatenating(turn(style.lean, about: CGPoint(x: (sp.left + sp.right) / 2, y: r.ground))) }
        if pose.drop != 0 { whole = whole.concatenating(CGAffineTransform(translationX: 0, y: pose.drop)) }
        if !whole.isIdentity { for i in out.indices { out[i].apply(whole) } }
        return out.map(\.mark)
    }

    // MARK: wheels (M3)

    /// The parts that turn as wheels: near ones in step order, far ones drawn behind the body (FORMAT-2 §15.3).
    static let wheelParts: Set<String> = ["wheel", "wheel-far"]

    static func wheelKey(_ p: CGPoint) -> String { "\((p.x * 100).rounded()),\((p.y * 100).rounded())" }

    /// Each wheel's radius, by its pivot: half the larger side of the biggest `wheel` piece turning about that point.
    static func wheelRadii(_ adds: [HousePlacement]) -> [String: CGFloat] {
        var out: [String: CGFloat] = [:]
        for a in adds where wheelParts.contains(a.part) {
            let k = wheelKey(a.pivot)
            out[k] = max(out[k] ?? 0, max(a.w, a.h) / 2)
        }
        return out
    }

    /// The radius a vehicle's wheels roll on: the largest wheel's, or nil with none.
    public static func wheelRadius(_ r: HouseRecipe, variants: Set<String> = []) -> CGFloat? {
        wheelRadii(shown(r, variants: variants).map(\.add)).values.max()
    }

    // MARK: the walk

    /// The walk's numbers, as HouseStyle's accepted motion clips have them (motion.py, D-0071, D-0072): each leg
    /// swings this far either side of hanging; the swinging leg's thigh comes forward by `hipLift` as its knee folds
    /// by `kneeLift` mid-swing, so the toe clears the ground; a free arm swings opposite its leg, `armSwing` times the
    /// leg's angle, its elbow bent by `armElbow`; an arm that holds something keeps its angle and sways by `heldSway`
    /// times the leg's.
    public static let swing: CGFloat = 11.5, hipLift: CGFloat = 20, kneeLift: CGFloat = 35
    public static let armSwing: CGFloat = 1.2, armElbow: CGFloat = 8, heldSway: CGFloat = 0.5

    /// The walking pose after `distance` drawing units (motion.py's walk, D-0071; M2, D-0054). Each half-stride one
    /// leg is planted: it turns from +swing to -swing at exactly the angle that keeps its foot on the spot where it
    /// landed while the body goes forward evenly (sin θ = sin swing − d / L), so the foot never creeps. The other leg
    /// swings through with its knee lifted, and the figure is lowered (`drop`) so its lowest sole just meets the
    /// ground. The arm on `holding`'s side keeps `carry`'s angle and elbow, swaying a little; a free arm swings
    /// opposite its leg. A figure without legs stands.
    public static func walk(_ r: HouseRecipe, distance: CGFloat, variants: Set<String> = [],
                            holding: HouseSide? = nil, carry: HousePose = HousePose()) -> HousePose {
        let adds = shown(r, variants: variants).map(\.add)
        var p = HousePose()
        guard let h = hip(adds), distance.isFinite, distance >= 0 else { return p }
        let L = r.ground - h.y
        guard L > 0 else { return p }
        let s = sin(swing * .pi / 180)
        guard let (stance, local, u) = stance(L: L, distance: distance) else { return p }
        let free: HouseSide = stance == .near ? .far : .near
        let deg = asin(min(1, max(-1, s - local / L))) * 180 / .pi
        let lift = sin(.pi * u)
        p.leg = [stance: deg, free: -deg + hipLift * lift]
        p.knee = [free: kneeLift * lift]
        let sole = lowestSole(adds, pose: p)
        if sole.isFinite { p.drop = r.ground - sole }
        for side in HouseSide.allCases {
            let leg = p.leg[side] ?? 0
            if side == holding {
                p.arm[side] = (carry.arm[side] ?? 0) - heldSway * leg
                if let e = carry.elbow[side], e != 0 { p.elbow[side] = e }
            } else {
                p.arm[side] = -armSwing * leg
                p.elbow[side] = armElbow
            }
        }
        return p
    }

    /// Which leg is planted after `distance` drawing units, how far into its half-stride, and that as a fraction:
    /// the near leg first, then each in turn every 2 L sin(swing).
    public static func stance(_ r: HouseRecipe, distance: CGFloat, variants: Set<String> = []) -> (side: HouseSide, u: CGFloat)? {
        guard let h = hip(shown(r, variants: variants).map(\.add)), let s = stance(L: r.ground - h.y, distance: distance) else { return nil }
        return (s.side, s.u)
    }

    /// How far the body goes in one half-stride, 2 L sin(swing), in drawing units; nil without legs.
    public static func swingStep(_ r: HouseRecipe, variants: Set<String> = []) -> CGFloat? {
        guard let h = hip(shown(r, variants: variants).map(\.add)), r.ground > h.y else { return nil }
        return 2 * (r.ground - h.y) * sin(swing * .pi / 180)
    }

    static func stance(L: CGFloat, distance: CGFloat) -> (side: HouseSide, local: CGFloat, u: CGFloat)? {
        guard L > 0, distance.isFinite, distance >= 0 else { return nil }
        let step = 2 * L * sin(swing * .pi / 180)
        let k = (distance / step).rounded(.down), local = distance - k * step
        return (k.truncatingRemainder(dividingBy: 2) == 0 ? .near : .far, local, min(1, max(0, local / step)))
    }

    /// The lowest point of either foot once the legs are posed (motion.py `sole`): the corners of each foot piece (or
    /// of the leg, when it has none), turned by the piece's own rotation, then at the knee, then at the hip.
    static func lowestSole(_ adds: [HousePlacement], pose: HousePose) -> CGFloat {
        var low = -CGFloat.infinity
        for side in HouseSide.allCases {
            guard let leg = adds.first(where: { $0.part == "leg-\(side.rawValue)" }) else { continue }
            var t = CGAffineTransform.identity
            if let k = pose.knee[side], k != 0 { t = turn(k, about: CGPoint(x: leg.pivot.x, y: leg.y + leg.h / 2)) }
            if let d = pose.leg[side], d != 0 { t = t.concatenating(turn(-d, about: leg.pivot)) }
            let feet = adds.filter { $0.part == "foot-\(side.rawValue)" }
            for f in feet.isEmpty ? [leg] : feet {
                let own = turn(f.rotate, about: CGPoint(x: f.x + f.w / 2, y: f.y + f.h / 2))
                for c in [CGPoint(x: f.x, y: f.y), CGPoint(x: f.x + f.w, y: f.y), CGPoint(x: f.x, y: f.y + f.h), CGPoint(x: f.x + f.w, y: f.y + f.h)] {
                    low = max(low, c.applying(own).applying(t).y)
                }
            }
        }
        return low
    }
}
