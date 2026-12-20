import CoreGraphics
import Foundation

// A house reel (A6): a `staging/2` reel whose places have a `frame`. It plays HouseStyle's world, drawn by
// HouseScene, with pieces that stand still and actors that walk and stand. The reel names its drawings as catalogue
// paths (`turk-street/cast/tai`); every drawing, pose and number is read and checked once, when the reel opens, so a
// frame is only the work of drawing. A bad item is left out and reported (`problems`); a reel with no scene that can
// be drawn does not open. Nothing from a reel can trap: numbers are bounded as HouseScene bounds them, paths are three
// plain names, and the internal `_pose` key that carries a computed pose to HouseScene is refused in a reel.

public final class HouseReel {
    public static let format = "staging/2"

    /// Catalogue folders (each holding `recipes/`) searched in order when a reel names none of its own. The host sets it.
    public static var catalogues: [URL] = []

    public static let frames = ["open", "street", "room"]
    public static let times = ["day", "sunset", "night", "storm", "dim", "lit"]
    static let topKeys = ["format", "title", "credit", "needs", "catalogue", "places", "scenes"]
    static let placeKeys = ["frame", "time", "env", "room", "rain", "snowfall"]
    static let sceneKeys = ["id", "title", "place", "time", "camera", "pieces", "actors", "start", "actions"]
    public static let pieceKeys = ["id", "use", "x", "y", "scale", "flip", "variant", "glow", "layer", "on", "sink", "skip", "solid", "lean", "head", "far"]
    public static let actorKeys = ["use", "scale", "variant", "head", "glow", "layer", "holds", "far"]
    public static let holdKeys = ["use", "hand", "glow"]
    public static let startKeys = ["on", "x"]
    public static let actionKeys = ["actor", "verb", "to", "seconds", "pose", "facing"]
    public static let cameraKeys = ["x", "y", "w", "fit", "pad"]
    public static let maxScenes = 500, maxItems = 500, maxActions = 5000, maxBytes = 5_000_000
    /// Pieces and actors over the whole reel; a reel with more is refused.
    public static let maxReelItems = 20_000, maxProblems = 200
    public static let defaultSeconds = 3.0

    /// Whether a reel's top level is a house reel: `staging/2`, and at least one place with a `frame`.
    public static func isHouseReel(_ top: [String: Any]) -> Bool {
        guard top["format"] as? String == format, let places = top["places"] as? [String: Any] else { return false }
        return places.values.contains { ($0 as? [String: Any])?["frame"] != nil }
    }

    /// Whether the file is a house reel, read only if it is a plain file within the size limit (never a FIFO or a device).
    public static func peekIsHouseReel(_ path: String) -> Bool {
        guard let p = plainFile(URL(fileURLWithPath: path)), p.size <= maxBytes,
              let data = FileManager.default.contents(atPath: p.url.path),
              let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { return false }
        return isHouseReel(top)
    }

    /// Whether a verb walks: what it resolves to (by StagePlay.resolveVerb) is walk, enter or run.
    static func walks(_ verb: String) -> Bool { ["walk", "enter", "run"].contains(StagePlay.resolveVerb(verb).0) }

    // MARK: what a reel holds

    enum ActorPose { case person(HousePose), animal(HouseAnimalPose) }

    /// One action of one actor, placed on the scene's clock.
    struct Seg {
        var t0: Double, t1: Double
        var from: CGPoint, to: CGPoint
        var walk: Bool
        var dist0: CGFloat      // drawing units walked before this action (world distance over scale)
        var length: CGFloat     // this action's world distance
        var flip: Bool
        var pose: ActorPose?
    }

    struct Actor {
        var name: String
        var recipe: HouseRecipe
        var variants: Set<String>
        var scale: CGFloat
        var index: Int          // where its item sits in the scene's item list
        var start: CGPoint
        var segs: [Seg]
    }

    struct Plan {
        var id: String, title: String
        var duration: Double
        var template: HouseScene
        var base: [[String: Any]]
        var actors: [Actor]
        var hasCamera: Bool
    }

    public let title: String
    public let credit: String
    /// The kept scenes' ids and titles, in file order.
    public let sceneIDs: [String]
    public let sceneTitles: [String]
    /// What was wrong with the reel: each problem left an item, a field or a scene out.
    public let problems: [String]
    /// Words the reel wrote that were read as another (a verb by meaning or typo).
    public let fallbacks: [String]
    /// The distinct licences of every drawing the reel uses, in first-use order.
    public let licences: [String]
    let plans: [Plan]
    let recipes: [String: HouseRecipe]

    public var sceneCount: Int { plans.count }

    // MARK: loading

