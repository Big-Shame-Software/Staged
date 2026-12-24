import SwiftUI
import AppKit
import StageCore

// The reel maker's words and camera (RM5a, D-0069): with nothing chosen on the stage, the inspector shows the scene's
// card, captions, marks and camera (with its moves), or the reel's credit, opening card and rights notice. Each field is
// one undoable edit written by ReelDraft into the reel's own text; a value the draft refuses beeps and puts the field
// back. The timeline's four rows under the actors' (cards, captions, marks, camera) show the same things in time.
// Nothing here is ever drawn into a picture: the stage picture still comes only from `image(scene:t:width:pans:)`.

/// The limits the format puts on words (HouseText's, which the engine keeps to itself): the draft refuses beyond them.
enum WordLimits {
    static let title = 160, cardLine = 80, cardLines = 3, caption = 200
    static let cardSeconds: ClosedRange<Double> = 0.5...60
}

// MARK: the model's edits

extension ReelMakerModel {
    /// The items of one of the timeline's rows for the chosen scene.
    func extraItems(_ k: TimelineExtraRow.Kind) -> [TimelineItem] { sceneTimeline.extras.first { $0.kind == k }?.items ?? [] }
    func extraItem(_ w: TimelineItem.What) -> TimelineItem? {
        for r in sceneTimeline.extras { if let i = r.items.first(where: { $0.what == w }) { return i } }
        return nil
    }

    /// The play head on the scene's own clock (after the opening and the card), at least 0.
    var sceneTime: Double { max(0, playHead - sceneTimeline.lead) }
    /// Where the scene's actions end, on the scene's own clock.
    var sceneEnd: Double { max(0, sceneTimeline.length - sceneTimeline.lead) }

    /// Chooses an item of the timeline's rows (the inspector shows it: the opening on the Reel tab, the rest on Scene).
    func chooseWord(_ w: TimelineItem.What) {
        commitText()
        guard mode == .edit else { return }
        word = w
        inspectorTab = w == .opening ? .reel : .scene
        stageNote = nil
    }

    /// One edit of the words or camera: the typed text first, then the change, through the document (one undo). It is not
    /// held back while a check is catching up: it reads no times from the plan (the drags do, and wait).
    /// Returns whether the draft took it (a beep and false when it didn't).
    @discardableResult
    func wordEdit(_ name: String, choose: TimelineItem.What? = nil, timed: Bool = false, _ change: (inout ReelDraft) -> Bool) -> Bool {
        commitText()
        guard mode == .edit, var d = draft else { return false }
        if timed && refuseWhileChecking() { return false }
        guard change(&d) else { NSSound.beep(); return false }
        document?.apply(d, name, piece: .keep)
        if let choose { word = choose }
        stageNote = nil
        return true
    }

    /// Whether the chosen scene is the one the opening card shows on: the first scene that is drawn (the first scene,
    /// when none is).
    var showsOpening: Bool { reel.map { $0.sceneCount > 0 } == true ? drawn(selection) == 0 : selection == 0 }

    /// An edit that reads the plan (the play head on the scene's clock, the scene's end, the camera as drawn) can't be made
    /// while a check is catching up: those are the last check's, older than the text. A beep and a line, as RM4's.
    func refuseWhileChecking() -> Bool {
        guard checking else { return false }
        NSSound.beep()
        stageNote = "The timeline is catching up with the last change; try again in a moment."
        return true
    }

    /// The caption sheet, asking for the words for a caption at the play head.
    func openCaptionPrompt() {
        commitText()
        if refuseWhileChecking() { return }
        captionPrompt = sceneTime
    }

    /// Use Numbers: the camera as drawn at the start, written over a `fit`.
    func useNumbers() {
        commitText()
        if refuseWhileChecking() { return }
        guard let c = cameraNow(at: 0) else { NSSound.beep(); return }
        _ = setCameraNumbers(x: c.x, y: c.y, w: c.w, timed: true)
    }

    /// The scene a card belongs to: the chosen scene's, or nil for the reel's opening.
    func cardScene(_ opening: Bool) -> Int? { opening ? nil : selection }

    func addCard(opening: Bool) {
        let s = cardScene(opening)
        wordEdit(opening ? "Add Opening Card" : "Add Card", choose: opening ? .opening : .card) { $0.addCard(s) }
    }
    func removeCard(opening: Bool) {
        let s = cardScene(opening)
        wordEdit(opening ? "Remove Opening Card" : "Remove Card") { $0.removeCard(s) }
        if word == (opening ? .opening : .card) { word = nil }
    }
    func setCardTitle(opening: Bool, _ t: String) -> Bool { let s = cardScene(opening); return wordEdit("Change Card Title") { $0.setCardTitle(s, t) } }
    func setCardLines(opening: Bool, _ l: [String]) -> Bool { let s = cardScene(opening); return wordEdit("Change Card Lines") { $0.setCardLines(s, l) } }
    func setCardSeconds(opening: Bool, _ v: Double?) -> Bool { let s = cardScene(opening); return wordEdit("Change Card Seconds") { $0.setCardSeconds(s, v) } }

    func setCredit(_ t: String) -> Bool { wordEdit("Change Credit") { $0.setCredit(t) } }
    func setRights(_ t: String) -> Bool { wordEdit("Change Rights Notice") { $0.setRightsNotice(t) } }

    /// A caption at scene time `at`, from the add menu (the words from the sheet) or a Debug argument.
    @discardableResult
    func addCaption(at: Double, text: String) -> Bool {
        var k: Int? = nil
        let s = selection
        let ok = wordEdit("Add Caption", timed: true) { d in k = d.addCaption(s, at: at, text: text); return k != nil }
        if ok, let k { word = .caption(k); inspectorTab = .scene }
        return ok
    }
    func setCaptionText(_ i: Int, _ t: String) -> Bool { let s = selection; return wordEdit("Change Caption") { $0.setCaptionText(s, i, t) } }
    func setCaptionAt(_ i: Int, _ v: Double?) -> Bool { let s = selection; return wordEdit("Change Caption Start") { $0.setCaptionAt(s, i, v) } }
    func setCaptionSeconds(_ i: Int, _ v: Double?) -> Bool { let s = selection; return wordEdit("Change Caption Length") { $0.setCaptionSeconds(s, i, v) } }
    func setCaptionSound(_ i: Int, _ on: Bool) -> Bool { let s = selection; return wordEdit(on ? "Turn Caption Sound On" : "Turn Caption Sound Off") { $0.setCaptionSound(s, i, on) } }
    func removeCaption(_ i: Int) { let s = selection; wordEdit("Remove Caption") { $0.removeCaption(s, i) } }

    /// The people of the chosen scene a horns mark can go on: those with a house head.
    var hornsPeople: [ReelDraft.Actor] { sceneActors.filter { isPerson($0) && recipe(of: $0)?.houseHead != nil } }

