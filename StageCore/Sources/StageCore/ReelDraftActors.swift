import Foundation

// The reel maker's actors (RM3, D-0063): a scene's `actors`, their `start`, and the actions the stage's "Go to" adds,
// read from the reel's own text, and the edits the stage and the cast inspector make to them. A house reel's actor is
// a drawing (`use`) with the fields HouseReel.actorKeys has; its start is the scene's `start` entry by the actor's
// name, `[x, y]` (the drawing's left edge and its ground line, as a piece's `x` and `y`) or `{ "on": piece, "x": … }`.
// FORMAT-2 §5's cast blocks and §4.3's `window` are not house-reel fields, so nothing here writes them. Only the
// values an edit names change: every other field, shown or not, keeps its text, and actions keep their order.

extension ReelDraft {
    /// Where an actor starts, as written.
    public enum Start: Equatable {
        /// No start: a driver, or someone whose first move is an alight, starts inside a vehicle.
        case none
        /// `[x, y]`.
        case point(x: Double, y: Double)
        /// `{ "on": piece, "x": … }`: standing on a piece, at its middle when there is no x.
        case on(String, x: Double?)
        /// Something else (the check reports it); kept as written.
        case other
    }

    /// One entry of a scene's `actors`, as written.
    public struct Actor: Equatable {
        /// Its name: the key in `actors`, which `start`, the actions and a driver name it by.
        public let name: String
        /// Whether the entry is a block of fields at all (one that isn't can only be removed).
        public let isObject: Bool
        public let use: String?
        public let variant: String?
        public let driver: String?
        public let scale: Double?, layer: Double?
        public let glow: Bool
        /// The drawing it holds (`holds.use`), when it holds one.
        public let holds: String?
        /// The head fields the inspector shows (`skin`, `top`, `colour` as text; `moustache`, `child` as true/false),
        /// when the actor has a `head` block.
        public let head: [String: String]
        public let start: Start
        /// The keys it has that the inspector doesn't show (`far`, a key the format doesn't have, and head or holds keys
        /// it doesn't show), in file order: kept as written.
        public let keptKeys: [String]
    }

    /// One entry of a scene's `actions`, as written.
    public struct Action: Equatable {
        /// Its place in the scene's `actions`.
        public let index: Int
        public let isObject: Bool
        public let actor: String?
        public let verb: String?
        /// `to` as `[x, y]`, or as one number (a drive's x), when it is written so.
        public let toPoint: (x: Double, y: Double)?
        public let toX: Double?
        /// `to`, `on`, `into` and `from` when they are text.
        public let toName: String?, on: String?, into: String?, from: String?

        public static func == (a: Action, b: Action) -> Bool {
            a.index == b.index && a.isObject == b.isObject && a.actor == b.actor && a.verb == b.verb
                && a.toPoint?.x == b.toPoint?.x && a.toPoint?.y == b.toPoint?.y && a.toX == b.toX
                && a.toName == b.toName && a.on == b.on && a.into == b.into && a.from == b.from
        }
    }

    /// The actor fields the inspector shows and edits (HouseReel.actorKeys less `far`, which changes nothing in 1.0).
    public static let shownActorKeys = ["use", "scale", "variant", "head", "glow", "layer", "holds", "driver"]
    /// The head fields the inspector shows (HouseHeadSpec's): skin, hair (`top`), moustache, child and hair colour.
    public static let shownHeadKeys = ["skin", "top", "moustache", "child", "colour"]
    /// The words the inspector offers for a head's `skin` and `top` (the house head's closed lists).
    public static var headSkins: [String] { HouseRecipeDraw.skins.keys.sorted() }
    public static var headTops: [String] { HouseHead.tops }

