import CoreGraphics
import Foundation

// House-style recipes (format house-recipe/1, D-0027): one drawing from HouseStyle's catalogue, read as HouseStyle
// writes it, with no conversion to Staged's own recipe/1. A drawing is a list of pieces (SVG paths in a 100 by 100
// box) and build steps that place them on a 1000 by 1000 canvas standing on the ground line. This file reads them;
// HouseRecipeDraw.swift draws them. The loader is strict: an unknown format, a missing field, an unknown piece or
// colour, a bad path or a number that isn't finite is an error, never a guess.

public enum HouseRecipeError: Error, Equatable, CustomStringConvertible {
    case notJSON
    case unknownFormat(String?)
    case missing(String)
    case bad(String)
    case tooBig(String)

    public var description: String {
        switch self {
        case .notJSON: return "not a JSON object"
        case .unknownFormat(let f): return "unknown format \(f.map { "\"\($0)\"" } ?? "(none)"); this reads house-recipe/1"
        case .missing(let k): return "missing \(k)"
        case .bad(let k): return "bad \(k)"
        case .tooBig(let k): return "too many \(k)"
        }
    }
}

/// The colour a placed piece is drawn in: the drawing's `body_colour` (`body` and `accent` alike), or `black` (#222).
public enum HouseColour: String, Equatable { case body, accent, black }

/// A house colour as 8-bit RGB, with HouseStyle's own darkening (each channel times `f`, rounded down).
public struct HouseRGB: Equatable, Hashable {
    public var r, g, b: Int
    public init(r: Int, g: Int, b: Int) { self.r = r; self.g = g; self.b = b }
    public static let ink = HouseRGB(r: 0x22, g: 0x22, b: 0x22)

    /// `#rrggbb`; nil for anything else.
    public init?(hex: String) {
        let h = hex.hasPrefix("#") ? String(hex.dropFirst()) : ""
        guard h.count == 6, h.allSatisfy(\.isHexDigit), let v = Int(h, radix: 16) else { return nil }
        r = v >> 16 & 0xff; g = v >> 8 & 0xff; b = v & 0xff
    }
    public func darker(_ f: Double) -> HouseRGB {
        HouseRGB(r: Int(Double(r) * f), g: Int(Double(g) * f), b: Int(Double(b) * f))
    }
    public var cgColor: CGColor {
        CGColor(srgbRed: CGFloat(r) / 255, green: CGFloat(g) / 255, blue: CGFloat(b) / 255, alpha: 1)
    }
}

/// One flat mark: an SVG path in a 100 by 100 box, filled or stroked `strokeWidth` box units wide.
public struct HousePiece {
    public let id: String
    public let name: String
    public let pathData: String
    public let path: CGPath
    public let fill: Bool
    public let strokeWidth: CGFloat
    /// The part of the box the path covers, as render.py measures it (HouseRecipeDraw.pathBox), worked out once.
    public let box: CGRect

    public init(id: String, name: String, pathData: String, fill: Bool, strokeWidth: CGFloat) throws {
        self.id = id; self.name = name; self.pathData = pathData; self.fill = fill; self.strokeWidth = strokeWidth
        path = try SVGPath.parse(pathData)
        box = HouseRecipeDraw.pathBox(pathData, fill: fill, strokeWidth: strokeWidth)
    }
}

/// A piece placed on the canvas: its 100 by 100 box scaled to `w` by `h`, turned `rotate` degrees about the box's
/// centre, with the box's top-left at (`x`, `y`).
public struct HousePlacement {
    public let piece: String
    public let x, y, w, h, rotate: CGFloat
    public let colour: HouseColour
    public let part: String
    public let pivot: CGPoint

    public init(piece: String, x: CGFloat, y: CGFloat, w: CGFloat, h: CGFloat, rotate: CGFloat, colour: HouseColour,
                part: String, pivot: CGPoint) {
        self.piece = piece; self.x = x; self.y = y; self.w = w; self.h = h; self.rotate = rotate
        self.colour = colour; self.part = part; self.pivot = pivot
    }

    /// Box units to canvas units, as SVG's `translate(x,y) rotate(r, w/2, h/2) scale(w/100, h/100)`.
    public var transform: CGAffineTransform {
        CGAffineTransform(translationX: x + w / 2, y: y + h / 2)
            .rotated(by: rotate * .pi / 180)
            .translatedBy(x: -w / 2, y: -h / 2)
            .scaledBy(x: w / 100, y: h / 100)
    }
}