    public init(path: String) throws {
        let url = URL(fileURLWithPath: path)
        guard let plain = plainFile(url) else { throw StageError("the file is not a plain file that can be read") }
        guard plain.size <= Self.maxBytes else { throw StageError("the file is too big to be a reel") }
        guard let data = FileManager.default.contents(atPath: plain.url.path) else { throw StageError("the file could not be read") }
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw StageError("not a JSON object") }
        var L = Loader(reelDir: url.deletingLastPathComponent())
        let built = L.load(top)
        guard !L.tooManyItems else { throw StageError("the reel has more than \(Self.maxReelItems) pieces and actors") }
        guard !built.plans.isEmpty else {
            throw StageError(L.problems.first.map { "the reel has no scene that can be drawn: \($0)" } ?? "the reel has no scene that can be drawn")
        }
        title = top["title"] as? String ?? ""
        credit = top["credit"] as? String ?? ""
        plans = built.plans
        sceneIDs = built.plans.map(\.id)
        sceneTitles = built.plans.map(\.title)
        problems = L.reported
        fallbacks = L.fallbacks
        recipes = L.recipes
        licences = built.licences
    }

    /// The reel checked: its problems and fallbacks, and a draw of every scene's middle.
    public static func check(_ path: String) -> StageReference.Check {
        var scenes = 0
        if let d = FileManager.default.contents(atPath: path), let top = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            scenes = (top["scenes"] as? [Any])?.count ?? 0
        }
        do {
            let r = try HouseReel(path: path)
            var problems = r.problems
            for i in 0..<r.sceneCount where r.image(scene: i, t: r.duration(scene: i) / 2) == nil {
                problems.append("scene \(r.sceneIDs[i]) could not be drawn")
            }
            return StageReference.Check(problems: problems, fallbacks: r.fallbacks, scenes: scenes)
        } catch {
            return StageReference.Check(problems: ["the app will not open the file: \((error as? StageError)?.message ?? "\(error)")"],
                                        fallbacks: [], scenes: scenes)
        }
    }

    // MARK: playing

    /// Seconds scene i takes: its busiest actor's actions added together, and at least 1.
    public func duration(scene i: Int) -> Double { plans.indices.contains(i) ? plans[i].duration : 0 }

    /// Scene i at time t as HouseScene composes it (HouseStyle's own size; `draw(in:)` paints it).
    public func houseFrame(scene i: Int, t: Double) throws -> HouseFrame {
        guard plans.indices.contains(i) else { throw HouseRecipeError.bad("scene") }
        return try Self.render(plans[i], t: t, recipes: recipes)
    }

    static func render(_ p: Plan, t t0: Double, recipes: [String: HouseRecipe], layoutOnly: Bool = false) throws -> HouseFrame {
        // later: the world's background and the pieces don't change from frame to frame; their marks could be kept per scene
        let t = t0.isFinite ? max(0, t0) : 0
        var items = p.base
        for a in p.actors {
            let s = state(a, t)
            items[a.index]["x"] = Double(s.pos.x)
            items[a.index]["y"] = Double(s.pos.y)
            items[a.index]["flip"] = s.flip
            switch s.pose {
            case .person(let q)?: items[a.index]["_pose"] = q
            case .animal(let q)?: items[a.index]["_pose"] = q
            case nil: break
            }
        }
        var scene = p.template
        scene.items = items
        return try scene.render({ key in
            guard let r = recipes[key] else { throw HouseRecipeError.bad("drawing \(key)") }
            return r
        }, layoutOnly: layoutOnly)
    }

    /// An actor's place, facing and pose at scene time t.
    static func state(_ a: Actor, _ t: Double) -> (pos: CGPoint, flip: Bool, pose: ActorPose?) {
        guard let k = a.segs.lastIndex(where: { $0.t0 <= t }) else { return (a.start, false, nil) }
        let s = a.segs[k]
        guard t < s.t1 else { return (s.to, s.flip, s.walk ? nil : s.pose) }
        guard s.walk else { return (s.from, s.flip, s.pose) }
        let u = CGFloat((t - s.t0) / (s.t1 - s.t0))
        let pos = CGPoint(x: s.from.x + (s.to.x - s.from.x) * u, y: s.from.y + (s.to.y - s.from.y) * u)
        let dist = s.dist0 + u * s.length / a.scale
        if a.recipe.kind == "animal" { return (pos, s.flip, .animal(HouseAnimalRig.walk(a.recipe, distance: dist, variants: a.variants))) }
        return (pos, s.flip, .person(HouseRig.walk(a.recipe, distance: dist, variants: a.variants)))
    }

    /// Scene i at time t as a picture for the player: `width` wide at the frame's own aspect, so it shows exactly the
    /// view HouseStyle composes (at most about 8 million pixels). Nil if the scene cannot be drawn at that time.
    public func image(scene i: Int, t: Double, width: CGFloat = 1280) -> CGImage? {
        guard plans.indices.contains(i), width >= 1, width <= 8192, let f = try? houseFrame(scene: i, t: t) else { return nil }
        var W = width.rounded(), H = (width * f.size.height / f.size.width).rounded()
        let cap: CGFloat = 8_000_000
        if W * H > cap { let k = (cap / (W * H)).squareRoot(); W = (W * k).rounded(.down); H = (H * k).rounded(.down) }
        guard W >= 1, H >= 1 else { return nil }
        let vb = f.viewBox
        let hsK = min(f.size.width / vb.width, f.size.height / vb.height), ourK = min(W / vb.width, H / vb.height)
        guard hsK > 0, ourK > 0, let ctx = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                                                     space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                                     bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        ctx.setFillColor(HouseRGB(hex: "#f4efe1")!.cgColor)
        ctx.fill(CGRect(x: 0, y: 0, width: W, height: H))
        var out = f
        out.size = CGSize(width: W, height: H)
        out.draw(in: ctx, pixelScale: ourK / hsK)
        return ctx.makeImage()
    }
}

