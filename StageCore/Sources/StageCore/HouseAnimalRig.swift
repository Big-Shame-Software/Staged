import CoreGraphics
import Foundation

// The house animal rig (D-0033): a house-style animal posed as HouseStyle poses one in its scenes. A port of
// stage_animals.py's `animal_svg` (HouseStyle D-0068), which is the reference. Four named legs (front and back, near
// and far; a bird's near and far) turn at their tops and fold at the middle (`knee`), feet riding them; the neck
// lowers the neck and head, the head nods, the tail and wings rise, and `pitch` tilts the whole animal front-up about
// its back hips. Some poses are worked out from the animal's own proportions: `graze` lowers the neck until the mouth
// reaches the grass, and `sit` brings the rump down with the front legs upright. Unless the pose says not to (flying),
// the posed animal is then settled so its lowest point meets the ground.

/// An animal's pose: joint angles in degrees (SVG's sense as stage_animals.py takes them), plus the worked-out
/// values `reach` (neck) and `sit` (pitch), and whether to settle on the ground.
public struct HouseAnimalPose: Equatable {
    public var joints: [String: CGFloat] = [:]
    /// `"neck": "reach"`: lower the neck until the mouth reaches the ground.
    public var neckReach = false
    /// `"pitch": "sit"`: a dog's or cat's sit.
    public var pitchSit = false
    public var settle = true
    /// Everything but the legs and feet raised (negative) or lowered, for the walk.
    public var bob: CGFloat = 0
    /// Whether the pose names anything at all (`settle` included, as in stage_animals.py): standing, with no keys,
    /// is never settled.
    public var isEmpty: Bool { !hasKeys }
    var hasKeys = false

    public init() {}

    /// The sides of an animal's legs.
    public static let sides = ["front-near", "front-far", "back-near", "back-far", "near", "far"]
    public static let jointNames: Set<String> = Set(["neck", "head", "tail", "pitch", "wing-near", "wing-far"]
        + sides.flatMap { ["leg-\($0)", "knee-\($0)"] })

    /// HouseStyle's named animal poses (stage_animals.py `ANIMAL_POSES`). Strings are its worked-out values.
    public static let named: [String: [String: Any]] = [
        "stand": [:],
        "walk": ["leg-front-near": 16, "leg-back-far": 14, "leg-front-far": -14, "knee-front-far": 20,
                 "leg-back-near": -16, "knee-back-near": 12, "leg-near": 18, "leg-far": -14, "tail": 8],
        "run": ["leg-front-near": 50, "knee-front-near": 45, "leg-front-far": 30, "knee-front-far": 70,
                "leg-back-near": -50, "knee-back-near": -15, "leg-back-far": -30, "knee-back-far": -30,
                "neck": 25, "tail": 35, "leg-near": 35, "knee-near": 40, "leg-far": -30],
        "graze": ["neck": "reach", "head": 15, "leg-front-near": 10, "tail": -5],
        "sniff": ["head": 30, "pitch": -6, "leg-front-near": 8, "tail": 15],
        "alert": ["neck": -15, "head": -10, "tail": 30],
        "sit": ["pitch": "sit", "neck": -10],
        "lie": ["leg-front-near": 90, "knee-front-near": 170, "leg-front-far": 90, "knee-front-far": 170,
                "leg-back-near": 90, "knee-back-near": 170, "leg-back-far": 90, "knee-back-far": 170,
                "leg-near": 90, "knee-near": 160, "leg-far": 90, "knee-far": 160, "neck": -5, "tail": 40],
        "peck": ["pitch": -35, "tail": 20],
        "fly": ["wing-near": 80, "wing-far": 100, "leg-near": -75, "leg-far": -65, "tail": -10, "settle": false],
    ]

    /// A pose from its keys: joint angles (numbers within ±360), `"neck": "reach"`, `"pitch": "sit"` and
    /// `"settle": false`. Anything else is an error.
    public init(keys: [String: Any]) throws {
        hasKeys = !keys.isEmpty
        for (k, v) in keys {
            if k == "settle" {           // a JSON true or false, never a number that bridges to one
                if let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { throw HouseRecipeError.bad("animal pose settle") }
                guard let b = v as? Bool else { throw HouseRecipeError.bad("animal pose settle") }
                settle = b; continue
            }
            guard Self.jointNames.contains(k) else { throw HouseRecipeError.bad("animal pose joint \(k)") }
            if let s = v as? String {
                if k == "neck" && s == "reach" { neckReach = true; continue }
                if k == "pitch" && s == "sit" { pitchSit = true; continue }
                throw HouseRecipeError.bad("animal pose \(k)")
            }
            let d: Double
            if let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID() { d = n.doubleValue }
            else if let n = v as? Double { d = n }
            else if let n = v as? Int { d = Double(n) }
            else { throw HouseRecipeError.bad("animal pose \(k)") }
            guard d.isFinite, abs(d) <= 360 else { throw HouseRecipeError.bad("animal pose \(k)") }
            joints[k] = CGFloat(d)
        }
    }