/// A build step (`variant` false) or a variant step, drawn only when its `label` (LIT, FIRE, GLOW…) is asked for.
public struct HouseStep {
    public let variant: Bool
    public let label: String
    public let add: [HousePlacement]

    public init(variant: Bool, label: String, add: [HousePlacement]) { self.variant = variant; self.label = label; self.add = add }
}

/// A person's house head (HouseHead draws it): the skin (`skin1` to `skin5`), the top shape (one of
/// `HouseHead.tops`), a moustache, a child's bigger head, a colour for a fedora or crown, and heads of its own for
/// some variants (an extra in a hat, HouseStyle D-0063), each already merged over this one.
public struct HouseHeadSpec: Equatable {
    public var skin: String
    public var top: String
    public var moustache: Bool
    public var child: Bool
    public var colour: HouseRGB?
    /// `"hair": "grey"`: the hair and moustache in `HouseHead.grey`; hats stay the house black (HouseStyle D-0145, D-0066).
    public var greyHair: Bool
    /// `"scar": true`: a scar across the temple, away from the gaze (HouseStyle D-0145, D-0066).
    public var scar: Bool
    /// `"beard": "short"` or `"full"`: a beard in the hair's ink, on any head (HouseStyle D-0160, D-0083).
    public var beard: String?
    /// `"own": {...}`: a principal's own head shapes, drawn when `top` is `"own"` (HouseStyle D-0160, D-0083).
    public var own: HouseOwnHead?
    public var variants: [String: HouseHeadSpec]

    public init(skin: String = "skin2", top: String = "short", moustache: Bool = false, child: Bool = false,
                colour: HouseRGB? = nil, greyHair: Bool = false, scar: Bool = false, beard: String? = nil,
                own: HouseOwnHead? = nil, variants: [String: HouseHeadSpec] = [:]) {
        self.skin = skin; self.top = top; self.moustache = moustache; self.child = child
        self.colour = colour; self.greyHair = greyHair; self.scar = scar; self.beard = beard; self.own = own
        self.variants = variants
    }

    /// The head to draw when `shown` variants are drawn: the first of them with a head of its own, else this one.
    public func resolved(variants shown: [String]) -> HouseHeadSpec {
        shown.lazy.compactMap { self.variants[$0] }.first ?? self
    }

    /// This head with some fields changed (a scene's own head for one item, over the drawing's), read strictly.
    public func merging(json d: [String: Any]) throws -> HouseHeadSpec {
        var base: [String: Any] = ["skin": skin, "top": top, "moustache": moustache, "child": child]
        if let c = colour { base["colour"] = String(format: "#%02x%02x%02x", c.r, c.g, c.b) }
        if greyHair { base["hair"] = "grey" }
        if scar { base["scar"] = true }
        if let b = beard { base["beard"] = b }
        if let o = own { base["own"] = o.json }
        var out = try HouseHeadSpec(json: d, over: base, at: "head")
        out.variants = variants
        return out
    }

    /// Reads a `house_head` object strictly; `over` is the head a variant's entry is merged onto.
    init(json d: [String: Any], over base: [String: Any] = [:], at k: String = "house_head") throws {
        let m = base.merging(d) { $1 }
        func flag(_ f: String) throws -> Bool {
            guard let v = m[f] else { return false }
            guard let b = v as? Bool, isBool(v) else { throw HouseRecipeError.bad("\(k) \(f)") }
            return b
        }
        skin = (m["skin"] as? String) ?? "skin2"
        guard HouseRecipeDraw.skins[skin] != nil else { throw HouseRecipeError.bad("\(k) skin") }
        top = (m["top"] as? String) ?? "short"
        guard HouseHead.tops.contains(top) || top == HouseHead.own else { throw HouseRecipeError.bad("\(k) top") }
        moustache = try flag("moustache"); child = try flag("child"); scar = try flag("scar")
        if let h = m["hair"] {
            guard let g = h as? String, g == "grey" else { throw HouseRecipeError.bad("\(k) hair (only \"grey\")") }
            greyHair = true
        } else { greyHair = false }
        if let c = m["colour"] {
            guard let h = c as? String, let rgb = HouseRGB(hex: h) else { throw HouseRecipeError.bad("\(k) colour") }
            colour = rgb
        } else { colour = nil }
        if let b = m["beard"], !(b is NSNull) {
            guard let s = b as? String, HouseHead.beards[s] != nil else { throw HouseRecipeError.bad("\(k) beard (\"short\" or \"full\")") }
            beard = s
        } else { beard = nil }
        own = try m["own"].map { try HouseOwnHead(json: $0, at: "\(k) own") }
        if top == HouseHead.own {
            guard let o = own else { throw HouseRecipeError.bad("\(k) own (a top of \"own\" needs an own block with shapes)") }
            if colour == nil, o.shapes.contains(where: { $0.ink == "colour" }) {
                throw HouseRecipeError.bad("\(k) own (the colour ink needs the head's own \"colour\": \"#rrggbb\")")
            }
        }
        var vs: [String: HouseHeadSpec] = [:]
        if base.isEmpty, let v = d["variants"] {
            guard let vd = v as? [String: Any] else { throw HouseRecipeError.bad("\(k) variants") }
            var plain = d; plain["variants"] = nil
            for (label, o) in vd {
                guard let od = o as? [String: Any] else { throw HouseRecipeError.bad("\(k) variants \(label)") }
                vs[label] = try HouseHeadSpec(json: od, over: plain, at: "\(k) variants \(label)")
            }
        }
        variants = vs
    }
}