    /// A horns mark on `who`, from the play head for 3 s, cut at the scene's end.
    func addHorns(on who: String) {
        commitText()
        if refuseWhileChecking() { return }
        let from = ReelDraft.snap(sceneTime), end = sceneEnd
        let to = min(from + 3, ReelDraft.snap(end))
        guard to - from >= ReelDraft.timeStep - 1e-9 else { noRoom("a mark"); return }
        addHorns(on: who, from: from, to: to)
    }
    @discardableResult
    func addHorns(on who: String, from: Double, to: Double) -> Bool {
        var k: Int? = nil
        let s = selection
        let ok = wordEdit("Add Horns", timed: true) { d in k = d.addMark(s, actor: who, from: from, to: to); return k != nil }
        if ok, let k { word = .mark(k); inspectorTab = .scene }
        return ok
    }
    func setMarkActor(_ i: Int, _ who: String) -> Bool { let s = selection; return wordEdit("Change Mark Person") { $0.setMarkActor(s, i, who) } }
    func setMarkFrom(_ i: Int, _ v: Double?) -> Bool { let s = selection; return wordEdit("Change Mark Start") { $0.setMarkFrom(s, i, v) } }
    func setMarkTo(_ i: Int, _ v: Double?) -> Bool { let s = selection; return wordEdit("Change Mark End") { $0.setMarkTo(s, i, v) } }
    func removeMark(_ i: Int) { let s = selection; wordEdit("Remove Mark") { $0.removeMark(s, i) } }

    private func noRoom(_ what: String) {
        NSSound.beep()
        stageNote = "There's no room for \(what) at the play head: move it earlier in the scene."
    }

    /// The camera as drawn at scene time t.
    func cameraNow(at t: Double) -> (x: Double, y: Double, w: Double)? { drawn(selection).flatMap { reel?.camera(scene: $0, t: t) } }

    /// The camera to write into a scene that has none (see `HouseReel.framingCamera`).
    func framingCamera() -> (x: Double, y: Double, w: Double)? { drawn(selection).flatMap { reel?.framingCamera(scene: $0) } }

    /// "Add Camera": the smallest 16:9 view that holds the scene as it is framed now, with the ground where it was.
    func addCamera() {
        commitText()
        if refuseWhileChecking() { return }
        guard let c = framingCamera() else { NSSound.beep(); return }
        let s = selection
        wordEdit("Add Camera", timed: true) { $0.setCamera(s, x: c.x, y: c.y, w: c.w) }
    }
    func setCameraNumbers(x: Double, y: Double, w: Double, timed: Bool = false) -> Bool {
        let s = selection
        return wordEdit("Change Camera", timed: timed) { $0.setCamera(s, x: x, y: y, w: w) }
    }
    func setCameraField(_ key: String, _ v: Double) -> Bool { let s = selection; return wordEdit("Change Camera") { $0.setCameraField(s, key, v) } }

    /// A camera move from the play head for up to 4 s, to the camera as drawn then moved right by half its width. A
    /// scene with no camera gets the camera as drawn at its start in the same edit.
    func addCameraMove() {
        commitText()
        if refuseWhileChecking() { return }
        let at = ReelDraft.snap(sceneTime), end = sceneEnd
        let secs = min(4, ReelDraft.snap(end) - at)
        guard secs >= ReelDraft.timeStep - 1e-9 else { noRoom("a camera move"); return }
        // a scene with no camera starts from the camera it is given in the same edit
        let start = framingCamera()
        guard let now = start ?? cameraNow(at: at) else { NSSound.beep(); return }
        addPan(at: at, seconds: secs, x: now.x + now.w / 2, y: now.y, w: now.w, start: start)
    }
    @discardableResult
    func addPan(at: Double, seconds: Double, x: Double, y: Double, w: Double, start: (x: Double, y: Double, w: Double)?) -> Bool {
        var k: Int? = nil
        let s = selection
        let ok = wordEdit("Add Camera Move", timed: true) { d in k = d.addPan(s, at: at, seconds: seconds, to: x, y: y, w: w, camera: start); return k != nil }
        if ok, let k { word = .pan(k); inspectorTab = .scene }
        return ok
    }
    func setShotAt(_ i: Int, _ v: Double) -> Bool { let s = selection; return wordEdit("Change Camera Move Start") { $0.setShotAt(s, i, v) } }
    func setShotSeconds(_ i: Int, _ v: Double) -> Bool { let s = selection; return wordEdit("Change Camera Move Length") { $0.setShotSeconds(s, i, v) } }
    func setPanField(_ i: Int, _ key: String, _ v: Double) -> Bool { let s = selection; return wordEdit("Change Camera Move") { $0.setPanField(s, i, key, v) } }
    func removeShot(_ i: Int) { let s = selection; wordEdit("Remove Camera Move") { $0.removeShot(s, i) } }

    /// Delete with an item chosen: it goes (a riding caption or mark: the action's `caption` or `mark` key).
    func deleteWord() {
        guard let w = word else { return }
        let s = selection
        switch w {
        case .opening: removeCard(opening: true)
        case .card: removeCard(opening: false)
        case .caption(let i): removeCaption(i)
        case .mark(let i): removeMark(i)
        case .pan(let i): removeShot(i)
        case .actionCaption(let k): wordEdit("Remove Caption") { $0.setAction(s, k, "caption", nil) }; word = nil
        case .actionMark(let k): wordEdit("Remove Horns") { $0.setAction(s, k, "mark", nil) }; word = nil
        }
    }

    /// Whether the chosen item is still what it was after a change of draft: counts of the lists it is in are the
    /// same, and a riding one's action list is.
    func wordStillThere(_ old: ReelDraft?, _ before: Int, _ d: ReelDraft) -> Bool {
        guard let w = word else { return true }
        let s = selection
        func sig(_ x: ReelDraft?, _ s: Int) -> [Int] {
            guard let x else { return [] }
            return [x.captions(s).count, x.marks(s).count, x.shots(s).count, x.card(s) == nil ? 0 : 1, x.card(nil) == nil ? 0 : 1]
        }
        if sig(old, before) != sig(d, s) { return false }
        switch w {
        case .opening: return d.card(nil) != nil
        case .card: return d.card(s) != nil
        case .caption(let i): return d.captions(s).indices.contains(i)
        case .mark(let i): return d.marks(s).indices.contains(i)
        case .pan(let i): return d.shots(s).indices.contains(i)
        case .actionCaption(let k): return old?.actions(s) == d.actions(s) && d.actionWords(s, k).caption != nil
        case .actionMark(let k): return old?.actions(s) == d.actions(s) && d.actionWords(s, k).mark != nil
        }
    }

    // MARK: the timeline's drags

    /// One drag of an item: done (chosen again), unchanged, or refused with a beep and the line under the stage.
    private func itemEdit(_ name: String, _ item: TimelineItem, _ change: (inout ReelDraft, SceneTimeline) -> ReelDraft.TimelineEdit) {
        commitText()
        guard mode == .edit, var d = draft else { return }
        guard !checking else {
            NSSound.beep()
            stageNote = "The timeline is catching up with the last change; try again in a moment."
            return
        }
        switch change(&d, sceneTimeline) {
        case .done:
            document?.apply(d, name, piece: .keep)
            word = item.what
            inspectorTab = item.what == .opening ? .reel : .scene
            stageNote = nil
        case .unchanged: break
        case .refused(let line):
            NSSound.beep()
            stageNote = line
        }
    }

