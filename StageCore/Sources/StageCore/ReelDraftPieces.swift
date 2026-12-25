import Foundation

// The reel maker's pieces (RM2, D-0062): a scene's `pieces`, read from the reel's own text, and the edits the stage and
// the inspector make to them: add (a drop from the library), move, nudge, remove, and one field at a time. Only fields
// the format has are written (HouseReel.pieceKeys), and only the values an edit names change: every other field of the
// piece, shown in the inspector or not, keeps its text. A position is written as house units: whole numbers.

extension ReelDraft {
    /// One entry of a scene's `pieces`, as written.
    public struct Piece: Equatable {
        /// Its place in the scene's `pieces`.
        public let index: Int
        /// Whether the entry is a block of fields at all (one that isn't can only be removed).
        public let isObject: Bool
        public let use: String?
        public let id: String?
        public let x: Double?, y: Double?
        public let scale: Double?, layer: Double?, lean: Double?, sink: Double?
        public let flip: Bool, glow: Bool, solid: Bool
        public let variant: String?
        public let on: String?
        /// The keys it has that the inspector doesn't show (`skip`, `head`, `far`, or a key the format doesn't have),
        /// in file order: kept as written.
        public let keptKeys: [String]
        /// Its sign's words board by board (FORMAT-2 §17.2): a string is the first board's; a list's strings in order.
        /// Empty when it has no `sign`, or one that isn't words (that one is replaced by an edit).
        public var sign: [String] = []
    }

    /// The piece fields the inspector shows and edits (HouseReel.pieceKeys, less `skip`, `head` and `far`, which are
    /// kept as written: `skip` is a list of build steps, `head` a person's head, and `far` changes nothing in 1.0).
    public static let shownPieceKeys = ["id", "use", "x", "y", "scale", "flip", "variant", "glow", "layer", "on", "sink", "solid", "lean", "sign"]

    static func piecesPath(_ scene: Int) -> [ReelSource.Step] { scenePath(scene) + [.key("pieces")] }
    static func piecePath(_ scene: Int, _ k: Int) -> [ReelSource.Step] { piecesPath(scene) + [.index(k)] }

    /// Scene i's pieces in file order (none when it has no list).
    public func pieces(_ scene: Int) -> [Piece] {
        guard let es = source.node(at: Self.piecesPath(scene))?.elements else { return [] }
        return es.enumerated().map { k, e in Self.piece(e.value, index: k) }
    }

    /// One piece of scene i, or nil.
    public func piece(_ scene: Int, _ k: Int) -> Piece? {
        guard let n = source.node(at: Self.piecePath(scene, k)) else { return nil }
        return Self.piece(n, index: k)
    }

    static func piece(_ n: ReelSource.Node, index: Int) -> Piece {
        func d(_ k: String) -> Double? { n[k]?.number }
        func b(_ k: String) -> Bool { n[k]?.bool ?? false }
        var kept: [String] = []
        for m in n.members ?? [] where !shownPieceKeys.contains(m.key) && !kept.contains(m.key) { kept.append(m.key) }
        return Piece(index: index, isObject: n.members != nil, use: n["use"]?.string, id: n["id"]?.string,
                     x: d("x"), y: d("y"), scale: d("scale"), layer: d("layer"), lean: d("lean"), sink: d("sink"),
                     flip: b("flip"), glow: b("glow"), solid: b("solid"), variant: n["variant"]?.string, on: n["on"]?.string,
                     keptKeys: kept, sign: signWords(n["sign"]))
    }

    static func signWords(_ n: ReelSource.Node?) -> [String] {
        guard let n else { return [] }
        if let s = n.string { return [s] }
        guard let es = n.elements else { return [] }
        let words = es.compactMap { $0.value.string }
        return words.count == es.count ? words : []
    }

    // MARK: edits (each returns false, changing nothing, when it can't be done)

    /// Gives piece k of scene i its sign's words, board by board (SG1, FORMAT-2 §17.2). Blank boards at the end are
    /// dropped; one board's words are written as a string, more as a list (`""` for a blank board between); no words
    /// remove the key. The words are written as typed: the check reports any it can't letter.
    @discardableResult
    public mutating func setSign(_ scene: Int, _ k: Int, _ words: [String]) -> Bool {
        guard let p = piece(scene, k), p.isObject else { return false }
        var w = words
        while let last = w.last, last.isEmpty { w.removeLast() }
        let path = Self.piecePath(scene, k)
        if w.isEmpty { return source.node(at: path + [.key("sign")]) != nil && source.remove("sign", in: path) }
        let v: ReelSource.Value = w.count == 1 ? .string(w[0]) : .array(w.map { .string($0) })
        if let old = source.node(at: path + [.key("sign")]), old == source.node(v, depth: path.count + 1) { return false }
        return setRaw(scene, k, "sign", v)
    }