/// A vehicle's `vehicle` block (FORMAT-2 §15.1, M3, D-0055): which way the drawing faces, the named windows where
/// riders' heads show (canvas boxes, top-left first, y down), the driver's window, and the door point where people
/// step off and on. Every field is optional; `HouseVehicleSpec.plain` is a drawing with no block.
public struct HouseVehicleSpec: Equatable {
    public static let maxWindows = 20
    /// True when the drawing faces left; the default faces right.
    public var facesLeft = false
    /// The windows, front-most first (by their middles, toward `faces`).
    public var windows: [(name: String, box: CGRect)] = []
    public var driver: String? = nil
    public var door: CGPoint? = nil

    public static let plain = HouseVehicleSpec()
    public init() {}

    public static func == (a: HouseVehicleSpec, b: HouseVehicleSpec) -> Bool {
        a.facesLeft == b.facesLeft && a.driver == b.driver && a.door == b.door
            && a.windows.map(\.name) == b.windows.map(\.name) && a.windows.map(\.box) == b.windows.map(\.box)
    }

    /// Reads a `vehicle` block strictly: an unknown key, a bad box or point, or a driver that names no window is an error.
    init(json d: [String: Any]) throws {
        for k in d.keys where !["faces", "windows", "driver", "door"].contains(k) { throw HouseRecipeError.bad("vehicle \(k)") }
        if let f = d["faces"] {
            guard let s = f as? String, ["left", "right"].contains(s) else { throw HouseRecipeError.bad("vehicle faces") }
            facesLeft = s == "left"
        }
        if let w = d["windows"] {
            guard let wd = w as? [String: Any], wd.count <= Self.maxWindows else { throw HouseRecipeError.bad("vehicle windows") }
            var out: [(name: String, box: CGRect)] = []
            for (name, v) in wd {
                guard !name.isEmpty, let a = v as? [Any], a.count == 4 else { throw HouseRecipeError.bad("vehicle window \(name)") }
                let n = try a.map { try number($0, "vehicle window \(name)") }
                guard n[2] > 0, n[3] > 0 else { throw HouseRecipeError.bad("vehicle window \(name) size") }
                out.append((name, CGRect(x: n[0], y: n[1], width: n[2], height: n[3])))
            }
            let left = facesLeft
            windows = out.sorted { a, b in
                a.box.midX != b.box.midX ? (left ? a.box.midX < b.box.midX : a.box.midX > b.box.midX) : a.name < b.name
            }
        }
        if let dv = d["driver"] {
            guard let s = dv as? String, windows.contains(where: { $0.name == s }) else { throw HouseRecipeError.bad("vehicle driver") }
            driver = s
        }
        if let p = d["door"] {
            guard let a = p as? [Any], a.count == 2 else { throw HouseRecipeError.bad("vehicle door") }
            door = CGPoint(x: try number(a[0], "vehicle door"), y: try number(a[1], "vehicle door"))
        }
    }

    /// The driver's window: the one named, else the front-most; nil with no windows.
    public var driverWindow: String? { driver ?? windows.first?.name }
}

