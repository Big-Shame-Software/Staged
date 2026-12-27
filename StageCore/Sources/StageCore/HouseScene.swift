import CoreGraphics
import Foundation

// A house-style scene (D-0034): HouseStyle's world, drawn as its compose.py draws a frame. A port of compose.py's
// `scene_svg` and `resolve_camera` and stage_env.py's `background`, `room_background`, `env_colour`, `rain_svg` and
// `snow_svg`, in the house treatments (outdoors B, rooms C): skies, grounds and their bands, the street with its
// paving, rooms with their walls, floors and openings, the times day, sunset, night, storm, dim and lit (night and
// dim darken everything but what glows; people darken less and their black lifts to slate; warm discs behind what
// glows), rain and snow, and the camera, which never shows bare paper. Items are drawn with HouseRig and
// HouseAnimalRig. A scene is read from `house-scene/1`: a production's scene with its drawings named as catalogue
// paths (`treasure-island/cast/jim-hawkins`).

public struct HouseScene {
    /// The ground line an item is drawn in order of within its layer: its `y`, or the seat piece's line a reel's sitter
    /// is sorted at (HouseDepth, FORMAT-2 §20.1).
    static func sortY(_ it: [String: Any]) -> CGFloat { (it["_depth"] as? HouseDepth)?.y ?? num(it["y"]) ?? 0 }

    public static let format = "house-scene/1"
    public let id: String
    public let time: String
    public let frame: String
    public let env: [String: Any]
    public let room: [String: Any]
    public let rain: [String: Any]?
    public let snowfall: [String: Any]?
    /// The camera as written, or as a house reel's pan has it at the moment drawn (M5).
    public internal(set) var camera: [String: Any]?
    public var items: [[String: Any]]

    public static let times: Set<String> = ["day", "dawn", "sunset", "night", "storm", "dim", "lit"]

    public init(json o: [String: Any]) throws {
        guard o["format"] as? String == Self.format else { throw HouseRecipeError.unknownFormat(o["format"] as? String) }
        guard let sc = o["scene"] as? [String: Any] else { throw HouseRecipeError.missing("scene") }
        guard let id = sc["id"] as? String else { throw HouseRecipeError.missing("scene id") }
        self.id = id
        time = (sc["time"] as? String) ?? "day"
        guard Self.times.contains(time) else { throw HouseRecipeError.bad("scene time") }
        frame = (sc["frame"] as? String) ?? "open"
        guard ["open", "street", "room"].contains(frame) else { throw HouseRecipeError.bad("scene frame") }
        env = (sc["env"] as? [String: Any]) ?? [:]
        room = (sc["room"] as? [String: Any]) ?? [:]
        // an empty table is no weather, as Python's `if sc.get("rain")`
        rain = (sc["rain"] as? [String: Any]).flatMap { $0.isEmpty ? nil : $0 }
        snowfall = (sc["snowfall"] as? [String: Any]).flatMap { $0.isEmpty ? nil : $0 }
        for w in [rain, snowfall].compactMap({ $0 }) where w["density"] != nil {
            guard let d = num(w["density"]), d >= 0.01, d <= 100 else { throw HouseRecipeError.bad("weather density") }
        }
        camera = sc["camera"] as? [String: Any]
        guard let its = sc["items"] as? [[String: Any]], !its.isEmpty else { throw HouseRecipeError.missing("scene items") }
        guard its.count <= 500 else { throw HouseRecipeError.tooBig("scene items") }
        for it in its {
            guard it["use"] is String, num(it["x"]) != nil else { throw HouseRecipeError.bad("scene item") }
            guard it["on"] != nil || num(it["y"]) != nil else { throw HouseRecipeError.bad("scene item y") }
            if it["scale"] != nil { guard let k = num(it["scale"]), k > 0, k <= 100 else { throw HouseRecipeError.bad("scene item scale") } }
            for key in ["lean", "sink", "layer"] where it[key] != nil {
                guard num(it[key]) != nil else { throw HouseRecipeError.bad("scene item \(key)") }
            }
        }
        items = its
    }
}

// MARK: colours (stage_env.py)

public enum HouseWorld {
    public static let horizon: CGFloat = 1450, wallLine: CGFloat = 1660, worldBottom: CGFloat = 1900
    static let fire = HouseRGB(hex: "#ffc43d")!, fireEdge = HouseRGB(hex: "#e2572b")!, lit = HouseRGB(hex: "#f7c85a")!
    static func c(_ h: String) -> HouseRGB { HouseRGB(hex: h)! }
    /// Dawn (HouseStyle D-0131, look A, rose): its sky and band of first light, and the cool colour that scenery
    /// (and less, people) moves toward before the sun is up; ground, road and water are the day's, moved the same way.
    static let dawnTint = c("#4a4a78"), dawnAmount = 0.22, dawnActors = 0.12
    static func dawn(_ day: String) -> HouseRGB { mix(c(day), dawnTint, dawnAmount) }
    static let sky = ["day": c("#dce9f6"), "sunset": c("#f7d9b5"), "night": c("#1b1733"), "storm": c("#9a9aa8"), "dawn": c("#e8cdd6")]
    static let band = ["sunset": c("#ecbf94"), "night": c("#2a224a"), "dawn": c("#f4d8c4")]
    static let ground = ["day": c("#d2e8be"), "sunset": c("#d9dfb6"), "night": c("#1f3d2c"), "storm": c("#a9b89a"), "dawn": dawn("#d2e8be")]
    static let road = ["day": c("#e8d6b8"), "night": c("#3a3348"), "dawn": dawn("#e8d6b8")]
    static let water = ["day": c("#9fc6e6"), "sunset": c("#a9c0d6"), "night": c("#2c3e66"), "dawn": dawn("#9fc6e6")]
    static let walls = ["plaster": c("#efe4c8"), "stone": c("#e4e4ea"), "framing": c("#f2e2bc"), "rock": c("#4a4458"), "paper": c("#dccba4"),
                         "metal": c("#c3c8cf")]
    static let floors = ["boards": c("#dcc39a"), "flags": c("#d3d3dc"), "earth": c("#d9c4a0"), "carpet": c("#a8645a"),
                          "plate": c("#aab0b8")]
    static let post = c("#7a5a3a"), snowGround = c("#eef1f5"), snowRoad = c("#dde3ea"), rainColour = c("#527AB5")

    /// A table's colour for the time, or its day colour.
    static func pick(_ t: [String: HouseRGB], _ time: String) -> HouseRGB { t[time] ?? t["day"]! }

    /// `c` moved `t` of the way toward `d`, each channel rounded down (stage_env.py `mix`).
    public static func mix(_ a: HouseRGB, _ b: HouseRGB, _ t: Double) -> HouseRGB {
        func m(_ x: Int, _ y: Int) -> Int { Int(Double(x) + Double(y - x) * t) }
        return HouseRGB(r: m(a.r, b.r), g: m(a.g, b.g), b: m(a.b, b.b))
    }

