import Foundation

// The reel maker's timeline (RM4, D-0065): a row of bars per actor across a scene's time, and the edits a drag, the
// add menu and Delete make to the actions' timing.
//
// A house scene's clock is "in turn, per actor": each actor runs through its own actions one after another from 0, an
// action lasting its `seconds`, else 3 s (HouseReel.defaultSeconds), else, for `say` and `think`, the reading time. An
// action the reel leaves out takes no time. House reels have no `order`, `with`, `after` or `id` on actions
// (HouseReel.actionKeys), and the owner chose to keep it so: "i feel like not allowing wait times keeps things moving"
// (2026-12-23). So a gap before an action is a wait: a `stand` (a vehicle's `stop`) with its seconds.
//
// The bars' times are never worked out here: they are read from the segments the frame is drawn from (each one carries
// its action's number), so they are the player's own times. Only an offstage voice, which has no segments, is timed
// here, by the same rule and the same reading time the loader uses (tested against the balloons it shows).

/// One action on the timeline.
public struct TimelineBar: Equatable {
    /// Its place in the scene's `actions`.
    public let index: Int
    /// Its number in its actor's own list, from 1 (as the check counts them).
    public let n: Int
    /// The verb as written.
    public let verb: String
    /// When it starts and ends, on the play head's clock (the scene's card and the reel's opening come first).
    public let t0: Double, t1: Double
    /// False when the reel leaves it out: it takes no time and is drawn as a mark at its turn.
    public let kept: Bool
    /// Whether its `seconds` is written; else its length is the default (3 s, or the reading time).
    public let written: Bool
    /// A wait: a `stand` (or `wait`, `pause`, `stay`; a vehicle's `stop`) that only holds, with no keys but `actor`,
    /// `verb`, `seconds`, `pose` and `facing`.
    public let isWait: Bool
    /// A wait with nothing but `actor`, `verb` and `seconds`: taken out when it comes to 0.
    public let isPlainWait: Bool
    /// What it does, in a few words ("walk to 364, 1470", "sit on sofa", "wait").
    public let label: String
    /// The words a `say` or `think` shows.
    public let text: String?
    public var length: Double { t1 - t0 }
}

/// One actor's row (or an offstage voice's, after the actors).
public struct TimelineRow: Equatable {
    public enum Kind: String { case person, animal, vehicle, flier, voice, notDrawn }
    public let name: String
    public let kind: Kind
    public let bars: [TimelineBar]
}

/// A scene's timeline: its rows, the time before its own clock starts, and its length on the play head's clock.
public struct SceneTimeline: Equatable {
    public let lead: Double
    public let length: Double
    public let rows: [TimelineRow]
    public static let empty = SceneTimeline(lead: 0, length: 1, rows: [])
    public func row(_ name: String) -> TimelineRow? { rows.first { $0.name == name } }
    /// The bar for action k of the scene's `actions`, and its row.
    public func bar(index k: Int) -> (row: TimelineRow, bar: Int)? {
        for r in rows { if let b = r.bars.firstIndex(where: { $0.index == k }) { return (r, b) } }
        return nil
    }
}

extension HouseReel {
    /// When each kept action of drawn scene i starts and ends, on the scene's own clock, by actor name and the action's
    /// number in that actor's list: the first and last moment of the segments drawn for it.
    func actionTimes(scene i: Int) -> [String: [Int: (t0: Double, t1: Double)]] {
        guard plans.indices.contains(i) else { return [:] }
        var out: [String: [Int: (t0: Double, t1: Double)]] = [:]
        for a in plans[i].actors {
            var m: [Int: (t0: Double, t1: Double)] = [:]
            for s in a.segs where s.n > 0 {
                if let e = m[s.n] { m[s.n] = (min(e.t0, s.t0), max(e.t1, s.t1)) } else { m[s.n] = (s.t0, s.t1) }
            }
            out[a.name] = m
        }
        return out
    }

