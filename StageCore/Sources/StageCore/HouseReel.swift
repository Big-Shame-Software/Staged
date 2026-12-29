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
    public static let times = ["day", "dawn", "sunset", "night", "storm", "dim", "lit"]
    static let topKeys = ["format", "title", "credit", "needs", "catalogue", "places", "scenes", "opening", "notes", "rights"]
    static let placeKeys = ["frame", "time", "env", "room", "rain", "snowfall"]
    static let sceneKeys = ["id", "title", "place", "time", "camera", "pieces", "actors", "start", "actions", "card", "captions", "shots", "marks"]
    public static let pieceKeys = ["id", "use", "x", "y", "scale", "flip", "variant", "glow", "layer", "on", "sink", "skip", "solid", "lean", "head", "far", "sign"]
    public static let actorKeys = ["use", "scale", "variant", "head", "glow", "layer", "holds", "far", "driver"]
    public static let holdKeys = ["use", "hand", "glow"]
    public static let startKeys = ["on", "x"]
    public static let actionKeys = ["actor", "verb", "to", "seconds", "pose", "facing", "on", "what", "text", "offstage", "say", "caption",
                                    "into", "from", "land", "mark", "down", "riders", "ends", "how", "depth", "surface", "start", "seat"]
    /// A scene's `marks` entry's keys (FORMAT-2 §3.6, D-0058).
    public static let markKeys = ["mark", "actor", "from", "to"]
    /// The most characters of a `rights` notice; the opening card holds this many at a 16:9 view.
    public static let maxNoticeChars = 400
    public static let cameraKeys = ["x", "y", "w", "fit", "pad"]
    /// A `shots` entry's keys (M5: only camera moves, FORMAT-2 §14.2), and a pan's.
    public static let shotKeys = ["at", "pan", "seconds"], panKeys = ["x", "y", "w"]
    /// World units: a grown-up's height, and the least camera width that keeps one at most 30% of the picture's height
    /// (D-0060's rule: the picture is w × 9 / 16 tall).
    public static let grownUp: CGFloat = 115
    public static let leastWidth: CGFloat = grownUp / 0.30 * 16 / 9
    public static let maxScenes = 500, maxItems = 500, maxActions = 5000, maxBytes = 5_000_000
    /// Pieces and actors over the whole reel; a reel with more is refused.
    public static let maxReelItems = 20_000, maxProblems = 200
    public static let defaultSeconds = 3.0
    /// Seconds a pose takes to change, and a stand-up (FORMAT-2 4.1).
    public static let poseEase = 0.4
    /// Seconds of the reach in a take or a give, or all that is left of the action if that is less.
    public static let reachSeconds = 1.0
    /// World units a second: the house walking pace (HouseStyle D-0135, the owner's "about right"). `--check` notes a
    /// walk or an enter whose seconds give a pace below half or above double it; the walk is played as written.
    public static let pace: CGFloat = 80
    /// A walk this short or shorter (its walking seconds, after any stand-up) is never noted as slow: HouseStyle's
    /// converter gives every walk at least one second, even one with almost nowhere to go.
    public static let paceFloorSeconds = 1.0
    /// The note for a walk of `distance` world units over `seconds`, or nil when its pace is within half to double.
    static func paceNote(_ label: String, distance: CGFloat, seconds: Double) -> String? {
        guard seconds > 0 else { return nil }
        let v = Double(distance) / seconds, p = Double(pace)
        let slow = v < p / 2 && seconds > paceFloorSeconds, fast = v > p * 2
        guard slow || fast else { return nil }
        func g(_ x: Double) -> String { String(format: "%g", (x * 10).rounded() / 10) }
        return "note: \(label): walks \(g(Double(distance))) units in \(g(seconds)) seconds, \(g(v)) units a second, "
            + "\(slow ? "slow" : "fast") against the house pace of about \(Int(p)) (\(g(max(Double(distance) / p, paceFloorSeconds))) seconds would match it)"
    }
    /// World units: a take is "there" when the actor's hip is this near the prop's middle.
    public static let takeReach: CGFloat = 60
    /// World units: a give is "there" when the two hips are this near, with the ground within 30.
    public static let giveReach: CGFloat = 80
    /// World units: how far a piece's ground line may be from a walk's ends for the crossing note.
    public static let onLine: CGFloat = 8
    /// Seat points (FORMAT-2 §20, SEAT-S): how far over (or, `inside`, under) its seat piece's ground line a sitter is
    /// sorted, and how far a seat's top may be from the sit pose's thighs before `--check` notes it.
    static let seatDepth: CGFloat = 0.001, seatTolerance: CGFloat = 12

    /// A drawing's seat `k` (from 0) placed as the scene places the piece, as a slope's line is (FORMAT-2 §20.1): the
    /// piece's left edge at its x, its ground line at its y, scaled, mirrored across the drawing's own span when flipped
    /// (the seat keeps its number). `hip` is where the hip goes (y: the seat's top), `feet` the line the feet rest on.
    static func seatPoint(_ pc: PieceInfo, _ k: Int) -> (hip: CGPoint, feet: CGFloat, facesLeft: Bool, inside: Bool) {
        let st = pc.recipe.seats![k]
        let sp = HouseRig.span(pc.recipe, variants: pc.variant.map { [$0] } ?? [], skip: pc.skip)
        let x = pc.x + ((pc.flip ? sp.left + sp.right - st.at.x : st.at.x) - sp.left) * pc.scale
        func y(_ v: CGFloat) -> CGFloat { pc.y + (v - pc.recipe.ground) * pc.scale }
        return (CGPoint(x: x, y: y(st.at.y)), y(st.feet ?? pc.recipe.ground), st.facesLeft != pc.flip, st.inside)
    }
    /// World units: a reach that ends farther than this from where it should is noted.
    public static let reachMiss: CGFloat = 15
    /// Degrees: the most a reach leans forward. At 40 a standing actor's hand stopped about 13 units short of a prop on the
    /// floor, and the owner saw the prop jump to the hand (deck m1-motion-2026-12-20); at 70, kneeling, it reaches.
    public static let reachLeanMax: CGFloat = 70
    /// Reaches worked out in one reel; the rest reach straight out (the search costs time, and a reel may be hostile).
    public static let maxReachSolves = 500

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

    /// The vehicle words (FORMAT-2 §4.5, M3, D-0055), read as written and never by typo: a vehicle drives, stops and
    /// parks; a person boards and alights.
    public static let vehicleVerbs = StageKit.moveWords(.vehicle), riderVerbs = StageKit.moveWords(.rider)   // from StageKit.allMoves
    /// Seconds a rider takes at the door, getting in at the end of a board and out at the start of an alight.
    public static let doorSeconds = 0.4
    /// Seconds a drive takes to speed up and to slow down, or a third of the drive if that is less.
    public static let driveRamp = 0.8
    /// World units: a parked vehicle's ground line below the road's back edge (the kerb); the lanes' places in the road.
    public static let parkInset: CGFloat = 20, farLaneInset: CGFloat = 60, nearLaneInset: CGFloat = 40
    /// World units: a rider stands this far behind the vehicle's ground line at its door, so the body is in front.
    public static let doorBehind: CGFloat = 3

    /// Whether an action can happen inside a vehicle (M3): a say, a think, or a wait (a stand, or another verb that
    /// stays put, with no pose). `verb` is as written or as resolved.
    static func waitsInside(_ verb: String, posed: Bool) -> Bool {
        if verb == "say" || verb == "think" || isHold(verb) { return true }
        if posed || vehicleVerbs.contains(verb) || riderVerbs.contains(verb) || isClimb(verb) || isFly(verb) || HouseCoast.isCoast(verb)
            || HouseWater.isSink(verb) || HouseWater.isSwim(verb) || walks(verb) { return false }
        return !["sit", "take", "give"].contains(StagePlay.resolveVerb(verb).0)
    }

    /// Whether a verb walks: what it resolves to (by StagePlay.resolveVerb) is walk, enter or run. A `climb` is its own
    /// word in a house reel (M5), never a walk.
    static func walks(_ verb: String) -> Bool {
        !isClimb(verb) && !isHold(verb) && !HouseWater.isSink(verb) && !HouseWater.isSwim(verb) && ["walk", "enter", "run"].contains(StagePlay.resolveVerb(verb).0)
    }

    /// The climbing word (FORMAT-2 §14.1, M5, D-0056), read as written and never by typo. staging/1 keeps reading
    /// `climb` as a walk.
    static func isClimb(_ verb: String) -> Bool { StageKit.houseMove(verb)?.family == .climb }

    /// The holding word (FORMAT-2 §21, HL1, D-0094), read as written and never by typo: a wait that keeps the pose the
    /// actor is in (seated stays seated). staging/1 doesn't know it, and walks it as any verb it lacks.
    static func isHold(_ verb: String) -> Bool { StageKit.houseMove(verb)?.family == .hold }

    /// The flying word (FORMAT-2 §15.2, M6, D-0057), read as written and never by typo.
    static func isFly(_ verb: String) -> Bool { StageKit.houseMove(verb)?.family == .fly }
    /// Degrees a flier tilts into its travel at most, and the hover's height (world units) and time (seconds).
    public static let flyTilt: CGFloat = 6, hoverHeight: CGFloat = 3, hoverSeconds = 2.0
    /// World units past a picture's edge that a fly off it ends, beyond the drawing's own size.
    public static let flyOffMargin: CGFloat = 40

    // MARK: what a reel holds

    enum ActorPose: Equatable { case person(HousePose), animal(HouseAnimalPose) }

    /// One action of one actor, placed on the scene's clock.
    struct Seg {
        var t0: Double, t1: Double
        var from: CGPoint, to: CGPoint
        var walk: Bool
        var dist0: CGFloat      // drawing units walked before this action (world distance over scale)
        var length: CGFloat     // this action's world distance
        var flip: Bool
        var pose: ActorPose?    // the pose held, or eased to
        /// A pose that eases from `poseFrom` to `pose` between `e0` and `e1` (smoothstep); none when `e1 <= e0`.
        var poseFrom: ActorPose? = nil
        var e0 = 0.0, e1 = 0.0
        /// Standing up from a raised seat (SU1): the actor goes from `from` down to `to` (the drawing's ground) over this
        /// window, eased with the pose; before it the actor is at `from`, after it at `to`.
        var drop: (from: Double, to: Double)? = nil
        /// The reach of a take or a give: the near arm swings out and back between these times.
        var reach: (from: Double, to: Double)? = nil
        /// Where the reach goes: the pose at full reach (a take's hand on the prop). None: the near arm swings out a fixed way.
        var reachPose: HousePose? = nil
        var n = 0               // the action it belongs to, from 1
        /// A walk's hand that holds something (M2, D-0054): that arm keeps `pose`'s angle and elbow through the walk.
        var holding: HouseSide? = nil
        /// A drive (M3): the fraction of its time spent speeding up and again slowing down (0: an even pace, as a walk),
        /// and the y eased in and out (smoothstep) rather than kept in step with x, as a vehicle pulls in or out.
        var ramp: Double = 0
        var easeY = false
        /// A climb (M5): the moves on a ladder over this segment's time, played instead of `from` and `pose`.
        var climb: HouseClimb.Path? = nil
        /// The layer the actor is drawn at during this segment, when not its own: a climber on a ladder is drawn in
        /// front of it.
        var layer: CGFloat? = nil
        /// A flier's segment (M6): a flight, or a wait in the air or on the ground. None for everything else.
        var flight: Flight? = nil
        /// A run down a slope (SL1), played instead of `from`: the sled's, or a rider's on it; and the waits after it,
        /// held at its end, slanted as the slope is there.
        var coast: HouseCoast.Run? = nil
        /// A ship going under (SW1): played instead of `from`; and the waits after it, held at its end (still clipped,
        /// or out of sight once it has gone).
        var sink: HouseWater.Sink? = nil
        /// A swimmer's stretch in the water (SW1), played instead of `from` and `pose`.
        var swim: HouseWater.Swim? = nil
        /// The surface a segment is clipped at without being a swim's (a wade walking in, a swimmer going to a boat or a
        /// ladder from the water): the item is drawn above it only.
        var surface: CGFloat? = nil
        /// Seated on a drawing's seat point (FORMAT-2 §20.1, SEAT-S): the layer and ground line the sitter is sorted at,
        /// the seat piece's, just over it (or just under it when the seat is `inside`), so a lift never sends them behind it.
        var depth: (layer: CGFloat, y: CGFloat)? = nil
    }

    /// What a flier does in one segment (FORMAT-2 §15.2, M6): a move eases in and out (cosine) and tilts by `tilt`
    /// (the signed share of the travel that is across, right positive); a wait in the air hovers, its phase counted
    /// from `hoverFrom`. `aloft` is whether it is in the air during a wait, or at the end of a move. `landed` draws the
    /// drawing's LANDED variant during a wait, or at the end of a move.
    struct Flight {
        var move: Bool
        var tilt: CGFloat = 0
        var aloft: Bool
        var hoverFrom = 0.0
        var landed = false
    }

    /// The share of a flight covered at fraction `u` of its time: eased in and out (cosine), as a pan.
    static func flyEase(_ u: Double) -> CGFloat { CGFloat(0.5 - 0.5 * cos(Double.pi * min(1, max(0, u)))) }

    /// A hover's rise at scene time t, in world units (negative: up): 3 up and back every 2 seconds from `from`.
    static func hoverLift(_ t: Double, from: Double) -> CGFloat {
        -HouseReel.hoverHeight * CGFloat(sin(2 * Double.pi * max(0, t - from) / HouseReel.hoverSeconds))
    }

    /// A flier's tilt at t, in degrees (positive: turned clockwise on the screen, its right side down): up to 6° into
    /// the travel, most at the middle of a move. 0 for everything that doesn't fly.
    static func tilt(_ a: Actor, _ t: Double) -> CGFloat {
        guard let k = lastSeg(a.segs, t), let f = a.segs[k].flight, f.move, t < a.segs[k].t1, a.segs[k].t1 > a.segs[k].t0 else { return 0 }
        let s = a.segs[k]
        return HouseReel.flyTilt * f.tilt * CGFloat(sin(Double.pi * (t - s.t0) / (s.t1 - s.t0)))
    }

    /// Whether a flier is in the air at t (M6). False for any actor that never flies in the scene.
    static func aloft(_ a: Actor, _ t: Double) -> Bool {
        guard let k = lastSeg(a.segs, t), let f = a.segs[k].flight else { return false }
        if f.move && t < a.segs[k].t1 { return true }
        return f.aloft
    }

    /// Whether a flier is drawn with its LANDED variant at t (M6).
    static func landedLook(_ a: Actor, _ t: Double) -> Bool {
        guard let k = lastSeg(a.segs, t), let f = a.segs[k].flight else { return false }
        if f.move && t < a.segs[k].t1 { return false }
        return f.landed
    }

    /// Where a moving segment is at fraction `u` of its time: the share of x and of y covered.
    static func progress(_ s: Seg, _ u: Double) -> (x: CGFloat, y: CGFloat) {
        let u = min(1, max(0, u))
        var px = u
        if s.ramp > 0 {
            let r = min(0.5, s.ramp), v = 1 / (1 - r)
            px = u < r ? v * u * u / (2 * r) : (u <= 1 - r ? v * (u - r / 2) : 1 - v * (1 - u) * (1 - u) / (2 * r))
        }
        return (CGFloat(px), s.easeY ? smoothstep(u) : CGFloat(px))
    }

    /// A person inside a vehicle between two times: the vehicle (an index into the plan's actors), the window the
    /// head shows in (none: not shown), and the head as drawn there.
    struct Ride {
        var rider: Int, vehicle: Int
        var t0: Double, t1: Double
        var window: CGRect? = nil
        var spec = HouseHeadSpec()
        var colours = HouseHead.Colours.plain(skin: HouseRGB(hex: "#d9a066")!, accent: .ink)
        var radius: CGFloat = 10
    }

    /// A reach laid over an actor's segments by what another actor does (a give), and a facing kept for a while.
    struct Overlay {
        var from: Double, to: Double
        var pose: HousePose
        var flip: Bool?
        var flipUntil: Double
    }

    struct Actor {
        var name: String
        var recipe: HouseRecipe
        var variants: Set<String>
        var scale: CGFloat
        var index: Int          // where its item sits in the scene's item list
        var start: CGPoint
        var segs: [Seg]
        var layer: CGFloat = 0
        var use = ""                   // its drawing's catalogue path
        var holds0: [String: Any]? = nil        // what it holds at the start
        /// What it holds from each time on (only when it picks up or hands over something).
        var holdsAt: [(t: Double, holds: [String: Any]?)] = []
        var overlays: [Overlay] = []
        var hipL: CGFloat = 0, hipR: CGFloat = 0, width: CGFloat = 0     // hip x and drawn width, from the left edge, in world units
        /// The top of the drawn figure above its ground line, in drawing units (negative: up), before a pose's drop and bob.
        var top: CGFloat = 0
        /// The drawing's left and right edges (HouseRig.span), in drawing units.
        var spanL: CGFloat = 0, spanR: CGFloat = 0
        /// A vehicle's block (or the plain one), and the actor named as its driver (M3).
        var vehicle: HouseVehicleSpec? = nil
        var driver: String? = nil
        /// The scene's own head fields for this actor (`head`), over its drawing's.
        var head: [String: Any]? = nil
        /// A flier's height for the frame's layout (M6): the highest point it flies to in the picture, so the frame
        /// keeps one size while it flies. None for every actor that doesn't fly.
        var layoutY: CGFloat? = nil
        /// A flier's flight in the picture (M6), for a `fit` camera: its leftmost and rightmost x and lowest y.
        var fitBox: [Double]? = nil
        var isVehicle: Bool { recipe.isVehicle }
        /// Whether it flies in this scene (M6): any of its segments is a flier's.
        var flying: Bool { segs.contains { $0.flight != nil } }

        /// A point of the drawing (canvas units) in world units, for the actor standing at `pos` facing `flip`.
        func world(_ p: CGPoint, pos: CGPoint, flip: Bool) -> CGPoint {
            CGPoint(x: pos.x + ((flip ? spanL + spanR - p.x : p.x) - spanL) * scale, y: pos.y + (p.y - recipe.ground) * scale)
        }
        /// A vehicle's door in canvas units: its block's, else the drawing's middle at its ground.
        var doorPoint: CGPoint { vehicle?.door ?? CGPoint(x: (spanL + spanR) / 2, y: recipe.ground) }
    }

    struct Plan {
        var id: String, title: String
        var duration: Double
        var template: HouseScene
        var base: [[String: Any]]
        var actors: [Actor]
        var hasCamera: Bool
        /// Pieces picked up: the item, the time from which it is left out, and the build pieces to skip.
        var hidden: [(index: Int, from: Double, skip: [Int])] = []
        /// The scene's title card, and (on the first scene) the reel's opening card: each shows full frame before the scene.
        var card: HouseCard? = nil
        var opening: HouseCard? = nil
        /// Balloons, in the order they start, and captions, on the scene's own clock (after the lead).
        var balloons: [Balloon] = []
        var captions: [Caption] = []
        /// Who is inside which vehicle, when (M3).
        var rides: [Ride] = []
        /// Camera moves, in the order they start (M5).
        var pans: [Pan] = []
        /// The kept pieces (the first items of `base`): each one's place in the scene's `pieces` as written, and its
        /// ground line with `on` resolved (RM2: the reel maker's stage finds a piece by these; nothing draws from them).
        var pieceSources: [Int] = []
        var pieceGrounds: [CGFloat] = []
        /// Which kept pieces are seats (an interiors drawing, or a prop that isn't cast, a setting or an animal), for the
        /// reel maker's "Go to" (RM3); nothing draws from it.
        var pieceSeats: [Bool] = []
        /// The scene's road (a street's road band, or a place's env road), for the reel maker's lanes (RM3).
        var road: Road2? = nil
        /// The `horns` mark (D-0058): on which actor, from when until when, on the scene's own clock.
        var marks: [Mark] = []
        /// Seconds before the scene's own clock starts: the opening's and the card's.
        var lead: Double { (opening?.seconds ?? 0) + (card?.seconds ?? 0) }
    }

    /// A camera move on the scene's clock (FORMAT-2 §14.2, M5): from where the camera was when it starts to `to`,
    /// eased in and out (cosine), as motion.py's pan.
    struct Pan {
        var at: Double, seconds: Double
        var from: (x: CGFloat, y: CGFloat, w: CGFloat), to: (x: CGFloat, y: CGFloat, w: CGFloat)
        /// Its place in the scene's `shots` as written (RM5a: the reel maker's timeline finds the entry by it; nothing
        /// draws from it).
        var source: Int = -1
        /// The camera `u` (0 to 1) of the way through the move.
        func camera(_ u: Double) -> (x: CGFloat, y: CGFloat, w: CGFloat) {
            let e = CGFloat(0.5 - 0.5 * cos(Double.pi * min(1, max(0, u))))
            return (from.x + (to.x - from.x) * e, from.y + (to.y - from.y) * e, from.w + (to.w - from.w) * e)
        }
    }

    /// The camera a scene's pans have at scene time t: the latest pan that has started, part way or at its end; nil
    /// before the first, when the scene's own camera holds.
    static func panCamera(_ p: Plan, _ t: Double) -> (x: CGFloat, y: CGFloat, w: CGFloat)? {
        guard let k = p.pans.lastIndex(where: { $0.at <= t }) else { return nil }
        let m = p.pans[k]
        return m.camera(m.seconds > 0 ? (t - m.at) / m.seconds : 1)
    }

    /// A balloon on the scene's clock: said by an actor (an index into the plan's actors), or by a voice off one side.
    /// A mark on an actor's head (FORMAT-2 §3.6): only `horns` in 1.0.
    struct Mark: Equatable {
        var actor: Int
        var t0: Double, t1: Double
        /// Where it was written (RM5a: the reel maker's timeline finds the entry by these; nothing draws from them):
        /// its place in the scene's `marks`, or the action it rides on.
        var source: Int? = nil
        var rider: Rider? = nil

        /// Equal when they mark the same actor for the same time: where an entry was written is not part of what it is.
        static func == (a: Mark, b: Mark) -> Bool { a.actor == b.actor && a.t0 == b.t0 && a.t1 == b.t1 }
    }

    /// The action a riding caption or mark belongs to: its actor's place in the plan's actors, and the action's number
    /// in that actor's own list (RM5a; nothing draws from it).
    struct Rider: Equatable {
        var actor: Int
        var n: Int
    }

    /// Whether actor `ai` wears the mark at scene time t.
    static func marked(_ p: Plan, _ ai: Int, _ t: Double) -> Bool { p.marks.contains { $0.actor == ai && $0.t0 <= t && t < $0.t1 } }

    struct Balloon {
        var actor: Int?
        var side: HouseText.Side?
        var thought: Bool
        var text: String
        var t0: Double, t1: Double
    }

    struct Caption {
        var text: String
        var sound: Bool
        var t0: Double, t1: Double
        /// Where it was written (RM5a: the reel maker's timeline finds the entry by these; nothing draws from them):
        /// its place in the scene's `captions`, or the action it rides on.
        var source: Int? = nil
        var rider: Rider? = nil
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
    /// Things the check mentions that are not mistakes (a walk through a chair, a seat that was taken).
    public let notes: [String]
    /// The distinct licences of every drawing the reel uses, in first-use order.
    public let licences: [String]
    /// The reel's `notes`, any JSON value: kept, never drawn and never a problem.
    public let reelNotes: Any?
    /// The reel's `rights` notice (FORMAT-2 §6, D-0058), shown on its opening card and in Help ▸ Credits.
    public let rightsNotice: String?
    /// Reach searches run while the reel was read (at most `maxReachSolves`): for the test that a big reel stays bounded.
    let reachSolves: Int
    let plans: [Plan]
    let recipes: [String: HouseRecipe]

    public var sceneCount: Int { plans.count }

    // MARK: loading

    public convenience init(path: String) throws {
        let url = URL(fileURLWithPath: path)
        guard let plain = plainFile(url) else { throw StageError("the file is not a plain file that can be read") }
        guard plain.size <= Self.maxBytes else { throw StageError("the file is too big to be a reel") }
        guard let data = FileManager.default.contents(atPath: plain.url.path) else { throw StageError("the file could not be read") }
        try self.init(data: data, reelDir: url.deletingLastPathComponent())
    }

    /// A reel from its text, as if it were a file in `reelDir` (a `catalogue` key is read relative to it). The reel
    /// maker (RM1) checks and draws the reel it is editing this way, before it is saved.
    public init(data: Data, reelDir: URL) throws {
        guard data.count <= Self.maxBytes else { throw StageError("the file is too big to be a reel") }
        guard let top = (try? JSONSerialization.jsonObject(with: data)) as? [String: Any] else { throw StageError("not a JSON object") }
        var L = Loader(reelDir: reelDir)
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
        notes = L.notes
        recipes = L.recipes
        licences = built.licences
        reelNotes = top["notes"]
        rightsNotice = L.notice
        reachSolves = L.reach.solves
    }

    /// The reel checked: its problems and fallbacks, and a draw of every scene's middle.
    public static func check(_ path: String) -> StageReference.Check {
        check(scenes: FileManager.default.contents(atPath: path)) { try HouseReel(path: path) }.check
    }

    /// The same check of a reel's text, as if it were a file in `reelDir` (the reel maker's live check, RM1).
    public static func check(data: Data, reelDir: URL) -> StageReference.Check {
        checked(data: data, reelDir: reelDir).check
    }

    /// The check, and the reel it opened (nil when it won't open), so the reel maker draws the reel it checked.
    public static func checked(data: Data, reelDir: URL) -> (check: StageReference.Check, reel: HouseReel?) {
        check(scenes: data) { try HouseReel(data: data, reelDir: reelDir) }
    }

    static func check(scenes d: Data?, _ open: () throws -> HouseReel) -> (check: StageReference.Check, reel: HouseReel?) {
        var scenes = 0
        if let d, let top = (try? JSONSerialization.jsonObject(with: d)) as? [String: Any] {
            scenes = (top["scenes"] as? [Any])?.count ?? 0
        }
        do {
            let r = try open()
            var problems = r.problems
            for i in 0..<r.sceneCount where r.image(scene: i, t: r.lead(scene: i) + r.plans[i].duration / 2) == nil {
                problems.append("scene \(r.sceneIDs[i]) could not be drawn")
            }
            return (StageReference.Check(problems: problems, fallbacks: r.fallbacks, scenes: scenes, notes: r.notes), r)
        } catch {
            return (StageReference.Check(problems: ["the app will not open the file: \((error as? StageError)?.message ?? "\(error)")"],
                                         fallbacks: [], scenes: scenes), nil)
        }
    }

    // MARK: playing

    /// Seconds scene i takes: its busiest actor's actions added together, and at least 1.
    /// With a title card (or the reel's opening) it is the time the cards take, plus the scene's own time.
    /// Seconds the opening and the scene's card take before the scene itself starts (0 for a scene with no card).
    public func lead(scene i: Int) -> Double { plans.indices.contains(i) ? plans[i].lead : 0 }

    public func duration(scene i: Int) -> Double { plans.indices.contains(i) ? plans[i].lead + plans[i].duration : 0 }

    /// Scene i at time t as HouseScene composes it (HouseStyle's own size; `draw(in:)` paints it).
    /// `pans: false` holds the scene's own camera through its camera moves (the app's Shot control, set to a shot).
    public func houseFrame(scene i: Int, t: Double, pans: Bool = true) throws -> HouseFrame {
        guard plans.indices.contains(i) else { throw HouseRecipeError.bad("scene") }
        return try Self.render(plans[i], t: t - plans[i].lead, recipes: recipes, pans: pans)
    }

    static func render(_ p: Plan, t t0: Double, recipes: [String: HouseRecipe], layoutOnly: Bool = false, pans: Bool = true) throws -> HouseFrame {
        // later: the world's background and the pieces don't change from frame to frame; their marks could be kept per scene
        let t = t0.isFinite ? max(0, t0) : 0
        var scene = p.template
        scene.items = frameItems(p, t: t)
        if pans, let c = panCamera(p, t) { scene.camera = ["x": Double(c.x), "y": Double(c.y), "w": Double(c.w)] }
        return try scene.render({ key in
            guard let r = recipes[key] else { throw HouseRecipeError.bad("drawing \(key)") }
            return r
        }, layoutOnly: layoutOnly)
    }

    /// The scene's items at scene time t (t ≥ 0), as `render` hands them to HouseScene: each actor where it is, posed,
    /// holding what it holds, riders hidden inside, picked-up pieces left out. The reel maker's stage (RM3) lays its
    /// actors out from the same items.
    static func frameItems(_ p: Plan, t: Double) -> [[String: Any]] {
        var items = p.base
        for (ai, a) in p.actors.enumerated() {
            let s = state(a, t)
            items[a.index]["x"] = Double(s.pos.x)
            items[a.index]["y"] = Double(s.pos.y)
            items[a.index]["flip"] = s.flip
            switch s.pose {
            case .person(let q)?: items[a.index]["_pose"] = q
            case .animal(let q)?: items[a.index]["_pose"] = q
            case nil: break
            }
            if let h = a.holdsAt.last(where: { $0.t <= t }) {
                items[a.index]["holds"] = h.holds                       // nil removes it
            }
            if let k = lastSeg(a.segs, t), let l = a.segs[k].layer { items[a.index]["layer"] = Double(l) }
            if let k = lastSeg(a.segs, t), let d = a.segs[k].depth {
                items[a.index]["layer"] = Double(d.layer); items[a.index]["_depth"] = HouseDepth(y: d.y)
            }
            if marked(p, ai, t) { items[a.index]["_horns"] = HouseHornsOn() }
            // a flier (M6): its tilt, its LANDED look once down, and the height the frame is laid out for
            if let ly = a.layoutY {
                items[a.index]["_layoutY"] = Double(ly)
                if let b = a.fitBox { items[a.index]["_fitBox"] = b }
                let tl = tilt(a, t)
                if tl != 0 { items[a.index]["_tilt"] = Double(tl) }
                if landedLook(a, t) { items[a.index]["variant"] = "LANDED" }
            }
            // on a slope (SL1): the sled and its riders turned together about where its runners touch the line
            if let k = lastSeg(a.segs, t), let r = a.segs[k].coast {
                let g = r.at(t)
                if g.angle != 0 { items[a.index]["_tilt"] = Double(g.angle); items[a.index]["_pivot"] = [Double(g.anchor.x), Double(g.anchor.y)] }
            }
            // in the water (SW1): what is below the surface is not drawn; a ship going under is tipped about the surface
            if let k = lastSeg(a.segs, t) {
                let sg = a.segs[k]
                if let w = sg.sink {
                    let g = w.at(t)
                    if abs(g.angle) > 1e-9 { items[a.index]["_tilt"] = Double(g.angle); items[a.index]["_pivot"] = [Double(g.pivot.x), Double(g.pivot.y)] }
                    items[a.index]["_surface"] = Double(w.surface)
                    if w.gone && t >= w.t1 { items[a.index]["_hidden"] = HouseHiddenItem() }
                } else if let w = sg.swim {
                    let g = w.at(t)
                    if g.clip { items[a.index]["_surface"] = Double(w.surface) }
                    if let sp = g.splash, let sx = w.splashX { items[a.index]["_splash"] = [Double(sx), sp] }
                } else if let sf = sg.surface { items[a.index]["_surface"] = Double(sf) }
            }
        }
        // vehicles (M3): wheels that have rolled, heads in the windows; riders inside are not drawn
        if !p.rides.isEmpty || p.actors.contains(where: \.isVehicle) {
            for (i, a) in p.actors.enumerated() {
                if ride(p, i, t) != nil { items[a.index]["_hidden"] = HouseHiddenItem() }
                guard a.recipe.rolls || a.flying else { continue }
                let roll = a.recipe.rolls ? rolled(a, t) : 0
                let riders = p.rides.filter { $0.vehicle == i && $0.t0 <= t && t < $0.t1 && $0.window != nil }
                    .map { HouseRider(spec: $0.spec, colours: $0.colours, window: $0.window!, radius: $0.radius,
                                      horns: marked(p, $0.rider, t) ? HouseHorns.colours(nil) : nil) }
                if roll != 0 || !riders.isEmpty {
                    items[a.index]["_vehicle"] = HouseVehicleFrame(roll: roll, facesLeft: a.vehicle?.facesLeft ?? false, riders: riders)
                }
            }
        }
        for h in p.hidden where t >= h.from { items[h.index]["skip"] = h.skip }
        return items
    }

    /// The last segment that has started by t (the segments run in time order), by halving.
    static func lastSeg(_ segs: [Seg], _ t: Double) -> Int? {
        var lo = 0, hi = segs.count
        while lo < hi { let mid = (lo + hi) / 2; if segs[mid].t0 <= t { lo = mid + 1 } else { hi = mid } }
        return lo > 0 ? lo - 1 : nil
    }

    /// An actor's place, facing and pose at scene time t.
    static func state(_ a: Actor, _ t: Double, reach: Bool = true) -> (pos: CGPoint, flip: Bool, pose: ActorPose?) {
        guard let k = lastSeg(a.segs, t) else { return (a.start, false, nil) }
        let s = a.segs[k]
        var out: (pos: CGPoint, flip: Bool, pose: ActorPose?)
        if let r = s.coast { return (r.pos(t), s.flip, s.pose) }      // on a slope (SL1)
        if let w = s.sink { return (w.at(t).pos, s.flip, s.pose) }    // going under (SW1)
        if let w = s.swim { let g = w.at(t); return (g.pos, s.flip, .person(g.pose)) }    // in the water (SW1)
        if let f = s.flight {
            // a flier (M6): a move eased in and out, a wait in the air hovering
            if t >= s.t1 || !f.move { out = (s.to, s.flip, nil) }
            else { let e = flyEase((t - s.t0) / (s.t1 - s.t0)); out = (CGPoint(x: s.from.x + (s.to.x - s.from.x) * e, y: s.from.y + (s.to.y - s.from.y) * e), s.flip, nil) }
            if f.aloft && (!f.move || t >= s.t1) { out.pos.y += hoverLift(t, from: f.move ? s.t1 : f.hoverFrom) }
            return out
        }
        if t >= s.t1 { out = (s.to, s.flip, s.pose) }
        else if let c = s.climb {
            let f = c.at((t - s.t0) / (s.t1 - s.t0))
            out = (f.pos, s.flip, .person(f.pose))
        }
        else if !s.walk {
            var at = s.from
            if let d = s.drop { at.y += (s.to.y - s.from.y) * CGFloat(d.to > d.from ? smoothstep(max(0, min(1, (t - d.from) / (d.to - d.from)))) : 1) }
            out = (at, s.flip, pose(s, t, overlay: reach ? a.overlays.first { $0.from < t && t < $0.to } : nil, reach: reach))
        }
        else {
            let u = progress(s, (t - s.t0) / (s.t1 - s.t0))
            out = (CGPoint(x: s.from.x + (s.to.x - s.from.x) * u.x, y: s.from.y + (s.to.y - s.from.y) * u.y), s.flip,
                   a.recipe.rolls ? nil : walkPose(a, s, u.x))
        }
        if let o = a.overlays.first(where: { $0.flip != nil && $0.from <= t && t < $0.flipUntil }) { out.flip = o.flip! }
        return out
    }

    /// The walking pose a fraction `u` of the way along a walk, as the rig's walk gives it; a hand that holds
    /// something keeps the arm the walk carries (the segment's pose).
    static func walkPose(_ a: Actor, _ s: Seg, _ u: CGFloat) -> ActorPose {
        let dist = s.dist0 + u * s.length / a.scale
        if a.recipe.kind == "animal" { return .animal(HouseAnimalRig.walk(a.recipe, distance: dist, variants: a.variants)) }
        var carry = HousePose()
        if case .person(let q)? = s.pose { carry = q }
        return .person(HouseRig.walk(a.recipe, distance: dist, variants: a.variants, holding: s.holding, carry: carry))
    }

    /// How far a vehicle's wheels have rolled by t, in drawing units (M3): its drives' distances so far.
    static func rolled(_ a: Actor, _ t: Double) -> CGFloat {
        guard let k = lastSeg(a.segs, t) else { return 0 }
        let s = a.segs[k]
        guard s.walk, s.length > 0, s.sink == nil else { return s.dist0 }       // a ship going under (SW1) doesn't roll
        if t >= s.t1 { return s.dist0 + s.length / a.scale }
        let u = progress(s, (t - s.t0) / (s.t1 - s.t0))
        return s.dist0 + (abs(s.to.x - s.from.x) * u.x + abs(s.to.y - s.from.y) * u.y) / a.scale
    }

    /// The ride an actor is on at t, if inside a vehicle then.
    static func ride(_ p: Plan, _ ai: Int, _ t: Double) -> Ride? { p.rides.first { $0.rider == ai && $0.t0 <= t && t < $0.t1 } }

    static func smoothstep(_ u: Double) -> CGFloat { let x = CGFloat(min(1, max(0, u))); return x * x * (3 - 2 * x) }

    /// The pose of a standing segment at t: its pose, or the ease toward it, with the reach of a take or give over it.
    static func pose(_ s: Seg, _ t: Double, overlay: Overlay? = nil, reach withReach: Bool = true) -> ActorPose? {
        var p = s.pose
        if s.e1 > s.e0, t < s.e1 {
            if t <= s.e0 { p = s.poseFrom }
            else if case .person(let b) = s.pose ?? .person(HousePose()), case .person(let a) = s.poseFrom ?? .person(HousePose()) {
                p = .person(HousePose.blend(a, b, smoothstep((t - s.e0) / (s.e1 - s.e0))))
            }
        }
        guard withReach else { return p }
        let reach = overlay.map { (from: $0.from, to: $0.to, pose: Optional($0.pose)) } ?? s.reach.map { (from: $0.from, to: $0.to, pose: s.reachPose) }
        if let r = reach, t > r.from, t < r.to, r.to > r.from, case .person(var q) = p ?? .person(HousePose()) {
            let w = CGFloat(sin(Double.pi * (t - r.from) / (r.to - r.from)))
            if let target = r.pose { q = HousePose.blend(q, target, w) }
            else {
                q.arm[.near] = (q.arm[.near] ?? 0) + (80 - (q.arm[.near] ?? 0)) * w
                q.elbow[.near] = (q.elbow[.near] ?? 0) + (10 - (q.elbow[.near] ?? 0)) * w
            }
            p = .person(q)
        }
        return p
    }

    /// Scene i at time t as a picture for the player: `width` wide at the frame's own aspect, so it shows exactly the
    /// view HouseStyle composes (at most about 8 million pixels). Nil if the scene cannot be drawn at that time. Text is
    /// drawn over the frame: balloons and captions, or a title card instead of it (D1).
    /// `pans: false` holds the scene's own camera through its camera moves (the Shot control, set to a shot; M5).
    public func image(scene i: Int, t: Double, width: CGFloat = 1280, pans: Bool = true) -> CGImage? {
        guard plans.indices.contains(i), width >= 1, width <= 8192 else { return nil }
        let plan = plans[i]
        let tt = t.isFinite ? t : 0
        // a card shows instead of the scene: only the frame's size is needed
        let card: HouseCard? = tt < plan.lead ? (tt < (plan.opening?.seconds ?? 0) ? plan.opening : plan.card) : nil
        let frame: HouseFrame?
        if card != nil { frame = try? Self.render(plan, t: 0, recipes: recipes, layoutOnly: true) } else { frame = try? houseFrame(scene: i, t: t, pans: pans) }
        guard let f = frame else { return nil }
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
        if let c = card {
            HouseText.withWorld(ctx, size: out.size, viewBox: vb) { HouseText.drawCard(HouseText.cardLayout(view: vb, card: c), view: vb, in: ctx) }
            return ctx.makeImage()
        }
        out.draw(in: ctx, pixelScale: ourK / hsK)
        if !plan.balloons.isEmpty || !plan.captions.isEmpty {
            let lay = Self.textLayout(plan, at: max(0, tt - plan.lead), view: vb)
            HouseText.withWorld(ctx, size: out.size, viewBox: vb) { HouseText.drawText(lay, view: vb, in: ctx) }
        }
        return ctx.makeImage()
    }

    /// The size HouseStyle composes scene i at (its frame's own shape, which `image` keeps), or nil. Draws nothing: the
    /// video export (VX1a) reads it to fit the frame to the video's height.
    public func frameSize(scene i: Int) -> CGSize? {
        guard plans.indices.contains(i), let f = try? Self.render(plans[i], t: 0, recipes: recipes, layoutOnly: true) else { return nil }
        return f.size
    }

    /// What scene i's place says about its sound (VX1b): its frame, its time (the scene's own, else the place's), and
    /// whether it has rain or snowfall, read as the scene is drawn (an empty block is no weather). Draws nothing.
    public func soundPlace(scene i: Int) -> Soundscape.Place? {
        guard plans.indices.contains(i) else { return nil }
        let s = plans[i].template
        return Soundscape.Place(frame: s.frame, time: s.time, rain: s.rain != nil, snow: s.snowfall != nil)
    }

    /// The balloons and captions showing at scene time `at` (after the lead), laid out in `view`.
    static func textLayout(_ p: Plan, at: Double, view: CGRect) -> HouseText.Layout {
        var balloons: [HouseText.BalloonSpec] = []
        if at < p.duration {
            for b in p.balloons where b.t0 <= at && at < b.t1 {
                var spec = HouseText.BalloonSpec(text: b.text, thought: b.thought, head: nil, side: b.side)
                if let ai = b.actor, marked(p, ai, at) { spec.horns = true }
                if b.side == nil, let ai = b.actor, p.actors.indices.contains(ai), let rd = ride(p, ai, at) {
                    // inside a vehicle: the balloon points at the head in the window, or the vehicle's top
                    let v = p.actors[rd.vehicle], vs = state(v, at)
                    let up = marked(p, ai, at) ? HouseHorns.rise * rd.radius / HouseHead.r0 : 0
                    let c = rd.window.map { CGPoint(x: $0.midX, y: $0.maxY - 2 * rd.radius - up) }
                        ?? CGPoint(x: (v.spanL + v.spanR) / 2, y: v.recipe.ground + v.top)
                    spec.head = v.world(c, pos: vs.pos, flip: vs.flip)
                } else if b.side == nil, let ai = b.actor, p.actors.indices.contains(ai) {
                    let a = p.actors[ai], s = state(a, at)
                    var drop: CGFloat = 0, bob: CGFloat = 0
                    if case .person(let q)? = s.pose { drop = q.drop; bob = q.bob }
                    let up = marked(p, ai, at) ? HouseHorns.lift(a.recipe, variants: a.variants) : 0
                    spec.head = CGPoint(x: s.pos.x + (s.flip ? a.hipR : a.hipL), y: s.pos.y + (a.top - up + drop + bob) * a.scale)
                    // on a slope (SL1): the head turned with the sled, as it is drawn
                    if let k = lastSeg(a.segs, at), let r = a.segs[k].coast, let h = spec.head {
                        let g = r.at(at)
                        if g.angle != 0 { spec.head = h.applying(HouseRig.turn(g.angle, about: g.anchor)) }
                    }
                }
                balloons.append(spec)
            }
        }
        let caps = at < p.duration ? p.captions.filter { $0.t0 <= at && at < $0.t1 }.map { HouseText.CaptionSpec(text: $0.text, sound: $0.sound) } : []
        return HouseText.layout(view: view, balloons: balloons, captions: caps)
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
        /// Layout samples the balloon check has taken over the whole reel, and whether it has said it stopped.
        var fitSamples = 0
        var fitStopped = false
        var climbSamples = 0, climbStopped = false, climbs = 0        // climbing looked at for missed rungs (M5)
        var coasts = 0                                                // coasts read so far (SL1)
        var sinks = 0, swims = 0                                      // sinks and swims read so far (SW1)
        static let maxFitSamples = 2000
        var fallbacks: [String] = []
        var notes: [String] = []
        let reach = ReachSolver()
        var recipes: [String: HouseRecipe] = [:]
        var failed: [String: String] = [:]
        var dirs: [URL] = []
        /// The reel's `rights` notice, read (D-0058).
        var notice: String? = nil

        init(reelDir: URL) { self.reelDir = reelDir }

        /// Each problem once; the list stops at `maxProblems`, and `reported` says how many more there were.
        mutating func problem(_ s: String) {
            guard problemSet.insert(s).inserted else { return }
            if problems.count < HouseReel.maxProblems { problems.append(s) } else { extraProblems += 1 }
        }
        var reported: [String] { extraProblems > 0 ? problems + ["and \(extraProblems) more problem(s)"] : problems }
        /// Each note once, up to `maxProblems`; a note is no problem and no fallback.
        mutating func note(_ s: String) {
            guard notes.count < HouseReel.maxProblems, !notes.contains(s) else { return }
            notes.append(s)
        }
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
                    checkBalloons(p)
                    plans.append(p)
                }
            }
            if let ov = top["opening"], !plans.isEmpty, let c = card(ov, what: "opening", prefix: "") { plans[0].opening = c }
            // the rights notice (FORMAT-2 §6, D-0058): on the opening card, or on a plain one with the reel's title
            if let rv = top["rights"] { notice = rights(rv) }
            if let n = notice, !plans.isEmpty {
                let t = (top["title"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                var c = plans[0].opening ?? HouseCard(title: String((t.isEmpty ? "Notice" : t).prefix(HouseText.maxTitleChars)))
                c.notice = n
                c.seconds = max(c.seconds, HouseText.readingSeconds(([c.title] + c.lines + [n]).joined(separator: " ")))
                plans[0].opening = c
            }
            for p in plans { checkCards(p) }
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

        // MARK: text: cards, captions, and whether balloons fit (D1)

        /// A mark's name as a problem quotes it.
        static func markName(_ v: Any) -> String { (v as? String).map { "\"\($0)\"" } ?? "(not text)" }

        /// A scene's `marks` read (FORMAT-2 §3.6): each names a mark, an actor in the scene with a house head, and its
        /// times on the scene's clock (from 0 and to the scene's end when left out). Times outside the scene are
        /// reported and cut to it; a mark that is then empty is left out.
        mutating func sceneMarks(_ v: Any, scene id: String, actors: [Actor], end: Double, headless: (Int) -> Bool) -> [Mark] {
            let sl = "scene \(id)"
            guard let list = v as? [Any] else { problem("\(sl): marks must be a list; there are no marks"); return [] }
            if list.count > HouseReel.maxItems { problem("\(sl): a scene has at most \(HouseReel.maxItems) marks; the rest are left out") }
            var out: [Mark] = []
            for (i, raw) in list.prefix(HouseReel.maxItems).enumerated() {
                let label = "\(sl) mark \(i + 1)"
                guard let d = raw as? [String: Any] else { problem("\(label): must be a block of fields; it is left out"); continue }
                for k in d.keys.sorted() where !HouseReel.markKeys.contains(k) { problem("\(label): \"\(k)\" is not used here; it is ignored") }
                guard let mv = d["mark"], let ms = mv as? String, HouseHorns.resolve(ms) != nil else {
                    problem("\(label): mark \(d["mark"].map(Self.markName) ?? "is missing;") is not a mark (only horns, also read as devil-ears or anti-halo); it is left out"); continue
                }
                guard let who = d["actor"] as? String, let ai = actors.firstIndex(where: { $0.name == who }) else {
                    problem("\(label): actor \((d["actor"] as? String) ?? "") is not an actor in this scene; it is left out"); continue
                }
                if headless(ai) { problem("\(label): \(who) has no house head for the mark; it is left out"); continue }
                var t0 = 0.0, t1 = end
                if let f = d["from"] { if let n = num(f), n.isFinite { t0 = Double(n) } else { problem("\(label): from must be a number; it is left out"); continue } }
                if let f = d["to"] { if let n = num(f), n.isFinite { t1 = Double(n) } else { problem("\(label): to must be a number; it is left out"); continue } }
                func g(_ x: Double) -> String { String(format: "%g", (x * 10).rounded() / 10) }
                if t0 < 0 || t1 > end {
                    problem("\(label): from \(g(t0)) to \(g(t1)) runs outside the scene (0 to \(g(end)) seconds); it is cut to the scene")
                    t0 = max(0, t0); t1 = min(end, t1)
                }
                guard t1 > t0 else { problem("\(label): to must be after from, inside the scene; it is left out"); continue }
                out.append(Mark(actor: ai, t0: t0, t1: t1, source: i))
            }
            return out
        }

        /// The reel's `rights` read: its notice, trimmed and at most `maxNoticeChars`; nil (reported) without one.
        mutating func rights(_ v: Any) -> String? {
            guard let d = v as? [String: Any] else { problem("rights must be a block of fields; there is no notice"); return nil }
            for k in d.keys.sorted() where k != "notice" { problem("rights \"\(k)\" is not used here; it is ignored") }
            guard let n = (d["notice"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines), !n.isEmpty else {
                problem("rights needs a notice (text that is not empty); there is no notice"); return nil
            }
            if n.count > HouseReel.maxNoticeChars {
                problem("the rights notice is longer than \(HouseReel.maxNoticeChars) characters; the rest is left out")
                return String(n.prefix(HouseReel.maxNoticeChars))
            }
            return n
        }

        /// A card (a scene's `card`, or the reel's `opening`) read; nil (reported) when there is no card.
        mutating func card(_ v: Any, what: String, prefix: String) -> HouseCard? {
            guard let d = v as? [String: Any] else { problem("\(prefix)\(what) must be a block of fields; there is no card"); return nil }
            for k in d.keys.sorted() where !["title", "lines", "seconds"].contains(k) { problem("\(prefix)\(what) \"\(k)\" is not used here; it is ignored") }
            guard let title = d["title"] as? String, !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                problem("\(prefix)\(what) needs a title (text that is not empty); there is no card"); return nil
            }
            var c = HouseCard(title: title.trimmingCharacters(in: .whitespacesAndNewlines))
            if c.title.count > HouseText.maxTitleChars {
                problem("\(prefix)\(what) title is longer than \(HouseText.maxTitleChars) characters; the rest is left out")
                c.title = String(c.title.prefix(HouseText.maxTitleChars))
            }
            if let lv = d["lines"] {
                if let ls = lv as? [String] {
                    var lines = ls.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
                    if lines.count > HouseText.maxCardLines {
                        problem("\(prefix)\(what) has more than \(HouseText.maxCardLines) lines; the rest are left out")
                        lines = Array(lines.prefix(HouseText.maxCardLines))
                    }
                    if lines.contains(where: { $0.count > HouseText.maxCardLineChars }) {
                        problem("\(prefix)\(what) has a line longer than \(HouseText.maxCardLineChars) characters; the rest of it is left out")
                        lines = lines.map { String($0.prefix(HouseText.maxCardLineChars)) }
                    }
                    c.lines = lines
                }
                else { problem("\(prefix)\(what) lines must be a list of text; there are no lines") }
            }
            if let sv = d["seconds"] {
                if let n = num(sv), HouseText.cardSeconds.contains(Double(n)) {
                    c.seconds = Double(n)
                    let words = ([c.title] + c.lines).joined(separator: " ")
                    if let m = HouseText.readingNote("\(prefix)\(what)", balloons: [.init(text: words, from: 0, to: c.seconds)],
                                                     most: HouseText.cardSeconds.upperBound) { note(m) }
                }
                else { problem("\(prefix)\(what) seconds must be a number from 0.5 to 60; \(Int(HouseText.defaultCardSeconds)) is used") }
            }
            return c
        }

        /// A scene's captions, read. One that runs past `end` (the scene's action time) is reported and cut there.
        mutating func captions(_ v: Any, scene sl: String, end: Double) -> [Caption] {
            guard let list = v as? [Any] else { problem("\(sl): captions must be a list; there are no captions"); return [] }
            if list.count > HouseReel.maxItems { problem("\(sl): a scene has at most \(HouseReel.maxItems) captions; the rest are left out") }
            var out: [Caption] = []
            for (i, raw) in list.prefix(HouseReel.maxItems).enumerated() {
                let label = "\(sl) caption \(i + 1)"
                guard let d = raw as? [String: Any] else { problem("\(label): must be a block of fields; it is left out"); continue }
                for k in d.keys.sorted() where !["text", "at", "seconds", "sound"].contains(k) { problem("\(label): \"\(k)\" is not used here; it is ignored") }
                guard let text = d["text"] as? String, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                    problem("\(label): needs text that is not empty; it is left out"); continue
                }
                var at = 0.0, secs = HouseText.readingSeconds(text), sound = false, ownSeconds = false
                if let av = d["at"] {
                    if let n = num(av), n >= 0, n <= CGFloat(StagePlay.maxActionSeconds) { at = Double(n) }
                    else { problem("\(label): at must be a number from 0 to \(Int(StagePlay.maxActionSeconds)); 0 is used") }
                }
                if let sv = d["seconds"] {
                    if let n = num(sv), n > 0, n <= CGFloat(StagePlay.maxActionSeconds) { secs = Double(n); ownSeconds = true }
                    else { problem("\(label): seconds must be a number above 0, and at most \(Int(StagePlay.maxActionSeconds)); the reading time is used") }
                }
                if let bv = d["sound"] {
                    if let b = jsonBool(bv) { sound = b } else { problem("\(label): sound must be true or false; false is used") }
                }
                var caption = text.trimmingCharacters(in: .whitespacesAndNewlines)
                if caption.count > HouseText.maxCaptionChars {
                    problem("\(label): the text is longer than \(HouseText.maxCaptionChars) characters; the rest is left out")
                    caption = String(caption.prefix(HouseText.maxCaptionChars))
                }
                if at >= end {
                    problem("\(label): starts after the scene's actions end (at \(String(format: "%g", at)); they last \(String(format: "%g", end))); it is left out")
                    continue
                }
                if ownSeconds, let m = HouseText.readingNote(label, balloons: [.init(text: caption, from: 0, to: secs)]) { note(m) }
                var t1 = at + secs
                if t1 > end {
                    problem("\(label): runs past the end of the scene (to \(String(format: "%g", t1)) seconds; the scene's actions last \(String(format: "%g", end))); it is cut at the end")
                    t1 = end
                }
                out.append(Caption(text: caption, sound: sound, t0: at, t1: t1, source: i))
            }
            return out
        }

        /// A note for a long title (over `HouseText.shortTitleChars`) whose card is too full to fit inside its border
        /// even with the title at its smallest size (D-0064). It is drawn at that size anyway, and may run past the border.
        mutating func checkCards(_ p: Plan) {
            let cards = [("opening", p.opening), ("scene \(p.id): card", p.card)]
            guard cards.contains(where: { ($0.1?.title.count ?? 0) > HouseText.shortTitleChars }),
                  let f = try? HouseReel.render(p, t: 0, recipes: recipes, layoutOnly: true) else { return }
            for (what, c) in cards {
                guard let c, c.title.count > HouseText.shortTitleChars, !HouseText.cardLayout(view: f.viewBox, card: c).fits else { continue }
                note("note: \(what) does not fit inside its border, even with the title at the size of its lines; it may run past the border, so shorten the title or the lines")
            }
        }

        /// A note when, at some moment, the balloons cannot all stay in the picture without overlapping.
        mutating func checkBalloons(_ p: Plan) {
            guard !p.balloons.isEmpty else { return }
            let starts = Array(Set(p.balloons.map(\.t0).filter { $0 < p.duration })).sorted().prefix(200)
            for t in starts {
                guard fitSamples < Self.maxFitSamples else {
                    if !fitStopped { fitStopped = true; note("note: the reel has more balloon moments than the check looks at; the rest are not checked") }
                    return
                }
                fitSamples += 1
                guard let f = try? HouseReel.render(p, t: t, recipes: recipes, layoutOnly: true) else { return }
                if !HouseReel.textLayout(p, at: t, view: f.viewBox).fits {
                    note("note: scene \(p.id): at \(String(format: "%g", t)) seconds the balloons cannot all stay in the picture without overlapping; the nearest place is kept")
                    return
                }
            }
        }

        /// A note for each climb in which a hand or foot ends more than `HouseClimb.missNote` units from where it should
        /// be (motion.py prints the same), looked at twelve times a move, up to `HouseClimb.maxMissSamples` in a reel.
        mutating func checkClimbs(_ actors: [Actor], scene: String) {
            for a in actors {
                for s in a.segs {
                    guard let c = s.climb, !c.moves.isEmpty else { continue }
                    var worst: CGFloat = 0, limb: HouseClimb.Limb? = nil
                    let k = c.moves.count * 12
                    for i in 0...k {
                        guard climbSamples < HouseClimb.maxMissSamples else {
                            if !climbStopped { climbStopped = true; note("note: the reel has more climbing than the check looks at; the rest is not checked for missed rungs") }
                            break
                        }
                        climbSamples += 1
                        let f = c.at(Double(i) / Double(k))
                        if f.miss > worst { worst = f.miss; limb = f.missLimb }
                    }
                    if worst > HouseClimb.missNote, let l = limb {
                        let word = l.rawValue.split(separator: "-").reversed().joined(separator: " ")
                        note("note: scene \(scene) actor \(a.name) action \(s.n): the \(word) misses its rung by up to \(String(format: "%.1f", Double(worst))) units (more than \(Int(HouseClimb.missNote))); the rungs are far apart for \(a.name)'s size")
                    }
                }
            }
        }

        /// An action that speaks from off the picture: a `say` or `think` with a valid `offstage`. Its actor needs no place in the scene.
        static func offstageVoice(_ a: [String: Any]) -> Bool {
            guard let v = a["verb"] as? String, let o = a["offstage"] as? String, HouseText.Side(rawValue: o) != nil else { return false }
            return ["say", "think"].contains(v.lowercased().trimmingCharacters(in: .whitespaces))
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
            if !actor, let sv = d["sign"] { sign(sv, r, scale: num(out["scale"]) ?? 1, label: label, into: &out) }
            return (out, r)
        }

        /// A piece's words (FORMAT-2 §17.2, SG1): kept when they can be lettered; otherwise reported and not drawn.
        mutating func sign(_ v: Any, _ r: HouseRecipe, scale: CGFloat, label: String, into out: inout [String: Any]) {
            let got = HouseSign.read(v, boards: r.signBoards)
            if !got.problems.isEmpty {
                for p in got.problems { problem("\(label): \(p); it is not drawn") }
                return
            }
            out["sign"] = v
            guard let boards = r.signBoards else { return }
            if !got.words.contains(where: { $0 != nil }) { note("\(label): every sign board is left blank") }
            for (i, w) in got.words.enumerated() {
                guard let w else { continue }
                let cap = HouseSign.size(characters: w.unicodeScalars.count, box: boards[i].box).size * HouseSign.capRatio * scale
                if cap < HouseSign.readableCap {
                    let at = boards.count > 1 ? "sign board \(i + 1)" : "sign"
                    note("\(label): \(at)'s capitals are \(String(format: "%.1f", Double(cap))) units tall in the scene; it may not read")
                }
            }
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

        /// Where a prop's grip lies when the piece stands at x, y: as HouseRig puts a held prop's grip at the hand.
        static func gripPoint(_ r: HouseRecipe, x: CGFloat, y: CGFloat, scale: CGFloat, flip: Bool) -> CGPoint? {
            let p = HouseRecipeDraw.placements(r).map(\.add)
            guard !p.isEmpty else { return nil }
            let l = p.map(\.x).min()!, rr = p.map { $0.x + $0.w }.max()!, top = p.map(\.y).min()!
            let g = p.first { $0.part == "grip" }.map { CGPoint(x: $0.x + $0.w / 2, y: $0.y + $0.h / 2) }
                ?? CGPoint(x: (l + rr) / 2, y: r.ground - 0.2 * (r.ground - top))
            return CGPoint(x: x + ((flip ? l + rr - g.x : g.x) - l) * scale, y: y + (g.y - r.ground) * scale)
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
            // the road a vehicle drives on (M3): a street's road band, or a place's env road
            var road: Road2? = nil
            let rd = env?["road"] as? [String: Any]
            if frame == "street" { road = Road2(y0: num(rd?["y0"]) ?? 1700, y1: num(rd?["y1"]) ?? 1880) }
            else if let r0 = num(rd?["y0"]), let r1 = num(rd?["y1"]) { road = Road2(y0: r0, y1: r1) }
            if let r = road, !(r.y1 > r.y0) { road = nil }
            var view: (x0: CGFloat, x1: CGFloat) = (0, 1800)
            if let c = s["camera"] as? [String: Any], let x = num(c["x"]), let w = num(c["w"]), w >= 10 { view = (x, x + w) }

            // pieces
            var pieces: [(item: [String: Any], recipe: HouseRecipe)] = []
            var sources: [Int] = []                  // each piece's place in the scene's `pieces` as written (RM2)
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
                        sources.append(i)
                    }
                } else { problem("\(sl): pieces must be a list") }
            }
            // `on`: the piece's y, found as HouseScene finds it, in order
            var work = pieces.map(\.item)
            var kept: [(item: [String: Any], recipe: HouseRecipe)] = []
            var keptWork: [[String: Any]] = []       // each kept piece with its y as the loader resolved it
            var keptSources: [Int] = []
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
                if ok { kept.append(pieces[i]); keptWork.append(work[i]); keptSources.append(sources[i]) } else { work[i].removeValue(forKey: "y"); work[i]["on"] = nil; work[i]["x"] = nil }
            }
            // scene dictionary items: the kept pieces as written (`on` stays, HouseScene resolves it the same way)
            var base = kept.map(\.item)
            var index: [String: Int] = [:]
            for (i, it) in base.enumerated() { if let pid = it["id"] as? String { index[pid] = i } }
            var infos: [PieceInfo] = []
            for (i, k) in kept.enumerated() {
                let it = k.item, r = k.recipe, variant = it["variant"] as? String
                let sc = num(it["scale"]) ?? 1, use = it["use"] as? String ?? ""
                // a seat, and a thing to take: an interiors drawing, or a prop that is not cast, a setting or an animal (D-0040)
                let source = use.split(separator: "/").dropFirst().first.map(String.init) ?? ""
                let built = HouseRecipeDraw.placements(r, variants: variant.map { [$0] } ?? []).filter { !r.steps[$0.step].variant }.count
                infos.append(PieceInfo(base: i, id: it["id"] as? String, label: (it["id"] as? String) ?? "piece \(i + 1)", use: use, recipe: r,
                                       x: num(keptWork[i]["x"]) ?? 0, y: num(keptWork[i]["y"]) ?? 0, flip: (it["flip"] as? Bool) ?? false,
                                       layer: num(it["layer"]) ?? 0, variant: variant, glow: (it["glow"] as? Bool) ?? false,
                                       width: Loader.width(r, variant: variant, scale: sc),
                                       seatLike: source == "interiors" || (r.kind == "prop" && !["cast", "settings", "animals"].contains(source)),
                                       skipAll: Array(Set(((it["skip"] as? [Int]) ?? []) + Array(0..<built))).sorted(), scale: sc,
                                       grip: Self.gripPoint(r, x: num(keptWork[i]["x"]) ?? 0, y: num(keptWork[i]["y"]) ?? 0, scale: sc, flip: (it["flip"] as? Bool) ?? false),
                                       lean: num(it["lean"]) ?? 0, skip: Set((it["skip"] as? [Int]) ?? [])))
            }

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

            // who starts inside a vehicle (M3): each vehicle's driver, and an actor whose first action is an alight
            var insideOf: [String: String] = [:]
            for n in actorDicts.keys.sorted() {
                guard let dv = actorDicts[n]!["driver"] else { continue }
                guard let dn = dv as? String, let dd = actorDicts[dn], dn != n else {
                    problem("\(sl) actor \(n): driver must name another actor in this scene; it is ignored"); continue
                }
                _ = dd
                if let other = insideOf[dn] { problem("\(sl) actor \(n): \(dn) already drives \(other); driver is ignored"); continue }
                insideOf[dn] = n
            }
            if let list = s["actions"] as? [[String: Any]] {
                var decided = Set<String>()
                for a in list {
                    guard let who = a["actor"] as? String, actorDicts[who] != nil, !decided.contains(who) else { continue }
                    let v = (a["verb"] as? String)?.lowercased().trimmingCharacters(in: .whitespaces) ?? ""
                    if HouseReel.waitsInside(v, posed: a["pose"] != nil) { continue }
                    decided.insert(who)
                    if v == "alight", let f = a["from"] as? String, actorDicts[f] != nil, insideOf[who] == nil { insideOf[who] = f }
                }
            }
            var actorOrder: [(String, [String: Any])] = []
            for n in actorDicts.keys.sorted() {
                let label = "\(sl) actor \(n)"
                guard base.count + actorOrder.count < HouseReel.maxItems else { problem("\(label): a scene has at most \(HouseReel.maxItems) items; it is left out"); continue }
                actorOrder.append((n, actorDicts[n]!))
            }
            var actorItems: [(name: String, item: [String: Any], recipe: HouseRecipe, start: CGPoint)] = []
            var startsInside: [(name: String, item: [String: Any], recipe: HouseRecipe)] = []
            var drivers: [String: String] = [:]          // vehicle -> its driver, once both are kept
            for (n, d) in actorOrder {
                let label = "\(sl) actor \(n)"
                var dd = d; let holdsRaw = dd.removeValue(forKey: "holds")
                guard var c = cleanItem(dd, actor: true, label: label) else { continue }
                if let h = holdsRaw, let hh = holds(h, actor: c.recipe, label: label) { c.item["holds"] = hh }
                if index[n] != nil { problem("\(label): the name is also a piece's id; a camera fit names the piece") }
                // where it starts
                if let dv = d["driver"] as? String, insideOf[dv] == n {
                    if c.recipe.isVehicle { drivers[n] = dv } else { problem("\(label): driver is for vehicles; it is ignored") }
                }
                guard let sv = startDict[n] else {
                    if insideOf[n] != nil { startsInside.append((n, c.item, c.recipe)) } else { problem("\(label): has no start; it is left out") }
                    continue
                }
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
            // an actor who starts inside a vehicle and has no start starts at its door
            for it in startsInside {
                let vn = insideOf[it.name]!
                guard let v = actorItems.first(where: { $0.name == vn }), v.recipe.isVehicle else {
                    problem("\(sl) actor \(it.name): has no start, and \(vn) is not a vehicle in this scene to start in; it is left out"); continue
                }
                let vv: Set<String> = (v.item["variant"] as? String).map { [$0] } ?? []
                let vsp = HouseRig.span(v.recipe, variants: vv), vs = num(v.item["scale"]) ?? 1
                let door = v.recipe.vehicle?.door ?? CGPoint(x: (vsp.left + vsp.right) / 2, y: v.recipe.ground)
                let rv: Set<String> = (it.item["variant"] as? String).map { [$0] } ?? []
                let rsp = HouseRig.span(it.recipe, variants: rv), rs = num(it.item["scale"]) ?? 1
                let hx = HouseRig.hip(HouseRig.shown(it.recipe, variants: rv).map(\.add))?.x ?? (rsp.left + rsp.right) / 2
                let at = CGPoint(x: v.start.x + (door.x - vsp.left) * vs - (hx - rsp.left) * rs,
                                 y: v.start.y + (door.y - v.recipe.ground) * vs - HouseReel.doorBehind)
                actorItems.append((it.name, it.item, it.recipe, at))
            }
            for (vn, dn) in drivers where !actorItems.contains(where: { $0.name == dn && $0.recipe.isPerson }) {
                problem("\(sl) actor \(vn): driver \(dn) is not a person in this scene; it is ignored")
                drivers[vn] = nil
            }

            // the actors' actions
            var actions: [String: [[String: Any]]] = [:]
            var voices: [String: [[String: Any]]] = [:]       // actors off the picture, who only speak
            var total = 0
            if let raw = s["actions"] {
                if let list = raw as? [[String: Any]] {
                    for (i, a) in list.enumerated() {
                        let label = "\(sl) action \(i + 1)"
                        guard let who = a["actor"] as? String else { problem("\(label): needs an actor; it is left out"); continue }
                        guard actorDicts[who] != nil || Self.offstageVoice(a) else { problem("\(label): names \(who), who is not an actor in this scene; it is left out"); continue }
                        total += 1
                        guard total <= HouseReel.maxActions else { problem("\(sl): at most \(HouseReel.maxActions) actions; the rest are left out"); break }
                        if actorDicts[who] != nil { actions[who, default: []].append(a) } else { voices[who, default: []].append(a) }
                    }
                } else { problem("\(sl): actions must be a list") }
            }

            // base items for the actors, then the plan
            for it in actorItems {
                var item = it.item
                item["x"] = Double(it.start.x); item["y"] = Double(it.start.y)
                let variants: Set<String> = (it.item["variant"] as? String).map { [$0] } ?? []
                let scale = num(it.item["scale"]) ?? 1
                let sp = HouseRig.span(it.recipe, variants: variants)
                let hx = HouseRig.hip(HouseRig.shown(it.recipe, variants: variants).map(\.add))?.x ?? (sp.left + sp.right) / 2
                actors.append(Actor(name: it.name, recipe: it.recipe, variants: variants, scale: scale, index: base.count, start: it.start, segs: [],
                                    layer: num(it.item["layer"]) ?? 0, use: it.item["use"] as? String ?? "", holds0: it.item["holds"] as? [String: Any],
                                    hipL: (hx - sp.left) * scale, hipR: (sp.right - hx) * scale, width: (sp.right - sp.left) * scale,
                                    top: (HouseRig.shown(it.recipe, variants: variants).map(\.add.y).min() ?? it.recipe.ground) - it.recipe.ground,
                                    spanL: sp.left, spanR: sp.right,
                                    vehicle: it.recipe.isVehicle ? (it.recipe.vehicle ?? .plain) : nil, driver: drivers[it.name],
                                    head: it.item["head"] as? [String: Any]))
                index[it.name] = index[it.name] ?? base.count
                base.append(item)
            }
            guard !base.isEmpty else { problem("\(sl): nothing in it can be drawn; the scene is left out"); return nil }
            var parsed: [[Act]] = []
            let names = Set(actors.map(\.name))
            for a in actors { parsed.append(parseActions(name: a.name, recipe: a.recipe, actions[a.name] ?? [], scene: id, actorNames: names)) }
            // fliers (M6): where the ground starts, the height each is laid out at, and the picture's top for off-top
            let groundTop = frame == "room" ? HouseWorld.wallLine : HouseWorld.horizon
            var offTop = false
            for k in actors.indices where actors[k].recipe.flies {
                var ly: CGFloat? = nil
                let s0 = actors[k].start
                var box = (x0: s0.x, x1: s0.x, y1: s0.y)
                for act in parsed[k] where HouseReel.isFly(act.verb) {
                    ly = min(ly ?? s0.y, s0.y)
                    if case .point(let q)? = act.fly {
                        let y = act.land ? max(q.y, groundTop) : q.y
                        ly = min(ly!, y)
                        box = (min(box.x0, q.x), max(box.x1, q.x), max(box.y1, y))
                    }
                    if case .off? = act.fly { offTop = true }
                }
                actors[k].layoutY = ly
                if ly != nil { actors[k].fitBox = [Double(box.x0), Double(box.x1), Double(box.y1)] }
            }
            var viewTop = HouseWorld.horizon
            var flyX: (x0: CGFloat, x1: CGFloat)? = nil
            if offTop { (viewTop, flyX) = flyViewTop(s, base: base, actors: actors, index: index, frame: frame, time: time) }
            var sim = Sim(scene: id, actors: actors, pieces: infos, pieceByID: Dictionary(infos.compactMap { p in p.id.map { ($0, p.base) } }) { _, b in b }, acts: parsed, solver: reach)
            sim.road = road; sim.view = view; sim.groundTop = groundTop; sim.viewTop = viewTop
            // the water band (SW1): a sink or a swim's surface is its actor's own y where it starts, within the band
            if let wa = env?["water"] as? [Any], wa.count == 2, let w0 = num(wa[0]), let w1 = num(wa[1]) { sim.waterBand = (min(w0, w1), max(w0, w1)) }
            sim.flyView = view
            if let fx = flyX { sim.flyView = (min(view.x0, fx.x0), max(view.x1, fx.x1)) }
            for raw in (s["shots"] as? [Any]) ?? [] {
                if let p = (raw as? [String: Any])?["pan"] as? [String: Any], let x = num(p["x"]), let w = num(p["w"]), w >= 10 {
                    sim.flyView = (min(sim.flyView.x0, x), max(sim.flyView.x1, x + w))
                }
            }
            let played = sim.run()
            for k in actors.indices { actors[k].segs = played.segs[k]; actors[k].holdsAt = played.holdsAt[k]; actors[k].overlays = played.overlays[k] }
            if reach.capped { note("note: the reel has more than \(HouseReel.maxReachSolves) reaches to work out; the rest reach straight out") }
            for m in played.problems { problem(m) }
            for m in played.notes { note(m) }
            checkClimbs(actors, scene: id)
            // coasts (SL1): the frame keeps one size through a run, each sled and rider laid out at the highest point it
            // reaches, and a `fit` camera that names one counts the whole run
            for k in actors.indices where actors[k].layoutY == nil && actors[k].segs.contains(where: { $0.coast != nil }) {
                var xs: [CGFloat] = [actors[k].start.x], ys: [CGFloat] = [actors[k].start.y]
                for sg in actors[k].segs {
                    if let r = sg.coast {
                        for i in 0...16 { let q = r.pos(r.t0 + (r.t1 - r.t0) * Double(i) / 16); xs.append(q.x); ys.append(q.y) }
                    } else { xs += [sg.from.x, sg.to.x]; ys += [sg.from.y, sg.to.y] }
                }
                actors[k].layoutY = ys.min()
                actors[k].fitBox = [Double(xs.min()!), Double(xs.max()!), Double(ys.max()!)]
            }
            // in the water (SW1): the same for a ship going under and a swimmer (bobbing, jumping, rising out): the frame
            // keeps one size, each laid out at the highest point it reaches; a ship's lowest point is the surface it goes
            // under, as the part below is not drawn
            for k in actors.indices where actors[k].layoutY == nil && actors[k].segs.contains(where: { $0.sink != nil || $0.swim != nil }) {
                var xs: [CGFloat] = [actors[k].start.x], ys: [CGFloat] = [actors[k].start.y]
                for sg in actors[k].segs {
                    if let w = sg.sink {
                        xs += [w.from.x, w.to.x]; ys += [w.from.y, w.surface]
                    } else if sg.swim != nil {
                        for i in 0...16 { let q = HouseReel.state(actors[k], sg.t0 + (sg.t1 - sg.t0) * Double(i) / 16).pos; xs.append(q.x); ys.append(q.y) }
                    } else { xs += [sg.from.x, sg.to.x]; ys += [sg.from.y, sg.to.y] }
                }
                actors[k].layoutY = ys.min()
                actors[k].fitBox = [Double(xs.min()!), Double(xs.max()!), Double(ys.max()!)]
            }

            // text: balloons and riding captions on the scene's clock; an offstage voice has a clock of its own
            var balloons: [Balloon] = [], riding: [Caption] = []
            for (ai, list) in parsed.enumerated() {
                for act in list where (!act.balloon.isEmpty || act.caption != nil) && !sim.excluded.contains(sim.key(actors[ai], act.n)) {
                    guard let t0 = actors[ai].segs.first(where: { $0.n == act.n })?.t0 else { continue }
                    for p in act.balloon { balloons.append(Balloon(actor: ai, side: act.offstage, thought: act.think, text: p.text, t0: t0 + p.from, t1: t0 + p.to)) }
                    if let c = act.caption { riding.append(Caption(text: c, sound: false, t0: t0, t1: t0 + act.secs, rider: Rider(actor: ai, n: act.n))) }
                }
            }
            var voiceEnd = 0.0
            for name in voices.keys.sorted() {
                var t = 0.0
                for act in parseActions(name: name, recipe: nil, voices[name]!, scene: id, actorNames: names) {
                    if act.mark { problem("scene \(id) actor \(name) action \(act.n): \(name) is not in the scene, so the mark has no head to go on; it is ignored") }
                    for p in act.balloon { balloons.append(Balloon(actor: nil, side: act.offstage, thought: act.think, text: p.text, t0: t + p.from, t1: t + p.to)) }
                    t += act.secs
                }
                voiceEnd = max(voiceEnd, t)
            }
            balloons = balloons.enumerated().sorted { ($0.element.t0, $0.offset) < ($1.element.t0, $1.offset) }.map(\.element)
            let duration = max(1, actors.map { $0.segs.last?.t1 ?? 0 }.max() ?? 0, voiceEnd)
            // a coast that ends with cut is the last thing in its scene: the scene cuts away while it is still going (SL1)
            for a in actors {
                for sg in a.segs where sg.walk {
                    guard let r = sg.coast, r.seat == nil, r.cut, r.t1 < duration - 1e-9 else { continue }
                    problem("scene \(id) actor \(a.name) action \(sg.n): a coast that ends with cut must be the last thing in its scene, so the scene cuts away while it is still going; it ends at \(String(format: "%g", r.t1)) s and the scene goes on to \(String(format: "%g", duration)) s")
                }
            }
            var sceneCard: HouseCard? = nil
            if let cv = s["card"] { sceneCard = card(cv, what: "card", prefix: "\(sl): ") }
            var caps = riding
            if let cv = s["captions"] { caps += captions(cv, scene: sl, end: duration) }
            caps = caps.enumerated().sorted { ($0.element.t0, $0.offset) < ($1.element.t0, $1.offset) }.map(\.element)

            // marks (FORMAT-2 §3.6, D-0058): an action's for its length, and the scene's own list
            var marks: [Mark] = []
            func headless(_ ai: Int) -> Bool { !(actors[ai].recipe.isPerson && actors[ai].recipe.houseHead != nil) }
            for (ai, list) in parsed.enumerated() {
                for act in list where act.mark && !sim.excluded.contains(sim.key(actors[ai], act.n)) {
                    if headless(ai) { problem("scene \(id) actor \(actors[ai].name) action \(act.n): \(actors[ai].name) has no house head for the mark; it is ignored"); continue }
                    guard let t0 = actors[ai].segs.first(where: { $0.n == act.n })?.t0 else { continue }
                    marks.append(Mark(actor: ai, t0: t0, t1: t0 + act.secs, rider: Rider(actor: ai, n: act.n)))
                }
            }
            if let mv = s["marks"] { marks += sceneMarks(mv, scene: id, actors: actors, end: duration, headless: headless) }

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
                var plan = Plan(id: id, title: "", duration: duration, template: template, base: base, actors: actors, hasCamera: camera != nil,
                                hidden: played.hidden.map { (index: infos[$0.piece].base, from: $0.t, skip: infos[$0.piece].skipAll) },
                                card: sceneCard, balloons: balloons, captions: caps, rides: played.rides, marks: marks)
                if let sv = s["shots"] { shots(sv, into: &plan, scene: sl, pieces: infos) }
                plan.pieceSources = keptSources
                plan.pieceGrounds = keptWork.map { num($0["y"]) ?? 0 }
                plan.pieceSeats = infos.map(\.isSeat)
                plan.road = road
                return plan
            } catch { problem("\(sl): \(error); the scene is left out"); return nil }
        }

        /// The top of a scene's picture in world y, for a fly off-top (M6): its camera's top, or the top of the frame
        /// as laid out at its start, and above any pan's top; and, with a `fit` or no camera, the frame's x span, for
        /// off-left and off-right. Worked out quietly: the scene's own reading reports what
        /// is wrong with its camera and shots.
        func flyViewTop(_ s: [String: Any], base: [[String: Any]], actors: [Actor], index: [String: Int], frame: String, time: String) -> (CGFloat, (x0: CGFloat, x1: CGFloat)?) {
            var top = HouseWorld.horizon - 600
            var xs: (x0: CGFloat, x1: CGFloat)? = nil
            let c = s["camera"] as? [String: Any]
            if let c = c, c["fit"] == nil, num(c["x"]) != nil, let y = num(c["y"]), let w = num(c["w"]), w >= 10 { top = y - 30 }
            else {
                var sc: [String: Any] = ["id": "fly", "time": time, "frame": frame, "items": base]
                if let names = c?["fit"] as? [String] {
                    let idx = names.prefix(HouseReel.maxItems).compactMap { index[$0] }
                    if !idx.isEmpty { var cam: [String: Any] = ["fit": idx]; if let p = num(c?["pad"]) { cam["pad"] = Double(p) }; sc["camera"] = cam }
                }
                if var scene = try? HouseScene(json: ["format": HouseScene.format, "scene": sc]) {
                    var items = base
                    for a in actors {
                        if let ly = a.layoutY { items[a.index]["_layoutY"] = Double(ly) }
                        if let b = a.fitBox { items[a.index]["_fitBox"] = b }
                    }
                    scene.items = items
                    let rs = recipes
                    if let f = try? scene.render({ key in guard let r = rs[key] else { throw HouseRecipeError.bad("drawing \(key)") }; return r }, layoutOnly: true) {
                        top = f.viewBox.minY; xs = (f.viewBox.minX, f.viewBox.maxX)
                    }
                }
            }
            for raw in (s["shots"] as? [Any]) ?? [] {
                if let p = (raw as? [String: Any])?["pan"] as? [String: Any], let y = num(p["y"]) { top = min(top, y - 30) }
            }
            return (top, xs)
        }

        // MARK: camera moves (M5)

        /// A scene's `shots`, read (FORMAT-2 §14.2): each a pan from where the camera is when it starts. Each start is
        /// worked out in order, from the scene's camera (a `fit` as it frames the scene then) or the pan before.
        mutating func shots(_ v: Any, into p: inout Plan, scene sl: String, pieces: [PieceInfo]) {
            guard let list = v as? [Any] else { problem("\(sl): shots must be a list; there are no shots"); return }
            if list.count > HouseReel.maxItems { problem("\(sl): a scene has at most \(HouseReel.maxItems) shots; the rest are left out") }
            var read: [(at: Double, seconds: Double, to: (x: CGFloat, y: CGFloat, w: CGFloat), n: Int)] = []
            for (i, raw) in list.prefix(HouseReel.maxItems).enumerated() {
                let label = "\(sl) shot \(i + 1)"
                guard let d = raw as? [String: Any] else { problem("\(label): must be a block of fields; it is left out"); continue }
                if d["shot"] != nil { problem("\(label): house reels have no cuts between shots yet; only a camera move (\"pan\") works here; it is left out"); continue }
                for k in d.keys.sorted() where !HouseReel.shotKeys.contains(k) { problem("\(label): \"\(k)\" is not used here; it is ignored") }
                guard let an = num(d["at"]), an >= 0, an <= CGFloat(StagePlay.maxActionSeconds) else {
                    problem("\(label): needs an at, the scene second it starts (a number from 0 to \(Int(StagePlay.maxActionSeconds))); it is left out"); continue
                }
                guard let sn = num(d["seconds"]), sn > 0, sn <= CGFloat(StagePlay.maxActionSeconds) else {
                    problem("\(label): needs seconds, how long the move takes (a number above 0, and at most \(Int(StagePlay.maxActionSeconds))); it is left out"); continue
                }
                guard let pv = d["pan"] as? [String: Any] else { problem("\(label): needs a pan, where the camera ends: { \"x\", \"y\", \"w\" }; it is left out"); continue }
                for k in pv.keys.sorted() where !HouseReel.panKeys.contains(k) { problem("\(label): pan \"\(k)\" is not used; it is ignored") }
                guard let x = num(pv["x"]), let y = num(pv["y"]), let w = num(pv["w"]) else {
                    problem("\(label): pan needs x, y and w, numbers, as a camera; it is left out"); continue
                }
                guard w >= 10 else { problem("\(label): pan w must be at least 10, as a camera's (it is \(String(format: "%g", Double(w)))); it is left out"); continue }
                guard p.hasCamera else { problem("\(label): a pan needs the scene to have a camera to start from (x, y and w, or fit); it is left out"); continue }
                let at = Double(an), secs = Double(sn)
                guard at < p.duration else {
                    problem("\(label): starts after the scene's actions end (at \(String(format: "%g", at)); they last \(String(format: "%g", p.duration))); it is left out"); continue
                }
                if at + secs > p.duration + 1e-9 {
                    problem("\(label): runs past the end of the scene (to \(String(format: "%g", at + secs)) seconds; the scene's actions last \(String(format: "%g", p.duration))); the scene ends before the camera gets there")
                }
                read.append((at, secs, (x, y, w), i + 1))
            }
            read = read.enumerated().sorted { ($0.element.at, $0.offset) < ($1.element.at, $1.offset) }.map(\.element)
            let anyone = p.actors.contains { $0.recipe.isPerson } || pieces.contains { $0.recipe.isPerson }
            let x0 = pieces.map(\.x).min(), x1 = pieces.map { $0.x + $0.width }.max()
            for e in read {
                // where the camera is as the move starts: the pan before, or the scene's own camera as it frames then
                var from: (x: CGFloat, y: CGFloat, w: CGFloat)
                if let c = HouseReel.panCamera(p, e.at) { from = c }
                else if let f = try? HouseReel.render(p, t: e.at, recipes: recipes, layoutOnly: true) {
                    from = (f.viewBox.minX, f.viewBox.minY + 30, f.viewBox.width)
                } else { problem("\(sl) shot \(e.n): the camera cannot be worked out where it starts; it is left out"); continue }
                p.pans.append(Pan(at: e.at, seconds: e.seconds, from: from, to: e.to, source: e.n - 1))
                let label = "\(sl) shot \(e.n)"
                // D-0060's rule at every moment: w is eased from one end to the other, so the narrowest is at an end
                let narrow = min(from.w, e.to.w)
                if anyone && narrow < HouseReel.leastWidth - 1e-9 {
                    note("note: \(label): the pan is \(String(format: "%g", Double((narrow * 10).rounded() / 10))) wide at its narrowest, so a grown-up takes up \(String(format: "%.1f", Double(HouseReel.grownUp / (narrow * 9 / 16) * 100)))% of the picture's height (the house rule is at most 30%: a w of at least \(Int(HouseReel.leastWidth.rounded(.up))))")
                }
                // where the dressing stops (D-0071): x is eased from one end to the other, so the widest view is at the ends
                if let a = x0, let b = x1 {
                    let v0 = min(from.x, e.to.x), v1 = max(from.x + from.w, e.to.x + e.to.w)
                    if v0 < a - 1e-9 || v1 > b + 1e-9 {
                        func g(_ v: CGFloat) -> String { String(format: "%g", Double((v * 10).rounded() / 10)) }
                        note("note: \(label): the pan shows x \(g(v0)) to \(g(v1)), past where the scene's pieces stop (x \(g(a)) to \(g(b))); the ground there is bare")
                    }
                }
            }
        }

        // MARK: an actor's actions, read

        /// One actor's actions, each checked on its own: its verb, seconds, facing, pose and the keys its verb uses. An
        /// action that cannot be read is reported and left out.
        mutating func parseActions(name: String, recipe: HouseRecipe?, _ list: [[String: Any]], scene: String, actorNames: Set<String>) -> [Act] {
            var out: [Act] = []
            for (i, d) in list.enumerated() {
                let label = "scene \(scene) actor \(name) action \(i + 1)"
                for k in d.keys.sorted() where !HouseReel.actionKeys.contains(k) { problem("\(label): \"\(k)\" is not used here; it is ignored") }
                guard let verb = d["verb"] as? String else { problem("\(label): needs a verb; it is left out"); continue }
                let word = verb.lowercased().trimmingCharacters(in: .whitespaces)
                let textVerb = StageKit.houseMove(word)?.family == .text  // read here, so staging/1's verb table is untouched
                let carVerb = HouseReel.vehicleVerbs.contains(word) || HouseReel.riderVerbs.contains(word)
                let climbVerb = HouseReel.isClimb(word)
                let flyVerb = HouseReel.isFly(word)
                let coastVerb = HouseCoast.isCoast(word)
                let sinkVerb = HouseWater.isSink(word), swimVerb = HouseWater.isSwim(word)
                let waterVerb = sinkVerb || swimVerb
                let holdVerb = HouseReel.isHold(word)
                let walking = !holdVerb && !textVerb && !carVerb && !climbVerb && !flyVerb && !coastVerb && !waterVerb && HouseReel.walks(verb)
                var given: Double? = nil
                if let sv = d["seconds"] {
                    guard let n = num(sv), n >= 0, n <= CGFloat(StagePlay.maxActionSeconds) else {
                        problem("\(label): seconds must be a number from 0 to \(Int(StagePlay.maxActionSeconds)); it is left out"); continue
                    }
                    given = Double(n)
                }
                let secs = given ?? HouseReel.defaultSeconds
                var face: Bool? = nil
                if let f = d["facing"], recipe != nil {
                    guard let fs = f as? String, ["left", "right"].contains(fs) else { problem("\(label): facing must be left or right; it is left out"); continue }
                    face = fs == "left"
                }
                // as written: any word in StageKit.allMoves (a 0.1.0 verb comes back from resolveVerb as written too)
                let (resolved, how) = StageKit.houseMove(word) != nil ? (word, "as written") : StagePlay.resolveVerb(verb)
                if how != "as written" { fallback("fallback: verb \(verb) -> \(resolved) (\(how); scene \(scene))") }
                var act = Act(n: i + 1, verb: resolved, secs: secs, face: face)
                if textVerb {
                    guard let tv = d["text"] as? String, !tv.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
                        problem("\(label): \(resolved) needs a \"text\" that is not empty; it is left out"); continue
                    }
                    if HouseText.split(tv).count > HouseText.maxPieces { problem("\(label): the text is too long (more than \(HouseText.maxPieces) balloons); the rest is left out") }
                    let ps = HouseText.pieces(tv, seconds: given)
                    if ps.count > 1 { note("note: \(label): the text is split into \(ps.count) balloons") }
                    if given != nil, let m = HouseText.readingNote(label, balloons: ps) { note(m) }
                    act.balloon = ps; act.think = word == "think"
                    act.secs = given ?? (ps.last?.to ?? 0)
                } else if holdVerb {
                    // the holding word (HL1, FORMAT-2 §21): it keeps the pose they are in and never moves anyone
                    if d["to"] != nil { problem("\(label): \"to\" is not used on hold; a hold never moves anyone (walk first, then hold); it is ignored") }
                    if d["pose"] != nil { problem("\(label): \"pose\" is not used on hold; a hold keeps the pose \(name) is in (use stand with a pose to change it); it is ignored") }
                } else if walking {
                    guard let arr = d["to"] as? [Any], arr.count == 2, let x = num(arr[0]), let y = num(arr[1]) else {
                        problem("\(label): a walk needs a \"to\" of [x, y]; it is left out"); continue
                    }
                    act.to = CGPoint(x: x, y: y)
                } else if carVerb {
                    // the vehicle words (M3): where a drive or park goes, the vehicle a person boards or leaves
                    if resolved == "drive" || resolved == "park" {
                        if let tv = d["to"] {
                            if let x = num(tv) { act.road = .x(x) }
                            else if let arr = tv as? [Any], arr.count == 2, let x = num(arr[0]), let y = num(arr[1]) { act.road = .point(CGPoint(x: x, y: y)) }
                            else if let w = tv as? String, ["road-left", "road-right"].contains(w) { act.road = .off(left: w == "road-left") }
                            else { problem("\(label): a \(resolved)'s \"to\" must be an x, an [x, y], road-left or road-right; it is left out"); continue }
                        } else if resolved == "drive" {
                            problem("\(label): a drive needs a \"to\": an x, an [x, y], road-left or road-right; it is left out"); continue
                        }
                    } else if resolved == "board" {
                        guard let iv = d["into"] as? String, !iv.isEmpty else {
                            problem("\(label): a board needs an \"into\" naming a vehicle in the scene; it is left out"); continue
                        }
                        act.into = iv
                    } else if resolved == "alight" {
                        if let fv = d["from"] {
                            guard let f = fv as? String, !f.isEmpty else { problem("\(label): an alight's \"from\" must name a vehicle in the scene; it is left out"); continue }
                            act.from = f
                        }
                        guard let arr = d["to"] as? [Any], arr.count == 2, let x = num(arr[0]), let y = num(arr[1]) else {
                            problem("\(label): an alight needs a \"to\" of [x, y], where the person walks once out; it is left out"); continue
                        }
                        act.to = CGPoint(x: x, y: y)
                    } else if d["to"] != nil {
                        problem("\(label): \"to\" is not used on \(resolved); it is ignored")
                    }
                    if resolved != "board", d["into"] != nil { problem("\(label): \"into\" is for board; it is ignored") }
                    if resolved != "alight", d["from"] != nil { problem("\(label): \"from\" is for alight; it is ignored") }
                    if d["pose"] != nil { problem("\(label): \"pose\" is not used on \(resolved); it is ignored") }
                } else if climbVerb {
                    // the climbing word (M5, FORMAT-2 §14.1): the ladder, and the rung the hands end on
                    climbs += 1
                    guard climbs <= HouseClimb.maxClimbs else {
                        problem("\(label): the reel has more than \(HouseClimb.maxClimbs) climbs; this one is left out"); continue
                    }
                    guard let ov = d["on"] as? String, !ov.isEmpty else {
                        problem("\(label): a climb needs an \"on\" naming a ladder piece in the scene; it is left out"); continue
                    }
                    act.on = ov
                    if let tv = d["to"] {
                        guard let k = num(tv), k == k.rounded(), k >= 1, k <= 10_000 else {
                            problem("\(label): a climb's \"to\" must be a rung, a whole number from 1 (the bottom rung); it is left out"); continue
                        }
                        act.rung = Int(k)
                    }
                    if d["pose"] != nil { problem("\(label): \"pose\" is not used on climb; the climb poses the climber; it is ignored") }
                } else if flyVerb {
                    // the flying word (M6, FORMAT-2 §15.2): where it goes, and whether it lands there
                    guard let tv = d["to"] else {
                        problem("\(label): a fly needs a \"to\": an [x, y], off-left, off-right or off-top; it is left out"); continue
                    }
                    if let arr = tv as? [Any], arr.count == 2, let x = num(arr[0]), let y = num(arr[1]) { act.fly = .point(CGPoint(x: x, y: y)) }
                    else if let w = tv as? String, ["off-left", "off-right", "off-top"].contains(w) { act.fly = .off(w) }
                    else if let w = tv as? String, w.contains(".") {
                        problem("\(label): a fly's \"to\" names the spot \(w), but house drawings have no spots yet; use an [x, y]; it is left out"); continue
                    } else { problem("\(label): a fly's \"to\" must be an [x, y], off-left, off-right or off-top; it is left out"); continue }
                    if let lv = d["land"] {
                        if let l = lv as? Bool, CFGetTypeID(lv as CFTypeRef) == CFBooleanGetTypeID() {
                            if l, case .off(let w)? = act.fly { problem("\(label): a fly \(w) leaves the picture, so it cannot land; land is ignored") }
                            else { act.land = l }
                        } else { problem("\(label): land must be true or false; it is ignored") }
                    }
                    if d["pose"] != nil { problem("\(label): \"pose\" is not used on fly; it is ignored") }
                } else if coastVerb {
                    // the coasting word (SL1, D-0068): the slope, who rides, where it ends and how
                    coasts += 1
                    guard coasts <= HouseCoast.maxCoasts else {
                        problem("\(label): the reel has more than \(HouseCoast.maxCoasts) coasts; this one is left out"); continue
                    }
                    guard let dv = d["down"] else {
                        problem("\(label): a coast needs a \"down\": a piece whose drawing has a slope, or a line [[x, y], …] top first; it is left out"); continue
                    }
                    if let id = dv as? String, !id.isEmpty { act.down = .piece(id) }
                    else if let arr = dv as? [Any], arr.count >= 2, arr.count <= HouseCoast.maxPoints {
                        let pts = arr.compactMap { e -> CGPoint? in
                            guard let q = e as? [Any], q.count == 2, let x = num(q[0]), let y = num(q[1]) else { return nil }
                            return CGPoint(x: x, y: y)
                        }
                        guard pts.count == arr.count else {
                            problem("\(label): a coast's \"down\" line must be points of [x, y]; it is left out"); continue
                        }
                        act.down = .line(pts)
                    } else {
                        problem("\(label): a coast's \"down\" must name a piece, or be a line of 2 to \(HouseCoast.maxPoints) points [x, y]; it is left out"); continue
                    }
                    if let rv = d["riders"] {
                        guard let rs = rv as? [Any], rs.allSatisfy({ ($0 as? String).map { !$0.isEmpty } ?? false }) else {
                            problem("\(label): a coast's \"riders\" must be a list of actors' names; it is left out"); continue
                        }
                        var seen = Set<String>()
                        for r in rs.compactMap({ $0 as? String }) {
                            if !seen.insert(r).inserted { problem("\(label): \(r) is named twice in riders; once is kept"); continue }
                            act.riders.append(r)
                        }
                    }
                    if let tv = d["to"] {
                        guard let x = num(tv) else { problem("\(label): a coast's \"to\" must be an x on the slope; it is left out"); continue }
                        act.coastTo = x
                    }
                    if let ev = d["ends"] {
                        if let e = ev as? String, ["rest", "cut"].contains(e) { act.cut = e == "cut" }
                        else { problem("\(label): ends must be rest or cut; rest is used") }
                    }
                    if d["pose"] != nil { problem("\(label): \"pose\" is not used on coast; it is ignored") }
                } else if waterVerb {
                    // the water words (SW1): a vehicle `sink`s, a person `swim`s; where, how deep and how it begins
                    if let r = recipe {
                        if sinkVerb, !r.isVehicle {
                            problem("\(label): \(name) is \(r.isPerson ? "a person" : r.kind == "animal" ? "an animal" : "not a vehicle"); only a vehicle (a ship, a submarine) sinks; it is left out"); continue
                        }
                        if sinkVerb, r.flies {
                            problem("\(label): \(name) flies (moves_by fly); sink is for a vehicle on the water, such as a ship; it is left out"); continue
                        }
                        if swimVerb, !r.isPerson {
                            problem("\(label): \(name) is \(r.isVehicle ? "a vehicle" : r.kind == "animal" ? "an animal" : "not a person"); only a person swims; it is left out"); continue
                        }
                    }
                    let what = sinkVerb ? "sink" : "swim"
                    if sinkVerb {
                        sinks += 1
                        guard sinks <= HouseWater.maxSinks else {
                            problem("\(label): the reel has more than \(HouseWater.maxSinks) sinks; this one is left out"); continue
                        }
                        if let hv = d["how"] {
                            guard let h = hv as? String, ["plunge", "dive"].contains(h) else {
                                problem("\(label): a sink's \"how\" must be plunge or dive; it is left out"); continue
                            }
                            act.how = h
                        }
                        if let dv = d["depth"] {
                            guard let x = num(dv), x > 0 else {
                                problem("\(label): a sink's \"depth\" must be a number above 0 (world units below the surface); it is left out"); continue
                            }
                            act.depth = x
                        }
                    } else {
                        swims += 1
                        guard swims <= HouseWater.maxSwims else {
                            problem("\(label): the reel has more than \(HouseWater.maxSwims) swims; this one is left out"); continue
                        }
                        if let sv = d["start"] {
                            guard let st = sv as? String, ["in", "jump", "wade"].contains(st) else {
                                problem("\(label): a swim's \"start\" must be in, jump or wade; it is left out"); continue
                            }
                            act.swimStart = st
                        }
                    }
                    if let sv = d["surface"] {
                        guard let y = num(sv) else { problem("\(label): a \(what)'s \"surface\" must be a number (the water's y in scene units); it is left out"); continue }
                        act.surface = y
                    }
                    if let tv = d["to"] {
                        if let x = num(tv) { act.waterTo = x }
                        else if swimVerb, let arr = tv as? [Any], arr.count == 2, let x = num(arr[0]), num(arr[1]) != nil { act.waterTo = x }
                        else {
                            problem("\(label): a \(what)'s \"to\" must be an x\(swimVerb ? " (or an [x, y], whose x is used)" : ""); it is left out"); continue
                        }
                    }
                    if d["pose"] != nil { problem("\(label): \"pose\" is not used on \(what); it is ignored") }
                    if sinkVerb, d["facing"] != nil { problem("\(label): \"facing\" is not used on sink; it is ignored"); act.face = nil }
                    if secs == 0 { note("note: \(label): a \(what) of 0 seconds puts \(name) at its end at once") }
                    if sinkVerb, act.how != "dive", secs > 0, secs < HouseWater.shortPlunge {
                        note("note: \(label): a plunge of \(String(format: "%g", secs)) seconds is quick; a ship going down takes at least \(String(format: "%g", HouseWater.shortPlunge)) seconds to read")
                    }
                }
                if !coastVerb {
                    for k in ["down", "riders", "ends"] where d[k] != nil { problem("\(label): \"\(k)\" is for coast; it is ignored") }
                }
                for k in ["how", "depth"] where !sinkVerb && d[k] != nil { problem("\(label): \"\(k)\" is for sink; it is ignored") }
                if !swimVerb, d["start"] != nil { problem("\(label): \"start\" is for swim; it is ignored") }
                if !waterVerb, d["surface"] != nil { problem("\(label): \"surface\" is for sink and swim; it is ignored") }
                if !flyVerb, d["land"] != nil { problem("\(label): \"land\" is for fly; it is ignored") }
                if !carVerb {
                    for k in ["into", "from"] where d[k] != nil { problem("\(label): \"\(k)\" is for \(k == "into" ? "board" : "alight"); it is ignored") }
                }
                if !walking, !holdVerb, !carVerb, !climbVerb, !flyVerb, !coastVerb, !waterVerb, recipe != nil, let pv = d["pose"] {
                    guard let rc = recipe, let q = pose(pv, recipe: rc, label: label) else { continue }
                    act.pose = q
                }
                for (key, verbName) in [("on", "sit"), ("what", "take")] {
                    guard let v = d[key], !(climbVerb && key == "on") else { continue }
                    if resolved != verbName { problem("\(label): \"\(key)\" is for \(verbName); it is ignored"); continue }
                    guard let s = v as? String else { problem("\(label): \"\(key)\" must be \(key == "on" ? "\"ground\" or a piece's id" : "a piece's id"); it is ignored"); continue }
                    if key == "on" { act.on = s } else { act.what = s }
                }
                // a seat number on a drawing with seats (FORMAT-2 §20.3); its range is checked against the drawing when played
                if let sv = d["seat"] {
                    if resolved != "sit" { problem("\(label): \"seat\" is for sit; it is ignored") }
                    else if act.on == nil || act.on == "ground" { problem("\(label): \"seat\" needs an \"on\" naming a piece with seats; it is ignored") }
                    else if let k = num(sv), !isBool(sv), k == k.rounded(), k >= 1, k <= CGFloat(HouseSeat.maxSeats) { act.seat = Int(k) }
                    else { problem("\(label): seat must be a whole number from 1 to the drawing's seat count; it is ignored") }
                }
                if resolved == "give", let v = d["to"] {
                    if let s = v as? String { act.giveTo = s } else { problem("\(label): a give's \"to\" must be an actor's name; it is ignored") }
                }
                // text: who a say turns to, where from, and what rides on other actions
                if recipe == nil {
                    for k in ["pose", "facing", "to"] where d[k] != nil { problem("\(label): an offstage voice is not drawn; \"\(k)\" is ignored") }
                }
                if let mv = d["mark"] {
                    if let ms = mv as? String, HouseHorns.resolve(ms) != nil { act.mark = true }
                    else { problem("\(label): mark \(Self.markName(mv)) is not a mark (only horns, also read as devil-ears or anti-halo); it is ignored") }
                }
                if textVerb {
                    if let ov = d["offstage"] {
                        if let o = ov as? String, let side = HouseText.Side(rawValue: o) { act.offstage = side }
                        else { problem("\(label): offstage must be left or right; it is ignored") }
                    }
                    if recipe != nil, let tv = d["to"] {
                        if let s = tv as? String {
                            if s == name { problem("\(label): to names \(s), the speaker; it is ignored") }
                            else if actorNames.contains(s) { act.toName = s }
                            else { problem("\(label): to names \(s), who is not an actor in this scene; it is ignored") }
                        } else { problem("\(label): a \(resolved)'s \"to\" must be an actor's name; it is ignored") }
                    }
                    for k in ["say", "caption"] where d[k] != nil { problem("\(label): \"\(k)\" is not used on \(resolved); it is ignored") }
                } else {
                    for k in ["text", "offstage"] where d[k] != nil { problem("\(label): \"\(k)\" is for say and think; it is ignored") }
                    if d["to"] is String, !walking, !holdVerb, !carVerb, !climbVerb, !flyVerb, !coastVerb, !waterVerb, resolved != "give" {
                        problem("\(label): \"to\" as an actor's name is for say, think and give; it is ignored")
                    }
                    if let sv = d["say"] {
                        if let s = sv as? String, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            if HouseText.split(s).count > HouseText.maxPieces { problem("\(label): the text is too long (more than \(HouseText.maxPieces) balloons); the rest is left out") }
                            let ps = HouseText.pieces(s)
                            if ps.count > 1 { note("note: \(label): the text is split into \(ps.count) balloons") }
                            act.balloon = ps
                        } else { problem("\(label): say must be text that is not empty; it is ignored") }
                    }
                    if let cv = d["caption"] {
                        if let s = cv as? String, !s.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                            var c = s.trimmingCharacters(in: .whitespacesAndNewlines)
                            if c.count > HouseText.maxCaptionChars {
                                problem("\(label): the caption is longer than \(HouseText.maxCaptionChars) characters; the rest is left out")
                                c = String(c.prefix(HouseText.maxCaptionChars))
                            }
                            act.caption = c
                        }
                        else { problem("\(label): caption must be text that is not empty; it is ignored") }
                    }
                }
                out.append(act)
            }
            return out
        }
    }
}