    /// A named pose with some keys changed (`{"name": "graze", "tail": 30}` in a scene).
    public init(named name: String, keys: [String: Any] = [:]) throws {
        guard let base = Self.named[name] else { throw HouseRecipeError.bad("animal pose \(name)") }
        try self.init(keys: base.merging(keys) { $1 })
    }
}

public enum HouseAnimalRig {
    /// The drawing order (stage_animals.py `ANIMAL_ORDER`); other parts go last, each group in the order drawn.
    static let order = ["wing-far", "leg-front-far", "foot-front-far", "leg-back-far", "foot-back-far", "leg-far", "foot-far",
                        "tail", "body", "leg-back-near", "foot-back-near", "leg-front-near", "foot-front-near", "leg-near",
                        "foot-near", "neck", "head", "face", "wing-near", "detail"]

    static func side(_ part: String) -> String? {
        for pre in ["leg-", "foot-", "knee-"] where part.hasPrefix(pre) { return String(part.dropFirst(pre.count)) }
        return nil
    }

    /// One turn that places a piece: `deg` (SVG sense) about `centre`; with `start`, a knee: only the half of a leg
    /// beyond the centre turns (a foot turns whole).
    struct Op { let deg: CGFloat; let centre: CGPoint; let start: CGPoint? }

    /// The animal's pieces, the turns each gets, and the settle, worked out as animal_svg does.
    struct Posed {
        let shown: [(step: Int, index: Int, add: HousePlacement)]
        let ops: [[Op]]
        let settle: CGFloat
    }

