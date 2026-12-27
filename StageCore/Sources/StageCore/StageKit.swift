import CoreGraphics

// Staged place kit. A place is described in words (PlaceSpec); the kit picks parts by
// rule and places each feature against the floor, the ground or the cliff top. Words resolve by meaning first (the
// tables below), then by typo (edit distance 2 or less); anything else is dropped. Every replacement is logged.
// The ground check measures the drawn marks. the host only.

/// One place, described in words. Read from the staging file.
public struct PlaceSpec: Decodable {
    public var name: String
    public var interior: Bool
    public var kind: String         // cabin, pass, hall
    public var material: String     // log, plank, stone
    public var ground: String       // snow, plank, rock, earth, grass
    public var weather: String      // clear, snow, storm
    public var time: String         // day, dusk, night
    public var features: [String]   // stove, table, stool, window, door, lamp, cliff-edge, peaks, drifts
}

/// A feature the kit placed, measured from the marks it drew: the bottom of its drawing against the line it rests on.
public struct PlacedFeature {
    public let name: String
    public let x: CGFloat           // the middle of the drawing
    public let baseY: CGFloat       // the bottom of the drawn marks
    public let supportY: CGFloat    // the line it should rest on (floor, ground, cliff top, or a table top)
    public var deliberate = false
    public var floats: Bool { !deliberate && abs(baseY - supportY) > 2 }
}

/// Fallback log: every word replaced or dropped, in order. Printed by the headless commands.
public var stageFallbackLog: [String] = []

public enum StageKit {
    public static let horizon: CGFloat = 1690
    /// The kinds drawn as open ground. They are always outdoors, and the only places with a `plot` for a house.
    public static let openKinds = ["pass", "claim"]
    public static let knownFeatures = ["stove", "table", "stool", "window", "door", "lamp", "cliff-edge", "peaks", "drifts", "plot",
                                "slope", "mine", "sluice", "stake", "bar", "dance-floor", "clock",
                                "bowl", "cheese", "fiddle", "note", "cupboard", "shelf", "stairs"]
    public static let knownMaterials = ["log", "plank", "stone", "rock"]
    public static let knownGrounds = ["snow", "plank", "rock", "earth", "grass"]

    /// Meaning first: a word that means a known feature, whatever its spelling.
    public static let featureMeaning: [String: String] = [
        "chair": "stool", "bench": "stool", "seat": "stool", "stools": "stool",
        "fire": "stove", "heater": "stove", "oven": "stove", "range": "stove",
        "candle": "lamp", "lantern": "lamp", "light": "lamp", "lamps": "lamp",
        "cliff": "cliff-edge", "edge": "cliff-edge", "drop": "cliff-edge", "overhang": "cliff-edge",
        "mountain": "peaks", "mountains": "peaks", "hill": "peaks", "hills": "peaks",
        "snowbank": "drifts", "snowdrift": "drifts", "snowdrifts": "drifts", "mound": "drifts",
        "hill-slope": "slope", "steep": "slope", "climb": "slope", "pass": "slope", "tunnel": "mine", "adit": "mine",
        "entrance": "mine", "trough": "sluice", "flume": "sluice", "claim-post": "stake", "marker": "stake",
        "counter": "bar", "saloon": "bar", "dancefloor": "dance-floor", "floor-patch": "dance-floor", "watch": "clock",
        "dancers": "dance-floor",
        "plate": "bowl", "dish": "bowl", "pot": "bowl", "wedge": "cheese", "violin": "fiddle", "letter": "note",
        "paper": "note", "cabinet": "cupboard", "dresser": "cupboard", "ledge": "shelf", "steps": "stairs", "staircase": "stairs",
        "windows": "window", "doors": "door", "tables": "table", "door-frame": "door",
    ]
    /// Meaning first: a verb that means a known verb.
    public static let verbMeaning: [String: String] = [
        "walk": "walk", "tiptoe": "walk", "sneak": "walk", "creep": "walk", "stroll": "walk", "amble": "walk",
        "march": "walk", "pace": "walk", "hurry": "walk", "run": "walk", "dash": "walk", "step": "walk",
        "enter": "enter", "come in": "enter", "go in": "enter", "step in": "enter", "blown in": "enter",
        "blow in": "enter", "blow": "enter", "arrive": "enter", "come": "enter",
        "sit": "sit", "perch": "sit", "settle": "sit", "rest": "sit", "seat": "sit",
        "eat": "eat", "dine": "eat", "chew": "eat", "gnaw": "eat", "munch": "eat", "feast": "eat", "sup": "eat",
        "bite": "eat", "devour": "eat", "nibble": "eat", "boil": "eat",
        "stand": "stand", "wait": "stand", "pause": "stand", "stay": "stand",
        "dance": "walk", "sway": "walk", "climb": "walk", "scramble": "walk", "clamber": "walk",
        "use": "use", "operate": "use", "work": "use", "open": "use", "light": "use",
        "take": "take", "grab": "take", "pick": "take", "snatch": "take", "lift": "take",
        "give": "give", "hand": "give", "pass": "give", "offer": "give",
        "fight": "fight", "brawl": "fight", "hit": "fight", "punch": "fight", "struggle": "fight", "wrestle": "fight",
        "build": "build", "construct": "build", "frame": "build", "wag": "wag",
    ]
    /// The 0.1.0 verbs, from `allMoves` (StageMoves.swift): walk, enter, sit, eat, stand, use, take, give, fight, build, wag.
    public static let knownVerbs = moveWords(.everyReel)