// MARK: the loader

/// A file with its symlinks resolved, if it is a plain file there: where it really is, and its size. A link to a
/// FIFO, a device or a folder is no plain file, and is never opened.
private func plainFile(_ url: URL) -> (url: URL, size: Int)? {
    let r = url.resolvingSymlinksInPath()
    guard let v = try? r.resourceValues(forKeys: [.fileResourceTypeKey, .fileSizeKey]),
          v.fileResourceType == URLFileResourceType.regular, let size = v.fileSize else { return nil }
    return (r, size)
}

private func jsonBool(_ v: Any?) -> Bool? {
    guard let n = v as? NSNumber, CFGetTypeID(n) == CFBooleanGetTypeID() else { return nil }
    return n.boolValue
}

/// A catalogue path: three names of lower case letters, digits and hyphens, joined by `/`.
func isCataloguePath(_ s: String) -> Bool {
    let parts = s.split(separator: "/", omittingEmptySubsequences: false)
    return parts.count == 3 && parts.allSatisfy { p in
        !p.isEmpty && p.unicodeScalars.allSatisfy { ($0.value >= 97 && $0.value <= 122) || ($0.value >= 48 && $0.value <= 57) || $0.value == 45 }
    }
}

extension HouseReel {
    struct Loader {
        let reelDir: URL
        var problems: [String] = []
        var problemSet = Set<String>()
        var extraProblems = 0
        var reelItems = 0
        var tooManyItems = false
        var fallbacks: [String] = []
        var recipes: [String: HouseRecipe] = [:]
        var failed: [String: String] = [:]
        var dirs: [URL] = []

        init(reelDir: URL) { self.reelDir = reelDir }

        /// Each problem once; the list stops at `maxProblems`, and `reported` says how many more there were.
        mutating func problem(_ s: String) {
            guard problemSet.insert(s).inserted else { return }
            if problems.count < HouseReel.maxProblems { problems.append(s) } else { extraProblems += 1 }
        }
        var reported: [String] { extraProblems > 0 ? problems + ["and \(extraProblems) more problem(s)"] : problems }
        mutating func fallback(_ s: String) {
            guard fallbacks.count < HouseReel.maxProblems, !fallbacks.contains(s) else { return }
            fallbacks.append(s)
        }

        // MARK: the reel

