import Foundation

// The reel maker's reel (RM1, D-0061): a house reel's text (ReelSource) and the scene-level edits the first chunk
// makes: the reel's title; adding, duplicating, removing and reordering scenes; a scene's place, time and title.
// Each edit changes only the values it names, so every other field, known or not, keeps its text and place. Only
// house reels (staging/2 with framed places) are drafts; an older staging/1 reel is refused with a plain line, and it
// still plays in the player. Nothing here draws: the window draws a draft's text through HouseReel, as the player does.

public struct ReelDraft: Equatable {
    public internal(set) var source: ReelSource

    /// Why a file can't be edited in the reel maker, in a line for the person.
    public struct NotEditable: Error, Equatable {
        public let message: String
    }

    public init(data: Data) throws {
        guard data.count <= HouseReel.maxBytes else { throw NotEditable(message: "The file is too big to be a reel.") }
        let top = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        guard let top else { throw NotEditable(message: "The file isn't a reel: it isn't a JSON object.") }
        guard HouseReel.isHouseReel(top) else {
            let format = top["format"] as? String ?? ""
            if format.hasPrefix("staging/1") || format.isEmpty {
                throw NotEditable(message: "This reel is in the older staging/1 format. The reel maker edits only house reels (staging/2); open it with File ▸ Open… to play it.")
            }
            throw NotEditable(message: "This isn't a house reel: the reel maker edits staging/2 reels whose places have a frame.")
        }
        guard top["scenes"] is [Any], top["places"] is [String: Any] else {
            throw NotEditable(message: "The reel's scenes or places aren't written as the format has them, so the reel maker can't edit it.")
        }
        do { source = try ReelSource(data: data) } catch let e as ReelSource.ParseError {
            throw NotEditable(message: "The reel's text can't be read: \(e.message).")
        }
    }

    init(source: ReelSource) { self.source = source }

    /// The house-stock piece a new reel's scene stands up: a scene with nothing in it isn't drawn (HouseReel leaves
    /// it out), so a new reel has one lamp post at the kerb. It comes from the Mac's catalogues (no `catalogue` key).
    public static let newReelPiece: ReelSource.Value = .object([("use", .string("stock/settings/lamp-post")), ("x", .int(900)), ("y", .int(1600))])

    /// A new reel (RM1): one scene in a street by day, with no actors, and the reel's format and title.
    public static func newReel(title: String = "Untitled Reel") -> ReelDraft {
        ReelDraft(source: .make(.object([
            ("format", .string(HouseReel.format)),
            ("title", .string(title)),
            ("places", .object([("street", .object([("frame", .string("street")), ("time", .string("day"))]))])),
            ("scenes", .array([.object([("id", .string("scene-1")), ("place", .string("street")),
                                        ("pieces", .array([newReelPiece]))])])),
        ])))
    }

    public var data: Data { source.data }

    // MARK: reading

    public var title: String { source.root["title"]?.string ?? "" }

    public struct Place: Equatable {
        public let name: String
        public let frame: String
        public let time: String
    }

    /// The reel's places in file order, with the frame and time each one gives (the defaults when it names none).
    public var places: [Place] {
        (source.root["places"]?.members ?? []).compactMap { m in
            guard m.value.members != nil else { return nil }
            return Place(name: m.key, frame: m.value["frame"]?.string ?? "open", time: m.value["time"]?.string ?? "day")
        }
    }

    public struct Scene: Equatable {
        public let id: String
        public let title: String
        public let place: String
        /// The scene's own `time`, if it gives one.
        public let ownTime: String?
        /// The place's frame and time (nil when the place isn't one of the reel's).
        public let frame: String?
        public let placeTime: String?
        /// The time the scene is drawn at.
        public var time: String? { ownTime ?? placeTime }
    }

    /// Every entry of the reel's `scenes`, in order, as written (an entry that isn't a scene has an empty id).
    public var scenes: [Scene] {
        let pl = places
        return (source.root["scenes"]?.elements ?? []).map { e in
            let place = e.value["place"]?.string ?? ""
            let p = pl.first { $0.name == place }
            return Scene(id: e.value["id"]?.string ?? "", title: e.value["title"]?.string ?? "", place: place,
                         ownTime: e.value["time"]?.string, frame: p?.frame, placeTime: p?.time)
        }
    }