    /// Adds a piece to the end of scene i's `pieces` (drawn over the others at the same depth) and returns its index.
    /// It is written as `{ "use": …, "x": …, "y": … }`, laid out like the piece before it; a scene with no list gets one.
    public mutating func addPiece(_ scene: Int, use: String, x: Double, y: Double) -> Int? {
        guard scenes.indices.contains(scene), source.node(at: Self.scenePath(scene))?.members != nil, isCataloguePath(use),
              x.isFinite, y.isFinite else { return nil }
        let value = ReelSource.Value.object([("use", .string(use)), ("x", .int(Self.unit(x))), ("y", .int(Self.unit(y)))])
        let path = Self.piecesPath(scene)
        if let es = source.node(at: path)?.elements {
            let node = source.node(value, depth: path.count + 1, like: es.last?.value)
            return source.insert(node, at: es.count, in: path) ? es.count : nil
        }
        guard source.node(at: path) == nil else { return nil }       // `pieces` that isn't a list: the check reports it
        return source.set("pieces", .array([value]), in: Self.scenePath(scene), after: ["camera", "time", "place", "title", "id"]) ? 0 : nil
    }

    /// Moves piece k of scene i: its `x`, and its `y` unless `y` is nil (a piece standing `on` another keeps no y of
    /// its own). Whole house units.
    @discardableResult
    public mutating func movePiece(_ scene: Int, _ k: Int, x: Double, y: Double?) -> Bool {
        guard let p = piece(scene, k), p.isObject, x.isFinite, y?.isFinite ?? true else { return false }
        let nx = Self.unit(x), ny = y.map(Self.unit)
        let changeX = p.x.map { $0 != Double(nx) } ?? true
        let changeY = ny.map { n in p.y.map { $0 != Double(n) } ?? true } ?? false
        guard changeX || changeY else { return false }
        if changeX { setRaw(scene, k, "x", .int(nx)) }
        if let ny, changeY { setRaw(scene, k, "y", .int(ny)) }
        return true
    }

    /// Removes piece k of scene i. The list stays, empty if it was the last.
    @discardableResult
    public mutating func removePiece(_ scene: Int, _ k: Int) -> Bool {
        guard piece(scene, k) != nil else { return false }
        return source.removeElement(at: k, in: Self.piecesPath(scene))
    }

    /// Sets one shown field of piece k of scene i; nil removes it, so the format's default applies (for `flip`, `glow`
    /// and `solid` false is the default: setting false removes the key). A field the format doesn't give a piece, or a
    /// value the piece already has, changes nothing.
    @discardableResult
    public mutating func setPiece(_ scene: Int, _ k: Int, _ key: String, _ value: ReelSource.Value?) -> Bool {
        guard Self.shownPieceKeys.contains(key), let p = piece(scene, k), p.isObject else { return false }
        var v = value
        if case .bool(false)? = v, ["flip", "glow", "solid"].contains(key) { v = nil }
        if case .string(let s)? = v, s.isEmpty, key != "use" { v = nil }
        if case .double(let d)? = v { guard d.isFinite else { return false } }
        let path = Self.piecePath(scene, k)
        guard let v else { return source.remove(key, in: path) }
        if key == "use", case .string(let s) = v, !isCataloguePath(s) { return false }
        if let old = source.node(at: path + [.key(key)]), old == source.node(v, depth: path.count + 1) { return false }
        return setRaw(scene, k, key, v)
    }