    /// The kind of each actor drawn in scene i.
    func actorKinds(scene i: Int) -> [String: TimelineRow.Kind] {
        guard plans.indices.contains(i) else { return [:] }
        var out: [String: TimelineRow.Kind] = [:]
        for a in plans[i].actors {
            let r = a.recipe
            out[a.name] = r.rolls ? .vehicle : (r.flies ? .flier : (r.kind == "animal" ? .animal : .person))
        }
        return out
    }

    /// Scene i's scene-clock length (its actions' end, at least 1), without the card.
    func ownLength(scene i: Int) -> Double { plans.indices.contains(i) ? plans[i].duration : 0 }
}

extension ReelDraft {
    static let waitWords: Set<String> = ["stand", "wait", "pause", "stay"]
    static let waitKeys: Set<String> = ["actor", "verb", "seconds", "pose", "facing"]
    static let plainWaitKeys: Set<String> = ["actor", "verb", "seconds"]
    static let textVerbs: Set<String> = ["say", "think"]

    /// Scene i's timeline, from its text (the rows, in the scene's actor order, then offstage voices; each action's
    /// words) and from `reel`, the check's drawing of it (`drawn` is the scene's place among the drawn scenes), for the
    /// times. A scene that isn't drawn has rows with no times: every bar is a mark at 0.
    public func timeline(_ scene: Int, reel: HouseReel?, drawn: Int?) -> SceneTimeline {
        guard scenes.indices.contains(scene) else { return .empty }
        let k = drawn ?? -1
        let times = reel?.actionTimes(scene: k) ?? [:]
        let kinds = reel?.actorKinds(scene: k) ?? [:]
        let lead = reel?.lead(scene: k) ?? 0
        let all = actions(scene)
        let names = actors(scene).map(\.name)
        var rows: [TimelineRow] = []
        for name in names {
            let own = all.filter { $0.actor == name }
            let kind = kinds[name] ?? .notDrawn
            var t = 0.0, bars: [TimelineBar] = []
            for (j, a) in own.enumerated() {
                let n = j + 1
                let f = fields(scene, a.index)
                if let e = times[name]?[n] {
                    bars.append(bar(a, n: n, f, kind: kind, t0: lead + e.t0, t1: lead + e.t1, kept: true))
                    t = e.t1
                } else {
                    bars.append(bar(a, n: n, f, kind: kind, t0: lead + t, t1: lead + t, kept: false))
                }
            }
            rows.append(TimelineRow(name: name, kind: kind, bars: bars))
        }
        // offstage voices: names that aren't actors, saying or thinking from off the picture, each on its own clock
        let actorSet = Set(names)
        var voices: [String] = []
        for a in all { if let n = a.actor, !actorSet.contains(n), !voices.contains(n) { voices.append(n) } }
        for name in voices {
            var t = 0.0, bars: [TimelineBar] = [], n = 0
            for a in all where a.actor == name {
                let f = fields(scene, a.index)
                guard let v = a.verb?.lowercased().trimmingCharacters(in: .whitespaces), Self.textVerbs.contains(v),
                      let side = f["offstage"]?.string, HouseText.Side(rawValue: side) != nil else { continue }
                n += 1
                let len = Self.voiceSeconds(f)
                let ok = len != nil && reel != nil && drawn != nil
                bars.append(bar(a, n: n, f, kind: .voice, t0: lead + t, t1: lead + t + (len ?? 0), kept: ok))
                if let l = len { t += l }
            }
            if !bars.isEmpty { rows.append(TimelineRow(name: name, kind: .voice, bars: bars)) }
        }
        let length = reel.map { _ in max(1, reel!.duration(scene: k)) } ?? 1
        return SceneTimeline(lead: lead, length: drawn == nil ? 1 : length, rows: rows)
    }