    /// Typos only: the nearest known word within 2 edits; further away returns nil.
    public static func typoNearest(_ word: String, in known: [String]) -> String? {
        var best: (String, Int)? = nil
        for k in known {
            let d = editDistance(word, k)
            if best == nil || d < best!.1 { best = (k, d) }
        }
        guard let b = best, b.1 <= 2 else { return nil }
        return b.0
    }

    public static func editDistance(_ a: String, _ b: String) -> Int {
        let x = Array(a), y = Array(b)
        if x.isEmpty { return y.count }
        if y.isEmpty { return x.count }
        var prev = Array(0...y.count)
        for i in 1...x.count {
            var cur = [i] + [Int](repeating: 0, count: y.count)
            for j in 1...y.count {
                cur[j] = min(prev[j] + 1, cur[j - 1] + 1, prev[j - 1] + (x[i - 1] == y[j - 1] ? 0 : 1))
            }
            prev = cur
        }
        return prev[y.count]
    }

    /// A feature word resolved: known as written, then by meaning, then by typo. nil means dropped.
    public static func resolveFeature(_ word: String) -> (String, String)? {
        if knownFeatures.contains(word) { return (word, "as written") }
        if let m = featureMeaning[word] { return (m, "meaning") }
        if let t = typoNearest(word, in: knownFeatures) { return (t, "typo") }
        return nil
    }

    /// The place with every word resolved to a known one (or dropped), and every replacement logged.
    public static func resolve(_ p: PlaceSpec) -> PlaceSpec {
        var r = p
        func pick(_ word: String, _ known: [String], _ fallback: String, _ field: String) -> String {
            if known.contains(word) { return word }
            if let t = typoNearest(word, in: known) { stageFallbackLog.append("fallback: \(field) \(word) -> \(t) (typo)"); return t }
            stageFallbackLog.append("fallback: \(field) \(word) -> \(fallback) (no near word)")
            return fallback
        }
        r.material = pick(p.material, knownMaterials, p.interior ? "plank" : "log", "material")
        r.ground = pick(p.ground, knownGrounds, "earth", "ground")
        var feats: [String] = []
        for f in p.features {
            if let (k, how) = resolveFeature(f) {
                if how != "as written" { stageFallbackLog.append("fallback: feature \(f) -> \(k) (\(how))") }
                feats.append(k)
            } else {
                stageFallbackLog.append("fallback: feature \(f) dropped (no near word)")
            }
        }
        // a repeat draws over the same spot, and a very long list would stall every frame: each feature once, two stools
        var count: [String: Int] = [:]
        r.features = feats.filter { f in
            count[f, default: 0] += 1
            let most = f == "stool" ? 2 : 1
            if count[f] == most + 1 { stageFallbackLog.append("fallback: feature \(f) listed more than \(most == 1 ? "once" : "twice"); the extra is dropped") }
            return count[f, default: 0] <= most
        }
        return r
    }