    /// An item dragged: it starts at `start` (the play head's clock). Clamped to the scene by the caller.
    func moveItem(_ item: TimelineItem, to start: Double) {
        let s = selection
        let name: String
        switch item.what {
        case .caption: name = "Move Caption"
        case .mark: name = "Move Mark"
        case .pan: name = "Move Camera Move"
        default: name = "Move"
        }
        itemEdit(name, item) { d, tl in d.moveItem(s, item, to: start, timeline: tl) }
    }

    /// An item's end dragged: it lasts `length` seconds.
    func resizeItem(_ item: TimelineItem, to length: Double) {
        let s = selection
        let name: String
        switch item.what {
        case .opening, .card: name = "Change Card Seconds"
        case .caption: name = "Change Caption Length"
        case .mark: name = "Change Mark Length"
        case .pan: name = "Change Camera Move Length"
        default: name = "Change Length"
        }
        itemEdit(name, item) { d, tl in d.resizeItem(s, item, to: length, timeline: tl) }
    }

    /// The scene and item a check line names: `scene <id> caption <n>`, `mark <n>`, `shot <n>`, `scene <id>: card`,
    /// `opening` and the rights notice. Chosen (Edit).
    func selectWordProblem(_ raw: String) -> Bool {
        guard let d = draft else { return false }
        var line = Substring(raw)
        for p in ["note: ", "fallback: "] where line.hasPrefix(p) { line = line.dropFirst(p.count) }
        if line.hasPrefix("opening") {
            commitText(); mode = .edit
            word = .opening; inspectorTab = .reel
            return true
        }
        if line.hasPrefix("rights") || line.hasPrefix("the rights notice") {
            commitText(); mode = .edit
            inspectorTab = .reel
            return true
        }
        guard let i = d.scene(forProblem: raw) else { return false }
        let head = "scene \(d.scenes[i].id)"
        guard line.hasPrefix(head) else { return false }
        let rest = line.dropFirst(head.count)
        func number(_ r: Substring) -> Int? {
            let digits = r.prefix { $0.isNumber }
            let after = r.dropFirst(digits.count)
            guard let n = Int(digits), n >= 1, after.isEmpty || after.first == ":" || after.first == " " || after.first == "," else { return nil }
            return n - 1
        }
        var target: TimelineItem.What? = nil
        if rest.hasPrefix(" caption "), let n = number(rest.dropFirst(" caption ".count)) { target = .caption(n) }
        else if rest.hasPrefix(" mark "), let n = number(rest.dropFirst(" mark ".count)) { target = .mark(n) }
        else if rest.hasPrefix(" shot "), let n = number(rest.dropFirst(" shot ".count)) { target = .pan(n) }
        else if rest.hasPrefix(": card") { target = .card }
        guard let target else { return false }
        mode = .edit
        choose(i)
        if case .caption(let n) = target, !d.captions(i).indices.contains(n) { return true }
        if case .mark(let n) = target, !d.marks(i).indices.contains(n) { return true }
        if case .pan(let n) = target, !d.shots(i).indices.contains(n) { return true }
        chooseWord(target)
        return true
    }

#if DEBUG
    // MARK: Debug arguments

    /// How many values each of RM5a's Debug arguments takes.
    static let wordArgumentArity: [String: Int] = [
        "--maker-inspector": 1, "--maker-card": 2, "--maker-card-line": 1, "--maker-opening": 2, "--maker-opening-line": 1,
        "--maker-credit": 1, "--maker-rights": 1, "--maker-caption": 2, "--maker-caption-sound": 1,
        "--maker-action-caption": 3, "--maker-action-horns": 2, "--maker-horns": 3, "--maker-camera": 3, "--maker-pan": 5,
        "--maker-item-choose": 2, "--maker-item-move": 3, "--maker-item-resize": 3,
        "--maker-coast-riders": 3, "--maker-coast-ends": 3,                      // RM5b
    ]

    func row(named n: String) -> TimelineExtraRow.Kind? {
        switch n { case "cards": return .cards; case "captions": return .captions; case "marks": return .marks; case "camera": return .camera; default: return nil }
    }

    func runWordArgument(_ flag: String, _ v: [String]) {
        guard let d = draft else { return }
        func num(_ i: Int) -> Double? { Double(v[i]) }
        var ok = true
        switch flag {
        case "--maker-inspector": inspectorTab = v[0] == "reel" ? .reel : .scene
        case "--maker-card", "--maker-opening":
            // one edit (the check runs after each, and a second edit would find it still catching up)
            let o = flag == "--maker-opening", s = cardScene(o)
            let secs = v[1] == "-" ? nil : num(1)
            ok = wordEdit(o ? "Add Opening Card" : "Add Card", choose: o ? .opening : .card) { d in
                if d.card(s) == nil { _ = d.addCard(s) }
                var did = d.setCardTitle(s, v[0])
                if let secs { did = d.setCardSeconds(s, secs) || did }
                return did
            }
        case "--maker-card-line", "--maker-opening-line":
            let o = flag == "--maker-opening-line", s = cardScene(o)
            ok = wordEdit(o ? "Add Opening Card" : "Add Card", choose: o ? .opening : .card) { d in
                if d.card(s) == nil { _ = d.addCard(s) }
                return d.setCardLines(s, (d.card(s)?.lines ?? []) + [v[0]])
            }
        case "--maker-credit": ok = setCredit(v[0])
        case "--maker-rights": ok = setRights(v[0])
        case "--maker-caption": if let t = num(0) { ok = addCaption(at: t, text: v[1]) } else { ok = false }
        case "--maker-caption-sound": if let n = Int(v[0]) { ok = setCaptionSound(n - 1, true) } else { ok = false }
        case "--maker-action-caption", "--maker-action-horns":
            if let n = Int(v[1]), let (row, b) = barRef(v[0], n) {
                let k = row.bars[b].index
                if flag == "--maker-action-caption" { setActionField(k, "caption", .string(v[2]), "Change Caption") }
                else { setActionField(k, "mark", .string("horns"), "Add Horns") }
            } else { ok = false }
        case "--maker-coast-riders", "--maker-coast-ends":
            // that actor's bar n, a coast: the names (a comma list, `-` for none), or rest|cut
            if let n = Int(v[1]), let (row, b) = barRef(v[0], n), draft?.isCoast(selection, row.bars[b].index) == true {
                let k = row.bars[b].index, s = selection
                bar = k
                if flag == "--maker-coast-riders" {
                    let names = Set(v[2] == "-" ? [] : v[2].split(separator: ",").map(String.init))
                    editCoast("Change Riders") { $0.setCoastRiders(s, $1, names) }
                } else {
                    editCoast("Change How the Coast Ends") { $0.setCoastEnds(s, $1, cut: v[2] == "cut") }
                }
            } else { ok = false }
        case "--maker-horns": if let a = num(1), let b = num(2) { ok = addHorns(on: v[0], from: a, to: b) } else { ok = false }
        case "--maker-camera": if let x = num(0), let y = num(1), let w = num(2) { ok = setCameraNumbers(x: x, y: y, w: w) } else { ok = false }
        case "--maker-pan":
            if let at = num(0), let secs = num(1), let x = num(2), let y = num(3), let w = num(4) {
                ok = addPan(at: at, seconds: secs, x: x, y: y, w: w, start: framingCamera())
            } else { ok = false }
        case "--maker-item-choose", "--maker-item-move", "--maker-item-resize":
            guard let kind = row(named: v[0]), let n = Int(v[1]), extraItems(kind).indices.contains(n - 1) else { ok = false; break }
            let item = extraItems(kind)[n - 1]
            if flag == "--maker-item-choose" { chooseWord(item.what) }
            else if let x = num(2) { if flag == "--maker-item-move" { moveItem(item, to: x) } else { resizeItem(item, to: x) } }
        default: break
        }
        debugLog("maker: \(flag) \(v.joined(separator: " ")): \(ok ? (stageNote ?? "done") : "not done")")
    }
#endif
}

