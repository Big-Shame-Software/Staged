import CoreGraphics
import Foundation

// Staged staging. A staging file names its places (PlaceSpec) and its scenes: actors with
// looks, a start point, ordered actions (verb, target, seconds) and props. Verbs resolve by meaning first, then by typo.

public struct StageAction {
    public let actor: String
    public let verb: String         // as written
    public let target: String       // an anchor name, or "x,y"
    public let seconds: Double
    public var what: String = ""     // build: the thing built (house)
    public var on: String = ""       // written by mistake as a seat: reported by --check, never drawn (there is no sitting)
    public var parts: [String] = []  // build: the parts, in the order they are drawn
    public var into: String = ""     // enter: the interior place the actor goes into
}

public struct StageProp {
    public let id: String
    public let prop: String         // a prop name the figure drawing knows, e.g. boot
    public let at: String           // an anchor name, or "x,y"
}

public struct StageScene {
    public let id: String
    public let beat: Int
    public let place: PlaceSpec
    public let actors: [String: String]     // actor id -> look (a preset role, e.g. prospector)
    public let start: [String: String]      // actor id -> anchor name or "x,y"
    public let actions: [StageAction]
    public let props: [StageProp]
    public let shot: String                              // "close" frames the scene tight; anything else is the middle shot
    public let door: (open: Double, close: Double, fade: Double)?   // the door opens, shuts, and the snow wedge fades after
    public let gags: [StageGag]
    public var builtStart: [String] = []   // house parts already standing when this scene starts (the "built" key)
    public var extras: [StageExtra] = []   // birds and smoke for this scene (Phase 4)
}

/// A gag as the staging file names it: one of the general forms in StageGags, with its parameters.
public struct StageGag {
    public let kind: String            // seen-as, tilt, prop-puppet
    public let actor: String           // seen-as: who is seen as the shape
    public let shape: String           // seen-as: the shape (a prop name)
    public let from: Double
    public let to: Double
    public let target: String          // tilt: "cabin" (outside) or "room" (inside)
    public let pivot: CGPoint
    public let angle: CGFloat
    public let period: Double
    public let amp: CGFloat
    public let props: [String]         // prop-puppet: the props that dance
    public let at: [String]            // prop-puppet: the anchor for each prop
}