    /// Gives piece k of scene i the id `new`, and every place in the scene that names the old id the new one, as one
    /// edit (RM5b, RM7, FORMAT-2 §3, §14.1, §16): a coast's `down`, a sit's or a climb's `on`, a take's `what`, a start's
    /// `on`, another piece's `on` and a camera `fit` entry. Only a value that is exactly the old id, in a key that names a
    /// piece, changes: an actor's name, an action's `actor`, a give's `to`, a sit `on` "ground" (always the ground) and
    /// the same text in any other key are left as written, and so is a sit's `on` when the new id is `ground` (it would
    /// then be the ground). An empty id removes the id (as setPiece does) and leaves every
    /// reference as written.
    @discardableResult
    public mutating func renamePiece(_ scene: Int, _ k: Int, to new: String) -> Bool {
        guard let p = piece(scene, k), p.isObject else { return false }
        var d = self
        guard d.setPiece(scene, k, "id", .string(new)) else { return false }
        if let old = p.id, !old.isEmpty, !new.isEmpty, old != new {
            let s = ReelSource.Value.string(new)
            func follow(_ key: String, in path: [ReelSource.Step]) {
                if d.source.node(at: path + [.key(key)])?.string == old { d.source.set(key, s, in: path) }
            }
            for a in d.actions(scene) where a.isObject {
                let path = Self.actionPath(scene, a.index), verb = a.verb ?? ""
                if HouseCoast.isCoast(verb) { follow("down", in: path); continue }
                if HouseReel.isClimb(verb) { follow("on", in: path); continue }
                switch Self.resolved(verb) {
                case "sit" where old != "ground" && new != "ground": follow("on", in: path)
                case "take": follow("what", in: path)
                default: break
                }
            }
            for m in d.source.node(at: Self.startPath(scene))?.members ?? [] where m.value.members != nil {
                follow("on", in: Self.startPath(scene) + [.key(m.key)])
            }
            for q in d.pieces(scene) where q.index != k && q.isObject { follow("on", in: Self.piecePath(scene, q.index)) }
            let fp = Self.scenePath(scene) + [.key("camera"), .key("fit")]
            let q = d.source.quoted(new)
            for (j, e) in (d.source.node(at: fp)?.elements ?? []).enumerated() where e.value.string == old {
                d.source.update(fp + [.index(j)]) { n in n = .scalar(q); return true }
            }
        }
        self = d
        return true
    }

    /// Writes a key of a piece, a new key placed in the format's order among the keys it has.
    @discardableResult
    mutating func setRaw(_ scene: Int, _ k: Int, _ key: String, _ v: ReelSource.Value) -> Bool {
        let order = HouseReel.pieceKeys
        let at = order.firstIndex(of: key) ?? order.count
        return source.set(key, v, in: Self.piecePath(scene, k), after: Array(order.prefix(at)), before: Array(order.dropFirst(at + 1)))
    }

    /// A position in whole house units (half away from zero), within the numbers a scene may hold (±100000); a value
    /// that isn't a number is 0. Never traps, whatever is typed.
    public static func unit(_ v: Double) -> Int {
        guard v.isFinite else { return 0 }
        return Int(max(-100_000, min(100_000, v)).rounded())
    }

    // MARK: the check

    /// The scene and piece a check line is about: "scene <id> piece <id or number>…". Nil when it names no piece.
    public func piece(forProblem raw: String) -> (scene: Int, piece: Int)? {
        guard let s = scene(forProblem: raw) else { return nil }
        var line = Substring(raw)
        for p in ["note: ", "fallback: "] where line.hasPrefix(p) { line = line.dropFirst(p.count) }
        let head = "scene \(scenes[s].id) piece "
        guard line.hasPrefix(head) else { return nil }
        let rest = line.dropFirst(head.count)
        func ends(_ n: Int) -> Bool { let r = rest.dropFirst(n); return r.isEmpty || r.first == ":" || r.first == " " || r.first == "," }
        let list = pieces(s)
        // a piece is named by its id when it has one, else by its number from 1 (as the check names it)
        if let p = list.filter({ ($0.id.map { rest.hasPrefix($0) && ends($0.count) }) ?? false }).max(by: { ($0.id?.count ?? 0) < ($1.id?.count ?? 0) }) {
            return (s, p.index)
        }
        let digits = rest.prefix { $0.isNumber }
        if let n = Int(digits), ends(digits.count), list.indices.contains(n - 1), list[n - 1].id == nil { return (s, n - 1) }
        return nil
    }
}

extension ReelSource.Node {
    /// A number's value; nil for any other value.
    public var number: Double? {
        guard case .scalar(let s) = self, let c = s.first, c == "-" || c.isNumber else { return nil }
        return Double(s)
    }
    /// `true` or `false`; nil for any other value.
    public var bool: Bool? {
        guard case .scalar(let s) = self else { return nil }
        return s == "true" ? true : s == "false" ? false : nil
    }
}