    /// An offstage voice's say or think: how long it lasts, as the loader reads it (nil: left out).
    static func voiceSeconds(_ f: ReelSource.Node) -> Double? {
        guard let text = f["text"]?.string, !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return nil }
        var given: Double? = nil
        if let s = f["seconds"] {
            guard let v = s.number, v >= 0, v <= StagePlay.maxActionSeconds else { return nil }
            given = v
        }
        return given ?? (HouseText.pieces(text, seconds: nil).last?.to ?? 0)
    }

    /// Action k of scene i as written (an empty object when it isn't one).
    func fields(_ scene: Int, _ k: Int) -> ReelSource.Node {
        source.node(at: Self.actionPath(scene, k)) ?? .object([], inner: "")
    }

    func bar(_ a: Action, n: Int, _ f: ReelSource.Node, kind: TimelineRow.Kind, t0: Double, t1: Double, kept: Bool) -> TimelineBar {
        let verb = a.verb ?? ""
        let keys = Set((f.members ?? []).map(\.key))
        let w = verb.lowercased().trimmingCharacters(in: .whitespaces)
        let waitVerb = kind == .vehicle ? w == "stop" : (Self.waitWords.contains(w) && kind != .voice)
        let isWait = waitVerb && keys.isSubset(of: kind == .vehicle ? Self.waitKeys.subtracting(["pose"]) : Self.waitKeys)
        let plain = isWait && keys.isSubset(of: Self.plainWaitKeys)
        let text = Self.textVerbs.contains(w) ? f["text"]?.string : nil
        return TimelineBar(index: a.index, n: n, verb: verb, t0: t0, t1: max(t0, t1), kept: kept, written: f["seconds"] != nil,
                           isWait: isWait, isPlainWait: plain, label: Self.label(a, f, verb: w, isWait: isWait), text: text)
    }

    /// An action in a few words: its verb and where it goes or what it uses.
    static func label(_ a: Action, _ f: ReelSource.Node, verb w: String, isWait: Bool) -> String {
        func g(_ d: Double) -> String { ReelSource.number(d) }
        if isWait { return f["pose"] != nil ? "wait (posed)" : "wait" }
        if textVerbs.contains(w), let t = f["text"]?.string { return "\(w) “\(t)”" }
        if let p = a.toPoint { return "\(w) to \(g(p.x)), \(g(p.y))" }
        if let x = a.toX { return "\(w) to \(g(x))" }
        if let on = a.on { return "\(w) on \(on)" }
        if let i = a.into { return "\(w) into \(i)" }
        if let fr = a.from { return "\(w) from \(fr)" }
        if let wh = f["what"]?.string { return "\(w) \(wh)" }
        if let t = a.toName { return "\(w) to \(t)" }
        return w.isEmpty ? "(no verb)" : w
    }
}

// MARK: the edits

extension ReelDraft {
    /// What a timeline edit did.
    public enum TimelineEdit: Equatable {
        /// The text changed.
        case done
        /// Nothing to change (a drag back to where it was).
        case unchanged
        /// It can't be done; the line says why (the window beeps and shows it).
        case refused(String)
    }

    /// The most seconds an action may last.
    public static let maxSeconds = StagePlay.maxActionSeconds
    /// Times snap to this (a tenth of a second).
    public static let timeStep = 0.1
    /// Seconds as the timeline writes them: to a tenth (a reading time's remainder is not kept), written in the
    /// shortest form, so a sum of tenths never writes 2.3000000000000003.
    static func seconds(_ s: Double) -> ReelSource.Value {
        let r = (max(0, s) * 10).rounded() / 10
        return r == r.rounded() ? .int(Int(r)) : .double(r)
    }
    public static func snap(_ s: Double) -> Double { (s / timeStep).rounded() * timeStep }

    /// Whether the actor of `row` is sitting when bar b starts, as HouseReel's person build decides it: a sit seats
    /// them; a stand, a walk (walk, enter, run), a board, an alight, a climb or a fly stands them up, and so does any
    /// other verb with a `pose`; a take or a give, and any other verb with no pose (say, think, eat, use, fight,
    /// build, wag…), keeps them as they were. Left-out actions change nothing.
    func seated(_ scene: Int, _ row: TimelineRow, before b: Int) -> Bool {
        guard row.kind == .person || row.kind == .animal else { return false }
        var j = min(b, row.bars.count) - 1
        while j >= 0 {
            let bar = row.bars[j]
            j -= 1
            guard bar.kept else { continue }
            let w = Self.resolved(bar.verb)
            if w == "sit" { return true }
            if Self.standers.contains(w) { return false }
            if w == "take" || w == "give" { continue }
            if fields(scene, bar.index)["pose"] != nil { return false }
        }
        return false
    }