    /// The wall the descriptor's material chooses. Log walls are the kit's own; plank and stone use the Printshop
    /// families by name. Logged when the material was not a known word.
    public static func wallChoice(_ p: PlaceSpec) -> String {
        switch p.material {
        case "log": return "log"
        case "stone": return "stone"
        default: return "plank"
        }
    }

    /// Builds the marks for a place, the named anchors and the measured ground check.
    public static func build(_ place: PlaceSpec, doorOpen: Bool = false, snowT: Double = 0.5) -> (marks: [Mark], anchors: [String: CGPoint], placed: [PlacedFeature]) {
        let p = resolve(place)
        var m: [Mark] = []
        var anchors: [String: CGPoint] = ["off-left": CGPoint(x: -260, y: horizon), "off-right": CGPoint(x: 2300, y: horizon)]
        var placed: [PlacedFeature] = []
        if p.kind == "pass" || p.kind == "claim" {
            outdoors(p, &m, &anchors, &placed)
        } else if p.interior {
            interior(p, doorOpen, &m, &anchors, &placed)
        } else {
            exterior(p, &m, &anchors, &placed)
        }
        // sky weather is drawn outside only; indoors the snow is in the window and in a wedge from an open door
        // the night band along the horizon: outdoors only (a pass or a claim is always outdoors)
        if p.kind == "pass" || p.kind == "claim" || !p.interior { m.insert(contentsOf: StageSkyBlock.nightBand(p), at: 0) }
        if !p.interior { weather(p, &m, snowT: snowT) }
        return (m, anchors, placed)
    }

    /// The snow wedge that comes in when the door is open: strength 1 at the door, 0 when it has faded.
    public static func snowWedge(strength s: CGFloat) -> [Mark] {
        guard s > 0.02 else { return [] }
        var m: [Mark] = []
        let door: CGFloat = 1815
        m.append(M(polyP([CGPoint(x: door, y: horizon), CGPoint(x: door, y: horizon - 90 * s), CGPoint(x: door - 360 * s, y: horizon)]),
                   fill: .paper, layer: 8, sortY: horizon + 1))
        var k: UInt64 = 0x51ED27
        for _ in 0..<Int(18 * s) {
            k = k &* 6364136223846793005 &+ 1442695040888963407
            let x = door - CGFloat((k >> 33) % 300) * s, y = horizon - CGFloat((k >> 13) % 70) * s
            snowflake(&m, CGPoint(x: x, y: y), size: 7, layer: 9)
        }
        return m
    }

    /// Draws a bundled recipe at `base` into the kit's marks, with the place's context (time, ground, weather, material,
    /// the door, and the standing height). Each spot the recipe gives becomes an anchor: under its own name, or under
    /// the name `rename` gives it.
    public static func piece(_ name: String, at base: CGPoint, _ p: PlaceSpec, doorOpen: Bool = false, rename: [String: String] = [:],
                             _ m: inout [Mark], _ a: inout [String: CGPoint]) {
        let out = RecipeDraw.draw(RecipePiece(recipe: name, base: base), RecipeContext.of(p, doorOpen: doorOpen))
        m.append(contentsOf: out.marks)
        for (k, v) in out.spots { a[rename[k] ?? k] = v }
    }

    /// Records one feature: the bounds of the marks drawn since `from`, measured.
    public static func measure(_ name: String, _ m: [Mark], from: Int, support: CGFloat, _ placed: inout [PlacedFeature]) {
        guard from < m.count else { return }
        let r = m[from...].reduce(CGRect.null) { $0.union($1.path.boundingBoxOfPath) }
        placed.append(PlacedFeature(name: name, x: r.midX, baseY: r.maxY, supportY: support))
    }

    // MARK: exterior: a cabin on a cliff top, its right end over a drop, on snow