// MARK: a text field that holds its own text

/// A field whose typed text becomes an edit on Return, on leaving the field, and before any other edit, save or close
/// (the model asks every field to commit). The text goes only while its target still has the text the field was
/// filled from (`current`), so after an undo, a delete or a change of scene it never lands on another entry. A value
/// the draft refuses beeps and the field goes back to what is written.
struct WordField: View {
    @ObservedObject var model: ReelMakerModel
    let id: String
    let current: () -> String
    var prompt = ""
    var axis: Axis = .horizontal
    var limit: Int? = nil
    /// A one-line field (every one but the rights notice): a newline is a space, as the draft writes it, so text that
    /// differs only so is no edit.
    var oneLine = true
    let commit: (String) -> Bool
    @State private var text = ""
    @State private var was = ""
    @State private var token = UUID()
    @FocusState private var focused: Bool

    var body: some View {
        let value = current()
        VStack(alignment: .trailing, spacing: 2) {
            TextField(prompt, text: $text, axis: axis)
                .lineLimit(axis == .vertical ? 1...6 : 1...1)
                .textFieldStyle(.roundedBorder)
                .focused($focused)
                .onSubmit { run() }
                .accessibilityIdentifier("maker.field.\(id)")
            if let limit {
                Text("\(text.trimmingCharacters(in: .whitespacesAndNewlines).count) of \(limit)")
                    .font(.caption2)
                    .monospacedDigit()
                    .foregroundStyle(text.trimmingCharacters(in: .whitespacesAndNewlines).count > limit ? Color.red : Color.secondary)
            }
        }
        .id(id)
        .onAppear { text = value; was = value; model.pendingCommits[id] = (token, run) }
        .onChange(of: value) { _, v in text = v; was = v }               // the text written changed (an undo, another edit)
        .onChange(of: focused) { _, f in if !f { run() } }
        .onDisappear { run(); if model.pendingCommits[id]?.token == token { model.pendingCommits[id] = nil } }
    }

    private func same(_ a: String, _ b: String) -> Bool {
        func fold(_ s: String) -> String {
            var out = String.UnicodeScalarView()
            for u in (oneLine ? s.replacingOccurrences(of: "\r\n", with: " ") : s).unicodeScalars {
                out.append(oneLine && CharacterSet.newlines.contains(u) ? " " : u)
            }
            return String(out).trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return fold(a) == fold(b)
    }

    private func run() {
        guard text != was else { return }
        let now = current()
        guard now == was else { text = now; was = now; return }           // its target changed under the typing
        let t = text
        was = t
        if same(t, now) { text = now; was = now; return }
        if !commit(t) { NSSound.beep(); let n = current(); text = n; was = n }
    }
}

/// A number field that makes one edit when it is committed. Empty gives `nil`. A value that shows the same as the one
/// written is no edit; one the draft refuses beeps and the field goes back. `current` reads the target's value afresh:
/// the field is made again when it changes (so typing that was never committed is dropped after an undo or a delete),
/// and a commit goes only while the target still has the value the field was filled from.
struct NumField: View {
    let prompt: String
    let current: () -> Double?
    var width: CGFloat = 80
    let set: (Double?) -> Bool
    @State private var bump = 0
    private static let number: FloatingPointFormatStyle<Double> = .number.grouping(.never).precision(.fractionLength(0...3))

    var body: some View {
        let value = current()
        TextField(prompt, value: Binding(get: { value }, set: { v in
            if current() != value { DispatchQueue.main.async { bump += 1 }; return }       // its target changed under the typing
            if let v, !v.isFinite { return }
            if let v, let value, v.formatted(Self.number) == value.formatted(Self.number) { return }
            if v == nil && value == nil { return }
            if !set(v) { NSSound.beep(); DispatchQueue.main.async { bump += 1 } }
        }), format: Self.number)
            .id("\(bump)-\(value.map { String($0) } ?? "none")")
            .textFieldStyle(.roundedBorder)
            .frame(width: width)
            .multilineTextAlignment(.trailing)
    }
}

// MARK: the inspector

/// The inspector when nothing is chosen on the stage: the scene's words and camera, or the reel's.
struct WordsInspector: View {
    @ObservedObject var model: ReelMakerModel
    let note: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(note).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            Picker("Inspector", selection: $model.inspectorTab) {
                Text("Scene").tag(ReelMakerModel.InspectorTab.scene)
                Text("Reel").tag(ReelMakerModel.InspectorTab.reel)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .accessibilityIdentifier("maker.inspector.tab")
            if let d = model.draft {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(alignment: .leading, spacing: 14) {
                            if let w = model.word, w.isRider { riderBox(d, w) }
                            if model.inspectorTab == .scene { SceneWords(model: model, d: d) } else { ReelWords(model: model, d: d) }
                        }
                        .padding(.bottom, 12)
                    }
                    .onChange(of: model.word) { _, w in if let w { scroll(proxy, w) } }
                    .onAppear { if let w = model.word { scroll(proxy, w) } }
                }
            }
        }
        .padding(12)
        .alert("Use numbers for the camera?", isPresented: $model.confirmNumbers) {
            Button("Use Numbers") {
                model.useNumbers()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This replaces the camera's fit with its view at the start of the scene.")
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, _ w: TimelineItem.What) {
        DispatchQueue.main.async { withAnimation { proxy.scrollTo(w.anchor, anchor: .center) } }
    }

    @ViewBuilder private func riderBox(_ d: ReelDraft, _ w: TimelineItem.What) -> some View {
        let isCaption: Bool = { if case .actionCaption = w { return true } else { return false } }()
        if let k = w.actionIndex, let a = d.actions(model.selection).first(where: { $0.index == k }) {
            let words = d.actionWords(model.selection, k)
            VStack(alignment: .leading, spacing: 6) {
                Text(isCaption ? "Caption on an action" : "Horns on an action").font(.headline)
                Text("It rides on \(a.actor ?? "an actor")'s \(a.verb ?? "action")" + (isCaption ? ": “\(words.caption ?? "")”." : ": \(words.mark ?? "horns").")
                     + " Drag the action's bar to move it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack {
                    Button("Choose Action") {
                        if let who = a.actor, let row = model.sceneTimeline.row(who), let b = row.bars.firstIndex(where: { $0.index == k }) { model.chooseBar(row, b) }
                    }
                    Button(isCaption ? "Remove Caption" : "Remove Horns") { model.deleteWord() }
                }
            }
            .padding(8)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(Color.accentColor, lineWidth: 1.5))
        }
    }
}