// MARK: reaching: a pose that puts the near hand on a point

extension HouseReel {
    /// The near arm of a drawing, ready to find where its hand goes for a lean, an arm and an elbow (HouseRig.handPoint's
    /// work, done once, so a search can ask many times).
    struct ReachRig {
        let left: CGFloat, right: CGFloat, ground: CGFloat
        let c: CGPoint, p: CGPoint, end: CGPoint, hip: CGPoint?

        init?(_ r: HouseRecipe, variants: Set<String>) {
            let s = HouseRig.shown(r, variants: variants).map(\.add)
            guard let arm = s.first(where: { $0.part == "arm-near" }) else { return nil }
            let c0 = CGPoint(x: arm.x + arm.w / 2, y: arm.y + arm.h / 2), p0 = arm.pivot
            let own = HouseRig.turn(arm.rotate, about: c0)
            let ends = [CGPoint(x: c0.x, y: arm.y + arm.h).applying(own), CGPoint(x: c0.x, y: arm.y).applying(own)]
            func d2(_ e: CGPoint) -> CGFloat { (e.x - p0.x) * (e.x - p0.x) + (e.y - p0.y) * (e.y - p0.y) }
            c = c0; p = p0
            end = d2(ends[1]) > d2(ends[0]) ? ends[1] : ends[0]
            hip = HouseRig.hip(s)
            let sp = HouseRig.span(r, variants: variants)
            left = sp.left; right = sp.right; ground = r.ground
        }