    public static func exterior(_ p: PlaceSpec, _ m: inout [Mark], _ a: inout [String: CGPoint], _ placed: inout [PlacedFeature]) {
        let feats = p.features
        let snow = p.ground == "snow"
        a["edge"] = CGPoint(x: 260, y: horizon)
        m.append(M(rectP(-200, -1000, 2600, horizon + 1000), fill: skyInk(p), stroke: nil, layer: 0, sortY: -1e6))
        m.append(M(rectP(-200, horizon, 2600, 1000), fill: snow ? .paper : (p.time == "night" ? .nightGrass : .green), stroke: nil, layer: 0, sortY: -1e6))
        if feats.contains("peaks") {
            let s = m.count
            peaks(&m, snow: snow)
            measure("peaks", m, from: s, support: horizon, &placed)
        }
        // the cliff: a rock with its top flat at y 1250, falling away under the cabin's right end
        let top: CGFloat = 1250
        piece("cliff", at: CGPoint(x: 700, y: horizon), p, &m, &a)
        if feats.contains("cliff-edge") {
            // the drop: two posts run at an angle from under the logs down to the cliff face; sky under the overhang
            let s = m.count
            piece("cliff-edge", at: CGPoint(x: 1280, y: top), p, &m, &a)
            measure("cliff-edge overhang x 1280-1560 over sky (deliberate)", m, from: s, support: top, &placed)
            placed[placed.count - 1].deliberate = true
        }
        // the cabin: round-ended logs from x 1000 to 1560, standing on the cliff top; the right end hangs over the drop
        let cx0: CGFloat = 1000, cx1: CGFloat = 1560, wallTop: CGFloat = 880
        let s0 = m.count
        logWall(&m, x0: cx0, x1: cx1, top: wallTop, bottom: top, sy: top)
        measure("cabin logs", m, from: s0, support: top, &placed)
        // roof with a snow cap
        let s1 = m.count
        piece("cabin", at: CGPoint(x: 1280, y: top), p, &m, &a)     // the roof and its snow cap; sets cabin-floor
        measure("roof", m, from: s1, support: wallTop, &placed)
        if feats.contains("door") {
            let s = m.count
            piece("cabin-door", at: CGPoint(x: 1120, y: top), p, &m, &a)
            measure("door", m, from: s, support: top, &placed)
        }
        if feats.contains("window") {
            let s = m.count
            piece("cabin-window", at: CGPoint(x: 1405, y: 1044), p, &m, &a)
            measure("window", m, from: s, support: 1044, &placed)
        }
        if feats.contains("drifts") { let s = m.count; drifts(&m, snow: snow); measure("drifts", m, from: s, support: horizon, &placed) }
    }

    // MARK: interior: logs on the wall, a plank floor; stove, table, stools, door, window and lamp placed by rule

    /// The Printshop room for a wall material word, or nil when the kit draws it.
    public static func wallRoomFor(_ p: PlaceSpec) -> String? {
        switch p.material {
        case "plank": return "plank"
        case "stone": return "cut"
        default: return nil
        }
    }

    /// The Printshop room whose print a place's ground word chooses (through the existing rule table), or nil.
    public static func floorRoom(_ p: PlaceSpec) -> String? {
        switch p.ground {
        case "plank": return "plank"               // the plank print (a host or the Staged default supplies it)
        case "rock":  return "cut"                    // cut stone
        default:      return nil
        }
    }