    /// The scene a problem from the check is about: one naming the scene by its id, or the first scene at a place it
    /// names. Nil when it names neither.
    public func scene(forProblem raw: String) -> Int? {
        var line = Substring(raw)
        for p in ["note: ", "fallback: "] where line.hasPrefix(p) { line = line.dropFirst(p.count) }
        let list = scenes
        func named(_ prefix: String, _ names: [String]) -> String? {
            names.filter { !$0.isEmpty && line.hasPrefix(prefix + $0) }
                .filter { n in
                    let rest = line.dropFirst(prefix.count + n.count)
                    return rest.isEmpty || rest.first == ":" || rest.first == " " || rest.first == ","
                }
                .max { $0.count < $1.count }
        }
        if let id = named("scene ", list.map(\.id)) { return list.firstIndex { $0.id == id } }
        if let p = named("place ", places.map(\.name)) { return list.firstIndex { $0.place == p } }
        return nil
    }

    // MARK: editing (each returns false, changing nothing, when it can't be done)

    static let scenesPath: [ReelSource.Step] = [.key("scenes")]
    static func scenePath(_ i: Int) -> [ReelSource.Step] { [.key("scenes"), .index(i)] }

    /// The reel's title. An empty title removes the key.
    @discardableResult
    public mutating func setTitle(_ t: String) -> Bool {
        guard t != title || (t.isEmpty && source.root["title"] != nil) else { return false }
        if t.isEmpty { return source.remove("title", in: []) }
        return source.set("title", .string(t), in: [], after: ["format"])
    }

    /// A scene's title (its name in the list and on its card's line). An empty title removes the key.
    @discardableResult
    public mutating func setSceneTitle(_ i: Int, _ t: String) -> Bool {
        guard scenes.indices.contains(i), source.node(at: Self.scenePath(i))?.members != nil, t != scenes[i].title
                || (t.isEmpty && source.node(at: Self.scenePath(i) + [.key("title")]) != nil) else { return false }
        if t.isEmpty { return source.remove("title", in: Self.scenePath(i)) }
        return source.set("title", .string(t), in: Self.scenePath(i), after: ["id"])
    }

    /// A scene's place: one of the reel's places.
    @discardableResult
    public mutating func setPlace(_ i: Int, _ name: String) -> Bool {
        guard scenes.indices.contains(i), source.node(at: Self.scenePath(i))?.members != nil,
              places.contains(where: { $0.name == name }), scenes[i].place != name else { return false }
        return source.set("place", .string(name), in: Self.scenePath(i), after: ["title", "id"])
    }

    /// A scene's own time, from the format's list; nil goes back to the place's time (the key is removed).
    @discardableResult
    public mutating func setTime(_ i: Int, _ time: String?) -> Bool {
        guard scenes.indices.contains(i), source.node(at: Self.scenePath(i))?.members != nil, scenes[i].ownTime != time else { return false }
        guard let time else { return source.remove("time", in: Self.scenePath(i)) }
        guard HouseReel.times.contains(time) else { return false }
        return source.set("time", .string(time), in: Self.scenePath(i), after: ["place", "title", "id"])
    }

    /// Adds a place with a frame from the format's list, by day, and returns its name ("street", then "street-2"…).
    public mutating func addPlace(frame: String) -> String? {
        guard HouseReel.frames.contains(frame), source.root["places"]?.members != nil else { return nil }
        let name = Self.fresh(frame, taken: Set(places.map(\.name)).union(source.root["places"]?.members?.map(\.key) ?? []))
        guard source.set(name, .object([("frame", .string(frame)), ("time", .string("day"))]), in: [.key("places")]) else { return nil }
        return name
    }