    /// The verbs (as resolved) that stand a sitter up whatever they carry.
    static let standers: Set<String> = ["stand", "walk", "enter", "run", "board", "alight", "climb", "fly", "drive", "stop", "park"]

    /// A verb as a house reel reads it: its own words (say, think, the vehicle words, climb, fly) as written, the
    /// rest as StagePlay resolves them.
    static func resolved(_ verb: String) -> String {
        let w = verb.lowercased().trimmingCharacters(in: .whitespaces)
        if textVerbs.contains(w) || HouseReel.vehicleVerbs.contains(w) || HouseReel.riderVerbs.contains(w) || w == "climb" || w == "fly" { return w }
        return StagePlay.resolveVerb(w).0
    }

    static func seatedLine(_ name: String) -> String {
        "\(name) is seated; a wait would stand them up. Lengthen the sit, or add a Stand first."
    }

    /// A new wait for `row`'s actor: `{ "actor", "verb": "stand", "seconds" }` (a vehicle: `stop`), carrying the
    /// `pose` and `facing` of `like` (the action it follows) so the picture holds as it was.
    func waitValue(_ scene: Int, _ row: TimelineRow, seconds s: Double, like: TimelineBar?) -> ReelSource.Value {
        var pairs: [(String, ReelSource.Value)] = [("actor", .string(row.name)), ("verb", .string(row.kind == .vehicle ? "stop" : "stand"))]
        if row.kind != .vehicle, let l = like, Self.resolved(l.verb) != "sit", let p = fields(scene, l.index)["pose"],
           let v = Self.value(p) { pairs.append(("pose", v)) }
        pairs.insert(("seconds", Self.seconds(s)), at: 2)       // the format's key order: actor, verb, seconds, pose
        return .object(pairs)
    }

    /// A written node as a value to write again (a pose copied to a new wait).
    static func value(_ n: ReelSource.Node) -> ReelSource.Value? {
        switch n {
        case .scalar(let s):
            if s == "true" { return .bool(true) }
            if s == "false" { return .bool(false) }
            if let d = n.number { return s.contains(".") || s.contains("e") || s.contains("E") ? .double(d) : .int(Int(d)) }
            if let t = n.string { return .string(t) }
            return nil
        case .object(let ms, _):
            var out: [(String, ReelSource.Value)] = []
            for m in ms { guard let v = value(m.value) else { return nil }; out.append((m.key, v)) }
            return .object(out)
        case .array(let es, _):
            var out: [ReelSource.Value] = []
            for e in es { guard let v = value(e.value) else { return nil }; out.append(v) }
            return .array(out)
        }
    }

    /// Inserts `value` at place k of scene i's `actions`, laid out like the action it goes before (or after, at the end).
    mutating func insertAction(_ scene: Int, at k: Int, _ value: ReelSource.Value) -> Bool {
        let path = Self.actionsPath(scene)
        guard let es = source.node(at: path)?.elements, k >= 0, k <= es.count else { return false }
        let like = es.indices.contains(k) ? es[k].value : es.last?.value
        return source.insert(source.node(value, depth: path.count + 1, like: like), at: k, in: path)
    }

    /// Sets a wait's seconds; a plain wait that comes to 0 is taken out.
    mutating func setWait(_ scene: Int, _ w: TimelineBar, _ s: Double) -> Bool {
        if s <= 1e-9 && w.isPlainWait { return removeAction(scene, w.index) }
        return setAction(scene, w.index, "seconds", Self.seconds(max(0, s)))
    }