    /// Interior: log walls, a floor printed from the ground word, and the stove, table, stools, door, window and lamp.
    /// Furniture heights come from the standing figure (Wilf's standing height), not from a constant.
    public static func interior(_ p: PlaceSpec, _ doorOpen: Bool, _ m: inout [Mark], _ a: inout [String: CGPoint], _ placed: inout [PlacedFeature]) {
        let h = StageHooks.standingHeight("prospector") ?? 115.5   // the reference figure: the prospector, a standing man
        let tableTop = horizon - 0.45 * h                     // table top at 0.45 of a standing man
        // walls: the material word chooses the print. Plank and stone go through Printshop's rule table; logs are the
        // kit's own drawing, because Printshop has no log print. Every choice is logged.
        let s0 = m.count
        let wallRoom = wallRoomFor(p)
        if let room = wallRoom, let printed = Printshop.wallPrint(room, CGPoint(x: -200, y: -1000), w: 2600, h: horizon + 1000, sy: 0, layer: 4) {
            m.append(contentsOf: printed)
            stageFallbackLog.append("print: wall \(p.material) -> \(room) (Printshop rule table)")
            measure("walls (printed; the print bleeds below the floor line, up to 24 units)", m, from: s0, support: horizon, &placed)
            placed[placed.count - 1].deliberate = true
        } else {
            logWall(&m, x0: -200, x1: 2200, top: -1000, bottom: horizon, sy: 0)
            stageFallbackLog.append("print: wall \(p.material) -> kit logs (Printshop has no \(p.material) print)")
            measure("log walls", m, from: s0, support: horizon, &placed)
        }
        let sFloor = m.count
        if let room = floorRoom(p), let printed = Printshop.wallPrint(room, CGPoint(x: -200, y: horizon), w: 2600, h: 1000, sy: horizon, layer: 1) {
            m.append(contentsOf: printed)
            stageFallbackLog.append("print: floor \(p.ground) -> \(room) (Printshop plank rule)")
        } else {
            m.append(M(rectP(-200, horizon, 2600, 1000), fill: .wood, stroke: nil, layer: 1, sortY: -1e6))
            for x in stride(from: CGFloat(-200), to: 2400, by: 160) {
                m.append(M(rectP(x, horizon, 3, 1000), fill: .plum, stroke: nil, layer: 1, sortY: -1e6))
            }
        }
        measure("plank floor", m, from: sFloor, support: 2695, &placed)   // the floor runs to the frame's bottom edge
        var stoolCount = 0
        for f in p.features {
            let s = m.count
            switch f {
            case "stove":
                // rule: against the left wall, on the floor: a round body on four short legs, a glowing door, and a flue
                // that runs unbroken from the top of the body to the ceiling
                // pot-bellied: a round body, taller than it is wide, with short legs (recipe: stove, heights from h)
                piece("stove", at: CGPoint(x: 330, y: horizon), p, &m, &a)
                measure("stove", m, from: s, support: horizon, &placed)
            case "table":
                // rule: a small table at the centre of the floor, its top at 0.45 of a standing man (recipe: table)
                piece("table", at: CGPoint(x: 1150, y: horizon), p, &m, &a)
                measure("table", m, from: s, support: horizon, &placed)
            case "stool":
                // rule: tucked at a table end, one each side; the seat at 0.27 of a standing man
                stoolCount += 1
                let sx: CGFloat = stoolCount == 1 ? 930 : 1260
                let key = stoolCount == 1 ? "stool" : "stool-2"
                piece("stool", at: CGPoint(x: sx, y: horizon), p, rename: ["stool": key], &m, &a)   // recipe: stool
                measure(key, m, from: s, support: horizon, &placed)
            case "window":
                // rule: high on the back wall, above the table, snow showing outside: the only snow indoors, besides a door wedge
                // at night the pane shows the dark outside (stars, recipe: room-window); the snow still falls in it
                piece("room-window", at: CGPoint(x: 1300, y: horizon), p, &m, &a)
                measure("window", m, from: s, support: 900, &placed)
            case "door":
                // rule: on the right-hand wall, standing on the floor, at 1.25 of a standing man; open or shut
                // the opening (plum) and the door swung in (wood) when open; the shut door with its handle line (recipe: room-door)
                piece("room-door", at: CGPoint(x: 1820, y: horizon), p, doorOpen: doorOpen, &m, &a)
                a["door"] = CGPoint(x: 1820 + (doorOpen ? 60 : 75), y: horizon)   // the door's spot depends on the door's state
                measure("door", m, from: s, support: horizon, &placed)
            case "bar":
                // rule: a counter along the back wall, standing on the floor, with posts at both ends
                piece("bar", at: CGPoint(x: 1450, y: horizon), p, &m, &a)
                measure("bar", m, from: s, support: horizon, &placed)
            case "dance-floor":
                // rule: a pale floor patch on the floor line, the dancers stand on it
                piece("dance-floor", at: CGPoint(x: 600, y: horizon), p, &m, &a)   // the pale patch; sets the dancer spots
                measure("dance floor", m, from: s, support: horizon + 46, &placed)
            case "bowl", "cheese", "fiddle", "note":
                // rule: a small thing on the table top, at the table's left end; each is one small shape (recipe: the name)
                piece(f, at: CGPoint(x: 1040, y: tableTop), p, &m, &a)
                measure(f, m, from: s, support: tableTop, &placed)
            case "cupboard":
                // rule: a tall cupboard on the back wall, on the floor, to the right of the stove (recipe: cupboard)
                piece("cupboard", at: CGPoint(x: 1600, y: horizon), p, &m, &a)
                measure("cupboard", m, from: s, support: horizon, &placed)
            case "shelf":
                // rule: a plank shelf on the back wall, high on the left, with two small things on it (recipe: shelf)
                piece("shelf", at: CGPoint(x: 60, y: horizon), p, &m, &a)
                measure("shelf", m, from: s, support: horizon - 1.2 * h + 12, &placed)
            case "stairs":
                // rule: a flight of steps on the right, rising from the floor, stepped rectangles (recipe: stairs)
                piece("stairs", at: CGPoint(x: 1700, y: horizon), p, &m, &a)
                measure("stairs", m, from: s, support: horizon, &placed)
            case "clock":
                // rule: on the back wall, above the bar: a round face with two hands (recipe: clock)
                piece("clock", at: CGPoint(x: 1125, y: horizon), p, &m, &a)
                measure("clock", m, from: s, support: 610, &placed)
            case "lamp":
                // rule: on the table top, the level's one red accent, at the table's right end (recipe: lamp)
                piece("lamp", at: CGPoint(x: 1200, y: tableTop), p, &m, &a)
                measure("lamp", m, from: s, support: tableTop, &placed)
            default:
                break
            }
        }
        a["door"] = a["door"] ?? CGPoint(x: 1895, y: horizon)
        a["edge"] = CGPoint(x: 260, y: horizon)          // the far edge of the hall, where a man stands alone
    }