extension TimelineItem.What {
    /// An item that rides on an action.
    var isRider: Bool { switch self { case .actionCaption, .actionMark: return true; default: return false } }
    var actionIndex: Int? { switch self { case .actionCaption(let a), .actionMark(let a): return a; default: return nil } }
    /// The inspector's block for it, for scrolling to.
    var anchor: String {
        switch self {
        case .opening: return "opening"
        case .card: return "card"
        case .caption(let i): return "caption.\(i)"
        case .mark(let i): return "mark.\(i)"
        case .pan(let i): return "shot.\(i)"
        case .actionCaption, .actionMark: return "rider"
        }
    }
}

private func headline(_ s: String) -> some View { Text(s).font(.headline) }

private func fieldRow<C: View>(_ label: String, @ViewBuilder _ content: () -> C) -> some View {
    HStack(alignment: .firstTextBaseline, spacing: 8) {
        Text(label).frame(width: 64, alignment: .trailing).foregroundStyle(.secondary)
        content().frame(maxWidth: .infinity, alignment: .leading)
    }
}

private func keptLine(_ keys: [String]) -> some View {
    Group {
        if !keys.isEmpty {
            Text("Also written, and kept: " + keys.joined(separator: ", ")).font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// A block of the inspector that shows it is the chosen item.
private struct Block<C: View>: View {
    let chosen: Bool
    @ViewBuilder let content: C
    var body: some View {
        VStack(alignment: .leading, spacing: 6) { content }
            .padding(8)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(chosen ? Color.accentColor : Color.secondary.opacity(0.3), lineWidth: chosen ? 2 : 1))
    }
}

// MARK: a card

/// The card editor: a scene's card, or the reel's opening card.
struct CardEditor: View {
    @ObservedObject var model: ReelMakerModel
    let d: ReelDraft
    let opening: Bool
    @State private var addingLine = false

    var body: some View {
        let s = model.cardScene(opening)
        let tag = opening ? "opening" : "card.\(model.selection)"
        if let c = d.card(s) {
            Block(chosen: model.word == (opening ? .opening : .card)) {
                if let it = model.extraItem(opening ? .opening : .card), !it.kept, !model.checking {
                    Label("Not shown: the check says why.", systemImage: "exclamationmark.triangle").font(.caption)
                }
                if !c.isObject {
                    Text("This card isn't a block of fields, so the reel maker can only remove it.").font(.caption).foregroundStyle(.secondary)
                } else {
                    fieldRow("Title") {
                        WordField(model: model, id: "\(tag).title", current: { model.draft?.card(s)?.title ?? "" }, prompt: "Title", limit: WordLimits.title) {
                            model.setCardTitle(opening: opening, $0)
                        }
                    }
                    ForEach(Array(c.lines.enumerated()), id: \.offset) { i, _ in
                        fieldRow(i == 0 ? "Lines" : "") {
                            WordField(model: model, id: "\(tag).line.\(i)", current: { model.draft?.card(s)?.lines[safe: i] ?? "" }, prompt: "Line", limit: WordLimits.cardLine) { t in
                                var ls = model.draft?.card(s)?.lines ?? []
                                guard ls.indices.contains(i) else { return false }
                                ls[i] = t
                                return model.setCardLines(opening: opening, ls)
                            }
                        }
                    }
                    if addingLine && c.lines.count < WordLimits.cardLines {
                        fieldRow(c.lines.isEmpty ? "Lines" : "") {
                            WordField(model: model, id: "\(tag).newline", current: { "" }, prompt: "New line", limit: WordLimits.cardLine) { t in
                                addingLine = false
                                return model.setCardLines(opening: opening, (model.draft?.card(s)?.lines ?? []) + [t])
                            }
                        }
                    }
                    HStack {
                        Spacer().frame(width: 72)
                        Button("Add Line") { addingLine = true }
                            .disabled(c.lines.count >= WordLimits.cardLines || addingLine)
                            .help("A card has up to \(WordLimits.cardLines) lines under its title")
                            .accessibilityIdentifier("maker.\(tag).addline")
                    }
                    fieldRow("Seconds") {
                        HStack {
                            NumField(prompt: "4", current: { model.draft?.card(s)?.seconds }) { v in model.setCardSeconds(opening: opening, v) }
                                .accessibilityIdentifier("maker.\(tag).seconds")
                            if c.seconds != nil {
                                Button("Default") { _ = model.setCardSeconds(opening: opening, nil) }
                                    .help("Take out its seconds: the card shows for 4 s")
                            }
                        }
                    }
                    keptLine(c.kept)
                }
                Button(role: .destructive) { model.removeCard(opening: opening) } label: { Label("Remove Card", systemImage: "trash") }
                    .accessibilityIdentifier("maker.\(tag).remove")
            }
            .id(opening ? "opening" : "card")
        } else {
            Button(opening ? "Add Opening Card" : "Add Card") { model.addCard(opening: opening) }
                .accessibilityIdentifier("maker.\(tag).add")
        }
    }
}

extension Array {
    subscript(safe i: Int) -> Element? { indices.contains(i) ? self[i] : nil }
}

// MARK: the scene tab

struct SceneWords: View {
    @ObservedObject var model: ReelMakerModel
    let d: ReelDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                headline("Card")
                CardEditor(model: model, d: d, opening: false)
            }
            captions
            marks
            camera
        }
        .accessibilityIdentifier("maker.inspector.scene")
    }

    // MARK: captions

    private var captions: some View {
        let s = model.selection
        return VStack(alignment: .leading, spacing: 6) {
            headline("Captions")
            ForEach(d.captions(s), id: \.index) { c in
                let i = c.index
                Block(chosen: model.word == .caption(i)) {
                    HStack {
                        Text("Caption \(i + 1)").font(.subheadline.weight(.semibold))
                        Spacer()
                        Button { model.removeCaption(i) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .help("Remove this caption")
                            .accessibilityLabel("Remove caption \(i + 1)")
                    }
                    if let it = model.extraItem(.caption(i)), !it.kept, !model.checking {
                        Label("Not shown: the check says why.", systemImage: "exclamationmark.triangle").font(.caption)
                    }
                    if !c.isObject {
                        Text("This entry isn't a block of fields, so the reel maker can only remove it.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        WordField(model: model, id: "caption.\(s).\(i).text", current: { model.draft?.captions(s)[safe: i]?.text ?? "" },
                                  prompt: "Words", axis: .vertical, limit: WordLimits.caption) { model.setCaptionText(i, $0) }
                        fieldRow("At") {
                            HStack {
                                NumField(prompt: "0", current: { model.draft?.captions(s)[safe: i]?.at }) { v in model.setCaptionAt(i, v) }
                                Text("s").foregroundStyle(.secondary)
                            }
                        }
                        fieldRow("Seconds") {
                            HStack {
                                NumField(prompt: "reading", current: { model.draft?.captions(s)[safe: i]?.seconds }) { v in model.setCaptionSeconds(i, v) }
                                if c.seconds != nil { Button("Default") { _ = model.setCaptionSeconds(i, nil) }.help("Take out its seconds: it shows for its reading time") }
                            }
                        }
                        Toggle("Sound: shown in square brackets", isOn: Binding(get: { c.sound }, set: { _ = model.setCaptionSound(i, $0) }))
                            .help("A caption with sound is drawn in italic, in square brackets, as a sound in a film's captions")
                        keptLine(c.kept)
                    }
                }
                .id("caption.\(i)")
            }
            Button("Add Caption at Play Head…") { model.openCaptionPrompt() }
                .accessibilityIdentifier("maker.caption.add")
        }
    }

    // MARK: marks

    private var marks: some View {
        let s = model.selection
        let people = model.hornsPeople.map(\.name)
        return VStack(alignment: .leading, spacing: 6) {
            headline("Marks")
            ForEach(d.marks(s), id: \.index) { m in
                let i = m.index
                Block(chosen: model.word == .mark(i)) {
                    HStack {
                        Text(Self.markWord(m.mark)).font(.subheadline.weight(.semibold))
                        Spacer()
                        Button { model.removeMark(i) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .help("Remove this mark")
                            .accessibilityLabel("Remove mark \(i + 1)")
                    }
                    if let it = model.extraItem(.mark(i)), !it.kept, !model.checking {
                        Label("Not shown: the check says why.", systemImage: "exclamationmark.triangle").font(.caption)
                    }
                    if !m.isObject {
                        Text("This entry isn't a block of fields, so the reel maker can only remove it.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        fieldRow("Person") {
                            Picker("Person", selection: Binding(get: { m.actor ?? "" }, set: { if !$0.isEmpty { _ = model.setMarkActor(i, $0) } })) {
                                if let a = m.actor, !people.contains(a) { Text("\(a) (as written)").tag(a) }
                                if m.actor == nil { Text("Nobody").tag("") }
                                ForEach(people, id: \.self) { Text($0).tag($0) }
                            }
                            .labelsHidden()
                        }
                        fieldRow("From") {
                            HStack { NumField(prompt: "0", current: { model.draft?.marks(s)[safe: i]?.from }) { v in model.setMarkFrom(i, v) }; Text("s").foregroundStyle(.secondary) }
                        }
                        fieldRow("To") {
                            HStack { NumField(prompt: "end", current: { model.draft?.marks(s)[safe: i]?.to }) { v in model.setMarkTo(i, v) }; Text("s").foregroundStyle(.secondary) }
                                .help("Empty: to the end of the scene")
                        }
                        keptLine(m.kept)
                    }
                }
                .id("mark.\(i)")
            }
            Menu("Add Horns at Play Head…") {
                ForEach(people, id: \.self) { n in Button(n) { model.addHorns(on: n) } }
                if people.isEmpty { Text("No person with a head in this scene") }
            }
            .fixedSize()
            .disabled(people.isEmpty)
            .accessibilityIdentifier("maker.marks.add")
            Text("Horns mark a bigoted line as it is said, so a story can show the speaker's words are not the film's.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }

    static func markWord(_ m: String?) -> String {
        switch m {
        case nil: return "No mark word"
        case "horns": return "horns"
        case "devil-ears", "anti-halo": return "\(m!) (read as horns)"
        default: return "\(m!) (not a mark)"
        }
    }

    // MARK: the camera

    private var camera: some View {
        let s = model.selection
        let c = d.camera(s)
        let now = model.cameraNow(at: model.sceneTime)
        return VStack(alignment: .leading, spacing: 6) {
            headline("Camera")
            if let now {
                Text(String(format: "Now: %.0f, %.0f, %.0f", now.x, now.y, now.w))
                    .font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    .help("The camera at the play head: x, y and width")
                    .accessibilityIdentifier("maker.camera.now")
            }
            if let c {
                if let fit = c.fit {
                    Text("Fits: " + fit.joined(separator: ", ")).fixedSize(horizontal: false, vertical: true)
                    Button("Use Numbers") { model.confirmNumbers = true }
                        .help("Write the camera as numbers, from its view at the start of the scene")
                    keptLine(c.kept + (c.pad != nil ? ["pad"] : []))
                } else if !c.isObject {
                    Text("The camera isn't a block of fields; the check says why.").font(.caption).foregroundStyle(.secondary)
                } else {
                    ForEach(["x", "y", "w"], id: \.self) { key in
                        fieldRow(key.uppercased()) {
                            NumField(prompt: key == "w" ? "width" : "0", current: { let c = model.draft?.camera(s); return key == "x" ? c?.x : key == "y" ? c?.y : c?.w }) { v in
                                guard let v else { return false }
                                return model.setCameraField(key, v)
                            }
                            .accessibilityIdentifier("maker.camera.\(key)")
                        }
                    }
                    keptLine(c.kept)
                }
            } else {
                Text("No camera: the scene is framed as drawn.").font(.caption).foregroundStyle(.secondary)
                Button("Add Camera") { model.addCamera() }.accessibilityIdentifier("maker.camera.add")
            }
            headline("Camera moves").padding(.top, 4)
            ForEach(d.shots(s), id: \.index) { sh in
                let i = sh.index
                Block(chosen: model.word == .pan(i)) {
                    HStack {
                        Text("Move \(i + 1)").font(.subheadline.weight(.semibold))
                        Spacer()
                        Button { model.removeShot(i) } label: { Image(systemName: "trash") }
                            .buttonStyle(.borderless)
                            .help("Remove this camera move")
                            .accessibilityLabel("Remove camera move \(i + 1)")
                    }
                    if let it = model.extraItem(.pan(i)), !it.kept, !model.checking {
                        Label("Not shown: the check says why.", systemImage: "exclamationmark.triangle").font(.caption)
                    }
                    if !sh.isPan {
                        Text("A cut, which house reels don't play; kept.").font(.caption).foregroundStyle(.secondary)
                    } else {
                        fieldRow("At") { HStack { NumField(prompt: "0", current: { model.draft?.shots(s)[safe: i]?.at }) { v in v.map { model.setShotAt(i, $0) } ?? false }; Text("s").foregroundStyle(.secondary) } }
                        fieldRow("Seconds") { NumField(prompt: "1", current: { model.draft?.shots(s)[safe: i]?.seconds }) { v in v.map { model.setShotSeconds(i, $0) } ?? false } }
                        fieldRow("To X") { NumField(prompt: "0", current: { model.draft?.shots(s)[safe: i]?.panX }) { v in v.map { model.setPanField(i, "x", $0) } ?? false } }
                        fieldRow("To Y") { NumField(prompt: "0", current: { model.draft?.shots(s)[safe: i]?.panY }) { v in v.map { model.setPanField(i, "y", $0) } ?? false } }
                        fieldRow("To W") { NumField(prompt: "width", current: { model.draft?.shots(s)[safe: i]?.panW }) { v in v.map { model.setPanField(i, "w", $0) } ?? false } }
                        keptLine(sh.kept)
                    }
                }
                .id("shot.\(i)")
            }
            Button("Add Camera Move at Play Head") { model.addCameraMove() }
                .help("A move from the play head for up to 4 s, to the camera moved right by half its width")
                .accessibilityIdentifier("maker.pan.add")
        }
    }
}

// MARK: the reel tab

struct ReelWords: View {
    @ObservedObject var model: ReelMakerModel
    let d: ReelDraft

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                headline("Credit")
                WordField(model: model, id: "credit", current: { model.draft?.credit ?? "" }, prompt: "Who made it") { model.setCredit($0) }
            }
            VStack(alignment: .leading, spacing: 6) {
                headline("Opening card")
                CardEditor(model: model, d: d, opening: true)
                Text("The opening card shows before the first scene, with the rights notice under its lines.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            VStack(alignment: .leading, spacing: 6) {
                headline("Rights notice")
                WordField(model: model, id: "rights", current: { model.draft?.rightsNotice ?? "" }, prompt: "Who owns what, in a few lines",
                          axis: .vertical, limit: HouseReel.maxNoticeChars, oneLine: false) { model.setRights($0) }
                keptLine(d.rightsKept)
            }
        }
        .accessibilityIdentifier("maker.inspector.reel")
    }
}

// MARK: the caption's words

private struct CaptionPromptItem: Identifiable { let at: Double; var id: Double { at } }

/// The words for a caption from the add menu: it starts at the play head (scene time).
struct CaptionPromptSheet: View {
    @ObservedObject var model: ReelMakerModel
    let at: Double
    @State private var text = ""
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What does the caption say?").font(.headline)
            TextField("Words", text: $text, axis: .vertical)
                .lineLimit(2...5)
                .textFieldStyle(.roundedBorder)
                .frame(width: 360)
                .accessibilityIdentifier("maker.caption.text")
            Text("At \(String(format: "%.1f", at)) s into the scene. It shows for its reading time until you drag its end. Up to \(WordLimits.caption) characters.")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true).frame(width: 360, alignment: .leading)
            HStack {
                Spacer()
                Button("Cancel") { model.captionPrompt = nil; dismiss() }.keyboardShortcut(.cancelAction)
                Button("Add") {
                    let words = text.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard words.count <= WordLimits.caption else { NSSound.beep(); return }
                    guard !model.refuseWhileChecking() else { return }          // the words stay; try again in a moment
                    model.captionPrompt = nil
                    dismiss()
                    model.addCaption(at: at, text: words)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
    }
}

extension View {
    /// The caption sheet from the timeline's add menu and the inspector's button.
    func captionSheet(_ model: ReelMakerModel) -> some View {
        sheet(item: Binding(get: { model.captionPrompt.map(CaptionPromptItem.init) }, set: { if $0 == nil { model.captionPrompt = nil } })) { item in
            CaptionPromptSheet(model: model, at: item.at)
        }
    }
}

// MARK: the timeline's rows

/// One of the four rows under the actors': its items drawn like bars. A click on the empty row moves the play head.
struct TimelineExtraTrack: View {
    @ObservedObject var model: ReelMakerModel
    let row: TimelineExtraRow
    let timeline: SceneTimeline
    let pps: Double, total: Double
    let shade: Bool

    var body: some View {
        let snaps = edges()
        let sounds = Set(model.draft?.captions(model.selection).filter(\.sound).map(\.index) ?? [])
        ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(shade ? Color.secondary.opacity(0.06) : Color.clear)
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { p in
                    model.playHead = min(max(0, model.sceneLength(model.selection)), max(0, Double(p.x) / pps))
                }
            ForEach(Array(row.items.enumerated()), id: \.offset) { n, item in
                TimelineItemView(model: model, kind: row.kind, n: n, item: item, timeline: timeline, pps: pps, edges: snaps,
                                 sound: { if case .caption(let i) = item.what { return sounds.contains(i) }; return false }())
            }
        }
        .frame(width: CGFloat(total * pps), height: TimelinePanel.rowHeight, alignment: .topLeading)
    }

    /// What a dragged item snaps to: the play head, the end of the cards, and every action bar's ends.
    private func edges() -> [Double] {
        var out = [model.playHead, timeline.lead]
        for r in timeline.rows { for x in r.bars where x.kept { out.append(x.t0); out.append(x.t1) } }
        return out
    }
}

/// One item of the words and camera rows. Cards are grey, captions paper-white with a plum outline (a sound one in italic
/// and square brackets), marks red, camera moves blue-grey; one the loader leaves out is a thin red mark; one that rides
/// on an action is lighter and goes with the action. Drag to move, drag the right edge to change its length, click to
/// choose. A drag is held inside the scene, so it lands on the edge.
struct TimelineItemView: View {
    @ObservedObject var model: ReelMakerModel
    let kind: TimelineExtraRow.Kind
    let n: Int
    let item: TimelineItem
    let timeline: SceneTimeline
    let pps: Double
    let edges: [Double]
    let sound: Bool
    @GestureState private var shift: CGFloat = 0
    @GestureState private var stretch: CGFloat = 0
    @State private var cursorPushed = false

    private static let plum = Color(red: 0.165, green: 0.086, blue: 0.2)
    private static let paper = Color(red: 0.965, green: 0.925, blue: 0.84)

    var body: some View {
        let h = TimelinePanel.rowHeight - 6
        let chosen = model.word == item.what
        let live = item.kept && !model.checking && model.mode == .edit
        Group {
            if item.kept {
                ZStack(alignment: .leading) {
                    shape(chosen)
                    Text(text)
                        .font(sound ? .caption.italic() : .caption)
                        .lineLimit(1)
                        .truncationMode(.tail)
                        .padding(.horizontal, 5)
                        .foregroundStyle(item.what.isRider ? Color.secondary : Color.primary)
                    if item.resizable {
                        Rectangle()
                            .fill(Color.clear)
                            .frame(width: 7)
                            .contentShape(Rectangle())
                            .frame(maxWidth: .infinity, alignment: .trailing)
                            .onHover { inside in
                                if inside && live && !cursorPushed { NSCursor.resizeLeftRight.push(); cursorPushed = true }
                                else if !inside && cursorPushed { NSCursor.pop(); cursorPushed = false }
                            }
                            .onDisappear { if cursorPushed { NSCursor.pop(); cursorPushed = false } }
                            .highPriorityGesture(live ? resizeGesture : nil)
                    }
                }
                .frame(width: max(4, CGFloat(item.length * pps) + stretch), height: h)
            } else {
                RoundedRectangle(cornerRadius: 1.5)
                    .fill(Color.red)
                    .frame(width: 3, height: h)
                    .overlay(alignment: .topLeading) {
                        Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 8)).foregroundStyle(.red).offset(x: 4, y: -2)
                    }
            }
        }
        .offset(x: CGFloat(item.t0 * pps) + shift, y: 3)
        .gesture(live && item.movable ? moveGesture : nil)
        .onTapGesture { model.chooseWord(item.what) }
        .help(tooltip)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(kind.rawValue): \(item.label)")
        .accessibilityValue(item.kept ? String(format: "from %.1f to %.1f seconds", item.t0, item.t1) : "left out")
        .accessibilityAddTraits(chosen ? [.isSelected, .isButton] : .isButton)
        .accessibilityAction { model.chooseWord(item.what) }
        .accessibilityIdentifier("maker.item.\(kind.rawValue).\(n + 1)")
    }

    private var text: String {
        switch item.what {
        case .actionCaption, .caption: return sound ? "[\(item.label)]" : item.label
        case .mark, .actionMark:
            if let r = item.label.range(of: " on ") { return "horns · " + item.label[r.upperBound...] }
            return item.label
        case .pan: return "pan"
        default: return item.label
        }
    }

    @ViewBuilder private func shape(_ chosen: Bool) -> some View {
        let r = RoundedRectangle(cornerRadius: 4)
        let light = item.what.isRider
        let (fill, stroke): (Color, Color) = {
            switch item.what {
            case .opening, .card: return (Color.gray.opacity(0.35), Color.gray)
            case .caption, .actionCaption: return (Self.paper, Self.plum)
            case .mark, .actionMark: return (Color.red.opacity(0.28), Color.red.opacity(0.85))
            case .pan: return (Color(red: 0.45, green: 0.55, blue: 0.68).opacity(0.4), Color(red: 0.35, green: 0.45, blue: 0.6))
            }
        }()
        ZStack {
            r.fill(light ? fill.opacity(0.45) : fill)
            r.strokeBorder(chosen ? Color.accentColor : (light ? stroke.opacity(0.5) : stroke), style: StrokeStyle(lineWidth: chosen ? 2.5 : 1, dash: light ? [3, 2] : []))
            if !item.written && item.resizable {
                // a default length: a dashed end
                Rectangle()
                    .fill(Color.clear)
                    .overlay(alignment: .trailing) {
                        Path { p in p.move(to: .zero); p.addLine(to: CGPoint(x: 0, y: TimelinePanel.rowHeight)) }
                            .stroke(Color.primary.opacity(0.55), style: StrokeStyle(lineWidth: 1.5, dash: [2, 2]))
                            .frame(width: 1.5)
                            .padding(.trailing, 1)
                    }
                    .clipShape(r)
            }
        }
    }

    private var tooltip: String {
        guard item.kept else { return "\(item.label): left out of the scene (the check says why), so it takes no time." }
        var s = "\(item.label)\nFrom \(String(format: "%.1f", item.t0)) to \(String(format: "%.1f", item.t1)) s"
        if item.what.isRider { s += "\nIt rides on its action: drag the action's bar to move it." }
        else if case .opening = item.what { s += "\nDrag its end to change how long it shows." }
        else if case .card = item.what { s += "\nA card comes before its scene; drag its end to change how long it shows." }
        else if !item.written { s += "\nNo length written: the default. Drag its end to set it." }
        return s
    }

    /// The scene's ends on the play head's clock.
    private var lo: Double { timeline.lead }
    private var hi: Double { timeline.length }

    private var moveGesture: some Gesture {
        DragGesture(minimumDistance: 3)
            .updating($shift) { v, s, _ in s = v.translation.width }
            .onEnded { v in
                var start = item.t0 + Double(v.translation.width) / pps
                let tol = 4 / pps
                if let e = TimelineBarView.nearest(start, edges, tol) { start = e }
                else if let e = TimelineBarView.nearest(start + item.length, edges, tol) { start = e - item.length }
                // held inside the scene: a mark keeps all of its length in; a caption or a move starts before the end
                let room: Double
                if case .mark = item.what { room = item.length } else { room = ReelDraft.timeStep }
                start = min(max(lo, start), max(lo, hi - room))
                model.moveItem(item, to: start)
            }
    }

    private var resizeGesture: some Gesture {
        DragGesture(minimumDistance: 1)
            .updating($stretch) { v, s, _ in s = v.translation.width }
            .onEnded { v in
                var end = item.t1 + Double(v.translation.width) / pps
                if let e = TimelineBarView.nearest(end, edges, 4 / pps) { end = e }
                var length = end - item.t0
                switch item.what {
                case .opening, .card:
                    length = min(max(length, WordLimits.cardSeconds.lowerBound), WordLimits.cardSeconds.upperBound)
                default:
                    length = max(ReelDraft.timeStep, min(length, hi - item.t0))      // to the scene's end, at most
                }
                model.resizeItem(item, to: length)
            }
    }
}