    /// Changes the wait after bar b of `row` by `-delta` (it gives or takes what bar b gained), down to 0; nothing when
    /// no wait follows. Returns false only when the text couldn't be written.
    mutating func absorb(_ scene: Int, _ row: TimelineRow, after b: Int, _ delta: Double) {
        guard let w = waitAfter(row, b), abs(delta) > 1e-9 else { return }
        let s = max(0, w.length - delta)
        if abs(s - w.length) < 1e-9 { return }
        _ = setWait(scene, w, s)        // false only when the written value is already that: nothing to change
    }

    /// The kept wait right after bar b of `row`, if there is one.
    func waitAfter(_ row: TimelineRow, _ b: Int) -> TimelineBar? {
        guard row.bars.indices.contains(b + 1), row.bars[b + 1].isWait, row.bars[b + 1].kept else { return nil }
        return row.bars[b + 1]
    }

    /// Whether the wait after bar b would grow past the most seconds an action may last when bar b gains `delta`.
    func waitAfterTooLong(_ row: TimelineRow, _ b: Int, _ delta: Double) -> Bool {
        guard let w = waitAfter(row, b) else { return false }
        return w.length - delta > Self.maxSeconds + 1e-9
    }

    static let tooLongLine = "A wait can last at most \(Int(maxSeconds)) seconds."

    /// The last action before bar b that was played (its pose is the one a new wait holds).
    func lastKept(_ row: TimelineRow, before b: Int) -> TimelineBar? {
        row.bars[..<min(b, row.bars.count)].last(where: \.kept)
    }

    /// Drags the end of bar b of `row`: writes its `seconds` as `length` (snapped to a tenth). A wait right after it
    /// gives or takes the difference, so later bars stay put while it lasts; otherwise they follow.
    public mutating func resizeBar(_ scene: Int, row: TimelineRow, bar b: Int, to length: Double) -> TimelineEdit {
        guard row.bars.indices.contains(b), length.isFinite else { return .unchanged }
        let bar = row.bars[b]
        guard bar.kept else { return .refused("This action is left out of the scene (the check says why), so it has no length to change.") }
        // a wait may come to nothing (it is then taken out); an action lasts at least a tenth, so a walk never jumps
        let s = bar.isWait ? max(0, Self.snap(length)) : max(Self.timeStep, Self.snap(length))
        guard s <= Self.maxSeconds else { return .refused("An action can last at most \(Int(Self.maxSeconds)) seconds.") }
        if abs(s - bar.length) < 1e-9 && bar.written { return .unchanged }
        var d = self
        let delta = s - bar.length
        if !bar.isWait {
            guard !waitAfterTooLong(row, b, delta) else { return .refused(Self.tooLongLine) }
            d.absorb(scene, row, after: b, delta)
        }
        if bar.isWait && s <= 1e-9 && bar.isPlainWait { _ = d.removeAction(scene, bar.index) }
        else { _ = d.setAction(scene, bar.index, "seconds", Self.seconds(s)) }
        if d == self { return .unchanged }
        self = d
        return .done
    }