        mutating func load(_ top: [String: Any]) -> (plans: [Plan], licences: [String]) {
            for k in top.keys.sorted() where !HouseReel.topKeys.contains(k) { problem("the reel has a field \"\(k)\" that is not used") }
            if top["format"] as? String != HouseReel.format { problem("format must be \"staging/2\"") }
            for k in ["title", "credit"] where top[k] != nil && !(top[k] is String) { problem("\(k) must be text") }
            if let n = top["needs"] {
                let ok = (n as? String).map { v in !v.isEmpty && v.split(separator: ".", omittingEmptySubsequences: false).allSatisfy { !$0.isEmpty && $0.allSatisfy(\.isASCII) && $0.allSatisfy(\.isNumber) } } ?? false
                if !ok { problem("needs must be a version such as \"1.0\" (digits and dots)") }
            }
            if let c = top["catalogue"] {
                if let s = c as? String {
                    let u = URL(fileURLWithPath: s, relativeTo: reelDir).standardizedFileURL.resolvingSymlinksInPath()
                    var isDir: ObjCBool = false
                    if FileManager.default.fileExists(atPath: u.path, isDirectory: &isDir), isDir.boolValue { dirs = [u] }
                    else { problem("catalogue \"\(s)\" is not a folder") }
                } else { problem("catalogue must be a folder name, relative to the reel") }
            } else { dirs = HouseReel.catalogues.map { $0.standardizedFileURL.resolvingSymlinksInPath() } }

            var places: [String: [String: Any]] = [:]
            if let pl = top["places"] as? [String: Any] {
                for (name, raw) in pl.sorted(by: { $0.key < $1.key }) {
                    guard let d = raw as? [String: Any] else { problem("place \(name) is not a block of fields"); continue }
                    places[name] = d
                }
            } else { problem("places must be a block of named places") }

            var plans: [Plan] = []
            var seen = Set<String>()
            guard let scenes = top["scenes"] as? [[String: Any]] else {
                problem("scenes must be a list of scenes"); return ([], [])
            }
            if scenes.count > HouseReel.maxScenes { problem("a reel has at most \(HouseReel.maxScenes) scenes; the rest are left out") }
            for (i, s) in scenes.prefix(HouseReel.maxScenes).enumerated() {
                guard let id = s["id"] as? String, !id.isEmpty else { problem("scene \(i + 1): needs an id; it is left out"); continue }
                guard seen.insert(id).inserted else { problem("scene \(id): the id is used by another scene; this one is left out"); continue }
                if var p = buildScene(s, id: id, places: places) {
                    reelItems += p.base.count
                    if reelItems > HouseReel.maxReelItems { tooManyItems = true; return ([], []) }
                    // a scene that HouseScene cannot compose is no scene: draw it once now
                    do { _ = try HouseReel.render(p, t: 0, recipes: recipes, layoutOnly: true) } catch { problem("scene \(id): cannot be drawn (\(error)); it is left out"); continue }
                    p.title = s["title"] as? String ?? ""
                    plans.append(p)
                }
            }
            // licences: every drawing a kept item uses, in first-use order
            var lic: [String] = []
            for p in plans {
                for it in p.base {
                    var uses = [it["use"] as? String]
                    uses.append((it["holds"] as? [String: Any])?["use"] as? String)
                    for u in uses {
                        if let u, let l = recipes[u]?.licence, !lic.contains(l) { lic.append(l) }
                    }
                }
            }
            return (plans, lic)
        }

        // MARK: drawings

        /// The drawing at a catalogue path, loaded once (or the reason it cannot be).
        mutating func drawing(_ use: String, _ label: String) -> HouseRecipe? {
            guard isCataloguePath(use) else {
                problem("\(label): use \"\(use)\" is not a catalogue path (production/source/name: lower case letters, digits and hyphens)")
                return nil
            }
            if let r = recipes[use] { return r }
            if let why = failed[use] { problem("\(label): \(why)"); return nil }
            var found: URL? = nil
            for d in dirs {
                let u = d.appendingPathComponent("recipes/\(use).json")
                if FileManager.default.fileExists(atPath: u.path) { found = u; break }
            }
            func fail(_ why: String) -> HouseRecipe? { failed[use] = why; problem("\(label): \(why)"); return nil }
            guard let u = found else { return fail("the drawing \(use) is not in the catalogue") }
            // symlinks are resolved: the file must be a plain file that really sits inside the catalogue's recipes
            guard let plain = plainFile(u),
                  let root = dirs.first(where: { u.path.hasPrefix($0.path + "/") })?.appendingPathComponent("recipes").resolvingSymlinksInPath().path,
                  plain.url.path.hasPrefix(root + "/") else {
                return fail("the drawing \(use) is not a plain file inside the catalogue")
            }
            guard plain.size <= HouseRecipe.maxBytes, let data = FileManager.default.contents(atPath: plain.url.path) else {
                return fail("the drawing \(use) cannot be read (or is too big)")
            }
            do {
                let r = try HouseRecipe(data: data)
                recipes[use] = r
                return r
            } catch { return fail("the drawing \(use) is refused: \(error)") }
        }

        // MARK: items