    /// Outdoor places that are not the cabin: a pass (a steep snowy slope, a climb in single file) and a claim (a mine
    /// entrance timbered into the hill, a sluice, a claim stake with a red flag). Ground and sky are drawn here.
    public static func outdoors(_ p: PlaceSpec, _ m: inout [Mark], _ a: inout [String: CGPoint], _ placed: inout [PlacedFeature]) {
        let feats = p.features
        m.append(M(rectP(-200, -1000, 2600, horizon + 1000), fill: skyInk(p), stroke: nil, layer: 0, sortY: -1e6))
        m.append(M(rectP(-200, horizon, 2600, 1000), fill: p.ground == "snow" ? .paper : (p.ground == "earth" ? .ochre : (p.time == "night" ? .nightGrass : .green)), stroke: nil, layer: 0, sortY: -1e6))
        if feats.contains("plot") { a["plot"] = CGPoint(x: 1000, y: horizon); a["door"] = CGPoint(x: 1000, y: horizon) }
        if feats.contains("peaks") { let s = m.count; peaks(&m, snow: p.ground == "snow"); measure("peaks", m, from: s, support: horizon, &placed) }
        if feats.contains("slope") {
            // the pass: the slope rises from the left to the top right; the climbers stand on its top edge
            let s = m.count
            piece("slope", at: CGPoint(x: -200, y: horizon), p, &m, &a)
            measure("slope", m, from: s, support: horizon, &placed)
            for k in 0..<5 {
                let x = CGFloat(100 + k * 260)
                a["path-\(k)"] = CGPoint(x: x, y: slopeY(x))
            }
        }
        if feats.contains("mine") {
            // the mine: a hill with a timbered entrance
            let s = m.count
            piece("mine", at: CGPoint(x: 900, y: horizon), p, &m, &a)
            measure("mine", m, from: s, support: horizon, &placed)
        }
        if feats.contains("sluice") {
            let s = m.count
            piece("sluice", at: CGPoint(x: 1480, y: horizon), p, &m, &a)
            measure("sluice", m, from: s, support: horizon, &placed)
        }
        if feats.contains("stake") {
            // the claim stake: a post with a red flag, the one red accent of the claim
            let s = m.count
            piece("stake", at: CGPoint(x: 1990, y: horizon), p, &m, &a)
            measure("stake", m, from: s, support: horizon, &placed)
        }
        a["edge"] = CGPoint(x: 260, y: horizon)
    }

    /// The height of the pass slope's top edge at x (the line from (-200, 1260) to (700, 1000) to (1500, 520)).
    public static func slopeY(_ x: CGFloat) -> CGFloat {
        if x < 700 { return 1260 + (x + 200) * (1000 - 1260) / 900 }
        return 1000 + (x - 700) * (520 - 1000) / 800
    }

    // MARK: weather