    /// A colour under the scene's sky (stage_env.py `env_colour`, treatment B): night and storm darken and cool
    /// everything that doesn't glow; a dim room darkens it; people (`actor`) keep more of their colour, and their
    /// black lifts to a dark slate.
    public static func env(_ c0: HouseRGB, time: String, glowing: Bool, actor: Bool) -> HouseRGB {
        var c = c0
        let black = c == .ink
        if (time == "night" || time == "storm") && !glowing {
            c = mix(c, HouseRGB(hex: "#141a33")!, time == "night" ? (actor ? 0.3 : 0.55) : (actor ? 0.15 : 0.3))
        }
        if time == "dawn" && !glowing { c = mix(c, dawnTint, actor ? dawnActors : dawnAmount) }       // first light (D-0131)
        if time == "dim" && !glowing { c = mix(c, HouseRGB(hex: "#1e1a22")!, actor ? 0.25 : 0.45) }
        if actor && black && ["night", "storm", "dim"].contains(time) && !glowing { c = mix(c, HouseRGB(hex: "#8a90b0")!, 0.22) }
        return c
    }
}

/// Python's modulo for the scene's mark patterns (never negative for a positive divisor).
@inline(__always) func pmod(_ a: Int, _ b: Int) -> Int { let r = a % b; return r < 0 ? r + b : r }

/// Python's `range(start, stop, step)` for a positive step.
func prange(_ a: Int, _ b: Int, _ step: Int) -> StrideTo<Int> { stride(from: a, to: b, by: step) }

/// A scene number: finite and within ±100000 (the world is 1800 by 1900), else nil.
func num(_ v: Any?) -> CGFloat? {
    guard let n = v as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite,
          abs(n.doubleValue) <= 100_000 else { return nil }
    return CGFloat(n.doubleValue)
}

// MARK: drawing

/// A scene ready to paint: its view (world units) and picture size (pixels), and its layers of marks in world units.
public struct HouseFrame {
    public var viewBox: CGRect
    public var size: CGSize
    public var marks: [HouseMark] = []

    /// Paints the frame into `ctx`, a bitmap of `size` pixels (y up, as CoreGraphics bitmaps are). `pixelScale` is
    /// the bitmap's device pixels per unit over HouseStyle's own for this frame; it scales the outlines and pens,
    /// which are measured in device pixels. At 1 the frame is drawn exactly as HouseStyle draws it.
    public func draw(in ctx: CGContext, pixelScale: CGFloat = 1) {
        ctx.saveGState()
        let W = size.width, H = size.height
        ctx.translateBy(x: 0, y: H); ctx.scaleBy(x: 1, y: -1)
        // SVG's viewBox, meet and centred (xMidYMid)
        let k = min(W / viewBox.width, H / viewBox.height)
        ctx.translateBy(x: (W - viewBox.width * k) / 2, y: (H - viewBox.height * k) / 2)
        ctx.scaleBy(x: k, y: k)
        ctx.translateBy(x: -viewBox.minX, y: -viewBox.minY)
        var look = HouseLook.sceneFrame
        look.pixelScale = pixelScale
        HouseRecipeDraw.draw(marks, in: ctx, look: look)
        ctx.restoreGState()
    }
}

/// Values a reel sets on an item for one frame (HouseReel). They aren't JSON, so a scene file can't write them.
/// A moving vehicle: its wheels' roll, which way its drawing faces, and the heads in its windows (M3, D-0055).
struct HouseVehicleFrame { var roll: CGFloat; var facesLeft: Bool; var riders: [HouseRider] }
/// An actor inside a vehicle: drawn only as a head in the vehicle's window.
struct HouseHiddenItem {}