        /// One item's fields checked and reduced to the keys HouseScene reads; nil when the item cannot stand.
        mutating func cleanItem(_ d: [String: Any], actor: Bool, label: String) -> (item: [String: Any], recipe: HouseRecipe)? {
            if d["_pose"] != nil { problem("\(label): _pose is not allowed in a reel; it is left out"); return nil }
            let allowed = actor ? HouseReel.actorKeys : HouseReel.pieceKeys
            for k in d.keys.sorted() where !allowed.contains(k) {
                problem(actor || !["pose", "holds"].contains(k) ? "\(label): \"\(k)\" is not used here; it is ignored"
                                                                : "\(label): \"\(k)\" is for actors; it is ignored")
            }
            guard let use = d["use"] as? String else { problem("\(label): needs a use; it is left out"); return nil }
            guard let r = drawing(use, label) else { return nil }
            var out: [String: Any] = ["use": use]
            func number(_ k: String, _ ok: (CGFloat) -> Bool = { _ in true }) -> Bool? {
                guard let v = d[k] else { return nil }
                guard let n = num(v), ok(n) else { return false }
                out[k] = Double(n); return true
            }
            var bad: [String] = []
            for k in actor ? ["layer"] : ["x", "y", "layer", "sink", "lean"] where number(k) == false { bad.append(k) }
            if number("scale", { $0 >= 0.001 && $0 <= 100 }) == false { bad.append("scale") }
            for k in ["glow"] + (actor ? [] : ["flip", "solid"]) where d[k] != nil {
                if let b = jsonBool(d[k]) { out[k] = b } else { bad.append(k) }
            }
            if let v = d["variant"] { if let s = v as? String { out["variant"] = s } else { bad.append("variant") } }
            if !actor {
                if let v = d["id"] { if let s = v as? String, !s.isEmpty { out["id"] = s } else { bad.append("id") } }
                if let v = d["on"] { if let s = v as? String { out["on"] = s } else { bad.append("on") } }
                if let v = d["skip"] {
                    if let a = v as? [Int], a.count <= 1000 { out["skip"] = a } else { bad.append("skip") }
                }
                if d["x"] == nil { problem("\(label): needs an x; it is left out"); return nil }
                if d["y"] == nil && d["on"] == nil { problem("\(label): needs a y, or an on; it is left out"); return nil }
            }
            if let v = d["head"] {
                if let h = v as? [String: Any], r.isPerson {
                    do { _ = try (r.houseHead ?? HouseHeadSpec()).merging(json: h); out["head"] = h }
                    catch { problem("\(label): head is refused (\(error)); it is ignored") }
                } else { problem("\(label): head must be a block of fields on a person; it is ignored") }
            }
            if !bad.isEmpty { problem("\(label): bad \(bad.joined(separator: ", ")); it is left out"); return nil }
            return (out, r)
        }

        /// A held prop, read; nil (reported) when it cannot be held.
        mutating func holds(_ v: Any, actor r: HouseRecipe, label: String) -> [String: Any]? {
            guard let h = v as? [String: Any] else { problem("\(label): holds must be a block of fields; it is ignored"); return nil }
            for k in h.keys.sorted() where !HouseReel.holdKeys.contains(k) { problem("\(label): holds \"\(k)\" is not used; it is ignored") }
            if r.kind == "animal" { problem("\(label): an animal cannot hold anything; holds is ignored"); return nil }
            guard let use = h["use"] as? String else { problem("\(label): holds needs a use; it is ignored"); return nil }
            guard drawing(use, "\(label) holds") != nil else { return nil }
            var out: [String: Any] = ["use": use]
            if let hand = h["hand"] {
                guard let s = hand as? String, ["near", "far"].contains(s) else { problem("\(label): holds hand must be near or far; holds is ignored"); return nil }
                out["hand"] = s
            }
            if let g = h["glow"] {
                guard let b = jsonBool(g) else { problem("\(label): holds glow must be true or false; holds is ignored"); return nil }
                out["glow"] = b
            }
            return out
        }

        /// The width of a drawing as HouseScene measures it for `on`.
        static func width(_ r: HouseRecipe, variant: String?, scale: CGFloat) -> CGFloat {
            let a = HouseRecipeDraw.placements(r, variants: variant.map { [$0] } ?? []).map(\.add)
            return ((a.map { $0.x + $0.w }.max() ?? 0) - (a.map(\.x).min() ?? 0)) * scale
        }

        // MARK: poses

        mutating func pose(_ v: Any, recipe r: HouseRecipe, label: String) -> ActorPose? {
            do {
                if r.kind == "animal" {
                    if let n = v as? String { return .animal(try HouseAnimalPose(named: n)) }
                    guard var d = v as? [String: Any] else { throw HouseRecipeError.bad("pose") }
                    if let n = d.removeValue(forKey: "name") {
                        guard let name = n as? String else { throw HouseRecipeError.bad("pose name") }
                        return .animal(try HouseAnimalPose(named: name, keys: d))
                    }
                    return .animal(try HouseAnimalPose(keys: d))
                }
                func joints(_ d: [String: Any]) throws -> [String: Double] {
                    try d.mapValues { x in guard let n = num(x) else { throw HouseRecipeError.bad("pose joint") }; return Double(n) }
                }
                if let n = v as? String { return .person(try HousePose(named: n)) }
                guard var d = v as? [String: Any] else { throw HouseRecipeError.bad("pose") }
                if let n = d.removeValue(forKey: "name") {
                    guard let name = n as? String else { throw HouseRecipeError.bad("pose name") }
                    return .person(try HousePose(named: name, joints: try joints(d)))
                }
                return .person(try HousePose(joints: try joints(d)))
            } catch {
                problem("\(label): the pose is refused (\(error)); the action is left out")
                return nil
            }
        }

        // MARK: a scene