        /// The hand in drawing units.
        func hand(lean: CGFloat, arm: CGFloat, elbow: CGFloat, bob: CGFloat) -> CGPoint {
            var e = end
            if elbow != 0 { e = e.applying(HouseRig.turn(-elbow, about: c)) }
            e = e.applying(HouseRig.turn(-arm, about: p))
            if lean != 0, let h = hip { e = e.applying(HouseRig.turn(lean, about: h)) }
            return CGPoint(x: e.x, y: e.y + bob)
        }

        /// The hand in world units for a figure standing at `pos` (its left edge and ground line), as HouseScene places it.
        func world(_ q: HousePose, pos: CGPoint, flip: Bool, scale: CGFloat) -> CGPoint {
            world(lean: q.lean, arm: q.arm[.near] ?? 0, elbow: q.elbow[.near] ?? 0, bob: q.bob, drop: q.drop, pos: pos, flip: flip, scale: scale)
        }
        func world(lean: CGFloat, arm: CGFloat, elbow: CGFloat, bob: CGFloat, drop: CGFloat, pos: CGPoint, flip: Bool, scale: CGFloat) -> CGPoint {
            let h = hand(lean: lean, arm: arm, elbow: elbow, bob: bob)
            let fx = flip ? left + right - h.x : h.x
            return CGPoint(x: pos.x + (fx - left) * scale, y: pos.y + (h.y - ground + drop) * scale)
        }
    }