/// The four rows' labels and their + menus.
struct TimelineExtraLabel: View {
    @ObservedObject var model: ReelMakerModel
    let row: TimelineExtraRow

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: Self.icon(row.kind)).foregroundStyle(.secondary).frame(width: 16)
            Text(Self.title(row.kind)).lineLimit(1)
            Spacer(minLength: 2)
            Menu { menu } label: { Image(systemName: "plus") }
                .menuStyle(.borderlessButton)
                .menuIndicator(.hidden)
                .fixedSize()
                .help("Add to the \(Self.title(row.kind).lowercased()) row")
                .accessibilityLabel("Add to \(Self.title(row.kind))")
                .accessibilityIdentifier("maker.timeline.add.\(row.kind.rawValue)")
        }
        .padding(.trailing, 6)
        .frame(height: TimelinePanel.rowHeight)
    }

    @ViewBuilder private var menu: some View {
        let d = model.draft
        switch row.kind {
        case .cards:
            Button("Add Card") { model.addCard(opening: false) }.disabled(d?.card(model.selection) != nil)
            Button("Add Opening Card") { model.addCard(opening: true) }
                .disabled(!model.showsOpening || d?.card(nil) != nil)
            if !model.showsOpening { Text("The opening card goes on the first scene.") }
        case .captions:
            Button("Add Caption at Play Head…") { model.openCaptionPrompt() }
        case .marks:
            ForEach(model.hornsPeople.map(\.name), id: \.self) { n in Button("Horns on \(n)") { model.addHorns(on: n) } }
            if model.hornsPeople.isEmpty { Text("No person with a head in this scene") }
        case .camera:
            Button("Add Camera Move at Play Head") { model.addCameraMove() }
        }
    }

    static func title(_ k: TimelineExtraRow.Kind) -> String {
        switch k { case .cards: return "Cards"; case .captions: return "Captions"; case .marks: return "Marks"; case .camera: return "Camera" }
    }
    static func icon(_ k: TimelineExtraRow.Kind) -> String {
        switch k { case .cards: return "rectangle.inset.filled"; case .captions: return "captions.bubble"; case .marks: return "theatermasks"; case .camera: return "video" }
    }
}