    /// Drags bar b of `row` to start at `start` (the play head's clock), snapped to a tenth: the wait before it changes,
    /// or a new one is put in just before it; a wait after it gives or takes the difference. Refused: a wait (resize
    /// or delete it), a left-out action, a start before the end of the actor's previous action (house reels run each
    /// actor's actions in turn), and a new wait for someone seated (D-0065: a stand would stand them up).
    public mutating func moveBar(_ scene: Int, row: TimelineRow, bar b: Int, to start: Double) -> TimelineEdit {
        guard row.bars.indices.contains(b), start.isFinite else { return .unchanged }
        let bar = row.bars[b]
        guard row.kind != .voice else { return .refused("An offstage voice can't wait: house reels give a pause only to an actor in the scene. Drag the end of the line before it instead.") }
        guard row.kind != .notDrawn else { return .refused("\(row.name) isn't drawn in this scene (the check says why), so its actions can't be moved yet.") }
        guard !bar.isWait else { return .refused("A wait starts when the action before it ends. Drag its end to make it longer or shorter, or delete it.") }
        guard bar.kept else { return .refused("This action is left out of the scene (the check says why), so it can't be moved.") }
        let delta = Self.snap(start - bar.t0)
        if abs(delta) < 1e-9 { return .unchanged }
        let prev = b > 0 ? row.bars[b - 1] : nil
        let inTurn = "\(row.name)'s actions run in turn: this one can't start before the one before it ends."
        var d = self
        guard !waitAfterTooLong(row, b, delta) else { return .refused(Self.tooLongLine) }
        // the later edit first, so the earlier place in the list still names the same action
        d.absorb(scene, row, after: b, delta)
        if let p = prev, p.isWait, p.kept {
            let s = p.length + delta
            guard s >= -1e-9 else { return .refused(inTurn) }
            guard s <= Self.maxSeconds else { return .refused(Self.tooLongLine) }
            guard d.setWait(scene, p, s) else { return .unchanged }
        } else {
            guard delta > 0 else { return .refused(inTurn) }
            guard !seated(scene, row, before: b) else { return .refused(Self.seatedLine(row.name)) }
            guard delta <= Self.maxSeconds else { return .refused(Self.tooLongLine) }
            guard d.insertAction(scene, at: bar.index, waitValue(scene, row, seconds: delta, like: lastKept(row, before: b))) else { return .unchanged }
        }
        self = d
        return .done
    }

    /// Adds an action for `row`'s actor at `at` (the play head's clock): after the last of its actions that starts
    /// at or before then. A wait there is split around it, so later actions keep their times while there is room;
    /// after its last action, a wait fills the gap (none for someone seated: it then starts when the sit ends). No
    /// `seconds` is written: the default holds until its end is dragged. Returns the new action's place in `actions`.
    public mutating func addAction(_ scene: Int, row: TimelineRow, at: Double, verb: String, _ fields: [(String, ReelSource.Value)] = [],
                                   lead: Double = 0) -> Int? {
        guard actor(scene, row.name) != nil, !verb.isEmpty, at.isFinite,
              fields.allSatisfy({ HouseReel.actionKeys.contains($0.0) && $0.0 != "actor" && $0.0 != "verb" }) else { return nil }
        let value = ReelSource.Value.object([("actor", .string(row.name)), ("verb", .string(verb))] + fields)
        let t = Self.snap(max(lead, at))
        var d = self
        // an action that starts at the play head (within half a step) is pushed on: the new one goes before it
        if let first = row.bars.firstIndex(where: { abs($0.t0 - t) < Self.timeStep / 2 }), !(row.bars[first].isWait && row.bars[first].length > Self.timeStep / 2) {
            guard d.insertAction(scene, at: row.bars[first].index, value) else { return nil }
            self = d
            return row.bars[first].index
        }
        guard let b = row.bars.lastIndex(where: { $0.t0 <= t + 1e-9 }) else {
            // before every action (or none yet): first in its list, at the scene's start
            if let first = row.bars.first {
                guard d.insertAction(scene, at: first.index, value) else { return nil }
                self = d
                return first.index
            }
            if t - lead > 1e-9 {
                guard d.addAction(scene, actor: row.name, verb: row.kind == .vehicle ? "stop" : "stand",
                                  [("seconds", Self.seconds(t - lead))]) != nil else { return nil }
            }
            guard let at = d.addAction(scene, actor: row.name, verb: verb, fields) else { return nil }
            self = d
            return at
        }
        let bar = row.bars[b]
        let newLen = Self.defaultLength(verb: verb, fields)
        if bar.isWait, bar.kept, t < bar.t1 - 1e-9 {
            // split the wait: [its start, t], the new action, then what is left of it after the new action (none after
            // a sit, which a stand would undo: later actions then follow it), holding the new action's own pose
            let rest = bar.t1 - t - newLen
            var at = bar.index + 1
            if rest > Self.timeStep / 2, Self.resolved(verb) != "sit" {
                var pairs: [(String, ReelSource.Value)] = [("actor", .string(row.name)), ("verb", .string(row.kind == .vehicle ? "stop" : "stand")),
                                                           ("seconds", Self.seconds(rest))]
                if row.kind != .vehicle, let p = fields.first(where: { $0.0 == "pose" }) { pairs.append(p) }
                guard d.insertAction(scene, at: at, .object(pairs)) else { return nil }
            }
            guard d.insertAction(scene, at: at, value) else { return nil }
            if t - bar.t0 <= 1e-9 && bar.isPlainWait {
                guard d.removeAction(scene, bar.index) else { return nil }
                at -= 1
            } else {
                guard d.setAction(scene, bar.index, "seconds", Self.seconds(t - bar.t0)) else { return nil }
            }
            self = d
            return at
        }
        var at = bar.index + 1
        if b == row.bars.count - 1, t - bar.t1 > Self.timeStep / 2, !seated(scene, row, before: b + 1) {
            guard d.insertAction(scene, at: at, waitValue(scene, row, seconds: t - bar.t1, like: lastKept(row, before: b + 1))) else { return nil }
            at += 1
        }
        guard d.insertAction(scene, at: at, value) else { return nil }
        self = d
        return at
    }