/// One seat point (FORMAT-2 §20.1, SEAT-S): where a sitter's hip goes (`at`, canvas units, y the seat's top), which way
/// they face as drawn, the line their feet rest on, and whether they sit inside the piece (its front hides their legs).
public struct HouseSeat: Equatable {
    public static let maxSeats = 8
    public var at: CGPoint
    /// True when the sitter faces left as drawn; the default faces right.
    public var facesLeft = false
    /// The canvas y the feet rest on; nil: the drawing's ground.
    public var feet: CGFloat? = nil
    public var inside = false
    /// True when the `feet` line is a surface to stand on (a throne's step): standing up keeps the feet there (§20.7, SU1).
    public var step = false

    /// Reads a `seats` block strictly (§20.1): 1 to 8 objects of `at`, `face`, `feet`, `inside` and `step`, inside the canvas,
    /// the feet never above the seat. `face: front` waits for a front-facing seated pose (FP1).
    static func seats(json v: Any, canvas: CGSize) throws -> [HouseSeat] {
        guard let list = v as? [Any], (1...maxSeats).contains(list.count) else { throw HouseRecipeError.bad("seats: a list of 1 to \(maxSeats) seats") }
        func coord(_ x: Any?, _ at: String) throws -> CGFloat {
            guard let n = x as? NSNumber, CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite else { throw HouseRecipeError.bad(at) }
            return CGFloat(n.doubleValue)
        }
        return try list.enumerated().map { i, e in
            let at = "seat \(i + 1)"
            guard let d = e as? [String: Any] else { throw HouseRecipeError.bad("\(at): not an object") }
            for k in d.keys.sorted() where !["at", "face", "feet", "inside", "step"].contains(k) { throw HouseRecipeError.bad("\(at) \(k): only at, face, feet, inside and step") }
            guard let a = d["at"] as? [Any], a.count == 2 else { throw HouseRecipeError.bad("\(at) at: two numbers [x, y]") }
            let p = CGPoint(x: try coord(a[0], "\(at) at"), y: try coord(a[1], "\(at) at"))
            guard p.x >= 0, p.x <= canvas.width, p.y >= 0, p.y <= canvas.height else { throw HouseRecipeError.bad("\(at) at: outside the canvas") }
            var s = HouseSeat(at: p)
            if let f = d["face"] {
                if let fs = f as? String, fs == "front" {
                    throw HouseRecipeError.bad("\(at) face: front is not supported yet (it waits for a front-facing seated pose); use left or right")
                }
                guard let fs = f as? String, ["left", "right"].contains(fs) else { throw HouseRecipeError.bad("\(at) face: left or right") }
                s.facesLeft = fs == "left"
            }
            if let fv = d["feet"] {
                let y = try coord(fv, "\(at) feet")
                guard y >= 0, y <= canvas.height else { throw HouseRecipeError.bad("\(at) feet: outside the canvas") }
                guard y >= p.y else { throw HouseRecipeError.bad("\(at) feet: above the seat (a smaller y than at's)") }
                s.feet = y
            }
            if let iv = d["inside"] {
                guard isBool(iv), let b = iv as? Bool else { throw HouseRecipeError.bad("\(at) inside: true or false") }
                s.inside = b
            }
            if let sv = d["step"] {
                guard isBool(sv), let b = sv as? Bool else { throw HouseRecipeError.bad("\(at) step: true or false") }
                guard !b || s.feet != nil else { throw HouseRecipeError.bad("\(at) step: true needs feet (the line to stand on)") }
                s.step = b
            }
            return s
        }
    }
}

public struct HouseRecipe {
    public static let format = "house-recipe/1"
    /// Bounds on a recipe from outside the app, so one can't stall a frame.
    public static let maxPieces = 500, maxPlacements = 4000, maxSteps = 200, maxBytes = 2_000_000
    /// Canvas positions and sizes are at most this far from 0 (the canvas is 1000); a piece is never thicker than its box.
    public static let maxCoordinate: CGFloat = 100_000, maxStrokeWidth: CGFloat = 100