    /// A reach pose: `base` with the lean, the near arm and elbow, and a crouch (legs and drop part of the way to
    /// kneeling) that put the near hand nearest `target` (world units), for an actor standing at `pos` facing `flip`.
    /// The search is coarse and then fine. Coarse: lean 0 to `reachLeanMax` by 10, arm -40 to 160 by 10, elbow 0 to 60
    /// by 15, crouch 0, a half, 1 (only if `crouch`). Fine, around the best: lean and arm 10 either way by 2, elbow 15
    /// by 5, crouch by a quarter within a half. The cost is the distance, plus 0.05 a degree of lean, plus 5 a unit of
    /// crouch. Nil for a drawing with no near arm.
    static func solveReach(_ a: Actor, base: HousePose, pos: CGPoint, flip: Bool, target: CGPoint, crouch: Bool, rig given: ReachRig? = nil) -> (pose: HousePose, distance: CGFloat)? {
        guard let rig = given ?? ReachRig(a.recipe, variants: a.variants), let kneel = try? HousePose(named: "kneel") else { return nil }
        typealias Cand = (cost: CGFloat, dist: CGFloat, lean: CGFloat, arm: CGFloat, elbow: CGFloat, crouch: CGFloat)
        var best: Cand? = nil
        func search(_ crouches: [CGFloat], _ leans: [CGFloat], _ arms: [CGFloat], _ elbows: [CGFloat]) {
            for c in crouches {
                let drop = base.drop + (kneel.drop - base.drop) * c
                for lean in leans {
                    for arm in arms {
                        for elbow in elbows {
                            let h = rig.world(lean: lean, arm: arm, elbow: elbow, bob: base.bob, drop: drop, pos: pos, flip: flip, scale: a.scale)
                            let d = hypot(h.x - target.x, h.y - target.y)
                            let cost = d + 0.05 * lean + 5 * c
                            if best == nil || cost < best!.cost { best = (cost, d, lean, arm, elbow, c) }
                        }
                    }
                }
            }
        }
        func span(_ centre: CGFloat, _ half: CGFloat, _ step: CGFloat, _ lo: CGFloat, _ hi: CGFloat) -> [CGFloat] {
            Array(stride(from: max(lo, centre - half), through: min(hi, centre + half), by: step))
        }
        search(crouch ? [0, 0.5, 1] : [0], Array(stride(from: 0, through: HouseReel.reachLeanMax, by: 10)),
               Array(stride(from: -40, through: 160, by: 10)), Array(stride(from: 0, through: 60, by: 15)))
        guard let c0 = best else { return nil }
        search(crouch ? span(c0.crouch, 0.5, 0.25, 0, 1) : [0], span(c0.lean, 10, 2, 0, HouseReel.reachLeanMax),
               span(c0.arm, 10, 2, -40, 160), span(c0.elbow, 15, 5, 0, 60))
        guard let b = best else { return nil }
        var q = base
        q.lean = b.lean; q.arm[.near] = b.arm; q.elbow[.near] = b.elbow
        if b.crouch > 0 {
            for side in HouseSide.allCases {
                q.leg[side] = (base.leg[side] ?? 0) + ((kneel.leg[side] ?? 0) - (base.leg[side] ?? 0)) * b.crouch
                q.knee[side] = (base.knee[side] ?? 0) + ((kneel.knee[side] ?? 0) - (base.knee[side] ?? 0)) * b.crouch
            }
            q.drop = base.drop + (kneel.drop - base.drop) * b.crouch
        }
        return (q, b.dist)
    }