    public static func weather(_ p: PlaceSpec, _ m: inout [Mark], snowT: Double = 0.5) {
        switch p.weather {
        case "snow":
            m.append(contentsOf: Snow.marks(t: snowT, rect: CGRect(x: -200, y: -1000, width: 2600, height: 2400), seed: 17, count: 170))
        case "storm":
            // dense snowflakes blown to the left: each has a short trail up and to the right, so the snow reads as slanting
            var s: UInt64 = 0x9E3779B97F4A7C15
            for _ in 0..<200 {
                s = s &* 6364136223846793005 &+ 1442695040888963407
                let x = -200 + CGFloat((s >> 33) % 2600), y = -1000 + CGFloat((s >> 13) % 2400)
                m.append(M(polyP([CGPoint(x: x, y: y), CGPoint(x: x + 22, y: y - 40)], closed: false), fill: nil, stroke: .plum, layer: 9, sortY: 1e5, line: 1))
                snowflake(&m, CGPoint(x: x, y: y), size: 9, layer: 9)
            }
        default:
            break
        }
    }

    // MARK: parts

    /// Horizontal round-ended logs, one per course, from x0 to x1 between top and bottom; cut ends show as rings.
    public static func logWall(_ m: inout [Mark], x0: CGFloat, x1: CGFloat, top: CGFloat, bottom: CGFloat, sy: CGFloat) {
        var y = bottom                       // the lowest course stands on the bottom line
        while y - 46 >= top - 1 {
            let r = CGRect(x: x0, y: y - 46, width: x1 - x0, height: 46)
            m.append(M(CGPath(roundedRect: r, cornerWidth: 22, cornerHeight: 22, transform: nil), fill: .ochre, layer: 4, sortY: sy))
            m.append(M(CGPath(ellipseIn: CGRect(x: x0 - 6, y: y - 40, width: 22, height: 22), transform: nil), fill: .paper, layer: 4, sortY: sy))
            y -= 46
        }
    }

    /// Drifts as low mounds: a dome on the ground line with a plum top line.
    public static func drifts(_ m: inout [Mark], snow: Bool) {
        // the bundled recipe "drifts": four mounds, drawn only on snow
        m.append(contentsOf: RecipeDraw.draw(RecipePiece(recipe: "drifts", base: CGPoint(x: 0, y: horizon)),
                                             RecipeContext(values: ["ground": snow ? "snow" : "none"])).marks)
    }

    /// A dome from (x0, horizon) to (x0 + w, horizon), peaking h above the ground line.
    public static func mound(_ x0: CGFloat, _ w: CGFloat, _ h: CGFloat) -> CGPath {
        let p = CGMutablePath()
        p.move(to: CGPoint(x: x0, y: horizon))
        p.addQuadCurve(to: CGPoint(x: x0 + w, y: horizon), control: CGPoint(x: x0 + w / 2, y: horizon - 2 * h))
        p.closeSubpath()
        return p
    }

    public static func peaks(_ m: inout [Mark], snow: Bool) {
        // the bundled recipe "peaks": two peaks, each with a snow cap when the ground is snow
        m.append(contentsOf: RecipeDraw.draw(RecipePiece(recipe: "peaks", base: CGPoint(x: 0, y: horizon)),
                                             RecipeContext(values: ["ground": snow ? "snow" : "none"])).marks)
    }

    /// A three-arm snowflake (the Phase 4b asterisk, in paper with a plum hairline).
    public static func snowflake(_ m: inout [Mark], _ c: CGPoint, size s: CGFloat, layer: Int) {
        for k in 0..<3 {
            let a = CGFloat(k) * .pi / 3
            let dx = cos(a) * s, dy = sin(a) * s
            m.append(M(polyP([CGPoint(x: c.x - dx, y: c.y - dy), CGPoint(x: c.x + dx, y: c.y + dy)], closed: false), fill: nil, stroke: .plum, layer: layer, sortY: 1e5, line: 1.2))
        }
    }

    /// The ground check: each feature's measured bottom against the line it rests on; floating ones are listed.
    public static func groundCheck(_ placed: [PlacedFeature]) -> [String] {
        placed.map { f in
            f.floats ? "FLOATS \(f.name) at x \(Int(f.x)): drawn bottom \(Int(f.baseY)), support \(Int(f.supportY))"
                     : "ok \(f.name) at x \(Int(f.x)): drawn bottom \(Int(f.baseY)) on \(Int(f.supportY))"
        }
    }
}