    public let name: String
    public let kind: String
    public let bodyColour: HouseRGB
    public let canvas: CGSize
    public let ground: CGFloat
    public let size: CGSize?
    public let variants: [String]
    public let pieces: [String: HousePiece]
    public let pieceOrder: [String]
    public let steps: [HouseStep]
    public let houseHead: HouseHeadSpec?
    /// The source story's licence and credit, when the drawing carries one (a string, or an object's string values
    /// joined); nil when it has none.
    public let licence: String?
    /// How the drawing moves (`roll`, `fly`, `walk`, `still`), when it says.
    public let movesBy: String?
    /// A vehicle's block (§15.1), read only on `kind: "vehicle"`; nil when it has none.
    public let vehicle: HouseVehicleSpec?
    /// A slope's line (SL1, D-0068): `"slope": { "line": [[x, y], …] }` in canvas units along the surface, top first,
    /// 2 to 16 points. Read on any kind; nil when the drawing has none.
    public let slope: [CGPoint]?
    /// Sign boards (FORMAT-2 §17.1, SG1, D-0072): where a reel's words go. Read on any kind; nil when it has none.
    public let signBoards: [HouseSignBoard]?
    /// Seat points (FORMAT-2 §20.1, SEAT-S): where a `sit on` puts its sitters, numbered from 1 in the order written.
    /// Read on any kind; nil when the drawing has none.
    public let seats: [HouseSeat]?

    public var isVehicle: Bool { kind == "vehicle" }
    /// Whether the drawing can `drive`: a vehicle that rolls, or one that doesn't say how it moves but has wheels.
    public var rolls: Bool {
        guard isVehicle else { return false }
        if let m = movesBy { return m == "roll" }
        return steps.contains { $0.add.contains { HouseRig.wheelParts.contains($0.part) } }
    }
    /// Whether the drawing can `fly` (FORMAT-2 §15.2, M6): a vehicle that says `moves_by: "fly"`, such as Plan 9's saucer.
    public var flies: Bool { isVehicle && movesBy == "fly" }

    /// People (and figures) get the house head in place of their drawn head, face, hair and hat.
    public var isPerson: Bool { kind == "person" || kind == "figure" }