public enum StagePlay {
    /// Reads the staging file: its places and scenes, keyed by place name. Every verb is resolved and logged once.
    public static func load(_ path: String) throws -> (places: [String: PlaceSpec], scenes: [StageScene]) {
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        guard let root = try JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw StageError("not a JSON object") }
        var places: [String: PlaceSpec] = [:]
        for (name, raw) in (root["places"] as? [String: Any] ?? [:]) {
            // anything but a block of fields cannot be a place (and would raise an uncatchable exception below)
            guard raw is [String: Any] else { throw StageError("place \(name) is not a block of fields") }
            guard JSONSerialization.isValidJSONObject(raw) else { throw StageError("place \(name) has a number that cannot be read") }
            let d = try JSONSerialization.data(withJSONObject: raw)
            places[name] = try JSONDecoder().decode(PlaceSpec.self, from: d)
        }
        var scenes: [StageScene] = []
        for s in root["scenes"] as? [[String: Any]] ?? [] {
            guard let id = s["id"] as? String, let placeName = s["place"] as? String, let place = places[placeName] else {
                throw StageError("scene needs an id and a known place")
            }
            let acts = (s["actions"] as? [[String: Any]] ?? []).map { a -> StageAction in
                var act = StageAction(actor: a["actor"] as? String ?? "", verb: a["verb"] as? String ?? "",
                                      target: targetText(a["to"] ?? a["at"]),
                                      seconds: actionSeconds((a["seconds"] as? Double) ?? 3, scene: id))
                act.what = a["what"] as? String ?? ""
                act.on = a["on"] as? String ?? ""
                act.into = a["into"] as? String ?? ""
                act.parts = (a["parts"] as? [String] ?? []).filter { part in
                    if StageHouse.parts.contains(part) { return true }
                    stageFallbackLog.append("fallback: house part \(part) is not one of \(StageHouse.parts.joined(separator: ", ")); dropped (scene \(id))")
                    return false
                }
                // a part is built once: a repeat adds nothing, and a very long list would stall every frame
                var seenParts = Set<String>()
                act.parts = act.parts.filter { seenParts.insert($0).inserted }
                if seenParts.count < (a["parts"] as? [String] ?? []).filter({ StageHouse.parts.contains($0) }).count {
                    stageFallbackLog.append("fallback: a house part is listed more than once; it is built once (scene \(id))")
                }
                return act
            }
            let startParts = (((s["built"] as? [String: Any]) ?? [:])[placeName] as? [String] ?? []).filter { part in
                if StageHouse.parts.contains(part) { return true }
                stageFallbackLog.append("fallback: house part \(part) is not one of \(StageHouse.parts.joined(separator: ", ")); dropped (scene \(id))")
                return false
            }
            let props = (s["props"] as? [[String: Any]] ?? []).map { p in
                StageProp(id: p["id"] as? String ?? "", prop: p["prop"] as? String ?? "", at: targetText(p["at"]))
            }
            var door: (open: Double, close: Double, fade: Double)? = nil
            if let d = s["door"] as? [String: Any], let o = d["open"] as? Double, let c = d["close"] as? Double {
                door = (o, c, (d["fade"] as? Double) ?? 1.5)
            }
            let gags = (s["gags"] as? [[String: Any]] ?? []).map { g -> StageGag in
                var pv = (g["pivot"] as? [Double]) ?? [0, 0]
                if pv.count < 2 {
                    stageCastProblems.append("scene \(id): a gag's pivot needs two numbers, [x, y]; [0, 0] is used")
                    pv = [0, 0]
                }
                return StageGag(kind: g["gag"] as? String ?? "", actor: g["actor"] as? String ?? "", shape: g["as"] as? String ?? "",
                                from: (g["from"] as? Double) ?? 0, to: (g["to"] as? Double) ?? 0, target: g["target"] as? String ?? "",
                                pivot: CGPoint(x: pv[0], y: pv[1]), angle: CGFloat((g["angle"] as? Double) ?? 0),
                                period: (g["period"] as? Double) ?? 1, amp: CGFloat((g["amp"] as? Double) ?? 10),
                                props: g["props"] as? [String] ?? [], at: (g["at"] as? [String]) ?? [])
            }
            var scene = StageScene(id: id, beat: s["beat"] as? Int ?? 0, place: place,
                                     actors: CastReel.actorLooks(s["actors"] as? [String: Any] ?? [:], label: "scene \(id)"),
                                     start: (s["start"] as? [String: Any] ?? [:]).mapValues { targetText($0) },
                                     actions: acts, props: props, shot: s["shot"] as? String ?? "middle", door: door, gags: gags)
            scene.builtStart = startParts
            scene.extras = parseExtras(s["extras"] as? [[String: Any]] ?? [], scene: id)
            scenes.append(scene)
        }
        for sc in scenes { checkVerbs(sc) }
        checkExtras(scenes)
        StageSeat.check(scenes, places: places)
        return (places, scenes)
    }

    public static let maxActionSeconds = 3600.0    // one action: an hour

    /// An action's length, held between 0 and the longest allowed. An enormous number would overflow the clock.
    static func actionSeconds(_ s: Double, scene id: String) -> Double {
        let held = min(max(0, s), maxActionSeconds)
        if held != s { stageFallbackLog.append("fallback: seconds \(s) -> \(Int(held)) (scene \(id))") }
        return held
    }

    public static func targetText(_ v: Any?) -> String {
        if let s = v as? String { return s }
        if let a = v as? [Double], a.count == 2 { return "\(a[0]),\(a[1])" }
        if let a = v as? [Int], a.count == 2 { return "\(a[0]),\(a[1])" }
        return ""
    }

    /// A verb resolved: as written, by meaning (the table), or by typo (2 edits or fewer). Unknown verbs walk.
    public static func resolveVerb(_ v: String) -> (String, String) {
        let w = v.lowercased().trimmingCharacters(in: .whitespaces)
        if StageKit.knownVerbs.contains(w) { return (w, "as written") }
        if let m = StageKit.verbMeaning[w] { return (m, "meaning") }
        if let t = StageKit.typoNearest(w, in: StageKit.knownVerbs) { return (t, "typo") }
        return ("walk", "no near verb")
    }

    public static func checkVerbs(_ scene: StageScene) {
        for a in scene.actions where resolveVerb(a.verb).0 == "sit" {
            stageFallbackLog.append("fallback: sit is drawn standing (scene \(scene.id); no figure sits)")
        }
        for a in scene.actions where scene.actors[a.actor] == "dog" {
            let (v, _) = resolveVerb(a.verb)
            if ["eat", "take", "give", "fight", "use"].contains(v) {
                stageCastProblems.append("scene \(scene.id): actor \(a.actor) is a dog, and a dog cannot \(v)")
            }
        }
        for a in scene.actions {
            let (v, how) = resolveVerb(a.verb)
            if how != "as written" { stageFallbackLog.append("fallback: verb \(a.verb) -> \(v) (\(how); scene \(scene.id))") }
        }
    }

    /// The pose of an action. There is no sitting: a sit is drawn standing, the same as the other verbs.
    static func poseOf(_ a: StageAction, _ verb: String, _ look: String) -> Pose {
        poseFor(verb)
    }

    /// The pose for a resolved verb.
    public static func poseFor(_ verb: String) -> Pose {
        switch verb {
        case "sit": return .stand         // sitting is not drawn: the figure stands
        case "eat": return .eat
        case "stand": return .stand
        case "use": return .bend          // a bend to the table or the tool
        case "wag": return .wave        // a dog's tail swings in the wave pose
        case "build": return .bend        // a bend at the work, after the walk to the plot
        case "take", "give": return .carry // an arm out, holding or handing over
        case "fight": return .swing       // arms swinging
        default: return .walk
        }
    }

    public static func point(_ text: String, _ anchors: [String: CGPoint]) -> CGPoint? {
        if let p = anchors[text] { return p }
        let parts = text.split(separator: ",").compactMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        if parts.count == 2 { return CGPoint(x: parts[0], y: parts[1]) }
        stageFallbackLog.append("fallback: anchor \(text) not on this place (dropped)")
        return nil
    }

    /// Each actor's frame object at time t, from its start and its ordered actions.
    public static func figures(_ scene: StageScene, anchors: [String: CGPoint], t: Double, arrivals: Set<String> = []) -> [FrameObject] {
        var out: [FrameObject] = []
        for (actor, look) in scene.actors.sorted(by: { $0.key < $1.key }) {
            var pos = point(scene.start[actor] ?? (arrivals.contains(actor) ? "door" : "off-left"), anchors) ?? CGPoint(x: -260, y: StageKit.horizon)
            var pose: Pose = .stand
            var facing: CGFloat = 1
            var clock = 0.0
            var placed = false
            var walked: CGFloat = 0        // stage units travelled so far this scene: the stride's phase
            func length(_ p: CGPoint, _ q: CGPoint) -> CGFloat { hypot(q.x - p.x, q.y - p.y) }
            for a in scene.actions where a.actor == actor {
                let (v, _) = resolveVerb(a.verb)
                guard let to = point(a.target, anchors) else { continue }
                let dur = max(0.01, a.seconds)
                let from = pos
                facing = to.x < from.x ? -1 : 1
                if v == "enter", !a.into.isEmpty {
                    // walks to the door; once through it the actor is inside, and no longer drawn
                    let dur = max(0.01, a.seconds)
                    let tl = t - clock
                    if tl < dur {
                        let k = CGFloat(max(0, tl / dur))
                        pos = CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)
                        out.append(figure(actor, look, .walk, pos, facing, dist: walked + length(from, to) * k))
                    }
                    placed = true
                    break
                }
                if v == "build", a.what == "house", !a.parts.isEmpty {
                    // the builder walks to the plot, then from work spot to work spot, bending while each part draws
                    let travel = dur * StageHouse.travelShare
                    let tl = t - clock
                    if tl < dur {
                        if tl < travel {
                            let k = CGFloat(max(0, tl / travel))
                            pos = CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)
                            out.append(figure(actor, look, .walk, pos, facing, dist: walked + length(from, to) * k))
                        } else {
                            let b = StageHouse.builder(a.parts, seconds: dur, t: tl)
                            out.append(figure(actor, look, b.walking ? .walk : .bend,
                                              CGPoint(x: to.x + b.x, y: to.y), b.facing,
                                              dist: walked + length(from, to) + StageHouse.walked(a.parts, seconds: dur, t: tl)))
                        }
                        placed = true
                        break
                    }
                    walked += length(from, to) + StageHouse.walked(a.parts, seconds: dur, t: dur)
                    pos = CGPoint(x: to.x + StageHouse.endOffset(a.parts), y: to.y)
                    clock += dur
                    continue
                }
                // walk and enter cover the whole action; sit and eat travel in the first quarter, then hold
                let seated = (v == "sit" || v == "eat" || v == "build")
                let travel = seated ? dur * 0.25 : dur
                if t < clock + travel {
                    let k = CGFloat(max(0, (t - clock) / travel))
                    pos = CGPoint(x: from.x + (to.x - from.x) * k, y: from.y + (to.y - from.y) * k)
                    pose = seated && k >= 1 ? poseOf(a, v, look) : (seated ? .walk : poseOf(a, v, look))
                    out.append(figure(actor, look, pose, pos, facing, dist: walked + length(from, to) * k))
                    placed = true
                    break
                }
                walked += length(from, to)
                pos = to
                pose = poseOf(a, v, look)
                clock += dur
                if t < clock { out.append(figure(actor, look, pose, pos, facing)); placed = true; break }
            }
            if !placed { out.append(figure(actor, look, pose, pos, facing)) }
        }
        return out
    }

    /// `dist` is the stage units the actor has travelled so far in the scene; a walking figure's stride follows it.
    public static func figure(_ actor: String, _ look: String, _ pose: Pose, _ pos: CGPoint, _ facing: CGFloat,
                              dist: CGFloat = 0) -> FrameObject {
        FrameObject(id: ObjectID(actor), kind: look == "dog" ? .dog : .person, pose: pose, facing: facing,
                    variant: look == "dog" ? "dog" : "full:" + look,
                    anchor: pos, dist: dist, speed: 0, visible: true)
    }

    public static func propObjects(_ scene: StageScene, anchors: [String: CGPoint]) -> [FrameObject] {
        scene.props.compactMap { p in
            guard let at = point(p.at, anchors) else { return nil }
            return FrameObject(id: ObjectID(p.id), kind: .prop, pose: .stand, facing: 1, variant: p.prop,
                               anchor: at, dist: 0, speed: 0, visible: true)
        }
    }

    /// Renders one scene at time t, the middle shot: the built place, the props and the figures. The interior is framed
    /// narrower (about 75% of the exterior width), so the cast reads at the scale of the host's level's rooms.
    public static func renderScene(_ scene: StageScene, t: Double, to out: String) -> Bool {
        guard let img = image(scene, t: t) else { return false }
        writePNG(img, to: out)
        return true
    }

    /// The seconds a scene takes: the longest of its actors' action times.
    public static func duration(_ scene: StageScene) -> Double {
        scene.actors.keys.map { a in scene.actions.filter { $0.actor == a }.reduce(0) { $0 + $1.seconds } }.max() ?? 0
    }

    /// One frame of a scene at time t, as an image (the middle shot unless the scene says close).
    /// `clock` is the reel clock (time since the reel started), next to the scene time `t`. Nothing reads it yet
    /// (Phase 1 of the 1.0 features), so the pixels are the same with or without it.
    public static func image(_ scene: StageScene, t: Double, shot: StageShot? = nil, clock: Double? = nil,
                             sky: [StageSky] = [], reelTotal: Double = 0, builtBefore: Set<String> = [],
                             animateSnow: Bool = false, arrivals: Set<String> = [], inside: Set<String> = []) -> CGImage? {
        // the door: open from its open time to its close time; the snow wedge is strongest at the door and fades after it shuts
        var open = false
        var wedge: CGFloat = 0
        if let d = scene.door {
            open = t >= d.open && t < d.close
            if t >= d.open && t < d.close { wedge = 1 }
            else if t >= d.close { wedge = max(0, 1 - CGFloat((t - d.close) / max(0.01, d.fade))) }
        }
        var built = StageKit.build(scene.place, doorOpen: open, snowT: animateSnow ? (clock ?? 0.5) : 0.5)
        // the reel's sky: a moon behind every outdoor scene it covers, placed on the reel clock (nothing is drawn without a clock)
        if let c = clock {
            let p = StageKit.resolve(scene.place)
            if p.kind == "pass" || p.kind == "claim" || !p.interior {
                for s in sky where s.over == nil || (s.over ?? []).contains(scene.id) {
                    if let at = StageSkyBlock.position(s, clock: c, reelTotal: reelTotal) {
                        built.marks += StageSkyBlock.marks(s, at: at, ink: p.time == "night" ? .paper : .ochre, sky: StageKit.skyInk(p))
                    }
                }
            }
        }
        // the house: the parts standing before this scene and the parts drawn in it so far, at the plot anchor
        if let plot = built.anchors["plot"] {
            let trims = StageHouse.trims(scene, t: t, builtBefore: builtBefore)
            let material = StageHouse.wallInk(scene.place.material)
            for part in StageHouse.parts {
                if let k = trims[part], k > 0 {
                    built.marks += StageHouse.marks(part, at: plot, material: material, trim: k,
                                             doorOpen: part == "door" && StageSeat.doorOpen(scene, t: t),
                                             lit: scene.place.time == "night")
                }
            }
        }
        // birds and smoke: outdoors for the birds; the smoke comes from a chimney that is built
        if !scene.extras.isEmpty {
            let c = clock ?? t
            let p = StageKit.resolve(scene.place)
            let outdoor = p.kind == "pass" || p.kind == "claim" || !p.interior
            let chimneyUp = (StageHouse.trims(scene, t: t, builtBefore: builtBefore)["chimney"] ?? 0) >= 1
            for e in scene.extras {
                switch e.kind {
                case "birds":
                    if outdoor { built.marks += StageBirds.marks(count: e.count, every: e.every, clock: c, horizon: StageKit.horizon) }
                case "smoke":
                    if chimneyUp, let plot = built.anchors["plot"] {
                        built.marks += StageSmoke.marks(source: CGPoint(x: plot.x + 88, y: plot.y - 522), clock: c)
                    }
                default: break
                }
            }
        }
        // someone inside the house shows in its lit window at night, in an outdoor scene, once the window is built
        if !inside.isEmpty, !scene.place.interior, StageKit.resolve(scene.place).time == "night",
           let plot = built.anchors["plot"], (StageHouse.trims(scene, t: t, builtBefore: builtBefore)["window"] ?? 0) >= 1 {
            built.marks += StageSeat.silhouettes(inside.sorted(), plot: plot)
        }
        var objs = figures(scene, anchors: built.anchors, t: t, arrivals: arrivals) + propObjects(scene, anchors: built.anchors)
        for g in scene.gags {
            switch g.kind {
            case "tilt":
                let rect = g.target == "room" ? CGRect(x: -2000, y: -3000, width: 8000, height: 8000) : CGRect(x: 930, y: 560, width: 700, height: 880)
                let ang = StageGags.tiltAngle(t: t, start: g.from, period: g.period, amplitude: g.angle)
                built.marks = StageGags.tilt(built.marks, pivot: g.pivot, angle: ang, inside: rect)
                if g.target == "room" {
                    // the shared lean and slide rule: every figure on the floor turns and climbs the high side
                    objs = objs.map { o in
                        let q = StageGags.slide(o.anchor, pivot: g.pivot, angle: ang, elapsed: t - g.from, uphill: g.period)
                        return FrameObject(id: o.id, kind: o.kind, pose: o.pose, facing: o.facing, variant: o.variant, anchor: q, dist: o.dist, speed: o.speed, visible: o.visible)
                    }
                }
            case "seen-as":
                if let shape = StageGags.seenAs(actor: g.actor, as: g.shape, of: g.actor, t: t, from: g.from, to: g.to) {
                    objs = objs.map { o in o.id == ObjectID(g.actor)
                        ? FrameObject(id: o.id, kind: .prop, pose: .stand, facing: o.facing, variant: shape, anchor: o.anchor, dist: 0, speed: 0, visible: true)
                        : o }
                }
            case "prop-puppet":
                for (i, name) in g.props.enumerated() where i < g.at.count {
                    guard let base = point(g.at[i], built.anchors) else { continue }
                    let off = StageGags.puppetOffset(t: t, index: i, start: g.from, period: g.period, amplitude: g.amp)
                    objs.append(FrameObject(id: ObjectID("puppet-" + name), kind: .prop, pose: .stand, facing: 1, variant: name,
                                            anchor: CGPoint(x: base.x + off.x, y: base.y + off.y), dist: 0, speed: 0, visible: true))
                }
            default: break
            }
        }
        // the shot: the owner's override if given, else the scene's own shot (close, or the middle shot)
        let effective: StageShot = shot ?? (scene.shot == "close" ? .close : .middle)
        let cam: Camera
        switch effective {
        case .close: cam = Camera(cx: 1150, cy: 1500, w: 700)
        case .wide: cam = Camera(cx: 1100, cy: scene.place.interior ? 1250 : 1000, w: 3200)
        case .middle:
            if scene.place.interior { cam = Camera(cx: 1100, cy: 1250, w: 1800) }
            else { cam = Camera(cx: 1100, cy: 1000, w: 2400) }
        }
        let frame = SceneFrame(t: t, objects: objs, camera: cam)
        guard let ctx = makeBitmap(width: 960, height: 720, aa: true) else { return nil }
        render(ctx, size: CGSize(width: 960, height: 720), cam: cam,
                         marks: built.marks + StageKit.snowWedge(strength: wedge) + StageHooks.drawFrame(frame), opts: RenderOptions(stage: 9, palette: .fourInk, aa: true))
        return ctx.makeImage()
    }
}

public struct StageError: Error { public let message: String; init(_ m: String) { message = m } }
