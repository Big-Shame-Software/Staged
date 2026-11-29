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
    public static let knownVerbs = ["walk", "enter", "sit", "eat", "stand", "use", "take", "give", "fight", "build", "wag"]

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
        let top: CGFloat = 1250, edge: CGFloat = 1280
        m.append(M(polyP([CGPoint(x: 700, y: horizon), CGPoint(x: 760, y: top), CGPoint(x: edge, y: top),
                          CGPoint(x: 1200, y: 1420), CGPoint(x: 1260, y: horizon)]), fill: .grey, layer: 2, sortY: horizon))
        if feats.contains("cliff-edge") {
            // the drop: two posts run at an angle from under the logs down to the cliff face; sky under the overhang
            let s = m.count
            m.append(M(polyP([CGPoint(x: 1440, y: top), CGPoint(x: 1233, y: 1350)], closed: false), fill: nil, stroke: .plum, layer: 3, sortY: 1400, line: 2.4))
            m.append(M(polyP([CGPoint(x: 1520, y: top), CGPoint(x: 1205, y: 1410)], closed: false), fill: nil, stroke: .plum, layer: 3, sortY: 1400, line: 2.4))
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
        m.append(M(polyP([CGPoint(x: cx0 - 40, y: wallTop), CGPoint(x: 1280, y: 640), CGPoint(x: cx1 + 40, y: wallTop)]), fill: .grey, layer: 5, sortY: 900))
        if snow {
            m.append(M(polyP([CGPoint(x: 1148, y: 712), CGPoint(x: 1280, y: 640), CGPoint(x: 1412, y: 712)]), fill: .paper, layer: 6, sortY: 905))
        }
        measure("roof", m, from: s1, support: wallTop, &placed)
        if feats.contains("door") {
            let s = m.count
            m.append(M(rectP(1080, 1040, 80, top - 1040), fill: .wood, layer: 7, sortY: 1400))
            a["door"] = CGPoint(x: 1120, y: top)
            measure("door", m, from: s, support: top, &placed)
        }
        if feats.contains("window") {
            let s = m.count
            m.append(M(rectP(1360, 960, 90, 84), fill: p.time == "night" ? .lit : .paper, layer: 7, sortY: 1400))
            m.append(M(rectP(1360, 960, 90, 84), fill: nil, layer: 7, sortY: 1400))
            a["window"] = CGPoint(x: 1405, y: 1002)
            measure("window", m, from: s, support: 1044, &placed)
        }
        if feats.contains("drifts") { let s = m.count; drifts(&m, snow: snow); measure("drifts", m, from: s, support: horizon, &placed) }
        a["cabin-floor"] = CGPoint(x: 1280, y: top)
        a["cliff-top"] = CGPoint(x: 790, y: top)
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
        let seatTop = horizon - 0.27 * h                      // stool seat at 0.27
        let stoveH = 0.6 * h                                  // stove body at 0.6
        let doorH = 1.25 * h                                  // door at 1.25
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
                let cx: CGFloat = 330
                let bodyTop = horizon - stoveH
                // pot-bellied: a round body, taller than it is wide, with short legs
                m.append(M(CGPath(ellipseIn: CGRect(x: cx - 23, y: bodyTop, width: 46, height: stoveH - 8), transform: nil), fill: .plum, layer: 4, sortY: horizon))
                m.append(M(rectP(cx - 26, bodyTop - 14, 52, 16), fill: .plum, layer: 4, sortY: horizon))
                for lx in [cx - 18, cx + 6] { m.append(M(rectP(lx, horizon - 8, 12, 8), fill: .plum, layer: 4, sortY: horizon)) }
                m.append(M(rectP(cx - 22, bodyTop + 0.55 * stoveH, 44, 0.3 * stoveH), fill: .ochre, layer: 5, sortY: horizon))
                m.append(M(rectP(cx - 7, -1000, 14, bodyTop - 14 + 1000), fill: .plum, stroke: nil, layer: 4, sortY: 1000))
                a["stove"] = CGPoint(x: cx, y: horizon)
                measure("stove", m, from: s, support: horizon, &placed)
            case "table":
                // rule: a small table at the centre of the floor, its top at 0.45 of a standing man
                let x0: CGFloat = 1000, x1: CGFloat = 1300
                m.append(M(rectP(x0, tableTop, x1 - x0, 14), fill: .ochre, layer: 4, sortY: tableTop + 14))
                m.append(M(rectP(x0 + 20, tableTop + 14, 20, horizon - tableTop - 14), fill: .plum, layer: 4, sortY: tableTop + 14))
                m.append(M(rectP(x1 - 40, tableTop + 14, 20, horizon - tableTop - 14), fill: .plum, layer: 4, sortY: tableTop + 14))
                a["table"] = CGPoint(x: (x0 + x1) / 2, y: horizon)
                a["table-top"] = CGPoint(x: (x0 + x1) / 2, y: tableTop)
                a["boot-plate"] = CGPoint(x: x0 + 40, y: tableTop)       // in front of the man at the left end
                a["fork-at"] = CGPoint(x: x0 + 80, y: tableTop)
                a["roll-at"] = CGPoint(x: x0 + 150, y: tableTop)
                measure("table", m, from: s, support: horizon, &placed)
            case "stool":
                // rule: tucked at a table end, one each side; the seat at 0.27 of a standing man
                stoolCount += 1
                let sx: CGFloat = stoolCount == 1 ? 930 : 1260
                m.append(M(rectP(sx, seatTop, 90, 14), fill: .ochre, layer: 4, sortY: seatTop + 14))
                m.append(M(rectP(sx + 8, seatTop + 14, 14, horizon - seatTop - 14), fill: .plum, layer: 4, sortY: seatTop + 14))
                m.append(M(rectP(sx + 68, seatTop + 14, 14, horizon - seatTop - 14), fill: .plum, layer: 4, sortY: seatTop + 14))
                let key = stoolCount == 1 ? "stool" : "stool-2"
                a[key] = CGPoint(x: sx + 45, y: horizon)
                measure(key, m, from: s, support: horizon, &placed)
            case "window":
                // rule: high on the back wall, above the table, snow showing outside: the only snow indoors, besides a door wedge
                let x: CGFloat = 1300, y: CGFloat = 560, w: CGFloat = 320, hh: CGFloat = 340
                // at night the pane shows the dark outside; the snow still falls in it
                m.append(M(rectP(x, y, w, hh), fill: p.time == "night" ? .nightSky : .paper, layer: 5, sortY: 1400))
                if p.time == "night" {
                    // stars in the night pane: a few small dots from a fixed seed, so every frame of the reel agrees
                    var k2: UInt64 = 0x57A25
                    for _ in 0..<14 {
                        k2 = k2 &* 6364136223846793005 &+ 1442695040888963407
                        let sx = x + 20 + CGFloat((k2 >> 33) % UInt64(w - 40))
                        let sy = y + 20 + CGFloat((k2 >> 13) % UInt64(hh - 40))
                        m.append(M(ovalP(sx, sy, 3.5, 3.5), fill: .paper, stroke: nil, layer: 5, sortY: 1400))
                    }
                }
                m.append(M(rectP(x, y, w, hh), fill: nil, layer: 5, sortY: 1400))
                m.append(M(polyP([CGPoint(x: x + w / 2, y: y), CGPoint(x: x + w / 2, y: y + hh)], closed: false), fill: nil, layer: 5, sortY: 1400))
                for k in 0..<7 { snowflake(&m, CGPoint(x: x + 30 + CGFloat(k) * 40, y: y + 40 + CGFloat((k * 97) % 230)), size: 14, layer: 6) }
                a["window"] = CGPoint(x: x + w / 2, y: y + hh)
                measure("window", m, from: s, support: y + hh, &placed)
            case "door":
                // rule: on the right-hand wall, standing on the floor, at 1.25 of a standing man; open or shut
                let x: CGFloat = 1820, y = horizon - doorH
                if doorOpen {
                    m.append(M(rectP(x, y, 150, doorH), fill: .plum, layer: 4, sortY: horizon))             // the opening
                    m.append(M(rectP(x, y, 40, doorH), fill: .wood, layer: 4, sortY: horizon + 1))         // the door, swung in
                    m.append(M(rectP(x, y, 40, doorH), fill: nil, layer: 4, sortY: horizon + 1))
                    a["door"] = CGPoint(x: x + 60, y: horizon)
                } else {
                    m.append(M(rectP(x, y, 150, doorH), fill: .wood, layer: 4, sortY: horizon))
                    m.append(M(rectP(x, y, 150, doorH), fill: nil, layer: 4, sortY: horizon))
                    m.append(M(polyP([CGPoint(x: x + 120, y: horizon - 0.5 * doorH), CGPoint(x: x + 120, y: horizon - 0.45 * doorH)], closed: false), fill: nil, layer: 4, sortY: horizon))
                    a["door"] = CGPoint(x: x + 75, y: horizon)
                }
                measure("door", m, from: s, support: horizon, &placed)
            case "bar":
                // rule: a counter along the back wall, standing on the floor, with posts at both ends
                m.append(M(rectP(1450, 1380, 600, 40), fill: .ochre, layer: 4, sortY: 1420))
                m.append(M(rectP(1470, 1420, 18, horizon - 1420), fill: .plum, layer: 4, sortY: 1420))
                m.append(M(rectP(2012, 1420, 18, horizon - 1420), fill: .plum, layer: 4, sortY: 1420))
                a["bar"] = CGPoint(x: 1750, y: horizon)
                measure("bar", m, from: s, support: horizon, &placed)
            case "dance-floor":
                // rule: a pale floor patch on the floor line, the dancers stand on it
                m.append(M(rectP(600, horizon, 900, 46), fill: .paper, layer: 2, sortY: horizon + 1))
                a["dance-floor"] = CGPoint(x: 1050, y: horizon)
                a["dance-1"] = CGPoint(x: 760, y: horizon); a["dance-2"] = CGPoint(x: 960, y: horizon); a["dance-3"] = CGPoint(x: 1240, y: horizon)
                measure("dance floor", m, from: s, support: horizon + 46, &placed)
            case "bowl", "cheese", "fiddle", "note":
                // rule: a small thing on the table top, at the table's left end; each is one small shape
                let x: CGFloat = 1040, y = tableTop
                switch f {
                case "bowl":   m.append(M(CGPath(ellipseIn: CGRect(x: x - 22, y: y - 14, width: 44, height: 16), transform: nil), fill: .paper, layer: 5, sortY: y))
                case "cheese": m.append(M(polyP([CGPoint(x: x - 20, y: y), CGPoint(x: x + 20, y: y), CGPoint(x: x + 20, y: y - 16)]), fill: .ochre, layer: 5, sortY: y))
                case "fiddle": m.append(M(CGPath(ellipseIn: CGRect(x: x - 16, y: y - 22, width: 32, height: 22), transform: nil), fill: .ochre, layer: 5, sortY: y))
                default:       m.append(M(rectP(x - 14, y - 16, 28, 16), fill: .paper, layer: 5, sortY: y))
                }
                measure(f, m, from: s, support: tableTop, &placed)
            case "cupboard":
                // rule: a tall cupboard on the back wall, on the floor, to the right of the stove
                m.append(M(rectP(1600, horizon - 1.3 * h, 180, 1.3 * h), fill: .plum, layer: 4, sortY: horizon))
                m.append(M(polyP([CGPoint(x: 1690, y: horizon - 1.3 * h), CGPoint(x: 1690, y: horizon)], closed: false), fill: nil, stroke: .ochre, layer: 5, sortY: horizon, line: 2))
                measure("cupboard", m, from: s, support: horizon, &placed)
            case "shelf":
                // rule: a plank shelf on the back wall, high on the left, with two small things on it
                let y = horizon - 1.2 * h
                m.append(M(rectP(60, y, 300, 12), fill: .ochre, layer: 5, sortY: y))
                m.append(M(rectP(90, y - 20, 22, 20), fill: .paper, layer: 5, sortY: y))
                m.append(M(rectP(240, y - 26, 26, 26), fill: .red, layer: 5, sortY: y))
                measure("shelf", m, from: s, support: y + 12, &placed)
            case "stairs":
                // rule: a flight of steps on the right, rising from the floor, stepped rectangles
                for k in 0..<6 {
                    let top = horizon - CGFloat(k + 1) * 42
                    m.append(M(rectP(1700 + CGFloat(k) * 40, top, 40 + 0, horizon - top), fill: .wood, layer: 4, sortY: horizon))
                }
                measure("stairs", m, from: s, support: horizon, &placed)
            case "clock":
                // rule: on the back wall, above the bar: a round face with two hands
                m.append(M(CGPath(ellipseIn: CGRect(x: 1080, y: 520, width: 90, height: 90), transform: nil), fill: .paper, layer: 5, sortY: 1400))
                m.append(M(polyP([CGPoint(x: 1125, y: 565), CGPoint(x: 1125, y: 536)], closed: false), fill: nil, stroke: .plum, layer: 5, sortY: 1400, line: 2))
                m.append(M(polyP([CGPoint(x: 1125, y: 565), CGPoint(x: 1146, y: 575)], closed: false), fill: nil, stroke: .plum, layer: 5, sortY: 1400, line: 2))
                measure("clock", m, from: s, support: 610, &placed)
            case "lamp":
                // rule: on the table top, the level's one red accent, at the table's right end
                let x: CGFloat = 1200
                m.append(M(rectP(x - 6, tableTop - 34, 12, 34), fill: .plum, layer: 5, sortY: tableTop))
                m.append(M(ovalP(x, tableTop - 42, 18, 14), fill: .red, layer: 5, sortY: tableTop, accent: true))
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
            m.append(M(polyP([CGPoint(x: -200, y: horizon), CGPoint(x: -200, y: 1260), CGPoint(x: 700, y: 1000), CGPoint(x: 1500, y: 520),
                              CGPoint(x: 2200, y: 380), CGPoint(x: 2200, y: horizon)]), fill: .paper, layer: 2, sortY: horizon))
            measure("slope", m, from: s, support: horizon, &placed)
            for k in 0..<5 {
                let x = CGFloat(100 + k * 260)
                a["path-\(k)"] = CGPoint(x: x, y: slopeY(x))
            }
        }
        if feats.contains("mine") {
            // the mine: a hill with a timbered entrance
            let s = m.count
            m.append(M(polyP([CGPoint(x: 900, y: horizon), CGPoint(x: 1000, y: 760), CGPoint(x: 1500, y: 640), CGPoint(x: 1900, y: 780), CGPoint(x: 2100, y: horizon)]), fill: .grey, layer: 2, sortY: horizon))
            m.append(M(rectP(1220, 1190, 160, horizon - 1190), fill: .plum, layer: 3, sortY: horizon))
            m.append(M(rectP(1200, 1190, 20, horizon - 1190), fill: .ochre, layer: 4, sortY: horizon))
            m.append(M(rectP(1380, 1190, 20, horizon - 1190), fill: .ochre, layer: 4, sortY: horizon))
            m.append(M(rectP(1190, 1168, 220, 24), fill: .ochre, layer: 4, sortY: horizon))
            measure("mine", m, from: s, support: horizon, &placed)
            a["mine-door"] = CGPoint(x: 1300, y: horizon)
        }
        if feats.contains("sluice") {
            let s = m.count
            m.append(M(rectP(1480, 1560, 420, 30), fill: .ochre, layer: 4, sortY: 1590))
            m.append(M(rectP(1490, 1590, 14, horizon - 1590), fill: .plum, layer: 4, sortY: 1590))
            m.append(M(rectP(1870, 1590, 14, horizon - 1590), fill: .plum, layer: 4, sortY: 1590))
            measure("sluice", m, from: s, support: horizon, &placed)
            a["sluice"] = CGPoint(x: 1700, y: horizon)
        }
        if feats.contains("stake") {
            // the claim stake: a post with a red flag, the one red accent of the claim
            let s = m.count
            m.append(M(rectP(1990, 1180, 12, horizon - 1180), fill: .plum, layer: 4, sortY: horizon))
            m.append(M(polyP([CGPoint(x: 2002, y: 1180), CGPoint(x: 2060, y: 1200), CGPoint(x: 2002, y: 1222)]), fill: .red, layer: 5, sortY: 1200, accent: true))
            measure("stake", m, from: s, support: horizon, &placed)
            a["stake"] = CGPoint(x: 1996, y: horizon)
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
        guard snow else { return }
        for (x, w, h) in [(180.0, 260.0, 44.0), (520.0, 180.0, 30.0), (1700.0, 240.0, 40.0), (2050.0, 200.0, 32.0)] {
            m.append(M(mound(CGFloat(x), CGFloat(w), CGFloat(h)), fill: .paper, layer: 2, sortY: horizon + 10))
        }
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
        for (x0, x1, x2, top) in [(-200.0, 380.0, 700.0, 980.0), (1500.0, 1900.0, 2300.0, 860.0)] {
            m.append(M(polyP([CGPoint(x: CGFloat(x0), y: horizon), CGPoint(x: CGFloat(x1), y: CGFloat(top)), CGPoint(x: CGFloat(x2), y: horizon)]), fill: .grey, layer: 1, sortY: 1000))
            if snow {
                let mid = CGFloat(x1), cap: CGFloat = CGFloat(top) + 90
                m.append(M(polyP([CGPoint(x: mid - 150, y: cap), CGPoint(x: mid, y: CGFloat(top)), CGPoint(x: mid + 150, y: cap)]), fill: .paper, layer: 2, sortY: 1000))
            }
        }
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