extension HouseScene {
    /// The frame as compose.py draws it. `drawing` finds a catalogue drawing by its path.
    /// `layoutOnly` stops once the camera, the items' places and the frame's size are settled (and any that cannot be
    /// are refused), without making the marks: a reel's cheap check that a scene can be drawn.
    public func render(_ drawing: (String) throws -> HouseRecipe, layoutOnly: Bool = false) throws -> HouseFrame {
        var items = self.items
        var recipes: [Int: HouseRecipe] = [:]
        func r(_ i: Int) throws -> HouseRecipe {
            if let x = recipes[i] { return x }
            let x = try drawing(items[i]["use"] as! String); recipes[i] = x; return x
        }
        func variants(_ it: [String: Any]) -> Set<String> { (it["variant"] as? String).map { [$0] } ?? [] }
        func scale(_ it: [String: Any]) -> CGFloat { num(it["scale"]) ?? 1 }
        func allAdds(_ i: Int) throws -> [HousePlacement] {
            HouseRecipeDraw.placements(try r(i), variants: variants(items[i])).map(\.add)
        }
        func width(_ i: Int) throws -> CGFloat {
            let a = try allAdds(i)
            return ((a.map { $0.x + $0.w }.max() ?? 0) - (a.map(\.x).min() ?? 0)) * scale(items[i])
        }
        func itemTop(_ i: Int) throws -> CGFloat {
            let rr = try r(i), v = variants(items[i])
            let ys = rr.steps.filter { !$0.variant || v.contains($0.label) }.flatMap(\.add).map(\.y)
            return layoutY(i) - (rr.ground - (ys.min() ?? rr.ground)) * scale(items[i])
        }
        /// The y an item is laid out at: its own, or a flier's fixed height (HouseReel, M6), so the frame keeps one size.
        func layoutY(_ i: Int) -> CGFloat { num(items[i]["_layoutY"]) ?? num(items[i]["y"])! }
        // standing on another item's outline: {"on": id} at the item's middle, `sink` (2) into it
        let byID = Dictionary(items.enumerated().compactMap { e in (e.element["id"] as? String).map { ($0, e.offset) } }) { _, b in b }          // a repeated id names the last, as a dict comprehension keeps
        for i in items.indices {
            guard let on = items[i]["on"] as? String else { continue }
            guard let t = byID[on], num(items[t]["y"]) != nil else { throw HouseRecipeError.bad("scene item on \(on)") }
            let x = num(items[i]["x"])! + (try width(i)) / 2
            guard let y = try surfaceY(t, x: x, items: items, recipe: r) else { throw HouseRecipeError.bad("nothing of \(on) to stand on") }
            items[i]["y"] = Double(y + (num(items[i]["sink"]) ?? 2))
        }
        for i in items.indices where num(items[i]["y"]) == nil { throw HouseRecipeError.bad("scene item y") }
        // the camera (resolve_camera) and the shot
        var cam: (x: CGFloat, y: CGFloat, w: CGFloat)? = nil
        if let c = camera {
            if let fit = c["fit"] as? [Int] {
                guard !fit.isEmpty else { throw HouseRecipeError.bad("camera fit") }
                var x0 = CGFloat.infinity, y0 = CGFloat.infinity, x1 = -CGFloat.infinity, y1 = -CGFloat.infinity
                for i in fit {
                    guard items.indices.contains(i) else { throw HouseRecipeError.bad("camera fit") }
                    // a flier (HouseReel, M6) counts the whole of its flight in the picture, not where it is, so the frame
                    // keeps one size
                    if let b = items[i]["_fitBox"] as? [Double], b.count == 3 {
                        x0 = min(x0, CGFloat(b[0])); y0 = min(y0, try itemTop(i)); x1 = max(x1, CGFloat(b[1]) + (try width(i))); y1 = max(y1, CGFloat(b[2]))
                        continue
                    }
                    let x = num(items[i]["x"])!
                    x0 = min(x0, x); y0 = min(y0, try itemTop(i)); x1 = max(x1, x + (try width(i))); y1 = max(y1, layoutY(i))
                }
                let pad = (num(c["pad"]) ?? 0.5) * 115
                let h = max(y1 - y0 + 2 * pad, (x1 - x0 + 2 * pad) * 9 / 16, 115 / 0.30)
                let w = h * 16 / 9
                let top = min((y0 + y1) / 2 - h / 2, HouseWorld.worldBottom - 5 - h)
                cam = (r1((x0 + x1) / 2 - w / 2), r1(top), r1(w))
            } else if let x = num(c["x"]), let y = num(c["y"]), let w = num(c["w"]), w >= 10 {
                cam = (x, y, w)
            } else { throw HouseRecipeError.bad("camera") }
        }
        let X0 = cam.map { min(0, Int(floor($0.x / 10)) * 10 - 60) } ?? 0
        let X1 = cam.map { max(1800, Int($0.x + $0.w) + 60) } ?? 1800
        guard let top0 = try items.indices.filter({ items[$0]["on"] == nil }).map(itemTop).min() else {
            throw HouseRecipeError.bad("every scene item stands on another")
        }
        var Y0 = top0 - 80
        guard Y0 > -20_000 else { throw HouseRecipeError.tooBig("scene height") }
        if let c = cam { Y0 = min(Y0, c.y - 30) }
        let W = CGFloat(X1 - X0), H = HouseWorld.worldBottom - Y0
        var frame: HouseFrame
        if let c = cam {
            let ch = c.w * 9 / 16
            frame = HouseFrame(viewBox: CGRect(x: c.x, y: c.y - 30, width: c.w, height: ch + 30),
                               size: CGSize(width: 3600, height: (3600 * (ch + 30) / c.w).rounded(.toNearestOrEven)))
        } else {
            frame = HouseFrame(viewBox: CGRect(x: CGFloat(X0), y: Y0 - 30, width: W, height: H + 30),
                               size: CGSize(width: (W * 2).rounded(.toNearestOrEven), height: (H * 2 + 60).rounded(.toNearestOrEven)))
        }
        guard frame.size.width >= 1, frame.size.height >= 1, frame.size.width <= 16_384, frame.size.height <= 16_384 else {
            throw HouseRecipeError.tooBig("frame pixels")
        }
        if layoutOnly { return frame }
        // compose.py prints the viewBox to one place; rain and snow take it unrounded
        let vb = frame.viewBox, rawViewBox = vb
        frame.viewBox = CGRect(x: r1(vb.minX), y: r1(vb.minY), width: r1(vb.width), height: r1(vb.height))
        let world = World(X0: X0, X1: X1, Y0: Y0, time: time)
        var out: [HouseMark] = [world.rect(frame.viewBox, HouseRGB(hex: "#f4efe1")!)]
        out += background(world)
        // items back to front, rain behind the first person, warm discs behind what glows
        let room = self.frame == "room"
        let haloC: HouseRGB = room
            ? HouseWorld.mix(HouseWorld.env(HouseWorld.walls[(self.room["wall"] as? String) ?? "plaster"] ?? HouseWorld.walls["plaster"]!,
                                            time: time, glowing: false, actor: false), HouseWorld.lit, 0.4)
            : HouseWorld.mix(HouseWorld.pick(HouseWorld.sky, time), HouseWorld.lit, 0.32)
        var weather = (rain != nil ? rainMarks(rawViewBox) : []) + (snowfall != nil ? snowMarks(rawViewBox) : [])
        var halos: [HouseMark] = [], drawn: [HouseMark] = []
        let order = items.indices.sorted { a, b in
            let la = num(items[a]["layer"]) ?? 0, lb = num(items[b]["layer"]) ?? 0
            return la != lb ? la < lb : Self.sortY(items[a]) < Self.sortY(items[b])
        }
        for i in order {
            let rr = try r(i)
            if !weather.isEmpty && (items[i]["use"] as! String).split(separator: "/").dropFirst().first == "cast" {
                drawn += weather; weather = []
            }
            let (marks, discs) = try item(items[i], rr, drawing: drawing)
            let d = discs.map { world.disc($0, haloC) }
            if room { drawn += d } else { halos += d }
            drawn += marks
        }
        drawn += weather
        out += halos + drawn
        // every frame keeps a paper header band on top (D-0053, D-0059)
        out.append(world.rect(CGRect(x: frame.viewBox.minX, y: frame.viewBox.minY, width: frame.viewBox.width, height: 30),
                              HouseRGB(hex: "#f4efe1")!))
        frame.marks = out
        return frame
    }