    /// The reach searches of one reel: each distinct question is worked out once (the rounds of a scene ask the same
    /// ones again), and at most `maxReachSolves` are worked out in all; past that nothing is solved, and callers keep
    /// the fixed reach.
    final class ReachSolver {
        private var cache: [String: (pose: HousePose, distance: CGFloat)?] = [:]
        private(set) var capped = false
        /// Searches actually run (not answered from the memo): never more than `maxReachSolves` (VT1's test counts them).
        private(set) var solves = 0

        func solve(_ a: Actor, base: HousePose, pos: CGPoint, flip: Bool, target: CGPoint, crouch: Bool, rig: ReachRig? = nil) -> (pose: HousePose, distance: CGFloat)? {
            func j(_ d: [HouseSide: CGFloat]) -> String { HouseSide.allCases.map { "\(d[$0] ?? 0)" }.joined(separator: ",") }
            let key = "\(a.use)|\(a.variants.sorted().joined(separator: ","))|\(a.scale)|\(target.x),\(target.y)|\(pos.x),\(pos.y)|\(flip)|\(crouch)|\(base.lean),\(base.drop),\(base.bob)|\(j(base.arm))|\(j(base.elbow))|\(j(base.leg))|\(j(base.knee))"
            if let hit = cache[key] { return hit }
            guard cache.count < HouseReel.maxReachSolves else { capped = true; return nil }
            let r = HouseReel.solveReach(a, base: base, pos: pos, flip: flip, target: target, crouch: crouch, rig: rig)
            solves += 1
            cache[key] = .some(r)
            return r
        }
    }
}

// MARK: motion: what the actors do, over time (M1)

extension HouseReel {
    /// One action of one actor, read and checked on its own (see `Loader.parseActions`).
    struct Act {
        var n: Int                  // its number in the actor's own list, from 1
        var verb: String            // as StagePlay resolves it
        var secs: Double
        var face: Bool?             // true: facing left
        var pose: ActorPose? = nil
        var to: CGPoint? = nil      // a walk's end
        var on: String? = nil       // a sit's seat
        var seat: Int? = nil        // a sit's seat number on a drawing with seats (FORMAT-2 §20.3), from 1 as written
        var what: String? = nil     // a take's prop
        var giveTo: String? = nil   // a give's receiver
        var balloon: [HouseText.Piece] = []     // what is said or thought (say, think), or rides on the action, from its start
        var think = false
        var offstage: HouseText.Side? = nil     // a say or think from off the picture
        var toName: String? = nil               // a say or think turns to this actor
        var caption: String? = nil              // a caption riding on the action, for its length
        var into: String? = nil                 // a board's vehicle
        var from: String? = nil                 // an alight's vehicle
        var road: Road? = nil                   // where a drive or park goes
        var rung: Int? = nil                    // the rung a climb's hands end on, from 1 (nil: the top)
        var fly: FlyTo? = nil                   // where a fly goes (M6)
        var land = false                        // a fly that ends on the ground
        var mark = false                        // the horns mark for the action's length (D-0058)
        var down: CoastDown? = nil              // a coast's slope (SL1)
        var riders: [String] = []               // who rides a coast, front first
        var coastTo: CGFloat? = nil             // the x a coast ends at (nil: the foot)
        var cut = false                         // a coast still going at its end, the scene cutting away
        var how: String? = nil                  // a sink's way: plunge (the default) or dive (SW1)
        var depth: CGFloat? = nil               // how far a sink's ground line ends below the surface (nil: out of sight)
        var surface: CGFloat? = nil             // the y of the water's surface, for a sink or a swim
        var swimStart: String? = nil            // how a swim begins: in (the default), jump or wade
        var waterTo: CGFloat? = nil             // the x a sink moves ahead to, or a swim swims to
    }

    /// A coast's slope (SL1): a piece whose drawing has a `slope` block, or a line written in scene units, top first.
    enum CoastDown: Equatable { case piece(String), line([CGPoint]) }

    /// Where a fly goes (M6): a point in the picture, or off one of its edges.
    enum FlyTo: Equatable { case point(CGPoint), off(String) }

    /// A place's road band (M3), in world y: its back edge (the kerb side) and its front edge.
    struct Road2: Equatable {
        var y0: CGFloat, y1: CGFloat
        var farLane: CGFloat { y0 + HouseReel.farLaneInset }
        var nearLane: CGFloat { y1 - HouseReel.nearLaneInset }
        var kerb: CGFloat { y0 + HouseReel.parkInset }
        func contains(_ y: CGFloat) -> Bool { y >= y0 && y <= y1 }
        func nearestLane(_ y: CGFloat) -> CGFloat { abs(y - farLane) <= abs(y - nearLane) ? farLane : nearLane }
    }

    /// Where a drive or a park goes: an x on the road (the lane kept), an [x, y] (the y moved onto the road), or off
    /// the picture on one side.
    enum Road: Equatable { case x(CGFloat), point(CGPoint), off(left: Bool) }

    /// A kept piece of a scene, as the loader resolved it.
    struct PieceInfo {
        var base: Int               // its place in the scene's items
        var id: String?
        var label: String           // its id, or "piece k"
        var use: String
        var recipe: HouseRecipe
        var x: CGFloat, y: CGFloat  // the drawing's left edge and ground line, `on` resolved
        var flip: Bool
        var layer: CGFloat
        var variant: String?
        var glow: Bool
        var width: CGFloat          // the drawing's width in world units
        var seatLike: Bool          // an interiors or prop drawing: a seat, and a thing to take
        /// A seat for `sit on`: `seatLike`, or any drawing with a `seats` block (FORMAT-2 §20.2), whatever its source or kind.
        var isSeat: Bool { seatLike || recipe.seats != nil }
        var skipAll: [Int]          // every build piece: what hides it
        var scale: CGFloat
        var grip: CGPoint?          // where its grip lies, in world units: the grip part's middle, or a fifth up from the foot
        var lean: CGFloat = 0       // the whole drawing turned about its foot (a ladder against a wall)
        var skip: Set<Int> = []     // build pieces left out as written (`skip`)
    }

    /// What one actor's actions come to before the other actors are looked at.
    struct Built {
        var segs: [Seg] = []
        var claims: [Claim] = []
        var takes: [(tm: Double, n: Int, piece: Int)] = []
        var gives: [(tm: Double, n: Int, to: Int, from: Double, until: Double)] = []
        /// Times inside a vehicle (M3): from a board's end (or 0) to an alight's start (or for ever).
        var insides: [(vehicle: Int, t0: Double, t1: Double, n: Int)] = []
        var problems: [String] = [], notes: [String] = []
    }

    /// A sitter's hold on a seat: from the start of its sit until it next moves.
    struct Claim {
        var seat: Int, t0: Double, n: Int, release = Double.infinity
        /// The seat number asked for on a drawing with seats (from 0), or nil for the first free one.
        var want: Int? = nil
    }

    struct Played {
        var segs: [[Seg]], holdsAt: [[(t: Double, holds: [String: Any]?)]], overlays: [[Overlay]]
        var hidden: [(piece: Int, t: Double)]
        var problems: [String], notes: [String]
        var rides: [Ride] = []
    }

    /// A scene's motion in two passes: every actor's segments from its own actions, then the timed events between
    /// actors (who sits where, who picks up and hands over what) in time order. An action another actor's doing makes
    /// impossible is left out, and the scene is built again without it, until nothing changes.
    struct Sim {
        let scene: String
        var actors: [Actor]
        let pieces: [PieceInfo]
        let pieceByID: [String: Int]
        let acts: [[Act]]
        var excluded = Set<String>()
        var second = Set<String>()
        /// From the last pass 2: the seat (from 0) each sit on a drawing with seats was given, by action key (SEAT-S).
        var slots: [String: Int] = [:]
        /// From the last pass 2: the gives that stayed gestures (by action key), and what each actor was handed, when.
        var gestured = Set<String>()
        var received: [Int: [Received]] = [:]
        var excludedProblems: [String: String] = [:]
        /// Which way each say or think with a `to` faces (true: left), by action key; worked out from where the actors are.
        var faces: [String: Bool] = [:]
        let solver: ReachSolver
        /// The place's road (M3), and the x span past which road-left and road-right lie.
        var road: Road2? = nil
        var view: (x0: CGFloat, x1: CGFloat) = (0, 1800)
        /// Where the ground starts (M6): the top of an open or street place's ground, a room's floor line. A land above
        /// it is moved down to it. And the top of the picture, in world y, that off-top flies past.
        var groundTop: CGFloat = HouseWorld.horizon
        var viewTop: CGFloat = 0
        /// The x span off-left and off-right fly past (M6): the scene's view, widened by every pan.
        var flyView: (x0: CGFloat, x1: CGFloat) = (0, 1800)
        /// The place's water band (SW1): its top and bottom y, if it has one.
        var waterBand: (top: CGFloat, bottom: CGFloat)? = nil

        init(scene: String, actors: [Actor], pieces: [PieceInfo], pieceByID: [String: Int], acts: [[Act]], solver: ReachSolver) {
            self.solver = solver; self.scene = scene; self.actors = actors; self.pieces = pieces; self.pieceByID = pieceByID; self.acts = acts
        }

        static func standing(_ p: ActorPose?) -> Bool {
            switch p {
            case nil: return true
            case .person(let q)?: return q == HousePose()
            case .animal(let q)?: return q == HouseAnimalPose()
            }
        }
        func key(_ a: Actor, _ n: Int) -> String { "\(a.name)#\(n)" }
        func label(_ a: Actor, _ n: Int) -> String { "scene \(scene) actor \(a.name) action \(n)" }

        // MARK: pass 1: one actor

        /// Whether vehicle `vi` stands still from `t0` to `t1` (none of its drives overlaps them).
        func standsStill(_ vi: Int, from t0: Double, to t1: Double) -> Bool {
            !actors[vi].segs.contains { $0.walk && $0.length > 0 && $0.t0 < t1 && $0.t1 > t0 }
        }
        func vehicleIndex(_ name: String) -> Int? { actors.firstIndex { $0.name == name && $0.isVehicle } }
        /// Whether flier `vi` is in the air at any time from `t0` to `t1` (M6): riders board and alight only once it has
        /// landed. False for a vehicle that doesn't fly in the scene.
        func airborne(_ vi: Int, from t0: Double, to t1: Double) -> Bool {
            let v = actors[vi]
            guard v.flying else { return false }
            if HouseReel.aloft(v, t0) || HouseReel.aloft(v, t1) { return true }
            return v.segs.contains { s in s.t0 < t1 && s.t1 > t0 && (s.flight.map { $0.move || $0.aloft } ?? false) }
        }
        /// The message for a vehicle word said by a flier (M6), or by a vehicle that doesn't roll.
        func notRolling(_ a: Actor, _ verb: String) -> String {
            a.recipe.flies ? "\(a.name) (\(a.use)) flies (moves_by fly): \(verb) is for vehicles that roll; use fly, or wait to stay put"
                           : "\(a.name) (\(a.use)) does not roll (\(a.recipe.movesBy.map { "moves_by \($0)" } ?? "no moves_by and no wheels"))"
        }
        func notFlying(_ a: Actor) -> String {
            "\(a.name) (\(a.use)) cannot fly: only a vehicle with moves_by fly can (\(a.recipe.movesBy.map { "this one has moves_by \($0)" } ?? "this one has no moves_by"))"
        }

        /// A flier's own actions (M6, FORMAT-2 §15.2): `fly` to a point or off an edge, eased in and out, tilting into
        /// its travel; landing with `land`; hovering while it waits in the air. It starts in the air when its start is
        /// above the ground.
        func buildFlier(_ ai: Int) -> Built {
            let a = actors[ai]
            var b = Built()
            let facesLeft = a.vehicle?.facesLeft ?? false
            let hasLanded = a.recipe.variants.contains("LANDED")
            var t = 0.0, pos = a.start, flip = false
            var aloft = pos.y < groundTop - 1e-9, landed = false, hoverFrom = 0.0
            // the drawing's widest reach once tilted, past its own width and height
            let margin = HouseReel.flyOffMargin + a.width * sin(HouseReel.flyTilt * .pi / 180)
            for act in acts[ai] {
                let n = act.n
                if excluded.contains(key(a, n)) { continue }
                let t1 = t + act.secs
                let lbl = label(a, n)
                if HouseReel.isFly(act.verb) {
                    guard let to = act.fly else { continue }
                    var dest = pos
                    switch to {
                    case .point(let q): dest = q
                    case .off(let w):
                        if w == "off-left" { dest.x = flyView.x0 - a.width - margin }
                        else if w == "off-right" { dest.x = flyView.x1 + margin }
                        else { dest.y = viewTop - margin }
                    }
                    if act.land && dest.y < groundTop - 1e-9 {
                        b.notes.append("note: \(lbl): there is no ground under [\(String(format: "%g", Double(dest.x))), \(String(format: "%g", Double(dest.y)))]; it lands at y \(String(format: "%g", Double(groundTop))), where the ground starts")
                        dest.y = groundTop
                    }
                    if let f = act.face { flip = f != facesLeft } else if dest.x != pos.x { flip = (dest.x < pos.x) != facesLeft }
                    let len = hypot(dest.x - pos.x, dest.y - pos.y)
                    var sg = Seg(t0: t, t1: t1, from: pos, to: dest, walk: true, dist0: 0, length: len, flip: flip, pose: nil)
                    sg.flight = Flight(move: true, tilt: len > 0 ? (dest.x - pos.x) / len : 0, aloft: !act.land, hoverFrom: t1, landed: act.land && hasLanded)
                    sg.n = n
                    b.segs.append(sg)
                    pos = dest; aloft = !act.land; landed = act.land && hasLanded; hoverFrom = t1
                } else if HouseReel.vehicleVerbs.contains(act.verb) {
                    b.problems.append("\(lbl): \(notRolling(a, act.verb)); it is left out"); continue
                } else {
                    // it may speak and wait where it is (hovering in the air); anything else would slide it or pose it
                    guard act.pose == nil, HouseReel.waitsInside(act.verb, posed: false) else {
                        b.problems.append("\(lbl): a flying vehicle can fly, say, think and wait; \(act.verb) is left out"); continue
                    }
                    if let f = act.face { flip = f != facesLeft }
                    var sg = Seg(t0: t, t1: t1, from: pos, to: pos, walk: false, dist0: 0, length: 0, flip: flip, pose: nil)
                    sg.flight = Flight(move: false, aloft: aloft, hoverFrom: hoverFrom, landed: landed)
                    sg.n = n
                    b.segs.append(sg)
                }
                t = t1
            }
            return b
        }