    /// Adds a scene after scene `after` (or at the end) and returns its index. It is a new scene on the same set: that
    /// scene's place, and its camera and pieces copied as written, with no actors, actions, cards or captions (a scene
    /// with nothing in it isn't drawn). With no scene to follow, it is at the first place, with nothing in it.
    public mutating func addScene(after: Int? = nil) -> Int? {
        let list = scenes
        let at = after.map { min(max(0, $0 + 1), list.count) } ?? list.count
        let near = after.flatMap { list.indices.contains($0) ? $0 : nil }
        let nearPlace = near.flatMap { i in places.contains { $0.name == list[i].place } ? list[i].place : nil }
        guard let place = nearPlace ?? places.first?.name else { return nil }
        let id = Self.fresh("scene-\(list.count + 1)", taken: Set(list.map(\.id)), numbered: false)
        var node = source.node(.object([("id", .string(id)), ("place", .string(place))]), depth: 2)
        if let i = near, nearPlace != nil, case .object(var ms, _) = node, let from = source.node(at: Self.scenePath(i)) {
            for key in ["camera", "pieces"] {
                guard let v = from[key], var m = ms.last else { continue }
                // the copied value keeps its own text, which sits at the same depth in the new scene
                m.key = key; m.keyText = source.quoted(key); m.value = v
                let tail = ms[ms.count - 1].tail
                ms[ms.count - 1].tail = ""
                m.tail = tail
                ms.append(m)
            }
            node = .object(ms, inner: "")
        }
        return source.insert(node, at: at, in: Self.scenesPath) ? at : nil
    }

    /// Copies scene i, whole, to just after it, with a new id, and returns the copy's index.
    public mutating func duplicateScene(_ i: Int) -> Int? {
        guard let es = source.root["scenes"]?.elements, es.indices.contains(i), es[i].value.members != nil else { return nil }
        let base = scenes[i].id.isEmpty ? "scene" : scenes[i].id
        let id = Self.fresh(base + "-copy", taken: Set(scenes.map(\.id)))
        guard source.insert(es[i].value, at: i + 1, in: Self.scenesPath) else { return nil }
        source.set("id", .string(id), in: Self.scenePath(i + 1))
        return i + 1
    }

    /// Removes scene i. The last scene stays: a reel needs one.
    @discardableResult
    public mutating func removeScene(_ i: Int) -> Bool {
        guard scenes.count > 1, scenes.indices.contains(i) else { return false }
        return source.removeElement(at: i, in: Self.scenesPath)
    }

    /// Moves scene `from` to position `to`.
    @discardableResult
    public mutating func moveScene(from: Int, to: Int) -> Bool {
        guard from != to else { return false }
        return source.moveElement(from: from, to: to, in: Self.scenesPath)
    }

    /// `base`, or `base-2`, `base-3`… (with `numbered: false`, a base ending in a number counts up from it).
    static func fresh(_ base: String, taken: Set<String>, numbered: Bool = true) -> String {
        if !taken.contains(base) { return base }
        if !numbered, let dash = base.lastIndex(of: "-"), let n = Int(base[base.index(after: dash)...]) {
            let stem = base[..<dash]
            var k = n + 1
            while taken.contains("\(stem)-\(k)") { k += 1 }
            return "\(stem)-\(k)"
        }
        var k = 2
        while taken.contains("\(base)-\(k)") { k += 1 }
        return "\(base)-\(k)"
    }
}

// MARK: where a reel may be saved

extension ReelDraft {
    /// Whether the reel maker saves this file only as a copy (D-0061): it sits inside a reel pack (`.stagedreel`) or
    /// inside the app (`appBundle`), whose files are never written. Symlinks are followed, so a link into a pack
    /// counts as the pack.
    public static func savesAsCopy(_ url: URL, appBundle: URL?) -> Bool {
        let real = url.standardizedFileURL.resolvingSymlinksInPath()
        if url.pathComponents.contains(where: { $0.lowercased().hasSuffix(".stagedreel") })
            || real.pathComponents.contains(where: { $0.lowercased().hasSuffix(".stagedreel") }) { return true }
        guard let app = appBundle?.standardizedFileURL.resolvingSymlinksInPath().path else { return false }
        return real.path.hasPrefix(app + "/")
    }
}

// MARK: the Mac's catalogues

extension HouseReel {
    /// The catalogues a reel with no `catalogue` key draws from on this Mac (RM1, BACKLOG ht1-catalogues-unset): the
    /// house stock the app ships with (`<resources>/catalogue`), then the stock of every installed and bundled pack
    /// (`<store>/Catalogue`). The store's folder is listed even before it exists: the pack store makes it when the
    /// shelf first loads, and a folder that isn't there finds no drawing. The host sets `catalogues` to this once, at
    /// launch.
    public static func macCatalogues(resources: URL?, store: URL?) -> [URL] {
        [resources?.appendingPathComponent("catalogue", isDirectory: true),
         store?.appendingPathComponent("Catalogue", isDirectory: true)].compactMap { $0 }
    }
}