    static func posed(_ r: HouseRecipe, pose: HouseAnimalPose, variants: Set<String>) -> Posed {
        // build steps then variants (adds + extra), sorted by ANIMAL_ORDER keeping that order within a part
        let all = HouseRecipeDraw.placements(r, variants: variants)
        let built = all.filter { !r.steps[$0.step].variant } + all.filter { r.steps[$0.step].variant }
        let shown = built.enumerated().sorted { l, rr in
            let a = order.firstIndex(of: l.element.add.part) ?? 99, b = order.firstIndex(of: rr.element.add.part) ?? 99
            return a != b ? a < b : l.offset < rr.offset
        }.map(\.element)
        let adds = shown.map(\.add)
        func first(_ part: String) -> HousePlacement? { adds.first { $0.part == part } }
        var legs: [String: HousePlacement] = [:]                 // the last leg piece of each side, as a dict comprehension keeps
        var sides: [String] = []                                  // in the order first drawn, as the dict's keys are
        for a in adds where a.part.hasPrefix("leg-") {
            let sd = side(a.part)!
            if legs[sd] == nil { sides.append(sd) }
            legs[sd] = a
        }
        let backs = sides.filter { $0.hasPrefix("back") || $0 == "near" || $0 == "far" }.map { legs[$0]!.pivot }
        let hip = backs.isEmpty ? CGPoint(x: 0, y: r.ground)
            : CGPoint(x: backs.map(\.x).reduce(0, +) / CGFloat(backs.count), y: backs.map(\.y).reduce(0, +) / CGFloat(backs.count))
        let neck = first("neck"), head = first("head")
        var j = pose.joints
        func v(_ k: String) -> CGFloat { j[k] ?? 0 }

        func ops(_ a: HousePlacement) -> [Op] {
            var o: [Op] = []
            if let sd = side(a.part), let leg = legs[sd] {
                let pv = leg.pivot, knee = CGPoint(x: pv.x, y: leg.y + leg.h / 2)
                if v("knee-\(sd)") != 0 { o.append(Op(deg: v("knee-\(sd)"), centre: knee, start: pv)) }
                if v("leg-\(sd)") != 0 { o.append(Op(deg: -v("leg-\(sd)"), centre: pv, start: nil)) }
            }
            if a.part.hasPrefix("wing-"), v(a.part) != 0 { o.append(Op(deg: v(a.part), centre: a.pivot, start: nil)) }
            if a.part == "tail", v("tail") != 0, let t = first("tail") { o.append(Op(deg: v("tail"), centre: t.pivot, start: nil)) }
            if a.part == "head" || a.part == "face", let h = head, v("head") != 0 {
                o.append(Op(deg: v("head"), centre: h.pivot, start: nil))
            }
            if ["neck", "head", "face"].contains(a.part), let n = neck, v("neck") != 0 {
                o.append(Op(deg: v("neck"), centre: n.pivot, start: nil))
            }
            if v("pitch") != 0 { o.append(Op(deg: -v("pitch"), centre: hip, start: nil)) }
            return o
        }
        // stage_draw.py's path_points: a piece's points, placed and turned with the piece
        func points(_ a: HousePlacement) -> [CGPoint] {
            let c = CGPoint(x: a.x + a.w / 2, y: a.y + a.h / 2)
            let own = HouseRig.turn(a.rotate, about: c)
            let raw: [CGPoint] = r.pieces[a.piece].map { pathPoints($0.pathData) } ?? []
            let pts: [CGPoint] = raw.map { (q: CGPoint) -> CGPoint in
                let x: CGFloat = a.x + q.x * a.w / 100, y: CGFloat = a.y + q.y * a.h / 100
                return CGPoint(x: x, y: y).applying(own)
            }
            return pts.isEmpty ? [c] : pts
        }
        func apply(_ a: HousePlacement, _ pts0: [CGPoint]) -> [CGPoint] {
            var pts = pts0
            for op in ops(a) {
                let t = HouseRig.turn(op.deg, about: op.centre)
                if let s = op.start {
                    let ux = op.centre.x - s.x, uy = op.centre.y - s.y, whole = !a.part.hasPrefix("leg-")
                    pts = pts.map { p in whole || (p.x - op.centre.x) * ux + (p.y - op.centre.y) * uy > 0 ? p.applying(t) : p }
                } else {
                    pts = pts.map { $0.applying(t) }
                }
            }
            return pts
        }
        func lowest() -> CGFloat {
            adds.filter { !["tail", "wing-near", "wing-far"].contains($0.part) }.flatMap { apply($0, points($0)) }.map(\.y).max() ?? r.ground
        }
        // poses worked out from the animal's own proportions
        if pose.neckReach {
            if neck != nil {
                j["neck"] = 0
                for dg in stride(from: 0, through: 120, by: 2) {
                    j["neck"] = CGFloat(dg)
                    let mouth = adds.filter { $0.part == "head" || $0.part == "face" }.flatMap { apply($0, points($0)) }.map(\.y).max()
                    if let m = mouth, m >= r.ground - 3 { break }
                }
            } else {
                j["neck"] = 0; j["head"] = v("head") + 30
            }
        }
        if pose.pitchSit {
            let fr = sides.filter { $0.hasPrefix("front") }, bk = sides.filter { $0.hasPrefix("back") }
            if !fr.isEmpty && !bk.isEmpty {
                func len(_ sd: String) -> CGFloat { r.ground - legs[sd]!.pivot.y }
                let Lf = fr.map(len).reduce(0, +) / CGFloat(fr.count), Lb = bk.map(len).reduce(0, +) / CGFloat(bk.count)
                let d = max(1, fr.map { legs[$0]!.pivot.x }.reduce(0, +) / CGFloat(fr.count) - hip.x)
                let P = asin(max(0, min(0.8, (Lf - 0.35 * Lb) / d))) * 180 / .pi
                j["pitch"] = P
                for sd in fr { j["leg-\(sd)"] = -P }
                for sd in bk { j["leg-\(sd)"] = 95 - P; j["knee-\(sd)"] = 165 }
            } else {
                j["pitch"] = 0
            }
        }
        if v("pitch") != 0 {                                      // legs the pose didn't set stay upright
            for sd in sides where j["leg-\(sd)"] == nil { j["leg-\(sd)"] = -v("pitch") }
        }
        let settle = (!pose.isEmpty && pose.settle) ? r.ground - lowest() : 0
        return Posed(shown: shown, ops: adds.map(ops), settle: settle)
    }