    /// How long a new action lasts: its `seconds` when it is given one, else 3 s, or a say's or think's reading time.
    public static func defaultLength(verb: String, _ fields: [(String, ReelSource.Value)]) -> Double {
        if let v = fields.first(where: { $0.0 == "seconds" })?.1 {
            if case .int(let n) = v { return Double(n) }
            if case .double(let x) = v { return x }
        }
        let w = verb.lowercased().trimmingCharacters(in: .whitespaces)
        if textVerbs.contains(w), let t = fields.first(where: { $0.0 == "text" }), case .string(let s) = t.1 {
            return HouseText.pieces(s, seconds: nil).last?.to ?? HouseReel.defaultSeconds
        }
        return HouseReel.defaultSeconds
    }

    /// The verbs the add menu offers for an actor of this kind: the ones house reels accept for it.
    public static func addVerbs(_ kind: TimelineRow.Kind) -> [String] {
        switch kind {
        case .person, .notDrawn: return ["walk", "sit", "stand", "say", "think", "take", "give", "board", "alight", "climb"]
        case .animal: return ["walk", "sit", "stand"]
        case .vehicle: return ["drive", "stop", "park", "say"]
        case .flier: return ["fly", "stand", "say"]
        case .voice: return ["say", "think"]
        }
    }
}

extension ReelDraft {
    /// An action to a Go to target, put in at the play head (the timeline's add menu, then a click on the stage): the
    /// target's field (`to: [x, y]`, `to: x`, `on` a seat, which gets an id if it has none, or `into` a vehicle) on
    /// `verb`, placed as `addAction(_:row:at:verb:_:lead:)` places it. Returns its place in `actions`.
    public mutating func addAction(_ scene: Int, row: TimelineRow, at: Double, verb: String, target: GoToTarget, lead: Double = 0) -> Int? {
        if case .vehicle(let v) = target, v == row.name { return nil }
        var d = self
        guard let f = d.targetField(scene, target), let k = d.addAction(scene, row: row, at: at, verb: verb, [f], lead: lead) else { return nil }
        self = d
        return k
    }
}

extension ReelDraft {
    /// The fields of an action the timeline's inspector shows: its seconds (nil: the default), a say's or think's
    /// words, and the other keys it has, kept as written.
    public struct ActionFields: Equatable {
        public let seconds: Double?
        public let text: String?
        public let kept: [String]
    }

    public func actionFields(_ scene: Int, _ k: Int) -> ActionFields {
        let f = fields(scene, k)
        let shown: Set<String> = ["actor", "verb", "seconds", "text", "to", "on", "into", "from", "what"]
        let w = (f["verb"]?.string ?? "").lowercased().trimmingCharacters(in: .whitespaces)
        return ActionFields(seconds: f["seconds"]?.number, text: Self.textVerbs.contains(w) ? f["text"]?.string : nil,
                            kept: (f.members ?? []).map(\.key).filter { !shown.contains($0) })
    }
}