        mutating func buildScene(_ s: [String: Any], id: String, places: [String: [String: Any]]) -> Plan? {
            let sl = "scene \(id)"
            for k in s.keys.sorted() where !HouseReel.sceneKeys.contains(k) { problem("\(sl): \"\(k)\" is not used here; it is ignored") }
            if s["title"] != nil && !(s["title"] is String) { problem("\(sl): title must be text") }
            guard let pn = s["place"] as? String, let place = places[pn] else {
                problem("\(sl): place must name one of the reel's places; the scene is left out"); return nil
            }
            for k in place.keys.sorted() where !HouseReel.placeKeys.contains(k) { problem("place \(pn): \"\(k)\" is not used here; it is ignored") }
            if let f = place["frame"], !(f is String) {
                problem("place \(pn): frame must be text; scenes there are left out"); return nil
            }
            if let t = place["time"], !(t is String) {
                problem("place \(pn): time must be text; scenes there are left out"); return nil
            }
            let frame = place["frame"] as? String ?? "open"
            guard HouseReel.frames.contains(frame) else {
                problem("place \(pn): frame must be one of \(HouseReel.frames.joined(separator: ", ")); scenes there are left out"); return nil
            }
            var time = place["time"] as? String ?? "day"
            if let t = s["time"] { if let ts = t as? String { time = ts } else { problem("\(sl): time must be text") } }
            guard HouseReel.times.contains(time) else {
                problem("\(sl): time must be one of \(HouseReel.times.joined(separator: ", ")); the scene is left out"); return nil
            }
            func block(_ k: String) -> [String: Any]? {
                guard let v = place[k] else { return nil }
                if let d = v as? [String: Any] { return d }
                problem("place \(pn): \(k) must be a block of fields; it is ignored"); return nil
            }
            let env = block("env"), room = block("room"), rain = block("rain"), snow = block("snowfall")

            // pieces
            var pieces: [(item: [String: Any], recipe: HouseRecipe)] = []
            var ids = Set<String>()
            if let raw = s["pieces"] {
                if let list = raw as? [[String: Any]] {
                    if list.count > HouseReel.maxItems { problem("\(sl): a scene has at most \(HouseReel.maxItems) pieces; the rest are left out") }
                    for (i, d) in list.prefix(HouseReel.maxItems).enumerated() {
                        let label = "\(sl) piece \((d["id"] as? String) ?? "\(i + 1)")"
                        guard var c = cleanItem(d, actor: false, label: label) else { continue }
                        if let pid = c.item["id"] as? String, !ids.insert(pid).inserted {
                            problem("\(label): the id is used by another piece; it is left out"); continue
                        }
                        c.item["layer"] = c.item["layer"] ?? 0
                        pieces.append(c)
                    }
                } else { problem("\(sl): pieces must be a list") }
            }
            // `on`: the piece's y, found as HouseScene finds it, in order
            var work = pieces.map(\.item)
            var kept: [(item: [String: Any], recipe: HouseRecipe)] = []
            var scratch: HouseScene? = nil
            if !work.isEmpty {
                scratch = try? HouseScene(json: ["format": HouseScene.format, "scene": ["id": id, "items": work]])
            }
            let byID = Dictionary(work.enumerated().compactMap { e in (e.element["id"] as? String).map { ($0, e.offset) } }) { _, b in b }
            for i in work.indices {
                var ok = true
                if let on = work[i]["on"] as? String {
                    let label = "\(sl) piece \((work[i]["id"] as? String) ?? "\(i + 1)")"
                    if let t = byID[on], num(work[t]["y"]) != nil, let sc = scratch {
                        let r = pieces[i].recipe
                        let x = num(work[i]["x"])! + Loader.width(r, variant: work[i]["variant"] as? String, scale: num(work[i]["scale"]) ?? 1) / 2
                        if let y = try? sc.surfaceY(t, x: x, items: work, recipe: { j in pieces[j].recipe }) {
                            work[i]["y"] = Double(y + (num(work[i]["sink"]) ?? 2))
                        } else { problem("\(label): nothing of \(on) to stand on at that x; it is left out"); ok = false }
                    } else { problem("\(label): on names \(on), which is not a piece that comes before it with a place; it is left out"); ok = false }
                }
                if ok { kept.append(pieces[i]) } else { work[i].removeValue(forKey: "y"); work[i]["on"] = nil; work[i]["x"] = nil }
            }
            // scene dictionary items: the kept pieces as written (`on` stays, HouseScene resolves it the same way)
            var base = kept.map(\.item)
            var index: [String: Int] = [:]
            for (i, it) in base.enumerated() { if let pid = it["id"] as? String { index[pid] = i } }

            // actors
            var actors: [Actor] = []
            var startDict: [String: Any] = [:]
            if let st = s["start"] { if let d = st as? [String: Any] { startDict = d } else { problem("\(sl): start must be a block of fields") } }
            var actorDicts: [String: [String: Any]] = [:]
            if let a = s["actors"] { if let d = a as? [String: Any] {
                if d.count > HouseReel.maxItems { problem("\(sl): a scene has at most \(HouseReel.maxItems) actors; the rest are left out") }
                for (n, v) in d.sorted(by: { $0.key < $1.key }).prefix(HouseReel.maxItems) { if let b = v as? [String: Any] { actorDicts[n] = b } else { problem("\(sl) actor \(n): must be a block of fields; it is left out") } }
            } else { problem("\(sl): actors must be a block of named actors") } }
            if startDict.count > HouseReel.maxItems { problem("\(sl): start names more than \(HouseReel.maxItems) actors; the rest are ignored") }
            for n in startDict.keys.sorted().prefix(HouseReel.maxItems) where actorDicts[n] == nil { problem("\(sl): start names \(n), who is not an actor in this scene") }

            var actorOrder: [(String, [String: Any])] = []
            for n in actorDicts.keys.sorted() {
                let label = "\(sl) actor \(n)"
                guard base.count + actorOrder.count < HouseReel.maxItems else { problem("\(label): a scene has at most \(HouseReel.maxItems) items; it is left out"); continue }
                actorOrder.append((n, actorDicts[n]!))
            }
            var actorItems: [(name: String, item: [String: Any], recipe: HouseRecipe, start: CGPoint)] = []
            for (n, d) in actorOrder {
                let label = "\(sl) actor \(n)"
                var dd = d; let holdsRaw = dd.removeValue(forKey: "holds")
                guard var c = cleanItem(dd, actor: true, label: label) else { continue }
                if let h = holdsRaw, let hh = holds(h, actor: c.recipe, label: label) { c.item["holds"] = hh }
                if index[n] != nil { problem("\(label): the name is also a piece's id; a camera fit names the piece") }
                // where it starts
                guard let sv = startDict[n] else { problem("\(label): has no start; it is left out"); continue }
                let scale = num(c.item["scale"]) ?? 1
                var at: CGPoint
                if let arr = sv as? [Any], arr.count == 2, let x = num(arr[0]), let y = num(arr[1]) {
                    at = CGPoint(x: x, y: y)
                } else if let sd = sv as? [String: Any] {
                    for k in sd.keys.sorted() where !HouseReel.startKeys.contains(k) { problem("\(label): start \"\(k)\" is not used; it is ignored") }
                    guard let on = sd["on"] as? String, let wt = byID[on], num(work[wt]["y"]) != nil, let sc = scratch else {
                        problem("\(label): start on names a piece that is not in this scene; it is left out"); continue
                    }
                    var x: CGFloat
                    let w = Loader.width(c.recipe, variant: c.item["variant"] as? String, scale: scale)
                    if let xv = sd["x"] {
                        guard let xn = num(xv) else { problem("\(label): start x must be a number; it is left out"); continue }
                        x = xn
                    } else {
                        // the middle of the piece's drawing
                        let pw = Loader.width(pieces[wt].recipe, variant: work[wt]["variant"] as? String, scale: num(work[wt]["scale"]) ?? 1)
                        x = num(work[wt]["x"])! + pw / 2 - w / 2
                    }
                    guard let y = try? sc.surfaceY(wt, x: x + w / 2, items: work, recipe: { j in pieces[j].recipe }) else {
                        problem("\(label): nothing of \(on) to stand on at that x; it is left out"); continue
                    }
                    at = CGPoint(x: x, y: y + 2)
                } else { problem("\(label): start must be [x, y] or { \"on\": a piece }; it is left out"); continue }
                actorItems.append((n, c.item, c.recipe, at))
            }

            // the actors' actions
            var actions: [String: [[String: Any]]] = [:]
            var total = 0
            if let raw = s["actions"] {
                if let list = raw as? [[String: Any]] {
                    for (i, a) in list.enumerated() {
                        let label = "\(sl) action \(i + 1)"
                        guard let who = a["actor"] as? String else { problem("\(label): needs an actor; it is left out"); continue }
                        guard actorDicts[who] != nil else { problem("\(label): names \(who), who is not an actor in this scene; it is left out"); continue }
                        total += 1
                        guard total <= HouseReel.maxActions else { problem("\(sl): at most \(HouseReel.maxActions) actions; the rest are left out"); break }
                        actions[who, default: []].append(a)
                    }
                } else { problem("\(sl): actions must be a list") }
            }

            // base items for the actors, then the plan
            for it in actorItems {
                var item = it.item
                item["x"] = Double(it.start.x); item["y"] = Double(it.start.y)
                actors.append(Actor(name: it.name, recipe: it.recipe, variants: (it.item["variant"] as? String).map { [$0] } ?? [],
                                    scale: num(it.item["scale"]) ?? 1, index: base.count, start: it.start, segs: []))
                index[it.name] = index[it.name] ?? base.count
                base.append(item)
            }
            guard !base.isEmpty else { problem("\(sl): nothing in it can be drawn; the scene is left out"); return nil }
            for k in actors.indices { actors[k].segs = segments(actors[k], actions[actors[k].name] ?? [], scene: id) }
            let duration = max(1, actors.map { $0.segs.last?.t1 ?? 0 }.max() ?? 0)

            // the camera
            var camera: [String: Any]? = nil
            if let cv = s["camera"] {
                if let c = cv as? [String: Any] {
                    for k in c.keys.sorted() where !HouseReel.cameraKeys.contains(k) { problem("\(sl): camera \"\(k)\" is not used; it is ignored") }
                    if let f = c["fit"] {
                        if let names = f as? [String], !names.isEmpty {
                            var idx: [Int] = []
                            if names.count > HouseReel.maxItems { problem("\(sl): camera fit names at most \(HouseReel.maxItems) ids; the rest are ignored") }
                            for n in names.prefix(HouseReel.maxItems) { if let i = index[n] { idx.append(i) } else { problem("\(sl): camera fit names \(n), which is not a piece or an actor") } }
                            if idx.isEmpty { problem("\(sl): camera fit has nothing to fit; there is no camera") }
                            else {
                                var cam: [String: Any] = ["fit": idx]
                                if let p = c["pad"] { if let pn = num(p) { cam["pad"] = Double(pn) } else { problem("\(sl): camera pad must be a number") } }
                                camera = cam
                            }
                        } else { problem("\(sl): camera fit must be a list of ids; there is no camera") }
                    } else if let x = num(c["x"]), let y = num(c["y"]), let w = num(c["w"]), w >= 10 {
                        camera = ["x": Double(x), "y": Double(y), "w": Double(w)]
                    } else { problem("\(sl): camera needs x, y and w (at least 10), or fit; there is no camera") }
                } else { problem("\(sl): camera must be a block of fields; there is no camera") }
            }

            var sc: [String: Any] = ["id": id, "time": time, "frame": frame, "items": base]
            if let e = env { sc["env"] = e }
            if let r = room { sc["room"] = r }
            if let r = rain { sc["rain"] = r }
            if let w = snow { sc["snowfall"] = w }
            if let c = camera { sc["camera"] = c }
            do {
                let template = try HouseScene(json: ["format": HouseScene.format, "scene": sc])
                return Plan(id: id, title: "", duration: duration, template: template, base: base, actors: actors, hasCamera: camera != nil)
            } catch { problem("\(sl): \(error); the scene is left out"); return nil }
        }