        /// A vehicle's own actions (M3, FORMAT-2 §4.5): `drive` along its lane, `park` at the kerb, `stop` where it is.
        func buildVehicle(_ ai: Int) -> Built {
            let a = actors[ai]
            var b = Built()
            let facesLeft = a.vehicle?.facesLeft ?? false
            var t = 0.0, pos = a.start, flip = false, rolled: CGFloat = 0
            var lane: CGFloat? = road.map { $0.contains(pos.y) ? pos.y : $0.nearestLane(pos.y) }
            for act in acts[ai] {
                let n = act.n
                if excluded.contains(key(a, n)) { continue }
                let t1 = t + act.secs
                let lbl = label(a, n)
                switch act.verb {
                case "drive", "park":
                    guard let rd = road else {
                        b.problems.append("\(lbl): a \(act.verb) needs a road: a street place, or a place whose env has a road with y0 and y1; it is left out"); continue
                    }
                    guard a.recipe.rolls else {
                        b.problems.append("\(lbl): \(a.name) (\(a.use)) does not roll (\(a.recipe.movesBy.map { "moves_by \($0)" } ?? "no moves_by and no wheels")); it is left out"); continue
                    }
                    var dest = CGPoint(x: pos.x, y: lane ?? rd.nearLane)
                    switch act.road {
                    case .x(let x)?: dest.x = x
                    case .point(let q)?:
                        dest.x = q.x
                        if rd.contains(q.y) { dest.y = q.y }
                        else {
                            dest.y = rd.nearestLane(q.y)
                            b.notes.append("note: \(lbl): y \(String(format: "%g", Double(q.y))) is off the road; the vehicle keeps to the lane at \(String(format: "%g", Double(dest.y)))")
                        }
                        lane = dest.y
                    case .off(let left)?: dest.x = left ? view.x0 - a.width - 40 : view.x1 + 40
                    case nil: break
                    }
                    if act.verb == "park" { dest.y = rd.kerb }
                    if dest.x != pos.x { flip = (dest.x < pos.x) != facesLeft }
                    let len = abs(dest.x - pos.x) + abs(dest.y - pos.y)
                    var sg = Seg(t0: t, t1: t1, from: pos, to: dest, walk: true, dist0: rolled, length: len, flip: flip, pose: nil)
                    sg.ramp = t1 > t ? min(HouseReel.driveRamp / (t1 - t), 1.0 / 3) : 0
                    sg.easeY = true
                    sg.n = n
                    b.segs.append(sg)
                    rolled += len / a.scale
                    pos = dest
                case "fly":
                    b.problems.append("\(lbl): \(notFlying(a)); it is left out"); continue
                case "stop":
                    if let f = act.face { flip = f != facesLeft }
                    var sg = Seg(t0: t, t1: t1, from: pos, to: pos, walk: false, dist0: rolled, length: 0, flip: flip, pose: nil)
                    sg.n = n
                    b.segs.append(sg)
                default:
                    // it may speak and wait where it is; anything else would slide it or pose it
                    guard act.pose == nil, HouseReel.waitsInside(act.verb, posed: false) else {
                        b.problems.append("\(lbl): a vehicle can drive, stop, park, say, think and wait; \(act.verb) is left out"); continue
                    }
                    var sg = Seg(t0: t, t1: t1, from: pos, to: pos, walk: false, dist0: rolled, length: 0, flip: flip, pose: nil)
                    sg.n = n
                    b.segs.append(sg)
                }
                t = t1
            }
            return b
        }

        /// A vehicle that coasts in the scene (SL1, D-0068): `coast` down a slope's line, speeding up, coming to rest
        /// (or still going at a `cut` end), its riders seated on it; and say, think and waits, held where it is (on
        /// the slope, slanted as the slope is there).
        func buildCoaster(_ ai: Int) -> Built {
            let a = actors[ai]
            var b = Built()
            let facesLeft = a.vehicle?.facesLeft ?? false
            var t = 0.0, pos = a.start, flip = false
            var last: HouseCoast.Run? = nil
            func g(_ v: CGFloat) -> String { String(format: "%g", (Double(v) * 10).rounded() / 10) }
            for act in acts[ai] {
                let n = act.n
                if excluded.contains(key(a, n)) { continue }
                let t1 = t + act.secs
                let lbl = label(a, n)
                if HouseCoast.isCoast(act.verb) {
                    guard !a.recipe.flies else {
                        b.problems.append("\(lbl): \(a.name) (\(a.use)) flies (moves_by fly); coast is for a vehicle on the ground, such as a sled; it is left out"); continue
                    }
                    var line: HouseCoast.Line
                    var layer = a.layer             // in front of the slope's piece, as a climber is of its ladder
                    switch act.down {
                    case .piece(let id)?:
                        guard let pi = pieceByID[id] else {
                            b.problems.append("\(lbl): down names \(id), which is not a piece in this scene; it is left out"); continue
                        }
                        guard let l = HouseCoast.line(of: pieces[pi]) else {
                            b.problems.append("\(lbl): \(id) (\(pieces[pi].use)) has no slope in its drawing; write the line as \"down\": [[x, y], …], top first; it is left out"); continue
                        }
                        line = l
                        layer = max(a.layer, pieces[pi].layer + 0.5)
                    case .line(let pts)?:
                        guard let l = HouseCoast.Line(pts) else { b.problems.append("\(lbl): the down line has no length; it is left out"); continue }
                        line = l
                    case nil: continue
                    }
                    guard line.foot.y > line.top.y else {
                        b.problems.append("\(lbl): the slope doesn't go down: its last point (the foot) must be lower on the screen than its first (the top); it is left out"); continue
                    }
                    if act.secs == 0 {
                        b.notes.append("note: \(lbl): a coast of 0 seconds puts \(a.name) at its end at once")
                    }
                    if !line.descends {
                        b.notes.append("note: \(lbl): the slope's line goes back up or back across between its top and its foot; \(a.name) follows it as written")
                    }
                    if line.steepest > HouseCoast.steep {
                        b.notes.append("note: \(lbl): the slope is \(g(line.steepest))° at its steepest, steeper than \(g(HouseCoast.steep))°")
                    }
                    let near = line.nearest(CGPoint(x: pos.x + a.width / 2, y: pos.y))
                    if near.off > HouseCoast.offLine {
                        b.notes.append("note: \(lbl): \(a.name) starts \(g(near.off)) units off the slope; it is put on it")
                    }
                    var s1 = line.length
                    if let x = act.coastTo {
                        guard let sx = line.along(x: x, from: near.s) else {
                            let xs = line.points.map(\.x)
                            b.problems.append("\(lbl): to \(g(x)) is not on the slope below where \(a.name) starts (the slope runs from x \(g(xs.min()!)) to \(g(xs.max()!))); it is left out"); continue
                        }
                        s1 = sx
                    }
                    let p0 = line.point(near.s), p1 = line.point(s1)
                    guard s1 > near.s + 1e-6, p1.y > p0.y else {
                        b.problems.append("\(lbl): from where \(a.name) starts, the run to \(act.coastTo.map { "x \(g($0))" } ?? "the foot") doesn't go downhill; it is left out"); continue
                    }
                    let right = p1.x >= p0.x
                    flip = (!right) != facesLeft
                    // the riders: people in the scene, seated along its top, front first
                    var riders: [Int] = []
                    for r in act.riders {
                        guard let ri = actors.firstIndex(where: { $0.name == r }) else {
                            b.problems.append("\(lbl): riders names \(r), who is not an actor in this scene; they are left out"); continue
                        }
                        guard actors[ri].recipe.isPerson, HouseCoast.thighHeight(actors[ri].recipe, variants: actors[ri].variants) != nil else {
                            b.problems.append("\(lbl): \(r) is not a person; only people ride; they are left out"); continue
                        }
                        riders.append(ri)
                    }
                    if !riders.isEmpty, a.width / CGFloat(riders.count) < HouseCoast.riderRoom {
                        b.notes.append("note: \(lbl): \(riders.count) riders have \(g(a.width / CGFloat(riders.count))) units of \(a.name) each; about \(g(HouseCoast.riderRoom)) fit a rider")
                    }
                    let offs = HouseCoast.seatOffsets(riders.count, width: a.width)
                    let topH = HouseCoast.topHeight(a.recipe, variants: a.variants) * a.scale
                    var run = HouseCoast.Run(line: line, s0: near.s, s1: s1, t0: t, t1: t1, cut: act.cut, width: a.width, right: right)
                    run.layer = layer
                    run.riders = riders
                    run.seats = riders.enumerated().map { k, ri in
                        let ra = actors[ri]
                        let th = HouseCoast.thighHeight(ra.recipe, variants: ra.variants)! * ra.scale
                        return HouseCoast.Seat(d: offs[k], hipOffset: right ? ra.hipL : ra.hipR, lift: th - topH)
                    }
                    var sg = Seg(t0: t, t1: t1, from: run.pos(t), to: run.pos(t1), walk: true, dist0: 0, length: s1 - near.s, flip: flip, pose: nil)
                    sg.coast = run
                    if layer != a.layer { sg.layer = layer }
                    sg.n = n
                    b.segs.append(sg)
                    pos = run.pos(t1); last = run
                } else {
                    // it may speak and wait where it is; anything else would slide it or pose it
                    guard act.pose == nil, HouseReel.waitsInside(act.verb, posed: false) else {
                        b.problems.append("\(lbl): a vehicle that coasts in a scene can coast, say, think and wait; \(act.verb) is left out"); continue
                    }
                    if let f = act.face { flip = f != facesLeft }
                    var sg = Seg(t0: t, t1: t1, from: pos, to: pos, walk: false, dist0: 0, length: 0, flip: flip, pose: nil)
                    sg.coast = last                       // after a run: held at its end, slanted as the slope is there
                    if let l = last?.layer, l != a.layer { sg.layer = l }
                    sg.n = n
                    b.segs.append(sg)
                }
                t = t1
            }
            return b
        }

        /// The surface a sink or a swim goes into (SW1): the action's own `surface`, else its actor's ground line y where
        /// it starts, which must be within the place's water band (10 units to spare either side). Or why not.
        func surface(of act: Act, y: CGFloat, _ lbl: String, _ name: String, verb: String) -> (y: CGFloat?, problem: String?) {
            func g(_ v: CGFloat) -> String { String(format: "%g", (Double(v) * 10).rounded() / 10) }
            if let s = act.surface { return (s, nil) }
            guard let band = waterBand else {
                return (nil, "\(lbl): \(verb) needs water: the place's env needs a \"water\": [top, bottom] band, or write a \"surface\" y; it is left out")
            }
            guard y >= band.top - HouseWater.slack, y <= band.bottom + HouseWater.slack else {
                return (nil, "\(lbl): \(name)'s ground line is at y \(g(y)), outside the water (the band runs from y \(g(band.top)) to \(g(band.bottom)), with \(g(HouseWater.slack)) units to spare); put it in the water, or write a \"surface\" y; it is left out")
            }
            return (y, nil)
        }

        /// A vehicle that sinks in the scene (SW1, FORMAT-2 §18): `sink` into the water, a plunge (bow first, settling as
        /// time squared) or a dive (level, eased in and out); it ends gone, or held at `depth`; and say, think and waits
        /// before and while it is held. Anything it does once it is gone is reported and left out.
        func buildSinker(_ ai: Int) -> Built {
            let a = actors[ai]
            var b = Built()
            let facesLeft = a.vehicle?.facesLeft ?? false
            var t = 0.0, pos = a.start, flip = false
            var under: HouseWater.Sink? = nil
            func g(_ v: CGFloat) -> String { String(format: "%g", (Double(v) * 10).rounded() / 10) }
            let height = -a.top * a.scale
            for act in acts[ai] {
                let n = act.n
                if excluded.contains(key(a, n)) { continue }
                let t1 = t + act.secs
                let lbl = label(a, n)
                if HouseWater.isSink(act.verb) {
                    guard under == nil else {
                        b.problems.append("\(lbl): \(a.name) has already sunk in this scene; a second sink is left out"); continue
                    }
                    let r = surface(of: act, y: pos.y, lbl, a.name, verb: "a sink")
                    guard let sy = r.y else { b.problems.append(r.problem!); continue }
                    let plunge = act.how != "dive"
                    let bowRight = flip == facesLeft          // the way it faces (its drawing's, turned by a flip)
                    let clear = HouseWater.Sink.clearDepth(width: a.width, height: height, bowRight: bowRight, plunge: plunge)
                    let depth = act.depth ?? clear + HouseWater.goneMargin
                    let gone = depth >= height - 1e-9
                    if act.depth != nil, gone, depth < clear - 1e-9 {
                        b.notes.append("note: \(lbl): depth \(g(depth)) takes \(a.name) under, but tipped as it is then its stern is still above the water; a depth of \(g(clear)) or more clears it")
                    }
                    let x1 = act.waterTo ?? (plunge ? pos.x + (bowRight ? 1 : -1) * HouseWater.drift * a.width : pos.x)
                    let sink = HouseWater.Sink(surface: sy, t0: t, t1: t1, from: pos, to: CGPoint(x: x1, y: sy + depth), plunge: plunge,
                                               width: a.width, height: height, bowRight: bowRight, gone: gone)
                    var sg = Seg(t0: t, t1: t1, from: pos, to: sink.to, walk: true, dist0: 0, length: abs(x1 - pos.x) + abs(sink.to.y - pos.y), flip: flip, pose: nil)
                    sg.sink = sink; sg.n = n
                    b.segs.append(sg)
                    pos = sink.to; under = sink
                } else {
                    if let u = under, u.gone {
                        b.problems.append("\(lbl): \(a.name) has gone under at \(String(format: "%g", u.t1)) s, so there is nothing of it to \(act.verb); it is left out"); continue
                    }
                    // it may speak and wait where it is; anything else would slide it or pose it
                    guard act.pose == nil, HouseReel.waitsInside(act.verb, posed: false) else {
                        b.problems.append("\(lbl): a vehicle that sinks in a scene can sink, say, think and wait; \(act.verb) is left out"); continue
                    }
                    if let f = act.face { flip = f != facesLeft }
                    var sg = Seg(t0: t, t1: t1, from: pos, to: pos, walk: false, dist0: 0, length: 0, flip: flip, pose: nil)
                    sg.sink = under                       // after a sink: held at its end, still clipped at the surface
                    sg.n = n
                    b.segs.append(sg)
                }
                t = t1
            }
            return b
        }

