import CoreGraphics

// The hooks the engine calls and a host fills in. StageCore never names a host's content: a host sets these
// at start-up. Without a host, the defaults below draw the Staged cast and the Staged prints, and nothing else.

/// One print option: a pattern name (as the engine's pattern set spells it), the irregularity, the wear and the scale.
public typealias RoomPrintOption = (pattern: String, irregularity: Double, wear: Double, scale: Double)

/// One row of a word table: a word, its pattern and the optional knobs, in priority order.
public typealias PrintWordRow = (word: String, pattern: String, scale: Double?, density: Double?, irregularity: Double?,
                                 wear: Double?, inks: [String])

public enum StageHooks {
    /// The print for a room key the host knows, or nil. Default: the Staged keys (see StageDefaults).
    public static var roomPrint: (String) -> RoomPrintOption? = { StageDefaults.roomPrint($0) }
    /// Every room key with a print, for the sheets.
    public static var roomKeys: () -> [String] = { StageDefaults.roomKeys }
    /// The word rows, in priority order, for prints chosen from a word.
    public static var wordRows: () -> [PrintWordRow] = { StageWordTable.rows }
    /// The standing height of a cast role in world units, or nil for the default reference height.
    public static var standingHeight: (String) -> CGFloat? = { StagePerson.standingHeight($0) }
    /// The room words a host sets for its own rooms (a room key to the words that choose its print), or none.
    public static var roomWordOverride: () -> [String: [String]] = { [:] }
    /// The ground word of each room key (grass, sand, earth or none), set by the host; empty by default.
    public static var groundWords: () -> [String: String] = { [:] }
    /// The marks of the people and props in a frame that the engine does not draw on its own.
    public static var drawFrame: (SceneFrame) -> [Mark] = { StageDefaults.drawFrame($0) }
}

/// The defaults: the Staged prints and cast. They are the only content in StageCore that is not a generic rule.
public enum StageDefaults {
    /// A prop name no shape set draws: a coloured dome, its colour chosen by the name (the same placeholder the host's
    /// prop lookup uses, so a prop draws the same with or without a host).
    public static func placeholderProp(_ name: String, at p: CGPoint) -> [Mark] {
        let inks: [Ink] = [.red, .ochre, .blue, .green, .grey]
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7fffffff }
        return [M(domeP(p.x, p.y, 11, 0.8), fill: inks[hash % inks.count], stroke: .plum, layer: 5, sortY: p.y)]
    }

    /// The Staged room keys: the plank print and the cut-stone print the kit asks for.
    public static let prints: [String: RoomPrintOption] = [
        "plank": ("planks", 0.2, 0, 1),
        "cut": ("ashlar", 0.08, 0, 1),
    ]
    public static func roomPrint(_ key: String) -> RoomPrintOption? { prints[key] }
    public static var roomKeys: [String] { Array(prints.keys) }

    /// The people and props of a frame: the Staged cast in its figure scale, and the Staged props, scaled to the
    /// world as the the host figures are (figure scale 1.75; props at the world scale 1.4).
    public static func drawFrame(_ f: SceneFrame) -> [Mark] {
        var out: [Mark] = []
        for o in f.objects where o.visible {
            if o.kind == .person, o.variant.hasPrefix("full:"), let look = StagePerson.looks[String(o.variant.dropFirst(5))] {
                let role = String(o.variant.dropFirst(5))
                out += StagePerson.draw(role: role, pose: o.pose, anchor: o.anchor, facing: o.facing, dist: o.dist, t: f.t,
                                        scale: StagePerson.figureScale * look.scale)
            } else if o.kind == .person, o.variant.hasPrefix("full:cast:"), let c = CastReel.cast(fromKey: String(o.variant.dropFirst(5))) {
                out += CastDraw.marks(c, pose: o.pose, anchor: o.anchor, facing: o.facing, dist: o.dist, t: f.t,
                                      scale: StagePerson.figureScale)
            } else if o.kind == .dog {
                out += StageDog.marks(pose: o.pose, anchor: o.anchor, facing: o.facing, scale: StagePerson.figureScale, t: f.t)
            } else if o.kind == .prop {
                let shape = StageProps.shape(o.variant, at: o.anchor) ?? placeholderProp(o.variant, at: o.anchor)
                let k = StagePerson.worldScale * (o.size?.width ?? 1)
                out += shape.map { mk -> Mark in
                    var m = mk
                    m.path = transformed(mk.path, CGAffineTransform(translationX: o.anchor.x, y: o.anchor.y).scaledBy(x: k, y: k)
                                          .translatedBy(x: -o.anchor.x, y: -o.anchor.y))
                    m.bounds = m.path.boundingBoxOfPath
                    return m
                }
            }
        }
        return out
    }
}