        // MARK: an actor's actions on the clock

        mutating func segments(_ a: Actor, _ list: [[String: Any]], scene: String) -> [Seg] {
            var segs: [Seg] = []
            var t = 0.0, pos = a.start, flip = false, walked: CGFloat = 0
            for (i, d) in list.enumerated() {
                let label = "scene \(scene) actor \(a.name) action \(i + 1)"
                for k in d.keys.sorted() where !HouseReel.actionKeys.contains(k) { problem("\(label): \"\(k)\" is not used here; it is ignored") }
                guard let verb = d["verb"] as? String else { problem("\(label): needs a verb; it is left out"); continue }
                var secs = HouseReel.defaultSeconds
                if let sv = d["seconds"] {
                    guard let n = num(sv), n >= 0, n <= CGFloat(StagePlay.maxActionSeconds) else {
                        problem("\(label): seconds must be a number from 0 to \(Int(StagePlay.maxActionSeconds)); it is left out"); continue
                    }
                    secs = Double(n)
                }
                var face: Bool? = nil
                if let f = d["facing"] {
                    guard let fs = f as? String, ["left", "right"].contains(fs) else { problem("\(label): facing must be left or right; it is left out"); continue }
                    face = fs == "left"
                }
                let (resolved, how) = StagePlay.resolveVerb(verb)
                if how != "as written" { fallback("fallback: verb \(verb) -> \(resolved) (\(how); scene \(scene))") }
                if HouseReel.walks(verb) {
                    guard let arr = d["to"] as? [Any], arr.count == 2, let x = num(arr[0]), let y = num(arr[1]) else {
                        problem("\(label): a walk needs a \"to\" of [x, y]; it is left out"); continue
                    }
                    let to = CGPoint(x: x, y: y)
                    let len = hypot(to.x - pos.x, to.y - pos.y)
                    if let f = face { flip = f } else if to.x != pos.x { flip = to.x < pos.x }
                    segs.append(Seg(t0: t, t1: t + secs, from: pos, to: to, walk: true, dist0: walked, length: len, flip: flip, pose: nil))
                    walked += len / a.scale
                    pos = to
                } else {
                    var p: ActorPose? = nil
                    if let pv = d["pose"] {
                        guard let q = pose(pv, recipe: a.recipe, label: label) else { continue }
                        p = q
                    }
                    if let f = face { flip = f }
                    segs.append(Seg(t0: t, t1: t + secs, from: pos, to: pos, walk: false, dist0: walked, length: 0, flip: flip, pose: p))
                }
                t += secs
            }
            return segs
        }
    }
}