    /// Every mark of a posed animal, in canvas units standing on the recipe's ground line (settled when the pose
    /// says so); `flip` mirrors it between the left and right edges of its pieces' boxes.
    public static func marks(_ r: HouseRecipe, pose: HouseAnimalPose = HouseAnimalPose(), variants: Set<String> = [],
                             flip: Bool = false, look: HouseLook = .scene,
                             tint: ((Int, HousePlacement, HouseRGB) -> (HouseRGB, HouseRGB?))? = nil,
                             place: (HousePlacement) -> CGAffineTransform = { $0.transform }) -> [HouseMark] {
        let p = posed(r, pose: pose, variants: variants)
        let colour = HouseRecipeDraw.colours(r, look: look)
        var out: [HouseRig.Draft] = []
        for (i, e) in p.shown.enumerated() {
            let a = e.add
            guard let piece = r.pieces[a.piece] else { continue }
            var t0 = place(a)
            guard let path = piece.path.copy(using: &t0) else { continue }
            let (c, edge) = tint?(e.step, a, colour[e.step][e.index]) ?? (colour[e.step][e.index], nil)
            var drafts = [HouseRig.Draft(path: path, clip: nil, paint: HouseRig.paint(piece, a, c, edge: edge, solid: false, look: look),
                                         part: a.part, source: (e.step, e.index))]
            for op in p.ops[i] {
                if let s = op.start, a.part.hasPrefix("leg-") {
                    drafts = drafts.flatMap { HouseRig.split($0, shoulder: s, joint: op.centre, deg: -op.deg, colour: c, width: min(a.w, a.h)) }
                } else {
                    for k in drafts.indices { drafts[k].apply(HouseRig.turn(op.deg, about: op.centre)) }
                }
            }
            if pose.bob != 0 && pose.bob.isFinite && !(a.part.hasPrefix("leg-") || a.part.hasPrefix("foot-")) {
                for k in drafts.indices { drafts[k].apply(CGAffineTransform(translationX: 0, y: pose.bob)) }
            }
            out += drafts
        }
        var whole = CGAffineTransform.identity
        if flip {
            let xs = p.shown.map(\.add)
            whole = CGAffineTransform(a: -1, b: 0, c: 0, d: 1, tx: (xs.map(\.x).min() ?? 0) + (xs.map { $0.x + $0.w }.max() ?? 0), ty: 0)
        }
        if p.settle != 0 && p.settle.isFinite { whole = whole.concatenating(CGAffineTransform(translationX: 0, y: p.settle)) }
        if !whole.isIdentity { for i in out.indices { out[i].apply(whole) } }
        return out.map(\.mark)
    }

    /// The walking pose after `distance` drawing units (walk.py, D-0068, D-0071): four legs swing in diagonal pairs,
    /// near fore with far hind, then far fore with near hind; a bird's two legs swing opposite each other; the stride
    /// is matched to the legs' length; the body rises mid-stride. Not settled, as walk.py doesn't settle.
    public static func walk(_ r: HouseRecipe, distance: CGFloat, variants: Set<String> = []) -> HouseAnimalPose {
        var p = HouseAnimalPose()
        p.settle = false
        let legs = HouseRecipeDraw.placements(r, variants: variants).map(\.add).filter { $0.part.hasPrefix("leg-") }
        guard !legs.isEmpty, distance.isFinite else { return p }
        let L = legs.map { r.ground - $0.pivot.y }.reduce(0, +) / CGFloat(legs.count)
        guard L > 0 else { return p }
        let phase = distance / (L * sin(HouseRig.swing * .pi / 180))
        guard phase.isFinite else { return p }
        let s = sin(phase)
        let sign: [String: CGFloat] = ["front-near": 1, "back-far": 1, "front-far": -1, "back-near": -1, "near": -1, "far": 1]
        for sd in Set(legs.compactMap { side($0.part) }) { if let g = sign[sd] { p.joints["leg-\(sd)"] = HouseRig.swing * s * g } }
        p.bob = -1.5 * abs(cos(phase))
        return p
    }

    /// stage_draw.py's `path_points`: a path's points in its 100 by 100 box, in order, ends and control points alike.
    /// As there, every command is read as absolute and an arc's numbers are skipped; Z repeats the path's first point.
    static func pathPoints(_ d: String) -> [CGPoint] {
        var pts: [CGPoint] = [], cmd: Character? = nil, nums: [CGFloat] = [], cur = CGPoint.zero
        let need: [Character: Int] = ["M": 2, "L": 2, "T": 2, "Q": 4, "S": 4, "C": 6]
        for m in HouseRecipeDraw.token.matches(in: d, range: NSRange(d.startIndex..., in: d)) {
            let tok = String(d[Range(m.range, in: d)!])
            if tok.count == 1, let c = tok.first, c.isLetter {
                cmd = Character(c.uppercased()); nums = []
                if cmd == "Z", let f = pts.first { pts.append(f) }
                continue
            }
            guard let v = Double(tok) else { continue }
            nums.append(CGFloat(v))
            if cmd == "H" { cur = CGPoint(x: nums.removeLast(), y: cur.y); pts.append(cur) }
            else if cmd == "V" { cur = CGPoint(x: cur.x, y: nums.removeLast()); pts.append(cur) }
            else if let c = cmd, let n = need[c], nums.count == n {
                for i in stride(from: 0, to: nums.count, by: 2) { pts.append(CGPoint(x: nums[i], y: nums[i + 1])) }
                cur = pts.last!; nums = []
            }
        }
        return pts
    }
}