    func r1(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.1f", Double(v)))!) }

    // MARK: one item (stage_people.py `_item_svg`, stage_animals.py `animal_svg`)

    func item(_ it: [String: Any], _ r: HouseRecipe, drawing: (String) throws -> HouseRecipe) throws -> ([HouseMark], [(CGFloat, CGFloat, CGFloat)]) {
        if it["_hidden"] is HouseHiddenItem { return ([], []) }      // a rider inside a vehicle (HouseReel)
        let use = it["use"] as! String
        let actor = use.split(separator: "/").dropFirst().first == "cast"
        let s = num(it["scale"]) ?? 1
        let variant = it["variant"] as? String
        let variants: Set<String> = variant.map { [$0] } ?? []
        let glow = (it["glow"] as? Bool) ?? false
        let flip = (it["flip"] as? Bool) ?? false
        let x = num(it["x"])!, y = num(it["y"])!
        let night = ["night", "storm", "dim"].contains(time)
        let extraSteps = Set(r.steps.indices.filter { r.steps[$0].variant && variants.contains(r.steps[$0].label) })
        let glowSteps = (variant == "LIT" || variant == "FIRE") ? extraSteps : []
        let fireSteps = variant == "FIRE" ? extraSteps : []
        var marks: [HouseMark]
        var discs: [(CGFloat, CGFloat, CGFloat)] = []
        var left: CGFloat, drop: CGFloat = 0
        let tint: (Int, HousePlacement, HouseRGB) -> (HouseRGB, HouseRGB?) = { step, _, c in
            if fireSteps.contains(step) { return (HouseWorld.fire, HouseWorld.fireEdge) }
            return (HouseWorld.env(c, time: self.time, glowing: glow || glowSteps.contains(step), actor: actor), nil)
        }
        if r.kind == "animal" {
            var pose = HouseAnimalPose()
            if let p = it["_pose"] as? HouseAnimalPose { pose = p }       // a reel's computed pose (HouseReel); a scene file can't write one
            else if let p = it["pose"] as? String { pose = try HouseAnimalPose(named: p) }
            else if var d = it["pose"] as? [String: Any] {
                if let n = d.removeValue(forKey: "name") as? String { pose = try HouseAnimalPose(named: n, keys: d) }
                else { pose = try HouseAnimalPose(keys: d) }
            }
            marks = HouseAnimalRig.marks(r, pose: pose, variants: variants, flip: flip, tint: tint, place: Self.printed)
            left = HouseRig.span(r, variants: variants).left
        } else {
            var pose = HousePose()
            func joints(_ d: [String: Any]) -> [String: Double] { d.compactMapValues { num($0).map(Double.init) } }
            if let p = it["_pose"] as? HousePose { pose = p }
            else if let p = it["pose"] as? String { pose = try HousePose(named: p) }
            else if var d = it["pose"] as? [String: Any] {
                if let n = d.removeValue(forKey: "name") as? String { pose = try HousePose(named: n, joints: joints(d)) }
                else { pose = try HousePose(joints: joints(d)) }
            }
            drop = pose.drop
            var style = HouseItemStyle()
            style.skip = Set((it["skip"] as? [Int]) ?? [])
            style.solid = (it["solid"] as? Bool) ?? false
            style.lean = num(it["lean"]) ?? 0
            style.tint = tint
            style.head = (it["head"] as? [String: Any]) ?? [:]
            style.drawnHeadWithoutHouseHead = true
            style.horns = it["_horns"] is HouseHornsOn                  // a reel's mark (HouseReel, D-0058); a scene file can't write one
            let t = time
            if let v = it["_vehicle"] as? HouseVehicleFrame {           // a reel's moving vehicle (HouseReel, M3)
                style.roll = v.roll; style.facesLeft = v.facesLeft
                style.riders = v.riders.map { rd in
                    var out = rd
                    let c = rd.colours
                    out.colours = HouseHead.Colours(skin: HouseWorld.env(c.skin, time: t, glowing: false, actor: true),
                                                    hair: HouseWorld.env(c.hair, time: t, glowing: false, actor: true),
                                                    accent: HouseWorld.env(c.accent, time: t, glowing: false, actor: true),
                                                    line: HouseWorld.env(c.line, time: t, glowing: false, actor: true),
                                                    edge: HouseWorld.env(c.skin, time: t, glowing: false, actor: true).darker(0.55),
                                                    grey: HouseWorld.env(c.grey, time: t, glowing: false, actor: true))
                    if let h = rd.horns {
                        out.horns = HouseHead.Colours(skin: h.skin, accent: HouseWorld.env(h.accent, time: t, glowing: false, actor: true),
                                                      line: HouseWorld.env(h.line, time: t, glowing: false, actor: true), edge: h.edge)
                    }
                    return out
                }
            }
            style.headColours = { p in
                HouseHead.Colours(skin: HouseWorld.env(p.skin, time: t, glowing: glow, actor: actor),
                                  hair: HouseWorld.env(.ink, time: t, glowing: false, actor: actor),
                                  accent: HouseWorld.env(p.accent, time: t, glowing: false, actor: actor),
                                  line: HouseWorld.env(.ink, time: t, glowing: false, actor: actor),
                                  edge: HouseWorld.env(p.skin, time: t, glowing: glow, actor: actor).darker(0.55),
                                  grey: HouseWorld.env(p.grey, time: t, glowing: false, actor: actor))
            }
            var hold: HouseHold? = nil, holdGlow = false
            if let h = it["holds"] as? [String: Any], let hu = h["use"] as? String {
                hold = HouseHold(try drawing(hu), hand: HouseSide(rawValue: (h["hand"] as? String) ?? "near") ?? .near)
                holdGlow = (h["glow"] as? Bool) ?? false
            }
            style.propTint = { c in
                if holdGlow && c != .ink { return (HouseWorld.fire, HouseWorld.fireEdge) }
                return (HouseWorld.env(c, time: t, glowing: holdGlow, actor: actor), nil)
            }
            marks = HouseRig.marks(r, pose: pose, variants: variants, holds: hold, flip: flip, style: style, place: Self.printed)
            let sp = HouseRig.span(r, variants: variants, skip: style.skip)
            left = sp.left
            // warm discs behind what glows, at night (stage_people.py's HALOS)
            func toScene(_ px: CGFloat, _ py: CGFloat) -> CGPoint {
                let fx = flip ? sp.left + sp.right - px : px
                return CGPoint(x: x + (fx - sp.left) * s, y: y + (py - r.ground + drop) * s)
            }
            if night {
                let shown = HouseRig.shown(r, variants: variants, skip: style.skip)
                let fire = shown.filter { fireSteps.contains($0.step) }.map(\.add)
                var lit = !fire.isEmpty ? fire : (glow ? shown.map(\.add).filter { a in
                    !(r.isPerson && r.houseHead != nil && HouseRecipeDraw.faceParts.contains(a.part)) } : [])
                if !lit.isEmpty && fire.isEmpty {         // a lamp on a tall post: only its top glows
                    let t0 = lit.map(\.y).min()!, t1 = lit.map { $0.y + $0.h }.max()!
                    let w0 = lit.map { $0.x + $0.w }.max()! - lit.map(\.x).min()!
                    if t1 - t0 > 1.8 * w0 { lit = lit.filter { $0.y + $0.h < t0 + 0.45 * (t1 - t0) } }
                }
                if !lit.isEmpty {
                    let a = toScene(lit.map(\.x).min()!, lit.map(\.y).min()!), b = toScene(lit.map { $0.x + $0.w }.max()!, lit.map { $0.y + $0.h }.max()!)
                    let rad = max(abs(b.x - a.x), abs(b.y - a.y)) * (fire.isEmpty ? 0.9 : 0.5)
                    discs.append(((a.x + b.x) / 2, (a.y + b.y) / 2, rad))
                }
                if let h = hold, holdGlow, let hp = HouseRig.handPoint(r, side: h.hand, pose: pose, variants: variants, skip: style.skip) {
                    let pa = HouseRecipeDraw.placements(h.recipe).map(\.add)
                    let ptop = pa.map(\.y).min() ?? h.recipe.ground, ph = h.recipe.ground - ptop
                    let c = toScene(hp.x, hp.y - 0.7 * ph)
                    discs.append((c.x, c.y, 0.55 * ph * s))
                }
            }
        }
        // a sign's words (FORMAT-2 §17, SG1): lettered over the drawing's own marks, mirrored boxes but never mirrored
        // words, turned with a lean; a sign with any problem is not drawn (the reel's --check reports it)
        if let sv = it["sign"], let boards = r.signBoards, r.kind != "animal" {
            let words = HouseSign.read(sv, boards: boards).words
            if words.contains(where: { $0 != nil }) {
                let skip = Set((it["skip"] as? [Int]) ?? [])
                let sp = HouseRig.span(r, variants: variants, skip: skip)
                var after = CGAffineTransform.identity
                if let ln = num(it["lean"]), ln != 0, ln.isFinite {
                    after = after.concatenating(HouseRig.turn(ln, about: CGPoint(x: (sp.left + sp.right) / 2, y: r.ground)))
                }
                if drop != 0 { after = after.concatenating(CGAffineTransform(translationX: 0, y: drop)) }
                let t = time
                marks += HouseSign.marks(words, boards: boards, body: r.bodyColour, flip: flip, span: sp, after: after) { c in
                    HouseWorld.env(c, time: t, glowing: glow, actor: false)
                }
            }
        }
        // place: the drawing's left edge at x, its ground line at y (compose prints these to one place)
        let place = CGAffineTransform(translationX: r1(x), y: r1(y)).scaledBy(x: Self.r4(s), y: Self.r4(s))
            .translatedBy(x: -r1(left), y: -r1(r.ground))
        let k = Self.r4(s)
        // a flier's tilt (HouseReel, M6): the whole drawing turned about its middle
        if let tl = num(it["_tilt"]), tl != 0 {
            let sp = HouseRig.span(r, variants: variants)
            let ys = HouseRig.shown(r, variants: variants).map(\.add)
            let midY = ((ys.map(\.y).min() ?? r.ground) + (ys.map { $0.y + $0.h }.max() ?? r.ground)) / 2
            var c = CGPoint(x: x + (sp.right - sp.left) / 2 * s, y: y + (midY - r.ground) * s)
            // a sled on a slope and its riders (HouseReel, SL1) turn together about where the runners touch the line
            if let pv = it["_pivot"] as? [Double], pv.count == 2 { c = CGPoint(x: pv[0], y: pv[1]) }
            let turn = CGAffineTransform(translationX: c.x, y: c.y).rotated(by: tl * .pi / 180).translatedBy(x: -c.x, y: -c.y)
            let place = place.concatenating(turn)
            marks = marks.map { m in
                var t = place
                let p = m.path.copy(using: &t) ?? m.path
                var cl: CGPath? = nil
                if let mc = m.clip { var t2 = place; cl = mc.copy(using: &t2) }
                let paint: HouseMark.Paint
                if case .stroke(let col, let w) = m.paint { paint = .stroke(col, width: w * k) } else { paint = m.paint }
                return HouseMark(path: p, paint: paint, part: m.part, source: m.source, clip: cl)
            }
            discs = discs.map { d in let q = CGPoint(x: d.0, y: d.1).applying(turn); return (q.x, q.y, d.2) }
            return (atSurface(it, marks), discs)
        }
        marks = marks.map { m in
            var t = place
            let p = m.path.copy(using: &t) ?? m.path
            var c: CGPath? = nil
            if let cl = m.clip { var t2 = place; c = cl.copy(using: &t2) }
            let paint: HouseMark.Paint
            if case .stroke(let col, let w) = m.paint { paint = .stroke(col, width: w * k) } else { paint = m.paint }
            return HouseMark(path: p, paint: paint, part: m.part, source: m.source, clip: c)
        }
        return (atSurface(it, marks), discs)
    }

    /// An item in the water (HouseReel, SW1): its marks cut at the surface, and a wave line across it as the band's own
    /// waves are drawn, with a splash ring while one is showing. An item with no `_surface` (a scene file can't write
    /// one) is as it was.
    func atSurface(_ it: [String: Any], _ marks: [HouseMark]) -> [HouseMark] {
        guard let s = num(it["_surface"]) else { return marks }
        let wave = HouseWorld.mix(HouseWorld.pick(HouseWorld.water, time), HouseRGB(hex: "#ffffff")!, HouseWater.waveMix)
        var out = HouseWater.surfaced(marks, surface: s, wave: wave)
        if let sp = it["_splash"] as? [Double], sp.count == 2 {
            out += HouseWater.splashMarks(x: CGFloat(sp[0]), progress: sp[1], surface: s, wave: wave)
        }
        return out
    }

    static func r4(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.4f", Double(v)))!) }
    static func r2(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.2f", Double(v)))!) }

    /// A placed piece's transform as stage_draw.py prints it.
    static func printed(_ a: HousePlacement) -> CGAffineTransform {
        let cx = r2(a.w / 2), cy = r2(a.h / 2)
        return CGAffineTransform(translationX: r2(a.x) + cx, y: r2(a.y) + cy)
            .rotated(by: CGFloat(Double(String(format: "%.1f", Double(a.rotate)))!) * .pi / 180)
            .translatedBy(x: -cx, y: -cy).scaledBy(x: r4(a.w / 100), y: r4(a.h / 100))
    }

    /// compose.py's `surface_y`: the top of a placed item's `body` outline at scene x.
    func surfaceY(_ t: Int, x: CGFloat, items: [[String: Any]], recipe: (Int) throws -> HouseRecipe) throws -> CGFloat? {
        let it = items[t], r = try recipe(t)
        let v: Set<String> = (it["variant"] as? String).map { [$0] } ?? []
        let all = HouseRecipeDraw.placements(r, variants: v).map(\.add)
        let left = all.map(\.x).min() ?? 0, right = all.map { $0.x + $0.w }.max() ?? 0
        let s = num(it["scale"]) ?? 1, flip = (it["flip"] as? Bool) ?? false
        let ix = num(it["x"])!, iy = num(it["y"])!
        var ys: [CGFloat] = []
        for a in all where a.part == "body" {
            guard let p = r.pieces[a.piece] else { continue }
            let c = CGPoint(x: a.x + a.w / 2, y: a.y + a.h / 2), own = HouseRig.turn(a.rotate, about: c)
            let pts = HouseAnimalRig.pathPoints(p.pathData).map { q -> CGPoint in
                var pt = CGPoint(x: a.x + q.x * a.w / 100, y: a.y + q.y * a.h / 100).applying(own)
                if flip { pt.x = left + right - pt.x }
                return CGPoint(x: ix + (pt.x - left) * s, y: iy + (pt.y - r.ground) * s)
            }
            for (p1, p2) in zip(pts, pts.dropFirst()) where min(p1.x, p2.x) <= x && x <= max(p1.x, p2.x) && p1.x != p2.x {
                ys.append(p1.y + (p2.y - p1.y) * (x - p1.x) / (p2.x - p1.x))
            }
        }
        return ys.min()
    }
}

// MARK: the world's marks

struct World {
    let X0: Int, X1: Int, Y0: CGFloat, time: String
    var W: CGFloat { CGFloat(X1 - X0) }
    var x0: CGFloat { CGFloat(X0) }; var x1: CGFloat { CGFloat(X1) }

    func rect(_ r: CGRect, _ c: HouseRGB) -> HouseMark {
        HouseMark(path: CGPath(rect: r, transform: nil), paint: .pen(fill: c, stroke: nil, pixels: 0, round: false), part: "world", source: nil)
    }
    /// A line or path stroked in world units (it scales with the camera), butt caps and mitred joins as SVG's defaults.
    func line(_ p: CGPath, _ c: HouseRGB, _ w: CGFloat) -> HouseMark {
        HouseMark(path: p, paint: .worldStroke(c, width: w), part: "world", source: nil)
    }
    func line(_ a: CGPoint, _ b: CGPoint, _ c: HouseRGB, _ w: CGFloat) -> HouseMark {
        let p = CGMutablePath(); p.move(to: a); p.addLine(to: b); return line(p, c, w)
    }
    func circle(_ x: CGFloat, _ y: CGFloat, _ r: CGFloat, _ c: HouseRGB) -> HouseMark {
        HouseMark(path: CGPath(ellipseIn: CGRect(x: x - r, y: y - r, width: 2 * r, height: 2 * r), transform: nil),
                  paint: .pen(fill: c, stroke: nil, pixels: 0, round: false), part: "world", source: nil)
    }
    func disc(_ h: (CGFloat, CGFloat, CGFloat), _ c: HouseRGB) -> HouseMark {
        // compose prints a disc to one place
        func r1(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.1f", Double(v)))!) }
        return circle(r1(h.0), r1(h.1), r1(h.2), c)
    }
}

extension HouseScene {
    func background(_ w: World) -> [HouseMark] {
        let t = time
        if frame == "room" { return roomBackground(w) }
        let Y1 = HouseWorld.worldBottom, H = HouseWorld.horizon
        var out: [HouseMark] = [w.rect(CGRect(x: w.x0, y: w.Y0, width: w.W, height: Y1 - w.Y0), HouseWorld.pick(HouseWorld.sky, t))]
        let snow = (env["snow"] as? Bool) ?? false
        func sun() {
            if t == "day" || t == "sunset" { out.append(w.circle(1560, w.Y0 + 120, 45, HouseRGB(hex: t == "sunset" ? "#f3b15a" : "#f4cf63")!)) }
        }
        func pebbles(_ r0: CGFloat, _ r1: CGFloat, _ road: HouseRGB) {
            let peb = HouseWorld.mix(road, HouseRGB(hex: "#7a5a3a")!, 0.4)
            let m = max(1, r1 - r0 - 24)
            for i in prange(w.X0, w.X1, 55) {
                let a = CGFloat(i * 47)
                out.append(w.circle(CGFloat(i + pmod(i * 29, 40)), r0 + 12 + (a - m * (a / m).rounded(.down)), 2.5, peb))
            }
        }
        if frame == "street" {
            let rd = env["road"] as? [String: Any]
            let r0 = num(rd?["y0"]) ?? 1700, r1 = num(rd?["y1"]) ?? 1880
            var walk = HouseWorld.env(HouseRGB(hex: "#e4e4ea")!, time: t, glowing: false, actor: false)
            var road = HouseWorld.pick(HouseWorld.road, t)
            if t == "day" { walk = HouseRGB(hex: "#d8cfbe")! }       // the day sidewalk, pale warm stone (HouseStyle D-0137)
            if snow {
                walk = HouseWorld.env(HouseWorld.snowGround, time: t, glowing: false, actor: false)
                road = HouseWorld.env(HouseWorld.snowRoad, time: t, glowing: false, actor: false)
            }
            if t == "dawn", let b = HouseWorld.band["dawn"] {          // first light, low behind the buildings (D-0131)
                out.append(w.rect(CGRect(x: w.x0, y: H - 260, width: w.W, height: 260), b))
            }
            out.append(w.rect(CGRect(x: w.x0, y: 1450, width: w.W, height: 240), walk))
            out.append(w.rect(CGRect(x: w.x0, y: 1690, width: w.W, height: Y1 - 1690), road))
            for x in prange(w.X0, w.X1, 120) {
                out.append(w.line(CGPoint(x: x, y: 1450), CGPoint(x: x - 40, y: 1690), HouseWorld.mix(walk, HouseRGB(hex: "#7a7a88")!, 0.3), 1.5))
            }
            pebbles(r0, r1, road)
            out.append(w.line(CGPoint(x: w.x0, y: 1690), CGPoint(x: w.x1, y: 1690), HouseWorld.mix(walk, HouseRGB(hex: "#333333")!, 0.5), 3))
            sun()
            return out
        }
        if let b = HouseWorld.band[t] { out.append(w.rect(CGRect(x: w.x0, y: H - 160, width: w.W, height: 160), b)) }
        let ground = snow ? HouseWorld.env(HouseWorld.snowGround, time: t, glowing: false, actor: false) : HouseWorld.pick(HouseWorld.ground, t)
        out.append(w.rect(CGRect(x: w.x0, y: H, width: w.W, height: Y1 - H), ground))
        let tuft = HouseWorld.mix(ground, HouseRGB(hex: snow ? "#6f7c94" : "#2d4a24")!, 0.35)
        for i in prange(w.X0, w.X1, 70) {
            let x = CGFloat(i + pmod(i * 37, 50)), y = H + 40 + CGFloat(pmod(i * 53, Int(Y1 - H - 60)))
            let p = CGMutablePath()
            p.move(to: CGPoint(x: x, y: y)); p.addLine(to: CGPoint(x: x + 5, y: y - 10))
            p.move(to: CGPoint(x: x + 5, y: y)); p.addLine(to: CGPoint(x: x + 5, y: y - 12))
            p.move(to: CGPoint(x: x + 10, y: y)); p.addLine(to: CGPoint(x: x + 5, y: y - 10))
            out.append(w.line(p, tuft, 2))
        }
        if t == "night" {
            out.append(w.circle(1560, w.Y0 + 110, 40, HouseRGB(hex: "#f2e6b0")!))
            out.append(w.circle(1585, w.Y0 + 100, 36, HouseWorld.pick(HouseWorld.sky, t)))
        } else { sun() }
        if let wa = env["water"] as? [Any], wa.count == 2, let w0 = num(wa[0]), let w1 = num(wa[1]) {
            let water = HouseWorld.pick(HouseWorld.water, t)
            out.append(w.rect(CGRect(x: w.x0, y: w0, width: w.W, height: w1 - w0), water))
            let wave = HouseWorld.mix(water, HouseRGB(hex: "#ffffff")!, 0.45)
            for (r_, yy) in prange(Int(w0) + 12, Int(w1), 22).enumerated() {
                for xx in prange(w.X0 + 60 * (r_ % 2), w.X1, 160) {
                    let p = CGMutablePath(); p.move(to: CGPoint(x: xx, y: yy))
                    p.addQuadCurve(to: CGPoint(x: xx + 24, y: yy), control: CGPoint(x: xx + 12, y: yy - 8))
                    out.append(w.line(p, wave, 2.5))
                }
            }
        }
        if let rd = env["road"] as? [String: Any], let r0 = num(rd["y0"]), let r1 = num(rd["y1"]) {
            let road = HouseWorld.pick(HouseWorld.road, t)
            out.append(w.rect(CGRect(x: w.x0, y: r0, width: w.W, height: r1 - r0), road))
            pebbles(r0, r1, road)
        }
        if let k = num(env["kerb"]) {
            out.append(w.line(CGPoint(x: w.x0, y: k), CGPoint(x: w.x1, y: k), HouseRGB(hex: t == "night" ? "#c9c3a8" : "#5a5a52")!, 3))
        }
        return out
    }

    /// stage_env.py's `room_background`, full pattern (treatment C, the house style, D-0051).
    func roomBackground(_ w: World) -> [HouseMark] {
        let t = time, Y1 = HouseWorld.worldBottom, WL = HouseWorld.wallLine
        let wallName = (room["wall"] as? String) ?? "plaster", floorName = (room["floor"] as? String) ?? "boards"
        func dim(_ c: HouseRGB) -> HouseRGB { HouseWorld.env(c, time: t, glowing: false, actor: false) }
        let wall = dim(HouseWorld.walls[wallName] ?? HouseWorld.walls["plaster"]!), floor = dim(HouseWorld.floors[floorName] ?? HouseWorld.floors["boards"]!)
        let markW = HouseWorld.mix(wall, HouseRGB(hex: "#3a2e28")!, 0.3), markF = HouseWorld.mix(floor, HouseRGB(hex: "#3a2e28")!, 0.3)
        var out = [w.rect(CGRect(x: w.x0, y: w.Y0 - 40, width: w.W, height: WL - w.Y0 + 40), wall),
                   w.rect(CGRect(x: w.x0, y: WL, width: w.W, height: Y1 - WL), floor)]
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: x, y: y) }
        switch wallName {
        case "plaster":
            out.append(w.rect(CGRect(x: w.x0, y: WL - 70, width: w.W, height: 70), HouseWorld.mix(wall, HouseRGB(hex: "#8a6a4a")!, 0.18)))
            out.append(w.line(pt(w.x0, WL - 70), pt(w.x1, WL - 70), markW, 3))
            for x in prange(w.X0, w.X1, 90) {
                out.append(w.line(CGPath(rect: CGRect(x: CGFloat(x) + 12, y: WL - 58, width: 66, height: 46), transform: nil), markW, 1.5))
            }
        case "stone":
            var k = 0
            var y = Int(WL)
            while CGFloat(y) > CGFloat(Int(w.Y0) - 60) {
                out.append(w.line(pt(w.x0, CGFloat(y - 46)), pt(w.x1, CGFloat(y - 46)), markW, 2))
                for x in prange(w.X0 + (k % 2 == 1 ? 45 : 0), w.X1, 90) {
                    out.append(w.line(pt(CGFloat(x), CGFloat(y - 46)), pt(CGFloat(x), CGFloat(y)), markW, 2))
                }
                y -= 46; k += 1
            }
        case "framing":
            let posts = Array(prange(w.X0 + 40, w.X1, 260))
            for x in posts { out.append(w.rect(CGRect(x: CGFloat(x), y: w.Y0 - 40, width: 18, height: WL - w.Y0 + 40), dim(HouseWorld.post))) }
            out.append(w.rect(CGRect(x: w.x0, y: WL - 150, width: w.W, height: 14), dim(HouseWorld.post)))
            let phase = Int(num(room["brace_phase"]) ?? 0)
            for (i, x) in posts.dropLast().enumerated() where i % 2 == phase {
                out.append(w.line(pt(CGFloat(x + 18), WL), pt(CGFloat(posts[i + 1]), WL - 136), dim(HouseWorld.post), 10))
            }
        case "paper":
            let stripe = HouseWorld.mix(wall, HouseRGB(hex: "#8a6a4a")!, 0.14)
            for x in prange(w.X0, w.X1, 40) { out.append(w.rect(CGRect(x: CGFloat(x), y: w.Y0 - 40, width: 14, height: WL - w.Y0 + 40), stripe)) }
            out.append(w.line(pt(w.x0, WL - 300), pt(w.x1, WL - 300), markW, 4))
            out.append(w.rect(CGRect(x: w.x0, y: WL - 16, width: w.W, height: 16), dim(HouseWorld.post)))
        case "rock":
            for i in prange(w.X0, w.X1, 70) {
                let m = max(1, WL - w.Y0 - 80), a = CGFloat(i * 53)
                let y = w.Y0 + 40 + (a - m * (a / m).rounded(.down))            // Python's float modulo
                let p = CGMutablePath(); p.move(to: pt(CGFloat(i), y)); p.addLine(to: pt(CGFloat(i) + 40, y - 10)); p.addLine(to: pt(CGFloat(i) + 70, y + 4))
                out.append(w.line(p, HouseWorld.mix(wall, HouseRGB(hex: "#000000")!, 0.35), 3))
            }
        case "metal":       // riveted panels (HouseStyle D-0106): upright seams, one rail, rivets on the rail
            for x in prange(w.X0, w.X1, 120) {
                out.append(w.line(pt(CGFloat(x), w.Y0 - 40), pt(CGFloat(x), WL), markW, 2.5))
            }
            out.append(w.rect(CGRect(x: w.x0, y: WL - 190, width: w.W, height: 12), HouseWorld.mix(wall, HouseRGB(hex: "#3a2e28")!, 0.18)))
            for x in prange(w.X0 + 20, w.X1, 40) { out.append(w.circle(CGFloat(x), WL - 184, 2.5, markW)) }
        default: break
        }
        let gaps = [18, 24, 32, 42, 54, 68]
        if floorName == "boards" || floorName == "flags" {
            var y = Int(WL)
            for (k, g) in gaps.enumerated() {
                y += g
                if CGFloat(y) > Y1 { break }
                out.append(w.line(pt(w.x0, CGFloat(y)), pt(w.x1, CGFloat(y)), markF, CGFloat(Double(String(format: "%.1f", 1.5 + Double(k) * 0.3))!)))
                let y0 = y - g, step = 140 + 30 * k
                for x in prange(w.X0 + (k % 2 == 1 ? step / 2 : 0), w.X1, step) {
                    let x2 = (Double(x) + Double(x - 900) * 0.04).rounded(.toNearestOrEven)
                    out.append(w.line(pt(CGFloat(x), CGFloat(y0)), pt(CGFloat(x2), CGFloat(y)), markF, 1.5))
                }
            }
        }
        if floorName == "plate" {   // deck plates (HouseStyle D-0106): every row, joints out of step row to row
            var y = Int(WL)
            for (k, g) in gaps.enumerated() {
                y += g
                if CGFloat(y) > Y1 { break }
                out.append(w.line(pt(w.x0, CGFloat(y)), pt(w.x1, CGFloat(y)), markF, CGFloat(Double(String(format: "%.1f", 1.5 + Double(k) * 0.3))!)))
                let step = 220 + 40 * k
                for x in prange(w.X0 + (k % 2 == 1 ? step / 2 : 0), w.X1, step) {
                    let x2 = (Double(x) + Double(x - 900) * 0.04).rounded(.toNearestOrEven)
                    out.append(w.line(pt(CGFloat(x), CGFloat(y - g)), pt(CGFloat(x2), CGFloat(y)), markF, 1.5))
                }
            }
        }
        if floorName == "carpet" {
            out.append(w.line(pt(w.x0, WL + 12), pt(w.x1, WL + 12), markF, 3))
            var y = Int(WL) + 12
            for (k, g) in gaps.enumerated() {
                y += g
                if CGFloat(y) > Y1 { break }
                let step = 60 + 12 * k, r_ = CGFloat(3 + k)
                for x in prange(w.X0 + (k % 2 == 1 ? step / 2 : 0), w.X1, step) {
                    let p = CGMutablePath(), X = CGFloat(x), Y = CGFloat(y)
                    p.addLines(between: [pt(X, Y - r_), pt(X + r_, Y), pt(X, Y + r_), pt(X - r_, Y)]); p.closeSubpath()
                    out.append(HouseMark(path: p, paint: .pen(fill: markF, stroke: nil, pixels: 0, round: false), part: "world", source: nil))
                }
            }
        }
        if floorName == "earth" {
            for i in prange(w.X0, w.X1, 28) {
                out.append(w.circle(CGFloat(i + pmod(i * 29, 40)), WL + 12 + CGFloat(pmod(i * 47, max(1, Int(Y1 - WL - 24)))), 2.5, markF))
            }
        }
        // openings in the back wall, the outside seen through them in treatment B
        let view = (room["view"] as? [String: Any]) ?? [:], vt = (view["time"] as? String) ?? "day"
        for o in (room["openings"] as? [[String: Any]]) ?? [] {
            guard let cx = num(o["cx"]), let ow = num(o["w"]), let sp = num(o["spring"]) else { continue }
            let hw = ow / 2, ry = num(o["ry"]) ?? hw
            let sill = num(o["sill"]) ?? WL       // a window: the opening stops at its sill above the floor (D-0108)
            func f1(_ v: CGFloat) -> String { String(format: "%.1f", Double(v)) }
            let d = "M\(f1(cx - hw)) \(sill) L\(f1(cx - hw)) \(f1(sp)) A\(f1(hw)) \(f1(ry)) 0 0 1 \(f1(cx + hw)) \(f1(sp)) L\(f1(cx + hw)) \(sill) Z"
            guard let shape = try? SVGPath.parse(d) else { continue }
            let box = { (y: CGFloat, h: CGFloat, c: HouseRGB) -> HouseMark in
                var m = w.rect(CGRect(x: self.r1(cx - hw - 5), y: self.r1(y), width: self.r1(2 * hw + 10), height: self.r1(h)), c)
                m.clip = shape; return m
            }
            out.append(box(sp - ry - 5, WL - sp + ry + 10, HouseWorld.pick(HouseWorld.sky, vt)))
            if let b = HouseWorld.band[vt] { out.append(box(WL - 150, 40, b)) }
            if (view["water"] as? Bool) ?? false { out.append(box(WL - 110, 45, HouseWorld.pick(HouseWorld.water, vt))) }
            out.append(box(WL - 65, 70, HouseWorld.pick(HouseWorld.ground, vt)))
            out.append(w.line(shape, markW, 2))
        }
        out.append(w.line(pt(w.x0, WL), pt(w.x1, WL), HouseWorld.mix(wall, HouseRGB(hex: "#2a2420")!, 0.5), 3))
        return out
    }

    // MARK: weather

    func rainMarks(_ vb: CGRect) -> [HouseMark] {
        guard let r = rain else { return [] }
        var rnd = PyRandom(seed: crc32(Array(id.utf8)))
        let ang = num(r["angle"]) ?? 20, dens = num(r["density"]) ?? 1
        let colour = HouseWorld.env((r["colour"] as? String).flatMap(HouseRGB.init(hex:)) ?? HouseWorld.rainColour, time: time, glowing: false, actor: false)
        let sx = 70 / sqrt(dens), sy = 150 / sqrt(dens)
        var out: [HouseMark] = []
        var row = 0
        var y = vb.minY + 30 - sy
        func r1(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.1f", Double(v)))!) }
        while y < vb.minY + vb.height {
            var x = vb.minX - 120 + CGFloat(row % 2) * sx / 2
            while x < vb.minX + vb.width + 120 {
                let L = CGFloat(rnd.uniform(70, 120)), bw: CGFloat = 6
                let cx = x + CGFloat(rnd.uniform(-0.3, 0.3)) * sx, cy = y + CGFloat(rnd.uniform(-0.3, 0.3)) * sy
                let t = HouseRig.turn(r1(ang), about: CGPoint(x: r1(cx), y: r1(cy)))
                let p = CGPath(rect: CGRect(x: r1(cx - bw / 2), y: r1(cy - L / 2), width: bw, height: r1(L)), transform: [t])
                out.append(HouseMark(path: p, paint: .worldPen(fill: colour, stroke: .ink, width: 1.2), part: "rain", source: nil))
                x += sx
            }
            y += sy; row += 1
        }
        return out
    }

    func snowMarks(_ vb: CGRect) -> [HouseMark] {
        guard let f = snowfall else { return [] }
        var rnd = PyRandom(seed: crc32(Array(("snow-" + id).utf8)))
        let dens = num(f["density"]) ?? 1
        let fill = HouseWorld.env(HouseRGB(hex: "#ffffff")!, time: time, glowing: true, actor: false)
        let edge = HouseWorld.env(HouseRGB(hex: "#8a94a8")!, time: time, glowing: false, actor: false)
        let sx = 55 / sqrt(dens), sy = 60 / sqrt(dens)
        var out: [HouseMark] = []
        var row = 0, y = vb.minY + 30
        func r1(_ v: CGFloat) -> CGFloat { CGFloat(Double(String(format: "%.1f", Double(v)))!) }
        while y < vb.minY + vb.height {
            var x = vb.minX - 30 + CGFloat(row % 2) * sx / 2
            while x < vb.minX + vb.width + 30 {
                let r = CGFloat([3.0, 3.0, 4.5][rnd.below(3)])
                let cx = r1(x + CGFloat(rnd.uniform(-0.35, 0.35)) * sx), cy = r1(y + CGFloat(rnd.uniform(-0.35, 0.35)) * sy)
                out.append(HouseMark(path: CGPath(ellipseIn: CGRect(x: cx - r, y: cy - r, width: 2 * r, height: 2 * r), transform: nil),
                                     paint: .worldPen(fill: fill, stroke: edge, width: 1), part: "snow", source: nil))
                x += sx
            }
            y += sy; row += 1
        }
        return out
    }
}

// MARK: Python's random, for the rain and snow's jitter (Mersenne Twister, as random.Random(int) seeds it)

struct PyRandom {
    var mt = [UInt32](repeating: 0, count: 624), i = 625

    init(seed: UInt32) {
        // init_genrand(19650218), then init_by_array([seed])
        mt[0] = 19650218
        for k in 1..<624 { mt[k] = 1812433253 &* (mt[k - 1] ^ (mt[k - 1] >> 30)) &+ UInt32(k) }
        i = 624
        var a = 1, j = 0
        let key = [seed]
        for _ in 0..<624 {
            mt[a] = (mt[a] ^ ((mt[a - 1] ^ (mt[a - 1] >> 30)) &* 1664525)) &+ key[j] &+ UInt32(j)
            a += 1; j += 1
            if a >= 624 { mt[0] = mt[623]; a = 1 }
            if j >= key.count { j = 0 }
        }
        for _ in 0..<623 {
            mt[a] = (mt[a] ^ ((mt[a - 1] ^ (mt[a - 1] >> 30)) &* 1566083941)) &- UInt32(a)
            a += 1
            if a >= 624 { mt[0] = mt[623]; a = 1 }
        }
        mt[0] = 0x8000_0000
    }

    mutating func next() -> UInt32 {
        if i >= 624 {
            for k in 0..<624 {
                let y = (mt[k] & 0x8000_0000) | (mt[(k + 1) % 624] & 0x7fff_ffff)
                mt[k] = mt[(k + 397) % 624] ^ (y >> 1) ^ (y & 1 == 1 ? 0x9908_b0df : 0)
            }
            i = 0
        }
        var y = mt[i]; i += 1
        y ^= y >> 11; y ^= (y << 7) & 0x9d2c_5680; y ^= (y << 15) & 0xefc6_0000; y ^= y >> 18
        return y
    }
    mutating func random() -> Double {
        let a = Double(next() >> 5), b = Double(next() >> 6)
        return (a * 67108864 + b) / 9007199254740992
    }
    mutating func uniform(_ a: Double, _ b: Double) -> Double { a + (b - a) * random() }
    /// `_randbelow(n)` for a small n: getrandbits(n.bit_length()) until it falls below n.
    mutating func below(_ n: Int) -> Int {
        let k = Int.bitWidth - n.leadingZeroBitCount
        while true { let r = Int(next() >> UInt32(32 - k)); if r < n { return r } }
    }
}

func crc32(_ bytes: [UInt8]) -> UInt32 {
    var c: UInt32 = 0xffff_ffff
    for b in bytes {
        c ^= UInt32(b)
        for _ in 0..<8 { c = c & 1 == 1 ? (c >> 1) ^ 0xedb8_8320 : c >> 1 }
    }
    return ~c
}