    public init(data: Data) throws {
        guard data.count <= HouseRecipe.maxBytes else { throw HouseRecipeError.tooBig("bytes") }
        guard let o = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw HouseRecipeError.notJSON }
        try self.init(json: o)
    }

    public init(json o: [String: Any]) throws {
        let fmt = o["format"] as? String
        guard fmt == HouseRecipe.format else { throw HouseRecipeError.unknownFormat(fmt) }
        name = try str(o, "name")
        kind = try str(o, "kind")
        guard let bc = HouseRGB(hex: try str(o, "body_colour")) else { throw HouseRecipeError.bad("body_colour") }
        bodyColour = bc
        guard let cv = o["canvas"] as? [Any], cv.count == 2 else { throw HouseRecipeError.missing("canvas") }
        let cw = try number(cv[0], "canvas"), ch = try number(cv[1], "canvas")
        guard cw > 0, ch > 0, cw <= HouseRecipe.maxCoordinate, ch <= HouseRecipe.maxCoordinate else { throw HouseRecipeError.bad("canvas") }
        canvas = CGSize(width: cw, height: ch)
        ground = try number(o["ground"], "ground")
        if let sz = o["size"] {
            guard let d = sz as? [String: Any] else { throw HouseRecipeError.bad("size") }
            size = CGSize(width: try number(d["w"], "size.w"), height: try number(d["h"], "size.h"))
        } else { size = nil }
        guard let vs = o["variants"] as? [String] else { throw HouseRecipeError.missing("variants") }
        variants = vs

        guard let ps = o["pieces"] as? [[String: Any]] else { throw HouseRecipeError.missing("pieces") }
        guard ps.count <= HouseRecipe.maxPieces else { throw HouseRecipeError.tooBig("pieces") }
        var pieces: [String: HousePiece] = [:], order: [String] = []
        for p in ps {
            let id = try str(p, "id")
            guard pieces[id] == nil else { throw HouseRecipeError.bad("piece \(id): the id is used twice") }
            let d = try str(p, "path")
            guard let fill = p["fill"] as? Bool, isBool(p["fill"]) else { throw HouseRecipeError.missing("piece \(id) fill") }
            let sw = try number(p["stroke_width"], "piece \(id) stroke_width")
            guard sw >= 0, sw <= HouseRecipe.maxStrokeWidth else { throw HouseRecipeError.bad("piece \(id) stroke_width") }
            do {
                pieces[id] = try HousePiece(id: id, name: (p["name"] as? String) ?? id, pathData: d, fill: fill, strokeWidth: sw)
            } catch { throw HouseRecipeError.bad("piece \(id) path: \(error)") }
            order.append(id)
        }
        self.pieces = pieces; pieceOrder = order

        guard let ss = o["steps"] as? [[String: Any]] else { throw HouseRecipeError.missing("steps") }
        guard ss.count <= HouseRecipe.maxSteps else { throw HouseRecipeError.tooBig("steps") }
        var steps: [HouseStep] = [], placed = 0
        for (i, s) in ss.enumerated() {
            guard let v = s["variant"] as? Bool, isBool(s["variant"]) else { throw HouseRecipeError.missing("step \(i + 1) variant") }
            guard let label = s["label"] as? String else { throw HouseRecipeError.missing("step \(i + 1) label") }
            guard let adds = s["add"] as? [[String: Any]] else { throw HouseRecipeError.missing("step \(i + 1) add") }
            placed += adds.count
            guard placed <= HouseRecipe.maxPlacements else { throw HouseRecipeError.tooBig("placed pieces") }
            let list = try adds.map { a -> HousePlacement in
                let at = "step \(i + 1) piece"
                let pid = try str(a, "piece")
                guard pieces[pid] != nil else { throw HouseRecipeError.bad("\(at) \(pid): no such piece") }
                guard let c = HouseColour(rawValue: try str(a, "colour")) else { throw HouseRecipeError.bad("\(at) \(pid) colour") }
                guard let pv = a["pivot"] as? [String: Any] else { throw HouseRecipeError.missing("\(at) \(pid) pivot") }
                let w = try number(a["w"], "\(at) w"), h = try number(a["h"], "\(at) h")
                guard w > 0, h > 0 else { throw HouseRecipeError.bad("\(at) \(pid) size") }
                return HousePlacement(piece: pid, x: try number(a["x"], "\(at) x"), y: try number(a["y"], "\(at) y"),
                                      w: w, h: h,
                                      rotate: try number(a["rotate"], "\(at) rotate"), colour: c,
                                      part: try str(a, "part"),
                                      pivot: CGPoint(x: try number(pv["x"], "\(at) pivot"), y: try number(pv["y"], "\(at) pivot")))
            }
            steps.append(HouseStep(variant: v, label: label, add: list))
        }
        self.steps = steps

        if let hh = o["house_head"] {
            guard let d = hh as? [String: Any] else { throw HouseRecipeError.bad("house_head") }
            houseHead = try HouseHeadSpec(json: d)
        } else { houseHead = nil }

        if let l = o["licence"] {
            if let s = l as? String { licence = s.isEmpty ? nil : s }
            else if let d = l as? [String: Any] {
                let j = d.keys.sorted().compactMap { d[$0] as? String }.filter { !$0.isEmpty }.joined(separator: "; ")
                licence = j.isEmpty ? nil : j
            } else { throw HouseRecipeError.bad("licence") }
        } else { licence = nil }

        movesBy = o["moves_by"] as? String
        if kind == "vehicle", let v = o["vehicle"] {
            guard let d = v as? [String: Any] else { throw HouseRecipeError.bad("vehicle") }
            vehicle = try HouseVehicleSpec(json: d)
        } else { vehicle = nil }
        if let sv = o["slope"] {
            // strictly: only `line`, 2 to 16 points of two numbers each
            guard let d = sv as? [String: Any], d.keys.allSatisfy({ $0 == "line" }), let l = d["line"] as? [Any],
                  l.count >= 2, l.count <= HouseCoast.maxPoints else { throw HouseRecipeError.bad("slope") }
            slope = try l.map { e in
                guard let a = e as? [Any], a.count == 2 else { throw HouseRecipeError.bad("slope line") }
                return CGPoint(x: try number(a[0], "slope line"), y: try number(a[1], "slope line"))
            }
        } else { slope = nil }
        let cv2 = canvas
        if let sg = o["sign"] { signBoards = try HouseSign.boards(json: sg, canvas: cv2) } else { signBoards = nil }
        if let sv = o["seats"] { seats = try HouseSeat.seats(json: sv, canvas: cv2) } else { seats = nil }
    }
}

private func str(_ o: [String: Any], _ k: String) throws -> String {
    guard let s = o[k] as? String else { throw HouseRecipeError.missing(k) }
    return s
}

func isBool(_ any: Any?) -> Bool {
    guard let n = any as? NSNumber else { return false }
    return CFGetTypeID(n) == CFBooleanGetTypeID()
}

private func number(_ any: Any?, _ k: String) throws -> CGFloat {
    guard let n = any as? NSNumber else { throw HouseRecipeError.missing(k) }
    guard CFGetTypeID(n) != CFBooleanGetTypeID(), n.doubleValue.isFinite,
          abs(n.doubleValue) <= Double(HouseRecipe.maxCoordinate) else { throw HouseRecipeError.bad(k) }
    return CGFloat(n.doubleValue)
}