        func build(_ ai: Int) -> Built {
            // a vehicle that coasts in the scene (SL1); one that doesn't acts as before
            if actors[ai].isVehicle && acts[ai].contains(where: { HouseCoast.isCoast($0.verb) }) { return buildCoaster(ai) }
            // a vehicle that sinks in the scene (SW1)
            if actors[ai].isVehicle && acts[ai].contains(where: { HouseWater.isSink($0.verb) }) { return buildSinker(ai) }
            if actors[ai].recipe.rolls { return buildVehicle(ai) }
            // a flier that flies in the scene (M6); one that doesn't acts as before, as a sleigh or a walker does
            if actors[ai].recipe.flies && acts[ai].contains(where: { HouseReel.isFly($0.verb) }) { return buildFlier(ai) }
            let a = actors[ai]
            let animal = a.recipe.kind == "animal"
            var b = Built()
            // inside a vehicle (M3): a driver from the start, or someone whose first action gets them out
            var inside: Int? = actors.firstIndex { $0.isVehicle && $0.driver == a.name }
            if inside == nil, let first = acts[ai].first(where: { !excluded.contains(key(a, $0.n)) && !HouseReel.waitsInside($0.verb, posed: $0.pose != nil) }),
               first.verb == "alight", let f = first.from { inside = vehicleIndex(f) }
            var rideFrom = 0.0
            var t = 0.0, pos = a.start, flip = false, walked: CGFloat = 0
            var shown: ActorPose? = nil, held: ActorPose? = nil
            var moved = false, afterWalk = false, seated = false
            // on a drawing's seat point (SEAT-S): the spot, and the depth the sitter is sorted at while there (seated, or
            // standing up on the seat's feet line before walking away)
            var seatHold: (spot: CGPoint, layer: CGFloat, y: CGFloat)? = nil
            // the drawing's ground under a raised seat (SU1): where the sitter's feet land on standing up; nil when the
            // seat's feet are on the ground (or there is no seat block)
            var seatFloor: (y: CGFloat, at: CGPoint)? = nil      // the floor's y, and where on the raised seat the sitter is
            /// The point on the ground under `pos`, once, if the actor sits on a raised seat; clears it.
            func floorPoint() -> CGPoint? {
                guard let f = seatFloor else { return nil }
                seatFloor = nil
                // only from the seat itself: an actor that left it some other way (taking with a pose, say) is not lowered later, elsewhere
                guard hypot(f.at.x - pos.x, f.at.y - pos.y) <= 0.01, abs(f.y - pos.y) > 0.01 else { return nil }
                return CGPoint(x: pos.x, y: f.y)
            }
            // the hand that holds something: what it starts with, its takes, its gives that the last pass 2 let through,
            // and what it was handed then (applied from its first action that starts after the hand-over)
            var holding: HouseSide? = nil
            if let h = a.holds0 { holding = (h["hand"] as? String) == "far" ? .far : .near }
            var handed = (received[ai] ?? []).sorted { $0.t < $1.t }
            /// What a pose keeps once its actor stands to walk: the arm and elbow of the hand that holds something.
            func carried(_ p: ActorPose?) -> ActorPose? {
                guard !animal, let side = holding, case .person(let q)? = p else { return nil }
                var c = HousePose()
                if let v = q.arm[side], v != 0 { c.arm[side] = v }
                if let v = q.elbow[side], v != 0 { c.elbow[side] = v }
                return c == HousePose() ? nil : .person(c)
            }

            func lbl(_ n: Int) -> String { label(a, n) }
            func hip(_ p: CGPoint, _ f: Bool) -> CGFloat { p.x + (f ? a.hipR : a.hipL) }
            func unseat(_ at: Double) {
                seated = false
                for i in b.claims.indices where b.claims[i].release == .infinity { b.claims[i].release = at }
            }
            /// The ease between two poses over the action's time from `start`: none for animals, at once, or between equal poses.
            func ease(_ start: Double, _ end: Double, _ from: ActorPose?, _ to: ActorPose?, length: Double = HouseReel.poseEase, at once: Bool = false) -> (Double, Double) {
                if animal || once || from == to || end <= start { return (start, start) }
                return (start, start + min(length, end - start))
            }
            func still(_ t0: Double, _ t1: Double, at p: CGPoint, _ f: Bool, from: ActorPose?, to: ActorPose?, window w: (Double, Double), reach: (from: Double, to: Double)? = nil, reachPose: HousePose? = nil, dropTo: CGPoint? = nil) {
                var s = Seg(t0: t0, t1: t1, from: p, to: dropTo ?? p, walk: false, dist0: walked, length: 0, flip: f, pose: to, poseFrom: from, e0: w.0, e1: w.1, reach: reach, reachPose: reachPose)
                if dropTo != nil { s.drop = (t0, min(t0 + HouseReel.poseEase, t1)) }
                if let h = seatHold, h.spot == p { s.depth = (h.layer, h.y) }
                b.segs.append(s)
            }
            func crossing(_ from: CGPoint, _ to: CGPoint, _ n: Int) {
                guard !animal else { return }
                let m0 = from.x + a.width / 2, m1 = to.x + a.width / 2
                for pc in pieces where pc.seatLike && pc.layer == a.layer && abs(pc.y - from.y) <= HouseReel.onLine && abs(pc.y - to.y) <= HouseReel.onLine {
                    let l = pc.x, r = pc.x + pc.width, q = 0.25 * pc.width
                    if (m0 <= l + q && m1 >= r - q) || (m1 <= l + q && m0 >= r - q) {
                        b.notes.append("note: \(lbl(n)): the walk passes through \(pc.label) (\(pc.use)) on the same ground line")
                    }
                }
            }
            /// A walking segment; the actor ends at `dest`, in a stride pose (a walk sets the held pose to standing, but
            /// for the arm of a hand that holds something, which keeps its angle).
            func walkSeg(_ t0: Double, _ t1: Double, to dest: CGPoint, face: Bool?, _ n: Int) {
                let len = hypot(dest.x - pos.x, dest.y - pos.y)
                if let f = face { flip = f } else if dest.x != pos.x { flip = dest.x < pos.x }
                let carry = afterWalk ? held : carried(shown)
                var s = Seg(t0: t0, t1: t1, from: pos, to: dest, walk: true, dist0: walked, length: len, flip: flip, pose: carry)
                if !animal { s.holding = holding }
                b.segs.append(s)
                crossing(pos, dest, n)
                walked += len / a.scale
                pos = dest
                shown = HouseReel.walkPose(a, s, 1)
                held = carry; afterWalk = true; moved = true
            }
            /// The stand-up before a walk: in place, easing to standing (keeping a holding arm), as part of the action's time.
            func standUp(_ c: inout Double, _ end: Double) {
                guard standsUpFirst() else { return }
                let target = carried(shown)
                let su = min(HouseReel.poseEase, (end - c) / 2)       // the walk keeps at least half of what is left
                let down = floorPoint()
                if su > 0 {
                    still(c, c + su, at: pos, flip, from: shown, to: target, window: (c, c + su), dropTo: down)
                    c += su
                }
                if let d = down { pos = d }
                shown = target
            }
            func standsUpFirst() -> Bool { !animal && !afterWalk && !Self.standing(shown) && shown != carried(shown) }

            // on a ladder (M5): which piece, the climber there, the hands' rung position (0 is the bottom), the seconds
            // a move took in the climb that got there, where the climber stands at its foot, and the layer drawn at
            var onLadder: (piece: Int, climber: HouseClimb.Climber, hand: Int, perMove: Double, foot: CGPoint, layer: CGFloat?)? = nil
            /// Getting off the ladder, as part of the action's time: down to the lowest hold, a move at a time at the
            /// pace the climber went up, then a step down to its foot; at most half of what is left, so a walk keeps the rest.
            func getOff(_ c: inout Double, _ end: Double) {
                guard let l = onLadder else { return }
                let moves = HouseClimb.moves(from: l.hand, to: HouseClimb.firstHold - 1) + [.dismount]
                let len = min(Double(moves.count) * l.perMove, max(0, end - c) / 2)
                var sg = Seg(t0: c, t1: c + len, from: pos, to: l.foot, walk: false, dist0: walked, length: 0, flip: flip, pose: nil)
                sg.climb = HouseClimb.Path(climber: l.climber, hand0: l.hand, moves: moves, stand: (l.foot, HousePose()))
                sg.layer = l.layer
                b.segs.append(sg)
                c += len
                pos = l.foot; shown = nil; held = nil; afterWalk = false; moved = true
                onLadder = nil
            }

            // riding a sled (SL1): this actor's seat on each run down a slope, in time order; a run that starts before
            // the one before it ends is reported and left out for them
            let sitPose: ActorPose? = (try? HousePose(named: "sit")).map { .person($0) }
            var rideQueue: [(vi: Int, run: HouseCoast.Run)] = []
            if !animal {
                for (vi, v) in actors.enumerated() where v.isVehicle && vi != ai {
                    for sg in v.segs {
                        guard sg.walk, let r = sg.coast, r.seat == nil, let k = r.riders.firstIndex(of: ai) else { continue }
                        var rr = r
                        rr.seat = r.seats[k]; rr.riders = []; rr.seats = []
                        rideQueue.append((vi, rr))
                    }
                }
                rideQueue.sort { $0.run.t0 < $1.run.t0 }
                var kept: [(vi: Int, run: HouseCoast.Run)] = []
                for q in rideQueue {
                    if let p = kept.last, q.run.t0 < p.run.t1 - 1e-9 {
                        b.problems.append("scene \(scene) actor \(a.name): \(a.name) rides \(actors[p.vi].name) until \(String(format: "%g", p.run.t1)) s, so they can't ride \(actors[q.vi].name) from \(String(format: "%g", q.run.t0)) s; they are left off it")
                        continue
                    }
                    kept.append(q)
                }
                rideQueue = kept
            }
            var onSled: HouseCoast.Run? = nil
            func g1(_ v: CGFloat) -> String { String(format: "%g", (Double(v) * 10).rounded() / 10) }
            /// Getting on a run's sled: waiting where they are until it starts (on the sled before, if on one), then
            /// seated on it until `end`. False, with a problem, when they are inside a vehicle or on a ladder then.
            func ride(_ q: (vi: Int, run: HouseCoast.Run), from c: Double, to end: Double, _ n: Int) -> Bool {
                let r = q.run, v = actors[q.vi]
                if let w = inside {
                    b.problems.append("scene \(scene) actor \(a.name): \(a.name) is inside \(actors[w].name) when \(v.name)'s coast starts (\(String(format: "%g", r.t0)) s); they are left off it"); return false
                }
                if let l = onLadder {
                    b.problems.append("scene \(scene) actor \(a.name): \(a.name) is on \(pieces[l.piece].label) when \(v.name)'s coast starts (\(String(format: "%g", r.t0)) s); they are left off it"); return false
                }
                if c < r.t0 {
                    var sg = Seg(t0: c, t1: r.t0, from: pos, to: pos, walk: false, dist0: walked, length: 0, flip: flip, pose: shown)
                    if let o = onSled { sg.coast = o; sg.pose = sitPose; sg.layer = max(a.layer, o.layer + 0.25) }
                    sg.n = n
                    b.segs.append(sg)
                }
                if onSled == nil {
                    let seatAt = r.pos(r.t0), sledY = r.at(r.t0).anchor.y
                    let d = hypot(hip(pos, flip) - (seatAt.x + r.seat!.hipOffset), pos.y - sledY)
                    if d > HouseCoast.riderReach {
                        b.notes.append("note: scene \(scene) actor \(a.name): \(a.name) is \(g1(d)) units from \(v.name) when its coast starts; they are put on it (walk them there first)")
                    }
                }
                if seated { unseat(r.t0) }
                var sg = Seg(t0: max(c, r.t0), t1: max(end, r.t0), from: r.pos(r.t0), to: r.pos(end), walk: false, dist0: walked, length: 0, flip: !r.right, pose: sitPose)
                sg.coast = r
                sg.layer = max(a.layer, r.layer + 0.25)   // on the sled, never behind it
                sg.n = n
                b.segs.append(sg)
                onSled = r; pos = r.pos(end); flip = !r.right; shown = sitPose; held = sitPose; afterWalk = false; moved = true
                return true
            }

            // in the water (SW1): the surface, the ground line a swimmer floats at, where the bob and the arms count from,
            // whether it is crawling (not on the spot), and the arms as they were last
            var water: (surface: CGFloat, swimY: CGFloat, bobFrom: Double, phaseFrom: Double, crawling: Bool)? = nil
            var waterPose = HousePose()
            func addSwim(_ sw: HouseWater.Swim, _ f: Bool, _ n: Int) {
                var sg = Seg(t0: sw.t0, t1: sw.t1, from: sw.from, to: sw.to, walk: false, dist0: walked, length: 0, flip: f, pose: nil)
                sg.swim = sw; sg.n = n
                b.segs.append(sg)
            }

            for act0 in acts[ai] {
                var act = act0
                let n = act.n
                if excluded.contains(key(a, n)) { continue }
                while let r = handed.first, r.t <= t { holding = r.hand; handed.removeFirst() }
                // getting out of the water (SW1): the next move first rises them to stand at the surface (0.8 s of the
                // action's time, at most half of it, the line sliding down their body); a board or a climb takes them
                // from the water as it is, so they stay clipped until they are in the boat or at the ladder
                var clipFor: CGFloat? = nil
                if let w = water, !HouseWater.isSwim(act.verb), !HouseReel.waitsInside(act.verb, posed: act.pose != nil) {
                    if act.verb == "board" || HouseReel.isClimb(act.verb) { clipFor = w.surface }
                    else {
                        if HouseReel.walks(act.verb), let dest = act.to, abs(dest.y - w.surface) > HouseWater.walkOut {
                            b.notes.append("note: \(lbl(n)): the walk goes to y \(g1(dest.y)), \(g1(abs(dest.y - w.surface))) units from the water's surface; \(a.name) steps out where they are")
                        }
                        let r = min(HouseWater.riseSeconds, act.secs / 2)
                        if r > 0 {
                            addSwim(HouseWater.Swim(kind: .rise, t0: t, t1: t + r, from: pos, to: CGPoint(x: pos.x, y: w.surface), surface: w.surface, poseFrom: waterPose), flip, n)
                            t += r; act.secs -= r
                        }
                        pos = CGPoint(x: pos.x, y: w.surface)
                        shown = nil; held = nil; afterWalk = false; moved = true; water = nil
                    }
                }
                let t1 = t + act.secs
                if HouseReel.vehicleVerbs.contains(act.verb) {
                    b.problems.append(a.isVehicle ? "\(lbl(n)): \(notRolling(a, act.verb)); it is left out"
                                                  : "\(lbl(n)): only a vehicle can \(act.verb); it is left out"); continue
                }
                if HouseReel.isFly(act.verb) { b.problems.append("\(lbl(n)): \(notFlying(a)); it is left out"); continue }
                if HouseCoast.isCoast(act.verb) {
                    b.problems.append("\(lbl(n)): only a vehicle (a sled) can coast; people ride it, named in its riders; it is left out"); continue
                }
                // on a sled (SL1): say, think and waits stay seated on it; a move once the run is over gets off first
                let waitsOn = !animal && HouseReel.waitsInside(act.verb, posed: act.pose != nil)
                if let r = onSled, !(rideQueue.first.map { t1 > $0.run.t0 + 1e-9 } ?? false) {
                    if waitsOn {
                        if act.pose != nil { b.problems.append("\(lbl(n)): a rider on a sled keeps the sit pose; \"pose\" is ignored") }
                        var sg = Seg(t0: t, t1: t1, from: pos, to: pos, walk: false, dist0: walked, length: 0, flip: flip, pose: sitPose)
                        sg.coast = r; sg.n = n; sg.layer = max(a.layer, r.layer + 0.25)
                        b.segs.append(sg)
                        t = t1; continue
                    }
                    guard t >= r.t1 - 1e-9 else {
                        b.problems.append("\(lbl(n)): \(a.name) rides the sled until \(String(format: "%g", r.t1)) s; only say, think and waits work until the run ends; it is left out"); continue
                    }
                    // off the sled where it stopped, seated; the move stands them up first
                    pos = r.pos(t); flip = !r.right; shown = sitPose; held = sitPose; afterWalk = false
                    onSled = nil
                }
                if let q = rideQueue.first, t1 > q.run.t0 + 1e-9 {
                    if !waitsOn {
                        b.problems.append("\(lbl(n)): \(a.name) rides \(actors[q.vi].name) from \(String(format: "%g", q.run.t0)) s; only say, think and waits work from then until the run ends; it is left out"); continue
                    }
                    if act.pose != nil { b.problems.append("\(lbl(n)): a rider on a sled keeps the sit pose; \"pose\" is ignored") }
                    // every run that starts during this action, each until the next one starts (SL1 review)
                    var c = t, rode = false
                    while let q = rideQueue.first, t1 > q.run.t0 + 1e-9 {
                        rideQueue.removeFirst()
                        let end = rideQueue.first.map { $0.run.t0 < t1 ? max($0.run.t0, q.run.t0) : t1 } ?? t1
                        if ride(q, from: c, to: end, n) { c = end; rode = true }
                    }
                    if rode {
                        if c < t1, let r = onSled {
                            var sg = Seg(t0: c, t1: t1, from: pos, to: pos, walk: false, dist0: walked, length: 0, flip: flip, pose: sitPose)
                            sg.coast = r; sg.n = n; sg.layer = max(a.layer, r.layer + 0.25)
                            b.segs.append(sg)
                        }
                        t = t1; continue
                    }
                }
                // a say, a think or a wait while swimming (SW1): they go on, the arms sweeping, the bob unbroken
                if let w = water, clipFor == nil, !HouseWater.isSwim(act.verb) {
                    if let f = act.face { flip = f }
                    let at = CGPoint(x: pos.x, y: w.swimY)
                    let sw = HouseWater.Swim(kind: .sweep, t0: t, t1: t1, from: at, to: at, surface: w.surface, bobFrom: w.bobFrom,
                                             phaseFrom: w.crawling ? t : w.phaseFrom, poseFrom: waterPose)
                    addSwim(sw, flip, n)
                    water = (w.surface, w.swimY, w.bobFrom, sw.phaseFrom, false)
                    waterPose = sw.at(t1).pose
                    pos = CGPoint(x: pos.x, y: w.swimY + sw.bob(t1)); shown = .person(waterPose); held = shown
                    t = t1; continue
                }
                if let l = onLadder, !HouseReel.isClimb(act.verb), !HouseReel.walks(act.verb), !HouseReel.waitsInside(act.verb, posed: act.pose != nil) {
                    b.problems.append("\(lbl(n)): \(a.name) is on \(pieces[l.piece].label); only climb, walk, say, think and waits work there; it is left out"); continue
                }
                if let v = inside, act.verb != "alight", !HouseReel.waitsInside(act.verb, posed: act.pose != nil) {
                    b.problems.append("\(lbl(n)): \(a.name) is inside \(actors[v].name); only alight, say, think and waits work there; it is left out"); continue
                }
                let firstSeg = b.segs.count
                defer {
                    for i in firstSeg..<b.segs.count {
                        b.segs[i].n = n
                        if let c = clipFor { b.segs[i].surface = c }
                    }
                    if clipFor != nil, b.segs.count > firstSeg { water = nil }      // out of the water, into a boat or onto a ladder
                }
                switch act.verb {
                case "board":
                    if animal { b.problems.append("\(lbl(n)): an animal cannot board; it is left out"); continue }
                    guard let vn = act.into, let vi = vehicleIndex(vn) else {
                        b.problems.append("\(lbl(n)): into names \(act.into ?? ""), which is not a vehicle in this scene; it is left out"); continue
                    }
                    let v = actors[vi]
                    guard !v.segs.contains(where: { $0.sink != nil && $0.walk && $0.t0 < t1 - 1e-9 }) else {
                        b.problems.append("\(lbl(n)): \(vn) is going under by then; it is left out"); continue
                    }
                    let tDoor = t1 - min(HouseReel.doorSeconds, act.secs / 2)
                    guard !airborne(vi, from: tDoor, to: t1) else {
                        b.problems.append("\(lbl(n)): \(vn) is in the air then; a board needs it landed (a fly with land: true); it is left out"); continue
                    }
                    guard standsStill(vi, from: tDoor, to: t1) else { b.problems.append("\(lbl(n)): \(vn) is moving then; it is left out"); continue }
                    let vs = HouseReel.state(v, tDoor, reach: false)
                    let door = v.world(v.doorPoint, pos: vs.pos, flip: vs.flip)
                    let left = door.x < hip(pos, flip)
                    let dest = CGPoint(x: door.x - (left ? a.hipR : a.hipL), y: door.y - HouseReel.doorBehind)
                    if seated { unseat(t) }
                    var c = t
                    if hypot(dest.x - pos.x, dest.y - pos.y) > 2 {
                        standUp(&c, tDoor)
                        walkSeg(c, max(c, tDoor), to: dest, face: nil, n)
                        c = max(c, tDoor)
                    }
                    still(c, t1, at: pos, flip, from: shown, to: shown, window: (c, c))
                    inside = vi; rideFrom = t1

                case "alight":
                    if animal { b.problems.append("\(lbl(n)): an animal cannot alight; it is left out"); continue }
                    var vi: Int
                    if let f = act.from {
                        guard let i = vehicleIndex(f) else { b.problems.append("\(lbl(n)): from names \(f), which is not a vehicle in this scene; it is left out"); continue }
                        vi = i
                    } else if let i = inside { vi = i }
                    else { b.problems.append("\(lbl(n)): \(a.name) is not inside a vehicle then; it is left out"); continue }
                    guard inside == vi else {
                        b.problems.append("\(lbl(n)): \(a.name) is not inside \(actors[vi].name) then\(inside.map { " (they are in \(actors[$0].name))" } ?? ""); it is left out"); continue
                    }
                    guard let dest = act.to else { continue }
                    let tOut = t + min(HouseReel.doorSeconds, act.secs / 2)
                    guard !airborne(vi, from: t, to: tOut) else {
                        b.problems.append("\(lbl(n)): \(actors[vi].name) is in the air then; an alight needs it landed (a fly with land: true); it is left out"); continue
                    }
                    guard standsStill(vi, from: t, to: tOut) else { b.problems.append("\(lbl(n)): \(actors[vi].name) is moving then; it is left out"); continue }
                    let v = actors[vi]
                    let vs = HouseReel.state(v, t, reach: false)
                    let door = v.world(v.doorPoint, pos: vs.pos, flip: vs.flip)
                    flip = act.face ?? (dest.x + a.width / 2 < door.x)
                    pos = CGPoint(x: door.x - (flip ? a.hipR : a.hipL), y: door.y - HouseReel.doorBehind)
                    shown = nil; held = nil; afterWalk = false
                    still(t, tOut, at: pos, flip, from: nil, to: nil, window: (t, t))
                    walkSeg(tOut, t1, to: dest, face: act.face, n)
                    b.insides.append((vi, rideFrom, t, n))
                    inside = nil

                case "climb":
                    if animal { b.problems.append("\(lbl(n)): an animal cannot climb; it is left out"); continue }
                    guard let on = act.on, let pi = pieceByID[on] else {
                        b.problems.append("\(lbl(n)): on names \(act.on ?? ""), which is not a piece in this scene; it is left out"); continue
                    }
                    let pc = pieces[pi]
                    let rungs = HouseClimb.rungs(pc.recipe, variants: pc.variant.map { [$0] } ?? [], skip: pc.skip, x: pc.x, y: pc.y,
                                                 scale: pc.scale, flip: pc.flip, lean: pc.lean)
                    guard rungs.count >= HouseClimb.firstHold, let ladder = HouseClimb.Ladder(rungs: rungs) else {
                        b.problems.append(rungs.isEmpty
                            ? "\(lbl(n)): \(on) (\(pc.use)) has no rungs (crossbars wider than twice their height and than half the drawing); it is left out"
                            : rungs.count < HouseClimb.firstHold
                            ? "\(lbl(n)): \(on) (\(pc.use)) has \(rungs.count) rung\(rungs.count == 1 ? "" : "s"); a climb needs at least \(HouseClimb.firstHold); it is left out"
                            : "\(lbl(n)): \(on) (\(pc.use)) has rungs, but they don't go up (the top one isn't above the bottom one); it is left out")
                        continue
                    }
                    guard let limbs = HouseClimb.Limbs(a.recipe, variants: a.variants) else {
                        b.problems.append("\(lbl(n)): \(a.name)'s drawing has no arms and legs to climb with; it is left out"); continue
                    }
                    var target = act.rung ?? rungs.count
                    if target > rungs.count {
                        b.problems.append("\(lbl(n)): to \(target) is past the top of \(on) (rung \(rungs.count)); the top is used")
                        target = rungs.count
                    }
                    if target < HouseClimb.firstHold {
                        b.notes.append("note: \(lbl(n)): to \(target) is below the lowest hold (hands on rung \(HouseClimb.firstHold), feet on rung 1); the hands stop on rung \(HouseClimb.firstHold)")
                        target = HouseClimb.firstHold
                    }
                    let climber = HouseClimb.Climber(limbs: limbs, ladder: ladder, scale: a.scale)
                    let layer: CGFloat? = a.layer <= pc.layer ? pc.layer + 0.5 : nil
                    var c = t, moves: [HouseClimb.Move] = [], hand0: Int
                    var stand = (pos: pos, pose: HousePose())
                    if let l = onLadder, l.piece == pi {
                        hand0 = l.hand; stand = (l.foot, HousePose())
                    } else {
                        getOff(&c, t1)                                    // off another ladder first
                        if seated { unseat(t) }
                        let foot = climber.foot(ground: pc.y)
                        let d = hypot(foot.x - pos.x, foot.y - pos.y)
                        if d > 2 {
                            // to the ladder's foot at the house pace, in at most half of what is left
                            standUp(&c, t1)
                            let len = min(Double(d / HouseReel.pace), max(0, t1 - c) / 2)
                            walkSeg(c, c + len, to: foot, face: nil, n)
                            b.segs[b.segs.count - 1].layer = layer        // in front of the ladder already as it walks up, so it doesn't pop at the step on
                            c += len
                        }
                        if case .person(let q)? = shown { stand = (pos, q) } else { stand = (pos, HousePose()) }
                        moves = [.mount]; hand0 = HouseClimb.firstHold - 1
                    }
                    moves += HouseClimb.moves(from: hand0, to: target - 1)
                    let path = HouseClimb.Path(climber: climber, hand0: hand0, moves: moves, stand: stand)
                    let end = path.end
                    flip = climber.flip
                    var sg = Seg(t0: c, t1: t1, from: pos, to: end.pos, walk: false, dist0: walked, length: 0, flip: flip, pose: .person(end.pose))
                    if !moves.isEmpty { sg.climb = path }
                    sg.layer = layer
                    b.segs.append(sg)
                    let per = moves.isEmpty ? (onLadder?.perMove ?? HouseClimb.defaultMoveSeconds) : (t1 - c) / Double(moves.count)
                    onLadder = (pi, climber, path.hand1, per, onLadder?.piece == pi ? onLadder!.foot : stand.pos, layer)
                    pos = end.pos; shown = .person(end.pose); held = shown; afterWalk = false; moved = true

                case "walk", "enter", "run":
                    guard let dest = act.to else { continue }
                    if seated { unseat(t) }
                    var c = t
                    getOff(&c, t1)
                    standUp(&c, t1)
                    if let m = HouseReel.paceNote(lbl(n), distance: hypot(dest.x - pos.x, dest.y - pos.y), seconds: t1 - c) { b.notes.append(m) }
                    walkSeg(c, t1, to: dest, face: act.face, n)

                case "swim", "bathe", "tread-water":
                    // a person in the water (SW1, FORMAT-2 §18): in at the surface, a jump or a wade from the edge; crawling
                    // to `to`, or on the spot with the arms sweeping; a bob all the while
                    if seated { b.problems.append("\(lbl(n)): \(a.name) is seated; stand first, then swim; it is left out"); continue }
                    if water == nil, act.swimStart == "jump", act.surface == nil {
                        // the surface is otherwise where they stand, so a jump would have no height (SW1)
                        b.problems.append("\(lbl(n)): a jump needs a \"surface\": the y of the water \(a.name) lands in, below where they stand; it is left out"); continue
                    }
                    var sy: CGFloat
                    if let w = water { sy = act.surface ?? w.surface }
                    else {
                        let r = surface(of: act, y: pos.y, lbl(n), a.name, verb: "a swim")
                        guard let y = r.y else { b.problems.append(r.problem!); continue }
                        sy = y
                    }
                    guard let body = HouseWater.body(a.recipe, variants: a.variants) else {
                        b.problems.append("\(lbl(n)): \(a.name) (\(a.use)) has no arm to swim with; it is left out"); continue
                    }
                    let swimY = body.swimY(surface: sy, scale: a.scale), chinY = body.chinY(surface: sy, scale: a.scale)
                    let start = water != nil ? "in" : (act.swimStart ?? "in")
                    if start == "wade", abs(pos.y - sy) > HouseWater.wadeReach {
                        b.problems.append("\(lbl(n)): a wade starts at the water's edge, within \(g1(HouseWater.wadeReach)) units of the surface (y \(g1(sy))); \(a.name) starts at y \(g1(pos.y)); it is left out"); continue
                    }
                    let moving = act.waterTo.map { abs($0 - pos.x) > 0.01 } ?? false
                    let x1 = moving ? act.waterTo! : pos.x
                    if moving { flip = x1 < pos.x } else if let f = act.face { flip = f }
                    var poseFrom = water != nil ? waterPose : HousePose()
                    if water == nil, case .person(let q)? = shown { poseFrom = q }
                    var c = t, x = pos.x, bobFrom = water?.bobFrom ?? t
                    switch start {
                    case "jump":
                        if sy - pos.y > HouseWater.jumpNote { b.notes.append("note: \(lbl(n)): \(a.name) jumps from \(g1(sy - pos.y)) units above the water") }
                        let dir: CGFloat = moving ? (x1 > pos.x ? 1 : -1) : (flip ? -1 : 1)
                        let xL = pos.x + dir * HouseWater.jumpReach
                        let da = min(HouseWater.jumpSeconds, act.secs), dc = min(HouseWater.chinSeconds, act.secs - da), du = min(HouseWater.upSeconds, act.secs - da - dc)
                        let enter = t + da
                        var arc = HouseWater.Swim(kind: .arc, t0: t, t1: enter, from: pos, to: CGPoint(x: xL, y: sy), surface: sy, poseFrom: poseFrom)
                        arc.splashX = xL + a.width / 2; arc.splashT = enter
                        addSwim(arc, flip, n)
                        c = enter; x = xL
                        for (kind, len, y1) in [(HouseWater.Swim.Kind.chin, dc, chinY), (.up, du, swimY)] where len > 1e-9 {
                            let from = kind == .chin ? sy : chinY
                            var sw = HouseWater.Swim(kind: kind, t0: c, t1: c + len, from: CGPoint(x: x, y: from), to: CGPoint(x: x, y: y1), surface: sy, poseFrom: HouseWater.armsUp)
                            sw.splashX = xL + a.width / 2; sw.splashT = enter
                            addSwim(sw, flip, n)
                            c += len
                        }
                        poseFrom = HouseWater.armsUp; bobFrom = c
                    case "wade":
                        let dw = min(HouseWater.wadeSeconds, act.secs)
                        if dw > 0 {
                            let xw = act.secs > 0 ? pos.x + (x1 - pos.x) * CGFloat(dw / act.secs) : x1
                            walkSeg(c, c + dw, to: CGPoint(x: xw, y: swimY), face: nil, n)
                            b.segs[b.segs.count - 1].surface = sy
                            c += dw; x = xw
                            if case .person(let q)? = shown { poseFrom = q }
                        }
                        bobFrom = c
                    default:
                        if water == nil, sy - pos.y > HouseWater.dropNote {
                            b.notes.append("note: \(lbl(n)): \(a.name)'s feet are \(g1(sy - pos.y)) units above the water; they drop in")
                        }
                    }
                    // swimming (or on the spot) the rest of the time, from where the entry left them
                    let crawling = moving && abs(x1 - x) > 0.01
                    let phaseFrom = (water.map { $0.crawling == crawling } ?? false) ? water!.phaseFrom : c
                    let sw = HouseWater.Swim(kind: crawling ? .crawl : .sweep, t0: c, t1: max(c, t1), from: CGPoint(x: x, y: swimY),
                                             to: CGPoint(x: crawling ? x1 : x, y: swimY), surface: sy, bobFrom: bobFrom, phaseFrom: phaseFrom, poseFrom: poseFrom)
                    addSwim(sw, flip, n)
                    water = (sy, swimY, bobFrom, phaseFrom, crawling)
                    waterPose = sw.at(t1).pose
                    pos = CGPoint(x: sw.to.x, y: swimY + sw.bob(t1)); shown = .person(waterPose); held = shown
                    afterWalk = false; moved = true

                case "sit":
                    var spot = pos, spotFlip = act.face ?? flip, seat: Int? = nil, want: Int? = nil
                    var hold: (spot: CGPoint, layer: CGFloat, y: CGFloat)? = nil, floor: CGFloat? = nil, raised = false
                    if let on = act.on, on != "ground" {
                        if animal { b.problems.append("\(lbl(n)): an animal sits where it is; \"on\" is ignored") }
                        else {
                            guard let pi = pieceByID[on] else {
                                if let vi = vehicleIndex(on) {
                                    // a sitter in something that drives (FORMAT-2 §20.4, §20.6): not yet
                                    b.problems.append("\(lbl(n)): on names \(on), a vehicle actor (\(actors[vi].use)); sitting on a vehicle that moves isn't supported yet (place it as a piece to sit on it, or board it); it is left out"); continue
                                }
                                b.problems.append("\(lbl(n)): on names \(on), which is not a piece in this scene; it is left out"); continue
                            }
                            let pc = pieces[pi]
                            guard pc.isSeat else {
                                b.problems.append("\(lbl(n)): on names \(on), which is not a seat (only interiors drawings, props that are not cast, settings or animals, and drawings with seats, are); it is left out"); continue
                            }
                            if let pts = pc.recipe.seats {
                                // the drawing's seat points (FORMAT-2 §20.2): the one pass 2 gave, else the one asked for, else seat 1
                                if let k = act.seat {
                                    if k <= pts.count { want = k - 1 }
                                    else { b.problems.append("\(lbl(n)): seat \(k) is not a seat of \(on) (\(pc.use) has \(pts.count)); it is ignored") }
                                }
                                let k = key(a, n)
                                // already seated on this piece and no seat named: keep the seat they are in (the open
                                // claim's), so a second sit there stays put and the build loop settles
                                let kept = act.seat == nil ? b.claims.last { $0.release == .infinity && $0.seat == pi }.flatMap { slots[key(a, $0.n)] } : nil
                                let slot = kept ?? slots[k] ?? want ?? 0
                                if second.contains(k) {
                                    // every seat taken: on the ground in front, as today
                                    spotFlip = act.face ?? pc.flip
                                    spot = CGPoint(x: pc.x + pc.width / 2 - (spotFlip ? a.hipR : a.hipL), y: pc.y + 25)
                                } else {
                                    let pt = HouseReel.seatPoint(pc, slot)
                                    spotFlip = act.face ?? pt.facesLeft
                                    spot = CGPoint(x: pt.hip.x - (spotFlip ? a.hipR : a.hipL), y: pt.feet)
                                    hold = (spot, pc.layer, pc.y + (pt.inside ? -HouseReel.seatDepth : HouseReel.seatDepth))
                                    raised = abs(pt.feet - pc.y) > 0.01
                                    if raised, !pc.recipe.seats![slot].step { floor = pc.y }     // a step seat keeps them on its feet line (§20.7)
                                    // the seat's top against the sit pose's thighs (§20.4), when the sit pose is the one drawn
                                    if act.pose == nil, let th = HouseCoast.thighHeight(a.recipe, variants: a.variants) {
                                        let off = (pt.feet - th * a.scale) - pt.hip.y
                                        if abs(off) > HouseReel.seatTolerance {
                                            b.notes.append("note: \(lbl(n)): seat \(slot + 1) of \(on) (\(pc.use)) is \(g1(abs(off))) units \(off > 0 ? "above" : "below") where the sit pose puts \(a.name)'s thighs")
                                        }
                                    }
                                }
                            } else {
                                if let k = act.seat { b.problems.append("\(lbl(n)): seat \(k) names a seat of \(on), but \(pc.use) has no seats; it is ignored") }
                                spotFlip = act.face ?? pc.flip
                                spot = CGPoint(x: pc.x + pc.width / 2 - (spotFlip ? a.hipR : a.hipL), y: pc.y + (second.contains(key(a, n)) ? 25 : 0))
                            }
                            seat = pi
                        }
                    }
                    let name = "sit"
                    let sitPose: ActorPose
                    if let p = act.pose { sitPose = p }
                    else if animal, let q = try? HouseAnimalPose(named: name) { sitPose = .animal(q) }
                    else if !animal, let q = try? HousePose(named: name) { sitPose = .person(q) }
                    else { b.problems.append("\(lbl(n)): the drawing has no sit pose; it is left out"); continue }
                    let walking = hypot(spot.x - pos.x, spot.y - pos.y) > 2
                    var su = walking && standsUpFirst() ? HouseReel.poseEase : 0, easeLen = HouseReel.poseEase, walkLen = 0.0
                    if walking {
                        if su + easeLen > act.secs / 2 { let k = act.secs / 2 / (su + easeLen); su *= k; easeLen *= k; walkLen = act.secs - su - easeLen }
                        else { walkLen = act.secs - su - easeLen }
                    } else { easeLen = min(easeLen, act.secs) }
                    let sameSeat = !walking && seat != nil && b.claims.contains { $0.release == .infinity && $0.seat == seat! }
                    if !sameSeat {
                        unseat(t)
                        if let s = seat { b.claims.append(Claim(seat: s, t0: t, n: n, want: want)) }
                    }
                    var c = t
                    let down = floorPoint()
                    if su > 0 { let up = carried(shown); still(c, c + su, at: pos, flip, from: shown, to: up, window: (c, c + su), dropTo: down); c += su; shown = up }
                    if let d = down { pos = d }
                    seatHold = hold
                    if walking {
                        walkSeg(c, c + walkLen, to: spot, face: nil, n); c += walkLen
                        // a walk up to a raised seat is drawn at the seat's depth, so the walker stays in front of the piece (SU1)
                        if raised, let h = hold { b.segs[b.segs.count - 1].depth = (h.layer, h.y) }
                    }
                    flip = spotFlip; pos = spot
                    let once = t == 0 && !moved && !walking         // a sit in effect at time 0 is there at once
                    let w = ease(c, t1, shown, sitPose, length: easeLen, at: once)
                    still(c, t1, at: spot, spotFlip, from: shown, to: sitPose, window: w)
                    shown = sitPose; held = sitPose; seated = true; afterWalk = false; seatFloor = floor.map { (y: $0, at: spot) }

                case "take", "give":
                    if animal { b.problems.append("\(lbl(n)): an animal cannot \(act.verb); it is left out"); continue }
                    var prop: Int? = nil, receiver: Int? = nil
                    if act.verb == "take", let w = act.what {
                        guard let pi = pieceByID[w] else { b.problems.append("\(lbl(n)): what names \(w), which is not a piece in this scene; it is left out"); continue }
                        guard pieces[pi].seatLike else {
                            b.problems.append("\(lbl(n)): what names \(w), which cannot be picked up (only interiors drawings, and props that are not cast, settings or animals, can); it is left out"); continue
                        }
                        guard pieces[pi].variant == nil else {
                            b.problems.append("\(lbl(n)): \(w) cannot be picked up yet; it has a variant; it is left out"); continue
                        }
                        prop = pi
                    }
                    if act.verb == "give", let to = act.giveTo {
                        guard let ri = actors.firstIndex(where: { $0.name == to }) else {
                            b.problems.append("\(lbl(n)): to names \(to), who is not an actor in this scene; it is left out"); continue
                        }
                        guard ri != ai else { b.problems.append("\(lbl(n)): cannot give to themself; it is left out"); continue }
                        receiver = ri
                    }
                    // a take that is not within reach walks to the prop, unless the actor is seated
                    var walkTo: CGPoint? = nil, endFlip: Bool? = nil
                    if let pi = prop {
                        let mid = pieces[pi].x + pieces[pi].width / 2, h = hip(pos, flip)
                        if abs(h - mid) > HouseReel.takeReach {
                            if seated { b.problems.append("\(lbl(n)): too far to take while seated; it is left out"); continue }
                            // it stops 40 units short of the prop, or nearer if its hand cannot get within 4 units of the grip from there
                            var bestMiss = CGFloat.infinity
                            var bp = HousePose()
                            if case .person(let q)? = act.pose ?? held { bp = q }
                            for off in [40, 30, 20, 10] as [CGFloat] {
                                let target = h < mid ? mid - off : mid + off
                                let f = act.face ?? (mid < target)
                                let dest = CGPoint(x: target - (f ? a.hipR : a.hipL), y: pos.y)
                                var miss: CGFloat = 0
                                if let grip = pieces[pi].grip, let sol = solver.solve(a, base: bp, pos: dest, flip: f, target: grip, crouch: bp.drop < 10) { miss = sol.distance }
                                if miss < bestMiss { bestMiss = miss; walkTo = dest; endFlip = f }
                                if miss <= 4 { break }
                            }
                        }
                    }
                    let target = act.pose ?? held
                    if act.pose != nil, seated { unseat(t) }
                    var c = t
                    if let dest = walkTo {
                        unseat(t)
                        standUp(&c, t1)
                        let reachLen = min(HouseReel.reachSeconds, (t1 - c) / 2)       // the walk keeps at least half of what is left
                        walkSeg(c, t1 - reachLen, to: dest, face: nil, n)
                        flip = endFlip ?? flip
                        c = t1 - reachLen
                    } else if let f = act.face { flip = f }
                    let reachLen = min(HouseReel.reachSeconds, t1 - c), rs = t1 - reachLen
                    let once = t == 0 && !moved && act.pose != nil
                    let w = ease(c, t1, shown, target, at: once)
                    // a take reaches for the prop: a pose that puts the near hand on its grip
                    var reachPose: HousePose? = nil
                    if let pi = prop, let grip = pieces[pi].grip, case .person(let bp) = target ?? .person(HousePose()) {
                        if let solved = solver.solve(a, base: bp, pos: pos, flip: flip, target: grip, crouch: !seated && bp.drop < 10) {
                            reachPose = solved.pose
                            if solved.distance > HouseReel.reachMiss {
                                b.notes.append("note: \(lbl(n)): can only reach within \(Int(solved.distance.rounded())) units of \(pieces[pi].label)")
                            }
                        }
                        if abs(pieces[pi].scale / a.scale - 1) > 0.02 {
                            b.notes.append("note: \(lbl(n)): \(pieces[pi].label) is drawn at \(a.name)'s size once held (piece scale \(String(format: "%g", Double(pieces[pi].scale))), actor scale \(String(format: "%g", Double(a.scale))))")
                        }
                    }
                    if rs > c { still(c, rs, at: pos, flip, from: shown, to: target, window: w) }
                    still(max(c, rs), t1, at: pos, flip, from: shown, to: target, window: w, reach: reachLen > 0 ? (rs, t1) : nil, reachPose: reachPose)
                    let tm = (rs + t1) / 2
                    if let pi = prop { b.takes.append((tm, n, pi)); holding = .near }
                    if let ri = receiver { b.gives.append((tm, n, ri, rs, t1)); if !gestured.contains(key(a, n)) { holding = nil } }
                    shown = target; held = target; afterWalk = false

                case "hold":
                    // a wait that keeps the pose they are in (HL1, FORMAT-2 §21): seated stays seated on the same seat
                    // (its claim stays open), standing stays standing, on a ladder stays on it, facing it; never moves
                    let target = held
                    if onLadder == nil, let f = act.face {
                        // a sitter keeps the seat's facing: turning in place would slide the hips off the seat point
                        if seated { if f != flip { b.problems.append("\(lbl(n)): \(a.name) is seated; a hold keeps their facing (sit again with facing to turn them); facing is ignored") } }
                        else { flip = f }
                    }
                    still(t, t1, at: pos, flip, from: shown, to: target, window: ease(t, t1, shown, target, at: false))
                    if let l = onLadder { b.segs[b.segs.count - 1].layer = l.layer }
                    shown = target; held = target; afterWalk = false

                default:
                    // stand, and the verbs that stand and do something: a pose changes the held pose
                    let isStand = act.verb == "stand"
                    // on a ladder (M5) the climber waits where it holds, facing the ladder
                    let target = onLadder != nil ? held : (isStand ? act.pose : (act.pose ?? held))
                    if isStand || act.pose != nil, seated { unseat(t) }
                    if onLadder != nil {}
                    else if let f = act.face { flip = f } else if act.toName != nil, let f = faces[key(a, n)] { flip = f }
                    let once = t == 0 && !moved && act.pose != nil
                    // standing up from a raised seat lands on the ground (SU1), eased with the pose
                    let down = !seated && onLadder == nil && (isStand || act.pose != nil) ? floorPoint() : nil
                    still(t, t1, at: pos, flip, from: shown, to: target, window: ease(t, t1, shown, target, at: once), dropTo: down)
                    if let d = down { pos = d }
                    if let l = onLadder { b.segs[b.segs.count - 1].layer = l.layer }
                    shown = target; held = target; afterWalk = false
                }
                t = t1
            }
            // runs that start after the actor's own actions end: seated on the sled from its start to its end
            for q in rideQueue { if ride(q, from: t, to: q.run.t1, 0) { t = q.run.t1 } }
            if let v = inside { b.insides.append((v, rideFrom, .infinity, 0)) }
            return b
        }