    static func actorsPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("actors")] }
    static func actorPath(_ scene: Int, _ name: String) -> [ReelSource.Step] { actorsPath(scene) + [.key(name)] }
    static func startPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("start")] }
    static func actionsPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("actions")] }
    static func actionPath(_ scene: Int, _ k: Int) -> [ReelSource.Step] { actionsPath(scene) + [.index(k)] }

    // MARK: reading

    /// Scene i's actors in file order (none when it has no `actors` block).
    public func actors(_ scene: Int) -> [Actor] {
        guard let ms = source.node(at: Self.actorsPath(scene))?.members else { return [] }
        var seen = Set<String>(), out: [Actor] = []
        // a name written twice is the last one, as JSON reads it
        for m in ms.reversed() where seen.insert(m.key).inserted { out.append(actor(scene, m.key, m.value)) }
        return out.reversed()
    }

    /// One actor of scene i, by name, or nil.
    public func actor(_ scene: Int, _ name: String) -> Actor? {
        guard let n = source.node(at: Self.actorPath(scene, name)) else { return nil }
        return actor(scene, name, n)
    }

    func actor(_ scene: Int, _ name: String, _ n: ReelSource.Node) -> Actor {
        var kept: [String] = []
        for m in n.members ?? [] where !Self.shownActorKeys.contains(m.key) && !kept.contains(m.key) { kept.append(m.key) }
        var head: [String: String] = [:]
        if let hm = n["head"]?.members {
            for m in hm {
                if Self.shownHeadKeys.contains(m.key) {
                    if let s = m.value.string { head[m.key] = s } else if let b = m.value.bool { head[m.key] = b ? "true" : "false" }
                    else if !kept.contains("head.\(m.key)") { kept.append("head.\(m.key)") }
                } else if !kept.contains("head.\(m.key)") { kept.append("head.\(m.key)") }
            }
        } else if n["head"] != nil { kept.append("head") }
        if let h = n["holds"], h.members == nil { kept.append("holds") }
        for m in n["holds"]?.members ?? [] where m.key != "use" && !kept.contains("holds.\(m.key)") { kept.append("holds.\(m.key)") }
        return Actor(name: name, isObject: n.members != nil, use: n["use"]?.string, variant: n["variant"]?.string,
                     driver: n["driver"]?.string, scale: n["scale"]?.number, layer: n["layer"]?.number,
                     glow: n["glow"]?.bool ?? false, holds: n["holds"]?["use"]?.string, head: head,
                     start: start(scene, name), keptKeys: kept)
    }

    /// Where actor `name` of scene i starts, as written.
    public func start(_ scene: Int, _ name: String) -> Start {
        guard let n = source.node(at: Self.startPath(scene) + [.key(name)]) else { return .none }
        if let es = n.elements {
            guard es.count == 2, let x = es[0].value.number, let y = es[1].value.number else { return .other }
            return .point(x: x, y: y)
        }
        if n.members != nil, let on = n["on"]?.string { return .on(on, x: n["x"]?.number) }
        return .other
    }

    /// Scene i's actions in file order (none when it has no list).
    public func actions(_ scene: Int) -> [Action] {
        guard let es = source.node(at: Self.actionsPath(scene))?.elements else { return [] }
        return es.enumerated().map { k, e in Self.action(e.value, index: k) }
    }

    /// The actions of actor `name` in scene i, in file order (each one's index is its place in the whole list).
    public func actions(_ scene: Int, of name: String) -> [Action] { actions(scene).filter { $0.actor == name } }

    static func action(_ n: ReelSource.Node, index: Int) -> Action {
        var pt: (x: Double, y: Double)? = nil
        if let es = n["to"]?.elements, es.count == 2, let x = es[0].value.number, let y = es[1].value.number { pt = (x, y) }
        return Action(index: index, isObject: n.members != nil, actor: n["actor"]?.string, verb: n["verb"]?.string,
                      toPoint: pt, toX: n["to"]?.number, toName: n["to"]?.string, on: n["on"]?.string,
                      into: n["into"]?.string, from: n["from"]?.string)
    }

    /// Every name a new actor may not take in scene i: its actors' names and its pieces' ids (a camera fit names
    /// either, and the check reports an actor named like a piece).
    func takenNames(_ scene: Int) -> Set<String> {
        Set((source.node(at: Self.actorsPath(scene))?.members ?? []).map(\.key))
            .union((source.node(at: Self.startPath(scene))?.members ?? []).map(\.key))     // a start left with no actor
            .union(pieces(scene).compactMap(\.id))
    }

    /// The name a new actor drawn from `use` gets: a stock person's first name (`robin` for
    /// `stock/cast/robin-the-grown-up`), else the drawing's own name (`old-car`), numbered after the first.
    static func actorName(for use: String) -> String {
        let last = use.split(separator: "/").last.map(String.init) ?? "actor"
        if let r = last.range(of: "-the-"), r.lowerBound > last.startIndex { return String(last[..<r.lowerBound]) }
        return last.isEmpty ? "actor" : last
    }

    // MARK: edits (each returns false or nil, changing nothing, when it can't be done)

    /// Adds an actor to scene i, drawn from `use`, starting at `[x, y]` (whole units): `{ "use": … }` at the end of
    /// `actors`, and its start at the end of `start`, each laid out like the entry before it; a scene with no block
    /// gets one. Returns the new actor's name.
    public mutating func addActor(_ scene: Int, use: String, x: Double, y: Double) -> String? {
        guard scenes.indices.contains(scene), source.node(at: Self.scenePath(scene))?.members != nil, isCataloguePath(use),
              x.isFinite, y.isFinite else { return nil }
        let ap = Self.actorsPath(scene), sp = Self.startPath(scene)
        guard source.node(at: ap).map({ $0.members != nil }) ?? true, source.node(at: sp).map({ $0.members != nil }) ?? true else { return nil }
        let name = Self.fresh(Self.actorName(for: use), taken: takenNames(scene))
        var d = self
        guard d.setMember(ap, name, .object([("use", .string(use))]), in: Self.scenePath(scene),
                          after: ["pieces", "camera", "time", "place", "title", "id"]),
              d.setMember(sp, name, .array([.int(Self.unit(x)), .int(Self.unit(y))]), in: Self.scenePath(scene),
                          after: ["actors", "pieces", "camera", "time", "place", "title", "id"]) else { return nil }
        self = d
        return name
    }

    /// Writes `key: value` at the end of the object at `path` (laid out like its last member), or makes the object as
    /// `container` in the scene when there isn't one.
    mutating func setMember(_ path: [ReelSource.Step], _ key: String, _ value: ReelSource.Value, in scenePath: [ReelSource.Step],
                            after: [String]) -> Bool {
        if let ms = source.node(at: path)?.members {
            let node = source.node(value, depth: path.count + 1, like: ms.last?.value)
            return source.set(key, node: node, in: path)
        }
        guard case .key(let container)? = path.last, source.node(at: path) == nil else { return false }
        return source.set(container, .object([(key, value)]), in: scenePath, after: after)
    }

    /// Moves actor `name` of scene i: a start of `[x, y]` takes the new x and y; one `on` a piece takes the new x and
    /// keeps standing on it (y is nil or ignored). Whole house units.
    @discardableResult
    public mutating func moveActor(_ scene: Int, _ name: String, x: Double, y: Double?) -> Bool {
        guard x.isFinite, y?.isFinite ?? true else { return false }
        switch start(scene, name) {
        case .point(let ox, let oy):
            let nx = Self.unit(x), ny = Self.unit(y ?? oy)
            guard Double(nx) != ox || Double(ny) != oy else { return false }
            return writeStart(scene, name, .array([.int(nx), .int(ny)]))
        case .on(_, let ox):
            let nx = Self.unit(x)
            guard ox.map({ $0 != Double(nx) }) ?? true else { return false }
            return source.set("x", .int(nx), in: Self.startPath(scene) + [.key(name)], after: ["on"])
        case .none, .other:
            return false
        }
    }

    /// Sets actor `name`'s start: `[x, y]`, `{ "on": piece, "x": … }` (x nil: the piece's middle), or none (the
    /// entry is removed: only a driver, or someone who alights first, has none).
    @discardableResult
    public mutating func setStart(_ scene: Int, _ name: String, _ s: Start) -> Bool {
        guard actor(scene, name) != nil, s != start(scene, name) else { return false }
        switch s {
        case .none:
            return source.remove(name, in: Self.startPath(scene))
        case .point(let x, let y):
            guard x.isFinite, y.isFinite else { return false }
            return writeStart(scene, name, .array([.int(Self.unit(x)), .int(Self.unit(y))]))
        case .on(let on, let x):
            guard !on.isEmpty, x?.isFinite ?? true else { return false }
            var pairs: [(String, ReelSource.Value)] = [("on", .string(on))]
            if let x { pairs.append(("x", .int(Self.unit(x)))) }
            return writeStart(scene, name, .object(pairs))
        case .other:
            return false
        }
    }

    mutating func writeStart(_ scene: Int, _ name: String, _ v: ReelSource.Value) -> Bool {
        let sp = Self.startPath(scene)
        let old = source.node(at: sp + [.key(name)])
        // a value replacing one of the same shape keeps that one's layout; a new one is laid out like the others
        let like = old ?? source.node(at: sp)?.members?.last?.value
        if source.node(at: sp) != nil {
            guard source.node(at: sp)?.members != nil else { return false }
            return source.set(name, node: source.node(v, depth: sp.count + 1, like: like), in: sp)
        }
        return setMember(sp, name, v, in: Self.scenePath(scene), after: ["actors", "pieces", "camera", "time", "place", "title", "id"])
    }

    /// What goes with actor `name` of scene i when it is removed: its own actions, and the vehicles it drives (they
    /// lose their `driver`). `mentions` counts the other actions and marks that name it, which stay (the check then
    /// lists them).
    public struct Removal: Equatable {
        public let actions: Int
        public let drives: [String]
        /// For a vehicle: the people who start inside it (its driver, with no start of their own), who are then left
        /// with nowhere to start.
        public let stranded: [String]
        public let mentions: Int
        public init(actions: Int, drives: [String], stranded: [String] = [], mentions: Int) {
            self.actions = actions; self.drives = drives; self.stranded = stranded; self.mentions = mentions
        }
        public var isEmpty: Bool { actions == 0 && drives.isEmpty && stranded.isEmpty }
    }

    public func removal(_ scene: Int, _ name: String) -> Removal {
        let all = actions(scene)
        let own = all.filter { $0.actor == name }.count
        let drives = actors(scene).filter { $0.driver == name && $0.name != name }.map(\.name)
        var mentions = all.filter { a in
            a.actor != name && (a.toName == name || a.into == name || a.from == name || a.on == name)
        }.count
        mentions += (source.node(at: Self.scenePath(scene) + [.key("marks")])?.elements ?? []).filter { $0.value["actor"]?.string == name }.count
        mentions += (source.node(at: Self.scenePath(scene) + [.key("camera"), .key("fit")])?.elements ?? []).filter { $0.value.string == name }.count
        var stranded: [String] = []
        if let d = actor(scene, name)?.driver, d != name, actor(scene, d)?.start == Start.none { stranded.append(d) }
        return Removal(actions: own, drives: drives, stranded: stranded, mentions: mentions)
    }

    /// Removes actor `name` of scene i: its entry, its start, its own actions, and the `driver` of each vehicle it
    /// drives. Other actions and marks that name it stay as written.
    @discardableResult
    public mutating func removeActor(_ scene: Int, _ name: String) -> Bool {
        guard source.node(at: Self.actorPath(scene, name)) != nil else { return false }
        for a in actions(scene).reversed() where a.actor == name { source.removeElement(at: a.index, in: Self.actionsPath(scene)) }
        for v in actors(scene) where v.driver == name && v.name != name { source.remove("driver", in: Self.actorPath(scene, v.name)) }
        source.remove(name, in: Self.startPath(scene))
        return source.remove(name, in: Self.actorsPath(scene))
    }

    /// Sets one shown field of actor `name` (not `head` or `holds`: setHead, setHolds); nil removes it, so the format's
    /// default applies (`glow` false is the default: setting false removes it). A value the actor already has changes
    /// nothing.
    @discardableResult
    public mutating func setActor(_ scene: Int, _ name: String, _ key: String, _ value: ReelSource.Value?) -> Bool {
        guard Self.shownActorKeys.contains(key), key != "head", key != "holds", let a = actor(scene, name), a.isObject else { return false }
        var v = value
        if case .bool(false)? = v, key == "glow" { v = nil }
        if case .string(let s)? = v, s.isEmpty, key != "use" { v = nil }
        if case .double(let d)? = v { guard d.isFinite else { return false } }
        let path = Self.actorPath(scene, name)
        guard let v else { return source.remove(key, in: path) }
        if key == "use", case .string(let s) = v, !isCataloguePath(s) { return false }
        if key == "driver", case .string(let s) = v, s == name { return false }
        if let old = source.node(at: path + [.key(key)]), old == source.node(v, depth: path.count + 1) { return false }
        return setActorRaw(scene, name, key, v)
    }

    /// Writes a key of an actor, a new key placed in the format's order among the keys it has.
    @discardableResult
    mutating func setActorRaw(_ scene: Int, _ name: String, _ key: String, _ v: ReelSource.Value) -> Bool {
        let order = HouseReel.actorKeys
        let at = order.firstIndex(of: key) ?? order.count
        return source.set(key, v, in: Self.actorPath(scene, name), after: Array(order.prefix(at)), before: Array(order.dropFirst(at + 1)))
    }

    /// Sets one field of actor `name`'s `head` (skin, top, moustache, child, colour); nil removes it, and the block
    /// goes when it is empty. A new block is added in the format's order. Only a person has a head; the check says so
    /// for anything else.
    @discardableResult
    public mutating func setHead(_ scene: Int, _ name: String, _ key: String, _ value: ReelSource.Value?) -> Bool {
        guard Self.shownHeadKeys.contains(key), let a = actor(scene, name), a.isObject else { return false }
        let path = Self.actorPath(scene, name), hp = path + [.key("head")]
        if case .string(let s)? = value, s.isEmpty { return setHead(scene, name, key, nil) }
        guard let value else {
            guard let ms = source.node(at: hp)?.members, ms.contains(where: { $0.key == key }) else { return false }
            if ms.allSatisfy({ $0.key == key }) { return source.remove("head", in: path) }
            return source.remove(key, in: hp)
        }
        if let h = source.node(at: hp) {
            guard h.members != nil else { return false }
            if let old = h[key], old == source.node(value, depth: hp.count + 1) { return false }
            let order = Self.shownHeadKeys, at = order.firstIndex(of: key)!
            return source.set(key, value, in: hp, after: Array(order.prefix(at)), before: Array(order.dropFirst(at + 1)))
        }
        return setActorRaw(scene, name, "head", .object([(key, value)]))
    }

    /// What actor `name` holds: a drawing (`holds.use`), or nil for nothing (the block goes). A holds block's other
    /// fields (`hand`, `glow`) stay when the drawing changes.
    @discardableResult
    public mutating func setHolds(_ scene: Int, _ name: String, _ use: String?) -> Bool {
        guard let a = actor(scene, name), a.isObject else { return false }
        let path = Self.actorPath(scene, name)
        guard let use, !use.isEmpty else { return source.remove("holds", in: path) }
        guard isCataloguePath(use), a.holds != use else { return false }
        if source.node(at: path + [.key("holds")])?.members != nil { return source.set("use", .string(use), in: path + [.key("holds")]) }
        return setActorRaw(scene, name, "holds", .object([("use", .string(use))]))
    }

    /// Renames actor `name` of scene i, and every place the scene names it: its start, the actors of its actions,
    /// a say's or a give's `to`, a board's `into`, an alight's `from`, a vehicle's `driver`, a mark's `actor`, a coast's `riders` and the
    /// camera's `fit`. False when the new name is empty or taken by another actor or a piece.
    @discardableResult
    public mutating func renameActor(_ scene: Int, _ name: String, to new: String) -> Bool {
        guard new != name, !new.isEmpty, actor(scene, name) != nil, !takenNames(scene).contains(new) else { return false }
        let q = source.quoted(new)
        func renameKey(_ path: [ReelSource.Step]) {
            source.update(path) { n in
                guard case .object(var ms, let inner) = n else { return false }
                for i in ms.indices where ms[i].key == name { ms[i].key = new; ms[i].keyText = q }
                n = .object(ms, inner: inner)
                return true
            }
        }
        renameKey(Self.actorsPath(scene))
        renameKey(Self.startPath(scene))
        let s = ReelSource.Value.string(new)
        for a in actions(scene) {
            let p = Self.actionPath(scene, a.index)
            if a.actor == name { source.set("actor", s, in: p) }
            if a.toName == name { source.set("to", s, in: p) }
            if a.into == name { source.set("into", s, in: p) }
            if a.from == name { source.set("from", s, in: p) }
        }
        for v in actors(scene) where v.driver == name { source.set("driver", s, in: Self.actorPath(scene, v.name)) }
        // a coast's riders (SL1, FORMAT-2 §16): the name in the list, where it stands
        for a in actions(scene) where HouseCoast.isCoast(a.verb ?? "") {
            let rp = Self.actionPath(scene, a.index) + [.key("riders")]
            for (k, e) in (source.node(at: rp)?.elements ?? []).enumerated() where e.value.string == name {
                source.update(rp + [.index(k)]) { n in n = .scalar(q); return true }
            }
        }
        let mp = Self.scenePath(scene) + [.key("marks")]
        for (k, e) in (source.node(at: mp)?.elements ?? []).enumerated() where e.value["actor"]?.string == name {
            source.set("actor", s, in: mp + [.index(k)])
        }
        let fp = Self.scenePath(scene) + [.key("camera"), .key("fit")]
        for (k, e) in (source.node(at: fp)?.elements ?? []).enumerated() where e.value.string == name {
            source.update(fp + [.index(k)]) { n in n = .scalar(q); return true }
        }
        return true
    }

    /// Whether actor `name` of scene i can be renamed to `new`: a name that isn't empty and isn't another actor's or
    /// a piece's.
    public func canRename(_ scene: Int, _ name: String, to new: String) -> Bool {
        new == name || (!new.isEmpty && actor(scene, name) != nil && !takenNames(scene).contains(new))
    }

    /// An id for a piece of scene i drawn from `use` that has none (a seat a "Go to" click names): the drawing's own
    /// name, numbered after the first, never an actor's name or another piece's id.
    public func freshPieceID(_ scene: Int, for use: String) -> String {
        Self.fresh(use.split(separator: "/").last.map(String.init) ?? "piece", taken: takenNames(scene))
    }

    // MARK: actions ("Go to")

    /// Adds an action to the end of scene i's `actions`, so it is that actor's last (a house scene runs each actor's
    /// actions in turn, on its own clock): `{ "actor": …, "verb": …, <fields> }`, laid out like the action before
    /// it; a scene with no list gets one. No timing field is written (RM4's timeline sets those). Returns its index.
    public mutating func addAction(_ scene: Int, actor: String, verb: String, _ fields: [(String, ReelSource.Value)] = []) -> Int? {
        guard scenes.indices.contains(scene), source.node(at: Self.scenePath(scene))?.members != nil, self.actor(scene, actor) != nil,
              !verb.isEmpty, fields.allSatisfy({ HouseReel.actionKeys.contains($0.0) && $0.0 != "actor" && $0.0 != "verb" }) else { return nil }
        let value = ReelSource.Value.object([("actor", .string(actor)), ("verb", .string(verb))] + fields)
        let path = Self.actionsPath(scene)
        if let es = source.node(at: path)?.elements {
            let node = source.node(value, depth: path.count + 1, like: es.last?.value)
            return source.insert(node, at: es.count, in: path) ? es.count : nil
        }
        guard source.node(at: path) == nil else { return nil }       // `actions` that isn't a list: the check reports it
        return source.set("actions", .array([value]), in: Self.scenePath(scene),
                          after: ["start", "actors", "pieces", "camera", "time", "place", "title", "id"]) ? 0 : nil
    }

    /// A place a "Go to" click gives an actor (RM3): a point on the ground (a walk, `to: [x, y]`, the point a start is
    /// written with), an x on the road (a vehicle's drive, `to: x`, along its lane), a seat piece (`sit`, `on` its id)
    /// or a vehicle actor (`board`, `into` its name).
    public enum GoToTarget: Equatable {
        case ground(x: Double, y: Double)
        case road(x: Double)
        case seat(Int)
        case vehicle(String)
        /// A piece whose drawing has a slope: a `coast`, `down` its id (RM5b).
        case slope(Int)

        /// The verb a new action to this target has.
        public var verb: String {
            switch self {
            case .ground: return "walk"; case .road: return "drive"; case .seat: return "sit"; case .vehicle: return "board"
            case .slope: return "coast"
            }
        }
        /// The kind of target, as `kind(of:)` gives it for a verb.
        public var kind: String {
            switch self {
            case .ground: return "ground"; case .road: return "lane"; case .seat: return "seat"; case .vehicle: return "vehicle"
            case .slope: return "slope"
            }
        }
    }

    /// The kind of target an action with this verb has: `seat` (sit), `vehicle` (board), `lane` (drive, park) or
    /// `ground` (a walk and the words that walk); nil for a verb that goes nowhere.
    public static func targetKind(ofVerb v: String) -> String? {
        switch v.lowercased().trimmingCharacters(in: .whitespaces) {
        case "sit": return "seat"
        case "board": return "vehicle"
        case "drive", "park": return "lane"
        case "coast": return "slope"
        case "walk", "run", "enter", "stroll", "go", "move": return "ground"
        default: return nil
        }
    }

    /// The field and value that say where a target is; a seat with no id gets one (the same edit).
    mutating func targetField(_ scene: Int, _ t: GoToTarget) -> (String, ReelSource.Value)? {
        switch t {
        case .ground(let x, let y):
            guard x.isFinite, y.isFinite else { return nil }
            return ("to", .array([.int(Self.unit(x)), .int(Self.unit(y))]))
        case .road(let x):
            guard x.isFinite else { return nil }
            return ("to", .int(Self.unit(x)))
        case .seat(let k):
            guard let p = piece(scene, k), p.isObject else { return nil }
            if let id = p.id { return ("on", .string(id)) }
            let id = freshPieceID(scene, for: p.use ?? "seat")
            guard setPiece(scene, k, "id", .string(id)) else { return nil }
            return ("on", .string(id))
        case .vehicle(let v):
            guard !v.isEmpty, actor(scene, v) != nil else { return nil }
            return ("into", .string(v))
        case .slope(let k):
            guard let p = piece(scene, k), p.isObject else { return nil }
            if let id = p.id, !id.isEmpty { return ("down", .string(id)) }
            let id = freshPieceID(scene, for: p.use ?? "slope")
            guard setPiece(scene, k, "id", .string(id)) else { return nil }
            return ("down", .string(id))
        }
    }

    /// A "Go to" click for actor `name`: one action to the target, added to the end of its actions (RM3). Returns
    /// the new action's index.
    public mutating func goTo(_ scene: Int, _ name: String, _ t: GoToTarget) -> Int? {
        if case .vehicle(let v) = t, v == name { return nil }
        var d = self
        guard let f = d.targetField(scene, t), let k = d.addAction(scene, actor: name, verb: t.verb, [f]) else { return nil }
        self = d
        return k
    }

    /// A "Go to" click that changes where action k goes: only to a target of the same kind as its verb's.
    @discardableResult
    public mutating func retarget(_ scene: Int, _ k: Int, _ t: GoToTarget) -> Bool {
        guard let a = actions(scene).first(where: { $0.index == k }), let v = a.verb, Self.targetKind(ofVerb: v) == t.kind else { return false }
        if case .vehicle(let n) = t, n == a.actor { return false }
        var d = self
        guard let (key, value) = d.targetField(scene, t), d.setAction(scene, k, key, value) else { return false }
        self = d
        return true
    }

    /// Removes action k of scene i. The list stays, empty if it was the last.
    @discardableResult
    public mutating func removeAction(_ scene: Int, _ k: Int) -> Bool {
        guard source.node(at: Self.actionPath(scene, k)) != nil else { return false }
        return source.removeElement(at: k, in: Self.actionsPath(scene))
    }

    /// Sets one field of action k of scene i (a click that changes where it goes); nil removes it. The actor and the
    /// verb aren't changed here.
    @discardableResult
    public mutating func setAction(_ scene: Int, _ k: Int, _ key: String, _ value: ReelSource.Value?) -> Bool {
        guard HouseReel.actionKeys.contains(key), key != "actor", key != "verb",
              let n = source.node(at: Self.actionPath(scene, k)), n.members != nil else { return false }
        let path = Self.actionPath(scene, k)
        guard let value else { return source.remove(key, in: path) }
        if let old = n[key], old == source.node(value, depth: path.count + 1) { return false }
        let order = HouseReel.actionKeys, at = order.firstIndex(of: key)!
        // a value replacing one of the same shape keeps that one's layout
        return source.set(key, node: source.node(value, depth: path.count + 1, like: n[key]), in: path,
                          after: Array(order.prefix(at)), before: Array(order.dropFirst(at + 1)))
    }

    // MARK: the check

    /// The scene, actor and action a check line is about: "scene <id> actor <name>…", and "… action <n>" (the n-th
    /// of that actor's own actions, as the check counts them) or "scene <id> action <n>" (the n-th of the scene's).
    /// Nil when it names no actor.
    public func actor(forProblem raw: String) -> (scene: Int, actor: String, action: Int?)? {
        guard let s = scene(forProblem: raw) else { return nil }
        var line = Substring(raw)
        for p in ["note: ", "fallback: "] where line.hasPrefix(p) { line = line.dropFirst(p.count) }
        let all = actions(s)
        func number(_ r: Substring) -> Int? {
            let d = r.prefix { $0.isNumber }
            let after = r.dropFirst(d.count)
            guard let n = Int(d), after.isEmpty || after.first == ":" || after.first == " " || after.first == "," else { return nil }
            return n
        }
        let sceneAction = "scene \(scenes[s].id) action "
        if line.hasPrefix(sceneAction), let n = number(line.dropFirst(sceneAction.count)), all.indices.contains(n - 1),
           let who = all[n - 1].actor, actor(s, who) != nil {
            return (s, who, n - 1)
        }
        let head = "scene \(scenes[s].id) actor "
        guard line.hasPrefix(head) else { return nil }
        let rest = line.dropFirst(head.count)
        let names = actors(s).map(\.name).filter { n in
            rest.hasPrefix(n) && { let r = rest.dropFirst(n.count); return r.isEmpty || r.first == ":" || r.first == " " || r.first == "," }()
        }
        guard let name = names.max(by: { $0.count < $1.count }) else { return nil }
        let tail = rest.dropFirst(name.count)
        if tail.hasPrefix(" action "), let n = number(tail.dropFirst(" action ".count)) {
            let own = all.filter { $0.actor == name }
            if own.indices.contains(n - 1) { return (s, name, own[n - 1].index) }
        }
        return (s, name, nil)
    }
}
