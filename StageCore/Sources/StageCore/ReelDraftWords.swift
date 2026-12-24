import Foundation

// The reel maker's words and camera (RM5a, D-0069): a reel's cards (the opening and each scene's `card`), a scene's
// captions and marks, the reel's credit and rights, a scene's `camera` and its `shots` (in house reels only camera
// moves, `pan`), read from the reel's own text, and the edits the inspector and the timeline make to them. Only keys
// the format has are written (HouseReel's lists), a new key goes where the format puts it among the keys the block has,
// and only the values an edit names change: every other key, shown or not, keeps its text. Times are written to a
// tenth of a second, positions in whole house units. Each edit returns false (or nil), changing nothing, when it
// can't be done.

extension ReelDraft {
    // MARK: places and the shared writing

    static let topOrder = ["format", "title", "credit", "rights", "opening"]
    static let cardKeys = ["title", "lines", "seconds"]
    static let captionKeys = ["text", "at", "seconds", "sound"]
    static let creditOrder = ["format", "title", "credit"]
    static let rightsOrder = ["format", "title", "credit", "rights"]
    static let openingOrder = ["format", "title", "credit", "rights", "opening"]
    static let cameraNumberKeys = ["x", "y", "w"]

    func hasScene(_ i: Int) -> Bool { source.node(at: Self.scenePath(i))?.members != nil }
    static func cardPath(_ scene: Int?) -> [ReelSource.Step] { scene.map { scenePath($0) + [.key("card")] } ?? [.key("opening")] }
    static func captionsPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("captions")] }
    static func marksPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("marks")] }
    static func shotsPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("shots")] }
    static func cameraPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("camera")] }

    /// Whether two written values mean the same: numbers by value ("4.0" is "4"), text by what it says, blocks and
    /// lists member by member.
    static func same(_ a: ReelSource.Node, _ b: ReelSource.Node) -> Bool {
        switch (a, b) {
        case (.scalar(let x), .scalar(let y)):
            if let p = a.number, let q = b.number { return p == q }
            if let p = a.string, let q = b.string { return p == q }
            return x == y
        case (.object(let x, _), .object(let y, _)):
            return x.count == y.count && zip(x, y).allSatisfy { $0.key == $1.key && same($0.value, $1.value) }
        case (.array(let x, _), .array(let y, _)):
            return x.count == y.count && zip(x, y).allSatisfy { same($0.value, $1.value) }
        default: return false
        }
    }

    /// A new block or list as a value of the object at `path`: on one line, like it, when it is written on one line.
    func newNode(_ v: ReelSource.Value, in path: [ReelSource.Step], of obj: ReelSource.Node) -> ReelSource.Node {
        switch v {
        case .object, .array:
            if let ms = obj.members, let first = ms.first, !ms.contains(where: { ($0.lead + $0.colon + $0.tail).contains(where: \.isNewline) }) {
                var st = source.style
                st.unit = nil
                st.colon = first.colon
                st.gap = ms.count > 1 ? ms[1].lead : " "
                return ReelSource(style: st).node(v, depth: path.count + 1)
            }
        default: break
        }
        return source.node(v, depth: path.count + 1)
    }

    /// Writes `key: v` into the block at `path`: a value replacing one keeps that one's layout; a new key goes in the
    /// order's place among the keys the block has. False when the block isn't there, or it already says that.
    @discardableResult
    mutating func setKey(_ path: [ReelSource.Step], _ key: String, _ v: ReelSource.Value, order: [String]) -> Bool {
        guard let obj = source.node(at: path), obj.members != nil else { return false }
        let at = order.firstIndex(of: key) ?? order.count
        let old = obj[key]
        let new = old.map { source.node(v, depth: path.count + 1, like: $0) } ?? newNode(v, in: path, of: obj)
        if let old, Self.same(old, new) { return false }
        return source.set(key, node: new, in: path, after: Array(order.prefix(at)), before: Array(order.dropFirst(at + 1)))
    }

    /// Writes a scene's key in the scene's own order.
    @discardableResult
    mutating func setSceneKey(_ scene: Int, _ key: String, _ v: ReelSource.Value) -> Bool {
        setKey(Self.scenePath(scene), key, v, order: HouseReel.sceneKeys)
    }

    /// Takes entry i out of the list at scene i's `key`; the key goes with its last entry.
    @discardableResult
    mutating func removeListEntry(_ scene: Int, _ key: String, _ i: Int) -> Bool {
        let list = Self.scenePath(scene) + [.key(key)]
        guard let es = source.node(at: list)?.elements, es.indices.contains(i) else { return false }
        if es.count == 1 { return source.remove(key, in: Self.scenePath(scene)) }
        return source.removeElement(at: i, in: list)
    }

    /// Appends `entry` to the list at scene i's `key` (laid out like the entry before it); a scene with no list gets
    /// one. Returns its place.
    mutating func appendListEntry(_ scene: Int, _ key: String, _ entry: ReelSource.Value) -> Int? {
        guard hasScene(scene) else { return nil }
        let path = Self.scenePath(scene) + [.key(key)]
        if let es = source.node(at: path)?.elements {
            let node = source.node(entry, depth: path.count + 1, like: es.last?.value)
            return source.insert(node, at: es.count, in: path) ? es.count : nil
        }
        guard source.node(at: path) == nil else { return nil }       // not a list: the check reports it
        return setSceneKey(scene, key, .array([entry])) ? 0 : nil
    }

    /// Whether entry i of the list is a block of fields.
    func isBlock(_ path: [ReelSource.Step]) -> Bool { source.node(at: path)?.members != nil }

    static func keys(_ n: ReelSource.Node, except shown: [String]) -> [String] {
        var out: [String] = []
        for m in n.members ?? [] where !shown.contains(m.key) && !out.contains(m.key) { out.append(m.key) }
        return out
    }

    /// Text that is one line: any newline (a typed or pasted return, a line or paragraph separator) is a space, then trimmed.
    static func oneLine(_ s: String) -> String {
        var out = String.UnicodeScalarView()
        for u in s.replacingOccurrences(of: "\r\n", with: " ").unicodeScalars {
            if CharacterSet.newlines.contains(u) { out.append(" ") } else { out.append(u) }
        }
        return String(out).trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// A time as written: snapped to a tenth, within `range`; nil when it can't be (not a number, or outside).
    static func time(_ v: Double, _ range: ClosedRange<Double>) -> Double? {
        guard v.isFinite else { return nil }
        let s = snap(v)
        guard s >= range.lowerBound - 1e-9, s <= range.upperBound + 1e-9 else { return nil }
        return max(range.lowerBound, min(range.upperBound, s))
    }

    /// The most seconds a caption or a camera move may take or start at.
    static let maxTime = StagePlay.maxActionSeconds

    // MARK: cards (the opening, and a scene's card)

    /// A card as written: a scene's `card`, or the reel's `opening` (scene nil).
    public struct Card: Equatable {
        public let title: String?
        public let lines: [String]
        public let seconds: Double?
        /// Whether it is a block of fields at all (one that isn't can only be removed).
        public let isObject: Bool
        /// The keys it has that the maker doesn't edit, kept as written.
        public let kept: [String]
    }

    /// The card of scene i (or the reel's opening, for nil), or nil when there is none.
    public func card(_ scene: Int?) -> Card? {
        if let s = scene, !hasScene(s) { return nil }
        guard let n = source.node(at: Self.cardPath(scene)) else { return nil }
        return Card(title: n["title"]?.string, lines: (n["lines"]?.elements ?? []).compactMap { $0.value.string },
                    seconds: n["seconds"]?.number, isObject: n.members != nil, kept: Self.keys(n, except: Self.cardKeys))
    }

    /// Adds a card `{ "title": … }`: a scene's, titled with the scene's title (else its id); the opening, with the
    /// reel's title. False when it already has one.
    @discardableResult
    public mutating func addCard(_ scene: Int?) -> Bool {
        guard card(scene) == nil else { return false }
        let base: String
        if let s = scene {
            guard hasScene(s) else { return false }
            let sc = scenes[s]
            base = sc.title.isEmpty ? sc.id : sc.title
        } else { base = title }
        var t = Self.oneLine(base)
        if t.isEmpty { t = "Title" }
        t = String(t.prefix(HouseText.maxTitleChars))
        let value = ReelSource.Value.object([("title", .string(t))])
        if let s = scene { return setSceneKey(s, "card", value) }
        return setKey([], "opening", value, order: Self.openingOrder)
    }

    @discardableResult
    public mutating func removeCard(_ scene: Int?) -> Bool {
        guard card(scene) != nil else { return false }
        if let s = scene { return source.remove("card", in: Self.scenePath(s)) }
        return source.remove("opening", in: [])
    }

    /// The card's title: trimmed, not empty, at most 160 characters.
    @discardableResult
    public mutating func setCardTitle(_ scene: Int?, _ title: String) -> Bool {
        let t = Self.oneLine(title)
        guard card(scene)?.isObject == true, !t.isEmpty, t.count <= HouseText.maxTitleChars else { return false }
        return setKey(Self.cardPath(scene), "title", .string(t), order: Self.cardKeys)
    }

    /// The card's lines: trimmed, empty ones dropped; none takes `lines` out. At most 3 lines of 80 characters.
    @discardableResult
    public mutating func setCardLines(_ scene: Int?, _ lines: [String]) -> Bool {
        let ls = lines.map(Self.oneLine).filter { !$0.isEmpty }
        guard card(scene)?.isObject == true, ls.count <= HouseText.maxCardLines, ls.allSatisfy({ $0.count <= HouseText.maxCardLineChars }) else { return false }
        let path = Self.cardPath(scene)
        if ls.isEmpty { return source.remove("lines", in: path) }
        return setKey(path, "lines", .array(ls.map { .string($0) }), order: Self.cardKeys)
    }

    /// How long the card shows: nil takes `seconds` out (the 4 s default); else 0.5 to 60, to a tenth.
    @discardableResult
    public mutating func setCardSeconds(_ scene: Int?, _ seconds: Double?) -> Bool {
        guard card(scene)?.isObject == true else { return false }
        let path = Self.cardPath(scene)
        guard let seconds else { return source.remove("seconds", in: path) }
        guard let s = Self.time(seconds, HouseText.cardSeconds) else { return false }
        return setKey(path, "seconds", Self.seconds(s), order: Self.cardKeys)
    }

    // MARK: captions

    /// One entry of a scene's `captions`, as written.
    public struct Caption: Equatable {
        public let index: Int
        public let text: String?
        public let at: Double?
        public let seconds: Double?
        public let sound: Bool
        public let isObject: Bool
        public let kept: [String]
    }

    /// Scene i's captions, every entry as written, by place.
    public func captions(_ scene: Int) -> [Caption] {
        guard let es = source.node(at: Self.captionsPath(scene))?.elements else { return [] }
        return es.enumerated().map { k, e in
            Caption(index: k, text: e.value["text"]?.string, at: e.value["at"]?.number, seconds: e.value["seconds"]?.number,
                    sound: e.value["sound"]?.bool ?? false, isObject: e.value.members != nil, kept: Self.keys(e.value, except: Self.captionKeys))
        }
    }

    /// Adds `{ "text", "at" }` at the end of scene i's `captions` (no `seconds`: it shows for its reading time).
    /// `at` is scene time, 0 to 3600; the text is trimmed, not empty, at most 200 characters. Returns its place.
    public mutating func addCaption(_ scene: Int, at: Double, text: String) -> Int? {
        let t = Self.oneLine(text)
        guard let a = Self.time(at, 0...Self.maxTime), !t.isEmpty, t.count <= HouseText.maxCaptionChars else { return nil }
        return appendListEntry(scene, "captions", .object([("text", .string(t)), ("at", Self.seconds(a))]))
    }

    func captionPath(_ scene: Int, _ i: Int) -> [ReelSource.Step] { Self.captionsPath(scene) + [.index(i)] }

    @discardableResult
    public mutating func setCaptionText(_ scene: Int, _ i: Int, _ text: String) -> Bool {
        let t = Self.oneLine(text)
        guard isBlock(captionPath(scene, i)), !t.isEmpty, t.count <= HouseText.maxCaptionChars else { return false }
        return setKey(captionPath(scene, i), "text", .string(t), order: Self.captionKeys)
    }

    /// When the caption starts, in scene time (0 to 3600); nil takes `at` out (0).
    @discardableResult
    public mutating func setCaptionAt(_ scene: Int, _ i: Int, _ at: Double?) -> Bool {
        guard isBlock(captionPath(scene, i)) else { return false }
        guard let at else { return source.remove("at", in: captionPath(scene, i)) }
        guard let a = Self.time(at, 0...Self.maxTime) else { return false }
        return setKey(captionPath(scene, i), "at", Self.seconds(a), order: Self.captionKeys)
    }

    /// How long the caption shows (0.1 to 3600); nil takes `seconds` out (its reading time).
    @discardableResult
    public mutating func setCaptionSeconds(_ scene: Int, _ i: Int, _ seconds: Double?) -> Bool {
        guard isBlock(captionPath(scene, i)) else { return false }
        guard let seconds else { return source.remove("seconds", in: captionPath(scene, i)) }
        guard let s = Self.time(seconds, Self.timeStep...Self.maxTime) else { return false }
        return setKey(captionPath(scene, i), "seconds", Self.seconds(s), order: Self.captionKeys)
    }

    /// Whether the caption has its typing sound; false takes the key out.
    @discardableResult
    public mutating func setCaptionSound(_ scene: Int, _ i: Int, _ on: Bool) -> Bool {
        guard isBlock(captionPath(scene, i)) else { return false }
        guard on else { return source.remove("sound", in: captionPath(scene, i)) }
        return setKey(captionPath(scene, i), "sound", .bool(true), order: Self.captionKeys)
    }

    @discardableResult
    public mutating func removeCaption(_ scene: Int, _ i: Int) -> Bool { removeListEntry(scene, "captions", i) }

    /// The caption and the mark an action carries, as written (the mark's word as it is: `horns`, `devil-ears`,
    /// `anti-halo`, or anything else). Set them with `setAction(scene, k, "caption" / "mark", …)`.
    public func actionWords(_ scene: Int, _ k: Int) -> (caption: String?, mark: String?) {
        let f = fields(scene, k)
        return (f["caption"]?.string, f["mark"]?.string)
    }

    // MARK: marks

    /// One entry of a scene's `marks`, as written.
    public struct MarkEntry: Equatable {
        public let index: Int
        public let mark: String?
        public let actor: String?
        public let from: Double?
        public let to: Double?
        public let isObject: Bool
        public let kept: [String]
    }

    public func marks(_ scene: Int) -> [MarkEntry] {
        guard let es = source.node(at: Self.marksPath(scene))?.elements else { return [] }
        return es.enumerated().map { k, e in
            MarkEntry(index: k, mark: e.value["mark"]?.string, actor: e.value["actor"]?.string, from: e.value["from"]?.number,
                      to: e.value["to"]?.number, isObject: e.value.members != nil, kept: Self.keys(e.value, except: HouseReel.markKeys))
        }
    }

    func markPath(_ scene: Int, _ i: Int) -> [ReelSource.Step] { Self.marksPath(scene) + [.index(i)] }

    /// Adds `{ "mark": "horns", "actor", "from", "to" }` at the end of scene i's `marks`: on an actor of the scene,
    /// from 0 or later to a later time. Returns its place.
    public mutating func addMark(_ scene: Int, actor: String, from: Double, to: Double) -> Int? {
        guard self.actor(scene, actor) != nil, let a = Self.time(from, 0...Self.maxTime), let b = Self.time(to, 0...Self.maxTime), b > a else { return nil }
        return appendListEntry(scene, "marks", .object([("mark", .string("horns")), ("actor", .string(actor)),
                                                        ("from", Self.seconds(a)), ("to", Self.seconds(b))]))
    }

    @discardableResult
    public mutating func setMarkActor(_ scene: Int, _ i: Int, _ actor: String) -> Bool {
        guard isBlock(markPath(scene, i)), self.actor(scene, actor) != nil else { return false }
        return setKey(markPath(scene, i), "actor", .string(actor), order: HouseReel.markKeys)
    }

    /// When the mark starts (0 or later, before its end); nil takes `from` out (0).
    @discardableResult
    public mutating func setMarkFrom(_ scene: Int, _ i: Int, _ from: Double?) -> Bool {
        let path = markPath(scene, i)
        guard isBlock(path) else { return false }
        guard let from else { return source.remove("from", in: path) }
        guard let a = Self.time(from, 0...Self.maxTime), a < (source.node(at: path)?["to"]?.number ?? Double.infinity) else { return false }
        return setKey(path, "from", Self.seconds(a), order: HouseReel.markKeys)
    }

    /// When the mark ends (after its start); nil takes `to` out (the scene's end).
    @discardableResult
    public mutating func setMarkTo(_ scene: Int, _ i: Int, _ to: Double?) -> Bool {
        let path = markPath(scene, i)
        guard isBlock(path) else { return false }
        guard let to else { return source.remove("to", in: path) }
        guard let b = Self.time(to, 0...Self.maxTime), b > (source.node(at: path)?["from"]?.number ?? 0) else { return false }
        return setKey(path, "to", Self.seconds(b), order: HouseReel.markKeys)
    }

    @discardableResult
    public mutating func removeMark(_ scene: Int, _ i: Int) -> Bool { removeListEntry(scene, "marks", i) }

    // MARK: credit and rights

    /// The reel's `credit` (empty when it has none).
    public var credit: String { source.root["credit"]?.string ?? "" }

    /// The credit: trimmed; empty takes the key out.
    @discardableResult
    public mutating func setCredit(_ s: String) -> Bool {
        let t = Self.oneLine(s)
        if t.isEmpty { return source.remove("credit", in: []) }
        return setKey([], "credit", .string(t), order: Self.creditOrder)
    }

    /// The reel's `rights` notice as written.
    public var rightsNotice: String? { source.root["rights"]?["notice"]?.string }
    /// The other keys of `rights`, kept as written.
    public var rightsKept: [String] { source.root["rights"].map { Self.keys($0, except: ["notice"]) } ?? [] }

    /// The rights notice: trimmed, at most 400 characters; empty or nil takes `notice` out, and `rights` with it when
    /// nothing else is in it.
    @discardableResult
    public mutating func setRightsNotice(_ s: String?) -> Bool {
        let t = s?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let path: [ReelSource.Step] = [.key("rights")]
        guard t.isEmpty else {
            guard t.count <= HouseReel.maxNoticeChars else { return false }
            guard let r = source.node(at: path) else {
                return setKey([], "rights", .object([("notice", .string(t))]), order: Self.rightsOrder)
            }
            return setKey(path, "notice", .string(t), order: ["notice"] + Self.keys(r, except: ["notice"]))
        }
        guard let ms = source.node(at: path)?.members, ms.contains(where: { $0.key == "notice" }) else { return false }
        if ms.allSatisfy({ $0.key == "notice" }) { return source.remove("rights", in: []) }
        return source.remove("notice", in: path)
    }

    // MARK: the camera

    /// A scene's `camera` as written: numbers (`x`, `y`, `w`), or a `fit` of names (and its `pad`).
    public struct Camera: Equatable {
        public let x: Double?, y: Double?, w: Double?
        public let fit: [String]?
        public let pad: Double?
        public let isObject: Bool
        public let kept: [String]
    }

    public func camera(_ scene: Int) -> Camera? {
        guard hasScene(scene), let n = source.node(at: Self.cameraPath(scene)) else { return nil }
        return Camera(x: n["x"]?.number, y: n["y"]?.number, w: n["w"]?.number, fit: n["fit"]?.elements.map { $0.compactMap { $0.value.string } },
                      pad: n["pad"]?.number, isObject: n.members != nil, kept: Self.keys(n, except: HouseReel.cameraKeys))
    }

    /// Writes the whole camera as `{ "x", "y", "w" }` in whole house units, w at least 10. A camera with a `fit` is
    /// replaced (the window asks first), and so is any other camera.
    @discardableResult
    public mutating func setCamera(_ scene: Int, x: Double, y: Double, w: Double) -> Bool {
        guard hasScene(scene), x.isFinite, y.isFinite, w.isFinite, Self.unit(w) >= 10 else { return false }
        return setSceneKey(scene, "camera", .object([("x", .int(Self.unit(x))), ("y", .int(Self.unit(y))), ("w", .int(Self.unit(w)))]))
    }

    /// Sets x, y or w of a camera written as numbers (not one with a `fit`).
    @discardableResult
    public mutating func setCameraField(_ scene: Int, _ key: String, _ v: Double) -> Bool {
        guard Self.cameraNumberKeys.contains(key), v.isFinite, let c = camera(scene), c.isObject, c.fit == nil,
              source.node(at: Self.cameraPath(scene))?["fit"] == nil else { return false }
        let n = Self.unit(v)
        if key == "w" && n < 10 { return false }
        return setKey(Self.cameraPath(scene), key, .int(n), order: HouseReel.cameraKeys)
    }

    // MARK: shots (camera moves)

    /// One entry of a scene's `shots`, as written. A `pan` is a camera move; anything else (a `shot`, a cut, which
    /// house reels don't play) is kept as written and only removed.
    public struct Shot: Equatable {
        public let index: Int
        public let at: Double?
        public let seconds: Double?
        public let panX: Double?, panY: Double?, panW: Double?
        public let isPan: Bool
        public let isObject: Bool
        public let kept: [String]
    }

    public func shots(_ scene: Int) -> [Shot] {
        guard let es = source.node(at: Self.shotsPath(scene))?.elements else { return [] }
        return es.enumerated().map { k, e in
            let n = e.value, p = n["pan"]
            return Shot(index: k, at: n["at"]?.number, seconds: n["seconds"]?.number, panX: p?["x"]?.number, panY: p?["y"]?.number,
                        panW: p?["w"]?.number, isPan: n.members != nil && n["shot"] == nil && p?.members != nil, isObject: n.members != nil,
                        kept: Self.keys(n, except: HouseReel.shotKeys))
        }
    }

    func shotPath(_ scene: Int, _ i: Int) -> [ReelSource.Step] { Self.shotsPath(scene) + [.index(i)] }
    func isPan(_ scene: Int, _ i: Int) -> Bool { shots(scene).first { $0.index == i }?.isPan ?? false }

    /// Adds a camera move at the end of scene i's `shots`: `{ "at", "pan": { "x", "y", "w" }, "seconds" }`, from
    /// scene second `at` (0 to 3600) for `seconds` (0.1 to 3600), to the camera x, y, w (whole units, w at least 10).
    /// A pan starts from the scene's camera, so a scene with none takes `camera` (the camera as it is drawn) in the
    /// same edit; with neither, nothing is added. Returns its place.
    public mutating func addPan(_ scene: Int, at: Double, seconds: Double, to x: Double, y: Double, w: Double,
                                camera start: (x: Double, y: Double, w: Double)? = nil) -> Int? {
        guard hasScene(scene), x.isFinite, y.isFinite, w.isFinite, Self.unit(w) >= 10,
              let a = Self.time(at, 0...Self.maxTime), let s = Self.time(seconds, Self.timeStep...Self.maxTime) else { return nil }
        var d = self
        if camera(scene) == nil {
            guard let c = start, d.setCamera(scene, x: c.x, y: c.y, w: c.w) else { return nil }
        }
        let pan = ReelSource.Value.object([("x", .int(Self.unit(x))), ("y", .int(Self.unit(y))), ("w", .int(Self.unit(w)))])
        guard let k = d.appendListEntry(scene, "shots", .object([("at", Self.seconds(a)), ("pan", pan), ("seconds", Self.seconds(s))])) else { return nil }
        self = d
        return k
    }

    /// When the move starts, in scene time (0 to 3600).
    @discardableResult
    public mutating func setShotAt(_ scene: Int, _ i: Int, _ at: Double) -> Bool {
        guard isPan(scene, i), let a = Self.time(at, 0...Self.maxTime) else { return false }
        return setKey(shotPath(scene, i), "at", Self.seconds(a), order: HouseReel.shotKeys)
    }

    /// How long the move takes (0.1 to 3600).
    @discardableResult
    public mutating func setShotSeconds(_ scene: Int, _ i: Int, _ seconds: Double) -> Bool {
        guard isPan(scene, i), let s = Self.time(seconds, Self.timeStep...Self.maxTime) else { return false }
        return setKey(shotPath(scene, i), "seconds", Self.seconds(s), order: HouseReel.shotKeys)
    }

    /// Sets x, y or w of where a move ends (whole units, w at least 10).
    @discardableResult
    public mutating func setPanField(_ scene: Int, _ i: Int, _ key: String, _ v: Double) -> Bool {
        guard Self.cameraNumberKeys.contains(key), v.isFinite, isPan(scene, i) else { return false }
        let n = Self.unit(v)
        if key == "w" && n < 10 { return false }
        return setKey(shotPath(scene, i) + [.key("pan")], key, .int(n), order: HouseReel.panKeys)
    }

    @discardableResult
    public mutating func removeShot(_ scene: Int, _ i: Int) -> Bool { removeListEntry(scene, "shots", i) }
}