        // MARK: pass 2: between actors

        /// A prop handed to an actor: when, and the hand it is held in.
        struct Received: Equatable { var t: Double; var hand: HouseSide }

        struct Resolved {
            var gestured = Set<String>()
            var received: [Int: [Received]] = [:]
            var second = Set<String>()
            var slots: [String: Int] = [:]
            var excluded = Set<String>()
            var excludedProblems: [String: String] = [:]
            var holdsAt: [[(t: Double, holds: [String: Any]?)]]
            var overlays: [[Overlay]] = []
            var hidden: [Int: Double] = [:]
            var problems: [String] = [], notes: [String] = []
        }

        func resolve(_ built: [Built]) -> Resolved {
            var res = Resolved(holdsAt: Array(repeating: [], count: actors.count), overlays: Array(repeating: [], count: actors.count))
            // seats, in time order of the sits' starts, ties by actor name
            var claims: [(ai: Int, c: Claim)] = []
            for (ai, b) in built.enumerated() { for c in b.claims { claims.append((ai, c)) } }
            claims.sort { ($0.c.t0, actors[$0.ai].name, $0.c.n) < ($1.c.t0, actors[$1.ai].name, $1.c.n) }
            var holders: [(ai: Int, c: Claim, slot: Int?)] = []
            for e in claims {
                let live = holders.filter { $0.ai != e.ai && $0.c.seat == e.c.seat && $0.c.t0 <= e.c.t0 && e.c.t0 < $0.c.release }
                if let count = pieces[e.c.seat].recipe.seats?.count {
                    // a drawing with seats (FORMAT-2 §20.2): the seat asked for, else the first free one in number order
                    let k = key(actors[e.ai], e.c.n), taken = Set(live.compactMap(\.slot))
                    let slot = e.c.want.flatMap { taken.contains($0) ? nil : $0 } ?? (0..<count).first { !taken.contains($0) }
                    if let s = slot {
                        if let w = e.c.want, w != s, let h = live.first(where: { $0.slot == w }) {
                            res.notes.append("note: \(label(actors[e.ai], e.c.n)): seat \(w + 1) of \(pieces[e.c.seat].label) is taken by \(actors[h.ai].name); sits in seat \(s + 1)")
                        }
                        res.slots[k] = s; holders.append((e.ai, e.c, s))
                    } else {
                        res.second.insert(k)
                        res.notes.append("note: \(label(actors[e.ai], e.c.n)): every seat of \(pieces[e.c.seat].label) is taken (by \(live.map { actors[$0.ai].name }.joined(separator: ", "))); sits on the ground in front of it")
                    }
                } else if let h = live.first {
                    res.second.insert(key(actors[e.ai], e.c.n))
                    res.notes.append("note: \(label(actors[e.ai], e.c.n)): seat \(pieces[e.c.seat].label) is taken by \(actors[h.ai].name); sits on the ground in front of it")
                } else { holders.append((e.ai, e.c, nil)) }
            }
            // what is held, in time order of the takes' and gives' midpoints, ties by actor name then action
            enum Kind { case take(Int), give(Int, Double, Double) }
            var events: [(tm: Double, ai: Int, n: Int, kind: Kind)] = []
            for (ai, b) in built.enumerated() {
                for e in b.takes { events.append((e.tm, ai, e.n, .take(e.piece))) }
                for e in b.gives { events.append((e.tm, ai, e.n, .give(e.to, e.from, e.until))) }
            }
            events.sort { ($0.tm, actors[$0.ai].name, $0.n) < ($1.tm, actors[$1.ai].name, $1.n) }
            var holds: [[String: Any]?] = actors.map(\.holds0)
            var holdPiece: [Int?] = Array(repeating: nil, count: actors.count)
            var heldBy: [Int: Int] = [:]
            var played = actors
            for i in played.indices { played[i].segs = built[i].segs }
            func gestureOnly(_ ai: Int, _ n: Int, _ why: String) {
                res.problems.append("\(label(actors[ai], n)): \(why); it stays a gesture")
                res.gestured.insert(key(actors[ai], n))
            }
            func leftOut(_ ai: Int, _ n: Int, _ why: String) {
                let k = key(actors[ai], n)
                res.excluded.insert(k); res.excludedProblems[k] = "\(label(actors[ai], n)): \(why); it is left out"
            }
            /// Both reach to a hand-off point between them: halfway between the hips, as high as the giver's hand goes
            /// with its near arm out; the receiver turns to face the giver and keeps facing so until its next action.
            var rigs: [Int: ReachRig?] = [:]
            func rig(_ i: Int) -> ReachRig? {
                if let r = rigs[i] { return r }
                let r = ReachRig(actors[i].recipe, variants: actors[i].variants)
                rigs[i] = .some(r); return r
            }
            func reachToEachOther(giver gi: Int, receiver ri: Int, n: Int, from: Double, until: Double, tm: Double) {
                guard until > from else { return }                        // an empty window reaches for nothing
                let g = HouseReel.state(played[gi], tm, reach: false), r = HouseReel.state(played[ri], tm, reach: false)
                func person(_ p: ActorPose?) -> HousePose { if case .person(let q)? = p { return q }; return HousePose() }
                let gx = g.pos.x + (g.flip ? actors[gi].hipR : actors[gi].hipL)
                let rx0 = r.pos.x + (r.flip ? actors[ri].hipR : actors[ri].hipL)
                let faceLeft = gx < rx0                                   // the receiver turns to face the giver
                let rx = r.pos.x + (faceLeft ? actors[ri].hipR : actors[ri].hipL)
                guard let rigG = rig(gi) else { return }
                var out = person(g.pose)
                out.arm[.near] = 70; out.elbow[.near] = 10
                let h = CGPoint(x: (gx + rx) / 2, y: rigG.world(out, pos: g.pos, flip: g.flip, scale: actors[gi].scale).y)
                // the facing is kept until the receiver's next action, or its first step
                var keep = Double.infinity
                let segs = played[ri].segs
                if let k = HouseReel.lastSeg(segs, from) {
                    let n0 = segs[k].n
                    keep = segs[k...].first { $0.n != n0 || ($0.walk && $0.t1 > $0.t0) }?.t0 ?? .infinity
                }
                let rigR = rig(ri)
                for (who, base, pos, flip, rig) in [(gi, person(g.pose), g.pos, g.flip, Optional(rigG)), (ri, person(r.pose), r.pos, faceLeft, rigR)] {
                    guard let s = solver.solve(actors[who], base: base, pos: pos, flip: flip, target: h, crouch: base.drop < 10, rig: rig) else { continue }
                    if s.distance > HouseReel.reachMiss {
                        res.notes.append("note: \(label(actors[gi], n)): \(who == gi ? actors[gi].name : actors[ri].name) can only reach within \(Int(s.distance.rounded())) units of the hand-off")
                    }
                    res.overlays[who].append(Overlay(from: from, to: until, pose: s.pose, flip: who == ri && faceLeft != r.flip ? faceLeft : nil, flipUntil: keep))
                }
            }
            func change(_ ai: Int, _ tm: Double) { res.holdsAt[ai].append((tm, holds[ai])) }
            // a ship that sinks has nobody inside (SW1): alight them first
            for (vi, bv) in built.enumerated() {
                for sg in bv.segs where sg.walk && sg.sink != nil {
                    let inside = built.enumerated().flatMap { (ai, ob) in
                        ob.insides.filter { $0.vehicle == vi && $0.t0 <= sg.t0 + 1e-9 && sg.t0 < $0.t1 - 1e-9 }.map { _ in actors[ai].name }
                    }.sorted()
                    guard !inside.isEmpty else { continue }
                    leftOut(vi, sg.n, "\(inside.joined(separator: ", ")) \(inside.count == 1 ? "is" : "are") inside \(actors[vi].name); alight them first")
                }
            }
            for e in events {
                switch e.kind {
                case .take(let pi):
                    let pc = pieces[pi]
                    if let h = heldBy[pi], h != e.ai { leftOut(e.ai, e.n, "\(pc.label) is held by \(actors[h].name)"); continue }
                    if let h = holds[e.ai] { leftOut(e.ai, e.n, "already holds \(h["use"] as? String ?? "something")"); continue }
                    var h: [String: Any] = ["use": pc.use]
                    if pc.glow { h["glow"] = true }
                    holds[e.ai] = h; holdPiece[e.ai] = pi; heldBy[pi] = e.ai
                    res.hidden[pi] = min(res.hidden[pi] ?? .infinity, e.tm)
                    change(e.ai, e.tm)
                case .give(let ri, let from, let until):
                    guard let h = holds[e.ai] else { gestureOnly(e.ai, e.n, "has nothing to give"); continue }
                    guard actors[ri].recipe.kind != "animal" else { gestureOnly(e.ai, e.n, "cannot give to \(actors[ri].name), who is an animal"); continue }
                    let g = HouseReel.state(played[e.ai], e.tm), r = HouseReel.state(played[ri], e.tm)
                    let gx = g.pos.x + (g.flip ? actors[e.ai].hipR : actors[e.ai].hipL), rx = r.pos.x + (r.flip ? actors[ri].hipR : actors[ri].hipL)
                    let dist = abs(gx - rx)
                    guard dist <= HouseReel.giveReach, abs(g.pos.y - r.pos.y) <= 30 else {
                        gestureOnly(e.ai, e.n, "is too far to give to \(actors[ri].name) (\(Int(hypot(dist, abs(g.pos.y - r.pos.y)).rounded())) units; within \(Int(HouseReel.giveReach)))")
                        continue
                    }
                    guard holds[ri] == nil else { gestureOnly(e.ai, e.n, "\(actors[ri].name)'s hand is full"); continue }
                    var walking = false
                    var wk = HouseReel.lastSeg(played[ri].segs, until) ?? -1
                    while wk >= 0, played[ri].segs[wk].t1 > from {
                        let sg = played[ri].segs[wk]
                        if sg.walk && sg.t1 > sg.t0 && sg.t0 < until { walking = true; break }
                        wk -= 1
                    }
                    if walking { gestureOnly(e.ai, e.n, "\(actors[ri].name) is walking"); continue }
                    reachToEachOther(giver: e.ai, receiver: ri, n: e.n, from: from, until: until, tm: e.tm)
                    holds[ri] = h; holds[e.ai] = nil
                    res.received[ri, default: []].append(Received(t: e.tm, hand: (h["hand"] as? String) == "far" ? .far : .near))
                    holdPiece[ri] = holdPiece[e.ai]; holdPiece[e.ai] = nil
                    if let p = holdPiece[ri] { heldBy[p] = ri }
                    change(e.ai, e.tm); change(ri, e.tm)
                }
            }
            return res
        }

        /// Which way each say or think with a `to` (and no `facing`) turns: toward the named actor's middle at the action's start.
        func faceTargets(_ built: [Built]) -> [String: Bool] {
            var out: [String: Bool] = [:]
            for (ai, list) in acts.enumerated() {
                for act in list {
                    guard act.face == nil, let to = act.toName, let ti = actors.firstIndex(where: { $0.name == to }), ti != ai,
                          let t0 = built[ai].segs.first(where: { $0.n == act.n })?.t0 else { continue }
                    let me = HouseReel.state(actors[ai], t0, reach: false).pos.x + actors[ai].width / 2
                    let you = HouseReel.state(actors[ti], t0, reach: false).pos.x + actors[ti].width / 2
                    if you != me { out[key(actors[ai], act.n)] = you < me }
                }
            }
            return out
        }

        // MARK: both passes, until nothing changes

        mutating func run() -> Played {
            var built: [Built] = [], res = Resolved(holdsAt: [], overlays: [])
            var steady = false
            // vehicles first (M3): their drives depend on nobody, and boarding and alighting look at where they are
            for i in actors.indices where actors[i].isVehicle { actors[i].segs = build(i).segs }
            for _ in 0..<8 {
                built = actors.indices.map { build($0) }
                for i in actors.indices { actors[i].segs = built[i].segs }
                res = resolve(built)
                let fresh = res.excluded.subtracting(excluded)
                for (k, v) in res.excludedProblems { excludedProblems[k] = v }
                excluded.formUnion(res.excluded)
                let nextFaces = faceTargets(built)
                steady = fresh.isEmpty && res.second == second && res.slots == slots && nextFaces == faces && res.gestured == gestured && res.received == received
                second = res.second; slots = res.slots; faces = nextFaces; gestured = res.gestured; received = res.received
                if steady { break }
            }
            if !steady {
                // still changing after 8 rounds: play what the final sets say, so the segments match the exclusions and seats
                built = actors.indices.map { build($0) }
                for i in actors.indices { actors[i].segs = built[i].segs }
                res = resolve(built)
                for (k, v) in res.excludedProblems { excludedProblems[k] = v }
            }
            let hidden = res.hidden.sorted { $0.key < $1.key }.map { (piece: $0.key, t: $0.value) }
            let seats = rides(built)
            return Played(segs: built.map(\.segs), holdsAt: res.holdsAt, overlays: res.overlays, hidden: hidden,
                          problems: built.flatMap(\.problems) + excludedProblems.sorted { $0.key < $1.key }.map(\.value) + res.problems,
                          notes: built.flatMap(\.notes) + res.notes + seats.notes, rides: seats.rides)
        }

        // MARK: riders and windows (M3)

        /// Who sits in which window, in order of getting in (a driver first at the same time, then by name). A driver
        /// takes the driver's window; anyone else takes the free window nearest the back, and leaves the driver's
        /// window to a vehicle's driver. With no window free, or none drawn, the rider is not shown (a note).
        func rides(_ built: [Built]) -> (rides: [Ride], notes: [String]) {
            var entries: [(ai: Int, vi: Int, t0: Double, t1: Double, n: Int)] = []
            for (ai, b) in built.enumerated() { for e in b.insides where e.t1 > e.t0 { entries.append((ai, e.vehicle, e.t0, e.t1, e.n)) } }
            func drives(_ e: (ai: Int, vi: Int, t0: Double, t1: Double, n: Int)) -> Bool { actors[e.vi].driver == actors[e.ai].name }
            entries.sort { ($0.t0, drives($0) ? 0 : 1, actors[$0.ai].name) < ($1.t0, drives($1) ? 0 : 1, actors[$1.ai].name) }
            var out: [Ride] = [], notes: [String] = []
            var taken: [Int: [(name: String, t0: Double, t1: Double)]] = [:]
            var bare = Set<Int>()
            for e in entries {
                let v = actors[e.vi], r = actors[e.ai].recipe, spec0 = v.vehicle ?? .plain
                var ride = Ride(rider: e.ai, vehicle: e.vi, t0: e.t0, t1: e.t1)
                // the head as drawn in the window: the rider's house head at the rider's size, in the vehicle's units
                let shown = HouseRig.shown(r, variants: actors[e.ai].variants).map(\.add)
                var spec = (r.houseHead ?? HouseHeadSpec()).resolved(variants: r.variants.filter(actors[e.ai].variants.contains))
                if let h = actors[e.ai].head, let m = try? spec.merging(json: h) { spec = m }
                let R = shown.first { $0.part == "head" }.map { min($0.w, $0.h) / 2 } ?? HouseHead.r0
                ride.spec = spec
                ride.radius = R * (spec.child ? HouseRecipeDraw.childHead : 1) * actors[e.ai].scale / v.scale
                ride.colours = HouseHead.Colours.plain(skin: HouseRecipeDraw.skins[spec.skin] ?? HouseRecipeDraw.skins["skin2"]!, accent: r.bodyColour)
                if spec0.windows.isEmpty {
                    if bare.insert(e.vi).inserted { notes.append("note: scene \(scene) actor \(v.name): its drawing has no windows; people inside it are not shown") }
                } else {
                    let back = spec0.windows.reversed().map(\.name)
                    let dw = spec0.driverWindow
                    let order = drives(e) ? [dw!] + back.filter { $0 != dw } : (v.driver != nil ? back.filter { $0 != dw } : back)
                    if let w = order.first(where: { w in !(taken[e.vi] ?? []).contains { $0.name == w && $0.t0 < e.t1 && e.t0 < $0.t1 } }) {
                        taken[e.vi, default: []].append((w, e.t0, e.t1))
                        ride.window = spec0.windows.first { $0.name == w }!.box
                    } else {
                        notes.append("note: scene \(scene) actor \(actors[e.ai].name): no window of \(v.name) is free; \(actors[e.ai].name) is not shown inside")
                    }
                }
                out.append(ride)
            }
            return (out, notes)
        }
    }
}
